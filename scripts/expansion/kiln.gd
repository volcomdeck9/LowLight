extends Node3D
## Kiln Stack's land and its ground level (piece 2 of the world expansion). The decks over it (the Midline at 14 m,
## the Skyline at 30 m, their columns and helices) are kiln_decks.gd; the two meet only through plan.gd.
##
## Everything is laid out in Kiln's own turned frame (plan.gd: local u along the grid's east-ish axis, v across it;
## `Plan.kiln_world` / `Plan.kiln_local`). The land is an ellipse of half-axes plan.KILN_LAND with a wobbly natural
## shore in the west (rubble bank, boulders), a concrete quay with bollards in the east (a small promontory where the
## "kiln ground east" portal street leaves for the causeway, with a gap in the wall) and a seawall parapet elsewhere.
##
## Roads, as on the Saltflats, are centreline polylines (local) and one smoothed distance field over them (`field`):
## each 4 m cell of the land is cut along its iso-lines into carriageway (island "road", y 0), pavement ("paving",
## Y_KERB) and lot ground (Y_YARD) with kerb faces along the cuts. The network: the KILN LOOP (an ellipse of half-axes
## LOOP_A x LOOP_B, 2+2 lanes of 3.5 m, curvature radius 115 m at its tightest), the grid streets on u = k * pitch
## (|k| <= 3) and v = k * pitch (|k| <= 2), each running loop to loop, and the v = 48 street on past the loop to the
## east portal. The plan.HELIX_SUMP blocks are paved flush with the carriageway out to the streets round them (no kerb
## for a helix foot to cross); they count as road.
##
## Buildings are kiln_ground.gd: the Kiln Sump under the Midline's footprint (tenements and stacked shacks, under
## 12.5 m), its night market, the courtyard markets in the light wells, and the outer streets. Batches per material
## per AREA square per visibility tier per zone (sump, well, outer: each its own base light); one collision body per
## area. Own RNG (SEED); draws nothing from the world's, the island's or the stalls'.

const Plan := preload("res://scripts/expansion/plan.gd")
const Tex := preload("res://scripts/textures.gd")
const FTex := preload("res://scripts/expansion/flats_tex.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Ground := preload("res://scripts/expansion/kiln_ground.gd")
const Sites := preload("res://scripts/story/sites.gd")

const SEED := 41723
const AREA := 120.0          # batches and collision bodies per AREA square (local frame)
const CELL := 4.0
const LANE := 3.0
const CARRIAGE := Plan.KILN_STREET / 2.0 - 2.0   # 6: 2+2 lanes of 3 m
const KERB := Plan.KILN_STREET / 2.0             # 8: with its 2 m pavements
const LOOP_A := 252.0        # the Kiln Loop's centreline: an ellipse in the local frame
const LOOP_B := 170.0
const LOOP_WIDEN := 1.0      # the loop's lanes are 3.5 m: its carriageway and pavements are 1 m wider each side
const FILLET := 6.0
const STEP := 3.0
const Y_KERB := 0.12
const Y_YARD := 0.04
const WALL_T := 1.2
const WALL_TOP := 1.0
const QUAY_TOP := 0.35
const WALL_FOOT := -2.6
const PORTAL_FACE := 282.0   # the east quay's face round the portal street (local u): 2 m past the portal (u 280), where
                             # the causeway from the Saltflats comes in at y -0.08 along v = 48
const SODIUM := Color(1.0, 0.6, 0.24)
const FAR := 0
const MID := 1
const NEAR := 2
const RANGE := [0.0, 700.0, 340.0]
## Far copies of the MID tier (18 Dec 2026): seen from further than SWAP, the MID batches of MERGE x MERGE areas are drawn
## as one mesh per material and zone (lit by the lights nearest the group's centre) instead of one per area, through
## Godot's visibility parents (the per-area meshes are the far copy's children). From the boulevard that is about 500
## fewer draws of Kiln, nearly all of them a sign or a shutter a few pixels wide in the smog.
const MERGE := 2
const SWAP := 320.0
const SUMP := 0              # zones: under the Midline's footprint, ...
const WELL := 1              # ... in a light well (open to the sky), ...
const OUTER := 2             # ... and the outer streets
const AMBIENTS := [Vector3(0.15, 0.13, 0.21), Vector3(0.22, 0.2, 0.31), Vector3(0.32, 0.29, 0.42)]
const SUMP_TOP := Plan.MIDLINE - Plan.SLAB - 0.5 - 0.2   # 12.3: everything under the deck stays below this
const HASH := 16.0
const REACH := 24.0

var w
var island
var rng := RandomNumberGenerator.new()
var coast_noise := FastNoiseLite.new()
var roads: Array = []        # {"name", "pts": PackedVector2Array (local), "closed", "fast", "widen"}
var seg_hash := {}
var helix_lots: Array = []   # [Vector2 centre (local), half]: paved flush, count as road
var deck_cells: Array = []   # Rect2 (local) of every Midline block with its streets: the deck's footprint
var batches := {}
var parts: Array = []
var wall: PackedVector2Array # the coast line (local), every ~3 m, closed
var ground                   # kiln_ground.gd
var lamps: Array = []        # lamp feet (local)
var counts := {}
var drop_names: Array = []
var ua := Vector3.ZERO       # world direction of local u
var va := Vector3.ZERO       # world direction of local v
var yaw := 0.0               # Props.box yaw that turns a box's x onto u and z onto v


func plan(world) -> void:
	w = world
	rng.seed = SEED
	coast_noise.seed = SEED + 1
	coast_noise.frequency = 0.012
	var a := deg_to_rad(Plan.KILN_ANGLE)
	ua = Vector3(cos(a), 0.0, sin(a))
	va = Vector3(-sin(a), 0.0, cos(a))
	yaw = -a
	for i in range(-6, 6):
		for j in range(-5, 5):
			if Plan.mid_block(i, j):
				deck_cells.append(Rect2(i * Plan.KILN_PITCH - KERB, j * Plan.KILN_PITCH - KERB,
					Plan.KILN_PITCH + KERB * 2.0, Plan.KILN_PITCH + KERB * 2.0))
	for c in Plan.HELIX_SUMP:
		helix_lots.append(block_centre(c))
	_plan_roads()
	_index()
	_plan_coast()


# --- frame -------------------------------------------------------------------------------

## World position of local (u, v) at height y.
func W(u: float, v: float, y := 0.0) -> Vector3:
	return Plan.kiln_world(u, v, y)


func Wq(q: Vector2, y := 0.0) -> Vector3:
	return Plan.kiln_world(q.x, q.y, y)


func L(p: Vector3) -> Vector2:
	return Plan.kiln_local(p)


## World direction of a local direction.
func dir3(d: Vector2) -> Vector3:
	return ua * d.x + va * d.y


static func block_centre(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * Plan.KILN_PITCH, (c.y + 0.5) * Plan.KILN_PITCH)


## The buildable square of block c (local): between the pavements.
static func block_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * Plan.KILN_PITCH + KERB, c.y * Plan.KILN_PITCH + KERB, Plan.KILN_PITCH - KERB * 2.0,
		Plan.KILN_PITCH - KERB * 2.0)


