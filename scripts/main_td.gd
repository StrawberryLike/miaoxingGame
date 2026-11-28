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
const METADATA_SCRIPT := preload("res://scripts/meta_data.gd")  # v0.8 局外猫咖 meta
const TECH_SCRIPT := preload("res://scripts/tech_data.gd")  # v1.1 猫铃铛科技树
const CHAPTER_SCRIPT := preload("res://scripts/chapter_data.gd")  # v1.3 章节数据层
const ACHIEVE_SCRIPT := preload("res://scripts/achieve_data.gd")  # v1.4 成就与剧情数据层
var _item_rng := RandomNumberGenerator.new()
var _dawn_now: float = 0.0   # Boss 死后天色瞬间黎明（>0 时 _draw 用全亮）
var _spam_spawn: bool = false  # SPAM 测试后门：出兵加速

# v1.3 章节系统：当前章节与配置（从 ChapterData 读取，覆盖章 1 默认常量）
var _chapter_id: int = 1
var _chapter: Dictionary = {}
var cafe_door: Vector2 = CAFE_DOOR
var hole_pos: Array = []
var default_spots: Array = []
var chapter_effect: String = ""   # 供 enemy_td/cat_unit 读取场地效果
var chapter_layer: CanvasLayer     # 章节选择面板
var chapter_cards: Array[Panel] = []
var chapter_btns: Array[Button] = []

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
# v0.8 局外猫咖 meta
var _save: Dictionary = {}
var _buffs: Dictionary = {}
var _pool: Array = []            # 图鉴池 = 首发三猫 + 已领养
var _guest: Dictionary = {}      # 本局结算客人 {id, conf} 或 {}
# 猫咖/图鉴 UI 层
var cafe_layer: CanvasLayer
var book_layer: CanvasLayer
var swap_layer: CanvasLayer      # Q2 换猫下场面板
var state: String = "menu"
var wave: int = 0
var hearts: int = MAX_HEARTS
var fish: int = 0
var game_over: bool = false

var intro_timer: float = INTRO_TIME
var prep_timer: float = PREP_TIME
var _drag_cat: Variant = null      # 拖拽中的猫（布防）
var _drag_off: Vector2 = Vector2.ZERO
# v1.5 点猫放技能 + wave 拖拽救急（GDD v1.5 Q2/Q3）
var _tap_cat: Variant = null       # 左键按下的猫（tap=技能 / 拖动=换位）
var _press_pos: Vector2 = Vector2.ZERO
var _tap_dragging: bool = false    # 按下后已拖动超过阈值
const TAP_DRAG_PX := 8.0           # 超过此位移视为拖拽而非点击
const MOVE_CD_S := 10.0            # 战斗期拖拽救急冷却（秒）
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

# v1.1 经济深化：猫铃铛 + 科技树（每局重置）
var bells: int = 0
var _tech_levels: Dictionary = {}
var _tech_effects: Dictionary = {}
var bell_lbl: Label
var tech_btn: Button
var tech_layer: CanvasLayer
var tech_row_names: Array[Label] = []
var tech_row_desc: Array[Label] = []
var tech_row_btns: Array[Button] = []

# v1.2 装备词条 + 猫咪觉醒
var awaken_stones: int = 0        # 觉醒石（每局重置，Boss 必掉 1）
var awaken_lbl: Label
var reroll_btn: Button            # 商店面板洗练入口
var awaken_btn: Button            # 商店面板觉醒入口
var reroll_layer: CanvasLayer
var awaken_layer: CanvasLayer
var reroll_rows: Array[Label] = []    # 洗练面板行名
var reroll_btns: Array[Button] = []   # 洗练面板按钮
var awaken_rows: Array[Label] = []    # 觉醒面板行名
var awaken_btns_a: Array[Button] = []
var awaken_btns_b: Array[Button] = []

# 羁绊
var _bond_effects: Dictionary = {}
var _bond_active: Array = []

# HUD
var skill_btns: Array[Button] = []     # v0.9 底部技能圆头像按钮（点击=放技能）
var skill_cds: Array[ProgressBar] = [] # 按钮下冷却条
var _banner_t: float = 0.0             # 波次横幅弹跳动画剩余时间
var _pool_tick: float = 0.0            # v1.3 公园水池回血计时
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

# ── v1.4 成就/剧情状态 ──
var _run_stats: Dictionary = {}      # 本局统计（结算时汇总进存档）
var _combo: int = 0                  # 连杀计数（1.5s 窗口）
var _combo_t: float = 0.0            # 连杀窗口剩余时间
var _combo10_done: bool = false      # 本局已触发过 10 连杀
var story_layer: CanvasLayer         # 章节开场漫画层
var _story_ch: int = 0               # 播放中的章节
var _story_idx: int = 0              # 当前格（0-2）
var _story_tex: TextureRect          # 格图（无图时隐藏）
var _story_bg: TextureRect           # 漫画底（章背景 dim）
var _story_lbl: Label                # 台词大字
var _story_dlg: Label                # 底部对话框
var achieve_layer: CanvasLayer       # 成就墙层
var _ach_tab: String = "battle"      # 当前分类 tab
var _ach_rows: Array = []            # 每行 [Label, Label, Button, id]
var _ach_title: Label                # 标题（含存款）
var _ach_reward_lbl: Label           # 一键领奖总额提示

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
	# v0.8 局外猫咖 meta：读档 + 设施 buff
	_save = METADATA_SCRIPT.load_save()
	_reset_run_stats()  # v1.4 本局统计清零
	_buffs = METADATA_SCRIPT.facility_buffs(_save)
	_pool = METADATA_SCRIPT.pool(_save)
	slots_cap = mini(3 + int(_buffs["slots_bonus"]), 8)
	# v1.3 章节系统：加载当前章节配置（CHAPTER 环境变量测试后门；默认从存档读已解锁最后一章）
	var chap_env: int = OS.get_environment("CHAPTER").to_int()
	if chap_env > 0:
		_chapter_id = chap_env
	elif _save.has("chapter"):
		_chapter_id = int(_save["chapter"])
	_chapter = CHAPTER_SCRIPT.get_chapter(_chapter_id)
	cafe_door = _chapter["cafe_door"]
	hole_pos = _chapter["spawn_holes"].duplicate()
	default_spots = _chapter["cat_spots"].duplicate()
	chapter_effect = _chapter["effect"]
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
	# v0.8 设施 buff：豪华猫窝开局白装（逗猫棒套餐攻击在 _recompute_bonds 混入）
	if int(_buffs["start_items"]) > 0 and cat_units.size() > 0:
		for _k in int(_buffs["start_items"]):
			var it: Dictionary = ITEM_SCRIPT.roll(_item_rng, 0)
			var cu0: Variant = cat_units[_k % cat_units.size()]
			if is_instance_valid(cu0):
				cu0.equip(it)
	# v1.3 章节背景：章 2-4 用整张章节背景大图；章 1 沿用 bg_grass 旧背景（上方小屋+下方三洞口构图）
	if _chapter_id >= 2 and ResourceLoader.exists("res://assets/sprites/" + str(_chapter["bg"]) + ".png"):
		_bg_grass = Sprite2D.new()
		_bg_grass.texture = load("res://assets/sprites/" + str(_chapter["bg"]) + ".png")
		_bg_grass.position = Vector2(640, 360)
		_bg_grass.centered = true
		_bg_grass.z_index = -10
		world.add_child(_bg_grass)
		_has_ai_bg = true
	elif ResourceLoader.exists("res://assets/sprites/bg_grass.png"):
		_bg_grass = Sprite2D.new()
		_bg_grass.texture = load("res://assets/sprites/bg_grass.png")
		_bg_grass.position = Vector2(640, 360)
		_bg_grass.centered = true
		_bg_grass.z_index = -10
		world.add_child(_bg_grass)
		_has_ai_bg = true
	if not _has_ai_bg and ResourceLoader.exists("res://assets/sprites/bg_hole.png"):
		for hp in hole_pos:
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
		_bg_house.position = cafe_door + Vector2(0, -70)
		_bg_house.scale = Vector2(0.9, 0.9)
		_bg_house.z_index = 2
		world.add_child(_bg_house)
	# 猫咖名牌
	var sign := Label.new()
	sign.position = cafe_door + Vector2(-70, -168)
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
	# SPEED 测试后门：整体加速（配 AUTO_MODE 完整局回归用，正常游玩零影响）
	var speed: float = OS.get_environment("SPEED").to_float()
	if speed > 0.0:
		Engine.time_scale = speed
	# SHOT_UI 测试后门：book/cafe 直接打开对应 UI（配 SHOT_AT 截图用，正常游玩零影响）
	var shot_ui: String = OS.get_environment("SHOT_UI")
	if shot_ui == "book":
		_open_book()
	elif shot_ui == "cafe":
		_open_cafe()
	elif shot_ui == "tech":
		_open_tech()
	elif shot_ui == "reroll":
		_open_reroll()
	elif shot_ui == "awaken":
		_open_awaken()
	elif shot_ui == "achieve":
		_open_achieve()
	elif shot_ui == "story":
		state = "story"
		_story_idx = 0
		_story_ch = _chapter_id
		_build_story()
	elif shot_ui == "chapters":
		_open_chapters()
	# WARP_WAVE 测试后门：直接跳到第 N 波（跳过 intro 与前置波次，配 SHOT_AT 短时截图用）
	var warp_w: int = OS.get_environment("WARP_WAVE").to_int()
	_spam_spawn = OS.get_environment("SPAM") != ""
	if warp_w > 0:
		fish += 30 * warp_w
		_start_wave(warp_w)
	# v1.3 章节选择后 reload 自动开局
	if _pending_start:
		_pending_start = false
		call_deferred("_start_game")

# ---------- 阵容与羁绊 ----------

