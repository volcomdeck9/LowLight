extends RefCounted
## Southshore's and the Downs' own 512 px textures (piece 3), painted on textures_hd.gd's kit and kept in
## user://texcache/south/ until this script or textures_hd.gd changes. Each painter has its own RNG (seeded from
## its name), so nothing here draws on the world's random numbers. LOWLIGHT_TEX=64 gives plain 64 px stand-ins.
##   sand    wet, trodden beach sand: tide ripples, footprints, weed and litter at the tide line (tile 8 m)
##   planks  the boardwalk: grey weathered boards across, gaps, nail lines, worn tread down the middle (4 m)
##   render  pale render on block: patched, rain-streaked, salt-stained at the foot (villas, lighthouse, huts)
##   boards  painted weatherboard, sun-faded, flaking to grey timber (beach huts, harbour sheds)
##   turf    coarse downland grass, thin over chalk (the Downs' ground; 8 m)
##   chalk   the Downs' sea cliffs and cuttings: white chalk in beds, bands of dark flint, rain runs, green stain
##   shingle the Downs' coves: flint and chalk pebbles, darker and wet toward the water
##   flint   knapped flint set in lime mortar with brick quoin courses (cottages, field walls)
##   slate   a roof of grey-blue slates in courses, lichen spots, a few slipped or replaced

const Hd := preload("res://scripts/textures_hd.gd")
const Tex := preload("res://scripts/textures.gd")
const CACHE := "user://texcache/south/"
const PLAIN := {"sand": Color(0.30, 0.28, 0.24), "planks": Color(0.30, 0.29, 0.27), "render": Color(0.52, 0.50, 0.46),
	"boards": Color(0.36, 0.38, 0.36), "turf": Color(0.15, 0.16, 0.11), "chalk": Color(0.66, 0.65, 0.6),
	"shingle": Color(0.36, 0.35, 0.33), "flint": Color(0.3, 0.3, 0.3), "slate": Color(0.2, 0.22, 0.25)}

static var _stamp := ""
static var _memo := {}


static func get_tex(painter: String) -> Texture2D:
	if _memo.has(painter):
		return _memo[painter]
	var t := Hd.size()
	var tex: Texture2D
	if t == 0:
		var r := RandomNumberGenerator.new()
		r.seed = hash(painter)
		tex = Tex.noise(r, PLAIN[painter], 0.06)
	else:
		if _stamp == "":
			var a := FileAccess.get_file_as_string("res://scripts/expansion/southshore_tex.gd")
			var b := FileAccess.get_file_as_string("res://scripts/textures_hd.gd")
			_stamp = "%x" % (a + b).hash()
			var dir := DirAccess.open(CACHE)
			if dir != null:
				for f in dir.get_files():
					if not f.ends_with("_" + _stamp + ".res"):
						dir.remove(f)
		var path := CACHE + "%s_%d_%s.res" % [painter, t, _stamp]
		if FileAccess.file_exists(path):
			var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
			if hit is ImageTexture:
				tex = hit
		if tex == null:
			var img: Image
			match painter:
				"sand": img = _sand(t)
				"planks": img = _planks(t)
				"render": img = _render(t)
				"boards": img = _boards(t)
				"chalk": img = _chalk(t)
				"shingle": img = _shingle(t)
				"flint": img = _flint(t)
				"slate": img = _slate(t)
				_: img = _turf(t)
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
			DirAccess.make_dir_recursive_absolute(CACHE)
			ResourceSaver.save(tex, path)
	_memo[painter] = tex
	return tex


static func _base(t: int, rng: RandomNumberGenerator, c: Color, amount: float, cells: int) -> Image:
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := Hd._noise(rng, cells, t)
	var fine := Hd._noise(rng, cells * 8, t)
	for y in t:
		for x in t:
			var n := (big[y * t + x] - 0.5) * amount + (fine[y * t + x] - 0.5) * amount * 0.6 + rng.randf_range(-0.03, 0.03)
			var o := c.lightened(n) if n > 0.0 else c.darkened(-n)
			o.a = 1.0
			img.set_pixel(x, y, o)
	return img


