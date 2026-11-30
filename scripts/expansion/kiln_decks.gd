extends Node3D
## Kiln Stack's decks: the Midline at 14 m and the Skyline at 30 m, helix ramps (piece 2). STUB: registered so the world knows it is there, nothing drawn yet. The piece 2 agent replaces it.

const Plan := preload("res://scripts/expansion/plan.gd")

var w


func plan(world) -> void:
	w = world


func build() -> void:
	pass


func light() -> void:
	pass


func land_at(_p: Vector3) -> float:
	return NAN


func deck_at(_p: Vector3) -> float:
	return NAN


func covers(_p: Vector3) -> bool:
	return false


func safe_at(_p: Vector3) -> bool:
	return false
