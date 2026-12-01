extends RefCounted
## The night market site's own textures (story/market.gd): crushed ice, a fish's side, Nell's chalk price board,
## Tally's camera feeds, a card sheet, the ledger's open pages, banded notes, bead strands and a booth rug.
## Each is painted from its own seed (a hash of its name: nothing drawn from anyone else's RNG), at most 256 px, and
## kept in user://texcache/market/ until this script changes. Script is invented (textures_hd.gd `_alphabet`).

const Hd := preload("res://scripts/textures_hd.gd")
const CACHE := "user://texcache/market/"

static var _stamp := ""
static var _mem := {}


static func get_tex(name: String) -> ImageTexture:
	if _mem.has(name):
		return _mem[name]
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/story/market_tex.gd")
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
		match name:
			"ice": img = _ice()
			"fish": img = _fish()
			"board": img = _board()
			"feeds": img = _feeds()
			"cards": img = _cards()
			"ledger": img = _ledger()
			"notes": img = _notes()
			"beads": img = _beads()
			_: img = _rug()
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
		DirAccess.make_dir_recursive_absolute(CACHE)
		ResourceSaver.save(tex, path)
	_mem[name] = tex
	return tex


static func _rng(name: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = absi(("market_" + name).hash())
	return r


static func _h(x: int, y: int, s: int) -> float:
	var n := sin(float(x) * 12.9898 + float(y) * 78.233 + float(s) * 37.719) * 43758.5453
	return n - floorf(n)


## Crushed ice: pale grey-blue chips with dark gaps and bright facets.
static func _ice() -> Image:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.42, 0.47, 0.5))
	var r := _rng("ice")
	for i in 900:
		var x := r.randi() % S
		var y := r.randi() % S
		var wd := r.randi_range(5, 16)
		var ht := r.randi_range(4, 12)
		var v := r.randf_range(0.62, 0.86)
		var c := Color(v * 0.95, v, v * 1.03)
		for k in 3:   # a chip: lit top, body, dark underside, wrapped round the tile
			var rr := Rect2i(x, y + k * ht / 3, wd, maxi(1, ht / 3))
			var cc := c.lightened(0.12) if k == 0 else (c if k == 1 else c.darkened(0.25))
			for yy in range(rr.position.y, rr.end.y):
				for xx in range(rr.position.x, rr.end.x):
					img.set_pixel(posmod(xx, S), posmod(yy, S), cc)
	for i in 1400:   # glints
		img.set_pixel(r.randi() % S, r.randi() % S, Color(0.93, 0.96, 0.98))
	return img


## One side of a fish, head at u = 0: dark blue-grey back, silver flank, white belly, scales, lateral line, eye, gill.
static func _fish() -> Image:
	var W := 256
	var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var t := float(y) / float(H - 1)
		for x in W:
			var u := float(x) / float(W - 1)
			var c: Color
			if t < 0.38:
				c = Color(0.34, 0.4, 0.44).lerp(Color(0.55, 0.6, 0.62), t / 0.38)
			elif t < 0.72:
				c = Color(0.7, 0.73, 0.74).lerp(Color(0.84, 0.85, 0.84), (t - 0.38) / 0.34)
			else:
				c = Color(0.88, 0.87, 0.83)
			# Scales: a diamond net, a little lighter on each scale's top edge.
			var sx := fmod(float(x) + (float(y / 6) * 4.0), 8.0)
			var sy := fmod(float(y), 6.0)
			if sx < 1.0 or sy < 0.8:
				c = c.darkened(0.12)
			elif sy < 2.0:
				c = c.lightened(0.06)
			if t < 0.4 and _h(x / 6, y / 5, 3) > 0.72:
				c = c.darkened(0.2)   # mottling on the back
			if absf(t - 0.42 - 0.04 * sin(u * 6.0)) < 0.012 and u > 0.18:
				c = c.darkened(0.3)   # lateral line
			if u > 0.88:
				c = c.darkened(0.15 + (u - 0.88) * 2.0)   # the tail's root
			c = c.darkened(_h(x, y, 9) * 0.06)
			img.set_pixel(x, y, c)
	# Gill arc and eye.
	for k in 40:
		var a := lerpf(-1.1, 1.1, float(k) / 39.0)
		var px := int(46 + cos(a) * 14.0)
		var py := int(54 + sin(a) * 26.0)
		for dx in 2:
			if px + dx < W and py >= 0 and py < H:
				img.set_pixel(px + dx, py, Color(0.18, 0.18, 0.2))
	for yy in range(-8, 9):
		for xx in range(-8, 9):
			var d := sqrt(float(xx * xx + yy * yy))
			if d <= 8.0:
				var c := Color(0.75, 0.66, 0.4) if d > 4.5 else Color(0.04, 0.04, 0.05)
				if xx == -2 and yy == -2:
					c = Color(0.9, 0.9, 0.9)
				img.set_pixel(22 + xx, 44 + yy, c)
	return img


