extends RefCounted
## Downtown's avenues (expansion piece 4, 3 Dec 2026; the user: driving and drifting through the city is the point, the
## old city was "a go-kart track"). Three of the lattice's street lines through and round the Crown are widened into
## avenues: a raised median (MEDIAN each side of the line), two lanes of LANE each way, the kerb at boulevards.gd's
## KERB (8.6 m) and 4 m sidewalks to the building line at FACE (12.6 m): 25.2 m wall to wall where a downtown street was
## 11 to 13. Real crossings at every cross street (stop lines, zebras, the median broken), and where two avenues meet a
## 17 m square junction.
##
## The room comes the boulevards' way (boulevards.gd `fit`): as island.gd builds a block beside an avenue, everything in
## its lot is squeezed toward its far side. Downtown blocks (zone "core") get a lot of their own for that (blvd
## `core_lots`), and island.gd holds a squeezed tower to CORE_PENCIL times its narrow side (`_core_cap`), so the towers on
## the avenues are lower than the ones round the Spire. No random numbers are drawn here or skipped there: the layout
## dump changes only in the avenue blocks, the Crown deck over them (decked up to the moved walls) and its pads.
##
## Under the Crown's raised streets the avenue runs on under the deck: upper.gd asks `column_spot` where each of its
## columns may stand (in the median, or stepped out of the carriageway along a deck street crossing over).
##
## Add an avenue: an entry in AVENUES ([axis, k, first, last]: boulevards.gd SEGMENTS' format; the blocks either side
## may be ordinary or downtown blocks, never a landmark, market, plaza or one avenues.gd owns) and a name in NAMES.

const Props := preload("res://scripts/expansion/flats_props.gd")
const Tex := preload("res://scripts/textures.gd")
const DProps := preload("res://scripts/expansion/downs_props.gd")

const AVENUES := [
	["z", 4, 3, 8],      # z = 84, x 28 .. 196: the Crown's north edge (the z = 84 boulevard runs on west of x = 0)
	["x", 4, 3, 9],      # x = 84, z 28 .. 224: down the Crown's west side to the south waterfront
	["x", 7, 4, 7],      # x = 168, z 56 .. 168: from the roundabout south, past the Spire's east loop
]
## The avenues' own names (streets.gd: appended after every other line, so no older name moves).
const NAMES := ["CROWN AVENUE", "MERIDIAN AVENUE", "SPIRE AVENUE"]
const MEDIAN := 1.2        # half the raised median
const LANE := 3.6          # two lanes each way: 1.2 .. 4.8 .. 8.4, a 0.2 m gutter to the kerb
const MEDIAN_H := 0.14
const SEED := 30122026
const LAMP_GLOW := Color(1.0, 0.86, 0.66)    # warm white: the high-society avenues, not sodium
const TREE_U := 10.7       # trees in their pits, from the line
const STOP_BACK := 3.6     # a stop line this far back from the cross street's kerb (the zebra is in between)

var blvd                   # boulevards.gd
var isl
var w
var segments: Array = []   # [ax 0 | 2, X, along from (block centre), along to, cells [[a, b]], index in AVENUES]
var rng := RandomNumberGenerator.new()
var stats := {"lamps": 0, "trees": 0, "zebras": 0, "planters": 0}


# --- planning ----------------------------------------------------------------------------------------------------

func plan(b) -> void:
	blvd = b
	isl = b.isl
	w = b.w
	if OS.get_environment("LOWLIGHT_DOWNTOWN") == "off":
		return                       # before/after pictures: no avenues
	for n in AVENUES.size():
		var seg: Array = AVENUES[n]
		var ax: int = 0 if seg[0] == "x" else 2
		var k: int = seg[1]
		var X: float = w.block_centre(k) + w.PITCH / 2.0
		var cells: Array = []
		var good := true
		for t in range(int(seg[2]), int(seg[3]) + 1):
			var a := Vector2i(k, t) if ax == 0 else Vector2i(t, k)
			var bb := a + (Vector2i(1, 0) if ax == 0 else Vector2i(0, 1))
			if not (_fits(a) and _fits(bb)):
				good = false
			cells.append([a, bb])
		if not good:
			push_warning("downtown.gd: avenue %s left out (a block beside it must stay as it is)" % str(seg))
			continue
		for pair in cells:
			blvd._add_map(pair[0], ax, X, 1.0, blvd.FACE, blvd.KERB, "avenue")
			blvd._add_map(pair[1], ax, X, -1.0, blvd.FACE, blvd.KERB, "avenue")
		segments.append([ax, X, w.block_centre(int(seg[2])), w.block_centre(int(seg[3])), cells, n])


## A block an avenue may squeeze: an ordinary block, or a downtown tower's block (not the Spire, Harbour Tower, the
## plaza podium, a market or a block avenues.gd draws).
func _fits(cell: Vector2i) -> bool:
	if not isl.land.has(cell):
		return false
	if isl.avenues.owns(cell) or isl.stalls.markets.has(cell):
		return false
	if cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME] or isl.upper.PLAZAS.has(cell):
		return false
	return isl.zone[cell] in ["mid", "dock", "core"]


