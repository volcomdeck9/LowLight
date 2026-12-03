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
	_ensure_stamp()
	var key := "%s_%d_%x_%s" % [painter, size(), str(args).hash(), _stamp]
	var path := CACHE + key + ".res"
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			return hit
	var script: GDScript = load("res://scripts/textures_hd.gd")
	var tex: ImageTexture = script.callv(painter, args)
	if GRADE.has(painter):
		tex = graded(tex, GRADE[painter])
	DirAccess.make_dir_recursive_absolute(CACHE)
	ResourceSaver.save(tex, path)
	return tex


static func _ensure_stamp() -> void:
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/textures_hd.gd")
		_stamp = "%x" % (src.hash() if src != "" else 1)
		_prune()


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


# --- the palette (30 Nov 2026) ------------------------------------------------------
## Grounded, adult, low-budget: big surfaces are grey, brown, rust and wet black; colour comes from light (sodium,
## fluorescent white) and from small dense neon accents. Every surface shows wear. Two tools apply it:
## - `GRADE`: a painter here (or in facades_hd.gd's FGRADE) has its opaque pixels graded as it is cached:
##   [saturation cap, value scale, warmth]. Self-lit pixels (alpha 0) keep their colour.
## - `gritted(tex, profile)`: an old 64 px (or 32 px) texture repainted at 512: graded at its own size, scaled up
##   smoothly (wrapped, so a tiling texture still tiles), then worn by its profile in `GRIT` (grain, grime at the
##   bottom, rain streaks, stains, rust bleeding from fixings, scuffs, sun fade). The layout, the tile and the
##   self-lit pixels stay where they were (alpha is re-cut at 0.5). No random numbers are drawn from anyone else:
##   the wear's RNG is seeded from the profile and the source's pixels. Cached like `cached`.

const GRADE := {
	"road": [0.08, 0.95, 0.04], "wet_road": [0.08, 1.0, 0.03], "paving": [0.10, 0.92, 0.04], "grate": [0.12, 1.0, 0.0], "manhole": [0.12, 1.0, 0.0],
	"roof": [0.14, 1.0, 0.02], "brick": [0.30, 0.9, 0.0], "tenement": [0.22, 0.9, 0.03], "neon_frames": [0.18, 0.88, 0.03],
	"bronze": [0.34, 0.95, 0.0],
}

## sat / val / warm: the grade. grain: fine variation. grime: dirt gathered at the bottom of the tile. streaks: rain
## runs from the top. stain: soft dark blotches. rust: runs from fixings. scuff: worn-through scratches. fade: the
## top bleached by sun and rain. lit: wear on self-lit pixels (a dirty lightbox, dead patches).
const GRIT := {
	"wall": {"sat": 0.25, "val": 0.9, "warm": 0.03, "grain": 0.07, "grime": 0.38, "streaks": 0.3, "stain": 0.22, "rust": 0.0, "scuff": 0.0, "fade": 0.0, "lit": 0.3},
	"paint": {"sat": 0.33, "val": 0.86, "warm": 0.03, "grain": 0.07, "grime": 0.32, "streaks": 0.22, "stain": 0.18, "rust": 0.55, "scuff": 0.45, "fade": 0.12, "lit": 0.3},
	"metal": {"sat": 0.22, "val": 0.9, "warm": 0.04, "grain": 0.08, "grime": 0.3, "streaks": 0.25, "stain": 0.2, "rust": 0.85, "scuff": 0.3, "fade": 0.0, "lit": 0.3},
	"cloth": {"sat": 0.32, "val": 0.84, "warm": 0.04, "grain": 0.06, "grime": 0.28, "streaks": 0.15, "stain": 0.45, "rust": 0.0, "scuff": 0.0, "fade": 0.4, "lit": 0.2},
	"plastic": {"sat": 0.34, "val": 0.84, "warm": 0.02, "grain": 0.05, "grime": 0.3, "streaks": 0.1, "stain": 0.25, "rust": 0.0, "scuff": 0.5, "fade": 0.25, "lit": 0.2},
	"wood": {"sat": 0.3, "val": 0.85, "warm": 0.02, "grain": 0.08, "grime": 0.3, "streaks": 0.2, "stain": 0.3, "rust": 0.15, "scuff": 0.2, "fade": 0.15, "lit": 0.2},
	"ground": {"sat": 0.16, "val": 0.92, "warm": 0.04, "grain": 0.08, "grime": 0.0, "streaks": 0.0, "stain": 0.4, "rust": 0.0, "scuff": 0.0, "fade": 0.0, "lit": 0.2},
	"sign": {"sat": 0.25, "val": 0.85, "warm": 0.02, "grain": 0.05, "grime": 0.3, "streaks": 0.3, "stain": 0.2, "rust": 0.4, "scuff": 0.2, "fade": 0.0, "lit": 0.6},
	"lamp": {"sat": 1.0, "val": 1.0, "warm": 0.0, "grain": 0.03, "grime": 0.0, "streaks": 0.0, "stain": 0.0, "rust": 0.0, "scuff": 0.0, "fade": 0.0, "lit": 0.45},
	"leaf": {"sat": 0.3, "val": 0.8, "warm": 0.05, "grain": 0.12, "grime": 0.0, "streaks": 0.0, "stain": 0.3, "rust": 0.0, "scuff": 0.0, "fade": 0.0, "lit": 0.0},
}

const RUST := Color(0.30, 0.15, 0.07)
const BARE := Color(0.42, 0.41, 0.39)   # steel or primer under scuffed paint

static var _grit_mem := {}
static var _fields: Array = []           # shared smooth noise, made once a run: big, mid, fine


## Grades `img` in place: opaque pixels' saturation capped at `sat` (keeping their lightness), value scaled by `val`,
## a little warmth (red up, blue down) so the old violet greys read as stained concrete. Self-lit pixels are left
## alone unless `lit_sat` < 1, which caps their saturation only.
static func grade(img: Image, sat: float, val := 1.0, warm := 0.0, lit_sat := 1.0) -> void:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	for p in range(0, w * h * 4, 4):
		var lit := data[p + 3] < 128
		if lit and lit_sat >= 1.0:
			continue
		var r := data[p] / 255.0
		var g := data[p + 1] / 255.0
		var b := data[p + 2] / 255.0
		var mx := maxf(r, maxf(g, b))
		var cap := lit_sat if lit else sat
		if mx > 0.004:
			var s := (mx - minf(r, minf(g, b))) / mx
			if s > cap:
				var l := 0.3 * r + 0.59 * g + 0.11 * b
				var k := cap / s
				r = l + (r - l) * k
				g = l + (g - l) * k
				b = l + (b - l) * k
		if lit:   # light keeps its brightness: only its colour is calmed
			data[p] = int(clampf(r, 0.0, 1.0) * 255.0)
			data[p + 1] = int(clampf(g, 0.0, 1.0) * 255.0)
			data[p + 2] = int(clampf(b, 0.0, 1.0) * 255.0)
			continue
		data[p] = int(clampf(r * val * (1.0 + warm), 0.0, 1.0) * 255.0)
		data[p + 1] = int(clampf(g * val, 0.0, 1.0) * 255.0)
		data[p + 2] = int(clampf(b * val * (1.0 - warm), 0.0, 1.0) * 255.0)
	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)


static func graded(tex: Texture2D, g: Array) -> ImageTexture:
	var img := tex.get_image()
	img.clear_mipmaps()
	grade(img, g[0], g[1], g[2])
	return _finish(img)


static func _shared_fields() -> Array:
	if _fields.is_empty():
		var rng := _rng("grit fields")
		_fields = [_noise(rng, 4, T), _noise(rng, 11, T), _noise(rng, 40, T)]
	return _fields


## An old texture repainted at 512 with the wear of `profile` (see GRIT). LOWLIGHT_TEX=64 gives the old one back.
static func gritted(tex: Texture2D, profile: String) -> Texture2D:
	if size() == 0 or tex == null:
		return tex
	var src := tex.get_image()
	src.clear_mipmaps()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	_ensure_stamp()
	var key := "grit_%s_%d_%dx%d_%x_%s" % [profile, size(), src.get_width(), src.get_height(), hash(src.get_data()), _stamp]
	if _grit_mem.has(key):
		return _grit_mem[key]
	var path := CACHE + key + ".res"
	var out: ImageTexture = null
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			out = hit
	if out == null:
		out = _finish(_grit(src, profile, hash(src.get_data())))
		DirAccess.make_dir_recursive_absolute(CACHE)
		ResourceSaver.save(out, path)
	_grit_mem[key] = out
	return out


static func _grit(src: Image, profile: String, seed_v: int) -> Image:
	var pr: Dictionary = GRIT[profile]
	grade(src, pr["sat"], pr["val"], pr["warm"])
	var sw := src.get_width()
	var sh := src.get_height()
	var f := maxi(1, size() / maxi(sw, sh))
	var w := sw * f
	var h := sh * f
	# Scale up from a 3 x 3 tiling of the source, so the smooth scaling wraps at the edges.
	var big := Image.create(sw * 3, sh * 3, false, Image.FORMAT_RGBA8)
	for j in 3:
		for i in 3:
			big.blit_rect(src, Rect2i(0, 0, sw, sh), Vector2i(i * sw, j * sh))
	big.resize(sw * 3 * f, sh * 3 * f, Image.INTERPOLATE_CUBIC)
	var img := big.get_region(Rect2i(w, h, w, h))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(profile) ^ seed_v
	var fl := _shared_fields()
	var fb: PackedFloat32Array = fl[0]
	var fm: PackedFloat32Array = fl[1]
	var ff: PackedFloat32Array = fl[2]
	var ox := rng.randi() % T
	var oy := rng.randi() % T
	var k := maxi(1, w / 64)
	# Sparse marks: rain streaks (dark), rust (amount), scuffs (amount), each a float per pixel.
	var dark := PackedFloat32Array()
	dark.resize(w * h)
	var rust := PackedFloat32Array()
	rust.resize(w * h)
	var scuff := PackedFloat32Array()
	scuff.resize(w * h)
	var n_streak := int(float(pr["streaks"]) * 40.0)
	for n in n_streak:
		var x := rng.randi() % w
		var y0 := rng.randi() % h if rng.randf() < 0.6 else 0
		var length := rng.randi_range(4 * k, 22 * k)
		var width := rng.randi_range(1, maxi(1, k / 2 + 1))
		var s := rng.randf_range(0.18, 0.42)
		var wob := 0.0
		for i in length:
			wob += rng.randf_range(-0.15, 0.15)
			var fade := 1.0 - float(i) / float(length)
			for ww in width:
				var xx := posmod(x + ww + int(wob), w)
				var yy := posmod(y0 + i, h)
				dark[yy * w + xx] = maxf(dark[yy * w + xx], s * fade * rng.randf_range(0.6, 1.0))
	var n_rust := int(float(pr["rust"]) * 24.0)
	for n in n_rust:
		var x := rng.randi() % w
		var y := rng.randi() % h
		var r := rng.randi_range(1, maxi(1, k / 2))
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				if xx * xx + yy * yy <= r * r:
					var q := posmod(y + yy, h) * w + posmod(x + xx, w)
					rust[q] = 0.9
		var length := rng.randi_range(4 * k, 20 * k)
		var spread := maxi(1, k / 3)
		var wob := 0.0
		for i in length:
			wob += rng.randf_range(-0.2, 0.2)
			var fade := 1.0 - float(i) / float(length)
			for ww in range(-spread, spread + 1):
				var a := fade * (0.85 if absi(ww) < spread else 0.4) * rng.randf_range(0.6, 1.0)
				var q := posmod(y + r + i, h) * w + posmod(x + ww + int(wob), w)
				rust[q] = maxf(rust[q], a)
	var n_scuff := int(float(pr["scuff"]) * 30.0)
	for n in n_scuff:
		var x := rng.randi() % w
		var y := rng.randi() % h
		var length := rng.randi_range(k, 8 * k)
		var slope := rng.randf_range(-0.4, 0.4)
		for i in length:
			var q := posmod(y + int(slope * i), h) * w + posmod(x + i, w)
			scuff[q] = maxf(scuff[q], rng.randf_range(0.4, 1.0))
	# Chipped corners: patches of bare metal or primer where paint has gone.
	for n in int(float(pr["scuff"]) * 6.0):
		var x := rng.randi() % w
		var y := rng.randi() % h
		var r := rng.randi_range(k / 2 + 1, 2 * k)
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				var d := Vector2(xx, yy * 1.4).length()
				if d <= r and ff[posmod(y + yy + oy, T) * T + posmod(x + xx + ox, T)] > 0.35:
					var q := posmod(y + yy, h) * w + posmod(x + xx, w)
					scuff[q] = maxf(scuff[q], 0.8)
	var grain: float = pr["grain"]
	var grime: float = pr["grime"]
	var stain: float = pr["stain"]
	var fade_top: float = pr["fade"]
	var lit_wear: float = pr["lit"]
	var data := img.get_data()
	for y in h:
		var yy := float(y) / float(h)
		var g_bot := grime * smoothstep(0.55, 1.0, yy)
		var g_top := fade_top * (1.0 - smoothstep(0.0, 0.6, yy))
		var ny := posmod(y + oy, T) * T
		for x in w:
			var i := y * w + x
			var p := i * 4
			var nx := posmod(x + ox, T)
			var b_ := fb[ny + nx]
			var m_ := fm[ny + nx]
			var f_ := ff[ny + nx]
			var r := data[p] / 255.0
			var g := data[p + 1] / 255.0
			var b := data[p + 2] / 255.0
			if data[p + 3] < 128:
				# Self-lit: an uneven, dirty lightbox; now and then a dead patch.
				var lw := 1.0 - lit_wear * (0.35 * (1.0 - b_) + 0.2 * (1.0 - f_) + (0.5 if m_ > 0.78 else 0.0))
				lw *= 1.0 - dark[i] * lit_wear * 1.5
				data[p] = int(clampf(r * lw, 0.0, 1.0) * 255.0)
				data[p + 1] = int(clampf(g * lw, 0.0, 1.0) * 255.0)
				data[p + 2] = int(clampf(b * lw, 0.0, 1.0) * 255.0)
				data[p + 3] = 0
				continue
			var v := 1.0 + (f_ - 0.5) * grain * 2.0 + (m_ - 0.5) * grain * 1.2 + rng.randf_range(-grain, grain) * 0.5
			# Stains: soft dark blotches where the big and mid noise agree.
			var st := smoothstep(0.5, 0.78, b_ * 0.6 + m_ * 0.4) * stain
			v *= 1.0 - st * 0.55 - dark[i] - g_bot * (0.6 + 0.4 * m_)
			r *= v
			g *= v
			b *= v
			if g_bot > 0.0 or st > 0.0:   # dirt is brown, not black
				var dirt := (g_bot * 0.5 + st * 0.4)
				r = lerpf(r, 0.13, dirt * 0.4)
				g = lerpf(g, 0.11, dirt * 0.4)
				b = lerpf(b, 0.08, dirt * 0.4)
			if g_top > 0.0:               # bleached: paler, greyer
				var l := 0.3 * r + 0.59 * g + 0.11 * b
				var a := g_top * (0.5 + 0.5 * m_)
				r = lerpf(r, l * 1.15, a)
				g = lerpf(g, l * 1.15, a)
				b = lerpf(b, l * 1.12, a)
			if scuff[i] > 0.0:
				r = lerpf(r, BARE.r, scuff[i] * 0.7)
				g = lerpf(g, BARE.g, scuff[i] * 0.7)
				b = lerpf(b, BARE.b, scuff[i] * 0.7)
			if rust[i] > 0.0:
				var a := rust[i] * (0.6 + 0.4 * f_)
				r = lerpf(r, RUST.r, a)
				g = lerpf(g, RUST.g, a)
				b = lerpf(b, RUST.b, a)
			data[p] = int(clampf(r, 0.0, 1.0) * 255.0)
			data[p + 1] = int(clampf(g, 0.0, 1.0) * 255.0)
			data[p + 2] = int(clampf(b, 0.0, 1.0) * 255.0)
			data[p + 3] = 255
	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	return img


