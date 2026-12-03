extends RefCounted
## Big gestures cut across the street grid, all at street level on the flat city:
## - the boulevard, a four-lane avenue with a lamp-lit median that sweeps from the
##   north-west of Tallow Ward round to the north-east coast and down into
## - the roundabout, a ring round a block whose middle carries a light column;
## - the crescent, a half-ring street round a small dark park;
## - the plaza, an octagonal square shaved out of four block corners.
##
## Each place is a few numbers in the tables below. Everything is drawn from one
## signed-distance test, `open(p)` (negative on a carriageway, the park, the plaza
## or the roundabout's island): pavement fills the rest of a block, buildings keep
## PAVE metres back from it, kerb lines follow its edge. A cell the places touch is
## "owned": this script draws its ground and, where a place reaches into the lot,
## its buildings, as stepped boxes (strips STEP wide, each cut back to the edge),
## in the island's facade materials. The block's own buildings and street dressing
## are still run into `island._discard`, so the island's random numbers are drawn
## exactly as before and the rest of the city does not reshuffle; this script has
## its own random generator.
##
## The carriageways are the island's own road surface (every cell is road under its
## pavement, with collision at y = 0): taking the pavement away is what makes the
## road, so there is no second road surface to fight the first, and nothing to snag
## a wheel. Markings lie on it at MARK_Y.
##
## To add an avenue, plaza or park: add its table, its term in `road` / `open`, and
## its markings and furniture in `finish`; `owns` then picks up the cells it touches.

const Tex := preload("res://scripts/textures.gd")

const SEED := 24680
const SAMPLE := 2.0            # metres between boulevard centreline samples
const TILE := 2.0              # ground fill grid
const PAVE := 3.5              # buildings stand this far back from anything open
const STEP := 17.0 / 6.0       # width of one step of a stepped building (six to a lot)
const MIN_RUN := 3.0           # shortest building depth worth putting up
const MOUTH_SETBACK := 2.0     # and this much more where a street meets a curve (see _at_mouth)
const ROOM_STEP := 17.0 / 24.0 # spacing of the grid a lot's buildable room is measured on
const ROOM_N := 25             # its points per side: LOT * 2 / ROOM_STEP + 1
const LOT := 8.5               # block centre to the edge of its buildings
const PAVING_Y := 0.06         # top of the pavement (island._street_dressing's paving box)
const MARK_Y := 0.015          # road markings
const MEDIAN_H := 0.12         # raised median and island kerbs
const LAMP_LIGHT_Y := 6.2      # never 4.2: stalls.gd takes lights at 4.2 m for the grid's lamp posts
const KERB := "road_stripe1"   # the places' kerb stripe: dull reflective paint (a cyan neon line until 30 Nov)
const COOL := Color(0.62, 0.9, 1.0)
const WARM := Color(1.0, 0.78, 0.5)

## The boulevard: control points (x, z) of its centreline, smoothed (centripetal
## Catmull-Rom). It starts in the street at x = -56, north-west of Tallow Ward, runs
## between the night markets north of the ward, passes north of the Crown's north
## ramp foot and the harbour ramp, turns down the north-east coast and ends inside
## the roundabout. `half`: half the carriageway; `median`: half the raised median;
## `dash`: offset of the dashed lane lines; `lamps`: metres between median lamps.
const BOULEVARD := {
	"points": [Vector2(-56, -78), Vector2(-20, -90), Vector2(20, -100), Vector2(60, -102), Vector2(92, -100),
		Vector2(116, -94), Vector2(136, -82), Vector2(148, -60), Vector2(157, -38), Vector2(169, -12), Vector2(176, 2)],
	"half": 8.0, "median": 1.0, "dash": 4.4, "lamps": 18.0,
}
## Round block (8, 2): its middle is the island, the ring takes the four streets round it
## and the near edges of the eight blocks beyond. `lane`: radius of the dashed lane line;
## `lamp_angle`: lamps stand this many degrees either side of the four compass points.
const ROUNDABOUT := {"centre": Vector2(182, 14), "island": 14.0, "outer": 26.0, "lane": 20.0, "lamp_angle": 11.0}
## The northern half of a ring round the middle of the street at z = 140, through blocks
## (1, 6), (2, 6) and (3, 6); its ends meet that street. `half`: half its carriageway.
const CRESCENT := {"centre": Vector2(14, 140), "radius": 24.0, "half": 3.0, "lamps": 7}
## Inside the crescent, down to the north kerb of the street at z = 140.
const PARK := {"centre": Vector2(14, 140), "radius": 20.8, "edge": 136.0, "pond": Vector2(0, 130), "pond_r": 2.8,
	"path": 13.0, "trees": 11}
## An octagon round the crossing at (-112, 56): a square `half` across each way with its
## corners cut where |u| + |v| = `cut`.
const PLAZA := {"centre": Vector2(-112, 56), "half": 16.0, "cut": 21.0}

var isl                        # the island
var w                          # the world
var rng := RandomNumberGenerator.new()
var cells := {}                # Vector2i -> true: the cells this script draws
var line := PackedVector2Array()       # boulevard centreline, every SAMPLE metres
var normal := PackedVector2Array()     # to the right of the direction of travel (x, z)
var near := {}                 # Vector2i cell -> PackedInt32Array of centreline segments near it
var drops: Array[Node3D] = []  # the courier drop points added here
## The waterfront (road audit round 4): an owned block on the coast steps back from the sea like an ordinary block
## (boulevards.gd `waterfront`): Vector2i cell -> [[axis 0 | 2, line, s (the sea's side), kerb from the line]]. Inside
## those cells `open` counts the band out to the kerb as open, so pavement, kerbs and buildings keep clear of it.
var wf := {}
var wf_on := true              # off while build_cell replays a block the old way (its random numbers)


# --- planning ---------------------------------------------------------------------

## Lays out the places and works out which cells they own. Call after the island has
## its land and zones, before any block is built.
func plan(island) -> void:
	isl = island
	w = island.w
	rng.seed = SEED
	_cache()
	_centreline()
	_index()
	for cell: Vector2i in isl.land:
		if isl.zone[cell] != "ward" and _touches(cell):
			cells[cell] = true
	for cell: Vector2i in cells:
		if isl.zone[cell] == "core" or isl.stalls.markets.has(cell) or cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME]:
			push_error("avenues.gd: %s reaches cell %s, which must stay as it is" % [_place_at(isl._centre_of(cell)), cell])
	_materials()


func owns(cell: Vector2i) -> bool:
	return cells.has(cell)


## boulevards.gd `plan`: cell's edge on the line (axis ax) faces the sea on side s; its kerb comes `kerb` in from it.
func add_waterfront(cell: Vector2i, ax: int, line_at: float, s: float, kerb: float) -> void:
	if not wf.has(cell):
		wf[cell] = []
	wf[cell].append([ax, line_at, s, kerb])


