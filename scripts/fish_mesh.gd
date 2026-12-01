extends RefCounted
## Fish as low-poly meshes, from the species table (fish_data.gd): a body lofted through the stations of a side
## profile (`SHAPES`: [t along the body, half height, half width, lift]), eight points a ring, flat fins (drawn from
## both sides), a tail by kind, and a 256 x 128 skin painted from the species' four colours and its `mark`.
## Self-lit marks (alpha 0) are kept to small dots and one thin stripe. The mesh is one metre long, nose to -X, back
## to +Y; scale it to the fish. Everything is cached per species; the only random numbers come from an RNG seeded
## from the species id. `outline(id)` gives the same profile as a 2D polygon (the phone's journal and the kiosk).
## Junk (`j_*` ids) is a few boxes with a plain worn colour.

const Data := preload("res://scripts/fish_data.gd")
const RING := 8
const SKIN := Vector2i(256, 128)
const FIN_V := 0.1      # the skin's top strip (v under this) is fin membrane; so is u past TAIL_U
const TAIL_U := 0.84

## Each shape: `p` stations, `tail` [kind, length, half spread], `dorsal` [from t, to t, height] (or none),
## `anal` likewise, `pect` (side fins), `eye` [t, share of the way down].
const SHAPES := {
	"small": {"p": [[0.0, 0.012, 0.01, 0.0], [0.07, 0.05, 0.03, 0.0], [0.3, 0.085, 0.045, 0.0], [0.6, 0.07, 0.036, 0.0], [0.82, 0.03, 0.014, 0.0], [0.9, 0.018, 0.008, 0.0]],
		"tail": ["fork", 0.12, 0.1], "dorsal": [0.38, 0.56, 0.06], "anal": [0.6, 0.74, 0.04], "pect": true, "eye": [0.075, 0.38]},
	"carp": {"p": [[0.0, 0.02, 0.016, -0.01], [0.08, 0.085, 0.05, 0.0], [0.3, 0.15, 0.075, 0.01], [0.55, 0.14, 0.066, 0.01], [0.8, 0.06, 0.028, 0.0], [0.88, 0.042, 0.014, 0.0]],
		"tail": ["fork", 0.14, 0.13], "dorsal": [0.32, 0.68, 0.075], "anal": [0.62, 0.76, 0.055], "pect": true, "eye": [0.085, 0.4]},
	"goby": {"p": [[0.0, 0.03, 0.035, -0.01], [0.08, 0.075, 0.07, 0.0], [0.22, 0.085, 0.075, 0.0], [0.5, 0.062, 0.045, 0.0], [0.8, 0.034, 0.018, 0.0], [0.9, 0.026, 0.01, 0.0]],
		"tail": ["round", 0.11, 0.065], "dorsal": [0.3, 0.75, 0.05], "anal": [0.5, 0.78, 0.035], "pect": true, "eye": [0.09, 0.24]},
	"eel": {"p": [[0.0, 0.012, 0.012, 0.0], [0.04, 0.028, 0.024, 0.0], [0.15, 0.034, 0.028, 0.0], [0.6, 0.03, 0.022, 0.0], [0.9, 0.016, 0.008, 0.0], [0.97, 0.008, 0.004, 0.0]],
		"tail": ["round", 0.035, 0.014], "dorsal": [0.25, 0.97, 0.022], "anal": [0.4, 0.97, 0.018], "pect": false, "eye": [0.035, 0.36]},
	"salmon": {"p": [[0.0, 0.014, 0.012, 0.0], [0.08, 0.06, 0.04, 0.0], [0.32, 0.11, 0.06, 0.0], [0.6, 0.095, 0.05, 0.0], [0.82, 0.04, 0.02, 0.0], [0.89, 0.03, 0.01, 0.0]],
		"tail": ["fork", 0.13, 0.115], "dorsal": [0.4, 0.54, 0.07], "anal": [0.64, 0.76, 0.05], "pect": true, "eye": [0.08, 0.4]},
	"perch": {"p": [[0.0, 0.02, 0.014, -0.01], [0.09, 0.09, 0.045, 0.0], [0.3, 0.145, 0.06, 0.012], [0.58, 0.11, 0.045, 0.006], [0.8, 0.046, 0.02, 0.0], [0.88, 0.034, 0.01, 0.0]],
		"tail": ["fork", 0.13, 0.105], "dorsal": [0.24, 0.66, 0.11], "anal": [0.58, 0.74, 0.06], "pect": true, "eye": [0.09, 0.36]},
	"bream": {"p": [[0.0, 0.02, 0.012, -0.02], [0.08, 0.1, 0.03, 0.0], [0.32, 0.2, 0.042, 0.01], [0.56, 0.17, 0.036, 0.01], [0.8, 0.05, 0.016, 0.0], [0.87, 0.036, 0.009, 0.0]],
		"tail": ["fork", 0.14, 0.12], "dorsal": [0.3, 0.72, 0.06], "anal": [0.5, 0.76, 0.06], "pect": true, "eye": [0.09, 0.36]},
	"gar": {"p": [[0.0, 0.008, 0.008, 0.0], [0.16, 0.016, 0.014, 0.0], [0.24, 0.04, 0.03, 0.0], [0.5, 0.05, 0.036, 0.0], [0.8, 0.036, 0.022, 0.0], [0.91, 0.02, 0.008, 0.0]],
		"tail": ["fork", 0.1, 0.075], "dorsal": [0.72, 0.84, 0.05], "anal": [0.72, 0.84, 0.045], "pect": true, "eye": [0.2, 0.34]},
	"flat": {"p": [[0.0, 0.008, 0.01, 0.0], [0.1, 0.02, 0.1, 0.0], [0.34, 0.03, 0.3, 0.0], [0.5, 0.026, 0.2, 0.0], [0.62, 0.016, 0.04, 0.0], [0.7, 0.01, 0.012, 0.0]],
		"tail": ["whip", 0.3, 0.012], "dorsal": [], "anal": [], "pect": false, "eye": [0.16, 0.2]},
	"cat": {"p": [[0.0, 0.03, 0.05, -0.012], [0.06, 0.07, 0.09, 0.0], [0.2, 0.09, 0.095, 0.0], [0.5, 0.078, 0.06, 0.0], [0.8, 0.04, 0.022, 0.0], [0.9, 0.03, 0.01, 0.0]],
		"tail": ["round", 0.11, 0.08], "dorsal": [0.3, 0.42, 0.07], "anal": [0.55, 0.86, 0.04], "pect": true, "eye": [0.07, 0.2], "whiskers": true},
	"sturgeon": {"p": [[0.0, 0.006, 0.01, -0.02], [0.12, 0.03, 0.035, -0.008], [0.26, 0.07, 0.055, 0.0], [0.55, 0.068, 0.05, 0.0], [0.82, 0.032, 0.02, 0.0], [0.9, 0.022, 0.009, 0.004]],
		"tail": ["hetero", 0.13, 0.1], "dorsal": [0.7, 0.82, 0.05], "anal": [0.72, 0.82, 0.04], "pect": true, "eye": [0.17, 0.34]},
	"squid": {"p": [[0.0, 0.008, 0.008, 0.0], [0.1, 0.05, 0.05, 0.0], [0.3, 0.075, 0.075, 0.0], [0.5, 0.07, 0.07, 0.0], [0.56, 0.045, 0.045, 0.0], [0.64, 0.05, 0.05, 0.0]],
		"tail": ["arms", 0.36, 0.07], "dorsal": [], "anal": [], "pect": false, "eye": [0.6, 0.5], "mantle_fins": true},
}

