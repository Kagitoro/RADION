extends RefCounted

## Streaming RIFF AVI with one Motion JPEG video stream.
const FPS := 12
const MAX_FRAMES := FPS * 30

var file: FileAccess
var path: String
var size: Vector2i
var offsets := PackedInt32Array()
var lengths := PackedInt32Array()
var main_count: int
var stream_count: int
var movie: int

func start(destination: String, dimensions: Vector2i) -> bool:
	path = destination
	size = dimensions
	file = FileAccess.open(path + ".part", FileAccess.WRITE)
	if file == null:
		return false
	begin_chunk("RIFF", "AVI ")
	var headers := begin_chunk("LIST", "hdrl")
	var main := begin_chunk("avih")
	words([roundi(1000000.0 / FPS), 0, 0, 16])
	main_count = file.get_position()
	words([0, 0, 1, 0, size.x, size.y, 0, 0, 0, 0])
	end_chunk(main)
	var stream := begin_chunk("LIST", "strl")
	var stream_header := begin_chunk("strh", "vids")
	tag("MJPG")
	words([0, 0, 0, 1, FPS, 0])
	stream_count = file.get_position()
	words([0, 0, 0xffffffff, 0])
	for edge in [0, 0, size.x, size.y]:
		file.store_16(edge)
	end_chunk(stream_header)
	var format := begin_chunk("strf")
	words([40, size.x, size.y])
	file.store_16(1)
	file.store_16(24)
	tag("MJPG")
	words([size.x * size.y * 3, 0, 0, 0, 0])
	end_chunk(format)
	end_chunk(stream)
	end_chunk(headers)
	movie = begin_chunk("LIST", "movi")
	return true

func append(image: Image) -> bool:
	if image == null or image.is_empty():
		return false
	var jpeg := image.save_jpg_to_buffer(.78)
	if jpeg.is_empty():
		return false
	var frame := begin_chunk("00dc")
	file.store_buffer(jpeg)
	end_chunk(frame)
	offsets.append(frame - movie - 8)
	lengths.append(jpeg.size())
	return file.get_error() == OK

func finish() -> bool:
	var count := offsets.size()
	end_chunk(movie)
	var index := begin_chunk("idx1")
	for frame in count:
		tag("00dc")
		words([16, offsets[frame], lengths[frame]])
	end_chunk(index)
	end_chunk(4)
	file.seek(main_count)
	file.store_32(count)
	file.seek(stream_count)
	file.store_32(count)
	file.flush()
	var result := file.get_error()
	file.close()
	file = null
	if count > 0 and result == OK and DirAccess.rename_absolute(path + ".part", path) == OK:
		return true
	DirAccess.remove_absolute(path + ".part")
	return false

func begin_chunk(id: String, kind := "") -> int:
	tag(id)
	var field := file.get_position()
	file.store_32(0)
	if not kind.is_empty():
		tag(kind)
	return field

func end_chunk(field: int) -> void:
	var end := file.get_position()
	var length := end - field - 4
	file.seek(field)
	file.store_32(length)
	file.seek(end)
	if length % 2 != 0:
		file.store_8(0)

func tag(value: String) -> void:
	file.store_buffer(value.to_ascii_buffer())

func words(values: Array) -> void:
	for value in values:
		file.store_32(value)
