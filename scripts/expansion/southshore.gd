extends Node3D
## Southshore (piece 3 of the world expansion, 1 Dec 2026): a seaside town on the south sea, across the water from
## the city. Mid income with a poor edge. Flat ground at y = 0 inside plan.gd's SS_LAND polygon; the Downs
## (downs.gd) rise behind its back edge (SS_BACK).
##
## The layout, north to south: a sand beach on the north shore facing the city, a timber boardwalk, the PROMENADE
## (part of the SEAFRONT LOOP, a closed loop round the town built for cruising: the promenade east, the harbour road
## south, the back road west, the west road north), a seafront row of hotels and arcades, the middle street,
## tenements and small shops, the back road. Cross streets every 160-180 m. The south arterial comes down over the
## east of the town to the back road (its portal street runs on to the Downs' east gate); the poor edge is the
## blocks under and beside it. The fishing harbour (quay, finger piers, fish market) is on the east end, the
## lighthouse on its mole; the south spur lands on the west headland and its street joins the loop's corner.
##
## Ground: one smoothed distance field over the streets (`field`), cut per 4 m cell (saltflats.gd's method) into
## carriageway (island "road", y 0), kerb strip ("paving", Y_KERB) and lot ground (ss_lot, Y_LOT); on the beach side
## of the promenade, boardwalk (ss_planks, Y_WALK) and sand (ss_sand). The coast is a seawall with a parapet, a low
## quay edge on the harbour side, and along the beach a sand slope into the sea; an invisible 6 m wall all round
## (none across the back edge, where the Downs carry on). Buildings: southshore_props.gd.
## Own RNG (SEED); draws nothing from the world's, the island's or any other district's.
## Queries (outlands.gd): land_at, deck_at, covers, safe_at, on_road, edge, field, other, summon_spot, map_shapes,
## map_bounds, map_marks. `LOWLIGHT_SOUTH_STATS=1` prints build time and counts.

const LOW_DECK := 5.6        # a deck crossing the coast lower than this opens the walls under it
const Plan := preload("res://scripts/expansion/plan.gd")
const Tex := preload("res://scripts/textures.gd")
const STex := preload("res://scripts/expansion/southshore_tex.gd")
const Hd := preload("res://scripts/textures_hd.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const SProps := preload("res://scripts/expansion/southshore_props.gd")

const SEED := 51207
const AREA := 120.0
const CELL := 4.0
const LANE := 3.5
const CARRIAGE := 7.0
const KERB := Plan.SS_ROAD / 2.0
const FILLET := 7.0
const STEP := 3.0
const Y_KERB := 0.12
const Y_LOT := 0.04
const Y_WALK := 0.3          # the boardwalk's top
const WALK := 6.0            # its width, beyond the promenade's kerb strip
const BEACH_X := Vector2(-118.0, 812.0)   # the beach runs along the promenade between these x
const WALL_T := 1.2
const WALL_TOP := 1.0
const QUAY_TOP := 0.35
const WALL_FOOT := -2.6
const APRON := 9.0           # the beach's sand runs this far out past the waterline, down to APRON_Y
const APRON_Y := -1.6
const LAMP_EVERY := 42.0
const PROM_LAMP := 28.0
const SODIUM := Color(1.0, 0.6, 0.24)
const COLD := Color(0.78, 0.88, 1.0)
const FAR := 0
const MID := 1
const NEAR := 2
const RANGE := [0.0, 700.0, 380.0]
const AMBIENT := Vector3(0.34, 0.31, 0.43)
const X0 := -260.0           # ground grid bounds
const Z0 := 544.0
const X1 := 884.0
const Z1 := 944.0
const BOUND := 14.0          # edge() is exact this close to the coast; further it is clamped
const HASH := 16.0
const REACH := 24.0
const HARBOUR_X := 845.0     # east of this the coast is the harbour's quay

## Streets: [name, kind, points...]. Kinds: "loop" (closed), "street". Arcs are written as ["arc", centre, radius,
## from degrees, to degrees] (0 = +x, 90 = +z).
const PROM := Plan.SS_PROMENADE
const BACK_ROAD := 905.0
const MIDDLE := 838.0
const WEST_X := -200.0
const EAST_X := 840.0
const CROSS_X := [-40.0, 130.0, 300.0, 460.0, 600.0, 765.0]

var w
var island
var rng := RandomNumberGenerator.new()
var land := PackedVector2Array()
var segs: Array = []         # [a, b, inland]
var seg_cells := {}          # Vector2i -> Array of seg index
var roads: Array = []        # {"name", "pts", "closed", "fast"}
var seg_hash := {}
var batches := {}
var parts: Array = []
var counts := {}
var lamps: Array = []        # lamp feet (Vector2): props keep clear of them
var props
var drop_names: Array = []
var stats := {}


func plan(world) -> void:
	w = world
	rng.seed = SEED
	for p in Plan.SS_LAND:
		land.append(p)
	for k in land.size():
		var inland := k == int(Plan.SS_INLAND[0])
		segs.append([land[k], land[(k + 1) % land.size()], inland])
	for i in segs.size():
		var a: Vector2 = segs[i][0]
		var b: Vector2 = segs[i][1]
		var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(BOUND, BOUND)
		var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(BOUND, BOUND)
		for cx in range(floori(lo.x / HASH), floori(hi.x / HASH) + 1):
			for cz in range(floori(lo.y / HASH), floori(hi.y / HASH) + 1):
				var id := Vector2i(cx, cz)
				if not seg_cells.has(id):
					seg_cells[id] = []
				seg_cells[id].append(i)
	_plan_roads()
	_index()


# --- the land -----------------------------------------------------------------------------------

func inside(p: Vector3) -> bool:
	if p.x < X0 or p.x > X1 or p.z < Z0 or p.z > Plan.SS_BACK:
		return false
	return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), land)


