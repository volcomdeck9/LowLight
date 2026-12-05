extends Node3D
## Overhead sign gantries on the highways (2 Dec 2026, "feels real"): a steel truss across the deck on two legs that
## stand outside the barriers, a direction panel over the lanes it speaks to, small lamps over the panel.
## Placed from roads.gd's planned routes: before every exit (a route that `diverge`s from it or a slip road that
## `merge`s into it) two gantries, LEAD metres and twice that before the junction, over the half of the carriageway
## whose traffic can take it (right-hand traffic: the side the junction is on); and approach signs before the end of
## the routes that run into a district. Panels carry an arrow, an exit numeral, the place name (names the game already
## uses, in plain English) and a line of invented script; nothing is a real brand.
## No random numbers (hashes only), no shared RNG. Built after roads.gd `build()`; `light()` after the light pool is
## complete. Legs are solid (they stand outside the barriers, so only something airborne meets them); the truss and
## panels are not. traffic.gd is untouched (gantries are above the lanes: the panel's underside is CLEAR over the deck).
## Its own materials (ps1.gdshader), lit from the island's pool by island._light_materials.

const Paint := preload("res://scripts/sign_paint.gd")
const Doors := preload("res://scripts/doors.gd")

const ROUTES := ["ring", "east bridge", "east bridge off", "arterial south stub", "north spur stub", "north bridge", "kiln link"]
## Where each exit leads, by the route that leaves.
const PLACES := {
	"east bridge": "SALTFLATS",
	"north bridge": "KILN STACK",
	"east bridge off": "SALTFLATS",       # (4 Dec 2026) the ramps off at each junction
	"north bridge off": "KILN STACK",
	"kiln link off": "KILN STACK",
	"south spur off": "SOUTHSHORE",
	"north ramp": "CROWN",
	"harbour ramp": "HARBOUR",
	"south ramp": "THE DOCKS",
	"west ramp": "TALLOW WARD",
	"heights road": "HEIGHTS",
	"flats west ramp": "SALTFLATS",
	"knot flyover": "THE KNOT",
	"kiln link": "KILN STACK",
}
## Approach signs before a route's end: route -> name.
const ENDS := {"north bridge": "KILN MIDLINE", "kiln link": "KILN MIDLINE", "arterial south stub": "SALTFLATS"}
const LEAD := 170.0           # gantries this far before the junction and twice that (or 0.55 and 1.5 times it)
const CLEAR := 5.8            # the panel's underside over the deck
const PANEL_H := 2.6
const LEG_OUT := 0.85         # legs stand this far outside the deck's edge (the barrier is 0.5 wide)
const LEG := 0.42
const TOP := 8.9              # the truss's top chord over the deck
const MIN_GAP := 90.0         # gantries on one route stay this far apart

var w
var roads
var gantries: Array = []      # {"route", "s", "dir", "centre", "legs": [Vector3, Vector3], "name"}
var _meshes: Array = []       # [MeshInstance3D, centre]
var _mats: Array = []
var _tex := {}
var _steel: ShaderMaterial
var _lamp: ShaderMaterial
var _body: StaticBody3D


func build(world) -> void:
	w = world
	roads = w.roads
	if roads == null or OS.get_environment("LOWLIGHT_GANTRIES") == "off":
		return
	name = "Gantries"
	_steel = _material(Doors.steel(), Vector2(1, 1), Color(0.62, 0.64, 0.66))
	var lamp_img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	lamp_img.fill(Color(1.0, 0.95, 0.85, 0.0))      # alpha 0: self-lit
	_lamp = _material(ImageTexture.create_from_image(lamp_img), Vector2.ONE, Color(1, 1, 1), 1.0)
	_body = StaticBody3D.new()
	_body.name = "GantryLegs"
	add_child(_body)
	for pname in ROUTES:
		var r: Dictionary = roads.route(pname)
		if r.is_empty():
			continue
		var exits := _exits(r)
		var n := 0
		for ex in exits:
			n += 1
			var made := 0
			for k in [1.0, 2.0, 0.55, 1.5]:
				if made < 2 and _try(r, float(ex["s"]) - float(ex["dir"]) * LEAD * k, int(ex["dir"]), str(ex["name"]), n, ex["arrow"], int(ex["side"])):
					made += 1
		if ENDS.has(pname) and not bool(r["closed"]):
			var length: float = r["length"]
			var made := 0
			for k in [1.3, 2.4, 0.6]:
				if made < 2 and _try(r, length - LEAD * k, 1, str(ENDS[pname]), 0, "up", 1):
					made += 1
	if OS.get_environment("LOWLIGHT_GANTRY_STATS") != "":
		for g in gantries:
			print("GANTRY %s s=%.0f dir=%d %s at %s" % [g["route"], g["s"], g["dir"], g["name"], str(g["centre"].snappedf(0.1))])
		print("GANTRIES: %d" % gantries.size())


