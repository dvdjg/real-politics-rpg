extends Node3D

const MODEL_PATHS := {
	"building": "res://assets/models/msh_bldg_euro_townhouse_lod00.glb",
	"building_neighbor": "res://assets/models/msh_bldg_euro_townhouse_lod01.glb",
	"building_far": "res://assets/models/msh_bldg_euro_townhouse_lod02.glb",
	"tree": "res://assets/models/msh_prop_street_planter_lod00.glb",
}
const MARCELINO_PATH := "res://assets/models/msh_char_marcelino_lod00.glb"
const PROTAGONIST_PATH := "res://assets/models/msh_char_protagonist_lod00.glb"
const NIEVES_PATH := "res://assets/models/msh_char_nieves_lod00.glb"
const ROQUE_PATH := "res://assets/models/msh_char_roque_lod00.glb"
const MARCELINO_ANIMATION_PATH := "res://assets/animations/res_anim_humanoid_core.tres"
const ADVANCED_PROPS := [
	{"name": "Asset_MarketStall", "path": "res://assets/models/msh_prop_market_stall_lod00.glb", "position": Vector3(3.6, 0.0, -2.0), "rotation_y": -12.0},
	{"name": "Asset_Shelf", "path": "res://assets/models/msh_prop_shelf_lod00.glb", "position": Vector3(-1.25, 0.0, -2.7), "rotation_y": 90.0},
	{"name": "Asset_CafeTable", "path": "res://assets/models/msh_prop_cafe_table_lod00.glb", "position": Vector3(2.5, 0.0, 1.2), "rotation_y": 15.0},
	{"name": "Asset_StoolA", "path": "res://assets/models/msh_prop_stool_lod00.glb", "position": Vector3(2.0, 0.0, 0.8), "rotation_y": 0.0},
	{"name": "Asset_StoolB", "path": "res://assets/models/msh_prop_stool_lod00.glb", "position": Vector3(3.0, 0.0, 1.3), "rotation_y": 45.0},
	{"name": "Asset_Bottle", "path": "res://assets/models/msh_prop_bottle_green_lod00.glb", "position": Vector3(2.43, 0.79, 1.14), "rotation_y": 20.0},
	{"name": "Asset_Mug", "path": "res://assets/models/msh_prop_mug_trellis2_fast_lod00.glb", "position": Vector3(2.61, 0.79, 1.31), "rotation_y": -25.0},
	{"name": "Asset_Crate", "path": "res://assets/models/msh_prop_crate_lod00.glb", "position": Vector3(4.95, 0.0, -1.35), "rotation_y": -15.0},
	{"name": "Asset_CrateTrellis", "path": "res://assets/models/msh_prop_crate_trellis2_fast_lod00.glb", "position": Vector3(2.2, 0.0, -1.25), "rotation_y": 20.0},
	{"name": "Asset_Lantern", "path": "res://assets/models/msh_prop_lantern_lod00.glb", "position": Vector3(4.95, 0.48, -1.35), "rotation_y": 25.0},
	{"name": "Asset_Signpost", "path": "res://assets/models/msh_prop_signpost_lod00.glb", "position": Vector3(-0.2, 0.0, 3.15), "rotation_y": 10.0},
	{"name": "Asset_Pump", "path": "res://assets/models/msh_prop_civic_pump_lod00.glb", "position": Vector3(4.9, 0.0, 1.6), "rotation_y": -15.0},
	{"name": "Asset_Van", "path": "res://assets/models/msh_prop_delivery_van_lod00.glb", "position": Vector3(5.1, 0.0, -3.4), "rotation_y": 20.0},
	{"name": "Asset_BustMayor", "path": "res://assets/models/msh_sculpt_bust_mayor_lod00.glb", "position": Vector3(0.2, 0.0, -2.9), "rotation_y": -10.0},
	{"name": "Asset_Obelisk", "path": "res://assets/models/msh_sculpt_obelisk_memorial_lod00.glb", "position": Vector3(-8.8, 0.0, -2.4), "rotation_y": 0.0},
	{"name": "Asset_StreetLampA", "path": "res://assets/models/msh_prop_street_lamp_lod00.glb", "position": Vector3(-2.4, 0.0, 2.9), "rotation_y": 0.0},
	{"name": "Asset_StreetLampB", "path": "res://assets/models/msh_prop_street_lamp_lod00.glb", "position": Vector3(-4.8, 0.0, 1.0), "rotation_y": 20.0},
	{"name": "Asset_StreetBench", "path": "res://assets/models/msh_prop_street_bench_lod00.glb", "position": Vector3(-7.2, 0.0, 4.4), "rotation_y": 180.0},
	{"name": "Asset_StreetFountain", "path": "res://assets/models/msh_prop_street_fountain_lod00.glb", "position": Vector3(-7.2, 0.0, 2.2), "rotation_y": 15.0},
]
const TEXTURE_PATHS := {
	"icon": "res://assets/textures/tex_ui_icon_town_256.png",
	"portrait": "res://assets/textures/tex_ui_portrait_npc_256.png",
	"tile": "res://assets/textures/tex_town_ground_tile_512.png",
}
const TEXTURE_SIZES := {
	"icon": Vector2i(256, 256),
	"portrait": Vector2i(256, 256),
	"tile": Vector2i(512, 512),
}
const CAMERA_FOV := 32.0
const MOVE_SPEED := 4.0
const INTERACTION_RANGE := 1.8
const PLAYER_START := Vector3(1.2, 0.0, 2.4)
const NPC_POSITION := Vector3(-3.0, 0.0, -0.65)
const NIEVES_POSITION := Vector3(-0.7, 0.0, 0.6)
const ROQUE_POSITION := Vector3(3.85, 0.0, 0.15)
const BUILDING_POSITION := Vector3(-4.4, 0.0, -3.2)
const NEIGHBOR_BUILDING_POSITION := Vector3(1.7, 0.0, -6.0)
const FAR_BUILDING_POSITION := Vector3(7.6, 0.0, -8.4)
const TREE_POSITION := Vector3(-8.9, 0.0, 0.6)
const DOOR_POSITION := Vector3(-4.4, 1.32, -1.49)
const DATA_TOKEN_POSITION := Vector3(-3.45, 0.45, -0.85)
const CAMERA_POSITION := Vector3(20.0, 21.6, 20.0)
const CAMERA_TARGET := Vector3(-0.8, 4.6, -1.2)
const NAV_CELL_SIZE := 0.5
const NAV_WORLD_HALF := 10.0
const NAV_GRID_SIZE := 40
const NAV_AGENT_RADIUS := 0.34
const NAV_NO_GOAL := Vector3(1.0e9, 1.0e9, 1.0e9)
const TRIMESH_COLLIDER_KEYS := ["building", "building_neighbor", "building_far"]
const SAVE_PATH := "user://saves/phase2_state.json"
const TRACE_PATH := "user://logs/phase2_smoke.jsonl"
const DATA_TEXT := "La licencia de obra está en el cajón 4 del archivo municipal."
const DOOR_LOCKED_COLOR := Color("6b4a2f")
const DOOR_UNLOCKED_COLOR := Color("3fa34d")

var _camera: Camera3D
var _player: Node3D
var _npc: Node3D
var _models: Dictionary = {}
var _textures: Dictionary = {}
var _rule: Object
var _logger: Object
var _target := Vector3.ZERO
var _errors: Array[String] = []
var _status_label: Label
var _metrics_label: Label
var _interaction_panel: PanelContainer
var _talk_button: Button
var _ask_button: Button
var _dialogue_button: Button
var _save_button: Button
var _load_button: Button
var _close_button: Button
var _door_mesh: MeshInstance3D
var _door_material: StandardMaterial3D
var _data_token: MeshInstance3D
var _load_started_ms: int = 0
var _frames_sampled: int = 0
var _frame_seconds_total: float = 0.0
var _metrics_timer: float = 0.0
var _autotest_running: bool = false
var _last_interaction_message: String = ""
var _pc_mode: bool = false
var _pc_autotest_running: bool = false
var _pc_screenshot_path: String = ""
var _sim_minute: int = 8 * 60
var _sim_minute_f: float = 8.0 * 60.0
var _sim_day: int = 1
var _pc_speed_index: int = 0
var _pc_paused: bool = false
var _pc_light_energy: float = 1.15
var _pc_profile: CharacterProfile
var _pc_backend: LLMBackend
var _pc_cycle: AgentDecisionCycle
var _pc_panel: PanelContainer
var _pc_clock_label: Label
var _pc_backend_label: Label
var _pc_lore_label: Label
var _pc_lore_profiles: Array[CharacterProfile] = []
var _pc_needs_label: Label
var _pc_dialogue_label: Label
var _pc_pause_button: Button
var _pc_speed_button: Button
var _pc_save_button: Button
var _pc_load_button: Button
var _pc_turn_button: Button
var _pc_director_button: Button
var _pc_director_label: Label
var _pc_director: DirectorAgent
var _pc_last_director_actions: int = 0
var _pc_last_director_backend: String = "none"
var _pc_turn_thread: Thread
var _pc_turn_in_progress: bool = false
var _pc_turn_cancel_requested: bool = false
var _pc_ui_timer: float = 0.0
var _pc_last_backend: String = ""
var _pc_last_action: String = ""
var _pc_last_dialogue: String = ""
var _colliders: Array[Dictionary] = []
var _collision_bodies: Dictionary = {}
var _nav_astar: AStarGrid2D
var _nav_path: PackedVector3Array = PackedVector3Array()
var _nav_goal: Vector3 = NAV_NO_GOAL
var _nav_debug_overlay: MeshInstance3D
var _player_animation: AnimationPlayer
var _dialogue_engine: DialogueSpikeEngine
var _dialogue_panel: PanelContainer
var _dialogue_title_label: Label
var _dialogue_scene_label: Label
var _dialogue_transcript: RichTextLabel
var _dialogue_options_box: VBoxContainer
var _dialogue_close_button: Button
var _lore_profiles: Array[CharacterProfile] = []
var _lore_button: Button
var _lore_panel: PanelContainer
var _lore_list: VBoxContainer
var _lore_close_button: Button

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--dialogue-spike"):
		call_deferred("_open_dialogue_spike")
		return
	if OS.get_cmdline_user_args().has("--voice-spike"):
		call_deferred("_open_voice_lab")
		return
	if OS.get_cmdline_user_args().has("--voice-spike-legacy"):
		call_deferred("_open_voice_spike")
		return
	_load_started_ms = Time.get_ticks_msec()
	_pc_autotest_running = OS.get_cmdline_user_args().has("--pc-autotest")
	_pc_mode = _is_pc_mode()
	_pc_screenshot_path = OS.get_environment("RP_PC_SCREENSHOT")
	_autotest_running = _is_autotest() and not _pc_autotest_running
	_dialogue_engine = DialogueSpikeEngine.new()
	_build_rule()
	_initialize_logger()
	_lore_profiles = NpcLoreLoader.load_directory("res://data/lore_npcs")
	if _lore_profiles.size() != 12:
		_record_error("el lore debe cargar 12 NPCs; cargados=%d" % _lore_profiles.size())
	_build_world()
	_build_ui()
	if _pc_mode:
		_initialize_pc_app()
	_apply_rule_visuals()
	_update_status_ui()
	_update_proximity_ui()
	var load_ms := Time.get_ticks_msec() - _load_started_ms
	_log_event("scene_loaded", "load_ms=%d lore_npcs=%d" % [load_ms, _lore_profiles.size()], load_ms)
	if _autotest_running:
		call_deferred("_run_autotest")
	elif _pc_autotest_running:
		call_deferred("_run_pc_autotest")
	elif _pc_mode and _pc_screenshot_path != "":
		call_deferred("_run_pc_screenshot")

