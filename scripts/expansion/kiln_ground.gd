extends RefCounted
## Kiln Stack's ground-level buildings (kiln.gd calls `build`).
##
## THE KILN SUMP: every block under the Midline's footprint (plan.mid_block) is the poorest place in the game.
## Tenements of two to four low storeys line each street face (shopfront bays and shutters at the bottom, AC units,
## pipes, balconies, laundry poles, dripping gutters, a rooftop shack or tank), the block's corners are left as small
## yards round the deck's columns (plan.kiln_columns: a circle of KILN_COL_R + 0.5 kept clear) with braziers, crates,
## shrines and puddles, and the court inside is stacked shacks and washing lines. Cables and bulbs hang across the
## streets. Everything stays under SUMP_TOP (12.3 m; the deck's underside is at 13). The plan.HELIX_SUMP blocks are
## left empty for the helices. The NIGHT MARKET (block MARKET) and the courtyard markets in the plan.KILN_WELLS blocks
## are the island's stall kit (stalls.gd), lent the district's RNG and built in a world-axis frame, then turned onto
## Kiln's grid (`_kit`: its geometry, collision shapes, lights and usable counter are rotated about the piece's foot).
## One noodle bar in the night market is a usable food counter (stalls.gd `counters`, so it gets steam and a
## cigarette machine like the city's).
##
## THE OUTER STREETS: the land outside the deck's footprint is cut into 16 m lots on the grid (lot edges on the block
## edges): garages, workshops, low tenements, a few towers up to 30 m where they stand at least DECK_GAP from the
## deck's footprint, fenced yards and empty lots. Lower and more open between the Kiln Loop and the shore, so the loop
## has its long views; nothing over 7 m under the highway corridors (`CORRIDORS`).
##
## A structure goes up only where `_ok` finds its footprint clear (off carriageways and pavements, inside the coast,
## clear of columns, helix blocks, highway pylons and low decks). The layout draws its numbers whether a structure is
## built or not, and every structure takes its details from an RNG seeded from its position, so one left out moves
## nothing else.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Sites := preload("res://scripts/story/sites.gd")

const FAR := 0
const MID := 1
const NEAR := 2
const MARKET := Vector2i(-1, 0)                  # the night market's block
const SUMP_DROP := Vector2(-72.0, 40.8)          # on the pavement of the v = 48 street, in the Sump
const TERMINAL := Vector2(220.0, -55.2)          # on the pavement of the v = -48 street, east of the deck
const DECK_GAP := 14.0                           # towers over SUMP_TOP keep this far from the deck's footprint
const CORRIDORS := [Rect2(-24.0, 140.0, 48.0, 90.0), Rect2(188.0, -24.0, 110.0, 48.0)]   # under the north bridge and the east highway
const LOW_UNDER := 7.0
const SUMP_KEYS := ["facade14", "facade15", "facade18", "facade12", "facade16", "facade14"]
const OUTER_KEYS := ["facade16", "facade17", "facade11", "facade7", "facade8", "facade13", "facade10", "facade18"]
const SHED_KEYS := ["facade19", "facade20", "kn_corrugated"]

var garages: Array = []   # [face centre (local), front (local)] of every garage built: the cast's workplaces
var d                         # kiln.gd
var w
var rng := RandomNumberGenerator.new()
var pylons: Array = []        # [Vector2 local, radius]
var cols: Array = []          # column spots, local
var lights := 0
var built := {}
var vents: Array = []         # world points that steam
var top_seen := 0.0           # the highest thing built under the deck's footprint (a check)
## Where people can be, for kiln_crowd.gd (records only: nothing here reads them). fronts: [pavement point in front
## of a ground-floor bay, the way the face looks (world), "shutter" | "shop" | "dark" | "glow", sump]; braziers: feet;
## stalls: [ground point in front of a stall-kit piece in a row, the way it faces (world), kind].
var people := {"fronts": [], "braziers": [], "stalls": []}
var ghost := false            # the next `_kit` builds into nothing: a story site's KEEP took its spot (`_kept`)
var ignore_keep := false


func build(district) -> void:
	d = district
	w = d.w
	rng.seed = d.SEED + 7
	if w.roads != null and w.roads.has_method("pylon_spots"):
		for s in w.roads.pylon_spots():
			var c: Vector2 = s[0]
			pylons.append([d.L(Vector3(c.x, 0.0, c.y)), s[1]])
	for c: Vector2 in Plan.kiln_columns():
		cols.append(d.L(Vector3(c.x, 0.0, c.y)))
	for i in range(-6, 6):
		for j in range(-5, 5):
			var c := Vector2i(i, j)
			if not Plan.mid_block(i, j):
				continue
			if c in Plan.HELIX_SUMP:
				continue
			if c in Plan.KILN_WELLS:
				_well(c)
			elif c == MARKET:
				_market(c)
			else:
				_sump_block(c)
	_cables()
	_outer()


## The Kiln Sump's accent (30 Nov): amber and red, a little white. `_accent` picks one by a hash of a local point
## (no random numbers); `_accent_key` makes the island material for a sign, tube or blade in that colour, keeping
## the drawn index's texture so the signs still differ.
const ACCENTS := {"amber": Color(1.0, 0.6, 0.18), "red": Color(1.0, 0.2, 0.12), "white": Color(0.9, 0.88, 0.82)}


func _accent(q: Vector2) -> String:
	var h := absi((int(floor(q.x * 4.0)) * 73856093) ^ (int(floor(q.y * 4.0)) * 19349663)) >> 4
	var k := h % 10
	return "amber" if k < 5 else ("red" if k < 9 else "white")


func _accent_key(base: String, i: int, acc: String) -> String:
	if acc == "":
		return ("neon%d" if base == "tube" else base + "%d") % i
	var key := "kn_%s%d_%s" % [base, i, acc]
	var isl = d.island
	if not isl.defs.has(key):
		var src: Dictionary = isl.defs["lamp" if base == "tube" else base + "%d" % i]
		var tint: Color = ACCENTS[acc]
		if base == "tube":
			tint = tint.darkened(0.15)
		isl._def(key, src["tex"], src["emission"], tint)
	return key


func _note(what: String) -> void:
	built[what] = built.get(what, 0) + 1


func _light(pos: Vector3, col: Color, strength := 1.0) -> void:
	d.light_at(pos, col, strength)
	lights += 1


static func _own(q: Vector2) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(roundi(q.x * 4.0), roundi(q.y * 4.0))) ^ 0x4b11
	return r


# --- footprints ----------------------------------------------------------------------------

