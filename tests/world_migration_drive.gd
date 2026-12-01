extends SceneTree

## Solo vehicle route across the existing Skyline/residential district seam.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://home.tscn")
	await scene_changed
	var home := current_scene
	var world = home.night_world
	var delivery = world.delivery
	if delivery == null:
		fail("delivery missing")
		return
	var truck: CharacterBody3D = delivery.truck
	truck.global_transform = Transform3D(Basis(Vector3.UP, PI), world.street.to_global(Vector3(-55.3, .05, -54)))
	home.modal = false
	delivery.driving = true
	delivery.speed = 0.0
	Input.action_press("move_forward")
	for frame in range(150):
		await physics_frame
		home.modal = false
	Input.action_release("move_forward")
	delivery.driving = false
	var local: Vector3 = world.street.to_local(truck.global_position)
	var district: StringName = world.district_registry.district_at(truck.global_position)
	print("WORLD_DRIVE x=%.2f y=%.2f z=%.2f district=%s" % [local.x, local.y, local.z, String(district)])
	if local.z >= -60.0 or absf(local.x + 55.3) > 1.5 or district != &"residential_north":
		fail("pickup did not cross existing road seam")
		return
	quit(0)

func fail(reason: String) -> void:
	push_error("WORLD_DRIVE " + reason)
	quit(1)
