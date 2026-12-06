extends Node3D
const KirPerformer = preload("res://scripts/models/kir_story_model.gd")
## Interior set built in car space. The street remains the playable city.

var world: NightWorld
var driver: PartyGuest
var passenger: GuestModel
var car: Node3D
var wheel: Node3D
var speed_display: Label3D
var phone := Node3D.new()
var phone_amount := 0.0
var road_steering := 0.0
const PhoneUI = preload("res://scripts/phone/arrival_phone_ui.gd")
const PhoneModel = preload("res://scripts/phone/radion_phone_model.gd")
const TapHand = preload("res://scripts/phone/arrival_tap_hand.gd")
var phone_ui: PhoneUI
var tap_hand: TapHand
var holding_hand: FPHand
var cabin_light: OmniLight3D
var screen_light: OmniLight3D
var phone_press := 0.0
var doors: Array[Node3D] = []
const EYE := Vector3(-.43,1.36,-.33)

func build(night_world: NightWorld, pickup: Node3D) -> void:
	world = night_world
	car = pickup
	wheel = car.get_node("SteeringColumn/SteeringWheel")
	speed_display = car.get_node("Speed")
	doors.assign([car.get_node("PassengerDoor"), car.get_node("DriverDoor")])
	build_phone()
	driver = PartyGuest.new(12,null,world.home.party.psx_assets)
	car.add_child(driver)
	KirPerformer.replace_on(driver)
	driver.imported_model.prepare_driving()
	driver.imported_model.connect_voice(world.home.night_game.intro.voice)
	driver.imported_model.connect_voice(world.home.night_game.intro.wake_voice)
	driver.position = Vector3(.42,-.26,-.27)
	driver.rotation.y = PI
	driver.name_tag.hide()
	passenger = GuestModel.new()
	if passenger.setup_psx(world.home.party.psx_assets,false,2,1.0,1.0,Color("#c99570"),Color("#454b68"),Color("#303645"),false,true):
		add_child(passenger)
		passenger.position = Vector3(EYE.x,-.27,-.32)
		passenger.rotation.y = PI
		passenger.player_body = true
		passenger.hide() # The seated skeleton drives both close-up wrists.
		holding_hand = FPHand.new(true)
		phone.add_child(holding_hand)
		TapHand.prepare_mesh(holding_hand)
		holding_hand.position = Vector3(-.092, -.067, -.019)
		holding_hand.basis = Basis.from_scale(Vector3(-1,1,1)) * Basis(Vector3.FORWARD,.60) * Basis(Vector3.UP,PI/2)
		var sleeve := holding_hand.basis.inverse() * Vector3(-.53, -.75, .38).normalized()
		holding_hand.wrist_bend = Basis(Quaternion(Vector3.BACK, sleeve.normalized())).get_euler()
		var thumb := Vector3(-.55, .28, -.79).normalized()
		var thumb_back := Vector3.LEFT.slide(thumb).normalized()
		holding_hand.fitted["cradle"] = {
			"index": [.00, .14, .80], "middle": [.03, .19, .72],
			"ring": [.02, .16, .78], "pinky": [.03, .24, .75],
			"thumb": [.0, .22, .28], "thumb_frame": Basis(thumb_back, (-thumb).cross(thumb_back), -thumb),
			"spread": {"index": .09, "pinky": -.10},
		}
		holding_hand.set_pose("cradle")
		tap_hand = TapHand.new()
		add_child(tap_hand)
	else:
		passenger.free()
		passenger = null
	cabin_light = OmniLight3D.new()
	car.add_child(cabin_light)
	cabin_light.position = Vector3(-.05,1.49,-.06)
	cabin_light.light_color = Color("#ffc695")
	cabin_light.omni_range = 2.4
	screen_light = OmniLight3D.new()
	phone.add_child(screen_light)
	screen_light.position = Vector3(0,0,.10)
	screen_light.light_color = Color("#a6cdff")
	screen_light.omni_range = .43
	screen_light.light_energy = .18

func set_exit_doors(passenger_open: float, driver_open: float) -> void:
	doors[0].rotation.y = passenger_open*1.28
	doors[1].rotation.y = -driver_open*1.28

