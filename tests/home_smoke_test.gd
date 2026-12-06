class_name HomeSmokeTest
extends RefCounted
## House-editor checks: library, pick-up, resize, undo, save/load, room move, input map, pause.

class DistrictActorFixture extends CharacterBody3D:
	var progress := 0
	var active := false

	func capture_district_state() -> Dictionary:
		return {"version": 1, "progress": progress, "active": active}

	func restore_district_state(state: Dictionary) -> void:
		if state.get("version") == 1:
			progress = state.progress
			active = state.active

var home: Home

func _init(target: Home) -> void:
	home = target

func run(errors: Array[String]) -> void:
	var stock_size := home.records.size()
	if home.records.size() < 180 or home.inventory.size() < 35 or home.catalog.size() < 10:
		errors.append("Неполная сцена или библиотека")
	check_house_lights(errors)
	await check_indoor_jump(errors)
	await check_district_contract(errors)
	await check_residential_connection(errors)
	check_backyard(errors)
	check_district_persistence(errors)
	var stove := ""
	for id in home.originals:
		if str(home.originals[id].label) == "Плита и духовой шкаф":
			stove = id
			break
	if stove.is_empty():
		errors.append("Нет плиты")
	else:
		home.selected = ""
		var stale_collider: StaticBody3D = home.bodies[stove]
		home.aim = {"collider":stale_collider}
		home.interact()
		if home.grabbed != stove or str(home.held.get("id","")) != stove or not home.aimed_id().is_empty():
			errors.append("ЛКМ оставляет старую цель после взятия предмета")
		home.aim = {"collider":stale_collider}
		if not home.aimed_id().is_empty():
			errors.append("Удалённая цель всё ещё доступна")
		home.aim.clear()
		home.cancel_hold()
		if not home.bodies.has(stove):
			errors.append("Отмена взятия не восстановила коллизию")
		home.take_template(stove)
		if home.held.is_empty():
			errors.append("Не получилось взять предмет")
		else:
			var w := float(home.held.w)
			home.resize_width(w + 0.22)
			home.interact()
			if not home.records.has(home.selected) or absf(float(home.records[home.selected].w) - w - .22) > .001:
				errors.append("Ошибка установки или ширины")
			home.storage.undo()
			if home.records.size() != stock_size:
				errors.append("Отмена не вернула исходные объекты")
	var studio := home.rooms.room_floor("studio")
	var desk_id := ""
	var fridge_id := ""
	for row in home.originals.values():
		if row.label=="Рабочий стол":
			desk_id=str(row.id)
		elif row.label=="Холодильник":
			fridge_id=str(row.id)
	var origin := Vector2(float(studio.x),float(studio.z))
	var offset := Vector2(2.15,2.70)
	var desk_x := float(home.records[desk_id].x)
	var fridge_x := float(home.records[fridge_id].x)
	var item_ids := home.records.keys()
	var shared_wall: Dictionary = home.records["base-27"].duplicate(true)
	home.rooms.begin_room_move(str(studio.id))
	if not home.rooms.room_drag.members.has(desk_id):
		errors.append("Не определена мебель комнаты")
	home.rooms.preview_room_move(origin+offset)
	home.rooms.finish_room_move()
	if absf(float(home.records[desk_id].x)-desk_x-offset.x)>.001 or absf(float(home.records[fridge_id].x)-fridge_x)>.001:
		errors.append("Комната не перенесла мебель независимо от соседей")
	if home.records.keys()!=item_ids or home.records["base-27"]!=shared_wall:
		errors.append("Перенос добавил объекты или изменил общую стену")
	if not home.storage.restore_project(JSON.parse_string(home.storage.snapshot())) or absf(float(home.records[str(studio.id)].z)-origin.y-offset.y)>.001:
		errors.append("Положение перенесённой комнаты не восстановилось")
	home.storage.undo()
	if absf(float(home.records[str(studio.id)].x)-origin.x)>.001 or home.records.size()!=stock_size:
		errors.append("Отмена переноса комнаты не сработала")
	print("ROOM_MOVE furniture and unchanged shared wall verified")






	var smoke_path := SavePaths.file("radion_smoke_test.json")
	home.storage.save_project(smoke_path)
	if not home.storage.load_project(smoke_path, false):
		errors.append("Ручное сохранение не читается")
	if FileAccess.file_exists(smoke_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(smoke_path))
	if not home.storage.restore_project(JSON.parse_string(home.storage.snapshot())):
		errors.append("Снимок проекта не читается")
	check_dining_chairs(errors)
	await check_floor_plan(errors)
	check_inventory(errors)
	check_input_actions(errors)

