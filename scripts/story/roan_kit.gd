extends RefCounted
## A small mesh kit for roan.gd (Roan Shale's boat at Kiln East Quay): triangles collected per material key in a
## SurfaceTool, flat normals, UVs laid planar in metres (one tile = `tile[key]` m), and the shapes the boat is made
## of: chamfered boxes, prisms between two points (posts, pipes, ropes), rings (tyres, wheels). Everything added goes
## through `xf` (the frame of the node the meshes will hang under). No random numbers.

var sts := {}        # key -> SurfaceTool
var tile := {}       # key -> metres per texture tile (default 1)
var xf := Transform3D.IDENTITY
var tris := 0


func _st(key: String) -> SurfaceTool:
	if not sts.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[key] = s
	return sts[key]


## One triangle. `out` is roughly the way the face looks (it is turned to face it); `uvp` are the points the planar
## UVs are taken from (default the corners themselves).
func tri(key: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3, uvp := []) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	var ua: Vector3 = a if uvp.is_empty() else uvp[0]
	var ub: Vector3 = b if uvp.is_empty() else uvp[1]
	var uc: Vector3 = c if uvp.is_empty() else uvp[2]
	# Godot's front faces wind clockwise seen from outside: (b - a) x (c - a) must point inward.
	if n.dot(out) > 0.0:
		var t := b
		b = c
		c = t
		var tu := ub
		ub = uc
		uc = tu
	else:
		n = -n
	n = n.normalized()
	var s := _st(key)
	var k := float(tile.get(key, 1.0))
	var ax := absf(n.x)
	var ay := absf(n.y)
	var az := absf(n.z)
	var wn := (xf.basis * n).normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		var p: Vector3 = v[1]
		var uv: Vector2
		if ay >= ax and ay >= az:
			uv = Vector2(p.x, p.z)
		elif ax >= az:
			uv = Vector2(p.z, -p.y)
		else:
			uv = Vector2(p.x, -p.y)
		s.set_normal(wn)
		s.set_uv(uv / k)
		s.add_vertex(xf * (v[0] as Vector3))
	tris += 1


func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, uvp := []) -> void:
	if uvp.is_empty():
		tri(key, a, b, c, out)
		tri(key, a, c, d, out)
	else:
		tri(key, a, b, c, out, [uvp[0], uvp[1], uvp[2]])
		tri(key, a, c, d, out, [uvp[0], uvp[2], uvp[3]])


## A box (centre, full size, turned by `basis`), its twelve edges chamfered by `bevel` (0: a plain box). `skip` lists
## faces left out by their outward local axis ("+y", "-x", ...).
func box(key: String, c: Vector3, size: Vector3, basis := Basis.IDENTITY, bevel := 0.0, skip := []) -> void:
	var h := size / 2.0
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var P := func(sx: float, sy: float, sz: float, ax: int) -> Array:
		var l := Vector3(sx * (h.x - (0.0 if ax == 0 else b)), sy * (h.y - (0.0 if ax == 1 else b)), sz * (h.z - (0.0 if ax == 2 else b)))
		return [c + basis * l, l]
	var faces := [[0, "x"], [1, "y"], [2, "z"]]
	for f in faces:
		var ax: int = f[0]
		for sg in [-1.0, 1.0]:
			if skip.has(("+" if sg > 0.0 else "-") + str(f[1])):
				continue
			var pts := []
			var uvs := []
			for corner in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var s := [0.0, 0.0, 0.0]
				s[ax] = sg
				s[(ax + 1) % 3] = corner[0]
				s[(ax + 2) % 3] = corner[1]
				var r: Array = P.call(s[0], s[1], s[2], ax)
				pts.append(r[0])
				uvs.append(r[1])
			var o := Vector3.ZERO
			o[ax] = sg
			quad(key, pts[0], pts[1], pts[2], pts[3], basis * o, uvs)
	if b <= 0.0:
		return
	# Edge strips: between the faces of axes i and j, along axis k.
	for i in 3:
		for j in range(i + 1, 3):
			var k := 3 - i - j
			for si in [-1.0, 1.0]:
				for sj in [-1.0, 1.0]:
					var pts := []
					var uvs := []
					for sk in [-1.0, 1.0]:
						for which in [i, j]:
							var s := [0.0, 0.0, 0.0]
							s[i] = si
							s[j] = sj
							s[k] = sk
							var r: Array = P.call(s[0], s[1], s[2], which)
							pts.append(r[0])
							uvs.append(r[1])
					var o := Vector3.ZERO
					o[i] = si
					o[j] = sj
					quad(key, pts[0], pts[1], pts[3], pts[2], basis * o, [uvs[0], uvs[1], uvs[3], uvs[2]])
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a: Array = P.call(sx, sy, sz, 0)
				var bb: Array = P.call(sx, sy, sz, 1)
				var cc: Array = P.call(sx, sy, sz, 2)
				tri(key, a[0], bb[0], cc[0], basis * Vector3(sx, sy, sz), [a[1], bb[1], cc[1]])


