extends RefCounted
## Vehicle textures at high resolution (30 Nov 2026): the body skin (512), canopy glass, tail panel and
## wheels (256). Painted mostly with fill_rect (fast), with no random numbers from the world: noise comes
## from a fixed-seed generator here, so building a vehicle draws nothing from the city's RNG through these.
## Shared textures (glass, tail, each wheel look) are painted once and kept in a static cache.
## Alpha 0 marks self-lit pixels (see ps1.gdshader).
##
## Body skin layout: u runs nose (0) to tail (1); v runs round the half cross-section, floor centre (0)
## to roof centre (1), in bands that car_shape.gd's wedge ring lands on:
const V_SILL := 0.29        # floor and sill chamfer below (carbon)
const V_GLOW := 0.31        # neon pinstripe between V_SILL and here, at the sill crease
const V_CREASE := 0.47      # the character line, widest point of the flank
const V_UPPER := 0.60       # top of the upper flank
const V_SHOULDER := 0.645   # the shoulder edge (highlight)
const V_DECK := 0.70        # deck (bonnet, roof line, boot) from here to the centre
const SKIN := 512
const SMALL := 256

static var _cache := {}
static var _grain: Image = null


## Fine paint grain (orange peel and soft gloss blotches), blended over a painted image.
static func _noise_tile() -> Image:
	if _grain != null:
		return _grain
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var n := 128
	_grain = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var blot := PackedFloat32Array()
	blot.resize(16)
	for i in 16:
		blot[i] = rng.randf()
	for y in n:
		for x in n:
			# soft 4x4 blotches, bilinear, plus per-pixel grain
			var fx := float(x) / float(n) * 4.0
			var fy := float(y) / float(n) * 4.0
			var ix := int(fx)
			var iy := int(fy)
			var tx := fx - ix
			var ty := fy - iy
			var a := lerpf(blot[iy % 4 * 4 + ix % 4], blot[iy % 4 * 4 + (ix + 1) % 4], tx)
			var b := lerpf(blot[(iy + 1) % 4 * 4 + ix % 4], blot[(iy + 1) % 4 * 4 + (ix + 1) % 4], tx)
			var v := lerpf(a, b, ty) * 0.6 + rng.randf() * 0.4
			_grain.set_pixel(x, y, Color(v, v, v, 0.07))
	return _grain


static func _grainy(img: Image) -> void:
	var g := _noise_tile()
	var size := img.get_size()
	for y in range(0, size.y, g.get_height()):
		for x in range(0, size.x, g.get_width()):
			img.blend_rect(g, Rect2i(0, 0, g.get_width(), g.get_height()), Vector2i(x, y))


