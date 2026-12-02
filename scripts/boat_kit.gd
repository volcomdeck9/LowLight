extends RefCounted
## The boats' mesh kit (1 Dec 2026, the boat rebuild; the road cars' standard: car_contour.gd's lofts and smooth
## shading, car_shape.gd's framed glass). One instance per boat built: every call adds triangles to one SurfaceTool per
## material key (`parts`), each vertex with its own normal (smooth where a part is curved, flat where it is not), so
## boats.gd commits them as they are (no generate_normals). Faces are wound clockwise seen from the front (Godot's
## front face, ps1.gdshader culls the back): `tri` orders the corners from the normal it is given.
## UVs: a part may pass its own (the hull's side elevation, glass panes, containers); otherwise they are planar, in
## tiles of `metres[key]` metres (default 2) picked by the face's main axis, so a 512 px texture keeps one density
## over every plate and deck.
## Pieces: `poly`, `quad`, `prism` (a section extruded), `cbox` (chamfered box), `box` (one texture per face), `cyl`,
## `tube` (along a polyline), `dome`, `torus`, `skin` (a lofted grid, smooth), `pane` (framed, recessed glass),
## `house` (a cabin or wheelhouse from its plan: leaning walls in bands of paint and framed glass, a roof with a visor,
## optional inside faces) and `hull` (the Catmull-Rom lofted hull: deadrise V, spray rail, chine ledge, flared
## topsides, transom, deck, bulwark). Nothing here draws random numbers.

var parts := {}               # material key -> SurfaceTool
var metres := {}              # material key -> metres per texture tile (planar UVs)
var tris := 0


func st(key: String) -> SurfaceTool:
	if not parts.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[key] = s
	return parts[key]


func _uv(key: String, p: Vector3, n: Vector3) -> Vector2:
	var m: float = metres.get(key, 2.0)
	var a := n.abs()
	if a.y >= a.x and a.y >= a.z:
		return Vector2(p.x, p.z) / m
	if a.x >= a.z:
		return Vector2(p.z, -p.y) / m
	return Vector2(p.x, -p.y) / m


## One triangle whose front faces `n`. `ns` (three vertex normals) and `uvs` (three) are optional.
func tri(key: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ns: Array = [], uvs: Array = []) -> void:
	var cr := (b - a).cross(c - a)
	if cr.length_squared() < 1e-12:
		return
	var s := st(key)
	var p := [a, b, c]
	var order := [0, 1, 2]
	if cr.dot(n) > 0.0:
		order = [0, 2, 1]
	for o in order:
		s.set_normal((ns[o] as Vector3) if ns.size() == 3 else n)
		s.set_uv((uvs[o] as Vector2) if uvs.size() == 3 else _uv(key, p[o], n))
		s.add_vertex(p[o])
	tris += 1


static func newell(pts: Array) -> Vector3:
	var n := Vector3.ZERO
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n.normalized() if n.length_squared() > 1e-14 else Vector3.ZERO


## A convex polygon (fan), facing the side `hint` points to.
func poly(key: String, pts: Array, hint: Vector3, uvs: Array = []) -> void:
	var n := newell(pts)
	if n == Vector3.ZERO:
		return
	if n.dot(hint) < 0.0:
		n = -n
	for i in range(1, pts.size() - 1):
		var q: Array = [uvs[0], uvs[i], uvs[i + 1]] if uvs.size() == pts.size() else []
		tri(key, pts[0], pts[i], pts[i + 1], n, [], q)


func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3, uvs: Array = []) -> void:
	poly(key, [a, b, c, d], hint, uvs)


