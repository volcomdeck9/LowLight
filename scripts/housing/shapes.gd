extends RefCounted
## Shaped geometry for interiors (furniture, fit-out, the penthouse). One builder collects triangles per material key
## and hands back one mesh per key, so a piece of furniture is a few draw calls instead of one per box.
##
## Primitives: `cbox` (a box with chamfered edges; `soft` gives it pillow normals for cushions and mattresses),
## `cyl` (a tapered cylinder, legs, rods, cups, shades), `clump` (a lumpy leaf mass), `blades` (a spray of leaves),
## `cards` (leaves scattered over a panel). Everything goes through `xf`, a transform the caller can set, so
## fit-out is laid out in a wall's own frame. No random numbers: lumps and leaves come from a hash of the position.
## UVs: by default each face gets the whole texture (the old BoxMesh mapping, `uv_scale` (3, 2) on the material);
## with `uv_metres` > 0 the texture tiles every that many metres instead (long counters, panelling).
##
## `item_meshes(item)` turns a catalogue piece (boxes with a material key) into shaped meshes by rules (see `_part`)
## plus per-piece extras (`_extras`), cached per piece id. The piece's size and footprint do not change.

const UVS := Vector2(1.0 / 3.0, 0.5)
const Furn := preload("res://scripts/housing/furniture.gd")

var groups := {}
var xf := Transform3D.IDENTITY
var uv_metres := 0.0
var tris := 0

static var _cache := {}


# --- output ------------------------------------------------------------------

func meshes() -> Dictionary:
	var out := {}
	for key in groups:
		var g: Array = groups[key]
		if (g[0] as PackedVector3Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_NORMAL] = g[1]
		arr[Mesh.ARRAY_TEX_UV] = g[2]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out[key] = m
	return out


## One MeshInstance3D per material key under `parent`; `mat_for(key)` gives the material.
func commit(parent: Node3D, mat_for: Callable) -> Array:
	var made: Array = []
	var ms := meshes()
	for key in ms:
		var mi := MeshInstance3D.new()
		mi.mesh = ms[key]
		mi.material_override = mat_for.call(key)
		mi.set_meta("key", key)
		parent.add_child(mi)
		made.append(mi)
	return made


func _g(key: String) -> Array:
	if not groups.has(key):
		groups[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	return groups[key]


## A triangle in local space (before `xf`). Godot's front faces wind clockwise seen from outside.
func tri(key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var g := _g(key)
	var bs := xf.basis
	g[0].append(xf * a)
	g[0].append(xf * b)
	g[0].append(xf * c)
	g[1].append((bs * na).normalized())
	g[1].append((bs * nb).normalized())
	g[1].append((bs * nc).normalized())
	g[2].append(ua)
	g[2].append(ub)
	g[2].append(uc)
	tris += 1


## A flat polygon (convex, in order either way round) facing `out`, UVs projected on its dominant axis.
## `ns` (optional) gives a normal per point for smooth shading.
func poly(key: String, pts: Array, out: Vector3, ns: Array = [], uvbox := AABB()) -> void:
	if pts.size() < 3:
		return
	var a: Vector3 = pts[0]
	var cr: Vector3 = (pts[1] - a).cross(pts[2] - a)
	if cr.length_squared() < 1e-12 and pts.size() > 3:
		cr = (pts[2] - a).cross(pts[3] - a)
	var flip := cr.dot(out) > 0.0
	var n := out.normalized()
	var uvs: Array = []
	for p in pts:
		uvs.append(_uv(p, n, uvbox))
	for i in range(1, pts.size() - 1):
		var i1 := i
		var i2 := i + 1
		if flip:
			i1 = i + 1
			i2 = i
		var n0: Vector3 = ns[0] if not ns.is_empty() else n
		var n1: Vector3 = ns[i1] if not ns.is_empty() else n
		var n2: Vector3 = ns[i2] if not ns.is_empty() else n
		tri(key, pts[0], pts[i1], pts[i2], n0, n1, n2, uvs[0], uvs[i1], uvs[i2])


func _uv(p: Vector3, n: Vector3, box: AABB) -> Vector2:
	var an := n.abs()
	var u: float
	var v: float
	if uv_metres > 0.0:
		var q := p
		if an.x >= an.y and an.x >= an.z:
			u = q.z * signf(n.x)
			v = -q.y
		elif an.y >= an.z:
			u = q.x
			v = q.z * signf(n.y)
		else:
			u = -q.x * signf(n.z)
			v = -q.y
		return Vector2(u, v) / uv_metres * UVS
	var s := box.size
	if s.x <= 0.0:
		return Vector2.ZERO
	var r := (p - box.position)
	if an.x >= an.y and an.x >= an.z:
		u = r.z / maxf(s.z, 0.001)
		if n.x < 0.0:
			u = 1.0 - u
		v = 1.0 - r.y / maxf(s.y, 0.001)
	elif an.y >= an.z:
		u = r.x / maxf(s.x, 0.001)
		v = r.z / maxf(s.z, 0.001)
		if n.y < 0.0:
			v = 1.0 - v
	else:
		u = r.x / maxf(s.x, 0.001)
		if n.z > 0.0:
			u = u
		else:
			u = 1.0 - u
		v = 1.0 - r.y / maxf(s.y, 0.001)
	return Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0)) * UVS