func _add_cat_to_roster(id: String) -> void:
	var cu: Variant = CAT_UNIT_SCRIPT.new()
	world.add_child(cu)
	# v1.5 布阵存档：优先还原上局驻防坐标（GDD v1.5 §7），否则用章节默认猫位
	var spot: Vector2 = default_spots[roster.size()]
	var fm2: Dictionary = _save.get("formation", {})
	if fm2.has(id):
		var p2: Array = fm2[id]
		if p2.size() >= 2:
			spot = Vector2(float(p2[0]), float(p2[1]))
			spot = spot.clamp(Vector2(30, 200), Vector2(1250, 680))
	cu.setup(self, id, spot)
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
	# v0.8 设施 buff：逗猫棒套餐全队攻击（每次重算都混入，防被覆盖）
	if abs(float(_buffs.get("atk_pct", 0.0))) > 0.0001:
		_bond_effects["atk_pct"] = _bond_effects.get("atk_pct", 0.0) + float(_buffs["atk_pct"])
	# v1.1 科技全局效果：猫抓板攻速 + 夜视（第 1-5 波攻击）
	if float(_tech_effects.get("atk_spd_pct", 0.0)) > 0.0001:
		_bond_effects["atk_spd_pct"] = _bond_effects.get("atk_spd_pct", 0.0) + float(_tech_effects["atk_spd_pct"])
	if wave >= 1 and wave <= 5:
		if float(_tech_effects.get("night_atk_pct", 0.0)) > 0.0001:
			_bond_effects["atk_pct"] = _bond_effects.get("atk_pct", 0.0) + float(_tech_effects["night_atk_pct"])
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
			if shop_slots.size() < 3:
				return  # 防御：商店未 roll 时跳过（避免越界刷屏）
			# 自动买：依次尝试 3 格中买得起的
			for i in 3:
				if shop_slots[i] != "" and _can_afford_slot(i):
					# v0.8 Q2：满位时自动档跳过新猫（升星卡仍可买）
					var sid: String = shop_slots[i]
					var owned_any: bool = false
					for rj in roster.size():
						if roster[rj] == sid:
							owned_any = true
					if roster.size() >= slots_cap and not owned_any:
						continue
					_buy_slot(i)
			# 有钱就扩容
			var ec: int = 99999
			if slots_cap - 3 < SHOP_SCRIPT.SLOT_COST.size():
				ec = SHOP_SCRIPT.SLOT_COST[slots_cap - 3]
			if slots_cap < 8 and fish >= ec:
				_expand_slots()
			# v1.1 full 档自动研究科技（按 TECH_ORDER 顺序）
			for tid in TECH_SCRIPT.TECH_ORDER:
				var tl: int = int(_tech_levels.get(tid, 0))
				var tmax: int = int(TECH_SCRIPT.TECHS[tid]["max_level"])
				if tl < tmax and bells >= TECH_SCRIPT.cost(tid, tl + 1):
					_on_tech_press(tid)
			# v1.2 full 档自动觉醒（满星猫 + 有石头）
			for i in cat_units.size():
				var acu: Variant = cat_units[i]
				if is_instance_valid(acu) and acu.can_awaken() and awaken_stones > 0:
					_on_awaken(i, "a")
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
	bell_lbl = _mk_label(Vector2(560, 12), "铃铛 0", 18, Color(1.0, 0.8, 0.3))  # v1.1
	awaken_lbl = _mk_label(Vector2(720, 12), "觉醒石 0", 18, Color(0.85, 0.7, 1.0))  # v1.2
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
	# 四按钮（v1.4 激活成就墙）
	var start_b := _mk_menu_btn(Vector2(490, 316), "开始守夜")
	start_b.pressed.connect(_open_chapters)  # v1.3：先选章节
	var dex_b := _mk_menu_btn(Vector2(490, 386), "猫咪图鉴")
	dex_b.pressed.connect(_open_book)
	var cafe_b := _mk_menu_btn(Vector2(490, 456), "经营猫咖")
	cafe_b.pressed.connect(_open_cafe)
	var ach_b := _mk_menu_btn(Vector2(490, 526), "🎖 成就")
	ach_b.pressed.connect(_open_achieve)
	var ver := Label.new()
	ver.position = Vector2(0, 690)
	ver.size = Vector2(1280, 20)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_override("font", _font)
	ver.add_theme_font_size_override("font_size", 13)
	ver.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	ver.text = "v1.4 开发中 · 存款 %d · 已领养 %d 只 · 每局 15 波约 20 分钟" % [_save["money"], _pool.size() - 3]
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
	_reset_run_stats()  # v1.4 每局重置本局统计
	# v1.4 章节开场漫画：该章首次进入时播放（AUTO_MODE 测试跳过）
	var seen: Array = _save.get("story_seen", [])
	if not _arr_has_int(seen, _chapter_id) and _auto_mode == "":
		state = "story"
		_story_ch = _chapter_id
		_story_idx = 0
		_build_story()
		return
	state = "intro"
	intro_timer = 5.0
	# v1.1 每局重置：铃铛与科技
	bells = 0
	_tech_levels = {}
	_tech_effects = {}
	_hud_bell()
	# v1.2 每局重置：觉醒石
	awaken_stones = 0
	if awaken_lbl != null:
		awaken_lbl.text = "觉醒石 0"
	# v1.3 章名显示进 intro
	if state_lbl != null:
		state_lbl.text = "第 %s 章 · %s" % ["一二三四"[_chapter_id - 1] if _chapter_id <= 4 else str(_chapter_id), _chapter["name"]]

# ============ v1.4 本局统计 / 剧情漫画 / 成就墙 ============

func _reset_run_stats() -> void:
	_run_stats = {
		"win": false, "wave": 0, "hearts": 0, "fish": 0, "kills": 0, "boss_kills": 0,
		"bells": 0, "skills_used": 0, "skill_damage": 0,
		"no_hit_waves": 0, "wave_hit": false, "any_down": false,
		"tech_total": 0, "roster_full": false, "star3_any": false,
		"combo10": false, "refuse_swaps": 0, "pool_heal": 0.0,
		"shield_boss_blocked": false, "bought_any": false,
		"roster_all_n": false, "roster_all_sr": false, "roster_all_ssr": false,
		"chapter": _chapter_id, "pool_size": _pool.size(),
		"stars3_count": 0, "has_ssr3": false,
	}
	_combo = 0
	_combo_t = 0.0
	_combo10_done = false

# 供 cat_unit 技能报告（v1.4 成就统计）
func report_skill_use() -> void:
	_run_stats["skills_used"] = int(_run_stats.get("skills_used", 0)) + 1

func report_skill_damage(d: float) -> void:
	_run_stats["skill_damage"] = int(_run_stats.get("skill_damage", 0)) + int(d)

# 局末刷新池相关统计并返回本局快照副本
func _collect_run_stats() -> Dictionary:
	_run_stats["fish"] = fish
	_run_stats["hearts"] = hearts
	_run_stats["wave"] = wave
	_run_stats["kills"] = kills
	_run_stats["bells"] = bells
	_run_stats["chapter"] = _chapter_id
	_run_stats["pool_size"] = _pool.size()
	_run_stats["has_ssr3"] = _pool.has("yunduo") and _pool.has("shiziwang") and _pool.has("xueshi")
	_run_stats["stars3_count"] = 0
	for cid in _save.get("stars", {}):
		if int(_save["stars"][cid]) >= 3:
			_run_stats["stars3_count"] = int(_run_stats["stars3_count"]) + 1
	_run_stats["roster_full"] = roster.size() >= 8
	if roster.size() >= 3:
		var all_n: bool = true
		var all_sr: bool = true
		var all_ssr: bool = true
		for cid in roster:
			var r: String = str(CAT_DATA_SCRIPT.CATS[cid]["rarity"])
			if r != "N": all_n = false
			if r != "SR": all_sr = false
			if r != "SSR": all_ssr = false
		_run_stats["roster_all_n"] = all_n
		_run_stats["roster_all_sr"] = all_sr
		_run_stats["roster_all_ssr"] = all_ssr
	return _run_stats.duplicate()

# v1.4 数值数组包含检查：存档经 JSON 读回后数字变 float，Array.has(int) 会漏判
func _arr_has_int(arr: Array, v: int) -> bool:
	for x in arr:
		if int(x) == v:
			return true
	return false

# 成就解锁结算：跑检测、写入存档、返回新解锁列表
func _check_achievements() -> Array:
	var fresh: Array = ACHIEVE_SCRIPT.check_all(_save, _collect_run_stats())
	for id in fresh:
		_save["achievements"][id] = true
	METADATA_SCRIPT.save_game(_save)
	return fresh

# ── 章节开场漫画（4 章 × 3 格）──

func _build_story() -> void:
	if story_layer == null:
		story_layer = CanvasLayer.new()
		story_layer.layer = 35
		add_child(story_layer)
		var dim := ColorRect.new()
		dim.position = Vector2.ZERO
		dim.size = Vector2(1280, 720)
		dim.color = Color(0.02, 0.02, 0.05, 0.96)
		story_layer.add_child(dim)
		_story_bg = TextureRect.new()
		_story_bg.position = Vector2.ZERO
		_story_bg.size = Vector2(1280, 720)
		_story_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_story_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		story_layer.add_child(_story_bg)
		_story_tex = TextureRect.new()
		_story_tex.position = Vector2.ZERO
		_story_tex.size = Vector2(1280, 720)
		_story_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_story_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		story_layer.add_child(_story_tex)
		_story_lbl = Label.new()
		_story_lbl.position = Vector2(90, 210)
		_story_lbl.size = Vector2(1100, 260)
		_story_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_story_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_story_lbl.add_theme_font_override("font", _font)
		_story_lbl.add_theme_font_size_override("font_size", 40)
		_story_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
		_story_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.95))
		_story_lbl.add_theme_constant_override("outline_size", 8)
		story_layer.add_child(_story_lbl)
		var bar := ColorRect.new()
		bar.position = Vector2(0, 596)
		bar.size = Vector2(1280, 124)
		bar.color = Color(0.06, 0.06, 0.1, 0.92)
		story_layer.add_child(bar)
		_story_dlg = Label.new()
		_story_dlg.position = Vector2(80, 610)
		_story_dlg.size = Vector2(1120, 96)
		_story_dlg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_story_dlg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_story_dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_story_dlg.add_theme_font_override("font", _font)
		_story_dlg.add_theme_font_size_override("font_size", 24)
		_story_dlg.add_theme_color_override("font_color", Color(1.0, 0.92, 0.8))
		story_layer.add_child(_story_dlg)
	story_layer.visible = true
	story_layer.show()
	_story_refresh()

func _story_refresh() -> void:
	var panels: Array = ACHIEVE_SCRIPT.STORY.get(_story_ch, ACHIEVE_SCRIPT.STORY[1])
	var p: Dictionary = panels[_story_idx]
	var img_path: String = "res://assets/story/" + str(p["img"]) + ".png"
	var has_img: bool = ResourceLoader.exists(img_path)
	if has_img:
		_story_tex.texture = load(img_path)
		_story_tex.visible = true
		_story_lbl.text = ""
	else:
		_story_tex.visible = false
		_story_lbl.text = str(p["text"])
	var ch_name: String = str(CHAPTER_SCRIPT.get_chapter(_story_ch)["name"])
	_story_bg.texture = null
	var bg_path: String = "res://assets/sprites/" + str(CHAPTER_SCRIPT.get_chapter(_story_ch)["bg"]) + ".png"
	if ResourceLoader.exists(bg_path):
		_story_bg.texture = load(bg_path)
	_story_dlg.text = "第 %s 章 · %s\n%s\n（点击 / 空格 继续 · 第 %d/3 格）" % ["一二三四"[_story_ch - 1] if _story_ch <= 4 else str(_story_ch), ch_name, str(p["text"]), _story_idx + 1]

