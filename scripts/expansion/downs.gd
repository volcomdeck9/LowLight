extends Node3D
## The Downs (piece 3 of the world expansion, 2 Dec 2026): rolling chalk downland behind Southshore, between the
## town's back edge (plan.SS_BACK, z 925) and the south sea, x 118..879. One road through it, the DOWNS ROAD, built
## for driving: it leaves the town at the west gate (300, 925), climbs south in a long right-hand sweep, turns
## round the west end in a tight left-hander (the drift corner) and runs east along the ridge above the sea cliffs
## in fast rolling bends, crosses the COMBE (a dry valley down to a shingle cove) on a viaduct, sweeps round the
## east end and drops north into the town at the east gate (690, 925), where the south arterial comes down.
## A gravel track climbs from the ridge to the LOOKOUT on the summit (a round pad to turn on, a deliberate dead
## end), and the HALFWAY HOUSE, a roadhouse with a fuel canopy, stands on its own forecourt on the climb.
##
## Ground: a terrain.gd heightfield (`terrain`) over plan.DOWNS_ORIGIN / DOWNS_SIZE. The natural ground (`hills`)
## rises from 0 at the town's edge to rolling downs of 15-38 m, with the summit, the combe, and the coast (`coast_s`,
## `coast_w`, `coast_e`) cutting it off: chalk cliffs on the south face, steep shingle banks east and west. The road
## is a roads.gd "ground" route with `terrain` "downs" (`road()`, listed by south_routes.gd), graded into the
## terrain by `roads.grade(terrain, "downs")`; its heights come from the hills along its line, held to GRADE. Near
## the road the ground eases to the road's level over BLEND metres (`_natural`), so it lies on the land instead of
## in deep cuttings; over the combe it does not, and the road stands on a viaduct there (roads.gd raises any stretch
## more than `fill` over the ground). Rows of the grid under the town (z <= SS_BACK) are flat at 0 and hidden.
## Buildings and roadside things: downs_props.gd. Own RNG (SEED); per-structure RNGs from position.
## Queries (outlands.gd): land_at, deck_at (NAN), covers, safe_at, summon_spot, map_shapes, map_bounds, map_marks.
## `LOWLIGHT_DOWNS_STATS=1` prints build time and counts.

