class_name Player
extends CharacterBody3D

const WALK_SPEED := 1.75
const PHONE_WALK_MULTIPLIER := .85
const RUN_SPEED := 3.30
## Extra run speed while an energy drink is active.
const ENERGY_RUN_MULTIPLIER := 1.15
const GRAVITY := 13.0
## High enough (~1.1 m) to climb onto the delivery truck bed.
const JUMP_VELOCITY := 5.3
## Highest ledge the player steps onto automatically (metres).
const STEP_HEIGHT := .16
const ACCELERATION := 10.0
const DECELERATION := 14.0
const WALK_STRIDE := .57
const RUN_STRIDE := .75

## Render layers of the first-person body's arms: an action hides the arm its
## viewmodel hand replaces, the rest of the body stays in view.
const RIGHT_ARM_LAYER := 6
const LEFT_ARM_LAYER := 7

var dj_rig: GuestModel
## Index in dj_rig.arms of the arm on the player's right (the one that drinks and smokes),
## and the sign of its side in skeleton space (the model is turned around).
var smoking_motion := false
var reflected_hands: Dictionary[FPHand, Node3D] = {}
var reflected_fingers: Dictionary[FPHand, Skeleton3D] = {}
## Last grip in skeleton space, used while an action arm returns to locomotion.
var last_view_grip: Dictionary[FPHand, Transform3D] = {}
var view_hand_blend: Dictionary[FPHand, float] = {}
const HAND_BLEND_SECONDS := 0.24
var drink_arm := 1
var arm_side := -1.0
var dj_mouth: Node3D
var avatar: Node3D
var action_grip: Node3D
var action_amount := 0.0
var action_beer := false

var camera: Camera3D
var paused := false
var phone_active := false
var phone_viewmodel: Node3D
var phone_world_prop: Node3D
const PhoneBody := preload("res://scripts/phone/phone_body.gd")
var airborne := false
var pitch := 0.0
var looking := false
var safe_floor := Vector3.ZERO
var has_safe_floor := false
var intoxication := 0.0
var alcohol_motion := 0.0
var collapsed := false
var vomiting := false
var nausea_cooldown := 0.0
var nausea_time := 0.0
var kneel_amount := 0.0
var retch_clock := 0.0
var blackout: ColorRect
var head_bob := 0.0
var energy_boost := 0.0
var camera_rest := Vector3(0,1.64,-.12)
## First-person hands and held items (drawn over the world).
var view_model: FPViewModel
var stage_gestures: Control
## Screen-space drunk / nausea / energy effects.
var screen_fx: ScreenFX
## Additive camera motion driven by hand actions: head tilt (radians),
## position shift (metres) and field-of-view change (degrees).
var action_look := Vector3.ZERO
var action_shift := Vector3.ZERO
var action_fov := 0.0
var mouse_sensitivity := .0025
## Hold U to pee (see PeeStream).
var pee: Node3D

func drink_beer() -> void:
	if pee!=null:
		pee.drink()
	intoxication = minf(1.0,intoxication+.22)
	if intoxication>=.98 and not collapsed:
		fall_over()
	elif intoxication>=.74 and nausea_cooldown<=0:
		nausea_time = 1.2

func fall_over() -> void:
	collapsed = true
	airborne = false
	velocity = Vector3.ZERO
	var overlay := CanvasLayer.new()
	overlay.layer = 40
	add_child(overlay)
	blackout = ColorRect.new()
	blackout.color = Color(0,0,0,0)
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(blackout)
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(camera,"position",Vector3(.21,.22,-.10),.75)
	motion.parallel().tween_property(camera,"rotation",Vector3(-.95,0,.49),.75)
	motion.parallel().tween_property(avatar,"rotation",Vector3(.18,0,-1.35),.75)
	motion.tween_interval(.32)
	motion.tween_callback(func():
		screen_fx.pulse_heave(1.0)
		get_parent().party.events.vomit_burst()
	)
	motion.tween_property(blackout,"color:a",1.0,1.0)
	motion.tween_interval(1.35)
	motion.tween_callback(func():
		camera.position = camera_rest
		camera.rotation = Vector3(pitch,0,0)
		avatar.rotation = Vector3.ZERO
		intoxication = .28
	)
	motion.tween_property(blackout,"color:a",0.0,1.2)
	motion.tween_callback(func():
		collapsed = false
		overlay.queue_free()
	)
