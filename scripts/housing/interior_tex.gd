extends RefCounted
## The interiors' textures (walls, floors, furniture materials) and what is seen out of the windows.
## Painted at 512 px (256 for cloth and small things) for the clean, smooth-filtered picture, where the old
## 64 px ones showed as blur. Every painter is seeded from its own name: nothing is drawn from a shared RNG.
## Painting is slow in GDScript, so results are kept in user://texcache/interior/ until this script changes.

const CACHE := "user://texcache/interior/"

## Metres one tile covers on a wall, floor or ceiling (the shell is mapped in the world, see build.gd `_mat`).
const METRES := {
	"plaster": 3.0, "dark": 3.0, "concrete": 3.0, "metal": 2.0, "wood_floor": 2.4, "wood_dark_floor": 2.4, "tile": 2.0,
	"stone": 2.4, "rust": 2.0, "graff": 4.0, "tower_a": 24.0, "tower_b": 24.0,
}

static var _stamp := ""
static var _mem := {}


static func metres(key: String) -> float:
	return float(METRES.get(key, 1.5))


## `kind` is a painter below without its underscore; `col` its base colour.
static func get_tex(name: String, kind: String, col := Color.WHITE) -> ImageTexture:
	if _mem.has(name):
		return _mem[name]
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/housing/interior_tex.gd")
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
		var img: Image = _paint(name, kind, col)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
		DirAccess.make_dir_recursive_absolute(CACHE)
		ResourceSaver.save(tex, path)
	_mem[name] = tex
	return tex


static func _paint(name: String, kind: String, col: Color) -> Image:
	var seed_n := absi(name.hash()) % 100000
	match kind:
		"plaster": return _plaster(seed_n, col)
		"concrete": return _concrete(seed_n, col)
		"metal": return _metal(seed_n, col)
		"planks": return _planks(seed_n, col, 16)
		"grain": return _planks(seed_n, col, 0)
		"tile": return _tile(seed_n, col)
		"stone": return _stone(seed_n, col)
		"rust": return _rust(seed_n, col)
		"plastic": return _plastic(seed_n, col)
		"fabric": return _fabric(seed_n, col, 0.08)
		"sheet": return _fabric(seed_n, col, 0.22)
		"plant": return _plant(seed_n, col)
		"glass": return _glass(seed_n, col)
		"cabinet": return _cabinet(col)
		"tower": return _tower(seed_n, col)
		"backdrop": return _backdrop(seed_n, name)
		"streak": return _streak()
		"wear": return _wear(seed_n)
		"flyers": return _flyers(seed_n)
	return _plastic(seed_n, col)


# --- kit ----------------------------------------------------------------------------------------

## Tiling noise as bytes (0..255), S x S.
static func _noise(S: int, seed_n: int, freq: float, octaves := 3, cellular := false) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_n
	n.frequency = freq
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_octaves = octaves
	if cellular:
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	var img := n.get_seamless_image(S, S, false, false, 0.2)
	img.convert(Image.FORMAT_L8)
	return img.get_data()


static func _h(a: int, b: int) -> float:
	var n := sin(float(a) * 127.1 + float(b) * 311.7) * 43758.5453
	return n - floorf(n)


## Base colour times a shade per pixel (1 = the base), optionally mixed toward `alt` by `mask` (0..1) first.
static func _bake(S: int, col: Color, sh: PackedFloat32Array, alt := Color.BLACK, mask := PackedFloat32Array()) -> Image:
	var out := PackedByteArray()
	out.resize(S * S * 4)
	var use_mask := mask.size() == S * S
	for i in S * S:
		var r := col.r
		var g := col.g
		var b := col.b
		if use_mask:
			var m := mask[i]
			r += (alt.r - r) * m
			g += (alt.g - g) * m
			b += (alt.b - b) * m
		var k := sh[i]
		out[i * 4] = clampi(int(r * k * 255.0), 0, 255)
		out[i * 4 + 1] = clampi(int(g * k * 255.0), 0, 255)
		out[i * 4 + 2] = clampi(int(b * k * 255.0), 0, 255)
		out[i * 4 + 3] = 255
	return Image.create_from_data(S, S, false, Image.FORMAT_RGBA8, out)


static func _field(S: int, v := 1.0) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(S * S)
	a.fill(v)
	return a


# --- walls and floors ---------------------------------------------------------------------------

