extends RefCounted
## The Skyline (kiln_decks.gd calls `build`): the rich top deck at plan.SKYLINE over the eight plan.sky_block blocks.
## Streets (every Skyline carriageway is 14 m, +-7):
##   the boulevard loop on the perimeter lines (u = +-96, v = +-48): 2+2 lanes of 3 m either side of a 2 m planted median
##     with trees and double-armed lamps;
##   the spine (v = 0) and the cross street (u = 0): 2+2 lanes of 3.5 m;
##   garden walks on u = +-48 (no cars): paving, trees, benches, a small fountain.
## Blocks: glass towers 60-160 m (curtain wall, braced glass and fins at 512), two of them with a landing pad on the roof,
## and two gardens (GARDENS) with a fountain, lawns, trees and lit paths. Under the deck, beams and downlights over the
## Midline streets it roofs. Lights are clean white and teal. Each structure's RNG comes from its position.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Build := preload("res://scripts/expansion/kiln_deck_build.gd")
const Tex := preload("res://scripts/textures.gd")

const HALF := 7.0
const GARDENS := [Vector2i(-1, 0), Vector2i(0, -1)]
const GLASS := ["facade0", "facade1", "facade6", "facade2"]
const LOBBY := [6, 2, 6, 2, 4]
const DROP := Vector3(-17.2, Plan.SKYLINE + 0.12 + 0.6, 24.0)   # by the fountain in the west garden (local u, y, v)


## The Skyline street a tile carries: "loop", "road", "walk", or "" (a block or a crossing).
static func street_kind(t: Vector2i) -> String:
	if t.x % 2 == 0 and t.y % 2 == 0 or t.x % 2 != 0 and t.y % 2 != 0:
		return ""
	if (absi(t.x) == 4 and t.y % 2 != 0) or (absi(t.y) == 2 and t.x % 2 != 0):
		return "loop"
	if (t.y == 0 and t.x % 2 != 0) or (t.x == 0 and t.y % 2 != 0):
		return "road"
	return "walk"


static func build(d) -> void:
	_deco_materials(d)
	var towers: Array = []
	for t: Vector2i in d.sky:
		var r: Rect2 = d.rect_of(t)
		var c := r.get_center()
		match d.kind(t):
			"cross":
				var sky_set: Dictionary = d.sky
				d._crossing(2, t, r, func(nb: Vector2i) -> bool: return sky_set.has(nb) and street_kind(nb) in ["loop", "road"], HALF)
			"vline", "uline":
				var along_v: bool = d.kind(t) == "vline"
				var line: float = c.x if along_v else c.y
				match street_kind(t):
					"loop":
						d._street(2, t, r, along_v, line, HALF, "road")
						_median(d, r, along_v, line)
						d._markings(2, r, along_v, line, [[HALF - 0.15, 0.15, "marking"], [-(HALF - 0.15), 0.15, "marking"],
							[1.15, 0.15, "marking"], [-1.15, 0.15, "marking"]], [4.0, -4.0])
						d.lanes.append(d._lane_rec(2, r, along_v, line, [-5.5, -2.5, 2.5, 5.5]))
					"road":
						d._street(2, t, r, along_v, line, HALF, "road")
						d._markings(2, r, along_v, line, [[0.15, 0.12, "kd_amber"], [-0.15, 0.12, "kd_amber"], [HALF - 0.15, 0.15, "marking"],
							[-(HALF - 0.15), 0.15, "marking"]], [3.5, -3.5])
						d.lanes.append(d._lane_rec(2, r, along_v, line, [-5.25, -1.75, 1.75, 5.25]))
						d._street_lamp(2, t, r, along_v, line, d.COOL, "kd_white", 8.0)
					_:
						_walk(d, t, r, along_v, line)
			"block":
				var b := Vector2i((t.x - 1) / 2, (t.y - 1) / 2)
				d.pavement(2, r, "kd_sky_pave")
				if b in GARDENS:
					_garden(d, r)
				else:
					var rng: RandomNumberGenerator = d.own(c, 21)
					towers.append({"r": r, "rng": rng, "h": rng.randf_range(60.0, 160.0)})
		if d.mid.has(t) and d.kind(t) != "block":
			_downlight(d, r)
	towers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["h"] > b["h"])
	for i in towers.size():
		_tower(d, towers[i], i < 2)