## A convex section (local XY, any order) extruded along local Z from z0 to z1, placed by `xf`. Smooth sides shade as
## one curve (foils, struts); flat ones keep every face. Caps on both ends unless `caps` is false.
func prism(key: String, sec: Array, xf: Transform3D, z0: float, z1: float, smooth := false, caps := true) -> void:
	var c2 := Vector2.ZERO
	for p in sec:
		c2 += p
	c2 /= float(sec.size())
	var n := sec.size()
	var en: Array = []            # outward normal of each edge (local 2D)
	for i in n:
		var a: Vector2 = sec[i]
		var b: Vector2 = sec[(i + 1) % n]
		var e := b - a
		var o := Vector2(e.y, -e.x).normalized()
		if o.dot((a + b) * 0.5 - c2) < 0.0:
			o = -o
		en.append(o)
	var basis := xf.basis
	for i in n:
		var a: Vector2 = sec[i]
		var b: Vector2 = sec[(i + 1) % n]
		var pa0 := xf * Vector3(a.x, a.y, z0)
		var pb0 := xf * Vector3(b.x, b.y, z0)
		var pa1 := xf * Vector3(a.x, a.y, z1)
		var pb1 := xf * Vector3(b.x, b.y, z1)
		var fn := (basis * Vector3(en[i].x, en[i].y, 0.0)).normalized()
		var ns: Array = []
		if smooth:
			var na: Vector2 = (en[i] + en[(i - 1 + n) % n]).normalized()
			var nb: Vector2 = (en[i] + en[(i + 1) % n]).normalized()
			var va := (basis * Vector3(na.x, na.y, 0.0)).normalized()
			var vb := (basis * Vector3(nb.x, nb.y, 0.0)).normalized()
			tri(key, pa0, pb0, pb1, fn, [va, vb, vb])
			tri(key, pa0, pb1, pa1, fn, [va, vb, va])
		else:
			tri(key, pa0, pb0, pb1, fn)
			tri(key, pa0, pb1, pa1, fn)
	if caps:
		var e0: Array = []
		var e1: Array = []
		for p in sec:
			e0.append(xf * Vector3(p.x, p.y, z0))
			e1.append(xf * Vector3(p.x, p.y, z1))
		var dz := basis.z.normalized() * signf(z1 - z0)
		poly(key, e0, -dz)
		poly(key, e1, dz)


## A box with its four edges along local Z chamfered by `ch`, centre `c`, size in the box's own axes (`basis`).
func cbox(key: String, c: Vector3, size: Vector3, ch := 0.03, basis := Basis(), caps := true) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var k := minf(ch, minf(hx, hy) * 0.45)
	var sec := [Vector2(-hx + k, -hy), Vector2(hx - k, -hy), Vector2(hx, -hy + k), Vector2(hx, hy - k),
		Vector2(hx - k, hy), Vector2(-hx + k, hy), Vector2(-hx, hy - k), Vector2(-hx, -hy + k)]
	if k <= 0.001:
		sec = [Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)]
	prism(key, sec, Transform3D(basis, c), -size.z * 0.5, size.z * 0.5, false, caps)


