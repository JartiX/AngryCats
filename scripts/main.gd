extends Node

const Level = preload("res://scripts/level.gd")

@export var level_scene: PackedScene
@export var points_per_mouse := 100
@export var max_bonus_cats := 2
@export var clear_message_time := 1.25

@onready var main_menu: Control = %MainMenu
@onready var pause_menu: Control = %PauseMenu
@onready var result_menu: Control = %ResultMenu
@onready var settings_menu = %SettingsMenu
@onready var hud: Control = %HUD

var level: Level
var level_number := 1
var score := 0


## Открывает главное меню при запуске игры
func _ready() -> void:
	_show_main_menu()


## Открывает или закрывает меню паузы по Escape
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause_game"):
		return
	if settings_menu.visible:
		_close_settings()
	elif level != null and not result_menu.visible:
		_toggle_pause()
	else:
		return
	get_viewport().set_input_as_handled()


## Начинает новый забег с первого уровня
func _start_game() -> void:
	_remove_level()
	main_menu.hide()
	%TitleArt.hide()
	result_menu.hide()
	hud.show()
	level_number = 1
	score = 0
	level = level_scene.instantiate() as Level
	level.progress_changed.connect(_update_hud)
	level.round_cleared.connect(_on_round_cleared)
	level.round_lost.connect(_show_result)
	$Game.add_child(level)
	if not level.start_round(level_number, 0):
		_show_main_menu()


## Обновляет номер уровня, число мышей и очки
func _update_hud(mice: int, total: int) -> void:
	%LevelText.text = "УРОВЕНЬ %d" % level_number
	%MiceText.text = "%d/%d" % [mice, total]
	%ScoreText.text = "СЧЁТ %d" % score


## Начисляет очки и запускает следующий уровень
func _on_round_cleared(mice: int, cats: int) -> void:
	var points := mice * points_per_mouse
	score += points
	Profile.update_record(score)
	%ScoreText.text = "СЧЁТ %d" % score
	%ClearText.text = "УРОВЕНЬ ПРОЙДЕН  +%d" % points
	%ClearBanner.show()
	var current_level := level
	await get_tree().create_timer(clear_message_time, false).timeout
	# За время сообщения игрок может уйти в меню и начать новый забег
	if not is_instance_valid(current_level) or current_level != level:
		return
	%ClearBanner.hide()
	level_number += 1
	if not level.start_round(level_number, mini(cats, max_bonus_cats)):
		_show_main_menu()


## Показывает итог забега и сохранённый рекорд
func _show_result() -> void:
	get_tree().paused = true
	%ResultLevel.text = "УРОВЕНЬ %d" % level_number
	%ResultScore.text = "СЧЁТ %d" % score
	%ResultRecord.text = "РЕКОРД %d" % Profile.record
	result_menu.show()
	%RetryButton.grab_focus()


## Возвращает игрока на главный экран
func _show_main_menu() -> void:
	_remove_level()
	result_menu.hide()
	hud.hide()
	%TitleArt.show()
	main_menu.show()
	%MainRecord.text = "РЕКОРД %d" % Profile.record
	%PlayButton.grab_focus()


## Убирает уровень и сбрасывает меню поверх игры
func _remove_level() -> void:
	if level != null:
		$Game.remove_child(level)
		level.queue_free()
		level = null
	pause_menu.hide()
	settings_menu.hide()
	%ClearBanner.hide()
	get_tree().paused = false


## Ставит мир на паузу или продолжает игру
func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_menu.visible = get_tree().paused
	if get_tree().paused:
		level.cancel_aim()
		%ResumeButton.grab_focus()
	else:
		%ResumeButton.release_focus()


## Открывает одну и ту же сцену настроек из любого меню
func _open_settings() -> void:
	main_menu.hide()
	pause_menu.hide()
	settings_menu.open()


## Возвращает настройки туда, откуда их открыли
func _close_settings() -> void:
	settings_menu.hide()
	if level == null:
		main_menu.show()
		%SettingsButton.grab_focus()
	else:
		pause_menu.show()
		%PauseSettingsButton.grab_focus()