## Metres outside the coast (negative on the land), exact within BOUND of it. The back edge counts as coast here
## (it is the end of the town's ground), but has no wall: `inland_edge` tells which.
func edge(p: Vector2) -> float:
	var d := BOUND
	for i in seg_cells.get(Vector2i(floori(p.x / HASH), floori(p.y / HASH)), []):
		var a: Vector2 = segs[i][0]
		var b: Vector2 = segs[i][1]
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	var in_bb := p.x >= X0 and p.x <= X1 and p.y >= Z0 and p.y <= Plan.SS_BACK + 1.0
	return -d if in_bb and Geometry2D.is_point_in_polygon(p, land) else d


## The nearest coast segment to p is the back edge (no wall, no sea).
func inland_edge(p: Vector2) -> bool:
	var best := INF
	var inland := false
	for i in seg_cells.get(Vector2i(floori(p.x / HASH), floori(p.y / HASH)), []):
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, segs[i][0], segs[i][1]))
		if d < best:
			best = d
			inland = segs[i][2]
	return inland


func beach(p: Vector2) -> bool:
	return p.x > BEACH_X.x and p.x < BEACH_X.y and p.y < PROM


# --- the streets ---------------------------------------------------------------------------------

func _plan_roads() -> void:
	var loop := PackedVector2Array()
	_arc(loop, Vector2(WEST_X + 60.0, 708.0), 60.0, 180.0, 90.0, true)          # out of the west road onto the promenade
	_line(loop, Vector2(EAST_X - 40.0, PROM))
	_arc(loop, Vector2(EAST_X - 40.0, PROM + 40.0), 40.0, 270.0, 360.0)           # round onto the harbour road
	_line(loop, Vector2(EAST_X, BACK_ROAD - 40.0))
	_arc(loop, Vector2(EAST_X - 40.0, BACK_ROAD - 40.0), 40.0, 0.0, 90.0)        # onto the back road
	_line(loop, Vector2(WEST_X + 40.0, BACK_ROAD))
	_arc(loop, Vector2(WEST_X + 40.0, BACK_ROAD - 40.0), 40.0, 90.0, 180.0)     # onto the west road
	_line(loop, Vector2(WEST_X, 708.0 + STEP))
	_add("seafront loop", loop, true, true)
	var spur: Vector3 = Plan.portal("southshore west")[1]
	_add("southshore west", _straight(Vector2(spur.x, spur.z), Vector2(WEST_X, 708.0)), false, false)
	_add("middle street", _straight(Vector2(WEST_X, MIDDLE), Vector2(CROSS_X[4], MIDDLE)), false, false)
	for x in CROSS_X:
		_add("cross %d" % int(x), _straight(Vector2(x, PROM), Vector2(x, BACK_ROAD)), false, false)
	var gate_w: Vector3 = Plan.portal("downs west gate")[1]
	var art: Vector3 = Plan.portal("southshore east")[1]
	var gate_e: Vector3 = Plan.portal("downs east gate")[1]
	_add("downs west gate", _straight(Vector2(gate_w.x, BACK_ROAD), Vector2(gate_w.x, Plan.SS_BACK + 2.0)), false, false)
	_add("southshore east", _straight(Vector2(art.x, art.z), Vector2(gate_e.x, Plan.SS_BACK + 2.0)), false, false)


func _arc(out: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float, first := false) -> void:
	var n := maxi(2, ceili(deg_to_rad(absf(a1 - a0)) * r / STEP))
	for m in range(0 if first else 1, n + 1):
		out.append(c + Vector2.from_angle(deg_to_rad(lerpf(a0, a1, float(m) / float(n)))) * r)


func _line(out: PackedVector2Array, b: Vector2) -> void:
	var a := out[out.size() - 1]
	var n := maxi(1, ceili(a.distance_to(b) / STEP))
	for m in range(1, n + 1):
		out.append(a.lerp(b, float(m) / float(n)))


