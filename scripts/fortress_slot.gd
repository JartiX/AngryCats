extends Marker2D

@export var rooms: Array[PackedScene]


## Ставит один из подходящих вариантов комнаты
func _ready() -> void:
	var choices := rooms.filter(func(room: PackedScene) -> bool: return room != null)
	if not choices.is_empty():
		add_child(choices.pick_random().instantiate())
