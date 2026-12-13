extends RefCounted

const LAUNCH = preload("res://scenes/effects/launch.tscn")
const FRAGMENTS = preload("res://scenes/effects/fragments.tscn")
const CRACK = preload("res://scenes/effects/crack.tscn")
const PUFF = preload("res://scenes/effects/puff.tscn")
const MOUSE_POP = preload("res://scenes/effects/mouse_pop.tscn")


## Ставит эффект в нужную точку и запускает все слои частиц
static func burst(parent: Node, preset: PackedScene, at: Vector2, tint := Color.WHITE) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or parent.is_queued_for_deletion():
		return
	var effect := preset.instantiate() as CPUParticles2D
	effect.top_level = true
	effect.position = at
	effect.modulate = tint
	effect.finished.connect(effect.queue_free)
	parent.add_child(effect)
	effect.restart()
	for emitter in effect.find_children("*", "CPUParticles2D", true, false):
		(emitter as CPUParticles2D).restart()