## boulevards.gd `plan`: the sea lies diagonally past the corner `at` of cell (a notch in the coast); the waterfronts
## either side meet round it, so the block keeps `kerb` clear of that corner.
func add_corner(cell: Vector2i, at: Vector2, kerb: float) -> void:
	if not wf.has(cell):
		wf[cell] = []
	wf[cell].append([-1, at, 0.0, kerb])


## The waterfront band's signed distance at p (negative between the sea line and the kerb, or within the kerb's
## radius of a notch's corner), INF outside such cells.
func _wf(p: Vector2) -> float:
	var v := INF
	if wf_on and not wf.is_empty():
		for e in wf.get(_cell_of(p), []):
			if int(e[0]) < 0:
				v = minf(v, p.distance_to(e[1]) - float(e[3]))
				continue
			var inward: float = ((p.x if int(e[0]) == 0 else p.y) - float(e[1])) * -float(e[2])
			v = minf(v, inward - float(e[3]))
	return v


func _centreline() -> void:
	var pts: Array = BOULEVARD["points"]
	var dense := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[i - 1] if i > 0 else 2.0 * pts[0] - pts[1]
		var p3: Vector2 = pts[i + 2] if i + 2 < pts.size() else 2.0 * pts[i + 1] - pts[i]
		for k in 16:
			dense.append(_catmull(p0, pts[i], pts[i + 1], p3, float(k) / 16.0))
	dense.append(pts[pts.size() - 1])
	# Resample evenly.
	var along := 0.0
	var next := 0.0
	for i in dense.size() - 1:
		var seg := dense[i].distance_to(dense[i + 1])
		while next <= along + seg:
			line.append(dense[i].lerp(dense[i + 1], (next - along) / seg))
			next += SAMPLE
		along += seg
	for k in line.size():
		var t := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
		normal.append(Vector2(-t.y, t.x))


## Centripetal Catmull-Rom between p1 and p2: no loops or overshoot where points bunch up.
func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t1 := sqrt(maxf(p0.distance_to(p1), 0.001))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.001))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.001))
	var u := lerpf(t1, t2, t)
	var a1 := p0.lerp(p1, u / t1)
	var a2 := p1.lerp(p2, (u - t1) / (t2 - t1))
	var a3 := p2.lerp(p3, (u - t2) / (t3 - t2))
	var b1 := a1.lerp(a2, u / t2)
	var b2 := a2.lerp(a3, (u - t1) / (t3 - t1))
	return b1.lerp(b2, (u - t1) / (t2 - t1))


## Files each centreline segment under the cells it could matter to, so `open` only
## measures the few nearby.
func _index() -> void:
	var reach: float = w.PITCH * 0.71 + BOULEVARD["half"] + PAVE + 2.0
	for k in line.size() - 1:
		var mid := (line[k] + line[k + 1]) / 2.0
		var c := _cell_of(mid)
		for a in range(-2, 3):
			for b in range(-2, 3):
				var cell: Vector2i = c + Vector2i(a, b)
				var cc := _centre2(cell)
				if _segment_distance(cc, line[k], line[k + 1]) < reach:
					if not near.has(cell):
						near[cell] = PackedInt32Array()
					var list: PackedInt32Array = near[cell]
					list.append(k)
					near[cell] = list


func _touches(cell: Vector2i) -> bool:
	var c := _centre2(cell)
	var h: float = w.PITCH / 2.0
	if open(c) > h * 1.42 + 0.5:
		return false
	for a in range(-7, 8):
		for b in range(-7, 8):
			if open(c + Vector2(a, b) * (h / 7.0)) < 0.5:
				return true
	return false


func _materials() -> void:
	isl._def("park_grass", Tex.scrub(rng), 0.0, Color(0.55, 0.75, 0.6))
	isl._def("park_gravel", Tex.gravel(rng))
	isl._def("park_leaf", Tex.noise(rng, Color(0.08, 0.2, 0.1), 0.12))
	isl._def("park_bark", Tex.noise(rng, Color(0.2, 0.14, 0.1), 0.08))
	isl._def("pond", Tex.water(rng))
	isl._def("plaza", Tex.floor_mat(rng, Color(0.27, 0.26, 0.29)))
	isl._def("island_tile", Tex.floor_mat(rng, Color(0.14, 0.13, 0.17)))


# --- the distance test -----------------------------------------------------------------
# These run tens of thousands of times while the city is built, so the tables' numbers are
# read once into typed variables (`_cache`) and the lattice maths is done here, not in world.gd.

var _first := 0.0              # world.block_centre(0) and the lattice pitch
var _pitch := 28.0
var _ring_c := Vector2.ZERO
var _ring_outer := 0.0
var _isle := 0.0
var _half := 0.0
var _cres_c := Vector2.ZERO
var _cres_r := 0.0
var _cres_half := 0.0
var _park_c := Vector2.ZERO
var _park_r := 0.0
var _park_edge := 0.0
var _plaza_c := Vector2.ZERO
var _plaza_half := 0.0
var _plaza_cut := 0.0


func _cache() -> void:
	_first = w.block_centre(0)
	_pitch = w.PITCH
	_ring_c = ROUNDABOUT["centre"]
	_ring_outer = ROUNDABOUT["outer"]
	_isle = ROUNDABOUT["island"]
	_half = BOULEVARD["half"]
	_cres_c = CRESCENT["centre"]
	_cres_r = CRESCENT["radius"]
	_cres_half = CRESCENT["half"]
	_park_c = PARK["centre"]
	_park_r = PARK["radius"]
	_park_edge = PARK["edge"]
	_plaza_c = PLAZA["centre"]
	_plaza_half = PLAZA["half"]
	_plaza_cut = PLAZA["cut"]


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - _first) / _pitch + 0.5), floori((p.y - _first) / _pitch + 0.5))


func _centre2(cell: Vector2i) -> Vector2:
	return Vector2(_first + cell.x * _pitch, _first + cell.y * _pitch)


func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Distance from the boulevard's centreline (INF where no part of it is near).
func _boulevard_distance(p: Vector2) -> float:
	var best := INF
	var list: PackedInt32Array = near.get(_cell_of(p), PackedInt32Array())
	for k in list:
		var a := line[k]
		var ab := line[k + 1] - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_squared_to(a + ab * t))
	return sqrt(best)


func _ring_radius(p: Vector2) -> float:
	return p.distance_to(_ring_c)


func _crescent(p: Vector2) -> float:
	return maxf(absf(p.distance_to(_cres_c) - _cres_r) - _cres_half, p.y - _cres_c.y)