## The loop's planted median: a raised bed with a kerb, small trees, and a double-armed lamp at the tile's middle.
static func _median(d, r: Rect2, along_v: bool, line: float) -> void:
	var y: float = Plan.SKYLINE
	var bed := Rect2(line - 1.0, r.position.y + 1.0, 2.0, r.size.y - 2.0) if along_v else \
		Rect2(r.position.x + 1.0, line - 1.0, r.size.x - 2.0, 2.0)
	d.flat("kd_grass", y + 0.3, bed, d.FAR, true, 2.0, 4.0)
	var c := [bed.position, Vector2(bed.end.x, bed.position.y), bed.end, Vector2(bed.position.x, bed.end.y)]
	var ns := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for k in 4:
		d.wall("kd_slab", c[k], c[(k + 1) % 4], y, y + 0.3, ns[k], d.MIDT, 2.0)
	var len := r.size.y if along_v else r.size.x
	var n := maxi(1, floori(len / 8.0))
	for k in n:
		var s := (float(k) + 0.5) / float(n)
		if absf(s - 0.5) < 0.1:
			continue
		var p := Vector2(line, lerpf(bed.position.y, bed.end.y, s)) if along_v else Vector2(lerpf(bed.position.x, bed.end.x, s), line)
		tree(d, Vector3(p.x, y + 0.3, p.y), 0.6, 4.4)   # small, pruned high: the crown clears the lanes' headroom
	var mc := r.get_center()
	var foot := Vector3(line, y + 0.3, mc.y) if along_v else Vector3(mc.x, y + 0.3, line)
	var f: Vector3 = d.wp(foot)
	Props.post(d, "kd_steel", f, 0.14, 9.0, 8, d.MIDT)
	for s in [-1.0, 1.0]:
		var over := Vector3(s, 0, 0) if along_v else Vector3(0, 0, s)
		var top := foot + Vector3(0, 9.0, 0)
		Props.beam(d, "kd_steel", d.wp(top), d.wp(top + over * 2.6), 0.1, d.MIDT)
		d.lbox("kd_white", top + over * 2.5 - Vector3(0, 0.12, 0), Vector3(0.9, 0.1, 0.5), d.MIDT, false, 0.0)
		d.light_at(d.wp(top + over * 2.8 - Vector3(0, 1.0, 0)), d.COOL, 1.0)
	d.solid(f + Vector3(0, 1.5, 0), d.AX, Vector3(0.3, 3.0, 0.3))
	d.lamps.append(foot)


