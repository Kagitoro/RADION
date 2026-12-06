extends Control

const PhoneModel := preload("res://scripts/phone/radion_phone_model.gd")
const Shell := preload("res://scripts/phone/phone_shell.gd")
const CameraApp := preload("res://scripts/phone/apps/camera.gd")
const Maps := preload("res://scripts/phone/apps/maps.gd")
const PhoneBody := preload("res://scripts/phone/phone_body.gd")
const SCREEN_LAYER := PhoneBody.FP_LAYER
const READ_POSITION := Vector3(-.018, -.022, -.177)
const READ_ROTATION := Vector3(-.12, .10, -.07)
const CAMERA_POSITION := Vector3(-.012, -.012, -.146)
const CAMERA_ROTATION := Vector3(-.08, .08, -.045)
const MAP_POSITION := Vector3(-.005, -.012, -.14)
const MAP_ROTATION := Vector3(-.07, .04, PI / 2.0 - .025)
const CARRY_POSITION := Vector3(.075, -.085, -.24)
const MAP_CARRY_POSITION := Vector3(.035, -.085, -.24)
const POCKET_POSITION := Vector3(.225, -.46, -.16)
const POCKET_ROTATION := Vector3(-.62, -.24, -.62)
var pointer_shape := PackedVector2Array([
	Vector2.ZERO, Vector2(0, 17), Vector2(4, 13), Vector2(7, 19),
	Vector2(10, 17.5), Vector2(7, 12), Vector2(13, 12), Vector2.ZERO,
])

var game: NightGame
var body: VBoxContainer
var apps: SubViewport
var device: Node3D
var lift: Tween
var hand: FPHand
var page := "home"
var shell: Shell
var camera_app: CameraApp
var maps := Maps.new()
var clock_24h := true
var warm_wallpaper := false
var pointer_position := Vector2.ZERO
var menu_pointer := Vector2.ZERO
var camera_mode := false
var right_arm_visible := true
var reading_hand := Transform3D.IDENTITY
var screen_interaction := false
var screen_button_down := false

func _init(owner_game: NightGame) -> void:
	game = owner_game

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	apps = SubViewport.new()
	apps.size = Vector2i(390,834)
	apps.disable_3d = true
	apps.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(apps)
	device = Node3D.new()
	game.home.player.camera.add_child(device)
	device.position = POCKET_POSITION
	device.rotation = POCKET_ROTATION
	PhoneModel.build(device,apps.get_texture())
	device.hide()
	hand = FPHand.new(false)
	device.add_child(hand)
	fit_phone_grip()
	reading_hand = hand.transform
	for mesh in device.find_children("*", "GeometryInstance3D", true, false):
		mesh.layers = 1 << (SCREEN_LAYER - 1)
	var player := game.home.player
	player.phone_viewmodel = device
	player.phone_world_prop = PhoneBody.build(PhoneBody.REFLECTION_LAYER)
	player.add_child(player.phone_world_prop)
	player.phone_world_prop.hide()
	camera_app = CameraApp.new()
	add_child(camera_app)
	shell = Shell.new()
	shell.phone = self
	apps.add_child(shell)
	var config := ConfigFile.new()
	if config.load(SavePaths.file("radion_phone.cfg")) == OK:
		clock_24h = config.get_value("display", "clock_24h", true)
		warm_wallpaper = config.get_value("display", "warm_wallpaper", false)
	set_process(false)
	hide()
	get_window().focus_entered.connect(restore_phone_mouse)
	get_window().focus_exited.connect(func(): set_screen_interaction(false))