const Plan := preload("res://scripts/expansion/plan.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Tex := preload("res://scripts/textures.gd")
const STex := preload("res://scripts/expansion/southshore_tex.gd")
const DProps := preload("res://scripts/expansion/downs_props.gd")
const Hd := preload("res://scripts/textures_hd.gd")

const SEED := 61873
const CELL := 4.0
const DEPTH := -7.0
const AREA := 120.0
const FAR := 0
const MID := 1
const NEAR := 2
const RANGE := [0.0, 700.0, 380.0]
const AMBIENT := Vector3(0.46, 0.42, 0.54)    # open land with few lamps: a touch brighter than the town
const ROAD := "downs road"
const ROAD_W := 12.0         # two lanes of 3.6 m, a double centre line, 2.2 m verges inside the edge lines
const GRADE := 0.08          # the road's steepest grade (plan.MAX_GRADE is 0.10)
const SMOOTH := 40          # smoothing passes over the road's heights (`road`): crests and dips rounded
const SMOOTH_KEEP := 80.0    # not within this of the combe's line on the ridge
const LEVEL := 3             # control points held at street level at each end (about 33 m)
const CLIFF_NEAR := 34.0     # the road keeps its barriers where the coast is nearer its centreline than this
const BLEND := 34.0          # the ground eases from the road's level back to the hills over this
const FLAT := 6.0            # and stays at the road's level this far past its edge first
const NEAR_R := 56.0         # road_near looks this far (the road's lookup grid is filled out to it)
const BACK_X := Vector2(118.0, 879.0)    # the town's back edge runs between these x at z = SS_BACK
const SUMMIT := Vector2(505.0, 1012.0)   # the lookout pad's middle
const PAD_R := 18.0
const COMBE_X := 612.0       # the combe's floor runs south along about this line
const TRACK_FROM := Vector2(486.0, 1100.0)   # where the lookout track leaves the road (nearest section)
const HOUSE_AT := Vector2(300.0, 992.0)      # the roadhouse's forecourt is beside the road nearest here, east side
const FORECOURT := 17.0      # its radius

## Fields (round 2): the farmland is cut into fields on a lattice turned FIELD_ROT from the world's axes: rows
## FIELD_ROW apart in v (jittered per row by hash), each row cut into fields FIELD_COL long in u. `field_rows`,
## `field_cols(row)` and `field_kind(row, col)` are static (hashes of FIELD_SEED), so the ground's materials
## (`_split`) and the hedges, walls and bales (downs_props.gd) agree. No random numbers.
const FIELD_ROT := 0.21
const FIELD_ROW := Vector2(44.0, 62.0)
const FIELD_COL := Vector2(64.0, 118.0)
const FIELD_SEED := 7411
const FIELD_KEYS := ["dn_pasture", "dn_plough", "dn_crop", "dn_stubble"]
const FIELD_WEIGHTS := [38, 20, 22, 20]      # of 100: pasture, ploughed, crop rows, stubble
const WORN := 2.6            # a yard's worn rim: this far past its gravel
const FARM_VERGE := 7.3      # farmland starts this far past the road's edge (the roadside walls stand at VERGE 7)
const YARD_KEYS := ["dn_gravel", "dn_yard", "dn_dirt"]

static var _rows := PackedFloat32Array()
static var _cols := {}


static func field_uv(p: Vector2) -> Vector2:
	var c := cos(FIELD_ROT)
	var s := sin(FIELD_ROT)
	return Vector2(p.x * c + p.y * s, -p.x * s + p.y * c)


static func field_xz(q: Vector2) -> Vector2:
	var c := cos(FIELD_ROT)
	var s := sin(FIELD_ROT)
	return Vector2(q.x * c - q.y * s, q.x * s + q.y * c)


## The rows' edges in v, ascending (the first is north of all the land, the last south of it).
static func field_rows() -> PackedFloat32Array:
	if _rows.is_empty():
		var v := 690.0
		var k := 0
		while v < 1120.0:
			_rows.append(v)
			v += lerpf(FIELD_ROW.x, FIELD_ROW.y, float(absi(hash(Vector2i(k, FIELD_SEED))) % 1000) / 999.0)
			k += 1
		_rows.append(v)
	return _rows


## Row `row`'s field edges in u, ascending.
static func field_cols(row: int) -> PackedFloat32Array:
	if not _cols.has(row):
		var out := PackedFloat32Array()
		var u := 250.0 + float(absi(hash(Vector3i(row, 1, FIELD_SEED))) % 60)
		var k := 0
		while u < 1140.0:
			out.append(u)
			u += lerpf(FIELD_COL.x, FIELD_COL.y, float(absi(hash(Vector3i(row, k + 2, FIELD_SEED))) % 1000) / 999.0)
			k += 1
		out.append(u)
		_cols[row] = out
	return _cols[row]


## What grows in a field: an index into FIELD_KEYS.
static func field_kind(row: int, col: int) -> int:
	var h := absi(hash(Vector3i(row, col, FIELD_SEED + 5))) % 100
	for i in FIELD_WEIGHTS.size():
		h -= FIELD_WEIGHTS[i]
		if h < 0:
			return i
	return 0


## [row, column] of the field over p.
static func field_at(p: Vector2) -> Vector2i:
	var q := field_uv(p)
	var rows := field_rows()
	var r := 0
	while r < rows.size() - 2 and rows[r + 1] <= q.y:
		r += 1
	var cols := field_cols(r)
	var c := 0
	while c < cols.size() - 2 and cols[c + 1] <= q.x:
		c += 1
	return Vector2i(r, c)


## The road's line, from the west gate round to the east gate, as lines and arcs (`plan_points`): south out of
## the gate, a 120 m right-hand sweep, the west hairpin (left, WEST_R), the ridge (RIDGE: gentle bends through
## these points, the combe crossed at about x 612), the east hairpin (left, EAST_R), west along z 1016 and a 70 m
## right-hander down into the east gate. Heights are worked out in `road()`.
const WEST_R := 34.0
const EAST_R := 36.0
const RIDGE := [Vector2(333, 1102), Vector2(400, 1095), Vector2(470, 1102), Vector2(540, 1099), Vector2(612, 1086),
	Vector2(680, 1086), Vector2(742, 1092)]
const ARC_STEP := 9.0        # metres between control points on an arc

static var _plan: Array = []

var w
var island
var rng := RandomNumberGenerator.new()
var terrain: Node3D
var road_r: Dictionary = {}
var road_hash := {}          # Vector2i (16 m) -> [section index]
var batches := {}
var parts: Array = []
var counts := {}
var props
var stats := {}
var lookout := Vector3.ZERO  # the pad's middle, on the ground
var forecourt := Vector3.ZERO
var track_line := PackedVector3Array()
var drop_names: Array = []
var rotors: Array = []       # [Node3D, speed]: the wind turbines' rotors turn
var pads: Array = []         # [Vector2 centre, radius, ground key]: the levelled yards (gravel, concrete, dirt)
var sites := {}              # downs_props.gd SITES id -> the levelled yard's middle on the ground (only those stamped)
var _f_farm := PackedFloat32Array()      # per terrain vertex, for `_split`: > 0 farmland (metres inside its edge),
var _f_yard := PackedFloat32Array()      # > 0 on a yard or the track (metres inside), its worn rim down to -WORN,
var _f_chalk := PackedFloat32Array()     # > 0 where the coast cuts the ground (cliffs and banks),
var _f_shingle := PackedFloat32Array()   # > 0 on the low flat ground the sea holds down
var _yard_key := PackedByteArray()       # index into YARD_KEYS of the nearest yard
var _field_id := PackedInt32Array()      # row * 1000 + column of the field over each vertex (the fast path in `_split`)


# --- the land (static: the road's heights are worked out from it before any world exists) -------------

static func coast_s(x: float) -> float:
	return 1131.0 + 8.0 * sin(x * 0.021 + 1.0) + 5.0 * sin(x * 0.057 + 2.0)


static func coast_w(z: float) -> float:
	var d := z - Plan.SS_BACK
	return BACK_X.x + 6.0 * sin(d * 0.05) + d * 0.09


static func coast_e(z: float) -> float:
	var d := z - Plan.SS_BACK
	return BACK_X.y - 5.0 * sin(d * 0.043) - d * 0.1


## How high the coast lets the ground be: chalk cliffs on the south (steeper), chalk banks east and west.
static func coast_limit(p: Vector2) -> float:
	var south := (coast_s(p.x) - p.y) * 1.9 - 1.0
	var west := (p.x - coast_w(p.y)) * 1.1 - 1.0
	var east := (coast_e(p.y) - p.x) * 1.1 - 1.0
	return minf(south, minf(west, east))


## The downs before the coast: 0 at the town's edge rising over 125 m, rolling (sums of sines, no noise, so the
## road's static profile and the ground agree), the summit, and (with `combe`) the dry valley.
static func hills(p: Vector2, combe := true) -> float:
	var x := p.x
	var z := p.y
	var rise := smoothstep(Plan.SS_BACK, 1050.0, z) * (0.55 + 0.45 * smoothstep(1000.0, 1080.0, z))
	var h := 17.0 + 8.0 * sin(x * 0.0125 + 0.4) * cos(z * 0.021 - 0.3) + 5.0 * sin(x * 0.031 + z * 0.012) \
		+ 2.2 * sin(x * 0.071 - z * 0.053) + 1.0 * sin(x * 0.13 + z * 0.11) + 0.45 * sin(x * 0.31 - z * 0.27)
	var land := maxf(h * rise, 0.0)
	land += 20.0 * exp(-p.distance_squared_to(SUMMIT) / (2.0 * 60.0 * 60.0)) * smoothstep(Plan.SS_BACK, 1000.0, z)
	if combe:
		var dc := absf(x - (COMBE_X + 12.0 * sin(z * 0.04)))
		var floor_y := maxf(1.5, (1120.0 - z) * 0.06)
		land = lerpf(land, minf(land, floor_y + dc * 0.25), combe_mask(p))
	return land


## 1 on the combe's floor, easing to 0 up its sides and at its head.
static func combe_mask(p: Vector2) -> float:
	var dc := absf(p.x - (COMBE_X + 12.0 * sin(p.y * 0.04)))
	return smoothstep(0.0, 1.0, (p.y - 1010.0) / 40.0) * (1.0 - smoothstep(10.0, 46.0, dc))


static func raw_height(p: Vector2, combe := true) -> float:
	return maxf(minf(hills(p, combe), coast_limit(p)), DEPTH)


## The DOWNS ROAD for roads.gd (south_routes.gd lists it): a "ground" route graded into this district's terrain.
## Each control point takes the hills' height there (the combe left out: the road bridges it), then forward and
## backward passes hold every stretch between control points to GRADE; the first and last LEVEL points are at
## street level (y 0), so the road meets the gate streets flush and level.
static func plan_points() -> Array:
	if not _plan.is_empty():
		return _plan
	var out: Array = [Vector2(300, 925), Vector2(300, 941), Vector2(300, 958)]
	_arc_to(out, Vector2(180, 958), 120.0, 0.0, 45.0)                  # right-hand sweep, heading south to south-west
	var p: Vector2 = out[out.size() - 1] + Vector2.from_angle(deg_to_rad(135.0)) * 15.0
	out.append(p)
	var c := p + Vector2(sin(deg_to_rad(135.0)), -cos(deg_to_rad(135.0))) * WEST_R   # the west hairpin, to the left
	var a0 := rad_to_deg((p - c).angle())
	_arc_to(out, c, WEST_R, a0, a0 - 145.0)
	out.append_array(RIDGE)
	_arc_to(out, Vector2(800, 1088 - EAST_R), EAST_R, 90.0, -90.0, true)  # the east hairpin: east, north, west
	out.append(Vector2(780, 1016))
	_arc_to(out, Vector2(760, 1016 - 70.0), 70.0, 90.0, 180.0, true)     # right, west to north
	out.append(Vector2(690, 935))
	out.append(Vector2(690, 925))
	_plan = out
	return out


## The west hairpin's centre (as `plan_points` lays it out).
static func west_hairpin() -> Vector2:
	var p := Vector2(180, 958) + Vector2.from_angle(deg_to_rad(45.0)) * 120.0 + Vector2.from_angle(deg_to_rad(135.0)) * 15.0
	return p + Vector2(sin(deg_to_rad(135.0)), -cos(deg_to_rad(135.0))) * WEST_R


## Points round a circle (centre c, radius r) from angle a0 to a1 degrees (0 is +x, 90 is +z) every ARC_STEP
## metres; the first point is left out (it is already the last one in `out`) unless `with_first`.
static func _arc_to(out: Array, c: Vector2, r: float, a0: float, a1: float, with_first := false) -> void:
	var n := maxi(2, ceili(deg_to_rad(absf(a1 - a0)) * r / ARC_STEP))
	for i in range(0 if with_first else 1, n + 1):
		out.append(c + Vector2.from_angle(deg_to_rad(lerpf(a0, a1, float(i) / float(n)))) * r)


static func road() -> Dictionary:
	var PLAN := plan_points()
	var n := PLAN.size()
	var s := PackedFloat32Array([0.0])
	for i in range(1, n):
		s.append(s[i - 1] + (PLAN[i] as Vector2).distance_to(PLAN[i - 1]))
	var y := PackedFloat32Array()
	for i in n:
		y.append(0.0 if i < LEVEL or i > n - 1 - LEVEL else raw_height(PLAN[i], false))
	for it in 30:
		for i in range(LEVEL, n - LEVEL):
			var g := GRADE * (s[i] - s[i - 1])
			y[i] = clampf(y[i], y[i - 1] - g, y[i - 1] + g)
		for i in range(n - 1 - LEVEL, LEVEL - 1, -1):
			var g := GRADE * (s[i + 1] - s[i])
			y[i] = clampf(y[i], y[i + 1] - g, y[i + 1] + g)
	# Round the crests and dips the passes leave (a peak where both sides are held to GRADE threw a car off the east
	# hairpin's top at 39 m/s): SMOOTH passes of a three-point average by distance, then the grade passes once more.
	for it in SMOOTH:
		var z := y.duplicate()
		for i in range(LEVEL, n - LEVEL):
			var q: Vector2 = PLAN[i]
			if absf(q.x - COMBE_X) < SMOOTH_KEEP and q.y > 1060.0:
				continue                         # the viaduct over the combe and its approaches keep round 1's heights
			var a := s[i] - s[i - 1]
			var b := s[i + 1] - s[i]
			z[i] = 0.5 * y[i] + 0.5 * (y[i - 1] * b + y[i + 1] * a) / (a + b)
		y = z
	for i in range(LEVEL, n - LEVEL):
		y[i] = clampf(y[i], y[i - 1] - GRADE * (s[i] - s[i - 1]), y[i - 1] + GRADE * (s[i] - s[i - 1]))
	for i in range(n - 1 - LEVEL, LEVEL - 1, -1):
		y[i] = clampf(y[i], y[i + 1] - GRADE * (s[i + 1] - s[i]), y[i + 1] + GRADE * (s[i + 1] - s[i]))
	var pts: Array = []
	for i in n:
		pts.append(Vector3((PLAN[i] as Vector2).x, y[i], (PLAN[i] as Vector2).y))
	# Barriers only where the road runs near the cliff tops or over the combe: elsewhere the verges are open grass.
	var gaps: Array = [[TRACK_FROM, 14.0]]
	for i in n - 1:
		var a: Vector2 = PLAN[i]
		var b: Vector2 = PLAN[i + 1]
		var m := ceili(a.distance_to(b) / 8.0)
		for j in m:
			var q := a.lerp(b, float(j) / float(m))
			var coast := minf(coast_s(q.x) - q.y, minf(q.x - coast_w(q.y), coast_e(q.y) - q.x))
			if coast > CLIFF_NEAR and combe_mask(q) < 0.02:
				gaps.append([q, 10.0])
	return {
		"name": ROAD, "width": ROAD_W, "lanes": 2, "lane_w": 3.75, "median": 0.5, "ground": true, "terrain": "downs",
		"fill": 3.0, "grade": true, "vcurve": 40.0, "pylons": 24.0, "lamps": 30.0, "light": "warm", "neon": 1,
		"barrier_h": 0.9, "shoulder": 10.0, "open_ends": true, "gaps": gaps, "points": pts,
	}


# --- planning --------------------------------------------------------------------------------------

func plan(world) -> void:
	w = world
	rng.seed = SEED
	road_r = w.roads.route(ROAD)
	_hash_road()
	terrain = Terrain.new()
	add_child(terrain)
	terrain.setup(Plan.DOWNS_ORIGIN, Plan.DOWNS_SIZE, CELL, _natural)
	w.roads.grade(terrain, "downs")
	_grade_places()
	terrain.finish()
	_flatten_town_side()


func _hash_road() -> void:
	if road_r.is_empty():
		return
	var pos: PackedVector3Array = road_r["pos"]
	var r := ceili(NEAR_R / 16.0)
	for k in pos.size():
		var c := Vector2i(floori(pos[k].x / 16.0), floori(pos[k].z / 16.0))
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				var id := c + Vector2i(i, j)
				if not road_hash.has(id):
					road_hash[id] = PackedInt32Array()
				road_hash[id].append(k)


## [distance from the centreline (plan), road height, half width, section] of the nearest road section within
## `reach` (NEAR_R at most) of p, or [] if none.
func road_near(p: Vector2, reach := NEAR_R) -> Array:
	if road_r.is_empty():
		return []
	var pos: PackedVector3Array = road_r["pos"]
	var best := -1
	var bd := INF
	for k in road_hash.get(Vector2i(floori(p.x / 16.0), floori(p.y / 16.0)), PackedInt32Array()):
		var d := Vector2(pos[k].x - p.x, pos[k].z - p.y).length_squared()
		if d < bd:
			bd = d
			best = k
	if best < 0 or sqrt(bd) > reach:
		return []
	# Refine against the two segments either side of the nearest section.
	var dist := sqrt(bd)
	var hy := pos[best].y
	for nb in [best - 1, best + 1]:
		if nb < 0 or nb >= pos.size():
			continue
		var a := Vector2(pos[best].x, pos[best].z)
		var b := Vector2(pos[nb].x, pos[nb].z)
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(q)
		if d < dist:
			dist = d
			hy = lerpf(pos[best].y, pos[nb].y, a.distance_to(q) / maxf(a.distance_to(b), 0.001))
	return [dist, hy, (road_r["half"] as PackedFloat32Array)[best], best]


## The ground the terrain starts from: the hills cut by the coast, eased to the road's level near it (cut or
## filled: the road lies on the land everywhere but over the combe, which it bridges). Under the town: flat at 0 (sea outside it).
func _natural(p: Vector2) -> float:
	if p.y <= Plan.SS_BACK + 0.01:
		return 0.0 if p.x >= BACK_X.x - 4.0 and p.x <= BACK_X.y + 4.0 else DEPTH
	return maxf(minf(_inland(p), coast_limit(p)), DEPTH)


## The same before the coast cuts it (where this stands over `coast_limit`, the ground is a cliff or a bank: chalk).
func _inland(p: Vector2) -> float:
	var land := hills(p, true)
	var near := road_near(p)
	if not near.is_empty():
		var out: float = near[0] - near[2]
		var wgt := 1.0 - smoothstep(FLAT, FLAT + BLEND, out)
		var target: float = near[1] - 0.1
		wgt *= 1.0 - smoothstep(0.05, 0.35, combe_mask(p))
		land = lerpf(land, target, wgt)
		if out < FLAT + 4.0:
			land = minf(land, target)        # never above the road beside it (nor under its deck)
	return land


## The lookout track and pad, the roadhouse forecourt, and a flat for each cottage (downs_props.gd `cottage_spots`).
func _grade_places() -> void:
	if road_r.is_empty():
		return
	var pos: PackedVector3Array = road_r["pos"]
	var right: PackedVector3Array = road_r["right"]
	var half: PackedFloat32Array = road_r["half"]
	var sink: float = w.roads.SINK
	# The lookout: a gravel track from the road's north edge up to a round pad on the summit, at 9% at most.
	var k: int = w.roads.nearest_section(road_r, Vector3(TRACK_FROM.x, 0.0, TRACK_FROM.y))
	var side := -1.0 if right[k].z > 0.0 else 1.0           # the north side
	var start := pos[k] + right[k] * side * (half[k] - 1.0) - Vector3(0.0, sink, 0.0)
	var mid := Vector2(497.0, 1062.0)
	var plan_pts := [Vector2(start.x, start.z), Vector2(start.x, start.z).lerp(mid, 0.35), mid, SUMMIT + Vector2(0.0, PAD_R - 2.0)]
	var length := 0.0
	for i in range(1, plan_pts.size()):
		length += (plan_pts[i] as Vector2).distance_to(plan_pts[i - 1])
	var top := minf(hills(SUMMIT, false), start.y + 0.09 * length)
	lookout = Vector3(SUMMIT.x, top, SUMMIT.y)
	var acc := 0.0
	var half_w := PackedFloat32Array()
	for i in plan_pts.size():
		if i > 0:
			acc += (plan_pts[i] as Vector2).distance_to(plan_pts[i - 1])
		track_line.append(Vector3(plan_pts[i].x, lerpf(start.y, top, acc / length), plan_pts[i].y))
		half_w.append(3.5)
	var flat := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.0)])
	terrain.stamp(track_line, half_w, flat, 9.0, -100.0, true)
	_pad(lookout, PAD_R, 10.0)
	pads.append([SUMMIT, PAD_R, "dn_gravel"])
	# The roadhouse forecourt: a round pad at the road's level beside its east edge, its rim a metre off it (a pad
	# laid over the sloping road would pull the road's own ground out of true).
	var kh: int = w.roads.nearest_section(road_r, Vector3(HOUSE_AT.x, 0.0, HOUSE_AT.y))
	var east := 1.0 if right[kh].x > 0.0 else -1.0
	forecourt = pos[kh] + right[kh] * east * (half[kh] + FORECOURT + 1.0) - Vector3(0.0, sink, 0.0)
	_pad(forecourt, FORECOURT, 9.0)
	pads.append([Vector2(forecourt.x, forecourt.z), FORECOURT, "dn_yard"])
	for c in DProps.cottage_spots(self):
		_pad(c[0], c[1], 6.0)
		pads.append([Vector2((c[0] as Vector3).x, (c[0] as Vector3).z), float(c[1]) - 1.5, "dn_gravel"])
	_pad(farm_pos(), DProps.FARM_R, 10.0)
	pads.append([DProps.FARM, DProps.FARM_R, "dn_dirt"])
	# The round-2 places (downs_props.gd SITES): a small levelled yard each, where the site is clear of the road.
	for id: String in DProps.SITES:
		var site: Array = DProps.SITES[id]
		var at: Vector2 = site[0]
		var near := road_near(at)
		if float(site[1]) <= 0.0 or (not near.is_empty() and float(near[0]) - float(near[2]) < float(site[1]) + 9.0):
			continue
		_pad(Vector3(at.x, hills(at) - 0.2, at.y), float(site[1]), 7.0)
		pads.append([at, float(site[1]), site[2]])
		sites[id] = Vector3(at.x, hills(at) - 0.2, at.y)