# --- the coast -----------------------------------------------------------------------------

## How natural (rubble shore, wobbling) the coast is at local angle t: 1 in the west, 0 elsewhere.
static func natural(t: float) -> float:
	var x := clampf((-0.45 - cos(t)) / 0.25, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## The coast's distance from the centre at local angle t.
func coast_r(t: float) -> float:
	var c := cos(t)
	var s := sin(t)
	var re := 1.0 / sqrt(c * c / (Plan.KILN_LAND.x * Plan.KILN_LAND.x) + s * s / (Plan.KILN_LAND.y * Plan.KILN_LAND.y))
	var nat := natural(t)
	if nat > 0.0:
		re *= 1.0 + coast_noise.get_noise_2d(c * re, s * re) * 0.05 * nat
	if c > 0.8:
		# The east promontory: a straight quay face at u = PORTAL_FACE round the portal street (v = 48).
		var vf := PORTAL_FACE * s / c
		var k := 1.0 - clampf((absf(vf - 48.0) - 20.0) / 18.0, 0.0, 1.0)
		if k > 0.0:
			re = lerpf(re, maxf(re, PORTAL_FACE / c), k * k * (3.0 - 2.0 * k))
	return re


## Roughly how far outside the coast a local point is, in metres (negative on the land).
func edge(q: Vector2) -> float:
	return q.length() - coast_r(atan2(q.y, q.x))


func inside(p: Vector3) -> bool:
	return edge(L(p)) <= 0.0


func _plan_coast() -> void:
	var raw := PackedVector2Array()
	for k in 3000:
		var t := TAU * float(k) / 3000.0
		raw.append(Vector2.from_angle(t) * coast_r(t))
	wall = PackedVector2Array([raw[0]])
	var acc := 0.0
	for k in range(1, raw.size()):
		acc += raw[k].distance_to(raw[k - 1])
		if acc >= STEP:
			wall.append(raw[k])
			acc = 0.0


## "natural", "quay" or "wall" for the coast at local point q.
func coast_kind(q: Vector2) -> String:
	var t := atan2(q.y, q.x)
	if natural(t) > 0.5:
		return "natural"
	if cos(t) > 0.64:
		return "quay"
	return "wall"


## The gap in the coast where the causeway from the Saltflats lands (the "kiln ground east" portal street).
static func portal_gap(q: Vector2) -> bool:
	return q.x > 262.0 and absf(q.y - 48.0) < KERB + 4.0


# --- the deck's footprint ------------------------------------------------------------------

## True under the Midline's footprint (every decked block with the streets round it; wells and helix blocks included).
func under_deck(q: Vector2) -> bool:
	for r: Rect2 in deck_cells:
		if r.has_point(q):
			return true
	return false


## Distance from a local rectangle to the Midline's footprint (0 if they touch).
func deck_dist(rect: Rect2) -> float:
	var best := INF
	for r: Rect2 in deck_cells:
		var dx := maxf(0.0, maxf(r.position.x - rect.end.x, rect.position.x - r.end.x))
		var dz := maxf(0.0, maxf(r.position.y - rect.end.y, rect.position.y - r.end.y))
		best = minf(best, Vector2(dx, dz).length())
	return best


static func well_at(q: Vector2) -> bool:
	for c in Plan.KILN_WELLS:
		if block_rect(c).grow(0.5).has_point(q):
			return true
	return false


func zone_of(q: Vector2) -> int:
	if well_at(q):
		return WELL
	if under_deck(q):
		return SUMP
	return OUTER


# --- the roads -----------------------------------------------------------------------------

func _plan_roads() -> void:
	var P := Plan.KILN_PITCH
	# The Kiln Loop: the ellipse sampled finely, then every ~STEP metres along it.
	var raw := PackedVector2Array()
	for k in 4000:
		var t := TAU * float(k) / 4000.0
		raw.append(Vector2(cos(t) * LOOP_A, sin(t) * LOOP_B))
	var loop := PackedVector2Array([raw[0]])
	var acc := 0.0
	for k in range(1, raw.size()):
		acc += raw[k].distance_to(raw[k - 1])
		if acc >= STEP:
			loop.append(raw[k])
			acc = 0.0
	_add("kiln loop", loop, true, true, LOOP_WIDEN)
	for k in range(-3, 4):
		var u := k * P
		var vend := LOOP_B * sqrt(1.0 - pow(u / LOOP_A, 2))
		var pts := PackedVector2Array()
		_append_line(pts, Vector2(u, -vend), Vector2(u, vend), true)
		_add("kiln u %d" % int(u), pts, false, false, 0.0)
	for k in range(-2, 3):
		var v := k * P
		var uend := LOOP_A * sqrt(1.0 - pow(v / LOOP_B, 2))
		var pts := PackedVector2Array()
		var far := PORTAL_FACE + 2.0 if k == 1 else uend
		_append_line(pts, Vector2(-uend, v), Vector2(far, v), true)
		_add("kiln ground east" if k == 1 else "kiln v %d" % int(v), pts, false, false, 0.0)


func _append_line(out: PackedVector2Array, a: Vector2, b: Vector2, first: bool) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / STEP))
	for m in range(0 if first else 1, n + 1):
		out.append(a.lerp(b, float(m) / float(n)))


