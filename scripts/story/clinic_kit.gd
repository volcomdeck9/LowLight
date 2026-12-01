extends RefCounted
## Geometry kit for the clinic (story/clinic.gd): triangles collected per material key in the site's local frame
## (x along the street face, y up, z into the building), then one MeshInstance3D per key. Shapes with real
## silhouettes for props: chamfered boxes (`cbox`), lathed solids (`lathe`: stools, lamps, bottles, drums, the
## tank), rods between two points (`rod`), flat panels mapped onto an atlas cell (`panel`). Big faces are cut into
## cells of at most `cell` metres so the per-vertex lights have vertices to land on. No random numbers.

var st := {}        # key -> SurfaceTool
var tris := 0


func _s(key: String) -> SurfaceTool:
	if not st.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[key] = s
	return st[key]


## One triangle facing `facing` (the winding is fixed to suit it, as kiln.gd `tri` does).
func tri(key: String, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	if facing == Vector3.ZERO:
		facing = -n
	if n.dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var u := ub
		ub = uc
		uc = u
	var s := _s(key)
	var nn := facing.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		s.set_normal(nn)
		s.set_uv(v[1])
		s.add_vertex(v[0])
	tris += 1


func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2,
		ud: Vector2, facing: Vector3) -> void:
	tri(key, a, b, c, ua, ub, uc, facing)
	tri(key, a, c, d, ua, uc, ud, facing)


## A box: centre, size, axes (columns: its x, y, z). `tile` metres per texture repeat (world-mapped on the local
## frame: sides by height so rows line up with the floor); 0 stretches the texture over each face. `skip` lists faces
## to leave out as "+x", "-x", "+y", "-y", "+z", "-z". `cell` cuts big faces.
func box(key: String, c: Vector3, size: Vector3, tile := 1.0, skip := [], axes := Basis.IDENTITY, cell := 1.0,
		top := "") -> void:
	for a in 3:
		for sg in [-1.0, 1.0]:
			var nm: String = ("+" if sg > 0.0 else "-") + ["x", "y", "z"][a]
			if nm in skip:
				continue
			var n: Vector3 = axes[a] * sg
			var ua := 2 if a == 0 else 0
			var va := 2 if a == 1 else 1
			var lu: float = size[ua]
			var lv: float = size[va]
			var nu := clampi(ceili(lu / cell), 1, 40)
			var nv := clampi(ceili(lv / cell), 1, 40)
			var face: Vector3 = c + n * size[a] / 2.0
			var k := top if (a == 1 and sg > 0.0 and top != "") else key
			for i in nu:
				for j in nv:
					var q: Array[Vector3] = []
					var uv: Array[Vector2] = []
					for cc in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var fu := float(cc[0]) / float(nu)
						var fv := float(cc[1]) / float(nv)
						var p: Vector3 = face + axes[ua] * (fu - 0.5) * lu + axes[va] * (fv - 0.5) * lv
						q.append(p)
						if tile <= 0.0:
							uv.append(Vector2(fu if sg > 0.0 or a == 1 else 1.0 - fu, 1.0 - fv))
						elif a == 1:
							uv.append(Vector2(p.x / tile, p.z / tile))
						else:
							var h := Vector3(axes[ua].x, 0.0, axes[ua].z)
							uv.append(Vector2(p.dot(h) / tile * (1.0 if a == 2 else -1.0) * sg, -p.y / tile))
					quad(k, q[0], q[1], q[2], q[3], uv[0], uv[1], uv[2], uv[3], n)