## The farmyard's middle on the ground (its pad is cut to the hills' height there).
func farm_pos() -> Vector3:
	return Vector3(DProps.FARM.x, hills(DProps.FARM) - 0.3, DProps.FARM.y)


func _pad(centre: Vector3, radius: float, shoulder: float) -> void:
	terrain.stamp(PackedVector3Array([centre]), PackedFloat32Array([radius]),
		PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0)]), shoulder, -100.0, true)


## Under the town (z <= SS_BACK) the grid is flat at 0 and not drawn: the town's own ground lies there, and its
## collision stops a metre short of the edge, so ours carries a car across.
func _flatten_town_side() -> void:
	var nx: int = terrain.nx
	var nz: int = terrain.nz
	for j in nz + 1:
		var z: float = Plan.DOWNS_ORIGIN.z + j * CELL
		if z > Plan.SS_BACK + 0.01:
			break
		for i in nx + 1:
			var x: float = Plan.DOWNS_ORIGIN.x + i * CELL
			var v: int = j * (nx + 1) + i
			if x >= BACK_X.x - 4.0 and x <= BACK_X.y + 4.0:
				terrain.h[v] = 0.0
				terrain.hidden[v] = 1


# --- queries (outlands.gd) ---------------------------------------------------------------------------

func covers(p: Vector3) -> bool:
	return terrain != null and p.z > Plan.SS_BACK and terrain.covers(p)


