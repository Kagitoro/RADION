class_name GameReset
extends RefCounted
## "Start over": wipes the player's progress and reloads the game from scratch.
## Preferences (language, music folder) and the house-editor layout are kept.

## Files that hold progress: story, last position, money and supplies.
static func progress_files() -> Array[String]:
	var files: Array[String] = [ArrivalIntro.SAVE, MainMenu.CHECKPOINT, StreetShop.SAVE]
	if WalkSession.active:
		return files
	var storage := preload("res://scripts/persistence/district_checkpoint.gd")
	var persistence := preload("res://scripts/persistence/district_persistence.gd")
	files.append_array(storage.files(SavePaths.file(persistence.SOLO_FILE)))
	return files

static func wipe_progress() -> void:
	for path in progress_files():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## Wipes progress and rebuilds the whole scene, as if the game was just launched.
static func restart(tree: SceneTree) -> void:
	var home := tree.current_scene
	if is_instance_valid(home) and home.get("night_world") != null:
		home.night_world.district_persistence = null
	wipe_progress()
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tree.reload_current_scene.call_deferred()
