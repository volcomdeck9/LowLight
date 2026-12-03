extends RefCounted
## Southshore's buildings and seafront (piece 3), drawn into southshore.gd's batches with flats_props.gd's static
## helpers. Blocks are the rectangles between the town's streets (`_blocks`, from southshore.gd's street lines); each
## frontage is cut into plots (widths from an RNG seeded from the block's corner), and each plot gets a building by
## the block's use:
##   seafront   hotels (6-9 storeys, the "Hotel" and "Deco stone" faces, an entrance canopy, a blade sign, a
##              lightbox on the roof) and amusement arcades (two storeys, a lightbox band over a lit glass front)
##              facing the promenade; their backs onto the middle street
##   town       tenements (3-6 storeys: tenement, brick, patchwork faces) and small two-storey shops
##   poor       the edge under and beside the south arterial: low patchwork blocks, sheds of corrugated sheet, yards
##   harbour    the fish market and net sheds east of the harbour road
##   cottage    the west headland and strip: small rendered houses with pitched roofs
## Ground floors are shopfront bays from groundfloor.gd's atlas ("gf_fronts", when it is built) with piers, a fascia
## and a sign strip on the lit ones (groundfloor.gd itself dresses only the island). On the beach: a row of beach
## huts, lifeguard towers, timber groynes; in the harbour three finger piers on piles and the lighthouse on its mole.
## Every structure takes its details from an RNG seeded from its position (`_own`) and the layout draws its numbers
## whether a plot is built or not, so a plot left out (a new column, a lamp) moves nothing else. `_ok` keeps every
## footprint off streets and kerbs, inside the coast, clear of highway columns, lamp posts and decks lower than it.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Hd := preload("res://scripts/textures_hd.gd")
const Tex := preload("res://scripts/textures.gd")

const FAR := 0
const MID := 1
const NEAR := 2
const STOREY := 3.1
const GROUND := 4.2
const PIERS := [800.0, 836.0, 872.0]          # z of the harbour's finger piers
const PIER_END := 930.0                       # how far east they run (the quay is at x ~877)
const LIGHTHOUSE := Vector3(902.0, 0.0, 738.0)
const MOLE := [Vector2(866.0, 748.0), Vector2(902.0, 738.0)]
const HOTEL_FACES := ["facade13", "facade10", "facade13", "facade17"]
const TOWN_FACES := ["facade14", "facade15", "facade16", "facade18", "facade16"]
const POOR_FACES := ["facade18", "facade12", "facade15"]
const FRONTS := [0, 1, 3, 4, 5, 0, 3, 7, 8, 9, 1, 6]
const LIT_FRONTS := [0, 1, 2, 3, 4, 5, 6, 9]
const FRONT_W := 170
const FRONT_H := 128
const WARM := [Color(1.0, 0.62, 0.32), Color(0.85, 0.92, 1.0), Color(1.0, 0.72, 0.42)]
const TEAL := Color(0.45, 0.85, 0.8)

var d
var w
var pylons: Array = []
var built := {}
var lights := 0
var people: Array = []       # records for south_crowd.gd (records only): {"kind", "pos", "face", ...}


func build(district) -> void:
	d = district
	w = d.w
	if w.roads != null and w.roads.has_method("pylon_spots"):
		pylons = w.roads.pylon_spots()
	_materials()
	for b in _blocks():
		_block(b[0], b[1])
	_beach()
	_benches()
	_harbour()
	_quay()
	_lighthouse()


func _materials() -> void:
	for v in 4:
		var key := "ss_sign%d" % v
		d.island._def(key, Hd.cached("lightbox", [v + 20]) if Hd.size() > 0 else Tex.noise(d.rng, Color(0.4, 0.6, 0.6), 0.1))
	for v in 2:
		var key := "ss_blade%d" % v
		d.island._def(key, Hd.cached("blade", [v + 20]) if Hd.size() > 0 else Tex.noise(d.rng, Color(0.6, 0.5, 0.4), 0.1))
	d.island._def("ss_hut0", d.island.defs["ss_boards"]["tex"], 0.0, Color(0.85, 1.05, 1.05))
	d.island._def("ss_hut1", d.island.defs["ss_boards"]["tex"], 0.0, Color(1.15, 0.95, 0.9))
	d.island._def("ss_hut2", d.island.defs["ss_boards"]["tex"], 0.0, Color(1.1, 1.08, 0.88))
	d.island._def("ss_lens", Tex.noise(d.rng, Color(1.0, 0.92, 0.7), 0.0), 1.0)
	d.island._def("ss_lit", Tex.noise(d.rng, Color(0.95, 0.75, 0.5), 0.0), 0.8)


## The ground's height at p: kerb strip or lot.
func _gy(p: Vector2) -> float:
	return d.Y_KERB if d.field(p) < d.KERB else d.Y_LOT


func _note(use: String) -> void:
	built[use] = built.get(use, 0) + 1


func _light(pos: Vector3, col: Color, strength := 1.0) -> void:
	d.light_at(pos, col, strength)
	lights += 1


static func _own(p: Vector2, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(roundi(p.x * 4.0), roundi(p.y * 4.0), salt)) ^ 0x50a7
	return r


## True if a footprint (grown by `pad`) is clear for a structure `top` metres tall.
func _ok(rect: Rect2, top: float, pad := 0.0) -> bool:
	var why := _why(rect, top, pad)
	if why != "" and OS.get_environment("LOWLIGHT_SOUTH_STATS") == "2":
		print("  skip %s: %s" % [str(rect), why])
	return why == ""


func _why(rect: Rect2, top: float, pad := 0.0) -> String:
	var r := rect.grow(pad)
	var nx := maxi(1, ceili(r.size.x / 4.0))
	var nz := maxi(1, ceili(r.size.y / 4.0))
	for i in nx + 1:
		for j in nz + 1:
			var p := r.position + Vector2(r.size.x * float(i) / float(nx), r.size.y * float(j) / float(nz))
			if d.field(p) < d.KERB + 1.0:
				return "street"
			if (d.edge(p) > -5.0 and not d.inland_edge(p)) or d.edge(p) > 0.0:
				return "coast"
			if w.roads != null:
				var deck: float = w.roads.deck_height(Vector3(p.x, 0.0, p.y), 1.5)
				if not is_nan(deck) and deck < top + 2.0:
					return "deck"
	for s in pylons:
		var c: Vector2 = s[0]
		var q := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
		if q.distance_to(c) < float(s[1]) + 2.0:
			return "column"
	for l: Vector2 in d.lamps:
		if r.grow(0.6).has_point(l):
			return "lamp"
	return ""


