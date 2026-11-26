extends Node2D
# 《喵星守卫》主循环：蜿蜒小路塔防。
# 老鼠从左侧洞口沿小路走向猫咖，三只猫塔自动迎战，玩家按 1/2/3 放技能、花鱼干升级猫。

const WINDOW_SIZE := Vector2(1280, 720)
const TOTAL_WAVES := 10
const MAX_HEARTS := 10
const PREP_TIME := 8.0
const INTRO_TIME := 5.0

# 蜿蜒小路：洞口(左) → 猫咖(右下)
var PATH_POINTS := PackedVector2Array([
	Vector2(40, 260), Vector2(300, 260), Vector2(300, 470), Vector2(560, 470),
	Vector2(560, 250), Vector2(830, 250), Vector2(830, 490), Vector2(1050, 490),
	Vector2(1050, 620), Vector2(1240, 620),
])

# 三只猫的站位（预置猫位）
const TOWER_SPOTS := [Vector2(230, 340), Vector2(430, 380), Vector2(620, 330)]

const NIGHT_COLOR := Color(0.16, 0.20, 0.32)
const DAWN_COLOR := Color(0.52, 0.46, 0.34)

const SFX_SHOOT := preload("res://assets/sfx/shoot.wav")
const SFX_HIT := preload("res://assets/sfx/hit.wav")
const SFX_KILL := preload("res://assets/sfx/kill.wav")
const SFX_LEVELUP := preload("res://assets/sfx/levelup.wav")
const SFX_HURT := preload("res://assets/sfx/hurt.wav")
const SFX_PICKUP := preload("res://assets/sfx/pickup.wav")
const SFX_VICTORY := preload("res://assets/sfx/victory.wav")
const SFX_GAMEOVER := preload("res://assets/sfx/gameover.wav")

const ENEMY_SCRIPT := preload("res://scripts/enemy_td.gd")
const TOWER_SCRIPT := preload("res://scripts/tower.gd")
const BURST_SCRIPT := preload("res://scripts/burst.gd")
const FLOAT_SCRIPT := preload("res://scripts/float_text.gd")

var world: Node2D
var enemy_layer: Node2D
var bullet_layer: Node2D
var fx_layer: Node2D
var hud_layer: CanvasLayer

var enemies: Array = []
var towers: Array = []
var state: String = "intro"
var wave: int = 0
var hearts: int = MAX_HEARTS
var fish: int = 0
var game_over: bool = false

var intro_timer: float = INTRO_TIME
var prep_timer: float = 0.0
var _spawn_queue: Array = []
var _spawn_timer: float = 0.0
var _shake_t: float = 0.0
var _shake_mag: float = 6.0
var _grass: Array = []
var _sfx_last: Dictionary = {}
var _auto_mode: String = ""
var _shot_at: float = 0.0   # SHOT_AT 环境变量：第 N 秒截图后退出（视觉 QA 测试后门）
var _perf_t: float = 0.0    # PERF_TEST 环境变量：跑 N 秒后打印平均 FPS 退出（性能测试后门）
var _perf_frames: int = 0
var _perf_sum: float = 0.0

# HUD
var _font: SystemFont
var wave_lbl: Label
var fish_lbl: Label
var heart_lbl: Label
var state_lbl: Label
var skill_lbl: Label
var btn_labels: Array[Label] = []
var btn_ui: Array[Button] = []
var tower_names: Array = []       # 猫名牌（world 层）
var skill_key_labels: Array = []  # 技能键标签（world 层）
var intro_lbl: Label              # 开场大字（hud 层）
var result_lbl: Label
var result_sub: Label

