extends RefCounted
## Facade kit (1 Dec 2026, the detail queue's first building batch; the user wants buildings that read as buildings,
## "not just applied patterns"). Real shapes on the street faces of the old city's ordinary blocks (boulevards.gd
## `lots`: mid and dock, not the ward, downtown, avenues or markets), drawn after the ground floors:
##   - a string course over the shop storey and a cornice under the roof's parapet, on every face;
##   - by a hash of the building, one of three types:
##       "flats"   (Tokyo apartment block): balconies with solid parapets up a run of bays, every storey;
##       "zakkyo"  (mixed-use tenant building): AC units hung on the wall, a stack of lit blade signs at a corner;
##       "office"  (plain): string courses every two storeys, AC units sparser;
##   - a downpipe at one end of one street face; AC units on most types.
## Storeys and bays follow the facade textures' grid (2.5 m in world space from y = 0 and x / z = 0: the textures
## tile every 5 m with two storeys and two bays a tile), so slabs and ledges fall between the painted windows.
## No random numbers: everything comes from a hash of the building's position and the face, so nothing else moves.
## Faces that front no street (dist from the block's centre under groundfloor.gd STREET_FACE and not a boulevard
## face) or that another building stands right in front of (groundfloor.gd `_blocked_ahead`) get nothing.
## `LOWLIGHT_FACADE=off` leaves it all out (before/after pictures); `LOWLIGHT_FACADE_STATS=1` prints counts.

const Props := preload("res://scripts/expansion/flats_props.gd")
const Tex := preload("res://scripts/textures.gd")

const STOREY := 2.5        # the facade textures' storey and bay
const FIRST := 5.0         # the first upper storey's floor (the shop storey's band tops out at 3.4)
const AC_SIZE := Vector3(0.8, 0.58, 0.32)

var isl
var w
var dd                     # something with batch / tri / _count / solid for flats_props.gd's helpers (boulevards.gd)
var stats := {"buildings": 0, "faces": 0, "balconies": 0, "ac": 0, "signs": 0, "pipes": 0}
var _avoid := {}           # Vector2i cell -> [AABB] signs already on walls there


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_FACADE") != "off"


func build(island) -> void:
	if not enabled():
		return
	isl = island
	w = island.w
	dd = island.blvd
	var rng := RandomNumberGenerator.new()
	rng.seed = 120126
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if Tex.Hd.size() > 0 else tex
	isl._def("fk_ac", G.call(Tex.noise(rng, Color(0.52, 0.53, 0.5), 0.05), "metal"))
	isl._def("fk_grille", G.call(Tex.noise(rng, Color(0.12, 0.12, 0.12), 0.08), "metal"))
	isl._def("fk_slab", G.call(Tex.noise(rng, Color(0.44, 0.43, 0.41), 0.05), "wall"))
	isl._def("fk_parapet", G.call(Tex.noise(rng, Color(0.5, 0.49, 0.46), 0.04), "wall"))
	for a in isl.gf.avoids:
		var cell: Vector2i = w.cell_at(a.get_center())
		if not _avoid.has(cell):
			_avoid[cell] = []
		_avoid[cell].append(a)
	for b: Dictionary in isl.gf.notes:
		var pos: Vector3 = b["pos"]
		var cell: Vector2i = w.cell_at(pos)
		if not isl.blvd.lots.has(cell) or b["kind"] != "":
			continue
		_building(b, cell)
	if OS.get_environment("LOWLIGHT_FACADE_STATS") != "":
		print("FACADE KIT: ", stats)


func _h(v: Vector3, salt: int) -> int:
	return absi(hash(Vector4i(roundi(v.x * 4.0), roundi(v.y * 4.0), roundi(v.z * 4.0), salt)))


func _building(b: Dictionary, cell: Vector2i) -> void:
	var pos: Vector3 = b["pos"]
	var size: Vector3 = b["size"]
	var top := pos.y + size.y / 2.0
	if top < 7.0:
		return                                     # sheds and kiosks: nothing to hang storeys on
	var c := Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))
	var hb := _h(pos, 1)
	var kind: String = ["flats", "zakkyo", "office", "flats", "zakkyo"][hb % 5]
	if b["zone"] == "dock":
		kind = "office"
	stats["buildings"] += 1
	var piped := false
	for side in 4:
		var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var t := Vector3.UP.cross(n)
		var half_n: float = absf(size.dot(n)) / 2.0
		var width: float = absf(size.dot(t))
		var plane := pos + n * half_n
		plane.y = 0.0
		var dist := (plane - c).dot(n)
		if dist < isl.gf.STREET_FACE and not isl.blvd.fronts(plane, n):
			continue
		if isl.gf._blocked_ahead(plane, n, t, width, b, isl.gf._by_cell.get(cell, [])):
			continue
		stats["faces"] += 1
		_face(plane, n, t, width, top, kind, _h(plane, side + 7), cell)
		if not piped and width > 3.0:
			piped = true
			var pp := plane + n * 0.12 + t * (width / 2.0 - 0.25)
			Props.cyl(dd, "fk_grille", pp, 0.065, top - 0.6, 6, dd.MIDT, 0.0, 4.0, "")
			Props.beam(dd, "fk_grille", pp + Vector3(0, top - 0.6, 0), pp - n * 0.1 + Vector3(0, top - 0.2, 0), 0.12, dd.NEAR)
			stats["pipes"] += 1