# --- blocks -----------------------------------------------------------------------------------

## [Rect2, use] for every block between the streets.
func _blocks() -> Array:
	var k: float = d.KERB + 2.0
	var xs: Array = [d.WEST_X] + d.CROSS_X + [d.EAST_X]
	var out: Array = []
	for i in xs.size() - 1:
		var x0: float = xs[i] + k
		var x1: float = xs[i + 1] - k
		var poor: bool = xs[i] >= 600.0 and xs[i] < 765.0
		var harbour: bool = xs[i] >= 765.0
		if poor:
			out.append([Rect2(x0, d.PROM + k, x1 - x0, d.BACK_ROAD - d.PROM - 2.0 * k), "poor"])
			continue
		if harbour:
			out.append([Rect2(x0, d.PROM + k + 10.0, x1 - x0, d.BACK_ROAD - d.PROM - 2.0 * k - 10.0), "harbour"])
			continue
		var top: float = d.PROM + (40.0 if i == 0 else 0.0)
		out.append([Rect2(x0, top + k, x1 - x0, d.MIDDLE - top - 2.0 * k), "seafront"])
		out.append([Rect2(x0, d.MIDDLE + k, x1 - x0, d.BACK_ROAD - d.MIDDLE - 2.0 * k), "town"])
	# The west strip (between the west road and the coast) and the headland round the spur's street.
	out.append([Rect2(-246.0, 712.0, d.WEST_X - k + 246.0, 140.0), "cottage"])
	out.append([Rect2(-238.0, 590.0, 36.0, 100.0), "cottage"])
	out.append([Rect2(-178.0, 600.0, 38.0, 90.0), "cottage"])
	# South of the back road, west of the Downs: the coast verge.
	out.append([Rect2(-150.0, d.BACK_ROAD + k, 260.0, 14.0), "cottage"])
	return out


func _block(r: Rect2, use: String) -> void:
	if r.size.x < 8.0 or r.size.y < 8.0:
		return
	var rng := _own(r.position, 1)
	match use:
		"seafront":
			_row(r, rng, -1, use)
		"town":
			_row(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5 - 1.0)), rng, -1, "town")
			_row(Rect2(r.position + Vector2(0.0, r.size.y * 0.5 + 1.0), Vector2(r.size.x, r.size.y * 0.5 - 1.0)), rng, 1, "town")
		"poor":
			_poor(r, rng)
		"harbour":
			_harbour_block(r, rng)
		"cottage":
			_cottages(r, rng)


## A row of plots along a block's north (side -1) or south (side 1) frontage, each as deep as `r`.
func _row(r: Rect2, rng: RandomNumberGenerator, side: int, use: String) -> void:
	r = r.grow_individual(-5.0, 0.0, -5.0, 0.0)      # the corners: the junctions' kerbs are rounded (FILLET)
	var x := r.position.x
	while x < r.end.x - 8.0:
		var wide := rng.randf_range(16.0, 30.0) if use == "seafront" else rng.randf_range(12.0, 22.0)
		var gap := rng.randf_range(0.0, 3.0)
		var kind := rng.randf()
		var tall := rng.randf()
		var x1 := minf(x + wide, r.end.x)
		var plot := Rect2(x, r.position.y, x1 - x, r.size.y)
		var p_rng := _own(plot.position, 2)
		if use == "seafront":
			if kind < 0.42:
				_arcade(plot, side, p_rng)
			else:
				_hotel(plot, side, p_rng, tall)
		else:
			if kind < 0.3:
				_shop(plot, side, p_rng)
			else:
				_tenement(plot, side, p_rng, tall, TOWN_FACES)
		x = x1 + gap


# --- buildings ----------------------------------------------------------------------------------

