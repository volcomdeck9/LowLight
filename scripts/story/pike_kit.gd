extends RefCounted
## Pike's flat: the mesh kit (bevelled boxes, plates, cylinders batched per material under one node) and the small
## textures painted for it (uniform, banknotes, ledger, the photo of Roan's boat, certificates, the TV, the burner).
## No random numbers: every speck comes from a hash. Used by pike.gd only.

var root: Node3D
var make_mat: Callable           # key -> ShaderMaterial
var sts := {}                    # key -> SurfaceTool
var tris := 0


func _init(r: Node3D, m: Callable) -> void:
	root = r
	make_mat = m


func _st(key: String) -> SurfaceTool:
	if not sts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[key] = st
	return sts[key]


## One triangle wound to face `facing` (Godot's front faces are clockwise seen from the front).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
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
	var fn := facing.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(fn)
		st.set_uv(v[1])
		st.add_vertex(v[0])
	tris += 1


func _quad(st: SurfaceTool, p: Array, uv: Array, facing: Vector3) -> void:
	_tri(st, p[0], p[1], p[2], uv[0], uv[1], uv[2], facing)
	_tri(st, p[0], p[2], p[3], uv[0], uv[2], uv[3], facing)


## Box-projected UV of local point `q` on a face with normal `n`, `tile` metres a repeat.
static func _uv(q: Vector3, n: Vector3, tile: float) -> Vector2:
	var a := n.abs()
	if a.y >= a.x and a.y >= a.z:
		return Vector2(q.x, q.z) / tile
	if a.x >= a.z:
		return Vector2(q.z * signf(n.x), -q.y) / tile
	return Vector2(-q.x * signf(n.z), -q.y) / tile


## A box with its edges cut by `bevel` (0: a plain box): centre `c`, full size `s`, turned by `rot`.
func box(key: String, c: Vector3, s: Vector3, bevel := 0.0, rot := Basis(), tile := 1.0) -> void:
	var st := _st(key)
	var h := s * 0.5
	var b := clampf(bevel, 0.0, minf(h.x, minf(h.y, h.z)) * 0.45)
	var put := func(points: Array, n: Vector3) -> void:
		var w: Array = []
		var uv: Array = []
		for q: Vector3 in points:
			w.append(c + rot * q)
			uv.append(_uv(q + c, n, tile))
		var fn: Vector3 = rot * n
		if w.size() == 3:
			_tri(st, w[0], w[1], w[2], uv[0], uv[1], uv[2], fn)
		else:
			_quad(st, w, uv, fn)
	var P := func(sx: float, sy: float, sz: float, axis: int) -> Vector3:
		match axis:
			0: return Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
			1: return Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
		return Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
	# The six faces.
	for s1 in [-1.0, 1.0]:
		put.call([P.call(s1, -1.0, -1.0, 0), P.call(s1, 1.0, -1.0, 0), P.call(s1, 1.0, 1.0, 0), P.call(s1, -1.0, 1.0, 0)], Vector3(s1, 0, 0))
		put.call([P.call(-1.0, s1, -1.0, 1), P.call(1.0, s1, -1.0, 1), P.call(1.0, s1, 1.0, 1), P.call(-1.0, s1, 1.0, 1)], Vector3(0, s1, 0))
		put.call([P.call(-1.0, -1.0, s1, 2), P.call(1.0, -1.0, s1, 2), P.call(1.0, 1.0, s1, 2), P.call(-1.0, 1.0, s1, 2)], Vector3(0, 0, s1))
	if b <= 0.0:
		return
	for sa in [-1.0, 1.0]:
		for sb in [-1.0, 1.0]:
			# x-y edges (run along z), x-z edges (along y), y-z edges (along x).
			put.call([P.call(sa, sb, -1.0, 0), P.call(sa, sb, 1.0, 0), P.call(sa, sb, 1.0, 1), P.call(sa, sb, -1.0, 1)],
				Vector3(sa, sb, 0).normalized())
			put.call([P.call(sa, -1.0, sb, 0), P.call(sa, 1.0, sb, 0), P.call(sa, 1.0, sb, 2), P.call(sa, -1.0, sb, 2)],
				Vector3(sa, 0, sb).normalized())
			put.call([P.call(-1.0, sa, sb, 1), P.call(1.0, sa, sb, 1), P.call(1.0, sa, sb, 2), P.call(-1.0, sa, sb, 2)],
				Vector3(0, sa, sb).normalized())
			for sc in [-1.0, 1.0]:
				put.call([P.call(sa, sb, sc, 0), P.call(sa, sb, sc, 1), P.call(sa, sb, sc, 2)], Vector3(sa, sb, sc).normalized())