## True if a local footprint (grown by `pad`) is clear for a structure `top` metres tall. `sump`: it belongs under the
## deck (it may stand there, and stays under SUMP_TOP); otherwise it must stay out of the deck's footprint.
func _ok(rect: Rect2, top: float, sump := false, pad := 0.0) -> bool:
	var r := rect.grow(pad)
	if not ignore_keep and not Sites.keep_clear(r):   # a story site (story/sites.gd) stands here
		return false
	if sump and top > d.SUMP_TOP:
		return false
	var nx := maxi(1, ceili(r.size.x / 3.0))
	var nz := maxi(1, ceili(r.size.y / 3.0))
	for i in nx + 1:
		for j in nz + 1:
			var q := r.position + Vector2(r.size.x * float(i) / float(nx), r.size.y * float(j) / float(nz))
			if d.field(q) < d.KERB + (0.3 if sump else 0.8) or d.edge(q) > -6.0:
				return false
			if not sump and d.under_deck(q):
				return false
			if w.roads != null:
				var deck: float = w.roads.deck_height(d.Wq(q), 1.5)
				if not is_nan(deck) and deck < top + 2.0:
					return false
	if top > LOW_UNDER:
		for c: Rect2 in CORRIDORS:
			if c.intersects(r):
				return false
	if not sump and top > d.SUMP_TOP and d.deck_dist(r) < DECK_GAP:
		return false
	for c: Vector2 in cols:
		if _rect_dist(r, c) < Plan.KILN_COL_R + 0.5 + 0.05:
			return false
	for h in Plan.HELIX_SUMP:
		var hc: Vector2 = d.block_centre(h)
		if Rect2(hc - Vector2(24.0, 24.0), Vector2(48.0, 48.0)).intersects(r):
			return false
	for s in pylons:
		if _rect_dist(r, s[0]) < float(s[1]) + 2.0:
			return false
	for f: Vector2 in d.lamps:
		if _rect_dist(r, f) < 0.8:
			return false
	return true


## True when only a story site's KEEP stops a stall-kit piece here: it is then built into nothing (`ghost`), so the
## numbers it draws from the shared RNG are drawn as before and nothing else in Kiln moves.
func _kept(rect: Rect2, top: float, sump := false, pad := 0.0) -> bool:
	if Sites.keep_clear(rect.grow(pad)):
		return false
	ignore_keep = true
	ghost = _ok(rect, top, sump, pad)
	ignore_keep = false
	return ghost


static func _rect_dist(r: Rect2, p: Vector2) -> float:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_to(p)


func _seen(top: float, q: Vector2) -> void:
	if d.under_deck(q):
		top_seen = maxf(top_seen, top)


# --- drawing in the local frame ---------------------------------------------------------------

## A box on the grid: centre (local), standing on y0, su along u, sv along v, sy tall.
func _box(key: String, c: Vector2, y0: float, su: float, sy: float, sv: float, tier := FAR, solid := false,
		tile := 2.0, top := "", step := 2.5) -> void:
	Props.box(d, key, d.Wq(c, y0 + sy / 2.0), Vector3(su, sy, sv), d.yaw, tier, solid, tile, top, step)


## A box measured against a face: `along` the face, `up`, `depth` along `front` (a local axis).
func _fbox(key: String, c: Vector2, y0: float, along: float, up: float, depth: float, front: Vector2, tier := MID,
		solid := false, tile := 0.0) -> void:
	if absf(front.x) > 0.5:
		_box(key, c, y0, depth, up, along, tier, solid, tile)
	else:
		_box(key, c, y0, along, up, depth, tier, solid, tile)


func _panel(key: String, c: Vector2, y: float, front: Vector2, wd: float, ht: float, tier := MID) -> void:
	Props.panel(d, key, d.Wq(c, y), d.dir3(front), wd, ht, tier)


## Size of a rect along a local axis.
static func _span(r: Rect2, axis: Vector2) -> float:
	return r.size.x if absf(axis.x) > 0.5 else r.size.y


func _puddle(q: Vector2, r: RandomNumberGenerator) -> void:
	var st: SurfaceTool = d.batch("kn_water", d.Wq(q), NEAR)
	var y: float = d.Y_YARD + 0.012
	if d.field(q) < d.KERB:
		y = d.Y_KERB + 0.012 if d.field(q) > d.CARRIAGE else 0.012
	var rad := r.randf_range(0.9, 2.0)
	var pts: Array[Vector3] = []
	for k in 9:
		var a := TAU * float(k) / 9.0
		var rr := rad * r.randf_range(0.6, 1.0)
		pts.append(d.Wq(q + Vector2(cos(a) * rr * 1.3, sin(a) * rr), y))
	var c: Vector3 = d.Wq(q, y)
	for k in 9:
		var a := pts[k]
		var b := pts[(k + 1) % 9]
		d.tri(st, c, a, b, Vector2(c.x, c.z) / 8.0, Vector2(a.x, a.z) / 8.0, Vector2(b.x, b.z) / 8.0, Vector3.UP)
		d._count(NEAR, 1)


func _brazier(q: Vector2) -> void:
	var foot: Vector3 = d.Wq(q, d.Y_YARD)
	people["braziers"].append(foot)
	Props.cyl(d, "rust", foot, 0.34, 0.85, 8, NEAR, 0.0, 1.0, "")
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		Props.box(d, "kn_fire", foot + Vector3(cos(a) * 0.12, 0.92, sin(a) * 0.12), Vector3(0.2, 0.22 + 0.1 * k, 0.2), a, NEAR, false, 0.0)
	d.solid(foot + Vector3(0.0, 0.45, 0.0), Basis.IDENTITY, Vector3(0.6, 0.9, 0.6))
	_light(foot + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.5, 0.2), 0.7)
	vents.append(foot + Vector3(0.0, 1.3, 0.0))
	_note("brazier")


## A sagging wire from a to b (world), with things hung on it: "cloth" (washing), "bulbs", or nothing.
func _wire(a: Vector3, b: Vector3, sag: float, hang: String, r: RandomNumberGenerator) -> void:
	var m := (a + b) / 2.0 - Vector3(0.0, sag, 0.0)
	Props.beam(d, "metal", a, m, 0.035, MID)
	Props.beam(d, "metal", m, b, 0.035, MID)
	if hang == "":
		return
	var along := (b - a)
	var length := along.length()
	var side := along.normalized().cross(Vector3.UP) * 0.03
	var n := int(length / (0.9 if hang == "cloth" else 1.4))
	for k in range(1, n):
		var t := float(k) / float(n)
		var p := a.lerp(b, t) - Vector3(0.0, sag * (1.0 - pow(2.0 * t - 1.0, 2)), 0.0)
		if hang == "cloth":
			if r.randf() < 0.3:
				continue
			var wd := r.randf_range(0.35, 0.7)
			var ht := r.randf_range(0.45, 0.95)
			var dir := along.normalized() * wd / 2.0
			var key := "stall_cloth%d" % (r.randi() % 3) if r.randf() < 0.7 else "stall_tarp%d" % (r.randi() % 6)
			Props.sheet(d, key, p - dir, p + dir, p + dir + Vector3(0.0, -ht, 0.0) + side, p - dir + Vector3(0.0, -ht, 0.0) + side, NEAR, true)
		else:
			Props.box(d, "kn_bulb", p - Vector3(0.0, 0.12, 0.0), Vector3(0.12, 0.14, 0.12), 0.0, NEAR, false, 0.0)


# --- tenements ------------------------------------------------------------------------------