func _process(delta: float) -> void:
	if delta > 0.0:
		_frame_seconds_total += delta
		_frames_sampled += 1
	if _pc_mode:
		if _pc_turn_in_progress:
			_poll_pc_turn()
		elif not _pc_autotest_running and not _pc_paused:
			_advance_pc_world(delta * 60.0 * _pc_speed_value())
		_pc_ui_timer += delta
		if _pc_ui_timer >= 0.25:
			_pc_ui_timer = 0.0
			_update_pc_ui()
	if not _autotest_running:
		_metrics_timer += delta
		if _metrics_timer >= 5.0:
			_metrics_timer = 0.0
			_log_metrics("fps")
	_update_metrics_label()

func _physics_process(delta: float) -> void:
	_advance_player(delta)
	_update_proximity_ui()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		if _nav_debug_overlay != null:
			_nav_debug_overlay.visible = not _nav_debug_overlay.visible
			get_viewport().set_input_as_handled()
		return
	if _dialogue_panel != null and _dialogue_panel.visible:
		return
	if _lore_panel != null and _lore_panel.visible:
		return
	if _interaction_panel != null and _interaction_panel.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		set_target_from_screen(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		set_target_from_screen(event.position)

func _build_rule() -> void:
	if not ClassDB.class_exists("NativeSocialRule"):
		_record_error("NativeSocialRule no está registrada")
		return
	_rule = ClassDB.instantiate("NativeSocialRule")
	if _rule == null:
		_record_error("no se pudo instanciar NativeSocialRule")

func _initialize_logger() -> void:
	if not ClassDB.class_exists("NativeLogger"):
		_record_error("NativeLogger no está registrada")
		return
	_logger = ClassDB.instantiate("NativeLogger")
	if _logger == null:
		_record_error("no se pudo instanciar NativeLogger")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://logs"))
	var append_trace := not _autotest_running
	var initialized := bool(_logger.call("initialize", TRACE_PATH, append_trace))
	if not initialized:
		_record_error("no se pudo inicializar la traza JSONL: %s" % str(_logger.call("get_last_error")))
		_logger = null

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
	_camera.position = CAMERA_POSITION
	_camera.look_at(CAMERA_TARGET, Vector3.UP)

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
		ground_material.uv1_scale = Vector3(10.0, 10.0, 1.0)
	ground.material_override = ground_material
	add_child(ground)

	_add_static_model("building", BUILDING_POSITION)
	_add_static_model("building_neighbor", NEIGHBOR_BUILDING_POSITION, -10.0)
	_add_static_model("building_far", FAR_BUILDING_POSITION, -24.0)
	_add_static_model("tree", TREE_POSITION)
	_add_advanced_props()
	_door_mesh = MeshInstance3D.new()
	_door_mesh.name = "Door"
	var door_box := BoxMesh.new()
	door_box.size = Vector3(0.9, 1.8, 0.15)
	_door_mesh.mesh = door_box
	_door_material = StandardMaterial3D.new()
	_door_material.albedo_color = DOOR_LOCKED_COLOR
	_door_material.roughness = 0.7
	_door_mesh.material_override = _door_material
	_door_mesh.position = DOOR_POSITION
	add_child(_door_mesh)

	_data_token = MeshInstance3D.new()
	_data_token.name = "DataToken"
	var token_sphere := SphereMesh.new()
	token_sphere.radius = 0.22
	token_sphere.height = 0.44
	_data_token.mesh = token_sphere
	var token_material := StandardMaterial3D.new()
	token_material.albedo_color = Color("ffd54a")
	token_material.emission_enabled = true
	token_material.emission = Color("ffc107")
	token_material.emission_energy_multiplier = 1.5
	_data_token.material_override = token_material
	_data_token.position = DATA_TOKEN_POSITION
	_data_token.visible = false
	var token_label := Label3D.new()
	token_label.name = "TokenLabel"
	token_label.text = "Dato"
	token_label.position = Vector3(0.0, 0.75, 0.0)
	token_label.font_size = 32
	token_label.pixel_size = 0.01
	token_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	token_label.modulate = Color("ffd54a")
	_data_token.add_child(token_label)
	add_child(_data_token)

	var player_scene := load(PROTAGONIST_PATH) as PackedScene
	if player_scene == null:
		_record_error("no se pudo cargar el GLB del protagonista")
	else:
		_player = _instantiate_pawn(player_scene, "Player", PLAYER_START, "Tú", true)
		var marcelino_scene := load(MARCELINO_PATH) as PackedScene
		if marcelino_scene != null:
			_npc = _instantiate_character(marcelino_scene, "NPC_Marcelino", NPC_POSITION, "Marcelino", 2.25)
		else:
			_record_error("no se pudo cargar el GLB de Marcelino; usando protagonista de reserva")
			_npc = _instantiate_pawn(player_scene, "NPC_Marcelino", NPC_POSITION, "Marcelino")
		var nieves_scene := load(NIEVES_PATH) as PackedScene
		if nieves_scene != null:
			_instantiate_character(nieves_scene, "NPC_Nieves", NIEVES_POSITION, "Nieves", 2.1)
		else:
			_record_error("no se pudo cargar el GLB de Nieves")
		var roque_scene := load(ROQUE_PATH) as PackedScene
		if roque_scene != null:
			_instantiate_character(roque_scene, "NPC_Roque", ROQUE_POSITION, "Roque", 2.15)
		else:
			_record_error("no se pudo cargar el GLB de Roque")
	if _player != null:
		_target = _player.position
	_build_navigation()

func _load_textures() -> void:
	for key in TEXTURE_PATHS:
		var texture := load(TEXTURE_PATHS[key]) as Texture2D
		if texture == null:
			_record_error("textura no cargada: %s" % key)
			continue
		_textures[key] = texture
		var expected: Vector2i = TEXTURE_SIZES[key]
		if texture.get_width() != expected.x or texture.get_height() != expected.y:
			_record_error("tamaño inesperado en textura %s: %dx%d" % [key, texture.get_width(), texture.get_height()])

func _add_static_model(key: String, position: Vector3, rotation_y: float = 0.0) -> Node3D:
	var scene := load(MODEL_PATHS[key]) as PackedScene
	if scene == null:
		_record_error("no se pudo cargar el modelo %s" % key)
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		_record_error("no se pudo instanciar el modelo %s" % key)
		return null
	instance.name = "Asset_%s" % key
	instance.position = position
	instance.rotation_degrees.y = rotation_y
	add_child(instance)
	_models[key] = instance
	_add_mesh_collider(instance, "Col_%s" % key, TRIMESH_COLLIDER_KEYS.has(key))
	return instance

func _add_advanced_props() -> void:
	for entry in ADVANCED_PROPS:
		var scene := load(str(entry["path"])) as PackedScene
		var node_name := str(entry["name"])
		if scene == null:
			_record_error("no se pudo cargar el prop avanzado %s" % node_name)
			continue
		var instance := scene.instantiate() as Node3D
		if instance == null:
			_record_error("no se pudo instanciar el prop avanzado %s" % node_name)
			continue
		instance.name = node_name
		instance.position = entry["position"] as Vector3
		instance.rotation_degrees.y = float(entry["rotation_y"])
		add_child(instance)
		_models[node_name] = instance
		_add_mesh_collider(instance, "Col_%s" % node_name)

func _combined_world_aabb(model: Node3D) -> AABB:
	var result := AABB()
	var initialized := false
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.mesh != null:
				var box := mesh_instance.global_transform * mesh_instance.get_aabb()
				if not initialized:
					result = box
					initialized = true
				else:
					result = result.merge(box)
		for child in node.get_children():
			stack.append(child)
	return result

func _collect_mesh_instances(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			result.append(node as MeshInstance3D)
		for child in node.get_children():
			stack.append(child)
	return result

func _cross_2d(origin: Vector2, a: Vector2, b: Vector2) -> float:
	return (a.x - origin.x) * (b.y - origin.y) - (a.y - origin.y) * (b.x - origin.x)

func _convex_hull_2d(points: PackedVector2Array) -> PackedVector2Array:
	var unique: Array[Vector2] = []
	for point in points:
		unique.append(point)
	unique.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		if is_equal_approx(a.x, b.x):
			return a.y < b.y
		return a.x < b.x
	)
	var deduped: Array[Vector2] = []
	for point in unique:
		if deduped.is_empty() or deduped[deduped.size() - 1].distance_to(point) > 0.0005:
			deduped.append(point)
	if deduped.size() < 3:
		return PackedVector2Array()
	var lower: Array[Vector2] = []
	for point in deduped:
		while lower.size() >= 2 and _cross_2d(lower[lower.size() - 2], lower[lower.size() - 1], point) <= 0.0:
			lower.pop_back()
		lower.append(point)
	var upper: Array[Vector2] = []
	for index in range(deduped.size() - 1, -1, -1):
		var point := deduped[index]
		while upper.size() >= 2 and _cross_2d(upper[upper.size() - 2], upper[upper.size() - 1], point) <= 0.0:
			upper.pop_back()
		upper.append(point)
	lower.pop_back()
	upper.pop_back()
	var hull: Array[Vector2] = []
	hull.append_array(lower)
	hull.append_array(upper)
	return PackedVector2Array(hull)

func _register_nav_polygon(collider_name: String, world_points: PackedVector3Array) -> void:
	var projected := PackedVector2Array()
	for point in world_points:
		projected.append(Vector2(point.x, point.z))
	var hull := _convex_hull_2d(projected)
	if hull.size() < 3:
		return
	_colliders.append({
		"name": collider_name + "_footprint",
		"kind": "polygon",
		"points": hull,
	})

func _add_mesh_collider(model: Node3D, collider_name: String, use_trimesh: bool = false) -> void:
	var body := StaticBody3D.new()
	body.name = collider_name
	body.collision_layer = 1
	body.collision_mask = 0
	model.add_child(body)
	var inverse_model := model.global_transform.affine_inverse()
	var shape_index := 0
	for mesh_instance in _collect_mesh_instances(model):
		if mesh_instance.mesh == null:
			continue
		var collision_shape: Shape3D = null
		var local_points := PackedVector3Array()
		if use_trimesh:
			collision_shape = mesh_instance.mesh.create_trimesh_shape()
			local_points = mesh_instance.mesh.get_faces()
		else:
			var convex := mesh_instance.mesh.create_convex_shape(true, false)
			collision_shape = convex
			if convex != null:
				local_points = convex.points
		if collision_shape == null or local_points.is_empty():
			continue
		var shape_node := CollisionShape3D.new()
		shape_node.name = "MeshShape_%d" % shape_index
		shape_node.shape = collision_shape
		shape_node.transform = inverse_model * mesh_instance.global_transform
		body.add_child(shape_node)
		var world_points := PackedVector3Array()
		for point in local_points:
			world_points.append(mesh_instance.global_transform * point)
		_register_nav_polygon("%s_%d" % [collider_name, shape_index], world_points)
		shape_index += 1
	if shape_index == 0:
		_record_error("sin geometría para colisión de %s" % collider_name)
		body.queue_free()
		return
	_collision_bodies[collider_name] = body

func _add_character_collider(character: Node3D, collider_name: String, radius: float = 0.36, height: float = 1.75) -> void:
	var body := StaticBody3D.new()
	body.name = collider_name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	shape_node.name = "CollisionShape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	shape_node.shape = capsule
	shape_node.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(shape_node)
	character.add_child(body)
	_collision_bodies[collider_name] = body
	_colliders.append({
		"name": collider_name,
		"kind": "capsule",
		"center": Vector3(character.position.x, height * 0.5, character.position.z),
		"radius": radius,
	})

func _instantiate_pawn(scene: PackedScene, node_name: String, position: Vector3, label_text: String, animated: bool = false) -> Node3D:
	if scene == null:
		_record_error("no se pudo instanciar el personaje %s" % node_name)
		return null
	var visual := scene.instantiate() as Node3D
	if visual == null:
		_record_error("no se pudo instanciar el personaje %s" % node_name)
		return null
	var body := CharacterBody3D.new()
	body.name = node_name
	body.position = position
	body.collision_layer = 2
	body.collision_mask = 1
	add_child(body)
	body.add_child(visual)
	visual.position = Vector3.ZERO
	var shape_node := CollisionShape3D.new()
	shape_node.name = "PlayerCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.7
	shape_node.shape = capsule
	shape_node.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(shape_node)
	_add_name_label(body, label_text, 2.4)
	if animated:
		var player := AnimationPlayer.new()
		player.name = "AnimationPlayer"
		visual.add_child(player)
		player.root_node = NodePath("..")
		var library := load(MARCELINO_ANIMATION_PATH) as AnimationLibrary
		if library == null:
			_record_error("no se pudo cargar la librería de animación del protagonista")
		else:
			player.add_animation_library("shared", library)
			player.play("shared/idle")
			_player_animation = player
	return body

func _add_name_label(parent: Node3D, label_text: String, height: float) -> void:
	var label := Label3D.new()
	label.name = "NameLabel"
	label.text = label_text
	label.position = Vector3(0.0, height, 0.0)
	label.font_size = 34
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color.WHITE
	parent.add_child(label)

func _instantiate_character(scene: PackedScene, node_name: String, position: Vector3, label_text: String, label_height: float) -> Node3D:
	var instance := scene.instantiate() as Node3D
	if instance == null:
		_record_error("no se pudo instanciar el personaje %s" % label_text)
		return null
	instance.name = node_name
	instance.position = position
	add_child(instance)
	_add_character_collider(instance, "Col_%s" % node_name)
	_add_name_label(instance, label_text, label_height)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	instance.add_child(player)
	player.root_node = NodePath("..")
	var library := load(MARCELINO_ANIMATION_PATH) as AnimationLibrary
	if library == null:
		_record_error("no se pudo cargar la librería de animación de %s" % label_text)
	else:
		player.add_animation_library("shared", library)
		player.play("shared/idle")
	return instance

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Phase2UI"
	add_child(layer)
	var root_control := Control.new()
	root_control.name = "RootControl"
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root_control)

	var top_background := ColorRect.new()
	top_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_background.color = Color(0.05, 0.07, 0.10, 0.78)
	root_control.add_child(top_background)
	top_background.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_background.offset_bottom = 150.0

	var top_margin := MarginContainer.new()
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.add_theme_constant_override("margin_bottom", 8)
	root_control.add_child(top_margin)
	top_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_margin.offset_bottom = 150.0
	var top_column := VBoxContainer.new()
	top_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_column.add_theme_constant_override("separation", 4)
	top_margin.add_child(top_column)

	var title := Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = "Fase 2 · Un NPC, una puerta, un dato"
	title.add_theme_font_size_override("font_size", 26)
	top_column.add_child(title)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 18)
	top_column.add_child(_status_label)

	_metrics_label = Label.new()
	_metrics_label.name = "MetricsLabel"
	_metrics_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_label.add_theme_font_size_override("font_size", 14)
	top_column.add_child(_metrics_label)

	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(96.0, 96.0)
	icon_rect.texture = _textures.get("icon") as Texture2D
	root_control.add_child(icon_rect)
	icon_rect.position = Vector2(1140.0, 170.0)
	icon_rect.size = Vector2(96.0, 96.0)

	var portrait_rect := TextureRect.new()
	portrait_rect.name = "Portrait"
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.custom_minimum_size = Vector2(128.0, 128.0)
	portrait_rect.texture = _textures.get("portrait") as Texture2D
	root_control.add_child(portrait_rect)
	portrait_rect.position = Vector2(1136.0, 280.0)
	portrait_rect.size = Vector2(128.0, 128.0)

	_talk_button = Button.new()
	_talk_button.name = "TalkButton"
	_talk_button.text = "Acércate a Marcelino"
	_talk_button.position = Vector2(24.0, 628.0)
	_talk_button.size = Vector2(320.0, 56.0)
	root_control.add_child(_talk_button)
	_style_button(_talk_button, true)
	_talk_button.pressed.connect(_on_talk_pressed)

	_lore_button = Button.new()
	_lore_button.name = "LoreButton"
	_lore_button.text = "NPCs del lore (%d)" % _lore_profiles.size()
	_lore_button.position = Vector2(360.0, 628.0)
	_lore_button.size = Vector2(260.0, 56.0)
	root_control.add_child(_lore_button)
	_style_button(_lore_button, false)
	_lore_button.pressed.connect(_on_lore_pressed)

	_interaction_panel = PanelContainer.new()
	_interaction_panel.name = "InteractionPanel"
	_interaction_panel.position = Vector2(752.0, 176.0)
	_interaction_panel.size = Vector2(368.0, 412.0)
	_interaction_panel.visible = false
	root_control.add_child(_interaction_panel)
	var panel_margin := MarginContainer.new()
	panel_margin.add_theme_constant_override("margin_left", 16)
	panel_margin.add_theme_constant_override("margin_top", 14)
	panel_margin.add_theme_constant_override("margin_right", 16)
	panel_margin.add_theme_constant_override("margin_bottom", 14)
	_interaction_panel.add_child(panel_margin)
	var panel_column := VBoxContainer.new()
	panel_column.add_theme_constant_override("separation", 10)
	panel_margin.add_child(panel_column)

	var panel_title := Label.new()
	panel_title.text = "Menú de interacción · Marcelino"
	panel_title.add_theme_font_size_override("font_size", 20)
	panel_column.add_child(panel_title)

	var panel_description := Label.new()
	panel_description.text = "Conserje del ayuntamiento: «Pídeme el favor con educación; si acepto, te abro la puerta y te doy el dato». La regla se ejecuta en C++23."
	panel_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_description.custom_minimum_size = Vector2(328.0, 0.0)
	panel_column.add_child(panel_description)

	_ask_button = Button.new()
	_ask_button.name = "AskButton"
	_ask_button.text = "Pedir un favor (regla C++)"
	panel_column.add_child(_ask_button)
	_style_button(_ask_button, true)
	_ask_button.pressed.connect(_on_ask_pressed)

	_dialogue_button = Button.new()
	_dialogue_button.name = "DialogueButton"
	_dialogue_button.text = "Diálogo de la trama (3 NPCs)"
	panel_column.add_child(_dialogue_button)
	_style_button(_dialogue_button, false)
	_dialogue_button.pressed.connect(_on_dialogue_pressed)

	_save_button = Button.new()
	_save_button.name = "SaveButton"
	_save_button.text = "Guardar partida (JSON)"
	panel_column.add_child(_save_button)
	_style_button(_save_button, false)
	_save_button.pressed.connect(_on_save_pressed)

	_load_button = Button.new()
	_load_button.name = "LoadButton"
	_load_button.text = "Cargar partida (JSON)"
	panel_column.add_child(_load_button)
	_style_button(_load_button, false)
	_load_button.pressed.connect(_on_load_pressed)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "Cerrar"
	panel_column.add_child(_close_button)
	_style_button(_close_button, false)
	_close_button.pressed.connect(_on_close_pressed)
	_build_dialogue_panel(root_control)
	_build_lore_panel(root_control)

