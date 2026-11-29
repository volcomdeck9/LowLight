extends Node3D
## Raised and sloped roads, built from the route table in all(): the expressway
## ring round the island and the slip roads that climb to it. A new raised road
## (a hill road, an upper city level) is one more entry in that table.
##
## Each route is a smooth centreline through its control points (centripetal
## Catmull-Rom, so uneven spacing does not overshoot), cut into cross-sections
## every SAMPLE metres. A cross-section is a centre, a level `right` vector and
## a half width; the deck, barriers, markings, pylons, lamps and collision are
## all made from those. Geometry is merged into one mesh per material per
## SEGMENT cross-sections, each segment with one trimesh collision body.
##
## plan() works out the geometry only, so the island can ask where a road
## crosses its seawall while it builds; build() makes the meshes afterwards,
## once the island's materials and light pool exist.
##
## Cars are tuned for grades up to about 10% (see car.gd): keep slopes under that.

const SAMPLE := 3.0          # metres between cross-sections
const SEGMENT := 24          # cross-sections per mesh and collision chunk
const BARRIER_H := 0.9       # barrier height above the deck
const BARRIER_W := 0.5
const SLAB := 0.8            # deck thickness
const SKIRT := 4.0           # lower than this, the deck's sides run down to the ground
const EASE := 18.0           # length of the rounded start and end of a climb
const MERGE_LENGTH := 60.0   # how far a slip road runs alongside before it has tapered away
const OVERLAP := 0.05        # a merging deck tucks this far under the edge of the one it joins
const HASH := 16.0           # cell size of the lookup grid for deck queries
const LAMP_UP := 6.0
const BANK_K := 20.0         # radians of bank per unit of curvature (1 / radius): a 175 m bend gets the full bank
const BANK_SMOOTH := 3       # sections either side, averaged twice: the bank eases in and out over about 40 m
const BANK_TAPER := 30.0     # metres over which the bank fades to nothing beside a flat stretch
const TOWER_FLAT := 45.0     # no bank this close to a cable-stayed tower
const MERGE_FLAT := 6        # sections kept flat before and after where a slip road runs alongside
const FILL := 3.0            # a "ground" road rests on embankment up to this high; higher, it is a bridge
const SINK := 0.08           # graded ground lies this far under a road surface it carries
const MARGIN := 4.5          # graded ground stays at road level this far beyond the edge
const SHOULDER := 14.0       # then eases back to the natural ground over this
const BURY := 1.0            # sides of a graded road run this far into the ground
const EXTEND := 3            # sections of raised deck graded flush beyond each end of a graded run
const TAPER := 3             # sections over which the sink eases to nothing beside raised deck
const MIN_RUN := 4           # graded runs shorter than this are left raised
const RIM := 1.5             # width of the coping along the top of a banked channel
const Heights := preload("res://scripts/heights.gd")


## The route table.
## name:    how other routes refer to it (merge)
## width:   drivable width in metres; the barriers stand outside it
## points:  control points, Vector3; y is the deck height
## closed:  joins the last point back to the first
## lanes:   lane count: dashed lines between lanes, solid down the middle when 4 or more
## climb:   spread the height between the first point and the top (the last point, or
##          where the merge starts) into one even grade, eased in and out; other points'
##          y are ignored. Put the first point just under the ground (-0.08) so the
##          foot meets the street flush.
## merge:   name of an earlier route this one runs into. The last point is moved beside
##          that route's nearest edge, then the deck runs alongside it and tapers to
##          nothing over MERGE_LENGTH; the barriers between the two are left out.
## pylons:  metres between supports (0: none)
## lamps:   metres between street lamps, which alternate sides (0: none)
## light:   "cool" or "warm" lamps
## neon:    index into World.NEON for the line along the barrier tops
## towers:  Vector2 (x, z) points where a cable-stayed tower straddles the deck
## bank:    degrees of tilt into the bends at most (0 or absent: the deck stays level). The
##          tilt follows the centreline's curvature, is smoothed, and is forced flat near
##          towers and wherever another route merges in, so slip roads still meet it cleanly.
## widths:  per control point widths, overriding `width` (wider decks in hairpins).
## ground:  the road lies on a terrain (terrain.gd): grade() cuts and fills the ground to it
##          wherever that is land, and the road no more than `fill` (default FILL) above it, and
##          there the graded ground carries the cars (the surface is drawn but not solid),
##          the sides run into the ground and there are no pylons. Elsewhere it stays a
##          raised deck. Call grade() after plan() and before the terrain is built.
## shoulder: metres over which graded ground eases back to natural (default SHOULDER).
## barriers: "both" (default), "left", "right" or "none".
## barrier_h: barrier height (default BARRIER_H).
## gaps:    [Vector2 (x, z), radius] pairs: no barriers within radius of each point.
## surface: material key of the road surface (default "road").
## banks:   Vector2(rise, run): a trapezoid channel instead of a road. The width is the
##          flat floor; banks rise `rise` over `run` metres each side, topped by a RIM
##          coping in material `rim` (default "concrete"), banks in `bank` (default the
##          surface). Banks are solid; no barriers or markings. Lamps stand on the coping.
static func all() -> Array:
	return [
		{
			"name": "ring", "width": 11.0, "closed": true, "lanes": 4,
			"pylons": 25.0, "lamps": 24.0, "light": "cool", "neon": 1, "bank": 6.5,
			# Clockwise from the north-west, about 20 m off the coast; the straight from
			# (160, -218) to (270, -20) is the harbour bridge.
			"points": [
				Vector3(-100, 14, -224), Vector3(0, 14, -228), Vector3(100, 14, -228), Vector3(160, 14, -218),
				Vector3(196.7, 14, -152), Vector3(233.3, 14, -86), Vector3(270, 14, -20), Vector3(282, 14, 50),
				Vector3(282, 14, 120), Vector3(268, 14, 190), Vector3(230, 14, 236), Vector3(170, 14, 250),
				Vector3(60, 14, 250), Vector3(-20, 14, 256), Vector3(-70, 14, 280), Vector3(-120, 14, 268),
				Vector3(-170, 14, 232), Vector3(-218, 14, 190), Vector3(-248, 14, 130), Vector3(-250, 14, 40),
				Vector3(-246, 14, -50), Vector3(-230, 14, -110), Vector3(-190, 14, -170), Vector3(-150, 14, -208),
			],
			"towers": [Vector2(196.7, -152), Vector2(233.3, -86)],
		},
		{
			# Up the street at x = 56, out over the water, west along the north shore.
			"name": "north ramp", "width": 8.0, "lanes": 2, "climb": true, "merge": "ring",
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(56, -0.08, -146), Vector3(56, 0, -168), Vector3(54, 0, -188), Vector3(44, 0, -203),
				Vector3(24, 0, -210), Vector3(-10, 0, -214), Vector3(-62, 14, -218),
			],
		},
		{
			# Out of the street at z = -112 across the harbour, joining south of the bridge.
			"name": "harbour ramp", "width": 8.0, "lanes": 2, "climb": true, "merge": "ring",
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(144, -0.08, -112), Vector3(172, 0, -112), Vector3(196, 0, -108), Vector3(212, 0, -96),
				Vector3(222, 0, -80), Vector3(236, 0, -56), Vector3(250, 0, -28), Vector3(262, 0, 0),
				Vector3(267, 14, 20),
			],
		},
		{
			# Down the street at x = 140, then west along the south shore.
			"name": "south ramp", "width": 8.0, "lanes": 2, "climb": true, "merge": "ring",
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(140, -0.08, 198), Vector3(140, 0, 206), Vector3(140, 0, 216), Vector3(138.5, 0, 223.7),
				Vector3(134.1, 0, 230.1), Vector3(127.7, 0, 234.5), Vector3(120, 0, 236), Vector3(100, 0, 237),
				Vector3(60, 0, 239), Vector3(20, 0, 241), Vector3(-5, 14, 246),
			],
		},
		{
			# Out of the street at z = -56, then south along the west shore.
			"name": "west ramp", "width": 8.0, "lanes": 2, "climb": true, "merge": "ring",
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(-172, -0.08, -56), Vector3(-190, 0, -56), Vector3(-202, 0, -52), Vector3(-210, 0, -42),
				Vector3(-213, 0, -28), Vector3(-214, 0, -10), Vector3(-220, 0, 25), Vector3(-232, 0, 55),
				Vector3(-240, 14, 85),
			],
		},
		{
			# The Crown's upper level (upper.gd): up the street at x = 112 from the north,
			# onto the deck's crossing at z = 84 (its north edge is at z = 77). 9% at most.
			"name": "crown north ramp", "width": 7.4, "lanes": 2, "climb": true,
			"pylons": 25.0, "lamps": 24.0, "light": "cool", "neon": 1,
			"points": [Vector3(112, -0.08, -75), Vector3(112, 12, 77)],
		},
		{
			# Up the street at z = 168 from the west, onto the deck's crossing at x = 112.
			"name": "crown west ramp", "width": 7.4, "lanes": 2, "climb": true,
			"pylons": 25.0, "lamps": 24.0, "light": "cool", "neon": 1,
			"points": [Vector3(-47, -0.08, 168), Vector3(105, 12, 168)],
		},
		Heights.road(),       # the causeway off the ring and the switchback up the Heights
		Heights.channel(),    # the flood channel down the Heights' valley
		Heights.dam_road(),   # across the top of the Heights' dam
	]