## An axis-aligned box with the whole texture on each face (containers).
func box(key: String, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]],
		[Vector3(0, 0, -1), [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)]],
		[Vector3(1, 0, 0), [Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)]],
		[Vector3(-1, 0, 0), [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)]],
		[Vector3(0, 1, 0), [Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]],
		[Vector3(0, -1, 0), [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]],
	]
	for f in faces:
		var pts: Array = []
		for v in f[1]:
			pts.append(c + (v as Vector3) * h)
		quad(key, pts[0], pts[1], pts[2], pts[3], f[0], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


## Two unit vectors square to `d` (a fixed choice, so tubes do not twist between calls).
static func frame_of(d: Vector3) -> Array:
	var ref := Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3.RIGHT
	var u := d.cross(ref).normalized()
	var v := u.cross(d).normalized()
	return [u, v]


## A (tapered) cylinder from a to b, smooth sides; caps optional.
func cyl(key: String, a: Vector3, b: Vector3, r0: float, r1: float, sides := 8, cap0 := true, cap1 := true) -> void:
	var d := b - a
	if d.length_squared() < 1e-8:
		return
	var f := frame_of(d)
	var u: Vector3 = f[0]
	var v: Vector3 = f[1]
	var slope := (r0 - r1) / d.length()
	var ra: Array = []
	var rb: Array = []
	var nr: Array = []
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var dir := u * cos(ang) + v * sin(ang)
		ra.append(a + dir * r0)
		rb.append(b + dir * r1)
		nr.append((dir + d.normalized() * slope).normalized())
	for i in sides:
		var j := (i + 1) % sides
		var fn: Vector3 = ((nr[i] as Vector3) + (nr[j] as Vector3)).normalized()
		tri(key, ra[i], ra[j], rb[j], fn, [nr[i], nr[j], nr[j]])
		tri(key, ra[i], rb[j], rb[i], fn, [nr[i], nr[j], nr[i]])
	if cap0 and r0 > 0.001:
		poly(key, ra, -d)
	if cap1 and r1 > 0.001:
		poly(key, rb, d)


## A round tube along a polyline (rails, pipes, strakes). `cap` closes the ends.
func tube(key: String, pts: Array, r: float, sides := 5, cap := true) -> void:
	if pts.size() < 2:
		return
	var rings: Array = []
	var norms: Array = []
	var f0 := frame_of((pts[1] as Vector3) - (pts[0] as Vector3))
	var u: Vector3 = f0[0]
	for i in pts.size():
		var p: Vector3 = pts[i]
		var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		u = (u - t * u.dot(t)).normalized()          # carried along: no twist
		var v := t.cross(u).normalized()
		var ring: Array = []
		var nn: Array = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			var dir := u * cos(ang) + v * sin(ang)
			ring.append(p + dir * r)
			nn.append(dir)
		rings.append(ring)
		norms.append(nn)
	for i in pts.size() - 1:
		for s in sides:
			var j := (s + 1) % sides
			var fn: Vector3 = ((norms[i][s] as Vector3) + (norms[i][j] as Vector3)).normalized()
			tri(key, rings[i][s], rings[i][j], rings[i + 1][j], fn, [norms[i][s], norms[i][j], norms[i + 1][j]])
			tri(key, rings[i][s], rings[i + 1][j], rings[i + 1][s], fn, [norms[i][s], norms[i + 1][j], norms[i + 1][s]])
	if cap and sides > 2:
		poly(key, rings[0], (pts[0] as Vector3) - (pts[1] as Vector3))
		poly(key, rings[rings.size() - 1], (pts[pts.size() - 1] as Vector3) - (pts[pts.size() - 2] as Vector3))


## The upper half of a sphere (squashed by `h` in its height), smooth.
func dome(key: String, c: Vector3, r: float, segs := 10, rings := 3, h := 1.0) -> void:
	var prev: Array = []
	for k in rings + 1:
		var a := PI * 0.5 * float(k) / float(rings)
		var ring: Array = []
		for i in segs:
			var b := TAU * float(i) / float(segs)
			ring.append(Vector3(cos(b) * cos(a), sin(a) * h, sin(b) * cos(a)))
		if k > 0:
			for i in segs:
				var j := (i + 1) % segs
				var pts: Array = [prev[i], prev[j], ring[j], ring[i]]
				var ns: Array = []
				for p in pts:
					ns.append(Vector3(p.x, p.y / maxf(h * h, 0.01), p.z).normalized())
				var fn: Vector3 = ((ns[0] as Vector3) + (ns[1] as Vector3) + (ns[2] as Vector3)).normalized()
				tri(key, c + (pts[0] as Vector3) * r, c + (pts[1] as Vector3) * r, c + (pts[2] as Vector3) * r, fn, [ns[0], ns[1], ns[2]])
				tri(key, c + (pts[0] as Vector3) * r, c + (pts[2] as Vector3) * r, c + (pts[3] as Vector3) * r, fn, [ns[0], ns[2], ns[3]])
		prev = ring


## A ring round `axis` (life rings, fender loops).
func torus(key: String, c: Vector3, axis: Vector3, big: float, small: float, segs := 10, sides := 5) -> void:
	var f := frame_of(axis)
	var u: Vector3 = f[0]
	var v: Vector3 = f[1]
	var ax := axis.normalized()
	var grid: Array = []
	var norm: Array = []
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var out := u * cos(a) + v * sin(a)
		var row: Array = []
		var nrow: Array = []
		for s in sides:
			var b := TAU * float(s) / float(sides)
			var n := out * cos(b) + ax * sin(b)
			row.append(c + out * big + n * small)
			nrow.append(n)
		grid.append(row)
		norm.append(nrow)
	for i in segs:
		var i2 := (i + 1) % segs
		for s in sides:
			var s2 := (s + 1) % sides
			var fn: Vector3 = ((norm[i][s] as Vector3) + (norm[i2][s2] as Vector3)).normalized()
			tri(key, grid[i][s], grid[i2][s], grid[i2][s2], fn, [norm[i][s], norm[i2][s], norm[i2][s2]])
			tri(key, grid[i][s], grid[i2][s2], grid[i][s2], fn, [norm[i][s], norm[i2][s2], norm[i][s2]])


## A lofted grid (rows x columns, open both ways), smooth-shaded: each vertex carries the area-weighted normal of the
## faces round it; a point repeated in a row is a crease (each side keeps its own normals). One outward sense for the
## whole grid by a vote of "away from the line (0, axis_y, z)".
func skin(key: String, grid: Array, uvs: Array, axis_y: float) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var acc: Array = []
	for i in rows:
		var line: Array = []
		line.resize(cols)
		line.fill(Vector3.ZERO)
		acc.append(line)
	var vote := 0.0
	var faces: Array = []
	for i in rows - 1:
		for j in cols - 1:
			for t in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)], [Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]]:
				var a: Vector3 = grid[t[0].x][t[0].y]
				var b: Vector3 = grid[t[1].x][t[1].y]
				var c: Vector3 = grid[t[2].x][t[2].y]
				var n := (b - a).cross(c - a)
				if n.length_squared() < 1e-12:
					continue
				var mid := (a + b + c) / 3.0
				vote += signf(n.dot(mid - Vector3(0.0, axis_y, mid.z)))
				faces.append([t, n])
	var sense := 1.0 if vote >= 0.0 else -1.0
	for f in faces:
		for v in f[0]:
			acc[v.x][v.y] += (f[1] as Vector3) * sense
	for f in faces:
		var t: Array = f[0]
		var n: Vector3 = ((f[1] as Vector3) * sense).normalized()
		var ns: Array = []
		var q: Array = []
		for v in t:
			var vn: Vector3 = acc[v.x][v.y]
			ns.append(vn.normalized() if vn.length_squared() > 1e-12 else n)
			q.append(uvs[v.x][v.y])
		tri(key, grid[t[0].x][t[0].y], grid[t[1].x][t[1].y], grid[t[2].x][t[2].y], n, ns, q)


