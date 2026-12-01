extends RefCounted
## The durable snapshot contains only values. Runtime nodes are discovered per capture/restore.

const Edit := preload("res://scripts/world/editable_world.gd")
const Checkpoint := preload("res://scripts/persistence/district_checkpoint.gd")
const SOLO_FILE := "district_state_solo"
const HOST_FILE := "district_state_host"
const ACTOR_STATE_VERSION := 1

var world: Node
var host_profile: bool
var disk: RefCounted
var saved := {}
var elapsed := 0.0
var actors := {}

func _init(city: Node, hosting: bool, base_path: String) -> void:
	world = city
	host_profile = hosting
	disk = Checkpoint.new(base_path)

func can_write() -> bool:
	return WalkSession.active == host_profile and (not host_profile or world.multiplayer.is_server())

func start() -> void:
	if not can_write():
		return
	var loaded: Dictionary = disk.load_checkpoint()
	for id in loaded:
		if world.district_registry.districts.has(StringName(id)) and loaded[id] is Dictionary:
			world.district_registry.store_state(StringName(id), loaded[id])
	restore()
	saved = capture()

func tick(delta: float) -> void:
	elapsed += delta
	if elapsed >= 5.0:
		elapsed = 0.0
		checkpoint()

func checkpoint() -> Error:
	if not can_write():
		return ERR_UNAUTHORIZED
	var payload := capture()
	if payload == saved:
		return OK
	var error: Error = disk.save_checkpoint(payload)
	if error == OK:
		saved = payload
	return error

func door_targets() -> Dictionary:
	var doors := {}
	for door in world.get_tree().get_nodes_in_group("map_doors"):
		if not world.home.is_ancestor_of(door):
			continue
		var id := String(door.get_meta("radion_object_id", ""))
		if id.is_empty():
			id = Edit.target_for(world.home, door)
		if not id.is_empty():
			doors[id] = door
	return doors

func crates() -> Dictionary:
	var game = world.home.night_game
	return {"object:house/equipment/subwoofer": game.speaker_box,
		"object:house/equipment/deck": game.deck_crate, "object:house/equipment/laptop": game.laptop_crate}

func capture() -> Dictionary:
	if not can_write():
		return {}
	var registry = world.district_registry
	var data := {}
	for id in registry.districts:
		data[id] = registry.state_for(id).get("data", {})
	var doors := door_targets()
	for id in doors:
		var door: Node3D = doors[id]
		var district: StringName = registry.district_at(door.global_position)
		if not district.is_empty():
			data[district][id] = door.opened
	var delivery = world.delivery
	if is_instance_valid(delivery):
		capture_equipment(data, delivery)
	var fight: Dictionary = world.home.party.events.fight_snapshot()
	if fight.is_empty():
		data[world.HOUSE].erase(PartyEvents.FIGHT_STATE_KEY)
	else:
		data[world.HOUSE][PartyEvents.FIGHT_STATE_KEY] = fight
	for actor in actors.values():
		var record := actor_record(actor)
		if not record.is_empty():
			data[actor.district][actor.id] = record
	for id in data:
		registry.store_state(id, data[id])
	return data

func capture_equipment(data: Dictionary, delivery: Node3D) -> void:
	var skyline: Dictionary = data[world.SKYLINE]
	if valid_pose(delivery.truck.global_transform):
		skyline["object:skyline/pickup"] = [delivery.truck.global_transform, delivery.open]
	for i in delivery.cargo.size():
		var item: Node3D = delivery.cargo[i]
		if i != delivery.held and valid_pose(item.global_transform):
			skyline[String(item.get_meta("radion_object_id"))] = [item.global_transform, delivery.cargo_slots[i]]
	if not host_profile:
		var equipment := crates()
		for id in equipment:
			var crate = equipment[id]
			if is_instance_valid(crate) and not crate.carried():
				var on_truck: bool = crate.get_parent() == delivery.truck
				var pose: Transform3D = crate.transform if on_truck else crate.global_transform
				if crate is DeckCrate and crate.deployed():
					on_truck = false
					pose = crate.content.global_transform
					pose.origin.y -= crate.lift
				if (on_truck and pose.is_finite() and pose.origin.length() < 8.0) or valid_pose(pose):
					data[world.HOUSE][id] = [pose, crate.deployed(), on_truck]

func restore_doors(only_district := &"") -> void:
	if not can_write():
		return
	var registry = world.district_registry
	var doors := door_targets()
	for id in doors:
		var door: Node3D = doors[id]
		var district: StringName = registry.district_at(door.global_position)
		if not only_district.is_empty() and district != only_district:
			continue
		var value = registry.state_for(district).get("data", {}).get(id)
		if value is bool:
			door.set_open(value)