## A garden walk: paving, a row of trees and benches each side, bollard lights, a small fountain in the middle.
static func _walk(d, t: Vector2i, r: Rect2, along_v: bool, line: float) -> void:
	var y: float = Plan.SKYLINE + d.KERB_Y
	d.pavement(2, r, "kd_sky_pave")
	var len := r.size.y if along_v else r.size.x
	var a := r.position.y if along_v else r.position.x
	for s in [-1.0, 1.0]:
		var n := floori(len / 7.0)
		for k in n:
			var x := a + (float(k) + 0.5) * len / float(n)
			if absf(x - (a + len / 2.0)) < 5.0:
				continue
			var p := Vector2(line + s * 5.2, x) if along_v else Vector2(x, line + s * 5.2)
			if k % 2 == 0:
				tree(d, Vector3(p.x, y, p.y), 1.0)
			else:
				var bp := Vector2(line + s * 4.0, x) if along_v else Vector2(x, line + s * 4.0)
				d.lbox("kd_steel", Vector3(bp.x, y + 0.42, bp.y), Vector3(0.6, 0.08, 1.8) if along_v else Vector3(1.8, 0.08, 0.6), d.NEAR)
				d.lbox("metal", Vector3(bp.x, y + 0.2, bp.y), Vector3(0.4, 0.4, 1.4) if along_v else Vector3(1.4, 0.4, 0.4), d.NEAR)
				var lp := Vector2(line + s * 2.2, x) if along_v else Vector2(x, line + s * 2.2)
				Props.post(d, "kd_steel", d.wp(Vector3(lp.x, y, lp.y)), 0.1, 1.0, 6, d.NEAR)
				d.lbox("kd_teal", Vector3(lp.x, y + 1.05, lp.y), Vector3(0.22, 0.1, 0.22), d.NEAR, false, 0.0)
				d.light_at(d.wp(Vector3(lp.x, y + 1.3, lp.y)), d.TEAL, 0.35)
	var c := r.get_center()
	fountain(d, Vector3(c.x, y, c.y), 2.6)


## A tree (30 Nov 2026, in place of two stacked cones): a tapering trunk that forks into two limbs, under a crown of
## four irregular clumps of leaves (low-poly lumps wearing textures_hd.gd's 512 px `foliage`). Its shape comes from a
## hash of where it stands: no random numbers are drawn. About 200 triangles. `s` is the scale.
## The crown is opaque: crossed cards need an alpha cut-out in ps1.gdshader, which it does not have yet (alpha there
## means "self-lit").
## `lift` raises the crown on a longer, pruned trunk (the median trees: their leaves overhang the lanes, so the crown
## stays above the carriageway headroom).
static func tree(d, foot: Vector3, s: float, lift := 0.0) -> void:
	var f: Vector3 = d.wp(foot)
	var h := absi(hash(Vector3i(roundi(f.x * 10.0), roundi(f.y * 10.0), roundi(f.z * 10.0))))
	var turn := float(h % 360) * PI / 180.0
	Props.cyl(d, "kd_bark", f, 0.17 * s, 2.5 * s + lift, 6, d.MIDT, 0.0, 3.0, "", 0.0, 0.1 * s)
	for k in 2:
		var a := turn + PI * float(k) + 0.5
		var from := f + Vector3(0.0, 2.1 * s + lift, 0.0)
		Props.beam(d, "kd_bark", from, from + Vector3(cos(a) * 0.75 * s, 0.85 * s, sin(a) * 0.75 * s), 0.08 * s, d.NEAR)
	var clumps := [[Vector3(0.0, 3.45, 0.0), 1.3], [Vector3(0.85, 3.0, 0.15), 0.95], [Vector3(-0.75, 3.1, 0.4), 0.95],
		[Vector3(0.0, 3.05, -0.85), 0.9]]
	for i in clumps.size():
		var o: Vector3 = clumps[i][0]
		var jx := float((h >> (i * 3)) % 7) / 7.0 - 0.5
		var jz := float((h >> (i * 3 + 9)) % 7) / 7.0 - 0.5
		o = Vector3(o.x + jx * 0.4, o.y + jz * 0.25, o.z + jz * 0.4).rotated(Vector3.UP, turn)
		_clump(d, f + o * s + Vector3(0.0, lift, 0.0), float(clumps[i][1]) * s * (0.9 + 0.2 * float((h >> (i + 4)) % 5) / 4.0), h + i * 7919)


