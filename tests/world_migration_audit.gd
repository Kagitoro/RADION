extends SceneTree

## Read-only snapshot inventory for before/after structural migration.
func _initialize() -> void:
	var packed := ResourceLoader.load("res://city_editable.scn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		push_error("WORLD_AUDIT snapshot load failed")
		quit(1)
		return
	var root := packed.instantiate()
	if root == null:
		push_error("WORLD_AUDIT snapshot instantiation failed")
		quit(1)
		return
	var manifest: Dictionary = root.get_meta("radion_manifest", {})
	var nodes := 0
	var archived := 0
	var targets := {}
	var duplicate_targets := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		nodes += 1
		if node.has_meta("radion_archived_target"):
			archived += 1
		if node.has_meta("radion_target"):
			var id := String(node.get_meta("radion_target"))
			if targets.has(id):
				duplicate_targets += 1
			targets[id] = true
		for child in node.get_children():
			stack.append(child)
	var missing := 0
	for id in manifest:
		if not targets.has(String(id)):
			missing += 1
	print("WORLD_AUDIT nodes=%d manifest=%d targets=%d archived=%d duplicates=%d missing=%d root_children=%d" % [
		nodes, manifest.size(), targets.size(), archived, duplicate_targets, missing, root.get_child_count()])
	root.free()
	quit(0)
