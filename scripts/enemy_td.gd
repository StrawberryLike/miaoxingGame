extends Node2D
# 老鼠：沿蜿蜒小路从洞口走向猫咖。到达终点扣猫咖 1 心。

enum Kind { NORMAL, FAST, FAT, BIG }

const KIND_CONF := {
	Kind.NORMAL: {"hp": 40.0, "speed": 60.0, "radius": 11.0, "color": Color(0.62, 0.60, 0.58), "fish": 3},
	Kind.FAST:   {"hp": 22.0, "speed": 100.0, "radius": 8.0, "color": Color(0.82, 0.36, 0.32), "fish": 3},
	Kind.FAT:    {"hp": 80.0, "speed": 40.0, "radius": 17.0, "color": Color(0.45, 0.56, 0.78), "fish": 6},
	Kind.BIG:    {"hp": 150.0, "speed": 45.0, "radius": 22.0, "color": Color(0.55, 0.40, 0.26), "fish": 15},
}

var kind: int = Kind.NORMAL
var main: Variant = null
var path_points: PackedVector2Array = PackedVector2Array()
var _seg_lens: PackedFloat32Array = PackedFloat32Array()
var _total_len: float = 1.0
var progress: float = 0.0          # 已走像素距离
var hp: float = 40.0
var max_hp: float = 40.0
var base_speed: float = 60.0
var fish: int = 3
var slow_power: float = 0.0        # 0~1
var slow_until: float = 0.0        # msec 时间戳
var stun_until: float = 0.0        # msec 时间戳（眩晕/定身期间不移动）
var _dead: bool = false

func setup(p_main: Variant, p_kind: int, p_wave: int) -> void:
	main = p_main
	kind = p_kind
	var conf: Dictionary = KIND_CONF[p_kind]
	hp = conf["hp"] * (1.0 + p_wave * 0.06)
	max_hp = hp
	base_speed = conf["speed"]
	fish = conf["fish"]
	path_points = main.PATH_POINTS
	_recalc_segs()
	# 平衡性测试后门：DEBUG_HARD 环境变量放大敌人（正常游玩不存在该变量，无影响）
	if OS.get_environment("DEBUG_HARD") != "":
		hp *= 10.0
		max_hp = hp
		base_speed = conf["speed"] * 1.6

func _recalc_segs() -> void:
	_seg_lens.clear()
	_total_len = 0.0
	for i in range(path_points.size() - 1):
		var l: float = path_points[i].distance_to(path_points[i + 1])
		_seg_lens.append(l)
		_total_len += l

func _pos_at(p: float) -> Vector2:
	var d: float = clampf(p, 0.0, _total_len)
	for i in range(_seg_lens.size()):
		if d <= _seg_lens[i]:
			var t: float = d / _seg_lens[i] if _seg_lens[i] > 0.0 else 0.0
			return path_points[i].lerp(path_points[i + 1], t)
		d -= _seg_lens[i]
	return path_points[path_points.size() - 1]

func apply_slow(power: float, duration: float) -> void:
	slow_power = maxf(slow_power, power)
	var now_ms: float = float(Time.get_ticks_msec())
	slow_until = maxf(slow_until, now_ms + duration * 1000.0)

# 眩晕/定身（技能用）：期间完全停止移动
func stun(duration: float) -> void:
	var now_ms: float = float(Time.get_ticks_msec())
	stun_until = maxf(stun_until, now_ms + duration * 1000.0)

# 沿路径击退：progress 倒退 dist 像素（不倒退出洞口）
func knockback(dist: float) -> void:
	progress = maxf(0.0, progress - dist)
	global_position = _pos_at(progress)

func take_hit(damage: float) -> void:
	if _dead:
		return
	hp -= damage
	if hp <= 0.0:
		die()

func die() -> void:
	if _dead:
		return
	_dead = true
	if is_instance_valid(main) and main.has_method("on_enemy_killed"):
		main.on_enemy_killed(self)
	queue_free()

func _process(delta: float) -> void:
	if _dead:
		return
	var now_ms: float = float(Time.get_ticks_msec())
	if now_ms < stun_until:
		queue_redraw()
		return  # 定身：不移动
	if now_ms > slow_until:
		slow_power = 0.0
	var speed: float = base_speed * (1.0 - slow_power)
	progress += speed * delta
	if progress >= _total_len:
		progress = _total_len
		if is_instance_valid(main) and main.has_method("on_enemy_reached"):
			main.on_enemy_reached(self)
		queue_free()
		return
	global_position = _pos_at(progress)

func _draw() -> void:
	var conf: Dictionary = KIND_CONF[kind]
	var r: float = conf["radius"]
	var col: Color = conf["color"]
	# 尾巴
	draw_line(Vector2.ZERO, Vector2(-r * 1.6, -r * 0.2), Color(0.85, 0.72, 0.72), 2.0)
	# 身体
	draw_circle(Vector2.ZERO, r, col)
	# 耳朵
	draw_circle(Vector2(-r * 0.5, -r * 0.85), r * 0.45, col)
	draw_circle(Vector2(r * 0.5, -r * 0.85), r * 0.45, col)
	# 眼睛
	draw_circle(Vector2(r * 0.32, -r * 0.15), r * 0.16, Color(0.9, 0.15, 0.12))
	draw_circle(Vector2(-r * 0.32, -r * 0.15), r * 0.16, Color(0.9, 0.15, 0.12))
	# 定身标记：头顶问号
	var now_ms: float = float(Time.get_ticks_msec())
	if now_ms < stun_until:
		draw_circle(Vector2(0, -r - 14.0), r * 0.5, Color(0.95, 0.9, 0.3, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(-4.0, -r - 8.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.15, 0.12, 0.05))
	# 血条
	if hp < max_hp - 0.5:
		var w: float = r * 2.0
		draw_rect(Rect2(-w / 2.0, -r - 10.0, w, 4.0), Color(0.15, 0.15, 0.15, 0.7))
		draw_rect(Rect2(-w / 2.0, -r - 10.0, w * clampf(hp / max_hp, 0.0, 1.0), 4.0), Color(0.95, 0.35, 0.3))
