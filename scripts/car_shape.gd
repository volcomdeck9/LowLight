extends RefCounted
## Vehicle shapes (30 Nov 2026): the 80s wedge. car.gd builds every vehicle from these unless a recipe is a
## `facet` craft (whose body keeps its own section; its canopy is built here too).
## - The body is lofted straight between stations (no smoothing), so the side profile is a run of flat
##   planes with hard breaks, and every panel is flat-shaded. The cross-section (`wedge_ring`) has an
##   undercut sill, a sharp character line at the widest point, a flank that tucks in above it, a chamfered
##   shoulder and a flat deck.
## - Wheel wells are cut out of the body's sides exactly (`flat_skin` clips each side panel against the
##   opening, in side view), lined, and edged with a squared trapezoid arch.
## - The greenhouse (`greenhouse`) is a faceted glasshouse: flat windscreen and side glass leaning in,
##   black frames along the sills and roof rails (they read as the pillars), and a body-colour roof where
##   the top runs flat.
## - Wheels (`wheel_mesh`) are a lathed profile: a dished rim with a raised lip and a centre cap, a tyre
##   with sidewalls and chamfered shoulders. One mesh per size, shared.
## Triangle budget for a road car: body ~400-600, greenhouse ~150, arches and wells ~600, wheels 4 x 288.
## Nothing here draws random numbers.

## v of each wedge ring point on the body skin (vehicle_tex.gd's bands).
const RING_V := [0.0, 0.2, 0.29, 0.47, 0.60, 0.645, 0.70, 1.0]
const WHEEL_SIDES := 24
const ROOF_FLAT := 0.965        # a greenhouse face whose normal is this upright or more is roof, not glass

static var _wheels := {}


## Right half of a body section, floor centre to deck centre (8 points: RING_V).
static func wedge_ring(w: float, floor_y: float, shoulder: float, top: float, top_ratio: float) -> PackedVector2Array:
	var h := shoulder - floor_y
	return PackedVector2Array([
		Vector2(0.0, floor_y), Vector2(0.80 * w, floor_y), Vector2(0.94 * w, floor_y + 0.20 * h),
		Vector2(w, floor_y + 0.55 * h), Vector2(0.955 * w, floor_y + 0.90 * h), Vector2(0.92 * w, shoulder),
		Vector2(minf(top_ratio, 0.9) * w, top), Vector2(0.0, top + 0.02),
	])


## Stations with straight runs between them, split so no gap is longer than max_gap (vertex lighting needs
## the vertices; the shape does not change, since the extra stations sit on the straight runs).
static func loft(stations: Array, max_gap: float) -> Array:
	var out: Array = []
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		var n := maxi(1, int(ceil(absf(float(a[0]) - float(b[0])) / max_gap)))
		for k in n:
			var t := float(k) / float(n)
			var row: Array = []
			for c in a.size():
				row.append(lerpf(a[c], b[c], t))
			out.append(row)
	out.append(stations[stations.size() - 1])
	return out


## Width of the body at z (stations nose to tail, straight between them).
static func width_at(stations: Array, z: float) -> float:
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			return lerpf(a[1], b[1], (float(a[0]) - z) / maxf(float(a[0]) - float(b[0]), 0.001))
	return float(stations[0][1]) if z > float(stations[0][0]) else float(stations[stations.size() - 1][1])


## Flat-shaded skin over grid[row][column] (rows along the body, columns round it; `closed` joins the last
## column to the first). Normals point away from the line y = axis_y. `cuts` are openings in side view
## (z, y polygons): side-facing panels further out than cut_min_x lose whatever lies inside them.
## `opening`, when given, is a hole in the top seen from above (x, z): upward faces lose what lies inside it
## (a road car's cabin opens its deck under the glass, cabin.gd).
static func flat_skin(grid: Array, uvs: Array, closed: bool, axis_y: float, cuts: Array = [], cut_min_x := 0.0,
		opening := PackedVector2Array()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := grid.size()
	var cols: int = grid[0].size()
	for i in rows - 1:
		for j in (cols if closed else cols - 1):
			var k := (j + 1) % cols
			for t in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, k)], [Vector2i(i, j), Vector2i(i + 1, k), Vector2i(i, k)]]:
				var p: Array = []
				var q: Array = []
				for v in t:
					p.append(grid[v.x][v.y])
					q.append(uvs[v.x][v.y])
				var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				if n.length_squared() < 1e-12:
					continue
				var centre: Vector3 = (p[0] + p[1] + p[2]) / 3.0
				if n.dot(centre - Vector3(0.0, axis_y, centre.z)) < 0.0:
					n = -n
				n = n.normalized()
				if not opening.is_empty() and n.y > 0.6:
					_clipped(st, p, q, n, [opening], true)
				elif not cuts.is_empty() and absf(n.x) > 0.35 and absf(centre.x) > cut_min_x:
					_clipped(st, p, q, n, cuts)
				else:
					_emit(st, p, q, n)
	return st.commit()


