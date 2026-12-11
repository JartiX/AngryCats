extends Node2D

const Cat = preload("res://scripts/cat.gd")
const Slingshot = preload("res://scripts/slingshot.gd")

@onready var slingshot: Slingshot = $Slingshot
@onready var camera: Camera2D = $Camera
@onready var camera_home := camera.global_position

var flying_cat: RigidBody2D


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
	flying_cat = projectile
	var cat := projectile as Cat
	cat.stopped.connect(slingshot.load_cat, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
