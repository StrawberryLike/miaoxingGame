extends Node2D

## 主控：世界结构、敌人波次、升级弹窗、音效、震动、HUD、结算

const WINDOW_SIZE := Vector2(1280, 720)
const GAME_DURATION := 600.0

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const ENEMY_SCRIPT := preload("res://scripts/enemy.gd")
const BULLET_SCRIPT := preload("res://scripts/bullet.gd")
const PICKUP_SCRIPT := preload("res://scripts/pickup.gd")
const BURST_SCRIPT := preload("res://scripts/burst.gd")
const FLOAT_TEXT_SCRIPT := preload("res://scripts/float_text.gd")
const BACKGROUND_SCRIPT := preload("res://scripts/background.gd")

var cjk_font: SystemFont

var world: Node2D
var enemy_layer: Node2D
var bullet_layer: Node2D
var pickup_layer: Node2D
var fx_layer: Node2D
var player: Variant

var enemies: Array = []
var bullets: Array = []
var pickups: Array = []

var elapsed := 0.0
var game_over := false
var victory := false
var kills := 0
var kill_streak := 0
var _last_kill_time := -9.0

var spawn_timer := 1.5
var big_spawn_timer := 75.0

var shake_power := 0.0
var rng := RandomNumberGenerator.new()

var hud_time: Label
var hud_level: Label
var hud_kills: Label
var hud_hp: Label
var hud_streak: Label

var levelup_layer: CanvasLayer
var levelup_panel: PanelContainer
var levelup_choices: Array = []
var _levelup_buttons: Array = []

# 音效
var sfx_shoot: Array[AudioStreamPlayer] = []
var _shoot_idx := 0
var sfx_kill: Array[AudioStreamPlayer] = []
var _kill_idx := 0
var sfx_hit: AudioStreamPlayer
var sfx_levelup: AudioStreamPlayer
var sfx_hurt: AudioStreamPlayer
var sfx_pickup: AudioStreamPlayer
var sfx_victory: AudioStreamPlayer
var sfx_gameover: AudioStreamPlayer

func _ready() -> void:
	rng.randomize()
	cjk_font = SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Arial"])
	_setup_sfx()
	_setup_world()
	_setup_hud()
	_setup_levelup_ui()
	if not InputMap.has_action("restart"):
		InputMap.add_action("restart")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_R
		InputMap.action_add_event("restart", ev)

# ---------- 初始化 ----------

func _setup_sfx() -> void:
	for i in 4:
		var p := _mk_sfx("shoot.wav", -14.0)
		sfx_shoot.append(p)
	for i in 2:
		var p := _mk_sfx("kill.wav", -10.0)
		sfx_kill.append(p)
	sfx_hit = _mk_sfx("hit.wav", -12.0)
	sfx_levelup = _mk_sfx("levelup.wav", -8.0)
	sfx_hurt = _mk_sfx("hurt.wav", -8.0)
	sfx_pickup = _mk_sfx("pickup.wav", -14.0)
	sfx_victory = _mk_sfx("victory.wav", -6.0)
	sfx_gameover = _mk_sfx("gameover.wav", -6.0)

