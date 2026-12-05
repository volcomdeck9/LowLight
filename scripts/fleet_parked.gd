extends Node3D
## The parked cars (5 Dec 2026): boulevards.gd's bays and coin car parks record `parked_cars`; this draws them with
## fleet_kit.gd's Drawer (the full model within NEAR of the camera, the cheap body out to FAR) and relights the
## near models from the island's pool. Redraws when the camera has moved MOVE m. No RNG.

const FleetKit := preload("res://scripts/fleet_kit.gd")
const NEAR := 55.0
const FAR := 450.0
const MOVE := 3.0
const RELIGHT := 0.25

var w
var cars: Array = []
var drawer
var bounds := AABB()
var last := Vector3(0, -1e6, 0)
var relight := 0.0


func setup(world, list: Array) -> void:
	w = world
	cars = list
	drawer = FleetKit.Drawer.new()
	drawer.name = "Fleet"
	add_child(drawer)
	drawer.setup(w, FleetKit.PARKED, false, NEAR, FAR)
	var caps: Array = []
	caps.resize(FleetKit.PARKED.size())
	caps.fill(0)
	if not cars.is_empty():
		bounds = AABB((cars[0][0] as Transform3D).origin, Vector3.ZERO)
	for c in cars:
		caps[c[1]] += 1
		bounds = bounds.expand((c[0] as Transform3D).origin)
	drawer.size_to(caps)
	bounds = bounds.grow(8.0)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	if at.distance_squared_to(last) > MOVE * MOVE:
		last = at
		drawer.begin(at)
		for c in cars:
			drawer.add(c[1], c[0], c[2])
		drawer.finish(bounds)
	relight -= delta
	if relight <= 0.0:
		relight = RELIGHT
		w.island._light_materials(drawer.mats, at, 45.0, 48)
