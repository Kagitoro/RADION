extends RefCounted
## Editor snapshots carry only changes back to the generated gameplay scene.

const SCENE_PATH := "res://city_editable.scn"
const TARGET := &"radion_target"
const BASE_TRANSFORM := &"radion_base_transform"
const BASE_VISIBLE := &"radion_base_visible"
const ADDITION := &"radion_snapshot_addition"
const ARCHIVED := &"radion_archived_target"
const ObjectIndex := preload("res://scripts/world/world_object_index.gd")

static func object_index(home: Node) -> ObjectIndex:
	if not home.has_meta(ObjectIndex.INDEX_META):
		var index := ObjectIndex.new()
		index.build(home)
		home.set_meta(ObjectIndex.INDEX_META, index)
	return home.get_meta(ObjectIndex.INDEX_META)

static func target_for(home: Node, node: Node) -> String:
	return object_index(home).by_node.get(node, "")

static func resolve(home: Node, target: String) -> Node:
	var index := object_index(home)
	if target.begins_with("object:"):
		return index.resolve(target)
	if index.legacy_aliases.has(target):
		var legacy_node: Variant = index.legacy_aliases[target]
		return legacy_node if is_instance_valid(legacy_node) else null
	var legacy := resolve_legacy(home, target)
	index.legacy_aliases[target] = legacy
	return legacy

static func resolve_legacy(home: Node, target: String) -> Node:
	var pieces := target.split("/")
	var node: Node = home
	if pieces[0].begins_with("item:"):
		node = home.nodes.get(pieces[0].trim_prefix("item:"))
	elif pieces[0] != "tree:":
		return null
	for piece in pieces.slice(1):
		if piece.is_empty():
			continue
		if not piece.is_valid_int():
			return null
		var index := piece.to_int()
		if not is_instance_valid(node) or index < 0 or index >= node.get_child_count():
			return null
		node = node.get_child(index)
	return node

static func apply(home: Node) -> void:
	if "--export-editable-world" in OS.get_cmdline_user_args() or not ResourceLoader.exists(SCENE_PATH):
		return
	var scene := ResourceLoader.load(SCENE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if scene == null:
		push_error("Cannot load editable city scene.")
		return
	var edited := scene.instantiate() as Node3D
	apply_snapshot(home, edited)
	edited.free()

## Applies an unpacked snapshot. The caller owns the temporary root.
static func apply_snapshot(home: Node, edited: Node3D) -> Dictionary:
	var index := object_index(home)
	var present := {}
	var additions: Array[Node] = []
	var duplicates := {}
	var archived := 0
	# The packed root is intentionally kept outside the live tree. Scripts on
	# authored additions enter the tree only when their real parent is known.
	for node in snapshot_children(edited):
		if node.has_meta(ARCHIVED):
			archived += 1
			continue
		if node.has_meta(TARGET):
			var target := String(node.get_meta(TARGET))
			if present.has(target):
				duplicates[target] = true
			else:
				present[target] = node
		elif node.owner == edited and (node.get_parent() == edited or node.get_parent().has_meta(TARGET)):
			additions.append(node)
	var manifest: Dictionary = edited.get_meta("radion_manifest", {})
	var live_targets := {}
	var unresolved := 0
	var mismatched := 0
	for target in manifest:
		if duplicates.has(target):
			continue
		var live := resolve(home, target)
		if live == null:
			unresolved += 1
		elif present.has(target) and live.get_class() != present[target].get_class():
			mismatched += 1
		else:
			live_targets[target] = live
	var changed := 0
	for target in manifest:
		var live: Variant = live_targets.get(target)
		if not is_instance_valid(live):
			continue
		var node: Node = present.get(target)
		if node == null:
			index.removed[live] = true
			remove_target(home, live)
			changed += 1
			continue
		if node is Node3D and live is Node3D:
			var original: Transform3D = node.get_meta(BASE_TRANSFORM)
			var moved: bool = not node.transform.is_equal_approx(original)
			var visibility_changed: bool = node.visible != bool(node.get_meta(BASE_VISIBLE))
			if (moved or visibility_changed) and not index.baselines.has(live):
				index.baselines[live] = [live.transform, live.visible]
			if moved:
				apply_transform(home, live, node.transform)
				changed += 1
			if visibility_changed:
				live.visible = node.visible
				if not node.visible:
					remove_target(home, live)
				changed += 1
	var appended := 0
	for addition in additions:
		var parent := addition.get_parent()
		var live_parent: Variant = home
		if parent.has_meta(TARGET):
			live_parent = live_targets.get(String(parent.get_meta(TARGET)))
		if is_instance_valid(live_parent):
			addition.owner = null
			addition.reparent(live_parent, false)
			addition.set_meta(ADDITION, true)
			index.bind(addition, index.node_id(addition, index.by_node.get(live_parent, "world")))
			appended += 1
	home.scene_finish.sync_ceilings()
	if changed > 0 or appended > 0:
		print("EDITABLE_WORLD applied=", changed, " additions=", appended)
	index.snapshot_report = {"changed": changed, "additions": appended, "unresolved": unresolved,
		"mismatched": mismatched, "duplicates": duplicates.size(), "archived": archived}
	return index.snapshot_report

static func snapshot_children(root: Node) -> Array[Node]:
	var children: Array[Node] = []
	for child in root.get_children():
		children.append(child)
		children.append_array(snapshot_children(child))
	return children

static func apply_transform(home: Node, live: Node3D, pose: Transform3D) -> void:
	for id in home.nodes:
		if home.nodes[id] != live:
			continue
		var record: Dictionary = home.records[id]
		var position := pose.origin
		var size: Vector3 = home.vector(record.dimensions) * pose.basis.get_scale()
		record.x = position.x
		record.y = position.y
		record.z = position.z
		record.r = rad_to_deg(pose.basis.get_euler().y)
		record.w = size.x
		record.h = size.y
		record.d = size.z
		home.apply_item(id)
		return
	live.transform = pose

static func remove_target(home: Node, live: Node) -> void:
	for id in home.nodes:
		if home.nodes[id] == live:
			home.records[id].deleted = true
			home.apply_item(id)
			return
	if live is Node3D:
		live.hide()
	live.process_mode = Node.PROCESS_MODE_DISABLED
	for node in [live] + live.find_children("*", "", true, false):
		if node is CollisionObject3D:
			node.collision_layer = 0
			node.collision_mask = 0
