extends SceneTree
## Six-process acceptance probe for the production world. Launched by probe_stream_multiplayer.ps1.

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	var role := int(args[1])
	var start := Time.get_ticks_msec()
	var session := root.get_node("WalkSession")
	var mp := root.multiplayer
	mp.peer_connected.connect(func(id): print("LINK_UP ",Time.get_ticks_msec()-start," ",id))
	mp.peer_disconnected.connect(func(id): print("LINK_DOWN ",Time.get_ticks_msec()-start," ",id))
	mp.server_disconnected.connect(func(): print("SERVER_DOWN ",Time.get_ticks_msec()-start))
	session.status_changed.connect(func(message): print("STATUS ",Time.get_ticks_msec()-start," ",message))
	change_scene_to_file("res://home.tscn")
	await scene_changed
	print("LOCAL_LOADED ", Time.get_ticks_msec()-start)
	if role == 0:
		session.host()
		if not session.active:
			quit(1)
			return
		print("HOST_SOCKET ",Time.get_ticks_msec()-start)
	else:
		session.join("127.0.0.1")
	var bound_deadline := Time.get_ticks_msec()+55000
	while not is_instance_valid(session.world) and Time.get_ticks_msec()<bound_deadline:
		await process_frame
	if not is_instance_valid(session.world):
		print("NO_BOUND")
		quit(1)
		return
	var home: Node = session.world
	var night: Node = home.night_world
	var registry = night.district_registry
	var stream = night.get("industrial_stream")
	var districts := [&"house",&"central",&"metro",&"skyline",&"industrial_south",&"residential_north"]
	var markers := {}
	for id in districts:
		var b: AABB = registry.districts[id].bounds
		var point := b.get_center()
		if id == &"house":
			point.y = b.position.y + 0.3
		elif id == &"central":
			point = night.street.to_global(Vector3(-55.3,0.1,-25))
		elif id == &"industrial_south":
			point = night.street.to_global(Vector3(-55.3,0.1,62))
		elif id == &"residential_north":
			point = night.street.to_global(Vector3(-55.3,0.1,-110.3))
		markers[id] = point
		print("MARK ", id, " ", point, " actual=",registry.district_at(point))
	home.player.set_physics_process(false)
	home.player.rotation.y = 0.0
	print("BOUND ", Time.get_ticks_msec()-start, " id=",mp.get_unique_id()," stream=",stream!=null)
	if "--combat" in args:
		await combat_route(home, session, stream, markers, dir, role)
		return
	var end := Time.get_ticks_msec()+100000
	var universal_start := 0
	var phase := -1
	var last_log := -1000
	var last_stream := -10
	var max_gap := 0
	var previous := Time.get_ticks_msec()
	var peaks := [0,0,0]
	var loss := false
	var peak_links := 0
	var empty_since := 0
	var checked := [0,0,0]
	var visibility_errors := 0
	var steady_stream_phases := {}
	var seen_regions := {}
	while Time.get_ticks_msec()<end and is_instance_valid(home) and session.active:
		var now := Time.get_ticks_msec()
		max_gap = maxi(max_gap,now-previous)
		previous = now
		if role == 0 and universal_start == 0 and session.poses.size()==6:
			universal_start = int(Time.get_unix_time_from_system()*1000)
			var marker := FileAccess.open(dir+"/go",FileAccess.WRITE)
			marker.store_line(str(universal_start))
			marker.close()
		if role != 0 and universal_start == 0 and FileAccess.file_exists(dir+"/go"):
			universal_start = int(FileAccess.get_file_as_string(dir+"/go").strip_edges())
		var elapsed := int(Time.get_unix_time_from_system()*1000)-universal_start if universal_start else -1
		phase = 0 if elapsed < 8000 else (1 if elapsed < 15500 else 2)
		var district: StringName = &"skyline" if phase != 1 else districts[role]
		home.player.global_position = markers[district]
		var size: int = session.poses.size()
		var links := mp.get_peers().size()
		peak_links = maxi(peak_links, links)
		if role == 0 and universal_start == 0 and peak_links == 5 and links == 0:
			if empty_since == 0:
				empty_since = now
			elif now - empty_since > 5000:
				print("STARTUP_LINK_LOSS ", now - start)
				break
		else:
			empty_since = 0
		peaks[phase] = maxi(peaks[phase],size)
		if role==0 and universal_start and mp.get_peers().size()!=5:
			loss = true
		var stream_phase: int = stream.phase if stream else -1
		var steady := elapsed > 2000 and (elapsed < 8000 or (elapsed > 10000 and elapsed < 15500) or elapsed > 17500)
		if steady and now-last_log >= 1000:
			checked[phase] += 1
			steady_stream_phases[stream_phase] = true
			var expected: Array = []
			var own: Dictionary = registry.districts[district]
			for other in range(6):
				if other == role:
					continue
				var remote_district: StringName = &"skyline" if phase != 1 else districts[other]
				if remote_district == district or remote_district in own.neighbors:
					expected.append(remote_district)
			var visible: Array = []
			for id in session.actors:
				visible.append(session.poses[id][5])
			for pose in session.poses.values():
				seen_regions[pose[5]] = true
			expected.sort()
			visible.sort()
			if expected != visible or (role == 0 and size != 6):
				visibility_errors += 1
				print("VISIBILITY_MISMATCH ",phase," expected=",expected," actual=",visible," count=",size)
		if last_stream != stream_phase:
			print("STREAM_PHASE ", now-start," ",stream_phase)
			last_stream=stream_phase
		if now-last_log>=1000:
			var accepted := {}
			for id in session.poses:
				accepted[id] = session.poses[id][5]
			print("TICK ", now-start," p=",phase," peers=",mp.get_peers().size()," sent=",session.pose_sequence,
				" accepted=",session.pose_sequences," remote=",accepted," avatars=",session.actors.size(),
				" local=",registry.district_at(home.player.global_position)," gap=",max_gap)
			last_log=now
			max_gap=0
		if elapsed>=21800:
			break
		await process_frame
	print("RESULT ",role," peaks=",peaks," lost=",loss," started=",universal_start>0," checked=",checked," errors=",visibility_errors," stream_phases=",steady_stream_phases.keys()," districts=",seen_regions.keys())
	var passed: bool = universal_start > 0 and visibility_errors == 0 and not loss and checked.min() > 0
	if passed and "--continuous" in args:
		passed = await continuous_route(home, night, session, stream, role, universal_start)
	if role == 0:
		await create_timer(1.5).timeout
	quit(0 if passed else 1)

