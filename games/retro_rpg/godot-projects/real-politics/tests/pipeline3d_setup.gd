extends SceneTree

const BONE_MAP_PATH := "res://assets/rigs/res_rig_kaykit_humanoid.tres"
const PROFILE_BONE_TO_KAYKIT := {
	"Root": "root",
	"Hips": "hips",
	"Spine": "spine",
	"Chest": "chest",
	"Head": "head",
	"LeftUpperArm": "upperarm.l",
	"LeftLowerArm": "lowerarm.l",
	"LeftHand": "wrist.l",
	"RightUpperArm": "upperarm.r",
	"RightLowerArm": "lowerarm.r",
	"RightHand": "wrist.r",
	"LeftUpperLeg": "upperleg.l",
	"LeftLowerLeg": "lowerleg.l",
	"LeftFoot": "foot.l",
	"LeftToes": "toes.l",
	"RightUpperLeg": "upperleg.r",
	"RightLowerLeg": "lowerleg.r",
	"RightFoot": "foot.r",
	"RightToes": "toes.r",
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/rigs"))
	var profile := SkeletonProfileHumanoid.new()
	var bone_map := BoneMap.new()
	bone_map.profile = profile
	for profile_bone in PROFILE_BONE_TO_KAYKIT:
		bone_map.set_skeleton_bone_name(profile_bone, PROFILE_BONE_TO_KAYKIT[profile_bone])
	var save_error := ResourceSaver.save(bone_map, BONE_MAP_PATH)
	if save_error != OK:
		push_error("PIPELINE3D_SETUP_FAIL save: %s" % error_string(save_error))
		quit(1)
		return
	print("PIPELINE3D_SETUP_OK path=%s mapped=%d" % [BONE_MAP_PATH, PROFILE_BONE_TO_KAYKIT.size()])
	quit(0)
