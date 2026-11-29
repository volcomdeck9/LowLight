extends RefCounted
## The 512x512 textures (the look since 29 Nov: late-PS1 / early-PS2 surfaces on old-school shapes; they were
## 256x256 before that). textures.gd and facades.gd hand over to these painters; the ones not repainted yet are
## still 64x64 there.
## - Each painter has its own RNG, seeded from its name, so it draws nothing from the world's random numbers
##   (the old painter still runs first, to keep those in order).
## - Sizes are in "u": one pixel of the old 64x64 texture (k = t / 64 = 8 texture pixels), so a layout matches
##   the texture it replaces and its tile covers the same ground. Use k for structure and single pixels for the
##   fine grain (a 1 px line, a speck): that grain is what the larger size is for.
## - Every texture carries mipmaps: at this detail a far surface sparkles without them.
## - Alpha 0 still marks a self-lit pixel. Keep the lit share where it was (about one window in five).
## - Call painters through `cached(name, args)`: painting 512 px in GDScript is slow, so the result is kept in
##   user://texcache/ and reused until this script or T changes.
## LOWLIGHT_TEX=64 switches these off, for before/after pictures; LOWLIGHT_TEX=256 paints them at the old size.

const T := 512
const CACHE := "user://texcache/"

static var _stamp := ""


static func size() -> int:
	match OS.get_environment("LOWLIGHT_TEX"):
		"64": return 0
		"256": return 256
	return T


## A painter's texture from the cache, painting (and storing) it on a miss. The key is the painter, its arguments,
## the size and a hash of this script, so any change to the painting repaints it; stale files are removed once a run.
static func cached(painter: String, args := []) -> ImageTexture:
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/textures_hd.gd")
		_stamp = "%x" % (src.hash() if src != "" else 1)
		_prune()
	var key := "%s_%d_%x_%s" % [painter, size(), str(args).hash(), _stamp]
	var path := CACHE + key + ".res"
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			return hit
	var script: GDScript = load("res://scripts/textures_hd.gd")
	var tex: ImageTexture = script.callv(painter, args)
	DirAccess.make_dir_recursive_absolute(CACHE)
	ResourceSaver.save(tex, path)
	return tex


static func _prune() -> void:
	var dir := DirAccess.open(CACHE)
	if dir == null:
		return
	for f in dir.get_files():
		if not f.ends_with("_" + _stamp + ".res"):
			dir.remove(f)


static func _rng(name: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(name)
	return r


static func _finish(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _shade(c: Color, f: float) -> Color:
	var a := c.a
	var o := c.darkened(-f) if f < 0.0 else c.lightened(f)
	o.a = a
	return o


static func _glow(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


## Tileable smooth noise, 0..1.
static func _noise(rng: RandomNumberGenerator, cells: int, t: int) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(cells * cells)
	for i in cells * cells:
		grid[i] = rng.randf()
	var out := PackedFloat32Array()
	out.resize(t * t)
	var step := float(t) / float(cells)
	for y in t:
		var fy := float(y) / step
		var y0 := int(fy) % cells
		var y1 := (y0 + 1) % cells
		var ty := fy - floorf(fy)
		ty = ty * ty * (3.0 - 2.0 * ty)
		for x in t:
			var fx := float(x) / step
			var x0 := int(fx) % cells
			var x1 := (x0 + 1) % cells
			var tx := fx - floorf(fx)
			tx = tx * tx * (3.0 - 2.0 * tx)
			out[y * t + x] = lerpf(lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], tx),
				lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], tx), ty)
	return out


static func _p(img: Image, x: int, y: int, c: Color) -> void:
	var t := img.get_width()
	img.set_pixel(posmod(x, t), posmod(y, t), c)


static func _g(img: Image, x: int, y: int) -> Color:
	var t := img.get_width()
	return img.get_pixel(posmod(x, t), posmod(y, t))


## Lighten or darken a pixel that is not self-lit.
static func _dim(img: Image, x: int, y: int, f: float) -> void:
	var c := _g(img, x, y)
	if c.a > 0.5:
		_p(img, x, y, _shade(c, f))


static func _mix(img: Image, x: int, y: int, c: Color, amount: float) -> void:
	var o := _g(img, x, y)
	if o.a > 0.5:
		var n := o.lerp(c, amount)
		n.a = 1.0
		_p(img, x, y, n)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in h:
		for xx in w:
			_p(img, x + xx, y + yy, c)