func _build_lore_panel(root_control: Control) -> void:
	_lore_panel = PanelContainer.new()
	_lore_panel.name = "LorePanel"
	_lore_panel.position = Vector2(430.0, 170.0)
	_lore_panel.size = Vector2(430.0, 460.0)
	_lore_panel.visible = false
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.09, 0.13, 0.95)
	panel_style.border_color = Color(0.42, 0.50, 0.60, 0.95)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(4)
	_lore_panel.add_theme_stylebox_override("panel", panel_style)
	root_control.add_child(_lore_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_lore_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var title := Label.new()
	title.name = "LoreTitle"
	title.text = "NPCs del lore (%d)" % _lore_profiles.size()
	title.add_theme_font_size_override("font_size", 20)
	column.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400.0, 350.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_lore_list = VBoxContainer.new()
	_lore_list.name = "LoreList"
	_lore_list.add_theme_constant_override("separation", 6)
	_lore_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lore_list)
	var index := 0
	for profile in _lore_profiles:
		var row := Label.new()
		row.name = "LoreRow_%d" % index
		row.text = "%s — %s (%s)" % [profile.display_name, profile.public_role, profile.faction]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 14)
		_lore_list.add_child(row)
		index += 1

	_lore_close_button = Button.new()
	_lore_close_button.name = "LoreCloseButton"
	_lore_close_button.text = "Cerrar directorio"
	column.add_child(_lore_close_button)
	_style_button(_lore_close_button, false)
	_lore_close_button.pressed.connect(_on_lore_close_pressed)

func _build_dialogue_panel(root_control: Control) -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.position = Vector2(700.0, 164.0)
	_dialogue_panel.size = Vector2(548.0, 548.0)
	_dialogue_panel.visible = false
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.09, 0.13, 0.95)
	panel_style.border_color = Color(0.42, 0.50, 0.60, 0.95)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(4)
	_dialogue_panel.add_theme_stylebox_override("panel", panel_style)
	root_control.add_child(_dialogue_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_dialogue_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	_dialogue_title_label = Label.new()
	_dialogue_title_label.name = "DialogueTitle"
	_dialogue_title_label.add_theme_font_size_override("font_size", 20)
	column.add_child(_dialogue_title_label)

	_dialogue_scene_label = Label.new()
	_dialogue_scene_label.name = "DialogueSceneInfo"
	_dialogue_scene_label.add_theme_font_size_override("font_size", 14)
	_dialogue_scene_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_dialogue_scene_label)

	_dialogue_transcript = RichTextLabel.new()
	_dialogue_transcript.name = "DialogueTranscript"
	_dialogue_transcript.bbcode_enabled = true
	_dialogue_transcript.scroll_active = true
	_dialogue_transcript.custom_minimum_size = Vector2(500.0, 180.0)
	_dialogue_transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_dialogue_transcript)

	var options_scroll := ScrollContainer.new()
	options_scroll.name = "DialogueOptionsScroll"
	options_scroll.custom_minimum_size = Vector2(500.0, 130.0)
	options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(options_scroll)
	_dialogue_options_box = VBoxContainer.new()
	_dialogue_options_box.name = "DialogueOptions"
	_dialogue_options_box.add_theme_constant_override("separation", 6)
	_dialogue_options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_scroll.add_child(_dialogue_options_box)

	_dialogue_close_button = Button.new()
	_dialogue_close_button.name = "DialogueCloseButton"
	_dialogue_close_button.text = "Cerrar diálogo"
	column.add_child(_dialogue_close_button)
	_style_button(_dialogue_close_button, false)
	_dialogue_close_button.pressed.connect(_on_dialogue_close_pressed)

func _make_button_style(fill_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

func _style_button(button: Button, accent: bool) -> void:
	if button == null:
		return
	var fill := Color(0.16, 0.20, 0.26, 0.96) if accent else Color(0.12, 0.15, 0.20, 0.94)
	var border := Color(0.91, 0.76, 0.42, 0.95) if accent else Color(0.42, 0.50, 0.60, 0.90)
	button.add_theme_stylebox_override("normal", _make_button_style(fill, border))
	button.add_theme_stylebox_override("hover", _make_button_style(fill.lightened(0.12), border.lightened(0.10)))
	button.add_theme_stylebox_override("pressed", _make_button_style(fill.darkened(0.12), border))
	button.add_theme_stylebox_override("focus", _make_button_style(fill, Color(1.0, 0.95, 0.72, 1.0)))
	button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.12, 0.14, 0.17, 0.72), Color(0.30, 0.34, 0.40, 0.70)))
	button.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.65, 0.68, 0.72))
	button.add_theme_font_size_override("font_size", 18 if accent else 16)

