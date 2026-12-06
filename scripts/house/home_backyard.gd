extends Node3D
## Fixed outdoor dressing on the house lot. Coordinates below are relative to the side gate.

const SIZE := Vector2(16, 17)
const PASSAGE_WIDTH := 2.7
const WOOD := Color("#85735b")
const BARK := Color("#695245")
const ZINC := Color("#787e74")
var plot := Rect2()
var passage := Rect2()
var world: NightWorld
var batches := {}
var lamps: Array[OmniLight3D] = []
var bulb_finish := StandardMaterial3D.new()
var solids := StaticBody3D.new()

func plan(rooms: Rect2, door: Vector3) -> void:
	var corner := Vector2(rooms.end.x + .25, minf(rooms.position.y - .30, door.z - 3.6) - PASSAGE_WIDTH)
	plot = Rect2(corner, SIZE)
	passage = Rect2(door.x, corner.y, corner.x - door.x, PASSAGE_WIDTH)
	position = Vector3(corner.x, door.y - .026, corner.y)

func contains(at: Vector2) -> bool:
	return plot.has_point(at) or passage.has_point(at)

func build(city: NightWorld) -> void:
	world = city
	name = "HomeBackyard"
	solids.name = "YardCollision"
	solids.collision_mask = 0
	add_child(solids)
	city.home.scene_finish.clear_backyard_trees(plot.grow(1.5), passage.grow(1.0))
	var soil := ShaderMaterial.new()
	soil.shader = preload("res://assets/house/backyard_ground.gdshader")
	soil.set_shader_parameter("plot_corner", plot.position)
	for area in [passage, plot]:
		var center: Vector2 = area.get_center() - plot.position
		var top := Vector3(center.x, 0, center.y)
		var plane := PlaneMesh.new()
		plane.size = area.size
		var ground := MeshInstance3D.new()
		ground.mesh = plane
		ground.material_override = soil
		ground.position = top
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ground)
		collider(top - Vector3.UP*.09, Vector3(area.size.x,.18,area.size.y))
	var start := -passage.size.x
	fence(Vector2(start,0), Vector2(16,0), 1.16)
	fence(Vector2(16,0), SIZE, 1.43)
	fence(SIZE, Vector2(0,17), 1.35)
	fence(Vector2(0,17), Vector2(0,PASSAGE_WIDTH), 1.05)
	fence(Vector2(0,PASSAGE_WIDTH), Vector2(start,PASSAGE_WIDTH), .78)

	fruit_tree(Vector3(3.1,0,11.0), 1.04, .72, Color("#617c48"))
	fruit_tree(Vector3(11.9,0,9.1), 1.16, 2.6, Color("#718447"))
	fruit_tree(Vector3(8.2,0,14.0), .85, 1.75, Color("#607b4a"))
	sitting_area()
	wood_store()
	washing_line()
	flower_border(Vector3(4.1,0,.66), 3.4, Color("#dcac55"))
	flower_border(Vector3(9.45,0,8.1), 2.1, Color("#a48ca9"))
	for i in range(ceili(passage.size.x / 1.6)):
		stone(Vector3(start+.65+i*1.55, .012, 1.35+sin(i*2.0)*.14), i)
	for i in 6:
		stone(Vector3(.70+i*1.38, .012, 1.53+i*.52), i+2)
	work_lamp(Vector3(start+.35,0,.17), .35)
	work_lamp(Vector3(.15,0,PASSAGE_WIDTH+.18), -.4)
	work_lamp(Vector3(11.45,0,5.7), -1.5)
	flush_geometry()
	set_daylight(world.daylight)

func piece(kind: StringName, at: Vector3, size: Vector3, tint: Color, rotation := Vector3.ZERO) -> void:
	if not batches.has(kind):
		batches[kind] = []
	batches[kind].append([Transform3D(Basis.from_euler(rotation).scaled_local(size), at), tint])

