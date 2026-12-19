extends Node3D
## Kiln Stack's decks (piece 2): the MIDLINE at plan.MIDLINE (14 m, middle income) and the SKYLINE at plan.SKYLINE
## (30 m, rich) over the Kiln Sump (kiln.gd, the ground), on deck columns at exactly plan.kiln_columns(), with the four
## helix ramps (kiln_routes.gd, roads.gd routes) between the levels.
##
## Everything is on the Kiln grid (plan.gd: turned KILN_ANGLE about KILN_CENTRE, local (u, v)), cut into TILES: on each
## axis an even tile index is a street line (16 m: u = 24 t +- 8) and an odd one a block (32 m: 24 t +- 16). A tile is a
## crossing (both even), a street (one even) or a block (both odd). A decked block decks its own 3 x 3 tiles (the block
## and the streets round it, to the street's far side), so `mid` and `sky` are the decked tiles of each level; a light
## well's block tile is taken out again, and the Sump helix blocks are never decked. So every edge between a decked tile
## and an undecked one is an open edge (railing), except at a `mouth`: where a helix or a portal highway meets the deck.
##
## Midline: deck streets (2+2 lanes of 3 m, 2 m pavements raised KERB_Y for the eye, solid at the deck) on every street
## tile, plazas on the blocks with mid-rise buildings (kiln_deck_build.gd: podiums up to the Skyline under it, 6-20
## storeys elsewhere, lit shopfronts at deck level), lamps, railings, and under it the slab's underside, beams, pipes,
## stains and caged lamps over the Sump. Skyline (kiln_sky.gd): the perimeter boulevard loop (2+2 with a planted median),
## the spine (v = 0) and cross street (u = 0), garden walks on u = +-48, glass towers, two gardens with fountains,
## landing pads. Helix cores, corner posts and lights: kiln_deck_helix.gd.
##
## Drawn like the Saltflats: batches per material per AREA square per level per visibility tier, one collision body per
## area per level (0 the columns, 1 the Midline, 2 the Skyline), lit from the island's light pool, but each batch takes the
## lights nearest it in 3D (`_light_mats`), so the Skyline's lamps are not spent on the Sump. Own RNG (SEED) for the
## materials; every structure takes its own RNG from its position (`own`). Draws nothing from any other generator.