func _hotel(plot: Rect2, side: int, rng: RandomNumberGenerator, tall: float) -> void:
	var lot := plot.grow_individual(-0.5, -1.0, -0.5, -1.0)
	var depth := minf(lot.size.y, rng.randf_range(20.0, 30.0))
	var r := Rect2(lot.position.x, lot.position.y if side < 0 else lot.end.y - depth, lot.size.x, depth)
	var h := GROUND + STOREY * float(roundi(lerpf(5.0, 8.0, tall)))
	if not _ok(r, h):
		return
	var key: String = HOTEL_FACES[rng.randi() % HOTEL_FACES.size()]
	var c := r.get_center()
	Props.box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(r.size.x, h, r.size.y), 0.0, FAR, true, 5.0, "roof", 3.0)
	_roof(r, h, rng)
	_fronts(r, side, rng, true)
	var n := Vector2(0.0, float(side))
	var face := c + n * r.size.y / 2.0
	# Entrance canopy on two posts.
	var cw := minf(8.0, r.size.x * 0.4)
	Props.box(d, "metal", Vector3(face.x, GROUND - 0.3, face.y + n.y * 2.0), Vector3(cw, 0.25, 4.0), 0.0, MID)
	Props.box(d, "ss_lit", Vector3(face.x, GROUND - 0.45, face.y + n.y * 2.0), Vector3(cw - 0.6, 0.04, 3.4), 0.0, NEAR, false, 0.0)
	for s: float in [-1.0, 1.0]:
		Props.post(d, "metal", Vector3(face.x + s * (cw / 2.0 - 0.3), 0.12, face.y + n.y * 3.7), 0.08, GROUND - 0.4, 6, NEAR)
	_light(Vector3(face.x, GROUND - 1.0, face.y + n.y * 2.4), WARM[0], 0.8)
	for s: float in [-1.0, 1.0]:
		var sp := Vector2(face.x + s * (cw / 2.0 + 1.2), face.y + n.y * 1.3)
		people.append({"kind": "stand", "pos": Vector3(sp.x, _gy(sp), sp.y), "face": Vector3(n.x, 0.0, n.y), "clips": ["smoke", "phone", "idle_chill"]})
	# A blade sign up the corner and a lightbox on the roof edge facing the sea.
	var bx := r.position.x + 0.4 if rng.randf() < 0.5 else r.end.x - 0.4
	var blade := "ss_blade%d" % (rng.randi() % 2)
	var bh := minf(h - GROUND - 2.0, rng.randf_range(7.0, 12.0))
	Props.box(d, blade, Vector3(bx, GROUND + 1.5 + bh / 2.0, face.y + n.y * 1.0), Vector3(0.35, bh, 1.6), 0.0, MID, false, 0.0)
	if side < 0:
		var sw := minf(r.size.x * 0.7, 14.0)
		var sign := "ss_sign%d" % (rng.randi() % 4)
		Props.box(d, "metal", Vector3(c.x, h + 0.3, face.y + 0.6), Vector3(sw, 0.6, 0.4), 0.0, MID)
		Props.box(d, sign, Vector3(c.x, h + 1.9, face.y + 0.6), Vector3(sw, 2.6, 0.3), 0.0, MID, false, 0.0)
		for s: float in [-1.0, 1.0]:
			Props.beam(d, "metal", Vector3(c.x + s * sw * 0.4, h, face.y + 1.0), Vector3(c.x + s * sw * 0.4, h + 3.2, face.y + 0.8), 0.12, MID)
		_light(Vector3(c.x, h + 2.0, face.y - 2.0), TEAL if rng.randf() < 0.5 else WARM[1], 0.6)
		# Balconies on the sea face, every other storey.
		var st := 1
		while GROUND + STOREY * st < h - 2.0:
			if st % 2 == 1:
				var y := GROUND + STOREY * st
				Props.box(d, "concrete", Vector3(c.x, y + 0.1, face.y - 0.7), Vector3(r.size.x - 2.0, 0.2, 1.4), 0.0, MID)
				Props.box(d, "ss_rail", Vector3(c.x, y + 0.65, face.y - 1.35), Vector3(r.size.x - 2.0, 0.9, 0.08), 0.0, NEAR)
			st += 1
	_note("hotel")


func _arcade(plot: Rect2, side: int, rng: RandomNumberGenerator) -> void:
	var lot := plot.grow_individual(-0.5, -1.0, -0.5, -1.0)
	var depth := minf(lot.size.y, rng.randf_range(16.0, 24.0))
	var r := Rect2(lot.position.x, lot.position.y if side < 0 else lot.end.y - depth, lot.size.x, depth)
	var h := rng.randf_range(7.0, 9.5)
	if not _ok(r, h):
		return
	var c := r.get_center()
	var n := Vector2(0.0, float(side))
	var face := c + n * r.size.y / 2.0
	var key: String = POOR_FACES[rng.randi() % POOR_FACES.size()]
	Props.box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(r.size.x, h, r.size.y), 0.0, FAR, true, 5.0, "roof", 3.0)
	_roof(r, h, rng, true)
	# The front: glass with the machines' glow behind, a lightbox band over it, a deep canopy.
	Props.panel(d, "ss_glass", Vector3(face.x, 2.0, face.y + n.y * 0.05), Vector3(n.x, 0.0, n.y), r.size.x - 1.4, 3.6, NEAR)
	var glow := 2 + rng.randi() % 3
	for k in glow:
		var gx := r.position.x + (float(k) + 0.5) * r.size.x / float(glow)
		Props.box(d, "ss_lit", Vector3(gx, 1.2, face.y - n.y * 0.8), Vector3(1.0, 1.6, 0.6), 0.0, NEAR, false, 0.0)
	var sign := "ss_sign%d" % (rng.randi() % 4)
	Props.box(d, sign, Vector3(face.x, 5.2, face.y + n.y * 0.25), Vector3(r.size.x - 0.8, 2.2, 0.3), 0.0, MID, false, 0.0)
	Props.box(d, "metal", Vector3(face.x, 4.05, face.y + n.y * 1.6), Vector3(r.size.x - 0.4, 0.2, 3.2), 0.0, MID)
	_light(Vector3(face.x, 3.0, face.y + n.y * 3.0), TEAL if rng.randf() < 0.4 else WARM[1], 0.9)
	_note("arcade")


func _tenement(plot: Rect2, side: int, rng: RandomNumberGenerator, tall: float, faces: Array) -> void:
	var lot := plot.grow_individual(-0.4, -0.6, -0.4, -0.6)
	var depth := minf(lot.size.y, rng.randf_range(12.0, 18.0))
	var r := Rect2(lot.position.x, lot.position.y if side < 0 else lot.end.y - depth, lot.size.x, depth)
	var h := GROUND + STOREY * float(roundi(lerpf(2.0, 5.0, tall)))
	if not _ok(r, h):
		return
	var key: String = faces[rng.randi() % faces.size()]
	var c := r.get_center()
	Props.box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(r.size.x, h, r.size.y), 0.0, FAR, true, 5.0, "roof", 3.0)
	_roof(r, h, rng)
	_fronts(r, side, rng, false)
	# AC units and a fire escape on the street face, now and then laundry on the escape.
	var face_z := c.y + float(side) * r.size.y / 2.0
	var st := 1
	while GROUND + STOREY * st < h - 1.5:
		var y := GROUND + STOREY * st
		if rng.randf() < 0.5:
			var ax := rng.randf_range(r.position.x + 1.0, r.end.x - 1.0)
			Props.box(d, "metal", Vector3(ax, y + 1.2, face_z + float(side) * 0.35), Vector3(0.9, 0.6, 0.6), 0.0, NEAR)
		st += 1
	if r.size.x > 14.0 and rng.randf() < 0.6:
		var ex := r.position.x + 3.0
		var top_y := h - 2.0
		Props.box(d, "rust", Vector3(ex, top_y / 2.0 + 2.0, face_z + float(side) * 0.7), Vector3(2.6, top_y - 4.0, 0.08), 0.0, MID)
		var y2 := GROUND
		while y2 < top_y:
			Props.box(d, "rust", Vector3(ex, y2, face_z + float(side) * 0.75), Vector3(2.8, 0.08, 1.4), 0.0, NEAR)
			y2 += STOREY
	_note("tenement")


