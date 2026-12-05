extends RefCounted
## Boulevards (1 Dec 2026; the user: the old city "feels like a go-kart track ... an obstacle course with city
## textures on top"). A few of the 28 m lattice's street lines are widened into boulevards: two lanes each way, a
## parking lane each side, 4 m sidewalks with trees, tall lamps, bus stops and bollards. 25.2 m wall to wall, where
## an ordinary street is 11 m.
##
## The lattice does not move. The room comes from the blocks either side: as island.gd builds a block on a
## boulevard, every box, collision box, light and ground-floor note goes through `fit` first, which
##   - squeezes the block's buildings (everything within the old lot) toward its far side, so the face that stood
##     5.5 m from the street's centre line now stands at FACE (12.6 m), keeping its far face where it was;
##   - cuts flat ground (the block's paving, kerb stripes, ironwork) back to the new kerb (KERB, 8.6 m);
##   - drops the small things that stood on the old pavement or in the street (lamps, props, lane dashes, signs'
##     lights).
## Nothing draws a random number here, and island.gd draws every number it drew before, so every other block of
## the city comes out exactly as it did (layout dump: only the boulevard blocks change). Then `build` dresses the
## boulevards themselves.
##
## Add a boulevard: an entry in SEGMENTS ([axis, k, first, last]: the street line between lattice cells k and k + 1
## on that axis, x = block_centre(k) + 14 for "x", run along the cells first..last on the other axis). Every cell
## either side must be an ordinary "mid" or "dock" block (no ward, core, avenue, market or landmark) and no ramp may
## come down the line: `plan` checks and leaves out a segment that breaks the rule (and says so).

const Props := preload("res://scripts/expansion/flats_props.gd")
const Downtown := preload("res://scripts/downtown.gd")
const Tex := preload("res://scripts/textures.gd")

const SEGMENTS := [
	["x", -5, -1, 5],    # x = -168, the docks' west road, z -70 .. 98
	["x", -3, -3, 2],    # x = -112, west of the ward, z -126 .. 14
	["z", 0, -5, -1],    # z = -28, the west cross boulevard, x -182 .. -70
	["z", 8, -1, 2],     # z = 196, the south side, x -70 .. 14
	["x", 4, -1, 1],     # x = 84, east of the ward, z -70 .. -14
	["z", 4, -1, 1],     # z = 84, south of the ward, x -70 .. -14
]

## Frontage lanes (the road audit, 2 Dec 2026): where a Crown ramp runs down a lattice street its foot cuts the cross
## streets (a low deck with barriers, then side walls to the ground). The blocks either side step back like a
## boulevard's (FR_FACE) and a lane runs beside the ramp from the last open crossing before its foot to the first one
## it clears overhead, so every cut cross street turns onto it. Same format as SEGMENTS; no dressing but a kerb
## stripe, an edge line and a lamp per block side.
const FRONTAGES := [
	["x", 5, -1, 1],     # x = 112, the Crown north ramp: z -84 .. 0 (it cuts z = -56 and z = -28)
	["z", 7, 0, 2],      # z = 168, the Crown west ramp: x -56 .. 28 (it cuts x = -28 and x = 0)
]
const FR_KERB := 7.9       # the frontage lane's kerb from the line (the ramp and its barrier take 4.2)
const FR_FACE := 10.4      # and the building line
## The waterfront (road audit round 2): the old city's coastal streets lay on the seawall's line, so the street was one
## 3 m lane between the blocks' kerb and the wall. Every ordinary block steps back from each edge that faces the water
## like a frontage: kerb WF_KERB from the line, so the carriageway from the wall's face (0.8 m in) to the kerb is
## 7.1 m, two lanes with a centre line; a 2.5 m pavement to the building line WF_FACE.
const WF_KERB := 7.9
const WF_FACE := 10.4
const WF_WALL := 0.8       # the seawall's thickness, on the land side of the line

const LANE := 3.2          # two lanes each way
const PARK := 6.4          # the parking lane's inner edge (from the centre line)
const KERB := 8.6          # kerb line
const FACE := 12.6         # building line: a 4 m sidewalk
const OLD_FACE := 5.5      # where the block's buildings stood (island: half the block 10 m, less the 1.5 m pavement)
const LOT := 8.5           # block centre to the old building line
const SIDE_GAIN := 1.5     # ordinary blocks step back this far from every side street (pavement 1.5 -> 3 m)
const LOT_ONE_IN := 9      # about one ordinary block in this many becomes a pocket park or a coin car park
const DROP := 5.0          # small things whose middle is nearer the centre line than this are dropped
const SPAN := 10.0         # a block's paving runs this far either way of its centre along the boulevard
const SEED := 11226
var DEBUG := OS.get_environment("LOWLIGHT_BLVD_DEBUG") != ""
const PAINTS := [Color(0.78, 0.78, 0.76), Color(0.1, 0.1, 0.11), Color(0.46, 0.48, 0.5), Color(0.5, 0.15, 0.12),
	Color(0.2, 0.26, 0.34), Color(0.66, 0.63, 0.55), Color(0.22, 0.3, 0.25), Color(0.8, 0.8, 0.78)]   # white, black, silver, oxblood, navy, beige, bottle

var isl
var w
var on := false            # `fit` acts only while island.gd builds the blocks
var maps := {}             # Vector2i cell -> [[axis 0 | 2, X (the line), s (+1: the line is on the cell's + side)]]
var lots := {}             # Vector2i cell -> {0: Vector2 x span, 2: Vector2 z span}: where an ordinary block's lot now is
var open_lots := {}        # Vector2i cell -> "park" | "parking": blocks with no buildings
var segments: Array = []   # the segments kept by `plan`: [axis 0 | 2, X, along from, along to, cells]
var frontages: Array = []  # the same for FRONTAGES
var waterfront: Array = [] # [cell, Vector2i toward the water]: every ordinary block's edge that faces the sea
var stats := {"squeezed": 0, "cut": 0, "dropped": 0, "lights_dropped": 0}
var rng := RandomNumberGenerator.new()
## Street lamps' lights (y 4.2) as the island first placed them, where a boulevard moved or dropped them: stalls.gd
## steers its pavement props round these instead (`lamps_moved` are where they went), so its random numbers come out
## exactly as before and no other block's props move.
## Where people can be, for city_crowd.gd (records only: nothing here reads them). seats: [seat point (y = seat top),
## facing]; stands: [point, facing]; trees: trunk feet on the sidewalks.
var people := {"seats": [], "stands": [], "trees": []}
var parked: Array = []   # [foot, forward, width, length] of every parked car drawn (checks; nothing reads it in play)
var lamps_dropped: Array[Vector3] = []
var lamps_moved := {}
## Downtown's avenues (downtown.gd, expansion piece 4): their map entries carry a sixth field, "avenue"; the downtown
## blocks they squeeze have their lots in `core_lots` (not `lots`, which the ordinary blocks' kits read).
var downtown := Downtown.new()
var core_lots := {}
## Night-market cells on the coast (round 4): `fit` cuts their flat ground to the waterfront's kerb and drops anything
## standing past its building line; stalls.gd leaves out whole pieces there (`clip_lines`).
var clips := {}


