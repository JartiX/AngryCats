extends RigidBody2D

signal stopped

const STOP_SPEED := 20.0
const MAX_FLY_TIME := 8.0

var last_velocity := Vector2.ZERO
var flying := false
var fly_time := 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	freeze = true  # до выстрела кот лежит в рогатке


func launch(velocity: Vector2) -> void:
	sprite.stop()
	freeze = false
	flying = true
	apply_central_impulse(velocity * mass)


func get_impact_velocity(_contact_position: Vector2) -> Vector2:
	return last_velocity


func _physics_process(delta: float) -> void:
	last_velocity = linear_velocity
	if not flying:
		return
	fly_time += delta
	var resting := fly_time > 1.0 and linear_velocity.length() < STOP_SPEED
	var out := position.y > 1000 or position.x < -200 or position.x > 2800
	if resting or out or fly_time > MAX_FLY_TIME:
		flying = false
		freeze = true
		collision_layer = 0
		collision_mask = 0
		stopped.emit()


func show_defeated() -> void:
	rotation = 0.0
	sprite.play(&"defeated")