static func _plaster(seed_n: int, col: Color) -> Image:
	var S := 512
	var fine := _noise(S, seed_n, 0.09, 2)
	var broad := _noise(S, seed_n + 1, 0.008, 3)
	var sh := _field(S)
	for y in S:
		for x in S:
			var i := y * S + x
			# Fine tooth of the roller, soft clouds of uneven paint, faint vertical roller lanes.
			var k := 1.0 + (fine[i] / 255.0 - 0.5) * 0.06 + (broad[i] / 255.0 - 0.5) * 0.11 + (_h(x / 9, 5) - 0.5) * 0.012
			# The tile's bottom edge lies on the floor (the shell is mapped from the floor up): the wall is a
			# little darker and scuffed in its lowest hand's breadth.
			var low := float(y - (S - 60)) / 60.0
			if low > 0.0:
				k *= 1.0 - 0.1 * low * low - (0.04 if fine[i] > 190 and low > 0.5 else 0.0)
			sh[i] = k
	return _bake(S, col, sh)


static func _concrete(seed_n: int, col: Color) -> Image:
	var S := 512
	var fine := _noise(S, seed_n, 0.12, 2)
	var broad := _noise(S, seed_n + 1, 0.007, 4)
	var sh := _field(S)
	var half := S / 2
	for y in S:
		for x in S:
			var i := y * S + x
			var k := 1.0 + (fine[i] / 255.0 - 0.5) * 0.09 + (broad[i] / 255.0 - 0.5) * 0.2
			if fine[i] > 205:
				k *= 0.84      # pores
			# Formwork: a panel joint every half tile, a shadow line with a lit lip under it.
			var jx := x % half
			var jy := y % half
			if jx < 2 or jy < 2:
				k *= 0.7
			elif jx == 2 or jy == 2:
				k *= 1.08
			# Tie holes, four to a panel.
			var hx := absi((jx + half / 4) % (half / 2) - half / 4)
			var hy := absi((jy + half / 4) % (half / 2) - half / 4)
			var d := hx * hx + hy * hy
			if d < 30:
				k *= 0.55
			elif d < 56:
				k *= 1.06 if (jx + half / 4) % (half / 2) < half / 4 else 0.9
			sh[i] = k
	return _bake(S, col, sh)


static func _metal(seed_n: int, col: Color) -> Image:
	var S := 512
	var broad := _noise(S, seed_n, 0.006, 3)
	var sh := _field(S)
	var half := S / 2
	for y in S:
		var row := (_h(y, 3) - 0.5) * 0.07 + (_h(y / 3, 9) - 0.5) * 0.04      # brushed along the sheet
		for x in S:
			var i := y * S + x
			var k := 1.0 + row + (broad[i] / 255.0 - 0.5) * 0.14
			var jx := x % half
			var jy := y % half
			if jx < 2 or jy < 2:
				k *= 0.55
			elif jx == 2 or jy == 2:
				k *= 1.2
			# A screw head in each corner of a sheet.
			var cx := mini(jx, half - jx) - 14
			var cy := mini(jy, half - jy) - 14
			var d := cx * cx + cy * cy
			if d < 14:
				k *= 0.6 if (cx + cy) > 0 else 1.3
			sh[i] = k
	return _bake(S, col, sh)


## Floorboards, `boards` to a tile; with 0 it is one unbroken piece of timber, for furniture.
static func _planks(seed_n: int, col: Color, boards: int) -> Image:
	var S := 512
	var board := S / boards if boards > 0 else S * 4
	var grain := FastNoiseLite.new()
	grain.seed = seed_n
	grain.frequency = 0.05
	var sh := _field(S)
	var warm := _field(S, 0.0)
	for x in S:
		var b := x / board
		var bx := x % board
		var joint := int(_h(b, 17) * float(S))
		for y in S:
			var i := y * S + x
			var seg := (y + joint) / (S / 2) + b * 7
			var tone := (_h(seg, 23) - 0.5) * 0.22
			# Long grain: noise stretched along the board, with the odd darker figure line.
			var g := grain.get_noise_2d(float(x) * 3.0 + float(seg) * 90.0, float(y) * 0.22)
			var k := 1.0 + tone + g * 0.1
			if absf(g) < 0.03:
				k *= 0.9
			if boards > 0:
				if bx == 0:
					k *= 0.42
				elif bx == 1:
					k *= 1.12
				var jy := (y + joint) % (S / 2)
				if jy < 2:
					k *= 0.5
				elif jy == 2:
					k *= 1.1
			sh[i] = k
			warm[i] = (_h(seg, 31) - 0.5) * 0.5 + 0.5
	# Boards differ a little in colour as well as in tone.
	return _bake(S, col, sh, Color(col.r * 1.08, col.g * 0.96, col.b * 0.84), warm)