func check_indoor_jump(errors: Array[String]) -> void:
	var player := home.player
	var camera := player.camera
	var eye := camera.global_position
	var target := eye - camera.global_basis.z
	var was_paused := player.paused
	player.paused = false
	home.go_room("hall")
	for frame in range(8):
		await home.get_tree().physics_frame
	var start := camera.global_position.y
	var highest := start
	Input.action_press("jump")
	for frame in range(4):
		await home.get_tree().physics_frame
	Input.action_release("jump")
	for frame in range(42):
		await home.get_tree().physics_frame
		highest = maxf(highest, camera.global_position.y)
	var ceiling: MeshInstance3D = home.scene_finish.ceilings["base-39"]
	var underside := ceiling.global_position.y - (ceiling.mesh as BoxMesh).size.y*.5
	if highest - start < .4 or highest + camera.near >= underside:
		errors.append("Прыжок в коридоре: камера не осталась под потолком")
	print("INDOOR_JUMP eye=%.3f apex=%.3f ceiling=%.3f" % [start,highest,underside])
	player.move_to(eye,target)
	player.paused = was_paused

func check_backyard(errors: Array[String]) -> void:
	var world := home.night_world
	var yard := world.backyard
	var space := home.get_world_3d().direct_space_state
	for local in [Vector3(-yard.passage.size.x+.2, 0, 1.35), Vector3(-.02, 0, 1.35),
			Vector3(.02, 0, 1.35), Vector3(8, 0, 8)]:
		var at := yard.to_global(local)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1))
		if hit.is_empty() or hit.collider != yard.solids or not world.outside(at) or world.district_registry.district_at(at) != world.HOUSE or not home.rooms.floor_below(Vector2(at.x,at.z)):
			errors.append("HOUSE: потерян грунт или адрес заднего двора у %s" % local)
			return

