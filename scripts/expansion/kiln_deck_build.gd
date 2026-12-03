extends RefCounted
## The Midline's buildings (kiln_decks.gd calls `build`): on every Midline block that is not a light well or a helix.
## Under the Skyline a block is one podium from the Midline up to the Skyline's underside (it carries the deck's columns
## inside it); elsewhere a mid-rise of 6 to 20 storeys: one slab, a pair, or a tower on a podium. Each building's deck
## storey is a row of shopfront bays (`shopfront`: groundfloor.gd's fronts atlas, "gf_fronts", in bays with piers, a
## fascia, a lit sign strip on the lit bays, now and then an awning), its roof carries plant, tanks, masts and signs.
## Every choice comes from an RNG seeded from the block's position (kiln_decks.own), so nothing else moves.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")

const INSET := 1.5          # buildings stand this far in from the block's edge (the deck's columns sit 3 m in)
const GROUND := 4.2         # the deck storey (shopfronts)
const STOREY := 3.1
const FACADES := ["facade3", "facade7", "facade8", "facade10", "facade11", "facade12", "facade13", "facade14", "facade15",
	"facade16", "facade17", "facade18"]
## Front cells of groundfloor.gd's atlas for the Midline: shops, deli, noodle bar, clinic, capsule hotel, shutters, half
## shutter (repeats weight the draw).
const MID_FRONTS := [0, 1, 3, 4, 5, 0, 3, 7, 8, 9, 1]
const LIT := [0, 1, 2, 3, 4, 5, 6, 9]
const FRONT_W := 170
const FRONT_H := 128


static func build(d) -> void:
	for t: Vector2i in d.mid:
		if d.kind(t) != "block" or d.is_sky_helix(t):
			continue
		var r: Rect2 = d.rect_of(t)
		var c := r.get_center()
		var rng: RandomNumberGenerator = d.own(c, 11)
		var key: String = FACADES[rng.randi() % FACADES.size()]
		var base: float = Plan.MIDLINE + d.KERB_Y
		var lot := r.grow(-INSET)
		if d.sky.has(t):
			# A podium up to the Skyline: the deck's columns stand inside it.
			var top: float = Plan.SKYLINE - Plan.SLAB
			_block(d, key, lot, base, top, false)
			d.buildings.append({"level": 1, "rect": lot, "top": top})
			shopfront(d, lot, base, 3.4, MID_FRONTS, 3.4, [], rng)
			continue
		var parts: Array = []      # [Rect2, bottom, top]
		var layout := rng.randi() % 3
		if layout == 0:
			parts.append([lot, base, base + GROUND + STOREY * rng.randi_range(5, 19)])
		elif layout == 1:
			var along_u := rng.randf() < 0.5
			var gap := 2.0
			var a: Rect2
			var b: Rect2
			if along_u:
				var s := lot.size.x / 2.0 - gap / 2.0
				a = Rect2(lot.position, Vector2(s, lot.size.y))
				b = Rect2(lot.position + Vector2(s + gap, 0), Vector2(s, lot.size.y))
			else:
				var s := lot.size.y / 2.0 - gap / 2.0
				a = Rect2(lot.position, Vector2(lot.size.x, s))
				b = Rect2(lot.position + Vector2(0, s + gap), Vector2(lot.size.x, s))
			parts.append([a, base, base + GROUND + STOREY * rng.randi_range(5, 19)])
			parts.append([b, base, base + GROUND + STOREY * rng.randi_range(5, 19)])
		else:
			var pod := base + GROUND + STOREY * 2.0
			parts.append([lot, base, pod])
			var tw := lot.grow(-rng.randf_range(3.5, 6.0))
			tw.position += Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
			parts.append([tw, pod, pod + STOREY * rng.randi_range(6, 16)])
		var feet: Array = []
		for p in parts:
			var pr: Rect2 = p[0]
			_block(d, key, pr, p[1], p[2], true)
			_roof(d, pr, p[2], rng)
			if p[1] <= base + 0.01:
				feet.append(pr)
				d.buildings.append({"level": 1, "rect": pr, "top": p[2]})
		for pr: Rect2 in feet:
			shopfront(d, pr, base, 3.4, MID_FRONTS, 3.4, feet, rng)
		if rng.randf() < 0.55:
			_blade(d, feet[0], base, rng)