static func _blot(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, r: float, c: Color, amount: float) -> void:
	for y in range(-int(r), int(r) + 1):
		for x in range(-int(r), int(r) + 1):
			var d := sqrt(float(x * x + y * y)) / r
			if d < 1.0 and rng.randf() < 0.85:
				Hd._mix(img, posmod(cx + x, img.get_width()), posmod(cy + y, img.get_height()), c, amount * (1.0 - d * d))


## Beach sand: grey-brown and damp, tide ripples, trodden patches, a line of weed and litter.
static func _sand(t: int) -> Image:
	var rng := Hd._rng("south_sand")
	var img := _base(t, rng, Color(0.31, 0.29, 0.25), 0.26, 5)
	for y in t:
		var f := 0.05 * sin(float(y) / float(t) * TAU * 22.0 + 2.0 * sin(float(y) * 0.02))
		for x in t:
			Hd._dim(img, x, y, f * (0.6 + 0.4 * sin(float(x) * 0.013)))
	for n in 60:                                   # footprints: small dark ovals in pairs
		var x := rng.randi_range(0, t - 1)
		var y := rng.randi_range(0, t - 1)
		for k in 6:
			_blot(img, rng, x + k * 9 + (k % 2) * 5, y + k * 15, 3.0, Color(0.16, 0.15, 0.13), 0.35)
	for n in 14:                                   # wet patches
		_blot(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randf_range(20.0, 60.0), Color(0.17, 0.17, 0.16), 0.35)
	var line := rng.randi_range(t / 4, t / 2)       # the tide line: weed, shells, litter
	for x in t:
		var y := line + int(10.0 * sin(float(x) * 0.03))
		for k in rng.randi_range(0, 4):
			Hd._mix(img, x, posmod(y + rng.randi_range(-5, 5), t), Color(0.12, 0.13, 0.09), 0.6)
		if rng.randf() < 0.02:
			Hd._rect(img, x, posmod(y - 2, t), rng.randi_range(2, 6), 2, Color(0.5, 0.48, 0.44))
	return img


## Boardwalk: boards across the walk (u along it), 16 to the tile, dark gaps, nail lines, worn tread.
static func _planks(t: int) -> Image:
	var rng := Hd._rng("south_planks")
	var img := _base(t, rng, Color(0.31, 0.30, 0.28), 0.16, 6)
	var board := t / 16
	for b in 16:
		var f := rng.randf_range(-0.12, 0.08)
		var x0 := b * board
		for y in t:
			for x in range(x0, x0 + board):
				Hd._dim(img, x, y, f)
			Hd._dim(img, x0, y, -0.45)
			Hd._dim(img, x0 + 1, y, -0.2)
			Hd._dim(img, x0 + 2, y, 0.08)
		for y in [t / 8, t * 7 / 8]:            # nail lines over the joists
			for k in 2:
				Hd._rect(img, x0 + 4 + k * (board - 10), y, 2, 2, Color(0.14, 0.12, 0.11))
				Hd._mix(img, x0 + 4 + k * (board - 10), y + 2, Color(0.32, 0.18, 0.10), 0.5)
		for g in 5:                              # grain
			var gx := x0 + rng.randi_range(3, board - 3)
			for y in t:
				if rng.randf() < 0.6:
					Hd._dim(img, gx + int(1.5 * sin(float(y) * 0.05 + g)), y, -0.06)
	for y in t:                                  # worn tread down the middle, lighter and smoother
		var wear := 1.0 - absf(float(y) / float(t) - 0.5) * 2.4
		if wear > 0.0:
			for x in t:
				Hd._dim(img, x, y, 0.06 * wear)
	for n in 8:
		_blot(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randf_range(8.0, 22.0), Color(0.12, 0.12, 0.12), 0.3)
	return img


## Pale render: patched, cracked, rain streaks from the top, salt bloom and green-black grime at the foot.
static func _render(t: int) -> Image:
	var rng := Hd._rng("south_render")
	var img := _base(t, rng, Color(0.55, 0.53, 0.49), 0.14, 4)
	for n in 10:                                  # patches of newer render
		var x := rng.randi_range(0, t - 1)
		var y := rng.randi_range(0, t - 1)
		var c := Color(0.6, 0.58, 0.54) if rng.randf() < 0.5 else Color(0.48, 0.47, 0.44)
		Hd._rect(img, x, y, rng.randi_range(20, 90), rng.randi_range(14, 60), c)
	for n in 40:
		Hd._run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 5), rng.randi_range(60, 300), rng.randi_range(2, 7), -0.12)
	for n in 6:
		Hd._crack(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randi_range(30, 120), -0.25)
	for y in range(t * 3 / 4, t):                 # the foot: grime rising from the ground
		var f := float(y - t * 3 / 4) / float(t / 4)
		for x in t:
			Hd._mix(img, x, y, Color(0.18, 0.2, 0.16), 0.45 * f * f * (0.7 + 0.3 * sin(float(x) * 0.07)))
	return img


