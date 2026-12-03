extends RefCounted
## Procedural textures. The painters here are the original 64x64 ones (`noise`, used for
## characters and plain props, is 32x32); those already repainted at 256x256 hand over to
## textures_hd.gd at the end.
## Alpha 0 marks self-lit pixels (see ps1.gdshader).

const S := 64
const Hd := preload("res://scripts/textures_hd.gd")   # the 512x512 painters; see its header
const SMALL := 32


static func _finish(img: Image) -> ImageTexture:
	if not img.has_mipmaps():
		img.generate_mipmaps()    # smooth filtering (29 Nov): every texture steps down cleanly with distance
	return ImageTexture.create_from_image(img)


## As _finish, with mipmaps: for surfaces seen from far away (building faces,
## roofs). Up close it is the same hard-edged texture; in the distance its
## pixels blend, lit ones included, which stops a whole skyline from shimmering.
static func _finish_far(img: Image) -> ImageTexture:
	img.generate_mipmaps()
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
	return Hd.gritted(_finish(img), "wall")   # repainted at 512 with wear (30 Nov); the numbers above are unchanged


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
	if Hd.size() > 0:   # the old painting above still runs: it keeps the world's random numbers in order
		return Hd.cached("road")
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
	if Hd.size() > 0:   # the old painting above still runs: it keeps the world's random numbers in order
		return Hd.cached("paving")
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
	if Hd.size() > 0:   # repainted (30 Nov): a worn lightbox with invented script; the painting above keeps the numbers in order
		return Hd.cached("lightbox", [hash(img.get_data()) % 9973])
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
	if Hd.size() > 0:   # repainted (1 Dec 2026) with invented script; the painting above keeps the numbers in order
		return Hd.cached("screen", [text_colour])
	return _finish(img)


# --- car -----------------------------------------------------------------------

## Body skin for car.gd. x runs nose (0) to tail (63); y runs around half the
## body, from the centre of the floor (0) up the side to the centre of the top
## (63). Both sides of the vehicle use the same half. Layout by row: 0-18 floor
## and sill, 19 glow line, 20-38 flank, 39-41 shoulder, 42-63 top.
## Options (all optional): axles (wheel centres as x pixels), metres_per_px,
## floor and shoulder (body heights in metres, used to size the wheel arches),
## wheel_radius, glow (pinstripe colour), arches, doors (0, 2 or 4), intake,
## vents, louvres, stripe (colour along the top centre), band (colour along
## the flank), windows ([start, end] in metres from the nose: side glass).
static func car_skin(rng: RandomNumberGenerator, paint: Color, o: Dictionary) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var axles: Array = o.get("axles", [])
	var mpp: float = o.get("metres_per_px", 0.07)
	var floor_y: float = o.get("floor", 0.2)
	var body_h: float = float(o.get("shoulder", 0.7)) - floor_y
	var wheel_r: float = o.get("wheel_radius", 0.31)
	var glow: Color = o.get("glow", Color(0.2, 0.95, 1.0))
	glow.a = 0.0
	var stripe = o.get("stripe")
	var band = o.get("band")
	var carbon := Color(0.07, 0.07, 0.085)
	var dark := Color(0.04, 0.04, 0.05)
	var gloss := _blotch(rng, 4)
	for y in S:
		for x in S:
			var c: Color
			if y < 19:
				c = carbon.lightened(0.06) if (x + y) % 2 == 0 else carbon  # carbon weave
			elif y == 19:
				c = glow                                                    # neon pinstripe
			elif y < 39:
				c = paint.darkened(0.30 * (1.0 - float(y - 20) / 18.0))     # flank, darker low down
				if band != null and y >= 28 and y <= 32:
					c = band
			elif y < 42:
				c = paint.lightened(0.45 if y == 40 else 0.18)              # shoulder highlight
			else:
				c = paint.lightened(0.06 + 0.10 * gloss[y * S + x])         # top surfaces
				if stripe != null and y >= 57:
					c = stripe
			if y != 19:
				c = _noisy(rng, c, 0.012)
			img.set_pixel(x, y, c)

	# Wheel arches: dark discs behind where the wheels sit.
	if o.get("arches", true):
		var reach := wheel_r + 0.06
		for ax in axles:
			for y in range(12, 40):
				var h := floor_y
				if y >= 19:
					h = floor_y + body_h * (0.25 + float(y - 19) / 19.0 * 0.65)  # rough height of this row
				for x in S:
					var dx := (float(x) - float(ax)) * mpp
					if dx * dx + (h - wheel_r) * (h - wheel_r) < reach * reach:
						img.set_pixel(x, y, Color(0.03, 0.03, 0.04))

	var seam := paint.darkened(0.6)
	var doors: int = o.get("doors", 2)
	if axles.size() >= 2 and doors > 0:
		var front: int = axles[0]
		var rear: int = axles[axles.size() - 1]
		var door_a := clampi(front + int(0.78 / mpp), 0, S - 1)
		var door_b := clampi(rear - int(1.0 / mpp), 0, S - 1)
		if door_b - door_a >= 5:
			var seams := [door_a, door_b]
			if doors == 4:
				seams.append((door_a + door_b) / 2)
			for x in seams:                           # door shut lines
				for y in range(21, 42):
					img.set_pixel(x, y, seam)
		if o.get("intake", false):                    # side intake, a forward-raked scoop
			for y in range(25, 35):
				for x in range(door_b + 2 + (34 - y) / 3, rear - 6):
					if x >= 0 and x < S:
						img.set_pixel(x, y, dark if (y % 3) != 0 else Color(0.12, 0.12, 0.14))
		var bonnet := clampi(front + int(0.35 / mpp), 0, S - 1)
		for y in range(44, S):                        # bonnet shut line
			if stripe == null or y < 57:
				img.set_pixel(bonnet, y, seam)
		if o.get("vents", false):                     # bonnet vents
			for y in range(48, 56):
				for x in range(maxi(front - 3, 0), mini(front + 2, S)):
					img.set_pixel(x, y, dark if x % 2 == 0 else seam)
		if o.get("louvres", false):                   # engine cover louvres
			for x in range(rear - 1, S - 3, 2):
				for y in range(47, S):
					img.set_pixel(x, y, dark)
	if o.has("windows"):                              # side glass painted on the upper flank
		var span: Array = o["windows"]                # [start, end] in metres back from the nose
		for x in range(clampi(int(float(span[0]) / mpp), 0, S - 1), clampi(int(float(span[1]) / mpp), 0, S - 1) + 1):
			for y in range(34, 39):
				img.set_pixel(x, y, Color(0.05, 0.08, 0.14) if (x + y) % 5 != 0 else Color(0.12, 0.2, 0.3))
	for x in range(S):                                # panel gap along the sill
		if img.get_pixel(x, 20).r > 0.1 or img.get_pixel(x, 20).g > 0.1:
			img.set_pixel(x, 20, seam)
	return _finish(img)