var surface_at: Callable
var step_audio: AudioStreamPlayer
var step_distance := .26
const DIRT_STEPS := [preload("res://assets/audio/footsteps/default_dirt_footstep.1.ogg"), preload("res://assets/audio/footsteps/default_dirt_footstep.2.ogg")]
const STEP_SOUNDS := {
	"wood": [preload("res://assets/audio/footsteps/default_wood_footstep.1.ogg"), preload("res://assets/audio/footsteps/default_wood_footstep.2.ogg")],
	"tile": [preload("res://assets/audio/footsteps/default_hard_footstep.1.ogg"), preload("res://assets/audio/footsteps/default_hard_footstep.2.ogg")],
	"rug": DIRT_STEPS,
	"dirt": DIRT_STEPS,
}
var step_index := 0
# Contact times in seconds, measured on the DJ_Game shoe soles in each clip.
const WALK_CONTACTS := Vector2(.32, .87)
const RUN_CONTACTS := Vector2(.29, .66)
var previous_gait_time := 0.0
var gait_clip := &""

func _ready() -> void:
	floor_snap_length = .22
	floor_max_angle = deg_to_rad(48)
	safe_margin = .004
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.16
	capsule.height = 1.67
	collider.shape = capsule
	collider.position.y = 0.835
	add_child(collider)
	camera = Camera3D.new()
	camera.position = camera_rest
	camera.current = true
	camera.fov = 70.0
	camera.near = 0.018
	camera.set_cull_mask_value(3,false)
	add_child(camera)
	view_model = FPViewModel.new(self)
	camera.add_child(view_model)
	screen_fx = ScreenFX.new(self)
	add_child(screen_fx)
	make_body()
	setup_steps()
	pee = preload("res://scripts/fx/pee_stream.gd").new(self)
	add_child(pee)

func look_motion(delta: Vector2) -> void:
	if collapsed:
		return
	rotate_y(-delta.x * mouse_sensitivity)
	pitch = clampf(pitch - delta.y * mouse_sensitivity, -1.46, 1.46)
	camera.rotation.x = pitch + action_look.x

func move_to(eye: Vector3, target: Vector3) -> void:
	if collapsed:
		return
	var direction := (target - eye).normalized()
	rotation.y = atan2(-direction.x, -direction.z)
	global_position = eye - global_basis * camera.position
	pitch = asin(clampf(direction.y, -1.0, 1.0))
	camera.rotation.x = pitch
	velocity = Vector3.ZERO
	has_safe_floor = false
	step_distance = .26