static func _dim_rect(img: Image, x: int, y: int, w: int, h: int, f: float) -> void:
	for yy in h:
		for xx in w:
			_dim(img, x + xx, y + yy, f)


## A raised box painted with light from the upper left: top and left edges catch it.
static func _slab(img: Image, x: int, y: int, w: int, h: int, c: Color, edge := 1) -> void:
	_rect(img, x, y, w, h, c)
	_rect(img, x, y, w, edge, c.lightened(0.22))
	_rect(img, x, y, edge, h, c.lightened(0.12))
	_rect(img, x, y + h - edge, w, edge, c.darkened(0.35))
	_rect(img, x + w - edge, y, edge, h, c.darkened(0.25))


static func _crack(img: Image, rng: RandomNumberGenerator, x: int, y: int, length: int, strength: float, branch := true) -> void:
	var dx := 1 if rng.randf() < 0.5 else -1
	var dy := 1 if rng.randf() < 0.5 else -1
	var steep := rng.randf() < 0.5
	for i in length:
		_dim(img, x, y, strength)
		_dim(img, x + 1, y + 1, 0.06)   # the lit lip of the crack
		if branch and rng.randf() < 0.025:
			_crack(img, rng, x, y, length / 3, strength * 0.8, false)
		if steep:
			y += dy
			if rng.randf() < 0.35:
				x += dx
		else:
			x += dx
			if rng.randf() < 0.35:
				y += dy
		if rng.randf() < 0.04:
			steep = not steep


## Dirt that has run down a wall from (x, y).
static func _run(img: Image, rng: RandomNumberGenerator, x: int, y: int, length: int, width: int, strength: float) -> void:
	for i in length:
		var fade := 1.0 - float(i) / float(length)
		for w in width:
			if rng.randf() < 0.85:
				_dim(img, x + w, y + i, strength * fade)


## A window: frame, a deep reveal shaded at the top and left, glass that is either lit
## (self-lit, with a blind or a curtain) or dark with a streak of reflection.
static func _window(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, k: int, frame: Color, lit: Color, on: bool, bars_x := 1, bars_y := 1) -> void:
	var f := maxi(1, k / 2)
	_rect(img, x - f, y - f, w + 2 * f, h + 2 * f, frame)
	_rect(img, x - f, y - f, w + 2 * f, 1, frame.lightened(0.25))
	_rect(img, x - f, y + h + f - 1, w + 2 * f, 1, frame.darkened(0.4))
	var style := rng.randi() % 3   # blind, curtains, bare
	var pulled := rng.randf_range(0.2, 0.8)
	var streak := rng.randi_range(0, w + h)
	for yy in h:
		for xx in w:
			var c: Color
			var v := float(yy) / float(h)
			if on:
				c = lit.darkened(0.2 + 0.28 * v + rng.randf_range(-0.03, 0.03))
				if style == 0 and v < pulled:            # slatted blind
					c = c.darkened(0.3 if (yy / maxi(1, k / 2)) % 2 == 0 else 0.12)
				elif style == 1:                          # curtains drawn back to the sides
					var side := absf(float(xx) / float(w) - 0.5) * 2.0
					if side > 1.0 - pulled * 0.6:
						c = c.darkened(0.28 + 0.12 * sin(float(xx) * 3.0 / float(k)))
				elif style == 2 and yy >= h - int(hash(Vector2i(xx / (2 * k), streak)) % (h / 4 + 1)):   # things on the sill, in silhouette
					c = c.darkened(0.5)
				c = _glow(c)
			else:
				c = Color(0.045, 0.06, 0.10).lerp(Color(0.09, 0.11, 0.17), 1.0 - v)
				var d := absi(xx + yy - streak)
				if d < k:
					c = c.lightened(0.10)
				elif d < 3 * k and (xx + yy) % 2 == 0:
					c = c.lightened(0.04)
				if style == 0 and v < pulled * 0.6:
					c = c.lightened(0.05 if (yy / maxi(1, k / 2)) % 2 == 0 else 0.0)
			if yy < f or xx < f:                          # shadow of the reveal
				c = Color(c.r * 0.55, c.g * 0.55, c.b * 0.55, c.a)
			_p(img, x + xx, y + yy, c)
	for b in range(1, bars_x + 1):
		_rect(img, x + w * b / (bars_x + 1), y, f, h, frame.darkened(0.2))
	for b in range(1, bars_y + 1):
		_rect(img, x, y + h * b / (bars_y + 1), w, f, frame.darkened(0.2))