func _update_status_ui() -> void:
	if _status_label == null:
		return
	if _rule == null:
		_status_label.text = "Regla nativa C++ no disponible."
		return
	var favor := int(_rule.call("get_favor"))
	var interactions := int(_rule.call("get_interactions"))
	var data_unlocked := bool(_rule.call("is_data_unlocked"))
	var door_unlocked := bool(_rule.call("is_door_unlocked"))
	var data_state := "revelado" if data_unlocked else "oculto"
	var door_state := "abierta" if door_unlocked else "cerrada"
	var hint := "Acércate a Marcelino (junto a la puerta) y pulsa Hablar."
	if data_unlocked:
		hint = "Dato compartido: %s" % DATA_TEXT
	elif _is_near_npc():
		hint = "Ya puedes hablar con Marcelino."
	_status_label.text = "Favor: %d · Interacciones: %d · Dato: %s · Puerta: %s\n%s" % [favor, interactions, data_state, door_state, hint]

func _update_metrics_label() -> void:
	if _metrics_label == null:
		return
	_metrics_label.text = "FPS medio: %.1f · RAM y eventos en JSONL (Fase 2)" % _average_fps()

func _update_proximity_ui() -> void:
	if _talk_button == null:
		return
	var near := _is_near_npc()
	_talk_button.disabled = not near
	_talk_button.text = "Hablar con Marcelino" if near else "Acércate a Marcelino"

func _apply_rule_visuals() -> void:
	if _rule == null:
		return
	var data_unlocked := bool(_rule.call("is_data_unlocked"))
	var door_unlocked := bool(_rule.call("is_door_unlocked"))
	if _door_material != null:
		_door_material.albedo_color = DOOR_UNLOCKED_COLOR if door_unlocked else DOOR_LOCKED_COLOR
	if _door_mesh != null:
		_door_mesh.rotation_degrees.y = -72.0 if door_unlocked else 0.0
	if _data_token != null:
		_data_token.visible = data_unlocked

func _on_talk_pressed() -> void:
	if _is_near_npc():
		open_interaction_menu()
	else:
		_status_label.text = "Acércate a Marcelino para abrir el menú."

func open_interaction_menu() -> void:
	if _interaction_panel != null:
		_interaction_panel.visible = true

func _on_ask_pressed() -> void:
	ask_favor()

func _on_save_pressed() -> void:
	save_game()

func _on_load_pressed() -> void:
	load_game()

func _on_close_pressed() -> void:
	if _interaction_panel != null:
		_interaction_panel.visible = false

func _on_dialogue_pressed() -> void:
	_open_dialogue_panel()

func _on_lore_pressed() -> void:
	_open_lore_panel()

func _open_lore_panel() -> void:
	if _lore_panel == null:
		return
	if _interaction_panel != null:
		_interaction_panel.visible = false
	if _dialogue_panel != null:
		_dialogue_panel.visible = false
	_lore_panel.visible = true

func _close_lore_panel() -> void:
	if _lore_panel != null:
		_lore_panel.visible = false

func _on_lore_close_pressed() -> void:
	_close_lore_panel()

func _open_dialogue_panel() -> void:
	if _dialogue_engine == null or _dialogue_panel == null:
		return
	if _interaction_panel != null:
		_interaction_panel.visible = false
	_dialogue_panel.visible = true
	_refresh_dialogue_panel()

func _close_dialogue_panel() -> void:
	if _dialogue_panel != null:
		_dialogue_panel.visible = false

func _on_dialogue_close_pressed() -> void:
	_close_dialogue_panel()

func _on_dialogue_option_pressed(option_key: String) -> void:
	if _dialogue_engine == null:
		return
	var result := _dialogue_engine.choose_option(option_key)
	if result.is_empty():
		return
	_log_event("dialogue_choice", "option=%s location=%s ended=%s turn=%d" % [option_key, _dialogue_engine.current_location, str(_dialogue_engine.ended), _dialogue_engine.turn_count])
	_refresh_dialogue_panel()

func _refresh_dialogue_panel() -> void:
	if _dialogue_engine == null or _dialogue_panel == null:
		return
	if _dialogue_title_label != null:
		_dialogue_title_label.text = "Diálogo clásico · %s" % _dialogue_engine.scene_title()
	if _dialogue_scene_label != null:
		var names: Array[String] = []
		for npc_id in _dialogue_engine.npcs_here():
			names.append(str(_dialogue_engine.NPC_NAMES.get(npc_id, npc_id)))
		_dialogue_scene_label.text = "Lugar: %s · Presentes: %s · Turnos: %d" % [_dialogue_engine.location_name(), ", ".join(names), _dialogue_engine.turn_count]
	if _dialogue_transcript != null:
		var lines: Array[String] = []
		var first := maxi(0, _dialogue_engine.ledger.size() - 6)
		for index in range(first, _dialogue_engine.ledger.size()):
			var entry: Dictionary = _dialogue_engine.ledger[index]
			var player_text := str(entry.get("player_text", entry.get("option_text", "")))
			if player_text != "":
				lines.append("[color=#9fb6cf]Tú:[/color] %s" % player_text)
			var npc_text := str(entry.get("npc_text", entry.get("reply_text", "")))
			if npc_text != "":
				lines.append(npc_text)
		if lines.is_empty():
			lines.append("[color=#9fb6cf]Elige una opción para empezar.[/color]")
		_dialogue_transcript.text = "
".join(lines)
	if _dialogue_options_box != null:
		for child in _dialogue_options_box.get_children():
			child.queue_free()
		var options: Array[Dictionary] = _dialogue_engine.available_options()
		if options.is_empty():
			var end_label := Label.new()
			end_label.name = "DialogueEndLabel"
			end_label.text = "Fin del diálogo." if _dialogue_engine.ended else "No hay opciones disponibles."
			_dialogue_options_box.add_child(end_label)
		else:
			var option_index := 0
			for item in options:
				var button := Button.new()
				button.name = "DialogueOption_%d" % option_index
				button.text = str(item.get("label", ""))
				button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				button.custom_minimum_size = Vector2(470.0, 46.0)
				button.pressed.connect(_on_dialogue_option_pressed.bind(str(item.get("id", ""))))
				_style_button(button, false)
				_dialogue_options_box.add_child(button)
				option_index += 1

func ask_favor() -> Dictionary:
	if _rule == null:
		_record_error("no se puede pedir favor sin NativeSocialRule")
		return {"accepted": false, "message": "regla_ausente"}
	if not _is_near_npc():
		_record_error("interacción fuera de rango del NPC")
		return {"accepted": false, "message": "fuera_de_rango"}
	var result: Dictionary = _rule.call("apply_action", "pedir_favor")
	_last_interaction_message = str(result.get("message", ""))
	_apply_rule_visuals()
	_update_status_ui()
	_log_event(
		"interaction",
		"action=pedir_favor accepted=%s favor=%d interactions=%d data=%s door=%s message=%s" % [
			str(result.get("accepted", false)),
			int(result.get("favor", 0)),
			int(result.get("interactions", 0)),
			str(result.get("data_unlocked", false)),
			str(result.get("door_unlocked", false)),
			_last_interaction_message,
		],
		_local_frame_ms()
	)
	if not bool(result.get("accepted", false)):
		_record_error("la regla rechazó pedir_favor: %s" % _last_interaction_message)
	return result