func plan(island) -> void:
	isl = island
	w = island.w
	for seg in SEGMENTS:
		var ax: int = 0 if seg[0] == "x" else 2
		var k: int = seg[1]
		var cells: Array = []
		var good := true
		for t in range(int(seg[2]), int(seg[3]) + 1):
			var a := Vector2i(k, t) if ax == 0 else Vector2i(t, k)
			var b := a + (Vector2i(1, 0) if ax == 0 else Vector2i(0, 1))
			if not (_plain(a) and _plain(b)):
				good = false
			cells.append([a, b])
		var X: float = w.block_centre(k) + w.PITCH / 2.0
		if good:
			for t in range(int(seg[2]), int(seg[3]) + 1):
				var c: float = w.block_centre(t)
				for f in [-SPAN, 0.0, SPAN]:
					var p := Vector3(X, 0, c + f) if ax == 0 else Vector3(c + f, 0, X)
					if w.roads.blocks_street(p):
						good = false
		if not good:
			push_warning("boulevards.gd: segment %s left out (a cell is not an ordinary block, or a ramp comes down it)" % str(seg))
			continue
		for pair in cells:
			_add_map(pair[0], ax, X, 1.0)
			_add_map(pair[1], ax, X, -1.0)
		segments.append([ax, X, w.block_centre(int(seg[2])), w.block_centre(int(seg[3])), cells])
	# Downtown's avenues: before the frontages and the waterfront, so the blocks they touch are never pocket parks.
	downtown.plan(self)
	for fr in FRONTAGES:
		var ax: int = 0 if fr[0] == "x" else 2
		var k: int = fr[1]
		var X: float = w.block_centre(k) + w.PITCH / 2.0
		var cells: Array = []
		for t in range(int(fr[2]), int(fr[3]) + 1):
			var a := Vector2i(k, t) if ax == 0 else Vector2i(t, k)
			var b := a + (Vector2i(1, 0) if ax == 0 else Vector2i(0, 1))
			for pair in [[a, 1.0], [b, -1.0]]:
				if _plain(pair[0]):
					_add_map(pair[0], ax, X, pair[1], FR_FACE, FR_KERB)
				else:
					push_warning("boulevards.gd: frontage %s: block %s is not an ordinary block" % [str(fr), str(pair[0])])
			cells.append([a, b])
		frontages.append([ax, X, w.block_centre(int(fr[2])), w.block_centre(int(fr[3])), cells])
	# The waterfront: every ordinary block's edge on the sea steps back (after the boulevards and frontages, so a
	# block's pocket park or car park is decided by those alone: `streets`).
	# Round 4: the other kinds of block on the coast step back too, each its own way (`wf_kind`): downtown blocks
	# through `core_lots` like the avenues' (their towers squeezed), avenues.gd's blocks through a term in its
	# `open` (`avenues.wf`: pavement and stepped buildings keep clear of the band), the night markets by leaving out
	# what stood in the band (`clips`; stalls.gd drops whole pieces). Harbour Tower stays (the penthouse is fixed).
	var streets := maps.duplicate()
	for i in range(isl.LO, isl.HI + 1):
		for j in range(isl.LO, isl.HI + 1):
			var cell := Vector2i(i, j)
			var kind := wf_kind(cell)
			if kind == "":
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if isl.land.has(cell + d):
					continue
				var ax: int = 0 if d.x != 0 else 2
				var X: float = w.block_centre(i if ax == 0 else j) + float(d.x + d.y) * w.PITCH / 2.0
				_add_map(cell, ax, X, float(d.x + d.y), WF_FACE, WF_KERB)
				waterfront.append([cell, d])
				if kind == "avenue":
					isl.avenues.add_waterfront(cell, ax, X, float(d.x + d.y), WF_KERB)
				elif kind == "market":
					clips[cell] = true
	# Where the coast turns into a notch (the sea on a block's diagonal, land on both sides), the two waterfronts meet
	# only at the corner of the crossing: a block avenues.gd draws there gives up a quarter circle of kerb radius
	# round that corner (round 4: the harbour waterfront's turns by the boulevard were a 3.5 m chicane).
	for cell: Vector2i in isl.avenues.cells:
		for diag in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			if not isl.land.has(cell + diag) and isl.land.has(cell + Vector2i(diag.x, 0)) and isl.land.has(cell + Vector2i(0, diag.y)):
				var corner: Vector2 = Vector2(w.block_centre(cell.x), w.block_centre(cell.y)) + Vector2(diag) * w.PITCH / 2.0
				isl.avenues.add_corner(cell, corner, WF_KERB)
	# Every ordinary block: its buildings step back SIDE_GAIN from each side street (a 3 m pavement), FACE from a
	# boulevard; some blocks are given over to a pocket park or a coin car park instead (`open_lots`).
	for i in range(isl.LO, isl.HI + 1):
		for j in range(isl.LO, isl.HI + 1):
			var cell := Vector2i(i, j)
			if not _plain(cell):
				continue
			var c := Vector2(w.block_centre(i), w.block_centre(j))
			var lot := {0: Vector2(c.x - LOT + SIDE_GAIN, c.x + LOT - SIDE_GAIN), 2: Vector2(c.y - LOT + SIDE_GAIN, c.y + LOT - SIDE_GAIN)}
			for m in maps.get(cell, []):
				var ax: int = m[0]
				var edge: float = float(m[1]) - float(m[2]) * face_of(m)
				var span: Vector2 = lot[ax]
				if float(m[2]) > 0.0:
					span.y = edge
				else:
					span.x = edge
				lot[ax] = span
			lots[cell] = lot
			var h: int = isl._cell_hash(cell)
			if not streets.has(cell) and not maps.has(cell) and h % LOT_ONE_IN == 3:
				open_lots[cell] = "parking" if (isl.zone[cell] == "dock" or absi(hash(cell)) % 5 < 2) else "park"
	# Downtown blocks an avenue runs beside: the old lot (8.5 m each way, no side streets' step back), its avenue sides
	# moved to FACE.
	for cell in maps:
		if lots.has(cell) or not isl.land.has(cell) or isl.zone[cell] != "core":
			continue
		var c := Vector2(w.block_centre(cell.x), w.block_centre(cell.y))
		var lot := {0: Vector2(c.x - LOT, c.x + LOT), 2: Vector2(c.y - LOT, c.y + LOT)}
		for m in maps[cell]:
			var ax: int = m[0]
			var edge: float = float(m[1]) - float(m[2]) * face_of(m)
			var span: Vector2 = lot[ax]
			if float(m[2]) > 0.0:
				span.y = edge
			else:
				span.x = edge
			lot[ax] = span
		core_lots[cell] = lot


## How a block steps back from the sea: "plain" (an ordinary block, `lots`), "core" (a downtown block, `core_lots`),
## "avenue" (avenues.gd draws it), "market" (a night market: `clips`), or "" (stays: off the coast's list, a landmark).
func wf_kind(cell: Vector2i) -> String:
	if _plain(cell):
		return "plain"
	if not isl.land.has(cell) or cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME]:
		return ""
	var z: String = isl.zone[cell]
	if z == "ward":
		return ""
	if isl.stalls.markets.has(cell):
		return "market"
	if isl.avenues.owns(cell):
		return "avenue"
	if z == "core" and not isl.upper.PLAZAS.has(cell):
		return "core"
	return ""


func _plain(cell: Vector2i) -> bool:
	if not isl.land.has(cell):
		return false
	var z: String = isl.zone[cell]
	if z != "mid" and z != "dock":
		return false
	if isl.avenues.owns(cell) or isl.stalls.markets.has(cell):
		return false
	return not (cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME])


func _add_map(cell: Vector2i, ax: int, X: float, s: float, face := FACE, kerb := KERB, kind := "") -> void:
	if not maps.has(cell):
		maps[cell] = []
	if kind == "":
		maps[cell].append([ax, X, s, face, kerb])
	else:
		maps[cell].append([ax, X, s, face, kerb, kind])


## A block's lot as built ({0: x span, 2: z span}): an ordinary block's (`lots`), a downtown block an avenue squeezes
## (`core_lots`), or {} for a block nothing squeezes.
func lot_of(cell: Vector2i) -> Dictionary:
	if lots.has(cell):
		return lots[cell]
	return core_lots.get(cell, {})


## True if the map entry is one of downtown's avenues.
static func is_avenue(m: Array) -> bool:
	return m.size() > 5 and m[5] == "avenue"


## A map entry's building line and kerb, from its line (a boulevard's FACE and KERB, a frontage's FR_FACE, FR_KERB).
static func face_of(m: Array) -> float:
	return float(m[3])


static func kerb_of(m: Array) -> float:
	return float(m[4])


## True if a boulevard runs along one side of the cell.
func touches(cell: Vector2i) -> bool:
	return maps.has(cell)


# --- the squeeze -------------------------------------------------------------------------------------------

## A box (or a collision box: `solid`) of an ordinary block, as it should now be: [pos, size], or [] to leave it
## out. Anything not in such a block comes back unchanged.
func fit(pos: Vector3, size: Vector3, solid := false) -> Array:
	if not on:
		return [pos, size]
	var cell: Vector2i = w.cell_at(pos)
	var lot: Dictionary = lot_of(cell)
	if lot.is_empty():
		if clips.has(cell):
			return _clip(cell, pos, size, solid)
		return [pos, size]
	var top := pos.y + size.y / 2.0
	if top <= 0.2:
		if solid:
			return [pos, size]                 # the ground's collision stays whole
		return _cut_flat(cell, pos, size)
	var c := Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))
	for ax in [0, 2]:
		var b0: float = pos[ax] - size[ax] / 2.0
		var b1: float = pos[ax] + size[ax] / 2.0
		var lo: float = c[ax] - LOT
		var hi: float = c[ax] + LOT
		if b0 >= lo - 0.6 and b1 <= hi + 0.6:
			# In the lot (or hung on its walls): squeezed into the lot's new span on this axis.
			var span: Vector2 = lot[ax]
			var k := (span.y - span.x) / (hi - lo)
			var n0 := span.x + (b0 - lo) * k
			var n1 := span.x + (b1 - lo) * k
			pos[ax] = (n0 + n1) / 2.0
			if size[ax] > 2.5:
				size[ax] = n1 - n0
			stats["squeezed"] += 1
			continue
		for m in maps.get(cell, []):
			if m[0] != ax:
				continue
			var X: float = m[1]
			if absf(pos[ax] - X) < DROP and size[ax] < 4.0:
				stats["dropped"] += 1
				return []
			if minf(absf(b0 - X), absf(b1 - X)) < face_of(m) - 0.3 and size[ax] < 20.0:
				# Something set out past the lot (a dock's container stack) that would stand in the new street.
				if DEBUG:
					print("BLVD DROPPED ", cell, " ax", ax, " pos ", pos, " size ", size)
				stats["dropped"] += 1
				return []
	return [pos, size]