func collider(at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	collision.rotation.y = yaw
	solids.add_child(collision)

func stick(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var axis := b-a
	var orientation := Quaternion(Vector3.UP, axis.normalized())
	piece(&"round", (a+b)*.5, Vector3(width,axis.length(),width), tint, orientation.get_euler())

func fence(a: Vector2, b: Vector2, height: float) -> void:
	var span := b-a
	var count := ceili(span.length()/1.8)
	var yaw := -atan2(span.y,span.x)
	var center := Vector3((a.x+b.x)*.5, height*.5, (a.y+b.y)*.5)
	collider(center, Vector3(span.length(),height,.12), yaw)
	for rail_y in [.28, height-.19]:
		piece(&"boards", Vector3(center.x,rail_y,center.z), Vector3(span.length(),.085,.10), BARK, Vector3(0,yaw,0))
	for post in count:
		var p := a.lerp(b, float(post)/count)
		piece(&"boards", Vector3(p.x,height*.51,p.y), Vector3(.12,height*1.02,.13), BARK, Vector3(0,yaw,0))
	var slats := ceili(span.length()/.235)
	for i in slats:
		var p := a.lerp(b,(i+.5)/slats)
		var h := height + .055*sin(i*4.3)
		var tint := WOOD.lerp(Color("#a3a18a"), .38+.28*sin(i*2.7))
		piece(&"boards", Vector3(p.x,h*.5,p.y), Vector3(.16,h,.055), tint, Vector3(0,yaw,.035*sin(i*1.7)))

func fruit_tree(foot: Vector3, scale_m: float, yaw: float, foliage: Color) -> void:
	var fork := foot + Vector3(.14,1.75,.10)*scale_m
	stick(foot, fork, .40*scale_m, BARK)
	collider(foot+Vector3.UP*.84*scale_m, Vector3(.42,1.68,.42)*scale_m)
	for i in 5:
		var angle := yaw + i*TAU/5
		var out := Vector3(cos(angle),0,sin(angle))
		var elbow := fork + (out*.68+Vector3.UP*(.38+.13*(i%2)))*scale_m
		var tip := elbow + (out*(.55+.19*(i%3))+Vector3.UP*(.61+.21*(i%3)))*scale_m
		stick(fork, elbow, .20*scale_m, BARK)
		stick(elbow, tip, .12*scale_m, BARK)
		piece(&"leaves", tip+Vector3.UP*.43*scale_m, Vector3(2.24,1.63,1.81)*scale_m,
			foliage.lightened(.045*(i%3)), Vector3(.12,angle,.13))
		piece(&"leaves", tip+(out*.68+Vector3.UP*.18)*scale_m, Vector3(1.2,.98,1.3)*scale_m,
			foliage.lightened(.025*i), Vector3(.18,angle+.4,.23))
		# A few apples show at the lower edge of each canopy.
		piece(&"fruit", tip+out*.75*scale_m, Vector3(.095,.10,.095), Color("#ad6542"))
	piece(&"leaves", fork+Vector3.UP*2.5*scale_m, Vector3(2.48,1.82,2.35)*scale_m, foliage.lightened(.09))
	# Windfalls and a little uncut grass around the base.
	for i in 9:
		var angle := i*2.4+yaw
		var drift := Vector3(sin(angle),0,cos(angle))*(.46+.075*i)
		piece(&"fruit", foot+drift+Vector3.UP*.042, Vector3(.095,.082,.093), Color("#a16a36"))
		for blade in 3:
			piece(&"leaves",foot+drift*.67+Vector3(.046*blade,.09,0),
				Vector3(.04,.22+.027*blade,.075),foliage,Vector3(.2,angle,(blade-1)*.46))

func flower_border(at: Vector3, length_m: float, petals: Color) -> void:
	# Reclaimed boards hold a narrow bed. The middle of the yard stays open.
	piece(&"boards",at+Vector3.UP*.04,Vector3(length_m,.08,.70),Color("#564a37"))
	for side in [-1,1]:
		piece(&"boards",at+Vector3(0,.085,side*.36),Vector3(length_m,.17,.055),WOOD.darkened(.12))
		piece(&"boards",at+Vector3(side*length_m*.5,.085,0),Vector3(.055,.17,.76),WOOD)
	collider(at+Vector3.UP*.08, Vector3(length_m,.16,.76))
	for i in floori(length_m*5):
		var stem := at+Vector3(-length_m*.43+i*.18, .08, .18*sin(i*2.2))
		var tip := stem+Vector3(.045*cos(i),.41+.18*sin(i*1.9),.04*sin(i))
		stick(stem,tip,.027,Color("#52603a"))
		for side in [-1,1]:
			piece(&"leaves",stem+Vector3(.06*side,.21,0),Vector3(.10,.25,.065),
				Color("#72814b"),Vector3(0,.3*i,side*.64))
		for petal in 5:
			var angle := petal*TAU/5
			piece(&"fruit",tip+Vector3(sin(angle)*.058, .018, cos(angle)*.058),
				Vector3(.085,.044,.09), petals.lightened(.03*(i%3)))
		piece(&"fruit",tip+Vector3.UP*.033,Vector3(.068,.049,.068),Color("#755431"))

func stone(at: Vector3, i: int) -> void:
	piece(&"stone", at, Vector3(.77+.09*(i%2),.045,.56), Color("#979582").darkened(.04*(i%3)), Vector3(0,i*.71,0))

func sitting_area() -> void:
	var bench := Vector3(9.65,0,6.8)
	world.place_prop(self,"furniture/bench",bench,Vector3(2.12,.86,.64),-.21)
	collider(bench+Vector3.UP*.38, Vector3(2.12,.76,.64), -.21)
	var spool := Vector3(11.45,0,6.85)
	for y in [.075,.54]:
		piece(&"round", spool+Vector3.UP*y, Vector3(.77,.09,.77), WOOD)
	piece(&"round", spool+Vector3.UP*.30, Vector3(.40,.46,.40), BARK)
	collider(spool+Vector3.UP*.29, Vector3(.72,.58,.72))
	world.place_prop(self,"food/cup",spool+Vector3(.12,.59,-.04),Vector3(.10,.12,.10))

func wood_store() -> void:
	var at := Vector3(13.65,0,1.45)
	for x in [-1.28,1.28]:
		for z in [-.62,.62]:
			var h: float = 1.75-.26*z
			piece(&"boards", at+Vector3(x,h*.5,z), Vector3(.10,h,.10), BARK)
	for row in 3:
		for log_index in range(7-row):
			var foot := at+Vector3(-1+.30*log_index+.14*row,.18+.24*row,-.46)
			stick(foot,foot+Vector3(0,0,1+.09*sin(log_index)),.30,WOOD.darkened(.06*(log_index%4)))
	for rib in 15:
		piece(&"boards", at+Vector3(-1.49+.212*rib,1.82+.014*(rib%2),0),
			Vector3(.22,.055,1.73), ZINC.darkened(.08*(rib%2)), Vector3(.24,0,0))
	collider(at+Vector3.UP*.72, Vector3(2.65,1.44,1.25))

func washing_line() -> void:
	var a := Vector3(2.1,2.05,15.5)
	var b := Vector3(6.45,2.05,15.5)
	for end in [a,b]:
		stick(Vector3(end.x,0,end.z),end,.11,WOOD)
		collider(Vector3(end.x,1,end.z),Vector3(.14,2,.14))
	var middle := (a+b)*.5-Vector3.UP*.13
	stick(a,middle,.021,Color("#9d9683"))
	stick(middle,b,.021,Color("#9d9683"))
	var colors := [Color("#adbaae"), Color("#ba967b"), Color("#91a0a0")]
	for i in 3:
		var hook := a.lerp(b,.18+.27*i)-Vector3.UP*(.13-.06*absf(i-1))
		var length := .80+.25*(i%2)
		for fold in 5:
			var p := hook+Vector3((fold-2)*.142,-length*.5,.028*(fold%2))
			piece(&"boards",p,Vector3(.154,length,.024),colors[i].darkened(.035*(fold%2)), Vector3(.04,.14*sin(fold*2),0))
		for side in [-.26,.26]:
			piece(&"boards",hook+Vector3(side,0,0),Vector3(.025,.085,.04),WOOD)

func work_lamp(foot: Vector3, yaw: float) -> void:
	var arm := Vector3(.36,0,0).rotated(Vector3.UP,yaw)
	var top := foot+Vector3.UP*2.18
	stick(foot,top,.125,BARK)
	collider(foot+Vector3.UP*1.09,Vector3(.14,2.18,.14))
	stick(top,top+arm,.055,ZINC)
	var bulb := top+arm-Vector3.UP*.10
	piece(&"round", bulb+Vector3.UP*.085, Vector3(.30,.07,.30), ZINC)
	var globe := SphereMesh.new()
	globe.radius = .075
	globe.height = .15
	var shade := world.mesh(self,globe,bulb,Color("#ffe2af"))
	bulb_finish.albedo_color = Color("#e8d2ac")
	bulb_finish.emission_enabled = true
	bulb_finish.emission = Color("#ffd79b")
	shade.material_override = bulb_finish
	lamps.append(world.point_light(self,bulb-Vector3.UP*.13,Color("#ffd19b"),1.1,8.0))

func set_daylight(amount: float) -> void:
	var strength := 1.0-smoothstep(.12,.68,amount)
	bulb_finish.emission_energy_multiplier = strength
	for lamp in lamps:
		lamp.light_energy = 1.1 * strength
		lamp.visible = lamp.light_energy > .01

func flush_geometry() -> void:
	var wood := BoxMesh.new()
	var cylinder := CylinderMesh.new()
	cylinder.height = 1
	cylinder.radial_segments = 9
	cylinder.rings = 0
	var stone_mesh := CylinderMesh.new()
	stone_mesh.height = 1
	stone_mesh.radial_segments = 7
	stone_mesh.rings = 0
	var crown := SphereMesh.new()
	crown.radial_segments = 8
	crown.rings = 3
	var meshes := {&"boards":wood, &"round":cylinder, &"stone":stone_mesh, &"leaves":crown, &"fruit":crown}
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1
	for key in batches:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = meshes[key]
		batch.instance_count = batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,batches[key][i][0])
			batch.set_instance_color(i,batches[key][i][1])
		var model := MultiMeshInstance3D.new()
		model.name = key
		model.multimesh = batch
		model.material_override = material
		add_child(model)
	batches.clear()
