extends RefCounted
## Contoured bodies (1 Dec 2026; the user wanted "full car contours", the VESPER's family taken further).
## A recipe opts in with "contour": {...}; car.gd then builds its body skin here instead of car_shape.gd's wedge.
## - Along the car the stations are joined by a Catmull-Rom curve (`loft`), so plan and profile flow.
## - The cross-section (`ring`) keeps the wedge's eight key points (so vehicle_tex.gd's bands still land: the
##   v of a point between two keys is blended between theirs) but bows the runs between them outward: a rolled
##   sill, a full flank, a rounded shoulder, a crowned deck. The floor edge and the character line stay sharp
##   creases (the point is doubled, so each side keeps its own normals); `deck_crease` sharpens the deck edge.
## - Fenders swell out and up over each wheel (`haunch`, `lift`, over `reach` wheel radii either side).
## - `valley` lowers the deck's centre between the front wings, ahead of the windscreen (the bonnet sits
##   between raised fenders); `rear_valley` does the same behind the glass.
## - `skin` shades smoothly: each vertex's normal is the mean of the faces round it (creases excepted).
## Keys (all optional, metres unless said): haunch 0.05, lift 0.025, reach 1.8 (wheel radii), valley 0,
## rear_valley 0, flank 0.035, shoulder 0.03, crown 0.03, sill 0.012, crease true, deck_crease false.
## Boxy (4 Dec 2026; the user found the swollen fenders and drooping beak noses unnatural and asked for the 80s
## wedge boxiness of the period's Italian sports cars, given a cyberpunk take): every contoured body is now built
## BOXY unless its recipe says "boxy": false. Flat slab panels joined at crisp creases: no fender swell or rise
## (`haunch`, `lift` 0; a fender that would not clear its arch is a recipe to fix: the body's shoulder must stand
## BOXY_CLEAR over the arch top, `shortfall` says by how much it misses), no sunken bonnet (`valley` 0), the bows
## between keys held to BOXY_BOW at most, creases at the floor edge, the character line, the shoulder and the deck
## edge. Along the car the Catmull-Rom loft stays, so a recipe's straight wedge line stays straight.
## Nothing here draws random numbers.

const Shape := preload("res://scripts/car_shape.gd")

const DEFAULTS := {
	"haunch": 0.05, "lift": 0.025, "reach": 1.8, "valley": 0.0, "rear_valley": 0.0,
	"flank": 0.035, "shoulder": 0.03, "crown": 0.03, "sill": 0.012, "crease": true, "deck_crease": false,
}
const BOXY_BOW := {"flank": 0.0, "shoulder": 0.0, "crown": 0.0, "sill": 0.0}
const LEDGE := 0.045           # boxy: how far the upper flank steps in at the shoulder ledge (share of the half width)
const BOXY_CLEAR := 0.03          # metres a boxy body's shoulder stands over its arch top (2r + 0.05) at least
const CLEAR := 0.035              # metres the shoulder stands over the arch lip at least
const TOP_SWELL := 0.7            # the swell over the arch's top corners, as a share of its peak
const STEP := 0.2                 # metres between lofted stations at most
## Samples per run between keys (K0..K7) and how much each run bows (key into the params, or "" for straight).
const RUNS := [[2, ""], [1, "sill"], [3, "flank_low"], [3, "flank"], [2, "tuck"], [3, "shoulder"], [4, "crown"]]