func _shop(plot: Rect2, side: int, rng: RandomNumberGenerator) -> void:
	var lot := plot.grow_individual(-0.4, -0.6, -0.4, -0.6)
	var depth := minf(lot.size.y, rng.randf_range(10.0, 15.0))
	var r := Rect2(lot.position.x, lot.position.y if side < 0 else lot.end.y - depth, lot.size.x, depth)
	var h := GROUND + STOREY * float(rng.randi_range(1, 2))
	if not _ok(r, h):
		return
	var key: String = TOWN_FACES[rng.randi() % TOWN_FACES.size()]
	var c := r.get_center()
	Props.box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(r.size.x, h, r.size.y), 0.0, FAR, true, 5.0, "roof", 3.0)
	_roof(r, h, rng, true)
	_fronts(r, side, rng, true)
	_note("shop")


## The poor edge: under and beside the arterial's descent. Low patchwork blocks along the streets, sheds of corrugated
## sheet in the yards behind, braziers; nothing goes up under the deck (`_ok` keeps decks overhead clear).
func _poor(r: Rect2, rng: RandomNumberGenerator) -> void:
	for side in [-1, 1]:
		var x := r.position.x
		var row := Rect2(r.position.x, r.position.y if side < 0 else r.end.y - 14.0, r.size.x, 14.0)
		while x < r.end.x - 8.0:
			var wide := rng.randf_range(9.0, 16.0)
			var tall := rng.randf()
			var x1 := minf(x + wide, r.end.x)
			var plot := Rect2(x, row.position.y, x1 - x, row.size.y)
			_tenement(plot, side, _own(plot.position, 3), tall * 0.5, POOR_FACES)
			x = x1 + rng.randf_range(0.5, 2.0)
	# Sheds and yards between the rows.
	var y := r.position.y + 18.0
	while y < r.end.y - 22.0:
		var x := r.position.x + rng.randf_range(0.0, 6.0)
		while x < r.end.x - 8.0:
			var s := Vector2(rng.randf_range(6.0, 11.0), rng.randf_range(5.0, 9.0))
			var foot := Rect2(x, y, s.x, s.y)
			var h := rng.randf_range(2.8, 4.2)
			if _ok(foot, h):
				var c := foot.get_center()
				Props.box(d, "ss_corrugated", Vector3(c.x, h / 2.0, c.y), Vector3(s.x, h, s.y), rng.randf_range(-0.08, 0.08), MID, true, 4.0, "rust")
				_note("shed")
				if rng.randf() < 0.3:
					var bp := c + Vector2(s.x / 2.0 + 1.6, 0.0)
					if _ok(Rect2(bp - Vector2(0.5, 0.5), Vector2(1.0, 1.0)), 1.0):
						Props.cyl(d, "rust", Vector3(bp.x, Plan.SUMP, bp.y), 0.35, 0.8, 8, NEAR, 0.0, 0.8)
						Props.box(d, "ss_lit", Vector3(bp.x, 0.82, bp.y), Vector3(0.5, 0.05, 0.5), 0.0, NEAR, false, 0.0)
						_light(Vector3(bp.x, 1.4, bp.y), Color(1.0, 0.45, 0.15), 0.4)
						people.append({"kind": "brazier", "pos": Vector3(bp.x, _gy(bp), bp.y)})
			x += s.x + rng.randf_range(3.0, 7.0)
		y += rng.randf_range(10.0, 14.0)


func _harbour_block(r: Rect2, rng: RandomNumberGenerator) -> void:
	# The fish market: a long open-sided shed on columns with a lit lightbox at its end, then net sheds.
	var m := Rect2(r.position.x + 2.0, r.position.y + 4.0, r.size.x - 4.0, minf(36.0, r.size.y * 0.45))
	if _ok(m, 8.0):
		var c := m.get_center()
		Props.box(d, "ss_corrugated", Vector3(c.x, 7.0, c.y), Vector3(m.size.x + 1.0, 0.4, m.size.y + 1.0), 0.0, FAR, false, 4.0, "rust")
		var cols := maxi(2, roundi(m.size.y / 6.0))
		for k in cols + 1:
			var z := m.position.y + m.size.y * float(k) / float(cols)
			for x in [m.position.x, m.end.x]:
				Props.post(d, "metal", Vector3(x, 0.04, z), 0.2, 6.8, 6, MID)
		for k in 4:
			var z := m.position.y + m.size.y * (float(k) + 0.5) / 4.0
			Props.box(d, "ss_timber", Vector3(c.x, 0.5, z), Vector3(m.size.x * 0.6, 1.0, 1.6), 0.0, NEAR, true)
			for s: float in [-1.0, 1.0]:
				var tp := Vector2(c.x + s * (m.size.x * 0.3 + 0.75), z)
				people.append({"kind": "stand", "pos": Vector3(tp.x, _gy(tp), tp.y), "face": Vector3(-s, 0.0, 0.0), "clips": ["idle_look", "idle_chill", "phone"]})
			Props.box(d, "ss_lit", Vector3(c.x, 6.7, z), Vector3(1.2, 0.08, 0.4), 0.0, NEAR, false, 0.0)
			_light(Vector3(c.x, 6.0, z), Color(0.85, 0.92, 1.0), 0.6)
		Props.box(d, "ss_sign%d" % (rng.randi() % 4), Vector3(c.x, 8.6, m.position.y), Vector3(m.size.x * 0.6, 2.4, 0.3), 0.0, MID, false, 0.0)
		_note("fish market")
	var y := m.end.y + 8.0
	while y < r.end.y - 8.0:
		var s := Vector2(rng.randf_range(10.0, r.size.x - 8.0), rng.randf_range(8.0, 12.0))
		var foot := Rect2(r.position.x + 2.0, y, s.x, s.y)
		var h := rng.randf_range(4.0, 6.0)
		if _ok(foot, h + 2.0):
			var c := foot.get_center()
			Props.box(d, "ss_boards", Vector3(c.x, h / 2.0, c.y), Vector3(s.x, h, s.y), 0.0, MID, true, 4.0)
			_pitched(foot, h, rng.randf_range(1.6, 2.4), "ss_corrugated", true)
			Props.panel(d, "fl_shutter" if d.island.defs.has("fl_shutter") else "metal", Vector3(foot.end.x + 0.05, 1.8, c.y), Vector3(1, 0, 0), 3.0, 3.4, NEAR)
			_note("net shed")
		y += s.y + rng.randf_range(4.0, 8.0)


