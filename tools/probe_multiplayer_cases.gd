extends SceneTree

## Real ENet probe for the three household equipment IDs.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		print("Usage: -- <shared log directory> <host|guest> <port> [--baseline]")
		quit(2)
		return
	var dir := args[0]
	var hosting := args[1] == "host"
	var baseline := "--baseline" in args
	change_scene_to_file("res://home.tscn")
	await scene_changed
	print("CASES loaded ",args[1])
	var session := root.get_node("WalkSession")
	session.status_changed.connect(func(message: String): print("CASES status ",message))
	if hosting:
		if not start_peer(session, true):
			return
	else:
		if not await wait_file(dir.path_join("placed")):
			return
		if not start_peer(session, false):
			return
	var home: Node = await bound(session)
	if home == null:
		return
	print("CASES bound ",args[1])
	if hosting and baseline:
		session.game_state.equipment.clear()
	var store = home.night_world.district_persistence
	var cases: Dictionary = store.crates() if store != null else {
		"object:house/equipment/subwoofer": home.night_game.speaker_box,
		"object:house/equipment/deck": home.night_game.deck_crate,
		"object:house/equipment/laptop": home.night_game.laptop_crate,
	}
	var ids := cases.keys()
	var speaker = cases[ids[0]]
	if "--actions-only" in args:
		await actions_only(home, session, speaker, dir, hosting)
		return
	var positions := [Vector3(-4.9,0.08,3.6),Vector3(-4.9,0.08,4.3),Vector3(-4.9,0.08,5.0)]
	if hosting:
		for i in ids.size():
			cases[ids[i]].place_at(Transform3D(Basis.IDENTITY,positions[i]), i == 0)
		home.night_game.intro.entrance_door.set_open(true)
		home.night_game.dj.crossfade = 0.73
		home.party.set_physics_process(false)
		var guest = home.party.make_guest(90)
		guest.position = positions[0]
		var delivery = home.night_world.delivery
		delivery.truck.position.z -= 1.0
		delivery.cargo_slots[0] = 1
		touch_file(dir.path_join("placed"))
		if not await wait_file(dir.path_join("inspected")):
			return
		speaker.pack()
		home.night_game.pick_equipment(speaker)
		touch_file(dir.path_join("picked"))
		if not await wait_file(dir.path_join("rejoined")):
			return
		print("CASES host placed=3 picked=",speaker.carried())
		if not baseline:
			var pad := platform(home)
			speaker.place_at(Transform3D(Basis.IDENTITY, pad), false)
			touch_file(dir.path_join("pickup_pad"))
		if not await wait_file(dir.path_join("done")):
			return
		quit()
		return
	await create_timer(2.0).timeout
	var missing := mismatches(cases, positions)
	print("CASES late_join missing=",missing)
	touch_file(dir.path_join("inspected"))
	if not await wait_file(dir.path_join("picked")):
		return
	await create_timer(1.0).timeout
	var pickup_visible: bool = speaker.visible or not speaker.shape.disabled
	print("CASES pickup stale=",pickup_visible)
	session.leave()
	await scene_changed
	if not start_peer(session, false):
		return
	home = await bound(session)
	if home == null:
		return
	cases[ids[0]] = home.night_game.speaker_box
	cases[ids[1]] = home.night_game.deck_crate
	cases[ids[2]] = home.night_game.laptop_crate
	await create_timer(2.0).timeout
	var reconnect_missing := mismatches(cases, positions, 1)
	var existing_ok := existing_state_ok(home)
	print("CASES rejoin door_dj_npc_truck_cargo=",existing_ok)
	speaker = cases[ids[0]]
	var reconnect_stale: bool = speaker.visible or not speaker.shape.disabled
	print("CASES rejoin missing=",reconnect_missing," pickup_stale=",reconnect_stale)
	touch_file(dir.path_join("rejoined"))
	var actions_ok := true
	if not baseline:
		var pad := platform(home)
		if not await wait_file(dir.path_join("pickup_pad")):
			return
		home.player.set_physics_process(false)
		home.player.global_position = pad + Vector3(0, 0.02, 1.0)
		await create_timer(1.0).timeout
		home.night_game.pick_equipment(speaker)
		home.night_game.pick_equipment(speaker)
		await create_timer(0.8).timeout
		actions_ok = speaker.carried()
		session.send_equipment_placement(speaker, Transform3D(Basis.IDENTITY, pad + Vector3(40, 0, 0)), false, null)
		await create_timer(0.5).timeout
		actions_ok = actions_ok and speaker.carried()
		var target := pad + Vector3(0.9, 0, 0)
		home.night_game.confirm_box_placement(speaker, Transform3D(Basis.IDENTITY, target), true, null)
		await create_timer(0.8).timeout
		actions_ok = actions_ok and speaker.deployed() and speaker.global_position.distance_to(target) < 0.05
		print("CASES guest request pickup_duplicate_and_place=", actions_ok)
	touch_file(dir.path_join("done"))
	quit(0 if baseline or (missing.is_empty() and not pickup_visible and reconnect_missing.is_empty() and not reconnect_stale and actions_ok and existing_ok) else 1)