## A building block: facade walls (tile 5, storeys line up with the city's), roof on top if `roof`, solid.
static func _block(d, key: String, r: Rect2, y0: float, y1: float, roof: bool) -> void:
	var c := r.get_center()
	d.lbox(key, Vector3(c.x, (y0 + y1) / 2.0, c.y), Vector3(r.size.x, y1 - y0, r.size.y), d.FAR, true, 5.0,
		"roof" if roof else "", 3.0)


## Rooftop plant: units, a water tank on legs, a mast, and now and then a lit sign along an edge.
static func _roof(d, r: Rect2, y: float, rng: RandomNumberGenerator) -> void:
	# A parapet with an overhanging coping all round (the roof pass, 1 Dec 2026: the roofs ended in a bare edge).
	var c := r.get_center()
	for e in [-1.0, 1.0]:
		d.lbox("concrete", Vector3(c.x + e * (r.size.x / 2.0 - 0.12), y + 0.4, c.y), Vector3(0.24, 0.8, r.size.y), d.MIDT, false, 2.0)
		d.lbox("concrete", Vector3(c.x, y + 0.4, c.y + e * (r.size.y / 2.0 - 0.12)), Vector3(r.size.x - 0.48, 0.8, 0.24), d.MIDT, false, 2.0)
		d.lbox("rf_coping", Vector3(c.x + e * (r.size.x / 2.0 - 0.1), y + 0.84, c.y), Vector3(0.4, 0.08, r.size.y + 0.08), d.MIDT, false, 2.0)
		d.lbox("rf_coping", Vector3(c.x, y + 0.84, c.y + e * (r.size.y / 2.0 - 0.1)), Vector3(r.size.x - 0.6, 0.08, 0.4), d.MIDT, false, 2.0)
	# Plant units, then a tank and a mast: each keeps 0.6 m clear of what already stands on this roof, or is left out
	# (detail pass round 2, 1 Dec 2026: units stood in one another). The numbers are drawn either way.
	var taken: Array[Rect2] = []
	var free := func(foot: Rect2) -> bool:
		for o: Rect2 in taken:
			if o.grow(0.6).intersects(foot):
				return false
		taken.append(foot)
		return true
	for k in rng.randi_range(1, 3):
		var s := Vector3(rng.randf_range(1.5, 4.0), rng.randf_range(1.0, 2.2), rng.randf_range(1.5, 3.5))
		var p := Vector2(rng.randf_range(r.position.x + s.x, r.end.x - s.x), rng.randf_range(r.position.y + s.z, r.end.y - s.z))
		if not free.call(Rect2(p.x - s.x / 2.0, p.y - s.z / 2.0, s.x, s.z)):
			continue
		d.lbox("metal", Vector3(p.x, y + s.y / 2.0, p.y), s, d.MIDT)
		d.lbox("rf_coping", Vector3(p.x, y + s.y + 0.04, p.y), Vector3(s.x + 0.1, 0.08, s.z + 0.1), d.MIDT, false, 2.0)
		d.lbox("concrete", Vector3(p.x, y + 0.06, p.y), Vector3(s.x + 0.3, 0.12, s.z + 0.3), d.MIDT, false, 2.0)
	if rng.randf() < 0.6:
		var p := Vector2(rng.randf_range(r.position.x + 3.0, r.end.x - 3.0), rng.randf_range(r.position.y + 3.0, r.end.y - 3.0))
		if not free.call(Rect2(p.x - 1.7, p.y - 1.7, 3.4, 3.4)):
			p = Vector2(INF, INF)
		for o in ([] if is_inf(p.x) else [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]):
			Props.beam(d, "metal", d.wp(Vector3(p.x + o.x * 1.1, y, p.y + o.y * 1.1)), d.wp(Vector3(p.x + o.x * 1.1, y + 2.0, p.y + o.y * 1.1)), 0.15, d.NEAR)
		if not is_inf(p.x):
			Props.cyl(d, "kd_rust", d.wp(Vector3(p.x, y + 2.0, p.y)), 1.6, 2.6, 10, d.MIDT, 4.0, 3.0, "metal", 0.5)
	if rng.randf() < 0.35:
		var p := Vector2(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
		var tall := rng.randf_range(5.0, 11.0)
		if free.call(Rect2(p.x - 0.3, p.y - 0.3, 0.6, 0.6)):
			Props.post(d, "metal", d.wp(Vector3(p.x, y, p.y)), 0.12, tall, 6, d.MIDT)
			d.lbox("beacon", Vector3(p.x, y + tall + 0.2, p.y), Vector3(0.35, 0.35, 0.35), d.MIDT, false, 0.0)
	if rng.randf() < 0.4:
		var along_u := rng.randf() < 0.5
		var tone: int = [0, 2, 3, 4][rng.randi() % 4]
		var ln := (r.size.x if along_u else r.size.y) * rng.randf_range(0.4, 0.7)
		var h := rng.randf_range(1.2, 2.2)
		# Stood 0.62 m in (detail round 3: at 0.4 the parapet's coping, 0.4 m wide, ran through the sign's foot).
		var at := Vector3(r.get_center().x, y + h / 2.0 + 0.3, r.position.y + 0.62) if along_u else \
			Vector3(r.position.x + 0.62, y + h / 2.0 + 0.3, r.get_center().y)
		# A worn lightbox with script (island "sign"), not a bare slab of neon (30 Nov palette).
		var acc: Array = accent(d, "sign", tone, at)
		d.lbox(acc[0], at, Vector3(ln, h, 0.25) if along_u else Vector3(0.25, h, ln), d.MIDT, false, 0.0)
		d.light_at(d.wp(at + Vector3(0, 0, -2.0) if along_u else at + Vector3(-2.0, 0, 0)), acc[1], 0.7)


## The decks' accent (2 Dec 2026, the detail pass; "one accent per district": the Midline cyan and white, the Skyline
## white): a sign, blade or tube drawn in colour `tone` is shown cyan (two in three, by a hash of where it is) or a
## cold white, keeping the drawn tone's texture so the signs still differ. No random numbers. [material key, light].
const ACCENTS := {"cyan": Color(0.3, 0.82, 0.95), "white": Color(0.88, 0.9, 0.92)}


static func accent(d, base: String, tone: int, at: Vector3) -> Array:
	var h := absi(hash(Vector3i(roundi(at.x * 4.0), roundi(at.y * 4.0), roundi(at.z * 4.0))))
	var acc := "cyan" if h % 3 != 0 else "white"
	var key := "kd_%s%d_%s" % [base, tone, acc]
	var isl = d.island
	if not isl.defs.has(key):
		var src: Dictionary = isl.defs["lamp_cool" if base == "tube" else base + "%d" % tone]
		var tint: Color = ACCENTS[acc]
		isl._def(key, src["tex"], src["emission"], tint.darkened(0.1) if base == "tube" else tint)
	return [key, ACCENTS[acc]]


## A tall blade sign hung off one face: a lit box of script on a steel frame.
static func _blade(d, r: Rect2, base: float, rng: RandomNumberGenerator) -> void:
	var side := rng.randi() % 4
	var n: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][side]
	var c := r.get_center()
	var off: float = (r.size.y if n.y != 0 else r.size.x) / 2.0
	var along := rng.randf_range(-0.3, 0.3) * (r.size.x if n.y != 0 else r.size.y)
	var p: Vector2 = c + n * (off + 0.7) + (Vector2(along, 0) if n.y != 0 else Vector2(0, along))
	var h := rng.randf_range(4.0, 8.0)
	var y := base + 5.5 + h / 2.0
	var tone: int = [0, 1, 3, 4][rng.randi() % 4]
	var size := Vector3(0.3, h, 1.2) if n.y != 0 else Vector3(1.2, h, 0.3)
	d.lbox("metal", Vector3(p.x, y, p.y), size * Vector3(1.0, 1.04, 1.0) + Vector3(0.1, 0, 0.1) * Vector3(absf(n.x), 0, absf(n.y)), d.MIDT)
	# The lit face stands 2 cm proud of the frame on both broad sides (2 Dec 2026: they were flush and z-fought).
	var face := size * Vector3(1.0, 0.94, 1.0) + (Vector3(0.04, 0, 0) if n.y != 0 else Vector3(0, 0, 0.04))
	# The face is a worn blade lightbox with script (stalls' "stall_vsign", 30 Nov palette), not bare neon.
	var acc: Array = accent(d, "stall_vsign", tone, Vector3(p.x, y, p.y))
	d.lbox(acc[0], Vector3(p.x + n.x * 0.08, y, p.y + n.y * 0.08), face, d.MIDT, false, 0.0)
	d.light_at(d.wp(Vector3(p.x + n.x * 2.0, y, p.y + n.y * 2.0)), acc[1], 0.8)


