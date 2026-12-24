extends Node3D

const MODEL_PATHS := {
	"building": "res://assets/models/msh_bldg_placeholder_lod00.glb",
	"tree": "res://assets/models/msh_prop_tree_lod00.glb",
	"pawn": "res://assets/models/msh_char_pawn_lod00.glb",
}
const TEXTURE_PATHS := {
	"icon": "res://assets/textures/tex_ui_icon_town_256.png",
	"portrait": "res://assets/textures/tex_ui_portrait_npc_256.png",
	"tile": "res://assets/textures/tex_town_ground_tile_256.png",
}
const MODEL_POSITIONS := {
	"building": Vector3(-3.5, 0.0, -2.0),
	"tree": Vector3(3.2, 0.0, -2.0),
	"pawn": Vector3(0.5, 0.0, 2.5),
}
const CAMERA_FOV := 32.0
const MOVE_SPEED := 4.0
const EXPECTED_TEXTURE_SIZE := 256

var _camera: Camera3D
var _pawn: Node3D
var _target := Vector3.ZERO
var _models: Dictionary = {}
var _textures: Dictionary = {}
var _status_label: Label

func _ready() -> void:
	_build_world()
	_build_ui()
	call_deferred("_run_verification")

func _physics_process(delta: float) -> void:
	_advance_pawn(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		set_target_from_screen(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		set_target_from_screen(event.position)

func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("b9d6e8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dce8f0")
	environment.ambient_light_energy = 0.65
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var light := DirectionalLight3D.new()
	light.name = "SunLight"
	light.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	light.light_energy = 1.15
	light.shadow_enabled = true
	add_child(light)

	_camera = Camera3D.new()
	_camera.name = "IsometricCamera"
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = CAMERA_FOV
	_camera.current = true
	add_child(_camera)
	_camera.position = Vector3(11.0, 12.5, 11.0)
	_camera.look_at(Vector3(0.0, 0.8, 0.0), Vector3.UP)

	_load_textures()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(24.0, 24.0)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color("8da06b")
	if _textures.get("tile") is Texture2D:
		ground_material.albedo_texture = _textures["tile"]
		ground_material.uv1_scale = Vector3(6.0, 6.0, 1.0)
	ground.material_override = ground_material
	add_child(ground)

	for key in MODEL_PATHS:
		var model_scene := load(MODEL_PATHS[key]) as PackedScene
		if model_scene == null:
			continue
		var instance := model_scene.instantiate()
		instance.name = "Asset_%s" % key
		instance.position = MODEL_POSITIONS.get(key, Vector3.ZERO)
		add_child(instance)
		_models[key] = instance
	_pawn = _models.get("pawn") as Node3D
	if _pawn != null:
		_target = _pawn.position

func _load_textures() -> void:
	for key in TEXTURE_PATHS:
		var texture := load(TEXTURE_PATHS[key]) as Texture2D
		if texture != null:
			_textures[key] = texture

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Phase1UI"
	add_child(layer)
	var root_control := Control.new()
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root_control)

	var row := HBoxContainer.new()
	row.position = Vector2(16.0, 16.0)
	row.add_theme_constant_override("separation", 12)
	root_control.add_child(row)

	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture = _textures.get("icon") as Texture2D
	icon_rect.custom_minimum_size = Vector2(96.0, 96.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon_rect)

	var portrait_rect := TextureRect.new()
	portrait_rect.name = "Portrait"
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_rect.texture = _textures.get("portrait") as Texture2D
	portrait_rect.custom_minimum_size = Vector2(128.0, 128.0)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(portrait_rect)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.position = Vector2(16.0, 156.0)
	_status_label.text = "Fase 1 · toca/arrastra el suelo para mover al personaje"
	root_control.add_child(_status_label)

func set_target_from_screen(screen_position: Vector2) -> bool:
	if _camera == null:
		return false
	var origin := _camera.project_ray_origin(screen_position)
	var direction := _camera.project_ray_normal(screen_position)
	if absf(direction.y) < 0.0001:
		return false
	var distance := -origin.y / direction.y
	if distance <= 0.0:
		return false
	var hit := origin + direction * distance
	hit.x = clampf(hit.x, -10.0, 10.0)
	hit.z = clampf(hit.z, -10.0, 10.0)
	hit.y = 0.0
	_target = hit
	if _status_label != null:
		_status_label.text = "Fase 1 · objetivo (%.1f, %.1f)" % [_target.x, _target.z]
	return true

func _advance_pawn(delta: float) -> void:
	if _pawn == null:
		return
	var current := _pawn.position
	var target := Vector3(_target.x, current.y, _target.z)
	if current.distance_to(target) < 0.001:
		return
	_pawn.position = current.move_toward(target, MOVE_SPEED * delta)

func _collect_meshes(node: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		meshes.append(node)
	for child in node.get_children():
		meshes.append_array(_collect_meshes(child))
	return meshes

func _run_verification() -> void:
	await get_tree().process_frame
	var errors: Array[String] = []

	for key in MODEL_PATHS:
		var model := _models.get(key) as Node3D
		if model == null:
			errors.append("modelo no cargado: %s" % key)
			continue
		var meshes := _collect_meshes(model)
		if meshes.is_empty():
			errors.append("modelo sin mallas: %s" % key)
			continue
		var total_size := Vector3.ZERO
		for mesh_instance in meshes:
			var bounds := mesh_instance.get_aabb()
			total_size = total_size.max(bounds.size)
		if total_size.length() < 0.5:
			errors.append("AABB sospechoso en %s: %s" % [key, str(total_size)])

	for key in TEXTURE_PATHS:
		var texture := _textures.get(key) as Texture2D
		if texture == null:
			errors.append("textura no cargada: %s" % key)
		elif texture.get_width() != EXPECTED_TEXTURE_SIZE or texture.get_height() != EXPECTED_TEXTURE_SIZE:
			errors.append("tamaño de textura inesperado en %s: %dx%d" % [key, texture.get_width(), texture.get_height()])

	if _camera == null or absf(_camera.fov - CAMERA_FOV) > 0.1:
		errors.append("cámara/FOV incorrectos")
	if _pawn == null:
		errors.append("peón ausente")
	else:
		var start := _pawn.position
		var viewport_size := get_viewport().get_visible_rect().size
		var moved_to_target := set_target_from_screen(Vector2(viewport_size.x * 0.68, viewport_size.y * 0.58))
		if not moved_to_target:
			errors.append("tap-to-move: raycast falló")
		elif _target.distance_to(start) < 0.05:
			errors.append("tap-to-move: objetivo sin desplazamiento")
		for _step in range(30):
			_advance_pawn(0.1)
		if _pawn.position.distance_to(start) < 0.05:
			errors.append("tap-to-move: el peón no se movió")

	if errors.is_empty():
		if _pawn != null:
			_pawn.position = MODEL_POSITIONS["pawn"]
			_target = _pawn.position
			if _status_label != null:
				_status_label.text = "Fase 1 · toca/arrastra el suelo para mover al personaje"
		var summary := "PHASE1_SMOKE_OK models=%d textures=%d" % [_models.size(), _textures.size()]
		print(summary)
		var screenshot_path := _screenshot_path()
		if screenshot_path != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(screenshot_path.get_base_dir())
			var save_error := image.save_png(screenshot_path)
			if save_error == OK:
				print("PHASE1_SCREENSHOT %s" % screenshot_path)
		if _is_autotest():
			_finish_autotest(0, summary)
	else:
		var failure := "PHASE1_SMOKE_FAIL: " + "; ".join(errors)
		push_error(failure)
		if _is_autotest():
			_finish_autotest(1, failure)

func _session_control() -> Node:
	return get_node_or_null("/root/SessionControl")

func _is_autotest() -> bool:
	if OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("PHASE1_AUTOTEST") == "1":
		return true
	var control := _session_control()
	return control != null and control.has_method("is_autotest_requested") and bool(control.call("is_autotest_requested"))

func _screenshot_path() -> String:
	var control := _session_control()
	if control != null and control.has_method("is_autotest_requested") and bool(control.call("is_autotest_requested")):
		return str(control.call("get_screenshot_path"))
	return OS.get_environment("PHASE1_SCREENSHOT")

func _finish_autotest(exit_code: int, summary: String) -> void:
	var control := _session_control()
	if control != null and control.has_method("finish_autotest") and bool(control.call("finish_autotest", exit_code, summary)):
		return
	get_tree().quit(exit_code)