var w                        # the world
var island                   # island.gd, for its materials, land map and light pool
var routes: Array = []       # one Dictionary per route, see _plan_route
var grid := {}               # Vector2i -> Array of [route index, cross-section index]
var segments: Array = []     # {"batches", "faces", "body", "mats", "centre"}
var keep_clear: Array[Callable] = []   # more places (Vector3 -> bool) where nothing is parked: avenues.gd's islands and park


# --- planning: geometry only ------------------------------------------------------

func plan(world) -> void:
	w = world
	for spec in all():
		routes.append(_plan_route(spec))
	for r in routes:
		_bank(r)
	for i in routes.size():
		_index(i)
	for i in routes.size():
		_find_openings(i)
	for r in routes:
		_bare(r)


func route(route_name: String) -> Dictionary:
	for r in routes:
		if r["name"] == route_name:
			return r
	return {}


## Cross-section count, and the index after k (wrapping on a closed route; -1 at the end).
func _next(r: Dictionary, k: int) -> int:
	var n: int = (r["pos"] as PackedVector3Array).size()
	if k + 1 < n:
		return k + 1
	return 0 if r["closed"] else -1


func _plan_route(spec: Dictionary) -> Dictionary:
	var pts: Array[Vector3] = []
	for p in spec["points"]:
		pts.append(p)
	var widths: Array[float] = []
	for p in pts:
		widths.append(spec["width"])
	if spec.has("widths"):
		for i in pts.size():
			widths[i] = spec["widths"][i]
	var top := pts.size() - 1           # control point where a climb levels out
	if spec.has("merge"):
		top = _add_merge(spec, pts, widths)
	var climb: bool = spec.get("climb", false)
	var y0 := pts[0].y
	var y1 := pts[top].y
	if climb:
		# Level the points the climb replaces, so they do not bend the curve beyond it.
		for i in top:
			pts[i].y = y1
	var closed: bool = spec.get("closed", false)
	var line := _spline(pts, widths, closed)
	var pos: PackedVector3Array = line["pos"]
	var width: PackedFloat32Array = line["width"]
	var dist: PackedFloat32Array = line["s"]
	if climb:
		var s_top: float = (line["at"] as PackedFloat32Array)[top]
		for k in pos.size():
			if dist[k] <= s_top:
				pos[k].y = y0 + (y1 - y0) * _ease(dist[k] / s_top, minf(EASE / s_top, 0.5))
	var right := PackedVector3Array()
	var half := PackedFloat32Array()
	var n := pos.size()
	for k in n:
		var a := pos[(k - 1 + n) % n] if (closed or k > 0) else pos[k]
		var b := pos[(k + 1) % n] if (closed or k < n - 1) else pos[k]
		var t := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		right.append(Vector3(-t.z, 0.0, t.x))
		half.append(width[k] / 2.0)
	var flat := PackedByteArray()
	flat.resize(n)
	var tilt := PackedFloat32Array()
	tilt.resize(n)
	var step := dist[1] - dist[0]       # the sections are evenly spaced along the line
	return {"name": spec["name"], "spec": spec, "closed": closed, "pos": pos, "right": right,
		"half": half, "s": dist, "open": PackedByteArray(), "flat": flat, "tilt": tilt,
		"step": step, "length": step * (n if closed else n - 1), "graded": PackedByteArray(flat), "bare": PackedByteArray(flat)}


## Replaces the last control point with a run of points alongside the route
## being joined, tapering to nothing. Returns the index where the merge starts.
func _add_merge(spec: Dictionary, pts: Array[Vector3], widths: Array[float]) -> int:
	var target := route(spec["merge"])
	var tpos: PackedVector3Array = target["pos"]
	var tright: PackedVector3Array = target["right"]
	var thalf: PackedFloat32Array = target["half"]
	var last := pts[pts.size() - 1]
	var k := _nearest(target, last)
	var side := signf((last - tpos[k]).dot(tright[k]))
	var heading := last - pts[pts.size() - 2]
	var along := Vector3(tright[k].z, 0.0, -tright[k].x)
	var step := 1 if heading.dot(along) > 0.0 else -1
	pts.pop_back()
	widths.pop_back()
	var top := pts.size()
	var count := int(MERGE_LENGTH / SAMPLE)
	var flat: PackedByteArray = target["flat"]
	for m in range(-MERGE_FLAT, count + MERGE_FLAT + 1):
		flat[posmod(k + step * m, tpos.size())] = 1
	target["flat"] = flat
	var width: float = spec["width"]
	for m in count + 1:
		var kk := posmod(k + step * m, tpos.size())
		var wm := width * (1.0 - float(m) / float(count))
		pts.append(tpos[kk] + tright[kk] * side * (thalf[kk] + wm / 2.0 - OVERLAP))
		widths.append(wm)
	return top


