extends Node2D

## 毛球子弹

var velocity := Vector2.ZERO
var radius := 5.0
var damage := 1.0
var crit := false
var life := 1.4
var main

func setup(vel: Vector2, dmg: float, is_crit: bool) -> void:
	velocity = vel
	damage = dmg
	crit = is_crit
	radius = 7.0 if crit else 5.0

func _ready() -> void:
	main = get_tree().current_scene

func _process(delta: float) -> void:
	life -= delta
	position += velocity * delta
	if life <= 0.0 or position.x < -40 or position.x > 1320 or position.y < -40 or position.y > 760:
		main.bullets.erase(self)
		queue_free()
		return
	for e in main.enemies:
		if e.dead:
			continue
		var rr: float = radius + e.radius
		if e.global_position.distance_squared_to(global_position) <= rr * rr:
			e.take_hit(damage, crit)
			main.bullets.erase(self)
			queue_free()
			return
	queue_redraw()

func _draw() -> void:
	var c := Color(1, 0.9, 0.5) if crit else Color(1, 1, 1)
	draw_circle(Vector2.ZERO, radius, c)
	draw_line(-velocity.normalized() * 12.0, Vector2.ZERO, Color(c, 0.35), 2.5)