func save_game() -> bool:
	if _rule == null or _player == null:
		_record_error("no se puede guardar: estado incompleto")
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var payload := {
		"version": 1,
		"favor": int(_rule.call("get_favor")),
		"interactions": int(_rule.call("get_interactions")),
		"data_unlocked": bool(_rule.call("is_data_unlocked")),
		"door_unlocked": bool(_rule.call("is_door_unlocked")),
		"player_position": {
			"x": _player.position.x,
			"y": _player.position.y,
			"z": _player.position.z,
		},
		"sim": {"day": _sim_day, "minute_float": _sim_minute_f},
		"marcelino": _serialize_pc_profile(),
		"dialogue": _dialogue_engine.to_dict() if _dialogue_engine != null else {},
		"saved_at_unix": Time.get_unix_time_from_system(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_record_error("no se pudo abrir el guardado: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	_log_event("save", "path=%s favor=%d interactions=%d" % [SAVE_PATH, payload["favor"], payload["interactions"]], _local_frame_ms())
	return true

func load_game() -> bool:
	if _rule == null or _player == null:
		_record_error("no se puede cargar: estado incompleto")
		return false
	if not FileAccess.file_exists(SAVE_PATH):
		_record_error("no existe el guardado: %s" % SAVE_PATH)
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		_record_error("guardado JSON inválido")
		return false
	var payload: Dictionary = parsed
	if int(payload.get("version", 0)) != 1:
		_record_error("versión de guardado no soportada: %s" % str(payload.get("version", "")))
		return false
	var favor := int(payload.get("favor", 0))
	var interactions := int(payload.get("interactions", 0))
	var data_unlocked := bool(payload.get("data_unlocked", false))
	if not payload.has("favor") or not payload.has("interactions") or not payload.has("data_unlocked"):
		_record_error("guardado sin campos de regla requeridos")
		return false
	_rule.call("restore_state", favor, interactions, data_unlocked)
	var position_value = payload.get("player_position", {})
	if position_value is Dictionary:
		_player.position = Vector3(
			float(position_value.get("x", PLAYER_START.x)),
			0.0,
			float(position_value.get("z", PLAYER_START.z))
		)
		_target = _player.position
	var sim_value: Variant = payload.get("sim", {})
	if sim_value is Dictionary:
		_sim_day = maxi(1, int((sim_value as Dictionary).get("day", _sim_day)))
		_sim_minute_f = fposmod(float((sim_value as Dictionary).get("minute_float", _sim_minute_f)), 1440.0)
		_sim_minute = int(floor(_sim_minute_f))
	var marcelino_value: Variant = payload.get("marcelino", {})
	if marcelino_value is Dictionary:
		_restore_pc_profile(marcelino_value)
	var dialogue_value: Variant = payload.get("dialogue", {})
	if _dialogue_engine != null and dialogue_value is Dictionary and not (dialogue_value as Dictionary).is_empty():
		_dialogue_engine.from_dict(dialogue_value)
	if _dialogue_panel != null and _dialogue_panel.visible:
		_refresh_dialogue_panel()
	_apply_rule_visuals()
	_update_status_ui()
	_update_proximity_ui()
	if _pc_mode:
		_update_pc_ui()
	_log_event(
		"load",
		"path=%s favor=%d interactions=%d data=%s door=%s" % [
			SAVE_PATH,
			int(_rule.call("get_favor")),
			int(_rule.call("get_interactions")),
			str(_rule.call("is_data_unlocked")),
			str(_rule.call("is_door_unlocked")),
		],
		_local_frame_ms()
	)
	return true

func _is_near_npc() -> bool:
	if _player == null or _npc == null:
		return false
	var offset := _player.position - _npc.position
	offset.y = 0.0
	return offset.length() <= INTERACTION_RANGE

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
	return true

func _nav_cell_center(cell: Vector2i) -> Vector3:
	return Vector3(
		-NAV_WORLD_HALF + (float(cell.x) + 0.5) * NAV_CELL_SIZE,
		0.0,
		-NAV_WORLD_HALF + (float(cell.y) + 0.5) * NAV_CELL_SIZE
	)

func _nav_world_to_cell(position: Vector3) -> Vector2i:
	var cell_x := clampi(int(floor((position.x + NAV_WORLD_HALF) / NAV_CELL_SIZE)), 0, NAV_GRID_SIZE - 1)
	var cell_z := clampi(int(floor((position.z + NAV_WORLD_HALF) / NAV_CELL_SIZE)), 0, NAV_GRID_SIZE - 1)
	return Vector2i(cell_x, cell_z)

func _nav_cell_valid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < NAV_GRID_SIZE and cell.y < NAV_GRID_SIZE

func _nav_point_blocked(point: Vector3, collider: Dictionary) -> bool:
	var kind := str(collider["kind"])
	if kind == "capsule":
		var center: Vector3 = collider["center"]
		var dx := point.x - center.x
		var dz := point.z - center.z
		var radius := float(collider["radius"]) + NAV_AGENT_RADIUS
		return dx * dx + dz * dz <= radius * radius
	if kind == "polygon":
		var points: PackedVector2Array = collider["points"]
		var count := points.size()
		for index in range(count):
			var a := points[index]
			var b := points[(index + 1) % count]
			var edge := b - a
			var edge_length := edge.length()
			if edge_length <= 0.0001:
				continue
			var signed_distance := (edge.x * (point.z - a.y) - edge.y * (point.x - a.x)) / edge_length
			if signed_distance < -NAV_AGENT_RADIUS:
				return false
		return true
	if kind == "box":
		var box_center: Vector3 = collider["center"]
		var size: Vector3 = collider["size"]
		return absf(point.x - box_center.x) <= size.x * 0.5 + NAV_AGENT_RADIUS and absf(point.z - box_center.z) <= size.z * 0.5 + NAV_AGENT_RADIUS
	return false

func _build_navigation() -> void:
	_nav_astar = AStarGrid2D.new()
	_nav_astar.region = Rect2i(0, 0, NAV_GRID_SIZE, NAV_GRID_SIZE)
	_nav_astar.cell_size = Vector2(NAV_CELL_SIZE, NAV_CELL_SIZE)
	_nav_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav_astar.update()
	var blocked := 0
	for iz in range(NAV_GRID_SIZE):
		for ix in range(NAV_GRID_SIZE):
			var cell := Vector2i(ix, iz)
			var center := _nav_cell_center(cell)
			for collider in _colliders:
				if _nav_point_blocked(center, collider):
					_nav_astar.set_point_solid(cell, true)
					blocked += 1
					break
	_nav_path = PackedVector3Array()
	_nav_goal = NAV_NO_GOAL
	_build_nav_debug_overlay()
	_log_event("navigation_ready", "cells=%d blocked=%d colliders=%d" % [NAV_GRID_SIZE * NAV_GRID_SIZE, blocked, _colliders.size()])

func _build_nav_debug_overlay() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := NAV_CELL_SIZE * 0.47
	for iz in range(NAV_GRID_SIZE):
		for ix in range(NAV_GRID_SIZE):
			var cell := Vector2i(ix, iz)
			if not _nav_astar.is_point_solid(cell):
				continue
			var center := _nav_cell_center(cell)
			var corners := [
				Vector3(center.x - half, 0.04, center.z - half),
				Vector3(center.x + half, 0.04, center.z - half),
				Vector3(center.x + half, 0.04, center.z + half),
				Vector3(center.x - half, 0.04, center.z + half),
			]
			for vertex_index in [0, 1, 2, 0, 2, 3]:
				surface.set_normal(Vector3.UP)
				surface.add_vertex(corners[vertex_index])
	var overlay_material := StandardMaterial3D.new()
	overlay_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay_material.albedo_color = Color(0.95, 0.16, 0.10, 0.42)
	overlay_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_nav_debug_overlay = MeshInstance3D.new()
	_nav_debug_overlay.name = "NavDebugOverlay"
	_nav_debug_overlay.mesh = surface.commit()
	_nav_debug_overlay.material_override = overlay_material
	_nav_debug_overlay.visible = OS.get_environment("RP_NAV_DEBUG") == "1" or OS.get_cmdline_user_args().has("--nav-debug")
	add_child(_nav_debug_overlay)

func _nav_nearest_walkable(cell: Vector2i) -> Vector2i:
	if not _nav_cell_valid(cell):
		return Vector2i(-1, -1)
	if not _nav_astar.is_point_solid(cell):
		return cell
	for radius in range(1, 9):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dz) != radius:
					continue
				var candidate := Vector2i(cell.x + dx, cell.y + dz)
				if _nav_cell_valid(candidate) and not _nav_astar.is_point_solid(candidate):
					return candidate
	return Vector2i(-1, -1)

func _compute_nav_path(from_position: Vector3, to_position: Vector3) -> PackedVector3Array:
	var path := PackedVector3Array()
	if _nav_astar == null:
		return path
	var raw_from := _nav_world_to_cell(from_position)
	var raw_to := _nav_world_to_cell(to_position)
	var from_cell := _nav_nearest_walkable(raw_from)
	var to_cell := _nav_nearest_walkable(raw_to)
	if from_cell.x < 0 or to_cell.x < 0:
		return path
	var ids := _nav_astar.get_id_path(from_cell, to_cell)
	for cell in ids:
		path.append(_nav_cell_center(cell))
	if not path.is_empty() and raw_to == to_cell:
		path[path.size() - 1] = Vector3(to_position.x, 0.0, to_position.z)
	return path

func _set_player_animation(animation_name: String) -> void:
	if _player_animation == null:
		return
	if _player_animation.current_animation == animation_name:
		return
	if _player_animation.has_animation(animation_name):
		_player_animation.play(animation_name)

func _advance_player(delta: float) -> void:
	if _player == null:
		return
	var current := _player.position
	var target := Vector3(_target.x, 0.0, _target.z)
	if _nav_astar == null:
		if current.distance_to(target) < 0.001:
			_set_player_animation("shared/idle")
			return
		_set_player_animation("shared/walk")
		_player.position = current.move_toward(target, MOVE_SPEED * delta)
		return
	if current.distance_to(target) < 0.001:
		_nav_path.clear()
		_set_player_animation("shared/idle")
		return
	if _nav_goal.distance_to(target) > 0.01:
		_nav_goal = target
		_nav_path = _compute_nav_path(current, target)
	if _nav_path.is_empty():
		_set_player_animation("shared/idle")
		return
	var waypoint := _nav_path[0]
	waypoint.y = 0.0
	var to_point := waypoint - Vector3(current.x, 0.0, current.z)
	var distance := to_point.length()
	if distance < 0.06:
		_nav_path.remove_at(0)
		return
	var step := to_point.normalized() * minf(MOVE_SPEED * delta, distance)
	_set_player_animation("shared/walk")
	if _player is CharacterBody3D:
		var collision := (_player as CharacterBody3D).move_and_collide(step)
		if collision != null:
			_nav_goal = NAV_NO_GOAL
			_nav_path.clear()
			_set_player_animation("shared/idle")
	else:
		_player.position = current + step

func _local_frame_ms() -> int:
	if _frames_sampled <= 0 or _frame_seconds_total <= 0.0:
		return 0
	return int(round((_frame_seconds_total / float(_frames_sampled)) * 1000.0))

func _average_fps() -> float:
	if _frames_sampled <= 0 or _frame_seconds_total <= 0.0:
		return 0.0
	return float(_frames_sampled) / _frame_seconds_total

func _log_event(event_id: String, message: String = "", frame_ms: int = 0, level: String = "INFO") -> void:
	if _logger == null:
		return
	var written := bool(_logger.call("log_event", level, "phase2", event_id, message, frame_ms))
	if not written:
		_errors.append("falló escritura JSONL (%s): %s" % [event_id, str(_logger.call("get_last_error"))])

func _log_metrics(event_id: String) -> void:
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var render_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_log_event(event_id, "fps_avg=%.2f frames=%d load_ms=%d draw_calls=%d render_objects=%d" % [_average_fps(), _frames_sampled, Time.get_ticks_msec() - _load_started_ms, draw_calls, render_objects], _local_frame_ms())

func _record_error(message: String) -> void:
	_errors.append(message)
	_log_event("error", message, _local_frame_ms(), "ERROR")

func _shutdown_logger() -> void:
	if _logger != null:
		_logger.call("shutdown")

func _run_autotest() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _rule == null:
		_record_error("falta la regla nativa para el autotest")
	if _player == null or _npc == null:
		_record_error("faltan jugador o NPC en la escena")
	if _interaction_panel == null or _interaction_panel.visible:
		_record_error("el menú de interacción debe empezar cerrado")
	if _rule != null and int(_rule.call("get_favor")) != 0:
		_record_error("el favor inicial debe ser 0")
	if _nav_astar == null or _colliders.size() < 24 or _collision_bodies.size() < 24:
		_record_error("colisiones/navegación incompletas: colliders=%d cuerpos=%d" % [_colliders.size(), _collision_bodies.size()])
	if _lore_profiles.size() != 12 or _lore_list == null or _lore_list.get_child_count() != 12:
		_record_error("directorio de lore incompleto: perfiles=%d filas=%d" % [_lore_profiles.size(), _lore_list.get_child_count() if _lore_list != null else -1])
	_open_lore_panel()
	if _lore_panel == null or not _lore_panel.visible:
		_record_error("el directorio de NPCs no se abrió")
	_close_lore_panel()
	if _nav_astar != null:
		var blocked_path := _compute_nav_path(PLAYER_START, Vector3(BUILDING_POSITION.x, 0.0, -1.3))
		if blocked_path.is_empty():
			_record_error("no hay ruta alternativa hacia el edificio")
		else:
			var blocked_target := blocked_path[blocked_path.size() - 1]
			if blocked_target.x > -7.0 and blocked_target.x < -1.8 and blocked_target.z > -5.3 and blocked_target.z < -1.05:
				_record_error("la rejilla de navegación permite entrar en el edificio: %s" % str(blocked_target))
	if _player is CharacterBody3D and _collision_bodies.has("Col_building"):
		var test_body := _player as CharacterBody3D
		test_body.position = Vector3(BUILDING_POSITION.x, 0.0, 0.1)
		var collision := test_body.move_and_collide(Vector3(0.0, 0.0, -1.5))
		if collision == null or test_body.position.z < -0.95:
			_record_error("el jugador atravesó la colisión del edificio: z=%.2f" % test_body.position.z)
		test_body.position = PLAYER_START
		_target = PLAYER_START
		_nav_goal = NAV_NO_GOAL
		_nav_path.clear()
	if _player != null and _npc != null:
		var start := _player.position
		var viewport_size := get_viewport().get_visible_rect().size
		if not set_target_from_screen(Vector2(viewport_size.x * 0.62, viewport_size.y * 0.68)):
			_record_error("el raycast de movimiento falló")
		_target = _npc.position + Vector3(1.5, 0.0, 0.5)
		for _step in range(80):
			_advance_player(0.1)
		if _player.position.distance_to(start) < 0.5:
			_record_error("el jugador no se movió al simular el desplazamiento")
		if not _is_near_npc():
			_record_error("el jugador no quedó dentro del rango de interacción")
		_update_proximity_ui()
		if _talk_button == null or _talk_button.disabled:
			_record_error("el botón Hablar no se habilitó al acercarse")
		open_interaction_menu()
		if _interaction_panel == null or not _interaction_panel.visible:
			_record_error("el menú no se abrió")
		if _rule != null:
			var result := ask_favor()
			if not bool(result.get("accepted", false)):
				_record_error("pedir_favor no fue aceptada")
			if int(result.get("favor", 0)) != 1:
				_record_error("pedir_favor no dejó favor=1: %s" % str(result))
			if int(result.get("interactions", 0)) != 1:
				_record_error("pedir_favor no dejó interactions=1")
			if not bool(result.get("data_unlocked", false)) or not bool(result.get("door_unlocked", false)):
				_record_error("pedir_favor no desbloqueó dato y puerta")
			if _data_token == null or not _data_token.visible:
				_record_error("el token de dato no se hizo visible")
			if _door_mesh == null or absf(_door_mesh.rotation_degrees.y) < 1.0:
				_record_error("la puerta no cambió de estado visual")
			if _dialogue_engine == null:
				_record_error("falta el motor de diálogo en la escena principal")
			else:
				var dialogue_result := _dialogue_engine.choose_option("marcelino:m_presentarse")
				if dialogue_result.is_empty() or not bool(_dialogue_engine.flags.get("auditor", false)):
					_record_error("el diálogo clásico no avanza en la escena principal")
				_open_dialogue_panel()
				if _dialogue_panel == null or not _dialogue_panel.visible or _dialogue_options_box == null or _dialogue_options_box.get_child_count() == 0:
					_record_error("el panel de diálogo no se abrió con opciones")
				_close_dialogue_panel()
			if not save_game():
				_record_error("save_game falló")
			if not FileAccess.file_exists(SAVE_PATH):
				_record_error("no se creó el archivo de guardado")
			_rule.call("reset")
			_apply_rule_visuals()
			_update_status_ui()
			if int(_rule.call("get_favor")) != 0:
				_record_error("reset no volvió a favor=0")
			if not load_game():
				_record_error("load_game falló")
			if int(_rule.call("get_favor")) != 1 or int(_rule.call("get_interactions")) != 1:
				_record_error("el guardado/cargado no restauró favor e interacciones")
			if not bool(_rule.call("is_data_unlocked")) or not bool(_rule.call("is_door_unlocked")):
				_record_error("el guardado/cargado no restauró dato y puerta")
			if _dialogue_engine == null or not bool(_dialogue_engine.flags.get("auditor", false)):
				_record_error("el guardado/cargado no restauró el diálogo clásico")
	for _frame in range(8):
		await get_tree().process_frame
	_log_metrics("fps")
	var telemetry_draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var telemetry_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_log_event("telemetry", "load_ms=%d fps_avg=%.2f frames=%d draw_calls=%d render_objects=%d" % [Time.get_ticks_msec() - _load_started_ms, _average_fps(), _frames_sampled, telemetry_draw_calls, telemetry_objects], _local_frame_ms())
	await get_tree().process_frame
	var trace_text := ""
	if FileAccess.file_exists(TRACE_PATH):
		trace_text = FileAccess.get_file_as_string(TRACE_PATH)
	else:
		_record_error("no existe la traza JSONL: %s" % TRACE_PATH)
	for required_token in ["\"event_id\":\"scene_loaded\"", "\"event_id\":\"interaction\"", "\"event_id\":\"save\"", "\"event_id\":\"load\"", "\"event_id\":\"fps\"", "\"event_id\":\"telemetry\"", "load_ms=", "\"ram_mb\":", "favor=1"]:
		if trace_text.find(required_token) < 0:
			_record_error("traza JSONL sin token requerido: %s" % required_token)
	if _interaction_panel != null:
		_interaction_panel.visible = false
	if _dialogue_panel != null:
		_dialogue_panel.visible = false
	if _lore_panel != null:
		_lore_panel.visible = false
	if OS.get_environment("RP_CAPTURE_DIALOGUE") == "1":
		_open_dialogue_panel()
	if OS.get_environment("RP_CAPTURE_LORE") == "1":
		_open_lore_panel()
	var screenshot_path := _screenshot_path()
	if screenshot_path != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(screenshot_path.get_base_dir())
		var save_error := image.save_png(screenshot_path)
		if save_error != OK:
			_record_error("captura falló: %s" % error_string(save_error))
	var summary := ""
	var exit_code := 1
	if _errors.is_empty():
		summary = "PHASE2_SMOKE_OK favor=%d interactions=%d data=%s door=%s trace=%s" % [
			int(_rule.call("get_favor")),
			int(_rule.call("get_interactions")),
			str(_rule.call("is_data_unlocked")),
			str(_rule.call("is_door_unlocked")),
			TRACE_PATH,
		]
		print(summary)
		exit_code = 0
	else:
		summary = "PHASE2_SMOKE_FAIL: " + "; ".join(_errors)
		push_error(summary)
	_shutdown_logger()
	_finish_autotest(exit_code, summary)

func _session_control() -> Node:
	return get_node_or_null("/root/SessionControl")

func _is_autotest() -> bool:
	if OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("PHASE2_AUTOTEST") == "1":
		return true
	var control := _session_control()
	return control != null and control.has_method("is_autotest_requested") and bool(control.call("is_autotest_requested"))

func _screenshot_path() -> String:
	var control := _session_control()
	if control != null and control.has_method("is_autotest_requested") and bool(control.call("is_autotest_requested")):
		return str(control.call("get_screenshot_path"))
	return OS.get_environment("PHASE2_SCREENSHOT")

func _finish_autotest(exit_code: int, summary: String) -> void:
	var control := _session_control()
	if control != null and control.has_method("finish_autotest") and bool(control.call("finish_autotest", exit_code, summary)):
		return
	get_tree().quit(exit_code)

const PC_MODEL_FILENAME := "qwen2.5-0.5b-instruct-q4_k_m.gguf"
const PC_SPEEDS := [1.0, 4.0, 12.0]

func _is_pc_mode() -> bool:
	if OS.has_feature("pc_app"):
		return true
	if OS.get_environment("RP_PC_MODE") == "1":
		return true
	return OS.get_cmdline_user_args().has("--pc-autotest")

func _initialize_pc_app() -> void:
	_pc_profile = _build_pc_profile()
	_pc_lore_profiles = _lore_profiles.duplicate()
	if _pc_lore_profiles.is_empty():
		_pc_lore_profiles = NpcLoreLoader.load_directory("res://data/lore_npcs")
	if _pc_lore_profiles.is_empty():
		_record_error("no se cargaron NPCs del lore Markdown")
	_pc_backend = NativeLLMBackend.new()
	var model_path := _resolve_pc_model_path()
	var llm_ready := false
	if model_path != "":
		llm_ready = bool((_pc_backend as NativeLLMBackend).configure(model_path, 2048, 96, 0.0, 4))
	if not llm_ready:
		_pc_backend = LLMBackend.new()
	_pc_cycle = AgentDecisionCycle.new(_pc_backend)
	_pc_director = DirectorAgent.new(_pc_backend)
	_build_pc_panel()
	_update_pc_ui()
	_log_event("pc_app_ready", "llm_ready=%s model=%s speed=x%.0f" % [str(llm_ready), model_path, PC_SPEEDS[_pc_speed_index]])

func _build_pc_profile() -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.id = "npc_marcelino"
	profile.display_name = "Marcelino"
	profile.faction = "Ayuntamiento"
	profile.social_class = "Funcionariado"
	profile.ideology = "Institucionalismo pragmático"
	profile.public_role = "Conserje del ayuntamiento"
	profile.hidden_agenda = "Mantener la puerta cerrada salvo que se pida el favor con educación"
	profile.seed_narrative = "Lleva décadas atendiendo la puerta del ayuntamiento y conoce a todo el que entra y sale."
	profile.current_location_id = "ayuntamiento_puerta"
	profile.current_activity = "atender_puerta"
	profile.personality.openness = 0.3
	profile.personality.conscientiousness = 0.8
	profile.personality.extraversion = 0.45
	profile.personality.agreeableness = 0.6
	profile.personality.neuroticism = 0.35
	profile.personality.ambition = 0.25
	profile.personality.loyalty = 0.75
	profile.personality.clientelism_tendency = 0.4
	profile.personality.impulsivity = 0.2
	profile.personality.statism_axis = 0.4
	profile.needs.hunger = 72.0
	profile.needs.rest = 80.0
	profile.needs.social = 55.0
	profile.needs.achievement = 45.0
	profile.needs.control = 50.0
	profile.needs.security = 70.0
	profile.emotions = {"joy": 0.1, "fear": 0.0, "anger": 0.0, "sadness": 0.1, "trust": 0.15}
	profile.goals_short_term = PackedStringArray(["Atender la puerta del ayuntamiento", "Exigir educación a quien pida un favor"])
	profile.frustrations = PackedStringArray(["La gente que intenta entrar sin pedir las cosas con educación"])
	profile.future_desire = "Jubilarse con la puerta del ayuntamiento bien cerrada y el archivo en orden."
	var memory_one := MemoryItem.new()
	memory_one.id = "mem_marcelino_puerta"
	memory_one.sim_minute = 7 * 60
	memory_one.content = "El archivo municipal guarda la licencia de obra en el cajón 4."
	memory_one.importance = 7
	memory_one.emotional_valence = 0.2
	profile.add_memory(memory_one)
	var memory_two := MemoryItem.new()
	memory_two.id = "mem_marcelino_favor"
	memory_two.sim_minute = 7 * 60 + 30
	memory_two.content = "Quien pide las cosas con educación suele conseguir que se le abra la puerta."
	memory_two.importance = 5
	memory_two.emotional_valence = 0.1
	profile.add_memory(memory_two)
	var relation := profile.get_or_create_relation("player")
	relation.trust = 12.0
	relation.affection = 4.0
	relation.familiarity = 8.0
	relation.last_updated_minute = 7 * 60
	return profile

func _resolve_pc_model_path() -> String:
	for variable_name in ["RP_LLM_MODEL", "PHASE5_MODEL"]:
		var configured := OS.get_environment(variable_name)
		if configured != "" and FileAccess.file_exists(configured):
			return configured
	var project_dir := ProjectSettings.globalize_path("res://")
	var candidates := [
		"user://models/" + PC_MODEL_FILENAME,
		project_dir.path_join("../../../../builds/models/" + PC_MODEL_FILENAME).simplify_path(),
		OS.get_executable_path().get_base_dir().path_join("../models/" + PC_MODEL_FILENAME),
		OS.get_executable_path().get_base_dir().path_join("../../models/" + PC_MODEL_FILENAME),
		OS.get_executable_path().get_base_dir().path_join("../../../../../builds/models/" + PC_MODEL_FILENAME),
		OS.get_executable_path().get_base_dir().path_join("../../../../builds/models/" + PC_MODEL_FILENAME),
	]
	for candidate in candidates:
		if candidate != "" and FileAccess.file_exists(candidate):
			return candidate
	return ""

func _build_pc_panel() -> void:
	var root_control := get_node_or_null("Phase2UI/RootControl") as Control
	if root_control == null:
		_record_error("no se encontró RootControl para el panel PC")
		return
	_pc_panel = PanelContainer.new()
	_pc_panel.name = "PcAppPanel"
	_pc_panel.position = Vector2(24.0, 164.0)
	_pc_panel.size = Vector2(340.0, 452.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.09, 0.13, 0.90)
	panel_style.border_color = Color(0.42, 0.50, 0.60, 0.95)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(4)
	_pc_panel.add_theme_stylebox_override("panel", panel_style)
	root_control.add_child(_pc_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_pc_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)

	var title := Label.new()
	title.text = "Aplicación nativa PC · simulación"
	title.add_theme_font_size_override("font_size", 19)
	column.add_child(title)

	_pc_clock_label = Label.new()
	_pc_clock_label.name = "PcClockLabel"
	_pc_clock_label.add_theme_font_size_override("font_size", 17)
	column.add_child(_pc_clock_label)

	_pc_backend_label = Label.new()
	_pc_backend_label.name = "PcBackendLabel"
	_pc_backend_label.add_theme_font_size_override("font_size", 13)
	_pc_backend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_pc_backend_label)

	_pc_lore_label = Label.new()
	_pc_lore_label.name = "PcLoreLabel"
	_pc_lore_label.add_theme_font_size_override("font_size", 13)
	_pc_lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_pc_lore_label)

	_pc_needs_label = Label.new()
	_pc_needs_label.name = "PcNeedsLabel"
	_pc_needs_label.add_theme_font_size_override("font_size", 13)
	_pc_needs_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_pc_needs_label)

	_pc_turn_button = Button.new()
	_pc_turn_button.name = "PcTurnButton"
	_pc_turn_button.text = "Turno de Marcelino (LLM local / reglas)"
	column.add_child(_pc_turn_button)
	_style_button(_pc_turn_button, true)
	_pc_turn_button.pressed.connect(_on_pc_turn_pressed)

	var control_row := HBoxContainer.new()
	control_row.add_theme_constant_override("separation", 8)
	column.add_child(control_row)
	_pc_pause_button = Button.new()
	_pc_pause_button.name = "PcPauseButton"
	_pc_pause_button.text = "Pausar"
	_pc_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control_row.add_child(_pc_pause_button)
	_style_button(_pc_pause_button, false)
	_pc_pause_button.pressed.connect(_on_pc_pause_pressed)
	_pc_speed_button = Button.new()
	_pc_speed_button.name = "PcSpeedButton"
	_pc_speed_button.text = "Velocidad x1"
	_pc_speed_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control_row.add_child(_pc_speed_button)
	_style_button(_pc_speed_button, false)
	_pc_speed_button.pressed.connect(_on_pc_speed_pressed)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	column.add_child(save_row)
	_pc_save_button = Button.new()
	_pc_save_button.name = "PcSaveButton"
	_pc_save_button.text = "Guardar"
	_pc_save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_pc_save_button)
	_style_button(_pc_save_button, false)
	_pc_save_button.pressed.connect(_on_pc_save_pressed)
	_pc_load_button = Button.new()
	_pc_load_button.name = "PcLoadButton"
	_pc_load_button.text = "Cargar"
	_pc_load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_pc_load_button)
	_style_button(_pc_load_button, false)
	_pc_load_button.pressed.connect(_on_pc_load_pressed)

	_pc_director_button = Button.new()
	_pc_director_button.name = "PcDirectorButton"
	_pc_director_button.text = "Pulso del Amo del Calabozo"
	column.add_child(_pc_director_button)
	_style_button(_pc_director_button, false)
	_pc_director_button.pressed.connect(_on_pc_director_pressed)

	_pc_director_label = Label.new()
	_pc_director_label.name = "PcDirectorLabel"
	_pc_director_label.add_theme_font_size_override("font_size", 12)
	_pc_director_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pc_director_label.text = "Amo del Calabozo: sin pulsos"
	column.add_child(_pc_director_label)

	_pc_dialogue_label = Label.new()
	_pc_dialogue_label.name = "PcDialogueLabel"
	_pc_dialogue_label.add_theme_font_size_override("font_size", 14)
	_pc_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pc_dialogue_label.custom_minimum_size = Vector2(300.0, 54.0)
	_pc_dialogue_label.text = "Pulsa el turno de Marcelino para consultar su decisión."
	column.add_child(_pc_dialogue_label)