## Canopy glass: x runs front to back, y runs across the car.
static func car_glass(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var across := 1.0 - absf(float(y) - 31.5) / 31.5      # 0 at the edges, 1 on top
			var c := Color(0.03, 0.05, 0.10).lerp(Color(0.10, 0.18, 0.30), across * across)
			var streak := (x * 2 + y) % 40
			if streak < 5:
				c = c.lightened(0.22)                              # reflection bands
			elif streak < 7:
				c = c.lightened(0.10)
			if y < 3 or y > 60 or x < 2 or x > 61:
				c = Color(0.04, 0.04, 0.05)                        # rubber seal
			if x == 20 or x == 21:
				c = Color(0.05, 0.05, 0.06)                        # windscreen header bar
			img.set_pixel(x, y, _noisy(rng, c, 0.01))
	return _finish(img)


## Tail panel: mesh grille over a diffuser.
static func car_tail(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var c := Color(0.05, 0.05, 0.06)
			if y < 44:
				if (x + (y / 3) * 2) % 4 == 0 or y % 3 == 0:
					c = Color(0.13, 0.13, 0.15)                    # staggered mesh
			else:
				c = Color(0.09, 0.09, 0.10) if x % 8 < 2 else Color(0.03, 0.03, 0.04)  # diffuser strakes
			img.set_pixel(x, y, _noisy(rng, c, 0.01))
	return _finish(img)


## Wheel for a CylinderMesh: top half is the tread, bottom half holds the two
## side faces (each a disc: tyre wall, rim, five spokes, centre cap).
static func car_wheel(rng: RandomNumberGenerator, glow := Color(0.2, 0.95, 1.0)) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in range(0, 32):
		for x in S:
			var c := Color(0.05, 0.05, 0.06)
			if x % 4 == 0 or (y % 8 == 0):
				c = Color(0.02, 0.02, 0.025)                       # tread grooves
			img.set_pixel(x, y, _noisy(rng, c, 0.01))
	for side in 2:
		var centre := Vector2(15.5 + 32.0 * float(side), 47.5)
		for y in range(32, S):
			for x in range(side * 32, side * 32 + 32):
				var d := Vector2(x, y) - centre
				var r := d.length() / 16.0
				var c := Color(0.05, 0.05, 0.06)                   # tyre wall
				if r < 0.74:
					var spoke := fposmod(d.angle() / TAU * 5.0, 1.0)
					c = Color(0.72, 0.74, 0.80) if spoke < 0.42 or r > 0.66 else Color(0.03, 0.03, 0.04)
					if r < 0.2:
						c = Color(glow.r, glow.g, glow.b, 0.0)     # glowing centre cap
					elif r < 0.28:
						c = Color(0.5, 0.52, 0.58)
				elif r < 0.80:
					c = Color(0.86, 0.88, 0.92)                    # rim lip
				img.set_pixel(x, y, c)
	return _finish(img)


# --- street detail ---------------------------------------------------------------

## Ground-floor shop: signboard, lit window with shelves, and a door.
static func shopfront(rng: RandomNumberGenerator, glass: Color, sign_colour: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var frame := Color(0.08, 0.08, 0.10)
	for y in S:
		for x in S:
			img.set_pixel(x, y, _noisy(rng, frame, 0.015))
	var lit := sign_colour
	lit.a = 0.0
	for g in 7:                                        # signboard lettering
		for row in 3:
			for col in 3:
				if rng.randf() < 0.6:
					img.fill_rect(Rect2i(4 + g * 8 + col * 2, 2 + row * 2, 2, 2), lit)
	for y in range(13, 59):                            # shop window
		for x in range(3, 41):
			var c := glass.darkened(0.35 * float(y - 13) / 46.0)
			if (y - 13) % 11 == 10:
				c = glass.darkened(0.7)                # shelf
			elif (y - 13) % 11 > 4 and rng.randf() < 0.45:
				c = Color.from_hsv(rng.randf(), 0.5, 0.75) if rng.randf() < 0.5 else glass.darkened(0.55)  # goods
			if x == 21 or x == 22:
				c = frame
			else:
				c.a = 0.0
			img.set_pixel(x, y, c)
	for y in range(14, 62):                            # door
		for x in range(45, 60):
			var c := frame.lightened(0.12)
			if y < 44 and x > 46 and x < 58:
				c = glass.darkened(0.45)
				c.a = 0.0
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(47, 46, 2, 5), Color(0.6, 0.6, 0.65))  # handle
	if Hd.size() > 0:   # repainted (1 Dec 2026); the painting above keeps the numbers in order
		return Hd.cached("ward_shop", [glass, sign_colour, hash(img.get_data()) % 9973])
	return _finish(img)


static func awning(rng: RandomNumberGenerator, a: Color, b: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var c := a if (x / 8) % 2 == 0 else b
			c = c.darkened(0.25 * float(y) / 63.0)
			if rng.randf() < 0.03:
				c = c.darkened(0.25)                   # grime
			img.set_pixel(x, y, _noisy(rng, c, 0.02))
	return _finish(img)


static func vending(rng: RandomNumberGenerator, glow: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var body := Color(0.12, 0.12, 0.15)
	for y in S:
		for x in S:
			var c := _noisy(rng, body, 0.02)
			if x < 2 or y < 2:
				c = c.lightened(0.15)
			elif x > 61 or y > 61:
				c = c.darkened(0.4)
			img.set_pixel(x, y, c)
	var lit := glow
	lit.a = 0.0
	img.fill_rect(Rect2i(5, 4, 54, 5), lit)            # header strip
	for y in range(12, 44):                            # product window
		for x in range(5, 44):
			var c := glow.darkened(0.75)
			c.a = 0.0
			img.set_pixel(x, y, c)
	for row in 4:
		for col in 6:
			var c := Color.from_hsv(rng.randf(), 0.7, 0.95)
			c.a = 0.0
			img.fill_rect(Rect2i(7 + col * 6, 14 + row * 8, 4, 5), c)
	for row in 4:                                      # keypad
		for col in 3:
			img.fill_rect(Rect2i(48 + col * 4, 14 + row * 4, 3, 3), Color(0.4, 0.4, 0.45))
	img.fill_rect(Rect2i(48, 34, 11, 4), lit.darkened(0.3))
	img.fill_rect(Rect2i(8, 50, 34, 8), Color(0.03, 0.03, 0.04))  # pickup slot
	return _finish(img)


## Dark harbour water: slow swells and short broken highlights. Tiles every 8 m.
static func water(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 4)
	for y in 64:
		for x in 64:
			var swell := 0.5 + 0.5 * sin(float(y) * TAU / 16.0 + sin(float(x) * TAU / 32.0) * 1.6)
			var c := Color(0.035, 0.05, 0.085).lerp(Color(0.07, 0.10, 0.16), swell * 0.6 + b[y * 64 + x] * 0.4)
			img.set_pixel(x, y, _noisy(rng, c, 0.012))
	for n in 46:   # glints: short horizontal dashes picking up the city's colours
		var x := rng.randi() % 64
		var y := rng.randi() % 64
		var tone: Color = [Color(0.30, 0.20, 0.42), Color(0.16, 0.34, 0.42), Color(0.42, 0.26, 0.16)][rng.randi() % 3]
		for i in rng.randi_range(2, 5):
			img.set_pixel((x + i) % 64, y, tone)
	return _finish(img)


## Flat roof seen from above: felt panels, seams, vents and hatches, with the odd
## lit pixel (a roof light) so rooftops are not dead black from the air.
static func roof(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 5)
	for y in 64:
		for x in 64:
			var c := _shade(_noisy(rng, Color(0.13, 0.13, 0.16), 0.02), (b[y * 64 + x] - 0.5) * 0.3)
			if x % 16 == 0 or y % 32 == 0:
				c = c.darkened(0.45)                      # seams between sheets
			img.set_pixel(x, y, c)
	for n in 5:                                           # vents and hatches
		var ox := rng.randi_range(2, 52)
		var oy := rng.randi_range(2, 52)
		var w := rng.randi_range(4, 9)
		var h := rng.randi_range(4, 8)
		img.fill_rect(Rect2i(ox, oy, w, h), Color(0.24, 0.25, 0.28))
		img.fill_rect(Rect2i(ox + 1, oy + 1, w - 2, h - 2), Color(0.07, 0.07, 0.09))
		for i in range(1, w - 1, 2):
			img.fill_rect(Rect2i(ox + i, oy + 1, 1, h - 2), Color(0.18, 0.19, 0.22))
	for n in 3:                                           # roof lights
		var tone: Color = [Color(1.0, 0.8, 0.5), Color(0.5, 0.9, 1.0), Color(1.0, 0.25, 0.2)][rng.randi() % 3]
		img.set_pixel(rng.randi() % 64, rng.randi() % 64, Color(tone.r, tone.g, tone.b, 0.0))
	return _finish_far(img)


# --- night markets and street stalls (stalls.gd) ----------------------------------

## One blocky pseudo-character, mirrored left to right so it reads as designed
## rather than random: `cols` x `rows` cells of `cw` x `ch` pixels from (x, y).
## One full row is always set, so no glyph comes out as scattered dots.
static func _glyph(img: Image, rng: RandomNumberGenerator, x: int, y: int, cols: int, rows: int, cw: int, ch: int, c: Color, fill := 0.5) -> void:
	var bar := rng.randi() % rows
	for row in rows:
		for col in (cols + 1) / 2:
			if row == bar or rng.randf() < fill:
				img.fill_rect(Rect2i(x + col * cw, y + row * ch, cw, ch), c)
				img.fill_rect(Rect2i(x + (cols - 1 - col) * cw, y + row * ch, cw, ch), c)


## A column of four glyphs for tall, narrow faces (blade signs, banners). The
## face is about three times taller than wide, so each glyph is drawn squat in
## pixels and comes out square in the world.
static func _glyph_column(img: Image, rng: RandomNumberGenerator, top: int, c: Color) -> void:
	for g in 4:
		_glyph(img, rng, 10, top + g * 14, 5, 4, 9, 3, c, 0.45)


## A lit shop window full of shelves. `goods`: "bottles", "tech", "produce" or "snacks".
static func shop_shelves(rng: RandomNumberGenerator, glass: Color, goods: String) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var frame := Color(0.07, 0.07, 0.09)
	img.fill(frame)
	for y in range(2, 57):
		for x in range(2, 62):
			var c := _noisy(rng, glass.darkened(0.38 + 0.3 * float(y) / 57.0), 0.02)
			c.a = 0.0
			img.set_pixel(x, y, c)
	for shelf in range(13, 57, 11):
		var x := 3
		while x < 59:
			var hue := rng.randf()
			var item: Color = Color.from_hsv(hue, rng.randf_range(0.45, 0.85), rng.randf_range(0.5, 0.8))
			var iw := 3
			match goods:
				"bottles":
					var ih := rng.randi_range(5, 8)
					img.fill_rect(Rect2i(x, shelf - ih, 2, ih), item)
					img.set_pixel(x, shelf - ih - 1, item.lightened(0.4))
				"tech":
					iw = rng.randi_range(6, 9)
					var ih := rng.randi_range(4, 8)
					img.fill_rect(Rect2i(x, shelf - ih, iw - 1, ih), Color(0.12, 0.12, 0.15).lerp(item, 0.15))
					img.fill_rect(Rect2i(x + 1, shelf - ih + 1, 2, 2), Color.from_hsv(hue, 0.6, 1.0))
				"produce":
					iw = 9
					img.fill_rect(Rect2i(x, shelf - 4, 8, 4), Color(0.36, 0.22, 0.12))
					for k in 3:
						img.fill_rect(Rect2i(x + k * 3, shelf - 6, 2, 2), item.lightened(0.15))
						img.fill_rect(Rect2i(x + 1 + k * 3, shelf - 7, 1, 1), item.lightened(0.35))
				_:
					iw = 5
					var ih := rng.randi_range(5, 7)
					img.fill_rect(Rect2i(x, shelf - ih, 4, ih), item)
					img.fill_rect(Rect2i(x, shelf - ih + 2, 4, 1), Color(0.9, 0.9, 0.85))
			x += iw
		img.fill_rect(Rect2i(2, shelf, 60, 1), glass.lightened(0.2))     # lit shelf lip
		img.fill_rect(Rect2i(2, shelf + 1, 60, 1), glass.darkened(0.7))
	for y in range(2, 57):                                            # goods glow with the shop
		for x in range(2, 62):
			var c := img.get_pixel(x, y)
			c.a = 0.0
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(31, 0, 2, 57), frame)                          # mullion
	img.fill_rect(Rect2i(0, 57, S, 7), Color(0.14, 0.14, 0.17))         # kick panel
	img.fill_rect(Rect2i(0, 57, S, 1), Color(0.3, 0.3, 0.34))
	for n in rng.randi_range(1, 2):                                     # a sticker on the glass
		var sx := rng.randi_range(4, 48)
		var sticker := Color.from_hsv(rng.randf(), 0.8, 0.9)
		img.fill_rect(Rect2i(sx, 44, 11, 10), sticker)
		_glyph(img, rng, sx + 1, 45, 3, 4, 3, 2, Color(0.08, 0.08, 0.1))
	return _finish(img)


## Corrugated roller shutter, optionally tagged with graffiti.
static func shutter(rng: RandomNumberGenerator, base: Color, tagged: bool) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 5)
	for y in S:
		for x in S:
			var c := _shade(_noisy(rng, base, 0.02), (b[y * S + x] - 0.5) * 0.3)
			match y % 4:
				0: c = c.lightened(0.16)
				3: c = c.darkened(0.4)
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(0, 0, S, 3), base.darkened(0.55))      # housing lip
	img.fill_rect(Rect2i(0, 58, S, 6), base.darkened(0.3))      # bottom bar
	img.fill_rect(Rect2i(28, 59, 8, 2), Color(0.55, 0.55, 0.58))
	if tagged:
		for tag in rng.randi_range(2, 3):
			var ink := Color.from_hsv(rng.randf(), 0.85, 0.7)
			var p := Vector2i(rng.randi_range(6, 50), rng.randi_range(14, 44))
			var dir := Vector2i(1, 0)
			for step in rng.randi_range(18, 34):
				img.fill_rect(Rect2i(p, Vector2i(2, 2)), ink)
				if rng.randf() < 0.3:
					dir = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 5]
				p = Vector2i(clampi(p.x + dir.x, 2, 60), clampi(p.y + dir.y, 6, 54))
	for n in 5:                                                  # rust runs
		var x := rng.randi() % S
		for i in rng.randi_range(4, 14):
			_dim(img, x, 3 + i, -0.25)
	if Hd.size() > 0:   # repainted at 512 (1 Dec 2026: corrugations and sprayed tags), then worn; the numbers above are unchanged
		return Hd.gritted(Hd.cached("shutter", [base, tagged, hash(img.get_data()) % 9973]), "metal")
	return _finish(img)


