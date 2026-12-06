class_name DJStation
extends Node

const DECK_NAMES := ["A", "B"]
const FACE_SIZE := Vector2(.482,.273)
const FACE_HEIGHT := .041
const OVERHEAD_DISTANCE := 0.43
const CHANNELS := 2
const HOT_CUES := 8
# IDs in network snapshots. Keep this order stable, and append new tracks.
const BUNDLE_BASE := 100
const BUNDLED := [
	{"title": "Move Your Body", "bpm": 121.98, "first": .038, "length": 215.406,
		"artist": "Hotham", "license": "CC BY 4.0",
		"source": "https://freemusicarchive.org/music/hotham/single/move-your-body-dance-house/"},
	{"title": "DJ Dance", "bpm": 128.18, "first": .024, "length": 168.750,
		"artist": "Play House", "license": "CC0 1.0",
		"source": "https://freemusicarchive.org/music/play-house/single/dj-dance/"},
	{"title": "Club Seamus", "bpm": 112.0, "first": .106, "length": 145.789,
		"artist": "Kevin MacLeod (incompetech.com)", "license": "CC BY 4.0",
		"source": "https://incompetech.com/music/royalty-free/index.html?Search=Search&isrc=USUAN1800012"},
]
const AUDIBLE_WEIGHT := .012

const LAPTOP_PANEL := preload("res://ui/dj/laptop_panel.tscn")

var home: Home
## The venue this station plays in (house Party or Nightclub).
var party: DeckHost
var panel: PanelContainer
var library: VBoxContainer
var controller: Control
var face: MeshInstance3D
var controls_view: SubViewport
var control_camera: Camera3D
var world_hint: Label
var using_controller := false
var last_pointer := Vector2.ZERO
var info: Label
var deck_labels: Array[Label] = []
var positions: Array[HSlider] = []
var titles := ["",""]
var sources := [-1,-1]
var track_keys := ["", ""]
var bpm_origins := ["", ""]
var beat_offsets := [0.0, 0.0]
var deck_status: Array[Label] = []
var controller_message := ""
var controller_message_until := 0
var monitor := AudioStreamPlayer.new()
var monitor_deck := -1
var monitor_pan := AudioEffectPanner.new()
var monitor_pan_slot := -1
var monitor_gain_slot := -1
var mix_tween: Tween
var cues := [0.0,0.0]
var loop_starts := [-1.0,-1.0]
var loop_ends := [0.0,0.0]
var bpm_fields: Array[SpinBox] = []
var tempo_faders: Array[VSlider] = []
var loop_buttons: Array[Button] = []
var transport: Array[Button] = []
var time_labels: Array[Label] = []
var paused_decks := [false,false]
var gains := [1.0,1.0]
var trims := [0.0,0.0]
var routing := [0,1]
var hardware_dials: Array[DJDial] = []
var dial_meshes: Array[Node3D] = []
var channel_faders: Array[VSlider] = []
var cross_cap: Node3D
var load_target := -1
var scopes: Array[DeckScope] = []
var laptop_scopes: Array[DeckScope] = []
var laptop_titles: Array[Label] = []
var laptop_times: Array[Label] = []
var laptop_view: SubViewport
var loop_marks := [-1.0,-1.0]
var pad_modes := [0,0]
var pad_mode_buttons: Array[Array] = [[],[]]
var sampler: Array[AudioStreamWAV] = []
var sample_player := AudioStreamPlayer.new()
var channel_meters: Array[ProgressBar] = []
var cue_points := [PackedFloat32Array([-1,-1,-1,-1,-1,-1,-1,-1]),PackedFloat32Array([-1,-1,-1,-1,-1,-1,-1,-1])]
var cue_buttons: Array[Array] = [[],[]]
var echo := AudioEffectDelay.new()
var echo_enabled := false
var echo_beats := .5
var echo_slot := -1
var reverb := AudioEffectReverb.new()
var reverb_slot := -1
var reverb_selected := false
var pointer_drag_height := 0.0
var deck_shift := [false, false]
var camera_motion: Tween
var transitioning := false
var eq: Array[AudioEffectEQ6] = []
var low_pass: Array[AudioEffectLowPassFilter] = []
var high_pass: Array[AudioEffectHighPassFilter] = []
var deck_buses: Array[int] = []
var analyzer_slot := -1
var manual := false
var crossfade := -1.0
var cross_slider: HSlider
var bass := 0.0
var bass_phase := 1.0
var bass_average := 0.0
var refresh_delay := 0.0
var music_library := DJLibrary.new(self)
var controller_face := DJControllerFace.new(self)
var laptop_view_builder := DJLaptopView.new(self)

