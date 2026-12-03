extends RefCounted
## The Crown's upper level: a second street level 12 m up, threading between the
## downtown towers, with the ground streets underneath turned into a covered
## under-city, and landing pads on the towers at many heights.
##
## The plane is cut into 14 m tiles on the 28 m lattice: a tile is a crossing
## (two street lines meet), a street (between two crossings) or a block. The
## network is the set of raised tiles, read from STREETS and PLAZAS. A raised
## tile is decked over wherever no tower part stands at deck height (towers are
## recorded by island.gd as it builds them, in `island.towers`), so a deck
## always runs up to the tower walls, round fins and screens, and stops a hand's
## width short of them. Each tile is drawn on its own small grid, cut at every
## tower edge inside it, so no two pieces of deck overlap and every deck top is
## at exactly DECK. Its edges are then sorted: against another deck (nothing),
## against a wall (nothing: the wall is the barrier), the mouth of a ramp
## (nothing), or open (a railing).
##
## The ramps are ordinary roads.gd routes (`RAMPS`), whose last point butts
## against the edge of a crossing at exactly DECK.
##
## plan() runs before the island's blocks (it says which streets are raised, for
## the wet road under them and for the screens that must clear the deck);
## podium() builds a plaza block in place of its tower; build() runs after the
## blocks, the dressing and the courier points, before the island commits its
## batches. The upper level draws through island._box and the stall kit like the
## rest of the island, but into patches of its own (see `_patch_batch`), and its
## collision goes into the island's chunks. Own random generator.

const Tex := preload("res://scripts/textures.gd")

const SEED := 12012
const DECK := 12.0            # height of every deck top
const SLAB := 0.8             # deck thickness: the underside is at 11.2
const TILE := 14.0            # tile side, half the lattice pitch
const CLEAR := 0.12           # gap kept between a deck and a tower wall or fixture
const ROAD := 4.0             # half width of the carriageway; beyond it is walkway
const SNAP := 0.05            # deck pieces narrower than this are dropped
const RAIL_H := 0.9           # railing height as drawn...
const RAIL_SOLID := 1.6       # ...and as solid, so nobody hops over it
const RAIL_W := 0.4
const KERB := 4.3             # columns stand this far from a street's centre line
const PAD := 9.0              # landing pad side
const LIFT := Vector3(1.0, 2.4, 0.8)   # lift booth size (across, up, deep)

## Raised streets: [axis, line, from, to]. "x" is a street running north-south
## along x = 28 * line - 56, raised from z line `from` to z line `to` (both
## crossings included); "z" runs east-west along z = 28 * line - 56. Raise another
## street segment by adding (or lengthening) an entry; its crossings come with it.
const STREETS := [
	["x", 6, 5, 8],     # x = 112: north end (the north ramp comes in at z = 77), the Spire's west side, the plaza's west side
	["x", 7, 6, 8],     # x = 140: the Spire's east side, the plaza's east side
	["x", 8, 6, 7],     # x = 168: closes the east loop
	["z", 6, 5, 8],     # z = 112: west spur, the Spire's north side, the east loop
	["z", 7, 6, 9],     # z = 140: the Spire's south side, the east spur out to x = 196
	["z", 8, 6, 7],     # z = 168: the plaza's south side (the west ramp comes in at x = 105)
]
## More raised streets (the road audit, 2 Dec 2026): the two spurs that ended at a railing (z = 112 west of x = 112,
## z = 140 east of x = 168) are closed into loops round blocks (5, 6) and (8, 6), so the deck has no dead ends.
## Their tiles are added after every other, and their signs and walkway dressing take numbers from a generator of
## their own (`_own`), so nothing else on the deck moves. Same format as STREETS.
const LOOPS := [
	["x", 5, 6, 7],     # x = 84 from z = 112 to 140, round block (5, 6)'s west side
	["z", 7, 5, 6],     # z = 140 from x = 84 to 112
	["x", 9, 6, 7],     # x = 196 from z = 112 to 140, round block (8, 6)'s east side
	["z", 6, 8, 9],     # z = 112 from x = 168 to 196
]
## Blocks given over to a raised plaza on a podium, instead of a tower (island.gd
## builds the tower into scratch and throws it away, so the city's layout holds).
const PLAZAS := [Vector2i(6, 7)]
## roads.gd routes that climb onto the deck: their last cross-section is a ramp mouth.
const RAMPS := ["crown north ramp", "crown west ramp"]
## Lifts between the street and the deck: [block, side of it the street is on,
## end of that side]. Each stands on the pavement corner, with its twin on the deck above.
const LIFTS := [
	[Vector2i(6, 7), Vector2i(-1, 0), 1.0],    # the plaza podium, south-west corner
	[Vector2i(8, 7), Vector2i(1, 0), -1.0],    # the east spur's end
	[Vector2i(5, 6), Vector2i(0, -1), 1.0],    # the west spur's end (on the block's north side since piece 4: Meridian
	                                           # Avenue, downtown.gd, took the west side's pavement)
]
## Pads are hung off tower tiers near these heights (see `_pads`); the first two
## are over raised streets and have a lift down to the deck.
const PAD_HEIGHTS := [38.0, 62.0, 28.0, 50.0, 78.0, 100.0, 124.0, 146.0]
const WALL_PADS := [28.0, 33.0, 38.0, 44.0]   # heights a pad may also be bracketed to a bare wall
const LANES_BELOW := 35.0     # hover traffic runs above every other street up to here (island._air_traffic)
const PAD_DROPS := 4          # how many pads are courier drop points
## What stands round the edge of a plaza: [piece, position from the block centre,
## the way it faces]. The middle (4.6 m either way) is kept clear for landing.
const PLAZA_KIT := [
	["gate", Vector2(0.0, -7.1), Vector2(0, -1)],
	["kiosk", Vector2(-5.2, 6.3), Vector2(0, -1)],
	["kiosk", Vector2(5.2, 6.3), Vector2(0, -1)],
	["vending", Vector2(-6.4, -1.6), Vector2(1, 0)],
	["vending", Vector2(6.4, 1.6), Vector2(-1, 0)],
	["pillar", Vector2(-5.8, -5.8), Vector2(0, -1)],
	["pillar", Vector2(5.8, -5.8), Vector2(0, -1)],
	["bench", Vector2(-1.4, 6.6), Vector2(0, -1)],
	["bench", Vector2(1.4, 6.6), Vector2(0, -1)],
	["plants", Vector2(-6.4, 4.0), Vector2(1, 0)],
	["plants", Vector2(6.4, -4.0), Vector2(-1, 0)],
	["banner", Vector2(-3.8, -6.8), Vector2(1, 0)],
	["banner", Vector2(3.8, -6.8), Vector2(-1, 0)],
]