func _mk_sfx(path: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/sfx/" + path)
	p.volume_db = db
	add_child(p)
	return p

func play_shoot() -> void:
	var p := sfx_shoot[_shoot_idx]
	_shoot_idx = (_shoot_idx + 1) % sfx_shoot.size()
	p.play()

func play_kill() -> void:
	var p := sfx_kill[_kill_idx]
	_kill_idx = (_kill_idx + 1) % sfx_kill.size()
	p.play()

func play_hit() -> void:
	if not sfx_hit.playing:
		sfx_hit.play()

func play_pickup() -> void:
	if not sfx_pickup.playing:
		sfx_pickup.play()

func play_hurt() -> void:
	sfx_hurt.play()

func _setup_world() -> void:
	world = Node2D.new()
	add_child(world)
	var bg := BACKGROUND_SCRIPT.new()
	world.add_child(bg)
	enemy_layer = Node2D.new()
	world.add_child(enemy_layer)
	bullet_layer = Node2D.new()
	world.add_child(bullet_layer)
	pickup_layer = Node2D.new()
	world.add_child(pickup_layer)
	fx_layer = Node2D.new()
	fx_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	world.add_child(fx_layer)
	player = PLAYER_SCRIPT.new()
	world.add_child(player)

func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	hud_time = _mk_label(layer, Vector2(18, 12), Vector2(340, 40), Color(1, 0.95, 0.8), 30, HORIZONTAL_ALIGNMENT_LEFT)
	hud_kills = _mk_label(layer, Vector2(18, 56), Vector2(340, 36), Color(0.85, 0.9, 0.8), 22, HORIZONTAL_ALIGNMENT_LEFT)
	hud_level = _mk_label(layer, Vector2(18, 96), Vector2(420, 34), Color(1, 0.8, 0.45), 22, HORIZONTAL_ALIGNMENT_LEFT)
	hud_hp = _mk_label(layer, Vector2(1280 - 258, 12), Vector2(240, 40), Color(1, 0.6, 0.6), 30, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_streak = _mk_label(layer, Vector2(1280 / 2.0 - 200, 12), Vector2(400, 40), Color(1, 0.65, 0.25), 26, HORIZONTAL_ALIGNMENT_CENTER)
	hud_streak.visible = false

func _mk_label(parent: Node, pos: Vector2, size: Vector2, color: Color, fsize: int, align: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.horizontal_alignment = align
	l.add_theme_font_override("font", cjk_font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	return l

func _setup_levelup_ui() -> void:
	levelup_layer = CanvasLayer.new()
	levelup_layer.layer = 30
	levelup_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	levelup_layer.visible = false
	add_child(levelup_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	levelup_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	levelup_layer.add_child(center)
	levelup_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.10, 0.15, 0.96)
	sb.border_color = Color(1, 0.7, 0.3)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 20
	sb.content_margin_bottom = 24
	levelup_panel.add_theme_stylebox_override("panel", sb)
	center.add_child(levelup_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	levelup_panel.add_child(vb)
	var title := Label.new()
	title.text = "升级！选择你的强化"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", cjk_font)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	vb.add_child(title)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)
	for i in 3:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(300, 120)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_override("font", cjk_font)
		btn.add_theme_font_size_override("font_size", 18)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.18, 0.15, 0.2)
		bs.border_color = Color(0.55, 0.45, 0.65)
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(10)
		bs.content_margin_left = 14
		bs.content_margin_right = 14
		bs.content_margin_top = 12
		bs.content_margin_bottom = 12
		btn.add_theme_stylebox_override("normal", bs)
		var bs_h := bs.duplicate()
		bs_h.bg_color = Color(0.28, 0.22, 0.33)
		bs_h.border_color = Color(1, 0.75, 0.4)
		btn.add_theme_stylebox_override("hover", bs_h)
		btn.add_theme_stylebox_override("pressed", bs_h)
		btn.pressed.connect(_on_upgrade_pressed.bind(i))
		hb.add_child(btn)
		_levelup_buttons.append(btn)

# ---------- 生成 ----------

func spawn_enemy() -> void:
	var hp_scale := 1.0 + elapsed / 180.0 * 0.6
	var kind: int
	var r := randf()
	if elapsed < 20.0:
		kind = ENEMY_SCRIPT.Kind.NORMAL
	elif elapsed < 60.0:
		kind = ENEMY_SCRIPT.Kind.FAST if r < 0.3 else ENEMY_SCRIPT.Kind.NORMAL
	else:
		if r < 0.35:
			kind = ENEMY_SCRIPT.Kind.FAST
		elif r < 0.5:
			kind = ENEMY_SCRIPT.Kind.FAT
		else:
			kind = ENEMY_SCRIPT.Kind.NORMAL
	var e := ENEMY_SCRIPT.new()
	enemy_layer.add_child(e)
	e.global_position = _spawn_edge_pos()
	e.setup(kind, hp_scale)
	enemies.append(e)

func _spawn_big() -> void:
	var hp_scale := 1.0 + elapsed / 180.0 * 0.6
	var e := ENEMY_SCRIPT.new()
	enemy_layer.add_child(e)
	e.global_position = _spawn_edge_pos()
	e.setup(ENEMY_SCRIPT.Kind.BIG, hp_scale)
	enemies.append(e)

func _spawn_edge_pos() -> Vector2:
	var side := randi() % 4
	var m := 30.0
	match side:
		0:
			return Vector2(randf_range(-m, WINDOW_SIZE.x + m), -m)
		1:
			return Vector2(randf_range(-m, WINDOW_SIZE.x + m), WINDOW_SIZE.y + m)
		2:
			return Vector2(-m, randf_range(-m, WINDOW_SIZE.y + m))
		_:
			return Vector2(WINDOW_SIZE.x + m, randf_range(-m, WINDOW_SIZE.y + m))

func spawn_bullet(pos: Vector2, vel: Vector2, dmg: float, crit: bool) -> void:
	var b := BULLET_SCRIPT.new()
	bullet_layer.add_child(b)
	b.global_position = pos
	b.setup(vel, dmg, crit)
	bullets.append(b)

func spawn_burst(pos: Vector2, color: Color, count := 10, spd := 120.0) -> void:
	var b := BURST_SCRIPT.new()
	fx_layer.add_child(b)
	b.global_position = pos
	b.setup(pos, color, count, spd)

func spawn_damage_number(pos: Vector2, txt: String, c: Color, sz := 14, life_s := 0.7, rise := -55.0) -> void:
	var ft := FLOAT_TEXT_SCRIPT.new()
	fx_layer.add_child(ft)
	ft.global_position = pos
	ft.setup(pos, txt, c, sz, life_s, rise)

func shake(power: float) -> void:
	shake_power = maxf(shake_power, power)

# ---------- 敌人击杀 ----------

func on_enemy_killed(e) -> void:
	if game_over:
		return
	enemies.erase(e)
	kills += 1
	kill_streak += 1
	_last_kill_time = elapsed
	play_kill()
	spawn_burst(e.global_position, e.color, 12, 130.0)
	if kill_streak >= 5:
		spawn_damage_number(e.global_position + Vector2(0, -20), "%d 连杀!" % kill_streak,
			Color(1, 0.62, 0.2), 24 if kill_streak >= 10 else 17, 0.9, -40.0)
		if kill_streak % 10 == 0:
			spawn_burst(player.global_position, Color(1, 0.75, 0.2), 22, 190.0)
	for i in e.exp_value:
		var p := PICKUP_SCRIPT.new()
		pickup_layer.add_child(p)
		p.global_position = e.global_position + Vector2(randf_range(-14, 14), randf_range(-14, 14))
		pickups.append(p)

# ---------- 升级 ----------

func open_levelup() -> void:
	if game_over:
		return
	sfx_levelup.play()
	var choices: Array = player.get_levelup_choices()
	if choices.is_empty():
		return
	levelup_choices = choices
	for i in 3:
		var btn: Button = _levelup_buttons[i]
		if i < choices.size():
			var c: Dictionary = choices[i]
			btn.text = c["name"] + "\n" + c["desc"]
			btn.visible = true
		else:
			btn.visible = false
	get_tree().paused = true
	levelup_layer.visible = true
	spawn_burst(player.global_position, Color(1, 0.85, 0.3), 16, 110.0)

func _on_upgrade_pressed(i: int) -> void:
	if i >= levelup_choices.size():
		return
	var c: Dictionary = levelup_choices[i]
	levelup_layer.visible = false
	get_tree().paused = false
	player.apply_upgrade(c["id"])
	spawn_damage_number(player.global_position + Vector2(0, -46), c["name"], Color(1, 0.9, 0.4), 22, 0.9)

# ---------- 主循环 ----------

func _process(delta: float) -> void:
	if shake_power > 0.1:
		shake_power *= exp(-7.0 * delta)
		world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_power
	else:
		shake_power = 0.0
		world.position = Vector2.ZERO
	if game_over:
		return
	elapsed += delta
	if elapsed - _last_kill_time > 2.0:
		kill_streak = 0
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = maxf(0.22, 1.6 - elapsed * 0.003)
		var count := 1 + int(elapsed / 25.0)
		for i in count:
			spawn_enemy()
	big_spawn_timer -= delta
	if big_spawn_timer <= 0.0:
		big_spawn_timer = 75.0
		_spawn_big()
	_update_hud()
	if elapsed >= GAME_DURATION and not game_over:
		_end_game(true)

func _update_hud() -> void:
	var mm := int(elapsed) / 60
	var ss := int(elapsed) % 60
	hud_time.text = "时间 %02d:%02d / 10:00" % [mm, ss]
	hud_kills.text = "击杀 %d" % kills
	hud_level.text = "等级 %d（还需 %d 鱼干升级）" % [player.level, max(player.exp_to_next - player.exp, 0)]
	hud_hp.text = "生命 %d / %d" % [max(player.hp, 0), player.max_hp]
	if kill_streak >= 3:
		hud_streak.text = "%d 连杀！" % kill_streak
		hud_streak.visible = true
	else:
		hud_streak.visible = false

func _end_game(win: bool) -> void:
	if game_over:
		return
	game_over = true
	victory = win
	if win:
		sfx_victory.play()
	else:
		sfx_gameover.play()
		spawn_burst(player.global_position, Color(1, 0.5, 0.3), 30, 200.0)
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var big := Label.new()
	big.text = "胜利！猫猫们守住了庭院" if win else "游戏结束，猫猫倒下了"
	big.size = Vector2(WINDOW_SIZE.x, 90)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.position = Vector2(0, WINDOW_SIZE.y / 2.0 - 80)
	big.add_theme_font_override("font", cjk_font)
	big.add_theme_font_size_override("font_size", 56)
	big.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4) if win else Color(1.0, 0.45, 0.45))
	big.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	big.add_theme_constant_override("outline_size", 10)
	layer.add_child(big)
	var sub := Label.new()
	var lv: int = player.level if is_instance_valid(player) else 1
	var mm := int(elapsed) / 60
	var ss := int(elapsed) % 60
	sub.text = "击杀 %d    等级 %d    坚持 %02d:%02d    按 R 重新开始" % [kills, lv, mm, ss]
	sub.size = Vector2(WINDOW_SIZE.x, 60)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, WINDOW_SIZE.y / 2.0 + 20)
	sub.add_theme_font_override("font", cjk_font)
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color(1, 1, 1))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	sub.add_theme_constant_override("outline_size", 6)
	layer.add_child(sub)

func _input(event: InputEvent) -> void:
	if game_over and event.is_action_pressed("restart"):
		get_tree().paused = false
		get_tree().reload_current_scene()