func _story_next() -> void:
	_story_idx += 1
	var panels: Array = ACHIEVE_SCRIPT.STORY.get(_story_ch, ACHIEVE_SCRIPT.STORY[1])
	if _story_idx >= panels.size():
		_story_finish()
		return
	sfx_play("pickup")
	_story_refresh()

func _story_finish() -> void:
	var seen: Array = _save.get("story_seen", [])
	if not _arr_has_int(seen, _story_ch):
		seen.append(_story_ch)
		_save["story_seen"] = seen
		METADATA_SCRIPT.save_game(_save)
	if story_layer != null:
		story_layer.visible = false
	if _play_review:
		_play_review = false
		state = "menu"
		if menu_layer != null:
			menu_layer.visible = true
		return
	state = "intro"
	intro_timer = 5.0

# ── 成就墙 UI（主菜单第四按钮）──

func _open_achieve() -> void:
	sfx_play("pickup")
	if achieve_layer == null:
		_build_achieve()
	_check_achievements()  # 打开时也跑一次检测（捕存档类成就）
	achieve_layer.visible = true
	_ach_refresh()

func _close_achieve() -> void:
	sfx_play("pickup")
	if achieve_layer != null:
		achieve_layer.visible = false

func _build_achieve() -> void:
	achieve_layer = CanvasLayer.new()
	achieve_layer.layer = 32
	add_child(achieve_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.0, 0.7)
	achieve_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(140, 40)
	panel.size = Vector2(1000, 640)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
	psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	achieve_layer.add_child(panel)
	_ach_title = Label.new()
	_ach_title.position = Vector2(200, 56)
	_ach_title.size = Vector2(880, 34)
	_ach_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ach_title.add_theme_font_override("font", _font)
	_ach_title.add_theme_font_size_override("font_size", 26)
	_ach_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	achieve_layer.add_child(_ach_title)
	var close := _small_btn(Vector2(1040, 52), "关闭", _close_achieve)
	achieve_layer.add_child(close)
	var claim_all := _small_btn(Vector2(170, 52), "一键领奖", _ach_claim_all)
	achieve_layer.add_child(claim_all)
	# 三分类 tab
	var tab_pos := [Vector2(170, 100), Vector2(350, 100), Vector2(530, 100)]
	for i in ACHIEVE_SCRIPT.CATEGORY_ORDER.size():
		var cat: String = ACHIEVE_SCRIPT.CATEGORY_ORDER[i]
		var tb := Button.new()
		tb.position = tab_pos[i]
		tb.size = Vector2(160, 36)
		tb.text = ACHIEVE_SCRIPT.CATEGORY_NAMES[cat]
		tb.add_theme_font_override("font", _font)
		tb.add_theme_font_size_override("font_size", 17)
		tb.pressed.connect(_ach_tab_set.bind(cat))
		achieve_layer.add_child(tb)
	# 剧情回看（v1.4）
	var story_b := _small_btn(Vector2(700, 100), "📖 剧情回看", _open_story_review)
	achieve_layer.add_child(story_b)
	_ach_reward_lbl = Label.new()
	_ach_reward_lbl.position = Vector2(870, 100)
	_ach_reward_lbl.size = Vector2(240, 36)
	_ach_reward_lbl.add_theme_font_override("font", _font)
	_ach_reward_lbl.add_theme_font_size_override("font_size", 15)
	_ach_reward_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	achieve_layer.add_child(_ach_reward_lbl)
	# 成就行（每分类最多 16 行，每行 30px）
	for r in 16:
		var nm := Label.new()
		nm.position = Vector2(180, 152 + r * 30)
		nm.size = Vector2(300, 26)
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 15)
		achieve_layer.add_child(nm)
		var dc := Label.new()
		dc.position = Vector2(490, 152 + r * 30)
		dc.size = Vector2(430, 26)
		dc.add_theme_font_override("font", _font)
		dc.add_theme_font_size_override("font_size", 14)
		achieve_layer.add_child(dc)
		var b2 := Button.new()
		b2.position = Vector2(940, 150 + r * 30)
		b2.size = Vector2(170, 28)
		b2.add_theme_font_override("font", _font)
		b2.add_theme_font_size_override("font_size", 14)
		achieve_layer.add_child(b2)
		var row_id: String = ""
		var row_i: int = r
		b2.pressed.connect(_ach_claim.bind(row_i))
		_ach_rows.append([nm, dc, b2, ""])

func _ach_tab_set(cat: String) -> void:
	_ach_tab = cat
	sfx_play("pickup")
	_ach_refresh()

func _ach_claim(row_i: int) -> void:
	if row_i >= _ach_rows.size():
		return
	var id: String = str(_ach_rows[row_i][3])
	if id == "":
		return
	var done: Dictionary = _save.get("achievements", {})
	var claimed: Dictionary = _save.get("claimed", {})
	if not done.has(id) or claimed.has(id):
		return
	var r: int = ACHIEVE_SCRIPT.reward(id)
	_save["money"] = int(_save["money"]) + r
	claimed[id] = true
	_save["claimed"] = claimed
	METADATA_SCRIPT.save_game(_save)
	sfx_play("levelup")
	float_text("🏅 领奖 +%d 存款！" % r, Vector2(640, 240), Color(1.0, 0.88, 0.45), 22, 1.2, -30.0)
	_ach_refresh()

func _ach_claim_all() -> void:
	var done: Dictionary = _save.get("achievements", {})
	var claimed: Dictionary = _save.get("claimed", {})
	var total: int = 0
	for id in done.keys():
		if not claimed.has(id):
			total += ACHIEVE_SCRIPT.reward(id)
			claimed[id] = true
	if total > 0:
		_save["money"] = int(_save["money"]) + total
		_save["claimed"] = claimed
		METADATA_SCRIPT.save_game(_save)
		sfx_play("levelup")
		float_text("🏅 一键领奖 +%d 存款！" % total, Vector2(640, 240), Color(1.0, 0.88, 0.45), 24, 1.4, -30.0)
	_ach_refresh()

func _ach_refresh() -> void:
	var done: Dictionary = _save.get("achievements", {})
	var claimed: Dictionary = _save.get("claimed", {})
	var cat_ids: Array = []
	for id in ACHIEVE_SCRIPT.ACHIEVES:
		if str(ACHIEVE_SCRIPT.ACHIEVES[id]["category"]) == _ach_tab:
			cat_ids.append(id)
	cat_ids.sort()
	var n_done: int = 0
	for id in ACHIEVE_SCRIPT.ACHIEVES:
		if done.has(id):
			n_done += 1
	_ach_title.text = "🎖 成就墙（%d/%d 已解锁）" % [n_done, ACHIEVE_SCRIPT.ACHIEVES.size()]
	_ach_reward_lbl.text = "存款 %d · 未领奖 %d 个" % [_save["money"], _count_unclaimed()]
	for r in _ach_rows.size():
		var row: Array = _ach_rows[r]
		if r < cat_ids.size():
			var id: String = str(cat_ids[r])
			var conf: Dictionary = ACHIEVE_SCRIPT.ACHIEVES[id]
			var got: bool = done.has(id)
			var got_claimed: bool = claimed.has(id)
			row[0].visible = true
			row[1].visible = true
			row[2].visible = true
			row[0].text = "%s %s" % [ACHIEVE_SCRIPT.ICON_DONE if got else ACHIEVE_SCRIPT.ICON_LOCK, conf["name"]]
			row[0].add_theme_color_override("font_color", Color(1.0, 0.9, 0.55) if got else Color(0.55, 0.55, 0.6))
			row[1].text = ACHIEVE_SCRIPT.progress_text(id, _save, _run_stats)
			row[1].add_theme_color_override("font_color", Color(0.9, 0.9, 0.9) if got else Color(0.6, 0.6, 0.62))
			row[3] = id
			if got and not got_claimed:
				row[2].text = "领奖 +%d" % ACHIEVE_SCRIPT.reward(id)
				row[2].disabled = false
			elif got:
				row[2].text = "已领"
				row[2].disabled = true
			else:
				row[2].text = "未解锁"
				row[2].disabled = true
		else:
			row[0].visible = false
			row[1].visible = false
			row[2].visible = false
			row[3] = ""

func _count_unclaimed() -> int:
	var done: Dictionary = _save.get("achievements", {})
	var claimed: Dictionary = _save.get("claimed", {})
	var n: int = 0
	for id in done.keys():
		if not claimed.has(id):
			n += 1
	return n

# 剧情回看：已看过的章节可重播
func _open_story_review() -> void:
	sfx_play("pickup")
	achieve_layer.visible = false
	var seen: Array = _save.get("story_seen", [])
	_story_ch = _chapter_id
	if not _arr_has_int(seen, _chapter_id) and seen.size() > 0:
		_story_ch = int(seen[0])
	_story_idx = 0
	state = "story"
	_build_story()
	_play_review = true

var _play_review: bool = false  # 回看模式：结束后回主菜单而非开战

# ============ v1.3 章节选择面板 ============

static var _pending_start: bool = false  # 选章后 reload 自动开局的跨实例标记

func _open_chapters() -> void:
	sfx_play("pickup")
	if chapter_layer == null:
		_build_chapters()
	chapter_layer.visible = true

func _close_chapters() -> void:
	sfx_play("pickup")
	chapter_layer.visible = false

func _build_chapters() -> void:
	chapter_layer = CanvasLayer.new()
	chapter_layer.layer = 31
	add_child(chapter_layer)
	var panel := Panel.new()
	panel.position = Vector2(190, 150)
	panel.size = Vector2(900, 420)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.07, 0.08, 0.13, 0.94)
	psb.border_color = Color(0.75, 0.65, 0.4, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	chapter_layer.add_child(panel)
	var title := Label.new()
	title.position = Vector2(190, 170)
	title.size = Vector2(900, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	title.text = "选择章节"
	chapter_layer.add_child(title)
	var unlocked: Array = _save.get("chapters_unlocked", [1])
	for i in CHAPTER_SCRIPT.chapter_count():
		var ch: Dictionary = CHAPTER_SCRIPT.get_chapter(i + 1)
		var locked: bool = not _arr_has_int(unlocked, i + 1)
		var card := Panel.new()
		card.position = Vector2(230 + i * 215, 240)
		card.size = Vector2(185, 190)
		var csb := StyleBoxFlat.new()
		if locked:
			csb.bg_color = Color(0.12, 0.12, 0.16, 0.9)
			csb.border_color = Color(0.35, 0.35, 0.4, 1.0)
		else:
			csb.bg_color = Color(0.25, 0.2, 0.12, 0.95)
			csb.border_color = Color(0.85, 0.72, 0.42, 1.0)
		csb.set_border_width_all(2)
		csb.set_corner_radius_all(12)
		card.add_theme_stylebox_override("panel", csb)
		chapter_layer.add_child(card)
		chapter_cards.append(card)
		# 章背景图（有图则用，无图深色底）
		var img := TextureRect.new()
		img.position = Vector2(10, 10)
		img.size = Vector2(165, 100)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if ResourceLoader.exists("res://assets/sprites/" + str(ch["bg"]) + ".png"):
			img.texture = load("res://assets/sprites/" + str(ch["bg"]) + ".png")
		card.add_child(img)
		var nm := Label.new()
		nm.position = Vector2(0, 116)
		nm.size = Vector2(185, 26)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65) if locked else Color(1.0, 0.95, 0.8))
		nm.text = "第%d章 %s" % [i + 1, ch["name"]]
		card.add_child(nm)
		var bt := Button.new()
		bt.position = Vector2(15, 150)
		bt.size = Vector2(155, 30)
		bt.text = "🔒 未解锁" if locked else "进入"
		bt.disabled = locked
		bt.add_theme_font_override("font", _font)
		bt.add_theme_font_size_override("font_size", 15)
		if not locked:
			bt.pressed.connect(_pick_chapter.bind(i + 1))
		card.add_child(bt)
		chapter_btns.append(bt)
	var close_b := Button.new()
	close_b.position = Vector2(590, 455)
	close_b.size = Vector2(100, 36)
	close_b.text = "关闭"
	close_b.add_theme_font_override("font", _font)
	close_b.add_theme_font_size_override("font_size", 16)
	close_b.pressed.connect(_close_chapters)
	chapter_layer.add_child(close_b)
	chapter_layer.visible = false

