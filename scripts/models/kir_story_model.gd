extends GuestModel
var speaking := false
const EYE_SHAPES := [&"BlinkLeft",&"BlinkRight",&"EyesWiden",&"GazeLeft",&"GazeRight",&"GazeUp",&"GazeDown"]
const BLINK_BEATS := { "acted_playlist": 1.48, "acted_maya": 3.40, "acted_food": 2.53, "acted_shirt": 2.86 }
var eye_indices := PackedInt32Array()
var eye_rng := RandomNumberGenerator.new()
var next_blink := 1.65
var since_blink := 2.0
var lid_close_time := .082
var lid_open_time := .145
var eye_cue := ""
var previous_voice_time := 0.0
var gaze := Vector2.ZERO
var iris_visibility := 1.0
const CABIN_DIALOGUE := preload("res://assets/story/kir/cabin_dialogue.tres")
# Targets keyed in the non-looping cabin dialogue clips. Focus values are
# road-to-passenger fractions for eyes and face. Joint angles are in degrees.
var cabin_focus := Vector2.ZERO
var cabin_chest := Vector3(2,0,0)
var cabin_chin := Vector2.ZERO
var cabin_shoulders := Vector2.ZERO
var driving_player: AnimationPlayer
var seated_chest := Vector3(2,0,0)
var seated_chin := Vector2.ZERO
var seated_shoulders := Vector2.ZERO
var eye_attention := 0.0
var head_attention := 0.0
var lips := 0.0
var speech_mesh: MeshInstance3D
var spectrum: AudioEffectSpectrumAnalyzerInstance
var axes: Dictionary = {}
const EXPRESSIONS := ["SmileLeft","SmileRight","CheekRaise","BrowLiftLeft","BrowLiftRight","BrowKnit"]
var face_goal := [0.0,0.0,0.0,0.0,0.0,0.0]
var face_values := PackedFloat32Array([0,0,0,0,0,0])
var expression_indices := PackedInt32Array()

func connect_voice(player: AudioStreamPlayer) -> void:
	var bus := AudioServer.get_bus_index("KirDialogue")
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus,"KirDialogue")
		var effect := AudioEffectSpectrumAnalyzer.new()
		effect.buffer_length = .10
		AudioServer.add_bus_effect(bus,effect)
	player.bus = "KirDialogue"
	spectrum = AudioServer.get_bus_effect_instance(bus,0) as AudioEffectSpectrumAnalyzerInstance

# The two vectors come from the knuckles, independently of the wrist bone's roll.
func palm_frame(forward: Vector3, across: Vector3) -> Basis:
	var y := forward.normalized()
	var x := across.slide(y).normalized()
	return Basis(x, y, x.cross(y))

func hand_basis(index: int, forward: Vector3, across: Vector3) -> Basis:
	var suffix := ".L" if index == 0 else ".R"
	var wrist := skeleton.get_bone_global_rest(arms[index].z)
	var middle := skeleton.get_bone_global_rest(skeleton.find_bone("Middle1"+suffix)).origin
	var knuckles := skeleton.get_bone_global_rest(skeleton.find_bone("Index1"+suffix)).origin - skeleton.get_bone_global_rest(skeleton.find_bone("Pinky1"+suffix)).origin
	var neutral := palm_frame(middle-wrist.origin, knuckles)
	return palm_frame(forward, across) * neutral.inverse() * wrist.basis.orthonormalized()

func curl_digit(finger: String, suffix: String, angles: Vector3, amount := 1.0) -> void:
	for joint in 3:
		var name := finger+str(joint+1)+suffix
		var bone := skeleton.find_bone(name)
		var axis: Vector3 = axes[name]
		var rotation := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(axis, angles[joint])
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(rotation,amount))

# Flexion in radians around the Blender control axes, fitted to this wheel.
const RIM_CURL := {
	"Thumb": Vector3(-.12,1.36,.765), "Index": Vector3(.335,1.28,.805),
	"Middle": Vector3(.17,1.55,.85), "Ring": Vector3(-.085,1.50,.735),
	"Pinky": Vector3(-.12,.665,.95),
}

