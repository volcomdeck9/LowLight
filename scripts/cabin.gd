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
	var c: Dictionary = spec["cabin"]              # from `auto`: every number below is the car's own
	var canopy: Array = spec["canopy"]
	var eye: Vector3 = c["eye"]
	var ez: float = eye.z                          # the layout is laid out from the driver's eye
	var dx: float = c["dx"]                        # driver's seat centre line (0 in a single-seater)
	var single: bool = c["single"]
	var shell: Node3D = car.shell
	var hw: float = c["width"]                     # inner half width at the shoulders
	var floor_y: float = c["floor"]
	var sf: float = c["seat"]                      # seat floor: cushions, console and armrests sit on it
	var sill: float = c["sill"]                    # where the glass starts
	var front: float = c["front"]                  # windscreen base, z
	var rear: float = c["rear"]                    # bulkhead behind the seats, z
	# Keep the door cards, dash and bulkhead inside the body skin (1 Dec 2026: the dash's corners and the door
	# cards poked out through the upper flank beside the windscreen's base on the narrowing contoured bodies):
	# the width is the narrowest the body gets over the cabin, from knee height to just over the glass's base.
	if car.has_method("_body_x"):
		var dash_y := maxf(sill + 0.02, eye.y - 0.45)
		for i in 9:
			var z := lerpf(rear, front, float(i) / 8.0)
			for y in [floor_y + 0.15, (floor_y + sill) / 2.0, sill, dash_y]:
				hw = minf(hw, float(car._body_x(z, y)) - 0.035)
		hw = maxf(hw, 0.4)
		c["width"] = hw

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
	# The dash: just over the glass's base in a low car; in a tall one (van, bus) it stands up to sit 0.45 m under the
	# eye, and moves back to where the leaning windscreen is at that height.
	var dash_top := maxf(sill + 0.02, eye.y - 0.45)
	var dash_front := minf(front, _z_at_top(canopy, dash_top) - 0.03)
	var back_z := dash_front - 0.5
	_extrude(S, [Vector2(dash_front, dash_top - 0.01), Vector2(back_z + 0.06, dash_top), Vector2(back_z, dash_top - 0.012),
		Vector2(back_z - 0.02, dash_top - 0.04), Vector2(dash_front, dash_top - 0.06)], -hw, hw)
	if dash_top > sill + 0.05:   # a raised dash: close its front down to the glass's base
		_extrude(P, [Vector2(dash_front, dash_top - 0.01), Vector2(dash_front, sill - 0.01), Vector2(front, sill - 0.01)], -hw, hw)
	# The cowl (4 Dec 2026, the user saw a gap between the dash and the bonnet from the seat): a suede panel from the
	# deck's edge at the windscreen's base down to the dash's top, as wide as the opening, so nothing shows through.
	var deck_y := _body_at(spec["body"], front, 4) + 0.012
	if deck_y > dash_top - 0.005:
		var cw2 := _canopy_w(canopy, front) + 0.01
		_extrude(S, [Vector2(front + 0.08, deck_y), Vector2(dash_front - 0.02, dash_top - 0.004),
			Vector2(dash_front - 0.02, dash_top - 0.03), Vector2(front + 0.08, deck_y - 0.03)], -cw2, cw2)
	var dash_low := minf(floor_y + 0.26, dash_top - 0.12)
	_extrude(P, [Vector2(back_z - 0.02, dash_top - 0.04), Vector2(back_z + 0.03, dash_low),
		Vector2(dash_front, dash_low), Vector2(dash_front, dash_top - 0.05)], -hw, hw)
	# Vents: two in the face on the passenger side, two either side of the centre stack.
	for vx in ([-0.25] if single else [-0.52, -0.3, 0.17]):
		if absf(vx) > hw - 0.1:
			continue
		_cbox(V, _xf(Vector3(vx, dash_top - 0.085, back_z - 0.014), Vector3(0.25, 0.0, 0.0)), Vector3(0.14, 0.05, 0.02), 0.006)
	# Lit seam along the passenger dash.
	if not single:
		_obox(G, _xf(Vector3(-0.45, dash_top - 0.045, back_z - 0.022)), Vector3(minf(0.6, 2.0 * (hw - 0.45) + 0.4), 0.006, 0.004))
	# Binnacle: a curved cowl over the cluster (1 Dec 2026: was a box hood), an arched shell swept from the glass
	# toward the driver, its lip drawn in a little, a lit edge under the lip.
	var hood_z := back_z - 0.06
	var cowl: Array = []
	for i in COWL_STEPS + 1:
		var t := PI * float(i) / float(COWL_STEPS)
		cowl.append(Vector2(0.25 * cos(t), 0.08 * sin(t)))
	for i in range(COWL_STEPS, -1, -1):
		var t := PI * float(i) / float(COWL_STEPS)
		cowl.append(Vector2(0.225 * cos(t), 0.06 * sin(t)))
	_sweep(S, cowl, Transform3D(Basis(), Vector3(dx, dash_top - 0.012, hood_z + 0.19)),
		Transform3D(Basis(), Vector3(dx, dash_top - 0.012, hood_z - 0.04)), 0.97)
	_obox(G, _xf(Vector3(dx, dash_top + 0.045, hood_z - 0.038)), Vector3(0.2, 0.004, 0.004))
	# Centre stack: from the floor up to the dash, raked back; the screen and switches sit flush on its face.
	var stack_h := dash_top - 0.04 - floor_y
	var sx0 := minf(0.0, dx - 0.4)                     # clear of the binnacle's cheek
	var stack := _xf(Vector3(sx0, floor_y + stack_h / 2.0, back_z - 0.08), Vector3(0.3, 0.0, 0.0))
	var on_face := func(y: float, x := 0.0, out := 0.004) -> Vector3:
		return stack * Vector3(x, (y - stack.origin.y) / cos(0.3), -0.07 - out)   # x is along the stack
	var face_out: Vector3 = stack.basis * Vector3(0, 0, -1)
	var face_up: Vector3 = stack.basis * Vector3.UP
	if not single:
		_cbox(P, stack, Vector3(0.28, stack_h, 0.14), 0.02)
		for i in 4:
			_cbox(M, Transform3D(stack.basis, on_face.call(dash_top - 0.235, -0.075 + 0.05 * i, 0.008)), Vector3(0.03, 0.02, 0.016), 0.004)
		# Tunnel, console, armrest, gear lever with a leather boot and a lit knob top.
		var tun_top := sf + 0.22
		_cbox(P, _xf(Vector3(0.0, (floor_y + tun_top) / 2.0, (back_z + rear) / 2.0 - 0.05)), Vector3(0.26, tun_top - floor_y, back_z - rear - 0.1), 0.025)
		# Armrest: a padded lid, rounded across, over a stitched base.
		var pad: Array = []
		for i in 9:
			var t := PI * float(i) / 8.0
			pad.append(Vector2(0.11 * cos(t), 0.012 + 0.035 * sin(t)))
		pad.append(Vector2(-0.11, 0.0))
		pad.append(Vector2(0.11, 0.0))
		pad = [pad[pad.size() - 1]] + pad.slice(0, 9) + [pad[pad.size() - 2]]
		_sweep(S, pad, Transform3D(Basis(), Vector3(0.0, sf + 0.215, ez - 0.02)), Transform3D(Basis(), Vector3(0.0, sf + 0.215, ez - 0.48)), 1.0)
		_obox(G, _xf(Vector3(0.0, sf + 0.218, ez - 0.25)), Vector3(0.225, 0.003, 0.46))
		# Cupholders ahead of it: two rims over dark wells.
		for cz in [ez + 0.06, ez + 0.16]:
			_cbox(P, _xf(Vector3(0.0, sf + 0.2, cz)), Vector3(0.085, 0.05, 0.085), 0.02)
			_cbox(M, _xf(Vector3(0.0, sf + 0.226, cz)), Vector3(0.09, 0.006, 0.09), 0.025)
		# Gear lever boot: leather gathered from a square bezel up the lever.
		var boot := [Vector2(-0.05, -0.05), Vector2(0.05, -0.05), Vector2(0.05, 0.05), Vector2(-0.05, 0.05)]
		var down := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
		_sweep(L, boot, Transform3D(down, Vector3(0.0, sf + 0.222, ez + 0.31)),
			Transform3D(down.rotated(Vector3.RIGHT, -0.25), Vector3(0.0, sf + 0.29, ez + 0.315)), 0.28)
		_cbox(M, _xf(Vector3(0.0, sf + 0.222, ez + 0.31)), Vector3(0.12, 0.008, 0.13), 0.01)
		# Handbrake beside the armrest, on the driver's side: a lever with a leather grip and a button.
		var hb := signf(dx) * 0.085 if dx != 0.0 else 0.085
		_strut(M, Vector3(hb, sf + 0.23, ez - 0.12), Vector3(hb, sf + 0.31, ez + 0.08), 0.022)
		_cbox(L, Transform3D(Basis.from_euler(Vector3(-0.38, 0, 0)), Vector3(hb, sf + 0.3, ez + 0.05)), Vector3(0.032, 0.03, 0.1), 0.012)
		_obox(A, _xf(Vector3(hb, sf + 0.318, ez + 0.1)), Vector3(0.012, 0.004, 0.012))
		var lever := _xf(Vector3(0.0, sf + 0.31, ez + 0.31), Vector3(-0.25, 0.0, 0.0))
		_obox(M, lever, Vector3(0.016, 0.15, 0.016))
		var knob: Vector3 = lever * Vector3(0.0, 0.085, 0.0)        # the knob sits on the lever's top
		_cbox(P, Transform3D(lever.basis, knob), Vector3(0.045, 0.04, 0.055), 0.01)
		_obox(A, Transform3D(lever.basis, lever * Vector3(0.0, 0.1055, 0.0)), Vector3(0.02, 0.003, 0.02))
	# Knee panel under the driver's side of the dash: hides the pedals from the seat, as in a real car.
	_cbox(P, _xf(Vector3(dx, dash_top - 0.28, back_z + 0.07), Vector3(0.35, 0.0, 0.0)), Vector3(minf(0.6, 2.0 * hw - 0.1), 0.16, 0.1), 0.02)
	# Floor and footwell light.
	_quad(P, Vector3(-hw, floor_y, front), Vector3(hw, floor_y, front), Vector3(hw, floor_y, rear), Vector3(-hw, floor_y, rear))
	for sd in [-1.0, 1.0]:
		_obox(G, _xf(Vector3(0.45 * sd, floor_y + 0.255, back_z + 0.02)), Vector3(0.36, 0.005, 0.005))

	# Door cards: lower panel, a sculpted armrest that sweeps up to the pull, a recessed upper, a lit strip.
	for sd in [-1.0, 1.0]:
		var x: float = hw * sd
		_quad(P, Vector3(x, floor_y, front), Vector3(x, sill, front), Vector3(x, sill, rear), Vector3(x, floor_y, rear))
		_sweep(S, [Vector2(0.0, 0.0), Vector2(0.0, 0.06), Vector2(-0.05, 0.055), Vector2(-0.075, 0.03), Vector2(-0.07, 0.0)],
			Transform3D(Basis(Vector3(sd, 0, 0), Vector3.UP, Vector3(0, 0, 1)), Vector3(x, sf + 0.22, ez - 0.41)),
			Transform3D(Basis(Vector3(sd, 0, 0), Vector3.UP, Vector3(0, 0, 1)), Vector3(x, sf + 0.29, ez + 0.39)), 0.9)
		_cbox(L, _xf(Vector3(x - 0.012 * sd, sf + 0.1, ez + 0.04)), Vector3(0.02, 0.18, 0.9), 0.01)      # leather insert
		_obox(G, _xf(Vector3(x - 0.012 * sd, sill - 0.06, ez + 0.09)), Vector3(0.006, 0.008, 1.1))
		_cbox(M, _xf(Vector3(x - 0.05 * sd, sf + 0.32, ez + 0.46)), Vector3(0.02, 0.03, 0.12), 0.006)
		_cbox(V, _xf(Vector3(x - 0.012 * sd, floor_y + 0.12, ez + 0.64)), Vector3(0.015, 0.14, 0.2), 0.005)  # speaker
		_cbox(S, _xf(Vector3(x - 0.03 * sd, sill - 0.012, (front + rear) / 2.0)), Vector3(0.07, 0.025, front - rear), 0.01)
		var shelf := minf(0.58, hw - 0.05)
		_quad(S, Vector3(shelf * sd, sill + 0.004, front), Vector3(x, sill + 0.004, front), Vector3(x, sill + 0.004, rear),
			Vector3(shelf * sd, sill + 0.004, rear))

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
	for sx in ([dx] if single else [dx, -dx]):
		# Cushion: sections across x, swept front to back, the front edge raised a little.
		var cb := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
		_sweep(L, cushion, Transform3D(cb.rotated(Vector3.RIGHT, 0.08), Vector3(sx, sf + 0.06, ez + 0.14)),
			Transform3D(cb, Vector3(sx, sf + 0.03, ez - 0.34)), 0.95)
		if sf > floor_y + 0.04:   # a raised seat stands on a box
			_cbox(P, _xf(Vector3(sx, (floor_y + sf + 0.03) / 2.0, ez - 0.1)), Vector3(0.4, sf + 0.03 - floor_y, 0.4), 0.02)
		# Back: sections across x (depth toward the front), swept up the raked back.
		var rake := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)).rotated(Vector3.RIGHT, -0.3)
		var base := Vector3(sx, sf + 0.1, ez - 0.4)
		var up := Vector3(0, 0.96, -0.29).normalized()
		_sweep(L, back_prof, Transform3D(rake, base), Transform3D(rake, base + up * 0.56), 0.82)
		var hr := Transform3D(Basis.from_euler(Vector3(-0.3, 0, 0)), base + up * 0.66 + Vector3(0, 0, 0.02))
		_cbox(L, hr, Vector3(0.24, 0.17, 0.09), 0.03)
		_obox(G, Transform3D(rake, base + up * 0.4) * Transform3D(Basis(), Vector3(0, 0.052, 0)), Vector3(0.3, 0.004, 0.004))

	# Steering wheel: a squared rim swept as a tube, three tapered spokes, a padded hub, a column.
	var hub := Vector3(dx, minf(eye.y - 0.4, dash_top - 0.18), ez + 0.54)   # below the cluster, which sits on the dash
	var axis := (eye + Vector3(0.0, -0.06, 0.0) - hub).normalized()
	var u := Vector3(1.0, 0.0, 0.0)
	var v := axis.cross(u).normalized()
	if v.y < 0.0:
		v = -v
	# The wheel itself is built in its own frame (x across, y up the rim, z toward the driver) on a pivot at the
	# hub, so car.gd can turn it with the steering (`steering_wheel`, `steering_base`).
	var wheel_root := Node3D.new()
	wheel_root.transform = Transform3D(Basis(u, v, axis), hub)
	shell.add_child(wheel_root)
	car.steering_wheel = wheel_root
	car.steering_base = wheel_root.transform.basis
	var wl := SurfaceTool.new()
	var wm := SurfaceTool.new()
	var ws := SurfaceTool.new()
	var wd := SurfaceTool.new()
	for st in [wl, wm, ws, wd]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lu := Vector3.RIGHT
	var lv := Vector3.UP
	var la := Vector3.BACK
	_tube_ring(wl, Vector3.ZERO, lu, lv, la, 32, 0.017)
	for ang in [0.0, PI, -PI / 2.0]:
		var tip := _rim(ang, lu, lv) * 0.93
		var side := la.cross(tip.normalized()).normalized()
		var wide := 0.03 if ang == -PI / 2.0 else 0.024
		_quad(wm, side * wide, tip + side * 0.012, tip - side * 0.012, -side * wide)
	_cbox(ws, Transform3D(Basis(), la * 0.012), Vector3(0.1, 0.075, 0.045), 0.015)
	_plate(wd, la * 0.0352, la, lv, Vector2(0.05, 0.0375), "emblem")
	for pair in [[wl, parts["leather"][0]], [wm, parts["metal"][0]], [ws, parts["suede"][0]], [wd, parts["decal_lit"][0]]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0].commit()
		mi.material_override = pair[1]
		wheel_root.add_child(mi)
	_strut(P, hub - axis * 0.03, hub - axis * 0.28, 0.055)

	# Decals: painted plates laid a few millimetres off the surfaces (cabin_decals.gd's sheet).
	var face_n := Vector3(0.0, -0.05, -0.18).normalized()          # the dash face leans back as it falls
	var cy := dash_top - 0.15
	var cz := back_z - 0.02 + 0.05 * (dash_top - 0.04 - cy) / (dash_top - 0.04 - floor_y - 0.26)
	var badge := Decals.badge(car.title)
	if single:
		_plate(DL, Vector3(-0.22, cy, cz) + face_n * 0.007, face_n, Vector3.UP, Vector2(0.15, 0.0375), badge)
	else:
		_plate(D, Vector3(-0.45, cy, cz) + face_n * 0.004, face_n, Vector3.UP, Vector2(minf(0.62, 2.0 * (hw - 0.45) + 0.4), 0.05), "carbon")
		_plate(DL, Vector3(-0.42, cy, cz) + face_n * 0.007, face_n, Vector3.UP, Vector2(0.15, 0.0375), badge)
		_plate(DL, on_face.call(dash_top - 0.265), face_out, face_up, Vector2(0.22, 0.0275), "switches")
	for sd in [-1.0, 1.0]:
		var x: float = hw * sd
		var inward := Vector3(-sd, 0.0, 0.0)
		_plate(D, Vector3(x - 0.021 * sd, floor_y + 0.12, ez + 0.64), inward, Vector3.UP, Vector2(0.14, 0.14), "grille")
		if sd > 0.0:   # driver's door: the window switches on the armrest
			_plate(DL, Vector3(x - 0.03, sf + 0.336, ez + 0.24), Vector3.UP, Vector3(0, 0, 1), Vector2(0.09, 0.034), "window")
		else:          # door jamb sticker on the passenger side
			_plate(D, Vector3(x + 0.004, sill - 0.12, ez + 0.68), inward, Vector3.UP, Vector2(0.12, 0.06), "warning")
	for sx in ([dx] if single else [dx, -dx]):
		_plate(D, Vector3(sx, floor_y + 0.003, ez + 0.59), Vector3.UP, Vector3(0, 0, -1), Vector2(minf(0.4, hw), 0.6), "mat")
		var back := _xf(Vector3(sx, sf + 0.1, ez - 0.4), Vector3(-0.3, 0.0, 0.0))
		var up := Vector3(0, 0.96, -0.29).normalized()
		var hr := Transform3D(Basis.from_euler(Vector3(-0.3, 0, 0)), back.origin + up * 0.66 + Vector3(0, 0, 0.02))
		_plate(D, hr * Vector3(0.0, 0.01, 0.0465), hr.basis.z, hr.basis.y, Vector2(0.12, 0.08), "chevron")
	# Pedals: brake and throttle on arms down from under the dash, studded plates.
	var tilt := Vector3(0.0, 0.5, -0.87).normalized()
	for ped in [[dx + 0.02, Vector2(0.09, 0.07), 0.12], [dx - 0.11, Vector2(0.06, 0.11), 0.1]]:
		var pz := minf(ez + 1.08, front - 0.12)
		var at := Vector3(float(ped[0]), floor_y + float(ped[2]), pz)
		_strut(M, at + Vector3(0, 0.03, 0.02), Vector3(float(ped[0]), minf(floor_y + 0.32, dash_low), pz + 0.06), 0.016)
		_cbox(M, Transform3D(Basis(Vector3.UP.cross(tilt).normalized(), tilt.cross(Vector3.UP.cross(tilt).normalized()), tilt), at),
			Vector3(ped[1].x + 0.01, ped[1].y + 0.01, 0.012), 0.004)
		_plate(D, at + tilt * 0.0075, tilt, Vector3(0, 0.87, 0.5), ped[1], "pedal")
	if not single:
		_plate(D, Vector3(0.0, sf + 0.2235, ez + 0.14), Vector3.UP, Vector3(0, 0, 1), Vector2(0.2, 0.0375), "plate")

	_fittings(c, canopy, hub, axis, u, v, head_y, head_z, parts)

	for k in parts:
		var st: SurfaceTool = parts[k][1]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = parts[k][0]
		shell.add_child(mi)

	# Live screens: the cluster under the hood, the centre display on the stack.
	var cl_at := Vector3(dx, dash_top - 0.03, hood_z - 0.022)
	_screen(car, w, shell, "cluster", Vector2i(512, 192), cl_at, Vector2(0.34, 0.1275), (eye - cl_at).normalized(), Vector3.UP)
	if not single:   # flush on the stack's face, so no corner of it sinks into the stack
		_screen(car, w, shell, "centre", Vector2i(256, 192), on_face.call(dash_top - 0.12), Vector2(0.19, 0.1425), face_out, face_up)


