extends Node3D

const ID := &"residential_north"
const BOUNDS := Rect2(-107.0, -173.3, 92.0, 114.0)
const ENTRANCE := Vector3(-55.3, .02, -59.3)
const ROAD_X := -55.3
const CROSS_Z := -110.3
const ROAD_WIDTH := 8.0
const WALK_WIDTH := 2.2
const PALETTE := [Color("#81716a"), Color("#a19a88"), Color("#716f73"), Color("#8a7470")]
const LOTS := [
	[&"brick_mews_01", -70.0, -76.5, 0, 2], [&"brick_mews_02", -70.0, -92.5, 1, 2],
	[&"birch_court_01", -84.0, -77.0, 2, 3], [&"birch_court_02", -84.0, -94.0, 0, 3],
	[&"terrace_01", -41.0, -77.0, 3, 2], [&"terrace_02", -25.0, -77.0, 1, 2],
	[&"north_mews_01", -70.0, -129.5, 1, 3], [&"north_mews_02", -70.0, -149.0, 2, 2],
	[&"north_mews_03", -85.0, -132.0, 0, 2], [&"north_mews_04", -85.0, -151.0, 3, 3],
	[&"garden_court_01", -40.0, -133.0, 2, 3], [&"garden_court_02", -25.0, -133.0, 1, 2],
	[&"garden_court_03", -40.0, -153.0, 0, 2], [&"garden_court_04", -25.0, -153.0, 3, 2],
]

var world: NightWorld
var asphalt: StandardMaterial3D
var pavers: StandardMaterial3D
var brick: Array[StandardMaterial3D] = []
var lights: Array[OmniLight3D] = []
var batches := {}

func build(city: NightWorld) -> void:
	world = city
	asphalt = world.district.tiled_material(NightDistrict.ASPHALT_TEXTURE, Color("#777a80"), .42)
	pavers = world.district.tiled_material(NightDistrict.PAVERS, Color("#b9b3ad"), .45)
	for tint in PALETTE:
		brick.append(world.district.tiled_material(NightDistrict.BRICK, tint, .58))
	var ground := section(&"ground")
	var center := BOUNDS.get_center()
	var size := Vector3(BOUNDS.size.x, .24, BOUNDS.size.y)
	world.box(ground, Vector3(center.x, -.12, center.y), size, Color("#505640"), true)
	build_streets()
	build_perimeter()
	for lot in LOTS:
		build_home(lot[0], Vector3(lot[1], 0, lot[2]), lot[3], lot[4])
	build_green()
	flush_details(section(&"street_details"), batches)
	set_daylight(world.daylight)

func section(id: StringName) -> Node3D:
	var node := Node3D.new()
	node.name = String(id).to_pascal_case()
	add_child(node)
	world.DistrictRegistry.bind_object(node, ID, id)
	return node

func build_streets() -> void:
	var streets := section(&"street_grid")
	var south := BOUNDS.end.y
	var north := BOUNDS.position.y
	var west := BOUNDS.position.x + 5.0
	var east := BOUNDS.end.x - 2.0
	var half := ROAD_WIDTH * .5
	# Split the cross street at the avenue so its surfaces never overlap.
	surface(streets, Rect2(ROAD_X-half, north, ROAD_WIDTH, south-north), .018, asphalt)
	for span in [Vector2(west, ROAD_X-half), Vector2(ROAD_X+half, east)]:
		surface(streets, Rect2(span.x, CROSS_Z-half, span.y-span.x, ROAD_WIDTH), .018, asphalt)
		for z in [CROSS_Z-half-WALK_WIDTH, CROSS_Z+half]:
			surface(streets, Rect2(span.x, z, span.y-span.x, WALK_WIDTH), .035, pavers)
	for x in [ROAD_X-half-WALK_WIDTH, ROAD_X+half]:
		for span in [Vector2(north, CROSS_Z-half-WALK_WIDTH), Vector2(CROSS_Z+half+WALK_WIDTH, south)]:
			surface(streets, Rect2(x, span.x, WALK_WIDTH, span.y-span.x), .035, pavers)
	for z in range(-166, -62, 5):
		if absf(z-CROSS_Z) > 8.0:
			detail(Vector3(ROAD_X, .025, z), Vector3(.09, .008, 1.5), Color("#b3a997"))
	for edge in [-1, 1]:
		for stripe in range(7):
			detail(Vector3(ROAD_X - 3.0 + stripe, .025, CROSS_Z + edge * 6.2),
				Vector3(.46, .01, 1.8), Color("#c3bdb1"))
	for z in [-66, -85, -103, -121, -143, -165]:
		streetlight(streets, Vector3(ROAD_X+6.6, 0, z))
	for z in [-74, -96, -132, -154]:
		streetlight(streets, Vector3(ROAD_X-6.6, 0, z))
	for x in [-96, -76, -33, -20]:
		streetlight(streets, Vector3(x, 0, CROSS_Z-6.6))

func build_perimeter() -> void:
	var edge := section(&"perimeter")
	var colors := Color("#51564c")
	var west := BOUNDS.position.x
	var east := BOUNDS.end.x
	var north := BOUNDS.position.y
	var south := BOUNDS.end.y
	for x in [west+.15, east-.15]:
		world.box(edge, Vector3(x, .55, (north+south)*.5), Vector3(.3, 1.1, south-north), colors, true)
	# The avenue continues north into the arrival road.
	for span in [Vector2(west, ROAD_X-4.0), Vector2(ROAD_X+4.0,east)]:
		world.box(edge, Vector3((span.x+span.y)*.5, .55, north+.15), Vector3(span.y-span.x, 1.1, .3), colors, true)
	for span in [Vector2(west, -62.0), Vector2(-49.0, east)]:
		world.box(edge, Vector3((span.x+span.y)*.5, .55, south-.15), Vector3(span.y-span.x, 1.1, .3), colors, true)