## One street face: `plane` its foot's middle, `n` out, `t` along, `width`, `top` its height.
func _face(plane: Vector3, n: Vector3, t: Vector3, width: float, top: float, kind: String, hf: int, cell: Vector2i) -> void:
	# String course over the shop storey, cornice under the parapet.
	_band(plane, n, t, width, 3.55, 0.16, 0.14)
	_band(plane, n, t, width, top - 0.55, 0.3, 0.32)
	var storeys: Array[float] = []
	var y := FIRST
	while y + STOREY <= top - 0.8:
		storeys.append(y)
		y += STOREY
	if storeys.is_empty():
		return
	# Bays: the world's 2.5 m grid along the face, whole bays only, kept 0.5 m off the corners.
	var a0 := (plane - t * (width / 2.0)).dot(t)
	var a1 := a0 + width
	var bays: Array[float] = []
	var k := ceilf((a0 + 0.5) / STOREY)
	while k * STOREY + STOREY <= a1 - 0.5:
		bays.append(k * STOREY + STOREY / 2.0)
		k += 1.0
	var base := plane - t * plane.dot(t)          # the face's line through along = 0
	if kind == "office":
		for i in range(1, storeys.size(), 2):
			_band(plane, n, t, width, storeys[i] - 0.06, 0.1, 0.12)
	if kind == "flats" and bays.size() >= 2:
		# A run of balconies: every other bay, or the whole face on a hash.
		var every := 1 if hf % 3 == 0 else 2
		for i in bays.size():
			if i % every != (hf >> 3) % every:
				continue
			for s in storeys:
				_balcony(base + t * bays[i], n, t, s, cell)
	var ac_share := 0.0
	match kind:
		"zakkyo": ac_share = 0.34
		"flats": ac_share = 0.16
		_: ac_share = 0.1
	for i in bays.size():
		for j in storeys.size():
			var hv := absi(hash(Vector3i(hf, i, j)))
			if float(hv % 100) / 100.0 >= ac_share:
				continue
			if kind == "flats" and bays.size() >= 2:
				continue                           # their units stand on the balconies
			var off := (0.55 if hv % 2 == 0 else -0.55)
			var at := base + t * (bays[i] + off) + Vector3(0, storeys[j] + 0.25, 0)
			_ac(at, n, t, cell)
	if kind == "zakkyo" and storeys.size() >= 2 and width >= 4.0:
		_sign_stack(plane, n, t, width, storeys, hf, cell)


## A horizontal band along the face: `out` metres proud, `h` tall, its middle at `y`.
func _band(plane: Vector3, n: Vector3, t: Vector3, width: float, y: float, out: float, h: float) -> void:
	var size := (t.abs() * (width + out * 2.0) + n.abs() * out + Vector3(0, h, 0))
	isl._box("fk_slab", plane + n * (out / 2.0) + Vector3(0, y, 0), size, 2.0)


func _blocked(box: AABB, cell: Vector2i) -> bool:
	for a: AABB in _avoid.get(cell, []):
		if a.intersects(box):
			return true
	return false