## Nell's price board: chalk on a dark slate in a timber frame; script, prices, a crude fish.
static func _board() -> Image:
	var W := 256
	var H := 192
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var r := _rng("board")
	for y in H:
		for x in W:
			var smear := _h(x / 9, y / 7, 1) * 0.05
			img.set_pixel(x, y, Color(0.09 + smear, 0.11 + smear, 0.1 + smear))
	img.fill_rect(Rect2i(0, 0, W, 9), Color(0.3, 0.2, 0.12))
	img.fill_rect(Rect2i(0, H - 9, W, 9), Color(0.26, 0.17, 0.1))
	img.fill_rect(Rect2i(0, 0, 9, H), Color(0.3, 0.2, 0.12))
	img.fill_rect(Rect2i(W - 9, 0, 9, H), Color(0.26, 0.17, 0.1))
	var alpha := Hd._alphabet(r, 18)
	var chalk := Color(0.82, 0.83, 0.78)
	Hd._script_line(img, r, alpha, 20, 200, 16, 20, 2.4, chalk)
	var digits := Hd._alphabet(r, 10)
	for row in 5:
		var y := 50 + row * 26
		Hd._script_line(img, r, alpha, 20, 150, y, 12, 1.6, chalk.darkened(0.1))
		for k in 2:
			Hd._glyph_at(img, digits[r.randi() % 10], 196 + k * 12, y, 8, 12, 1.6, Color(0.9, 0.78, 0.45))
	# A crude chalk fish in the corner.
	for k in 30:
		var a := TAU * float(k) / 30.0
		Hd._stroke(img, Vector2(222 + cos(a) * 14, 26 + sin(a) * 6), Vector2(222 + cos(a + 0.2) * 14, 26 + sin(a + 0.2) * 6), 1.5, chalk)
	Hd._stroke(img, Vector2(236, 26), Vector2(246, 19), 1.5, chalk)
	Hd._stroke(img, Vector2(236, 26), Vector2(246, 33), 1.5, chalk)
	Hd._stroke(img, Vector2(246, 19), Vector2(246, 33), 1.5, chalk)
	return img


## Four camera feeds in a 2 x 2 grid, every pixel self-lit (alpha 0): grey-green night images of the lane, stalls
## and a door, scanlines, a timestamp line and a red dot.
static func _feeds() -> Image:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var r := _rng("feeds")
	var digits := Hd._alphabet(r, 10)
	for q in 4:
		var ox := (q % 2) * 128
		var oy := (q / 2) * 128
		var horizon := r.randi_range(48, 70)
		for y in 128:
			for x in 128:
				var v := 0.1 + 0.05 * _h(x, y + q * 300, 4)
				if y > horizon:
					v += 0.06 * float(y - horizon) / 60.0   # the lane's floor catching light
				img.set_pixel(ox + x, oy + y, Color(v * 0.8, v, v * 0.85, 0.0))
		# Stalls as dark blocks with lit fronts, lanterns as dots, a figure or two.
		var n := r.randi_range(3, 6)
		for k in n:
			var bx := r.randi_range(0, 110)
			var bw := r.randi_range(12, 30)
			var bh := r.randi_range(18, 40)
			img.fill_rect(Rect2i(ox + bx, oy + horizon - bh, mini(bw, 128 - bx), bh), Color(0.05, 0.07, 0.06, 0.0))
			img.fill_rect(Rect2i(ox + bx + 2, oy + horizon - bh / 2, maxi(1, mini(bw - 4, 124 - bx)), 4), Color(0.42, 0.5, 0.42, 0.0))
		for k in 8:
			var lx := r.randi_range(4, 124)
			var ly := r.randi_range(10, horizon - 20)
			img.fill_rect(Rect2i(ox + lx, oy + ly, 3, 3), Color(0.62, 0.7, 0.6, 0.0))
		for k in r.randi_range(1, 2):
			var fx := r.randi_range(20, 100)
			img.fill_rect(Rect2i(ox + fx, oy + horizon - 22, 6, 24), Color(0.03, 0.04, 0.035, 0.0))
			img.fill_rect(Rect2i(ox + fx + 1, oy + horizon - 29, 4, 6), Color(0.03, 0.04, 0.035, 0.0))
		for y in range(0, 128, 3):
			for x in 128:
				var c := img.get_pixel(ox + x, oy + y)
				img.set_pixel(ox + x, oy + y, Color(c.r * 0.8, c.g * 0.8, c.b * 0.8, 0.0))
		for k in 6:
			Hd._glyph_at(img, digits[r.randi() % 10], ox + 6 + k * 7, oy + 112, 5, 8, 1.0, Color(0.85, 0.9, 0.82, 0.0))
		img.fill_rect(Rect2i(ox + 116, oy + 6, 5, 5), Color(0.9, 0.15, 0.1, 0.0))
		img.fill_rect(Rect2i(ox, oy, 128, 1), Color(0, 0, 0, 0.0))
		img.fill_rect(Rect2i(ox, oy, 1, 128), Color(0, 0, 0, 0.0))
	return img