var isl                       # the island
var w                         # the world
var rng := RandomNumberGenerator.new()
var tiles := {}               # Vector2i tile -> "cross", "street" or "block"
var extra := {}               # Vector2i tile -> true: first raised by LOOPS
var obstacles := {}           # Vector2i tile -> Array of Rect2 (x, z): tower parts at deck height, grown by CLEAR
var grids := {}               # Vector2i tile -> {"xs", "zs", "keys"}: the tile's cells and what covers them
var mouths: Array = []        # [Vector3 centre, Vector3 across, half width] where a ramp meets the deck
var pads: Array = []          # {"pos": centre of the pad top, "dir": out from the tower, "lift": bool}
var lift_spots: Array[Vector3] = []   # where the lifts stand (street level), kept clear of columns
var taken: Array[Vector3] = []        # spots on the deck already used (lamps, booths), kept clear by the dressing
var rails: Array = []         # railing runs: [along x, at, outward sign, from, to]
var patches := {}             # Vector2i -> {"batches": {key: SurfaceTool}, "centre": Vector3}


# --- the network ------------------------------------------------------------------------

func plan(island) -> void:
	isl = island
	w = island.w
	rng.seed = SEED
	for s in STREETS:
		var along_x: bool = s[0] == "z"
		for v in range(2 * int(s[2]), 2 * int(s[3]) + 1):
			var t := Vector2i(v, 2 * int(s[1])) if along_x else Vector2i(2 * int(s[1]), v)
			tiles[t] = "cross" if v % 2 == 0 else "street"
	for cell in PLAZAS:
		tiles[Vector2i(2 * cell.x + 1, 2 * cell.y + 1)] = "block"
	for s in LOOPS:
		var along_x: bool = s[0] == "z"
		for v in range(2 * int(s[2]), 2 * int(s[3]) + 1):
			var t := Vector2i(v, 2 * int(s[1])) if along_x else Vector2i(2 * int(s[1]), v)
			if not tiles.has(t):
				tiles[t] = "cross" if v % 2 == 0 else "street"
				extra[t] = true
	for name in RAMPS:
		var r: Dictionary = w.roads.route(name)
		var pos: PackedVector3Array = r["pos"]
		var right: PackedVector3Array = r["right"]
		var half: PackedFloat32Array = r["half"]
		var k := pos.size() - 1
		mouths.append([pos[k], right[k], half[k] + w.roads.BARRIER_W])
	_materials()


func _materials() -> void:
	isl._def("road_wet", Tex.wet_road(rng))
	isl._def("pad_plate", Tex.pad_plate(rng))
	isl._def("deck_tiles", Tex.market_floor(rng))
	# The deck's underside, ribs and columns: the island's concrete in shadow, so
	# the covered street reads as a canyon with a lid.
	isl._def("under", isl.defs["concrete"]["tex"], 0.0, Color(0.5, 0.48, 0.55))


## The tile holding a point: x = 14 u - 56, so even u are street lines.
func tile_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 56.0 + TILE / 2.0) / TILE), floori((p.z + 56.0 + TILE / 2.0) / TILE))


func _tile_rect(t: Vector2i) -> Rect2:
	return Rect2(TILE * t.x - 56.0 - TILE / 2.0, TILE * t.y - 56.0 - TILE / 2.0, TILE, TILE)


## True if the deck network is over (or under) the point: for the wet road under it.
func raised(p: Vector3) -> bool:
	return tiles.has(tile_of(p))


## Height for something hung on a tower face with `half` of it below its centre at
## `p`: lifted clear of the deck's traffic if it is over a raised street.
func above_deck(p: Vector3, half: float) -> float:
	if raised(p) and p.y - half < DECK + 4.0:
		return DECK + 4.0 + half
	return p.y


## True if `p` is on the deck network's top (or within 0.8 m above it).
func on_deck(p: Vector3) -> bool:
	return p.y > DECK - 0.3 and p.y < DECK + 0.8 and _covered(p.x, p.z)


## The middle of the deck lane nearest `p` (above or below it) on a raised street,
## and the way traffic runs in it: where a vehicle called to someone on the deck
## (`on_deck`) should be set down. Empty off the raised streets.
func deck_lane(p: Vector3) -> Dictionary:
	var t := tile_of(p)
	if tiles.get(t, "") != "street":
		return {}
	var r := _tile_rect(t)
	var along_x := t.x % 2 == 1          # an east-west street
	var line := r.get_center().y if along_x else r.get_center().x
	var off := (p.z if along_x else p.x) - line
	var side := 2.0 if off >= 0.0 else -2.0
	var offset := Vector3(0, 0, side) if along_x else Vector3(side, 0, 0)
	var spot := Vector3(p.x, DECK, line) + offset if along_x else Vector3(line, DECK, p.z) + offset
	var dir := Vector3.UP.cross(offset).normalized()      # traffic keeps right
	return {"pos": spot, "dir": dir} if _covered(spot.x, spot.z) else {}


# --- the plaza block --------------------------------------------------------------------

## The podium under a plaza: a low block with shopfronts at street level, as tall
## as the deck's underside, so the plaza on top is part of the deck.
func podium(cell: Vector2i) -> void:
	var c: Vector3 = isl._centre_of(cell)
	var half: float = w.BLOCK / 2.0 - w.INSET
	var top := DECK - SLAB
	isl._box("concrete", c + Vector3(0, top / 2.0, 0), Vector3(half * 2.0, top, half * 2.0), 2.0, true, "concrete")
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var across := Vector3(d.z, 0, d.x).abs()
		var face: Vector3 = c + d * (half + 0.05)
		var shop := "stall_shelf%d" % (rng.randi() % 4)
		for s in [-1.0, 1.0]:
			isl._box(shop, face + across * s * 4.2 + Vector3(0, 1.4, 0), across * 6.0 + Vector3(0, 2.4, 0) + d.abs() * 0.1, 0.0)
		isl._box("metal", face + d * 0.3 + Vector3(0, 2.75, 0), across * (half * 2.0) + Vector3(0, 0.12, 0) + d.abs() * 0.7, 2.0)
		isl._box("lamp", face + d * 0.66 + Vector3(0, 2.7, 0), across * (half * 2.0) + Vector3(0, 0.06, 0) + d.abs() * 0.06, 0.0)
		isl._light(face + d * 2.0 + Vector3(0, 2.2, 0), Color(1.0, 0.8, 0.55), 0.8)


# --- patches --------------------------------------------------------------------------------