func land_at(p: Vector3) -> float:
	if not covers(p):
		return NAN
	var y: float = terrain.height_at(p)
	return y if y > w.island.SEA_Y else NAN


func deck_at(_p: Vector3) -> float:
	return NAN


func safe_at(p: Vector3) -> bool:
	var y := land_at(p)
	if is_nan(y):
		return false
	return absf(p.y - y) < 1.2 and terrain.slope_at(p) < 0.35


## Where a summoned vehicle goes: a lane of the Downs road a few metres ahead, clear of other vehicles.
func summon_spot(at: Vector3, facing: Vector3, car) -> Array:
	if road_r.is_empty():
		return []
	var k: int = w.roads.nearest_section(road_r, at)
	var pos: PackedVector3Array = road_r["pos"]
	if Vector2(pos[k].x - at.x, pos[k].z - at.z).length() > 220.0:
		return []
	var forward := (pos[mini(k + 1, pos.size() - 1)] - pos[maxi(k - 1, 0)]).dot(facing) >= 0.0
	var step: float = road_r["step"]
	for slide in [3, 5, -3, 7, -5, 9, -7, 12, -10]:
		var s := (float(k) + float(slide) * (1.0 if forward else -1.0)) * step
		if s < 0.0 or s > float(road_r["length"]):
			continue
		var pose: Transform3D = w.roads.lane_pose(road_r, s, 0.5 if forward else -0.5, forward)
		var clear := Vector2(pose.origin.x - at.x, pose.origin.z - at.z).length() > 3.0
		for other in w.cars:
			if other != car and other.global_position.distance_to(pose.origin) < 4.5:
				clear = false
		if clear and covers(pose.origin):
			return [pose.origin, pose.basis.z]
	return []


