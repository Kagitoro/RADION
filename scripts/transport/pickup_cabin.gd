extends Node3D

const PAINT := Color("#d8d4c8")
const TRIM := Color("#44484a")
const RUBBER := Color("#262930")
const SEAT = preload("res://assets/city/cabin/bucket_seat.glb")
const DASH = preload("res://assets/city/cabin/utility_fascia.glb")
const STEERING = preload("res://assets/city/cabin/steering_wheel.glb")
const CONSOLE = preload("res://assets/city/cabin/floor_console.glb")
const DOOR_CARD = preload("res://assets/city/cabin/door_card.glb")
const EYES := [
	Vector3(.40,1.69,.38), Vector3(-.40,1.69,.38),
	Vector3(-.40,1.70,-.23), Vector3(.40,1.70,-.23),
]
var view := Camera3D.new()
var wheel := Node3D.new()
var gas_pedal := Node3D.new()
var brake_pedal := Node3D.new()
var speed_label := Label3D.new()
var finishes := {}
var yaw := 0.0
var pitch := -.045

func build(model: Node3D) -> void:
	for old_name in ["flatbed-truck_1", "flatbed-truck_2"]:
		var panel := model.find_child(old_name,true,false) as Node3D
		if panel != null:
			panel.hide()
	var floor_mesh := block(self,Vector3(0,.89,.32),Vector3(1.52,.08,1.47),RUBBER)
	floor_mesh.name = "CabinFloor"
	block(self,Vector3(0,1.11,-.46),Vector3(1.67,.47,.09),PAINT)
	block(self,Vector3(0,1.96,-.44),Vector3(1.63,.11,.11),PAINT)
	block(self,Vector3(0,1.96,1.10),Vector3(1.6,.11,.10),PAINT)
	block(self,Vector3(0,1.34,1.28),Vector3(1.62,.085,.125),PAINT)
	block(self,Vector3(0,1.015,1.22),Vector3(1.64,.58,.11),PAINT)
	block(self,Vector3(0,.73,1.24),Vector3(1.63,.15,.12),TRIM)
	for side in [-1.0,1.0]:
		var x: float = side * .78
		block(self,Vector3(side*.80,.881,.33),Vector3(.11,.33,1.65),PAINT)
		block(self,Vector3(x,1.195,.34),Vector3(.11,.32,1.58),PAINT)
		block(self,Vector3(x,1.95,.32),Vector3(.11,.105,1.60),PAINT)
		block(self,Vector3(x,1.60,-.43),Vector3(.11,.77,.11),PAINT)
		block(self,Vector3(x,1.60,.07),Vector3(.09,.77,.10),PAINT)
		beam(Vector3(x,1.34,1.28),Vector3(x,1.96,1.10),.09,PAINT)
		for handle_z in [-.30,.22]:
			block(self,Vector3(side*.85,1.26,handle_z),Vector3(.033,.034,.125),RUBBER)
		block(self,Vector3(side*.853,1.153,.073),Vector3(.012,.37,.017),TRIM)
		block(self,Vector3(side*.855,.98,.34),Vector3(.013,.067,1.43),TRIM)
		trim_piece(DOOR_CARD,Vector3(side*.72,1.163,.58),Vector3(side,.87,1.08))
		trim_piece(DOOR_CARD,Vector3(side*.72,1.163,-.193),Vector3(side,.87,.54))
		pane(Vector3(x,1.65,.53),Vector2(.85,.55),Vector3(0,PI/2,0))
		pane(Vector3(x,1.65,-.18),Vector2(.40,.55),Vector3(0,PI/2,0))
	pane(Vector3(0,1.65,1.19),Vector2(1.49,.65),Vector3(-.282,0,0))
	pane(Vector3(0,1.65,-.44),Vector2(1.48,.57),Vector3.ZERO)
	detail_dashboard()
	block(self,Vector3(0,1.978,.31),Vector3(1.54,.032,1.49),Color("#787775"))
	block(self,Vector3(0,1.916,1.065),Vector3(.028,.098,.04),RUBBER)
	block(self,Vector3(0,1.86,1.05),Vector3(.243,.071,.04),RUBBER)
	block(self,Vector3(0,1.86,1.026),Vector3(.219,.05,.008),Color("#8c989e"))
	for index in EYES.size():
		var seat: Vector3 = EYES[index]
		var depth := 1.02 if index < 2 else .76
		trim_piece(SEAT,Vector3(seat.x,1.023,seat.z+.036),Vector3(1.04,.90,depth))
		block(self,Vector3(seat.x-signf(seat.x)*.287,1.114,seat.z-.082),Vector3(.033,.061,.043),Color("#93574c"))
	add_child(wheel)
	wheel.position = Vector3(.40,1.365,.76)
	wheel.add_child(STEERING.instantiate())
	for side in [-1.0,1.0]:
		beam(Vector3(side*.80,1.41,.96),Vector3(side*.965,1.54,.96),.037,TRIM)
		block(self,Vector3(side*.992,1.57,.96),Vector3(.129,.181,.067),RUBBER)
		block(self,Vector3(side*.992,1.57,.921),Vector3(.109,.157,.012),Color("#83929a"))
	add_child(speed_label)
	speed_label.position = Vector3(.386,1.389,.826)
	speed_label.rotation.y = PI
	speed_label.pixel_size = .00054
	speed_label.font_size = 34
	speed_label.outline_size = 0
	speed_label.modulate = Color("#ecce98")
	add_child(view)
	view.fov = 78.0
	view.near = .026
	view.set_disable_scale(true)
	view.set_cull_mask_value(3,false)
	var dash_light := OmniLight3D.new()
	dash_light.position = Vector3(0,1.73,.81)
	dash_light.light_color = Color("#b8ceec")
	dash_light.light_energy = .46
	dash_light.omni_range = 1.6
	add_child(dash_light)
	var footwell_light := OmniLight3D.new()
	footwell_light.position = Vector3(.43,1.12,.67)
	footwell_light.light_color = Color("#adb9c9")
	footwell_light.light_energy = .32
	footwell_light.omni_range = .61
	add_child(footwell_light)

