extends RefCounted
## Procedural textures. Environment textures are 64x64; `noise` (used for
## characters and plain props) stays 32x32.
## Alpha 0 marks self-lit pixels (see ps1.gdshader).

const S := 64
const SMALL := 32


static func _finish(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func _noisy(rng: RandomNumberGenerator, base: Color, amount: float) -> Color:
	var n := rng.randf_range(-amount, amount)
	return Color(clampf(base.r + n, 0.0, 1.0), clampf(base.g + n, 0.0, 1.0), clampf(base.b + n, 0.0, 1.0), 1.0)


## Lighten (f > 0) or darken (f < 0), keeping alpha.
static func _shade(c: Color, f: float) -> Color:
	return c.darkened(-f) if f < 0.0 else c.lightened(f)


static func _dim(img: Image, x: int, y: int, f: float) -> void:
	var px := posmod(x, S)
	var py := posmod(y, S)
	img.set_pixel(px, py, _shade(img.get_pixel(px, py), f))


## Tileable smooth noise, values 0..1, one float per pixel.
static func _blotch(rng: RandomNumberGenerator, cells: int) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(cells * cells)
	for i in cells * cells:
		grid[i] = rng.randf()
	var out := PackedFloat32Array()
	out.resize(S * S)
	var step := float(S) / float(cells)
	for y in S:
		for x in S:
			var fx := float(x) / step
			var fy := float(y) / step
			var x0 := int(fx) % cells
			var y0 := int(fy) % cells
			var x1 := (x0 + 1) % cells
			var y1 := (y0 + 1) % cells
			var tx := fx - floorf(fx)
			var ty := fy - floorf(fy)
			tx = tx * tx * (3.0 - 2.0 * tx)
			ty = ty * ty * (3.0 - 2.0 * ty)
			var a := lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], tx)
			var b := lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], tx)
			out[y * S + x] = lerpf(a, b, ty)
	return out


static func _crack(img: Image, rng: RandomNumberGenerator, length: int, strength := -0.45) -> void:
	var x := rng.randi() % S
	var y := rng.randi() % S
	var dx := 1 if rng.randf() < 0.5 else -1
	var dy := 1 if rng.randf() < 0.5 else -1
	var steep := rng.randf() < 0.5
	for i in length:
		_dim(img, x, y, strength)
		if steep:
			y += dy
			if rng.randf() < 0.4:
				x += dx
		else:
			x += dx
			if rng.randf() < 0.4:
				y += dy


# --- plain -----------------------------------------------------------------

static func noise(rng: RandomNumberGenerator, base: Color, amount := 0.05) -> ImageTexture:
	var img := Image.create(SMALL, SMALL, false, Image.FORMAT_RGBA8)
	for y in SMALL:
		for x in SMALL:
			img.set_pixel(x, y, _noisy(rng, base, amount))
	return _finish(img)


# --- exterior ----------------------------------------------------------------

## Tower facade: one tile is two storeys by two bays.
static func wall(rng: RandomNumberGenerator, base: Color, lit: Color, lit_chance := 0.35) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 6)
	for y in S:
		for x in S:
			var lx := x % 32
			var ly := y % 32
			var c := _noisy(rng, base, 0.025)
			c = _shade(c, (b[y * S + x] - 0.5) * 0.25)
			c = c.darkened(0.14 * float(ly) / 32.0)  # grime builds toward each floor line
			if ly == 0:
				c = c.lightened(0.14)
			elif ly == 31:
				c = c.darkened(0.45)
			if lx == 0:
				c = c.darkened(0.35)
			elif lx == 1:
				c = c.lightened(0.06)
			img.set_pixel(x, y, c)

	for wy in 2:
		for wx in 2:
			var ox := wx * 32
			var oy := wy * 32
			var is_lit := rng.randf() < lit_chance
			var blinds := rng.randf() < 0.5
			img.fill_rect(Rect2i(ox + 6, oy + 7, 20, 18), base.darkened(0.5))    # frame
			img.fill_rect(Rect2i(ox + 5, oy + 25, 22, 2), base.lightened(0.16))  # sill
			img.fill_rect(Rect2i(ox + 5, oy + 27, 22, 1), base.darkened(0.4))    # sill shadow
			for y in range(8, 24):
				for x in range(7, 25):
					var c: Color
					var mullion := x == 15 or x == 16
					if is_lit:
						c = _noisy(rng, lit, 0.04)
						if blinds and y % 3 == 0:
							c = c.darkened(0.35)
						c = c.darkened(0.18 * float(y - 8) / 16.0)
						if mullion:
							c = lit.darkened(0.6)
						c.a = 0.0
					else:
						c = base.darkened(0.74)
						if (x + y) % 11 < 2:
							c = c.lightened(0.07)  # dull reflection
						if mullion:
							c = base.darkened(0.5)
					img.set_pixel(ox + x, oy + y, c)
			if rng.randf() < 0.3:  # vent box under the sill
				img.fill_rect(Rect2i(ox + 10, oy + 28, 10, 3), base.darkened(0.3))
				for x in range(11, 19, 2):
					img.set_pixel(ox + x, oy + 29, base.darkened(0.65))

	if rng.randf() < 0.7:  # drainpipe
		var px := 2 + 32 * (rng.randi() % 2)
		for y in S:
			img.set_pixel(px, y, base.darkened(0.45))
			img.set_pixel(px + 1, y, base.lightened(0.12))
			if y % 16 == 4:
				img.set_pixel(px - 1, y, base.darkened(0.5))
				img.set_pixel(px + 2, y, base.darkened(0.5))
	for n in 10:  # drip stains
		var x := rng.randi() % S
		var y := rng.randi() % S
		for i in rng.randi_range(4, 10):
			var p := img.get_pixel(x, posmod(y + i, S))
			if p.a > 0.5:
				_dim(img, x, y + i, -0.18)
	return _finish(img)