func _init(game_home: Home, station: DeckHost = null) -> void:
	home = game_home
	party = game_home.party if station == null else station

func setup() -> void:
	for index in range(CHANNELS):
		var bus_name := "DJ CH %d" % (index+1) if party == home.party else "Club DJ CH %d" % (index+1)
		var bus := AudioServer.get_bus_index(bus_name)
		if bus<0:
			AudioServer.add_bus()
			bus = AudioServer.bus_count-1
			AudioServer.set_bus_name(bus,bus_name)
		else:
			while AudioServer.get_bus_effect_count(bus)>0:
				AudioServer.remove_bus_effect(bus,0)
		AudioServer.set_bus_send(bus,AudioServer.get_bus_name(party.music_bus))
		deck_buses.append(bus)
		eq.append(AudioEffectEQ6.new())
		low_pass.append(AudioEffectLowPassFilter.new())
		high_pass.append(AudioEffectHighPassFilter.new())
		AudioServer.add_bus_effect(bus,eq[index])
		AudioServer.add_bus_effect(bus,low_pass[index])
		AudioServer.add_bus_effect(bus,high_pass[index])
		var capture := AudioEffectCapture.new()
		capture.buffer_length = .18
		AudioServer.add_bus_effect(bus,capture)
		set_filter(index,0)
	for index in range(2):
		route_deck(index,index)
	var mix_bus: int = party.music_bus
	echo.tap1_active = true
	echo.tap1_level_db = -12
	echo.tap2_active = false
	echo_slot = AudioServer.get_bus_effect_count(mix_bus)
	AudioServer.add_bus_effect(mix_bus,echo)
	AudioServer.set_bus_effect_enabled(mix_bus,echo_slot,false)
	reverb.room_size = 0.36
	reverb.wet = 0.23
	reverb_slot = AudioServer.get_bus_effect_count(mix_bus)
	AudioServer.add_bus_effect(mix_bus, reverb)
	AudioServer.set_bus_effect_enabled(mix_bus, reverb_slot, false)
	analyzer_slot = AudioServer.get_bus_effect_count(mix_bus)
	AudioServer.add_bus_effect(mix_bus,AudioEffectSpectrumAnalyzer.new())
	build_panel()
	controller_face.build_controller_face()
	get_viewport().size_changed.connect(refresh_controller_framing)
	laptop_view_builder.build_laptop_display()
	build_sampler()
	var cue_bus := AudioServer.get_bus_index("DJ Cue")
	if cue_bus < 0:
		AudioServer.add_bus()
		cue_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(cue_bus, "DJ Cue")
		var right := AudioEffectPanner.new()
		right.pan = 1.0
		AudioServer.add_bus_effect(cue_bus, right)
	monitor.bus = "DJ Cue"
	monitor.volume_db = -25.0
	add_child(monitor)
	# Panner folds both input channels into the selected side at full pan.
	# Average the two channels to keep split monitoring from boosting the room.
	var split_gain := AudioEffectAmplify.new()
	split_gain.volume_db = -6.0206
	monitor_gain_slot = AudioServer.get_bus_effect_count(party.music_bus)
	AudioServer.add_bus_effect(party.music_bus, split_gain)
	AudioServer.set_bus_effect_enabled(party.music_bus, monitor_gain_slot, false)
	monitor_pan.pan = -1.0
	monitor_pan_slot = AudioServer.get_bus_effect_count(party.music_bus)
	AudioServer.add_bus_effect(party.music_bus, monitor_pan)
	AudioServer.set_bus_effect_enabled(party.music_bus, monitor_pan_slot, false)
	music_library.load_folder_setting()

func build_panel() -> void:
	panel = LAPTOP_PANEL.instantiate()
	home.hud.root.add_child(panel)
	panel.get_node("%ControllerButton").pressed.connect(func(): open(false))
	panel.get_node("%CloseButton").pressed.connect(close)
	info = panel.get_node("%Info")
	library = panel.get_node("%Library")
	for index in range(2):
		laptop_view_builder.build_track_display(panel.get_node("%TrackDisplays"),index)
	music_library.build_ui(panel.get_node("%Toolbar"),library)
	panel.hide()

func move_fader(slider: Slider, cap: Node3D, vertical: bool) -> void:
	var rect := slider.get_global_rect()
	var amount := inverse_lerp(slider.min_value,slider.max_value,slider.value)
	var point := rect.get_center()
	if vertical:
		point.y = lerpf(rect.end.y-8,rect.position.y+8,amount)
	else:
		point.x = lerpf(rect.position.x+8,rect.end.x-8,amount)
	var uv := point/Vector2(controls_view.size)
	cap.position = Vector3((uv.x-.5)*FACE_SIZE.x,FACE_HEIGHT+.005,(uv.y-.5)*FACE_SIZE.y)

