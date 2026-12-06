extends RefCounted

# The local origin of each authored fixture is its mounting point.
const FITTINGS := {
	"base-81": ["Душевая кабина",preload("res://assets/bathroom/shower.tscn"),Vector3(1.72,2.115,1.02)],
	"base-108": ["Шкаф для белья",preload("res://assets/bathroom/linen_cabinet.tscn"),Vector3(.51,1.85,.39)],
	"base-109": ["Корзина для белья",preload("res://assets/bathroom/basket.tscn"),Vector3(.38,.52,.38)],
	"base-110": ["Полотенцедержатель",preload("res://assets/bathroom/enamel_towel_ladder.glb"),Vector3(.64,.50,.13)],
	"base-111": ["Ведро с педалью",preload("res://assets/bathroom/waste_bin.tscn"),Vector3(.234,.31,.25)],
	"base-112": ["Держатель бумаги",preload("res://assets/bathroom/toilet_roll.tscn"),Vector3(.11,.12,.15)],
	"base-113": ["Черенок на табурете",preload("res://assets/bathroom/cutting_on_stool.glb"),Vector3(.36,.92,.36)],
	"base-114": ["Тканый коврик",preload("res://assets/bathroom/bath_mat.tscn"),Vector3(1.01,.043,.54)],
}
const TOILET := preload("res://assets/bathroom/toilet_radion.glb")
const VANITY := preload("res://assets/bathroom/birch_washstand.glb")
const SOAP := preload("res://assets/bathroom/soap_dispenser.glb")
const FINISH := preload("res://scripts/house/kitchen_finish.gd")
const TILE := preload("res://assets/house/interior_tile.gdshader")

static func apply(home: Home) -> void:
	finish_entry(home)
	preload("res://scripts/house/living_room.gd").furnish(home)
	remove_details(home, ["base-122", "base-125", "base-134"])
	finish_bathroom(home)
	install_fittings(home)
	replace_fixture(home,"base-83",TOILET,Vector3(.64,.78,.42))
	var vanity := replace_fixture(home,"base-84",VANITY,Vector3(.49,.93,.88))
	if vanity != null:
		place_mesh(vanity,SOAP,Vector3(.077,.145,.077),Vector3(-.085,.75,.32),0.0,false)
		place_mesh(vanity,preload("res://assets/bathroom/toothbrushes.tscn"),Vector3(.068,.192,.068),Vector3(-.09,.75,-.31),0.0,false)
		remove_details(home,["base-88","base-89","base-99","base-100","base-101","base-102","base-103","base-104","base-105"])
	remove_details(home,["base-82","base-87","base-91"])

static func arrange(home: Home) -> void:
	var room: Dictionary = home.records["base-40"]
	var plus_x := float(room.x)+float(room.w)*.5
	var minus_x := float(room.x)-float(room.w)*.5
	var back := float(room.z)+float(room.d)*.5
	var front := float(room.z)-float(room.d)*.5
	var floor_y := home.rooms.floor_surface(room)
	var locations := {
		"base-81": Vector4(float(room.x)+.07,0,back-.63,0),
		"base-108": Vector4(plus_x-.33,0,back-.81,-90),
		"base-109": Vector4(plus_x-.34,0,front+.63,0),
		"base-110": Vector4(plus_x-.125,1.32,(front+back)*.5,-90),
		"base-111": Vector4(minus_x+.32,0,float(home.records["base-84"].z)-.58,0),
		"base-112": Vector4(minus_x+.125,.74,float(home.records["base-83"].z)+.36,90),
		"base-113": Vector4(minus_x+.44,0,back-.40,0),
		"base-114": Vector4(float(room.x)+.07,0,back-1.56,0),
	}
	for id in FITTINGS:
		var row: Dictionary = home.records[id]
		var at: Vector4 = locations[id]
		var size: Vector3 = FITTINGS[id][2]
		if id == "base-81":
			size.x = 1.04
		row.merge({"label":FITTINGS[id][0],"x":at.x,"y":floor_y+at.y,"z":at.z,
			"r":at.w,"w":size.x,"h":size.y,"d":size.z,"deleted":false,"room_owner":"bath"},true)