# --- ground --------------------------------------------------------------------

## Plain asphalt. Grates and manhole covers are separate pieces (`grate`, `manhole`),
## placed here and there by the island and the ward, so they do not repeat with the tile.
static func road() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("road")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.20, 0.19, 0.24)
	var wet := Color(0.08, 0.09, 0.16)
	var big := _noise(rng, 5, t)
	var mid := _noise(rng, 13, t)
	var fine := _noise(rng, 36, t)
	for y in t:
		for x in t:
			var i := y * t + x
			var c := _shade(base, (big[i] - 0.5) * 0.3 + (mid[i] - 0.5) * 0.2 + (fine[i] - 0.5) * 0.16 + rng.randf_range(-0.03, 0.03))
			var r := rng.randf()
			if r < 0.03:
				c = c.lightened(0.24)      # stone showing through the tar
			elif r < 0.075:
				c = c.darkened(0.3)
			var pool := big[i] * 0.75 + mid[i] * 0.25
			if pool > 0.64:                # standing water, soft at the edge
				var depth := minf(1.0, (pool - 0.64) * 8.0)
				c = c.lerp(wet, depth)
				if depth > 0.95 and (x + y * 2) % (7 * k) < k and rng.randf() < 0.7:
					c = c.lightened(0.12)
			img.set_pixel(x, y, c)
	# Wheel wear: two faint polished bands along the lane.
	for band in [14 * k, 46 * k]:
		for y in t:
			for xx in 7 * k:
				if rng.randf() < 0.5:
					_dim(img, band + xx, y, -0.05)
	for n in 9:
		_crack(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(18, 46) * k, -0.42)
	# Sealed cracks: a wandering line of tar.
	for n in 2:
		var x := rng.randi() % t
		var y := rng.randi() % t
		var drift := 0.0
		for i in 40 * k:
			drift += rng.randf_range(-0.35, 0.35)
			drift = clampf(drift, -1.2, 1.2)
			x += 1
			y += int(roundf(drift * 0.6))
			for w in maxi(1, k / 2):
				_p(img, x, y + w, Color(0.07, 0.07, 0.09))
			_dim(img, x, y - 1, 0.08)
	# Expansion joints on the tile edges.
	for i in t:
		for w in maxi(1, k / 2):
			_dim(img, i, w, -0.32)
			_dim(img, w, i, -0.32)
		_dim(img, i, maxi(1, k / 2), 0.07)
		_dim(img, maxi(1, k / 2), i, 0.07)
	return _finish(img)


## A gully grate, 0.9 m square: frame, bars with a lit top edge, black slots.
static func grate() -> ImageTexture:
	var k := size() / 64
	var n := 14 * k
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	_slab(img, 0, 0, n, n, Color(0.16, 0.16, 0.2), k / 2)
	for yy in range(k, n - k):
		for xx in range(k, n - k):
			var bar := (xx - k) % (3 * k)
			var c := Color(0.02, 0.02, 0.035)
			if bar < k:
				c = Color(0.25, 0.24, 0.29) if bar == 0 else Color(0.17, 0.165, 0.2)
			if (yy - k) % (4 * k) < k / 2:                 # cross ties
				c = Color(0.2, 0.19, 0.23)
			img.set_pixel(xx, yy, c)
	return _finish(img)