func _nearest(r: Dictionary, p: Vector3) -> int:
	var pos: PackedVector3Array = r["pos"]
	var best := 0
	for k in pos.size():
		if pos[k].distance_squared_to(p) < pos[best].distance_squared_to(p):
			best = k
	return best


## Tilts the deck into its bends: the signed curvature (positive turning right) sets a
## bank toward the inside, capped at the route's `bank`, smoothed, and faded out beside
## the sections marked flat (merges) and the cable-stayed towers. Stored as `tilt`, the
## drop in height per metre toward the right edge, which is all the geometry needs.
func _bank(r: Dictionary) -> void:
	var cap := deg_to_rad(float(r["spec"].get("bank", 0.0)))
	if cap <= 0.0:
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var flat: PackedByteArray = r["flat"]
	var step: float = r["step"]
	var closed: bool = r["closed"]
	var n := pos.size()
	for t in r["spec"].get("towers", []):
		for k in n:
			if Vector2(pos[k].x - t.x, pos[k].z - t.y).length() < TOWER_FLAT:
				flat[k] = 1
	var bank := PackedFloat32Array()
	bank.resize(n)
	for k in n:
		var a := right[k - 1] if (k > 0 or closed) else right[k]      # index -1 wraps
		var b := right[(k + 1) % n] if (k < n - 1 or closed) else right[k]
		# The right vectors turn with the heading, so their cross product gives the turn (positive: to the right).
		var turn := a.x * b.z - a.z * b.x
		bank[k] = clampf(asin(clampf(turn, -1.0, 1.0)) / (2.0 * step) * BANK_K, -cap, cap)
	for pass_i in 2:
		var soft := PackedFloat32Array()
		soft.resize(n)
		for k in n:
			var sum := 0.0
			for d in range(-BANK_SMOOTH, BANK_SMOOTH + 1):
				sum += bank[posmod(k + d, n) if closed else clampi(k + d, 0, n - 1)]
			soft[k] = sum / float(2 * BANK_SMOOTH + 1)
		bank = soft
	var stops := PackedInt32Array()
	for k in n:
		if flat[k] != 0:
			stops.append(k)
	r["flat"] = flat
	var tilt: PackedFloat32Array = r["tilt"]
	for k in n:
		var near := INF
		for f in stops:
			var gap := absi(f - k)
			near = minf(near, float(mini(gap, n - gap) if closed else gap) * step)
		tilt[k] = tan(bank[k] * smoothstep(0.0, BANK_TAPER, near))
	r["tilt"] = tilt


## Height profile of a climb: 0 to 1, straight in the middle with parabolic
## ends `b` long (as a fraction), so the grade builds up and eases off smoothly.
func _ease(u: float, b: float) -> float:
	var m := 1.0 / (1.0 - b)
	if u < b:
		return m * u * u / (2.0 * b)
	if u > 1.0 - b:
		return 1.0 - m * (1.0 - u) * (1.0 - u) / (2.0 * b)
	return m * (u - b / 2.0)


## Centripetal Catmull-Rom through the points, resampled every SAMPLE metres.
## Widths are interpolated along with the positions. Returns "pos", "width",
## "s" (distance along) and "at" (distance at each control point).
func _spline(pts: Array[Vector3], widths: Array[float], closed: bool) -> Dictionary:
	var n := pts.size()
	var dense := PackedVector3Array()
	var dense_w := PackedFloat32Array()
	var starts := PackedInt32Array()     # dense index where each control point's span begins
	var steps := 16
	for i in (n if closed else n - 1):
		var p0 := pts[posmod(i - 1, n)] if (closed or i > 0) else pts[0] * 2.0 - pts[1]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n] if (closed or i + 2 < n) else p2 * 2.0 - p1
		starts.append(dense.size())
		for k in steps:
			var t := float(k) / float(steps)
			dense.append(_centripetal(p0, p1, p2, p3, t))
			dense_w.append(lerpf(widths[i], widths[(i + 1) % n], t))
	starts.append(dense.size())
	dense.append(pts[0] if closed else pts[n - 1])
	dense_w.append(widths[0] if closed else widths[n - 1])

	var acc := PackedFloat32Array([0.0])
	for i in range(1, dense.size()):
		acc.append(acc[i - 1] + dense[i].distance_to(dense[i - 1]))
	var total := acc[acc.size() - 1]
	var at := PackedFloat32Array()
	for i in starts:
		at.append(acc[i])
	var count := maxi(2, roundi(total / SAMPLE))
	var pos := PackedVector3Array()
	var width := PackedFloat32Array()
	var dist := PackedFloat32Array()
	var j := 0
	for k in (count if closed else count + 1):
		var s := total * float(k) / float(count)
		while j < dense.size() - 2 and acc[j + 1] < s:
			j += 1
		var f := clampf((s - acc[j]) / maxf(acc[j + 1] - acc[j], 0.0001), 0.0, 1.0)
		pos.append(dense[j].lerp(dense[j + 1], f))
		width.append(lerpf(dense_w[j], dense_w[j + 1], f))
		dist.append(s)
	return {"pos": pos, "width": width, "s": dist, "at": at}


func _centripetal(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t1 := sqrt(maxf(p0.distance_to(p1), 0.0001))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.0001))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.0001))
	var u := lerpf(t1, t2, t)
	var a1 := p0.lerp(p1, u / t1)
	var a2 := p1.lerp(p2, (u - t1) / (t2 - t1))
	var a3 := p2.lerp(p3, (u - t2) / (t3 - t2))
	var b1 := a1.lerp(a2, u / t2)
	var b2 := a2.lerp(a3, (u - t1) / (t3 - t1))
	return b1.lerp(b2, (u - t1) / (t2 - t1))


## Files every stretch of deck under the grid cells it covers.
func _index(i: int) -> void:
	var r: Dictionary = routes[i]
	var pos: PackedVector3Array = r["pos"]
	var half: PackedFloat32Array = r["half"]
	for k in pos.size():
		var nk := _next(r, k)
		if nk < 0:
			continue
		var reach := maxf(half[k], half[nk]) + BARRIER_W + 2.0
		var lo := Vector2(minf(pos[k].x, pos[nk].x), minf(pos[k].z, pos[nk].z)) - Vector2(reach, reach)
		var hi := Vector2(maxf(pos[k].x, pos[nk].x), maxf(pos[k].z, pos[nk].z)) + Vector2(reach, reach)
		for cx in range(floori(lo.x / HASH), floori(hi.x / HASH) + 1):
			for cz in range(floori(lo.y / HASH), floori(hi.y / HASH) + 1):
				var cell := Vector2i(cx, cz)
				if not grid.has(cell):
					grid[cell] = []
				grid[cell].append([i, k])


