extends CharacterBody2D

## 老鼠敌人：普通鼠 / 快鼠 / 胖鼠 / 大老鼠

enum Kind { NORMAL, FAST, FAT, BIG }

var kind := Kind.NORMAL
var radius := 10.0
var hp := 1.0
var speed := 100.0
var exp_value := 1
var color := Color(0.62, 0.62, 0.68)
var dead := false

var main

func setup(k: int, hp_scale: float) -> void:
	kind = k
	match kind:
		Kind.NORMAL:
			radius = 10.0
			hp = 1.0
			speed = 100.0
			exp_value = 1
			color = Color(0.62, 0.62, 0.68)
		Kind.FAST:
			radius = 7.0
			hp = 1.0
			speed = 175.0
			exp_value = 1
			color = Color(0.92, 0.35, 0.32)
		Kind.FAT:
			radius = 20.0
			hp = 12.0 * hp_scale
			speed = 55.0
			exp_value = 3
			color = Color(0.35, 0.42, 0.66)
		Kind.BIG:
			radius = 18.0
			hp = 8.0 * hp_scale
			speed = 64.0
			exp_value = 5
			color = Color(0.55, 0.4, 0.28)

func _ready() -> void:
	main = get_tree().current_scene

func _physics_process(delta: float) -> void:
	if dead or main.game_over or not is_instance_valid(main.player):
		return
	var dir: Vector2 = (main.player.global_position - global_position).normalized()
	velocity = dir * speed
	move_and_slide()

func take_hit(dmg: float, crit: bool) -> void:
	if dead:
		return
	hp -= dmg
	main.spawn_damage_number(global_position + Vector2(randf_range(-8, 8), -radius - 6),
		str(int(dmg)) + ("!" if crit else ""),
		Color(1, 0.85, 0.25) if crit else Color(1, 1, 1),
		18 if crit else 14)
	main.play_hit()
	if hp <= 0.0:
		die()

func die() -> void:
	if dead:
		return
	dead = true
	main.on_enemy_killed(self)
	queue_free()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	# 身体
	draw_circle(Vector2.ZERO, radius, color)
	# 耳朵
	var ear := radius * 0.45
	draw_circle(Vector2(-radius * 0.4, -radius * 0.75), ear, color.darkened(0.15))
	draw_circle(Vector2(radius * 0.4, -radius * 0.75), ear, color.darkened(0.15))
	# 眼睛（红点）
	var eye_r := radius * 0.14
	draw_circle(Vector2(-radius * 0.3, -radius * 0.1), eye_r, Color(0.95, 0.2, 0.2))
	draw_circle(Vector2(radius * 0.3, -radius * 0.1), eye_r, Color(0.95, 0.2, 0.2))
	# 尾巴
	draw_arc(Vector2(-radius, radius * 0.5), radius * 0.9, -0.6, 1.9, 8, Color(color.darkened(0.2)), radius * 0.16)
