class_name SmokeRunner
extends RefCounted
## Runs every headless test suite and reports one summary line.
##   godot --headless --path . -- --smoke         (exit code 0 = all passed)
##   godot --path . -- --visual-smoke              (screenshots into user://smoke_test/)

var home: Home

func _init(target: Home) -> void:
	home = target

# State carried across the "Start over" scene reload (the old Home and this runner are freed).
static var restart_pending := false
static var carried_errors: Array[String] = []
static var collector: ErrorCollector
static var old_home_id := 0

func run() -> void:
	if restart_pending:
		await finish_restart_check()
		return
	SavePaths.clear_test_files()
	# Source language, so checks do not depend on the machine locale.
	TranslationServer.set_locale("ru")
	collector = ErrorCollector.new()
	OS.add_logger(collector)
	var errors: Array[String] = []
	check_phone_media(errors)
	await HomeSmokeTest.new(home).run(errors)
	await GameplaySmokeTest.new(home).run(errors)
	await start_restart_check(errors)

func check_phone_media(errors: Array[String]) -> void:
	var gallery := preload("res://scripts/phone/phone_gallery.gd").new()
	var image := Image.create(16, 24, false, Image.FORMAT_RGB8)
	image.fill(Color.CORNFLOWER_BLUE)
	var file := "phone-photo-storage-probe.png"
	if gallery.save_photo(image, "storage-probe") != OK or gallery.load_photo(file) == null:
		errors.append("Галерея: снимок не сохранился")
	var restored := preload("res://scripts/phone/phone_gallery.gd").new()
	if not restored.files(restored.PHOTO_PREFIX, ".png").has(file):
		errors.append("Галерея: снимок исчез при пересоздании")
	var metadata := SavePaths.file(file.get_basename() + ".json")
	var info = JSON.parse_string(FileAccess.get_file_as_string(metadata))
	if not info is Dictionary or info.get("version") != 1 or info.get("width") != 16:
		errors.append("Галерея: неверные метаданные")
	DirAccess.remove_absolute(metadata)
	if restored.load_photo(file) == null or GameReset.progress_files().has(SavePaths.file(file)):
		errors.append("Галерея: несовместимость старых фото или сброса прогресса")
	DirAccess.remove_absolute(SavePaths.file(file))
	for index in 14:
		gallery.save_photo(image, "page-probe-%02d" % index)
	var phone := home.night_game.phone
	gallery.build(phone)
	if phone.body.find_child("Photo_11", false, false) == null or phone.body.find_child("Photo_12", false, false) != null:
		errors.append("Галерея: первая страница не ограничена 12 фото")
	gallery.change_page(phone, 1)
	if phone.body.find_child("Photo_12", false, false) == null:
		errors.append("Галерея: снимки после первой страницы недоступны")
	var corrupt := FileAccess.open(SavePaths.file("phone-photo-corrupt.png"), FileAccess.WRITE)
	corrupt.store_string("invalid image")
	corrupt.close()
	if gallery.load_photo("phone-photo-corrupt.png") != null:
		errors.append("Галерея: повреждённое фото принято")
	for name in DirAccess.get_files_at(SavePaths.file("")):
		if name.begins_with("phone-photo-page-probe-") or name == "phone-photo-corrupt.png":
			DirAccess.remove_absolute(SavePaths.file(name))
	phone.show_page("map")
	phone.maps.select_id("skyline")
	if phone.maps.selected_id != "skyline":
		errors.append("Карты: выбор по ID не работает")
	phone.maps.clear_destination()
	if phone.maps.selected != -1:
		errors.append("Карты: ориентир не снят")
	phone.show_page("home")

## Last check: press "Start over" in the pause menu. The scene reloads, a new
## Home starts a new runner, and finish_restart_check() verifies the fresh game.
func start_restart_check(errors: Array[String]) -> void:
	home.night_game.intro.opening_completed = true
	home.night_game.intro.save_story()
	home.shop.save_stock()
	ConfigFile.new().save(MainMenu.CHECKPOINT)
	GameSettings.set_language("ru")
	home.storage.save_project()
	var storage := preload("res://scripts/persistence/district_checkpoint.gd")
	for path in storage.files(SavePaths.file("district_state_solo")):
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string("restart probe")
			file.close()
	for path in GameReset.progress_files():
		if not FileAccess.file_exists(path):
			errors.append("Рестарт: тест не смог создать файл прогресса " + path.get_file())
	carried_errors = errors
	old_home_id = home.get_instance_id()
	restart_pending = true
	var game := home.night_game
	game.toggle_pause()
	game.pause_panel.get_node("%RestartButton").pressed.emit()
	var confirm: ConfirmationDialog = game.pause_panel.get_node("%RestartConfirm")
	if not confirm.visible:
		errors.append("Рестарт: нет окна подтверждения")
	confirm.confirmed.emit()

