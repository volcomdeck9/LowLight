extends RefCounted
## Roof kit (1 Dec 2026, the detail queue): Tokyo rooftops on the old city's ordinary blocks (boulevards.gd `lots`,
## mid zone), drawn after facade_kit.gd and street_kit.gd from groundfloor.gd's building notes:
##   - a stair hut in one corner (concrete box, steel door facing the roof, an overhanging slab, a caged lamp);
##   - a steel guard rail round the parapet (posts and two rails), on most buildings;
##   - a panel water tank on a steel stand with a ladder, on some;
##   - a row of AC condensers along one edge, a satellite dish now and then.
## Everything keeps clear of what island.gd's `_roof` already stood there (`island.roof_items`) and of the signs on the
## walls (groundfloor.gd `avoids`). No random numbers: hashes of the building's position. Nothing is solid (no one walks
## the roofs yet). `LOWLIGHT_ROOF=off` leaves it out; `LOWLIGHT_ROOF_STATS=1` prints counts.

const Props := preload("res://scripts/expansion/flats_props.gd")
const Tex := preload("res://scripts/textures.gd")

var isl
var w
var dd
var stats := {"roofs": 0, "huts": 0, "rails": 0, "tanks": 0, "condensers": 0, "dishes": 0}
var _items := {}           # Vector2i cell -> [AABB] taken on roofs there


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_ROOF") != "off"


func build(island) -> void:
	if not enabled():
		return
	isl = island
	w = island.w
	dd = island.blvd
	var rng := RandomNumberGenerator.new()
	rng.seed = 120129
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if Tex.Hd.size() > 0 else tex
	isl._def("rk_hut", G.call(Tex.noise(rng, Color(0.47, 0.46, 0.43), 0.05), "wall"))
	isl._def("rk_door", G.call(Tex.noise(rng, Color(0.24, 0.26, 0.27), 0.04), "paint"))
	isl._def("rk_tank", G.call(Tex.noise(rng, Color(0.62, 0.63, 0.6), 0.03), "plastic"))
	isl._def("rk_steel", G.call(Tex.noise(rng, Color(0.2, 0.2, 0.19), 0.06), "metal"))
	for a: AABB in isl.roof_items:
		_take(a)
	for a: AABB in isl.gf.avoids:
		_take(a)
	for b: Dictionary in isl.gf.notes:
		var pos: Vector3 = b["pos"]
		var cell: Vector2i = w.cell_at(pos)
		if not isl.blvd.lots.has(cell) or b["kind"] != "" or b["zone"] != "mid":
			continue
		_roof(b)
	if OS.get_environment("LOWLIGHT_ROOF_STATS") != "":
		print("ROOF KIT: ", stats)


func _take(a: AABB) -> void:
	var cell: Vector2i = w.cell_at(a.get_center())
	if not _items.has(cell):
		_items[cell] = []
	_items[cell].append(a)


func _free(a: AABB) -> bool:
	for b: AABB in _items.get(w.cell_at(a.get_center()), []):
		if b.grow(0.25).intersects(a):
			return false
	return true


func _h(v: Vector3, salt: int) -> int:
	return absi(hash(Vector4i(roundi(v.x * 4.0), roundi(v.y * 4.0), roundi(v.z * 4.0), salt)))