static func road(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Color(0.20, 0.19, 0.24)
	var wet := Color(0.09, 0.10, 0.17)
	var big := _blotch(rng, 5)
	var fine := _blotch(rng, 12)
	for y in S:
		for x in S:
			var i := y * S + x
			var c := _noisy(rng, base, 0.035)
			c = _shade(c, (big[i] - 0.5) * 0.3 + (fine[i] - 0.5) * 0.18)
			var r := rng.randf()
			if r < 0.03:
				c = c.lightened(0.2)   # aggregate
			elif r < 0.06:
				c = c.darkened(0.3)
			if big[i] > 0.7:           # standing water
				c = c.lerp(wet, minf(1.0, (big[i] - 0.7) * 6.0))
				if (x + y * 2) % 9 == 0:
					c = c.lightened(0.14)
			if x == 0 or y == 0:
				c = c.darkened(0.2)    # expansion joint
			img.set_pixel(x, y, c)
	for n in 6:
		_crack(img, rng, rng.randi_range(18, 40))
	# Drain grate.
	img.fill_rect(Rect2i(5, 5, 18, 12), Color(0.12, 0.12, 0.15))
	for y in range(6, 16):
		for x in range(6, 22):
			img.set_pixel(x, y, Color(0.04, 0.04, 0.06) if x % 3 != 0 else Color(0.27, 0.26, 0.31))
	# Manhole cover.
	var centre := Vector2(44.0, 42.0)
	for y in range(33, 52):
		for x in range(35, 54):
			var d := Vector2(x, y).distance_to(centre)
			if d < 8.5:
				var c := Color(0.17, 0.16, 0.19)
				if d > 7.0:
					c = Color(0.09, 0.09, 0.11)
				elif (x + y) % 4 == 0 or (x - y) % 4 == 0:
					c = Color(0.24, 0.23, 0.27)
				img.set_pixel(x, y, c)
	return _finish(img)


static func paving(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Color(0.36, 0.35, 0.40)
	var stain := _blotch(rng, 5)
	var tones: Array[float] = []
	for i in 16:
		tones.append(rng.randf_range(-0.10, 0.10))
	for y in S:
		for x in S:
			var lx := x % 16
			var ly := y % 16
			var c := _noisy(rng, base, 0.03)
			c = _shade(c, tones[(y / 16) * 4 + x / 16])
			c = _shade(c, (stain[y * S + x] - 0.5) * 0.2)
			if rng.randf() < 0.04:
				c = c.darkened(0.22)
			if lx == 0 or ly == 0:
				c = c.darkened(0.5)      # gap
			elif lx == 1 or ly == 1:
				c = c.lightened(0.12)    # bevel highlight
			elif lx == 15 or ly == 15:
				c = c.darkened(0.16)     # bevel shadow
			img.set_pixel(x, y, c)
	for n in 3:
		_crack(img, rng, rng.randi_range(8, 16), -0.35)
	return _finish(img)


## Blocky pseudo-lettering, white on dark. Tinted and self-lit by the material.
static func sign(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.07, 0.09))
	var white := Color(1, 1, 1)
	img.fill_rect(Rect2i(0, 6, S, 2), white)
	img.fill_rect(Rect2i(0, 56, S, 2), white)
	for g in 4:
		# A 5x7 glyph, mirrored left to right so it reads as a designed character.
		for row in 7:
			for col in 3:
				if rng.randf() < 0.55:
					var y := 17 + row * 4
					img.fill_rect(Rect2i(g * 16 + 3 + col * 2, y, 2, 4), white)
					img.fill_rect(Rect2i(g * 16 + 3 + (4 - col) * 2, y, 2, 4), white)
	return _finish(img)


## Machine or door casing with a glowing stripe and a small screen.
static func panel(rng: RandomNumberGenerator, base: Color, stripe: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 5)
	for y in S:
		for x in S:
			var c := _noisy(rng, base, 0.03)
			c = _shade(c, (b[y * S + x] - 0.5) * 0.16)
			if x < 2 or y < 2:
				c = c.lightened(0.18)
			elif x >= S - 2 or y >= S - 2:
				c = c.darkened(0.45)
			elif x == 2 or y == 2 or x == S - 3 or y == S - 3:
				c = c.darkened(0.25)
			img.set_pixel(x, y, c)
	for corner in [Vector2i(5, 5), Vector2i(57, 5), Vector2i(5, 57), Vector2i(57, 57)]:  # rivets
		img.fill_rect(Rect2i(corner, Vector2i(2, 2)), base.lightened(0.3))
		img.set_pixel(corner.x + 1, corner.y + 1, base.darkened(0.5))
	var glow := stripe
	glow.a = 0.0
	img.fill_rect(Rect2i(7, 9, 50, 8), base.darkened(0.6))
	img.fill_rect(Rect2i(8, 10, 48, 6), glow)
	img.fill_rect(Rect2i(8, 12, 48, 2), glow.lightened(0.35))
	img.fill_rect(Rect2i(19, 23, 26, 18), base.darkened(0.6))
	for y in range(24, 40):
		for x in range(20, 44):
			img.set_pixel(x, y, glow.darkened(0.2 if y % 2 == 0 else 0.45))
	for y in range(47, 57, 3):  # vent slits
		img.fill_rect(Rect2i(12, y, 40, 1), base.darkened(0.6))
		img.fill_rect(Rect2i(12, y + 1, 40, 1), base.lightened(0.1))
	return _finish(img)


# --- interior ----------------------------------------------------------------

static func planks(rng: RandomNumberGenerator, base: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for board in 8:
		var tone := rng.randf_range(-0.12, 0.10)
		var joint := rng.randi() % S
		for ly in 8:
			var y := board * 8 + ly
			for x in S:
				var c := _noisy(rng, base, 0.02)
				c = _shade(c, tone)
				if ly == 0:
					c = c.darkened(0.55)
				elif ly == 1:
					c = c.lightened(0.08)
				if x == joint:
					c = c.darkened(0.5)
				img.set_pixel(x, y, c)
		for n in 5:  # grain streaks
			var gy := board * 8 + rng.randi_range(2, 7)
			var gx := rng.randi() % S
			for i in rng.randi_range(6, 22):
				_dim(img, gx + i, gy, -0.16)
		for off in [-2, 2]:  # nails beside the joint
			_dim(img, joint + off, board * 8 + 3, -0.5)
			_dim(img, joint + off, board * 8 + 6, -0.5)
	return _finish(img)


static func plaster(rng: RandomNumberGenerator, base: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 4)
	var fine := _blotch(rng, 10)
	for y in S:
		for x in S:
			var i := y * S + x
			var c := _noisy(rng, base, 0.02)
			c = _shade(c, (big[i] - 0.5) * 0.22 + (fine[i] - 0.5) * 0.10)
			if rng.randf() < 0.015:
				c = c.darkened(0.2)
			img.set_pixel(x, y, c)
	for n in 3:
		_crack(img, rng, rng.randi_range(10, 26), -0.3)
	return _finish(img)


static func fabric(rng: RandomNumberGenerator, base: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 5)
	for y in S:
		for x in S:
			var c := _noisy(rng, base, 0.02)
			c = _shade(c, 0.05 if (x + y) % 2 == 0 else -0.05)  # weave
			c = _shade(c, (b[y * S + x] - 0.5) * 0.18)           # soft folds
			if y % 16 == 0:
				c = c.darkened(0.2)                              # stitched seam
			img.set_pixel(x, y, c)
	return _finish(img)


## Monitor face: dark glass with rows of glowing "text". The glass is self-lit.
static func screen(rng: RandomNumberGenerator, text_colour: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var glass := Color(0.02, 0.06, 0.05, 0.0)
	var ink := text_colour
	ink.a = 0.0
	for y in S:
		for x in S:
			img.set_pixel(x, y, glass if y % 2 == 0 else Color(0.03, 0.08, 0.07, 0.0))
	img.fill_rect(Rect2i(4, 5, 56, 5), ink.darkened(0.55))  # title bar
	img.fill_rect(Rect2i(6, 6, 14, 3), ink)
	var last := Vector2i(6, 14)
	for y in range(14, 56, 5):
		var x := 6
		for word in rng.randi_range(1, 5):
			var length := rng.randi_range(3, 10)
			if x + length > 56:
				break
			img.fill_rect(Rect2i(x, y, length, 2), ink if rng.randf() < 0.8 else ink.darkened(0.4))
			x += length + 2
		last = Vector2i(x, y)
	img.fill_rect(Rect2i(last.x, last.y - 1, 3, 4), ink.lightened(0.4))  # cursor
	var bezel := Color(0.09, 0.09, 0.11)
	img.fill_rect(Rect2i(0, 0, S, 3), bezel)
	img.fill_rect(Rect2i(0, S - 3, S, 3), bezel)
	img.fill_rect(Rect2i(0, 0, 3, S), bezel)
	img.fill_rect(Rect2i(S - 3, 0, 3, S), bezel)
	img.set_pixel(S - 6, S - 2, Color(0.3, 1.0, 0.4, 0.0))  # power light
	return _finish(img)
