extends Node

const SAVE_PATH := "user://progress.cfg"

var record := 0
var settings := ConfigFile.new()


## Загружает рекорд и применяет сохранённые настройки звука
func _ready() -> void:
	settings.load(SAVE_PATH)
	record = maxi(0, int(settings.get_value("game", "record", 0)))
	for bus in [&"Music", &"SFX"]:
		if settings.has_section_key("audio", bus):
			var saved_volume := float(settings.get_value("audio", bus))
			_apply_volume(bus, clampf(saved_volume, 0.0, 1.0))


## Возвращает громкость шины от нуля до единицы
func volume(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	return 0.0 if AudioServer.is_bus_mute(index) else clampf(AudioServer.get_bus_volume_linear(index), 0.0, 1.0)


## Применяет и сохраняет громкость одной звуковой шины
func set_volume(bus: StringName, value: float) -> void:
	var new_volume := clampf(value, 0.0, 1.0)
	_apply_volume(bus, new_volume)
	settings.set_value("audio", bus, new_volume)
	settings.save(SAVE_PATH)


## Сохраняет лучший результат
func update_record(score: int) -> void:
	if score <= record:
		return
	record = score
	settings.set_value("game", "record", record)
	settings.save(SAVE_PATH)


## Полностью выключает звук на нулевой громкости
func _apply_volume(bus: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, value == 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_linear(index, value)