## The avenue (segment) whose carriageway (kerb to kerb, plus `pad`) holds p, or [].
func avenue_at(p: Vector3, pad := 0.0) -> Array:
	for seg in segments:
		var ax: int = seg[0]
		var along: float = p.z if ax == 0 else p.x
		if along < float(seg[2]) - 14.0 - blvd.KERB or along > float(seg[3]) + 14.0 + blvd.KERB:
			continue
		if absf(p[ax] - float(seg[1])) < blvd.KERB + pad:
			return seg
	return []


## upper.gd's deck columns: where one may stand at street level. A column under a deck street that runs along an
## avenue moves into its median (one of the pair: the other is NAN); one under a deck street across an avenue steps
## out along that street to the avenue's sidewalk. Anywhere else p comes back as it was.
func column_spot(p: Vector3, along_x: bool) -> Vector3:
	for pass_n in 2:
		var seg := avenue_at(p, 0.6)
		if seg.is_empty():
			return p
		var ax: int = seg[0]
		var X: float = seg[1]
		var across: float = p[ax] - X
		var runs_along_x := ax == 2
		if runs_along_x == along_x:
			if across < 0.0:
				return Vector3(NAN, NAN, NAN)
			p[ax] = X
			return p
		p[ax] = X + signf(across if absf(across) > 0.01 else 1.0) * (blvd.KERB + 0.9)
	return p


## The lane offset (from the line) for a car summoned onto a street at `mid`: the inner lane's middle on an avenue.
func lane_offset(mid: Vector3) -> float:
	return MEDIAN + LANE / 2.0 if not avenue_at(mid).is_empty() else 2.0


# --- dressing ----------------------------------------------------------------------------------------------------

func _materials() -> void:
	rng.seed = SEED
	var hd: bool = Tex.Hd.size() > 0
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if hd else tex
	# The bronze (avenues-2): textures_hd.gd `bronze`, patinated cast metal with rubbed edges and more gloss (lighting.gd
	# GLOSS). The old brown noise is still painted first, so the materials after it draw the same numbers.
	var old_bronze: Texture2D = Tex.noise(rng, Color(0.25, 0.19, 0.12), 0.06)
	var bronze: Texture2D = old_bronze
	if hd:
		bronze = Tex.Hd.cached("bronze")
	isl._def("dt_bronze", bronze)
	isl._def("dt_stone", G.call(Tex.noise(rng, Color(0.52, 0.50, 0.46), 0.05), "wall"))
	isl._def("dt_granite", G.call(Tex.noise(rng, Color(0.17, 0.17, 0.18), 0.07), "wall"))
	isl._def("dt_glass", Tex.noise(rng, Color(0.62, 0.58, 0.50), 0.02), 0.55)     # the lanterns' frosted panes, lit
	isl._def("dt_grate", G.call(Tex.noise(rng, Color(0.12, 0.11, 0.10), 0.1), "metal"))
	isl._def("dt_chevron", DProps.chevron_tex(), 0.35)     # the Spire Avenue T's board (the Downs road's, no RNG)


func build() -> void:
	if segments.is_empty():
		return
	_materials()
	for seg in segments:
		_avenue(seg)
	_tapers()
	_spire_end()
	_drops()
	if OS.get_environment("LOWLIGHT_DOWNTOWN_STATS") != "":
		print("DOWNTOWN: ", segments.size(), " avenues, ", stats)


## A point `along` the avenue and `u` across it, at height y (boulevards.gd's frame).
func _p(seg: Array, along: float, u: float, y := 0.0) -> Vector3:
	return blvd._p(seg, along, u, y)


func _bx(seg: Array, key: String, along: float, u: float, y: float, length: float, width: float, height: float,
		tile := 2.0, solid := false) -> void:
	blvd._bx(seg, key, along, u, y, length, width, height, tile, solid)


## How far from the cross street's line its kerb stands, at the end `e` (+1 / -1) of the block on side `s`.
func _cross_kerb(seg: Array, c: float, e: float, s: float) -> float:
	var cell: Vector2i = w.cell_at(_p(seg, c, s * 14.0))
	var along_ax := 2 if seg[0] == 0 else 0
	var line: float = c + e * 14.0
	var k := 4.0
	for m in blvd.maps.get(cell, []):
		if m[0] == along_ax and absf(float(m[1]) - line) < 0.5:
			k = maxf(k, blvd.kerb_of(m))
	return k


func _avenue(seg: Array) -> void:
	var cells: Array = seg[4]
	var stop_block := cells.size() / 2
	for n in cells.size():
		var c: float = float(seg[2]) + n * w.PITCH
		var ends := {}
		for e in [-1.0, 1.0]:
			ends[e] = maxf(_cross_kerb(seg, c, e, -1.0), _cross_kerb(seg, c, e, 1.0))
		for s in [-1.0, 1.0]:
			_sidewalk(seg, c, s, n == stop_block and s > 0.0)
			_lanes(seg, c, s, ends)
		_median(seg, c, ends)
		for e in [-1.0, 1.0]:
			_crossing(seg, c, e, ends[e])


