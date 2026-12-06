extends Node3D

const TRAVEL := .76
var opened := false
var motion: Tween

func set_open(value: bool) -> void:
	if opened == value:
		return
	opened = value
	if is_instance_valid(motion):
		motion.kill()
	var target := -TRAVEL if opened else 0.0
	var duration := .42 * absf(target - $Leaf.position.x) / TRAVEL
	motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property($Leaf,"position:x",target,duration)
