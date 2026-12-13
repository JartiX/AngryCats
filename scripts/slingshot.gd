extends Node2D

signal launched(cat: Cat)

const Effects = preload("res://scripts/effects.gd")
const MAX_PULL := 120.0
const POWER := 10.5  # скорость вылета (px/sec)
const GRAB_RADIUS := 60.0
const DOTS := 12

@export var cat_scenes: Array[PackedScene]
@export var hop_duration := 0.32
@export var hop_height := 48.0

var cat: Cat
var waiting_cats: Array[Cat] = []
var dragging := false
var shot_in_progress := false
var hopping := false

@onready var pouch: Marker2D = $Pouch
@onready var band_sound: AudioStreamPlayer2D = $Pouch/BandSound
@onready var release_sound: AudioStreamPlayer = $Pouch/ReleaseSound
@onready var band_back: Line2D = $BandBack
@onready var band_front: Line2D = $BandFront
@onready var aim: Node2D = $Aim
@onready var queue_spots: Node2D = $QueueSpots


## Создаёт точки подсказки траектории
func _ready() -> void:
	for i in DOTS:
		var dot := Sprite2D.new()
		dot.texture = preload("res://art/game/dot.png")
		aim.add_child(dot)


## Открывает следующий ход и пополняет пустую очередь
func open_next_turn() -> void:
	if cat == null:
		for index in mini(cat_scenes.size(), queue_spots.get_child_count() + 1):
			var next := cat_scenes[index].instantiate() as Cat
			get_parent().add_child(next)
			if index == 0:
				cat = next
				cat.global_position = pouch.global_position
			else:
				waiting_cats.append(next)
				next.global_position = _slot_position(index - 1)
	shot_in_progress = false


## Натягивает рогатку по нажатию и стреляет при отпускании кнопки
func _unhandled_input(event: InputEvent) -> void:
	if cat == null or shot_in_progress or hopping:
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed and get_global_mouse_position().distance_to(pouch.global_position) < GRAB_RADIUS:
		dragging = true
		band_sound.play()
	elif not event.pressed and dragging:
		dragging = false
		shoot()


## Двигает кота за курсором и обновляет резинки и прицел
func _process(_delta: float) -> void:
	if dragging:
		var pull := (get_global_mouse_position() - pouch.global_position).limit_length(MAX_PULL)
		cat.global_position = pouch.global_position + pull
	var end := to_local(cat.global_position) if cat else pouch.position
	band_back.set_point_position(1, end)
	band_front.set_point_position(1, end)
	update_aim()


## Выпускает кота и подаёт следующего из очереди
func shoot() -> void:
	if cat == null or shot_in_progress or hopping:
		return
	shot_in_progress = true
	var projectile := cat
	var velocity := launch_velocity()
	band_sound.stop()
	if velocity != Vector2.ZERO:
		release_sound.play()
		Effects.burst(get_parent(), Effects.LAUNCH, pouch.global_position)
	cat = null
	projectile.launch(velocity)
	launched.emit(projectile)
	_hop_next()


## Пересаживает ближайшего кота с земли в рогатку
func _hop_next() -> void:
	if waiting_cats.is_empty():
		return
	cat = waiting_cats.pop_front()
	hopping = true
	var start := cat.global_position
	var finish := pouch.global_position
	var apex := Vector2(lerpf(start.x, finish.x, 0.55), finish.y - hop_height)
	var hop := create_tween().set_trans(Tween.TRANS_QUAD)
	hop.tween_property(cat, "global_position", apex, hop_duration * 0.55).set_ease(Tween.EASE_OUT)
	# Остальные сдвигаются на одно место, пока первый поднимается
	for index in waiting_cats.size():
		hop.parallel().tween_property(waiting_cats[index], "global_position", _slot_position(index), hop_duration * 0.55)
	hop.tween_property(cat, "global_position", finish, hop_duration * 0.45).set_ease(Tween.EASE_IN)
	await hop.finished
	hopping = false


## Возвращает координаты места в очереди
func _slot_position(index: int) -> Vector2:
	return (queue_spots.get_child(index) as Marker2D).global_position


## Считает скорость выстрела по тому, как сильно натянули резинку
func launch_velocity() -> Vector2:
	return (pouch.global_position - cat.global_position) * POWER


## Показывает точки будущего полёта с учётом гравитации
func update_aim() -> void:
	aim.visible = dragging
	if not dragging:
		return
	var v := launch_velocity()
	var g := Vector2(0, ProjectSettings.get_setting("physics/2d/default_gravity"))
	for i in DOTS:
		var t := 0.08 * (i + 1)
		# Последний член формулы учитывает падение под действием гравитации
		aim.get_child(i).global_position = cat.global_position + v * t + g * t * t / 2