# --- signs (30 Nov 2026) -------------------------------------------------------------
## Worn lightboxes with dense invented script, in place of the old clean glyph tiles. Drawn white-ish on a dim face
## (or dark on a lit face) for a tinted, self-lit material: the tint is the neon colour. No real letters or words.

## An invented alphabet: each glyph a few strokes on a 3 x 4 grid of nodes (unit coordinates).
static func _alphabet(rng: RandomNumberGenerator, n: int) -> Array:
	var out: Array = []
	var nodes: Array[Vector2] = []
	for gy in 4:
		for gx in 3:
			nodes.append(Vector2(gx / 2.0, gy / 3.0))
	for g in n:
		var strokes: Array = []
		# A spine: a long vertical or horizontal stroke.
		if rng.randf() < 0.6:
			var x: float = [0.0, 0.5, 1.0][rng.randi() % 3]
			strokes.append([Vector2(x, rng.randf_range(0.0, 0.34)), Vector2(x, 1.0)])
		else:
			var y: float = [0.0, 0.34, 0.67][rng.randi() % 3]
			strokes.append([Vector2(0.0, y), Vector2(1.0, y)])
		for s in rng.randi_range(3, 5):
			var a: Vector2 = nodes[rng.randi() % nodes.size()]
			var b: Vector2 = nodes[rng.randi() % nodes.size()]
			if a.distance_to(b) < 0.3 or a.distance_to(b) > 1.05:
				b = a + Vector2(0.5 if a.x < 0.75 else -0.5, 0.0)
			strokes.append([a, b])
		if rng.randf() < 0.3:   # a tick or a dot
			var d: Vector2 = nodes[rng.randi() % nodes.size()]
			strokes.append([d, d + Vector2(0.12, -0.1)])
		out.append(strokes)
	return out


static func _stroke(img: Image, a: Vector2, b: Vector2, wd: float, c: Color) -> void:
	var length := a.distance_to(b)
	var steps := maxi(1, int(length / maxf(0.5, wd * 0.35)))
	var r := maxf(0.5, wd / 2.0)
	var ri := int(ceil(r))
	var w := img.get_width()
	var h := img.get_height()
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(steps))
		for yy in range(-ri, ri + 1):
			for xx in range(-ri, ri + 1):
				if xx * xx + yy * yy <= r * r:
					var px := int(p.x) + xx
					var py := int(p.y) + yy
					if px >= 0 and py >= 0 and px < w and py < h:
						img.set_pixel(px, py, c)


## One glyph of `alpha` in the box (x, y, gw, gh), strokes `wd` pixels wide.
static func _glyph_at(img: Image, glyph: Array, x: float, y: float, gw: float, gh: float, wd: float, c: Color) -> void:
	for st in glyph:
		var a: Vector2 = st[0]
		var b: Vector2 = st[1]
		_stroke(img, Vector2(x + a.x * gw, y + a.y * gh), Vector2(x + b.x * gw, y + b.y * gh), wd, c)


## A run of glyphs across (x0..x1) at y, height gh; returns nothing. Words are split by gaps.
static func _script_line(img: Image, rng: RandomNumberGenerator, alpha: Array, x0: float, x1: float, y: float, gh: float, wd: float, c: Color, aspect := 0.62) -> void:
	var gw := gh * aspect
	var x := x0
	while x + gw <= x1:
		var word := rng.randi_range(2, 6)
		for i in word:
			if x + gw > x1:
				break
			_glyph_at(img, alpha[rng.randi() % alpha.size()], x, y, gw, gh, wd, c)
			x += gw * 1.18
		x += gw * 0.55


## The worn face of a lightbox: a dim diffuser lit unevenly by tubes behind it, a steel frame, dirt and rain.
## `lit_face` makes the face bright and the script dark.
static func _box_face(img: Image, rng: RandomNumberGenerator, lit_face: bool, tubes_vertical: bool) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var big := _noise(rng, 4, T)
	var fine := _noise(rng, 30, T)
	var base := 0.72 if lit_face else 0.2
	var tubes := 2 + rng.randi() % 2
	for y in h:
		for x in w:
			var i := (y * T / h) * T + (x * T / w)
			var u := float(x) / float(w)
			var v := float(y) / float(h)
			var along := u if tubes_vertical else v
			var tube := 0.0
			for t in tubes:   # tubes behind the diffuser: soft bright bands
				var at := (float(t) + 0.5) / float(tubes)
				tube = maxf(tube, 1.0 - minf(1.0, absf(along - at) * float(tubes) * 1.6))
			var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			var val := base * (0.72 + 0.28 * tube) * (0.8 + 0.4 * big[i]) * (0.94 + 0.12 * fine[i])
			val *= 0.65 + 0.35 * smoothstep(0.0, 0.12, edge)   # the corners are darker
			img.set_pixel(x, y, Color(val, val, val * 0.97, 0.0))
	# A tube gone: one band dimmer along part of the box.
	if rng.randf() < 0.5:
		var at := (float(rng.randi() % tubes) + 0.5) / float(tubes)
		var from := rng.randf_range(0.0, 0.6)
		for y in h:
			for x in w:
				var u := float(x) / float(w)
				var v := float(y) / float(h)
				var along := u if tubes_vertical else v
				var across := v if tubes_vertical else u
				if absf(along - at) < 0.5 / float(tubes) and across > from and across < from + 0.4:
					var c := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, 0.0))


## Frame, dirt and rain on a face already painted: the frame is dark steel (still self-lit through the material,
## so it is painted very dark), rain runs down from the top, specks of dirt.
static func _box_wear(img: Image, rng: RandomNumberGenerator, frame: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if x < frame or y < frame or x >= w - frame or y >= h - frame:
				var lip := x == frame - 1 or y == frame - 1
				var c := Color(0.1, 0.095, 0.09, 0.0) if not lip else Color(0.03, 0.03, 0.03, 0.0)
				if y < 2 or x < 2:
					c = Color(0.16, 0.15, 0.14, 0.0)
				img.set_pixel(x, y, _shade(c, rng.randf_range(-0.04, 0.03)))
	for n in 26:   # rain runs from the top edge and from the frame
		var x := rng.randi_range(frame, w - frame - 1)
		var y0 := frame if rng.randf() < 0.7 else rng.randi_range(frame, h / 2)
		var length := rng.randi_range(h / 8, h / 2)
		var s := rng.randf_range(0.15, 0.4)
		for i in length:
			var y := y0 + i
			if y >= h - frame:
				break
			var c := img.get_pixel(x, y)
			var f := 1.0 - s * (1.0 - float(i) / float(length))
			img.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, 0.0))
			if rng.randf() < 0.25:
				x = clampi(x + (1 if rng.randf() < 0.5 else -1), frame, w - frame - 1)
	for n in w * h / 220:  # dirt specks, dead insects
		var x := rng.randi_range(frame, w - frame - 1)
		var y := rng.randi_range(frame, h - frame - 1)
		var c := img.get_pixel(x, y)
		var f := rng.randf_range(0.35, 0.8)
		img.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, 0.0))
	# Grime gathers along the bottom of the face.
	for y in range(h - frame - h / 6, h - frame):
		var f := 1.0 - 0.45 * float(y - (h - frame - h / 6)) / float(h / 6)
		for x in range(frame, w - frame):
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, 0.0))


## A wide shop sign (world.sign_tex, stretched over a sign box; tinted by its neon): a main line of big invented
## glyphs and a line or two of small script under it.
static func lightbox(variant: int) -> ImageTexture:
	var t := size()
	var rng := _rng("lightbox%d" % variant)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var lit_face := rng.randf() < 0.45
	_box_face(img, rng, lit_face, false)
	var alpha := _alphabet(rng, 18)
	var ink := Color(0.05, 0.05, 0.05, 0.0) if lit_face else Color(0.98, 0.97, 0.94, 0.0)
	var frame := t / 28
	var big_h := t * rng.randf_range(0.36, 0.46)
	var top := float(frame) + t * 0.1
	_script_line(img, rng, alpha, frame + t * 0.05, t - frame - t * 0.04, top, big_h, t / 30.0, ink, 0.3)
	var small_h := t * 0.11
	var y := top + big_h + t * 0.08
	while y + small_h < t - frame - t * 0.04:
		var sink := ink if lit_face else Color(0.75, 0.74, 0.7, 0.0)
		_script_line(img, rng, alpha, frame + t * 0.06, t - frame - t * rng.randf_range(0.06, 0.4), y, small_h, t / 110.0, sink, 0.32)
		y += small_h * 1.5
	_box_wear(img, rng, frame)
	return _finish(img)


## A blade sign (stalls' vsign: a tall narrow face): a column of glyphs and a strip of small script beside it.
static func blade(variant: int) -> ImageTexture:
	var t := size()
	var rng := _rng("blade%d" % variant)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var lit_face := rng.randf() < 0.35
	_box_face(img, rng, lit_face, true)
	var alpha := _alphabet(rng, 14)
	var ink := Color(0.05, 0.05, 0.05, 0.0) if lit_face else Color(0.98, 0.97, 0.94, 0.0)
	var frame := t / 16
	# The face is about 4.5 times taller than wide: glyphs drawn squat here come out upright in the world.
	var gh := t * 0.16
	var y := float(frame) + t * 0.03
	var x0 := frame + t * 0.08
	var gw := t * 0.6
	while y + gh < t - frame:
		_glyph_at(img, alpha[rng.randi() % alpha.size()], x0, y, gw, gh, t / 22.0, ink)
		y += gh * 1.3
	var sink := ink if lit_face else Color(0.75, 0.74, 0.7, 0.0)
	var sy := float(frame) + t * 0.05
	while sy + t * 0.04 < t - frame:   # a strip of small script down the right edge
		_glyph_at(img, alpha[rng.randi() % alpha.size()], t - frame - t * 0.2, sy, t * 0.14, t * 0.04, t / 120.0, sink)
		sy += t * 0.06
	_box_wear(img, rng, frame)
	return _finish(img)


# --- planting (30 Nov 2026) -------------------------------------------------------
## Muted, dark greens for the Skyline's beds and trees: city planting at night, tired and a little dusty.

