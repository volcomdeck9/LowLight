extends Node3D
## The Saltflats (piece 1 of the world expansion): flat reclaimed industrial land east of the harbour, ground at
## y = 0 inside plan.gd's squircle (FLATS_CENTRE, FLATS_HALF, FLATS_ROUND), ringed by a concrete seawall.
##
## Roads are the point of it. Every road is a centreline polyline (`roads`), 20 m wide (2+2 lanes of 3.5 m and a
## raised kerb strip each side). One smoothed distance field over all of them (`field`, a smooth union, so junction
## corners come out rounded) drives the ground: each 4 m cell of the land is cut along the field's iso-lines into
## carriageway (y 0), kerb strip (Y_KERB) and yard (Y_YARD), with kerb faces along the cuts. So curves and junctions
## are exact and no surface lies on another. The network: the PERIMETER LOOP (a rounded rectangle PERIMETER_INSET in
## from the seawall, LOOP_R corners), the FLATS STRAIGHT (x = STRAIGHT_X, loop to loop), superblock roads on the
## FLATS_PITCH lines (some left out where they would run beside the loop or under the north spur), and a street
## through each plan.PORTALS point (`PORTAL_STREETS`).
##
## Buildings and props are flats_props.gd (zones of use: sheds, tank farm, cranes and containers on the east quay,
## datacentre, power plant, yards, and the Knot Sump under the interchange). Everything is merged per material per
## AREA square (one collision body each) and drawn with world.mat's shader through island.defs, lit from the
## island's light pool. Own RNG (SEED); draws nothing from the world's, the island's or the stalls'.

