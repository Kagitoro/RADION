extends Node
## The host relays player actions and owns shared scene and DJ state.

signal status_changed(text: String)
## A chat line arrived (system: join/leave notices, author is empty).
signal chat_received(author: String, text: String, system: bool)
const CHAT_LIMIT := 200
const CHAT_HISTORY := 60
const NAME_LIMIT := 20
const PORT := 27880
const NETWORK_CHANNELS := 8
const PARTY_SECTION := 0
const HOUSE_SECTION := 1
const CLUB_SECTION := 2
const DOOR_REACH := 3.2
const MAX_PLAYERS := 6
const SEND_INTERVAL := 0.0667
const PhoneBody := preload("res://scripts/phone/phone_body.gd")
const JOIN_TIMEOUT := 10.0
const WORLD_READY_TIMEOUT_MS := 30000

var active := false
var pending := false
var notice := ""
var world: Node
var actors := {}
var poses := {}
var sent_doors := {}
var sent_equipment := {}
var sent_scopes := {}
var state_tick := 0
var received_section_ticks := {}
var pose_sequences := {}
var loading_peers := {}
var pose_sequence := 0
var clock := 0.0
var time_left := 0.0
var game_state: RefCounted
## Nicknames of everyone in the session, peer id -> name (kept by the host).
var names := {}
## Recent chat lines [author, text, system], kept across the scene reload.
var chat_log: Array = []

func _ready() -> void:
	# All gameplay and chat traffic goes through the host.
	var scene_multiplayer := multiplayer as SceneMultiplayer
	scene_multiplayer.server_relay = false
	multiplayer.connected_to_server.connect(on_connected)
	multiplayer.connection_failed.connect(on_connection_failed)
	multiplayer.server_disconnected.connect(on_server_disconnected)
	multiplayer.peer_connected.connect(on_peer_connected)
	multiplayer.peer_disconnected.connect(remove_peer)
	multiplayer.peer_disconnected.connect(on_peer_left, CONNECT_DEFERRED)

func host() -> void:
	reset_peer()
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(PORT, MAX_PLAYERS - 1, NETWORK_CHANNELS)
	if result != OK:
		status_changed.emit(tr("Не удалось открыть UDP-порт %d.") % PORT)
		return
	multiplayer.multiplayer_peer = peer
	chat_log.clear()
	names = {1: GameSettings.nickname()}
	add_chat("", tr("%s создал(а) прогулку") % names[1], true)
	enter_world()

func join(address: String) -> void:
	address = address.strip_edges()
	if address.is_empty():
		status_changed.emit(tr("Введи IP-адрес компьютера друга."))
		return
	reset_peer()
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, PORT, NETWORK_CHANNELS)
	if result != OK:
		status_changed.emit(tr("Не удалось начать подключение. Проверь адрес."))
		return
	pending = true
	time_left = JOIN_TIMEOUT
	multiplayer.multiplayer_peer = peer
	status_changed.emit(tr("Подключаемся…"))

func on_connected() -> void:
	if pending:
		chat_log.clear()
		names.clear()
		register_name.rpc_id(1, GameSettings.nickname())
		enter_world()

func enter_world() -> void:
	active = true
	pending = false
	notice = ""
	get_tree().reload_current_scene.call_deferred()

func bind_world(home: Node) -> void:
	world = home
	clock = 0.0
	game_state = load("res://scripts/multiplayer/walk_game_state.gd").new(home)

func on_peer_connected(id: int) -> void:
	var connection := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if connection == null or not multiplayer.is_server():
		return
	var guest := connection.get_peer(id)
	if guest == null:
		return
	# The guest reloads Home synchronously after connecting and cannot poll ENet.
	guest.set_timeout(0, WORLD_READY_TIMEOUT_MS, WORLD_READY_TIMEOUT_MS)
	loading_peers[id] = Time.get_ticks_msec() + WORLD_READY_TIMEOUT_MS

func expire_loading_peers() -> void:
	var now := Time.get_ticks_msec()
	for id in loading_peers.keys():
		if now >= loading_peers[id]:
			loading_peers.erase(id)
			(multiplayer as SceneMultiplayer).disconnect_peer(id)

func can_control_decks() -> bool:
	return not active or multiplayer.is_server()

func operate_party_lights(accent: bool) -> void:
	if active and not multiplayer.is_server():
		request_party_lights.rpc_id(1, accent)
	else:
		get_tree().current_scene.party.operate_lights(accent)