func map_shapes() -> Dictionary:
	var land := PackedVector2Array()
	for i in 21:
		land.append(Vector2(lerpf(BACK_X.y, BACK_X.x, float(i) / 20.0), Plan.SS_BACK))
	for i in range(1, 21):
		var z := lerpf(Plan.SS_BACK, coast_s(coast_w(1100.0)) - 4.0, float(i) / 20.0)
		land.append(Vector2(coast_w(z), z))
	for i in 41:
		var x := lerpf(coast_w(1120.0) + 4.0, coast_e(1120.0) - 4.0, float(i) / 40.0)
		land.append(Vector2(x, coast_s(x)))
	for i in range(19, 0, -1):
		var z := lerpf(Plan.SS_BACK, coast_s(coast_e(1100.0)) - 4.0, float(i) / 20.0)
		land.append(Vector2(coast_e(z), z))
	var polys: Array = [[land, Color("2f3a2b")]]
	var hi := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		hi.append(SUMMIT + Vector2(cos(a) * 95.0, sin(a) * 60.0))
	polys.append([hi, Color("3d4a36")])
	var lines: Array = []
	if not road_r.is_empty():
		var l := PackedVector2Array()
		var pos: PackedVector3Array = road_r["pos"]
		for k in range(0, pos.size(), 3):
			l.append(Vector2(pos[k].x, pos[k].z))
		l.append(Vector2(pos[pos.size() - 1].x, pos[pos.size() - 1].z))
		lines.append([l, Color("e0b860"), 2.0])
	if track_line.size() > 1:
		var t := PackedVector2Array()
		for p in track_line:
			t.append(Vector2(p.x, p.z))
		lines.append([t, Color("9a917c"), 1.2])
	var labels: Array = [[Vector2(480.0, 1050.0), "THE DOWNS", Color("b8c29a")]]
	return {"polys": polys, "lines": lines, "labels": labels}


func map_bounds() -> Rect2:
	return Rect2(Vector2(BACK_X.x, Plan.SS_BACK), Vector2(BACK_X.y - BACK_X.x, 225.0))


func map_marks() -> Array:
	return [
		{"name": "DOWNS ROAD", "pos": Vector3(420.0, 0.0, 1094.0)},
		{"name": "DOWNS LOOKOUT", "pos": lookout},
		{"name": "HALFWAY HOUSE", "pos": forecourt},
		{"name": "COMBE VIADUCT", "pos": Vector3(COMBE_X, 0.0, 1086.0)},
	]


# --- building ---------------------------------------------------------------------------------------

