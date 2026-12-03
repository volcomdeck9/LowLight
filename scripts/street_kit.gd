extends RefCounted
## Street kit (1 Dec 2026, the detail queue, "neo-Tokyo" streets): the things that make the old city's side streets
## read as Tokyo back streets, on every ordinary block (boulevards.gd `lots`):
##   - concrete utility poles at the kerb of each block's own two streets (+x and +z), with a crossarm, now and then a
##     pole transformer and a small plate ad, and overhead wires sagging from pole to pole along the street and across
##     the crossing to the next block's pole, plus a service drop to a building now and then;
##   - vending machines filling the gaps between buildings along a street face (vending.gd's models, facing the street;
##     the squeeze in boulevards.gd leaves such gaps), lit softly;
##   - an orange-poled traffic mirror on one corner of some blocks.
## Boulevard sides get no poles (their lamps and trees are boulevards.gd's). Nothing draws a random number: choices
## are hashes of positions, so nothing else in the city moves. Poles keep clear of the street lamps and of the
## pavement props groundfloor.gd collected (`_obstacles`).
## `LOWLIGHT_STREETKIT=off` leaves it out; `LOWLIGHT_STREETKIT_STATS=1` prints counts.

const Props := preload("res://scripts/expansion/flats_props.gd")
const Vend := preload("res://scripts/vending.gd")
const Tex := preload("res://scripts/textures.gd")

const POLE_U := 9.55       # pole line from the block's centre (the kerb is at 10)
const POLE_AT := 7.6       # poles stand this far either way along the block side from its middle
const WIRE_Y := 8.6
const ARM := 0.7           # half the crossarm
const DECK_CLEAR := 11.0   # no pole within a metre of a road deck lower than this (a 9.4 m pole and the 0.8 m slab;
                           # it was 9: round 3's Crown ramp profile put a pole's crossarm into the north ramp's underside)

var isl
var w
var dd
var stats := {"poles": 0, "spans": 0, "drops": 0, "vending": 0, "mirrors": 0}
var _lamps := {}           # Vector2i cell -> [Vector3] street lamp lights (y 4.2)
var _poles := {}           # [cell, side] -> [Vector3 top-of-pole points] for the wires


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_STREETKIT") != "off"


func build(island) -> void:
	if not enabled():
		return
	isl = island
	w = island.w
	dd = island.blvd
	var rng := RandomNumberGenerator.new()
	rng.seed = 120127
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if Tex.Hd.size() > 0 else tex
	isl._def("sk_pole", G.call(Tex.noise(rng, Color(0.47, 0.46, 0.44), 0.06), "wall"))
	isl._def("sk_wire", G.call(Tex.noise(rng, Color(0.04, 0.04, 0.045), 0.02), "plastic"))
	isl._def("sk_orange", G.call(Tex.noise(rng, Color(0.62, 0.32, 0.12), 0.05), "paint"))
	isl._def("sk_tyre", G.call(Tex.noise(rng, Color(0.05, 0.05, 0.05), 0.03), "plastic"))
	isl._def("sk_pot", G.call(Tex.noise(rng, Color(0.38, 0.3, 0.24), 0.05), "plastic"))
	isl._def("sk_mirror", Tex.noise(rng, Color(0.55, 0.6, 0.66), 0.08), 0.15)
	for p: Vector3 in isl.lights_pos:
		if is_equal_approx(p.y, 4.2):
			var cell: Vector2i = w.cell_at(p)
			if not _lamps.has(cell):
				_lamps[cell] = []
			_lamps[cell].append(p)
	var cells: Array = isl.blvd.lots.keys()
	cells.sort()
	for cell: Vector2i in cells:
		for ax in [0, 2]:
			if not _boulevard(cell, ax, 1.0):
				_poles_along(cell, ax)
	for cell: Vector2i in cells:
		for ax in [0, 2]:
			_wires(cell, ax)
		if not isl.blvd.open_lots.has(cell):
			_vending(cell)
		if isl._cell_hash(cell) % 3 == 1:
			_mirror(cell)
	for bay: Dictionary in isl.gf.bays:
		var o: Vector3 = bay["o"]
		var cell: Vector2i = w.cell_at(o + (bay["n"] as Vector3) * 0.5)
		if not isl.blvd.lots.has(cell) or bay["zone"] != "mid":
			continue
		var h := absi(hash(Vector3i(roundi(o.x * 4.0), roundi(float(bay["b0"]) * 4.0), roundi(o.z * 4.0))))
		if bay["name"] == "shutter" and (bay["room"] as Vector2).x >= 0.9 and h % 3 == 0:
			_bikes(bay, h)
		elif bay["name"] in ["shop", "noodle", "clinic"] and (bay["room"] as Vector2).x >= 0.5 and h % 2 == 0:
			_pots(bay, h)
	if OS.get_environment("LOWLIGHT_STREETKIT_STATS") != "":
		print("STREET KIT: ", stats)