## Flat ground of a stepped-back block, cut back to the new kerbs ([] if nothing is left).
func _cut_flat(cell: Vector2i, pos: Vector3, size: Vector3) -> Array:
	for m in maps.get(cell, []):
		var ax: int = m[0]
		var X: float = m[1]
		var s: float = m[2]
		var b0: float = pos[ax] - size[ax] / 2.0
		var b1: float = pos[ax] + size[ax] / 2.0
		var kerb := X - s * kerb_of(m)
		if s > 0.0:
			b1 = minf(b1, kerb)
		else:
			b0 = maxf(b0, kerb)
		if b1 - b0 < 0.05:
			stats["dropped"] += 1
			return []
		if not is_equal_approx(b1 - b0, size[ax]):
			stats["cut"] += 1
		pos[ax] = (b0 + b1) / 2.0
		size[ax] = b1 - b0
	return [pos, size]


## A box in a night market on the coast (`clips`): flat ground cut to the kerb, anything else left out if it stands
## past the waterfront's building line.
func _clip(cell: Vector2i, pos: Vector3, size: Vector3, solid: bool) -> Array:
	if pos.y + size.y / 2.0 <= 0.2:
		return [pos, size] if solid else _cut_flat(cell, pos, size)
	for m in maps.get(cell, []):
		var ax: int = m[0]
		var line := float(m[1]) - float(m[2]) * face_of(m)
		var reach: float = pos[ax] + float(m[2]) * size[ax] / 2.0
		if (reach - line) * float(m[2]) > 0.05:
			stats["dropped"] += 1
			return []
	return [pos, size]


## A night market's waterfront building lines: [[axis, line, s]] (s: the sea's side), [] for any other block.
func clip_lines(cell: Vector2i) -> Array:
	var out: Array = []
	if clips.has(cell):
		for m in maps.get(cell, []):
			out.append([int(m[0]), float(m[1]) - float(m[2]) * face_of(m), float(m[2])])
	return out


## A light of such a block: where it goes now, or NAN in x to leave it out.
func fit_light(p: Vector3) -> Vector3:
	if not on:
		return p
	var cell: Vector2i = w.cell_at(p)
	if lot_of(cell).is_empty():
		if clips.has(cell):
			for m in maps[cell]:
				if (p[m[0]] - (float(m[1]) - float(m[2]) * face_of(m))) * float(m[2]) > 0.0:
					stats["lights_dropped"] += 1
					return Vector3(NAN, NAN, NAN)
		return p
	var q := _fit_light(cell, p)
	if is_equal_approx(p.y, 4.2) and q != p:
		lamps_dropped.append(p)
		if not is_nan(q.x):
			lamps_moved[q] = true
	return q


func _fit_light(cell: Vector2i, p: Vector3) -> Vector3:
	var c := Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))
	for ax in [0, 2]:
		var lo: float = c[ax] - LOT
		var hi: float = c[ax] + LOT
		if p[ax] >= lo - 0.6 and p[ax] <= hi + 0.6:
			var span: Vector2 = lot_of(cell)[ax]
			p[ax] = span.x + (p[ax] - lo) * (span.y - span.x) / (hi - lo)
			continue
		for m in maps.get(cell, []):
			if m[0] == ax and absf(p[ax] - float(m[1])) < DROP:
				stats["lights_dropped"] += 1
				return Vector3(NAN, NAN, NAN)
	return p


## For groundfloor.gd: does this face (its plane's middle and outward normal) front a boulevard?
func fronts(plane: Vector3, n: Vector3) -> bool:
	var cell: Vector2i = w.cell_at(plane - n * 0.5)
	if not maps.has(cell):
		return false
	for m in maps[cell]:
		var ax: int = m[0]
		var X: float = m[1]
		var s: float = m[2]
		if n[ax] * s > 0.5 and absf(plane[ax] - (X - s * face_of(m))) < 0.7:
			return true
	return false


## A point the island set on the old pavement (a drop point, a terminal), moved onto the new sidewalk if a
## boulevard took its spot.
func relocate(p: Vector3) -> Vector3:
	var cell: Vector2i = w.cell_at(p)
	if not maps.has(cell):
		return p
	for m in maps[cell]:
		var ax: int = m[0]
		var X: float = m[1]
		var s: float = m[2]
		if absf(p[ax] - X) < face_of(m):
			p[ax] = X - s * (kerb_of(m) + 1.0)
	return p


# --- dressing -------------------------------------------------------------------------------------------------

func _materials() -> void:
	rng.seed = SEED
	var hd: bool = Tex.Hd.size() > 0
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if hd else tex
	isl._def("bv_leaf", Tex.Hd.cached("foliage") if hd else Tex.noise(rng, Color(0.10, 0.22, 0.13), 0.18))
	isl._def("bv_bark", G.call(Tex.noise(rng, Color(0.16, 0.13, 0.10), 0.08), "wood"))
	isl._def("bv_soil", G.call(Tex.noise(rng, Color(0.11, 0.09, 0.07), 0.12), "ground"))
	isl._def("bv_pole", G.call(Tex.noise(rng, Color(0.20, 0.21, 0.21), 0.05), "metal"))
	isl._def("bv_glass", Tex.noise(rng, Color(0.13, 0.15, 0.16), 0.04), 0.02)
	isl._def("bv_paint", G.call(Tex.noise(rng, Color(0.55, 0.52, 0.44), 0.06), "paint"))
	isl._def("bv_bin", G.call(Tex.noise(rng, Color(0.16, 0.19, 0.16), 0.06), "plastic"))
	isl._def("bv_bench", G.call(Tex.noise(rng, Color(0.24, 0.17, 0.11), 0.1), "wood"))
	isl._def("bv_lawn", Tex.Hd.cached("lawn") if hd else Tex.noise(rng, Color(0.14, 0.24, 0.13), 0.14))
	isl._def("bv_kerb", G.call(Tex.noise(rng, Color(0.40, 0.39, 0.37), 0.05), "wall"))
	isl._def("bv_stone", G.call(Tex.noise(rng, Color(0.33, 0.32, 0.30), 0.08), "wall"))
	isl._def("bv_yellow", G.call(Tex.noise(rng, Color(0.62, 0.52, 0.16), 0.05), "paint"))
	isl._def("bv_rail", G.call(Tex.noise(rng, Color(0.62, 0.64, 0.60), 0.05), "paint"))
	for i in PAINTS.size():
		isl._def("pc_paint%d" % i, G.call(Tex.noise(rng, PAINTS[i], 0.02), "paint"))
	isl._def("pc_glass", Tex.noise(rng, Color(0.07, 0.08, 0.09), 0.03), 0.02)
	isl._def("pc_tyre", G.call(Tex.noise(rng, Color(0.05, 0.05, 0.05), 0.05), "plastic"))
	isl._def("pc_trim", G.call(Tex.noise(rng, Color(0.09, 0.09, 0.1), 0.03), "plastic"))
	isl._def("pc_tail", Tex.noise(rng, Color(0.45, 0.05, 0.04), 0.0), 0.35)


## Draws every boulevard (after the blocks, before the ground floors).
func build() -> void:
	on = false
	_materials()
	for seg in segments:
		_segment(seg)
	for fr in frontages:
		_frontage(fr)
	for e in waterfront:
		_waterfront(e[0], e[1])
	for cell in open_lots:
		if open_lots[cell] == "park":
			_park(cell)
		else:
			_coin_parking(cell)
	downtown.build()
	if OS.get_environment("LOWLIGHT_BLVD_STATS") != "":
		print("BOULEVARDS: ", segments.size(), " segments, ", stats)


## A point `along` the line and `u` across it (+u toward the + side of the line), at height y.
func _p(seg: Array, along: float, u: float, y := 0.0) -> Vector3:
	var X: float = seg[1]
	return Vector3(X + u, y, along) if seg[0] == 0 else Vector3(along, y, X + u)


## A box of `key`: `length` along the line, `width` across it.
func _bx(seg: Array, key: String, along: float, u: float, y: float, length: float, width: float, height: float,
		tile := 2.0, solid := false) -> void:
	var size := Vector3(width, height, length) if seg[0] == 0 else Vector3(length, height, width)
	isl._box(key, _p(seg, along, u, y + height / 2.0), size, tile, solid)