## A manhole cover in its concrete collar, 1.25 m square: rim, tread blocks, two lifting holes.
static func manhole() -> ImageTexture:
	var k := size() / 64
	var n := 20 * k
	var rng := _rng("manhole")
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var c := _shade(Color(0.27, 0.27, 0.31), rng.randf_range(-0.05, 0.05))
			if x < k / 2 or y < k / 2 or x >= n - k / 2 or y >= n - k / 2:
				c = Color(0.1, 0.1, 0.13)                  # the joint round the collar
			img.set_pixel(x, y, c)
	for i in 3:
		_crack(img, rng, rng.randi() % n, rng.randi() % n, 6 * k, -0.3, false)
	var centre := Vector2(n, n) / 2.0
	var rad := 8.5 * k
	for y in n:
		for x in n:
			var v := Vector2(x, y) - centre
			var d := v.length()
			if d < rad:
				var c := Color(0.16, 0.155, 0.185)
				var lightward := -(v.x + v.y) / (d + 0.001) * 0.7   # lit from the upper left
				if d > rad - k:
					c = Color(0.07, 0.07, 0.09)
				elif d > rad - 1.6 * k:
					c = Color(0.2, 0.195, 0.23).lightened(maxf(0.0, lightward) * 0.3)
				elif d > rad * 0.28:
					var cell := 2 * k
					var cx := posmod(x, cell)
					var cy := posmod(y, cell)
					if cx < cell - k / 2 and cy < cell - k / 2:
						c = Color(0.23, 0.22, 0.26)
						if cx == 0 or cy == 0:
							c = c.lightened(0.18)
					else:
						c = Color(0.09, 0.09, 0.11)
				else:
					c = Color(0.2, 0.19, 0.23) if d > rad * 0.2 else Color(0.13, 0.13, 0.16)
				if absf(v.y) < 0.7 * k and absf(absf(v.x) - rad * 0.62) < 0.8 * k:
					c = Color(0.02, 0.02, 0.03)
				img.set_pixel(x, y, c)
	return _finish(img)


static func paving() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("paving")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.36, 0.35, 0.40)
	var stain := _noise(rng, 5, t)
	var mid := _noise(rng, 16, t)
	var slab := 16 * k
	var gap := maxi(1, k / 2)
	var tones: Array[float] = []
	var tints: Array[float] = []
	for i in 16:
		tones.append(rng.randf_range(-0.11, 0.11))
		tints.append(rng.randf_range(-0.02, 0.02))
	for y in t:
		for x in t:
			var lx := x % slab
			var ly := y % slab
			var s := (y / slab) * 4 + x / slab
			var c := Color(base.r + tints[s], base.g, base.b - tints[s])
			c = _shade(c, tones[s] + (stain[y * t + x] - 0.5) * 0.22 + (mid[y * t + x] - 0.5) * 0.1 + rng.randf_range(-0.03, 0.03))
			var r := rng.randf()
			if r < 0.04:
				c = c.darkened(0.2)
			elif r < 0.06:
				c = c.lightened(0.14)
			# dirt gathers toward the edges of each slab
			var edge := minf(minf(lx, slab - lx), minf(ly, slab - ly)) / float(slab)
			c = c.darkened(maxf(0.0, 0.1 - edge) * 1.2)
			if lx < gap or ly < gap:
				c = base.darkened(0.62)
			elif lx < 2 * gap or ly < 2 * gap:
				c = c.lightened(0.13)
			elif lx >= slab - gap or ly >= slab - gap:
				c = c.darkened(0.2)
			img.set_pixel(x, y, c)
	# Broken corners and cracked slabs.
	for n in 5:
		var sx := (rng.randi() % 4) * slab
		var sy := (rng.randi() % 4) * slab
		var reach := rng.randi_range(2, 4) * k
		for yy in reach:
			for xx in reach - yy:
				_p(img, sx + gap + xx, sy + gap + yy, base.darkened(0.55 + rng.randf() * 0.1))
	for n in 4:
		var sx := (rng.randi() % 4) * slab
		var sy := (rng.randi() % 4) * slab
		_crack(img, rng, sx + rng.randi_range(3, 12) * k, sy + gap, 12 * k, -0.36, false)
	# Gum and spills.
	for n in 14:
		var x := rng.randi() % t
		var y := rng.randi() % t
		var r := rng.randi_range(1, maxi(1, k / 2 + 1))
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				if xx * xx + yy * yy <= r * r:
					_dim(img, x + xx, y + yy, -0.3)
	# One slab is a steel access cover with a diamond tread.
	var cx := 2 * slab + gap
	var cy := slab + gap
	var cw := slab - gap
	_slab(img, cx, cy, cw, cw, Color(0.22, 0.22, 0.27), gap)
	for yy in range(2 * gap, cw - 2 * gap):
		for xx in range(2 * gap, cw - 2 * gap):
			var a := posmod(xx + yy, 2 * k)
			var b := posmod(xx - yy, 2 * k)
			if a < gap or b < gap:
				_p(img, cx + xx, cy + yy, Color(0.31, 0.31, 0.36) if a < gap else Color(0.15, 0.15, 0.19))
	for corner in [Vector2i(2, 2), Vector2i(13, 2), Vector2i(2, 13), Vector2i(13, 13)]:
		_rect(img, cx + corner.x * k - k, cy + corner.y * k - k, gap, gap, Color(0.05, 0.05, 0.07))
	# Rust has run off it.
	for xx in cw:
		if rng.randf() < 0.5:
			for i in rng.randi_range(k, 4 * k):
				_mix(img, cx + xx, cy + cw + gap + i, Color(0.4, 0.22, 0.12), 0.18)
	return _finish(img)


