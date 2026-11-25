extends Node2D

## 小鱼干：磁吸拾取，升级经验

var radius := 5.0
var magnet_r := 120.0
var collect_r := 30.0
var speed := 430.0
var main

func _ready() -> void:
	main = get_tree().current_scene

func _process(delta: float) -> void:
	if main.game_over or not is_instance_valid(main.player):
		return
	var to_p: Vector2 = main.player.global_position - global_position
	var d: float = to_p.length()
	var mag: float = magnet_r * main.player.magnet_mul
	if d < mag:
		global_position += to_p.normalized() * speed * delta
		speed += 600.0 * delta
	if d < collect_r:
		main.play_pickup()
		main.player.gain_exp(1)
		main.pickups.erase(self)
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(1, 0.75, 0.25))
	draw_line(Vector2(-4, 0), Vector2(4, 0), Color(0.6, 0.4, 0.1), 1.6)