func _segment(seg: Array) -> void:
	var a0: float = seg[2]
	var a1: float = seg[3]
	var cells: Array = seg[4]
	var mid_block := cells.size() / 2
	var kerb_key: String = "road_stripe2" if isl.zone[cells[0][0]] == "mid" else "road_stripe4"
	for n in cells.size():
		var c: float = a0 + n * w.PITCH
		var both := Vector2(-INF, INF)
		for s in [-1.0, 1.0]:
			# Where the block meets the waterfront (round 2) its side stops at that street's kerb (`_room`).
			var room := _room(seg, c, s)
			both = Vector2(maxf(both.x, room.x), minf(both.y, room.y))
			# Kerb stripe at the new kerb, the length of the block's paving.
			_clipped(seg, kerb_key, c, room, s * (KERB + 0.1), 0.01, SPAN * 2.0 + 0.4, 0.2, 0.08, 0.0)
			# Parking lane: its edge line and a tick at every bay (6 m bays).
			_clipped(seg, "marking", c, room, s * PARK, 0.002, SPAN * 2.0, 0.12, 0.02, 1.0)
			for k in [-9.0, -3.0, 3.0, 9.0]:
				if _inside(c + k, room):
					_bx(seg, "marking", c + k, s * (PARK + 0.55), 0.002, 0.12, 1.1, 0.02, 1.0)
			# Lane dashes between the two lanes of this side.
			for k in 4:
				if _inside(c - 8.25 + k * 5.5, room):
					_bx(seg, "marking", c - 8.25 + k * 5.5, s * LANE, 0.002, 2.6, 0.12, 0.02, 1.0)
			_side(seg, c, s, n == mid_block and s > 0.0, room)
		# Double centre line, broken at the crossings.
		for side in [-1.0, 1.0]:
			_clipped(seg, "marking", c, both, side * 0.16, 0.002, SPAN * 2.0, 0.12, 0.02, 1.0)
		# Zebra crossings over the boulevard at each end of the block, in the cross street's mouth.
		# Where another boulevard or avenue crosses, the mouth is its carriageway: the zebra goes just before its kerb.
		var land := Vector2(-INF, INF)
		for s in [-1.0, 1.0]:
			var r := _room(seg, c, s, true)
			land = Vector2(maxf(land.x, r.x), minf(land.y, r.y))
		for e in [-1.0, 1.0]:
			var at: float = c + e * (SPAN + 1.9)
			var edge: float = land.y if e > 0.0 else land.x
			if absf(edge) < INF and e * (at + e * 1.7 - edge) > 0.0:
				at = edge - e * 1.7
			if _inside(at, both):
				_zebra(seg, at)


## The stretch along a boulevard (or frontage) line, round block centre c on side s, that the block's own sidewalk
## and paint may take: all of it, unless the block faces the sea at that end, where it stops at the waterfront's
## kerb (the corner trees, rails and parked cars stood in the new waterfront carriageway), or another boulevard,
## avenue or frontage crosses there, where it stops at that one's kerb. `land_only` counts only the crossings.
func _room(seg: Array, c: float, s: float, land_only := false) -> Vector2:
	var room := Vector2(-INF, INF)
	var cell: Vector2i = w.cell_at(_p(seg, c, s * 10.0))
	var along_ax := 2 if seg[0] == 0 else 0
	for m in maps.get(cell, []):
		if m[0] != along_ax:
			continue
		var toward := Vector2i(int(m[2]), 0) if along_ax == 0 else Vector2i(0, int(m[2]))
		# The sea: the waterfront's kerb. Land: a crossing boulevard, avenue or frontage line, whose carriageway reaches
		# its own kerb (4 Dec 2026: the corner blocks' end bays, trees, rails and bollards stood in it).
		if land_only and not isl.land.has(cell + toward):
			continue
		var kerb := float(m[1]) - float(m[2]) * (kerb_of(m) if isl.land.has(cell + toward) else WF_KERB)
		if float(m[2]) > 0.0:
			room.y = minf(room.y, kerb)
		else:
			room.x = maxf(room.x, kerb)
	return room


func _inside(along: float, room: Vector2) -> bool:
	return along > room.x + 0.3 and along < room.y - 0.3


## A `_bx` centred on c, `length` long, cut back to `room`.
func _clipped(seg: Array, key: String, c: float, room: Vector2, u: float, y: float, length: float, width: float,
		height: float, tile := 2.0) -> void:
	var a := maxf(c - length / 2.0, room.x)
	var b := minf(c + length / 2.0, room.y)
	if b - a > 0.1:
		_bx(seg, key, (a + b) / 2.0, u, y, b - a, width, height, tile)


## A frontage lane's paint and lamps, per block side that was stepped back.
func _frontage(fr: Array) -> void:
	var cells: Array = fr[4]
	for n in cells.size():
		var c: float = float(fr[2]) + n * w.PITCH
		for side in 2:
			var cell: Vector2i = cells[n][side]
			var s := 1.0 if side == 1 else -1.0      # pair[0] lies on the line's - side
			if not lots.has(cell) or not maps.has(cell):
				continue
			var key: String = "road_stripe2" if isl.zone[cell] == "mid" else "road_stripe4"
			_bx(fr, key, c, s * (FR_KERB + 0.1), 0.01, SPAN * 2.0 + 0.4, 0.2, 0.08, 0.0)
			_bx(fr, "marking", c, s * 4.6, 0.002, w.PITCH, 0.12, 0.02, 1.0)
			_fr_lamp(fr, c - 4.0 * s, s)


## True if the block's edge toward d faces the sea and has been stepped back (island.gd `_coast` sets its cranes back).
func on_waterfront(cell: Vector2i, d: Vector2i) -> bool:
	return wf_kind(cell) != "" and not isl.land.has(cell + d)


## One block's waterfront edge: the new kerb's stripe, a dashed centre line down the two lanes and a lamp on the
## pavement. The island's own paving, kerb stripe, dashes and lamps on that side were cut back or dropped by `fit`.
func _waterfront(cell: Vector2i, d: Vector2i) -> void:
	var ax: int = 0 if d.x != 0 else 2
	var s := float(d.x + d.y)
	var c: float = w.block_centre(cell.y if ax == 0 else cell.x)	   # along the line
	var X: float = w.block_centre(cell.x if ax == 0 else cell.y) + s * w.PITCH / 2.0
	var line := [ax, X]
	var key: String = {"mid": "road_stripe2", "dock": "road_stripe4", "core": "road_stripe1"}[isl.zone[cell]]
	# Where a downtown avenue comes down to the waterfront, the block's kerb stops at the avenue's (downtown.gd); where
	# the coast turns a corner round the block (round 4) it stops at the other waterfront's kerb, and so do the dashes.
	var room := Vector2(-INF, INF)
	var along_ax := 2 if ax == 0 else 0
	for m in maps.get(cell, []):
		var toward := Vector2i(int(m[2]), 0) if along_ax == 0 else Vector2i(0, int(m[2]))
		if m[0] == along_ax and (is_avenue(m) or not isl.land.has(cell + toward)):
			var kerb := float(m[1]) - float(m[2]) * kerb_of(m)
			if float(m[2]) > 0.0:
				room.y = minf(room.y, kerb)
			else:
				room.x = maxf(room.x, kerb)
	_clipped(line, key, c, room, -s * (WF_KERB + 0.1), 0.01, SPAN * 2.0 + 0.4, 0.2, 0.08, 0.0)
	var mid := -s * (WF_WALL + (WF_KERB - WF_WALL) / 2.0)
	for k in 5:
		if _inside(c - 11.2 + k * 5.6 - 0.5, room) and _inside(c - 11.2 + k * 5.6 + 0.5, room):
			_bx(line, "marking", c - 11.2 + k * 5.6, mid, 0.002, 1.6, 0.12, 0.02, 1.0)
	if _inside(c + 4.0 * s, Vector2(room.x - 0.5, room.y + 0.5)):
		_fr_lamp(line, c + 4.0 * s, -s)


func _fr_lamp(seg: Array, along: float, s: float) -> void:
	var foot := _p(seg, along, s * (FR_KERB + 0.5), 0.06)
	Props.cyl(self, "bv_pole", foot, 0.13, 0.5, 8, MIDT, 0.0, 0.5, "bv_pole")
	Props.cyl(self, "bv_pole", foot, 0.085, 6.2, 6, MIDT, 0.0, 6.2, "bv_pole", 0.0, 0.065)
	var top := foot + Vector3(0, 6.0, 0)
	var head := _p(seg, along, s * (FR_KERB - 1.4), 6.3)
	Props.beam(self, "bv_pole", top, head, 0.09, MIDT)
	var hs := Vector3(0.36, 0.16, 0.9) if seg[0] == 2 else Vector3(0.9, 0.16, 0.36)
	isl._box("bv_pole", head + Vector3(0, 0.02, 0), hs + Vector3(0.06, 0.04, 0.06), 0.0)
	isl._box("lamp", head - Vector3(0, 0.08, 0), Vector3(hs.x - 0.08, 0.05, hs.z - 0.08), 0.0)
	isl._solid(foot + Vector3(0, 2.0, 0), Vector3(0.26, 4.0, 0.26))
	isl._light(head - Vector3(0, 1.4, 0), Color(1.0, 0.76, 0.48), 1.05)