## Framed glass in the quad a-b-c-d (a, b along the bottom, c, d along the top; any facing `hint`): split into
## `panes` along a->b, each pane's frame `inset` wide in `frame_key` and its glass set back `recess`. With `inner`
## the glass and frames are also drawn from inside (that key), so a helm view sees a wall and not the sea.
func pane(glass_key: String, frame_key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3, inset := 0.05,
		panes := 1, recess := 0.025, inner := "") -> void:
	var n := newell([a, b, c, d])
	if n == Vector3.ZERO:
		return
	if n.dot(hint) < 0.0:
		n = -n
	for k in panes:
		var f0 := float(k) / float(panes)
		var f1 := float(k + 1) / float(panes)
		var p := [a.lerp(b, f0), a.lerp(b, f1), d.lerp(c, f1), d.lerp(c, f0)]
		var w := ((p[1] as Vector3) - (p[0] as Vector3)).length()
		var h := ((p[3] as Vector3) - (p[0] as Vector3)).length()
		var ix := clampf(inset / maxf(w, 0.01), 0.0, 0.3)
		var iy := clampf(inset / maxf(h, 0.01), 0.0, 0.3)
		var q: Array = []
		for i in 4:
			var sx := 1.0 if i == 0 or i == 3 else -1.0       # toward the pane's middle
			var sy := 1.0 if i < 2 else -1.0
			var across: Vector3 = ((p[1] as Vector3) - (p[0] as Vector3)) if i == 0 or i == 3 else ((p[0] as Vector3) - (p[1] as Vector3))
			var up: Vector3 = ((p[3] as Vector3) - (p[0] as Vector3)) if i < 2 else ((p[0] as Vector3) - (p[3] as Vector3))
			q.append((p[i] as Vector3) + across * ix * absf(sx) + up * iy * absf(sy))
		var g: Array = []
		for v in q:
			g.append((v as Vector3) - n * recess)
		for i in 4:
			var j := (i + 1) % 4
			quad(frame_key, p[i], p[j], q[j], q[i], n)
			# The frame's reveal down to the glass.
			var mid: Vector3 = ((q[i] as Vector3) + (q[j] as Vector3)) * 0.5
			var cen: Vector3 = ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5
			quad(frame_key, q[i], q[j], g[j], g[i], (cen - mid).normalized() + n * 0.1)
			if inner != "":
				quad(inner, p[i], p[j], q[j], q[i], -n)
		var guv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		poly(glass_key, g, n, guv)
		if inner != "":
			poly("glass", g, -n, guv)     # from inside a lit window is plain glass


