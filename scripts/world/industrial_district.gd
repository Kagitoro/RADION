extends Node3D
## South freight district. All geometry and collision are built identically on every peer.

const BOUNDS := Rect2(-77.0, 34.0, 45.0, 62.0)
const ROAD_X := -55.3
const PLAN_PATH := "res://assets/city/industrial_plan.tres"
const STEEL := Color("#3d4852")
const TRIM := Color("#69737a")
const CONCRETE := Color("#777780")
const MARKING := Color("#c3a46b")
const GLASS := Color("#394d58")
const WARM := Color("#ffd296")

var world: NightWorld
var asphalt: StandardMaterial3D
var paving: StandardMaterial3D
var brick: StandardMaterial3D
var unit_box := BoxMesh.new()
var finishes := {}
var details := {}
var lights: Array[OmniLight3D] = []
var lamp_glass := StandardMaterial3D.new()
var frontage_count := 0
var startup_parcels: Array[Dictionary]

func _init(city: NightWorld) -> void:
	world = city
	name = "IndustrialDistrict"

func covers(point: Vector2) -> bool:
	return BOUNDS.has_point(point)

func build() -> void:
	asphalt = world.district.tiled_material(NightDistrict.ASPHALT_TEXTURE, Color("#555b66"), .40)
	paving = world.district.tiled_material(NightDistrict.PAVERS, Color("#88858a"), .48)
	brick = world.district.tiled_material(NightDistrict.BRICK, Color("#866963"), .46)
	lamp_glass.albedo_color = WARM
	lamp_glass.emission_enabled = true
	lamp_glass.emission = WARM
	build_streets()
	frontage_count = get_child_count()
	var plan := load(PLAN_PATH)
	startup_parcels = plan.parcels.duplicate(true)
	for entry in startup_parcels:
		build_parcel(entry)
	build_yards()
	set_daylight(0.0)

func build_parcel(entry: Dictionary) -> void:
	var yaw: float = PI / 2.0 if entry.side == 1 else -PI / 2.0
	if entry.warehouse:
		build_warehouse(entry.at, yaw, entry.size, entry.height, entry.label, entry.variant)
	else:
		build_workshop(entry.at, yaw, entry.size, entry.height, entry.label, entry.variant)

func unload_parcels() -> void:
	for slot in range(get_child_count() - 1, frontage_count - 1, -1):
		var child := get_child(slot)
		remove_child(child)
		child.queue_free()
	lights = lights.filter(func(light: OmniLight3D) -> bool: return is_ancestor_of(light))

func build_streets() -> void:
	var center := BOUNDS.get_center()
	world.box(self, Vector3(center.x, -.12, center.y), Vector3(BOUNDS.size.x, .24, BOUNDS.size.y), Color.TRANSPARENT, true, true)
	surface(Rect2(-76.99, 34.0, 44.98, 62.0), asphalt, .008)
	# The old district provides the collision and terrain under this approach.
	surface(Rect2(ROAD_X - 3.7, 24.48, 7.4, 9.52), asphalt, .008)
	# Skirt the existing equipment shop before joining the west sidewalk.
	surface(Rect2(-58.90, 24.48, 1.32, 4.67), paving, .032)
	surface(Rect2(-60.7, 29.15, 3.12, 1.32), paving, .032)
	surface(Rect2(-60.7, 30.47, 1.7, 57.01), paving, .032)
	surface(Rect2(-51.6, 27.15, 1.45, 60.33), paving, .032)
	for z in [48.4, 63.6, 82.1]:
		# Flush sidewalks at driveway crossings, with painted pedestrian priority.
		for x in [-59.85, -50.87]:
			mark(Vector3(x, .04, z), Vector3(1.56, .008, .18))
	for z in range(27, 88, 4):
		mark(Vector3(ROAD_X, .018, z), Vector3(.085, .008, 1.55))
	for z in [40.0, 56.0, 73.0, 88.0]:
		lamp(self, Vector3(-60.58, 0, z), 1.0)
	for z in [49.5, 66.9, 84.0]:
		lamp(self, Vector3(-50.32, 0, z), -1.0)
	for x in [NightDistrict.SOUTH_GATE.x, NightDistrict.SOUTH_GATE.y]:
		solid(self, Vector3(x, 1.25, 33.9), Vector3(.28, 2.50, .28), STEEL)
		detail(Vector3(x, 2.44, 33.9), Vector3(.35, .10, .35), MARKING)
	# The sliding gate is parked alongside the fence.
	var open_gate_x := NightDistrict.SOUTH_GATE.x - 2.8
	for y in [.25, 1.92]:
		detail(Vector3(open_gate_x, y, 33.76), Vector3(5.25, .13, .10), STEEL)
	for index in range(8):
		detail(Vector3(open_gate_x - 2.54 + index * .72, 1.09, 33.76), Vector3(.055, 1.65, .07), TRIM)
	detail(Vector3(-63.04, 2.14, 33.89), Vector3(3.68, .53, .16), STEEL)
	world.add_sign(self, "SOUTH FREIGHT", Vector3(-63.04, 2.14, 33.798), Vector3(0, PI, 0), WARM, .006)
	fence(Vector2(-76.9, 33.9), Vector2(NightDistrict.SOUTH_GATE.x, 33.9))
	fence(Vector2(-76.9, 34.0), Vector2(-76.9, 95.85))
	fence(Vector2(-32.1, 34.0), Vector2(-32.1, 95.85))
	fence(Vector2(-76.9, 95.85), Vector2(-32.1, 95.85))
	# Seal the eastern stretch behind the city barrier along the new property line.
	fence(Vector2(NightDistrict.SOUTH_GATE.y, 34.0), Vector2(-32.1, 34.0))
	flush_details(self)