## A box with every edge chamfered by `b`: 6 faces, 12 bevels, 8 corner triangles. Reads as a made thing.
func cbox(key: String, c: Vector3, size: Vector3, b := 0.02, axes := Basis.IDENTITY, tile := 0.5) -> void:
	var h := size / 2.0
	b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.9)
	var P := func(sx: float, sy: float, sz: float, which: int) -> Vector3:
		var l := Vector3(sx * (h.x - b), sy * (h.y - b), sz * (h.z - b))
		l[which] = [sx, sy, sz][which] * h[which]
		return c + axes * l
	var uvp := func(p: Vector3, n: Vector3) -> Vector2:
		var l: Vector3 = axes.inverse() * (p - c)
		var an := (axes.inverse() * n).abs()
		if tile <= 0.0:
			if an.x > an.y and an.x > an.z:
				return Vector2(0.5 + l.z / size.z, 0.5 - l.y / size.y)
			if an.y > an.z:
				return Vector2(0.5 + l.x / size.x, 0.5 + l.z / size.z)
			return Vector2(0.5 + l.x / size.x, 0.5 - l.y / size.y)
		if an.x > an.y and an.x > an.z:
			return Vector2(l.z / tile, -l.y / tile)
		if an.y > an.z:
			return Vector2(l.x / tile, l.z / tile)
		return Vector2(l.x / tile, -l.y / tile)
	# Main faces.
	for a in 3:
		for sg in [-1.0, 1.0]:
			var n: Vector3 = axes[a] * sg
			var o1 := (a + 1) % 3
			var o2 := (a + 2) % 3
			var q: Array[Vector3] = []
			for cc in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var s := Vector3.ZERO
				s[a] = sg
				s[o1] = cc[0]
				s[o2] = cc[1]
				q.append(P.call(s.x, s.y, s.z, a))
			quad(key, q[0], q[1], q[2], q[3], uvp.call(q[0], n), uvp.call(q[1], n), uvp.call(q[2], n), uvp.call(q[3], n), n)
	# Bevels along the 12 edges.
	for a in 3:     # the edge runs along axis a
		var o1 := (a + 1) % 3
		var o2 := (a + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var s_lo := Vector3.ZERO
				s_lo[a] = -1.0
				s_lo[o1] = s1
				s_lo[o2] = s2
				var s_hi := s_lo
				s_hi[a] = 1.0
				var p1: Vector3 = P.call(s_lo.x, s_lo.y, s_lo.z, o1)
				var p2: Vector3 = P.call(s_hi.x, s_hi.y, s_hi.z, o1)
				var p3: Vector3 = P.call(s_hi.x, s_hi.y, s_hi.z, o2)
				var p4: Vector3 = P.call(s_lo.x, s_lo.y, s_lo.z, o2)
				var nl := Vector3.ZERO
				nl[o1] = s1
				nl[o2] = s2
				var n: Vector3 = (axes * nl).normalized()
				quad(key, p1, p2, p3, p4, uvp.call(p1, n), uvp.call(p2, n), uvp.call(p3, n), uvp.call(p4, n), n)
	# Corners.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a: Vector3 = P.call(sx, sy, sz, 0)
				var bb: Vector3 = P.call(sx, sy, sz, 1)
				var cc: Vector3 = P.call(sx, sy, sz, 2)
				var n: Vector3 = (axes * Vector3(sx, sy, sz)).normalized()
				tri(key, a, bb, cc, uvp.call(a, n), uvp.call(bb, n), uvp.call(cc, n), n)


## A solid of revolution about the axes' y: `prof` is [Vector2(radius, height)] from the bottom up. A radius of 0 at
## an end closes it to a point; `cap0` / `cap1` close the ends flat. `v_tile` > 0 maps v by height.
func lathe(key: String, base: Vector3, prof: Array, sides := 10, axes := Basis.IDENTITY, cap0 := true, cap1 := true,
		smooth := true, u_rep := 1.0) -> void:
	var ring := func(i: int, k: int) -> Vector3:
		var p: Vector2 = prof[i]
		var a := TAU * float(k) / float(sides)
		return base + axes * Vector3(cos(a) * p.x, p.y, sin(a) * p.x)
	var total := 0.0
	for i in range(1, prof.size()):
		total += (prof[i] - prof[i - 1]).length()
	var run := 0.0
	for i in range(prof.size() - 1):
		var seg: float = (prof[i + 1] - prof[i]).length()
		var v0 := run / maxf(total, 0.001)
		var v1 := (run + seg) / maxf(total, 0.001)
		run += seg
		for k in sides:
			var a0: Vector3 = ring.call(i, k)
			var a1: Vector3 = ring.call(i, k + 1)
			var b0: Vector3 = ring.call(i + 1, k)
			var b1: Vector3 = ring.call(i + 1, k + 1)
			var am := TAU * (float(k) + 0.5) / float(sides)
			var dr: Vector2 = prof[i + 1] - prof[i]
			var nl := Vector3(cos(am) * dr.y, -dr.x, sin(am) * dr.y).normalized()
			var n: Vector3 = axes * nl
			var u0 := float(k) / float(sides) * u_rep
			var u1 := float(k + 1) / float(sides) * u_rep
			quad(key, a0, a1, b1, b0, Vector2(u0, 1.0 - v0), Vector2(u1, 1.0 - v0), Vector2(u1, 1.0 - v1),
				Vector2(u0, 1.0 - v1), n)
	for e in [0, prof.size() - 1]:
		var p: Vector2 = prof[e]
		if p.x <= 0.0001 or (e == 0 and not cap0) or (e != 0 and not cap1):
			continue
		var cen: Vector3 = base + axes * Vector3(0.0, p.y, 0.0)
		var n: Vector3 = axes * (Vector3.DOWN if e == 0 else Vector3.UP)
		for k in sides:
			var a := TAU * float(k) / float(sides)
			var a2 := TAU * float(k + 1) / float(sides)
			tri(key, cen, ring.call(e, k), ring.call(e, k + 1), Vector2(0.5, 0.5),
				Vector2(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5), Vector2(0.5 + cos(a2) * 0.5, 0.5 + sin(a2) * 0.5), n)


## A round bar from a to b.
func rod(key: String, a: Vector3, b: Vector3, r: float, sides := 6, caps := false) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var y := d / length
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	lathe(key, a, [Vector2(r, 0.0), Vector2(r, length)], sides, Basis(x, y, z), caps, caps)


## A flat rectangle facing `n` (unit), `right` along its width; UVs from `uv` (an atlas cell, Rect2 in 0..1).
func panel(key: String, c: Vector3, n: Vector3, right: Vector3, wd: float, ht: float, uv := Rect2(0, 0, 1, 1)) -> void:
	var up := n.cross(right).normalized() * -1.0
	if up.y < 0.0 and absf(n.y) < 0.9:
		up = -up
	var r := right.normalized() * wd / 2.0
	var u := up * ht / 2.0
	var a := c - r - u
	var b := c + r - u
	var cc := c + r + u
	var d := c - r + u
	quad(key, a, b, cc, d, Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y), uv.position, n)


## Builds one MeshInstance3D per key under `parent` with `mats[key]` (keys without a material are dropped).
func commit(parent: Node3D, mats: Dictionary, prefix := "") -> Array:
	var out: Array = []
	for key in st:
		if not mats.has(key):
			push_warning("clinic kit: no material for " + str(key))
			continue
		var mesh: ArrayMesh = (st[key] as SurfaceTool).commit()
		var mi := MeshInstance3D.new()
		mi.name = prefix + str(key).replace(":", "_")
		mi.mesh = mesh
		mi.material_override = mats[key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		out.append(mi)
	st = {}
	return out
