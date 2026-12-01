extends RefCounted
## The clinic's own textures (story/clinic.gd): stained wall tile, floor tile, vinyl, the cross sign, the poster
## atlas (invented script only), the monitor trace, the tank's fluid, glass block, the chip reader's slot, the dead
## and the static TV, Keel Corp memorabilia. Painted from seeds of their own (never a shared RNG), kept in
## user://texcache/clinic/ until this script changes. Alpha 0 marks self-lit texels (ps1.gdshader).

const Hd := preload("res://scripts/textures_hd.gd")
const CACHE := "user://texcache/clinic/"

static var _stamp := ""
static var _mem := {}


static func get_tex(name: String) -> ImageTexture:
	if _mem.has(name):
		return _mem[name]
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/story/clinic_tex.gd")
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
		var script: GDScript = load("res://scripts/story/clinic_tex.gd")
		var img: Image = script.call("_" + name)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
		DirAccess.make_dir_recursive_absolute(CACHE)
		ResourceSaver.save(tex, path)
	_mem[name] = tex
	return tex


# --- kit ----------------------------------------------------------------------------------------

static func _rng(name: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("clinic_" + name)
	return r


static func _fbm(S: int, seed_n: int, freq: float, octaves := 3) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_n
	n.frequency = freq
	n.fractal_octaves = octaves
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	return n.get_seamless_image(S, S, false, false, 0.1, true)


## Multiplies every texel by 1 - amount * (1 - noise): a seamless mottle.
static func _mottle(img: Image, seed_n: int, freq: float, amount: float) -> void:
	var S := img.get_width()
	var nimg := _fbm(S, seed_n, freq)
	for y in S:
		for x in S:
			var f := 1.0 - amount * (1.0 - nimg.get_pixel(x, y).r)
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, c.a))