const Plan := preload("res://scripts/expansion/plan.gd")
const Tex := preload("res://scripts/textures.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Routes := preload("res://scripts/expansion/kiln_routes.gd")
const Build := preload("res://scripts/expansion/kiln_deck_build.gd")
const SkyDeck := preload("res://scripts/expansion/kiln_sky.gd")
const Helix := preload("res://scripts/expansion/kiln_deck_helix.gd")

const SEED := 40414
const AREA := 128.0          # batches and collision bodies per AREA square of the local grid
const P := Plan.KILN_PITCH
const HS := Plan.KILN_STREET / 2.0   # half a street (8)
const CW := 6.0              # half the carriageway (2+2 lanes of 3 m)
const KERB_Y := 0.12         # pavements and plazas are drawn this high (the collision is the deck top)
const MID := Plan.MIDLINE
const SKY := Plan.SKYLINE
const SLAB := Plan.SLAB
const RAIL_H := 1.05
const RAIL_SOLID := 1.6
const FAR := 0
const MIDT := 1
const NEAR := 2
const RANGE := [0.0, 650.0, 320.0]
## Far copies of the MIDT tier (18 Dec 2026), as kiln.gd's: from further than SWAP, the MIDT batches of MERGE x MERGE
## areas of one level are one mesh per material (lit by the lights nearest the group's centre), through visibility parents.
const MERGE := 2
const SWAP := 320.0
const AMBIENT := [Vector3(0.24, 0.21, 0.34), Vector3(0.30, 0.27, 0.40), Vector3(0.42, 0.44, 0.52)]   # under, Midline, Skyline
const WARM := [Color(1.0, 0.62, 0.32), Color(0.85, 0.92, 1.0), Color(1.0, 0.72, 0.42)]   # sodium, tube, sodium
const COOL := Color(0.8, 0.9, 0.96)
const TEAL := Color(0.55, 0.85, 0.85)
## Lifts: [name, low (u, y, v), high (u, y, v), low facing (u, v), high facing (u, v)]. The Sump pair stand in a Sump
## helix block's corner (the ground there is the helix's) and on the deck crossing's corner diagonal from it.
const LIFTS := [
	["helix west", Vector3(-155.5, 0.0, 11.5), Vector3(-150.6, MID, 6.6), Vector2(1, -1), Vector2(1, -1)],
	["helix north", Vector3(11.5, 0.0, -107.5), Vector3(6.6, MID, -102.6), Vector2(-1, 1), Vector2(1, -1)],
	["sky south", Vector3(7.0, MID, 54.9), Vector3(7.0, SKY, 54.9), Vector2(0, -1), Vector2(0, -1)],
	["sky north", Vector3(-7.0, MID, -54.9), Vector3(-7.0, SKY, -54.9), Vector2(0, 1), Vector2(0, 1)],
]

var w
var island
var rng := RandomNumberGenerator.new()
var mid := {}                # Vector2i tile -> true: decked at the Midline
var sky := {}                # the same at the Skyline
var mouths: Array = []       # {"level", "rect": Rect2 (local u, v), "edge": Rect2 (the open stretch of edge, grown)}
var buildings: Array = []    # {"level", "rect": Rect2 local, "top"}: footprints on the decks (safe_at, tests)
var lanes: Array = []        # {"level", "a": Vector2, "b": Vector2 (local), "offs": Array of lane offsets}: tests
var batches := {}            # Vector3i (area x, area z, level) -> {"st", "body", "centre"}
var parts: Array = []
var counts := {}
var lamps: Array = []        # local Vector3 (u, y, v) of lamp feet
var drops: Array = []        # names
var built_ms := 0
var most_lights := 0         # the most lights in reach of one batch (the shader takes MAX_LIGHTS)
var col_spots: Array = []    # local Vector2 of each column, for the props to keep clear
var U := Vector3.ZERO
var V := Vector3.ZERO
var AX := Basis.IDENTITY


func plan(world) -> void:
	w = world
	rng.seed = SEED
	var a := deg_to_rad(Plan.KILN_ANGLE)
	U = Vector3(cos(a), 0.0, sin(a))
	V = Vector3(-sin(a), 0.0, cos(a))
	AX = Basis(U, Vector3.UP, V)
	for i in range(-6, 6):
		for j in range(-5, 5):
			var b := Vector2i(i, j)
			if Plan.mid_block(i, j) and not b in Plan.HELIX_SUMP:
				_deck(mid, b)
			if Plan.sky_block(i, j):
				_deck(sky, b)
	for wl: Vector2i in Plan.KILN_WELLS:
		mid.erase(Vector2i(2 * wl.x + 1, 2 * wl.y + 1))
	_plan_mouths()


func _deck(set: Dictionary, b: Vector2i) -> void:
	for x in 3:
		for z in 3:
			set[Vector2i(2 * b.x + x, 2 * b.y + z)] = true


# --- the grid ----------------------------------------------------------------------------

static func lo(t: int) -> float:
	return 24.0 * t - (8.0 if t % 2 == 0 else 16.0)


static func hi(t: int) -> float:
	return 24.0 * t + (8.0 if t % 2 == 0 else 16.0)


static func tcoord(c: float) -> int:
	var k := floori((c + HS) / P)
	return 2 * k if c - k * P <= HS else 2 * k + 1


static func tile_at(u: float, v: float) -> Vector2i:
	return Vector2i(tcoord(u), tcoord(v))


static func rect_of(t: Vector2i) -> Rect2:
	return Rect2(lo(t.x), lo(t.y), hi(t.x) - lo(t.x), hi(t.y) - lo(t.y))


static func kind(t: Vector2i) -> String:
	var ex := t.x % 2 == 0
	var ez := t.y % 2 == 0
	if ex and ez:
		return "cross"
	if ex:
		return "vline"      # a street along v, on the line u = 24 t.x
	if ez:
		return "uline"      # a street along u, on the line v = 24 t.y
	return "block"


func decked(level: int, t: Vector2i) -> bool:
	return (mid if level == 1 else sky).has(t)


func level_y(level: int) -> float:
	return MID if level == 1 else SKY


## Local point (u, y, v) to world.
func wp(l: Vector3) -> Vector3:
	return Plan.kiln_world(l.x, l.z, l.y)


## Local direction (u, y, v) to world.
func wd(l: Vector3) -> Vector3:
	return U * l.x + Vector3.UP * l.y + V * l.z


func is_sky_helix(t: Vector2i) -> bool:
	return t.x % 2 != 0 and t.y % 2 != 0 and Vector2i((t.x - 1) / 2, (t.y - 1) / 2) in Plan.HELIX_SKY


# --- mouths: where a helix or a portal highway meets the deck --------------------------------

func _plan_mouths() -> void:
	for h in Routes.HELICES:
		var r: Dictionary = w.roads.route(h[0])
		if r.is_empty():
			continue
		var pos: PackedVector3Array = r["pos"]
		var half: float = (r["half"] as PackedFloat32Array)[0] + 0.5
		var n := pos.size()
		# The top always meets a deck; so does the foot of a Skyline helix (on the Midline).
		# The helix runs on over the pavement to the carriageway (kiln_routes.EXT): its own deck is the surface there.
		var ext := Routes.EXT
		var top := pos[n - 1] - (pos[n - 1] - pos[n - 2]).normalized() * ext
		_mouth_at(top, pos[n - 1] - pos[n - 2], half, 1 if h[5] < SKY - 1.0 else 2, 1.0, true)
		if h[4] > 1.0:
			_mouth_at(pos[0] + (pos[1] - pos[0]).normalized() * ext, pos[1] - pos[0], half, 1, -1.0, true)
	for name in ["kiln mid south", "kiln mid east"]:
		var p: Array = Plan.portal(name)
		var at: Vector3 = p[1]
		var hd := deg_to_rad(float(p[2]))
		_mouth_at(at, Vector3(sin(hd), 0.0, -cos(hd)), HS, 1, -1.0)   # the highways arrive 16 m wide (KILN_STREET)


## A mouth at world point `at` on a deck edge, `dir` the way the road runs there (world), `half` its half width,
## `into` +1 when the deck lies ahead along dir (a helix top), -1 behind (a foot, a portal). `bare`: the road's own deck
## covers the pavement there (a helix), so nothing is drawn; otherwise it is laid as road (a portal).
func _mouth_at(at: Vector3, dir: Vector3, half: float, level: int, into: float, bare := false) -> void:
	var l := Plan.kiln_local(at)
	var d := Vector2(dir.dot(U), dir.dot(V)).normalized()
	var along_u := absf(d.x) > absf(d.y)
	var s := signf(d.x if along_u else d.y) * into
	var depth := HS - CW
	var rect: Rect2
	var edge: Rect2
	if along_u:
		var e := roundf(l.x / 8.0) * 8.0       # the edge is on the tile grid (multiples of 8)
		rect = Rect2(minf(e, e + s * depth), l.y - half, depth, half * 2.0)
		edge = Rect2(e - 0.5, l.y - half, 1.0, half * 2.0)
	else:
		var e := roundf(l.y / 8.0) * 8.0
		rect = Rect2(l.x - half, minf(e, e + s * depth), half * 2.0, depth)
		edge = Rect2(l.x - half, e - 0.5, half * 2.0, 1.0)
	mouths.append({"level": level, "rect": rect, "edge": edge, "bare": bare})


func in_mouth_edge(level: int, p: Vector2) -> bool:
	for m in mouths:
		if m["level"] == level and (m["edge"] as Rect2).has_point(p):
			return true
	return false


# --- queries (outlands.gd) -----------------------------------------------------------------

func land_at(_p: Vector3) -> float:
	return NAN


func deck_at(p: Vector3) -> float:
	var l := Plan.kiln_local(p)
	var t := tile_at(l.x, l.y)
	var best := NAN
	for level in [1, 2]:
		if decked(level, t):
			var y := level_y(level)
			if is_nan(best) or absf(y - p.y) < absf(best - p.y):
				best = y
	return best


func covers(p: Vector3) -> bool:
	var l := Plan.kiln_local(p)
	var t := tile_at(l.x, l.y)
	return mid.has(t) or sky.has(t)


func safe_at(p: Vector3) -> bool:
	var h := deck_at(p)
	if is_nan(h) or absf(p.y - h) > 1.0:
		return false
	var l := Plan.kiln_local(p)
	var level := 1 if h < SKY - 1.0 else 2
	for b in buildings:
		if b["level"] == level and (b["rect"] as Rect2).grow(0.5).has_point(l):
			return false
	return true


## True where one of the decks roofs p (no rain, the ambience of a covered street): under the Midline, or between the
## Midline and the Skyline under the Skyline.
func sheltered(p: Vector3) -> bool:
	var l := Plan.kiln_local(p)
	var t := tile_at(l.x, l.y)
	if p.y < MID - SLAB - 0.3 and mid.has(t):
		return true
	return p.y < SKY - SLAB - 0.3 and p.y > MID - 2.0 and sky.has(t)


## A summoned vehicle on the decks: the right-hand outer lane of the nearest deck street of the player's level, a few
## metres ahead. [world position, world direction] or [].
func summon_spot(at: Vector3, facing: Vector3, car) -> Array:
	var h := deck_at(at)
	if is_nan(h) or absf(at.y - h) > 3.0:
		return []
	var level := 1 if h < SKY - 1.0 else 2
	var l := Plan.kiln_local(at)
	var f := Vector2(facing.dot(U), facing.dot(V))
	var best: Dictionary = {}
	var best_d := INF
	for ln in lanes:
		if ln["level"] != level:
			continue
		var a: Vector2 = ln["a"]
		var b: Vector2 = ln["b"]
		var c := Geometry2D.get_closest_point_to_segment(l, a, b)
		if c.distance_to(l) < best_d:
			best_d = c.distance_to(l)
			best = ln
	if best.is_empty() or best_d > 60.0:
		return []
	var a2: Vector2 = best["a"]
	var b2: Vector2 = best["b"]
	var t := (b2 - a2).normalized()
	if t.dot(f) < 0.0:
		t = -t
	var right := Vector2(-t.y, t.x)
	var offs: Array = best["offs"]
	var outer: float = offs[offs.size() - 1]
	for ahead in [6.0, 10.0, 3.0, 14.0, -4.0]:
		var c := Geometry2D.get_closest_point_to_segment(l, a2, b2) + t * float(ahead) + right * absf(outer)
		var spot := wp(Vector3(c.x, h, c.y))
		var clear := true
		for o in w.cars:
			if o != car and o.global_position.distance_to(spot) < 5.0:
				clear = false
		if clear and covers(spot):
			return [spot, wd(Vector3(t.x, 0.0, t.y))]
	return []


# --- batching -------------------------------------------------------------------------------

## The batch for material `key` holding world point p, in visibility tier `tier`.
func batch(key: String, p: Vector3, tier := FAR) -> SurfaceTool:
	var b := area(p)
	var k := "%s#%d" % [key, tier]
	if not b["st"].has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		b["st"][k] = st
	return b["st"][k]


func _level_of(y: float) -> int:
	if y < MID - 0.5:
		return 0
	if y < SKY - 0.5:
		return 1
	return 2


func area(p: Vector3) -> Dictionary:
	var l := Plan.kiln_local(p)
	var level := _level_of(p.y)
	var id := Vector3i(floori(l.x / AREA), floori(l.y / AREA), level)
	if not batches.has(id):
		var body := StaticBody3D.new()
		add_child(body)
		var c := wp(Vector3((id.x + 0.5) * AREA, [6.0, MID + 8.0, SKY + 20.0][level], (id.y + 0.5) * AREA))
		batches[id] = {"st": {}, "body": body, "centre": c, "level": level, "faces": PackedVector3Array()}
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


func _count(tier: int, tris: int) -> void:
	counts[tier] = counts.get(tier, 0) + tris


func light_at(pos: Vector3, col: Color, strength := 1.0) -> void:
	island._light(pos, col, strength)


## A private RNG for one structure, from its local position.
static func own(p: Vector2, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(roundi(p.x * 4.0), roundi(p.y * 4.0), salt)) ^ 0x4b11
	return r


# --- local drawing helpers ------------------------------------------------------------------

## A box in the local frame: centre (u, y, v), size (along u, up, along v).
func lbox(key: String, c: Vector3, size: Vector3, tier := FAR, is_solid := false, tile := 2.0, top := "", step := 2.5,
		under := false) -> void:
	Props.part(self, key, wp(c), AX, size, tier, is_solid, tile, top, step, under)


## A flat rectangle (local u0..u1, v0..v1) at height y, facing up (or down), cut every `step`, UVs per `tile` metres.
func flat(key: String, y: float, r: Rect2, tier := FAR, up := true, tile := 4.0, step := 4.0) -> void:
	if r.size.x < 0.01 or r.size.y < 0.01:
		return
	var nu := maxi(1, ceili(r.size.x / step))
	var nv := maxi(1, ceili(r.size.y / step))
	var st := batch(key, wp(Vector3(r.get_center().x, y, r.get_center().y)), tier)
	var n := Vector3.UP if up else Vector3.DOWN
	for i in nu:
		for j in nv:
			var u0 := r.position.x + r.size.x * float(i) / float(nu)
			var u1 := r.position.x + r.size.x * float(i + 1) / float(nu)
			var v0 := r.position.y + r.size.y * float(j) / float(nv)
			var v1 := r.position.y + r.size.y * float(j + 1) / float(nv)
			var q := [wp(Vector3(u0, y, v0)), wp(Vector3(u1, y, v0)), wp(Vector3(u1, y, v1)), wp(Vector3(u0, y, v1))]
			var uv := [Vector2(u0, v0) / tile, Vector2(u1, v0) / tile, Vector2(u1, v1) / tile, Vector2(u0, v1) / tile]
			tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], n)
			tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], n)
			_count(tier, 2)