func _ready() -> void:
	randomize()
	if not InputMap.has_action("restart"):
		InputMap.add_action("restart")
		var ev := InputEventKey.new()
		ev.keycode = KEY_R
		InputMap.action_add_event("restart", ev)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Arial"])
	world = Node2D.new()
	world.name = "world"
	add_child(world)
	enemy_layer = Node2D.new()
	enemy_layer.name = "enemies"
	world.add_child(enemy_layer)
	bullet_layer = Node2D.new()
	bullet_layer.name = "bullets"
	world.add_child(bullet_layer)
	fx_layer = Node2D.new()
	fx_layer.name = "fx"
	world.add_child(fx_layer)
	# 草点（固定随机）
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261126
	for i in 340:
		_grass.append({
			"pos": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)),
			"size": 1.0 + rng.randf() * 2.2,
			"c": Color(0.25, 0.34, 0.15, rng.randf_range(0.25, 0.7)),
		})
	# 三只猫
	for i in 3:
		var t: Variant = TOWER_SCRIPT.new()
		world.add_child(t)
		t.setup(self, i, TOWER_SPOTS[i])
		towers.append(t)
		# 猫名牌（头顶）
		var nl := Label.new()
		nl.position = TOWER_SPOTS[i] + Vector2(-90, -56)
		nl.size = Vector2(180, 26)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_override("font", _font)
		nl.add_theme_font_size_override("font_size", 20)
		nl.text = "%s · %s" % [t.CATS[i]["name"], t.CATS[i]["role"]]
		nl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
		world.add_child(nl)
		tower_names.append(nl)
		# 技能键标签（脚下）
		var sl := Label.new()
		sl.position = TOWER_SPOTS[i] + Vector2(-90, 34)
		sl.size = Vector2(180, 22)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_override("font", _font)
		sl.add_theme_font_size_override("font_size", 16)
		world.add_child(sl)
		skill_key_labels.append(sl)
	# 猫咖名牌
	var sign := Label.new()
	sign.position = Vector2(1170, 640)
	sign.size = Vector2(140, 30)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.add_theme_font_override("font", _font)
	sign.add_theme_font_size_override("font_size", 22)
	sign.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	sign.text = "猫咖"
	world.add_child(sign)
	_build_hud()
	sfx_play("levelup")
	# 平衡性自动测试：AUTO_MODE 环境变量 = skills / full（正常游玩不存在该变量，无影响）
	_auto_mode = OS.get_environment("AUTO_MODE")
	# 视觉 QA：SHOT_AT 秒数后截图退出
	_shot_at = OS.get_environment("SHOT_AT").to_float()
	# 性能 QA：PERF_TEST 秒数后统计 FPS 退出
	_perf_t = OS.get_environment("PERF_TEST").to_float()

# 自动驾驶：skills=技能 CD 好就放；full=技能+有钱就升最便宜的猫
func _auto_drive() -> void:
	if _auto_mode == "skills" or _auto_mode == "full":
		for i in 3:
			var tw: Variant = towers[i]
			if is_instance_valid(tw) and tw._skill_timer <= 0.0:
				_on_skill(i)
	if _auto_mode == "full":
		for i in 3:
			var tw: Variant = towers[i]
			var cost: int = tw.upgrade_cost()
			if cost >= 0 and fish >= cost:
				fish -= cost
				tw.apply_upgrade()

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	wave_lbl = _mk_label(Vector2(20, 12), "第 1/10 波", 20, Color(1, 1, 0.92))
	fish_lbl = _mk_label(Vector2(200, 12), "鱼干 0", 20, Color(1.0, 0.88, 0.5))
	heart_lbl = _mk_label(Vector2(420, 12), "心 10", 20, Color(1.0, 0.55, 0.55))
	state_lbl = _mk_label(Vector2(540, 46), "", 26, Color(1, 1, 1))
	state_lbl.size = Vector2(400, 70)
	state_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 3:
		var b := Button.new()
		b.position = Vector2(20 + i * 260, 590)
		b.size = Vector2(240, 52)
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_on_upgrade_btn.bind(i))
		hud_layer.add_child(b)
		btn_ui.append(b)
		var lbl := _mk_label(Vector2(20 + i * 260, 650), "", 16, Color(0.85, 0.9, 1.0))
		btn_labels.append(lbl)
	skill_lbl = _mk_label(Vector2(20, 676), "", 16, Color(0.75, 0.85, 1.0))
	# 开场大字（intro 期间显示）
	intro_lbl = _mk_label(Vector2(390, 230), "", 30, Color(1.0, 0.95, 0.8))
	intro_lbl.size = Vector2(500, 200)
	intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_lbl.text = "三只猫同时守家，不用切换！\n\n按 1 / 2 / 3 放它们的大招\n\n点下方按钮花鱼干升级猫"
	result_lbl = _mk_label(Vector2(440, 300), "", 44, Color(1, 1, 1))
	result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_lbl.visible = false
	result_sub = _mk_label(Vector2(440, 380), "", 20, Color(1, 0.95, 0.8))
	result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_sub.visible = false