static func _blend(img: Image, x: int, y: int, c: Color, a: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	x = posmod(x, w)
	y = posmod(y, h)
	var o := img.get_pixel(x, y)
	img.set_pixel(x, y, Color(lerpf(o.r, c.r, a), lerpf(o.g, c.g, a), lerpf(o.b, c.b, a), o.a))


## A soft blot (stain) of colour c at (cx, cy), wrapped.
static func _blot(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, r: float, c: Color, a: float) -> void:
	var ri := int(r) + 1
	for yy in range(-ri, ri + 1):
		for xx in range(-ri, ri + 1):
			var d := sqrt(float(xx * xx + yy * yy)) / r
			if d < 1.0:
				_blend(img, cx + xx, cy + yy, c, a * (1.0 - d * d) * rng.randf_range(0.7, 1.0))


## A drip running down from (x, y), wrapped, fading.
static func _drip(img: Image, rng: RandomNumberGenerator, x: int, y: int, length: int, c: Color, a: float, wd := 2) -> void:
	for i in length:
		var f := a * (1.0 - float(i) / float(length))
		for k in wd:
			_blend(img, x + k, y + i, c, f)
		if rng.randf() < 0.12:
			x += 1 if rng.randf() < 0.5 else -1


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


static func _frame(img: Image, x: int, y: int, w: int, h: int, t: int, c: Color) -> void:
	_rect(img, x, y, w, t, c)
	_rect(img, x, y + h - t, w, t, c)
	_rect(img, x, y, t, h, c)
	_rect(img, x + w - t, y, t, h, c)


static func _script(img: Image, rng: RandomNumberGenerator, alpha: Array, x0: float, x1: float, y: float, gh: float,
		c: Color, wd := -1.0) -> void:
	Hd._script_line(img, rng, alpha, x0, x1, y, gh, wd if wd > 0.0 else maxf(1.0, gh / 7.0), c, 0.62)


## Paper: off-white, foxed, folded, curling dark at the edges, a tape strip or pin at the top.
static func _paper(img: Image, rng: RandomNumberGenerator, r: Rect2i, base: Color) -> void:
	_rect(img, r.position.x, r.position.y, r.size.x, r.size.y, base)
	for y in r.size.y:
		for x in r.size.x:
			var e := minf(minf(x, r.size.x - 1 - x), minf(y, r.size.y - 1 - y))
			var f := 0.78 + 0.22 * clampf(e / 10.0, 0.0, 1.0)
			f *= rng.randf_range(0.96, 1.02)
			var c := img.get_pixel(r.position.x + x, r.position.y + y)
			img.set_pixel(r.position.x + x, r.position.y + y, Color(c.r * f, c.g * f, c.b * f, 1.0))
	for k in 4:   # foxing and water stains
		_blot(img, rng, r.position.x + rng.randi_range(8, r.size.x - 8), r.position.y + rng.randi_range(8, r.size.y - 8),
			rng.randf_range(5.0, 16.0), Color(0.45, 0.36, 0.24), 0.25)
	var fold := r.position.y + r.size.y / 2 + rng.randi_range(-6, 6)   # a fold across the middle
	for x in r.size.x:
		_blend(img, r.position.x + x, fold, Color(0.3, 0.28, 0.25), 0.3)
		_blend(img, r.position.x + x, fold + 1, Color(1, 1, 1), 0.12)
	# Tape at the two top corners.
	for cx in [r.position.x + 4, r.position.x + r.size.x - 26]:
		for y in 10:
			for x in 22:
				_blend(img, cx + x, r.position.y + y - 2, Color(0.8, 0.76, 0.6), 0.45)


# --- surfaces -------------------------------------------------------------------------------------

## Wall tile: 8 x 8 tiles of 15 cm over 1.2 m, pale grey-green glaze, dark grout, chips, rust stains running down.
static func _tile() -> Image:
	var S := 512
	var rng := _rng("tile")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Color(0.62, 0.66, 0.62)
	var grout := Color(0.26, 0.25, 0.22)
	var t := S / 8
	for ty in 8:
		for tx in 8:
			var v := rng.randf_range(0.9, 1.05)
			var tint := Color(base.r * v, base.g * v * rng.randf_range(0.98, 1.02), base.b * v)
			_rect(img, tx * t, ty * t, t, t, tint)
			# Glaze light on the top-left lip, shade at the bottom-right.
			_rect(img, tx * t + 3, ty * t + 3, t - 6, 2, tint.lightened(0.18))
			_rect(img, tx * t + 3, ty * t + 3, 2, t - 6, tint.lightened(0.12))
			_rect(img, tx * t + 3, ty * t + t - 5, t - 6, 2, tint.darkened(0.2))
			_rect(img, tx * t + t - 5, ty * t + 3, 2, t - 6, tint.darkened(0.15))
	for i in 8:
		_rect(img, i * t, 0, 3, S, grout)
		_rect(img, 0, i * t, S, 3, grout)
	_mottle(img, 311, 0.012, 0.35)
	for k in 7:   # chipped corners
		var cx := rng.randi_range(0, 7) * t + (2 if rng.randf() < 0.5 else t - 12)
		var cy := rng.randi_range(0, 7) * t + (2 if rng.randf() < 0.5 else t - 12)
		_blot(img, rng, cx + 5, cy + 5, rng.randf_range(4.0, 8.0), Color(0.3, 0.29, 0.26), 0.9)
	for k in 2:   # a cracked tile
		var x := float(rng.randi_range(0, 7) * t + 4)
		var y := float(rng.randi_range(0, 7) * t + 4)
		var p := Vector2(x, y)
		for s in 6:
			var q := p + Vector2(rng.randf_range(4, 12), rng.randf_range(2, 10))
			Hd._stroke(img, p, q, 1.0, Color(0.22, 0.22, 0.2))
			p = q
	for k in 9:   # rust and worse, running down the grout
		var x := rng.randi_range(0, 7) * t + rng.randi_range(0, 2)
		var y := rng.randi_range(0, S)
		var c := Color(0.36, 0.22, 0.12) if rng.randf() < 0.7 else Color(0.3, 0.14, 0.1)
		_drip(img, rng, x, y, rng.randi_range(60, 220), c, rng.randf_range(0.2, 0.45), 3)
	for k in 5:
		_blot(img, rng, rng.randi_range(0, S), rng.randi_range(0, S), rng.randf_range(14.0, 40.0), Color(0.42, 0.36, 0.22), 0.18)
	return img


## Floor tile: 30 cm grey tiles over 2.4 m, scuffed, a darker path worn, brown stains.
static func _floor() -> Image:
	var S := 512
	var rng := _rng("floor")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var t := S / 8
	for ty in 8:
		for tx in 8:
			var v := rng.randf_range(0.85, 1.05)
			var c := Color(0.43 * v, 0.42 * v, 0.39 * v)
			if (tx + ty) % 2 == 0:
				c = c.darkened(0.12)
			_rect(img, tx * t, ty * t, t, t, c)
	for i in 8:
		_rect(img, i * t, 0, 2, S, Color(0.18, 0.17, 0.15))
		_rect(img, 0, i * t, S, 2, Color(0.18, 0.17, 0.15))
	_mottle(img, 4121, 0.008, 0.45)
	_mottle(img, 4122, 0.06, 0.12)
	for k in 160:   # scuffs
		var a := Vector2(rng.randi_range(0, S), rng.randi_range(0, S))
		var b := a + Vector2(rng.randf_range(-18, 18), rng.randf_range(-4, 4))
		Hd._stroke(img, a, b, 1.0, Color(0.2, 0.19, 0.17, 1.0).lerp(img.get_pixel(int(a.x) % S, int(a.y) % S), 0.5))
	for k in 6:
		_blot(img, rng, rng.randi_range(0, S), rng.randi_range(0, S), rng.randf_range(10.0, 34.0), Color(0.3, 0.18, 0.12), 0.3)
	return img


## Vinyl sheet for the waiting room and the back room: mottled brown-grey, seams, cigarette burns.
static func _vinyl() -> Image:
	var S := 512
	var rng := _rng("vinyl")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.38, 0.34, 0.29))
	_mottle(img, 5501, 0.03, 0.35)
	_mottle(img, 5502, 0.18, 0.15)
	for x in [0, S / 2]:
		_rect(img, x, 0, 2, S, Color(0.16, 0.14, 0.12))
	for k in 22:   # burns
		_blot(img, rng, rng.randi_range(0, S), rng.randi_range(0, S), rng.randf_range(1.5, 3.5), Color(0.08, 0.06, 0.05), 0.9)
	for k in 90:
		var a := Vector2(rng.randi_range(0, S), rng.randi_range(0, S))
		Hd._stroke(img, a, a + Vector2(rng.randf_range(-20, 20), rng.randf_range(-6, 6)), 1.0, Color(0.24, 0.21, 0.18))
	return img