func _add(name: String, pts: PackedVector2Array, closed: bool, fast: bool, widen: float) -> void:
	roads.append({"name": name, "pts": pts, "closed": closed, "fast": fast, "widen": widen})


func _index() -> void:
	for ri in roads.size():
		var pts: PackedVector2Array = roads[ri]["pts"]
		var n := pts.size() if roads[ri]["closed"] else pts.size() - 1
		for k in n:
			var a := pts[k]
			var b := pts[(k + 1) % pts.size()]
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(REACH, REACH)
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(REACH, REACH)
			for i in range(floori(lo.x / HASH), floori(hi.x / HASH) + 1):
				for j in range(floori(lo.y / HASH), floori(hi.y / HASH) + 1):
					var id := Vector2i(i, j)
					if not seg_hash.has(id):
						seg_hash[id] = []
					seg_hash[id].append([ri, a, b])


## Each nearby road's distance from q, less its widening: road index -> metres.
func _near(q: Vector2) -> Dictionary:
	var out := {}
	for s in seg_hash.get(Vector2i(floori(q.x / HASH), floori(q.y / HASH)), []):
		var a: Vector2 = s[1]
		var b: Vector2 = s[2]
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var ri: int = s[0]
		var d: float = q.distance_to(a + ab * t) - roads[ri]["widen"]
		if d < out.get(ri, INF):
			out[ri] = d
	return out


## The helix lots' term: CARRIAGE at the edge of the square that reaches the streets' carriageways, less inside.
func _helix_term(q: Vector2) -> float:
	var res := REACH
	var half := Plan.KILN_PITCH / 2.0 - CARRIAGE
	for c: Vector2 in helix_lots:
		var d := (q - c).abs() - Vector2(half, half)
		var sd := Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0)
		res = minf(res, sd + CARRIAGE)
	return res


## The network's distance field at local q: a smooth union of every road's (widened) distance and the helix lots.
func field(q: Vector2) -> float:
	var res := REACH
	var near_roads := _near(q)
	for ri in near_roads:
		res = _smin(res, near_roads[ri], FILLET)
	return minf(res, _helix_term(q))


## The plain distance to the nearest centreline other than road `skip`, the helix lots counted (REACH far away).
func other(q: Vector2, skip: int) -> float:
	var res := _helix_term(q)
	var near_roads := _near(q)
	for ri in near_roads:
		if ri != skip:
			res = minf(res, near_roads[ri])
	return res


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## True on a carriageway (or within `pad` metres of one). roads.gd keeps highway columns off these.
func on_road(p: Vector3, pad := 0.0) -> bool:
	var q := L(p)
	return edge(q) <= 0.0 and field(q) < CARRIAGE + pad


# --- queries (outlands.gd) -----------------------------------------------------------------

func land_at(p: Vector3) -> float:
	return 0.0 if inside(p) else NAN


func deck_at(_p: Vector3) -> float:
	return NAN


## The ground level's footprint: the land, up to under the Midline (the decks district answers above that).
func covers(p: Vector3) -> bool:
	return p.y < Plan.MIDLINE - 4.0 and inside(p)


func safe_at(p: Vector3) -> bool:
	return absf(p.y) < 1.0 and edge(L(p)) < -WALL_T - 1.0


## Where a summoned vehicle goes: the outside lane of the nearest road a few metres ahead, clear of junctions,
## helix lots, other vehicles and low decks. [position, direction] or [].
func summon_spot(at: Vector3, facing: Vector3, car) -> Array:
	var p2 := L(at)
	var f2 := Vector2(facing.dot(ua), facing.dot(va))
	var best_ri := -1
	var best_k := -1
	var best_d := INF
	for ri in roads.size():
		var pts: PackedVector2Array = roads[ri]["pts"]
		for k in pts.size():
			var d := pts[k].distance_squared_to(p2)
			if d < best_d:
				best_d = d
				best_ri = ri
				best_k = k
	if best_ri < 0 or sqrt(best_d) > 260.0:
		return []
	var pts: PackedVector2Array = roads[best_ri]["pts"]
	var closed: bool = roads[best_ri]["closed"]
	var widen: float = roads[best_ri]["widen"]
	var n := pts.size()
	var tangent := func(k: int) -> Vector2:
		var a := pts[posmod(k - 1, n)] if closed else pts[maxi(k - 1, 0)]
		var b := pts[posmod(k + 1, n)] if closed else pts[mini(k + 1, n - 1)]
		return (b - a).normalized()
	var dir: Vector2 = tangent.call(best_k)
	var forward := dir.dot(f2) >= 0.0
	for slide in [2, 3, 1, 4, -1, 5, -2, 6, -3, 8, -5, 10, -7, 13, 16, 20]:
		var k: int = best_k + int(slide) * (1 if forward else -1)
		if closed:
			k = posmod(k, n)
		elif k < 0 or k >= n:
			continue
		var t: Vector2 = tangent.call(k) * (1.0 if forward else -1.0)
		var right := Vector2(-t.y, t.x)
		# The local frame is a rotation of the world's: right-hand in it is right-hand in the world.
		var lane := (CARRIAGE + widen) - (LANE + widen / 2.0) / 2.0
		var spot2 := pts[k] + right * lane
		var spot := Wq(spot2)
		if other(spot2, best_ri) < KERB + 6.0 or edge(spot2) > -KERB - 4.0:
			continue
		if w.roads != null and w.roads.blocks_street(spot):
			continue
		var clear := Vector2(spot.x - at.x, spot.z - at.z).length() > 3.0 or at.y > 6.0
		for o in w.cars:
			if o != car and o.global_position.distance_to(spot) < 5.0:
				clear = false
		if clear:
			return [spot, dir3(t)]
	return []