## A flat picture: a quad of size (w, h) at `c` facing rot's +Z, the whole texture on it (u along +X, v down).
func plate(key: String, c: Vector3, w: float, h: float, rot := Basis(), u0 := Vector2(0, 0), u1 := Vector2(1, 1)) -> void:
	var st := _st(key)
	var x := rot.x * w * 0.5
	var y := rot.y * h * 0.5
	_quad(st, [c - x + y, c + x + y, c + x - y, c - x - y],
		[Vector2(u0.x, u0.y), Vector2(u1.x, u0.y), Vector2(u1.x, u1.y), Vector2(u0.x, u1.y)], rot.z)


## A cylinder standing on `base` along rot's +Y: radius r, height h, `sides` facets, capped.
func cyl(key: String, base: Vector3, r: float, h: float, sides := 10, rot := Basis(), tile := 1.0, r_top := -1.0) -> void:
	var st := _st(key)
	var rt := r if r_top < 0.0 else r_top
	var top := base + rot.y * h
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var d0 := rot.x * cos(a0) + rot.z * sin(a0)
		var d1 := rot.x * cos(a1) + rot.z * sin(a1)
		var mid := (d0 + d1).normalized()
		var u0 := float(i) / float(sides) * TAU * r / tile
		var u1 := float(i + 1) / float(sides) * TAU * r / tile
		_quad(st, [base + d0 * r, base + d1 * r, top + d1 * rt, top + d0 * rt],
			[Vector2(u0, h / tile), Vector2(u1, h / tile), Vector2(u1, 0), Vector2(u0, 0)], mid)
		_tri(st, top, top + d0 * rt, top + d1 * rt, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5),
			Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), rot.y)
		_tri(st, base, base + d0 * r, base + d1 * r, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5),
			Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), -rot.y)


## One MeshInstance3D per material under `root`.
func commit() -> Array:
	var out: Array = []
	for key in sts:
		var st: SurfaceTool = sts[key]
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "m_" + str(key)
		mi.mesh = mesh
		mi.material_override = make_mat.call(key)
		root.add_child(mi)
		out.append(mi)
	sts.clear()
	return out


# --- textures ------------------------------------------------------------------------------------

static func _h(a: int, b: int) -> float:
	var n := sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453
	return n - floorf(n)


static func _speck(img: Image, amount: float, salt: int) -> void:
	var s := img.get_width()
	for y in s:
		for x in s:
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var k := 1.0 + (_h(x + salt, y * 3 + salt) - 0.5) * amount
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k, 1.0))


## Scribbled handwriting along a line: invented strokes, no real letters.
static func _script(img: Image, x0: int, y0: int, x1: int, ink: Color, size: int, salt: int) -> void:
	var x := x0
	var i := 0
	while x < x1 - size:
		var gap := _h(i, salt) < 0.16
		if gap:
			x += size
		else:
			var hgt := int(size * (0.5 + _h(i + 3, salt) * 0.9))
			var ww := maxi(2, int(size * (0.35 + _h(i + 7, salt) * 0.5)))
			img.fill_rect(Rect2i(x, y0 - hgt, 1, hgt), ink)
			if _h(i + 11, salt) < 0.6:
				img.fill_rect(Rect2i(x, y0 - hgt / 2, ww, 1), ink)
			if _h(i + 13, salt) < 0.45:
				img.fill_rect(Rect2i(x + ww - 1, y0 - hgt, 1, hgt), ink)
			if _h(i + 17, salt) < 0.3:
				img.fill_rect(Rect2i(x, y0 - 1, ww, 1), ink)
			x += ww + 1
		i += 1


static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static var _cache := {}