func finish_restart_check() -> void:
	restart_pending = false
	var errors := carried_errors
	await home.get_tree().process_frame
	if home.get_instance_id() == old_home_id or home.get_tree().current_scene != home:
		errors.append("Рестарт: сцена не пересоздана")
	for path in GameReset.progress_files():
		if FileAccess.file_exists(path):
			errors.append("Рестарт: не удалён файл прогресса " + path.get_file())
	if not FileAccess.file_exists(GameSettings.FILE) or not FileAccess.file_exists(ProjectStorage.SAVE_PATH):
		errors.append("Рестарт: удалены настройки или расстановка дома")
	if home.night_game.intro.opening_completed or home.modal:
		errors.append("Рестарт: игра не начинается с начала")
	if home.party.cash != Balance.START_CASH:
		errors.append("Рестарт: деньги не сброшены")
	# The rebuilt game must still work: open and close the laptop.
	home.night_game.dj.open(true)
	if not home.night_game.dj.panel.visible:
		errors.append("Рестарт: после перезапуска не работает пульт")
	home.night_game.dj.close()
	OS.remove_logger(collector)
	for problem in collector.take():
		errors.append("Ошибка движка: " + problem)
	print("RADION_SMOKE objects=%d inventory=%d catalog=%d errors=%s" % [home.originals.size(), home.inventory.size(), home.catalog.size(), str(errors)])
	home.quit_game(0 if errors.is_empty() else 1)

func run_visual() -> void:
	SavePaths.clear_test_files()
	TranslationServer.set_locale("ru")
	var game := home.night_game
	game.menu.show_menu()
	await snap("menu")
	game.menu.screen.show_settings(true)
	await snap("menu-settings")
	game.menu.screen.show_settings(false)
	game.menu.screen.continue_pressed.emit()
	if game.intro.active:
		await home.get_tree().create_timer(1.2).timeout
		game.intro.advance_line()
		await snap("intro")
		game.intro.finish()
	game.toggle_pause()
	await snap("pause")
	game.pause_panel.get_node("%RestartConfirm").popup_centered()
	await snap("restart-confirm")
	game.pause_panel.get_node("%RestartConfirm").hide()
	GameSettings.set_language("en")
	await snap("pause-en")
	GameSettings.set_language("ru")
	game.toggle_pause()
	home.shop.beer = 3
	home.shop.energy = 1
	home.party.cigarettes = 4
	game.toggle_backpack()
	await snap("inventory")
	game.close_backpack()
	GameEvents.notify(tr("Энергетик · бег быстрее на 45 с"))
	await snap("hud")
	var phone_ok := await check_phone_visual()
	var shop := home.shop
	home.player.global_position = shop.to_global(Vector3(0, 0, 2))
	shop.open()
	await snap("shop")
	shop.close()
	game.dj.open(true)
	await snap("laptop")
	game.dj.close()
	await home.get_tree().create_timer(.6).timeout
	var rider := home.subway.people[0]
	var eye := home.subway.to_global(rider.position + Vector3(0, 1.55, 1.6))
	home.player.move_to(eye, rider.global_position + Vector3.UP * 1.3)
	home.subway.say(rider, home.subway.REQUESTS[0])
	await snap("subway")
	GameSettings.set_language("en")
	await snap("subway-en")
	GameSettings.set_language("ru")
	print("RADION_VISUAL ready")
	home.quit_game(0 if phone_ok else 1)