func build_home(id: StringName, at: Vector3, palette: int, floors: int) -> void:
	var home := section(id)
	home.position = at
	var height := floors * 3.1
	var width := 9.6
	var depth := 10.4
	var size := Vector3(width, height, depth)
	var shell := world.district.textured_box(home, Vector3.UP * height * .5, size, brick[palette])
	world.box(home, Vector3.UP * height * .5, size, Color.TRANSPARENT, true, true)
	world.add_box_occluder.call_deferred(shell)
	world.box(home, Vector3.UP * (height + .12), Vector3(width+.48, .28, depth+.48), Color("#3f4045"))
	var facing := 1.0 if at.x < ROAD_X else -1.0
	world.box(home, Vector3(facing * (width*.5+.045), 1.02, 0), Vector3(.12, 2.04, 1.18), Color("#3a4047"))
	var facade := {}
	var dark := Color("#37424e")
	var warm := Color("#b68b67")
	for floor in range(floors):
		for bay in [-1, 0, 1]:
			var y := floor * 3.1 + 1.65
			var glass: Color = warm if (palette + floor + bay) % 4 == 0 else dark
			if floor != 0 or bay != 0:
				add_detail(facade, Vector3(facing*(width*.5+.02), y, bay*2.6), Vector3(.08, 1.42, 1.36), glass)
			for side in [-1.0, 1.0]:
				add_detail(facade, Vector3(bay*2.7, y, side*(depth*.5+.02)), Vector3(1.28, 1.40, .08), dark)
	flush_details(home, facade)
	var edge := ROAD_X - signf(ROAD_X-at.x) * (ROAD_WIDTH*.5+WALK_WIDTH)
	var door_x := at.x + facing * width*.5
	# Only the street-facing row needs a verge path to the sidewalk.
	if absf(edge-door_x) < 10.5:
		var start := minf(edge, door_x)
		surface(self, Rect2(start, at.z-.7, absf(edge-door_x), 1.4), .028, pavers)

func build_green() -> void:
	var square := section(&"birch_square")
	surface(square, Rect2(-48.7, -103.6, 29.7, 17), .029, pavers)
	surface(square, Rect2(-43, -101.3, 18, 10.8), .045,
		world.district.tiled_material(NightDistrict.PAVERS, Color("#797d61"), .45))
	for at in [Vector3(-45,0,-100), Vector3(-45,0,-90), Vector3(-23,0,-100), Vector3(-23,0,-90),
			Vector3(-96,0,-82), Vector3(-96,0,-99), Vector3(-96,0,-130), Vector3(-96,0,-148)]:
		detail(at + Vector3.UP*1.25, Vector3(.25, 2.5, .25), Color("#665441"))
		detail(at + Vector3.UP*2.85, Vector3(2.35, 2.8, 2.35), Color("#556a4e"))
	for z in [-100.8, -92]:
		world.box(square, Vector3(-33, .44, z), Vector3(2.35, .24, .49), Color("#775a45"), true)
	var parking := section(&"square_parking")
	surface(parking, Rect2(-48.9, -122.1, 15.8, 5.5), .028, asphalt)
	surface(parking, Rect2(-48.9, -117.0, 3.3, 2.7), .040, pavers)
	for index in range(6):
		detail(Vector3(-48.2 + index*2.76, .039, -119.6), Vector3(.08, .01, 4.5), Color("#b9b5a9"))
	for index in [0, 1]:
		var car := NightDistrict.place_car(parking, index, Vector3(-46.7+index*5.52, .035, -119.6))
		world.DistrictRegistry.bind_object(car, ID, StringName("parked_car_%d" % index))

func streetlight(parent: Node3D, at: Vector3) -> void:
	detail(at + Vector3.UP*1.8, Vector3(.12, 3.6, .12), Color("#42474c"))
	detail(at + Vector3(.24, 3.57, 0), Vector3(.61, .09, .24), Color("#b6aea0"))
	lights.append(world.point_light(parent, at + Vector3(.24, 3.42, 0), Color("#ffd2a0"), .85, 8.5))

func set_daylight(amount: float) -> void:
	for light in lights:
		light.visible = amount < .98
		light.light_energy = .85 * (1.0-amount)

func surface(parent: Node3D, bounds: Rect2, top: float, material: StandardMaterial3D) -> void:
	var at := bounds.get_center()
	var mesh := world.district.textured_box(parent, Vector3(at.x, top-.004, at.y),
		Vector3(bounds.size.x, .008, bounds.size.y), material)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func detail(at: Vector3, size: Vector3, tint: Color) -> void:
	add_detail(batches, at, size, tint)

func add_detail(group: Dictionary, at: Vector3, size: Vector3, tint: Color) -> void:
	if not group.has(tint):
		group[tint] = []
	group[tint].append(Transform3D(Basis.from_scale(size), at))

func flush_details(parent: Node3D, group: Dictionary) -> void:
	for tint: Color in group:
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		if tint == Color("#b68b67"):
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = .38
		mesh.material = material
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = group[tint].size()
		for index in range(batch.instance_count):
			batch.set_instance_transform(index, group[tint][index])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
	group.clear()
