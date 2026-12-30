class_name HeadLook
extends SkeletonModifier3D
# Turns the head on top of whatever the animation is doing.

var yaw := 0.0  # radians from where the body faces

func _process_modification() -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone("head")
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(up, yaw) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
