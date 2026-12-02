extends Control

const APPS := [
	["messages", "Сообщения", "✉", "#326b61", preload("apps/messages.gd")],
	["map", "Карты", "⌖", "#216b85", null],
	["bank", "Банк", "$", "#6658a3", preload("apps/bank.gd")],
	["gigs", "Выступления", "♫", "#ac516a", preload("apps/gigs.gd")],
	["shop", "Магазин", "◇", "#9b583f", preload("apps/shop.gd")],
	["camera", "Камера", "▣", "#465c80", null],
	["settings", "Настройки", "⚙", "#525e72", preload("apps/settings.gd")],
	["news", "Новости", "▤", "#785998", preload("apps/news.gd")],
]
const INK := Color("#f2f5ff")
const MUTED := Color("#b0bfd5")
const SURFACE := Color("#23314a")

var phone: Control
var clock: Label
var home_clock: Label
var heading: Label
var back: Button
var scroll: ScrollContainer
var back_page := "home"
var transition: Tween
var handlers := {}
var chrome: MarginContainer
var finder: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font_size = 19
	for type in ["Button", "CheckButton"]:
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			theme.set_color(state, type, INK)
		theme.set_stylebox("normal", type, surface(SURFACE))
		theme.set_stylebox("hover", type, surface(Color("#354969")))
		theme.set_stylebox("pressed", type, surface(Color("#486488")))
	var margins := MarginContainer.new()
	chrome = margins
	add_child(margins)
	margins.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 20)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	margins.add_child(stack)
	var status := HBoxContainer.new()
	stack.add_child(status)
	clock = label("", 17, INK)
	clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	clock.size_flags_horizontal = SIZE_EXPAND_FILL
	status.add_child(clock)
	var network := label("RADION  ▰", 15, MUTED)
	network.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.add_child(network)
	heading = label("", 30, INK)
	stack.add_child(heading)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(scroll)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	stack.add_child(nav)
	back = nav_button(nav, "‹", tr("Назад"), func(): phone.show_page(back_page))
	back.name = "Back"
	nav_button(nav, "⌂", tr("Домой"), func(): phone.show_page("home")).name = "Home"
	nav_button(nav, "×", tr("Убрать телефон [P / Esc]"), func(): phone.close())

func nav_button(row: HBoxContainer, caption: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 27)
	button.pressed.connect(action)
	row.add_child(button)
	return button

func show_page(id: String) -> void:
	if id == "gallery":
		phone.camera_app.gallery(phone)
		return
	if id == "home":
		reset("", "home")
		build_home()
		return
	for entry in APPS:
		if entry[0] == id:
			reset(tr(entry[1]), "home")
			match id:
				"map": phone.maps.build(phone)
				"camera": phone.camera_app.build(phone)
				_:
					if not handlers.has(id):
						handlers[id] = entry[4].new()
					handlers[id].build(phone)
			return
	phone.show_page("home")

func show_detail(title: String, parent: String) -> void:
	reset(title, parent)

func reset(title: String, parent: String) -> void:
	chrome.show()
	if is_instance_valid(finder):
		remove_child(finder)
		finder.queue_free()
		finder = null
	if transition != null:
		transition.kill()
	for child in scroll.get_children():
		scroll.remove_child(child)
		child.queue_free()
	home_clock = null
	back_page = parent
	back.disabled = phone.page == "home"
	heading.text = title
	heading.visible = not title.is_empty()
	phone.body = VBoxContainer.new()
	phone.body.size_flags_horizontal = SIZE_EXPAND_FILL
	phone.body.add_theme_constant_override("separation", 12)
	scroll.add_child(phone.body)
	scroll.scroll_vertical = 0
	phone.body.modulate.a = 0.0
	transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	transition.tween_property(phone.body, "modulate:a", 1.0, .22)
	update_clock()
	queue_redraw()

func build_home() -> void:
	home_clock = label("", 64, INK)
	home_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	phone.body.add_child(home_clock)
	update_clock()
	phone.body.add_child(label("LATE SET", 17, MUTED))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 70
	phone.body.add_child(spacer)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	phone.body.add_child(grid)
	for entry in APPS:
		var button := Button.new()
		button.name = "App_" + str(entry[0])
		button.custom_minimum_size = Vector2(145, 78)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("normal", surface(Color(entry[3])))
		button.add_theme_stylebox_override("hover", surface(Color(entry[3]).lightened(.16)))
		button.pressed.connect(phone.show_page.bind(entry[0]))
		grid.add_child(button)
		var face := VBoxContainer.new()
		face.mouse_filter = MOUSE_FILTER_IGNORE
		face.alignment = BoxContainer.ALIGNMENT_CENTER
		button.add_child(face)
		face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var icon := label(entry[2], 27, INK)
		var caption := label(tr(entry[1]), 17, INK)
		for item in [icon, caption]:
			item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			face.add_child(item)
	var gallery := add_button(tr("Галерея"), phone.show_page.bind("gallery"))
	gallery.name = "OpenGallery"
	gallery.custom_minimum_size.y = 40

func mount_viewfinder() -> Control:
	chrome.hide()
	finder = Control.new()
	add_child(finder)
	finder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return finder

func update_clock() -> void:
	var minute := floori(fposmod(phone.game.home.night_world.day_elapsed / NightWorld.DAY_LENGTH, 1.0) * 1440.0)
	var hour := floori(minute / 60.0)
	var value := "%02d:%02d" % [hour, minute % 60]
	if not phone.clock_24h:
		value = "%d:%02d %s" % [1 + posmod(hour - 1, 12), minute % 60, "AM" if hour < 12 else "PM"]
	if clock.text != value:
		clock.text = value
	if is_instance_valid(home_clock) and home_clock.text != value:
		home_clock.text = value

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#121c30"))
	if phone.page != "home":
		return
	var warm: bool = phone.warm_wallpaper
	draw_rect(Rect2(Vector2.ZERO, size), Color("#37243b") if warm else Color("#172846"))
	draw_circle(Vector2(297, 160), 66, Color("#e29979") if warm else Color("#88afdf"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 339), Vector2(117, 180), Vector2(260, 320), Vector2(390, 222), Vector2(390, 834), Vector2(0, 834)]), Color("#69415c") if warm else Color("#29476c"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 421), Vector2(184, 300), Vector2(390, 420), Vector2(390, 834), Vector2(0, 834)]), Color("#30263e") if warm else Color("#1a2b46"))

static func surface(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(14)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, 12)
	return box

static func label(value: String, point_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_color_override("font_color", color)
	item.add_theme_font_size_override("font_size", point_size)
	return item

func add_text(value: String) -> void:
	phone.body.add_child(label(value, 19, MUTED))

func add_card(title: String, detail: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", surface(SURFACE))
	phone.body.add_child(card)
	var content := VBoxContainer.new()
	card.add_child(content)
	content.add_child(label(title, 21, INK))
	if not detail.is_empty():
		content.add_child(label(detail, 18, MUTED))

func add_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 52
	button.pressed.connect(action)
	phone.body.add_child(button)
	return button

func add_switch(title: String, enabled: bool, action: Callable) -> void:
	var setting := CheckButton.new()
	setting.text = title
	setting.button_pressed = enabled
	setting.custom_minimum_size.y = 54
	setting.toggled.connect(action)
	phone.body.add_child(setting)