func _pc_speed_value() -> float:
	return float(PC_SPEEDS[_pc_speed_index])

func _advance_pc_world(sim_minutes: float) -> void:
	if sim_minutes <= 0.0:
		return
	if _pc_profile != null:
		_pc_profile.needs.advance(sim_minutes)
	_sim_minute_f += sim_minutes
	while _sim_minute_f >= 1440.0:
		_sim_minute_f -= 1440.0
		_sim_day += 1
	_sim_minute = int(floor(_sim_minute_f))

func _format_pc_clock() -> String:
	var hour := int(_sim_minute) / 60
	var minute := int(_sim_minute) % 60
	var speed_text := "pausado" if _pc_paused else "x%.0f" % _pc_speed_value()
	return "Día %d · %02d:%02d · %s" % [_sim_day, hour, minute, speed_text]

func _update_pc_ui() -> void:
	if not _pc_mode or _pc_clock_label == null:
		return
	_pc_clock_label.text = _format_pc_clock()
	var llm_loaded := _pc_backend != null and _pc_backend.is_available()
	if _pc_turn_in_progress:
		_pc_backend_label.text = "LLM local: pensando… (puedes cancelar el turno)"
	elif llm_loaded:
		_pc_backend_label.text = "LLM local: activo (%s)" % _pc_backend.get_model_path().get_file()
	else:
		_pc_backend_label.text = "LLM local: no disponible · fallback por reglas"
	if _pc_lore_label != null:
		var lore_memories := 0
		for lore_profile in _pc_lore_profiles:
			lore_memories += lore_profile.memory_stream.size()
		_pc_lore_label.text = "Lore: %d NPCs · %d recuerdos" % [_pc_lore_profiles.size(), lore_memories]
	if _pc_profile != null:
		_pc_needs_label.text = "Hambre %.0f · Descanso %.0f · Social %.0f · Logro %.0f" % [
			_pc_profile.needs.hunger,
			_pc_profile.needs.rest,
			_pc_profile.needs.social,
			_pc_profile.needs.achievement,
		]
	if _pc_pause_button != null:
		_pc_pause_button.text = "Reanudar" if _pc_paused else "Pausar"
		_pc_pause_button.disabled = _pc_turn_in_progress
	if _pc_speed_button != null:
		_pc_speed_button.text = "Velocidad x%.0f" % _pc_speed_value()
		_pc_speed_button.disabled = _pc_turn_in_progress
	if _pc_turn_button != null:
		_pc_turn_button.text = "Cancelar pensamiento" if _pc_turn_in_progress else "Turno de Marcelino (LLM local / reglas)"
	if _pc_dialogue_label != null and _pc_last_dialogue != "":
		_pc_dialogue_label.text = "Marcelino [%s/%s]: «%s»" % [_pc_last_backend, _pc_last_action, _pc_last_dialogue]

