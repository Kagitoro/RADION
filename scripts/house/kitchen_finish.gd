extends RefCounted

const CABINET_ID := "base-43"
const FLOOR_ID := "base-41"
const STOVE_ID := "base-44"
const TABLE := preload("res://assets/kitchen/dining_table/dining_table_1k.gltf")
const CHAIR := preload("res://assets/kitchen/dining_chair_02/dining_chair_02_1k.gltf")
const STOVE := preload("res://assets/kitchen/enamel_range.glb")

const SIDEBOARD_IDS := ["base-48","base-49"]
const SIDEBOARD_SIZE := Vector3(1.16,.76,.46)

static func arrange_sideboard(home: Home) -> void:
	var floor: Dictionary = home.records[FLOOR_ID]
	var back := float(floor.z)+float(floor.d)*.5
	for i in SIDEBOARD_IDS.size():
		var row: Dictionary = home.records[SIDEBOARD_IDS[i]]
		row.merge({"label":["Кухонная тумба с ящиками","Кухонная тумба для посуды"][i],
			"x":float(floor.x)+(i-.5)*SIDEBOARD_SIZE.x,"y":home.rooms.floor_surface(floor),
			"z":back-.35,"r":180.0,"w":SIDEBOARD_SIZE.x,"h":SIDEBOARD_SIZE.y,
			"d":SIDEBOARD_SIZE.z,"deleted":false},true)

static func update_appliances(home: Home) -> void:
	var floor: Dictionary = home.records[FLOOR_ID]
	var windows: Array[float] = []
	for row in home.records.values():
		if not bool(row.deleted) and row.get("wall_id","") == "base-35" and home.openings.kind(row) == "window":
			windows.append(float(row.x))
	if windows.size() == 2:
		var center := (windows[0]+windows[1])*.5
		for i in SIDEBOARD_IDS.size():
			var row: Dictionary = home.records[SIDEBOARD_IDS[i]]
			var offset := (i-.5)*SIDEBOARD_SIZE.x
			if absf(float(row.x)-float(floor.x)-offset)<.015 and absf(float(row.z)-float(floor.z)-float(floor.d)*.5+.35)<.02:
				row.x = center+offset
	var bin: Dictionary = home.records["base-54"]
	bin.merge({"label":"Педальное ведро","w":.36,"h":.54,"d":.39},true)
	if float(bin.z)>float(floor.z)+float(floor.d)*.5-.7:
		bin.r = 180.0
	var stove: Dictionary = home.records[STOVE_ID]
	var hood: Dictionary = home.records["base-51"]
	var origin := Vector2(float(stove.x),float(stove.z))
	if origin.distance_to(Vector2(float(hood.x),float(hood.z)))<.55:
		var offset := Vector2(0,.14).rotated(-deg_to_rad(float(stove.r)))
		hood.merge({"x":origin.x+offset.x,"z":origin.y+offset.y,"r":stove.r,"y":float(stove.y)+1.58},true)
	hood.merge({"label":"Вытяжка","w":.62,"h":.62,"d":.48},true)
	var panel: Dictionary = home.records["base-236"]
	if origin.distance_to(Vector2(float(panel.x),float(panel.z)))<.6:
		panel.deleted = true

static func build_sideboard(home: Home) -> void:
	var sage := finish(Color("#758575"),.78)
	var oak := finish(Color("#bf946a"),.62)
	var brass := finish(Color("#a08050"),.35,.60)
	var dark := finish(Color("#424a41"),.78)
	for i in SIDEBOARD_IDS.size():
		var id: String = SIDEBOARD_IDS[i]
		var root: Node3D = home.nodes[id]
		hide_meshes(root)
		var unit := Node3D.new()
		unit.name = "KitchenSideboard"
		root.add_child(unit)
		var dims := home.vector(home.originals[id].dimensions)
		unit.scale = dims/SIDEBOARD_SIZE
		add_box(unit,Vector3(0,.05,0),Vector3(1.09,.10,.37),dark)
		add_box(unit,Vector3(0,.408,0),Vector3(1.15,.636,.416),sage)
		add_box(unit,Vector3(0,.742,0),Vector3(1.16,.036,.46),oak)
		if i==0:
			for h in [.205,.413,.621]:
				add_box(unit,Vector3(0,h,.214),Vector3(1.125,.195,.026),sage)
				add_box(unit,Vector3(0,h+.043,.232),Vector3(.22,.014,.024),brass)
		else:
			for side in [-1,1]:
				add_box(unit,Vector3(side*.285,.41,.214),Vector3(.55,.61,.026),sage)
				add_box(unit,Vector3(side*.075,.52,.232),Vector3(.015,.11,.024),brass)
		root.set_meta("furniture_collision",[AABB(-Vector3(dims.x,0,dims.z)*.5,dims)])
		home.rebuild_body(id)