func _island(p: Vector2) -> float:
	return p.distance_to(_ring_c) - _isle


## Signed distance to the carriageways: the boulevard, the ring and the crescent,
## less the roundabout's island. Negative on the road.
func road(p: Vector2) -> float:
	var r := p.distance_to(_ring_c)
	var d := minf(minf(_boulevard_distance(p) - _half, r - _ring_outer), _crescent(p))
	return maxf(d, _isle - r)


func park(p: Vector2) -> float:
	return maxf(p.distance_to(_park_c) - _park_r, p.y - _park_edge)


func plaza(p: Vector2) -> float:
	var u := (p - _plaza_c).abs()
	return maxf(maxf(u.x, u.y) - _plaza_half, (u.x + u.y - _plaza_cut) * 0.70710678)


## Signed distance to anything open: carriageway, island, park or plaza.
func open(p: Vector2) -> float:
	return minf(minf(minf(road(p), p.distance_to(_ring_c) - _isle), minf(park(p), plaza(p))), _wf(p))


## True inside a block's pavement square (not in the streets round it), `inset` in from its edge.
func _in_block(p: Vector2, inset := 0.0) -> bool:
	var c := _centre2(_cell_of(p))
	var half: float = w.BLOCK / 2.0 - inset
	return absf(p.x - c.x) <= half and absf(p.y - c.y) <= half


func _place_at(p: Vector3) -> String:
	var q := Vector2(p.x, p.z)
	if _ring_radius(q) < ROUNDABOUT["outer"] + PAVE:
		return "the roundabout"
	if minf(_crescent(q), park(q)) < PAVE:
		return "the crescent"
	if plaza(q) < PAVE:
		return "the plaza"
	return "the boulevard"


# --- owned cells -------------------------------------------------------------------------

## Builds one owned cell: the island's road surface, this script's pavement, kerbs and
## lamps, and the block's own buildings if nothing open comes near them, stepped ones if
## something does. The island's random numbers are drawn in the same order as ever.
func build_cell(cell: Vector2i) -> void:
	isl._street_surface(cell)
	var thrown: Dictionary = isl._discard(isl._street_dressing.bind(cell))
	if wf.has(cell):
		_waterfront_block(cell)
	elif _lot_clear(cell):
		isl._block(cell)
	else:
		isl._discard(isl._block.bind(cell))
		_with_own_rng(_stepped_block.bind(cell))
	_ground(cell, thrown)


## A block on the waterfront (round 4): its old buildings (the island's own or stepped ones) are built into scratch,
## so the island and this script draw exactly the numbers they drew before, then it is built stepped, clear of the
## waterfront band, from an RNG of its own (seeded from the cell).
func _waterfront_block(cell: Vector2i) -> void:
	wf_on = false
	var was_clear := _lot_clear(cell)
	isl._discard(isl._block.bind(cell))
	if not was_clear:
		isl._discard(_with_own_rng.bind(_stepped_block.bind(cell)))
	wf_on = true
	var keep := rng
	rng = RandomNumberGenerator.new()
	rng.seed = SEED + 7919 * cell.x + 104729 * cell.y
	_with_own_rng(_stepped_block.bind(cell))
	rng = keep


## Runs `job` with the island's helpers (_pick, _roof, _sign, _beacon) drawing from this
## script's random numbers instead of the island's.
func _with_own_rng(job: Callable) -> void:
	var keep: RandomNumberGenerator = isl.rng
	isl.rng = rng
	job.call()
	isl.rng = keep


func _lot_clear(cell: Vector2i) -> bool:
	var c := _centre2(cell)
	for a in range(-4, 5):
		for b in range(-4, 5):
			if open(c + Vector2(a, b) * (LOT / 4.0)) < PAVE:
				return false
	return true


func _ground(cell: Vector2i, thrown: Dictionary) -> void:
	var c := _centre2(cell)
	var h: float = w.PITCH / 2.0
	var half: float = w.BLOCK / 2.0
	var lo := c - Vector2(half, half)
	_fill("paving", lo, c + Vector2(half, half), func(p: Vector2) -> float: return -open(p), PAVING_Y)
	var square := [c - Vector2(h, h), c + Vector2(h, h)]
	if park(c) < h * 1.42:
		_fill("park_grass", square[0], square[1], _grass, PAVING_Y)
		_fill("park_gravel", square[0], square[1], _gravel, PAVING_Y)
		_fill("pond", square[0], square[1], _pond, PAVING_Y - 0.03)
	if plaza(c) < h * 1.42:
		_fill("plaza", square[0], square[1], plaza, PAVING_Y)
	if _island(c) < h * 1.42:
		_fill("island_tile", square[0], square[1], func(p: Vector2) -> float: return _island(p) + 0.5, PAVING_Y + MEDIAN_H)
	# The grid street's lane dashes and the block's kerb line, where they are not under a place.
	for k in 5:
		var s := -11.2 + k * 5.6
		for d in [Vector2(h, s), Vector2(s, h)]:
			var at: Vector2 = c + d
			var along_z: bool = d.x == h
			if open(at) > 1.0:
				isl._box("marking", Vector3(at.x, 0.012, at.y), Vector3(0.16, 0.02, 1.6) if along_z else Vector3(1.6, 0.02, 0.16), 1.0)
	var kerb: String = {"mid": "road_stripe2", "dock": "road_stripe4"}[isl.zone[cell]]
	for s in [-1.0, 1.0]:
		_kerb_run(kerb, Vector2(c.x + s * 10.1, c.y - 10.2), Vector2(0, 1), 20.4)
		_kerb_run(kerb, Vector2(c.x - 10.0, c.y + s * 10.1), Vector2(1, 0), 20.0)
	_grid_lamps(c, thrown)
	# A notch's corner (round 4): the kerb round it on a quarter circle into the block.
	for e in wf.get(cell, []):
		if int(e[0]) < 0:
			var at: Vector2 = e[1]
			var mid := (c - at).angle()
			var arc := _arc(at, float(e[3]) + 0.14, mid - PI / 4.0, mid + PI / 4.0, 12)
			_kerb_line(arc[0], arc[1], 0.0, 1.0)


## The parts of a straight kerb line from `from` along `dir` that border pavement.
func _kerb_run(key: String, from: Vector2, dir: Vector2, length: float) -> void:
	var pieces := int(length / 0.5)
	var start := -1
	for k in pieces + 1:
		var ok := k < pieces and open(from + dir * (k + 0.5) * 0.5) > 0.3
		if ok and start < 0:
			start = k
		elif not ok and start >= 0:
			var a := from + dir * start * 0.5
			var b := from + dir * k * 0.5
			var mid := (a + b) / 2.0
			var size := Vector3(0.2, 0.08, b.distance_to(a)) if dir.y != 0.0 else Vector3(b.distance_to(a), 0.08, 0.2)
			isl._box(key, Vector3(mid.x, 0.05, mid.y), size, 0.0)
			start = -1


