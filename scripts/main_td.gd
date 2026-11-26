extends Node2D
# 《招财猫咖啡》（暂定名）v0.8 主循环：吟游之诗式防守战（GDD v4 定案）。
# 猫咖基地在上方中央，三个老鼠洞口在下方，老鼠直线扑猫咖；
# 开局 30 秒准备期拖拽布防（波间商店期也可调整），猫咪自动战斗，玩家放技能+经营阵容。
# 首发三猫 大橘/夜瞳/云朵 按 1/2/3 放大招；守 15 波天亮。

const WINDOW_SIZE := Vector2(1280, 720)
const TOTAL_WAVES := 15
const MAX_HEARTS := 10
const INTRO_TIME := 5.0
const PREP_TIME := 30.0   # 开局准备期：拖拽布防

# v0.8 防守战布局：猫咖基地门（上方中央）+ 三个老鼠洞口（下方）
const CAFE_DOOR := Vector2(640.0, 150.0)
const HOLE_POS := [
	Vector2(150.0, 660.0), Vector2(640.0, 690.0), Vector2(1130.0, 660.0),
]

# 默认布防位（拖拽前的初始站位：猫咖门前扇形，前压到中场便于拦截）
const DEFAULT_SPOTS := [
	Vector2(640.0, 430.0), Vector2(540.0, 440.0), Vector2(740.0, 440.0),
	Vector2(470.0, 480.0), Vector2(810.0, 480.0), Vector2(640.0, 500.0),
	Vector2(550.0, 540.0), Vector2(730.0, 540.0),
]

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
const CAT_UNIT_SCRIPT := preload("res://scripts/cat_unit.gd")
const BURST_SCRIPT := preload("res://scripts/burst.gd")
const FLOAT_SCRIPT := preload("res://scripts/float_text.gd")
const CAT_DATA_SCRIPT := preload("res://scripts/cat_data.gd")
const SHOP_SCRIPT := preload("res://scripts/shop_logic.gd")
const BOND_SCRIPT := preload("res://scripts/bond.gd")
const ITEM_SCRIPT := preload("res://scripts/item_data.gd")
var _item_rng := RandomNumberGenerator.new()
var _dawn_now: float = 0.0   # Boss 死后天色瞬间黎明（>0 时 _draw 用全亮）
var _spam_spawn: bool = false  # SPAM 测试后门：出兵加速

var world: Node2D
var enemy_layer: Node2D
var bullet_layer: Node2D
var fx_layer: Node2D
var hud_layer: CanvasLayer
var shop_layer: CanvasLayer

var enemies: Array = []
var roster: Array = []          # 上阵猫 id（顺序=站位）
var cat_units: Array = []       # 对应 CatUnit 实例
var slots_cap: int = 3          # 咖位
var state: String = "menu"
var wave: int = 0
var hearts: int = MAX_HEARTS
var fish: int = 0
var game_over: bool = false

var intro_timer: float = INTRO_TIME
var prep_timer: float = PREP_TIME
var _drag_cat: Variant = null      # 拖拽中的猫（布防）
var _drag_off: Vector2 = Vector2.ZERO
var _spawn_queue: Array = []
var _spawn_timer: float = 0.0
var _shake_t: float = 0.0
var _shake_mag: float = 6.0
var _grass: Array = []
# v0.7.5 场景真背景精灵（AI 生成；路径仍程序绘制保证对齐）
var _bg_grass: Sprite2D = null
var _bg_house: Sprite2D = null
var _bg_hole: Sprite2D = null
var _has_ai_bg: bool = false  # 新版 AI 战场背景已挂载（_draw 省略程序小屋/草点）
var _sfx_last: Dictionary = {}
var _auto_mode: String = ""
var _shot_at: float = 0.0   # SHOT_AT 环境变量：第 N 秒截图后退出（视觉 QA 后门）
var _state_dbg_t: int = 0    # STATE_FILE 调试计数器
var _perf_t: float = 0.0    # PERF_TEST 环境变量：跑 N 秒后打印平均 FPS 退出（性能后门）
var _perf_frames: int = 0
var _perf_sum: float = 0.0

# 商店状态
var shop_slots: Array = []          # 3 个猫 id（"" = 空格）
var shop_btns: Array[Button] = []
var shop_icons: Array[TextureRect] = []
var shop_cards: Array[Panel] = []     # v0.9 立式卡牌边框（稀有度配色）
var shop_card_names: Array[Label] = []
var shop_card_roles: Array[Label] = []
var shop_card_costs: Array[Label] = []
var shop_card_stars: Array[Label] = []
var card_flip: Array[float] = [0.0, 0.0, 0.0]  # 翻面动画剩余时间（>0 = 翻面中）
var refresh_btn: Button
var expand_btn: Button
var start_btn: Button
var shop_title: Label
var _ssr_seen: bool = false
var _shop_rng := RandomNumberGenerator.new()

# 羁绊
var _bond_effects: Dictionary = {}
var _bond_active: Array = []

# HUD
var skill_btns: Array[Button] = []     # v0.9 底部技能圆头像按钮（点击=放技能）
var skill_cds: Array[ProgressBar] = [] # 按钮下冷却条
var _banner_t: float = 0.0             # 波次横幅弹跳动画剩余时间
var _font: SystemFont
var wave_lbl: Label
var fish_lbl: Label
var heart_lbl: Label
var state_lbl: Label
var roster_lbl: Label
var bond_lbl: Label
var skill_lbl: Label
var skill_key_labels: Array = []
var intro_lbl: Label
var result_lbl: Label
var result_sub: Label
var result_btn: Button
var kills: int = 0  # v0.9 本局击杀（结算统计）