## The stretch of the block's side between the two cross streets' kerbs: [from, to] along.
func _span(c: float, ends: Dictionary, back := 0.0) -> Vector2:
	return Vector2(c - 14.0 + float(ends[-1.0]) + back, c + 14.0 - float(ends[1.0]) - back)


## Lane paint on one side: a solid line beside the median, the lane dashes and a solid edge line by the kerb, from
## stop line to stop line; the stop line where this side's traffic comes up to a cross street.
func _lanes(seg: Array, c: float, s: float, ends: Dictionary) -> void:
	var span := _span(c, ends, STOP_BACK)
	var length := span.y - span.x
	var mid := (span.x + span.y) / 2.0
	if length < 1.0:
		return
	_bx(seg, "marking", mid, s * (MEDIAN + 0.2), 0.002, length, 0.14, 0.02, 1.0)
	_bx(seg, "marking", mid, s * (blvd.KERB - 0.45), 0.002, length, 0.12, 0.02, 1.0)
	var a := span.x + 1.5
	while a + 3.0 <= span.y:
		_bx(seg, "marking", a + 1.5, s * (MEDIAN + LANE), 0.002, 3.0, 0.12, 0.02, 1.0)
		a += 9.0
	# Right-hand traffic: along z (ax 0) the -x side runs +z; along x the +z side runs +x.
	var e: float = -s if seg[0] == 0 else s
	var at: float = span.y if e > 0.0 else span.x
	_bx(seg, "marking", at + e * 0.25, s * (MEDIAN + blvd.KERB) / 2.0, 0.003, 0.5, blvd.KERB - MEDIAN - 0.2, 0.02, 1.0)


## A zebra across the whole avenue in the cross street's mouth at end e (the median is broken there).
func _crossing(seg: Array, c: float, e: float, kerb: float) -> void:
	var along: float = c + e * (14.0 - kerb - 1.7)
	var u: float = -blvd.KERB + 0.7
	while u < blvd.KERB - 0.4:
		_bx(seg, "bv_paint", along, u, 0.003, 2.8, 0.5, 0.02, 1.0)
		u += 1.0
	stats["zebras"] += 1


## The raised median: a granite kerb round a pale stone cap, clipped hedges in a planted bed, a double deco lamp in the
## middle of the block. Under the Crown's deck the bed and lamp give way to the deck's columns (upper.gd) and a low
## stone barrier. Solid (avenues-2): one box BARRIER_H tall over the kerb's length and one over each nose's first step,
## so a car that hits it is stopped by a wall face (never a ramp); the low tip step stays open. It stops STOP_BACK + 0.4
## short of each cross street's kerb, so every crossing is a full opening (left turns and U-turns go there: a block's
## median is only 9 to 14 m long).
const BARRIER_H := 0.45
const NOSE := 0.6          # the nose's first step, BARRIER_H tall
func _median(seg: Array, c: float, ends: Dictionary) -> void:
	var span := _span(c, ends, STOP_BACK + 0.4)
	var length := span.y - span.x
	if length < 2.0:
		return
	var mid := (span.x + span.y) / 2.0
	_bx(seg, "dt_granite", mid, 0.0, 0.0, length, MEDIAN * 2.0, MEDIAN_H, 1.0)
	_solid(seg, mid, 0.0, length, MEDIAN * 2.0, BARRIER_H)
	# Rounded noses: two narrower steps at each end, the first as tall as the barrier.
	for e in [-1.0, 1.0]:
		var tip: float = (span.y if e > 0.0 else span.x)
		_bx(seg, "dt_granite", tip + e * NOSE / 2.0, 0.0, 0.0, NOSE, MEDIAN * 1.3, BARRIER_H, 1.0)
		_bx(seg, "dt_granite", tip + e * (NOSE + 0.1), 0.0, 0.0, 0.2, MEDIAN * 0.6, MEDIAN_H, 1.0)
		_solid(seg, tip + e * NOSE / 2.0, 0.0, NOSE, MEDIAN * 1.3, BARRIER_H)
	var covered := false
	for k in 5:
		if isl.upper.raised(_p(seg, span.x + length * float(k) / 4.0, 0.0)):
			covered = true
	if covered:
		# A stone barrier on the kerb, the deck's columns standing through it, hazard bands on its ends.
		_bx(seg, "dt_stone", mid, 0.0, MEDIAN_H, length - 0.2, MEDIAN * 2.0 - 0.3, BARRIER_H - MEDIAN_H, 1.0)
		for e in [-1.0, 1.0]:
			var tip: float = (span.y if e > 0.0 else span.x)
			_bx(seg, "stall_paint2", tip - e * 0.4, 0.0, BARRIER_H, 0.5, MEDIAN * 2.0 - 0.3, 0.012, 0.0)
		return
	# A planted bed with clipped hedges, stone blocks at its ends as tall as the barrier.
	_bx(seg, "bv_soil", mid, 0.0, MEDIAN_H, length - 2.0, MEDIAN * 2.0 - 0.5, 0.03, 1.0)
	for e in [-1.0, 1.0]:
		var tip: float = (span.y if e > 0.0 else span.x)
		_bx(seg, "dt_stone", tip - e * 0.5, 0.0, MEDIAN_H, 1.0, MEDIAN * 2.0 - 0.3, BARRIER_H - MEDIAN_H + 0.02, 1.0)
	var a := span.x + 1.6
	while a < span.y - 1.6:
		if absf(a - c) > 1.4:
			var hk := absi(hash(Vector3i(roundi(a * 4.0), 11, roundi(float(seg[1]) * 4.0))))
			var r := 0.42 + float(hk % 4) * 0.04
			blvd._clump(_p(seg, a, 0.0, MEDIAN_H + r * 0.6), r, hk)
		a += 0.9
	stats["planters"] += 1
	if not _low_overhead(_p(seg, c, 0.0), 9.5):
		_lamp(_p(seg, c, 0.0, MEDIAN_H), Vector3(1, 0, 0) if seg[0] == 0 else Vector3(0, 0, 1), true)