# GuestModel calls this hook after sampling the body clip. Kir's arms have a
# different length and his jacket and key ring sit outside the trouser seams.
func pocket(arm: Vector3i, side: float) -> void:
	if clip != &"idle":
		return
	var index := 0 if side > 0 else 1
	var shoulder := skeleton.get_bone_global_pose(arm.x).origin
	# The free hand hangs along the seam. The other forearm rests a little
	# further forward, with the thumb above and outside the key ring.
	var wrist_offset := Vector3(.054,-.442,.065) if index == 0 else Vector3(-.009,-.398,.167)
	wrist_offset.y += face_values[2]*(.013 if index == 0 else .027)
	var metres := skeleton.global_basis.get_scale().y
	point_arm(arm,shoulder+wrist_offset/metres,Vector3(side*.30,-.35,-.86))
	var fingers := Vector3(.07,-.98,.12) if index == 0 else Vector3(.13,-.93,.33)
	var across := Vector3(-.11,.20,1) if index == 0 else Vector3(.53,.20,.85)
	set_joint_rotation(arm.z,hand_basis(index,fingers,across))
	var suffix := ".L" if index == 0 else ".R"
	for digit in ["Index","Middle","Ring","Pinky","Thumb"]:
		var flex: Vector3 = RELAXED_CURL[digit]
		curl_digit(digit,suffix,flex)

const RELAXED_CURL := {
	"Index": Vector3(-.10,.06,.04), "Middle": Vector3(-.04,.14,.08),
	"Ring": Vector3(.02,.20,.12), "Pinky": Vector3(.08,.23,.15),
	"Thumb": Vector3(.04,.13,.09),
}

func prepare_driving() -> void:
	driving_player = AnimationPlayer.new()
	driving_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(driving_player)
	driving_player.add_animation_library(&"",CABIN_DIALOGUE)

func look_from_wheel(passenger: Vector3, road: Vector3, cue: StringName, seconds: float, delta: float) -> void:
	if CABIN_DIALOGUE.has_animation(cue):
		if driving_player.assigned_animation != cue:
			driving_player.play(cue,0.0)
		driving_player.seek(clampf(seconds,0.0,driving_player.current_animation_length),true)
	else:
		cabin_focus = Vector2.ZERO
		cabin_chest = Vector3(2,0,0)
		cabin_chin = Vector2.ZERO
		cabin_shoulders = Vector2.ZERO
	# Keep momentum across line changes, including a manual dialogue advance.
	eye_attention = lerpf(eye_attention,cabin_focus.x,1.0-exp(-delta*24.0))
	var next_head := lerpf(head_attention,cabin_focus.y,1.0-exp(-delta*13.0))
	head_attention = move_toward(head_attention,next_head,delta*2.2)
	var follow := 1.0-exp(-delta*10.0)
	seated_chest = seated_chest.lerp(cabin_chest,follow)
	seated_chin = seated_chin.lerp(cabin_chin,follow)
	seated_shoulders = seated_shoulders.lerp(cabin_shoulders,follow)
	# The standing idle has a looping head sweep. Build the seated upper body
	# from the authored dialogue tracks while preserving the animated lower body.
	for name in ["Torso","Spine","Neck","Head","Clavicle.L","Clavicle.R"]:
		var bone := skeleton.find_bone(name)
		skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
	var radians := seated_chest*(PI/180.0)
	turn_in_skeleton("Torso",Basis.from_euler(radians*Vector3(.66,.42,.58)))
	turn_in_skeleton("Spine",Basis.from_euler(radians*Vector3(.34,.58,.42)))
	turn_in_skeleton("Clavicle.L",Basis(Vector3.BACK,deg_to_rad(seated_shoulders.x)))
	turn_in_skeleton("Clavicle.R",Basis(Vector3.BACK,-deg_to_rad(seated_shoulders.y)))
	var passenger_local := skeleton.to_local(passenger)
	var road_local := skeleton.to_local(road)
	var left := skeleton.get_bone_global_pose(skeleton.find_bone("Eye.L")).origin
	var right := skeleton.get_bone_global_pose(skeleton.find_bone("Eye.R")).origin
	var midpoint := (left+right)*.5
	var road_dir := midpoint.direction_to(road_local)
	var seat_dir := midpoint.direction_to(passenger_local)
	var sight := road_dir.slerp(seat_dir,head_attention)
	var neck_yaw := atan2(sight.x,sight.z)-radians.y
	turn_in_skeleton("Neck",Basis(Vector3.UP,.35*neck_yaw))
	sight = sight.rotated(Vector3.UP.cross(sight).normalized(),deg_to_rad(seated_chin.x))
	aim_face(sight,1.0)
	turn_in_skeleton("Head",Basis(sight,deg_to_rad(seated_chin.y)))
	aim_eyes(road_dir.slerp(seat_dir,eye_attention),delta)

