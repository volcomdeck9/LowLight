extends RefCounted
## Street life at eye level outside Tallow Ward: a kit of small structures
## (bodegas, noodle bars, market stalls, kiosks, vending rows, booths, food
## carts, sign gates, banners, lantern strings, sign towers) and two ways of
## placing it:
## - night markets, which take over whole blocks: narrow lanes crossing the
##   block, lined both sides with the kit, with gates at the lane mouths;
## - a light dressing of the pavement round ordinary blocks.
##
## Everything goes into the island's batches (`island._box`, `island._batch`),
## so it is merged per material per chunk like the rest of the island. Only the
## one usable noodle counter in each market is a node of its own.
## The script has its own random generator, so it never reshuffles the island.
##
## Kit pieces are built in a local frame set by `_face`: x runs along the
## frontage (to the right, seen from the lane), y up, z toward the lane. A piece
## stands on x in [-wd/2, wd/2] and z in [-dp, 0]; only overhead parts (awnings,
## signs, lanterns) reach past z = 0.

const Tex := preload("res://scripts/textures.gd")
const Vend := preload("res://scripts/vending.gd")

const SEED := 51515
const LOT := 8.45              # block centre to the edge of the market's built area
const MARKETS := 9             # night markets in "mid" districts
const DOCK_MARKETS := 2
const LIGHTS := 8              # lights per market block
const DRESS_SHARE := 0.4       # share of ordinary blocks that get pavement props
const WARM := Color(1.0, 0.74, 0.42)
const COOL := Color(0.75, 0.92, 1.0)
const SMALL := 2.2             # boxes no bigger than this skip island._box's lighting grid,
const ROD := 0.3               # and so do poles, posts and cables (no more than this across)
const CRATE := Vector3(0.5, 0.37, 0.42)

## What a market row can hold: [min width, max width, min depth, max depth,
## weight in a night market, weight in a dock market]. Add a piece here and in
## `_piece` to have markets use it.
const PIECES := {
	"bodega": [4.0, 6.0, 3.4, 5.5, 3.0, 1.0],
	"noodle": [3.0, 4.4, 2.6, 4.0, 2.5, 0.8],
	"stall": [2.2, 3.4, 1.8, 3.0, 4.0, 6.0],
	"kiosk": [1.6, 2.0, 1.5, 2.0, 1.2, 0.4],
	"vending": [1.9, 4.8, 0.8, 1.0, 1.0, 0.4],
	"cart": [1.6, 1.9, 1.2, 1.5, 1.0, 0.6],
	"booth": [1.0, 1.3, 0.9, 1.2, 0.6, 0.2],
	"heap": [1.2, 2.6, 1.0, 3.0, 0.4, 2.5],
	"tower": [1.6, 1.6, 1.6, 1.6, 0.0, 0.0],
}

## Lane patterns: lanes running north-south (by x) and east-west (by z), as
## [offset from the block centre, width]. East-west lanes stay clear of z = 2,
## where the courier drop points and terminals stand on the pavement.
const LAYOUTS := {
	"ns": {"ns": [[0.0, 2.7]], "ew": []},
	"ew": {"ns": [], "ew": [[-2.2, 2.7]]},
	"cross": {"ns": [[0.6, 2.6]], "ew": [[-2.6, 2.6]]},
	"double": {"ns": [[-3.4, 2.5], [3.6, 2.5]], "ew": []},
	"h": {"ns": [[-3.6, 2.5], [3.5, 2.5]], "ew": [[-1.6, 2.4]]},
}

var isl                        # the island
var w                          # the world
var rng := RandomNumberGenerator.new()
var markets: Array[Vector2i] = []
var flavour := {}              # market cell -> "night" or "dock"
var layout := {}               # market cell -> key in LAYOUTS
var lanes := {}                # market cell -> {"ns": [[x, width]], "ew": [[z, width]]}, offsets from the block centre
var counters: Array[Node3D] = []   # the usable noodle counters
var dressed: Array[Vector2i] = []  # ordinary blocks that got pavement props
var counter_mat: ShaderMaterial
var wall_keys: Array[String] = []
var upper_keys: Array = []     # facade materials for second storeys
var reserved: Array[Vector3] = []  # pavement spots to keep clear (lamp posts)
var pending: Array = []        # light requests in the market being built: [pos, colour, strength, forced]

# The frame of the piece being built (see the header).
var o := Vector3.ZERO
var f := Vector3.BACK
var r := Vector3.LEFT


# --- set-up -------------------------------------------------------------------

## Chooses the market blocks and defines the materials. Call after the island
## has its zones and its own materials, before any block is built.
func plan(island) -> void:
	isl = island
	w = island.w
	rng.seed = SEED
	_choose_markets()
	_materials()


func _choose_markets() -> void:
	var mids: Array[Vector2i] = []
	var docks: Array[Vector2i] = []
	for i in range(isl.LO, isl.HI + 1):
		for j in range(isl.LO, isl.HI + 1):
			var cell := Vector2i(i, j)
			if not isl.land.has(cell) or cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME]:
				continue
			match isl.zone[cell]:
				"mid": mids.append(cell)
				"dock":
					# Only away from the water's edge, where island._coast puts
					# seawalls and crane legs across the lane mouths.
					if [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].all(
							func(d: Vector2i) -> bool: return isl.land.has(cell + d)):
						docks.append(cell)
	# One beside Harbour Tower, one near Tallow Ward, then the rest spread out.
	for cell in [Vector2i(8, 5), Vector2i(9, 4)]:
		if cell in mids:
			_take(cell, "night")
			break
	var near_ward := mids.filter(func(c: Vector2i) -> bool:
		return c.x >= -2 and c.x <= w.GRID + 1 and c.y >= -2 and c.y <= w.GRID + 1 and _spaced(c, 3.0))
	if not near_ward.is_empty():
		_take(near_ward[rng.randi() % near_ward.size()], "night")
	_spread(mids, MARKETS, "night")
	_spread(docks, markets.size() + DOCK_MARKETS, "dock")
	# Every market gets a lane pattern, cycling so neighbours differ.
	var names: Array = LAYOUTS.keys()
	var start := rng.randi() % names.size()
	for n in markets.size():
		layout[markets[n]] = names[(start + n * 2) % names.size()]


func _take(cell: Vector2i, kind: String) -> void:
	markets.append(cell)
	flavour[cell] = kind


func _spaced(cell: Vector2i, gap: float) -> bool:
	for m in markets:
		if Vector2(cell - m).length() < gap:
			return false
	return true


## Adds markets of `kind` from `cells`, spaced apart, until there are `goal` in all.
func _spread(cells: Array[Vector2i], goal: int, kind: String) -> void:
	for tries in 400:
		if markets.size() >= goal or cells.is_empty():
			return
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		if not markets.has(cell) and _spaced(cell, 3.2 if kind == "night" else 2.0):
			_take(cell, kind)