static var _meshes := {}
static var _skins := {}


static func shape_of(id: String) -> Dictionary:
	var s := Data.by_id(id)
	return SHAPES.get(str(s.get("shape", "small")), SHAPES["small"])


static func _at(p: Array, t: float) -> Array:
	if t <= float(p[0][0]):
		return p[0]
	for i in range(1, p.size()):
		if t <= float(p[i][0]):
			var a: Array = p[i - 1]
			var b: Array = p[i]
			var k := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
			return [t, lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k)]
	return p[p.size() - 1]


static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var m := _junk_mesh(id) if Data.is_junk(id) else _fish_mesh(shape_of(id))
	_meshes[id] = m
	return m


static func _fish_mesh(sh: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof: Array = sh["p"]
	# Twice the stations, so the body curves.
	var stations := []
	for i in prof.size():
		stations.append(prof[i])
		if i < prof.size() - 1:
			var mid := (float(prof[i][0]) + float(prof[i + 1][0])) * 0.5
			var m := _at(prof, mid)
			# A little fuller than the straight line between stations.
			stations.append([mid, float(m[1]) * 1.06, float(m[2]) * 1.06, m[3]])
	var rings := []
	for s in stations:
		var ring := []
		for k in RING + 1:
			var a := TAU * float(k % RING) / float(RING)
			var y := float(s[3]) + float(s[1]) * cos(a)
			if cos(a) < 0.0:
				y = float(s[3]) + float(s[1]) * cos(a) * 0.92   # a flatter belly
			var v := FIN_V + 0.02 + (0.98 - FIN_V - 0.02) * (1.0 - cos(a)) * 0.5
			ring.append([Vector3(float(s[0]) - 0.5, y, float(s[2]) * sin(a)), Vector2(float(s[0]) * TAIL_U / 0.92, v)])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in RING:
			_quad(st, rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k])
	# Close the tail root.
	var last: Array = stations[stations.size() - 1]
	var end_t := float(last[0])
	var root_top := Vector3(end_t - 0.5, float(last[3]) + float(last[1]), 0.0)
	var root_bot := Vector3(end_t - 0.5, float(last[3]) - float(last[1]), 0.0)
	var tail: Array = sh["tail"]
	var tl := float(tail[1])
	var th := float(tail[2])
	var mid_y := float(last[3])
	var u0 := TAIL_U + 0.01
	match str(tail[0]):
		"fork":
			var up := Vector3(end_t - 0.5 + tl, mid_y + th, 0.0)
			var lo := Vector3(end_t - 0.5 + tl, mid_y - th, 0.0)
			var notch := Vector3(end_t - 0.5 + tl * 0.5, mid_y, 0.0)
			_fin(st, [root_top, up, notch], [Vector2(u0, 0.2), Vector2(1, 0.12), Vector2(0.93, 0.5)])
			_fin(st, [root_top, notch, root_bot], [Vector2(u0, 0.2), Vector2(0.93, 0.5), Vector2(u0, 0.8)])
			_fin(st, [root_bot, notch, lo], [Vector2(u0, 0.8), Vector2(0.93, 0.5), Vector2(1, 0.88)])
		"hetero":
			var up := Vector3(end_t - 0.5 + tl * 1.25, mid_y + th * 1.3, 0.0)
			var lo := Vector3(end_t - 0.5 + tl * 0.7, mid_y - th * 0.7, 0.0)
			var notch := Vector3(end_t - 0.5 + tl * 0.45, mid_y, 0.0)
			_fin(st, [root_top, up, notch], [Vector2(u0, 0.2), Vector2(1, 0.12), Vector2(0.93, 0.5)])
			_fin(st, [root_top, notch, root_bot], [Vector2(u0, 0.2), Vector2(0.93, 0.5), Vector2(u0, 0.8)])
			_fin(st, [root_bot, notch, lo], [Vector2(u0, 0.8), Vector2(0.93, 0.5), Vector2(1, 0.88)])
		"round":
			var pts := [root_top]
			for k in 5:
				var a := lerpf(-1.2, 1.2, float(k) / 4.0)
				pts.append(Vector3(end_t - 0.5 + tl * cos(a * 0.9), mid_y - th * sin(a), 0.0))
			pts.append(root_bot)
			for k in range(1, pts.size() - 1):
				_fin(st, [pts[0], pts[k], pts[k + 1]], [Vector2(u0, 0.2), Vector2(0.98, 0.2 + 0.1 * k), Vector2(0.98, 0.3 + 0.1 * k)])
		"whip":
			_fin(st, [root_top, Vector3(end_t - 0.5 + tl, mid_y, 0.0), root_bot], [Vector2(u0, 0.3), Vector2(1, 0.5), Vector2(u0, 0.7)])
			_fin(st, [root_top + Vector3(0, 0, th), Vector3(end_t - 0.5 + tl, mid_y, 0.0), root_top - Vector3(0, 0, th)],
				[Vector2(u0, 0.3), Vector2(1, 0.5), Vector2(u0, 0.7)])
		"arms":
			for k in 8:
				var a := TAU * float(k) / 8.0
				var out := Vector3(0.0, cos(a), sin(a))
				var side := Vector3(0.0, -sin(a), cos(a))
				var base := Vector3(end_t - 0.5, 0.0, 0.0) + out * 0.03
				var reach := tl * (1.25 if k % 4 == 1 else 1.0)
				var tip := Vector3(end_t - 0.5 + reach, 0.0, 0.0) + out * th * (1.4 if k % 4 == 1 else 0.8)
				_fin(st, [base - side * 0.012, tip, base + side * 0.012], [Vector2(u0, 0.4), Vector2(1, 0.5), Vector2(u0, 0.6)])
				_fin(st, [base - out * 0.012, tip, base + out * 0.012], [Vector2(u0, 0.4), Vector2(1, 0.5), Vector2(u0, 0.6)])
	# Back and belly fins.
	for spec in [[sh.get("dorsal", []), 1.0], [sh.get("anal", []), -1.0]]:
		var f: Array = spec[0]
		if f.is_empty():
			continue
		var sgn := float(spec[1])
		var t0 := float(f[0])
		var t1 := float(f[1])
		var h := float(f[2])
		var a := _at(prof, t0)
		var b := _at(prof, t1)
		var m := _at(prof, lerpf(t0, t1, 0.3))
		var pa := Vector3(t0 - 0.5, float(a[3]) + sgn * float(a[1]) * 0.9, 0.0)
		var pb := Vector3(t1 - 0.5, float(b[3]) + sgn * float(b[1]) * 0.9, 0.0)
		var pm := Vector3(lerpf(t0, t1, 0.3) - 0.5 + 0.02, float(m[3]) + sgn * (float(m[1]) + h), 0.0)
		var pn := Vector3(lerpf(t0, t1, 0.8) - 0.5 + 0.03, lerpf(pm.y, pb.y, 0.45), 0.0)
		_fin(st, [pa, pm, pn], [Vector2(t0, 0.07), Vector2(lerpf(t0, t1, 0.3), 0.0), Vector2(lerpf(t0, t1, 0.8), 0.02)])
		_fin(st, [pa, pn, pb], [Vector2(t0, 0.07), Vector2(lerpf(t0, t1, 0.8), 0.02), Vector2(t1, 0.07)])
	if sh.get("pect", false):
		var a := _at(prof, 0.24)
		for sgn in [1.0, -1.0]:
			var base := Vector3(0.24 - 0.5, float(a[3]) - float(a[1]) * 0.35, sgn * float(a[2]) * 0.9)
			_fin(st, [base, base + Vector3(0.11, -0.05, sgn * 0.05), base + Vector3(0.05, -0.085, sgn * 0.02)],
				[Vector2(0.3, 0.07), Vector2(0.4, 0.0), Vector2(0.36, 0.04)])
	if sh.get("whiskers", false):
		var a := _at(prof, 0.03)
		for sgn in [1.0, -1.0]:
			for k in 2:
				var base := Vector3(0.03 - 0.5, float(a[3]) - 0.01 - 0.012 * k, sgn * float(a[2]) * 0.8)
				var tip := base + Vector3(0.09 + 0.05 * k, -0.07 - 0.03 * k, sgn * (0.1 - 0.03 * k))
				_fin(st, [base + Vector3(0, 0.006, 0), tip, base - Vector3(0, 0.006, 0)], [Vector2(0.02, 0.56), Vector2(0.06, 0.56), Vector2(0.02, 0.6)])
	if sh.get("mantle_fins", false):
		for sgn in [1.0, -1.0]:
			_fin(st, [Vector3(-0.49, 0.0, 0.0), Vector3(-0.36, 0.0, sgn * 0.14), Vector3(-0.22, 0.0, sgn * 0.07)],
				[Vector2(0.02, 0.07), Vector2(0.1, 0.0), Vector2(0.2, 0.05)])
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_uv(v[1])
		st.add_vertex(v[0])


