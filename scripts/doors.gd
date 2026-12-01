extends RefCounted
## Doors: the painted leaves and the frame round them, for every door that is used as a way in or out
## (home street doors, the door out of a bought home, the penthouse lift and tube, Harbour Tower's street door).
## A door is a thin solid leaf carrying one of these textures (the caller makes it, since it is the usable body)
## plus `frame()`: jambs, lintel, threshold and a lit bar in the home's trim colour.
## Textures are 256 x 512, painted once per (kind, trim) and kept; no random numbers are drawn from anyone's RNG
## (the grain is a hash of the pixel), so adding a door moves nothing.

const W := 256
const H := 512

static var _kept := {}


## "flat": a steel apartment door (wired-glass light, two panels, lever, keypad, kick plate).
## "lift": a pair of brushed sliding doors with a floor indicator.
static func leaf(kind: String, trim: Color) -> ImageTexture:
	var key := "%s %s" % [kind, trim.to_html(false)]
	if _kept.has(key):
		return _kept[key]
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	if kind == "lift":
		_paint_lift(img, trim)
	else:
		_paint_flat(img, trim)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_kept[key] = tex
	return tex


## Plain brushed steel for frames.
static func steel() -> ImageTexture:
	if _kept.has("steel"):
		return _kept["steel"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	_brushed(img, Rect2i(0, 0, 64, 64), Color(0.30, 0.32, 0.36), 0.05, true)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_kept["steel"] = tex
	return tex


## Plain white, for the lit bar (tinted to the trim colour by its material).
static func white() -> ImageTexture:
	if not _kept.has("white"):
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		_kept["white"] = ImageTexture.create_from_image(img)
	return _kept["white"]


## The frame round a leaf. `box` is Callable(pos: Vector3, size: Vector3, material) (not solid);
## `metal` and `lamp` are the caller's materials (steel(), and white() self-lit in the trim colour).
## `foot` is the middle of the threshold, `thin_x` true when the door is thin along x (it faces along x),
## `width` / `height` the leaf's, `depth` how deep the frame is, `out` how far the frame stands proud each side.
static func frame(box: Callable, metal, lamp, foot: Vector3, thin_x: bool, width: float, height: float, depth: float, jamb := 0.14, head := 0.24) -> void:
	var across := Vector3(0, 0, 1) if thin_x else Vector3(1, 0, 0)
	var thick := Vector3(depth, 0, 0) if thin_x else Vector3(0, 0, depth)
	for side in [-1.0, 1.0]:
		box.call(foot + across * side * (width + jamb) * 0.5 + Vector3(0, (height + head) * 0.5, 0),
			across.abs() * jamb + thick + Vector3(0, height + head, 0), metal)
	box.call(foot + Vector3(0, height + head * 0.5, 0), across * width + thick + Vector3(0, head, 0), metal)
	box.call(foot + Vector3(0, 0.02, 0), across * width + thick * 1.15 + Vector3(0, 0.04, 0), metal)
	# The casing (detail pass round 2): a narrower architrave stepped out past the jambs, and a drip cap over the head
	# that sticks out past both, so the frame has a profile instead of three flat bars.
	var arch := jamb * 0.55
	for side in [-1.0, 1.0]:
		box.call(foot + across * side * (width * 0.5 + jamb + arch * 0.5) + Vector3(0, (height + head) * 0.5, 0),
			across.abs() * arch + thick * 1.3 + Vector3(0, height + head, 0), metal)
	box.call(foot + Vector3(0, height + head + 0.04, 0), across * (width + 2.0 * (jamb + arch) + 0.12) + thick * 1.45 + Vector3(0, 0.08, 0), metal)
	if lamp != null:
		# A lit bar let into the lintel, standing a finger proud so it shows from both sides.
		box.call(foot + Vector3(0, height + head * 0.5, 0), across * width * 0.55 + thick * 1.08 + Vector3(0, head * 0.3, 0), lamp)


# --- painting ----------------------------------------------------------------------------------

static func _grain(x: int, y: int) -> float:
	var n := sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453
	return n - floorf(n)


static func _brushed(img: Image, r: Rect2i, base: Color, amount: float, vertical: bool) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var line := _grain(x, 7) if vertical else _grain(3, y)
			var speck := _grain(x, y)
			var c := base.lightened((line - 0.5) * amount * 1.6 + (speck - 0.5) * amount * 0.5) if line > 0.5 \
				else base.darkened((0.5 - line) * amount * 1.6 - (speck - 0.5) * amount * 0.5)
			c.a = 1.0
			img.set_pixel(x, y, c)


## A raised (or, with `sunk`, recessed) edge: light from the top-left.
static func _bevel(img: Image, r: Rect2i, base: Color, t: int, sunk := false) -> void:
	var hi := base.lightened(0.28)
	var lo := base.darkened(0.5)
	if sunk:
		var swap := hi
		hi = lo
		lo = swap
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, t), hi)
	img.fill_rect(Rect2i(r.position.x, r.position.y, t, r.size.y), hi)
	img.fill_rect(Rect2i(r.position.x, r.end.y - t, r.size.x, t), lo)
	img.fill_rect(Rect2i(r.end.x - t, r.position.y, t, r.size.y), lo)