func face_pointer(camera: Camera3D, pointer: Vector2, height: float = 0.0) -> Vector2:
	var ray := camera.project_ray_origin(pointer)
	var direction := camera.project_ray_normal(pointer)
	var normal := face.global_basis.z.normalized()
	var distance := direction.dot(normal)
	if absf(distance)<.0001:
		return Vector2(-10000,-10000)
	var along := ((face.global_position-ray).dot(normal) + height) / distance
	if along<0:
		return Vector2(-10000,-10000)
	var point := face.to_local(ray+direction*along)
	return Vector2(point.x/FACE_SIZE.x+.5,.5-point.y/FACE_SIZE.y)*Vector2(controls_view.size)

func click_controller() -> bool:
	if home.modal or not party.near_deck() or home.player.collapsed or home.player.vomiting:
		return false
	if not aimed_controller():
		return false
	open(false)
	return true

func aimed_controller() -> bool:
	var center := get_viewport().get_visible_rect().size*.5
	var pointer := face_pointer(home.player.camera,center)
	return Rect2(Vector2.ZERO,Vector2(controls_view.size)).has_point(pointer)

func _input(event: InputEvent) -> void:
	if not using_controller:
		return
	if event.is_action_pressed("pause"):
		close()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		close()
	elif event is InputEventMouse and not transitioning:
		var height := pointer_drag_height if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 else controller_face.pointer_height(event.position)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pointer_drag_height = controller_face.pointer_height(event.position)
			height = pointer_drag_height
		var mapped := face_pointer(control_camera, event.position, height)
		var forwarded := event.duplicate() as InputEventMouse
		forwarded.position = mapped
		forwarded.global_position = mapped
		if forwarded is InputEventMouseMotion:
			forwarded.relative = mapped-last_pointer
		last_pointer = mapped
		controls_view.push_input(forwarded,true)
		controller_face.update_hover(controls_view.gui_get_hovered_control())
	elif event.is_action_pressed("delegate_staff") and party!=home.party:
		(party as Nightclub).shift.assign_staff()
	elif event is InputEventKey:
		controls_view.push_input(event.duplicate(),true)
	else:
		return
	get_viewport().set_input_as_handled()


static func build_laptop(station, studio: bool = false) -> void:
	var deck: Node3D = station.deck
	if studio:
		var model := preload("res://assets/studio/laptop-15-6-inch-open.glb").instantiate() as Node3D
		model.name = "StudioLaptop"
		deck.add_child(model)
		model.position = Vector3(-0.44, -0.035, -0.20)
		var lcd := model.find_child("Screen", true, false) as MeshInstance3D
		var anchor := Node3D.new()
		anchor.name = "LaptopScreen"
		deck.add_child(anchor)
		anchor.global_position = lcd.to_global(lcd.get_aabb().get_center())
		anchor.set_meta("display_mesh", anchor.get_path_to(lcd))
		return
	var laptop := preload("res://assets/dj/open_laptop.glb").instantiate() as Node3D
	deck.add_child(laptop)
	laptop.position = Vector3(0,.002,-.311)
	var screen := Node3D.new()
	screen.name = "LaptopScreen"
	deck.add_child(screen)
	screen.position = laptop.position+Vector3(0,.1313,-.136)
	screen.rotation.x = -.250


func build_sampler() -> void:
	sample_player.bus = AudioServer.get_bus_name(party.music_bus)
	sample_player.volume_db = -15
	add_child(sample_player)
	for sample in range(8):
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 22050
		var data := PackedByteArray()
		data.resize(8820)
		var noise := RandomNumberGenerator.new()
		noise.seed = 331+sample
		for i in range(4410):
			var t := float(i)/22050
			var tone := sin(TAU*(62+sample*41)*t+2.6*(1-exp(-t*65)))
			var decay := exp(-t*(22+sample*5))
			var level := lerpf(tone,noise.randf_range(-1,1),float(sample%4)*.23)*decay
			data.encode_s16(i*2,int(level*22000))
		stream.data = data
		sampler.append(stream)

func hot_cue(index: int, slot: int) -> void:
	if Input.is_action_pressed("cue_clear_modifier"):
		cue_points[index][slot] = -1.0
		return
	if not party.music[index].playing:
		return
	if cue_points[index][slot]<0:
		cue_points[index][slot] = deck_position(index)
	else:
		loop_starts[index] = -1.0
		seek(index,cue_points[index][slot])



