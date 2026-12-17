extends Node2D

signal launched(cat: Cat)

const Effects = preload("res://scripts/effects.gd")
const GRAB_RADIUS := 60.0

@export var cat_scenes: Array[PackedScene]
@export_range(1.0, 60.0, 1.0) var minimum_pull := 28.0
## Максимальное натяжение в пикселях мира
@export_range(1.0, 400.0, 1.0, "or_greater") var maximum_pull := 120.0
## Множитель натяжения для скорости выстрела
@export_range(0.1, 50.0, 0.1, "or_greater") var launch_power := 10.5
@export var hop_duration := 0.32
@export var hop_height := 48.0

var cat: Cat
var waiting_cats: Array[Cat] = []
var dragging := false
var hopping := false
var reserve: Array[PackedScene] = []
var next_cat_index := 0
var _input_locked := true

@onready var pouch: Marker2D = $Pouch
@onready var band_sound: AudioStreamPlayer2D = $Pouch/BandSound
@onready var release_sound: AudioStreamPlayer = $Pouch/ReleaseSound
@onready var band_back: Line2D = $BandBack
@onready var band_front: Line2D = $BandFront
@onready var aim: Node2D = $Aim
@onready var queue_spots: Node2D = $QueueSpots
@onready var staged_cats: Node2D = $StagedCats


## Добавляет новых котов в конец очереди
func add_cats(amount: int) -> bool:
	var lineup := cat_scenes.filter(func(scene: PackedScene) -> bool: return scene != null)
	if lineup.is_empty():
		push_error("Добавь хотя бы одного кота в список Cat Scenes у рогатки")
		return false
	for _index in amount:
		reserve.append(lineup[next_cat_index])
		next_cat_index = (next_cat_index + 1) % lineup.size()
	if cat == null and not reserve.is_empty():
		cat = _take_cat(pouch.global_position)
	_fill_queue()
	return true


## Считает котов в рогатке, в очереди и в запасе
func cats_left() -> int:
	return reserve.size() + waiting_cats.size() + int(cat != null)


## Открывает следующий ход
func open_next_turn() -> void:
	_input_locked = false


## Блокирует броски до следующего хода
func lock_input() -> void:
	cancel_drag()
	_input_locked = true


## Возвращает кота в чашу после отмены прицеливания
func cancel_drag() -> void:
	if cat == null or hopping or _input_locked:
		return
	dragging = false
	band_sound.stop()
	cat.global_position = pouch.global_position
	band_back.set_point_position(1, pouch.position)
	band_front.set_point_position(1, pouch.position)
	aim.hide()


## Начинает прицеливание при нажатии рядом с рогаткой
func _unhandled_input(event: InputEvent) -> void:
	if cat == null or _input_locked or hopping:
		return
	if not event is InputEventMouseButton or not event.is_action_pressed(&"aim_shot"):
		return
	var pointer: Vector2 = get_canvas_transform().affine_inverse() * event.position
	if pointer.distance_to(pouch.global_position) < GRAB_RADIUS:
		dragging = true
		band_sound.play()


## Следит за курсором до отпускания кнопки
func _input(event: InputEvent) -> void:
	if not dragging:
		return
	if event is InputEventMouseMotion:
		_drag_cat(event.position)
	elif event is InputEventMouseButton and event.is_action_released(&"aim_shot"):
		_drag_cat(event.position)
		shoot()
		get_viewport().set_input_as_handled()


## Двигает кота за курсором с учётом камеры
func _drag_cat(screen_position: Vector2) -> void:
	var pointer := get_canvas_transform().affine_inverse() * screen_position
	var pull := (pointer - pouch.global_position).limit_length(maximum_pull)
	cat.global_position = pouch.global_position + pull


## Обновляет резинки и прицел
func _process(_delta: float) -> void:
	var end := to_local(cat.global_position) if cat else pouch.position
	band_back.set_point_position(1, end)
	band_front.set_point_position(1, end)
	update_aim()


## Выпускает кота и подаёт следующего из очереди
func shoot() -> void:
	if cat == null or _input_locked or hopping:
		return
	var velocity := launch_velocity()
	if velocity == Vector2.ZERO:
		cancel_drag()
		return
	dragging = false
	_input_locked = true
	var projectile := cat
	band_sound.stop()
	release_sound.play()
	Effects.burst(get_parent(), Effects.LAUNCH, pouch.global_position)
	cat = null
	projectile.reparent(get_parent())
	projectile.launch(velocity)
	launched.emit(projectile)
	_hop_next()


## Пересаживает ближайшего кота с земли в рогатку
func _hop_next() -> void:
	if waiting_cats.is_empty():
		if not reserve.is_empty():
			cat = _take_cat(pouch.global_position)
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
	_fill_queue()
	hopping = false


## Заполняет свободные места рядом с рогаткой
func _fill_queue() -> void:
	while not reserve.is_empty() and waiting_cats.size() < queue_spots.get_child_count():
		waiting_cats.append(_take_cat(_slot_position(waiting_cats.size())))


## Переносит первого кота из запаса в сцену
func _take_cat(location: Vector2) -> Cat:
	var next := reserve.pop_front().instantiate() as Cat
	staged_cats.add_child(next)
	next.global_position = location
	return next


## Возвращает координаты места в очереди
func _slot_position(index: int) -> Vector2:
	return (queue_spots.get_child(index) as Marker2D).global_position


## Считает скорость выстрела по тому, как сильно натянули резинку
func launch_velocity() -> Vector2:
	var pull := pouch.global_position - cat.global_position
	return pull * launch_power if pull.length() > minimum_pull else Vector2.ZERO


## Показывает точки будущего полёта с учётом гравитации
func update_aim() -> void:
	var v := launch_velocity() if dragging else Vector2.ZERO
	aim.visible = v != Vector2.ZERO
	if not aim.visible:
		return
	var g := Vector2(0, ProjectSettings.get_setting("physics/2d/default_gravity"))
	for i in aim.get_child_count():
		var t := 0.08 * (i + 1)
		# Последний член формулы учитывает падение под действием гравитации
		aim.get_child(i).global_position = cat.global_position + v * t + g * t * t / 2
