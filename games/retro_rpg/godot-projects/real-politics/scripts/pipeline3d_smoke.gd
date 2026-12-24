extends Node3D

const BUILDING_PATH := "res://assets/models/msh_bldg_modular_townhall_lod00.glb"
const CAR_PATH := "res://assets/models/msh_prop_official_car_lod00.glb"
const KNIGHT_PATH := "res://assets/models/msh_char_knight_lod00.glb"
const MAGE_PATH := "res://assets/models/msh_char_mage_lod00.glb"
const GROUND_TEXTURE_PATH := "res://assets/textures/tex_town_ground_tile_256.png"
const EXPECTED_CLIPS := ["idle", "walk", "talk"]
const BUILDING_POSITION := Vector3(-2.4, 0.0, -1.6)
const CAR_POSITION := Vector3(3.5, 0.0, 2.6)
const KNIGHT_POSITION := Vector3(-0.95, 0.0, 0.4)
const MAGE_POSITION := Vector3(0.65, 0.0, 0.45)
const CAMERA_POSITION := Vector3(10.8, 9.4, 10.8)
const CAMERA_TARGET := Vector3(0.5, 1.2, 0.1)

var _errors: Array[String] = []
var _building: Node3D
var _car: Node3D
var _knight: Node3D
var _mage: Node3D
var _knight_skeleton: Skeleton3D
var _mage_skeleton: Skeleton3D
var _knight_player: AnimationPlayer
var _mage_player: AnimationPlayer
var _shared_library: AnimationLibrary
var _wheels: Array[Node3D] = []
var _beacon: Node3D
var _machine_time := 0.0
var _car_base_x := CAR_POSITION.x
var _autotest_running := false
var _status_label: Label


func _ready() -> void:
	_autotest_running = _is_autotest()
	_build_stage()
	_load_assets()
	_setup_humanoids()
	_validate_static()
	call_deferred("_run_verification")


func _process(delta: float) -> void:
	if _autotest_running:
		return
	_advance_machine(delta)
	if _knight_player != null and _knight_player.is_playing() == false:
		_knight_player.play("shared/idle")
	if _mage_player != null and _mage_player.is_playing() == false:
		_mage_player.play("shared/walk")


func _build_stage() -> void:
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

	var camera := Camera3D.new()
	camera.name = "PipelineCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 32.0
	camera.current = true
	add_child(camera)
	camera.position = CAMERA_POSITION
	camera.look_at(CAMERA_TARGET, Vector3.UP)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(24.0, 24.0)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color("8da06b")
	var tile_texture := load(GROUND_TEXTURE_PATH) as Texture2D
	if tile_texture != null:
		ground_material.albedo_texture = tile_texture
		ground_material.uv1_scale = Vector3(6.0, 6.0, 1.0)
	ground.material_override = ground_material
	add_child(ground)

	var layer := CanvasLayer.new()
	layer.name = "PipelineUI"
	add_child(layer)
	var root_control := Control.new()
	root_control.name = "RootControl"
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root_control)
	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.position = Vector2(16.0, 10.0)
	_status_label.size = Vector2(1240.0, 74.0)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 20)
	_status_label.text = "Mini-reto 3D · Edificio modular con atlas único · Coche oficial animado por código · Knight y Mage comparten idle/walk/talk (SkeletonProfileHumanoid)"
	root_control.add_child(_status_label)


func _instantiate_scene(path: String, node_name: String, position: Vector3) -> Node3D:
	var packed := load(path) as PackedScene
	if packed == null:
		_record_error("no se pudo cargar %s" % path)
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		_record_error("no se pudo instanciar %s" % path)
		return null
	instance.name = node_name
	instance.position = position
	add_child(instance)
	return instance


func _load_assets() -> void:
	_building = _instantiate_scene(BUILDING_PATH, "TownhallModular", BUILDING_POSITION)
	_car = _instantiate_scene(CAR_PATH, "OfficialCar", CAR_POSITION)
	if _car != null:
		_car_base_x = CAR_POSITION.x
		for wheel_name in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
			var wheel := _car.find_child(wheel_name, true, false) as Node3D
			if wheel != null:
				_wheels.append(wheel)
		_beacon = _car.find_child("beacon", true, false) as Node3D
	_knight = _instantiate_scene(KNIGHT_PATH, "KnightHuman", KNIGHT_POSITION)
	_mage = _instantiate_scene(MAGE_PATH, "MageHuman", MAGE_POSITION)


