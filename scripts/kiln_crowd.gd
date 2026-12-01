extends "res://scripts/city_crowd.gd"
## Kiln Stack's street people, in the Kiln Sump (the blocks under the Midline, plan.mid_block, less the helix blocks
## and the light wells; the night market's block too): city_crowd.gd's streaming, rings and crossings on Kiln's turned
## grid (48 m pitch, 2 m pavements), with Kiln's own spots: kiln_ground.gd's `people` record (the bays along each
## tenement face, and the braziers in the corner yards). Round a brazier stand two or three people warming their
## hands; in front of shutters and dark doorways people hang about, smoke, look at their phones; at lit shops and
## menus they look in. Nobody comes out while the camera is up on the decks (KILN_UP). Own seed per block.

const Plan := preload("res://scripts/expansion/plan.gd")
const KILN_UP := 10.0         # camera this high: on (or over) the Midline, so the Sump stays empty
const WALK_LINE := 0.8        # walkers' line: this far out from the block's lot edge (the pavement is 2 m)
const WALK_HALF := 1.15

var kiln                      # kiln.gd
var _fronts := {}             # cell -> [front record]
var _braziers := {}           # cell -> [foot]


func setup(world) -> void:
	w = world
	name = "KilnCrowd"
	stay = Vector2i(1, 3)     # the Sump is crowded
	if w.outlands == null or not People.available() or OS.get_environment("LOWLIGHT_NPCS") == "off":
		return
	for d in w.outlands.districts:
		if d.get("ground") != null and d.ground.get("people") != null:
			kiln = d
	if kiln == null:
		return
	people = People.new(w)
	for f: Array in kiln.ground.people["fronts"]:
		if not f[3]:
			continue
		var cell := _cell_of((f[0] as Vector3) - (f[1] as Vector3) * 1.5)
		if not _fronts.has(cell):
			_fronts[cell] = []
		_fronts[cell].append(f)
	for b: Vector3 in kiln.ground.people["braziers"]:
		var cell := _cell_of(b)
		if not _braziers.has(cell):
			_braziers[cell] = []
		_braziers[cell].append(b)
	_wake.call_deferred()


func _wanted_here(p: Vector3) -> bool:
	return p.y < KILN_UP


func _is_block(cell: Vector2i) -> bool:
	return Plan.mid_block(cell.x, cell.y) and not (cell in Plan.HELIX_SUMP) and not (cell in Plan.KILN_WELLS)


func _cell_of(p: Vector3) -> Vector2i:
	var q := Plan.kiln_local(p)
	return Vector2i(floori(q.x / Plan.KILN_PITCH), floori(q.y / Plan.KILN_PITCH))


func _pitch() -> float:
	return Plan.KILN_PITCH


func _centre(cell: Vector2i) -> Vector3:
	return kiln.Wq(kiln.block_rect(cell).get_center(), 0.0)


## Braziers first (a group round each), then the bays, shuffled.
func _spot_lists(cell: Vector2i, r: RandomNumberGenerator) -> Array:
	var first: Array = []
	for b: Vector3 in _braziers.get(cell, []):
		var group := []
		var a0 := r.randf() * TAU
		for k in r.randi_range(2, 3):
			var a := a0 + TAU * float(k) / 3.0 + r.randf_range(-0.3, 0.3)
			var off := Vector3(cos(a), 0.0, sin(a)) * r.randf_range(0.85, 1.0)
			group.append({"pos": b + off, "face": -off.normalized(), "clip": ["idle_chill", "idle_look", "smoke"][r.randi() % 3]})
		first.append({"at": b, "people": group})
	var rest: Array = []
	for f: Array in _fronts.get(cell, []):
		var p: Vector3 = f[0]
		var face: Vector3 = f[1]
		match f[2]:
			"shop", "glow":
				rest.append({"at": p, "people": [{"pos": p + face * 0.15, "face": Crowd.turn(-face, r.randf_range(-0.3, 0.3)), "clip": "idle_look"}]})
			_:
				if r.randf() < 0.25:
					var along := Vector3(face.z, 0.0, -face.x)
					rest.append({"at": p, "people": [
						{"pos": p - along * 0.42, "face": Crowd.turn(along, -0.5), "clip": "idle_chill"},
						{"pos": p + along * 0.42, "face": Crowd.turn(-along, 0.5), "clip": "smoke"}]})
				else:
					rest.append({"at": p, "people": [{"pos": p, "face": Crowd.turn(face, r.randf_range(-0.8, 0.8)), "clip": Crowd.loiter_clip(r)}]})
	_shuffle(rest, r)
	return [first, rest]


## The ring along the middle of the block's pavement, on Kiln's grid.
func _ring(cell: Vector2i) -> Array:
	if _rings.has(cell):
		return _rings[cell]
	var R: Rect2 = kiln.block_rect(cell).grow(WALK_LINE)
	var y: float = kiln.Y_KERB
	var corners := [kiln.Wq(R.position, y), kiln.Wq(Vector2(R.end.x, R.position.y), y), kiln.Wq(R.end, y),
		kiln.Wq(Vector2(R.position.x, R.end.y), y)]
	var sides := [[WALK_HALF, kiln.va], [WALK_HALF, -kiln.ua], [WALK_HALF, -kiln.va], [WALK_HALF, kiln.ua]]
	return _ring_from(cell, corners, sides)


## Pavement height round the blocks, road height between them.
func ground_y(p: Vector3) -> float:
	var q := Plan.kiln_local(p)
	var R: Rect2 = kiln.block_rect(_cell_of(p)).grow(2.0)
	return kiln.Y_KERB if R.has_point(q) else 0.0