func set_pad_mode(index: int, mode: int) -> void:
	pad_modes[index] = mode

func press_pad(index: int, slot: int) -> void:
	match int(pad_modes[index]):
		0:
			if deck_shift[index]:
				cue_points[index][slot] = -1.0
			else:
				hot_cue(index, slot)
		1:
			echo_beats = [.25,.5,1.0][slot%3]
			set_fx_depth(-0.15 + slot * 0.12)
			toggle_echo()
		2:
			loop_starts[index] = -1.0
			var beats := [-8,-4,-2,-1,1,2,4,8]
			seek(index,deck_position(index)+beats[slot]*60.0/bpm_fields[index].value)
		3:
			sample_player.stream = sampler[slot]
			sample_player.play()

func finish_loop(index: int) -> void:
	var end := deck_position(index)
	if not party.music[index].playing or loop_marks[index]<0 or end-loop_marks[index]<.06:
		return
	loop_starts[index] = loop_marks[index]
	loop_ends[index] = end
	seek(index,loop_starts[index])

func beat_phase(index: int, position: float) -> float:
	return fposmod((position - beat_offsets[index]) * bpm_fields[index].value / 60.0, 1.0)

func sync_deck(index: int) -> void:
	var other := 1 - index
	var player := party.music[index]
	var reference := party.music[other]
	if not player.playing or player.stream_paused or not reference.playing or reference.stream_paused:
		show_feedback(tr("Sync · запусти обе деки"))
		return
	var own_bpm := bpm_fields[index].value
	var reference_bpm := bpm_fields[other].value * reference.pitch_scale
	var speed := reference_bpm / own_bpm
	if speed < .9 or speed > 1.1:
		show_feedback(tr("Sync · разница темпа вне ±10%% (%+.1f%%)") % ((speed - 1.0) * 100.0))
		return
	# Align to the nearest matching beat. Avoid seeking outside the track.
	var position := deck_position(index)
	var beat_length := 60.0 / own_bpm
	var phase_error := fposmod(beat_phase(other, deck_position(other)) - beat_phase(index, position) + .5, 1.0) - .5
	var target := position + phase_error * beat_length
	if target < 0.0:
		target += beat_length
	elif target >= player.stream.get_length() - .02:
		target -= beat_length
	tempo_faders[index].value = (1.0 - speed) * 10.0
	if absf(target - position) > .012:
		seek(index, target)
	var measured: bool = bpm_origins[index] == "verified" and bpm_origins[other] == "verified"
	show_feedback((tr("Sync %s · %.1f BPM") if measured else tr("Sync %s · %.1f BPM · приблизительная сетка")) % [DECK_NAMES[index], reference_bpm])

func show_feedback(message: String) -> void:
	info.text = message
	controller_message = message
	controller_message_until = Time.get_ticks_msec() + 5000
	if using_controller:
		world_hint.text = message

func route_deck(index: int, channel: int) -> void:
	routing[index] = channel
	party.music[index].bus = AudioServer.get_bus_name(deck_buses[channel])

func open(show_files: bool) -> void:
	controller_face.update_hover(null)
	load_target = -1
	if is_instance_valid(camera_motion):
		camera_motion.kill()
		transitioning = false
	home.set_modal(true)
	panel.visible = show_files
	if show_files and using_controller:
		home.player.camera.make_current()
	using_controller = not show_files
	world_hint.visible = using_controller
	if using_controller:
		var board_up := face.global_basis.z.normalized()
		var camera_up := -party.deck.global_basis.z.normalized()
		var target := face.global_position + board_up * OVERHEAD_DISTANCE
		var destination := Transform3D(Basis.IDENTITY, target).looking_at(face.global_position, camera_up)
		control_camera.global_transform = home.player.camera.global_transform
		control_camera.fov = home.player.camera.fov
		control_camera.make_current()
		controls_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		move_camera(destination, overhead_fov(), .48)
	else:
		controls_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		music_library.refresh_library()

func open_deck_library(index: int) -> void:
	open(true)
	load_target = index
	info.text = tr("LOAD %s · двойной щелчок загружает трек") % DECK_NAMES[index]

func overhead_fov() -> float:
	var view_size := get_viewport().get_visible_rect().size
	var aspect := view_size.x / maxf(1.0, view_size.y)
	var framed_height := maxf(FACE_SIZE.y / 0.79, FACE_SIZE.x / maxf(0.01, aspect * 0.89))
	return rad_to_deg(2.0 * atan(framed_height / (2.0 * OVERHEAD_DISTANCE)))

