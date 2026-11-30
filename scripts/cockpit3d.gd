extends RefCounted
## The aircraft cockpit as a 3D model (30 Nov 2026), the way the road cars have cabins (cabin.gd): a glareshield
## and an angled instrument panel in front of the pilot with three live screens on it (radar, the centre
## instruments, craft status: cockpit.gd draws each into a SubViewport), side consoles with buttons and a
## throttle, and the geodesic canopy frame as real struts on a dome round the eye. The green head-up display
## stays a flat layer on the glass (cockpit.gd, part "hud", hosted by flight_hud.gd).
## Built in the craft's shell, so it rolls with the attitude. Shown only in the cockpit view, and while it is the
## craft's own body is hidden (the centre screen's panel, cockpit.gd, switches both): the panel stands where the
## hull's deck is, as the old flat dash covered it.
## Laid out from the eye: the camera looks along +z, +x is screen left. No random numbers.

const Cabin := preload("res://scripts/cabin.gd")
const PitPanel := preload("res://scripts/cockpit.gd")
const FOV := 78.0
const DOME := 0.92            # m from the eye to the canopy frame

static func build(car, w, eye: Vector3, glow: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Cockpit3D"
	car.shell.add_child(root)
	var parts := {
		"panel": [Cabin._tex_mat(w, "panel"), SurfaceTool.new()],
		"suede": [Cabin._tex_mat(w, "suede"), SurfaceTool.new()],
		"metal": [Cabin._tex_mat(w, "metal"), SurfaceTool.new()],
		"frame": [w.mat(Cabin._flat("frame", Color(0.07, 0.075, 0.09))), SurfaceTool.new()],
		"edge": [w.mat(Cabin._flat("edge", Color(0.3, 0.32, 0.38))), SurfaceTool.new()],
		"amber": [w.mat(Cabin._flat("amber", Color(1.0, 0.68, 0.2)), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
		"yellow": [w.mat(Cabin._flat("yellow", Color(0.95, 0.85, 0.3)), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
		"glow": [w.mat(Cabin._flat("glow", glow), Vector2.ONE, Color.WHITE, 1.0), SurfaceTool.new()],
		"key": [w.mat(Cabin._flat("key", Color(0.26, 0.28, 0.35))), SurfaceTool.new()],
		"decal": [w.mat(Cabin._decal_sheet(car.shell), Vector2.ONE, Color.WHITE, 0.35), SurfaceTool.new()],
	}
	for k in parts:
		parts[k][1].begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[k][0].set_shader_parameter("ambient", Vector3(0.56, 0.54, 0.64))
	var P: SurfaceTool = parts["panel"][1]
	var S: SurfaceTool = parts["suede"][1]
	var M: SurfaceTool = parts["metal"][1]
	var F: SurfaceTool = parts["frame"][1]
	var E: SurfaceTool = parts["edge"][1]
	var A: SurfaceTool = parts["amber"][1]
	var Y: SurfaceTool = parts["yellow"][1]
	var G: SurfaceTool = parts["glow"][1]
	var K: SurfaceTool = parts["key"][1]
	var DC: SurfaceTool = parts["decal"][1]

	# --- glareshield and instrument panel --------------------------------------------------
	# Three panel sections: the centre one square to the pilot, the two side ones swung 15 degrees in toward him
	# (a wraparound panel). The screens' middles sit about 28 degrees under the line of sight, 0.6 m out, where the
	# old flat dash had them; every face leans back 20 degrees. Each screen is sunk under its own hood.
	var c := eye + Vector3(0.0, -0.29, 0.55)                 # the centre face's middle
	var tilt := deg_to_rad(20.0)                              # local: x across, y up the face, z into the panel
	var face_basis := Basis(Vector3.RIGHT, Vector3(0.0, cos(tilt), sin(tilt)), Vector3(0.0, -sin(tilt), cos(tilt)))
	var up: Vector3 = face_basis.y
	var n: Vector3 = -face_basis.z                            # facing the pilot
	var t_pt := c + up * 0.135                                # top of the faces
	var top := t_pt.y + 0.05                                  # the glareshield's top
	var tz := t_pt.z - 0.02                                   # its lip
	var half := 0.8
	# Glareshield over the centre section: suede, a rolled lip, a raised hood with cheeks, a carbon strip on the lip.
	Cabin._extrude(S, [Vector2(tz + 0.6, top - 0.03), Vector2(tz + 0.03, top), Vector2(tz - 0.015, top - 0.015),
		Vector2(tz - 0.01, top - 0.05), Vector2(tz + 0.6, top - 0.09)], -half, half)
	Cabin._extrude(S, [Vector2(tz + 0.45, top + 0.0), Vector2(tz + 0.02, top + 0.04), Vector2(tz - 0.035, top + 0.034),
		Vector2(tz - 0.03, top + 0.005)], -0.21, 0.21)
	for sd in [-1.0, 1.0]:
		Cabin._cbox(S, Cabin._xf(Vector3(0.215 * sd, top - 0.01, tz + 0.03)), Vector3(0.026, 0.09, 0.13), 0.01)
	Cabin._plate(DC, Vector3(0.0, top + 0.02, tz - 0.039), Vector3(0, 0.25, -1), Vector3.UP, Vector2(0.4, 0.02), "carbon")
	Cabin._obox(G, Transform3D(face_basis, t_pt - up * 0.012 + n * 0.004), Vector3(0.36, 0.004, 0.003))   # lit seam

	# The sections: [pivot, yaw, u from, u to, screen part, screen u, screen v, screen size, pixels].
	var sections := [
		[c, 0.0, -0.2, 0.2, "centre", 0.0, -0.02, Vector2(0.31, 0.235), Vector2i(640, 480)],
		[c + Vector3(0.2, 0, 0), deg_to_rad(15.0), 0.0, 0.6, "radar", 0.21, 0.0, Vector2(0.28, 0.15), Vector2i(640, 336)],
		[c + Vector3(-0.2, 0, 0), deg_to_rad(-15.0), -0.6, 0.0, "status", -0.21, 0.0, Vector2(0.28, 0.15), Vector2i(640, 336)],
	]
	var centre_panel: Control = null
	for sec in sections:
		var xf := Transform3D(Basis(Vector3.UP, sec[1]) * face_basis, sec[0])
		var u0: float = sec[2]
		var u1: float = sec[3]
		var b := xf.basis
		var at_l := func(u: float, v: float, w: float) -> Vector3:   # local u across, v up the face, w into the panel
			return xf * Vector3(u, v, w)
		# The section's body: a deep chamfered block, its face at w = 0, running down out of sight.
		Cabin._cbox(P, Transform3D(b, at_l.call((u0 + u1) / 2.0, -0.16, 0.24)), Vector3(u1 - u0, 0.6, 0.4), 0.012)   # face at w = 0.04
		# A suede cap along its top, so the swung-in sides close under the glareshield.
		Cabin._cbox(S, Transform3D(b, at_l.call((u0 + u1) / 2.0, 0.15, 0.08)), Vector3(u1 - u0 + 0.01, 0.03, 0.2), 0.01)
		# The screen, sunk 4 cm into a hooded bezel: a frame, a lid and two cheeks standing proud of the face.
		var su: float = sec[5]
		var sv: float = sec[6]
		var size: Vector2 = sec[7]
		var sink := 0.04
		for e in [[0.0, 1.0], [0.0, -1.0], [1.0, 0.0], [-1.0, 0.0]]:   # bezel: a frame standing proud round the well
			var horiz: bool = e[0] == 0.0
			var bar := Vector3(size.x + 0.05, 0.025, 0.02) if horiz else Vector3(0.025, size.y + 0.05, 0.02)
			Cabin._cbox(K, Transform3D(b, at_l.call(su + e[0] * (size.x / 2.0 + 0.0125), sv + e[1] * (size.y / 2.0 + 0.0125), -0.002)), bar, 0.006)
		Cabin._cbox(F, Transform3D(b, at_l.call(su, sv + size.y / 2.0 + 0.006, sink / 2.0 - 0.02)), Vector3(size.x + 0.012, 0.012, sink), 0.003)   # well walls
		Cabin._cbox(F, Transform3D(b, at_l.call(su, sv - size.y / 2.0 - 0.006, sink / 2.0 - 0.02)), Vector3(size.x + 0.012, 0.012, sink), 0.003)
		for sd in [-1.0, 1.0]:
			Cabin._cbox(F, Transform3D(b, at_l.call(su + sd * (size.x / 2.0 + 0.006), sv, sink / 2.0 - 0.02)), Vector3(0.012, size.y + 0.012, sink), 0.003)
		Cabin._cbox(P, Transform3D(b, at_l.call(su, sv + size.y / 2.0 + 0.03, -0.045)), Vector3(size.x + 0.07, 0.014, 0.09), 0.005)   # hood lid
		for sd in [-1.0, 1.0]:
			Cabin._cbox(P, Transform3D(b, at_l.call(su + sd * (size.x / 2.0 + 0.03), sv + 0.01, -0.035)), Vector3(0.014, size.y + 0.06, 0.07), 0.005)
		var panel := _screen(car, w, root, sec[4], sec[8], at_l.call(su, sv, sink - 0.02), size, -b.z, b.y)
		if sec[4] == "centre":
			centre_panel = panel
			# Switch labels and a warning plate under the centre screen.
			Cabin._plate(DC, at_l.call(0.0, sv - size.y / 2.0 - 0.06, -0.002), -b.z, b.y, Vector2(0.26, 0.032), "switches")
			for i in 5:
				Cabin._cbox(M, Transform3D(b, at_l.call(-0.1 + 0.05 * float(i), sv - size.y / 2.0 - 0.1, -0.012)), Vector3(0.03, 0.02, 0.02), 0.004)
		else:
			# Soft keys under the side screen, and a grille beside it toward the outer edge.
			for i in 6:
				var ku: float = su + (float(i) - 2.5) * 0.045
				Cabin._cbox(A if i % 3 == 0 else K, Transform3D(b, at_l.call(ku, sv - size.y / 2.0 - 0.06, -0.008)), Vector3(0.03, 0.012, 0.014), 0.003)
			var gu: float = su + signf(su) * (size.x / 2.0 + 0.1)
			Cabin._plate(DC, at_l.call(gu, sv, -0.002), -b.z, b.y, Vector2(0.09, 0.09), "grille")
			Cabin._plate(DC, at_l.call(su, sv - size.y / 2.0 - 0.11, -0.002), -b.z, b.y, Vector2(0.2, 0.05), "warning")
	centre_panel.set_meta("root", root)
	# Posts where the sections meet: they close the joints and frame the centre screen.
	for sd in [-1.0, 1.0]:
		var post := Transform3D(face_basis, c + Vector3(0.2 * sd, 0, 0))
		Cabin._cbox(P, Transform3D(post.basis, post * Vector3(0.0, -0.15, 0.17)), Vector3(0.06, 0.62, 0.42), 0.015)
		Cabin._cbox(M, Transform3D(post.basis, post * Vector3(0.0, -0.15, -0.045)), Vector3(0.012, 0.56, 0.006), 0.002)   # a metal inlay

	# --- cockpit sills and side consoles, reaching forward into the lower corners of the view --------------
	for sd in [-1.0, 1.0]:
		# Sill: a long padded rail along the canopy's edge, with a carbon top and a lit strip on its inner face.
		var sx: float = 0.6 * sd
		var sy := eye.y - 0.33
		Cabin._cbox(P, Cabin._xf(Vector3(sx, sy - 0.05, eye.z + 0.05)), Vector3(0.12, 0.14, 1.1), 0.02)
		Cabin._cbox(S, Cabin._xf(Vector3(sx, sy + 0.03, eye.z + 0.05)), Vector3(0.13, 0.03, 1.1), 0.012)
		Cabin._plate(DC, Vector3(sx, sy + 0.046, eye.z + 0.05), Vector3.UP, Vector3.BACK, Vector2(0.08, 0.9), "carbon")
		Cabin._obox(G, Cabin._xf(Vector3(sx - 0.061 * sd, sy - 0.03, eye.z + 0.05)), Vector3(0.003, 0.005, 1.0))
		# Console below the sill: a block with buttons, toward the panel.
		var cx: float = 0.5 * sd
		var cy := eye.y - 0.46
		Cabin._cbox(P, Cabin._xf(Vector3(cx, cy, eye.z + 0.2), Vector3(0.0, 0.0, -0.12 * sd)), Vector3(0.18, 0.1, 0.62), 0.02)
		var tones := [K, A, Y, K, A]
		for i in 5:
			Cabin._cbox(tones[i], Cabin._xf(Vector3(cx - 0.01 * sd, cy + 0.056, eye.z + 0.42 - float(i) * 0.07), Vector3(0.0, 0.0, -0.12 * sd)), Vector3(0.07, 0.012, 0.045), 0.005)
		if sd > 0.0:   # throttle on the pilot's left: a slotted quadrant, a lever with a lit knob
			Cabin._cbox(F, Cabin._xf(Vector3(cx, cy + 0.055, eye.z - 0.05)), Vector3(0.05, 0.01, 0.2), 0.003)
			var lever := Cabin._xf(Vector3(cx, cy + 0.13, eye.z - 0.03), Vector3(-0.35, 0.0, 0.0))
			Cabin._obox(M, lever, Vector3(0.018, 0.17, 0.018))
			Cabin._cbox(P, Transform3D(lever.basis, lever * Vector3(0.0, 0.1, 0.0)), Vector3(0.05, 0.05, 0.07), 0.012)
			Cabin._obox(A, Transform3D(lever.basis, lever * Vector3(0.0, 0.127, 0.0)), Vector3(0.025, 0.003, 0.025))
		else:          # switch block on the right
			for i in 3:
				var sw := Cabin._xf(Vector3(cx - 0.04 + float(i) * 0.04, cy + 0.07, eye.z - 0.02), Vector3(-0.4, 0.0, 0.0))
				Cabin._obox(M, sw, Vector3(0.008, 0.04, 0.008))
				Cabin._cbox([K, A, Y][i], Transform3D(sw.basis, sw * Vector3(0, 0.022, 0)), Vector3(0.016, 0.012, 0.016), 0.003)

	# --- canopy frame: the geodesic pattern laid on a dome round the eye --------------------
	# The nodes are where the old pixel-art frame had them on screen, pushed out along those view rays,
	# so the view from the seat keeps its shape; now the struts have depth and catch the light.
	var mid := Vector2(159.5, 178.0)
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for i in 6:
		var a := deg_to_rad(36.0 * float(i))
		outer.append(_ray(eye, mid + Vector2(cos(a), -sin(a)) * 172.0, DOME * 1.08))
	for i in 5:
		var a := deg_to_rad(18.0 + 36.0 * float(i))
		inner.append(_ray(eye, mid + Vector2(cos(a), -sin(a)) * 118.0, DOME))
	var struts: Array = []
	for i in 5:
		struts.append([outer[i], outer[i + 1]])
		struts.append([outer[i], inner[i]])
		struts.append([outer[i + 1], inner[i]])
		if i < 4:
			struts.append([inner[i], inner[i + 1]])
	struts.append([inner[0], _ray(eye, Vector2(286, 166), DOME * 0.8)])   # the inner ring's feet, down into the coaming
	struts.append([inner[4], _ray(eye, Vector2(33, 166), DOME * 0.8)])
	for st in struts:
		_bar(F, E, st[0], st[1], eye, 0.026)
	for node in inner + outer:
		var face := (eye - node).normalized()
		var xf := Transform3D(Basis.looking_at(-face, Vector3.UP), node)
		Cabin._cbox(F, xf, Vector3(0.06, 0.06, 0.035), 0.014)
		Cabin._cbox(A, Transform3D(xf.basis, node + face * 0.019), Vector3(0.022, 0.022, 0.004), 0.004)
	# A lamp on the top bar.
	var lamp := (outer[2] + outer[3]) / 2.0
	var lf := (eye - lamp).normalized()
	var lxf := Transform3D(Basis.looking_at(-lf, Vector3.UP), lamp + lf * 0.02)
	Cabin._cbox(F, lxf, Vector3(0.11, 0.04, 0.03), 0.01)
	Cabin._cbox(A, Transform3D(lxf.basis, lamp + lf * 0.037), Vector3(0.09, 0.022, 0.006), 0.005)

	for k in parts:
		var st: SurfaceTool = parts[k][1]
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = parts[k][0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.visible = false
	return root


## The point `dist` from the eye along the view ray through a point of the old 320 x 240 layout.
static func _ray(eye: Vector3, p: Vector2, dist: float) -> Vector3:
	var t := tan(deg_to_rad(FOV) / 2.0)
	var dx := (p.x - 160.0) / 120.0 * t
	var dy := (120.0 - p.y) / 120.0 * t
	return eye + Vector3(-dx, dy, 1.0).normalized() * dist     # screen right is -x in the shell


## A frame member: a dark square bar, with a lit strip along the edge that faces up and in.
static func _bar(st: SurfaceTool, lit: SurfaceTool, a: Vector3, b: Vector3, eye: Vector3, t: float) -> void:
	Cabin._strut(st, a, b, t)
	var mid := (a + b) / 2.0
	var along := (b - a).normalized()
	var to_eye := (eye - mid).normalized()
	var side := along.cross(to_eye).normalized()
	if side.y < 0.0:
		side = -side
	var off := side * (t * 0.42) + to_eye * (t * 0.42)
	Cabin._strut(lit, a + off, b + off, t * 0.22)


## A live screen: a SubViewport with cockpit.gd drawing one panel, shown on a quad facing `n`.
static func _screen(car, w, root: Node3D, part: String, px: Vector2i, at: Vector3, size: Vector2, n: Vector3, up: Vector3) -> Control:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var draw: Control = PitPanel.new()
	draw.part = part
	draw.craft = car
	draw.size = Vector2(px)
	vp.add_child(draw)
	car.shell.add_child(vp)            # outside `root`, so hiding the cockpit does not stop the drawing code
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = w.mat(vp.get_texture(), Vector2.ONE, Color.WHITE, 1.0)
	var x := up.cross(n).normalized()
	mi.transform = Transform3D(Basis(x, n.cross(x), n), at)   # the quad's front (+z) faces along n
	root.add_child(mi)
	return draw