## A tenement on footprint `rect` (local), `h` tall to its roof, its street face toward `front`. `sump` makes it the
## Sump's kind (darker, more junk, a rooftop shack under SUMP_TOP); otherwise an outer street's (more signs and light).
func _tenement(rect: Rect2, h: float, front: Vector2, key: String, r: RandomNumberGenerator, sump: bool) -> void:
	var c := rect.get_center()
	var s := Vector2(-front.y, front.x)            # along the face
	var fw := _span(rect, s)
	var depth := _span(rect, front)
	var fc := c + front * depth / 2.0              # the face's foot, middle
	_box(key, c, 0.0, rect.size.x, h, rect.size.y, FAR, true, 5.0, "roof", 3.0)
	# The roof slab: neighbours of the same height overlap at their corners, so each sits a hair higher or lower by a
	# hash of the lot (2 Dec 2026: their tops z-fought). No random numbers.
	var lift := 0.012 * float(absi(hash(Vector2i(roundi(c.x * 10.0), roundi(c.y * 10.0)))) % 4)
	_box("concrete", c, h + lift, rect.size.x + 0.2, 0.3, rect.size.y + 0.2, MID, false, 2.0)
	# The ground floor: bays of shutter, lit shop window, door or dark glass.
	var bays := maxi(1, int(fw / 3.3))
	var bw := fw / float(bays)
	var lit := false
	for b in bays:
		var x := (float(b) - float(bays - 1) / 2.0) * bw
		var roll := r.randf()
		var k := ""
		if roll < (0.38 if sump else 0.22):
			k = "stall_shutter%d" % (r.randi() % 2) if r.randf() < 0.7 else "kn_shutter2"
		elif roll < (0.58 if sump else 0.62):
			k = "stall_shelf%d" % (r.randi() % 4)
			lit = true
		elif roll < 0.8:
			k = "kn_dark"
		else:
			k = "kn_glow" if r.randf() < 0.4 else "stall_menu%d" % (r.randi() % 2)
			lit = true
		_panel(k, fc + s * x + front * 0.04, 1.3, front, bw - 0.4, 2.4, MID)
		var kind := "shutter" if "shutter" in k else ("shop" if "shelf" in k else ("dark" if k == "kn_dark" else "glow"))
		people["fronts"].append([d.Wq(fc + s * x + front * 0.55, d.Y_KERB), d.dir3(front), kind, sump])
	# Fascia sign over the bays (and a neon tube under it), more often on the outer streets.
	var neon: int = r.randi() % w.NEON.size()
	if r.randf() < (0.35 if sump else 0.75):
		# In the Sump the colour drawn is mapped onto the district's accent (amber, red, a little white) by a hash
		# of the face: the same numbers are drawn, only the colour changes.
		var acc := _accent(fc) if sump else ""
		_fbox(_accent_key("sign", neon, acc), fc + front * 0.08, 2.75, fw * r.randf_range(0.5, 0.85), 0.55, 0.12, front, MID)
		_fbox(_accent_key("tube", neon, acc), fc + front * 0.12, 2.68, fw * 0.5, 0.05, 0.05, front, MID)
		_light(d.Wq(fc + front * 1.6, 3.0), ACCENTS[acc] if sump else w.NEON[neon], 0.35 if sump else 0.6)
	if lit:
		_light(d.Wq(fc + front * 1.8, 2.2), Color(1.0, 0.74, 0.45), 0.3 if sump else 0.5)
	# A blade sign at one end of the face.
	if r.randf() < (0.4 if sump else 0.6) and h > 6.0:
		var end := s * (fw / 2.0 - 0.6) * (1.0 if r.randf() < 0.5 else -1.0)
		var y0 := 3.6
		var tall := minf(3.2, h - y0 - 0.4)
		var vi: int = r.randi() % w.NEON.size()
		_fbox(_accent_key("stall_vsign", vi, _accent(fc + end)) if sump else "stall_vsign%d" % vi, fc + end + front * 0.55, y0, 0.14, tall, 0.9, front, MID)
	# AC units and pipes on the face, a balcony now and then.
	var storeys := int(h / 2.8)
	var units: Array[Vector2] = []
	for k in r.randi_range(1, 3):
		var st := r.randi_range(1, maxi(1, storeys - 1))
		var x := r.randf_range(-fw / 2.0 + 0.8, fw / 2.0 - 0.8)
		var clash := false
		for u in units:
			clash = clash or (int(u.y) == st and absf(u.x - x) < 0.9)
		if clash:
			continue   # it would stand in the one beside it (its numbers are drawn)
		units.append(Vector2(x, st))
		_fbox("stall_ac", fc + s * x + front * 0.22, st * 2.8 + 0.5, 0.8, 0.55, 0.42, front, NEAR)
	var corner := fc + s * (fw / 2.0 - 0.3) * (1.0 if r.randf() < 0.5 else -1.0) + front * 0.18
	Props.pipe(d, "rust", d.Wq(corner, 0.0), d.Wq(corner, h + 0.2), 0.09, 6, NEAR)
	if r.randf() < 0.4 and storeys >= 2:
		var y := 2.8 * r.randi_range(1, storeys - 1)
		var bx := r.randf_range(-fw / 4.0, fw / 4.0)
		var bwid := minf(3.0, fw - 1.0)
		_fbox("concrete", fc + s * bx + front * 0.5, y, bwid, 0.15, 1.0, front, MID)
		for e in [-1.0, 1.0]:
			var p0: Vector3 = d.Wq(fc + s * (bx + e * bwid / 2.0) + front * 0.98, y + 0.15)
			Props.beam(d, "metal", p0, p0 + Vector3(0.0, 0.95, 0.0), 0.04, NEAR)
		Props.beam(d, "metal", d.Wq(fc + s * (bx - bwid / 2.0) + front * 0.98, y + 1.1), d.Wq(fc + s * (bx + bwid / 2.0) + front * 0.98, y + 1.1), 0.05, NEAR)
	if sump and r.randf() < 0.5 and storeys >= 2:
		# A laundry pole out of a window with washing on it.
		var x := r.randf_range(-fw / 2.0 + 1.0, fw / 2.0 - 1.0)
		var y := 2.8 * r.randi_range(1, storeys - 1) + 1.6
		var a: Vector3 = d.Wq(fc + s * x, y)
		var b: Vector3 = d.Wq(fc + s * x + front * 1.6, y)
		Props.beam(d, "metal", a, b, 0.04, NEAR)
		for k in 2:
			var p := a.lerp(b, 0.35 + 0.4 * k)
			var cw: Vector3 = d.dir3(s) * 0.25
			Props.sheet(d, "stall_cloth%d" % (r.randi() % 3), p - cw, p + cw, p + cw - Vector3(0, 0.7, 0), p - cw - Vector3(0, 0.7, 0), NEAR, true)
	if sump and r.randf() < 0.3:
		# A gutter dripping down the face into a puddle.
		var x := r.randf_range(-fw / 2.0 + 0.5, fw / 2.0 - 0.5)
		var top: Vector3 = d.Wq(fc + s * x + front * 0.35, h)
		var cw: Vector3 = d.dir3(s) * 0.03
		Props.sheet(d, "kn_drip", top - cw, top + cw, top + cw - Vector3(0, h - 0.1, 0), top - cw - Vector3(0, h - 0.1, 0), NEAR, true)
		_puddle(fc + s * x + front * 0.9, r)
	# The roof: a shack, a water tank, or a sign.
	var room: float = (d.SUMP_TOP - h - 0.3) if sump else 20.0
	var roll := r.randf()
	if sump and roll < 0.45 and room > 2.7 and rect.size.x > 4.5 and rect.size.y > 4.5:
		var sw := minf(rect.size.x - 1.2, r.randf_range(3.0, 4.5))
		var sd := minf(rect.size.y - 1.2, r.randf_range(2.6, 3.6))
		var sc := c + Vector2(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.5))
		_box("kn_corrugated" if r.randf() < 0.7 else "rust", sc, h + 0.3, sw, 2.2, sd, MID, false, 2.6, "", 2.6)
		_tin_roof(sc, h + 2.5, sw, sd, front, r)
		_panel("kn_glow" if r.randf() < 0.3 else "kn_dark", sc + front * (_span(Rect2(Vector2.ZERO, Vector2(sw, sd)), front) / 2.0 + 0.03), h + 1.3, front, 0.8, 1.8, NEAR)
		_seen(h + 2.95, c)
	elif roll < 0.75 and room > 1.8:
		var tc := c + Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0))
		Props.cyl(d, "rust", d.Wq(tc, h + 0.3), 0.8, minf(1.3, room - 0.3), 10, MID, 0.0, 2.0, "rust", 0.2)
		_seen(h + 0.3 + minf(1.3, room - 0.3) + 0.2, c)
	elif not sump:
		var sw := minf(fw - 1.0, r.randf_range(3.0, 6.0))
		for e in [-0.4, 0.4]:
			Props.post(d, "metal", d.Wq(fc - front * 1.0 + s * e * sw, h + 0.3), 0.06, 1.2, 4, MID)
		_fbox("sign%d" % r.randi_range(0, w.NEON.size() - 1), fc - front * 1.0, h + 1.4, sw, 1.2, 0.15, front, MID)
		_light(d.Wq(fc + front * 2.0, h + 1.5), w.NEON[neon], 0.5)
	_seen(h + 0.3, c)
	if sump and r.randf() < 0.3:
		vents.append(d.Wq(c, h + 0.8))
	_note("tenement")