## Leaves out the barrier on any side where another deck carries on at the same
## level, which is what opens a slip road onto the ring. Bit 1 is the right, 2 the left.
func _find_openings(i: int) -> void:
	var r: Dictionary = routes[i]
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var open := PackedByteArray()
	open.resize(pos.size())
	for k in pos.size():
		var bits := 0
		for b in 2:
			var s := 1.0 if b == 0 else -1.0
			var probe := pos[k] + right[k] * s * (half[k] + 0.6)
			var h := deck_height(probe, 0.0, i)
			if not is_nan(h) and absf(h - pos[k].y) < 0.6:
				bits |= 1 << b
		open[k] = bits
	r["open"] = open


## Sides with no barrier by choice (`barriers`, `gaps`), same bits as `open`. Unlike an
## open side, a bare one keeps its edge line, and its lamps stand on the ground.
func _bare(r: Dictionary) -> void:
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var bare: PackedByteArray = r["bare"]
	var bits: int = {"both": 0, "left": 1, "right": 2, "none": 3}[spec.get("barriers", "both")]
	if spec.has("banks"):
		bits = 3
	for k in pos.size():
		bare[k] = bits
		for gap in spec.get("gaps", []):
			var at: Vector2 = gap[0]
			if Vector2(pos[k].x - at.x, pos[k].z - at.y).length() < float(gap[1]):
				bare[k] = 3
	r["bare"] = bare


## Grades every "ground" route into `terrain` (terrain.gd) and marks the sections the
## ground now carries (`graded`). Runs after plan() and before the terrain is finished.
func grade(terrain) -> void:
	for r in routes:
		if r["spec"].get("ground", false):
			_grade_route(r, terrain)


func _grade_route(r: Dictionary, terrain) -> void:
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var n := pos.size()
	var fill: float = spec.get("fill", FILL)
	var graded: PackedByteArray = r["graded"]
	for k in n:
		var natural: float = terrain.natural_at(pos[k]) if terrain.covers(pos[k]) else -INF
		graded[k] = 1 if natural > w.island.SEA_Y and pos[k].y - natural <= fill else 0   # on land, not on the sea bed
	# Short runs either way would flicker between deck and ground: fold them into their neighbours.
	for value in [1, 0]:
		var k := 0
		while k < n:
			var a := k
			while k < n and graded[k] == graded[a]:
				k += 1
			if graded[a] == value and k - a < MIN_RUN and a > 0 and k < n:
				for m in range(a, k):
					graded[m] = 1 - value
	r["graded"] = graded
	var k := 0
	while k < n:
		if graded[k] == 0:
			k += 1
			continue
		var a := k
		while k < n and graded[k] == 1:
			k += 1
		_stamp_run(r, terrain, a, k - 1)


## Stamps graded sections a..b, and a few raised ones beyond, into the terrain. The ground
## lies SINK under the surface, rising to meet it where the run borders raised deck, so a
## car crosses between ground and deck without meeting a lip.
func _stamp_run(r: Dictionary, terrain, a: int, b: int) -> void:
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var half: PackedFloat32Array = r["half"]
	var n := pos.size()
	var line := PackedVector3Array()
	var widths := PackedFloat32Array()
	for k in range(maxi(0, a - EXTEND), mini(n - 1, b + EXTEND) + 1):
		var edge := INF
		if a > 0:
			edge = float(k - a)
		if b < n - 1:
			edge = minf(edge, float(b - k))
		var sink := SINK * clampf(edge / float(TAPER), 0.0, 1.0)
		line.append(pos[k] - Vector3(0.0, sink, 0.0))
		widths.append(half[k])
	var profile := PackedVector2Array([Vector2(0.0, 0.0), Vector2(BARRIER_W + MARGIN, 0.0)])
	var hide := -0.5
	if spec.has("banks"):
		var bank: Vector2 = spec["banks"]
		# Flat under the foot of the bank, then up under it, then level with the coping.
		profile = PackedVector2Array([Vector2(0.0, 0.0), Vector2(4.0, 0.0), Vector2(bank.y, bank.x - 0.4),
			Vector2(bank.y + 0.1, bank.x), Vector2(bank.y + RIM + 2.0, bank.x)])
		hide = bank.y + RIM - 0.5
	terrain.stamp(line, widths, profile, spec.get("shoulder", SHOULDER), hide)


# --- queries ------------------------------------------------------------------------

## Height of the deck surface over or under `p` that is nearest p.y, or NAN if
## no deck is there. `reach` widens the decks (negative narrows them); `skip`
## leaves one route out.
func deck_height(p: Vector3, reach := 0.0, skip := -1) -> float:
	var best := NAN
	for hit in grid.get(Vector2i(floori(p.x / HASH), floori(p.z / HASH)), []):
		var i: int = hit[0]
		if i == skip:
			continue
		var r: Dictionary = routes[i]
		var k: int = hit[1]
		var nk := _next(r, k)
		var pos: PackedVector3Array = r["pos"]
		var a := pos[k]
		var b := pos[nk]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001)
		if t < -0.2 or t > 1.2:
			continue
		t = clampf(t, 0.0, 1.0)
		var c := a.lerp(b, t)
		var side := Vector2(-ab.y, ab.x).normalized()
		var half := lerpf((r["half"] as PackedFloat32Array)[k], (r["half"] as PackedFloat32Array)[nk], t)
		var across := Vector2(p.x - c.x, p.z - c.z).dot(side)
		if absf(across) > half + reach:
			continue
		var tilt: PackedFloat32Array = r["tilt"]
		var h := c.y - across * lerpf(tilt[k], tilt[nk], t)
		if is_nan(best) or absf(h - p.y) < absf(best - p.y):
			best = h
	return best


## Where a vehicle drives: the pose `s` metres along route `r`, `across` of the way from
## the centre (-1) ... (1) to the right edge, nose along the route or against it. The
## body sits on the (banked, pitched) surface, nose +Z like the cars. Sections are evenly
## spaced, so this is a direct lookup, and it allocates nothing.
func lane_pose(r: Dictionary, s: float, across: float, forward := true) -> Transform3D:
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var tilt: PackedFloat32Array = r["tilt"]
	var half: PackedFloat32Array = r["half"]
	var n := pos.size()
	var u: float = s / float(r["step"])
	var k: int
	var nk: int
	if r["closed"]:
		k = posmod(floori(u), n)
		nk = (k + 1) % n
	else:
		k = clampi(floori(u), 0, n - 2)
		nk = k + 1
	var f := clampf(u - floorf(u), 0.0, 1.0) if r["closed"] else clampf(u - float(k), 0.0, 1.0)
	var rt := right[k].lerp(right[nk], f).normalized()
	var slope := lerpf(tilt[k], tilt[nk], f)
	var off := across * lerpf(half[k], half[nk], f)
	var tangent := (pos[nk] - pos[k]).normalized()
	var surface := Vector3(rt.x, -slope, rt.z).normalized()
	var up := surface.cross(tangent).normalized()
	var nose := tangent if forward else -tangent
	return Transform3D(Basis(up.cross(nose), up, nose), pos[k].lerp(pos[nk], f) + rt * off + Vector3(0.0, -off * slope, 0.0))