static func _tile(seed_n: int, col: Color) -> Image:
	var S := 512
	var ts := S / 4
	var broad := _noise(S, seed_n, 0.01, 2)
	var sh := _field(S)
	var grout := _field(S, 0.0)
	for y in S:
		for x in S:
			var i := y * S + x
			var tx := x % ts
			var ty := y % ts
			var k := 1.0 + (_h(x / ts + 3, y / ts + 5) - 0.5) * 0.09 + (broad[i] / 255.0 - 0.5) * 0.05
			# A glazed sheen that is strongest toward each tile's upper left.
			k += 0.06 * (1.0 - float(tx + ty) / float(ts * 2))
			if tx < 3 or ty < 3:
				grout[i] = 1.0
				k = 0.8 + (_h(x, y) - 0.5) * 0.1
			elif tx < 6 or ty < 6:
				k *= 1.1
			elif tx > ts - 4 or ty > ts - 4:
				k *= 0.86
			sh[i] = k
	return _bake(S, col, sh, Color(0.34, 0.33, 0.32), grout)


static func _stone(seed_n: int, col: Color) -> Image:
	var S := 512
	var broad := _noise(S, seed_n, 0.006, 4)
	var vein_a := _noise(S, seed_n + 2, 0.007, 4)
	var vein_b := _noise(S, seed_n + 3, 0.016, 3)
	var sh := _field(S)
	var half := S / 2
	for y in S:
		for x in S:
			var i := y * S + x
			var k := 1.0 + (broad[i] / 255.0 - 0.5) * 0.16
			var a := absf(vein_a[i] / 255.0 - 0.5)       # veins run where the noise crosses its middle
			if a < 0.02:
				k *= 0.62 + a * 19.0
			var b := absf(vein_b[i] / 255.0 - 0.5)
			if b < 0.012:
				k *= 0.84 + b * 13.0
			if x % half < 1 or y % half < 1:
				k *= 0.72
			sh[i] = k
	return _bake(S, col, sh)


static func _rust(seed_n: int, col: Color) -> Image:
	var S := 256
	var broad := _noise(S, seed_n, 0.02, 4)
	var fine := _noise(S, seed_n + 1, 0.15, 2)
	var sh := _field(S)
	var eaten := _field(S, 0.0)
	for i in S * S:
		var m := clampf((broad[i] / 255.0 - 0.42) * 5.0, 0.0, 1.0)
		eaten[i] = m
		sh[i] = 1.0 + (fine[i] / 255.0 - 0.5) * (0.1 + m * 0.3)
	return _bake(S, Color(0.34, 0.36, 0.4), sh, col, eaten)


static func _plastic(seed_n: int, col: Color) -> Image:
	var S := 256
	var fine := _noise(S, seed_n, 0.2, 1)
	var broad := _noise(S, seed_n + 1, 0.01, 2)
	var sh := _field(S)
	for i in S * S:
		sh[i] = 1.0 + (fine[i] / 255.0 - 0.5) * 0.03 + (broad[i] / 255.0 - 0.5) * 0.05
	return _bake(S, col, sh)


## Woven cloth; `folds` is how strongly it lies in soft folds (bed sheets) rather than flat.
static func _fabric(seed_n: int, col: Color, folds: float) -> Image:
	var S := 256
	var fine := _noise(S, seed_n, 0.3, 1)
	var broad := _noise(S, seed_n + 1, 0.012, 3)
	var sh := _field(S)
	for y in S:
		for x in S:
			var i := y * S + x
			var over := (((x >> 1) + (y >> 1)) & 1) == 0
			var thread := 0.05 if over else -0.05
			if (x & 1) == 0 and over:
				thread += 0.03
			sh[i] = 1.0 + thread + (fine[i] / 255.0 - 0.5) * 0.08 + (broad[i] / 255.0 - 0.5) * folds
	return _bake(S, col, sh)