static func params(spec: Dictionary) -> Dictionary:
	var p := DEFAULTS.duplicate()
	var own: Dictionary = spec.get("contour", {})
	for k in own:
		p[k] = own[k]
	p["boxy"] = bool(own.get("boxy", true))
	if p["boxy"]:
		p["haunch"] = 0.0
		p["lift"] = 0.0
		p["lifts"] = []
		p["valley"] = 0.0
		p["rear_valley"] = 0.0
		p["crease"] = true
		p["deck_crease"] = true
		for k in BOXY_BOW:
			p[k] = minf(float(p[k]), float(BOXY_BOW[k]))
		p["flank_low"] = 0.55 * float(p["flank"])
		p["tuck"] = 0.4 * float(p["flank"])
		return p
	p["flank_low"] = 0.55 * float(p["flank"])
	p["tuck"] = 0.4 * float(p["flank"])
	# Each fender rises at least far enough that its shoulder clears the wheel arch's lip (car_shape.gd `arch`:
	# top 2r + 0.05, lip 0.06, or 0.09 with flares) by CLEAR, over the arch's flat top (where the swell is at
	# least TOP_SWELL of its peak).
	var lip := 0.09 if spec.get("flares", false) else 0.06
	var lifts: Array = []
	var skin: Dictionary = spec.get("skin", {})
	if not skin.get("arches", true) or spec.get("fly", false):
		# Open wheels (or pods): nothing to swell over, no arch to clear.
		p["haunch"] = 0.0
		p["lifts"] = []
		p["lift"] = 0.0
		return p
	for wh in spec.get("wheels", []):
		var r := float(wh[2])
		var need := 2.0 * r + 0.05 + lip + CLEAR - _at(spec["body"], float(wh[0]), 3)
		lifts.append(maxf(float(p["lift"]), need / TOP_SWELL))
	p["lifts"] = lifts
	return p


## The boxy section's eight keys (same order and texture bands as Shape.wedge_ring): nearly rectangular. A short
## chamfer under the sill, a straight flank out to the character line, then the shoulder ledge: a shelf stepping in
## LEDGE of the width, an upright upper flank, and a narrow chamfer to a flat deck.
static func boxy_ring(w: float, floor_y: float, shoulder: float, top: float, top_ratio: float) -> PackedVector2Array:
	var h := shoulder - floor_y
	var inner := (1.0 - LEDGE) * w
	return PackedVector2Array([
		Vector2(0.0, floor_y), Vector2(0.9 * w, floor_y), Vector2(0.985 * w, floor_y + 0.16 * h),
		Vector2(w, floor_y + 0.58 * h), Vector2(inner, floor_y + 0.63 * h), Vector2(inner - 0.005 * w, shoulder),
		Vector2(maxf(minf(top_ratio + 0.08, 0.95), 0.0) * inner, top), Vector2(0.0, top + 0.005),
	])


## Metres a boxy body's shoulder misses clearing each arch by (0 or less: clear). For checks and tools.
static func shortfall(spec: Dictionary) -> Array:
	var out: Array = []
	for wh in spec.get("wheels", []):
		out.append(2.0 * float(wh[2]) + 0.05 + BOXY_CLEAR - _at(spec["body"], float(wh[0]), 3))
	return out


## The stations joined by a Catmull-Rom curve, no gap longer than STEP. The ends are held (no overshoot past
## the nose or tail).
static func loft(stations: Array) -> Array:
	var out: Array = []
	var n := stations.size()
	for i in n - 1:
		var p0: Array = stations[maxi(i - 1, 0)]
		var p1: Array = stations[i]
		var p2: Array = stations[i + 1]
		var p3: Array = stations[mini(i + 2, n - 1)]
		var steps := maxi(1, int(ceil(absf(float(p1[0]) - float(p2[0])) / STEP)))
		for k in steps:
			var t := float(k) / float(steps)
			var row: Array = []
			for c in p1.size():
				var v: float = 0.5 * ((2.0 * p1[c]) + (-p0[c] + p2[c]) * t
					+ (2.0 * p0[c] - 5.0 * p1[c] + 4.0 * p2[c] - p3[c]) * t * t
					+ (-p0[c] + 3.0 * p1[c] - 3.0 * p2[c] + p3[c]) * t * t * t)
				if c == 0:
					v = lerpf(p1[0], p2[0], t)        # z stays evenly spaced
				else:
					# Keep each value inside its neighbours' range: no bulge past a station.
					v = clampf(v, minf(p1[c], p2[c]) - 0.02, maxf(p1[c], p2[c]) + 0.02)
				row.append(v)
			out.append(row)
	out.append(stations[n - 1])
	return out


