extends RefCounted
## The building faces repainted at 512x512 (textures_hd.gd's size(); LOWLIGHT_TEX=256 paints them at 256,
## LOWLIGHT_TEX=64 keeps facades.gd's 64 px faces). facades.gd's painters hand over to these at their end,
## through `cached`, after their own painting has drawn its random numbers.
## The same rules as textures_hd.gd (whose kit, `Hd._slab`, `Hd._window` and the rest, these borrow):
## - own RNG per painter (`Hd._rng`, seeded from the name and the main colour);
## - layouts in "u" (k = size() / 64 texture pixels per old pixel), so storeys, bays and windows sit where the
##   64 px face had them and the tile covers the same ground; k for structure, single pixels for grain;
## - alpha 0 marks a self-lit pixel, and the lit share stays about where the old face had it (one in five
##   windows or fewer);
## - mipmaps on every texture (`Hd._finish`), or a skyline of lit windows sparkles.
## (brick, tenement and neon_frames are in textures_hd.gd.)

const Hd := preload("res://scripts/textures_hd.gd")
## A folder of its own inside textures_hd.gd's cache: that script's prune clears every file in user://texcache/
## that is not its own, and leaves folders alone.
const CACHE := "user://texcache/fhd/"

static var _stamp := ""
static var _mem := {}   # facades.all() runs twice (island and ward): the second asks for the same textures


## A face from the cache (memory, then disk), painting and storing it on a miss. The key holds the painter, its
## arguments, the size and a hash of this script and textures_hd.gd (whose kit it uses); stale files are removed
## once a run.
## The palette (textures_hd.gd GRADE): [saturation cap, value scale, warmth] for each face's opaque pixels.
## The screen wall is not in it: a billboard, its lit colour calmed to saturation 0.5 in `cached`.
const FGRADE := {
	"curtain": [0.22, 1.0, 0.0], "fins": [0.2, 0.92, 0.02], "corporate": [0.18, 0.9, 0.02], "braced": [0.2, 1.0, 0.0],
	"deco": [0.2, 0.9, 0.03], "megablock": [0.2, 0.9, 0.03], "hotel": [0.18, 0.9, 0.03], "brutalist": [0.1, 0.92, 0.03],
	"patchwork": [0.28, 0.88, 0.03], "industrial": [0.24, 0.9, 0.03], "datacentre": [0.18, 0.9, 0.0],
	"warehouse": [0.24, 0.9, 0.03],
}


static func cached(painter: String, args := []) -> ImageTexture:
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/facades_hd.gd") + FileAccess.get_file_as_string("res://scripts/textures_hd.gd")
		_stamp = "%x" % (src.hash() if src != "" else 1)
		_prune()
	var key := "fhd_%s_%d_%x_%s" % [painter, Hd.size(), str(args).hash(), _stamp]
	if _mem.has(key):
		return _mem[key]
	var path := CACHE + key + ".res"
	var tex: ImageTexture = null
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			tex = hit
	if tex == null:
		var script: GDScript = load("res://scripts/facades_hd.gd")
		tex = script.callv(painter, args)
		if FGRADE.has(painter):
			tex = Hd.graded(tex, FGRADE[painter])
		elif painter == "screens":
			# The billboard keeps its colour, calmed (1 Dec 2026: its purple and green were the loudest planes left).
			var img := tex.get_image()
			img.clear_mipmaps()
			Hd.grade(img, 0.25, 0.9, 0.0, 0.5)
			tex = Hd._finish(img)
		DirAccess.make_dir_recursive_absolute(CACHE)
		ResourceSaver.save(tex, path)
	_mem[key] = tex
	return tex


static func _prune() -> void:
	var dir := DirAccess.open(CACHE)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("fhd_") and not f.ends_with("_" + _stamp + ".res"):
			dir.remove(f)


# --- kit ---------------------------------------------------------------------------

static func _img(t: int) -> Image:
	return Image.create(t, t, false, Image.FORMAT_RGBA8)


## Tileable smooth noise, 0..1 (as textures_hd.gd's `_noise`, with the per-column work done once).
static func _smooth(rng: RandomNumberGenerator, cells: int, t: int) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(cells * cells)
	for i in cells * cells:
		grid[i] = rng.randf()
	var x0 := PackedInt32Array()
	var x1 := PackedInt32Array()
	var tx := PackedFloat32Array()
	x0.resize(t)
	x1.resize(t)
	tx.resize(t)
	var step := float(t) / float(cells)
	for x in t:
		var f := float(x) / step
		x0[x] = int(f) % cells
		x1[x] = (x0[x] + 1) % cells
		var a := f - floorf(f)
		tx[x] = a * a * (3.0 - 2.0 * a)
	var out := PackedFloat32Array()
	out.resize(t * t)
	for y in t:
		var r0 := x0[y] * cells
		var r1 := x1[y] * cells
		var ty := tx[y]
		var row := y * t
		for x in t:
			var a := grid[r0 + x0[x]]
			var b := grid[r1 + x0[x]]
			var top := a + (grid[r0 + x1[x]] - a) * tx[x]
			var bot := b + (grid[r1 + x1[x]] - b) * tx[x]
			out[row + x] = top + (bot - top) * ty
	return out


## Fill with a base colour: broad mottle, a finer octave of the same noise (read at three times the frequency,
## so it still tiles) and per-pixel grain; where the broad noise passes `stain_at`, darker by up to `stain`
## (soot, damp). Returns the broad noise for later use.
static func _fill(img: Image, rng: RandomNumberGenerator, base: Color, mottle: float, grain: float, cells := 5, stain_at := 2.0, stain := 0.0) -> PackedFloat32Array:
	var t := img.get_width()
	var big := _smooth(rng, cells, t)
	for y in t:
		var y3 := ((y * 3) % t) * t
		for x in t:
			var n := big[y * t + x]
			var f := (n - 0.5) * mottle + (big[y3 + (x * 3) % t] - 0.5) * mottle * 0.5 + rng.randf_range(-grain, grain)
			if n > stain_at:
				f -= (n - stain_at) * stain
			img.set_pixel(x, y, Hd._shade(base, f))
	return big


## Specks: n single pixels lightened or darkened a little (pitting, dust, chips).
static func _specks(img: Image, rng: RandomNumberGenerator, n: int, f: float) -> void:
	var t := img.get_width()
	for i in n:
		Hd._dim(img, rng.randi() % t, rng.randi() % t, f * rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0))


## A horizontal ledge across the whole tile: lit top edge, body, dark underside, cast shadow beneath.
static func _ledge(img: Image, y: int, h: int, c: Color, shadow: int) -> void:
	var t := img.get_width()
	Hd._rect(img, 0, y, t, h, c)
	Hd._rect(img, 0, y, t, 1, c.lightened(0.28))
	Hd._rect(img, 0, y + 1, t, 1, c.lightened(0.12))
	Hd._rect(img, 0, y + h - 1, t, 1, c.darkened(0.45))
	for s in shadow:
		for x in t:
			Hd._dim(img, x, y + h + s, -0.38 * (1.0 - float(s) / float(shadow)))


## Dark glass, seen from the street at night: a cool gradient (sky above is lighter), a broad sheen that runs on
## across panes (it uses the tile's own coordinates) and a faint diagonal reflection.
static func _glass(img: Image, x: int, y: int, w: int, h: int, tone: Color, sheen: PackedFloat32Array) -> void:
	var t := img.get_width()
	for yy in h:
		var v := float(yy) / float(h)
		var py := posmod(y + yy, t)
		for xx in w:
			var px := posmod(x + xx, t)
			var s := sheen[py * t + px]
			var d := fposmod(float(px) * 0.55 + float(py), float(t)) / float(t)
			var c := tone.lightened(0.07 * (1.0 - v) + (s - 0.5) * 0.12)
			if d > 0.30 and d < 0.345:
				c = c.lightened(0.07)
			elif d > 0.37 and d < 0.38:
				c = c.lightened(0.05)
			c.a = 1.0
			img.set_pixel(px, py, c)