## One sidewalk of one block: trees in pits, a tall lamp, a bin, bollards at the corners, and on one block of the
## segment a bus stop.
func _side(seg: Array, c: float, s: float, stop: bool, room := Vector2(-INF, INF)) -> void:
	var lamp_at := -4.0 * s
	for along in [-8.0, 0.0, 8.0]:
		if stop and along == 0.0:
			continue
		if _inside(c + along, room):
			_tree(seg, c + along, s * 10.4)
	if _inside(c + lamp_at, room):
		_lamp(seg, c + lamp_at, s)
	if _inside(c + lamp_at + 0.9, room):
		_bin(seg, c + lamp_at + 0.9, s * (KERB + 0.55))
	for e in [-1.0, 1.0]:
		if _inside(c + e * (SPAN - 2.4) - 2.1, room) and _inside(c + e * (SPAN - 2.4) + 2.1, room):
			_rail(seg, c + e * (SPAN - 2.4), s * (KERB + 0.3), 4.2)
		if _inside(c + e * (SPAN - 0.3), room):
			_bollard(seg, c + e * (SPAN - 0.3), s * (KERB + 0.3))
	if stop:
		_bus_stop(seg, c, s)
	# Parked cars in the three bays, about two in three taken (none in front of the bus stop).
	for bay in [-6.0, 0.0, 6.0]:
		if stop and bay == 0.0:
			continue
		if not (_inside(c + bay - 2.5, room) and _inside(c + bay + 2.5, room)):
			continue
		var at := _p(seg, c + bay, s * (PARK + 1.1))
		var h := absi(hash(Vector3i(roundi(at.x * 4.0), 31, roundi(at.z * 4.0))))
		if h % 3 == 0:
			continue
		# Right-hand traffic: a car parks facing the way its side of the road runs.
		var fwd := Vector3(0, 0, -s) if seg[0] == 0 else Vector3(s, 0, 0)
		var along_jit := (float((h >> 4) % 9) - 4.0) * 0.12
		_parked(at + fwd * along_jit + Vector3(0, 0, 0), fwd, h)


func _zebra(seg: Array, along: float) -> void:
	var u := -KERB + 0.6
	while u < KERB - 0.3:
		_bx(seg, "bv_paint", along, u, 0.003, 2.8, 0.5, 0.02, 1.0)
		u += 1.0


## A tree in a square pit, crown lifted clear of heads and car roofs (kiln_sky.gd's lumpy crown).
func _tree(seg: Array, along: float, u: float) -> void:
	var foot := _p(seg, along, u, 0.06)
	people["trees"].append(foot)
	_bx(seg, "bv_soil", along, u, 0.0, 1.3, 1.3, 0.075, 1.0)
	_bx(seg, "bv_pole", along, u - 0.68, 0.0, 1.42, 0.06, 0.1, 1.0)
	_bx(seg, "bv_pole", along, u + 0.68, 0.0, 1.42, 0.06, 0.1, 1.0)
	var h := absi(hash(Vector3i(roundi(foot.x * 10.0), 7, roundi(foot.z * 10.0))))
	var sc := 0.95 + float(h % 5) * 0.06
	var turn := float(h % 360) * PI / 180.0
	Props.cyl(self, "bv_bark", foot, 0.15 * sc, 3.4 * sc, 6, MIDT, 0.0, 3.0, "", 0.0, 0.09 * sc)
	for k in 2:
		var a := turn + PI * float(k) + 0.5
		var from := foot + Vector3(0.0, 2.8 * sc, 0.0)
		Props.beam(self, "bv_bark", from, from + Vector3(cos(a) * 0.8 * sc, 0.9 * sc, sin(a) * 0.8 * sc), 0.08 * sc, NEAR)
	var clumps := [[Vector3(0.0, 4.6, 0.0), 1.35], [Vector3(0.9, 4.1, 0.15), 1.0], [Vector3(-0.8, 4.2, 0.4), 1.0],
		[Vector3(0.0, 4.15, -0.9), 0.95], [Vector3(0.3, 5.3, 0.2), 0.8]]
	for i in clumps.size():
		var o: Vector3 = clumps[i][0]
		var jx := float((h >> (i * 3)) % 7) / 7.0 - 0.5
		var jz := float((h >> (i * 3 + 9)) % 7) / 7.0 - 0.5
		o = Vector3(o.x + jx * 0.4, o.y + jz * 0.25, o.z + jz * 0.4).rotated(Vector3.UP, turn)
		_clump(foot + o * sc, float(clumps[i][1]) * sc * (0.9 + 0.2 * float((h >> (i + 4)) % 5) / 4.0), h + i * 7919)
	isl._solid(foot + Vector3(0, 1.5, 0), Vector3(0.35, 3.0, 0.35))


## kiln_sky.gd's leaf clump: a lumpy, flattened ball (42 triangles), flat-shaded.
func _clump(c: Vector3, r: float, seed_v: int) -> void:
	const SIDES := 7
	const RINGS := 3
	var st: SurfaceTool = batch("bv_leaf", c)
	var pts: Array = []
	for j in RINGS + 2:
		var lat := -PI / 2.0 + PI * float(j) / float(RINGS + 1)
		var row: Array = []
		for k in SIDES:
			var lon := TAU * (float(k) + 0.5 * float(j % 2)) / float(SIDES)
			var bump := 0.78 + 0.44 * float(absi(hash(Vector3i(seed_v, j, k))) % 100) / 100.0
			var squash := 0.62 if lat < 0.0 else 0.85
			row.append(c + Vector3(cos(lat) * cos(lon), sin(lat) * squash, cos(lat) * sin(lon)) * r * bump)
			if j == 0 or j == RINGS + 1:
				break
		pts.append(row)
	for j in RINGS + 1:
		var lo: Array = pts[j]
		var hi: Array = pts[j + 1]
		var v0 := float(j) / float(RINGS + 1)
		var v1 := float(j + 1) / float(RINGS + 1)
		for k in SIDES:
			var u0 := 2.0 * float(k) / float(SIDES)
			var u1 := 2.0 * float(k + 1) / float(SIDES)
			var a: Vector3 = lo[k % lo.size()]
			var b: Vector3 = lo[(k + 1) % lo.size()]
			var e: Vector3 = hi[k % hi.size()]
			var g: Vector3 = hi[(k + 1) % hi.size()]
			if lo.size() > 1:
				tri(st, a, b, g, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), (a + b + g) / 3.0 - c)
			if hi.size() > 1:
				tri(st, a, g, e, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), (a + g + e) / 3.0 - c)


## A tall street lamp at the kerb's edge of the sidewalk, its arm out over the parking lane, sodium.
func _lamp(seg: Array, along: float, s: float) -> void:
	var u := s * (KERB + 0.5)
	var foot := _p(seg, along, u, 0.06)
	Props.cyl(self, "bv_pole", foot, 0.13, 0.5, 8, MIDT, 0.0, 0.5, "bv_pole")
	Props.cyl(self, "bv_pole", foot, 0.085, 8.2, 6, MIDT, 0.0, 8.2, "bv_pole", 0.0, 0.065)
	var top := foot + Vector3(0, 8.0, 0)
	var head := _p(seg, along, s * (KERB - 1.9), 8.35)
	Props.beam(self, "bv_pole", top, head, 0.09, MIDT)
	var hs := Vector3(0.36, 0.16, 0.9) if seg[0] == 2 else Vector3(0.9, 0.16, 0.36)
	isl._box("bv_pole", head + Vector3(0, 0.02, 0), hs + Vector3(0.06, 0.04, 0.06), 0.0)
	isl._box("lamp", head - Vector3(0, 0.08, 0), Vector3(hs.x - 0.08, 0.05, hs.z - 0.08), 0.0)
	isl._solid(foot + Vector3(0, 2.0, 0), Vector3(0.26, 4.0, 0.26))
	isl._light(head - Vector3(0, 1.4, 0), Color(1.0, 0.76, 0.48), 1.05)


func _bin(seg: Array, along: float, u: float) -> void:
	Props.cyl(self, "bv_bin", _p(seg, along, u, 0.06), 0.26, 0.95, 8, NEAR, 0.0, 0.95, "metal")


func _bollard(seg: Array, along: float, u: float) -> void:
	Props.cyl(self, "bv_pole", _p(seg, along, u, 0.06), 0.11, 0.9, 6, NEAR, 0.0, 0.9, "bv_pole", 0.05)


## A bus shelter on the sidewalk, its back to the buildings: posts, a roof, a glass back and ends, a bench and a lit
## panel (a worn lightbox with the invented script).
# --- pocket parks and coin car parks ------------------------------------------------------------------------