## One triangle, wound so its front faces along n (Godot: clockwise seen from the front).
static func _emit(st: SurfaceTool, p: Array, q: Array, n: Vector3) -> void:
	var order := [0, 1, 2]
	if ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for o in order:
		st.set_normal(n)
		st.set_uv(q[o])
		st.add_vertex(p[o])


## A side panel triangle minus the openings, in side view (z, y); what is left is mapped back onto the
## triangle's own plane, its UVs interpolated the same way.
## With `top`, the same in top view (x, z).
static func _clipped(st: SurfaceTool, p: Array, q: Array, n: Vector3, cuts: Array, top := false) -> void:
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
			# A hole only if the whole cut lies inside the piece (4 Dec 2026: the old winding test misread partial cuts
			# on pieces wound the other way as holes and kept them whole: stair-stepped wheel openings).
			var holed := true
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
			for k in 3:
				var b := _bary(piece[idx[i + k]], tri[0], tri[1], tri[2])
				pp.append(p[0] * b.x + p[1] * b.y + p[2] * b.z)
				qq.append(q[0] * b.x + q[1] * b.y + q[2] * b.z)
			if ((pp[1] - pp[0]) as Vector3).length_squared() > 1e-10:
				_emit(st, pp, qq, n)


static func _bary(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var d := v0.x * v1.y - v1.x * v0.y
	if absf(d) < 1e-12:
		return Vector3(1.0, 0.0, 0.0)
	var y := (v2.x * v1.y - v1.x * v2.y) / d
	var z := (v0.x * v2.y - v2.x * v0.y) / d
	return Vector3(1.0 - y - z, y, z)


## The opening for a wheel at (z, axle height r) in side view: a squared trapezoid arch, open below.
## Returns [opening, lip band]: the lip is `lip` wide round the opening's top and runs down to floor_y.
static func arch(z: float, r: float, floor_y: float, lip: float) -> Array:
	# 4 Dec 2026 (the user: the squared arches looked like Lego blocks): a curved arch, a half ellipse over the
	# axle (AX_GAP wider than the tyre each side for the steering lock, top at 2r + 0.05 as before), then straight
	# legs down past the floor. ARCH_STEPS segments over the curve; the lip band and the lining follow it.
	var cy := r
	var ax := r + ARCH_AX_GAP
	var ay := r + 0.05
	var yb := minf(floor_y + 0.02, cy - 0.05)
	var opening := PackedVector2Array([Vector2(z + ax, -1.0)])
	opening.append_array(_arch_curve(z, cy, ax, ay))
	opening.append(Vector2(z - ax, -1.0))
	var foot := maxf(yb, cy - 0.08)     # the lip stops a little below the arch's shoulders
	var band := PackedVector2Array([Vector2(z + ax, foot)])
	band.append_array(_arch_curve(z, cy, ax, ay))
	band.append(Vector2(z - ax, foot))
	band.append(Vector2(z - ax - lip, foot))
	var outer := _arch_curve(z, cy, ax + lip, ay + lip)
	outer.reverse()
	band.append_array(outer)
	band.append(Vector2(z + ax + lip, foot))
	# The well's lining: a thin shell just outside the opening, and its back wall (the opening above the floor).
	var liner := PackedVector2Array([Vector2(z + ax, yb)])
	liner.append_array(_arch_curve(z, cy, ax, ay))
	liner.append(Vector2(z - ax, yb))
	liner.append(Vector2(z - ax - 0.02, yb))
	var lo := _arch_curve(z, cy, ax + 0.02, ay + 0.02)
	lo.reverse()
	liner.append_array(lo)
	liner.append(Vector2(z + ax + 0.02, yb))
	var back := PackedVector2Array([Vector2(z + ax, yb)])
	back.append_array(_arch_curve(z, cy, ax, ay))
	back.append(Vector2(z - ax, yb))
	return [opening, band, liner, back]


const ARCH_STEPS := 14
const ARCH_AX_GAP := 0.11


## Points of a half ellipse over (z, cy) from the front (z + ax) over the top to the back (z - ax), in side view.
static func _arch_curve(z: float, cy: float, ax: float, ay: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ARCH_STEPS + 1:
		var t := PI * float(i) / float(ARCH_STEPS)
		out.append(Vector2(z + ax * cos(t), cy + ay * sin(t)))
	return out


## The glasshouse over canopy stations [z, half width, base, top] (straight between them). Returns meshes
## {glass, roof, frame}; roof is empty when `kind` is "bubble" (all glass, no frames).
static func greenhouse(stations: Array, kind := "framed", smooth := false) -> Dictionary:
	if smooth:
		return _curved_greenhouse(stations, kind)
	var framed := kind != "bubble"
	var grid: Array = []
	var uvs: Array = []
	var rows := loft(stations, 0.6)
	for i in rows.size():
		var s: Array = rows[i]
		var w: float = s[1]
		var base: float = s[2]
		var top: float = s[3]
		var h := maxf(top - base, 0.0)
		# Right half, sill to centre: sill, top of the sill frame, top of the side glass, roof rail, centre.
		var half := [
			Vector2(w, base), Vector2(0.97 * w, base + 0.07 * h), Vector2(0.80 * w, top - 0.06 * h),
			Vector2(0.74 * w, top), Vector2(0.0, top + 0.012 * h),
		]
		var ring := PackedVector3Array()
		var ring_uv := PackedVector2Array()
		for j in range(0, 5):                # left sill to centre...
			ring.append(Vector3(-half[j].x, half[j].y, s[0]))
		for j in range(1, 5):                # ...and on to the right sill
			ring.append(Vector3(half[4 - j].x, half[4 - j].y, s[0]))
		for j in ring.size():
			ring_uv.append(Vector2(float(i) / float(rows.size() - 1), float(j) / float(ring.size() - 1)))
		grid.append(ring)
		uvs.append(ring_uv)
	# Bands across: 0 and 7 sill frames, 1 and 6 side glass, 2 and 5 roof rails, 3 and 4 the top.
	var axis_y: float = float(stations[stations.size() / 2][2]) - 0.1
	var tools := {"glass": SurfaceTool.new(), "roof": SurfaceTool.new(), "frame": SurfaceTool.new()}
	for t in tools.values():
		(t as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := {"glass": false, "roof": false, "frame": false}
	for i in grid.size() - 1:
		for j in 8:
			for t in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)], [Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]]:
				var p: Array = []
				var q: Array = []
				for v in t:
					p.append(grid[v.x][v.y])
					q.append(uvs[v.x][v.y])
				var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				if n.length_squared() < 1e-12:
					continue
				var centre: Vector3 = (p[0] + p[1] + p[2]) / 3.0
				if n.dot(centre - Vector3(0.0, axis_y, centre.z)) < 0.0:
					n = -n
				n = n.normalized()
				var part := "glass"
				if framed:
					if j == 0 or j == 7 or j == 2 or j == 5:
						part = "frame"
					elif (j == 3 or j == 4) and n.y > ROOF_FLAT:
						part = "roof"
				_emit(tools[part], p, q, n)
				used[part] = true
	# Close the ends where the glasshouse does not taper to nothing (a van's cab, a bus): glass panels.
	for end in [[0, 1.0], [grid.size() - 1, -1.0]]:
		var ring: PackedVector3Array = grid[end[0]]
		if ring[4].y - ring[0].y < 0.03:
			continue
		var flat := PackedVector2Array()
		for v in ring:
			flat.append(Vector2(v.x, v.y))
		var idx := Geometry2D.triangulate_polygon(flat)
		for i in range(0, idx.size(), 3):
			var p: Array = [ring[idx[i]], ring[idx[i + 1]], ring[idx[i + 2]]]
			var q: Array = []
			for v in p:
				q.append(Vector2(0.5 + v.x * 0.3, 0.5 - v.y * 0.3))
			_emit(tools["glass"], p, q, Vector3(0.0, 0.0, end[1]))
			used["glass"] = true
	var out := {}
	for k in tools:
		out[k] = (tools[k] as SurfaceTool).commit() if used[k] else null
	return out