static func _plant(seed_n: int, col: Color) -> Image:
	var S := 256
	var cells := _noise(S, seed_n, 0.045, 1, true)
	var broad := _noise(S, seed_n + 1, 0.015, 2)
	var sh := _field(S)
	var young := _field(S, 0.0)
	for i in S * S:
		var c := cells[i] / 255.0          # 0 in the middle of a leaf, high at its edge
		sh[i] = 1.25 - c * 0.95 + (broad[i] / 255.0 - 0.5) * 0.3
		young[i] = clampf(broad[i] / 255.0 * 1.6 - 0.5, 0.0, 1.0)
	return _bake(S, col, sh, Color(col.r * 1.5 + 0.05, col.g * 1.2, col.b * 0.6), young)


static func _glass(seed_n: int, col: Color) -> Image:
	var S := 256
	var broad := _noise(S, seed_n, 0.008, 2)
	var sh := _field(S)
	for y in S:
		for x in S:
			var d := fposmod(float(x + y) / float(S), 1.0)
			var sheen := maxf(0.0, 1.0 - absf(d - 0.35) * 9.0) * 0.16 + maxf(0.0, 1.0 - absf(d - 0.5) * 22.0) * 0.08
			sh[y * S + x] = 0.94 + sheen + (broad[y * S + x] / 255.0 - 0.5) * 0.05
	return _bake(S, col, sh)


## Cupboard fronts: two doors with a recessed panel and a bar handle each.
static func _cabinet(col: Color) -> Image:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(col.darkened(0.35))
	for d in 2:
		var door := Rect2i(d * 128 + 4, 4, 120, 248)
		img.fill_rect(door, col)
		img.fill_rect(Rect2i(door.position, Vector2i(door.size.x, 3)), col.lightened(0.25))
		img.fill_rect(Rect2i(door.position, Vector2i(3, door.size.y)), col.lightened(0.18))
		img.fill_rect(Rect2i(door.position.x, door.end.y - 3, door.size.x, 3), col.darkened(0.4))
		img.fill_rect(Rect2i(door.end.x - 3, door.position.y, 3, door.size.y), col.darkened(0.3))
		var panel := door.grow(-16)
		img.fill_rect(panel, col.darkened(0.14))
		img.fill_rect(Rect2i(panel.position, Vector2i(panel.size.x, 2)), col.darkened(0.45))
		img.fill_rect(Rect2i(panel.position, Vector2i(2, panel.size.y)), col.darkened(0.4))
		img.fill_rect(Rect2i(panel.position.x, panel.end.y - 2, panel.size.x, 2), col.lightened(0.2))
		img.fill_rect(Rect2i(panel.end.x - 2, panel.position.y, 2, panel.size.y), col.lightened(0.15))
		var hx := door.end.x - 14 if d == 0 else door.position.x + 8
		img.fill_rect(Rect2i(hx + 2, 102, 6, 56), col.darkened(0.6))
		img.fill_rect(Rect2i(hx, 100, 6, 56), Color(0.62, 0.66, 0.72))
		img.fill_rect(Rect2i(hx, 100, 2, 56), Color(0.85, 0.88, 0.92))
	return img


# --- out of the window --------------------------------------------------------------------------