func restore() -> void:
	if not can_write():
		return
	restore_doors()
	for actor in actors.values():
		apply_actor(actor)
	var registry = world.district_registry
	var house: Dictionary = registry.state_for(world.HOUSE).get("data", {})
	var fight = house.get(PartyEvents.FIGHT_STATE_KEY)
	if fight is Dictionary:
		world.home.party.events.restore_fight(fight)
	var delivery = world.delivery
	if not is_instance_valid(delivery):
		return
	var skyline: Dictionary = registry.state_for(world.SKYLINE).get("data", {})
	var truck = skyline.get("object:skyline/pickup")
	if truck is Array and truck.size() == 2 and valid_pose(truck[0]) and truck[1] is bool:
		delivery.truck.global_transform = truck[0]
		delivery.set_bed(truck[1])
	var used_slots := []
	for i in delivery.cargo.size():
		var item: Node3D = delivery.cargo[i]
		var record = skyline.get(String(item.get_meta("radion_object_id")))
		if record is Array and record.size() == 2 and valid_pose(record[0]) and record[1] is int and record[1] in [-1, 0, 1]:
			item.global_transform = record[0]
			delivery.cargo_slots[i] = record[1] if not used_slots.has(record[1]) else -1
			if record[1] >= 0:
				used_slots.append(record[1])
	delivery.update_cargo()
	if not host_profile:
		restore_equipment(registry.state_for(world.HOUSE).get("data", {}))

func restore_equipment(state: Dictionary) -> void:
	var equipment := crates()
	var truck = world.delivery.truck
	for id in equipment:
		var item = equipment[id]
		var record = state.get(id)
		if not is_instance_valid(item) or not record is Array or record.size() != 3 or not record[1] is bool or not record[2] is bool:
			continue
		var pose = record[0]
		if record[2]:
			if not pose is Transform3D or not pose.is_finite() or pose.origin.length() >= 8.0:
				continue
			pose = truck.global_transform * pose
		if valid_pose(pose):
			item.place_at(pose, record[1], truck if record[2] else null)

func valid_pose(value: Variant) -> bool:
	return (value is Transform3D and value.is_finite() and absf(value.basis.determinant()) > .001
		and not world.district_registry.district_at(value.origin).is_empty())

## Factories create a detached actor with capture_district_state / restore_district_state.
## The actor owns its internal lifecycle and versions its payload independently.
func register_actor(district: StringName, key: StringName, parent: Node3D, factory: Callable) -> Node3D:
	if not can_write() or key.is_empty() or not factory.is_valid() or not is_instance_valid(parent):
		return null
	var registry = world.district_registry
	var id := "object:%s/actor/%s" % [district, key]
	if not registry.districts.has(district) or actors.has(id):
		return null
	var actor := {"id": id, "key": key, "district": district, "parent": parent, "factory": factory, "node": null}
	if not mount_actor(actor):
		return null
	actors[id] = actor
	return actor.node

func mount_actor(actor: Dictionary) -> bool:
	if not is_instance_valid(actor.parent) or not actor.factory.is_valid():
		return false
	var node = actor.factory.call()
	if not node is Node or node.get_parent() != null:
		return false
	if not node is Node3D or not node.has_method("capture_district_state") or not node.has_method("restore_district_state"):
		node.free()
		return false
	world.district_registry.bind_object(node, actor.district, StringName("actor/" + String(actor.key)))
	actor.node = node
	actor.parent.add_child(node)
	apply_actor(actor)
	return true

func apply_actor(actor: Dictionary) -> void:
	if not is_instance_valid(actor.node):
		return
	var data: Dictionary = world.district_registry.state_for(actor.district).get("data", {})
	var record = data.get(actor.id)
	if (record is Dictionary and record.get("version") == ACTOR_STATE_VERSION and valid_pose(record.get("pose"))
			and world.district_registry.district_at(record.pose.origin) == actor.district
			and record.get("payload") is Dictionary and value_payload(record.payload)):
		actor.node.global_transform = record.pose
		actor.node.restore_district_state(record.payload.duplicate(true))

func actor_record(actor: Dictionary) -> Dictionary:
	var node = actor.node
	if (not is_instance_valid(node) or not node.is_inside_tree() or not node.global_transform.is_finite()
			or absf(node.global_basis.determinant()) <= .001):
		return {}
	if world.district_registry.district_at(node.global_position) != actor.district:
		return {}
	var payload = node.capture_district_state()
	if not payload is Dictionary or not value_payload(payload):
		return {}
	return {"version": ACTOR_STATE_VERSION, "pose": node.global_transform, "payload": payload.duplicate(true)}

func value_payload(value: Variant, depth := 0) -> bool:
	if depth > 16:
		return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_ARRAY:
			for item in value:
				if not value_payload(item, depth + 1):
					return false
		TYPE_DICTIONARY:
			for key in value:
				if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or not value_payload(value[key], depth + 1):
					return false
		_:
			return false
	return true

func owns_stream_actor(node: Node, parent: Node) -> bool:
	for actor in actors.values():
		if actor.parent == parent and is_instance_valid(actor.node):
			if actor.node == node or actor.node.is_ancestor_of(node):
				return true
	return false

func capture_stream_actors(parent: Node) -> bool:
	var records := {}
	for actor in actors.values():
		if actor.parent != parent:
			continue
		if not can_write():
			return false
		var record := actor_record(actor)
		if record.is_empty():
			return false
		records[actor.id] = record
	for id in records:
		var district: StringName = actors[id].district
		var data: Dictionary = world.district_registry.state_for(district).get("data", {})
		data[id] = records[id]
		world.district_registry.store_state(district, data)
	return true

func restore_stream_actors(parent: Node) -> void:
	if not can_write():
		return
	for actor in actors.values():
		if actor.parent == parent and (not is_instance_valid(actor.node) or actor.node.get_parent() != parent):
			if not mount_actor(actor):
				push_error("Could not recreate district actor " + actor.id)