# --- signs and screens ------------------------------------------------------------------------------

## The street sign's face: a cold white cross in a ring on a dark box, a band of amber script under it. Self-lit.
static func _sign() -> Image:
	var S := 256
	var rng := _rng("sign")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.06, 0.06, 0.0))
	var c := Vector2(S / 2.0, S * 0.42)
	for y in S:
		for x in S:
			var p := Vector2(x, y) - c
			var d := p.length()
			var col := img.get_pixel(x, y)
			if d > 70.0 and d < 82.0:
				col = Color(0.72, 0.7, 0.66, 0.0)
			if (absf(p.x) < 18.0 and absf(p.y) < 56.0) or (absf(p.y) < 18.0 and absf(p.x) < 56.0):
				var tube := 1.0 - 0.25 * minf(absf(p.x), absf(p.y)) / 18.0
				col = Color(0.95 * tube, 0.96 * tube, 0.94 * tube, 0.0)
			img.set_pixel(x, y, col)
	var alpha := Hd._alphabet(rng, 14)
	_script(img, rng, alpha, 20.0, S - 20.0, S * 0.8, 26.0, Color(0.95, 0.6, 0.2, 0.0), 3.0)
	# A dead stretch of the ring and some dirt.
	for a in range(0, 40):
		var ang := deg_to_rad(200.0 + a)
		for r in range(70, 83):
			var x := int(c.x + cos(ang) * r)
			var y := int(c.y + sin(ang) * r)
			img.set_pixel(x, y, Color(0.2, 0.2, 0.19, 0.0))
	for k in 300:
		var x := rng.randi_range(0, S - 1)
		var y := rng.randi_range(0, S - 1)
		var o := img.get_pixel(x, y)
		img.set_pixel(x, y, Color(o.r * 0.5, o.g * 0.5, o.b * 0.5, 0.0))
	return img


