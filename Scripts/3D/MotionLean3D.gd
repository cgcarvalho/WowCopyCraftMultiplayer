extends SkeletonModifier3D
## Presentation only: keep the pelvis and both support feet in the authored pose.
var actor: CharacterBody3D
var lean = Vector2.ZERO

func _process_modification_with_delta(_delta: float) -> void:
	var rig = get_skeleton()
	if rig == null or actor == null or lean.length_squared() < 0.000001:
		return
	apply_lean(rig, "Spine2", lean)
	# A smaller counter rotation keeps the gaze level without bending the neck sharply.
	if rig.find_bone("Neck") >= 0:
		apply_lean(rig, "Neck", -lean * 0.22)
		apply_lean(rig, "Head", -lean * 0.23)
	else:
		apply_lean(rig, "Head", -lean * 0.45)

func apply_lean(rig: Skeleton3D, bone_name: String, angles: Vector2) -> void:
	var bone = rig.find_bone(bone_name)
	if bone < 0:
		return
	var parent = rig.get_bone_parent(bone)
	var parent_basis = rig.global_basis
	if parent >= 0:
		parent_basis *= rig.get_bone_global_pose(parent).basis
	var axes = parent_basis.inverse() * actor.visual.global_basis
	var rotation = Quaternion(axes.x.normalized(), angles.x) * Quaternion(axes.z.normalized(), angles.y)
	rig.set_bone_pose_rotation(bone, (rotation * rig.get_bone_pose_rotation(bone)).normalized())
