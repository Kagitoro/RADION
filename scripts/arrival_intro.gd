class_name ArrivalIntro
extends Node

static var SAVE := SavePaths.file("radion_story.cfg")
const VOICE_PATH := "res://assets/story/voice/%s.mp3"
const STREET_BED = preload("res://assets/story/ambience/street.mp3")
const ENGINE_BED = preload("res://assets/story/ambience/engine.mp3")
const DOOR_THUD = preload("res://assets/story/ambience/door.mp3")
const CLUB_BED = preload("res://assets/story/ambience/club_outside.mp3")
const KirPerformer = preload("res://scripts/models/kir_story_model.gd")
const Cabin = preload("res://scripts/arrival_cabin.gd")
const PhoneUI = preload("res://scripts/phone/arrival_phone_ui.gd")
const Highway = preload("res://scripts/arrival_highway.gd")
const DISTANT_KIR := preload("res://assets/story/voice/acted_wakeup.mp3")
const EXTERIOR_END := 4.55
const WAKE_CALL := 5.40
const PHONE_TAPS := [
	[2.84,Vector2(264,550),PhoneUI.Page.DECLINED],
	[4.18,Vector2(264,530),PhoneUI.Page.INBOX],
	[5.66,Vector2(282,258),PhoneUI.Page.THREAD],
	[7.43,Vector2(282,413),PhoneUI.Page.PLAYBACK],
]
const CLEAR_WAKE_LINE := 9.16
const VOICEMAIL_PLAY := 7.58
const PHONE_LINE := 4
const EXIT_LINE := 8
const KEY_LINE := 16
const LINES := [
	[0,13.2,"You","What's up?","acted_groggy"],
	[0,3.1,"Kir","Man you slept through my whole damn playlist.","acted_playlist"],
	[0,2.5,"You","Yeah? Guess I got lucky.","acted_lucky"],
	[0,3.7,"Kir","Get outta here. That's our exit by the way.","acted_exit"],
	[1,5.0,"Old voicemail","Hey. Where are you?! You said ten minutes. We've been waiting forty! I put Nico on. Call me back.","acted_maya"],
	[1,4.3,"Kir","Was that Maya from your old club? I thought you two were done talking.","acted_food"],
	[1,2.3,"You","We are. She wants to know why I never showed.","acted_chew"],
	[1,2.8,"Kir","Oh. Yeah. Okay. We can talk about it after we get you some food.","acted_heard"],
	[7,7.5,"","",""],
	[2,4.2,"Kir","Easy with the door man. It's older than both of us.","acted_door"],
	[2,3.5,"You","So who's waiting on me?","acted_waiting"],
	[3,6.0,"Kir","See Samir by the door? I gave him your name. If the opener flakes you get twenty minutes.","acted_slot"],
	[3,3.5,"You","You gave him my name already?","acted_name"],
	[3,4.8,"Kir","Yeah because if I asked you'd find a reason to say no. I know you man.","acted_promise"],
	[4,3.6,"You","Oh shit… When do I go on?","acted_when"],
	[4,4.0,"Kir","Tonight. Keep your phone on all right? Do me that one favor.","acted_tonight"],
	[5,5.5,"Kir","Here. Catch. Front door key. Controller's in the bedroom. You bring your tracks?","acted_keys"],
	[5,3.8,"You","Two tracks. One clean shirt. Clean-ish.","acted_shirt"],
	[5,4.4,"Kir","Look at you. Warm the room up first. Save the big stuff for later.","acted_warm"],
	[6,5.5,"Kir","Oh and there's a note on the fridge. Read it before you open anything that smells funny.","acted_note"],
	[6,3.2,"You","You could've led with that.","acted_led"],
	[6,3.7,"Kir","And miss that face? Nah. See you at the club man.","acted_goodbye"],
]

var home: Home
var game: NightGame
var camera: Camera3D
const OVERLAY := preload("res://ui/intro_overlay.tscn")
var layer: CanvasLayer
var subtitle: Label
var speaker: Label
var caption: Label
var objective: Label
var fade: ColorRect
var wake_mask: ColorRect
var cabin: Cabin
var city_entry: Node3D
var highway: Highway
var headlights: Array[SpotLight3D] = []
var headlight_mount: Node3D
var arrival_wheels: Array[Node] = []
var wake_voice := AudioStreamPlayer.new()
var ringtone := AudioStreamPlayer.new()
var wake_played := false
var ring_played := false
var follow_up: PanelContainer
var follow_up_text: Label
var follow_up_left := 0.0
var follow_up_line := 0
var entrance_leaf: Node3D
var entrance_shape: CollisionShape3D
var entrance_door: Node3D
var entry_opened := false
var note_read := false
var fridge_note: Node3D
var cash_envelope: Node3D
var street_sound: AudioStreamPlayer
var engine: AudioStreamPlayer3D
var club_sound: AudioStreamPlayer3D
var door_sound: AudioStreamPlayer3D
var voice := AudioStreamPlayer.new()
var dialogue: Dictionary[String,AudioStream] = {}
var voice_pending := false
var voice_lead := 0.0
var driving_clock := 0.0
var cabin_glance := 0.0
var line_duration := 0.0
var exit_sound_step := 0
var exit_steps: AudioStreamPlayer3D
const KEY_EYE := Vector3(-4.18,1.59,-.27)
const HOUSE_WALK_START := Vector3(-5.75,0,.60)
const HOUSE_WALK_END := Vector3(-2.67,0,.75)
const FIRST_PARK := Vector3(-11.55,0,-1.50)
const FIRST_KIR := Vector3(-8.24,0,1.12)
const FIRST_EYE := Vector3(-9.80,1.64,1.15)
var arrival_route: Curve3D
var arrival_distance := 0.0
var arrival_speed := 0.0
var arrival_cruise := 4.0
var arrival_turn := 0.0
var exit_ready := false
var arrival_car: Node3D
var friend: Node3D
var key_prop: Node3D
var receiving_hand: FPHand
var phone_messages: Array[String] = []
var active := false
var seen := false
var opening_completed := false
var first_set_done := false
var home_soundcheck_done := false
var samir_confirmed := false
var soundcheck_time := 0.0
var replay := false
var line := 0
var elapsed := 0.0
var running_time := 0.0
var opening_fade := 0.0
var closing := false
var close_time := 0.0
var old_hud_visible := true
var old_player_visible := true
var old_club_mute := false
var guard_yaw := 0.0
var guard_tag_visible := true
var origin := Vector3.ZERO

