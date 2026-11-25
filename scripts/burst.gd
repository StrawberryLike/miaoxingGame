extends Node2D

## 击杀/特效粒子爆发：若干小圆点向四周飞散并淡出

var parts: Array = []
var t := 0.0
var max_life := 0.45

func setup(p: Vector2, c: Color, n: int, spd: float) -> void:
	position = p
	for i in n:
		var ang := randf() * TAU
		var v := spd * (0.4 + randf() * 0.9)
		parts.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(cos(ang), sin(ang)) * v,
			"life": max_life * (0.6 + randf() * 0.4),
			"size": 2.5 + randf() * 3.0,
			"color": c,
		})

func _process(delta: float) -> void:
	t += delta
	var all_done := true
	for p in parts:
		if p["life"] > 0.0:
			p["life"] -= delta
			p["pos"] += p["vel"] * delta
			p["vel"] *= 0.9
			all_done = false
	queue_redraw()
	if t >= max_life or all_done:
		queue_free()

func _draw() -> void:
	for p in parts:
		if p["life"] > 0.0:
			var a: float = clampf(p["life"] / (max_life * 0.6), 0.0, 1.0)
			draw_circle(p["pos"], p["size"], Color(p["color"], a))