func build_warehouse(at: Vector3, yaw: float, footprint: Vector2, height: float, label: String, abandoned: bool) -> void:
	var site := parcel(at, yaw, label)
	var width := footprint.x
	var depth := footprint.y
	var front := depth * .5
	var door_width := 4.8 if abandoned else 4.1
	var door_height := 4.15 if abandoned else 3.65
	var siding := Color("#66616a") if abandoned else Color("#64717a")
	var fascia := Color("#836359") if abandoned else TRIM
	shell(site, footprint, height, siding)
	solid(site, Vector3(0, (height + door_height) * .5, front), Vector3(width, height - door_height, .22), siding)
	for side in [-1.0, 1.0]:
		solid(site, Vector3(side * (width + door_width) * .25, door_height * .5, front), Vector3((width - door_width) * .5, door_height, .22), siding)
		var wing := (width - door_width) * .5
		detail(Vector3(side * (door_width + wing) * .5, .35, front + .12), Vector3(wing, .68, .10), CONCRETE)
		for rib in range(1, int(wing / .43)):
			var rib_x: float = side * (door_width * .5 + rib * .43)
			detail(Vector3(rib_x, 2.29, front + .12), Vector3(.045, 3.22, .055), siding.lightened(.14))
		detail(Vector3(side * door_width * .5, door_height * .5, front + .19), Vector3(.14, door_height, .24), fascia)
		detail(Vector3(side * (door_width * .5 + .4), .52, front + .61), Vector3(.14, 1.04, .14), MARKING)
		solid(site, Vector3(side * (door_width * .5 + .4), .52, front + .61), Vector3(.14, 1.04, .14), Color.TRANSPARENT, true)
		var window_at := Vector3(side * width * .38, height - 1.2, front + .13)
		detail(window_at, Vector3(width * .19, .63, .08), GLASS)
		if abandoned:
			for offset in [-.16, .14]:
				detail(window_at + Vector3(0, offset, .06), Vector3(width * .195, .17, .07), Color("#756054"))
	canopy(site, front, door_width + 2.0, door_height + .44)
	world.add_sign(site, label, Vector3(0, height - .83, front + .18), Vector3.ZERO, Color("#dad2bb"), .009)
	if abandoned:
		# Keep the central hall and threshold clear for wheeled load-in.
		for z in [-front + 1.8, 0.0, front - 1.5]:
			detail(Vector3(0, height - .55, z), Vector3(width - .55, .24, .22), STEEL)
		security_light(site, Vector3(-width * .34, 3.3, -front + 2.1), Color("#a6bad5"), .82, 8.0)
		security_light(site, Vector3(0, 3.55, front + .56), WARM, 1.50, 9.0)
		detail(Vector3(-width * .24, 1.28, front + .17), Vector3(1.56, .16, .08), Color("#94796b"))
	else:
		shutter(site, Vector3(0, 0, front + .06), door_width, door_height)
		security_light(site, Vector3(0, door_height + .26, front + .85), WARM, 1.85, 9.0)
	flush_details(site)

