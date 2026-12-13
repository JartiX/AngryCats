extends RigidBody2D

const Effects = preload("res://scripts/effects.gd")
const DEFAULT_FRAGMENT_COLOR := Color8(217, 153, 99)
const MIN_IMPACT_SPEED := 150.0
const DAMAGE_FACTOR := 0.1

@export_range(1.0, 1000.0, 1.0, "or_greater") var hit_points := 85.0
@export var cracked_texture: Texture2D

var previous_velocity := Vector2.ZERO
var previous_angular_velocity := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var remaining_hit_points := hit_points
@onready var fragment_color: Color = (
	physics_material_override.get_meta(&"fragment_color", DEFAULT_FRAGMENT_COLOR)
	if physics_material_override != null else DEFAULT_FRAGMENT_COLOR
)


## Запоминает скорость и вращение блока для расчёта ударов
func _physics_process(_delta: float) -> void:
	previous_velocity = linear_velocity
	previous_angular_velocity = angular_velocity


## Возвращает скорость точки удара с учётом вращения блока
func get_impact_velocity(contact_position: Vector2) -> Vector2:
	var offset := contact_position - global_position
	return previous_velocity + Vector2(-offset.y, offset.x) * previous_angular_velocity


## Ищет самый сильный удар на текущем шаге физики
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if is_queued_for_deletion():
		return
	var impact_speed := 0.0
	var impact_position := global_position
	for contact in state.get_contact_count():
		# Берём скорости до того, как движок скорректировал столкновение
		var own_velocity := get_impact_velocity(state.get_contact_local_position(contact))
		var other_velocity := state.get_contact_collider_velocity_at_position(contact)
		var other_body := state.get_contact_collider_object(contact) as RigidBody2D
		if other_body != null and other_body.has_method(&"get_impact_velocity"):
			other_velocity = other_body.get_impact_velocity(state.get_contact_collider_position(contact))

		# Учитываем только движение навстречу друг другу вдоль нормали
		var normal := state.get_contact_local_normal(contact)
		var closing_speed := (other_velocity - own_velocity).dot(normal)
		if other_body != null and not other_body.freeze:
			closing_speed *= other_body.mass / (mass + other_body.mass)
		if closing_speed > impact_speed:
			impact_speed = closing_speed
			impact_position = state.get_contact_local_position(contact)

	if impact_speed <= MIN_IMPACT_SPEED:
		return

	take_damage((impact_speed - MIN_IMPACT_SPEED) * DAMAGE_FACTOR, impact_position)


## Снимает прочность блока, показывает трещину или разрушает его
func take_damage(amount: float, impact_position: Vector2) -> void:
	if is_queued_for_deletion():
		return
	remaining_hit_points -= amount
	if remaining_hit_points <= 0.0:
		var burst_position := impact_position.lerp(global_position, 0.5)
		Effects.burst.call_deferred(get_parent(), Effects.FRAGMENTS, burst_position, fragment_color)
		queue_free()
	elif remaining_hit_points <= hit_points * 0.5 and cracked_texture != null and sprite.texture != cracked_texture:
		sprite.texture = cracked_texture
		Effects.burst.call_deferred(get_parent(), Effects.CRACK, impact_position, fragment_color)
