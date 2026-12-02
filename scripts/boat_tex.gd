extends RefCounted
## The boats' textures (1 Dec 2026, the boat rebuild), 512 px, painted from code with fixed seeds (no draws from any
## shared RNG), kept in a static cache (like vehicle_tex.gd): built once a run, shared by the scenery boats and the
## marina's. Alpha 0 marks self-lit pixels (ps1.gdshader).
## - `hull`: a side elevation of one hull. u runs transom (0) to stem (1) once, v is height (`v_top` at 0 down to
##   `v_bot` at 1), so the bands land where the hull really is: antifouling under the waterline (y 0), a boot stripe
##   over it, a grime line, the topside paint darkening low down, a sheer stripe following the sheer (`sheer`, sampled
##   along u), rub marks, scuffs to primer, rust weeping from fittings on the work boats (`rust_at`), an invented
##   registration in invented script toward the bow, draft marks at both ends, a stencil plate.
## - `deck`: tiling, 2 m a tile: "tread" (raised lozenge plate, work boats), "grit" (anti-slip paint in panels),
##   "mat" (grooved rubber, the ZEPHRAN).
## - `plate`: tiling superstructure paint, 2 m a tile: welded panels, screw lines, rain streaks, scuffs; `rust` adds
##   weeping from the screws.
## - `glass`: smoked panes (each pane maps 0..1), `lit` adds a warm-lit cabin behind (self-lit).

const N := 512
static var _cache := {}
static var _grain: Image = null