func build_workshop(at: Vector3, yaw: float, footprint: Vector2, height: float, label: String, factory: bool) -> void:
	var site := parcel(at, yaw, label)
	var width := footprint.x
	var front := footprint.y * .5
	var wall := Color("#856d67") if factory else Color("#626a64")
	shell(site, footprint, height, wall)
	solid(site, Vector3(0, height * .5, front), Vector3(width, height, .22), wall)
	if factory:
		world.district.textured_box(site, Vector3(0, height * .5, front + .13), Vector3(width, height - .24, .06), brick)
		for x in [-width * .31, width * .31]:
			detail(Vector3(x, height - 1.16, front + .19), Vector3(width * .27, .75, .08), GLASS)
		for side in [-1.0, 1.0]:
			var top := height + (3.25 if side < 0.0 else 2.15)
			detail(Vector3(side * width * .19, (height + top) * .5, -front + 1.55), Vector3(.66, top - height, .66), STEEL)
			detail(Vector3(side * width * .19, top, -front + 1.55), Vector3(.85, .17, .85), TRIM)
		shutter(site, Vector3(0, 0, front + .17), 3.6, 3.05)
	else:
		for x in [-width * .25, width * .25]:
			shutter(site, Vector3(x, 0, front + .13), 3.8, 3.1)
	canopy(site, front, width - 1.1, 3.36)
	world.add_sign(site, label, Vector3(0, height - .58, front + .25), Vector3.ZERO, Color("#dad2bb"), .008)
	security_light(site, Vector3(0, 3.22, front + .70), WARM, 1.7, 8.5)
	flush_details(site)

func parcel(at: Vector3, yaw: float, label: String) -> Node3D:
	var site := Node3D.new()
	site.name = label.replace(" / ", " ")
	site.position = at
	site.rotation.y = yaw
	add_child(site)
	return site

func shell(site: Node3D, footprint: Vector2, height: float, wall: Color) -> void:
	var width := footprint.x
	var depth := footprint.y
	solid(site, Vector3(0, height * .5, -depth * .5), Vector3(width, height, .26), wall)
	for side in [-1.0, 1.0]:
		solid(site, Vector3(side * width * .5, height * .5, 0), Vector3(.26, height, depth + .26), wall)
		for y in [1.12, height - .25]:
			detail(Vector3(side * (width * .5 + .13), y, 0), Vector3(.095, .17, depth), TRIM)
		for z in [-depth * .36, 0.0, depth * .36]:
			detail(Vector3(side * (width * .5 + .13), height * .53, z), Vector3(.12, height * .81, .15), TRIM)
	solid(site, Vector3(0, height + .14, 0), Vector3(width + .6, .32, depth + .54), STEEL)
	for x in [-width * .28, width * .28]:
		detail(Vector3(x, height + .39, -depth * .23), Vector3(1.3, .25, 2.1), TRIM)

func canopy(site: Node3D, front: float, width: float, height: float) -> void:
	solid(site, Vector3(0, height, front + .58), Vector3(width, .14, 1.24), STEEL)
	detail(Vector3(0, height + .055, front + 1.20), Vector3(width, .10, .08), TRIM)

func shutter(site: Node3D, at: Vector3, width: float, height: float) -> void:
	solid(site, at + Vector3.UP * height * .5, Vector3(width, height, .16), STEEL)
	for y in range(1, roundi(height / .26)):
		detail(at + Vector3(0, y * .26, .10), Vector3(width - .09, .032, .038), TRIM)

func build_yards() -> void:
	# Parking noses face the road-facing aisle. Loading areas retain a clear center.
	surface(Rect2(-47.2, 36.5, 12.8, 12.4), paving, .020)
	for z in [37.5, 40.35, 43.2, 46.05]:
		mark(Vector3(-39.2, .035, z), Vector3(5.25, .008, .09))
	mark(Vector3(-36.56, .035, 41.77), Vector3(.09, .008, 8.55))
	for z in [38.92, 44.62]:
		var car := NightDistrict.place_car(self, 0 if z < 40.0 else 1, Vector3(-39.2, .02, z))
		car.rotation.y = -PI / 2.0
	world.add_sign(self, "P / VISITORS", Vector3(-46.7, 1.72, 36.78), Vector3(0, PI, 0), WARM, .006)
	detail(Vector3(-46.7, .85, 36.86), Vector3(.09, 1.7, .09), STEEL)

	surface(Rect2(-71.0, 92.36, 11.75, 3.15), paving, .020)
	for x in [-70.65, -65.1, -59.55]:
		mark(Vector3(x, .035, 93.96), Vector3(.09, .008, 2.68))
	mark(Vector3(-65.1, .035, 95.3), Vector3(11.1, .008, .09))

	for bay in [Rect2(-63.1, 40.9, 2.4, 7.8), Rect2(-50.0, 54.1, 2.6, 7.8), Rect2(-60.9, 61.4, 2.2, 9.2)]:
		var center: Vector2 = bay.get_center()
		for z in [bay.position.y, bay.end.y]:
			mark(Vector3(center.x, .045, z), Vector3(bay.size.x, .008, .09))
		mark(Vector3(bay.end.x, .045, center.y), Vector3(.09, .008, bay.size.y))

	container(Vector3(-73.6, 0, 54.55), Color("#7f4e48"), 3.65)
	container(Vector3(-70.5, 0, 54.55), Color("#566a77"), 3.65)
	container(Vector3(-34.6, 0, 65.9), Color("#666c50"), 3.65)
	container(Vector3(-34.6, 0, 79.1), Color("#7e5046"), 3.65)
	for at in [Vector3(-63.0, 0, 52.1), Vector3(-47.8, 0, 65.9), Vector3(-65.0, 0, 93.0)]:
		pallet(at)
	flush_details(self)