## Noren: split cloth curtain panels with a round emblem across them.
static func noren(rng: RandomNumberGenerator, cloth: Color, ink: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var b := _blotch(rng, 4)
	for y in S:
		for x in S:
			var c := _noisy(rng, cloth, 0.02)
			c = _shade(c, 0.04 if (x + y) % 2 == 0 else -0.04)
			c = _shade(c, (b[y * S + x] - 0.5) * 0.2 + 0.06 * sin(float(x) * 0.8))   # folds
			if y < 7:
				c = c.darkened(0.3)                                   # header sleeve
			img.set_pixel(x, y, c)
	var centre := Vector2(31.5, 32.0)
	for y in range(18, 47):
		for x in range(17, 47):
			var d := Vector2(x, y).distance_to(centre)
			if d < 13.0 and d > 10.0:
				img.set_pixel(x, y, ink)
	_glyph(img, rng, 24, 25, 5, 5, 3, 3, ink, 0.4)
	var panels := 3 if rng.randf() < 0.5 else 4
	for k in range(1, panels):
		var sx := k * S / panels
		img.fill_rect(Rect2i(sx - 1, 9, 2, S - 9), Color(0.03, 0.03, 0.04))
	img.fill_rect(Rect2i(0, 62, S, 2), cloth.darkened(0.4))         # hem
	return _finish(img)


## Back-lit menu board: a title, then three dishes with names and prices.
static func menu_board(rng: RandomNumberGenerator, glow: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.05, 0.05, 0.0))
	var edge := glow.darkened(0.3)
	edge.a = 0.0
	img.fill_rect(Rect2i(0, 0, S, 2), edge)
	img.fill_rect(Rect2i(0, 62, S, 2), edge)
	for g in 4:
		_glyph(img, rng, 6 + g * 14, 3, 3, 3, 3, 2, Color(glow.r, glow.g, glow.b, 0.0))
	for row in 3:
		var y := 13 + row * 16
		var dish := Color.from_hsv(rng.randf_range(0.02, 0.12), 0.7, 0.75)
		img.fill_rect(Rect2i(4, y, 15, 12), Color(0.16, 0.10, 0.08, 0.0))   # photo
		img.fill_rect(Rect2i(6, y + 6, 11, 4), Color(0.85, 0.82, 0.75, 0.0)) # bowl
		img.fill_rect(Rect2i(7, y + 3, 9, 3), Color(dish.r, dish.g, dish.b, 0.0))
		img.fill_rect(Rect2i(9, y + 2, 2, 1), Color(0.3, 0.7, 0.2, 0.0))
		var x := 23
		while x < 46:
			var word := rng.randi_range(3, 7)
			img.fill_rect(Rect2i(x, y + 2, mini(word, 46 - x), 2), Color(0.85, 0.82, 0.75, 0.0))
			x += word + 2
		img.fill_rect(Rect2i(23, y + 7, rng.randi_range(8, 18), 2), Color(0.5, 0.48, 0.44, 0.0))
		img.fill_rect(Rect2i(50, y + 4, 10, 4), Color(glow.r, glow.g, glow.b, 0.0))  # price
	return _finish(img)


