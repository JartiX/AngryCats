extends RefCounted

const ONE_SHOT = preload("res://scenes/audio/one_shot.tscn")


## Проигрывает звук в мире и удаляет источник после воспроизведения
static func play(parent: Node, stream: AudioStream, at: Vector2) -> void:
	if stream == null or not is_instance_valid(parent) or not parent.is_inside_tree() or parent.is_queued_for_deletion():
		return
	var voice := ONE_SHOT.instantiate() as AudioStreamPlayer2D
	voice.top_level = true
	voice.position = at
	voice.stream = stream
	voice.finished.connect(voice.queue_free)
	parent.add_child(voice)