## A collision box `length` along the avenue, `width` across, from the road up to `height`.
func _solid(seg: Array, along: float, u: float, length: float, width: float, height: float) -> void:
	var size := Vector3(width, height, length) if seg[0] == 0 else Vector3(length, height, width)
	isl._solid(_p(seg, along, u, height / 2.0), size)
	stats["solid"] = int(stats.get("solid", 0)) + 1


## True if a road deck (a ramp) passes lower than `h` over p.
func _low_overhead(p: Vector3, h: float) -> bool:
	var d: float = w.roads.deck_height(Vector3(p.x, 0.0, p.z), 2.5)
	return not is_nan(d) and d < h


## One side of one block: trees in pits with bronze grates, the deco lamp at the kerb, bollards at the corners, a bench
## and a bin, a bus stop on one block of each avenue.
func _sidewalk(seg: Array, c: float, s: float, stop: bool) -> void:
	var span := _span(c, {-1.0: _cross_kerb(seg, c, -1.0, s), 1.0: _cross_kerb(seg, c, 1.0, s)})
	var kerb_key := "road_stripe1"
	_bx(seg, kerb_key, (span.x + span.y) / 2.0, s * (blvd.KERB + 0.1), 0.01, span.y - span.x + 0.2, 0.2, 0.08, 0.0)
	# A granite kerb edge along the stripe.
	_bx(seg, "dt_granite", (span.x + span.y) / 2.0, s * (blvd.KERB + 0.35), 0.0, span.y - span.x, 0.3, 0.075, 1.0)
	for along in [c - 7.5, c + 7.5]:
		if along > span.x + 2.0 and along < span.y - 2.0 and not (stop and absf(along - c) < 4.0):
			if not _low_overhead(_p(seg, along, s * TREE_U), 7.0):
				_tree(seg, along, s * TREE_U)
	var lamp_at: float = c - 2.0 * s
	if not _low_overhead(_p(seg, lamp_at, s * (blvd.KERB + 0.6)), 9.5):
		_lamp(_p(seg, lamp_at, s * (blvd.KERB + 0.6), 0.06), (_p(seg, lamp_at, -s) - _p(seg, lamp_at, 0.0)).normalized(), false)
	for e in [-1.0, 1.0]:
		# Bollards along the kerb short of the corner, not on it: a car cutting the corner rides over the kerb.
		var corner: float = (span.y if e > 0.0 else span.x) - e * 2.2
		for k in 3:
			_bollard(seg, corner - e * 1.1 * float(k), s * (blvd.KERB + 0.45))
	if stop:
		blvd._bus_stop(seg, c + 1.0, s)
	else:
		_bench(seg, c + 3.2 * s, s)
		Props.cyl(blvd, "dt_bronze", _p(seg, c - 4.0 * s, s * (blvd.KERB + 0.7), 0.06), 0.27, 0.95, 8, blvd.NEAR, 0.0, 0.95, "dt_granite")


## A tree in a square pit under a bronze grate (boulevards.gd's tree, with a deco grate).
func _tree(seg: Array, along: float, u: float) -> void:
	blvd._tree(seg, along, u)
	_bx(seg, "dt_grate", along, u, 0.061, 1.4, 1.4, 0.02, 1.0)
	_bx(seg, "dt_bronze", along, u - 0.72, 0.06, 1.5, 0.08, 0.05, 1.0)
	_bx(seg, "dt_bronze", along, u + 0.72, 0.06, 1.5, 0.08, 0.05, 1.0)
	stats["trees"] += 1


func _bollard(seg: Array, along: float, u: float) -> void:
	var foot := _p(seg, along, u, 0.06)
	Props.cyl(blvd, "dt_bronze", foot, 0.12, 0.75, 8, blvd.NEAR, 0.0, 0.75, "dt_bronze", 0.0, 0.1)
	Props.cyl(blvd, "dt_bronze", foot + Vector3(0, 0.75, 0), 0.08, 0.12, 8, blvd.NEAR, 0.0, 0.12, "dt_bronze", 0.04)
	isl._solid(foot + Vector3(0, 0.45, 0), Vector3(0.24, 0.9, 0.24))