## Tarpaulin, striped or plain, with folds and water stains.
static func tarp(rng: RandomNumberGenerator, a: Color, b: Color, striped: bool) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var folds := _blotch(rng, 4)
	for y in S:
		for x in S:
			var c := a if not striped or (x / 8) % 2 == 0 else b
			c = _shade(_noisy(rng, c, 0.02), (folds[y * S + x] - 0.5) * 0.28)
			if y > 60:
				c = c.darkened(0.35)                                  # hem
			elif y % 21 == 0:
				c = c.darkened(0.15)                                  # seam
			img.set_pixel(x, y, c)
	for n in 4:                                                     # stains
		var x := rng.randi() % S
		var y := rng.randi() % S
		for i in rng.randi_range(5, 12):
			_dim(img, x + i % 3, y + i, -0.2)
	return _finish(img)


## Crate side: "wood" slats, "plastic" (tinted, with hand holes) or white "foam".
static func crate(rng: RandomNumberGenerator, kind: String, base: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var c := _noisy(rng, base, 0.03)
			match kind:
				"wood":
					if y % 21 == 0 or y % 21 == 20:
						c = c.darkened(0.6)                         # gaps between slats
					elif x < 6 or x > 57:
						c = c.darkened(0.2)                         # corner posts
					if rng.randf() < 0.05:
						c = c.darkened(0.15)
				"plastic":
					if y < 4 or y > 59 or x < 3 or x > 60:
						c = c.lightened(0.15)                       # rim
					elif y % 10 > 6 and x % 9 > 2:
						c = c.darkened(0.7)                         # holes
				_:
					if y < 8:
						c = c.lightened(0.1)                        # lid
					elif y == 8:
						c = c.darkened(0.3)
			img.set_pixel(x, y, c)
	if kind == "plastic":
		img.fill_rect(Rect2i(22, 5, 20, 4), Color(0.03, 0.03, 0.04))  # handle slot
	else:
		var ink: Color = Color(0.1, 0.1, 0.12) if kind == "wood" else [Color(0.15, 0.3, 0.65), Color(0.7, 0.15, 0.15)][rng.randi() % 2]
		_glyph(img, rng, 20, 26, 3, 4, 3, 3, ink, 0.5)
		_glyph(img, rng, 33, 26, 3, 4, 3, 3, ink, 0.5)
	return _finish(img)


## Nobori: a tall cloth banner with a header strip and a column of glyphs.
static func vbanner(rng: RandomNumberGenerator, cloth: Color, ink: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var c := _noisy(rng, cloth, 0.02)
			if x < 5 or x > 58:
				c = ink                                             # side edging
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(0, 0, S, 5), ink)
	_glyph_column(img, rng, 7, ink)
	return _finish(img)


## Vertical blade sign: white glyph column and border on black, for a tinted,
## self-lit material.
static func vsign(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.06, 0.08))
	var white := Color(1, 1, 1)
	img.fill_rect(Rect2i(0, 0, S, 2), white)
	img.fill_rect(Rect2i(0, 62, S, 2), white)
	img.fill_rect(Rect2i(2, 0, 3, S), white)
	img.fill_rect(Rect2i(59, 0, 3, S), white)
	_glyph_column(img, rng, 5, white)
	if Hd.size() > 0:   # repainted (30 Nov): a worn blade lightbox; the painting above keeps the numbers in order
		return Hd.cached("blade", [hash(img.get_data()) % 9973])
	return _finish(img)