## Fascia lightbox over the door: amber-lit face, dark invented script, a small cross at each end.
static func _fascia() -> Image:
	var S := 256
	var rng := _rng("fascia")
	var img := Image.create(S * 2, S / 2, false, Image.FORMAT_RGBA8)
	var w := S * 2
	var h := S / 2
	for y in h:
		for x in w:
			var v := 0.75 + 0.2 * sin(float(y) / float(h) * PI)
			img.set_pixel(x, y, Color(0.92 * v, 0.62 * v, 0.3 * v, 0.0))
	var alpha := Hd._alphabet(rng, 16)
	_script(img, rng, alpha, 70.0, w - 70.0, 22.0, 56.0, Color(0.1, 0.06, 0.04, 0.0), 6.0)
	_script(img, rng, alpha, 90.0, w - 90.0, 90.0, 16.0, Color(0.18, 0.1, 0.05, 0.0), 2.0)
	for cx in [36, w - 36]:
		_rect(img, cx - 6, h / 2 - 22, 12, 44, Color(0.12, 0.08, 0.05, 0.0))
		_rect(img, cx - 22, h / 2 - 6, 44, 12, Color(0.12, 0.08, 0.05, 0.0))
	_frame(img, 0, 0, w, h, 6, Color(0.08, 0.075, 0.07, 0.0))
	for k in 16:
		var x := rng.randi_range(6, w - 8)
		_drip(img, rng, x, 6, rng.randi_range(10, 80), Color(0.2, 0.12, 0.05, 0.0), 0.5, 2)
	return img


## Glass block: a grid of 8 x 8 blocks, lit warm from inside (self-lit, uneven), mortar dark.
static func _glassblock() -> Image:
	var S := 256
	var rng := _rng("glassblock")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var t := S / 8
	for by in 8:
		for bx in 8:
			var v := rng.randf_range(0.45, 0.75) * (0.7 + 0.3 * float(by) / 8.0)
			for y in t:
				for x in t:
					var u := (float(x) / t - 0.5) * 2.0
					var w := (float(y) / t - 0.5) * 2.0
					var ripple := 0.85 + 0.15 * cos(sqrt(u * u + w * w) * 7.0)
					var f := v * ripple
					img.set_pixel(bx * t + x, by * t + y, Color(0.85 * f, 0.88 * f, 0.8 * f, 0.0))
			if rng.randf() < 0.12:   # a dead, dirty block
				_rect(img, bx * t, by * t, t, t, Color(0.12, 0.12, 0.11, 1.0))
	for i in 8:
		_rect(img, i * t, 0, 3, S, Color(0.2, 0.19, 0.17, 1.0))
		_rect(img, 0, i * t, S, 3, Color(0.2, 0.19, 0.17, 1.0))
	return img


## The monitor: a dark screen, a heart trace and two smaller ones, invented script readouts. Self-lit.
static func _screen() -> Image:
	var S := 256
	var rng := _rng("screen")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.02, 0.04, 0.035, 0.0))
	for y in range(0, S, 16):
		_rect(img, 0, y, S, 1, Color(0.04, 0.08, 0.07, 0.0))
	var traces := [[60.0, Color(0.45, 0.95, 0.6, 0.0)], [130.0, Color(0.95, 0.75, 0.3, 0.0)], [190.0, Color(0.6, 0.85, 0.95, 0.0)]]
	for tr in traces:
		var base: float = tr[0]
		var prev := Vector2(8, base)
		for x in range(8, 180, 2):
			var ph := fmod(float(x), 56.0)
			var y := base
			if tr == traces[0]:
				if ph > 20 and ph < 24:
					y -= 30.0
				elif ph >= 24 and ph < 27:
					y += 14.0
				elif ph > 36 and ph < 44:
					y -= 6.0
			else:
				y += sin(float(x) * (0.11 if tr == traces[1] else 0.05)) * 10.0
			var p := Vector2(x, y)
			Hd._stroke(img, prev, p, 2.0, tr[1])
			prev = p
	var alpha := Hd._alphabet(rng, 12)
	for k in 3:
		_script(img, rng, alpha, 192.0, 250.0, 40.0 + k * 66.0, 22.0, (traces[k][1] as Color), 3.0)
	_script(img, rng, alpha, 10.0, 240.0, 226.0, 12.0, Color(0.4, 0.5, 0.45, 0.0), 1.5)
	return img