func _world_line(pts: PackedVector2Array, closed: bool, every: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	for k in range(0, pts.size(), every):
		var p := Wq(pts[k])
		line.append(Vector2(p.x, p.z))
	var e := Wq(pts[0] if closed else pts[pts.size() - 1])
	line.append(Vector2(e.x, e.z))
	return line


func _world_rect(r: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var p := Wq(c)
		out.append(Vector2(p.x, p.z))
	return out


## The phone's MAP: shapes in world metres (see saltflats.gd).
func map_shapes() -> Dictionary:
	var polys: Array = []
	var outline := PackedVector2Array()
	for k in range(0, wall.size(), 4):
		var p := Wq(wall[k])
		outline.append(Vector2(p.x, p.z))
	polys.append([outline, Color("33302a")])
	for r: Rect2 in deck_cells:
		polys.append([_world_rect(r), Color("241c18")])
	for c in Plan.KILN_WELLS:
		polys.append([_world_rect(block_rect(c)), Color("3a2c22")])
	var lines: Array = []
	for r in roads:
		lines.append([_world_line(r["pts"], r["closed"], 3), Color("5ce1f0") if r["fast"] else Color("9a917c"),
			2.0 if r["fast"] else 1.5])
	var lab := func(u: float, v: float) -> Vector2:
		var p := W(u, v)
		return Vector2(p.x, p.z)
	var labels: Array = [[lab.call(-60.0, -185.0), "KILN STACK", Color("c8b98f")],
		[lab.call(-40.0, -60.0), "KILN SUMP", Color("b0805a")],
		[lab.call(150.0, 190.0), "KILN LOOP", Color("5ce1f0")]]
	return {"polys": polys, "lines": lines, "labels": labels}


func map_bounds() -> Rect2:
	var r := Rect2(Vector2(W(0, 0).x, W(0, 0).z), Vector2.ZERO)
	for k in range(0, wall.size(), 8):
		var p := Wq(wall[k])
		r = r.expand(Vector2(p.x, p.z))
	return r


func map_marks() -> Array:
	var t := deg_to_rad(-40.0)
	var market := block_centre(Ground.MARKET)
	return [
		{"name": "KILN LOOP", "pos": W(cos(t) * LOOP_A, sin(t) * LOOP_B)},
		{"name": "KILN SUMP", "pos": W(-24.0, Plan.KILN_PITCH)},
		{"name": "KILN NIGHT MARKET", "pos": W(market.x, market.y - Plan.KILN_PITCH / 2.0)},
		{"name": "KILN EAST QUAY", "pos": W(PORTAL_FACE - 20.0, Plan.KILN_PITCH)},
	]


# --- building ------------------------------------------------------------------------------

func build() -> void:
	island = w.island
	var t0 := Time.get_ticks_msec()
	_materials()
	_ground()
	_coast()
	_markings()
	_lamps()
	ground = Ground.new()
	ground.build(self)
	_courier_points()
	_commit()
	_vents.call_deferred()
	if OS.get_environment("LOWLIGHT_KILN_STATS") != "":
		print("KILN: built in %d ms, triangles far %d mid %d near %d, parts %d, lights %d, %s" % [
			Time.get_ticks_msec() - t0, counts.get(FAR, 0), counts.get(MID, 0), counts.get(NEAR, 0), parts.size(),
			ground.lights + lamps.size(), ground.built])


func light() -> void:
	for p in parts:
		island._light_materials(p["mats"], p["centre"], p.get("reach", AREA * 0.71 + 24.0), w.MAX_LIGHTS)


func _materials() -> void:
	var yard: Texture2D = FTex.get_tex("yard")
	island._def("kn_yard", yard)
	island._def("kn_dirt", yard, 0.0, Color(0.62, 0.55, 0.48))
	island._def("kn_waste", yard, 0.0, Color(0.7, 0.68, 0.6))
	island._def("kn_corrugated", FTex.get_tex("corrugated"))
	island._def("kn_rock", Tex.Hd.gritted(Tex.noise(rng, Color(0.2, 0.19, 0.18), 0.12), "wall"))
	island._def("kn_amber", Tex.Hd.gritted(Tex.noise(rng, Color(0.78, 0.6, 0.18), 0.06), "paint"))
	island._def("kn_sodium", Tex.noise(rng, Color(1.0, 0.66, 0.32), 0.0), 1.0)
	island._def("kn_bulb", Tex.noise(rng, Color(1.0, 0.72, 0.42), 0.0), 1.0)
	island._def("kn_fire", Tex.noise(rng, Color(1.0, 0.45, 0.12), 0.1), 1.0)
	island._def("kn_dark", Tex.Hd.gritted(Tex.noise(rng, Color(0.08, 0.08, 0.09), 0.04), "metal"))
	island._def("kn_water", Tex.water(rng), 0.0, Color(0.6, 0.6, 0.7))
	island._def("kn_drip", Tex.noise(rng, Color(0.55, 0.62, 0.7), 0.05), 0.25)
	island._def("kn_shutter", Tex.shutter(rng, Color(0.40, 0.41, 0.44), true))
	island._def("kn_shutter2", Tex.shutter(rng, Color(0.36, 0.30, 0.22), false))
	island._def("kn_glow", Tex.noise(rng, Color(1.0, 0.82, 0.55), 0.04), 0.8)
	if not island.defs.has("hazard"):
		island._def("hazard", Tex.hazard(rng))


## The batch for material `key` at world point p, in tier `tier` (area and zone from p).
func batch(key: String, p: Vector3, tier := FAR) -> SurfaceTool:
	var q := L(p)
	var b := area(q)
	var k := "%s#%d#%d" % [key, tier, zone_of(q)]
	if not b["st"].has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		b["st"][k] = st
	return b["st"][k]


func area(q: Vector2) -> Dictionary:
	var id := Vector2i(floori(q.x / AREA), floori(q.y / AREA))
	if not batches.has(id):
		var body := StaticBody3D.new()
		body.name = "KilnArea%d_%d" % [id.x, id.y]
		add_child(body)
		batches[id] = {"st": {}, "body": body, "centre": W((id.x + 0.5) * AREA, (id.y + 0.5) * AREA)}
	return batches[id]


## A collision box (world centre, world axes).
func solid(centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	area(L(centre))["body"].add_child(cs)


func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua_: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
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
	for v in [[a, ua_], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


func light_at(pos: Vector3, col: Color, strength := 1.0) -> void:
	island._light(pos, col, strength)


func _count(tier: int, tris: int) -> void:
	counts[tier] = counts.get(tier, 0) + tris


# --- the ground ----------------------------------------------------------------------------

## The land, cell by cell in the local frame, cut along the coast and the road field's iso-lines.
func _ground() -> void:
	var u0 := -Plan.KILN_LAND.x - 12.0
	var v0 := -Plan.KILN_LAND.y - 12.0
	var nu := ceili((Plan.KILN_LAND.x * 2.0 + 24.0) / CELL)
	var nv := ceili((Plan.KILN_LAND.y * 2.0 + 24.0) / CELL)
	var vals: Array[Vector4] = []
	vals.resize((nu + 1) * (nv + 1))
	for i in nu + 1:
		for j in nv + 1:
			var q := Vector2(u0 + i * CELL, v0 + j * CELL)
			var g := edge(q)
			vals[i * (nv + 1) + j] = Vector4(q.x, q.y, field(q) if g < CELL * 2.0 else REACH, g)
	var rows := {}
	for i in nu:
		for j in nv:
			var a := vals[i * (nv + 1) + j]
			var b := vals[(i + 1) * (nv + 1) + j]
			var c := vals[(i + 1) * (nv + 1) + j + 1]
			var d := vals[i * (nv + 1) + j + 1]
			if a.w > 0.0 and b.w > 0.0 and c.w > 0.0 and d.w > 0.0:
				continue
			for t in [[a, b, c], [a, c, d]]:
				var poly: Array = t
				if poly[0].w >= 0.0 or poly[1].w >= 0.0 or poly[2].w >= 0.0:
					poly = _split(poly, 3, 0.0)[0]
				_surface(poly)
			# Collision on a grid of half cells, so it ends within a metre and a half of the coast.
			for hi in 2:
				for hj in 2:
					var mid := Vector2(u0 + (i + 0.25 + 0.5 * hi) * CELL, v0 + (j + 0.25 + 0.5 * hj) * CELL)
					if edge(mid) < 0.0:
						var id := Vector2i(floori(mid.x / AREA), floori(mid.y / AREA))
						var row := j * 2 + hj
						if not rows.has(id):
							rows[id] = {}
						if not rows[id].has(row):
							rows[id][row] = []
						rows[id][row].append(mid.x)
	_ground_collision(rows, v0)


func _split(poly: Array, idx: int, t: float) -> Array:
	var lo: Array = []
	var hi: Array = []
	var cut: Array = []
	var n := poly.size()
	for k in n:
		var a: Vector4 = poly[k]
		var b: Vector4 = poly[(k + 1) % n]
		var va_ := a[idx] - t
		var vb := b[idx] - t
		if va_ < 0.0:
			lo.append(a)
		else:
			hi.append(a)
		if (va_ < 0.0) != (vb < 0.0):
			var m := a.lerp(b, va_ / (va_ - vb))
			m[idx] = t
			lo.append(m)
			hi.append(m)
			cut.append(Vector2(m.x, m.y))
	return [lo, hi, cut]


## The lot ground's material at local q: dirt in the Sump, gravel by the natural shore, concrete elsewhere.
func _lot_key(q: Vector2) -> String:
	if under_deck(q) and not well_at(q):
		return "kn_dirt"
	if natural(atan2(q.y, q.x)) > 0.3 and edge(q) > -26.0:
		return "kn_waste"
	return "kn_yard"


func _surface(poly: Array) -> void:
	if poly.size() < 3:
		return
	var lo := INF
	var hi := -INF
	var cq := Vector2.ZERO
	for v: Vector4 in poly:
		lo = minf(lo, v.z)
		hi = maxf(hi, v.z)
		cq += Vector2(v.x, v.y)
	cq /= float(poly.size())
	var yard := _lot_key(cq)
	if lo >= KERB:
		_flat(poly, yard, Y_YARD, 8.0)
		return
	if hi < CARRIAGE:
		_flat(poly, "road", 0.0, 4.0)
		return
	var s1 := _split(poly, 2, CARRIAGE)
	_flat(s1[0], "road", 0.0, 4.0)
	var s2 := _split(s1[1], 2, KERB)
	_flat(s2[0], "paving", Y_KERB, 4.0)
	_flat(s2[1], yard, Y_YARD, 8.0)
	_kerb_face(s1[2], s1[0], 0.0, Y_KERB)
	_kerb_face(s2[2], s2[1], Y_YARD, Y_KERB)


func _flat(poly: Array, key: String, y: float, tile: float) -> void:
	if poly.size() < 3:
		return
	var c := Vector2.ZERO
	for v: Vector4 in poly:
		c += Vector2(v.x, v.y)
	var st := batch(key, Wq(c / float(poly.size()), y))
	var p0: Vector4 = poly[0]
	for k in range(1, poly.size() - 1):
		var p1: Vector4 = poly[k]
		var p2: Vector4 = poly[k + 1]
		tri(st, W(p0.x, p0.y, y), W(p1.x, p1.y, y), W(p2.x, p2.y, y),
			Vector2(p0.x, p0.y) / tile, Vector2(p1.x, p1.y) / tile, Vector2(p2.x, p2.y) / tile, Vector3.UP)
		_count(FAR, 1)


func _kerb_face(cut: Array, low: Array, y0: float, y1: float) -> void:
	if cut.size() != 2 or low.size() < 3:
		return
	var a: Vector2 = cut[0]
	var b: Vector2 = cut[1]
	if a.distance_to(b) < 0.02:
		return
	var mid := Vector2.ZERO
	for v: Vector4 in low:
		mid += Vector2(v.x, v.y)
	mid /= float(low.size())
	var n := Vector2(-(b - a).y, (b - a).x).normalized()
	if n.dot(mid - a) < 0.0:
		n = -n
	var st := batch("paving", Wq(a))
	var l := a.distance_to(b) / 4.0
	var q := [W(a.x, a.y, y0), W(b.x, b.y, y0), W(b.x, b.y, y1), W(a.x, a.y, y1)]
	var uv := [Vector2(0, 0.06), Vector2(l, 0.06), Vector2(l, 0), Vector2(0, 0)]
	var f := dir3(n)
	tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], f)
	tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], f)
	_count(FAR, 2)