const Plan := preload("res://scripts/expansion/plan.gd")
const Tex := preload("res://scripts/textures.gd")
const FTex := preload("res://scripts/expansion/flats_tex.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Hangar := preload("res://scripts/expansion/flats_hangar.gd")

const SEED := 90217
const AREA := 120.0          # batches and collision bodies per AREA square (the superblock pitch)
const CELL := 4.0            # ground grid
const LANE := 3.5
const CARRIAGE := 7.0        # half width of the carriageway (2+2 lanes)
const KERB := Plan.FLATS_ROAD / 2.0   # half width of the road with its kerb strips
const LOOP_R := 130.0        # corner radius of the Perimeter Loop (centreline)
const FILLET := 7.0          # smooth-union radius: rounds the kerbs at junctions
const STEP := 3.0            # polyline sampling
const Y_KERB := 0.12
const Y_YARD := 0.04
const WALL_T := 1.2          # seawall parapet thickness
const WALL_TOP := 1.0
const QUAY_TOP := 0.35       # the quay's low edge (with bollards) instead of a parapet
const WALL_FOOT := -2.6
const LAMP_EVERY := 46.0
const SODIUM := Color(1.0, 0.6, 0.24)
const FAR := 0       # visibility tiers for batches: always drawn (fog hides it), ...
const MID := 1       # ... buildings' smaller parts, ...
const NEAR := 2      # ... clutter
const RANGE := [0.0, 700.0, 380.0]
const AMBIENT := Vector3(0.36, 0.32, 0.46)   # base light outside the Sump (the city's is 0.24, 0.21, 0.34)
## Superblock roads, [axis, line, from, to] in world metres: "x" runs north-south along x = line.
const GRID_ROADS := [
	["x", 600.0, -120.0, 306.0],     # not north of -120: the north spur comes down over that line
	["x", 840.0, -306.0, 306.0],
	["z", -120.0, 454.0, 986.0],
	["z", 120.0, 454.0, 720.0],      # west of the Straight; east of it the portal street on z = 90 takes over
]
## Streets through the portals: [portal name, start, end] (x, z).
const PORTAL_STREETS := [
	["flats west", Vector2(470.0, 112.0), Vector2(470.0, 240.0)],       # from just past the ramp's touchdown (z 103; the deck runs under the street there), across z = 120, into the loop's south-west corner
	["flats knot east", Vector2(700.0, 90.0), Vector2(986.0, 90.0)],    # on east to the loop
	["flats north", Vector2(600.0, -306.0), Vector2(600.0, -345.0)],    # out through the seawall onto the kiln causeway (piece 2)
	["flats south", Vector2(690.0, 306.0), Vector2(690.0, 347.0)],      # out through the seawall onto the south arterial (piece 3)
]

var w                        # the world
var island
var rng := RandomNumberGenerator.new()
var roads: Array = []        # {"name", "pts": PackedVector2Array, "closed", "fast"}
var seg_hash := {}           # Vector2i -> Array of [road index, a, b]
var batches := {}            # Vector2i area -> {"st": {"key#tier": SurfaceTool}, "body", "centre"}
var parts: Array = []        # committed: {"mats", "centre"}
var wall: PackedVector2Array # the seawall's line (outer face), every ~3 m, closed
var props                    # flats_props.gd
var drop_names: Array = []
var counts := {}             # tier -> triangles, for the report
var lamps: Array = []        # lamp feet, so props keep clear of them
var hangar := {}             # flats_hangar.gd's record (the HARROW's hangar): spot, yaw, warp, centre, door


func plan(world) -> void:
	w = world
	rng.seed = SEED
	_plan_roads()
	_index()
	_plan_wall()


# --- geometry: the squircle -------------------------------------------------------------

static func inside(p: Vector3) -> bool:
	var e := Plan.FLATS_ROUND
	var x := absf(p.x - Plan.FLATS_CENTRE.x) / Plan.FLATS_HALF.x
	var z := absf(p.z - Plan.FLATS_CENTRE.y) / Plan.FLATS_HALF.y
	return pow(x, 1.0 / e) + pow(z, 1.0 / e) <= 1.0


## Roughly how far outside the seawall's line p is, in metres (negative on the land).
static func edge(p: Vector2) -> float:
	var e := Plan.FLATS_ROUND
	var x := absf(p.x - Plan.FLATS_CENTRE.x) / Plan.FLATS_HALF.x
	var z := absf(p.y - Plan.FLATS_CENTRE.y) / Plan.FLATS_HALF.y
	var r := pow(pow(x, 1.0 / e) + pow(z, 1.0 / e), e)
	return (r - 1.0) * 320.0


## The seawall line: the squircle sampled by angle, then resampled to about STEP metres.
func _plan_wall() -> void:
	var raw := PackedVector2Array()
	var e := Plan.FLATS_ROUND * 2.0
	for k in 2000:
		var t := TAU * float(k) / 2000.0
		var c := cos(t)
		var s := sin(t)
		raw.append(Plan.FLATS_CENTRE + Vector2(Plan.FLATS_HALF.x * signf(c) * pow(absf(c), e),
			Plan.FLATS_HALF.y * signf(s) * pow(absf(s), e)))
	wall = PackedVector2Array([raw[0]])
	var acc := 0.0
	for k in range(1, raw.size()):
		acc += raw[k].distance_to(raw[k - 1])
		if acc >= STEP:
			wall.append(raw[k])
			acc = 0.0


# --- the roads ---------------------------------------------------------------------------

func _plan_roads() -> void:
	var c := Plan.FLATS_CENTRE
	var hx := Plan.FLATS_HALF.x - Plan.PERIMETER_INSET
	var hz := Plan.FLATS_HALF.y - Plan.PERIMETER_INSET
	# The Perimeter Loop, clockwise from the middle of the north side.
	var loop := PackedVector2Array()
	var corners := [[Vector2(hx - LOOP_R, -hz + LOOP_R), -PI / 2.0], [Vector2(hx - LOOP_R, hz - LOOP_R), 0.0],
		[Vector2(-hx + LOOP_R, hz - LOOP_R), PI / 2.0], [Vector2(-hx + LOOP_R, -hz + LOOP_R), PI]]
	for k in 4:
		var centre: Vector2 = c + corners[k][0]
		var a0: float = corners[k][1]
		# The straight leading into this corner.
		var start: Vector2 = loop[loop.size() - 1] if loop.size() > 0 else c + Vector2(0.0, -hz)
		var arc0 := centre + Vector2.from_angle(a0) * LOOP_R
		_append_line(loop, start, arc0, loop.size() == 0)
		var n := ceili(LOOP_R * PI / 2.0 / STEP)
		for m in range(1, n + 1):
			loop.append(centre + Vector2.from_angle(a0 + PI / 2.0 * float(m) / float(n)) * LOOP_R)
	_append_line(loop, loop[loop.size() - 1], loop[0], false)
	loop.remove_at(loop.size() - 1)   # closed: the last point would repeat the first
	_add("perimeter loop", loop, true, true)
	var straight := PackedVector2Array()
	_append_line(straight, Vector2(Plan.STRAIGHT_X, c.y - hz), Vector2(Plan.STRAIGHT_X, c.y + hz), true)
	_add("flats straight", straight, false, true)
	for g in GRID_ROADS:
		var pts := PackedVector2Array()
		var a: Vector2 = Vector2(g[1], g[2]) if g[0] == "x" else Vector2(g[2], g[1])
		var b: Vector2 = Vector2(g[1], g[3]) if g[0] == "x" else Vector2(g[3], g[1])
		_append_line(pts, a, b, true)
		_add("%s %d" % [g[0], int(g[1])], pts, false, false)
	for s in PORTAL_STREETS:
		var pts := PackedVector2Array()
		_append_line(pts, s[1], s[2], true)
		_add(s[0], pts, false, false)


## Points from a to b about STEP apart (a itself only with `first`).
func _append_line(out: PackedVector2Array, a: Vector2, b: Vector2, first: bool) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / STEP))
	for m in range(0 if first else 1, n + 1):
		out.append(a.lerp(b, float(m) / float(n)))