func return_to_floor() -> void:
	global_position = safe_floor + Vector3.UP*.05
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	nausea_cooldown = maxf(0,nausea_cooldown-delta)
	if nausea_time>0:
		nausea_time -= delta
		if nausea_time<=0 and not collapsed:
			vomit()
	if paused and not phone_active:
		velocity = Vector3.ZERO
		gait_clip = &""
		return
	if vomiting and not collapsed:
		camera.rotation = Vector3(pitch+action_look.x,action_look.y,action_look.z)
		camera.position = camera_rest+action_shift
	if collapsed or vomiting:
		gait_clip = &""
		retch_clock += delta
		update_body(delta)
		velocity.y = 0.0 if is_on_floor() else velocity.y-GRAVITY*delta
		move_and_slide()
		return
	var stick := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction := global_transform.basis * Vector3(stick.x, 0.0, -stick.y).limit_length(1.0)
	var running := not phone_active and Input.is_action_pressed("run")
	energy_boost = maxf(0.0,energy_boost-delta)
	var speed := RUN_SPEED if running else WALK_SPEED
	if phone_active:
		speed *= PHONE_WALK_MULTIPLIER
	if running and energy_boost>0.0:
		speed *= ENERGY_RUN_MULTIPLIER
	intoxication = move_toward(intoxication,0.0,delta*.004)
	alcohol_motion += delta
	var sway := sin(alcohol_motion*2.9)*intoxication
	camera.rotation = Vector3(pitch+action_look.x,action_look.y,sway*.046+action_look.z)
	if not airborne:
		direction = direction.rotated(Vector3.UP,sway*.17)
		speed *= 1.0-intoxication*.16
	var desired := direction*speed
	var acceleration := ACCELERATION if direction.length_squared()>.01 else DECELERATION
	velocity.x = move_toward(velocity.x,desired.x,acceleration*delta)
	velocity.z = move_toward(velocity.z,desired.z,acceleration*delta)
	if airborne:
		velocity.y = Input.get_axis("fly_down", "jump") * speed
	else:
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		if not phone_active and is_on_floor() and Input.is_action_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	var horizontal := Vector3(velocity.x,0,velocity.z)*delta
	if is_on_floor() and horizontal.length_squared()>.00001 and test_move(global_transform,horizontal):
		var raised := global_transform
		raised.origin.y += STEP_HEIGHT
		if not test_move(global_transform,Vector3.UP*STEP_HEIGHT) and not test_move(raised,horizontal):
			global_position.y += STEP_HEIGHT
	move_and_slide()
	var pace := Vector2(velocity.x,velocity.z).length()
	if is_on_floor():
		head_bob += delta*pace*5.4
	var bob := Vector3(sin(head_bob*.5)*.007,absf(sin(head_bob))*.013,0) if pace>.15 and is_on_floor() else Vector3.ZERO
	if phone_active:
		bob *= .2
	camera.position = camera.position.lerp(camera_rest+bob+action_shift+Vector3.FORWARD*.105*smoothstep(.35,1.35,-pitch),minf(1,delta*14))
	camera.fov = lerpf(camera.fov,(76.0 if running and pace>2 else 72.0)+action_fov,minf(1,delta*5))
	if is_on_floor() and global_position.y>-.25:
		safe_floor = global_position
		has_safe_floor = true
	update_body(delta)
	update_steps(direction)
func make_body() -> void:
	var templates := {}
	for asset in ["man_2","man_tee","man_jacket","man_jeans","man_boots","man_hair_short"]:
		var loaded := GuestModel.load_model("res://assets/psx/glb/"+asset+".glb")
		if loaded!=null:
			templates[asset] = loaded
	var rig := GuestModel.new()
	var ready := rig.setup_psx(templates,false,2,1.0,1.0,Color("#c99570"),Color("#454b68"),Color("#303645"),false,true)
	for template in templates.values():
		template.free()
	if ready:
		dj_rig = rig
		rig.player_body = true
		avatar = rig
		add_child(avatar)
		avatar.position.z = .075
		rig.make_first_person()
		var skeleton := rig.skeleton
		for index in range(rig.arms.size()):
			var fist := skeleton.get_bone_global_pose(rig.arms[index].z).origin
			if to_local(skeleton.to_global(fist)).x>0.0:
				drink_arm = index
				arm_side = signf(fist.x)
		var limbs := {rig.arms[drink_arm].x: 1<<(RIGHT_ARM_LAYER-1)}
		if rig.arms.size()==2:
			limbs[rig.arms[1-drink_arm].x] = 1<<(LEFT_ARM_LAYER-1)
		rig.split_limbs(limbs)
		dj_mouth = Node3D.new()
		avatar.add_child(dj_mouth)
		action_grip = Node3D.new()
		avatar.add_child(action_grip)
		update_body(0)
		return
	rig.free()
	avatar = PartyGuest.new(5)
	add_child(avatar)
	avatar.position.z = .11
	avatar.name_tag.hide()
	avatar.speech.hide()
	for part in avatar.head.get_children():
		part.layers = 4
	action_grip = Node3D.new()
	avatar.figure.add_child(action_grip)
	update_body(0)

func mouth_anchor() -> Node3D:
	return dj_mouth if is_instance_valid(dj_mouth) else avatar.head

func set_action_pose(amount: float) -> void:
	action_amount = amount
	update_body(0)

func held_item_offset(beer: bool) -> Vector3:
	if is_instance_valid(dj_rig):
		var offset := Vector3(.081,.008,-.032) if beer else Vector3(.067,.006,-.036)
		# Tuned for an arm on the +x side of the skeleton; mirrored for the other one.
		offset.x *= arm_side
		return offset
	return Vector3(-.018,0,-.015) if beer else Vector3(-.012,0,-.017)