## A tower face seen from across the street: 8 floors by 8 bays to a tile, about one window in four lit
## (alpha 0 = self-lit). `col` is the wall colour.
static func _tower(seed_n: int, col: Color) -> Image:
	var S := 512
	var cell := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var fine := _noise(S, seed_n, 0.1, 2)
	for y in S:
		for x in S:
			var k := 1.0 + (fine[y * S + x] / 255.0 - 0.5) * 0.18 - 0.1 * float(y % cell) / float(cell)
			img.set_pixel(x, y, Color(col.r * k, col.g * k, col.b * k, 1.0))
	for fy in 8:
		img.fill_rect(Rect2i(0, fy * cell, S, 3), col.lightened(0.16))       # floor slab edge
		for bx in 8:
			var r := _h(bx + seed_n, fy * 13 + 7)
			var win := Rect2i(bx * cell + 11, fy * cell + 15, 42, 36)
			img.fill_rect(win.grow(2), col.darkened(0.5))
			if r < 0.36:
				var warm := _h(bx * 5 + seed_n, fy + 3) < 0.65
				var lit := Color(1.0, 0.78, 0.46) if warm else Color(0.62, 0.86, 1.0)
				lit = lit * (0.55 + 0.45 * _h(bx + 9, fy + seed_n))
				for wy in win.size.y:
					var fall := 1.0 - 0.35 * float(wy) / float(win.size.y)
					img.fill_rect(Rect2i(win.position.x, win.position.y + wy, win.size.x, 1), Color(lit.r * fall, lit.g * fall, lit.b * fall, 0.0))
				if _h(bx + 21, fy + seed_n) < 0.5:       # a blind part way down
					var drop := 8 + int(_h(bx, fy + 40) * 18.0)
					img.fill_rect(Rect2i(win.position.x, win.position.y, win.size.x, drop), Color(lit.r * 0.5, lit.g * 0.48, lit.b * 0.44, 0.0))
				if _h(bx + 33, fy + seed_n) < 0.3:       # something standing in the room
					img.fill_rect(Rect2i(win.position.x + 6 + int(_h(bx, fy) * 20.0), win.position.y + 16, 9, 20), Color(0.06, 0.05, 0.07, 1.0))
			else:
				img.fill_rect(win, Color(0.035, 0.05, 0.075, 1.0))
				img.fill_rect(Rect2i(win.position.x, win.position.y, win.size.x, 5), Color(0.07, 0.10, 0.15, 1.0))   # sky in the glass
			img.fill_rect(Rect2i(win.position.x + win.size.x / 2 - 1, win.position.y, 2, win.size.y), col.darkened(0.45))
			if _h(bx + 51, fy + seed_n) < 0.22:          # an air-conditioning box under the sill
				var ac := Rect2i(win.position.x + 4, win.end.y + 3, 18, 9)
				img.fill_rect(ac, col.lightened(0.3))
				img.fill_rect(Rect2i(ac.position.x, ac.end.y - 2, ac.size.x, 2), col.darkened(0.5))
	return img


## The far view, painted whole (it is shown self-lit): sky, haze, three ranks of far towers, and the lights of
## the city floor (or the harbour) below the horizon. The name carries the vista: backdrop_<vista>.
static func _backdrop(seed_n: int, name: String) -> Image:
	var vista := name.get_slice("_", 1)
	var S := 512
	var top := Color(0.10, 0.05, 0.16)
	var low := Color(0.78, 0.36, 0.34)
	var ground := Color(0.06, 0.04, 0.09)
	var rise := 1.0          # how tall the far towers stand
	match vista:
		"dock":
			top = Color(0.03, 0.06, 0.12); low = Color(0.16, 0.36, 0.42); ground = Color(0.02, 0.06, 0.10); rise = 0.55
		"crown":
			top = Color(0.09, 0.03, 0.18); low = Color(0.66, 0.2, 0.52); rise = 1.3
		"heights":
			top = Color(0.05, 0.07, 0.17); low = Color(0.36, 0.28, 0.42); rise = 0.7
		"sky":
			top = Color(0.04, 0.03, 0.13); low = Color(0.9, 0.42, 0.5); rise = 0.9
	var horizon := int(S * 0.6)
	var clouds := _noise(S, seed_n, 0.006, 4)
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		var t := clampf(float(y) / float(horizon), 0.0, 1.0)
		var sky := top.lerp(low, pow(t, 2.4))
		for x in S:
			var c := sky
			if y < horizon:
				# Cloud banks lit from below by the city, stretched sideways.
				var cl := clouds[(y * 3 % S) * S + x] / 255.0
				c = sky.lerp(low, clampf((cl - 0.5) * 1.4, 0.0, 1.0) * (0.15 + 0.5 * t))
			else:
				var deep := float(y - horizon) / float(S - horizon)
				c = low.lerp(ground, clampf(deep * 5.0, 0.0, 1.0)) * (0.5 if deep < 0.2 else 1.0)
				c = ground.lerp(c, clampf(1.0 - deep * 3.0, 0.0, 1.0))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	# Three ranks of towers, the furthest palest; each stands on the horizon.
	for rank in 3:
		var body := low.lerp(ground, 0.45 + rank * 0.25)
		var count := 26 - rank * 5
		for i in count:
			var bw := rng.randi_range(7, 16 + rank * 8)
			var bx := rng.randi_range(-4, S - 4)
			var bh := int(float(rng.randi_range(14, 60 + rank * 46)) * rise)
			if rng.randf() < 0.12:
				bh = int(bh * 1.7)
			var roof := horizon + rank * 5 - bh
			img.fill_rect(Rect2i(bx, roof, bw, bh + 6), body)
			if rng.randf() < 0.3:
				img.fill_rect(Rect2i(bx + bw / 2, roof - rng.randi_range(4, 12), 1, 12), body)      # a mast
				img.set_pixel(clampi(bx + bw / 2, 0, S - 1), maxi(roof - 12, 0), Color(1.0, 0.25, 0.2, 1.0))
			var step := 4 - rank if rank < 2 else 3
			for wy in range(roof + 3, horizon + rank * 5, step):
				for wx in range(bx + 2, bx + bw - 1, 3):
					if wx >= 0 and wx < S and wy >= 0 and rng.randf() < 0.2 + rank * 0.08:
						var lit := Color(1.0, rng.randf_range(0.6, 0.9), rng.randf_range(0.3, 0.7), 1.0) * (0.45 + rank * 0.25)
						lit.a = 1.0
						img.set_pixel(wx, wy, lit)
			if rank == 2 and rng.randf() < 0.25:        # a lit sign on a near tower
				var sign := Color.from_hsv(rng.randf(), 0.75, 1.0)
				img.fill_rect(Rect2i(bx + 2, roof + rng.randi_range(6, 20), maxi(bw - 4, 2), rng.randi_range(3, 7)), sign)
	# Below the horizon: the lights of the streets, thick near the horizon and thinning toward the viewer;
	# over the harbour, long reflections instead.
	for i in 2600:
		var deep := pow(rng.randf(), 2.2)
		var y := horizon + 18 + int(deep * float(S - horizon - 20))
		var x := rng.randi_range(0, S - 1)
		var lit := Color(1.0, rng.randf_range(0.55, 0.9), rng.randf_range(0.25, 0.7), 1.0) * rng.randf_range(0.35, 0.9)
		if rng.randf() < 0.12:
			lit = Color.from_hsv(rng.randf(), 0.7, 0.9)
		lit.a = 1.0
		if vista == "dock":
			img.fill_rect(Rect2i(x, y, rng.randi_range(4, 22), 1), Color(lit.r * 0.5, lit.g * 0.6, lit.b * 0.7, 1.0))
		else:
			img.fill_rect(Rect2i(x, y, 1 + int(deep * 2.5), 1), lit)
	return img


