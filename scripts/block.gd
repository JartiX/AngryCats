extends RigidBody2D

const MIN_IMPACT_SPEED := 150.0
const DAMAGE_FACTOR := 0.1

@export_range(1.0, 1000.0, 1.0, "or_greater") var hit_points := 85.0
@export var cracked_texture: Texture2D

var previous_velocity := Vector2.ZERO
var previous_angular_velocity := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var remaining_hit_points := hit_points


func _physics_process(_delta: float) -> void:
	previous_velocity = linear_velocity
	previous_angular_velocity = angular_velocity


func get_impact_velocity(contact_position: Vector2) -> Vector2:
	var offset := contact_position - global_position
	return previous_velocity + Vector2(-offset.y, offset.x) * previous_angular_velocity


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var impact_speed := 0.0
	for contact in state.get_contact_count():
		# Скорости предыдущего шага не включают коррекцию контактов движком.
		var own_velocity := get_impact_velocity(state.get_contact_local_position(contact))
		var other_velocity := state.get_contact_collider_velocity_at_position(contact)
		var other_body := state.get_contact_collider_object(contact) as RigidBody2D
		if other_body != null and other_body.has_method(&"get_impact_velocity"):
			other_velocity = other_body.get_impact_velocity(state.get_contact_collider_position(contact))

		var normal := state.get_contact_local_normal(contact)
		var closing_speed := (other_velocity - own_velocity).dot(normal)
		if other_body != null and not other_body.freeze:
			closing_speed *= other_body.mass / (mass + other_body.mass)
		impact_speed = maxf(impact_speed, closing_speed)

	if impact_speed <= MIN_IMPACT_SPEED:
		return

	remaining_hit_points -= (impact_speed - MIN_IMPACT_SPEED) * DAMAGE_FACTOR
	if remaining_hit_points <= 0.0:
		queue_free()
	elif remaining_hit_points <= hit_points * 0.5 and cracked_texture != null:
		sprite.texture = cracked_texture
