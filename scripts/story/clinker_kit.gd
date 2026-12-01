extends RefCounted
## The Clinker site's drawing kit (story/clinker.gd): meshes built in Kiln's local frame (x = u, y up, z = v) under a
## root node that carries the frame, batched per group and material, one collision body per place, usable bodies,
## and the site's own textures (painted here at 256-512 px, kept in user://texcache/clinker/ until this file changes).
## No random numbers but its own fixed-seed RNGs.

const InteriorTex := preload("res://scripts/housing/interior_tex.gd")
const Hd := preload("res://scripts/textures_hd.gd")
const Doors := preload("res://scripts/doors.gd")

const CACHE := "user://texcache/clinker/"

var w
var root: Node3D               # Kiln's local frame
var body: StaticBody3D         # every solid of the site
var groups := {}               # group -> {"st": {key: SurfaceTool}, "mats": {key: ShaderMaterial}}
var looks := {}                # group -> {"ambient": Vector3, "radius": float}
var defs := {}                 # key -> {"tex", "emission", "tint", "cut", "flicker"}
var tris := 0
static var _stamp := ""
static var _mem := {}


func _init(world, parent: Node3D) -> void:
	w = world
	root = parent
	body = StaticBody3D.new()
	body.name = "ClinkerSolid"
	root.add_child(body)


# --- materials ------------------------------------------------------------------------------------

func def(key: String, tex: Texture2D, emission := 0.0, tint := Color.WHITE, cut := 0.0, flicker := 0.0) -> void:
	defs[key] = {"tex": tex, "emission": emission, "tint": tint, "cut": cut, "flicker": flicker}


func look(group: String, ambient: Vector3, radius := 20.0) -> void:
	looks[group] = {"ambient": ambient, "radius": radius}


func mat(group: String, key: String) -> ShaderMaterial:
	var g := _group(group)
	if g["mats"].has(key):
		return g["mats"][key]
	var d: Dictionary = defs[key]
	var m := ShaderMaterial.new()
	m.shader = w.SHADER_CUT if float(d["cut"]) > 0.0 else w.SHADER
	m.set_shader_parameter("albedo_tex", d["tex"])
	m.set_shader_parameter("tint", d["tint"])
	m.set_shader_parameter("emission", d["emission"])
	m.set_shader_parameter("fog_color", w.FOG)
	if float(d["cut"]) > 0.0:
		m.set_shader_parameter("alpha_cut", d["cut"])
	if float(d["flicker"]) > 0.0:
		m.set_shader_parameter("flicker", d["flicker"])
		m.set_shader_parameter("pulse_seed", fmod(float(absi(key.hash() % 997)) / 997.0, 1.0))
	var lk: Dictionary = looks.get(group, {})
	if lk.has("ambient"):
		m.set_shader_parameter("ambient", lk["ambient"])
		m.set_shader_parameter("light_radius", lk["radius"])
	g["mats"][key] = m
	return m


func _group(group: String) -> Dictionary:
	if not groups.has(group):
		groups[group] = {"st": {}, "mats": {}}
	return groups[group]


func st(group: String, key: String) -> SurfaceTool:
	var g := _group(group)
	if not g["st"].has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		g["st"][key] = s
	return g["st"][key]


## Meshes for every batch; `movable` groups each get a node of their own (returned by name) so they can be moved.
func commit() -> Dictionary:
	var nodes := {}
	for gname in groups:
		var g: Dictionary = groups[gname]
		var holder := Node3D.new()
		holder.name = "Clk_" + str(gname)
		root.add_child(holder)
		nodes[gname] = holder
		for key in g["st"]:
			var mi := MeshInstance3D.new()
			mi.mesh = (g["st"][key] as SurfaceTool).commit()
			mi.material_override = mat(gname, key)
			holder.add_child(mi)
	return nodes


func mats_of(group: String) -> Array:
	return _group(group)["mats"].values()


# --- triangles ------------------------------------------------------------------------------------

## One triangle wound to face `facing` (local).
func tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	if n.dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var u := ub
		ub = uc
		uc = u
	n = facing.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		s.set_normal(n)
		s.set_uv(v[1])
		s.add_vertex(v[0])
	tris += 1


func quad(group: String, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Array, facing: Vector3) -> void:
	var s := st(group, key)
	tri(s, a, b, c, uv[0], uv[1], uv[2], facing)
	tri(s, a, c, d, uv[0], uv[2], uv[3], facing)


## A flat panel: centre, outward normal (local), right vector, width, height; stretched texture; one-sided.
func panel(group: String, key: String, c: Vector3, out: Vector3, right: Vector3, wd: float, ht: float, both := false,
		uv_rect := Rect2(0, 0, 1, 1)) -> void:
	var up := out.cross(right).normalized()
	if up.dot(Vector3.UP) < -0.5 or (absf(out.y) < 0.5 and up.y < 0.0):
		up = -up
	var r := right.normalized() * wd / 2.0
	var u := up * ht / 2.0
	var u0 := uv_rect.position.x
	var u1 := uv_rect.end.x
	var v0 := uv_rect.position.y
	var v1 := uv_rect.end.y
	var uv := [Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)]
	quad(group, key, c - r - u, c + r - u, c + r + u, c - r + u, uv, out)
	if both:
		quad(group, key, c - r - u, c + r - u, c + r + u, c - r + u, [uv[1], uv[0], uv[3], uv[2]], -out)


## An upright box turned `yaw` about the vertical: centre, size; faces cut every `step` m; texture every `tile` m
## (0: stretched over each face). `skip` names faces left out: "top", "bottom", "+x", "-x", "+z", "-z".
func box(group: String, key: String, c: Vector3, size: Vector3, yaw := 0.0, tile := 1.0, step := 2.0, skip := ["bottom"],
		top_key := "") -> void:
	var b := Basis(Vector3.UP, yaw)
	pbox(group, key, c, b, size, tile, step, skip, top_key)


