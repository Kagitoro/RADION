extends SceneTree

## Two-process regression: late join into an active set, delivery state, leave/rejoin.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		fail("missing arguments")
		return
	var dir: String = args[0]
	var host_role: bool = args[1] == "host"
	change_scene_to_file("res://home.tscn")
	await scene_changed
	var session: Node = root.get_node("WalkSession")
	if host_role:
		session.host()
	else:
		if not await wait_file(dir.path_join("ready"), 60.0):
			fail("host was not ready")
			return
		session.join("127.0.0.1")
	var home: Node = await bound_world(session, 60.0)
	if home == null:
		fail("world did not bind")
		return
	if host_role:
		home.party.start()
		if not home.party.active or not home.party.music[home.party.playing].has_stream_playback():
			fail("host performance did not start")
			return
		home.night_game.dj.crossfade = 0.73
		var delivery = home.night_world.delivery
		delivery.truck.position.z -= 1.0
		delivery.cargo_slots[0] = 1
		home.night_game.phone.open()
		FileAccess.open(dir.path_join("ready"), FileAccess.WRITE).close()
		if not await wait_file(dir.path_join("guest_phone"), 80.0):
			fail("guest did not finish reconnection")
			return
		if session.poses.size() != 2:
			fail("host did not restore two accepted poses")
			return
		var guest_id: int = session.multiplayer.get_peers()[0]
		if not await wait_phone(session, guest_id, true):
			fail("guest phone never appeared on host")
			return
		home.night_game.phone.close()
		if not await wait_file(dir.path_join("done"), 15.0) or not await wait_phone(session, guest_id, false):
			fail("guest phone did not disappear")
			return
		FileAccess.open(dir.path_join("checked"), FileAccess.WRITE).close()
		print("LIFECYCLE host performance=true rejoined=true cargo=true phone=true phone_closed=true")
		quit(0)
		return
	if not await guest_state(home, session, true):
		fail("late join state missing")
		return
	print("LIFECYCLE guest late_join=true")
	session.leave()
	await scene_changed
	session.join("127.0.0.1")
	home = await bound_world(session, 60.0)
	if home == null or not await guest_state(home, session, false):
		fail("rejoined state missing")
		return
	if not await wait_phone(session, 1, true):
		fail("host phone missing after rejoin")
		return
	home.night_game.phone.open()
	FileAccess.open(dir.path_join("guest_phone"), FileAccess.WRITE).close()
	if not await wait_phone(session, 1, false):
		fail("host phone did not disappear")
		return
	home.night_game.phone.close()
	await create_timer(.65).timeout
	FileAccess.open(dir.path_join("done"), FileAccess.WRITE).close()
	if not await wait_file(dir.path_join("checked"), 15.0):
		fail("host did not confirm the guest put away the phone")
		return
	print("LIFECYCLE guest rejoin=true performance=true cargo=true phone=true phone_closed=true")
	quit(0)

func wait_phone(session: Node, id: int, expected: bool) -> bool:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		var actor: Node3D = session.actors.get(id)
		if is_instance_valid(actor):
			var prop := actor.get_node_or_null("NetworkProp")
			var holding: bool = prop != null and prop.get_meta("kind", 0) == 5
			if holding == expected:
				return true
		await process_frame
	return false

func bound_world(session: Node, timeout: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if session.active and is_instance_valid(session.world):
			return session.world
		await process_frame
	return null

func guest_state(home: Node, session: Node, late_join: bool) -> bool:
	home.player.set_physics_process(false)
	home.player.global_position = home.party.deck.global_position + Vector3(1.0, -0.9, 0.0)
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		var delivery = home.night_world.delivery
		if (home.party.active and home.party.music[home.party.playing].has_stream_playback()
				and absf(home.night_game.dj.crossfade - 0.73) < 0.02
				and delivery.cargo_slots[0] == 1 and absf(delivery.truck.position.z + 42.65) < 0.1
				and session.poses.size() >= 1):
			return true
		await process_frame
	print("LIFECYCLE_STATE late=", late_join, " active=", home.party.active,
		" playback=", home.party.music[home.party.playing].has_stream_playback(),
		" crossfade=", home.night_game.dj.crossfade,
		" cargo_slot=", home.night_world.delivery.cargo_slots[0],
		" truck_z=", home.night_world.delivery.truck.position.z, " poses=", session.poses.size())
	return false

func wait_file(path: String, timeout: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if FileAccess.file_exists(path):
			return true
		await process_frame
	return false

func fail(reason: String) -> void:
	push_error("LIFECYCLE " + reason)
	quit(1)