## A vertical face along the local segment a..b (u, v) from y0 to y1, facing local normal `n` (u, v).
func wall(key: String, a: Vector2, b: Vector2, y0: float, y1: float, n: Vector2, tier := FAR, tile := 2.0) -> void:
	var len := a.distance_to(b)
	if len < 0.01 or y1 - y0 < 0.005:
		return
	var nu := maxi(1, ceili(len / 3.0))
	var nv := maxi(1, ceili((y1 - y0) / 3.0))
	var st := batch(key, wp(Vector3((a.x + b.x) / 2.0, (y0 + y1) / 2.0, (a.y + b.y) / 2.0)), tier)
	var nw := wd(Vector3(n.x, 0.0, n.y))
	for i in nu:
		for j in nv:
			var p0 := a.lerp(b, float(i) / float(nu))
			var p1 := a.lerp(b, float(i + 1) / float(nu))
			var ya := lerpf(y0, y1, float(j) / float(nv))
			var yb := lerpf(y0, y1, float(j + 1) / float(nv))
			var s0 := len * float(i) / float(nu)
			var s1 := len * float(i + 1) / float(nu)
			var q := [wp(Vector3(p0.x, ya, p0.y)), wp(Vector3(p1.x, ya, p1.y)), wp(Vector3(p1.x, yb, p1.y)), wp(Vector3(p0.x, yb, p0.y))]
			var uv := [Vector2(s0 / tile, -ya / tile), Vector2(s1 / tile, -ya / tile), Vector2(s1 / tile, -yb / tile), Vector2(s0 / tile, -yb / tile)]
			tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], nw)
			tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], nw)
			_count(tier, 2)


## A quad with explicit UVs (an atlas cell): local corners (u, y, v) in order, facing local normal (u, y, v).
func lquad(key: String, q: Array, uv: Array, n: Vector3, tier := MIDT) -> void:
	var st := batch(key, wp((q[0] + q[2]) / 2.0), tier)
	var a: Vector3 = wp(q[0])
	var b: Vector3 = wp(q[1])
	var c: Vector3 = wp(q[2])
	var e: Vector3 = wp(q[3])
	tri(st, a, b, c, uv[0], uv[1], uv[2], wd(n))
	tri(st, a, c, e, uv[0], uv[2], uv[3], wd(n))
	_count(tier, 2)