func build() -> void:
	island = w.island
	var t0 := Time.get_ticks_msec()
	_materials()
	var worn: Texture2D = STex.get_tex("worn")
	var looks := {
		"dn_turf": {"tex": STex.get_tex("turf"), "ambient": AMBIENT, "affine": 0.2},
		"dn_chalk": {"tex": STex.get_tex("chalk"), "ambient": AMBIENT * 0.92, "affine": 0.15},
		"dn_shingle": {"tex": STex.get_tex("shingle"), "ambient": AMBIENT, "affine": 0.2},
		"dn_gravel": {"tex": STex.get_tex("gravel"), "ambient": AMBIENT, "affine": 0.2},
		"dn_yard": {"tex": island.defs["ss_lot"]["tex"] if island.defs.has("ss_lot") else STex.get_tex("gravel"), "ambient": AMBIENT, "affine": 0.2, "tile": 8.0},
		"dn_dirt": {"tex": STex.get_tex("dirt"), "ambient": AMBIENT, "affine": 0.2},
		"dn_worn": {"tex": worn, "ambient": AMBIENT, "affine": 0.2},
		"dn_pasture": {"tex": STex.get_tex("pasture"), "ambient": AMBIENT, "affine": 0.2, "rot": FIELD_ROT},
		"dn_plough": {"tex": STex.get_tex("plough"), "ambient": AMBIENT, "affine": 0.2, "rot": FIELD_ROT},
		"dn_crop": {"tex": STex.get_tex("crop"), "ambient": AMBIENT, "affine": 0.2, "rot": FIELD_ROT},
		"dn_stubble": {"tex": STex.get_tex("stubble"), "ambient": AMBIENT, "affine": 0.2, "rot": FIELD_ROT},
	}
	var tg := Time.get_ticks_msec()
	_ground_fields()
	stats["fields_ms"] = Time.get_ticks_msec() - tg
	terrain.build(w, looks, _look, _split)
	stats["ground_ms"] = Time.get_ticks_msec() - tg
	stats["ground_tris"] = _ground_tris()
	props = DProps.new()
	props.build(self)
	_courier_points()
	_commit()
	stats["ms"] = Time.get_ticks_msec() - t0
	if OS.get_environment("LOWLIGHT_DOWNS_STATS") != "":
		print("DOWNS: ground fields %d ms, ground built %d ms" % [stats["fields_ms"], stats["ground_ms"]])
		print("DOWNS: built in %d ms, ground triangles %d, props far %d mid %d near %d, areas %d, road %.0f m (%d raised sections from s %s), structures %s" % [
			stats["ms"], stats["ground_tris"], counts.get(FAR, 0), counts.get(MID, 0), counts.get(NEAR, 0), parts.size(),
			float(road_r.get("length", 0.0)), _raised(), str(stats.get("raised_from", [])), str(props.built)])


func _raised() -> int:
	var n := 0
	var g: PackedByteArray = road_r.get("graded", PackedByteArray())
	for k in g.size():
		n += 1 - int(g[k])
		if g[k] == 0 and (k == 0 or g[k - 1] == 1):
			stats["raised_from"] = stats.get("raised_from", []) + [roundi(float(road_r["s"][k]))]
	return n


func light() -> void:
	terrain.light(island)
	for p in parts:
		island._light_materials(p["mats"], p["centre"], AREA * 0.71 + 24.0, w.MAX_LIGHTS)


func _process(delta: float) -> void:
	for r in rotors:
		(r[0] as Node3D).rotate_object_local(Vector3.FORWARD, float(r[1]) * delta)


## Unused by the `_split` build (terrain.gd calls `_split` instead); kept as the plain per-triangle rule.
func _look(face: Vector3, mean_y: float, graded: bool, at: Vector3) -> String:
	if mean_y < 1.4 and face.y > 0.55 and coast_limit(Vector2(at.x, at.z)) < mean_y + 3.0:
		return "dn_shingle"
	if face.y < 0.74:
		return "dn_chalk"
	return "dn_gravel" if graded else "dn_turf"


func _ground_tris() -> int:
	var n := 0
	for c in terrain.get_children():
		if c is MeshInstance3D:
			n += (c as MeshInstance3D).mesh.get_faces().size() / 3
	return n


## How far p is inside the farmland (metres, roughly; <= 0 outside): off the road and its verges, the track, the
## yards, the summit's rough grass, the combe, the cliff tops and the strip behind the town.
func farm_field(p: Vector2) -> float:
	var f := p.y - (Plan.SS_BACK + 9.0)
	var near := road_near(p)
	if not near.is_empty():
		f = minf(f, float(near[0]) - float(near[2]) - FARM_VERGE)
	f = minf(f, (0.22 - combe_mask(p)) * 60.0)
	var rel := Vector2((p.x - SUMMIT.x) * 0.72, p.y - SUMMIT.y)
	f = minf(f, rel.length() - 44.0 - 9.0 * sin(rel.angle() * 3.0 + 0.7) - 5.0 * sin(rel.angle() * 7.0 + 2.1))
	var land := hills(p, true)
	f = minf(f, (coast_limit(p) - land - 9.0) * 0.6)
	f = minf(f, (land - 1.2) * 4.0)
	for pad: Array in pads:
		f = minf(f, p.distance_to(pad[0]) - float(pad[1]) - 5.0)
	f = minf(f, _track_dist(p) - 8.0)
	return f


func _track_dist(p: Vector2) -> float:
	var best := INF
	for i in track_line.size() - 1:
		var a := Vector2(track_line[i].x, track_line[i].z)
		var b := Vector2(track_line[i + 1].x, track_line[i + 1].z)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