## The exits along route `r`: [{"s", "dir" (+1: traffic going along s takes it), "name", "arrow"}], by s.
func _exits(r: Dictionary) -> Array:
	var out: Array = []
	for c: Dictionary in roads.routes:
		var spec: Dictionary = c["spec"]
		var cname := str(c["name"])
		if not PLACES.has(cname):
			continue
		var at := Vector3.INF
		var heading := Vector3.ZERO           # which way the traffic that takes it is going where it leaves
		var pos: PackedVector3Array = c["pos"]
		if pos.size() < 8:
			continue
		if str(spec.get("diverge", "")) == str(r["name"]):
			at = pos[0]
			heading = pos[6] - pos[0]
		elif str(spec.get("merge", "")) == str(r["name"]):
			at = pos[pos.size() - 1]
			heading = pos[pos.size() - 1] - pos[pos.size() - 7]
		if at == Vector3.INF:
			continue
		var k: int = roads._nearest(r, at)
		var p: Vector3 = (r["pos"] as PackedVector3Array)[k]
		var rt: Vector3 = (r["right"] as PackedVector3Array)[k]
		var nk: int = mini(k + 1, (r["pos"] as PackedVector3Array).size() - 1)
		var tangent: Vector3 = (r["pos"] as PackedVector3Array)[nk] - (r["pos"] as PackedVector3Array)[maxi(k - 1, 0)]
		var side := signf((at - p).dot(rt))     # +1: the junction is on the right of a driver going along +s
		if side == 0.0:
			side = 1.0
		var dir := signf(Vector3(heading.x, 0, heading.z).dot(Vector3(tangent.x, 0, tangent.z)))
		if dir == 0.0:
			dir = side
		out.append({"s": (r["s"] as PackedFloat32Array)[k], "dir": int(dir), "side": int(side), "name": PLACES[cname],
			"arrow": "upright" if side * dir > 0.0 else "upleft"})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) < float(b["s"]))
	return out


## A gantry at `s` on `r` for traffic going `dir` along it, if the spot is clear: on the route, not where another deck
## runs alongside at the same level (a merge or diverge taper, where there is no barrier), nothing low overhead, away
## from cable-stayed towers and the other gantries. Nudged to the middle between two of the route's lamps.
func _try(r: Dictionary, s: float, dir: int, place: String, num: int, arrow: String, side: int) -> bool:
	var why := _try_one(r, s, dir, place, num, arrow, side)
	if why != "" and OS.get_environment("LOWLIGHT_GANTRY_STATS") != "":
		print("GANTRY skipped %s s=%.0f: %s" % [r["name"], s, why])
	return why == ""


func _try_one(r: Dictionary, s: float, dir: int, place: String, num: int, arrow: String, side: int) -> String:
	var length: float = r["length"]
	if bool(r["closed"]):
		s = fposmod(s, length)
	elif s < 30.0 or s > length - 20.0:
		return "off the route"
	var spacing: float = r["spec"].get("lamps", 0.0)
	if spacing > 0.0:
		s = (floorf(s / spacing) + 0.5) * spacing
	for g in gantries:
		if g["route"] == r["name"] and absf(float(g["s"]) - s) < MIN_GAP:
			return "near another"
	var mid: Transform3D = roads.lane_pose(r, s, 0.0)
	var k: int = clampi(int(s / float(r["step"])), 0, (r["half"] as PackedFloat32Array).size() - 1)
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var idx: int = roads.routes.find(r)
	var legs: Array = []
	for e in [-1.0, 1.0]:
		var pose: Transform3D = roads.lane_pose(r, s, e * (half + LEG_OUT) / half)
		var p: Vector3 = pose.origin
		# Another deck at about this level where the leg would stand: a taper or a parallel road, no barrier there.
		var other: float = roads.deck_height(p, 1.5, idx)
		if not is_nan(other) and absf(other - p.y) < 4.0:
			return "deck alongside"
		legs.append(p)
	# Nothing overhead lower than the truss (a deck crossing above).
	for t in [-0.8, 0.0, 0.8]:
		var q: Vector3 = mid.origin + mid.basis.x * half * t
		var over: float = roads.deck_height(Vector3(q.x, q.y + TOP + 2.0, q.z), 2.0, idx)
		if not is_nan(over) and over > q.y + 1.0 and over < q.y + TOP + 4.0:
			return "deck overhead"
	for tw in r["spec"].get("towers", []):
		if Vector2(mid.origin.x, mid.origin.z).distance_to(tw) < 40.0:
			return "tower"
	_build_one(r, s, dir, side, place, num, arrow, mid, half, legs)
	gantries.append({"route": r["name"], "s": s, "dir": dir, "centre": mid.origin, "legs": legs, "name": place})
	return ""