func _pick_chapter(id: int) -> void:
	sfx_play("pickup")
	_save["chapter"] = id
	METADATA_SCRIPT.save_game(_save)
	_pending_start = true
	get_tree().reload_current_scene()

# ============ v0.8 局外 UI：图鉴页 / 猫咖页 / 换猫面板 ============

func _open_book() -> void:
	sfx_play("pickup")
	if book_layer == null:
		_build_book()
	book_layer.visible = true

func _build_book() -> void:
	book_layer = CanvasLayer.new()
	book_layer.layer = 40
	add_child(book_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	book_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(140, 60)
	panel.size = Vector2(1000, 600)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
	psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	book_layer.add_child(panel)
	var title := Label.new()
	title.position = Vector2(200, 80)
	title.size = Vector2(880, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	title.text = "猫咪图鉴（%d/15）" % _pool.size()
	book_layer.add_child(title)
	var close := _small_btn(Vector2(1040, 72), "关闭", func() -> void: book_layer.visible = false)
	book_layer.add_child(close)
	# 5×3 网格
	var all_ids: Array = CAT_DATA_SCRIPT.CATS.keys()
	for i in all_ids.size():
		var id: String = all_ids[i]
		var col: int = i % 5
		var row: int = i / 5
		var gx: float = 200.0 + col * 185.0
		var gy: float = 140.0 + row * 175.0
		var conf: Dictionary = CAT_DATA_SCRIPT.CATS[id]
		var owned: bool = _pool.has(id)
		var box := Panel.new()
		box.position = Vector2(gx, gy)
		box.size = Vector2(160, 160)
		var bsb := StyleBoxFlat.new()
		var rc: Color = Color(0.62, 0.62, 0.62, 1.0)
		if conf["rarity"] == "SR": rc = Color(0.45, 0.62, 1.0, 1.0)
		if conf["rarity"] == "SSR": rc = Color(1.0, 0.78, 0.25, 1.0)
		bsb.bg_color = Color(0.09, 0.1, 0.16, 0.95) if owned else Color(0.05, 0.05, 0.08, 0.95)
		bsb.border_color = rc if owned else Color(0.3, 0.3, 0.34, 1.0)
		bsb.set_border_width_all(2)
		bsb.set_corner_radius_all(10)
		box.add_theme_stylebox_override("panel", bsb)
		book_layer.add_child(box)
		var ic := TextureRect.new()
		ic.position = Vector2(gx + 30, gy + 8)
		ic.size = Vector2(100, 84)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex_path: String = "res://assets/sprites/cat_" + id + ".png"
		if owned and ResourceLoader.exists(tex_path):
			ic.texture = load(tex_path)
		book_layer.add_child(ic)
		var nm := Label.new()
		nm.position = Vector2(gx, gy + 96)
		nm.size = Vector2(160, 24)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(0.95, 0.92, 0.8))
		nm.text = conf["name"] if owned else "？？？"
		book_layer.add_child(nm)
		var st := Label.new()
		st.position = Vector2(gx, gy + 124)
		st.size = Vector2(160, 26)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.add_theme_font_override("font", _font)
		st.add_theme_font_size_override("font_size", 13)
		if owned:
			st.add_theme_color_override("font_color", Color(0.75, 0.8, 0.95))
			var star: int = _save["stars"].get(id, 0)
			st.text = "%s · ★%d" % [CAT_DATA_SCRIPT.RARITY_NAMES[conf["rarity"]], star]
		else:
			st.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
			st.text = "猫咖领养解锁"
		book_layer.add_child(st)

func _open_cafe() -> void:
	sfx_play("pickup")
	if cafe_layer == null:
		_build_cafe()
	_refresh_cafe_ui()
	cafe_layer.visible = true

func _build_cafe() -> void:
	cafe_layer = CanvasLayer.new()
	cafe_layer.layer = 40
	add_child(cafe_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	cafe_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(90, 40)
	panel.size = Vector2(1100, 640)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
	psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	cafe_layer.add_child(panel)
	cafe_money = Label.new()
	cafe_money.position = Vector2(130, 58)
	cafe_money.size = Vector2(500, 32)
	cafe_money.add_theme_font_override("font", _font)
	cafe_money.add_theme_font_size_override("font_size", 22)
	cafe_money.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	cafe_layer.add_child(cafe_money)
	var close := _small_btn(Vector2(1070, 56), "关闭", func() -> void: cafe_layer.visible = false)
	cafe_layer.add_child(close)
	var lt := Label.new()
	lt.position = Vector2(130, 100)
	lt.size = Vector2(400, 26)
	lt.add_theme_font_override("font", _font)
	lt.add_theme_font_size_override("font_size", 18)
	lt.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	lt.text = "领养新猫（解锁进局内商店卡池）"
	cafe_layer.add_child(lt)
	# 12 只可领养猫：两列 6 行
	var cand: Array = []
	for id in CAT_DATA_SCRIPT.CATS.keys():
		if not METADATA_SCRIPT.STARTING_CATS.has(id):
			cand.append(id)
	cafe_rows.clear()
	for i in cand.size():
		var id: String = cand[i]
		var col: int = i % 2
		var row: int = i / 2
		var ry: float = 136.0 + row * 78.0
		var rx: float = 130.0 + col * 390.0
		var conf: Dictionary = CAT_DATA_SCRIPT.CATS[id]
		var owned: bool = _pool.has(id)
		var ic := TextureRect.new()
		ic.position = Vector2(rx, ry)
		ic.size = Vector2(56, 56)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex_path: String = "res://assets/sprites/cat_" + id + ".png"
		if ResourceLoader.exists(tex_path):
			ic.texture = load(tex_path)
			if not owned:
				ic.modulate = Color(0.18, 0.18, 0.2)
		cafe_layer.add_child(ic)
		var nm := Label.new()
		nm.position = Vector2(rx + 64, ry + 2)
		nm.size = Vector2(180, 24)
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 17)
		nm.add_theme_color_override("font_color", Color(0.95, 0.92, 0.8))
		nm.text = "%s · %s" % [conf["name"], CAT_DATA_SCRIPT.RARITY_NAMES[conf["rarity"]]]
		cafe_layer.add_child(nm)
		var cost: int = METADATA_SCRIPT.ADOPT_COST[conf["rarity"]]
		var btn := Button.new()
		btn.position = Vector2(rx + 250, ry + 2)
		btn.size = Vector2(120, 40)
		btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 15)
		btn.text = "%d 鱼干" % cost if not owned else "已领养"
		btn.disabled = owned
		var id_cap: String = id
		btn.pressed.connect(_on_adopt.bind(id_cap))
		cafe_layer.add_child(btn)
		cafe_rows.append([id, nm, btn])
	# 设施区（右侧）
	var ft := Label.new()
	ft.position = Vector2(930, 100)
	ft.size = Vector2(240, 26)
	ft.add_theme_font_override("font", _font)
	ft.add_theme_font_size_override("font_size", 18)
	ft.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	ft.text = "设施建设"
	cafe_layer.add_child(ft)
	cafe_fac_labels.clear()
	var fidx: int = 0
	for fid in METADATA_SCRIPT.FACILITIES.keys():
		var conf2: Dictionary = METADATA_SCRIPT.FACILITIES[fid]
		var fy: float = 136.0 + fidx * 96.0
		fidx += 1
		var lbl := Label.new()
		lbl.position = Vector2(930, fy)
		lbl.size = Vector2(240, 52)
		lbl.add_theme_font_override("font", _font)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.75))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cafe_layer.add_child(lbl)
		var btn2 := Button.new()
		btn2.position = Vector2(930, fy + 52)
		btn2.size = Vector2(150, 34)
		btn2.add_theme_font_override("font", _font)
		btn2.add_theme_font_size_override("font_size", 14)
		var fid_cap: String = fid
		btn2.pressed.connect(_on_upgrade.bind(fid_cap))
		cafe_layer.add_child(btn2)
		cafe_fac_labels.append([fid, lbl, btn2])

var cafe_money: Label
var cafe_rows: Array = []
var cafe_fac_labels: Array = []

func _refresh_cafe_ui() -> void:
	cafe_money.text = "存款 %d 鱼干 · 图鉴 %d/15" % [_save["money"], _pool.size()]
	for row in cafe_rows:
		var id: String = row[0]
		var nm: Label = row[1]
		var btn: Button = row[2]
		var conf: Dictionary = CAT_DATA_SCRIPT.CATS[id]
		var cost: int = METADATA_SCRIPT.ADOPT_COST[conf["rarity"]]
		var owned: bool = _pool.has(id)
		nm.modulate = Color(1, 1, 1) if owned else Color(0.75, 0.75, 0.75)
		btn.text = "已领养" if owned else "%d 鱼干" % cost
		btn.disabled = owned
	for row in cafe_fac_labels:
		var fid: String = row[0]
		var lbl: Label = row[1]
		var btn: Button = row[2]
		var conf: Dictionary = METADATA_SCRIPT.FACILITIES[fid]
		var lv: int = _save["facilities"].get(fid, 0)
		if lv >= METADATA_SCRIPT.FACILITY_MAX:
			lbl.text = "%s Lv%d/3\n%s" % [conf["name"], lv, conf["desc"]]
			btn.text = "已满级"
			btn.disabled = true
		else:
			var c: int = conf["cost"][lv]
			lbl.text = "%s Lv%d/3 → Lv%d\n%s" % [conf["name"], lv, lv + 1, conf["desc"]]
			btn.text = "升级 %d" % c
			btn.disabled = _save["money"] < c