## The glasshouse for a contoured body (1 Dec 2026): the same bands as `greenhouse` (sill frame, side glass, roof
## rail, roof) but lofted along a curve (the windscreen rolls into the roof and the roof into the rear glass), the
## side glass bowed out (GLASS_BOW of its height: tumblehome) and the roof crowned (ROOF_CROWN), each band shaded
## smoothly on its own so the frames stay crisp against the glass.
const GLASS_BOW := 0.06
const ROOF_CROWN := 0.05
const GLASS_STEPS := 4
const ROOF_STEPS := 4


static func _curved_greenhouse(stations: Array, kind: String) -> Dictionary:
	var framed := kind != "bubble"
	var rows := _curve_loft(stations, 0.15)
	# Labels of the runs across one ring, left sill round to right sill.
	var half_runs: Array = ["frame"]
	for k in GLASS_STEPS:
		half_runs.append("glass")
	half_runs.append("frame")
	for k in ROOF_STEPS:
		half_runs.append("top")
	var runs: Array = half_runs.duplicate()
	for k in range(half_runs.size() - 1, -1, -1):
		runs.append(half_runs[k])
	var grid: Array = []
	var uvs: Array = []
	for i in rows.size():
		var s: Array = rows[i]
		var w: float = s[1]
		var base: float = s[2]
		var top: float = s[3]
		var h := maxf(top - base, 0.0)
		var p1 := Vector2(0.97 * w, base + 0.07 * h)
		var p2 := Vector2(0.80 * w, top - 0.06 * h)
		var p3 := Vector2(0.74 * w, top)
		var p4 := Vector2(0.0, top + 0.012 * h)
		var half: Array = [Vector2(w, base), p1]
		var d := p2 - p1
		var out := Vector2(d.y, -d.x).normalized() * GLASS_BOW * h
		for k in range(1, GLASS_STEPS + 1):
			var t := float(k) / float(GLASS_STEPS)
			half.append(p1.lerp(p2, t) + out * sin(PI * t))
		half.append(p3)
		for k in range(1, ROOF_STEPS + 1):
			var t := float(k) / float(ROOF_STEPS)
			var q := p3.lerp(p4, t)
			q.y += ROOF_CROWN * h * sin(0.5 * PI * t)          # rising to the centre line
			half.append(q)
		var ring := PackedVector3Array()
		var last := half.size() - 1
		for j in range(0, last + 1):            # left sill to centre...
			ring.append(Vector3(-half[j].x, half[j].y, s[0]))
		for j in range(1, last + 1):            # ...and on to the right sill
			ring.append(Vector3(half[last - j].x, half[last - j].y, s[0]))
		var ring_uv := PackedVector2Array()
		for j in ring.size():
			ring_uv.append(Vector2(float(i) / float(rows.size() - 1), float(j) / float(ring.size() - 1)))
		grid.append(ring)
		uvs.append(ring_uv)
	var cols: int = grid[0].size()
	var axis_y: float = float(stations[stations.size() / 2][2]) - 0.1
	# Faces, each with its part; normals summed per part so each band shades smoothly on its own.
	var faces: Array = []
	var acc := {"glass": {}, "roof": {}, "frame": {}}
	for i in grid.size() - 1:
		for j in cols - 1:
			for t in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)], [Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]]:
				var a: Vector3 = grid[t[0].x][t[0].y]
				var b: Vector3 = grid[t[1].x][t[1].y]
				var c: Vector3 = grid[t[2].x][t[2].y]
				var n := (b - a).cross(c - a)
				if n.length_squared() < 1e-12:
					continue
				var centre := (a + b + c) / 3.0
				if n.dot(centre - Vector3(0.0, axis_y, centre.z)) < 0.0:
					n = -n
				var part := "glass"
				if framed:
					if runs[j] == "frame":
						part = "frame"
					elif runs[j] == "top" and n.normalized().y > ROOF_FLAT:
						part = "roof"
				for v in t:
					acc[part][v] = acc[part].get(v, Vector3.ZERO) + n
				faces.append([t, n.normalized(), part])
	var tools := {"glass": SurfaceTool.new(), "roof": SurfaceTool.new(), "frame": SurfaceTool.new()}
	for t in tools.values():
		(t as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := {"glass": false, "roof": false, "frame": false}
	for f in faces:
		var t: Array = f[0]
		var n: Vector3 = f[1]
		var part: String = f[2]
		var st: SurfaceTool = tools[part]
		var order := [0, 1, 2]
		var a: Vector3 = grid[t[0].x][t[0].y]
		var b: Vector3 = grid[t[1].x][t[1].y]
		var c: Vector3 = grid[t[2].x][t[2].y]
		if (b - a).cross(c - a).dot(n) > 0.0:
			order = [0, 2, 1]
		for o in order:
			var v: Vector2i = t[o]
			var vn: Vector3 = acc[part][v]
			st.set_normal(vn.normalized() if vn.length_squared() > 1e-12 else n)
			st.set_uv(uvs[v.x][v.y])
			st.add_vertex(grid[v.x][v.y])
		used[part] = true
	# Ends that do not taper to nothing: glass panels, as in `greenhouse`.
	for end in [[0, 1.0], [grid.size() - 1, -1.0]]:
		var ring: PackedVector3Array = grid[end[0]]
		if ring[cols / 2].y - ring[0].y < 0.03:
			continue
		var flat := PackedVector2Array()
		for v in ring:
			flat.append(Vector2(v.x, v.y))
		var idx := Geometry2D.triangulate_polygon(flat)
		for i in range(0, idx.size(), 3):
			var p: Array = [ring[idx[i]], ring[idx[i + 1]], ring[idx[i + 2]]]
			var q: Array = []
			for v in p:
				q.append(Vector2(0.5 + v.x * 0.3, 0.5 - v.y * 0.3))
			_emit(tools["glass"], p, q, Vector3(0.0, 0.0, end[1]))
			used["glass"] = true
	var res := {}
	for k in tools:
		res[k] = (tools[k] as SurfaceTool).commit() if used[k] else null
	return res


## Stations joined by a Catmull-Rom curve, no gap longer than `step`; each value held inside its two stations.
static func _curve_loft(stations: Array, step: float) -> Array:
	var out: Array = []
	var n := stations.size()
	for i in n - 1:
		var p0: Array = stations[maxi(i - 1, 0)]
		var p1: Array = stations[i]
		var p2: Array = stations[i + 1]
		var p3: Array = stations[mini(i + 2, n - 1)]
		var steps := maxi(1, int(ceil(absf(float(p1[0]) - float(p2[0])) / step)))
		for k in steps:
			var t := float(k) / float(steps)
			var row: Array = [lerpf(p1[0], p2[0], t)]
			for c in range(1, p1.size()):
				var v: float = 0.5 * ((2.0 * p1[c]) + (-p0[c] + p2[c]) * t
					+ (2.0 * p0[c] - 5.0 * p1[c] + 4.0 * p2[c] - p3[c]) * t * t
					+ (-p0[c] + 3.0 * p1[c] - 3.0 * p2[c] + p3[c]) * t * t * t)
				row.append(clampf(v, minf(p1[c], p2[c]), maxf(p1[c], p2[c])))
			out.append(row)
	out.append(stations[n - 1])
	return out


## A wheel of radius r and width wd, axle along x, the rim's face towards +x. Lathed from a profile in
## (x, radius), walked round the solid so each band's normal is the profile's outward normal: smooth
## round the wheel, sharp between bands. UVs follow vehicle_tex.gd's wheel layout. Shared per size.
## A wheel (axle along X, rim face toward +X), shared per size and rim style. The tyre has a shoulder and a slight
## sidewall bulge; the rim a stepped lip and a deep dish with five wheel nuts. "spoke" and "turbine" rims are open
## (30 Nov 2026): the painted face is replaced by 3D spokes or pitched blades over a brake disc deep in the barrel,
## so the brake and its caliper (car.gd) show through. "dish", "dial" and "mesh" keep the painted solid face.
static func wheel_mesh(r: float, wd: float, style := "dish") -> ArrayMesh:
	var key := "%.3f_%.3f_%s" % [r, wd, style]
	if _wheels.has(key):
		return _wheels[key]
	var hw := wd / 2.0
	var sh := minf(0.05, hw * 0.35)                  # tyre shoulder chamfer
	var dish := minf(0.09, hw * 0.6)                 # how deep the rim face sits
	var open := style == "spoke" or style == "turbine"
	# [radius, x, uv zone]: zone "face" maps radius onto the rim disc, "in" onto the inner face, else a v.
	var tyre := [
		[0.74 * r, hw - 0.012, "face"], [0.765 * r, hw - 0.004, "face"], [0.78 * r, hw, "face"], [0.78 * r, hw, 0.5],
		[0.86 * r, hw + 0.006, 0.56], [0.93 * r, hw, 0.62], [r, hw - sh, 0.75], [r, -hw + sh, 0.99], [r, -hw + sh, 0.74],
		[0.93 * r, -hw, 0.62], [0.86 * r, -hw - 0.006, 0.56], [0.78 * r, -hw + 0.01, 0.5], [0.78 * r, -hw + 0.01, "in"],
		[0.0, -hw + 0.03, "in"],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if open:
		_lathe(st, [[0.0, hw - 0.02, "face"], [0.12 * r, hw - 0.022, "face"], [0.2 * r, hw - 0.045, "face"],
			[0.22 * r, hw - dish - 0.02, "face"]], r, false)                                  # hub
		_lathe(st, [[0.74 * r, hw - 0.012, 0.52], [0.74 * r, hw - dish - 0.08, 0.52]], r, true)  # barrel, inside
		_lathe(st, [[0.66 * r, hw - dish - 0.06, "in"], [0.2 * r, hw - dish - 0.06, "in"]], r, true)  # brake disc
		_lathe(st, tyre, r, false)
		_spokes(st, style, r, hw, dish)
	else:
		_lathe(st, [[0.0, hw - 0.025, "face"], [0.18 * r, hw - dish, "face"], [0.66 * r, hw - dish, "face"]] + tyre, r, false)
	# Five wheel nuts round the centre.
	for k in 5:
		var ang := TAU * (float(k) + 0.25) / 5.0
		var rad := 0.13 * r
		var x := hw - 0.022 if open else lerpf(hw - 0.025, hw - dish, rad / (0.18 * r))
		var c := Vector3(x + 0.008, rad * cos(ang), rad * sin(ang))
		var uv := _wheel_uv([0.17 * r, 0.0, "face"], ang, 0.0, r)
		var e := 0.011
		var pts: Array = []
		for i in 8:
			pts.append(c + Vector3(0.008 * (1 if i & 1 else -1), e * (1 if i & 2 else -1), e * (1 if i & 4 else -1)))
		for f in [[1, 3, 7, 5], [0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3]]:
			_dquad(st, pts[f[0]], pts[f[1]], pts[f[2]], pts[f[3]], [uv, uv, uv, uv])
	var mesh := st.commit()
	_wheels[key] = mesh
	return mesh


## A cheap closed wheel (12 sides, no spokes or nuts, about 144 triangles) on the same texture layout: the
## scenery cars' (fleet_kit.gd). Axle along X, rim face towards +X.
static func wheel_lite(r: float, wd: float) -> ArrayMesh:
	var key := "lite_%.3f_%.3f" % [r, wd]
	if _wheels.has(key):
		return _wheels[key]
	var hw := wd / 2.0
	var sh := minf(0.05, hw * 0.35)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [[0.0, hw - 0.04, "face"], [0.78 * r, hw - 0.01, "face"], [0.78 * r, hw - 0.01, 0.5], [r, hw - sh, 0.75],
		[r, -hw + sh, 0.99], [0.78 * r, -hw + 0.01, 0.5], [0.0, -hw + 0.03, "in"]], r, false, 12)
	var mesh := st.commit()
	_wheels[key] = mesh
	return mesh


## Turns a profile of [radius, x, uv zone] round the axle (WHEEL_SIDES steps). `both` draws both faces.
static func _lathe(st: SurfaceTool, prof: Array, r: float, both: bool, sides := WHEEL_SIDES) -> void:
	for b in prof.size() - 1:
		var pa: Array = prof[b]
		var pb: Array = prof[b + 1]
		var tan := Vector2(float(pb[1]) - float(pa[1]), float(pb[0]) - float(pa[0]))   # (x, radius)
		var nn := Vector2(tan.y, -tan.x).normalized()                                 # outward (x, radius)
		for i in sides:
			var cell: Array = []
			for c in [[pa, i], [pb, i], [pb, i + 1], [pa, i + 1]]:
				var pr: Array = c[0]
				var ang := TAU * float(c[1]) / float(sides)
				var rad: float = pr[0]
				var pos := Vector3(pr[1], rad * cos(ang), rad * sin(ang))
				var nor := Vector3(nn.x, nn.y * cos(ang), nn.y * sin(ang))
				cell.append([pos, nor, _wheel_uv(pr, ang, float(c[1]) / float(sides), r)])
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var p: Array = [cell[tri[0]][0], cell[tri[1]][0], cell[tri[2]][0]]
				var face: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				if face.length_squared() < 1e-12:
					continue
				var mid_n: Vector3 = cell[tri[0]][1] + cell[tri[1]][1] + cell[tri[2]][1]
				var orders := [[0, 2, 1], [0, 1, 2]] if both else ([[0, 2, 1]] if face.dot(mid_n) > 0.0 else [[0, 1, 2]])
				for order in orders:
					for o in order:
						var vtx: Array = cell[tri[o]]
						st.set_normal(vtx[1])
						st.set_uv(vtx[2])
						st.add_vertex(vtx[0])


## The open rims' 3D spokes, laid exactly over where vehicle_tex.gd paints them (so they take the finish colour):
## "spoke" five tapered spokes standing proud of the barrel, "turbine" ten pitched blades along the painted spiral.
static func _spokes(st: SurfaceTool, style: String, r: float, hw: float, dish: float) -> void:
	var face_r := 0.78 * r
	var front := hw - 0.03
	var back := hw - dish - 0.03
	var rads := [0.21 * r, 0.36 * r, 0.5 * r, 0.63 * r, 0.75 * r]
	var at := func(rad: float, ang: float, x: float) -> Vector3:
		return Vector3(x, rad * cos(ang), rad * sin(ang))
	var uv := func(rad: float, ang: float) -> Vector2:
		return _wheel_uv([rad, 0.0, "face"], ang, 0.0, r)
	if style == "spoke":
		for k in 5:
			var mid := TAU * (float(k) + 0.5) / 5.0
			for i in rads.size() - 1:
				var r0: float = rads[i]
				var r1: float = rads[i + 1]
				var h0 := TAU / 5.0 * (0.1 + 0.1 * (1.0 - r0 / face_r)) * 0.85
				var h1 := TAU / 5.0 * (0.1 + 0.1 * (1.0 - r1 / face_r)) * 0.85
				var f := [at.call(r0, mid - h0, front), at.call(r1, mid - h1, front), at.call(r1, mid + h1, front), at.call(r0, mid + h0, front)]
				var bk := [at.call(r0, mid - h0, back), at.call(r1, mid - h1, back), at.call(r1, mid + h1, back), at.call(r0, mid + h0, back)]
				var u := [uv.call(r0, mid - h0), uv.call(r1, mid - h1), uv.call(r1, mid + h1), uv.call(r0, mid + h0)]
				_dquad(st, f[0], f[1], f[2], f[3], u)                       # face
				_dquad(st, f[0], f[1], bk[1], bk[0], [u[0], u[1], u[1], u[0]])  # sides
				_dquad(st, f[3], f[2], bk[2], bk[3], [u[3], u[2], u[2], u[3]])
	else:
		for k in 10:
			for i in rads.size() - 1:
				var r0: float = rads[i]
				var r1: float = rads[i + 1]
				var a00 := TAU * float(k) / 10.0 - r0 / face_r * 1.7
				var a10 := TAU * float(k) / 10.0 - r1 / face_r * 1.7
				var w := TAU / 10.0 * 0.5
				# The leading edge stands proud, the trailing edge sits deep: a pitched blade.
				var q := [at.call(r0, a00, front), at.call(r1, a10, front), at.call(r1, a10 + w, back), at.call(r0, a00 + w, back)]
				var u := [uv.call(r0, a00 + 0.02), uv.call(r1, a10 + 0.02), uv.call(r1, a10 + w * 0.4), uv.call(r0, a00 + w * 0.4)]
				_dquad(st, q[0], q[1], q[2], q[3], u)


## A quad drawn on both faces, each with its own normal.
static func _dquad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Array) -> void:
	var n := (b - a).cross(c - a).normalized()
	for side in [[[a, b, c, d], [0, 1, 2, 3], -n], [[a, d, c, b], [0, 3, 2, 1], n]]:
		var p: Array = side[0]
		var u: Array = side[1]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for i in tri:
				st.set_normal(side[2])
				st.set_uv(uv[u[i]])
				st.add_vertex(p[i])


static func _wheel_uv(pr: Array, ang: float, around: float, r: float) -> Vector2:
	var zone = pr[2]
	var rad: float = pr[0]
	if zone is String:
		var s := rad / (0.78 * r) * (62.0 / 256.0)
		var c := Vector2(0.25, 0.25) if zone == "face" else Vector2(0.75, 0.25)
		return c + Vector2(cos(ang), sin(ang)) * s
	return Vector2(around, float(zone))