## A stone bench on bronze legs, its back to the buildings.
func _bench(seg: Array, along: float, s: float) -> void:
	var u: float = s * (blvd.KERB + 2.6)
	_bx(seg, "dt_stone", along, u, 0.42, 2.0, 0.5, 0.1, 1.0)
	for e in [-0.75, 0.75]:
		_bx(seg, "dt_bronze", along + e, u, 0.06, 0.12, 0.42, 0.36, 1.0)
	_bx(seg, "dt_stone", along, u + s * 0.27, 0.52, 2.0, 0.08, 0.5, 1.0)
	blvd.people["seats"].append([_p(seg, along, u, 0.52), (_p(seg, along, -s) - _p(seg, along, 0.0)).normalized()])


## The avenues' lamp standard (art-deco futurism, grounded): a granite plinth, a fluted bronze shaft that steps in at a
## collar, a stepped crown, and a frosted lantern on an arm (two, back to back, in the median) over the lanes.
func _lamp(foot: Vector3, out: Vector3, double: bool) -> void:
	var h := 8.6
	isl._box("dt_granite", foot + Vector3(0, 0.3, 0), Vector3(0.62, 0.6, 0.62), 1.0)
	isl._box("dt_bronze", foot + Vector3(0, 0.68, 0), Vector3(0.46, 0.16, 0.46), 1.0)
	Props.cyl(blvd, "dt_bronze", foot + Vector3(0, 0.76, 0), 0.15, 4.2, 8, blvd.MIDT, 0.0, 4.2, "", 0.0, 0.11)
	isl._box("dt_bronze", foot + Vector3(0, 5.0, 0), Vector3(0.34, 0.12, 0.34), 1.0)
	Props.cyl(blvd, "dt_bronze", foot + Vector3(0, 5.06, 0), 0.09, h - 5.06, 8, blvd.MIDT, 0.0, h - 5.06, "", 0.0, 0.07)
	isl._box("dt_bronze", foot + Vector3(0, h + 0.05, 0), Vector3(0.3, 0.1, 0.3), 1.0)
	isl._box("dt_bronze", foot + Vector3(0, h + 0.17, 0), Vector3(0.18, 0.14, 0.18), 1.0)
	isl._box("dt_bronze", foot + Vector3(0, h + 0.5, 0), Vector3(0.05, 0.55, 0.05), 1.0)
	isl._solid(foot + Vector3(0, 2.0, 0), Vector3(0.4, 4.0, 0.4))
	var sides: Array = [out, -out] if double else [out]
	for d: Vector3 in sides:
		var tip: Vector3 = foot + d * 1.7 + Vector3(0, h - 0.35, 0)
		Props.beam(blvd, "dt_bronze", foot + d * 0.08 + Vector3(0, h - 0.6, 0), tip, 0.07, blvd.MIDT)
		Props.beam(blvd, "dt_bronze", foot + d * 0.08 + Vector3(0, h - 1.3, 0), foot + d * 0.9 + Vector3(0, h - 0.62, 0), 0.05, blvd.MIDT)
		var lantern: Vector3 = tip - Vector3(0, 0.38, 0)
		var across := Vector3(absf(d.z), 0.0, absf(d.x))
		isl._box("dt_bronze", lantern + Vector3(0, 0.33, 0), Vector3(0.52, 0.08, 0.52), 1.0)
		isl._box("dt_bronze", lantern + Vector3(0, 0.42, 0), Vector3(0.3, 0.1, 0.3), 1.0)
		isl._box("dt_glass", lantern, Vector3(0.36, 0.56, 0.36), 0.0)
		for k in [-1.0, 1.0]:
			isl._box("dt_bronze", lantern + (d + across) * 0.19 * k, Vector3(0.04, 0.58, 0.04), 1.0)
			isl._box("dt_bronze", lantern + (d - across) * 0.19 * k, Vector3(0.04, 0.58, 0.04), 1.0)
		isl._box("dt_bronze", lantern - Vector3(0, 0.31, 0), Vector3(0.24, 0.06, 0.24), 1.0)
		isl._light(lantern - Vector3(0, 1.2, 0), LAMP_GLOW, 1.0)
		stats["lamps"] += 1


## Where an outer lane ends before one of the 28 m stretches by the night markets (one lane each way: the blocks at
## (2, 5) and (4, 2) are markets and cannot be squeezed): [axis 0 | 2, line X, along where the taper starts, along of
## the end (the stop line), side s, lane divider |u|, outer edge |u|]. Painted only: a diagonal edge line that closes
## the outer lane into the inner, hatching in the gore, and a merge arrow. Two on the avenues, two on the boulevards
## that carry on beyond the markets (boulevards.gd's z = 84 and x = 84 segments, at their x = 0 / z = 0 ends).
const TAPERS := [
	[2, 84.0, 50.5, 35.6, -1.0, MEDIAN + LANE, 8.25],    # Crown Avenue westbound, before x = 28
	[0, 84.0, 50.5, 35.6, 1.0, MEDIAN + LANE, 8.25],     # Meridian Avenue northbound, before z = 28
	[2, 84.0, -22.0, -4.2, 1.0, 3.2, 6.3],               # the z = 84 boulevard eastbound, before x = 0
	[0, 84.0, -22.0, -4.2, -1.0, 3.2, 6.3],              # the x = 84 boulevard southbound, before z = 0
]