## island._batch's stand-in while the upper level is built: a surface per material
## per patch (two tiles square, one lattice block).
func _patch_batch(key: String, p: Vector3) -> SurfaceTool:
	var id := Vector2i(floori((p.x + 56.0) / (2.0 * TILE)), floori((p.z + 56.0) / (2.0 * TILE)))
	if not patches.has(id):
		patches[id] = {"batches": {}, "centre": Vector3((id.x + 0.5) * 2.0 * TILE - 56.0, DECK, (id.y + 0.5) * 2.0 * TILE - 56.0)}
	var batches: Dictionary = patches[id]["batches"]
	if not batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = st
	return batches[key]


## Meshes and materials for the patches, as island._commit does for its chunks,
## each patch lit by the lights within reach of it.
func _commit() -> void:
	for id in patches:
		var mats: Array = []
		var batches: Dictionary = patches[id]["batches"]
		for key in batches:
			var d: Dictionary = isl.defs[key]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			var mi := MeshInstance3D.new()
			mi.mesh = (batches[key] as SurfaceTool).commit()
			mi.material_override = m
			isl.add_child(mi)
			mats.append(m)
		isl._light_materials(mats, patches[id]["centre"], 2.0 * TILE * 0.71 + 22.0, w.MAX_LIGHTS)


# --- building ---------------------------------------------------------------------------

func build() -> void:
	# Everything up here is drawn into patches of its own, two tiles square, each
	# lit by the lights nearest it: downtown's chunks hold far more lights than a
	# chunk's materials can take, and a deck at a chunk's edge would come out dark.
	isl.sink = _patch_batch
	_collect_obstacles()
	for t: Vector2i in tiles:
		_grid(t)
	for t: Vector2i in tiles:
		_draw_tile(t)
	_edges()
	_markings()
	_lifts()
	_underside()
	_lamps()
	_signs()
	_pads()
	_plaza_dressing()
	_walkway_dressing()
	_drops()
	isl.sink = Callable()
	_commit()


## Tower parts that reach deck height, filed under every tile they touch.
func _collect_obstacles() -> void:
	for part in isl.towers:
		var b: AABB = part["box"]
		if b.end.y < DECK - SLAB - 0.3 or b.position.y > DECK + 3.0:
			continue
		var rect := Rect2(b.position.x - CLEAR, b.position.z - CLEAR, b.size.x + 2.0 * CLEAR, b.size.z + 2.0 * CLEAR)
		for t: Vector2i in tiles:
			if _tile_rect(t).intersects(rect):
				if not obstacles.has(t):
					obstacles[t] = []
				obstacles[t].append(rect)


func _blocked(x: float, z: float) -> bool:
	for r in obstacles.get(tile_of(Vector3(x, 0, z)), []):
		var rect: Rect2 = r
		if x > rect.position.x and x < rect.end.x and z > rect.position.y and z < rect.end.y:
			return true
	return false


func _covered(x: float, z: float) -> bool:
	return tiles.has(tile_of(Vector3(x, 0, z))) and not _blocked(x, z)


## What covers a point of a raised tile: carriageway, walkway or plaza floor.
func _surface(t: Vector2i, x: float, z: float) -> String:
	var kind: String = tiles[t]
	if kind == "block":
		return "deck_tiles"
	var c := _tile_rect(t).get_center()
	var on_x := t.x % 2 == 0 and absf(x - c.x) <= ROAD      # within a north-south carriageway
	var on_z := t.y % 2 == 0 and absf(z - c.y) <= ROAD
	return "road" if on_x or on_z else "paving"


## Cuts a tile at its obstacles' edges and its carriageway edges, and marks each
## cell with its surface ("" where a tower stands).
func _grid(t: Vector2i) -> void:
	var r := _tile_rect(t)
	var xs := [r.position.x, r.end.x]
	var zs := [r.position.y, r.end.y]
	var c := r.get_center()
	if t.x % 2 == 0:
		xs.append_array([c.x - ROAD, c.x + ROAD])
	if t.y % 2 == 0:
		zs.append_array([c.y - ROAD, c.y + ROAD])
	for o in obstacles.get(t, []):
		var rect: Rect2 = o
		xs.append_array([rect.position.x, rect.end.x])
		zs.append_array([rect.position.y, rect.end.y])
	xs = _cut(xs, r.position.x, r.end.x)
	zs = _cut(zs, r.position.y, r.end.y)
	var keys := []
	for j in zs.size() - 1:
		var row := []
		for i in xs.size() - 1:
			var x: float = (xs[i] + xs[i + 1]) / 2.0
			var z: float = (zs[j] + zs[j + 1]) / 2.0
			row.append("" if _blocked(x, z) else _surface(t, x, z))
		keys.append(row)
	grids[t] = {"xs": xs, "zs": zs, "keys": keys}


## Sorted, unique cut positions inside [lo, hi], dropping slivers.
func _cut(list: Array, lo: float, hi: float) -> Array:
	list.sort()
	var out := [lo]
	for v in list:
		var f: float = v
		if f > float(out[-1]) + SNAP and f < hi - SNAP:
			out.append(f)
	out.append(hi)
	return out


## Merges a tile's cells into rectangles of one surface each: runs along x, then
## runs stacked along z. Returns [x0, x1, z0, z1, key].
func _rects(t: Vector2i) -> Array:
	var g: Dictionary = grids[t]
	var xs: Array = g["xs"]
	var zs: Array = g["zs"]
	var keys: Array = g["keys"]
	var open: Dictionary = {}       # [i0, i1, key] -> rect still growing down the rows
	var out: Array = []
	for j in keys.size():
		var row: Array = keys[j]
		var runs: Dictionary = {}
		var i := 0
		while i < row.size():
			var key: String = row[i]
			var i1 := i
			while i1 + 1 < row.size() and row[i1 + 1] == key:
				i1 += 1
			if key != "":
				runs[[i, i1, key]] = true
			i = i1 + 1
		for run in open.keys():
			if not runs.has(run):
				out.append(open[run])
				open.erase(run)
		for run in runs:
			if open.has(run):
				open[run][3] = zs[j + 1]
			else:
				open[run] = [xs[run[0]], xs[run[1] + 1], zs[j], zs[j + 1], run[2]]
	out.append_array(open.values())
	return out


func _draw_tile(t: Vector2i) -> void:
	var block: bool = tiles[t] == "block"
	for rect in _rects(t):
		var x0: float = rect[0]
		var x1: float = rect[1]
		var z0: float = rect[2]
		var z1: float = rect[3]
		_flat(rect[4], x0, x1, z0, z1, DECK, true, 2.5, 4.0)
		if not block:
			_flat("under", x0, x1, z0, z1, DECK - SLAB, false, 4.0, 3.0)   # the podium fills a plaza's underside
		# Collision a touch larger than the piece, so neighbouring pieces overlap
		# (all at exactly DECK on top) and nothing catches on a seam.
		var size := Vector3(x1 - x0 + 2.0 * SNAP, SLAB, z1 - z0 + 2.0 * SNAP)
		isl._solid(Vector3((x0 + x1) / 2.0, DECK - SLAB / 2.0, (z0 + z1) / 2.0), size)