## One clump of leaves: a lumpy, slightly flattened ball of 7 sides and 3 rings (42 triangles), each vertex pushed in or
## out by a hash, flat-shaded so the facets catch the light like leaf masses.
static func _clump(d, c: Vector3, r: float, seed_v: int) -> void:
	const SIDES := 7
	const RINGS := 3
	var st: SurfaceTool = d.batch("kd_leaf", c, d.MIDT)
	var pts: Array = []   # [ring][side]; ring 0 is the bottom pole, RINGS + 1 the top
	for j in RINGS + 2:
		var lat := -PI / 2.0 + PI * float(j) / float(RINGS + 1)
		var row: Array = []
		for k in SIDES:
			var lon := TAU * (float(k) + 0.5 * float(j % 2)) / float(SIDES)
			var bump := 0.78 + 0.44 * float(absi(hash(Vector3i(seed_v, j, k))) % 100) / 100.0
			var squash := 0.62 if lat < 0.0 else 0.85
			var p := Vector3(cos(lat) * cos(lon), sin(lat) * squash, cos(lat) * sin(lon)) * r * bump
			row.append(c + p)
			if j == 0 or j == RINGS + 1:
				break
		pts.append(row)
	for j in RINGS + 1:
		var lo: Array = pts[j]
		var hi: Array = pts[j + 1]
		var v0 := float(j) / float(RINGS + 1)
		var v1 := float(j + 1) / float(RINGS + 1)
		for k in SIDES:
			var u0 := 2.0 * float(k) / float(SIDES)
			var u1 := 2.0 * float(k + 1) / float(SIDES)
			var a: Vector3 = lo[k % lo.size()]
			var b: Vector3 = lo[(k + 1) % lo.size()]
			var e: Vector3 = hi[k % hi.size()]
			var g: Vector3 = hi[(k + 1) % hi.size()]
			if lo.size() > 1:
				d.tri(st, a, b, g, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), (a + b + g) / 3.0 - c)
				d._count(d.MIDT, 1)
			if hi.size() > 1:
				d.tri(st, a, g, e, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), (a + g + e) / 3.0 - c)
				d._count(d.MIDT, 1)


## A round fountain: basin of radius `r`, water, pedestal, a lit jet and a top bowl.
static func fountain(d, at: Vector3, r: float) -> void:
	var f: Vector3 = d.wp(at)
	Props.cyl(d, "kd_slab", f, r, 0.6, 20, d.FAR, 2.0, 1.0, "kd_slab")
	Props.cyl(d, "kd_water", f + Vector3(0, 0.6, 0), r - 0.35, 0.02, 20, d.MIDT, 0.0, 1.0, "kd_water")
	Props.cyl(d, "kd_slab", f, r * 0.14 + 0.3, 1.5, 10, d.MIDT, 2.0, 1.5, "kd_slab")
	Props.cyl(d, "kd_water", f + Vector3(0, 1.5, 0), r * 0.3, 0.2, 12, d.MIDT, 0.0, 1.0, "kd_water")
	Props.cyl(d, "kd_white", f + Vector3(0, 1.5, 0), 0.1, r * 0.7, 6, d.MIDT, 0.0, 4.0, "kd_white")
	var inner := r / sqrt(2.0)
	d.solid(f + Vector3(0, 0.4, 0), d.AX, Vector3(inner * 2.0, 0.8, inner * 2.0))
	d.light_at(f + Vector3(0, 2.0, 0), d.TEAL, 0.8)