func setup(game_home: Home, night_game: NightGame) -> void:
	home = game_home
	game = night_game
	var config := ConfigFile.new()
	if config.load(SAVE)==OK:
		seen = config.get_value("story","intro_seen",false)
		phone_messages.assign(config.get_value("story","phone_messages",[]))
		first_set_done = config.get_value("story","first_set_done",false)
		home_soundcheck_done = config.get_value("story","home_soundcheck_done",false)
		samir_confirmed = config.get_value("story","samir_confirmed",false)
		opening_completed = config.get_value("story","opening_completed",first_set_done)
		entry_opened = config.get_value("story","entry_opened",opening_completed)
		note_read = config.get_value("story","note_read",opening_completed)
	if home.game_mode:
		build_entrance()
	objective = UIKit.label("",14)
	objective.theme_type_variation = &"HudObjective"
	home.hud.root.add_child(objective)
	objective.position = Vector2(20,150)
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	update_objective()
	build_overlay()
	build_follow_up()
	add_child(voice)
	add_child(wake_voice)
	wake_voice.stream = DISTANT_KIR
	wake_voice.volume_db = -3.5
	add_child(ringtone)
	ringtone.stream = make_ringtone()
	ringtone.volume_db = -13.0
	for row in LINES:
		var clip_name: String = row[4]
		if clip_name.is_empty():
			continue
		var clip := load(VOICE_PATH % clip_name) as AudioStream
		if clip != null:
			dialogue[clip_name] = clip

func update_objective() -> void:
	if opening_completed and game.cleanup_remaining() > 0:
		if not entry_opened or not note_read:
			objective.text = tr("Первый вечер · Открой входную дверь") if not entry_opened else tr("Первый вечер · Прочитай записку на холодильнике")
			objective.show()
			return
		game.show_litter()
		objective.text = tr("Убрать дом · %d/%d · награда $%d") % [game.LITTER.size() - game.cleanup_remaining(),game.LITTER.size(),game.CLEANUP_REWARD]
		objective.show()
		return
	if not home_soundcheck_done:
		objective.text = tr("Первый вечер · Запусти трек на домашнем FLX4")
	elif not samir_confirmed:
		objective.text = tr("RADION · Поговори с Самиром у входа [E]")
	else:
		objective.text = tr("RADION · Поднимись к пульту и начни сет [J]")
	objective.visible = seen and not first_set_done

func build_overlay() -> void:
	layer = OVERLAY.instantiate()
	add_child(layer)
	speaker = layer.get_node("%Speaker")
	subtitle = layer.get_node("%Subtitle")
	caption = layer.get_node("%Caption")
	fade = layer.get_node("%Fade")
	wake_mask = ColorRect.new()
	layer.get_node("Root").add_child(wake_mask)
	wake_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wake_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform float eyelids = 0.0; void fragment() { float edge = (1.0 - eyelids) * 0.53; float distance = abs(UV.y - 0.49) + pow(abs(UV.x - 0.5), 2.0) * 0.13; COLOR = vec4(0.008,0.009,0.013, smoothstep(edge - 0.065, edge + 0.026, distance)); }"
	var material := ShaderMaterial.new()
	material.shader = shader
	wake_mask.material = material
	wake_mask.hide()
	layer.hide()

func build_entrance() -> void:
	if WalkSession.active:
		entry_opened = true
	entrance_door = load("res://assets/entrance/front_door.tscn").instantiate()
	home.night_world.street.add_child(entrance_door)
	entrance_door.position = home.night_world.door_center - home.night_world.street.position + Vector3(.02,0,-.53)
	home.night_world.entrance_offset_changed.connect(func(delta: Vector3): entrance_door.position += delta)
	entrance_leaf = entrance_door.get_node("Leaf")
	entrance_shape = entrance_leaf.get_node("Collision")
	entrance_door.setup(home,entry_opened)
	entrance_door.state_changed.connect(on_entrance_changed)

func attach_fridge_note(cabinet: Node3D) -> void:
	fridge_note = Node3D.new()
	cabinet.add_child(fridge_note)
	fridge_note.position = Vector3(.21,1.45,-.058)
	var world := home.night_world
	world.box(fridge_note,Vector3.ZERO,Vector3(.22,.16,.004),Color("#e8d7a1"))
	world.box(fridge_note,Vector3(0,.057,-.006),Vector3(.052,.027,.011),Color("#b85043"))
	world.add_sign(fridge_note,"$12",Vector3(0,.006,-.005),Vector3(0,PI,0),Color("#49372a"),.00115)
	cash_envelope = Node3D.new()
	fridge_note.add_child(cash_envelope)
	world.box(cash_envelope,Vector3(.013,-.062,-.009),Vector3(.125,.048,.009),Color("#93a380"))
	cash_envelope.visible = game.cleanup_remaining() > 0

func place_at_door() -> void:
	var door := home.night_world.door_center
	home.player.move_to(door+Vector3(-2.25,1.64,0),door+Vector3(0,1.45,0))

func entry_aimed() -> bool:
	if (not opening_completed and not WalkSession.active) or not is_instance_valid(entrance_door):
		return false
	var camera := home.player.camera
	var eye := camera.global_position
	var target := entrance_leaf.to_global(Vector3(-.04,1.08,.93))
	var offset := target-eye
	if offset.length_squared()>2.8*2.8:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye,eye-camera.global_basis.z*2.8,1,[home.player.get_rid()])
	var hit := home.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider == entrance_leaf

func toggle_entrance() -> void:
	if WalkSession.active:
		WalkSession.toggle_map_door(entrance_door)
	else:
		entrance_door.set_open(not entry_opened)