## Raised pavement (KERB_Y) over r, with its kerb faces; the parts inside a mouth are laid flush as road instead.
func pavement(level: int, r: Rect2, key := "paving", road := "road") -> void:
	var y := level_y(level)
	for piece in _split_mouths(level, r):
		var pr: Rect2 = piece[0]
		if piece[1]:
			if not piece[2]:
				flat(road, y, pr, FAR, true, 4.0)
			continue
		flat(key, y + KERB_Y, pr, FAR, true, 4.0)
		var c := [Vector2(pr.position.x, pr.position.y), Vector2(pr.end.x, pr.position.y), Vector2(pr.end.x, pr.end.y),
			Vector2(pr.position.x, pr.end.y)]
		var ns := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
		for k in 4:
			wall(key, c[k], c[(k + 1) % 4], y, y + KERB_Y, ns[k], MIDT, 4.0)


## r cut along the mouths of `level`: [[Rect2, in a mouth, the mouth is bare]].
func _split_mouths(level: int, r: Rect2) -> Array:
	var out: Array = [[r, false, false]]
	for m in mouths:
		if m["level"] != level:
			continue
		var mr: Rect2 = m["rect"]
		var next: Array = []
		for piece in out:
			var pr: Rect2 = piece[0]
			if piece[1] or not pr.intersects(mr):
				next.append(piece)
				continue
			var inter := pr.intersection(mr)
			next.append([inter, true, m["bare"]])
			for rest in _minus(pr, inter):
				next.append([rest, false, false])
		out = next
	return out


## The parts of a not covered by b (b inside a): up to four rectangles.
static func _minus(a: Rect2, b: Rect2) -> Array:
	var out: Array = []
	if b.position.y > a.position.y:
		out.append(Rect2(a.position.x, a.position.y, a.size.x, b.position.y - a.position.y))
	if b.end.y < a.end.y:
		out.append(Rect2(a.position.x, b.end.y, a.size.x, a.end.y - b.end.y))
	if b.position.x > a.position.x:
		out.append(Rect2(a.position.x, b.position.y, b.position.x - a.position.x, b.size.y))
	if b.end.x < a.end.x:
		out.append(Rect2(b.end.x, b.position.y, a.end.x - b.end.x, b.size.y))
	return out


# --- building ---------------------------------------------------------------------------------

func build() -> void:
	island = w.island
	if OS.get_environment("LOWLIGHT_KILN_DECKS") == "off":
		return      # before/after pictures and load times (the helix roads are still roads.gd's)
	var t0 := Time.get_ticks_msec()
	_materials()
	for level in [1, 2]:
		_slabs(level)
		_railings(level)
	_midline_streets()
	_underside()
	_columns()
	Helix.build(self)
	Build.build(self)
	SkyDeck.build(self)
	_lifts()
	_courier_points()
	_commit()
	built_ms = Time.get_ticks_msec() - t0
	if OS.get_environment("LOWLIGHT_KILN_STATS") != "":
		print(stats())


func stats() -> String:
	var meshes := 0
	for p in parts:
		meshes += (p["mats"] as Array).size()
	return "KILN DECKS: built in %d ms, triangles far %d mid %d near %d, meshes %d, bodies %d, lamps %d, buildings %d, mouths %d" % [
		built_ms, counts.get(FAR, 0), counts.get(MIDT, 0), counts.get(NEAR, 0), meshes, parts.size(), lamps.size(),
		buildings.size(), mouths.size()]


func light() -> void:
	for p in parts:
		_light_mats(p["mats"], p["centre"], p["level"], p.get("reach", AREA * 0.71 + 30.0))


## The nearest lights in 3D (height counted double), so a level's batches are lit by their own level's lamps.
func _light_mats(mats: Array, at: Vector3, level: int, reach: float) -> void:
	var found: Array = []
	var pos: Array = island.lights_pos
	var col: Array = island.lights_col
	for i in pos.size():
		var q: Vector3 = pos[i]
		var dx := q.x - at.x
		var dz := q.z - at.z
		if absf(dx) > reach or absf(dz) > reach:
			continue
		var d := sqrt(dx * dx + dz * dz + 4.0 * (q.y - at.y) * (q.y - at.y))
		if d < reach * 1.3:
			found.append([d, q, col[i]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	most_lights = maxi(most_lights, found.size())
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	for i in w.MAX_LIGHTS:
		p.append(found[i][1] if i < found.size() else Vector3.ZERO)
		c.append(found[i][2] if i < found.size() else Vector3.ZERO)
	for m in mats:
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		m.set_shader_parameter("light_count", mini(found.size(), w.MAX_LIGHTS))


func _materials() -> void:
	# The palette (30 Nov 2026): no violet in the concrete, grey steel, smoky glass that does not glow, white (not
	# teal) light bands, planting from textures_hd.gd's `lawn` and `foliage`. The old noise textures are still made
	# first, in order, so `rng` draws what it drew before.
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile)
	var hd := Tex.Hd.size() > 0
	var concrete: Texture2D = island.defs["concrete"]["tex"]
	var paving: Texture2D = island.defs["paving"]["tex"]
	island._def("kd_under", concrete, 0.0, Color(0.5, 0.48, 0.46))
	island._def("kd_sky_under", concrete, 0.0, Color(0.95, 0.96, 0.97))
	island._def("kd_sky_pave", paving, 0.0, Color(1.12, 1.1, 1.07))
	island._def("kd_slab", concrete, 0.0, Color(0.85, 0.84, 0.82))
	var grass: Texture2D = Tex.noise(rng, Color(0.14, 0.28, 0.13), 0.14)
	island._def("kd_grass", Tex.Hd.cached("lawn") if hd else grass)
	var leaf: Texture2D = Tex.noise(rng, Color(0.10, 0.24, 0.14), 0.18)
	island._def("kd_leaf", Tex.Hd.cached("foliage") if hd else leaf)
	island._def("kd_bark", G.call(Tex.noise(rng, Color(0.17, 0.14, 0.11), 0.08), "wood"))
	island._def("kd_water", Tex.water(rng), 0.25, Color(0.5, 0.62, 0.66))
	island._def("kd_glass", Tex.noise(rng, Color(0.17, 0.2, 0.21), 0.04), 0.03)
	island._def("kd_steel", G.call(Tex.noise(rng, Color(0.45, 0.46, 0.47), 0.05), "metal"))
	island._def("kd_rust", G.call(Tex.noise(rng, Color(0.30, 0.19, 0.12), 0.12), "metal"))
	island._def("kd_stain", G.call(Tex.noise(rng, Color(0.08, 0.07, 0.06), 0.1), "ground"))
	island._def("kd_warm", Tex.noise(rng, Color(1.0, 0.68, 0.38), 0.0), 1.0)
	island._def("kd_white", Tex.noise(rng, Color(0.88, 0.93, 0.96), 0.0), 1.0)
	island._def("kd_teal", Tex.noise(rng, Color(0.78, 0.92, 0.96), 0.0), 1.0)   # the name is old: a cold white now
	island._def("kd_amber", G.call(Tex.noise(rng, Color(0.66, 0.54, 0.24), 0.06), "paint"))
	island._def("kd_mesh", G.call(Tex.noise(rng, Color(0.16, 0.16, 0.16), 0.1), "metal"))


# --- slabs ------------------------------------------------------------------------------------

## Every decked tile's slab: collision (top at the level), underside, and its edge faces where the next tile is open.
func _slabs(level: int) -> void:
	var y := level_y(level)
	var set := mid if level == 1 else sky
	for t: Vector2i in set:
		var r := rect_of(t)
		var c := r.get_center()
		# The deck's collision is its top face only, one trimesh per area and level (`faces`): a box's side would catch the
		# bottom of a car coming off a helix that meets the deck flush.
		var fa: PackedVector3Array = area(wp(Vector3(c.x, y - 0.2, c.y)))["faces"]
		var q := [wp(Vector3(r.position.x, y, r.position.y)), wp(Vector3(r.end.x, y, r.position.y)),
			wp(Vector3(r.end.x, y, r.end.y)), wp(Vector3(r.position.x, y, r.end.y))]
		fa.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
		flat("kd_under" if level == 1 else "kd_sky_under", y - SLAB, r, FAR, false, 6.0, 4.0)
		var sides := [[Vector2i(0, -1), Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)],
			[Vector2i(1, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)],
			[Vector2i(0, 1), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)],
			[Vector2i(-1, 0), Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y)]]
		for s in sides:
			var d: Vector2i = s[0]
			if set.has(t + d):
				continue
			wall("kd_slab", s[1], s[2], y - SLAB, y + KERB_Y, Vector2(d), FAR, 4.0)
			# A reflective stripe low on the edge (a neon line until 30 Nov), so the outline catches the lamps.
			var a: Vector2 = s[1]
			var b: Vector2 = s[2]
			var out := Vector2(d) * 0.03
			wall("road_stripe%d" % (2 if level == 1 else 1), a + out, b + out, y - 0.55, y - 0.45, Vector2(d), MIDT, 4.0)


