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
const Tex := preload("res://scripts/textures.gd")

const SEGMENTS := [
	["x", -5, -1, 5],    # x = -168, the docks' west road, z -70 .. 98
	["x", -3, -3, 2],    # x = -112, west of the ward, z -126 .. 14
	["z", 0, -5, -1],    # z = -28, the west cross boulevard, x -182 .. -70
	["z", 8, -1, 2],     # z = 196, the south side, x -70 .. 14
	["x", 4, -1, 1],     # x = 84, east of the ward, z -70 .. -14
	["z", 4, -1, 1],     # z = 84, south of the ward, x -70 .. -14
]

const LANE := 3.2          # two lanes each way
const PARK := 6.4          # the parking lane's inner edge (from the centre line)
const KERB := 8.6          # kerb line
const FACE := 12.6         # building line: a 4 m sidewalk
const OLD_FACE := 5.5      # where the block's buildings stood (island: half the block 10 m, less the 1.5 m pavement)
const LOT := 8.5           # block centre to the old building line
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
var segments: Array = []   # the segments kept by `plan`: [axis 0 | 2, X, along from, along to, cells]
var stats := {"squeezed": 0, "cut": 0, "dropped": 0, "lights_dropped": 0}
var rng := RandomNumberGenerator.new()
## Street lamps' lights (y 4.2) as the island first placed them, where a boulevard moved or dropped them: stalls.gd
## steers its pavement props round these instead (`lamps_moved` are where they went), so its random numbers come out
## exactly as before and no other block's props move.
var lamps_dropped: Array[Vector3] = []
var lamps_moved := {}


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


func _plain(cell: Vector2i) -> bool:
	if not isl.land.has(cell):
		return false
	var z: String = isl.zone[cell]
	if z != "mid" and z != "dock":
		return false
	if isl.avenues.owns(cell) or isl.stalls.markets.has(cell):
		return false
	return not (cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME])


func _add_map(cell: Vector2i, ax: int, X: float, s: float) -> void:
	if not maps.has(cell):
		maps[cell] = []
	maps[cell].append([ax, X, s])


## True if a boulevard runs along one side of the cell.
func touches(cell: Vector2i) -> bool:
	return maps.has(cell)


# --- the squeeze -------------------------------------------------------------------------------------------

## A box (or a collision box: `solid`) of a block beside a boulevard, as it should now be: [pos, size], or [] to
## leave it out. Anything not in such a block comes back unchanged.
func fit(pos: Vector3, size: Vector3, solid := false) -> Array:
	if not on:
		return [pos, size]
	var cell: Vector2i = w.cell_at(pos)
	if not maps.has(cell):
		return [pos, size]
	var top := pos.y + size.y / 2.0
	for m in maps[cell]:
		var ax: int = m[0]
		var X: float = m[1]
		var s: float = m[2]
		var b0: float = pos[ax] - size[ax] / 2.0
		var b1: float = pos[ax] + size[ax] / 2.0
		if top <= 0.2:
			if solid:
				continue                       # the ground's collision stays whole
			# Flat on the ground: cut back to the new kerb.
			var kerb := X - s * KERB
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
			continue
		var r := _squeeze(ax, X, s, b0, b1)
		if r.size() == 2:
			pos[ax] = (r[0] + r[1]) / 2.0
			if size[ax] > 2.5:
				size[ax] = r[1] - r[0]
			stats["squeezed"] += 1
		elif absf(pos[ax] - X) < DROP and size[ax] < 4.0:
			stats["dropped"] += 1
			return []
		elif minf(absf(b0 - X), absf(b1 - X)) < FACE - 0.3 and size[ax] < 20.0:
			# Something set out past the lot (a dock's container stack) that would stand in the new street.
			if DEBUG:
				print("BLVD DROPPED ", cell, " ax", ax, " pos ", pos, " size ", size)
			stats["dropped"] += 1
			return []
	return [pos, size]


## A light of such a block: where it goes now, or NAN in x to leave it out.
func fit_light(p: Vector3) -> Vector3:
	if not on:
		return p
	var cell: Vector2i = w.cell_at(p)
	if not maps.has(cell):
		return p
	var q := _fit_light(cell, p)
	if is_equal_approx(p.y, 4.2) and q != p:
		lamps_dropped.append(p)
		if not is_nan(q.x):
			lamps_moved[q] = true
	return q


func _fit_light(cell: Vector2i, p: Vector3) -> Vector3:
	for m in maps[cell]:
		var ax: int = m[0]
		var X: float = m[1]
		var s: float = m[2]
		var r := _squeeze(ax, X, s, p[ax], p[ax])
		if r.size() == 2:
			p[ax] = r[0]
		elif absf(p[ax] - X) < DROP:
			stats["lights_dropped"] += 1
			return Vector3(NAN, NAN, NAN)
	return p