func _straight(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	_line(out, b)
	return out


func _add(name: String, pts: PackedVector2Array, closed: bool, fast: bool) -> void:
	roads.append({"name": name, "pts": pts, "closed": closed, "fast": fast})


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


func _near(p: Vector2) -> Dictionary:
	var out := {}
	for s in seg_hash.get(Vector2i(floori(p.x / HASH), floori(p.y / HASH)), []):
		var a: Vector2 = s[1]
		var b: Vector2 = s[2]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		var ri: int = s[0]
		if d < out.get(ri, INF):
			out[ri] = d
	return out


## The street network's distance field: a smooth union of every street's centreline distance (REACH or more far away).
func field(p: Vector2) -> float:
	var res := REACH
	var near := _near(p)
	for ri in near:
		res = _smin(res, near[ri], FILLET)
	return res


func other(p: Vector2, skip: int) -> float:
	var res := REACH
	var near := _near(p)
	for ri in near:
		if ri != skip:
			res = minf(res, near[ri])
	return res


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


func on_road(p: Vector3, pad := 0.0) -> bool:
	return inside(p) and field(Vector2(p.x, p.z)) < CARRIAGE + pad


# --- queries (outlands.gd) --------------------------------------------------------------------

func land_at(p: Vector3) -> float:
	return 0.0 if inside(p) else NAN


func deck_at(_p: Vector3) -> float:
	return NAN


func covers(p: Vector3) -> bool:
	return inside(p)


func safe_at(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return inside(p) and absf(p.y) < 1.0 and (edge(q) < -WALL_T - 1.0 or inland_edge(q))


## The outside lane of the nearest street, a few metres ahead of the player, clear of junctions, cars and low decks.
func summon_spot(at: Vector3, facing: Vector3, car) -> Array:
	var p2 := Vector2(at.x, at.z)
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
	var n := pts.size()
	var tangent := func(k: int) -> Vector2:
		var a := pts[posmod(k - 1, n)] if closed else pts[maxi(k - 1, 0)]
		var b := pts[posmod(k + 1, n)] if closed else pts[mini(k + 1, n - 1)]
		return (b - a).normalized()
	var dir: Vector2 = tangent.call(best_k)
	var forward := dir.dot(Vector2(facing.x, facing.z)) >= 0.0
	for slide in [2, 3, 1, 4, -1, 5, -2, 6, -3, 8, -5, 10, -7, 13, 16, 20]:
		var k: int = best_k + int(slide) * (1 if forward else -1)
		if closed:
			k = posmod(k, n)
		elif k < 0 or k >= n:
			continue
		var t: Vector2 = tangent.call(k) * (1.0 if forward else -1.0)
		var right := Vector2(-t.y, t.x)
		var spot2 := pts[k] + right * (CARRIAGE - LANE / 2.0)
		var spot := Vector3(spot2.x, 0.0, spot2.y)
		if other(spot2, best_ri) < KERB + 6.0 or not safe_at(spot):
			continue
		if w.roads != null and w.roads.blocks_street(spot):
			continue
		var clear := Vector2(spot.x - at.x, spot.z - at.z).length() > 3.0 or at.y > 6.0
		for o in w.cars:
			if o != car and o.global_position.distance_to(spot) < 5.0:
				clear = false
		if clear:
			return [spot, Vector3(t.x, 0.0, t.y)]
	return []


func map_shapes() -> Dictionary:
	var polys: Array = [[land, Color("38342c")]]
	var sand := PackedVector2Array([Vector2(BEACH_X.x, Plan.SS_SHORE - 2.0), Vector2(BEACH_X.y, Plan.SS_SHORE - 2.0),
		Vector2(BEACH_X.y, PROM - KERB), Vector2(BEACH_X.x, PROM - KERB)])
	polys.append([sand, Color("4a4434")])
	var lines: Array = []
	for r in roads:
		var line := PackedVector2Array()
		var pts: PackedVector2Array = r["pts"]
		for k in range(0, pts.size(), 3):
			line.append(pts[k])
		line.append(pts[0] if r["closed"] else pts[pts.size() - 1])
		lines.append([line, Color("5ce1f0") if r["fast"] else Color("9a917c"), 2.0 if r["fast"] else 1.5])
	for pier in SProps.PIERS:
		lines.append([PackedVector2Array([Vector2(Plan.SS_LAND[18].x, pier), Vector2(SProps.PIER_END, pier)]), Color("6d6352"), 1.5])
	var labels: Array = [[Vector2(300.0, 820.0), "SOUTHSHORE", Color("c8b98f")], [Vector2(-200.0, 600.0), "HEADLAND", Color("9a8f78")]]
	return {"polys": polys, "lines": lines, "labels": labels}


func map_bounds() -> Rect2:
	return Rect2(Vector2(X0, Z0), Vector2(X1 - X0, Plan.SS_BACK - Z0))


func map_marks() -> Array:
	return [
		{"name": "SOUTHSHORE PROMENADE", "pos": Vector3(300.0, 0.0, PROM)},
		{"name": "SOUTHSHORE HARBOUR", "pos": Vector3(EAST_X, 0.0, 840.0)},
		{"name": "LIGHTHOUSE", "pos": SProps.LIGHTHOUSE},
		{"name": "SOUTHSHORE BACK ROAD", "pos": Vector3(470.0, 0.0, BACK_ROAD)},
	]


# --- building ----------------------------------------------------------------------------------

func build() -> void:
	island = w.island
	var t0 := Time.get_ticks_msec()
	_materials()
	_ground()
	_coast()
	_markings()
	_lamps()
	props = SProps.new()
	props.build(self)
	_courier_points()
	_commit()
	stats["ms"] = Time.get_ticks_msec() - t0
	if OS.get_environment("LOWLIGHT_SOUTH_STATS") != "":
		print("SOUTHSHORE: built in %d ms, triangles far %d mid %d near %d, areas %d, lamps %d (promenade %d), structures %s" % [
			stats["ms"], counts.get(FAR, 0), counts.get(MID, 0), counts.get(NEAR, 0), parts.size(), lamps.size(),
			stats.get("prom_lamps", 0), str(props.built)])


func light() -> void:
	for p in parts:
		island._light_materials(p["mats"], p["centre"], AREA * 0.71 + 24.0, w.MAX_LIGHTS)


func _materials() -> void:
	var ftex = load("res://scripts/expansion/flats_tex.gd")
	island._def("ss_lot", ftex.get_tex("yard"))
	island._def("ss_corrugated", ftex.get_tex("corrugated"))
	island._def("ss_sand", STex.get_tex("sand"))
	island._def("ss_planks", STex.get_tex("planks"))
	island._def("ss_render", STex.get_tex("render"))
	island._def("ss_boards", STex.get_tex("boards"))
	# The old 32 px noise is still painted from `rng` (and dropped where a 512 px painting replaced it, 3 Dec 2026), so
	# this RNG's later draws do not move. The self-lit lamps stay flat.
	island._def("ss_amber", Hd.gritted(Tex.noise(rng, Color(0.78, 0.6, 0.18), 0.06), "plastic"))
	island._def("ss_sodium", Tex.noise(rng, Color(1.0, 0.66, 0.32), 0.0), 1.0)
	island._def("ss_cold", Tex.noise(rng, Color(0.86, 0.92, 1.0), 0.0), 1.0)
	Tex.noise(rng, Color(0.12, 0.12, 0.13), 0.04)
	island._def("ss_bollard", STex.get_tex("iron"))
	Tex.noise(rng, Color(0.30, 0.33, 0.33), 0.05)
	island._def("ss_rail", STex.get_tex("railsteel"))
	Tex.noise(rng, Color(0.20, 0.17, 0.14), 0.08)
	island._def("ss_timber", STex.get_tex("timber"))
	Tex.noise(rng, Color(0.07, 0.09, 0.10), 0.03)
	island._def("ss_glass", STex.get_tex("glass"))
	island._def("ss_paint_red", STex.get_tex("redpaint"))
	island._def("ss_paint_white", STex.get_tex("whitepaint"))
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
		batches[id] = {"st": {}, "body": body, "centre": Vector3((id.x + 0.5) * AREA, 0.0, (id.y + 0.5) * AREA)}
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


# --- the ground ----------------------------------------------------------------------------------

func _ground() -> void:
	var nx := ceili((X1 - X0) / CELL)
	var nz := ceili((Z1 - Z0) / CELL)
	var vals: Array[Vector4] = []
	vals.resize((nx + 1) * (nz + 1))
	for i in nx + 1:
		for j in nz + 1:
			var p := Vector2(X0 + i * CELL, Z0 + j * CELL)
			var g := edge(p)
			vals[i * (nz + 1) + j] = Vector4(p.x, p.y, field(p) if g < CELL * 2.0 else REACH, g)
	var rows := {}
	for i in nx:
		for j in nz:
			var a := vals[i * (nz + 1) + j]
			var b := vals[(i + 1) * (nz + 1) + j]
			var c := vals[(i + 1) * (nz + 1) + j + 1]
			var d := vals[i * (nz + 1) + j + 1]
			if a.w > 0.0 and b.w > 0.0 and c.w > 0.0 and d.w > 0.0:
				continue
			for t in [[a, b, c], [a, c, d]]:
				var poly: Array = t
				if poly[0].w >= 0.0 or poly[1].w >= 0.0 or poly[2].w >= 0.0:
					poly = _split(poly, 3, 0.0)[0]
				_surface(poly)
			var mid := Vector2(X0 + (i + 0.5) * CELL, Z0 + (j + 0.5) * CELL)
			if edge(mid) < 0.0:
				_mark_solid(rows, mid.x, mid.y)
	_ground_collision(rows)
	_walk_collision()


func _split(poly: Array, idx: int, t: float) -> Array:
	var lo: Array = []
	var hi: Array = []
	var cut: Array = []
	var n := poly.size()
	for k in n:
		var a: Vector4 = poly[k]
		var b: Vector4 = poly[(k + 1) % n]
		var va := a[idx] - t
		var vb := b[idx] - t
		if va < 0.0:
			lo.append(a)
		else:
			hi.append(a)
		if (va < 0.0) != (vb < 0.0):
			var m := a.lerp(b, va / (va - vb))
			m[idx] = t
			lo.append(m)
			hi.append(m)
			cut.append(Vector2(m.x, m.y))
	return [lo, hi, cut]


func _centre(poly: Array) -> Vector2:
	var c := Vector2.ZERO
	for v: Vector4 in poly:
		c += Vector2(v.x, v.y)
	return c / float(maxi(1, poly.size()))


## One piece of land: carriageway, kerb strip and lot (or boardwalk and sand on the beach side of the promenade).
func _surface(poly: Array) -> void:
	if poly.size() < 3:
		return
	var lo := INF
	var hi := -INF
	for v: Vector4 in poly:
		lo = minf(lo, v.z)
		hi = maxf(hi, v.z)
	if hi < CARRIAGE:
		_flat(poly, "road", 0.0, 4.0)
		return
	var outer: Array = poly
	var kerb_cut: Array = []
	if lo < KERB:
		var s1 := _split(poly, 2, CARRIAGE)
		_flat(s1[0], "road", 0.0, 4.0)
		var s2 := _split(s1[1], 2, KERB)
		kerb_cut = s2[2]
		_flat(s2[0], "paving", Y_KERB, 4.0)
		_kerb_face(s1[2], s1[0], 0.0, Y_KERB)
		outer = s2[1]
		if outer.size() >= 3:
			_kerb_face(s2[2], outer, _outer_y(outer), Y_KERB)
	if outer.size() < 3:
		return
	if beach(_centre(outer)):
		var s3 := _split(outer, 2, KERB + WALK)
		_flat(s3[0], "ss_planks", Y_WALK, 4.0, true)
		_flat(s3[1], "ss_sand", 0.0, 8.0)
		_kerb_face(s3[2], s3[1], 0.0, Y_WALK, "ss_timber")
		_walk_solid(s3[0], [s3[2], kerb_cut])
	else:
		_flat(outer, "ss_lot", Y_LOT, 8.0)


## The boardwalk's collision (road audit round 4: the ground's boxes are flat at 0, so on foot he waded 0.3 m deep in
## the planks): its top at Y_WALK, per area one trimesh (`walk_faces`, made in `_ground`), and along its edges (`cuts`:
## the kerb strip's side and the sand's) a slope WALK_RAMP wide down to the ground, so he walks up onto it (a 0.3 m
## step face stops a 0.35 m capsule). The cars' ground boxes are unchanged.
const WALK_RAMP := 0.6
var walk_faces := {}       # area id -> PackedVector3Array


func _walk_solid(poly: Array, cuts: Array) -> void:
	if poly.size() < 3:
		return
	var mid := _centre(poly)
	var id := Vector2i(floori(mid.x / AREA), floori(mid.y / AREA))
	var f: PackedVector3Array = walk_faces.get(id, PackedVector3Array())
	var p0: Vector4 = poly[0]
	for k in range(1, poly.size() - 1):
		var p1: Vector4 = poly[k]
		var p2: Vector4 = poly[k + 1]
		f.append_array(PackedVector3Array([Vector3(p0.x, Y_WALK, p0.y), Vector3(p1.x, Y_WALK, p1.y), Vector3(p2.x, Y_WALK, p2.y)]))
	for cut in cuts:
		if (cut as Array).size() != 2:
			continue
		var a: Vector2 = cut[0]
		var b: Vector2 = cut[1]
		if a.distance_to(b) < 0.02:
			continue
		var n := Vector2(-(b - a).y, (b - a).x).normalized()
		if n.dot(mid - a) > 0.0:
			n = -n                     # out of the boardwalk
		var a2 := a + n * WALK_RAMP
		var b2 := b + n * WALK_RAMP
		f.append_array(PackedVector3Array([Vector3(a.x, Y_WALK, a.y), Vector3(b.x, Y_WALK, b.y), Vector3(b2.x, 0.0, b2.y),
			Vector3(a.x, Y_WALK, a.y), Vector3(b2.x, 0.0, b2.y), Vector3(a2.x, 0.0, a2.y)]))
	walk_faces[id] = f


func _walk_collision() -> void:
	for id in walk_faces:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(walk_faces[id])
		var cs := CollisionShape3D.new()
		cs.shape = shape
		area(Vector3((id.x + 0.5) * AREA, 0.0, (id.y + 0.5) * AREA))["body"].add_child(cs)
	walk_faces.clear()


func _outer_y(poly: Array) -> float:
	return Y_WALK if beach(_centre(poly)) else Y_LOT


func _flat(poly: Array, key: String, y: float, tile: float, across := false) -> void:
	if poly.size() < 3:
		return
	var c := Vector3.ZERO
	for v: Vector4 in poly:
		c += Vector3(v.x, y, v.y)
	var st := batch(key, c / float(poly.size()))
	var p0: Vector4 = poly[0]
	var uv := func(v: Vector4) -> Vector2:
		return Vector2(v.y, v.x) / tile if across else Vector2(v.x, v.y) / tile
	for k in range(1, poly.size() - 1):
		var p1: Vector4 = poly[k]
		var p2: Vector4 = poly[k + 1]
		tri(st, Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(p2.x, y, p2.y), uv.call(p0), uv.call(p1), uv.call(p2), Vector3.UP)
		_count(FAR, 1)


func _kerb_face(cut: Array, low: Array, y0: float, y1: float, key := "paving") -> void:
	if cut.size() != 2 or low.size() < 3 or absf(y1 - y0) < 0.01:
		return
	var a: Vector2 = cut[0]
	var b: Vector2 = cut[1]
	if a.distance_to(b) < 0.02:
		return
	var mid := _centre(low)
	var n := Vector2(-(b - a).y, (b - a).x).normalized()
	if n.dot(mid - a) < 0.0:
		n = -n
	var top := maxf(y0, y1)
	var bot := minf(y0, y1)
	var st := batch(key, Vector3(a.x, 0.0, a.y))
	var l := a.distance_to(b) / 4.0
	quad(st, [Vector3(a.x, bot, a.y), Vector3(b.x, bot, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y)],
		[Vector2(0, 0.08), Vector2(l, 0.08), Vector2(l, 0), Vector2(0, 0)], Vector3(n.x, 0.0, n.y) * (1.0 if y0 < y1 else -1.0))
	_count(FAR, 2)


func _mark_solid(rows: Dictionary, x: float, z: float) -> void:
	var row := floori(z / CELL)
	if not rows.has(row):
		rows[row] = []
	rows[row].append(x)


## The ground's collision: runs of solid cells per 4 m row across the whole town (not cut at the 120 m areas), and
## rows whose runs span the same x merged into one box. Every box top is at y 0, but where two boxes met a car could
## catch the side of the next one (road audit round 2: a car snagged at 8.7 m/s running along a row seam beside the
## back road at (457, 898)). The ground covered is exactly as before; there are only far fewer joints.
func _ground_collision(rows: Dictionary) -> void:
	var spans := {}                       # row -> Array of Vector2(lo, hi)
	for row in rows:
		var xs: Array = rows[row]
		xs.sort()
		var start: float = xs[0]
		var last: float = xs[0]
		var out: Array = []
		for k in range(1, xs.size() + 1):
			var x: float = xs[k] if k < xs.size() else INF
			if x - last > CELL * 1.5:
				# Cut at the area lines (multiples of AREA): the pieces between them stack into tall boxes even where
				# the coast makes a row's ends ragged, so the joints stay at those lines and near the coast.
				var lo := start - CELL / 2.0
				var hi := last + CELL / 2.0
				var cut := (floorf(lo / AREA) + 1.0) * AREA
				while cut < hi - 0.01:
					out.append(Vector2(lo, cut))
					lo = cut
					cut += AREA
				out.append(Vector2(lo, hi))
				start = x
			last = x
		spans[row] = out
	var keys: Array = spans.keys()
	keys.sort()
	var open := {}                        # Vector2(lo, hi) -> first row of the box still growing
	var prev := -999999
	for i in keys.size() + 1:
		var last := i == keys.size()
		var row: int = 0 if last else int(keys[i])
		var here: Array = [] if last else spans[row]
		var go_on: bool = not last and row == prev + 1
		var next_open := {}
		for sp in open:
			if go_on and here.has(sp):
				next_open[sp] = open[sp]
			else:
				_ground_box(sp, int(open[sp]), prev)
		for sp in here:
			if not next_open.has(sp):
				next_open[sp] = row
		open = next_open
		prev = row


func _ground_box(sp: Vector2, row0: int, row1: int) -> void:
	var z0 := float(row0) * CELL
	var z1 := float(row1 + 1) * CELL
	solid(Vector3((sp.x + sp.y) / 2.0, -0.5, (z0 + z1) / 2.0), Basis.IDENTITY, Vector3(sp.y - sp.x, 1.0, z1 - z0))


# --- the coast ------------------------------------------------------------------------------------

## Along every coast segment, every ~3 m: a seawall with a parapet (a low quay edge with bollards on the harbour
## side), a sand slope into the sea along the beach, nothing across the back edge; an invisible 6 m wall above
## the coast all round except the back edge, opened where a road deck leaves the land under LOW_DECK (the south spur,
## since the junctions of 4 Dec 2026 moved the start of its descent: it crosses the coast at about 4.4 m, through the
## wall's top at 5 m).
func _coast() -> void:
	for sg in segs:
		if sg[2]:
			continue
		var a0: Vector2 = sg[0]
		var b0: Vector2 = sg[1]
		var n := maxi(1, ceili(a0.distance_to(b0) / STEP))
		var t := (b0 - a0).normalized()
		var out := Vector2(t.y, -t.x)
		if edge((a0 + b0) / 2.0 + out * 2.0) < edge((a0 + b0) / 2.0):
			out = -out
		for m in n:
			var a := a0.lerp(b0, float(m) / float(n))
			var b := a0.lerp(b0, float(m + 1) / float(n))
			var mid := (a + b) / 2.0
			if w.roads != null:
				var low: float = w.roads.deck_height(Vector3(mid.x, 0.0, mid.y), 0.8)
				if not is_nan(low) and low < LOW_DECK:
					continue
			var A := Vector3(a.x, 0.0, a.y)
			var B := Vector3(b.x, 0.0, b.y)
			var o3 := Vector3(out.x, 0.0, out.y)
			var axes := Basis(Vector3(t.x, 0.0, t.y), Vector3.UP, Vector3(t.x, 0.0, t.y).cross(Vector3.UP))
			solid((A + B) / 2.0 - o3 * WALL_T / 2.0 + Vector3(0.0, 2.0, 0.0), axes, Vector3(a.distance_to(b) + 0.4, 6.0, WALL_T))
			if beach(mid + Vector2(0.0, 8.0)) and mid.y < PROM - 20.0:
				# Sand runs on out past the waterline and down under the sea.
				var st := batch("ss_sand", A)
				var Ao := A + o3 * APRON + Vector3(0.0, APRON_Y, 0.0)
				var Bo := B + o3 * APRON + Vector3(0.0, APRON_Y, 0.0)
				quad(st, [A, B, Bo, Ao], [Vector2(a.x, a.y) / 8.0, Vector2(b.x, b.y) / 8.0, Vector2(Bo.x, Bo.z) / 8.0,
					Vector2(Ao.x, Ao.z) / 8.0], (Vector3.UP * APRON - o3 * APRON_Y).normalized())
				_count(FAR, 2)
				continue
			var quay := mid.x > HARBOUR_X
			var top := QUAY_TOP if quay else WALL_TOP
			var IA := A - o3 * WALL_T
			var IB := B - o3 * WALL_T
			var up := Vector3(0.0, top, 0.0)
			var foot := Vector3(0.0, WALL_FOOT, 0.0)
			var st := batch("concrete", A)
			var l := a.distance_to(b) / 2.0
			quad(st, [A + foot, B + foot, B + up, A + up], [Vector2(0, (top - WALL_FOOT) / 2.0), Vector2(l, (top - WALL_FOOT) / 2.0), Vector2(l, 0), Vector2(0, 0)], o3)
			quad(st, [A + up, B + up, IB + up, IA + up], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.6), Vector2(0, 0.6)], Vector3.UP)
			quad(st, [IA, IB, IB + up, IA + up], [Vector2(0, top / 2.0), Vector2(l, top / 2.0), Vector2(l, 0), Vector2(0, 0)], -o3)
			_count(FAR, 6)
			if quay and m % 6 == 0:
				var bp := (IA + A) / 2.0 + up
				Props.post(self, "ss_bollard", bp, 0.3, 0.65, 8, NEAR)
				Props.post(self, "ss_bollard", bp + Vector3(0.0, 0.65, 0.0), 0.4, 0.12, 8, NEAR)
	# The back edge: a low kerb-wall where the town's lots meet the Downs' grass (open at the two gates).
	var a: Vector2 = Plan.SS_LAND[Plan.SS_INLAND[0]]
	var b: Vector2 = Plan.SS_LAND[Plan.SS_INLAND[1]]
	var n2 := ceili(a.distance_to(b) / 6.0)
	for m in n2:
		var p0 := a.lerp(b, float(m) / float(n2))
		var p1 := a.lerp(b, float(m + 1) / float(n2))
		var c := (p0 + p1) / 2.0
		if field(c) < KERB + 0.5:
			continue
		Props.box(self, "concrete", Vector3(c.x, 0.25, c.y - 0.3), Vector3(p0.distance_to(p1), 0.5, 0.6), 0.0, MID, true)