func _draw() -> void:
	if camera_mode:
		return
	var hint := tr("Экран телефона · ПКМ — обзор") if screen_interaction else tr("Обзор · ПКМ — курсор телефона")
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var origin := Vector2((size.x - width) * .5, size.y - 24)
	draw_rect(Rect2(origin - Vector2(12, 22), Vector2(width + 24, 32)), Color("#101923dd"))
	draw_string(font, origin, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#edf4ff"))
	if screen_interaction:
		draw_set_transform(make_canvas_position_local(menu_pointer))
		draw_colored_polygon(pointer_shape.slice(0, -1), Color.WHITE)
		draw_polyline(pointer_shape, Color("#202535"), 1.5, true)

func fit_phone_grip() -> void:
	# The case has ordinary scene depth, so this hand must share its depth.
	for material in [hand.skin_material, hand.nail_material, hand.sleeve_material, hand.cuff_material]:
		material.set_shader_parameter("depth_squeeze", 1.0)
	# The palm supports the back. Fingers travel across the case; only the
	# thumb approaches the viewing side at the right edge.
	hand.basis = Basis(Vector3.FORWARD, .50) * Basis(Vector3.UP, PI / 2)
	hand.position = PhoneBody.WRIST
	hand.wrist_bend = Vector3(.28, -.46, .05)
	var thumb_direction := Vector3(-.55, .28, -.79).normalized()
	var thumb_out := Vector3.LEFT.slide(thumb_direction).normalized()
	hand.fitted["phone"] = {
		"index": [.08, .08, .10],
		"middle": [.09, .07, .23],
		"ring": [.08, .08, .25],
		"pinky": [.12, .10, .15],
		"spread": {"index": .09, "pinky": -.08},
		"thumb": [0.0, .22, .28],
		"thumb_frame": Basis(thumb_out, (-thumb_direction).cross(thumb_out), -thumb_direction),
	}
	hand.set_pose("phone")

func _process(delta: float) -> void:
	if game.home.player.collapsed or game.home.player.vomiting:
		close()
		return
	shell.update_clock()
	if screen_interaction:
		menu_pointer = project_pointer()
		queue_redraw()
	if page == "map" and is_instance_valid(maps.map_view):
		maps.map_view.queue_redraw()
	if camera_app.previewing():
		camera_app.sync_camera(game.home.player.camera, delta)

func open() -> void:
	game.home.set_modal(true)
	game.home.player.phone_active = true
	GameEvents.refresh_hud()
	apps.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not device.visible:
		var camera := game.home.player.camera
		right_arm_visible = camera.get_cull_mask_value(Player.RIGHT_ARM_LAYER)
		camera.set_cull_mask_value(Player.RIGHT_ARM_LAYER, false)
	device.show()
	move_device(READ_POSITION, READ_ROTATION, .55)
	show()
	pointer_position = Vector2(apps.size) * .5
	menu_pointer = project_pointer()
	set_screen_interaction(false)
	restore_phone_mouse()
	queue_redraw()
	set_process(true)
	show_page("home")
	update_phone_pose(.55)

func close() -> void:
	set_screen_interaction(false)
	camera_mode = false
	camera_app.stop()
	set_process(false)
	hide()
	game.home.player.phone_active = false
	game.home.set_modal(false)
	GameEvents.refresh_hud()
	move_device(POCKET_POSITION, POCKET_ROTATION, .27, Tween.EASE_IN)
	lift.chain().tween_callback(func():
		device.hide()
		game.home.player.phone_world_prop.hide()
		game.home.player.camera.set_cull_mask_value(Player.RIGHT_ARM_LAYER, right_arm_visible)
		apps.render_target_update_mode = SubViewport.UPDATE_DISABLED)

func show_page(next: String) -> void:
	leave_camera_mode()
	camera_app.stop()
	page = next
	shell.show_page(next)
	update_phone_pose()

func update_phone_pose(duration := .28) -> void:
	if camera_mode:
		return
	if page == "map":
		move_device(MAP_POSITION if screen_interaction else MAP_CARRY_POSITION, MAP_ROTATION, duration)
	else:
		move_device(READ_POSITION if screen_interaction else CARRY_POSITION, READ_ROTATION, duration)

func show_detail(title: String, parent: String) -> void:
	leave_camera_mode()
	camera_app.stop()
	shell.show_detail(title, parent)

func enter_camera_mode() -> void:
	set_screen_interaction(false)
	camera_mode = true
	queue_redraw()
	move_device(CAMERA_POSITION, CAMERA_ROTATION, .32)

func restore_phone_mouse() -> void:
	if is_visible_in_tree():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func leave_camera_mode() -> void:
	if not camera_mode:
		return
	camera_mode = false
	set_screen_interaction(true)
	queue_redraw()
	move_device(READ_POSITION, READ_ROTATION, .32)

func move_device(position: Vector3, rotation: Vector3, duration: float, easing := Tween.EASE_OUT) -> void:
	if lift != null:
		lift.kill()
	lift = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(easing)
	lift.tween_property(device, "position", position, duration)
	lift.tween_property(device, "quaternion", Basis.from_euler(rotation).get_rotation_quaternion(), duration)
	var grip := reading_hand
	if rotation == MAP_ROTATION:
		var counter_turn := Basis(Vector3.BACK, -PI / 2.0)
		var corner := reading_hand.origin + Vector3((PhoneModel.SIZE.y - PhoneModel.SIZE.x) * .5, 0, 0)
		grip = Transform3D(counter_turn * reading_hand.basis, counter_turn * corner)
	lift.tween_property(hand, "position", grip.origin, duration)
	lift.tween_property(hand, "quaternion", grip.basis.get_rotation_quaternion(), duration)

func add_text(value: String) -> void:
	shell.add_text(value)

func add_card(title: String, detail := "") -> void:
	shell.add_card(title, detail)

func add_button(title: String, action: Callable) -> Button:
	return shell.add_button(title, action)

func add_switch(title: String, enabled: bool, action: Callable) -> void:
	shell.add_switch(title, enabled, action)

func places() -> Array:
	return maps.places(game)

func set_clock_format(enabled: bool) -> void:
	clock_24h = enabled
	save_settings()

func set_wallpaper(enabled: bool) -> void:
	warm_wallpaper = enabled
	save_settings()

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "clock_24h", clock_24h)
	config.set_value("display", "warm_wallpaper", warm_wallpaper)
	config.save(SavePaths.file("radion_phone.cfg"))

