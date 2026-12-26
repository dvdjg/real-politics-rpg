extends Node3D

const ASSETS := [
	{"id": "crate_procedural", "path": "res://assets/models/msh_prop_crate_lod00.glb", "position": Vector3(-1.5, 0.0, -0.5)},
	{"id": "crate_trellis2_full", "path": "res://assets/models/msh_prop_crate_trellis2_lod00.glb", "position": Vector3(-0.78, 0.0, -0.5)},
	{"id": "crate_trellis2_fast", "path": "res://assets/models/msh_prop_crate_trellis2_fast_lod00.glb", "position": Vector3(-0.06, 0.0, -0.5)},
	{"id": "mug_trellis2_fast", "path": "res://assets/models/msh_prop_mug_trellis2_fast_lod00.glb", "position": Vector3(0.1, 0.0, 0.72)},
	{"id": "lantern_trellis2_fast", "path": "res://assets/models/msh_prop_lantern_trellis2_fast_lod00.glb", "position": Vector3(-1.2, 0.0, 0.55)},
	{"id": "stool_trellis2_fast", "path": "res://assets/models/msh_prop_stool_trellis2_fast_lod00.glb", "position": Vector3(0.75, 0.0, 0.38)},
]
const CAMERA_POSITION := Vector3(2.6, 2.2, 4.4)
const CAMERA_TARGET := Vector3(0.0, 0.22, 0.05)
const DEFAULT_SCREENSHOT := "res://builds/reviews/asset_compare.png"
const DEFAULT_REPORT := "res://builds/reviews/asset_compare.json"

var _instances: Dictionary = {}
var _errors: Array[String] = []
var _base_draw_calls := 0


func _ready() -> void:
	get_window().size = Vector2i(1400, 800)
	_build_stage()
	_load_assets()
	call_deferred("_run")


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("b7c8d6")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfe8ef")
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.name = "CompareEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "KeyLight"
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-25.0, 130.0, 0.0)
	fill.light_energy = 0.35
	add_child(fill)

	var camera := Camera3D.new()
	camera.name = "CompareCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 35.0
	camera.current = true
	add_child(camera)
	camera.position = CAMERA_POSITION
	camera.look_at(CAMERA_TARGET, Vector3.UP)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.0, 12.0)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color("879468")
	ground_material.roughness = 0.95
	ground.material_override = ground_material
	add_child(ground)


func _load_assets() -> void:
	for asset in ASSETS:
		var path: String = asset["path"]
		var packed := load(path) as PackedScene
		if packed == null:
			_errors.append("no se pudo cargar %s" % path)
			continue
		var instance := packed.instantiate() as Node3D
		if instance == null:
			_errors.append("no se pudo instanciar %s" % path)
			continue
		instance.name = str(asset["id"])
		instance.position = asset["position"]
		add_child(instance)
		_instances[str(asset["id"])] = instance


func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, output)


func _mesh_stats(node: Node) -> Dictionary:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(node, meshes)
	var triangles := 0
	var vertices := 0
	var surfaces := 0
	var materials: Dictionary = {}
	for mesh_instance in meshes:
		var mesh := mesh_instance.mesh
		if mesh == null:
			continue
		for surface_index in mesh.get_surface_count():
			surfaces += 1
			var arrays := mesh.surface_get_arrays(surface_index)
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices != null and indices.size() > 0:
				triangles += int(indices.size() / 3)
			else:
				var positions = arrays[Mesh.ARRAY_VERTEX]
				if positions != null:
					triangles += int(positions.size() / 3)
			var vertex_array = arrays[Mesh.ARRAY_VERTEX]
			if vertex_array != null:
				vertices += vertex_array.size()
			var material := mesh.surface_get_material(surface_index)
			if material != null:
				var key := material.resource_name if material.resource_name != "" else str(material.get_instance_id())
				materials[key] = true
	return {
		"mesh_instances": meshes.size(),
		"surfaces": surfaces,
		"triangles": triangles,
		"vertices": vertices,
		"materials": materials.keys(),
	}


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _draw_calls() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _run() -> void:
	await _settle()
	for instance in _instances.values():
		(instance as Node3D).visible = false
	await _settle()
	_base_draw_calls = _draw_calls()
	var assets_report: Array = []
	for asset in ASSETS:
		var asset_id: String = asset["id"]
		if not _instances.has(asset_id):
			continue
		var instance: Node3D = _instances[asset_id]
		var stats := _mesh_stats(instance)
		instance.visible = true
		await _settle()
		stats["id"] = asset_id
		stats["path"] = asset["path"]
		stats["draw_calls_incremental"] = _draw_calls() - _base_draw_calls
		assets_report.append(stats)
		instance.visible = false
	for instance in _instances.values():
		(instance as Node3D).visible = true
	await _settle()
	var total_draw_calls := _draw_calls() - _base_draw_calls

	var screenshot_path := OS.get_environment("ASSET_COMPARE_SCREENSHOT")
	if screenshot_path == "":
		screenshot_path = ProjectSettings.globalize_path(DEFAULT_SCREENSHOT)
	DirAccess.make_dir_recursive_absolute(screenshot_path.get_base_dir())
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var screenshot_error := image.save_png(screenshot_path)
	var report := {
		"tool": "asset_compare",
		"renderer": RenderingServer.get_video_adapter_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"window": [1400, 800],
		"base_draw_calls": _base_draw_calls,
		"total_draw_calls_props_incremental": total_draw_calls,
		"assets": assets_report,
		"errors": _errors,
		"screenshot": screenshot_path,
		"screenshot_saved": screenshot_error == OK,
	}
	var report_path := OS.get_environment("ASSET_COMPARE_REPORT")
	if report_path == "":
		report_path = ProjectSettings.globalize_path(DEFAULT_REPORT)
	DirAccess.make_dir_recursive_absolute(report_path.get_base_dir())
	var report_file := FileAccess.open(report_path, FileAccess.WRITE)
	if report_file != null:
		report_file.store_string(JSON.stringify(report, "\t"))
		report_file.close()
	print("ASSET_COMPARE_OK " + JSON.stringify(report))
	get_tree().quit(0 if _errors.is_empty() and screenshot_error == OK else 1)
