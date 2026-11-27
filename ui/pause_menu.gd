class_name PauseMenu
extends Control
## Pause overlay for the night game. It only reports what the player chose;
## NightGame decides what each choice does.

signal resume_requested
signal intro_requested
signal new_party_requested
signal main_menu_requested
## Player confirmed "Start over" (progress will be wiped).
signal restart_requested
signal music_volume_changed(value: float)
signal steps_volume_changed(value: float)
signal mouse_sensitivity_changed(value: float)
## Locale code from GameSettings.LANGUAGES ("" = system language).
signal language_changed(code: String)
signal graphics_changed(level: int)

## Input Map actions and captions shown in the controls cheat sheet.
const CONTROLS := [
	[["interact"],"Ноутбук / разговор"],
	[["open_mixer"],"Контроллер"],
	[["track_1","track_2","track_3"],"Треки"],
	[["beat_mix"],"Сведение"],
	[["inventory"],"Инвентарь"],
	[["extinguish"],"Потушить"],
	[["flashlight"],"Фонарь"],
	[["vomit"],"Тошнит"],
]

@onready var settings: SettingsBox = $Window/Content/Body/Side/Settings

func _ready() -> void:
	%ResumeButton.pressed.connect(resume_requested.emit)
	%IntroButton.pressed.connect(intro_requested.emit)
	%NewPartyButton.pressed.connect(new_party_requested.emit)
	%MainMenuButton.pressed.connect(main_menu_requested.emit)
	%RestartButton.pressed.connect(func(): %RestartConfirm.popup_centered())
	%RestartConfirm.confirmed.connect(restart_requested.emit)
	settings.level_changed.connect(func(key: String, value: float):
		match key:
			"music": music_volume_changed.emit(value)
			"steps": steps_volume_changed.emit(value)
			"mouse": mouse_sensitivity_changed.emit(value)
			"master": GameSettings.set_level(key, value); GameSettings.apply_master(value)
	)
	settings.language_changed.connect(language_changed.emit)
	settings.graphics_changed.connect(graphics_changed.emit)
	var grid: GridContainer = %Controls
	for entry in CONTROLS:
		var keys := PackedStringArray()
		for action in entry[0]:
			for event in InputMap.action_get_events(action):
				if event is InputEventKey:
					keys.append(OS.get_keycode_string(event.physical_keycode if event.physical_keycode != 0 else event.keycode))
					break
		if keys.is_empty():
			continue
		var cap := UIKit.keycap("/".join(keys))
		cap.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		grid.add_child(cap)
		var caption := UIKit.label(str(entry[1]),13)
		caption.add_theme_color_override("font_color",UIKit.MUTED)
		grid.add_child(caption)
	for button in [%ResumeButton,%IntroButton,%NewPartyButton,%MainMenuButton]:
		MenuFx.light_on_focus(button)
	visibility_changed.connect(func():
		if visible:
			settings.sync()
			MenuFx.pop_in(%Window)
			%ResumeButton.grab_focus.call_deferred()
	)