func project_pointer() -> Vector2:
	var uv := pointer_position / Vector2(apps.size)
	var surface := Vector3((uv.x - .5) * PhoneModel.DISPLAY.x, (.5 - uv.y) * PhoneModel.DISPLAY.y, PhoneModel.SCREEN_Z)
	return game.home.player.camera.unproject_position(device.to_global(surface))

func set_screen_interaction(enabled: bool) -> void:
	if screen_button_down:
		# Move off the control before releasing so switching modes cancels a click.
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(-1000, -1000)
		apps.push_input(motion, true)
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.position = motion.position
		apps.push_input(release, true)
		screen_button_down = false
	screen_interaction = enabled
	menu_pointer = project_pointer()
	if is_visible_in_tree():
		update_phone_pose()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if camera_mode and camera_app.handle_camera_input(event, self):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			set_screen_interaction(not screen_interaction)
		return
	if not screen_interaction:
		if event is InputEventMouseMotion:
			game.home.player.look_motion(event.relative)
		return
	menu_pointer = project_pointer()
	if event is InputEventMouseMotion:
		menu_pointer += event.relative
	var camera := game.home.player.camera
	var start := device.to_local(camera.project_ray_origin(menu_pointer))
	var direction := device.global_basis.inverse()*camera.project_ray_normal(menu_pointer)
	if absf(direction.z) < .001:
		return
	var distance := (.0071-start.z)/direction.z
	if distance < 0:
		return
	var hit := start+direction*distance
	var screen_uv := Vector2(hit.x / PhoneModel.DISPLAY.x + .5, .5 - hit.y / PhoneModel.DISPLAY.y)
	var forwarded := event.duplicate() as InputEventMouse
	forwarded.position = (screen_uv * Vector2(apps.size)).clamp(Vector2.ONE, Vector2(apps.size) - Vector2.ONE)
	forwarded.global_position = forwarded.position
	if forwarded is InputEventMouseMotion:
		forwarded.relative = forwarded.position - pointer_position
	pointer_position = forwarded.position
	menu_pointer = project_pointer()
	queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		screen_button_down = event.pressed
	apps.push_input(forwarded, true)