static func _finish(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _row(v: float) -> int:
	return clampi(int(round(v * SKIN)), 0, SKIN)


static func _col(u: float) -> int:
	return clampi(int(round(u * SKIN)), 0, SKIN)


static func _band(img: Image, v0: float, v1: float, u0: float, u1: float, c: Color) -> void:
	var x0 := _col(u0)
	var y0 := _row(v0)
	img.fill_rect(Rect2i(x0, y0, maxi(_col(u1) - x0, 1), maxi(_row(v1) - y0, 1)), c)


## The body skin. o: length (m), axles (u of each wheel centre), wheel_r (m), doors (0, 2, 4), glow,
## and optional intake, vents, louvres, stripe (colour along the deck centre), band (colour along the
## flank), lower (two-tone colour below the crease), windows ([start, end] metres from the nose: side
## glass painted on the upper flank), markers (side marker lamps, default true).
static func skin(paint: Color, o: Dictionary) -> ImageTexture:
	var img := Image.create(SKIN, SKIN, false, Image.FORMAT_RGBA8)
	var length: float = o.get("length", 4.5)
	var mpu := 1.0 / length                      # u per metre
	var axles: Array = o.get("axles", [])
	var wheel_r: float = o.get("wheel_r", 0.32)
	var glow: Color = o.get("glow", Color(0.2, 0.95, 1.0))
	var lower = o.get("lower")
	var carbon := Color(0.065, 0.065, 0.08)
	var seam := paint.darkened(0.62)
	var dark := Color(0.035, 0.035, 0.045)
	img.fill(paint)
	# Floor and sill: carbon.
	_band(img, 0.0, V_SILL, 0.0, 1.0, carbon)
	# Flank: darker low down, two-tone below the crease if asked.
	var steps := _row(V_UPPER) - _row(V_GLOW)
	for i in steps:
		var v := V_GLOW + float(i) / float(SKIN)
		var t := float(i) / float(steps)
		var base: Color = paint
		if lower != null and v < V_CREASE:
			base = lower
		_band(img, v, v + 1.0 / SKIN, 0.0, 1.0, base.darkened(0.26 * (1.0 - t)))
	_band(img, V_UPPER, V_DECK, 0.0, 1.0, paint.lightened(0.12))
	_band(img, V_DECK, 1.0, 0.0, 1.0, paint.lightened(0.05))
	if o.has("band"):
		_band(img, V_CREASE - 0.065, V_CREASE - 0.015, 0.0, 1.0, o["band"])
	if o.has("stripe"):
		_band(img, 0.895, 1.0, 0.0, 1.0, o["stripe"])
		_band(img, 0.885, 0.895, 0.0, 1.0, seam)
	_grainy(img)
	# Character line: a lit edge over a shadow; the shoulder highlight.
	_band(img, V_CREASE - 0.006, V_CREASE, 0.0, 1.0, (lower if lower != null else paint).lightened(0.42))
	_band(img, V_CREASE, V_CREASE + 0.005, 0.0, 1.0, paint.darkened(0.45))
	_band(img, V_SHOULDER - 0.004, V_SHOULDER + 0.004, 0.0, 1.0, paint.lightened(0.5))
	_band(img, V_GLOW, V_GLOW + 0.004, 0.0, 1.0, seam)                # sill panel gap

	var doors: int = o.get("doors", 2)
	if axles.size() >= 2:
		var front: float = axles[0]
		var rear: float = axles[axles.size() - 1]
		var door_a := front + 0.78 * mpu
		var door_b := rear - 1.0 * mpu
		if doors > 0 and door_b - door_a > 0.08:
			var seams := [door_a, door_b]
			if doors == 4:
				seams.append((door_a + door_b) / 2.0)
			for u in seams:                                                   # door shut lines
				_band(img, V_GLOW, V_SHOULDER - 0.01, u, u + 0.004, seam)
			for k in range(1, seams.size()):                                  # handles, ahead of each rear shut line
				var u: float = seams[k] if k < 2 else seams[2]
				_band(img, V_UPPER - 0.035, V_UPPER - 0.025, u - 0.035, u - 0.008, dark)
			if doors == 4:
				_band(img, V_UPPER - 0.035, V_UPPER - 0.025, door_b - 0.035, door_b - 0.008, dark)
		if o.get("intake", false):                                            # raked side intake, slatted
			var end := rear - (wheel_r + 0.22) * mpu
			var start := maxf(door_b + 0.01, front + 0.2)
			var rows := _row(V_UPPER - 0.03) - _row(V_GLOW + 0.03)
			for i in rows:
				var v := V_GLOW + 0.03 + float(i) / float(SKIN)
				var lean := (V_UPPER - v) * 0.35                              # leading edge raked forward
				var c := dark if i % 8 > 1 else Color(0.16, 0.16, 0.18)
				if end - (start + lean) > 0.01:
					_band(img, v, v + 1.0 / SKIN, start + lean, end, c)
		var bonnet := front + 0.35 * mpu
		_band(img, V_DECK + 0.02, 0.885 if o.has("stripe") else 1.0, bonnet, bonnet + 0.004, seam)   # bonnet shut line
		var boot := rear - 0.25 * mpu
		_band(img, V_DECK + 0.02, 0.885 if o.has("stripe") else 1.0, boot, boot + 0.004, seam)       # boot shut line
		if o.get("vents", false):                                             # bonnet vents
			for k in 6:
				var v := 0.75 + 0.018 * k
				_band(img, v, v + 0.009, front - 0.06, front + 0.05, dark)
		if o.get("louvres", false):                                           # engine cover louvres
			var u := rear - 0.02
			while u < 0.97:
				_band(img, 0.74, 0.88, u, u + 0.008, dark)
				u += 0.018
	if o.has("windows"):                                                      # side glass painted on the flank
		var span: Array = o["windows"]
		var u0 := float(span[0]) * mpu
		var u1 := float(span[1]) * mpu
		_band(img, V_CREASE + 0.02, V_UPPER - 0.01, u0, u1, Color(0.04, 0.07, 0.12))
		_band(img, V_CREASE + 0.02, V_CREASE + 0.03, u0, u1, Color(0.1, 0.16, 0.24))
		_band(img, V_CREASE + 0.015, V_UPPER - 0.005, u0 - 0.004, u0, dark)
		_band(img, V_CREASE + 0.015, V_UPPER - 0.005, u1, u1 + 0.004, dark)
	# Self-lit last (blending would give them alpha): the pinstripe and side marker lamps.
	_band(img, V_SILL + 0.004, V_GLOW - 0.002, 0.0, 1.0, Color(glow.r, glow.g, glow.b, 0.0))
	if o.get("markers", true):
		_band(img, V_CREASE + 0.012, V_CREASE + 0.03, 0.025, 0.055, Color(1.0, 0.55, 0.1, 0.0))
		_band(img, V_CREASE + 0.012, V_CREASE + 0.03, 0.945, 0.975, Color(1.0, 0.1, 0.08, 0.0))
	return _finish(img)


## Canopy glass, shared: x runs front to back, y across (sill, up the side, over the top, down).
## Dark tint, lighter towards the top, a soft horizon band and two raked reflections.
static func glass() -> ImageTexture:
	if _cache.has("glass"):
		return _cache["glass"]
	var img := Image.create(SMALL, SMALL, false, Image.FORMAT_RGBA8)
	for y in SMALL:
		var across := 1.0 - absf(float(y) - 127.5) / 127.5            # 0 at the sills, 1 along the top
		var base := Color(0.025, 0.04, 0.08).lerp(Color(0.09, 0.15, 0.26), across * across)
		for x in SMALL:
			var c := base
			var streak := fposmod(float(x) * 1.6 + float(y), 150.0)
			if streak < 16.0:
				c = c.lerp(Color(0.5, 0.62, 0.8), 0.28 * (1.0 - absf(streak - 8.0) / 8.0))
			elif streak > 30.0 and streak < 36.0:
				c = c.lerp(Color(0.5, 0.62, 0.8), 0.12)
			if absf(across - 0.55) < 0.03:
				c = c.lightened(0.06)                                   # horizon in the glass
			img.set_pixel(x, y, c)
	_grainy(img)
	_cache["glass"] = _finish(img)
	return _cache["glass"]


## Tail panel, shared: a black slatted grille over diffuser strakes, a recessed plate in the middle.
static func tail() -> ImageTexture:
	if _cache.has("tail"):
		return _cache["tail"]
	var img := Image.create(SMALL, SMALL, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.04, 0.04, 0.05))
	for y in range(8, 150, 10):
		img.fill_rect(Rect2i(6, y, SMALL - 12, 3), Color(0.13, 0.13, 0.15))   # grille slats
	img.fill_rect(Rect2i(88, 96, 80, 34), Color(0.09, 0.09, 0.1))             # plate recess
	img.fill_rect(Rect2i(92, 100, 72, 26), Color(0.16, 0.16, 0.18))
	for x in range(10, SMALL - 10, 22):
		img.fill_rect(Rect2i(x, 170, 6, 80), Color(0.12, 0.12, 0.13))         # diffuser strakes
	_grainy(img)
	_cache["tail"] = _finish(img)
	return _cache["tail"]