## An ad screen (stalls' "stall_ad", 1 Dec 2026; was 64 px): a dim gradient in the ad's two colours, a product shown
## as a soft-lit shape (a can, a bottle, a capsule or a ring), a big line of invented script, small print and a price
## tag, pixel rows of the panel, a dead column and a bright smear, dark bezel. Self-lit throughout.
static func ad_screen(a: Color, b: Color, variant: int) -> ImageTexture:
	var t := size()
	var rng := _rng("ad%d" % variant)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := _noise(rng, 3, T)
	var kind := rng.randi() % 4
	var cx := t * rng.randf_range(0.28, 0.72)
	var cy := t * 0.38
	var rad := t * rng.randf_range(0.17, 0.22)
	for y in t:
		for x in t:
			var v := float(y) / float(t)
			var c := a.lerp(b, v).darkened(0.55 - big[(y * T / t) * T + x * T / t] * 0.15)
			var dx := (float(x) - cx) / rad
			var dy := (float(y) - cy) / rad
			var inside := false
			var shade := 0.0
			match kind:
				0:   # a can: a rounded rectangle, lit down one side
					inside = absf(dx) < 0.55 and absf(dy) < 1.0
					shade = 1.0 - absf(dx + 0.25) * 1.2
				1:   # a bottle: a body and a neck
					inside = (absf(dx) < 0.45 and dy > -0.3 and dy < 1.1) or (absf(dx) < 0.16 and dy > -1.1 and dy <= -0.3)
					shade = 1.0 - absf(dx + 0.15) * 1.6
				2:   # a capsule lying across
					inside = Vector2(maxf(absf(dx) - 0.6, 0.0), dy * 1.6).length() < 0.6
					shade = 1.0 - absf(dy + 0.2) * 1.3
				_:   # a ring
					var r := Vector2(dx, dy).length()
					inside = r < 0.95 and r > 0.55
					shade = 1.0 - absf(r - 0.7) * 2.0 + dx * -0.2
			if inside:
				c = b.lerp(Color(0.95, 0.93, 0.9), 0.35).darkened(clampf(0.5 - shade * 0.45, 0.0, 0.7))
			elif Vector2(dx, dy).length() < 1.6:
				c = c.lerp(b, 0.25 * (1.6 - Vector2(dx, dy).length()))   # the glow round it
			if (y / 3) % 2 == 1:
				c = c.darkened(0.12)                                    # the panel's pixel rows
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	var alpha := _alphabet(rng, 16)
	var ink := Color(0.96, 0.95, 0.92, 0.0)
	_script_line(img, rng, alpha, t * 0.08, t * 0.92, t * 0.68, t * 0.13, t / 40.0, ink, 0.6)
	_script_line(img, rng, alpha, t * 0.08, t * 0.6, t * 0.85, t * 0.045, t / 150.0, Color(0.8, 0.8, 0.78, 0.0), 0.6)
	# A price tag in a box.
	var px := int(t * 0.68)
	var py := int(t * 0.82)
	for y in range(py, py + int(t * 0.1)):
		for x in range(px, px + int(t * 0.24)):
			img.set_pixel(x, y, Color(a.r, a.g, a.b, 0.0).lightened(0.25))
	_script_line(img, rng, alpha, px + t * 0.02, px + t * 0.22, py + t * 0.02, t * 0.06, t / 90.0, Color(0.05, 0.05, 0.05, 0.0), 0.6)
	# A dead column of pixels and a bright smear where the panel is failing.
	var dead := rng.randi_range(t / 8, t - t / 8)
	for y in t:
		img.set_pixel(dead, y, Color(0.02, 0.02, 0.02, 0.0))
	_box_wear(img, rng, maxi(4, t / 64))
	return _finish(img)


## The Heights' ground at 512 (2 Dec 2026, detail round 2; they were 64 px: rock, scrub, shore, gravel), the hazard
## stripes and the flood channel's floor. Same tile sizes and tones as the old painters. `kind` picks the painting.
static func terrain(kind: String) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("terrain_" + kind)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := _noise(rng, 4, t)
	var mid := _noise(rng, 14, t)
	var fine := _noise(rng, 48, t)
	match kind:
		"rock":
			# Bedded rock seen from the side: tilted beds of uneven thickness, each its own tone, dark ledges with a
			# lit lip under them, vertical joints, cracks, lichen in the damp.
			var dark := Color(0.25, 0.235, 0.245)
			var light := Color(0.53, 0.49, 0.46)
			var beds := PackedInt32Array()
			var y0 := 0
			while y0 < t:
				beds.append(y0)
				y0 += rng.randi_range(3, 11) * k
			var tone := PackedFloat32Array()
			for b in beds.size():
				tone.append(rng.randf_range(-0.12, 0.12))
			for y in t:
				for x in t:
					var i := y * t + x
					var yy := posmod(y + int((big[i] - 0.5) * 5.0 * k + sin(float(x) * TAU / float(t)) * 2.0 * k), t)
					var b := 0
					while b + 1 < beds.size() and beds[b + 1] <= yy:
						b += 1
					var into := yy - beds[b]
					var f := big[i] * 0.45 + mid[i] * 0.3 + fine[i] * 0.25 + tone[b]
					var c := dark.lerp(light, clampf(f, 0.0, 1.0))
					if into < k and fine[i] > 0.3:
						c = c.darkened(0.28)                      # the shadow under the bed above, broken
					elif into < 2 * k and fine[i] > 0.45:
						c = c.lightened(0.05)                     # its lit lip
					if mid[i] > 0.7 and big[i] < 0.45:
						c = c.lerp(Color(0.3, 0.32, 0.25), (mid[i] - 0.7) * 2.0)   # lichen
					img.set_pixel(x, y, _shade(c, rng.randf_range(-0.03, 0.03)))
			for n in 14:
				_run(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(4, 14) * k, 1, -0.3)   # joints
			for n in 10:
				_crack(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(10, 30) * k, -0.4)
		"scrub":
			# Thin soil and dry grass: mottled earth, tufts as fans of short blades, bare patches, stones with a shadow.
			var soil := Color(0.23, 0.2, 0.17)
			var grass := Color(0.29, 0.31, 0.19)
			for y in t:
				for x in t:
					var i := y * t + x
					var g := clampf(big[i] * 0.6 + mid[i] * 0.5 - 0.15, 0.0, 1.0)
					img.set_pixel(x, y, _shade(soil.lerp(grass, g * 0.8), (fine[i] - 0.5) * 0.2 + rng.randf_range(-0.03, 0.03)))
			for n in 2600:
				var x := rng.randi() % t
				var y := rng.randi() % t
				if big[y * t + x] * 0.6 + mid[y * t + x] * 0.5 < 0.4 and rng.randf() < 0.75:
					continue                                       # bare ground keeps few tufts
				var c := grass.lightened(rng.randf_range(0.0, 0.3)) if rng.randf() < 0.7 else Color(0.33, 0.29, 0.18)
				for blade in rng.randi_range(2, 4):
					var lean := rng.randf_range(-0.6, 0.6)
					var hgt := rng.randi_range(4, 10)
					for i in hgt:
						_p(img, x + blade * 2 + int(lean * i), y - i, c.darkened(0.25 * (1.0 - float(i) / hgt)))
			for n in 46:
				var x := rng.randi() % t
				var y := rng.randi() % t
				var r := rng.randi_range(2, 6)
				var stone := Color(0.34, 0.32, 0.3).darkened(rng.randf_range(0.0, 0.2))
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						if dx * dx + dy * dy * 2 <= r * r:
							_p(img, x + dx, y + dy, stone.lightened(0.15) if dx + dy < -r / 2 else stone)
				for dx in range(-r, r + 1):
					_dim(img, x + dx + 1, y + r / 2 + 1, -0.35)
		"shore":
			# Wet sand and mud: ripples left by the water, shell grit, weed and small stones, darker hollows.
			var mud := Color(0.115, 0.105, 0.11)
			var sand := Color(0.3, 0.27, 0.235)
			for y in t:
				for x in t:
					var i := y * t + x
					var ph := float(y) * TAU / (8.0 * k) + sin(float(x) * TAU / float(t)) * 2.0 + (mid[i] - 0.5) * 3.0
					var ripple := 0.5 + 0.5 * sin(ph)
					var c := mud.lerp(sand, clampf(big[i] * 0.6 + ripple * 0.22 + (fine[i] - 0.5) * 0.2, 0.0, 1.0))
					if cos(ph) > 0.75:
						c = c.lightened(0.05)                     # the ripple's lit side
					img.set_pixel(x, y, _shade(c, rng.randf_range(-0.025, 0.025)))
			for n in 1500:
				var x := rng.randi() % t
				var y := rng.randi() % t
				_p(img, x, y, Color(0.38, 0.36, 0.34) if rng.randf() < 0.6 else Color(0.07, 0.07, 0.07))
				if rng.randf() < 0.2:
					_p(img, x + 1, y, Color(0.34, 0.32, 0.3))
			for n in 30:
				var x := rng.randi() % t
				var y := rng.randi() % t
				for i in rng.randi_range(6, 20):
					_p(img, x + i, y + int(sin(i * 0.6) * 2.0), Color(0.09, 0.11, 0.08))   # weed
		"gravel":
			# Packed gravel: stones of several sizes, each lit top-left over its own shadow, fines between, two ruts.
			var bed := Color(0.2, 0.19, 0.185)
			for y in t:
				for x in t:
					var i := y * t + x
					img.set_pixel(x, y, _shade(bed, (big[i] - 0.5) * 0.25 + (fine[i] - 0.5) * 0.2 + rng.randf_range(-0.04, 0.04)))
			for n in 5200:
				var x := rng.randi() % t
				var y := rng.randi() % t
				var r := rng.randi_range(1, 4)
				var stone := Color(0.27, 0.26, 0.25).lerp(Color(0.44, 0.41, 0.37), rng.randf())
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						var d := dx * dx + dy * dy
						if d <= r * r:
							_p(img, x + dx, y + dy, stone.lightened(0.14) if dx + dy < -r / 2 else (stone.darkened(0.25) if dx + dy > r else stone))
			for x0 in [14 * k, 46 * k]:
				for y in t:
					for dx in 3 * k:
						_dim(img, x0 + dx + int(sin(float(y) * TAU / float(t) * 3.0) * 1.5 * k), y, -0.14)
		"hazard":
			# Painted chevrons on concrete: brush-edged stripes, worn through in patches and scraped along the edges.
			for y in t:
				for x in t:
					var i := y * t + x
					var d := posmod(x + y + int((fine[i] - 0.5) * 3.0), 32 * k)
					var c := Color(0.6, 0.46, 0.09) if d < 16 * k else Color(0.07, 0.07, 0.08)
					var wear := mid[i] * 0.6 + fine[i] * 0.4 + (0.25 if (d % (16 * k)) < k else 0.0)
					if wear > 0.62:
						c = c.lerp(Color(0.3, 0.3, 0.31), clampf((wear - 0.62) * 5.0, 0.0, 0.85))   # down to the concrete
					img.set_pixel(x, y, _shade(c, (big[i] - 0.5) * 0.16 + rng.randf_range(-0.03, 0.03)))
			for n in 40:
				_run(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(6, 24) * k, rng.randi_range(1, 3), -0.22)
		_:   # "channel": the flood channel's floor
			for y in t:
				for x in t:
					var i := y * t + x
					var c := Color(0.14, 0.14, 0.165).lerp(Color(0.24, 0.24, 0.265), big[i] * 0.6 + mid[i] * 0.4)
					c = _shade(c, (fine[i] - 0.5) * 0.14 + rng.randf_range(-0.02, 0.02))
					var jx := x % (32 * k)
					var jy := y % (32 * k)
					if jx < k or jy < k:
						c = c.darkened(0.5)                       # joints
					elif jx < 2 * k or jy < 2 * k:
						c = c.lightened(0.06)
					var dl := absf(float(x) - 31.5 * k)
					if dl < 3.0 * k:
						c = c.darkened(0.3).lerp(Color(0.08, 0.12, 0.15), 0.5)   # the wet drain line
					elif dl < 7.0 * k and mid[i] > 0.45:
						c = c.darkened(0.18)                      # its tide mark
					img.set_pixel(x, y, c)
			for n in 8:
				_crack(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(12, 30) * k, -0.32)
			for n in 30:
				_run(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(4, 16) * k, 2, -0.12)
	return _finish(img)


## The LED walls' tones (island.gd's billboards): [field, deep, ink]. Muted: what colour there is comes off a dim panel.
const LED_TONES := [
	[Color(0.44, 0.27, 0.10), Color(0.09, 0.06, 0.04), Color(0.86, 0.80, 0.66)],    # sodium amber
	[Color(0.27, 0.33, 0.38), Color(0.04, 0.055, 0.07), Color(0.82, 0.85, 0.86)],   # cold white on steel blue
	[Color(0.40, 0.13, 0.11), Color(0.07, 0.035, 0.035), Color(0.84, 0.78, 0.70)],  # dull red
	[Color(0.15, 0.31, 0.31), Color(0.035, 0.06, 0.07), Color(0.80, 0.84, 0.80)],   # grey teal
	[Color(0.50, 0.48, 0.42), Color(0.30, 0.29, 0.26), Color(0.06, 0.06, 0.06)],    # a white face, dark script
	[Color(0.35, 0.14, 0.26), Color(0.06, 0.035, 0.06), Color(0.84, 0.78, 0.80)],   # faded magenta
]


static func _led_product(kind: int, dx: float, dy: float) -> Vector2:
	var inside := false
	var shade := 0.0
	match kind:
		0:   # a can
			inside = absf(dx) < 0.55 and absf(dy) < 1.0
			shade = 1.0 - absf(dx + 0.25) * 1.2
		1:   # a bottle
			inside = (absf(dx) < 0.45 and dy > -0.3 and dy < 1.1) or (absf(dx) < 0.16 and dy > -1.1 and dy <= -0.3)
			shade = 1.0 - absf(dx + 0.15) * 1.6
		2:   # a capsule lying across
			inside = Vector2(maxf(absf(dx) - 0.6, 0.0), dy * 1.6).length() < 0.6
			shade = 1.0 - absf(dy + 0.2) * 1.3
		3:   # a ring
			var r := Vector2(dx, dy).length()
			inside = r < 0.95 and r > 0.55
			shade = 1.0 - absf(r - 0.7) * 2.0 - dx * 0.2
		4:   # a bowl with a rim, steam left to the eye
			inside = (dy > -0.1 and Vector2(dx, (dy + 0.1) * 1.5).length() < 1.0) or (absf(dy + 0.16) < 0.07 and absf(dx) < 1.1)
			shade = 0.9 - absf(dx + 0.3) * 0.6 - dy * 0.3
		_:   # a carton: a box with a slanted top
			inside = absf(dx) < 0.6 and dy < 1.0 and dy > -0.7 - (0.6 - absf(dx)) * 0.5
			shade = (0.95 if dx < -0.1 else 0.6) - dy * 0.1
	return Vector2(1.0 if inside else 0.0, shade)