func _add(name: String, pts: PackedVector2Array, closed: bool, fast: bool) -> void:
	roads.append({"name": name, "pts": pts, "closed": closed, "fast": fast})


const HASH := 16.0
const REACH := 24.0          # the field is exact this far from a centreline; further, it is "far"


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


## Distance from p to each road's centreline nearby: road index -> metres.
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


## The road network's distance field at p: a smooth union of every road's distance (REACH or more far away).
func field(p: Vector2) -> float:
	var res := REACH
	var near_roads := _near(p)
	for ri in near_roads:
		res = _smin(res, near_roads[ri], FILLET)
	return res


## The plain distance to the nearest centreline other than road `skip` (REACH or more far away).
func other(p: Vector2, skip: int) -> float:
	var res := REACH
	var near_roads := _near(p)
	for ri in near_roads:
		if ri != skip:
			res = minf(res, near_roads[ri])
	return res


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## True on a carriageway (or within `pad` metres of one).
func on_road(p: Vector3, pad := 0.0) -> bool:
	return inside(p) and field(Vector2(p.x, p.z)) < CARRIAGE + pad


# --- queries (outlands.gd) -----------------------------------------------------------------

func land_at(p: Vector3) -> float:
	return 0.0 if inside(p) else NAN


func deck_at(_p: Vector3) -> float:
	return NAN


func covers(p: Vector3) -> bool:
	return inside(p)


func safe_at(p: Vector3) -> bool:
	return inside(p) and absf(p.y) < 1.0 and edge(Vector2(p.x, p.z)) < -WALL_T - 1.0


## Where a summoned vehicle goes on the Saltflats: the outside lane of the nearest road, a few metres ahead of the
## player, clear of junctions, other vehicles and low decks. [position, direction] or [].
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
		var right := Vector2(-t.y, t.x)       # right-hand traffic: the outside lane is on the right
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


## The phone's MAP: shapes in world metres. {"polys": [[PackedVector2Array, Color]], "lines": [[PackedVector2Array,
## Color, width]], "labels": [[Vector2, String, Color]]}.
func map_shapes() -> Dictionary:
	var polys: Array = []
	var outline := PackedVector2Array()
	for k in range(0, wall.size(), 4):
		outline.append(wall[k])
	polys.append([outline, Color("3b3526")])
	var sump := PackedVector2Array()
	for k in 40:
		sump.append(Plan.KNOT + Vector2.from_angle(TAU * float(k) / 40.0) * Plan.KNOT_R * 0.85)
	polys.append([sump, Color("2a2119")])
	var lines: Array = []
	for r in roads:
		var line := PackedVector2Array()
		var pts: PackedVector2Array = r["pts"]
		for k in range(0, pts.size(), 3):
			line.append(pts[k])
		line.append(pts[0] if r["closed"] else pts[pts.size() - 1])
		lines.append([line, Color("5ce1f0") if r["fast"] else Color("9a917c"), 2.0 if r["fast"] else 1.5])
	var labels: Array = [[Plan.FLATS_CENTRE + Vector2(60.0, -200.0), "SALTFLATS", Color("c8b98f")],
		[Plan.KNOT + Vector2(-20.0, 0.0), "KNOT SUMP", Color("b0805a")]]
	return {"polys": polys, "lines": lines, "labels": labels}


