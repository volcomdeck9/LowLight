extends RefCounted
## Building facade textures. Each is 64x64 and tiles in both directions; one
## tile is about 5 m square on a building (two storeys by two bays for most).
## Alpha 0 marks self-lit pixels (windows, signs, LEDs). These textures carry
## smaller copies of themselves (mipmaps) so a far tower shows a calm average of
## its windows and not a field of sparkling pixels.
## `all()` returns every style with the districts it suits: "core" (downtown
## towers), "mid" (residential and mixed), "dock" (industrial waterfront).

const Tex := preload("res://scripts/textures.gd")
const FHd := preload("res://scripts/facades_hd.gd")   # the 512 px repaints of these faces
const S := 64


static func _img() -> Image:
	return Image.create(S, S, false, Image.FORMAT_RGBA8)


static func _glow(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


static func _fill(img: Image, rng: RandomNumberGenerator, base: Color, amount := 0.03, mottle := 0.2) -> void:
	var b := Tex._blotch(rng, 5)
	for y in S:
		for x in S:
			img.set_pixel(x, y, Tex._shade(Tex._noisy(rng, base, amount), (b[y * S + x] - 0.5) * mottle))


## A window pane: lit (self-lit, warm at the top) or dark glass with a faint reflection.
static func _pane(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, lit: Color, on: bool, glass := Color(0.05, 0.07, 0.11)) -> void:
	for yy in h:
		for xx in w:
			var c := glass
			if on:
				c = _glow(Tex._noisy(rng, lit, 0.05).darkened(0.22 + 0.25 * float(yy) / float(h)))   # lamplight, not floodlight
			elif (xx + yy) % 9 < 2:
				c = glass.lightened(0.08)
			img.set_pixel((x + xx) % S, (y + yy) % S, c)


static func _streaks(img: Image, rng: RandomNumberGenerator, count: int, strength := -0.2) -> void:
	for n in count:
		var x := rng.randi() % S
		var y := rng.randi() % S
		for i in rng.randi_range(4, 14):
			if img.get_pixel(x, (y + i) % S).a > 0.5:
				Tex._dim(img, x, y + i, strength)


# --- downtown ------------------------------------------------------------------

## Glass curtain wall: a grid of dark panes, a few offices lit, a dark band each storey.
static func curtain(rng: RandomNumberGenerator, glass: Color, lit: Color) -> ImageTexture:
	var img := _img()
	for py in 8:
		for px in 8:
			var on := rng.randf() < 0.10
			var tone := glass.lightened(rng.randf_range(0.0, 0.10))
			_pane(img, rng, px * 8 + 1, py * 8 + 1, 7, 7, lit, on and py % 4 != 3, tone)
	for i in S:
		for k in range(0, S, 8):
			img.set_pixel(k, i, Color(0.03, 0.03, 0.04))   # mullions
			img.set_pixel(i, k, Color(0.03, 0.03, 0.04))
	for x in S:
		for y in [28, 29, 30, 31, 60, 61, 62, 63]:          # floor bands
			img.set_pixel(x, y, Color(0.07, 0.08, 0.10) if y % 4 != 0 else Color(0.14, 0.15, 0.18))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("curtain", [glass, lit])
	return Tex._finish_far(img)


## Vertical fins standing proud of dark glass, with lit strips showing between them.
static func fins(rng: RandomNumberGenerator, metal: Color, lit: Color) -> ImageTexture:
	var img := _img()
	for y in S:
		var band := (y % 32) > 4 and (y % 32) < 22
		var floor_lit := rng.randf() < 0.15
		for x in S:
			var c := Color(0.04, 0.05, 0.08)
			if band and floor_lit and rng.randf() < 0.8:
				c = _glow(lit.darkened(0.3))
			var fx := x % 8
			if fx == 0:
				c = metal.lightened(0.25)
			elif fx == 1:
				c = metal
			elif fx == 2:
				c = metal.darkened(0.5)
			if y % 32 >= 30:
				c = metal.darkened(0.35)
			img.set_pixel(x, y, c)
	var on := false
	for y in S:   # lit floors come in runs, not single rows
		if y % 32 == 5:
			on = rng.randf() < 0.2
		if on and y % 32 > 4 and y % 32 < 22:
			for x in S:
				if x % 8 > 2:
					img.set_pixel(x, y, _glow(Tex._noisy(rng, lit, 0.05)))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("fins", [metal, lit])
	return Tex._finish_far(img)


## Dark corporate cladding with vertical neon strips and ribbon windows.
static func corporate(rng: RandomNumberGenerator, panel: Color, neon: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, panel, 0.02, 0.12)
	for y in S:
		for x in S:
			if x % 16 == 0 or y % 32 == 0:
				Tex._dim(img, x, y, -0.4)
	for band in [8, 40]:
		for x in S:
			var on: bool = ((x / 16) * 7 + int(band)) % 4 == 0   # one window bay in four is lit
			for y in range(band, band + 7):
				img.set_pixel(x, y, _glow(Color(0.75, 0.85, 1.0).darkened(0.15 * float(y - band) / 7.0)) if on else Color(0.05, 0.06, 0.09))
		for x in range(0, S, 16):
			for y in range(band, band + 7):
				img.set_pixel(x, y, panel.darkened(0.5))
	for y in S:
		for x in [30, 31, 62, 63]:
			img.set_pixel(x, y, _glow(neon if x % 2 == 0 else neon.darkened(0.35)))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("corporate", [panel, neon])
	return Tex._finish_far(img)


## Glazing behind diagonal steel bracing.
static func braced(rng: RandomNumberGenerator, glass: Color, steel: Color, lit: Color) -> ImageTexture:
	var img := _img()
	for py in 4:
		for px in 4:
			_pane(img, rng, px * 16, py * 16, 16, 16, lit, rng.randf() < 0.12, glass.lightened(rng.randf_range(0.0, 0.08)))
	for i in S:
		for k in range(0, S, 16):
			img.set_pixel(k, i, Color(0.04, 0.04, 0.05))
			img.set_pixel(i, k, Color(0.04, 0.04, 0.05))
	for i in S:
		for t in 2:   # the X across each 64 px bay, two pixels thick
			img.set_pixel((i + t) % S, i, steel)
			img.set_pixel((S - 1 - i + t) % S, i, steel.darkened(0.2))
	for x in S:
		img.set_pixel(x, 0, steel.lightened(0.15))
		img.set_pixel(x, 1, steel)
		img.set_pixel(x, 2, steel.darkened(0.4))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("braced", [glass, steel, lit])
	return Tex._finish_far(img)


## Every window outlined in neon.
static func neon_frames(rng: RandomNumberGenerator, wall: Color, neon: Color, lit: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, wall, 0.025, 0.15)
	for wy in 2:
		for wx in 2:
			var ox := wx * 32 + 6
			var oy := wy * 32 + 7
			for y in range(-1, 17):
				for x in range(-1, 21):
					if x == -1 or x == 20 or y == -1 or y == 16:
						img.set_pixel(ox + x, oy + y, _glow(neon.darkened(0.3)))
			_pane(img, rng, ox, oy, 20, 16, lit, rng.randf() < 0.18)
			for y in 16:
				img.set_pixel(ox + 10, oy + y, wall.darkened(0.5))
	for x in S:
		for y in [0, 32]:
			img.set_pixel(x, y, wall.darkened(0.5))
			img.set_pixel(x, y + 1, wall.lightened(0.1))
	if Tex.Hd.size() > 0:   # repainted (textures_hd.gd); the painting above keeps the random numbers in order
		return Tex.Hd.cached("neon_frames", [wall, neon, lit])
	return Tex._finish_far(img)


## A wall of advertising screens: glowing blocks of colour.
static func screens(rng: RandomNumberGenerator) -> ImageTexture:
	var img := _img()
	img.fill(Color(0.03, 0.03, 0.04))
	for py in 4:
		for px in 2:
			var hue := rng.randf()
			var ox := px * 32 + 2
			var oy := py * 16 + 2
			for y in 12:
				for x in 28:
					var c := Color.from_hsv(hue, 0.75, 0.55 + 0.35 * sin(float(x + y * 2) * 0.35))
					if (x / 4 + y / 3) % 5 == 0:
						c = Color.from_hsv(fposmod(hue + 0.45, 1.0), 0.6, 0.95)   # "lettering"
					if y % 2 == 0:
						c = c.darkened(0.2)                                       # scanlines
					img.set_pixel(ox + x, oy + y, _glow(c))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("screens", [])
	return Tex._finish_far(img)


## Stone piers with recessed window columns and stepped ornament at each floor.
static func deco(rng: RandomNumberGenerator, stone: Color, lit: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, stone, 0.025, 0.14)
	for bay in 4:
		var ox := bay * 16 + 4
		for floor_i in 2:
			var oy := floor_i * 32 + 8
			_pane(img, rng, ox, oy, 8, 18, lit, rng.randf() < 0.2)
			for y in 18:
				img.set_pixel(ox + 4, oy + y, stone.darkened(0.55))
			img.fill_rect(Rect2i(ox - 1, oy - 2, 10, 2), stone.lightened(0.18))      # lintel
			img.fill_rect(Rect2i(ox + 1, oy - 4, 6, 2), stone.lightened(0.1))        # stepped cap
			img.fill_rect(Rect2i(ox - 1, oy + 18, 10, 1), stone.darkened(0.4))
	for y in S:
		for x in range(0, S, 16):
			img.set_pixel(x, y, stone.lightened(0.12))
			img.set_pixel(x + 1, y, stone.darkened(0.25))
	for x in S:
		for y in [0, 32]:
			img.set_pixel(x, y, stone.lightened(0.2))
			img.set_pixel(x, y + 1, stone.darkened(0.35))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("deco", [stone, lit])
	return Tex._finish_far(img)


## Megablock: big prefabricated panels, slit windows, a glowing level marker.
static func megablock(rng: RandomNumberGenerator, panel: Color, accent: Color, lit: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, panel, 0.03, 0.2)
	for y in S:
		for x in S:
			if x % 16 == 0 or y % 16 == 0:
				Tex._dim(img, x, y, -0.45)
			elif x % 16 == 1 or y % 16 == 1:
				Tex._dim(img, x, y, 0.08)
	for py in 4:
		for px in 4:
			if (px + py) % 4 == 3:
				continue
			_pane(img, rng, px * 16 + 4, py * 16 + 6, 9, 3, lit, rng.randf() < 0.2)
	for x in range(2, 30):
		img.set_pixel(x, 62, _glow(accent))
	_streaks(img, rng, 14)
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("megablock", [panel, accent, lit])
	return Tex._finish_far(img)


## Hotel: dense, regular, mostly lit, with balcony rails.
static func hotel(rng: RandomNumberGenerator, wall: Color, lit: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, wall, 0.02, 0.1)
	for fy in 4:
		for fx in 4:
			var ox := fx * 16 + 3
			var oy := fy * 16 + 3
			var tone := lit if rng.randf() < 0.75 else Color(0.5, 0.7, 1.0)
			_pane(img, rng, ox, oy, 10, 8, tone, rng.randf() < 0.28)
			for x in range(-1, 12):
				img.set_pixel(ox + x, oy + 9, wall.lightened(0.2))       # balcony slab
				if x % 2 == 0:
					img.set_pixel(ox + x, oy + 8, wall.darkened(0.5))    # rail
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("hotel", [wall, lit])
	return Tex._finish_far(img)


# --- residential and mixed -----------------------------------------------------

## Tenement: balconies, air conditioners, washing, and windows lit every colour.
static func tenement(rng: RandomNumberGenerator, wall: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, wall, 0.035, 0.28)
	var lights := [Color(1.0, 0.82, 0.5), Color(0.55, 0.75, 1.0), Color(1.0, 0.55, 0.7), Color(0.75, 1.0, 0.7)]
	for wy in 2:
		for wx in 2:
			var ox := wx * 32 + 5
			var oy := wy * 32 + 6
			_pane(img, rng, ox, oy, 12, 13, lights[rng.randi() % lights.size()], rng.randf() < 0.26)
			_pane(img, rng, ox + 15, oy + 2, 7, 9, lights[rng.randi() % lights.size()], rng.randf() < 0.16)
			for x in range(-2, 25):                                       # balcony
				img.set_pixel(ox + x, oy + 15, wall.lightened(0.18))
				img.set_pixel(ox + x, oy + 16, wall.darkened(0.45))
				if x % 3 == 0:
					img.set_pixel(ox + x, oy + 13, wall.darkened(0.55))
					img.set_pixel(ox + x, oy + 14, wall.darkened(0.55))
			if rng.randf() < 0.6:                                         # air conditioner
				img.fill_rect(Rect2i(ox + 15, oy + 12, 7, 4), Color(0.5, 0.5, 0.52))
				img.fill_rect(Rect2i(ox + 16, oy + 13, 5, 2), Color(0.2, 0.2, 0.22))
			if rng.randf() < 0.5:                                         # washing on the rail
				for i in 4:
					img.fill_rect(Rect2i(ox + 1 + i * 3, oy + 17, 2, 3), Color.from_hsv(rng.randf(), 0.45, 0.7))
	for y in S:
		img.set_pixel(1, y, wall.darkened(0.5))                          # drainpipe
		img.set_pixel(2, y, wall.lightened(0.1))
	_streaks(img, rng, 22, -0.22)
	if Tex.Hd.size() > 0:   # repainted (textures_hd.gd); the painting above keeps the random numbers in order
		return Tex.Hd.cached("tenement", [wall])
	return Tex._finish_far(img)


## Brick, with tall narrow windows under pale lintels.
static func brick(rng: RandomNumberGenerator, clay: Color, lit: Color) -> ImageTexture:
	var img := _img()
	for y in S:
		var course := y / 4
		for x in S:
			var c := Tex._noisy(rng, clay, 0.04)
			var bx := (x + (4 if course % 2 == 0 else 0)) % 8
			if y % 4 == 0 or bx == 0:
				c = clay.darkened(0.5)                                    # mortar
			elif rng.randf() < 0.08:
				c = c.darkened(0.2)
			img.set_pixel(x, y, c)
	for wy in 2:
		for wx in 4:
			var ox := wx * 16 + 5
			var oy := wy * 32 + 8
			_pane(img, rng, ox, oy, 6, 16, lit, rng.randf() < 0.2)
			img.fill_rect(Rect2i(ox - 1, oy - 2, 8, 2), Color(0.6, 0.58, 0.52))   # lintel
			img.fill_rect(Rect2i(ox - 1, oy + 16, 8, 1), Color(0.5, 0.48, 0.44))  # sill
			for x in 6:
				img.set_pixel(ox + x, oy + 8, clay.darkened(0.6))                 # sash bar
	_streaks(img, rng, 10)
	if Tex.Hd.size() > 0:   # repainted (textures_hd.gd); the painting above keeps the random numbers in order
		return Tex.Hd.cached("brick", [clay, lit])
	return Tex._finish_far(img)


## Brutalist concrete: board-marked, with small windows set deep under heavy ribs.
static func brutalist(rng: RandomNumberGenerator, concrete: Color, lit: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, concrete, 0.03, 0.25)
	for y in S:
		for x in S:
			if y % 4 == 0:
				Tex._dim(img, x, y, -0.12)                               # board marks
	for floor_i in 2:
		var oy := floor_i * 32
		for x in S:
			for y in range(oy, oy + 6):                                   # projecting rib
				img.set_pixel(x, y, concrete.lightened(0.14 - 0.03 * float(y - oy)))
			img.set_pixel(x, oy + 6, concrete.darkened(0.55))
			img.set_pixel(x, oy + 7, concrete.darkened(0.35))
		for bay in 4:
			var ox := bay * 16 + 4
			img.fill_rect(Rect2i(ox - 1, oy + 12, 10, 12), concrete.darkened(0.45))   # deep reveal
			_pane(img, rng, ox, oy + 14, 8, 9, lit, rng.randf() < 0.18)
	_streaks(img, rng, 26, -0.25)
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("brutalist", [concrete, lit])
	return Tex._finish_far(img)


## Mismatched panels, corrugated sheet and tarpaulin: a building patched for decades.
static func patchwork(rng: RandomNumberGenerator, lit: Color) -> ImageTexture:
	var img := _img()
	for py in 4:
		for px in 4:
			var kind := rng.randi() % 4
			var c: Color = [Color(0.28, 0.26, 0.24), Color(0.22, 0.28, 0.30), Color(0.34, 0.22, 0.16), Color(0.18, 0.2, 0.24)][kind]
			for y in 16:
				for x in 16:
					var p: Color = Tex._noisy(rng, c, 0.04)
					if kind == 0 and x % 2 == 0:
						p = p.darkened(0.25)                              # corrugated
					if x == 0 or y == 0:
						p = p.darkened(0.5)
					img.set_pixel(px * 16 + x, py * 16 + y, p)
			if rng.randf() < 0.3:
				_pane(img, rng, px * 16 + 4, py * 16 + 4, 8, 7, lit, rng.randf() < 0.5)
			elif rng.randf() < 0.25:                                      # tarpaulin
				img.fill_rect(Rect2i(px * 16 + 2, py * 16 + 3, 12, 10), Color.from_hsv(rng.randf(), 0.5, 0.45))
	_streaks(img, rng, 30, -0.25)
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("patchwork", [lit])
	return Tex._finish_far(img)


# --- waterfront and industry ---------------------------------------------------

## Corrugated shed wall: ribs, rust, a hazard band, a few wired-glass windows.
static func industrial(rng: RandomNumberGenerator, sheet: Color) -> ImageTexture:
	var img := _img()
	var rust := Tex._blotch(rng, 6)
	for y in S:
		for x in S:
			var c := Tex._noisy(rng, sheet, 0.03)
			if x % 4 == 0:
				c = c.darkened(0.35)
			elif x % 4 == 1:
				c = c.lightened(0.1)
			if rust[y * S + x] > 0.68:
				c = c.lerp(Color(0.38, 0.18, 0.08), minf(1.0, (rust[y * S + x] - 0.68) * 5.0))
			img.set_pixel(x, y, c)
	for x in S:
		for y in range(56, 62):                                           # hazard stripes
			img.set_pixel(x, y, Color(0.75, 0.6, 0.05) if (x + y) % 8 < 4 else Color(0.06, 0.06, 0.07))
	for bay in 2:
		var ox := bay * 32 + 8
		_pane(img, rng, ox, 8, 16, 8, Color(0.9, 0.95, 1.0), rng.randf() < 0.25, Color(0.1, 0.12, 0.13))
		for x in range(0, 16, 4):
			for y in 8:
				img.set_pixel(ox + x, 8 + y, Color(0.03, 0.03, 0.04))    # glazing bars
	_streaks(img, rng, 30, -0.3)
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("industrial", [sheet])
	return Tex._finish_far(img)


## Server hall: blank ribbed panels, louvres, and rows of status LEDs.
static func datacentre(rng: RandomNumberGenerator, panel: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, panel, 0.02, 0.1)
	for y in S:
		for x in S:
			if x % 32 == 0 or y % 32 == 0:
				Tex._dim(img, x, y, -0.5)
			elif y % 4 == 0:
				Tex._dim(img, x, y, -0.1)
	for bay in 2:
		for floor_i in 2:
			var ox := bay * 32 + 4
			var oy := floor_i * 32 + 6
			for y in range(0, 10, 2):                                     # louvre
				img.fill_rect(Rect2i(ox, oy + y, 14, 1), panel.darkened(0.6))
				img.fill_rect(Rect2i(ox, oy + y + 1, 14, 1), panel.lightened(0.12))
			for i in 8:                                                   # LEDs
				var led: Color = [Color(0.2, 1.0, 0.4), Color(0.2, 1.0, 0.4), Color(1.0, 0.7, 0.1), Color(1.0, 0.15, 0.1)][rng.randi() % 4]
				if rng.randf() < 0.8:
					img.set_pixel(ox + 16 + (i % 4) * 3, oy + 20 + (i / 4) * 3, _glow(led))
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("datacentre", [panel])
	return Tex._finish_far(img)


## Storage block: steel roller doors and stencilled bay numbers.
static func warehouse(rng: RandomNumberGenerator, wall: Color, door: Color) -> ImageTexture:
	var img := _img()
	_fill(img, rng, wall, 0.03, 0.25)
	for bay in 2:
		var ox := bay * 32 + 5
		for y in range(26, S):
			for x in 22:
				var c := Tex._noisy(rng, door, 0.03)
				if y % 3 == 0:
					c = c.darkened(0.35)                                  # roller slats
				img.set_pixel(ox + x, y, c)
		img.fill_rect(Rect2i(ox - 1, 24, 24, 2), wall.lightened(0.2))
		for g in 3:                                                       # stencilled number
			if rng.randf() < 0.7:
				img.fill_rect(Rect2i(ox + 4 + g * 5, 12, 3, 6), Color(0.8, 0.75, 0.2))
		img.set_pixel(ox + 11, 21, _glow(Color(1.0, 0.25, 0.15)))          # warning lamp
	for x in S:
		img.set_pixel(x, 0, wall.lightened(0.15))
		img.set_pixel(x, 1, wall.darkened(0.4))
	_streaks(img, rng, 24, -0.25)
	if Tex.Hd.size() > 0:   # repainted (facades_hd.gd); the painting above keeps the random numbers in order
		return FHd.cached("warehouse", [wall, door])
	return Tex._finish_far(img)


# --- the full set ---------------------------------------------------------------

## Every facade, as {"name", "tex", "zones"}.
static func all(rng: RandomNumberGenerator) -> Array:
	var warm := Color(1.0, 0.84, 0.52)
	var cool := Color(0.6, 0.9, 1.0)
	var out: Array = []
	var add := func(name: String, tex: ImageTexture, zones: Array) -> void:
		out.append({"name": name, "tex": tex, "zones": zones})
	add.call("Curtain wall, blue", curtain(rng, Color(0.06, 0.08, 0.10), cool), ["core"])
	add.call("Curtain wall, bronze", curtain(rng, Color(0.12, 0.10, 0.08), warm), ["core"])
	add.call("Steel fins", fins(rng, Color(0.38, 0.39, 0.40), cool), ["core"])
	add.call("Bronze fins", fins(rng, Color(0.36, 0.30, 0.23), warm), ["core", "mid"])
	add.call("Corporate, magenta", corporate(rng, Color(0.10, 0.10, 0.13), Color(1.0, 0.2, 0.6)), ["core"])
	add.call("Corporate, cyan", corporate(rng, Color(0.08, 0.11, 0.13), Color(0.2, 0.95, 1.0)), ["core"])
	add.call("Braced glass", braced(rng, Color(0.06, 0.10, 0.13), Color(0.5, 0.52, 0.56), cool), ["core"])
	add.call("Neon frames, violet", neon_frames(rng, Color(0.14, 0.13, 0.13), Color(0.65, 0.35, 1.0), warm), ["core", "mid"])
	add.call("Neon frames, green", neon_frames(rng, Color(0.12, 0.13, 0.12), Color(0.3, 0.95, 0.7), cool), ["mid"])
	add.call("Screen wall", screens(rng), ["core"])
	add.call("Deco stone", deco(rng, Color(0.40, 0.36, 0.30), warm), ["core", "mid"])
	add.call("Megablock, grey", megablock(rng, Color(0.27, 0.27, 0.27), Color(1.0, 0.65, 0.1), cool), ["core", "mid"])
	add.call("Megablock, rust", megablock(rng, Color(0.32, 0.22, 0.18), Color(0.2, 0.95, 1.0), warm), ["mid", "dock"])
	add.call("Hotel", hotel(rng, Color(0.24, 0.21, 0.19), warm), ["core", "mid"])
	add.call("Tenement, green", tenement(rng, Color(0.25, 0.27, 0.25)), ["mid"])
	add.call("Tenement, ochre", tenement(rng, Color(0.33, 0.29, 0.23)), ["mid"])
	add.call("Brick", brick(rng, Color(0.32, 0.19, 0.15), warm), ["mid"])
	add.call("Brutalist", brutalist(rng, Color(0.34, 0.33, 0.34), warm), ["mid", "dock"])
	add.call("Patchwork", patchwork(rng, warm), ["mid", "dock"])
	add.call("Corrugated shed", industrial(rng, Color(0.31, 0.32, 0.32)), ["dock"])
	add.call("Rusted shed", industrial(rng, Color(0.36, 0.26, 0.2)), ["dock"])
	add.call("Server hall", datacentre(rng, Color(0.19, 0.2, 0.21)), ["dock", "core"])
	add.call("Warehouse", warehouse(rng, Color(0.30, 0.29, 0.28), Color(0.24, 0.27, 0.29)), ["dock"])
	return out
