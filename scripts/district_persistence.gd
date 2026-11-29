extends RefCounted
## The durable snapshot contains only values. Runtime nodes are discovered per capture/restore.

const Edit := preload("res://scripts/editable_world.gd")
const Checkpoint := preload("res://scripts/district_checkpoint.gd")
const SOLO_FILE := "district_state_solo"
const HOST_FILE := "district_state_host"

var world: Node
var host_profile: bool
var disk: RefCounted
var saved := {}
var elapsed := 0.0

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
	var registry = world.district_registry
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