static func apply(home: Home) -> void:
	build_sideboard(home)
	var stove: Node3D = home.nodes.get(STOVE_ID)
	if stove != null:
		hide_meshes(stove)
		place_model(stove, STOVE, home.vector(home.originals[STOVE_ID].dimensions), Vector3.ZERO)
	for spec in [
		["base-51", preload("res://assets/kitchen/range_hood.glb")],
		["base-54", preload("res://assets/kitchen/pedal_bin.glb")],
	]:
		var slot: Node3D = home.nodes[spec[0]]
		hide_meshes(slot)
		var dims := home.vector(home.originals[spec[0]].dimensions)
		place_model(slot, spec[1], dims, Vector3.ZERO)
		slot.set_meta("furniture_collision", [AABB(-Vector3(dims.x,0,dims.z)*.5,dims)])
		home.rebuild_body(spec[0])
	var cabinet: Node3D = home.nodes.get(CABINET_ID)
	if cabinet != null:
		fit_cabinets(cabinet, home.vector(home.originals[CABINET_ID].dimensions))
		fit_stove_filler(home, cabinet, stove)
		var collision: Array[AABB] = []
		var inverse := cabinet.global_transform.affine_inverse()
		for part: MeshInstance3D in cabinet.get_node("KitchenCabinetry").find_children("*", "MeshInstance3D", true, false):
			collision.append((inverse * part.global_transform) * part.get_aabb())
		cabinet.set_meta("furniture_collision", collision)
		home.rebuild_body(CABINET_ID)
	var floor: Node3D = home.nodes.get(FLOOR_ID)
	if floor != null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