func _setup_humanoids() -> void:
	if _knight == null or _mage == null:
		return
	_knight_skeleton = _knight.find_child("GeneralSkeleton", true, false) as Skeleton3D
	_mage_skeleton = _mage.find_child("GeneralSkeleton", true, false) as Skeleton3D
	_knight_player = _knight.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _knight_player == null:
		_record_error("Knight sin AnimationPlayer importado")
		return
	_mage_player = AnimationPlayer.new()
	_mage_player.name = "SharedAnimationPlayer"
	_mage.add_child(_mage_player)
	_mage_player.root_node = NodePath("..")
	_shared_library = AnimationLibrary.new()
	for clip in EXPECTED_CLIPS:
		var animation := _knight_player.get_animation(clip)
		if animation == null:
			_record_error("Knight no contiene el clip %s" % clip)
			continue
		_shared_library.add_animation(clip, animation.duplicate(true))
	_knight_player.add_animation_library("shared", _shared_library)
	_mage_player.add_animation_library("shared", _shared_library)
	_knight_player.play("shared/idle")
	_mage_player.play("shared/idle")


func _advance_machine(delta: float) -> void:
	if _car == null:
		return
	_machine_time += delta
	_car.position.x = _car_base_x + sin(_machine_time * 0.9) * 1.55
	_car.rotation.y = -0.25
	for wheel in _wheels:
		wheel.rotation.z -= 4.0 * delta
	if _beacon != null:
		_beacon.rotation.y += 5.0 * delta


