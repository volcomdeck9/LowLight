extends RefCounted
## Scenery traffic's meshes (detail pass round 2, 1 Dec 2026; they were two boxes each): a low-poly saloon and a
## box lorry of about 400-600 triangles, shaped like boulevards.gd's parked cars (a swept body section, a raked
## glasshouse, eight-sided wheels with hubs, mirrors) so they read as vehicles at highway distance. Vertex colours:
## white takes the instance's paint (traffic.gd multiplies them), greys and the dark glass stay near their own
## tone. Front is +Z, the ground y = 0. No random numbers.

const GLASS := Color(0.16, 0.18, 0.22)
const TRIM := Color(0.28, 0.28, 0.29)
const TYRE := Color(0.06, 0.06, 0.06)
const HUB := Color(0.42, 0.42, 0.44)
const PAINT := Color(1, 1, 1)

var st := SurfaceTool.new()
var tris := 0


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


## One flat triangle, facing away from `inside`.
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	# Godot's front faces wind clockwise seen from outside (island._box's rule): the cross product points in.
	if n.dot((a + b + c) / 3.0 - inside) > 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = -n.normalized()
	for p in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2(p.x + p.z, p.y))
		st.add_vertex(p)
	tris += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, inside: Vector3) -> void:
	tri(a, b, c, col, inside)
	tri(a, c, d, col, inside)