## A garden block: four raised lawns round a cross of paths, a fountain in the middle, trees, benches, lit bollards.
static func _garden(d, r: Rect2) -> void:
	var y: float = Plan.SKYLINE + d.KERB_Y
	var c := r.get_center()
	var path := 1.6
	var beds := [Rect2(r.position.x + 1.5, r.position.y + 1.5, c.x - path - r.position.x - 1.5, c.y - path - r.position.y - 1.5)]
	beds.append(Rect2(c.x + path, r.position.y + 1.5, r.end.x - 1.5 - c.x - path, c.y - path - r.position.y - 1.5))
	beds.append(Rect2(r.position.x + 1.5, c.y + path, c.x - path - r.position.x - 1.5, r.end.y - 1.5 - c.y - path))
	beds.append(Rect2(c.x + path, c.y + path, r.end.x - 1.5 - c.x - path, r.end.y - 1.5 - c.y - path))
	var rng: RandomNumberGenerator = d.own(c, 31)
	for bed: Rect2 in beds:
		# Cut the corner nearest the fountain round its basin.
		d.flat("kd_grass", y + 0.35, bed, d.FAR, true, 3.0, 4.0)
		var cs := [bed.position, Vector2(bed.end.x, bed.position.y), bed.end, Vector2(bed.position.x, bed.end.y)]
		var ns := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
		for k in 4:
			d.wall("kd_slab", cs[k], cs[(k + 1) % 4], y, y + 0.35, ns[k], d.MIDT, 2.0)
		var far := Vector2(bed.position.x if bed.get_center().x < c.x else bed.end.x, bed.position.y if bed.get_center().y < c.y else bed.end.y)
		for k in 3:
			var p := far.lerp(bed.get_center(), 0.25 + 0.3 * float(k)) + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
			tree(d, Vector3(p.x, y + 0.35, p.y), rng.randf_range(0.9, 1.3))
		d.solid(d.wp(Vector3(bed.get_center().x, y + 0.2, bed.get_center().y)), d.AX, Vector3(bed.size.x, 0.4, bed.size.y))
	# The fountain and the beds' inner corners sit inside the basin's ring, so the basin hides them.
	fountain(d, Vector3(c.x, y, c.y), 5.0)
	for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var bp: Vector2 = c + o * 10.5
		Props.post(d, "kd_steel", d.wp(Vector3(bp.x + o.y * 1.2, y, bp.y + o.x * 1.2)), 0.1, 1.0, 6, d.NEAR)
		d.lbox("kd_teal", Vector3(bp.x + o.y * 1.2, y + 1.05, bp.y + o.x * 1.2), Vector3(0.22, 0.1, 0.22), d.NEAR, false, 0.0)
		d.light_at(d.wp(Vector3(bp.x, y + 1.4, bp.y)), d.TEAL, 0.4)


## A glass tower on a block: up to three tiers set back, a lit band at each tier's top, the lobby's bays at the deck,
## planters at the corners of its plaza, and on top a pad (`pad`) or a mast.
static func _tower(d, spec: Dictionary, pad: bool) -> void:
	var r: Rect2 = spec["r"]
	var rng: RandomNumberGenerator = spec["rng"]
	var total: float = spec["h"]
	var c := r.get_center()
	var key: String = GLASS[rng.randi() % GLASS.size()]
	var w0 := rng.randf_range(17.0, 22.0)
	var d0 := rng.randf_range(17.0, 22.0)
	var base: float = Plan.SKYLINE + d.KERB_Y
	var foot := Rect2(c - Vector2(w0, d0) / 2.0, Vector2(w0, d0))
	var tiers := rng.randi_range(1, 3)
	var shares: Array = [[1.0], [0.62, 1.0], [0.5, 0.8, 1.0]][tiers - 1]
	var rect := foot
	var y0 := base
	for k in tiers:
		var y1: float = base + total * float(shares[k])
		var cc := rect.get_center()
		d.lbox(key, Vector3(cc.x, (y0 + y1) / 2.0, cc.y), Vector3(rect.size.x, y1 - y0, rect.size.y), d.FAR, true, 5.0, "roof", 4.0)
		var band := "kd_white" if k % 2 == 0 else "kd_teal"
		d.lbox(band, Vector3(cc.x, y1 - 0.6, cc.y), Vector3(rect.size.x + 0.12, 0.25, rect.size.y + 0.12), d.MIDT, false, 0.0)
		y0 = y1
		if k < tiers - 1:
			rect = rect.grow(-rng.randf_range(2.0, 3.5))
	d.buildings.append({"level": 2, "rect": foot, "top": y0})
	Build.shopfront(d, foot, base, 4.6, LOBBY, 4.4, [], rng)
	var top := rect.get_center()
	if pad and rect.size.x >= 12.0 and rect.size.y >= 12.0:
		d.lbox("metal", Vector3(top.x, y0 + 0.25, top.y), Vector3(12.0, 0.5, 12.0), d.FAR, true, 2.0, "pad_plate")
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				d.lbox("kd_teal", Vector3(top.x + sx * 5.7, y0 + 0.6, top.y + sz * 5.7), Vector3(0.3, 0.2, 0.3), d.MIDT, false, 0.0)
		d.light_at(d.wp(Vector3(top.x, y0 + 3.0, top.y)), d.COOL, 1.0)
	else:
		var tall := rng.randf_range(8.0, 18.0)
		_crown(d, rect, y0, tall)
	_pilasters(d, rect, y0, (y0 - base) * 0.38, pad)
	d.light_at(d.wp(Vector3(c.x, base + 6.0, c.y - d0 / 2.0 - 3.0)), d.COOL, 0.7)
	d.light_at(d.wp(Vector3(c.x, base + 6.0, c.y + d0 / 2.0 + 3.0)), d.COOL, 0.7)
	# Planters at the plaza's corners.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := c + Vector2(sx * (r.size.x / 2.0 - 3.0), sz * (r.size.y / 2.0 - 3.0))
			if absf(p.x - c.x) < w0 / 2.0 + 2.0 and absf(p.y - c.y) < d0 / 2.0 + 2.0:
				continue
			d.lbox("kd_slab", Vector3(p.x, base + 0.3, p.y), Vector3(3.0, 0.6, 3.0), d.MIDT, true, 2.0, "kd_grass")
			tree(d, Vector3(p.x, base + 0.6, p.y), 0.9)