## Railings on every open edge, cut round the mouths: posts, rails and a mesh panel on the Midline, glass on the Skyline.
func _railings(level: int) -> void:
	var y := level_y(level)
	var set := mid if level == 1 else sky
	for t: Vector2i in set:
		var r := rect_of(t)
		var ground := y + (0.0 if kind(t) == "cross" else KERB_Y)
		var sides := [[Vector2i(0, -1), Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)],
			[Vector2i(1, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)],
			[Vector2i(0, 1), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)],
			[Vector2i(-1, 0), Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y)]]
		for s in sides:
			var d: Vector2i = s[0]
			if set.has(t + d):
				continue
			var a: Vector2 = s[1]
			var b: Vector2 = s[2]
			var inward := -Vector2(d) * 0.18
			var len := a.distance_to(b)
			var n := maxi(1, ceili(len / 2.0))
			var run_start := -1
			for k in n + 1:
				var inside := k < n
				var m := a.lerp(b, (float(k) + 0.5) / float(n)) if inside else Vector2.ZERO
				var open := inside and in_mouth_edge(level, m)
				if inside and not open and run_start < 0:
					run_start = k
				if (not inside or open) and run_start >= 0:
					_rail_run(level, a.lerp(b, float(run_start) / float(n)) + inward, a.lerp(b, float(k) / float(n)) + inward,
						ground, Vector2(d))
					run_start = -1


func _rail_run(level: int, a: Vector2, b: Vector2, y: float, out: Vector2) -> void:
	var len := a.distance_to(b)
	if len < 0.3:
		return
	var t := (b - a) / len
	var c := (a + b) / 2.0
	var along := Vector3(t.x, 0.0, t.y)
	var across := Vector3(out.x, 0.0, out.y)
	var axes := Basis(wd(along), Vector3.UP, wd(across))
	var mid3 := Vector3(c.x, y, c.y)
	if level == 1:
		Props.part(self, "metal", wp(mid3 + Vector3(0, RAIL_H, 0)), axes, Vector3(len, 0.08, 0.1), MIDT, false, 0.0)
		Props.part(self, "metal", wp(mid3 + Vector3(0, 0.5, 0)), axes, Vector3(len, 0.05, 0.06), MIDT, false, 0.0)
		Props.part(self, "kd_mesh", wp(mid3 + Vector3(0, 0.55, 0)), axes, Vector3(len, 0.9, 0.02), NEAR, false, 1.0)
	else:
		Props.part(self, "kd_steel", wp(mid3 + Vector3(0, RAIL_H, 0)), axes, Vector3(len, 0.07, 0.16), MIDT, false, 0.0)
		Props.part(self, "kd_glass", wp(mid3 + Vector3(0, 0.55, 0)), axes, Vector3(len, 0.95, 0.03), MIDT, false, 2.0)
		Props.part(self, "kd_teal", wp(mid3 + Vector3(0, 0.08, 0)), axes, Vector3(len, 0.04, 0.05), MIDT, false, 0.0)
	var posts := maxi(1, floori(len / 2.0))
	for k in posts + 1:
		var p := a.lerp(b, float(k) / float(posts))
		Props.part(self, "metal" if level == 1 else "kd_steel", wp(Vector3(p.x, y + RAIL_H / 2.0, p.y)), axes,
			Vector3(0.07, RAIL_H, 0.07), NEAR, false, 0.0)
	solid(wp(mid3 + Vector3(0, RAIL_SOLID / 2.0, 0)), axes, Vector3(len, RAIL_SOLID, 0.2))


# --- the Midline's streets -----------------------------------------------------------------------

func _midline_streets() -> void:
	for t: Vector2i in mid:
		var r := rect_of(t)
		var c := r.get_center()
		match kind(t):
			"cross":
				_crossing(1, t, r, func(nb: Vector2i) -> bool: return mid.has(nb))
				if (t.x / 2 + t.y / 2) % 2 == 0:
					_caged_lamp(Vector3(c.x, MID - SLAB, c.y))
			"vline", "uline":
				var along_v := kind(t) == "vline"
				var line := c.x if along_v else c.y
				_street(1, t, r, along_v, line, CW, "road")
				_markings(1, r, along_v, line, [[0.15, 0.12, "kd_amber"], [-0.15, 0.12, "kd_amber"], [CW - 0.2, 0.15, "marking"],
					[-(CW - 0.2), 0.15, "marking"]], [3.0, -3.0])
				lanes.append(_lane_rec(1, r, along_v, line, [-4.5, -1.5, 1.5, 4.5]))
				_street_lamp(1, t, r, along_v, line, WARM[absi(t.x * 3 + t.y) % WARM.size()], "kd_warm", 7.0)
			"block":
				if is_sky_helix(t):
					Helix.helix_block(self, t)
				else:
					pavement(1, r, "paving")


