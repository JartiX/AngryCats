extends Node2D

@export var outposts: Array[PackedScene]
@export var forts: Array[PackedScene]
@export var citadels: Array[PackedScene]
@export_range(2, 20) var forts_from_level := 5
@export_range(3, 30) var citadels_from_level := 9

var available: Array[PackedScene] = []
var previous: PackedScene
var current_tier := -1


## Выбирает план крепости по номеру уровня
func build(level_number: int) -> bool:
	var tier := 0
	var plans := outposts
	if level_number >= citadels_from_level:
		tier = 2
		plans = citadels
	elif level_number >= forts_from_level:
		tier = 1
		plans = forts
	if tier != current_tier or available.is_empty():
		available = plans.filter(func(plan: PackedScene) -> bool: return plan != null)
		current_tier = tier
	if available.is_empty():
		push_error("Для этого этапа не назначены сцены крепостей в узле Building")
		return false

	var choices := available.duplicate()
	if choices.size() > 1:
		choices.erase(previous)
	var plan: PackedScene = choices.pick_random()
	available.erase(plan)
	previous = plan

	for fortress in get_children():
		remove_child(fortress)
		fortress.queue_free()
	add_child(plan.instantiate())
	return true