## Per area, one box per run of solid half cells along each local row, top at y = 0, turned with the frame.
func _ground_collision(rows: Dictionary, v0: float) -> void:
	var axes := Basis(Vector3.UP, yaw)
	for id in rows:
		for row in rows[id]:
			var us: Array = rows[id][row]
			us.sort()
			var start: float = us[0]
			var last: float = us[0]
			for k in range(1, us.size() + 1):
				var u: float = us[k] if k < us.size() else INF
				if u - last > CELL * 0.75:
					var v := v0 + (float(row) + 0.5) * CELL / 2.0
					var lo := start - CELL / 4.0
					var hi := last + CELL / 4.0
					solid(W((lo + hi) / 2.0, v, -0.5), axes, Vector3(hi - lo, 1.0, CELL / 2.0 + 0.04))
					start = u
				last = u


# --- the coast -----------------------------------------------------------------------------

func _quad(st: SurfaceTool, q: Array, uv: Array, facing: Vector3) -> void:
	tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], facing)
	tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], facing)


## The coast: a parapet (seawall), a low quay edge with bollards (east) or a rubble bank with boulders (the natural
## west shore), each with an invisible wall above it so nothing drives off, except at the portal's gap.
func _coast() -> void:
	var n := wall.size()
	for k in n:
		var a := wall[k]
		var b := wall[(k + 1) % n]
		var mid2 := (a + b) / 2.0
		var t := (b - a).normalized()
		var out := Vector2(t.y, -t.x)
		if edge(mid2 + out * 2.0) < edge(mid2):
			out = -out
		var kind := coast_kind(mid2)
		var gap := portal_gap(mid2)
		var kept := not Sites.keep_clear(Rect2(mid2 - Vector2.ONE, Vector2(2.0, 2.0)))   # a story site's own shore
		var A := W(a.x, a.y)
		var B := W(b.x, b.y)
		var o3 := dir3(out)
		var l := a.distance_to(b) / 2.0
		var foot := Vector3(0.0, WALL_FOOT, 0.0)
		var st := batch("kn_rock" if kind == "natural" else "concrete", A)
		if kind == "natural":
			# A rubble bank falling into the water, boulders along its top now and then.
			var oa := A + o3 * 4.5
			var ob := B + o3 * 4.5
			_quad(st, [A, B, ob + foot, oa + foot], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 1.6), Vector2(0, 1.6)], o3 + Vector3(0, 1.6, 0))
			_count(FAR, 2)
			if k % 3 == 0 and not kept:
				var r := Props._own(a)
				var s := Vector3(r.randf_range(1.0, 2.4), r.randf_range(0.7, 1.5), r.randf_range(1.0, 2.0))
				var axes := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.3, 0.3))
				Props.part(self, "kn_rock", A + o3 * r.randf_range(0.3, 2.0) + Vector3(0.0, s.y * 0.2, 0.0), axes, s, MID, false, 2.0)
		else:
			# In the portal's gap the quay is flush (top 0): the causeway's deck runs in over it.
			var top := 0.0 if gap else (QUAY_TOP if kind == "quay" else WALL_TOP)
			var IA := A - o3 * WALL_T
			var IB := B - o3 * WALL_T
			var up := Vector3(0.0, top, 0.0)
			_quad(st, [A + foot, B + foot, B + up, A + up], [Vector2(0, (top - WALL_FOOT) / 2.0), Vector2(l, (top - WALL_FOOT) / 2.0), Vector2(l, 0), Vector2(0, 0)], o3)
			_quad(st, [A + up, B + up, IB + up, IA + up], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.6), Vector2(0, 0.6)], Vector3.UP)
			_quad(st, [IA, IB, IB + up, IA + up], [Vector2(0, top / 2.0), Vector2(l, top / 2.0), Vector2(l, 0), Vector2(0, 0)], -o3)
			_count(FAR, 6)
			if gap:
				continue
			if kind == "quay":
				if k % 6 == 0:
					var bp := (IA + A) / 2.0 + up
					Props.post(self, "kn_dark", bp, 0.32, 0.7, 8, NEAR)
					Props.post(self, "kn_dark", bp + Vector3(0.0, 0.7, 0.0), 0.42, 0.12, 8, NEAR)
			elif k % 3 == 0:
				# A fitting every 9 m; one in three a small sodium lamp, the rest dark (30 Nov).
				Props.box(self, "lamp" if k % 9 == 0 else "metal", (A + B) / 2.0 + Vector3(0.0, top + 0.04, 0.0) - o3 * WALL_T / 2.0, Vector3(0.25, 0.08, 0.25), 0.0, MID, false, 0.0)
		if gap or kept:
			continue
		var axes2 := Basis(dir3(t), Vector3.UP, dir3(t).cross(Vector3.UP))
		solid((A + B) / 2.0 - o3 * WALL_T / 2.0 + Vector3(0.0, 2.0, 0.0), axes2, Vector3(a.distance_to(b) + 0.4, 6.0, WALL_T))


