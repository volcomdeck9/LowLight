extends RefCounted
## The Saltflats' own 512 px textures, painted on textures_hd.gd's kit and kept in user://texcache/flats/ until this
## script or textures_hd.gd changes. Each painter has its own RNG (seeded from its name), so nothing here draws on
## the world's random numbers. LOWLIGHT_TEX=64 gives a plain 64 px stand-in, for before/after pictures.
##   yard        concrete hardstanding: 2 m slabs (four to a tile, the tile covers 8 m), sealed joints, oil
##               stains, tyre scuffs, cracks and a faded paint line
##   corrugated  corrugated sheet in panels of mixed colour, rust runs and patches (the Knot Sump's shacks)
##   tank        painted steel plate with weld seams and rust runs (the tank farm)

const Hd := preload("res://scripts/textures_hd.gd")
const Tex := preload("res://scripts/textures.gd")
const CACHE := "user://texcache/flats/"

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
		tex = Tex.noise(r, {"yard": Color(0.30, 0.29, 0.30), "corrugated": Color(0.34, 0.28, 0.24),
			"tank": Color(0.50, 0.50, 0.48)}[painter], 0.06)
	else:
		if _stamp == "":
			var a := FileAccess.get_file_as_string("res://scripts/expansion/flats_tex.gd")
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
				"yard": img = _yard(t)
				"corrugated": img = _corrugated(t)
				_: img = _tank(t)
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
			var n := (big[y * t + x] - 0.5) * amount + (fine[y * t + x] - 0.5) * amount * 0.6 + rng.randf_range(-0.02, 0.02)
			var o := c.lightened(n) if n > 0.0 else c.darkened(-n)
			o.a = 1.0
			img.set_pixel(x, y, o)
	return img


## Concrete hardstanding, four 2 m slabs to a side (the tile covers 8 m).
static func _yard(t: int) -> Image:
	var rng := Hd._rng("flats_yard")
	var img := _base(t, rng, Color(0.33, 0.32, 0.33), 0.22, 4)
	var slab := t / 4
	# Each slab a slightly different pour.
	for a in 4:
		for b in 4:
			var f := rng.randf_range(-0.06, 0.06)
			for y in slab:
				for x in slab:
					Hd._dim(img, a * slab + x, b * slab + y, f)
	# Sealed joints: a dark line with a lit lip below and right.
	for k in 4:
		for i in t:
			Hd._dim(img, k * slab, i, -0.35)
			Hd._dim(img, k * slab + 1, i, 0.08)
			Hd._dim(img, i, k * slab, -0.35)
			Hd._dim(img, i, k * slab + 1, 0.08)
	# Oil stains: soft dark blots.
	for n in 9:
		var cx := rng.randi_range(0, t - 1)
		var cy := rng.randi_range(0, t - 1)
		var r := rng.randf_range(6.0, 26.0)
		for y in range(-int(r), int(r) + 1):
			for x in range(-int(r), int(r) + 1):
				var d := sqrt(float(x * x + y * y)) / r
				if d < 1.0:
					Hd._dim(img, cx + x, cy + y, -0.28 * (1.0 - d * d) * rng.randf_range(0.7, 1.0))
	# Tyre scuffs: long faint dark streaks.
	for n in 6:
		var x0 := rng.randi_range(0, t - 1)
		var y0 := rng.randi_range(0, t - 1)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var length := rng.randi_range(60, 200)
		for i in length:
			for wdt in [-3, 3]:
				var p := Vector2(x0, y0) + dir * float(i) + dir.orthogonal() * float(wdt)
				if rng.randf() < 0.7:
					Hd._dim(img, int(p.x), int(p.y), -0.07)
	for n in 7:
		Hd._crack(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t - 1), rng.randi_range(30, 110), -0.3)
	# A faded yellow bay line along one slab joint.
	var lx := slab * 2 + slab / 2
	for y in t:
		for x in range(lx, lx + 6):
			if rng.randf() < 0.75:
				Hd._mix(img, x, y, Color(0.62, 0.52, 0.18), 0.45)
	return img


## Corrugated sheet: vertical ribs, sheets of mixed colour, rust runs and the odd patch.
static func _corrugated(t: int) -> Image:
	var rng := Hd._rng("flats_corrugated")
	var img := _base(t, rng, Color(0.36, 0.33, 0.30), 0.18, 4)
	var colours := [Color(0.42, 0.40, 0.36), Color(0.30, 0.36, 0.38), Color(0.45, 0.30, 0.22), Color(0.34, 0.36, 0.30),
		Color(0.50, 0.46, 0.40)]
	var sheet := t / 4
	for s in 4:
		for row in 2:
			var c: Color = colours[rng.randi() % colours.size()]
			for y in range(row * t / 2, (row + 1) * t / 2):
				for x in range(s * sheet, (s + 1) * sheet):
					Hd._mix(img, x, y, c, 0.55)
	# Ribs: a sine of light across each sheet.
	for x in t:
		var f := 0.13 * sin(float(x) / float(t) * TAU * 32.0)
		for y in t:
			Hd._dim(img, x, y, f)
	# Overlaps and fixings along the sheet edges.
	for s in 5:
		for y in t:
			Hd._dim(img, s * sheet, y, -0.3)
	for row in 3:
		for x in t:
			Hd._dim(img, x, row * t / 2, -0.32)
			Hd._dim(img, x, row * t / 2 + 1, 0.1)
	for n in 16:
		Hd._run(img, rng, rng.randi_range(0, t - 1), rng.randi_range(0, t / 2), rng.randi_range(40, 200), rng.randi_range(2, 6), -0.18)
	for n in 30:
		var cx := rng.randi_range(0, t - 1)
		var cy := rng.randi_range(0, t - 1)
		var r := rng.randi_range(3, 14)
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if x * x + y * y < r * r and rng.randf() < 0.8:
					Hd._mix(img, cx + x, cy + y, Color(0.40, 0.20, 0.10), 0.5)
	return img


## Painted steel plate: courses of plates with weld seams, rust weeping from the seams.
static func _tank(t: int) -> Image:
	var rng := Hd._rng("flats_tank")
	var img := _base(t, rng, Color(0.56, 0.55, 0.52), 0.14, 4)
	var course := t / 4
	for row in 4:
		var y := row * course
		for x in t:
			Hd._dim(img, x, y, -0.25)
			Hd._dim(img, x, y + 1, 0.1)
		var off := rng.randi_range(0, t / 3)
		for k in 3:
			var x := (off + k * t / 3) % t
			for yy in course:
				Hd._dim(img, x, y + yy, -0.2)
	for n in 22:
		Hd._run(img, rng, rng.randi_range(0, t - 1), (rng.randi() % 4) * course + 2, rng.randi_range(30, 140), rng.randi_range(2, 5), -0.15)
		var x := rng.randi_range(0, t - 1)
		var y := (rng.randi() % 4) * course + 2
		for i in rng.randi_range(20, 90):
			Hd._mix(img, x, y + i, Color(0.42, 0.22, 0.10), 0.3 * (1.0 - float(i) / 90.0))
	return img