## Weatherboard: horizontal boards with a shadow lap, paint in a faded colour flaking to grey timber.
static func _boards(t: int) -> Image:
	var rng := Hd._rng("south_boards")
	var img := _base(t, rng, Color(0.38, 0.40, 0.38), 0.12, 4)
	var lap := t / 16
	for b in 16:
		var y0 := b * lap
		for x in t:
			for k in 3:
				Hd._dim(img, x, y0 + k, -0.3 + 0.1 * k)
			Hd._dim(img, x, y0 + lap - 1, 0.1)
	for n in 70:                                   # flaking: grey timber showing through
		_blot(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randf_range(3.0, 14.0), Color(0.33, 0.31, 0.28), 0.8)
	for n in 24:
		Hd._run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 3), rng.randi_range(40, 220), rng.randi_range(2, 5), -0.14)
	for n in 6:                                    # rust from the fixings
		var x := rng.randi_range(0, t - 1)
		var y := (rng.randi() % 16) * lap + 4
		for i in rng.randi_range(10, 50):
			Hd._mix(img, x, y + i, Color(0.36, 0.2, 0.1), 0.35 * (1.0 - float(i) / 50.0))
	return img


## Downland turf: short coarse grass, chalk and flint showing where it is thin, sheep-track scars.
static func _turf(t: int) -> Image:
	var rng := Hd._rng("south_turf")
	var k := t / 64
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	var big := Hd._noise(rng, 4, t)
	var mid := Hd._noise(rng, 14, t)
	for y in t:
		for x in t:
			var i := y * t + x
			var c := Color(0.13, 0.14, 0.09).lerp(Color(0.19, 0.19, 0.12), mid[i])
			var bare := big[i] * 0.7 + mid[i] * 0.3
			if bare > 0.68:
				c = c.lerp(Color(0.36, 0.35, 0.32), minf(0.8, (bare - 0.68) * 3.0))
			img.set_pixel(x, y, Hd._shade(c, rng.randf_range(-0.05, 0.05)))
	for n in t * t / 18:
		var x := rng.randi() % t
		var y := rng.randi() % t
		var length := rng.randi_range(k, 2 * k)
		var tone := Hd._shade(Color(0.18, 0.19, 0.11) if rng.randf() < 0.8 else Color(0.27, 0.25, 0.16), rng.randf_range(-0.1, 0.1))
		for i in length:
			Hd._p(img, x, y - i, Hd._shade(tone, -0.3 * (1.0 - float(i) / float(length))))
	for n in 30:                                   # flints
		Hd._rect(img, rng.randi() % t, rng.randi() % t, rng.randi_range(2, 4), rng.randi_range(1, 3), Color(0.42, 0.42, 0.4))
	return img


## Chalk: off-white beds with faint bedding lines, dark flint bands, rain runs and a green-grey stain low down.
static func _chalk(t: int) -> Image:
	var rng := Hd._rng("downs_chalk")
	var img := _base(t, rng, Color(0.70, 0.69, 0.64), 0.12, 5)
	var k := t / 64
	for b in 7:                                   # bedding planes and a flint band in each
		var y0 := (b * t) / 7 + rng.randi_range(-k, k)
		for x in t:
			var wob := int(sin(float(x) * 0.02 + b) * float(k))
			Hd._dim(img, x, posmod(y0 + wob, t), 0.18)
			if rng.randf() < 0.55:
				var r := rng.randi_range(1, k)
				Hd._rect(img, x, posmod(y0 + wob + 3 * k, t), 1, r, Hd._shade(Color(0.16, 0.16, 0.17), rng.randf_range(-0.1, 0.1)))
	for n in 60:                                  # rain runs down the face
		Hd._run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 2), rng.randi_range(40, 260), rng.randi_range(1, 4), -0.1)
	for n in 12:
		Hd._crack(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randi_range(30, 140), -0.3)
	for n in 40:                                  # green-grey algae patches
		_blot(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randf_range(4.0, 22.0), Color(0.36, 0.4, 0.32), 0.35)
	return img