func check_district_contract(errors: Array[String]) -> void:
	var registry = home.night_world.district_registry
	var street := home.night_world.street
	for id in [&"house", &"central", &"metro", &"skyline", &"industrial_south"]:
		if registry.root_for(id) == null or not registry.districts[id].bounds.has_volume():
			errors.append("WORLD: пропал загруженный район " + String(id))
	if registry.district_at(street.to_global(Vector3(-55.3, 0, 60))) != &"industrial_south":
		errors.append("WORLD: глобальные границы промрайона не совпадают с картой")
	var edit := preload("res://scripts/world/editable_world.gd")
	var fixture := Node3D.new()
	fixture.name = "WorldSmokeFixture"
	fixture.position = Vector3(180, 0, 0)
	home.add_child(fixture)
	var door_scene := preload("res://assets/map_door.tscn")
	var door := door_scene.instantiate() as Node3D
	fixture.add_child(door)
	var index := edit.object_index(home)
	fixture.set_meta("radion_object_id", "object:test/fixture")
	index.bind(fixture, "object:test/fixture")
	var stable_id: String = edit.target_for(home, door)
	var legacy_id := "tree:/%d/0" % fixture.get_index()
	var legacy_before := edit.resolve(home, legacy_id)
	var sibling := Node3D.new()
	fixture.add_child(sibling)
	fixture.move_child(sibling, 0)
	var rebuilt := preload("res://scripts/world/world_object_index.gd").new()
	rebuilt.build(home)
	if (stable_id.is_empty() or edit.resolve(home, stable_id) != door
			or edit.resolve(home, legacy_id) != door or legacy_before != door or rebuilt.by_node.get(door) != stable_id):
		errors.append("WORLD: перестановка нарушила стабильную адресацию")
	var door_sync := preload("res://scripts/multiplayer/walk_game_state.gd").new(home)
	await check_station_snapshot(door_sync, errors)
	var path := String(home.get_path_to(door))
	if door_sync.door_address(door) != path or door_sync.resolve_door(path) != door:
		errors.append("MULTIPLAYER: путь двери несовместим со старым протоколом")
	door_sync.host_supports_door_ids = true
	if door_sync.door_address(door) != stable_id or door_sync.resolve_door(stable_id) != door:
		errors.append("MULTIPLAYER: стабильный адрес двери не разрешается")
	var door_registry := preload("res://scripts/world/district_registry.gd").new()
	door_registry.register(&"door_test", AABB(fixture.position - Vector3.ONE, Vector3.ONE * 2),
		fixture.position, [], {}, func(): return fixture)
	var scoped := door_sync.door_snapshot({&"door_test": true}, door_registry, 3.2)
	if not scoped.has(stable_id) or not door_sync.door_snapshot({}, door_registry, 3.2).is_empty():
		errors.append("MULTIPLAYER: снимок двери не учитывает район интереса")
	door_sync.apply_doors({stable_id: true})
	if not door.opened:
		errors.append("MULTIPLAYER: надёжное состояние двери не применилось")
	door.set_open(false)
	var edited := Node3D.new()
	var changed_door := door.duplicate(0) as Node3D
	edited.add_child(changed_door)
	changed_door.owner = edited
	changed_door.set_meta(edit.TARGET, stable_id)
	changed_door.set_meta(edit.BASE_TRANSFORM, door.transform)
	changed_door.set_meta(edit.BASE_VISIBLE, door.visible)
	changed_door.position.x += 2.0
	var added := door_scene.instantiate() as Node3D
	edited.add_child(added)
	added.owner = edited
	added.position = Vector3(190, 0, 0)
	var archived := door_scene.instantiate() as Node3D
	edited.add_child(archived)
	archived.owner = edited
	archived.set_meta(edit.ARCHIVED, "tree:/removed")
	edited.set_meta("radion_manifest", {stable_id: true})
	var packed := PackedScene.new()
	packed.pack(edited)
	edited.free()
	for attempt in range(2):
		door.position.x = 0.0
		var loaded := packed.instantiate() as Node3D
		var addition := loaded.get_child(1)
		if attempt == 0:
			loaded.set_meta("radion_manifest", {legacy_id: true})
			loaded.get_child(0).set_meta(edit.TARGET, legacy_id)
		var result := edit.apply_snapshot(home, loaded)
		if (result.changed != 1 or result.additions != 1 or result.archived != 1 or not is_equal_approx(door.position.x, 2.0)
				or door.get_node("Leaf").collision_layer != 1 or addition.get_parent() != home
				or addition.get_node("Leaf").collision_layer != 1):
			errors.append("WORLD: трансформация или добавление потерялись при повторном применении снимка")
		loaded.free()
		if not is_instance_valid(addition):
			break
		addition.set_open(true)
		await home.get_tree().create_timer(.36).timeout
		if not addition.opened or absf(addition.get_node("Leaf").rotation.y) < 1.0:
			errors.append("WORLD: дверь из снимка потеряла взаимодействие")
		addition.free()
	fixture.free()
	var future := preload("res://scripts/world/district_registry.gd").new()
	var create_root := func() -> Node3D:
		var root := Node3D.new()
		home.add_child(root)
		return root
	var far_corner := Vector3(460, 0, 460)
	future.register(&"test_district", AABB(far_corner, Vector3(40, 20, 40)), far_corner,
		[], {}, create_root)
	future.register(&"west", AABB(Vector3(-500, -8, -500), Vector3(500, 28, 1000)), Vector3.ZERO,
		[], {}, create_root)
	future.register(&"east", AABB(Vector3(0, -8, -500), Vector3(500, 28, 1000)), Vector3.ZERO,
		[], {}, create_root)
	for sample in [[Vector3(-499.99, 0, -499.99), &"west"], [Vector3(499.99, 0, 499.99), &"test_district"],
			[Vector3(-0.01, 0, 0), &"west"], [Vector3(0.01, 0, 0), &"east"],
			[Vector3(500.01, 0, 0), &""], [Vector3(0, -8.01, 0), &""],
			[Vector3(NAN, 0, 0), &""], [Vector3(0, INF, 0), &""]]:
		if future.district_at(sample[0]) != sample[1]:
			errors.append("WORLD: неверный сетевой район для %s" % str(sample[0]))
	future.store_state(&"test_district", {"door_open": true})
	var first_root := future.initialize(&"test_district")
	first_root.free()
	var next_root := future.initialize(&"test_district")
	if (future.district_at(far_corner + Vector3.ONE) != &"test_district"
			or future.state_for(&"test_district").data.door_open != true):
		errors.append("WORLD: состояние района зависит от времени жизни корневого узла")
	next_root.free()