func _on_pc_turn_pressed() -> void:
	if _pc_turn_in_progress:
		cancel_pc_npc_turn()
	elif _pc_backend != null and _pc_backend.is_available():
		start_pc_npc_turn()
	else:
		run_pc_npc_turn()

func _on_pc_pause_pressed() -> void:
	_pc_paused = not _pc_paused
	_update_pc_ui()

func _on_pc_speed_pressed() -> void:
	_pc_speed_index = (_pc_speed_index + 1) % PC_SPEEDS.size()
	_update_pc_ui()

func _on_pc_save_pressed() -> void:
	if save_game():
		if _pc_dialogue_label != null:
			_pc_dialogue_label.text = "Partida guardada con reloj, necesidades y perfil."
	else:
		if _pc_dialogue_label != null:
			_pc_dialogue_label.text = "No se pudo guardar la partida."

func _on_pc_load_pressed() -> void:
	if load_game():
		_update_pc_ui()
	else:
		if _pc_dialogue_label != null:
			_pc_dialogue_label.text = "No se pudo cargar la partida."

func _on_pc_director_pressed() -> void:
	run_pc_director_pulse()

func run_pc_director_pulse() -> Dictionary:
	if _pc_director == null or _pc_profile == null:
		_record_error("Amo del Calabozo o perfil PC sin inicializar")
		return {"acted": false, "actions": [], "backend": "none"}
	var world_state := {
		"chapter_id": "pc_demo",
		"threads": [{"id": "tramite_puerta", "status": "active", "last_advanced_minute": _sim_minute - 300, "summary": "El trámite de la licencia de obra sigue atascado en la puerta"}],
		"focus_character_ids": [_pc_profile.id],
		"recent_key_events": ["El ciudadano espera respuesta junto a la puerta del ayuntamiento."],
		"player_context": {"location_id": _pc_profile.current_location_id},
		"trigger_reason": "pulso_pc",
	}
	var result := _pc_director.run_tick(_sim_minute, world_state, [_pc_profile])
	var actions_value: Variant = result.get("actions", [])
	var actions: Array = actions_value if actions_value is Array else []
	_pc_last_director_actions = actions.size()
	_pc_last_director_backend = str(result.get("backend", "none"))
	var types: Array[String] = []
	for raw_action in actions:
		if raw_action is Dictionary:
			types.append(str((raw_action as Dictionary).get("type", "")))
	if _pc_director_label != null:
		_pc_director_label.text = "Amo: %d acción(es) [%s] · backend=%s" % [actions.size(), ", ".join(types), str(result.get("backend", ""))]
	if _pc_dialogue_label != null and actions.is_empty():
		_pc_dialogue_label.text = "El Amo del Calabozo no propone cambios en este pulso."
		_pc_last_dialogue = _pc_dialogue_label.text
	_log_event("director_pulse", "backend=%s actions=%d types=%s" % [str(result.get("backend", "")), actions.size(), str(types)])
	return result

func _build_pc_world_context() -> Dictionary:
	return {
		"sim_minute": _sim_minute,
		"location_id": _pc_profile.current_location_id,
		"nearby_character_ids": PackedStringArray(["player"]),
		"recent_events": ["El ciudadano espera junto a la puerta del ayuntamiento."],
		"query": "Marcelino puerta ayuntamiento ciudadano favor educación",
		"trigger": AgentDecisionCycle.Trigger.INTERACTION,
		"available_actions": [
			{"id": "talk", "description": "Hablar con el ciudadano que espera junto a la puerta"},
			{"id": "wait", "description": "Permanecer en la puerta y observar"},
			{"id": "observe", "description": "Mirar la calle y tomar nota de lo que ocurre"},
		],
	}

func _apply_pc_turn_result(result: Dictionary, was_cancelled: bool = false) -> void:
	var decision: Dictionary = result.get("decision", {})
	_pc_last_backend = str(result.get("backend", "rule_based"))
	_pc_last_action = str(decision.get("action", "wait"))
	_pc_last_dialogue = str(decision.get("dialogue", "")).strip_edges()
	if _pc_last_dialogue == "":
		_pc_last_dialogue = "Marcelino guarda silencio y vigila la puerta."
	if was_cancelled and _pc_last_backend != "llm":
		_pc_last_dialogue = "Turno cancelado; Marcelino responde por reglas: " + _pc_last_dialogue
	_update_pc_ui()
	_log_event("npc_decision", "backend=%s action=%s cancelled=%s dialogue=%s" % [_pc_last_backend, _pc_last_action, str(was_cancelled), _pc_last_dialogue])
	if _pc_last_action == "talk" and _is_near_npc():
		open_interaction_menu()

func run_pc_npc_turn() -> Dictionary:
	if _pc_cycle == null or _pc_profile == null:
		_record_error("ciclo o perfil PC sin inicializar")
		return {"backend": "none", "decision": {}}
	var result := _pc_cycle.run(_pc_profile, _build_pc_world_context())
	_apply_pc_turn_result(result)
	return result

func start_pc_npc_turn() -> void:
	if _pc_turn_in_progress:
		return
	if _pc_cycle == null or _pc_profile == null:
		_record_error("ciclo o perfil PC sin inicializar")
		return
	if _pc_backend == null or not _pc_backend.is_available():
		run_pc_npc_turn()
		return
	_pc_turn_thread = Thread.new()
	_pc_turn_cancel_requested = false
	_pc_turn_in_progress = true
	_update_pc_ui()
	var start_error := _pc_turn_thread.start(Callable(self, "_pc_turn_worker").bind(_pc_profile, _build_pc_world_context()))
	if start_error != OK:
		_pc_turn_thread = null
		_pc_turn_in_progress = false
		_record_error("no se pudo iniciar el hilo del turno LLM: %s" % error_string(start_error))
		run_pc_npc_turn()
		return
	_log_event("npc_turn_started", "async=true sim_minute=%d" % _sim_minute)

func _pc_turn_worker(profile: CharacterProfile, context: Dictionary) -> Dictionary:
	if _pc_cycle == null:
		return {"backend": "rule_based_fallback", "decision": {}}
	return _pc_cycle.run(profile, context)