func refresh_controller_framing() -> void:
	if using_controller and not transitioning:
		control_camera.fov = overhead_fov()
		controller_face.update_hover(null)

func close() -> void:
	stop_monitor()
	controller_face.update_hover(null)
	panel.hide()
	if using_controller:
		move_camera(home.player.camera.global_transform,home.player.camera.fov,.34)
		camera_motion.finished.connect(finish_close)
		return
	finish_close()

func finish_close() -> void:
	controller_face.update_hover(null)
	home.player.camera.make_current()
	controls_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	using_controller = false
	world_hint.hide()
	home.set_modal(false)

func move_camera(destination: Transform3D, fov: float, duration: float) -> void:
	if is_instance_valid(camera_motion):
		camera_motion.kill()
	transitioning = true
	camera_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	camera_motion.tween_property(control_camera,"global_transform",destination,duration)
	camera_motion.tween_property(control_camera,"fov",fov,duration)
	camera_motion.finished.connect(func():
		transitioning = false
		var pointer := get_viewport().get_mouse_position()
		last_pointer = face_pointer(control_camera, pointer, controller_face.pointer_height(pointer))
		if using_controller and panel.visible == false and control_camera.current:
			var motion := InputEventMouseMotion.new()
			motion.position = last_pointer
			motion.global_position = last_pointer
			controls_view.push_input(motion, true)
			controller_face.update_hover(controls_view.gui_get_hovered_control())
	)

func is_open() -> bool:
	return panel.visible or using_controller








static func bundle_path(index: int) -> String:
	return "res://assets/party/%s.mp3" % BUNDLED[index].title

static func bundle_index(source: int) -> int:
	var index := source - BUNDLE_BASE
	return index if index >= 0 and index < BUNDLED.size() else -1

static func open_audio_file(path: String) -> AudioStream:
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_file(path)
		"wav": return AudioStreamWAV.load_from_file(path)
		"ogg": return AudioStreamOggVorbis.load_from_file(path)
	return null

func deck_key(index: int) -> String:
	if manual:
		return track_keys[index]
	if index == party.playing and party.music[index].stream != null:
		var title: String = party.track_titles()[party.track]
		for entry in range(BUNDLED.size()):
			if BUNDLED[entry].title == title:
				return bundle_path(entry)
	return ""

func deck_in_mix(index: int) -> bool:
	var player := party.music[index]
	if not player.playing or player.stream_paused:
		return false
	if not manual:
		return player.volume_db > -42.0 or index == party.playing
	var bus_db := AudioServer.get_bus_volume_db(deck_buses[routing[index]])
	return mix_weights()[index] > AUDIBLE_WEIGHT or db_to_linear(bus_db) > AUDIBLE_WEIGHT

func can_load(index: int) -> bool:
	if not manual and is_instance_valid(party.fader) and party.fader.is_running() and party.music[0].playing and party.music[1].playing:
		return false
	return not deck_in_mix(index)

func preparation_deck() -> int:
	var other := 1 - audible_deck() if has_playback() else 0
	if can_load(other):
		return other
	return 1 - other if can_load(1 - other) else -1

func load_file(path: String, index: int, play_now: bool) -> bool:
	if not can_load(index):
		show_feedback(tr("Дека %s в миксе · убери её фейдером или поставь на паузу") % DECK_NAMES[index])
		return false
	var bundle := -1
	for entry in range(BUNDLED.size()):
		if path == bundle_path(entry):
			bundle = entry
			break
	var stream: AudioStream
	if bundle >= 0:
		stream = load(bundle_path(bundle))
	elif FileAccess.file_exists(path):
		stream = open_audio_file(path)
	if stream == null or stream.get_length() <= 0.0:
		show_feedback(tr("Не удалось открыть %s") % path.get_file())
		return false
	var source_bpm: float = stream.bpm if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis else 0.0
	if bundle < 0:
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		else:
			stream.loop = false
			stream.bpm = 0
			stream.beat_count = 0
	var first_load: bool = not has_playback() and titles[0].is_empty() and titles[1].is_empty()
	engage()
	if monitor_deck == index:
		stop_monitor()
	var player := party.music[index]
	player.stop()
	player.stream = stream
	tempo_faders[index].set_value_no_signal(0.0)
	player.pitch_scale = 1.0
	player.stream_paused = false
	paused_decks[index] = false
	titles[index] = path.get_file().get_basename()
	track_keys[index] = path
	sources[index] = BUNDLE_BASE + bundle if bundle >= 0 else -1
	beat_offsets[index] = BUNDLED[bundle].first if bundle >= 0 else 0.0
	cues[index] = beat_offsets[index]
	loop_marks[index] = -1.0
	cue_points[index].fill(-1.0)
	loop_starts[index] = -1.0
	var bpm: float = BUNDLED[bundle].bpm if bundle >= 0 else (source_bpm if source_bpm >= 40 else 124.0)
	bpm_fields[index].set_value_no_signal(bpm)
	bpm_origins[index] = "verified" if bundle >= 0 else "estimate"
	if first_load:
		crossfade = -1.0 if index == 0 else 1.0
		cross_slider.set_value_no_signal(crossfade)
		apply_mix()
	if play_now:
		player.play(cues[index])
	show_feedback(tr("%s · %s загружен") % [DECK_NAMES[index], titles[index]])
	return true