# --- markings and lamps ---------------------------------------------------------------------

func _markings() -> void:
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		var pts: PackedVector2Array = r["pts"]
		var closed: bool = r["closed"]
		var c: float = CARRIAGE + r["widen"]
		var lane: float = c / 2.0
		var n := pts.size()
		var normals := PackedVector2Array()
		for k in n:
			var a := pts[posmod(k - 1, n)] if closed else pts[maxi(k - 1, 0)]
			var b := pts[posmod(k + 1, n)] if closed else pts[mini(k + 1, n - 1)]
			var t := (b - a).normalized()
			normals.append(Vector2(-t.y, t.x))
		var span := n if closed else n - 1
		for k in span:
			var k2 := (k + 1) % n
			var mid := (pts[k] + pts[k2]) / 2.0
			if other(mid, ri) < KERB + 1.5 + r["widen"] or edge(mid) > -KERB:
				continue
			var strips: Array = [[c - 0.35, 0.15, "marking"], [-(c - 0.35), 0.15, "marking"],
				[0.2, 0.12, "kn_amber"], [-0.2, 0.12, "kn_amber"]]
			if k % 3 == 0:
				strips.append([lane, 0.14, "marking"])
				strips.append([-lane, 0.14, "marking"])
			for s in strips:
				_strip(pts[k], pts[k2], normals[k], normals[k2], s[0], s[1], s[2])