## The block's street lamps where the island would have put them. Every light stays
## (stalls.gd keeps its props clear of them, and draws its random numbers by them);
## posts that would stand off the pavement are left out.
func _grid_lamps(c: Vector2, thrown: Dictionary) -> void:
	var pos: Array = thrown["pos"]
	var col: Array = thrown["col"]
	for i in pos.size():
		var light: Vector3 = pos[i]
		var tint: Vector3 = col[i]
		var off := Vector2(light.x - c.x, light.z - c.y)
		var out := Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.y) else Vector3(0, 0, signf(off.y))
		var foot := light - out * 1.6 - Vector3(0, 4.2, 0)
		if _wf(Vector2(foot.x, foot.z)) < 0.6:
			continue        # on the old pavement the waterfront took: boulevards.gd lights the new one
		isl._light(light, Color(tint.x, tint.y, tint.z), 1.0)
		var head := foot + out * 1.0
		if w.roads.blocks_street(head) or open(Vector2(foot.x, foot.z)) < 0.6 or _at_mouth(Vector2(foot.x, foot.z)):
			continue
		isl._box("metal", foot + Vector3(0, 2.5, 0), Vector3(0.14, 5.0, 0.14), 1.0)
		isl._box("metal", foot + out * 0.5 + Vector3(0, 4.95, 0), Vector3(1.0, 0.1, 0.12) if out.x != 0.0 else Vector3(0.12, 0.1, 1.0), 1.0)
		isl._box("lamp", head + Vector3(0, 4.84, 0), Vector3(0.6, 0.14, 0.6), 0.0)


## True beside the mouth of a curve: where a grid street meets the ring, or across the
## street from either end of the crescent. Long vehicles turning there swing over the
## kerb, so no lamp posts.
func _at_mouth(p: Vector2) -> bool:
	if p.distance_to(_cres_c + Vector2(_cres_r, 0)) < 10.0 or p.distance_to(_cres_c - Vector2(_cres_r, 0)) < 10.0:
		return true
	var q := (p - _ring_c).abs()
	var reach := sqrt(_ring_outer * _ring_outer - _pitch * _pitch / 4.0)   # where the street lines meet the ring
	return q.distance_to(Vector2(_pitch / 2.0, reach)) < 9.0 or q.distance_to(Vector2(reach, _pitch / 2.0)) < 9.0


# --- stepped buildings -------------------------------------------------------------------

## The block's lot as strips STEP wide, each built as deep as it can go before it comes
## within PAVE of something open. Pairs of strips are one building (one height, one face),
## so the cut edge steps back in a steady rhythm. The strips run whichever way keeps more.
func _stepped_block(cell: Vector2i) -> void:
	var c := _centre2(cell)
	var room := _room(c)
	var parts := _strips(c, room, true)
	var other := _strips(c, room, false)
	if _area(other) > _area(parts):
		parts = other
	var dock: bool = isl.zone[cell] == "dock"
	var looks := {}
	for part: Dictionary in parts:
		var key: Vector2i = part["group"]
		if not looks.has(key):
			var h := rng.randf_range(6.0, 13.0) if dock else rng.randf_range(12.0, 38.0)
			if not dock and rng.randf() < 0.18:
				h = rng.randf_range(44.0, 70.0)
			looks[key] = {"h": h, "face": isl._pick("dock" if dock else "mid"), "signed": false}
		var look: Dictionary = looks[key]
		var r: Rect2 = part["rect"]
		var h: float = look["h"]
		var mid := r.get_center()
		isl._box(look["face"], Vector3(mid.x, h / 2.0, mid.y), Vector3(r.size.x, h, r.size.y), 5.0, true, "roof")
		isl.gf.note(Vector3(mid.x, h / 2.0, mid.y), Vector3(r.size.x, h, r.size.y), isl.zone[cell], "stepped")
		if part["first"]:
			isl._roof(Vector3(mid.x, h, mid.y), r.size.x, r.size.y)    # one roof's worth of parapet and plant per pair
		if not look["signed"] and rng.randf() < 0.7:
			look["signed"] = true
			var g := _toward_open(mid)
			isl._sign(mid.x, mid.y, r.size.x, r.size.y, g.x, g.y)
		if h > 44.0 and part["first"]:
			isl._beacon(Vector3(mid.x, h, mid.y))


## Where the lot may be built on: a ROOM_N x ROOM_N grid over it, ROOM_STEP apart, of how far
## each point is beyond the setback (negative: keep clear).
func _room(c: Vector2) -> PackedFloat32Array:
	var room := PackedFloat32Array()
	for j in ROOM_N:
		for i in ROOM_N:
			var p := c + Vector2(-LOT + i * ROOM_STEP, -LOT + j * ROOM_STEP)
			room.append(open(p) - PAVE - (MOUTH_SETBACK if _at_mouth(p) else 0.0))
	return room


## The strips of a lot: {"rect": Rect2 (x, z), "group": Vector2i, "first": bool}.
func _strips(c: Vector2, room: PackedFloat32Array, along_x: bool) -> Array:
	var out: Array = []
	for k in 6:
		var a := -LOT + k * STEP
		var i0 := ceili((a + LOT) / ROOM_STEP - 0.01)
		var i1 := floori((a + STEP + LOT) / ROOM_STEP + 0.01)
		var runs: Array = []
		var start := -1
		for j in ROOM_N + 1:
			var ok := j < ROOM_N
			for i in range(i0, mini(i1, ROOM_N - 1) + 1):
				if not ok:
					break
				ok = room[(j * ROOM_N + i) if along_x else (i * ROOM_N + j)] >= 0.0
			if ok and start < 0:
				start = j
			elif not ok and start >= 0:
				runs.append(Vector2(-LOT + start * ROOM_STEP, -LOT + (j - 1) * ROOM_STEP))
				start = -1
		var n := 0
		for run: Vector2 in runs:
			if run.y - run.x < MIN_RUN:
				continue
			var rect := Rect2(c + Vector2(a, run.x), Vector2(STEP, run.y - run.x)) if along_x else \
				Rect2(c + Vector2(run.x, a), Vector2(run.y - run.x, STEP))
			out.append({"rect": rect, "group": Vector2i(k / 2, n), "first": k % 2 == 0})
			n += 1
	return out


func _area(parts: Array) -> float:
	var sum := 0.0
	for part: Dictionary in parts:
		sum += (part["rect"] as Rect2).get_area()
	return sum