## Water running down the glass: a pale streak, brightest at its head.
static func _streak() -> Image:
	var img := Image.create(8, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var k := 0.2 + 0.8 * pow(float(y) / 63.0, 3.0)
		for x in 8:
			img.set_pixel(x, y, Color(0.42 * k, 0.5 * k, 0.62 * k, 0.0))
	return img


# --- wear (wear.gd) -------------------------------------------------------------------------------
# Multiply decals: rgb is the colour the surface is darkened toward, alpha how much. Laid with wear.gd's multiply
# material, so whatever finish is under them (and its lighting) shows through. One 512 atlas, cells in `WEAR_CELLS`
# (pixels: x, y, w, h); every cell is clear at its edges except where it is meant to tile sideways (scuff, ao).

const WEAR_CELLS := {
	"run": Rect2i(0, 0, 128, 512), "drip": Rect2i(128, 0, 128, 512), "blotch": Rect2i(256, 0, 256, 256),
	"scuff": Rect2i(256, 256, 256, 128), "patch": Rect2i(256, 384, 128, 128), "ao": Rect2i(384, 384, 128, 128),
}


static func _wear(seed_n: int) -> Image:
	var S := 512
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var fine := _noise(S, seed_n, 0.06, 3)
	var broad := _noise(S, seed_n + 7, 0.012, 3)
	# run: grime running down from a ceiling corner or a sill: a dark source at the top, thin runs below it
	var r: Rect2i = WEAR_CELLS["run"]
	var runs: Array = []
	for k in 9:
		runs.append([6.0 + _h(k, seed_n % 97) * 116.0, 2.0 + _h(k, 3) * 7.0, 0.35 + _h(k, 5) * 0.65])
	for y in r.size.y:
		var v := float(y) / float(r.size.y)
		for x in r.size.x:
			var i := y * S + x
			var edge := minf(minf(float(x), float(r.size.x - 1 - x)) / 10.0, 1.0)
			var a := 0.0
			var src := clampf(1.0 - v * 5.0, 0.0, 1.0)
			a = src * src * (0.55 + broad[i] / 255.0 * 0.4) * clampf(1.0 - absf(float(x) - 64.0) / 66.0, 0.0, 1.0)
			for run in runs:
				var dx := absf(float(x) - float(run[0]) - sin(v * 9.0 + float(run[0])) * 2.0)
				var len_v: float = run[2]
				if dx < float(run[1]) and v < len_v:
					var fade := 1.0 - v / len_v
					a = maxf(a, (1.0 - dx / float(run[1])) * fade * 0.75)
			a *= (0.75 + fine[i] / 255.0 * 0.5) * edge
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.32, 0.29, 0.24, clampf(a, 0.0, 1.0)))
	# drip: a wide water stain with a tide-mark edge, rust-yellow
	r = WEAR_CELLS["drip"]
	for y in r.size.y:
		var v := float(y) / float(r.size.y)
		var half := 50.0 * (1.0 - v * 0.75) + (_h(y / 12, 11) - 0.5) * 8.0
		for x in r.size.x:
			var i := y * S + r.position.x + x
			var dx := absf(float(x) - 64.0 - sin(v * 6.0) * 6.0)
			var inside := clampf((half - dx) / 6.0, 0.0, 1.0)
			var tide := clampf(1.0 - absf(half - dx - 2.0) / 3.0, 0.0, 1.0)
			var a := inside * (0.3 + broad[i] / 255.0 * 0.25) * (1.0 - v) + tide * 0.45 * (1.0 - v * 0.8)
			a *= 0.8 + fine[i] / 255.0 * 0.4
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.6, 0.48, 0.3, clampf(a, 0.0, 1.0)))
	# blotch: a damp patch / worn floor: soft round, ragged by noise, a darker tide line
	r = WEAR_CELLS["blotch"]
	for y in r.size.y:
		for x in r.size.x:
			var i := (r.position.y + y) * S + r.position.x + x
			var d := Vector2(float(x) - 128.0, float(y) - 128.0).length() / 120.0
			d += (broad[i] / 255.0 - 0.5) * 0.45
			var body := clampf(1.0 - d, 0.0, 1.0)
			var tide := clampf(1.0 - absf(d - 0.82) / 0.07, 0.0, 1.0) * 0.35
			var a := (body * body * 0.75 + tide * body * 2.0) * (0.7 + fine[i] / 255.0 * 0.6)
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.42, 0.4, 0.36, clampf(a, 0.0, 1.0)))
	# scuff: kick marks and dirt along the foot of a wall, thickest at the bottom; tiles sideways
	r = WEAR_CELLS["scuff"]
	for y in r.size.y:
		var v := float(y) / float(r.size.y)
		for x in r.size.x:
			var i := (r.position.y + y) * S + r.position.x + x
			var a := v * v * 0.55 * (0.5 + broad[i] / 255.0)
			var row := int(float(y) / 5.0)
			var mark := _h(row * 31 + x / 23, seed_n % 89)
			if mark > 0.86 and v > 0.25:
				a = maxf(a, 0.55 * v)
			a *= 0.75 + fine[i] / 255.0 * 0.5
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.26, 0.25, 0.24, clampf(a, 0.0, 1.0)))
	# patch: filled and sanded plaster, a faint lighter-than-dirt field in a darker sanded rim
	r = WEAR_CELLS["patch"]
	for y in r.size.y:
		for x in r.size.x:
			var i := (r.position.y + y) * S + r.position.x + x
			var e := minf(minf(float(x), float(r.size.x - 1 - x)), minf(float(y), float(r.size.y - 1 - y)))
			e += (fine[i] / 255.0 - 0.5) * 10.0
			var a := 0.0
			if e > 4.0:
				a = 0.2 + clampf(1.0 - absf(e - 9.0) / 5.0, 0.0, 1.0) * 0.35 + (broad[i] / 255.0 - 0.5) * 0.1
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.78, 0.76, 0.72, clampf(a, 0.0, 1.0)))
	# ao: the shadow where two surfaces meet: dark at the bottom of the cell, gone by the top; tiles sideways
	r = WEAR_CELLS["ao"]
	for y in r.size.y:
		var v := float(y) / float(r.size.y - 1)
		for x in r.size.x:
			var i := (r.position.y + y) * S + r.position.x + x
			var a := pow(v, 2.2) * (0.85 + broad[i] / 255.0 * 0.15)
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.12, 0.11, 0.13, clampf(a, 0.0, 1.0)))
	return img


