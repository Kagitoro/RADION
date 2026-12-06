extends RefCounted

const BOUNDS := Rect2(-79, -59, 87, 95)
const ACCENT := Color("#75dec5")
const IDS := ["home", "radion", "night_shop", "supermarket", "deck_room", "metro", "story", "skyline"]
const Residential := preload("res://scripts/world/residential_district.gd")
const Industrial := preload("res://scripts/world/industrial_district.gd")

var game: NightGame
var map_view: Control
var destination: Label
var selected := -1
var selected_id := ""
var bounds := BOUNDS
var scale_factor := 1.0
var zoom := 1.0
var pan := Vector2.ZERO
var labels: Array[Button] = []
var label_rects: Array[Rect2] = []
var normal_style: StyleBoxFlat
var selected_style: StyleBoxFlat

func build(phone) -> void:
	game = phone.game
	labels.clear()
	label_rects.clear()
	normal_style = marker_style(Color("#203746"), Color("#45606d"))
	selected_style = marker_style(Color("#725a30"), Color("#f2c675"))
	var root: Control = phone.shell.mount_viewfinder()
	# Keep the existing screen texture and inverse-project input through its rotation.
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	root.size = Vector2(834, 390)
	root.position = Vector2(390, 0)
	root.rotation = PI / 2.0
	var backdrop := ColorRect.new()
	backdrop.color = Color("#101d29")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var header := HBoxContainer.new()
	root.add_child(header)
	header.position = Vector2(16, 8)
	header.size = Vector2(802, 42)
	header.add_theme_constant_override("separation", 18)
	control(header, "‹", phone.show_page.bind("home")).name = "MapBack"
	var title := Label.new()
	title.text = tr("Карта города")
	title.add_theme_font_size_override("font_size", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	control(header, "−", change_zoom.bind(-.25))
	control(header, "+", change_zoom.bind(.25))
	control(header, tr("Все места"), fit_all).name = "MapFit"
	map_view = Control.new()
	root.add_child(map_view)
	map_view.position = Vector2(0, 56)
	map_view.size = Vector2(834, 270)
	map_view.clip_contents = true
	map_view.draw.connect(draw_map)
	map_view.gui_input.connect(map_input)
	for index in range(IDS.size()):
		var button := Button.new()
		button.name = "MapPlace_" + IDS[index]
		button.add_theme_font_size_override("font_size", 16)
		button.pressed.connect(select_place.bind(index))
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		map_view.add_child(button)
		labels.append(button)
	var footer := HBoxContainer.new()
	root.add_child(footer)
	footer.position = Vector2(20, 336)
	footer.size = Vector2(794, 42)
	footer.add_theme_constant_override("separation", 16)
	destination = Label.new()
	destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	destination.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(destination)
	control(footer, tr("Снять ориентир"), clear_destination).name = "MapClear"
	select_id(selected_id)

func control(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(44, 40)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func marker_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	return style

func select_id(id: String) -> void:
	selected_id = id if IDS.has(id) else ""
	selected = IDS.find(selected_id)
	if is_instance_valid(map_view):
		map_view.queue_redraw()

func select_place(index: int) -> void:
	select_id(IDS[index])

func clear_destination() -> void:
	select_id("")

func open_place(phone, id: String) -> void:
	phone.show_page("map")
	select_id(id)

func fit_all() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	map_view.queue_redraw()

func change_zoom(amount: float) -> void:
	zoom = clampf(zoom + amount, 1.0, 4.0)
	map_view.queue_redraw()

func map_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan += event.relative
		map_view.queue_redraw()
	if not event is InputEventMouseButton or not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: change_zoom(.25)
		MOUSE_BUTTON_WHEEL_DOWN: change_zoom(-.25)
		MOUSE_BUTTON_LEFT:
			var list := places(game)
			for index in range(list.size()):
				if labels[index].visible and map_point(list[index][1]).distance_to(event.position) < 14:
					select_place(index)
					break

func places(game: NightGame) -> Array:
	var world := game.home.night_world
	var subway := SubwayStation.OPENING.get_center()
	var target := Vector3.ZERO
	if game.intro.home_soundcheck_done and not game.intro.first_set_done:
		target = world.street.to_local(world.nightclub.staff[2].global_position)
	return [
		[tr("Дом"), Vector3.ZERO],
		["RADION", world.nightclub.position + Vector3(0, 0, Nightclub.ENTRY_Z)],
		["Night Shop", world.shop.position],
		["Northside Supermarket", world.retail[0].position + Vector3(0, 0, 5)],
		["Deck Room", world.retail[1].position - Vector3(0, 0, 4.5)],
		[tr("Метро"), Vector3(subway.x, 0, subway.y)],
		[tr("Цель"), target],
		["Skyline Rooftop", world.delivery.tower.position + Vector3(2.53, 0, 9.6)],
	]

func map_point(point: Vector3) -> Vector2:
	var center := Vector2(point.x, point.z) - bounds.get_center()
	return map_view.size * .5 + center * scale_factor * zoom + pan

func world_rect(area: Rect2) -> Rect2:
	var start := map_point(Vector3(area.position.x, 0, area.position.y))
	return Rect2(start, area.size * scale_factor * zoom)

func road(points: Array, width := 5.0) -> void:
	var line := PackedVector2Array()
	for point: Vector3 in points:
		line.append(map_point(point))
	map_view.draw_polyline(line, Color("#364b5b"), width * zoom, true)
	map_view.draw_polyline(line, Color("#77909c"), maxf(1.0, width * zoom - 3), true)

func draw_map() -> void:
	var list := places(game)
	var player := game.home.night_world.street.to_local(game.home.player.global_position)
	bounds = BOUNDS.expand(Vector2(player.x, player.z))
	for place in list:
		var point: Vector3 = place[1]
		bounds = bounds.expand(Vector2(point.x, point.z))
	bounds = bounds.grow(12)
	scale_factor = minf((map_view.size.x - 270) / bounds.size.x, (map_view.size.y - 65) / bounds.size.y)
	map_view.draw_rect(Rect2(Vector2.ZERO, map_view.size), Color("#162834"))
	for x in range(0, int(map_view.size.x), 32):
		map_view.draw_line(Vector2(x, 0), Vector2(x, map_view.size.y), Color("#1b303c"))
	for y in range(0, int(map_view.size.y), 32):
		map_view.draw_line(Vector2(0, y), Vector2(map_view.size.x, y), Color("#1b303c"))
	for area in [NightDistrict.BOUNDS, Residential.BOUNDS, Industrial.BOUNDS]:
		map_view.draw_rect(world_rect(area), Color("#203d42"))
	# Residential plots use the same layout coordinates as the actual district.
	for lot in Residential.LOTS:
		map_view.draw_rect(world_rect(Rect2(lot[1] - 4, lot[2] - 3, 8, 6)), Color("#32545a"))
	road([Vector3(-55.3, 0, -173.3), Vector3(-55.3, 0, 96)], 7)
	road([Vector3(-102, 0, Residential.CROSS_Z), Vector3(-17, 0, Residential.CROSS_Z)], 6)
	var route: Array = NightDistrict.TRAFFIC_ROUTE.duplicate()
	route.append(route[0])
	road(route, 6)
	road([Vector3(-55.3, 0, -47), Vector3(-68, 0, -47)], 4)
	for index in range(list.size()):
		if IDS[index] == "story" and not game.intro.objective.visible:
			continue
		var point: Vector3 = list[index][1]
		map_view.draw_rect(world_rect(Rect2(point.x - 3, point.z - 3, 6, 6)), Color("#42616b"))
	if selected_id == "story" and not game.intro.objective.visible:
		clear_destination()
	if selected >= 0:
		var goal: Vector3 = list[selected][1]
		map_view.draw_dashed_line(map_point(player), map_point(goal), Color("#f2c675"), 2, 7)
		var caption: String = game.intro.objective.text if selected_id == "story" else list[selected][0]
		destination.text = "%s  ·  %d m" % [caption, roundi(Vector2(goal.x - player.x, goal.z - player.z).length())]
	else:
		destination.text = tr("Выберите место на карте")
	layout_labels(list)
	var at := map_point(player)
	var forward := game.home.night_world.street.global_basis.inverse() * -game.home.player.camera.global_basis.z
	var heading := Vector2(forward.x, forward.z).normalized()
	if heading.is_zero_approx():
		heading = Vector2.UP
	var side := heading.orthogonal()
	map_view.draw_circle(at, 13, Color("#143b4f"))
	map_view.draw_colored_polygon(PackedVector2Array([at + heading * 11, at - heading * 7 + side * 7, at - heading * 4, at - heading * 7 - side * 7]), Color("#80ddff"))
	map_view.draw_string(ThemeDB.fallback_font, Vector2(799, 28), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#9db9c6"))
	map_view.draw_line(Vector2(805, 39), Vector2(805, 57), ACCENT, 2)

func layout_labels(list: Array) -> void:
	label_rects.clear()
	for index in range(list.size()):
		var button := labels[index]
		button.visible = IDS[index] != "story" or game.intro.objective.visible
		if not button.visible:
			continue
		button.text = list[index][0]
		var width := ThemeDB.fallback_font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24
		var size := Vector2(width, 30)
		var point := map_point(list[index][1])
		var rect := Rect2(point + Vector2(16, -15), size)
		for attempt in range(18):
			var offset := Vector2(16, -15 + (attempt / 2) * 34)
			if attempt % 2 == 1:
				offset = Vector2(-size.x - 16, -15 - (attempt / 2) * 34)
			rect.position = (point + offset).clamp(Vector2(14, 6), map_view.size - size - Vector2(14, 6))
			if not label_rects.any(func(other: Rect2): return other.grow(4).intersects(rect)):
				break
		button.position = rect.position
		button.size = size
		button.add_theme_stylebox_override("normal", selected_style if index == selected else normal_style)
		map_view.draw_line(point, rect.get_center(), Color("#577582"), 1, true)
		map_view.draw_circle(point, 6, Color("#f2c675") if index == selected else ACCENT)
		map_view.draw_circle(point, 2, Color("#12212b"))
		label_rects.append(rect)