func _ready() -> void:
	randomize()
	_shop_rng.seed = randi()
	if not InputMap.has_action("restart"):
		InputMap.add_action("restart")
		var ev := InputEventKey.new()
		ev.keycode = KEY_R
		InputMap.action_add_event("restart", ev)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Arial"])
	# v0.9 lo-fi BGM（程序合成 32s 循环，菜单+战斗共用一首）
	if ResourceLoader.exists("res://assets/music/night_bgm.wav"):
		_bgm = AudioStreamPlayer.new()
		_bgm.stream = load("res://assets/music/night_bgm.wav")
		_bgm.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_bgm.volume_db = -8.0
		add_child(_bgm)
		_bgm.play()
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261126
	for i in 340:
		_grass.append({
			"pos": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)),
			"size": 1.0 + rng.randf() * 2.2,
			"c": Color(0.25, 0.34, 0.15, rng.randf_range(0.25, 0.7)),
		})
	# 首发三猫（Q2 定案：固定 大橘+夜瞳+云朵）
	_build_menu()  # v0.9 主菜单
	_build_hud()  # 先建 HUD：名牌挂在 hud_layer 上
	for id in ["daju", "yetong", "yunduo"]:
		_add_cat_to_roster(id)
	# v0.8 防守战背景：优先挂载新版 AI 战场背景（上方小屋+下方三洞口构图，z=-10 全图）；
	# 挂上后程序绘制的小屋/草点跳过，只保留游戏对齐层（三洞圆/门垫光区）
	if ResourceLoader.exists("res://assets/sprites/bg_grass.png"):
		_bg_grass = Sprite2D.new()
		_bg_grass.texture = load("res://assets/sprites/bg_grass.png")
		_bg_grass.position = Vector2(640, 360)
		_bg_grass.centered = true
		_bg_grass.z_index = -10
		world.add_child(_bg_grass)
		_has_ai_bg = true
	if not _has_ai_bg and ResourceLoader.exists("res://assets/sprites/bg_hole.png"):
		for hp in HOLE_POS:
			var h2 := Sprite2D.new()
			h2.texture = load("res://assets/sprites/bg_hole.png")
			h2.position = hp + Vector2(0, 24)
			h2.scale = Vector2(0.42, 0.42)
			h2.z_index = 2
			world.add_child(h2)
		_bg_hole = null  # 三洞口独立精灵（_update_scene_tint 不需要单例）
	if not _has_ai_bg and ResourceLoader.exists("res://assets/sprites/bg_house.png"):
		_bg_house = Sprite2D.new()
		_bg_house.texture = load("res://assets/sprites/bg_house.png")
		_bg_house.position = CAFE_DOOR + Vector2(0, -70)
		_bg_house.scale = Vector2(0.9, 0.9)
		_bg_house.z_index = 2
		world.add_child(_bg_house)
	# 猫咖名牌
	var sign := Label.new()
	sign.position = CAFE_DOOR + Vector2(-70, -168)
	sign.size = Vector2(140, 30)
	sign.z_index = 3
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.add_theme_font_override("font", _font)
	sign.add_theme_font_size_override("font_size", 22)
	sign.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	sign.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.9))
	sign.add_theme_constant_override("outline_size", 4)
	sign.text = "猫咖"
	world.add_child(sign)
	_build_shop()
	_recompute_bonds()
	sfx_play("levelup")
	_auto_mode = OS.get_environment("AUTO_MODE")
	_shot_at = OS.get_environment("SHOT_AT").to_float()
	_perf_t = OS.get_environment("PERF_TEST").to_float()
	# WARP_WAVE 测试后门：直接跳到第 N 波（跳过 intro 与前置波次，配 SHOT_AT 短时截图用）
	var warp_w: int = OS.get_environment("WARP_WAVE").to_int()
	_spam_spawn = OS.get_environment("SPAM") != ""
	if warp_w > 0:
		fish += 30 * warp_w
		_start_wave(warp_w)

# ---------- 阵容与羁绊 ----------

func _add_cat_to_roster(id: String) -> void:
	var cu: Variant = CAT_UNIT_SCRIPT.new()
	world.add_child(cu)
	cu.setup(self, id, DEFAULT_SPOTS[roster.size()])
	roster.append(id)
	cat_units.append(cu)
	# 猫名牌（挂在 HUD 层：永远浮在世界之上，不受战斗特效/半透明面板压暗）
	var nl := Label.new()
	nl.position = cu.global_position + Vector2(-90, -72)
	nl.size = Vector2(180, 26)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.add_theme_font_override("font", _font)
	nl.add_theme_font_size_override("font_size", 20)
	nl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	nl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.9))
	nl.add_theme_constant_override("outline_size", 3)
	nl.text = "%s · %s" % [CAT_DATA_SCRIPT.CATS[id]["name"], CAT_DATA_SCRIPT.ROLE_NAMES[CAT_DATA_SCRIPT.CATS[id]["role"]]]
	hud_layer.add_child(nl)
	cu.set_meta("name_lbl", nl)

func _recompute_bonds() -> void:
	var r: Dictionary = BOND_SCRIPT.compute(roster)
	var old: Array = _bond_active.duplicate()
	_bond_active = r["active"]
	_bond_effects = r["effects"]
	for cu in cat_units:
		if is_instance_valid(cu):
			cu.apply_bonds(_bond_effects)
	_bond_text()
	# 新激活的羁绊全局提示（初始三猫不算）
	if state != "intro" and not game_over:
		for key in _bond_active:
			if not old.has(key):
				float_text("羁绊激活！%s" % BOND_SCRIPT.BOND_DESCS.get(key, key), Vector2(640, 250), Color(1.0, 0.9, 0.4), 20, 1.6, -30.0)

func _bond_text() -> String:
	var parts: Array = []
	for key in _bond_active:
		parts.append(BOND_SCRIPT.BOND_DESCS.get(key, key))
	return " · ".join(parts)

# ---------- 自动驾驶（平衡测试） ----------

func _auto_drive() -> void:
	if state == "menu":
		_start_game()  # v0.9 自动驾驶从主菜单点开始
		return
	if state == "prep":
		_start_wave(1)  # 自动驾驶跳过 30 秒布防
		return
	if _auto_mode == "passive":
		if state == "shop":
			_start_next_wave()  # 被动档：只开波，不买猫不放技能（挂机难度基线）
		return
	if _auto_mode == "skills" or _auto_mode == "full":
		for i in roster.size():
			var cu: Variant = cat_units[i]
			if is_instance_valid(cu) and cu._skill_timer <= 0.0:
				_on_skill(i)
	if _auto_mode == "skills":
		if state == "shop":
			_start_next_wave()  # skills 档：只放技能不买猫，商店期自动开波
	if _auto_mode == "full":
		if state == "shop":
			# 自动买：依次尝试 3 格中买得起的
			for i in 3:
				if shop_slots[i] != "" and _can_afford_slot(i):
					_buy_slot(i)
			# 有钱就扩容
			var ec: int = 99999
			if slots_cap - 3 < SHOP_SCRIPT.SLOT_COST.size():
				ec = SHOP_SCRIPT.SLOT_COST[slots_cap - 3]
			if slots_cap < 8 and fish >= ec:
				_expand_slots()
			_start_next_wave()

func _can_afford_slot(i: int) -> bool:
	var id: String = shop_slots[i]
	var cost: int = SHOP_SCRIPT.cat_cost(CAT_DATA_SCRIPT.CATS[id]["rarity"])
	return fish >= cost