## Under the Skyline over a Midline street: a downlight in the middle, beams along the edges.
static func _downlight(d, r: Rect2) -> void:
	var y: float = Plan.SKYLINE - Plan.SLAB
	var c := r.get_center()
	d.lbox("kd_white", Vector3(c.x, y - 0.06, c.y), Vector3(1.6, 0.1, 1.6), d.MIDT, false, 0.0)
	d.light_at(d.wp(Vector3(c.x, y - 2.0, c.y)), d.COOL, 0.55)
	if d.kind(d.tile_at(c.x, c.y)) == "cross":
		return
	var along_v := r.size.y > r.size.x
	for s in [-1.0, 1.0]:
		var o := Vector3(s * (d.HS - 0.3), 0, 0) if along_v else Vector3(0, 0, s * (d.HS - 0.3))
		var size := Vector3(0.6, 0.5, r.size.y) if along_v else Vector3(r.size.x, 0.5, 0.6)
		d.lbox("kd_sky_under", Vector3(c.x, y - 0.25, c.y) + o, size, d.MIDT, false, 2.0, "", 4.0, true)


## Art-deco touches (1 Dec 2026; the user: "art-deco futurism for high society"). Own RNG for the textures only.
static func _deco_materials(d) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 120128
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if Tex.Hd.size() > 0 else tex
	d.island._def("ks_stone", G.call(Tex.noise(rng, Color(0.6, 0.57, 0.51), 0.04), "wall"))
	d.island._def("ks_rib", G.call(Tex.noise(rng, Color(0.7, 0.67, 0.6), 0.03), "wall"))
	d.island._def("ks_bronze", G.call(Tex.noise(rng, Color(0.36, 0.28, 0.18), 0.06), "metal"))
	d.island._def("ks_slot", Tex.noise(rng, Color(1.0, 0.84, 0.58), 0.0), 1.0)