## A sloped tin roof over a footprint centred on c, top at y, falling toward `front`.
func _tin_roof(c: Vector2, y: float, wd: float, dp: float, front: Vector2, r: RandomNumberGenerator) -> void:
	var s := Vector2(-front.y, front.x)
	var hw := (_span(Rect2(Vector2.ZERO, Vector2(wd, dp)), s)) / 2.0 + 0.3
	var hd := (_span(Rect2(Vector2.ZERO, Vector2(wd, dp)), front)) / 2.0 + 0.3
	var a: Vector3 = d.Wq(c - s * hw - front * hd, y + 0.4)
	var b: Vector3 = d.Wq(c + s * hw - front * hd, y + 0.4)
	var e: Vector3 = d.Wq(c + s * hw + front * hd, y)
	var f: Vector3 = d.Wq(c - s * hw + front * hd, y)
	Props.sheet(d, "rust" if r.randf() < 0.6 else "kn_corrugated", a, b, e, f, MID, true, 2.6)


## Shacks stacked one on another, each a little smaller, with ladders: the Sump's courts.
func _shacks(rect: Rect2, front: Vector2, r: RandomNumberGenerator) -> void:
	var levels := r.randi_range(2, 3)
	var c := rect.get_center()
	var y := 0.0
	var wd := rect.size.x
	var dp := rect.size.y
	var s := Vector2(-front.y, front.x)
	for lv in levels:
		var h := 2.5
		if y + h + 0.5 > d.SUMP_TOP:
			break
		var wall: String = ["kn_corrugated", "kn_corrugated", "rust", "stall_wall0", "stall_wall2", "concrete"][r.randi() % 6]
		_box(wall, c, y, wd, h, dp, MID, true, 2.6, "", 2.6)
		_tin_roof(c, y + h + 0.05, wd, dp, front, r)
		var face := c + front * (_span(Rect2(Vector2.ZERO, Vector2(wd, dp)), front) / 2.0 + 0.03)
		var lit := r.randf() < 0.18
		_panel("kn_glow" if lit else "kn_dark", face + s * r.randf_range(-0.6, 0.6), y + 1.0, front, 0.85, 1.9, NEAR)
		if lit:
			_light(d.Wq(face + front * 1.0, y + 1.8), Color(1.0, 0.7, 0.4), 0.3)
		if r.randf() < 0.5:
			_panel("lamp" if r.randf() < 0.25 else "metal", face - s * (_span(Rect2(Vector2.ZERO, Vector2(wd, dp)), s) * 0.3), y + 1.5, front, 0.7, 0.5, NEAR)
		if lv > 0:
			var lf := face + front * 0.4 + s * (_span(Rect2(Vector2.ZERO, Vector2(wd, dp)), s) / 2.0 - 0.4)
			for e in [-0.2, 0.2]:
				Props.beam(d, "rust", d.Wq(lf + s * e, y - 2.6), d.Wq(lf + s * e, y + 0.3), 0.05, NEAR)
		y += h + 0.15
		wd *= r.randf_range(0.75, 0.92)
		dp *= r.randf_range(0.75, 0.92)
		c += Vector2(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4))
	_seen(y + 0.5, c)
	_note("shack stack")


# --- the Sump ---------------------------------------------------------------------------------

## The four faces of a block: [front (outward), along axis, from-corner origin].
static func _faces(R: Rect2) -> Array:
	return [[Vector2(0, -1), R.position, Vector2(1, 0)], [Vector2(0, 1), Vector2(R.position.x, R.end.y), Vector2(1, 0)],
		[Vector2(-1, 0), R.position, Vector2(0, 1)], [Vector2(1, 0), Vector2(R.end.x, R.position.y), Vector2(0, 1)]]


## A lot on a face of block rect R: from `s0` to `s1` along the face, `depth` deep, set `inset` in from the edge.
static func _face_lot(R: Rect2, face: Array, s0: float, s1: float, depth: float, inset := 0.4) -> Rect2:
	var front: Vector2 = face[0]
	var origin: Vector2 = face[1]
	var along: Vector2 = face[2]
	var a := origin + along * s0 - front * inset
	var b := origin + along * s1 - front * (inset + depth)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (a - b).abs())