## The print tank's fluid seen through its window: murky amber-green, lit from below, motes. Self-lit.
static func _fluid() -> Image:
	var S := 256
	var rng := _rng("fluid")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var n := _fbm(S, 777, 0.02, 4)
	for y in S:
		for x in S:
			var f := n.get_pixel(x, y).r
			var v := 0.25 + 0.5 * f
			img.set_pixel(x, y, Color(0.62 * v, 0.66 * v, 0.36 * v, 0.0))
	for k in 260:
		var x := rng.randi_range(0, S - 1)
		var y := rng.randi_range(0, S - 1)
		var o := img.get_pixel(x, y)
		img.set_pixel(x, y, Color(minf(1.0, o.r + 0.3), minf(1.0, o.g + 0.3), minf(1.0, o.b + 0.18), 0.0))
	return img


## The chip reader's face: a dark plate, a glowing amber slot, a ring of cold pips, script. Self-lit where it glows.
static func _chip() -> Image:
	var S := 128
	var rng := _rng("chip")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.12, 0.12, 0.12, 1.0))
	_mottle(img, 99, 0.05, 0.3)
	for y in range(40, 56):
		for x in range(24, 104):
			var e := minf(float(y - 40), float(55 - y)) / 8.0
			img.set_pixel(x, y, Color(1.0, 0.7 * (0.6 + 0.4 * e), 0.3 * e, 0.0))
	_frame(img, 20, 36, 88, 24, 3, Color(0.05, 0.05, 0.05, 1.0))
	for k in 8:
		var a := TAU * float(k) / 8.0
		var x := 64 + int(cos(a) * 30.0)
		var y := 96 + int(sin(a) * 16.0)
		_rect(img, x - 2, y - 2, 5, 5, Color(0.7, 0.9, 0.85, 0.0) if k < 5 else Color(0.1, 0.12, 0.12, 1.0))
	var alpha := Hd._alphabet(rng, 10)
	_script(img, rng, alpha, 16.0, 112.0, 10.0, 12.0, Color(0.6, 0.6, 0.55, 1.0), 1.5)
	return img


static func _tv_dead() -> Image:
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var g := 0.05 + 0.06 * clampf(1.0 - Vector2(x - 40, y - 34).length() / 70.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, g * 1.05, g * 1.08, 1.0))
	var rng := _rng("tv")
	for k in 30:
		var x := rng.randi_range(0, S - 1)
		_drip(img, rng, x, rng.randi_range(0, S / 2), rng.randi_range(10, 50), Color(0.2, 0.2, 0.18), 0.3, 1)
	return img


static func _tv_static() -> Image:
	var S := 128
	var rng := _rng("tvs")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		var band := 0.75 + 0.25 * sin(float(y) * 0.4)
		for x in S:
			var v := rng.randf() * band
			img.set_pixel(x, y, Color(v * 0.8, v * 0.84, v * 0.86, 0.0))
	return img


# --- paper ----------------------------------------------------------------------------------------