## An LED advertising wall (the Crown's billboards, 2 Dec 2026; they were tiles of abstract colour blocks): one ad
## over the whole face in LED_TONES[variant % 6]: a dim field, a product shape or three, a headline and small print in
## invented script, a price box, a ticker strip; then the panel itself: cabinets (modules) with seams and slightly
## mismatched gain, dead cabinets, a dead column, a steel frame with a catwalk rail under it. `state` 0 lit (a few
## dead cabinets), 1 half-failed (a third to a half dead, a torn band, dimmer), 2 dark (all off: louvred cabinets,
## dust runs, two pulled out showing the frame). 512 wide; 384 tall (a 4:3 face) unless `square`. Lit texels alpha 0.
static func led_wall(variant: int, state: int, square: bool) -> ImageTexture:
	var w := 512
	var h := 512 if square else 384
	var mw := 64
	var mh := 64 if square else 48
	var rng := _rng("led%d_%d_%s" % [variant, state, str(square)])
	var tone: Array = LED_TONES[variant % LED_TONES.size()]
	var a: Color = tone[0]
	var b: Color = tone[1]
	var ink: Color = tone[2]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var big := _noise(rng, 3, 64)
	var layout := variant % 3
	var kind := rng.randi() % 6
	# The field.
	for y in h:
		var v := float(y) / float(h)
		for x in w:
			var u := float(x) / float(w)
			var f := clampf(1.15 - v * 1.1 + (big[(y * 64 / h) * 64 + x * 64 / w] - 0.5) * 0.5, 0.0, 1.0)
			if layout == 2 and u > 0.62:
				f = 0.12 + 0.2 * v
			var c := b.lerp(a, f * 0.75)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	# The product: one large shape (layouts 0 and 2) or a row of three small ones (layout 1).
	var spots: Array = []
	match layout:
		0: spots = [[w * 0.2, h * 0.45, h * 0.27, kind]]
		1: spots = [[w * 0.2, h * 0.62, h * 0.13, kind], [w * 0.5, h * 0.62, h * 0.13, (kind + 2) % 6], [w * 0.8, h * 0.62, h * 0.13, (kind + 3) % 6]]
		_: spots = [[w * 0.3, h * 0.42, h * 0.25, kind]]
	var pale := a.lerp(ink, 0.55) if ink.v > 0.5 else b.darkened(0.55)
	for s in spots:
		var rad: float = s[2]
		for y in range(maxi(0, int(s[1] - rad * 1.7)), mini(h, int(s[1] + rad * 1.7))):
			for x in range(maxi(0, int(s[0] - rad * 1.7)), mini(w, int(s[0] + rad * 1.7))):
				var dx := (float(x) - float(s[0])) / rad
				var dy := (float(y) - float(s[1])) / rad
				var hit := _led_product(int(s[3]), dx, dy)
				var c := img.get_pixel(x, y)
				if hit.x > 0.5:
					c = pale.darkened(clampf(0.55 - hit.y * 0.5, 0.0, 0.75))
				else:
					var d := Vector2(dx, dy).length()
					if d < 1.6:
						c = c.lerp(a, 0.3 * (1.6 - d))
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	# Script: headline, small print, a price box, a ticker along the bottom.
	var alpha := _alphabet(rng, 18)
	var lit := Color(ink.r, ink.g, ink.b, 0.0).darkened(0.12)
	var small := lit.lerp(Color(a.r, a.g, a.b, 0.0), 0.35)
	match layout:
		0:
			_script_line(img, rng, alpha, w * 0.42, w * 0.95, h * 0.14, h * 0.2, 5.0, lit, 0.6)
			for i in 4:
				_script_line(img, rng, alpha, w * 0.42, w * rng.randf_range(0.7, 0.95), h * (0.42 + 0.075 * i), h * 0.04, 1.6, small, 0.62)
		1:
			_script_line(img, rng, alpha, w * 0.06, w * 0.94, h * 0.1, h * 0.24, 6.0, lit, 0.62)
			for i in 3:
				_script_line(img, rng, alpha, w * (0.1 + 0.3 * i), w * (0.3 + 0.3 * i), h * 0.8, h * 0.035, 1.4, small, 0.62)
		_:
			_script_line(img, rng, alpha, w * 0.05, w * 0.58, h * 0.74, h * 0.13, 4.0, lit, 0.6)
			var sy := h * 0.08
			while sy + h * 0.1 < h * 0.84:    # a column of big glyphs down the right panel
				_glyph_at(img, alpha[rng.randi() % alpha.size()], w * 0.72, sy, w * 0.14, h * 0.1, 4.0, lit)
				sy += h * 0.135
			for i in 3:
				_script_line(img, rng, alpha, w * 0.05, w * rng.randf_range(0.3, 0.55), h * (0.08 + 0.06 * i), h * 0.035, 1.4, small, 0.62)
	if layout != 1:
		var px := int(w * (0.74 if layout == 0 else 0.4))
		var py := int(h * (0.72 if layout == 0 else 0.52))
		var tag := Color(ink.r, ink.g, ink.b, 0.0).darkened(0.25) if ink.v > 0.5 else Color(0.08, 0.08, 0.08, 0.0)
		for y in range(py, py + int(h * 0.12)):
			for x in range(px, px + int(w * 0.2)):
				img.set_pixel(x, y, tag)
		_script_line(img, rng, alpha, px + 6.0, px + w * 0.19, py + h * 0.025, h * 0.07, 2.2, Color(b.r, b.g, b.b, 0.0) if ink.v > 0.5 else lit.lightened(0.6), 0.6)
	var ty := int(h * 0.915)
	for y in range(ty, h):
		for x in w:
			var c := img.get_pixel(x, y).darkened(0.55)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	_script_line(img, rng, alpha, 10.0, w - 10.0, ty + h * 0.018, h * 0.045, 1.5, small, 0.62)
	# The panel: which cabinets are dead.
	var cols := w / mw
	var rows := h / mh
	var dead := {}
	var gone := {}
	match state:
		0:
			for i in rng.randi_range(1, 3):
				dead[Vector2i(rng.randi() % cols, rng.randi() % rows)] = true
		1:
			var c0 := rng.randi() % cols
			var span := rng.randi_range(2, 3)
			for my in rows:
				for mx in cols:
					var d := posmod(mx - c0, cols)
					if d < span or (d == span and rng.randf() < 0.5) or rng.randf() < 0.12:
						dead[Vector2i(mx, my)] = true
			for i in 2:
				var ry := rng.randi() % rows
				for mx in cols:
					if rng.randf() < 0.7:
						dead[Vector2i(mx, ry)] = true
		_:
			for my in rows:
				for mx in cols:
					dead[Vector2i(mx, my)] = true
			for i in 2:
				gone[Vector2i(rng.randi() % cols, rng.randi() % rows)] = true
	var tear_y := rng.randi_range(h / 5, h * 3 / 5)
	var tear_h := rng.randi_range(10, 26) if state == 1 else 0
	var tear_dx := rng.randi_range(30, 90)
	var dim := 1.0 if state == 0 else 0.72
	var src := img.duplicate() as Image
	for my in rows:
		for mx in cols:
			var id := Vector2i(mx, my)
			var gain := dim * rng.randf_range(0.86, 1.04)
			var cast := rng.randf() < 0.1            # a cabinet with a tired red channel
			var off := Color(0.036, 0.036, 0.042).lightened(rng.randf_range(0.0, 0.035))
			var dead_col := rng.randi_range(2, mw - 3) if rng.randf() < 0.12 else -1
			for ly in mh:
				for lx in mw:
					var x := mx * mw + lx
					var y := my * mh + ly
					var edge := lx == 0 or ly == 0
					if gone.has(id):
						# The cabinet pulled out: the frame behind, a cross member and a hanging cable.
						var c := Color(0.02, 0.02, 0.024)
						if absi(ly - mh / 2) < 3:
							c = Color(0.075, 0.075, 0.08) if ly < mh / 2 else Color(0.045, 0.045, 0.05)
						elif lx == mw / 3 or (lx == mw / 3 + 1 and ly > mh / 2):
							c = Color(0.06, 0.05, 0.04)
						elif lx < 3 or ly < 3:
							c = Color(0.008, 0.008, 0.01)
						img.set_pixel(x, y, c)
					elif dead.has(id):
						var c := off
						if edge:
							c = Color(0.012, 0.012, 0.014)
						elif lx == 1 or ly == 1:
							c = off.lightened(0.07)
						elif ly % 4 == 0:
							c = off.darkened(0.3)       # the louvres between LED rows
						img.set_pixel(x, y, c)
					else:
						var sx := x
						if tear_h > 0 and y >= tear_y and y < tear_y + tear_h:
							sx = posmod(x + tear_dx + (y - tear_y) * 2, w)
						var c := src.get_pixel(sx, y)
						c = Color(c.r * gain * (0.87 if cast else 1.0), c.g * gain, c.b * gain, 0.0)
						if tear_h > 0 and y >= tear_y and y < tear_y + tear_h and (y - tear_y) % 5 < 2:
							c = c.lightened(0.18)
						if edge:
							c = c.darkened(0.45)
						elif lx == dead_col:
							c = Color(0.02, 0.02, 0.02, 0.0)
						img.set_pixel(x, y, c)
	# Dust and rain runs down the dead cabinets (opaque texels only), then the frame and the catwalk rail.
	for n in (10 if state == 0 else 60):
		_run(img, rng, rng.randi() % w, rng.randi() % (h / 2), rng.randi_range(h / 8, h / 2), rng.randi_range(1, 3), (0.2 if rng.randf() < 0.6 else -0.25))
	var fr := 7
	var steel := Color(0.07, 0.07, 0.078)
	for y in h:
		for x in w:
			if x < fr or y < fr or x >= w - fr or y >= h - fr - 6:
				var c := steel.lightened(rng.randf_range(0.0, 0.03))
				if y < 2 or x < 2:
					c = Color(0.13, 0.13, 0.14)
				elif x == fr - 1 or y == fr - 1 or x == w - fr or y == h - fr - 6:
					c = Color(0.02, 0.02, 0.024)
				elif y >= h - fr - 5 and (x / 6) % 2 == 0 and y < h - 3:
					c = Color(0.03, 0.03, 0.034)     # the catwalk's grating, end on
				elif x % 64 < 2 and (y < fr or y >= h - fr - 6):
					c = Color(0.11, 0.11, 0.12)      # brackets
				img.set_pixel(x, y, c)
	return _finish(img)


## A terminal screen (home and housing computers, 1 Dec 2026; was 64 px): dark glass with faint rows, a title bar,
## lines of invented script in `ink`, a cursor block, a power light in the bezel. 256 px.
static func screen(ink: Color) -> ImageTexture:
	var t := 256
	var rng := _rng("screen" + str(ink))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	for y in t:
		for x in t:
			var c := Color(0.02, 0.05, 0.045) if (y / 2) % 2 == 0 else Color(0.025, 0.065, 0.055)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	var lit := Color(ink.r, ink.g, ink.b, 0.0)
	for y in range(18, 36):
		for x in range(16, t - 16):
			img.set_pixel(x, y, lit.darkened(0.6))
	var alpha := _alphabet(rng, 14)
	_script_line(img, rng, alpha, 22, 110, 21, 12, 1.6, lit, 0.62)
	var y := 48.0
	while y < t - 40:
		var dim := lit if rng.randf() < 0.8 else lit.darkened(0.45)
		_script_line(img, rng, alpha, 22 + (12 if rng.randf() < 0.3 else 0), rng.randf_range(90, t - 22), y, 9, 1.2, dim, 0.62)
		y += 16.0
	for yy in range(int(y) - 16, int(y) - 4):
		for xx in range(22, 30):
			img.set_pixel(xx, yy, lit.lightened(0.4))
	var bezel := Color(0.09, 0.09, 0.11, 1.0)
	for yy in t:
		for xx in t:
			if xx < 10 or yy < 10 or xx >= t - 10 or yy >= t - 10:
				img.set_pixel(xx, yy, bezel.lightened(0.08) if (xx < 2 or yy < 2) else bezel)
	for yy in range(t - 7, t - 4):
		for xx in range(t - 24, t - 20):
			img.set_pixel(xx, yy, Color(0.3, 1.0, 0.4, 0.0))
	return _finish(img)


