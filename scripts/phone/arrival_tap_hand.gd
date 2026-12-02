extends FPHand
## Right hand of the passenger. The distal index pad is the contact point.
const PAD := Vector3(-.0045, 0, -.017)
var pressed_pad: Vector3

static func prepare_mesh(hand: FPHand) -> void:
	for material in [hand.skin_material, hand.nail_material, hand.sleeve_material, hand.cuff_material]:
		material.set_shader_parameter("depth_squeeze", 1.0)
	for part: MeshInstance3D in hand.arm.find_children("*", "MeshInstance3D", true, false):
		part.layers = 1

func _ready() -> void:
	prepare_mesh(self)
	fitted["hover"] = {
		"index": [-.12, .12, .10], "middle": [.62, .92, .56],
		"ring": [.77, 1.02, .62], "pinky": [.86, 1.05, .65],
		"thumb": [.35, .40, .30], "thumb_frame": Basis(Vector3.UP, .30) * Basis(Vector3.RIGHT, -.12),
		"spread": {"index": .06, "pinky": -.09},
	}
	fitted["press"] = fitted["hover"].duplicate(true)
	fitted["press"]["index"] = [.09, .26, .20]
	set_pose("press")
	pressed_pad = driver_frame(joints["index"][2]) * PAD
	pose_from = "hover"
	blend = 0.0
	hide()

func place(rig: GuestModel, phone: Node3D, target: Vector3, rest: Vector3, reach: float, touch: float) -> void:
	var forward := Vector3(-.73, .50, -.36).normalized()
	var back := Vector3(.12, .48, .88).slide(forward).normalized()
	# A higher button draws the fingers up as the forearm rises.
	var aim := Basis(Vector3.FORWARD, clampf(target.y * 2.6, -.16, .16))
	var frame := phone.global_basis * aim * Basis(back, (-forward).cross(back), -forward)
	# Place the wrist from the posed pad. Only the index joints close the last gap.
	var wrist := phone.to_global(target) - frame * pressed_pad
	var path := rest.lerp(wrist, reach)
	path += phone.global_basis * Vector3(.023, -.018, .040) * sin(PI * reach)
	var limb := rig.arms[1]
	rig.point_arm(limb, rig.skeleton.to_local(path), Vector3(-.80, -.95, -.28))
	var solved := rig.skeleton.to_global(rig.skeleton.get_bone_global_pose(limb.z).origin)
	var elbow := rig.skeleton.to_global(rig.skeleton.get_bone_global_pose(limb.y).origin)
	global_transform = Transform3D(frame, solved)
	var toward_elbow := frame.inverse() * solved.direction_to(elbow)
	# Keep the wrist close to neutral when the seated elbow is underneath it.
	var bend := Vector3.BACK.angle_to(toward_elbow)
	var sleeve := Vector3.BACK.slerp(toward_elbow, minf(1.0, .42 / maxf(bend, .001)))
	forearm.basis = Basis(Quaternion(Vector3.BACK, sleeve.normalized()))
	if reach < 1.0:
		pose_from = "relaxed"
		pose_to = "hover"
		blend = reach
	else:
		pose_from = "hover"
		pose_to = "press"
		blend = touch
