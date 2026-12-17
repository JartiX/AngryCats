extends RigidBody2D

signal defeated

const Effects = preload("res://scripts/effects.gd")
const PUFF_COLOR := Color8(247, 215, 227, 213)
const MIN_IMPACT_SPEED := 140.0
const DAMAGE_FACTOR := 0.1

@export_range(1.0, 100.0, 1.0, "or_greater") var hit_points := 25.0

var previous_velocity := Vector2.ZERO

@onready var remaining_hit_points := hit_points
@onready var impact_sound: AudioStreamPlayer2D = $ImpactSound


## Запоминает скорость мыши для расчёта следующего удара
func _physics_process(_delta: float) -> void:
	previous_velocity = linear_velocity


## Считает урон от самого сильного столкновения за шаг физики
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if is_queued_for_deletion():
		return
	var strongest_impact := 0.0
	for contact in state.get_contact_count():
		var other := state.get_contact_collider_object(contact) as RigidBody2D
		var other_velocity := state.get_contact_collider_velocity_at_position(contact)
		if other != null and other.has_method(&"get_impact_velocity"):
			other_velocity = other.get_impact_velocity(state.get_contact_collider_position(contact))
		# Скорость до столкновения отделяет удар от коррекции контакта с полом
		var speed := (other_velocity - previous_velocity).dot(state.get_contact_local_normal(contact))
		if other != null and not other.freeze:
			# Импульс помогает учесть удар, если тело уже затормозило об мышь
			var impulse := state.get_contact_impulse(contact).length()
			speed = maxf(speed * other.mass, impulse) / (mass + other.mass)
		strongest_impact = maxf(strongest_impact, speed)
	if strongest_impact > MIN_IMPACT_SPEED:
		take_damage((strongest_impact - MIN_IMPACT_SPEED) * DAMAGE_FACTOR, global_position)


## Снимает здоровье и запускает звук удара или эффект гибели
func take_damage(amount: float, _impact_position: Vector2) -> void:
	if is_queued_for_deletion():
		return
	remaining_hit_points -= amount
	if remaining_hit_points <= 0.0:
		Effects.burst.call_deferred(get_parent(), Effects.MOUSE_POP, global_position, PUFF_COLOR)
		queue_free()
		defeated.emit()
	elif not impact_sound.playing:
		impact_sound.play()