func _mk_label(pos: Vector2, txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(400, 40)
	l.text = txt
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	hud_layer.add_child(l)
	return l

# ---------- 波次 ----------

func wave_config(w: int) -> Dictionary:
	var confs := {
		1: {"count": 12, "fast_p": 0.0, "fat_p": 0.0, "big_n": 0, "interval": 1.3},
		2: {"count": 16, "fast_p": 0.10, "fat_p": 0.0, "big_n": 0, "interval": 1.15},
		3: {"count": 20, "fast_p": 0.20, "fat_p": 0.0, "big_n": 0, "interval": 1.0},
		4: {"count": 22, "fast_p": 0.20, "fat_p": 0.05, "big_n": 1, "interval": 0.95},
		5: {"count": 26, "fast_p": 0.25, "fat_p": 0.05, "big_n": 1, "interval": 0.85},
		6: {"count": 28, "fast_p": 0.25, "fat_p": 0.08, "big_n": 2, "interval": 0.8},
		7: {"count": 32, "fast_p": 0.30, "fat_p": 0.10, "big_n": 2, "interval": 0.7},
		8: {"count": 34, "fast_p": 0.30, "fat_p": 0.12, "big_n": 3, "interval": 0.65},
		9: {"count": 38, "fast_p": 0.35, "fat_p": 0.15, "big_n": 3, "interval": 0.55},
		10: {"count": 44, "fast_p": 0.35, "fat_p": 0.18, "big_n": 4, "interval": 0.45},
	}
	return confs[w]

func _start_wave(w: int) -> void:
	wave = w
	state = "wave"
	var conf: Dictionary = wave_config(w)
	_spawn_queue.clear()
	for i in conf["big_n"]:
		_spawn_queue.append(3)  # Kind.BIG
	for i in conf["count"] - conf["big_n"]:
		var r := randf()
		if r < conf["fast_p"]:
			_spawn_queue.append(1)
		elif r < conf["fast_p"] + conf["fat_p"]:
			_spawn_queue.append(2)
		else:
			_spawn_queue.append(0)
	_spawn_queue.shuffle()
	_spawn_timer = 0.6
	float_text("第 %d 波！" % wave, Vector2(640, 140), Color(1.0, 0.9, 0.5), 30, 1.2, -30.0)

func _spawn_one() -> void:
	var kind: int = _spawn_queue.pop_back()
	var e: Variant = ENEMY_SCRIPT.new()
	enemy_layer.add_child(e)
	e.setup(self, kind, wave)
	enemies.append(e)

func _wave_clear() -> void:
	fish += 5 * wave
	float_text("波次奖励 +%d 鱼干" % (5 * wave), Vector2(640, 200), Color(1.0, 0.85, 0.45), 22, 1.2, -30.0)
	sfx_play("levelup")
	if wave >= TOTAL_WAVES:
		_end_game(true)
	else:
		state = "prep"
		prep_timer = PREP_TIME

func _check_clear() -> void:
	if state == "wave" and _spawn_queue.is_empty() and enemies.is_empty():
		_wave_clear()

# ---------- 事件 ----------

func on_enemy_killed(e: Variant) -> void:
	enemies.erase(e)
	if game_over:
		return
	fish += e.fish
	fx_burst(e.global_position, Color(0.85, 0.3, 0.25), 8)
	float_text("+%d" % e.fish, e.global_position + Vector2(0, -16), Color(1.0, 0.85, 0.45), 16, 0.6, -40.0)
	sfx_play("kill")
	_check_clear()

func on_enemy_reached(e: Variant) -> void:
	if game_over:
		return
	enemies.erase(e)
	hearts -= 1
	fx_burst(e.global_position, Color(1.0, 0.35, 0.3), 12)
	float_text("-1 心", e.global_position + Vector2(0, -20), Color(1.0, 0.5, 0.45), 20, 0.8, -45.0)
	shake(0.35)
	sfx_play("hurt")
	if hearts <= 0:
		hearts = 0
		_end_game(false)

func heal_heart() -> void:
	if hearts < MAX_HEARTS:
		hearts += 1
		float_text("猫咖 +1 心", Vector2(1240, 560), Color(1.0, 0.7, 0.8), 20, 0.9, -40.0)
	else:
		fish += 30
		float_text("心已满 +30 鱼干", Vector2(1240, 560), Color(1.0, 0.85, 0.45), 20, 0.9, -40.0)

# ---------- 技能与升级 ----------

func _on_skill(idx: int) -> void:
	var t: Variant = towers[idx]
	if game_over or not is_instance_valid(t):
		return
	if t._skill_timer > 0.0:
		sfx_play("hurt")
		return
	t._skill_timer = t.skill_cd
	t.cast_skill()

func _on_upgrade_btn(idx: int) -> void:
	var t: Variant = towers[idx]
	var cost: int = t.upgrade_cost()
	if cost < 0:
		return
	if fish >= cost:
		fish -= cost
		t.apply_upgrade()
		float_text("升级成功！", t.global_position + Vector2(0, -50), Color(1.0, 0.9, 0.4), 18, 0.8, -40.0)
		fx_burst(t.global_position, Color(1.0, 0.9, 0.5), 10)
		sfx_play("pickup")
	else:
		float_text("鱼干不足", t.global_position + Vector2(0, -50), Color(1.0, 0.6, 0.5), 16, 0.7, -40.0)

# ---------- 效果 ----------

func fx_burst(pos: Vector2, col: Color, n: int) -> void:
	var b: Variant = BURST_SCRIPT.new()
	fx_layer.add_child(b)
	b.setup(pos, col, n, 160.0)

func float_text(txt: String, pos: Vector2, col: Color, sz := 18, life_s := 0.7, rise := -55.0) -> void:
	var f: Variant = FLOAT_SCRIPT.new()
	fx_layer.add_child(f)
	f.setup(pos, txt, col, sz, life_s, rise)

func shake(dur: float, mag := 6.0) -> void:
	_shake_t = maxf(_shake_t, dur)
	_shake_mag = mag

func sfx_play(which: String) -> void:
	var stream: AudioStream
	match which:
		"shoot": stream = SFX_SHOOT
		"hit": stream = SFX_HIT
		"kill": stream = SFX_KILL
		"levelup": stream = SFX_LEVELUP
		"hurt": stream = SFX_HURT
		"pickup": stream = SFX_PICKUP
		"victory": stream = SFX_VICTORY
		"gameover": stream = SFX_GAMEOVER
		_: return
	if which != "victory" and which != "gameover":
		var now: float = float(Time.get_ticks_msec())
		var min_gap: float = 0.05
		if _sfx_last.has(which) and now - _sfx_last[which] < min_gap * 1000.0:
			return
		_sfx_last[which] = now
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.stream = stream
	p.finished.connect(p.queue_free)
	p.play()

# ---------- 结束 ----------

func _end_game(win: bool) -> void:
	game_over = true
	state = "over"
	print("[RESULT] win=", win, " hearts=", hearts, " fish=", fish, " wave=", wave)
	result_lbl.visible = true
	result_sub.visible = true
	if win:
		result_lbl.text = "守到天亮！"
		result_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		result_sub.text = "猫咪们保住了猫咖！共赚 %d 鱼干\n按 R 再守一夜" % fish
		sfx_play("victory")
	else:
		result_lbl.text = "猫咖失守……"
		result_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		result_sub.text = "老鼠冲进了猫咖……\n按 R 重新来过"
		sfx_play("gameover")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _on_skill(0)
			KEY_2: _on_skill(1)
			KEY_3: _on_skill(2)

# ---------- 主循环 ----------

func _process(delta: float) -> void:
	# 视觉 QA 截图
	if _shot_at > 0.0:
		_shot_at -= delta
		if _shot_at <= 0.0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			var dir_name: String = "res://screenshots"
			if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_name)):
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_name))
			img.save_png(dir_name + "/shot.png")
			get_tree().quit()
			return
	# 性能 QA
	if _perf_t > 0.0:
		_perf_t -= delta
		_perf_frames += 1
		_perf_sum += delta
		if _perf_t <= 0.0:
			print("[PERF] avg_fps=", 1.0 / (_perf_sum / maxf(_perf_frames, 1)), " frames=", _perf_frames)
			get_tree().quit()
			return
	# 平衡性自动测试
	if _auto_mode != "" and not game_over:
		_auto_drive()
	# 震屏
	if _shake_t > 0.0:
		_shake_t -= delta
		world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_mag * exp(-_shake_t * 2.0)
	else:
		world.position = Vector2.ZERO
	# 状态机
	if not game_over:
		match state:
			"intro":
				intro_timer -= delta
				if intro_timer <= 0.0:
					_start_wave(1)
			"wave":
				if not _spawn_queue.is_empty():
					_spawn_timer -= delta
					if _spawn_timer <= 0.0:
						_spawn_one()
						_spawn_timer = wave_config(wave)["interval"]
				_check_clear()
			"prep":
				prep_timer -= delta
				if prep_timer <= 0.0:
					_start_wave(wave + 1)
	# 天色：深夜 → 黎明
	var t: float = clampf((wave - 1.0) / TOTAL_WAVES, 0.0, 1.0)
	if state == "wave":
		t = clampf((wave - 0.5) / TOTAL_WAVES, 0.0, 1.0)
	queue_redraw()
	_refresh_hud()