## 2D line intersection of p + s*d and q + t*e (falls back to the mean of p and q when they are parallel).
static func _cross_lines(p: Vector2, d: Vector2, q: Vector2, e: Vector2) -> Vector2:
	var den := d.x * e.y - d.y * e.x
	if absf(den) < 1e-6:
		return (p + q) * 0.5
	var s := ((q.x - p.x) * e.y - (q.y - p.y) * e.x) / den
	return p + d * s


## The plan polygon moved in by `by[i]` along each edge i (negative moves it out).
static func offset_plan(plan: Array, by: Array) -> Array:
	var n := plan.size()
	var c := Vector2.ZERO
	for p in plan:
		c += p
	c /= float(n)
	var lines: Array = []
	for i in n:
		var a: Vector2 = plan[i]
		var b: Vector2 = plan[(i + 1) % n]
		var e := (b - a).normalized()
		var o := Vector2(e.y, -e.x)
		if o.dot((a + b) * 0.5 - c) < 0.0:
			o = -o
		lines.append([a - o * float(by[i]), e])
	var out: Array = []
	for i in n:
		var l0: Array = lines[(i - 1 + n) % n]
		var l1: Array = lines[i]
		out.append(_cross_lines(l0[0], l0[1], l1[0], l1[1]))
	return out


static func _per(v, n: int) -> Array:
	if v is Array:
		return v
	var out: Array = []
	for i in n:
		out.append(float(v))
	return out


## A cabin or wheelhouse. spec: plan (Array of Vector2 x, z, convex, in order round), y0 (base), top (float or one
## per vertex), lean (inset of the top per edge, float or Array; negative leans out), bands ([[from share, to share,
## key]]: key "glass" / "lit_glass" frames panes of at most `pane` m), frame (frame key), roof (key), visor (m the roof
## overhangs), visor_t (its thickness), inner (key of the inside faces, "" for none), skip (edges left open).
## Returns {"top": the top ring as Vector3s, "plan_top": the top polygon in 2D}.
func house(spec: Dictionary) -> Dictionary:
	var plan: Array = spec["plan"]
	var n := plan.size()
	var y0: float = spec["y0"]
	var tops := _per(spec["top"], n)
	var lean := _per(spec.get("lean", 0.0), n)
	var top2 := offset_plan(plan, lean)
	var bands: Array = spec.get("bands", [[0.0, 1.0, "paint"]])
	var frame: String = spec.get("frame", "dark")
	var inner: String = spec.get("inner", "")
	var pane_w: float = spec.get("pane", 1.1)
	var skip: Array = spec.get("skip", [])
	var c := Vector2.ZERO
	for p in plan:
		c += p
	c /= float(n)
	for i in n:
		if i in skip:
			continue
		var j := (i + 1) % n
		var a: Vector2 = plan[i]
		var b: Vector2 = plan[j]
		var e := b - a
		var o := Vector2(e.y, -e.x).normalized()
		if o.dot((a + b) * 0.5 - c) < 0.0:
			o = -o
		var hint := Vector3(o.x, 0.0, o.y)
		var B0 := Vector3(a.x, y0, a.y)
		var B1 := Vector3(b.x, y0, b.y)
		var T0 := Vector3(top2[i].x, float(tops[i]), top2[i].y)
		var T1 := Vector3(top2[j].x, float(tops[j]), top2[j].y)
		for band in bands:
			var f0: float = band[0]
			var f1: float = band[1]
			var key: String = band[2]
			var p0 := B0.lerp(T0, f0)
			var p1 := B1.lerp(T1, f0)
			var p2 := B1.lerp(T1, f1)
			var p3 := B0.lerp(T0, f1)
			if key == "glass" or key == "lit_glass":
				var panes := maxi(1, int(round(p0.distance_to(p1) / pane_w)))
				pane(key, frame, p0, p1, p2, p3, hint, spec.get("inset", 0.05), panes, 0.025, inner)
			else:
				quad(key, p0, p1, p2, p3, hint)
				if inner != "":
					quad(inner, p0, p1, p2, p3, -hint)
	var ring: Array = []
	for i in n:
		ring.append(Vector3(top2[i].x, float(tops[i]), top2[i].y))
	var roof: String = spec.get("roof", "paint")
	var visor: float = spec.get("visor", 0.0)
	if visor > 0.0:
		var t: float = spec.get("visor_t", 0.07)
		var outer := offset_plan(top2, _per(-visor, n))
		var lo: Array = []
		var hi: Array = []
		for i in n:
			lo.append(Vector3(outer[i].x, float(tops[i]) - t * 0.3, outer[i].y))
			hi.append(Vector3(outer[i].x, float(tops[i]) + t * 0.7, outer[i].y))
		poly(roof, hi, Vector3.UP)
		poly(spec.get("visor_key", frame), lo, Vector3.DOWN)
		for i in n:
			var j := (i + 1) % n
			var mid: Vector3 = ((lo[i] as Vector3) + (lo[j] as Vector3)) * 0.5
			quad(spec.get("visor_key", frame), lo[i], lo[j], hi[j], hi[i], mid - Vector3(c.x, mid.y, c.y))
	else:
		poly(roof, ring, Vector3.UP)
	if inner != "":
		poly(inner, ring, Vector3.DOWN)
	return {"top": ring, "plan_top": top2}