func _materials() -> void:
	# The palette (30 Nov 2026): faded, stained, hand-painted, rusted. Colours are muted here and every texture is
	# repainted at 512 with wear (`Hd.gritted`, profile per material). The painters still run first, in the same
	# order with the same arguments that matter to them, so the random numbers stay in step.
	var neon: Array = w.NEON
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile)
	for c in [Color(0.30, 0.30, 0.29), Color(0.32, 0.28, 0.23), Color(0.30, 0.24, 0.21)]:
		var key := "stall_wall%d" % wall_keys.size()
		isl._def(key, G.call(Tex.plaster(rng, c), "wall"))
		wall_keys.append(key)
	upper_keys = isl.by_zone["mid"]
	var glass := [Color(1.0, 0.9, 0.72), Color(0.85, 0.93, 1.0), Color(1.0, 0.86, 0.7), Color(0.92, 0.96, 0.88)]
	var kinds := ["bottles", "tech", "produce", "snacks"]
	for i in 4:
		isl._def("stall_shelf%d" % i, G.call(Tex.shop_shelves(rng, glass[i], kinds[i]), "lamp"))
	isl._def("stall_shutter0", Tex.shutter(rng, Color(0.40, 0.40, 0.40), true))    # worn by the painter itself
	isl._def("stall_shutter1", Tex.shutter(rng, Color(0.36, 0.30, 0.25), false))
	var cloth := [[Color(0.13, 0.15, 0.22), Color(0.82, 0.8, 0.72)], [Color(0.38, 0.12, 0.10), Color(0.85, 0.82, 0.75)],
		[Color(0.08, 0.08, 0.09), Color(0.8, 0.62, 0.3)]]
	for i in 3:
		isl._def("stall_noren%d" % i, G.call(Tex.noren(rng, cloth[i][0], cloth[i][1]), "cloth"))
	isl._def("stall_menu0", G.call(Tex.menu_board(rng, neon[2]), "sign"))
	isl._def("stall_menu1", G.call(Tex.menu_board(rng, neon[0]), "sign"))
	var tarps := [
		[Color(0.40, 0.14, 0.11), Color(0.62, 0.6, 0.55), true], [Color(0.13, 0.22, 0.30), Color(0.6, 0.6, 0.58), true],
		[Color(0.22, 0.27, 0.17), Color(0.55, 0.48, 0.25), true], [Color(0.45, 0.3, 0.14), Color(0.0, 0.0, 0.0), false],
		[Color(0.15, 0.22, 0.30), Color(0.0, 0.0, 0.0), false], [Color(0.2, 0.26, 0.24), Color(0.0, 0.0, 0.0), false]]
	for i in tarps.size():
		isl._def("stall_tarp%d" % i, G.call(Tex.tarp(rng, tarps[i][0], tarps[i][1], tarps[i][2]), "cloth"))
	for i in 3:
		isl._def("stall_cloth%d" % i, G.call(Tex.fabric(rng, [Color(0.36, 0.14, 0.14), Color(0.14, 0.18, 0.26), Color(0.3, 0.3, 0.28)][i]), "cloth"))
	isl._def("stall_crate0", G.call(Tex.crate(rng, "wood", Color(0.40, 0.3, 0.2)), "wood"))
	isl._def("stall_crate1", G.call(Tex.crate(rng, "plastic", Color(0.16, 0.24, 0.34)), "plastic"))
	isl._def("stall_crate2", G.call(Tex.crate(rng, "plastic", Color(0.5, 0.4, 0.18)), "plastic"))
	isl._def("stall_crate3", G.call(Tex.crate(rng, "foam", Color(0.62, 0.62, 0.6)), "plastic"))
	var banners := [[Color(0.5, 0.14, 0.12), Color(0.85, 0.82, 0.75)], [Color(0.62, 0.54, 0.25), Color(0.15, 0.1, 0.1)],
		[Color(0.15, 0.22, 0.36), Color(0.85, 0.85, 0.82)], [Color(0.7, 0.68, 0.64), Color(0.5, 0.12, 0.1)]]
	for i in banners.size():
		isl._def("stall_banner%d" % i, G.call(Tex.vbanner(rng, banners[i][0], banners[i][1]), "cloth"))
	for i in neon.size():
		isl._def("stall_vsign%d" % i, Tex.vsign(rng), 1.0, neon[i])
		isl._def("stall_vend%d" % i, Tex.vending(rng, neon[i]))   # still drawn: the random numbers are shared; the machines are vending.gd's now
	for key in Vend.keys():
		isl._def(key, Vend.texture(key))
	var papers := [Color(0.95, 0.38, 0.22), Color(1.0, 0.72, 0.38), Color(1.0, 0.9, 0.75)]
	for i in papers.size():
		isl._def("stall_lantern%d" % i, G.call(Tex.lantern(rng, papers[i]), "lamp"))
	isl._def("stall_kiosk0", G.call(Tex.panel(rng, Color(0.30, 0.18, 0.15), neon[2]), "paint"))
	isl._def("stall_kiosk1", G.call(Tex.panel(rng, Color(0.16, 0.22, 0.21), neon[0]), "paint"))
	isl._def("stall_kiosk2", G.call(Tex.panel(rng, Color(0.1, 0.1, 0.11), neon[1]), "paint"))      # the sleek one, for downtown
	isl._def("stall_ac", G.call(Tex.panel(rng, Color(0.40, 0.40, 0.40), Color(0.22, 0.24, 0.26)), "metal"))
	isl._def("stall_rack", G.call(Tex.rack(rng), "plastic"))
	var piles := ["produce", "produce", "fish", "tech", "bottles"]
	for i in piles.size():
		isl._def("stall_goods%d" % i, Tex.goods(rng, piles[i]))
	isl._def("stall_floor", G.call(Tex.market_floor(rng), "ground"))
	isl._def("stall_mat0", G.call(Tex.floor_mat(rng, Color(0.12, 0.12, 0.11)), "ground"))
	isl._def("stall_mat1", G.call(Tex.floor_mat(rng, Color(0.34, 0.29, 0.22)), "ground"))
	for i in 3:
		isl._def("stall_ad%d" % i, Tex.ad_screen(rng, neon[i], neon[(i + 3) % neon.size()]))
	# Painted steel and timber: oxide red, brown, ochre, bottle green, teal and grey, all chipped and weathered.
	var paints := [Color(0.34, 0.14, 0.11), Color(0.36, 0.25, 0.17), Color(0.48, 0.4, 0.18),
		Color(0.17, 0.24, 0.18), Color(0.14, 0.26, 0.27), Color(0.5, 0.5, 0.48)]
	for i in paints.size():
		isl._def("stall_paint%d" % i, G.call(Tex.noise(rng, paints[i], 0.04), "paint"))
	isl._def("stall_leaf", G.call(Tex.noise(rng, Color(0.15, 0.22, 0.13), 0.1), "leaf"))
	isl._def("stall_wood", G.call(Tex.planks(rng, Color(0.38, 0.28, 0.19)), "wood"))
	isl._def("stall_coal", Tex.noise(rng, Color(1.0, 0.36, 0.08), 0.15), 1.0)
	isl._def("stall_steam", Tex.noise(rng, Color(0.36, 0.35, 0.38), 0.06), 0.15)
	counter_mat = w.mat(G.call(Tex.panel(rng, Color(0.26, 0.21, 0.19), neon[0]), "paint"), w.face_uv(1, 1))


# --- frame and primitives -------------------------------------------------------

func _face(origin: Vector3, forward: Vector3) -> void:
	o = origin
	f = forward
	r = forward.cross(Vector3.UP)


func _p(x: float, y: float, z: float) -> Vector3:
	return o + r * x + Vector3(0, y, 0) + f * z


## A box in the piece's frame: centred on x and z, standing on y.
## tile 0 stretches the texture over each face (signs, shopfronts); tile > 0
## repeats it every `tile` metres (walls).
func _b(key: String, x: float, y: float, z: float, sx: float, sy: float, sz: float, tile := 0.0, top := "") -> void:
	var size := (r * sx + f * sz).abs() + Vector3(0, sy, 0)
	var thin := int(size.x > ROD) + int(size.y > ROD) + int(size.z > ROD) <= 1   # a rod or a pole
	if top == "" and (thin or maxf(size.x, maxf(size.y, size.z)) <= SMALL):
		_small(key, _p(x, y + sy / 2.0, z), size, tile)
	else:
		isl._box(key, _p(x, y + sy / 2.0, z), size, tile, false, top)


## A box with one quad per face, for parts too small to need island._box's
## lighting grid. Same UVs and winding as island._box; no underside.
func _small(key: String, pos: Vector3, size: Vector3, tile := 0.0) -> void:
	var st: SurfaceTool = isl._batch(key, pos)
	var half := size / 2.0
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			if axis == 1 and sgn < 0.0:
				continue
			var n := Vector3.ZERO
			n[axis] = sgn
			var ua := 2 if axis == 0 else 0
			var va := 2 if axis == 1 else 1
			var quad: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for corner in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var p := pos + n * half[axis]
				p[ua] += corner[0] * half[ua]
				p[va] += corner[1] * half[va]
				quad.append(p)
				if tile > 0.0:
					uvs.append(Vector2(p[ua] / tile, -p[va] / tile))
				else:
					uvs.append(Vector2(corner[0] * 0.5 + 0.5, 0.5 - corner[1] * 0.5))
			for t in [[0, 1, 2], [0, 2, 3]]:
				var order: Array = t
				if (quad[t[1]] - quad[t[0]]).cross(quad[t[2]] - quad[t[0]]).dot(n) > 0.0:
					order = [t[0], t[2], t[1]]
				for i in order:
					st.set_normal(n)
					st.set_uv(uvs[i])
					st.add_vertex(quad[i])


## One of the user's vending machines (vending.gd), its middle at x, z in the frame and its front to the lane,
## in a slot `slot` metres wide. The model and skin come from the spot. Returns its width.
func _machine(x: float, z: float, slot: float) -> float:
	var pick := Vend.choose(_p(x, 0, z), slot)
	_stamp(pick, x, z)
	return Vend.size(pick[0]).x


func _stamp(pick: Array, x: float, z: float) -> void:
	var foot := _p(x, 0, z)
	Vend.stamp(isl._batch(pick[1], foot), pick[0], foot, f)