func check_residential_connection(errors: Array[String]) -> void:
	var world := home.night_world
	var registry := world.district_registry
	var residential := &"residential_north"
	var world_position := world.street.to_global(Vector3(-55.3, .05, -61))
	var court_position := world.street.to_global(Vector3(-55.3, .05, -58))
	var edit := preload("res://scripts/world/editable_world.gd")
	var shell := edit.resolve(home, "object:residential_north/brick_mews_01")
	if (registry.district_at(world_position) != residential or registry.district_at(court_position) != world.SKYLINE
			or residential not in registry.districts[world.SKYLINE].neighbors
			or world.SKYLINE not in registry.districts[residential].neighbors or not is_instance_valid(shell)):
		errors.append("WORLD: потеряна связь жилого района или стабильный ID дома")
		return
	await home.get_tree().physics_frame
	var space := home.get_world_3d().direct_space_state
	for z in [-58.0, -59.28, -59.32, -61.0, -110.3, -168.0]:
		var point := world.street.to_global(Vector3(-55.3, 0, z))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point - Vector3.UP, 1))
		if hit.is_empty() or absf(hit.position.y - point.y) > .04:
			errors.append("WORLD: нет проезжей поверхности жилого района у z=%s" % z)
			break
	var start := world.street.to_global(Vector3(-55.3, .60, -56))
	var finish := world.street.to_global(Vector3(-55.3, .60, -64))
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(start, finish, 1)).is_empty():
		errors.append("WORLD: северный проезд Skyline перекрыт")
	var wall := world.street.to_global(Vector3(-70, 1.2, -76.5))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(wall + Vector3.RIGHT * 8, wall, 1))
	if hit.is_empty() or not shell.is_ancestor_of(hit.collider):
		errors.append("WORLD: нет коллизии жилого здания")
	print("RESIDENTIAL_CONNECTION road, boundaries and shell checked")