# --- primitives ----------------------------------------------------------------

## A box centred on `c`, size `s`, with its edges cut back by `bevel` (44 triangles; 12 when bevel is 0).
## `soft` tilts the normals out toward every edge, so it shades like a cushion.
func cbox(key: String, c: Vector3, s: Vector3, bevel := 0.01, soft := false) -> void:
	var h := s.abs() * 0.5
	if h.x < 0.001 or h.y < 0.001 or h.z < 0.001:
		return
	var b := clampf(bevel, 0.0, minf(h.x, minf(h.y, h.z)) * 0.9)
	var box := AABB(c - h, h * 2.0)
	if b < 0.0045:   # a chamfer under 4.5 mm does not show: a plain box (12 triangles instead of 44)
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var nrm := Vector3.ZERO
				nrm[ax] = sg
				var u := (ax + 1) % 3
				var w := (ax + 2) % 3
				var pts: Array = []
				for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p := Vector3.ZERO
					p[ax] = sg * h[ax]
					p[u] = float(k[0]) * h[u]
					p[w] = float(k[1]) * h[w]
					pts.append(c + p)
				poly(key, pts, nrm, [], box)
		return
	var tilt := 0.55 if soft else 0.0
	# Corner points: V[axis][corner], corner index from the signs.
	var V := {}
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var sg := Vector3(sx, sy, sz)
				V[[0, sx, sy, sz]] = c + Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
				V[[1, sx, sy, sz]] = c + Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
				V[[2, sx, sy, sz]] = c + Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
	var N := func(ax: int, sx: int, sy: int, sz: int) -> Vector3:
		var sg := Vector3(sx, sy, sz)
		var n := sg * tilt
		n[ax] = sg[ax]
		return n.normalized()
	# The six faces.
	for ax in 3:
		for sgn: int in [-1, 1]:
			var pts: Array = []
			var ns: Array = []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var sg := [0, 0, 0]
				sg[ax] = sgn
				sg[(ax + 1) % 3] = k[0]
				sg[(ax + 2) % 3] = k[1]
				pts.append(V[[ax, sg[0], sg[1], sg[2]]])
				ns.append(N.call(ax, sg[0], sg[1], sg[2]))
			var out := Vector3.ZERO
			out[ax] = sgn
			poly(key, pts, out, ns if soft else [], box)
	# The twelve edge strips.
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		# the strip runs along `ax`, between the faces of a1 and a2
		for s1: int in [-1, 1]:
			for s2: int in [-1, 1]:
				var pts: Array = []
				var ns: Array = []
				for e in [[-1, a1], [1, a1], [1, a2], [-1, a2]]:
					var sg := [0, 0, 0]
					sg[ax] = e[0]
					sg[a1] = s1
					sg[a2] = s2
					pts.append(V[[e[1], sg[0], sg[1], sg[2]]])
					ns.append(N.call(e[1], sg[0], sg[1], sg[2]))
				var out := Vector3.ZERO
				out[a1] = s1
				out[a2] = s2
				poly(key, pts, out, ns if soft else [], box)
	# The eight corners.
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var pts: Array = [V[[0, sx, sy, sz]], V[[1, sx, sy, sz]], V[[2, sx, sy, sz]]]
				var ns: Array = [N.call(0, sx, sy, sz), N.call(1, sx, sy, sz), N.call(2, sx, sy, sz)]
				poly(key, pts, Vector3(sx, sy, sz), ns if soft else [], box)