## Four posters, 256 px each, in a 2 x 2 atlas: (0) a health notice with a body outline, (1) Keel Corp recruiting,
## faded, (2) Ferro's price list, (3) the reprint: a head in profile with the chip at the nape.
static func _posters() -> Image:
	var S := 512
	var rng := _rng("posters")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.2, 0.2))
	var alpha := Hd._alphabet(rng, 20)
	var ink := Color(0.12, 0.11, 0.1)
	# (0) Health notice.
	_paper(img, rng, Rect2i(4, 4, 248, 248), Color(0.74, 0.72, 0.64))
	_rect(img, 4, 4, 248, 40, Color(0.5, 0.2, 0.15))
	_script(img, rng, alpha, 20.0, 236.0, 12.0, 22.0, Color(0.85, 0.82, 0.74), 3.0)
	var body := Vector2(80, 150)
	Hd._stroke(img, body + Vector2(0, -78), body + Vector2(0, -78), 26.0, ink)    # head
	Hd._stroke(img, body + Vector2(0, -78), body + Vector2(0, -78), 18.0, Color(0.74, 0.72, 0.64))
	Hd._stroke(img, body + Vector2(0, -62), body + Vector2(0, 10), 3.0, ink)
	Hd._stroke(img, body + Vector2(-30, -48), body + Vector2(30, -48), 3.0, ink)
	Hd._stroke(img, body + Vector2(-30, -48), body + Vector2(-40, 0), 3.0, ink)
	Hd._stroke(img, body + Vector2(30, -48), body + Vector2(40, 0), 3.0, ink)
	Hd._stroke(img, body + Vector2(0, 10), body + Vector2(-20, 82), 3.0, ink)
	Hd._stroke(img, body + Vector2(0, 10), body + Vector2(20, 82), 3.0, ink)
	for p in [Vector2(0, -40), Vector2(12, -20), Vector2(-24, 40)]:
		Hd._stroke(img, body + p, body + p, 9.0, Color(0.6, 0.18, 0.12))
		Hd._stroke(img, body + p, Vector2(140, body.y + p.y), 1.0, Color(0.6, 0.18, 0.12))
	for k in 9:
		_script(img, rng, alpha, 146.0, 240.0, 60.0 + k * 20.0, 10.0, ink, 1.5)
	# (1) Keel Corp recruiting: navy, a brass keel emblem, a face of white bands, much faded.
	var o := Vector2i(260, 4)
	_rect(img, o.x, o.y, 248, 248, Color(0.16, 0.2, 0.27))
	_keel(img, Vector2(o.x + 124, o.y + 90), 54.0, Color(0.66, 0.55, 0.32))
	for k in 3:
		_rect(img, o.x + 20, o.y + 170 + k * 6, 208, 2, Color(0.55, 0.5, 0.4))
	_script(img, rng, alpha, o.x + 24.0, o.x + 224.0, o.y + 188.0, 22.0, Color(0.85, 0.82, 0.74), 3.0)
	_script(img, rng, alpha, o.x + 40.0, o.x + 210.0, o.y + 220.0, 10.0, Color(0.6, 0.6, 0.56), 1.5)
	for y in 248:     # sun and damp: fade toward the top-right, a torn corner
		for x in 248:
			var f := clampf(float(x - y) / 248.0, 0.0, 1.0) * 0.4
			_blend(img, o.x + x, o.y + y, Color(0.6, 0.58, 0.52), f)
	for y in 40:
		for x in 40 - y:
			img.set_pixel(o.x + 247 - x, o.y + 247 - y, Color(0.2, 0.2, 0.2))
	# (2) Price list: rows of script with a price column, hand corrections.
	o = Vector2i(4, 260)
	_paper(img, rng, Rect2i(o, Vector2i(248, 248)), Color(0.78, 0.76, 0.7))
	_script(img, rng, alpha, o.x + 20.0, o.x + 228.0, o.y + 14.0, 24.0, ink, 3.5)
	for k in 9:
		var y := o.y + 56.0 + k * 20.0
		_script(img, rng, alpha, o.x + 16.0, o.x + 150.0, y, 10.0, ink, 1.5)
		_script(img, rng, alpha, o.x + 190.0, o.x + 236.0, y, 10.0, ink, 1.5)
		if k % 3 == 1:   # struck out and rewritten higher in red
			Hd._stroke(img, Vector2(o.x + 186, y + 5), Vector2(o.x + 236, y + 4), 1.5, Color(0.6, 0.12, 0.1))
	# (3) The reprint: a head in profile, a chip glowing at the nape, arrows to a box of script.
	o = Vector2i(260, 260)
	_paper(img, rng, Rect2i(o, Vector2i(248, 248)), Color(0.7, 0.72, 0.7))
	var hc := Vector2(o.x + 90, o.y + 110)
	for a in range(0, 360, 3):
		var r := 50.0 + (8.0 if a > 200 and a < 280 else 0.0)
		var p := hc + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * Vector2(r, r * 1.2)
		Hd._stroke(img, p, p, 4.0, Color(0.2, 0.24, 0.28))
	Hd._stroke(img, hc + Vector2(-50, 10), hc + Vector2(-62, 22), 4.0, Color(0.2, 0.24, 0.28))   # nose
	Hd._stroke(img, hc + Vector2(30, 60), hc + Vector2(30, 110), 4.0, Color(0.2, 0.24, 0.28))    # neck
	_rect(img, int(hc.x) + 40, int(hc.y) + 36, 18, 12, Color(0.8, 0.5, 0.15))
	Hd._stroke(img, hc + Vector2(58, 42), Vector2(o.x + 170, o.y + 80), 1.5, ink)
	_frame(img, o.x + 160, o.y + 60, 76, 120, 2, ink)
	for k in 6:
		_script(img, rng, alpha, o.x + 166.0, o.x + 230.0, o.y + 70.0 + k * 18.0, 9.0, ink, 1.2)
	_script(img, rng, alpha, o.x + 16.0, o.x + 236.0, o.y + 200.0, 26.0, Color(0.15, 0.22, 0.3), 3.5)
	return img


