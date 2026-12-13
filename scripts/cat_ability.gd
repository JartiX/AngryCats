@abstract
class_name CatAbility
extends Node2D

## Применяет способность и возвращает новых котов для текущего броска
@abstract func activate(cat: Cat) -> Array[Cat]