func engage() -> void:
	if manual:
		return
	var active_deck := party.playing
	if party.music[1 - active_deck].playing and (
			not party.music[active_deck].playing or party.music[1 - active_deck].volume_db > party.music[active_deck].volume_db):
		active_deck = 1 - active_deck
	var active := party.music[active_deck]
	var phase_title: String = party.track_titles()[party.track]
	var active_bpm: float = party.track_bpm()[party.track]
	manual = true
	if is_instance_valid(party.fader):
		party.fader.kill()
	for index in range(2):
		if index == active_deck and active.playing:
			titles[index] = phase_title if active_deck == party.playing else active.stream.resource_path.get_file().get_basename()
			if titles[index].is_empty():
				titles[index] = phase_title
			sources[index] = party.track_titles().find(titles[index])
			if sources[index] >= 0:
				active_bpm = party.track_bpm()[sources[index]]
			for entry in range(BUNDLED.size()):
				if BUNDLED[entry].title == titles[index]:
					track_keys[index] = bundle_path(entry)
					active_bpm = BUNDLED[entry].bpm
					beat_offsets[index] = BUNDLED[entry].first
					bpm_origins[index] = "verified"
					break
			bpm_fields[index].set_value_no_signal(active_bpm)
			if bpm_origins[index].is_empty():
				bpm_origins[index] = "estimate"
		else:
			party.music[index].stop()
			party.music[index].stream = null
	crossfade = -1.0 if active_deck == 0 else 1.0
	cross_slider.set_value_no_signal(crossfade)
	apply_mix()

func use_builtin() -> void:
	manual = false
	stop_monitor()
	if is_instance_valid(mix_tween):
		mix_tween.kill()
	for bus in deck_buses:
		AudioServer.set_bus_volume_db(bus, 0.0)
	for index in range(2):
		titles[index] = ""
		track_keys[index] = ""
		bpm_origins[index] = ""
		beat_offsets[index] = 0.0
		sources[index] = -1
		cue_points[index].fill(-1.0)
		loop_starts[index] = -1.0
		loop_marks[index] = -1.0
		paused_decks[index] = false
		party.music[index].stream_paused = false
		tempo_faders[index].value = 0.0

func toggle_monitor(index: int) -> void:
	if monitor_deck == index:
		stop_monitor()
		return
	var player := party.music[index]
	if player.stream == null:
		show_feedback(tr("Cue L/R · сначала загрузи трек"))
		return
	monitor_deck = index
	monitor.stream = player.stream
	monitor.pitch_scale = player.pitch_scale
	monitor.play(deck_position(index) if player.playing else cues[index])
	AudioServer.set_bus_effect_enabled(party.music_bus, monitor_gain_slot, true)
	AudioServer.set_bus_effect_enabled(party.music_bus, monitor_pan_slot, true)

func stop_monitor() -> void:
	if monitor_deck < 0:
		return
	monitor_deck = -1
	monitor.stop()
	monitor.stream = null
	AudioServer.set_bus_effect_enabled(party.music_bus, monitor_pan_slot, false)
	AudioServer.set_bus_effect_enabled(party.music_bus, monitor_gain_slot, false)

func has_playback() -> bool:
	return party.music.any(func(player): return player.playing and not player.stream_paused)

func audible_deck() -> int:
	if not manual:
		return party.playing
	var weights := mix_weights()
	for index in range(2):
		if not party.music[index].playing or party.music[index].stream_paused:
			weights[index] = -1.0
	return 1 if weights[1]>weights[0] else 0

func mix_weights() -> Vector2:
	var angle := (crossfade+1)*PI*.25
	return Vector2(cos(angle)*gains[routing[0]],sin(angle)*gains[routing[1]])