func _boulevard(cell: Vector2i, ax: int, s: float) -> bool:
	for m in isl.blvd.maps.get(cell, []):
		if m[0] == ax and float(m[2]) == s:
			return true
	return false


func _centre(cell: Vector2i) -> Vector3:
	return Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))


## The two poles on the cell's own street on axis `ax` (the street on its + side).
func _poles_along(cell: Vector2i, ax: int) -> void:
	var c := _centre(cell)
	var out := Vector3(1, 0, 0) if ax == 0 else Vector3(0, 0, 1)
	var along := Vector3(0, 0, 1) if ax == 0 else Vector3(1, 0, 0)
	var tops: Array = []
	for e in [-1.0, 1.0]:
		var foot: Vector3 = c + out * POLE_U + along * (e * POLE_AT) + Vector3(0, 0.06, 0)
		foot = _clear(cell, foot, along)
		if is_nan(foot.x):
			continue
		_pole(foot, out, along)
		tops.append(foot)
	_poles[[cell, ax]] = tops


## A foot moved along the street until it is clear of lamps and pavement props, or NAN.
func _clear(cell: Vector2i, foot: Vector3, along: Vector3) -> Vector3:
	for shift in [0.0, -1.6, 1.6, -3.0, 3.0]:
		var p: Vector3 = foot + along * shift
		var ok := true
		for l: Vector3 in _lamps.get(cell, []):
			if Vector2(l.x - p.x, l.z - p.z).length() < 2.4:
				ok = false
		for a: AABB in isl.gf._obstacles.get(cell, []):
			if a.grow(0.35).has_point(Vector3(p.x, 0.5, p.z)):
				ok = false
		# Not against a slip road's barrier where its foot runs down the street (the road audit: poles touched them).
		var deck: float = w.roads.deck_height(Vector3(p.x, 0.0, p.z), 1.0)
		if not is_nan(deck) and deck < DECK_CLEAR:
			ok = false
		# Not past the kerb of a boulevard or a frontage lane along the block's other side (the road audit, 2 Dec
		# 2026: a corner pole stood in the Crown ramps' frontage lanes).
		for m in isl.blvd.maps.get(cell, []):
			var kerb: float = float(m[1]) - float(m[2]) * isl.blvd.kerb_of(m)
			if (float(m[2]) > 0.0 and p[m[0]] > kerb - 0.4) or (float(m[2]) < 0.0 and p[m[0]] < kerb + 0.4):
				ok = false
		if ok:
			return p
	return Vector3(NAN, NAN, NAN)