## Which way (signs on x and z) the nearest open place lies, for a shop sign to face it.
func _toward_open(p: Vector2) -> Vector2:
	var gx := open(p + Vector2(1, 0)) - open(p - Vector2(1, 0))
	var gz := open(p + Vector2(0, 1)) - open(p - Vector2(0, 1))
	return Vector2(-1.0 if gx > 0.0 else 1.0, -1.0 if gz > 0.0 else 1.0)


# --- ground surfaces ------------------------------------------------------------------------

func _grass(p: Vector2) -> float:
	return maxf(park(p), -minf(_gravel(p), _pond(p) - 0.6))


func _gravel(p: Vector2) -> float:
	var c: Vector2 = PARK["centre"]
	var ring := absf(p.distance_to(c) - PARK["path"]) - 0.8
	var spine := maxf(absf(p.x - c.x) - 0.9, p.y - PARK["edge"])    # in from the street to the ring path
	return maxf(minf(ring, spine), maxf(park(p), -_pond(p) - 0.6))


func _pond(p: Vector2) -> float:
	return p.distance_to(PARK["pond"]) - PARK["pond_r"]


## Fills the part of the rectangle lo..hi where f(p) < 0 with flat ground in `key` at
## height y, on a TILE grid. Tiles that an edge crosses are clipped along it (f is
## interpolated along the tile's sides), so curves come out smooth, not stepped.
func _fill(key: String, lo: Vector2, hi: Vector2, f: Callable, y: float) -> void:
	var nx := roundi((hi.x - lo.x) / TILE)
	var nz := roundi((hi.y - lo.y) / TILE)
	var vals := PackedFloat32Array()
	for j in nz + 1:
		for i in nx + 1:
			vals.append(f.call(lo + Vector2(i, j) * TILE))
	for j in nz:
		for i in nx:
			var idx := [j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i]
			var pts := [lo + Vector2(i, j) * TILE, lo + Vector2(i + 1, j) * TILE, lo + Vector2(i + 1, j + 1) * TILE, lo + Vector2(i, j + 1) * TILE]
			var poly := PackedVector2Array()
			for m in 4:
				var va: float = vals[idx[m]]
				var vb: float = vals[idx[(m + 1) % 4]]
				if va <= 0.0:
					poly.append(pts[m])
				if (va <= 0.0) != (vb <= 0.0):
					poly.append((pts[m] as Vector2).lerp(pts[(m + 1) % 4], va / (va - vb)))
			if poly.size() >= 3:
				_flat(key, poly, y)


## A flat polygon facing up, fanned from its first corner, UVs in world metres / 4.
func _flat(key: String, poly: PackedVector2Array, y: float) -> void:
	var mid := Vector2.ZERO
	for p in poly:
		mid += p
	mid /= poly.size()
	var st: SurfaceTool = isl._batch(key, Vector3(mid.x, y, mid.y))
	for k in range(1, poly.size() - 1):
		_tri_up(st, poly[0], poly[k], poly[k + 1], y)


func _tri_up(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, y: float) -> void:
	# Front faces wind clockwise seen from above (the island's rule).
	if (b - a).cross(c - a) < 0.0:
		var t := b
		b = c
		c = t
	for p in [a, b, c]:
		st.set_normal(Vector3.UP)
		st.set_uv(p / 4.0)
		st.add_vertex(Vector3(p.x, y, p.y))


## A flat band along a polyline, from `off0` to `off1` across it (right is positive),
## at height y. Consecutive pieces share their cross-sections, so the band has no seams.
func _band(key: String, pts: PackedVector2Array, nrm: PackedVector2Array, off0: float, off1: float, y: float) -> void:
	for k in pts.size() - 1:
		var q := PackedVector2Array([pts[k] + nrm[k] * off0, pts[k] + nrm[k] * off1, pts[k + 1] + nrm[k + 1] * off1, pts[k + 1] + nrm[k + 1] * off0])
		_flat(key, q, y)


## An upright face along a polyline at offset `off`, from y0 to y1, facing `side` (+1 right).
func _side(key: String, pts: PackedVector2Array, nrm: PackedVector2Array, off: float, y0: float, y1: float, side: float) -> void:
	for k in pts.size() - 1:
		var a := pts[k] + nrm[k] * off
		var b := pts[k + 1] + nrm[k + 1] * off
		var n := Vector3(nrm[k].x, 0, nrm[k].y) * side
		var st: SurfaceTool = isl._batch(key, Vector3(a.x, y0, a.y))
		var quad := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		var len_ab := a.distance_to(b)
		var uvs := [Vector2(0, y0), Vector2(len_ab, y0), Vector2(len_ab, y1), Vector2(0, y1)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			var order: Array = t
			if ((quad[t[1]] as Vector3) - quad[t[0]]).cross((quad[t[2]] as Vector3) - quad[t[0]]).dot(n) > 0.0:
				order = [t[0], t[2], t[1]]
			for i in order:
				st.set_normal(n)
				st.set_uv(uvs[i] / 2.0)
				st.add_vertex(quad[i])


## A circle (or arc from a0 to a1) as a polyline with outward normals.
func _arc(c: Vector2, r: float, a0: float, a1: float, pieces: int) -> Array:
	var pts := PackedVector2Array()
	var nrm := PackedVector2Array()
	for k in pieces + 1:
		var a := lerpf(a0, a1, float(k) / pieces)
		var d := Vector2(cos(a), sin(a))
		pts.append(c + d * r)
		nrm.append(d)
	return [pts, nrm]


## The runs of a polyline (with normals) where `keep(p, n)` holds, as [pts, nrm] pairs.
func _runs(pts: PackedVector2Array, nrm: PackedVector2Array, keep: Callable) -> Array:
	var out: Array = []
	var cur_p := PackedVector2Array()
	var cur_n := PackedVector2Array()
	for k in pts.size():
		if keep.call(pts[k], nrm[k]):
			cur_p.append(pts[k])
			cur_n.append(nrm[k])
			continue
		if cur_p.size() >= 2:
			out.append([cur_p, cur_n])
		cur_p = PackedVector2Array()
		cur_n = PackedVector2Array()
	if cur_p.size() >= 2:
		out.append([cur_p, cur_n])
	return out


## A painted line `width` wide at offset `off` along a polyline wherever keep(p, n) holds,
## solid, or dashed: `dash` samples on, `gap` off.
func _line(key: String, pts: PackedVector2Array, nrm: PackedVector2Array, off: float, width: float, y: float,
		keep: Callable, dash := 0, gap := 0) -> void:
	for run: Array in _runs(pts, nrm, keep):
		var rp: PackedVector2Array = run[0]
		var rn: PackedVector2Array = run[1]
		if dash == 0:
			_band(key, rp, rn, off - width / 2.0, off + width / 2.0, y)
			continue
		var k := 0
		while k < rp.size() - 1:
			var end := mini(k + dash, rp.size() - 1)
			_band(key, rp.slice(k, end + 1), rn.slice(k, end + 1), off - width / 2.0, off + width / 2.0, y)
			k += dash + gap


## A kerb's stripe (KERB) just inside a carriageway's edge, which runs `off` across a polyline,
## wherever pavement lies beyond it (on side `s`): that is, in the blocks and not where a
## grid street, the park or the plaza meets the road.
func _kerb_line(pts: PackedVector2Array, nrm: PackedVector2Array, off: float, s: float) -> void:
	var edge := PackedVector2Array()
	for k in pts.size():
		edge.append(pts[k] + nrm[k] * off)
	var paved := func(p: Vector2, n: Vector2) -> bool:
		var out: Vector2 = p + n * s * 0.5
		return _in_block(out) and open(out) > 0.1
	for run: Array in _runs(edge, nrm, paved):
		_band(KERB, run[0], run[1], -0.14, 0.14, MARK_Y + 0.01)


## An upright box in any heading: centre of its base, half sizes, and its x axis (x, z).
func _obox(key: String, base: Vector3, size: Vector3, axis: Vector2) -> void:
	var x := Vector3(axis.x, 0, axis.y).normalized()
	var z := x.cross(Vector3.UP)
	var st: SurfaceTool = isl._batch(key, base)
	var c := base + Vector3(0, size.y / 2.0, 0)
	for face in [[x, z, size.x, size.z], [-x, z, size.x, size.z], [z, x, size.z, size.x], [-z, x, size.z, size.x], [Vector3.UP, x, size.y, size.x]]:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v := n.cross(u).normalized()
		var depth: float = (size.y if n == Vector3.UP else face[2]) / 2.0
		var su: float = (face[3] as float) / 2.0
		var sv: float = (size.z if n == Vector3.UP else size.y) / 2.0
		var o: Vector3 = c + n * depth
		var quad := [o - u * su - v * sv, o + u * su - v * sv, o + u * su + v * sv, o - u * su + v * sv]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			var order: Array = t
			if ((quad[t[1]] as Vector3) - quad[t[0]]).cross((quad[t[2]] as Vector3) - quad[t[0]]).dot(n) > 0.0:
				order = [t[0], t[2], t[1]]
			for i in order:
				st.set_normal(n)
				st.set_uv(uvs[i])
				st.add_vertex(quad[i])


## Collision for a box in any heading, in the island chunk under it.
func _osolid(base: Vector3, size: Vector3, axis: Vector2) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var x := Vector3(axis.x, 0, axis.y).normalized()
	cs.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), base + Vector3(0, size.y / 2.0, 0))
	isl._chunk(base)["body"].add_child(cs)