# --- building faces -------------------------------------------------------------

static func brick(clay: Color, lit: Color) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("brick" + str(clay))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var soot := _noise(rng, 4, t)
	var bw := 4 * k        # a brick is half the old one each way
	var bh := 2 * k
	var mortar := maxi(1, k / 4)
	var joint := clay.darkened(0.5).lerp(Color(0.3, 0.29, 0.3), 0.35)
	for y in t:
		var course := y / bh
		for x in t:
			var sx := x + (bw / 2 if course % 2 == 0 else 0)
			var brick_i := (sx / bw) % (t / bw)
			var h := hash(Vector2i(brick_i, course))
			var tone := float(h % 100) / 100.0
			var c := _shade(clay, (tone - 0.5) * 0.3)
			if h % 13 == 0:
				c = c.lerp(Color(0.2, 0.13, 0.13), 0.5)       # overfired
			elif h % 17 == 0:
				c = c.lerp(Color(0.5, 0.4, 0.32), 0.35)       # replaced
			c = _shade(c, rng.randf_range(-0.05, 0.05) + (soot[y * t + x] - 0.5) * 0.28)
			var by := y % bh
			var bx := sx % bw
			if by < mortar or bx < mortar:
				c = _shade(joint, (soot[y * t + x] - 0.5) * 0.2)
			elif by == mortar or bx == mortar:
				c = c.lightened(0.1)
			elif by == bh - 1:
				c = c.darkened(0.14)
			img.set_pixel(x, y, c)
	for wy in 2:
		for wx in 4:
			var ox := (wx * 16 + 5) * k
			var oy := (wy * 32 + 8) * k
			# Stone lintel and sill.
			_slab(img, ox - 2 * k, oy - 3 * k, 10 * k, 2 * k, Color(0.56, 0.54, 0.5), maxi(1, k / 2))
			_window(img, rng, ox, oy, 6 * k, 16 * k, k, clay.darkened(0.62), lit, rng.randf() < 0.2, 1, 2)
			_slab(img, ox - 2 * k, oy + 16 * k + maxi(1, k / 2), 10 * k, k + k / 2, Color(0.5, 0.48, 0.45), maxi(1, k / 2))
			_dim_rect(img, ox - 2 * k, oy + 18 * k, 10 * k, k, -0.25)                # shadow under the sill
			for n in 3:                                                           # and what the rain leaves
				_run(img, rng, ox - 2 * k + rng.randi_range(0, 9 * k), oy + 19 * k, rng.randi_range(3, 9) * k, maxi(1, k / 2), -0.2)
	# A down-pipe with brackets, and a cable.
	var px := 30 * k
	for y in t:
		_rect(img, px, y, k, 1, clay.darkened(0.6).lerp(Color(0.2, 0.2, 0.22), 0.5))
		_p(img, px, y, Color(0.34, 0.33, 0.36))
		_dim(img, px + k, y, -0.2)
	for y in range(6 * k, t, 16 * k):
		_rect(img, px - maxi(1, k / 2), y, 2 * k, maxi(1, k / 2), Color(0.12, 0.12, 0.14))
	for x in t:
		var sag := int(sin(float(x) / float(t) * TAU * 2.0) * 0.6 * k)
		_dim(img, x, 30 * k + sag, -0.5)
	return _finish(img)