## A roller shutter (stalls, Kiln, garages; 1 Dec 2026, was 64 px and grit-scaled): corrugations every 4 u lit along
## their tops, the housing lip, the bottom rail with its lock and handle; `tagged` adds two or three tags sprayed in
## invented letterforms (fat strokes, a dark outline, a highlight, drips) and a throw-up bubble, in faded paint.
## Worn afterwards by `gritted(..., "metal")` like the old one.
static func shutter(base: Color, tagged: bool, variant: int) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("shutter%d" % variant + str(base))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var blot := _noise(rng, 5, t)
	for y in t:
		var ph := y % (4 * k)
		for x in t:
			var c := _shade(base, (blot[y * t + x] - 0.5) * 0.25 + rng.randf_range(-0.02, 0.02))
			if ph < k / 2:
				c = c.lightened(0.18)
			elif ph < k:
				c = c.lightened(0.07)
			elif ph >= 3 * k + k / 2:
				c = c.darkened(0.42)
			elif ph >= 3 * k:
				c = c.darkened(0.18)
			img.set_pixel(x, y, c)
	_rect(img, 0, 0, t, 3 * k, base.darkened(0.55))
	_rect(img, 0, 3 * k - 2, t, 2, base.darkened(0.75))
	_slab(img, 0, 58 * k, t, 6 * k, base.darkened(0.3), maxi(1, k / 2))
	_slab(img, 28 * k, 59 * k, 8 * k, 2 * k, Color(0.5, 0.5, 0.52), 1)
	_rect(img, 31 * k, 61 * k, 2 * k, k, Color(0.06, 0.06, 0.06))
	if tagged:
		var alpha := _alphabet(rng, 10)
		for tag in rng.randi_range(2, 3):
			var ink := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.45), rng.randf_range(0.45, 0.7))
			var gh := float(t) * rng.randf_range(0.14, 0.22)
			var x0 := float(t) * rng.randf_range(0.04, 0.45)
			var y0 := float(t) * rng.randf_range(0.12, 0.6)
			var n := rng.randi_range(3, 5)
			var tilt := rng.randf_range(-0.12, 0.12)
			for pass_i in 3:   # outline, fill, highlight
				var wd: float = [gh * 0.2, gh * 0.12, gh * 0.03][pass_i]
				var c: Color = [Color(0.05, 0.05, 0.05), ink, ink.lightened(0.35)][pass_i]
				var off: Vector2 = [Vector2.ZERO, Vector2.ZERO, Vector2(-gh * 0.03, -gh * 0.03)][pass_i]
				var gr := RandomNumberGenerator.new()
				gr.seed = hash(Vector3i(tag, variant, 7))
				for i in n:
					var g: Array = alpha[gr.randi() % alpha.size()]
					var gx := x0 + float(i) * gh * 0.72
					var gy := y0 + float(i) * gh * tilt + gr.randf_range(-0.06, 0.06) * gh
					for st in g:
						var a: Vector2 = st[0]
						var b: Vector2 = st[1]
						_stroke(img, Vector2(gx + a.x * gh * 0.6, gy + a.y * gh) + off, Vector2(gx + b.x * gh * 0.6, gy + b.y * gh) + off, wd, c)
			for d in rng.randi_range(2, 5):   # drips
				var dx := int(x0 + rng.randf_range(0.0, float(n) * gh * 0.72))
				var dy := int(y0 + gh * 0.9)
				for i in rng.randi_range(k * 2, k * 8):
					_p(img, dx, dy + i, ink.darkened(0.1))
					_p(img, dx + 1, dy + i, ink.darkened(0.2))
	return _finish(img)


## A paper poster at 512 (detail round 3; the housing posters were 64 px blocks of colour): printed on aged paper or
## dark stock, laid out by `kind` (sky: a skyline print; face: a portrait in two tones; kanji: brush columns of invented
## script; circuit: a technical print; band: a gig bill; graff: a sprayed panel; anything else an abstract print), then
## worn: fold creases, a torn corner, tape at the top, water stains, fading, grime. Invented script only. Opaque (no
## self-lit pixels). Own RNG from the kind.
static func poster(kind: String) -> ImageTexture:
	var t := size()
	var rng := _rng("poster_" + kind)
	var alpha := _alphabet(rng, 14)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var dark := kind in ["sky", "circuit", "face", "graff"]
	var paper := Color(0.12, 0.12, 0.13) if dark else Color(0.74, 0.7, 0.6)
	var ink := Color(0.7, 0.66, 0.58) if dark else Color(0.12, 0.1, 0.09)
	var accent := Color(0.62, 0.22, 0.16)
	var blot := _noise(rng, 6, t)
	for y in t:
		for x in t:
			img.set_pixel(x, y, _shade(paper, (blot[y * t + x] - 0.5) * 0.16 + rng.randf_range(-0.015, 0.015)))
	var m := t / 16       # margin
	match kind:
		"sky":
			# A night skyline in three tones under a band of script; a few lit windows.
			var sky := Color(0.2, 0.16, 0.22)
			_rect(img, m, m, t - 2 * m, t / 2, sky)
			for band in 3:
				var tone: Color = [Color(0.16, 0.15, 0.19), Color(0.1, 0.1, 0.12), Color(0.05, 0.05, 0.06)][band]
				var x := m
				while x < t - m:
					var bw := rng.randi_range(t / 24, t / 9)
					var bh := rng.randi_range(t / 8, t / 2) - band * t / 16
					var top := t - m * 4 - bh + band * t / 12
					_rect(img, x, top, mini(bw, t - m - x), t - m * 4 - top, tone)
					if band == 2:
						for wy in range(top + 6, t - m * 4 - 6, t / 40):
							for wx in range(x + 4, x + bw - 4, t / 48):
								if rng.randf() < 0.12:
									_rect(img, wx, wy, 3, 4, Color(0.62, 0.5, 0.3))
					x += bw + rng.randi_range(0, 4)
			_script_line(img, rng, alpha, m * 2, t - m * 2, t - m * 3, float(t) / 22.0, 3.0, ink)
		"face":
			# A portrait as a flat two-tone print: head and shoulders in shadow, a hard light down one side.
			_rect(img, m, m, t - 2 * m, t - 2 * m, Color(0.3, 0.14, 0.12))
			var cx := t / 2
			for y in range(t / 6, t - m):
				var r := 0.0
				if y < t * 0.6:
					var v := (float(y) - t * 0.38) / (t * 0.22)
					r = t * 0.17 * sqrt(maxf(0.0, 1.0 - v * v))
				else:
					r = t * 0.17 + (float(y) - t * 0.6) * 0.9
				for x in range(int(cx - r), int(cx + r)):
					if x >= m and x < t - m:
						var lit := float(x - cx) > r * 0.25 and y < t * 0.62
						img.set_pixel(x, y, Color(0.66, 0.55, 0.46) if lit else Color(0.07, 0.06, 0.07))
			_script_line(img, rng, alpha, m * 2, t - m * 2, m * 2, float(t) / 16.0, 5.0, Color(0.78, 0.74, 0.66))
		"kanji":
			# Brush columns of invented script, one red seal.
			var col_w := t / 5
			for c in 3:
				var x := t - m * 2 - (c + 1) * col_w
				var y := m * 2
				while y < t - m * 4:
					_glyph_at(img, alpha[rng.randi() % alpha.size()], x + col_w * 0.2, y, col_w * 0.6, col_w * 0.7, float(t) / 48.0, ink)
					y += int(col_w * 0.85)
			_slab(img, m * 2, t - m * 5, t / 8, t / 8, accent, 2)
			_glyph_at(img, alpha[0], m * 2 + t / 40, t - m * 5 + t / 40, t / 13, t / 13, 3.0, Color(0.76, 0.66, 0.56))
		"circuit":
			# A technical print: traces, pads, a block of small script.
			var trace := Color(0.3, 0.38, 0.36)
			for i in 26:
				var x := rng.randi_range(m, t - m)
				var y := rng.randi_range(m, t - m * 5)
				var ln := rng.randi_range(t / 12, t / 3)
				if rng.randf() < 0.5:
					_rect(img, x, y, mini(ln, t - m - x), 3, trace)
				else:
					_rect(img, x, y, 3, mini(ln, t - m * 5 - y), trace)
				_rect(img, x - 4, y - 4, 10, 10, trace.lightened(0.2))
			for r in 3:
				_script_line(img, rng, alpha, m * 2, t / 2, t - m * 4 + r * t / 30, float(t) / 40.0, 2.0, ink)
		"band":
			# A gig bill: a big name in invented script, a figure, a block of dates.
			_rect(img, m, m * 4, t - 2 * m, t / 2, Color(0.2, 0.18, 0.17))
			var fx := t / 2
			for y in range(m * 6, m * 4 + t / 2):
				var w := t * 0.06 if y < m * 10 else t * 0.14
				_rect(img, int(fx - w), y, int(w * 2), 1, Color(0.06, 0.06, 0.06))
			_script_line(img, rng, alpha, m * 2, t - m * 2, m * 1.2, float(t) / 10.0, 9.0, accent)
			for r in 4:
				_script_line(img, rng, alpha, m * 2, t - m * 2, t / 2 + m * 5 + r * t / 18, float(t) / 26.0, 3.0, ink)
		"graff":
			_tags(img, rng, alpha, 3, 1)
		_:
			# An abstract print: overlapping blocks in two muted inks and a line of script.
			for i in 7:
				var c: Color = [accent, Color(0.24, 0.3, 0.34), Color(0.5, 0.44, 0.3)][i % 3]
				_rect(img, rng.randi_range(m, t / 2), rng.randi_range(m, t / 2), rng.randi_range(t / 8, t / 2), rng.randi_range(t / 10, t / 3), c)
			_script_line(img, rng, alpha, m * 2, t - m * 2, t - m * 3, float(t) / 20.0, 4.0, ink)
	_poster_wear(img, rng)
	grade(img, 0.35, 0.95, 0.04)
	return _finish(img)


## Sprayed tags over a surface already in `img`: `count` tags of invented letterforms with a dark outline, a fill and a
## highlight, and drips. `seed_salt` keeps two callers' tags apart.
static func _tags(img: Image, rng: RandomNumberGenerator, alpha: Array, count: int, seed_salt: int) -> void:
	var t := img.get_width()
	for tag in count:
		var ink := Color.from_hsv(rng.randf(), rng.randf_range(0.25, 0.4), rng.randf_range(0.4, 0.66))
		var gh := float(t) * rng.randf_range(0.1, 0.2)
		var x0 := float(t) * rng.randf_range(0.03, 0.5)
		var y0 := float(t) * rng.randf_range(0.08, 0.68)
		var n := rng.randi_range(3, 5)
		var tilt := rng.randf_range(-0.12, 0.12)
		for pass_i in 3:
			var wd: float = [gh * 0.2, gh * 0.12, gh * 0.03][pass_i]
			var c: Color = [Color(0.05, 0.05, 0.05), ink, ink.lightened(0.3)][pass_i]
			var off: Vector2 = [Vector2.ZERO, Vector2.ZERO, Vector2(-gh * 0.03, -gh * 0.03)][pass_i]
			var gr := RandomNumberGenerator.new()
			gr.seed = hash(Vector3i(tag, seed_salt, 11))
			for i in n:
				var g: Array = alpha[gr.randi() % alpha.size()]
				var gx := x0 + float(i) * gh * 0.72
				var gy := y0 + float(i) * gh * tilt + gr.randf_range(-0.06, 0.06) * gh
				for st in g:
					var a: Vector2 = st[0]
					var b: Vector2 = st[1]
					_stroke(img, Vector2(gx + a.x * gh * 0.6, gy + a.y * gh) + off, Vector2(gx + b.x * gh * 0.6, gy + b.y * gh) + off, wd, c)
		for d in rng.randi_range(2, 5):
			var dx := int(x0 + rng.randf_range(0.0, float(n) * gh * 0.72))
			var dy := int(y0 + gh * 0.9)
			for i in rng.randi_range(t / 40, t / 9):
				_p(img, dx, dy + i, ink.darkened(0.1))
				_p(img, dx + 1, dy + i, ink.darkened(0.2))


## A poster's wear: fading toward the top, two fold creases, water stains, a torn corner showing the wall, tape.
static func _poster_wear(img: Image, rng: RandomNumberGenerator) -> void:
	var t := img.get_width()
	var stain := _noise(rng, 4, t)
	for y in t:
		var fade := 0.12 * (1.0 - float(y) / float(t))
		for x in t:
			var c := img.get_pixel(x, y)
			var s := clampf((stain[y * t + x] - 0.62) * 4.0, 0.0, 1.0)
			c = c.lerp(Color(0.62, 0.58, 0.5), fade).lerp(Color(0.32, 0.26, 0.18), s * 0.35)
			c.a = 1.0
			img.set_pixel(x, y, c)
	for crease in [t / 2, t / 3 + rng.randi_range(-t / 20, t / 20)]:
		for x in t:
			_mix(img, x, crease, Color(0.82, 0.8, 0.74), 0.18)
		_dim_rect(img, 0, crease + 1, t, 2, -0.1)
	var torn := rng.randi() % 4
	var cx := 0 if torn % 2 == 0 else t - 1
	var cy := 0 if torn < 2 else t - 1
	var reach := rng.randi_range(t / 10, t / 6)
	for y in t:
		for x in t:
			var d := absi(x - cx) + absi(y - cy) + int(rng.randf_range(-3.0, 3.0))
			if d < reach:
				img.set_pixel(x, y, Color(0.3, 0.29, 0.28))
	for e in [t / 6, t - t / 6]:
		_rect(img, e - t / 20, 0, t / 10, t / 28, Color(0.66, 0.62, 0.5, 1.0))
	for n in 10:
		_run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 3), rng.randi_range(t / 8, t / 2), 2, 0.15)


