class_name DJLibrary
extends RefCounted
## Laptop music library: folder choice, background scan, search and loading the selection into a deck.

const FORMATS := ["mp3", "wav", "ogg"]
static var CONFIG := SavePaths.file("dj_library.cfg")
var chooser: FileDialog
var listing: ItemList
var search: LineEdit
var folder_label: Label
var bundled_view := true
var source_button: OptionButton
var load_buttons: Array[Button] = []
var prepare_button: Button
var selection_info: Label
var local_details: Dictionary = {}
var folder := ""
var files := PackedStringArray()
var pending := PackedStringArray()
var directory: DirAccess
var scan_path := ""
var scanning := false
var station: DJStation

func _init(owner_node: DJStation) -> void:
	station = owner_node

## Restores the last chosen folder, falling back to the system Music folder.
func load_folder_setting() -> void:
	var config := ConfigFile.new()
	folder = OS.get_system_dir(OS.SYSTEM_DIR_MUSIC)
	if config.load(CONFIG)==OK:
		folder = str(config.get_value("library","folder",folder))
	if not DirAccess.dir_exists_absolute(folder):
		folder = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)

## Builds the search bar, file list and load buttons inside the laptop panel.
func build_ui(toolbar: HBoxContainer, box: VBoxContainer) -> void:
	source_button = OptionButton.new()
	source_button.add_item(tr("В комплекте"))
	source_button.add_item(tr("Моя папка"))
	source_button.item_selected.connect(func(index):
		bundled_view = index == 0
		if not bundled_view and files.is_empty() and not scanning:
			scan_folder()
		else:
			refresh_library()
	)
	toolbar.add_child(UIKit.button(tr("Выбрать папку"),choose_folder))
	toolbar.add_child(source_button)
	toolbar.add_child(UIKit.button(tr("Обновить"),scan_folder))
	search = LineEdit.new()
	search.placeholder_text = tr("Поиск по названию и подпапке")
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(_query): refresh_library())
	toolbar.add_child(search)
	folder_label = UIKit.label("",14)
	folder_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(folder_label)
	listing = ItemList.new()
	listing.size_flags_vertical = Control.SIZE_EXPAND_FILL
	listing.item_activated.connect(func(_index): activate_selection())
	listing.item_selected.connect(func(_index): update_details())
	box.add_child(listing)
	selection_info = UIKit.label("", 13)
	selection_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(selection_info)
	var load_row := HBoxContainer.new()
	box.add_child(load_row)
	prepare_button = UIKit.button(tr("Подготовить следующую деку"), prepare_selection)
	load_row.add_child(prepare_button)
	for index in range(2):
		var button := UIKit.button(tr("Загрузить в %s") % DJStation.DECK_NAMES[index], load_selection.bind(index, false))
		load_buttons.append(button)
		load_row.add_child(button)
	chooser = FileDialog.new()
	chooser.title = tr("Папка с музыкой")
	chooser.access = FileDialog.ACCESS_FILESYSTEM
	chooser.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	chooser.dir_selected.connect(func(path: String):
		folder = path
		var config := ConfigFile.new()
		config.set_value("library","folder",folder)
		config.save(CONFIG)
		scan_folder()
	)
	station.add_child(chooser)

func choose_folder() -> void:
	if DirAccess.dir_exists_absolute(folder):
		chooser.current_dir = folder
	chooser.popup_centered_ratio(.72)

func scan_folder() -> void:
	bundled_view = false
	source_button.select(1)
	files.clear()
	local_details.clear()
	pending = PackedStringArray([folder])
	directory = null
	scanning = true
	refresh_library()

func scan_step() -> void:
	for index in range(250):
		if directory==null:
			if pending.is_empty():
				scanning = false
				files.sort()
				refresh_library()
				return
			scan_path = pending[-1]
			pending.resize(pending.size()-1)
			directory = DirAccess.open(scan_path)
			if directory==null:
				continue
			directory.list_dir_begin()
		var entry := directory.get_next()
		if entry.is_empty():
			directory = null
			continue
		if directory.is_link(entry):
			continue
		var path := scan_path.path_join(entry)
		if directory.current_is_dir():
			pending.append(path)
		elif entry.get_extension().to_lower() in FORMATS:
			files.append(path)