## A tapered cylinder from `a` (radius r0) to `b` (radius r1). `caps`: 0 none, 1 the b end, 2 both.
## `sq` squashes it across (x scale of the cross-section, for oval shapes).
func cyl(key: String, a: Vector3, b: Vector3, r0: float, r1: float, sides := 8, caps := 2, sq := 1.0) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 0.001:
		return
	var up := axis / length
	var side := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := up.cross(side).normalized()
	var v := up.cross(u).normalized()
	var slope := (r0 - r1) / length
	var ring0: Array = []
	var ring1: Array = []
	var nrm: Array = []
	for i in sides + 1:
		var t := TAU * float(i) / float(sides) + PI / float(sides)
		var d := u * cos(t) * sq + v * sin(t)
		ring0.append(a + d * r0)
		ring1.append(b + d * r1)
		nrm.append((d + up * slope).normalized())
	for i in sides:
		var uv0 := Vector2(float(i) / float(sides), 1.0) * UVS
		var uv1 := Vector2(float(i + 1) / float(sides), 1.0) * UVS
		var uv2 := Vector2(float(i + 1) / float(sides), 0.0) * UVS
		var uv3 := Vector2(float(i) / float(sides), 0.0) * UVS
		var p0: Vector3 = ring0[i]
		var p1: Vector3 = ring0[i + 1]
		var p2: Vector3 = ring1[i + 1]
		var p3: Vector3 = ring1[i]
		var n0: Vector3 = nrm[i]
		var n1: Vector3 = nrm[i + 1]
		var mid := (p0 + p1 + p2 + p3) * 0.25
		var outd := (mid - (a + b) * 0.5)
		var cr := (p1 - p0).cross(p2 - p0)
		if cr.dot(outd) > 0.0:
			tri(key, p0, p2, p1, n0, n1, n1, uv0, uv2, uv1)
			tri(key, p0, p3, p2, n0, n0, n1, uv0, uv3, uv2)
		else:
			tri(key, p0, p1, p2, n0, n1, n1, uv0, uv1, uv2)
			tri(key, p0, p2, p3, n0, n1, n0, uv0, uv2, uv3)
	if caps >= 1 and r1 > 0.001:
		var pts: Array = []
		for i in sides:
			pts.append(ring1[i])
		poly(key, pts, up, [], AABB(b - Vector3.ONE * r1, Vector3.ONE * r1 * 2.0))
	if caps >= 2 and r0 > 0.001:
		var pts: Array = []
		for i in sides:
			pts.append(ring0[i])
		poly(key, pts, -up, [], AABB(a - Vector3.ONE * r0, Vector3.ONE * r0 * 2.0))