func update_body(delta: float) -> void:
	var moving := is_on_floor() and Vector2(velocity.x,velocity.z).length()>.14
	if is_instance_valid(dj_rig):
		update_dj_body(delta,moving)
		update_phone_body()
		return
	avatar.pose(delta,0,moving)
	if update_phone_body():
		return
	avatar.head.rotation.z = 0.0
	if action_amount<=.001:
		action_grip.position = Vector3(.215,.91,-.075)
		return
	var upper: Node3D = avatar.arms[1]
	var lower: Node3D = avatar.elbows[1]
	var shoulder := upper.position
	var idle := Vector3(.215,.91,-.075)
	avatar.head.rotation.x = -.12*action_amount if action_beer else .07*action_amount
	avatar.head.rotation.z = -.045*action_amount
	var tilt := Vector3(1.17*action_amount if action_beer else 0.0,0,-.10*action_amount)
	var mouth: Vector3 = avatar.figure.to_local(avatar.head.to_global(Vector3(.005,-.046,-.090)))
	var contact := Vector3(-.018,.158,-.015) if action_beer else Vector3(-.012,.018,.005)
	mouth -= Basis.from_euler(tilt)*contact
	var wrist := idle.lerp(mouth,action_amount)
	var toward := (wrist-shoulder).normalized()
	var distance := clampf(wrist.distance_to(shoulder),.08,.455)
	const UPPER := .237
	const LOWER := .224
	var along := (UPPER*UPPER-LOWER*LOWER+distance*distance)/(2*distance)
	var outward := Vector3(.72,-1,.28)
	var bend := (outward-toward*outward.dot(toward)).normalized()
	var elbow := shoulder+toward*along+bend*sqrt(maxf(0,UPPER*UPPER-along*along))
	wrist = shoulder+toward*distance
	upper.basis = arm_basis(elbow-shoulder)
	lower.basis = upper.basis.inverse()*arm_basis(wrist-elbow)
	action_grip.position = wrist
	action_grip.rotation = tilt

func update_phone_body() -> bool:
	if not is_instance_valid(phone_world_prop):
		return false
	phone_world_prop.visible = phone_viewmodel.visible
	if not phone_world_prop.visible:
		return false
	PhoneBody.apply(phone_world_prop, phone_body_target(), dj_rig, avatar)
	return true

func phone_body_target() -> Transform3D:
	# Keep the body prop clear of the cheek even when the viewmodel fills the screen.
	return phone_viewmodel.global_transform.translated(global_basis * Vector3(.055, -.12, -.07))