## Collision for the part of a piece between x0..x1 and z0..z1, up to height h.
func _solid(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	var size := (r * (x1 - x0) + f * (z1 - z0)).abs() + Vector3(0, h, 0)
	isl._solid(_p((x0 + x1) / 2.0, h / 2.0, (z0 + z1) / 2.0), size)


## Queues a light; the market keeps the best spread of them (see `_flush_lights`).
func _glow(x: float, y: float, z: float, col: Color, strength := 1.0, forced := false) -> void:
	pending.append([_p(x, y, z), col, strength, forced])


## A turned shape (detail pass round 2: lanterns and bins were cubes): `prof` is [radius, height] pairs from the
## bottom up, `sides` facets round the axis at `base` (world), single-sided, the texture stretched once round.
## The ends are closed in `cap` (no cap where its radius is under 2 cm).
func _lathe(key: String, base: Vector3, prof: Array, sides: int, cap: String) -> void:
	var st: SurfaceTool = isl._batch(key, base)
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var r1: float = prof[i + 1][0]
		var y0: float = prof[i][1]
		var y1: float = prof[i + 1][1]
		var v0 := 1.0 - float(i) / float(prof.size() - 1)
		var v1 := 1.0 - float(i + 1) / float(prof.size() - 1)
		for k in sides:
			var a0 := TAU * float(k) / float(sides)
			var a1 := TAU * float(k + 1) / float(sides)
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var mid := (d0 + d1).normalized()
			var n := (mid * (y1 - y0) + Vector3(0, r0 - r1, 0)).normalized()
			var q := [base + d0 * r0 + Vector3(0, y0, 0), base + d1 * r0 + Vector3(0, y0, 0),
				base + d1 * r1 + Vector3(0, y1, 0), base + d0 * r1 + Vector3(0, y1, 0)]
			var uv := [Vector2(float(k) / sides, v0), Vector2(float(k + 1) / sides, v0), Vector2(float(k + 1) / sides, v1),
				Vector2(float(k) / sides, v1)]
			for t in [[0, 2, 1], [0, 3, 2]]:
				var order: Array = t
				if (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]]).dot(n) > 0.0:
					order = [t[0], t[2], t[1]]
				for j in order:
					st.set_normal(n)
					st.set_uv(uv[j])
					st.add_vertex(q[j])
	var cs: SurfaceTool = isl._batch(cap, base)
	for e in [0, prof.size() - 1]:
		var rr: float = prof[e][0]
		if rr < 0.02:
			continue
		var y: float = prof[e][1]
		var n := Vector3.DOWN if e == 0 else Vector3.UP
		var c := base + Vector3(0, y, 0)
		for k in sides:
			var p0 := c + Vector3(cos(TAU * float(k) / sides), 0, sin(TAU * float(k) / sides)) * rr
			var p1 := c + Vector3(cos(TAU * float(k + 1) / sides), 0, sin(TAU * float(k + 1) / sides)) * rr
			var tri := [c, p0, p1]
			if (p0 - c).cross(p1 - c).dot(n) > 0.0:
				tri = [c, p1, p0]
			for v in tri:
				cs.set_normal(n)
				cs.set_uv(Vector2(0.5, 0.5))
				cs.add_vertex(v)


## A paper lantern `wd` across and `h` tall, its foot at `base` (world): a six-sided barrel with dark rims.
func _lantern(key: String, base: Vector3, wd: float, h: float) -> void:
	var r := wd / 2.0
	_lathe(key, base, [[r * 0.55, 0.0], [r, h * 0.28], [r, h * 0.72], [r * 0.55, h]], 6, "metal")


## One triangle, drawn from both sides, with stretched UVs.
func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var st: SurfaceTool = isl._batch(key, (a + b + c) / 3.0)
	var n := (b - a).cross(c - a).normalized()
	for side in [n, -n]:
		var pts := [a, b, c]
		var uvs := [ua, ub, uc]
		# Same winding rule as island._box: front faces are clockwise seen from outside.
		if (b - a).cross(c - a).dot(side) > 0.0:
			pts = [a, c, b]
			uvs = [ua, uc, ub]
		for i in 3:
			st.set_normal(side)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])


