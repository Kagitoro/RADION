extends RefCounted

const FIT := preload("res://scripts/house/kitchen_finish.gd")
const SOFA := preload("res://assets/venue/furniture/loungeSofa.glb")
const CABINET_SIZE := Vector3(.49,.64,.42)
const LAMP := preload("res://assets/venue/furniture/lampRoundTable.glb")

# Reuse movable editor slots. All measurements below are in room space, in metres.
static func arrange(home: Home) -> void:
	var room: Dictionary = home.records["base-38"]
	var left := float(room.x) - float(room.w)*.5
	var right := float(room.x) + float(room.w)*.5
	var z := float(room.z) + .35
	var y := home.rooms.floor_surface(room)
	var far_wall := float(room.z) + float(room.d)*.5
	var near_wall := float(room.z) - float(room.d)*.5
	for spec in [
		["base-119","Диван",Vector2(left+.58,z),Vector2(right-1.77,far_wall-.70),Vector3(2.02,.86,.84),180.0],
		["base-120","Тумбочка с цветами",Vector2(left+1.84,z),Vector2(right-3.12,far_wall-.74),CABINET_SIZE,180.0],
		["base-123","Телевизор и тумба",Vector2(right-.38,z-.16),Vector2(right-1.45,near_wall+.34),Vector3(1.56,1.43,.38),0.0],
	]:
		var row: Dictionary = home.records[spec[0]]
		var original: Dictionary = home.originals[spec[0]]
		var pos := Vector2(row.x,row.z)
		var stock := Vector2(original.x,original.z)
		if pos.distance_to(stock)<.06 or pos.distance_to(stock+Vector2(-1.48,0))<.06 or pos.distance_to(spec[2])<.06:
			var at: Vector2 = spec[3]
			row.merge({"x":at.x,"y":y,"z":at.y,"r":spec[5]},true)
		var size: Vector3 = spec[4]
		row.merge({"label":spec[1],"w":size.x,"h":size.y,"d":size.z},true)
	var rug: Dictionary = home.records["base-115"]
	var original_rug: Dictionary = home.originals["base-115"]
	var rug_pos := Vector2(rug.x,rug.z)
	var original_pos := Vector2(original_rug.x,original_rug.z)
	if rug_pos.distance_to(original_pos)<.06 or rug_pos.distance_to(original_pos+Vector2(-1.48,0))<.06:
		rug.x = right-1.83
		rug.z = float(room.z)
	var plant: Dictionary = home.records["base-124"]
	var plant_pos := Vector2(plant.x,plant.z)
	if plant_pos.distance_to(Vector2(-5.76,1.78))<.06 or plant_pos.distance_to(Vector2(-4.28,1.78))<.06:
		plant.deleted = true

	for index in [48,49,59,60,61,62,63,64,65,66,67,68,69,70]:
		home.records["base-%d" % index].deleted = true

static func center_seating(home: Home) -> void:
	var room: Dictionary = home.records["base-38"]
	var right := float(room.x)+float(room.w)*.5
	var far_wall := float(room.z)+float(room.d)*.5
	var axis := right-1.45
	for spec in [
		["base-119",Vector2(right-1.77,far_wall-.70),Vector2(axis,far_wall-.87)],
		["base-120",Vector2(right-3.12,far_wall-.74),Vector2(axis-1.35,far_wall-.91)],
		["base-115",Vector2(right-1.83,float(room.z)),Vector2(axis,float(room.z))],
	]:
		var row: Dictionary = home.records[spec[0]]
		if Vector2(row.x,row.z).distance_to(spec[1])<.02:
			var at: Vector2 = spec[2]
			row.x = at.x
			row.z = at.y