## A box (12 triangles).
func box(c: Vector3, s: Vector3, col: Color) -> void:
	var h := s / 2.0
	var p := func(x: float, y: float, z: float) -> Vector3: return c + Vector3(x * h.x, y * h.y, z * h.z)
	for f in [[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
			[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		for sgn in [-1.0, 1.0]:
			var o: Vector3 = n * sgn
			var q := func(a: float, b: float) -> Vector3: return p.call(o.x + u.x * a + v.x * b, o.y + u.y * a + v.y * b, o.z + u.z * a + v.z * b)
			quad(q.call(-1, -1), q.call(1, -1), q.call(1, 1), q.call(-1, 1), col, c)


## Rings of points (each a closed loop, all the same size) joined into a skin, the ends capped. `cols[j]` colours
## the band from point j to j + 1.
func loft(rings: Array, cols: Array, cap_col: Color, centre: Vector3) -> void:
	var n: int = rings[0].size()
	for i in rings.size() - 1:
		var axis := centre
		axis.z = ((rings[i][0] as Vector3).z + (rings[i + 1][0] as Vector3).z) / 2.0
		for j in n:
			quad(rings[i][j], rings[i][(j + 1) % n], rings[i + 1][(j + 1) % n], rings[i + 1][j], cols[j], axis)
	for e in [0, rings.size() - 1]:
		var ring: Array = rings[e]
		var mid := Vector3.ZERO
		for p in ring:
			mid += p
		mid /= float(n)
		var behind := mid - Vector3(0, 0, 1.0 if e > 0 else -1.0)
		for j in n:
			tri(mid, ring[j], ring[(j + 1) % n], cap_col, behind)


## An eight-sided wheel of radius r and width w at `c`, its hub on the outer face (`out` is +1 or -1 along x).
func wheel(c: Vector3, r: float, w: float, out: float) -> void:
	var o := c + Vector3(out * w / 2.0, 0, 0)
	var i := c - Vector3(out * w / 2.0, 0, 0)
	for k in 8:
		var a0 := TAU * (float(k) + 0.5) / 8.0
		var a1 := TAU * (float(k) + 1.5) / 8.0
		var d0 := Vector3(0, sin(a0), cos(a0)) * r
		var d1 := Vector3(0, sin(a1), cos(a1)) * r
		quad(o + d0, o + d1, i + d1, i + d0, TYRE, c)
		tri(o, o + d0, o + d1, TYRE, c)
		tri(o + Vector3(out * 0.02, 0, 0), o + d0 * 0.6 + Vector3(out * 0.02, 0, 0), o + d1 * 0.6 + Vector3(out * 0.02, 0, 0), HUB, c)


func mesh() -> ArrayMesh:
	return st.commit()


## The saloon: 4.4 x 1.9 x 1.35 (traffic.gd KINDS[0]).
func car(L: float, W: float, H: float) -> ArrayMesh:
	var m = self
	var hw := W / 2.0
	var sill := 0.24
	var belt := 0.8
	# Body section (one side bottom to top, then mirrored): sill, flank, shoulder, deck edge.
	var side := [[hw - 0.1, sill], [hw, 0.42], [hw - 0.01, 0.68], [hw - 0.12, belt]]
	# Stations tail to nose: z, half-width shrink, deck drop.
	var stations := [[-L / 2.0, 0.14, 0.1], [-L / 2.0 + 0.18, 0.04, 0.03], [-L / 2.0 + 0.9, 0.0, 0.0], [0.0, 0.0, 0.0],
		[L / 2.0 - 1.0, 0.0, 0.02], [L / 2.0 - 0.3, 0.05, 0.06], [L / 2.0, 0.16, 0.12]]
	var rings: Array = []
	for s in stations:
		var ring: Array = []
		for k in side.size():
			var q: Array = side[k]
			ring.append(Vector3(-(float(q[0]) - float(s[1])), float(q[1]) - (float(s[2]) if k >= 2 else 0.0), float(s[0])))
		for k in range(side.size() - 1, -1, -1):
			var q: Array = side[k]
			ring.append(Vector3(float(q[0]) - float(s[1]), float(q[1]) - (float(s[2]) if k >= 2 else 0.0), float(s[0])))
		rings.append(ring)
	var c := Vector3(0, 0.5, 0)
	# Bands: lower (dark trim) sill to flank, then paint; the deck between the deck edges; the floor.
	var cols := [TRIM, PAINT, PAINT, PAINT, PAINT, PAINT, TRIM, TRIM]
	m.loft(rings, cols, TRIM, c)
	# Glasshouse: windscreen, roof, rear glass and side glass with a body-colour roof.
	var g0 := -L / 2.0 + 0.75
	var g1 := L / 2.0 - 1.35
	var r0 := g0 + 0.55
	var r1 := g1 - 0.75
	var bi := hw - 0.18
	var ri := hw - 0.34
	var fl := Vector3(-bi, belt, g1)
	var fr := Vector3(bi, belt, g1)
	var bl := Vector3(-bi, belt, g0)
	var br := Vector3(bi, belt, g0)
	var tfl := Vector3(-ri, H, r1)
	var tfr := Vector3(ri, H, r1)
	var tbl := Vector3(-ri, H, r0)
	var tbr := Vector3(ri, H, r0)
	var gc := Vector3(0, belt, (g0 + g1) / 2.0)
	m.quad(fl, fr, tfr, tfl, GLASS, gc)
	m.quad(bl, br, tbr, tbl, GLASS, gc)
	m.quad(tbl, tbr, tfr, tfl, PAINT, gc)
	for e in [-1.0, 1.0]:
		var b0 := Vector3(e * bi, belt, g0)
		var b1 := Vector3(e * bi, belt, g1)
		var t0 := Vector3(e * ri, H, r0)
		var t1 := Vector3(e * ri, H, r1)
		# A B-pillar in paint splits the side glass in two.
		var mb := b0.lerp(b1, 0.52)
		var mt := t0.lerp(t1, 0.52)
		var p := Vector3(0, 0, 0.09)
		m.quad(b0, mb - p, mt - p, t0, GLASS, gc)
		m.quad(mb + p, b1, t1, mt + p, GLASS, gc)
		m.quad(mb - p, mb + p, mt + p, mt - p, TRIM, gc)
		# Door mirror.
		m.box(Vector3(e * (hw + 0.06), belt + 0.08, g1 - 0.05), Vector3(0.12, 0.12, 0.2), PAINT)
	# Grille and plate.
	m.quad(Vector3(-0.55, 0.36, L / 2.0 + 0.005), Vector3(0.55, 0.36, L / 2.0 + 0.005), Vector3(0.55, 0.5, L / 2.0 + 0.005),
		Vector3(-0.55, 0.5, L / 2.0 + 0.005), TRIM, Vector3.ZERO)
	m.quad(Vector3(-0.25, 0.3, -L / 2.0 - 0.005), Vector3(0.25, 0.3, -L / 2.0 - 0.005), Vector3(0.25, 0.42, -L / 2.0 - 0.005),
		Vector3(-0.25, 0.42, -L / 2.0 - 0.005), HUB, Vector3.ZERO)
	for z in [L / 2.0 - 0.85, -L / 2.0 + 0.85]:
		for e in [-1.0, 1.0]:
			m.wheel(Vector3(e * (hw - 0.14), 0.32, z), 0.32, 0.22, e)
	return m.mesh()


## The lorry: 10.1 x 2.5 x 3.0 (traffic.gd KINDS[1]); cab at +Z.
func lorry(L: float, W: float, H: float) -> ArrayMesh:
	var m = self
	var hw := W / 2.0
	var front := L / 2.0
	# Cab: a chamfered box section lofted over three stations, the face inset a little.
	var cab_back := front - 2.4
	var cab_side := [[hw - 0.12, 0.55], [hw - 0.05, 0.75], [hw - 0.05, 2.2], [hw - 0.25, 2.55]]
	var rings: Array = []
	for s in [[cab_back, 0.0, 0.0], [front - 0.15, 0.0, 0.0], [front, 0.08, 0.15]]:
		var ring: Array = []
		for k in cab_side.size():
			var q: Array = cab_side[k]
			ring.append(Vector3(-(float(q[0]) - float(s[1])), float(q[1]) - (float(s[2]) if k >= 2 else 0.0), float(s[0])))
		for k in range(cab_side.size() - 1, -1, -1):
			var q: Array = cab_side[k]
			ring.append(Vector3(float(q[0]) - float(s[1]), float(q[1]) - (float(s[2]) if k >= 2 else 0.0), float(s[0])))
		rings.append(ring)
	var cc := Vector3(0, 1.5, front - 1.2)
	m.loft(rings, [TRIM, PAINT, PAINT, PAINT, PAINT, PAINT, TRIM, TRIM], PAINT, cc)
	# Windscreen on the face, side windows, mirrors on arms.
	m.quad(Vector3(-hw + 0.3, 1.4, front + 0.01), Vector3(hw - 0.3, 1.4, front + 0.01), Vector3(hw - 0.3, 2.1, front + 0.01),
		Vector3(-hw + 0.3, 2.1, front + 0.01), GLASS, cc)
	for e in [-1.0, 1.0]:
		var x: float = e * (hw - 0.04)
		m.quad(Vector3(x, 1.45, front - 1.3), Vector3(x, 1.45, front - 0.4), Vector3(x, 2.05, front - 0.4), Vector3(x, 2.05, front - 1.3),
			GLASS, cc)
		m.box(Vector3(e * (hw + 0.12), 1.7, front - 0.2), Vector3(0.06, 0.45, 0.18), TRIM)
		m.box(Vector3(e * (hw + 0.05), 1.95, front - 0.2), Vector3(0.16, 0.04, 0.04), TRIM)
	m.box(Vector3(0, 2.2, front + 0.1), Vector3(W - 0.5, 0.06, 0.24), TRIM)   # visor
	m.box(Vector3(0, 0.45, front + 0.08), Vector3(W - 0.1, 0.3, 0.2), TRIM)   # bumper
	# Chassis rails and a fuel tank.
	m.box(Vector3(0, 0.62, -0.2), Vector3(1.0, 0.25, L - 0.6), TRIM)
	m.box(Vector3(hw - 0.35, 0.62, front - 3.0), Vector3(0.5, 0.5, 1.0), HUB)
	# The box body: ribs every 1.25 m, a darker roof edge, rear doors.
	var b0 := -L / 2.0
	var b1 := cab_back - 0.25
	var bh := H
	var floor_y := 0.95
	var brings: Array = []
	var zs: Array[float] = []
	var z := b0
	while z < b1 - 0.3:
		zs.append(z)
		z += 1.25
	zs.append(b1)
	for zz in zs:
		brings.append([Vector3(-hw, floor_y, zz), Vector3(-hw, bh - 0.12, zz), Vector3(-hw + 0.12, bh, zz), Vector3(hw - 0.12, bh, zz),
			Vector3(hw, bh - 0.12, zz), Vector3(hw, floor_y, zz)])
	m.loft(brings, [PAINT, TRIM, PAINT, TRIM, PAINT, TRIM], PAINT, Vector3(0, 2.0, (b0 + b1) / 2.0))
	var rz := b0 + 1.25
	while rz < b1 - 0.3:
		for e in [-1.0, 1.0]:
			m.box(Vector3(e * (hw + 0.02), (floor_y + bh) / 2.0, rz), Vector3(0.05, bh - floor_y - 0.1, 0.1), TRIM)
		rz += 1.25
	m.quad(Vector3(-0.02, floor_y + 0.1, b0 - 0.01), Vector3(0.02, floor_y + 0.1, b0 - 0.01), Vector3(0.02, bh - 0.1, b0 - 0.01),
		Vector3(-0.02, bh - 0.1, b0 - 0.01), TRIM, Vector3(0, 2, 0))
	m.box(Vector3(0, 0.55, b0 + 0.1), Vector3(W - 0.2, 0.2, 0.15), TRIM)   # under-run bar
	for wz2 in [front - 1.0, b0 + 2.2, b0 + 1.2]:
		for e in [-1.0, 1.0]:
			m.wheel(Vector3(e * (hw - 0.2), 0.48, wz2), 0.48, 0.34, e)
	return m.mesh()


## island.gd's air traffic (detail pass round 2; was a self-lit 0.9 x 0.4 x 2.6 box that read as a glowing slab
## from above): a small dark hover pod, about 2.8 m long, nose to -Z (Basis.looking_at's forward), a canopy and two
## side thrusters. Lamps are a second mesh (`pod_lamps`). Body vertex colours are its own (no instance colour).
func pod() -> ArrayMesh:
	var body := Color(0.24, 0.25, 0.27)
	var dark := Color(0.12, 0.12, 0.13)
	var side := [[0.4, 0.0], [0.55, 0.12], [0.55, 0.3], [0.38, 0.42]]
	var rings: Array = []
	for s in [[1.4, 0.3, 0.12], [1.25, 0.08, 0.03], [0.4, 0.0, 0.0], [-0.6, 0.0, 0.0], [-1.25, 0.12, 0.06], [-1.45, 0.3, 0.14]]:
		var ring: Array = []
		for k in side.size():
			var q: Array = side[k]
			ring.append(Vector3(-(float(q[0]) - float(s[1])), float(q[1]) - (float(s[2]) if k >= 2 else -float(s[2]) * 0.5), float(s[0])))
		for k in range(side.size() - 1, -1, -1):
			var q: Array = side[k]
			ring.append(Vector3(float(q[0]) - float(s[1]), float(q[1]) - (float(s[2]) if k >= 2 else -float(s[2]) * 0.5), float(s[0])))
		rings.append(ring)
	loft(rings, [dark, body, body, body, body, body, dark, dark], dark, Vector3(0, 0.2, 0))
	# Canopy: a low glass hump over the middle.
	var c := Vector3(0, 0.42, -0.3)
	var b := [Vector3(-0.32, 0.42, 0.2), Vector3(0.32, 0.42, 0.2), Vector3(0.3, 0.42, -0.95), Vector3(-0.3, 0.42, -0.95)]
	var t := [Vector3(-0.2, 0.62, 0.0), Vector3(0.2, 0.62, 0.0), Vector3(0.18, 0.6, -0.55), Vector3(-0.18, 0.6, -0.55)]
	for k in 4:
		quad(b[k], b[(k + 1) % 4], t[(k + 1) % 4], t[k], GLASS, c)
	quad(t[0], t[1], t[2], t[3], GLASS, c)
	# Thruster pods either side, let into the flank (detail round 3: they hung 5-10 cm clear of it), on a short strut.
	for e in [-1.0, 1.0]:
		box(Vector3(e * 0.64, 0.18, 0.75), Vector3(0.24, 0.24, 0.8), dark)
		box(Vector3(e * 0.5, 0.2, 0.62), Vector3(0.12, 0.08, 0.4), dark)
	return mesh()


## The pod's lamps: two white heads at the nose, a red bar at the tail, a thin side strip (white: the instance's
## tint shows there and on the heads). Self-lit through the material.
func pod_lamps() -> ArrayMesh:
	# Detail round 3: the heads sat out past the nose's corners and the tail bar was wider than the tail and 4 cm
	# behind it; both now sit on the end faces.
	for e in [-1.0, 1.0]:
		box(Vector3(e * 0.17, 0.19, -1.44), Vector3(0.13, 0.06, 0.03), Color(1, 1, 1))
		box(Vector3(e * 0.56, 0.22, 0.0), Vector3(0.02, 0.03, 1.4), Color(0.6, 0.6, 0.6))
		box(Vector3(e * 0.64, 0.18, 1.16), Vector3(0.16, 0.16, 0.03), Color(1.0, 0.45, 0.2))
	box(Vector3(0, 0.24, 1.405), Vector3(0.36, 0.05, 0.03), Color(1.0, 0.12, 0.08))
	return mesh()