## The swell over the wheels at z, 0..1 (cosine bump over `reach` radii each side of each axle).
static func swell(z: float, wheels: Array, p: Dictionary) -> float:
	return _swell(z, wheels, p)[0]


## [out share 0..1, rise in metres] at z: the strongest wheel's bump, its rise from that wheel's lift.
static func _swell(z: float, wheels: Array, p: Dictionary) -> Array:
	var s := 0.0
	var up := 0.0
	var lifts: Array = p.get("lifts", [])
	for i in wheels.size():
		var wh: Array = wheels[i]
		var d := absf(z - float(wh[0])) / maxf(float(wh[2]) * float(p["reach"]), 0.05)
		if d < 1.0:
			var b := 0.5 + 0.5 * cos(PI * d)
			s = maxf(s, b)
			up = maxf(up, b * (float(lifts[i]) if i < lifts.size() else float(p["lift"])))
	return [s, up]


## The key points K0..K7 of the section at a lofted station [z, w, floor, shoulder, top].
static func keys(st: Array, top_ratio: float, wheels: Array, p: Dictionary, glass_front: float, glass_rear: float,
		nose: float, tail: float) -> PackedVector2Array:
	var k := Shape.wedge_ring(st[1], st[2], st[3], st[4], top_ratio)
	var z: float = st[0]
	var sw := _swell(z, wheels, p)
	var out := float(p["haunch"]) * float(sw[0])
	var up: float = sw[1]
	k[3].x += 0.7 * out
	k[4].x += out
	k[5].x += out
	k[6].x += 0.8 * out
	k[4].y += 0.4 * up
	k[5].y += up
	k[6].y += up
	# The bonnet between the wings (ahead of the glass), the engine lid between the haunches (behind it).
	var front := smoothstep(glass_front + 0.05, glass_front + 0.5, z) * (1.0 - smoothstep(nose - 0.3, nose + 0.01, z))
	var rear := smoothstep(-glass_rear + 0.05, -glass_rear + 0.5, -z) * (1.0 - smoothstep(-tail - 0.3, -tail + 0.01, -z))
	if p.get("boxy", false):
		k = boxy_ring(st[1], st[2], st[3], st[4], top_ratio)
	var dip := float(p["valley"]) * front + float(p["rear_valley"]) * rear
	k[7].y = maxf(k[7].y - dip, k[5].y - 0.02)
	return k


## Right half of the contoured section, floor centre to deck centre, and each point's v on the body skin.
static func ring(st: Array, top_ratio: float, wheels: Array, p: Dictionary, glass_front: float, glass_rear: float,
		nose: float, tail: float) -> Array:
	var k := keys(st, top_ratio, wheels, p, glass_front, glass_rear, nose, tail)
	var pts := PackedVector2Array([k[0]])
	var vs := PackedFloat32Array([Shape.RING_V[0]])
	for r in RUNS.size():
		var a := k[r]
		var b := k[r + 1]
		var n: int = RUNS[r][0]
		var bow := 0.0 if RUNS[r][1] == "" else float(p[RUNS[r][1]])
		var d := b - a
		var out := Vector2(d.y, -d.x).normalized()     # outward on the right half (up on the deck)
		for i in range(1, n + 1):
			var t := float(i) / float(n)
			if r == RUNS.size() - 1:
				# The crown (deck edge to centre line) rises straight up to one dome over the whole deck, flat at
				# the centre: a bow that went back to zero there made a W across the bonnet (two humps over a
				# sunken middle; 1 Dec 2026 cleanup).
				pts.append(a.lerp(b, t) + Vector2(0.0, bow * (1.0 - (1.0 - t) * (1.0 - t))))
			else:
				pts.append(a.lerp(b, t) + out * bow * sin(PI * t))
			vs.append(lerpf(Shape.RING_V[r], Shape.RING_V[r + 1], t))
		# Creases: the key point doubled, so the faces either side keep their own normals.
		if (r + 1 == 1 or (r + 1 == 3 and p["crease"]) or (r + 1 == 6 and p["deck_crease"])) and r + 1 < 7:
			pts.append(b)
			vs.append(Shape.RING_V[r + 1])
	return [pts, vs]