func _build_one(_r: Dictionary, _s: float, dir: int, side: int, place: String, num: int, arrow: String, mid: Transform3D,
		half: float, legs: Array) -> void:
	var st_steel := SurfaceTool.new()
	st_steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lamp := SurfaceTool.new()
	st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up: Vector3 = mid.basis.y
	var rt: Vector3 = mid.basis.x                       # lane_pose's x: the left of a driver going along +s
	var fw: Vector3 = mid.basis.z                       # along the route (+s)
	var face: Vector3 = -fw * float(dir)                # the panel faces the traffic coming at it
	var span := 2.0 * (half + LEG_OUT)
	# Legs: from under the slab's edge up to the truss, a foot plate bolted to the deck's side.
	for p: Vector3 in legs:
		var foot: Vector3 = p - up * 1.0
		var top: Vector3 = p + up * (TOP + 0.3)
		_box(st_steel, (foot + top) / 2.0, Basis(rt, up, fw), Vector3(LEG, foot.distance_to(top), LEG))
		_box(st_steel, foot + up * 0.15, Basis(rt, up, fw), Vector3(0.9, 0.3, 0.9))
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(LEG + 0.1, foot.distance_to(top), LEG + 0.1)
		cs.shape = shape
		cs.transform = Transform3D(Basis(rt, up, fw), (foot + top) / 2.0)
		_body.add_child(cs)
	# The truss: two chords front and back at top and bottom, verticals and diagonals between.
	var c0: Vector3 = mid.origin
	var lo := CLEAR + PANEL_H - 0.4
	for zz in [-0.45, 0.45]:
		for yy in [lo, TOP]:
			_box(st_steel, c0 + up * yy + fw * zz, Basis(rt, up, fw), Vector3(span, 0.16, 0.16))
	var bays := maxi(4, int(span / 2.6))
	for b in bays + 1:
		var x := -span / 2.0 + span * float(b) / float(bays)
		for zz in [-0.45, 0.45]:
			_box(st_steel, c0 + rt * x + up * (lo + TOP) / 2.0 + fw * zz, Basis(rt, up, fw), Vector3(0.1, TOP - lo, 0.1))
			if b < bays:
				var x1 := -span / 2.0 + span * float(b + 1) / float(bays)
				var a: Vector3 = c0 + rt * x + up * lo + fw * zz
				var e: Vector3 = c0 + rt * x1 + up * TOP + fw * zz
				if b % 2 == 1:
					a = c0 + rt * x + up * TOP + fw * zz
					e = c0 + rt * x1 + up * lo + fw * zz
				_beam(st_steel, a, e, 0.08)
		_box(st_steel, c0 + rt * x + up * TOP, Basis(rt, up, fw), Vector3(0.08, 0.08, 0.9))
	# The panel over the lanes of the traffic it speaks to (the right-hand half for that traffic), and its lamps.
	var lane_side := float(side)                       # over the half of the deck the junction is on
	var pw := minf(half - 1.4, 9.0)
	var pc: Vector3 = c0 - rt * lane_side * (half * 0.5 + 0.3) + up * (CLEAR + PANEL_H / 2.0) + face * 0.62
	var key := "%s|%d|%s" % [place, num, arrow]
	if not _tex.has(key):
		_tex[key] = _material(_panel_tex(place, num, arrow, key), Vector2.ONE, Color(1, 1, 1))
	var mat_panel: ShaderMaterial = _tex[key]
	var st_panel := SurfaceTool.new()
	st_panel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pr: Vector3 = -face.cross(up).normalized()      # left to right as the driver sees it
	_quad(st_panel, pc, pr, up, pw, PANEL_H, face)
	# The panel's back and edges in steel.
	_box(st_steel, pc - face * 0.08, Basis(pr, up, face), Vector3(pw + 0.12, PANEL_H + 0.12, 0.12))
	for lx in [-0.33, 0.0, 0.33]:
		var arm: Vector3 = pc + pr * pw * lx + up * (PANEL_H / 2.0 + 0.35)
		_beam(st_steel, arm - face * 0.1, arm + face * 0.55, 0.05)
		_box(st_lamp, arm + face * 0.6 - up * 0.06, Basis(pr, up, face), Vector3(0.36, 0.08, 0.16))
		w.island._light(arm + face * 1.4 - up * 0.6, Color(0.95, 0.92, 0.85), 0.32)
	_add(st_steel, _steel, c0)
	_add(st_lamp, _lamp, c0)
	_add(st_panel, mat_panel, c0)