func _pole(foot: Vector3, out: Vector3, along: Vector3) -> void:
	var h := absi(hash(Vector3i(roundi(foot.x * 4.0), 3, roundi(foot.z * 4.0))))
	Props.cyl(dd, "sk_pole", foot, 0.17, 9.4, 8, dd.MIDT, 0.0, 4.0, "sk_pole", 0.0, 0.12)
	var arm_y := WIRE_Y + 0.12
	Props.beam(dd, "fk_grille", foot + out * ARM + Vector3(0, arm_y, 0), foot - out * ARM + Vector3(0, arm_y, 0), 0.1, dd.NEAR)
	for k in [-1.0, 0.0, 1.0]:
		isl._box("sk_pole", foot + out * (k * ARM * 0.9) + Vector3(0, arm_y + 0.12, 0), Vector3(0.08, 0.14, 0.08), 0.0)
	if h % 3 == 0:
		# A pole transformer, bolted on the street side.
		Props.cyl(dd, "fk_ac", foot + out * 0.42 + Vector3(0, 6.6, 0), 0.26, 0.85, 8, dd.NEAR, 0.0, 0.85, "fk_grille")
		Props.beam(dd, "fk_grille", foot + Vector3(0, 7.0, 0), foot + out * 0.42 + Vector3(0, 7.0, 0), 0.06, dd.NEAR)
	if h % 4 == 1:
		# A small plate ad on the pole, facing along the street.
		var key := "sign%d" % ((h >> 3) % w.NEON.size())
		isl._box(key, foot + Vector3(0, 2.6, 0) - out * 0.02, (along * 0.04 + out * 0.32).abs() + Vector3(0, 1.1, 0), 0.0)
	isl._solid(foot + Vector3(0, 2.0, 0), Vector3(0.32, 4.0, 0.32))
	stats["poles"] += 1


## Wires: between this side's two poles, and on across the crossing to the next block's first pole on the same line.
func _wires(cell: Vector2i, ax: int) -> void:
	var tops: Array = _poles.get([cell, ax], [])
	if tops.is_empty():
		return
	var out := Vector3(1, 0, 0) if ax == 0 else Vector3(0, 0, 1)
	if tops.size() == 2:
		_span(tops[0], tops[1], out)
	var next := cell + (Vector2i(0, 1) if ax == 0 else Vector2i(1, 0))
	var there: Array = _poles.get([next, ax], [])
	if not there.is_empty():
		_span(tops[tops.size() - 1], there[0], out)
	# A service drop from a pole to a wall, now and then.
	for t: Vector3 in tops:
		var h := absi(hash(Vector3i(roundi(t.x * 4.0), 9, roundi(t.z * 4.0))))
		if h % 2 == 0:
			var wall := t - out * (POLE_U - 7.0 + 0.05) + Vector3(0, 6.2 + float(h % 5) * 0.4, 0)
			_sag(t + Vector3(0, WIRE_Y - 0.5, 0), wall, 0.25, 4)
			stats["drops"] += 1


func _span(a: Vector3, b: Vector3, out: Vector3) -> void:
	var lift := Vector3(0, WIRE_Y + 0.22, 0)
	for k in [-1.0, 0.0, 1.0]:
		_sag(a + lift + out * (k * ARM * 0.9), b + lift + out * (k * ARM * 0.9), 0.35 + 0.08 * (k + 1.0), 6)
	_sag(a + Vector3(0, WIRE_Y - 1.4, 0), b + Vector3(0, WIRE_Y - 1.4, 0), 0.55, 6)
	stats["spans"] += 1


