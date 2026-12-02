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
	return maxf(minf(land, coast_limit(p)), DEPTH)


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
	# The roadhouse forecourt: a round pad at the road's level beside its east edge, its rim a metre off it (a pad
	# laid over the sloping road would pull the road's own ground out of true).
	var kh: int = w.roads.nearest_section(road_r, Vector3(HOUSE_AT.x, 0.0, HOUSE_AT.y))
	var east := 1.0 if right[kh].x > 0.0 else -1.0
	forecourt = pos[kh] + right[kh] * east * (half[kh] + FORECOURT + 1.0) - Vector3(0.0, sink, 0.0)
	_pad(forecourt, FORECOURT, 9.0)
	for c in DProps.cottage_spots(self):
		_pad(c[0], c[1], 6.0)
	_pad(farm_pos(), DProps.FARM_R, 10.0)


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
	var looks := {
		"dn_turf": {"tex": STex.get_tex("turf"), "ambient": AMBIENT, "affine": 0.2},
		"dn_chalk": {"tex": STex.get_tex("chalk"), "ambient": AMBIENT * 0.92, "affine": 0.15},
		"dn_shingle": {"tex": STex.get_tex("shingle"), "ambient": AMBIENT, "affine": 0.2},
		"dn_gravel": {"tex": island.defs["dn_gravel"]["tex"], "ambient": AMBIENT, "affine": 0.2},
	}
	terrain.build(w, looks, _look)
	props = DProps.new()
	props.build(self)
	_courier_points()
	_commit()
	stats["ms"] = Time.get_ticks_msec() - t0
	if OS.get_environment("LOWLIGHT_DOWNS_STATS") != "":
		print("DOWNS: built in %d ms, triangles far %d mid %d near %d, areas %d, road %.0f m (%d raised sections from s %s), structures %s" % [
			stats["ms"], counts.get(FAR, 0), counts.get(MID, 0), counts.get(NEAR, 0), parts.size(),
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


## Ground material per triangle: shingle at the waterline (only where the coast holds the ground down, so the low
## turf by the town is not beach), chalk where it is steep, gravel on graded tracks and pads, turf elsewhere.
func _look(face: Vector3, mean_y: float, graded: bool, at: Vector3) -> String:
	if mean_y < 1.4 and face.y > 0.55 and coast_limit(Vector2(at.x, at.z)) < mean_y + 3.0:
		return "dn_shingle"
	if face.y < 0.74:
		return "dn_chalk"
	return "dn_gravel" if graded else "dn_turf"


func _materials() -> void:
	island._def("dn_gravel", Tex.gravel(rng))
	island._def("dn_flint", STex.get_tex("flint"))
	island._def("dn_slate", STex.get_tex("slate"))
	island._def("dn_render", STex.get_tex("render"))
	island._def("dn_boards", STex.get_tex("boards"))
	island._def("dn_chalk", STex.get_tex("chalk"))
	island._def("dn_timber", Tex.noise(rng, Color(0.19, 0.16, 0.13), 0.08))
	island._def("dn_steel", Tex.noise(rng, Color(0.34, 0.36, 0.37), 0.05))
	island._def("dn_white", Tex.noise(rng, Color(0.78, 0.79, 0.8), 0.03))
	island._def("dn_dark", Tex.noise(rng, Color(0.07, 0.07, 0.08), 0.03))
	island._def("dn_glass", Tex.noise(rng, Color(0.07, 0.09, 0.1), 0.03))
	island._def("dn_window", Tex.noise(rng, Color(1.0, 0.74, 0.42), 0.04), 1.0)
	island._def("dn_red", Tex.noise(rng, Color(1.0, 0.16, 0.1), 0.0), 1.0)
	island._def("dn_amber", Tex.noise(rng, Color(1.0, 0.62, 0.2), 0.0), 1.0)
	island._def("dn_cyan", Tex.noise(rng, Color(0.3, 0.9, 1.0), 0.0), 1.0)
	island._def("dn_chevron", DProps.chevron_tex(), 0.35)
	island._def("dn_sign", DProps.sign_tex(), 1.0)
	if not island.defs.has("hazard"):
		island._def("hazard", Tex.hazard(rng))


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