## A wall of layered graffiti at 512 (detail round 3; the housing "graff" finish was 64 px blocks): stained concrete,
## old tags buffed out in grey patches, newer tags on top, posters' paste marks, grime at the foot. Invented letters.
static func graffiti() -> ImageTexture:
	var t := size()
	var rng := _rng("graffiti_wall")
	var alpha := _alphabet(rng, 16)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.36, 0.35, 0.33)
	var blot := _noise(rng, 7, t)
	for y in t:
		for x in t:
			img.set_pixel(x, y, _shade(base, (blot[y * t + x] - 0.5) * 0.24 + rng.randf_range(-0.03, 0.03)))
	_tags(img, rng, alpha, 4, 2)
	for i in 3:   # buffed-out patches in a slightly different grey
		var w := rng.randi_range(t / 6, t / 3)
		var h := rng.randi_range(t / 10, t / 5)
		var x := rng.randi_range(0, t - w)
		var y := rng.randi_range(0, t - h)
		for yy in h:
			for xx in w:
				_mix(img, x + xx, y + yy, base.lightened(0.06), 0.85)
	_tags(img, rng, alpha, 3, 3)
	for n in 14:
		_run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 2), rng.randi_range(t / 6, t / 2), 2, 0.2)
	for y in range(t - t / 6, t):
		var f := float(y - (t - t / 6)) / float(t / 6)
		for x in t:
			_dim(img, x, y, -f * 0.3)
	grade(img, 0.35, 0.95, 0.03)
	return _finish(img)


## Louvred plant casing (roof_pass.gd's setback plant, 1 Dec 2026; was a dark 64 px panel that read as a black cube):
## galvanised steel, a frame round two louvre banks, each slat lit along its lip with a dark slot under it, a service
## door with hinges and a warning plate, rust from the fixings and rain runs. No self-lit pixels.
static func louvre() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("louvre")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.44, 0.45, 0.44)
	var blot := _noise(rng, 6, t)
	for y in t:
		for x in t:
			img.set_pixel(x, y, _shade(base, (blot[y * t + x] - 0.5) * 0.22 + rng.randf_range(-0.02, 0.02)))
	# Two louvre banks either side of a door.
	for bank in [[4 * k, 22 * k], [42 * k, 18 * k]]:
		var x0: int = bank[0]
		var bw: int = bank[1]
		_slab(img, x0 - k, 5 * k, bw + 2 * k, 52 * k, base.darkened(0.25), k / 2)
		var y := 6 * k
		while y < 56 * k:
			_rect(img, x0, y, bw, k, base.lightened(0.22))
			_rect(img, x0, y + k, bw, 2 * k, base.darkened(0.62))
			_rect(img, x0, y + 3 * k, bw, k, base.darkened(0.3))
			y += 4 * k
	# The service door, its hinges and a pale warning plate.
	_slab(img, 28 * k, 8 * k, 12 * k, 52 * k, base.darkened(0.08), k / 2)
	for hy in [14 * k, 48 * k]:
		_rect(img, 28 * k, hy, k, 3 * k, base.darkened(0.5))
	_rect(img, 37 * k, 32 * k, k, 4 * k, base.darkened(0.55))
	_rect(img, 30 * k, 12 * k, 8 * k, 5 * k, Color(0.62, 0.56, 0.36))
	_rect(img, 31 * k, 13 * k, 6 * k, k, Color(0.15, 0.13, 0.1))
	# Rust from the fixings, rain runs, a dirty foot.
	for n in 18:
		var x := rng.randi_range(0, t - 1)
		var y0 := rng.randi_range(0, t / 2)
		var rust := rng.randf() < 0.4
		for i in rng.randi_range(t / 10, t / 3):
			var y := y0 + i
			if y >= t:
				break
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, c.lerp(Color(0.36, 0.2, 0.1), 0.35) if rust else c.darkened(0.18))
	for y in range(t - 6 * k, t):
		for x in t:
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.35 * float(y - (t - 6 * k)) / float(6 * k)))
	return _finish(img)


## A flat roof (1 Dec 2026, the roof pass; was 64 px violet sheets with glowing dots): a bitumen membrane laid in
## strips 16 u wide with lapped seams, fine gravel, dark ponding stains where water stands, repair patches in a
## fresher black, a scuffed walkway, two drain grates with rust round them and bird and moss specks. No self-lit
## pixels. Same tile as the old one; graded with the city's ground.
static func roof() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("roof membrane")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.17, 0.163, 0.152)
	var big := _noise(rng, 4, t)
	var mid := _noise(rng, 13, t)
	var pond := _noise(rng, 6, t)
	var strip := 16 * k
	var tones: Array[float] = []
	for i in 4:
		tones.append(rng.randf_range(-0.05, 0.05))
	for y in t:
		for x in t:
			var sx := x / strip
			var lx := x % strip
			var c := _shade(base, tones[sx] + (big[y * t + x] - 0.5) * 0.16 + (mid[y * t + x] - 0.5) * 0.1)
			var r := rng.randf()
			if r < 0.07:
				c = c.lightened(0.16 + rng.randf() * 0.1)     # gravel catching light
			elif r < 0.14:
				c = c.darkened(0.25)
			# Ponding: dark, smooth, a lighter tide line at its rim.
			var pv := pond[y * t + x]
			if pv < 0.3:
				c = c.lerp(Color(0.1, 0.105, 0.105), clampf((0.3 - pv) * 5.0, 0.0, 0.8))
			elif pv < 0.32:
				c = c.lightened(0.08)
			# The lap: a raised welt at the strip's edge, lit on its left, shadow beyond.
			if lx < k / 2:
				c = c.darkened(0.4)
			elif lx < k:
				c = c.lightened(0.14)
			elif lx < k + k / 2:
				c = c.darkened(0.12)
			img.set_pixel(x, y, c)
	# Cross seams every 32 u, staggered strip to strip.
	for sx in 4:
		var off := (sx % 2) * 16 * k
		for yy in [off, off + 32 * k]:
			for xx in strip:
				_p(img, sx * strip + xx, yy, base.darkened(0.45))
				_dim(img, sx * strip + xx, yy + 1, 0.1)
	# Repair patches: fresher, blacker squares with a lit top-left edge.
	for n in 5:
		var px := rng.randi() % t
		var py := rng.randi() % t
		var pw := rng.randi_range(4, 10) * k
		var ph := rng.randi_range(3, 8) * k
		for yy in ph:
			for xx in pw:
				var c := Color(0.14, 0.14, 0.135).lightened(rng.randf() * 0.06)
				if xx < 2 or yy < 2:
					c = c.lightened(0.12)
				elif xx >= pw - 2 or yy >= ph - 2:
					c = c.darkened(0.3)
				_p(img, px + xx, py + yy, c)
	# A scuffed walkway of pavers along one strip.
	var wx := 2 * strip + 3 * k
	for yy in t:
		for xx in 6 * k:
			var c := Color(0.27, 0.262, 0.245).darkened(rng.randf() * 0.1 + (mid[yy * t + (wx + xx) % t] - 0.5) * 0.2)
			if yy % (6 * k) < 1 or xx < 1:
				c = c.darkened(0.45)
			elif yy % (6 * k) < 3 or xx < 3:
				c = c.lightened(0.08)
			_p(img, wx + xx, yy, c)
	# Drains: a dark sump with a grate, rust stain round it.
	for d: Vector2i in [Vector2i(9, 41), Vector2i(53, 12)]:
		var cx: int = d.x * k
		var cy: int = d.y * k
		for yy in range(-5 * k, 5 * k):
			for xx in range(-5 * k, 5 * k):
				var dist := sqrt(float(xx * xx + yy * yy)) / float(5 * k)
				if dist < 1.0:
					_mix(img, cx + xx, cy + yy, Color(0.16, 0.1, 0.06), (1.0 - dist) * 0.45)
		_slab(img, cx - 2 * k, cy - 2 * k, 4 * k, 4 * k, Color(0.12, 0.12, 0.12), maxi(1, k / 2))
		for i in range(-2 * k + k / 2, 2 * k - k / 2, maxi(2, k / 2)):
			for j in range(-2 * k + k / 2, 2 * k - k / 2):
				_p(img, cx + i, cy + j, Color(0.03, 0.03, 0.03))
	# Moss and droppings.
	for n in 160:
		var x := rng.randi() % t
		var y := rng.randi() % t
		if rng.randf() < 0.5:
			_mix(img, x, y, Color(0.22, 0.25, 0.17), 0.5)
		else:
			_mix(img, x, y, Color(0.52, 0.5, 0.46), 0.6)
	return _finish(img)


## A rooftop skylight's glazing (the roof pass): a steel frame and glazing bars over 3 x 3 panes of wired glass, the
## room's light coming through dimmed (self-lit, but darker than a lamp: `warm` sodium-tungsten or cool tube), one or
## two panes dark (blind, board), grime in the corners and bird mess. 256 px, one per skylight.
static func skylight(warm: bool) -> ImageTexture:
	var t := 256
	var rng := _rng("skylight" + str(warm))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var lit := Color(0.62, 0.46, 0.3) if warm else Color(0.42, 0.5, 0.54)
	var frame := Color(0.16, 0.16, 0.16)
	var pane := t / 3
	var dark_a := rng.randi() % 9
	var dark_b := rng.randi() % 9
	var dirt := _noise(rng, 5, t)
	for y in t:
		for x in t:
			var px := x % pane
			var py := y % pane
			var idx := (y / pane) * 3 + x / pane
			var edge := mini(mini(px, pane - 1 - px), mini(py, pane - 1 - py))
			var c: Color
			if x < 12 or y < 12 or x >= t - 12 or y >= t - 12:
				c = frame.lightened(0.12) if (x < 4 or y < 4) else frame
			elif edge < 4:
				c = frame.lightened(0.06) if edge < 2 else frame.darkened(0.3)
			elif idx == dark_a or (idx == dark_b and rng.randf() < 0.97):
				c = Color(0.07, 0.075, 0.08).lightened(dirt[y * t + x] * 0.05)
			else:
				var g := lit.darkened(clampf((dirt[y * t + x] - 0.3) * 0.7, 0.0, 0.5) + float(maxi(0, 14 - edge)) * 0.02)
				if (px + py) % 14 == 0 or (px - py + 140) % 14 == 0:
					g = g.darkened(0.35)                     # the wire in the glass
				c = Color(g.r, g.g, g.b, 0.0)
			img.set_pixel(x, y, c)
	for n in 40:
		var x := rng.randi() % t
		var y := rng.randi() % t
		_p(img, x, y, Color(0.5, 0.49, 0.45))
	return _finish(img)


## Grass in a bed (tiles every 3-4 m): tufts of blades in dark olive greens, worn and dead patches, soil showing,
## litter of leaves; light from the upper left on each tuft.
static func lawn() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("lawn")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := _noise(rng, 4, t)
	var mid := _noise(rng, 12, t)
	var soil := Color(0.13, 0.11, 0.08)
	for y in t:
		for x in t:
			var i := y * t + x
			var wear := big[i] * 0.7 + mid[i] * 0.3
			var c := Color(0.10, 0.125, 0.075).lerp(Color(0.15, 0.16, 0.09), mid[i])
			if wear > 0.66:                                  # trodden thin: soil through the grass
				c = c.lerp(soil, minf(1.0, (wear - 0.66) * 4.0))
			elif wear < 0.3:                                 # a lush, darker patch
				c = c.darkened(0.2)
			img.set_pixel(x, y, _shade(c, rng.randf_range(-0.05, 0.05)))
	# Blades: short strokes, a light tip and a dark root.
	for n in t * t / 14:
		var x := rng.randi() % t
		var y := rng.randi() % t
		var length := rng.randi_range(k, 3 * k)
		var lean := rng.randf_range(-0.5, 0.5)
		var dead := mid[y * t + x] > 0.7 and rng.randf() < 0.5
		var tone := Color(0.17, 0.19, 0.1) if not dead else Color(0.26, 0.23, 0.14)
		tone = _shade(tone, rng.randf_range(-0.1, 0.12))
		for i in length:
			var f := float(i) / float(length)
			_p(img, x + int(lean * i), y - i, _shade(tone, -0.35 * (1.0 - f) + 0.12 * f))
	# Fallen leaves and litter.
	for n in 40:
		var x := rng.randi() % t
		var y := rng.randi() % t
		var c := Color(0.24, 0.17, 0.09) if rng.randf() < 0.8 else Color(0.5, 0.48, 0.44)
		_rect(img, x, y, rng.randi_range(2, k), rng.randi_range(1, k / 2 + 1), _shade(c, rng.randf_range(-0.1, 0.05)))
	return _finish(img)


## Leaves for an opaque crown (kiln_sky.gd `_clump`): overlapping leaf clusters, dark between them, catching light at
## the top of the tile (v = 0 is the top of a clump) and in shade under it.
static func foliage() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("foliage")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.035, 0.045, 0.03))
	var mid := _noise(rng, 8, t)
	for n in t * t / 90:
		var x := rng.randi() % t
		var y := rng.randi() % t
		var lit := 1.0 - float(y) / float(t)                 # the top of the clump faces the sky
		var tone := Color(0.09, 0.12, 0.065).lerp(Color(0.17, 0.2, 0.1), mid[y * t + x])
		if rng.randf() < 0.08:
			tone = Color(0.2, 0.18, 0.09)                     # a yellowing leaf
		tone = _shade(tone, -0.25 + 0.35 * lit + rng.randf_range(-0.08, 0.08))
		var lw := rng.randi_range(k, 2 * k)
		var lh := rng.randi_range(k / 2 + 1, k + k / 2)
		var ang := rng.randf_range(0.0, PI)
		var ca := cos(ang)
		var sa := sin(ang)
		for yy in range(-lw, lw + 1):
			for xx in range(-lw, lw + 1):
				var u := (xx * ca + yy * sa) / float(lw)
				var v := (-xx * sa + yy * ca) / float(lh)
				var dd := u * u + v * v
				if dd <= 1.0:
					# Lit upper-left edge, darker toward the stem.
					var edge := 0.08 if (xx < 0 and yy < 0 and dd > 0.5) else (-0.12 if dd > 0.7 else 0.0)
					_p(img, x + xx, y + yy, _shade(tone, edge))
	return _finish(img)


