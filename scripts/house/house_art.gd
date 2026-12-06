extends RefCounted

const PRINT := preload("res://assets/house/framed_print.gdshader")
const FINISH := preload("res://scripts/house/kitchen_finish.gd")
const PLACEMENTS := [
	["base-24", .085, 1, Vector2(.72,.57), 0],
	["base-24", .20, 1, Vector2(.47,.53), 2],
	["base-1", .19, -1, Vector2(.82,.64), 0],
	["base-34", -.29, 1, Vector2(.60,.48), 2],
	["base-37", .06, -1, Vector2(.65,.83), 1],
]

static func sync(home: Home, root: Node3D) -> void:
	sync_pantry_shelves(home, root)
	for index in PLACEMENTS.size():
		var spec: Array = PLACEMENTS[index]
		var wall: Dictionary = home.records.get(spec[0], {})
		var name := "Print%d" % index
		var frame := root.get_node_or_null(name) as Node3D
		if not home.rooms.structural_wall(wall):
			if frame != null:
				frame.hide()
			continue
		var size: Vector2 = spec[3]
		var span := home.openings.width(wall)
		var offset: float = spec[1] * span
		if frame == null:
			frame = make_frame(size, spec[4])
			frame.name = name
			root.add_child(frame)
		frame.visible = absf(offset) + size.x*.5 < span*.5 and not overlaps_cut(home, wall, offset, size)
		var yaw := 0.0 if int(spec[2]) > 0 else PI
		var at := Vector3(offset, 1.62, float(spec[2])*(home.openings.thickness(wall)*.5+.019))
		frame.transform = home.openings.wall_frame(wall) * Transform3D(Basis(Vector3.UP,yaw),at)

static func sync_pantry_shelves(home: Home, root: Node3D) -> void:
	var shelves := root.get_node_or_null("PantryShelves") as Node3D
	if shelves == null:
		shelves = preload("res://assets/kitchen/pantry_shelves.glb").instantiate()
		shelves.name = "PantryShelves"
		root.add_child(shelves)
	var wall: Dictionary = home.records["base-34"]
	var span := home.openings.width(wall)
	var offset := span*.14
	shelves.visible = home.rooms.structural_wall(wall) and span>2.5 and not overlaps_cut(home,wall,offset,Vector2(1.49,.8))
	shelves.transform = home.openings.wall_frame(wall)
	shelves.translate_object_local(Vector3(offset,1.20,home.openings.thickness(wall)*.5+.003))

static func overlaps_cut(home: Home, wall: Dictionary, offset: float, size: Vector2) -> bool:
	for row in home.records.values():
		if str(row.get("wall_id","")) == str(wall.id) and not bool(row.deleted):
			var center := float(row.wall_offset) * home.openings.width(wall)
			if absf(center-offset) < (float(row.w)+size.x)*.5+.035:
				return true
	return false

static func make_frame(size: Vector2, style: int) -> Node3D:
	var frame := Node3D.new()
	var wood := FINISH.finish(Color("#41352d"), .73)
	FINISH.add_box(frame, Vector3.ZERO, Vector3(size.x,size.y,.026), wood)
	var canvas := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size - Vector2(.054,.054)
	canvas.mesh = quad
	canvas.position.z = .014
	var ink := ShaderMaterial.new()
	ink.shader = PRINT
	ink.set_shader_parameter("print_style",style)
	canvas.material_override = ink
	frame.add_child(canvas)
	return frame