## A crossing: road in the middle, road arms toward street tiles (`street_ok`) and mouths, raised pavement corners.
func _crossing(level: int, t: Vector2i, r: Rect2, street_ok: Callable, half := CW) -> void:
	var y := level_y(level)
	var c := r.get_center()
	var road := "road"
	flat(road, y, Rect2(c.x - half, c.y - half, half * 2.0, half * 2.0), FAR, true, 4.0)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var pk := "paving" if level == 1 else "kd_sky_pave"
	for d in dirs:
		var arm: Rect2
		if d.x != 0:
			arm = Rect2(c.x + half if d.x > 0 else r.position.x, c.y - half, HS - half, half * 2.0)
		else:
			arm = Rect2(c.x - half, c.y + half if d.y > 0 else r.position.y, half * 2.0, HS - half)
		var to_mouth := false
		for m in mouths:
			if m["level"] == level and (m["edge"] as Rect2).intersects(arm.grow(0.6)):
				to_mouth = true
		if street_ok.call(t + d) or to_mouth:
			flat(road, y, arm, FAR, true, 4.0)
		else:
			pavement(level, arm, pk)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var u0: float = c.x + half if sx > 0 else r.position.x
			var v0: float = c.y + half if sz > 0 else r.position.y
			pavement(level, Rect2(u0, v0, HS - half, HS - half), pk)


## A street tile: carriageway |d| <= half across `line`, raised pavements to the tile's edges.
func _street(level: int, _t: Vector2i, r: Rect2, along_v: bool, line: float, half: float, road: String) -> void:
	var y := level_y(level)
	var pk := "paving" if level == 1 else "kd_sky_pave"
	if along_v:
		flat(road, y, Rect2(line - half, r.position.y, half * 2.0, r.size.y), FAR, true, 4.0)
		pavement(level, Rect2(r.position.x, r.position.y, line - half - r.position.x, r.size.y), pk)
		pavement(level, Rect2(line + half, r.position.y, r.end.x - line - half, r.size.y), pk)
	else:
		flat(road, y, Rect2(r.position.x, line - half, r.size.x, half * 2.0), FAR, true, 4.0)
		pavement(level, Rect2(r.position.x, r.position.y, r.size.x, line - half - r.position.y), pk)
		pavement(level, Rect2(r.position.x, line + half, r.size.x, r.end.y - line - half), pk)


## Painted lines along a street tile: `solid` [[offset, width, key]], `dashed` offsets.
func _markings(level: int, r: Rect2, along_v: bool, line: float, solid_lines: Array, dashed: Array) -> void:
	var y := level_y(level) + 0.012
	var a := r.position.y if along_v else r.position.x
	var b := r.end.y if along_v else r.end.x
	for s in solid_lines:
		var o: float = line + float(s[0])
		var hw: float = float(s[1]) / 2.0
		flat(s[2], y, Rect2(o - hw, a, hw * 2.0, b - a) if along_v else Rect2(a, o - hw, b - a, hw * 2.0), MIDT, true, 1.0, 8.0)
	for o in dashed:
		var x := a + 1.0
		while x + 3.0 <= b:
			var p: float = line + float(o)
			flat("marking", y, Rect2(p - 0.07, x, 0.14, 3.0) if along_v else Rect2(x, p - 0.07, 3.0, 0.14), MIDT, true, 1.0, 8.0)
			x += 6.0


func _lane_rec(level: int, r: Rect2, along_v: bool, line: float, offs: Array) -> Dictionary:
	var a := Vector2(line, r.position.y) if along_v else Vector2(r.position.x, line)
	var b := Vector2(line, r.end.y) if along_v else Vector2(r.end.x, line)
	return {"level": level, "a": a, "b": b, "offs": offs}


## A lamp at the middle of a street tile on one side (alternating), leaning over the road.
func _street_lamp(level: int, t: Vector2i, r: Rect2, along_v: bool, line: float, col: Color, head: String, tall: float) -> void:
	var y := level_y(level) + KERB_Y
	var side := 1.0 if (t.x + t.y) % 4 < 2 else -1.0
	var c := r.get_center()
	var foot := Vector2(line + side * (HS - 0.7), c.y) if along_v else Vector2(c.x, line + side * (HS - 0.7))
	for m in mouths:
		if m["level"] == level and (m["rect"] as Rect2).grow(3.0).has_point(foot):
			return
	if not decked(level, tile_at(foot.x, foot.y)):
		return
	var over := Vector3(-side, 0, 0) if along_v else Vector3(0, 0, -side)
	lamp(Vector3(foot.x, y, foot.y), over, tall, col, head, 1.0)


## A pole lamp at local foot (u, y, v), its arm over local direction `over`.
func lamp(foot: Vector3, over: Vector3, tall: float, col: Color, head: String, strength: float) -> void:
	var f := wp(foot)
	Props.post(self, "metal", f, 0.12, tall, 6, MIDT)
	var top := foot + Vector3(0, tall, 0)
	Props.beam(self, "metal", wp(top - Vector3(0, 0.1, 0)), wp(top + over * 2.2), 0.1, MIDT)
	lbox(head, top + over * 2.0 - Vector3(0, 0.15, 0), Vector3(0.7, 0.14, 0.7), MIDT, false, 0.0)
	solid(f + Vector3(0, 1.5, 0), AX, Vector3(0.3, 3.0, 0.3))
	light_at(wp(top + over * 2.3 - Vector3(0, 0.8, 0)), col, strength)
	lamps.append(foot)


# --- under the Midline -------------------------------------------------------------------------