func check_district_persistence(errors: Array[String]) -> void:
	var persistence := preload("res://scripts/persistence/district_persistence.gd")
	var storage := preload("res://scripts/persistence/district_checkpoint.gd")
	var world := home.night_world
	var path := SavePaths.file("district_smoke")
	var state := persistence.new(world, false, path)
	var stock := state.capture()
	var crate := home.night_game.speaker_box
	var crate_pose: Transform3D = crate.global_transform.translated(Vector3(.2, 0, 0))
	crate.place_at(crate_pose, true)
	var cargo: Node3D = world.delivery.cargo[0]
	var original := cargo.global_transform
	var position := world.street.to_global(Vector3(-55.3, .1, 70))
	cargo.global_position = position
	var door_scene := preload("res://assets/map_door.tscn")
	var door := door_scene.instantiate() as Node3D
	home.add_child(door)
	door.global_position = position + Vector3.RIGHT * 2
	world.DistrictRegistry.bind_object(door, world.INDUSTRIAL, &"persistence_test_door")
	door.set_open(true)
	if state.checkpoint() != OK:
		errors.append("WORLD: запись состояния района не удалась")
	for step in range(20):
		door.free()
		door = door_scene.instantiate()
		home.add_child(door)
		door.global_position = position + Vector3.RIGHT * 2
		world.DistrictRegistry.bind_object(door, world.INDUSTRIAL, &"persistence_test_door")
		cargo.global_transform = original
		crate.pack()
		persistence.new(world, false, path).start()
		if not door.opened or not cargo.global_position.is_equal_approx(position) or not crate.deployed() or not crate.global_transform.is_equal_approx(crate_pose):
			errors.append("WORLD: состояние потеряно после пересоздания узла")
			break
	door.set_open(false)
	if state.checkpoint() != OK:
		errors.append("WORLD: не записано второе поколение")
	var broken := FileAccess.open(path + ".1", FileAccess.WRITE)
	if broken != null:
		broken.store_string("interrupted")
		broken.close()
	persistence.new(world, false, path).start()
	if not door.opened or persistence.new(world, true, path).checkpoint() != ERR_UNAUTHORIZED:
		errors.append("WORLD: резервное поколение или проверка владельца не сработали")
	door.free()
	check_district_actors(state, position, errors)
	for id in stock:
		world.district_registry.store_state(id, stock[id])
	state.restore()
	for file in storage.files(path):
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("DISTRICT_PERSISTENCE 20 recreations and checkpoint recovery")


func check_district_actors(state: RefCounted, position: Vector3, errors: Array[String]) -> void:
	var district := home.night_world.INDUSTRIAL
	var parent := Node3D.new()
	home.add_child(parent)
	var spawn_npc := func() -> Node3D: return DistrictActorFixture.new()
	var spawn_event := func() -> Node3D:
		var event := DistrictActorFixture.new()
		event.add_to_group("district_active_event")
		return event
	var npc = state.register_actor(district, &"smoke_npc", parent, spawn_npc)
	var event = state.register_actor(district, &"smoke_event", parent, spawn_event)
	if npc == null or event == null:
		errors.append("WORLD: не зарегистрированы NPC и активное событие")
		parent.free()
		return
	npc.global_position = position
	event.global_position = position + Vector3.RIGHT
	npc.progress = 12
	event.progress = 7
	event.active = true
	var captured: bool = state.capture_stream_actors(parent) and state.checkpoint() == OK
	npc.free()
	event.free()
	state.restore_stream_actors(parent)
	npc = parent.get_child(0) if parent.get_child_count() == 2 else null
	event = parent.get_child(1) if parent.get_child_count() == 2 else null
	if (not captured or npc == null or event == null or npc.progress != 12 or event.progress != 7
			or not event.active or not npc.global_position.is_equal_approx(position)
			or not event.global_position.is_equal_approx(position + Vector3.RIGHT)):
		errors.append("WORLD: не восстановилось состояние NPC или активного события")
	else:
		npc.progress = -1
		event.active = false
		state.start()
		if npc.progress != 12 or not event.active:
			errors.append("WORLD: NPC или событие не восстановились из контрольной точки")
		else:
			print("DISTRICT_ACTORS NPC and active event restored from memory and checkpoint")
	parent.free()
func check_station_snapshot(sync: RefCounted, errors: Array[String]) -> void:
	var station = home.night_game.dj
	var original: Dictionary = sync.station_snapshot(station, false)
	var snapshot: Dictionary = original.duplicate(true)
	var stopped: Array = snapshot.tracks[1]
	stopped[0] = 0
	stopped[1] = false
	stopped[3][0] = 12.0
	stopped[4][3] = 133.0
	sync.apply_station_section(snapshot, false)
	var player: AudioStreamPlayer = home.party.music[1]
	if player.playing or player.stream != home.party.tracks[0] or station.bpm_fields[1].value != 133.0 or station.cue_points[1][0] != 12.0:
		errors.append("MULTIPLAYER: загруженная остановленная дека потеряла трек или настройки")
	player.play(8.0)
	await home.get_tree().create_timer(0.15).timeout
	player.stream_paused = true
	var paused: Dictionary = sync.station_snapshot(station, false)
	if not paused.tracks[1][1] or not paused.tracks[1][2] or paused.tracks[1][4][0] < 7.9:
		errors.append("MULTIPLAYER: снимок потерял позицию деки на паузе")
	player.stop()
	sync.apply_station_section(paused, false)
	await home.get_tree().create_timer(0.15).timeout
	if not player.has_stream_playback() or not player.stream_paused or absf(player.get_playback_position() - paused.tracks[1][4][0]) > 0.15:
		errors.append("MULTIPLAYER: поздний снимок не восстановил паузу и позицию деки")
	if var_to_bytes(snapshot).size() > 1250:
		errors.append("MULTIPLAYER: снимок станции вышел за бюджет пакета")
	sync.apply_station_section(original, false)