func combat_route(home: Node, session: Node, stream: Variant, markers: Dictionary, dir: String, role: int) -> void:
	var party: Node = home.party
	var events: Node = party.events
	var night: Node = home.night_world
	var player: CharacterBody3D = home.player
	player.global_position = markers[&"industrial_south"] if role == 1 else markers[&"house"]
	if role == 1:
		var camera := Camera3D.new()
		player.add_child(camera)
		camera.position = Vector3.UP * 1.65
		camera.make_current()
	var deadline := Time.get_ticks_msec() + 90000
	var started := false
	var restored := false
	var saw_fight := false
	var saw_hit := false
	var saw_swing := false
	var saw_clear := false
	var saw_resident := false
	var saw_unloaded := false
	var last_stream := -1
	var combat_marker := dir + "/combat-started"
	var restored_marker := dir + "/combat-restored"
	var complete_marker := dir + "/combat-ended"
	while Time.get_ticks_msec() < deadline and session.active:
		if role == 0 and not started and session.poses.size() == 6 and FileAccess.file_exists(dir + "/combat-away"):
			party.start()
			var grid = party.navigation_grid
			for cell: Vector2i in grid.dance_floor:
				var neighbor := cell + Vector2i(7, 0)
				if not grid.dance_floor.has(neighbor):
					continue
				var first: Node3D = party.make_guest(10)
				var second: Node3D = party.make_guest(11)
				party.guest_serial = 12
				first.position = grid.cells[cell]
				second.position = grid.cells[neighbor]
				started = events.start_fight(first)
				break
			if not started:
				print("COMBAT_START_FAILED")
				break
			FileAccess.open(combat_marker, FileAccess.WRITE).store_string("started")
		elif role == 1:
			if not saw_resident and stream != null and stream.phase == 0:
				saw_resident = true
				FileAccess.open(dir + "/combat-away", FileAccess.WRITE).store_string("resident")
			if FileAccess.file_exists(combat_marker):
				saw_unloaded = saw_unloaded or (stream != null and stream.phase == 1)
				player.global_position = markers[&"house"] if saw_unloaded else markers[&"skyline"]
				var bounds: AABB = night.district_registry.districts[night.INDUSTRIAL].bounds
				var away := player.global_position - bounds.get_center()
				player.rotation.y = atan2(-away.x, -away.z)
			if stream != null and stream.phase != last_stream:
				last_stream = stream.phase
				print("STREAM_PHASE combat ", last_stream)
		var snapshot: Dictionary = events.fight_snapshot()
		if not snapshot.is_empty() and snapshot.participants[0].id == 10 and snapshot.participants[1].id == 11:
			saw_fight = true
			for record in snapshot.participants:
				saw_hit = saw_hit or record.hits > 0
				saw_swing = saw_swing or (record.combat and record.swing > 0.0 and record.clock > 0.0)
			if role == 0 and not restored and saw_hit and snapshot.attacker >= 0:
				var persistence = night.district_persistence
				if persistence == null or persistence.checkpoint() != OK:
					print("COMBAT_SAVE_FAILED")
					break
				var old_fighters: Array = events.fighters.duplicate()
				events.end_fight(false)
				for guest in old_fighters:
					party.guests.erase(guest)
					guest.free()
				persistence.start()
				restored = events.fight_snapshot() == snapshot
				if not restored:
					print("COMBAT_RESTORE_FAILED")
					break
				FileAccess.open(restored_marker, FileAccess.WRITE).store_string("restored")
		elif saw_fight and events.fighters.is_empty():
			saw_clear = true
		if role == 0 and restored and saw_clear:
			FileAccess.open(complete_marker, FileAccess.WRITE).store_string("ended")
			for slot in range(1, 6):
				while not FileAccess.file_exists(dir + "/combat-result-" + str(slot)) and Time.get_ticks_msec() < deadline:
					await process_frame
			break
		if role != 0 and saw_clear and FileAccess.file_exists(complete_marker):
			restored = FileAccess.file_exists(restored_marker)
			break
		await process_frame
	var ok := saw_fight and saw_hit and saw_swing and saw_clear and restored
	if role == 0:
		for slot in range(1, 6):
			ok = ok and FileAccess.get_file_as_string(dir + "/combat-result-" + str(slot)) == "ok"
	elif role == 1:
		ok = ok and saw_resident and saw_unloaded and night.district_persistence == null
	else:
		ok = ok and night.district_persistence == null
	if role != 0:
		FileAccess.open(dir + "/combat-result-" + str(role), FileAccess.WRITE).store_string("ok" if ok else "failed")
	print("COMBAT_RESULT role=", role, " mixed_display=", DisplayServer.get_name(), " fight=", saw_fight,
		" hit=", saw_hit, " swing=", saw_swing, " clear=", saw_clear, " checkpoint=", restored,
		" resident=", saw_resident, " unloaded=", saw_unloaded, " ok=", ok)
	quit(0 if ok else 1)