func _tapers() -> void:
	for tp in TAPERS:
		var seg := [int(tp[0]), float(tp[1])]
		var a0: float = tp[2]
		var a1: float = tp[3]
		var sd: float = tp[4]
		var u_in: float = sd * float(tp[5])
		var u_out: float = sd * float(tp[6])
		_paint_line(seg, a0, u_out, a1, u_in, 0.15)
		# Hatching in the gore: strips from the outer edge to the diagonal, slanted.
		var n := 5
		for k in n:
			var f := (float(k) + 0.6) / float(n)
			var a := lerpf(a0, a1, f)
			var u_diag := lerpf(u_out, u_in, f)
			_paint_line(seg, a - (a1 - a0) * 0.06, u_out, a, u_diag, 0.22)
		# A merge arrow in the closing lane: a shaft along the lane bending toward the inner lane.
		var am := lerpf(a0, a1, 0.25)
		var um := (u_in + u_out) / 2.0
		var dir := signf(a1 - a0)
		_paint_line(seg, am - dir * 3.0, um, am, um, 0.18)
		_paint_line(seg, am, um, am + dir * 2.2, um - sd * 1.3, 0.18)
		_paint_line(seg, am + dir * 2.2, um - sd * 1.3, am + dir * 1.2, um - sd * 1.3, 0.18)
		_paint_line(seg, am + dir * 2.2, um - sd * 1.3, am + dir * 2.0, um - sd * 0.3, 0.18)


## A strip of road paint from (along a, u) to (along b, v), `width` wide, flat on the road.
func _paint_line(seg: Array, a: float, u: float, b: float, v: float, width: float) -> void:
	var p := _p(seg, a, u, 0.004)
	var q := _p(seg, b, v, 0.004)
	var d := Vector3(q.x - p.x, 0.0, q.z - p.z)
	if d.length() < 0.05:
		return
	var yaw := atan2(d.x, d.z)
	Props.part(blvd, "marking", (p + q) / 2.0 + Vector3(0, 0.01, 0), Basis(Vector3.UP, yaw), Vector3(width, 0.02, d.length()), blvd.FAR, false, 1.0)


## Spire Avenue's south end (avenues-2): a T against the seawall at z = 168, which runs across the avenue's east half
## (block (8, 7)'s sea edge) and on south along x = 168 (block (7, 8)'s). It read as a dead end. Now it is a marked
## junction: turn arrows in the southbound lanes (outer: right, onto the z = 168 street west; inner: straight on down
## the lane along the wall, or left onto the one along (8, 7)'s sea edge), a solid edge line along the wall's face
## across the avenue (the T's far kerb), a chevron board on the wall facing up the avenue (chevrons out both ways), and
## an avenue lamp standard on the wall's corner lighting the junction. Painted and dressed only: no road moves.
const T_END := 168.0       # the junction's line (the avenue's last cell edge)
const WALL_FACE := 0.8     # island.gd `_coast_edges`: the wall stands from the line 0.8 m into the land cell


func _spire_end() -> void:
	for seg in segments:
		if int(seg[5]) != 2 or absf(float(seg[3]) + 14.0 - T_END) > 0.5:
			continue
		var cell: Vector2i = w.cell_at(_p(seg, T_END - 14.0, 14.0))       # block (8, 7), east of the line
		if isl.land.has(cell + Vector2i(0, 1)):
			return                                               # no wall there: nothing to mark
		var face := T_END - WALL_FACE                            # the wall's road face, along the line
		var ends := {-1.0: 4.0, 1.0: _cross_kerb(seg, T_END - 14.0, 1.0, 1.0)}
		var stop := T_END - float(ends[1.0]) - STOP_BACK          # this side's stop line (`_lanes`)
		# Turn arrows, two sets up the southbound lanes (the -x side runs +z).
		for back in [6.0, 20.0]:
			_arrow(seg, stop - back, -(MEDIAN + LANE * 1.5), "r")
			_arrow(seg, stop - back, -(MEDIAN + LANE * 0.5), "sl")
		# The T's far kerb: a solid line along the wall across the avenue's east half.
		_paint_line(seg, face - 0.35, 0.3, face - 0.35, blvd.KERB - 0.4, 0.15)
		# The chevron board on two posts on the wall, centred on the east half, facing up the avenue.
		var ctr := _p(seg, face - 0.12, blvd.KERB / 2.0, 1.75)
		var half_w := 2.0
		for k in [-1.0, 1.0]:
			Props.post(blvd, "dt_granite", _p(seg, face - 0.18, blvd.KERB / 2.0 + k * (half_w + 0.15), 0.0), 0.07, 2.2, 6, blvd.NEAR)
		# Two halves meeting in the middle: chevrons pointing east on the east half, west on the west half (as seen
		# from the avenue: looking +z, +x is on the left).
		var up := Vector3(0, 0.4, 0)
		for k in [-1.0, 1.0]:
			var inner := ctr
			var outer := ctr + Vector3(k * half_w, 0, 0)
			var left: Vector3 = outer if k > 0.0 else inner     # the viewer's left edge
			var right: Vector3 = inner if k > 0.0 else outer
			if k > 0.0:       # pointing to the viewer's left: the texture mirrored
				Props.sheet(blvd, "dt_chevron", right + up, left + up, left - up, right - up, blvd.MIDT)
			else:
				Props.sheet(blvd, "dt_chevron", left + up, right + up, right - up, left - up, blvd.MIDT)
		# A lamp standard on the wall's corner, its lantern over the junction.
		var foot := Vector3(float(seg[1]) + 0.45, 0.9, face + 0.4)
		_lamp(foot, Vector3(-1, 0, -1).normalized(), false)
		stats["spire_end"] = 1