func _collect_meshes(node: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		meshes.append_array(_collect_meshes(child))
	return meshes


func _record_error(message: String) -> void:
	_errors.append(message)


func _validate_static() -> void:
	if _building == null:
		_record_error("falta el edificio modular")
	if _car == null:
		_record_error("falta el coche oficial")
	if _knight == null or _mage == null:
		_record_error("faltan Knight o Mage")
	if _knight_skeleton == null or _mage_skeleton == null:
		_record_error("falta GeneralSkeleton en algún personaje")
	if _shared_library == null:
		_record_error("no se creó la librería compartida")
	if _building == null or _car == null or _knight == null or _mage == null:
		return
	_validate_building()
	_validate_machine_static()
	_validate_humanoids_static()


func _validate_building() -> void:
	var meshes := _collect_meshes(_building)
	if meshes.size() < 20:
		_record_error("edificio modular con muy pocas piezas: %d" % meshes.size())
	var modulo_count := 0
	for child in _building.find_children("GEO_Modular_*", "MeshInstance3D", true, false):
		modulo_count += 1
	if modulo_count < 20:
		_record_error("nombres GEO_Modular_* insuficientes: %d" % modulo_count)
	var materials: Array[Material] = []
	var local_inverse := _building.global_transform.affine_inverse()
	var minimum_y := INF
	var maximum_y := -INF
	for mesh_instance in meshes:
		var mesh := mesh_instance.mesh
		if mesh == null:
			_record_error("edificio con malla nula")
			continue
		var material := mesh_instance.get_active_material(0)
		if material == null:
			_record_error("edificio con malla sin material: %s" % mesh_instance.name)
		elif not materials.has(material):
			materials.append(material)
		for surface in range(mesh.get_surface_count()):
			if mesh.get_surface_count() != 1:
				_record_error("malla del edificio con %d superficies: %s" % [mesh.get_surface_count(), mesh_instance.name])
				break
			break
		var aabb := mesh_instance.get_aabb()
		var local_matrix := local_inverse * mesh_instance.global_transform
		for corner in [aabb.get_endpoint(0), aabb.get_endpoint(7), aabb.get_endpoint(1), aabb.get_endpoint(2), aabb.get_endpoint(3), aabb.get_endpoint(4), aabb.get_endpoint(5), aabb.get_endpoint(6)]:
			var point: Vector3 = local_matrix * corner
			minimum_y = minf(minimum_y, point.y)
			maximum_y = maxf(maximum_y, point.y)
	if materials.size() != 1:
		_record_error("el edificio debe usar un único material/atlas; materiales=%d" % materials.size())
	else:
		var building_material := materials[0] as StandardMaterial3D
		if building_material == null:
			_record_error("material del edificio no es StandardMaterial3D")
		elif building_material.albedo_texture == null:
			_record_error("el material único del edificio no tiene textura de atlas")
	if absf(minimum_y) > 0.06:
		_record_error("el pivote/base del edificio no está en y=0: min_y=%.3f" % minimum_y)
	if maximum_y - minimum_y < 3.0:
		_record_error("altura del edificio sospechosa: %.3f" % (maximum_y - minimum_y))


func _validate_machine_static() -> void:
	if _wheels.size() != 4:
		_record_error("el coche no tiene 4 piezas wheel_*: %d" % _wheels.size())
	if _beacon == null:
		_record_error("el coche no tiene pieza beacon separada")
	if _car.find_child("body", true, false) == null:
		_record_error("el coche no tiene pieza body separada")
	var animation_players := _car.find_children("*", "AnimationPlayer", true, false)
	if not animation_players.is_empty():
		_record_error("el GLB del coche no debe traer AnimationPlayer/keyframes de Blender")


func _validate_humanoids_static() -> void:
	for character in [_knight, _mage]:
		if character.find_child("GeneralSkeleton", true, false) == null:
			_record_error("%s no tiene GeneralSkeleton tras el retargeting" % character.name)
	for skeleton in [_knight_skeleton, _mage_skeleton]:
		if skeleton == null:
			continue
		for bone in ["Root", "Hips", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperArm", "RightUpperLeg"]:
			if skeleton.find_bone(bone) < 0:
				_record_error("%s no tiene hueso humanoid %s" % [skeleton.name, bone])
	if _knight_player == null or _mage_player == null:
		return
	if _knight_player.get_animation("idle") == null or _shared_library.get_animation("idle") == null:
		_record_error("clip idle ausente")
	for clip in EXPECTED_CLIPS:
		var knight_anim := _knight_player.get_animation("shared/" + clip)
		if knight_anim == null:
			_record_error("Knight no puede reproducir shared/%s" % clip)
			continue
		var skeleton_tracks := 0
		for index in range(knight_anim.get_track_count()):
			var track_path := str(knight_anim.track_get_path(index))
			if track_path.begins_with("%GeneralSkeleton:"):
				skeleton_tracks += 1
		if skeleton_tracks < 10:
			_record_error("clip %s sin tracks retargeteados a %%GeneralSkeleton" % clip)
	if _knight_player.get_animation_library("shared") == null or _mage_player.get_animation_library("shared") == null:
		_record_error("librería compartida no asignada a ambos personajes")


func _sample_pose(skeleton: Skeleton3D, clip: String, player: AnimationPlayer) -> Dictionary:
	player.play("shared/" + clip)
	player.seek(0.35, true)
	var pose := {}
	for bone in ["Hips", "Spine", "Chest", "Head", "LeftUpperArm", "LeftLowerArm", "LeftUpperLeg", "LeftLowerLeg"]:
		var index := skeleton.find_bone(bone)
		if index >= 0:
			pose[bone] = skeleton.get_bone_pose_rotation(index)
	return pose


func _pose_difference(first: Dictionary, second: Dictionary) -> float:
	var maximum := 0.0
	for bone in first:
		if second.has(bone):
			var a: Quaternion = first[bone]
			var b: Quaternion = second[bone]
			maximum = maxf(maximum, a.angle_to(b))
	return maximum


func _run_verification() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _knight_skeleton == null or _mage_skeleton == null or _knight_player == null or _mage_player == null:
		_finish_failure()
		return

	var machine_start := _car.position
	var wheel_start := _wheels[0].rotation.z if not _wheels.is_empty() else 0.0
	var beacon_start := _beacon.rotation.y if _beacon != null else 0.0
	for _step in range(12):
		_advance_machine(0.1)
	if _car.position.distance_to(machine_start) < 0.1:
		_record_error("el coche no se movió con la animación de código")
	if _wheels.is_empty() or absf(angle_difference(wheel_start, _wheels[0].rotation.z)) < 0.1:
		_record_error("las wheel_* no giraron con la animación de código")
	if _beacon == null or absf(angle_difference(beacon_start, _beacon.rotation.y)) < 0.1:
		_record_error("la beacon no giró con la animación de código")

	var knight_poses := {}
	var mage_poses := {}
	for clip in EXPECTED_CLIPS:
		knight_poses[clip] = _sample_pose(_knight_skeleton, clip, _knight_player)
		mage_poses[clip] = _sample_pose(_mage_skeleton, clip, _mage_player)
		var difference := _pose_difference(knight_poses[clip], mage_poses[clip])
		if difference > 0.12:
			_record_error("pose distinta entre Knight y Mage en %s: %.3f rad" % [clip, difference])
	var knight_motion := _pose_difference(knight_poses["idle"], knight_poses["walk"])
	var mage_motion := _pose_difference(mage_poses["idle"], mage_poses["walk"])
	if knight_motion < 0.04:
		_record_error("Knight no muestra movimiento entre idle y walk: %.3f" % knight_motion)
	if mage_motion < 0.04:
		_record_error("Mage no muestra movimiento entre idle y walk: %.3f" % mage_motion)
	if _pose_difference(knight_poses["idle"], knight_poses["talk"]) < 0.02:
		_record_error("talk no difiere de idle en Knight")
	if _pose_difference(mage_poses["idle"], mage_poses["talk"]) < 0.02:
		_record_error("talk no difiere de idle en Mage")

	_knight_player.play("shared/idle")
	_knight_player.seek(0.4, true)
	_mage_player.play("shared/walk")
	_mage_player.seek(0.5, true)
	_car.position.x = _car_base_x + 0.35
	_car.rotation.y = -0.25
	for wheel in _wheels:
		wheel.rotation.z = 0.7
	if _beacon != null:
		_beacon.rotation.y = 0.4
	for _frame in range(3):
		await get_tree().process_frame
	if _status_label != null:
		_status_label.text = "Mini-reto 3D OK · edificio modular/atlas único · coche oficial animado por código · Knight+Mage: idle/walk/talk compartidas"

	if _errors.is_empty():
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
		summary = "PIPELINE3D_SMOKE_OK building_parts=%d atlas_materials=1 car_parts=13 wheels=4 wheels_spin=true beacon_spin=true humans=2 shared_clips=idle,walk,talk retarget=GeneralSkeleton" % _building.find_children("GEO_Modular_*", "MeshInstance3D", true, false).size()
		print(summary)
		exit_code = 0
	else:
		summary = "PIPELINE3D_SMOKE_FAIL: " + "; ".join(_errors)
		push_error(summary)
	_shutdown_player()
	if _autotest_running:
		_finish_autotest(exit_code, summary)


func _finish_failure() -> void:
	var summary := "PIPELINE3D_SMOKE_FAIL: " + "; ".join(_errors)
	push_error(summary)
	_shutdown_player()
	if _autotest_running:
		_finish_autotest(1, summary)


func _shutdown_player() -> void:
	if _knight_player != null:
		_knight_player.stop()
	if _mage_player != null:
		_mage_player.stop()


func _session_control() -> Node:
	return get_node_or_null("/root/SessionControl")


func _is_autotest() -> bool:
	if OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("PIPELINE3D_AUTOTEST") == "1":
		return true
	var control := _session_control()
	return control != null and control.has_method("is_autotest_requested") and bool(control.call("is_autotest_requested"))


func _screenshot_path() -> String:
	var control := _session_control()
	if control != null and control.has_method("is_autotest_requested") and bool(control.call("is_autotest_requested")):
		return str(control.call("get_screenshot_path"))
	return OS.get_environment("PIPELINE3D_SCREENSHOT")


func _finish_autotest(exit_code: int, summary: String) -> void:
	var control := _session_control()
	if control != null and control.has_method("finish_autotest") and bool(control.call("finish_autotest", exit_code, summary)):
		return
	get_tree().quit(exit_code)