func _strip(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, off: float, wd: float, key: String) -> void:
	var y := 0.015
	var a0 := a + na * (off - wd / 2.0)
	var a1 := a + na * (off + wd / 2.0)
	var b0 := b + nb * (off - wd / 2.0)
	var b1 := b + nb * (off + wd / 2.0)
	var q := [W(a0.x, a0.y, y), W(b0.x, b0.y, y), W(b1.x, b1.y, y), W(a1.x, a1.y, y)]
	var st := batch(key, q[0], MID)
	_quad(st, q, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.UP)
	_count(MID, 2)


## Lamps alternating sides of every road: tall sodium lamps on the loop and the outer streets, short dim warm ones in
## the Sump (fewer of them), none where a highway deck passes low.
func _lamps() -> void:
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		var pts: PackedVector2Array = r["pts"]
		var every := 44.0 if r["fast"] else 40.0
		var n := pts.size()
		var acc := every / 2.0
		var side := 1.0
		for k in range(1, n):
			acc += pts[k].distance_to(pts[k - 1])
			if acc < every:
				continue
			var t := (pts[k] - pts[k - 1]).normalized()
			var nrm := Vector2(-t.y, t.x) * side
			var foot: Vector2 = pts[k] + nrm * (KERB + float(r["widen"]) - 1.0)
			if other(foot, ri) < KERB + 5.0 or edge(foot) > -4.0:
				continue
			acc = 0.0
			side = -side
			var sump := under_deck(foot) and not well_at(foot)
			if sump and (k / 6) % 2 == 0:
				continue
			_lamp(foot, -nrm, sump)


func _lamp(foot2: Vector2, over2: Vector2, sump: bool) -> void:
	var foot := Wq(foot2, Y_KERB)
	if w.roads != null:
		var deck: float = w.roads.deck_height(foot, 1.5)
		if not is_nan(deck) and deck < 13.0:
			return
	var over := dir3(over2)
	var tall := 5.2 if sump else 9.0
	for c: Rect2 in Ground.CORRIDORS:
		if c.has_point(foot2):
			tall = minf(tall, 6.5)   # under the north bridge and the east highway: nothing over ~8 m
	Props.post(self, "metal", foot, 0.12 if sump else 0.13, tall, 6, MID)
	var head := foot + Vector3(0.0, tall, 0.0)
	var reach := 1.4 if sump else 2.4
	Props.beam(self, "metal", head - Vector3(0.0, 0.1, 0.0), head + over * reach, 0.1, MID)
	Props.box(self, "kn_bulb" if sump else "kn_sodium", head + over * (reach - 0.2) - Vector3(0.0, 0.18, 0.0),
		Vector3(0.45, 0.16, 0.45) if sump else Vector3(0.6, 0.16, 0.6), atan2(over.x, over.z), MID, false, 0.0)
	solid(foot + Vector3(0.0, 1.5, 0.0), Basis.IDENTITY, Vector3(0.3, 3.0, 0.3))
	if sump:
		light_at(head + over * reach - Vector3(0.0, 0.8, 0.0), Color(1.0, 0.62, 0.34), 0.45)
	else:
		light_at(head + over * 2.6 - Vector3(0.0, 0.9, 0.0), SODIUM, 1.0)
	lamps.append(foot2)