func container(at: Vector3, color: Color, length: float) -> void:
	solid(self, at + Vector3.UP * 1.23, Vector3(2.38, 2.46, length), color)
	for side in [-1.0, 1.0]:
		for rib in range(1, int(length / .28)):
			detail(at + Vector3(side * 1.205, 1.23, -length * .5 + rib * .28), Vector3(.055, 2.26, .052), color.lightened(.12))
		detail(at + Vector3(side * .62, 1.23, length * .5 + .036), Vector3(.047, 2.14, .048), TRIM)
	detail(at + Vector3(0, .13, length * .5 + .027), Vector3(2.36, .12, .072), STEEL)

func pallet(at: Vector3) -> void:
	solid(self, at + Vector3.UP * .12, Vector3(1.31, .24, 1.02), Color("#65564c"))
	for x in [-.45, -.15, .15, .45]:
		detail(at + Vector3(x, .25, 0), Vector3(.17, .045, 1.03), Color("#887360"))
	solid(self, at + Vector3(.18, .54, .07), Vector3(.72, .57, .77), Color("#827058"))

func fence(from: Vector2, to: Vector2) -> void:
	var offset := to - from
	var along_x := absf(offset.x) > absf(offset.y)
	var length := offset.length()
	var center := (from + to) * .5
	var rail := Vector3(length, .078, .062) if along_x else Vector3(.062, .078, length)
	var collision := Vector3(length, 2.15, .12) if along_x else Vector3(.12, 2.15, length)
	solid(self, Vector3(center.x, 1.075, center.y), collision, Color.TRANSPARENT, true)
	for y in [.23, 1.01, 1.91]:
		detail(Vector3(center.x, y, center.y), rail, STEEL)
	var count := ceili(length / .43)
	for index in range(count + 1):
		var at := from.lerp(to, float(index) / count)
		var post := .10 if index % 6 == 0 else .034
		detail(Vector3(at.x, 1.02, at.y), Vector3(post, 2.04, post), TRIM if index % 6 == 0 else STEEL)

func lamp(parent: Node3D, at: Vector3, side: float) -> void:
	solid(parent, at + Vector3.UP * 1.88, Vector3(.105, 3.76, .105), STEEL)
	detail(at + Vector3(side * .35, 3.70, 0), Vector3(.76, .085, .16), STEEL)
	security_light(parent, at + Vector3(side * .63, 3.60, 0), WARM, 1.70, 10.5)

func security_light(parent: Node3D, at: Vector3, tint: Color, energy: float, radius: float) -> void:
	var fixture := MeshInstance3D.new()
	fixture.mesh = unit_box
	fixture.material_override = lamp_glass
	fixture.position = at
	fixture.scale = Vector3(.30, .07, .18)
	fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fixture)
	var light := world.point_light(parent, at - Vector3.UP * .13, tint, energy, radius)
	light.set_meta("night_energy", energy)
	lights.append(light)

func set_daylight(amount: float) -> void:
	lamp_glass.emission_energy_multiplier = lerpf(1.1, 0.0, amount)
	for light in lights:
		light.visible = amount < .98
		light.light_energy = lerpf(float(light.get_meta("night_energy")), 0.0, amount)

func surface(bounds: Rect2, material: StandardMaterial3D, top: float) -> void:
	var center := bounds.get_center()
	world.district.textured_box(self, Vector3(center.x, top - .006, center.y), Vector3(bounds.size.x, .012, bounds.size.y), material)

func solid(parent: Node3D, at: Vector3, size: Vector3, color: Color, invisible := false) -> void:
	world.box(parent, at, size, color, true, invisible)

func mark(at: Vector3, size: Vector3) -> void:
	detail(at, size, MARKING)

func detail(at: Vector3, size: Vector3, color: Color) -> void:
	if not details.has(color):
		details[color] = []
	details[color].append(Transform3D(Basis.from_scale(size), at))

func flush_details(parent: Node3D) -> void:
	for color: Color in details:
		if not finishes.has(color):
			var finish := StandardMaterial3D.new()
			finish.albedo_color = color
			finish.roughness = .83
			finishes[color] = finish
		var batch := MultiMesh.new()
		batch.mesh = unit_box
		batch.transform_format = MultiMesh.TRANSFORM_3D
		var poses: Array = details[color]
		batch.instance_count = poses.size()
		for index in poses.size():
			batch.set_instance_transform(index, poses[index])
		var model := MultiMeshInstance3D.new()
		model.multimesh = batch
		model.material_override = finishes[color]
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(model)
	details.clear()