func apply_mix(ramp := false) -> void:
	var weights := mix_weights()
	if is_instance_valid(mix_tween):
		mix_tween.kill()
	if ramp:
		mix_tween = create_tween().set_parallel()
	for index in range(2):
		var player := party.music[index]
		var bus := deck_buses[routing[index]]
		var target_db := linear_to_db(maxf(.0001, weights[index]))
		player.volume_db = -13 + trims[routing[index]]
		if ramp:
			var update := func(level: float): AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(.0001, level)))
			mix_tween.tween_method(update, db_to_linear(AudioServer.get_bus_volume_db(bus)), db_to_linear(target_db), .035)
		else:
			AudioServer.set_bus_volume_db(bus, target_db)

func toggle_deck(index: int) -> void:
	engage()
	var player: AudioStreamPlayer = party.music[index]
	if titles[index].is_empty():
		info.text = tr("Загрузи трек из ноутбука в деку %s.") % DECK_NAMES[index]
		return
	var position := player.get_playback_position() if player.playing else float(cues[index])
	if not player.playing:
		player.play(position)
		paused_decks[index] = false
	else:
		paused_decks[index] = not paused_decks[index]
	player.stream_paused = paused_decks[index]
	if monitor_deck == index and not player.stream_paused:
		monitor.seek(position)

func deck_position(index: int) -> float:
	return party.music[index].get_playback_position()

func jog(index: int, amount: float) -> void:
	var position := deck_position(index)
	if monitor_deck == index and not party.music[index].playing:
		position = monitor.get_playback_position()
	seek(index, position + amount)

func seek(index: int, seconds: float) -> void:
	var player := party.music[index]
	if player.stream == null:
		return
	var position := clampf(seconds, 0.0, maxf(0.0, player.stream.get_length() - .02))
	if player.playing:
		player.seek(position)
	if monitor_deck == index:
		monitor.seek(position)

func toggle_loop(index: int) -> void:
	engage()
	var player: AudioStreamPlayer = party.music[index]
	if loop_starts[index]>=0:
		loop_starts[index] = -1.0
	elif player.playing:
		var start := deck_position(index)
		loop_starts[index] = start
		loop_ends[index] = minf(player.stream.get_length()-.03,start+240.0/bpm_fields[index].value)
		if loop_ends[index]-start<.06:
			loop_starts[index] = -1.0

func set_eq(value: float, index: int, band: int) -> void:
	engage()
	var gain := value*12.0 if value>=0 else value*30.0
	eq[index].set_band_gain_db(band*2,gain)
	eq[index].set_band_gain_db(band*2+1,gain)

func toggle_echo() -> void:
	echo_enabled = not echo_enabled
	apply_beat_fx()

func cycle_beat_fx() -> void:
	reverb_selected = not reverb_selected
	apply_beat_fx()

func apply_beat_fx() -> void:
	AudioServer.set_bus_effect_enabled(party.music_bus, echo_slot, echo_enabled and not reverb_selected)
	AudioServer.set_bus_effect_enabled(party.music_bus, reverb_slot, echo_enabled and reverb_selected)

func set_fx_depth(value: float) -> void:
	echo.tap1_level_db = -15.0 + value * 13.0
	reverb.wet = lerpf(0.02, 0.44, (value + 1.0) * 0.5)

func set_filter(index: int, value: float) -> void:
	var bus := deck_buses[index]
	AudioServer.set_bus_effect_enabled(bus,1,value<-.01)
	AudioServer.set_bus_effect_enabled(bus,2,value>.01)
	low_pass[index].cutoff_hz = 18000*pow(.012,-minf(value,0))
	high_pass[index].cutoff_hz = 30*pow(130,maxf(value,0))

func current_title() -> String:
	return titles[audible_deck()] if manual else party.track_titles()[party.track]

func current_builtin() -> int:
	if not manual:
		return party.track
	var source: int = sources[audible_deck()]
	var bundle := bundle_index(source)
	return party.track_titles().find(BUNDLED[bundle].title) if bundle >= 0 else source

func dance_phase() -> float:
	var deck := audible_deck()
	return fposmod(deck_position(deck)*bpm_fields[deck].value/60.0,1.0)

func update_bass(delta: float) -> void:
	var instance := AudioServer.get_bus_effect_instance(party.music_bus,analyzer_slot) as AudioEffectSpectrumAnalyzerInstance
	var sample := 0.0
	if instance!=null and has_playback():
		var channels := instance.get_magnitude_for_frequency_range(38,155)
		sample = maxf(channels.x,channels.y)
	bass = lerpf(bass,clampf(sample*30,0,1),minf(1,delta*12))
	bass_phase = minf(1,bass_phase+delta*2.2)
	if bass_phase>.42 and sample>maxf(.004,bass_average*1.55):
		bass_phase = 0.0
	bass_average = lerpf(bass_average,sample,minf(1,delta*2))