func update_dj_body(delta: float, moving: bool) -> void:
	for hand: Node3D in reflected_hands.values():
		hand.hide()
	dj_rig.pose(delta,moving,Vector2(velocity.x,velocity.z).length()/WALK_SPEED,false,0.0)
	var skeleton: Skeleton3D = dj_rig.skeleton
	if kneel_amount>0:
		dj_rig.kneel(kneel_amount,sin(retch_clock*12))
	else:
		dj_rig.rotate_local("Head",Vector3(-(pitch+action_look.x)*.65,0,0))
	dj_mouth.global_transform = dj_rig.mouth_transform()
	if kneel_amount>.01:
		return
	var arm := dj_rig.arms[drink_arm]
	# Arms follow the idle/walk clip (so they swing in step with the legs), carried a
	# little forward and in, so the hands show at the bottom of the view when looking down.
	for index in range(dj_rig.arms.size()):
		var fist := skeleton.get_bone_global_pose(dj_rig.arms[index].z).origin
		var side := signf(fist.x)
		var lift := .02+.012*sin(head_bob*2.0+index*PI) if moving else .02+.004*sin(Time.get_ticks_msec()*.0017)
		dj_rig.point_arm(dj_rig.arms[index],fist+Vector3(-side*.025,lift,.075),Vector3(side,-.6,-.25))
	if is_instance_valid(stage_gestures):
		stage_gestures.pose(self, delta)
	if view_model != null and (view_model.active or not last_view_grip.is_empty()):
		# During a hand action the body copies the viewmodel hands, so the mirror shows
		# the same motion as the first-person view.
		follow_view_hand(view_model.right,view_model.right_pivot,drink_arm,arm_side,delta)
		if dj_rig.arms.size()==2:
			follow_view_hand(view_model.left,view_model.left_pivot,1-drink_arm,-arm_side,delta)
		action_grip.global_position = skeleton.to_global(skeleton.get_bone_global_pose(arm.z).origin)
		return
	var idle := Vector3(.25*arm_side,1.09,.33) if action_amount > .001 else skeleton.get_bone_global_pose(arm.z).origin
	# Tuned for the +x arm (x mirrored for the other side: roll flips, pitch stays).
	var tilt := Vector3(1.17*action_amount if action_beer else 0.0,0,-.10*action_amount*arm_side)
	var contact := held_item_offset(action_beer)
	contact += Vector3(0,.158,0) if action_beer else Vector3(0,.018,.011)
	var mouth_target := skeleton.to_local(dj_mouth.global_position-avatar.global_basis*Basis.from_euler(tilt)*contact)
	if action_amount>.001:
		dj_rig.point_arm(arm,idle.lerp(mouth_target,action_amount),Vector3(.72*arm_side,-1,-.28))
		var grip_basis := skeleton.global_basis.inverse()*avatar.global_basis*Basis.from_euler(tilt)
		var palm_y := (grip_basis*Vector3(.94*arm_side,.05,-.34)).normalized()
		var wrist := skeleton.get_bone_global_pose(arm.z).basis.orthonormalized()
		# Bend from the animated wrist and preserve its roll around the forearm.
		var bend := Quaternion(wrist.y,palm_y)
		var blend := minf(1.0,deg_to_rad(24.0)/maxf(.001,bend.get_angle()))
		blend *= smoothstep(0.0,.25,action_amount)
		dj_rig.set_joint_rotation(arm.z,Basis(Quaternion.IDENTITY.slerp(bend,blend))*wrist)
	action_grip.global_position = skeleton.to_global(skeleton.get_bone_global_pose(arm.z).origin)
	action_grip.rotation = tilt

func pose_reflected_hand(hand: FPHand, wrist: int, basis: Basis) -> void:
	var reflected_hand: Node3D = reflected_hands.get(hand)
	if reflected_hand == null:
		reflected_hand = FPHand.ARM_MODEL.instantiate()
		reflected_hands[hand] = reflected_hand
		avatar.add_child(reflected_hand)
		reflected_fingers[hand] = reflected_hand.find_children("*","Skeleton3D",true,false)[0]
		for mesh: MeshInstance3D in reflected_hand.find_children("*","MeshInstance3D",true,false):
			mesh.layers = 4
			mesh.visible = mesh.mesh.surface_get_material(0).resource_name == "Skin"
			mesh.extra_cull_margin = 1.0
	reflected_hand.show()
	var body := dj_rig.skeleton
	var origin := body.to_global(body.get_bone_global_pose(wrist).origin)
	reflected_hand.global_transform = Transform3D(basis,origin) * hand.arm.transform
	var fingers := reflected_fingers[hand]
	for i in fingers.get_bone_count():
		fingers.set_bone_pose(i, hand.skeleton.get_bone_pose(i))
	fingers.set_bone_pose_scale(fingers.find_bone("forearm"), Vector3.ONE * .002)
	body.set_bone_pose_scale(wrist, Vector3.ONE * .002)

func reflected_prop_transform(item: Node3D) -> Transform3D:
	for hand: FPHand in reflected_hands:
		var copy := reflected_hands[hand]
		if copy.visible and item.get_parent() == hand.get_parent():
			return copy.global_transform * hand.arm.global_transform.affine_inverse() * item.global_transform
	return Transform3D(item.global_basis,view_to_body(item.global_position))

## World point of the viewmodel moved onto the body: the viewmodel brings items to a
## presentation "mouth" a little below and in front of the real one, so near the
## lips (action_amount) points are shifted by that difference.
func view_to_body(point: Vector3) -> Vector3:
	if not is_instance_valid(dj_mouth) or view_model==null:
		return point
	return point+(dj_mouth.global_position-view_model.mouth.global_position)*clampf(action_amount,0.0,1.0)

