extends Node3D

const REVIEW_ASSETS := [
	{"id": "crate_trellis2_full", "path": "res://assets/models/msh_prop_crate_trellis2_lod00.glb"},
	{"id": "crate_trellis2_fast", "path": "res://assets/models/msh_prop_crate_trellis2_fast_lod00.glb"},
	{"id": "mug_trellis2_fast", "path": "res://assets/models/msh_prop_mug_trellis2_fast_lod00.glb"},
	{"id": "lantern_trellis2_fast", "path": "res://assets/models/msh_prop_lantern_trellis2_fast_lod00.glb"},
	{"id": "stool_trellis2_fast", "path": "res://assets/models/msh_prop_stool_trellis2_fast_lod00.glb"},
	{"id": "market_stall", "path": "res://assets/models/msh_prop_market_stall_lod00.glb"},
	{"id": "cafe_table", "path": "res://assets/models/msh_prop_cafe_table_lod00.glb"},
	{"id": "shelf", "path": "res://assets/models/msh_prop_shelf_lod00.glb"},
	{"id": "bldg_euro_lod00", "path": "res://assets/models/msh_bldg_euro_townhouse_lod00.glb"},
	{"id": "bldg_euro_lod01", "path": "res://assets/models/msh_bldg_euro_townhouse_lod01.glb"},
	{"id": "bldg_euro_lod02", "path": "res://assets/models/msh_bldg_euro_townhouse_lod02.glb"},
	{"id": "sculpt_bust_mayor", "path": "res://assets/models/msh_sculpt_bust_mayor_lod00.glb"},
	{"id": "sculpt_obelisk_memorial", "path": "res://assets/models/msh_sculpt_obelisk_memorial_lod00.glb"},
	{"id": "delivery_van", "path": "res://assets/models/msh_prop_delivery_van_lod00.glb"},
	{"id": "civic_pump", "path": "res://assets/models/msh_prop_civic_pump_lod00.glb"},
	{"id": "char_nieves", "path": "res://assets/models/msh_char_nieves_lod00.glb"},
]
const CAMERA_DIRECTION := Vector3(0.8, 0.45, 1.0)
const CAMERA_FOV := 30.0
const SQUARE_SIZE := 1024

var _camera: Camera3D
var _report: Array = []


func _ready() -> void:
	get_window().size = Vector2i(SQUARE_SIZE, SQUARE_SIZE)
	_build_stage()
	call_deferred("_run")


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("bfc2c6")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e3e8ee")
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.name = "ReviewEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.rotation_degrees = Vector3(-55.0, -28.0, 0.0)
	key.light_energy = 1.25
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-22.0, 130.0, 0.0)
	fill.light_energy = 0.35
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.name = "RimLight"
	rim.rotation_degrees = Vector3(-15.0, -160.0, 0.0)
	rim.light_energy = 0.25
	add_child(rim)

	_camera = Camera3D.new()
	_camera.name = "ReviewCamera"
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = CAMERA_FOV
	_camera.current = true
	add_child(_camera)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color("b4b6b8")
	ground_material.roughness = 0.92
	ground.material_override = ground_material
	add_child(ground)


func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, output)


func _combined_aabb(node: Node) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(node, meshes)
	var has_aabb := false
	var result := AABB()
	for mesh_instance in meshes:
		var local_aabb := mesh_instance.get_aabb()
		var transform := mesh_instance.global_transform
		var corners := [
			Vector3(local_aabb.position.x, local_aabb.position.y, local_aabb.position.z),
			Vector3(local_aabb.end.x, local_aabb.position.y, local_aabb.position.z),
			Vector3(local_aabb.position.x, local_aabb.end.y, local_aabb.position.z),
			Vector3(local_aabb.end.x, local_aabb.end.y, local_aabb.position.z),
			Vector3(local_aabb.position.x, local_aabb.position.y, local_aabb.end.z),
			Vector3(local_aabb.end.x, local_aabb.position.y, local_aabb.end.z),
			Vector3(local_aabb.position.x, local_aabb.end.y, local_aabb.end.z),
			Vector3(local_aabb.end.x, local_aabb.end.y, local_aabb.end.z),
		]
		for corner in corners:
			var world_point: Vector3 = transform * corner
			if not has_aabb:
				result = AABB(world_point, Vector3.ZERO)
				has_aabb = true
			else:
				result = result.expand(world_point)
	return result


func _frame_camera(aabb: AABB) -> void:
	var center := aabb.get_center()
	var radius := aabb.size.length() * 0.5
	var distance := radius / tan(deg_to_rad(CAMERA_FOV * 0.5)) * 1.15
	var direction := CAMERA_DIRECTION.normalized()
	_camera.position = center + direction * distance
	_camera.look_at(center, Vector3.UP)


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _draw_calls() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _run() -> void:
	var output_dir := OS.get_environment("ASSET_REVIEW_DIR")
	if output_dir == "":
		output_dir = ProjectSettings.globalize_path("res://builds/reviews/pbr_individual")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await _settle()
	var base_draw_calls := _draw_calls()
	for asset in REVIEW_ASSETS:
		var asset_id: String = asset["id"]
		var packed := load(str(asset["path"])) as PackedScene
		if packed == null:
			push_error("ASSET_REVIEW_FAIL no se pudo cargar %s" % asset["path"])
			get_tree().quit(1)
			return
		var instance := packed.instantiate() as Node3D
		if instance == null:
			push_error("ASSET_REVIEW_FAIL no se pudo instanciar %s" % asset["path"])
			get_tree().quit(1)
			return
		instance.name = asset_id
		add_child(instance)
		await _settle()
		var aabb := _combined_aabb(instance)
		_frame_camera(aabb)
		await _settle()
		var image := get_viewport().get_texture().get_image()
		var output_path := output_dir.path_join("pbr_%s.png" % asset_id)
		var save_error := image.save_png(output_path)
		var entry := {
			"id": asset_id,
			"path": asset["path"],
			"output": output_path,
			"saved": save_error == OK,
			"bounds_position": [aabb.position.x, aabb.position.y, aabb.position.z],
			"bounds_size": [aabb.size.x, aabb.size.y, aabb.size.z],
			"viewport": [image.get_width(), image.get_height()],
			"draw_calls_incremental": _draw_calls() - base_draw_calls,
			"fov": CAMERA_FOV,
			"camera_direction": [CAMERA_DIRECTION.x, CAMERA_DIRECTION.y, CAMERA_DIRECTION.z],
		}
		_report.append(entry)
		print("ASSET_REVIEW_ITEM " + JSON.stringify(entry))
		instance.queue_free()
		await get_tree().process_frame
	var report_path := output_dir.path_join("asset_review_report.json")
	var report_file := FileAccess.open(report_path, FileAccess.WRITE)
	if report_file != null:
		report_file.store_string(JSON.stringify(_report, "\t"))
		report_file.close()
	print("ASSET_REVIEW_OK count=%d dir=%s" % [_report.size(), output_dir])
	get_tree().quit(0)