## A horizontal face facing up or down, cut about every `step` metres for vertex
## lighting, its texture repeating every `tile` metres in world space.
func _flat(key: String, x0: float, x1: float, z0: float, z1: float, y: float, up: bool, step: float, tile: float) -> void:
	var nx := maxi(1, ceili((x1 - x0) / step))
	var nz := maxi(1, ceili((z1 - z0) / step))
	var st: SurfaceTool = isl._batch(key, Vector3((x0 + x1) / 2.0, y, (z0 + z1) / 2.0))
	var n := Vector3.UP if up else Vector3.DOWN
	for a in nx:
		for b in nz:
			var xa := lerpf(x0, x1, float(a) / nx)
			var xb := lerpf(x0, x1, float(a + 1) / nx)
			var za := lerpf(z0, z1, float(b) / nz)
			var zb := lerpf(z0, z1, float(b + 1) / nz)
			_quad(st, [Vector3(xa, y, za), Vector3(xb, y, za), Vector3(xb, y, zb), Vector3(xa, y, zb)], n, tile)


## A vertical face from `a` to `b` (level, at height y0) up to y1, facing `n`.
func _wall(key: String, a: Vector3, b: Vector3, y0: float, y1: float, n: Vector3) -> void:
	var st: SurfaceTool = isl._batch(key, (a + b) / 2.0)
	var segs := maxi(1, ceili(a.distance_to(b) / 3.0))
	for k in segs:
		var p := a.lerp(b, float(k) / segs)
		var q := a.lerp(b, float(k + 1) / segs)
		_quad(st, [Vector3(p.x, y0, p.z), Vector3(q.x, y0, q.z), Vector3(q.x, y1, q.z), Vector3(p.x, y1, p.z)], n, 2.0)


## One quad, wound like island._box (front faces clockwise), UVs in world metres.
func _quad(st: SurfaceTool, q: Array, n: Vector3, tile: float) -> void:
	var uvs: Array[Vector2] = []
	for v in q:
		var p: Vector3 = v
		if absf(n.y) > 0.5:
			uvs.append(Vector2(p.x / tile, p.z / tile))
		else:
			uvs.append(Vector2((p.x + p.z) / tile, -p.y / tile))
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var order: Array = tri
		var a: Vector3 = q[tri[0]]
		var b: Vector3 = q[tri[1]]
		var c: Vector3 = q[tri[2]]
		if (b - a).cross(c - a).dot(n) > 0.0:
			order = [tri[0], tri[2], tri[1]]
		for i in order:
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(q[i])


## A box seen from below too: island._box leaves out undersides, so add one.
func _hung(key: String, pos: Vector3, size: Vector3, tile := 2.0) -> void:
	isl._box(key, pos, size, tile)
	var h := size / 2.0
	_flat(key, pos.x - h.x, pos.x + h.x, pos.z - h.z, pos.z + h.z, pos.y - h.y, false, 4.0, tile)


# --- edges and railings -------------------------------------------------------------------

## Walks the edge of every deck piece. Edges against another deck are left alone,
## edges against a tower are left open (the wall is the barrier), edges at a ramp
## mouth are left open, and every other edge gets the slab's side and a railing.
func _edges() -> void:
	var runs: Dictionary = {}       # [axis, coordinate, outward sign] -> Array of [from, to]
	for t: Vector2i in tiles:
		var g: Dictionary = grids[t]
		var xs: Array = g["xs"]
		var zs: Array = g["zs"]
		var keys: Array = g["keys"]
		for j in keys.size():
			for i in (keys[j] as Array).size():
				if keys[j][i] == "":
					continue
				# West, east, north, south sides of the cell: [runs along x, fixed coordinate,
				# from, to, outward sign, neighbour inside the tile, its column, its row].
				var sides := [
					[false, xs[i], zs[j], zs[j + 1], -1.0, i > 0, i - 1, j],
					[false, xs[i + 1], zs[j], zs[j + 1], 1.0, i + 1 < xs.size() - 1, i + 1, j],
					[true, zs[j], xs[i], xs[i + 1], -1.0, j > 0, i, j - 1],
					[true, zs[j + 1], xs[i], xs[i + 1], 1.0, j + 1 < zs.size() - 1, i, j + 1],
				]
				for s in sides:
					if s[5]:
						continue              # inside the tile: more deck, or a tower part (a wall)
					for piece in _split(s, t):
						_edge_piece(runs, s[0], s[1], piece[0], piece[1], s[4])
	_railings(runs)


## Cuts a cell side on the tile's border at the neighbouring tile's own cuts, so
## each piece faces one thing.
func _split(s: Array, t: Vector2i) -> Array:
	var along_x: bool = s[0]
	var out_sign: float = s[4]
	var next := t + (Vector2i(0, int(out_sign)) if along_x else Vector2i(int(out_sign), 0))
	var cuts := [s[2], s[3]]
	if grids.has(next):
		cuts.append_array(grids[next]["xs"] if along_x else grids[next]["zs"])
	for m in mouths:
		var centre: Vector3 = m[0]
		var across: Vector3 = m[1]
		var half: float = m[2]
		for k in [-1.0, 1.0]:
			var e: Vector3 = centre + across * half * k
			cuts.append(e.x if along_x else e.z)
	cuts = _cut(cuts, s[2], s[3])
	var out := []
	for k in cuts.size() - 1:
		out.append([cuts[k], cuts[k + 1]])
	return out


func _edge_piece(runs: Dictionary, along_x: bool, at: float, from: float, to: float, out_sign: float) -> void:
	var mid := (from + to) / 2.0
	var probe := Vector3(mid, 0, at + out_sign * 0.03) if along_x else Vector3(at + out_sign * 0.03, 0, mid)
	if _covered(probe.x, probe.z) or _blocked(probe.x, probe.z) or _in_mouth(probe):
		return
	var a := Vector3(from, 0, at) if along_x else Vector3(at, 0, from)
	var b := Vector3(to, 0, at) if along_x else Vector3(at, 0, to)
	var n := Vector3(0, 0, out_sign) if along_x else Vector3(out_sign, 0, 0)
	_wall("concrete", a, b, DECK - SLAB, DECK, n)
	var key := [along_x, snappedf(at, 0.001), out_sign]
	if not runs.has(key):
		runs[key] = []
	runs[key].append([from, to])