## The fields `_split` cuts the ground by, worked out once per terrain vertex.
func _ground_fields() -> void:
	var nx: int = terrain.nx
	var nz: int = terrain.nz
	var count := (nx + 1) * (nz + 1)
	_f_farm.resize(count)
	_f_yard.resize(count)
	_f_chalk.resize(count)
	_f_shingle.resize(count)
	_yard_key.resize(count)
	_field_id.resize(count)
	for j in nz + 1:
		for i in nx + 1:
			var v := j * (nx + 1) + i
			var p := Vector2(Plan.DOWNS_ORIGIN.x + i * CELL, Plan.DOWNS_ORIGIN.z + j * CELL)
			var y: float = terrain.h[v]
			var limit := coast_limit(p)
			_f_chalk[v] = _inland(p) - limit - 0.6
			_f_shingle[v] = minf(1.4 - y, minf(y + 3.0 - limit, ((terrain.normals[v] as Vector3).y - 0.55) * 10.0))
			_f_farm[v] = farm_field(p)
			var yard := 3.3 - _track_dist(p)
			var key := 0
			for pad: Array in pads:
				var f := float(pad[1]) + 0.6 - p.distance_to(pad[0])
				if f > yard:
					yard = f
					key = YARD_KEYS.find(pad[2])
			_f_yard[v] = yard
			_yard_key[v] = maxi(key, 0)
			var fc := field_at(p)
			_field_id[v] = fc.x * 1000 + fc.y


## One of the three corners' values at each point of a polygon lying on their triangle (barycentric), plus `bias`.
func _at(field: PackedFloat32Array, idx: PackedInt32Array, pts: PackedVector3Array, poly: PackedVector3Array, bias := 0.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var f0 := field[idx[0]]
	var f1 := field[idx[1]]
	var f2 := field[idx[2]]
	if poly.size() == 3 and poly[0] == pts[0] and poly[1] == pts[1] and poly[2] == pts[2]:
		return PackedFloat32Array([f0 + bias, f1 + bias, f2 + bias])
	var a := Vector2(pts[0].x, pts[0].z)
	var e1 := Vector2(pts[1].x, pts[1].z) - a
	var e2 := Vector2(pts[2].x, pts[2].z) - a
	var det := e1.x * e2.y - e1.y * e2.x
	for p in poly:
		var q := Vector2(p.x, p.z) - a
		var b1 := (q.x * e2.y - q.y * e2.x) / det
		var b2 := (e1.x * q.y - e1.y * q.x) / det
		out.append(f0 + (f1 - f0) * b1 + (f2 - f0) * b2 + bias)
	return out


## terrain.gd's `split`: one grid triangle cut into its materials along smooth lines instead of along the grid:
## shingle, then chalk where the coast cuts the land, the yards and the track (their key, then a worn rim), then the
## farmland cut into its fields; what is left is rough downland turf.
func _split(idx: PackedInt32Array, pts: PackedVector3Array) -> Array:
	# Fast path: no shingle, chalk or yard near, and the three corners in the rough turf or in one field.
	var ia := idx[0]
	var ib := idx[1]
	var ic := idx[2]
	if _f_shingle[ia] <= 0.0 and _f_shingle[ib] <= 0.0 and _f_shingle[ic] <= 0.0 and _f_chalk[ia] <= 0.0 \
			and _f_chalk[ib] <= 0.0 and _f_chalk[ic] <= 0.0 and maxf(_f_yard[ia], maxf(_f_yard[ib], _f_yard[ic])) <= -WORN:
		if _f_farm[ia] <= 0.0 and _f_farm[ib] <= 0.0 and _f_farm[ic] <= 0.0:
			return [["dn_turf", pts]]
		if _f_farm[ia] > 0.0 and _f_farm[ib] > 0.0 and _f_farm[ic] > 0.0 and _field_id[ia] == _field_id[ib] and _field_id[ib] == _field_id[ic]:
			return [[FIELD_KEYS[field_kind(_field_id[ia] / 1000, _field_id[ia] % 1000)], pts]]
	var out: Array = []
	var rest := pts
	for layer in [["dn_shingle", _f_shingle], ["dn_chalk", _f_chalk]]:
		var c: Array = Terrain.cut(rest, _at(layer[1], idx, pts, rest))
		if (c[0] as PackedVector3Array).size() >= 3:
			out.append([layer[0], c[0]])
		rest = c[1]
		if rest.size() < 3:
			return out
	if maxf(_f_yard[idx[0]], maxf(_f_yard[idx[1]], _f_yard[idx[2]])) > -WORN:
		var best := idx[0]
		for v in idx:
			if _f_yard[v] > _f_yard[best]:
				best = v
		var c: Array = Terrain.cut(rest, _at(_f_yard, idx, pts, rest))
		if (c[0] as PackedVector3Array).size() >= 3:
			out.append([YARD_KEYS[_yard_key[best]], c[0]])
		rest = c[1]
		if rest.size() >= 3:
			c = Terrain.cut(rest, _at(_f_yard, idx, pts, rest, WORN))
			if (c[0] as PackedVector3Array).size() >= 3:
				out.append(["dn_worn", c[0]])
			rest = c[1]
		if rest.size() < 3:
			return out
	var c2: Array = Terrain.cut(rest, _at(_f_farm, idx, pts, rest))
	if (c2[1] as PackedVector3Array).size() >= 3:
		out.append(["dn_turf", c2[1]])
	if (c2[0] as PackedVector3Array).size() >= 3:
		_cut_fields(c2[0], out)
	return out


## A piece of farmland cut along the field lattice: rows in v, then each row's fields in u.
func _cut_fields(poly: PackedVector3Array, out: Array) -> void:
	var rows := field_rows()
	var rest := poly
	var lo := INF
	for p in poly:
		lo = minf(lo, field_uv(Vector2(p.x, p.z)).y)
	var r := 0
	while r < rows.size() - 2 and rows[r + 1] <= lo:
		r += 1
	while rest.size() >= 3 and r < rows.size() - 1:
		var vals := PackedFloat32Array()
		for p in rest:
			vals.append(rows[r + 1] - field_uv(Vector2(p.x, p.z)).y)
		var c: Array = Terrain.cut(rest, vals)
		if (c[0] as PackedVector3Array).size() >= 3:
			_cut_row(c[0], r, out)
		rest = c[1]
		r += 1


func _cut_row(poly: PackedVector3Array, row: int, out: Array) -> void:
	var cols := field_cols(row)
	var rest := poly
	var lo := INF
	for p in poly:
		lo = minf(lo, field_uv(Vector2(p.x, p.z)).x)
	var k := 0
	while k < cols.size() - 2 and cols[k + 1] <= lo:
		k += 1
	while rest.size() >= 3 and k < cols.size() - 1:
		var vals := PackedFloat32Array()
		for p in rest:
			vals.append(cols[k + 1] - field_uv(Vector2(p.x, p.z)).x)
		var c: Array = Terrain.cut(rest, vals)
		if (c[0] as PackedVector3Array).size() >= 3:
			out.append([FIELD_KEYS[field_kind(row, k)], c[0]])
		rest = c[1]
		k += 1


func _materials() -> void:
	Tex.gravel(rng)              # (round 1's 64 px gravel: still drawn, so this RNG's later draws do not move)
	island._def("dn_gravel", STex.get_tex("gravel"))
	island._def("dn_leaf", Hd.cached("foliage") if Hd.size() > 0 else Tex.noise(RandomNumberGenerator.new(), Color(0.1, 0.13, 0.08), 0.1))
	island._def("dn_bark", STex.get_tex("bark"))     # (was 32 px noise on its own RNG: nothing shared to keep)
	island._def("dn_concrete", STex.get_tex("bunker"))
	island._def("dn_panel", STex.get_tex("solar"))
	island._def("dn_rust", STex.get_tex("rusty"))
	island._def("dn_hay", STex.get_tex("hay"))
	island._def("dn_brick", STex.get_tex("pumpbrick"))
	island._def("dn_lit", Tex.noise(_own_rng(3), Color(1.0, 0.8, 0.55), 0.0), 0.9)
	island._def("dn_flint", STex.get_tex("flint"))
	island._def("dn_slate", STex.get_tex("slate"))
	island._def("dn_render", STex.get_tex("render"))
	island._def("dn_boards", STex.get_tex("boards"))
	island._def("dn_chalk", STex.get_tex("chalk"))
	# The old 32 px noise is still painted from `rng` and dropped (3 Dec 2026: 512 px paintings), so the later draws
	# (the lamps' colours, hazard) do not move.
	Tex.noise(rng, Color(0.19, 0.16, 0.13), 0.08)
	island._def("dn_timber", STex.get_tex("timber"), 0.0, Color(0.92, 0.9, 0.88))
	Tex.noise(rng, Color(0.34, 0.36, 0.37), 0.05)
	island._def("dn_steel", STex.get_tex("railsteel"))
	Tex.noise(rng, Color(0.78, 0.79, 0.8), 0.03)
	island._def("dn_white", STex.get_tex("whitepaint"), 0.0, Color(1.12, 1.12, 1.12))
	island._def("dn_dark", Hd.gritted(Tex.noise(rng, Color(0.07, 0.07, 0.08), 0.03), "metal"))
	Tex.noise(rng, Color(0.07, 0.09, 0.1), 0.03)
	island._def("dn_glass", STex.get_tex("glass"))
	Tex.noise(rng, Color(1.0, 0.74, 0.42), 0.04)
	island._def("dn_window", STex.get_tex("litpane"), 1.0)
	island._def("dn_red", Tex.noise(rng, Color(1.0, 0.16, 0.1), 0.0), 1.0)
	island._def("dn_amber", Tex.noise(rng, Color(1.0, 0.62, 0.2), 0.0), 1.0)
	island._def("dn_cyan", Tex.noise(rng, Color(0.3, 0.9, 1.0), 0.0), 1.0)
	island._def("dn_chevron", DProps.chevron_tex(), 0.35)
	island._def("dn_sign", DProps.sign_tex(), 1.0)
	island._def("dn_menu", DProps.menu_tex(), 0.9)
	if not island.defs.has("hazard"):
		island._def("hazard", Tex.hazard(rng))


## An RNG of this district's own that is not `rng` (round 2's materials: `rng`'s draws stay as round 1 left them).
func _own_rng(salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = SEED * 31 + salt
	return r


func batch(key: String, p: Vector3, tier := FAR) -> SurfaceTool:
	var b := area(p)
	var k := "%s#%d" % [key, tier]
	if not b["st"].has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		b["st"][k] = st
	return b["st"][k]


func area(p: Vector3) -> Dictionary:
	var id := Vector2i(floori(p.x / AREA), floori(p.z / AREA))
	if not batches.has(id):
		var body := StaticBody3D.new()
		add_child(body)
		batches[id] = {"st": {}, "body": body, "centre": Vector3((id.x + 0.5) * AREA, 20.0, (id.y + 0.5) * AREA)}
	return batches[id]


func solid(centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	area(centre)["body"].add_child(cs)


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


func quad(st: SurfaceTool, q: Array, uv: Array, facing: Vector3) -> void:
	tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], facing)
	tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], facing)


