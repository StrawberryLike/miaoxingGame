extends Node2D
# 猫塔：品种 = 塔。大橘单体弹 / 夜瞳范围诅咒 / 云朵安抚光环。

enum CatKind { ORANGE, BLACK, RAGDOLL }

const CATS := {
	CatKind.ORANGE: {
		"name": "大橘", "role": "单体猛攻", "color": Color(0.91, 0.58, 0.24), "belly": Color(1.0, 0.92, 0.75),
		"range": 210.0, "interval": 0.75, "damage": 22.0, "proj_speed": 480.0,
		"skill": "泰山压顶", "skill_cd": 20.0, "skill_desc": "对全场老鼠造成重击伤害",
	},
	CatKind.BLACK: {
		"name": "夜瞳", "role": "诅咒减速", "color": Color(0.20, 0.19, 0.26), "belly": Color(0.42, 0.40, 0.50),
		"range": 170.0, "interval": 1.1, "damage": 8.0, "proj_speed": 0.0,
		"skill": "夜之恐惧", "skill_cd": 24.0, "skill_desc": "全场减速 3 秒 + 圈内伤害",
	},
	CatKind.RAGDOLL: {
		"name": "云朵", "role": "光环治疗", "color": Color(0.92, 0.90, 0.86), "belly": Color(0.99, 0.97, 0.94),
		"range": 220.0, "interval": 1.0, "damage": 2.0, "proj_speed": 0.0,
		"skill": "温柔之光", "skill_cd": 28.0, "skill_desc": "猫咖回复 1 点爱心",
	},
}

var kind: int = CatKind.ORANGE
var main: Variant = null
var level: int = 1
var dmg: float = 22.0
var atk_range: float = 210.0
var atk_interval: float = 0.75
var skill_cd: float = 20.0
var _cd_timer: float = 0.0
var _skill_timer: float = 0.0
var _flash: float = 0.0
var _dot_timer: float = 0.0
var facing: Vector2 = Vector2(1, 0)

func setup(p_main: Variant, p_kind: int, spot: Vector2) -> void:
	main = p_main
	kind = p_kind
	var conf: Dictionary = CATS[p_kind]
	global_position = spot
	dmg = conf["damage"]
	atk_range = conf["range"]
	atk_interval = conf["interval"]
	skill_cd = conf["skill_cd"]

func upgrade_cost() -> int:
	if level >= 3:
		return -1
	return [25, 50, 100][level - 1]

func apply_upgrade() -> void:
	level += 1
	dmg *= 1.2
	atk_range *= 1.1
	atk_interval *= 0.92
	skill_cd *= 0.92

func _find_target() -> Variant:
	# 打「走在最前面的老鼠」（progress 最大）且在射程内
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
	var conf: Dictionary = CATS[kind]
	match kind:
		CatKind.ORANGE:
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("take_hit"):
					e.take_hit(dmg * 2.0)
					main.fx_burst(e.global_position, Color(0.95, 0.8, 0.35), 8)
			main.shake(0.5)
			main.float_text("泰山压顶！", global_position + Vector2(0, -60), Color(1.0, 0.85, 0.4))
		CatKind.BLACK:
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("apply_slow"):
					e.apply_slow(0.6, 3.0)
				if is_instance_valid(e) and e.has_method("take_hit") and global_position.distance_to(e.global_position) <= atk_range + 40.0:
					e.take_hit(dmg * 3.0)
			_flash = 0.5
			main.float_text("夜之恐惧！", global_position + Vector2(0, -60), Color(0.6, 0.5, 0.95))
		CatKind.RAGDOLL:
			main.heal_heart()
			_flash = 0.5
	main.sfx_play("levelup")

func _process(delta: float) -> void:
	if not is_instance_valid(main):
		return
	_flash = maxf(0.0, _flash - delta)
	_skill_timer = maxf(0.0, _skill_timer - delta)
	_cd_timer -= delta
	var conf: Dictionary = CATS[kind]
	match kind:
		CatKind.ORANGE:
			if _cd_timer <= 0.0:
				var t: Variant = _find_target()
				if is_instance_valid(t):
					_cd_timer = atk_interval
					facing = (t.global_position - global_position).normalized()
					var p: Variant = preload("res://scripts/projectile.gd").new()
					p.global_position = global_position + facing * 24.0
					main.bullet_layer.add_child(p)
					p.setup(main, t, dmg, conf["proj_speed"])
					main.sfx_play("shoot")
		CatKind.BLACK:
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
		CatKind.RAGDOLL:
			# 光环常驻：范围内减速 + 周期小伤害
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

func _draw() -> void:
	var conf: Dictionary = CATS[kind]
	var col: Color = conf["color"]
	# 猫位垫
	draw_circle(Vector2.ZERO, 30.0, Color(0.35, 0.32, 0.24, 0.55))
	draw_arc(Vector2.ZERO, 30.0, 0, TAU, 24, Color(0.75, 0.7, 0.55, 0.8), 2.0)
	# 光环圈
	if kind == CatKind.RAGDOLL:
		draw_arc(Vector2.ZERO, atk_range, 0, TAU, 48, Color(0.99, 0.88, 0.55, 0.25 + _flash * 0.4), 2.0)
	elif kind == CatKind.BLACK:
		draw_arc(Vector2.ZERO, atk_range, 0, TAU, 48, Color(0.55, 0.45, 0.85, 0.12 + _flash * 0.6), 2.0)
	else:
		draw_arc(Vector2.ZERO, atk_range, 0, TAU, 48, Color(0.95, 0.85, 0.6, 0.10), 2.0)
	# 猫身体
	var perp: Vector2 = Vector2(-facing.y, facing.x)
	# 尾巴
	draw_line(Vector2.ZERO, -facing * 26.0 + perp * 8.0, col, 5.0)
	draw_circle(-facing * 26.0 + perp * 8.0, 4.0, col)
	# 身体
	draw_circle(Vector2.ZERO, 17.0, col)
	# 肚皮
	draw_circle(facing * 5.0, 11.0, conf["belly"])
	# 耳朵
	draw_circle(facing * 4.0 + perp * 13.0, 6.5, col)
	draw_circle(facing * 4.0 - perp * 13.0, 6.5, col)
	draw_circle(facing * 4.0 + perp * 13.0, 3.2, conf["belly"])
	draw_circle(facing * 4.0 - perp * 13.0, 3.2, conf["belly"])
	# 眼睛
	draw_circle(facing * 9.0 + perp * 6.0, 2.6, Color(0.95, 0.9, 0.4))
	draw_circle(facing * 9.0 - perp * 6.0, 2.6, Color(0.95, 0.9, 0.4))
	draw_circle(facing * 10.0 + perp * 6.0, 1.1, Color(0.1, 0.1, 0.1))
	draw_circle(facing * 10.0 - perp * 6.0, 1.1, Color(0.1, 0.1, 0.1))
	# 鼻子
	draw_circle(facing * 13.0, 1.8, Color(0.88, 0.5, 0.5))
	# 等级星
	for i in range(level):
		draw_circle(Vector2(-24.0 + i * 10.0, -28.0), 3.0, Color(1.0, 0.9, 0.4))