func _roof(b: Dictionary) -> void:
	var pos: Vector3 = b["pos"]
	var size: Vector3 = b["size"]
	var top := pos.y + size.y / 2.0
	if top < 9.0 or size.x < 5.5 or size.z < 5.5:
		return
	stats["roofs"] += 1
	var h := _h(pos, 7)
	var hx := size.x / 2.0 - 0.24      # inside the parapet
	var hz := size.z / 2.0 - 0.24
	# The stair hut in the first free corner, starting from a hashed one.
	var hut := Vector3(2.4, 2.5, 2.6)
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var first := h % 4
	var cx := 0.0
	var cz := 0.0
	var used := -1
	for k in 4:
		var cc: Vector2 = corners[(first + k) % 4]
		var hc := Vector3(pos.x + cc.x * (hx - hut.x / 2.0), top + hut.y / 2.0, pos.z + cc.y * (hz - hut.z / 2.0))
		var hbox := AABB(hc - hut / 2.0, hut)
		if not _free(hbox):
			continue
		_take(hbox)
		used = (first + k) % 4
		cx = cc.x
		cz = cc.y
		isl._box("rk_hut", hc, hut, 2.5, false, "roof")
		isl._box("rk_hut", hc + Vector3(0, hut.y / 2.0 + 0.08, 0), Vector3(hut.x + 0.5, 0.16, hut.z + 0.5), 2.0)
		isl._box("rk_door", Vector3(hc.x - cx * (hut.x / 2.0 + 0.02), top + 1.0, hc.z), Vector3(0.05, 2.0, 0.9), 0.0)
		isl._box("lamp_cool", Vector3(hc.x - cx * (hut.x / 2.0 + 0.1), top + 2.25, hc.z), Vector3(0.14, 0.14, 0.3), 0.0)
		if (h >> 3) % 3 == 0:
			isl._light(Vector3(hc.x - cx * (hut.x / 2.0 + 1.2), top + 2.2, hc.z), Color(0.85, 0.92, 1.0), 0.35)
		stats["huts"] += 1
		break
	if used < 0:
		cx = 1.0 if h % 2 == 0 else -1.0
		cz = 1.0 if (h >> 1) % 2 == 0 else -1.0
	# The guard rail round the parapet.
	if (h >> 2) % 4 != 0:
		_rail(pos, top, hx, hz)
	# A panel water tank on a stand in another free corner (opposite first).
	if (h >> 4) % 5 < 3:
		var tank := Vector3(1.9, 1.5, 1.9)
		var placed := false
		if used >= 0 and (h >> 9) % 2 == 0:
			# On the stair hut's roof, the Tokyo way.
			var hc := Vector3(pos.x + cx * (hx - hut.x / 2.0), 0.0, pos.z + cz * (hz - hut.z / 2.0))
			var base := top + hut.y + 0.16
			_tank(Vector3(hc.x, base + 0.6 + tank.y / 2.0, hc.z), tank, base, -cx)
			placed = true
		for k in [2, 1, 3]:
			if placed:
				break
			var cc: Vector2 = corners[(maxi(used, 0) + k) % 4]
			var tc := Vector3(pos.x + cc.x * (hx - 1.3), top + 1.0 + tank.y / 2.0, pos.z + cc.y * (hz - 1.3))
			var tbox := AABB(Vector3(tc.x - 1.1, top, tc.z - 1.1), Vector3(2.2, 2.6, 2.2))
			if _free(tbox):
				_take(tbox)
				_tank(tc, tank, top, -cc.x)
				placed = true
	# A row of condensers along the edge between them.
	var row_z := pos.z - cz * (hz - 0.45)
	var n := 2 + (h >> 6) % 3
	var x0 := pos.x + cx * (hx - hut.x - 1.0)
	for i in n:
		var ux := x0 - cx * (float(i) * 1.0)
		var u := AABB(Vector3(ux - 0.45, top, row_z - 0.25), Vector3(0.9, 0.75, 0.5))
		if absf(ux - pos.x) > hx - 0.5 or not _free(u):
			continue
		_take(u)
		_condenser(Vector3(ux, top, row_z), Vector3(0, 0, cz))
	# Now and then a satellite dish.
	if (h >> 8) % 4 == 0:
		var dc := Vector3(pos.x + cx * (hx - 0.6), top, pos.z - cz * (hz * 0.2))
		var dbox := AABB(dc + Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.6, 1.2))
		if _free(dbox):
			_take(dbox)
			isl._box("rk_steel", dc + Vector3(0, 0.45, 0), Vector3(0.08, 0.9, 0.08), 0.0)
			isl._box("rk_tank", dc + Vector3(0, 1.15, 0), Vector3(0.12, 0.9, 0.9), 0.0)
			isl._box("rk_steel", dc + Vector3(-0.35 * cx, 1.15, 0), Vector3(0.5, 0.05, 0.05), 0.0)
			stats["dishes"] += 1