# --- markings and lamps ---------------------------------------------------------------------------

func _markings() -> void:
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		var pts: PackedVector2Array = r["pts"]
		var closed: bool = r["closed"]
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
			if other(mid, ri) < KERB + 1.5 or edge(mid) > -KERB:
				continue
			var strips: Array = [[CARRIAGE - 0.35, 0.15, "marking"], [-(CARRIAGE - 0.35), 0.15, "marking"],
				[0.2, 0.12, "ss_amber"], [-0.2, 0.12, "ss_amber"]]
			if k % 3 == 0:
				strips.append([LANE, 0.14, "marking"])
				strips.append([-LANE, 0.14, "marking"])
			for s in strips:
				_strip(pts[k], pts[k2], normals[k], normals[k2], s[0], s[1], s[2])


func _strip(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, off: float, wd: float, key: String) -> void:
	var y := 0.015
	var a0 := a + na * (off - wd / 2.0)
	var a1 := a + na * (off + wd / 2.0)
	var b0 := b + nb * (off - wd / 2.0)
	var b1 := b + nb * (off + wd / 2.0)
	var st := batch(key, Vector3(a0.x, y, a0.y), MID)
	quad(st, [Vector3(a0.x, y, a0.y), Vector3(b0.x, y, b0.y), Vector3(b1.x, y, b1.y), Vector3(a1.x, y, a1.y)],
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.UP)
	_count(MID, 2)


