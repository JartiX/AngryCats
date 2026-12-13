extends CatAbility

const Effects = preload("res://scripts/effects.gd")

@export var small_cat_scene: PackedScene
@export var burst_scene: PackedScene
@export var burst_tint := Color.WHITE
@export var spread_degrees := 18.0
@export var spacing := 8.0
@export var minimum_speed := 280.0


## Выпускает трёх маленьких котов веером
func activate(cat: Cat) -> Array[Cat]:
	var parts: Array[Cat] = []
	var velocity := cat.linear_velocity
	var direction := velocity.normalized() if velocity != Vector2.ZERO else Vector2.RIGHT
	# Разносим котов поперёк полёта, чтобы они сразу были видны отдельно
	var sideways := direction.orthogonal()
	var speed := maxf(minimum_speed, velocity.length())
	var level := cat.get_parent()
	if burst_scene != null:
		Effects.burst(level, burst_scene, global_position, burst_tint)
	for side in range(-1, 2):
		var part := small_cat_scene.instantiate() as Cat
		level.add_child(part)
		part.global_position = global_position + sideways * spacing * side
		part.launch(direction.rotated(deg_to_rad(spread_degrees) * side) * speed)
		parts.append(part)
	return parts
