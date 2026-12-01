extends RefCounted
## Per-world metadata and runtime roots for WORLD. Initializers run on the main thread.

const OBJECT_ID := &"radion_object_id"
const STATE_VERSION := 1

var districts := {}
var state_by_district := {}

func register(id: StringName, bounds: AABB, origin: Vector3, neighbors: Array[StringName],
		connections: Dictionary, initialize: Callable) -> void:
	if id.is_empty() or districts.has(id) or not bounds.has_volume() or not initialize.is_valid():
		push_error("Invalid or duplicate district: " + String(id))
		return
	districts[id] = {
		"bounds": bounds, "origin": origin, "neighbors": neighbors.duplicate(),
		"connections": connections.duplicate(true), "initializer": initialize, "root": null, "parts": {},
	}

func initialize(id: StringName) -> Node3D:
	if not districts.has(id):
		return null
	var district: Dictionary = districts[id]
	if not is_instance_valid(district.root):
		var root: Node3D = district.initializer.call()
		if not is_instance_valid(root) or not root.is_inside_tree():
			push_error("District initializer did not attach a root: " + String(id))
			return null
		bind_object(root, id, &"root")
		district.root = root
	return district.root

func root_for(id: StringName) -> Node3D:
	var root: Variant = districts.get(id, {}).get("root")
	return root if is_instance_valid(root) else null

## Linked roots keep their original parents while the legacy snapshot is supported.
func link_part(id: StringName, part_id: StringName, part: Node3D) -> void:
	var parts: Dictionary = districts[id].parts
	if part_id == &"root" or is_instance_valid(parts.get(part_id)):
		push_error("Duplicate district part: %s/%s" % [id, part_id])
		return
	bind_object(part, id, part_id)
	parts[part_id] = part

func district_at(point: Vector3) -> StringName:
	if not point.is_finite():
		return &""
	for id: StringName in districts:
		if districts[id].bounds.has_point(point):
			return id
	return &""

static func bind_object(node: Node, district: StringName, id: StringName) -> void:
	assert(not district.is_empty() and not id.is_empty())
	node.set_meta(OBJECT_ID, "object:%s/%s" % [district, id])

## Payload ownership and disk serialization belong to the future district state owner.
func store_state(id: StringName, payload: Dictionary) -> void:
	assert(districts.has(id))
	state_by_district[id] = {"version": STATE_VERSION, "data": payload.duplicate(true)}

func state_for(id: StringName) -> Dictionary:
	return state_by_district.get(id, {}).duplicate(true)
