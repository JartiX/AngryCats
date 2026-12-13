extends CatAbility

const Effects = preload("res://scripts/effects.gd")
const Sounds = preload("res://scripts/sounds.gd")

@export var damage := 72.0
@export var push := 650.0
@export_flags_2d_physics var cover_mask := 3
@export_range(0.0, 1.0, 0.05) var cover_transmission := 0.25
@export var burst_scene: PackedScene
@export var blast_sound: AudioStream

@onready var blast_area: Area2D = $BlastArea
@onready var blast_shape: CollisionShape2D = $BlastArea/Radius


## Взрывает кота, наносит урон и отталкивает тела поблизости
func activate(cat: Cat) -> Array[Cat]:
	var origin := blast_shape.global_position
	var radius := (blast_shape.shape as CircleShape2D).radius
	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = blast_shape.shape
	query.transform = blast_shape.global_transform
	query.collision_mask = blast_area.collision_mask
	var ray := PhysicsRayQueryParameters2D.new()
	ray.from = origin
	ray.collision_mask = cover_mask
	ray.hit_from_inside = true

	# Считаем укрытие до того, как взрыв успеет разрушить первый блок
	var strengths: Dictionary[RigidBody2D, float] = {}
	for hit in space.intersect_shape(query, 64):
		var body := hit.collider as RigidBody2D
		if body == null or body.is_queued_for_deletion():
			continue
		ray.exclude = [cat.get_rid(), body.get_rid()]
		var strength := _wave_strength(space, ray, body, hit.shape, radius)
		strengths[body] = maxf(strengths.get(body, 0.0), strength)

	for body in strengths:
		var strength: float = strengths[body]
		if strength <= 0.0:
			continue
		var offset := body.global_position - origin
		var direction := (offset.normalized() + Vector2.UP * 0.3).normalized()
		body.apply_central_impulse(direction * push * strength)
		if body.has_method(&"take_damage"):
			body.take_damage(damage * strength, body.global_position)
	if burst_scene != null:
		Effects.burst(cat.get_parent(), burst_scene, origin)
	Sounds.play(cat.get_parent(), blast_sound, origin)
	cat.hide()
	cat.finish_flight(false)
	return []


## Усредняет силу волны по центру и двум краям формы
func _wave_strength(space: PhysicsDirectSpaceState2D, ray: PhysicsRayQueryParameters2D, body: RigidBody2D, shape_index: int, radius: float) -> float:
	var points := PackedVector2Array([body.global_position])
	var shape := body.shape_owner_get_owner(body.shape_find_owner(shape_index)) as CollisionShape2D
	if shape != null:
		var bounds := shape.shape.get_rect()
		var center := shape.to_global(bounds.get_center())
		var side := shape.global_transform.basis_xform_inv((center - ray.from).orthogonal())
		# Точки чуть внутри краёв, чтобы лучи проверяли сам блок
		var local_edge := bounds.size * 0.32 * Vector2(signf(side.x), signf(side.y))
		var edge := shape.global_transform.basis_xform(local_edge)
		points = PackedVector2Array([center - edge, center, center + edge])

	var strength := 0.0
	for point in points:
		var falloff := 1.0 - ray.from.distance_to(point) / radius
		if falloff <= 0.0:
			continue
		ray.to = point
		strength += falloff * (1.0 if space.intersect_ray(ray).is_empty() else cover_transmission)
	return strength / points.size()