# --- the places' markings and furniture ----------------------------------------------------

## Everything that spans cells, once every block is built and the island's courier
## points exist (so theirs come first and keep their places).
func finish() -> void:
	_boulevard()
	_roundabout()
	_crescent_street()
	_park()
	_plaza()
	_drops()
	w.roads.keep_clear.append(_keep_clear)


## Where a summoned vehicle must not be set down: the roundabout's island and the park.
func _keep_clear(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return _island(q) < 2.5 or park(q) < 2.5


## True over the boulevard's carriageway in a block (not a crossing street), `inset` in
## from the block's edge, and outside the ring.
func _boulevard_in_block(p: Vector2, inset: float) -> bool:
	return _in_block(p, inset) and _ring_radius(p) > ROUNDABOUT["outer"] + 0.5


func _boulevard() -> void:
	var half: float = BOULEVARD["half"]
	var med: float = BOULEVARD["median"]
	var in_block := func(p: Vector2, _n: Vector2) -> bool: return _boulevard_in_block(p, 0.0)
	var median_here := func(p: Vector2, _n: Vector2) -> bool: return _boulevard_in_block(p, 1.0)
	var crossing := func(p: Vector2, n: Vector2) -> bool:
		return _ring_radius(p) > ROUNDABOUT["outer"] + 0.5 and not median_here.call(p, n)
	# Edge lines and dashed lane lines in the blocks; the crossings with the grid streets
	# are left clear, so those read as streets going straight over.
	for s in [-1.0, 1.0]:
		_line("marking", line, normal, s * (half - 0.35), 0.16, MARK_Y, in_block)
		_line("marking", line, normal, s * float(BOULEVARD["dash"]), 0.14, MARK_Y, in_block, 2, 3)
		_kerb_line(line, normal, s * (half - 0.1), s)
	# The raised median, with a pale painted stripe along its top. Across the crossings it is a
	# flush stripe, so cross traffic drives over it. (Lit neon until 30 Nov.)
	for run: Array in _runs(line, normal, median_here):
		var rp: PackedVector2Array = run[0]
		var rn: PackedVector2Array = run[1]
		_band("concrete", rp, rn, -med, med, MEDIAN_H)
		for s in [-1.0, 1.0]:
			_side("concrete", rp, rn, s * med, 0.0, MEDIAN_H, s)
		_band("marking", rp, rn, -0.35, 0.35, MEDIAN_H + 0.005)
	_line("marking", line, normal, 0.0, 0.7, MARK_Y + 0.005, crossing)
	# Lamps down the median, each with a head over both carriageways.
	var spacing: float = BOULEVARD["lamps"]
	for k in range(1, line.size()):
		if floori(k * SAMPLE / spacing) == floori((k - 1) * SAMPLE / spacing) or not _boulevard_in_block(line[k], 3.0):
			continue
		var p := line[k]
		var n := normal[k]
		isl._box("metal", Vector3(p.x, 3.5, p.y), Vector3(0.22, 7.0, 0.22), 1.0, true)
		_obox("metal", Vector3(p.x, 6.9, p.y), Vector3(5.0, 0.12, 0.14), n)
		for s in [-1.0, 1.0]:
			var head: Vector2 = p + n * s * 2.3
			_obox("lamp_cool", Vector3(head.x, 6.72, head.y), Vector3(0.9, 0.14, 0.5), n)
		isl._light(Vector3(p.x, LAMP_LIGHT_Y, p.y), COOL, 1.1)


func _roundabout() -> void:
	var c: Vector2 = ROUNDABOUT["centre"]
	var isle: float = ROUNDABOUT["island"]
	var outer: float = ROUNDABOUT["outer"]
	var always := func(_p: Vector2, _n: Vector2) -> bool: return true
	var in_block := func(p: Vector2, n: Vector2) -> bool: return _in_block(p + n * 0.8)
	var lane: Array = _arc(c, ROUNDABOUT["lane"], 0.0, TAU, 120)
	_line("marking", lane[0], lane[1], 0.0, 0.14, MARK_Y, always, 2, 2)
	var inner: Array = _arc(c, isle + 0.45, 0.0, TAU, 96)
	_line("marking", inner[0], inner[1], 0.0, 0.16, MARK_Y, always)
	var rim: Array = _arc(c, outer, 0.0, TAU, 160)
	_line("marking", rim[0], rim[1], -0.4, 0.16, MARK_Y, in_block)
	_kerb_line(rim[0], rim[1], -0.1, 1.0)
	# The island's kerb, with a reflective stripe along it.
	var edge: Array = _arc(c, isle, 0.0, TAU, 48)
	_band("concrete", edge[0], edge[1], -0.5, 0.0, PAVING_Y + MEDIAN_H)
	_side("concrete", edge[0], edge[1], 0.0, 0.0, PAVING_Y + MEDIAN_H, 1.0)
	_band("road_stripe0", edge[0], edge[1], -0.32, -0.12, PAVING_Y + MEDIAN_H + 0.005)
	var pts: PackedVector2Array = edge[0]
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var mid := (a + b) / 2.0 - (a + b - 2.0 * c).normalized() * 0.25
		_osolid(Vector3(mid.x, 0.0, mid.y), Vector3(a.distance_to(b) + 0.1, 0.45, 0.5), (b - a))
	_column(Vector3(c.x, 0.0, c.y))
	# Lamps round the outside, on the cut fronts of the four blocks facing the island
	# square on, clear of the corners where vehicles swing out of the ring into the streets.
	for k in 8:
		var a := (k / 2) * PI / 2.0 + (-1.0 if k % 2 == 0 else 1.0) * deg_to_rad(ROUNDABOUT["lamp_angle"])
		var d := Vector2(cos(a), sin(a))
		var foot := c + d * (outer + 1.5)
		if not _in_block(foot, 0.4) or open(foot) < 0.8:
			continue
		_lamp(foot, -d, WARM)


## The roundabout's landmark: a mast of screens and neon on a plinth, ringed by halos
## of light at four heights that read as circles from the air and as rings from the street.
func _column(base: Vector3) -> void:
	isl._box("concrete", base + Vector3(0, 0.6, 0), Vector3(6.0, 1.2, 6.0), 2.0, true)
	isl._box("road_stripe1", base + Vector3(0, 1.22, 0), Vector3(6.2, 0.1, 6.2), 0.0)
	isl._box("metal", base + Vector3(0, 25.0, 0), Vector3(2.4, 48.0, 2.4), 2.0, true)
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			isl._box("tube_white", base + Vector3(a * 1.25, 25.0, b * 1.25), Vector3(0.22, 48.0, 0.22), 0.0)
	# Sign panels on the four faces, lit from within: the column's face from down the avenue.
	for side in 4:
		var d := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side] as Vector3
		var size := Vector3(0.2, 11.0, 2.0) if d.x != 0.0 else Vector3(2.0, 11.0, 0.2)
		isl._box("sign%d" % ((side * 2 + 1) % w.NEON.size()), base + d * 1.32 + Vector3(0, 17.0, 0), size, 0.0)
	for k in 4:
		var r := 7.0 - k * 1.3
		var y := 9.0 + k * 11.0
		var halo: Array = _arc(Vector2(base.x, base.z), r, 0.0, TAU, 32)
		var key := "neon_dim%d" % (0 if k % 2 == 0 else 1)   # the landmark keeps its colour, dimmed
		_band(key, halo[0], halo[1], -0.3, 0.3, y + 0.5)
		_flat_band_down(key, halo[0], halo[1], -0.3, 0.3, y)
		_side(key, halo[0], halo[1], 0.3, y, y + 0.5, 1.0)
		_side(key, halo[0], halo[1], -0.3, y, y + 0.5, -1.0)
		# Spokes holding the halo.
		for s in 4:
			var a := s * PI / 2.0 + PI / 4.0
			var tip := Vector2(base.x, base.z) + Vector2(cos(a), sin(a)) * r
			var mid := (tip + Vector2(base.x, base.z)) / 2.0
			_obox("metal", Vector3(mid.x, y + 0.15, mid.y), Vector3(r, 0.18, 0.18), tip - Vector2(base.x, base.z))
	isl._box("beacon", base + Vector3(0, 49.4, 0), Vector3(0.8, 0.8, 0.8), 0.0)
	for k in 4:
		var d := Vector3(cos(k * PI / 2.0), 0, sin(k * PI / 2.0))
		isl._light(base + d * 9.0 + Vector3(0, 3.0, 0), w.NEON[k % 2], 1.4)