func _cottages(r: Rect2, rng: RandomNumberGenerator) -> void:
	var p := r.position + Vector2(rng.randf_range(0.0, 4.0), rng.randf_range(0.0, 4.0))
	while p.y < r.end.y - 6.0:
		p.x = r.position.x + rng.randf_range(0.0, 4.0)
		while p.x < r.end.x - 6.0:
			var s := Vector2(rng.randf_range(6.0, 10.0), rng.randf_range(6.0, 9.0))
			var foot := Rect2(p, s)
			var h := rng.randf_range(3.0, 5.6)
			var c_rng := _own(foot.position, 4)
			if foot.end.x <= r.end.x and foot.end.y <= r.end.y and _ok(foot, h + 3.0):
				var c := foot.get_center()
				var key := "ss_render" if c_rng.randf() < 0.6 else "ss_boards"
				Props.box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(s.x, h, s.y), 0.0, MID, true, 4.0)
				_pitched(foot, h, c_rng.randf_range(1.8, 2.8), "rust" if c_rng.randf() < 0.4 else "roof", s.x > s.y)
				# A lit window and a door on the long side.
				var lit := c_rng.randf() < 0.45
				Props.panel(d, "ss_lit" if lit else "ss_glass", Vector3(c.x - s.x * 0.2, 1.6, foot.position.y - 0.04), Vector3(0, 0, -1), 1.2, 1.0, NEAR)
				Props.panel(d, "ss_timber", Vector3(c.x + s.x * 0.2, 1.05, foot.position.y - 0.04), Vector3(0, 0, -1), 0.9, 2.1, NEAR)
				if lit:
					_light(Vector3(c.x - s.x * 0.2, 1.8, foot.position.y - 1.6), WARM[2], 0.35)
				_note("cottage")
			p.x += s.x + rng.randf_range(3.0, 8.0)
		p.y += rng.randf_range(10.0, 15.0)


## A gabled roof over `r` from eave height h, ridge `rise` higher, ridge along x when `along_x`.
func _pitched(r: Rect2, h: float, rise: float, key: String, along_x: bool) -> void:
	var o := 0.4
	var a := Vector3(r.position.x - o, h, r.position.y - o)
	var b := Vector3(r.end.x + o, h, r.position.y - o)
	var c := Vector3(r.end.x + o, h, r.end.y + o)
	var e := Vector3(r.position.x - o, h, r.end.y + o)
	var mid := r.get_center()
	if along_x:
		var r0 := Vector3(r.position.x - o, h + rise, mid.y)
		var r1 := Vector3(r.end.x + o, h + rise, mid.y)
		Props.sheet(d, key, a, b, r1, r0, MID, true, 3.0)
		Props.sheet(d, key, e, c, r1, r0, MID, true, 3.0)
		Props.sheet(d, "concrete", Vector3(a.x + o, h, a.z + o), r0 + Vector3(o, 0, 0), r0 + Vector3(o, 0, 0), Vector3(e.x + o, h, e.z - o), MID, true)
		Props.sheet(d, "concrete", Vector3(b.x - o, h, b.z + o), r1 - Vector3(o, 0, 0), r1 - Vector3(o, 0, 0), Vector3(c.x - o, h, c.z - o), MID, true)
	else:
		var r0 := Vector3(mid.x, h + rise, r.position.y - o)
		var r1 := Vector3(mid.x, h + rise, r.end.y + o)
		Props.sheet(d, key, a, e, r1, r0, MID, true, 3.0)
		Props.sheet(d, key, b, c, r1, r0, MID, true, 3.0)
		Props.sheet(d, "concrete", Vector3(a.x + o, h, a.z + o), r0 + Vector3(0, 0, o), r0 + Vector3(0, 0, o), Vector3(b.x - o, h, b.z + o), MID, true)
		Props.sheet(d, "concrete", Vector3(e.x + o, h, e.z - o), r1 - Vector3(0, 0, o), r1 - Vector3(0, 0, o), Vector3(c.x - o, h, c.z - o), MID, true)


## Parapet with coping, a plant unit or two, a tank on legs now and then.
func _roof(r: Rect2, y: float, rng: RandomNumberGenerator, low := false) -> void:
	var c := r.get_center()
	for e in [-1.0, 1.0]:
		Props.box(d, "concrete", Vector3(c.x + e * (r.size.x / 2.0 - 0.12), y + 0.4, c.y), Vector3(0.24, 0.8, r.size.y), 0.0, MID, false, 2.0)
		Props.box(d, "concrete", Vector3(c.x, y + 0.4, c.y + e * (r.size.y / 2.0 - 0.12)), Vector3(r.size.x - 0.48, 0.8, 0.24), 0.0, MID, false, 2.0)
		Props.box(d, "rf_coping", Vector3(c.x + e * (r.size.x / 2.0 - 0.1), y + 0.84, c.y), Vector3(0.4, 0.08, r.size.y + 0.08), 0.0, MID, false, 2.0)
		Props.box(d, "rf_coping", Vector3(c.x, y + 0.84, c.y + e * (r.size.y / 2.0 - 0.1)), Vector3(r.size.x - 0.6, 0.08, 0.4), 0.0, MID, false, 2.0)
	var s := Vector3(rng.randf_range(1.5, 3.5), rng.randf_range(1.0, 2.0), rng.randf_range(1.5, 3.0))
	var p := Vector2(rng.randf_range(r.position.x + s.x, r.end.x - s.x), rng.randf_range(r.position.y + s.z, r.end.y - s.z))
	Props.box(d, "metal", Vector3(p.x, y + s.y / 2.0, p.y), s, 0.0, MID)
	var tank := rng.randf() < 0.5 and not low
	var q := Vector2(r.end.x - 2.2, r.end.y - 2.2) if p.x < c.x else Vector2(r.position.x + 2.2, r.position.y + 2.2)
	if tank and r.size.x > 8.0 and r.size.y > 8.0:
		for k in 4:
			var lp := q + Vector2(0.8 if k % 2 == 0 else -0.8, 0.8 if k < 2 else -0.8)
			Props.post(d, "rust", Vector3(lp.x, y, lp.y), 0.06, 1.6, 4, NEAR)
		Props.cyl(d, "rust", Vector3(q.x, y + 1.6, q.y), 1.1, 1.8, 10, MID, 0.0, 1.8, "rust", 0.3)


