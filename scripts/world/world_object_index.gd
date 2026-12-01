extends RefCounted
## Identity is assigned while the base world is still unedited and before simulation.
## Authored IDs take precedence over fingerprints used to adopt the original editor snapshot.

const Registry := preload("res://scripts/world/district_registry.gd")
const INDEX_META := &"radion_world_object_index"

var by_node := {}
var by_id := {}
var conflicts := {}
var legacy_aliases := {}
var baselines := {}
var removed := {}
var snapshot_report := {}
var items := {}

func build(home: Node) -> void:
	for item_id in home.nodes:
		var node: Node = home.nodes[item_id]
		if is_instance_valid(node):
			var row: Dictionary = home.records.get(item_id, {})
			items[node] = "object:house/item/" + house_item_key(String(item_id), row)
	index_children(home, "world")
	items.clear()

static func house_item_key(record_id: String, row: Dictionary) -> String:
	return String(row.get("world_id", record_id)) if record_id.begins_with("build-") else record_id

func index_children(parent: Node, parent_id: String) -> void:
	var groups := {}
	for node in parent.get_children():
		# Renderer-only occluders have no editable geometry or persistent state.
		if node is OccluderInstance3D:
			continue
		var id := node_id(node, parent_id)
		if not groups.has(id):
			groups[id] = []
		groups[id].append(node)
	for id: String in groups:
		var nodes: Array = groups[id]
		if nodes.size() == 1 or nodes[0].has_meta(Registry.OBJECT_ID):
			for node: Node in nodes:
				bind(node, id)
			continue
		for node: Node in nodes:
			bind(node, id + "/" + subtree_key(node))

func bind(node: Node, id: String) -> void:
	if is_instance_valid(by_id.get(id)) or conflicts.has(id):
		conflicts[id] = conflicts.get(id, 1) + 1
		by_node.erase(by_id.get(id))
		by_id.erase(id)
	else:
		by_id[id] = node
		by_node[node] = id
	index_children(node, id)

func resolve(id: String) -> Node:
	var node: Variant = by_id.get(id)
	return node if is_instance_valid(node) else null

func unbind_branch(node: Node) -> void:
	for child in node.get_children():
		unbind_branch(child)
	if by_node.has(node):
		by_id.erase(by_node[node])
		by_node.erase(node)

func node_id(node: Node, parent_id: String) -> String:
	if items.has(node):
		return items[node]
	if node.has_meta(Registry.OBJECT_ID):
		return node.get_meta(Registry.OBJECT_ID)
	return "object:auto/" + (parent_id + "|" + local_key(node)).sha256_text().left(24)

func subtree_key(node: Node) -> String:
	var children: Array[String] = []
	for child in node.get_children():
		if not child is OccluderInstance3D:
			children.append(subtree_key(child))
	children.sort()
	return (local_key(node) + "|" + "|".join(children)).sha256_text().left(16)

func local_key(node: Node) -> String:
	var key := node.get_class()
	var script := node.get_script() as Script
	if script != null:
		key += "|" + script.resource_path
	# Generated @ names embed process-global sequence numbers.
	var node_name := String(node.name)
	if not node_name.begins_with("@"):
		return key + "|" + node_name
	if node is Node3D:
		key += "|" + str(node.transform)
	if node is MeshInstance3D and node.mesh != null:
		key += "|" + str(node.mesh.get_aabb())
		if node.material_override is StandardMaterial3D:
			key += "|" + str(node.material_override.albedo_color)
	elif node is MultiMeshInstance3D and node.multimesh != null:
		# The aggregate bounds come from RenderingServer and differ in headless.
		key += "|" + str(node.multimesh.instance_count)
		var source_mesh: Mesh = node.multimesh.mesh
		var finish: Material = node.material_override
		if source_mesh != null:
			key += "|" + str(source_mesh.get_aabb())
			if finish == null and source_mesh.get_surface_count() > 0:
				finish = source_mesh.surface_get_material(0)
		if finish is StandardMaterial3D:
			key += "|" + str(finish.albedo_color)
	elif node is CollisionShape3D and node.shape != null:
		key += "|" + node.shape.get_class()
		if node.shape is BoxShape3D:
			key += "|" + str(node.shape.size)
	elif node is Label3D:
		key += "|" + node.text
	return key