## A lumpy mass of leaves inside the ellipsoid centre `c`, radii `r` (80 flat-shaded triangles).
func clump(key: String, c: Vector3, r: Vector3, salt := 0) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var vs: Array = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var fs := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5],
		[2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var seed := hash(Vector3i(roundi(c.x * 100.0), roundi(c.y * 100.0), roundi(c.z * 100.0))) + salt
	var bump := func(d: Vector3) -> Vector3:
		var dn := d.normalized()
		var k := hash(Vector3i(roundi(dn.x * 50.0), roundi(dn.y * 50.0), roundi(dn.z * 50.0))) ^ seed
		var j := 0.78 + float(absi(k) % 1000) / 1000.0 * 0.32
		if dn.y < -0.5:
			j *= 0.8   # flatter underneath
		return c + Vector3(dn.x * r.x, dn.y * r.y, dn.z * r.z) * j
	var box := AABB(c - r, r * 2.0)
	for f in fs:
		var a: Vector3 = vs[f[0]]
		var b: Vector3 = vs[f[1]]
		var d: Vector3 = vs[f[2]]
		var ab := (a + b) * 0.5
		var bd := (b + d) * 0.5
		var da := (d + a) * 0.5
		for sub in [[a, ab, da], [ab, b, bd], [da, bd, d], [ab, bd, da]]:
			var p0: Vector3 = bump.call(sub[0])
			var p1: Vector3 = bump.call(sub[1])
			var p2: Vector3 = bump.call(sub[2])
			var out: Vector3 = ((p0 + p1 + p2) / 3.0 - c)
			poly(key, [p0, p1, p2], out, [], box)


## Leaves sprouting from `base` out to the box of half size `h` above it: `n` bent blades, both faces drawn.
func blades(key: String, base: Vector3, h: Vector3, n := 9) -> void:
	var seed := absi(hash(Vector3i(roundi(base.x * 100.0), roundi(base.y * 100.0), roundi(base.z * 100.0))))
	for i in n:
		var k := (seed >> (i % 16)) + i * 7919
		var ang := TAU * (float(i) + float(k % 100) / 200.0) / float(n)
		var reach := 0.65 + float((k / 7) % 100) / 300.0
		var rise := 0.7 + float((k / 13) % 100) / 250.0
		var dir := Vector3(cos(ang) * h.x, 0.0, sin(ang) * h.z) * reach
		var top := Vector3(0, h.y * 2.0 * rise, 0)
		var wide := minf(h.x, h.z) * 0.22 + 0.012
		var across := Vector3(-sin(ang), 0, cos(ang)) * wide
		# three points along the blade: out and up, then arching over and down
		var p := [base, base + dir * 0.35 + top * 0.75, base + dir * 0.8 + top * 0.95, base + dir * 1.05 + top * 0.6]
		var wd := [0.15, 1.0, 0.7, 0.05]
		for s in 3:
			var a: Vector3 = p[s]
			var b: Vector3 = p[s + 1]
			var a0: Vector3 = a - across * wd[s]
			var a1: Vector3 = a + across * wd[s]
			var b0: Vector3 = b - across * wd[s + 1]
			var b1: Vector3 = b + across * wd[s + 1]
			var nrm := (b - a).cross(across).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			var v0 := float(s) / 3.0
			var v1 := float(s + 1) / 3.0
			var uva := [Vector2(0, v0) * UVS, Vector2(1, v0) * UVS, Vector2(1, v1) * UVS, Vector2(0, v1) * UVS]
			tri(key, a0, b1, a1, nrm, nrm, nrm, uva[0], uva[2], uva[1])
			tri(key, a0, b0, b1, nrm, nrm, nrm, uva[0], uva[3], uva[2])
			tri(key, a0, a1, b1, -nrm, -nrm, -nrm, uva[0], uva[1], uva[2])
			tri(key, a0, b1, b0, -nrm, -nrm, -nrm, uva[0], uva[2], uva[3])


## Leaves scattered over a flat panel (a vine on a wall, a hanging spray): `n` small diamonds facing `facing`.
func cards(key: String, c: Vector3, s: Vector3, n := 16) -> void:
	var seed := absi(hash(Vector3i(roundi(c.x * 100.0), roundi(c.y * 100.0), roundi(c.z * 100.0))))
	var flat := 0 if s.x <= s.y and s.x <= s.z else (1 if s.y <= s.z else 2)
	var nrm := Vector3.ZERO
	nrm[flat] = 1.0
	for i in n:
		var k := absi(hash(seed + i * 31))
		var p := c
		for ax in 3:
			if ax != flat:
				p[ax] += (float((k >> (ax * 5)) % 100) / 100.0 - 0.5) * s[ax] * 0.9
		p[flat] += (float(k % 7) / 7.0 - 0.5) * s[flat]
		var sz := 0.05 + float(k % 40) / 1000.0
		var ang := float(k % 628) / 100.0
		var u := Vector3.ZERO
		var w := Vector3.ZERO
		var a1 := (flat + 1) % 3
		var a2 := (flat + 2) % 3
		u[a1] = cos(ang) * sz
		u[a2] = sin(ang) * sz
		w[a1] = -sin(ang) * sz * 0.45
		w[a2] = cos(ang) * sz * 0.45
		var tilt := nrm * sz * 0.4
		var q := [p - u, p + w + tilt, p + u, p - w + tilt]
		var uv := [Vector2(0, 0.5) * UVS, Vector2(0.5, 0) * UVS, Vector2(1, 0.5) * UVS, Vector2(0.5, 1) * UVS]
		for side: float in [1.0, -1.0]:
			var nn: Vector3 = nrm * side
			var o := nn * 0.002
			if side > 0.0:
				tri(key, q[0] + o, q[1] + o, q[2] + o, nn, nn, nn, uv[0], uv[1], uv[2])
				tri(key, q[0] + o, q[2] + o, q[3] + o, nn, nn, nn, uv[0], uv[2], uv[3])
			else:
				tri(key, q[0] + o, q[2] + o, q[1] + o, nn, nn, nn, uv[0], uv[2], uv[1])
				tri(key, q[0] + o, q[3] + o, q[2] + o, nn, nn, nn, uv[0], uv[3], uv[2])


## A rounded box: every edge an arc of radius `r`. `div` 1: 48 triangles, one chamfer-like step per edge and a
## centre point on each face (so `puff`, metres per axis, can bulge the faces: pillows, cushions); `div` 2: 108,
## flat faces and two-step arcs (mattresses, rolled arms, appliance shells); `div` 3: 192, both.
func rbox(key: String, c: Vector3, s: Vector3, r: float, div := 1, puff := Vector3.ZERO) -> void:
	var h := s.abs() * 0.5
	if h.x < 0.001 or h.y < 0.001 or h.z < 0.001:
		return
	r = clampf(r, 0.001, minf(h.x, minf(h.y, h.z)) * 0.98)
	var lists: Array = []
	for ax in 3:
		var e: float = h[ax]
		var q: float = e - r
		match div:
			2: lists.append([-e, -q, q, e])
			3: lists.append([-e, -q, 0.0, q, e])
			_: lists.append([-e, 0.0, e])
	var inner := h - Vector3.ONE * r
	var box := AABB(c - h, h * 2.0)
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		var lu: Array = lists[u]
		var lw: Array = lists[w]
		for sg: float in [-1.0, 1.0]:
			var pts: Array = []
			var nrm: Array = []
			var uvs: Array = []
			for a in lu.size():
				var row: Array = []
				var nrow: Array = []
				var urow: Array = []
				for b in lw.size():
					var p := Vector3.ZERO
					p[ax] = sg * h[ax]
					p[u] = lu[a]
					p[w] = lw[b]
					var inn := p.clamp(-inner, inner)
					var d := p - inn
					var n := Vector3.ZERO
					n[ax] = sg
					if d.length_squared() > 1e-10:
						n = d.normalized()
					var q := inn + n * r
					var fu := float(lu[a]) / h[u]
					var fw := float(lw[b]) / h[w]
					var bulge: float = puff[ax] * (1.0 - fu * fu) * (1.0 - fw * fw)
					if bulge != 0.0:
						q[ax] += sg * bulge
						var t := Vector3.ZERO
						t[u] = puff[ax] * 2.0 * fu / h[u] * (1.0 - fw * fw)
						t[w] = puff[ax] * 2.0 * fw / h[w] * (1.0 - fu * fu)
						n = (n + t).normalized()
					row.append(c + q)
					nrow.append(n)
					var uv := Vector2((fu + 1.0) * 0.5, (1.0 - fw) * 0.5)
					if uv_metres > 0.0:
						uv = _uv(c + q, n, box)
					else:
						uv *= UVS
					urow.append(uv)
				pts.append(row)
				nrm.append(nrow)
				uvs.append(urow)
			var out := Vector3.ZERO
			out[ax] = sg
			for a in lu.size() - 1:
				for b in lw.size() - 1:
					_quad(key, pts[a][b], pts[a + 1][b], pts[a + 1][b + 1], pts[a][b + 1],
						nrm[a][b], nrm[a + 1][b], nrm[a + 1][b + 1], nrm[a][b + 1],
						uvs[a][b], uvs[a + 1][b], uvs[a + 1][b + 1], uvs[a][b + 1], out)


## Two triangles for a quad (a b c d in order round it), wound to face `out`. Degenerate halves are dropped.
func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, out: Vector3) -> void:
	var cr := (b - a).cross(c - a)
	if cr.length_squared() < 1e-14:
		cr = (c - a).cross(d - a)
	var flip := cr.dot(out) > 0.0
	for t in [[a, b, c, na, nb, nc, ua, ub, uc], [a, c, d, na, nc, nd, ua, uc, ud]]:
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		if (p1 - p0).cross(p2 - p0).length_squared() < 1e-14:
			continue
		if flip:
			tri(key, p0, p2, p1, t[3], t[5], t[4], t[6], t[8], t[7])
		else:
			tri(key, p0, p1, p2, t[3], t[4], t[5], t[6], t[7], t[8])