## The cross-section of route `r` nearest `p`, looking first around `hint` (the answer last
## time, for something that moves) and scanning the whole route only if that is far off.
func nearest_section(r: Dictionary, p: Vector3, hint := 0) -> int:
	var pos: PackedVector3Array = r["pos"]
	var n := pos.size()
	var best := -1
	var best_d := INF
	for d in range(-8, 9):
		var k := posmod(hint + d, n) if r["closed"] else clampi(hint + d, 0, n - 1)
		var dd := Vector2(pos[k].x - p.x, pos[k].z - p.z).length_squared()
		if dd < best_d:
			best_d = dd
			best = k
	if best_d > 400.0:
		return _nearest(r, p)
	return best


## True if `p` is on a deck: at least `inset` in from its edges and close to its surface.
func on_deck(p: Vector3, inset := 0.0) -> bool:
	var h := deck_height(p, -inset)
	return not is_nan(h) and absf(h - p.y) < 0.8


## True if a road deck runs low over (or along) the street at `p`, or it is one of the
## `keep_clear` places, so nothing should be parked there.
func blocks_street(p: Vector3) -> bool:
	for test in keep_clear:
		if test.call(p):
			return true
	var h := deck_height(Vector3(p.x, 0.0, p.z), 2.5)
	return not is_nan(h) and h < 8.0


## Where a deck lower than `below` passes over a stretch of seawall (centre
## `mid`, box `size`): the span it covers along the wall, as offsets (from, to)
## from `mid`, or (0, 0) for none. The island leaves the tall invisible wall out there.
func wall_gap(mid: Vector3, size: Vector3, below: float) -> Vector2:
	var along_x := size.x > size.z
	var length := maxf(size.x, size.z) / 2.0
	var lo := INF
	var hi := -INF
	for r in routes:
		var pos: PackedVector3Array = r["pos"]
		var right: PackedVector3Array = r["right"]
		var half: PackedFloat32Array = r["half"]
		for k in pos.size():
			var p := pos[k]
			if p.y >= below:
				continue
			var across := (p.z - mid.z) if along_x else (p.x - mid.x)
			var on := (p.x - mid.x) if along_x else (p.z - mid.z)
			if absf(across) > SAMPLE or absf(on) > length + half[k] + 2.0:
				continue
			for s in [-1.0, 1.0]:
				var e: Vector3 = p + right[k] * s * (half[k] + BARRIER_W + 0.3)
				var x := (e.x - mid.x) if along_x else (e.z - mid.z)
				lo = minf(lo, x)
				hi = maxf(hi, x)
	if lo > hi:
		return Vector2.ZERO
	return Vector2(clampf(lo, -length, length), clampf(hi, -length, length))


# --- building -----------------------------------------------------------------------

func build() -> void:
	island = w.island
	for r in routes:
		var n: int = (r["pos"] as PackedVector3Array).size()
		var ground := PackedFloat32Array()
		var graded: PackedByteArray = r["graded"]
		for p in r["pos"]:
			var under: float = w.terrain_at(p)
			ground.append(island.SEA_Y if is_nan(under) else under)
			if graded[ground.size() - 1] == 1:
				ground[ground.size() - 1] = minf(ground[ground.size() - 1], p.y) - BURY
		r["ground"] = ground
		for from in range(0, n, SEGMENT):
			_build_segment(r, from, mini(from + SEGMENT, n))
	# Lamps are all in the pool now, so each segment can take the ones nearest it.
	for seg in segments:
		island._light_materials(seg["mats"], seg["centre"], SAMPLE * SEGMENT * 0.5 + 24.0, w.MAX_LIGHTS)


func _build_segment(r: Dictionary, from: int, to: int) -> void:
	var seg := {"batches": {}, "faces": PackedVector3Array(), "body": StaticBody3D.new(), "mats": [],
		"centre": Vector3.ZERO}
	add_child(seg["body"])
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var dist: PackedFloat32Array = r["s"]
	for k in range(from, to):
		var nk := _next(r, k)
		if nk >= 0:
			_deck(seg, r, k, nk)
		var spacing: float = spec.get("pylons", 0.0)
		if spacing > 0.0 and k > 0 and floori(dist[k] / spacing) != floori(dist[k - 1] / spacing):
			_pylon(seg, r, k)
		spacing = spec.get("lamps", 0.0)
		if spacing > 0.0 and k > 0 and floori(dist[k] / spacing) != floori(dist[k - 1] / spacing):
			_lamp(seg, r, k, 1.0 if floori(dist[k] / spacing) % 2 == 0 else -1.0)
	for t in spec.get("towers", []):
		var k := _nearest(r, Vector3(t.x, 0.0, t.y))
		if k >= from and k < to:
			_tower(seg, r, k)
	seg["centre"] = pos[(from + to) / 2]
	_commit(seg)
	segments.append(seg)


func _batch(seg: Dictionary, key: String) -> SurfaceTool:
	if not seg["batches"].has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		seg["batches"][key] = st
	return seg["batches"][key]


## A triangle whose front faces `facing` (Godot's front faces wind clockwise).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(facing) > 0.0:
		var p := b
		b = c
		c = p
		var u := ub
		ub = uc
		uc = u
	else:
		n = -n
	n = n.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


## A quad a-b-c-d (in order round its edge), drawn and optionally made solid.
func _quad(seg: Dictionary, key: String, q: Array[Vector3], uv: Array[Vector2], facing: Vector3, solid := false) -> void:
	var st := _batch(seg, key)
	_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], facing)
	_tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], facing)
	if solid:
		seg["faces"].append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))