func check_dining_chairs(errors: Array[String]) -> void:
	var pair: StaticBody3D = home.bodies.get("base-49")
	if pair == null or pair.get_child_count() != 2:
		errors.append("Кухня: у пары стульев нет отдельных коллизий")
	else:
		var left := pair.get_child(0) as CollisionShape3D
		var right := pair.get_child(1) as CollisionShape3D
		var left_box := left.shape as BoxShape3D
		var right_box := right.shape as BoxShape3D
		if left.position.x + left_box.size.x * .5 >= right.position.x - right_box.size.x * .5:
			errors.append("Кухня: коллизии соседних стульев перекрывают промежуток")
	for id in ["base-59", "base-65"]:
		var chair: StaticBody3D = home.bodies.get(id)
		if chair == null or (chair.collision_layer & 1) == 0:
			errors.append("Кухня: игрок проходит сквозь стул " + id)
	for index in [60, 61, 62, 63, 64, 66, 67, 68, 69, 70]:
		if home.bodies.has("base-%d" % index):
			errors.append("Кухня: скрытая деталь перехватывает выбор")
			break

## Lamps come from assets/house_lights.tscn, where they are placed by hand, and
## the ones tied to a fixture ride on it.
func check_house_lights(errors: Array[String]) -> void:
	var source := (load("res://assets/house_lights.tscn") as PackedScene).instantiate() as Node3D
	var placed := home.scene_lighting.get_children()
	var lamps := source.get_children().filter(func(node): return node is Light3D)
	if placed.size() != lamps.size():
		errors.append("Свет дома: %d ламп вместо %d из house_lights.tscn" % [placed.size(), lamps.size()])
	for lamp in lamps:
		var light := home.scene_lighting.get_node_or_null(NodePath(lamp.name)) as Light3D
		if light == null:
			errors.append("Свет дома: нет лампы " + lamp.name)
			continue
		var fixture := str(lamp.get_meta("fixture", ""))
		var expected := (lamp as Node3D).position
		if str(lamp.name).begins_with("Studio_"):
			if fixture.is_empty():
				expected = home.rooms.room_point("studio", expected)
			else:
				var before: Dictionary = home.originals[fixture]
				var after: Dictionary = home.records[fixture]
				expected += Vector3(after.x - before.x, after.y - before.y, after.z - before.z)
		if light.global_position.distance_to(expected) > .01:
			errors.append("Свет дома: %s не там, где в сцене" % lamp.name)
		if not fixture.is_empty() and home.nodes[fixture].get_node_or_null("Light_" + lamp.name) == null:
			errors.append("Свет дома: %s не привязан к светильнику %s" % [lamp.name, fixture])
	source.free()

func check_inventory(errors: Array[String]) -> void:
	var hud := home.hud
	hud.toggle_inventory()
	if not hud.menu.visible:
		errors.append("Инвентарь: не открывается")
	var everything := hud.asset_list.item_count
	if everything < 10:
		errors.append("Инвентарь: список предметов пуст")
	hud.search.text = "Стул"
	hud.search.text_changed.emit(hud.search.text)
	if hud.asset_list.item_count == 0 or hud.asset_list.item_count >= everything:
		errors.append("Инвентарь: поиск не фильтрует список")
	hud.search.text = ""
	hud.search.text_changed.emit("")
	hud.menu.close_requested.emit()
	if hud.menu.visible:
		errors.append("Инвентарь: кнопка «Закрыть» не работает")

