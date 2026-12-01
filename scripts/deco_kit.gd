extends RefCounted
## Deco kit (1 Dec 2026, the detail queue; the user: "art-deco futurism for high society"). Crowns on downtown's
## towers (island.gd `_core_tower`, read back from `island.towers`), drawn after everything else in the island:
##   - stepped towers: a bronze cornice on the top tier, then three setbacks of pale stone with pilaster ribs up every
##     face, narrow warm-lit slots between the ribs of the upper two, stepped corner blocks, and a stepped needle with
##     a beacon on its tip; a warm uplight at the crown's foot;
##   - slab pairs: a bronze cornice and a stepped parapet (two setbacks, ribs, a raised centre) on each slab.
## Everything stays inside the top's footprint (pads hang off the walls: upper.gd `_pads` ran before this and is not
## told about it). No random numbers (hashes of the tower's position); nothing else moves.
## `LOWLIGHT_DECO=off` leaves it out (before/after pictures); `LOWLIGHT_DECO_STATS=1` prints counts.

const Tex := preload("res://scripts/textures.gd")

var isl
var stats := {"towers": 0, "slabs": 0, "ribs": 0, "slots": 0}


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_DECO") != "off"


func build(island) -> void:
	if not enabled():
		return
	isl = island
	var rng := RandomNumberGenerator.new()
	rng.seed = 120127
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if Tex.Hd.size() > 0 else tex
	isl._def("dk_stone", G.call(Tex.noise(rng, Color(0.56, 0.53, 0.47), 0.04), "wall"))
	isl._def("dk_rib", G.call(Tex.noise(rng, Color(0.66, 0.63, 0.56), 0.03), "wall"))
	isl._def("dk_bronze", G.call(Tex.noise(rng, Color(0.34, 0.27, 0.18), 0.06), "metal"))
	isl._def("dk_slot", Tex.noise(rng, Color(1.0, 0.82, 0.55), 0.0), 1.0)
	# The tallest tier of each stepped tower (tiers share their centre), and every slab.
	var tops := {}
	for part: Dictionary in isl.towers:
		var b: AABB = part["box"]
		var c := b.get_center()
		if part["kind"] == "slab":
			_slab(b)
			continue
		if part["kind"] != "tier":
			continue
		var key := Vector2i(roundi(c.x), roundi(c.z))
		if not tops.has(key) or (tops[key] as AABB).end.y < b.end.y:
			tops[key] = b
	for key in tops:
		_crown(tops[key])
	if OS.get_environment("LOWLIGHT_DECO_STATS") != "":
		print("DECO KIT: ", stats)


## How far the cornice may stand out from a roof at height `y` round `b`: flush where a landing pad hangs off it.
func _lip(b: AABB, y: float) -> float:
	for p: Dictionary in isl.upper.pads:
		var at: Vector3 = p["pos"]
		if absf(at.y - y) < 1.0 and b.grow(10.0).has_point(Vector3(at.x, b.get_center().y, at.z)):
			return 0.0
	return 0.6


func _h(v: Vector3, salt: int) -> int:
	return absi(hash(Vector4i(roundi(v.x * 4.0), roundi(v.y * 4.0), roundi(v.z * 4.0), salt)))


## A stepped crown on a square top tier.
func _crown(b: AABB) -> void:
	var s := minf(b.size.x, b.size.z)
	var c := b.get_center()
	var y := b.end.y
	var hv := _h(Vector3(c.x, y, c.z), 3)
	var lip := _lip(b, y)
	isl._box("dk_bronze", Vector3(c.x, y + 0.25, c.z), Vector3(s + lip, 0.5, s + lip), 2.0)
	y += 0.5
	var shares := [0.86, 0.66, 0.46]
	var tall: Array = [[3.4, 3.0, 2.6], [4.2, 3.2, 2.4], [2.8, 3.6, 3.2]][hv % 3]
	var k := clampf(s / 10.0, 0.7, 1.4)
	for t in 3:
		var w: float = s * shares[t]
		var h: float = tall[t] * k
		isl._box("dk_stone", Vector3(c.x, y + h / 2.0, c.z), Vector3(w, h, w), 3.0, false, "roof")
		_ribs(Vector3(c.x, y, c.z), w, h, t > 0)
		_corners(Vector3(c.x, y, c.z), w, h)
		isl._box("dk_bronze", Vector3(c.x, y + h + 0.1, c.z), Vector3(w + 0.3, 0.2, w + 0.3), 2.0)
		if t == 0:
			isl._light(Vector3(c.x + w * 0.6, y + 0.6, c.z + w * 0.6), Color(1.0, 0.78, 0.52), 1.1)
		y += h + 0.2
	# The needle: three stepped shafts and a beacon.
	var n: float = s * shares[2] * 0.22
	var lens := [s * 0.35, s * 0.45, s * 0.6]
	for t in 3:
		var nw: float = n * [1.0, 0.6, 0.3][t]
		var nl: float = lens[t] * k
		isl._box("dk_bronze", Vector3(c.x, y + nl / 2.0, c.z), Vector3(nw, nl, nw), 2.0)
		y += nl
	isl._box("beacon", Vector3(c.x, y + 0.25, c.z), Vector3(0.45, 0.45, 0.45), 0.0)
	stats["towers"] += 1