func open_entrance() -> void:
	if entry_opened:
		return
	entrance_door.set_open(true)

func on_entrance_changed(value: bool) -> void:
	entry_opened = value
	var sound := place_audio(entrance_leaf,Vector3(0,1,.75),DOOR_THUD,-17.0,1.6,8.0)
	sound.finished.connect(sound.queue_free)
	sound.play()
	save_story()
	update_objective()

func read_note() -> void:
	note_read = true
	save_story()
	update_objective()
	show_message(tr("Записка · «Убери мусор. $12 под магнитом твои, когда закончишь. Пиво можешь брать сразу.»"),8.0)

func build_follow_up() -> void:
	follow_up = UIKit.panel()
	home.hud.root.add_child(follow_up)
	follow_up.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	follow_up.offset_left = -330
	follow_up.offset_right = 330
	follow_up.offset_top = -204
	follow_up.offset_bottom = -120
	follow_up.mouse_filter = Control.MOUSE_FILTER_IGNORE
	follow_up_text = UIKit.label("",17)
	follow_up_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	follow_up_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	follow_up.add_child(follow_up_text)
	follow_up.hide()

func show_message(text: String, seconds: float) -> void:
	if (text.begins_with(tr("Кир")+" ·") or text.begins_with(tr("Самир")+" ·") or text.begins_with(tr("Ты")+" ·")) and not phone_messages.has(text):
		phone_messages.append(text)
		save_story()
	follow_up_text.text = text
	follow_up_left = seconds
	follow_up.show()

func start(is_replay: bool = false) -> void:
	if active:
		return
	active = true
	replay = is_replay
	origin = home.night_world.street.position
	line = 0
	elapsed = 0.0
	running_time = 0.0
	driving_clock = 0.0
	arrival_distance = 0.0
	arrival_speed = 0.0
	exit_ready = false
	arrival_route = Highway.route(FIRST_PARK)
	exit_sound_step = 0
	wake_played = false
	ring_played = false
	cabin_glance = 0.0
	opening_fade = .9
	closing = false
	close_time = 0.0
	old_hud_visible = home.hud.root.visible
	home.hud.root.hide()
	old_player_visible = home.player.visible
	home.player.hide()
	home.set_modal(true)
	var venue_bus: int = home.club.music_bus
	old_club_mute = AudioServer.is_bus_mute(venue_bus)
	AudioServer.set_bus_mute(venue_bus,true)
	var guard := home.club.staff[2] as PartyGuest
	guard_yaw = guard.rotation.y
	guard_tag_visible = guard.name_tag.visible
	guard.name_tag.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	camera = Camera3D.new()
	camera.cull_mask = home.player.camera.cull_mask
	camera.fov = 55
	camera.near = .06
	home.add_child(camera)
	camera.make_current()
	arrival_car = NightDistrict.place_car(home.night_world.street,1,Vector3(Highway.LANE_X,0,Highway.START_Z))
	arrival_wheels = arrival_car.find_children("Axle-*","Node3D",true,false)
	highway = Highway.new()
	home.night_world.street.add_child(highway)
	highway.build(home.night_world)
	headlight_mount = Node3D.new()
	highway.add_child(headlight_mount)
	for side in [-1,1]:
		var light := SpotLight3D.new()
		light.position = Vector3(side*.66,.63,1.91)
		light.rotation = Vector3(-.085,PI,0)
		light.light_color = Color("#ffe7c4")
		light.light_energy = 1.1
		light.spot_angle = 43
		light.spot_range = 27
		headlight_mount.add_child(light)
		headlights.append(light)
	cabin = Cabin.new()
	home.night_world.street.add_child(cabin)
	cabin.position = arrival_car.position
	cabin.build(home.night_world,arrival_car.get_node("KirPickup"))
	var driving_duration := 0.0
	for i in EXIT_LINE:
		var row: Array = LINES[i]
		var recording: AudioStream = dialogue.get(row[4])
		var lead := CLEAR_WAKE_LINE if i==0 else (VOICEMAIL_PLAY if i==PHONE_LINE else .19)
		var length := float(row[1]) if recording==null else recording.get_length()+lead+(.74 if i==PHONE_LINE else .53)
		driving_duration += maxf(float(row[1]),length) if i==0 else length
	arrival_cruise = (arrival_route.get_baked_length()-62.0)/maxf(driving_duration-23.0,1.0)
	build_city_entry()
	friend = PartyGuest.new(12,null,home.party.psx_assets)
	KirPerformer.replace_on(friend)
	friend.imported_model.connect_voice(voice)
	home.night_world.street.add_child(friend)
	friend.name_tag.hide()
	home.night_world.point_light(friend,Vector3(0,1.8,-.82),Color("#f5c7a8"),.68,2.7)
	key_prop = Node3D.new()
	friend.add_child(key_prop)
	key_prop.scale = Vector3.ONE*.78
	var ring := TorusMesh.new()
	ring.inner_radius = .013
	ring.outer_radius = .019
	var brass := Color("#e5b971")
	var loop := home.night_world.mesh(key_prop,ring,Vector3.ZERO,brass)
	loop.rotation.x = PI*.5
	home.night_world.box(key_prop,Vector3(0,-.041,0),Vector3(.018,.061,.006),brass)
	home.night_world.box(key_prop,Vector3(.013,-.059,0),Vector3(.019,.012,.006),brass)
	key_prop.hide()
	receiving_hand = FPHand.new(false)
	camera.add_child(receiving_hand)
	receiving_hand.top_level = true
	receiving_hand.wrist_bend = Vector3(.25,.05,-.10)
	receiving_hand.set_pose("brace")
	receiving_hand.hide()
	friend.hide()
	street_sound = AudioStreamPlayer.new()
	street_sound.stream = loop_stream(STREET_BED)
	street_sound.volume_db = -25.0
	add_child(street_sound)
	street_sound.play()
	engine = place_audio(arrival_car,Vector3(0,.70,1.0),loop_stream(ENGINE_BED),-12.0,3.1,22.0)
	engine.play()
	door_sound = place_audio(arrival_car,Vector3(-.90,1.0,.40),DOOR_THUD,-10.0,2.5,16.0)
	exit_steps = place_audio(cabin,Vector3.ZERO,null,-16.0,2.0,9.0)
	var club_door := home.club.to_global(Vector3(Nightclub.ENTRY_X,1.26,Nightclub.ENTRY_Z))
	club_sound = place_audio(home.night_world.street,club_door-origin,loop_stream(CLUB_BED),-24.0,3.5,27.0)
	club_sound.play()
	layer.show()
	set_line()
	update_shot(0.0)