func check_phone_visual() -> bool:
	var phone := home.night_game.phone
	phone.open()
	await snap("phone-home")
	var presentation: bool = not phone.hand.left and not home.hud.crosshair.visible
	var world_phone := home.player.phone_world_prop
	var body_holding := world_phone.visible and world_phone.global_position.distance_to(phone.device.global_position) < .35
	await snap_phone_grip(phone)
	var menu_aimed := await check_phone_menu_look(phone)
	phone_click(phone, phone.apps.find_child("App_camera", true, false))
	await snap("phone-camera")
	if not phone.camera_mode or not phone.camera_app.previewing():
		push_error("PHONE_VISUAL: projected camera icon did not open preview")
		phone.close()
		return false
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var raised: bool = phone.device.position.is_equal_approx(phone.CAMERA_POSITION)
	var yaw := home.player.rotation.y
	var look := InputEventMouseMotion.new()
	look.relative = Vector2(12, 0)
	home.get_viewport().push_input(look, true)
	var aimed := not is_equal_approx(yaw, home.player.rotation.y)
	camera_mouse(MOUSE_BUTTON_WHEEL_UP)
	await home.get_tree().create_timer(.35).timeout
	var zoomed: bool = phone.camera_app.zoom_target == 1.25 and phone.camera_app.lens.fov < home.player.camera.fov
	var camera_draws: int = phone.camera_app.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var start := home.player.global_position
	Input.action_press("move_back")
	camera_key(KEY_R, false)
	await snap("phone-recording")
	var recording: bool = phone.camera_app.recorder != null
	var pace := Vector2(home.player.velocity.x, home.player.velocity.z).length()
	var flashed := false
	for index in range(4):
		camera_mouse(MOUSE_BUTTON_LEFT)
		flashed = flashed or phone.camera_app.shutter_flash.color.a > 0.0
		await RenderingServer.frame_post_draw
		await home.get_tree().process_frame
	camera_key(KEY_R)
	Input.action_release("move_back")
	var walked := Vector2(home.player.global_position.x - start.x, home.player.global_position.z - start.z).length() > .25
	var slowed := is_equal_approx(pace, Player.WALK_SPEED * Player.PHONE_WALK_MULTIPLIER)
	var video_ok := false
	for file in DirAccess.get_files_at(SavePaths.file("")):
		if file.begins_with("phone-video-") and file.ends_with(".avi"):
			var clip := FileAccess.open(SavePaths.file(file), FileAccess.READ)
			if clip != null and clip.get_buffer(4).get_string_from_ascii() == "RIFF":
				clip.seek(48)
				video_ok = clip.get_32() > 1
	video_ok = video_ok and phone.camera_app.recorder == null
	camera_key(KEY_ESCAPE)
	await snap("phone-camera-exit")
	var exited: bool = phone.page == "home" and phone.visible and not phone.camera_mode and not phone.camera_app.previewing() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and phone.device.position.is_equal_approx(phone.READ_POSITION)
	phone_click(phone, phone.apps.find_child("OpenGallery", true, false))
	await snap("phone-gallery")
	var gallery = phone.camera_app.media
	var photos: Array[String] = gallery.files(gallery.PHOTO_PREFIX, ".png")
	var saved: bool = photos.size() == 4 and gallery.load_photo(photos[0]) != null and not phone.camera_app.previewing()
	phone_click(phone, phone.shell.scroll, MOUSE_BUTTON_WHEEL_DOWN)
	await home.get_tree().process_frame
	var scrolled: bool = phone.shell.scroll.scroll_vertical > 0
	phone.shell.scroll.scroll_vertical = 0
	await home.get_tree().process_frame
	phone_click(phone, phone.apps.find_child("Photo_0", true, false))
	await snap("phone-photo")
	saved = saved and phone.page == "photo"
	gallery.adjacent(phone, photos[0], 1)
	saved = saved and phone.page == "photo"
	gallery.confirm_delete(phone, photos[0])
	await snap("phone-delete")
	phone_click(phone, phone.apps.find_child("ConfirmDelete", true, false))
	await home.get_tree().process_frame
	saved = saved and gallery.files(gallery.PHOTO_PREFIX, ".png").size() == 3 and not FileAccess.file_exists(SavePaths.file(photos[0].get_basename() + ".json"))
	phone_click(phone, phone.apps.find_child("Back", true, false))
	await home.get_tree().process_frame
	var returned_home: bool = phone.page == "home" and not phone.camera_app.previewing()
	var grip_ok := await check_phone_grip_input(phone)
	phone.close()
	var stopped: bool = not phone.camera_app.previewing()
	print("PHONE_VISUAL saved=%s scrolled=%s home=%s stopped=%s preview_draw_calls=%d" % [saved, scrolled, returned_home, stopped, camera_draws])
	print("PHONE_CAMERA captured=%s raised=%s aimed=%s zoom=%s walked=%s slowed=%s flash=%s recording=%s avi=%s exited=%s" % [captured, raised, aimed, zoomed, walked, slowed, flashed, recording, video_ok, exited])
	print("PHONE_BODY holding=%s menu_aimed=%s" % [body_holding, menu_aimed])
	return saved and scrolled and returned_home and stopped and grip_ok and presentation and captured and raised and aimed and zoomed and walked and slowed and flashed and recording and video_ok and exited and body_holding and menu_aimed