func _poll_pc_turn() -> void:
	if _pc_turn_thread == null or not _pc_turn_thread.is_started():
		_pc_turn_in_progress = false
		return
	if _pc_turn_thread.is_alive():
		return
	var result: Dictionary = _pc_turn_thread.wait_to_finish()
	_pc_turn_thread = null
	_pc_turn_in_progress = false
	var cancelled := _pc_turn_cancel_requested
	_pc_turn_cancel_requested = false
	_apply_pc_turn_result(result, cancelled)

func cancel_pc_npc_turn() -> void:
	if not _pc_turn_in_progress:
		return
	_pc_turn_cancel_requested = true
	if _pc_backend is NativeLLMBackend:
		(_pc_backend as NativeLLMBackend).cancel_generation()
	if _pc_dialogue_label != null:
		_pc_dialogue_label.text = "Cancelando pensamiento…"
	_log_event("npc_turn_cancel_requested", "sim_minute=%d" % _sim_minute)

func _run_pc_autotest() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not _pc_mode:
		_record_error("el modo PC no está activo en el autotest")
	if _pc_panel == null or _pc_clock_label == null:
		_record_error("falta el panel de la aplicación PC")
	if _pc_profile == null or _pc_cycle == null:
		_record_error("faltan perfil o ciclo de decisión PC")
	if _pc_lore_profiles.size() < 10:
		_record_error("el lore Markdown cargó menos de 10 NPCs: %d" % _pc_lore_profiles.size())
	if _pc_profile != null:
		var hunger_before := _pc_profile.needs.hunger
		_advance_pc_world(120.0)
		if _sim_minute != 10 * 60:
			_record_error("el reloj de simulación no avanzó 120 minutos: %d" % _sim_minute)
		if _pc_profile.needs.hunger >= hunger_before:
			_record_error("las necesidades no decayeron con el tick")
	var llm_loaded := _pc_backend != null and _pc_backend.is_available()
	var turn := run_pc_npc_turn()
	var backend := str(turn.get("backend", ""))
	var decision: Dictionary = turn.get("decision", {})
	var action := str(decision.get("action", ""))
	if not ["rule_based", "rule_based_fallback", "llm"].has(backend):
		_record_error("backend inesperado en el turno PC: %s" % backend)
	if not ["talk", "wait", "observe"].has(action):
		_record_error("acción inválida en el turno PC: %s" % action)
	if _pc_last_dialogue.strip_edges() == "":
		_record_error("diálogo vacío tras el turno PC")
	if llm_loaded and backend != "llm" and backend != "rule_based_fallback":
		_record_error("con LLM cargado se esperaba backend llm o fallback: %s" % backend)
	var async_tested := false
	if llm_loaded:
		start_pc_npc_turn()
		var deadline := Time.get_ticks_msec() + 15000
		while _pc_turn_in_progress and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		if _pc_turn_in_progress:
			_record_error("el turno asíncrono no terminó a tiempo")
			cancel_pc_npc_turn()
		elif _pc_last_backend != "llm":
			_record_error("el turno asíncrono no usó el LLM: %s" % _pc_last_backend)
		else:
			async_tested = true
			start_pc_npc_turn()
			cancel_pc_npc_turn()
			deadline = Time.get_ticks_msec() + 15000
			while _pc_turn_in_progress and Time.get_ticks_msec() < deadline:
				await get_tree().process_frame
			if _pc_turn_in_progress:
				_record_error("el turno cancelado no terminó a tiempo")
			elif _pc_last_dialogue.strip_edges() == "":
				_record_error("diálogo vacío tras cancelar el turno")
			print("PC_APP_ASYNC_OK backend=%s action=%s" % [_pc_last_backend, _pc_last_action])
	var director_actions := 0
	if _pc_director != null and _pc_profile != null:
		var director_result := run_pc_director_pulse()
		var director_value: Variant = director_result.get("actions", [])
		var director_list: Array = director_value if director_value is Array else []
		director_actions = director_list.size()
		if not bool(director_result.get("acted", false)):
			_record_error("el Amo del Calabozo no actuó con el hilo estancado")
		if director_actions < 1 or director_actions > DirectorAgent.MAX_ACTIONS_PER_TICK:
			_record_error("acciones del Amo fuera de rango: %d" % director_actions)
		if not ["llm", "rule_based_fallback", "rule_based_noop"].has(_pc_last_director_backend):
			_record_error("backend del Amo inesperado: %s" % _pc_last_director_backend)
	if _pc_profile != null:
		var saved_minute := _sim_minute
		var saved_day := _sim_day
		var saved_hunger := _pc_profile.needs.hunger
		var saved_memories := _pc_profile.memory_stream.size()
		if not save_game():
			_record_error("save_game falló en modo PC")
		else:
			_advance_pc_world(180.0)
			_sim_day = 9
			_pc_profile.needs.hunger = 1.0
			if not load_game():
				_record_error("load_game falló en modo PC")
			else:
				if _sim_minute != saved_minute or _sim_day != saved_day:
					_record_error("load_game no restauró el reloj: día %d minuto %d" % [_sim_day, _sim_minute])
				if absf(_pc_profile.needs.hunger - saved_hunger) > 0.01:
					_record_error("load_game no restauró las necesidades: %.2f != %.2f" % [_pc_profile.needs.hunger, saved_hunger])
				if _pc_profile.memory_stream.size() != saved_memories:
					_record_error("load_game no restauró los recuerdos: %d != %d" % [_pc_profile.memory_stream.size(), saved_memories])
	if _pc_screenshot_path != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(_pc_screenshot_path.get_base_dir())
		var capture_error := image.save_png(_pc_screenshot_path)
		if capture_error != OK:
			_record_error("captura PC falló: %s" % error_string(capture_error))
	if _errors.is_empty():
		print("PC_APP_SMOKE_OK sim_minute=%d backend=%s action=%s llm_loaded=%s async_tested=%s lore_npcs=%d director_actions=%d director_backend=%s" % [_sim_minute, backend, action, str(llm_loaded), str(async_tested), _pc_lore_profiles.size(), director_actions, _pc_last_director_backend])
		_shutdown_logger()
		get_tree().quit(0)
		return
	var summary := "PC_APP_SMOKE_FAIL: " + "; ".join(_errors)
	push_error(summary)
	_shutdown_logger()
	get_tree().quit(1)

func _run_pc_screenshot() -> void:
	for _frame in range(12):
		await get_tree().process_frame
	_advance_pc_world(90.0)
	run_pc_npc_turn()
	_update_pc_ui()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_pc_screenshot_path.get_base_dir())
	var capture_error := image.save_png(_pc_screenshot_path)
	if capture_error != OK:
		_record_error("captura PC falló: %s" % error_string(capture_error))
	print("PC_APP_SCREENSHOT_OK path=%s" % _pc_screenshot_path)
	_shutdown_logger()
	get_tree().quit(0 if _errors.is_empty() else 1)

func _serialize_pc_profile() -> Dictionary:
	if _pc_profile == null:
		return {}
	var relation := _pc_profile.get_relation("player")
	var memories: Array[Dictionary] = []
	for memory in _pc_profile.memory_stream:
		memories.append({
			"id": memory.id,
			"sim_minute": memory.sim_minute,
			"kind": memory.kind,
			"content": memory.content,
			"importance": memory.importance,
			"emotional_valence": memory.emotional_valence,
		})
	return {
		"needs": {
			"hunger": _pc_profile.needs.hunger,
			"rest": _pc_profile.needs.rest,
			"social": _pc_profile.needs.social,
			"achievement": _pc_profile.needs.achievement,
			"control": _pc_profile.needs.control,
			"security": _pc_profile.needs.security,
		},
		"emotions": _pc_profile.emotions.duplicate(true),
		"current_activity": _pc_profile.current_activity,
		"current_location_id": _pc_profile.current_location_id,
		"memories": memories,
		"relation_player": {
			"trust": relation.trust if relation != null else 0.0,
			"affection": relation.affection if relation != null else 0.0,
			"familiarity": relation.familiarity if relation != null else 0.0,
			"debt": relation.debt if relation != null else 0.0,
			"rivalry": relation.rivalry if relation != null else 0.0,
		},
	}

func _restore_pc_profile(data: Dictionary) -> void:
	if _pc_profile == null:
		return
	var needs_value: Variant = data.get("needs", {})
	if needs_value is Dictionary:
		var needs: Dictionary = needs_value
		_pc_profile.needs.hunger = clampf(float(needs.get("hunger", _pc_profile.needs.hunger)), 0.0, 100.0)
		_pc_profile.needs.rest = clampf(float(needs.get("rest", _pc_profile.needs.rest)), 0.0, 100.0)
		_pc_profile.needs.social = clampf(float(needs.get("social", _pc_profile.needs.social)), 0.0, 100.0)
		_pc_profile.needs.achievement = clampf(float(needs.get("achievement", _pc_profile.needs.achievement)), 0.0, 100.0)
		_pc_profile.needs.control = clampf(float(needs.get("control", _pc_profile.needs.control)), 0.0, 100.0)
		_pc_profile.needs.security = clampf(float(needs.get("security", _pc_profile.needs.security)), 0.0, 100.0)
	var emotions_value: Variant = data.get("emotions", {})
	if emotions_value is Dictionary:
		var emotions: Dictionary = emotions_value
		for key in _pc_profile.emotions.keys():
			if emotions.has(key):
				_pc_profile.emotions[key] = clampf(float(emotions[key]), -1.0, 1.0)
	_pc_profile.current_activity = str(data.get("current_activity", _pc_profile.current_activity))
	_pc_profile.current_location_id = str(data.get("current_location_id", _pc_profile.current_location_id))
	var memories_value: Variant = data.get("memories", [])
	if memories_value is Array:
		_pc_profile.memory_stream.clear()
		for raw_memory in memories_value:
			if not (raw_memory is Dictionary):
				continue
			var entry: Dictionary = raw_memory
			var memory := MemoryItem.new()
			memory.id = str(entry.get("id", "mem_restored_%d" % _pc_profile.memory_stream.size()))
			memory.sim_minute = int(entry.get("sim_minute", _sim_minute))
			memory.kind = str(entry.get("kind", "episodic"))
			memory.content = str(entry.get("content", ""))
			memory.importance = clampi(int(entry.get("importance", 3)), 1, 10)
			memory.emotional_valence = clampf(float(entry.get("emotional_valence", 0.0)), -1.0, 1.0)
			_pc_profile.add_memory(memory)
	var relation_value: Variant = data.get("relation_player", {})
	if relation_value is Dictionary:
		var relation: CharacterRelation = _pc_profile.get_or_create_relation("player")
		var relation_data: Dictionary = relation_value
		relation.trust = clampf(float(relation_data.get("trust", relation.trust)), -100.0, 100.0)
		relation.affection = clampf(float(relation_data.get("affection", relation.affection)), -100.0, 100.0)
		relation.familiarity = clampf(float(relation_data.get("familiarity", relation.familiarity)), 0.0, 100.0)
		relation.debt = clampf(float(relation_data.get("debt", relation.debt)), -100.0, 100.0)
		relation.rivalry = clampf(float(relation_data.get("rivalry", relation.rivalry)), 0.0, 100.0)
		relation.last_updated_minute = _sim_minute

func _open_voice_spike() -> void:
	get_tree().change_scene_to_file("res://scenes/scn_voice_spike.tscn")


func _open_voice_lab() -> void:
	get_tree().change_scene_to_file("res://scenes/scn_voice_lab.tscn")


func _open_dialogue_spike() -> void:
	get_tree().change_scene_to_file("res://scenes/scn_dialogue_spike.tscn")
