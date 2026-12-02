extends RefCounted

const Model := preload("res://scripts/phone/radion_phone_model.gd")
const KIND := 5
const FP_LAYER := 20
const REFLECTION_LAYER := 3
const WRIST := Vector3(.106, -.058, -.025)

static func build(layer := 1) -> Node3D:
	var prop := Node3D.new()
	Model.build(prop, null)
	for mesh: GeometryInstance3D in prop.find_children("*", "GeometryInstance3D", true, false):
		mesh.layers = 1 << (layer - 1)
	return prop

## Pose the character's own arm and put the prop at the solved wrist.
static func apply(prop: Node3D, target: Transform3D, rig: GuestModel, fallback: Node3D = null) -> void:
	var wrist := target * WRIST
	var actual := wrist
	if is_instance_valid(rig) and not rig.arms.is_empty():
		var skeleton := rig.skeleton
		var arm := rig.arms[0]
		for candidate in rig.arms:
			if rig.to_local(skeleton.to_global(skeleton.get_bone_global_pose(candidate.x).origin)).x > 0.0:
				arm = candidate
				break
		rig.point_arm(arm, skeleton.to_local(wrist), Vector3(.72, -1.0, -.28))
		var fingers := (skeleton.global_basis.inverse() * (target.basis * Vector3(-.88, .48, 0))).normalized()
		var hand := skeleton.get_bone_global_pose(arm.z)
		var turn := Quaternion(hand.basis.y.normalized(), fingers)
		rig.set_joint_rotation(arm.z, Basis(Quaternion.IDENTITY.slerp(turn, .85)) * hand.basis)
		actual = skeleton.to_global(hand.origin)
	elif is_instance_valid(fallback):
		actual = fallback.reach_phone(wrist)
	prop.global_transform = Transform3D(target.basis, actual - target.basis * WRIST)
