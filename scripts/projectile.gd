extends Node2D
# 毛球弹：大橘的攻击弹，追踪目标，命中伤害。

const LIFETIME := 1.6

var velocity: Vector2 = Vector2(480, 0)
var damage: float = 20.0
var target: Variant = null          # enemy_td 实例
var main: Variant = null
var _age: float = 0.0

func setup(p_main: Variant, p_target: Variant, p_damage: float, p_speed: float) -> void:
	main = p_main
	target = p_target
	damage = p_damage
	if is_instance_valid(target):
		velocity = (target.global_position - global_position).normalized() * p_speed

func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	if is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		if to_target.length() <= 30.0:
			_hit_target()
			return
		# 追踪：朝目标当前方向微调
		velocity = velocity.slerp(to_target.normalized() * velocity.length(), 6.0 * delta)
	global_position += velocity * delta
	if global_position.x < -60 or global_position.x > 1340 or global_position.y < -60 or global_position.y > 780:
		queue_free()

func _hit_target() -> void:
	if is_instance_valid(main) and main.has_method("fx_burst"):
		main.fx_burst(global_position, Color(0.95, 0.82, 0.45), 6)
	if is_instance_valid(main) and main.has_method("sfx_play"):
		main.sfx_play("hit")
	if is_instance_valid(target) and target.has_method("take_hit"):
		target.take_hit(damage)
	queue_free()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color(0.93, 0.83, 0.55))
	draw_circle(Vector2.ZERO, 3.5, Color(1.0, 0.97, 0.85))