## The district's extent on the phone's MAP (x, z metres).
func map_bounds() -> Rect2:
	return Rect2(Plan.FLATS_CENTRE - Plan.FLATS_HALF, Plan.FLATS_HALF * 2.0)


## Destinations for the phone's MAP list.
func map_marks() -> Array:
	var c := Plan.FLATS_CENTRE
	var hx := Plan.FLATS_HALF.x - Plan.PERIMETER_INSET
	var hz := Plan.FLATS_HALF.y - Plan.PERIMETER_INSET
	var corner := c + Vector2(hx - LOOP_R, hz - LOOP_R) + Vector2.from_angle(PI / 4.0) * LOOP_R
	return [
		{"name": "FLATS STRAIGHT", "pos": Vector3(Plan.STRAIGHT_X, 0.0, c.y - hz + 30.0)},
		{"name": "PERIMETER LOOP", "pos": Vector3(corner.x, 0.0, corner.y)},
		{"name": "KNOT SUMP", "pos": Vector3(Plan.KNOT.x - 40.0, 0.0, Plan.KNOT.y - 30.0)},
		{"name": "EAST QUAY", "pos": Vector3(c.x + Plan.FLATS_HALF.x - 14.0, 0.0, c.y + 30.0)},
		{"name": "HANGAR 07", "pos": hangar.get("door", Vector3(Plan.STRAIGHT_X + 34.0, 0.0, 40.0))},
	]


# --- building -------------------------------------------------------------------------------

func build() -> void:
	island = w.island
	var t0 := Time.get_ticks_msec()
	_materials()
	_ground()
	_seawall()
	_markings()
	_lamps()
	_bridgeheads()
	props = Props.new()
	props.build(self)
	hangar = Hangar.build(self)   # after the props, on yard they left empty; draws no random numbers
	_courier_points()
	_commit()
	if OS.get_environment("LOWLIGHT_FLATS_STATS") != "":
		print("SALTFLATS: built in %d ms, triangles far %d mid %d near %d, areas %d, lights %d" % [
			Time.get_ticks_msec() - t0, counts.get(FAR, 0), counts.get(MID, 0), counts.get(NEAR, 0), parts.size(), props.lights + lamps.size()])


func light() -> void:
	for p in parts:
		island._light_materials(p["mats"], p["centre"], AREA * 0.71 + 24.0, w.MAX_LIGHTS)


func _materials() -> void:
	island._def("fl_yard", FTex.get_tex("yard"))
	island._def("fl_corrugated", FTex.get_tex("corrugated"))
	island._def("fl_tank", FTex.get_tex("tank"))
	island._def("fl_amber", Tex.Hd.gritted(Tex.noise(rng, Color(0.78, 0.6, 0.18), 0.06), "paint"))
	island._def("fl_sodium", Tex.noise(rng, Color(1.0, 0.66, 0.32), 0.0), 1.0)
	island._def("fl_fire", Tex.noise(rng, Color(1.0, 0.45, 0.12), 0.1), 1.0)
	island._def("fl_steel", Tex.Hd.gritted(Tex.noise(rng, Color(0.22, 0.23, 0.25), 0.06), "metal"))
	island._def("fl_bollard", Tex.Hd.gritted(Tex.noise(rng, Color(0.12, 0.12, 0.13), 0.04), "metal"))
	island._def("fl_water", Tex.water(rng), 0.0, Color(0.6, 0.6, 0.7))
	island._def("fl_shutter", Tex.shutter(rng, Color(0.40, 0.41, 0.44), true))
	island._def("fl_shutter2", Tex.shutter(rng, Color(0.36, 0.30, 0.22), false))
	if not island.defs.has("hazard"):
		island._def("hazard", Tex.hazard(rng))


## The batch for material `key` in the area holding p, in visibility tier `tier`.
func batch(key: String, p: Vector3, tier := FAR) -> SurfaceTool:
	var b := area(p)
	var k := "%s#%d" % [key, tier]
	if not b["st"].has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		b["st"][k] = st
	return b["st"][k]