## Opens the floor plan, hit-tests a known object and draws one frame of it.
func check_floor_plan(errors: Array[String]) -> void:
	var hud := home.hud
	var plan := hud.plan
	hud.toggle_plan()
	if not plan.visible or not home.modal:
		errors.append("План: не открывается")
	await home.get_tree().process_frame
	await home.get_tree().process_frame
	var stove := ""
	for id in home.records:
		if str(home.records[id].label) == "Плита и духовой шкаф" and not bool(home.records[id].deleted):
			stove = id
	if stove.is_empty():
		errors.append("План: нет плиты для проверки")
	else:
		var row: Dictionary = home.records[stove]
		var point := Vector2(float(row.x), float(row.z))
		# The smallest object under the point wins, so a pan on the stove is also fine.
		if plan.geometry.hit_layer(point, "item").is_empty():
			errors.append("План: под курсором на плите нет предмета")
		if not plan.geometry.hit(Vector2(500, 500)).is_empty():
			errors.append("План: пустое место за домом что-то выделяет")
		if plan.geometry.hit_layer(point, "floor").is_empty():
			errors.append("План: под плитой нет пола")
		if not plan.unproject(plan.project(point)).is_equal_approx(point):
			errors.append("План: project/unproject не обратимы")
	plan.set_layer("wall")
	plan.queue_redraw()
	await home.get_tree().process_frame
	await home.get_tree().process_frame
	plan.set_layer("all")
	hud.toggle_plan()
	if plan.visible or home.modal:
		errors.append("План: не закрывается")

## Feeds synthetic key presses through the real input path and checks the InputMap wiring.
func check_input_actions(errors: Array[String]) -> void:
	var game := home.night_game
	var flash := game.flashlight.visible
	home._unhandled_input(key_event(KEY_F))
	if game.flashlight.visible == flash:
		errors.append("F (flashlight) не переключает фонарик")
	home._unhandled_input(key_event(KEY_F))
	var mode := home.party.light_mode
	home._unhandled_input(key_event(KEY_L))
	if home.party.light_mode != (mode + 1) % home.party.LIGHT_COLORS.size():
		errors.append("L (cycle_lights) не меняет свет")
	Input.action_press("move_forward")
	Input.action_press("move_right")
	var stick := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	Input.action_release("move_forward")
	Input.action_release("move_right")
	if stick.y <= 0.0 or stick.x <= 0.0:
		errors.append("Оси движения настроены неверно")
	game.toggle_backpack()
	if not game.backpack_open() or not home.modal:
		errors.append("Инвентарь: панель не открылась в модальном режиме")
	home._unhandled_input(key_event(KEY_ESCAPE))
	if game.backpack_open() or game.pause_panel.visible or home.modal or home.player.paused:
		errors.append("Инвентарь: Esc должен закрывать панель и возвращать управление")
		game.close_backpack()
		game.pause_panel.hide()
		home.set_modal(false)
	home._unhandled_input(key_event(KEY_ESCAPE))
	if not game.pause_panel.visible or not home.modal:
		errors.append("Esc (pause) не открывает меню паузы")
	var slider: HSlider = game.pause_panel.get_node("%MusicSlider")
	slider.value = .5
	if not is_equal_approx(home.party.music_gain, .5):
		errors.append("Ползунок музыки в меню паузы не меняет громкость")
	home._unhandled_input(key_event(KEY_ESCAPE))
	if game.pause_panel.visible or home.modal:
		errors.append("Повторный Esc не закрывает паузу")
	home._unhandled_input(key_event(KEY_TAB))
	if not game.radial.opened or home.player.paused:
		errors.append("Tab не открывает круговое меню (или ставит игру на паузу)")
	game.radial.finish()
	if game.radial.opened:
		errors.append("Круговое меню не закрывается")
	for action in ["interact", "pause", "jump", "run", "open_mixer", "track_1", "talk_6"]:
		if not InputMap.has_action(action) or InputMap.action_get_events(action).is_empty():
			errors.append("Нет привязки для " + action)

func key_event(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event
