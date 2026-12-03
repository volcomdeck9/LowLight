extends "res://scripts/south_crowd.gd"
## The Saltflats' street people (expansion piece 1): south_crowd.gd's 48 m squares streaming round the camera and its
## spot kinds, with the Saltflats' own records (flats_props.gd `people`, records only): "brazier" (the Knot Sump's
## fires: two or three warming their hands), "front" (a shack's door: looking in at a lit one, hanging about at a dark
## one), "stand" (customers at the scrap market's stalls and heaps; workers at the sheds' loading docks, on the plinth
## by an open bay or in the yard). Busy in the Knot Sump, very sparse elsewhere (`_want`). Walkers walk chains
## (`_plan_chains`): the Sump's lanes between the shacks (cut where a road, a highway column, a low deck or the Sump's
## edge comes)
## and the kerb strip in front of the scrap market; at a chain's end they turn back. Own seed per square (hash(square)
## ^ SEED, as south_crowd.gd's: the two districts' squares never meet); nothing here draws from any other RNG.

const Flats := preload("res://scripts/expansion/saltflats.gd")
const SUMP_IN := 10.0        # chains and the busy count stop this far inside the Knot's circle
const LANE_STEP := 2.0       # chain lanes are sampled this often
const LANE_HALF := 1.2       # half the room walkers have on a Sump lane
const LANE_KEEP := 5.0       # lanes stop this far short of a road's kerb strip (the scrap market's row stands there)
const LOW_DECK := 3.0        # chains keep out from under a road deck lower than this
const DOCK_ONE_IN := 3       # a square outside the Sump with only dock spots wakes with someone one time in this many

var flats                    # saltflats.gd


func setup(world) -> void:
	w = world
	name = "FlatsCrowd"
	stay = Vector2i(1, 3)
	if w.outlands == null or not People.available() or OS.get_environment("LOWLIGHT_NPCS") == "off":
		return
	for d in w.outlands.districts:
		if d.get_script() == w.outlands.Saltflats:
			flats = d
	if flats == null or flats.get("props") == null or flats.props.get("people") == null:
		return
	people = People.new(w)
	for rec: Dictionary in flats.props.people:
		_file(rec)
	_plan_chains()
	_wake.call_deferred()


func _in_sump(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Plan.KNOT) < Plan.KNOT_R - SUMP_IN


## Two to four in the Sump's squares; elsewhere a dock worker now and then.
func _want(cell: Vector2i, r: RandomNumberGenerator) -> int:
	if _in_sump(_centre(cell)):
		return r.randi_range(2, 4)
	return 1 if r.randi() % DOCK_ONE_IN == 0 else 0


# --- walkers' chains ---------------------------------------------------------------------------------------------

func _plan_chains() -> void:
	var k := Plan.KNOT
	var lim := Plan.KNOT_R - SUMP_IN
	# The Sump's lanes (flats_props.gd `_sump`: grid pitch 7, every fifth column and fourth row kept open).
	for gi in range(-25, 26):
		if posmod(gi, 5) != 0:
			continue
		var x: float = k.x + gi * 7.0
		_lane_runs(Vector3(x, Flats.Y_YARD, k.y - lim), Vector3(x, Flats.Y_YARD, k.y + lim), Vector3(1, 0, 0))
	for gj in range(-25, 26):
		if posmod(gj, 4) != 0:
			continue
		var z: float = k.y + gj * 7.0
		_lane_runs(Vector3(k.x - lim, Flats.Y_YARD, z), Vector3(k.x + lim, Flats.Y_YARD, z), Vector3(0, 0, 1))
	# The scrap market's street (z = 120): the middle of its kerb strip on the market's side.
	var zk := 120.0 - (Flats.CARRIAGE + Flats.KERB) / 2.0
	_band_runs(Vector3(k.x - 104.0, Flats.Y_KERB, zk), Vector3(k.x - 6.0, Flats.Y_KERB, zk), Vector3(0, 0, -1))


## A straight line through the Sump cut into chains where it is yard ground inside the Sump, clear of the roads'
## kerb strips and of every highway column (roads.gd `pylon_spots`).
func _lane_runs(a: Vector3, b: Vector3, wall: Vector3) -> void:
	_runs(a, b, wall, LANE_HALF, func(p: Vector3) -> bool:
		return _in_sump(p) and flats.field(Vector2(p.x, p.z)) > Flats.KERB + LANE_KEEP and flats.edge(Vector2(p.x, p.z)) < -8.0)


## The same along a kerb strip: the middle band of the pavement.
func _band_runs(a: Vector3, b: Vector3, wall: Vector3) -> void:
	_runs(a, b, wall, 0.9, func(p: Vector3) -> bool:
		var f: float = flats.field(Vector2(p.x, p.z))
		return f > Flats.CARRIAGE + 1.0 and f < Flats.KERB - 1.0)


func _runs(a: Vector3, b: Vector3, wall: Vector3, half: float, ok: Callable) -> void:
	var pylons: Array = w.roads.pylon_spots() if w.roads != null and w.roads.has_method("pylon_spots") else []
	var n := int(a.distance_to(b) / LANE_STEP)
	var start := Vector3.INF
	var last := Vector3.INF
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		var good: bool = ok.call(p)
		if good and w.roads != null:   # nothing walks under a deck lower than a person (the west ramp's foot)
			var deck: float = w.roads.deck_height(Vector3(p.x, 0.0, p.z), half + 0.5)
			good = is_nan(deck) or deck > LOW_DECK
		if good:
			for s in pylons:
				if Vector2(p.x, p.z).distance_to(s[0]) < float(s[1]) + half + 0.6:
					good = false
					break
		if good:
			if start == Vector3.INF:
				start = p
			last = p
		elif start != Vector3.INF:
			_close_run(start, last, half, wall)
			start = Vector3.INF
	if start != Vector3.INF:
		_close_run(start, last, half, wall)


func _close_run(a: Vector3, b: Vector3, half: float, wall: Vector3) -> void:
	if a.distance_to(b) < 12.0:
		return
	_chain(a, b, half, wall, [])


## Yard ground in the Sump, the kerb strips, the road.
func ground_y(p: Vector3) -> float:
	var f: float = flats.field(Vector2(p.x, p.z))
	if f < Flats.CARRIAGE:
		return 0.0
	return Flats.Y_KERB if f < Flats.KERB else Flats.Y_YARD