func _in_mouth(p: Vector3) -> bool:
	for m in mouths:
		var centre: Vector3 = m[0]
		var across: Vector3 = m[1]
		var half: float = m[2]
		var d := p - centre
		d.y = 0.0
		if absf(d.dot(across)) <= half + 0.01 and absf(d.dot(Vector3(across.z, 0, -across.x))) < 0.5:
			return true
	return false


## Joins each line's pieces into runs and stands a railing on each: concrete,
## a reflective stripe on top (a neon line until 30 Nov), a beam under the slab's edge, and collision taller than
## it looks. Where two runs meet at a corner the one along x keeps the corner.
func _railings(runs: Dictionary) -> void:
	var joined: Array = []          # [along_x, at, out, from, to]
	for key in runs:
		var pieces: Array = runs[key]
		pieces.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var cur: Array = pieces[0].duplicate()
		for k in range(1, pieces.size()):
			if float(pieces[k][0]) <= float(cur[1]) + 0.01:
				cur[1] = maxf(cur[1], pieces[k][1])
			else:
				joined.append([key[0], key[1], key[2], cur[0], cur[1]])
				cur = pieces[k].duplicate()
		joined.append([key[0], key[1], key[2], cur[0], cur[1]])
	for run in joined:
		var along_x: bool = run[0]
		var at: float = run[1]
		var out: float = run[2]
		var from: float = run[3]
		var to: float = run[4]
		if not along_x:
			# Give the corner to a railing along x that ends here, on this side.
			for other in joined:
				if not other[0]:
					continue
				var on_line: bool = float(other[3]) - 0.01 <= at and float(other[4]) + 0.01 >= at
				if on_line and absf(float(other[1]) - from) < 0.01 and float(other[2]) < 0.0:
					from += RAIL_W
				if on_line and absf(float(other[1]) - to) < 0.01 and float(other[2]) > 0.0:
					to -= RAIL_W
		if to - from < 0.05:
			continue
		rails.append([along_x, at, out, from, to])
		var inset := at - out * RAIL_W / 2.0
		var length := to - from
		var mid := (from + to) / 2.0
		var centre := Vector3(mid, 0, inset) if along_x else Vector3(inset, 0, mid)
		var size := Vector3(length, 0, RAIL_W) if along_x else Vector3(RAIL_W, 0, length)
		isl._box("concrete", centre + Vector3(0, DECK + RAIL_H / 2.0, 0), size + Vector3(0, RAIL_H, 0), 2.0)
		isl._box("road_stripe1", centre + Vector3(0, DECK + RAIL_H + 0.02, 0), Vector3(length, 0.04, 0.12) if along_x else Vector3(0.12, 0.04, length), 0.0)
		isl._solid(centre + Vector3(0, DECK + RAIL_SOLID / 2.0, 0), size + Vector3(0, RAIL_SOLID, 0))
		_hung("under", centre + Vector3(0, DECK - SLAB - 0.3, 0), size + Vector3(0, 0.6, 0))   # an edge beam under the railing


# --- the deck's surface ---------------------------------------------------------------------

## Lane lines down every raised street: a dashed centre line and solid edge lines
## where the carriageway meets the walkway.
func _markings() -> void:
	for t: Vector2i in tiles:
		if tiles[t] != "street":
			continue
		var c := _tile_rect(t).get_center()
		var along_x := t.x % 2 == 1
		var at := func(along: float, off: float) -> Vector3:
			return Vector3(c.x + along, DECK + 0.01, c.y + off) if along_x else Vector3(c.x + off, DECK + 0.01, c.y + along)
		var dash := Vector3(2.0, 0.02, 0.16) if along_x else Vector3(0.16, 0.02, 2.0)
		for k in [-1.0, 0.0, 1.0]:
			isl._box("marking", at.call(k * TILE / 3.0, 0.0), dash, 1.0)
		var line := Vector3(TILE, 0.02, 0.14) if along_x else Vector3(0.14, 0.02, TILE)
		for s in [-1.0, 1.0]:
			isl._box("marking", at.call(0.0, s * (ROAD - 0.25)), line, 1.0)


