extends Node3D
## The Saltflats (piece 1): flat reclaimed industrial land east of the harbour. STUB: the land is
## registered (so the world knows it is there) but nothing is drawn yet. The Saltflats agent replaces it.

const Plan := preload("res://scripts/expansion/plan.gd")

var w


func plan(world) -> void:
	w = world


func build() -> void:
	pass


func light() -> void:
	pass


static func inside(p: Vector3) -> bool:
	var e := Plan.FLATS_ROUND
	var x := absf(p.x - Plan.FLATS_CENTRE.x) / Plan.FLATS_HALF.x
	var z := absf(p.z - Plan.FLATS_CENTRE.y) / Plan.FLATS_HALF.y
	return pow(x, 1.0 / e) + pow(z, 1.0 / e) <= 1.0


func land_at(_p: Vector3) -> float:
	return NAN   # no land until the district is built


func deck_at(_p: Vector3) -> float:
	return NAN


func covers(_p: Vector3) -> bool:
	return false


func safe_at(_p: Vector3) -> bool:
	return false