## Pilaster ribs up the four faces of a setback, `w` wide and `h` tall from `foot`; lit slots between them if `lit`.
func _ribs(foot: Vector3, w: float, h: float, lit: bool) -> void:
	var count := maxi(3, int(w / 1.3))
	if count % 2 == 0:
		count += 1
	var pitch := w / float(count + 1)
	for side in 4:
		var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var along := Vector3(absf(n.z), 0, absf(n.x))
		var face := foot + n * (w / 2.0)
		for i in count:
			var u := (float(i) - float(count - 1) / 2.0) * pitch
			var rib := face + along * u + n * 0.12 + Vector3(0, h / 2.0, 0)
			var size := along * 0.28 + n.abs() * 0.24 + Vector3(0, h, 0)
			isl._box("dk_rib", rib, size, 3.0)
			stats["ribs"] += 1
			if lit and i < count - 1 and i % 2 == 0:
				var slot := face + along * (u + pitch / 2.0) + n * 0.02 + Vector3(0, h * 0.55, 0)
				isl._box("dk_slot", slot, along * 0.22 + n.abs() * 0.06 + Vector3(0, h * 0.6, 0), 0.0)
				stats["slots"] += 1


## Stepped blocks at the four corners of a setback: the deco zigzag.
func _corners(foot: Vector3, w: float, h: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner := foot + Vector3(sx * w / 2.0, 0, sz * w / 2.0)
			for j in 3:
				var e := 0.9 - 0.25 * float(j)
				var bh := h * (1.0 - 0.22 * float(j)) + 0.3 * float(j)
				isl._box("dk_stone", corner - Vector3(sx, 0, sz) * (e / 2.0 - 0.05 * float(j)) + Vector3(0, bh / 2.0, 0), Vector3(e, bh, e), 2.0)


## A stepped parapet on a slab tower: cornice, two setbacks with ribs, a raised centre over the long side.
func _slab(b: AABB) -> void:
	var c := b.get_center()
	var y := b.end.y
	var sx := b.size.x
	var sz := b.size.z
	var long_x := sx >= sz
	var lip := _lip(b, y)
	isl._box("dk_bronze", Vector3(c.x, y + 0.25, c.z), Vector3(sx + lip, 0.5, sz + lip), 2.0)
	y += 0.5
	var lx := sx * 0.9
	var lz := sz * 0.84
	isl._box("dk_stone", Vector3(c.x, y + 1.2, c.z), Vector3(lx, 2.4, lz), 3.0, false, "roof")
	_slab_ribs(Vector3(c.x, y, c.z), lx, lz, 2.4, long_x)
	isl._box("dk_bronze", Vector3(c.x, y + 2.5, c.z), Vector3(lx + 0.3, 0.2, lz + 0.3), 2.0)
	y += 2.6
	var cx := (sx * 0.42) if long_x else sx * 0.7
	var cz := (sz * 0.7) if long_x else sz * 0.42
	isl._box("dk_stone", Vector3(c.x, y + 1.8, c.z), Vector3(cx, 3.6, cz), 3.0, false, "roof")
	_slab_ribs(Vector3(c.x, y, c.z), cx, cz, 3.6, long_x)
	isl._box("dk_bronze", Vector3(c.x, y + 3.7, c.z), Vector3(cx + 0.3, 0.2, cz + 0.3), 2.0)
	isl._light(Vector3(c.x, y + 0.5, c.z) + (Vector3(0, 0, cz * 0.7) if long_x else Vector3(cx * 0.7, 0, 0)), Color(1.0, 0.78, 0.52), 0.9)
	stats["slabs"] += 1


## Ribs and lit slots up the two long faces of a slab setback.
func _slab_ribs(foot: Vector3, wx: float, wz: float, h: float, long_x: bool) -> void:
	var span := wx if long_x else wz
	var depth := wz if long_x else wx
	var count := maxi(3, int(span / 1.4))
	var pitch := span / float(count + 1)
	for s in [-1.0, 1.0]:
		var n: Vector3 = Vector3(0, 0, s) if long_x else Vector3(s, 0, 0)
		var along: Vector3 = Vector3(1, 0, 0) if long_x else Vector3(0, 0, 1)
		var face := foot + n * (depth / 2.0)
		for i in count:
			var u := (float(i) - float(count - 1) / 2.0) * pitch
			isl._box("dk_rib", face + along * u + n * 0.12 + Vector3(0, h / 2.0, 0), along * 0.26 + n.abs() * 0.24 + Vector3(0, h, 0), 3.0)
			stats["ribs"] += 1
			if i % 3 == 1 and i < count - 1:
				isl._box("dk_slot", face + along * (u + pitch / 2.0) + n * 0.02 + Vector3(0, h * 0.5, 0), along * 0.2 + n.abs() * 0.06 + Vector3(0, h * 0.55, 0), 0.0)
				stats["slots"] += 1