func _process(delta: float) -> void:
	if not is_instance_valid(panel):
		return
	if music_library.scanning:
		music_library.scan_step()
	if monitor_deck >= 0:
		if not monitor.playing or monitor.stream != party.music[monitor_deck].stream:
			stop_monitor()
		else:
			monitor.pitch_scale = party.music[monitor_deck].pitch_scale
	for index in range(2):
		if loop_starts[index]>=0 and party.music[index].playing and deck_position(index)>=loop_ends[index]:
			seek(index,loop_starts[index])
	update_bass(delta)
	if echo_enabled:
		var bpm: float = bpm_fields[audible_deck()].value if manual else party.track_bpm()[party.track]
		echo.tap1_delay_ms = 60000.0/bpm*echo_beats
	if not is_open() and not party.near_deck():
		return
	refresh_delay -= delta
	if refresh_delay>0:
		return
	refresh_delay = .10
	var channel_samples: Array[PackedVector2Array] = []
	for channel in range(CHANNELS):
		var bus := deck_buses[channel]
		var capture := AudioServer.get_bus_effect(bus,3) as AudioEffectCapture
		var available := capture.get_frames_available()
		channel_samples.append(capture.get_buffer(mini(available,4096)) if available>0 else PackedVector2Array())
		capture.clear_buffer()
		var peak := maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0))
		channel_meters[channel].value = clampf((peak+48.0)/48.0,0,1)
	if panel.visible:
		music_library.update_load_buttons()
	if is_instance_valid(cross_cap):
		move_fader(cross_slider,cross_cap,false)
	if not using_controller:
		controls_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	laptop_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	for index in range(2):
		var player: AudioStreamPlayer = party.music[index]
		scopes[index].samples = channel_samples[routing[index]] if player.playing and not player.stream_paused else PackedVector2Array()
		scopes[index].queue_redraw()
		laptop_scopes[index].samples = scopes[index].samples
		laptop_scopes[index].queue_redraw()
		for mode in range(4):
			pad_mode_buttons[index][mode].set_pressed_no_signal(pad_modes[index]==mode)
		for slot in range(HOT_CUES):
			cue_buttons[index][slot].set_pressed_no_signal(pad_modes[index]==0 and cue_points[index][slot]>=0)
		var title: String = titles[index] if manual else (party.track_titles()[party.track] if player.playing else "")
		deck_labels[index].text = title if not title.is_empty() else tr("Дека пуста")
		loop_buttons[index].set_pressed_no_signal(loop_starts[index]>=0)
		transport[index].tooltip_text = "PAUSE" if player.playing and not player.stream_paused else "PLAY"
		var length: float = player.stream.get_length() if player.stream!=null else 0.0
		positions[index].max_value = maxf(.01, length)
		positions[index].editable = length > 0.0
		bpm_fields[index].editable = manual and not title.is_empty()
		var status := tr("Пусто")
		if not title.is_empty():
			status = tr("Пауза") if player.playing and player.stream_paused else (tr("Играет") if player.playing else tr("Загружено"))
		if deck_in_mix(index):
			status += " · " + tr("В миксе")
		if index == monitor_deck:
			status += " · Cue L/R"
		deck_status[index].text = status
		time_labels[index].text = "%s / %s" % [format_time(deck_position(index)),format_time(length)]
		laptop_titles[index].text = "%s   %s   ·   %s" % [DECK_NAMES[index], deck_labels[index].text, status]
		var origin: String = {"verified": tr("проверено"), "estimate": tr("оценка"), "manual": tr("вручную")}.get(bpm_origins[index], "")
		laptop_times[index].text = "%s     %.1f BPM  %s" % [time_labels[index].text,bpm_fields[index].value*player.pitch_scale,origin]
		bpm_fields[index].suffix = "BPM · " + origin if not origin.is_empty() else "BPM"
		bpm_fields[index].visible = not title.is_empty()
		if not positions[index].has_focus() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			positions[index].set_value_no_signal(deck_position(index))
	if using_controller:
		world_hint.text = controller_message if Time.get_ticks_msec() < controller_message_until else (
			"A · %s    B · %s    Esc / ПКМ" % [deck_status[0].text, deck_status[1].text])

func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%02d:%02d" % [whole/60,whole%60]