## A stepped crown on a tower's top (local rect `r`, roof at `y`): bronze cornice, three stone setbacks with ribs and
## warm slots, and a stepped bronze needle `tall` high with a beacon (where the plain mast used to stand).
static func _crown(d, r: Rect2, y: float, tall: float) -> void:
	var c := r.get_center()
	d.lbox("ks_bronze", Vector3(c.x, y + 0.25, c.y), Vector3(r.size.x + 0.5, 0.5, r.size.y + 0.5), d.FAR, false, 2.0)
	y += 0.5
	var k := clampf(minf(r.size.x, r.size.y) / 14.0, 0.7, 1.3)
	var shares := [0.84, 0.64, 0.44]
	var tall_steps := [4.0, 3.4, 3.0]
	for t in 3:
		var sx: float = r.size.x * shares[t]
		var sz: float = r.size.y * shares[t]
		var h: float = tall_steps[t] * k
		d.lbox("ks_stone", Vector3(c.x, y + h / 2.0, c.y), Vector3(sx, h, sz), d.FAR, false, 3.0, "roof")
		_ribs(d, Vector3(c.x, y, c.y), sx, sz, h, t > 0)
		d.lbox("ks_bronze", Vector3(c.x, y + h + 0.1, c.y), Vector3(sx + 0.3, 0.2, sz + 0.3), d.MIDT, false, 2.0)
		y += h + 0.2
	var n := minf(r.size.x, r.size.y) * 0.44 * 0.2
	var parts := [[1.0, 0.3], [0.6, 0.3], [0.3, 0.4]]
	for p: Array in parts:
		var nl: float = tall * p[1]
		d.lbox("ks_bronze", Vector3(c.x, y + nl / 2.0, c.y), Vector3(n * p[0], nl, n * p[0]), d.FAR, false, 2.0)
		y += nl
	d.lbox("beacon", Vector3(c.x, y + 0.3, c.y), Vector3(0.5, 0.5, 0.5), d.FAR, false, 0.0)
	d.light_at(d.wp(Vector3(c.x + r.size.x * 0.5, y - tall - 6.0, c.y + r.size.y * 0.5)), Color(1.0, 0.8, 0.55), 1.0)


## Pilaster ribs up the four faces of a setback (local, `foot` at its base), warm slots between alternate ribs if `lit`.
static func _ribs(d, foot: Vector3, sx: float, sz: float, h: float, lit: bool) -> void:
	for side in 4:
		var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var along := Vector3(absf(n.z), 0, absf(n.x))
		var span := sz if n.x != 0.0 else sx
		var depth := sx if n.x != 0.0 else sz
		var count := maxi(3, int(span / 1.4))
		var pitch := span / float(count + 1)
		var face := foot + n * (depth / 2.0)
		for i in count:
			var u := (float(i) - float(count - 1) / 2.0) * pitch
			d.lbox("ks_rib", face + along * u + n * 0.12 + Vector3(0, h / 2.0, 0), along * 0.28 + n.abs() * 0.24 + Vector3(0, h, 0), d.MIDT, false, 3.0)
			if lit and i < count - 1 and i % 2 == 0:
				d.lbox("ks_slot", face + along * (u + pitch / 2.0) + n * 0.02 + Vector3(0, h * 0.55, 0), along * 0.22 + n.abs() * 0.06 + Vector3(0, h * 0.6, 0), d.MIDT, false, 0.0)


## Bronze pilasters up the corners of the top tier (local rect `r`, roof at `top`, `h` down from it), with a stepped cap.
static func _pilasters(d, r: Rect2, top: float, h: float, pad: bool) -> void:
	var c := r.get_center()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(c.x + sx * (r.size.x / 2.0 + 0.1), top - h / 2.0, c.y + sz * (r.size.y / 2.0 + 0.1))
			d.lbox("ks_bronze", p, Vector3(0.55, h, 0.55), d.MIDT, false, 3.0)
			if not pad:
				for j in 2:
					var e := 0.55 - 0.18 * float(j)
					d.lbox("ks_bronze", Vector3(p.x, top + 0.6 + 0.9 * float(j), p.z), Vector3(e, 0.9, e), d.MIDT, false, 2.0)
