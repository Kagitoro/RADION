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
	var districts := [&"house",&"central",&"metro",&"skyline",&"industrial_south",&"central"]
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
		markers[id] = point
		print("MARK ", id, " ", point, " actual=",registry.district_at(point))
	home.player.set_physics_process(false)
	home.player.rotation.y = 0.0
	print("BOUND ", Time.get_ticks_msec()-start, " id=",mp.get_unique_id()," stream=",stream!=null)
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
	if role==0:
		await create_timer(1.5).timeout
	var passed: bool = universal_start > 0 and visibility_errors == 0 and not loss and checked.min() > 0
	quit(0 if passed else 1)