## The underside of a band (for halos seen from below).
func _flat_band_down(key: String, pts: PackedVector2Array, nrm: PackedVector2Array, off0: float, off1: float, y: float) -> void:
	for k in pts.size() - 1:
		var q := PackedVector2Array([pts[k] + nrm[k] * off0, pts[k] + nrm[k] * off1, pts[k + 1] + nrm[k + 1] * off1, pts[k + 1] + nrm[k + 1] * off0])
		var st: SurfaceTool = isl._batch(key, Vector3(q[0].x, y, q[0].y))
		for t in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector2 = q[t[0]]
			var b: Vector2 = q[t[1]]
			var cc: Vector2 = q[t[2]]
			if (b - a).cross(cc - a) > 0.0:
				var tmp := b
				b = cc
				cc = tmp
			for v in [a, b, cc]:
				st.set_normal(Vector3.DOWN)
				st.set_uv(v / 4.0)
				st.add_vertex(Vector3(v.x, y, v.y))


## A street lamp at `foot` leaning toward `toward` (x, z), with its light.
func _lamp(foot: Vector2, toward: Vector2, col: Color, tall := 6.0, strength := 0.9) -> void:
	isl._box("metal", Vector3(foot.x, tall / 2.0, foot.y), Vector3(0.16, tall, 0.16), 1.0, true)
	var arm := foot + toward * 0.9
	_obox("metal", Vector3(arm.x, tall - 0.1, arm.y), Vector3(1.8, 0.1, 0.12), toward)
	var head := foot + toward * 1.6
	_obox("lamp" if col == WARM else "lamp_cool", Vector3(head.x, tall - 0.24, head.y), Vector3(0.7, 0.14, 0.5), toward)
	isl._light(Vector3(head.x, tall - 0.8, head.y), col, strength)


