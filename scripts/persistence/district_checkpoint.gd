extends RefCounted
## Two rotating checkpoints. A failed write always leaves the other slot intact.

const VERSION := 1
const MAX_BYTES := 1024 * 1024

var path: String
var generation := 0
var active_slot := -1
var unsupported := false

func _init(base_path: String) -> void:
	path = base_path

static func files(base_path: String) -> Array[String]:
	return [base_path + ".0", base_path + ".1", base_path + ".tmp"]

func read_slot(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES or file.get_length() < 33:
		return {}
	var digest := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length() - 32)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish() != digest:
		return {}
	var value = bytes_to_var(bytes)
	if not value is Dictionary or typeof(value.get("version")) != TYPE_INT:
		return {}
	if value.version != VERSION:
		unsupported = true
		return {}
	if typeof(value.get("generation")) != TYPE_INT or value.generation < 1 or not value.get("districts") is Dictionary:
		return {}
	return value

func load_checkpoint() -> Dictionary:
	generation = 0
	active_slot = -1
	unsupported = false
	var latest := {}
	for slot in range(2):
		var result := read_slot(files(path)[slot])
		if not result.is_empty() and result.generation > generation:
			latest = result.districts
			generation = result.generation
			active_slot = slot
	return latest

func save_checkpoint(districts: Dictionary) -> Error:
	if unsupported:
		return ERR_UNAVAILABLE
	var paths := files(path)
	var slot := 1 if active_slot == 0 else 0
	var bytes := var_to_bytes({"version": VERSION, "generation": generation + 1, "districts": districts})
	if bytes.size() + 32 > MAX_BYTES:
		return ERR_OUT_OF_MEMORY
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	var file := FileAccess.open(paths[2], FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(hash.finish())
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or read_slot(paths[2]).is_empty():
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(paths[slot]):
		error = DirAccess.remove_absolute(paths[slot])
		if error != OK:
			return error
	error = DirAccess.rename_absolute(paths[2], paths[slot])
	if error == OK:
		generation += 1
		active_slot = slot
	return error