static func tex(name: String) -> ImageTexture:
	if _cache.has(name):
		return _cache[name]
	var img: Image
	match name:
		"uniform": img = _uniform()
		"cash": img = _cash()
		"ledger": img = _ledger()
		"photo": img = _photo()
		"cert": img = _cert()
		"tv_on": img = _tv(true)
		"tv_off": img = _tv(false)
		"burner": img = _burner()
		"carton": img = _carton()
		"shoebox": img = _shoebox()
		"cork": img = _cork()
		"rug": img = _rug()
		"plate_no": img = _plate_no()
		"buzzer": img = _buzzer()
		"coffee": img = _coffee()
		"binders": img = _binders()
		"paper": img = _paper()
		_: img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var t := _tex(img)
	_cache[name] = t
	return t


static func _blank(c: Color, s := 256) -> Image:
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return img


## Navy wool: twill lines, a scuffed silver reflective band, sergeant's chevrons, a shoulder patch.
static func _uniform() -> Image:
	var img := _blank(Color(0.11, 0.13, 0.19))
	for y in 256:
		for x in 256:
			if (x + y) % 4 == 0:
				img.set_pixel(x, y, Color(0.09, 0.11, 0.16))
	img.fill_rect(Rect2i(0, 150, 256, 18), Color(0.55, 0.57, 0.58))
	for x in 256:
		if _h(x, 9) < 0.35:
			img.fill_rect(Rect2i(x, 150 + int(_h(x, 3) * 14.0), 1, 4), Color(0.36, 0.37, 0.38))
	for k in 3:
		for t in 5:
			img.fill_rect(Rect2i(30 + t, 40 + k * 14 + t, 26 - t * 2, 3), Color(0.62, 0.58, 0.44))
	img.fill_rect(Rect2i(180, 30, 46, 54), Color(0.2, 0.22, 0.3))
	img.fill_rect(Rect2i(184, 34, 38, 46), Color(0.42, 0.40, 0.30))
	img.fill_rect(Rect2i(192, 44, 22, 24), Color(0.13, 0.15, 0.22))
	_speck(img, 0.18, 1)
	return img


## Banknote bundles seen from above: grey-green notes, a darker band, red rubber bands (the Clinkers' colour).
static func _cash() -> Image:
	var img := _blank(Color(0.36, 0.40, 0.33))
	for y in 256:
		for x in 256:
			var k := 0.9 + 0.2 * _h(x / 3, y / 3)
			if (x / 8 + y / 6) % 5 == 0:
				k *= 0.86
			var c := Color(0.38 * k, 0.42 * k, 0.35 * k)
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(90, 0, 76, 256), Color(0.26, 0.30, 0.25))
	img.fill_rect(Rect2i(104, 0, 48, 256), Color(0.46, 0.47, 0.40))
	for y in range(20, 256, 64):
		img.fill_rect(Rect2i(0, y, 256, 7), Color(0.48, 0.12, 0.10))
		img.fill_rect(Rect2i(0, y + 2, 256, 2), Color(0.62, 0.2, 0.16))
	_script(img, 110, 120, 150, Color(0.2, 0.22, 0.18), 10, 4)
	_speck(img, 0.12, 2)
	return img


## A ruled page of dates, initials and sums in a crude code.
static func _ledger() -> Image:
	var img := _blank(Color(0.78, 0.74, 0.64))
	img.fill_rect(Rect2i(0, 0, 14, 256), Color(0.62, 0.32, 0.28))
	for y in range(24, 256, 14):
		img.fill_rect(Rect2i(16, y, 240, 1), Color(0.55, 0.62, 0.70))
	img.fill_rect(Rect2i(40, 0, 1, 256), Color(0.75, 0.42, 0.40))
	var ink := Color(0.10, 0.12, 0.22)
	for r in 16:
		var y := 36 + r * 14
		_script(img, 18, y, 38, ink, 8, r * 31)
		_script(img, 46, y, 120, ink, 8, r * 31 + 7)
		_script(img, 132, y, 200, ink, 8, r * 31 + 13)
		if _h(r, 77) < 0.45:
			img.fill_rect(Rect2i(210, y - 6, 26, 6), Color(0.12, 0.14, 0.24))   # a sum boxed
			img.fill_rect(Rect2i(212, y - 4, 22, 2), Color(0.78, 0.74, 0.64))
	_speck(img, 0.08, 3)
	return img


