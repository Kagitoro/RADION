extends RefCounted

const CLUB_TRACK = preload("res://assets/party/DJ Dance.mp3")

var home: Node
const EditableWorld := preload("res://scripts/world/editable_world.gd")
const PhoneBody := preload("res://scripts/phone/phone_body.gd")
var doors := {}
var doors_by_id := {}
var door_ids := {}
var host_supports_door_ids := false
var club_track: AudioStreamMP3
var time_since_snapshot := 0.2

func _init(world: Node) -> void:
	home = world
	club_track = CLUB_TRACK.duplicate()
	club_track.loop = true
	for door in home.get_tree().get_nodes_in_group("map_doors"):
		if home.is_ancestor_of(door):
			doors[String(home.get_path_to(door))] = door
			var id := EditableWorld.target_for(home, door)
			if not id.is_empty():
				doors_by_id[id] = door
				door_ids[door] = id

func door_address(door: Node3D) -> String:
	var path := String(home.get_path_to(door))
	return door_ids.get(door, path) if host_supports_door_ids else path

func resolve_door(address: String) -> Node3D:
	return doors_by_id.get(address, doors.get(address))

func sync_due(delta: float) -> bool:
	time_since_snapshot += delta
	if time_since_snapshot < 0.19:
		return false
	time_since_snapshot = 0.0
	return true

func local_prop() -> Array:
	var phone: Node3D = home.player.phone_viewmodel
	if is_instance_valid(phone) and phone.is_visible_in_tree():
		return [PhoneBody.KIND, home.player.global_transform.affine_inverse() * home.player.phone_body_target()]
	var action = home.party.consumables
	if is_instance_valid(action.lip_cigarette) and action.lip_cigarette.is_visible_in_tree():
		return [1, Transform3D.IDENTITY]
	var prop: Node3D = action.reflected
	if not is_instance_valid(prop) or not prop.is_visible_in_tree():
		return [0, Transform3D.IDENTITY]
	var kind := 2
	if String(prop.name).begins_with("Bottle"):
		kind = 3
	elif String(prop.name).begins_with("Can"):
		kind = 4
	return [kind, home.player.global_transform.affine_inverse() * prop.global_transform]

func apply_prop(actor: Node3D, kind: int, pose: Transform3D, blend: float) -> void:
	var prop := actor.get_node_or_null("NetworkProp") as Node3D
	var model: Node3D = actor.imported_model
	if kind == 1 and is_instance_valid(model):
		pose = actor.global_transform.affine_inverse() * model.mouth_transform()
		pose *= Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -0.01, -0.032))
	elif kind == 1:
		pose = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.01, 1.55, -0.14))
	if prop != null and prop.get_meta("kind") != kind:
		actor.remove_child(prop)
		prop.queue_free()
		prop = null
	if kind == 0:
		return
	if prop == null:
		match kind:
			1, 2: prop = FPProps.cigarette(false)
			3: prop = FPProps.beer_bottle(false)
			4: prop = FPProps.energy_can(false)
			PhoneBody.KIND: prop = PhoneBody.build()
		prop.name = "NetworkProp"
		prop.set_meta("kind", kind)
		actor.add_child(prop)
		prop.transform = pose
	else:
		prop.transform = prop.transform.interpolate_with(pose, blend)
	if kind == PhoneBody.KIND:
		var previous: Transform3D = prop.get_meta("phone_target", pose)
		var target := previous.interpolate_with(pose, blend)
		prop.set_meta("phone_target", target)
		PhoneBody.apply(prop, actor.global_transform * target, model as GuestModel, actor)
		return
	if kind > 1 and is_instance_valid(model) and not model.arms.is_empty():
		var skeleton: Skeleton3D = model.skeleton
		var wrist := prop.global_position
		if kind == 3:
			wrist += prop.global_basis.y * 0.08
		model.point_arm(model.arms[0], skeleton.to_local(wrist), Vector3(0.72, -1.0, -0.28))

func door_snapshot(interest: Dictionary, registry: RefCounted, reach: float) -> Dictionary:
	var states := {}
	for path in doors:
		var door: Node3D = doors[path]
		if not is_instance_valid(door):
			continue
		for district in interest:
			var bounds: AABB = registry.districts[district].bounds
			if bounds.grow(reach).has_point(door.global_position):
				states[door_ids.get(door, path)] = door.opened
				break
	return states

func apply_doors(states: Dictionary) -> void:
	host_supports_door_ids = true
	for address in states:
		var door := resolve_door(address)
		if is_instance_valid(door):
			door.set_open(states[address])

func party_snapshot() -> Dictionary:
	return {
		"party": {
			"active": home.party.active,
			"mood": home.party.atmosphere,
			"request": home.party.requested,
			"full_time": home.party.full_time,
			"won": home.party.won,
			"beat": home.party.beat,
			"track_time": home.party.track_time,
			"deck_color": home.party.deck_light.light_color,
			"deck_energy": home.party.deck_light.light_energy,
			"light_mode": home.party.light_mode,
			"light_accent": home.party.light_accent,
		},
	}