func area(p: Vector3) -> Dictionary:
	var id := Vector2i(floori((p.x - Plan.FLATS_CENTRE.x) / AREA), floori((p.z - Plan.FLATS_CENTRE.y) / AREA))
	if not batches.has(id):
		var body := StaticBody3D.new()
		add_child(body)
		batches[id] = {"st": {}, "body": body, "tris": {},
			"centre": Vector3(Plan.FLATS_CENTRE.x + (id.x + 0.5) * AREA, 0.0, Plan.FLATS_CENTRE.y + (id.y + 0.5) * AREA)}
	return batches[id]


## Collision box in the area's body.
func solid(centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	area(centre)["body"].add_child(cs)


## A triangle whose front faces `facing` (Godot's front faces wind clockwise).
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


func light_at(pos: Vector3, col: Color, strength := 1.0) -> void:
	island._light(pos, col, strength)


# --- the ground ----------------------------------------------------------------------------

## The land, cell by cell, cut along the seawall line and the road field's iso-lines.
func _ground() -> void:
	var x0 := Plan.FLATS_CENTRE.x - Plan.FLATS_HALF.x - CELL
	var z0 := Plan.FLATS_CENTRE.y - Plan.FLATS_HALF.y - CELL
	var nx := ceili((Plan.FLATS_HALF.x * 2.0 + CELL * 2.0) / CELL)
	var nz := ceili((Plan.FLATS_HALF.y * 2.0 + CELL * 2.0) / CELL)
	var vals: Array[Vector4] = []
	vals.resize((nx + 1) * (nz + 1))
	for i in nx + 1:
		for j in nz + 1:
			var p := Vector2(x0 + i * CELL, z0 + j * CELL)
			var g := edge(p)
			vals[i * (nz + 1) + j] = Vector4(p.x, p.y, field(p) if g < CELL * 2.0 else REACH, g)
	var rows := {}   # Vector2i area -> {z row index -> PackedByteArray of solid cells}: collision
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
			var mid := Vector2(x0 + (i + 0.5) * CELL, z0 + (j + 0.5) * CELL)
			if edge(mid) < 0.0 or (edge(mid) < CELL * 1.5 and _low_deck(mid)):
				_mark_solid(rows, mid.x, mid.y)
	_ground_collision(rows)


## True where a road deck at ground level (the kiln causeway's foot) passes over a cell on the seawall's line: the
## ground's collision runs on under it to the wall's outer face, so the deck's first sections, which start where
## the land ends at the deck's middle, leave no hole beside it where the wall crosses at a slant (the road audit,
## 2 Dec 2026: the causeway's west lane dropped 0.7 m into one).
func _low_deck(p: Vector2) -> bool:
	if w.roads == null:
		return false
	var h: float = w.roads.deck_height(Vector3(p.x, 0.0, p.y), CELL)
	return not is_nan(h) and h < 1.0


## Splits a convex polygon of Vector4(x, z, field, edge) at value t of component idx: [below, above, cut points].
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


## One piece of land: carriageway, kerb strip and yard, with kerb faces between them.
func _surface(poly: Array) -> void:
	if poly.size() < 3:
		return
	var lo := INF
	var hi := -INF
	for v: Vector4 in poly:
		lo = minf(lo, v.z)
		hi = maxf(hi, v.z)
	if lo >= KERB:
		_flat(poly, "fl_yard", Y_YARD, 8.0)
		return
	if hi < CARRIAGE:
		_flat(poly, "road", 0.0, 4.0)
		return
	var s1 := _split(poly, 2, CARRIAGE)
	_flat(s1[0], "road", 0.0, 4.0)
	var s2 := _split(s1[1], 2, KERB)
	_flat(s2[0], "paving", Y_KERB, 4.0)
	_flat(s2[1], "fl_yard", Y_YARD, 8.0)
	_kerb_face(s1[2], s1[0], 0.0, Y_KERB)
	_kerb_face(s2[2], s2[1], Y_YARD, Y_KERB)


func _flat(poly: Array, key: String, y: float, tile: float) -> void:
	if poly.size() < 3:
		return
	var c := Vector3.ZERO
	for v: Vector4 in poly:
		c += Vector3(v.x, y, v.y)
	var st := batch(key, c / float(poly.size()))
	var p0: Vector4 = poly[0]
	for k in range(1, poly.size() - 1):
		var p1: Vector4 = poly[k]
		var p2: Vector4 = poly[k + 1]
		tri(st, Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(p2.x, y, p2.y),
			Vector2(p0.x, p0.y) / tile, Vector2(p1.x, p1.y) / tile, Vector2(p2.x, p2.y) / tile, Vector3.UP)
		_count(FAR, 1)


## A kerb face along a cut, from y0 to y1, facing the low side (whose piece is `low`).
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
	var st := batch("paving", Vector3(a.x, 0.0, a.y))
	var l := a.distance_to(b) / 4.0
	var q := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
	var uv := [Vector2(0, 0.06), Vector2(l, 0.06), Vector2(l, 0), Vector2(0, 0)]
	var f := Vector3(n.x, 0.0, n.y)
	tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], f)
	tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], f)
	_count(FAR, 2)


