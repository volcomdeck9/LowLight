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
const Decals := preload("res://scripts/cabin_decals.gd")
const TEX := 256

static var _tex := {}
static var _sheet: ViewportTexture = null   # the decal sheet, drawn once and shared by every cabin


static func build(car, w, spec: Dictionary, mats: Dictionary, glow: Color) -> void:
	var c: Dictionary = spec["cabin"]
	var canopy: Array = spec["canopy"]
	var eye: Vector3 = spec["cockpit"]
	var dx: float = eye.x                          # driver's seat centre line
	var shell: Node3D = car.shell
	var hw: float = c.get("width", 0.84)           # inner half width at the shoulders
	var floor_y: float = c.get("floor", 0.2)
	var sill: float = c.get("sill", 0.66)          # where the glass starts
	var front: float = c.get("front", 1.02)        # windscreen base, z
	var rear: float = c.get("rear", -1.02)         # bulkhead behind the seats, z

	var parts := {
		"leather": [_tex_mat(w, "leather"), SurfaceTool.new()],
		"panel": [_tex_mat(w, "panel"), SurfaceTool.new()],
		"suede": [_tex_mat(w, "suede"), SurfaceTool.new()],
		"metal": [_tex_mat(w, "metal"), SurfaceTool.new()],
		"vent": [_tex_mat(w, "vent"), SurfaceTool.new()],
		"liner": [_tex_mat(w, "liner"), SurfaceTool.new()],
		"glow": [w.mat(_flat("glow", glow), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
		"decal": [w.mat(_decal_sheet(shell)), SurfaceTool.new()],
		"decal_lit": [w.mat(_decal_sheet(shell), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
		"amber": [w.mat(_flat("amber", Color(1.0, 0.68, 0.2)), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
	}
	for k in parts:
		parts[k][1].begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[k][0].set_shader_parameter("ambient", Vector3(0.56, 0.54, 0.64))
	var L: SurfaceTool = parts["leather"][1]
	var P: SurfaceTool = parts["panel"][1]
	var S: SurfaceTool = parts["suede"][1]
	var M: SurfaceTool = parts["metal"][1]
	var V: SurfaceTool = parts["vent"][1]
	var H: SurfaceTool = parts["liner"][1]
	var G: SurfaceTool = parts["glow"][1]
	var A: SurfaceTool = parts["amber"][1]
	var D: SurfaceTool = parts["decal"][1]
	var DL: SurfaceTool = parts["decal_lit"][1]

	# Dash: kept low so the windscreen shows more road. Suede top with a rolled lip, panel face.
	var dash_top := sill + 0.02
	var back_z := front - 0.5
	_extrude(S, [Vector2(front, sill - 0.01), Vector2(back_z + 0.06, dash_top), Vector2(back_z, dash_top - 0.012),
		Vector2(back_z - 0.02, dash_top - 0.04), Vector2(front, dash_top - 0.06)], -hw, hw)
	_extrude(P, [Vector2(back_z - 0.02, dash_top - 0.04), Vector2(back_z + 0.03, floor_y + 0.26),
		Vector2(front, floor_y + 0.26), Vector2(front, dash_top - 0.05)], -hw, hw)
	# Vents: two in the face on the passenger side, two either side of the centre stack.
	for vx in [-0.52, -0.3, 0.17]:
		_cbox(V, _xf(Vector3(vx, dash_top - 0.085, back_z - 0.014), Vector3(0.25, 0.0, 0.0)), Vector3(0.14, 0.05, 0.02), 0.006)
	# Lit seam along the passenger dash.
	_obox(G, _xf(Vector3(-0.45, dash_top - 0.045, back_z - 0.022)), Vector3(0.6, 0.006, 0.004))
	# Binnacle: a low hood with chamfered cheeks over the cluster.
	var hood_z := back_z - 0.06
	_extrude(S, [Vector2(hood_z + 0.2, dash_top + 0.0), Vector2(hood_z + 0.02, dash_top + 0.05), Vector2(hood_z - 0.035, dash_top + 0.042),
		Vector2(hood_z - 0.03, dash_top + 0.01)], dx - 0.23, dx + 0.23)
	for sd in [-1.0, 1.0]:
		_cbox(S, _xf(Vector3(dx + 0.235 * sd, dash_top - 0.005, hood_z + 0.04), Vector3(0.0, 0.0, 0.0)), Vector3(0.03, 0.1, 0.16), 0.01)
	# Centre stack: raked, chamfered, a screen and a row of switches.
	_cbox(P, _xf(Vector3(0.0, floor_y + 0.3, back_z - 0.1), Vector3(0.4, 0.0, 0.0)), Vector3(0.28, 0.44, 0.14), 0.02)
	for i in 4:
		_cbox(M, _xf(Vector3(-0.075 + 0.05 * i, floor_y + 0.18, back_z - 0.13), Vector3(0.4, 0.0, 0.0)), Vector3(0.03, 0.02, 0.02), 0.004)
	# Tunnel, console, armrest, gear lever with a leather boot and a lit knob top.
	_cbox(P, _xf(Vector3(0.0, floor_y + 0.11, (back_z + rear) / 2.0 - 0.05)), Vector3(0.26, 0.22, back_z - rear - 0.1), 0.025)
	_cbox(S, _xf(Vector3(0.0, floor_y + 0.235, -0.58)), Vector3(0.22, 0.04, 0.5), 0.015)
	_cbox(L, _xf(Vector3(0.0, floor_y + 0.235, -0.02)), Vector3(0.09, 0.03, 0.11), 0.012)
	var lever := _xf(Vector3(0.0, floor_y + 0.31, -0.03), Vector3(-0.25, 0.0, 0.0))
	_obox(M, lever, Vector3(0.016, 0.15, 0.016))
	var knob: Vector3 = lever * Vector3(0.0, 0.085, 0.0)        # the knob sits on the lever's top
	_cbox(P, Transform3D(lever.basis, knob), Vector3(0.045, 0.04, 0.055), 0.01)
	_obox(A, Transform3D(lever.basis, lever * Vector3(0.0, 0.1055, 0.0)), Vector3(0.02, 0.003, 0.02))
	# Knee panel under the driver's side of the dash: hides the pedals from the seat, as in a real car.
	_cbox(P, _xf(Vector3(dx, floor_y + 0.2, back_z + 0.07), Vector3(0.35, 0.0, 0.0)), Vector3(0.6, 0.16, 0.1), 0.02)
	# Floor and footwell light.
	_quad(P, Vector3(-hw, floor_y, front), Vector3(hw, floor_y, front), Vector3(hw, floor_y, rear), Vector3(-hw, floor_y, rear))
	for sd in [-1.0, 1.0]:
		_obox(G, _xf(Vector3(0.45 * sd, floor_y + 0.255, back_z + 0.02)), Vector3(0.36, 0.005, 0.005))

	# Door cards: lower panel, a sculpted armrest that sweeps up to the pull, a recessed upper, a lit strip.
	for sd in [-1.0, 1.0]:
		var x: float = hw * sd
		_quad(P, Vector3(x, floor_y, front), Vector3(x, sill, front), Vector3(x, sill, rear), Vector3(x, floor_y, rear))
		_sweep(S, [Vector2(0.0, 0.0), Vector2(0.0, 0.06), Vector2(-0.05, 0.055), Vector2(-0.075, 0.03), Vector2(-0.07, 0.0)],
			Transform3D(Basis(Vector3(sd, 0, 0), Vector3.UP, Vector3(0, 0, 1)), Vector3(x, sill - 0.24, -0.75)),
			Transform3D(Basis(Vector3(sd, 0, 0), Vector3.UP, Vector3(0, 0, 1)), Vector3(x, sill - 0.17, 0.05)), 0.9)
		_cbox(L, _xf(Vector3(x - 0.012 * sd, sill - 0.36, -0.3)), Vector3(0.02, 0.18, 0.9), 0.01)      # leather insert
		_obox(G, _xf(Vector3(x - 0.012 * sd, sill - 0.06, -0.25)), Vector3(0.006, 0.008, 1.1))
		_cbox(M, _xf(Vector3(x - 0.05 * sd, sill - 0.14, 0.12)), Vector3(0.02, 0.03, 0.12), 0.006)
		_cbox(V, _xf(Vector3(x - 0.012 * sd, floor_y + 0.12, 0.3)), Vector3(0.015, 0.14, 0.2), 0.005)  # speaker
		_cbox(S, _xf(Vector3(x - 0.03 * sd, sill - 0.012, (front + rear) / 2.0)), Vector3(0.07, 0.025, front - rear), 0.01)
		_quad(S, Vector3(0.58 * sd, sill + 0.004, front), Vector3(x, sill + 0.004, front), Vector3(x, sill + 0.004, rear),
			Vector3(0.58 * sd, sill + 0.004, rear))

	# Pillars and roof rails along the glass's own edge (the greenhouse's roof-rail line), slim.
	var rail: Array = []
	var head_z: float = canopy[0][0]
	var top_max := 0.0
	for row in canopy:
		top_max = maxf(top_max, float(row[3]))
	for row in canopy:
		var z: float = row[0]
		if z < rear - 0.1:
			break
		var h: float = float(row[3]) - float(row[2])
		rail.append(Vector3(0.775 * float(row[1]), float(row[3]) - 0.03 * h - 0.018, z))
		if float(row[3]) >= top_max - 0.06 and head_z == float(canopy[0][0]):
			head_z = z
	for sd in [-1.0, 1.0]:
		for i in rail.size() - 1:
			var a: Vector3 = rail[i]
			var b: Vector3 = rail[i + 1]
			_strut(P, Vector3(a.x * sd, a.y, a.z), Vector3(b.x * sd, b.y, b.z), 0.022)
	var head_y := _canopy_top(canopy, head_z) - 0.028
	var head_w := 0.775 * _canopy_w(canopy, head_z)
	_strut(P, Vector3(-head_w, head_y, head_z), Vector3(head_w, head_y, head_z), 0.026)              # header
	# Headliner: follows the roof back from the header.
	var hz: Array = [head_z]
	for row in canopy:
		if float(row[0]) < head_z and float(row[0]) > rear - 0.1:
			hz.append(float(row[0]))
	for i in hz.size() - 1:
		var z0: float = hz[i]
		var z1: float = hz[i + 1]
		var y0 := _canopy_top(canopy, z0) - 0.03
		var y1 := _canopy_top(canopy, z1) - 0.03
		var w0 := 0.76 * _canopy_w(canopy, z0)
		var w1 := 0.76 * _canopy_w(canopy, z1)
		_quad(H, Vector3(w0, y0, z0), Vector3(-w0, y0, z0), Vector3(-w1, y1, z1), Vector3(w1, y1, z1))
	# Rear-view mirror under the header, and a small map light.
	_obox(M, _xf(Vector3(-0.04, head_y - 0.02, head_z - 0.02)), Vector3(0.008, 0.03, 0.008))
	_cbox(P, _xf(Vector3(-0.04, head_y - 0.045, head_z - 0.025), Vector3(-0.15, 0.0, 0.0)), Vector3(0.13, 0.035, 0.016), 0.008)
	_obox(G, _xf(Vector3(0.0, head_y - 0.02, head_z - 0.12)), Vector3(0.06, 0.006, 0.012))
	# Rear bulkhead (the engine sits behind it).
	_quad(P, Vector3(hw, floor_y, rear), Vector3(hw, sill + 0.06, rear), Vector3(-hw, sill + 0.06, rear), Vector3(-hw, floor_y, rear))

	# Bucket seats: a cushion and a back swept from contoured sections (bolsters stand proud), a headrest.
	var cushion := [Vector2(-0.25, 0.0), Vector2(-0.25, 0.07), Vector2(-0.21, 0.13), Vector2(-0.16, 0.08), Vector2(0.16, 0.08),
		Vector2(0.21, 0.13), Vector2(0.25, 0.07), Vector2(0.25, 0.0)]
	var back_prof := [Vector2(-0.24, 0.0), Vector2(-0.245, 0.08), Vector2(-0.2, 0.13), Vector2(-0.155, 0.05), Vector2(0.155, 0.05),
		Vector2(0.2, 0.13), Vector2(0.245, 0.08), Vector2(0.24, 0.0)]
	for sx in [dx, -dx]:
		# Cushion: sections across x, swept front to back, the front edge raised a little.
		var cb := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
		_sweep(L, cushion, Transform3D(cb.rotated(Vector3.RIGHT, 0.08), Vector3(sx, floor_y + 0.06, -0.2)),
			Transform3D(cb, Vector3(sx, floor_y + 0.03, -0.68)), 0.95)
		# Back: sections across x (depth toward the front), swept up the raked back.
		var rake := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)).rotated(Vector3.RIGHT, -0.3)
		var base := Vector3(sx, floor_y + 0.1, -0.74)
		var up := Vector3(0, 0.96, -0.29).normalized()
		_sweep(L, back_prof, Transform3D(rake, base), Transform3D(rake, base + up * 0.56), 0.82)
		var hr := Transform3D(Basis.from_euler(Vector3(-0.3, 0, 0)), base + up * 0.66 + Vector3(0, 0, 0.02))
		_cbox(L, hr, Vector3(0.24, 0.17, 0.09), 0.03)
		_obox(G, Transform3D(rake, base + up * 0.4) * Transform3D(Basis(), Vector3(0, 0.052, 0)), Vector3(0.3, 0.004, 0.004))

	# Steering wheel: a squared rim swept as a tube, three tapered spokes, a padded hub, a column.
	var hub := Vector3(dx, c.get("wheel_y", sill - 0.16), c.get("wheel_z", 0.2))
	var axis := (eye + Vector3(0.0, -0.06, 0.0) - hub).normalized()
	var u := Vector3(1.0, 0.0, 0.0)
	var v := axis.cross(u).normalized()
	if v.y < 0.0:
		v = -v
	_tube_ring(L, hub, u, v, axis, 32, 0.017)
	for ang in [0.0, PI, -PI / 2.0]:
		var tip := hub + _rim(ang, u, v) * 0.93
		var side := axis.cross((tip - hub).normalized()).normalized()
		var wide := 0.03 if ang == -PI / 2.0 else 0.024
		_quad(M, hub + side * wide, tip + side * 0.012, tip - side * 0.012, hub - side * wide)
	_cbox(S, Transform3D(Basis(u, v, axis), hub + axis * 0.012), Vector3(0.1, 0.075, 0.045), 0.015)
	_plate(DL, hub + axis * 0.0352, axis, v, Vector2(0.05, 0.0375), "emblem")
	_strut(P, hub - axis * 0.03, hub - axis * 0.28, 0.055)

	# Decals: painted plates laid a few millimetres off the surfaces (cabin_decals.gd's sheet).
	var face_n := Vector3(0.0, -0.05, -0.18).normalized()          # the dash face leans back as it falls
	var cy := dash_top - 0.15
	var cz := back_z - 0.02 + 0.05 * (dash_top - 0.04 - cy) / (dash_top - 0.04 - floor_y - 0.26)
	_plate(D, Vector3(-0.45, cy, cz) + face_n * 0.004, face_n, Vector3.UP, Vector2(0.62, 0.05), "carbon")
	_plate(DL, Vector3(-0.42, cy, cz) + face_n * 0.007, face_n, Vector3.UP, Vector2(0.15, 0.0375), "badge")
	var stack := _xf(Vector3(0.0, floor_y + 0.3, back_z - 0.1), Vector3(0.4, 0.0, 0.0))
	_plate(DL, stack * Vector3(0.0, -0.165, -0.074), stack.basis * Vector3(0, 0, -1), stack.basis * Vector3.UP,
		Vector2(0.22, 0.0275), "switches")
	for sd in [-1.0, 1.0]:
		var x: float = hw * sd
		var inward := Vector3(-sd, 0.0, 0.0)
		_plate(D, Vector3(x - 0.021 * sd, floor_y + 0.12, 0.3), inward, Vector3.UP, Vector2(0.14, 0.14), "grille")
		if sd > 0.0:   # driver's door: the window switches on the armrest
			_plate(DL, Vector3(x - 0.03, sill - 0.124, -0.1), Vector3.UP, Vector3(0, 0, 1), Vector2(0.09, 0.034), "window")
		else:          # door jamb sticker on the passenger side
			_plate(D, Vector3(x + 0.004, sill - 0.12, 0.34), inward, Vector3.UP, Vector2(0.12, 0.06), "warning")
	for sx in [dx, -dx]:
		_plate(D, Vector3(sx, floor_y + 0.003, 0.25), Vector3.UP, Vector3(0, 0, -1), Vector2(0.4, 0.6), "mat")
		var back := _xf(Vector3(sx, floor_y + 0.1, -0.74), Vector3(-0.3, 0.0, 0.0))
		var up := Vector3(0, 0.96, -0.29).normalized()
		var hr := Transform3D(Basis.from_euler(Vector3(-0.3, 0, 0)), back.origin + up * 0.66 + Vector3(0, 0, 0.02))
		_plate(D, hr * Vector3(0.0, 0.01, 0.0465), hr.basis.z, hr.basis.y, Vector2(0.12, 0.08), "chevron")
	# Pedals: brake and throttle on arms down from under the dash, studded plates.
	var tilt := Vector3(0.0, 0.5, -0.87).normalized()
	for ped in [[dx + 0.02, Vector2(0.09, 0.07), 0.12], [dx - 0.11, Vector2(0.06, 0.11), 0.1]]:
		var at := Vector3(float(ped[0]), floor_y + float(ped[2]), 0.74)
		_strut(M, at + Vector3(0, 0.03, 0.02), Vector3(float(ped[0]), floor_y + 0.32, 0.8), 0.016)
		_cbox(M, Transform3D(Basis(Vector3.UP.cross(tilt).normalized(), tilt.cross(Vector3.UP.cross(tilt).normalized()), tilt), at),
			Vector3(ped[1].x + 0.01, ped[1].y + 0.01, 0.012), 0.004)
		_plate(D, at + tilt * 0.0075, tilt, Vector3(0, 0.87, 0.5), ped[1], "pedal")
	_plate(D, Vector3(0.0, floor_y + 0.2235, -0.2), Vector3.UP, Vector3(0, 0, 1), Vector2(0.2, 0.0375), "plate")

	for k in parts:
		var st: SurfaceTool = parts[k][1]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = parts[k][0]
		shell.add_child(mi)

	# Live screens: the cluster under the hood, the centre display on the stack.
	_screen(car, w, shell, "cluster", Vector2i(512, 192), Vector3(dx, dash_top - 0.03, hood_z - 0.022), Vector2(0.34, 0.1275), eye)
	_screen(car, w, shell, "centre", Vector2i(256, 192), Vector3(0.0, floor_y + 0.38, back_z - 0.18), Vector2(0.19, 0.1425),
		eye + Vector3(0.0, 0.25, 0.0))


## The decal sheet, made once: a SubViewport drawn a single time, kept under the first cabin's shell.
static func _decal_sheet(shell: Node3D) -> Texture2D:
	if _sheet == null or not is_instance_valid(_sheet):
		var vp := SubViewport.new()
		vp.size = Vector2i(1024, 1024)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var draw := Decals.new()
		draw.size = Vector2(1024, 1024)
		vp.add_child(draw)
		shell.add_child(vp)
		_sheet = vp.get_texture()
	return _sheet


## A decal: a flat plate centred at `at`, facing `n`, its top toward `up`, mapped to a region of the sheet.
static func _plate(st: SurfaceTool, at: Vector3, n: Vector3, up: Vector3, size: Vector2, region: String) -> void:
	n = n.normalized()
	var x := up.cross(n).normalized()
	var y := n.cross(x)
	var r := Decals.uv(region)
	var hx := x * size.x / 2.0
	var hy := y * size.y / 2.0
	var pts := [at - hx + hy, at + hx + hy, at + hx - hy, at - hx - hy]
	var uvs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for tri in [[0, 1, 2], [0, 2, 3]]:
		for order in [tri, [tri[0], tri[2], tri[1]]]:
			var front: bool = order == tri
			for i in order:
				st.set_normal(n if not front else n)
				st.set_uv(uvs[i])
				st.add_vertex(pts[i])


static func _canopy_top(canopy: Array, z: float) -> float:
	for i in canopy.size() - 1:
		var a: Array = canopy[i]
		var b: Array = canopy[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			return lerpf(a[3], b[3], (float(a[0]) - z) / maxf(float(a[0]) - float(b[0]), 0.001))
	return float(canopy[canopy.size() - 1][3])


## A tube round the wheel's squared rim: `n` steps, a six-sided section of radius r.
static func _tube_ring(st: SurfaceTool, hub: Vector3, u: Vector3, v: Vector3, axis: Vector3, n: int, r: float) -> void:
	var rings: Array = []
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := hub + _rim(a, u, v)
		var out := (p - hub).normalized()
		var ring: Array = []
		for k in 6:
			var t := TAU * float(k) / 6.0
			ring.append(p + (out * cos(t) + axis * sin(t)) * r)
		rings.append(ring)
	for i in n:
		var r0: Array = rings[i]
		var r1: Array = rings[(i + 1) % n]
		for k in 6:
			_quad(st, r0[k], r1[k], r1[(k + 1) % 6], r0[(k + 1) % 6])


## A closed section (x, y) carried from transform `a` to `b` (shrunk by `scale` at b), with end caps.
static func _sweep(st: SurfaceTool, prof: Array, a: Transform3D, b: Transform3D, scale: float) -> void:
	var n := prof.size()
	var pa: Array = []
	var pb: Array = []
	for p: Vector2 in prof:
		pa.append(a * Vector3(p.x, p.y, 0.0))
		pb.append(b * Vector3(p.x * scale, p.y * scale, 0.0))
	for i in n:
		var j := (i + 1) % n
		_quad(st, pa[i], pb[i], pb[j], pa[j])
	var poly := PackedVector2Array(prof)
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		_tri(st, pa[idx[i]], pa[idx[i + 1]], pa[idx[i + 2]])
		_tri(st, pb[idx[i]], pb[idx[i + 1]], pb[idx[i + 2]])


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


## A box with its edges and corners chamfered by `b` (softer silhouettes than _obox, 26 faces).
static func _cbox(st: SurfaceTool, xf: Transform3D, size: Vector3, b: float) -> void:
	var h := size / 2.0
	b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.9)
	# pt(signs, axis): the corner at `signs`, pulled in by b on the two axes other than `axis`.
	var pt := func(sg: Vector3i, ax: int) -> Vector3:
		var q := Vector3(sg.x * h.x, sg.y * h.y, sg.z * h.z)
		for k in 3:
			if k != ax:
				q[k] -= float(sg[k]) * b
		return xf * q
	for ax in 3:
		for s0 in [-1, 1]:
			var face: Array = []
			for corner in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var sg := Vector3i.ZERO
				sg[ax] = s0
				var o1 := (ax + 1) % 3
				var o2 := (ax + 2) % 3
				sg[o1] = corner[0]
				sg[o2] = corner[1]
				face.append(pt.call(sg, ax))
			_quad(st, face[0], face[1], face[2], face[3])
	for ax in 3:                      # edges running along `ax`
		var o1 := (ax + 1) % 3
		var o2 := (ax + 2) % 3
		for s1 in [-1, 1]:
			for s2 in [-1, 1]:
				var lo := Vector3i.ZERO
				lo[o1] = s1
				lo[o2] = s2
				lo[ax] = -1
				var hi := lo
				hi[ax] = 1
				_quad(st, pt.call(lo, o1), pt.call(hi, o1), pt.call(hi, o2), pt.call(lo, o2))
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var sg := Vector3i(sx, sy, sz)
				_tri(st, pt.call(sg, 0), pt.call(sg, 1), pt.call(sg, 2))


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
	for side in [[a, b, c, -nrm], [a, c, b, nrm]]:   # Godot's front face is clockwise: its normal is -(b-a)x(c-a)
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
	var g2 := _hash(x / 4, y / 4)
	match kind:
		"leather":
			# Charcoal hide in horizontal channels: a soft seam every 64 px with a cyan stitch beside it.
			var c := Color(0.13, 0.125, 0.14).lerp(Color(0.17, 0.16, 0.18), g * 0.35 + g2 * 0.35)
			var ch := y % 64
			if ch < 2:
				c = Color(0.06, 0.06, 0.07)
			elif ch == 5 and (x % 10) < 6:
				c = Color(0.3, 0.6, 0.66)
			else:
				c = c.lightened(0.06 * sin(float(ch) / 64.0 * PI))       # each channel rounds up
			return c
		"suede":
			return Color(0.09, 0.09, 0.105).lerp(Color(0.12, 0.12, 0.14), g * 0.5 + g2 * 0.5)
		"metal":
			return Color(0.46, 0.48, 0.54).lerp(Color(0.66, 0.68, 0.74), 0.5 + 0.5 * sin(float(x) * 0.15 + g * 0.6))
		"liner":
			# Headliner: a light grey perforated cloth, so the roof does not read as a black hole.
			var c := Color(0.3, 0.3, 0.34).lerp(Color(0.34, 0.34, 0.38), g * 0.5)
			if x % 8 == 3 and y % 8 == 3:
				c = c.darkened(0.25)
			return c
		"liner":
			# Headliner: a light grey perforated cloth, so the roof does not read as a black hole.
			var c := Color(0.3, 0.3, 0.34).lerp(Color(0.34, 0.34, 0.38), g * 0.5)
			if x % 8 == 3 and y % 8 == 3:
				c = c.darkened(0.25)
			return c
		"vent":
			# Black slats on a dark frame.
			var c := Color(0.05, 0.05, 0.06)
			if y % 32 < 18:
				c = Color(0.015, 0.015, 0.02)
			if x < 10 or x > TEX - 11:
				c = Color(0.12, 0.12, 0.14)
			return c
		_:
			# Panel: matte graphite, a fine grain, faint horizontal brushing; no seams (they tiled into a grid).
			var c := Color(0.15, 0.155, 0.175).lerp(Color(0.18, 0.185, 0.205), g * 0.4 + g2 * 0.3)
			return c.lightened(0.02 * sin(float(y) * 0.9 + g2 * 3.0))