func detail_dashboard() -> void:
	trim_piece(DASH,Vector3(0,1.29,.913),Vector3(1,1,1))
	trim_piece(CONSOLE,Vector3(0,1.04,.46),Vector3.ONE)
	block(self,Vector3(.40,1.337,.856),Vector3(.083,.075,.185),RUBBER)
	build_pedal(gas_pedal,Vector3(.247,1.131,.877),Vector2(.054,.119))
	build_pedal(brake_pedal,Vector3(.411,1.137,.865),Vector2(.092,.08))
	block(self,Vector3(.43,.940,.796),Vector3(.51,.014,.439),Color("#20262d"))

func build_pedal(pedal: Node3D, mount: Vector3, size: Vector2) -> void:
	add_child(pedal)
	pedal.position = mount
	pedal.rotation.x = -.24
	block(pedal,Vector3(0,-.042,0),Vector3(.026,.112,.023),Color("#717780"))
	block(pedal,Vector3(0,-.103,-.021),Vector3(size.x,size.y,.032),RUBBER)
	for rib in range(4):
		block(pedal,Vector3(0,-.103+size.y*(float(rib)/4-.36),-.039),Vector3(size.x*.84,.008,.008),Color("#646c75"))

func trim_piece(scene: PackedScene, at: Vector3, size: Vector3) -> void:
	var piece := scene.instantiate() as Node3D
	piece.position = at
	piece.scale = size
	add_child(piece)

func finish(tint: Color) -> StandardMaterial3D:
	if finishes.has(tint):
		return finishes[tint]
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = .84
	finishes[tint] = material
	return material

func block(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	node.mesh = shape
	node.material_override = finish(tint)
	node.position = at
	parent.add_child(node)
	return node

func beam(start: Vector3, end: Vector3, width: float, tint: Color) -> void:
	var node := block(self,(start+end)/2,Vector3(width,width,start.distance_to(end)),tint)
	node.basis = Basis.looking_at(end-start,Vector3.FORWARD)

func pane(at: Vector3, size: Vector2, angles: Vector3) -> void:
	var shape := QuadMesh.new()
	shape.size = size
	var glass := MeshInstance3D.new()
	glass.mesh = shape
	var material := finish(Color(.49,.74,.78,.035))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = material
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = at
	glass.rotation = angles
	add_child(glass)

func look_at_seat(seat: int) -> void:
	yaw = 0.0
	pitch = -.045
	view.position = EYES[seat]
	view.rotation = Vector3(pitch,PI,0)
	view.make_current()

func look_motion(seat: int, motion: Vector2, sensitivity: float) -> void:
	var yaw_limit := 1.90 if seat == 0 else 2.36
	yaw = clampf(yaw-motion.x*sensitivity,-yaw_limit,yaw_limit)
	pitch = clampf(pitch-motion.y*sensitivity,-.96,.78)
	view.rotation = Vector3(pitch,PI+yaw,0)

func animate(speed: float, steering: float, delta: float) -> void:
	wheel.rotation.z = lerpf(wheel.rotation.z,-steering*1.17,1.0-exp(-delta*13.0))
	speed_label.text = "%02d" % roundi(absf(speed)*3.6)

func animate_pedals(gas: float, brake: float, delta: float) -> void:
	var blend := 1.0-exp(-delta*17.0)
	gas_pedal.rotation.x = lerpf(gas_pedal.rotation.x,-.24-.32*gas,blend)
	brake_pedal.rotation.x = lerpf(brake_pedal.rotation.x,-.24-.28*brake,blend)