func continuous_route(home: Node, night: Node, session: Node, stream: Variant,
		role: int, start: int) -> bool:
	var player: CharacterBody3D = home.player
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	player.global_position = night.street.to_global(Vector3(-55.3, .1, 25))
	player.rotation.y = PI
	player.set("paused", false)
	player.set_physics_process(true)
	var stages := [0, 0, 0]
	var seen := [{}, {}, {}]
	var min_y := INF
	var resident := stream == null
	var valid := true
	var last_stage := -1
	while session.active and is_instance_valid(player):
		var elapsed := int(Time.get_unix_time_from_system() * 1000) - start
		if elapsed >= 42500:
			break
		var stage := 0 if elapsed < 24500 else (1 if elapsed < 33500 else 2)
		if stage != last_stage:
			Input.action_release("move_forward")
			player.rotation.y = PI if stage < 2 else 0.0
			last_stage = stage
		var local: Vector3 = night.street.to_local(player.global_position)
		var moving := (stage == 1 and local.z < 40.0) or (stage == 2 and local.z > 25.0)
		if moving and not Input.is_action_pressed("move_forward"):
			Input.action_press("move_forward")
		elif not moving:
			Input.action_release("move_forward")
		camera.global_position = player.global_position + Vector3.UP * 1.65
		min_y = minf(min_y, local.y)
		if stream and local.z >= 34:
			resident = resident or stream.phase == stream.Phase.RESIDENT
			valid = valid and stream.phase == stream.Phase.RESIDENT
		for id in session.poses:
			var pose: Array = session.poses[id]
			var z: float = night.street.to_local(pose[0]).z
			if (stage == 0 and z < 28 and pose[5] == &"central"
					or stage == 1 and z >= 39 and pose[5] == &"industrial_south"
					or stage == 2 and z < 28 and pose[5] == &"central"):
				seen[stage][id] = true
		stages[stage] = seen[stage].size()
		if role == 0:
			valid = valid and root.multiplayer.get_peers().size() == 5
		await process_frame
	Input.action_release("move_forward")
	var expected := 6 if role == 0 else 5
	var passed: bool = valid and resident and stages.min() == expected and min_y > -.2
	print("CONTINUOUS slot=", role, " observed=", stages, " min_y=", min_y,
		" resident=", resident, " passed=", passed)
	camera.queue_free()
	return passed