func loop_stream(source: AudioStreamMP3) -> AudioStreamMP3:
	var stream := source.duplicate() as AudioStreamMP3
	stream.loop = true
	return stream

func make_ringtone() -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var count := roundi(sample.mix_rate*2.65)
	var data := PackedByteArray()
	data.resize(count*2)
	for index in range(count):
		var time := float(index)/sample.mix_rate
		var phrase := fposmod(time,1.28)
		var note := int(phrase/.19)
		var tone := 0.0
		if note<4:
			var attack := fposmod(phrase,.19)
			var hz: float = [523.25,659.25,783.99,659.25][note]
			var envelope := smoothstep(0,.012,attack)*exp(-attack*16)
			tone = (sin(TAU*hz*time)+.28*sin(TAU*hz*2*time))*envelope*.41
		var motor := (sin(TAU*145*time)+.18*sin(TAU*290*time))*.15
		motor *= smoothstep(0,.035,phrase)*(1.0-smoothstep(.56,.65,phrase))
		data.encode_s16(index*2,roundi(clampf(tone+motor,-1,1)*32767))
	sample.data = data
	return sample

func build_city_entry() -> void:
	var world := home.night_world
	city_entry = Node3D.new()
	world.street.add_child(city_entry)
	city_entry.position = Vector3(-55.30,0,-34.0)
	var metal := Color("#4a525c")
	world.box(city_entry,Vector3(-3.27,1.36,0),Vector3(.085,2.72,.085),metal)
	world.box(city_entry,Vector3(3.27,1.36,0),Vector3(.085,2.72,.085),metal)
	world.box(city_entry,Vector3(0,2.71,0),Vector3(6.60,.085,.085),metal)
	world.box(city_entry,Vector3(0,2.34,0),Vector3(1.57,.63,.062),Color("#294740"))
	world.box(city_entry,Vector3(0,2.62,-.035),Vector3(1.51,.016,.009),Color("#a4b4a1"))
	world.box(city_entry,Vector3(0,2.07,-.035),Vector3(1.51,.016,.009),Color("#a4b4a1"))
	world.add_sign(city_entry,"NIGHT DISTRICT",Vector3(0,2.43,-.039),Vector3(0,PI,0),Color("#ecf0d6"),.0034)
	world.add_sign(city_entry,"8 AVE  ↑",Vector3(0,2.23,-.039),Vector3(0,PI,0),Color("#d0e4cf"),.0024)
	world.point_light(city_entry,Vector3(.12,2.61,-.44),Color("#e0ecd6"),.53,3.8)

