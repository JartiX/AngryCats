extends Node2D

signal progress_changed(mice_left: int, mouse_total: int)
signal round_cleared(mice_cleared: int, cats_left: int)
signal round_lost

const Slingshot = preload("res://scripts/slingshot.gd")
const Building = preload("res://scripts/building.gd")
const SETTLE_QUIET_TIME := 0.3
const SETTLE_SPEED := 24.0
const SETTLE_ANGULAR_SPEED := 0.35

@export var flight_bounds := Rect2(-200, -1200, 3000, 2200)
## Смещение камеры относительно летящего кота
@export var flight_camera_offset := Vector2(160, 140)
@export_range(0.3, 10.0, 0.1) var settle_timeout := 2.5
@export_range(1, 15) var starting_cats := 3
@export_range(0, 5) var cats_per_extra_mouse := 2

@onready var slingshot: Slingshot = $Slingshot
@onready var camera: Camera2D = $Camera
@onready var camera_home := camera.global_position
@onready var building: Building = $Building
@onready var settle_timer: Timer = $SettleTimer
@onready var defeated_timer: Timer = $DefeatedTimer

var projectiles: Array[Cat] = []
var mice_before_shot := 0
var mouse_total := 0
var resolving_shot := false
var _round_active := false


## Позволяет проверить игровую сцену отдельно через F6
func _ready() -> void:
	if get_parent() == get_tree().root:
		start_round(1, 0)


## Останавливает обработку сигналов при выходе из уровня
func _exit_tree() -> void:
	_round_active = false


## Сбрасывает прицеливание при открытии паузы
func cancel_aim() -> void:
	slingshot.cancel_drag()


## Собирает очередной уровень и выдаёт котов
func start_round(number: int, bonus_cats: int) -> bool:
	if not building.build(number):
		return false
	mouse_total = _remaining_mice()
	if mouse_total == 0:
		push_error("В крепости должна быть хотя бы одна мышь")
		return false
	var round_cats := starting_cats + (mouse_total - 1) * cats_per_extra_mouse + bonus_cats
	if not slingshot.add_cats(maxi(0, round_cats - slingshot.cats_left())):
		return false
	for mouse in get_tree().get_nodes_in_group(&"mice"):
		if building.is_ancestor_of(mouse):
			mouse.defeated.connect(_on_mouse_defeated, CONNECT_DEFERRED)
	camera.global_position = camera_home
	camera.reset_smoothing()
	_round_active = true
	slingshot.open_next_turn()
	_report_progress()
	return true


## Ведёт камеру за котами и возвращает её к рогатке после броска
func _process(_delta: float) -> void:
	var target := camera_home
	if not projectiles.is_empty():
		var center := Vector2.ZERO
		for cat in projectiles:
			center += cat.global_position
		var focus := center / projectiles.size() + flight_camera_offset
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
	if not _round_active or is_queued_for_deletion() or resolving_shot or projectiles.is_empty():
		return
	for cat in projectiles:
		if cat.flying:
			return
	resolving_shot = true
	var settled := await _wait_until_quiet()
	if settled and _remaining_mice() == mice_before_shot:
		var showed_defeated := false
		for cat in projectiles:
			if cat.visible:
				cat.show_defeated()
				showed_defeated = true
		if showed_defeated:
			defeated_timer.start()
			await defeated_timer.timeout
	# Три маленьких кота исчезают вместе, достаточно одного хлопка
	for index in projectiles.size():
		projectiles[index].disappear(index == 0)
	projectiles.clear()
	if not settled and slingshot.cats_left() == 0 and _has_moving_bodies():
		await _wait_until_quiet()
	resolving_shot = false
	_finish_turn()


## Проверяет, остались ли мыши и коты для следующего броска
func _finish_turn() -> void:
	var mice_left := _remaining_mice()
	var cats_left := slingshot.cats_left()
	progress_changed.emit(mice_left, mouse_total)
	if mice_left > 0 and cats_left > 0:
		slingshot.open_next_turn()
		return
	_round_active = false
	slingshot.lock_input()
	if mice_left == 0:
		round_cleared.emit(mouse_total, cats_left)
	else:
		round_lost.emit()


## Учитывает мышь, которую обломки задели после открытия хода
func _on_mouse_defeated() -> void:
	if not _round_active or is_queued_for_deletion():
		return
	if projectiles.is_empty() and not resolving_shot and _remaining_mice() == 0:
		_finish_turn()
	else:
		_report_progress()


## Передаёт счётчик мышей игровому интерфейсу
func _report_progress() -> void:
	progress_changed.emit(_remaining_mice(), mouse_total)


## Даёт обломкам время упасть и задеть мышей
func _wait_until_quiet() -> bool:
	var quiet_time := 0.0
	var interval := settle_timer.wait_time
	for _step in ceili(settle_timeout / interval):
		settle_timer.start()
		await settle_timer.timeout
		# Короткая пауза между ударами ещё не значит, что всё улеглось
		quiet_time = 0.0 if _has_moving_bodies() else quiet_time + interval
		if quiet_time >= SETTLE_QUIET_TIME:
			return true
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


## Считает живых мышей внутри сооружения
func _remaining_mice() -> int:
	var count := 0
	for mouse in get_tree().get_nodes_in_group(&"mice"):
		if building.is_ancestor_of(mouse) and not mouse.is_queued_for_deletion():
			count += 1
	return count