## A flat four-cornered sheet (an awning, a tarp, a hatch flap) through the
## corners a, b, c, d in order, cut into pieces about 1.5 m across so vertex
## lighting has something to work with.
func _sheet(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var nu := maxi(1, ceili(a.distance_to(b) / 1.5))
	var nv := maxi(1, ceili(a.distance_to(d) / 1.5))
	for i in nu:
		for j in nv:
			var u0 := float(i) / nu
			var u1 := float(i + 1) / nu
			var v0 := float(j) / nv
			var v1 := float(j + 1) / nv
			var q := func(u: float, v: float) -> Vector3: return a.lerp(b, u).lerp(d.lerp(c, u), v)
			_tri(key, q.call(u0, v0), q.call(u1, v0), q.call(u1, v1), Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
			_tri(key, q.call(u0, v0), q.call(u1, v1), q.call(u0, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))


## A sloped sheet in the frame: from the back edge (z0, height y0) to the front
## edge (z1, height y1), x0..x1 wide.
func _slope(key: String, x0: float, x1: float, z0: float, y0: float, z1: float, y1: float) -> void:
	_sheet(key, _p(x0, y1, z1), _p(x1, y1, z1), _p(x1, y0, z0), _p(x0, y0, z0))


## A four-sided pyramid roof (umbrella, tank lid) over a rectangle.
func _tent(key: String, x: float, z: float, hx: float, hz: float, eave: float, peak: float) -> void:
	var apex := _p(x, peak, z)
	var c := [_p(x - hx, eave, z - hz), _p(x + hx, eave, z - hz), _p(x + hx, eave, z + hz), _p(x - hx, eave, z + hz)]
	for i in 4:
		_tri(key, c[i], c[(i + 1) % 4], apex, Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0))


func _neon() -> int:
	return rng.randi() % w.NEON.size()


func _pick(keys: Array) -> String:
	return keys[rng.randi() % keys.size()]


# --- kit pieces -----------------------------------------------------------------------

## Corner shop: a lit window full of shelves (or a roller shutter) in a recessed
## front, fascia sign, vending machine and crates in the recess, a blade sign,
## AC units, and a rooftop tank or sign. Sometimes a second storey.
func _bodega(wd: float, dp: float, dock: bool) -> void:
	var tall := rng.randf() < (0.2 if dock else 0.45)
	var wall: String = _pick(wall_keys)
	var h := 3.3
	var front := -0.75                                   # the recess for the machine and crates
	_b(wall, 0, 0, (front - dp) / 2.0, wd, h, dp + front, 2.5, "roof")
	for s in [-1.0, 1.0]:                               # piers either side of the recess
		_b(wall, s * (wd / 2.0 - 0.14), 0, front / 2.0, 0.28, 2.7, -front, 2.5)
	_b(wall, 0, 2.7, front / 2.0, wd, h - 2.7, -front, 2.5, "roof")   # fascia block over the recess
	var neon := _neon()
	_b("sign%d" % neon, 0, 2.74, 0.06, wd - 0.4, 0.5, 0.12)
	_b("neon%d" % _neon(), 0, 2.64, -0.04, wd - 0.6, 0.05, 0.05)
	# The shop window, the shutter over it, or both.
	var window := "stall_shelf%d" % (rng.randi() % 4)
	var roll := rng.randf()
	var shutter := "stall_shutter%d" % (1 if dock else rng.randi() % 2)
	var drop := 0.0                                      # how far the shutter is down
	if roll < (0.45 if dock else 0.15):
		drop = 2.6
	elif roll < (0.6 if dock else 0.4):
		drop = rng.randf_range(0.6, 1.3)
	if drop < 2.6:
		_b(window, 0, 0.05, front + 0.03, wd - 0.56, 2.62, 0.06)
	if drop > 0.0:
		_b(shutter, 0, 2.67 - drop, front + 0.09, wd - 0.56, drop, 0.05)
	_b("metal", 0, 2.5, front + 0.16, wd - 0.56, 0.2, 0.18)            # shutter housing
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	# Vending machine at one end of the recess, crates at the other.
	var vx := side * (wd / 2.0 - 0.28 - 0.47)
	_neon()                                              # (the old box's glow: drawn so nothing reshuffles)
	_machine(vx, front / 2.0 + 0.02, 0.9)
	_crates(-side * (wd / 2.0 - 0.6), front / 2.0, 1, rng.randi_range(1, 3), dock)
	if drop < 2.6:
		_glow(0, 2.1, 0.9, WARM.lerp(Color.WHITE, 0.3), 0.85)
	var top := h
	if tall:
		var h2 := rng.randf_range(2.8, 3.4)
		_b(_pick(upper_keys), 0, h, -dp / 2.0, wd, h2, dp, 5.0, "roof")
		for n in rng.randi_range(1, 2):                                # AC units on the front
			_b("stall_ac", rng.randf_range(-wd / 2.0 + 0.6, wd / 2.0 - 0.6), h + rng.randf_range(0.4, 1.6), 0.22, 0.8, 0.55, 0.42)
		_b("stall_vsign%d" % _neon(), side * (wd / 2.0 - 0.4), h + 0.3, 0.5, 0.14, 2.3, 0.8)
		_b("metal", side * (wd / 2.0 - 0.4), h + 2.2, 0.1, 0.06, 0.06, 0.4)
		top = h + h2
	else:
		_b("stall_ac", -side * (wd / 2.0 - 0.7), h, -dp + 0.6, 0.9, 0.6, 0.6)
		_b("stall_vsign%d" % _neon(), side * (wd / 2.0 - 0.3), h, -0.4, 0.14, 2.4, 0.8)
	_b("concrete", 0, top, -dp / 2.0, wd + 0.06, 0.2, dp + 0.06, 2.0, "roof")   # parapet cap
	if rng.randf() < 0.5:                                              # water tank on legs
		var tx := rng.randf_range(-wd / 2.0 + 1.0, wd / 2.0 - 1.0)
		_b("metal", tx, top + 0.2, -dp / 2.0, 0.9, 0.6, 0.9)
		_b("rust", tx, top + 0.8, -dp / 2.0, 1.2, 1.3, 1.2)
		_tent("rust", tx, -dp / 2.0, 0.6, 0.6, top + 2.1, top + 2.5)
	else:                                                              # rooftop sign on two posts
		for s in [-0.8, 0.8]:
			_b("metal", s, top + 0.2, -dp / 2.0, 0.08, 1.0, 0.08)
		_b("sign%d" % _neon(), 0, top + 1.1, -dp / 2.0, minf(wd - 0.6, 3.2), 0.9, 0.14)
	_solid(-wd / 2.0, wd / 2.0, -dp, -0.02, top)


## Noodle bar: a kitchen at the back with lit menu boards, a counter under noren
## and a deep awning, stools, a pot and a grill, lanterns. When `usable`, the
## counter is a node the player can buy food at.
func _noodle(wd: float, dp: float, usable: bool) -> void:
	var wall: String = _pick(wall_keys)
	var kitchen := 1.0
	var back := -dp + kitchen
	_b(wall, 0, 0, -dp + kitchen / 2.0, wd, 2.75, kitchen, 2.5, "roof")
	var boards := maxi(1, int((wd - 0.4) / 1.0))
	var menu := "stall_menu%d" % (rng.randi() % 2)
	for k in boards:
		_b(menu, (float(k) - float(boards - 1) / 2.0) * 1.0, 1.45, back + 0.03, 0.85, 0.7, 0.05)
	for s in [-1.0, 1.0]:
		_b(wall, s * (wd / 2.0 - 0.06), 0, (back - 0.3) / 2.0, 0.12, 2.75, -back - 0.3, 2.5)
	_b("roof", 0, 2.75, -dp / 2.0 - 0.15, wd, 0.14, dp - 0.3)
	_slope("stall_tarp%d" % (rng.randi() % 4), -wd / 2.0 - 0.05, wd / 2.0 + 0.05, -0.3, 2.9, 0.8, 2.42)
	_b("stall_noren%d" % (rng.randi() % 3), 0, 1.82, -0.22, wd - 0.3, 0.93, 0.04)
	# Cooking bench along the kitchen: a pot with steam over it and a glowing grill.
	_b("metal", 0, 0, back + 0.25, wd - 0.3, 0.9, 0.5)
	var px := -wd / 4.0
	_b("metal", px, 0.9, back + 0.25, 0.45, 0.4, 0.42)
	_b("stall_steam", px, 1.32, back + 0.25, 0.2, 0.3, 0.2)
	_b("metal", wd / 4.0, 0.9, back + 0.25, 0.7, 0.14, 0.4)
	_b("stall_coal", wd / 4.0, 1.04, back + 0.25, 0.62, 0.03, 0.32)
	# The counter.
	var cw := wd - 0.24
	if usable:
		var body: Node3D = w.box(_p(0, 0.525, -0.575), (r * cw + f * 0.55).abs() + Vector3(0, 1.05, 0), counter_mat, true)
		# A taller, invisible shape above the counter, so the look ray at head height finds it.
		var shape := BoxShape3D.new()
		shape.size = (r * cw + f * 0.55).abs() + Vector3(0, 0.9, 0)
		var reach := CollisionShape3D.new()
		reach.shape = shape
		reach.position = Vector3(0, 0.975, 0)
		body.add_child(reach)
		body.set_meta("tip", "food")
		body.set_meta("prompt", func() -> String: return "E: Eat at the counter (%d cr)" % Game.FOOD_COST)
		body.set_meta("action", func() -> void: Game.buy_food())
		body.set_meta("gesture", "eat")
		body.set_meta("gesture_time", 4.0)   # a few mouthfuls
		counters.append(body)
		_b("neon0", 0, 0.92, -0.27, cw, 0.06, 0.06)
		_glow(0, 2.0, 0.5, w.NEON[0], 1.2, true)
		_solid(-wd / 2.0, wd / 2.0, -dp, -0.86, 2.75)
		_solid(-wd / 2.0, -wd / 2.0 + 0.12, -0.86, -0.3, 2.75)
		_solid(wd / 2.0 - 0.12, wd / 2.0, -0.86, -0.3, 2.75)
	else:
		_b("stall_wood", 0, 0, -0.575, cw, 1.05, 0.55)
		_glow(0, 2.1, 0.4, WARM, 0.9)
		_solid(-wd / 2.0, wd / 2.0, -dp, -0.3, 2.75)
	_b("stall_wood", 0, 1.05, -0.56, cw + 0.04, 0.05, 0.66)
	var stools := int((wd - 0.5) / 0.75)
	var seat := "stall_paint%d" % ([0, 4, 2][rng.randi() % 3])
	for k in stools:
		var x := (float(k) - float(stools - 1) / 2.0) * 0.75
		_b("metal", x, 0, 0.28, 0.07, 0.62, 0.07)
		_b(seat, x, 0.62, 0.28, 0.36, 0.07, 0.36)
	var paper := "stall_lantern%d" % (rng.randi() % 2)
	for s in [-1.0, 1.0]:
		_b(paper, s * (wd / 2.0 - 0.35), 1.98, 0.45, 0.34, 0.44, 0.34)


## Market stall: posts, a sloping tarp with a front flap, a table piled with
## goods, a back wall of crates, a bulb or a light strip.
func _stall(wd: float, dp: float, dock: bool) -> void:
	var tarp := "stall_tarp%d" % (4 + rng.randi() % 2 if dock else rng.randi() % 4)
	var hb := rng.randf_range(2.55, 2.8)
	var hf := hb - rng.randf_range(0.25, 0.4)
	for s in [-1.0, 1.0]:
		_b("metal", s * (wd / 2.0 - 0.05), 0, -0.08, 0.07, hf, 0.07)
		_b("metal", s * (wd / 2.0 - 0.05), 0, -dp + 0.08, 0.07, hb, 0.07)
	_slope(tarp, -wd / 2.0 - 0.1, wd / 2.0 + 0.1, -dp - 0.05, hb + 0.02, 0.35, hf - 0.06)
	_b(tarp, 0, hf - 0.36, 0.35, wd + 0.2, 0.3, 0.03)
	# The table and what is on it.
	var tz := -0.62
	_b("stall_cloth%d" % (rng.randi() % 3), 0, 0, tz, wd - 0.2, 0.8, 0.84)
	_b("stall_wood", 0, 0.8, tz, wd - 0.1, 0.05, 0.94)
	var kinds := [2, 0, 3] if dock else [0, 1, 3, 4]
	var x := -wd / 2.0 + 0.15
	while x < wd / 2.0 - 0.45:
		var gw := minf(rng.randf_range(0.45, 0.75), wd / 2.0 - 0.1 - x)
		var pile := "stall_goods%d" % kinds[rng.randi() % kinds.size()]
		_b(pile, x + gw / 2.0, 0.85, tz + 0.18, gw - 0.04, rng.randf_range(0.08, 0.18), 0.44)
		_b(pile, x + gw / 2.0, 0.85, tz - 0.24, gw - 0.04, rng.randf_range(0.22, 0.38), 0.36)
		x += gw
	# Back wall of crates, if there is room behind the table.
	if dp > 1.6:
		var cols := int((wd - 0.2) / 0.52)
		for k in cols:
			_crate_column((float(k) - float(cols - 1) / 2.0) * 0.52, -dp + 0.3, rng.randi_range(1, 4), dock)
	if dock or rng.randf() < 0.5:
		_b("lamp_cool" if dock else "neon%d" % _neon(), 0, hf - 0.08, 0.28, wd - 0.2, 0.05, 0.05)
	else:
		_b("metal", 0, hf - 0.35, -0.4, 0.015, 0.3, 0.015)
		_b("lamp", 0, hf - 0.48, -0.4, 0.12, 0.14, 0.12)
	_glow(0, hf - 0.4, -0.2, COOL if dock else WARM, 0.8)
	_solid(-wd / 2.0, wd / 2.0, -dp, -0.15, 2.2)


## Kiosk: a booth with a lit serving hatch, a glowing sign band round the top,
## racks on its sides and an aerial. `sleek` is the downtown version.
func _kiosk(wd: float, dp: float, sleek := false) -> void:
	var body := "stall_kiosk2" if sleek else "stall_kiosk%d" % (rng.randi() % 2)
	_b(body, 0, 0, -dp / 2.0, wd, 2.2, dp)
	_b("stall_shelf%d" % (3 if not sleek else 1), 0, 0.98, 0.02, wd - 0.4, 0.95, 0.06)
	_b("metal", 0, 0.94, 0.14, wd - 0.3, 0.05, 0.3)
	_sheet("metal", _p(-wd / 2.0 + 0.15, 2.0, 0.04), _p(wd / 2.0 - 0.15, 2.0, 0.04),
		_p(wd / 2.0 - 0.15, 2.2, 0.5), _p(-wd / 2.0 + 0.15, 2.2, 0.5))     # hatch flap, propped open
	var band := "neon%d" % _neon() if sleek else "sign%d" % _neon()
	_b(band, 0, 2.2, -dp / 2.0, wd + 0.06, 0.36, dp + 0.06)
	_b("metal", 0, 2.56, -dp / 2.0, wd + 0.24, 0.08, dp + 0.24)
	var faces := "stall_ad%d" % (rng.randi() % 3) if sleek else "stall_rack"
	for s in [-1.0, 1.0]:
		_b(faces, s * (wd / 2.0 + 0.03), 0.3, -dp / 2.0, 0.05, 1.6, dp - 0.3)
	_b("metal", wd / 2.0 - 0.25, 2.64, -dp + 0.25, 0.04, 1.5, 0.04)
	_b("beacon", wd / 2.0 - 0.25, 4.14, -dp + 0.25, 0.1, 0.1, 0.1)
	if not sleek:
		_b("stall_vsign%d" % _neon(), -wd / 4.0, 2.64, -dp / 2.0, 0.1, 0.9, 0.55)
	_glow(0, 1.7, 0.7, WARM, 0.7)
	_solid(-wd / 2.0, wd / 2.0, -dp, 0.0, 2.6)


## A row of vending machines with different glows under a little canopy, and a
## bin at the end if there is room.
func _vending(wd: float, dp: float) -> void:
	var n := clampi(int(wd / 0.95), 1, 5)
	var span := n * 0.95
	var x0 := -wd / 2.0
	_b("concrete", x0 + span / 2.0, 0, -dp + 0.05, span, 2.45, 0.1, 2.0)
	var glow := _neon()
	for k in n:
		rng.randf_range(1.8, 2.0)                        # the old boxes' heights: drawn so nothing reshuffles
	# Pack the machines along the row (each picks its model from the spot), then centre them in it.
	var picks: Array = []
	var used := 0.0
	for k in 5:
		var room := span - used
		if room < Vend.size(3).x + 0.02:
			break
		var pick := Vend.choose(_p(x0 + used + 0.4, 0, 0), room - Vend.SPILL - 0.02)
		var mw: float = Vend.size(pick[0]).x
		if mw > room:
			break
		picks.append([pick, mw])
		used += mw + 0.02
	var at := x0 + (span - used) / 2.0
	for q: Array in picks:
		_stamp(q[0], at + q[1] / 2.0, -dp / 2.0 + 0.05)
		at += q[1] + 0.02
	_b("metal", x0 + span / 2.0, 2.4, -dp / 2.0 + 0.15, span + 0.2, 0.08, dp + 0.3)
	_b("neon%d" % glow, x0 + span / 2.0, 2.34, 0.28, span + 0.2, 0.05, 0.05)
	if wd - span > 0.55:
		_bin(x0 + span + 0.3, -dp / 2.0)
	_glow(x0 + span / 2.0, 1.6, 0.8, w.NEON[glow], 0.7)
	_solid(x0, x0 + span, -dp, -0.04, 2.45)


## Ticket and phone booth, or a slim info pillar with screens.
func _booth(wd: float, dp: float) -> void:
	if rng.randf() < 0.5:
		_pillar(-dp / 2.0)
		return
	for sx in [-1.0, 1.0]:
		for sz in [-dp + 0.05, -0.05]:
			_b("metal", sx * (wd / 2.0 - 0.05), 0, sz, 0.06, 2.3, 0.06)
	_b("metal", 0, 2.3, -dp / 2.0, wd, 0.12, dp)
	_b("sign%d" % _neon(), 0, 2.42, -dp / 2.0, wd - 0.1, 0.3, dp - 0.1)
	_b("stall_ad%d" % (rng.randi() % 3), 0, 0.2, -dp + 0.06, wd - 0.14, 2.0, 0.05)
	_b("stall_paint%d" % ([0, 4][rng.randi() % 2]), 0, 1.1, -dp + 0.2, 0.3, 0.45, 0.2)   # the handset
	_solid(-wd / 2.0, wd / 2.0, -dp, -dp + 0.12, 2.3)


## Food cart: a painted body on wheels with a sign plate, a glass warmer, a gas
## bottle and an umbrella with a lantern.
func _cart(wd: float, dp: float) -> void:
	var paint := "stall_paint%d" % ([0, 2, 4, 5][rng.randi() % 4])
	var cz := -0.2 - 0.36
	_b(paint, 0, 0.3, cz, 1.4, 0.7, 0.72)
	_b("sign%d" % _neon(), 0, 0.5, -0.18, 1.0, 0.3, 0.04)
	_b("metal", 0, 1.0, cz, 1.5, 0.05, 0.84)
	_b("stall_shelf%d" % (rng.randi() % 4), -0.3, 1.05, cz - 0.08, 0.6, 0.36, 0.4)
	_b("metal", 0.35, 1.05, cz, 0.4, 0.25, 0.36)                      # a pot
	for s in [-1.0, 1.0]:
		_wheel(s * 0.74, 0.02, cz, 0.24, 0.08)                         # wheels (were boxes)
		_b("metal", s * 0.5, 0.85, -dp + 0.25, 0.04, 0.04, 0.4)         # handle arms
	_b("metal", 0, 0.85, -dp + 0.07, 1.04, 0.05, 0.05)
	# The gas bottle: a turned cylinder with a domed shoulder and a valve (was a box).
	var gas := "stall_paint%d" % ([0, 4][rng.randi() % 2])
	_lathe(gas, _p(0.45, 0, -dp + 0.15), [[0.1, 0.0], [0.12, 0.03], [0.12, 0.42], [0.09, 0.5], [0.035, 0.53]], 10, "metal")
	_b("metal", 0.45, 0.53, -dp + 0.15, 0.05, 0.06, 0.05)
	_b("metal", -0.62, 1.05, cz, 0.04, 1.1, 0.04)                      # umbrella pole, clamped on
	_tent("stall_tarp%d" % (rng.randi() % 4), 0, cz, wd / 2.0 + 0.05, dp / 2.0 + 0.15, 2.05, 2.45)
	_lantern("stall_lantern%d" % (rng.randi() % 3), _p(wd / 2.0 - 0.15, 1.72, 0.1), 0.26, 0.32)
	_solid(-0.78, 0.78, -dp + 0.1, -0.18, 1.1)


## A heap behind or between stalls: crates on a pallet under a tarp, or a
## storage box, with a hand truck at the docks.
func _heap(wd: float, dp: float, dock: bool) -> void:
	if rng.randf() < 0.5:
		var h := rng.randf_range(1.3, 2.3)
		_b("stall_tarp%d" % (rng.randi() % 6), 0, 0.12, -dp / 2.0, wd - 0.1, h, dp - 0.1)
		_b("stall_crate0", 0, 0, -dp / 2.0, wd, 0.13, dp)
		_solid(-wd / 2.0, wd / 2.0, -dp, 0.0, h + 0.12)
	else:
		var cols := maxi(1, int(wd / 0.55))
		var rows := maxi(1, int(dp / 0.46))
		var top := 0.0
		for a in cols:
			for b in rows:
				var levels := rng.randi_range(1, 4)
				top = maxf(top, levels * CRATE.y)
				_crate_column((float(a) - float(cols - 1) / 2.0) * 0.55, -dp + 0.25 + b * 0.46, levels, dock)
		_solid(-wd / 2.0, wd / 2.0, -dp, 0.0, top)
	if dock and wd > 1.4:
		_hand_truck(wd / 2.0 - 0.3, -0.25)


## The tall thing in a market, for its silhouette: a lattice tower carrying a
## big vertical sign, or a water tank on a frame (at the docks).
func _tower(wd: float, dp: float, dock: bool) -> void:
	var zc := -dp / 2.0
	var hw := wd / 2.0 - 0.15
	var h := rng.randf_range(5.5, 6.5) if dock else rng.randf_range(9.0, 13.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b("metal", sx * hw, 0, zc + sz * hw, 0.12, h, 0.12)
	var y := 2.5
	while y < h:
		_b("metal", 0, y, zc - hw, hw * 2.0, 0.07, 0.07)
		_b("metal", 0, y, zc + hw, hw * 2.0, 0.07, 0.07)
		_b("metal", -hw, y, zc, 0.07, 0.07, hw * 2.0)
		_b("metal", hw, y, zc, 0.07, 0.07, hw * 2.0)
		y += 2.5
	_b("stall_ac", 0, 0, zc, hw * 1.6, 1.1, hw * 1.6)                  # a generator at its foot
	if dock:
		_b("metal", 0, h, zc, wd + 0.2, 0.15, dp + 0.2)
		_b("stall_paint%d" % ([3, 4, 5][rng.randi() % 3]), 0, h + 0.15, zc, wd - 0.1, 2.0, dp - 0.1)
		_tent("rust", 0, zc, wd / 2.0, dp / 2.0, h + 2.15, h + 2.8)
		_b("sign%d" % _neon(), 0, h + 0.8, 0.0, wd - 0.3, 0.6, 0.06)
		_b("beacon", 0, h + 2.85, zc, 0.2, 0.2, 0.2)
	else:
		var neon := _neon()
		_b("stall_vsign%d" % neon, 0, 3.0, zc, wd + 0.1, h - 3.6, 0.22)
		_neon()                                                          # drawn as before; the cap was a lit slab
		_b("metal", 0, h, zc, wd + 0.2, 0.15, dp + 0.2)
		_b("metal", 0, h, zc, 0.06, 2.5, 0.06)
		_b("beacon", 0, h + 2.5, zc, 0.22, 0.22, 0.22)
		_glow(0, 4.5, 1.2, w.NEON[neon], 1.0)
	_solid(-wd / 2.0, wd / 2.0, -dp, 0.0, 3.0)


## A sign gate over a lane mouth, `lw` wide, standing in the current frame
## (z toward the street).
func _gate(lw: float, dock: bool) -> void:
	var post: String = "rust" if dock else _pick(["stall_paint0", "metal", "stall_paint0"])
	var neon := _neon()
	for s in [-1.0, 1.0]:
		_b(post, s * (lw / 2.0 + 0.15), 0, 0, 0.22, 4.6, 0.22)
	_b("sign%d" % neon, 0, 3.45, 0, lw + 0.5, 0.85, 0.2)
	_b("neon%d" % neon, 0, 3.38, 0, lw + 0.3, 0.06, 0.08)
	_b(post, 0, 4.45, 0, lw + 1.3, 0.22, 0.32)
	var paper := "stall_lantern%d" % (rng.randi() % 3)
	for s in [-1.0, 1.0]:
		_b("neon%d" % _neon(), s * (lw / 2.0 + 0.62), 4.47, 0, 0.08, 0.18, 0.34)
		_lantern(paper, _p(s * (lw / 2.0 + 0.55), 3.85, 0), 0.3, 0.4)
	_b("stall_vsign%d" % _neon(), -(lw / 2.0 + 0.15), 1.2, 0.14, 0.42, 1.9, 0.05)
	_glow(0, 3.0, 0.8, w.NEON[neon], 1.0)


## A nobori on a pole: the banner hangs from an arm `side` (+1 or -1) along x.
func _banner(side: float) -> void:
	_b("metal", 0, 0, 0, 0.06, 4.0, 0.06)
	_b("metal", side * 0.3, 3.92, 0, 0.6, 0.04, 0.04)
	_b("stall_banner%d" % (rng.randi() % 4), side * 0.33, 2.02, 0, 0.55, 1.86, 0.03)


## Set by kiln_ground.gd round its lantern strings: bulbs become small paper lanterns and only the red and amber papers
## are used. Draws the same numbers either way.
var paper_only := false


## A string of lanterns or bulbs between two points at the same height, along x or z.
func _string(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var size := dir.abs() * length + Vector3(0.02, 0.02, 0.02)
	_small("metal", (a + b) / 2.0, size, 1.0)
	var bulbs := rng.randf() < 0.35
	var step := 0.45 if bulbs else 0.7
	var n := int(length / step)
	var paper := rng.randi() % 3
	for k in n:
		var p := a + dir * (step * (k + 0.5)) + Vector3(0, -0.05, 0)
		if bulbs and paper_only:
			# Kiln's Sump (detail round 3): small paper lanterns where the bulbs hung, red and amber by turns (no draws).
			_lantern("stall_lantern%d" % ((paper + k) % 2), p + Vector3(0, -0.22, 0), 0.16, 0.2)
		elif bulbs:
			_small("lamp", p + Vector3(0, -0.06, 0), Vector3(0.09, 0.11, 0.09))
		else:
			var pick := (paper + k) % 3 if rng.randf() < 0.4 else paper
			if paper_only and pick == 2:
				pick = k % 2      # the warm white paper is outside the Sump's red and amber
			_lantern("stall_lantern%d" % pick, p + Vector3(0, -0.30, 0), 0.22, 0.28)


# --- clutter -------------------------------------------------------------------------

func _crate_key(dock: bool) -> String:
	return "stall_crate%d" % ([1, 3, 3, 1, 0][rng.randi() % 5] if dock else [0, 0, 1, 2][rng.randi() % 4])


## A stack of crates `cols` wide and `rows` high, centred on x, z. Each column
## is one box with the crate texture repeating up it, so a stack costs no more
## than a single crate.
func _crates(x: float, z: float, cols: int, rows: int, dock: bool) -> void:
	for a in cols:
		_crate_column(x + (float(a) - float(cols - 1) / 2.0) * (CRATE.x + 0.02), z, rows, dock)


func _crate_column(x: float, z: float, rows: int, dock: bool) -> void:
	var key := _crate_key(dock)
	# The texture tiles in world metres, so crates line up with the box only
	# roughly; a stack slightly askew reads as stacked by hand.
	_b(key, x, 0, z, CRATE.x, CRATE.y * rows, CRATE.z, CRATE.y)
	_b(key, x, CRATE.y * rows - 0.02, z, CRATE.x + 0.04, 0.04, CRATE.z + 0.04)   # lid edge on top


func _bin(x: float, z: float) -> void:
	_lathe("stall_paint3", _p(x, 0, z), [[0.19, 0.0], [0.23, 0.68], [0.235, 0.75]], 8, "metal")
	_lathe("metal", _p(x, 0.75, z), [[0.25, 0.0], [0.25, 0.05], [0.2, 0.09]], 8, "metal")


## A potted shrub: a tapered pot with a rim, two lumps of leaves (2 Dec 2026: three boxes).
func _plant(x: float, z: float) -> void:
	_lathe("stall_paint1", _p(x, 0, z), [[0.13, 0.0], [0.18, 0.32], [0.2, 0.33], [0.2, 0.37]], 10, "stall_floor")
	_lathe("stall_leaf", _p(x, 0.34, z), [[0.1, 0.0], [0.27, 0.12], [0.29, 0.3], [0.21, 0.46], [0.05, 0.54]], 7, "stall_leaf")
	_lathe("stall_leaf", _p(x + 0.06, 0.74, z + 0.03), [[0.06, 0.0], [0.17, 0.09], [0.16, 0.24], [0.04, 0.32]], 6, "stall_leaf")


## A wheel in the piece's frame, its foot at (x, y, z), axle across x: a tyre of `sides` facets, its two faces and a
## hub. `rad` radius, `wd` width.
func _wheel(x: float, y: float, z: float, rad: float, wd: float, sides := 10) -> void:
	var c := _p(x, y + rad, z)
	var ax := r.normalized()
	var pts: Array[Vector3] = []
	for k in sides:
		var a := TAU * float(k) / float(sides)
		pts.append(c + f * cos(a) * rad + Vector3.UP * sin(a) * rad)
	for k in sides:
		var p0 := pts[k]
		var p1 := pts[(k + 1) % sides]
		var o := ax * wd / 2.0
		_tri("metal", p0 - o, p1 - o, p1 + o, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
		_tri("metal", p0 - o, p1 + o, p0 + o, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))
		for e in [-1.0, 1.0]:
			_tri("metal", c + ax * e * wd / 2.0, p0 + ax * e * wd / 2.0, p1 + ax * e * wd / 2.0, Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0))
	_small("stall_paint5", c, (ax * (wd + 0.04) + f * rad * 0.7).abs() + Vector3(0, rad * 0.7, 0))


## A bench: steel frames, three seat slats and a two-slat back (2 Dec 2026: a plank on two legs).
func _bench(x: float, z: float, length: float) -> void:
	for s in [-1.0, 1.0]:
		_b("metal", x + s * (length / 2.0 - 0.15), 0, z, 0.06, 0.42, 0.36)
		_b("metal", x + s * (length / 2.0 - 0.15), 0.42, z - 0.17, 0.06, 0.42, 0.05)
	for k in 3:
		_b("stall_wood", x, 0.42, z + 0.13 - 0.13 * float(k), length, 0.04, 0.11)
	for k in 2:
		_b("stall_wood", x, 0.56 + 0.16 * float(k), z - 0.2, length, 0.1, 0.03)


func _hand_truck(x: float, z: float) -> void:
	for s in [-0.17, 0.17]:
		_b("metal", x + s, 0.05, z, 0.04, 1.2, 0.04)
	_b("metal", x, 0, z + 0.12, 0.4, 0.03, 0.25)
	_b("stall_crate3", x, 0.06, z + 0.1, 0.36, 0.5, 0.2)


# --- night markets ----------------------------------------------------------------

## Builds the market in `cell` in place of the usual towers.
## The waterfront building lines of the market being built (boulevards.gd `clip_lines`): pieces past them are left out.
var clip: Array = []


func market(cell: Vector2i) -> void:
	var lines: Array = isl.blvd.clip_lines(cell) if isl.get("blvd") != null else []
	if lines.is_empty():
		_market(cell)
		return
	# A market on the waterfront (road audit round 4): built once the old way into scratch, so the random numbers
	# after it come out as before, then again from the same numbers with the pieces past the waterfront's building
	# line left out (and the usable noodle bar and sign tower kept to rows that stay).
	var s0 := rng.state
	var keep := counters.size()
	isl._discard(_market.bind(cell))
	for k in range(counters.size() - 1, keep - 1, -1):
		counters[k].free()
	counters.resize(keep)
	var s1 := rng.state
	rng.state = s0
	clip = lines
	_market(cell)
	clip = []
	rng.state = s1


## True if the piece frame's rectangle x0..x1, z0..z1 (the current `_face`) reaches past a waterfront building line.
func _clipped(x0: float, x1: float, z0: float, z1: float) -> bool:
	for e in clip:
		for q in [_p(x0, 0, z0), _p(x1, 0, z0), _p(x0, 0, z1), _p(x1, 0, z1)]:
			if ((q as Vector3)[int(e[0])] - float(e[1])) * float(e[2]) > 0.05:
				return true
	return false


## Runs `job` into scratch (the island's `_discard`), dropping any lights it queued.
func _drop(job: Callable) -> void:
	var n := pending.size()
	isl._discard(job)
	pending.resize(n)


## Would the first piece of a row (`head` metres from its start u0, the whole depth) reach past a waterfront building
## line? The usable noodle bar and the sign tower go first in their rows.
func _head_clipped(c: Vector3, row: Dictionary, head: float) -> bool:
	if clip.is_empty():
		return false
	var fwd := Vector3(0, 0, row["sign"]) if row["along_x"] else Vector3(row["sign"], 0, 0)
	var u1: float = minf(float(row["u1"]), float(row["u0"]) + head)
	var mid: float = (float(row["u0"]) + u1) / 2.0
	_face(c + (Vector3(mid, 0, row["front"]) if row["along_x"] else Vector3(row["front"], 0, mid)), fwd)
	var half: float = (u1 - float(row["u0"])) / 2.0
	return _clipped(-half, half, -float(row["depth"]), 1.2)


func _market(cell: Vector2i) -> void:
	var c: Vector3 = isl._centre_of(cell)
	var dock: bool = flavour[cell] == "dock"
	var plan: Dictionary = LAYOUTS[layout[cell]]
	var ns := _jitter(plan["ns"])
	var ew := _jitter(plan["ew"])
	lanes[cell] = {"ns": ns, "ew": ew}
	pending.clear()
	isl._box("stall_floor", c + Vector3(0, 0.07, 0), Vector3(LOT * 2.0, 0.02, LOT * 2.0), 2.0)
	var rows: Array = []
	for px in _spans(ns):
		for pz in _spans(ew):
			rows.append_array(_rows_of(px, pz))
	for i in range(rows.size() - 1, 0, -1):          # shuffle with our own generator
		var j := rng.randi() % (i + 1)
		var t: Dictionary = rows[i]
		rows[i] = rows[j]
		rows[j] = t
	# The usable noodle bar goes first in a row that faces a lane and has room
	# for it; the sign tower (or tank) first in another row, on the street if
	# one is long enough.
	for row in rows:
		if row["lane"] and row["u1"] - row["u0"] >= 3.6 and row["depth"] >= 2.6 and not _head_clipped(c, row, 4.5):
			row["forced"] = ["noodle"]
			break
	for street_only in [true, false]:
		var placed := false
		for row in rows:
			if not row.has("forced") and row["u1"] - row["u0"] >= 4.0 and (not street_only or not row["lane"]) and not _head_clipped(c, row, 1.7):
				row["forced"] = ["tower"]
				placed = true
				break
		if placed:
			break
	for row in rows:
		_fill(c, row, dock)
	for lane in ns:
		_lane(c, lane, ew, true, dock)
	for lane in ew:
		_lane(c, lane, ns, false, dock)
	_flush_lights(LIGHTS)


## Lane offsets and widths with a little variation, never under 2.4 m wide.
func _jitter(lanes: Array) -> Array:
	var out: Array = []
	for lane in lanes:
		out.append([float(lane[0]) + rng.randf_range(-0.4, 0.4), maxf(2.4, float(lane[1]) + rng.randf_range(-0.1, 0.2))])
	return out


## The stretches of -LOT..LOT between lanes: [from, to, lane before, lane after].
func _spans(lanes: Array) -> Array:
	var sorted := lanes.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	var at := -LOT
	var lane_before := false
	for lane in sorted:
		var edge: float = lane[0] - lane[1] / 2.0
		out.append([at, edge, lane_before, true])
		at = lane[0] + lane[1] / 2.0
		lane_before = true
	out.append([at, LOT, lane_before, false])
	return out


## The frontages of one plot (the rectangle between lanes): rows of pieces
## facing a lane or the street. A plot faces whichever way gives the longer
## lane frontage; a deep plot gets two rows back to back.
func _rows_of(px: Array, pz: Array) -> Array:
	var lane_x: bool = px[2] or px[3]     # lanes on its west or east side
	var lane_z: bool = pz[2] or pz[3]     # lanes on its north or south side
	var along_x := lane_z
	if lane_x and lane_z:
		along_x = px[1] - px[0] >= pz[1] - pz[0]
	var span: Array = px if along_x else pz       # the frontage runs along this
	var deep: Array = pz if along_x else px       # and the rows stack across this
	var depth: float = deep[1] - deep[0]
	var rows: Array = []
	var row := func(front: float, sgn: float, d: float, lane: bool) -> Dictionary:
		return {"along_x": along_x, "u0": span[0], "u1": span[1], "front": front, "sign": sgn, "depth": d, "lane": lane}
	if depth >= 4.2:
		rows.append(row.call(deep[0], -1.0, depth / 2.0 - 0.04, deep[2]))
		rows.append(row.call(deep[1], 1.0, depth / 2.0 - 0.04, deep[3]))
	elif deep[3] and (not deep[2] or rng.randf() < 0.5):
		rows.append(row.call(deep[1], 1.0, depth, true))
	else:
		rows.append(row.call(deep[0], -1.0, depth, deep[2]))
	return rows


## Fills one row with pieces, its forced ones first. A forced noodle bar is
## the market's usable one.
func _fill(c: Vector3, row: Dictionary, dock: bool) -> void:
	var u: float = row["u0"] + 0.04
	var end: float = row["u1"] - 0.04
	var queue: Array = row.get("forced", []).duplicate()
	var serve := queue.has("noodle")
	var fwd := Vector3(0, 0, row["sign"]) if row["along_x"] else Vector3(row["sign"], 0, 0)
	while end - u >= 1.0:
		var room := end - u
		var name: String = queue.pop_front() if not queue.is_empty() else _choose(room, row["depth"], dock, row["lane"])
		if name == "":
			break
		var spec: Array = PIECES[name]
		var wd := minf(rng.randf_range(spec[0], spec[1]), room)
		if room - wd < 1.1 and room <= float(spec[1]) + 0.9 and name != "tower":
			wd = room                    # no sliver too thin for any piece
		var dp := minf(float(spec[3]), row["depth"])
		var mid := u + wd / 2.0
		var front: float = row["front"]
		_face(c + (Vector3(mid, 0, front) if row["along_x"] else Vector3(front, 0, mid)), fwd)
		var usable := name == "noodle" and serve
		serve = serve and not usable
		var depth: float = row["depth"]
		var build := func() -> void:
			_piece(name, wd, dp, dock, usable)
			if depth - dp > 0.7:
				_backfill(wd, dp, depth, dock)
		if not clip.is_empty() and _clipped(-wd / 2.0, wd / 2.0, -depth, 1.2):
			_drop(build)
		else:
			build.call()
		u += wd + 0.06
	if end - u > 0.4:                    # a leftover nook: crates and a plant
		_face(c + (Vector3((u + end) / 2.0, 0, row["front"]) if row["along_x"] else Vector3(row["front"], 0, (u + end) / 2.0)), fwd)
		var nook := func() -> void:
			_crates(0, -row["depth"] + 0.3, 1, rng.randi_range(2, 4), dock)
			_plant(0, -0.3)
		if not clip.is_empty() and _clipped(-(end - u) / 2.0, (end - u) / 2.0, -float(row["depth"]), 0.3):
			_drop(nook)
		else:
			nook.call()


func _choose(room: float, depth: float, dock: bool, lane: bool) -> String:
	var total := 0.0
	var fits: Array = []
	for name in PIECES:
		var spec: Array = PIECES[name]
		var weight: float = spec[5] if dock else spec[4]
		if name == "bodega" and not lane:
			weight *= 2.0                # shops prefer the street
		if weight > 0.0 and float(spec[0]) <= room and float(spec[2]) <= depth:
			fits.append([name, weight])
			total += weight
	var pick := rng.randf() * total
	for entry in fits:
		pick -= entry[1]
		if pick <= 0.0:
			return entry[0]
	return ""


func _piece(name: String, wd: float, dp: float, dock: bool, usable: bool) -> void:
	match name:
		"bodega": _bodega(wd, dp, dock)
		"noodle": _noodle(wd, dp, usable)
		"stall": _stall(wd, dp, dock)
		"kiosk": _kiosk(wd, dp)
		"vending": _vending(wd, dp)
		"cart": _cart(wd, dp)
		"booth": _booth(wd, dp)
		"heap": _heap(wd, dp, dock)
		"tower": _tower(wd, dp, dock)


## Fills the depth behind a shallow piece, so a row has no hollow back.
func _backfill(wd: float, from: float, to: float, dock: bool) -> void:
	var d := to - from - 0.04
	var h := rng.randf_range(2.0, 3.0)
	if rng.randf() < 0.5:
		_b(_pick(wall_keys), 0, 0, -from - 0.04 - d / 2.0, wd, h, d, 2.5, "roof")
		_b("stall_ac", rng.randf_range(-wd / 4.0, wd / 4.0), h, -from - d / 2.0, 0.8, 0.5, 0.6)
	else:
		_b("stall_tarp%d" % (rng.randi() % 6), 0, 0, -from - 0.04 - d / 2.0, wd, h - 0.6, d)
		_crates(rng.randf_range(-wd / 4.0, wd / 4.0), -from - d / 2.0, 1, 1, dock)
	_solid(-wd / 2.0, wd / 2.0, -to, -from, h)


## Dressing along one lane: gates at both mouths, lantern strings across it
## with poles at the edges, banners on alternate poles, mats on the floor.
## `ns` means the lane runs north-south at x = lane[0].
func _lane(c: Vector3, lane: Array, crossing: Array, ns: bool, dock: bool) -> void:
	var at: float = lane[0]
	var lw: float = lane[1]
	var to_world := func(u: float, v: float) -> Vector3:   # u across the lane, v along it
		return c + (Vector3(u, 0, v) if ns else Vector3(v, 0, u))
	var along := Vector3(0, 0, 1) if ns else Vector3(1, 0, 0)
	for s in [-1.0, 1.0]:
		_face(to_world.call(at, s * (LOT + 0.45)), along * s)
		if not clip.is_empty() and _clipped(-lw / 2.0 - 0.8, lw / 2.0 + 0.8, -0.3, 0.3):
			_drop(_gate.bind(lw, dock))
		else:
			_gate(lw, dock)
	var v := -LOT + 1.6
	var k := 0
	while v < LOT - 1.0:
		var clear := true
		for other in crossing:
			if absf(v - float(other[0])) < float(other[1]) / 2.0 + 0.6:
				clear = false
		var step := _lane_step.bind(to_world, at, lw, v, k, along, clear, ns)
		if not clip.is_empty():
			_face(to_world.call(at, v), along)
			if _clipped(-lw / 2.0, lw / 2.0, -0.6, 2.4):     # the poles and the mat after them
				step = _drop.bind(step)
		step.call()
		if clear:
			k += 1
		v += 3.3


## One stop along a lane (`_lane`): a lantern string on two poles (`clear`: no crossing lane there), a banner on
## every other one, and now and then a mat on the floor.
func _lane_step(to_world: Callable, at: float, lw: float, v: float, k: int, along: Vector3, clear: bool, ns: bool) -> void:
	if clear:
		var h := rng.randf_range(3.5, 4.1)
		var a: Vector3 = to_world.call(at - lw / 2.0 + 0.08, v)
		var b: Vector3 = to_world.call(at + lw / 2.0 - 0.08, v)
		_string(a + Vector3(0, h, 0), b + Vector3(0, h, 0))
		var flag := 0.0                      # which pole carries a banner: every other string, sides alternating
		if k % 2 == 0:
			flag = 1.0 if k % 4 == 0 else -1.0
		for end in [-1.0, 1.0]:
			var foot: Vector3 = to_world.call(at + end * (lw / 2.0 - 0.08), v)
			_face(foot, along)
			if end == flag:
				# The banner hangs into the lane: pick the sign of x that points there.
				var into: Vector3 = to_world.call(at, v) - foot
				_banner(signf(r.dot(into)))
			else:
				_b("metal", 0, 0, 0, 0.05, h, 0.05)
	if rng.randf() < 0.5:
		var mat_key := "stall_mat%d" % (rng.randi() % 2)
		var m: Vector3 = to_world.call(at + rng.randf_range(-0.4, 0.4), v + 1.6)
		isl._box(mat_key, m + Vector3(0, 0.085, 0), Vector3(1.1, 0.01, 0.8) if ns else Vector3(0.8, 0.01, 1.1), 0.0)


## Adds the queued lights: forced ones first, then whichever is farthest from
## those already taken, so a market's few lights spread over it.
func _flush_lights(most: int) -> void:
	var taken: Array = pending.filter(func(l: Array) -> bool: return l[3])
	var rest: Array = pending.filter(func(l: Array) -> bool: return not l[3])
	while taken.size() < most and not rest.is_empty():
		var best := 0
		var best_d := -1.0
		for i in rest.size():
			var d := INF
			for t in taken:
				d = minf(d, (rest[i][0] as Vector3).distance_to(t[0]))
			if d > best_d:
				best_d = d
				best = i
		taken.append(rest.pop_at(best))
	for l in taken:
		isl._light(l[0], l[1], l[2])
	pending.clear()


# --- ordinary blocks --------------------------------------------------------------------

## Pavement props round ordinary "mid" and "core" blocks. Run after every block
## is built (it reads where the street lamps went) and before the courier
## points, whose spots it keeps clear.
func dress() -> void:
	for i in isl.lights_pos.size():
		var p: Vector3 = isl.lights_pos[i]
		if is_equal_approx(p.y, 4.2) and not isl.blvd.lamps_moved.has(p):
			reserved.append(p)          # street lamps put their light 1.6 m out from the post
	reserved.append_array(isl.blvd.lamps_dropped)   # the boulevards' (boulevards.gd): same spots kept clear as before
	for i in range(isl.LO, isl.HI + 1):
		for j in range(isl.LO, isl.HI + 1):
			var cell := Vector2i(i, j)
			if not isl.land.has(cell) or markets.has(cell) or cell in [isl.SPIRE, isl.ZIGGURAT, isl.HOME]:
				continue
			var z: String = isl.zone[cell]
			if (z == "mid" or z == "core") and rng.randf() < DRESS_SHARE:
				if isl.avenues.owns(cell) or isl.blvd.touches(cell):
					# The pavement here is the avenues' (avenues.gd): draw the props' random
					# numbers all the same, so the other blocks are dressed as before.
					isl._discard(_dress_block.bind(isl._centre_of(cell), z == "core"))
					continue
				dressed.append(cell)
				_dress_block(isl._centre_of(cell), z == "core")


func _dress_block(c: Vector3, core: bool) -> void:
	var items: Array = ["pillar", "vending", "kiosk", "blade", "pillar", "bench", "machine"] if core else \
		["cart", "machine", "banners", "bench", "crates", "kiosk", "plants", "cart", "blade"]
	var taken: Array = []           # [side, from, to] stretches of pavement already used
	var corners: Array = []         # corner squares already used
	var lit := rng.randf() < 0.75
	for n in rng.randi_range(2, 4):
		var item: String = items[rng.randi() % items.size()]
		var side := rng.randi() % 4
		var out: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var across := Vector3(out.z, 0, out.x).abs()       # along the side
		if item == "kiosk":
			# On a corner square, where the lamps never stand.
			var end := 1.0 if rng.randf() < 0.5 else -1.0
			var corner := out * 9.35 + across * (9.35 * end)
			var key := Vector2i(roundi(corner.x), roundi(corner.z))
			if corners.has(key):
				continue
			corners.append(key)
			_face(c + corner + out * 0.6, out)
			_kiosk(1.15, 1.15, core)
			continue
		var width: float = {"pillar": 0.8, "vending": 2.9, "cart": 1.8, "machine": 1.0, "banners": 3.0,
			"bench": 1.6, "crates": 1.2, "plants": 1.6, "blade": 0.9}[item]
		var along := _free_spot(c, side, out, across, width, taken)
		if is_nan(along):
			continue
		taken.append([side, along - width / 2.0, along + width / 2.0])
		var front := 9.25 if item == "pillar" or item == "vending" or item == "machine" else 9.8
		_face(c + out * front + across * along, out)
		match item:
			"pillar": _pillar(-0.3)
			"vending": _vending(2.9, 0.72)
			"machine":
				_neon()
				var mw := _machine(0, -0.36, 1.0)
				_solid(-mw / 2.0, mw / 2.0, -0.7, 0.0, 2.0)
			"cart": _cart(1.8, 1.1)
			"banners":
				for s in [-1.0, 1.0]:
					_face(c + out * 9.65 + across * (along + s * 1.3), out.cross(Vector3.UP))
					_banner(1.0)
			"bench":
				_bench(0, -0.5, 1.5)
				_bin(1.05, -0.5)
			"crates":
				_crates(0, -0.6, 2, rng.randi_range(1, 3), false)
				_bin(0.0, -1.2)
			"plants":
				_plant(-0.5, -0.5)
				_plant(0.5, -0.5)
			"blade": _blade(-0.5)
		if lit and item in ["pillar", "vending", "cart", "machine", "blade"]:
			lit = false
			isl._light(_p(0, 2.2, 0.9), w.NEON[_neon()] if core else WARM, 0.9)


## A tall glowing sign on a post, its faces along the pavement so it shows
## from far down the street.
func _blade(z: float) -> void:
	_b("metal", 0, 0, z, 0.12, 4.9, 0.12)
	_b("stall_vsign%d" % _neon(), 0, 2.4, z + 0.45, 0.14, 2.4, 0.8)
	_b("metal", 0, 4.6, z + 0.25, 0.05, 0.05, 0.5)


## A slim info pillar centred at z, with screens front and back.
func _pillar(z: float) -> void:
	_b("metal", 0, 0, z, 0.7, 0.15, 0.55)
	_b("metal", 0, 0.15, z, 0.56, 2.4, 0.42)
	var ad := "stall_ad%d" % (rng.randi() % 3)
	_b(ad, 0, 0.85, z + 0.22, 0.48, 1.4, 0.04)
	_b(ad, 0, 0.85, z - 0.22, 0.48, 1.4, 0.04)
	_b("neon%d" % _neon(), 0, 2.55, z, 0.6, 0.1, 0.46)
	_solid(-0.35, 0.35, z - 0.28, z + 0.28, 2.6)


## A place along one side of a block for a prop `width` wide: clear of the
## street lamps, of props already `taken` there and, on the east and west
## sides, of the courier spots at z = 2. NAN if none was found.
func _free_spot(c: Vector3, side: int, out: Vector3, across: Vector3, width: float, taken: Array) -> float:
	for tries in 8:
		var along := rng.randf_range(-7.0 + width / 2.0, 7.0 - width / 2.0)
		var lo := along - width / 2.0
		var hi := along + width / 2.0
		var ok := not (out.x != 0.0 and hi > -0.8 and lo < 4.8)
		for t in taken:
			if t[0] == side and hi > float(t[1]) - 0.4 and lo < float(t[2]) + 0.4:
				ok = false
		var mid := c + out * 9.4 + across * along
		for p in reserved:
			var foot := p - out * 1.6
			if absf(foot.dot(out) - mid.dot(out)) < 1.0 and absf((foot - mid).dot(across)) < width / 2.0 + 0.5:
				ok = false
		if ok:
			return along
	return NAN