func place_audio(parent: Node3D, at: Vector3, stream: AudioStream, db: float, unit: float, reach: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.position = at
	source.stream = stream
	source.volume_db = db
	source.unit_size = unit
	source.max_distance = reach
	source.panning_strength = .52
	parent.add_child(source)
	return source

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_echo():
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		finish()
	elif event.is_action_pressed("dialogue_advance"):
		advance_line()
	get_viewport().set_input_as_handled()

func set_line() -> void:
	var row: Array = LINES[line]
	speaker.text = tr(str(row[2])).to_upper()
	subtitle.text = tr(str(row[3]))
	caption.visible = line<PHONE_LINE
	key_prop.visible = line==KEY_LINE
	receiving_hand.hide()
	line_duration = float(row[1])
	voice.stop()
	wake_voice.stop()
	ringtone.stop()
	var clip: AudioStream = dialogue.get(row[4])
	voice.stream = clip
	voice_pending = clip != null
	if clip == null:
		return
	voice_lead = CLEAR_WAKE_LINE if line==0 else (VOICEMAIL_PLAY if line==PHONE_LINE else .19)
	if line==KEY_LINE:
		voice_lead = 3.1
	if line==0:
		voice_lead = maxf(voice_lead,WAKE_CALL+DISTANT_KIR.get_length()+.28)
	voice.volume_db = -1.0 if row[2]=="Old voicemail" else 0.0
	line_duration = clip.get_length()+voice_lead+(.74 if row[2]=="Old voicemail" else .53)
	if line==0:
		line_duration = maxf(line_duration,float(row[1]))

func advance_line() -> void:
	if closing:
		return
	if line>=LINES.size()-1:
		closing = true
		close_time = 0.0
		return
	if line+1==EXIT_LINE:
		if not exit_ready:
			return
		engine.stop()
		home.night_world.district.arrival_z = INF
	if LINES[line][0]!=LINES[line+1][0] and LINES[line+1][0]!=1 and line!=EXIT_LINE and line<KEY_LINE:
		opening_fade = .15
	line += 1
	elapsed = 0.0
	set_line()

func _process(delta: float) -> void:
	if not active:
		update_soundcheck(delta)
		if follow_up_left>0:
			follow_up_left -= delta
			if follow_up_left<=0:
				if follow_up_line==1:
					follow_up_line = 3
					show_message(tr("Кир · Хороший сет. Теперь скажи честно: где ты был в тот вечер?"),6.5)
				elif follow_up_line==3:
					follow_up_line = 2
					show_message(tr("Ты · Я дошёл до дверей. Услышал зал и струсил. Потом соврал про автобус."),6.5)
				elif follow_up_line==2:
					follow_up_line = 0
					show_message(tr("Кир · В следующий раз позвони. Даже если ты всё ещё стоишь у дверей."),6.5)
				else:
					follow_up.hide()
		return
	if closing:
		close_time += delta
		fade.color.a = clampf(close_time/.55,0,1)
		street_sound.volume_db = move_toward(street_sound.volume_db,-55.0,delta*42.0)
		club_sound.volume_db = move_toward(club_sound.volume_db,-55.0,delta*42.0)
		if close_time>=.58:
			finish()
		return
	elapsed += delta
	running_time += delta
	if line==0 and not wake_played and elapsed>=WAKE_CALL:
		wake_played = true
		wake_voice.play()
	if line==PHONE_LINE and not ring_played and elapsed>=.12:
		ring_played = true
		ringtone.play()
	if voice_pending and elapsed>=voice_lead and not wake_voice.playing:
		voice_pending = false
		voice.play()
	if elapsed>=line_duration and (not voice.playing or elapsed>=line_duration+1.0):
		advance_line()
		if closing:
			return
	var speaking := voice_pending or voice.playing
	var inside: bool = LINES[line][0]<=1
	street_sound.volume_db = move_toward(street_sound.volume_db,-37.0 if inside else (-32.0 if speaking else -23.0),delta*25.0)
	club_sound.volume_db = move_toward(club_sound.volume_db,-40.0 if inside else (-29.0 if speaking else -20.0),delta*25.0)
	opening_fade = maxf(0,opening_fade-delta)
	var eyelids := 0.0
	if line==0:
		eyelids = smoothstep(4.10,EXTERIOR_END,elapsed)*(1.0-smoothstep(6.53,8.75,elapsed))
		eyelids += .23*(smoothstep(7.92,8.22,elapsed)-smoothstep(8.27,8.64,elapsed))
		var waking := elapsed>=WAKE_CALL and wake_voice.playing
		subtitle.text = "Hey man. You with me?" if waking else str(LINES[0][3])
		speaker.text = "KIR" if waking else "YOU"
		subtitle.visible = waking or elapsed>=voice_lead
		speaker.visible = subtitle.visible
	else:
		subtitle.visible = line not in [PHONE_LINE,KEY_LINE] or elapsed>=voice_lead
		speaker.visible = subtitle.visible
	wake_mask.visible = line==0 and elapsed>=EXTERIOR_END and eyelids>.035
	if wake_mask.visible:
		wake_mask.material.set_shader_parameter("eyelids",eyelids)
	fade.color.a = maxf(pow(eyelids,2.8),clampf(opening_fade/.9,0,1))
	update_shot(delta)

func update_shot(delta: float) -> void:
	var shot: int = LINES[line][0]
	var performer := (cabin.driver.imported_model if shot <= 1 else friend.imported_model) as KirPerformer
	var cue: String = LINES[line][4]
	var voice_time := elapsed-voice_lead
	if performer:
		performer.dialogue_expression(cue,voice_time)
	var exterior := line == 0 and elapsed < EXTERIOR_END
	var body_parent: Node3D = arrival_car if exterior else cabin
	if cabin.car.get_parent() != body_parent:
		cabin.car.reparent(body_parent,false)
	if line==EXIT_LINE:
		update_first_exit(delta)
		return
	var motion := sin(running_time*.18)
	var eye := Vector3.ZERO
	var focus := Vector3.ZERO
	if shot<=1:
		driving_clock += delta
		var speed := advance_drive(delta)
		arrival_car.position = cabin.position
		arrival_car.rotation.y = cabin.rotation.y
		headlight_mount.transform = cabin.transform
		arrival_car.visible = exterior
		cabin.visible = not exterior
		for light in headlights:
			light.visible = true
		var sleeping := line==0 and elapsed>=EXTERIOR_END and elapsed<7.7
		engine.pitch_scale = lerpf(.76,1.13,speed/22.0)
		var engine_db := -13.0 if exterior else (-32.0 if sleeping else (-27.0 if voice.playing else -20.0))
		engine.volume_db = move_toward(engine.volume_db,engine_db,delta*19.0)
		if exterior:
			cabin.update_pose(delta,driving_clock,PhoneUI.Page.OFF,0,Vector2.ZERO,0,0,false)
			camera.fov = 55.0
			camera.global_position = cabin.to_global(Vector3(2.45,1.04,-5.35+elapsed*.21))
			camera.look_at(cabin.to_global(Vector3(-.05,1.12,.95)))
			friend.hide()
			return
		var clip_length := voice.stream.get_length() if voice.stream != null else line_duration
		var clip_time := voice.get_playback_position() if voice.playing else (clip_length if line==PHONE_LINE and not voice_pending else 0.0)
		var phone_view := PhoneUI.Page.OFF
		var tap_position := Vector2.ZERO
		var touch := 0.0
		var reach := 0.0
		if line==PHONE_LINE and elapsed>.29:
			phone_view = PhoneUI.Page.CALL
			var first: float = PHONE_TAPS.front()[0]
			var last: float = PHONE_TAPS.back()[0]
			reach = smoothstep(first-.68, first-.22, elapsed) * (1.0-smoothstep(last+.22, last+.78, elapsed))
			tap_position = PHONE_TAPS.front()[1]
			var previous := first
			for tap in PHONE_TAPS:
				var at: float = tap[0]
				if at > previous:
					tap_position = tap_position.lerp(tap[1], smoothstep(previous+.19, at-.24, elapsed))
				if elapsed >= at + .09:
					phone_view = tap[2]
				var press := smoothstep(at-.13, at, elapsed) * (1.0-smoothstep(at+.05, at+.19, elapsed))
				touch = maxf(touch, press)
				previous = at
		var driving_cue := cue
		var delivery_time := voice_time
		if wake_voice.playing:
			driving_cue = "acted_wakeup"
			delivery_time = wake_voice.get_playback_position()
		elif voice.playing:
			delivery_time = voice.get_playback_position()+AudioServer.get_time_since_last_mix()
		cabin.update_pose(delta,driving_clock,phone_view,clampf(clip_time/maxf(.1,clip_length),0,1),tap_position,reach,touch,wake_voice.playing or (LINES[line][2]=="Kir" and voice.playing),driving_cue,delivery_time)
		var look := smoothstep(0.0,1.0,cabin.phone_amount)
		var sleepy := 1.0-smoothstep(6.55,10.0,elapsed) if line==0 else 0.0
		var base_eye := Cabin.EYE+Vector3(-sleepy*.11,sin(driving_clock*2.5)*.004-sleepy*.18,-sleepy*.07)+Vector3(0,-.033,.046)*look
		eye = cabin.to_global(base_eye)-origin
		cabin_glance = move_toward(cabin_glance,1.0 if line in [1,2,3,5,6,7] and arrival_distance < arrival_route.get_baked_length()-50.0 else 0.0,delta*1.48)
		var gaze := Vector3(-.31,1.34,2.9).lerp(Vector3(.46,1.36,-.19),smoothstep(0,1,cabin_glance)*.98)
		gaze = gaze.lerp(Vector3(-.57,.87,1.55),sleepy)
		focus = cabin.to_global(gaze.lerp(cabin.phone.position,look))-origin
		camera.fov = lerpf(68.0,48.0,look)
		friend.hide()
	else:
		cabin.hide()
		arrival_car.show()
		for light in headlights:
			light.hide()
		camera.fov = 55.0
		arrival_car.position = FIRST_PARK
		arrival_car.rotation = Vector3.ZERO
		friend.show()
		if shot==2:
			arrival_car.hide()
			cabin.position = FIRST_PARK
			cabin.show()
			cabin.driver.hide()
			cabin.set_exit_doors(0,0)
			friend.position = FIRST_KIR
			eye = FIRST_EYE
			focus = friend.position+Vector3.UP*1.33
		elif shot in [3,4]:
			var venue := home.club
			arrival_car.hide()
			friend.position = venue.to_global(Vector3(-6.58,0,7.32))-origin
			var guard := venue.staff[2] as PartyGuest
			var turn := guard.position.direction_to(venue.to_local(origin+friend.position))
			guard.rotation.y = lerp_angle(guard.rotation.y,atan2(-turn.x,-turn.z),minf(1.0,delta*2.3))
			if shot==3:
				eye = venue.to_global(Vector3(-6.60+motion*.18,1.88,9.76))-origin
				camera.fov = 49.0
				focus = friend.global_position.lerp(guard.global_position,.51)-origin+Vector3.UP*1.44
			else:
				eye = venue.to_global(Vector3(-5.28,1.68,7.92+motion*.15))-origin
				focus = friend.position+Vector3.UP*1.46
		else:
			arrival_car.hide()
			cabin.position = FIRST_PARK
			cabin.rotation = Vector3.ZERO
			cabin.show()
			cabin.driver.hide()
			cabin.set_exit_doors(0.0,0.0)
			friend.position = HOUSE_WALK_END
			eye = KEY_EYE
			focus = friend.position+Vector3.UP*1.29
			if line==KEY_LINE:
				var approach := smoothstep(0.0,2.90,elapsed)
				eye = Vector3(-7.0,1.64,-.27).lerp(KEY_EYE,approach)
				eye.y += sin(elapsed*TAU*1.95)*.016*sin(PI*approach)
				friend.position = HOUSE_WALK_START.lerp(HOUSE_WALK_END,approach)
				var lean := smoothstep(3.00,3.86,elapsed)*(1.0-smoothstep(4.16,5.20,elapsed))
				var toward_kir := Vector3(friend.position.x-eye.x,0,friend.position.z-eye.z).normalized()
				eye += (toward_kir*.31-Vector3.UP*.06)*lean
				focus = friend.position+Vector3.UP*1.29
		var direction := friend.position.direction_to(eye)
		var face_player := atan2(-direction.x,-direction.z)
		friend.rotation.y = face_player
		var gesture_target := Vector3.ZERO
		if LINES[line][4] == "acted_slot":
			gesture_target = home.club.staff[2].global_position+Vector3.UP*1.39
			var toward_door := friend.global_position.direction_to(gesture_target)
			var turn := smoothstep(.03,.60,elapsed)*(1.0-smoothstep(1.40,2.26,elapsed))
			friend.rotation.y = lerp_angle(face_player,atan2(-toward_door.x,-toward_door.z),turn*.58)
		if line==KEY_LINE:
			var forward := HOUSE_WALK_START.direction_to(HOUSE_WALK_END)
			var face_house := atan2(-forward.x,-forward.z)
			friend.rotation.y = lerp_angle(face_house,face_player,smoothstep(2.45,3.08,elapsed))
		var rig := friend.imported_model as KirPerformer
		if rig != null:
			rig.speaking = LINES[line][2]=="Kir" and voice.playing
			rig.pose(delta,line==KEY_LINE and elapsed<2.9,1.0,false,0.0)
			if line != KEY_LINE or elapsed > 2.90:
				rig.attend_to(origin+eye,cue,voice_time,delta)
			rig.dialogue_gesture(cue,elapsed,gesture_target)
			if key_prop.visible:
				var pinch := rig.key_contact()
				var lower := smoothstep(4.10,5.05,elapsed)
				var reach := smoothstep(3.12,3.90,elapsed)
				var forward := eye.direction_to(focus)
				var right := forward.cross(Vector3.UP).normalized()
				var shoulder := origin+eye+right*.21-Vector3.UP*.31
				var rest := shoulder+forward*.22-Vector3.UP*.48
				var receive := rest.lerp(pinch,reach).lerp(rest,lower)
				receive.y += sin(PI*reach)*.075*(1.0-lower)
				var arm_direction := shoulder.direction_to(receive)
				var hand_basis := Basis.looking_at(arm_direction).rotated(arm_direction,-.39)
				var grip := Vector3(-.017,.018,-.133)
				receiving_hand.global_transform = Transform3D(hand_basis,receive-hand_basis*grip)
				receiving_hand.visible = elapsed>=3.12 and lower<.99
				if elapsed>=3.70 and receiving_hand.pose_to!="pinch":
					receiving_hand.set_pose("pinch",.20)
				key_prop.global_position = (pinch if elapsed<3.90 else receiving_hand.to_global(grip))-Vector3.UP*.012
				key_prop.rotation = Vector3(.08,.16,-.27*lower)
				focus = focus.lerp(key_prop.global_position-origin+Vector3.UP*.08,.65*smoothstep(3.05,3.72,elapsed)*(1.0-smoothstep(4.18,5.10,elapsed)))
				if lower>=.99:
					key_prop.hide()
		else:
			friend.pose(delta,0.0,false)
	camera.global_position = origin+eye
	camera.look_at(origin+focus)
	if line==0:
		camera.rotate_object_local(Vector3.BACK,-.21*(1.0-smoothstep(6.55,10.0,elapsed)))

func advance_drive(delta: float) -> float:
	var length := arrival_route.get_baked_length()
	var remaining := length-arrival_distance
	var target := minf(arrival_cruise,sqrt(maxf(0,2.0*1.25*remaining)))
	# Slow down for both turns and the house entrance.
	var here := arrival_route.sample_baked(arrival_distance,true)
	for lookahead in [0.0, 5.0, 12.0, 22.0]:
		var sample := minf(arrival_distance+lookahead,length-1.1)
		var before := arrival_route.sample_baked(maxf(0.0,sample-1.0),true)
		var middle := arrival_route.sample_baked(sample,true)
		var after := arrival_route.sample_baked(minf(length,sample+1.0),true)
		var curvature := absf((middle-before).signed_angle_to(after-middle,Vector3.UP))
		var corner_speed := minf(arrival_cruise,sqrt(1.2/maxf(curvature,.001)))
		target = minf(target,sqrt(corner_speed*corner_speed+2.0*1.6*lookahead))
	if here.z > -29.0:
		target = minf(target,3.0)
	arrival_speed = move_toward(arrival_speed,target,delta*1.6)
	var step := minf(arrival_speed*delta,remaining)
	if here.z < -29.0:
		step = home.night_world.district.advance_arrival(here.z,step,delta)
	else:
		home.night_world.district.arrival_z = INF
	var next_distance := arrival_distance+step
	var next := arrival_route.sample_baked(next_distance,true)
	var ahead := arrival_route.sample_baked(minf(next_distance+.25,length),true)
	var behind := arrival_route.sample_baked(maxf(next_distance-.25,0),true)
	var direction := behind.direction_to(ahead)
	var yaw := atan2(direction.x,direction.z)
	arrival_turn = clampf(angle_difference(cabin.rotation.y,yaw)/maxf(step,.05)*3.0,-.7,.7)
	cabin.road_steering = arrival_turn
	# Swept body test includes scenery and traffic, excluding this car and the hidden player.
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.12,1.45,4.95)
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP,yaw),cabin.global_position+Vector3.UP*.99)
	query.motion = cabin.get_parent().global_basis*(next-here)
	query.collision_mask = 1
	var excluded: Array[RID] = [home.player.get_rid()]
	for body in arrival_car.find_children("*","CollisionObject3D",true,false):
		excluded.append(body.get_rid())
	query.exclude = excluded
	var safe := home.get_world_3d().direct_space_state.cast_motion(query)
	if safe[0] < 1.0:
		arrival_speed = 0.0
		return 0.0
	arrival_distance = next_distance
	cabin.position = next
	cabin.rotation.y = yaw
	cabin.speed_display.text = "%02d" % roundi(arrival_speed*3.6)
	for wheel_node in arrival_wheels:
		wheel_node.rotate_x(step/.40)
	if remaining-step < .015:
		arrival_distance = length
		cabin.position = FIRST_PARK
		cabin.rotation.y = 0.0
		arrival_speed = 0.0
		exit_ready = true
	return arrival_speed