## Shopfront bays along the street face of r (side -1 north, 1 south): groundfloor.gd's fronts atlas when it exists.
func _fronts(r: Rect2, side: int, rng: RandomNumberGenerator, wide: bool) -> void:
	var key: String = "gf_fronts" if d.island.defs.has("gf_fronts") else "ss_glass"
	var n := Vector2(0.0, float(side))
	var z := r.get_center().y + n.y * (r.size.y / 2.0 + 0.06)
	var bay := 5.0 if wide else 3.6
	var nb := maxi(1, roundi(r.size.x / bay))
	var bw := r.size.x / float(nb)
	var y1 := GROUND - 0.6
	var lit_any := false
	for k in nb:
		var h := absi(hash(Vector3i(roundi(r.position.x * 10.0), roundi(z * 10.0), k)))
		var cell: int = FRONTS[h % FRONTS.size()]
		var u0 := float(1 + (cell % 3) * FRONT_W + 1) / 512.0
		var u1 := float(1 + (cell % 3) * FRONT_W + FRONT_W - 1) / 512.0
		var v0 := float((cell / 3) * FRONT_H + 1) / 512.0
		var v1 := float((cell / 3) * FRONT_H + FRONT_H - 1) / 512.0
		var ax := r.position.x + bw * k + 0.15
		var bx := r.position.x + bw * (k + 1) - 0.15
		var st: SurfaceTool = d.batch(key, Vector3(ax, 0.0, z), MID)
		var q := [Vector3(ax, 0.0, z), Vector3(bx, 0.0, z), Vector3(bx, y1, z), Vector3(ax, y1, z)]
		var uv := [Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)]
		if side > 0:      # seen from the south: the picture runs the other way along x
			uv = [Vector2(u1, v1), Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0)]
		d.quad(st, q, uv, Vector3(0.0, 0.0, n.y))
		d._count(MID, 2)
		Props.box(d, "metal", Vector3(r.position.x + bw * k, y1 / 2.0, z + n.y * 0.1), Vector3(0.26, y1, 0.24), 0.0, NEAR)
		var fp := Vector2((ax + bx) / 2.0, z + n.y * 0.95)
		people.append({"kind": "front", "pos": Vector3(fp.x, _gy(fp), fp.y), "face": Vector3(0.0, 0.0, n.y), "lit": cell in LIT_FRONTS})
		if cell in LIT_FRONTS:
			lit_any = true
			if h % 3 == 0:
				Props.box(d, "ss_sign%d" % ((h / 5) % 4), Vector3((ax + bx) / 2.0, y1 + 0.55, z + n.y * 0.3), Vector3(bw * 0.8, 0.5, 0.12), 0.0, NEAR, false, 0.0)
		if h % 5 == 0:
			Props.box(d, "rust" if h % 2 == 0 else "metal", Vector3((ax + bx) / 2.0, y1 + 0.1, z + n.y * 0.75), Vector3(bw - 0.3, 0.08, 1.3), 0.0, NEAR)
	Props.box(d, "metal", Vector3(r.get_center().x, y1 + 0.3, z + n.y * 0.16), Vector3(r.size.x, 0.6, 0.3), 0.0, MID)
	if lit_any:
		_light(Vector3(r.get_center().x, 2.2, z + n.y * 2.6), WARM[rng.randi() % WARM.size()], 0.55)


# --- the beach ---------------------------------------------------------------------------------

## Beach huts in a row behind the boardwalk's west half, lifeguard towers, timber groynes into the sea.
func _beach() -> void:
	var walk: float = d.PROM - d.KERB - d.WALK
	var x: float = d.BEACH_X.x + 20.0
	var i := 0
	while x < 300.0:
		var r := _own(Vector2(x, walk), 5)
		var foot := Rect2(x, walk - 4.2, 3.0, 3.0)
		if d.beach(foot.get_center()) and d.edge(foot.get_center()) < -8.0:
			var c := foot.get_center()
			var key := "ss_hut%d" % (i % 3)
			Props.box(d, key, Vector3(c.x, 1.25, c.y), Vector3(3.0, 2.5, 3.0), 0.0, MID, true, 3.0)
			_pitched(foot, 2.5, 0.9, "ss_timber", false)
			Props.panel(d, "ss_timber", Vector3(c.x, 1.1, foot.end.y + 0.04), Vector3(0, 0, 1), 1.0, 2.0, NEAR)
			_note("beach hut")
		i += 1
		x += 4.0 if i % 5 != 0 else r.randf_range(26.0, 48.0)      # in rows of five, open sand between
	for gx in [-60.0, 160.0, 380.0, 600.0]:
		var foot := Vector2(gx, walk - 16.0)
		if d.beach(foot) and d.edge(foot) < -3.0:
			for k in 4:
				Props.post(d, "ss_timber", Vector3(foot.x + (k % 2) * 2.0 - 1.0, 0.0, foot.y + (k / 2) * 2.0 - 1.0), 0.09, 3.2, 4, NEAR)
			Props.box(d, "ss_timber", Vector3(foot.x, 3.3, foot.y), Vector3(2.6, 0.15, 2.6), 0.0, NEAR, true)
			Props.box(d, "ss_boards", Vector3(foot.x, 4.3, foot.y), Vector3(2.2, 1.8, 2.2), 0.0, MID, false, 2.0)
			Props.box(d, "ss_paint_red", Vector3(foot.x, 5.35, foot.y), Vector3(2.6, 0.2, 2.6), 0.0, MID)
			_note("lifeguard tower")
	var gx2: float = d.BEACH_X.x + 70.0
	while gx2 < d.BEACH_X.y - 30.0:
		var top: float = walk - 2.0
		var z := top
		while d.edge(Vector2(gx2, z)) < d.APRON - 2.0 and z > Plan.SS_SHORE - d.APRON:
			Props.post(d, "ss_timber", Vector3(gx2, -1.4, z), 0.16, 2.5, 6, NEAR)
			z -= 1.6
		_note("groyne")
		gx2 += 140.0