static func separate_shower_and_toilet(home: Home) -> void:
	var room: Dictionary = home.records["base-40"]
	var right := float(room.x)-float(room.w)*.5
	var left := float(room.x)+float(room.w)*.5
	var depth := float(room.d)
	var front := float(room.z)-depth*.5
	var back := front+depth
	var shower_x := left-.63
	var toilet_z := front+depth*.21
	var vanity_z := front+depth*.57
	var vanity_delta := vanity_z-float(home.records["base-84"].z)
	for id in ["base-84","base-85","base-91","base-106","base-107"]:
		home.records[id].z = float(home.records[id].z)+vanity_delta
	for spec in [
		["base-81",shower_x,back-.63],["base-114",shower_x,back-1.55],
		["base-83",right+.48,toilet_z],["base-112",right+.125,toilet_z+.29],
		["base-111",right+.32,vanity_z+.60],["base-108",left-.33,front+.47],
		["base-109",left-.33,front+depth*.40],["base-110",left-.125,front+depth*.48],
	]:
		var row: Dictionary = home.records[spec[0]]
		row.x = spec[1]
		row.z = spec[2]

static func place_bath_plant(home: Home) -> void:
	var room: Dictionary = home.records["base-40"]
	var plant: Dictionary = home.records["base-113"]
	plant.merge({"x":float(room.x)-float(room.w)*.5+.44,"y":home.rooms.floor_surface(room),
		"z":float(room.z)+float(room.d)*.5-.40,"r":0.0,"label":FITTINGS["base-113"][0],
		"w":.36,"h":.92,"d":.36,"deleted":false,"room_owner":"bath"},true)
	home.records["base-91"].deleted = true

static func widen_shower(home: Home) -> void:
	var row: Dictionary = home.records["base-81"]
	var old_width := float(row.w)
	# Keep the edge against the wall fixed when upgrading the old footprint.
	var width := old_width*1.72/1.04
	var shift := (width-old_width)*.5
	row.x = float(row.x)-cos(deg_to_rad(float(row.r)))*shift
	row.z = float(row.z)+sin(deg_to_rad(float(row.r)))*shift
	row.w = width

static func install_fittings(home: Home) -> void:
	for id in FITTINGS:
		var slot: Node3D = home.nodes[id]
		FINISH.hide_meshes(slot)
		var model := (FITTINGS[id][1] as PackedScene).instantiate() as Node3D
		slot.add_child(model)
		model.scale = home.vector(home.originals[id].dimensions)/Vector3(FITTINGS[id][2])
		if id == "base-81":
			var leaf := model.get_node("ShowerDoor/Leaf") as AnimatableBody3D
			var aim := model.get_node("CabinAim") as Area3D
			slot.set_meta("interaction_door", slot.get_path_to(leaf.get_parent()))
			var sync_visibility := func():
				leaf.collision_layer = 1 if slot.is_visible_in_tree() else 0
				aim.collision_layer = 256 if slot.is_visible_in_tree() else 0
			slot.visibility_changed.connect(sync_visibility)
			sync_visibility.call()
		var collision: Array[AABB] = []
		for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if id == "base-114" or (id == "base-81" and part.name not in ["Tray","BackPanel","GlassSide","ReturnGlass"]):
				continue
			if id in ["base-108","base-109","base-111"] and part.name not in ["Carcass","Foot","WovenBasket","Bin","Lid"]:
				continue
			collision.append((slot.global_transform.affine_inverse()*part.global_transform)*part.get_aabb())
		if id != "base-114":
			slot.set_meta("furniture_collision",collision)
		home.rebuild_body(id)
	var mirror: Node3D = home.nodes["base-85"]
	FINISH.hide_meshes(mirror)
	place_mesh(mirror,preload("res://assets/bathroom/round_mirror.glb"),Vector3(.041,.67,.67)/mirror.scale,
		Vector3(.061,.06,0)/mirror.scale,0.0,false)
	var reflection := ReflectionProbe.new()
	reflection.size = Vector3(2.4,2.5,2.4)
	reflection.origin_offset = Vector3(.36,0,0)
	reflection.box_projection = true
	reflection.enable_shadows = true
	mirror.add_child(reflection)
	reflection.scale = Vector3.ONE / mirror.scale
	reflection.position = Vector3(.08,.40,0)/mirror.scale
	var shelf: Node3D = home.nodes["base-106"]
	for mesh: MeshInstance3D in shelf.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = FINISH.finish(Color("#b69570"),.74)
	var bar: Node3D = home.nodes["base-107"]
	var mirror_glow := OmniLight3D.new()
	mirror_glow.name = "MirrorLight"
	bar.add_child(mirror_glow)
	mirror_glow.position = Vector3(.09,-.025,0)
	mirror_glow.light_color = Color("#ffe1b5")
	mirror_glow.light_energy = .80
	mirror_glow.omni_range = 1.65