## A card sheet, 256 x 128: four faces along the top (invented suits: ring, bar, diamond, fork), four backs below.
static func _cards() -> Image:
	var img := Image.create(256, 128, false, Image.FORMAT_RGBA8)
	var r := _rng("cards")
	var alpha := Hd._alphabet(r, 8)
	for k in 4:
		var ox := k * 64
		img.fill_rect(Rect2i(ox, 0, 64, 64), Color(0.84, 0.82, 0.76))
		img.fill_rect(Rect2i(ox, 0, 64, 2), Color(0.6, 0.58, 0.52))
		img.fill_rect(Rect2i(ox, 0, 2, 64), Color(0.6, 0.58, 0.52))
		var ink := Color(0.62, 0.1, 0.08) if k % 2 == 0 else Color(0.08, 0.08, 0.1)
		Hd._glyph_at(img, alpha[k], ox + 6, 5, 7, 10, 1.6, ink)
		Hd._glyph_at(img, alpha[k + 4], ox + 50, 48, 7, 10, 1.6, ink)
		var c := Vector2(ox + 32, 32)
		match k:
			0:
				for a in 24:
					var t := TAU * float(a) / 24.0
					Hd._stroke(img, c + Vector2(cos(t), sin(t)) * 10.0, c + Vector2(cos(t + 0.27), sin(t + 0.27)) * 10.0, 3.0, ink)
			1:
				img.fill_rect(Rect2i(ox + 22, 28, 20, 8), ink)
			2:
				for a in 12:
					Hd._stroke(img, c + Vector2(0, -12), c + Vector2(-9 + a * 1.5, 0), 1.5, ink)
					Hd._stroke(img, c + Vector2(0, 12), c + Vector2(-9 + a * 1.5, 0), 1.5, ink)
			3:
				Hd._stroke(img, c + Vector2(0, -12), c + Vector2(0, 12), 3.0, ink)
				Hd._stroke(img, c + Vector2(-9, -12), c + Vector2(-9, 0), 2.5, ink)
				Hd._stroke(img, c + Vector2(9, -12), c + Vector2(9, 0), 2.5, ink)
				Hd._stroke(img, c + Vector2(-9, 0), c + Vector2(9, 0), 2.5, ink)
		# The back: oxblood with a fine lattice.
		for y in 64:
			for x in 64:
				var on := ((x + y) % 6 == 0 or (x - y + 64) % 6 == 0) and x > 3 and y > 3 and x < 60 and y < 60
				img.set_pixel(ox + x, 64 + y, Color(0.42, 0.1, 0.09) if on else Color(0.3, 0.06, 0.06))
	return img