# --- the harbour ---------------------------------------------------------------------------------

func _harbour() -> void:
	var quay: float = Plan.SS_LAND[18].x - 1.0
	for pz: float in PIERS:
		var deck_y := 1.0
		var c := Vector3((quay + PIER_END) / 2.0, deck_y, pz)
		var length := PIER_END - quay
		Props.box(d, "ss_planks", c, Vector3(length, 0.3, 4.0), 0.0, MID, true, 4.0)
		var x := quay + 3.0
		while x < PIER_END:
			for s: float in [-1.0, 1.0]:
				Props.post(d, "ss_timber", Vector3(x, -2.5, pz + s * 1.8), 0.16, 3.6, 6, MID)
			x += 4.5
		for s: float in [-1.0, 1.0]:
			var bx := quay + 8.0
			while bx < PIER_END - 2.0:
				Props.post(d, "ss_bollard", Vector3(bx, deck_y + 0.15, pz + s * 1.7), 0.15, 0.5, 6, NEAR)
				bx += 12.0
		# A lamp at the end and the steps up from the quay (a short ramp, solid).
		Props.post(d, "metal", Vector3(PIER_END - 1.0, deck_y + 0.15, pz - 1.5), 0.08, 4.0, 6, NEAR)
		Props.box(d, "ss_sodium", Vector3(PIER_END - 1.0, deck_y + 4.2, pz - 1.5), Vector3(0.4, 0.2, 0.4), 0.0, NEAR, false, 0.0)
		_light(Vector3(PIER_END - 1.5, deck_y + 3.4, pz), d.SODIUM, 0.7)
		Props.part(d, "ss_planks", Vector3(quay - 3.0, deck_y / 2.0, pz), Basis(Vector3(0, 0, 1), atan2(deck_y, 6.0)),
			Vector3(6.2, 0.2, 4.0), MID, true, 4.0)
		_note("pier")
		people.append({"kind": "stand", "pos": Vector3(PIER_END - 4.0, deck_y + 0.15, pz + 0.9), "face": Vector3(1.0, 0.0, 0.0), "clips": ["smoke", "idle_look", "idle_chill"]})
		# Crates and a net heap on the deck.
		var r := _own(Vector2(PIER_END, pz), 6)
		for k in 3:
			var cx := r.randf_range(quay + 12.0, PIER_END - 6.0)
			Props.box(d, "stall_crate%d" % (k % 4) if d.island.defs.has("stall_crate0") else "ss_timber", Vector3(cx, deck_y + 0.55, pz + r.randf_range(-1.0, 1.0)),
				Vector3(0.9, 0.6, 0.7), r.randf_range(-0.4, 0.4), NEAR, false, 0.0)


func _lighthouse() -> void:
	# The mole: a rough concrete arm from the quay's corner out to the tower.
	var a: Vector2 = MOLE[0]
	var b: Vector2 = MOLE[1]
	var mid := (a + b) / 2.0
	var yaw := atan2(b.x - a.x, b.y - a.y)
	Props.box(d, "concrete", Vector3(mid.x, -0.6, mid.y), Vector3(7.0, 3.2, a.distance_to(b) + 4.0), yaw, FAR, true, 3.0)
	var c := LIGHTHOUSE
	Props.cyl(d, "concrete", c + Vector3(0, -1.0, 0), 6.0, 2.4, 16, FAR, 4.0, 2.4, "concrete")
	# The tower: banded, tapering, a gallery and a lantern room.
	var h := 24.0
	var bands := 6
	for k in bands:
		var y0 := 1.4 + h * float(k) / float(bands)
		var r0 := lerpf(3.2, 2.2, float(k) / float(bands))
		var r1 := lerpf(3.2, 2.2, float(k + 1) / float(bands))
		Props.cyl(d, "ss_render" if k % 2 == 0 else "ss_paint_red", c + Vector3(0, y0, 0), r0, h / float(bands), 14, FAR, 4.0, 4.0, "", 0.0, r1)
	var top := 1.4 + h
	Props.cyl(d, "metal", c + Vector3(0, top, 0), 3.0, 0.3, 14, MID, 0.0, 0.3, "metal")
	for k in 12:
		var t := TAU * float(k) / 12.0
		Props.post(d, "ss_rail", c + Vector3(cos(t) * 2.9, top + 0.3, sin(t) * 2.9), 0.04, 1.0, 4, NEAR)
	Props.cyl(d, "ss_lens", c + Vector3(0, top + 0.3, 0), 1.4, 2.0, 10, MID, 0.0, 2.0, "metal", 0.9)
	Props.post(d, "metal", c + Vector3(0, top + 3.2, 0), 0.05, 1.5, 4, NEAR)
	_light(c + Vector3(0, top + 1.3, 0), Color(1.0, 0.9, 0.7), 1.6)
	_light(c + Vector3(0, 3.0, 0), d.SODIUM, 0.6)
	var body := Vector3(c.x, 1.4 + h / 2.0, c.z)
	d.solid(body, Basis.IDENTITY, Vector3(5.0, h, 5.0))
	_note("lighthouse")