## A night photo of a long low boat at the quay, a ring of pen round it and notes in the margin.
static func _photo() -> Image:
	var img := _blank(Color(0.92, 0.9, 0.85))
	var pic := Rect2i(14, 14, 228, 160)
	for y in range(pic.position.y, pic.end.y):
		var t := float(y - pic.position.y) / float(pic.size.y)
		var sky := Color(0.08, 0.09, 0.14).lerp(Color(0.16, 0.14, 0.16), t)
		img.fill_rect(Rect2i(pic.position.x, y, pic.size.x, 1), sky)
	img.fill_rect(Rect2i(14, 120, 228, 54), Color(0.05, 0.07, 0.09))                 # water
	for k in 22:
		img.fill_rect(Rect2i(14 + int(_h(k, 5) * 220.0), 124 + int(_h(k, 6) * 46.0), 6 + int(_h(k, 7) * 14.0), 1),
			Color(0.55, 0.45, 0.28))                                                     # lamp streaks on the water
	img.fill_rect(Rect2i(14, 96, 228, 24), Color(0.20, 0.20, 0.21))                  # the quay
	img.fill_rect(Rect2i(60, 108, 130, 16), Color(0.14, 0.15, 0.16))                 # hull
	img.fill_rect(Rect2i(66, 104, 118, 4), Color(0.30, 0.30, 0.28))
	img.fill_rect(Rect2i(110, 88, 40, 16), Color(0.22, 0.22, 0.22))                  # wheelhouse
	img.fill_rect(Rect2i(116, 92, 10, 6), Color(0.85, 0.68, 0.38))
	img.fill_rect(Rect2i(160, 74, 2, 30), Color(0.3, 0.3, 0.3))                      # mast
	for a in 64:
		var ang := TAU * float(a) / 64.0
		img.fill_rect(Rect2i(125 + int(cos(ang) * 78.0), 106 + int(sin(ang) * 30.0), 3, 3), Color(0.72, 0.12, 0.10))
	var ink := Color(0.12, 0.12, 0.3)
	_script(img, 18, 196, 140, ink, 10, 11)
	_script(img, 18, 214, 110, ink, 10, 12)
	_script(img, 150, 200, 236, Color(0.68, 0.10, 0.08), 12, 13)
	img.fill_rect(Rect2i(148, 206, 90, 2), Color(0.68, 0.10, 0.08))
	_script(img, 18, 236, 200, ink, 9, 14)
	return img


## A framed certificate: cream card, a border, a seal, lines of script.
static func _cert() -> Image:
	var img := _blank(Color(0.82, 0.78, 0.66))
	img.fill_rect(Rect2i(10, 10, 236, 236), Color(0.42, 0.36, 0.22))
	img.fill_rect(Rect2i(14, 14, 228, 228), Color(0.84, 0.80, 0.68))
	_script(img, 60, 56, 196, Color(0.18, 0.16, 0.12), 16, 21)
	for r in 6:
		_script(img, 40, 96 + r * 18, 216, Color(0.3, 0.28, 0.24), 8, 30 + r)
	for a in 40:
		var ang := TAU * float(a) / 40.0
		var rr := 18.0 + 3.0 * float(a % 2)
		img.fill_rect(Rect2i(190 + int(cos(ang) * rr), 206 + int(sin(ang) * rr), 4, 4), Color(0.62, 0.48, 0.2))
	img.fill_rect(Rect2i(178, 194, 24, 24), Color(0.66, 0.52, 0.22))
	_script(img, 40, 214, 140, Color(0.1, 0.1, 0.2), 12, 44)
	_speck(img, 0.06, 5)
	return img