func turn_in_skeleton(bone_name: StringName, turn: Basis) -> void:
	var bone := skeleton.find_bone(bone_name)
	set_joint_rotation(bone,turn*skeleton.get_bone_global_pose(bone).basis.orthonormalized())

func aim_face(direction: Vector3, weight: float) -> void:
	var basis := skeleton.get_bone_global_pose(head_bone).basis.orthonormalized()
	var forward := basis*skeleton.get_bone_global_rest(head_bone).basis.inverse()*Vector3.BACK
	var turn := Quaternion(forward.normalized(),direction.normalized())
	set_joint_rotation(head_bone,Basis(Quaternion.IDENTITY.slerp(turn,weight))*basis)

func attend_to(listener: Vector3, cue: String, seconds: float, delta: float) -> void:
	var focus := listener
	if cue == "acted_shirt":
		# A glance at the shirt on the second phrase, then back to the speaker.
		focus.y -= .38*beat_envelope(seconds,Vector4(1.48,1.96,2.28,2.93))
	var eyes := skeleton.get_bone_global_pose(skeleton.find_bone("Eye.L")).origin
	var sight := eyes.direction_to(skeleton.to_local(focus))
	aim_face(sight,.61)
	aim_eyes(sight,delta)

# The iris is painted on the facial surface. Express only the angle still
# missing after the head has turned, with the eye corners held in place.
func aim_eyes(sight: Vector3, delta: float) -> void:
	var head := skeleton.get_bone_global_pose(head_bone).basis.orthonormalized()
	var rest := skeleton.get_bone_global_rest(head_bone).basis.orthonormalized()
	var local := rest * (head.inverse() * sight.normalized())
	var goal := Vector2(atan2(local.x,local.z)/.46,asin(clampf(local.y,-1,1))/.35).limit_length(1.0)
	gaze = gaze.lerp(goal,1.0-exp(-delta*32.0))
	apply_gaze()

func apply_gaze() -> void:
	speech_mesh.set_blend_shape_value(eye_indices[3],maxf(0,gaze.x)*iris_visibility)
	speech_mesh.set_blend_shape_value(eye_indices[4],maxf(0,-gaze.x)*iris_visibility)
	speech_mesh.set_blend_shape_value(eye_indices[5],maxf(0,gaze.y)*iris_visibility)
	speech_mesh.set_blend_shape_value(eye_indices[6],maxf(0,-gaze.y)*iris_visibility)

func start_blink() -> void:
	since_blink = 0.0
	lid_close_time = eye_rng.randf_range(.070,.092)
	lid_open_time = eye_rng.randf_range(.130,.169)
	next_blink = eye_rng.randf_range(2.85,5.4)

func eyelid(time: float) -> float:
	var release := lid_close_time+.050
	return smoothstep(0,lid_close_time,time)*(1.0-smoothstep(release,release+lid_open_time,time))