## A Keel Corp emblem: a ring, a keel (a downward chevron with a fin) and a bar.
static func _keel(img: Image, c: Vector2, r: float, col: Color) -> void:
	for a in range(0, 360, 2):
		var p := c + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * r
		Hd._stroke(img, p, p, r * 0.1, col)
	Hd._stroke(img, c + Vector2(-r * 0.62, -r * 0.2), c + Vector2(0, r * 0.62), r * 0.12, col)
	Hd._stroke(img, c + Vector2(r * 0.62, -r * 0.2), c + Vector2(0, r * 0.62), r * 0.12, col)
	Hd._stroke(img, c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.3), r * 0.1, col)
	Hd._stroke(img, c + Vector2(-r * 0.7, -r * 0.2), c + Vector2(r * 0.7, -r * 0.2), r * 0.08, col)


## Keel Corp keepsakes, 2 x 2 at 256: (0) a framed service certificate, (1) a pennant, (2) the emblem on brass
## (mug, badge), (3) an ID card with a photo.
static func _keepsakes() -> Image:
	var S := 256
	var rng := _rng("keepsakes")
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.15, 0.17, 0.22))
	var alpha := Hd._alphabet(rng, 16)
	# (0) Certificate.
	_paper(img, rng, Rect2i(2, 2, 124, 124), Color(0.8, 0.77, 0.66))
	_frame(img, 8, 8, 112, 112, 2, Color(0.55, 0.45, 0.25))
	_keel(img, Vector2(64, 34), 16.0, Color(0.2, 0.26, 0.36))
	_script(img, rng, alpha, 20.0, 108.0, 56.0, 12.0, Color(0.15, 0.15, 0.2), 2.0)
	for k in 3:
		_script(img, rng, alpha, 18.0, 110.0, 76.0 + k * 10.0, 6.0, Color(0.3, 0.28, 0.25), 1.0)
	Hd._stroke(img, Vector2(70, 110), Vector2(100, 106), 1.2, Color(0.15, 0.15, 0.3))   # signature
	# (1) Pennant: navy, brass trim, the emblem.
	for y in 124:
		var half := int(62.0 * (1.0 - float(y) / 124.0))
		_rect(img, 192 - half, 2 + y, half * 2, 1, Color(0.18, 0.22, 0.32))
	_keel(img, Vector2(192, 36), 18.0, Color(0.66, 0.55, 0.32))
	_script(img, rng, alpha, 158.0, 226.0, 64.0, 8.0, Color(0.7, 0.62, 0.42), 1.5)
	# (2) Brass emblem.
	_rect(img, 2, 130, 124, 124, Color(0.44, 0.37, 0.22))
	_keel(img, Vector2(64, 192), 44.0, Color(0.22, 0.2, 0.16))
	# (3) ID card.
	_rect(img, 132, 150, 120, 80, Color(0.8, 0.8, 0.76))
	_rect(img, 132, 150, 120, 16, Color(0.18, 0.22, 0.32))
	_rect(img, 140, 172, 36, 48, Color(0.45, 0.42, 0.38))
	Hd._stroke(img, Vector2(158, 186), Vector2(158, 186), 14.0, Color(0.3, 0.26, 0.22))
	_rect(img, 146, 200, 24, 20, Color(0.25, 0.24, 0.26))
	for k in 4:
		_script(img, rng, alpha, 184.0, 246.0, 176.0 + k * 11.0, 6.0, Color(0.2, 0.2, 0.22), 1.0)
	_keel(img, Vector2(240, 158), 6.0, Color(0.66, 0.55, 0.32))
	return img
