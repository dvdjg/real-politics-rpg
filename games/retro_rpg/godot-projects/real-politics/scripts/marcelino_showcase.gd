extends Node3D

const MODEL_PATH := "res://assets/models/msh_char_marcelino_lod00.glb"
const ANIMATION_PATH := "res://assets/animations/res_anim_humanoid_core.tres"


func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("d9dde2")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("eef1f5")
	environment.ambient_light_energy = 0.55
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.rotation_degrees = Vector3(-35.0, -28.0, 0.0)
	key_light.light_energy = 1.2
	key_light.shadow_enabled = true
	add_child(key_light)
	var fill_light := OmniLight3D.new()
	fill_light.name = "FillLight"
	fill_light.position = Vector3(-2.0, 2.2, 2.0)
	fill_light.light_energy = 0.5
	fill_light.omni_range = 8.0
	add_child(fill_light)

	var camera := Camera3D.new()
	camera.name = "PortraitCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 30.0
	camera.current = true
	add_child(camera)
	camera.position = Vector3(2.1, 1.55, 3.0)
	camera.look_at(Vector3(0.0, 1.23, 0.0), Vector3.UP)

	var ground := MeshInstance3D.new()
	ground.name = "Backdrop"
	var plane := PlaneMesh.new()
	plane.size = Vector2(10.0, 10.0)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("c9c3b8")
	material.roughness = 0.9
	ground.material_override = material
	ground.position = Vector3(0.0, -0.01, 0.0)
	add_child(ground)

	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("MARCELINO_SHOWCASE_FAIL no se pudo cargar %s" % MODEL_PATH)
		get_tree().quit(1)
		return
	var character := packed.instantiate() as Node3D
	character.name = "MarcelinoShowcase"
	character.rotation_degrees.y = -12.0
	add_child(character)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	character.add_child(player)
	player.root_node = NodePath("..")
	var library := load(ANIMATION_PATH) as AnimationLibrary
	if library != null:
		player.add_animation_library("shared", library)
		player.play("shared/idle")
		player.seek(0.35, true)

	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.name = "Title"
	label.position = Vector2(20.0, 16.0)
	label.add_theme_font_size_override("font_size", 22)
	label.text = "Marcelino · modelo 3D low-poly modelado desde el storyboard de ComfyUI"
	layer.add_child(label)

	if OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("MARCELINO_AUTOTEST") == "1":
		var errors: Array[String] = []
		var skeleton := character.find_child("GeneralSkeleton", true, false) as Skeleton3D
		if skeleton == null or skeleton.find_bone("LeftUpperArm") < 0 or skeleton.get_bone_count() < 15:
			errors.append("esqueleto humanoid retargeteado incompleto")
		if library == null or not library.has_animation("idle") or not library.has_animation("walk") or not library.has_animation("talk"):
			errors.append("faltan clips idle/walk/talk en la librería compartida")
		if skeleton != null and library != null:
			var poses := {}
			for clip in ["idle", "walk", "talk"]:
				player.play("shared/" + clip)
				player.seek(0.35, true)
				poses[clip] = skeleton.get_bone_pose_rotation(skeleton.find_bone("LeftUpperArm"))
			if poses["idle"].angle_to(poses["walk"]) < 0.04:
				errors.append("idle y walk no difieren en la pose")
			if poses["idle"].angle_to(poses["talk"]) < 0.02:
				errors.append("idle y talk no difieren en la pose")
			player.play("shared/idle")
			player.seek(0.35, true)
		if not errors.is_empty():
			push_error("MARCELINO_SHOWCASE_FAIL: " + "; ".join(errors))
			get_tree().quit(1)
			return
		await get_tree().process_frame
		await get_tree().process_frame
		var screenshot_path := OS.get_environment("MARCELINO_SCREENSHOT")
		if screenshot_path != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(screenshot_path.get_base_dir())
			if image.save_png(screenshot_path) != OK:
				push_error("MARCELINO_SHOWCASE_FAIL captura")
				get_tree().quit(1)
				return
			print("MARCELINO_SCREENSHOT %s" % screenshot_path)
		print("MARCELINO_SHOWCASE_OK bones=%d clips=idle,walk,talk model=Marcelino" % skeleton.get_bone_count())
		get_tree().quit(0)