func pbox(group: String, key: String, c: Vector3, axes: Basis, size: Vector3, tile := 1.0, step := 2.0, skip := ["bottom"],
		top_key := "") -> void:
	var names := [["-x", "+x"], ["bottom", "top"], ["-z", "+z"]]
	for a in 3:
		for si in 2:
			if names[a][si] in skip:
				continue
			var sg := -1.0 if si == 0 else 1.0
			var n: Vector3 = axes[a] * sg
			var ua := 2 if a == 0 else 0
			var va := 2 if a == 1 else 1
			var lu: float = size[ua]
			var lv: float = size[va]
			var nu := clampi(ceili(lu / step - 0.01), 1, 40)
			var nv := clampi(ceili(lv / step - 0.01), 1, 40)
			var face: Vector3 = c + n * size[a] / 2.0
			var k := top_key if (a == 1 and sg > 0.0 and top_key != "") else key
			var s := st(group, k)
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
							uv.append(Vector2(p.dot(axes[ua]) / tile * (sg if a == 2 else -sg), -p.y / tile))
					tri(s, q[0], q[1], q[2], uv[0], uv[1], uv[2], n)
					tri(s, q[0], q[2], q[3], uv[0], uv[2], uv[3], n)


## A box with every edge chamfered by `r` (26 faces): furniture, crates, machines. Planar texture every `tile` m
## (0: stretched over the whole box from the side).
func bevel(group: String, key: String, c: Vector3, size: Vector3, r: float, yaw := 0.0, tile := 0.0, top_key := "") -> void:
	var axes := Basis(Vector3.UP, yaw)
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.9)
	var V := {}
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				for a in 3:
					var p := Vector3(sx * (h.x - r), sy * (h.y - r), sz * (h.z - r))
					p[a] = [sx, sy, sz][a] * h[a]
					V[Vector4i(sx, sy, sz, a)] = c + axes * p
	var uvf := func(p: Vector3, n: Vector3) -> Vector2:
		var l := axes.inverse() * (p - c)
		var ln := axes.inverse() * n
		var big := 0 if absf(ln.x) >= absf(ln.y) and absf(ln.x) >= absf(ln.z) else (1 if absf(ln.y) >= absf(ln.z) else 2)
		if tile <= 0.0:
			match big:
				0: return Vector2((l.z / size.z + 0.5) * signf(ln.x), 0.5 - l.y / size.y)
				1: return Vector2(l.x / size.x + 0.5, l.z / size.z + 0.5)
				_: return Vector2((l.x / size.x + 0.5) * -signf(ln.z), 0.5 - l.y / size.y)
		match big:
			0: return Vector2(l.z / tile, -l.y / tile)
			1: return Vector2(l.x / tile, l.z / tile)
			_: return Vector2(l.x / tile, -l.y / tile)
	# The six faces.
	for a in 3:
		for sg in [-1, 1]:
			var n: Vector3 = axes[a] * float(sg)
			var k := top_key if (a == 1 and sg > 0 and top_key != "") else key
			var pts: Array = []
			var b := (a + 1) % 3
			var e := (a + 2) % 3
			for cc in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var sv := [0, 0, 0]
				sv[a] = sg
				sv[b] = cc[0]
				sv[e] = cc[1]
				pts.append(V[Vector4i(sv[0], sv[1], sv[2], a)])
			var s := st(group, k)
			tri(s, pts[0], pts[1], pts[2], uvf.call(pts[0], n), uvf.call(pts[1], n), uvf.call(pts[2], n), n)
			tri(s, pts[0], pts[2], pts[3], uvf.call(pts[0], n), uvf.call(pts[2], n), uvf.call(pts[3], n), n)
	# The twelve edges.
	for a in 3:
		var b := (a + 1) % 3
		var e := (a + 2) % 3     # the edge runs along e
		for sa in [-1, 1]:
			for sb in [-1, 1]:
				var p: Array = []
				for se in [-1, 1]:
					var sv := [0, 0, 0]
					sv[a] = sa
					sv[b] = sb
					sv[e] = se
					p.append([V[Vector4i(sv[0], sv[1], sv[2], a)], V[Vector4i(sv[0], sv[1], sv[2], b)]])
				var n: Vector3 = (axes[a] * float(sa) + axes[b] * float(sb)).normalized()
				var s := st(group, key)
				var q := [p[0][0], p[1][0], p[1][1], p[0][1]]
				tri(s, q[0], q[1], q[2], uvf.call(q[0], n), uvf.call(q[1], n), uvf.call(q[2], n), n)
				tri(s, q[0], q[2], q[3], uvf.call(q[0], n), uvf.call(q[2], n), uvf.call(q[3], n), n)
	# The eight corners.
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var n: Vector3 = (axes[0] * sx + axes[1] * sy + axes[2] * sz).normalized()
				var a0: Vector3 = V[Vector4i(sx, sy, sz, 0)]
				var a1: Vector3 = V[Vector4i(sx, sy, sz, 1)]
				var a2: Vector3 = V[Vector4i(sx, sy, sz, 2)]
				tri(st(group, key), a0, a1, a2, uvf.call(a0, n), uvf.call(a1, n), uvf.call(a2, n), n)


## A turned shape about the axis from `foot` along `axis`: `prof` is [Vector2(radius, height)...] from bottom to top;
## a zero radius closes an end. `sides` facets; texture wraps once round (u) and runs up (v) by `tile` (0: stretched).
func lathe(group: String, key: String, foot: Vector3, axis: Vector3, prof: Array, sides := 12, tile := 0.0, phase := 0.0) -> void:
	var z := axis.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := z.cross(x)
	var s := st(group, key)
	var total := 0.0
	var lens: Array = [0.0]
	for i in range(1, prof.size()):
		total += (prof[i] as Vector2).distance_to(prof[i - 1])
		lens.append(total)
	for k in sides:
		var a0 := TAU * float(k) / float(sides) + phase
		var a1 := TAU * float(k + 1) / float(sides) + phase
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		var dm := (x * cos((a0 + a1) / 2.0) + y * sin((a0 + a1) / 2.0))
		for i in range(prof.size() - 1):
			var p0: Vector2 = prof[i]
			var p1: Vector2 = prof[i + 1]
			var A := foot + z * p0.y + d0 * p0.x
			var B := foot + z * p0.y + d1 * p0.x
			var C := foot + z * p1.y + d1 * p1.x
			var D := foot + z * p1.y + d0 * p1.x
			var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()   # outward in the (r, h) plane
			var n := (dm * slope.x + z * slope.y).normalized()
			var fu0 := float(k) / float(sides)
			var fu1 := float(k + 1) / float(sides)
			var v0: float = (lens[i] / tile) if tile > 0.0 else 1.0 - lens[i] / maxf(total, 0.001)
			var v1: float = (lens[i + 1] / tile) if tile > 0.0 else 1.0 - lens[i + 1] / maxf(total, 0.001)
			if p0.x < 0.0005:
				tri(s, A, C, D, Vector2(fu0, v0), Vector2(fu1, v1), Vector2(fu0, v1), n)
			elif p1.x < 0.0005:
				tri(s, A, B, C, Vector2(fu0, v0), Vector2(fu1, v0), Vector2(fu1, v1), n)
			else:
				tri(s, A, B, C, Vector2(fu0, v0), Vector2(fu1, v0), Vector2(fu1, v1), n)
				tri(s, A, C, D, Vector2(fu0, v0), Vector2(fu1, v1), Vector2(fu0, v1), n)