## Four taped flyers in a 2x2 grid of 256 px sheets, invented text only. Opaque (alpha 1 everywhere: in the
## ps1 shader alpha under 1 means self-lit).
static func _flyers(seed_n: int) -> Image:
	const SignPaint := preload("res://scripts/sign_paint.gd")
	var S := 512
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var fine := _noise(S, seed_n, 0.05, 3)
	var sheets := [
		[Color(0.86, 0.84, 0.76), Color(0.12, 0.12, 0.14), Color(0.75, 0.2, 0.2), ["ROOM", "FOR RENT", "", "NO PETS", "ASK AT", "THE STAIR"]],
		[Color(0.9, 0.86, 0.5), Color(0.1, 0.1, 0.1), Color(0.2, 0.2, 0.2), ["LOST CAT", "", "", "", "ANSWERS TO", "MOTH"]],
		[Color(0.88, 0.88, 0.86), Color(0.7, 0.12, 0.14), Color(0.8, 0.15, 0.15), ["MEI-LO", "NOODLE", "24 HOURS", "", "WE CARRY", "TO YOUR DOOR"]],
		[Color(0.88, 0.62, 0.7), Color(0.16, 0.08, 0.14), Color(0.3, 0.1, 0.25), ["CLINIC 9", "", "NO", "QUESTIONS", "", "CASH ONLY"]],
	]
	for n in 4:
		var ox := (n % 2) * 256
		var oy := (n / 2) * 256
		var sheet: Array = sheets[n]
		var paper: Color = sheet[0]
		for y in 256:
			for x in 256:
				var i := (oy + y) * S + ox + x
				var k := 0.94 + fine[i] / 255.0 * 0.1
				var edge := minf(minf(float(x), float(255 - x)), minf(float(y), float(255 - y)))
				if edge < 14.0:
					k *= 0.86 + edge / 14.0 * 0.14       # handled, curled edges
				if y > 200:
					k *= 1.0 - float(y - 200) / 56.0 * 0.12 * (fine[i] / 255.0)    # damp creeping up
				img.set_pixel(ox + x, oy + y, Color(paper.r * k, paper.g * k, paper.b * k, 1.0))
		# header bar
		var bar: Color = sheet[2]
		img.fill_rect(Rect2i(ox + 16, oy + 18, 224, 6), Color(bar.r, bar.g, bar.b, 1.0))
		var lines: Array = sheet[3]
		var ink: Color = sheet[1]
		ink.a = 1.0
		for li in lines.size():
			var t := str(lines[li])
			if t == "":
				continue
			var sc := 4 if li < 2 else 3
			var tw := SignPaint.text_width(t, sc)
			while tw > 228 and sc > 2:
				sc -= 1
				tw = SignPaint.text_width(t, sc)
			SignPaint.text(img, Vector2i(ox + (256 - tw) / 2, oy + 34 + li * 34), t, sc, ink)
		if n == 1:
			# a drawn cat: a grey body and head
			for y in 40:
				for x in 70:
					var d := Vector2((float(x) - 35.0) / 35.0, (float(y) - 24.0) / 16.0).length()
					var hd := Vector2((float(x) - 58.0) / 12.0, (float(y) - 8.0) / 10.0).length()
					if d < 1.0 or hd < 1.0:
						img.set_pixel(ox + 90 + x, oy + 100 + y, Color(0.35, 0.35, 0.36, 1.0))
		# tear-off tabs along the bottom
		for t in 9:
			var tx := ox + 14 + t * 26
			img.fill_rect(Rect2i(tx + 24, oy + 226, 1, 30), Color(paper.r * 0.6, paper.g * 0.6, paper.b * 0.6, 1.0))
			if (t + n) % 4 == 1:
				img.fill_rect(Rect2i(tx, oy + 228, 24, 28), Color(0.2, 0.2, 0.22, 1.0))      # a torn-off tab
		# tape at the top corners
		for c in [Vector2i(ox + 4, oy + 2), Vector2i(ox + 212, oy + 2)]:
			img.fill_rect(Rect2i(c.x, c.y, 40, 16), Color(0.82, 0.8, 0.66, 1.0))
	return img