func animate_eyes(delta: float) -> void:
	since_blink += delta
	next_blink -= delta
	if next_blink <= 0.0:
		start_blink()
	var left := eyelid(since_blink)
	var right := eyelid(since_blink-.007)
	var squint := face_values[2]*.70 + face_values[5]*.42
	speech_mesh.set_blend_shape_value(eye_indices[0],lerpf(squint,1.0,left))
	speech_mesh.set_blend_shape_value(eye_indices[1],lerpf(squint*.91,1.0,right))
	iris_visibility = 1.0-smoothstep(.25,.90,maxf(left,right))
	var widen := maxf(0,face_values[3]*.94-squint)
	speech_mesh.set_blend_shape_value(eye_indices[2],widen*iris_visibility)
	apply_gaze()

func steer(wheel: Node3D) -> void:
	var relative := skeleton.global_transform.affine_inverse() * wheel.global_transform
	for index in arms.size():
		var side := 1.0 if index == 0 else -1.0
		var suffix := ".L" if index == 0 else ".R"
		var radial := Vector3(side*.96, 0, -.28)
		var up_rim := Vector3(-side*.28, 0, -.96)
		var basis := hand_basis(index, relative.basis*(Vector3.UP+.30*radial), relative.basis*up_rim)
		var arm := arms[index]
		var middle := skeleton.find_bone("Middle1"+suffix)
		var offset := skeleton.get_bone_global_rest(arm.z).affine_inverse()*skeleton.get_bone_global_rest(middle).origin
		# Put the knuckles just outside the 159 mm ring. The proximal phalanges
		# cross its far face and the fingertips wrap back towards the driver.
		var knuckle := relative*(radial*.187 + Vector3.UP*.004)
		point_arm(arm, knuckle-basis*offset, Vector3(side*.50,-1,-.26))
		set_joint_rotation(arm.z, basis)
		for finger in RIM_CURL:
			curl_digit(finger,suffix,RIM_CURL[finger])