## The TV: on, a news loop (self-lit: alpha 0 means lit); off, dark glass with a sheen.
static func _tv(on: bool) -> Image:
	var img := _blank(Color(0.03, 0.035, 0.04))
	if not on:
		for y in 256:
			for x in 256:
				var g := clampf(0.07 - absf(float(x - y) - 40.0) / 900.0, 0.0, 0.07)
				if g > 0.0:
					img.set_pixel(x, y, Color(0.04 + g, 0.045 + g, 0.05 + g))
		return img
	var lit := func(r: Rect2i, c: Color) -> void:
		img.fill_rect(r, Color(c.r, c.g, c.b, 0.0))
	lit.call(Rect2i(0, 0, 256, 256), Color(0.10, 0.16, 0.26))
	lit.call(Rect2i(0, 0, 256, 150), Color(0.22, 0.30, 0.40))
	lit.call(Rect2i(140, 30, 100, 120), Color(0.12, 0.10, 0.12))                      # a burnt-out storefront
	lit.call(Rect2i(150, 50, 30, 40), Color(0.80, 0.42, 0.18))
	lit.call(Rect2i(30, 40, 70, 110), Color(0.55, 0.50, 0.46))                         # the anchor
	lit.call(Rect2i(46, 30, 36, 34), Color(0.62, 0.50, 0.42))
	lit.call(Rect2i(0, 176, 256, 40), Color(0.62, 0.10, 0.10))                         # the ticker band
	lit.call(Rect2i(0, 216, 256, 40), Color(0.06, 0.08, 0.12))
	for k in 24:
		lit.call(Rect2i(8 + k * 10, 188, 6, 14), Color(0.92, 0.90, 0.86))
	for k in 18:
		lit.call(Rect2i(8 + k * 13, 228, 9, 10), Color(0.7, 0.74, 0.8))
	for y in range(0, 256, 3):
		for x in 256:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * 0.82, c.g * 0.82, c.b * 0.82, 0.0))
	return img


## The burner phone: a cheap grey slab, its little screen lit with a message.
static func _burner() -> Image:
	var img := _blank(Color(0.18, 0.18, 0.19))
	img.fill_rect(Rect2i(30, 20, 196, 120), Color(0.06, 0.07, 0.08))
	img.fill_rect(Rect2i(36, 26, 184, 108), Color(0.30, 0.52, 0.42, 0.0))
	img.fill_rect(Rect2i(36, 26, 184, 20), Color(0.18, 0.36, 0.30, 0.0))
	for r in 3:
		for k in 14:
			if _h(k, r + 40) < 0.8:
				img.fill_rect(Rect2i(44 + k * 12, 60 + r * 22, 8, 10), Color(0.06, 0.14, 0.10, 0.0))
	for r in 4:
		for c in 3:
			img.fill_rect(Rect2i(46 + c * 58, 156 + r * 24, 46, 16), Color(0.28, 0.28, 0.30))
			img.fill_rect(Rect2i(46 + c * 58, 170 + r * 24, 46, 2), Color(0.1, 0.1, 0.1))
	_speck(img, 0.1, 6)
	return img


## A takeaway carton: white card, a red stamp of invented script, grease.
static func _carton() -> Image:
	var img := _blank(Color(0.80, 0.78, 0.72))
	img.fill_rect(Rect2i(70, 80, 116, 70), Color(0.58, 0.16, 0.12))
	_script(img, 80, 130, 176, Color(0.86, 0.82, 0.74), 22, 50)
	for k in 6:
		var cx := int(_h(k, 51) * 220.0) + 18
		var cy := int(_h(k, 52) * 220.0) + 18
		var r := 8 + int(_h(k, 53) * 16.0)
		for y in range(-r, r):
			for x in range(-r, r):
				if x * x + y * y < r * r and cx + x >= 0 and cx + x < 256 and cy + y >= 0 and cy + y < 256:
					var c := img.get_pixel(cx + x, cy + y)
					img.set_pixel(cx + x, cy + y, Color(c.r * 0.86, c.g * 0.82, c.b * 0.7))
	_speck(img, 0.06, 7)
	return img


static func _shoebox() -> Image:
	var img := _blank(Color(0.42, 0.33, 0.24))
	img.fill_rect(Rect2i(0, 0, 256, 40), Color(0.30, 0.24, 0.18))
	img.fill_rect(Rect2i(30, 90, 90, 50), Color(0.78, 0.74, 0.66))
	_script(img, 36, 120, 114, Color(0.2, 0.2, 0.2), 12, 60)
	_speck(img, 0.14, 8)
	return img


static func _cork() -> Image:
	var img := _blank(Color(0.52, 0.40, 0.26))
	for y in 256:
		for x in 256:
			var k := 0.8 + 0.4 * _h(x, y)
			img.set_pixel(x, y, Color(0.50 * k, 0.38 * k, 0.24 * k))
	return img


