extends Node

const PREVIEW_SIZE := Vector2i(192, 410)
const PHOTO_PREFIX := "phone-photo-"
const VIDEO_PREFIX := "phone-video-"
const GALLERY_LIMIT := 12
const Video := preload("res://scripts/phone/phone_video.gd")

var view: SubViewport
var lens: Camera3D
var revision := 0
var busy := false
var ready_frame := false
var recorder: Video
var record_time := 0.0
var sample_time := 0.0
var pending_frame := false
var record_status: Label
var zoom_label: Label
var notice: Label
var shutter_flash: ColorRect
var flash_tween: Tween
var notice_tween: Tween
var zoom := 1.0
var zoom_target := 1.0
var handheld_time := 0.0

func build(phone) -> void:
	if DisplayServer.get_name() == "headless":
		phone.add_text(tr("Для камеры требуется графический режим."))
		return
	if view == null:
		view = SubViewport.new()
		view.size = PREVIEW_SIZE
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		lens = Camera3D.new()
		view.add_child(lens)
		lens.make_current()
	var source: Camera3D = phone.game.home.player.camera
	view.world_3d = source.get_world_3d()
	lens.cull_mask = source.cull_mask
	for layer in [phone.SCREEN_LAYER, Player.LEFT_ARM_LAYER, Player.RIGHT_ARM_LAYER]:
		lens.set_cull_mask_value(layer, false)
	lens.cull_mask &= ~FPViewModel.LAYER
	zoom = 1.0
	zoom_target = 1.0
	handheld_time = 0.0
	sync_camera(source)

	var finder: Control = phone.shell.mount_viewfinder()
	var preview := TextureRect.new()
	preview.texture = view.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	finder.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var indicators := HBoxContainer.new()
	indicators.alignment = BoxContainer.ALIGNMENT_END
	indicators.add_theme_constant_override("separation", 8)
	finder.add_child(indicators)
	indicators.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	indicators.offset_left = 16
	indicators.offset_right = -16
	indicators.offset_top = 15
	record_status = badge(indicators, "R · REC", Color.WHITE)
	zoom_label = badge(indicators, "1.00×", Color.WHITE)

	notice = badge(finder, "", Color.WHITE)
	var toast := notice.get_parent() as PanelContainer
	toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	toast.offset_left = 16
	toast.offset_right = -16
	toast.offset_top = -54
	toast.offset_bottom = -14
	toast.modulate.a = 0.0

	shutter_flash = ColorRect.new()
	shutter_flash.color = Color.TRANSPARENT
	finder.add_child(shutter_flash)
	shutter_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	phone.enter_camera_mode()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var current := revision
	await RenderingServer.frame_post_draw
	if revision == current:
		ready_frame = true

func badge(parent: Control, caption: String, tint: Color) -> Label:
	var plate := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#10151cce")
	style.set_corner_radius_all(7)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 7)
	plate.add_theme_stylebox_override("panel", style)
	parent.add_child(plate)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", tint)
	plate.add_child(label)
	return label

func handle_camera_input(event: InputEvent, phone: Control) -> bool:
	if event.is_action_pressed("pause"):
		phone.show_page("home")
		return true
	if event is InputEventKey and (event.physical_keycode == KEY_R or event.keycode == KEY_R):
		if event.pressed and not event.echo:
			toggle_video()
		return true
	if event is InputEventMouseMotion:
		phone.game.home.player.look_motion(event.relative)
		return true
	if event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_LEFT: capture()
				MOUSE_BUTTON_WHEEL_UP: adjust_zoom(.25)
				MOUSE_BUTTON_WHEEL_DOWN: adjust_zoom(-.25)
		return true
	return false

func adjust_zoom(increment: float) -> void:
	zoom_target = clampf(zoom_target + increment, 1.0, 3.0)
	zoom_label.text = "%.2f×" % zoom_target

func show_notice(message: String) -> void:
	if not is_instance_valid(notice) or not notice.is_inside_tree():
		return
	if notice_tween != null:
		notice_tween.kill()
	var plate := notice.get_parent() as Control
	notice.text = message
	plate.modulate.a = 1.0
	notice_tween = plate.create_tween()
	notice_tween.tween_interval(1.2)
	notice_tween.tween_property(plate, "modulate:a", 0.0, .25)

func previewing() -> bool:
	return view != null and view.render_target_update_mode == SubViewport.UPDATE_ALWAYS