## Beams along the street tiles' edges and round the blocks' column lines, pipes with hangers along the streets,
## stains under the pipe joints. Everything stays above MID - SLAB - 0.5 (the Sump keeps 12.5 m).
func _underside() -> void:
	var base := MID - SLAB
	for t: Vector2i in mid:
		var r := rect_of(t)
		var c := r.get_center()
		match kind(t):
			"vline", "uline":
				var along_v := kind(t) == "vline"
				var len := r.size.y if along_v else r.size.x
				for s in [-1.0, 1.0]:
					var o := Vector3(s * (HS - 0.3), 0, 0) if along_v else Vector3(0, 0, s * (HS - 0.3))
					var size := Vector3(0.6, 0.45, len) if along_v else Vector3(len, 0.45, 0.6)
					lbox("kd_under", Vector3(c.x, base - 0.225, c.y) + o, size, MIDT, false, 2.0, "", 4.0, true)
				var rr := own(c, 7)
				for s in [-1.0, 1.0]:
					if rr.randf() < 0.35:
						continue
					var o: float = s * 3.5 + rr.randf_range(-0.6, 0.6)
					var a := Vector3(c.x + o, base - 0.25, r.position.y) if along_v else Vector3(r.position.x, base - 0.25, c.y + o)
					var b := Vector3(c.x + o, base - 0.25, r.end.y) if along_v else Vector3(r.end.x, base - 0.25, c.y + o)
					var rad := rr.randf_range(0.1, 0.18)
					Props.pipe(self, "kd_rust", wp(a), wp(b), rad, 6, NEAR)
					for k in 4:
						var p := a.lerp(b, (float(k) + 0.5) / 4.0)
						Props.beam(self, "metal", wp(p), wp(Vector3(p.x, base, p.z)), 0.05, NEAR)
						if rr.randf() < 0.6:
							# A rust stain spreading on the slab over the joint, and a bead of water under the pipe.
							var sz := rr.randf_range(0.8, 2.2)
							flat("kd_stain", base - 0.01, Rect2(p.x - sz / 2.0, p.z - sz / 2.0, sz, sz), NEAR, false, sz)
							lbox("kd_water", p - Vector3(0, rad + 0.03, 0), Vector3(0.05, 0.05, 0.05), NEAR, false, 0.0)
			"block":
				if not Vector2i((t.x - 1) / 2, (t.y - 1) / 2) in Plan.KILN_WELLS:
					for k in 4:
						var inset := 3.0
						var u0 := r.position.x + inset
						var u1 := r.end.x - inset
						var v0 := r.position.y + inset
						var v1 := r.end.y - inset
						var seg: Array = [[Vector3(u0, 0, v0), Vector3(u1, 0, v0)], [Vector3(u1, 0, v0), Vector3(u1, 0, v1)],
							[Vector3(u1, 0, v1), Vector3(u0, 0, v1)], [Vector3(u0, 0, v1), Vector3(u0, 0, v0)]][k]
						var a: Vector3 = seg[0]
						var b: Vector3 = seg[1]
						var mc := (a + b) / 2.0
						var size := Vector3(absf(b.x - a.x) + 0.7, 0.45, absf(b.z - a.z) + 0.7)
						lbox("kd_under", Vector3(mc.x, base - 0.225, mc.z), size, MIDT, false, 2.0, "", 4.0, true)


## A caged work lamp under the slab (warm, dim): lights the Sump street below.
func _caged_lamp(under: Vector3) -> void:
	var p := under - Vector3(0, 0.3, 0)
	lbox("kd_warm", p, Vector3(0.45, 0.2, 0.45), MIDT, false, 0.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Props.beam(self, "metal", wp(under + Vector3(sx * 0.3, 0, sz * 0.3)), wp(p + Vector3(sx * 0.3, -0.15, sz * 0.3)), 0.03, NEAR)
	Props.beam(self, "metal", wp(p + Vector3(-0.3, -0.15, 0)), wp(p + Vector3(0.3, -0.15, 0)), 0.03, NEAR)
	Props.beam(self, "metal", wp(p + Vector3(0, -0.15, -0.3)), wp(p + Vector3(0, -0.15, 0.3)), 0.03, NEAR)
	light_at(wp(p - Vector3(0, 1.2, 0)), Color(1.0, 0.66, 0.35), 0.7)


# --- columns ------------------------------------------------------------------------------------

## A column at each plan.kiln_columns() spot: ground to the Midline's underside, on through the Midline to the
## Skyline's where the Skyline is over it. A column in a light well has a strut up to the deck's corner.
func _columns() -> void:
	for s: Vector2 in Plan.kiln_columns():
		var l := Plan.kiln_local(Vector3(s.x, 0.0, s.y))
		col_spots.append(l)
		var t := tile_at(l.x, l.y)
		var top := (SKY if sky.has(t) else MID) - SLAB
		var foot := Vector3(s.x, Plan.SUMP, s.y)
		Props.cyl(self, "concrete", foot, Plan.KILN_COL_R, top - Plan.SUMP, 12, FAR, 4.0, 3.0)
		lbox("kd_slab", Vector3(l.x, 0.25, l.y), Vector3(2.6, 0.5, 2.6), MIDT)
		lbox("kd_slab", Vector3(l.x, MID - SLAB - 0.2, l.y), Vector3(2.8, 0.4, 2.8), MIDT, false, 2.0, "", 2.5, true)
		if top > SKY - 2.0:
			lbox("kd_slab", Vector3(l.x, SKY - SLAB - 0.2, l.y), Vector3(2.8, 0.4, 2.8), MIDT, false, 2.0, "", 2.5, true)
		# A band of hazard paint and a stencilled number band low down: reads as infrastructure from the Sump.
		Props.cyl(self, "neon2", foot + Vector3(0, 2.6, 0), Plan.KILN_COL_R + 0.02, 0.12, 12, MIDT, 0.0, 1.0)
		var b := Vector2i((t.x - 1) / 2, (t.y - 1) / 2)
		if t.x % 2 != 0 and t.y % 2 != 0 and b in Plan.KILN_WELLS:
			var r := rect_of(t)
			var cu := r.position.x if absf(l.x - r.position.x) < absf(l.x - r.end.x) else r.end.x
			var cv := r.position.y if absf(l.y - r.position.y) < absf(l.y - r.end.y) else r.end.y
			Props.beam(self, "kd_slab", wp(Vector3(l.x, MID - 5.0, l.y)), wp(Vector3(cu, MID - SLAB - 0.05, cv)), 0.5, FAR)
			Props.beam(self, "kd_slab", wp(Vector3(l.x, MID - SLAB - 0.22, l.y)), wp(Vector3(cu, MID - SLAB - 0.22, cv)), 0.4, FAR)
		solid(foot + Vector3(0, (top - Plan.SUMP) / 2.0, 0), AX, Vector3(1.6, top - Plan.SUMP, 1.6))


# --- lifts and courier points -------------------------------------------------------------------

func _lifts() -> void:
	var m: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), w.NEON[2]), w.face_uv(1, 1))
	for spec in LIFTS:
		var low: Vector3 = spec[1]
		var high: Vector3 = spec[2]
		var fl: Vector2 = (spec[3] as Vector2).normalized()
		var fh: Vector2 = (spec[4] as Vector2).normalized()
		var low_name := "the Sump" if low.y < 1.0 else "the Midline"
		var high_name := "the Midline" if high.y < SKY - 1.0 else "the Skyline"
		var lift_y_low := low.y + (0.0 if low.y < 1.0 else KERB_Y)
		var lift_y_high := high.y + KERB_Y
		_booth(Vector3(low.x, lift_y_low, low.z), fl, m, "E: Lift up to %s" % high_name,
			Vector3(high.x, lift_y_high + 0.1, high.z) + Vector3(fh.x, 0, fh.y) * 1.2, fh)
		_booth(Vector3(high.x, lift_y_high, high.z), fh, m, "E: Lift down to %s" % low_name,
			Vector3(low.x, lift_y_low + 0.1, low.z) + Vector3(fl.x, 0, fl.y) * 1.2, fl)


