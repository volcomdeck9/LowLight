extends SceneTree
## Bakes the vending machines (scripts/vending.gd) from the user's three FBX models in models/vending/src/
## (Godot does not import that folder: .gdignore).
##
##   godot --headless --path . -s res://tools/bake_vending.gd
##
## Meshes: each model is turned so its front faces +Z, scaled by SCALE (the source machines are about 2.2 m
## tall; the city's machines stand about 1.9 m) and moved so the origin is the middle of its footprint on the
## floor. Written to models/vending/vm<n>.res.
##
## Skins (512 px, K = 2 texture pixels to each pixel of the 256 px layout in AREAS): the models came with photographed textures full of real drink brands, ads and a real face. Those are
## not used. src/clean/vm<n>_clean.png is the supplied white texture (512 px) with every photographed area
## painted out to bare panel; this tool tints the body to each colourway in SKINS and paints the display, posters
## and stickers back in from code with invented products and no words (`_paint_<n>`). The display glass is
## self-lit (alpha 0), the posters and stickers are paper. Written to models/vending/vm<n>_<skin>.res.
## The areas (`AREAS`) are in pixels of the 256 px layout, read off the models' UV layout; `_area` scales them by K.

const SRC := "res://models/vending/src/"
const OUT := "res://models/vending/"
const SCALE := 0.87
const K := 2                   # texture pixels per pixel of the 256 px layout

const SKINS := {
	1: {"red": Color(0.70, 0.11, 0.10), "blue": Color(0.12, 0.27, 0.62), "white": Color(0.92, 0.92, 0.90)},
	2: {"orange": Color(0.88, 0.44, 0.08), "green": Color(0.13, 0.46, 0.22), "white": Color(0.92, 0.92, 0.90)},
	3: {"grey": Color(0.40, 0.41, 0.44), "white": Color(0.92, 0.92, 0.90), "yellow": Color(0.84, 0.66, 0.12)},
}

## Painted areas per model, [x, y, w, h] in the 256 px texture. Everything in them is drawn here.
const AREAS := {
	1: {"display": [8, 112, 70, 76], "strip": [78, 110, 11, 77], "ad": [7, 189, 39, 27], "side": [10, 62, 41, 32],
		"tag": [16, 232, 23, 7], "label": [8, 234, 9, 14]},
	2: {"display": [9, 104, 85, 85], "ad": [9, 188, 37, 26], "side": [80, 191, 13, 23], "tag": [66, 190, 17, 8],
		"label": [45, 188, 13, 11], "sign": [191, 211, 63, 25], "grille": [231, 164, 23, 24]},
	3: {"display": [13, 112, 41, 75], "price": [53, 113, 10, 9], "side": [53, 167, 9, 20], "ad": [11, 189, 14, 22]},
}

const NEON := [Color(1.0, 0.25, 0.7), Color(0.2, 0.9, 1.0), Color(0.75, 0.35, 1.0), Color(1.0, 0.7, 0.2), Color(0.35, 1.0, 0.55)]
## Invented drinks: [label, second colour, liquid or can]
const DRINKS := [
	[Color(0.85, 0.12, 0.15), Color(0.95, 0.9, 0.8), "can"], [Color(0.1, 0.35, 0.75), Color(0.85, 0.9, 1.0), "can"],
	[Color(0.95, 0.75, 0.1), Color(0.2, 0.15, 0.1), "can"], [Color(0.15, 0.15, 0.17), Color(0.85, 0.6, 0.2), "can"],
	[Color(0.2, 0.6, 0.3), Color(0.55, 0.75, 0.25), "bottle"], [Color(0.9, 0.9, 0.92), Color(0.55, 0.8, 0.95), "bottle"],
	[Color(0.75, 0.2, 0.55), Color(0.95, 0.6, 0.75), "bottle"], [Color(0.55, 0.3, 0.12), Color(0.45, 0.25, 0.1), "bottle"],
	[Color(0.95, 0.5, 0.1), Color(0.95, 0.6, 0.2), "bottle"], [Color(0.3, 0.8, 0.85), Color(0.75, 0.95, 0.95), "bottle"],
]