# --- courier points ---------------------------------------------------------------------------

## Two drop points (a Sump pavement, the east quay) and a terminal on an outer street, made as the Saltflats make
## theirs so they join the courier work.
func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var P := Plan.KILN_PITCH
	# On the pavement of the v = 48 street (block (-1, 1)'s side), and on the promontory's quay by the portal street.
	var sump := Ground.SUMP_DROP
	var quay := Vector2(PORTAL_FACE - 14.0, P - KERB - 4.5)
	for place in [["KILN SUMP", sump], ["KILN EAST QUAY", quay]]:
		var q: Vector2 = place[1]
		var pos := Wq(q, 0.6)
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true, self)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		drop_names.append(place[0])
		light_at(pos + Vector3(0.0, 1.6, 0.0), green, 0.6)
	var amber: Color = w.NEON[2]
	var at := Wq(Ground.TERMINAL, 0.8)
	var terminal: Node3D = w.box(at, Vector3(1.0, 1.6, 1.0),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true, self)
	terminal.name = "KILN TERMINAL"
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", w.job_prompt)
	terminal.set_meta("action", w.take_job.bind(at))
	terminal.set_meta("gesture", "interact")
	light_at(at + Vector3(0.0, 1.6, 0.0), amber, 1.0)


## Steam from the Sump's vents and kitchens, added to vfx_steam.gd's vents once the effects are built.
func _vents() -> void:
	if w.vfx == null or w.vfx.get("steam") == null:
		return
	for p: Vector3 in ground.vents:
		if p.y < 0.5:
			continue   # a bare spot of yard: steam only from braziers, kitchens and roofs
		# Tenement roofs (well above the yard) have nothing drawn under the vent: give them a pipe.
		w.vfx.steam._emitter(p, 1.4, 3.0, 0.6, 1.0, 1.0, 1.0, 0.8 if p.y > 4.0 else 0.0)
	w.vfx.steam.build_stacks()


# --- commit ----------------------------------------------------------------------------------

func _commit() -> void:
	var far := {}   # Vector2i group -> {"st": {k: SurfaceTool}, "kids": {k: [MeshInstance3D]}, "centres": [Vector3]}
	for id in batches:
		var b: Dictionary = batches[id]
		var by_zone := {}
		var gid := Vector2i(floori(float(id.x) / MERGE), floori(float(id.y) / MERGE))
		if not far.has(gid):
			far[gid] = {"st": {}, "kids": {}, "centres": []}
		far[gid]["centres"].append(b["centre"])
		for k: String in b["st"]:
			var key := k.get_slice("#", 0)
			var tier := int(k.get_slice("#", 1))
			var zone := int(k.get_slice("#", 2))
			var d: Dictionary = island.defs[key]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			m.set_shader_parameter("ambient", AMBIENTS[zone])
			var mi := MeshInstance3D.new()
			mi.mesh = (b["st"][k] as SurfaceTool).commit()
			mi.material_override = m
			if RANGE[tier] > 0.0:
				mi.visibility_range_end = RANGE[tier]
				mi.visibility_range_end_margin = 40.0
			add_child(mi)
			if tier == MID:
				var g: Dictionary = far[gid]
				if not g["st"].has(k):
					var fst := SurfaceTool.new()
					fst.begin(Mesh.PRIMITIVE_TRIANGLES)
					g["st"][k] = fst
					g["kids"][k] = []
				(g["st"][k] as SurfaceTool).append_from(mi.mesh, 0, Transform3D.IDENTITY)
				g["kids"][k].append(mi)
			if not by_zone.has(zone):
				by_zone[zone] = []
			by_zone[zone].append(m)
		for zone in by_zone:
			parts.append({"mats": by_zone[zone], "centre": b["centre"]})
	batches.clear()
	for gid in far:
		var g: Dictionary = far[gid]
		var centre := Vector3.ZERO
		for c: Vector3 in g["centres"]:
			centre += c
		centre /= float(g["centres"].size())
		var by_zone := {}
		for k: String in g["st"]:
			var zone := int(k.get_slice("#", 2))
			var d: Dictionary = island.defs[k.get_slice("#", 0)]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			m.set_shader_parameter("ambient", AMBIENTS[zone])
			var mi := MeshInstance3D.new()
			mi.name = "KilnFar"
			mi.mesh = (g["st"][k] as SurfaceTool).commit()
			mi.material_override = m
			mi.visibility_range_begin = SWAP
			mi.visibility_range_end = RANGE[MID]
			mi.visibility_range_end_margin = 40.0
			add_child(mi)
			for kid: MeshInstance3D in g["kids"][k]:
				kid.visibility_parent = kid.get_path_to(mi)
			mi.set_meta("far_kids", g["kids"][k])   # garage_cut.gd unlinks them while it swaps a mesh
			if not by_zone.has(zone):
				by_zone[zone] = []
			by_zone[zone].append(m)
		for zone in by_zone:
			parts.append({"mats": by_zone[zone], "centre": centre, "reach": AREA * MERGE * 0.71 + 24.0})