func _sump_block(cell: Vector2i) -> void:
	var R: Rect2 = d.block_rect(cell)
	var alley := rng.randi() % 4
	var fronts := _faces(R)
	for fi in 4:
		var face: Array = fronts[fi]
		var u_face := fi >= 2
		var from := 10.6 if u_face else 5.2
		var to := R.size.x - (10.6 if u_face else 5.2)
		var s := from
		while s < to - 2.0:
			var wd := rng.randf_range(5.0, 8.5)
			var depth := rng.randf_range(7.0, 9.6) if not u_face else rng.randf_range(6.5, 9.6)
			var storeys: int = [2, 3, 3, 4, 4][rng.randi() % 5]
			var key: String = SUMP_KEYS[rng.randi() % SUMP_KEYS.size()]
			var gap := 0.0
			if fi == alley and s > 9.0 and s < 18.0:
				gap = 2.6                                  # an alley into the court
			if to - (s + wd) < 4.0:
				wd = to - s
			var lot := _face_lot(R, face, s, s + wd, minf(depth, 10.0))
			var h: float = storeys * 2.8 + 0.3
			if gap == 0.0 and _ok(lot, h + 0.3, true):
				_tenement(lot, h, face[0], key, _own(lot.get_center()), true)
			s += wd + gap + 0.15
	# The court: a stack of shacks, washing lines, a puddle.
	var court := R.grow(-10.6)
	var r := _own(court.get_center() + Vector2(0.3, 0.7))
	var sw := r.randf_range(4.0, 7.0)
	var sd := r.randf_range(4.0, 7.0)
	var corner := Vector2(court.position.x if r.randf() < 0.5 else court.end.x - sw, court.position.y if r.randf() < 0.5 else court.end.y - sd)
	var shack := Rect2(corner, Vector2(sw, sd))
	var face_to := (court.get_center() - shack.get_center())
	var front := Vector2(signf(face_to.x), 0.0) if absf(face_to.x) > absf(face_to.y) else Vector2(0.0, signf(face_to.y))
	if front == Vector2.ZERO:
		front = Vector2(0, 1)
	if _ok(shack, 8.6, true, 0.2):
		_shacks(shack, front, r)
	for k in r.randi_range(1, 3):
		var y := r.randf_range(2.6, 3.4)
		var along_u := r.randf() < 0.5
		var t := r.randf_range(0.2, 0.8)
		var a := Vector2(court.position.x - 1.0, lerpf(court.position.y, court.end.y, t)) if along_u else Vector2(lerpf(court.position.x, court.end.x, t), court.position.y - 1.0)
		var b := Vector2(court.end.x + 1.0, a.y) if along_u else Vector2(a.x, court.end.y + 1.0)
		_wire(d.Wq(a, y), d.Wq(b, y), 0.3, "cloth", r)
	if r.randf() < 0.6:
		_puddle(court.get_center() + Vector2(r.randf_range(-3, 3), r.randf_range(-3, 3)), r)
	vents.append(d.Wq(court.get_center(), 0.2))
	# The corners: small yards round the columns.
	for cx in [R.position.x, R.end.x]:
		for cz in [R.position.y, R.end.y]:
			var inward := Vector2(signf(R.get_center().x - cx), signf(R.get_center().y - cz))
			# Out of the kerb's rounded corner (the junction fillet) and clear of the column.
			var rr := _own(Vector2(cx, cz))
			var spot: Vector2 = Vector2(cx, cz) + inward * (Vector2(1.2, 4.9) if rr.randf() < 0.5 else Vector2(4.9, 1.2))
			var roll := rr.randf()
			if roll < 0.22:
				if _ok(Rect2(spot - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), 1.0, true):
					_brazier(spot)
			elif roll < 0.5:
				if _ok(Rect2(spot - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), 1.6, true):
					_box("stall_crate%d" % (rr.randi() % 3), spot, 0.0, 0.9, rr.randf_range(0.6, 1.5), 0.8, NEAR, true, 0.0)
			elif roll < 0.62:
				# A shrine: a little lit box on a post.
				if _ok(Rect2(spot - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), 1.6, true):
					Props.post(d, "metal", d.Wq(spot, 0.0), 0.05, 1.0, 4, NEAR)
					_box("stall_paint0", spot, 1.0, 0.45, 0.5, 0.45, NEAR, false, 0.0)
					_box("kn_glow", spot, 1.1, 0.3, 0.28, 0.3, NEAR, false, 0.0)
					_light(d.Wq(spot, 1.6), Color(1.0, 0.3, 0.25), 0.25)
			elif roll < 0.8:
				_puddle(spot + inward * 1.5, rr)
	_note("sump block")


## Cables, washing and bulbs across the Sump's streets, from one block's tenements to the next.
func _cables() -> void:
	var P := Plan.KILN_PITCH
	for i in range(-6, 6):
		for j in range(-5, 5):
			if not _sumpish(Vector2i(i, j)):
				continue
			for dirn in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n: Vector2i = Vector2i(i, j) + dirn
				if not _sumpish(n):
					continue
				var r := _own(Vector2(i * 7.1 + dirn.x, j * 5.3 + dirn.y))
				for k in r.randi_range(1, 3):
					var t := r.randf_range(6.0, 26.0)
					var y1 := r.randf_range(7.2, 10.8)
					var y2 := clampf(y1 + r.randf_range(-1.2, 1.2), 7.0, 11.0)
					var a: Vector2
					var b: Vector2
					if dirn.x == 1:   # across the street on u = (i + 1) * P
						a = Vector2((i + 1) * P - d.KERB - 0.4, j * P + d.KERB + t)
						b = Vector2((i + 1) * P + d.KERB + 0.4, a.y + r.randf_range(-2.0, 2.0))
					else:
						a = Vector2(i * P + d.KERB + t, (j + 1) * P - d.KERB - 0.4)
						b = Vector2(a.x + r.randf_range(-2.0, 2.0), (j + 1) * P + d.KERB + 0.4)
					var roll := r.randf()
					_wire(d.Wq(a, y1), d.Wq(b, y2), r.randf_range(0.4, 0.9), "bulbs" if roll < 0.3 else ("cloth" if roll < 0.45 else ""), r)
					_note("cable")


func _sumpish(c: Vector2i) -> bool:
	return Plan.mid_block(c.x, c.y) and not (c in Plan.HELIX_SUMP) and not (c in Plan.KILN_WELLS)


# --- the stall kit, turned onto the grid --------------------------------------------------------