# ---------- HUD ----------

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	wave_lbl = _mk_label(Vector2(20, 12), "第 1/15 波", 20, Color(1, 1, 0.92))
	fish_lbl = _mk_label(Vector2(200, 12), "鱼干 0", 20, Color(1.0, 0.88, 0.5))
	heart_lbl = _mk_label(Vector2(420, 12), "心 10", 20, Color(1.0, 0.55, 0.55))
	state_lbl = _mk_label(Vector2(540, 46), "", 26, Color(1, 1, 1))
	state_lbl.size = Vector2(400, 70)
	state_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	roster_lbl = _mk_label(Vector2(20, 630), "", 17, Color(0.85, 0.9, 1.0))
	roster_lbl.size = Vector2(800, 60)
	roster_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bond_lbl = _mk_label(Vector2(860, 630), "", 16, Color(1.0, 0.9, 0.6))
	bond_lbl.size = Vector2(400, 60)
	bond_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_lbl = _mk_label(Vector2(20, 690), "", 16, Color(0.75, 0.85, 1.0))
	# v0.9 底部技能圆头像按钮（最多 8 只猫，点击=放大招，冷却条在按钮下方）
	for i in 8:
		var b := Button.new()
		b.position = Vector2(44 + i * 74, 644)
		b.size = Vector2(56, 56)
		b.flat = true
		b.expand_icon = true
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.13, 0.14, 0.2, 0.85)
		bsb.border_color = Color(0.75, 0.65, 0.4, 0.9)
		bsb.set_border_width_all(2)
		bsb.set_corner_radius_all(28)
		b.add_theme_stylebox_override("normal", bsb)
		b.add_theme_stylebox_override("hover", bsb)
		b.add_theme_stylebox_override("pressed", bsb)
		b.pressed.connect(_on_skill.bind(i))
		hud_layer.add_child(b)
		skill_btns.append(b)
		var pb := ProgressBar.new()
		pb.position = Vector2(46 + i * 74, 702)
		pb.size = Vector2(52, 4)
		pb.min_value = 0.0
		pb.max_value = 1.0
		pb.show_percentage = false
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.05, 0.05, 0.1, 0.9)
		psb.set_corner_radius_all(2)
		var psbf := StyleBoxFlat.new()
		psbf.bg_color = Color(1.0, 0.85, 0.3, 0.95)
		psbf.set_corner_radius_all(2)
		pb.add_theme_stylebox_override("background", psb)
		pb.add_theme_stylebox_override("fill", psbf)
		hud_layer.add_child(pb)
		skill_cds.append(pb)
	intro_lbl = _mk_label(Vector2(390, 230), "", 30, Color(1.0, 0.95, 0.8))
	intro_lbl.size = Vector2(500, 200)
	intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_lbl.text = "老鼠夜袭猫咖！守住 15 波！\n\n拖拽猫咪布置防线（准备期 30 秒）\n\n波间商店：抽猫 · 升星 · 扩容\n按 1-8 放大招（对应招募顺序）"
	result_lbl = _mk_label(Vector2(440, 300), "", 44, Color(1, 1, 1))
	result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_lbl.visible = false
	result_sub = _mk_label(Vector2(440, 380), "", 20, Color(1, 0.95, 0.8))
	result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_sub.visible = false
	result_btn = Button.new()  # v0.9 结算按钮
	result_btn.position = Vector2(540, 470)
	result_btn.size = Vector2(200, 50)
	result_btn.add_theme_font_override("font", _font)
	result_btn.add_theme_font_size_override("font_size", 20)
	var rbsb := StyleBoxFlat.new()
	rbsb.bg_color = Color(0.32, 0.26, 0.16, 0.95)
	rbsb.border_color = Color(0.85, 0.72, 0.42, 1.0)
	rbsb.set_border_width_all(2)
	rbsb.set_corner_radius_all(12)
	result_btn.add_theme_stylebox_override("normal", rbsb)
	result_btn.add_theme_stylebox_override("hover", rbsb)
	result_btn.add_theme_stylebox_override("pressed", rbsb)
	result_btn.text = "再守一夜"
	result_btn.visible = false
	result_btn.pressed.connect(func() -> void: get_tree().reload_current_scene())
	hud_layer.add_child(result_btn)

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

# ---------- 商店 ----------

# 主菜单（v0.9）
var menu_layer: CanvasLayer
var menu_bg: TextureRect
var _bgm: AudioStreamPlayer

func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 30
	add_child(menu_layer)
	# 背景：优先 AI 猫咖夜景图，否则程序绘制
	menu_bg = TextureRect.new()
	menu_bg.position = Vector2(0, 0)
	menu_bg.size = Vector2(1280, 720)
	menu_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/sprites/bg_menu.png"):
		menu_bg.texture = load("res://assets/sprites/bg_menu.png")
	else:
		menu_bg.texture = null
		var fb := ColorRect.new()
		fb.position = Vector2.ZERO
		fb.size = Vector2(1280, 720)
		fb.color = Color(0.08, 0.1, 0.18)
		menu_layer.add_child(fb)
	menu_layer.add_child(menu_bg)
	var dim := ColorRect.new()
	dim.position = Vector2(0, 0)
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.06, 0.3)
	menu_layer.add_child(dim)
	# Logo
	var logo := Label.new()
	logo.position = Vector2(0, 150)
	logo.size = Vector2(1280, 90)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font", _font)
	logo.add_theme_font_size_override("font_size", 64)
	logo.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	logo.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.02, 0.95))
	logo.add_theme_constant_override("outline_size", 8)
	logo.text = "招财猫咖啡"
	menu_layer.add_child(logo)
	var sub := Label.new()
	sub.position = Vector2(0, 250)
	sub.size = Vector2(1280, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", _font)
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
	sub.text = "招募猫咪军团，守住猫咖的 15 个夜晚"
	menu_layer.add_child(sub)
	# 三按钮
	var start_b := _mk_menu_btn(Vector2(490, 330), "开始守夜")
	start_b.pressed.connect(_start_game)
	var dex_b := _mk_menu_btn(Vector2(490, 410), "猫咪图鉴 · 敬请期待")
	dex_b.disabled = true
	var cafe_b := _mk_menu_btn(Vector2(490, 490), "经营猫咖 · 敬请期待")
	cafe_b.disabled = true
	var ver := Label.new()
	ver.position = Vector2(0, 690)
	ver.size = Vector2(1280, 20)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_override("font", _font)
	ver.add_theme_font_size_override("font_size", 13)
	ver.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	ver.text = "v0.9 开发中 · 每局 15 波约 20 分钟 · R 键随时重开"
	menu_layer.add_child(ver)

func _mk_menu_btn(pos: Vector2, txt: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(300, 56)
	b.text = txt
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 22)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.32, 0.26, 0.16, 0.92)
	bsb.border_color = Color(0.85, 0.72, 0.42, 1.0)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(14)
	var bsbh := StyleBoxFlat.new()
	bsbh.bg_color = Color(0.42, 0.34, 0.2, 0.95)
	bsbh.border_color = Color(1.0, 0.85, 0.5, 1.0)
	bsbh.set_border_width_all(2)
	bsbh.set_corner_radius_all(14)
	var bsd := StyleBoxFlat.new()
	bsd.bg_color = Color(0.15, 0.15, 0.2, 0.85)
	bsd.border_color = Color(0.4, 0.4, 0.45, 1.0)
	bsd.set_border_width_all(2)
	bsd.set_corner_radius_all(14)
	b.add_theme_stylebox_override("normal", bsb)
	b.add_theme_stylebox_override("hover", bsbh)
	b.add_theme_stylebox_override("pressed", bsbh)
	b.add_theme_stylebox_override("disabled", bsd)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.55))
	menu_layer.add_child(b)
	return b