## One stretch of deck from cross-section k to nk: road surface, barriers or
## open edges, the slab's sides and underside, and the lane markings.
func _deck(seg: Dictionary, r: Dictionary, k: int, nk: int) -> void:
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var ground: PackedFloat32Array = r["ground"]
	var open: PackedByteArray = r["open"]
	if pos[k].y < ground[k] and pos[nk].y < ground[nk]:
		return                                  # the foot of a climb, still under the street
	if half[k] < 0.02 and half[nk] < 0.02:
		return                                  # the tip of a merge
	var spec: Dictionary = r["spec"]
	var ends := [k, nk]
	var s0: float = (r["s"] as PackedFloat32Array)[k]
	var s1 := s0 + pos[k].distance_to(pos[nk])
	var v := [s0 / 4.0, s1 / 4.0]
	if spec.has("banks"):
		_channel(seg, r, k, nk, v)
		return
	var graded: PackedByteArray = r["graded"]
	var carried := graded[k] == 1 and graded[nk] == 1     # the graded ground is the driving surface
	var bare: PackedByteArray = r["bare"]
	var bh: float = spec.get("barrier_h", BARRIER_H)

	# Road surface, cut into strips across so vertex lighting has points to work with.
	var across := maxi(1, ceili(maxf(half[k], half[nk]) * 2.0 / 3.0))
	for j in across:
		var u0 := -1.0 + 2.0 * float(j) / float(across)
		var u1 := -1.0 + 2.0 * float(j + 1) / float(across)
		var q: Array[Vector3] = [_at(r, k, u0 * half[k]), _at(r, k, u1 * half[k]), _at(r, nk, u1 * half[nk]), _at(r, nk, u0 * half[nk])]
		var uv: Array[Vector2] = [Vector2(u0 * half[k] / 4.0, v[0]), Vector2(u1 * half[k] / 4.0, v[0]), Vector2(u1 * half[nk] / 4.0, v[1]), Vector2(u0 * half[nk] / 4.0, v[1])]
		_quad(seg, spec.get("surface", "road"), q, uv, Vector3.UP, not carried)

	var neon := "neon%d" % int(spec.get("neon", 1))
	var outer := [0.0, 0.0]          # how far out each side's outer face is, per end (filled below)
	for b in 2:
		var s := 1.0 if b == 0 else -1.0
		var is_open := (open[k] & (1 << b)) != 0 or (open[nk] & (1 << b)) != 0
		var is_bare := (bare[k] & (1 << b)) != 0 or (bare[nk] & (1 << b)) != 0
		var raised := pos[k].y > ground[k] + 0.15 and pos[nk].y > ground[nk] + 0.15
		var barrier := not is_open and not is_bare and raised
		var tops: Array[float] = []
		var offs: Array[float] = []
		for e in ends:
			offs.append(s * (half[e] + (BARRIER_W if barrier else 0.0)))
			tops.append(pos[e].y + (bh if barrier else 0.0))
		if barrier:
			var q_in: Array[Vector3] = [_at(r, k, s * half[k]), _at(r, nk, s * half[nk]), _at(r, nk, s * half[nk], bh), _at(r, k, s * half[k], bh)]
			_quad(seg, "concrete", q_in, _wall_uv(v, 0.0, bh), -right[k] * s, true)
			var q_top: Array[Vector3] = [_at(r, k, s * half[k], bh), _at(r, nk, s * half[nk], bh), _at(r, nk, offs[1], bh), _at(r, k, offs[0], bh)]
			_quad(seg, "concrete", q_top, _wall_uv(v, 0.0, BARRIER_W), Vector3.UP, true)
			# The neon line along the top, raised a touch so it never fights the concrete.
			var mid0 := s * (half[k] + BARRIER_W / 2.0)
			var mid1 := s * (half[nk] + BARRIER_W / 2.0)
			var q_neon: Array[Vector3] = [_at(r, k, mid0 - 0.23, bh + 0.03), _at(r, nk, mid1 - 0.23, bh + 0.03), _at(r, nk, mid1 + 0.23, bh + 0.03), _at(r, k, mid0 + 0.23, bh + 0.03)]
			_quad(seg, neon, q_neon, _wall_uv(v, 0.0, 1.0), Vector3.UP)
			# A second line low on the outside face, so the edge reads from beside and below too.
			var q_edge: Array[Vector3] = [_at(r, k, offs[0] + 0.02 * s, 0.35), _at(r, nk, offs[1] + 0.02 * s, 0.35), _at(r, nk, offs[1] + 0.02 * s, 0.6), _at(r, k, offs[0] + 0.02 * s, 0.6)]
			_quad(seg, neon, q_edge, _wall_uv(v, 0.0, 1.0), right[k] * s)
		# Outer face, down to the slab's underside, or to the ground where the deck is low.
		var bottoms: Array[float] = []
		for e in ends:
			bottoms.append(ground[e] if pos[e].y - ground[e] < SKIRT else pos[e].y - SLAB)
		var rows := maxi(1, ceili((tops[0] - bottoms[0]) / 2.0))
		for row in rows:
			var f0 := float(row) / float(rows)
			var f1 := float(row + 1) / float(rows)
			var q_out: Array[Vector3] = []
			for c in [[0, f0], [1, f0], [1, f1], [0, f1]]:
				var idx: int = c[0]
				var y := lerpf(tops[idx], bottoms[idx], c[1])
				var e: int = ends[idx]
				q_out.append(_at(r, e, offs[idx], y - pos[e].y))
			var uv_out: Array[Vector2] = [Vector2(v[0], q_out[0].y / 2.0), Vector2(v[1], q_out[1].y / 2.0), Vector2(v[1], q_out[2].y / 2.0), Vector2(v[0], q_out[3].y / 2.0)]
			# A bare edge the ground carries must not be solid, or it is a lip that stops a car.
			_quad(seg, "concrete", q_out, uv_out, right[k] * s, barrier or not carried)
		outer[b] = offs

	# Underside, where the deck stands clear of the ground.
	if pos[k].y - ground[k] >= SKIRT or pos[nk].y - ground[nk] >= SKIRT:
		var o0: Array = outer[0]
		var o1: Array = outer[1]
		var q_under: Array[Vector3] = [_at(r, k, o1[0], -SLAB), _at(r, k, o0[0], -SLAB), _at(r, nk, o0[1], -SLAB), _at(r, nk, o1[1], -SLAB)]
		_quad(seg, "concrete", q_under, _wall_uv(v, 0.0, 3.0), Vector3.DOWN, true)

	_markings(seg, r, k, nk, v)


## Lane lines, dashed between lanes and solid at the edges and down the middle.
func _markings(seg: Dictionary, r: Dictionary, k: int, nk: int, v: Array) -> void:
	var half: PackedFloat32Array = r["half"]
	var open: PackedByteArray = r["open"]
	if minf(half[k], half[nk]) < 1.5:
		return
	var lanes: int = r["spec"].get("lanes", 2)
	var lines: Array = []                 # [fraction across from -1 to 1, solid]
	for j in range(1, lanes):
		var f := -1.0 + 2.0 * float(j) / float(lanes)
		lines.append([f, lanes >= 4 and j == lanes / 2])
	for b in 2:
		if (open[k] & (1 << b)) == 0 and (open[nk] & (1 << b)) == 0:
			lines.append([1.0 if b == 0 else -1.0, true])
	for line in lines:
		var f: float = line[0]
		if not line[1] and k % 3 != 0:
			continue                          # dashes: 3 m painted, 6 m clear
		var inset := 0.4 * signf(f) if absf(f) > 0.99 else 0.0
		var o0 := f * half[k] - inset
		var o1 := f * half[nk] - inset
		var q: Array[Vector3] = [_at(r, k, o0 - 0.08, 0.02), _at(r, nk, o1 - 0.08, 0.02), _at(r, nk, o1 + 0.08, 0.02), _at(r, k, o0 + 0.08, 0.02)]
		_quad(seg, "marking", q, _wall_uv(v, 0.0, 0.16), Vector3.UP)