## A flat fin, drawn from both sides.
static func _fin(st: SurfaceTool, pts: Array, uvs: Array) -> void:
	for order in [[0, 1, 2], [0, 2, 1]]:
		for i in order:
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])


static func _box(st: SurfaceTool, c: Vector3, s: Vector3, turn := Basis.IDENTITY) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
		[Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
		[Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)],
	]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for f in faces:
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[i])
			st.add_vertex(c + turn * (f[i] * h))


## Junk: a few boxes, about its real size (metres), lying along X.
static func _junk_mesh(id: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"j_boot":
			_box(st, Vector3(0.0, -0.09, 0.0), Vector3(0.3, 0.07, 0.11))
			_box(st, Vector3(0.07, -0.02, 0.0), Vector3(0.15, 0.08, 0.1))
			_box(st, Vector3(-0.08, 0.08, 0.0), Vector3(0.13, 0.27, 0.1), Basis(Vector3(0, 0, 1), 0.08))
			_box(st, Vector3(-0.08, 0.22, 0.0), Vector3(0.15, 0.03, 0.12))
		"j_phone":
			_box(st, Vector3.ZERO, Vector3(0.16, 0.012, 0.075))
			_box(st, Vector3(0.0, 0.008, 0.0), Vector3(0.14, 0.004, 0.062))
		"j_rotor":
			_box(st, Vector3.ZERO, Vector3(0.42, 0.03, 0.04))
			_box(st, Vector3(0.2, 0.03, 0.0), Vector3(0.07, 0.06, 0.07))
			_box(st, Vector3(0.2, 0.065, 0.0), Vector3(0.3, 0.006, 0.035), Basis(Vector3.UP, 0.7))
			_box(st, Vector3(-0.2, 0.0, 0.0), Vector3(0.05, 0.07, 0.09))
		"j_can":
			_box(st, Vector3.ZERO, Vector3(0.12, 0.08, 0.08))
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.125, 0.06, 0.06), Basis(Vector3(1, 0, 0), PI / 4.0))
		_:
			for k in 7:
				var a := float(k) * 0.9
				_box(st, Vector3(0.1 * cos(a * 1.7), 0.05 * sin(a * 2.3), 0.07 * sin(a)), Vector3(0.3, 0.025, 0.025),
					Basis(Vector3(0.3, 1, 0.2).normalized(), a) * Basis(Vector3(0, 0, 1), a * 0.6))
	st.generate_normals()
	return st.commit()