## Dirt gathered toward the bottom and in streaks, so the door has been in the rain.
static func _weather(img: Image, r: Rect2i, strength: float) -> void:
	for y in range(r.position.y, r.end.y):
		var low := pow(float(y - r.position.y) / float(r.size.y), 3.0)
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var streak := maxf(_grain(x / 3, 11) - 0.72, 0.0) * 2.2 * (0.4 + 0.6 * _grain(x / 3, y / 40))
			var d := strength * (low * 0.5 + streak * 0.6)
			img.set_pixel(x, y, Color(c.r * (1.0 - d), c.g * (1.0 - d * 0.95), c.b * (1.0 - d * 0.85), 1.0))


static func _lit(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)    # alpha 0 = self-lit in the surface shader


static func _paint_flat(img: Image, trim: Color) -> void:
	var base := Color(0.17, 0.20, 0.24).lerp(trim, 0.10)
	_brushed(img, Rect2i(0, 0, W, H), base, 0.035, true)
	_bevel(img, Rect2i(0, 0, W, H), base, 4)
	# Wired-glass light, warm from the hall behind.
	var win := Rect2i(60, 44, 136, 104)
	img.fill_rect(win.grow(8), base.darkened(0.45))
	_bevel(img, win.grow(8), base, 3, true)
	for y in range(win.position.y, win.end.y):
		for x in range(win.position.x, win.end.x):
			var fall := 1.0 - 0.45 * float(y - win.position.y) / float(win.size.y)
			var wire := ((x - win.position.x) % 17 == 0) or ((y - win.position.y) % 17 == 0)
			var glass := Color(0.50, 0.38, 0.22) * fall * (0.55 if wire else 1.0) * (0.9 + 0.2 * _grain(x / 6, y / 6))
			img.set_pixel(x, y, _lit(glass))
	img.fill_rect(Rect2i(win.position.x + win.size.x / 2 - 2, win.position.y, 4, win.size.y), base.darkened(0.3))
	# Number plate.
	var plate := Rect2i(104, 164, 48, 18)
	img.fill_rect(plate, Color(0.55, 0.45, 0.24))
	_bevel(img, plate, Color(0.55, 0.45, 0.24), 2)
	for i in 3:
		img.fill_rect(Rect2i(112 + i * 12, 169, 7, 8), Color(0.16, 0.13, 0.08))
	# Two recessed panels.
	for top in [198, 322]:
		var panel := Rect2i(36, top, 184, 108)
		_brushed(img, panel, base.darkened(0.16), 0.03, true)
		_bevel(img, panel, base, 4, true)
		_bevel(img, panel.grow(-10), base.darkened(0.16), 2)
	# Kick plate with rivets.
	var kick := Rect2i(14, 448, 228, 52)
	_brushed(img, kick, Color(0.36, 0.38, 0.41), 0.07, false)
	_bevel(img, kick, Color(0.36, 0.38, 0.41), 2)
	for cx in [24, 128, 232 - 4]:
		for cy in [456, 488]:
			img.fill_rect(Rect2i(cx, cy, 5, 5), Color(0.5, 0.52, 0.55))
			img.fill_rect(Rect2i(cx + 3, cy + 3, 2, 2), Color(0.12, 0.13, 0.15))
	# Lock plate, lever and keypad on the right.
	var lock := Rect2i(212, 250, 22, 70)
	_brushed(img, lock, Color(0.42, 0.44, 0.47), 0.06, true)
	_bevel(img, lock, Color(0.42, 0.44, 0.47), 2)
	img.fill_rect(Rect2i(176, 280, 50, 5), Color(0.06, 0.07, 0.08))         # the lever's shadow
	img.fill_rect(Rect2i(174, 270, 52, 10), Color(0.58, 0.60, 0.63))
	img.fill_rect(Rect2i(174, 270, 52, 3), Color(0.80, 0.82, 0.85))
	img.fill_rect(Rect2i(219, 300, 8, 8), Color(0.10, 0.10, 0.12))          # keyhole
	var pad := Rect2i(206, 196, 30, 44)
	img.fill_rect(pad, Color(0.07, 0.08, 0.10))
	_bevel(img, pad, Color(0.2, 0.22, 0.25), 2)
	img.fill_rect(Rect2i(211, 201, 20, 7), _lit(trim))
	for r in 3:
		for c in 3:
			img.fill_rect(Rect2i(211 + c * 7, 213 + r * 8, 5, 5), Color(0.26, 0.28, 0.32))
	# Hinges on the left.
	for hy in [70, 250, 430]:
		img.fill_rect(Rect2i(4, hy, 9, 30), Color(0.44, 0.46, 0.49))
		img.fill_rect(Rect2i(4, hy + 14, 9, 2), Color(0.12, 0.13, 0.15))
	_weather(img, Rect2i(0, 0, W, H), 0.55)