## Benches along the boardwalk's beach edge, facing the sea and the city, between the promenade lamps; a bin by some.
## Records their seats for south_crowd.gd.
func _benches() -> void:
	var walk: float = d.PROM - d.KERB - d.WALK
	var z := walk + 0.75
	var x: float = d.BEACH_X.x + 34.0
	while x < d.BEACH_X.y - 40.0:
		var p := Vector2(x, z)
		var clear: bool = d.beach(p) and d.edge(p) < -6.0
		for l: Vector2 in d.lamps:
			clear = clear and l.distance_to(p) > 3.0
		if clear:
			var y: float = d.Y_WALK
			Props.box(d, "ss_timber", Vector3(x, y + 0.44, z), Vector3(2.0, 0.08, 0.5), 0.0, NEAR, true)
			Props.box(d, "ss_timber", Vector3(x, y + 0.75, z + 0.24), Vector3(2.0, 0.42, 0.06), 0.0, NEAR)
			for sx: float in [-0.85, 0.85]:
				Props.box(d, "metal", Vector3(x + sx, y + 0.22, z), Vector3(0.08, 0.44, 0.46), 0.0, NEAR)
			if absi(hash(roundi(x))) % 3 == 0:
				Props.cyl(d, "metal", Vector3(x + 1.6, y, z), 0.26, 0.85, 8, NEAR, 0.0, 0.85, "rust")
			people.append({"kind": "seat", "pos": Vector3(x, y, z), "face": Vector3(0.0, 0.0, -1.0), "seat": y + 0.48})
			_note("bench")
		x += 31.0


## The harbour quay between the harbour road and the quay edge: stacks of fish boxes and crates on pallets, net heaps,
## drums, a mending rack, a skiff on blocks; kept off the piers' ramps and the road. Fishermen at a few.
func _quay() -> void:
	var quay: float = Plan.SS_LAND[18].x - 1.0
	var x0: float = d.EAST_X + d.KERB + 1.5
	var z := 786.0
	while z < 916.0:
		var r := _own(Vector2(quay, z), 7)
		var near_pier := false
		for pz: float in PIERS:
			near_pier = near_pier or absf(z - pz) < 5.5
		var x := r.randf_range(x0, quay - 4.5)
		var p := Vector2(x, z)
		if not near_pier and _ok(Rect2(p - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), 3.0):
			var y := _gy(p)
			match r.randi() % 5:
				0, 1:
					Props.box(d, "ss_timber", Vector3(x, y + 0.07, z), Vector3(1.2, 0.14, 1.0), 0.0, NEAR, true)
					for k in r.randi_range(2, 5):
						Props.box(d, "stall_crate%d" % (k % 4) if d.island.defs.has("stall_crate0") else "ss_timber",
							Vector3(x + r.randf_range(-0.1, 0.1), y + 0.14 + 0.3 + 0.6 * k, z + r.randf_range(-0.1, 0.1)),
							Vector3(1.0, 0.6, 0.8), r.randf_range(-0.15, 0.15), NEAR, k == 0)
				2:
					for k in 3:
						Props.cyl(d, "rust", Vector3(x + (k % 2) * 0.7, y, z + (k / 2) * 0.7), 0.3, 0.9, 8, NEAR, 0.0, 0.9, "metal")
					d.solid(Vector3(x + 0.35, y + 0.45, z + 0.35), Basis.IDENTITY, Vector3(1.4, 0.9, 1.4))
				3:
					Props.box(d, "ss_boards", Vector3(x, y + 0.45, z), Vector3(1.8, 0.9, 1.4), r.randf_range(-0.6, 0.6), NEAR, true, 2.0, "ss_timber")
					Props.box(d, "ss_boards", Vector3(x + 0.2, y + 1.1, z - 0.1), Vector3(1.2, 0.4, 1.0), r.randf_range(-0.6, 0.6), NEAR)
				_:
					for k in 2:
						Props.post(d, "ss_timber", Vector3(x, y, z + (k * 2.0 - 1.0) * 1.4), 0.06, 1.8, 4, NEAR)
					Props.beam(d, "ss_timber", Vector3(x, y + 1.7, z - 1.4), Vector3(x, y + 1.7, z + 1.4), 0.08, NEAR)
					Props.sheet(d, "ss_boards", Vector3(x, y + 1.65, z - 1.3), Vector3(x, y + 1.65, z + 1.3), Vector3(x + 0.05, y + 0.4, z + 1.3),
						Vector3(x + 0.05, y + 0.4, z - 1.3), NEAR)
					people.append({"kind": "stand", "pos": Vector3(x - 0.9, y, z), "face": Vector3(1.0, 0.0, 0.0), "clips": ["idle_look", "idle_chill"]})
			_note("quay heap")
		z += r.randf_range(7.0, 12.0)
	# A skiff hauled out on blocks, keel up, near the north pier.
	var sk := Vector2(quay - 6.0, PIERS[0] - 11.0)
	if _ok(Rect2(sk - Vector2(3.0, 1.5), Vector2(6.0, 3.0)), 2.0):
		var y := _gy(sk)
		for bx in [-1.6, 1.6]:
			Props.box(d, "ss_timber", Vector3(sk.x + bx, y + 0.2, sk.y), Vector3(0.4, 0.4, 1.4), 0.0, NEAR)
		Props.sheet(d, "ss_hut1", Vector3(sk.x - 2.8, y + 0.4, sk.y - 1.0), Vector3(sk.x + 2.8, y + 0.4, sk.y - 0.5),
			Vector3(sk.x + 2.6, y + 1.2, sk.y), Vector3(sk.x - 2.6, y + 1.2, sk.y), NEAR, true, 0.0)
		Props.sheet(d, "ss_hut1", Vector3(sk.x - 2.8, y + 0.4, sk.y + 1.0), Vector3(sk.x + 2.8, y + 0.4, sk.y + 0.5),
			Vector3(sk.x + 2.6, y + 1.2, sk.y), Vector3(sk.x - 2.6, y + 1.2, sk.y), NEAR, true, 0.0)
		d.solid(Vector3(sk.x, y + 0.6, sk.y), Basis.IDENTITY, Vector3(5.6, 1.2, 1.8))
		_note("skiff")
