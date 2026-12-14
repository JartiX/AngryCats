class_name Cat
extends RigidBody2D

signal flight_finished

const Effects = preload("res://scripts/effects.gd")
const Sounds = preload("res://scripts/sounds.gd")
const LANDING_DUST_SPEED := 155.0
const DUST_COLOR := Color8(237, 207, 151)
const STOP_SPEED := 20.0
const SLOW_ROLL_SPEED := 190.0
const IDLE_ROLL_TIME := 0.65
const MAX_FLY_TIME := 8.0
const GROUND_LAYER := 1
const RESTING_CAT_LAYER := 5
const MIN_WIND_SPEED := 185.0
const FULL_WIND_SPEED := 1000.0
const WIND_SILENCE := -55.0

@export var ability: CatAbility
@export var landing_sound: AudioStream
@export var pop_sound: AudioStream
@export var pop_effect: PackedScene
@export var pop_tint := Color.WHITE

var last_velocity := Vector2.ZERO
var flying := false
var fly_time := 0.0
var idle_roll_time := 0.0
var has_contact := false
var ability_used := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collider: CollisionShape2D = $CollisionShape2D
@onready var flight_sound: AudioStreamPlayer2D = $FlightSound
@onready var flight_volume := flight_sound.volume_db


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


## Поднимает пыль и проигрывает удар при сильном приземлении
func _on_body_entered(body: Node) -> void:
	var surface := body as CollisionObject2D
	if not flying or last_velocity.y < LANDING_DUST_SPEED or surface == null:
		return
	if surface.get_collision_layer_value(GROUND_LAYER):
		var contact := global_position + Vector2.DOWN * (collider.shape as CircleShape2D).radius
		Effects.burst.call_deferred(get_parent(), Effects.PUFF, contact, DUST_COLOR)
		Sounds.play.call_deferred(get_parent(), landing_sound, contact)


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


## Следит за тем, когда пора завершить полёт
func _physics_process(delta: float) -> void:
	last_velocity = linear_velocity
	if not flying:
		return
	_update_flight_sound(delta)
	fly_time += delta
	var resting := fly_time > 1.0 and has_contact and linear_velocity.length() < STOP_SPEED
	var idle_roll := idle_roll_time >= IDLE_ROLL_TIME
	if resting or idle_roll or fly_time > MAX_FLY_TIME:
		finish_flight()


## Усиливает шум ветра на скорости и гасит его при касании
func _update_flight_sound(delta: float) -> void:
	var target := WIND_SILENCE
	var speed := linear_velocity.length()
	if not has_contact and speed > MIN_WIND_SPEED:
		var strength := clampf(inverse_lerp(MIN_WIND_SPEED, FULL_WIND_SPEED, speed), 0.0, 1.0)
		target = lerpf(flight_volume - 16.0, flight_volume, strength)
		if not flight_sound.playing:
			flight_sound.volume_db = target - 10.0
			flight_sound.play()
	if flight_sound.playing:
		flight_sound.volume_db = move_toward(flight_sound.volume_db, target, 140.0 * delta)
		if flight_sound.volume_db == WIND_SILENCE:
			flight_sound.stop()


## Завершает полёт для уровня и сохраняет движение кота
func finish_flight() -> void:
	if not flying:
		return
	flying = false
	flight_sound.stop()
	if visible:
		# Маленькие коты видят этот слой у тех, чей полёт закончился
		set_collision_layer_value(RESTING_CAT_LAYER, true)
	flight_finished.emit()


## Скрывает кота и отключает его столкновения после способности
func hide_from_play() -> void:
	hide()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	finish_flight()


## Показывает кадр поражения в текущей позе кота
func show_defeated() -> void:
	sprite.play(&"defeated")


## Показывает облачко и убирает кота с уровня
func disappear(with_pop := true) -> void:
	if visible:
		if pop_effect != null:
			Effects.burst(get_parent(), pop_effect, global_position, pop_tint)
		if with_pop:
			Sounds.play(get_parent(), pop_sound, global_position)
	queue_free()