# --- skins ----------------------------------------------------------------------------

static func _h(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0


static func _noise(x: float, y: float, seed: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(_h(xi, yi, seed), _h(xi + 1, yi, seed), fx), lerpf(_h(xi, yi + 1, seed), _h(xi + 1, yi + 1, seed), fx), fy)


static func skin(id: String) -> ImageTexture:
	if _skins.has(id):
		return _skins[id]
	var img := Image.create(SKIN.x, SKIN.y, false, Image.FORMAT_RGBA8)
	var seed := id.hash() & 0xffff
	if Data.is_junk(id):
		var base: Color = {"j_boot": Color(0.2, 0.17, 0.13), "j_phone": Color(0.12, 0.13, 0.15), "j_rotor": Color(0.36, 0.37, 0.38),
			"j_can": Color(0.4, 0.36, 0.28), "j_cable": Color(0.16, 0.2, 0.14)}.get(id, Color(0.3, 0.3, 0.3))
		for y in SKIN.y:
			for x in SKIN.x:
				var n := _noise(x * 0.12, y * 0.12, seed) * 0.5 + _noise(x * 0.5, y * 0.5, seed + 3) * 0.5
				var c := base * (0.7 + 0.6 * n)
				if _noise(x * 0.07, y * 0.09, seed + 9) > 0.66:
					c = c.lerp(Color(0.36, 0.2, 0.1), 0.55)   # rust and weed
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
		img.generate_mipmaps()
		_skins[id] = ImageTexture.create_from_image(img)
		return _skins[id]
	var s := Data.by_id(id)
	var sh := shape_of(id)
	var cols: Array = s["cols"]
	var back: Color = cols[0]
	var flank: Color = cols[1]
	var belly: Color = cols[2]
	var accent: Color = cols[3]
	var mark := str(s["mark"])
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var spots := []
	for i in 46:
		spots.append(Vector3(rng.randf_range(0.1, 0.8), rng.randf_range(0.02, 0.62), rng.randf_range(1.5, 3.6)))
	var eye: Array = sh["eye"]
	var eye_px := Vector2(float(eye[0]) * TAIL_U / 0.92 * SKIN.x, (FIN_V + 0.9 * float(eye[1]) * 0.6 + 0.06) * SKIN.y)
	var eye_r := 5.0 if str(s["shape"]) != "eel" and str(s["shape"]) != "gar" else 3.4
	var fin := back.lerp(accent, 0.3) * 0.8
	for y in SKIN.y:
		var v := float(y) / float(SKIN.y)
		var vv := clampf((v - FIN_V) / (1.0 - FIN_V), 0.0, 1.0)   # 0 the back, 1 the belly
		for x in SKIN.x:
			var u := float(x) / float(SKIN.x)
			var t := u * 0.92 / TAIL_U   # along the body
			var c: Color
			var lit := false
			if u > TAIL_U or v < FIN_V:
				# Fin membrane: rays, a darker edge.
				var ray := 0.82 + 0.18 * sin((u * 150.0) if v < FIN_V else (v * 60.0 + u * 20.0))
				c = fin * ray * (0.85 + 0.3 * _noise(x * 0.2, y * 0.2, seed))
			else:
				c = back.lerp(flank, smoothstep(0.08, 0.42, vv))
				c = c.lerp(belly, smoothstep(0.52, 0.92, vv))
				var grain := _noise(x * 0.35, y * 0.35, seed) * 0.6 + _noise(x * 0.09, y * 0.09, seed + 1) * 0.4
				c = c * (0.86 + 0.28 * grain)
				match mark:
					"scales", "tag":
						var row := floorf(vv * 15.0)
						var sx := fposmod(t * 34.0 + 0.5 * fmod(row, 2.0), 1.0)
						var sy := fposmod(vv * 15.0, 1.0)
						var edge := maxf(absf(sx - 0.5) * 2.0, sy)
						if vv < 0.78 and t > 0.14:
							c = c * (1.0 - 0.3 * smoothstep(0.7, 1.0, edge)) + accent * 0.1 * smoothstep(0.5, 0.0, edge)
						if mark == "tag" and absf(t - 0.47) < 0.02 and vv < 0.1:
							c = accent    # the farm's tag, clipped through the back
					"line":
						if absf(vv - 0.44) < 0.022 and t > 0.12:
							c = c.lerp(accent, 0.7)
					"bars":
						var bar := sin(t * 46.0 + sin(vv * 6.0) * 0.8)
						if bar > 0.35 and vv < 0.62 and t > 0.14:
							c = c.lerp(back * 0.55, 0.6 * smoothstep(0.62, 0.3, vv))
					"blotch":
						var b := _noise(t * 16.0, vv * 7.0, seed + 5)
						if b > 0.56 and vv < 0.7:
							c = c.lerp(accent, 0.55)
					"spots", "rivets":
						for sp: Vector3 in spots:
							var d := Vector2((t - sp.x) * SKIN.x * 0.9, (vv - sp.y) * SKIN.y).length()
							if mark == "rivets":
								var gx := fposmod(t * 22.0, 1.0) - 0.5
								var gy := fposmod(vv * 6.0, 1.0) - 0.5
								if Vector2(gx * 10.0, gy * 16.0).length() < 1.3 and vv < 0.6 and t > 0.26:
									c = accent * 0.9
								break
							if d < sp.z:
								c = c.lerp(accent * 0.7, 0.8)
								break
					"spine":
						# You can see through it: the spine, and what it last ate.
						if absf(vv - 0.4 - 0.03 * sin(t * 60.0)) < 0.03 and t > 0.08:
							c = c.lerp(Color(0.9, 0.92, 0.9), 0.5)
						if Vector2((t - 0.16) * 9.0, (vv - 0.55) * 3.0).length() < 0.35:
							c = c.lerp(accent, 0.6)
					"sheen":
						var band := sin(t * 20.0 + vv * 9.0 + _noise(t * 8.0, vv * 5.0, seed + 2) * 5.0)
						if vv < 0.7:
							c = c.lerp(accent.lerp(Color(0.5, 0.42, 0.5), 0.5 + 0.5 * sin(t * 9.0)), 0.22 * (0.5 + 0.5 * band))
					"lights":
						var gx := fposmod(t * 15.0, 1.0) - 0.5
						if Vector2(gx * 15.0, (vv - 0.5) * SKIN.y * 0.9).length() < 2.4 and t > 0.12 and t < 0.88:
							c = accent
							lit = true
					"stripe_glow":
						if absf(vv - 0.45) < 0.016 and t > 0.2 and t < 0.86:
							c = accent
							lit = true
					"plates":
						for row_v in [0.08, 0.45, 0.82]:
							var gx := fposmod(t * 16.0, 1.0) - 0.5
							if absf(vv - row_v) < 0.06 and absf(gx) < 0.34 and t > 0.16:
								c = c.lerp(accent, 0.45 * (1.0 - absf(gx) * 2.0)) * (1.1 - absf(vv - row_v) * 3.0)
					"ember":
						c = c.lerp(accent, 0.6 * smoothstep(0.3, 0.0, t) * smoothstep(0.3, 0.8, vv))
					"blind":
						c = c.lerp(accent, 0.3 * smoothstep(0.25, 0.0, t)) * (0.95 + 0.1 * _noise(t * 30.0, vv * 12.0, seed + 7))
					"patches":
						var p := _noise(t * 7.0, vv * 3.2, seed + 4)
						if p > 0.6:
							c = c.lerp(back, 0.85)
						elif p < 0.3 and vv < 0.75:
							c = c.lerp(accent, 0.8)
						elif vv < 0.8:
							c = c.lerp(flank, 0.6)
					"wire":
						if Vector2((t - 0.03) * 22.0, (vv - 0.56) * 5.0).length() < 0.32:
							c = accent
							lit = true
				# Gill line and mouth.
				var gill := t - float(eye[0]) * 2.1 - 0.02 * sin(vv * 5.0)
				if absf(gill) < 0.006 and vv > 0.15 and vv < 0.8 and str(s["shape"]) != "squid":
					c = c * 0.6
				if mark != "blind":
					var d := Vector2(float(x) - eye_px.x, float(y) - eye_px.y).length()
					if d < eye_r * 0.55:
						c = Color(0.03, 0.03, 0.04)
					elif d < eye_r:
						c = Color(0.74, 0.7, 0.52) if not s["glow"] else accent.lerp(Color(0.8, 0.8, 0.7), 0.5)
			img.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 0.0 if lit else 1.0))
	img.generate_mipmaps()
	_skins[id] = ImageTexture.create_from_image(img)
	return _skins[id]