static func _paint_lift(img: Image, trim: Color) -> void:
	var base := Color(0.34, 0.36, 0.40)
	# Header with the floor indicator.
	var head := Rect2i(0, 0, W, 58)
	_brushed(img, head, Color(0.13, 0.14, 0.17), 0.03, false)
	_bevel(img, head, Color(0.13, 0.14, 0.17), 3)
	var show := Rect2i(84, 16, 88, 26)
	img.fill_rect(show.grow(3), Color(0.03, 0.03, 0.04))
	img.fill_rect(show, _lit(trim.darkened(0.55)))
	for i in 5:   # a row of segments, the middle ones brightest: the car is on its way
		img.fill_rect(Rect2i(92 + i * 15, 22, 10, 14), _lit(trim if i == 2 else trim.darkened(0.3 if absi(i - 2) == 1 else 0.6)))
	for ax in [40, 206]:   # up and down arrows
		for k in 6:
			img.fill_rect(Rect2i(ax + k, 34 - k * 2 if ax == 40 else 22 + k * 2, 12 - k * 2, 2), _lit(trim.darkened(0.2)))
	# Two leaves.
	for side in 2:
		var leaf_r := Rect2i(side * 128, 58, 128, H - 58)
		_brushed(img, leaf_r, base, 0.06, true)
		_bevel(img, leaf_r, base, 3)
		var inset := Rect2i(leaf_r.position.x + 18, 96, 92, 250)
		_brushed(img, inset, base.darkened(0.12), 0.05, true)
		_bevel(img, inset, base, 3, true)
	# The seam, a rubber edge with a highlight each side.
	img.fill_rect(Rect2i(125, 58, 6, H - 58), Color(0.03, 0.03, 0.04))
	img.fill_rect(Rect2i(122, 58, 2, H - 58), base.lightened(0.3))
	img.fill_rect(Rect2i(132, 58, 2, H - 58), base.darkened(0.3))
	# Hand rail band and kick strip.
	var band := Rect2i(0, 372, W, 16)
	_brushed(img, band, Color(0.50, 0.52, 0.55), 0.05, false)
	_bevel(img, band, Color(0.50, 0.52, 0.55), 2)
	var kick := Rect2i(0, 470, W, 42)
	_brushed(img, kick, Color(0.20, 0.21, 0.24), 0.06, false)
	for sx in range(0, W, 24):   # hazard chevrons, dull
		for k in 12:
			img.fill_rect(Rect2i(sx + k, 476 + k * 2, 10, 2), Color(0.62, 0.50, 0.14))
	_weather(img, Rect2i(0, 58, W, H - 58), 0.45)