## Lamp posts on the walkways, one per raised street, standing against the tower
## side and leaning out over the carriageway.
func _lamps() -> void:
	for t: Vector2i in tiles:
		if tiles[t] != "street":
			continue
		var c := _tile_rect(t).get_center()
		var along_x := t.x % 2 == 1
		var first := 1.0 if (t.x + t.y) % 4 < 2 else -1.0
		for s in [first, -first]:
			var edge := _edge_offset(c, along_x, s)
			if edge - 0.35 < ROAD + 0.25:
				continue                          # no room for a post on this side (the Spire's)
			var out := Vector3(0, 0, s) if along_x else Vector3(s, 0, 0)
			var foot := Vector3(c.x, DECK, c.y) + out * (edge - 0.35)
			isl._box("metal", foot + Vector3(0, 2.9, 0), Vector3(0.16, 5.8, 0.16), 1.0)
			isl._solid(foot + Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
			isl._box("metal", foot - out * 0.8 + Vector3(0, 5.75, 0), (Vector3(0.12, 0.1, 1.6) if along_x else Vector3(1.6, 0.1, 0.12)), 1.0)
			_hung("lamp_cool", foot - out * 1.5 + Vector3(0, 5.6, 0), Vector3(0.5, 0.14, 0.5), 0.0)
			isl._light(foot - out * 1.8 + Vector3(0, 5.0, 0), Color(0.6, 0.9, 1.0), 0.9)
			taken.append(foot)
			break


## How far the deck reaches from a street's centre line toward side `s`.
func _edge_offset(c: Vector2, along_x: bool, s: float) -> float:
	var off := ROAD
	while off < TILE / 2.0:
		var p := Vector2(c.x, c.y + s * (off + 0.1)) if along_x else Vector2(c.x + s * (off + 0.1), c.y)
		if not _covered(p.x, p.y):
			break
		off += 0.1
	return off


# --- under the deck ---------------------------------------------------------------------------

## The under-city: ribs and services under the slab, warm lamps slung low, and
## columns on the pavement corners. Tower walls carry the deck between the columns.
func _underside() -> void:
	var under := DECK - SLAB
	for t: Vector2i in tiles:
		var kind: String = tiles[t]
		if kind == "block":
			continue
		var c := _tile_rect(t).get_center()
		var along_x := t.x % 2 == 1
		if kind == "street":
			# Ribs across the street, run into the tower walls either side.
			for k in [-1.0, 0.0, 1.0]:
				var p := Vector3(c.x + k * TILE / 3.0, under - 0.3, c.y) if along_x else Vector3(c.x, under - 0.3, c.y + k * TILE / 3.0)
				_hung("under", p, Vector3(0.4, 0.6, TILE - 0.2) if along_x else Vector3(TILE - 0.2, 0.6, 0.4))
			_columns(t, c, along_x)
		# A lamp hung under the middle of every street and crossing.
		var lamp := Vector3(c.x, 0, c.y)
		isl._box("metal", lamp + Vector3(0, (under + 9.4) / 2.0, 0), Vector3(0.06, under - 9.4, 0.06), 1.0)
		_hung("lamp", lamp + Vector3(0, 9.3, 0), Vector3(0.9, 0.2, 0.5) if along_x else Vector3(0.5, 0.2, 0.9), 0.0)
		isl._light(lamp + Vector3(0, 8.9, 0), Color(1.0, 0.7, 0.4), 1.0)
	# Pipes and a duct down each raised street, end to end.
	for s in STREETS + LOOPS:
		var along_x: bool = s[0] == "z"
		var line: float = 28.0 * float(s[1]) - 56.0
		var a: float = 28.0 * float(s[2]) - 56.0 - TILE / 2.0 + 0.3
		var b: float = 28.0 * float(s[3]) - 56.0 + TILE / 2.0 - 0.3
		for spec in [[2.6, 0.3, 0.3, "metal"], [-2.6, 0.3, 0.3, "rust"], [-3.4, 0.8, 0.5, "metal"]]:
			var off: float = spec[0]
			var wd: float = spec[1]
			var ht: float = spec[2]
			var centre := Vector3((a + b) / 2.0, under - 0.6 - ht / 2.0, line + off) if along_x else Vector3(line + off, under - 0.6 - ht / 2.0, (a + b) / 2.0)
			_hung(spec[3], centre, Vector3(b - a, ht, wd) if along_x else Vector3(wd, ht, b - a))


## Columns at the kerb either side of a raised street, near the block corners,
## where the street lamps and pavement props never stand (they keep to 7 m of a
## block's middle). They leave 8 m of road and most of the pavement clear. A
## column is left out where something is already there.
func _columns(t: Vector2i, c: Vector2, along_x: bool) -> void:
	for s in [-1.0, 1.0]:
		var block := Vector3(c.x, 0, c.y + s * TILE) if along_x else Vector3(c.x + s * TILE, 0, c.y)
		if isl.SPIRE == w.cell_at(block):
			continue                              # the Spire's base comes right up to the street
		for end in [-1.0, 1.0]:
			var p := Vector3(c.x + end * 8.1, 0, c.y + s * KERB) if along_x else Vector3(c.x + s * KERB, 0, c.y + end * 8.1)
			p = isl.blvd.downtown.column_spot(p, along_x)    # off a downtown avenue's carriageway (median or sidewalk)
			if is_nan(p.x) or not _covered(p.x, p.z) or not _clear(p, 0.9):
				continue
			isl._box("under", p + Vector3(0, (DECK - SLAB) / 2.0, 0), Vector3(0.6, DECK - SLAB, 0.6), 2.0, true)
			_hung("metal", p + Vector3(0, DECK - SLAB - 0.35, 0), Vector3(1.1, 0.7, 1.1))
			isl._box("stall_paint2", p + Vector3(0, 1.0, 0), Vector3(0.64, 0.5, 0.64), 0.0)   # a hazard band at bumper height


## True if nothing solid at street level (pavement props, lift booths, drop boxes)
## is within `gap` of `p`.
func _clear(p: Vector3, gap: float) -> bool:
	for q in lift_spots:
		if Vector2(q.x - p.x, q.z - p.z).length() < gap + 0.8:
			return false
	for d in w.drop_points:
		if Vector2(d.position.x - p.x, d.position.z - p.z).length() < gap + 0.5:
			return false
	var body: Node = isl._chunk(p)["body"]
	for n in body.get_children():
		var cs := n as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D):
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size
		if size.y > 6.0 or cs.position.y - size.y / 2.0 > 3.0 or cs.position.y + size.y / 2.0 < 0.2:
			continue                              # towers, ground, and things overhead
		if absf(cs.position.x - p.x) < size.x / 2.0 + gap and absf(cs.position.z - p.z) < size.z / 2.0 + gap:
			return false
	return true


## Neon signs low on the tower bases facing the covered streets, some casting light.
func _signs() -> void:
	var main := rng
	for t: Vector2i in tiles:
		rng = _own(t, 1) if extra.has(t) else main
		if tiles[t] != "street" or rng.randf() > 0.55:
			continue
		var c := _tile_rect(t).get_center()
		var along_x := t.x % 2 == 1
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var probe := Vector3(c.x, 5.0, c.y + s * 6.9) if along_x else Vector3(c.x + s * 6.9, 5.0, c.y)
		var face := NAN
		for part in isl.towers:
			var b: AABB = part["box"]
			if (part["kind"] == "tier" or part["kind"] == "spire") and b.grow(0.05).has_point(probe):
				face = (b.position.z if s > 0.0 else b.end.z) if along_x else (b.position.x if s > 0.0 else b.end.x)
		if is_nan(face):
			continue
		var i: int = rng.randi() % w.NEON.size()
		var sw := rng.randf_range(3.0, 5.0)
		var sh := rng.randf_range(1.0, 1.7)
		var y := rng.randf_range(3.6, 7.6)
		var along := rng.randf_range(-3.0, 3.0)
		var pos := Vector3(c.x + along, y, face - s * 0.12) if along_x else Vector3(face - s * 0.12, y, c.y + along)
		var size := Vector3(sw, sh, 0.2) if along_x else Vector3(0.2, sh, sw)
		var box := AABB(pos - size / 2.0, size)
		var free := true
		for part in isl.towers:
			if part["kind"] == "fixture" and (part["box"] as AABB).intersects(box.grow(0.1)):
				free = false
		if not free:
			continue
		isl._box("sign%d" % i, pos, size, 0.0)
		isl.gf.avoid(pos, size)
		if rng.randf() < 0.5:
			var out := Vector3(0, 0, -s) if along_x else Vector3(-s, 0, 0)
			isl._light(pos + out * 1.5, w.NEON[i], 1.2)
	rng = main


## A generator of a LOOPS tile's own, so the deck's shared one draws exactly what it did before them.
func _own(t: Vector2i, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(t.x, t.y, salt)) ^ SEED
	return r


# --- on-foot access --------------------------------------------------------------------------

## Lift booths: one on the pavement, its twin on the deck straight above.
func _lifts() -> void:
	var m: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), w.NEON[1]), w.face_uv(1, 1))
	for spec in LIFTS:
		var cell: Vector2i = spec[0]
		var side: Vector2i = spec[1]
		var out := Vector3(side.x, 0, side.y)
		var across := Vector3(absf(out.z), 0, absf(out.x))
		var foot: Vector3 = isl._centre_of(cell) + out * 9.4 + across * 8.1 * float(spec[2])
		lift_spots.append(foot)
		var size := across * LIFT.x + out.abs() * LIFT.z + Vector3(0, LIFT.y, 0)
		var low := foot + out * 1.3 + Vector3(0, 0.1, 0)
		var high := foot + out * 1.3 + Vector3(0, DECK + 0.1, 0)
		_booth(foot + Vector3(0, LIFT.y / 2.0, 0), size, m, "E: Lift up to the Crown deck", high, out)
		_booth(foot + Vector3(0, DECK + LIFT.y / 2.0, 0), size, m, "E: Lift down to the street", low, out)
		taken.append(foot + Vector3(0, DECK, 0))