func update_first_exit(delta: float) -> void:
	cabin.position = FIRST_PARK
	cabin.rotation = Vector3.ZERO
	cabin.speed_display.text = "00"
	cabin.show()
	arrival_car.transform = cabin.transform
	arrival_car.hide()
	headlight_mount.transform = cabin.transform
	for light in headlights:
		light.visible = elapsed<1.36
	engine.stop()
	var passenger_open := smoothstep(1.63,2.28,elapsed)*(1.0-smoothstep(3.70,4.20,elapsed))
	var driver_open := smoothstep(1.49,2.16,elapsed)*(1.0-smoothstep(2.94,3.44,elapsed))
	cabin.set_exit_doors(passenger_open,driver_open)
	var driver_step := smoothstep(2.03,2.82,elapsed)
	cabin.driver.visible = elapsed<2.82
	cabin.update_pose(delta,running_time,PhoneUI.Page.OFF,0,Vector2.ZERO,0,0,false)
	cabin.reach_exit_handle(smoothstep(1.29,1.65,elapsed)*(1.0-smoothstep(1.92,2.40,elapsed)))
	cabin.driver.position = Vector3(.42,-.26,-.27).lerp(Vector3(1.18,0,-.20),driver_step)
	cabin.driver.rotation.y = lerp_angle(PI,-PI*.5,driver_step)
	if driver_step>0 and cabin.driver.visible:
		var driver_rig := cabin.driver.imported_model as GuestModel
		if driver_rig != null:
			driver_rig.pose(0,false,1,false,0)
			for side in ["Left","Right"]:
				driver_rig.rotate_local(side+"UpLeg",Vector3(-1.20,0,0)*(1.0-driver_step))
				driver_rig.rotate_local(side+"Leg",Vector3(1.52,0,0)*(1.0-driver_step))
	var driver_walk := smoothstep(2.82,5.46,elapsed)
	friend.visible = elapsed>=2.82
	var driver_start := FIRST_PARK+Vector3(1.18,0,-.20)
	var driver_corner := FIRST_PARK+Vector3(1.58,0,2.62)
	friend.position = driver_start.lerp(driver_corner,smoothstep(0,.84,driver_walk))
	friend.position = friend.position.lerp(FIRST_KIR,smoothstep(.84,1,driver_walk))
	var turn := smoothstep(4.75,5.50,elapsed)
	var facing := FIRST_KIR.direction_to(FIRST_EYE)
	friend.rotation.y = lerp_angle(-PI*.5,atan2(-facing.x,-facing.z),turn)
	friend.pose(delta,0.0,elapsed>2.82 and elapsed<5.38)
	var eye := exit_eye(elapsed)
	var walk := smoothstep(4.10,4.48,elapsed)*(1.0-smoothstep(7.10,7.43,elapsed))
	eye.y += sin(elapsed*TAU*2.04)*.016*walk
	var look := Vector3(-.38,1.30,2.7).lerp(Vector3(-1.75,.88,-.28),smoothstep(1.12,1.70,elapsed))
	look = look.lerp(Vector3(-.90,1.04,-.05),smoothstep(2.53,3.67,elapsed))
	look = look.lerp(Vector3(-1.43,1.45,3.8),smoothstep(3.90,4.70,elapsed))
	look = look.lerp(friend.position-FIRST_PARK+Vector3.UP*1.33,smoothstep(5.05,6.48,elapsed))
	camera.fov = lerpf(68.0,55.0,smoothstep(6.20,7.46,elapsed))
	camera.global_position = cabin.to_global(eye)
	camera.look_at(cabin.to_global(look))
	var beats := [1.63,3.13,4.17,4.41,4.86,5.31,5.76,6.21,6.66,7.10]
	if exit_sound_step<beats.size() and elapsed>=beats[exit_sound_step]:
		if exit_sound_step in [0,2]:
			door_sound.pitch_scale = .84 if exit_sound_step==0 else 1.0
			door_sound.play()
		else:
			exit_steps.global_position = camera.global_position-Vector3.UP*1.55
			var wood_steps: Array = Player.STEP_SOUNDS["wood"]
			exit_steps.stream = wood_steps[exit_sound_step % wood_steps.size()]
			exit_steps.play()
		exit_sound_step += 1