varying vec2 tile_position;
void vertex() {
	tile_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / 0.45;
}
void fragment() {
	vec2 tile = floor(tile_position);
	vec2 edge = min(fract(tile_position), 1.0 - fract(tile_position));
	float joint = smoothstep(0.006, 0.016, min(edge.x, edge.y));
	float shade = fract(sin(dot(tile, vec2(78.23, 45.91))) * 4385.79);
	vec3 ceramic = mix(vec3(0.28, 0.30, 0.29), vec3(0.39, 0.41, 0.39), shade);
	ALBEDO = mix(vec3(0.17, 0.18, 0.17), ceramic, joint);
	ROUGHNESS = 0.82;
}
"""
		var tile := ShaderMaterial.new()
		tile.shader = shader
		for mesh: MeshInstance3D in floor.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = tile

static func fit_stove_filler(home: Home, cabinet: Node3D, stove: Node3D) -> void:
	if stove == null or not stove.visible or not cabinet.visible:
		return
	if not cabinet.global_basis.orthonormalized().is_equal_approx(stove.global_basis.orthonormalized()):
		return
	var at := cabinet.to_local(stove.global_position)
	var size := home.vector(home.originals[CABINET_ID].dimensions)
	var stove_width: float = float(home.records[STOVE_ID].w)/cabinet.scale.x
	var gap := absf(at.x) - (size.x+stove_width)*.5
	if absf(at.z)>.09 or absf(at.y)>.05 or gap<.035 or gap>.50:
		return
	var side := signf(at.x)
	var width := gap-.014
	var x := side*(size.x*.5+width*.5)
	var filler := Node3D.new()
	filler.name = "StoveEndCabinet"
	cabinet.get_node("KitchenCabinetry").add_child(filler)
	# Use cabinet-local units, matching the adjacent fronts and worktop.
	filler.scale = Vector3.ONE/filler.get_parent().scale
	filler.position = filler.scale*Vector3(x,0,0)
	var green := finish(Color("#66756a"), .74)
	add_box(filler,Vector3(0,.51,.03),Vector3(width,.76,.66),green)
	add_box(filler,Vector3(0,.50,-.317),Vector3(width-.012,.73,.036),green)
	add_box(filler,Vector3(0,.91,0),Vector3(width,.052,.79),finish(Color("#dfd5bf"),.53))
	add_box(filler,Vector3(0,.066,.031),Vector3(width,.132,.58),finish(Color("#272a27"),.49))

static func fit_dining_set(home: Home) -> void:
	var table: Node3D = home.nodes.get("base-48")
	if table != null:
		hide_meshes(table)
		place_model(table, TABLE, home.vector(home.originals["base-48"].dimensions), Vector3.ZERO)
	var chairs: Node3D = home.nodes.get("base-49")
	if chairs != null:
		hide_meshes(chairs)
		var bounds: Array[AABB] = []
		for offset in [-.54, .54]:
			var size := Vector3(.47, .91, .46)
			var position := Vector3(offset, 0, 0)
			place_model(chairs, CHAIR, size, position, PI)
			bounds.append(AABB(position - Vector3(size.x, 0, size.z) / 2, size))
		set_chair_collision(home, "base-49", bounds)
	for index in range(59, 71):
		var id := "base-%d" % index
		var root: Node3D = home.nodes.get(id)
		if root == null:
			continue
		hide_meshes(root)
		var bounds: Array[AABB] = []
		if index in [59, 65]:
			var size := Vector3(.42, .91, .49)
			var position := Vector3(0, -.4475, 0)
			place_model(root, CHAIR, size, position)
			bounds.append(AABB(position - Vector3(size.x, 0, size.z) / 2, size))
		set_chair_collision(home, id, bounds)

static func set_chair_collision(home: Home, id: String, bounds: Array[AABB]) -> void:
	home.nodes[id].set_meta("furniture_collision", bounds)
	home.rebuild_body(id)

static func hide_meshes(root: Node3D) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		part.hide()

static func place_model(parent: Node3D, scene: PackedScene, size: Vector3, offset: Vector3, yaw := 0.0) -> void:
	var carrier := Node3D.new()
	carrier.position = offset
	carrier.rotation.y = yaw
	parent.add_child(carrier)
	var model := scene.instantiate() as Node3D
	carrier.add_child(model)
	var bounds := AABB()
	var inverse := model.global_transform.affine_inverse()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var local := (inverse * part.global_transform) * part.get_aabb()
		bounds = bounds.merge(local) if bounds.has_volume() else local
	if not bounds.has_volume():
		carrier.queue_free()
		return
	carrier.scale = size / bounds.size
	model.position = Vector3(-bounds.get_center().x, -bounds.position.y, -bounds.get_center().z)

static func fit_cabinets(root: Node3D, size: Vector3) -> void:
	hide_meshes(root)
	var kitchen := Node3D.new()
	kitchen.name = "KitchenCabinetry"
	root.add_child(kitchen)
	kitchen.scale = size / Vector3(3.30, 2.41, 0.80)
	var green := finish(Color("#66756a"), 0.74)
	var oak := finish(Color("#a87a53"), 0.68)
	var stone := finish(Color("#dfd5bf"), 0.53)
	var dark := finish(Color("#272a27"), 0.49)
	var metal := finish(Color("#aaa9a5"), 0.29, 0.85)
	var ceramic := finish(Color("#e1d9c8"), 0.43)
	var grout := finish(Color("#8e8880"), 0.92)
	add_box(kitchen, Vector3(0, .066, .031), Vector3(3.24, .132, .58), dark)
	for side in [-1, 1]:
		add_box(kitchen, Vector3(side * 1.025, .51, .030), Vector3(1.23, .76, .66), green)
	add_box(kitchen, Vector3(0, .435, .030), Vector3(.82, .61, .66), green)
	for i in range(5):
		var x := (i - 2) * .656
		add_box(kitchen, Vector3(x, .50, -.317), Vector3(.638, .73, .036), green)
		add_box(kitchen, Vector3(x + .16, .76, -.352), Vector3(.125, .017, .023), metal)
		add_box(kitchen, Vector3(x, 1.98, .19), Vector3(.638, .75, .405), oak)
		add_box(kitchen, Vector3(x, 1.98, -.022), Vector3(.638, .745, .028), oak)
		add_box(kitchen, Vector3(x + .17, 1.70, -.05), Vector3(.015, .10, .023), metal)
	# A real opening in the countertop for the inset sink.
	add_box(kitchen, Vector3(-1.02, .91, 0), Vector3(1.26, .052, .79), stone)
	add_box(kitchen, Vector3(1.02, .91, 0), Vector3(1.26, .052, .79), stone)
	for z in [-.332, .332]:
		add_box(kitchen, Vector3(0, .91, z), Vector3(.78, .052, .126), stone)
	add_box(kitchen, Vector3(0, .769, 0), Vector3(.75, .026, .517), metal)
	for side in [-1, 1]:
		add_box(kitchen, Vector3(side * .378, .847, 0), Vector3(.025, .158, .535), metal)
		add_box(kitchen, Vector3(0, .847, side * .254), Vector3(.756, .158, .025), metal)
	add_box(kitchen, Vector3(.16, 1.058, .319), Vector3(.034, .246, .034), metal)
	add_box(kitchen, Vector3(.16, 1.172, .222), Vector3(.034, .031, .211), metal)
	add_box(kitchen, Vector3(.16, 1.144, .124), Vector3(.034, .064, .034), metal)
	add_box(kitchen, Vector3(0, 1.268, .385), Vector3(3.30, .664, .020), grout)
	var backsplash := MultiMeshInstance3D.new()
	var tile := BoxMesh.new()
	tile.size = Vector3(.295, .160, .014)
	tile.material = ceramic
	var tiles := MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.mesh = tile
	tiles.instance_count = 44
	for row in range(4):
		for column in range(11):
			var center := Vector3((column - 5) * .30, 1.017 + row * .165, .369)
			tiles.set_instance_transform(row * 11 + column, Transform3D(Basis.IDENTITY, center))
	backsplash.multimesh = tiles
	kitchen.add_child(backsplash)

static func finish(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

static func add_box(parent: Node3D, center: Vector3, dimensions: Vector3, material: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.material_override = material
	mesh.position = center
	parent.add_child(mesh)