func _start_game() -> void:
	sfx_play("pickup")  # v0.9 菜单按钮点击音
	menu_layer.visible = false
	state = "intro"
	intro_timer = 5.0

func _build_shop() -> void:
	shop_layer = CanvasLayer.new()
	shop_layer.layer = 20
	add_child(shop_layer)
	var panel := Panel.new()
	panel.position = Vector2(290, 140)
	panel.size = Vector2(700, 420)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.13, 0.82)
	sb.border_color = Color(0.75, 0.65, 0.4, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	shop_layer.add_child(panel)
	shop_title = Label.new()
	shop_title.position = Vector2(300, 150)
	shop_title.size = Vector2(680, 34)
	shop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_title.add_theme_font_override("font", _font)
	shop_title.add_theme_font_size_override("font_size", 22)
	shop_title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	shop_layer.add_child(shop_title)
	# v0.9 立式卡牌：立绘 + 名字 + 职业稀有度 + 费用 + 升星角标，边框按稀有度配色
	for i in 3:
		var cx: float = 320.0 + i * 220.0
		var card := Panel.new()
		card.position = Vector2(cx + 8, 186)
		card.size = Vector2(160, 208)
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.13, 0.14, 0.2, 0.95)
		csb.border_color = Color(0.6, 0.6, 0.6, 1.0)
		csb.set_border_width_all(3)
		csb.set_corner_radius_all(10)
		card.add_theme_stylebox_override("panel", csb)
		shop_layer.add_child(card)
		shop_cards.append(card)
		var icon := TextureRect.new()
		icon.position = Vector2(cx + 26, 192)
		icon.size = Vector2(124, 104)
		icon.expand_mode = TextureRect.EXPAND_KEEP_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shop_layer.add_child(icon)
		shop_icons.append(icon)
		var nm := _mk_shop_label(Vector2(cx + 8, 300), 160, 20, Color(1, 1, 1))
		shop_card_names.append(nm)
		var rl := _mk_shop_label(Vector2(cx + 8, 326), 160, 15, Color(0.8, 0.85, 0.95))
		shop_card_roles.append(rl)
		var ct := _mk_shop_label(Vector2(cx + 8, 354), 160, 18, Color(1.0, 0.88, 0.5))
		shop_card_costs.append(ct)
		var st := _mk_shop_label(Vector2(cx + 96, 186), 64, 15, Color(1.0, 0.9, 0.4))
		shop_card_stars.append(st)
		var b := Button.new()
		b.position = Vector2(cx + 8, 186)
		b.size = Vector2(160, 208)
		b.flat = true
		b.pressed.connect(_buy_slot.bind(i))
		shop_layer.add_child(b)
		shop_btns.append(b)
	refresh_btn = _mk_shop_btn(Vector2(320, 408), Vector2(200, 44), "刷新")
	refresh_btn.pressed.connect(_refresh_shop)
	expand_btn = _mk_shop_btn(Vector2(540, 408), Vector2(200, 44), "扩容咖位")
	expand_btn.pressed.connect(_expand_slots)
	start_btn = _mk_shop_btn(Vector2(760, 408), Vector2(200, 44), "开始")
	start_btn.pressed.connect(_start_next_wave)
	shop_layer.visible = false

