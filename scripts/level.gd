extends Node2D

const Cat = preload("res://scripts/cat.gd")
const Slingshot = preload("res://scripts/slingshot.gd")

@onready var slingshot: Slingshot = $Slingshot


func _ready() -> void:
	slingshot.launched.connect(_on_cat_launched)
	slingshot.load_cat()


func _on_cat_launched(projectile: RigidBody2D) -> void:
	var cat := projectile as Cat
	cat.stopped.connect(slingshot.load_cat, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