func reach_exit_handle(amount: float) -> void:
	if passenger == null:
		return
	passenger.visible = amount > .001
	if not passenger.visible:
		return
	passenger.pose(0.0,false,1.0,false,0.0)
	sit(passenger)
	var arm := passenger.arms[0]
	var handle := passenger.skeleton.to_local(doors[0].to_global(Vector3(.106,.915,-1.043)))
	passenger.point_arm(arm,Vector3(.23,.71,.22).lerp(handle,amount),Vector3.RIGHT+Vector3.DOWN)

func build_phone() -> void:
	add_child(phone)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360,720)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	phone.add_child(viewport)
	phone_ui = PhoneUI.new()
	viewport.add_child(phone_ui)
	PhoneModel.build(phone,viewport.get_texture())
	phone.hide()

func sit(rig: GuestModel) -> void:
	for side in ["Left","Right"]:
		rig.rotate_local(side+"UpLeg",Vector3(-1.20,0,0))
		rig.rotate_local(side+"Leg",Vector3(1.52,0,0))

func update_pose(delta: float, clock: float, phone_view: PhoneUI.Page, played: float, tap: Vector2, reach: float, touch: float, talking: bool, driving_cue: StringName = &"", delivery_time := 0.0) -> void:
	wheel.rotation.y = road_steering + sin(clock*.81)*.012
	cabin_light.light_energy = .58 + .18*pow(maxf(0,sin(clock*1.20)),4)
	var rig := driver.imported_model as KirPerformer
	if rig != null:
		# Reset to the same seated base on every frame before applying IK.
		rig.speaking = talking
		rig.pose(delta,false,1.0,false,0.0)
		sit(rig)
		rig.look_from_wheel(car.to_global(EYE),car.to_global(Vector3(.42,1.46,18)),driving_cue,delivery_time,delta)
		rig.steer(wheel)
	var raise_phone := phone_view != PhoneUI.Page.OFF
	phone_amount = move_toward(phone_amount,1.0 if raise_phone else 0.0,delta*(1.02 if raise_phone else 1.42))
	if raise_phone:
		phone_ui.show_page(phone_view,played,tap,touch,delta)
	var ease := smoothstep(0,1,phone_amount)
	phone.visible = phone_amount>.08
	phone.position = Vector3(-.62,.72,.05).lerp(Vector3(-.49,1.105,.225),ease)
	phone.position.y += sin(clock*2.5)*.003
	phone.rotation = Vector3(-.08,PI-.035,.024)
	var facing := phone.global_transform.looking_at(to_global(EYE+Vector3(.015,-.055,.045)),global_basis.y,true)
	phone.global_basis = phone.global_basis.slerp(facing.basis,ease).orthonormalized()
	phone_press = move_toward(phone_press,touch,delta*7.0)
	if passenger != null:
		tap_hand.visible = phone.visible
		if not phone.visible:
			return
		passenger.pose(0.0,false,1.0,false,0.0)
		sit(passenger)
		var arm := passenger.arms[0]
		passenger.point_arm(arm, passenger.skeleton.to_local(holding_hand.global_position), Vector3(.36,-1.42,-.24))
		var wrist := passenger.skeleton.to_global(passenger.skeleton.get_bone_global_pose(arm.z).origin)
		phone.global_position = wrist - phone.global_basis * holding_hand.position
		var aligned := phone.global_transform.looking_at(to_global(EYE + Vector3(.015,-.055,.045)), global_basis.y, true)
		phone.global_basis = phone.global_basis.slerp(aligned.basis, ease * .94).orthonormalized()
		phone.rotate_object_local(Vector3.RIGHT, -.033 * phone_press)
		phone.global_position = wrist - phone.global_basis * holding_hand.position
		var target := Vector3((tap.x / PhoneUI.WIDTH - .5) * PhoneModel.DISPLAY.x,
				(.5 - tap.y / PhoneUI.HEIGHT) * PhoneModel.DISPLAY.y, PhoneModel.SCREEN_Z)
		tap_hand.place(passenger, phone, target, to_global(Vector3(-.72,.54,-.08)), reach, touch)
