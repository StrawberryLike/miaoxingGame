extends Node2D
# 猫单位（v0.6 泛化版）：15 只猫，配置来自 cat_data.gd
# 攻击模式：single 单体弹（追踪弹）/ aoe 范围诅咒（减速+伤害）/ aura 常驻光环（减速+周期伤害）
# 与 tower.gd 接口对齐（setup/cast_skill/_find_target/upgrade_cost），接入 main_td 时替换调用点即可

const ATTACK_MODE := {
	"daju": "single",
	"yetong": "aoe",
	"yunduo": "aura",
}

const SKILL_CD := {"daju": 20.0, "yetong": 24.0, "yunduo": 28.0}

var cat_id: String = "daju"
var main: Variant = null
var conf: Dictionary = {}
var star: int = 0                 # 升星 0-3（同名合成）
var level: int = 1                # 兼容旧 v0.3 升级接口
var dmg: float = 22.0
var max_hp: float = 220.0
var hp: float = 220.0
var atk_range: float = 210.0
var atk_interval: float = 0.75
var skill_cd: float = 20.0
# 羁绊加成后的基础值缓存（apply_bonds 基于此重算，避免叠加漂移）
var _base_dmg: float = 22.0
var _base_interval: float = 0.75
var _base_cd: float = 20.0
var slow_on_hit: bool = false
var _cd_timer: float = 0.0
var _skill_timer: float = 0.0
var _flash: float = 0.0
var _dot_timer: float = 0.0
var facing: Vector2 = Vector2(1, 0)

func setup(p_main: Variant, p_id: String, spot: Vector2) -> void:
	main = p_main
	cat_id = p_id
	conf = load("res://scripts/cat_data.gd").CATS[p_id]
	global_position = spot
	_apply_stats()

func _apply_stats() -> void:
	var mult: float = load("res://scripts/shop_logic.gd").star_mult(star)
	_base_dmg = conf["atk"] * mult
	max_hp = conf["hp"] * mult
	hp = max_hp
	atk_range = conf["range"]
	_base_interval = conf["atk_spd"]
	_base_cd = SKILL_CD.get(cat_id, 20.0)
	# 重置羁绊叠加
	dmg = _base_dmg
	atk_interval = _base_interval
	skill_cd = _base_cd
	slow_on_hit = false

# 应用羁绊加成（effects 来自 BondSystem.compute）
func apply_bonds(effects: Dictionary) -> void:
	var atk_pct: float = effects.get("atk_pct", 0.0)
	var atk_spd_pct: float = effects.get("atk_spd_pct", 0.0)
	var cd_pct: float = effects.get("cd_pct", 0.0)
	dmg = _base_dmg * (1.0 + atk_pct)
	atk_interval = _base_interval / (1.0 + atk_spd_pct)
	skill_cd = _base_cd * (1.0 + cd_pct)
	slow_on_hit = effects.get("slow_on_hit", false)

func attack_mode() -> String:
	return ATTACK_MODE.get(cat_id, "single")

func star_up() -> void:
	star = mini(star + 1, load("res://scripts/shop_logic.gd").STAR_MAX)
	_apply_stats()

# ── 兼容旧升级接口（v0.3 遗留；v0.6 起成长走升星/装备）──
func upgrade_cost() -> int:
	return -1

func apply_upgrade() -> void:
	pass

func _find_target() -> Variant:
	if not is_instance_valid(main):
		return null
	var best: Variant = null
	var best_prog: float = -1.0
	for e in main.enemies:
		if is_instance_valid(e) and e.has_method("take_hit"):
			if global_position.distance_to(e.global_position) <= atk_range + 20.0:
				if e.progress > best_prog:
					best_prog = e.progress
					best = e
	return best

func cast_skill() -> void:
	if not is_instance_valid(main):
		return
	match conf.get("skill", ""):
		"taishan":
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("take_hit"):
					e.take_hit(dmg * 2.0)
					main.fx_burst(e.global_position, Color(0.95, 0.8, 0.35), 8)
			main.shake(0.5)
			main.float_text("泰山压顶！", global_position + Vector2(0, -60), Color(1.0, 0.85, 0.4))
		"yekong":
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("apply_slow"):
					e.apply_slow(0.6, 3.0)
				if is_instance_valid(e) and e.has_method("take_hit") and global_position.distance_to(e.global_position) <= atk_range + 40.0:
					e.take_hit(dmg * 3.0)
			_flash = 0.5
			main.float_text("夜之恐惧！", global_position + Vector2(0, -60), Color(0.6, 0.5, 0.95))
		"wenrou":
			main.heal_heart()
			_flash = 0.5
		_:
			pass  # v0.7 新技能接入点
	main.sfx_play("levelup")