## A plain cylinder from a to b, closed both ends.
func cyl(group: String, key: String, a: Vector3, b: Vector3, r: float, sides := 10, tile := 0.0, caps := true) -> void:
	var l := a.distance_to(b)
	var prof := [Vector2(r, 0.0), Vector2(r, l)]
	if caps:
		prof = [Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, l), Vector2(0.0, l)]
	lathe(group, key, a, b - a, prof, sides, tile)


## A square rod from a to b (rails, frames, legs).
func rod(group: String, key: String, a: Vector3, b: Vector3, thick: float) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).normalized()
	var y := z.cross(x)
	var l := a.distance_to(b)
	var hh := thick / 2.0
	var s := st(group, key)
	for f in [[x, y], [y, -x], [-x, -y], [-y, x]]:
		var n: Vector3 = f[0]
		var sv: Vector3 = f[1]
		var q := [a + n * hh - sv * hh, b + n * hh - sv * hh, b + n * hh + sv * hh, a + n * hh + sv * hh]
		tri(s, q[0], q[1], q[2], Vector2(0, 0), Vector2(l, 0), Vector2(l, 1), n)
		tri(s, q[0], q[2], q[3], Vector2(0, 0), Vector2(l, 1), Vector2(0, 1), n)


# --- a car ---------------------------------------------------------------------------------------

## Body stations of an 80s wedge coupe (car frame: x right, y up, z forward): [z, half width, bottom, beltline, deck].
## The bottom lifts over the wheels, so the arches read in side view.
const CAR_ST := [[-2.15, 0.80, 0.32, 0.68, 0.80], [-1.85, 0.86, 0.24, 0.68, 0.83], [-1.72, 0.88, 0.24, 0.68, 0.84],
	[-1.62, 0.88, 0.58, 0.68, 0.84], [-1.08, 0.88, 0.58, 0.67, 0.84], [-0.97, 0.89, 0.22, 0.66, 0.84],
	[0.95, 0.89, 0.22, 0.62, 0.80], [1.08, 0.89, 0.22, 0.61, 0.79], [1.15, 0.89, 0.56, 0.60, 0.78],
	[1.58, 0.88, 0.56, 0.58, 0.74], [1.66, 0.88, 0.24, 0.57, 0.72], [2.15, 0.80, 0.32, 0.48, 0.56]]