## A wheel, shared per look. Layout (256): top-left quarter the rim face (a disc, its edge the rim lip),
## top-right the inner face (hub and brake disc), bottom half the tyre: sidewall (v 0.5-0.75) then
## tread (0.75-1), u round the wheel. style: turbine, dial, mesh, spoke, dish. finish: rim colour.
## tread: "road" or "knobbly". The centre cap glows in `glow`.
static func wheel(style: String, finish: Color, glow: Color, tread := "road") -> ImageTexture:
	var key := "wheel_%s_%s_%s_%s" % [style, finish.to_html(), glow.to_html(), tread]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SMALL, SMALL, false, Image.FORMAT_RGBA8)
	var rubber := Color(0.055, 0.055, 0.06)
	img.fill(rubber)
	var gap := Color(0.025, 0.025, 0.03)
	# Rim face.
	for py in 128:
		for px in 128:
			var d := Vector2(float(px) - 63.5, float(py) - 63.5) / 62.0
			var r := d.length()
			if r > 1.0:
				continue
			var a := d.angle()
			var c := finish
			if r > 0.95:
				c = finish.lightened(0.35)                              # lip
			elif r > 0.85:
				c = finish.darkened(0.35)                               # dish wall
			elif r < 0.10:
				c = Color(glow.r, glow.g, glow.b, 0.0)                  # lit centre cap
			elif r < 0.23:
				c = finish.darkened(0.15) if r < 0.2 else finish.darkened(0.5)
			else:
				var solid := true
				match style:
					"turbine":
						solid = fposmod((a + r * 1.7) * 10.0 / TAU, 1.0) < 0.56
					"dial":
						solid = true
						for k in 7:
							var h := Vector2.from_angle(TAU * k / 7.0) * 0.56
							if d.distance_to(h) < 0.15:
								solid = false
					"mesh":
						var e := d.rotated(PI / 4.0) * 5.5
						solid = r > 0.76 or fposmod(e.x, 1.0) < 0.28 or fposmod(e.y, 1.0) < 0.28
					"spoke":
						var f := fposmod(a * 5.0 / TAU, 1.0)
						solid = r > 0.76 or absf(f - 0.5) < 0.1 + 0.1 * (1.0 - r)
					_:                                                      # dish: an aero disc with slots
						solid = not (r > 0.66 and r < 0.78 and fposmod(a * 8.0 / TAU, 1.0) < 0.35)
				c = finish.lightened(0.12 * (1.0 - r)) if solid else gap
				if solid and style == "turbine" and fposmod((a + r * 1.7) * 10.0 / TAU, 1.0) > 0.48:
					c = c.darkened(0.3)                                     # blade's shaded edge
			img.set_pixel(px, py, c)
	# Inner face: hub and brake disc.
	for py in 128:
		for px in 128:
			var r := Vector2(float(px) - 63.5, float(py) - 63.5).length() / 62.0
			var c := Color(0.04, 0.04, 0.045)
			if r < 0.75 and r > 0.4:
				c = Color(0.3, 0.3, 0.32) if int(r * 40.0) % 3 != 0 else Color(0.22, 0.22, 0.24)
			elif r < 0.25:
				c = Color(0.12, 0.12, 0.13)
			img.set_pixel(128 + px, py, c)
	# Sidewall: a lighter bead line and a raised band.
	img.fill_rect(Rect2i(0, 128, 256, 4), Color(0.1, 0.1, 0.11))
	img.fill_rect(Rect2i(0, 150, 256, 3), Color(0.08, 0.08, 0.09))
	# Tread blocks.
	var block := 8 if tread == "road" else 16
	for x in range(0, 256, block):
		if tread == "road":
			img.fill_rect(Rect2i(x, 192, 2, 64), gap)                    # sipes
			img.fill_rect(Rect2i(x, 206, block, 3), gap)                 # grooves
			img.fill_rect(Rect2i(x, 239, block, 3), gap)
		else:
			var off := (x / block) % 2 * 16
			img.fill_rect(Rect2i(x, 192 + off, block - 4, 14), Color(0.075, 0.075, 0.08))
			img.fill_rect(Rect2i(x, 224 + off, block - 4, 14), Color(0.075, 0.075, 0.08))
			img.fill_rect(Rect2i(x + block - 4, 192, 4, 64), gap)
	_grainy(img)
	# Cap glow back to self-lit after the grain (blend gives it alpha).
	for py in range(54, 74):
		for px in range(54, 74):
			if Vector2(float(px) - 63.5, float(py) - 63.5).length() / 62.0 < 0.10:
				img.set_pixel(px, py, Color(glow.r, glow.g, glow.b, 0.0))
	_cache[key] = _finish(img)
	return _cache[key]