## Builds one stall-kit piece (stalls.gd) with its foot at local q, facing `front` (a local axis): the kit draws in a
## world-axis frame into scratch surfaces, then its triangles, collision shapes, queued lights and any usable counter
## are turned about the foot onto Kiln's grid and into the district's batches. `fn` gets the stalls node.
func _kit(q: Vector2, front: Vector2, fn: Callable, light_share := 0.6) -> void:
	var isl = d.island
	var stalls = isl.stalls
	var O: Vector3 = d.Wq(q, d.Y_YARD)
	var f0 := Vector3(front.x, 0.0, front.y)
	var R := Basis(Vector3.UP, d.yaw)
	var scratch := {}
	var keep_rng: RandomNumberGenerator = stalls.rng
	var keep_pending: Array = stalls.pending
	var counters_before: int = stalls.counters.size()
	stalls.rng = rng
	stalls.pending = []
	isl.sink = func(key: String, _p: Vector3) -> SurfaceTool:
		if not scratch.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			scratch[key] = st
		return scratch[key]
	# The kit's collision goes to the island's chunk bodies: note what they hold, to move the new shapes after.
	var bodies := {}
	for off in [Vector3(-9, 0, -9), Vector3(9, 0, -9), Vector3(-9, 0, 9), Vector3(9, 0, 9)]:
		var body: Node = isl._chunk(O + off)["body"]
		bodies[body] = body.get_child_count()
	stalls._face(O, f0)
	fn.call(stalls)
	isl.sink = Callable()
	if ghost:   # `_kept`: throw away what it drew, its collision, lights and counter
		ghost = false
		for body: Node in bodies:
			for k in range(body.get_child_count() - 1, bodies[body] - 1, -1):
				body.get_child(k).free()
		while stalls.counters.size() > counters_before:
			stalls.counters.pop_back().free()
		stalls.pending = keep_pending
		stalls.rng = keep_rng
		return
	var turn := func(p: Vector3) -> Vector3: return O + R * (p - O)
	for key: String in scratch:
		var arrays: Array = (scratch[key] as SurfaceTool).commit_to_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var st: SurfaceTool = d.batch(key, O, NEAR)
		var n := idx.size() if idx.size() > 0 else verts.size()
		for k in n:
			var i := idx[k] if idx.size() > 0 else k
			st.set_normal(R * norms[i])
			st.set_uv(uvs[i])
			st.add_vertex(turn.call(verts[i]))
		d._count(NEAR, n / 3)
	for body: Node in bodies:
		var moved: Array = []
		for k in range(bodies[body], body.get_child_count()):
			moved.append(body.get_child(k))
		for cs: Node3D in moved:
			body.remove_child(cs)
			var t: Transform3D = cs.transform
			cs.transform = Transform3D(R * t.basis, turn.call(t.origin))
			d.area(q)["body"].add_child(cs)
	var kept := 0
	for req in stalls.pending:
		if req[3] or light_share >= 1.0 or kept % 2 == 0:
			_light(turn.call(req[0]), req[1], req[2] * 0.75)
		kept += 1
	for k in range(counters_before, stalls.counters.size()):
		var body: Node3D = stalls.counters[k]
		body.global_transform = Transform3D(R * body.global_transform.basis, turn.call(body.global_position))
		_note("food counter")
	stalls.pending = keep_pending
	stalls.rng = keep_rng


## A row of stall-kit pieces along a line: from local `a` along `along` for `length` metres, facing `front`.
## `kinds` weights the choice; returns the number placed.
func _row(a: Vector2, along: Vector2, length: float, front: Vector2, depth: float, kinds: Dictionary, top := 4.0) -> int:
	var x := 0.0
	var placed := 0
	while x < length - 1.6:
		var wd := minf(rng.randf_range(2.2, 3.4), length - x)
		var kind := _weighted(kinds, rng.randf())
		var dp := depth
		var q := a + along * (x + wd / 2.0)
		var lot := _lot_of(q, along, front, wd, dp)
		if wd >= 1.8 and (_ok(lot, top, true, -0.15) or _kept(lot, top, true, -0.15)):
			var piece := func(s) -> void:
				match kind:
					"stall": s._stall(wd, dp, false)
					"noodle": s._noodle(wd, dp, false)
					"cart": s._cart(wd, dp)
					"heap": s._heap(wd, dp, false)
					"kiosk": s._kiosk(wd, dp, false)
					"bodega": s._bodega(wd, dp, false)
					"vending": s._vending(wd, dp)
			var real := not ghost
			_kit(q, front, piece)
			if real:
				people["stalls"].append([d.Wq(q + front * 0.75, d.Y_YARD), d.dir3(front), kind])
				placed += 1
				_note("market " + kind)
		x += wd + rng.randf_range(0.3, 1.2)
	return placed


## The footprint (local) of a kit piece with its front middle at q, `wd` along `along`, `dp` back from `front`.
static func _lot_of(q: Vector2, along: Vector2, front: Vector2, wd: float, dp: float) -> Rect2:
	var a := q - along * wd / 2.0
	var b := q + along * wd / 2.0 - front * dp
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())


static func _weighted(kinds: Dictionary, roll: float) -> String:
	var total := 0.0
	for k in kinds:
		total += float(kinds[k])
	var acc := 0.0
	for k in kinds:
		acc += float(kinds[k]) / total
		if roll <= acc:
			return k
	return kinds.keys()[0]


## Lanterns on a wire across a lane, from local a to b at height y (the kit's own string, turned onto the grid).
func _lanterns(a: Vector2, b: Vector2, y: float) -> void:
	var mid := (a + b) / 2.0
	var along := (b - a).normalized()
	var front := Vector2(-along.y, along.x)
	var half := a.distance_to(b) / 2.0
	# Paper lanterns only, in the Sump's red and amber (detail round 3: a third of the strings were bare bulb boxes and
	# a third of the papers warm white). Same numbers drawn.
	_kit(mid, front, func(s) -> void:
		s.paper_only = true
		s._string(s._p(-half, y, 0.0), s._p(half, y, 0.0))
		s.paper_only = false, 1.0)


# --- the night market -----------------------------------------------------------------------------

## The KILN NIGHT MARKET: a lane through the block lined with stalls under strings of lanterns, gates at both ends,
## street-facing stalls and a noodle bar (the usable counter) round the outside, junk at the back.
func _market(cell: Vector2i) -> void:
	var R: Rect2 = d.block_rect(cell)
	var vc := R.get_center().y
	var kinds := {"stall": 5, "cart": 2, "noodle": 2, "kiosk": 1, "heap": 1}
	# The lane (along u, 5 m wide) and its two rows.
	_row(Vector2(R.position.x + 1.4, vc - 2.5), Vector2(1, 0), R.size.x - 2.8, Vector2(0, 1), 2.4, kinds)
	_row(Vector2(R.position.x + 1.4, vc + 2.5), Vector2(1, 0), R.size.x - 2.8, Vector2(0, -1), 2.4, kinds)
	for k in range(0, 11):
		var u := R.position.x + 1.6 + k * 2.9
		_lanterns(Vector2(u, vc - 2.4), Vector2(u + 0.6, vc + 2.4), 3.3)
	for side in [-1.0, 1.0]:
		var mouth := Vector2(R.position.x + 0.6 if side < 0.0 else R.end.x - 0.6, vc)
		var gate := Rect2(mouth - Vector2(0.3, 3.0), Vector2(0.6, 6.0))
		if _ok(gate, 5.0, true, -0.25) or _kept(gate, 5.0, true, -0.25):
			_kit(mouth, Vector2(side, 0.0), func(s) -> void: s._gate(4.8, false), 1.0)
	# Street faces: the usable noodle bar first, on the v = 0 side, then stalls, bodegas and vending rows.
	var outer := {"stall": 3, "bodega": 2, "kiosk": 1, "vending": 1, "noodle": 1}
	var south := Vector2(R.get_center().x, R.position.y + 0.3)
	var noodle := func(s) -> void: s._noodle(3.4, 2.7, true)
	var bar := _lot_of(south, Vector2(1, 0), Vector2(0, -1), 3.4, 2.7)
	if _ok(bar, 3.0, true, -0.15) or _kept(bar, 3.0, true, -0.15):
		var real := not ghost
		_kit(south, Vector2(0, -1), noodle, 1.0)
		if real:
			vents.append(d.Wq(south + Vector2(0, 2.0), 1.4))
	_row(Vector2(R.position.x + 5.3, R.position.y + 0.3), Vector2(1, 0), R.size.x / 2.0 - 7.2, Vector2(0, -1), 3.2, outer)
	_row(Vector2(R.get_center().x + 1.9, R.position.y + 0.3), Vector2(1, 0), R.size.x / 2.0 - 7.2, Vector2(0, -1), 3.2, outer)
	_row(Vector2(R.position.x + 5.3, R.end.y - 0.3), Vector2(1, 0), R.size.x - 10.6, Vector2(0, 1), 3.2, outer)
	for side in [-1.0, 1.0]:
		var x := R.position.x + 0.3 if side < 0.0 else R.end.x - 0.3
		_row(Vector2(x, R.position.y + 5.3), Vector2(0, 1), vc - 3.6 - R.position.y - 5.3, Vector2(side, 0), 2.6, outer)
		_row(Vector2(x, vc + 3.6), Vector2(0, 1), R.end.y - 5.3 - vc - 3.6, Vector2(side, 0), 2.6, outer)
	# Behind the rows: heaps and crates, and braziers in two corners.
	for k in 4:
		var q := Vector2(R.position.x + 4.0 + k * 8.0, vc - 7.6)
		var heap := Rect2(q - Vector2(1.2, 1.0), Vector2(2.4, 2.0))
		if _ok(heap, 2.6, true) or _kept(heap, 2.6, true):
			_kit(q + Vector2(0, 1.0), Vector2(0, 1), func(s) -> void: s._heap(2.2, 1.8, false))
	for spot in [R.position + Vector2(1.2, 4.9), R.end - Vector2(1.2, 4.9)]:
		if _ok(Rect2(spot - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), 1.0, true):
			_brazier(spot)
	_light(d.Wq(Vector2(R.get_center().x - 8.0, vc), 4.0), Color(1.0, 0.68, 0.4), 0.8)
	_light(d.Wq(Vector2(R.get_center().x + 8.0, vc), 4.0), Color(1.0, 0.3, 0.22), 0.7)
	_note("night market")


