extends Node2D

const Cat = preload("res://scripts/cat.gd")
const Slingshot = preload("res://scripts/slingshot.gd")
const SETTLE_TIME := 0.75
const DEFEATED_DURATION := 0.8

@onready var slingshot: Slingshot = $Slingshot
@onready var camera: Camera2D = $Camera
@onready var camera_home := camera.global_position

var flying_cat: Cat
var mice_before_shot := 0


func _ready() -> void:
	slingshot.launched.connect(_on_cat_launched)
	slingshot.load_cat()


func _process(_delta: float) -> void:
	var target := camera_home
	if is_instance_valid(flying_cat):
		var focus := flying_cat.global_position + Vector2(160, 140)
		target = Vector2(maxf(camera_home.x, focus.x), minf(camera_home.y, focus.y))
	camera.global_position = target


func _on_cat_launched(projectile: RigidBody2D) -> void:
	flying_cat = projectile as Cat
	mice_before_shot = _remaining_mice()
	flying_cat.stopped.connect(_on_cat_stopped, CONNECT_DEFERRED | CONNECT_ONE_SHOT)


func _on_cat_stopped() -> void:
	if _remaining_mice() >= mice_before_shot:
		await get_tree().create_timer(SETTLE_TIME, false).timeout
		if _remaining_mice() >= mice_before_shot:
			flying_cat.show_defeated()
			await get_tree().create_timer(DEFEATED_DURATION, false).timeout
	flying_cat.queue_free()
	flying_cat = null
	slingshot.load_cat()


func _remaining_mice() -> int:
	var count := 0
	for mouse in get_tree().get_nodes_in_group(&"mice"):
		if is_ancestor_of(mouse) and not mouse.is_queued_for_deletion():
			count += 1
	return count