## One lift booth, which sends the player to `to`, facing `facing`.
func _booth(pos: Vector3, size: Vector3, m: ShaderMaterial, text: String, to: Vector3, facing: Vector3) -> void:
	var booth: Node3D = w.box(pos, size, m, true)
	booth.set_meta("tip", "transit")
	booth.set_meta("prompt", func() -> String: return text)
	booth.set_meta("action", func() -> void: w.teleport(to, atan2(-facing.x, -facing.z)))
	isl._box("tube_white", pos + Vector3(0, size.y / 2.0 + 0.05, 0), size + Vector3(0.1, 0.1 - size.y, 0.1), 0.0)   # was a cyan neon cap (2 Dec 2026)


# --- landing pads -----------------------------------------------------------------------------

## Pads hung off tower tiers: at a tier's roof level, beside its roof, or lower
## down on a bare wall. Every tier face is a candidate if a pad there, its bracket
## and the air above it are clear of every tower part, and a low one is not in a
## street the hover traffic threads. For each wanted height the nearest candidate
## is taken that is not close to a pad already chosen. The first two must be over
## a raised street, for their lifts.
func _pads() -> void:
	var options: Array = []
	for part in isl.towers:
		if part["kind"] != "tier" and part["kind"] != "slab":
			continue
		var b: AABB = part["box"]
		var heights: Array[float] = [b.end.y]
		for h in WALL_PADS:
			if h > b.position.y + 2.0 and h < b.end.y - 6.0:
				heights.append(h)
		for top in heights:
			if top < 25.0 or top > 152.0:
				continue
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var half: float = absf((b.size * d).x + (b.size * d).z) / 2.0
				var centre: Vector3 = b.get_center() + d * (half + 0.16 + PAD / 2.0)
				centre.y = top
				var t := tile_of(centre)
				var line := t.x / 2 if d.x != 0.0 else t.y / 2
				if top < LANES_BELOW and line % 2 != 0:
					continue
				if _pad_fits(centre, d):
					options.append({"pos": centre, "dir": d, "over": tiles.get(t, "") == "street" and not extra.has(t)})   # (LOOPS streets do not count: the pads stay where they were)
	for n in PAD_HEIGHTS.size():
		var target: float = PAD_HEIGHTS[n]
		var best = null
		for o in options:
			if n < 2 and not o["over"]:
				continue
			var far := true
			for p in pads:
				if Vector2(p["pos"].x - o["pos"].x, p["pos"].z - o["pos"].z).length() < 26.0:
					far = false
			if far and (best == null or absf(o["pos"].y - target) < absf(best["pos"].y - target)):
				best = o
		if best != null:
			best["lift"] = n < 2
			pads.append(best)
	for p in pads:
		_pad(p)


## True if a pad centred at `centre` (its top), sticking out along `d`, clears every
## tower part: the pad, the bracket under it and 12 m of air above, with a margin.
func _pad_fits(centre: Vector3, d: Vector3) -> bool:
	var across := Vector3(absf(d.z), 0, absf(d.x))
	var inner := centre - d * PAD / 2.0
	var lo := inner + d * 0.01 - across * (PAD / 2.0 + 0.5) + Vector3(0, -2.0, 0)
	var hi := inner + d * (PAD + 0.6) + across * (PAD / 2.0 + 0.5) + Vector3(0, 12.0, 0)
	var room := AABB(Vector3(minf(lo.x, hi.x), lo.y, minf(lo.z, hi.z)), Vector3(absf(hi.x - lo.x), hi.y - lo.y, absf(hi.z - lo.z)))
	for part in isl.towers:
		if (part["box"] as AABB).intersects(room):
			return false
	return true


func _pad(p: Dictionary) -> void:
	var c: Vector3 = p["pos"]
	var d: Vector3 = p["dir"]
	var across := Vector3(absf(d.z), 0, absf(d.x))
	isl._box("metal", c - Vector3(0, 0.2, 0), Vector3(PAD, 0.4, PAD), 2.0, true, "pad_plate")
	_flat("metal", c.x - PAD / 2.0, c.x + PAD / 2.0, c.z - PAD / 2.0, c.z + PAD / 2.0, c.y - 0.4, false, 4.5, 2.0)
	# Bracket: two beams under the pad into the wall, and struts down the wall.
	for s in [-1.0, 1.0]:
		var beam: Vector3 = c + across * s * 3.0 + Vector3(0, -0.75, 0)
		_hung("metal", beam, across * 0.4 + d.abs() * PAD + Vector3(0, 0.7, 0))
		_hung("metal", c - d * (PAD / 2.0 - 0.25) + across * s * 3.0 + Vector3(0, -2.6, 0), Vector3(0.4, 3.0, 0.4) + d.abs() * 0.1)
		_hung("metal", c - d * (PAD / 2.0 - 1.4) + across * s * 3.0 + Vector3(0, -1.7, 0), across * 0.3 + d.abs() * 2.0 + Vector3(0, 0.3, 0))
	# Markings: painted edge on the three open sides, a ring of markers to land in,
	# small lights along the edge.
	var paint := c + Vector3(0, 0.012, 0)
	isl._box("stall_paint2", paint + d * (PAD / 2.0 - 0.35), across * (PAD - 0.6) + d.abs() * 0.14 + Vector3(0, 0.02, 0), 0.0)
	for s in [-1.0, 1.0]:
		isl._box("stall_paint2", paint + across * s * (PAD / 2.0 - 0.35), d.abs() * (PAD - 0.6) + across * 0.14 + Vector3(0, 0.02, 0), 0.0)
		for k in [-1.0, 0.0, 1.0]:
			isl._box("lamp", c + across * s * (PAD / 2.0 - 0.12) + d * k * (PAD / 2.0 - 0.12) + Vector3(0, 0.06, 0), Vector3(0.16, 0.12, 0.16), 0.0)
	for k in 8:
		var a := TAU * float(k) / 8.0
		isl._box("tube_white", c + Vector3(cos(a) * 2.6, 0.015, sin(a) * 2.6), Vector3(0.45, 0.03, 0.45), 0.0)   # pad markers: cold white (were cyan neon)
	isl._light(c + Vector3(0, 1.4, 0), Color(0.78, 0.84, 0.88), 0.6)
	if p["lift"]:
		_pad_lift(c, d, across)