func exit_eye(time: float) -> Vector3:
	if time < 2.23:
		return Cabin.EYE.lerp(Vector3(-.69,1.21,-.51),smoothstep(1.47,2.23,time))
	if time < 3.47:
		return Vector3(-.69,1.21,-.51).lerp(Vector3(-1.58,1.64,-.52),smoothstep(2.23,3.47,time))
	if time < 5.82:
		return Vector3(-1.58,1.64,-.52).lerp(Vector3(-1.58,1.64,2.65),smoothstep(4.16,5.82,time))
	return Vector3(-1.58,1.64,2.65).lerp(FIRST_EYE-FIRST_PARK,smoothstep(5.82,7.46,time))

func finish() -> void:
	if not active:
		return
	active = false
	home.night_world.district.arrival_z = INF
	voice.stop()
	wake_voice.stop()
	ringtone.stop()
	voice.stream = null
	voice_pending = false
	engine.stop()
	door_sound.stop()
	street_sound.stop()
	club_sound.stop()
	AudioServer.set_bus_mute(home.club.music_bus,old_club_mute)
	var guard := home.club.staff[2] as PartyGuest
	guard.rotation.y = guard_yaw
	guard.name_tag.visible = guard_tag_visible
	layer.hide()
	home.player.camera.make_current()
	for node in [camera,arrival_car,cabin,highway,city_entry,friend,street_sound,club_sound]:
		if is_instance_valid(node):
			node.queue_free()
	camera = null
	arrival_car = null
	cabin = null
	highway = null
	headlight_mount = null
	headlights.clear()
	arrival_wheels.clear()
	city_entry = null
	friend = null
	key_prop = null
	street_sound = null
	club_sound = null
	engine = null
	door_sound = null
	if not replay:
		seen = true
		opening_completed = true
		save_story()
		place_at_door()
	home.player.visible = old_player_visible
	home.hud.root.visible = old_hud_visible
	home.set_modal(false)
	update_objective()