## The body's half width at height y on its section at z (for the arches and anything fitted to the skin).
static func half_x(rows: Array, z: float, y: float, top_ratio: float, wheels: Array, p: Dictionary,
		glass_front: float, glass_rear: float, nose: float, tail: float) -> float:
	var st := [z, _at(rows, z, 1), _at(rows, z, 2), _at(rows, z, 3), _at(rows, z, 4)]
	var pts: PackedVector2Array = ring(st, top_ratio, wheels, p, glass_front, glass_rear, nose, tail)[0]
	var best := -1.0
	var side := pts.size() - 1 - int(RUNS[RUNS.size() - 1][0])    # the deck edge (K6): the side ends there
	if y >= pts[side].y:
		return pts[side].x
	for i in side:
		var a := pts[i]
		var b := pts[i + 1]
		if absf(b.y - a.y) < 1e-5:
			continue
		if y >= minf(a.y, b.y) and y <= maxf(a.y, b.y):
			best = maxf(best, lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)))
	if best < 0.0:
		return pts[1].x if y < pts[1].y else pts[pts.size() - 2].x
	return best


## A value of the lofted body at z (rows nose to tail, straight between the lofted rows, which are close).
static func _at(rows: Array, z: float, col: int) -> float:
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			return lerpf(a[col], b[col], (float(a[0]) - z) / maxf(float(a[0]) - float(b[0]), 0.001))
	return float(rows[0][col]) if z > float(rows[0][0]) else float(rows[rows.size() - 1][col])


## Smooth-shaded skin over grid[row][column] (closed round). Like car_shape.gd's flat_skin (same cuts in side
## view, same opening in the deck), but each vertex carries the mean normal of the faces round it, so curved
## panels shade as curves. Zero-area faces (a doubled crease point) are skipped and add nothing to a normal.
static func skin(grid: Array, uvs: Array, axis_y: float, cuts: Array = [], cut_min_x := 0.0,
		opening := PackedVector2Array(), flat := false) -> ArrayMesh:
	var rows := grid.size()
	var cols: int = grid[0].size()
	var acc: Array = []
	for i in rows:
		var line: Array = []
		line.resize(cols)
		line.fill(Vector3.ZERO)
		acc.append(line)
	var faces: Array = []    # [corner indices (Vector2i x3), face normal]
	# The grid is wound the same way everywhere, so one sign turns every face outward: take it from a vote of the
	# faces whose outward side is plain (well away from the nose and tail, where "away from the axis" misleads).
	var vote := 0.0
	for i in range(rows / 4, rows - rows / 4):
		for j in cols:
			var a0: Vector3 = grid[i][j]
			var b0: Vector3 = grid[i + 1][j]
			var c0: Vector3 = grid[i + 1][(j + 1) % cols]
			var n0 := (b0 - a0).cross(c0 - a0)
			vote += signf(n0.dot((a0 + b0 + c0) / 3.0 - Vector3(0.0, axis_y, a0.z)))
	var sense := 1.0 if vote >= 0.0 else -1.0
	for i in rows - 1:
		for j in cols:
			var k := (j + 1) % cols
			for t in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, k)], [Vector2i(i, j), Vector2i(i + 1, k), Vector2i(i, k)]]:
				var a: Vector3 = grid[t[0].x][t[0].y]
				var b: Vector3 = grid[t[1].x][t[1].y]
				var c: Vector3 = grid[t[2].x][t[2].y]
				var n := (b - a).cross(c - a)
				if n.length_squared() < 1e-12:
					continue
				n *= sense
				for v in t:
					acc[v.x][v.y] += n           # area-weighted
				faces.append([t, n.normalized()])
	var cut_top := -1.0e9
	for cut in cuts:
		for c in cut:
			cut_top = maxf(cut_top, (c as Vector2).y + 0.02)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var t: Array = f[0]
		var n: Vector3 = f[1]
		var p: Array = []
		var q: Array = []
		var ns: Array = []
		for v in t:
			p.append(grid[v.x][v.y])
			q.append(uvs[v.x][v.y])
			var vn: Vector3 = acc[v.x][v.y]
			ns.append(n if flat or vn.length_squared() <= 1e-12 else vn.normalized())   # boxy: hard, flat panels
		var centre: Vector3 = (p[0] + p[1] + p[2]) / 3.0
		var low: bool = centre.y < cut_top      # below every arch's top: a side panel, the sill, a boxy ledge
		if not opening.is_empty() and n.y > 0.25 and not (flat and low and absf(centre.x) > cut_min_x):
			_clipped(st, p, q, ns, n, [opening], true)
		elif not cuts.is_empty() and (absf(n.y) < 0.85 or (flat and low)) and absf(centre.x) > cut_min_x:
			# A boxy body's shoulder ledge is a near-flat shelf: it is cut too, or it ran across the wheel as a strip.
			# Every panel the opening passes through, not only those facing out: a rounded fender curls over the
			# wheel and under the sill, and those faces would hang in the opening.
			_clipped(st, p, q, ns, n, cuts)
		else:
			_emit(st, p, q, ns, n)
	return st.commit()


