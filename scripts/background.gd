extends Node2D

## 背景：深色草地 + 随机草点 + 四边暗角

var grass_dots: Array = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261125
	for i in 300:
		grass_dots.append({
			"pos": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)),
			"size": 1.0 + rng.randf() * 2.2,
			"c": Color(0.22, 0.32, 0.14, rng.randf_range(0.3, 0.8)),
		})
	queue_redraw()

func _draw() -> void:
	# 底色
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.105, 0.145, 0.085))
	# 草点
	for d in grass_dots:
		draw_circle(d["pos"], d["size"], d["c"])
	# 暗角：四边三层渐深黑带
	for i in 3:
		var a := 0.05 + i * 0.05
		var w := 22.0 - i * 6.0
		draw_rect(Rect2(0, i * 8, 1280, w), Color(0, 0, 0, a))
		draw_rect(Rect2(0, 720 - i * 8 - w, 1280, w), Color(0, 0, 0, a))
		draw_rect(Rect2(i * 8, 0, w, 720), Color(0, 0, 0, a))
		draw_rect(Rect2(1280 - i * 8 - w, 0, w, 720), Color(0, 0, 0, a))