static func tenement(wall: Color) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("tenement" + str(wall))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var damp := _noise(rng, 4, t)
	var mid := _noise(rng, 12, t)
	var e := maxi(1, k / 2)
	for y in t:
		for x in t:
			var i := y * t + x
			var c := _shade(wall, (damp[i] - 0.5) * 0.34 + (mid[i] - 0.5) * 0.14 + rng.randf_range(-0.035, 0.035))
			if damp[i] > 0.72 and mid[i] > 0.5:          # plaster gone, block showing
				c = wall.darkened(0.3).lerp(Color(0.3, 0.27, 0.25), 0.5)
				if (y / k) % 3 == 0 or ((x / k) + (y / (3 * k)) * 3) % 6 == 0:
					c = c.darkened(0.25)
			img.set_pixel(x, y, c)
	var lights := [Color(1.0, 0.82, 0.5), Color(0.55, 0.75, 1.0), Color(1.0, 0.55, 0.7), Color(0.75, 1.0, 0.7)]
	for wy in 2:
		for wx in 2:
			var ox := (wx * 32 + 5) * k
			var oy := (wy * 32 + 6) * k
			var frame := wall.darkened(0.55)
			# Balcony door and a small window beside it.
			_window(img, rng, ox, oy, 12 * k, 13 * k, k, frame, lights[rng.randi() % lights.size()], rng.randf() < 0.26, 1, 1)
			_window(img, rng, ox + 15 * k, oy + 2 * k, 7 * k, 9 * k, k, frame, lights[rng.randi() % lights.size()], rng.randf() < 0.16, 1, 0)
			# Balcony: slab, posts, top rail.
			var by := oy + 15 * k
			_slab(img, ox - 2 * k, by, 27 * k, 2 * k, wall.lightened(0.14), e)
			_dim_rect(img, ox - 2 * k, by + 2 * k, 27 * k, k, -0.3)
			for x in range(-2 * k, 25 * k, 2 * k):
				_rect(img, ox + x, by - 5 * k, e, 5 * k, Color(0.1, 0.1, 0.12))
			_rect(img, ox - 2 * k, by - 5 * k, 27 * k, e, Color(0.3, 0.3, 0.33))
			_rect(img, ox - 2 * k, by - 5 * k + e, 27 * k, e, Color(0.08, 0.08, 0.1))
			if rng.randf() < 0.6:                          # air conditioner, and its drip
				var ax := ox + 15 * k
				var ay := oy + 12 * k - 2 * k
				_slab(img, ax, ay, 7 * k, 4 * k, Color(0.5, 0.5, 0.52), e)
				for yy in range(k, 3 * k):
					for xx in range(k, 4 * k):
						var v := Vector2(xx - 2.5 * k, yy - 2.0 * k)
						if v.length() < 1.4 * k:
							_p(img, ax + xx, ay + yy, Color(0.14, 0.14, 0.16) if (xx + yy) % 2 == 0 else Color(0.24, 0.24, 0.27))
				for yy in range(k, 3 * k, e + 1):
					_rect(img, ax + 5 * k, ay + yy, k, 1, Color(0.22, 0.22, 0.25))
				_run(img, rng, ax + k, by + 2 * k, rng.randi_range(6, 11) * k, k, -0.24)
			if rng.randf() < 0.55:                         # washing over the rail
				var n := rng.randi_range(2, 4)
				for i in n:
					var cloth := Color.from_hsv(rng.randf(), rng.randf_range(0.25, 0.5), rng.randf_range(0.5, 0.75))
					var cw := rng.randi_range(2, 3) * k
					var ch := rng.randi_range(3, 5) * k
					var cx := ox + k + i * 4 * k
					for yy in ch:
						for xx in cw:
							var fold := 0.08 * sin(float(xx) * 4.0 / float(k))
							_p(img, cx + xx, by - 5 * k + yy, _shade(cloth, fold - 0.2 * float(yy) / float(ch)))
			if rng.randf() < 0.35:                         # a plant
				for n in 10 * k:
					_p(img, ox + 9 * k + rng.randi_range(0, 3 * k), by - rng.randi_range(1, 4 * k), Color(0.12, 0.3, 0.16).lightened(rng.randf() * 0.2))
			# Rain has streaked the wall under the slab.
			for n in 5:
				_run(img, rng, ox + rng.randi_range(-2 * k, 24 * k), by + 3 * k, rng.randi_range(4, 12) * k, e, -0.17)
	# Down-pipe, brackets, a junction box and cables.
	for y in t:
		_rect(img, 1 * k, y, k, 1, wall.darkened(0.5))
		_p(img, 1 * k, y, wall.lightened(0.16))
		_dim(img, 2 * k, y, -0.22)
	for y in range(5 * k, t, 16 * k):
		_rect(img, 1 * k - e, y, 2 * k, e, Color(0.1, 0.1, 0.12))
	_slab(img, 28 * k, 27 * k, 3 * k, 3 * k, Color(0.3, 0.3, 0.33), e)
	for x in t:
		_dim(img, x, 28 * k + int(sin(float(x) / float(t) * TAU * 2.0) * 0.8 * k), -0.5)
		_dim(img, x, 60 * k + int(sin(float(x) / float(t) * TAU + 1.0) * 0.6 * k), -0.45)
	return _finish(img)