## A balcony: a slab, a solid front parapet with a rail cap, two side panels; an AC unit on it now and then.
func _balcony(foot: Vector3, n: Vector3, t: Vector3, y: float, cell: Vector2i) -> void:
	var wide := 2.2
	var deep := 0.95
	var mid := foot + n * (deep / 2.0) + Vector3(0, y, 0)
	var box := AABB(mid - (t.abs() * wide + n.abs() * deep + Vector3(0, 2.0, 0)) / 2.0 + Vector3(0, 1.0, 0),
		t.abs() * wide + n.abs() * deep + Vector3(0, 2.0, 0))
	if _blocked(box, cell):
		return
	isl._box("fk_slab", mid + Vector3(0, -0.07, 0), t.abs() * wide + n.abs() * deep + Vector3(0, 0.14, 0), 2.0)
	isl._box("fk_parapet", foot + n * (deep - 0.05) + Vector3(0, y + 0.5, 0), t.abs() * wide + n.abs() * 0.1 + Vector3(0, 1.0, 0), 2.0)
	isl._box("fk_grille", foot + n * (deep - 0.05) + Vector3(0, y + 1.03, 0), t.abs() * (wide + 0.02) + n.abs() * 0.14 + Vector3(0, 0.05, 0), 1.0)
	for e in [-1.0, 1.0]:
		isl._box("fk_parapet", foot + t * (e * (wide / 2.0 - 0.04)) + n * (deep / 2.0) + Vector3(0, y + 0.5, 0),
			t.abs() * 0.08 + n.abs() * deep + Vector3(0, 1.0, 0), 2.0)
	stats["balconies"] += 1
	var hv := absi(hash(Vector3i(roundi(foot.x * 4.0), roundi(y * 4.0), roundi(foot.z * 4.0))))
	if hv % 4 == 0:
		_unit(foot + t * 0.45 + n * 0.45 + Vector3(0, y, 0), n, t)


## An AC unit hung on the wall on two brackets, its foot at `at` (on the wall's face).
func _ac(at: Vector3, n: Vector3, t: Vector3, cell: Vector2i) -> void:
	var c := at + n * (AC_SIZE.z / 2.0 + 0.05) + Vector3(0, AC_SIZE.y / 2.0, 0)
	var box := AABB(c - (t.abs() * AC_SIZE.x + n.abs() * AC_SIZE.z + Vector3(0, AC_SIZE.y, 0)) / 2.0,
		t.abs() * AC_SIZE.x + n.abs() * AC_SIZE.z + Vector3(0, AC_SIZE.y, 0))
	if _blocked(box, cell):
		return
	for e in [-0.28, 0.28]:
		Props.beam(dd, "fk_grille", at + t * e + Vector3(0, -0.02, 0), at + t * e + n * 0.42 + Vector3(0, -0.02, 0), 0.04, dd.NEAR)
	_unit(at + n * 0.05, n, t)


## The unit itself, standing on `foot` with its back to the wall: case, a dark round fan grille, a pipe down.
func _unit(foot: Vector3, n: Vector3, t: Vector3) -> void:
	var c := foot + n * (AC_SIZE.z / 2.0) + Vector3(0, AC_SIZE.y / 2.0, 0)
	isl._box("fk_ac", c, t.abs() * AC_SIZE.x + n.abs() * AC_SIZE.z + Vector3(0, AC_SIZE.y, 0), 0.0)
	isl._box("fk_grille", c + n * (AC_SIZE.z / 2.0) + t * 0.12, t.abs() * 0.42 + n.abs() * 0.02 + Vector3(0, 0.42, 0), 0.0)
	Props.beam(dd, "fk_grille", c - t * 0.32 - n * 0.1 + Vector3(0, -0.2, 0), c - t * 0.32 - n * 0.12 + Vector3(0, -0.9, 0), 0.03, dd.NEAR)
	stats["ac"] += 1


## A tenant building's sign stack: lit blade signs one above another at the face's end nearest a corner, sticking out
## over the pavement, on a steel rail.
func _sign_stack(plane: Vector3, n: Vector3, t: Vector3, width: float, storeys: Array[float], hf: int, cell: Vector2i) -> void:
	var e := 1.0 if hf % 2 == 0 else -1.0
	var foot := plane + t * (e * (width / 2.0 - 0.45))
	var count := mini(storeys.size(), 2 + (hf >> 4) % 4)
	var lit := false
	var placed := 0
	for i in count:
		var y := 4.2 + float(i) * 1.95
		var c := foot + n * 0.65 + Vector3(0, y + 0.8, 0)
		var size := n.abs() * 0.9 + t.abs() * 0.16 + Vector3(0, 1.6, 0)
		if _blocked(AABB(c - size / 2.0, size), cell):
			continue
		var key := "sign%d" % (absi(hash(Vector2i(hf, i))) % w.NEON.size())
		isl._box(key, c, size, 0.0)
		isl.gf.avoids.append(AABB(c - size / 2.0, size))
		stats["signs"] += 1
		placed += 1
		if not lit:
			lit = true
			isl._light(c + n * 0.6, w.NEON[absi(hash(Vector2i(hf, i))) % w.NEON.size()], 0.7)
	if placed > 0:
		isl._box("fk_grille", foot + n * 0.2 + Vector3(0, 4.2 + count * 1.95 / 2.0, 0), n.abs() * 0.4 + t.abs() * 0.08 + Vector3(0, count * 1.95, 0), 1.0)
