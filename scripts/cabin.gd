extends RefCounted
## A road car's cabin, seen from the driver's seat (sample, 30 Nov 2026; on the VESPER GT only).
## car.gd calls `build` when a recipe has "cabin" (and a "cockpit" eye): a low-poly 3D interior built
## inside the body, in the car's shell, so it leans and rolls with it. Everything is flat-shaded, made
## from code, with 256 px painted textures and two live screens drawn smooth (cabin_screen.gd).
## The body, glass and roof only draw their outer faces, so from inside they vanish: the cabin brings its
## own door cards, headliner, pillars and rear bulkhead to close the box. The glass stays opaque from
## outside, so none of this shows in the chase view.
## Left-hand drive: the driver sits at +x (the camera looks along +z, so +x is screen left).
## Nothing here draws random numbers, so the city's layout is untouched.

const Screen := preload("res://scripts/cabin_screen.gd")
const TEX := 256

static var _tex := {}


static func build(car, w, spec: Dictionary, mats: Dictionary, glow: Color) -> void:
	var c: Dictionary = spec["cabin"]
	var eye: Vector3 = spec["cockpit"]
	var dx: float = eye.x                          # driver's seat centre line
	var shell: Node3D = car.shell
	var hw: float = c.get("width", 0.84)           # inner half width at the shoulders
	var floor_y: float = c.get("floor", 0.2)
	var sill: float = c.get("sill", 0.66)          # where the glass starts
	var front: float = c.get("front", 1.02)        # windscreen base, z
	var rear: float = c.get("rear", -1.02)         # bulkhead behind the seats, z
	var roof: float = c.get("roof", 1.04)

	var parts := {
		"leather": [_tex_mat(w, "leather"), SurfaceTool.new()],
		"panel": [_tex_mat(w, "panel"), SurfaceTool.new()],
		"suede": [_tex_mat(w, "suede"), SurfaceTool.new()],
		"metal": [_tex_mat(w, "metal"), SurfaceTool.new()],
		"glow": [w.mat(_flat("glow", glow), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
		"amber": [w.mat(_flat("amber", Color(1.0, 0.68, 0.2)), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
	}
	for k in parts:
		parts[k][1].begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[k][0].set_shader_parameter("ambient", Vector3(0.42, 0.40, 0.50))
	var L: SurfaceTool = parts["leather"][1]
	var P: SurfaceTool = parts["panel"][1]
	var S: SurfaceTool = parts["suede"][1]
	var M: SurfaceTool = parts["metal"][1]
	var G: SurfaceTool = parts["glow"][1]
	var A: SurfaceTool = parts["amber"][1]

	# Dash: a wedge across the car, suede on top (no glare in the glass), panel on its face.
	var top_back := Vector2(front - 0.52, sill + 0.05)
	_extrude(S, [Vector2(front, sill - 0.01), top_back, Vector2(top_back.x - 0.06, sill), Vector2(front, sill)], -hw, hw)
	_extrude(P, [Vector2(top_back.x - 0.06, sill), Vector2(top_back.x - 0.03, floor_y + 0.22),
		Vector2(front, floor_y + 0.22), Vector2(front, sill)], -hw, hw)
	# The binnacle: a low hood over the driver's cluster, kept under the windscreen's sightline.
	var hood_z := top_back.x - 0.1
	_extrude(S, [Vector2(hood_z + 0.22, sill + 0.05), Vector2(hood_z, sill + 0.085), Vector2(hood_z - 0.04, sill + 0.075),
		Vector2(hood_z - 0.02, sill + 0.03)], dx - 0.24, dx + 0.24)
	# Centre stack: a raked slab running down into the tunnel, with a screen.
	_obox(P, _xf(Vector3(0.0, floor_y + 0.28, top_back.x - 0.12), Vector3(0.42, 0.0, 0.0)), Vector3(0.26, 0.42, 0.14))
	# Tunnel and console between the seats, a gear lever with a lit knob.
	_obox(P, _xf(Vector3(0.0, floor_y + 0.1, (top_back.x + rear) / 2.0)), Vector3(0.24, 0.22, top_back.x - rear))
	_obox(S, _xf(Vector3(0.0, floor_y + 0.225, -0.55)), Vector3(0.22, 0.03, 0.62))             # armrest pad
	_obox(M, _xf(Vector3(0.0, floor_y + 0.31, -0.02), Vector3(-0.25, 0.0, 0.0)), Vector3(0.016, 0.16, 0.016))
	_obox(P, _xf(Vector3(0.0, floor_y + 0.395, 0.0)), Vector3(0.04, 0.035, 0.05))
	_obox(A, _xf(Vector3(0.0, floor_y + 0.414, 0.0)), Vector3(0.02, 0.004, 0.02))
	# Floor and sills.
	_quad(P, Vector3(-hw, floor_y, front), Vector3(hw, floor_y, front), Vector3(hw, floor_y, rear), Vector3(-hw, floor_y, rear))

	# Door cards: inner skins from the floor to the glass, an armrest, a lit strip, a pull.
	for sd in [-1.0, 1.0]:
		var x: float = hw * sd
		_quad(P, Vector3(x, floor_y, front), Vector3(x, sill, front), Vector3(x, sill, rear), Vector3(x, floor_y, rear), sd < 0.0)
		_obox(S, _xf(Vector3(x - 0.05 * sd, sill - 0.2, -0.35)), Vector3(0.1, 0.05, 0.7))
		_obox(G, _xf(Vector3(x - 0.012 * sd, sill - 0.06, -0.2)), Vector3(0.01, 0.012, 1.1))
		_obox(M, _xf(Vector3(x - 0.04 * sd, sill - 0.12, 0.18)), Vector3(0.03, 0.03, 0.14))
		_obox(S, _xf(Vector3(x - 0.025 * sd, sill - 0.01, (front + rear) / 2.0)), Vector3(0.07, 0.03, front - rear))  # cap rail
		# The sill shelf under the glass, out to the door: closes the gap the body's deck leaves (seen from
		# inside, its faces are not drawn).
		_quad(S, Vector3(0.58 * sd, sill + 0.004, front), Vector3(x, sill + 0.004, front), Vector3(x, sill + 0.004, rear),
			Vector3(0.58 * sd, sill + 0.004, rear))
	# Pillars, roof rails, header: thick, black, so the glass reads framed from inside.
	var dark: SurfaceTool = P
	for sd in [-1.0, 1.0]:
		var a := Vector3(0.52 * sd, sill + 0.01, front + 0.02)
		var b := Vector3(0.56 * sd, roof - 0.03, front - 0.8)
		_strut(dark, a, b, 0.07)                                       # A-pillar
		_strut(dark, b, Vector3(0.56 * sd, roof - 0.02, rear - 0.1), 0.08)   # roof rail
	_strut(dark, Vector3(-0.56, roof - 0.03, front - 0.8), Vector3(0.56, roof - 0.03, front - 0.8), 0.07)   # header
	# Headliner and rear bulkhead (mid-engine: the engine sits behind it).
	_quad(S, Vector3(0.56, roof - 0.025, front - 0.8), Vector3(-0.56, roof - 0.025, front - 0.8),
		Vector3(-0.56, roof - 0.025, rear - 0.1), Vector3(0.56, roof - 0.025, rear - 0.1))
	_quad(P, Vector3(hw, floor_y, rear), Vector3(hw, sill + 0.06, rear), Vector3(-hw, sill + 0.06, rear), Vector3(-hw, floor_y, rear))
	_obox(G, _xf(Vector3(0.0, roof - 0.04, front - 0.86)), Vector3(0.07, 0.008, 0.015))            # map light

	# Seats: bucket seats, a cushion, a raked back with side bolsters and a headrest cut in.
	for sx in [dx, -dx]:
		_obox(L, _xf(Vector3(sx, floor_y + 0.1, -0.42), Vector3(0.08, 0.0, 0.0)), Vector3(0.46, 0.11, 0.5))
		for side in [-1.0, 1.0]:
			_obox(L, _xf(Vector3(sx + 0.2 * side, floor_y + 0.17, -0.42)), Vector3(0.08, 0.1, 0.48))
		var back := _xf(Vector3(sx, floor_y + 0.42, -0.74), Vector3(-0.32, 0.0, 0.0))
		_obox(L, back, Vector3(0.44, 0.5, 0.1))
		for side in [-1.0, 1.0]:
			_obox(L, back * Transform3D(Basis(), Vector3(0.21 * side, -0.02, 0.06)), Vector3(0.07, 0.46, 0.14))
		_obox(L, back * Transform3D(Basis(), Vector3(0.0, 0.36, 0.0)), Vector3(0.26, 0.2, 0.1))
		_obox(G, back * Transform3D(Basis(), Vector3(0.0, 0.2, 0.052)), Vector3(0.3, 0.008, 0.004))   # piping

	# Steering wheel: a squared 80s rim, three flat spokes, a hub with an amber light, a column.
	var hub := Vector3(dx, c.get("wheel_y", sill - 0.15), c.get("wheel_z", 0.17))
	var axis := (eye + Vector3(0.0, -0.08, 0.0) - hub).normalized()
	var u := Vector3(1.0, 0.0, 0.0)
	var v := axis.cross(u).normalized()
	if v.y < 0.0:
		v = -v
	var n := 16
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var p0 := hub + _rim(a0, u, v)
		var p1 := hub + _rim(a1, u, v)
		_strut(S, p0, p1, 0.03)
	for ang in [0.0, PI, -PI / 2.0]:
		_strut(M, hub, hub + _rim(ang, u, v) * 0.9, 0.014)
	var hub_basis := Basis(u, v, axis)
	_obox(S, Transform3D(hub_basis, hub), Vector3(0.09, 0.065, 0.04))
	_obox(A, Transform3D(hub_basis, hub + axis * 0.027), Vector3(0.03, 0.012, 0.004))
	_strut(P, hub - axis * 0.03, hub - axis * 0.3, 0.06)

	for k in parts:
		var st: SurfaceTool = parts[k][1]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = parts[k][0]
		shell.add_child(mi)

	# Live screens: the cluster in the binnacle, the centre display on the stack.
	_screen(car, w, shell, "cluster", Vector2i(512, 192), Vector3(dx, sill - 0.012, hood_z - 0.025), Vector2(0.3, 0.1125), eye)
	_screen(car, w, shell, "centre", Vector2i(256, 192), Vector3(0.0, floor_y + 0.38, top_back.x - 0.19), Vector2(0.18, 0.135),
		eye + Vector3(0.0, 0.25, 0.0))


## The opening cut in the body's deck under the glass, in top view (x, z): the canopy's sills, a little in,
## between the cabin's front and rear. Outside the glass the deck stays whole.
static func deck_hole(canopy: Array, c: Dictionary) -> PackedVector2Array:
	var front: float = c.get("front", 1.02)
	var rear: float = c.get("rear", -1.02)
	var zs: Array = [front]
	for row in canopy:
		if float(row[0]) < front and float(row[0]) > rear:
			zs.append(float(row[0]))
	zs.append(rear)
	var right := PackedVector2Array()
	for z in zs:
		right.append(Vector2(_canopy_w(canopy, z) - 0.02, z))
	var out := right.duplicate()
	for i in range(right.size() - 1, -1, -1):
		out.append(Vector2(-right[i].x, right[i].y))
	return out


static func _canopy_w(canopy: Array, z: float) -> float:
	for i in canopy.size() - 1:
		var a: Array = canopy[i]
		var b: Array = canopy[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			return lerpf(a[1], b[1], (float(a[0]) - z) / maxf(float(a[0]) - float(b[0]), 0.001))
	return float(canopy[0][1]) if z > float(canopy[0][0]) else float(canopy[canopy.size() - 1][1])


static func _rim(a: float, u: Vector3, v: Vector3) -> Vector3:
	# A squared ellipse: wider than tall, flattened top and bottom.
	var cx := cos(a)
	var cy := sin(a)
	var k := pow(pow(absf(cx), 3.0) + pow(absf(cy), 3.0), -1.0 / 3.0)
	return u * cx * k * 0.16 + v * cy * k * 0.125


static func _screen(car, w, shell: Node3D, mode: String, px: Vector2i, at: Vector3, size: Vector2, look: Vector3) -> void:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var draw := Screen.new()
	draw.car = car
	draw.mode = mode
	draw.size = Vector2(px)
	vp.add_child(draw)
	shell.add_child(vp)
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = w.mat(vp.get_texture(), Vector2.ONE, Color.WHITE, 1.0)
	mi.transform = Transform3D(Basis.looking_at(look - at) * Basis(Vector3.UP, PI), at)
	shell.add_child(mi)


# --- geometry ------------------------------------------------------------------------------

static func _xf(pos: Vector3, euler := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(euler), pos)


## A box with its own transform (centre and turn), flat-shaded.
static func _obox(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size / 2.0
	var p := []
	for i in 8:
		p.append(xf * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for f in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		_quad(st, p[f[0]], p[f[1]], p[f[2]], p[f[3]])


## A square-section bar from a to b.
static func _strut(st: SurfaceTool, a: Vector3, b: Vector3, t: float) -> void:
	var d := b - a
	var z := d.normalized()
	var x := Vector3.UP.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	_obox(st, Transform3D(Basis(x, y, z), (a + b) / 2.0), Vector3(t, t, d.length() + t * 0.5))


## A profile in (z, y), convex, run across x from x0 to x1, with end caps.
static func _extrude(st: SurfaceTool, prof: Array, x0: float, x1: float) -> void:
	var n := prof.size()
	for i in n:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[(i + 1) % n]
		_quad(st, Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x))
	for i in range(1, n - 1):
		for x in [x0, x1]:
			var p0: Vector2 = prof[0]
			var p1: Vector2 = prof[i]
			var p2: Vector2 = prof[i + 1]
			_tri(st, Vector3(x, p0.y, p0.x), Vector3(x, p1.y, p1.x), Vector3(x, p2.y, p2.x))


## A flat quad a-b-c-d, both faces (cabin parts are seen from every side), UVs in metres (two repeats a metre).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, _flip := false) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var nrm := (b - a).cross(c - a).normalized()
	var ux := (b - a).normalized()
	var uy := nrm.cross(ux)
	for side in [[a, b, c, nrm], [a, c, b, -nrm]]:
		for i in 3:
			var p: Vector3 = side[i]
			st.set_normal(side[3])
			st.set_uv(Vector2((p - a).dot(ux), (p - a).dot(uy)) * 2.0)
			st.add_vertex(p)


# --- textures (painted by rule, no random numbers) -------------------------------------------

static func _tex_mat(w, kind: String) -> ShaderMaterial:
	if not _tex.has(kind):
		var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		for y in TEX:
			for x in TEX:
				img.set_pixel(x, y, _paint(kind, x, y))
		img.generate_mipmaps()
		_tex[kind] = ImageTexture.create_from_image(img)
	return w.mat(_tex[kind])


static func _flat(kind: String, col: Color) -> ImageTexture:
	var key := kind + col.to_html()
	if not _tex.has(key):
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(col)
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


static func _hash(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


static func _paint(kind: String, x: int, y: int) -> Color:
	var g := _hash(x, y)
	match kind:
		"leather":
			# Charcoal hide in horizontal channels: a dark seam every 32 px, a cyan stitch beside it.
			var c := Color(0.11, 0.105, 0.12).lerp(Color(0.15, 0.14, 0.16), g * 0.6)
			var ch := y % 32
			if ch < 2:
				c = Color(0.04, 0.04, 0.05)
			elif ch == 4 and (x % 8) < 4:
				c = Color(0.25, 0.55, 0.62)
			else:
				c = c.lightened(0.04 * sin(float(ch) / 32.0 * PI))       # each channel rounds up
			return c
		"suede":
			return Color(0.07, 0.07, 0.085).lerp(Color(0.1, 0.1, 0.12), g)
		"metal":
			return Color(0.42, 0.44, 0.5).lerp(Color(0.6, 0.62, 0.68), 0.5 + 0.5 * sin(float(x) * 0.2 + g))
		_:
			# Panel: matte graphite with a fine grain and a seam every 128 px.
			var c := Color(0.13, 0.135, 0.155).lerp(Color(0.16, 0.165, 0.185), g)
			if x % 128 == 0 or y % 128 == 0:
				c = Color(0.06, 0.06, 0.07)
			return c