## A box in a block's own frame (x, z from its centre).
func _lb(c: Vector3, key: String, x: float, y: float, z: float, sx: float, sy: float, sz: float, tile := 2.0, solid := false) -> void:
	isl._box(key, c + Vector3(x, y + sy / 2.0, z), Vector3(sx, sy, sz), tile, solid)


## A Tokyo pocket park: a low wall with a gap in each side, four lawns round a paved cross, a tree in each lawn,
## benches facing in, short lamps, and one of a swing frame, a public toilet or a small shrine in a corner.
func _park(cell: Vector2i) -> void:
	var c := Vector3(w.block_centre(cell.x), 0.06, w.block_centre(cell.y))
	var h: int = isl._cell_hash(cell)
	var e := 8.7
	for side in [-1.0, 1.0]:
		for half in [-1.0, 1.0]:
			# Walls in two pieces per side, leaving a 2.4 m way in at the middle.
			var mid: float = half * (1.2 + (e - 1.2) / 2.0)
			_lb(c, "bv_kerb", side * e, 0.0, mid, 0.3, 0.5, e - 1.2, 2.0, true)
			_lb(c, "bv_kerb", mid, 0.0, side * e, e - 1.2, 0.5, 0.3, 2.0, true)
	var feature: int = (h >> 7) % 3
	var corner := Vector2(1.0 if (h >> 9) % 2 == 0 else -1.0, 1.0 if (h >> 10) % 2 == 0 else -1.0)
	for qx in [-1.0, 1.0]:
		for qz in [-1.0, 1.0]:
			var q := Vector3(qx * 4.65, 0.0, qz * 4.65)
			_lb(c, "bv_kerb", q.x, 0.0, q.z, 6.3, 0.16, 6.3, 2.0)
			_lb(c, "bv_lawn", q.x, 0.0, q.z, 6.0, 0.18, 6.0, 3.0)
			if Vector2(qx, qz) == corner:
				match feature:
					0: _swings(c + q + Vector3(0, 0.18, 0))
					1: _toilet(c + q + Vector3(qx * 0.6, 0.0, qz * 0.6), qx)
					_: _shrine(c + q + Vector3(0, 0.18, 0), Vector3(-qx, 0, 0))
				continue
			var tq := c + q + Vector3(qx * 0.6, 0.12, qz * 0.6)
			_tree_at(tq, 1.1)
			_hedges(c + q + Vector3(0, 0.18, 0), qx, qz, h)
	# Benches along the cross, facing the middle, and four short lamps at the lawn corners.
	for k in 4:
		var d: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][k]
		var at := c + d * 3.2 + Vector3(d.z, 0, d.x) * 1.1
		var sz := Vector3(0.45, 0.06, 1.8) if d.x != 0.0 else Vector3(1.8, 0.06, 0.45)
		isl._box("bv_bench", at + Vector3(0, 0.45, 0), sz, 1.0)
		people["seats"].append([at + Vector3(0, 0.48, 0), -d])
		isl._box("bv_pole", at + Vector3(0, 0.21, 0), Vector3(sz.x * 0.7, 0.42, sz.z * 0.7), 1.0)
	for qx in [-1.0, 1.0]:
		for qz in [-1.0, 1.0]:
			var foot := c + Vector3(qx * 1.55, 0.0, qz * 1.55)
			Props.cyl(self, "bv_pole", foot, 0.06, 3.6, 6, MIDT, 0.0, 3.6, "bv_pole")
			isl._box("lamp", foot + Vector3(0, 3.7, 0), Vector3(0.36, 0.22, 0.36), 0.0)
			isl._light(foot + Vector3(0, 3.4, 0), Color(1.0, 0.82, 0.56), 0.6)


## Shrubs on a park lawn (its middle at `at`, top surface height): a hedge of clumps along the two edges by the wall,
## and two loose shrubs toward the paved cross, so the lawn is planted, not a green slab. Sizes from hashes.
func _hedges(at: Vector3, qx: float, qz: float, h: int) -> void:
	for k in 11:
		var t := -2.6 + 0.52 * float(k)
		var hk := absi(hash(Vector3i(roundi(at.x * 4.0), k, roundi(at.z * 4.0))))
		var r := 0.42 + float(hk % 5) * 0.04
		_clump(at + Vector3(qx * 2.55, r * 0.75, t), r, hk)
		if absf(t - qz * 2.55) > 0.5:
			_clump(at + Vector3(t, r * 0.75, qz * 2.55), r, hk + 31)
	for k in 2:
		var hk := absi(hash(Vector3i(roundi(at.x * 4.0), 20 + k, roundi(at.z * 4.0)))) + h
		var o := Vector3(-qx * (1.3 + 0.9 * float(k)), 0.0, -qz * (2.2 - 1.2 * float(k)))
		var r := 0.5 + float(hk % 4) * 0.06
		_clump(at + o + Vector3(0, r * 0.7, 0), r, hk)


## A tree on any foot (the street tree's shape, scaled).
func _tree_at(foot: Vector3, scale: float) -> void:
	var h := absi(hash(Vector3i(roundi(foot.x * 10.0), 7, roundi(foot.z * 10.0))))
	var sc := scale * (0.95 + float(h % 5) * 0.06)
	var turn := float(h % 360) * PI / 180.0
	Props.cyl(self, "bv_bark", foot, 0.16 * sc, 3.0 * sc, 6, MIDT, 0.0, 3.0, "", 0.0, 0.1 * sc)
	for k in 2:
		var a := turn + PI * float(k) + 0.5
		var from := foot + Vector3(0.0, 2.4 * sc, 0.0)
		Props.beam(self, "bv_bark", from, from + Vector3(cos(a) * 0.8 * sc, 0.9 * sc, sin(a) * 0.8 * sc), 0.08 * sc, NEAR)
	var clumps := [[Vector3(0.0, 4.0, 0.0), 1.4], [Vector3(0.9, 3.5, 0.15), 1.05], [Vector3(-0.8, 3.6, 0.4), 1.0],
		[Vector3(0.0, 3.55, -0.9), 1.0], [Vector3(0.3, 4.7, 0.2), 0.85]]
	for i in clumps.size():
		var o: Vector3 = clumps[i][0]
		var jx := float((h >> (i * 3)) % 7) / 7.0 - 0.5
		var jz := float((h >> (i * 3 + 9)) % 7) / 7.0 - 0.5
		o = Vector3(o.x + jx * 0.4, o.y + jz * 0.25, o.z + jz * 0.4).rotated(Vector3.UP, turn)
		_clump(foot + o * sc, float(clumps[i][1]) * sc * (0.9 + 0.2 * float((h >> (i + 4)) % 5) / 4.0), h + i * 7919)
	isl._solid(foot + Vector3(0, 1.5, 0), Vector3(0.35, 3.0, 0.35))


## A swing frame: two A-frames, a top bar, two seats on chains.
func _swings(at: Vector3) -> void:
	for e in [-1.6, 1.6]:
		for f in [-0.7, 0.7]:
			Props.beam(self, "bv_yellow", at + Vector3(e, 0, f), at + Vector3(e, 2.3, 0), 0.08, NEAR)
	Props.pipe(self, "bv_yellow", at + Vector3(-1.7, 2.3, 0), at + Vector3(1.7, 2.3, 0), 0.06, 6, NEAR)
	for e in [-0.7, 0.7]:
		for g in [-0.22, 0.22]:
			Props.beam(self, "bv_pole", at + Vector3(e + g, 2.3, 0), at + Vector3(e + g, 0.5, 0), 0.02, NEAR)
		isl._box("bv_bench", at + Vector3(e, 0.48, 0), Vector3(0.55, 0.05, 0.25), 1.0)
	isl._solid(at + Vector3(0, 1.2, 0), Vector3(3.4, 2.4, 0.3))