## Sodium lamps along every street, alternating sides; on the promenade a row of cold white double lamps on the
## boardwalk's edge instead (the seafront's light), and sodium on the town side.
func _lamps() -> void:
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		var pts: PackedVector2Array = r["pts"]
		var n := pts.size()
		var acc := LAMP_EVERY / 2.0
		var side := 1.0
		for k in range(1, n):
			acc += pts[k].distance_to(pts[k - 1])
			var t := (pts[k] - pts[k - 1]).normalized()
			var nrm := Vector2(-t.y, t.x) * side
			var prom := ri == 0 and beach(pts[k] + Vector2(0.0, -KERB - 2.0)) and absf(pts[k].y - PROM) < 1.0
			var every := PROM_LAMP if prom else LAMP_EVERY
			if acc < every:
				continue
			if prom:
				# The promenade: double cold lamps on the beach side, every PROM_LAMP, and a sodium on the town side
				# every other one.
				var foot := pts[k] + Vector2(0.0, -(KERB + 0.6))
				if other(foot, ri) < KERB + 5.0:
					continue
				acc = 0.0
				_prom_lamp(Vector3(foot.x, Y_WALK, foot.y))
				side = -side
				if side > 0.0:
					var town := pts[k] + Vector2(0.0, KERB - 1.3)
					if other(town, ri) >= KERB + 5.0:
						_lamp(Vector3(town.x, Y_KERB, town.y), Vector3(0.0, 0.0, -1.0), 0.8)
				continue
			var foot := pts[k] + nrm * (KERB - 1.3)
			if other(foot, ri) < KERB + 5.0 or edge(foot) > -4.0:
				continue
			acc = 0.0
			side = -side
			_lamp(Vector3(foot.x, Y_KERB, foot.y), Vector3(-nrm.x, 0.0, -nrm.y), 1.0)


