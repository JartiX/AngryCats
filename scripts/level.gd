extends Node2D

const Slingshot = preload("res://scripts/slingshot.gd")
const SETTLE_CHECK_INTERVAL := 0.1
const SETTLE_QUIET_TIME := 0.3
const SETTLE_SPEED := 24.0
const SETTLE_ANGULAR_SPEED := 0.35
const DEFEATED_DURATION := 0.8

@export var flight_bounds := Rect2(-200, -1200, 3000, 2200)
@export_range(0.3, 10.0, 0.1) var settle_timeout := 2.5

@onready var slingshot: Slingshot = $Slingshot
@onready var camera: Camera2D = $Camera
@onready var camera_home := camera.global_position

var projectiles: Array[Cat] = []
var mice_before_shot := 0
var resolving_shot := false


## Подключает сигнал рогатки и готовит первую очередь
func _ready() -> void:
	slingshot.launched.connect(_on_cat_launched)
	slingshot.open_next_turn()


## Ведёт камеру за котами и возвращает её к рогатке после броска
func _process(_delta: float) -> void:
	var target := camera_home
	if not projectiles.is_empty():
		var center := Vector2.ZERO
		for cat in projectiles:
			center += cat.global_position
		var focus := center / projectiles.size() + Vector2(160, 140)
		target = Vector2(maxf(camera_home.x, focus.x), minf(camera_home.y, focus.y))
	camera.global_position = target


## Проверяет границы полёта и обрабатывает нажатие пробела
func _physics_process(_delta: float) -> void:
	for cat in projectiles:
		if cat.flying and not flight_bounds.has_point(to_local(cat.global_position)):
			cat.finish_flight()
	if projectiles.size() != 1 or not Input.is_action_just_pressed(&"cat_ability"):
		return
	var cat := projectiles[0]
	var split_cats := cat.use_ability()
	if not split_cats.is_empty():
		# После разделения уровень следит за маленькими котами
		projectiles.clear()
		cat.queue_free()
		for split_cat in split_cats:
			_track_projectile(split_cat)


## Запоминает число мышей на момент выстрела
func _on_cat_launched(projectile: Cat) -> void:
	mice_before_shot = _remaining_mice()
	_track_projectile(projectile)


## Добавляет кота к броску и подписывается на завершение полёта
func _track_projectile(cat: Cat) -> void:
	projectiles.append(cat)
	cat.flight_finished.connect(_on_cat_flight_finished, CONNECT_DEFERRED | CONNECT_ONE_SHOT)


## Подводит итог, когда закончился полёт всех котов
func _on_cat_flight_finished() -> void:
	# Каждый маленький кот присылает свой сигнал завершения полёта
	if resolving_shot or projectiles.is_empty():
		return
	for cat in projectiles:
		if cat.flying:
			return
	resolving_shot = true
	if await _is_defeated():
		var showed_defeated := false
		for cat in projectiles:
			if cat.visible:
				cat.show_defeated()
				showed_defeated = true
		if showed_defeated:
			await get_tree().create_timer(DEFEATED_DURATION, false).timeout
	# Три маленьких кота исчезают вместе, достаточно одного хлопка
	for index in projectiles.size():
		projectiles[index].disappear(index == 0)
	projectiles.clear()
	resolving_shot = false
	slingshot.open_next_turn()


## Ждёт, пока погибнет мышь или всё уляжется
func _is_defeated() -> bool:
	var quiet_time := 0.0
	for _step in ceili(settle_timeout / SETTLE_CHECK_INTERVAL):
		if _remaining_mice() < mice_before_shot:
			return false
		await get_tree().create_timer(SETTLE_CHECK_INTERVAL, false, true).timeout
		# Короткая пауза между ударами ещё не значит, что всё улеглось
		quiet_time = 0.0 if _has_moving_bodies() else quiet_time + SETTLE_CHECK_INTERVAL
		if quiet_time >= SETTLE_QUIET_TIME:
			return _remaining_mice() >= mice_before_shot
	# Если время вышло и движение продолжается, пропускаем кадр поражения
	return false


## Проверяет, осталось ли движение, которое может изменить итог броска
func _has_moving_bodies() -> bool:
	for cat in projectiles:
		if cat.visible and cat.linear_velocity.length() > Cat.SLOW_ROLL_SPEED:
			return true
	for node in get_tree().get_nodes_in_group(&"settle_after_shot"):
		var body := node as RigidBody2D
		if body == null or not is_ancestor_of(body) or body.is_queued_for_deletion() or body.freeze or body.sleeping:
			continue
		if body.linear_velocity.length() > SETTLE_SPEED or absf(body.angular_velocity) > SETTLE_ANGULAR_SPEED:
			return true
	return false


## Считает живых мышей на текущем уровне
func _remaining_mice() -> int:
	var count := 0
	for mouse in get_tree().get_nodes_in_group(&"mice"):
		if is_ancestor_of(mouse) and not mouse.is_queued_for_deletion():
			count += 1
	return count
