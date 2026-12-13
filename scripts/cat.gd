class_name Cat
extends RigidBody2D

signal stopped

const Effects = preload("res://scripts/effects.gd")
const LANDING_DUST_SPEED := 155.0
const DUST_COLOR := Color8(237, 207, 151)
const STOP_SPEED := 20.0
const SLOW_ROLL_SPEED := 190.0
const IDLE_ROLL_TIME := 0.65
const MAX_FLY_TIME := 8.0
const GROUND_LAYER := 1

@export var ability: CatAbility

var last_velocity := Vector2.ZERO
var flying := false
var fly_time := 0.0
var idle_roll_time := 0.0
var has_contact := false
var ability_used := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collider: CollisionShape2D = $CollisionShape2D


## Включает физику и выпускает кота с заданной скоростью
func launch(velocity: Vector2) -> void:
	sprite.stop()
	collider.disabled = false
	freeze = false
	flying = true
	apply_central_impulse(velocity * mass)


## Даёт применить способность один раз за бросок
func use_ability() -> Array[Cat]:
	if not flying or ability_used or ability == null:
		return []
	ability_used = true
	return ability.activate(self)


## Возвращает скорость кота до обработки столкновения
func get_impact_velocity(_contact_position: Vector2) -> Vector2:
	return last_velocity


## Поднимает пыль при сильном приземлении
func _on_body_entered(body: Node) -> void:
	var surface := body as CollisionObject2D
	if not flying or last_velocity.y < LANDING_DUST_SPEED or surface == null:
		return
	if surface.get_collision_layer_value(GROUND_LAYER):
		var contact := global_position + Vector2.DOWN * (collider.shape as CircleShape2D).radius
		Effects.burst.call_deferred(get_parent(), Effects.PUFF, contact, DUST_COLOR)


## Запоминает контакты и считает время медленного качения
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if not flying:
		return
	has_contact = state.get_contact_count() > 0
	idle_roll_time = idle_roll_time + state.step if _is_slow_ground_roll(state) else 0.0


## Проверяет, что кот медленно катится только по земле
func _is_slow_ground_roll(state: PhysicsDirectBodyState2D) -> bool:
	if state.linear_velocity.length() > SLOW_ROLL_SPEED:
		return false
	var supported := false
	for contact in state.get_contact_count():
		var body := state.get_contact_collider_object(contact) as CollisionObject2D
		if body == null or not body.get_collision_layer_value(GROUND_LAYER):
			return false
		# Нормаль вверх означает, что земля поддерживает кота снизу
		if state.get_contact_local_normal(contact).dot(Vector2.UP) > 0.65:
			supported = true
	return supported


## Следит за остановкой кота и лимитом полёта
func _physics_process(delta: float) -> void:
	last_velocity = linear_velocity
	if not flying:
		return
	fly_time += delta
	var resting := fly_time > 1.0 and has_contact and linear_velocity.length() < STOP_SPEED
	var idle_roll := idle_roll_time >= IDLE_ROLL_TIME
	if resting or idle_roll or fly_time > MAX_FLY_TIME:
		finish_flight()


## Останавливает тело и сообщает уровню, что полёт закончился
func finish_flight() -> void:
	flying = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	stopped.emit()


## Показывает кадр поражения в текущей позе кота
func show_defeated() -> void:
	sprite.play(&"defeated")