## A small public toilet: a concrete box with a flat roof slab, two dark doorways and a lit sign strip.
func _toilet(at: Vector3, face: float) -> void:
	var f := -face                                      # the side the doors face
	isl._box("bv_stone", at + Vector3(0, 1.3, 0), Vector3(3.2, 2.6, 2.6), 2.0, true, "roof")
	isl._box("bv_kerb", at + Vector3(0, 0.2, 0), Vector3(3.3, 0.4, 2.7), 1.0)          # a darker plinth
	isl._box("concrete", at + Vector3(0, 2.72, 0), Vector3(3.8, 0.22, 3.2), 2.0)       # roof slab, overhanging
	isl._box("bv_pole", at + Vector3(f * 1.92, 2.68, 0), Vector3(0.06, 0.3, 3.2), 1.0)  # fascia
	# Louvred vents in a band under the roof on the back and ends.
	for i in 6:
		var y := 2.15 + 0.07 * float(i)
		isl._box("metal", at + Vector3(-f * 1.62, y, 0), Vector3(0.05, 0.03, 2.2), 1.0)
		for e in [-1.0, 1.0]:
			isl._box("metal", at + Vector3(0, y, e * 1.32), Vector3(2.4, 0.03, 0.05), 1.0)
	# Two doors with a privacy wall in front of each, a lit pictogram plate over each, a cold strip light.
	for k in [-0.75, 0.75]:
		isl._box("metal", at + Vector3(f * 1.61, 1.0, k), Vector3(0.04, 2.0, 0.9), 1.0)
		isl._box("bv_stone", at + Vector3(f * 2.3, 0.95, k * 1.1), Vector3(0.16, 1.9, 0.9), 1.0, true)
		isl._box("lamp_cool", at + Vector3(f * 1.63, 2.12, k), Vector3(0.03, 0.22, 0.22), 0.0)
		isl._box("bv_pole", at + Vector3(f * 1.64, 2.12, k), Vector3(0.02, 0.12, 0.06), 1.0)
	isl._box("lamp_cool", at + Vector3(f * 1.7, 2.5, 0), Vector3(0.1, 0.06, 2.2), 0.0)
	# A downpipe at the back corner and a small sink trough on the end wall.
	isl._box("bv_pole", at + Vector3(-f * 1.66, 1.3, 1.24), Vector3(0.1, 2.6, 0.1), 1.0)
	isl._box("bv_stone", at + Vector3(f * 0.6, 0.8, 1.5), Vector3(1.0, 0.25, 0.4), 1.0)
	isl._box("metal", at + Vector3(f * 0.6, 1.05, 1.36), Vector3(0.06, 0.25, 0.06), 1.0)
	isl._light(at + Vector3(f * 2.4, 2.2, 0), Color(0.8, 0.9, 1.0), 0.45)


## A small neighbourhood shrine: a stone base, a little gabled house, two stone lanterns, a dim light.
func _shrine(at: Vector3, facing: Vector3) -> void:
	isl._box("bv_stone", at + Vector3(0, 0.25, 0), Vector3(2.2, 0.5, 2.2), 1.0, true)
	isl._box("bv_bench", at + Vector3(0, 1.0, 0), Vector3(1.2, 1.0, 1.0), 1.0)
	var roof := batch("bv_pole", at)
	for sgn in [-1.0, 1.0]:
		var a := at + Vector3(-0.8, 1.5, 0.0)
		var b := at + Vector3(0.8, 1.5, 0.0)
		var d := at + Vector3(0.8, 1.5 + 0.0, sgn * 0.75) + Vector3(0, -0.35, 0)
		var g := at + Vector3(-0.8, 1.5, sgn * 0.75) + Vector3(0, -0.35, 0)
		_quad(roof, a, b, d, g, Vector3(0, 1, sgn * 0.6))
	for k in [-0.85, 0.85]:
		var lp: Vector3 = at + facing * 1.4 + Vector3(facing.z, 0, facing.x) * k
		isl._box("bv_stone", lp + Vector3(0, 0.45, 0), Vector3(0.28, 0.9, 0.28), 1.0)
		isl._box("bv_stone", lp + Vector3(0, 1.0, 0), Vector3(0.45, 0.2, 0.45), 1.0)
		isl._box("lamp", lp + Vector3(0, 0.82, 0), Vector3(0.2, 0.14, 0.2), 0.0)
	isl._light(at + facing * 1.4 + Vector3(0, 1.0, 0), Color(1.0, 0.7, 0.4), 0.35)


## A coin car park: dark asphalt, two rows of bays off a middle aisle with lock plates and wheel stops, parked cars,
## a lit P sign on a pole, a pay machine and two floodlights.
func _coin_parking(cell: Vector2i) -> void:
	var c := Vector3(w.block_centre(cell.x), 0.06, w.block_centre(cell.y))
	var h: int = isl._cell_hash(cell)
	var along_x := (h >> 6) % 2 == 0          # the aisle's direction
	var A := func(a: float, b: float) -> Vector3: return Vector3(a, 0, b) if along_x else Vector3(b, 0, a)
	isl._box("road", c + Vector3(0, 0.012, 0), Vector3(17.6, 0.024, 17.6), 4.0)
	for row in [-1.0, 1.0]:
		for k in 7:
			var a := -7.5 + float(k) * 2.5
			# Bay lines: a line down each side of a bay, from the aisle's edge to the lot's.
			var lp: Vector3 = c + A.call(a - 1.25, row * 5.6) + Vector3(0, 0.026, 0)
			isl._box("bv_paint", lp, (Vector3(0.1, 0.01, 5.0) if along_x else Vector3(5.0, 0.01, 0.1)), 1.0)
			if k == 6:
				lp = c + A.call(a + 1.25, row * 5.6) + Vector3(0, 0.026, 0)
				isl._box("bv_paint", lp, (Vector3(0.1, 0.01, 5.0) if along_x else Vector3(5.0, 0.01, 0.1)), 1.0)
			if k == 6:
				continue
			var bay: Vector3 = c + A.call(a, row * 5.6)
			var out: Vector3 = A.call(0.0, row).normalized()
			isl._box("bv_stone", bay + out * 2.1 + Vector3(0, 0.07, 0), (Vector3(1.4, 0.1, 0.2) if along_x else Vector3(0.2, 0.1, 1.4)), 1.0)
			isl._box("metal", bay + Vector3(0, 0.05, 0), Vector3(0.7, 0.06, 0.7), 1.0)
			var hb := absi(hash(Vector3i(cell.x, cell.y, k * 2 + int(row > 0.0))))
			if hb % 10 < 7:
				var fwd := out if (hb >> 4) % 3 != 0 else -out
				_parked(bay - out * 0.2 + Vector3(0, -0.06, 0) + Vector3(0, 0.06, 0), fwd, hb)
	# The P sign: a lightbox on a pole at a corner, a pay machine beside it, floodlights.
	var corner: Vector3 = c + A.call(-7.9, 7.9 if (h >> 8) % 2 == 0 else -7.9)
	Props.cyl(self, "bv_pole", corner, 0.09, 4.6, 6, MIDT, 0.0, 4.6, "bv_pole")
	isl._box("bv_yellow", corner + Vector3(0, 4.9, 0), Vector3(1.1, 1.1, 1.1), 1.0)
	var sign_key := "sign%d" % (h % w.NEON.size())
	isl._box(sign_key, corner + Vector3(0, 4.9, 0), Vector3(1.0, 0.8, 1.16), 0.0)
	isl._box(sign_key, corner + Vector3(0, 4.9, 0), Vector3(1.16, 0.8, 1.0), 0.0)
	isl._solid(corner + Vector3(0, 2.3, 0), Vector3(0.2, 4.6, 0.2))
	var pay: Vector3 = corner + A.call(1.6, 0.0)
	var toward: float = 1.0 if (h >> 8) % 2 == 0 else -1.0   # the machine's side of the aisle
	people["stands"].append([pay + A.call(0.0, -toward * 0.75), A.call(0.0, toward)])
	isl._box("bv_yellow", pay + Vector3(0, 0.7, 0), Vector3(0.55, 1.4, 0.45), 1.0, true)
	isl._box("lamp_cool", pay + Vector3(0, 1.05, 0), Vector3(0.58, 0.25, 0.3), 0.0)
	isl._light(corner + Vector3(0, 4.4, 0), Color(1.0, 0.92, 0.7), 0.5)
	for e in [-1.0, 1.0]:
		var foot: Vector3 = c + A.call(e * 8.2, 0.0)
		Props.cyl(self, "bv_pole", foot, 0.08, 6.5, 6, MIDT, 0.0, 6.5, "bv_pole")
		isl._box("lamp_cool", foot + Vector3(0, 6.5, 0), Vector3(0.5, 0.15, 0.5), 0.0)
		isl._light(foot + Vector3(0, 6.0, 0), Color(0.85, 0.92, 1.0), 0.8)
		isl._solid(foot + Vector3(0, 2.0, 0), Vector3(0.2, 4.0, 0.2))


## A Tokyo-style pedestrian guard rail along the kerb: posts and two rails, pale paint, `length` along the line.
func _rail(seg: Array, along: float, u: float, length: float) -> void:
	var n := int(ceil(length / 2.0))
	for k in n + 1:
		var a := along - length / 2.0 + length * float(k) / float(n)
		Props.cyl(self, "bv_rail", _p(seg, a, u, 0.06), 0.035, 0.85, 6, NEAR, 0.0, 0.85, "bv_rail")
	for y in [0.45, 0.82]:
		Props.pipe(self, "bv_rail", _p(seg, along - length / 2.0, u, y), _p(seg, along + length / 2.0, u, y), 0.03, 6, NEAR)
	isl._solid(_p(seg, along, u, 0.5), Vector3(0.1, 0.9, length) if seg[0] == 0 else Vector3(length, 0.9, 0.1))