## A worn flatweave rug: dull rust and grey bands.
static func _rug() -> Image:
	var img := _blank(Color(0.30, 0.22, 0.18))
	for y in 256:
		var band := (y / 16) % 4
		var c: Color = [Color(0.32, 0.22, 0.18), Color(0.24, 0.23, 0.22), Color(0.38, 0.28, 0.20), Color(0.20, 0.17, 0.16)][band]
		for x in 256:
			var k := 0.85 + 0.25 * _h(x / 2, y) + (0.08 if (x / 6 + y / 6) % 2 == 0 else 0.0)
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))
	img.fill_rect(Rect2i(0, 0, 256, 8), Color(0.16, 0.14, 0.13))
	img.fill_rect(Rect2i(0, 248, 256, 8), Color(0.16, 0.14, 0.13))
	return img


## The flat's number plate over the street door: a small lit box of script.
static func _plate_no() -> Image:
	var img := _blank(Color(0.16, 0.17, 0.18))
	img.fill_rect(Rect2i(12, 60, 232, 136), Color(0.78, 0.86, 0.88, 0.0))
	_script(img, 40, 160, 220, Color(0.08, 0.1, 0.12, 0.0), 70, 70)
	return img


static func _buzzer() -> Image:
	var img := _blank(Color(0.40, 0.41, 0.42))
	for r in 6:
		img.fill_rect(Rect2i(40, 30 + r * 34, 120, 22), Color(0.82, 0.80, 0.72))
		_script(img, 46, 48 + r * 34, 150, Color(0.15, 0.15, 0.15), 10, 80 + r)
		img.fill_rect(Rect2i(176, 32 + r * 34, 22, 18), Color(0.2, 0.2, 0.22))
		img.fill_rect(Rect2i(180, 36 + r * 34, 14, 10), Color(0.6, 0.85, 0.9, 0.0) if r == 3 else Color(0.5, 0.5, 0.52))
	_speck(img, 0.12, 9)
	return img


## The coffee machine's face: brushed steel, a small lit display, a drip tray grille.
static func _coffee() -> Image:
	var img := _blank(Color(0.20, 0.20, 0.21))
	for y in 256:
		for x in 256:
			var k := 0.9 + 0.2 * _h(3, y)
			img.set_pixel(x, y, Color(0.22 * k, 0.22 * k, 0.23 * k))
	img.fill_rect(Rect2i(60, 26, 136, 40), Color(0.04, 0.05, 0.05))
	img.fill_rect(Rect2i(70, 34, 70, 22), Color(0.4, 0.75, 0.8, 0.0))
	img.fill_rect(Rect2i(160, 38, 18, 18), Color(0.85, 0.5, 0.2, 0.0))
	img.fill_rect(Rect2i(40, 200, 176, 40), Color(0.10, 0.10, 0.11))
	for x in range(44, 212, 8):
		img.fill_rect(Rect2i(x, 204, 3, 32), Color(0.3, 0.3, 0.32))
	return img


## A shelf of precinct binders seen from the front: spines in dull colours with label slots.
static func _binders() -> Image:
	var img := _blank(Color(0.1, 0.1, 0.1))
	var x := 0
	var i := 0
	while x < 256:
		var w := 18 + int(_h(i, 90) * 16.0)
		var c: Color = [Color(0.18, 0.22, 0.30), Color(0.30, 0.26, 0.20), Color(0.22, 0.24, 0.22), Color(0.36, 0.34, 0.30),
			Color(0.08, 0.08, 0.09)][i % 5]
		img.fill_rect(Rect2i(x, 0, w - 2, 256), c)
		img.fill_rect(Rect2i(x + 3, 40, w - 8, 50), Color(0.78, 0.76, 0.68))
		_script(img, x + 4, 70, x + w - 4, Color(0.2, 0.2, 0.2), 6, i + 91)
		img.fill_rect(Rect2i(x + w / 2 - 3, 190, 6, 18), Color(0.05, 0.05, 0.05))
		x += w
		i += 1
	_speck(img, 0.1, 10)
	return img


## Loose paper: a printed form with a few lines.
static func _paper() -> Image:
	var img := _blank(Color(0.80, 0.79, 0.74))
	for r in 12:
		_script(img, 20, 30 + r * 18, 160 + int(_h(r, 95) * 80.0), Color(0.25, 0.25, 0.28), 7, 96 + r)
	img.fill_rect(Rect2i(16, 12, 224, 3), Color(0.3, 0.32, 0.4))
	return img
