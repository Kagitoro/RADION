extends RefCounted
## Opt-in streaming of inert industrial parcels. The street and gameplay owners stay resident.

const Edit := preload("res://scripts/world/editable_world.gd")
const LOAD_DISTANCE := 40.0
const UNLOAD_DISTANCE := 57.0
const SAFETY_DISTANCE := 14.0
const RELEASE_DELAY := 2.0

enum Phase { RESIDENT, DORMANT, PREPARING, BUILDING }

var world: Node
var district: Node3D
var phase := Phase.RESIDENT
var index: RefCounted
var checked := false
var pinned := false
var idle := 0.0
var plan: Resource
var parcels: Array[Dictionary]
var parcel := 0
var request_pending := false

func _init(city: Node, industrial: Node3D) -> void:
	world = city
	district = industrial

func tick(delta: float) -> void:
	if request_pending and phase != Phase.PREPARING:
		release_request()
	if not checked:
		index = Edit.object_index(world.home)
		pinned = has_unload_blockers()
		checked = true
	if pinned:
		return
	var bounds: AABB = world.district_registry.districts[world.INDUSTRIAL].bounds
	var urgent := (distance_to_bounds(world.home.player.global_position, bounds) < SAFETY_DISTANCE
		or visible_from_camera(bounds, 0.0))
	var required := is_required(bounds)
	match phase:
		Phase.RESIDENT:
			idle = 0.0 if required or visible_from_camera(bounds) else idle + delta
			if idle >= RELEASE_DELAY:
				unload()
		Phase.DORMANT:
			if urgent:
				begin_build()
			elif required or visible_from_camera(bounds):
				prepare()
		Phase.PREPARING:
			advance_preparation(urgent)
		Phase.BUILDING:
			build_step()
	# Preserve collision at the boundary if the observer arrives sooner than predicted.
	if urgent and phase == Phase.PREPARING:
		advance_preparation(true)
	if urgent:
		while phase == Phase.BUILDING:
			build_step()

func is_required(bounds: AABB) -> bool:
	var home = world.home
	if home.night_game.intro.active or (WalkSession.active and world.multiplayer.is_server()):
		return true
	var distance := UNLOAD_DISTANCE if phase == Phase.RESIDENT else LOAD_DISTANCE
	if distance_to_bounds(home.player.global_position, bounds) < distance:
		return true
	if distance_to_bounds(world.delivery.truck.global_position, bounds) < distance:
		return true
	if WalkSession.active:
		for pose: Array in WalkSession.poses.values():
			if distance_to_bounds(pose[0], bounds) < distance:
				return true
	return false

func visible_from_camera(bounds: AABB, margin := 10.0) -> bool:
	var camera := world.get_viewport().get_camera_3d() as Camera3D
	if camera == null or camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return true
	var offset := bounds.get_center() - camera.global_position
	var radius := bounds.size.length() * .5 + 3.0
	var distance := offset.length()
	if distance <= radius:
		return true
	var size := camera.get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1.0, size.y)
	var diagonal := atan(tan(deg_to_rad(camera.fov * .5)) * Vector2(1, aspect).length())
	var angle := diagonal + asin(radius / distance) + deg_to_rad(margin)
	return -camera.global_basis.z.dot(offset / distance) >= cos(minf(PI, angle))

func distance_to_bounds(point: Vector3, bounds: AABB) -> float:
	return point.distance_to(point.clamp(bounds.position, bounds.end))

func has_unload_blockers() -> bool:
	for node in index.baselines.keys() + index.removed.keys():
		if is_instance_valid(node) and (node == district or district.is_ancestor_of(node)):
			return true
	for child in district.find_children("*", "", true, false):
		if (child.has_meta(Edit.ADDITION) or child.is_in_group("map_doors")
				or ((child is PartyGuest or child is CharacterBody3D or child.is_in_group("district_active_event"))
					and not owns_actor(child))):
			return true
	for event in world.get_tree().get_nodes_in_group("district_active_event"):
		if (event is Node3D and world.district_registry.district_at(event.global_position) == world.INDUSTRIAL
				and not owns_actor(event)):
			return true
	return false

func owns_actor(node: Node) -> bool:
	return world.district_persistence != null and world.district_persistence.owns_stream_actor(node, district)

func unload() -> void:
	if has_unload_blockers():
		pinned = true
		return
	if world.district_persistence != null:
		if not world.district_persistence.capture_stream_actors(district):
			pinned = true
			return
		world.district_persistence.capture()
	for slot in range(district.frontage_count, district.get_child_count()):
		index.unbind_branch(district.get_child(slot))
	district.unload_parcels()
	phase = Phase.DORMANT
	idle = 0.0

func prepare() -> void:
	if request_pending or ResourceLoader.load_threaded_request(district.PLAN_PATH) == OK:
		request_pending = true
		phase = Phase.PREPARING
	else:
		begin_build()

func advance_preparation(synchronous: bool) -> void:
	var status := ResourceLoader.load_threaded_get_status(district.PLAN_PATH)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if synchronous:
			# Startup descriptions are already available. Never wait for I/O in this frame.
			begin_build()
		return
	request_pending = false
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		plan = ResourceLoader.load_threaded_get(district.PLAN_PATH)
	begin_build()

func release_request() -> void:
	var status := ResourceLoader.load_threaded_get_status(district.PLAN_PATH)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	request_pending = false
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(district.PLAN_PATH)

func begin_build() -> void:
	parcels = plan.parcels if plan != null else district.startup_parcels
	parcel = 0
	phase = Phase.BUILDING

func build_step() -> void:
	if parcel < parcels.size():
		district.build_parcel(parcels[parcel])
		parcel += 1
	else:
		district.build_yards()
		for child in district.get_children():
			index.unbind_branch(child)
		index.index_children(district, index.by_node[district])
		if world.district_persistence != null:
			world.district_persistence.restore_doors(world.INDUSTRIAL)
			world.district_persistence.restore_stream_actors(district)
		plan = null
		parcels = []
		phase = Phase.RESIDENT
	district.set_daylight(world.daylight)