func dialogue_gesture(cue: String, time: float, point_at: Vector3) -> void:
	var point := cue == "acted_slot"
	var key := cue == "acted_keys"
	var farewell := cue == "acted_goodbye"
	var reply := cue == "acted_shirt"
	var palm_up := cue in ["acted_door","acted_promise","acted_note"]
	if not (point or key or farewell or reply or palm_up or cue == "acted_warm"):
		return
	var timing := Vector4(.16,.76,1.38,2.22)
	match cue:
		"acted_door": timing = Vector4(.11,.47,.82,1.55)
		"acted_promise": timing = Vector4(1.76,2.46,2.91,3.86)
		"acted_note": timing = Vector4(3.29,3.94,4.38,5.16)
		"acted_warm": timing = Vector4(1.54,2.10,2.71,3.58)
		"acted_goodbye": timing = Vector4(2.58,3.10,3.37,4.22)
		"acted_shirt": timing = Vector4(3.48,3.99,4.15,5.10)
	var amount := beat_envelope(time,timing)
	if key:
		amount = smoothstep(2.85,3.76,time)*(1.0-smoothstep(4.12,5.08,time))
	if amount <= 0 and not key:
		return
	var index := 0
	var guide := skeleton.to_local(point_at)
	if reply or (point and guide.x < 0):
		index = 1
	var side := 1.0 if index == 0 else -1.0
	var suffix := ".L" if index == 0 else ".R"
	var arm := arms[index]
	var wrist := skeleton.get_bone_global_pose(arm.z)
	var shoulder := skeleton.get_bone_global_pose(arm.x).origin
	var reach := Vector3(.065,-.21,.29)
	var forward := Vector3(-.08,.35,.94)
	var across := Vector3(-.55,.85,-.15)
	if point:
		forward = shoulder.direction_to(guide)
		reach = forward*.32 + Vector3(side*.06,-.10,0)
		across = Vector3.UP
		rotate_local("Head",Vector3(0,clampf(atan2(forward.x,forward.z),-.64,.64)*amount,0))
	elif key:
		reach = Vector3(-.035,-.24,.35)
		forward = Vector3(-.16,.10,.96)
	elif reply:
		reach = Vector3(-.015,-.355,.19)
		forward = Vector3(.16,-.72,.68)
		across = Vector3(-.40,.46,.82)
	elif farewell:
		reach = Vector3(.11,-.04,.24)
		forward = Vector3(.26,1,.12)
		across = Vector3(-1,.24,.06)
	elif palm_up:
		across = Vector3(.86,.48,0)
		if cue == "acted_door":
			reach = Vector3(.10,-.30,.22)
			across = Vector3(-.92,.29,.12)
		elif cue == "acted_note":
			reach = Vector3(.16,-.17,.21)
			forward = Vector3(.48,.26,.85)
	elif cue == "acted_warm":
		forward = Vector3(-.25,-.14,.96)
		across = Vector3(-.85,.26,-.08)
	var goal := shoulder+reach/skeleton.global_basis.get_scale().y
	if amount > 0:
		var path := wrist.origin.lerp(goal,amount)
		path += Vector3(side*.026,.032,.024)*(4.0*amount*(1.0-amount))/skeleton.global_basis.get_scale().y
		var resting_elbow := skeleton.get_bone_global_pose(arm.y).origin
		var pole := shoulder.direction_to(resting_elbow).lerp(Vector3(side*.62,-1,-.18).normalized(),amount)
		point_arm(arm,path,pole)
		var roll := amount if key else beat_envelope(time-.07,timing)
		set_joint_rotation(arm.z,wrist.basis.orthonormalized().slerp(hand_basis(index,forward,across),roll))
	for finger in ["Index","Middle","Ring","Pinky","Thumb"]:
		var angles := Vector3(.13,.20,.13)
		if (point or key) and finger not in ["Index","Thumb"]:
			angles = Vector3(.54,.76,.51)
		if point and finger == "Index":
			angles = Vector3(-.23,-.10,.04)
		if key and finger == "Index":
			angles = Vector3(.50,.79,.42)
		if key and finger == "Thumb":
			angles = Vector3(.45,.58,.40)
		if key:
			angles = angles.lerp(Vector3(.10,.13,.09),smoothstep(3.90,4.16,time))
		curl_digit(finger,suffix,angles,1.0 if key else amount)
	if key:
		oppose_thumb(1.0-smoothstep(3.90,4.16,time))
		rotate_local("Head",Vector3(.14,0,0)*amount)

# The distal lengths are in armature space. The chain is scaled by the skin.
func pad_position(finger: String) -> Vector3:
	var distal := skeleton.get_bone_global_pose(skeleton.find_bone(finger+"3.L"))
	return distal*(Vector3.UP*(.060 if finger=="Thumb" else .058))

func oppose_thumb(amount: float) -> void:
	var bone := skeleton.find_bone("Thumb1.L")
	var base := skeleton.get_bone_global_pose(bone)
	var pad := pad_position("Thumb")
	var other := pad_position("Index")
	var target := other + other.direction_to(pad)*(.010/skeleton.global_basis.get_scale().y)
	var turn := Quaternion(base.origin.direction_to(pad),base.origin.direction_to(target))
	var blend := amount*minf(1.0,.72/maxf(.001,turn.get_angle()))
	set_joint_rotation(bone,Basis(Quaternion.IDENTITY.slerp(turn,blend))*base.basis.orthonormalized())

func key_contact() -> Vector3:
	return skeleton.to_global(pad_position("Thumb").lerp(pad_position("Index"),.5))

