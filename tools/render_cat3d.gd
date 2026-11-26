extends Node
## 3D 猫渲染管线：SubViewport 512x512 透明底 → 加载 obj → 灯光相机 → 截图 PNG → 退出
## 用法：RENDER_MODEL=res://assets/models3d/cat_daju.obj RENDER_OUT=res://screenshots/cat3d_daju.png
##       godot --path miaoxing res://tools/render_cat3d.tscn --quit-after 300

var _frames: int = 3
var _done: bool = false
var _sv: SubViewport

func _ready() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(512, 512)
	_sv.transparent_bg = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_sv)
	# 环境：透明背景 + 柔和环境光
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.88, 0.98)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_sv.add_child(we)
	# 主光
	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-42.0, -38.0, 0.0)
	dl.light_energy = 1.35
	dl.light_color = Color(1.0, 0.97, 0.9)
	_sv.add_child(dl)
	# 模型
	var model_res: String = OS.get_environment("RENDER_MODEL")
	if model_res == "":
		model_res = "res://assets/models3d/cat_daju.obj"
	print("[RENDER3D] model=", model_res)
	var packed: Variant = load(model_res)
	if packed == null:
		print("[RENDER3D] FAILED load model")
		get_tree().quit()
		return
	if packed is ArrayMesh:
		var mi := MeshInstance3D.new()
		mi.mesh = packed
		_sv.add_child(mi)
		# 验证材质是否来自 mtl
		var m: ArrayMesh = packed
		for i in m.get_surface_count():
			var mat: Material = m.surface_get_material(i)
			if mat is BaseMaterial3D:
				print("[RENDER3D] surf=", m.surface_get_name(i), " albedo=", (mat as BaseMaterial3D).albedo_color)
			else:
				print("[RENDER3D] surf=", m.surface_get_name(i), " mat=", mat)
	else:
		var model: Node3D = packed.instantiate()
		_sv.add_child(model)
	# 相机（拉远让全身入画；look_at 必须在入树后调用）
	var cam := Camera3D.new()
	cam.position = Vector3(1.2, 1.02, 2.55)
	cam.fov = 32.0
	_sv.add_child(cam)
	cam.look_at(Vector3(0.0, 0.5, 0.0))
	cam.current = true

func _process(_delta: float) -> void:
	if _done:
		return
	if _frames > 0:
		_frames -= 1
		return
	_done = true
	await RenderingServer.frame_post_draw
	var img: Image = _sv.get_texture().get_image()
	var out: String = OS.get_environment("RENDER_OUT")
	if out == "":
		out = "res://screenshots/cat3d.png"
	var save_path: String = ProjectSettings.globalize_path(out)
	var err: int = img.save_png(save_path)
	print("[RENDER3D] saved err=", err, " path=", save_path, " size=", img.get_width(), "x", img.get_height())
	get_tree().quit()