func _on_adopt(cat_id: String) -> void:
	sfx_play("pickup")
	var r: Dictionary = METADATA_SCRIPT.try_adopt(_save, cat_id, CAT_DATA_SCRIPT.CATS)
	if r["ok"]:
		_pool = METADATA_SCRIPT.pool(_save)
		_save["stats"]["adoptions"] = int(_save["stats"].get("adoptions", 0)) + 1  # v1.4 成就统计
		METADATA_SCRIPT.save_game(_save)
		_refresh_cafe_ui()
		float_text("领养成功！%s 加入图鉴池" % CAT_DATA_SCRIPT.CATS[cat_id]["name"], Vector2(640, 200), Color(1.0, 0.9, 0.4), 20, 1.2, -30.0)
	else:
		float_text("领养失败：%s" % r["reason"], Vector2(640, 200), Color(1.0, 0.6, 0.5), 18, 1.0, -30.0)

func _on_upgrade(fid: String) -> void:
	sfx_play("pickup")
	var r: Dictionary = METADATA_SCRIPT.try_upgrade(_save, fid)
	if r["ok"]:
		METADATA_SCRIPT.save_game(_save)
		_refresh_cafe_ui()
		float_text("升级成功！%s Lv%d" % [METADATA_SCRIPT.FACILITIES[fid]["name"], r["lv"]], Vector2(640, 200), Color(1.0, 0.9, 0.4), 20, 1.2, -30.0)
	else:
		float_text("升级失败：%s" % r["reason"], Vector2(640, 200), Color(1.0, 0.6, 0.5), 18, 1.0, -30.0)

func _small_btn(pos: Vector2, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(110, 40)
	b.text = txt
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 16)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.32, 0.26, 0.16, 0.92)
	bsb.border_color = Color(0.85, 0.72, 0.42, 1.0)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", bsb)
	b.add_theme_stylebox_override("hover", bsb)
	b.add_theme_stylebox_override("pressed", bsb)
	b.pressed.connect(cb)
	return b

func _build_shop() -> void:
	shop_layer = CanvasLayer.new()
	shop_layer.layer = 20
	add_child(shop_layer)
	var panel := Panel.new()
	panel.position = Vector2(290, 140)
	panel.size = Vector2(700, 480)  # v1.1 加高一行放科技按钮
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
	# v1.1 科技研究入口（第二行按钮）
	tech_btn = _mk_shop_btn(Vector2(320, 458), Vector2(200, 40), "科技研究 🔔")
	tech_btn.pressed.connect(_open_tech)
	# v1.2 洗练 / 觉醒入口
	reroll_btn = _mk_shop_btn(Vector2(540, 458), Vector2(200, 40), "洗练装备 🔁")
	reroll_btn.pressed.connect(_open_reroll)
	awaken_btn = _mk_shop_btn(Vector2(760, 458), Vector2(200, 40), "猫咪觉醒 ✨")
	awaken_btn.pressed.connect(_open_awaken)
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

# ---------- v1.1 经济深化：利息 / 猫铃铛 / 科技树 ----------

func _hud_bell() -> void:
	if bell_lbl != null:
		bell_lbl.text = "铃铛 %d" % bells

func _apply_interest() -> void:
	var interest: int = int(fish / 100) * 5
	if interest <= 0:
		return
	var mult: float = float(_tech_effects.get("interest_mult", 1.0))
	interest = int(ceil(interest * mult))
	fish += interest
	float_text("存款利息 +%d 鱼干" % interest, Vector2(640, 260), Color(1.0, 0.85, 0.35), 18, 1.4, -30.0)
	sfx_play("pickup")

func _shop_price(cost: int) -> int:
	return maxi(int(round(cost * (1.0 - float(_tech_effects.get("shop_discount_pct", 0.0))))), 1)

func _refresh_price() -> int:
	return int(_tech_effects.get("refresh_discount", 0))

func tech_mult(key: String) -> float:
	# 供 cat_unit 读取：技能伤害乘数
	return 1.0 + float(_tech_effects.get(key, 0.0))

func _open_tech() -> void:
	sfx_play("pickup")
	if tech_layer == null:
		_build_tech()
	tech_layer.visible = true

func _close_tech() -> void:
	sfx_play("pickup")
	tech_layer.visible = false

func _build_tech() -> void:
	tech_layer = CanvasLayer.new()
	tech_layer.layer = 30
	add_child(tech_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.0, 0.5)
	tech_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(340, 90)
	panel.size = Vector2(600, 560)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
	psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	tech_layer.add_child(panel)
	var title := Label.new()
	title.position = Vector2(360, 104)
	title.size = Vector2(560, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	title.text = "猫铃铛科技（每局重置）· 铃铛 %d" % bells
	title.name = "tech_title"
	tech_layer.add_child(title)
	for i in TECH_SCRIPT.TECH_ORDER.size():
		var id: String = TECH_SCRIPT.TECH_ORDER[i]
		var t: Dictionary = TECH_SCRIPT.TECHS[id]
		var ry: float = 150.0 + i * 74.0
		var nm := Label.new()
		nm.position = Vector2(360, ry)
		nm.size = Vector2(220, 30)
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 20)
		nm.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
		nm.text = t["name"]
		tech_layer.add_child(nm)
		tech_row_names.append(nm)
		var ds := Label.new()
		ds.position = Vector2(360, ry + 30)
		ds.size = Vector2(330, 34)
		ds.add_theme_font_override("font", _font)
		ds.add_theme_font_size_override("font_size", 14)
		ds.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
		ds.text = t["desc"]
		tech_layer.add_child(ds)
		tech_row_desc.append(ds)
		var b := Button.new()
		b.position = Vector2(700, ry + 6)
		b.size = Vector2(220, 48)
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_on_tech_press.bind(id))
		tech_layer.add_child(b)
		tech_row_btns.append(b)
	var close := Button.new()
	close.position = Vector2(870, 104)
	close.size = Vector2(60, 36)
	close.text = "关闭"
	close.add_theme_font_override("font", _font)
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(_close_tech)
	tech_layer.add_child(close)
	_tech_update_ui()
	tech_layer.visible = false

func _tech_update_ui() -> void:
	if tech_layer == null:
		return
	var title: Label = tech_layer.get_node("tech_title")
	title.text = "猫铃铛科技（每局重置）· 铃铛 %d" % bells
	for i in TECH_SCRIPT.TECH_ORDER.size():
		var id: String = TECH_SCRIPT.TECH_ORDER[i]
		var t: Dictionary = TECH_SCRIPT.TECHS[id]
		var lv: int = int(_tech_levels.get(id, 0))
		var max_lv: int = t["max_level"]
		var b: Button = tech_row_btns[i]
		if lv >= max_lv:
			b.text = "已满级 Lv%d" % lv
			b.disabled = true
		else:
			var c: int = TECH_SCRIPT.cost(id, lv + 1)
			b.text = "研究 Lv%d→%d 🔔%d" % [lv, lv + 1, c]
			b.disabled = bells < c

func _on_tech_press(id: String) -> void:
	var t: Dictionary = TECH_SCRIPT.TECHS[id]
	var lv: int = int(_tech_levels.get(id, 0))
	if lv >= int(t["max_level"]):
		return
	var c: int = TECH_SCRIPT.cost(id, lv + 1)
	if bells < c:
		return
	bells -= c
	_tech_levels[id] = lv + 1
	# v1.4 成就：科技总等级（全满=11）
	var tt: int = 0
	for tid in _tech_levels:
		tt += int(_tech_levels[tid])
	_run_stats["tech_total"] = tt
	# 汇总效果
	_tech_effects = {}
	for tid in TECH_SCRIPT.TECH_ORDER:
		var tl: int = int(_tech_levels.get(tid, 0))
		if tl > 0:
			var fx: Dictionary = TECH_SCRIPT.effects(tid, tl)
			for k in fx:
				_tech_effects[k] = fx[k]
	float_text("%s 研究成功！" % t["name"], Vector2(640, 320), Color(1.0, 0.85, 0.4), 20, 1.2, -30.0)
	sfx_play("levelup")
	_recompute_bonds()
	_shop_update_ui()
	_tech_update_ui()
	_hud_bell()

# ---------- v1.2 装备洗练 + 猫咪觉醒 ----------

func _open_reroll() -> void:
	sfx_play("pickup")
	if reroll_layer == null:
		_build_reroll()
	_reroll_update_ui()
	reroll_layer.visible = true

func _close_reroll() -> void:
	sfx_play("pickup")
	reroll_layer.visible = false

func _build_reroll() -> void:
	reroll_layer = CanvasLayer.new()
	reroll_layer.layer = 32
	add_child(reroll_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.0, 0.5)
	reroll_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(390, 150)
	panel.size = Vector2(500, 420)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
	psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	reroll_layer.add_child(panel)
	var title := Label.new()
	title.position = Vector2(410, 162)
	title.size = Vector2(460, 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.8, 0.7, 1.0))
	title.text = "洗练装备（%d 存款/次，保留原词条二选一）" % ITEM_SCRIPT.REROLL_COST
	title.name = "reroll_title"
	reroll_layer.add_child(title)
	for i in 6:
		var ry: float = 210.0 + i * 52.0
		var nm := Label.new()
		nm.position = Vector2(410, ry)
		nm.size = Vector2(380, 26)
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(1, 1, 1))
		reroll_layer.add_child(nm)
		reroll_rows.append(nm)
		var b := Button.new()
		b.position = Vector2(800, ry - 3)
		b.size = Vector2(80, 32)
		b.text = "洗练"
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_on_reroll.bind(i))
		reroll_layer.add_child(b)
		reroll_btns.append(b)
	var close := Button.new()
	close.position = Vector2(820, 162)
	close.size = Vector2(60, 34)
	close.text = "关闭"
	close.add_theme_font_override("font", _font)
	close.pressed.connect(_close_reroll)
	reroll_layer.add_child(close)
	reroll_layer.visible = false

func _reroll_update_ui() -> void:
	if reroll_layer == null:
		return
	var title: Label = reroll_layer.get_node("reroll_title")
	title.text = "洗练装备（%d 存款/次，保留原词条二选一）· 存款 %d" % [ITEM_SCRIPT.REROLL_COST, int(_save.get("money", 0))]
	for i in 6:
		var nm: Label = reroll_rows[i]
		var b: Button = reroll_btns[i]
		if i < cat_units.size() and is_instance_valid(cat_units[i]) and not cat_units[i].item.is_empty():
			var cu: Variant = cat_units[i]
			nm.text = "%s：%s" % [cu.conf["name"], ITEM_SCRIPT.label(cu.item)]
			b.visible = true
			b.disabled = int(_save.get("money", 0)) < ITEM_SCRIPT.REROLL_COST
		else:
			nm.text = "" if i >= cat_units.size() or not is_instance_valid(cat_units[i]) else "%s：无装备" % cat_units[i].conf["name"]
			b.visible = false