static func replace_on(guest: PartyGuest) -> GuestModel:
	var rig = load("res://scripts/models/kir_story_model.gd").new()
	var model := GuestModel.load_model("res://assets/story/kir/Kir.glb")
	if model == null:
		rig.free()
		return null
	rig.add_child(model)
	rig.skeleton = model.find_children("*","Skeleton3D",true,false)[0]
	rig.animator = model.find_children("*","AnimationPlayer",true,false)[0]
	rig.psx = true
	var flex_axes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/kir/finger_axes.json"))
	for name in flex_axes:
		var xyz: Array = flex_axes[name]
		rig.axes[name] = Vector3(xyz[0],xyz[1],xyz[2]).normalized()
	rig.head_bone = rig.skeleton.find_bone("Head")
	rig.eye_rng.seed = 702941
	for part in model.find_children("*","MeshInstance3D",true,false):
		if part.find_blend_shape_by_name("SpeechOpen") >= 0:
			rig.speech_mesh = part
			for shape in EXPRESSIONS:
				rig.expression_indices.append(part.find_blend_shape_by_name(shape))
			for shape in EYE_SHAPES:
				rig.eye_indices.append(part.find_blend_shape_by_name(shape))
	for side in ["Left","Right"]:
		rig.arms.append(Vector3i(skeleton_bone(rig,"Arm",side),skeleton_bone(rig,"ForeArm",side),skeleton_bone(rig,"Hand",side)))
	model.rotation.y = PI
	rig.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name in ["idle","walk","run"]:
		rig.animator.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	if is_instance_valid(guest.imported_model):
		guest.remove_child(guest.imported_model)
		guest.imported_model.queue_free()
	guest.add_child(rig)
	if is_instance_valid(guest.figure):
		guest.figure.hide()
	guest.imported_model = rig
	return rig

static func skeleton_bone(rig: GuestModel, part: String, side: String) -> int:
	return rig.skeleton.find_bone(side+part)

# Each beat uses seconds in the recorded line. The four times mark onset,
# arrival, release and recovery. Strengths are smile, brow lift/knit and smirk.
const FACE_BEATS := {
	"acted_playlist": [[Vector4(.20,.62,.91,1.47),Vector3(.20,.38,.16)], [Vector4(1.67,2.13,2.48,2.96),Vector3(.42,.08,.20)]],
	"acted_lucky": [[Vector4(1.27,1.95,2.22,3.37),Vector3(.35,.16,.08)]],
	"acted_exit": [[Vector4(-.18,.28,.68,1.49),Vector3(.40,.04,.13)]],
	"acted_maya": [[Vector4(.71,1.56,2.78,4.26),Vector3(0,-.32,0)]],
	"acted_food": [[Vector4(.13,.60,1.52,2.27),Vector3(.02,.46,.05)], [Vector4(3.01,3.58,4.37,5.16),Vector3(0,-.26,0)]],
	"acted_chew": [[Vector4(.54,1.31,1.96,2.85),Vector3(0,-.23,0)]],
	"acted_heard": [[Vector4(.72,1.12,1.28,1.85),Vector3(.04,.22,0)], [Vector4(4.68,5.69,6.83,7.98),Vector3(.23,.10,.02)]],
	"acted_door": [[Vector4(.30,.83,1.18,1.77),Vector3(.13,.32,.05)], [Vector4(2.14,2.91,3.43,4.54),Vector3(.41,.04,.16)]],
	"acted_waiting": [[Vector4(.40,.99,1.55,2.43),Vector3(.06,.24,0)]],
	"acted_slot": [[Vector4(.26,.70,1.03,1.78),Vector3(.12,.30,.04)]],
	"acted_name": [[Vector4(.70,1.37,1.68,2.45),Vector3(.24,.18,.13)]],
	"acted_promise": [[Vector4(.23,.90,1.34,1.96),Vector3(.21,.22,.12)], [Vector4(4.74,5.37,5.82,6.41),Vector3(.44,.13,.18)]],
	"acted_when": [[Vector4(.41,.90,1.48,2.37),Vector3(.16,.24,0)]],
	"acted_tonight": [[Vector4(.05,.42,.68,1.24),Vector3(.10,.33,.04)]],
	"acted_keys": [[Vector4(.19,.57,.80,1.44),Vector3(.10,.20,.04)]],
	"acted_shirt": [[Vector4(1.69,2.21,2.45,3.05),Vector3(.12,.19,.04)], [Vector4(3.19,3.84,4.10,5.12),Vector3(.54,.08,.12)]],
	"acted_warm": [[Vector4(-.22,.26,.61,1.35),Vector3(.39,.12,.08)], [Vector4(2.03,2.54,2.83,3.39),Vector3(.15,.22,.01)]],
	"acted_note": [[Vector4(3.78,4.72,5.55,6.42),Vector3(.36,.16,.12)]],
	"acted_led": [[Vector4(.53,1.04,1.32,1.88),Vector3(.37,.15,.08)]],
	"acted_goodbye": [[Vector4(-.12,.45,.99,1.66),Vector3(.45,.18,.12)], [Vector4(2.85,3.28,3.74,4.40),Vector3(.27,.05,.03)]],
}