const COWL_STEPS := 10
const VISOR_CLEAR := 0.45     # visors only where they sit at least this steep (rise over run) above the eye


## The cabin's smaller fittings (1 Dec 2026, the user: "level up interiors"): column stalks and paddles, sun visors,
## the passenger's grab handle, seat belts on the pillars with buckles, headrest posts, and on each door a pull
## handle, a map pocket and a lit strip along the armrest. All from the cabin's own numbers; no random numbers.
static func _fittings(c: Dictionary, canopy: Array, hub: Vector3, axis: Vector3, u: Vector3, v: Vector3,
		head_y: float, head_z: float, parts: Dictionary) -> void:
	var L: SurfaceTool = parts["leather"][1]
	var P: SurfaceTool = parts["panel"][1]
	var S: SurfaceTool = parts["suede"][1]
	var M: SurfaceTool = parts["metal"][1]
	var G: SurfaceTool = parts["glow"][1]
	var eye: Vector3 = c["eye"]
	var ez: float = eye.z
	var dx: float = c["dx"]
	var single: bool = c["single"]
	var hw: float = c["width"]
	var floor_y: float = c["floor"]
	var sf: float = c["seat"]
	var sill: float = c["sill"]
	var frame := Basis(u, v, axis)
	# Column: a shroud round it behind the wheel, an indicator stalk left, a wiper stalk right, paddles behind the rim.
	_cbox(P, Transform3D(frame, hub - axis * 0.1), Vector3(0.1, 0.09, 0.12), 0.025)
	for sd in [-1.0, 1.0]:
		var root: Vector3 = hub - axis * 0.08 + u * 0.045 * sd
		var tip: Vector3 = root + u * 0.13 * sd - v * 0.015 + axis * 0.02
		_strut(P, root, tip, 0.013)
		_cbox(P, Transform3D(frame, tip + u * 0.015 * sd), Vector3(0.035, 0.02, 0.02), 0.007)
		_cbox(P, Transform3D(frame, hub - axis * 0.05 + u * 0.125 * sd + v * 0.03), Vector3(0.03, 0.06, 0.006), 0.006)
	# Sun visors folded up under the roof at the header, on a hinge rod.
	# (Only where they sit clear over the driver's line of sight: not in a tall cab whose header is low in the view.)
	var over := (head_y - 0.02 - eye.y) / maxf(absf(head_z - 0.1 - ez), 0.1)
	for sx in ([dx] if single or over < VISOR_CLEAR else [dx, -dx]):
		if over < VISOR_CLEAR:
			break
		var at := Vector3(sx, head_y - 0.014, head_z - 0.1)
		_cbox(P, Transform3D(Basis.from_euler(Vector3(0.12, 0, 0)), at), Vector3(0.36, 0.014, 0.16), 0.006)
		_strut(M, at + Vector3(-0.17, 0.006, 0.075), at + Vector3(0.17, 0.006, 0.075), 0.008)
	# Grab handle over the passenger door (or the left door of a single-seater).
	var gz := ez + 0.05
	var gx := -(0.775 * _canopy_w(canopy, gz) - 0.05)
	var gy := _canopy_top(canopy, gz) - 0.09
	for e in [-0.11, 0.11]:
		_strut(P, Vector3(gx, gy + 0.03, gz + e), Vector3(gx + 0.025, gy, gz + e), 0.014)
	_strut(P, Vector3(gx + 0.025, gy, gz - 0.11), Vector3(gx + 0.025, gy, gz + 0.11), 0.016)
	# Seat belts hanging on the pillar behind each seat, a buckle at the seat's inner side, headrest posts.
	var up := Vector3(0, 0.96, -0.29).normalized()
	for sx in ([dx] if single else [dx, -dx]):
		var side := signf(sx) if sx != 0.0 else 1.0
		var x := side * (hw - 0.035)
		var top := Vector3(x, minf(eye.y - 0.02, sill + 0.42), ez - 0.5)
		var low := Vector3(x, sf + 0.12, ez - 0.62)
		var d := (low - top).normalized()
		var across := Vector3(1, 0, 0).cross(d).normalized()
		_obox(P, Transform3D(Basis(Vector3(1, 0, 0) * 0.004 / 0.004, across, d).orthonormalized(), (top + low) / 2.0),
			Vector3(0.005, 0.045, (low - top).length()))
		_cbox(M, _xf(top + Vector3(-0.01 * side, 0.0, 0.0)), Vector3(0.02, 0.05, 0.04), 0.008)
		_cbox(M, _xf(Vector3(sx - 0.27 * side, sf + 0.13, ez - 0.28)), Vector3(0.03, 0.06, 0.04), 0.01)
		_cbox(P, _xf(Vector3(sx - 0.27 * side, sf + 0.09, ez - 0.3)), Vector3(0.025, 0.08, 0.03), 0.008)
		var base := Vector3(sx, sf + 0.1, ez - 0.4)
		for px in [-0.055, 0.055]:
			_strut(M, base + up * 0.56 + Vector3(px, 0, 0), base + up * 0.61 + Vector3(px, 0, 0), 0.01)
	# Doors: a pull handle, a map pocket low down, a lit strip along the armrest's top.
	for sd in [-1.0, 1.0]:
		var x: float = hw * sd
		var hy := sf + 0.36
		for e in [ez + 0.16, ez + 0.32]:
			_strut(M, Vector3(x - 0.012 * sd, hy, e), Vector3(x - 0.05 * sd, hy, e), 0.014)
		_strut(M, Vector3(x - 0.05 * sd, hy, ez + 0.16), Vector3(x - 0.05 * sd, hy, ez + 0.32), 0.018)
		_cbox(P, _xf(Vector3(x - 0.035 * sd, floor_y + 0.2, ez + 0.3)), Vector3(0.05, 0.1, 0.46), 0.012)
		_cbox(S, _xf(Vector3(x - 0.06 * sd, floor_y + 0.255, ez + 0.3)), Vector3(0.012, 0.012, 0.46), 0.004)
		_obox(G, _xf(Vector3(x - 0.08 * sd, sf + 0.265, ez)), Vector3(0.004, 0.004, 0.6))