func _mk_shop_label(pos: Vector2, w: float, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(w, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	shop_layer.add_child(l)
	return l

func _mk_shop_btn(pos: Vector2, sz: Vector2, txt: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.text = txt
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 17)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.32, 0.26, 0.16, 0.95)
	bsb.border_color = Color(0.75, 0.65, 0.4, 1.0)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", bsb)
	b.add_theme_stylebox_override("hover", bsb)
	b.add_theme_stylebox_override("pressed", bsb)
	b.add_theme_stylebox_override("disabled", bsb)
	shop_layer.add_child(b)
	return b

func _open_shop() -> void:
	state = "shop"
	shop_layer.visible = true
	_refresh_shop(false)  # 首次免费刷新

func _refresh_shop(charge := true) -> void:
	if charge:
		var cost: int = SHOP_SCRIPT.refresh_cost(wave)
		if fish < cost:
			float_text("鱼干不足，刷新要 %d" % cost, Vector2(640, 330), Color(1.0, 0.6, 0.5), 18, 0.8, -40.0)
			return
		fish -= cost
		sfx_play("pickup")
	# v0.7：图鉴池=全部 15 只猫（领养解锁的图鉴系统 v0.8 猫咖 meta 再做）
	shop_slots = SHOP_SCRIPT.roll_slots(CAT_DATA_SCRIPT.CATS.keys(), CAT_DATA_SCRIPT.CATS, _shop_rng, _ssr_seen, wave)
	for i in 3:
		var id: String = shop_slots[i]
		if CAT_DATA_SCRIPT.CATS[id]["rarity"] == "SSR":
			_ssr_seen = true
	_shop_update_ui()
	for i in 3:
		card_flip[i] = 0.28  # v0.9 翻面动画

func _shop_update_ui() -> void:
	shop_title.text = "猫咖门口 · 第 %d 波结束 · 鱼干 %d" % [maxi(wave, 0), fish]
	for i in 3:
		var id: String = shop_slots[i]
		var card: Panel = shop_cards[i]
		var nm: Label = shop_card_names[i]
		var rl: Label = shop_card_roles[i]
		var ct: Label = shop_card_costs[i]
		var st: Label = shop_card_stars[i]
		var b: Button = shop_btns[i]
		var ic: TextureRect = shop_icons[i]
		if id == "":
			b.disabled = true
			ic.texture = null
			nm.text = ""
			rl.text = ""
			ct.text = ""
			st.text = ""
			card.visible = false
			continue
		card.visible = true
		var conf: Dictionary = CAT_DATA_SCRIPT.CATS[id]
		var rarity: String = conf["rarity"]
		var csb: StyleBoxFlat = card.get_theme_stylebox("panel")
		match rarity:
			"SSR":
				csb.border_color = Color(1.0, 0.78, 0.25, 1.0)
				csb.bg_color = Color(0.2, 0.17, 0.08, 0.95)
			"SR":
				csb.border_color = Color(0.45, 0.62, 1.0, 1.0)
				csb.bg_color = Color(0.09, 0.12, 0.22, 0.95)
			_:
				csb.border_color = Color(0.62, 0.62, 0.62, 1.0)
				csb.bg_color = Color(0.13, 0.14, 0.2, 0.95)
		var tex_path: String = "res://assets/sprites/cat_" + id + ".png"
		ic.texture = load(tex_path) if ResourceLoader.exists(tex_path) else null
		var cost: int = SHOP_SCRIPT.cat_cost(rarity)
		var owned: int = 0
		var cu: Variant = null
		for j in roster.size():
			if roster[j] == id:
				owned += 1
				cu = cat_units[j]
		nm.text = conf["name"]
		rl.text = "%s · %s" % [CAT_DATA_SCRIPT.ROLE_NAMES[conf["role"]], CAT_DATA_SCRIPT.RARITY_NAMES[rarity]]
		ct.text = "%d 鱼干 · %s" % [cost, "升星" if owned > 0 else "新猫"]
		st.text = "★%d" % cu.star if cu != null and is_instance_valid(cu) else ""
		b.disabled = fish < cost
	var rc: int = SHOP_SCRIPT.refresh_cost(wave)
	refresh_btn.text = "刷新 %d 鱼干" % rc
	refresh_btn.disabled = fish < rc
	var ec: int = 99999
	if slots_cap - 3 < SHOP_SCRIPT.SLOT_COST.size():
		ec = SHOP_SCRIPT.SLOT_COST[slots_cap - 3]
	expand_btn.text = "扩容咖位 %d 鱼干" % ec if slots_cap < 8 else "咖位已满"
	expand_btn.disabled = fish < ec or slots_cap >= 8
	start_btn.text = "开始第 %d 波" % (wave + 1)

func _buy_slot(i: int) -> void:
	if state != "shop":
		return
	var id: String = shop_slots[i]
	if id == "":
		return
	var conf: Dictionary = CAT_DATA_SCRIPT.CATS[id]
	var cost: int = SHOP_SCRIPT.cat_cost(conf["rarity"])
	if fish < cost:
		return
	var owned_idx: int = -1
	for j in roster.size():
		if roster[j] == id:
			owned_idx = j
			break
	if owned_idx >= 0:
		# 同名 = 升星
		var cu: Variant = cat_units[owned_idx]
		if cu.star >= SHOP_SCRIPT.STAR_MAX:
			float_text("%s 已满星！" % conf["name"], Vector2(640, 330), Color(1.0, 0.85, 0.5), 18, 0.8, -40.0)
			return
		fish -= cost
		cu.star_up()
		float_text("%s 升星！★%d" % [conf["name"], cu.star], cu.global_position + Vector2(0, -50), Color(1.0, 0.9, 0.4), 18, 0.8, -40.0)
		fx_burst(cu.global_position, Color(1.0, 0.9, 0.5), 10)
		sfx_play("pickup")
		shop_slots[i] = ""
	else:
		if roster.size() >= slots_cap:
			float_text("咖位已满，先扩容！", Vector2(640, 330), Color(1.0, 0.6, 0.5), 18, 0.8, -40.0)
			return
		fish -= cost
		_add_cat_to_roster(id)
		float_text("%s 加入猫咖！" % conf["name"], Vector2(640, 330), Color(1.0, 0.9, 0.4), 20, 1.0, -40.0)
		fx_burst(DEFAULT_SPOTS[roster.size() - 1], Color(1.0, 0.9, 0.5), 12)
		sfx_play("pickup")
		shop_slots[i] = ""
	_recompute_bonds()
	_shop_update_ui()

func _expand_slots() -> void:
	var ec: int = 99999
	if slots_cap - 3 < SHOP_SCRIPT.SLOT_COST.size():
		ec = SHOP_SCRIPT.SLOT_COST[slots_cap - 3]
	if slots_cap >= 8 or fish < ec:
		return
	fish -= ec
	slots_cap += 1
	float_text("咖位 +1（%d/%d）" % [slots_cap, 8], Vector2(640, 330), Color(1.0, 0.9, 0.4), 20, 1.0, -40.0)
	sfx_play("pickup")
	_shop_update_ui()

func _start_next_wave() -> void:
	if state != "shop":
		return
	shop_layer.visible = false
	_start_wave(wave + 1)

# ---------- 波次 ----------

func _start_prep() -> void:
	state = "prep"
	prep_timer = PREP_TIME
	float_text("布防时间 %d 秒：拖拽猫咪到防线位置！" % int(PREP_TIME), Vector2(640, 260), Color(1.0, 0.95, 0.7), 22, 1.5, -30.0)

func wave_config(w: int) -> Dictionary:
	var confs := {
		1: {"count": 8, "fast_p": 0.0, "fat_p": 0.0, "big_n": 0, "interval": 1.6},
		2: {"count": 12, "fast_p": 0.10, "fat_p": 0.0, "big_n": 0, "interval": 1.4},
		3: {"count": 16, "fast_p": 0.20, "fat_p": 0.0, "big_n": 0, "interval": 1.2},
		4: {"count": 20, "fast_p": 0.20, "fat_p": 0.05, "big_n": 1, "interval": 1.1},
		5: {"count": 24, "fast_p": 0.25, "fat_p": 0.05, "big_n": 1, "interval": 0.95},
		6: {"count": 28, "fast_p": 0.25, "fat_p": 0.08, "big_n": 2, "interval": 0.8},
		7: {"count": 32, "fast_p": 0.30, "fat_p": 0.10, "big_n": 2, "interval": 0.7},
		8: {"count": 34, "fast_p": 0.30, "fat_p": 0.12, "big_n": 3, "interval": 0.65},
		9: {"count": 38, "fast_p": 0.35, "fat_p": 0.15, "big_n": 3, "interval": 0.55},
		10: {"count": 44, "fast_p": 0.35, "fat_p": 0.18, "big_n": 4, "interval": 0.45},
		11: {"count": 48, "fast_p": 0.38, "fat_p": 0.20, "big_n": 4, "interval": 0.45},
		12: {"count": 52, "fast_p": 0.40, "fat_p": 0.22, "big_n": 5, "interval": 0.42},
		13: {"count": 56, "fast_p": 0.42, "fat_p": 0.25, "big_n": 5, "interval": 0.40},
		14: {"count": 60, "fast_p": 0.45, "fat_p": 0.28, "big_n": 6, "interval": 0.38},
		15: {"count": 66, "fast_p": 0.45, "fat_p": 0.30, "big_n": 7, "interval": 0.35},
	}
	return confs[w]

func _start_wave(w: int) -> void:
	wave = w
	state = "wave"
	_banner_t = 0.5  # v0.9 波次横幅弹跳
	var conf: Dictionary = wave_config(w)
	_spawn_queue.clear()
	for i in conf["big_n"]:
		_spawn_queue.append(3)  # Kind.BIG
	var n_rest: int = conf["count"] - conf["big_n"]
	# v0.7 精英权重：钻地鼠 5 波起 5-8%、举盾鼠 7 波起 6-10%
	var burrow_p := 0.0
	var shield_p := 0.0
	if w >= 5:
		burrow_p = 0.05 + 0.03 * clampf((w - 5) / 10.0, 0.0, 1.0)
	if w >= 7:
		shield_p = 0.06 + 0.04 * clampf((w - 7) / 8.0, 0.0, 1.0)
	var n_burrow := int(round(n_rest * burrow_p))
	var n_shield := int(round(n_rest * shield_p))
	for i in n_burrow:
		_spawn_queue.append(4)  # Kind.BURROW
	for i in n_shield:
		_spawn_queue.append(5)  # Kind.SHIELD
	for i in n_rest - n_burrow - n_shield:
		var r := randf()
		if r < conf["fast_p"]:
			_spawn_queue.append(1)
		elif r < conf["fast_p"] + conf["fat_p"]:
			_spawn_queue.append(2)
		else:
			_spawn_queue.append(0)
	_spawn_queue.shuffle()
	# v0.7 Boss：第 5/10/15 波压轴
	if w == 5 or w == 10 or w == 15:
		_spawn_queue.append(6)  # Kind.BOSS（shuffle 后追加=最后出场）
	_spawn_timer = 0.6
	float_text("第 %d 波！" % wave, Vector2(640, 140), Color(1.0, 0.9, 0.5), 30, 1.2, -30.0)

func _spawn_one(force_kind: int = -1, p_wave: int = -1) -> void:
	var kind: int = _spawn_queue.pop_back() if (force_kind < 0 and not _spawn_queue.is_empty()) else force_kind
	var e: Variant = ENEMY_SCRIPT.new()
	enemy_layer.add_child(e)
	# v0.8 防守战：洞口渐进——前 2 波正下、3/4 波单边、第 5 波起三洞齐开（Boss 固定正下）
	var spawn_pos: Vector2 = HOLE_POS[1]
	if kind != 6:
		var pool: Array = [1]
		if wave == 3:
			pool = [0, 1]
		elif wave == 4:
			pool = [1, 2]
		elif wave >= 5:
			pool = [0, 1, 2]
		spawn_pos = HOLE_POS[pool[randi_range(0, pool.size() - 1)]]
	e.setup(self, kind, p_wave if p_wave >= 0 else wave, spawn_pos)
	enemies.append(e)
	if kind == 6:
		shake(0.8)
		float_text("鼠王来袭！！", Vector2(640, 160), Color(1.0, 0.4, 0.25), 34, 1.5, -30.0)
		sfx_play("hurt")
		print("[BOSS] wave=%d spawned" % wave)

func _wave_clear() -> void:
	fish += 5 * wave
	float_text("波次奖励 +%d 鱼干" % (5 * wave), Vector2(640, 200), Color(1.0, 0.85, 0.45), 22, 1.2, -30.0)
	sfx_play("levelup")
	if wave >= TOTAL_WAVES:
		_end_game(true)
	else:
		_open_shop()

func _check_clear() -> void:
	if state == "wave" and _spawn_queue.is_empty() and enemies.is_empty():
		_wave_clear()

# ---------- 事件 ----------

func on_enemy_killed(e: Variant) -> void:
	enemies.erase(e)
	if game_over:
		return
	kills += 1  # v0.9 结算统计
	fish += e.fish
	fx_burst(e.global_position, Color(0.85, 0.3, 0.25), 8)
	float_text("+%d" % e.fish, e.global_position + Vector2(0, -16), Color(1.0, 0.85, 0.45), 16, 0.6, -40.0)
	sfx_play("kill")
	# v0.7 装备掉落：Boss 必掉（紫 25%）、普通鼠 0.5% 白
	var item: Dictionary = {}
	if e.kind == 6:
		var tier: int = 2 if randf() < 0.25 else (1 if randf() < 0.5 else 0)
		item = ITEM_SCRIPT.roll(_item_rng, tier)
		# Boss 倒下：天色瞬间黎明
		_dawn_now = 1.0
		shake(0.6)
		float_text("鼠王倒下，天亮了！", Vector2(640, 200), Color(1.0, 0.95, 0.7), 26, 1.6, -30.0)
		print("[BOSS] wave=%d killed" % wave)
	elif e.kind == 0 and randf() < 0.005:
		item = ITEM_SCRIPT.roll(_item_rng, 0)
	if not item.is_empty():
		_grant_item(item, e.global_position)
	_check_clear()

# 装备掉落 → 自动装配给随机未装备猫；无猫可装则换鱼干
func _grant_item(item: Dictionary, pos: Vector2) -> void:
	var open_list: Array = []
	for cu in cat_units:
		if is_instance_valid(cu) and cu.item.is_empty():
			open_list.append(cu)
	if open_list.size() > 0:
		var cu: Variant = open_list[_item_rng.randi_range(0, open_list.size() - 1)]
		cu.equip(item)
		_recompute_bonds()
		float_text("%s 穿上了 %s！" % [cu.conf["name"], ITEM_SCRIPT.label(item)], pos + Vector2(0, -30), Color(0.8, 0.7, 1.0), 18, 1.4, -35.0)
	else:
		var refund: int = [15, 30, 50][item["tier"]]
		fish += refund
		float_text("没猫穿了，%s 换 %d 鱼干" % [ITEM_SCRIPT.label(item), refund], pos + Vector2(0, -30), Color(1.0, 0.85, 0.45), 16, 1.2, -35.0)
	sfx_play("levelup")

# 猫咖护盾（技能用）：shield_until 前漏鼠不扣心，最多挡 shield_charges 只
var shield_until: float = 0.0
var shield_charges: int = 0

func set_cafe_shield(duration: float, charges: int) -> void:
	shield_until = maxf(shield_until, float(Time.get_ticks_msec()) + duration * 1000.0)
	shield_charges = maxi(shield_charges, charges)

func on_enemy_reached(e: Variant) -> void:
	if game_over:
		return
	enemies.erase(e)
	var now_ms: float = float(Time.get_ticks_msec())
	if now_ms < shield_until and shield_charges > 0:
		shield_charges -= 1
		fx_burst(e.global_position, Color(0.55, 0.75, 1.0), 14)
		float_text("护盾挡下！", e.global_position + Vector2(0, -20), Color(0.6, 0.8, 1.0), 20, 0.8, -45.0)
		sfx_play("pickup")
		return
	hearts -= e.heart_cost()
	fx_burst(e.global_position, Color(1.0, 0.35, 0.3), 12)
	float_text("-%d 心" % e.heart_cost(), e.global_position + Vector2(0, -20), Color(1.0, 0.5, 0.45), 20, 0.8, -45.0)
	shake(0.35)
	sfx_play("hurt")
	if hearts <= 0:
		hearts = 0
		_end_game(false)

func heal_heart() -> void:
	if hearts < MAX_HEARTS:
		hearts += 1
		float_text("猫咖 +1 心", CAFE_DOOR + Vector2(0, -90), Color(1.0, 0.7, 0.8), 20, 0.9, -40.0)
	else:
		fish += 30
		float_text("心已满 +30 鱼干", CAFE_DOOR + Vector2(0, -90), Color(1.0, 0.85, 0.45), 20, 0.9, -40.0)

# ---------- 技能 ----------

func _on_skill(idx: int) -> void:
	if idx >= cat_units.size():
		return
	var cu: Variant = cat_units[idx]
	if game_over or not is_instance_valid(cu):
		return
	if cu._skill_timer > 0.0:
		sfx_play("hurt")
		return
	cu._skill_timer = cu.skill_cd
	cu.cast_skill()

# ---------- 效果 ----------

func fx_burst(pos: Vector2, col: Color, n: int) -> void:
	if fx_layer == null:
		return
	var b: Variant = BURST_SCRIPT.new()
	fx_layer.add_child(b)
	b.setup(pos, col, n, 160.0)

func float_text(txt: String, pos: Vector2, col: Color, sz := 18, life_s := 0.7, rise := -55.0) -> void:
	if fx_layer == null:
		return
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
	shop_layer.visible = false
	print("[RESULT] win=", win, " hearts=", hearts, " fish=", fish, " wave=", wave, " roster=", roster)
	# 测试后门：结果落盘（RESULT_FILE 环境变量给路径；stdout 在沙箱里会被吞，正常游玩零影响）
	if OS.get_environment("RESULT_FILE") != "":
		var f := FileAccess.open(OS.get_environment("RESULT_FILE"), FileAccess.WRITE)
		if f != null:
			f.store_line("win=%s hearts=%d fish=%d wave=%d roster=%s" % [win, hearts, fish, wave, str(roster)])
			f.close()
	result_lbl.visible = true
	result_sub.visible = true
	result_btn.visible = true
	if win:
		result_lbl.text = "守到天亮！"
		result_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		result_sub.text = "猫咪们保住了猫咖！\n波次 %d/15 · 击杀 %d 只 · 赚 %d 鱼干\n（按 R 或点按钮再守一夜）" % [wave, kills, fish]
		sfx_play("victory")
	else:
		result_lbl.text = "猫咖失守……"
		result_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		result_sub.text = "老鼠冲进了猫咖……\n守到第 %d 波 · 击杀 %d 只 · 赚 %d 鱼干\n（按 R 或点按钮重新来过）" % [wave, kills, fish]
		sfx_play("gameover")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	# v0.8 拖拽布防：准备期/商店期左键拖猫（wave 期锁定）
	if (state == "prep" or state == "shop") and not game_over:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var mp: Vector2 = get_global_mouse_position()
				var best: Variant = null
				var best_d: float = 48.0
				for cu in cat_units:
					if is_instance_valid(cu) and cu.global_position.distance_to(mp) < best_d:
						best = cu
						best_d = cu.global_position.distance_to(mp)
				if best != null:
					_drag_cat = best
					_drag_off = best.global_position - mp
			else:
				if _drag_cat != null and is_instance_valid(_drag_cat):
					_drag_cat.home = _drag_cat.global_position  # 松手=新驻防点
				_drag_cat = null
	if event is InputEventKey and event.pressed and not event.echo:
		var key_list := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
		for i in key_list.size():
			if event.keycode == key_list[i]:
				_on_skill(i)
				break

# 拖拽中跟随鼠标（限制在战场内）
func _update_drag() -> void:
	if _drag_cat == null or not is_instance_valid(_drag_cat):
		_drag_cat = null
		return
	var mp: Vector2 = get_global_mouse_position()
	var target: Vector2 = (mp + _drag_off).clamp(Vector2(30, 200), Vector2(1250, 680))
	_drag_cat.global_position = target
	# 名牌跟随
	var nl: Variant = _drag_cat.get_meta("name_lbl")
	if nl != null and is_instance_valid(nl):
		nl.position = _drag_cat.global_position + Vector2(-90, -72)

# ---------- 主循环 ----------

func _process(delta: float) -> void:
	if _shot_at > 0.0:
		_shot_at -= delta
		if _shot_at <= 0.0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			print("[SHOT] img=%s empty=%s" % [img.get_size(), img.is_empty()])
			var dir_name: String = "res://screenshots"
			var abs_dir: String = ProjectSettings.globalize_path(dir_name)
			if not DirAccess.dir_exists_absolute(abs_dir):
				DirAccess.make_dir_recursive_absolute(abs_dir)
			var err: Error = img.save_png(abs_dir + "/shot.png")
			print("[SHOT] saved err=%d path=%s" % [err, abs_dir + "/shot.png"])
			get_tree().quit()
			return
	if _perf_t > 0.0:
		_perf_t -= delta
		_perf_frames += 1
		_perf_sum += delta
		if _perf_t <= 0.0:
			print("[PERF] avg_fps=", 1.0 / (_perf_sum / maxf(_perf_frames, 1)), " frames=", _perf_frames)
			get_tree().quit()
			return
	if _auto_mode != "" and not game_over:
		_auto_drive()
	# 调试后门：STATE_FILE 环境变量=每 60 帧写一次 state/wave/enemies（诊断卡死用，正常游玩零影响）
	if OS.get_environment("STATE_FILE") != "":
		_state_dbg_t += 1
		if _state_dbg_t >= 60:
			_state_dbg_t = 0
			var f2 := FileAccess.open(OS.get_environment("STATE_FILE"), FileAccess.WRITE)
			if f2 != null:
				f2.store_line("state=%s wave=%d enemies=%d queue=%d hearts=%d fish=%d" % [state, wave, enemies.size(), _spawn_queue.size(), hearts, fish])
				f2.close()
	_update_drag()
	# v0.9 波次横幅弹跳动画
	if _banner_t > 0.0:
		_banner_t -= delta
		var bk: float = maxf(_banner_t / 0.5, 0.0)
		state_lbl.scale = Vector2.ONE * (1.0 + 0.45 * bk)
	else:
		state_lbl.scale = Vector2.ONE
	# v0.9 商店卡牌动画：翻面 + SSR 边框微光
	if shop_layer != null and shop_layer.visible:
		for i in 3:
			if card_flip[i] > 0.0:
				card_flip[i] -= delta
				var k: float = maxf(card_flip[i] / 0.28, 0.0)
				var sx: float = sin((1.0 - k) * PI)  # 0→1→0 翻面
				shop_cards[i].scale = Vector2(maxf(sx, 0.12), 1.0)
			else:
				shop_cards[i].scale = Vector2.ONE
				var id2: String = shop_slots[i] if i < shop_slots.size() else ""
				if id2 != "" and CAT_DATA_SCRIPT.CATS[id2]["rarity"] == "SSR":
					var csb2: StyleBoxFlat = shop_cards[i].get_theme_stylebox("panel")
					var glow: float = 0.72 + 0.28 * sin(Time.get_ticks_msec() / 160.0)
					csb2.border_color = Color(1.0, 0.78, 0.25, glow)
	if _shake_t > 0.0:
		_shake_t -= delta
		world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_mag * exp(-_shake_t * 2.0)
	else:
		world.position = Vector2.ZERO
	if not game_over:
		match state:
			"menu":
				pass  # v0.9 主菜单：等点「开始守夜」
			"intro":
				intro_timer -= delta
				if intro_timer <= 0.0:
					_start_prep()
			"prep":
				prep_timer -= delta
				if prep_timer <= 0.0:
					_start_wave(1)
			"wave":
				if not _spawn_queue.is_empty():
					_spawn_timer -= delta
					if _spawn_timer <= 0.0:
						_spawn_one()
						# SPAM 测试后门：加速出兵（配 WARP_WAVE+SHOT_AT 短时截 Boss 画面）
						_spawn_timer = wave_config(wave)["interval"] * (0.15 if _spam_spawn else 1.0)
				_check_clear()
			"shop":
				pass  # 商店期无限时，等玩家点开始
	queue_redraw()
	_update_scene_tint()
	_refresh_hud()

# 夜色→黎明：仅草地覆盖层渐变；小屋/洞口不再染色（保持亮堂，见设计参考笔记画面反馈④）
func _update_scene_tint() -> void:
	var t: float = clampf((wave - 1.0) / TOTAL_WAVES, 0.0, 1.0)
	if state == "wave":
		t = clampf((wave - 0.5) / TOTAL_WAVES, 0.0, 1.0)
	if _dawn_now > 0.0:
		t = 1.0
	var tint: Color = Color.WHITE.lerp(Color(0.9, 0.94, 1.0), 0.0)  # 小屋/洞口常亮
	if _bg_house != null:
		_bg_house.modulate = tint
	if _bg_hole != null:
		_bg_hole.modulate = tint

func _refresh_hud() -> void:
	hud_layer.visible = state != "menu"  # v0.9 主菜单时隐藏游戏 HUD
	wave_lbl.text = "第 %d/%d 波" % [maxi(wave, 1), TOTAL_WAVES]
	fish_lbl.text = "鱼干 %d" % fish
	heart_lbl.text = "心 %d" % hearts
	match state:
		"menu":
			state_lbl.text = ""
		"intro":
			state_lbl.text = "老鼠快来了，猫咪们各就各位！"
		"prep":
			state_lbl.text = "布防中（%d 秒）：拖拽猫咪摆阵型" % int(maxf(prep_timer, 0.0) + 0.99)
		"wave":
			var left: int = enemies.size() + _spawn_queue.size()
			state_lbl.text = "第 %d 波进攻中！剩余 %d 只 · 漏鼠扣心" % [wave, left]
		"shop":
			state_lbl.text = "波间休整：抽猫 · 升星 · 拖拽微调阵型"
		"over":
			state_lbl.text = ""
	# 阵容栏
	var parts: Array = []
	for i in roster.size():
		var conf: Dictionary = CAT_DATA_SCRIPT.CATS[roster[i]]
		var cu: Variant = cat_units[i]
		var star_txt: String = "★%d" % cu.star if cu.star > 0 else ""
		parts.append("%s%s" % [conf["name"], star_txt])
	roster_lbl.text = "阵容(%d/%d)：%s" % [roster.size(), slots_cap, " ".join(parts)]
	# 羁绊栏
	bond_lbl.text = "羁绊：%s" % (_bond_text() if not _bond_active.is_empty() else "暂无")
	# 技能提示（动态按招募顺序）
	var sk_parts: Array = []
	for i in roster.size():
		var sk_conf: Dictionary = CAT_DATA_SCRIPT.CATS[roster[i]]
		sk_parts.append("%d:%s%s" % [i + 1, sk_conf["name"], CAT_DATA_SCRIPT.SKILL_NAMES.get(sk_conf["skill"], "")])
	skill_lbl.text = "技能键  %s    R 重开" % "  ".join(sk_parts)
	# v0.9 技能圆头像按钮 + 冷却条（每帧同步）
	for i in 8:
		if i < roster.size() and is_instance_valid(cat_units[i]):
			var cu2: Variant = cat_units[i]
			var tex2: Texture2D = load("res://assets/sprites/cat_" + roster[i] + ".png") if ResourceLoader.exists("res://assets/sprites/cat_" + roster[i] + ".png") else null
			skill_btns[i].visible = true
			skill_btns[i].icon = tex2
			skill_cds[i].visible = true
			var cd_k: float = 1.0 - clampf(cu2._skill_timer / maxf(cu2.skill_cd, 0.01), 0.0, 1.0)
			skill_cds[i].value = cd_k
			skill_cds[i].modulate = Color(1.0, 1.0, 1.0) if cd_k < 1.0 else Color(1.0, 0.95, 0.55)
		else:
			skill_btns[i].visible = false
			skill_cds[i].visible = false
	intro_lbl.visible = state == "intro" or state == "prep"
	if state == "prep":
		intro_lbl.text = "布防时间：%d 秒\n\n左键拖拽猫咪，摆出你的阵型！\n（治疗猫放中间，近战挡洞口方向）" % int(maxf(prep_timer, 0.0) + 0.99)

func _draw() -> void:
	var t: float = clampf((wave - 1.0) / TOTAL_WAVES, 0.0, 1.0)
	if state == "wave":
		t = clampf((wave - 0.5) / TOTAL_WAVES, 0.0, 1.0)
	if _dawn_now > 0.0:
		t = 1.0  # Boss 已倒：瞬间黎明
	var bg: Color = NIGHT_COLOR.lerp(DAWN_COLOR, t)
	if _has_ai_bg:
		# AI 背景自带夜色氛围：只叠一层很淡的夜色→黎明色调
		draw_rect(Rect2(0, 0, 1280, 720), Color(bg.r, bg.g, bg.b, 0.20 - 0.08 * t))
	else:
		draw_rect(Rect2(0, 0, 1280, 720), bg)
	if not _has_ai_bg:
		for g in _grass:
			draw_circle(g["pos"], g["size"], g["c"])
	# 三个老鼠洞口（下方）——游戏对齐层，AI 背景时仍画（开洞警示位）
	for hp in HOLE_POS:
		draw_circle(hp, 26.0, Color(0.05, 0.05, 0.08))
		draw_arc(hp, 26.0, 0, TAU, 20, Color(0.3, 0.28, 0.24), 3.0)
	# 猫咖基地（上方中央）：AI 背景时只画门前光区（小屋已在图里）
	var door := CAFE_DOOR
	if not _has_ai_bg:
		draw_rect(Rect2(door.x - 90, door.y - 190, 180, 140), Color(0.4, 0.3, 0.2))
		draw_colored_polygon(PackedVector2Array([
			Vector2(door.x - 100, door.y - 185), Vector2(door.x + 100, door.y - 185), Vector2(door.x, door.y - 250),
		]), Color(0.52, 0.3, 0.22))
		draw_rect(Rect2(door.x - 60, door.y - 150, 28, 28), Color(1.0, 0.85, 0.4))
		draw_rect(Rect2(door.x + 32, door.y - 150, 28, 28), Color(1.0, 0.85, 0.4))
	draw_arc(door, 46.0, 0, TAU, 24, Color(1.0, 0.85, 0.4, 0.5 + 0.3 * sin(Time.get_ticks_msec() / 400.0)), 3.0)
	draw_circle(door, 40.0, Color(0.5, 0.42, 0.3, 0.35))