func _on_reroll(i: int) -> void:
	if i >= cat_units.size() or not is_instance_valid(cat_units[i]):
		return
	var cu: Variant = cat_units[i]
	if cu.item.is_empty() or int(_save.get("money", 0)) < ITEM_SCRIPT.REROLL_COST:
		return
	_save["money"] = int(_save["money"]) - ITEM_SCRIPT.REROLL_COST
	_save["stats"]["rerolls"] = int(_save["stats"].get("rerolls", 0)) + 1  # v1.4 成就统计
	METADATA_SCRIPT.save_game(_save)
	cu.item["suffixes"] = ITEM_SCRIPT.reroll_suffixes(_item_rng, cu.item)
	cu.equip(cu.item)  # 触发重算
	_recompute_bonds()
	sfx_play("levelup")
	float_text("%s 的词条重铸了！" % cu.conf["name"], Vector2(640, 320), Color(0.8, 0.7, 1.0), 18, 1.2, -30.0)
	_reroll_update_ui()

func _open_awaken() -> void:
	sfx_play("pickup")
	if awaken_layer == null:
		_build_awaken()
	_awaken_update_ui()
	awaken_layer.visible = true

func _close_awaken() -> void:
	sfx_play("pickup")
	awaken_layer.visible = false

func _build_awaken() -> void:
	awaken_layer = CanvasLayer.new()
	awaken_layer.layer = 32
	add_child(awaken_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.color = Color(0.0, 0.0, 0.0, 0.5)
	awaken_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(340, 120)
	panel.size = Vector2(600, 480)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
	psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	awaken_layer.add_child(panel)
	var title := Label.new()
	title.position = Vector2(360, 132)
	title.size = Vector2(560, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.85, 0.7, 1.0))
	title.text = "猫咪觉醒（满星猫 + 1 觉醒石）· 觉醒石 %d" % awaken_stones
	title.name = "awaken_title"
	awaken_layer.add_child(title)
	for i in 6:
		var ry: float = 180.0 + i * 58.0
		var nm := Label.new()
		nm.position = Vector2(360, ry)
		nm.size = Vector2(560, 24)
		nm.add_theme_font_override("font", _font)
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(1, 1, 1))
		awaken_layer.add_child(nm)
		awaken_rows.append(nm)
		var ba := Button.new()
		ba.position = Vector2(360, ry + 24)
		ba.size = Vector2(270, 26)
		ba.add_theme_font_override("font", _font)
		ba.add_theme_font_size_override("font_size", 14)
		ba.pressed.connect(_on_awaken.bind(i, "a"))
		awaken_layer.add_child(ba)
		awaken_btns_a.append(ba)
		var bb := Button.new()
		bb.position = Vector2(650, ry + 24)
		bb.size = Vector2(270, 26)
		bb.add_theme_font_override("font", _font)
		bb.add_theme_font_size_override("font_size", 14)
		bb.pressed.connect(_on_awaken.bind(i, "b"))
		awaken_layer.add_child(bb)
		awaken_btns_b.append(bb)
	var close := Button.new()
	close.position = Vector2(870, 132)
	close.size = Vector2(60, 34)
	close.text = "关闭"
	close.add_theme_font_override("font", _font)
	close.pressed.connect(_close_awaken)
	awaken_layer.add_child(close)
	awaken_layer.visible = false

func _awaken_update_ui() -> void:
	if awaken_layer == null:
		return
	var title: Label = awaken_layer.get_node("awaken_title")
	title.text = "猫咪觉醒（满星猫 + 1 觉醒石）· 觉醒石 %d" % awaken_stones
	var awake_desc: Dictionary = load("res://scripts/cat_data.gd").AWAKEN_DESC
	for i in 6:
		var nm: Label = awaken_rows[i]
		var ba: Button = awaken_btns_a[i]
		var bb: Button = awaken_btns_b[i]
		if i < cat_units.size() and is_instance_valid(cat_units[i]):
			var cu: Variant = cat_units[i]
			if cu.awaken != "":
				nm.text = "%s：已觉醒 ✨" % cu.conf["name"]
				ba.visible = false
				bb.visible = false
			elif awake_desc.has(cu.cat_id):
				nm.text = "%s ★%d" % [cu.conf["name"], cu.star]
				var d: Dictionary = awake_desc[cu.cat_id]
				ba.text = "A·%s：%s" % [d["a"]["name"], d["a"]["desc"]]
				bb.text = "B·%s：%s" % [d["b"]["name"], d["b"]["desc"]]
				var can: bool = cu.can_awaken() and awaken_stones > 0
				ba.visible = true
				bb.visible = true
				ba.disabled = not can
				bb.disabled = not can
			else:
				nm.text = "%s：觉醒待后续版本" % cu.conf["name"]
				ba.visible = false
				bb.visible = false
		else:
			nm.text = ""
			ba.visible = false
			bb.visible = false

func _on_awaken(i: int, branch: String) -> void:
	if i >= cat_units.size() or not is_instance_valid(cat_units[i]):
		return
	var cu: Variant = cat_units[i]
	if awaken_stones <= 0 or not cu.can_awaken():
		return
	awaken_stones -= 1
	if awaken_lbl != null:
		awaken_lbl.text = "觉醒石 %d" % awaken_stones
	cu.do_awaken(branch)
	# v1.4 成就：觉醒过的猫记入存档
	var aw: Array = _save.get("awakened", [])
	if not aw.has(cu.cat_id):
		aw.append(cu.cat_id)
		_save["awakened"] = aw
		METADATA_SCRIPT.save_game(_save)
	var d: Dictionary = load("res://scripts/cat_data.gd").AWAKEN_DESC[cu.cat_id][branch]
	# 名牌加觉醒标记
	var nl: Variant = cu.get_meta("name_lbl")
	if nl != null and is_instance_valid(nl):
		nl.text = "★%s · %s" % [CAT_DATA_SCRIPT.CATS[cu.cat_id]["name"], CAT_DATA_SCRIPT.ROLE_NAMES[CAT_DATA_SCRIPT.CATS[cu.cat_id]["role"]]]
	float_text("%s 觉醒·%s！" % [cu.conf["name"], d["name"]], cu.global_position + Vector2(0, -90), Color(0.9, 0.75, 1.0), 22, 1.6, -36.0)
	sfx_play("victory")
	shake(0.4)
	_awaken_update_ui()
	_recompute_bonds()

func _refresh_shop(charge := true) -> void:
	if charge:
		var cost: int = maxi(SHOP_SCRIPT.refresh_cost(wave) - int(_buffs["refresh_discount"]) - _refresh_price(), 1)  # v0.8 招牌 + v1.1 招募达人
		if fish < cost:
			float_text("鱼干不足，刷新要 %d" % cost, Vector2(640, 330), Color(1.0, 0.6, 0.5), 18, 0.8, -40.0)
			return
		fish -= cost
		sfx_play("pickup")
	# v0.8：图鉴池 = 首发三猫 + 已领养（猫咖领养解锁进池）
	shop_slots = SHOP_SCRIPT.roll_slots(_pool, CAT_DATA_SCRIPT.CATS, _shop_rng, _ssr_seen, wave)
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
		ct.text = "%d 鱼干 · %s" % [_shop_price(cost), "升星" if owned > 0 else "新猫"]
		st.text = "★%d" % cu.star if cu != null and is_instance_valid(cu) else ""
		b.disabled = fish < _shop_price(cost)
	var rc: int = maxi(SHOP_SCRIPT.refresh_cost(wave) - int(_buffs["refresh_discount"]) - _refresh_price(), 1)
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
	var cost: int = _shop_price(SHOP_SCRIPT.cat_cost(conf["rarity"]))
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
		_run_stats["bought_any"] = true  # v1.4 成就
		if cu.star >= SHOP_SCRIPT.STAR_MAX:
			_run_stats["star3_any"] = true  # v1.4 成就：任意猫升到 3 星
		float_text("%s 升星！★%d" % [conf["name"], cu.star], cu.global_position + Vector2(0, -50), Color(1.0, 0.9, 0.4), 18, 0.8, -40.0)
		fx_burst(cu.global_position, Color(1.0, 0.9, 0.5), 10)
		sfx_play("pickup")
		shop_slots[i] = ""
	else:
		if roster.size() >= slots_cap:
			# Q2 定案：咖位满 → 换猫下场
			_open_swap(i)
			return
		fish -= cost
		_add_cat_to_roster(id)
		_run_stats["bought_any"] = true  # v1.4 成就：本局买过猫
		float_text("%s 加入猫咖！" % conf["name"], Vector2(640, 330), Color(1.0, 0.9, 0.4), 20, 1.0, -40.0)
		fx_burst(default_spots[roster.size() - 1], Color(1.0, 0.9, 0.5), 12)
		sfx_play("pickup")
		shop_slots[i] = ""
	_recompute_bonds()
	_shop_update_ui()

# Q2 换猫下场：咖位满时点新猫卡 → 选一只现有猫替换
func _open_swap(slot_i: int) -> void:
	_pending_buy_id = shop_slots[slot_i]
	_pending_buy_slot = slot_i
	if swap_layer == null:
		swap_layer = CanvasLayer.new()
		swap_layer.layer = 45
		add_child(swap_layer)
		var dim := ColorRect.new()
		dim.position = Vector2.ZERO
		dim.size = Vector2(1280, 720)
		dim.color = Color(0.0, 0.0, 0.0, 0.6)
		swap_layer.add_child(dim)
		var panel := Panel.new()
		panel.position = Vector2(390, 160)
		panel.size = Vector2(500, 380)
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.13, 0.11, 0.07, 0.97)
		psb.border_color = Color(0.85, 0.72, 0.42, 0.9)
		psb.set_border_width_all(2)
		psb.set_corner_radius_all(16)
		panel.add_theme_stylebox_override("panel", psb)
		swap_layer.add_child(panel)
		swap_title = Label.new()
		swap_title.position = Vector2(390, 178)
		swap_title.size = Vector2(500, 30)
		swap_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		swap_title.add_theme_font_override("font", _font)
		swap_title.add_theme_font_size_override("font_size", 20)
		swap_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
		swap_layer.add_child(swap_title)
		var cancel := _small_btn(Vector2(585, 472), "取消", _close_swap)
		swap_layer.add_child(cancel)
		swap_btns.clear()
		for j in 8:
			var b := Button.new()
			b.position = Vector2(440, 224 + j * 30)
			b.size = Vector2(400, 26)
			b.add_theme_font_override("font", _font)
			b.add_theme_font_size_override("font_size", 15)
			b.visible = false
			var j_cap: int = j
			b.pressed.connect(_do_swap.bind(j_cap))
			swap_layer.add_child(b)
			swap_btns.append(b)
	_refresh_swap_ui()
	swap_layer.visible = true

var _pending_buy_id: String = ""
var _pending_buy_slot: int = -1
var swap_title: Label
var swap_btns: Array = []