# --- the hull ---------------------------------------------------------------------------------------

## The stations joined by a Catmull-Rom curve (car_contour.gd `loft`, with its own step): z stays evenly spaced, every
## other value is held inside its neighbours' range (no bulge past a station).
static func loft(stations: Array, step: float) -> Array:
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
			var row: Array = []
			for c in p1.size():
				var v: float = 0.5 * ((2.0 * p1[c]) + (-p0[c] + p2[c]) * t
					+ (2.0 * p0[c] - 5.0 * p1[c] + 4.0 * p2[c] - p3[c]) * t * t
					+ (-p0[c] + 3.0 * p1[c] - 3.0 * p2[c] + p3[c]) * t * t * t)
				if c == 0:
					v = lerpf(p1[0], p2[0], t)
				else:
					v = clampf(v, minf(p1[c], p2[c]) - 0.01, maxf(p1[c], p2[c]) + 0.01)
				row.append(v)
			out.append(row)
	out.append((stations[n - 1] as Array).duplicate())
	return out


## The lofted hull. `form` rows: [t (0 transom, 1 stem), beam share, deck lift (m), keel share, chine share (of the
## half beam), chine y (m), flare (m the topsides bow out), rake (m the forefoot sits back of the stem head)].
## k: KINDS entry (len, beam, deck, keel). o: bulwark (m over the deck), bulwark_t, rail (spray rail width), ledge
## (chine ledge width), camber, deck_key, bulwark_key, hull_key, rows (lofted stations wanted).
## Returns the info boats.gd places things with: rows (metric: z, hw, deck_y, sheer_y, keel_y, chine_hw, chine_y, flare,
## rake), v_top / v_bot (the hull texture's height range), len.
func hull(form: Array, k: Dictionary, o: Dictionary) -> Dictionary:
	var L: float = k["len"]
	var hb: float = float(k["beam"]) * 0.5
	var bulwark: float = o.get("bulwark", 0.0)
	var bt: float = o.get("bulwark_t", 0.08)
	var metric: Array = []
	for f in form:
		var deck_y := float(k["deck"]) + float(f[2])
		var hw := hb * float(f[1])
		metric.append([(float(f[0]) - 0.5) * L, hw, deck_y, deck_y + bulwark * clampf(hw / (hb * 0.3), 0.0, 1.0),
			-float(k["keel"]) * float(f[3]), hw * float(f[4]), float(f[5]), float(f[6]), float(f[7])])
	var rows := loft(metric, maxf(L / float(o.get("rows", 26)), 0.3))
	var v_top := -INF
	var v_bot := INF
	for r in rows:
		v_top = maxf(v_top, float(r[3]))
		v_bot = minf(v_bot, float(r[4]))
	v_top += 0.04
	v_bot -= 0.04
	var info := {"rows": rows, "v_top": v_top, "v_bot": v_bot, "len": L, "bulwark": bulwark, "bt": bt, "hb": hb}
	var rail: float = o.get("rail", 0.035)
	var ledge: float = o.get("ledge", 0.05)
	var grid: Array = []
	var uvs: Array = []
	for r in rows:
		var half := _section(r, rail, ledge)
		var z: float = r[0]
		var rake: float = r[8]
		var keel_y: float = r[4]
		var top_y: float = r[3]
		var ring: Array = []
		var ring_uv: Array = []
		var full: Array = []
		for i in range(half.size() - 1, -1, -1):
			full.append(Vector2(-(half[i] as Vector2).x, (half[i] as Vector2).y))
		full.append_array(half)
		for p in full:
			var h := clampf((p.y - keel_y) / maxf(top_y - keel_y, 0.01), 0.0, 1.0)
			var zz := z - rake * (1.0 - h)
			ring.append(Vector3(p.x, p.y, zz))
			ring_uv.append(Vector2((zz + L * 0.5) / L, (v_top - p.y) / (v_top - v_bot)))
		grid.append(ring)
		uvs.append(ring_uv)
	var hk: String = o.get("hull_key", "hull")
	skin(hk, grid, uvs, (v_top + v_bot) * 0.5)
	# Transom (and a blunt bow's face): the end ring filled where it is wide.
	for e in [[0, -1.0], [grid.size() - 1, 1.0]]:
		var ring: Array = grid[e[0]]
		var r: Array = rows[e[0]]
		if float(r[1]) < 0.3:
			continue
		var flat := PackedVector2Array()
		var pts: Array = []
		for p in ring:
			var q := Vector2((p as Vector3).x, (p as Vector3).y)
			if flat.size() > 0 and flat[flat.size() - 1].distance_to(q) < 1e-4:
				continue
			flat.append(q)
			pts.append(p)
		if flat[0].distance_to(flat[flat.size() - 1]) < 1e-4:
			flat.remove_at(flat.size() - 1)
			pts.remove_at(pts.size() - 1)
		var idx := Geometry2D.triangulate_polygon(flat)
		var u0 := 0.006 if e[1] < 0.0 else 0.994
		for i in range(0, idx.size(), 3):
			var tq: Array = []
			for m in 3:
				var p: Vector3 = pts[idx[i + m]]
				tq.append(Vector2(u0, (v_top - p.y) / (v_top - v_bot)))
			tri(hk, pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]], Vector3(0, 0, e[1]), [], tq)
	# Deck (cambered), and the bulwark's inside face and cap.
	var dk: String = o.get("deck_key", "deck")
	var bk: String = o.get("bulwark_key", "paint")
	var camber: float = o.get("camber", 0.04)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var wa := maxf(float(a[1]) - (bt if bulwark > 0.0 else 0.0), 0.0)
		var wb := maxf(float(b[1]) - (bt if bulwark > 0.0 else 0.0), 0.0)
		var za: float = a[0]
		var zb: float = b[0]
		var ca := float(a[2]) + camber * float(a[1]) / hb
		var cb := float(b[2]) + camber * float(b[1]) / hb
		for s in [-1.0, 1.0]:
			quad(dk, Vector3(s * wa, a[2], za), Vector3(s * wb, b[2], zb), Vector3(0, cb, zb), Vector3(0, ca, za), Vector3.UP)
			if bulwark > 0.0 and float(a[3]) - float(a[2]) > 0.02:
				quad(bk, Vector3(s * wa, a[2], za), Vector3(s * wb, b[2], zb), Vector3(s * wb, b[3], zb), Vector3(s * wa, a[3], za),
					Vector3(-s, 0, 0))
				quad(bk, Vector3(s * wa, a[3], za), Vector3(s * wb, b[3], zb), Vector3(s * float(b[1]), b[3], zb),
					Vector3(s * float(a[1]), a[3], za), Vector3.UP)
	if bulwark > 0.0:
		# The bulwark's inside across the transom.
		var r0: Array = rows[0]
		var w0 := float(r0[1]) - bt
		quad(bk, Vector3(-w0, r0[2], r0[0] + bt), Vector3(w0, r0[2], r0[0] + bt), Vector3(w0, r0[3], r0[0] + bt),
			Vector3(-w0, r0[3], r0[0] + bt), Vector3(0, 0, 1))
		quad(bk, Vector3(-w0, r0[3], r0[0] + bt), Vector3(w0, r0[3], r0[0] + bt), Vector3(float(r0[1]), r0[3], r0[0]),
			Vector3(-float(r0[1]), r0[3], r0[0]), Vector3.UP)
	return info