## A smooth surface through a grid of points (rows of equal length): a draped duvet, a quilt's skirt, a canopy.
## Faces point away from `ref` (a point inside or under it); `both` draws the back too.
func sheet(key: String, rows: Array, ref: Vector3, both := false) -> void:
	var nr := rows.size()
	if nr < 2:
		return
	var nc: int = (rows[0] as Array).size()
	var ns: Array = []
	for i in nr:
		var nrow: Array = []
		for j in nc:
			var p: Vector3 = rows[i][j]
			var di: Vector3 = rows[mini(i + 1, nr - 1)][j] - rows[maxi(i - 1, 0)][j]
			var dj: Vector3 = rows[i][mini(j + 1, nc - 1)] - rows[i][maxi(j - 1, 0)]
			var n := di.cross(dj)
			if n.length_squared() < 1e-12:
				n = p - ref
			n = n.normalized()
			if n.dot(p - ref) < 0.0:
				n = -n
			nrow.append(n)
		ns.append(nrow)
	for i in nr - 1:
		for j in nc - 1:
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i + 1][j]
			var cc: Vector3 = rows[i + 1][j + 1]
			var d: Vector3 = rows[i][j + 1]
			var uva := Vector2(float(j) / float(nc - 1), float(i) / float(nr - 1)) * UVS
			var uvb := Vector2(float(j) / float(nc - 1), float(i + 1) / float(nr - 1)) * UVS
			var uvc := Vector2(float(j + 1) / float(nc - 1), float(i + 1) / float(nr - 1)) * UVS
			var uvd := Vector2(float(j + 1) / float(nc - 1), float(i) / float(nr - 1)) * UVS
			var out: Vector3 = (a + b + cc + d) * 0.25 - ref
			_quad(key, a, b, cc, d, ns[i][j], ns[i + 1][j], ns[i + 1][j + 1], ns[i][j + 1], uva, uvb, uvc, uvd, out)
			if both:
				_quad(key, a, b, cc, d, -ns[i][j], -ns[i + 1][j], -ns[i + 1][j + 1], -ns[i][j + 1], uva, uvb, uvc, uvd, -out)


## A solid of revolution round the vertical through `at`: `prof` is (radius, height) pairs from bottom to top.
## A radius of 0 closes the end. `sq` squashes it along x (ovals). Smooth normals from the profile.
func lathe(key: String, at: Vector3, prof: Array, sides := 12, sq := 1.0) -> void:
	var np := prof.size()
	if np < 2:
		return
	var pn: Array = []
	for i in np:
		var a: Vector2 = prof[maxi(i - 1, 0)]
		var b: Vector2 = prof[mini(i + 1, np - 1)]
		var t := b - a
		pn.append(Vector2(t.y, -t.x).normalized())
	for k in sides:
		var a0 := TAU * float(k) / float(sides)
		var a1 := TAU * float(k + 1) / float(sides)
		var d0 := Vector3(cos(a0) * sq, 0, sin(a0))
		var d1 := Vector3(cos(a1) * sq, 0, sin(a1))
		var e0 := Vector3(cos(a0), 0, sin(a0))
		var e1 := Vector3(cos(a1), 0, sin(a1))
		for i in np - 1:
			var p: Vector2 = prof[i]
			var q: Vector2 = prof[i + 1]
			var pa := at + d0 * p.x + Vector3(0, p.y, 0)
			var pb := at + d1 * p.x + Vector3(0, p.y, 0)
			var qa := at + d0 * q.x + Vector3(0, q.y, 0)
			var qb := at + d1 * q.x + Vector3(0, q.y, 0)
			var n0: Vector2 = pn[i]
			var n1: Vector2 = pn[i + 1]
			var na := (e0 * n0.x + Vector3(0, n0.y, 0)).normalized()
			var nb := (e1 * n0.x + Vector3(0, n0.y, 0)).normalized()
			var nqa := (e0 * n1.x + Vector3(0, n1.y, 0)).normalized()
			var nqb := (e1 * n1.x + Vector3(0, n1.y, 0)).normalized()
			var u0 := float(k) / float(sides)
			var u1 := float(k + 1) / float(sides)
			var v0 := 1.0 - float(i) / float(np - 1)
			var v1 := 1.0 - float(i + 1) / float(np - 1)
			var mid := (pa + pb + qa + qb) * 0.25
			var out := (e0 + e1) * 0.5 * (n0.x + n1.x) + Vector3(0, (n0.y + n1.y), 0)
			if out.length_squared() < 1e-8:
				out = mid - at
			_quad(key, pa, pb, qb, qa, na, nb, nqb, nqa, Vector2(u0, v0) * UVS, Vector2(u1, v0) * UVS,
				Vector2(u1, v1) * UVS, Vector2(u0, v1) * UVS, out)