## Reaches a body arm to where a viewmodel hand is, with the hand bone aimed along its fingers.
func follow_view_hand(hand: FPHand, pivot: Node3D, index: int, side: float, delta: float) -> void:
	var holding := view_model.active and pivot.is_visible_in_tree()
	if not holding and not last_view_grip.has(hand):
		return
	var skeleton: Skeleton3D = dj_rig.skeleton
	var arm := dj_rig.arms[index]
	var blend := move_toward(float(view_hand_blend.get(hand, 0.0)), float(holding), delta / HAND_BLEND_SECONDS)
	if not holding and blend <= 0.0:
		view_hand_blend.erase(hand)
		last_view_grip.erase(hand)
		return
	view_hand_blend[hand] = blend
	var grip: Transform3D
	if holding:
		grip = skeleton.global_transform.affine_inverse() * view_grip_target(hand, pivot)
		last_view_grip[hand] = grip
	else:
		grip = last_view_grip[hand]
	var weight := smoothstep(0.0, 1.0, blend)
	var idle := skeleton.get_bone_global_pose(arm.z)
	var elbow_pole := Vector3(.72 * side, -1, -.28).normalized()
	if smoking_motion and hand == view_model.left:
		# Bring the lighter up in front of the chest with the elbow out.
		elbow_pole = Vector3(side, -.55, .35).normalized()
	if weight < 1.0:
		var shoulder := skeleton.get_bone_global_pose(arm.x).origin
		var elbow := skeleton.get_bone_global_pose(arm.y).origin
		var idle_pole := (elbow - shoulder).slide((idle.origin - shoulder).normalized()).normalized()
		elbow_pole = idle_pole.lerp(elbow_pole, weight)
	dj_rig.point_arm(arm, idle.origin.lerp(grip.origin, weight), elbow_pole)
	var current := skeleton.get_bone_global_pose(arm.z).basis.orthonormalized()
	var turn := Quaternion(current.y, -grip.basis.z.normalized())
	dj_rig.set_joint_rotation(arm.z, Basis(Quaternion.IDENTITY.slerp(turn, weight)) * current)
	if holding:
		pose_reflected_hand(hand, arm.z, (skeleton.global_basis * grip.basis).orthonormalized())

func view_grip_target(hand: FPHand, pivot: Node3D) -> Transform3D:
	var wrist := view_to_body(hand.global_position)
	var grip_basis := hand.global_basis.orthonormalized()
	if smoking_motion:
		var socket := dj_mouth.global_transform.orthonormalized()
		var grip_position := socket.inverse() * wrist
		# Keep the cupping hand clear of the face. At filter contact the
		# authored grip itself determines how far the right wrist sits out.
		var near_face := (1.0-smoothstep(.115,.245,absf(grip_position.x))) * (1.0-smoothstep(.065,.15,absf(grip_position.y)))
		grip_position.z = lerpf(grip_position.z,minf(grip_position.z,-.042),near_face)
		if hand == view_model.right:
			var filter_in_hand := hand.to_local(pivot.to_global(PartyConsumables.CIG_IN_HAND))
			var view_filter := hand.to_global(filter_in_hand)
			var lip_target := view_model.mouth.to_global(PartyConsumables.LIP_VIEW_OFFSET)
			var contact := 1.0-smoothstep(.012,.19,view_filter.distance_to(lip_target))
			var item_basis := Basis.from_euler(PartyConsumables.LIPS_TURN)
			var socket_grip := item_basis * Basis.from_euler(PartyConsumables.CIG_HAND_TURN).inverse()
			grip_basis = grip_basis.slerp(socket.basis * socket_grip, contact)
			var contact_wrist := item_basis * PartyConsumables.FILTER_SEAT - socket_grip * filter_in_hand
			grip_position = grip_position.lerp(contact_wrist, contact)
		wrist = socket * grip_position
	return Transform3D(grip_basis, wrist)