static func furnish(home: Home) -> void:
	var sofa := furniture(home,"base-119",Vector3(2.02,.86,.84))
	FIT.place_model(sofa,SOFA,Vector3(2.02,.86,.84),Vector3.ZERO)
	var cabinet := furniture(home,"base-120",CABINET_SIZE)
	var oak := FIT.finish(Color("#ac7850"),.68)
	var walnut := FIT.finish(Color("#684534"),.70)
	var linen := FIT.finish(Color("#d9c6a2"),.92)
	var teal := FIT.finish(Color("#44645f"),.86)
	for side in [-1,1]:
		var cushion := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(.38,.37,.14)
		shape.subdivide_width = 6
		shape.subdivide_height = 6
		shape.subdivide_depth = 4
		var arrays := shape.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var inner := shape.size*.5 - Vector3.ONE*.06
		for i in points.size():
			var core := points[i].clamp(-inner,inner)
			normals[i] = (points[i]-core).normalized()
			points[i] = core + normals[i]*.06
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		var padded := ArrayMesh.new()
		padded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		cushion.mesh = padded
		cushion.material_override = linen if side<0 else teal
		cushion.position = Vector3(side*.62,.57,-.17)
		cushion.rotation_degrees = Vector3(-13,side*8,side*9)
		sofa.add_child(cushion)
	FIT.add_box(cabinet,Vector3(0,.055,0),Vector3(.39,.11,.34),walnut)
	FIT.add_box(cabinet,Vector3(0,.37,0),Vector3(.47,.53,.40),oak)
	for height in [.245,.49]:
		FIT.add_box(cabinet,Vector3(0,height,.206),Vector3(.44,.226,.016),walnut)
		FIT.add_box(cabinet,Vector3(0,height+.045,.223),Vector3(.095,.013,.018),linen)
	FIT.add_box(cabinet,Vector3(0,.625,0),Vector3(.49,.03,.42),oak)
	add_bouquet(cabinet)
	var media := furniture(home,"base-123",Vector3(1.56,1.43,.38))
	for side in [-1,1]:
		FIT.add_box(media,Vector3(side*.59,.09,0),Vector3(.06,.18,.24),walnut)
	FIT.add_box(media,Vector3(0,.32,0),Vector3(1.56,.35,.38),walnut)
	for x in [-.51,0.0,.51]:
		FIT.add_box(media,Vector3(x,.32,.193),Vector3(.485,.29,.018),oak)
	var bezel := FIT.finish(Color("#28282a"),.43)
	FIT.add_box(media,Vector3(0,.518,0),Vector3(.38,.035,.20),bezel)
	FIT.add_box(media,Vector3(0,.60,0),Vector3(.10,.18,.06),bezel)
	FIT.add_box(media,Vector3(0,1.035,0),Vector3(1.40,.79,.052),bezel)
	FIT.add_box(media,Vector3(0,1.038,.028),Vector3(1.36,.745,.008),FIT.finish(Color("#23323a"),.20))
	FIT.place_model(media,LAMP,Vector3(.21,.33,.21),Vector3(-.64,.495,.035))
	var glow := OmniLight3D.new()
	glow.position = Vector3(-.64,.79,.12)
	glow.light_color = Color("#ffd09a")
	glow.light_energy = .75
	glow.omni_range = 1.65
	media.add_child(glow)
	var scale_to_slot := media.scale
	var boxes: Array[AABB] = []
	for box: AABB in [AABB(Vector3(-.78,0,-.19),Vector3(1.56,.495,.38)),
			AABB(Vector3(-.70,.635,-.026),Vector3(1.40,.795,.06))]:
		boxes.append(AABB(box.position*scale_to_slot,box.size*scale_to_slot))
	home.nodes["base-123"].set_meta("furniture_collision",boxes)
	home.rebuild_body("base-123")

static func add_bouquet(cabinet: Node3D) -> void:
	var vase := MeshInstance3D.new()
	var ceramic := CylinderMesh.new()
	ceramic.bottom_radius = .073
	ceramic.top_radius = .055
	ceramic.height = .17
	vase.mesh = ceramic
	vase.position.y = CABINET_SIZE.y + ceramic.height*.5
	vase.material_override = FIT.finish(Color("#769790"),.38)
	cabinet.add_child(vase)
	var green := FIT.finish(Color("#516e42"),.85)
	var cream := FIT.finish(Color("#ffdfab"),.81)
	var pink := FIT.finish(Color("#cf7180"),.83)
	var pollen := FIT.finish(Color("#d79b39"),.76)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	var base := Vector3(0,.795,0)
	for i in 7:
		var angle := i*2.4
		var spread := sqrt(float(i)/6.0)*.11
		var tip := base + Vector3(cos(angle)*spread,.22-.012*i,sin(angle)*spread)
		var stem := MeshInstance3D.new()
		var rod := CylinderMesh.new()
		rod.top_radius = .003
		rod.bottom_radius = .004
		rod.height = base.distance_to(tip)
		rod.radial_segments = 6
		stem.mesh = rod
		stem.material_override = green
		stem.position = (base+tip)*.5
		stem.quaternion = Quaternion(Vector3.UP,(tip-base).normalized())
		cabinet.add_child(stem)
		for j in 6:
			var petal := MeshInstance3D.new()
			petal.mesh = sphere
			petal.material_override = pollen if j==5 else (pink if i%2 else cream)
			var turn := TAU*j/5.0+angle
			petal.position = tip if j==5 else tip+Vector3(sin(turn)*.019,.003,cos(turn)*.019)
			petal.rotation.y = turn
			petal.scale = Vector3(.022,.017,.023) if j==5 else Vector3(.028,.023,.043)
			cabinet.add_child(petal)

static func furniture(home: Home,id: String,size: Vector3) -> Node3D:
	var node: Node3D = home.nodes[id]
	FIT.hide_meshes(node)
	var carrier := Node3D.new()
	node.add_child(carrier)
	var dimensions := home.vector(home.originals[id].dimensions)
	carrier.scale = dimensions/size
	var bounds: Array[AABB] = [AABB(-Vector3(dimensions.x,0,dimensions.z)*.5,dimensions)]
	node.set_meta("furniture_collision",bounds)
	home.rebuild_body(id)
	return carrier