## A bent rod through `pts` (round, `r`), one cylinder per leg: chair frames, rails, ladders.
func tube(key: String, pts: Array, r: float, sides := 6) -> void:
	for i in pts.size() - 1:
		cyl(key, pts[i], pts[i + 1], r, r, sides, 0)


## Draw everything from `fn` (a Callable taking no arguments) inside the extra transform `t` (on top of `xf`).
func within(t: Transform3D, fn: Callable) -> void:
	var keep := xf
	xf = xf * t
	fn.call()
	xf = keep


## A flat frame of four bars round a rectangle in the plane facing `n` (+z by default): a bezel, a casing.
func frame(key: String, c: Vector3, w: float, h: float, bar: float, depth: float, bevel := 0.004) -> void:
	cbox(key, c + Vector3(0, (h - bar) * 0.5, 0), Vector3(w, bar, depth), bevel)
	cbox(key, c - Vector3(0, (h - bar) * 0.5, 0), Vector3(w, bar, depth), bevel)
	cbox(key, c + Vector3((w - bar) * 0.5, 0, 0), Vector3(bar, h - bar * 2.0, depth), bevel)
	cbox(key, c - Vector3((w - bar) * 0.5, 0, 0), Vector3(bar, h - bar * 2.0, depth), bevel)


## The same frame lying flat (a rug's border, an inlay): w along x, d along z, `thick` tall.
func frame_flat(key: String, c: Vector3, w: float, d: float, bar: float, thick: float) -> void:
	cbox(key, c + Vector3(0, 0, (d - bar) * 0.5), Vector3(w, thick, bar), 0.0)
	cbox(key, c - Vector3(0, 0, (d - bar) * 0.5), Vector3(w, thick, bar), 0.0)
	cbox(key, c + Vector3((w - bar) * 0.5, 0, 0), Vector3(bar, thick, d - bar * 2.0), 0.0)
	cbox(key, c - Vector3((w - bar) * 0.5, 0, 0), Vector3(bar, thick, d - bar * 2.0), 0.0)


# --- catalogue pieces ----------------------------------------------------------

## Shaped meshes for a catalogue piece: { material key: ArrayMesh }, cached per id.
static func item_meshes(item: Dictionary) -> Dictionary:
	var id := str(item["id"])
	if _cache.has(id):
		return _cache[id]
	var s := new()
	if Furn.build(s, item):
		var built: Dictionary = s.meshes()
		_cache[id] = built
		return built
	var parts: Array = item["parts"]
	var plants: Array = []
	for p in parts:
		if str(p[6]).begins_with("plant"):
			plants.append(p)
	var skip := _extras(s, item)
	for i in parts.size():
		if skip.has(i):
			continue
		_part(s, item, parts[i], plants)
	var out := s.meshes()
	_cache[id] = out
	return out


static func _is_leg(p: Array) -> bool:
	var sx := float(p[3])
	var sy := float(p[4])
	var sz := float(p[5])
	return maxf(sx, sz) <= 0.11 and sy >= 2.2 * maxf(sx, sz)