## Paper lantern: lit paper with ribs and an ink mark, between lacquered caps.
static func lantern(rng: RandomNumberGenerator, paper: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var bulge := 1.0 - absf(float(x) - 31.5) / 32.0           # brighter in the middle
			var c := _noisy(rng, paper.darkened(0.45 - 0.35 * bulge), 0.02)
			if y % 7 == 0:
				c = c.darkened(0.3)                                   # ribs
			c.a = 0.0
			if y < 7 or y > 56:
				c = Color(0.08, 0.05, 0.05)                           # caps
			img.set_pixel(x, y, c)
	# The mirrored ink mark read as a cartoon face (30 Nov): with the 512 px kit it is drawn into a scratch image, so
	# the random numbers stay in step and the paper is plain; the old look keeps it.
	_glyph(img if Hd.size() == 0 else Image.create(S, S, false, Image.FORMAT_RGBA8), rng, 22, 20, 5, 6, 4, 4, Color(0.12, 0.04, 0.04, 0.0), 0.4)
	return _finish(img)


## Kiosk rack: rows of magazines and snacks on wire shelves.
static func rack(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.1, 0.12))
	for row in 4:
		var y := 2 + row * 16
		var x := 2
		while x < 58:
			var cover := Color.from_hsv(rng.randf(), rng.randf_range(0.4, 0.8), rng.randf_range(0.55, 0.85))
			var cw := rng.randi_range(6, 9)
			img.fill_rect(Rect2i(x, y, cw - 1, 13), cover)
			img.fill_rect(Rect2i(x, y + 1, cw - 1, 2), Color(0.92, 0.92, 0.88) if rng.randf() < 0.5 else cover.darkened(0.5))
			img.fill_rect(Rect2i(x + 1, y + 5, cw - 3, rng.randi_range(3, 6)), cover.lerp(Color.from_hsv(rng.randf(), 0.6, 0.8), 0.6))
			x += cw
		img.fill_rect(Rect2i(0, y + 13, S, 2), Color(0.45, 0.45, 0.5))   # wire rail
	return _finish(img)