## One stretch of a banked channel ("banks"): a flat floor, solid banks rising each side
## and a coping along their tops, with the ends of the banks closed off. The bank starts
## a little under the floor, so a car rolling across the floor (carried by the graded
## ground) meets its slope and not an edge.
func _channel(seg: Dictionary, r: Dictionary, k: int, nk: int, v: Array) -> void:
	var spec: Dictionary = r["spec"]
	var half: PackedFloat32Array = r["half"]
	var right: PackedVector3Array = r["right"]
	var graded: PackedByteArray = r["graded"]
	var carried := graded[k] == 1 and graded[nk] == 1
	var bank: Vector2 = spec["banks"]
	var floor_key: String = spec.get("surface", "concrete")
	var across := maxi(1, ceili(maxf(half[k], half[nk]) * 2.0 / 3.0))
	for j in across:
		var u0 := -1.0 + 2.0 * float(j) / float(across)
		var u1 := -1.0 + 2.0 * float(j + 1) / float(across)
		var q: Array[Vector3] = [_at(r, k, u0 * half[k]), _at(r, k, u1 * half[k]), _at(r, nk, u1 * half[nk]), _at(r, nk, u0 * half[nk])]
		var uv: Array[Vector2] = [Vector2(u0 * half[k] / 4.0, v[0]), Vector2(u1 * half[k] / 4.0, v[0]), Vector2(u1 * half[nk] / 4.0, v[1]), Vector2(u0 * half[nk] / 4.0, v[1])]
		_quad(seg, floor_key, q, uv, Vector3.UP, not carried)
	# Each side, as (out from the floor's edge, up) pairs: under the floor, up the bank in two
	# strips, along the coping, then down its outer face into the ground.
	var profile := [Vector2(-0.3, -0.15), Vector2(bank.y * 0.5, bank.x * 0.5), Vector2(bank.y, bank.x),
		Vector2(bank.y + RIM, bank.x), Vector2(bank.y + RIM, bank.x - BURY)]
	var bank_key: String = spec.get("bank", floor_key)
	var keys := [bank_key, bank_key, spec.get("rim", "concrete"), "concrete"]
	var solid := [true, true, not carried, false]
	for b in 2:
		var s := 1.0 if b == 0 else -1.0
		for m in 4:
			var a: Vector2 = profile[m]
			var c: Vector2 = profile[m + 1]
			var q: Array[Vector3] = [_at(r, k, s * (half[k] + a.x), a.y), _at(r, nk, s * (half[nk] + a.x), a.y),
				_at(r, nk, s * (half[nk] + c.x), c.y), _at(r, k, s * (half[k] + c.x), c.y)]
			var w0: float = (a - profile[0]).length() if m < 2 else a.x
			var w1: float = (c - profile[0]).length() if m < 2 else c.x
			var uv: Array[Vector2] = [Vector2(v[0], w0 / 4.0), Vector2(v[1], w0 / 4.0), Vector2(v[1], w1 / 4.0), Vector2(v[0], w1 / 4.0)]
			var facing := Vector3.UP if m < 3 else right[k] * s
			if m < 2:
				facing = (Vector3.UP * bank.y - right[k] * s * bank.x).normalized()
			_quad(seg, keys[m], q, uv, facing, solid[m])
		# The open ends of the bank, so nothing can be seen (or driven) under it.
		for e in [[k, -1], [nk, 1]]:
			var at: int = e[0]
			var is_end := (at == 0) if e[1] < 0 else (_next(r, at) < 0)
			if not is_end:
				continue
			var along := Vector3(right[at].z, 0.0, -right[at].x) * float(e[1])
			var root := _at(r, at, s * (half[at] + 0.3), -0.6)
			for m in 4:
				var a: Vector2 = profile[m]
				var c: Vector2 = profile[m + 1]
				var q: Array[Vector3] = [root, _at(r, at, s * (half[at] + a.x), a.y), _at(r, at, s * (half[at] + c.x), c.y), root]
				var uv: Array[Vector2] = [Vector2(0.3, -0.3), Vector2(a.x / 2.0, a.y / 2.0), Vector2(c.x / 2.0, c.y / 2.0), Vector2(0.3, -0.3)]
				var st := _batch(seg, "concrete")
				_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], along)
				seg["faces"].append_array(PackedVector3Array([q[0], q[1], q[2]]))


## A point on cross-section k: `off` metres to the right of centre (level distance), `up`
## above the deck's surface there, which is tilted by the bank.
func _at(r: Dictionary, k: int, off: float, up := 0.0) -> Vector3:
	var lift := up - off * (r["tilt"] as PackedFloat32Array)[k]
	return (r["pos"] as PackedVector3Array)[k] + (r["right"] as PackedVector3Array)[k] * off + Vector3(0.0, lift, 0.0)


func _wall_uv(v: Array, a: float, b: float) -> Array[Vector2]:
	return [Vector2(v[0], a / 2.0), Vector2(v[1], a / 2.0), Vector2(v[1], b / 2.0), Vector2(v[0], b / 2.0)]


## The frame of cross-section k: right, up, along.
func _frame(r: Dictionary, k: int) -> Basis:
	var x: Vector3 = (r["right"] as PackedVector3Array)[k]
	return Basis(x, Vector3.UP, Vector3(x.z, 0.0, -x.x))


## The same, tilted with the deck: x runs across the surface, y is its normal.
func _deck_frame(r: Dictionary, k: int) -> Basis:
	var x: Vector3 = (r["right"] as PackedVector3Array)[k]
	var across := Vector3(x.x, -(r["tilt"] as PackedFloat32Array)[k], x.z).normalized()
	var along := Vector3(x.z, 0.0, -x.x)
	return Basis(across, across.cross(along), along)


## A box in any orientation, its faces cut about every 2.5 m for vertex lighting.
## `size` is along the basis axes. The underside is left out unless `under`.
func _obox(seg: Dictionary, key: String, centre: Vector3, axes: Basis, size: Vector3, under := false, tile := 2.0) -> void:
	var st := _batch(seg, key)
	for a in 3:
		for sg in [-1.0, 1.0]:
			if a == 1 and sg < 0.0 and not under:
				continue
			var n: Vector3 = axes[a] * sg
			var ua := (a + 1) % 3
			var va := (a + 2) % 3
			var lu: float = size[ua]
			var lv: float = size[va]
			var nu := clampi(ceili(lu / 2.5), 1, 12)
			var nv := clampi(ceili(lv / 2.5), 1, 12)
			var face: Vector3 = centre + n * size[a] / 2.0
			for i in nu:
				for j in nv:
					var q: Array[Vector3] = []
					var uv: Array[Vector2] = []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var fu := float(c[0]) / float(nu)
						var fv := float(c[1]) / float(nv)
						q.append(face + axes[ua] * (fu - 0.5) * lu + axes[va] * (fv - 0.5) * lv)
						uv.append(Vector2(fu * lu / tile, fv * lv / tile) if tile > 0.0 else Vector2(fu, fv))
					_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], n)
					_tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], n)


