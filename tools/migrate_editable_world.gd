extends SceneTree
## Migrates an explicitly selected snapshot into a new file. The input stays read-only.
## Run with --export-editable-world so the live tree is the unedited matching reference.

const Edit := preload("res://scripts/world/editable_world.gd")
const MANIFEST := &"radion_manifest"
const ARCHIVED := Edit.ARCHIVED

var game: Node
var city: Node3D
var object_index: RefCounted
var rows := {}
var claims := {}
var fingerprints := {}
var copied := {}
var manifest := {}
var additions := 0
var blocked := 0
var archive_count := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var source := argument("migration-source", Edit.SCENE_PATH)
	var report_path := argument("migration-report", "")
	var output := argument("migration-output", "")
	if ("--export-editable-world" not in OS.get_cmdline_user_args() or report_path.is_empty()
			or same_path(report_path, source) or same_path(report_path, Edit.SCENE_PATH)
			or (not output.is_empty() and (same_path(output, source) or same_path(output, Edit.SCENE_PATH)
				or same_path(output, report_path) or FileAccess.file_exists(output)))
			or FileAccess.file_exists(report_path)):
		push_error("Use --export-editable-world and distinct, unused paths for report and optional staged scene.")
		quit(2)
		return
	var packed := ResourceLoader.load(source, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		quit(2)
		return
	city = packed.instantiate() as Node3D
	if city == null or not city.has_meta(MANIFEST):
		push_error("Snapshot has no manifest.")
		quit(2)
		return
	manifest = city.get_meta(MANIFEST)
	change_scene_to_file("res://home.tscn")
	await scene_changed
	game = current_scene
	object_index = Edit.object_index(game)
	var nodes := Edit.snapshot_children(city)
	for node in nodes:
		if node.has_meta(ARCHIVED):
			archive_count += 1
		if node.has_meta(Edit.TARGET):
			var target := String(node.get_meta(Edit.TARGET))
			if not copied.has(target):
				copied[target] = []
			copied[target].append(node)
	for node in city.get_children():
		match_branch(node, game)
	for target: String in manifest:
		if not rows.has(target):
			row(target, "unresolved", "No snapshot node to prove identity (possible deletion).", null, true)
	for target: String in rows:
		var entry: Dictionary = rows[target]
		if not manifest.has(target):
			blocked += 1
		if entry.status == "recovered" and claims[entry.stable].size() > 1:
			entry.status = "ambiguous"
			entry.reason = "Several legacy targets claim the same stable ID."
			entry.stable = ""
	for node in nodes:
		if node.has_meta(Edit.TARGET) or node.has_meta(ARCHIVED) or node.owner != city:
			continue
		var parent := node.get_parent()
		if parent == city:
			additions += 1
		elif parent.has_meta(Edit.TARGET):
			additions += 1
			var entry: Dictionary = rows.get(String(parent.get_meta(Edit.TARGET)), {})
			if entry.get("status", "") not in ["recovered", "already_stable"]:
				blocked += 1
		elif parent.has_meta(ARCHIVED):
			additions += 1
			blocked += 1
	var counts := {"recovered": 0, "obsolete": 0, "ambiguous": 0, "unresolved": 0, "already_stable": 0}
	var legacy_lookup := {"matched_type": 0, "missing": 0, "wrong_type": 0}
	for entry: Dictionary in rows.values():
		counts[entry.status] += 1
		if entry.legacy_lookup in legacy_lookup:
			legacy_lookup[entry.legacy_lookup] += 1
		if entry.edited and entry.status not in ["recovered", "already_stable"]:
			blocked += 1
	var summary := {
		"version": 1, "source_sha256": FileAccess.get_sha256(source), "manifest_targets": manifest.size(),
		"counts": counts, "legacy_lookup": legacy_lookup, "added_objects": additions,
		"blocked_edits": blocked, "existing_archive_nodes": archive_count, "targets": rows,
	}
	var report_ok := write_report(report_path, summary)
	var result := OK if report_ok else ERR_CANT_CREATE
	if not output.is_empty() and blocked == 0 and result == OK:
		result = save_migration(output)
	print("EDITABLE_MIGRATION ", counts, " legacy=", legacy_lookup, " additions=", additions,
		" blocked_edits=", blocked, " result=", error_string(result))
	city.free()
	quit(0 if result == OK and blocked == 0 else 1)

func match_branch(preview: Node, live_parent: Node, parent_issue := "") -> void:
	if not preview.has_meta(Edit.TARGET):
		if preview.has_meta(ARCHIVED):
			for child in preview.get_children():
				match_branch(child, null)
		return
	var target := String(preview.get_meta(Edit.TARGET))
	var edited := has_override(preview)
	var live: Node
	if not manifest.has(target) or copied[target].size() != 1:
		row(target, "ambiguous", "Duplicate target or target outside the manifest.", preview, edited)
	elif target.begins_with("object:"):
		live = object_index.resolve(target)
		if live != null and live.get_class() == preview.get_class():
			row(target, "already_stable", "Stable ID resolves.", preview, edited, target)
		else:
			row(target, "unresolved", "Existing stable ID does not resolve to this node type.", preview, edited)
			live = null
	elif (preview.name == &"HouseOccluders" and preview.get_parent() == city) or preview is OccluderInstance3D or parent_issue == "obsolete":
		row(target, "obsolete", "Generated renderer-only occluder.", preview, edited)
	else:
		var candidates := candidates_for(preview, live_parent, target)
		if candidates.size() == 1:
			live = candidates[0]
			var stable: String = object_index.by_node.get(live, "")
			if stable.is_empty():
				row(target, "ambiguous", "Matched live node has no unique stable ID.", preview, edited)
			else:
				row(target, "recovered", "Unique record/name or exact base signature in verified parent.", preview, edited, stable)
				rows[target].legacy_misdirected = (rows[target].legacy_lookup == "matched_type"
					and Edit.resolve_legacy(game, target) != live)
		elif candidates.size() > 1 or parent_issue == "ambiguous":
			row(target, "ambiguous", "More than one exact candidate or parent is ambiguous.", preview, edited)
		else:
			row(target, "unresolved", "No provable matching object in the current generator.", preview, edited)
	for child in preview.get_children():
		match_branch(child, live, rows[target].status)

func candidates_for(preview: Node, live_parent: Node, target: String) -> Array[Node]:
	# Item roots are authored record IDs. Child indices are never identity evidence.
	if target.begins_with("item:") and target.ends_with("/"):
		var item_id := target.trim_prefix("item:").trim_suffix("/")
		var item: Node = game.nodes.get(item_id)
		if is_instance_valid(item) and item.get_class() == preview.get_class():
			return [item]
		var procedural: Array[Node] = []
		if item_id.begins_with("build-"):
			var base := fingerprint(preview, true)
			for id in game.records:
				var record: Dictionary = game.records[id]
				var candidate: Node = game.nodes.get(id)
				if record.has("world_id") and is_instance_valid(candidate) and fingerprint(candidate, false) == base:
					procedural.append(candidate)
		return procedural
	if live_parent == null:
		return []
	var matches: Array[Node] = []
	var expected := fingerprint(preview, true)
	for candidate in live_parent.get_children():
		if fingerprint(candidate, false) == expected:
			matches.append(candidate)
	if matches.size() < 2:
		return matches
	# A generic container can share its transform with another container.
	# Require two direct child signatures that are unique across all candidates.
	var ownership := {}
	for candidate in matches:
		for child in candidate.get_children():
			var key := fingerprint(child, false)
			if not ownership.has(key):
				ownership[key] = {}
			ownership[key][candidate] = true
	var witnesses := {}
	for child in preview.get_children():
		if not child.has_meta(Edit.TARGET):
			continue
		var key := fingerprint(child, true)
		var owners: Dictionary = ownership.get(key, {})
		if owners.size() == 1:
			var candidate: Node = owners.keys()[0]
			if not witnesses.has(candidate):
				witnesses[candidate] = {}
			witnesses[candidate][key] = true
	if witnesses.size() == 1:
		var winner: Node = witnesses.keys()[0]
		if witnesses[winner].size() >= 2:
			return [winner]
	return matches

func fingerprint(node: Node, preview: bool) -> String:
	if fingerprints.has(node):
		return fingerprints[node]
	var value := node.get_class()
	var node_name := String(node.name)
	var generated_prefix := "_" + value + "_"
	var generated := node_name.begins_with("@") or (node_name.begins_with(generated_prefix)
		and node_name.trim_prefix(generated_prefix).is_valid_int())
	if not generated:
		value += "|name=" + node_name
	else:
		if node is Node3D:
			var pose: Transform3D = node.get_meta(Edit.BASE_TRANSFORM, node.transform) if preview else node.transform
			value += "|base=" + str(pose)
		if node is MeshInstance3D and node.mesh != null:
			value += "|mesh=%s:%s" % [node.mesh.get_class(), node.mesh.get_aabb()]
		elif node is MultiMeshInstance3D and node.multimesh != null:
			value += "|batch=" + str(node.multimesh.instance_count)
		elif node is CollisionShape3D and node.shape != null:
			value += "|shape=%s:%s" % [node.shape.get_class(), node.shape.get_debug_mesh().get_aabb()]
		elif node is CollisionObject3D:
			var shapes: Array[String] = []
			for child in node.get_children():
				if child is CollisionShape3D:
					shapes.append(fingerprint(child, preview))
			shapes.sort()
			value += "|shapes=" + "|".join(shapes)
		elif node is Label3D:
			value += "|text=" + node.text
	fingerprints[node] = value
	return value

func row(target: String, status: String, reason: String, preview: Node, edited: bool, stable := "") -> void:
	var lookup := "not_legacy"
	if not target.begins_with("object:"):
		var original := Edit.resolve_legacy(game, target)
		if original == null:
			lookup = "missing"
		elif preview != null and original.get_class() != preview.get_class():
			lookup = "wrong_type"
		else:
			lookup = "matched_type"
	rows[target] = {"status": status, "reason": reason, "stable": stable, "edited": edited, "legacy_lookup": lookup,
		"snapshot_path": str(city.get_path_to(preview)) if preview != null else ""}
	if not stable.is_empty():
		if not claims.has(stable):
			claims[stable] = []
		claims[stable].append(target)

func has_override(node: Node) -> bool:
	if not node is Node3D:
		return false
	return (not node.has_meta(Edit.BASE_TRANSFORM) or not node.has_meta(Edit.BASE_VISIBLE)
		or not node.transform.is_equal_approx(node.get_meta(Edit.BASE_TRANSFORM))
		or node.visible != bool(node.get_meta(Edit.BASE_VISIBLE)))

func save_migration(output: String) -> Error:
	var next_manifest := {}
	for target: String in manifest:
		var entry: Dictionary = rows[target]
		for node: Node in copied.get(target, []):
			if entry.status in ["recovered", "already_stable"]:
				node.set_meta(Edit.TARGET, entry.stable)
				next_manifest[entry.stable] = manifest[target]
			else:
				node.set_meta(ARCHIVED, target)
				node.remove_meta(Edit.TARGET)
	city.set_meta(MANIFEST, next_manifest)
	var packed := PackedScene.new()
	var error := packed.pack(city)
	return ResourceSaver.save(packed, output, ResourceSaver.FLAG_COMPRESS) if error == OK else error

func write_report(path: String, report: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot create migration report: " + path)
		return false
	file.store_string(JSON.stringify(report, "\t") + "\n")
	return file.get_error() == OK

func argument(key: String, fallback: String) -> String:
	var prefix := "--" + key + "="
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return fallback

func same_path(first: String, second: String) -> bool:
	return ProjectSettings.globalize_path(first).simplify_path().to_lower() == ProjectSettings.globalize_path(second).simplify_path().to_lower()