# --- containers (30 Nov 2026) ----------------------------------------------------------
## A shipping container's side, one 2.6 m tile (island and Saltflats stacks tile it; Kiln's yards stretch it): top and
## bottom rails, trapezoid corrugations lit on their left faces, faded paint, scrapes to primer and steel, rust along
## the bottom rail and running from the top, dents, and a stencilled block of invented characters. `paint` is muted.
static func container(paint: Color) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("container" + str(paint))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := _noise(rng, 4, t)
	var mid := _noise(rng, 14, t)
	var rib := 8 * k                                   # eight corrugations a tile
	var rail := 4 * k
	for y in t:
		var v := float(y) / float(t)
		for x in t:
			var i := y * t + x
			var c := _shade(paint, (big[i] - 0.5) * 0.24 + (mid[i] - 0.5) * 0.1 + rng.randf_range(-0.025, 0.025))
			c = c.lerp(Color(c.v, c.v, c.v * 0.98), 0.35 * (1.0 - v))  # the sun has bleached the top
			var lx := x % rib
			if lx < k:                                     # the rib's lit face
				c = c.lightened(0.12)
			elif lx < 2 * k:
				c = c.lightened(0.05)
			elif lx >= rib - k:                            # its shaded face
				c = c.darkened(0.3)
			elif lx >= rib - 2 * k:
				c = c.darkened(0.12)
			if y < rail:                                   # top rail
				c = _shade(paint.darkened(0.25), (mid[i] - 0.5) * 0.2)
				if y == rail - 1:
					c = c.darkened(0.4)
				elif y < k / 2 + 1:
					c = c.lightened(0.15)
			elif y >= t - rail:                            # bottom rail, rusted
				c = _shade(paint.darkened(0.3), (mid[i] - 0.5) * 0.2).lerp(RUST, 0.3 + 0.5 * big[i])
				if y == t - rail:
					c = c.lightened(0.12)
			img.set_pixel(x, y, c)
	# Rust: along the bottom rail and creeping up the ribs, and running from the top rail's joints.
	for x in t:
		var up := int((big[(t - rail) * t + x] * 0.6 + rng.randf() * 0.4) * 7.0 * k)
		for i in up:
			_mix(img, x, t - rail - i, RUST, 0.6 * (1.0 - float(i) / float(up + 1)))
	for n in 14:
		var x := rng.randi() % t
		var length := rng.randi_range(6 * k, 26 * k)
		for i in length:
			for ww in maxi(1, k / 3):
				_mix(img, x + ww, rail + i, RUST.lightened(0.05), 0.55 * (1.0 - float(i) / float(length)))
	# Scrapes to primer and steel: long horizontal gouges where something was dragged along.
	for n in 6:
		var x := rng.randi() % t
		var y := rng.randi_range(rail + 4 * k, t - rail - 4 * k)
		var length := rng.randi_range(10 * k, 40 * k)
		var drift := 0.0
		for i in length:
			drift += rng.randf_range(-0.12, 0.12)
			var col := BARE if rng.randf() < 0.6 else Color(0.36, 0.22, 0.17)
			for ww in rng.randi_range(1, maxi(1, k / 2)):
				_mix(img, x + i, y + int(drift) + ww, col, 0.7)
	# Dents: dark smudges on a couple of ribs.
	for n in 3:
		var cx := rng.randi() % t
		var cy := rng.randi_range(rail + 6 * k, t - rail - 6 * k)
		var r := rng.randi_range(3 * k, 6 * k)
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				var dd := sqrt(float(xx * xx + yy * yy)) / float(r)
				if dd < 1.0:
					_dim(img, cx + xx, cy + yy, -0.18 * (1.0 - dd) * (1.0 if xx > 0 else 0.4))
	# A stencilled block: owner's code and numbers in invented characters, faded and part scraped off.
	var alpha := _alphabet(rng, 10)
	var ink := Color(0.78, 0.76, 0.7)
	var sx := float(6 * k)
	var sy := float(rail + 5 * k)
	var stencil := Image.create(t, t, false, Image.FORMAT_RGBA8)
	stencil.fill(Color(0, 0, 0, 0))
	for row in 3:
		var gh := float(5 * k if row == 0 else 3 * k)
		var n := 4 if row == 0 else rng.randi_range(5, 8)
		var x := sx
		for g in n:
			_glyph_at(stencil, alpha[rng.randi() % alpha.size()], x, sy, gh * 0.6, gh, maxf(1.5, float(k) * (0.9 if row == 0 else 0.55)), Color(1, 1, 1, 1))
			x += gh * 0.85
		sy += gh + 2.0 * k
	for y in t:
		for x in t:
			if stencil.get_pixel(x, y).a > 0.5 and mid[y * t + x] < 0.78:
				_mix(img, x, y, ink, 0.55 + 0.25 * big[y * t + x])
	return _finish(img)


# --- ground --------------------------------------------------------------------

## Plain asphalt. Grates and manhole covers are separate pieces (`grate`, `manhole`),
## placed here and there by the island and the ward, so they do not repeat with the tile.
static func road() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("road")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.20, 0.195, 0.19)
	var wet := Color(0.07, 0.075, 0.08)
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
			# No standing water painted in: it repeated with the tile (the user, 3 Dec 2026: "the same literally
			# everywhere"). Puddles are the shader's wet pass, laid in world space (ps1_body `puddle_at`).
			var pool := big[i] * 0.75 + mid[i] * 0.25
			if pool > 0.7:                 # only a faint damp tone in the lowest parts of the tile
				c = c.lerp(wet, minf(1.0, (pool - 0.7) * 3.0) * 0.18)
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
	var base := Color(0.35, 0.34, 0.32)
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
	var lights := [Color(1.0, 0.8, 0.5), Color(0.82, 0.9, 1.0), Color(1.0, 0.68, 0.42), Color(0.9, 0.95, 0.85)]   # tungsten, tube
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
	# The palette (30 Nov): neon is a small accent, so one frame in four still has a working tube; the others are
	# dead sleeves, grey and grimy.
	var live_tube := hash(str(neon)) % 4
	for wy in 2:
		for wx in 2:
			var ox := (wx * 32 + 6) * k
			var oy := (wy * 32 + 7) * k
			var w := 20 * k
			var h := 16 * k
			var live := wy * 2 + wx == live_tube
			# The tube's light on the wall round it, painted in.
			var reach := 3 * k if live else 0
			for yy in range(-reach - k, h + reach + k):
				for xx in range(-reach - k, w + reach + k):
					var dx := maxi(maxi(-k - xx, xx - (w + k - 1)), 0)
					var dy := maxi(maxi(-k - yy, yy - (h + k - 1)), 0)
					var d := sqrt(float(dx * dx + dy * dy)) / float(reach)
					if d > 0.0 and d < 1.0 and yy < h / 4:   # only round the lintel, where the tube still works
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
					# The texture tiles every few metres, so a whole live frame came back on every other window up a
					# building (30 Nov): now even the live one is lit only along its lintel; sides and sill are dead.
					if not live or yy >= 0:
						# Dead sleeves sit close to the wall's own tone (30 Nov: lighter ones caught the street lamps and
						# read as a lit frame round every window).
						var sleeve := wall.lightened(0.06) if inner else wall.darkened(0.45)
						_p(img, ox + xx, oy + yy, _shade(sleeve, rng.randf_range(-0.06, 0.04)))
					elif dead >= 0 and absi(step % (2 * (w + h)) - dead) < 5 * k:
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


# --- the ward's shopfronts (1 Dec 2026) -------------------------------------------------------------------------
## Tallow Ward's shopfront (detail.gd, 2.5 m tall on the wall), in the old 64 px layout scaled up: a signboard across
## the top (a lightbox face with invented script in the shop's colour), the shop window over the left two thirds
## (lit interior: shelves of goods, a mullion, reflections, grime and condensation along the sill), a steel door with
## a glass upper panel on the right, and a kick plate under it all.
static func ward_shop(glass: Color, sign_colour: Color, variant: int) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("ward_shop%d" % variant)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var fine := _noise(rng, 30, t)
	var frame := Color(0.085, 0.083, 0.08)
	for y in t:
		for x in t:
			img.set_pixel(x, y, _shade(frame, (fine[y * t + x] - 0.5) * 0.1))
	# The signboard: a recessed lightbox in a dark steel surround.
	var lit_face := variant % 3 == 0
	var sb := Rect2i(2 * k, k, t - 4 * k, 11 * k)
	_slab(img, sb.position.x - k / 2, sb.position.y - k / 2, sb.size.x + k, sb.size.y + k, frame.lightened(0.06), maxi(1, k / 3))
	var board := sign_colour
	board.s = minf(board.s, 0.55)
	board.v = minf(board.v, 0.92)
	for y in range(sb.position.y, sb.end.y):
		for x in range(sb.position.x, sb.end.x):
			var v := float(y - sb.position.y) / float(sb.size.y)
			var c := board.darkened(0.15 + 0.25 * absf(v - 0.5)) if lit_face else Color(0.05, 0.05, 0.055)
			c = _shade(c, (fine[y * t + x] - 0.5) * 0.08)
			c.a = 0.0 if lit_face else 1.0
			img.set_pixel(x, y, c)
	var alpha := _alphabet(rng, 12)
	var ink := Color(0.04, 0.04, 0.04, 0.0) if lit_face else Color(board.r, board.g, board.b, 0.0)
	_script_line(img, rng, alpha, sb.position.x + 3 * k, sb.end.x - rng.randi_range(4, 14) * k, sb.position.y + 2 * k, 7.0 * k, k * 0.9, ink, 0.5)
	# The shop window: lit interior behind glass.
	var win := Rect2i(3 * k, 13 * k, 38 * k, 46 * k)
	var warm := glass
	for y in range(win.position.y, win.end.y):
		for x in range(win.position.x, win.end.x):
			var v := float(y - win.position.y) / float(win.size.y)
			var c := warm.darkened(0.15 + 0.4 * v)
			var row := (y - win.position.y) % (11 * k)
			if row >= 10 * k:
				c = warm.darkened(0.75)                     # a shelf
			elif row > 4 * k:
				var cell := Vector2i((x - win.position.x) / (3 * k), (y - win.position.y) / (11 * k))
				var hh := absi(hash(cell + Vector2i(variant * 31, 7)))
				if hh % 10 < 7:                             # goods on the shelf, packed in rows
					var g := Color.from_hsv(float(hh % 360) / 360.0, 0.35, 0.6)
					var top := 10 * k - 1 - (hh >> 4) % (5 * k)
					if row > top - 6 * k + k:
						c = g.darkened(0.2 + 0.4 * float((x - win.position.x) % (3 * k)) / float(3 * k))
			c = _shade(c, (fine[y * t + x] - 0.5) * 0.06)
			c.a = 0.0
			img.set_pixel(x, y, c)
	# Reflections: a pale diagonal streak and the street's lights in the glass; condensation and grime at the sill.
	var sx := rng.randi_range(win.position.x, win.end.x - 10 * k)
	for y in range(win.position.y, win.end.y):
		for d in 4 * k:
			var x := sx + d + (y - win.position.y) / 3
			if x < win.end.x:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(minf(1.0, c.r + 0.06), minf(1.0, c.g + 0.06), minf(1.0, c.b + 0.07), 0.0))
	for y in range(win.end.y - 6 * k, win.end.y):
		var f := 0.55 + 0.45 * float(win.end.y - y) / float(6 * k)
		for x in range(win.position.x, win.end.x):
			var c := img.get_pixel(x, y)
			var fog := 0.08 * (1.0 - f)
			img.set_pixel(x, y, Color(c.r * f + fog, c.g * f + fog, c.b * f + fog, 0.0))
	_slab(img, 21 * k - k / 2, win.position.y, 2 * k, win.size.y, frame.lightened(0.08), maxi(1, k / 3))   # mullion
	_slab(img, win.position.x - k, win.position.y - k, win.size.x + 2 * k, k, frame.lightened(0.1), 1)
	_slab(img, win.position.x - k, win.end.y, win.size.x + 2 * k, k, frame.lightened(0.14), 1)              # sill
	# The door: steel, a glass upper panel lit from inside, a push plate and a handle.
	var door := Rect2i(45 * k, 14 * k, 15 * k, 48 * k)
	_slab(img, door.position.x, door.position.y, door.size.x, door.size.y, Color(0.16, 0.16, 0.165), maxi(1, k / 2))
	var dg := Rect2i(47 * k, 16 * k, 11 * k, 28 * k)
	for y in range(dg.position.y, dg.end.y):
		for x in range(dg.position.x, dg.end.x):
			var c := glass.darkened(0.45 + 0.2 * float(y - dg.position.y) / float(dg.size.y))
			c.a = 0.0
			img.set_pixel(x, y, c)
	_rect(img, 47 * k, 46 * k, k, 5 * k, Color(0.55, 0.55, 0.58))
	_rect(img, 47 * k, 52 * k, 11 * k, 2 * k, Color(0.3, 0.3, 0.31))
	# The kick plate along the bottom, scuffed, and grime rising from the pavement.
	_slab(img, 0, 59 * k, 44 * k, 5 * k, Color(0.2, 0.19, 0.18), maxi(1, k / 2))
	for n in 30:
		_rect(img, rng.randi_range(0, 43 * k), rng.randi_range(59 * k, 63 * k), rng.randi_range(k, 4 * k), 1, Color(0.32, 0.31, 0.3))
	for y in range(52 * k, t):
		var f := 0.08 + 0.25 * float(y - 52 * k) / float(12 * k)
		for x in t:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				_dim(img, x, y, f)
	for n in 14:
		_run(img, rng, rng.randi_range(0, t - 2), rng.randi_range(12 * k, 14 * k), rng.randi_range(6 * k, 30 * k), rng.randi_range(1, 2), 0.18)
	return _finish(img)