func _crescent_street() -> void:
	var c: Vector2 = CRESCENT["centre"]
	var r: float = CRESCENT["radius"]
	var half: float = CRESCENT["half"]
	var arc: Array = _arc(c, r, PI, TAU, 80)
	var in_block := func(p: Vector2, _n: Vector2) -> bool: return _in_block(p) and p.y < c.y - 4.0
	_line("marking", arc[0], arc[1], 0.0, 0.14, MARK_Y, in_block, 2, 2)
	for s in [-1.0, 1.0]:
		_line("marking", arc[0], arc[1], s * (half - 0.3), 0.14, MARK_Y, in_block)
		_kerb_line(arc[0], arc[1], s * (half - 0.1), s)
	for k in int(CRESCENT["lamps"]):
		var a := PI + (k + 0.5) * PI / float(CRESCENT["lamps"])
		var d := Vector2(cos(a), sin(a))
		var foot := c + d * (r + half + 1.3)
		if _in_block(foot, 0.4) and open(foot) > 0.8:
			_lamp(foot, -d, WARM, 5.0)


func _park() -> void:
	var c: Vector2 = PARK["centre"]
	var path: float = PARK["path"]
	# A few low lamps on the path, and benches facing it: the park stays mostly dark.
	for a in [PI * 1.12, PI * 1.5, PI * 1.88]:
		var d := Vector2(cos(a), sin(a))
		_lamp(c + d * (path - 1.3), d, WARM, 3.4)
	for a in [PI * 1.25, PI * 1.38, PI * 1.62, PI * 1.75]:
		var d := Vector2(cos(a), sin(a))
		var at := c + d * (path + 1.5)
		var t := Vector2(-d.y, d.x)
		_obox("stall_wood", Vector3(at.x, 0.42, at.y), Vector3(1.6, 0.06, 0.45), t)
		for s in [-0.65, 0.65]:
			var leg: Vector2 = at + t * s
			_obox("metal", Vector3(leg.x, PAVING_Y, leg.y), Vector3(0.06, 0.38, 0.4), t)
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < int(PARK["trees"]) and tries < 400:
		tries += 1
		var p := c + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-20.0, -3.0))
		# Well in from the edges, so a long vehicle cutting the crescent's corners misses them.
		if park(p) > -3.0 or _gravel(p) < 1.4 or _pond(p) < 1.6:
			continue
		if placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < 4.2):
			continue
		placed.append(p)
		_tree(p, rng.randf_range(0.85, 1.25))


func _tree(p: Vector2, s: float) -> void:
	isl._box("park_bark", Vector3(p.x, 1.1 * s, p.y), Vector3(0.34, 2.2 * s, 0.34), 1.0, true)
	isl._box("park_leaf", Vector3(p.x, 3.0 * s, p.y), Vector3(2.8 * s, 1.9 * s, 2.8 * s), 2.0)
	isl._box("park_leaf", Vector3(p.x + 0.2, 4.35 * s, p.y - 0.15), Vector3(1.7 * s, 1.0 * s, 1.7 * s), 2.0)


## The plaza's furniture, from the stall kit (stalls.gd), one piece group per corner.
func _plaza() -> void:
	var c: Vector2 = PLAZA["centre"]
	var st = isl.stalls
	var o := Vector3(c.x, 0.0, c.y)
	_kit(o + Vector3(8.5, PAVING_Y, 6.5), Vector3(-1, 0, 0), st._kiosk.bind(1.6, 1.6, true))
	_kit(o + Vector3(-6.0, PAVING_Y, 9.5), Vector3(0, 0, -1), st._vending.bind(2.9, 0.72))
	_kit(o + Vector3(-6.5, PAVING_Y, -8.5), Vector3(1, 0, 0), st._pillar.bind(-0.3))
	_kit(o + Vector3(-9.5, PAVING_Y, -6.0), Vector3(0, 0, 1), st._bench.bind(0.0, -0.4, 1.8))
	_kit(o + Vector3(6.0, PAVING_Y, -9.0), Vector3(0, 0, 1), st._cart.bind(1.8, 1.1))
	for b in [Vector3(5.5, 0, 5.5), Vector3(-5.5, 0, 5.5), Vector3(-5.5, 0, -5.5), Vector3(5.5, 0, -5.5)]:
		_kit(o + b + Vector3(0, PAVING_Y, 0), Vector3(-signf(b.x), 0, 0), st._banner.bind(1.0))
	for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		_lamp(c + s * 10.5, -s.normalized(), WARM, 5.5, 0.6)


## Places one stall-kit piece facing `forward` (along x or z) with its front edge at
## `origin`, drawing from this script's random numbers, and adds the lights it asks for.
func _kit(origin: Vector3, forward: Vector3, piece: Callable) -> void:
	var st = isl.stalls
	var keep: RandomNumberGenerator = st.rng
	var pending: Array = st.pending
	var before := pending.size()     # requests already queued are the stalls' own business
	st.rng = rng
	st._face(origin, forward)
	piece.call()
	st.rng = keep
	for l: Array in pending.slice(before):
		isl._light(l[0], l[1], l[2])
	pending.resize(before)


## Courier drop points on the new places, made the way island._courier_points makes them.
func _drops() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var spots := [["ROUNDABOUT", (ROUNDABOUT["centre"] as Vector2) + Vector2(27.6, 0.0)],
		["BOULEVARD", _boulevard_spot()], ["CRESCENT PARK", (PARK["centre"] as Vector2) + Vector2(2.4, -6.0)]]
	for spot: Array in spots:
		var at: Vector2 = spot[1]
		var pos := Vector3(at.x, 0.6, at.y)
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true)
		drop.name = spot[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		drops.append(drop)
		isl._light(pos + Vector3(-1.2, 1.0, 0.0), green, 0.6)
	# Listed once the world is built, after the Crown's and the Heights' drops, so every
	# earlier drop point keeps its place in the list.
	(func() -> void: w.drop_points.append_array(drops)).call_deferred()


## A spot on the boulevard's pavement near the middle of its run, clear of the kerb
## and of the buildings.
func _boulevard_spot() -> Vector2:
	var mid := line.size() / 2
	for d in line.size():
		var k := mid + (d / 2 if d % 2 == 0 else -(d / 2 + 1))
		if k < 0 or k >= line.size():
			continue
		for s in [1.0, -1.0]:
			var p: Vector2 = line[k] + normal[k] * s * (BOULEVARD["half"] + 1.6)
			if _in_block(p, 2.0) and open(p) > 1.2 and open(p) < PAVE - 1.0:
				return p
	return line[mid]


## The places as lines for the phone's map (world x, z): the boulevard, the ring and the crescent.
func map_lines() -> Array:
	var ring: PackedVector2Array = _arc(ROUNDABOUT["centre"], ROUNDABOUT["lane"], 0.0, TAU, 24)[0]
	var arc: PackedVector2Array = _arc(CRESCENT["centre"], CRESCENT["radius"], PI, TAU, 12)[0]
	return [line, ring, arc]