## One catalogue box turned into a shape, by what it is made of and how it is proportioned.
static func _part(s, item: Dictionary, p: Array, plants: Array) -> void:
	var c := Vector3(p[0], p[1], p[2])
	var sz := Vector3(p[3], p[4], p[5])
	var key := str(p[6])
	var cat := str(item["cat"])
	var lo := minf(sz.x, minf(sz.y, sz.z))
	var hi := maxf(sz.x, maxf(sz.y, sz.z))
	if key.begins_with("plant"):
		if lo < 0.13 and lo * 4.0 < hi:
			s.cards(key, c, sz, clampi(int(sz.x * sz.y * sz.z / maxf(lo, 0.01) * 60.0), 8, 26))
		elif sz.y > 0.55 * maxf(sz.x, sz.z):
			s.blades(key, c - Vector3(0, sz.y * 0.5, 0), sz * 0.5, 9 if hi > 0.3 else 6)
			s.clump(key, c - Vector3(0, sz.y * 0.2, 0), sz * Vector3(0.28, 0.25, 0.28))
		else:
			s.clump(key, c, sz * 0.5)
		return
	# A pot: a squarish stone or plastic part with leaves standing on it.
	for q in plants:
		var qc := Vector3(q[0], q[1], q[2])
		var qs := Vector3(q[3], q[4], q[5])
		if absf(qc.x - c.x) < sz.x * 0.5 and absf(qc.z - c.z) < sz.z * 0.5 \
				and absf((qc.y - qs.y * 0.5) - (c.y + sz.y * 0.5)) < 0.12 and absf(sz.x - sz.z) < 0.35 * hi and sz.y > 0.03:
			var r := minf(sz.x, sz.z) * 0.5
			s.cyl(key, c - Vector3(0, sz.y * 0.5, 0), c + Vector3(0, sz.y * 0.5 - 0.02, 0), r * 0.78, r, 10, 2, sz.x / sz.z if sz.z > 0.0 else 1.0)
			s.cyl(key, c + Vector3(0, sz.y * 0.5 - 0.03, 0), c + Vector3(0, sz.y * 0.5, 0), r * 1.04, r * 1.04, 10, 1, sz.x / sz.z if sz.z > 0.0 else 1.0)
			s.cyl("dark", c + Vector3(0, sz.y * 0.5 - 0.035, 0), c + Vector3(0, sz.y * 0.5 - 0.005, 0), r * 0.9, r * 0.9, 10, 1)
			return
	# Legs, posts and rods: round.
	if _is_leg(p):
		var r := maxf(sz.x, sz.z) * 0.5
		s.cyl(key, c - Vector3(0, sz.y * 0.5, 0), c + Vector3(0, sz.y * 0.5, 0), r * 0.78, r, 8)
		return
	var thin := 0
	for ax in 3:
		if sz[ax] <= 0.09:
			thin += 1
	var dims := [sz.x, sz.y, sz.z]
	dims.sort()
	if thin == 2 and hi >= 3.0 * float(dims[1]) and (key.begins_with("glow") or key == "metal" or key == "dark"):
		var ax := 0 if sz.x == hi else (1 if sz.y == hi else 2)
		var d := Vector3.ZERO
		d[ax] = hi * 0.5
		var r := 0.0
		for k in 3:
			if k != ax:
				r = maxf(r, sz[k] * 0.5)
		s.cyl(key, c - d, c + d, r, r, 8)
		return
	# Small round things: cups, bottles, cans, jars, candles, plates.
	if (cat == "small" or item.get("place", "") == "surface") and absf(sz.x - sz.z) < 0.25 * maxf(sz.x, sz.z) and hi < 0.45 \
			and not key.begins_with("poster") and not key.begins_with("word") and key != "screen":
		var r := maxf(sz.x, sz.z) * 0.5
		var bottle := sz.y > 2.2 * sz.x
		if bottle:
			s.cyl(key, c - Vector3(0, sz.y * 0.5, 0), c + Vector3(0, sz.y * 0.15, 0), r, r, 10, 1)
			s.cyl(key, c + Vector3(0, sz.y * 0.15, 0), c + Vector3(0, sz.y * 0.32, 0), r, r * 0.4, 10, 0)
			s.cyl(key, c + Vector3(0, sz.y * 0.32, 0), c + Vector3(0, sz.y * 0.5, 0), r * 0.4, r * 0.4, 10, 1)
		else:
			s.cyl(key, c - Vector3(0, sz.y * 0.5, 0), c + Vector3(0, sz.y * 0.5, 0), r * 0.88, r, 12, 2)
		return
	# A lamp's shade: a glowing lump in a lighting piece.
	if cat == "lights" and key.begins_with("glow") and lo > 0.1 and hi < 2.2 * lo:
		var r := minf(sz.x, sz.z) * 0.5
		s.cyl(key, c - Vector3(0, sz.y * 0.5, 0), c + Vector3(0, sz.y * 0.5, 0), r, r * 0.68, 14, 2)
		s.cyl("dark", c + Vector3(0, sz.y * 0.5, 0), c + Vector3(0, sz.y * 0.5 + 0.012, 0), r * 0.7, r * 0.66, 14, 1)
		return
	# A screen: sunk into a bezel within the same outline.
	if key == "screen" and lo < 0.08:
		var bar := clampf(minf(sz.x, sz.y) * 0.07, 0.012, 0.04)
		var thin_ax := 2 if sz.z == lo else (0 if sz.x == lo else 1)
		if thin_ax == 2:
			s.frame("dark", c, sz.x, sz.y, bar, sz.z, 0.004)
			s.cbox("screen", c, Vector3(sz.x - bar * 2.0, sz.y - bar * 2.0, sz.z * 0.6), 0.0)
			return
		if thin_ax == 0:
			s.cbox("dark", c, sz, 0.004)
			s.cbox("screen", c, Vector3(sz.x + 0.004, sz.y - bar * 2.0, sz.z - bar * 2.0), 0.0)
			return
	if key.begins_with("poster") or key.begins_with("word"):
		s.cbox(key, c, sz, 0.0)
		return
	var soft := key.begins_with("fabric") or key == "sheet"
	if soft:
		var bev := clampf(lo * 0.4, 0.008, 0.07)
		s.cbox(key, c, sz, bev, true)
		return
	if lo < 0.015:
		s.cbox(key, c, sz, 0.0)
		return
	s.cbox(key, c, sz, clampf(lo * 0.16, 0.003, 0.022))


