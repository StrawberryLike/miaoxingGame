extends Node3D
## 三只 3D 猫交互预览：相机自动环绕旋转
## 鼠标左键拖拽 = 手动旋转；滚轮 = 缩放；Esc = 退出
## 独立运行：godot --path miaoxing res://tools/preview3d.tscn

var _cam: Camera3D
var _pivot_yaw: float = 0.7
var _pivot_pitch: float = 0.16
var _dist: float = 3.6
var _dragging: bool = false

func _ready() -> void:
	# 环境：深色背景 + 柔和环境光
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.11, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.86, 0.96)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# 主光 + 补光
	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	dl.light_energy = 1.35
	dl.light_color = Color(1.0, 0.97, 0.9)
	add_child(dl)
	var dl2 := DirectionalLight3D.new()
	dl2.rotation_degrees = Vector3(-25.0, 140.0, 0.0)
	dl2.light_energy = 0.4
	add_child(dl2)
	# 三只猫并排
	var ids: Array[String] = ["daju", "yetong", "yunduo"]
	for i in ids.size():
		var mesh: ArrayMesh = load("res://assets/models3d/cat_%s.obj" % ids[i])
		if mesh == null:
			print("[PREVIEW3D] load failed: ", ids[i])
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = Vector3((float(i) - 1.0) * 1.6, 0.0, 0.0)
		add_child(mi)
	# 相机
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_cam.fov = 40.0
	_update_cam()

func _update_cam() -> void:
	var cp := Vector3(
		cos(_pivot_pitch) * sin(_pivot_yaw),
		sin(_pivot_pitch),
		cos(_pivot_pitch) * cos(_pivot_yaw))
	_cam.position = cp * _dist
	_cam.look_at(Vector3(0.0, 0.55, 0.0))

func _process(delta: float) -> void:
	if not _dragging:
		_pivot_yaw += delta * 0.25
		_update_cam()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_dist = maxf(1.4, _dist - 0.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_dist = minf(8.0, _dist + 0.2)
	elif event is InputEventMouseMotion and _dragging:
		_pivot_yaw -= event.relative.x * 0.008
		_pivot_pitch = clampf(_pivot_pitch + event.relative.y * 0.008, -0.9, 0.9)
		_update_cam()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().quit()