## A parked car (about 200 triangles): a chamfered body, its glasshouse and four wheels, in one of the street's
## dull paints. Four builds: a sedan, a hatch, a tall kei box and a van. `fwd` is the way it faces; `h` a hash.
func _parked(at: Vector3, fwd: Vector3, h: int) -> void:
	var kind: int = (h >> 8) % 4
	var dims: Array = [[4.5, 1.78, 1.42, 0.62], [3.95, 1.70, 1.50, 0.58], [3.40, 1.48, 1.78, 0.40], [4.70, 1.80, 1.95, 0.30]][kind]
	var L: float = dims[0]
	var W: float = dims[1]
	var H: float = dims[2]
	var hood: float = dims[3]          # bonnet length beyond the glasshouse's foot
	var paint := "pc_paint%d" % ((h >> 12) % PAINTS.size())
	var right := Vector3.UP.cross(fwd).normalized()
	var P := func(x: float, y: float, z: float) -> Vector3: return at + right * x + Vector3.UP * y + fwd * z
	var belt := 0.92 if kind < 2 else 1.0
	var sill := 0.28
	var hw := W / 2.0
	# Body: a ring swept from tail to nose, its ends leaning in.
	var ring := [[hw - 0.08, sill], [hw, 0.5], [hw - 0.02, belt - 0.12], [hw - 0.14, belt]]
	var zs := [-L / 2.0, -L / 2.0 + 0.3, L / 2.0 - 0.35, L / 2.0]
	var shrink := [0.12, 0.0, 0.0, 0.16]
	var drop := [0.06, 0.0, 0.0, 0.12]
	var rows: Array = []
	for i in zs.size():
		var row: Array = []
		for side in [-1.0, 1.0]:
			for j in ring.size():
				var q: Array = ring[j] if side > 0.0 else ring[ring.size() - 1 - j]
				row.append(P.call(side * (float(q[0]) - float(shrink[i])), float(q[1]) - (float(drop[i]) if j >= 2 else 0.0), float(zs[i])))
		rows.append(row)
	var st := batch(paint, at)
	var n: int = rows[0].size()
	for i in rows.size() - 1:
		for j in n:
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i][(j + 1) % n]
			var c2: Vector3 = rows[i + 1][(j + 1) % n]
			var d: Vector3 = rows[i + 1][j]
			var mid := (a + b + c2 + d) / 4.0
			var out := mid - (at + Vector3.UP * (belt * 0.5) + fwd * fwd.dot(mid - at))
			_quad(st, a, b, c2, d, out)
	for e in [0, rows.size() - 1]:
		var cap: Array = rows[e]
		var centre := Vector3.ZERO
		for p in cap:
			centre += p
		centre /= float(cap.size())
		for j in n:
			tri(st, centre, cap[j], cap[(j + 1) % n], Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), fwd * (1.0 if e > 0 else -1.0))
	# Glasshouse: a frustum on the deck, roof in paint.
	var g0 := -L / 2.0 + (0.55 if kind < 2 else 0.25)
	var g1 := L / 2.0 - hood - (0.45 if kind < 2 else 0.15)
	var gi := 0.12 if kind < 2 else 0.06
	var base := [P.call(-hw + 0.16, belt, g0), P.call(hw - 0.16, belt, g0), P.call(hw - 0.16, belt, g1), P.call(-hw + 0.16, belt, g1)]
	var roof := [P.call(-hw + 0.16 + gi, H, g0 + (0.35 if kind < 2 else 0.1)), P.call(hw - 0.16 - gi, H, g0 + (0.35 if kind < 2 else 0.1)),
		P.call(hw - 0.16 - gi, H, g1 - (0.5 if kind < 2 else 0.18)), P.call(-hw + 0.16 + gi, H, g1 - (0.5 if kind < 2 else 0.18))]
	var gl := batch("pc_glass", at)
	for k in 4:
		var a: Vector3 = base[k]
		var b: Vector3 = base[(k + 1) % 4]
		_quad(gl, a, b, roof[(k + 1) % 4], roof[k], ((a + b) / 2.0 - at) * Vector3(1, 0, 1))
	_quad(st, roof[0], roof[1], roof[2], roof[3], Vector3.UP)
	# Lamps: a dark tail bar, pale heads.
	_quad(batch("pc_tail", at), P.call(-hw + 0.15, belt - 0.25, -L / 2.0 - 0.005), P.call(hw - 0.15, belt - 0.25, -L / 2.0 - 0.005),
		P.call(hw - 0.15, belt - 0.12, -L / 2.0 - 0.005), P.call(-hw + 0.15, belt - 0.12, -L / 2.0 - 0.005), -fwd)
	var tr := batch("pc_trim", at)
	_quad(tr, P.call(-hw + 0.1, sill + 0.02, L / 2.0 + 0.004), P.call(hw - 0.1, sill + 0.02, L / 2.0 + 0.004),
		P.call(hw - 0.1, sill + 0.22, L / 2.0 + 0.004), P.call(-hw + 0.1, sill + 0.22, L / 2.0 + 0.004), fwd)
	# Wheels: eight-sided drums under the arches.
	var r := 0.31 if kind != 2 else 0.27
	var axle := L / 2.0 - 0.82 if kind != 2 else L / 2.0 - 0.55
	var ty := batch("pc_tyre", at)
	for z in [axle, -axle + 0.05]:
		for side in [-1.0, 1.0]:
			var cx: float = side * (hw - 0.13)
			for k in 8:
				var a0 := TAU * float(k) / 8.0
				var a1 := TAU * float(k + 1) / 8.0
				var o0 := Vector2(cos(a0), sin(a0)) * r
				var o1 := Vector2(cos(a1), sin(a1)) * r
				var p0: Vector3 = P.call(cx + side * 0.11, r + o0.y, z + o0.x)
				var p1: Vector3 = P.call(cx + side * 0.11, r + o1.y, z + o1.x)
				var q0: Vector3 = P.call(cx - side * 0.11, r + o0.y, z + o0.x)
				var q1: Vector3 = P.call(cx - side * 0.11, r + o1.y, z + o1.x)
				_quad(ty, q0, q1, p1, p0, (p0 + p1) / 2.0 - P.call(cx + side * 0.11, r, z))
				tri(ty, P.call(cx + side * 0.11, r, z), p0, p1, Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), right * side)
	var size := Vector3(W, 1.4, L)
	solid(at + Vector3(0, 0.7, 0), Basis(right, Vector3.UP, fwd), size)
	parked.append([at, fwd, W, L])


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3) -> void:
	tri(st, a, b, c, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), facing)
	tri(st, a, c, d, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), facing)


func _bus_stop(seg: Array, along: float, s: float) -> void:
	var u_front := s * (KERB + 1.2)
	var u_back := s * (KERB + 2.7)
	var u_mid := (u_front + u_back) / 2.0
	for e in [-1.0, 1.0]:
		for u in [u_front, u_back]:
			_bx(seg, "bv_pole", along + e * 2.1, u, 0.06, 0.1, 0.1, 2.5, 1.0)
	_bx(seg, "bv_pole", along, u_mid, 2.56, 4.6, 2.0, 0.12, 1.0)
	_bx(seg, "bv_glass", along, u_back, 0.4, 4.1, 0.05, 2.0, 1.0)
	for e in [-1.0, 1.0]:
		_bx(seg, "bv_glass", along + e * 2.1, u_mid + s * 0.2, 0.4, 0.05, 1.1, 2.0, 1.0)
	_bx(seg, "bv_bench", along - 0.6, u_back - s * 0.45, 0.48, 2.2, 0.5, 0.06, 1.0)
	var out := (_p(seg, along, -s) - _p(seg, along, 0.0)).normalized()   # toward the road
	people["seats"].append([_p(seg, along - 0.6, u_back - s * 0.45, 0.54), out])
	people["stands"].append([_p(seg, along + 1.0, u_front - s * 0.6, 0.06), out])
	_bx(seg, "bv_pole", along - 0.6, u_back - s * 0.45, 0.06, 2.0, 0.3, 0.42, 1.0)
	var sign_key := "sign%d" % (absi(hash(Vector2i(roundi(along), roundi(seg[1])))) % w.NEON.size())
	_bx(seg, sign_key, along + 1.3, u_back - s * 0.05, 0.6, 1.3, 0.06, 1.7, 0.0)
	var foot := _p(seg, along, u_mid, 0.0)
	isl._solid(_p(seg, along, u_back, 1.3), Vector3(0.1, 2.6, 4.2) if seg[0] == 0 else Vector3(4.2, 2.6, 0.1))
	isl._light(foot + Vector3(0, 2.3, 0), Color(0.82, 0.88, 0.92), 0.5)


# --- the drawing interface flats_props.gd's helpers expect ------------------------------------------------------

const FAR := 0
const MIDT := 1
const NEAR := 2


func batch(key: String, p: Vector3, _tier := 0) -> SurfaceTool:
	return isl._batch(key, p)


func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var u := ub
		ub = uc
		uc = u
	n = facing.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


func _count(_tier: int, _tris: int) -> void:
	pass


func solid(centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	isl._chunk(centre)["body"].add_child(cs)