func _mark_solid(rows: Dictionary, x: float, z: float) -> void:
	var id := Vector2i(floori((x - Plan.FLATS_CENTRE.x) / AREA), floori((z - Plan.FLATS_CENTRE.y) / AREA))
	if not rows.has(id):
		rows[id] = {}
	var row := floori(z / CELL)
	if not rows[id].has(row):
		rows[id][row] = []
	rows[id][row].append(x)


## The ground's collision: per area, one box per run of solid cells along each row, top at y = 0.
func _ground_collision(rows: Dictionary) -> void:
	for id in rows:
		for row in rows[id]:
			var xs: Array = rows[id][row]
			xs.sort()
			var start: float = xs[0]
			var last: float = xs[0]
			for k in range(1, xs.size() + 1):
				var x: float = xs[k] if k < xs.size() else INF
				if x - last > CELL * 1.5:
					var z := (float(row) + 0.5) * CELL
					var lo := start - CELL / 2.0
					var hi := last + CELL / 2.0
					solid(Vector3((lo + hi) / 2.0, -0.5, z), Basis.IDENTITY, Vector3(hi - lo, 1.0, CELL))
					start = x
				last = x


# --- the seawall -----------------------------------------------------------------------------

func _quay(p: Vector2) -> bool:
	var d := p - Plan.FLATS_CENTRE
	return d.x > Plan.FLATS_HALF.x * 0.8 and absf(d.y) < Plan.FLATS_HALF.y * 0.62


## The seawall: a parapet (a low quay edge with bollards along the east quay) on the land's edge, its outer face
## running down into the water, and an invisible wall above it so nothing drives off.
func _seawall() -> void:
	var n := wall.size()
	for k in n:
		var a := wall[k]
		var b := wall[(k + 1) % n]
		var t := (b - a).normalized()
		var out := Vector2(t.y, -t.x)
		if edge(a + out * 2.0) < edge(a):
			out = -out
		if w.roads != null:
			var low: float = w.roads.deck_height(Vector3((a.x + b.x) / 2.0, 0.0, (a.y + b.y) / 2.0), 0.8)
			if not is_nan(low) and low < 4.0:
				continue     # a road leaves the land here at its level (the kiln causeway): no wall across it
		var top := QUAY_TOP if _quay(a) else WALL_TOP
		var inner_a := a - out * WALL_T
		var inner_b := b - out * WALL_T
		var st := batch("concrete", Vector3(a.x, 0.0, a.y))
		var l := a.distance_to(b) / 2.0
		var A := Vector3(a.x, 0.0, a.y)
		var B := Vector3(b.x, 0.0, b.y)
		var IA := Vector3(inner_a.x, 0.0, inner_a.y)
		var IB := Vector3(inner_b.x, 0.0, inner_b.y)
		var up := Vector3(0.0, top, 0.0)
		var foot := Vector3(0.0, WALL_FOOT, 0.0)
		var o3 := Vector3(out.x, 0.0, out.y)
		# outer face, top, inner face
		_quad(st, [A + foot, B + foot, B + up, A + up], [Vector2(0, (top - WALL_FOOT) / 2.0), Vector2(l, (top - WALL_FOOT) / 2.0), Vector2(l, 0), Vector2(0, 0)], o3)
		_quad(st, [A + up, B + up, IB + up, IA + up], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.6), Vector2(0, 0.6)], Vector3.UP)
		_quad(st, [IA, IB, IB + up, IA + up], [Vector2(0, top / 2.0), Vector2(l, top / 2.0), Vector2(l, 0), Vector2(0, 0)], -o3)
		_count(FAR, 6)
		var mid := (A + B) / 2.0
		var axes := Basis(Vector3(t.x, 0.0, t.y), Vector3.UP, Vector3(t.x, 0.0, t.y).cross(Vector3.UP))
		solid(mid - o3 * WALL_T / 2.0 + Vector3(0.0, 2.0, 0.0), axes, Vector3(a.distance_to(b) + 0.4, 6.0, WALL_T))
		if top == QUAY_TOP:
			if k % 6 == 0:   # a bollard every 18 m or so
				var bp := (IA + A) / 2.0 + Vector3(0.0, top, 0.0)
				Props.post(self, "fl_bollard", bp, 0.32, 0.7, 8, NEAR)
				Props.post(self, "fl_bollard", bp + Vector3(0.0, 0.7, 0.0), 0.42, 0.12, 8, NEAR)
		elif k % 3 == 0:
			# A fitting on the parapet every 9 m; one in three is a small sodium lamp, the rest are dark (30 Nov: no
			# rows of coloured dots). Same boxes, so nothing moves.
			Props.box(self, "lamp" if k % 9 == 0 else "metal", Vector3(mid.x, top + 0.04, mid.z) - o3 * WALL_T / 2.0, Vector3(0.25, 0.08, 0.25), 0.0, MID, false, 0.0)


