extends SceneTree

const Checkpoint := preload("res://scripts/persistence/district_checkpoint.gd")

func _initialize() -> void:
	var base := "user://smoke_test/persistence_migration_"
	DirAccess.make_dir_recursive_absolute("user://smoke_test")
	var legacy := base + "legacy"
	var solo := base + "solo"
	var host := base + "host"
	var paths: Array[String] = []
	for name in [legacy, solo, host]:
		paths.append_array(Checkpoint.files(name))
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var old_districts := {&"house": {"door": true, "cargo": Transform3D.IDENTITY}}
	var bytes := var_to_bytes({"version": 1, "generation": 7, "districts": old_districts})
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	var fixture := FileAccess.open(legacy + ".0", FileAccess.WRITE)
	if fixture == null:
		fail("cannot create legacy fixture", paths)
		return
	fixture.store_buffer(hash.finish())
	fixture.store_buffer(bytes)
	fixture.close()
	var old_reader := Checkpoint.new(legacy)
	var old_loaded: Dictionary = old_reader.load_checkpoint()
	if old_reader.generation != 7 or old_loaded != old_districts:
		fail("legacy v1 slot did not load", paths)
		return
	var solo_data := {&"house": {"profile": "solo"}}
	var host_data := {&"house": {"profile": "host"}}
	var solo_writer := Checkpoint.new(solo)
	var host_writer := Checkpoint.new(host)
	if solo_writer.save_checkpoint(solo_data) != OK or host_writer.save_checkpoint(host_data) != OK:
		fail("profile slot write failed", paths)
		return
	if Checkpoint.new(solo).load_checkpoint() != solo_data or Checkpoint.new(host).load_checkpoint() != host_data:
		fail("solo/host state crossed", paths)
		return
	if not SavePaths.is_test_run():
		fail("test save isolation inactive", paths)
		return
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("PERSISTENCE_MIGRATION legacy_v1=ok solo_host_isolated=ok")
	quit(0)

func fail(reason: String, paths: Array[String]) -> void:
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	push_error(reason)
	quit(1)