## A lift from a pad down to the deck, at the foot of the same tower.
func _pad_lift(c: Vector3, d: Vector3, across: Vector3) -> void:
	var m: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), w.NEON[2]), w.face_uv(1, 1))
	var side := across * (PAD / 2.0 - 0.9)
	var up := c - d * (PAD / 2.0 - LIFT.z / 2.0 - 0.1) + side
	# Below, walk in from under the pad until the deck meets the tower.
	var low := Vector3(c.x, DECK, c.z) + side
	while _covered(low.x - d.x * 0.2, low.z - d.z * 0.2):
		low -= d * 0.1
	low += d * (LIFT.z / 2.0 + 0.05)
	if not _covered(low.x, low.z):
		return
	var size := across * LIFT.x + d.abs() * LIFT.z + Vector3(0, LIFT.y, 0)
	_booth(up + Vector3(0, LIFT.y / 2.0, 0), size, m, "E: Lift down to the Crown deck", low + d * 1.3 + Vector3(0, 0.1, 0), d)
	_booth(low + Vector3(0, LIFT.y / 2.0, 0), size, m, "E: Lift up to the landing pad (%d m)" % int(c.y), up + d * 1.3 + Vector3(0, 0.1, 0), d)
	taken.append(low)


# --- dressing -----------------------------------------------------------------------------------

## The feature plaza: a glowing landing square in the middle, a sign gate facing
## the Spire, and the street-stall kit (stalls.gd) round its edge.
func _plaza_dressing() -> void:
	var kit = isl.stalls
	for cell in PLAZAS:
		var c: Vector3 = isl._centre_of(cell) + Vector3(0, DECK, 0)
		# The landing square: a ring of markers inside two glowing outlines.
		for k in 8:
			var a := TAU * float(k) / 8.0
			isl._box("tube_white", c + Vector3(cos(a) * 3.0, 0.03, sin(a) * 3.0), Vector3(0.5, 0.06, 0.5), 0.0)
		for r in [4.6, 5.2]:
			for s in [-1.0, 1.0]:
				var key := "road_stripe1" if r < 5.0 else "road_stripe0"   # painted outlines; the markers stay lit
				isl._box(key, c + Vector3(s * r, 0.03, 0), Vector3(0.12, 0.06, 2.0 * r + 0.12), 0.0)
				isl._box(key, c + Vector3(0, 0.03, s * r), Vector3(2.0 * r - 0.12, 0.06, 0.12), 0.0)
		isl._light(c + Vector3(0, 1.6, 0), w.NEON[1], 0.9)
		for item in PLAZA_KIT:
			var at: Vector2 = item[1]
			var f: Vector2 = item[2]
			kit._face(c + Vector3(at.x, 0, at.y), Vector3(f.x, 0, f.y))
			match item[0]:
				"gate": kit._gate(6.0, false)
				"kiosk": kit._kiosk(1.6, 1.4, true)
				"vending": kit._vending(2.9, 0.72)
				"pillar": kit._pillar(-0.3)
				"bench": kit._bench(0, -0.3, 1.5)
				"plants":
					kit._plant(-0.6, -0.4)
					kit._plant(0.6, -0.4)
				"banner": kit._banner(1.0)
		kit._flush_lights(4)        # the kit queues a light per lit piece; keep the best spread of them


## A few things on the walkways of the raised streets: an info pillar, a vending
## machine or a bench and planter against the tower wall, off the carriageway.
func _walkway_dressing() -> void:
	var kit = isl.stalls
	var main := rng
	var kit_main: RandomNumberGenerator = kit.rng
	for t: Vector2i in tiles:
		rng = _own(t, 2) if extra.has(t) else main
		kit.rng = rng if extra.has(t) else kit_main     # (the kit's own numbers stay as they were, too)
		if tiles[t] != "street" or rng.randf() > 0.6:
			continue
		var c := _tile_rect(t).get_center()
		var along_x := t.x % 2 == 1
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var depth := _edge_offset(c, along_x, s) - ROAD - 0.2
		var item: String = ["pillar", "machine", "bench"][rng.randi() % 3]
		if depth < {"pillar": 0.7, "machine": 0.8, "bench": 1.0}[item]:
			continue
		var along := rng.randf_range(2.5, 4.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		var out := Vector3(0, 0, s) if along_x else Vector3(s, 0, 0)
		var origin := Vector3(c.x + along, DECK, c.y) + out * (ROAD + 0.2) if along_x else Vector3(c.x, DECK, c.y + along) + out * (ROAD + 0.2)
		var crowded := false
		for q in taken:
			if q.distance_to(origin) < 2.5:
				crowded = true
		if crowded:
			continue
		taken.append(origin)
		kit._face(origin, -out)
		match item:
			"pillar": kit._pillar(-0.35)
			"machine":
				rng.randi()                                  # (the old box's glow: drawn so nothing reshuffles)
				var mw: float = kit._machine(0, -0.36, 1.2)
				kit._solid(-mw / 2.0, mw / 2.0, -0.7, 0.0, 2.0)
			"bench":
				kit._bench(0, -0.45, 1.5)
				kit._plant(1.2, -0.4)
	rng = main
	kit.rng = kit_main
	kit.pending.clear()     # the walkways are lit by their lamps; the kit's light requests are not wanted here


# --- courier drop points ----------------------------------------------------------------------

## Drop boxes on some of the pads (air only) and on the deck (by car up a ramp,
## or on foot by lift), wired like the island's (`island._courier_points`).
func _drops() -> void:
	var green: Color = w.NEON[4]
	var m: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var places: Array = []
	var n := 0
	for p in pads:
		if p["lift"] or n >= PAD_DROPS:
			continue
		n += 1
		var c: Vector3 = p["pos"]
		var d: Vector3 = p["dir"]
		var across := Vector3(absf(d.z), 0, absf(d.x))
		places.append(["CROWN PAD %d" % n, c + d * (PAD / 2.0 - 0.9) - across * (PAD / 2.0 - 0.9) + Vector3(0, 0.6, 0), -d])
	var plaza: Vector3 = isl._centre_of(PLAZAS[0])
	places.append(["CROWN PLAZA", plaza + Vector3(-6.3, DECK + 0.6, 5.9), Vector3(1, 0, 0)])
	places.append(["CROWN DECK", Vector3(201.4, DECK + 0.6, 135.4), Vector3(-1, 0, 0)])
	for place in places:
		var pos: Vector3 = place[1]
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), m, true)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		isl._light(pos + (place[2] as Vector3) * 1.2 + Vector3(0, 0.4, 0), green, 0.6)