## A wedge coupe at `at` (its floor point), nose along `yaw`. `o`: "paint", "deck" (bonnet key, or "" for none: an
## open engine bay), "glass", "wheels" ("all", "rear", "none"), "door" (a key for a mismatched left door panel or ""),
## "stripe" (a key or ""), "tail", "head", "lift" (height the whole car stands at).
func car(group: String, at: Vector3, yaw: float, o: Dictionary) -> void:
	var B := Basis(Vector3.UP, yaw)
	var lift: float = o.get("lift", 0.0)
	var T := func(p: Vector3) -> Vector3: return at + B * (p + Vector3(0, lift, 0))
	var paint: String = o.get("paint", "primer")
	var deck_key: String = o.get("deck", paint)
	var ring := func(s: Array) -> Array:
		var w: float = s[1]
		var bot: float = s[2]
		var belt: float = s[3]
		var deck: float = s[4]
		var sill := minf(bot + 0.1, belt - 0.03)
		return [Vector2(0, bot), Vector2(w - 0.06, bot), Vector2(w, sill), Vector2(w, belt), Vector2(w - 0.05, minf(belt + 0.06, deck - 0.02)),
			Vector2(w - 0.14, deck), Vector2(0, deck)]
	for i in CAR_ST.size() - 1:
		var s0: Array = CAR_ST[i]
		var s1: Array = CAR_ST[i + 1]
		var r0: Array = ring.call(s0)
		var r1: Array = ring.call(s1)
		var cy := (float(s0[2]) + float(s0[4])) / 2.0
		for side in [-1.0, 1.0]:
			for k in 6:
				var a0: Vector2 = r0[k]
				var a1: Vector2 = r0[k + 1]
				var b0: Vector2 = r1[k]
				var b1: Vector2 = r1[k + 1]
				var key := paint
				if k == 0:
					key = "black"
				elif k == 5:
					var zmid := (float(s0[0]) + float(s1[0])) / 2.0
					key = deck_key if zmid > 1.0 else paint
					if deck_key == "" and zmid > 1.0:
						key = "black"
				elif k == 2 and side < 0.0 and o.get("door", "") != "" and float(s0[0]) >= -0.97 and float(s1[0]) <= 0.96:
					key = o["door"]
				var mid := (a0 + a1) / 2.0
				var n := B * Vector3(mid.x * side, mid.y - cy, 0.0).normalized()
				var P := [T.call(Vector3(a0.x * side, a0.y, s0[0])), T.call(Vector3(a1.x * side, a1.y, s0[0])),
					T.call(Vector3(b1.x * side, b1.y, s1[0])), T.call(Vector3(b0.x * side, b0.y, s1[0]))]
				var uv := [Vector2(float(s0[0]) / 2.0, -a0.y / 2.0), Vector2(float(s0[0]) / 2.0, -a1.y / 2.0),
					Vector2(float(s1[0]) / 2.0, -b1.y / 2.0), Vector2(float(s1[0]) / 2.0, -b0.y / 2.0)]
				if deck_key == "" and k == 5 and (float(s0[0]) + float(s1[0])) / 2.0 > 1.0:
					P[0] = P[0] - B * Vector3(0, 0.12, 0)
					P[1] = P[1] - B * Vector3(0, 0.12, 0)
					P[2] = P[2] - B * Vector3(0, 0.12, 0)
					P[3] = P[3] - B * Vector3(0, 0.12, 0)
				quad(group, key, P[0], P[1], P[2], P[3], uv, n)
	# The ends: tail panel and nose.
	for e in [0, CAR_ST.size() - 1]:
		var s: Array = CAR_ST[e]
		var r: Array = ring.call(s)
		var fz := 1.0 if e > 0 else -1.0
		var cpt: Vector3 = T.call(Vector3(0, (float(s[2]) + float(s[4])) / 2.0, s[0]))
		for side in [-1.0, 1.0]:
			for k in 6:
				var a: Vector2 = r[k]
				var b: Vector2 = r[k + 1]
				var pa: Vector3 = T.call(Vector3(a.x * side, a.y, s[0]))
				var pb: Vector3 = T.call(Vector3(b.x * side, b.y, s[0]))
				tri(st(group, paint), cpt, pa, pb, Vector2(0.5, 0.5), Vector2(a.x, a.y), Vector2(b.x, b.y), B * Vector3(0, 0, fz))
		var lamp_key: String = o.get("tail", "tail") if e == 0 else o.get("head", "head")
		for side in [-1.0, 1.0]:
			var ly: float = (float(s[3]) + float(s[4])) / 2.0 - 0.02
			pbox(group, lamp_key, T.call(Vector3(side * 0.5, ly, float(s[0]) + fz * 0.005)), B, Vector3(0.42, 0.07 if e == 0 else 0.06, 0.02), 0.0, 1.0, [])
	# The greenhouse: windscreen, rear glass, side glass, roof.
	var glass: String = o.get("glass", "carglass")
	var g0 := -1.35
	var g1 := 0.75
	var rz0 := -0.62
	var rz1 := 0.12
	var base_y := 0.84
	var roof_y := 1.24
	var bw := 0.74
	var rw := 0.6
	var fl: Vector3 = T.call(Vector3(-bw, 0.80, g1))
	var fr: Vector3 = T.call(Vector3(bw, 0.80, g1))
	var rl: Vector3 = T.call(Vector3(-bw, base_y, g0))
	var rr: Vector3 = T.call(Vector3(bw, base_y, g0))
	var tfl: Vector3 = T.call(Vector3(-rw, roof_y, rz1))
	var tfr: Vector3 = T.call(Vector3(rw, roof_y, rz1))
	var trl: Vector3 = T.call(Vector3(-rw, roof_y, rz0))
	var trr: Vector3 = T.call(Vector3(rw, roof_y, rz0))
	var u4 := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	quad(group, glass, fl, fr, tfr, tfl, u4, B * Vector3(0, 0.6, 0.8))
	quad(group, glass, rr, rl, trl, trr, u4, B * Vector3(0, 0.7, -0.7))
	quad(group, paint, tfl, tfr, trr, trl, u4, B * Vector3.UP)
	quad(group, glass, rl, fl, tfl, trl, u4, B * Vector3(-1, 0.3, 0))
	quad(group, glass, fr, rr, trr, tfr, u4, B * Vector3(1, 0.3, 0))
	# Pillars (black frames) on the glass edges.
	for side in [-1.0, 1.0]:
		rod(group, "black", T.call(Vector3(side * bw, 0.81, g1)), T.call(Vector3(side * rw, roof_y, rz1)), 0.05)
		rod(group, "black", T.call(Vector3(side * bw, base_y, g0)), T.call(Vector3(side * rw, roof_y, rz0)), 0.07)
		rod(group, "black", T.call(Vector3(side * 0.82, 0.86, -0.15)), T.call(Vector3(side * 0.66, roof_y - 0.02, -0.25)), 0.04)
	if o.get("stripe", "") != "":
		for side in [-1.0, 1.0]:
			quad(group, o["stripe"], T.call(Vector3(side * 0.892, 0.5, -1.95)), T.call(Vector3(side * 0.892, 0.5, 1.9)),
				T.call(Vector3(side * 0.892, 0.56, 1.9)), T.call(Vector3(side * 0.892, 0.56, -1.95)), u4, B * Vector3(side, 0, 0))
	# Wheels and hubs.
	var wheels: String = o.get("wheels", "all")
	for wz in [-1.35, 1.35]:
		for side in [-1.0, 1.0]:
			var hub: Vector3 = T.call(Vector3(side * 0.74, 0.31, wz))
			var on: bool = wheels == "all" or (wheels == "rear" and wz < 0.0)
			if on:
				var ax := B * Vector3(side, 0, 0)
				var foot: Vector3 = hub - ax * 0.11
				lathe(group, "rubber", foot, ax, [Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.29, 0.02), Vector2(0.31, 0.06),
					Vector2(0.31, 0.16), Vector2(0.29, 0.2), Vector2(0.2, 0.22), Vector2(0.0, 0.22)], 14)
				lathe(group, "chrome", foot + ax * 0.221, ax, [Vector2(0.19, 0.0), Vector2(0.17, 0.006), Vector2(0.07, 0.012), Vector2(0.0, 0.012)], 10)
			else:
				cyl(group, "rust", hub - B * Vector3(side * 0.12, 0, 0), hub, 0.13, 8)
				cyl(group, "metal", hub - B * Vector3(side * 0.06, 0, 0), hub - B * Vector3(side * 0.02, 0, 0), 0.16, 10)


# --- collision and use ------------------------------------------------------------------------------

func solid(c: Vector3, size: Vector3, yaw := 0.0) -> CollisionShape3D:
	return solid_b(c, Basis(Vector3.UP, yaw), size)


func solid_b(c: Vector3, axes: Basis, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, c)
	body.add_child(cs)
	return cs


## A usable thing: a body on layer 2 (the look ray finds it, the player walks through it) unless `blocks`.
func usable(name: String, c: Vector3, size: Vector3, yaw: float, prompt: Callable, action: Callable, tip := "use",
		blocks := false) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = name
	b.collision_layer = 1 if blocks else 2
	b.collision_mask = 0
	b.transform = Transform3D(Basis(Vector3.UP, yaw), c)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.set_meta("prompt", prompt)
	b.set_meta("action", action)
	b.set_meta("tip", tip)
	root.add_child(b)
	return b


# --- textures -------------------------------------------------------------------------------------