# --- the light wells --------------------------------------------------------------------------------

## A light well: tenements on its two v faces, and between them a courtyard market open to the sky (rows of stalls
## and carts round a lane, gates at both ends, lanterns criss-crossing overhead), to be seen from the deck above.
func _well(cell: Vector2i) -> void:
	var R: Rect2 = d.block_rect(cell)
	var fronts := _faces(R)
	for fi in 2:
		var face: Array = fronts[fi]
		var s := 5.2
		while s < R.size.x - 7.2:
			var wd := rng.randf_range(5.5, 8.0)
			if R.size.x - 5.2 - (s + wd) < 4.0:
				wd = R.size.x - 5.2 - s
			var storeys: int = [2, 3, 3][rng.randi() % 3]
			var key: String = SUMP_KEYS[rng.randi() % SUMP_KEYS.size()]
			var lot := _face_lot(R, face, s, s + wd, 6.0)
			# These face the court, not the street: their fronts look inward.
			var h: float = storeys * 2.8 + 0.3
			if _ok(lot, h + 0.3, true):
				_tenement(lot, h, -face[0], key, _own(lot.get_center()), true)
			s += wd + 0.15
	var vc := R.get_center().y
	var kinds := {"stall": 5, "cart": 3, "noodle": 2, "kiosk": 1}
	_row(Vector2(R.position.x + 1.4, vc - 2.6), Vector2(1, 0), R.size.x - 2.8, Vector2(0, 1), 2.4, kinds)
	_row(Vector2(R.position.x + 1.4, vc + 2.6), Vector2(1, 0), R.size.x - 2.8, Vector2(0, -1), 2.4, kinds)
	for side in [-1.0, 1.0]:
		var mouth := Vector2(R.position.x + 0.6 if side < 0.0 else R.end.x - 0.6, vc)
		if _ok(Rect2(mouth - Vector2(0.3, 3.0), Vector2(0.6, 6.0)), 5.0, true, -0.25):
			_kit(mouth, Vector2(side, 0.0), func(s) -> void: s._gate(5.0, false), 1.0)
	# Lanterns zig-zagging overhead from one row of tenements to the other.
	for k in 7:
		var u0 := R.position.x + 3.0 + k * 4.3
		var u1 := u0 + (2.2 if k % 2 == 0 else -2.2)
		_lanterns(Vector2(u0, R.position.y + 6.6), Vector2(u1, R.end.y - 6.6), 5.6)
	_light(d.Wq(R.get_center() - Vector2(8.0, 0.0), 5.0), Color(1.0, 0.7, 0.42), 0.9)
	_light(d.Wq(R.get_center() + Vector2(8.0, 0.0), 5.0), Color(1.0, 0.36, 0.24), 0.7)
	for cx in [R.position.x + 1.3, R.end.x - 1.3]:
		var spot := Vector2(cx, R.position.y + 7.4 if rng.randf() < 0.5 else R.end.y - 7.4)
		if _ok(Rect2(spot - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), 1.0, true):
			_brazier(spot)
	_note("well market")


# --- the outer streets --------------------------------------------------------------------------------

## The land outside the deck's footprint in 16 m lots on the grid: one structure (or none) per lot.
func _outer() -> void:
	var L := Plan.KILN_LAND
	for cu in range(-20, 19):
		for cv in range(-15, 14):
			var lot := Rect2(8.0 + 16.0 * cu, 8.0 + 16.0 * cv, 16.0, 16.0)
			var c := lot.get_center()
			# The layout's numbers: drawn for every lot, built or not.
			var roll := rng.randf()
			var jit := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			var size := Vector2(rng.randf_range(9.0, 14.0), rng.randf_range(9.0, 14.0))
			if pow(c.x / L.x, 2) + pow(c.y / L.y, 2) > 1.05 or d.under_deck(c):
				continue
			var shore: bool = pow(c.x / d.LOOP_A, 2) + pow(c.y / d.LOOP_B, 2) > 1.0
			var kind := ""
			if shore:
				kind = "empty" if roll < 0.3 else ("garage" if roll < 0.6 else ("yard" if roll < 0.8 else "workshop"))
			else:
				kind = "empty" if roll < 0.08 else ("garage" if roll < 0.24 else ("workshop" if roll < 0.4 else ("tower" if roll < 0.56 else "tenement")))
			if kind == "empty":
				continue
			size = size.min(Vector2(14.0, 14.0))
			var foot := Rect2(c + jit - size / 2.0, size)
			foot = foot.intersection(lot.grow(-1.0))
			var front := _front(foot)
			var r := _own(c)
			var done := false
			match kind:
				"tower":
					var h := r.randf_range(18.0, 30.0)
					if _ok(foot, h + 2.0):
						_tower(foot, h, front, r)
						done = true
					else:
						kind = "tenement"
				"garage", "workshop", "yard":
					pass
			if not done and kind == "tenement":
				var h := 2.9 * r.randi_range(3, 5) + 0.3
				for tries in 2:
					if _ok(foot, h + 1.5):
						_tenement(foot, h, front, OUTER_KEYS[r.randi() % OUTER_KEYS.size()], r, false)
						done = true
						break
					h = 2.9 * 2 + 0.3
				if not done:
					kind = "garage"
			if not done and kind == "workshop":
				if _ok(foot, 7.5):
					_tenement(foot, 6.1, front, ["facade16", "facade18", "facade17"][r.randi() % 3], r, false)
					done = true
				else:
					kind = "garage"
			if not done and kind == "garage":
				var g := foot.grow(-0.5)
				if _ok(g, 6.5):
					_garage(g, front, r)
					done = true
			if not done and kind == "yard":
				if _ok(foot, 3.0):
					_yard(foot, r)