## A lit office seen through glass: ceiling and its light fittings, the back of the room, a desk line with
## screens and chairs on it in silhouette, a blind part down in some. Self-lit, kept at lamplight.
static func _office(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, k: int, lit: Color, room := -1) -> void:
	var e := maxi(1, k / 2)
	var ceil_h := maxi(e, h / 7)
	var desk := int(float(h) * rng.randf_range(0.6, 0.72))
	var kind := room if room >= 0 else rng.randi() % 4   # 0 open plan, 1 blind, 2 vertical blinds, 3 bare and dim
	var pulled := rng.randf_range(0.2, 0.55)
	var fit := rng.randi_range(0, 3 * k)
	var dim := 0.08 if kind == 3 else 0.0
	for yy in h:
		var v := float(yy) / float(h)
		for xx in w:
			var c := lit.darkened(0.24 + dim + 0.22 * v + rng.randf_range(-0.025, 0.025))
			if yy < ceil_h:
				c = lit.darkened(0.55)
				if yy >= ceil_h / 3 and yy < ceil_h / 3 + e and posmod(xx + fit, 4 * k) < 2 * k:
					c = lit.lightened(0.05)                   # a strip light
			elif yy >= desk and yy < desk + maxi(1, e / 2):
				c = lit.darkened(0.35)                        # desk top catching the light
			elif yy >= desk:
				c = lit.darkened(0.66 + 0.1 * v)              # under the desks
			if kind == 1 and v < pulled and yy >= ceil_h:
				c = c.darkened(0.32 if (yy / maxi(1, e)) % 2 == 0 else 0.16)
			elif kind == 2 and (xx / maxi(1, e)) % 3 == 0:
				c = c.darkened(0.18)
			if yy < e or xx < e:
				c = c.darkened(0.4)                           # the frame's shadow
			Hd._p(img, x + xx, y + yy, Hd._glow(c))
	# Screens and chair backs on the desk line, a pillar or a plant now and then.
	var n := rng.randi_range(0, maxi(1, w / (3 * k)))
	for i in n:
		var sx := x + rng.randi_range(e, maxi(e, w - 2 * k))
		var sw := rng.randi_range(k, 2 * k)
		var sh := rng.randi_range(k * 3 / 4, k + e)
		for yy in sh:
			for xx in sw:
				if sx + xx >= x + w:
					continue
				var c := lit.darkened(0.72)
				if yy > 0 and yy < sh - 1 and xx > 0 and xx < sw - 1:
					c = Color(0.55, 0.75, 1.0).darkened(0.35) if rng.randf() < 0.9 else Color(0.7, 0.85, 1.0)
				Hd._p(img, sx + xx, y + desk - sh + yy, Hd._glow(c))
		if rng.randf() < 0.5:   # a chair back below it
			for yy in range(desk - e, mini(h, desk + k)):
				for xx in range(sw / 4, sw - sw / 4):
					if sx + xx < x + w:
						Hd._p(img, sx + xx, y + yy, Hd._glow(lit.darkened(0.8)))
	if rng.randf() < 0.3:
		var px := x + rng.randi_range(0, maxi(0, w - k))
		for yy in range(ceil_h, h):
			for xx in mini(k, w):
				if px + xx < x + w:
					Hd._p(img, px + xx, y + yy, Hd._glow(lit.darkened(0.62 + 0.15 * float(xx) / float(k))))


## A run of dirt from a ledge, but only on pixels that are not glass-lit.
static func _runs(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, n: int, k: int, strength: float) -> void:
	for i in n:
		Hd._run(img, rng, x + rng.randi_range(0, maxi(0, w)), y, rng.randi_range(2, 9) * k, maxi(1, k / 2 + rng.randi_range(-1, 1)), strength)


## Lit choices in runs: each item is on with p, or carries on its left neighbour's light with `carry`.
static func _runs_of_light(rng: RandomNumberGenerator, count: int, p: float, carry: float) -> Array[bool]:
	var out: Array[bool] = []
	var prev := false
	for i in count:
		var on := rng.randf() < p or (prev and rng.randf() < carry)
		out.append(on)
		prev = on
	return out