## A prism from a to b (radius r at a, r2 at b; r2 < 0: the same), `sides` faces, end caps if `caps`.
func cyl(key: String, a: Vector3, b: Vector3, r: float, sides := 8, caps := true, r2 := -1.0) -> void:
	if r2 < 0.0:
		r2 = r
	var ax := b - a
	var ln := ax.length()
	if ln < 1e-5:
		return
	var d := ax / ln
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(d).normalized()
	var ring_a := []
	var ring_b := []
	for i in sides:
		var t := TAU * float(i) / float(sides)
		var o := side * cos(t) + up * sin(t)
		ring_a.append(a + o * r)
		ring_b.append(b + o * r2)
	for i in sides:
		var j := (i + 1) % sides
		var t0 := TAU * float(i) / float(sides)
		var t1 := TAU * float(j) / float(sides)
		var o := side * cos((t0 + t1) / 2.0) + up * sin((t0 + t1) / 2.0)
		var circ := TAU * r
		var u0 := circ * float(i) / float(sides)
		var u1 := circ * float(i + 1) / float(sides)
		quad(key, ring_a[i], ring_a[j], ring_b[j], ring_b[i], o,
			[Vector3(u0, 0, 0), Vector3(u1, 0, 0), Vector3(u1, -ln, 0), Vector3(u0, -ln, 0)])
	if caps:
		for i in range(1, sides - 1):
			tri(key, ring_a[0], ring_a[i], ring_a[i + 1], -d)
			if r2 > 0.0:
				tri(key, ring_b[0], ring_b[i], ring_b[i + 1], d)


## A ring (tyre, wheel rim) round `axis` through `c`: outer radius ro, inner ri, `width` along the axis.
func ring(key: String, c: Vector3, axis: Vector3, ro: float, ri: float, width: float, sides := 12) -> void:
	var d := axis.normalized()
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(d).normalized()
	var hw := d * width / 2.0
	var rm := (ro + ri) / 2.0
	for i in sides:
		var t0 := TAU * float(i) / float(sides)
		var t1 := TAU * float(i + 1) / float(sides)
		var o0 := side * cos(t0) + up * sin(t0)
		var o1 := side * cos(t1) + up * sin(t1)
		var om := (o0 + o1).normalized()
		# Outer tread with rounded shoulders: three bands.
		var sh := width * 0.18
		var a0 := c + o0 * (ro - sh) - hw
		var a1 := c + o1 * (ro - sh) - hw
		var b0 := c + o0 * ro - hw * 0.6
		var b1 := c + o1 * ro - hw * 0.6
		var e0 := c + o0 * ro + hw * 0.6
		var e1 := c + o1 * ro + hw * 0.6
		var f0 := c + o0 * (ro - sh) + hw
		var f1 := c + o1 * (ro - sh) + hw
		quad(key, a0, a1, b1, b0, om - d)
		quad(key, b0, b1, e1, e0, om)
		quad(key, e0, e1, f1, f0, om + d)
		# Side walls and the inside.
		quad(key, c + o0 * ri - hw, c + o1 * ri - hw, a1, a0, -d)
		quad(key, c + o0 * ri + hw, c + o1 * ri + hw, f1, f0, d)
		quad(key, c + o0 * ri - hw, c + o1 * ri - hw, c + o1 * ri + hw, c + o0 * ri + hw, -om)
	var _u := rm


## A rope (or cable) hanging from a to b with `sag` metres of droop at its middle, `n` segments.
func rope(key: String, a: Vector3, b: Vector3, sag: float, r := 0.022, n := 8, sides := 5) -> void:
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := a.lerp(b, t) - Vector3(0.0, sag * 4.0 * t * (1.0 - t), 0.0)
		cyl(key, prev, p, r, sides, false)
		prev = p


## Commits every batch as a MeshInstance3D under `parent` with the materials in `mats` (key -> material).
func commit(parent: Node3D, mats: Dictionary, range_end := 0.0, name := "") -> Array:
	var out: Array = []
	for key: String in sts:
		var mi := MeshInstance3D.new()
		mi.mesh = (sts[key] as SurfaceTool).commit()
		mi.material_override = mats[key]
		mi.name = "%s_%s" % [name, key] if name != "" else key
		if range_end > 0.0:
			mi.visibility_range_end = range_end
			mi.visibility_range_end_margin = 10.0
		parent.add_child(mi)
		out.append(mi)
	sts.clear()
	return out