func _refresh_swap_ui() -> void:
	swap_title.text = "咖位已满！%s 想入队，替换谁下场？" % CAT_DATA_SCRIPT.CATS[_pending_buy_id]["name"]
	for j in swap_btns.size():
		var b: Button = swap_btns[j]
		if j < roster.size():
			b.visible = true
			var cu: Variant = cat_units[j]
			var conf: Dictionary = CAT_DATA_SCRIPT.CATS[roster[j]]
			b.text = "%s · ★%d（%s）" % [conf["name"], cu.star if is_instance_valid(cu) else 0, CAT_DATA_SCRIPT.ROLE_NAMES[conf["role"]]]
		else:
			b.visible = false

func _do_swap(j: int) -> void:
	if j < 0 or j >= roster.size():
		return
	var out_id: String = roster[j]
	var cu: Variant = cat_units[j]
	var conf_new: Dictionary = CAT_DATA_SCRIPT.CATS[_pending_buy_id]
	var cost: int = SHOP_SCRIPT.cat_cost(conf_new["rarity"])
	if fish < cost:
		_close_swap()
		return
	fish -= cost
	_run_stats["bought_any"] = true  # v1.4 成就：本局买过猫
	var home: Vector2 = cu.home if is_instance_valid(cu) else default_spots[j]
	# 下场旧猫
	if is_instance_valid(cu):
		var nl: Variant = cu.get_meta("name_lbl")
		if nl != null and is_instance_valid(nl):
			nl.queue_free()
		cu.queue_free()
	roster.remove_at(j)
	cat_units.remove_at(j)
	# 新猫在空缺位加入
	_add_cat_to_roster_at(_pending_buy_id, j, home)
	shop_slots[_pending_buy_slot] = ""
	_recompute_bonds()
	_shop_update_ui()
	float_text("%s 下场，%s 入队！" % [CAT_DATA_SCRIPT.CATS[out_id]["name"], conf_new["name"]], Vector2(640, 330), Color(1.0, 0.9, 0.4), 20, 1.0, -40.0)
	sfx_play("pickup")
	_pending_buy_id = ""  # v1.4 先清 pending 再关面板（关闭计数不误伤）
	_close_swap()

func _close_swap() -> void:
	if _pending_buy_id != "":
		_run_stats["refuse_swaps"] = int(_run_stats.get("refuse_swaps", 0)) + 1  # v1.4 成就：拒绝换猫
	if swap_layer != null:
		swap_layer.visible = false
	_pending_buy_id = ""
	_pending_buy_slot = -1

func _add_cat_to_roster_at(id: String, idx: int, home: Vector2) -> void:
	var cu: Variant = CAT_UNIT_SCRIPT.new()
	world.add_child(cu)
	cu.setup(self, id, home)
	roster.insert(idx, id)
	cat_units.insert(idx, cu)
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
	_run_stats["wave_hit"] = false  # v1.4 成就：新波重置漏鼠标记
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
	_recompute_bonds()  # v1.1 夜视效果随波次更新
	float_text("第 %d 波！" % wave, Vector2(640, 140), Color(1.0, 0.9, 0.5), 30, 1.2, -30.0)

func _spawn_one(force_kind: int = -1, p_wave: int = -1) -> void:
	var kind: int = _spawn_queue.pop_back() if (force_kind < 0 and not _spawn_queue.is_empty()) else force_kind
	var e: Variant = ENEMY_SCRIPT.new()
	enemy_layer.add_child(e)
	# v0.8 防守战：洞口渐进——前 2 波正下、3/4 波单边、第 5 波起全洞齐开（Boss 固定正下）
	# v1.3 章节：洞口数组按章节配置（2/3/4 洞），洞口径渐进规则保持「波数比例」
	var n_holes: int = hole_pos.size()
	var spawn_pos: Vector2 = hole_pos[0] if n_holes > 0 else Vector2(640.0, 690.0)
	var spawn_idx: int = 0
	if kind != 6:
		var pool: Array = [0]
		if wave == 3 and n_holes >= 2:
			pool = [0, 1]
		elif wave == 4 and n_holes >= 3:
			pool = [1, 2]
		elif wave >= 5:
			pool = range(n_holes)
		spawn_idx = pool[randi_range(0, pool.size() - 1)]
		spawn_pos = hole_pos[spawn_idx]
	# v1.5 塔防路径（GDD v1.5 Q1）：[洞口] + 支线 + 主路径 拼成完整路径传给老鼠
	var full_path: Array = [spawn_pos]
	if _chapter.has("path_spur") and spawn_idx < _chapter["path_spur"].size():
		for pt in _chapter["path_spur"][spawn_idx]:
			full_path.append(Vector2(pt))
	if _chapter.has("path_main"):
		for pt in _chapter["path_main"]:
			full_path.append(Vector2(pt))
	e.setup(self, kind, p_wave if p_wave >= 0 else wave, spawn_pos, full_path)
	# v1.3 章节 Boss：按 _chapter["boss"] 配置覆盖数值与名牌
	if kind == 6:
		e.boss_id = _chapter["boss"]
		var bc: Dictionary = CHAPTER_SCRIPT.BOSSES.get(e.boss_id, CHAPTER_SCRIPT.BOSSES["shuwang"])
		e.boss_name = bc["name"]
		e.hp = float(bc["hp"]) * (1.0 + wave * 0.06)
		e.max_hp = e.hp
		e.base_speed = float(bc["speed"])
	enemies.append(e)
	if kind == 6:
		shake(0.8)
		var boss_name: String = CHAPTER_SCRIPT.BOSSES[_chapter["boss"]]["name"]
		float_text("%s来袭！！" % boss_name, Vector2(640, 160), Color(1.0, 0.4, 0.25), 34, 1.5, -30.0)
		sfx_play("hurt")
		print("[BOSS] wave=%d spawned boss=%s" % [wave, _chapter["boss"]])

func _wave_clear() -> void:
	fish += 5 * wave
	# v1.4 成就：本波没漏鼠 → 无伤波计数
	if not bool(_run_stats.get("wave_hit", false)) and enemies.is_empty():
		_run_stats["no_hit_waves"] = int(_run_stats.get("no_hit_waves", 0)) + 1
	float_text("波次奖励 +%d 鱼干" % (5 * wave), Vector2(640, 200), Color(1.0, 0.85, 0.45), 22, 1.2, -30.0)
	sfx_play("levelup")
	if wave >= int(_chapter["waves"]):
		_end_game(true)
	else:
		_apply_interest()  # v1.1 存款利息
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
	# v1.4 连杀统计（1.5s 窗口）：10 连杀触发成就飘字
	if _combo_t > 0.0:
		_combo += 1
	else:
		_combo = 1
	_combo_t = 1.5
	if _combo >= 10 and not _combo10_done:
		_combo10_done = true
		_run_stats["combo10"] = true
		float_text("10 连杀！", Vector2(640, 180), Color(1.0, 0.65, 0.25), 26, 1.2, -30.0)
	# v1.4 Boss 击杀累计
	if e.kind == 6:
		_run_stats["boss_kills"] = int(_run_stats.get("boss_kills", 0)) + 1
	# v1.2 招财词条：全队 fish_pct 与设施鱼池叠加
	var fgain: int = int(round(e.fish * (1.0 + float(_buffs["fish_pct"]) + _suffix_total("fish_pct"))))
	fish += fgain
	# v1.1 猫铃铛掉落：精英 1、Boss 3、普通 0.5% × v1.2 幸运词条倍率
	if e.kind == 4 or e.kind == 5:
		bells += 1
		float_text("铃铛+1", e.global_position + Vector2(0, -34), Color(1.0, 0.8, 0.3), 15, 0.6, -36.0)
	elif e.kind == 6:
		bells += 3
	elif e.kind == 0 and randf() < 0.005 * _suffix_total("bell_pct"):
		bells += 1
	_hud_bell()
	# v1.2 觉醒石：Boss 必掉 1 颗
	if e.kind == 6:
		awaken_stones += 1
		float_text("觉醒石+1 ✨", e.global_position + Vector2(0, -50), Color(0.85, 0.7, 1.0), 18, 1.0, -42.0)
		if awaken_lbl != null:
			awaken_lbl.text = "觉醒石 %d" % awaken_stones
	fx_burst(e.global_position, Color(0.85, 0.3, 0.25), 8)
	float_text("+%d" % fgain, e.global_position + Vector2(0, -16), Color(1.0, 0.85, 0.45), 16, 0.6, -40.0)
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

# v1.2 词条全队汇总（招财/幸运等全局词条）
func _suffix_total(stat: String) -> float:
	var total: float = 0.0
	for cu in cat_units:
		if is_instance_valid(cu):
			for suf in cu.item.get("suffixes", []):
				if suf.get("stat", "") == stat:
					total += float(suf.get("value", 0.0))
	return total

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
	_run_stats["wave_hit"] = true  # v1.4 成就：本波漏过鼠
	var now_ms: float = float(Time.get_ticks_msec())
	if now_ms < shield_until and shield_charges > 0:
		shield_charges -= 1
		if e.kind == 6:
			_run_stats["shield_boss_blocked"] = true  # v1.4 成就：护盾挡 Boss
			float_text("护盾挡下 Boss 一击！", e.global_position + Vector2(0, -20), Color(0.6, 0.8, 1.0), 22, 1.0, -45.0)
		else:
			float_text("护盾挡下！", e.global_position + Vector2(0, -20), Color(0.6, 0.8, 1.0), 20, 0.8, -45.0)
		fx_burst(e.global_position, Color(0.55, 0.75, 1.0), 14)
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

func heal_heart(n: int = 1) -> void:
	for i in range(n):
		if hearts < MAX_HEARTS:
			hearts += 1
			float_text("猫咖 +1 心", cafe_door + Vector2(0, -90), Color(1.0, 0.7, 0.8), 20, 0.9, -40.0)
		else:
			fish += 30
			float_text("心已满 +30 鱼干", cafe_door + Vector2(0, -90), Color(1.0, 0.85, 0.45), 20, 0.9, -40.0)

# ---------- 技能 ----------

func _on_skill(idx: int) -> void:
	if idx >= cat_units.size():
		return
	_cast_skill_cu(cat_units[idx])

