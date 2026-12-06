extends RefCounted
## Local media index. Legacy PNGs remain usable without metadata.

const PAGE_SIZE := 12
const PHOTO_PREFIX := "phone-photo-"
const VIDEO_PREFIX := "phone-video-"

var page_index := 0

func files(prefix: String, extension: String) -> Array[String]:
	var result: Array[String] = []
	for file in DirAccess.get_files_at(SavePaths.file("")):
		if file.begins_with(prefix) and file.ends_with(extension):
			result.append(file)
	result.sort()
	result.reverse()
	return result

func save_photo(image: Image, id: String) -> Error:
	var path := SavePaths.file(PHOTO_PREFIX + id + ".png")
	var temporary := path + ".part"
	var result := image.save_png(temporary)
	if result != OK:
		return result
	result = DirAccess.rename_absolute(temporary, path)
	if result != OK:
		DirAccess.remove_absolute(temporary)
		return result
	# The image is authoritative. An interrupted metadata write leaves a legacy photo.
	var metadata := {
		"version": 1, "id": id,
		"utc": Time.get_datetime_string_from_system(true),
		"width": image.get_width(), "height": image.get_height(),
	}
	var json_path := path.get_basename() + ".json"
	var output := FileAccess.open(json_path + ".part", FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify(metadata))
		output.flush()
		var write_error := output.get_error()
		output.close()
		if write_error == OK:
			DirAccess.rename_absolute(json_path + ".part", json_path)
	return OK

func load_photo(file: String) -> Image:
	var input := FileAccess.open(SavePaths.file(file), FileAccess.READ)
	if input == null or input.get_buffer(8) != PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10]):
		return null
	var image := Image.new()
	if image.load(SavePaths.file(file)) != OK or image.is_empty():
		return null
	return image

func build(phone) -> void:
	phone.show_detail(tr("Галерея"), "home")
	phone.page = "gallery"
	var photos := files(PHOTO_PREFIX, ".png")
	var videos := files(VIDEO_PREFIX, ".avi")
	var pages := maxi(1, ceili(float(photos.size()) / PAGE_SIZE))
	page_index = clampi(page_index, 0, pages - 1)
	phone.add_text(tr("Фото · %d") % photos.size())
	if photos.is_empty():
		phone.add_text(tr("Пока нет фотографий."))
	for index in range(page_index * PAGE_SIZE, mini(photos.size(), (page_index + 1) * PAGE_SIZE)):
		var file := photos[index]
		var image := load_photo(file)
		if image == null:
			phone.add_text(tr("Повреждённое фото"))
			phone.add_button(tr("Удалить"), confirm_delete.bind(phone, file))
			continue
		var thumbnail := TextureRect.new()
		thumbnail.texture = ImageTexture.create_from_image(image)
		thumbnail.custom_minimum_size.y = 180
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		phone.body.add_child(thumbnail)
		var button: Button = phone.add_button(tr("Открыть фото"), open_photo.bind(phone, file))
		button.name = "Photo_" + str(index)
	if pages > 1:
		phone.add_text("%d / %d" % [page_index + 1, pages])
		phone.add_button(tr("Предыдущая страница"), change_page.bind(phone, -1)).disabled = page_index == 0
		phone.add_button(tr("Следующая страница"), change_page.bind(phone, 1)).disabled = page_index == pages - 1
	if not videos.is_empty():
		phone.add_text(tr("Видео · %d") % videos.size())
	for index in range(videos.size()):
		var file := videos[index]
		phone.add_button(tr("Видео %d") % (index + 1), open_video.bind(phone, file)).tooltip_text = file
		phone.add_button(tr("Удалить видео"), confirm_delete.bind(phone, file))

func change_page(phone, increment: int) -> void:
	page_index += increment
	build(phone)

func open_photo(phone, file: String) -> void:
	phone.show_detail(tr("Фото"), "gallery")
	phone.page = "photo"
	var image := load_photo(file)
	if image == null:
		phone.add_text(tr("Не удалось открыть фото."))
	else:
		var photo := TextureRect.new()
		photo.texture = ImageTexture.create_from_image(image)
		photo.custom_minimum_size.y = 420
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		phone.body.add_child(photo)
		phone.add_text("%d × %d" % [image.get_width(), image.get_height()])
	var metadata_path := SavePaths.file(file.get_basename() + ".json")
	if FileAccess.file_exists(metadata_path):
		var metadata = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
		if metadata is Dictionary and metadata.get("version") == 1 and metadata.get("utc") is String:
			phone.add_text(str(metadata.utc) + " UTC")
	var photos := files(PHOTO_PREFIX, ".png")
	var index := photos.find(file)
	phone.add_button(tr("Предыдущее фото"), adjacent.bind(phone, file, -1)).disabled = index <= 0
	phone.add_button(tr("Следующее фото"), adjacent.bind(phone, file, 1)).disabled = index < 0 or index >= photos.size() - 1
	phone.add_button(tr("Удалить фото"), confirm_delete.bind(phone, file))

func adjacent(phone, file: String, direction: int) -> void:
	var photos := files(PHOTO_PREFIX, ".png")
	var index := photos.find(file)
	if index >= 0 and index + direction >= 0 and index + direction < photos.size():
		open_photo(phone, photos[index + direction])

func open_video(phone, file: String) -> void:
	if OS.shell_open(ProjectSettings.globalize_path(SavePaths.file(file))) != OK:
		phone.show_detail(tr("Видео"), "gallery")
		phone.page = "video"
		phone.add_text(tr("Не удалось открыть видео в проигрывателе."))

func confirm_delete(phone, file: String) -> void:
	phone.show_detail(tr("Удалить файл?"), "gallery")
	phone.page = "delete_media"
	phone.add_text(tr("Это действие нельзя отменить."))
	phone.add_button(tr("Отмена"), build.bind(phone))
	phone.add_button(tr("Удалить"), remove.bind(phone, file)).name = "ConfirmDelete"

func remove(phone, file: String) -> void:
	var result := DirAccess.remove_absolute(SavePaths.file(file))
	if result != OK:
		phone.show_detail(tr("Галерея"), "gallery")
		phone.page = "media_error"
		phone.add_text(tr("Не удалось удалить файл."))
		return
	if file.ends_with(".png"):
		var metadata := SavePaths.file(file.get_basename() + ".json")
		if FileAccess.file_exists(metadata):
			DirAccess.remove_absolute(metadata)
	build(phone)