## The top of a pile of goods: "produce", "fish" (on ice), "tech" or "bottles".
static func goods(rng: RandomNumberGenerator, kind: String) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var bg: Color = {"produce": Color(0.22, 0.14, 0.08), "fish": Color(0.62, 0.70, 0.76),
		"tech": Color(0.08, 0.08, 0.1), "bottles": Color(0.12, 0.1, 0.08)}[kind]
	for y in S:
		for x in S:
			img.set_pixel(x, y, _noisy(rng, bg, 0.04))
	match kind:
		"produce":
			var fruit: Array = [Color(0.95, 0.5, 0.1), Color(0.8, 0.12, 0.1), Color(0.4, 0.7, 0.15), Color(0.95, 0.85, 0.2), Color(0.55, 0.15, 0.45)]
			var a: Color = fruit[rng.randi() % fruit.size()]
			var b: Color = fruit[rng.randi() % fruit.size()]
			for y in range(1, S - 4, 5):
				for x in range((y / 5) % 2 * 2 + 1, S - 4, 5):
					var c: Color = _noisy(rng, a if x < 32 else b, 0.06)
					img.fill_rect(Rect2i(x, y, 4, 4), c)
					img.set_pixel(x + 1, y + 1, c.lightened(0.35))
					img.set_pixel(x + 3, y + 3, c.darkened(0.4))
		"fish":
			for n in 16:
				var x := rng.randi_range(0, 50)
				var y := rng.randi_range(2, 58)
				var body := Color(0.55, 0.58, 0.62) if rng.randf() < 0.8 else Color(0.7, 0.2, 0.2)
				img.fill_rect(Rect2i(x, y, 11, 3), body)
				img.fill_rect(Rect2i(x, y, 11, 1), body.darkened(0.45))
				img.fill_rect(Rect2i(x + 11, y - 1, 2, 5), body.darkened(0.2))   # tail
				img.set_pixel(x + 1, y + 1, Color(0.05, 0.05, 0.05))             # eye
		"tech":
			for y in range(2, 58, 10):
				for x in range(2, 58, 12):
					img.fill_rect(Rect2i(x, y, 10, 8), Color(0.2, 0.2, 0.24) if rng.randf() < 0.5 else Color(0.03, 0.03, 0.04))
					img.fill_rect(Rect2i(x + 1, y + 1, 5, 4), Color(0.1, 0.3, 0.35))
					var led := Color.from_hsv(rng.randf(), 0.7, 1.0)
					led.a = 0.0
					img.set_pixel(x + 8, y + 6, led)
		_:
			for y in range(2, S - 4, 6):
				for x in range(2, S - 4, 6):
					var cap := Color.from_hsv(rng.randf(), 0.7, 0.7)
					img.fill_rect(Rect2i(x, y, 4, 4), cap.darkened(0.5))
					img.fill_rect(Rect2i(x + 1, y + 1, 2, 2), cap)
	if Hd.size() > 0:      # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("goods", [kind, hash(img.get_data()) % 9973])
	return _finish(img)


