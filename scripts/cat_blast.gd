extends CatAbility

const Effects = preload("res://scripts/effects.gd")

@export var damage := 72.0
@export var push := 650.0
@export var burst_scene: PackedScene

@onready var blast_area: Area2D = $BlastArea
@onready var blast_shape: CollisionShape2D = $BlastArea/Radius


## Взрывает кота, наносит урон и отталкивает тела поблизости
func activate(cat: Cat) -> Array[Cat]:
	var origin := global_position
	var radius := (blast_shape.shape as CircleShape2D).radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = blast_shape.shape
	query.transform = blast_shape.global_transform
	query.collision_mask = blast_area.collision_mask
	# Тело с несколькими формами может встретиться в результатах несколько раз
	var affected: Array[RigidBody2D] = []
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var body := hit.collider as RigidBody2D
		if body == null or body.is_queued_for_deletion() or affected.has(body):
			continue
		affected.append(body)
		var offset := body.global_position - origin
		var strength := 1.0 - clampf(offset.length() / radius, 0.0, 1.0)
		if strength <= 0.0:
			continue
		var direction := (offset.normalized() + Vector2.UP * 0.3).normalized()
		body.apply_central_impulse(direction * push * strength)
		if body.has_method(&"take_damage"):
			body.take_damage(damage * strength, body.global_position)
	if burst_scene != null:
		Effects.burst(cat.get_parent(), burst_scene, origin)
	cat.hide()
	cat.finish_flight()
	return []