## The face of a footprint toward the nearest street.
func _front(rect: Rect2) -> Vector2:
	var best := Vector2(0, 1)
	var best_f := INF
	for f in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var probe: Vector2 = rect.get_center() + f * (_span(rect, f) / 2.0 + 5.0)
		var v: float = d.field(probe)
		if v < best_f:
			best_f = v
			best = f
	return best


## A tower: a slab of facade up to 30 m, its ground floor of shopfronts, a big sign on the roof and a beacon.
func _tower(rect: Rect2, h: float, front: Vector2, r: RandomNumberGenerator) -> void:
	var key: String = ["facade11", "facade17", "facade7", "facade8", "facade13", "facade12"][r.randi() % 6]
	_tenement(rect, h, front, key, r, false)
	var c := rect.get_center()
	Props.post(d, "metal", d.Wq(c, h + 0.3), 0.08, 4.0, 4, MID)
	Props.box(d, "beacon", d.Wq(c, h + 4.4), Vector3(0.25, 0.25, 0.25), 0.0, MID, false, 0.0)
	_note("tower")


## A garage or workshop shed: corrugated walls, roller shutters (one half up on a lit bay), a lit sign, a car lift,
## drums and tyres on the forecourt.
func _garage(rect: Rect2, front: Vector2, r: RandomNumberGenerator) -> void:
	var c := rect.get_center()
	var s := Vector2(-front.y, front.x)
	var fw := _span(rect, s)
	var depth := _span(rect, front)
	var h := r.randf_range(4.5, 6.2)
	var body := Rect2(rect.position, rect.size)
	# The shed stands back from the street, leaving a forecourt 4 m deep.
	if absf(front.x) > 0.5:
		body = Rect2(Vector2(rect.position.x + (0.0 if front.x > 0.0 else 4.0), rect.position.y), Vector2(rect.size.x - 4.0, rect.size.y))
	else:
		body = Rect2(Vector2(rect.position.x, rect.position.y + (0.0 if front.y > 0.0 else 4.0)), Vector2(rect.size.x, rect.size.y - 4.0))
	var bc := body.get_center()
	var key: String = SHED_KEYS[r.randi() % SHED_KEYS.size()]
	_box(key, bc, 0.0, body.size.x, h, body.size.y, FAR, true, 4.0, "roof", 3.0)
	var fc := bc + front * (_span(body, front) / 2.0)
	var doors := clampi(int(fw / 4.2), 1, 3)
	var dw := fw / float(doors)
	var neon: int = r.randi() % w.NEON.size()
	for k in doors:
		var x := (float(k) - float(doors - 1) / 2.0) * dw
		var up := r.randf() < 0.4
		if up:
			_panel("kn_glow", fc + s * x + front * 0.03, 1.4, front, dw - 0.8, 2.8, MID)
			_panel("kn_shutter", fc + s * x + front * 0.06, 2.6, front, dw - 0.8, 1.0, MID)
			_light(d.Wq(fc + s * x + front * 2.0, 2.0), Color(1.0, 0.85, 0.6), 0.6)
		else:
			_panel("kn_shutter" if r.randf() < 0.6 else "kn_shutter2", fc + s * x + front * 0.04, 1.6, front, dw - 0.8, 3.2, MID)
	_fbox("sign%d" % neon, fc + front * 0.1, minf(h - 0.9, 3.6), fw * 0.6, 0.7, 0.14, front, MID)
	_light(d.Wq(fc + front * 2.5, 3.6), w.NEON[neon], 0.7)
	# Forecourt: a car lift, drums, a tyre stack.
	var yard := fc + front * 2.0
	if r.randf() < 0.5:
		for e in [-1.0, 1.0]:
			Props.post(d, "stall_paint%d" % [0, 2, 4][r.randi() % 3], d.Wq(yard + s * e * 1.4, d.Y_YARD), 0.12, 2.4, 6, NEAR)
		_fbox("metal", yard, 1.2, 3.0, 0.12, 1.6, front, NEAR)
	for k in r.randi_range(1, 4):
		var p := yard + s * r.randf_range(-fw / 2.0 + 0.6, fw / 2.0 - 0.6) + front * r.randf_range(-1.2, 1.2)
		if r.randf() < 0.6:
			Props.post(d, "rust", d.Wq(p, d.Y_YARD), 0.3, 0.9, 8, NEAR)
		else:
			Props.post(d, "kn_dark", d.Wq(p, d.Y_YARD), 0.36, 0.8, 8, NEAR)
	_note("garage")
	garages.append([fc, front])   # cast_sim.gd stands people in the forecourt (no RNG drawn here)


## A fenced yard: containers or scrap behind a low fence on posts, a floodlight.
func _yard(rect: Rect2, r: RandomNumberGenerator) -> void:
	var g := rect.grow(-0.5)
	var corners := [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var n := maxi(1, int(a.distance_to(b) / 3.0))
		for m in n + 1:
			Props.post(d, "metal", d.Wq(a.lerp(b, float(m) / float(n)), d.Y_YARD), 0.05, 2.0, 4, NEAR)
		Props.beam(d, "metal", d.Wq(a, 1.9), d.Wq(b, 1.9), 0.05, NEAR)
		Props.beam(d, "metal", d.Wq(a, 0.9), d.Wq(b, 0.9), 0.04, NEAR)
	var c := g.get_center()
	if r.randf() < 0.6:
		for k in r.randi_range(1, 3):
			var q := c + Vector2(r.randf_range(-2.5, 2.5), r.randf_range(-3.0, 3.0))
			var tall := 2.6 * r.randi_range(1, 2)
			var along_u := r.randf() < 0.5
			_box("box%d" % (r.randi() % 4), q, 0.0, 6.0 if along_u else 2.4, tall, 2.4 if along_u else 6.0, MID, true, 0.0)
	else:
		for k in r.randi_range(3, 6):
			var q := c + Vector2(r.randf_range(-3.5, 3.5), r.randf_range(-3.5, 3.5))
			var sz := Vector3(r.randf_range(0.8, 2.2), r.randf_range(0.5, 1.6), r.randf_range(0.8, 2.2))
			Props.box(d, "rust", d.Wq(q, sz.y / 2.0), sz, r.randf() * TAU, NEAR, true, 2.0)
	Props.post(d, "metal", d.Wq(g.position + Vector2(0.4, 0.4), 0.0), 0.08, 6.0, 4, MID)
	Props.box(d, "lamp_cool", d.Wq(g.position + Vector2(0.8, 0.8), 5.9), Vector3(0.5, 0.25, 0.5), 0.0, MID, false, 0.0)
	_light(d.Wq(g.position + Vector2(1.5, 1.5), 5.5), Color(0.75, 0.9, 1.0), 0.6)
	_note("yard")