func sync_camera(source: Camera3D, delta := 0.0) -> void:
	lens.global_transform = source.global_transform
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-13.0 * delta))
	lens.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(source.fov) * .5) / zoom))
	handheld_time += delta
	var amplitude := .003 if recorder == null else .006
	var sway := Vector3(sin(handheld_time * 3.1), sin(handheld_time * 2.2), sin(handheld_time * 2.7)) * amplitude
	lens.transform = lens.transform.rotated_local(Vector3.RIGHT, sway.x)
	lens.transform = lens.transform.rotated_local(Vector3.UP, sway.y)
	lens.transform = lens.transform.rotated_local(Vector3.BACK, sway.z)
	lens.near = source.near
	lens.far = source.far
	if recorder == null:
		return
	record_time += delta
	sample_time += delta
	if sample_time >= 1.0 / Video.FPS:
		sample_time = fmod(sample_time, 1.0 / Video.FPS)
		pending_frame = true

func toggle_video() -> void:
	if recorder != null:
		finish_video()
		return
	if not ready_frame:
		return
	var video := Video.new()
	if not video.start(SavePaths.file(VIDEO_PREFIX + media_stamp() + ".avi"), PREVIEW_SIZE):
		show_notice(tr("Не удалось сохранить видео."))
		return
	recorder = video
	record_time = 0.0
	sample_time = 0.0
	pending_frame = true
	record_status.text = "● REC"
	record_status.add_theme_color_override("font_color", Color("#ff9d91"))
	RenderingServer.frame_post_draw.connect(record_frame)

func record_frame() -> void:
	if pending_frame:
		pending_frame = false
		if not recorder.append(view.get_texture().get_image()):
			finish_video(true)
			return
	if record_time >= 30.0 or recorder.offsets.size() >= Video.MAX_FRAMES:
		finish_video()

func finish_video(failed := false) -> void:
	if recorder == null:
		return
	RenderingServer.frame_post_draw.disconnect(record_frame)
	if not failed and recorder.offsets.is_empty() and ready_frame and previewing():
		recorder.append(view.get_texture().get_image())
	var saved := recorder.finish()
	recorder = null
	if is_instance_valid(record_status):
		record_status.text = "R · REC"
		record_status.add_theme_color_override("font_color", Color.WHITE)
	show_notice(tr("Видео сохранено.") if saved and not failed else tr("Не удалось сохранить видео."))

func _exit_tree() -> void:
	finish_video()

func stop() -> void:
	finish_video()
	revision += 1
	busy = false
	ready_frame = false
	if view != null:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func capture() -> void:
	if not ready_frame or busy or not previewing():
		return
	busy = true
	if flash_tween != null:
		flash_tween.kill()
	shutter_flash.color = Color(1.0, 1.0, 1.0, .75)
	flash_tween = shutter_flash.create_tween()
	flash_tween.tween_property(shutter_flash, "color:a", 0.0, .14)
	var current := revision
	await RenderingServer.frame_post_draw
	if current != revision:
		return
	var image := view.get_texture().get_image()
	var result := ERR_CANT_CREATE
	if image != null and not image.is_empty():
		result = image.save_png(SavePaths.file(PHOTO_PREFIX + media_stamp() + ".png"))
	busy = false
	if result != OK:
		show_notice(tr("Не удалось сохранить фото."))

func gallery(phone) -> void:
	phone.show_detail(tr("Галерея"), "home")
	var directory := SavePaths.file("")
	var photos := DirAccess.get_files_at(directory)
	photos.reverse()
	var shown := 0
	for file in photos:
		if not file.begins_with(PHOTO_PREFIX) or not file.ends_with(".png"):
			continue
		var image := Image.load_from_file(directory.path_join(file))
		if image == null or image.is_empty():
			continue
		var photo := TextureRect.new()
		photo.texture = ImageTexture.create_from_image(image)
		photo.custom_minimum_size.y = 200
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		phone.body.add_child(photo)
		shown += 1
		if shown == GALLERY_LIMIT:
			break
	if shown == 0:
		phone.add_text(tr("Пока нет фотографий."))
	for file in photos:
		if file.begins_with(VIDEO_PREFIX) and file.ends_with(".avi"):
			phone.add_button(tr("Открыть последнее видео"), OS.shell_open.bind(ProjectSettings.globalize_path(directory.path_join(file))))
			break

func media_stamp() -> String:
	return "%015d-%013d-%d" % [int(Time.get_unix_time_from_system() * 1000), Time.get_ticks_msec(), OS.get_process_id()]