func _refresh_hud() -> void:
	wave_lbl.text = "第 %d/%d 波" % [maxi(wave, 1), TOTAL_WAVES]
	fish_lbl.text = "鱼干 %d" % fish
	heart_lbl.text = "心 %d" % hearts
	match state:
		"intro":
			state_lbl.text = "老鼠快来了，猫咪们各就各位！\n按 1/2/3 放技能 · 点下方按钮花鱼干升级"
		"wave":
			state_lbl.text = "第 %d 波进攻中！" % wave
		"prep":
			state_lbl.text = "第 %d 波结束 · %d 秒后下一波" % [wave, ceili(prep_timer)]
		"over":
			state_lbl.text = ""
	for i in 3:
		var tw: Variant = towers[i]
		var cost: int = tw.upgrade_cost()
		if cost >= 0:
			btn_ui[i].text = "%s Lv%d  升级 %d 鱼干" % [tw.CATS[tw.kind]["name"], tw.level, cost]
			btn_ui[i].disabled = fish < cost
		else:
			btn_ui[i].text = "%s Lv%d MAX" % [tw.CATS[tw.kind]["name"], tw.level]
			btn_ui[i].disabled = true
		var sk: Variant = tw
		if sk._skill_timer > 0.0:
			btn_labels[i].text = "%d.%s  冷却 %.0f 秒" % [i + 1, sk.CATS[sk.kind]["skill"], ceili(sk._skill_timer)]
		else:
			btn_labels[i].text = "%d.%s  就绪！(%s)" % [i + 1, sk.CATS[sk.kind]["skill"], sk.CATS[sk.kind]["skill_desc"]]
		btn_labels[i].add_theme_color_override("font_color", Color(0.6, 0.9, 0.6) if sk._skill_timer <= 0.0 else Color(0.75, 0.75, 0.8))
		# 技能键标签（猫脚下，随冷却刷新）
		if sk._skill_timer > 0.0:
			skill_key_labels[i].text = "[%d] %s · 冷却 %.0fs" % [i + 1, sk.CATS[sk.kind]["skill"], ceili(sk._skill_timer)]
			skill_key_labels[i].add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))
		else:
			skill_key_labels[i].text = "[%d] %s · 就绪！" % [i + 1, sk.CATS[sk.kind]["skill"]]
			skill_key_labels[i].add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
	skill_lbl.text = "大橘(1) 单体猛攻 · 夜瞳(2) 诅咒减速 · 云朵(3) 光环+回心    R 重开"
	intro_lbl.visible = state == "intro"