## Right half of a station's section, keel to sheer (2D x, y); a repeated point is a crease.
static func _section(r: Array, rail: float, ledge: float) -> Array:
	var hw: float = r[1]
	var top: float = r[3]
	var keel := Vector2(0.0, r[4])
	var cw := minf(float(r[5]), hw * 0.98)
	var chine := Vector2(cw, minf(float(r[6]), top - 0.02))
	var flare: float = r[7]
	var out: Array = [keel]
	# The bottom: a shallow convex V with one spray rail half way out.
	var d := chine - keel
	var bow := Vector2(d.y, -d.x).normalized() * 0.04 * d.length()
	if bow.y > 0.0:
		bow = -bow
	var mid := keel.lerp(chine, 0.5) + bow * 0.6
	# Every station has the same points (the grid needs it): where the hull is too fine for them, the spray rail and
	# the chine ledge shrink to nothing.
	var fade := clampf((cw - 0.08) / 0.2, 0.0, 1.0)
	if rail > 0.0:
		var rw := Vector2(rail * fade, 0.0)
		out.append_array([mid, mid, mid + rw, mid + rw])
	else:
		out.append(mid)
	out.append(chine)
	var lip := chine
	if ledge > 0.0:
		lip = chine + Vector2(minf(ledge, maxf(hw - cw, 0.0)) * fade, 0.01 * fade)
		out.append_array([chine, lip, lip])
	else:
		out.append(chine)
	var sheer := Vector2(hw, top)
	var e := sheer - lip
	var o := Vector2(e.y, -e.x).normalized()
	if o.x < 0.0:
		o = -o
	out.append(lip.lerp(sheer, 0.34) + o * flare * 0.9)
	out.append(lip.lerp(sheer, 0.68) + o * flare * 0.8)
	out.append(sheer)
	return out