## Detail a piece's boxes do not carry: books on shelves, handles, seams, a kettle's spout. Returns the indices
## of parts it drew itself (the rules then leave them out). Nothing here reaches past the piece's own outline.
static func _extras(s, item: Dictionary) -> Dictionary:
	var id := str(item["id"])
	var parts: Array = item["parts"]
	var skip := {}
	var w := float(item["w"])
	var d := float(item["d"])
	var cat := str(item["cat"])
	match id:
		"bookcase", "shelf_open":
			# Rows of books in place of the placeholder blocks.
			for i in parts.size():
				var p: Array = parts[i]
				if str(p[6]) == "fabric_wine" or str(p[6]) == "cabinet":
					skip[i] = true
			for p in parts:
				if str(p[6]) == "wood" and float(p[4]) < 0.06:
					_book_row(s, Vector3(p[0], float(p[1]) + float(p[4]) * 0.5, p[2]), float(p[3]) - 0.12, float(p[5]) * 0.8, float(p[1]))
		"sofa_deep", "sofa_armless", "loveseat":
			# Back cushions over the frame, piping under the seats.
			var n := 3 if id == "sofa_deep" else 2
			var span := w * 0.78
			for k in n:
				var x := -span * 0.5 + span * (float(k) + 0.5) / float(n)
				s.cbox(str(parts[0][6]), Vector3(x, 0.6, -d * 0.24), Vector3(span / float(n) - 0.04, 0.34, 0.16), 0.06, true)
			s.cbox("dark", Vector3(0, 0.085, 0.04), Vector3(w - 0.14, 0.03, d - 0.2), 0.008)
	if cat == "storage" or cat == "kitchen" or id == "filing" or id == "wardrobe":
		_handles(s, item)
	return skip


static func _book_row(s, at: Vector3, span: float, depth: float, salt: float) -> void:
	var x := -span * 0.5
	var keys := ["fabric_wine", "fabric_ink", "fabric_teal", "fabric_sand", "cabinet", "fabric_olive", "sheet"]
	var k := absi(hash(roundi(salt * 1000.0)))
	var gap_at := float(k % 5) * 0.12
	while x < span * 0.5 - 0.03:
		k = absi(hash(k + 17))
		var t := 0.018 + float(k % 30) / 1000.0
		var hgt := 0.15 + float((k / 30) % 9) / 100.0
		if x > -span * 0.5 + gap_at and x < -span * 0.5 + gap_at + 0.18:
			x += 0.2
			continue
		if x + t > span * 0.5:
			break
		var lean := 0.0
		s.cbox(keys[k % keys.size()], Vector3(at.x + x + t * 0.5, at.y + hgt * 0.5, at.z), Vector3(t, hgt, depth * (0.75 + float(k % 4) * 0.06)), 0.003)
		x += t + 0.002 + lean


## Pulls on the front (+z) of a storage or kitchen piece's main body.
static func _handles(s, item: Dictionary) -> void:
	var parts: Array = item["parts"]
	if parts.is_empty():
		return
	var body: Array = parts[0]
	var best := 0.0
	for p in parts:
		var vol := float(p[3]) * float(p[4]) * float(p[5])
		if vol > best and not str(p[6]).begins_with("glow"):
			best = vol
			body = p
	var bw := float(body[3])
	var bh := float(body[4])
	var front := float(body[2]) + float(body[5]) * 0.5
	var limit := float(item["d"]) * 0.5
	if bh < 0.25 or bw < 0.25 or front + 0.03 > limit + 0.001 or str(item["place"]) == "surface":
		return
	var z := front + 0.015
	var y := float(body[1]) + bh * 0.25 if bh > 1.0 else float(body[1]) + bh * 0.3
	if bw > 0.7:
		for side: float in [-1.0, 1.0]:
			s.cyl("metal", Vector3(float(body[0]) + side * 0.06, y - 0.07, z), Vector3(float(body[0]) + side * 0.06, y + 0.07, z), 0.008, 0.008, 6)
	else:
		s.cyl("metal", Vector3(float(body[0]) - 0.07, y, z), Vector3(float(body[0]) + 0.07, y, z), 0.008, 0.008, 6)