## A plain colour (small things: bottles, buttons, rubber).
static func plain(c: Color, lit := false) -> ImageTexture:
	var k := "plain %s %s" % [c.to_html(true), lit]
	if _mem.has(k):
		return _mem[k]
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(c.r, c.g, c.b, 0.0 if lit else 1.0))
	var t := ImageTexture.create_from_image(img)
	_mem[k] = t
	return t


## An interior texture from housing's painters (cached by them).
static func itex(name: String, kind: String, col: Color) -> ImageTexture:
	return InteriorTex.get_tex("clk_" + name, kind, col)


## One of this file's painters, kept in the cache until this script changes.
static func paint(name: String) -> ImageTexture:
	if _mem.has(name):
		return _mem[name]
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/story/clinker_kit.gd")
		_stamp = "%x" % (src.hash() if src != "" else 1)
		var dir := DirAccess.open(CACHE)
		if dir != null:
			for f in dir.get_files():
				if not f.ends_with("_" + _stamp + ".res"):
					dir.remove(f)
	var path := "%s%s_%s.res" % [CACHE, name, _stamp]
	var tex: ImageTexture = null
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			tex = hit
	if tex == null:
		var img: Image
		match name.get_slice("_", 0):
			"tag": img = _Painters.p_tag(name)
			"scrawl": img = _Painters.p_scrawl(name)
			"map": img = _Painters.p_map(name)
			"tv": img = _Painters.p_tv(name)
			"dart": img = _Painters.p_dart(name)
			"shutter": img = _Painters.p_shutter(name)
			"stain": img = _Painters.p_stain(name)
			"crate": img = _Painters.p_crate(name)
			"poster": img = _Painters.p_poster(name)
			"peg": img = _Painters.p_peg(name)
			_: img = _Painters.p_nothing(name)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
		DirAccess.make_dir_recursive_absolute(CACHE)
		ResourceSaver.save(tex, path)
	_mem[name] = tex
	return tex