static func neon_frames(wall: Color, neon: Color, lit: Color) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("neon_frames" + str(neon))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var grime := _noise(rng, 5, t)
	var e := maxi(1, k / 2)
	var panel := 8 * k
	for y in t:
		for x in t:
			var c := _shade(wall, (grime[y * t + x] - 0.5) * 0.22 + rng.randf_range(-0.025, 0.025))
			var lx := x % panel
			var ly := y % (16 * k)
			if lx < e or ly < e:                          # panel seams
				c = wall.darkened(0.5)
			elif lx < 2 * e or ly < 2 * e:
				c = c.lightened(0.09)
			if (lx == k or lx == panel - k) and (ly == k or ly == 16 * k - k):   # fixings
				c = wall.lightened(0.3)
			img.set_pixel(x, y, c)
	var lit_pane := rng.randi() % 5   # one pane in four lit at most, as the old face had it
	for wy in 2:
		for wx in 2:
			var ox := (wx * 32 + 6) * k
			var oy := (wy * 32 + 7) * k
			var w := 20 * k
			var h := 16 * k
			# The tube's light on the wall round it, painted in.
			var reach := 3 * k
			for yy in range(-reach - k, h + reach + k):
				for xx in range(-reach - k, w + reach + k):
					var dx := maxi(maxi(-k - xx, xx - (w + k - 1)), 0)
					var dy := maxi(maxi(-k - yy, yy - (h + k - 1)), 0)
					var d := sqrt(float(dx * dx + dy * dy)) / float(reach)
					if d > 0.0 and d < 1.0:
						_mix(img, ox + xx, oy + yy, neon.darkened(0.25), 0.38 * (1.0 - d) * (1.0 - d))
			_window(img, rng, ox, oy, w, h, k, wall.darkened(0.6), lit, wy * 2 + wx == lit_pane, 1, 0)
			# The tube: a bright core in a dimmer sleeve, with a dead length now and then.
			var dead := rng.randi_range(0, 2 * (w + h)) if rng.randf() < 0.3 else -1
			var step := 0
			for yy in range(-k, h + k):
				for xx in range(-k, w + k):
					var on_x := xx < 0 or xx >= w
					var on_y := yy < 0 or yy >= h
					if not (on_x or on_y):
						continue
					step += 1
					var inner := (xx == -e or xx == w + e - 1 or yy == -e or yy == h + e - 1) if k > 1 else true
					var c := neon.lightened(0.25) if inner else neon.darkened(0.3)
					if dead >= 0 and absi(step % (2 * (w + h)) - dead) < 5 * k:
						_p(img, ox + xx, oy + yy, wall.darkened(0.3))
					else:
						_p(img, ox + xx, oy + yy, _glow(c))
			for corner in [Vector2i(-k, -k), Vector2i(w, -k), Vector2i(-k, h), Vector2i(w, h)]:   # tube clips
				_rect(img, ox + corner.x, oy + corner.y, k, k, Color(0.1, 0.1, 0.12))
			for n in 2:
				_run(img, rng, ox + rng.randi_range(0, w), oy + h + 2 * k, rng.randi_range(3, 7) * k, e, -0.16)
	# Floor bands: a ledge with its shadow, a vent, a conduit.
	for band in [0, 32 * k]:
		_slab(img, 0, band, t, 2 * k, wall.lightened(0.08), e)
		_dim_rect(img, 0, band + 2 * k, t, k, -0.3)
		var vx := rng.randi_range(2, 20) * k
		_rect(img, vx, band + 3 * k, 5 * k, 2 * k, wall.darkened(0.5))
		for xx in range(0, 5 * k, 2 * e):
			_rect(img, vx + xx, band + 3 * k, e, 2 * k, wall.lightened(0.1))
	for y in t:
		_p(img, 31 * k, y, wall.lightened(0.2))
		for w in range(1, k):
			_p(img, 31 * k + w, y, wall.darkened(0.45))
	return _finish(img)