## The open ledger: two cream pages, ruled, inked script in rows with figures on the right, a gutter shadow.
static func _ledger() -> Image:
	var W := 256
	var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var r := _rng("ledger")
	for y in H:
		for x in W:
			var g := absf(float(x) - 128.0) / 128.0
			var shade := 0.55 + 0.45 * smoothstep(0.0, 0.15, g)
			var c := Color(0.78, 0.73, 0.6) * shade
			c.a = 1.0
			if y % 10 == 8:
				c = c.darkened(0.12)
			img.set_pixel(x, y, c)
	var alpha := Hd._alphabet(r, 20)
	var ink := Color(0.14, 0.13, 0.2)
	for page in 2:
		var x0 := 8 + page * 132
		for row in 11:
			var y := 2 + row * 10
			Hd._script_line(img, r, alpha, x0, x0 + r.randi_range(60, 84), y, 6, 1.0, ink)
			for k in 3:
				Hd._glyph_at(img, alpha[r.randi() % 20], x0 + 96 + k * 6, y, 4, 6, 1.0, Color(0.42, 0.08, 0.06) if r.randf() < 0.25 else ink)
		if r.randf() < 0.8:   # a line struck through
			var sy := 2 + r.randi_range(0, 10) * 10 + 3
			Hd._stroke(img, Vector2(x0, sy), Vector2(x0 + 80, sy), 1.0, Color(0.42, 0.08, 0.06))
	return img


## Banded notes seen from above: grey-green paper with a border and a portrait oval, a paper band across.
static func _notes() -> Image:
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.48, 0.52, 0.42))
	img.fill_rect(Rect2i(4, 4, 120, 56), Color(0.56, 0.6, 0.5))
	img.fill_rect(Rect2i(8, 8, 112, 48), Color(0.5, 0.55, 0.45))
	for y in range(18, 46):
		for x in range(76, 108):
			var d := Vector2((x - 92) / 16.0, (y - 32) / 14.0).length()
			if d < 1.0:
				img.set_pixel(x, y, Color(0.4, 0.45, 0.36) if d > 0.8 else Color(0.54, 0.58, 0.48))
	img.fill_rect(Rect2i(44, 0, 18, 64), Color(0.72, 0.64, 0.46))
	img.fill_rect(Rect2i(44, 0, 18, 2), Color(0.5, 0.42, 0.3))
	return img


## One bead strand down the middle of a 32 x 256 strip, transparent round it (for a cut-out material).
static func _beads() -> Image:
	var img := Image.create(32, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cols := [Color(0.55, 0.32, 0.12), Color(0.42, 0.12, 0.08), Color(0.62, 0.5, 0.28), Color(0.2, 0.14, 0.1)]
	for y in 256:
		img.set_pixel(15, y, Color(0.15, 0.13, 0.12, 1))
		img.set_pixel(16, y, Color(0.15, 0.13, 0.12, 1))
	var y := 4
	var k := 0
	while y < 250:
		var c: Color = cols[k % cols.size()]
		for yy in range(-6, 7):
			for xx in range(-9, 10):
				var d := Vector2(xx / 9.0, yy / 6.5).length()
				if d < 1.0:
					var cc := c.lightened(0.3) if (xx < -2 and yy < -1) else (c.darkened(0.3) if yy > 3 else c)
					cc.a = 1.0
					img.set_pixel(16 + xx, clampi(y + yy, 0, 255), cc)
		y += 16
		k += 1
	return img


## A worn rug: oxblood field, a dark border with a running pattern, a faded medallion, wear in the middle.
static func _rug() -> Image:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var e := mini(mini(x, S - 1 - x), mini(y, S - 1 - y))
			var c := Color(0.36, 0.1, 0.08)
			if e < 22:
				c = Color(0.12, 0.08, 0.08) if e < 18 else Color(0.6, 0.45, 0.25)
				if e < 18 and e > 4 and ((x + y) / 6) % 3 == 0:
					c = Color(0.42, 0.3, 0.16)
			else:
				var d := Vector2(x - 128, (y - 128) * 1.3).length()
				if absf(d - 60.0) < 4.0 or absf(d - 30.0) < 3.0:
					c = Color(0.52, 0.38, 0.2)
				elif d < 26.0:
					c = Color(0.16, 0.12, 0.14)
			var wear := 1.0 - 0.35 * maxf(0.0, 1.0 - Vector2(x - 128, y - 140).length() / 90.0)
			c = c.lerp(Color(0.3, 0.24, 0.2), 1.0 - wear)
			c = c.darkened(_h(x, y, 5) * 0.1)
			img.set_pixel(x, y, c)
	return img
