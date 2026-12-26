extends SceneTree

const MODEL_PATH := "res://assets/models/msh_char_nieves_lod00.glb"
const ANIM_LIBRARY_PATH := "res://assets/animations/res_anim_humanoid_core.tres"
const EXPECTED_BONES := [
	"Root", "Hips", "Spine", "Chest", "Head",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
]
const EXPECTED_CLIPS := ["idle", "walk", "talk"]


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var result := _find_skeleton(child)
		if result != null:
			return result
	return null


func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, output)


func _combined_aabb(root_node: Node) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root_node, meshes)
	var result := AABB()
	var first := true
	for mesh_instance in meshes:
		var local_aabb := mesh_instance.get_aabb()
		var transform := mesh_instance.transform
		for corner_index in range(8):
			var corner := local_aabb.position + Vector3(
				local_aabb.size.x if corner_index & 1 else 0.0,
				local_aabb.size.y if corner_index & 2 else 0.0,
				local_aabb.size.z if corner_index & 4 else 0.0
			)
			var point := transform * corner
			if first:
				result = AABB(point, Vector3.ZERO)
				first = false
			else:
				result = result.expand(point)
	return result


func _init() -> void:
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("CHARACTER_RIG_CHECK_FAIL no se pudo cargar %s" % MODEL_PATH)
		quit(1)
		return
	var instance := packed.instantiate()
	var skeleton := _find_skeleton(instance)
	if skeleton == null:
		push_error("CHARACTER_RIG_CHECK_FAIL no hay Skeleton3D")
		instance.free()
		quit(1)
		return
	var bone_names: Array[String] = []
	var skeleton_name := skeleton.name
	var bone_set: Dictionary = {}
	for index in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(index)
		bone_names.append(bone_name)
		bone_set[bone_name] = true
	var missing_bones: Array[String] = []
	for expected in EXPECTED_BONES:
		if not bone_set.has(expected):
			missing_bones.append(expected)
	var library := load(ANIM_LIBRARY_PATH) as AnimationLibrary
	var clips: Array[String] = []
	var missing_clips: Array[String] = []
	if library != null:
		for clip in library.get_animation_list():
			clips.append(str(clip))
		for expected_clip in EXPECTED_CLIPS:
			if not clips.has(expected_clip):
				missing_clips.append(expected_clip)
	else:
		missing_clips = EXPECTED_CLIPS.duplicate()
	var aabb := _combined_aabb(instance)
	var feet_ok := absf(aabb.position.y) <= 0.02 and aabb.size.y > 1.4
	instance.free()
	if not missing_bones.is_empty() or not missing_clips.is_empty() or not feet_ok:
		push_error("CHARACTER_RIG_CHECK_FAIL missing_bones=%s missing_clips=%s min_y=%.4f height=%.4f bones=%s" % [missing_bones, missing_clips, aabb.position.y, aabb.size.y, bone_names])
		quit(1)
		return
	print("CHARACTER_RIG_CHECK_OK model=%s skeleton=%s bones=%d clips=%s min_y=%.4f height=%.4f" % [MODEL_PATH, skeleton_name, bone_names.size(), clips, aabb.position.y, aabb.size.y])
	quit(0)
