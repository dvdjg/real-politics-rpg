extends SceneTree

const KNIGHT_PATH := "res://assets/models/msh_char_knight_lod00.glb"
const MARCELINO_PATH := "res://assets/models/msh_char_marcelino_lod00.glb"
const OUTPUT_PATH := "res://assets/animations/res_anim_humanoid_core.tres"
const CLIPS := ["idle", "walk", "talk"]


func _init() -> void:
	var knight_scene := load(KNIGHT_PATH) as PackedScene
	var marcelino_scene := load(MARCELINO_PATH) as PackedScene
	if knight_scene == null or marcelino_scene == null:
		push_error("MARCELINO_SETUP_FAIL no se pudieron cargar los GLB")
		quit(1)
		return
	var knight := knight_scene.instantiate()
	var marcelino := marcelino_scene.instantiate()
	var source_player := knight.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var target_skeleton := marcelino.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if source_player == null or target_skeleton == null:
		knight.free()
		marcelino.free()
		push_error("MARCELINO_SETUP_FAIL faltan AnimationPlayer o GeneralSkeleton")
		quit(1)
		return
	var allowed_bones := {}
	for index in range(target_skeleton.get_bone_count()):
		allowed_bones[target_skeleton.get_bone_name(index)] = true

	var library := AnimationLibrary.new()
	var total_tracks := 0
	for clip in CLIPS:
		var source_anim := source_player.get_animation(clip)
		if source_anim == null:
			push_error("MARCELINO_SETUP_FAIL falta clip %s" % clip)
			knight.free()
			marcelino.free()
			quit(1)
			return
		var filtered := Animation.new()
		filtered.length = source_anim.length
		filtered.loop_mode = source_anim.loop_mode
		filtered.step = source_anim.step
		for track_index in range(source_anim.get_track_count()):
			var track_path := source_anim.track_get_path(track_index)
			var node_name := str(track_path.get_concatenated_names())
			var bone_name := str(track_path.get_concatenated_subnames())
			if node_name.find("GeneralSkeleton") < 0 or not allowed_bones.has(bone_name):
				continue
			var new_track := filtered.add_track(source_anim.track_get_type(track_index))
			filtered.track_set_path(new_track, track_path)
			filtered.track_set_interpolation_type(new_track, source_anim.track_get_interpolation_type(track_index))
			filtered.track_set_interpolation_loop_wrap(new_track, source_anim.track_get_interpolation_loop_wrap(track_index))
			for key_index in range(source_anim.track_get_key_count(track_index)):
				filtered.track_insert_key(
					new_track,
					source_anim.track_get_key_time(track_index, key_index),
					source_anim.track_get_key_value(track_index, key_index),
					source_anim.track_get_key_transition(track_index, key_index)
				)
			total_tracks += 1
		library.add_animation(clip, filtered)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/animations"))
	var error := ResourceSaver.save(library, OUTPUT_PATH)
	knight.free()
	marcelino.free()
	if error != OK:
		push_error("MARCELINO_SETUP_FAIL save %s" % error_string(error))
		quit(1)
		return
	print("MARCELINO_SETUP_OK path=%s clips=%d tracks=%d" % [OUTPUT_PATH, CLIPS.size(), total_tracks])
	quit(0)