static func _emit(st: SurfaceTool, p: Array, q: Array, ns: Array, n: Vector3) -> void:
	var order := [0, 1, 2]
	if ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for o in order:
		st.set_normal(ns[o])
		st.set_uv(q[o])
		st.add_vertex(p[o])


## car_shape.gd's `_clipped` with the vertex normals carried through the same barycentric mapping.
static func _clipped(st: SurfaceTool, p: Array, q: Array, ns: Array, n: Vector3, cuts: Array, top := false) -> void:
	var tri := PackedVector2Array([Vector2(p[0].z, p[0].y), Vector2(p[1].z, p[1].y), Vector2(p[2].z, p[2].y)])
	if top:
		tri = PackedVector2Array([Vector2(p[0].x, p[0].z), Vector2(p[1].x, p[1].z), Vector2(p[2].x, p[2].z)])
	var lo := Vector2(minf(tri[0].x, minf(tri[1].x, tri[2].x)), minf(tri[0].y, minf(tri[1].y, tri[2].y)))
	var hi := Vector2(maxf(tri[0].x, maxf(tri[1].x, tri[2].x)), maxf(tri[0].y, maxf(tri[1].y, tri[2].y)))
	var pieces: Array = [tri]
	for cut in cuts:
		var box := Rect2(cut[0], Vector2.ZERO)
		for c in cut:
			box = box.expand(c)
		if not box.intersects(Rect2(lo, hi - lo)):
			continue
		var next: Array = []
		for piece in pieces:
			var left: Array = Geometry2D.clip_polygons(piece, cut)
			var holed := false
			# A hole only when the whole cut lies inside the piece (the result could not show it). Comparing the
			# result's winding with the piece's misread a plain partial cut as a hole on pieces wound the other way, so
			# those faces were kept whole and the wheel openings came out as stair steps (4 Dec 2026).
			holed = true
			for c in cut:
				if not Geometry2D.is_point_in_polygon(c, piece):
					holed = false
					break
			if holed:
				next.append(piece)
			else:
				next.append_array(left)
		pieces = next
	for piece in pieces:
		var idx := Geometry2D.triangulate_polygon(piece)
		for i in range(0, idx.size(), 3):
			var pp: Array = []
			var qq: Array = []
			var nn: Array = []
			for k in 3:
				var b := Shape._bary(piece[idx[i + k]], tri[0], tri[1], tri[2])
				pp.append(p[0] * b.x + p[1] * b.y + p[2] * b.z)
				qq.append(q[0] * b.x + q[1] * b.y + q[2] * b.z)
				nn.append((ns[0] * b.x + ns[1] * b.y + ns[2] * b.z).normalized())
			if ((pp[1] - pp[0]) as Vector3).length_squared() > 1e-10:
				_emit(st, pp, qq, nn, n)