@rpc("any_peer", "call_remote", "reliable")
func request_party_lights(accent: bool) -> void:
	if not active or not multiplayer.is_server() or not is_instance_valid(world) or not world.party.active:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(sender) or not poses.has(sender):
		return
	var position: Vector3 = poses[sender][0]
	if poses[sender][5] == NightWorld.HOUSE and not world.night_world.outside(position) and position.y > -1.0:
		world.party.operate_lights(accent)

func toggle_map_door(door: Node3D) -> void:
	if multiplayer.is_server():
		door.set_open(not door.opened)
	elif game_state != null:
		var player: CharacterBody3D = world.player
		var prop: Array = game_state.local_prop()
		pose_sequence += 1
		request_door.rpc_id(1, game_state.door_address(door), player.global_position,
			player.rotation.y, player.velocity.length_squared() > 0.025, prop[0], prop[1], pose_sequence)

@rpc("any_peer", "call_remote", "reliable")
func request_door(address: String, position: Vector3, yaw: float, walking: bool, kind: int,
		prop: Transform3D, sequence: int) -> void:
	if not active or not multiplayer.is_server() or game_state == null or not is_instance_valid(world):
		return
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(id):
		return
	var door: Node3D = game_state.resolve_door(address)
	if not is_instance_valid(door):
		return
	# Reliable input can overtake the latest unreliable movement update.
	if sequence > pose_sequences.get(id, 0) and not accept_pose(id, position, yaw, walking, kind, prop, sequence):
		return
	if not poses.has(id):
		return
	if door.global_position.distance_to(poses[id][0]) < DOOR_REACH:
		door.set_open(not door.opened)

func reset_peer() -> void:
	var connection := multiplayer.multiplayer_peer
	if (active and connection != null and connection.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
			and multiplayer.is_server() and is_instance_valid(world)):
		world.night_world.checkpoint_districts()
	active = false
	pending = false
	world = null
	game_state = null
	for id in actors.keys():
		remove_peer(id)
	poses.clear()
	sent_doors.clear()
	sent_equipment.clear()
	sent_scopes.clear()
	state_tick = 0
	received_section_ticks.clear()
	pose_sequences.clear()
	loading_peers.clear()
	pose_sequence = 0
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		peer.close()
		multiplayer.multiplayer_peer = null

func leave(message: String = "") -> void:
	var was_active := active
	reset_peer()
	if was_active:
		notice = message
		get_tree().reload_current_scene.call_deferred()

func on_connection_failed() -> void:
	if pending:
		reset_peer()
		status_changed.emit(tr("Не удалось подключиться. В сессии может не быть свободных мест (лимит — %d игроков). Проверь IP и UDP-порт %d.") % [MAX_PLAYERS, PORT])

func on_server_disconnected() -> void:
	if active:
		leave(tr("Хост отключился."))
	elif pending:
		on_connection_failed()

func on_peer_left(id: int) -> void:
	if active and multiplayer.is_server() and names.has(id):
		var name: String = names[id]
		names.erase(id)
		receive_names.rpc(names)
		broadcast_system(tr("%s отключился") % name)

# --- chat -------------------------------------------------------------------

func display_name(id: int) -> String:
	return str(names.get(id, tr("Игрок %d") % (id % 1000)))