## A lane arrow painted at `a` along, lane middle `u`, pointing +along: "s" straight, "r" right turn (the driver's
## right going +along on an x-line is -u), "l" left, "sl" straight and left.
func _arrow(seg: Array, a: float, u: float, kind: String) -> void:
	var rs := -1.0 if seg[0] == 0 else 1.0     # the driver's right in u
	_paint_line(seg, a - 2.6, u, a, u, 0.16)
	if "s" in kind:
		_paint_line(seg, a, u, a + 1.6, u, 0.16)
		_paint_line(seg, a + 1.6, u, a + 0.8, u - 0.45, 0.14)
		_paint_line(seg, a + 1.6, u, a + 0.8, u + 0.45, 0.14)
	for side in [["r", rs], ["l", -rs]]:
		if not (side[0] in kind):
			continue
		var d: float = side[1]
		var tip_a := a + 0.9
		var tip_u: float = u + d * 1.1
		_paint_line(seg, a, u, tip_a, tip_u, 0.16)
		_paint_line(seg, tip_a, tip_u, tip_a - 0.75, tip_u, 0.14)
		_paint_line(seg, tip_a, tip_u, tip_a + 0.05, tip_u - d * 0.7, 0.14)


## Courier drop points on the sidewalks (made the way avenues.gd makes its own): [avenue index, block n, side].
const DROPS := [[0, 2, -1.0, "CROWN AVENUE"], [1, 5, 1.0, "MERIDIAN AVENUE"]]


func _drops() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var drops: Array[Node3D] = []
	for spec in DROPS:
		for seg in segments:
			if int(seg[5]) != int(spec[0]):
				continue
			var s: float = spec[2]
			var along: float = float(seg[2]) + float(spec[1]) * w.PITCH - 5.5 * s
			var pos := _p(seg, along, s * 11.4, 0.6)
			var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true)
			drop.name = spec[3]
			drop.set_meta("tip", "drop")
			drop.set_meta("prompt", w._drop_prompt.bind(drop))
			drop.set_meta("action", w._drop_use.bind(drop))
			drop.set_meta("gesture", "interact")
			drops.append(drop)
			isl._light(pos + Vector3(0, 1.0, 0), green, 0.6)
	# Listed after every other drop point (avenues.gd's are deferred too): two frames late, so each older drop keeps its
	# place in the list.
	(func() -> void: (func() -> void: w.drop_points.append_array(drops)).call_deferred()).call_deferred()


# --- facade depth on the avenue blocks (avenues-2) --------------------------------------------------------------------

## Downtown's towers beside an avenue (blvd.core_lots), on their faces that front it: real depth from the street to the
## third storey, like facade_kit.gd gives the ordinary blocks. A bronze-capped stone string course over the shop storey
## (3.55), stone mullion fins on the facade textures' 2.5 m bay grid from it up to a sill course at FIN_TOP, a thinner
## course between, all kept 0.35 m off the corners (the towers' corner fins stand there). A piece that would meet a
## sign (gf.avoids) or a fixture the tower marked (screens, fins: island.towers) is left out. Under FIN_TOP, so it never
## reaches the Crown's deck (12 m). No random numbers. Called by island.gd after facade_kit.gd.
const FIN_TOP := 10.0
const FIN_OUT := 0.26

func facades() -> void:
	if segments.is_empty() or OS.get_environment("LOWLIGHT_FACADE") == "off":
		return
	var avoid: Array = []
	for a: AABB in isl.gf.avoids:
		avoid.append(a)
	for t: Dictionary in isl.towers:
		if t["kind"] == "fixture":
			avoid.append(t["box"])
	for b: Dictionary in isl.gf.notes:
		var pos: Vector3 = b["pos"]
		var size: Vector3 = b["size"]
		var cell: Vector2i = w.cell_at(pos)
		if not blvd.core_lots.has(cell) or b["kind"] != "" or pos.y - size.y / 2.0 > 1.0 or pos.y + size.y / 2.0 < FIN_TOP + 4.0:
			continue
		for side in 4:
			var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
			var t := Vector3.UP.cross(n)
			var width: float = absf(size.dot(t))
			var plane := pos + n * (absf(size.dot(n)) / 2.0)
			plane.y = 0.0
			if width < 4.0 or not _on_avenue(plane, n):
				continue
			_deco_face(plane, n, t, width, avoid)
	if OS.get_environment("LOWLIGHT_DOWNTOWN_STATS") != "":
		print("DOWNTOWN FACADES: ", stats.get("facades", 0), " faces, ", stats.get("fins", 0), " fins")