class _Painters:
	## The crew's tag: a slag lump (a broken hexagon) split by a tall prong with two short ones, three drips under it.
	## Off-white outline over a rust-red fill, sprayed (soft edges, overspray), on clear ground (cut-out).
	static func p_tag(name: String) -> Image:
		var S := 256
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7311 + name.hash() % 1000
		var fill := Color(0.50, 0.33, 0.30) if not name.ends_with("w") else Color(0.62, 0.58, 0.50)
		var line := Color(0.80, 0.77, 0.70) if not name.ends_with("w") else Color(0.18, 0.16, 0.15)
		var hexa: Array = []
		for k in 6:
			var a := TAU * float(k) / 6.0 + 0.3
			var rr := 86.0 + (14.0 if k % 2 == 0 else -6.0)
			hexa.append(Vector2(128, 120) + Vector2(cos(a), sin(a) * 0.86) * rr)
		# Fill: scan the hexagon, sprayed.
		var poly := PackedVector2Array(hexa)
		for y in S:
			for x in S:
				var p := Vector2(x, y)
				if Geometry2D.is_point_in_polygon(p, poly):
					var notch := absf(x - 128) < 10 and y > 60 and y < 200
					if not notch:
						_spray(img, x, y, fill, 0.92)
		# The prongs (cut-outs in off-white).
		_stroke(img, Vector2(128, 40), Vector2(128, 205), 9.0, line)
		_stroke(img, Vector2(96, 92), Vector2(102, 165), 6.0, line)
		_stroke(img, Vector2(160, 92), Vector2(154, 165), 6.0, line)
		_stroke(img, Vector2(96, 92), Vector2(84, 76), 6.0, line)
		_stroke(img, Vector2(160, 92), Vector2(172, 76), 6.0, line)
		_stroke(img, Vector2(110, 40), Vector2(146, 40), 6.0, line)
		# The outline, broken on one side like a chipped lump.
		for k in 6:
			if k == 4:
				continue
			_stroke(img, hexa[k], hexa[(k + 1) % 6], 6.0, line)
		# Drips.
		for x0 in [70.0, 128.0, 178.0]:
			var y0 := 196.0 if x0 != 128.0 else 214.0
			var l := rng.randf_range(18.0, 40.0)
			_stroke(img, Vector2(x0, y0 - 20), Vector2(x0 + rng.randf_range(-2, 2), y0 + l), 3.2, fill.darkened(0.1))
		# Overspray dots.
		for k in 900:
			var p := Vector2(128, 125) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(60, 125)
			var x := int(p.x)
			var y := int(p.y)
			if x >= 0 and y >= 0 and x < S and y < S and img.get_pixel(x, y).a < 0.5 and rng.randf() < 0.5:
				img.set_pixel(x, y, Color(fill.r, fill.g, fill.b, 1.0))
		return img

	static func _spray(img: Image, x: int, y: int, c: Color, keep: float) -> void:
		var h := absi(hash(Vector2i(x, y))) % 1000
		if float(h) / 1000.0 > keep:
			return
		var j := (float(h % 37) / 37.0 - 0.5) * 0.08
		img.set_pixel(x, y, Color(clampf(c.r + j, 0, 1), clampf(c.g + j, 0, 1), clampf(c.b + j, 0, 1), 1.0))

	static func _stroke(img: Image, a: Vector2, b: Vector2, r: float, c: Color, alpha := 1.0) -> void:
		var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(r + 2, r + 2)
		var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(r + 2, r + 2)
		for y in range(maxi(0, int(lo.y)), mini(img.get_height(), int(hi.y) + 1)):
			for x in range(maxi(0, int(lo.x)), mini(img.get_width(), int(hi.x) + 1)):
				var p := Vector2(x, y)
				var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
				var d := p.distance_to(a.lerp(b, t))
				if d < r:
					var h := float(absi(hash(Vector2i(x, y * 7))) % 100) / 100.0
					if d < r * 0.75 or h < 0.6:
						var j := (h - 0.5) * 0.06
						img.set_pixel(x, y, Color(clampf(c.r + j, 0, 1), clampf(c.g + j, 0, 1), clampf(c.b + j, 0, 1), alpha))

	## Throw-ups and scrawls in invented script (cut-out): rows of loops and strokes in a few dull paints.
	static func p_scrawl(name: String) -> Image:
		var W := 512
		var H := 256
		var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5150 + absi(name.hash()) % 1000
		var paints := [Color(0.72, 0.70, 0.64), Color(0.48, 0.34, 0.30), Color(0.40, 0.44, 0.48), Color(0.58, 0.50, 0.34),
			Color(0.20, 0.19, 0.19)]
		# A big bubble throw-up: fat rounded strokes with an outline.
		var x := 20.0
		var base := rng.randf_range(120, 150)
		var fillc: Color = paints[rng.randi() % 3]
		var outc: Color = paints[4]
		var strokes: Array = []
		while x < W * 0.6:
			var kind := rng.randi() % 3
			var h := rng.randf_range(70, 100)
			match kind:
				0: strokes.append([Vector2(x, base), Vector2(x + 8, base - h)])
				1:
					strokes.append([Vector2(x, base - h * 0.5), Vector2(x + 34, base - h * 0.5)])
					strokes.append([Vector2(x + 16, base), Vector2(x + 16, base - h)])
				_:
					strokes.append([Vector2(x, base), Vector2(x + 30, base - h)])
					strokes.append([Vector2(x + 30, base - h), Vector2(x + 40, base)])
			x += rng.randf_range(42, 60)
		for s in strokes:
			_stroke(img, s[0], s[1], 22.0, outc)
		for s in strokes:
			_stroke(img, s[0], s[1], 16.0, fillc)
		# Small tags in rows.
		for row in 4:
			var y := 30.0 + row * 60.0
			var cx := W * 0.62 + rng.randf_range(0, 30)
			var c: Color = paints[rng.randi() % paints.size()]
			while cx < W - 30:
				var gw := rng.randf_range(10, 22)
				var gh := rng.randf_range(16, 30)
				var p0 := Vector2(cx, y + gh)
				for k in rng.randi_range(2, 4):
					var p1 := Vector2(cx + rng.randf_range(0, gw), y + rng.randf_range(0, gh))
					_stroke(img, p0, p1, 2.6, c)
					p0 = p1
				cx += gw + rng.randf_range(4, 14)
			# A loose underline swoosh.
			_stroke(img, Vector2(W * 0.6, y + 36), Vector2(cx, y + 30), 2.0, c)
		return img

	## Veya's map of the Sump: a paper sheet with the grid of streets, the night market hatched, the crew's turf ringed
	## in red grease pencil, crosses and notes in invented script, pins.
	static func p_map(_name: String) -> Image:
		var S := 512
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4401
		for y in S:
			for x in S:
				var n := float(absi(hash(Vector2i(x / 3, y / 3))) % 100) / 100.0
				var stain := 0.0
				var d := Vector2(x, y).distance_to(Vector2(380, 140))
				if d < 70:
					stain = (1.0 - d / 70.0) * 0.12
				var v := 0.70 + n * 0.04 - stain - (0.06 if (x < 10 or y < 10 or x > S - 11 or y > S - 11) else 0.0)
				img.set_pixel(x, y, Color(v, v * 0.96, v * 0.86))
		var ink := Color(0.18, 0.18, 0.2)
		# Streets every 64 px (the 48 m pitch), some heavier.
		for k in range(1, 8):
			var p := k * 64.0
			_stroke(img, Vector2(p, 20), Vector2(p, S - 20), 5.0 if k == 4 else 3.0, ink.lightened(0.3))
			_stroke(img, Vector2(20, p), Vector2(S - 20, p), 5.0 if k == 4 else 3.0, ink.lightened(0.3))
			_stroke(img, Vector2(p, 20), Vector2(p, S - 20), 1.2, Color(0.66, 0.64, 0.58))
			_stroke(img, Vector2(20, p), Vector2(S - 20, p), 1.2, Color(0.66, 0.64, 0.58))
		# The market block hatched.
		for t in range(0, 64, 7):
			_stroke(img, Vector2(192 + t, 256), Vector2(192, 256 + t), 0.9, ink)
			_stroke(img, Vector2(256, 256 + t), Vector2(192 + t, 320), 0.9, ink)
		# The crew's turf: a thick red ring round four blocks east of the market.
		var red := Color(0.55, 0.22, 0.18)
		var turf := [Vector2(262, 196), Vector2(398, 188), Vector2(452, 260), Vector2(440, 380), Vector2(300, 392), Vector2(250, 300)]
		for k in turf.size():
			_stroke(img, turf[k], turf[(k + 1) % turf.size()], 3.4, red)
		# Disputed edges: dashed and crossed.
		for k in 5:
			var p := Vector2(250 - k * 14, 300 + k * 10)
			_stroke(img, p, p + Vector2(8, 4), 2.0, red)
		for c in [Vector2(176, 380), Vector2(120, 210), Vector2(330, 120)]:
			_stroke(img, c - Vector2(9, 9), c + Vector2(9, 9), 2.6, red)
			_stroke(img, c - Vector2(9, -9), c + Vector2(9, -9), 2.6, red)
		# Circles: the tenement and the garage (off the top edge, with an arrow).
		for k in 40:
			var a0 := TAU * k / 40.0
			var a1 := TAU * (k + 1) / 40.0
			_stroke(img, Vector2(352, 288) + Vector2(cos(a0), sin(a0)) * 14, Vector2(352, 288) + Vector2(cos(a1), sin(a1)) * 14, 2.2, ink)
		_stroke(img, Vector2(60, 90), Vector2(40, 30), 2.4, ink)
		_stroke(img, Vector2(40, 30), Vector2(36, 48), 2.4, ink)
		_stroke(img, Vector2(40, 30), Vector2(56, 40), 2.4, ink)
		# Notes in invented script.
		for row in 9:
			var y := 420.0 + row * 9.0 if row < 4 else 30.0 + (row - 4) * 10.0
			var x := 300.0 if row < 4 else 380.0
			var end := x + rng.randf_range(80, 180) if row < 4 else x + rng.randf_range(60, 110)
			var px := Vector2(x, y + 4)
			while px.x < end:
				var nx := Vector2(px.x + rng.randf_range(3, 7), y + rng.randf_range(0, 7))
				_stroke(img, px, nx, 0.9, ink)
				px = nx
				if rng.randf() < 0.15:
					px.x += 6
		# Pins.
		for p in [Vector2(30, 30), Vector2(482, 30), Vector2(30, 482), Vector2(482, 482), Vector2(352, 288)]:
			_stroke(img, p, p, 6.0, Color(0.45, 0.42, 0.36))
			_stroke(img, p - Vector2(2, 2), p - Vector2(2, 2), 2.0, Color(0.8, 0.78, 0.72))
		return img

	## The TV: four feeds in a grid (a street camera, a race on the Loop, a talking head, static), self-lit.
	static func p_tv(_name: String) -> Image:
		var W := 256
		var H := 192
		var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
		for y in H:
			for x in W:
				var q := Vector2i(x * 2 / W, y * 2 / H)
				var lx := float(x % (W / 2)) / float(W / 2)
				var ly := float(y % (H / 2)) / float(H / 2)
				var n := float(absi(hash(Vector2i(x, y))) % 100) / 100.0
				var c := Color(0.1, 0.1, 0.1)
				match q.x + q.y * 2:
					0:   # street camera: a road in perspective, green-grey
						var road := absf(lx - 0.5) < (ly - 0.35) * 0.7
						c = Color(0.2, 0.26, 0.22) if ly < 0.35 else (Color(0.12, 0.15, 0.13) if road else Color(0.26, 0.3, 0.27))
						if absf(lx - 0.5) < 0.01 and ly > 0.4 and int(ly * 20) % 2 == 0:
							c = Color(0.6, 0.62, 0.5)
						c = c.lightened(n * 0.1)
					1:   # a race: dark track, two bright tail lights, a smear of speed
						c = Color(0.08, 0.07, 0.1).lerp(Color(0.3, 0.22, 0.18), ly)
						if Vector2(lx, ly).distance_to(Vector2(0.42, 0.62)) < 0.04 or Vector2(lx, ly).distance_to(Vector2(0.58, 0.62)) < 0.04:
							c = Color(0.95, 0.35, 0.25)
						if absf(ly - 0.62) < 0.02 and lx < 0.4:
							c = c.lightened(0.25 * (1.0 - lx))
					2:   # a talking head: a lit backdrop, a dark head and shoulders
						c = Color(0.32, 0.34, 0.42).lerp(Color(0.2, 0.22, 0.3), ly)
						if Vector2(lx, ly * 1.2).distance_to(Vector2(0.5, 0.48)) < 0.16 or (ly > 0.72 and absf(lx - 0.5) < 0.3):
							c = Color(0.5, 0.4, 0.34) if ly < 0.66 else Color(0.14, 0.14, 0.18)
						if ly > 0.86:
							c = Color(0.7, 0.62, 0.3) if int(lx * 30) % 3 != 0 else Color(0.2, 0.18, 0.1)
					_:   # static
						c = Color(n, n, n) * 0.7
				if y % 3 == 0:
					c = c.darkened(0.25)
				if lx < 0.015 or ly < 0.02 or lx > 0.985 or ly > 0.98:
					c = Color(0.02, 0.02, 0.02)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
		return img

	## A dartboard: twenty dull segments, rings, a bull; cork round the edge.
	static func p_dart(_name: String) -> Image:
		var S := 256
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		for y in S:
			for x in S:
				var p := Vector2(x, y) - Vector2(128, 128)
				var r := p.length() / 128.0
				var a := fposmod(atan2(p.y, p.x) + PI / 20.0, TAU)
				var seg := int(a / (TAU / 20.0))
				var dark := seg % 2 == 0
				var c := Color(0.12, 0.11, 0.1) if dark else Color(0.62, 0.56, 0.44)
				if (r > 0.58 and r < 0.64) or (r > 0.9 and r < 0.96):
					c = Color(0.46, 0.2, 0.17) if dark else Color(0.24, 0.32, 0.25)
				if r < 0.1:
					c = Color(0.24, 0.32, 0.25)
				if r < 0.045:
					c = Color(0.46, 0.2, 0.17)
				if r > 0.96:
					c = Color(0.18, 0.16, 0.14)
				if r > 1.0:
					c = Color(0.36, 0.28, 0.2)
				var n := float(absi(hash(Vector2i(x, y))) % 100) / 100.0
				c = c.lightened(n * 0.05).darkened(0.1 * float(absi(hash(Vector2i(x / 9, y / 9))) % 3) / 3.0)
				img.set_pixel(x, y, c)
		return img

	## A roller shutter, 512: ribbed slats, rust from the rails, scuffs, and the crew tag sprayed over it.
	static func p_shutter(name: String) -> Image:
		var S := 512
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		var base := Color(0.34, 0.35, 0.36) if not name.ends_with("b") else Color(0.36, 0.32, 0.26)
		for y in S:
			var slat := float(y % 24) / 24.0
			var shade := 0.82 + 0.25 * sin(slat * PI) - (0.25 if slat > 0.92 else 0.0)
			for x in S:
				var n := float(absi(hash(Vector2i(x / 2, y))) % 100) / 100.0
				var rust := float(absi(hash(Vector2i(x / 24, y / 32))) % 100) / 100.0
				var c := base * shade + Color(n, n, n) * 0.04
				var edge := minf(x, S - 1 - x)
				if edge < 30 and rust > 0.3:
					c = c.lerp(Color(0.36, 0.22, 0.14), (1.0 - edge / 30.0) * 0.7)
				if y > S - 60 and rust > 0.5:
					c = c.lerp(Color(0.3, 0.2, 0.12), float(y - (S - 60)) / 60.0 * 0.6)
				c.a = 1.0
				img.set_pixel(x, y, c)
		if not name.ends_with("b"):
			var tag := p_tag("tag")
			for y in 256:
				for x in 256:
					var c := tag.get_pixel(x, y)
					if c.a > 0.5:
						var tx := 128 + x
						var ty := 150 + y
						var under := img.get_pixel(tx, ty)
						img.set_pixel(tx, ty, Color(lerpf(under.r, c.r, 0.85), lerpf(under.g, c.g, 0.85), lerpf(under.b, c.b, 0.85)))
		return img

	## Oil stains on a concrete floor (cut-out): dark blots, a drip trail.
	static func p_stain(_name: String) -> Image:
		var S := 256
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var blots := [[Vector2(110, 120), 70.0], [Vector2(170, 90), 34.0], [Vector2(70, 190), 26.0], [Vector2(190, 180), 18.0]]
		for y in S:
			for x in S:
				var p := Vector2(x, y)
				var best := 0.0
				for b in blots:
					var wob := float(absi(hash(Vector2i(x / 6, y / 6))) % 100) / 100.0 * 0.25
					var t: float = 1.0 - p.distance_to(b[0]) / (float(b[1]) * (0.85 + wob))
					best = maxf(best, t)
				if best > 0.0:
					var k := clampf(best * 2.2, 0.0, 1.0)
					var n := float(absi(hash(Vector2i(x, y))) % 100) / 100.0
					if n < 0.35 + k:
						img.set_pixel(x, y, Color(0.05 + 0.06 * (1.0 - k), 0.05 + 0.05 * (1.0 - k), 0.05 + 0.04 * (1.0 - k), 1.0))
		return img

	## A crate side: boards with a stencilled glyph block and a hazard strip.
	static func p_crate(name: String) -> Image:
		var S := 256
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		var green := name.ends_with("g")
		var base := Color(0.34, 0.27, 0.19) if not green else Color(0.26, 0.29, 0.24)
		for y in S:
			var board := y / 42
			for x in S:
				var n := float(absi(hash(Vector2i(x / 6, y + board * 91))) % 100) / 100.0
				var c := base * (0.85 + n * 0.15) * (0.9 + 0.1 * float(board % 2))
				if y % 42 < 2:
					c = c.darkened(0.5)
				if x < 14 or x > S - 15 or y < 14 or y > S - 15:
					c = base.darkened(0.25) * (0.9 + n * 0.1)
				c.a = 1.0
				img.set_pixel(x, y, c)
		var ink := Color(0.12, 0.12, 0.12)
		var rng := RandomNumberGenerator.new()
		rng.seed = 991 + absi(name.hash()) % 100
		for row in 2:
			var x := 40.0
			var y := 70.0 + row * 46.0
			while x < 210:
				var g := rng.randi() % 4
				match g:
					0: _stroke(img, Vector2(x, y), Vector2(x, y + 30), 3.0, ink)
					1:
						_stroke(img, Vector2(x, y), Vector2(x + 16, y), 3.0, ink)
						_stroke(img, Vector2(x + 8, y), Vector2(x + 8, y + 30), 3.0, ink)
					2:
						_stroke(img, Vector2(x, y + 30), Vector2(x + 10, y), 3.0, ink)
						_stroke(img, Vector2(x + 10, y), Vector2(x + 18, y + 30), 3.0, ink)
					_:
						_stroke(img, Vector2(x, y), Vector2(x + 16, y + 30), 3.0, ink)
						_stroke(img, Vector2(x + 16, y), Vector2(x, y + 30), 3.0, ink)
				x += 26
		for x in range(20, 236):
			for y in range(186, 206):
				if ((x + y) / 12) % 2 == 0:
					img.set_pixel(x, y, Color(0.5, 0.42, 0.18))
				else:
					img.set_pixel(x, y, Color(0.12, 0.12, 0.11))
		return img

	## A race poster: a dark sky, a low car's silhouette with tail lights, a block of invented script.
	static func p_poster(name: String) -> Image:
		var W := 256
		var H := 384
		var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 818 + absi(name.hash()) % 100
		var top := Color(0.22, 0.18, 0.2) if not name.ends_with("b") else Color(0.18, 0.2, 0.22)
		for y in H:
			for x in W:
				var t := float(y) / H
				var c := top.lerp(Color(0.5, 0.36, 0.26), clampf((t - 0.3) * 1.6, 0, 1))
				if t > 0.62:
					c = Color(0.1, 0.1, 0.11)
				var n := float(absi(hash(Vector2i(x, y))) % 100) / 100.0
				c = c.lightened(n * 0.04)
				img.set_pixel(x, y, c)
		# The car: a wedge.
		var pts := PackedVector2Array([Vector2(30, 236), Vector2(60, 214), Vector2(110, 206), Vector2(150, 186), Vector2(190, 190),
			Vector2(226, 214), Vector2(228, 238)])
		for y in range(180, 245):
			for x in range(20, 240):
				if Geometry2D.is_point_in_polygon(Vector2(x, y), pts):
					img.set_pixel(x, y, Color(0.06, 0.06, 0.07))
		for x in range(200, 226):
			for y in range(218, 224):
				img.set_pixel(x, y, Color(0.8, 0.3, 0.22))
		# Script.
		for row in 6:
			var y := 270.0 + row * (22.0 if row == 0 else 14.0)
			var h := 18.0 if row == 0 else 8.0
			var x := 24.0
			while x < (226.0 if row < 3 else 150.0):
				var nx := x + rng.randf_range(4, 10)
				_stroke(img, Vector2(x, y + h), Vector2(nx, y + rng.randf_range(0, h)), 2.6 if row == 0 else 1.2, Color(0.82, 0.78, 0.7))
				x = nx + (rng.randf_range(4, 8) if rng.randf() < 0.2 else 0.0)
		# Tears and tape.
		for p in [Vector2(10, 10), Vector2(W - 30, 10)]:
			for y in range(int(p.y), int(p.y) + 14):
				for x in range(int(p.x), int(p.x) + 20):
					img.set_pixel(x, y, Color(0.62, 0.6, 0.52))
		return img

	## A pegboard: brown hardboard with a grid of holes and painted tool outlines.
	static func p_peg(_name: String) -> Image:
		var S := 512
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		for y in S:
			for x in S:
				var n := float(absi(hash(Vector2i(x / 2, y / 2))) % 100) / 100.0
				var c := Color(0.36, 0.29, 0.22) * (0.92 + n * 0.1)
				if (x % 24 - 12) * (x % 24 - 12) + (y % 24 - 12) * (y % 24 - 12) < 10:
					c = Color(0.08, 0.07, 0.06)
				c.a = 1.0
				img.set_pixel(x, y, c)
		var ol := Color(0.62, 0.58, 0.5)
		for k in 7:
			var x := 40.0 + k * 64.0
			_stroke(img, Vector2(x, 60), Vector2(x, 200), 2.0, ol)
			_stroke(img, Vector2(x - 12, 60), Vector2(x + 12, 60), 2.0, ol)
		for k in 5:
			var x := 60.0 + k * 90.0
			_stroke(img, Vector2(x, 290), Vector2(x + 50, 250), 2.0, ol)
			_stroke(img, Vector2(x + 50, 250), Vector2(x + 60, 262), 2.0, ol)
		return img

	## A lightbox for the garage: a worn white face with dense invented script (borrowed from textures_hd).
	static func p_nothing(_name: String) -> Image:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.5, 0.5, 0.5))
		return img