## The panel's picture (512 x 256): a slate-green ground, a pale border, the arrow, an exit numeral in a tab, the
## place name, a line of invented script under it. Legend pixels have alpha 0 (self-lit), the ground is lit by lamps.
func _panel_tex(place: String, num: int, arrow: String, seed_text: String) -> ImageTexture:
	var img := Image.create(512, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.15, 0.21, 0.19, 1.0))
	var ink := Color(0.86, 0.88, 0.84, 0.0)
	for k in 4:
		Paint._rect(img, Rect2i(8 + k, 8 + k, 496 - 2 * k, 1), ink)
		Paint._rect(img, Rect2i(8 + k, 247 - k, 496 - 2 * k, 1), ink)
		Paint._rect(img, Rect2i(8 + k, 8 + k, 1, 240 - 2 * k), ink)
		Paint._rect(img, Rect2i(503 - k, 8 + k, 1, 240 - 2 * k), ink)
	Paint.arrow(img, Vector2i(28, 74), 108, arrow, ink)
	if num > 0:
		# The exit tab: a pale box, the numeral cut out of it (the ground colour, lit).
		Paint._rect(img, Rect2i(380, 22, 108, 54), ink)
		Paint.text(img, Vector2i(434 - Paint.text_width(str(num), 5) / 2, 31), str(num), 5, Color(0.15, 0.21, 0.19, 1.0))
		Paint.script_line(img, Vector2i(160, 34), 200, 26, seed_text + "tab", ink)
	var scale := 6 if Paint.text_width(place, 6) <= 330 else 5
	if Paint.text_width(place, scale) > 330:
		scale = 4
	Paint.text(img, Vector2i(160, 100), place, scale, ink)
	Paint.script_line(img, Vector2i(160, 100 + 7 * scale + 18), 320, 24, seed_text, ink)
	Paint.wear(img, seed_text, 0.35)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _material(tex: Texture2D, uv: Vector2, tint: Color, emission := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = w.SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("fog_color", w.FOG)
	_mats.append(m)
	return m


func _add(st: SurfaceTool, m: ShaderMaterial, centre: Vector3) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m.duplicate()        # each gantry gets the lights nearest it
	add_child(mi)
	_meshes.append([mi, centre])


## Hands each gantry's materials the island pool's lights nearest it (called once the pool is complete).
func light() -> void:
	if w == null or w.island == null:
		return
	for rec in _meshes:
		var mi: MeshInstance3D = rec[0]
		w.island._light_materials([mi.material_override], rec[1], 90.0, w.MAX_LIGHTS)


# --- geometry ----------------------------------------------------------------------------------------------------

## An oriented box (axes = unit basis, size along each), UVs in metres / 2.
func _box(st: SurfaceTool, c: Vector3, axes: Basis, size: Vector3) -> void:
	var hx: Vector3 = axes.x * size.x / 2.0
	var hy: Vector3 = axes.y * size.y / 2.0
	var hz: Vector3 = axes.z * size.z / 2.0
	_face(st, c + hx, -hz, hy, size.z, size.y)
	_face(st, c - hx, hz, hy, size.z, size.y)
	_face(st, c + hy, hx, -hz, size.x, size.z)
	_face(st, c - hy, hx, hz, size.x, size.z)
	_face(st, c + hz, hx, hy, size.x, size.y)
	_face(st, c - hz, -hx, hy, size.x, size.y)


## One face: centre, half-vectors along u and v (u x v points out), sizes for the UVs.
func _face(st: SurfaceTool, c: Vector3, hu: Vector3, hv: Vector3, su: float, sv: float) -> void:
	var a := c - hu - hv
	var b := c + hu - hv
	var d := c + hu + hv
	var e := c - hu + hv
	var u := su / 2.0
	var v := sv / 2.0
	# Clockwise seen from outside (island._box's rule).
	for t in [[a, Vector2(0, v)], [e, Vector2(0, 0)], [d, Vector2(u, 0)], [a, Vector2(0, v)], [d, Vector2(u, 0)], [b, Vector2(u, v)]]:
		st.set_uv(t[1])
		st.add_vertex(t[0])


func _beam(st: SurfaceTool, a: Vector3, b: Vector3, thick: float) -> void:
	var d := b - a
	var z := d.normalized()
	var x := Vector3.UP.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	_box(st, (a + b) / 2.0, Basis(x, y, z), Vector3(thick, thick, d.length()))


## The panel's face: centre c, right r, up u, size, facing n; the picture's UVs 0..1.
func _quad(st: SurfaceTool, c: Vector3, r: Vector3, u: Vector3, wd: float, ht: float, _n: Vector3) -> void:
	var hr := r * wd / 2.0
	var hu := u * ht / 2.0
	var a := c - hr - hu
	var b := c + hr - hu
	var d := c + hr + hu
	var e := c - hr + hu
	for t in [[a, Vector2(0, 1)], [e, Vector2(0, 0)], [d, Vector2(1, 0)], [a, Vector2(0, 1)], [d, Vector2(1, 0)], [b, Vector2(1, 1)]]:
		st.set_uv(t[1])
		st.add_vertex(t[0])