## A thin box from a to b, for cables and arms.
func _beam(seg: Dictionary, key: String, a: Vector3, b: Vector3, thick: float) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.UP).normalized()
	_obox(seg, key, (a + b) / 2.0, Basis(x, x.cross(z), z), Vector3(thick, thick, a.distance_to(b)), true, 0.0)


func _solid_box(seg: Dictionary, centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	seg["body"].add_child(cs)


## A column from the sea bed (or street) to a crosshead under the deck.
func _pylon(seg: Dictionary, r: Dictionary, k: int) -> void:
	var p: Vector3 = (r["pos"] as PackedVector3Array)[k]
	var ground: float = (r["ground"] as PackedFloat32Array)[k]
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var under := p.y - SLAB
	if under - ground < SKIRT - SLAB or half < 1.5:
		return
	var axes := _frame(r, k)
	var cap := 0.9
	var low := ground - 0.6
	var tall := under - cap - low
	var size := Vector3(1.8 if half > 4.5 else 1.2, tall, 1.2)
	_obox(seg, "concrete", Vector3(p.x, low + tall / 2.0, p.z), axes, size)
	_solid_box(seg, Vector3(p.x, low + tall / 2.0, p.z), axes, size)
	_obox(seg, "concrete", Vector3(p.x, under - cap / 2.0, p.z), _deck_frame(r, k), Vector3(2.0 * half, cap, 1.6), true)


## A street lamp standing on the barrier on side `s`, leaning out over the road.
func _lamp(seg: Dictionary, r: Dictionary, k: int, s: float) -> void:
	var open: PackedByteArray = r["open"]
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var ground: float = (r["ground"] as PackedFloat32Array)[k]
	var p: Vector3 = (r["pos"] as PackedVector3Array)[k]
	if (open[k] & (1 << (0 if s > 0.0 else 1))) != 0 or half < 2.0 or p.y < ground + 1.0:
		return
	var axes := _deck_frame(r, k)       # the pole stands square to the tilted deck
	var right: Vector3 = axes.x * s
	var foot := _at(r, k, s * (half + BARRIER_W / 2.0), r["spec"].get("barrier_h", BARRIER_H))
	var bare := ((r["bare"] as PackedByteArray)[k] & (1 << (0 if s > 0.0 else 1))) != 0
	if r["spec"].has("banks"):
		var bank: Vector2 = r["spec"]["banks"]
		foot = _at(r, k, s * (half + bank.y + RIM / 2.0), bank.x)    # on the coping
	elif bare:
		if (r["graded"] as PackedByteArray)[k] == 0:
			return                          # nothing to stand on beside a bare raised deck
		foot = _at(r, k, s * (half + 1.2))  # on the ground beside the road
	var cool: bool = r["spec"].get("light", "warm") == "cool"
	var top := foot + axes.y * (LAMP_UP - 0.05)
	_obox(seg, "metal", foot + axes.y * LAMP_UP / 2.0, axes, Vector3(0.18, LAMP_UP, 0.18))
	_beam(seg, "metal", top, top - right * 1.9, 0.12)
	_obox(seg, "lamp_cool" if cool else "lamp", foot - right * 1.7 + axes.y * (LAMP_UP - 0.18), axes, Vector3(0.5, 0.14, 0.7), true, 0.0)
	island._light(foot - right * 2.2 + axes.y * (LAMP_UP - 0.9), Color(0.6, 0.9, 1.0) if cool else Color(1.0, 0.78, 0.5), 1.0)


## A tower straddling the deck with cable stays fanning down to both barriers.
func _tower(seg: Dictionary, r: Dictionary, k: int) -> void:
	var pos: PackedVector3Array = r["pos"]
	var p := pos[k]
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var ground: float = (r["ground"] as PackedFloat32Array)[k]
	var axes := _frame(r, k)
	var neon: Color = w.NEON[int(r["spec"].get("neon", 1))]
	var key := "neon%d" % int(r["spec"].get("neon", 1))
	var leg_off := half + BARRIER_W + 1.6
	var top := p.y + 30.0
	var low := ground - 0.6
	for s in [-1.0, 1.0]:
		var leg: Vector3 = Vector3(p.x, (low + top) / 2.0, p.z) + axes.x * s * leg_off
		var size := Vector3(2.0, top - low, 2.4)
		_obox(seg, "concrete", leg, axes, size)
		_solid_box(seg, leg, axes, size)
		_obox(seg, key, leg - axes.x * s * 1.02, axes, Vector3(0.12, top - low - 4.0, 0.3), false, 0.0)
		_obox(seg, "beacon", Vector3(leg.x, top + 0.4, leg.z), axes, Vector3(0.7, 0.7, 0.7), false, 0.0)
		island._light(p + axes.x * s * (half - 1.0) + Vector3(0.0, 4.0, 0.0), neon, 1.2)
		# Stays: from high on the leg down to the barrier, four each way.
		var anchor: Vector3 = Vector3(p.x, top - 3.0, p.z) + axes.x * s * (leg_off - 0.6)
		for m in [4, 8, 12, 16]:
			for d in [-1, 1]:
				var e := posmod(k + d * m, pos.size())
				_beam(seg, key, anchor, _at(r, e, s * (half + BARRIER_W / 2.0), BARRIER_H + 0.1), 0.12)
	_obox(seg, "concrete", Vector3(p.x, top - 1.0, p.z), axes, Vector3(2.0 * leg_off + 2.0, 1.6, 1.8), true)
	_obox(seg, key, Vector3(p.x, top - 1.9, p.z), axes, Vector3(2.0 * leg_off - 2.0, 0.14, 0.3), true, 0.0)


func _commit(seg: Dictionary) -> void:
	for key in seg["batches"]:
		var d: Dictionary = island.defs[key]
		var m := ShaderMaterial.new()
		m.shader = w.SHADER
		m.set_shader_parameter("albedo_tex", d["tex"])
		m.set_shader_parameter("tint", d["tint"])
		m.set_shader_parameter("emission", d["emission"])
		m.set_shader_parameter("fog_color", w.FOG)
		var mi := MeshInstance3D.new()
		mi.mesh = seg["batches"][key].commit()
		mi.material_override = m
		add_child(mi)
		seg["mats"].append(m)
	var faces: PackedVector3Array = seg["faces"]
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.shape = shape
		seg["body"].add_child(cs)
	seg.erase("batches")
	seg.erase("faces")