## A wire from p to q, hanging `sag` metres at its middle, in `n` straight pieces.
func _sag(p: Vector3, q: Vector3, sag: float, n: int) -> void:
	var prev := p
	for i in range(1, n + 1):
		var f := float(i) / float(n)
		var pt := p.lerp(q, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
		Props.beam(dd, "sk_wire", prev, pt, 0.025, dd.NEAR)
		prev = pt


## Vending machines in the gaps between buildings along each street face of the block.
func _vending(cell: Vector2i) -> void:
	var c := _centre(cell)
	var lot: Dictionary = isl.blvd.lots[cell]
	var near: Array = isl.gf._by_cell.get(cell, [])
	for side in 4:
		var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var ax := 0 if n.x != 0.0 else 2
		var tax := 2 - ax
		var span: Vector2 = lot[ax]
		var edge: float = span.y if (n.x + n.z) > 0.0 else span.x
		var tspan: Vector2 = lot[tax]
		var taken: Array = []
		for b: Dictionary in near:
			var pos: Vector3 = b["pos"]
			var size: Vector3 = b["size"]
			var face: float = pos[ax] + (n[ax]) * size[ax] / 2.0
			if absf(face - edge) > 0.7:
				continue
			taken.append(Vector2(pos[tax] - size[tax] / 2.0, pos[tax] + size[tax] / 2.0))
		if taken.is_empty():
			continue
		taken.sort_custom(func(a: Vector2, b2: Vector2) -> bool: return a.x < b2.x)
		var cursor := tspan.x + 0.4
		var gaps: Array = []
		for t: Vector2 in taken:
			if t.x - cursor >= 0.9:
				gaps.append(Vector2(cursor, t.x))
			cursor = maxf(cursor, t.y)
		if tspan.y - 0.4 - cursor >= 0.9:
			gaps.append(Vector2(cursor, tspan.y - 0.4))
		for g: Vector2 in gaps:
			_fill_gap(c, n, ax, tax, edge, g)


func _fill_gap(c: Vector3, n: Vector3, ax: int, tax: int, edge: float, g: Vector2) -> void:
	var at := g.x + 0.05
	var lit := false
	var placed := 0
	while g.y - at >= 0.7 and placed < 4:
		var probe := Vector3.ZERO
		probe[ax] = edge
		probe[tax] = at
		var pick := Vend.choose(probe, g.y - at)
		var sz: Vector3 = Vend.size(pick[0])
		if sz.x > g.y - at + Vend.SPILL:
			break
		var foot := Vector3(0, 0.06, 0)
		foot[ax] = edge + n[ax] * (sz.z / 2.0 + 0.02) - n[ax] * 0.6    # set back a little into the gap
		foot[tax] = at + sz.x / 2.0
		Vend.stamp(isl._batch(pick[1], foot), pick[0], foot, n)
		var box := Vector3.ZERO
		box[ax] = sz.z
		box[tax] = sz.x
		box.y = sz.y
		isl._solid(foot + Vector3(0, sz.y / 2.0, 0), box)
		if not lit and absi(hash(Vector2i(roundi(foot.x * 4.0), roundi(foot.z * 4.0)))) % 2 == 0:
			lit = true
			isl._light(foot + n * 1.0 + Vector3(0, 1.4, 0), Color(0.85, 0.92, 1.0), 0.35)
		at += sz.x + 0.06
		placed += 1
		stats["vending"] += 1


## A traffic mirror on the block's (+x, +z) corner: an orange pole and a round convex mirror looking up the street.
func _mirror(cell: Vector2i) -> void:
	var c := _centre(cell)
	var foot := c + Vector3(9.45, 0.06, 9.45)
	for a: AABB in isl.gf._obstacles.get(cell, []):
		if a.grow(0.4).has_point(Vector3(foot.x, 0.5, foot.z)):
			return
	var deck: float = w.roads.deck_height(Vector3(foot.x, 0.0, foot.z), 1.0)
	if not is_nan(deck) and deck < DECK_CLEAR:       # against a slip road's barrier, or into a deck's underside
		return
	for m in isl.blvd.maps.get(cell, []):      # the corner is in a boulevard's or frontage lane's carriageway
		var kerb: float = float(m[1]) - float(m[2]) * isl.blvd.kerb_of(m)
		if (float(m[2]) > 0.0 and foot[m[0]] > kerb - 0.3) or (float(m[2]) < 0.0 and foot[m[0]] < kerb + 0.3):
			return
	Props.cyl(dd, "sk_orange", foot, 0.05, 3.0, 6, dd.NEAR, 0.0, 3.0, "sk_orange")
	var look := Vector3(-0.7071, 0, 0.7071) if absi(hash(cell)) % 2 == 0 else Vector3(0.7071, 0, -0.7071)
	var m := foot + Vector3(0, 3.0, 0) + look * 0.12
	Props.cyl(dd, "sk_orange", m - look * 0.05, 0.4, 0.06, 12, dd.NEAR, 0.0, 0.1, "sk_mirror")
	isl._solid(foot + Vector3(0, 1.5, 0), Vector3(0.12, 3.0, 0.12))
	stats["mirrors"] += 1


# --- bicycles and potted plants (1 Dec 2026) ---------------------------------------------------------------------

## A row of bicycles parked in front of a shutter, nose toward the wall at 60 degrees, one solid box for the row.
func _bikes(bay: Dictionary, h: int) -> void:
	var o: Vector3 = bay["o"]
	var n: Vector3 = bay["n"]
	var t: Vector3 = bay["t"]
	var a0: float = float(bay["b0"]) + 0.5
	var a1: float = float(bay["b1"]) - 0.5
	var count := mini(int((a1 - a0) / 0.58) + 1, 2 + h % 4)
	if count < 1:
		return
	var turn := deg_to_rad(60.0) * (1.0 if (h >> 3) % 2 == 0 else -1.0)
	for i in count:
		var a := a0 + 0.58 * float(i)
		var hb := absi(hash(Vector2i(h, i)))
		var fwd := (-n).rotated(Vector3.UP, turn)
		var foot: Vector3 = o + t * a + n * 0.95 + Vector3(0, 0.06, 0)
		_bike(foot, fwd, "pc_paint%d" % (hb % 7), hb % 3 == 0)
	var mid := o + t * ((a0 + a0 + 0.58 * float(count - 1)) / 2.0) + n * 0.95 + Vector3(0, 0.55, 0)
	var len := 0.58 * float(count - 1) + 0.6
	isl._solid(mid, t.abs() * len + n.abs() * 1.4 + Vector3(0, 1.0, 0))
	stats["bikes"] = int(stats.get("bikes", 0)) + count


## One city bicycle standing at `foot` (between its wheels) pointing `fwd`: two wheels, a step-through frame, a
## saddle, upright bars and now and then a front basket. About 150 triangles.
func _bike(foot: Vector3, fwd: Vector3, paint: String, basket: bool) -> void:
	var side := Vector3.UP.cross(fwd).normalized()
	var P := func(x: float, y: float, z := 0.0) -> Vector3: return foot + fwd * x + Vector3.UP * y + side * z
	for x in [-0.52, 0.52]:
		_wheel(P.call(x, 0.33), fwd, 0.33)
	var crank: Vector3 = P.call(-0.02, 0.3)
	var head: Vector3 = P.call(0.36, 0.82)
	var seat: Vector3 = P.call(-0.16, 0.88)
	Props.beam(dd, paint, P.call(-0.52, 0.33), crank, 0.035, dd.NEAR)
	Props.beam(dd, paint, P.call(-0.52, 0.33), P.call(-0.12, 0.74), 0.03, dd.NEAR)
	Props.beam(dd, paint, crank, P.call(-0.13, 0.78), 0.04, dd.NEAR)
	Props.beam(dd, paint, crank, P.call(0.33, 0.62), 0.045, dd.NEAR)     # the low step-through tube
	Props.beam(dd, paint, P.call(0.33, 0.62), head, 0.045, dd.NEAR)
	Props.beam(dd, "fk_grille", head, P.call(0.52, 0.33), 0.03, dd.NEAR)  # fork
	Props.beam(dd, "fk_grille", head, P.call(0.33, 1.0), 0.03, dd.NEAR)   # stem
	Props.beam(dd, "fk_grille", P.call(0.26, 1.02, -0.27), P.call(0.26, 1.02, 0.27), 0.025, dd.NEAR)
	Props.beam(dd, "fk_grille", P.call(0.33, 1.0), P.call(0.26, 1.02), 0.025, dd.NEAR)
	Props.beam(dd, "fk_grille", P.call(-0.13, 0.78), seat, 0.025, dd.NEAR)
	isl._box("sk_tyre", seat + Vector3(0, 0.03, 0), (fwd.abs() * 0.26 + side.abs() * 0.12) + Vector3(0, 0.05, 0), 0.0)
	Props.beam(dd, "fk_grille", P.call(-0.02, 0.3, -0.1), P.call(-0.02, 0.3, 0.1), 0.03, dd.NEAR)   # crank
	if basket:
		var bc: Vector3 = P.call(0.58, 0.86)
		isl._box("fk_grille", bc, fwd.abs() * 0.3 + side.abs() * 0.36 + Vector3(0, 0.24, 0), 0.0)


## A wheel in the plane of `fwd` and up: a tyre band of 12 segments (both faces and the tread) and two spokes.
func _wheel(c: Vector3, fwd: Vector3, r: float) -> void:
	var side := Vector3.UP.cross(fwd).normalized()
	var st: SurfaceTool = isl._batch("sk_tyre", c)
	var segs := 12
	for k in segs:
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var d0 := fwd * cos(a0) + Vector3.UP * sin(a0)
		var d1 := fwd * cos(a1) + Vector3.UP * sin(a1)
		var ri := r - 0.05
		for sgn in [-1.0, 1.0]:
			var s2: Vector3 = side * 0.018 * sgn
			dd.tri(st, c + d0 * ri + s2, c + d0 * r + s2, c + d1 * r + s2, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), side * sgn)
			dd.tri(st, c + d0 * ri + s2, c + d1 * r + s2, c + d1 * ri + s2, Vector2.ZERO, Vector2(1, 1), Vector2(0, 1), side * sgn)
		var dm := (d0 + d1).normalized()
		dd.tri(st, c + d0 * r - side * 0.018, c + d1 * r - side * 0.018, c + d1 * r + side * 0.018, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), dm)
		dd.tri(st, c + d0 * r - side * 0.018, c + d1 * r + side * 0.018, c + d0 * r + side * 0.018, Vector2.ZERO, Vector2(1, 1), Vector2(0, 1), dm)
	for k in 2:
		var a := PI * float(k) / 2.0 + 0.4
		var d := fwd * cos(a) + Vector3.UP * sin(a)
		Props.beam(dd, "fk_grille", c - d * (r - 0.05), c + d * (r - 0.05), 0.012, dd.NEAR)


## Two potted shrubs either side of a lit shop's door (or of the bay's middle where it has none).
func _pots(bay: Dictionary, h: int) -> void:
	var o: Vector3 = bay["o"]
	var n: Vector3 = bay["n"]
	var t: Vector3 = bay["t"]
	var d0: float = bay["d0"]
	var d1: float = bay["d1"]
	if d1 <= d0:
		var m := (float(bay["b0"]) + float(bay["b1"])) / 2.0
		d0 = m - 0.6
		d1 = m + 0.6
	for a in [d0 - 0.32, d1 + 0.32]:
		if a < float(bay["b0"]) + 0.2 or a > float(bay["b1"]) - 0.2:
			continue
		var foot: Vector3 = o + t * a + n * 0.36 + Vector3(0, 0.06, 0)
		var r := 0.2 + float(h % 3) * 0.03
		Props.cyl(dd, "sk_pot", foot, r * 0.8, 0.42, 8, dd.NEAR, 0.0, 0.42, "sk_tyre", 0.0, r)
		isl.blvd._clump(foot + Vector3(0, 0.75, 0), 0.32 + float((h >> 2) % 3) * 0.05, h + int(a * 10.0))
		stats["pots"] = int(stats.get("pots", 0)) + 1