func _quad(st: SurfaceTool, q: Array, uv: Array, facing: Vector3) -> void:
	tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], facing)
	tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], facing)


# --- markings and lamps ---------------------------------------------------------------------

## Edge lines, dashed lane lines and a double amber centre line down every road, left out across junctions.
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
				[0.2, 0.12, "fl_amber"], [-0.2, 0.12, "fl_amber"]]
			if k % 3 == 0:
				strips.append([LANE, 0.14, "marking"])
				strips.append([-LANE, 0.14, "marking"])
			for s in strips:
				_strip(pts[k], pts[k2], normals[k], normals[k2], s[0], s[1], s[2])


func _strip(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, off: float, wd: float, key: String) -> void:
	var y := 0.015
	var q := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var a0 := a + na * (off - wd / 2.0)
	var a1 := a + na * (off + wd / 2.0)
	var b0 := b + nb * (off - wd / 2.0)
	var b1 := b + nb * (off + wd / 2.0)
	q = [Vector3(a0.x, y, a0.y), Vector3(b0.x, y, b0.y), Vector3(b1.x, y, b1.y), Vector3(a1.x, y, a1.y)]
	var st := batch(key, q[0], MID)
	_quad(st, q, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.UP)
	_count(MID, 2)


## Sodium lamps, sparse, alternating sides of every road; fewer and dimmer in the Knot Sump.
func _lamps() -> void:
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		var pts: PackedVector2Array = r["pts"]
		var n := pts.size()
		var acc := LAMP_EVERY / 2.0
		var side := 1.0
		for k in range(1, n):
			acc += pts[k].distance_to(pts[k - 1])
			if acc < LAMP_EVERY:
				continue
			var t := (pts[k] - pts[k - 1]).normalized()
			var nrm := Vector2(-t.y, t.x) * side
			var foot := pts[k] + nrm * (KERB - 1.3)
			var sump := foot.distance_to(Plan.KNOT) < Plan.KNOT_R
			if other(foot, ri) < KERB + 5.0 or edge(foot) > -4.0:
				continue
			acc = 0.0
			side = -side
			if sump and (k / 8) % 2 == 0:
				continue
			_lamp(Vector3(foot.x, Y_KERB, foot.y), Vector3(-nrm.x, 0.0, -nrm.y), 0.55 if sump else 1.0)