## Shingle: rounded flints and chalk pebbles, packed, with dark gaps between.
static func _shingle(t: int) -> Image:
	var rng := Hd._rng("downs_shingle")
	var img := _base(t, rng, Color(0.2, 0.2, 0.19), 0.1, 4)
	for n in t * t / 60:
		var cx := rng.randi() % t
		var cy := rng.randi() % t
		var r := rng.randf_range(2.0, 7.0)
		var c := Color(0.42, 0.41, 0.38) if rng.randf() < 0.6 else (Color(0.6, 0.58, 0.53) if rng.randf() < 0.5 else Color(0.28, 0.26, 0.25))
		c = Hd._shade(c, rng.randf_range(-0.12, 0.12))
		for y in range(-int(r), int(r) + 1):
			for x in range(-int(r * 1.3), int(r * 1.3) + 1):
				var d := Vector2(float(x) / 1.3, float(y)).length() / r
				if d < 1.0:
					Hd._p(img, posmod(cx + x, t), posmod(cy + y, t), Hd._shade(c, 0.12 * (1.0 - d) - 0.18 * maxf(0.0, float(y) / r)))
	return img


## Flint walling: knapped flints (dark, glassy, a pale rim) in lime mortar, a brick lacing course every quarter.
static func _flint(t: int) -> Image:
	var rng := Hd._rng("downs_flint")
	var img := _base(t, rng, Color(0.52, 0.5, 0.45), 0.1, 4)
	var k := t / 64
	for n in t * t / 110:
		var cx := rng.randi() % t
		var cy := rng.randi() % t
		var rw := rng.randf_range(3.0, 7.0)
		var rh := rng.randf_range(2.5, 5.0)
		var c := Hd._shade(Color(0.16, 0.17, 0.19) if rng.randf() < 0.75 else Color(0.33, 0.3, 0.27), rng.randf_range(-0.1, 0.1))
		for y in range(-int(rh), int(rh) + 1):
			for x in range(-int(rw), int(rw) + 1):
				var d := Vector2(float(x) / rw, float(y) / rh).length()
				if d < 1.0:
					Hd._p(img, posmod(cx + x, t), posmod(cy + y, t), Hd._shade(c, 0.25 if d > 0.82 else 0.05 * (1.0 - d)))
	for b in 4:                                    # brick lacing courses
		var y0 := b * t / 4
		for row in 2:
			var off := (row * 4 * k)
			for x0 in range(0, t, 8 * k):
				var bc := Hd._shade(Color(0.42, 0.22, 0.15), rng.randf_range(-0.12, 0.08))
				Hd._slab(img, posmod(x0 + off, t), y0 + row * 3 * k, 8 * k - 2, 3 * k - 2, bc)
	for n in 20:
		Hd._run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 3), rng.randi_range(40, 200), rng.randi_range(2, 5), -0.12)
	return img


## Slate roof: courses of grey-blue slates, staggered, each with a dark lower edge; lichen and a few odd ones.
static func _slate(t: int) -> Image:
	var rng := Hd._rng("downs_slate")
	var img := _base(t, rng, Color(0.21, 0.23, 0.27), 0.08, 4)
	var k := t / 64
	var rows := 16
	var h := t / rows
	for r in rows:
		var w := 4 * k + rng.randi_range(0, k)
		var off := (r % 2) * w / 2
		for x0 in range(-w, t, w):
			var c := Hd._shade(Color(0.21, 0.23, 0.27), rng.randf_range(-0.12, 0.1))
			if rng.randf() < 0.04:
				c = Color(0.3, 0.26, 0.24)
			Hd._rect(img, posmod(x0 + off, t), r * h, w - 1, h - 2, c)
			for x in range(x0 + off, x0 + off + w - 1):
				Hd._dim(img, posmod(x, t), r * h + h - 2, 0.35)
				Hd._dim(img, posmod(x, t), r * h + h - 1, 0.5)
	for n in 50:
		_blot(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randf_range(2.0, 8.0), Color(0.55, 0.55, 0.38), 0.5)
	return img