func camera_key(code: Key, physical := true) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		if physical:
			event.physical_keycode = code
		else:
			event.keycode = code
		event.pressed = pressed
		home.get_viewport().push_input(event, true)

func camera_mouse(button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		home.get_viewport().push_input(event, true)

func check_phone_grip_input(phone: Control) -> bool:
	var camera := home.player.camera
	var camera_rotation := camera.rotation
	var fov := camera.fov
	var avatar := home.player.avatar
	var fallback := PartyGuest.new(5)
	home.add_child(fallback)
	fallback.global_transform = avatar.global_transform
	avatar.hide()
	camera.rotation += Vector3(-.28, .24, .06)
	camera.fov = 76.0
	await snap("phone-grip-tilted")
	phone_click(phone, phone.apps.find_child("App_map", true, false))
	var clicked: bool = phone.page == "map"
	await snap("phone-map")
	var maps = phone.maps
	var landscape: bool = phone.device.position.is_equal_approx(phone.MAP_POSITION)
	var readable := true
	for index in range(maps.label_rects.size()):
		for other in range(index):
			readable = readable and not maps.label_rects[index].intersects(maps.label_rects[other])
	phone_click(phone, phone.apps.find_child("MapPlace_skyline", true, false))
	await home.get_tree().process_frame
	clicked = clicked and landscape and readable
	clicked = clicked and maps.selected_id == "skyline"
	maps.clear_destination()
	clicked = clicked and maps.selected == -1
	maps.change_zoom(.5)
	clicked = clicked and maps.zoom == 1.5
	maps.pan = Vector2(30, 20)
	phone_click(phone, phone.apps.find_child("MapFit", true, false))
	await home.get_tree().process_frame
	clicked = clicked and maps.zoom == 1.0 and maps.pan == Vector2.ZERO
	maps.open_place(phone, "radion")
	clicked = clicked and phone.page == "map" and maps.selected_id == "radion"
	await home.get_tree().create_timer(.5).timeout
	phone_click(phone, phone.apps.find_child("MapBack", true, false))
	await home.get_tree().create_timer(.5).timeout
	clicked = clicked and phone.page == "home" and phone.device.position.is_equal_approx(phone.READ_POSITION)
	phone_click(phone, phone.apps.find_child("App_map", true, false))
	await home.get_tree().create_timer(.5).timeout
	phone.close()
	await home.get_tree().create_timer(.10).timeout
	var mid_lower: Transform3D = phone.device.transform
	var lowering: bool = phone.device.visible and not mid_lower.origin.is_equal_approx(phone.READ_POSITION)
	phone.open()
	var continuous: bool = phone.device.transform.is_equal_approx(mid_lower)
	await snap("phone-grip-reopened")
	var raised: bool = phone.device.position.is_equal_approx(phone.CARRY_POSITION)
	camera.rotation = camera_rotation
	camera.fov = fov
	fallback.queue_free()
	avatar.show()
	print("PHONE_GRIP projected_click=%s lowering=%s continuous=%s raised=%s" % [clicked, lowering, continuous, raised])
	return clicked and lowering and continuous and raised

func snap_phone_grip(phone: Control) -> void:
	var observer := Camera3D.new()
	observer.near = .015
	observer.fov = 45.0
	observer.cull_mask = home.player.camera.cull_mask
	observer.cull_mask &= ~FPViewModel.LAYER
	phone.device.add_child(observer)
	for angle in [
		["side", Vector3(.40, .05, .26)],
		["rear", Vector3(-.29, .05, -.39)],
	]:
		observer.position = angle[1]
		observer.look_at(phone.device.to_global(Vector3(.06, -.045, 0)), home.player.camera.global_basis.y)
		observer.make_current()
		await snap("phone-grip-" + angle[0])
	observer.set_cull_mask_value(3,true)
	observer.set_cull_mask_value(phone.SCREEN_LAYER,false)
	observer.set_cull_mask_value(Player.RIGHT_ARM_LAYER,false)
	observer.set_cull_mask_value(Player.LEFT_ARM_LAYER,false)
	observer.set_cull_mask_value(5,false)
	observer.position = Vector3(.64, -.10, -.95)
	observer.look_at(phone.device.to_global(Vector3(.04, -.19, .24)), home.player.camera.global_basis.y)
	await snap("phone-body")
	home.player.camera.make_current()
	observer.queue_free()
	var mirror := home.scene_finish.mirror
	if is_instance_valid(mirror):
		var player := home.player
		var previous := player.global_transform
		var pitch := player.pitch
		var eye := mirror.global_position + mirror.global_basis.z.normalized() * .75
		eye.y = mirror.global_position.y + .05
		player.move_to(eye, mirror.global_position - mirror.global_basis.x.normalized() * .22)
		await snap("phone-mirror")
		home.scene_finish.mirror_view.get_texture().get_image().save_png(SavePaths.file("ui-phone-reflection.png"))
		player.global_transform = previous
		player.pitch = pitch
		player.camera.rotation.x = pitch

func phone_motion(delta: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = home.get_viewport().get_visible_rect().get_center()
	motion.relative = delta
	home.get_viewport().push_input(motion, true)

func check_phone_menu_look(phone: Control) -> bool:
	var start := home.player.rotation.y
	var yaw := home.player.rotation.y
	phone_motion(Vector2(32, 0))
	var over_display := angle_difference(yaw, home.player.rotation.y)
	var ok: bool = not phone.screen_interaction and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_zero_approx(over_display)
	for sign_x: int in [1, -1]:
		var turn := 0.0
		for step in 96:
			yaw = home.player.rotation.y
			phone_motion(Vector2(sign_x * 32, 0))
			var increment := angle_difference(yaw, home.player.rotation.y)
			ok = ok and is_equal_approx(increment, sign_x * over_display)
			turn += increment
		ok = ok and absf(turn) > TAU
	home.player.rotation.y = start
	for interactive in [false, true]:
		if interactive:
			camera_mouse(MOUSE_BUTTON_RIGHT)
		var from := home.player.global_position
		Input.action_press("move_back")
		await home.get_tree().create_timer(.2).timeout
		Input.action_release("move_back")
		ok = ok and home.player.global_position.distance_to(from) > .05 and phone.screen_interaction == interactive
	yaw = home.player.rotation.y
	phone_motion(Vector2(10000, -10000))
	var inside := Rect2(Vector2.ZERO, Vector2(phone.apps.size)).has_point(phone.pointer_position)
	ok = ok and inside and is_equal_approx(yaw, home.player.rotation.y)
	phone.pointer_position = Vector2(phone.apps.size) * .5
	phone.menu_pointer = phone.project_pointer()
	var held := InputEventMouseButton.new()
	held.button_index = MOUSE_BUTTON_LEFT
	held.pressed = true
	home.get_viewport().push_input(held, true)
	var page: String = phone.page
	camera_mouse(MOUSE_BUTTON_RIGHT)
	ok = ok and not phone.screen_interaction and not phone.screen_button_down and phone.page == page
	phone_motion(Vector2(32, 0))
	ok = ok and not is_equal_approx(yaw, home.player.rotation.y)
	home.player.rotation.y = start
	print("PHONE_CONTROLS modes_and_walk=%s" % ok)
	return ok

func phone_click(phone: Control, target: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	if not phone.screen_interaction:
		camera_mouse(MOUSE_BUTTON_RIGHT)
	phone.menu_pointer = phone.project_pointer()
	var uv: Vector2 = (target.get_global_transform() * (target.size * .5)) / Vector2(phone.apps.size)
	var display: Vector2 = phone.PhoneModel.DISPLAY
	var on_screen := Vector3((uv.x - .5) * display.x, (.5 - uv.y) * display.y, .0071)
	var aim := home.player.camera.unproject_position(phone.device.to_global(on_screen))
	phone_motion(aim - phone.menu_pointer)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.factor = 1.0
		click.position = home.get_viewport().get_visible_rect().get_center()
		click.global_position = click.position
		click.pressed = pressed
		home.get_viewport().push_input(click, true)

func snap(shot_name: String) -> void:
	await home.get_tree().create_timer(.6).timeout
	await RenderingServer.frame_post_draw
	home.get_viewport().get_texture().get_image().save_png(SavePaths.file("ui-%s.png" % shot_name))