## Posts every 1.5 m and two rails just inside the parapet, 1.1 m over the roof.
func _rail(pos: Vector3, top: float, hx: float, hz: float) -> void:
	var y := top
	for side in 4:
		var along_x := side < 2
		var s := -1.0 if side % 2 == 0 else 1.0
		var half := hx if along_x else hz
		var edge := Vector3(pos.x, y, pos.z + s * (hz - 0.08)) if along_x else Vector3(pos.x + s * (hx - 0.08), y, pos.z)
		var t := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var count := maxi(2, int(half * 2.0 / 1.5) + 1)
		for i in count:
			var p := edge + t * (-half + 0.1 + (half * 2.0 - 0.2) * float(i) / float(count - 1))
			isl._box("rk_steel", p + Vector3(0, 0.55, 0), Vector3(0.05, 1.1, 0.05), 0.0)
		for ry in [0.55, 1.1]:
			isl._box("rk_steel", edge + Vector3(0, ry, 0), t * (half * 2.0 - 0.2) + Vector3(0.04, 0.04, 0.04) - t * 0.04, 0.0)
	stats["rails"] += 1


## A panel water tank: the tank with a panel grid of ribs, a hatch, four legs, cross braces and a ladder on side `lx`.
func _tank(c: Vector3, s: Vector3, top: float, lx: float) -> void:
	isl._box("rk_tank", c, s, 1.0)
	for k in [-1.0, 0.0, 1.0]:
		isl._box("rk_tank", c + Vector3(k * s.x * 0.33, 0, 0), Vector3(0.05, s.y + 0.04, s.z + 0.05), 1.0)
		isl._box("rk_tank", c + Vector3(0, 0, k * s.z * 0.33), Vector3(s.x + 0.05, s.y + 0.04, 0.05), 1.0)
	isl._box("rk_tank", c + Vector3(0, -s.y * 0.2, 0), Vector3(s.x + 0.06, 0.05, s.z + 0.06), 1.0)
	isl._box("rk_steel", c + Vector3(0.4, s.y / 2.0 + 0.05, 0.4), Vector3(0.6, 0.1, 0.6), 0.0)
	var leg := c.y - s.y / 2.0 - top
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			isl._box("rk_steel", Vector3(c.x + a * (s.x / 2.0 - 0.1), top + leg / 2.0, c.z + b * (s.z / 2.0 - 0.1)), Vector3(0.1, leg, 0.1), 0.0)
	isl._box("rk_steel", Vector3(c.x, top + leg - 0.05, c.z), Vector3(s.x, 0.1, s.z), 0.0)
	# The ladder up the side facing `lx`.
	var lxp := c.x + lx * (s.x / 2.0 + 0.12)
	for e in [-0.22, 0.22]:
		isl._box("rk_steel", Vector3(lxp, top + (c.y + s.y / 2.0 - top) / 2.0, c.z + e), Vector3(0.04, c.y + s.y / 2.0 - top, 0.04), 0.0)
	var rungs := int((c.y + s.y / 2.0 - top) / 0.35)
	for r in rungs:
		isl._box("rk_steel", Vector3(lxp, top + 0.3 + 0.35 * float(r), c.z), Vector3(0.03, 0.03, 0.44), 0.0)
	stats["tanks"] += 1


## A condenser on the roof, its fan facing `n`.
func _condenser(foot: Vector3, n: Vector3) -> void:
	var c := foot + Vector3(0, 0.38, 0)
	isl._box("fk_ac", c, Vector3(0.85, 0.66, 0.36), 0.0)
	isl._box("fk_grille", c + n * 0.19 + Vector3(0.12, 0, 0), Vector3(0.44, 0.44, 0.02), 0.0)
	isl._box("rk_steel", foot + Vector3(0, 0.025, 0), Vector3(0.9, 0.05, 0.45), 0.0)
	stats["condensers"] += 1