## The lofted hull's numbers at z (straight between lofted rows): [hw, deck_y, sheer_y, keel_y, chine_hw, chine_y].
static func at(info: Dictionary, z: float) -> Array:
	var rows: Array = info["rows"]
	if z <= float(rows[0][0]):
		var r: Array = rows[0]
		return [r[1], r[2], r[3], r[4], r[5], r[6]]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if z >= float(a[0]) and z <= float(b[0]):
			var f := (z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			var out: Array = []
			for c in range(1, 7):
				out.append(lerpf(a[c], b[c], f))
			return out
	var l: Array = rows[rows.size() - 1]
	return [l[1], l[2], l[3], l[4], l[5], l[6]]


## The hull's outside half width at height y on the station at z (topsides between the chine and the sheer).
static func side_x(info: Dictionary, z: float, y: float) -> float:
	var s := at(info, z)
	var hw: float = s[0]
	var cw: float = s[4]
	var cy: float = s[5]
	var top: float = s[2]
	if y >= top:
		return hw
	if y <= cy:
		var keel: float = s[3]
		return cw * clampf((y - keel) / maxf(cy - keel, 0.01), 0.0, 1.0)
	return lerpf(cw, hw, (y - cy) / maxf(top - cy, 0.01))


## A line along the hull's side at a height share between the chine (0) and the sheer (1), `out` metres proud, from z0
## to z1 (both sides with mirror). For strakes and glow lines.
static func side_line(info: Dictionary, share: float, out: float, z0: float, z1: float, step: float, side: float) -> Array:
	var pts: Array = []
	var n := maxi(2, int(ceil((z1 - z0) / step)) + 1)
	for i in n:
		var z := lerpf(z0, z1, float(i) / float(n - 1))
		var s := at(info, z)
		var y := lerpf(float(s[5]), float(s[2]), share)
		pts.append(Vector3(side * (side_x(info, z, y) + out), y, z))
	return pts
