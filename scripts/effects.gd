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
	var emitters := effect.find_children("*", "CPUParticles2D", true, false)
	emitters.push_front(effect)
	var pending := emitters.filter(func(emitter: CPUParticles2D) -> bool: return emitter.one_shot)
	if pending.is_empty():
		push_error("Для всплеска нужен хотя бы один одноразовый эмиттер")
		effect.free()
		return
	for emitter in pending:
		emitter.finished.connect(_on_emitter_finished.bind(effect, emitter, pending), CONNECT_ONE_SHOT)
	effect.top_level = true
	effect.position = at
	effect.modulate = tint
	parent.add_child(effect)
	for emitter in emitters:
		emitter.restart()


## Убирает всплеск, когда закончились все одноразовые эмиттеры
static func _on_emitter_finished(effect: CPUParticles2D, emitter: CPUParticles2D, pending: Array[Node]) -> void:
	pending.erase(emitter)
	if pending.is_empty():
		effect.queue_free()