## Market floor: small dark tiles, wet, picking up streaks of neon.
static func market_floor(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var wet := _blotch(rng, 4)
	var tones: Array[float] = []
	for i in 64:
		tones.append(rng.randf_range(-0.08, 0.08))
	for y in S:
		for x in S:
			var c := _shade(_noisy(rng, Color(0.19, 0.17, 0.2), 0.025), tones[(y / 8) * 8 + x / 8])
			if x % 8 == 0 or y % 8 == 0:
				c = c.darkened(0.45)                                  # grout
			var wv := wet[y * S + x]
			if wv > 0.6:
				c = c.lerp(Color(0.07, 0.07, 0.12), minf(1.0, (wv - 0.6) * 5.0))
			img.set_pixel(x, y, c)
	for n in 30:                                                    # reflections
		var tone: Color = [Color(0.42, 0.16, 0.34), Color(0.14, 0.34, 0.4), Color(0.44, 0.3, 0.14)][rng.randi() % 3]
		var x := rng.randi() % S
		var y := rng.randi() % S
		if wet[y * S + x] > 0.55:
			for i in rng.randi_range(1, 3):
				img.set_pixel(x, (y + i) % S, tone)
	return _finish(img)


## Rubber or cardboard mat laid in front of a stall.
static func floor_mat(rng: RandomNumberGenerator, base: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var c := _noisy(rng, base, 0.03)
			if y % 4 == 0:
				c = c.darkened(0.35)
			if x < 2 or x > 61 or y < 2 or y > 61:
				c = c.lightened(0.1)
			img.set_pixel(x, y, c)
	return _finish(img)


## Back-lit advertising panel: a gradient, a big round motif and a few lines of glyphs.
static func ad_screen(rng: RandomNumberGenerator, a: Color, b: Color) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var centre := Vector2(rng.randf_range(20.0, 44.0), rng.randf_range(18.0, 30.0))
	var radius := rng.randf_range(9.0, 14.0)
	for y in S:
		for x in S:
			var c := a.lerp(b, float(y) / 63.0).darkened(0.45)
			var d := Vector2(x, y).distance_to(centre)
			if d < radius:
				c = b.lerp(Color.WHITE, 0.25).darkened(0.1 if (y / 3) % 2 == 0 else 0.35)
			elif d < radius + 2.0:
				c = a.lightened(0.2)
			c.a = 0.0
			img.set_pixel(x, y, c)
	for g in 4:
		_glyph(img, rng, 6 + g * 13, 44, 3, 3, 3, 2, Color(1, 1, 1, 0.0))
	img.fill_rect(Rect2i(6, 54, 30, 2), Color(0.9, 0.9, 0.9, 0.0))
	var bezel := Color(0.06, 0.06, 0.08)
	img.fill_rect(Rect2i(0, 0, S, 2), bezel)
	img.fill_rect(Rect2i(0, 62, S, 2), bezel)
	img.fill_rect(Rect2i(0, 0, 2, S), bezel)
	img.fill_rect(Rect2i(62, 0, 2, S), bezel)
	if Hd.size() > 0:   # repainted (1 Dec 2026) with invented script; the painting above keeps the numbers in order
		return Hd.cached("ad_screen", [a, b, hash(img.get_data()) % 9973])
	return _finish(img)


# --- the Crown's upper level (upper.gd) ----------------------------------------------

## The road under the raised streets: the same asphalt, darker, with long puddles
## that catch streaks of the neon and lamps above.
static func wet_road(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 4)
	var fine := _blotch(rng, 12)
	var water := Color(0.05, 0.06, 0.11)
	for y in S:
		for x in S:
			var i := y * S + x
			var c := _shade(_noisy(rng, Color(0.13, 0.12, 0.17), 0.03), (fine[i] - 0.5) * 0.2)
			if big[i] > 0.5:
				c = c.lerp(water, minf(1.0, (big[i] - 0.5) * 4.0))
			if x == 0 or y == 0:
				c = c.darkened(0.25)
			img.set_pixel(x, y, c)
	# Reflections: short streaks running one way, in the puddles only.
	for n in 40:
		var tone: Color = [Color(0.45, 0.32, 0.18), Color(0.12, 0.34, 0.42), Color(0.4, 0.14, 0.3), Color(0.3, 0.3, 0.34)][rng.randi() % 4]
		var x := rng.randi() % S
		var y := rng.randi() % S
		if big[y * S + x] > 0.6:
			for k in rng.randi_range(2, 6):
				img.set_pixel(x, (y + k) % S, tone.darkened(0.1 * k))
	for n in 4:
		_crack(img, rng, rng.randi_range(16, 30))
	if Hd.size() > 0:      # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("wet_road")
	return _finish(img)


## Steel deck plate for landing pads: a tread pattern and a darker border.
static func pad_plate(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Color(0.25, 0.26, 0.29)
	var b := _blotch(rng, 5)
	for y in S:
		for x in S:
			var c := _shade(_noisy(rng, base, 0.025), (b[y * S + x] - 0.5) * 0.14)
			if (x + y) % 8 < 2 and (x / 8 + y / 8) % 2 == 0:
				c = c.lightened(0.12)          # tread
			elif (x - y + 64) % 8 < 2 and (x / 8 + y / 8) % 2 == 1:
				c = c.lightened(0.12)
			if x % 32 == 0 or y % 32 == 0:
				c = c.darkened(0.4)            # plate seams
			img.set_pixel(x, y, c)
	return _finish(img)


# --- the Heights (heights.gd) -------------------------------------------------

## Bare rock for cliffs and steep slopes: blotchy grey-brown with dark horizontal
## strata and cracks. Steep terrain maps it from the side, so the strata lie level.
static func rock(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 4)
	var fine := _blotch(rng, 16)
	var dark := Color(0.27, 0.25, 0.27)
	var light := Color(0.55, 0.50, 0.48)
	for y in S:
		var band := 0.5 + 0.5 * sin(float(y) * TAU / 21.0 + sin(float(y) * 0.7) * 0.6)
		for x in S:
			var c := dark.lerp(light, big[y * S + x] * 0.55 + fine[y * S + x] * 0.3 + band * 0.15)
			img.set_pixel(x, y, _noisy(rng, c, 0.025))
	for n in 5:   # strata: dark ledges across the face
		var y := rng.randi() % S
		for x in S:
			if rng.randf() < 0.85:
				_dim(img, x, y + (1 if x % 17 < 4 else 0), -0.35)
	for n in 9:
		_crack(img, rng, rng.randi_range(6, 16), -0.4)
	if Hd.size() > 0:   # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("terrain", ["rock"])
	return _finish(img)


## Scrub on gentle ground: dark soil with tufts of dry grass and the odd stone.
static func scrub(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 5)
	var soil := Color(0.24, 0.21, 0.18)
	var grass := Color(0.31, 0.34, 0.19)
	for y in S:
		for x in S:
			img.set_pixel(x, y, _noisy(rng, soil.lerp(grass, big[y * S + x] * 0.8), 0.03))
	for n in 140:   # tufts: short upright strokes
		var x := rng.randi() % S
		var y := rng.randi() % S
		var tone := grass.lightened(rng.randf_range(0.0, 0.35)) if rng.randf() < 0.7 else Color(0.32, 0.28, 0.17)
		for i in rng.randi_range(1, 3):
			img.set_pixel(x, posmod(y - i, S), tone)
	for n in 10:    # stones
		var x := rng.randi() % S
		var y := rng.randi() % S
		img.fill_rect(Rect2i(x, y, 2, 2), Color(0.34, 0.32, 0.31))
		_dim(img, x, y + 2, -0.4)
	if Hd.size() > 0:   # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("terrain", ["scrub"])
	return _finish(img)


## Wet ground along the shore: dark sand and mud, rippled, with shell grit.
static func shore(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 4)
	for y in S:
		for x in S:
			var ripple := 0.5 + 0.5 * sin(float(y) * TAU / 8.0 + sin(float(x) * TAU / 64.0) * 2.0)
			var c := Color(0.12, 0.11, 0.12).lerp(Color(0.30, 0.27, 0.24), big[y * S + x] * 0.6 + ripple * 0.25)
			img.set_pixel(x, y, _noisy(rng, c, 0.02))
	for n in 40:
		img.set_pixel(rng.randi() % S, rng.randi() % S, Color(0.36, 0.34, 0.33))
	if Hd.size() > 0:   # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("terrain", ["shore"])
	return _finish(img)


## Graded track and pad: packed gravel with tyre ruts.
static func gravel(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 6)
	for y in S:
		for x in S:
			var c := Color(0.27, 0.26, 0.25).lerp(Color(0.40, 0.37, 0.34), big[y * S + x])
			if rng.randf() < 0.12:
				c = c.lightened(0.2) if rng.randf() < 0.5 else c.darkened(0.3)
			img.set_pixel(x, y, _noisy(rng, c, 0.03))
	for x0 in [14, 46]:   # ruts
		for y in S:
			for dx in 3:
				_dim(img, x0 + dx + int(sin(float(y) * 0.2) * 1.5), y, -0.18)
	if Hd.size() > 0:   # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("terrain", ["gravel"])
	return _finish(img)


## Hazard stripes: yellow and black diagonals on worn concrete, for kerbs and copings.
static func hazard(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var stripe := ((x + y) / 16) % 2 == 0
			var c := Color(0.62, 0.48, 0.08) if stripe else Color(0.07, 0.07, 0.08)
			if rng.randf() < 0.18:
				c = c.lerp(Color(0.3, 0.3, 0.32), 0.6)    # worn through to the concrete
			img.set_pixel(x, y, _noisy(rng, c, 0.03))
	if Hd.size() > 0:   # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("terrain", ["hazard"])
	return _finish(img)


## Floor of a concrete flood channel: dark, wet slabs with expansion joints and a low-flow
## drain stripe, so the lighter banks stand out against it.
static func channel_floor(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var big := _blotch(rng, 5)
	for y in S:
		for x in S:
			var c := Color(0.14, 0.14, 0.17).lerp(Color(0.24, 0.24, 0.27), big[y * S + x])
			if y % 32 == 0 or x % 32 == 0:
				c = c.darkened(0.45)           # joints
			if x >= 29 and x <= 34:
				c = c.darkened(0.3).lerp(Color(0.08, 0.12, 0.16), 0.5)   # the wet drain line
			img.set_pixel(x, y, _noisy(rng, c, 0.02))
	for n in 6:
		_crack(img, rng, rng.randi_range(8, 18), -0.3)
	if Hd.size() > 0:   # repainted at 512 (2 Dec 2026); the painting above still runs for its random numbers
		return Hd.cached("terrain", ["channel"])
	return _finish(img)


# --- effects (vfx.gd) ------------------------------------------------------------

## A clear 64x64 image for a hologram mask: vfx_holo.gdshader reads only the alpha.
static func _holo_blank() -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	return img


## A hologram banner: a column of four invented glyphs between two rails.
static func holo_glyphs(rng: RandomNumberGenerator) -> ImageTexture:
	var img := _holo_blank()
	for g in 4:
		_glyph(img, rng, 17, 3 + g * 15, 5, 4, 6, 3, Color.WHITE, 0.45)
	for y in S:
		img.set_pixel(11, y, Color(1, 1, 1, 0.8))
		img.set_pixel(52, y, Color(1, 1, 1, 0.8))
		if y % 8 == 0:
			img.fill_rect(Rect2i(8, y, 3, 1), Color.WHITE)
	return _finish(img)


## A hologram koi, side on, nose to the left: body, tail, fins, patches and an eye.
static func holo_koi(rng: RandomNumberGenerator) -> ImageTexture:
	var img := _holo_blank()
	var spots := _blotch(rng, 4)
	for y in S:
		for x in S:
			var bx := (x - 26.0) / 20.0
			var by := (y - 32.0) / (8.5 * (1.0 - 0.35 * clampf(bx, 0.0, 1.0)))
			var a := 0.0
			if bx * bx + by * by < 1.0:
				a = 0.55 if spots[y * S + x] > 0.55 else 0.9
				if bx * bx + by * by > 0.72:
					a = 1.0   # outline
			var tail := x - 44
			if tail >= 0 and tail < 18 and absi(y - 32) <= tail * 0.75 and absi(y - 32) >= tail * 0.3 - 1:
				a = maxf(a, 0.75)
			for fin in [[22, 21, -1], [22, 43, 1]]:
				var dx: int = x - int(fin[0])
				var dy: int = (y - int(fin[1])) * int(fin[2])
				if dx >= 0 and dx < 8 and dy >= 0 and dy < 6 - dx / 2:
					a = maxf(a, 0.7)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.fill_rect(Rect2i(12, 29, 3, 3), Color(1, 1, 1, 0))
	return _finish(img)


## A hologram emblem for an invented brand: a broken ring round a triangle, two glyphs below.
static func holo_emblem(rng: RandomNumberGenerator) -> ImageTexture:
	var img := _holo_blank()
	for y in S:
		for x in S:
			var d := Vector2(x - 31.5, y - 24.5)
			var r := d.length()
			var seg := int(floor((d.angle() + PI) / TAU * 12.0))
			if r > 18.0 and r < 22.0 and seg % 3 != 0:
				img.set_pixel(x, y, Color.WHITE)
			# A triangle pointing up, outlined, with a faint fill.
			var ty := y - 12
			if ty >= 0 and ty < 22 and absf(x - 31.5) <= ty * 0.55:
				var inner: bool = ty < 19 and absf(x - 31.5) <= ty * 0.55 - 2.5
				img.set_pixel(x, y, Color(1, 1, 1, 0.3 if inner else 1.0))
	_glyph(img, rng, 14, 50, 5, 4, 3, 3, Color.WHITE, 0.5)
	_glyph(img, rng, 35, 50, 5, 4, 3, 3, Color.WHITE, 0.5)
	return _finish(img)


## A wireframe-like grid for solid hologram shapes: bright lines, faint panes.
static func holo_grid() -> ImageTexture:
	var img := _holo_blank()
	for y in S:
		for x in S:
			var line := x % 16 < 2 or y % 16 < 2
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if line else 0.12))
	return _finish(img)


## Puffs of smoke and steam: a 2x2 atlas of four 32 px billow clouds (vfx_puff.gdshader picks
## one per puff). Each is a cluster of round lumps; alpha is density (thick in the middle, soft
## at the edge), red is light (lit top-left, shadowed underneath). Painted from its own RNG; it
## still draws SMALL * SMALL numbers from `rng`, as the old blob did, so the vents and
## everything else that RNG places stay where they were.
static func puff(rng: RandomNumberGenerator) -> ImageTexture:
	for i in SMALL * SMALL:
		rng.randf_range(0.75, 1.0)
	var own := RandomNumberGenerator.new()
	own.seed = 7177
	var img := Image.create(SMALL * 2, SMALL * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for cell in 4:
		var ox := (cell % 2) * SMALL
		var oy := (cell / 2) * SMALL
		var lumps: Array[Vector3] = [Vector3(15.5, 17.0, 8.0)]   # x, y, radius
		for i in 4 + cell:
			var a := own.randf() * TAU
			var d := own.randf_range(4.0, 7.5)
			lumps.append(Vector3(15.5 + cos(a) * d, 16.5 + sin(a) * d * 0.8, own.randf_range(4.0, 6.5)))
		for y in SMALL:
			for x in SMALL:
				var dens := 0.0
				var light := 0.0
				for l in lumps:
					var dx := (x - l.x) / l.z
					var dy := (y - l.y) / l.z
					var q := 1.0 - (dx * dx + dy * dy)
					if q <= 0.0:
						continue
					dens = maxf(dens, q)
					# The lump's own surface turned to a light up and to the left.
					light = maxf(light, clampf(0.55 - dx * 0.35 - dy * 0.55, 0.0, 1.0) * sqrt(q) + 0.25)
				if dens <= 0.0:
					continue
				var grain := own.randf_range(0.85, 1.0)
				var a := clampf(pow(dens, 0.6) * 1.15, 0.0, 1.0) * grain
				img.set_pixel(ox + x, oy + y, Color(clampf(light, 0.0, 1.0), 0, 0, a))
	return _finish(img)