## Which of n windows are lit: round(n * p) of them (at least one when n * p reaches a half), picked at
## random, so a tile with few windows keeps the old face's share instead of rolling all dark or half lit.
static func _lit_set(rng: RandomNumberGenerator, n: int, p: float) -> Array[bool]:
	var out: Array[bool] = []
	var order: Array[int] = []
	for i in n:
		out.append(false)
		order.append(i)
	for i in range(n - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp := order[i]
		order[i] = order[j]
		order[j] = tmp
	for i in roundi(float(n) * p):
		out[order[i]] = true
	return out


## A light fitting's glow painted onto the surface round (cx, cy) (not self-lit: light on the wall).
static func _spill(img: Image, cx: int, cy: int, rx: int, ry: int, c: Color, amount: float) -> void:
	for yy in range(-ry, ry + 1):
		for xx in range(-rx, rx + 1):
			var d := sqrt(pow(float(xx) / float(rx), 2.0) + pow(float(yy) / float(ry), 2.0))
			if d < 1.0:
				Hd._mix(img, cx + xx, cy + yy, c, amount * (1.0 - d) * (1.0 - d))


## Blocky glyphs with no meaning (stencils, panel codes): n characters on a 3 x 5 grid of cells `c` px.
static func _glyphs(img: Image, rng: RandomNumberGenerator, x: int, y: int, n: int, c: int, col: Color, glow := false) -> void:
	for g in n:
		var bits := rng.randi_range(0x2000, 0x7fff)
		bits |= 0x4000 | 0x1                                  # always a top-left and a bottom-right cell
		for cy in 5:
			for cx in 3:
				if bits & (1 << (cy * 3 + cx)):
					var cc := col if not glow else Hd._glow(col)
					Hd._rect(img, x + g * 4 * c + cx * c, y + cy * c, c, c, cc)


# --- downtown ----------------------------------------------------------------------

## Glass curtain wall: an 8 x 8 grid of panes (8 u) in slim mullions, a spandrel band each storey (32 u).
static func curtain(glass: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("curtain" + str(glass))
	var img := _img(t)
	var sheen := _smooth(rng, 3, t)
	var mull := glass.lerp(Color(0.05, 0.055, 0.07), 0.6)
	for storey in 2:
		var on := _runs_of_light(rng, 24, 0.055, 0.5)   # rows 0..2 of the storey; the fourth is behind the band
		if not on.has(true):
			on[rng.randi() % 24] = true
		for row in 4:
			for col in 8:
				var px := (col * 8 + 1) * k
				var py := (storey * 32 + row * 8 + 1) * k
				var tone := glass.lightened(rng.randf_range(0.0, 0.08))
				if row < 3 and on[row * 8 + col]:
					_office(img, rng, px, py, 7 * k, 7 * k, k, lit)
				else:
					_glass(img, px, py, 7 * k, 7 * k, tone, sheen)
					if rng.randf() < 0.18:                 # a dark room behind: blinds just showing
						for yy in range(k, 4 * k):
							if yy % 3 == 0:
								Hd._dim_rect(img, px, py + yy, 7 * k, 1, 0.05)
					Hd._dim_rect(img, px, py, 7 * k, e, -0.3)
					Hd._dim_rect(img, px, py, e, 7 * k, -0.2)
	# Mullions and transoms: a lit face, a dark side, a seal line.
	var prof: Array[Color] = []
	for w in k:
		prof.append(mull.lightened(0.3) if w == 0 else (mull.lightened(0.12) if w == 1 else (mull.darkened(0.5) if w == k - 1 else mull)))
	for g in range(0, t, 8 * k):
		for w in k:
			Hd._rect(img, 0, g + w, t, 1, prof[w])   # transoms
	for g in range(0, t, 8 * k):
		for w in k:
			Hd._rect(img, g + w, 0, 1, t, prof[w])   # mullions, in front
	# Spandrel bands (28..31 u of each storey): a lit ledge, a panel with brushed lines and seams, dirt below.
	for storey in 2:
		var by := (storey * 32 + 28) * k
		var panel := Color(0.07, 0.08, 0.10).lerp(glass, 0.3)
		for yy in 4 * k:
			for x in t:
				var c := panel.lightened(rng.randf_range(0.0, 0.03) + (0.04 if (yy + x / (8 * k)) % 3 == 0 else 0.0))
				if yy < e:
					c = Color(0.14, 0.15, 0.18).lightened(0.25 if yy == 0 else 0.0)
				elif yy < e + 1:
					c = panel.darkened(0.5)
				elif x % (8 * k) < 1:
					c = panel.lightened(0.18)
				elif x % (8 * k) < 2:
					c = panel.darkened(0.55)
				elif yy == 4 * k - 1:
					c = panel.darkened(0.45)
				img.set_pixel(x, by + yy, c)
		for n in 10:
			Hd._run(img, rng, rng.randi() % t, by + e + 2, rng.randi_range(k, 3 * k), 1, -0.18)
	return Hd._finish(img)


## Vertical fins standing proud of dark glass; lit bays between them, a metal band at each floor.
static func fins(metal: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("fins" + str(metal))
	var img := _img(t)
	var sheen := _smooth(rng, 3, t)
	var dark := Color(0.04, 0.05, 0.08)
	# Glass first: opaque spandrel glass outside the vision band (5..21 u), and the vision band itself.
	for storey in 2:
		var oy := storey * 32 * k
		_glass(img, 0, oy, t, 5 * k, dark.darkened(0.15), sheen)
		_glass(img, 0, oy + 22 * k, t, 8 * k, dark.darkened(0.15), sheen)
		for y in [oy + 2 * k, oy + 26 * k]:
			Hd._dim_rect(img, 0, y, t, 1, 0.06)
		_glass(img, 0, oy + 5 * k, t, 17 * k, dark, sheen)
		var on := _runs_of_light(rng, 8, 0.1, 0.5)
		for bay in 8:
			if on[bay]:
				_office(img, rng, bay * 8 * k + 3 * k, oy + 5 * k, 5 * k, 17 * k, k, lit)
		# The floor band: metal with a lit top, its shadow on the glass under it.
		var by := oy + 30 * k
		Hd._rect(img, 0, by, t, 2 * k, metal.darkened(0.35))
		Hd._rect(img, 0, by, t, 1, metal.lightened(0.15))
		Hd._rect(img, 0, by + 2 * k - 1, t, 1, metal.darkened(0.6))
		for x in t:
			for s in e:
				Hd._dim(img, x, by + 2 * k + s, -0.3)
			if x % (8 * k) == 3 * k:
				Hd._rect(img, x, by + k / 2, 1, k, metal.darkened(0.6))
	# The fins: 3 u deep, a bright edge turned to the light, brushed grain, a shadow cast to the right.
	var fw := 3 * k
	for x0 in range(0, t, 8 * k):
		var grain: Array[float] = []
		for xx in fw:
			grain.append(rng.randf_range(-0.04, 0.04))
		for y in t:
			if y % (32 * k) >= 30 * k:
				continue
			for xx in fw:
				var s := float(xx) / float(fw)
				var c := metal.lightened(0.28 * (1.0 - s * 2.0)) if s < 0.5 else metal.darkened(0.55 * (s - 0.5) * 2.0)
				c = Hd._shade(c, grain[xx] + rng.randf_range(-0.015, 0.015))
				if xx == 0:
					c = metal.lightened(0.4)
				elif xx == fw - 1:
					c = metal.darkened(0.65)
				if y % (16 * k) == 0:
					c = c.darkened(0.4)                        # a joint in the fin
				elif y % (16 * k) == 1:
					c = c.lightened(0.15)
				img.set_pixel(x0 + xx, y, c)
			for s in k:
				Hd._dim(img, x0 + fw + s, y, -0.35 * (1.0 - float(s) / float(k)))
	for n in 26:
		Hd._run(img, rng, rng.randi() % t, (rng.randi() % 2) * 32 * k + 32 * k, rng.randi_range(k, 4 * k), 1, -0.15)
	return Hd._finish(img)


## Dark corporate cladding: panels with fine joints and fixings, two ribbon windows per tile, neon strips.
static func corporate(panel: Color, neon: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("corporate" + str(neon))
	var img := _img(t)
	var big := _smooth(rng, 5, t)
	# Each panel (16 x 8 u) has its own sheen, darker toward the lower right; main joints every 16 x 32 u,
	# fine ones every 8 u, fixings at the corners.
	var tones: Array[float] = []
	for i in 64:
		tones.append(rng.randf_range(-0.05, 0.05))
	var joint := panel.darkened(0.6)
	var fine := panel.darkened(0.35)
	var fix := panel.lightened(0.35)
	for y in t:
		var ly := y % (8 * k)
		var my := y % (32 * k)
		var y3 := ((y * 3) % t) * t
		for x in t:
			var lx := x % (16 * k)
			var c: Color
			if lx < e or my < e:
				c = joint
			elif ly == 0:
				c = fine
			elif (lx == 2 * k or lx == 14 * k) and (ly == k or ly == 7 * k):
				c = fix
			else:
				var f: float = tones[(y / (8 * k)) * 4 + x / (16 * k)] + 0.06 * (1.0 - float(lx + ly) / float(24 * k))
				f += (big[y * t + x] - 0.5) * 0.12 + (big[y3 + (x * 3) % t] - 0.5) * 0.06 + rng.randf_range(-0.012, 0.012)
				if lx == e or my == e:
					f += 0.14
				elif ly == 1:
					f += 0.08
				c = Hd._shade(panel, f)
			img.set_pixel(x, y, c)
	# Ribbon windows at 8 u and 40 u, seven high; two of the eight bays lit.
	var lit_bays := [rng.randi() % 4, 4 + rng.randi() % 4]
	var white := Color(0.75, 0.85, 1.0)
	for b in 2:
		var band := (8 + b * 32) * k
		for bay in 4:
			var ox := bay * 16 * k
			if lit_bays.has(b * 4 + bay):
				_office(img, rng, ox, band, 16 * k, 7 * k, k, white, 0)
			else:
				_glass(img, ox, band, 16 * k, 7 * k, Color(0.05, 0.06, 0.09), big)
				Hd._dim_rect(img, ox, band, 16 * k, e, -0.35)
			Hd._rect(img, ox, band, k, 7 * k, panel.darkened(0.5))   # mullion
			Hd._rect(img, ox, band, 1, 7 * k, panel.lightened(0.15))
		Hd._rect(img, 0, band - 1, t, 1, panel.darkened(0.6))
		Hd._rect(img, 0, band + 7 * k, t, e, panel.lightened(0.2))       # sill
		Hd._rect(img, 0, band + 7 * k + e, t, 1, panel.darkened(0.5))
		for x in t:
			for s in e:
				Hd._dim(img, x, band + 7 * k + e + 1 + s, -0.25)
		_runs(img, rng, 0, band + 7 * k + 2 * e, t, 8, k, -0.12)
	# Neon strips at 30 u and 62 u: a channel, a bright core in its sleeve, clips, light on the cladding.
	# The palette (30 Nov): only the one at 62 u is lit, and dimmer; the one at 30 u is an empty channel.
	for sx in [30 * k, 62 * k]:
		if sx == 30 * k:
			for y in t:
				Hd._rect(img, sx, y, 2 * k, 1, panel.darkened(0.55))
				img.set_pixel(sx, y, panel.lightened(0.12))
			continue
		neon = neon.darkened(0.3)
		for y in t:
			for s in 5 * k:
				var d := float(s) / float(5 * k)
				Hd._mix(img, sx - 1 - s, y, neon.darkened(0.3), 0.3 * (1.0 - d) * (1.0 - d))
				Hd._mix(img, sx + 2 * k + s, y, neon.darkened(0.3), 0.3 * (1.0 - d) * (1.0 - d))
		for y in t:
			for xx in 2 * k:
				var mid := absf(float(xx) - float(2 * k - 1) / 2.0) / float(k)
				var c := neon.lightened(0.3) if mid < 0.25 else (neon if mid < 0.6 else neon.darkened(0.35))
				if xx == 0 or xx == 2 * k - 1:
					img.set_pixel(sx + xx, y, panel.darkened(0.7))
				else:
					img.set_pixel(sx + xx, y, Hd._glow(c))
			if y % (8 * k) < e:
				Hd._rect(img, sx, y, 2 * k, 1, Color(0.06, 0.06, 0.08))   # clip
	# A service hatch and a vent grille.
	var hx := (4 + rng.randi() % 20) * k
	Hd._slab(img, hx, 20 * k, 5 * k, 6 * k, panel.lightened(0.04), 1)
	Hd._rect(img, hx + 4 * k, 22 * k, k / 2 + 1, 2 * k, panel.darkened(0.6))
	var vx := (36 + rng.randi() % 20) * k
	for yy in range(0, 4 * k, 2):
		Hd._rect(img, vx, 52 * k + yy, 8 * k, 1, panel.darkened(0.55))
	Hd._rect(img, vx, 52 * k - 1, 8 * k, 1, panel.lightened(0.2))
	_specks(img, rng, t * 6, 0.06)
	return Hd._finish(img)


## Glazing behind diagonal steel bracing: an X across each 64 u bay, a beam along the top.
static func braced(glass: Color, steel: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("braced" + str(glass))
	var img := _img(t)
	var sheen := _smooth(rng, 3, t)
	var frame := Color(0.05, 0.05, 0.06)
	var lit_w := _lit_set(rng, 16, 0.12)
	for py in 4:
		for px in 4:
			var ox := px * 16 * k
			var oy := py * 16 * k
			if lit_w[py * 4 + px]:
				_office(img, rng, ox, oy, 16 * k, 16 * k, k, lit)
			else:
				_glass(img, ox, oy, 16 * k, 16 * k, glass.lightened(rng.randf_range(0.0, 0.07)), sheen)
			Hd._rect(img, ox + 8 * k, oy, 1, 16 * k, frame.lightened(0.1))   # glazing bars
			Hd._rect(img, ox, oy + 8 * k, 16 * k, 1, frame.lightened(0.1))
	for i in t:
		for g in range(0, t, 16 * k):
			for w in e:
				var c := frame.lightened(0.18) if w == 0 else frame
				Hd._p(img, g + w, i, c)
				Hd._p(img, i, g + w, c)
			Hd._dim(img, g + e, i, -0.3)
			Hd._dim(img, i, g + e, -0.3)
	# Shadows the braces throw on the glass, below them.
	var bw := 2 * k
	for y in t:
		for x in t:
			var d1 := posmod(x - y, t)
			var d2 := posmod(x + y + k, t)
			if d1 >= t - k:
				Hd._dim(img, x, y, -0.35)
			if d2 >= bw and d2 < bw + k:
				Hd._dim(img, x, y, -0.35)
	# The braces: lit along their upper edge, shadowed below, bolted plates where they cross.
	for y in t:
		for x in t:
			var d1 := posmod(x - y, t)
			var d2 := posmod(x + y + k, t)
			if d2 < bw:
				var c := steel.darkened(0.2)
				if d2 < 2:
					c = steel.lightened(0.3)
				elif d2 >= bw - 2:
					c = steel.darkened(0.6)
				img.set_pixel(x, y, Hd._shade(c, rng.randf_range(-0.03, 0.03)))
			elif d1 < bw:
				var c := steel
				if d1 >= bw - 2:
					c = steel.lightened(0.3)
				elif d1 < 2:
					c = steel.darkened(0.55)
				img.set_pixel(x, y, Hd._shade(c, rng.randf_range(-0.03, 0.03)))
	for node in [Vector2i(t / 2, t / 2), Vector2i(0, 0)]:
		var n: Vector2i = node
		Hd._slab(img, n.x - 3 * k, n.y - 3 * k, 6 * k, 6 * k, steel.darkened(0.1), e)
		for b in [Vector2i(-2, -2), Vector2i(1, -2), Vector2i(-2, 1), Vector2i(1, 1)]:
			var bb: Vector2i = b
			Hd._rect(img, n.x + bb.x * k + k / 4, n.y + bb.y * k + k / 4, e, e, steel.lightened(0.35))
			Hd._p(img, n.x + bb.x * k + k / 4 + e, n.y + bb.y * k + k / 4 + e, steel.darkened(0.6))
	# The beam along the top: flange lit, web, rivets, a shadow under it.
	Hd._rect(img, 0, 0, t, 3 * k, steel.darkened(0.15))
	Hd._rect(img, 0, 0, t, e, steel.lightened(0.2))
	Hd._rect(img, 0, e, t, 1, steel.lightened(0.35))
	Hd._rect(img, 0, 3 * k - e, t, e, steel.darkened(0.45))
	for x in range(k, t, 2 * k):
		Hd._rect(img, x, k + e, 2, 2, steel.lightened(0.3))
		Hd._p(img, x + 1, k + e + 1, steel.darkened(0.5))
	for x in t:
		for s in k:
			Hd._dim(img, x, 3 * k + s, -0.4 * (1.0 - float(s) / float(k)))
	for n in 18:
		Hd._run(img, rng, rng.randi() % t, 3 * k + k, rng.randi_range(k, 5 * k), 1, -0.2)
	return Hd._finish(img)


## A wall of advertising screens: eight panels of glowing pictures with no words, in bezels on a steel frame.
static func screens() -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("screens")
	var img := _img(t)
	var frame := Color(0.035, 0.035, 0.045)
	# The frame behind: dark steel with horizontal members, cables, brackets.
	for y in t:
		for x in t:
			var c := frame.lightened(rng.randf_range(0.0, 0.04))
			if y % (16 * k) < k:
				c = Color(0.07, 0.07, 0.085) if y % (16 * k) > 0 else Color(0.12, 0.12, 0.14)
			img.set_pixel(x, y, c)
	for x in [31 * k, 63 * k]:
		Hd._rect(img, x, 0, 1, t, Color(0.02, 0.02, 0.03))
		Hd._rect(img, x - 2, 0, 1, t, Color(0.09, 0.09, 0.1))
	for py in 4:
		for px in 2:
			var ox := (px * 32 + 2) * k
			var oy := (py * 16 + 2) * k
			var w := 28 * k
			var h := 12 * k
			# Bezel round the panel.
			Hd._rect(img, ox - e, oy - e, w + 2 * e, h + 2 * e, Color(0.09, 0.09, 0.11))
			Hd._rect(img, ox - e, oy - e, w + 2 * e, 1, Color(0.2, 0.2, 0.23))
			Hd._rect(img, ox - e, oy + h + e - 1, w + 2 * e, 1, Color(0.02, 0.02, 0.03))
			var hue := rng.randf()
			var hue2 := fposmod(hue + rng.randf_range(0.35, 0.55), 1.0)
			var kind := rng.randi() % 4
			var cx := rng.randf_range(0.2, 0.35) * w
			var r := rng.randf_range(0.25, 0.4) * h
			var phase := rng.randf() * TAU
			var bars: Array[int] = []
			for i in 4:
				bars.append(rng.randi_range(5, 14) * k)
			for y in h:
				var v := float(y) / float(h)
				for x in w:
					var u := float(x) / float(w)
					var c := Color.from_hsv(hue, 0.75, 0.32 + 0.24 * (1.0 - v) + 0.1 * sin(u * 5.0 + phase))
					match kind:
						0:   # an emblem and lines of "text" (bars, no letters)
							var d := Vector2(x - cx, y - h / 2.0).length()
							if d < r and d > r * 0.62:
								c = Color.from_hsv(hue2, 0.55, 0.88)
							elif d <= r * 0.62:
								c = Color.from_hsv(hue, 0.4, 0.85 - 0.3 * d / r)
							var row := (y - 2 * k) / (2 * k)
							if x > int(cx + r + 2 * k) and row >= 0 and row < 4 and (y - 2 * k) % (2 * k) < k and x < int(cx + r + 2 * k) + bars[row] + 6 * k:
								c = Color.from_hsv(hue2, 0.25, 0.92) if (x / k) % 5 != 4 else c
						1:   # a big chevron across a split field
							var s := absf(u - 0.5) * 2.0
							if absf(v - (0.25 + s * 0.6)) < 0.12:
								c = Color.from_hsv(hue2, 0.65, 0.85)
							elif u > 0.5:
								c = c.darkened(0.25)
						2:   # waves of colour
							var wv := sin(u * 14.0 + phase + sin(v * 6.0) * 1.5)
							c = Color.from_hsv(hue if wv > 0.0 else hue2, 0.7, 0.5 + 0.35 * absf(wv))
						3:   # a grid of tiles, one picked out
							var tx := (x / (7 * k))
							var ty := (y / (6 * k))
							var lx := x % (7 * k)
							var ly := y % (6 * k)
							c = Color.from_hsv(fposmod(hue + 0.06 * float(tx + ty), 1.0), 0.65, 0.45 + 0.4 * (1.0 - float(ly) / float(6 * k)))
							if lx < e or ly < e:
								c = Color(0.05, 0.05, 0.07)
							elif tx == 1 and ty == 0:
								c = Color.from_hsv(hue2, 0.5, 0.95)
					if y % 2 == 1:
						c = c.darkened(0.16)                   # the LED rows
					if x % 3 == 2:
						c = c.darkened(0.06)
					if x < e or y < e:
						c = c.darkened(0.35)                   # the bezel's shadow
					img.set_pixel(ox + x, oy + y, Hd._glow(c))
			# A dead row on some panels, and a status lamp on the bezel.
			if rng.randf() < 0.3:
				var dy := oy + rng.randi_range(1, h - 2)
				Hd._rect(img, ox + rng.randi_range(0, w / 2), dy, rng.randi_range(w / 4, w / 2), 1, Hd._glow(Color(0.05, 0.05, 0.07)))
			Hd._rect(img, ox + w - k, oy + h + e - 2, 2, 1, Hd._glow(Color(0.2, 1.0, 0.4)))
	return Hd._finish(img)


## Stone piers with recessed window columns, stepped caps and chevron spandrels; 4 bays of 16 u, 2 floors.
static func deco(stone: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("deco" + str(stone))
	var img := _img(t)
	# Ashlar: courses 4 u high, blocks 8 u long and staggered, each its own tone; soot in the hollows.
	var soot := _smooth(rng, 5, t)
	var joint := stone.darkened(0.3)
	for y in t:
		var course := y / (4 * k)
		var shift := 4 * k if course % 2 == 1 else 0
		var by := y % (4 * k)
		var y3 := ((y * 3) % t) * t
		for x in t:
			var bx := (x + shift) % (8 * k)
			if by == 0 or bx == 0:
				img.set_pixel(x, y, joint)
				continue
			var n := soot[y * t + x]
			var f := float(hash(Vector2i((x + shift) / (8 * k), course)) % 100) / 100.0 * 0.08 - 0.04
			f += (n - 0.5) * 0.16 + (soot[y3 + (x * 3) % t] - 0.5) * 0.08 + rng.randf_range(-0.025, 0.025)
			if n > 0.62:
				f -= (n - 0.62) * 0.8
			if by == 1 or bx == 1:
				f += 0.08
			img.set_pixel(x, y, Hd._shade(stone, f))
	_specks(img, rng, t * 10, 0.1)
	var lit_w := _lit_set(rng, 8, 0.2)
	for bay in 4:
		var ox := (bay * 16 + 4) * k
		for floor_i in 2:
			var oy := (floor_i * 32 + 8) * k
			# The recess the window sits in, then the window: bronze frame, centre mullion, a transom.
			Hd._rect(img, ox - k, oy - k, 10 * k, 20 * k, stone.darkened(0.42))
			Hd._dim_rect(img, ox - k, oy - k, 10 * k, e, -0.3)
			Hd._window(img, rng, ox, oy, 8 * k, 18 * k, k, Color(0.25, 0.19, 0.12), lit, lit_w[bay * 2 + floor_i], 1, 2)
			Hd._rect(img, ox + 4 * k - e / 2, oy, e, 18 * k, Color(0.2, 0.15, 0.1))
			# Lintel and the stepped cap over it.
			Hd._slab(img, ox - k, oy - 2 * k, 10 * k, 2 * k, stone.lightened(0.16), e)
			Hd._slab(img, ox + k, oy - 4 * k, 6 * k, 2 * k, stone.lightened(0.1), e)
			Hd._slab(img, ox + 2 * k + e, oy - 5 * k, 3 * k, k, stone.lightened(0.06), 1)
			# Sill and the chevron panel under it.
			Hd._slab(img, ox - k, oy + 18 * k, 10 * k, k, stone.lightened(0.05), 1)
			Hd._dim_rect(img, ox - k, oy + 19 * k, 10 * k, e, -0.35)
			var py := oy + 20 * k
			for yy in 3 * k:
				for xx in 8 * k:
					var a := posmod(xx - 4 * k, 8 * k)
					var dist := absi(absi(xx - 4 * k) - (3 * k - yy))
					if dist < e:
						Hd._p(img, ox + xx, py + yy + e, stone.lightened(0.14))
					elif dist < e + 2 and absi(xx - 4 * k) > (3 * k - yy):
						Hd._dim(img, ox + xx, py + yy + e, -0.25)
			_runs(img, rng, ox - k, oy + 19 * k + e, 10 * k, 4, k, -0.18)
			Hd._dim_rect(img, ox - k, oy + 18 * k - e, 1, e, -0.3)
	# Piers: fluted, a lit edge and a dark one, at every 16 u.
	for y in t:
		for x0 in range(0, t, 16 * k):
			Hd._p(img, x0, y, stone.lightened(0.2))
			Hd._p(img, x0 + 1, y, stone.lightened(0.1))
			for f in 3:
				Hd._dim(img, x0 + k + f * e + 1, y, -0.12)
			Hd._p(img, x0 + 2 * k, y, stone.darkened(0.25))
	# Floor string courses.
	for y0 in [0, 32 * k]:
		Hd._rect(img, 0, y0, t, e, stone.lightened(0.22))
		Hd._rect(img, 0, y0 + e, t, 1, stone.darkened(0.4))
		for x in t:
			for s in e:
				Hd._dim(img, x, y0 + e + 1 + s, -0.2)
	return Hd._finish(img)


## Megablock: big precast panels (16 u), slit windows, stains from the joints, a glowing level marker.
static func megablock(panel: Color, accent: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("megablock" + str(panel))
	var img := _img(t)
	_fill(img, rng, panel, 0.2, 0.03, 5, 0.65, 0.5)
	var tones: Array[float] = []
	for i in 16:
		tones.append(rng.randf_range(-0.06, 0.06))
	for y in t:
		for x in t:
			var lx := x % (16 * k)
			var ly := y % (16 * k)
			var c := Hd._shade(img.get_pixel(x, y), tones[(y / (16 * k)) * 4 + x / (16 * k)])
			if rng.randf() < 0.05:
				c = c.lightened(0.12) if rng.randf() < 0.5 else c.darkened(0.15)   # aggregate
			if lx < e or ly < e:
				c = panel.darkened(0.55)                       # the joint and its sealant
			elif lx < e + 1 or ly < e + 1:
				c = c.lightened(0.12)
			elif lx >= 16 * k - 1 or ly >= 16 * k - 1:
				c = c.darkened(0.15)
			img.set_pixel(x, y, c)
	var lit_w := _lit_set(rng, 16, 0.15)
	for py in 4:
		for px in 4:
			var ox := (px * 16 + 4) * k
			var oy := (py * 16 + 6) * k
			for lift in [Vector2i(2, 2), Vector2i(13, 2)]:
				var l: Vector2i = lift
				Hd._rect(img, px * 16 * k + l.x * k, py * 16 * k + l.y * k, e, e, panel.darkened(0.4))
			if (px + py) % 4 == 3:
				var what := rng.randi() % 3
				if what == 0:                                 # an air conditioner
					Hd._slab(img, ox, oy - k, 8 * k, 5 * k, Color(0.48, 0.48, 0.5), e)
					for yy in range(e, 5 * k - e, 2):
						Hd._rect(img, ox + e, oy - k + yy, 4 * k, 1, Color(0.2, 0.2, 0.22))
					_runs(img, rng, ox + k, oy + 4 * k, 6 * k, 2, k, -0.25)
				elif what == 1:                               # a vent grille
					Hd._rect(img, ox + k, oy, 6 * k, 3 * k, panel.darkened(0.5))
					for yy in range(0, 3 * k, 2):
						Hd._rect(img, ox + k, oy + yy, 6 * k, 1, panel.darkened(0.2))
					_runs(img, rng, ox + k, oy + 3 * k, 6 * k, 3, k, -0.2)
				else:                                         # stencilled panel code
					_glyphs(img, rng, ox, oy, 2, e, panel.lightened(0.35))
				continue
			# A slit window, set deep: reveal shaded above, a drip sill, the stain it leaves.
			Hd._rect(img, ox - e, oy - e, 9 * k + 2 * e, 3 * k + 2 * e, panel.darkened(0.5))
			Hd._window(img, rng, ox, oy, 9 * k, 3 * k, k, panel.darkened(0.65), lit, lit_w[py * 4 + px], 2, 0)
			Hd._slab(img, ox - k, oy + 3 * k + e, 9 * k + 2 * k, e + 1, panel.lightened(0.12), 1)
			_runs(img, rng, ox - k, oy + 3 * k + 2 * e + 1, 11 * k, 4, k, -0.2)
	# The level marker: an LED strip in a housing, its light on the panel.
	var ay := 62 * k
	_spill(img, 16 * k, ay + k / 2, 18 * k, 4 * k, accent.darkened(0.2), 0.35)
	Hd._rect(img, 2 * k - 2, ay - 2, 28 * k + 4, k + 4, Color(0.08, 0.08, 0.1))
	for x in range(2 * k, 30 * k):
		for yy in k:
			var c := accent.lightened(0.25) if absi(yy - k / 2) < maxi(1, k / 4) else accent.darkened(0.15)
			if x % (2 * k) == 0:
				c = accent.darkened(0.4)
			img.set_pixel(x, ay + yy, Hd._glow(c))
	_glyphs(img, rng, 32 * k, ay - 5 * e - 1, 2, e, panel.lightened(0.3))
	# Rain stains from the horizontal joints, and grime.
	for row in 4:
		_runs(img, rng, 0, row * 16 * k + e + 1, t, 10, k, -0.14)
	return Hd._finish(img)


## Hotel: dense regular windows (16 u), curtains in most, balconies with glass and rails.
static func hotel(wall: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("hotel" + str(wall))
	var img := _img(t)
	_fill(img, rng, wall, 0.12, 0.02, 5, 0.66, 0.6)
	_specks(img, rng, t * 8, 0.06)
	var lit_w := _lit_set(rng, 16, 0.28)
	for fy in 4:
		# A floor line: a thin band between storeys.
		Hd._rect(img, 0, fy * 16 * k, t, 1, wall.lightened(0.12))
		Hd._rect(img, 0, fy * 16 * k + 1, t, 1, wall.darkened(0.2))
		for fx in 4:
			var ox := (fx * 16 + 3) * k
			var oy := (fy * 16 + 3) * k
			var tone := lit if rng.randf() < 0.75 else Color(0.5, 0.7, 1.0)
			var on: bool = lit_w[fy * 4 + fx]
			Hd._window(img, rng, ox, oy, 10 * k, 8 * k, k, wall.darkened(0.6), tone, on, 1, 0)
			# Curtains: heavy drapes at each side of the room, lit through when on.
			var drawn := rng.randf_range(0.15, 0.4)
			var cc := Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.4), 0.2)
			for yy in 8 * k:
				for xx in 10 * k:
					var side := absf(float(xx) / float(10 * k) - 0.5) * 2.0
					if side > 1.0 - drawn and yy > e:
						var fold := 0.12 * sin(float(xx) * 2.5 / float(e))
						var c := Hd._shade(cc, fold)
						if on:
							c = Hd._glow(tone.lerp(cc, 0.5).darkened(0.35 - fold))
						Hd._p(img, ox + xx, oy + yy, c)
			# Balcony: slab under the window, glass front, a rail, and what stands on it.
			var by := oy + 9 * k
			Hd._slab(img, ox - k, by, 12 * k, e + 1, wall.lightened(0.2), 1)
			Hd._dim_rect(img, ox - k, by + e + 1, 12 * k, e, -0.35)
			for yy in range(k / 2, k + e):
				for xx in range(-k, 11 * k):
					Hd._mix(img, ox + xx, by - yy, Color(0.4, 0.5, 0.55), 0.22)
			Hd._rect(img, ox - k, by - k - e, 12 * k, 1, Color(0.6, 0.6, 0.62))
			for xx in range(-k, 11 * k, 2 * k):
				Hd._rect(img, ox + xx, by - k - e, 1, k + e, Color(0.25, 0.25, 0.28))
			if rng.randf() < 0.3:                          # an air conditioner on the balcony
				Hd._slab(img, ox + 7 * k, by - 2 * k, 3 * k, 2 * k, Color(0.46, 0.46, 0.48), 1)
				for yy in range(e, 2 * k - 1, 2):
					Hd._rect(img, ox + 7 * k + e, by - 2 * k + yy, 2 * k - e, 1, Color(0.22, 0.22, 0.24))
			_runs(img, rng, ox - k, by + e + 1, 12 * k, 3, k, -0.15)
	return Hd._finish(img)


# --- residential and mixed ----------------------------------------------------------

## Brutalist concrete: board-marked, tie holes, a heavy rib each floor, small windows set deep.
static func brutalist(concrete: Color, lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("brutalist" + str(concrete))
	var img := _img(t)
	# One pass: mottle, wood grain from the boards (4 u, each set off along the grain), a lip at each board
	# edge, and green-black damp where the broad noise is high.
	var stain := _smooth(rng, 5, t)
	var moss := Color(0.12, 0.14, 0.11)
	for y in t:
		var off := hash(y / (4 * k)) % t
		var by := y % (4 * k)
		var y3 := ((y * 3) % t) * t
		var gy := ((by * 7 + off) % t) * t
		for x in t:
			var n := stain[y * t + x]
			var f := (n - 0.5) * 0.24 + (stain[y3 + (x * 3) % t] - 0.5) * 0.12 + rng.randf_range(-0.03, 0.03)
			f += (stain[gy + (x + off) % t] - 0.5) * 0.1
			if by == 0:
				f -= 0.16
			elif by == 1:
				f += 0.06
			var c := Hd._shade(concrete, f)
			if n > 0.65:
				c = c.lerp(moss, (n - 0.65) * 0.9)
			img.set_pixel(x, y, c)
	for y in range(2 * k, t, 8 * k):
		for x in range(4 * k, t, 16 * k):
			Hd._rect(img, x, y, e, e, concrete.darkened(0.5))      # tie holes
			Hd._p(img, x + e, y + e, concrete.lightened(0.1))
	_specks(img, rng, t * 12, 0.1)
	var lit_w := _lit_set(rng, 8, 0.18)
	for floor_i in 2:
		var oy := floor_i * 32 * k
		# The rib: a chamfered projecting band, lit on top, a drip groove, a heavy shadow.
		for y in range(oy, oy + 6 * k):
			for x in t:
				var v := float(y - oy) / float(6 * k)
				var c := Hd._shade(concrete.lightened(0.14 - 0.12 * v), rng.randf_range(-0.03, 0.03) + (stain[y * t + x] - 0.5) * 0.15)
				if y - oy < 1:
					c = concrete.lightened(0.3)
				elif y - oy < e:
					c = concrete.lightened(0.2)
				img.set_pixel(x, y, c)
		Hd._rect(img, 0, oy + 5 * k, t, 1, concrete.darkened(0.4))      # drip groove
		Hd._rect(img, 0, oy + 6 * k, t, k, concrete.darkened(0.55))
		for x in t:
			for s in k:
				Hd._dim(img, x, oy + 7 * k + s, -0.3 * (1.0 - float(s) / float(k)))
		_runs(img, rng, 0, oy + 7 * k, t, 22, k, -0.22)
		for bay in 4:
			var ox := (bay * 16 + 4) * k
			# The deep reveal: darker toward the top and left where the concrete overhangs.
			for yy in 12 * k:
				for xx in 10 * k:
					var dt := minf(float(yy) / float(3 * k), 1.0)
					var dl := minf(float(xx) / float(2 * k), 1.0)
					Hd._p(img, ox - k + xx, oy + 12 * k + yy, concrete.darkened(0.62 - 0.2 * dt * dl))
			Hd._rect(img, ox - k, oy + 12 * k, 10 * k, 1, concrete.darkened(0.8))
			Hd._window(img, rng, ox, oy + 14 * k, 8 * k, 9 * k, k, Color(0.12, 0.12, 0.13), lit, lit_w[floor_i * 4 + bay], 1, 0)
			Hd._rect(img, ox - k, oy + 24 * k, 10 * k, e, concrete.lightened(0.1))
			for n in 4:
				var rx := ox - k + rng.randi_range(0, 9 * k)
				Hd._run(img, rng, rx, oy + 24 * k + e, rng.randi_range(4, 8) * k, rng.randi_range(1, e + 1), -0.3)
	# Spalls: small chips with dark edges.
	for n in 6:
		var sx := rng.randi() % t
		var sy := rng.randi() % t
		var r := rng.randi_range(k / 2, k + e)
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				var d := xx * xx + yy * yy
				if d <= r * r:
					Hd._dim(img, sx + xx, sy + yy, -0.18 if d > (r - 1) * (r - 1) else 0.04)
	return Hd._finish(img)


## Mismatched panels, corrugated sheet and tarpaulin: a building patched for decades (4 x 4 of 16 u).
static func patchwork(lit: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("patchwork" + str(lit))
	var img := _img(t)
	var rust := _smooth(rng, 6, t)
	var bases := [Color(0.28, 0.26, 0.24), Color(0.22, 0.28, 0.30), Color(0.34, 0.22, 0.16), Color(0.18, 0.2, 0.24)]
	var s := 16 * k
	for py in 4:
		for px in 4:
			var kind := rng.randi() % 4
			var c0: Color = bases[kind].lerp(Color.from_hsv(rng.randf(), 0.3, 0.3), 0.15)
			var ox := px * s
			var oy := py * s
			var peel := rng.randf_range(0.55, 0.75)
			for y in s:
				for x in s:
					var i := posmod(oy + y, t) * t + posmod(ox + x, t)
					var c := Hd._shade(c0, rng.randf_range(-0.03, 0.03) + (rust[i] - 0.5) * 0.12)
					match kind:
						0:   # corrugated: a rib every 2 u
							var r := x % (2 * k)
							c = c.lightened(0.14) if r < 2 else (c.darkened(0.3) if r >= k and r < k + e else c)
						1:   # painted sheet, peeling to grey under it
							if rust[i] > peel:
								c = Color(0.3, 0.3, 0.3).lerp(c, 0.3)
								if rust[i] < peel + 0.015:
									c = c0.lightened(0.2)
						2:   # rusted plate, rivets in a row
							c = c.lerp(Color(0.42, 0.2, 0.09), clampf((rust[i] - 0.4) * 1.5, 0.0, 0.6))
						3:   # dented sheet: soft light and shade
							c = Hd._shade(c, sin(float(x) * 0.15 + float(y) * 0.08) * 0.05)
					img.set_pixel(ox + x, oy + y, c)
			# Lapped edge: the panel sits over the one to its left and above, with screws.
			Hd._rect(img, ox, oy, s, e, c0.darkened(0.6))
			Hd._rect(img, ox, oy, e, s, c0.darkened(0.6))
			Hd._rect(img, ox + e, oy + e, s - e, 1, c0.lightened(0.25))
			Hd._rect(img, ox + e, oy + e, 1, s - e, c0.lightened(0.15))
			for q in range(k, s, 3 * k):
				for corner in [Vector2i(q, k), Vector2i(k, q), Vector2i(q, s - k)]:
					var cc: Vector2i = corner
					Hd._rect(img, ox + cc.x, oy + cc.y, 2, 2, Color(0.5, 0.48, 0.44))
					if rng.randf() < 0.4:
						Hd._run(img, rng, ox + cc.x, oy + cc.y + 2, rng.randi_range(k, 4 * k), 1, -0.15)
			if rng.randf() < 0.3:
				# A window let in: a timber frame, sometimes taped.
				var wx := ox + 4 * k
				var wy := oy + 4 * k
				Hd._window(img, rng, wx, wy, 8 * k, 7 * k, k, Color(0.22, 0.17, 0.12), lit, rng.randf() < 0.5, 1, 0)
				if rng.randf() < 0.35:
					for i in 8 * k:
						var y1 := wy + i * 7 / 8
						Hd._rect(img, wx + i, y1, 1, e, Color(0.6, 0.58, 0.45))
						Hd._rect(img, wx + 8 * k - 1 - i, y1, 1, e, Color(0.6, 0.58, 0.45))
			elif rng.randf() < 0.25:
				# Tarpaulin: folds, tied at the corners.
				var tc := Color.from_hsv(rng.randf(), 0.5, 0.45)
				var tx := ox + 2 * k
				var ty := oy + 3 * k
				var phase := rng.randf() * TAU
				for y in 10 * k:
					for x in 12 * k:
						var fold := 0.14 * sin(float(x) * 0.45 / float(e) + phase + sin(float(y) * 0.2) * 1.5)
						Hd._p(img, tx + x, ty + y, Hd._shade(tc, fold - 0.15 * float(y) / float(10 * k)))
				for corner in [Vector2i(0, 0), Vector2i(12 * k - 2, 0), Vector2i(0, 10 * k - 2), Vector2i(12 * k - 2, 10 * k - 2)]:
					var cc: Vector2i = corner
					Hd._rect(img, tx + cc.x, ty + cc.y, 2, 2, Color(0.75, 0.75, 0.7))
					Hd._rect(img, tx + cc.x - k, ty + cc.y, k, 1, Color(0.55, 0.52, 0.45))
	# A cable or two slung across, and grime.
	for n in 2:
		var y0 := rng.randi() % t
		var amp := rng.randf_range(0.5, 1.5) * k
		for x in t:
			Hd._p(img, x, y0 + int(sin(float(x) / float(t) * TAU * (n + 1)) * amp), Color(0.04, 0.04, 0.05))
	for n in 30:
		Hd._run(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(2, 8) * k, rng.randi_range(1, e), -0.18)
	return Hd._finish(img)


# --- waterfront and industry ----------------------------------------------------------

## Corrugated shed wall: a trapezoid rib every 4 u, laps and screw rows, rust, a hazard band, wired glass.
static func industrial(sheet: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("industrial" + str(sheet))
	var img := _img(t)
	var rust := _smooth(rng, 6, t)
	var p := 4 * k
	var profile: Array[float] = []
	for x in p:
		var r := float(x) / float(p)
		var f := 0.0
		if r < 0.12:
			f = 0.18           # the crest, catching the light
		elif r < 0.25:
			f = 0.06
		elif r < 0.55:
			f = -0.02
		elif r < 0.7:
			f = -0.32          # the slope into the trough, in shade
		else:
			f = -0.12
		profile.append(f)
	for y in t:
		var y3 := ((y * 3) % t) * t
		for x in t:
			var i := y * t + x
			var c := Hd._shade(sheet, profile[x % p] + rng.randf_range(-0.025, 0.025) + (rust[y3 + (x * 3) % t] - 0.5) * 0.08)
			var r := rust[i] * 0.6 + rust[y3 + (x * 3) % t] * 0.25 + rust[((y * 7) % t) * t + (x * 7) % t] * 0.15
			if r > 0.62:
				var a := minf(0.75, (r - 0.62) * 4.0)
				if a > 0.35 or rng.randf() < a * 2.5:          # ragged, speckled edges; the ribs still show through
					var rc := Color(0.36, 0.19, 0.09).lerp(Color(0.48, 0.25, 0.1), rng.randf() * 0.5)
					c = c.lerp(Hd._shade(rc, profile[x % p] * 0.8), a)
					if a > 0.5 and rng.randf() < 0.08:
						c = c.darkened(0.3)
			img.set_pixel(x, y, c)
	# Sheet laps at 24 u and screw rows at the purlins.
	for ly in [24 * k]:
		Hd._rect(img, 0, ly, t, 1, sheet.lightened(0.25))
		for x in t:
			Hd._dim(img, x, ly + 1, -0.35)
	for y0 in [6 * k, 24 * k + 2 * k, 40 * k]:
		for x in range(k, t, p):
			Hd._rect(img, x, y0, 2, 2, Color(0.55, 0.55, 0.58))
			if rng.randf() < 0.5:
				Hd._run(img, rng, x, y0 + 2, rng.randi_range(2, 8) * k, 1, -0.22)
	# The hazard band: worn paint, chipped back to the metal.
	for x in t:
		for y in range(56 * k, 62 * k):
			var c := Color(0.75, 0.6, 0.05) if posmod(x + y, 8 * k) < 4 * k else Color(0.06, 0.06, 0.07)
			c = Hd._shade(c, profile[x % p] * 0.6 + rng.randf_range(-0.04, 0.04))
			if rust[y * t + x] > 0.6 and rng.randf() < 0.5:
				c = Hd._g(img, x, y)
			img.set_pixel(x, y, c)
	Hd._rect(img, 0, 56 * k, t, 1, Color(0.04, 0.04, 0.05))
	Hd._rect(img, 0, 62 * k - 1, t, 1, Color(0.04, 0.04, 0.05))
	# Wired-glass windows with glazing bars every 4 u.
	for bay in 2:
		var ox := (bay * 32 + 8) * k
		var oy := 8 * k
		var on := rng.randf() < 0.25
		Hd._rect(img, ox - e, oy - e, 16 * k + 2 * e, 8 * k + 2 * e, Color(0.12, 0.13, 0.14))
		for yy in 8 * k:
			for xx in 16 * k:
				var v := float(yy) / float(8 * k)
				var c: Color
				if on:
					c = Hd._glow(Color(0.9, 0.95, 1.0).darkened(0.3 + 0.25 * v + rng.randf_range(-0.02, 0.02)))
				else:
					c = Color(0.1, 0.12, 0.13).lightened(0.08 * (1.0 - v) + (0.05 if absi(xx - yy * 2 - 4 * k) < k else 0.0))
				if posmod(xx + yy, k) == 0 or posmod(xx - yy, k) == 0:
					c = c.darkened(0.3)                         # the wire mesh
				if xx % (4 * k) < e:
					c = Color(0.03, 0.03, 0.04) if xx % (4 * k) > 0 else Color(0.2, 0.2, 0.22)
				if yy < e:
					c = c.darkened(0.4)
				img.set_pixel(ox + xx, oy + yy, c)
		Hd._slab(img, ox - k, oy + 8 * k + e, 18 * k, e + 1, sheet.lightened(0.1), 1)
		_runs(img, rng, ox - k, oy + 8 * k + 2 * e + 1, 18 * k, 4, k, -0.25)
	for n in 24:
		Hd._run(img, rng, rng.randi() % t, rng.randi() % t, rng.randi_range(4, 12) * k, rng.randi_range(1, e), -0.2)
	return Hd._finish(img)


## Server hall: blank ribbed panels (32 u), louvres, status LEDs, a cable tray.
static func datacentre(panel: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("datacentre" + str(panel))
	var img := _img(t)
	_fill(img, rng, panel, 0.1, 0.015)
	for y in t:
		for x in t:
			var lx := x % (32 * k)
			var ly := y % (32 * k)
			if lx < e or ly < e:
				Hd._dim(img, x, y, -0.5)
			elif lx < e + 1 or ly < e + 1:
				Hd._dim(img, x, y, 0.12)
			elif y % (4 * k) == 0:
				Hd._dim(img, x, y, -0.14)                          # the ribs
			elif y % (4 * k) == 1:
				Hd._dim(img, x, y, 0.07)
	_specks(img, rng, t * 6, 0.05)
	for bay in 2:
		for floor_i in 2:
			var ox := (bay * 32 + 4) * k
			var oy := (floor_i * 32 + 6) * k
			# The louvre: a frame, blades lit on top and dark under, mesh showing between.
			Hd._slab(img, ox - e, oy - e, 14 * k + 2 * e, 10 * k + 2 * e, panel.darkened(0.2), 1)
			for yy in 10 * k:
				var b := yy % (2 * k)
				for xx in 14 * k:
					var c: Color
					if b < 1:
						c = panel.lightened(0.25)
					elif b < k:
						c = panel.lightened(0.05 - 0.2 * float(b) / float(k))
					elif b < k + e:
						c = panel.darkened(0.7)
					else:
						c = Color(0.03, 0.03, 0.04) if (xx + yy) % 2 == 0 else Color(0.08, 0.08, 0.1)
					img.set_pixel(ox + xx, oy + yy, c)
			_runs(img, rng, ox, oy + 10 * k + e, 14 * k, 3, k, -0.15)
			# The LED panel: a small housing with two rows of four.
			var lx := ox + 15 * k
			var ly := oy + 19 * k
			Hd._slab(img, lx, ly, 12 * k, 6 * k + e, panel.darkened(0.45), 1)
			for i in 8:
				var led: Color = [Color(0.2, 1.0, 0.4), Color(0.2, 1.0, 0.4), Color(1.0, 0.7, 0.1), Color(1.0, 0.15, 0.1)][rng.randi() % 4]
				var cx := ox + (16 + (i % 4) * 3) * k
				var cy := oy + (20 + (i / 4) * 3) * k
				if rng.randf() < 0.8:
					_spill(img, cx + e / 2, cy + e / 2, k + e, k + e, led, 0.4)
					Hd._rect(img, cx, cy, e, e, Hd._glow(led))
					Hd._p(img, cx, cy, Hd._glow(led.lightened(0.5)))
				else:
					Hd._rect(img, cx, cy, e, e, Color(0.08, 0.08, 0.08))
			_glyphs(img, rng, lx + k, ly - 3 * e, 3, maxi(1, e / 2), panel.lightened(0.3))
	# A cable tray along each floor, with a cable sagging out of it.
	for floor_i in 2:
		var ty := (floor_i * 32 + 28) * k
		Hd._rect(img, 0, ty, t, k, Color(0.3, 0.31, 0.33))
		Hd._rect(img, 0, ty, t, 1, Color(0.5, 0.5, 0.52))
		Hd._rect(img, 0, ty + k - 1, t, 1, Color(0.1, 0.1, 0.12))
		for x in t:
			Hd._dim(img, x, ty + k, -0.35)
			Hd._dim(img, x, ty + k + 1, -0.2)
		for x in range(0, t, 8 * k):
			Hd._rect(img, x, ty - k, e, 2 * k, Color(0.14, 0.14, 0.16))
	return Hd._finish(img)


## Storage block: block wall, two steel roller doors (22 u), stencilled bay numbers, warning lamps.
static func warehouse(wall: Color, door: Color) -> ImageTexture:
	var t := Hd.size()
	var k := t / 64
	var e := maxi(1, k / 2)
	var rng := Hd._rng("warehouse" + str(door))
	var img := _img(t)
	var damp := _fill(img, rng, wall, 0.22, 0.03, 5, 0.68, 0.7)
	# Concrete blocks, 8 u by 4 u, stack-bonded halfway.
	for y in t:
		var course := y / (4 * k)
		for x in t:
			var bx := (x + (4 * k if course % 2 == 1 else 0)) % (8 * k)
			var by := y % (4 * k)
			if by < 1 or bx < 1:
				Hd._dim(img, x, y, -0.25)
			elif by == 1 or bx == 1:
				Hd._dim(img, x, y, 0.06)
	_specks(img, rng, t * 14, 0.08)
	for bay in 2:
		var ox := (bay * 32 + 5) * k
		# The door: slats 3 u with a lit upper lip, a bottom rail, guide rails, rust at the foot.
		for y in range(26 * k, t):
			var sl := (y - 26 * k) % (3 * k)
			for x in 22 * k:
				var c := Hd._shade(door, rng.randf_range(-0.025, 0.025) + 0.04 * sin(float(x) * 0.05 + float(y / (3 * k))))
				if sl == 0:
					c = c.darkened(0.45)
				elif sl == 1:
					c = c.lightened(0.18)
				elif sl > 3 * k - e:
					c = c.darkened(0.18)
				var foot := float(y - (t - 6 * k)) / float(6 * k)
				if foot > 0.0 and damp[y * t + ox + x] + foot * 0.4 > 0.75:
					c = c.lerp(Color(0.36, 0.2, 0.1), 0.5)
				img.set_pixel(ox + x, y, c)
		Hd._rect(img, ox - k, 26 * k, k, t - 26 * k, Color(0.18, 0.18, 0.2))
		Hd._rect(img, ox + 22 * k, 26 * k, k, t - 26 * k, Color(0.14, 0.14, 0.16))
		Hd._rect(img, ox - k, 26 * k, 1, t - 26 * k, Color(0.3, 0.3, 0.33))
		Hd._slab(img, ox, t - 2 * k, 22 * k, k, door.darkened(0.3), 1)
		Hd._rect(img, ox + 10 * k, t - 4 * k, 2 * k, e, Color(0.1, 0.1, 0.12))   # handle
		if rng.randf() < 0.6:                                          # a dent
			var dx := ox + rng.randi_range(2, 18) * k
			var dy := rng.randi_range(36, 56) * k
			_spill(img, dx, dy, 2 * k, k, Color(0.0, 0.0, 0.0), 0.35)
		# The header over the door, with its shadow on the top slats.
		Hd._slab(img, ox - k, 24 * k, 24 * k, 2 * k, wall.lightened(0.2), e)
		Hd._dim_rect(img, ox, 26 * k, 22 * k, e, -0.35)
		# The bay number: stencilled digits on a painted ground.
		var sx := ox + 4 * k
		Hd._rect(img, sx - k, 11 * k, 15 * k, 8 * k, Color(0.75, 0.68, 0.2).lerp(wall, 0.75))
		for g in 3:
			if rng.randf() < 0.7:
				_digit(img, rng.randi() % 10, sx + g * 5 * k, 12 * k, 3 * k, 6 * k, maxi(1, k * 3 / 4), Color(0.8, 0.75, 0.2))
		_runs(img, rng, sx - k, 19 * k, 15 * k, 3, k, -0.15)
		# The warning lamp: a caged red light and its glow.
		var lx := ox + 11 * k
		_spill(img, lx + e / 2, 21 * k + e / 2, 3 * k, 2 * k, Color(1.0, 0.25, 0.15), 0.4)
		Hd._rect(img, lx - e, 21 * k - e, 2 * e + e, 2 * e + e, Color(0.1, 0.1, 0.1))
		Hd._rect(img, lx, 21 * k, e + 1, e + 1, Hd._glow(Color(1.0, 0.25, 0.15)))
		Hd._p(img, lx, 21 * k, Hd._glow(Color(1.0, 0.6, 0.45)))
	# The parapet at the top, with its drip line.
	_ledge(img, 0, 2 * k, wall.lightened(0.1), k)
	for n in 26:
		Hd._run(img, rng, rng.randi() % t, 3 * k, rng.randi_range(3, 12) * k, rng.randi_range(1, e), -0.18)
	return Hd._finish(img)


## A stencil digit in seven segments, with the gaps a stencil leaves.
static func _digit(img: Image, d: int, x: int, y: int, w: int, h: int, s: int, c: Color) -> void:
	var segs: int = [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f][d]
	var mid := h / 2
	var rects := [
		Rect2i(x + s, y, w - 2 * s, s), Rect2i(x + w - s, y + s, s, mid - s - 1), Rect2i(x + w - s, y + mid + 1, s, h - mid - s - 1),
		Rect2i(x + s, y + h - s, w - 2 * s, s), Rect2i(x, y + mid + 1, s, h - mid - s - 1), Rect2i(x, y + s, s, mid - s - 1),
		Rect2i(x + s, y + mid - s / 2, w - 2 * s, s)]
	for i in 7:
		if segs & (1 << i):
			var r: Rect2i = rects[i]
			Hd._rect(img, r.position.x, r.position.y, r.size.x, r.size.y, c)