func actions_only(home: Node, session: Node, speaker: Node, dir: String, hosting: bool) -> void:
	var pad := platform(home)
	if hosting:
		speaker.place_at(Transform3D(Basis.IDENTITY, pad), false)
		touch_file(dir.path_join("placed"))
		if not await wait_file(dir.path_join("done")):
			return
		print("CASES host state=",speaker.state," position=",speaker.global_position,
			" reserved=",session.game_state.equipment_holders," poses=",session.poses.keys())
		quit()
		return
	home.player.set_physics_process(false)
	home.player.global_position = pad + Vector3(0, 0.02, 1.0)
	await create_timer(1.5).timeout
	var eye: Vector3 = home.player.global_position + Vector3.UP * 1.5
	var center: Vector3 = speaker.shape.global_position
	var space = home.get_world_3d().direct_space_state
	var reach: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, center, 1))
	print("CASES fixture pad=",pad," feet=",home.player.global_position," center=",center," reach=",reach.get("collider"),
		" matches=",reach.get("collider")==speaker.body)
	home.night_game.pick_equipment(speaker)
	home.night_game.pick_equipment(speaker)
	await create_timer(0.8).timeout
	var picked: bool = speaker.carried()
	print("CASES guest picked=",picked)
	session.send_equipment_placement(speaker, Transform3D(Basis.IDENTITY, pad + Vector3(40, 0, 0)), false, null)
	await create_timer(0.4).timeout
	var rejected: bool = speaker.carried()
	var target := pad + Vector3(0.9, 0, 0)
	home.night_game.confirm_box_placement(speaker, Transform3D(Basis.IDENTITY, target), true, null)
	await create_timer(0.8).timeout
	var placed: bool = speaker.deployed() and speaker.global_position.distance_to(target) < 0.05
	print("CASES guest rejected_invalid=",rejected," placed=",placed," state=",speaker.state," position=",speaker.global_position)
	touch_file(dir.path_join("done"))
	quit(0 if picked and rejected and placed else 1)

func existing_state_ok(home: Node) -> bool:
	var delivery = home.night_world.delivery
	return (home.night_game.intro.entrance_door.opened
		and absf(home.night_game.dj.crossfade - 0.73) < 0.02
		and home.party.guest_replicas.has(90)
		and absf(delivery.truck.position.z + 42.65) < 0.1
		and delivery.cargo_slots[0] == 1)

func platform(home: Node) -> Vector3:
	var b: AABB = home.night_world.district_registry.districts[&"house"].bounds
	var point := b.get_center()
	point.y = b.end.y - 0.35
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(4, 0.1, 4)
	collider.shape = slab
	floor_body.add_child(collider)
	home.add_child(floor_body)
	floor_body.global_position = point - Vector3.UP * 0.05
	return point + Vector3.UP * 0.006

func start_peer(session: Node, host_role: bool) -> bool:
	var port := int(OS.get_cmdline_user_args()[2])
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 5, 8) if host_role else peer.create_client("127.0.0.1", port, 8)
	if err != OK:
		print("CASES ENet startup failed ",err)
		quit(1)
		return false
	if not host_role:
		session.pending = true
		session.time_left = 10.0
	root.multiplayer.multiplayer_peer = peer
	if host_role:
		session.names = {1: "Host"}
		session.enter_world()
	return true

func mismatches(cases: Dictionary, positions: Array, from := 0) -> Array:
	var missing := []
	var ids := cases.keys()
	for i in range(from,ids.size()):
		var crate = cases[ids[i]]
		if crate.deployed() != (i == 0) or crate.global_position.distance_to(positions[i]) > 0.05:
			missing.append(ids[i])
	return missing

func touch_file(path: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).close()

func wait_file(path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 65000
	while not FileAccess.file_exists(path) and Time.get_ticks_msec() < deadline:
		await process_frame
	if FileAccess.file_exists(path):
		return true
	print("CASES timeout ",path)
	quit(1)
	return false

func bound(session: Node) -> Node:
	var deadline := Time.get_ticks_msec() + 60000
	while not is_instance_valid(session.world) and Time.get_ticks_msec() < deadline:
		await process_frame
	if is_instance_valid(session.world):
		return session.world
	print("CASES no network world")
	quit(1)
	return null