func _process(delta: float) -> void:
	if not is_instance_valid(main):
		return
	_flash = maxf(0.0, _flash - delta)
	_skill_timer = maxf(0.0, _skill_timer - delta)
	_cd_timer -= delta
	match attack_mode():
		"single":
			if _cd_timer <= 0.0:
				var t: Variant = _find_target()
				if is_instance_valid(t):
					_cd_timer = atk_interval
					facing = (t.global_position - global_position).normalized()
					var p: Variant = preload("res://scripts/projectile.gd").new()
					p.global_position = global_position + facing * 24.0
					main.bullet_layer.add_child(p)
					p.setup(main, t, dmg, 480.0)
					main.sfx_play("shoot")
		"aoe":
			if _cd_timer <= 0.0:
				var t: Variant = _find_target()
				if is_instance_valid(t):
					_cd_timer = atk_interval
					facing = (t.global_position - global_position).normalized()
					_flash = 0.25
					for e in main.enemies:
						if is_instance_valid(e) and e.has_method("take_hit"):
							if global_position.distance_to(e.global_position) <= atk_range + 20.0:
								e.take_hit(dmg)
								e.apply_slow(0.35, 1.2)
		"aura":
			var any_near: bool = false
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("apply_slow"):
					if global_position.distance_to(e.global_position) <= atk_range + 20.0:
						e.apply_slow(0.12, 0.5)
						any_near = true
			_dot_timer -= delta
			if any_near and _dot_timer <= 0.0:
				_dot_timer = 2.0
				for e in main.enemies:
					if is_instance_valid(e) and e.has_method("take_hit"):
						if global_position.distance_to(e.global_position) <= atk_range + 20.0:
							e.take_hit(dmg)
	queue_redraw()

func _cat_color() -> Color:
	var col := Color.from_string(conf.get("color", "#FFFFFF"), Color.WHITE)
	return col

func _draw() -> void:
	var col: Color = _cat_color()
	var belly: Color = col.lightened(0.35)
	# 猫位垫
	draw_circle(Vector2.ZERO, 30.0, Color(0.35, 0.32, 0.24, 0.55))
	draw_arc(Vector2.ZERO, 30.0, 0, TAU, 24, Color(0.75, 0.7, 0.55, 0.8), 2.0)
	# 攻击范围圈
	var ring_col: Color
	if attack_mode() == "aura":
		ring_col = Color(0.99, 0.88, 0.55, 0.25 + _flash * 0.4)
	elif attack_mode() == "aoe":
		ring_col = Color(0.55, 0.45, 0.85, 0.12 + _flash * 0.6)
	else:
		ring_col = Color(0.95, 0.85, 0.6, 0.10)
	draw_arc(Vector2.ZERO, atk_range, 0, TAU, 48, ring_col, 2.0)
	# 猫身体
	var perp: Vector2 = Vector2(-facing.y, facing.x)
	draw_line(Vector2.ZERO, -facing * 26.0 + perp * 8.0, col, 5.0)
	draw_circle(-facing * 26.0 + perp * 8.0, 4.0, col)
	draw_circle(Vector2.ZERO, 17.0, col)
	draw_circle(facing * 5.0, 11.0, belly)
	draw_circle(facing * 4.0 + perp * 13.0, 6.5, col)
	draw_circle(facing * 4.0 - perp * 13.0, 6.5, col)
	draw_circle(facing * 4.0 + perp * 13.0, 3.2, belly)
	draw_circle(facing * 4.0 - perp * 13.0, 3.2, belly)
	draw_circle(facing * 9.0 + perp * 6.0, 2.6, Color(0.95, 0.9, 0.4))
	draw_circle(facing * 9.0 - perp * 6.0, 2.6, Color(0.95, 0.9, 0.4))
	draw_circle(facing * 10.0 + perp * 6.0, 1.1, Color(0.1, 0.1, 0.1))
	draw_circle(facing * 10.0 - perp * 6.0, 1.1, Color(0.1, 0.1, 0.1))
	draw_circle(facing * 13.0, 1.8, Color(0.88, 0.5, 0.5))
	# 升星标记
	for i in range(star):
		draw_circle(Vector2(-24.0 + i * 10.0, -28.0), 3.0, Color(1.0, 0.9, 0.4))