## Market goods (stalls.gd "stall_goods<n>", textures.gd `goods` hands over; 2 Dec 2026, the detail pass: the 64 px
## piles were a blur of squares). produce: crates of round fruit in two colours, lit from the upper left, stalks
## and a slatted crate edge; fish: fish laid on crushed ice, dark backs, pale bellies, eyes, scale glints; tech: rows
## of boxed gadgets with small screens and a few lit LEDs; bottles: crates of bottles seen from above, caps and glass
## glints. Colours muted for small painted things (saturation about 0.35). Its own RNG per kind and variant.
static func goods(kind: String, variant: int) -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("goods" + kind + str(variant))
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := _noise(rng, 6, t)
	var bg: Color = {"produce": Color(0.2, 0.14, 0.09), "fish": Color(0.56, 0.6, 0.62), "tech": Color(0.07, 0.07, 0.08),
		"bottles": Color(0.12, 0.1, 0.08)}[kind]
	for y in t:
		for x in t:
			_p(img, x, y, _shade(bg, (big[y * t + x] - 0.5) * 0.2 + rng.randf_range(-0.03, 0.03)))
	match kind:
		"produce":
			var fruit: Array = [Color(0.62, 0.36, 0.14), Color(0.52, 0.16, 0.12), Color(0.34, 0.46, 0.18), Color(0.64, 0.56, 0.22),
				Color(0.38, 0.16, 0.3)]
			var a: Color = fruit[rng.randi() % fruit.size()]
			var b: Color = fruit[rng.randi() % fruit.size()]
			# Two crates side by side: slatted rims, fruit packed in staggered rows.
			for half in 2:
				var x0 := half * t / 2
				_slab(img, x0, 0, t / 2, 2 * k, Color(0.34, 0.25, 0.16), k / 2)
				_slab(img, x0, t - 2 * k, t / 2, 2 * k, Color(0.3, 0.22, 0.14), k / 2)
				_rect(img, x0, 0, k / 2, t, Color(0.1, 0.07, 0.05))
				var col: Color = a if half == 0 else b
				var r := int(2.3 * k)
				var row := 0
				var y := 2 * k + r
				while y < t - 2 * k:
					var x := x0 + r + 2 + (r if row % 2 == 1 else 0)
					while x < x0 + t / 2 - r:
						_fruit(img, rng, x + rng.randi_range(-2, 2), y + rng.randi_range(-2, 2), r, _shade(col, rng.randf_range(-0.1, 0.08)))
						x += 2 * r + 1
					y += int(1.75 * r)
					row += 1
		"fish":
			for n in 2200:                                   # crushed ice
				var x := rng.randi_range(0, t - 1)
				var y := rng.randi_range(0, t - 1)
				var s := rng.randi_range(2, 6)
				_rect(img, x, y, s, s, Color(0.78, 0.82, 0.84).darkened(rng.randf_range(0.0, 0.25)))
				_p(img, x, y, Color(0.92, 0.94, 0.95))
			for n in 11:
				var x := rng.randi_range(4 * k, t - 16 * k)
				var y := int((float(n) + 0.5) / 11.0 * float(t)) + rng.randi_range(-k, k)
				var red := rng.randf() < 0.2
				_fish(img, rng, x, y, rng.randi_range(10 * k, 13 * k), int(1.6 * k), Color(0.5, 0.2, 0.17) if red else Color(0.3, 0.34, 0.37))
		"tech":
			for y in range(k, t - 8 * k, 10 * k):
				_rect(img, 0, y + 8 * k, t, k, Color(0.16, 0.16, 0.17))           # shelf lip
				var x := k
				while x < t - 6 * k:
					var bw := rng.randi_range(5, 9) * k
					if x + bw > t - k:
						break
					var box: Color = [Color(0.2, 0.2, 0.22), Color(0.12, 0.12, 0.13), Color(0.32, 0.3, 0.27), Color(0.18, 0.22, 0.24)][rng.randi() % 4]
					_slab(img, x, y + k, bw - k, 7 * k, box, 2)
					if rng.randf() < 0.6:                    # a small screen
						_rect(img, x + k, y + 2 * k, bw - 3 * k, 3 * k, Color(0.06, 0.1, 0.11))
						_rect(img, x + k, y + 2 * k, bw - 3 * k, 2, Color(0.2, 0.26, 0.27))
					else:                                    # a printed label
						_rect(img, x + k, y + 5 * k, bw - 3 * k, k, Color(0.5, 0.5, 0.46))
					if rng.randf() < 0.35:                    # an LED, lit
						var led: Color = [Color(0.4, 0.9, 0.7), Color(0.95, 0.5, 0.2), Color(0.9, 0.2, 0.2)][rng.randi() % 3]
						_rect(img, x + bw - 3 * k, y + 6 * k, 3, 3, _glow(led))
					x += bw + rng.randi_range(0, 1) * k
		_:
			# Crates of bottles from above: a grid of cells, each a bottle neck and cap with a glint.
			var cell := 6 * k
			for cy in range(0, t, cell):
				for cx in range(0, t, cell):
					_rect(img, cx, cy, cell, 2, Color(0.2, 0.16, 0.1))
					_rect(img, cx, cy, 2, cell, Color(0.2, 0.16, 0.1))
					var glass: Color = [Color(0.16, 0.24, 0.16), Color(0.28, 0.2, 0.1), Color(0.3, 0.32, 0.3)][(cx / cell + cy / cell * 3 + rng.randi() % 2) % 3]
					var cap := Color.from_hsv(rng.randf(), 0.35, rng.randf_range(0.35, 0.6))
					var mx := cx + cell / 2
					var my := cy + cell / 2
					_disc(img, mx, my, int(2.2 * k), glass)
					_disc(img, mx, my, int(1.2 * k), cap)
					_disc(img, mx - k / 2, my - k / 2, k / 3 + 1, cap.lightened(0.35))
					_p(img, mx - int(1.8 * k), my - int(1.2 * k), Color(0.8, 0.82, 0.8))
	return _finish(img)


static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r:
				_p(img, cx + x, cy + y, c)


## A round fruit lit from the upper left: dark rim, a soft highlight, a stalk.
static func _fruit(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := sqrt(float(x * x + y * y)) / float(r)
			if d > 1.0:
				continue
			var light := clampf(0.5 - (float(x) + float(y)) / float(2 * r), 0.0, 1.0)
			var o := c.darkened(0.45 * d * d).lightened(0.18 * light * (1.0 - d))
			if d > 0.88:
				o = o.darkened(0.3)
			_p(img, cx + x, cy + y, o)
	var hx := cx - r / 3
	var hy := cy - r / 3
	_disc(img, hx, hy, maxi(1, r / 6), c.lightened(0.35))
	_rect(img, cx, cy - r + 1, 2, maxi(2, r / 4), Color(0.22, 0.18, 0.1))


## A fish lying along x from (x, y): tapered body, dark back, pale belly, eye, tail fin, a few scale glints.
static func _fish(img: Image, rng: RandomNumberGenerator, x0: int, y0: int, length: int, half: int, back: Color) -> void:
	for i in length:
		var u := float(i) / float(length)
		var hh := int(float(half) * (sin(minf(u * 1.15, 1.0) * PI) * 0.85 + 0.15))
		for j in range(-hh, hh + 1):
			var v := float(j) / float(maxi(hh, 1))
			var c := back.lerp(Color(0.72, 0.74, 0.72), clampf((v + 0.2) * 0.9, 0.0, 1.0))
			if absf(v) > 0.85:
				c = c.darkened(0.3)
			_p(img, x0 + i, y0 + j, c)
		if i % 5 == 0 and rng.randf() < 0.5:
			_p(img, x0 + i, y0 - hh / 3, Color(0.85, 0.87, 0.86))
	for j in range(-half, half + 1):                       # the tail
		for i in range(0, half + absi(j) / 2):
			_p(img, x0 + length + i - 2, y0 + j, back.darkened(0.15))
	_disc(img, x0 + half, y0 - half / 3, maxi(1, half / 3), Color(0.04, 0.04, 0.04))
	_p(img, x0 + half - 1, y0 - half / 3 - 1, Color(0.8, 0.8, 0.8))


## The wet floor of the under-city beneath the Crown's deck (upper.gd "road_wet"; textures.gd `wet_road` hands over,
## 2 Dec 2026: it was a 64 px violet-grey blur). The street's own asphalt, darker under the deck, with wider standing
## water and oily edges round the pools; no painted reflections (the shader's wet pass makes those from real lights).
static func wet_road() -> ImageTexture:
	var t := size()
	var img := road().get_image()
	img.clear_mipmaps()
	var rng := _rng("wet_road")
	var pools := _noise(rng, 6, t)
	var fine := _noise(rng, 24, t)
	var water := Color(0.045, 0.05, 0.055)
	for y in t:
		for x in t:
			var i := y * t + x
			var c := img.get_pixel(x, y).darkened(0.22)
			var p := pools[i] * 0.8 + fine[i] * 0.2
			if p > 0.6:                    # damp patches only: painted pools repeated with the tile
				c = c.lerp(water, minf(1.0, (p - 0.6) * 4.0) * 0.25)
			img.set_pixel(x, y, c)
	return _finish(img)


## Cast and patinated bronze (3 Dec 2026, avenues-2; the avenues' lamp standards, bollards, bins and pit edges read as
## wood in a 64 px noise): a dark oily brown-black base, fine vertical polishing lines, edges and hand-height bands
## rubbed back to a dull gold, verdigris (muted grey-green, never bright) gathered in blotches and running down from
## the top in streaks, black grime at the foot. No self-lit pixels; HSV saturation stays under 0.35 (a small fitting).
## Material gloss is raised by lighting.gd (GLOSS) so the per-pixel lights pick out the rubbed metal.
static func bronze() -> ImageTexture:
	var t := size()
	var k := t / 64
	var rng := _rng("bronze")
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var base := Color(0.17, 0.125, 0.085)
	var rubbed := Color(0.38, 0.29, 0.17)
	var verd := Color(0.24, 0.30, 0.26)
	var big := _noise(rng, 5, t)
	var mid := _noise(rng, 16, t)
	var pat := _noise(rng, 9, t)
	# Polishing lines: one value per column, drawn once.
	var line := PackedFloat32Array()
	line.resize(t)
	for x in t:
		line[x] = rng.randf_range(-0.035, 0.035)
	for y in t:
		var v := float(y) / float(t)
		for x in t:
			var i := y * t + x
			var c := _shade(base, (big[i] - 0.5) * 0.3 + (mid[i] - 0.5) * 0.12 + line[x] + rng.randf_range(-0.015, 0.015))
			# Rubbed-back metal where hands and weather wear it: a soft band and the mottle's high spots.
			var rub := clampf((mid[i] - 0.62) * 3.0, 0.0, 1.0) * 0.55
			rub += clampf(1.0 - absf(v - 0.42) * 7.0, 0.0, 1.0) * 0.25 * big[i]
			c = c.lerp(rubbed, clampf(rub, 0.0, 0.7))
			# Verdigris in blotches, heavier toward the top (rain sits there) and in the low spots of the mottle.
			var g := clampf((pat[i] - 0.55) * 2.6, 0.0, 1.0) * (0.45 + 0.4 * (1.0 - v)) * (1.0 - rub)
			c = c.lerp(verd, clampf(g, 0.0, 0.65))
			img.set_pixel(x, y, c)
	# Verdigris runs down from the top and from fixings.
	for n in 26:
		var x := rng.randi_range(0, t - 1)
		var y0 := rng.randi_range(-t / 8, t / 2)
		var length := rng.randi_range(t / 8, t / 2)
		var wd := rng.randi_range(1, k / 2 + 1)
		var s := rng.randf_range(0.2, 0.45)
		for j in length:
			var y := y0 + j
			if y < 0 or y >= t:
				continue
			var f := s * (1.0 - float(j) / float(length))
			for dx in wd:
				_mix(img, x + dx, y, verd.lightened(0.05), f)
	# Fine scratches through the patina to the metal.
	for n in 60:
		var x := rng.randi_range(0, t - 1)
		var y := rng.randi_range(0, t - 1)
		var dx := rng.randf_range(-1.0, 1.0)
		var dy := rng.randf_range(0.3, 1.0)
		for j in rng.randi_range(k, 4 * k):
			_mix(img, x + int(dx * j * 0.4), y + int(dy * j), rubbed.lightened(0.08), 0.45)
	# Pits and dark specks.
	for n in 900:
		_mix(img, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), Color(0.05, 0.04, 0.03), rng.randf_range(0.3, 0.7))
	# Grime at the foot of the tile.
	for y in range(t - 8 * k, t):
		var f := 0.4 * float(y - (t - 8 * k)) / float(8 * k)
		for x in t:
			_dim(img, x, y, -f)
	return _finish(img)