func light_at(pos: Vector3, col: Color, strength := 1.0) -> void:
	island._light(pos, col, strength)


func _count(tier: int, tris: int) -> void:
	counts[tier] = counts.get(tier, 0) + tris


func ground_y(x: float, z: float) -> float:
	return terrain.height_at(Vector3(x, 0.0, z))


# --- courier points -----------------------------------------------------------------------------------

func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var spots := [["DOWNS LOOKOUT", lookout + Vector3(-PAD_R + 3.0, 0.6, 0.0)], ["HALFWAY HOUSE", props.drop_spot]]
	for place in spots:
		var pos: Vector3 = place[1]
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true, self)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		drop_names.append(place[0])
		light_at(pos + Vector3(0.0, 1.2, 0.0), green, 0.6)
	var amber: Color = w.NEON[2]
	var at: Vector3 = props.terminal_spot
	var terminal: Node3D = w.box(at, Vector3(1.0, 1.6, 1.0),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true, self)
	terminal.name = "DOWNS TERMINAL"
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", w.job_prompt)
	terminal.set_meta("action", w.take_job.bind(at))
	terminal.set_meta("gesture", "interact")
	light_at(at + Vector3(0.0, 1.0, 0.0), amber, 1.0)


# --- commit -------------------------------------------------------------------------------------------

func _commit() -> void:
	for id in batches:
		var b: Dictionary = batches[id]
		var mats: Array = []
		for k: String in b["st"]:
			var key := k.get_slice("#", 0)
			var tier := int(k.get_slice("#", 1))
			var d: Dictionary = island.defs[key]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			m.set_shader_parameter("ambient", AMBIENT)
			var mi := MeshInstance3D.new()
			mi.mesh = (b["st"][k] as SurfaceTool).commit()
			mi.material_override = m
			if RANGE[tier] > 0.0:
				mi.visibility_range_end = RANGE[tier]
				mi.visibility_range_end_margin = 40.0
			add_child(mi)
			mats.append(m)
		parts.append({"mats": mats, "centre": b["centre"]})
	batches.clear()