func cleanup_complete() -> void:
	if is_instance_valid(cash_envelope):
		cash_envelope.hide()
	soundcheck_time = 0.0

func update_soundcheck(delta: float) -> void:
	if not opening_completed or not note_read or first_set_done or home_soundcheck_done or game.cleanup_remaining()>0:
		return
	if game.menu.opened or game.pause_panel.visible:
		return
	var dj := game.dj
	if home.party.near_deck() and dj.manual and dj.has_playback() and home.party.music_gain>.08 and dj.mix_weights()[dj.audible_deck()]>.075:
		soundcheck_time += delta
	else:
		soundcheck_time = 0.0
	if soundcheck_time<3.0:
		return
	home_soundcheck_done = true
	save_story()
	update_objective()
	show_message(tr("Кир · Опенер не приехал. У тебя двадцать минут. Скажи Самиру у входа, что ты от меня."),9.0)

func confirm_booking() -> String:
	if not opening_completed or first_set_done:
		return ""
	if not home_soundcheck_done:
		return tr("Кир предупреждал. Проверь свой трек дома и возвращайся.")
	samir_confirmed = true
	save_story()
	update_objective()
	return tr("А, ты от Кира. Твой слот. Ступени справа, поднимайся к пульту.")

func first_booking_complete() -> void:
	if not seen or first_set_done:
		return
	home.shop.pay_first_booking()
	first_set_done = true
	save_story()
	update_objective()
	follow_up_line = 1
	show_message(tr("Самир · Зал остался до конца. Твои $40. Позову тебя ещё."),7.5)

func save_story() -> void:
	if WalkSession.active:
		return
	var config := ConfigFile.new()
	config.set_value("story","intro_seen",seen)
	config.set_value("story","phone_messages",phone_messages)
	config.set_value("story","opening_completed",opening_completed)
	config.set_value("story","first_set_done",first_set_done)
	config.set_value("story","home_soundcheck_done",home_soundcheck_done)
	config.set_value("story","samir_confirmed",samir_confirmed)
	config.set_value("story","entry_opened",entry_opened)
	config.set_value("story","note_read",note_read)
	if config.save(SAVE)!=OK:
		push_warning("Не удалось сохранить прогресс вступления")