func vomit() -> void:
	if vomiting or collapsed or intoxication<.65 or nausea_cooldown>0:
		return
	var party = get_parent().party
	if party.hands_busy():
		nausea_time = .4
		return
	party.consumables.drop_cigarette()
	vomiting = true
	nausea_time = 0
	nausea_cooldown = 35.0
	velocity = Vector3.ZERO
	GameEvents.notify(tr("Тошнит…"))
	retch_clock = 0.0
	screen_fx.nausea_target = 1.0
	# Bend over: head goes down toward the floor in front of the feet.
	var bend := -.82-pitch
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self,"kneel_amount",1.0,.7)
	motion.parallel().tween_property(self,"action_look",Vector3(bend,0,.05),.7)
	motion.parallel().tween_property(self,"action_shift",Vector3(0,-.66,-.05),.7)
	motion.tween_interval(.2)
	# A dry heave, then the real ones.
	retch(motion,.45,false,bend)
	motion.tween_interval(.35)
	retch(motion,1.0,true,bend)
	motion.tween_interval(.55)
	retch(motion,.7,true,bend)
	motion.tween_interval(.6)
	motion.tween_callback(func(): screen_fx.nausea_target = .25)
	motion.tween_property(self,"kneel_amount",0.0,.9)
	motion.parallel().tween_property(self,"action_look",Vector3.ZERO,.9)
	motion.parallel().tween_property(self,"action_shift",Vector3.ZERO,.9)
	motion.tween_callback(func():
		vomiting = false
		screen_fx.nausea_target = 0.0
		intoxication = maxf(.35,intoxication-.14)
	)

## One lurch of the body; `burst` also brings it up.
func retch(motion: Tween, strength: float, burst: bool, bend: float) -> void:
	var events = get_parent().party.events
	motion.tween_callback(func():
		screen_fx.pulse_heave(strength)
		if burst:
			events.vomit_burst()
		else:
			events.retching.global_position = mouth_anchor().global_position
			events.retching.stream = FPSounds.get_sound("heave")
			events.retching.play()
	)
	motion.tween_property(self,"action_look",Vector3(bend-.16*strength,0,.05-.04*strength),.12).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(self,"action_shift",Vector3(0,-.70-.05*strength,-.05-.07*strength),.12)
	motion.tween_property(self,"action_look",Vector3(bend,0,.05),.45)
	motion.parallel().tween_property(self,"action_shift",Vector3(0,-.66,-.05),.45)

func arm_basis(direction: Vector3) -> Basis:
	var up := -direction.normalized()
	var side := Vector3.RIGHT
	if absf(up.dot(side))>.95:
		side = Vector3.FORWARD
	var forward := side.cross(up).normalized()
	return Basis(up.cross(forward).normalized(),up,forward)

func setup_steps() -> void:
	step_audio = AudioStreamPlayer.new()
	add_child(step_audio)

func update_steps(direction: Vector3) -> void:
	var dx := get_position_delta()
	if airborne or not is_on_floor() or direction.length_squared()<.01 or Vector2(dx.x,dx.z).length_squared()<.000001:
		gait_clip = &""
		return
	if is_instance_valid(dj_rig):
		var clip := dj_rig.clip
		if clip != &"walk" and clip != &"run":
			gait_clip = &""
			return
		var animator := dj_rig.animator
		var gait_time := animator.current_animation_position
		if gait_clip != clip:
			gait_clip = clip
			previous_gait_time = gait_time
			return
		var cycle := animator.current_animation_length
		var advance := fposmod(gait_time - previous_gait_time, cycle)
		previous_gait_time = gait_time
		var contacts := RUN_CONTACTS if clip == &"run" else WALK_CONTACTS
		# Measure from the markers around the loop to handle the animation wrap.
		if fposmod(gait_time - contacts.x, cycle) >= advance and fposmod(gait_time - contacts.y, cycle) >= advance:
			return
	else:
		step_distance += Vector2(dx.x,dx.z).length()
		if step_distance < WALK_STRIDE:
			return
		step_distance -= WALK_STRIDE
	var surface := str(surface_at.call(global_position)) if surface_at.is_valid() else "wood"
	step_audio.stream = STEP_SOUNDS.get(surface,STEP_SOUNDS["wood"])[step_index%2]
	step_audio.volume_db = -13.0 if surface == "rug" else -10.0
	step_audio.pitch_scale = (.88 if surface == "rug" else 1.0)+float(step_index%5-2)*.035
	step_audio.play()
	step_index += 1