## The decal sheet, made once: a SubViewport drawn a single time, kept under the first cabin's shell.
static func _decal_sheet(shell: Node3D) -> Texture2D:
	if _sheet == null or not is_instance_valid(_sheet):
		var vp := SubViewport.new()
		vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # viewports start ON (main.gd)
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


## The z where the glasshouse's top first reaches height y, going back from the nose (where the windscreen is at y).
static func _z_at_top(canopy: Array, y: float) -> float:
	for i in canopy.size() - 1:
		var a: Array = canopy[i]
		var b: Array = canopy[i + 1]
		if float(a[3]) <= y and float(b[3]) >= y:
			return lerpf(a[0], b[0], (y - float(a[3])) / maxf(float(b[3]) - float(a[3]), 0.001))
	return float(canopy[0][0])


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


## The cabin of a road car, worked out from its recipe (the glasshouse and the body): eye, seat, dash, width.
## A recipe may override any key with its own "cabin" dictionary.
static func auto(spec: Dictionary) -> Dictionary:
	var canopy: Array = spec["canopy"]
	var body: Array = spec["body"]
	var front: float = float(canopy[0][0]) - 0.03
	var sill: float = float(canopy[0][2])
	var roof := 0.0
	for row in canopy:
		roof = maxf(roof, float(row[3]))
	# Rear: where the glasshouse is no longer 0.3 m tall over the sill.
	var rear: float = float(canopy[canopy.size() - 1][0])
	for i in canopy.size() - 1:
		var ha: float = float(canopy[i][3]) - sill
		var hb: float = float(canopy[i + 1][3]) - sill
		if ha >= 0.3 and hb < 0.3:
			rear = lerpf(canopy[i][0], canopy[i + 1][0], (ha - 0.3) / maxf(ha - hb, 0.001))
			break
	var ez := front - 1.36
	rear = minf(maxf(rear, ez - 1.0), ez - 0.7)           # room behind the seats, but a partition, not a hall
	var eye_y := sill + 0.55 * (roof - sill)
	var cw := _canopy_w(canopy, ez)
	var single := cw < 0.6
	var dx := 0.0 if single else clampf(0.48 * cw, 0.27, 0.5)
	var floor_y := _body_at(body, ez, 2) + 0.04
	var out := {
		"eye": Vector3(dx, eye_y, ez), "dx": dx, "single": single, "front": front, "rear": rear, "sill": sill,
		"roof": roof, "floor": floor_y, "seat": maxf(floor_y, eye_y - 0.7), "width": 0.9 * _body_at(body, ez, 1),
		"fov": 68.0, "pitch": -0.24 if eye_y - 0.45 > sill + 0.02 else -0.13,   # a tall cab looks down over its raised dash
	}
	var given = spec.get("cabin", {})
	if given is Dictionary:
		out.merge(given, true)
	return out


## A body column (1 half width, 2 floor, 3 shoulder, 4 top) at z, straight between stations.
static func _body_at(body: Array, z: float, col: int) -> float:
	for i in body.size() - 1:
		var a: Array = body[i]
		var b: Array = body[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			return lerpf(a[col], b[col], (float(a[0]) - z) / maxf(float(a[0]) - float(b[0]), 0.001))
	return float(body[0][col]) if z > float(body[0][0]) else float(body[body.size() - 1][col])


## The opening cut in the body's deck under the glass, in top view (x, z): the canopy's sills, a little in,
## between the cabin's front and rear. Outside the glass the deck stays whole.
static func deck_hole(canopy: Array, c: Dictionary) -> PackedVector2Array:
	var front: float = c.get("front", 1.02)
	var rear: float = maxf(c.get("rear", -1.02), float(canopy[canopy.size() - 1][0]) + 0.05)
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


static func _screen(car, w, shell: Node3D, mode: String, px: Vector2i, at: Vector3, size: Vector2, n: Vector3, up: Vector3) -> void:
	var vp := SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # viewports start ON (main.gd)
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
	var x := up.cross(n).normalized()
	mi.transform = Transform3D(Basis(x, n.cross(x), n), at)   # the quad's front (+z) faces along n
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