func station_snapshot(station: Node, club: bool) -> Dictionary:
	var tracks := []
	for index in range(2):
		var player: AudioStreamPlayer = station.party.music[index]
		var track := -1
		if club:
			if player.stream != null and (not station.manual or station.sources[index] == 0):
				track = 0
		else:
			track = home.party.tracks.find(player.stream)
		tracks.append([track, player.has_stream_playback(), player.stream_paused, station.cue_points[index],
			PackedFloat32Array([player.get_playback_position(), player.pitch_scale, player.volume_db,
				station.bpm_fields[index].value, station.routing[index], station.cues[index],
				station.loop_starts[index], station.loop_ends[index], station.loop_marks[index],
				station.tempo_faders[index].value])])
	var mixer := []
	for channel in range(station.deck_buses.size()):
		var bus: int = station.deck_buses[channel]
		var bands := PackedFloat32Array()
		for band in range(6):
			bands.append(station.eq[channel].get_band_gain_db(band))
		mixer.append([AudioServer.get_bus_volume_db(bus), bands,
			AudioServer.is_bus_effect_enabled(bus, 1), AudioServer.is_bus_effect_enabled(bus, 2),
			station.low_pass[channel].cutoff_hz, station.high_pass[channel].cutoff_hz])
	return {"tracks": tracks, "mixer": mixer, "fx": [station.echo_enabled, station.reverb_selected,
		station.echo.tap1_level_db, station.reverb.wet, station.echo_beats],
		"controls": [station.manual, station.party.playing, station.party.track, station.crossfade,
			PackedFloat32Array(station.gains), PackedFloat32Array(station.trims)]}

func apply_party(state: Dictionary) -> void:
	var party: Party = home.party
	if state.is_empty():
		party.active = false
		return
	if state.has("party"):
		var shared: Dictionary = state.party
		party.active = shared.active
		party.atmosphere = shared.mood
		party.requested = shared.request
		party.full_time = shared.full_time
		party.won = shared.won
		party.beat = shared.beat
		party.track_time = shared.track_time
		party.deck_light.light_color = shared.deck_color
		party.deck_light.light_energy = shared.deck_energy
		party.light_mode = shared.light_mode
		party.light_accent = shared.light_accent


func apply_station_section(state: Dictionary, club: bool) -> void:
	var station: Node = home.night_game.club_dj if club else home.night_game.dj
	if state.is_empty():
		for player: AudioStreamPlayer in station.party.music:
			if player.has_stream_playback():
				player.stop()
		return
	apply_station(station, club, state)

func apply_station(station: Node, club: bool, state: Dictionary) -> void:
	var controls: Array = state.controls
	station.manual = controls[0]
	station.party.playing = controls[1]
	station.party.track = controls[2]
	station.crossfade = controls[3]
	station.cross_slider.set_value_no_signal(controls[3])
	station.gains.assign(Array(controls[4]))
	station.trims.assign(Array(controls[5]))
	for index in range(2):
		var player: AudioStreamPlayer = station.party.music[index]
		var track: Array = state.tracks[index]
		var source: int = track[0]
		var settings: PackedFloat32Array = track[4]
		station.sources[index] = source
		station.titles[index] = station.party.track_titles()[source] if source >= 0 else ""
		station.paused_decks[index] = track[2]
		station.cue_points[index] = track[3]
		station.cues[index] = settings[5]
		station.loop_starts[index] = settings[6]
		station.loop_ends[index] = settings[7]
		station.loop_marks[index] = settings[8]
		station.tempo_faders[index].set_value_no_signal(settings[9])
		station.bpm_fields[index].set_value_no_signal(settings[3])
		station.route_deck(index, int(settings[4]))
		player.pitch_scale = settings[1]
		player.volume_db = settings[2]
		var stream: AudioStream = null
		if source >= 0:
			stream = club_track if club else home.party.tracks[source]
		if player.stream != stream:
			player.stop()
			player.stream = stream
		if stream == null or not track[1]:
			if player.has_stream_playback():
				player.stop()
			continue
		if not player.has_stream_playback():
			player.play(settings[0])
		elif absf(player.get_playback_position() - settings[0]) > (0.08 if track[2] else 0.3):
			player.seek(settings[0])
		player.stream_paused = track[2]
	for channel in range(station.deck_buses.size()):
		var bus: int = station.deck_buses[channel]
		station.channel_faders[channel].set_value_no_signal(station.gains[channel])
		var mix: Array = state.mixer[channel]
		AudioServer.set_bus_volume_db(bus, mix[0])
		for band in range(6):
			station.eq[channel].set_band_gain_db(band, mix[1][band])
		AudioServer.set_bus_effect_enabled(bus, 1, mix[2])
		AudioServer.set_bus_effect_enabled(bus, 2, mix[3])
		station.low_pass[channel].cutoff_hz = mix[4]
		station.high_pass[channel].cutoff_hz = mix[5]
	station.echo_enabled = state.fx[0]
	station.reverb_selected = state.fx[1]
	station.echo.tap1_level_db = state.fx[2]
	station.reverb.wet = state.fx[3]
	station.echo_beats = state.fx[4]
	station.apply_beat_fx()