func _init() -> void:
	for n in [1, 2, 3]:
		_bake_mesh(n)
		var base := Image.load_from_file(ProjectSettings.globalize_path(SRC + "clean/vm%d_clean.png" % n))
		base.convert(Image.FORMAT_RGBA8)
		for skin in SKINS[n]:
			var img := base.duplicate() as Image
			_tint(img, SKINS[n][skin])
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("vending %d %s" % [n, skin])
			call("_paint_%d" % n, img, rng)
			img.save_png("/tmp/vm%d_%s.png" % [n, skin])     # for looking at
			img.generate_mipmaps()
			var tex := ImageTexture.create_from_image(img)
			print("vm%d_%s -> %d" % [n, skin, ResourceSaver.save(tex, OUT + "vm%d_%s.res" % [n, skin])])
	quit()


# --- meshes ----------------------------------------------------------------------------------

func _bake_mesh(n: int) -> void:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(SRC + "StM_VendingMachine_%d.fbx" % n), state) != OK:
		push_error("cannot read model %d" % n)
		return
	var root := doc.generate_scene(state)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uvs := PackedVector2Array()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := mi.global_transform if mi.is_inside_tree() else _to_root(mi)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
			for i in idx:
				pos.append(t * (a[Mesh.ARRAY_VERTEX][i] as Vector3))
				nrm.append((t.basis * (a[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
				uvs.append(a[Mesh.ARRAY_TEX_UV][i])
	root.free()
	var box := AABB(pos[0], Vector3.ZERO)
	for p in pos:
		box = box.expand(p)
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var turn := Basis(Vector3.UP, PI)            # the source fronts face -Z
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pos.size():
		st.set_normal(turn * nrm[i])
		st.set_uv(uvs[i])
		st.add_vertex(turn * (pos[i] - foot) * SCALE)
	var mesh := st.commit()
	mesh.set_meta("size", box.size * SCALE)
	mesh.set_meta("source", "user-supplied FBX_VendingMachines: StM_VendingMachine_%d.fbx" % n)
	var err := ResourceSaver.save(mesh, OUT + "vm%d.res" % n)
	print("vm%d: %d triangles, %.2f x %.2f x %.2f m, saved %d" % [n, pos.size() / 3, box.size.x * SCALE,
		box.size.y * SCALE, box.size.z * SCALE, err])


func _to_root(node: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var at := node
	while at != null:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


# --- skins: tint ------------------------------------------------------------------------------

## Pale, grey-white body pixels take the colourway; the dark back, vents, coin parts keep theirs.
func _tint(img: Image, body: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var lum := c.get_luminance()
			if c.s > 0.14 or lum < 0.45:
				continue
			var k := clampf((lum - 0.45) / 0.15, 0.0, 1.0)       # fade in so panel edges do not band
			var t := Color(body.r, body.g, body.b) * (lum / 0.84)
			t.a = 1.0
			img.set_pixel(x, y, c.lerp(t, k))


func _areas(n: int) -> Dictionary:
	var out := {}
	for key in AREAS[n]:
		var r: Array = AREAS[n][key]
		out[key] = [r[0] * K, r[1] * K, r[2] * K, r[3] * K]
	return out


# --- skins: kit -------------------------------------------------------------------------------

func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			_px(img, x + i, y + j, c)


func _lit(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


func _noisy(rng: RandomNumberGenerator, c: Color, amount: float) -> Color:
	var d := rng.randf_range(-amount, amount)
	return Color(clampf(c.r + d, 0, 1), clampf(c.g + d, 0, 1), clampf(c.b + d, 0, 1), c.a)


## Rows of short dark dashes: print with no real words in it.
func _print(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, rows: int, ink: Color, gap := 2) -> void:
	for r in rows:
		var at := x
		var end := x + w - rng.randi_range(0, w / 3)
		while at < end:
			var run := rng.randi_range(1, 4)
			_rect(img, at, y + r * gap, mini(run, end - at), 1, ink)
			at += run + 1


## A paper poster: a field, a bold shape (a can, a drop, a sun), a band and print.
func _poster(img: Image, rng: RandomNumberGenerator, a: Array, field: Color, accent: Color) -> void:
	var x: int = a[0]
	var y: int = a[1]
	var w: int = a[2]
	var h: int = a[3]
	for j in h:
		for i in w:
			_px(img, x + i, y + j, _noisy(rng, field.lerp(field.darkened(0.2), float(j) / h), 0.015))
	var ink := field.darkened(0.7) if field.get_luminance() > 0.5 else field.lightened(0.75)
	var cx := x + w * 2 / 3
	var cy := y + h / 2
	var r := mini(w, h) / 3
	match rng.randi() % 3:
		0:  # a can
			_rect(img, cx - r / 2, cy - r, r, r * 2, accent)
			_rect(img, cx - r / 2, cy - r, r, 1, accent.lightened(0.5))
			_rect(img, cx - r / 2, cy - r / 4, r, maxi(1, r / 2), ink)
		1:  # a drop
			for j in range(-r, r + 1):
				for i in range(-r, r + 1):
					var d := Vector2(i, maxf(0.0, j)).length() if j > 0 else absf(i) * 2.0 - (j + r) * 0.9
					if d <= r * 0.95:
						_px(img, cx + i, cy + j, accent)
		_:  # a sun with rays
			for j in range(-r - 2, r + 3):
				for i in range(-r - 2, r + 3):
					var d := Vector2(i, j).length()
					if d <= r * 0.7 or (d <= r + 2 and (i == 0 or j == 0 or absi(i) == absi(j))):
						_px(img, cx + i, cy + j, accent)
	_rect(img, x, y + h - maxi(2 * K, h / 6), w, maxi(2 * K, h / 6), accent.darkened(0.3))
	_print(img, rng, x + 2 * K, y + 2 * K, w / 2, mini(6, (h - 4 * K) / (2 * K)), ink, 2 * K)
	_rect(img, x, y, w, K, field.lightened(0.3))     # the lit top edge
	_rect(img, x + w - 1, y, 1, h, field.darkened(0.3))   # its shadowed right edge


## A small sticker: paper and a few lines of print.
func _label(img: Image, rng: RandomNumberGenerator, a: Array, paper: Color, ink: Color) -> void:
	_rect(img, a[0], a[1], a[2], a[3], paper)
	_rect(img, a[0], a[1] + a[3] - 1, a[2], 1, paper.darkened(0.3))
	_print(img, rng, a[0] + K, a[1] + K, a[2] - 2 * K, maxi(1, (int(a[3]) - 2 * K) / 2), ink)


## One drink, standing on y = foot, x..x+w across.
func _drink(img: Image, x: int, foot: int, w: int, h: int, d: Array) -> void:
	var label: Color = d[0]
	var second: Color = d[1]
	if d[2] == "can":
		var ch := h * 2 / 3
		for j in ch:
			for i in w:
				var c := label
				if j < K:
					c = Color(0.75, 0.76, 0.78) if j == 0 else Color(0.55, 0.56, 0.6)   # rim, then its shadow
				elif j > ch / 3 and j < ch / 3 + 2 * K:
					c = second
				elif j == ch * 2 / 3 and i > w / 4 and i < w * 3 / 4:
					c = second.lerp(label, 0.5)                                 # a thin second stripe
				if i < K:
					c = c.darkened(0.3 if i == 0 else 0.15)
				elif i < 2 * K:
					c = c.lightened(0.25)
				elif i == w - 1:
					c = c.darkened(0.2)
				_px(img, x + i, foot - ch + j, _lit(c))
	else:
		var cap := Color(0.95, 0.95, 0.95) if label.get_luminance() < 0.5 else label.darkened(0.4)
		_rect(img, x + w / 2 - K, foot - h, 2 * K, 2 * K, _lit(cap))
		_rect(img, x + w / 2 - K, foot - h, 2 * K, 1, _lit(cap.lightened(0.3)))
		_rect(img, x + K, foot - h + 2 * K, w - 2 * K, 2 * K, _lit(second.lightened(0.2)))
		for j in range(4 * K, h):
			for i in w:
				var c := second
				if j >= h / 3 and j < h / 3 + h / 4:
					c = label
					if j == h / 3 + h / 8 and i % 3 != 2:
						c = second.lightened(0.4)                               # a line of print on the label
				if i < K:
					c = c.darkened(0.3 if i == 0 else 0.15)
				elif i < 2 * K:
					c = c.lightened(0.3)
				elif i == w - 1:
					c = c.darkened(0.2)
				_px(img, x + i, foot - h + j, _lit(c))


## The drinks window: a cool lit back, rows of drinks on lit shelf rails with a button under each
## (cyan to buy, the odd red one sold out), a dark frame.
func _drinks(img: Image, rng: RandomNumberGenerator, a: Array, rows: int, cols: int, header: int, glow: Color) -> void:
	var x: int = a[0]
	var y: int = a[1]
	var w: int = a[2]
	var h: int = a[3]
	for j in h:
		for i in w:
			var back := Color(0.62, 0.68, 0.74).lerp(Color(0.42, 0.48, 0.58), float(j) / h)
			_px(img, x + i, y + j, _lit(_noisy(rng, back, 0.02)))
	if header > 0:
		_rect(img, x, y, w, header, Color(0.08, 0.08, 0.1))
		_rect(img, x + K, y + header - 2 * K, w - 2 * K, K, _lit(glow))
		var at := x + 3 * K
		while at < x + w - 6 * K:     # an invented maker's mark: blocks, no letters
			var bw := rng.randi_range(2, 4) * K
			_rect(img, at, y + 2 * K, bw, header - 5 * K, _lit(Color(0.95, 0.95, 0.92) if rng.randf() < 0.7 else glow))
			at += bw + rng.randi_range(1, 3) * K
	var top := y + header + K
	var row_h := (h - header - 2 * K) / rows
	var cell := float(w - 2 * K) / cols
	for r in rows:
		var foot := top + (r + 1) * row_h - 5 * K
		var pick: int = rng.randi() % DRINKS.size()
		for c in cols:
			if rng.randf() < 0.35:
				pick = rng.randi() % DRINKS.size()      # runs of the same drink, as stocked
			var cx := x + K + int(c * cell)
			_drink(img, cx + K, foot, maxi(4 * K, int(cell) - 2 * K), row_h - 7 * K, DRINKS[pick])
		_rect(img, x, foot, w, 3 * K, _lit(Color(0.82, 0.83, 0.85)))        # shelf rail
		_rect(img, x, foot, w, 1, _lit(Color(0.95, 0.96, 0.97)))            # its lit top edge
		_rect(img, x, foot + 3 * K, w, 2 * K, Color(0.25, 0.26, 0.3))
		for c in cols:
			var bx := x + K + int(c * cell) + int(cell) / 2 - K
			var b := Color(1.0, 0.25, 0.2) if rng.randf() < 0.1 else Color(0.3, 0.95, 1.0)
			_rect(img, bx, foot + K, 2 * K, K, _lit(b))
			_rect(img, bx + 2 * K + 1, foot + K, 3 * K, 1, Color(0.2, 0.2, 0.22))   # the price, printed
	_rect(img, x, y, w, K, Color(0.1, 0.1, 0.12))                        # frame
	_rect(img, x, y + h - K, w, K, Color(0.1, 0.1, 0.12))
	_rect(img, x, y, K, h, Color(0.1, 0.1, 0.12))
	_rect(img, x + w - K, y, K, h, Color(0.1, 0.1, 0.12))
	for j in range(K, h - K, 3):                                            # a glint down the glass
		_px(img, x + w / 5 + j / 6, y + j, _lit(Color(0.9, 0.95, 1.0)))


## One lit food panel: a plate on a coloured field, a dish, a price bar and a blue select button.
func _food(img: Image, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int) -> void:
	var field: Color = [Color(0.85, 0.75, 0.45), Color(0.8, 0.35, 0.25), Color(0.35, 0.3, 0.28), Color(0.9, 0.88, 0.8)][rng.randi() % 4]
	for j in h:
		for i in w:
			_px(img, x + i, y + j, _lit(_noisy(rng, field.lerp(field.darkened(0.25), float(j) / h), 0.03)))
	var cx := x + w / 2
	var cy := y + h / 2 - 2
	var r := mini(w, h) / 2 - 2 * K
	for j in range(-r, r + 1):          # the plate
		for i in range(-r, r + 1):
			if Vector2(i, j * 1.4).length() <= r:
				_px(img, cx + i, cy + j, _lit(Color(0.93, 0.93, 0.9)))
	var dish := rng.randi() % 4
	for j in range(-r + 2 * K, r - 1):
		for i in range(-r + 2 * K, r - 1):
			if Vector2(i, j * 1.4).length() > r - 2 * K:
				continue
			var c := Color.TRANSPARENT
			match dish:
				0: c = Color(0.95, 0.8, 0.35) if (i + j * 2) % 3 != 0 else Color(0.75, 0.55, 0.2)     # noodles
				1: c = Color(0.95, 0.9, 0.8) if (absi(i) + absi(j)) % 4 < 3 else Color(0.7, 0.6, 0.45)  # dumplings
				2: c = Color(0.55, 0.3, 0.1) if i < 0 else Color(0.97, 0.97, 0.95)                      # curry and rice
				_: c = Color(0.55, 0.2, 0.12) if j % 3 != 0 else Color(0.35, 0.6, 0.2)                   # skewers
			_px(img, cx + i, cy + j, _lit(c))
	_rect(img, x + K, y + h - 4 * K, w - 2 * K, 3 * K, _lit(Color(0.97, 0.97, 0.95)))
	_rect(img, x + w - 7 * K, y + h - 3 * K, 5 * K, K, _lit(Color(0.85, 0.1, 0.1)))   # the price, as a bar
	_rect(img, x + K, y + h - 3 * K, 4 * K, 2 * K, _lit(Color(0.15, 0.45, 1.0)))


# --- skins: per model -------------------------------------------------------------------------

func _paint_1(img: Image, rng: RandomNumberGenerator) -> void:
	var a := _areas(1)
	var glow: Color = NEON[rng.randi() % NEON.size()]
	_drinks(img, rng, a["display"], 3, 8, 0, glow)
	# The lit strip down the window's side: a neon column with pictogram blocks.
	var s: Array = a["strip"]
	for j in int(s[3]):
		for i in int(s[2]):
			_px(img, s[0] + i, s[1] + j, _lit(glow.darkened(0.45 + 0.25 * float(j) / s[3])))
	for k in 6:
		_rect(img, s[0] + 3 * K, s[1] + (5 + k * 12) * K, s[2] - 6 * K, 6 * K, _lit(Color(0.95, 0.95, 0.9) if k % 2 == 0 else glow))
	_poster(img, rng, a["ad"], Color(0.95, 0.92, 0.82), DRINKS[rng.randi() % 4][0])
	_poster(img, rng, a["side"], Color(0.18, 0.3, 0.55), Color(0.98, 0.8, 0.2))
	_label(img, rng, a["tag"], Color(0.2, 0.65, 0.35), Color(0.9, 0.95, 0.9))
	_label(img, rng, a["label"], Color(0.92, 0.92, 0.9), Color(0.25, 0.25, 0.28))


func _paint_2(img: Image, rng: RandomNumberGenerator) -> void:
	var a := _areas(2)
	var glow: Color = NEON[rng.randi() % NEON.size()]
	_drinks(img, rng, a["display"], 3, 9, 10 * K, glow)
	_poster(img, rng, a["ad"], Color(0.12, 0.35, 0.22), Color(0.95, 0.85, 0.3))
	_poster(img, rng, a["side"], Color(0.92, 0.88, 0.85), Color(0.85, 0.15, 0.2))
	_label(img, rng, a["tag"], Color(0.95, 0.95, 0.92), Color(0.3, 0.3, 0.32))
	_label(img, rng, a["label"], Color(0.9, 0.86, 0.6), Color(0.3, 0.25, 0.2))
	# The lit sign on top: neon border round an invented emblem (a wave) and blocks.
	var s: Array = a["sign"]
	_rect(img, s[0], s[1], s[2], s[3], Color(0.07, 0.07, 0.09))
	_rect(img, s[0], s[1] + K, s[2], K, _lit(glow))
	_rect(img, s[0], s[1] + s[3] - 2 * K, s[2], K, _lit(glow))
	_rect(img, s[0] + K, s[1], K, s[3], _lit(glow))
	_rect(img, s[0] + s[2] - 2 * K, s[1], K, s[3], _lit(glow))
	var ex: int = s[0] + 6 * K
	var ey: int = s[1] + s[3] / 2
	for i in 14 * K:
		var wy := int(round(sin(float(i) / (14.0 * K) * TAU) * 3.0 * K))
		_rect(img, ex + i, ey + wy - K, 1, 3 * K, _lit(Color(0.95, 0.95, 0.92)))
	var at: int = s[0] + 24 * K
	while at < s[0] + s[2] - 6 * K:
		var bw := rng.randi_range(2, 5) * K
		_rect(img, at, s[1] + 6 * K, bw, s[3] - 12 * K, _lit(Color(0.95, 0.95, 0.92) if rng.randf() < 0.75 else glow))
		at += bw + 2 * K
	# The round part beside the coin slot: a speaker grille.
	var g: Array = a["grille"]
	var gc := Vector2(g[0] + g[2] / 2.0, g[1] + g[3] / 2.0)
	_rect(img, g[0], g[1], g[2], g[3], Color(0.3, 0.31, 0.33))
	for j in int(g[3]):
		for i in int(g[2]):
			var d := Vector2(g[0] + i + 0.5, g[1] + j + 0.5).distance_to(gc)
			if d < g[2] / 2.0 - K:
				_px(img, g[0] + i, g[1] + j, Color(0.12, 0.12, 0.14) if (i + j) % 2 == 0 else Color(0.22, 0.22, 0.24))


func _paint_3(img: Image, rng: RandomNumberGenerator) -> void:
	var a := _areas(3)
	var d: Array = a["display"]
	_rect(img, d[0], d[1], d[2], d[3], Color(0.05, 0.05, 0.06))
	var pw := (int(d[2]) - 3 * K) / 2
	var ph := (int(d[3]) - 4 * K) / 3
	for r in 3:
		for c in 2:
			_food(img, rng, d[0] + K + c * (pw + K), d[1] + K + r * (ph + K), pw, ph)
	_label(img, rng, a["price"], Color(0.9, 0.2, 0.25), Color(1.0, 0.9, 0.3))
	_label(img, rng, a["side"], Color(0.85, 0.15, 0.2), Color(0.98, 0.95, 0.9))
	_poster(img, rng, a["ad"], Color(0.95, 0.85, 0.3), Color(0.8, 0.2, 0.15))
