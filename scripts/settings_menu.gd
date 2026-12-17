extends Control

signal back_requested


## Выставляет ползунки по сохранённой громкости
func _ready() -> void:
	%MusicSlider.set_value_no_signal(Profile.volume(&"Music") * 100.0)
	%SfxSlider.set_value_no_signal(Profile.volume(&"SFX") * 100.0)


## Передаёт фокус первому ползунку
func open() -> void:
	show()
	%MusicSlider.grab_focus()


## Меняет громкость музыки
func _on_music_changed(value: float) -> void:
	Profile.set_volume(&"Music", value / 100.0)


## Меняет громкость игровых звуков
func _on_sfx_changed(value: float) -> void:
	Profile.set_volume(&"SFX", value / 100.0)


## Возвращает игрока в предыдущее меню
func _on_back_pressed() -> void:
	back_requested.emit()