## [b0, b1] after the squeeze, if the span lies within the block's old lot (give or take what hangs on its walls);
## [] if it does not.
func _squeeze(ax: int, X: float, s: float, b0: float, b1: float) -> Array:
	var far: float = X - s * (w.PITCH / 2.0 + LOT)        # the lot's far edge, which stays put
	var near: float = X - s * OLD_FACE                     # the old building line
	var lo := minf(far, near) - 0.6
	var hi := maxf(far, near) + 0.6
	if b0 < lo or b1 > hi:
		return []
	var k: float = (FACE - (w.PITCH / 2.0 + LOT)) / (OLD_FACE - (w.PITCH / 2.0 + LOT))   # new depth / old depth
	return [far + (b0 - far) * k, far + (b1 - far) * k]


## For groundfloor.gd: does this face (its plane's middle and outward normal) front a boulevard?
func fronts(plane: Vector3, n: Vector3) -> bool:
	var cell: Vector2i = w.cell_at(plane - n * 0.5)
	if not maps.has(cell):
		return false
	for m in maps[cell]:
		var ax: int = m[0]
		var X: float = m[1]
		var s: float = m[2]
		if n[ax] * s > 0.5 and absf(plane[ax] - (X - s * FACE)) < 0.7:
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
		if absf(p[ax] - X) < FACE:
			p[ax] = X - s * (KERB + 1.0)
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
	isl._def("bv_rail", G.call(Tex.noise(rng, Color(0.62, 0.64, 0.60), 0.05), "paint"))
	for i in PAINTS.size():
		isl._def("pc_paint%d" % i, G.call(Tex.noise(rng, PAINTS[i], 0.02), "paint"))
	isl._def("pc_glass", Tex.noise(rng, Color(0.07, 0.08, 0.09), 0.03), 0.02)
	isl._def("pc_tyre", Tex.noise(rng, Color(0.05, 0.05, 0.05), 0.05))
	isl._def("pc_trim", G.call(Tex.noise(rng, Color(0.09, 0.09, 0.1), 0.03), "plastic"))
	isl._def("pc_tail", Tex.noise(rng, Color(0.45, 0.05, 0.04), 0.0), 0.35)


## Draws every boulevard (after the blocks, before the ground floors).
func build() -> void:
	on = false
	_materials()
	for seg in segments:
		_segment(seg)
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
		for s in [-1.0, 1.0]:
			# Kerb stripe at the new kerb, the length of the block's paving.
			_bx(seg, kerb_key, c, s * (KERB + 0.1), 0.01, SPAN * 2.0 + 0.4, 0.2, 0.08, 0.0)
			# Parking lane: its edge line and a tick at every bay (6 m bays).
			_bx(seg, "marking", c, s * PARK, 0.002, SPAN * 2.0, 0.12, 0.02, 1.0)
			for k in [-9.0, -3.0, 3.0, 9.0]:
				_bx(seg, "marking", c + k, s * (PARK + 0.55), 0.002, 0.12, 1.1, 0.02, 1.0)
			# Lane dashes between the two lanes of this side.
			for k in 4:
				_bx(seg, "marking", c - 8.25 + k * 5.5, s * LANE, 0.002, 2.6, 0.12, 0.02, 1.0)
			_side(seg, c, s, n == mid_block and s > 0.0)
		# Double centre line, broken at the crossings.
		for side in [-1.0, 1.0]:
			_bx(seg, "marking", c, side * 0.16, 0.002, SPAN * 2.0, 0.12, 0.02, 1.0)
		# Zebra crossings over the boulevard at each end of the block, in the cross street's mouth.
		for e in [-1.0, 1.0]:
			_zebra(seg, c + e * (SPAN + 1.9))


## One sidewalk of one block: trees in pits, a tall lamp, a bin, bollards at the corners, and on one block of the
## segment a bus stop.
func _side(seg: Array, c: float, s: float, stop: bool) -> void:
	var lamp_at := -4.0 * s
	for along in [-8.0, 0.0, 8.0]:
		if stop and along == 0.0:
			continue
		_tree(seg, c + along, s * 10.4)
	_lamp(seg, c + lamp_at, s)
	_bin(seg, c + lamp_at + 0.9, s * (KERB + 0.55))
	for e in [-1.0, 1.0]:
		_rail(seg, c + e * (SPAN - 2.4), s * (KERB + 0.3), 4.2)
		_bollard(seg, c + e * (SPAN - 0.3), s * (KERB + 0.3))
	if stop:
		_bus_stop(seg, c, s)
	# Parked cars in the three bays, about two in three taken (none in front of the bus stop).
	for bay in [-6.0, 0.0, 6.0]:
		if stop and bay == 0.0:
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