func _lamp(foot: Vector3, over: Vector3, strength: float) -> void:
	if w.roads != null and not is_nan(w.roads.deck_height(foot, 1.5)) and w.roads.deck_height(foot, 1.5) < 13.0:
		return
	var tall := 8.5
	Props.post(self, "metal", foot, 0.13, tall, 6, MID)
	var head := foot + Vector3(0.0, tall, 0.0)
	Props.beam(self, "metal", head - Vector3(0.0, 0.1, 0.0), head + over * 2.2, 0.12, MID)
	Props.box(self, "ss_sodium", head + over * 2.0 - Vector3(0.0, 0.18, 0.0), Vector3(0.55, 0.16, 0.55),
		atan2(over.x, over.z), MID, false, 0.0)
	solid(foot + Vector3(0.0, 1.5, 0.0), Basis.IDENTITY, Vector3(0.3, 3.0, 0.3))
	light_at(head + over * 2.4 - Vector3(0.0, 0.9, 0.0), SODIUM, strength)
	lamps.append(Vector2(foot.x, foot.z))


## A promenade lamp: a fluted post with a cross-arm and two cold white lanterns (invented, not a copy of any town's).
func _prom_lamp(foot: Vector3) -> void:
	if w.roads != null and not is_nan(w.roads.deck_height(foot, 1.5)) and w.roads.deck_height(foot, 1.5) < 13.0:
		return
	Props.cyl(self, "ss_rail", foot, 0.22, 0.6, 8, MID, 0.0, 0.6, "ss_rail")
	Props.cyl(self, "ss_rail", foot + Vector3(0, 0.6, 0), 0.11, 5.0, 8, MID, 0.0, 5.0, "", 0.0, 0.08)
	var top := foot + Vector3(0.0, 5.6, 0.0)
	Props.beam(self, "ss_rail", top + Vector3(-1.1, 0.0, 0.0), top + Vector3(1.1, 0.0, 0.0), 0.1, MID)
	for s in [-1.0, 1.0]:
		var at := top + Vector3(s * 1.1, -0.15, 0.0)
		Props.cyl(self, "ss_cold", at - Vector3(0, 0.45, 0), 0.2, 0.45, 6, MID, 0.0, 0.45, "ss_rail", 0.12, 0.26)
		light_at(at - Vector3(0.0, 0.6, 0.0), COLD, 0.55)
	solid(foot + Vector3(0.0, 1.5, 0.0), Basis.IDENTITY, Vector3(0.4, 3.0, 0.4))
	lamps.append(Vector2(foot.x, foot.z))
	stats["prom_lamps"] = stats.get("prom_lamps", 0) + 1


# --- courier points ------------------------------------------------------------------------------

## Two drop points (the harbour steps, the promenade) and a courier terminal on the back road, made the way the
## other districts make theirs, so they join the courier work.
func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var harbour := Vector3(EAST_X + KERB + 3.0, 0.6, 852.0)
	var prom := Vector3(390.0, 0.6 + Y_KERB, PROM + KERB - 1.2)
	for place in [["HARBOUR STEPS", harbour], ["PROMENADE", prom]]:
		var pos: Vector3 = place[1]
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true, self)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		drop_names.append(place[0])
		light_at(pos + Vector3(0.0, 1.0, -1.2), green, 0.6)
	var amber: Color = w.NEON[2]
	var at := Vector3(210.0, 0.8 + Y_KERB, BACK_ROAD - KERB + 1.2)
	var terminal: Node3D = w.box(at, Vector3(1.0, 1.6, 1.0),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true, self)
	terminal.name = "SOUTHSHORE TERMINAL"
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", w.job_prompt)
	terminal.set_meta("action", w.take_job.bind(at))
	terminal.set_meta("gesture", "interact")
	light_at(at + Vector3(0.0, 0.8, 1.4), amber, 1.0)


# --- commit -----------------------------------------------------------------------------------------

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