static func _rng(key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("boat_tex/" + key)
	return r


static func _finish(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Soft blotches and grain, blended over a painted image (vehicle_tex.gd's recipe, stronger: these are worn boats).
static func _grain_tile() -> Image:
	if _grain != null:
		return _grain
	var rng := _rng("grain")
	var n := 128
	_grain = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var blot := PackedFloat32Array()
	blot.resize(64)
	for i in 64:
		blot[i] = rng.randf()
	for y in n:
		for x in n:
			var fx := float(x) / float(n) * 8.0
			var fy := float(y) / float(n) * 8.0
			var ix := int(fx)
			var iy := int(fy)
			var tx := smoothstep(0.0, 1.0, fx - ix)
			var ty := smoothstep(0.0, 1.0, fy - iy)
			var a := lerpf(blot[iy % 8 * 8 + ix % 8], blot[iy % 8 * 8 + (ix + 1) % 8], tx)
			var b := lerpf(blot[(iy + 1) % 8 * 8 + ix % 8], blot[(iy + 1) % 8 * 8 + (ix + 1) % 8], tx)
			var v := lerpf(a, b, ty) * 0.7 + rng.randf() * 0.3
			_grain.set_pixel(x, y, Color(v, v, v, 0.11))
	return _grain


static func _grainy(img: Image) -> void:
	var g := _grain_tile()
	for y in range(0, img.get_height(), g.get_height()):
		for x in range(0, img.get_width(), g.get_width()):
			img.blend_rect(g, Rect2i(0, 0, g.get_width(), g.get_height()), Vector2i(x, y))


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var r := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, c)


## Mixes `c` over the pixel at share `a`.
static func _mix(img: Image, x: int, y: int, c: Color, a: float) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var o := img.get_pixel(x, y)
	img.set_pixel(x, y, Color(lerpf(o.r, c.r, a), lerpf(o.g, c.g, a), lerpf(o.b, c.b, a), o.a))


## A streak running down from (x, y): rust or rain, `len` px long, fading, wandering a pixel now and then.
static func _streak(img: Image, rng: RandomNumberGenerator, x: int, y: int, length: int, w: int, c: Color, a: float) -> void:
	var cx := x
	for i in length:
		var f := 1.0 - float(i) / float(length)
		for k in w:
			_mix(img, cx + k, y + i, c, a * f * (0.6 + 0.4 * rng.randf()))
		if rng.randf() < 0.04:
			cx += rng.randi_range(-1, 1)


## One glyph of invented script in a box (x, y, w, h): two to four strokes on a 3 x 5 grid. Not a real letter.
static func _glyph(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, c: Color) -> void:
	var t := maxi(1, int(round(minf(w, h) * 0.18)))
	var strokes := rng.randi_range(2, 4)
	for s in strokes:
		if rng.randf() < 0.5:   # a horizontal bar at one of five heights, part or full width
			var row := rng.randi_range(0, 4)
			var a := rng.randi_range(0, 1)
			var b := rng.randi_range(a + 1, 2)
			_rect(img, x + a * w / 2, y + row * (h - t) / 4, maxi((b - a) * w / 2, t), t, c)
		else:                   # a vertical bar in one of three columns, part or full height
			var col := rng.randi_range(0, 2)
			var a := rng.randi_range(0, 2)
			var b := rng.randi_range(a + 2, 4)
			_rect(img, x + col * (w - t) / 2, y + a * (h - t) / 4, t, maxi((b - a) * (h - t) / 4, t), c)


static func _text(img: Image, rng: RandomNumberGenerator, x: int, y: int, count: int, w: int, h: int, c: Color) -> void:
	for i in count:
		if i > 0 and rng.randf() < 0.18:
			continue    # a gap: reads as two words
		_glyph(img, rng, x + i * (w + maxi(1, w / 3)), y, w, h, c)


## Hull side elevation. o: paint, stripe (Color), v_top, v_bot, len (m), sheer (PackedFloat32Array of sheer y along u),
## work (rust), reg (seed text for the registration), rust_at (u of fittings that weep), foul (antifouling colour),
## boot (boot stripe colour), dark_top (ZEPHRAN: no sheer stripe), rubs (fender rub marks).
static func hull(key: String, o: Dictionary) -> ImageTexture:
	if _cache.has("hull/" + key):
		return _cache["hull/" + key]
	var rng := _rng("hull/" + key)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var paint: Color = o["paint"]
	var stripe: Color = o["stripe"]
	var vt: float = o["v_top"]
	var vb: float = o["v_bot"]
	var L: float = o["len"]
	var sheer: PackedFloat32Array = o["sheer"]
	var work: bool = o.get("work", false)
	var foul: Color = o.get("foul", Color(0.2, 0.12, 0.1) if work else Color(0.075, 0.075, 0.085))
	var boot: Color = o.get("boot", Color(0.55, 0.54, 0.5))
	var py := func(y: float) -> int: return clampi(int(round((vt - y) / (vt - vb) * N)), 0, N)
	var mpx := float(N) / (vt - vb)          # px per metre, height
	var upm := float(N) / L                  # px per metre, length
	var water: int = py.call(0.0)
	img.fill(paint)
	for x in N:
		var u := float(x) / float(N - 1)
		var sy: float = sheer[clampi(int(round(u * float(sheer.size() - 1))), 0, sheer.size() - 1)]
		var top: int = py.call(sy)
		# Topsides: darker toward the waterline, a grime line over the boot stripe.
		var steps := 6
		for s in steps:
			var y0 := int(lerpf(top, water, float(s) / steps))
			var y1 := int(lerpf(top, water, float(s + 1) / steps))
			_rect(img, x, y0, 1, y1 - y0 + 1, paint.darkened(0.04 * s))
		_rect(img, x, py.call(0.32), 1, py.call(0.13) - py.call(0.32), paint.darkened(0.28).lerp(Color(0.2, 0.21, 0.18), 0.4))
		_rect(img, x, py.call(0.13), 1, water - py.call(0.13), boot)
		_rect(img, x, water, 1, N - water, foul)
		# Sheer stripe: a band a little under the sheer (a pale rule under it).
		if not o.get("dark_top", false):
			var s0: int = py.call(sy - 0.1)
			var s1: int = py.call(sy - 0.1 - clampf((sy - 0.0) * 0.12, 0.06, 0.22))
			_rect(img, x, s0, 1, s1 - s0, stripe)
			_rect(img, x, s1, 1, 2, stripe.darkened(0.35))
		_rect(img, x, maxi(top - 1, 0), 1, 3, paint.lightened(0.18))        # lit edge at the sheer
	# A patrol slash: two raked bars across the topsides toward the bow.
	if o.get("slash") != null:
		var sc: Color = o["slash"]
		for x in N:
			var u := float(x) / float(N - 1)
			var sy: float = sheer[clampi(int(round(u * float(sheer.size() - 1))), 0, sheer.size() - 1)]
			for bar in [[0.6, 0.045], [0.67, 0.018]]:
				var f := (u - float(bar[0])) / 0.07           # 0..1 across the raked band's foot
				for yy in range(py.call(sy - 0.08), py.call(0.18)):
					var h := float(yy - py.call(sy - 0.08)) / maxf(float(py.call(0.18) - py.call(sy - 0.08)), 1.0)
					var at := f + h * 0.6
					if at >= 0.0 and at <= float(bar[1]) / 0.07:
						img.set_pixel(x, yy, sc)
	_grainy(img)
	# Weed and wear along the waterline: a ragged edge.
	for x in N:
		if rng.randf() < 0.5:
			_rect(img, x, water - rng.randi_range(1, 4), 1, rng.randi_range(1, 4), Color(0.17, 0.18, 0.15))
	# Fender rub marks: pale horizontal smears high on the topsides (moored boats).
	for i in int(o.get("rubs", 10)):
		var x := rng.randi_range(int(N * 0.15), int(N * 0.85))
		var sy: float = sheer[clampi(x * sheer.size() / N, 0, sheer.size() - 1)]
		var y: int = py.call(lerpf(0.4, sy - 0.15, rng.randf_range(0.3, 0.9)))
		var w := rng.randi_range(6, 26)
		for k in w:
			_mix(img, x + k, y + rng.randi_range(0, 1), Color(0.6, 0.58, 0.54), 0.35 * sin(PI * k / w))
	# Scuffs to primer, more low down.
	var primer := Color(0.42, 0.38, 0.33)
	for i in 260:
		var x := rng.randi_range(0, N - 1)
		var y := rng.randi_range(4, water - 2)
		_rect(img, x, y, rng.randi_range(1, 3), rng.randi_range(1, 2), primer if rng.randf() < 0.6 else paint.darkened(0.4))
	# Rust weeping from fittings (hawse pipes, scuppers, cleats) and from the waterline up a little.
	var rust := Color(0.34, 0.22, 0.15)
	if work:
		var sources: Array = o.get("rust_at", [])
		for u in sources:
			var x := int(float(u) * N)
			var sy: float = sheer[clampi(x * sheer.size() / N, 0, sheer.size() - 1)]
			var y: int = py.call(sy - 0.2)
			_rect(img, x - 2, y - 2, 5, 4, rust.darkened(0.3))
			for k in 3:
				_streak(img, rng, x - 1 + k, y + 2, int(mpx * rng.randf_range(0.5, 1.4)), 1, rust, 0.75)
		for i in 40:
			var x := rng.randi_range(0, N - 1)
			var sy: float = sheer[clampi(x * sheer.size() / N, 0, sheer.size() - 1)]
			_streak(img, rng, x, py.call(sy - rng.randf_range(0.05, 0.5)), int(mpx * rng.randf_range(0.2, 0.9)), 1, rust, 0.45)
	# Rain and salt streaks down the topsides.
	for i in 70:
		var x := rng.randi_range(0, N - 1)
		var sy: float = sheer[clampi(x * sheer.size() / N, 0, sheer.size() - 1)]
		_streak(img, rng, x, py.call(sy - 0.05), int(mpx * rng.randf_range(0.2, 0.7)), 1, paint.darkened(0.3), 0.3)
	# Registration toward the bow, in invented script: one line of glyphs.
	var fb := 0.0
	for s in sheer:
		fb = maxf(fb, s)
	var gh_m := clampf(fb * 0.24, 0.2, 0.8)
	var gh := int(gh_m * mpx)
	var gw := maxi(3, int(gh_m * 0.62 * upm))
	var at := int(N * float(o.get("reg_u", 0.8)))
	var sy_r: float = sheer[clampi(at * sheer.size() / N, 0, sheer.size() - 1)]
	var reg_y: int = py.call(lerpf(0.35, sy_r - 0.12, 0.5)) - gh / 2
	var text_col := Color(0.82, 0.8, 0.74) if paint.v < 0.45 else Color(0.08, 0.08, 0.09)
	var trng := _rng("reg/" + str(o.get("reg", key)))
	var count := 6
	_text(img, trng, at - count * (gw + gw / 3) / 2, reg_y, count, gw, gh, text_col)
	# A smaller stencil plate aft: a ruled box with two lines of small script.
	var sx := int(N * float(o.get("plate_u", 0.18)))
	var sy_p: float = sheer[clampi(sx * sheer.size() / N, 0, sheer.size() - 1)]
	var ph := int(gh * 0.9)
	var pw := gw * 7
	var p_y: int = py.call(lerpf(0.4, sy_p - 0.12, 0.55)) - ph / 2
	_rect(img, sx, p_y, pw, 1, text_col)
	_rect(img, sx, p_y + ph, pw, 1, text_col)
	_text(img, trng, sx + 2, p_y + 3, 7, maxi(2, gw / 2), maxi(3, ph / 2 - 3), text_col.darkened(0.1))
	# Draft marks at both ends: ticks and small numerals up from the keel.
	for u in [0.035, 0.955]:
		var x := int(N * u)
		var y := -0.6
		while y < 0.5:
			var ty: int = py.call(y)
			if ty > 2 and ty < N - 2:
				_rect(img, x, ty, maxi(3, gw), maxi(1, int(0.03 * mpx)), Color(0.75, 0.74, 0.7))
				_glyph(img, trng, x + maxi(3, gw) + 2, ty - int(0.04 * mpx), maxi(2, gw / 2), maxi(4, int(0.08 * mpx)), Color(0.75, 0.74, 0.7))
			y += 0.2
	var t := _finish(img)
	_cache["hull/" + key] = t
	return t


## Deck, tiling (2 m a tile): style "tread", "grit" or "mat".
static func deck(col: Color, style: String, rust := false) -> ImageTexture:
	var key := "deck/%s/%s/%s" % [col.to_html(), style, rust]
	if _cache.has(key):
		return _cache[key]
	var rng := _rng(key)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(col)
	match style:
		"tread":
			# Raised lozenges in a staggered grid, alternating direction; worn bright on their tops.
			for gy in range(0, N, 16):
				for gx in range(0, N, 16):
					var flip := ((gx / 16 + gy / 16) % 2) == 0
					var x := gx + 4
					var y := gy + 4
					var lit := col.lightened(0.16 + 0.1 * rng.randf())
					if flip:
						_rect(img, x, y + 3, 8, 2, lit)
						_rect(img, x, y + 5, 8, 1, col.darkened(0.35))
					else:
						_rect(img, x + 3, y, 2, 8, lit)
						_rect(img, x + 5, y, 1, 8, col.darkened(0.35))
			# Plate seams (welds) every half tile.
			for k in [0, 256]:
				_rect(img, 0, k, N, 2, col.darkened(0.4))
				_rect(img, k, 0, 2, N, col.darkened(0.4))
		"grit":
			for i in 9000:
				var c := col.lightened(0.12) if rng.randf() < 0.5 else col.darkened(0.2)
				_rect(img, rng.randi_range(0, N - 1), rng.randi_range(0, N - 1), 1, 1, c)
			# Panels of grit paint with a smooth margin and seams between (four panels a tile).
			for k in [0, 256]:
				_rect(img, 0, k, N, 3, col.lightened(0.06))
				_rect(img, 0, k + 3, N, 1, col.darkened(0.45))
				_rect(img, k, 0, 3, N, col.lightened(0.06))
				_rect(img, k + 3, 0, 1, N, col.darkened(0.45))
		"mat":
			for y in range(0, N, 8):
				_rect(img, 0, y, N, 2, col.darkened(0.5))
				_rect(img, 0, y + 2, N, 1, col.lightened(0.12))
			for k in [0, 256]:
				_rect(img, k, 0, 4, N, col.darkened(0.6))
	_grainy(img)
	# Foot wear: lighter scuffs; dirt; on work decks rust spots and stains.
	for i in (120 if style == "mat" else 400):
		_rect(img, rng.randi_range(0, N - 1), rng.randi_range(0, N - 1), rng.randi_range(1, 4), rng.randi_range(1, 3),
			col.lightened(0.12) if rng.randf() < 0.5 else col.darkened(0.3))
	if rust:
		for i in 60:
			var x := rng.randi_range(0, N - 1)
			var y := rng.randi_range(0, N - 1)
			var r := rng.randi_range(2, 7)
			for k in r * r * 2:
				var dx := rng.randi_range(-r, r)
				var dy := rng.randi_range(-r, r)
				if dx * dx + dy * dy <= r * r:
					_mix(img, x + dx, y + dy, Color(0.33, 0.22, 0.15), 0.5)
	var t := _finish(img)
	_cache[key] = t
	return t


## Superstructure paint, tiling (2 m a tile): panels welded every metre, screw lines, rain streaks from the top of each
## panel, scuffs to primer; `rust` weeps from screws.
static func plate(col: Color, rust := false, seams := true) -> ImageTexture:
	var key := "plate/%s/%s/%s" % [col.to_html(), rust, seams]
	if _cache.has(key):
		return _cache[key]
	var rng := _rng(key)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(col)
	_grainy(img)
	if seams:
		for k in [0, 256]:
			_rect(img, 0, k, N, 1, col.darkened(0.45))
			_rect(img, 0, k + 1, N, 1, col.lightened(0.15))
			_rect(img, k, 0, 1, N, col.darkened(0.45))
			_rect(img, k + 1, 0, 1, N, col.lightened(0.1))
			for s in range(8, N, 16):
				_rect(img, s, k + 5, 2, 2, col.darkened(0.3))
				_rect(img, k + 5, s, 2, 2, col.darkened(0.3))
	for i in 90:
		var x := rng.randi_range(0, N - 1)
		var y := rng.randi_range(0, N - 1) if rng.randf() < 0.5 else rng.randi_range(0, 1) * 256 + 4
		_streak(img, rng, x, y, rng.randi_range(20, 110), 1, col.darkened(0.35), 0.35)
	for i in 220:
		_rect(img, rng.randi_range(0, N - 1), rng.randi_range(0, N - 1), rng.randi_range(1, 4), rng.randi_range(1, 2),
			Color(0.42, 0.39, 0.35) if rng.randf() < 0.5 else col.lightened(0.18))
	if rust:
		for i in 26:
			var x := rng.randi_range(0, 31) * 16 + 8
			var y := rng.randi_range(0, 1) * 256 + 5
			_rect(img, x - 1, y - 1, 4, 4, Color(0.3, 0.2, 0.14))
			_streak(img, rng, x, y + 3, rng.randi_range(20, 90), 2, Color(0.34, 0.22, 0.15), 0.6)
	var t := _finish(img)
	_cache[key] = t
	return t


## Smoked glass: each pane maps 0..1. Darker low, a horizon line, two raked reflections, salt spots. `lit` puts a
## warm-lit cabin behind it (alpha 0: self-lit) with dark shapes of a console and a figure-free bulkhead.
static func glass(lit := false) -> ImageTexture:
	var key := "glass/%s" % lit
	if _cache.has(key):
		return _cache[key]
	var rng := _rng(key)
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		var f := float(y) / float(S - 1)
		var base := Color(0.1, 0.13, 0.16).lerp(Color(0.03, 0.04, 0.05), f)
		_rect(img, 0, y, S, 1, base)
	for x in S:
		for y in S:
			var s := fposmod(float(x) * 1.3 + float(y), 170.0)
			if s < 14.0:
				_mix(img, x, y, Color(0.5, 0.58, 0.66), 0.22 * (1.0 - absf(s - 7.0) / 7.0))
	_rect(img, 0, int(S * 0.42), S, 2, Color(0.16, 0.19, 0.22))
	if lit:
		_rect(img, 0, int(S * 0.35), S, int(S * 0.5), Color(0.62, 0.46, 0.28, 0.0))
		for i in 5:
			var x := rng.randi_range(0, S - 40)
			_rect(img, x, int(S * 0.6), rng.randi_range(18, 40), int(S * 0.25), Color(0.08, 0.07, 0.06))
		_rect(img, 0, int(S * 0.35), S, 3, Color(0.3, 0.22, 0.14, 0.0))
	for i in 160:
		_rect(img, rng.randi_range(0, S - 1), rng.randi_range(0, S - 1), 1, 1, Color(0.3, 0.33, 0.35))
	var t := _finish(img)
	_cache[key] = t
	return t


## A small flat colour with grain (lamps, rubber, life rings), 32 px.
static func flat(col: Color, grain := true) -> ImageTexture:
	var key := "flat/%s/%s" % [col.to_html(), grain]
	if _cache.has(key):
		return _cache[key]
	var rng := _rng(key)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(col)
	if grain:
		for i in 120:
			_rect(img, rng.randi_range(0, 31), rng.randi_range(0, 31), 1, 1, col.darkened(rng.randf() * 0.15))
	var t := _finish(img)
	_cache[key] = t
	return t