# v1.5 点猫放技能（GDD v1.5 Q3 按推荐）：直接对猫释放，CD 检查同技能按钮
func _cast_skill_cu(cu: Variant) -> void:
	if game_over or not is_instance_valid(cu):
		return
	if not cu.skill_ready():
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
		if OS.get_environment("AUTO_MODE") != "":
			await get_tree().process_frame
			get_tree().quit()  # AUTO_MODE 回归：落盘后自动退出
	result_lbl.visible = true
	result_sub.visible = true
	result_btn.visible = true
	# v0.8 局外结算：入账 + 客人（胜或负都结算）
	var income: int = METADATA_SCRIPT.convert_fish(fish)
	_save["money"] += income
	_save["games_played"] += 1
	# v0.8 补完：局内升星回写存档图鉴星数
	for cu in cat_units:
		if is_instance_valid(cu) and cu.star > 0:
			_save["stars"][cu.cat_id] = maxi(int(_save["stars"].get(cu.cat_id, 0)), cu.star)
	# v1.4 成就：跨局累计 stats 汇总（check_all 之前写好）
	var st: Dictionary = _save["stats"]
	st["kills"] = int(st.get("kills", 0)) + kills
	st["games"] = int(st.get("games", 0)) + 1
	st["skills_used"] = int(st.get("skills_used", 0)) + int(_run_stats.get("skills_used", 0))
	_run_stats["win"] = win
	if win:
		st["wins"] = int(st.get("wins", 0)) + 1
		var cw: Array = _save.get("chapters_won", [])
		if not _arr_has_int(cw, _chapter_id):
			cw.append(_chapter_id)
			_save["chapters_won"] = cw
	else:
		st["failures"] = int(st.get("failures", 0)) + 1
	# v1.4 成就：连续同阵容
	var sorted_roster: Array = roster.duplicate()
	sorted_roster.sort()
	var last_roster: Array = _save.get("last_roster", []).duplicate()
	last_roster.sort()
	if roster.size() > 0 and sorted_roster == last_roster:
		_save["team_streak"] = int(_save.get("team_streak", 0)) + 1
	else:
		_save["team_streak"] = 1
	_save["last_roster"] = roster.duplicate()
	# v1.5 布阵存档（GDD v1.5 §7）：记录每只猫的驻防坐标，下次开局默认还原
	var fm: Dictionary = {}
	for cu in cat_units:
		if is_instance_valid(cu):
			fm[cu.cat_id] = [cu.home.x, cu.home.y]
	_save["formation"] = fm
	_guest = METADATA_SCRIPT.roll_guest(_save)
	var guest_txt: String = ""
	if not _guest.is_empty():
		var ck: Dictionary = METADATA_SCRIPT.check_guest(_save, _guest["id"], _save["adopted"])
		METADATA_SCRIPT.set_guest_cd(_save, _guest["id"])
		st["guests"] = int(st.get("guests", 0)) + 1  # v1.4 成就：接待计数
		if ck["met"]:
			_save["money"] += ck["reward"]
			var gm: Array = _save.get("guests_met", [])
			if not gm.has(_guest["id"]):
				gm.append(_guest["id"])
				_save["guests_met"] = gm
			guest_txt = "\n客人「%s」来了：%s → 满意！存款 +%d" % [ck["name"], ck["desc"], ck["reward"]]
		else:
			guest_txt = "\n客人「%s」来了：%s → 没见到想看的猫，下次再来" % [ck["name"], ck["desc"]]
	METADATA_SCRIPT.save_game(_save)
	# v1.3 章节解锁：通关后解锁下一章
	var chapter_txt: String = ""
	if win and _chapter_id < CHAPTER_SCRIPT.chapter_count():
		var unlocked: Array = _save.get("chapters_unlocked", [1])
		var next_ch: int = _chapter_id + 1
		if not _arr_has_int(unlocked, next_ch):
			unlocked.append(next_ch)
			_save["chapters_unlocked"] = unlocked
			chapter_txt = "\n✨ 新章节解锁：%s！" % CHAPTER_SCRIPT.get_chapter(next_ch)["name"]
	# v1.4 成就检测与解锁提示
	var fresh: Array = _check_achievements()
	var ach_txt: String = ""
	if not fresh.is_empty():
		for aid in fresh:
			var aconf: Dictionary = ACHIEVE_SCRIPT.ACHIEVES[aid]
			ach_txt += "\n🏅 成就解锁：%s（+%d 存款，主菜单领奖）" % [aconf["name"], ACHIEVE_SCRIPT.reward(aid)]
	if win:
		result_lbl.text = "守到天亮！"
		result_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		result_sub.text = "猫咪们保住了猫咖！\n波次 %d/%d · 击杀 %d 只 · 赚 %d 鱼干\n结算入账 +%d（存款 %d）%s%s%s\n（按 R 或点按钮再守一夜）" % [wave, int(_chapter["waves"]), kills, fish, income, _save["money"], guest_txt, chapter_txt, ach_txt]
		sfx_play("victory")
	else:
		result_lbl.text = "猫咖失守……"
		result_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		result_sub.text = "老鼠冲进了猫咖……\n守到第 %d 波 · 击杀 %d 只 · 赚 %d 鱼干\n结算入账 +%d（存款 %d）%s%s\n（按 R 或点按钮重新来过）" % [wave, kills, fish, income, _save["money"], guest_txt, ach_txt]
		sfx_play("gameover")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	# v1.4 开场漫画：点击/空格/ESC 跳格
	if state == "story":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_story_next()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ESCAPE or event.keycode == KEY_ENTER:
				_story_next()
				return
	# v0.8 拖拽布防：准备期/商店期左键拖猫（无冷却）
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
	# v1.5 战斗期（wave）：点击猫放技能 / 拖动救急换位（GDD v1.5 Q2/Q3 按推荐）
	elif state == "wave" and not game_over:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var mp2: Vector2 = get_global_mouse_position()
				_press_pos = mp2
				_tap_dragging = false
				_tap_cat = null
				var best2: Variant = null
				var best_d2: float = 48.0
				for cu2 in cat_units:
					if is_instance_valid(cu2) and cu2.global_position.distance_to(mp2) < best_d2:
						best2 = cu2
						best_d2 = cu2.global_position.distance_to(mp2)
				if best2 != null:
					_tap_cat = best2
			else:
				if _tap_cat != null and is_instance_valid(_tap_cat):
					if _tap_dragging:
						# 拖动救急：落点=新驻防点，进入 10 秒移动冷却
						_tap_cat.home = _tap_cat.global_position
						_tap_cat.move_cd = MOVE_CD_S
						_drag_cat = null
					else:
						# 点击（未拖动）=放技能
						_cast_skill_cu(_tap_cat)
				_tap_cat = null
				_tap_dragging = false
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
	# v1.5 战斗期点猫：位移超过阈值 → 转为拖拽救急（move_cd 冷却中不可拖）
	if _tap_cat != null and is_instance_valid(_tap_cat) and not _tap_dragging and _drag_cat == null:
		if get_global_mouse_position().distance_to(_press_pos) > TAP_DRAG_PX and _tap_cat.move_cd <= 0.0:
			_tap_dragging = true
			_drag_cat = _tap_cat
			_drag_off = _tap_cat.global_position - get_global_mouse_position()
	# v1.4 连杀窗口衰减
	if _combo_t > 0.0:
		_combo_t -= delta
		if _combo_t <= 0.0:
			_combo = 0
	# v1.4 成就检测：本局是否有猫瘫倒过
	if not bool(_run_stats.get("any_down", false)) and (state == "wave" or state == "shop"):
		for cu2 in cat_units:
			if is_instance_valid(cu2) and cu2.down_until > 0.0:
				_run_stats["any_down"] = true
				break
	# v1.3 场地效果：公园水池回血（pool_regen）
	if chapter_effect == "pool_regen" and (state == "wave" or state == "shop") and not game_over:
		_pool_tick += delta
		if _pool_tick >= 1.0:
			_pool_tick = 0.0
			var pp: Vector2 = CHAPTER_SCRIPT.EFFECTS["pool_regen"]["pool_pos"]
			var pr: float = float(CHAPTER_SCRIPT.EFFECTS["pool_regen"]["pool_radius"])
			for cu in cat_units:
				if is_instance_valid(cu) and cu.global_position.distance_to(pp) <= pr:
					cu.heal(1.0)
					_run_stats["pool_heal"] = float(_run_stats.get("pool_heal", 0.0)) + 1.0  # v1.4 成就统计
					fx_burst(cu.global_position, Color(0.4, 0.75, 0.9), 3)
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
			"story":
				pass  # v1.4 开场漫画：等点击跳格（_unhandled_input）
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
	var total_w: int = int(_chapter["waves"])
	var t: float = clampf((wave - 1.0) / float(total_w), 0.0, 1.0)
	if state == "wave":
		t = clampf((wave - 0.5) / float(total_w), 0.0, 1.0)
	if _dawn_now > 0.0:
		t = 1.0
	var tint: Color = Color.WHITE.lerp(Color(0.9, 0.94, 1.0), 0.0)  # 小屋/洞口常亮
	if _bg_house != null:
		_bg_house.modulate = tint
	if _bg_hole != null:
		_bg_hole.modulate = tint

func _refresh_hud() -> void:
	hud_layer.visible = state != "menu"  # v0.9 主菜单时隐藏游戏 HUD
	wave_lbl.text = "第 %d/%d 波" % [maxi(wave, 1), int(_chapter["waves"])]
	fish_lbl.text = "鱼干 %d" % fish
	heart_lbl.text = "心 %d" % hearts
	bell_lbl.text = "铃铛 %d" % bells  # v1.1
	match state:
		"menu":
			state_lbl.text = ""
		"story":
			state_lbl.text = "第 %s 章 · %s" % ["一二三四"[_story_ch - 1] if _story_ch <= 4 else str(_story_ch), _chapter["name"]]  # v1.4 开场漫画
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
	var total_w: int = int(_chapter["waves"])
	var t: float = clampf((wave - 1.0) / float(total_w), 0.0, 1.0)
	if state == "wave":
		t = clampf((wave - 0.5) / float(total_w), 0.0, 1.0)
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
	# 老鼠洞口（下方，按章节数量）——游戏对齐层，AI 背景时仍画（开洞警示位）
	for hp in hole_pos:
		draw_circle(hp, 26.0, Color(0.05, 0.05, 0.08))
		draw_arc(hp, 26.0, 0, TAU, 20, Color(0.3, 0.28, 0.24), 3.0)
	# 猫咖基地（上方中央）：AI 背景时只画门前光区（小屋已在图里）
	var door := cafe_door
	if not _has_ai_bg:
		draw_rect(Rect2(door.x - 90, door.y - 190, 180, 140), Color(0.4, 0.3, 0.2))
		draw_colored_polygon(PackedVector2Array([
			Vector2(door.x - 100, door.y - 185), Vector2(door.x + 100, door.y - 185), Vector2(door.x, door.y - 250),
		]), Color(0.52, 0.3, 0.22))
		draw_rect(Rect2(door.x - 60, door.y - 150, 28, 28), Color(1.0, 0.85, 0.4))
		draw_rect(Rect2(door.x + 32, door.y - 150, 28, 28), Color(1.0, 0.85, 0.4))
	draw_arc(door, 46.0, 0, TAU, 24, Color(1.0, 0.85, 0.4, 0.5 + 0.3 * sin(Time.get_ticks_msec() / 400.0)), 3.0)
	draw_circle(door, 40.0, Color(0.5, 0.42, 0.3, 0.35))