## The deck storey of a building with footprint r: bays of shopfront along each face, `height` tall from y0, about
## `bay` wide, fronts drawn from `fronts`; faces looking at another of `others` within 3 m are left plain.
static func shopfront(d, r: Rect2, y0: float, height: float, fronts: Array, bay: float, others: Array,
		rng: RandomNumberGenerator) -> void:
	var faces := [[Vector2(0, -1), r.size.x], [Vector2(1, 0), r.size.y], [Vector2(0, 1), r.size.x], [Vector2(-1, 0), r.size.y]]
	var c := r.get_center()
	for f in faces:
		var n: Vector2 = f[0]
		var len: float = f[1]
		var mid: Vector2 = c + n * ((r.size.y if n.y != 0 else r.size.x) / 2.0)
		var facing_other := false
		for o: Rect2 in others:
			if o != r and o.grow(0.1).has_point(mid + n * 2.5):
				facing_other = true
		if facing_other:
			continue
		var right := Vector2(n.y, -n.x)
		var start := mid - right * len / 2.0
		var nb := maxi(1, roundi(len / bay))
		var bw := len / float(nb)
		var y1 := y0 + height
		var lit_any := false
		for k in nb:
			var h := absi(hash(Vector3i(roundi(start.x * 10.0), roundi(start.y * 10.0), k)))
			var cell: int = fronts[h % fronts.size()]
			var cx := 1 + (cell % 3) * FRONT_W
			var cy := (cell / 3) * FRONT_H
			var u0 := float(cx + 1) / 512.0
			var u1 := float(cx + FRONT_W - 1) / 512.0
			var v0 := float(cy + 1) / 512.0
			var v1 := float(cy + FRONT_H - 1) / 512.0
			var a := start + right * (bw * k + 0.15) + n * 0.06
			var b := start + right * (bw * (k + 1) - 0.15) + n * 0.06
			d.lquad("gf_fronts", [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)],
				[Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)], Vector3(n.x, 0, n.y), d.MIDT)
			var lit: bool = cell in LIT
			lit_any = lit_any or lit
			# Pier at the bay's left edge.
			var pp := start + right * (bw * k) + n * 0.12
			d.lbox("metal", Vector3(pp.x, (y0 + y1) / 2.0, pp.y), Vector3(0.3 if n.y != 0 else 0.24, y1 - y0, 0.24 if n.y != 0 else 0.3), d.NEAR)
			var bm := start + right * (bw * (k + 0.5))
			if lit and h % 3 != 0:
				var neon: String = accent(d, "tube", [0, 1, 2, 3, 4][(h / 7) % 5], Vector3(bm.x, y1, bm.y))[0]
				var sp := bm + n * 0.32
				var sw := bw * 0.7
				d.lbox(neon, Vector3(sp.x, y1 + 0.3, sp.y), Vector3(sw, 0.14, 0.05) if n.y != 0 else Vector3(0.05, 0.14, sw), d.NEAR, false, 0.0)
			if h % 5 == 0:
				var ap := bm + n * 0.75
				d.lbox("kd_rust" if h % 2 == 0 else "metal", Vector3(ap.x, y1 - 0.25, ap.y),
					Vector3(bw - 0.3, 0.08, 1.3) if n.y != 0 else Vector3(1.3, 0.08, bw - 0.3), d.NEAR)
		# The fascia over the bays.
		var fm := mid + n * 0.22
		d.lbox("metal", Vector3(fm.x, y1 + 0.3, fm.y), Vector3(len, 0.6, 0.3) if n.y != 0 else Vector3(0.3, 0.6, len), d.MIDT)
		if lit_any:
			d.light_at(d.wp(Vector3(mid.x + n.x * 2.6, y0 + 2.2, mid.y + n.y * 2.6)), d.WARM[absi(hash(mid)) % d.WARM.size()], 0.6)