static func clean_name(text: String) -> String:
	text = text.strip_edges().replace("
", " ").left(NAME_LIMIT)
	return text if not text.is_empty() else "Игрок"

@rpc("any_peer", "call_remote", "reliable")
func register_name(nickname: String) -> void:
	if not active or not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(id) or names.has(id):
		return
	nickname = clean_name(nickname)
	var taken: Array = names.values()
	var unique := nickname
	var suffix := 2
	while unique in taken:
		unique = "%s %d" % [nickname, suffix]
		suffix += 1
	names[id] = unique
	receive_names.rpc(names)
	receive_history.rpc_id(id, chat_log)
	broadcast_system(tr("%s подключился") % unique)
	if is_instance_valid(actors.get(id)):
		actors[id].name_tag.text = unique

@rpc("authority", "call_remote", "reliable")
func receive_names(all: Dictionary) -> void:
	names = all
	for id in actors:
		if is_instance_valid(actors[id]):
			actors[id].name_tag.text = display_name(id)

@rpc("authority", "call_remote", "reliable")
func receive_history(lines: Array) -> void:
	for line in lines:
		if line is Array and line.size() == 3:
			add_chat(str(line[0]), str(line[1]), bool(line[2]))

func send_chat(text: String) -> void:
	text = text.strip_edges().left(CHAT_LIMIT)
	if text.is_empty() or not active:
		return
	if multiplayer.is_server():
		relay_chat(1, text)
	else:
		submit_chat.rpc_id(1, text)

@rpc("any_peer", "call_remote", "reliable")
func submit_chat(text: String) -> void:
	if not active or not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(id):
		relay_chat(id, text.strip_edges().left(CHAT_LIMIT))

func relay_chat(id: int, text: String) -> void:
	if text.is_empty():
		return
	receive_chat.rpc(display_name(id), text, false)
	add_chat(display_name(id), text, false)

func broadcast_system(text: String) -> void:
	receive_chat.rpc("", text, true)
	add_chat("", text, true)

@rpc("authority", "call_remote", "reliable")
func receive_chat(author: String, text: String, system: bool) -> void:
	add_chat(author.left(NAME_LIMIT + 4), text.left(CHAT_LIMIT), system)

func add_chat(author: String, text: String, system: bool) -> void:
	chat_log.append([author, text, system])
	if chat_log.size() > CHAT_HISTORY:
		chat_log.pop_front()
	chat_received.emit(author, text, system)

func remove_peer(id: int) -> void:
	if active and multiplayer.is_server() and is_instance_valid(world):
		world.night_world.delivery.release_peer(id)
		if game_state != null:
			game_state.release_equipment(id)
	poses.erase(id)
	sent_doors.erase(id)
	sent_equipment.erase(id)
	sent_scopes.erase(id)
	pose_sequences.erase(id)
	loading_peers.erase(id)
	remove_avatar(id)

func remove_avatar(id: int) -> void:
	var avatar = actors.get(id)
	if is_instance_valid(avatar):
		avatar.queue_free()
	actors.erase(id)

func _process(delta: float) -> void:
	if not loading_peers.is_empty():
		expire_loading_peers()
	if pending:
		time_left -= delta
		if time_left <= 0.0:
			on_connection_failed()
	if not active or not is_instance_valid(world):
		return
	var blend := 1.0 - exp(-delta * 14.0)
	for id in actors:
		var actor: Node3D = actors[id]
		var pose: Array = poses[id]
		var delivery := world.night_world.delivery as Node3D
		var seat: int = delivery.peer_seat(id)
		if is_instance_valid(actor.imported_model):
			actor.imported_model.pickup_seat = seat
		if seat >= 0:
			actor.global_position = delivery.seat_root(seat)
			actor.rotation.y = delivery.truck.global_rotation.y + PI
			actor.pose(delta, 0.0, false)
		else:
			actor.global_position = actor.global_position.lerp(pose[0], blend)
			actor.rotation.y = lerp_angle(actor.rotation.y, pose[1], blend)
			actor.pose(delta, 0.0, pose[2])
		game_state.apply_prop(actor, 0 if seat >= 0 else pose[3], pose[4], blend)
	clock += delta
	if clock < SEND_INTERVAL:
		return
	clock = fmod(clock, SEND_INTERVAL)
	var player: CharacterBody3D = world.player
	var walking := Vector2(player.velocity.x, player.velocity.z).length_squared() > 0.025
	var prop: Array = game_state.local_prop()
	if multiplayer.is_server():
		var district: StringName = world.night_world.district_registry.district_at(player.global_position)
		poses[1] = [player.global_position, player.rotation.y, walking, prop[0], prop[1], district]
		replicate_world()
	else:
		pose_sequence += 1
		submit_pose.rpc_id(1, player.global_position, player.rotation.y, walking, prop[0], prop[1], pose_sequence)

@rpc("any_peer", "call_remote", "unreliable", 4)
func submit_pose(position: Vector3, yaw: float, walking: bool, kind: int, prop: Transform3D, sequence: int) -> void:
	if not active or not multiplayer.is_server() or not is_instance_valid(world):
		return
	var id := multiplayer.get_remote_sender_id()
	if id > 1 and multiplayer.get_peers().has(id) and sequence > pose_sequences.get(id, 0):
		accept_pose(id, position, yaw, walking, kind, prop, sequence)

func accept_pose(id: int, position: Vector3, yaw: float, walking: bool, kind: int,
		prop: Transform3D, sequence: int) -> bool:
	if not is_finite(yaw) or kind < 0 or kind > PhoneBody.KIND or not prop.is_finite() or prop.origin.length_squared() > 9.0:
		return false
	var district: StringName = world.night_world.district_registry.district_at(position)
	if district.is_empty():
		return false
	if loading_peers.erase(id):
		var connection := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if connection != null:
			var guest := connection.get_peer(id)
			if guest != null:
				guest.set_timeout(0, 0, 0)
	pose_sequences[id] = sequence
	poses[id] = [position, wrapf(yaw, -PI, PI), walking, kind, prop.orthonormalized(), district]
	return true

func interest_for(id: int) -> Dictionary:
	var registry = world.night_world.district_registry
	if not poses.has(id):
		return {}
	var district: StringName = poses[id][5]
	if district.is_empty():
		return {}
	var interest := {district: true}
	for neighbor in registry.districts[district].neighbors:
		interest[neighbor] = true
	if world.night_world.delivery.peer_seat(id) >= 0:
		interest[NightWorld.SKYLINE] = true
	return interest

func visible_poses(id: int, interest: Dictionary) -> Dictionary:
	var visible := {}
	for other in poses:
		if other != id and (interest.has(poses[other][5])
				or (interest.has(NightWorld.SKYLINE) and world.night_world.delivery.peer_seat(other) >= 0)):
			visible[other] = poses[other]
	return visible

func replicate_world() -> void:
	reconcile_avatars(visible_poses(1, interest_for(1)))
	var peers := multiplayer.get_peers()
	if peers.is_empty():
		return
	var periodic: bool = game_state.sync_due(SEND_INTERVAL)
	if periodic:
		state_tick += 1
	var registry = world.night_world.district_registry
	var delivery: Array = world.night_world.delivery.network_state()
	var party_state: Dictionary
	var house_state: Dictionary
	var club_state: Dictionary
	var crowd: Array
	var equipment_state: Dictionary = game_state.equipment_snapshot() if periodic else {}
	for id in peers:
		# The first accepted pose proves the peer has bound its world.
		if not poses.has(id):
			continue
		var interest := interest_for(id)
		receive_poses.rpc_id(id, visible_poses(id, interest))
		# A driven vehicle can leave its origin district. Its seats and cargo remain global.
		receive_delivery.rpc_id(id, delivery)
		if not periodic:
			continue
		if sent_equipment.get(id) != equipment_state:
			receive_equipment.rpc_id(id, equipment_state)
			sent_equipment[id] = equipment_state
		var doors_now: Dictionary = game_state.door_snapshot(interest, registry, DOOR_REACH)
		var previous: Dictionary = sent_doors.get(id, {})
		var changes := {}
		for address in doors_now:
			if not previous.has(address) or previous[address] != doors_now[address]:
				changes[address] = doors_now[address]
		if not changes.is_empty():
			receive_doors.rpc_id(id, changes)
		sent_doors[id] = doors_now
		var house_in_scope := interest.has(NightWorld.HOUSE)
		var club_in_scope := interest.has(NightWorld.CENTRAL)
		var previous_scope: Array = sent_scopes.get(id, [false, false])
		if house_in_scope:
			if party_state.is_empty():
				party_state = game_state.party_snapshot()
				house_state = game_state.station_snapshot(world.night_game.dj, false)
				crowd = world.party.crowd_snapshot()
			if previous_scope[0]:
				receive_game_state.rpc_id(id, party_state, state_tick)
				receive_house_station.rpc_id(id, house_state, state_tick)
			else:
				receive_section.rpc_id(id, PARTY_SECTION, party_state, state_tick)
				receive_section.rpc_id(id, HOUSE_SECTION, house_state, state_tick)
			receive_crowd.rpc_id(id, crowd[0], crowd[1], crowd[2], state_tick)
		elif previous_scope[0]:
			receive_section.rpc_id(id, PARTY_SECTION, {}, state_tick)
			receive_section.rpc_id(id, HOUSE_SECTION, {}, state_tick)
		if club_in_scope:
			if club_state.is_empty():
				club_state = game_state.station_snapshot(world.night_game.club_dj, true)
			if previous_scope[1]:
				receive_club_station.rpc_id(id, club_state, state_tick)
			else:
				receive_section.rpc_id(id, CLUB_SECTION, club_state, state_tick)
		elif previous_scope[1]:
			receive_section.rpc_id(id, CLUB_SECTION, {}, state_tick)
		sent_scopes[id] = [house_in_scope, club_in_scope]

func equipment_reserved(crate: Node) -> bool:
	return game_state != null and game_state.equipment_holders.has(game_state.equipment.find_key(crate))

func send_equipment_action(crate: Node, pick: bool) -> void:
	if game_state != null:
		var id: Variant = game_state.equipment.find_key(crate)
		if id is String:
			request_equipment_action.rpc_id(1, id, pick)

func send_equipment_placement(crate: Node, at: Transform3D, unpack: bool, surface: Node) -> void:
	if game_state != null and not surface is CharacterBody3D:
		var id: Variant = game_state.equipment.find_key(crate)
		if id is String:
			request_equipment_placement.rpc_id(1, id, at.origin, at.basis.get_euler().y, unpack)

@rpc("any_peer", "call_remote", "reliable", 5)
func request_equipment_action(id: String, pick: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if active and multiplayer.is_server() and game_state != null and poses.has(peer):
		game_state.act_on_equipment(id, peer, poses[peer][0], pick)

@rpc("any_peer", "call_remote", "reliable", 5)
func request_equipment_placement(id: String, point: Vector3, yaw: float, unpack: bool) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if active and multiplayer.is_server() and game_state != null and poses.has(peer):
		game_state.place_equipment(id, peer, poses[peer][0], point, yaw, unpack)

@rpc("authority", "call_remote", "reliable", 5)
func receive_equipment(states: Dictionary) -> void:
	if active and game_state != null:
		game_state.apply_equipment(states, multiplayer.get_unique_id())

@rpc("authority", "call_remote", "reliable", 5)
func receive_doors(states: Dictionary) -> void:
	if active and game_state != null:
		game_state.apply_doors(states)

@rpc("authority", "call_remote", "reliable", 5)
func receive_section(section: int, state: Dictionary, tick: int) -> void:
	if accept_section(section, tick):
		match section:
			PARTY_SECTION:
				game_state.apply_party(state)
				if state.is_empty():
					world.party.apply_crowd_snapshot(PackedFloat32Array(), {})
			HOUSE_SECTION:
				game_state.apply_station_section(state, false)
			CLUB_SECTION:
				game_state.apply_station_section(state, true)

func accept_section(section: int, tick: int) -> bool:
	if not active or game_state == null or tick <= received_section_ticks.get(section, 0):
		return false
	received_section_ticks[section] = tick
	return true

@rpc("authority", "call_remote", "unreliable_ordered", 6)
func receive_house_station(state: Dictionary, tick: int) -> void:
	receive_section(HOUSE_SECTION, state, tick)

@rpc("authority", "call_remote", "unreliable_ordered", 7)
func receive_club_station(state: Dictionary, tick: int) -> void:
	receive_section(CLUB_SECTION, state, tick)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func receive_game_state(snapshot: Dictionary, tick: int) -> void:
	receive_section(PARTY_SECTION, snapshot, tick)

@rpc("any_peer", "call_remote", "reliable")
func request_pickup_seat(seat: int) -> void:
	if not active or not multiplayer.is_server() or not is_instance_valid(world):
		return
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(id) or not poses.has(id):
		pickup_seat_result.rpc_id(id,false,-1,Vector3.ZERO)
		return
	var result: Array = world.night_world.delivery.change_seat(id,seat,poses[id][0])
	pickup_seat_result.rpc_id(id,result[0],result[1],result[2])

@rpc("authority", "call_remote", "reliable")
func pickup_seat_result(accepted: bool, seat: int, exit: Vector3) -> void:
	if active and is_instance_valid(world):
		world.night_world.delivery.apply_seat_result(accepted,seat,exit)

@rpc("authority", "call_remote", "unreliable_ordered", 3)
func receive_delivery(state: Array) -> void:
	if active and is_instance_valid(world):
		world.night_world.delivery.apply_network_state(state)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func receive_crowd(crowd_poses: PackedFloat32Array, speech: Dictionary, fight: Dictionary, tick: int) -> void:
	if active and is_instance_valid(world) and tick >= received_section_ticks.get(PARTY_SECTION, 0):
		world.party.apply_crowd_snapshot(crowd_poses, speech, fight)

@rpc("authority", "call_remote", "unreliable_ordered")
func receive_poses(snapshot: Dictionary) -> void:
	if not active or not is_instance_valid(world):
		return
	poses = snapshot
	reconcile_avatars(snapshot)

func reconcile_avatars(snapshot: Dictionary) -> void:
	for id in actors.keys():
		if not snapshot.has(id):
			remove_avatar(id)
	for id in snapshot:
		ensure_avatar(id)

func ensure_avatar(id: int) -> void:
	if actors.has(id) or not is_instance_valid(world):
		return
	var guest_script := load("res://scripts/npc/party_guest.gd")
	var actor: Node3D = guest_script.new(1 + id % 11, null, world.party.psx_assets)
	actor.name = "WalkPlayer_%d" % id
	world.add_child(actor)
	actor.global_position = poses[id][0]
	actor.rotation.y = poses[id][1]
	actor.name_tag.text = display_name(id)
	actor.name_tag.show()
	if is_instance_valid(actor.smoking_prop):
		actor.smoking_prop.hide()
	actors[id] = actor