static func beat_envelope(seconds: float, times: Vector4) -> float:
	return smoothstep(times.x,times.y,seconds)*(1.0-smoothstep(times.z,times.w,seconds))

func dialogue_expression(cue: String, seconds: float) -> void:
	var accent: float = BLINK_BEATS.get(cue,INF)
	if cue == eye_cue and previous_voice_time < accent and seconds >= accent and seconds-previous_voice_time < .25 and since_blink > 1.25:
		start_blink()
	eye_cue = cue
	previous_voice_time = seconds
	face_goal.fill(0.0)
	for event in FACE_BEATS.get(cue,[]):
		var times: Vector4 = event[0]
		var mood: Vector3 = event[1]
		var smile := beat_envelope(seconds,times)
		var brow := beat_envelope(seconds+.12,times)
		face_goal[0] += (mood.x+.28*mood.z)*smile
		face_goal[1] += (mood.x-.52*mood.z)*beat_envelope(seconds-.07,times)
		face_goal[2] += mood.x*.68*beat_envelope(seconds-.11,times)
		face_goal[3] += (maxf(0,mood.y)+mood.z)*brow
		face_goal[4] += maxf(0,mood.y)*.73*brow
		face_goal[5] += maxf(0,-mood.y)*brow

func pose(delta: float, walking: bool, pace: float, dance: bool, beat: float) -> void:
	super.pose(delta,walking,pace,dance,beat)
	var low := 0.0
	var high := 0.0
	if speaking and spectrum:
		low = spectrum.get_magnitude_for_frequency_range(150,1000).length()
		high = spectrum.get_magnitude_for_frequency_range(1000,6500).length()
	var energy := low+high
	var target := smoothstep(-49.0,-11.0,linear_to_db(maxf(energy,.00001))) if speaking else 0.0
	lips = move_toward(lips,target,delta*(15.0 if target>lips else 19.0))
	if speech_mesh:
		for i in EXPRESSIONS.size():
			face_values[i] = lerpf(face_values[i], face_goal[i], 1.0-exp(-delta*(8.0 if face_goal[i]>face_values[i] else 5.0)))
			speech_mesh.set_blend_shape_value(expression_indices[i], face_values[i])
		var chuckle := face_values[2]*minf(face_values[0],face_values[1])
		var brightness := high/maxf(.00001,energy)
		var weights := [minf(1.0,lips*.63+chuckle*.16),lips*.70*clampf(brightness*2.6,0,1),lips*(1-clampf(brightness*3,0,1))*.65,(1-lips)*.24 if speaking else 0.0]
		var names := ["SpeechOpen","SpeechWide","SpeechRound","SpeechSeal"]
		for i in names.size():
			speech_mesh.set_blend_shape_value(speech_mesh.find_blend_shape_by_name(names[i]),weights[i])
	rotate_local("Neck",Vector3(-.045*face_values[2],0,(face_values[0]-face_values[1])*.08))
	rotate_local("Jaw",Vector3(.026*lips,0,0))
	if walking:
		gaze = gaze.move_toward(Vector2.ZERO,delta*5.0)
	animate_eyes(delta)