func _draw() -> void:
	# 夜色背景
	var t: float = clampf((wave - 1.0) / TOTAL_WAVES, 0.0, 1.0)
	if state == "wave":
		t = clampf((wave - 0.5) / TOTAL_WAVES, 0.0, 1.0)
	var bg: Color = NIGHT_COLOR.lerp(DAWN_COLOR, t)
	draw_rect(Rect2(0, 0, 1280, 720), bg)
	for g in _grass:
		draw_circle(g["pos"], g["size"], g["c"])
	# 蜿蜒小路
	for i in range(PATH_POINTS.size() - 1):
		var a: Vector2 = PATH_POINTS[i]
		var b: Vector2 = PATH_POINTS[i + 1]
		draw_line(a, b, Color(0.42, 0.34, 0.24), 46.0)
	for i in range(PATH_POINTS.size() - 1):
		draw_line(PATH_POINTS[i], PATH_POINTS[i + 1], Color(0.55, 0.47, 0.34), 3.0)
	# 洞口
	draw_circle(PATH_POINTS[0], 24.0, Color(0.05, 0.05, 0.08))
	draw_arc(PATH_POINTS[0], 24.0, 0, TAU, 20, Color(0.3, 0.28, 0.24), 3.0)
	# 猫咖小屋
	var house := Rect2(1150, 580, 180, 90)
	draw_rect(house, Color(0.4, 0.3, 0.2))
	draw_colored_polygon(PackedVector2Array([
		Vector2(1140, 585), Vector2(1390, 585), Vector2(1265, 520),
	]), Color(0.52, 0.3, 0.22))
	draw_rect(Rect2(1195, 610, 28, 28), Color(1.0, 0.85, 0.4))
	draw_rect(Rect2(1280, 610, 28, 28), Color(1.0, 0.85, 0.4))