## One lift booth standing at local foot `l` facing local `f` (u, v); sends the player to local `to`.
func _booth(l: Vector3, f: Vector2, m: ShaderMaterial, text: String, to: Vector3, facing: Vector2) -> void:
	var pos := wp(l + Vector3(0, 1.2, 0))
	var booth: Node3D = w.box(Vector3.ZERO, Vector3(1.0, 2.4, 0.8), m, true, self)
	var fz := wd(Vector3(f.x, 0, f.y))
	booth.global_transform = Transform3D(Basis(Vector3.UP, atan2(fz.x, fz.z)), pos)
	booth.set_meta("tip", "transit")
	booth.set_meta("prompt", func() -> String: return text)
	var dest := wp(to)
	var fw := wd(Vector3(facing.x, 0, facing.y))
	booth.set_meta("action", func() -> void: w.teleport(dest, atan2(-fw.x, -fw.z)))
	lbox("neon2", l + Vector3(0, 2.45, 0), Vector3(1.05, 0.06, 1.05), MIDT, false, 0.0)
	light_at(pos + fz * 1.0 + Vector3(0, 1.0, 0), w.NEON[2], 0.5)


## Two drop points (KILN MIDLINE, KILN SKYLINE) and a courier terminal on the Midline, made the way the island's are.
func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	for place in [["KILN MIDLINE", Vector3(-137.0, MID + KERB_Y + 0.6, 55.0)], ["KILN SKYLINE", SkyDeck.DROP]]:
		var pos: Vector3 = wp(place[1])
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true, self)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		drops.append(place[0])
		light_at(pos + Vector3(0, 1.2, 0), green, 0.6)
	var amber: Color = w.NEON[2]
	var at := wp(Vector3(41.0, MID + KERB_Y + 0.8, 89.0))
	var terminal: Node3D = w.box(at, Vector3(1.0, 1.6, 1.0),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true, self)
	terminal.name = "KILN TERMINAL"
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", w.job_prompt)
	terminal.set_meta("action", w.take_job.bind(at))
	terminal.set_meta("gesture", "interact")
	light_at(at + Vector3(0, 1.4, 0), amber, 0.9)


# --- the phone's MAP -------------------------------------------------------------------------------

func map_shapes() -> Dictionary:
	var polys: Array = []
	for level in [1, 2]:
		var set := mid if level == 1 else sky
		var col := Color("3d3546") if level == 1 else Color("5b6f78")
		for t: Vector2i in set:
			var r := rect_of(t)
			var poly := PackedVector2Array()
			for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var p := Plan.kiln_world(c.x, c.y)
				poly.append(Vector2(p.x, p.z))
			polys.append([poly, col])
	var ls := Plan.kiln_world(0.0, 120.0)
	var lk := Plan.kiln_world(0.0, 0.0)
	return {"polys": polys, "lines": [], "labels": [[Vector2(ls.x, ls.z), "MIDLINE", Color("c89a7a")],
		[Vector2(lk.x, lk.z), "SKYLINE", Color("bfe9f0")]]}


func map_marks() -> Array:
	return [{"name": "KILN MIDLINE", "pos": wp(Vector3(-137.0, MID, 55.0))}, {"name": "KILN SKYLINE", "pos": wp(SkyDeck.DROP)}]


# --- commit ----------------------------------------------------------------------------------------

func _commit() -> void:
	var far := {}   # Vector3i group (x, z, level) -> {"st": {k: SurfaceTool}, "kids": {k: [MeshInstance3D]}, "centres": [Vector3]}
	for id in batches:
		var b: Dictionary = batches[id]
		var mats: Array = []
		var gid := Vector3i(floori(float(id.x) / MERGE), floori(float(id.y) / MERGE), id.z)
		if not far.has(gid):
			far[gid] = {"st": {}, "kids": {}, "centres": [], "level": b["level"]}
		far[gid]["centres"].append(b["centre"])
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
			m.set_shader_parameter("ambient", AMBIENT[b["level"]])
			var mi := MeshInstance3D.new()
			mi.mesh = (b["st"][k] as SurfaceTool).commit()
			mi.material_override = m
			if RANGE[tier] > 0.0:
				mi.visibility_range_end = RANGE[tier]
				mi.visibility_range_end_margin = 40.0
			add_child(mi)
			if tier == MIDT:
				var g: Dictionary = far[gid]
				if not g["st"].has(k):
					var fst := SurfaceTool.new()
					fst.begin(Mesh.PRIMITIVE_TRIANGLES)
					g["st"][k] = fst
					g["kids"][k] = []
				(g["st"][k] as SurfaceTool).append_from(mi.mesh, 0, Transform3D.IDENTITY)
				g["kids"][k].append(mi)
			mats.append(m)
		var faces: PackedVector3Array = b["faces"]
		if not faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			shape.backface_collision = true
			var cs := CollisionShape3D.new()
			cs.shape = shape
			b["body"].add_child(cs)
		parts.append({"mats": mats, "centre": b["centre"], "level": b["level"]})
	batches.clear()
	for gid in far:
		var g: Dictionary = far[gid]
		if g["st"].is_empty():
			continue
		var centre := Vector3.ZERO
		for c: Vector3 in g["centres"]:
			centre += c
		centre /= float(g["centres"].size())
		var mats: Array = []
		for k: String in g["st"]:
			var d: Dictionary = island.defs[k.get_slice("#", 0)]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			m.set_shader_parameter("ambient", AMBIENT[g["level"]])
			var mi := MeshInstance3D.new()
			mi.mesh = (g["st"][k] as SurfaceTool).commit()
			mi.material_override = m
			mi.visibility_range_begin = SWAP
			mi.visibility_range_end = RANGE[MIDT]
			mi.visibility_range_end_margin = 40.0
			add_child(mi)
			for kid: MeshInstance3D in g["kids"][k]:
				kid.visibility_parent = kid.get_path_to(mi)
			mi.set_meta("far_kids", g["kids"][k])   # garage_cut.gd unlinks them while it swaps a mesh
			mats.append(m)
		parts.append({"mats": mats, "centre": centre, "level": g["level"], "reach": AREA * MERGE * 0.71 + 30.0})