func _lamp(foot: Vector3, over: Vector3, strength: float) -> void:
	if w.roads != null and not is_nan(w.roads.deck_height(foot, 1.5)) and w.roads.deck_height(foot, 1.5) < 13.0:
		return     # a highway deck passes low over this spot
	var tall := 9.0
	Props.post(self, "metal", foot, 0.13, tall, 6, MID)
	var head := foot + Vector3(0.0, tall, 0.0)
	Props.beam(self, "metal", head - Vector3(0.0, 0.1, 0.0), head + over * 2.4, 0.12, MID)
	Props.box(self, "fl_sodium", head + over * 2.2 - Vector3(0.0, 0.18, 0.0), Vector3(0.6, 0.16, 0.6),
		atan2(over.x, over.z), MID, false, 0.0)
	solid(foot + Vector3(0.0, 1.5, 0.0), Basis.IDENTITY, Vector3(0.3, 3.0, 0.3))
	light_at(head + over * 2.6 - Vector3(0.0, 0.9, 0.0), SODIUM, strength)
	lamps.append(Vector2(foot.x, foot.z))


## A portal street that stops at the seawall (none since piece 3: the north one runs on over the kiln causeway, the
## south one over the south arterial) gets a row of concrete barriers with hazard bands across the end, and an amber
## lamp. A street a road deck carries on from at its end is left open.
func _bridgeheads() -> void:
	for st in PORTAL_STREETS:
		var end: Vector2 = st[2]
		if st[0] != "flats south" or (w.roads != null and not is_nan(w.roads.deck_height(Vector3(end.x, 0.0, end.y), 1.0))):
			continue
		var a: Vector2 = st[1]
		var b: Vector2 = st[2]
		var t := (b - a).normalized()
		var across := Vector2(-t.y, t.x)
		var at := b + t * 2.5
		for k in 6:
			var p := at + across * (float(k) - 2.5) * 2.7
			var yaw := atan2(across.x, across.y) + PI / 2.0
			Props.box(self, "concrete", Vector3(p.x, 0.45, p.y), Vector3(2.5, 0.9, 0.8), yaw, MID, true, 1.0)
			Props.box(self, "hazard", Vector3(p.x, 0.62, p.y), Vector3(2.52, 0.22, 0.82), yaw, MID, false, 1.0)
		Props.post(self, "metal", Vector3(at.x, 0.0, at.y) + Vector3(across.x, 0.0, across.y) * 8.0, 0.1, 2.2, 6, MID)
		Props.box(self, "lamp", Vector3(at.x, 2.3, at.y) + Vector3(across.x, 0.0, across.y) * 8.0, Vector3(0.3, 0.3, 0.3), 0.0, MID, false, 0.0)
		light_at(Vector3(at.x, 2.5, at.y), Color(1.0, 0.65, 0.2), 0.6)


# --- courier points ---------------------------------------------------------------------------

## Two drop points (the east quay, the Knot Sump) and a courier terminal by the Flats Straight, made the way
## island.gd and heights.gd make theirs, so they join the courier work.
func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var quay := Vector3(Plan.FLATS_CENTRE.x + Plan.FLATS_HALF.x - 13.0, 0.6, Plan.FLATS_CENTRE.y + 34.0)
	var sump := Vector3(600.0 - KERB + 1.2, 0.6, 96.0)
	for place in [["SALTFLATS QUAY", quay], ["KNOT SUMP", sump]]:
		var pos: Vector3 = place[1]
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true, self)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		drop_names.append(place[0])
		light_at(pos + Vector3(-1.2, 1.0, 0.0), green, 0.6)
	var amber: Color = w.NEON[2]
	var at := Vector3(Plan.STRAIGHT_X + KERB - 1.2, 0.8, -60.0)
	var terminal: Node3D = w.box(at, Vector3(1.0, 1.6, 1.0),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true, self)
	terminal.name = "FLATS TERMINAL"
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", w.job_prompt)
	terminal.set_meta("action", w.take_job.bind(at))
	terminal.set_meta("gesture", "interact")
	light_at(at + Vector3(-1.4, 0.8, 0.0), amber, 1.0)


# --- commit ----------------------------------------------------------------------------------

func _count(tier: int, tris: int) -> void:
	counts[tier] = counts.get(tier, 0) + tris


func _commit() -> void:
	for id in batches:
		var b: Dictionary = batches[id]
		var mats: Array = []
		# Open land with sparse lamps: a brighter base light than the city's (as the Heights have), except in the
		# Knot Sump, which stays dim.
		var sump: bool = Vector2(b["centre"].x, b["centre"].z).distance_to(Plan.KNOT) < Plan.KNOT_R * 0.75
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
			if not sump:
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
