extends Node2D

## 浮动文字：伤害数字 / 连杀提示 / 其他提示，上浮淡出

static var _font: SystemFont

var text := ""
var color := Color.WHITE
var size := 18
var life := 0.7
var t := 0.0
var vy := -55.0

func _init() -> void:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Arial"])

func setup(p: Vector2, txt: String, c: Color, sz := 18, life_s := 0.7, rise := -55.0) -> void:
	position = p
	text = txt
	color = c
	size = sz
	life = life_s
	vy = rise

func _process(delta: float) -> void:
	t += delta
	position.y += vy * delta
	if t >= life:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var a: float = clampf(1.0 - t / life, 0.0, 1.0)
	var base := Vector2(-100, size * 0.35)
	draw_string(_font, base + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, Color(0, 0, 0, a * 0.8))
	draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, Color(color, a))