func selected_path() -> String:
	var selected := listing.get_selected_items()
	return "" if selected.is_empty() else str(listing.get_item_metadata(selected[0]))

func loaded_label(path: String) -> String:
	var decks := PackedStringArray()
	for deck in range(2):
		if station.deck_key(deck) == path:
			decks.append(DJStation.DECK_NAMES[deck])
	return "/".join(decks) if not decks.is_empty() else "—"

func refresh_library() -> void:
	var query := search.text.strip_edges().to_lower()
	var selected := selected_path()
	listing.clear()
	if bundled_view:
		for entry in range(DJStation.BUNDLED.size()):
			var track: Dictionary = DJStation.BUNDLED[entry]
			if not query.is_empty() and not track.title.to_lower().contains(query):
				continue
			var path := DJStation.bundle_path(entry)
			var row := listing.add_item("%s   ·   %.2f BPM ✓   ·   %s   ·   %s" % [
				track.title, track.bpm, station.format_time(track.length), loaded_label(path)])
			listing.set_item_metadata(row, path)
			var license_url := "https://creativecommons.org/licenses/by/4.0/" if track.license == "CC BY 4.0" else "https://creativecommons.org/publicdomain/zero/1.0/"
			listing.set_item_tooltip(row, "%s · %s · %s\n%s\n%s" % [
				track.title, track.artist, track.license, track.source, license_url])
			if path == selected:
				listing.select(row)
		folder_label.text = tr("Трек  ·  проверенный BPM  ·  длительность  ·  дека")
	else:
		for path in files:
			var label := path.trim_prefix(folder.trim_suffix("/") + "/")
			if query.is_empty() or label.to_lower().contains(query):
				var index := listing.add_item("%s   ·   %s" % [label, loaded_label(path)])
				listing.set_item_metadata(index, path)
				if path == selected:
					listing.select(index)
		folder_label.text = "%s   ·   %s" % [folder, tr("Поиск файлов…") if scanning else tr("%d треков") % listing.item_count]
	update_details()

func update_details() -> void:
	var path := selected_path()
	selection_info.text = tr("Загрузи трек в свободную деку. Запусти её на пульте и переведи кроссфейдер.")
	if not path.is_empty() and not bundled_view:
		if not local_details.has(path):
			var stream := DJStation.open_audio_file(path)
			var bpm: float = stream.bpm if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis else 0.0
			local_details[path] = [bpm if bpm >= 40 else 124.0, stream.get_length() if stream != null else 0.0]
		var details: Array = local_details[path]
		selection_info.text = tr("%.1f BPM · оценка   |   %s   |   дека %s") % [
			details[0], station.format_time(details[1]), loaded_label(path)]
	update_load_buttons()

func update_load_buttons() -> void:
	var has_selection := not selected_path().is_empty()
	var target := station.preparation_deck()
	prepare_button.disabled = not has_selection or target < 0
	prepare_button.text = tr("Подготовить деку %s") % DJStation.DECK_NAMES[target] if target >= 0 else tr("Обе деки в миксе")
	for index in range(2):
		load_buttons[index].disabled = not has_selection or not station.can_load(index)

func prepare_selection() -> void:
	var deck := station.preparation_deck()
	if deck >= 0:
		load_selection(deck, false)
	else:
		station.show_feedback(tr("Освободи одну деку перед загрузкой"))

func activate_selection() -> void:
	if station.load_target >= 0:
		load_selection(station.load_target, false)
	else:
		prepare_selection()

func load_selection(index: int, play_now: bool) -> void:
	var path := selected_path()
	if path.is_empty():
		station.show_feedback(tr("Выбери трек в списке."))
		return
	if station.load_file(path, index, play_now):
		refresh_library()