static func finish_entry(home: Home) -> void:
	var hall_tile := tile(Color("#897a6e"), Vector2(.44, .44))
	finish_floor(home, "base-39", hall_tile)
	finish_floor(home, "copy-godot-732106-19", hall_tile)
	# Reuse the editor slot beside the hall wall and leave the entry path open.
	var console: Node3D = home.nodes.get("base-75")
	if console == null or bool(home.records["base-75"].deleted):
		return
	FINISH.hide_meshes(console)
	var size := home.vector(home.originals["base-75"].dimensions)
	var wood := FINISH.finish(Color("#8a5939"), .68)
	var frame := FINISH.finish(Color("#302d2a"), .63)
	FINISH.add_box(console, Vector3(0, size.y*.95, 0), size * Vector3(1, .10, 1), wood)
	FINISH.add_box(console, Vector3(0, size.y*.24, 0), size * Vector3(.91, .065, .92), wood)
	FINISH.add_box(console, Vector3(0, size.y*.82, 0), size * Vector3(.98, .17, .97), wood)
	FINISH.add_box(console, Vector3(0, size.y*.82, size.z*.49), Vector3(.15,.019,.025), frame)
	for x in [-.42, .42]:
		for z in [-.39, .39]:
			FINISH.add_box(console, Vector3(x, .42, z)*size, size*Vector3(.085, .84, .085), frame)
	var floor: Node3D = home.nodes.get("base-39")
	if floor != null:
		var dimensions := home.vector(home.originals["base-39"].dimensions)
		FINISH.add_box(floor, Vector3(-dimensions.x*.28,.009,0), Vector3(2.20,.012,.92), FINISH.finish(Color("#57564f"),.98))

static func finish_bathroom(home: Home) -> void:
	var floor: Node3D = home.nodes.get("base-40")
	if floor == null:
		return
	finish_floor(home, "base-40", tile(Color("#989081"), Vector2(.55, .55)))
	remove_details(home, ["base-80", "base-86"])
	var dimensions := home.vector(home.originals["base-40"].dimensions)
	var half_width := dimensions.x*.5 - .10
	var half_depth := dimensions.z*.5 - .10
	var height := 2.59
	var wall_tile := ShaderMaterial.new()
	wall_tile.shader = preload("res://assets/house/bath_limewash.gdshader")
	for side in [-1, 1]:
		FINISH.add_box(floor, Vector3(side*half_width, height*.5, 0), Vector3(.014, height, 2*half_depth), wall_tile)
	FINISH.add_box(floor, Vector3(0, height*.5, half_depth), Vector3(2*half_width, height, .014), wall_tile)

static func finish_floor(home: Home, id: String, material: ShaderMaterial) -> void:
	var floor: Node3D = home.nodes.get(id)
	if floor == null:
		return
	material.set_shader_parameter("floor_finish", true)
	for mesh: MeshInstance3D in floor.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = material

static func tile(color: Color, spacing: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TILE
	material.set_shader_parameter("tile_color", color)
	material.set_shader_parameter("tile_size", spacing)
	return material

static func replace_fixture(home: Home, id: String, asset: PackedScene, size: Vector3,
		yaw := 0.0, floating := false) -> Node3D:
	var record: Dictionary = home.records.get(id,{})
	var original: Node3D = home.nodes.get(id)
	if original == null or record.is_empty() or bool(record.deleted):
		return null
	for mesh: MeshInstance3D in original.find_children("*","MeshInstance3D",true,false):
		mesh.hide()
	record.w = size.x
	record.h = size.y
	record.d = size.z
	var floor: Dictionary = home.records.get("base-40",{})
	if not floor.is_empty():
		record.y = home.rooms.floor_surface(floor)
	home.apply_item(id)
	var carrier := Node3D.new()
	carrier.name = "ImportedFixture"
	original.add_child(carrier)
	carrier.scale = Vector3.ONE / original.scale
	place_mesh(carrier,asset,size,Vector3.ZERO,yaw,floating)
	return carrier

static func place_mesh(parent: Node3D, asset: PackedScene, size: Vector3,
		offset: Vector3, yaw: float, floating: bool) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = offset
	var model := asset.instantiate() as Node3D
	holder.add_child(model)
	model.rotation.y = yaw
	var inverse := holder.global_transform.affine_inverse()
	var bounds := AABB()
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var part := (inverse*mesh.global_transform)*mesh.get_aabb()
		bounds = bounds.merge(part) if bounds.has_volume() else part
	if not bounds.has_volume():
		return
	if floating:
		bounds.size.y = bounds.end.y
		bounds.position.y = 0.0
	holder.scale = size/bounds.size
	model.position = Vector3(-bounds.get_center().x,-bounds.position.y,-bounds.get_center().z)

static func remove_details(home: Home, ids: Array[String]) -> void:
	for id in ids:
		if home.records.has(id):
			home.records[id].deleted = true
			home.apply_item(id)