# --- 2D ---------------------------------------------------------------------------------

## The side view as a polygon: x 0 (nose) to about 1, y down, centred on 0. For flat drawings of a fish.
static func outline(id: String) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if Data.is_junk(id):
		return PackedVector2Array([Vector2(0.1, -0.12), Vector2(0.9, -0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.12)])
	var sh := shape_of(id)
	var prof: Array = sh["p"]
	var flat := str(Data.by_id(id).get("shape", "")) == "flat"
	for s in prof:   # along the back (a flat fish is drawn from above: its width)
		pts.append(Vector2(float(s[0]), -(float(s[3]) + (float(s[2]) if flat else float(s[1])))))
	var last: Array = prof[prof.size() - 1]
	var e := float(last[0])
	var tail: Array = sh["tail"]
	var tl := float(tail[1])
	var th := float(tail[2])
	match str(tail[0]):
		"fork", "hetero":
			pts.append(Vector2(e + tl, -th))
			pts.append(Vector2(e + tl * 0.5, 0.0))
			pts.append(Vector2(e + tl, th))
		"arms":
			pts.append(Vector2(e + tl, -th * 1.2))
			pts.append(Vector2(e + tl * 0.4, -0.01))
			pts.append(Vector2(e + tl * 1.2, 0.0))
			pts.append(Vector2(e + tl * 0.4, 0.01))
			pts.append(Vector2(e + tl, th * 1.2))
		"whip":
			pts.append(Vector2(e + tl, 0.0))
		_:
			pts.append(Vector2(e + tl * 0.8, -th))
			pts.append(Vector2(e + tl, 0.0))
			pts.append(Vector2(e + tl * 0.8, th))
	for i in range(prof.size() - 1, 0, -1):   # back along the belly (the nose point is already in)
		var s: Array = prof[i]
		pts.append(Vector2(float(s[0]), -(float(s[3]) - (float(s[2]) if flat else float(s[1])))))
	return pts