## True if the face fronts one of the avenues (its plane on the avenue's building line, facing it).
func _on_avenue(plane: Vector3, n: Vector3) -> bool:
	var cell: Vector2i = w.cell_at(plane - n * 0.5)
	for m in blvd.maps.get(cell, []):
		if blvd.is_avenue(m) and n[int(m[0])] * float(m[2]) > 0.5 and absf(plane[int(m[0])] - (float(m[1]) - float(m[2]) * blvd.face_of(m))) < 0.7:
			return true
	return false


func _deco_face(plane: Vector3, n: Vector3, t: Vector3, width: float, avoid: Array) -> void:
	var run := width - 0.7
	stats["facades"] = int(stats.get("facades", 0)) + 1
	# The string course: a stone band with a bronze drip under it; the mid course; the sill course at the top.
	_course(plane, n, t, run, 3.55, 0.34, 0.2, "dt_stone", avoid)
	_course(plane, n, t, run, 3.38, 0.3, 0.06, "dt_bronze", avoid)
	_course(plane, n, t, run, 6.25, 0.16, 0.1, "dt_stone", avoid)
	_course(plane, n, t, run, FIN_TOP, 0.32, 0.22, "dt_stone", avoid)
	# Mullion fins on the bay lines (the 2.5 m world grid), between the courses.
	var a0 := plane.dot(t) - run / 2.0
	var a1 := plane.dot(t) + run / 2.0
	var base := plane - t * plane.dot(t)
	var k := ceilf((a0 + 0.2) / 2.5)
	while k * 2.5 <= a1 - 0.2:
		var at := base + t * (k * 2.5)
		var y0 := 3.65
		var h := FIN_TOP - 0.11 - y0
		var c := at + n * (FIN_OUT / 2.0) + Vector3(0, y0 + h / 2.0, 0)
		var sz := t.abs() * 0.2 + n.abs() * FIN_OUT + Vector3(0, h, 0)
		if not _meets(AABB(c - sz / 2.0, sz), avoid):
			isl._box("dt_stone", c, sz, 2.0)
			# A bronze cap where the fin meets the sill course, a fluted shadow line down its face.
			isl._box("dt_bronze", at + n * (FIN_OUT + 0.01) + Vector3(0, FIN_TOP - 0.45, 0), t.abs() * 0.24 + n.abs() * 0.04 + Vector3(0, 0.5, 0), 1.0)
			isl._box("dt_granite", at + n * (FIN_OUT + 0.005) + Vector3(0, y0 + h / 2.0 - 0.3, 0), t.abs() * 0.05 + n.abs() * 0.02 + Vector3(0, h - 0.8, 0), 1.0)
			stats["fins"] = int(stats.get("fins", 0)) + 1
		k += 1.0


## A horizontal course along the face (`run` long, `out` proud, `h` tall, middle at y), cut where it would meet
## something in `avoid` (kept in pieces either side).
func _course(plane: Vector3, n: Vector3, t: Vector3, run: float, y: float, out: float, h: float, key: String, avoid: Array) -> void:
	var a := -run / 2.0
	var piece_from := a
	var step := 0.5
	while a < run / 2.0 + 0.001:
		var end := minf(a + step, run / 2.0)
		var c := plane + t * ((a + end) / 2.0) + n * (out / 2.0) + Vector3(0, y, 0)
		var sz := t.abs() * (end - a) + n.abs() * out + Vector3(0, h, 0)
		var hit := _meets(AABB(c - sz / 2.0, sz), avoid)
		if hit or end >= run / 2.0 - 0.001:
			var to := a if hit else end
			if to - piece_from > 0.3:
				var cc := plane + t * ((piece_from + to) / 2.0) + n * (out / 2.0) + Vector3(0, y, 0)
				isl._box(key, cc, t.abs() * (to - piece_from) + n.abs() * out + Vector3(0, h, 0), 2.0)
			piece_from = end
		a = end
		if end >= run / 2.0 - 0.001:
			break


func _meets(box: AABB, avoid: Array) -> bool:
	for a: AABB in avoid:
		if a.intersects(box):
			return true
	return false


# --- the map and the street names ------------------------------------------------------------------------------------

## For streets.gd and the phone's MAP: [name, [Vector2 a, Vector2 b], half width] per avenue.
func map_lines() -> Array:
	var out: Array = []
	for seg in segments:
		var ax: int = seg[0]
		var X: float = seg[1]
		var a0: float = float(seg[2]) - 14.0
		var a1: float = float(seg[3]) + 14.0
		var p0 := Vector2(X, a0) if ax == 0 else Vector2(a0, X)
		var p1 := Vector2(X, a1) if ax == 0 else Vector2(a1, X)
		out.append([NAMES[int(seg[5])], [p0, p1], blvd.KERB])
	return out
