extends Node3D
## Raised and sloped roads, built from the route table in all(): the expressway
## ring round the island and the slip roads that climb to it. A new raised road
## (a hill road, an upper city level) is one more entry in that table.
##
## Each route is a smooth centreline through its control points (centripetal
## Catmull-Rom, so uneven spacing does not overshoot), cut into cross-sections
## every SAMPLE metres. A cross-section is a centre, a level `right` vector and
## a half width; the deck, barriers, markings, pylons, lamps and collision are
## all made from those. Geometry is merged into one mesh per material per
## SEGMENT cross-sections, each segment with one trimesh collision body.
##
## plan() works out the geometry only, so the island can ask where a road
## crosses its seawall while it builds; build() makes the meshes afterwards,
## once the island's materials and light pool exist.
##
## Cars are tuned for grades up to about 10% (see car.gd): keep slopes under that.
##
## The ring was rebuilt as a 3+3 highway on 30 Nov 2026 (the world expansion). The slip roads
## and the Heights causeway that join it keep their old line up to where they come near the new
## ring (`_splice`): they are planned against the old ring (LEGACY_RING) exactly as before, and
## only their last stretch is drawn again to meet the new one, so nothing on the ground moves.
## The new highways (scripts/expansion/highways.gd) use `diverge`, `grade` and the lane layout.

const SAMPLE := 3.0          # metres between cross-sections
const SEGMENT := 24          # cross-sections per mesh and collision chunk
const BARRIER_H := 0.9       # barrier height above the deck
const BARRIER_W := 0.5
const SLAB := 0.8            # deck thickness
const SKIRT := 4.0           # lower than this, the deck's sides run down to the ground
const EASE := 18.0           # length of the rounded start and end of a climb
const MERGE_LENGTH := 60.0   # how far a slip road runs alongside before it has tapered away
const OVERLAP := 0.05        # a merging deck tucks this far under the edge of the one it joins
const HASH := 16.0           # cell size of the lookup grid for deck queries
const LAMP_UP := 6.0
const BANK_K := 20.0         # radians of bank per unit of curvature (1 / radius): a 175 m bend gets the full bank
const BANK_SMOOTH := 6       # sections either side, averaged twice: the bank eases in and out over about 75 m
                             # (3 until the road audit, 2 Dec 2026: the outer lanes' rise and fall where the bank changed
                             # launched a car over 44-46 m/s; now over 55, the fastest car does 50)
const BANK_GAP := 110.0     # flat stretches nearer than this along a route are joined (no bank hump between them)
const BANK_EASE := 55.0      # metres over which the bank eases to nothing toward a flat stretch (was BANK_TAPER, 30)
const BANK_TAPER := 30.0     # metres over which the bank fades to nothing beside a flat stretch
const TOWER_FLAT := 45.0     # no bank this close to a cable-stayed tower
const MERGE_FLAT := 6        # sections kept flat before and after where a slip road runs alongside
const FILL := 3.0            # a "ground" road rests on embankment up to this high; higher, it is a bridge
const SINK := 0.08           # graded ground lies this far under a road surface it carries
const MARGIN := 4.5          # graded ground stays at road level this far beyond the edge
const SHOULDER := 14.0       # then eases back to the natural ground over this
const BURY := 1.0            # sides of a graded road run this far into the ground
const EXTEND := 3            # sections of raised deck graded flush beyond each end of a graded run
const TAPER := 3             # sections over which the sink eases to nothing beside raised deck
const MIN_RUN := 4           # graded runs shorter than this are left raised
const RIM := 1.5             # width of the coping along the top of a banked channel
const VCURVE := 40.0         # a "grade" route rounds each change of grade over this length
const SPLICE_MARGIN := 3.0   # an old slip road keeps its line until its edge comes this close to the new ring's
const SPLICE_LEAD := 6       # sections handed back before that, so the redrawn tail has room to bend
const SPLICE_CREST := 62.0   # m/s: a spliced tail's crest is gentle enough to hold a car at this speed
const RUN_CREST := 58.0      # m/s: `round_runs` crests between two runs hold a car at this speed (_bridge_runs)
const RUN_SAG := 30.0
const JOIN_LEAD := 14.0     # join_half: metres along the met route's heading the last span runs straight
const SPLICE_SHIFT := 14     # the merge run may start up to this many sections further along the ring for that
const BENT_HALF := 7.0       # decks wider than twice this stand on two columns, not one
const PIER := 1.8            # column size
const STRADDLE_REACH := 22.0 # how far out a straddling bent may set its legs beyond the deck's edge
const STRADDLE_CLEAR := 1.5  # legs stand this far clear of the edge (barrier included) of a deck below
const STREET_PAD := 3.5      # and this far beyond a district street's carriageway (its kerb strip and some)
const Heights := preload("res://scripts/heights.gd")
const Highways := preload("res://scripts/expansion/highways.gd")
const KilnRoutes := preload("res://scripts/expansion/kiln_routes.gd")
const SouthRoutes := preload("res://scripts/expansion/south_routes.gd")
const Plan := preload("res://scripts/expansion/plan.gd")

# Made by rounding a polygon's corners (radii 115 to 260 m; the harbour bridge is the straight
# through its towers): corners (-196, -240) R170, (159, -240) R115, (296.5, 8.6) R260, (297, 262) R115,
# (40, 262) R160, (-90, 302) R180, (-262, 160) R190, (-244, -50) R200.
const RING_POINTS := [
	Vector3(-228.4, 14, -111.6), Vector3(-221.5, 14, -133.0), Vector3(-211.8, 14, -153.3), Vector3(-199.5, 14, -172.1),
	Vector3(-184.8, 14, -189.2), Vector3(-168.1, 14, -204.1), Vector3(-149.4, 14, -216.7), Vector3(-129.3, 14, -226.8),
	Vector3(-108.1, 14, -234.1), Vector3(-86.0, 14, -238.5), Vector3(-63.6, 14, -240.0), Vector3(-12.0, 14, -240.0),
	Vector3(39.6, 14, -240.0), Vector3(91.2, 14, -240.0), Vector3(115.5, 14, -237.4), Vector3(138.7, 14, -229.7),
	Vector3(159.8, 14, -217.3), Vector3(177.8, 14, -200.7), Vector3(191.8, 14, -180.7), Vector3(215.9, 14, -137.1),
	Vector3(240.0, 14, -93.5), Vector3(264.2, 14, -49.9), Vector3(275.6, 14, -26.4), Vector3(284.7, 14, -1.9),
	Vector3(291.3, 14, 23.5), Vector3(295.3, 14, 49.3), Vector3(296.6, 14, 75.4), Vector3(296.7, 14, 111.1),
	Vector3(296.8, 14, 146.8), Vector3(294.6, 14, 169.2), Vector3(288.1, 14, 190.9), Vector3(277.5, 14, 210.8),
	Vector3(263.2, 14, 228.2), Vector3(245.7, 14, 242.6), Vector3(225.8, 14, 253.2), Vector3(204.2, 14, 259.8),
	Vector3(181.8, 14, 262.0), Vector3(122.9, 14, 262.0), Vector3(64.1, 14, 262.0), Vector3(40.3, 14, 263.8),
	Vector3(17.0, 14, 269.1), Vector3(2.7, 14, 273.5), Vector3(-18.9, 14, 278.7), Vector3(-41.0, 14, 281.2),
	Vector3(-63.2, 14, 281.0), Vector3(-85.2, 14, 278.0), Vector3(-106.7, 14, 272.3), Vector3(-127.4, 14, 264.1),
	Vector3(-146.8, 14, 253.3), Vector3(-164.8, 14, 240.2), Vector3(-185.1, 14, 223.4), Vector3(-201.9, 14, 207.8),
	Vector3(-216.7, 14, 190.3), Vector3(-229.2, 14, 171.1), Vector3(-239.4, 14, 150.5), Vector3(-247.0, 14, 128.9),
	Vector3(-251.9, 14, 106.5), Vector3(-254.1, 14, 83.6), Vector3(-253.5, 14, 60.7), Vector3(-249.4, 14, 13.4),
	Vector3(-245.4, 14, -33.8), Vector3(-243.4, 14, -49.9), Vector3(-240.0, 14, -65.7),
]

## The ring as it was until 30 Nov 2026: 11 m, 2+2 lanes, about 20 m off the coast. Planned only
## so the routes that joined it (`legacy`) keep their old line exactly (see `_splice`); never built.
const LEGACY_RING := {
	"name": "ring", "width": 11.0, "closed": true, "lanes": 4,
	"points": [
		Vector3(-100, 14, -224), Vector3(0, 14, -228), Vector3(100, 14, -228), Vector3(160, 14, -218),
		Vector3(196.7, 14, -152), Vector3(233.3, 14, -86), Vector3(270, 14, -20), Vector3(282, 14, 50),
		Vector3(282, 14, 120), Vector3(268, 14, 190), Vector3(230, 14, 236), Vector3(170, 14, 250),
		Vector3(60, 14, 250), Vector3(-20, 14, 256), Vector3(-70, 14, 280), Vector3(-120, 14, 268),
		Vector3(-170, 14, 232), Vector3(-218, 14, 190), Vector3(-248, 14, 130), Vector3(-250, 14, 40),
		Vector3(-246, 14, -50), Vector3(-230, 14, -110), Vector3(-190, 14, -170), Vector3(-150, 14, -208),
	],
}


## The route table.
## name:    how other routes refer to it (merge)
## width:   drivable width in metres; the barriers stand outside it
## points:  control points, Vector3; y is the deck height
## closed:  joins the last point back to the first
## lanes:   lane count: dashed lines between lanes, solid down the middle when 4 or more
## climb:   spread the height between the first point and the top (the last point, or
##          where the merge starts) into one even grade, eased in and out; other points'
##          y are ignored. Put the first point just under the ground (-0.08) so the
##          foot meets the street flush.
## foot_flat: (a climb) metres the deck stays at the foot's height before the climb starts (the slip roads: the
##          waterfront crosses their feet at street level).
## eases:   (a climb) [foot, top] rounding lengths instead of EASE at both ends (`_ease2`).
## vsmooth: {len, from, to}: heights between those control points become their running mean over len metres.
## edge_land: a side's barrier starts only where that edge has left the land, not the middle.
## merge:   name of an earlier route this one runs into. The last point is moved beside
##          that route's nearest edge, then the deck runs alongside it and tapers to
##          nothing over MERGE_LENGTH (or `taper`); the barriers between the two are left out.
## diverge: the mirror of merge: name of an earlier route this one leaves. The first point is
##          moved beside that route's nearest edge; before it the deck grows out of that edge
##          from nothing over `taper` metres, running alongside; then it peels away.
## taper:   metres a merge or diverge runs alongside (default MERGE_LENGTH).
## grade:   heights from the control points' y (NAN: no say), straight in distance between
##          them and rounded over VCURVE at each change of grade; where the route runs
##          alongside another (merge, diverge) it takes that route's height exactly.
## lane_w:  lane width; with it the lanes are laid out from the middle (a `median` gap, default
##          0, split by two solid lines) and the rest of the width is the verge outside the edge
##          lines. Without it the lanes share the width evenly (the slip roads).
## legacy:  the route joined the old ring: planned against LEGACY_RING, then spliced onto the new one.
## pylons:  metres between supports (0: none)
## pylon_phase: metres along the route the supports' spacing is shifted by (the Crown's ramps put theirs mid-block,
##          out of the crossings under them)
## lamps:   metres between street lamps, which alternate sides (0: none)
## light:   "cool" or "warm" lamps
## neon:    index into World.NEON: the colour the barrier-top stripe is faintly tinted toward (island.gd "road_stripe")
## towers:  Vector2 (x, z) points where a cable-stayed tower straddles the deck
## bank:    degrees of tilt into the bends at most (0 or absent: the deck stays level). The
##          tilt follows the centreline's curvature, is smoothed, and is forced flat near
##          towers and wherever another route merges in, so slip roads still meet it cleanly.
## widths:  per control point widths, overriding `width` (wider decks in hairpins).
## ground:  the road lies on a terrain (terrain.gd): grade() cuts and fills the ground to it
##          wherever that is land, and the road no more than `fill` (default FILL) above it, and
##          there the graded ground carries the cars (the surface is drawn but not solid),
##          the sides run into the ground and there are no pylons. Elsewhere it stays a
##          raised deck. Call grade() after plan() and before the terrain is built.
## shoulder: metres over which graded ground eases back to natural (default SHOULDER).
## barriers: "both" (default), "left", "right" or "none".
## barrier_h: barrier height (default BARRIER_H).
## gaps:    [Vector2 (x, z), radius] pairs: no barriers within radius of each point.
## surface: material key of the road surface (default "road").
## banks:   Vector2(rise, run): a trapezoid channel instead of a road. The width is the
##          flat floor; banks rise `rise` over `run` metres each side, topped by a RIM
##          coping in material `rim` (default "concrete"), banks in `bank` (default the
##          surface). Banks are solid; no barriers or markings. Lamps stand on the coping.
## clear_of: [Vector2 (x, z), radius] pairs: no column stands within radius of a point (piece 3: the boats'
##          loops on the south sea, so the bents there are left out and the deck spans over them).
## terrain: which terrain grades this "ground" route: grade(terrain, key) takes only the routes whose
##          `terrain` is key ("" by default: the Heights' routes).
## one_way: (4 Dec 2026, the junctions) every lane runs the route's own way (s increasing); with `lane_w` the
##          lanes sit side by side about `lane_shift` (metres right of the centre line), dashed between, solid edges.
## join_half: {"route": name, "at": "end" | "start", "side": 1 | -1}: this route's last ("end") or first ("start")
##          control point is put on the middle of one half (side 1 right, -1 left) of that route's first cross-section,
##          with a point JOIN_LEAD metres back along its heading, so a one-way ramp half the width meets one side of a
##          two-way highway's start edge to edge (the ramps off and on at a junction). That route must come earlier.
## open_ends: a "ground" route's graded runs are stamped with no round caps (terrain.gd `open_ends`), so
##          the ground past a run's end, under the deck it carries on as, keeps its own (lower) level.
static func all() -> Array:
	return [
		{
			# 3+3 lanes (plan.gd HW_WIDTH, HW_LANES), clockwise from the north-west, about 25 m off the
			# coast; long sweeping bends. The straight from (166, -228) to (280, -24) is the harbour
			# bridge. The east bridge to the Saltflats leaves the east side (highways.gd).
			"name": "ring", "width": Plan.HW_WIDTH, "closed": true, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1, "bank": 7.0,
			"points": RING_POINTS,
			"towers": [Vector2(205.0, -157.0), Vector2(242.0, -90.0)],
		},
		{
			# Up the street at x = 56, out over the water, west along the north shore.
			"name": "north ramp", "width": 8.0, "legacy": true, "lanes": 2, "climb": true, "merge": "ring", "foot_flat": 16.7, "edge_land": true,
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(56, -0.08, -146), Vector3(56, 0, -168), Vector3(54, 0, -188), Vector3(44, 0, -203),
				Vector3(24, 0, -210), Vector3(-10, 0, -214), Vector3(-62, 14, -218),
			],
		},
		{
			# Out of the street at z = -112 across the harbour, joining south of the bridge.
			"name": "harbour ramp", "width": 8.0, "legacy": true, "lanes": 2, "climb": true, "merge": "ring", "foot_flat": 18.1, "edge_land": true,
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(144, -0.08, -112), Vector3(172, 0, -112), Vector3(196, 0, -108), Vector3(212, 0, -96),
				Vector3(222, 0, -80), Vector3(236, 0, -56), Vector3(250, 0, -28), Vector3(262, 0, 0),
				Vector3(267, 14, 20),
			],
		},
		{
			# Down the street at x = 140, then west along the south shore.
			"name": "south ramp", "width": 8.0, "legacy": true, "lanes": 2, "climb": true, "merge": "ring", "foot_flat": 23.4, "edge_land": true,
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(140, -0.08, 198), Vector3(140, 0, 206), Vector3(140, 0, 216), Vector3(138.5, 0, 223.7),
				Vector3(134.1, 0, 230.1), Vector3(127.7, 0, 234.5), Vector3(120, 0, 236), Vector3(100, 0, 237),
				Vector3(60, 0, 239), Vector3(20, 0, 241), Vector3(-5, 14, 246),
			],
		},
		{
			# Out of the street at z = -56, then south along the west shore.
			"name": "west ramp", "width": 8.0, "legacy": true, "lanes": 2, "climb": true, "merge": "ring", "foot_flat": 20.2, "edge_land": true,
			"pylons": 25.0, "lamps": 24.0, "light": "warm", "neon": 2,
			"points": [
				Vector3(-172, -0.08, -56), Vector3(-190, 0, -56), Vector3(-202, 0, -52), Vector3(-210, 0, -42),
				Vector3(-213, 0, -28), Vector3(-214, 0, -10), Vector3(-220, 0, 25), Vector3(-232, 0, 55),
				Vector3(-240, 14, 85),
			],
		},
		{
			# The Crown's upper level (upper.gd): up the street at x = 112 from the north,
			# onto the deck's crossing at z = 84 (its north edge is at z = 77). 9% at most.
			"name": "crown north ramp", "width": 7.4, "lanes": 2, "climb": true, "eases": [14.0, 34.0],
			# Supports mid-block (z = -14, 14, 42, 70), never in a crossing under the ramp.
			"pylons": 28.0, "pylon_phase": 5.0, "lamps": 24.0, "light": "cool", "neon": 1,
			"points": [Vector3(112, -0.08, -75), Vector3(112, 12, 77)],
		},
		{
			# Up the street at z = 168 from the west, onto the deck's crossing at x = 112.
			"name": "crown west ramp", "width": 7.4, "lanes": 2, "climb": true, "eases": [14.0, 34.0],
			# Supports mid-block (x = 14, 42, 70, 98), never in a crossing under the ramp.
			"pylons": 28.0, "pylon_phase": 5.0, "lamps": 24.0, "light": "cool", "neon": 1,
			"points": [Vector3(-47, -0.08, 168), Vector3(105, 12, 168)],
		},
		_legacy(Heights.road()),   # the causeway off the ring and the switchback up the Heights
		Heights.channel(),    # the flood channel down the Heights' valley
		Heights.dam_road(),   # across the top of the Heights' dam
	] + Highways.routes() + Highways.kiln_routes() + Highways.kiln_ramps() + KilnRoutes.routes() + SouthRoutes.routes()   # the east bridge, the Knot and their ramps, the north bridge, the kiln link and the causeway (expansion/highways.gd); Kiln's helix ramps (kiln_routes.gd); the south spur, the south arterial and the Downs road (south_routes.gd)


static func _legacy(spec: Dictionary) -> Dictionary:
	spec["legacy"] = true
	return spec


var w                        # the world
var island                   # island.gd, for its materials, land map and light pool
var routes: Array = []       # one Dictionary per route, see _plan_route
var grid := {}               # Vector2i -> Array of [route index, cross-section index]
var segments: Array = []     # {"batches", "faces", "body", "mats", "centre"}
var keep_clear: Array[Callable] = []   # more places (Vector3 -> bool) where nothing is parked: avenues.gd's islands and park
var legacy := {}             # the old ring, planned for _splice only
var streets_known := false   # the supports have been planned clear of the districts' streets (_settle_pylons)
var kiln_cols: Array = []    # plan.gd's Kiln deck column spots, read once (`_kiln`)


# --- planning: geometry only ------------------------------------------------------

func plan(world) -> void:
	w = world
	legacy = _plan_route(LEGACY_RING)
	for spec in all():
		routes.append(_splice(spec) if spec.get("legacy", false) else _plan_route(spec))
	_join_ends()
	for r in routes:
		_bank(r)
	for i in routes.size():
		_index(i)
	for i in routes.size():
		_find_openings(i)
	for r in routes:
		_bare(r)
	for i in routes.size():
		_plan_pylons(i)


## Where one route carries on end to end from another (the same point, the same width), both took a one-sided
## heading for their end cross-sections, a few tenths of a degree apart: across a 25 m deck that left a crack of a few
## centimetres on one side and the ends of the barriers poking into the lane on the other (road audit round 2, the
## arterial stub's join to the east bridge). Both now use the heading through the join.
func _join_ends() -> void:
	for a in routes:
		if a["closed"]:
			continue
		var pa: PackedVector3Array = a["pos"]
		var na := pa.size()
		for b in routes:
			if b == a or b["closed"]:
				continue
			var pb: PackedVector3Array = b["pos"]
			if pa[na - 1].distance_to(pb[0]) > 0.01 or absf(float(a["half"][na - 1]) - float(b["half"][0])) > 0.01:
				continue
			var t := Vector3(pb[1].x - pa[na - 2].x, 0.0, pb[1].z - pa[na - 2].z).normalized()
			var rt := Vector3(-t.z, 0.0, t.x)
			if rt.dot(a["right"][na - 1]) < 0.9:
				continue
			var ra: PackedVector3Array = a["right"]
			var rb: PackedVector3Array = b["right"]
			ra[na - 1] = rt
			rb[0] = rt
			a["right"] = ra
			b["right"] = rb


func route(route_name: String) -> Dictionary:
	for r in routes:
		if r["name"] == route_name:
			return r
	return {}


## Cross-section count, and the index after k (wrapping on a closed route; -1 at the end).
func _next(r: Dictionary, k: int) -> int:
	var n: int = (r["pos"] as PackedVector3Array).size()
	if k + 1 < n:
		return k + 1
	return 0 if r["closed"] else -1


## Plans one route. `target` stands in for the route named by `merge` (the old ring, for _splice).
func _plan_route(spec: Dictionary, target := {}) -> Dictionary:
	var pts: Array[Vector3] = []
	for p in spec["points"]:
		pts.append(p)
	var widths: Array[float] = []
	for p in pts:
		widths.append(spec["width"])
	if spec.has("widths"):
		for i in pts.size():
			widths[i] = spec["widths"][i]
	if spec.has("join_half"):
		_join_half(spec, pts, widths)
	var own := 0                        # first control point of the route's own (after a diverge's run)
	if spec.has("diverge"):
		own = _add_diverge(spec, pts, widths)
	var top := pts.size() - 1           # control point where a climb levels out
	if spec.has("merge"):
		top = _add_merge(spec, pts, widths, target)
	var climb: bool = spec.get("climb", false)
	var graded: bool = spec.get("grade", false)
	var y0 := pts[0].y
	var y1 := pts[top].y
	var heights: Array[float] = []
	if climb:
		# Level the points the climb replaces, so they do not bend the curve beyond it.
		for i in top:
			pts[i].y = y1
	if graded:
		# Heights come from the profile; the curve itself is laid out flat, so distances are level ones.
		for i in pts.size():
			heights.append(pts[i].y)
			pts[i].y = 0.0
	var closed: bool = spec.get("closed", false)
	var line := _spline(pts, widths, closed, float(spec.get("sample", SAMPLE)))
	var pos: PackedVector3Array = line["pos"]
	var dist: PackedFloat32Array = line["s"]
	if climb:
		var s_top: float = (line["at"] as PackedFloat32Array)[top]
		# `foot_flat` (road audit round 3): the whole climb starts that many metres later, the deck held at the
		# foot's height (under the street) until then. `eases` [foot, top]: the two roundings' lengths.
		var flat: float = spec.get("foot_flat", 0.0)
		var eases: Array = spec.get("eases", [])
		for k in pos.size():
			if dist[k] <= s_top:
				var u := maxf(dist[k] - flat, 0.0) / s_top
				if eases.is_empty():
					pos[k].y = y0 + (y1 - y0) * _ease(u, minf(EASE / s_top, 0.5))
				else:
					pos[k].y = y0 + (y1 - y0) * _ease2(u, minf(float(eases[0]) / s_top, 0.45), minf(float(eases[1]) / s_top, 0.45))
	if spec.has("vsmooth"):
		_vsmooth(pos, dist, spec["vsmooth"], line["at"])
	if graded:
		_profile(spec, pts, heights, line, own, top if spec.has("merge") else -1)
	var r := _finish(spec, pos, line["width"], dist, closed)
	var at: PackedFloat32Array = line["at"]
	if spec.has("merge"):
		r["top_s"] = at[top]
	# The runs alongside another route are level across, like that route there; so are the ends
	# where another route carries on (`flat_ends`: [start, end]).
	var flat: PackedByteArray = r["flat"]
	var ends: Array = spec.get("flat_ends", [false, false])
	var n := pos.size()
	for k in n:
		if spec.has("diverge") and dist[k] <= at[own] + BANK_TAPER:
			flat[k] = 1
		if spec.has("merge") and dist[k] >= at[top] - BANK_TAPER:
			flat[k] = 1
		if (ends[0] and k <= MERGE_FLAT) or (ends[1] and k >= n - 1 - MERGE_FLAT):
			flat[k] = 1
	r["flat"] = flat
	return r


## The rest of a planned route from its sections: right vectors, half widths and the arrays filled later.
func _finish(spec: Dictionary, pos: PackedVector3Array, width: PackedFloat32Array, dist: PackedFloat32Array, closed: bool) -> Dictionary:
	var right := PackedVector3Array()
	var half := PackedFloat32Array()
	var n := pos.size()
	for k in n:
		var a := pos[(k - 1 + n) % n] if (closed or k > 0) else pos[k]
		var b := pos[(k + 1) % n] if (closed or k < n - 1) else pos[k]
		var t := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		right.append(Vector3(-t.z, 0.0, t.x))
		half.append(width[k] / 2.0)
	var flat := PackedByteArray()
	flat.resize(n)
	var tilt := PackedFloat32Array()
	tilt.resize(n)
	var step := dist[1] - dist[0]       # the sections are evenly spaced along the line
	return {"name": spec["name"], "spec": spec, "closed": closed, "pos": pos, "right": right,
		"half": half, "s": dist, "open": PackedByteArray(), "flat": flat, "tilt": tilt,
		"step": step, "length": step * (n if closed else n - 1), "graded": PackedByteArray(flat), "bare": PackedByteArray(flat),
		"pylons": []}


## `join_half` (see the route table): the end or start meets one half of another route's first cross-section, along
## its heading, at its height.
func _join_half(spec: Dictionary, pts: Array[Vector3], widths: Array[float]) -> void:
	var opt: Dictionary = spec["join_half"]
	var x := route(opt["route"])
	var p0: Vector3 = (x["pos"] as PackedVector3Array)[0]
	var p1: Vector3 = (x["pos"] as PackedVector3Array)[1]
	var t := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
	var rt: Vector3 = (x["right"] as PackedVector3Array)[0]
	var at := p0 + rt * float(opt["side"]) * float(x["half"][0]) / 2.0
	if opt["at"] == "end":
		pts[pts.size() - 1] = at
		pts.insert(pts.size() - 1, at - t * JOIN_LEAD)
		widths.insert(widths.size() - 1, widths[widths.size() - 1])
	else:
		pts[0] = at
		pts.insert(1, at - t * JOIN_LEAD)
		widths.insert(1, widths[0])


## Replaces the last control point with a run of points alongside the route
## being joined, tapering to nothing. Returns the index where the merge starts.
func _add_merge(spec: Dictionary, pts: Array[Vector3], widths: Array[float], target := {}, shift := 0) -> int:
	if target.is_empty():
		target = route(spec["merge"])
	var tpos: PackedVector3Array = target["pos"]
	var tright: PackedVector3Array = target["right"]
	var thalf: PackedFloat32Array = target["half"]
	var last := pts[pts.size() - 1]
	var level: bool = not spec.get("legacy", false)    # the old routes keep their old arithmetic exactly
	if level:
		last.y = tpos[0].y if is_nan(last.y) else last.y
	var k := _nearest_level(target, last) if level else _nearest(target, last)
	var side := signf((last - tpos[k]).dot(tright[k]))
	var heading := last - pts[pts.size() - 2]
	if level:
		heading = Vector3(last.x - pts[pts.size() - 2].x, 0.0, last.z - pts[pts.size() - 2].z)
	var along := Vector3(tright[k].z, 0.0, -tright[k].x)
	var step := 1 if heading.dot(along) > 0.0 else -1
	k = _wrap(target, k + step * shift)      # `shift`: the run starts this many sections further along (_splice)
	pts.pop_back()
	widths.pop_back()
	var top := pts.size()
	var count := int(float(spec.get("taper", MERGE_LENGTH)) / SAMPLE)
	if level:
		var start := tpos[k] + tright[k] * side * (thalf[k] + float(spec["width"]) / 2.0 - OVERLAP)
		_settle(pts, start - last, top - 1, -1, last)
	var flat: PackedByteArray = target["flat"]
	for m in range(-MERGE_FLAT, count + MERGE_FLAT + 1):
		flat[_wrap(target, k + step * m)] = 1
	target["flat"] = flat
	var width: float = spec["width"]
	for m in count + 1:
		var kk := _wrap(target, k + step * m)
		var wm := width * (1.0 - float(m) / float(count))
		pts.append(tpos[kk] + tright[kk] * side * (thalf[kk] + wm / 2.0 - OVERLAP))
		widths.append(wm)
	return top


## The mirror of _add_merge: replaces the first control point with a run alongside the route
## being left, growing from nothing to full width. Returns the index of the run's last point.
func _add_diverge(spec: Dictionary, pts: Array[Vector3], widths: Array[float]) -> int:
	var target := route(spec["diverge"])
	var tpos: PackedVector3Array = target["pos"]
	var tright: PackedVector3Array = target["right"]
	var thalf: PackedFloat32Array = target["half"]
	var first := Vector3(pts[0].x, 0.0, pts[0].z)
	var k := _nearest_level(target, first)
	var side := signf((first - tpos[k]).dot(tright[k]))
	var heading := Vector3(pts[1].x, 0.0, pts[1].z) - first
	var along := Vector3(tright[k].z, 0.0, -tright[k].x)
	var step := 1 if heading.dot(along) > 0.0 else -1
	pts.pop_front()
	widths.pop_front()
	var count := int(float(spec.get("taper", MERGE_LENGTH)) / SAMPLE)
	var flat: PackedByteArray = target["flat"]
	for m in range(-MERGE_FLAT, count + MERGE_FLAT + 1):
		flat[_wrap(target, k - step * m)] = 1
	target["flat"] = flat
	var width: float = spec["width"]
	var run: Array[Vector3] = []
	var run_w: Array[float] = []
	for m in range(count, -1, -1):
		var kk := _wrap(target, k - step * m)
		var wm := width * (1.0 - float(m) / float(count))
		run.append(tpos[kk] + tright[kk] * side * (thalf[kk] + wm / 2.0 - OVERLAP))
		run_w.append(wm)
	_settle(pts, run[run.size() - 1] - first, 0, 1, first)
	for i in run.size():
		pts.insert(i, run[i])
		widths.insert(i, run_w[i])
	return count


## The run beside the other route starts or ends where that route's edge really is, a little off the
## control point given for it: move the route's own points next to it by the same amount, fading
## out over VCURVE, so the curve meets the run without a jink. From index `from`, walking `dir`.
func _settle(pts: Array[Vector3], delta: Vector3, from: int, dir: int, anchor: Vector3) -> void:
	delta.y = 0.0
	var walked := 0.0
	var i := from
	var prev := anchor
	while i >= 0 and i < pts.size():
		walked += Vector2(pts[i].x - prev.x, pts[i].z - prev.z).length()
		prev = pts[i]
		var f := 1.0 - walked / VCURVE
		if f <= 0.0:
			break
		pts[i] += delta * f
		i += dir


## Section index k on route r, wrapped round a closed route, held to the ends of an open one.
func _wrap(r: Dictionary, k: int) -> int:
	var n: int = (r["pos"] as PackedVector3Array).size()
	return posmod(k, n) if r["closed"] else clampi(k, 0, n - 1)


## Heights for a "grade" route: straight between the control points that give one (anchors),
## rounded over VCURVE (a moving average, which turns each corner of the profile into a
## parabola), flat beyond the end anchors. Where the route runs alongside another (the diverge
## run before `own`, the merge run after `top`) it takes that route's height exactly, and the
## difference that makes where the run ends fades out over twice VCURVE, so there is no step.
func _profile(spec: Dictionary, pts: Array[Vector3], heights: Array[float], line: Dictionary, own: int, top: int) -> void:
	var pos: PackedVector3Array = line["pos"]
	var dist: PackedFloat32Array = line["s"]
	var at: PackedFloat32Array = line["at"]
	var n := pos.size()
	var div: Dictionary = route(spec["diverge"]) if spec.has("diverge") else {}
	var mer: Dictionary = route(spec["merge"]) if spec.has("merge") else {}
	var a_s: Array[float] = []
	var a_y: Array[float] = []
	for i in pts.size():
		var y := NAN
		if not div.is_empty() and i == own:
			y = _height_on(div, pts[i])
		elif not mer.is_empty() and i == top:
			y = _height_on(mer, pts[i])
		elif (div.is_empty() or i > own) and (mer.is_empty() or i < top):
			y = heights[i]
		if not is_nan(y):
			a_s.append(at[i])
			a_y.append(y)
	# Where the route still runs close beside the other one after a diverge's run (or before a
	# merge's), it keeps to that route's height too, so the two never touch at different heights.
	var hold := PackedByteArray()
	hold.resize(n)
	if not div.is_empty():
		var k := 0
		var hint := 0
		while k < n and dist[k] <= at[own]:
			k += 1
		while k < n:
			hint = nearest_section(div, pos[k], hint)
			if _gap_to(div, hint, pos[k], float(line["width"][k]) / 2.0) > 1.0:
				break
			hold[k] = 1
			k += 1
		if k > 0 and k < n:
			_insert_anchor(a_s, a_y, dist[k - 1], _height_on(div, pos[k - 1]))
	if not mer.is_empty():
		var k := n - 1
		var hint := 0
		while k >= 0 and dist[k] >= at[top]:
			k -= 1
		while k >= 0:
			hint = nearest_section(mer, pos[k], hint)
			if _gap_to(mer, hint, pos[k], float(line["width"][k]) / 2.0) > 1.0:
				break
			hold[k] = 2
			k -= 1
		if k >= 0 and k < n - 1:
			_insert_anchor(a_s, a_y, dist[k + 1], _height_on(mer, pos[k + 1]))
	# `round_runs` (road audit round 2): the profile used to turn its corner AT the end of a run beside another
	# route, so the rounding straddled it and the run (which takes that route's height exactly) cut it in half: a
	# kink in the grade there (4.6% on the knot flyover, where it launched a car at 35 m/s; 7.1% where the kiln link
	# leaves the spur). Now the run's own grade carries on past its end as a tangent for half the rounding length,
	# and the corner sits there: the rounding is complete where the run begins, in height and in grade.
	var step := dist[1] - dist[0]
	var vc: Array = spec.get("vcurves", [spec.get("vcurve", VCURVE), spec.get("vcurve", VCURVE)])
	var s_lo := -INF                     # the corners' places along the route
	var s_hi := INF
	if spec.get("round_runs", false) and not div.is_empty() and not mer.is_empty():
		_bridge_runs(spec, pos, dist, at, own, top, hold, div, mer)
		return
	if spec.get("round_runs", false):
		if not div.is_empty():
			var lock := 0
			while lock < n - 1 and (dist[lock + 1] <= at[own] or hold[lock + 1] == 1):
				lock += 1
			var y := _height_on(div, pos[lock])
			var g := (y - _height_on(div, pos[lock - 2])) / (dist[lock] - dist[lock - 2])
			s_lo = dist[lock] + float(vc[0]) / 2.0 + step
			while not a_s.is_empty() and a_s[0] <= s_lo:
				a_s.pop_front()
				a_y.pop_front()
			a_s.push_front(s_lo)
			a_y.push_front(y + g * (s_lo - dist[lock]))
			a_s.push_front(dist[lock])
			a_y.push_front(y)
			for k in lock + 1:
				hold[k] = 1
		if not mer.is_empty():
			var lock := n - 1
			while lock > 0 and (dist[lock - 1] >= at[top] or hold[lock - 1] == 2):
				lock -= 1
			var y := _height_on(mer, pos[lock])
			var g := (_height_on(mer, pos[lock + 2]) - y) / (dist[lock + 2] - dist[lock])
			s_hi = dist[lock] - float(vc[1]) / 2.0 - step
			while not a_s.is_empty() and a_s[a_s.size() - 1] >= s_hi:
				a_s.pop_back()
				a_y.pop_back()
			a_s.append(s_hi)
			a_y.append(y - g * (dist[lock] - s_hi))
			a_s.append(dist[lock])
			a_y.append(y)
			for k in range(lock, n):
				hold[k] = 2
	# `lead_in` (road audit round 2): the route carries straight on from another at its start. The profile turned its
	# first corner right at the join, so the rounding began there and the grade broke by half the climb's grade at the
	# join (the arterial stub: -4.5% against the bridge's level end, a launch at 25 m/s). It stays level for half the
	# rounding length first, so the corner's rounding starts exactly at the join.
	if spec.get("lead_in", false) and div.is_empty() and a_s.size() >= 2:
		var lead := float(maxi(1, roundi(float(vc[0]) / 2.0 / step)) + 1) * step     # just past the moving average's reach
		if a_s[1] > a_s[0] + lead:
			a_s.insert(1, a_s[0] + lead)
			a_y.insert(1, a_y[0])
	var lin := PackedFloat32Array()
	lin.resize(n)
	var j := 0
	for k in n:
		var s := dist[k]
		while j < a_s.size() - 2 and a_s[j + 1] < s:
			j += 1
		if s <= a_s[0]:
			lin[k] = a_y[0]
		elif s >= a_s[a_s.size() - 1]:
			lin[k] = a_y[a_y.size() - 1]
		else:
			lin[k] = lerpf(a_y[j], a_y[j + 1], (s - a_s[j]) / maxf(a_s[j + 1] - a_s[j], 0.001))
	for k in n:
		if hold[k] != 0:
			lin[k] = _height_on(div if hold[k] == 1 else mer, pos[k])
	# `vcurves` [first, last]: two rounding lengths, the first up to a point between the two corners where the
	# profile is straight under both windows (a moving average leaves a straight line alone, whatever its length).
	var s_split := INF
	if vc[0] != vc[1]:
		s_split = (maxf(s_lo, dist[0]) + float(vc[1]) / 2.0 + minf(s_hi, dist[n - 1]) - float(vc[0]) / 2.0) / 2.0
	for k in n:
		var m := maxi(1, roundi(float(vc[0] if dist[k] < s_split else vc[1]) / 2.0 / step))
		var sum := 0.0
		for d in range(-m, m + 1):
			sum += lin[clampi(k + d, 0, n - 1)]
		pos[k].y = sum / float(2 * m + 1)
	# The rounding must not move a free end off its own height: where a route starts or ends on a slope (the knot
	# loop leaves the spur's end at 27 and drops at once) it would sit up to g * vcurve / 8 lower than the route it
	# carries on from, a step (0.35 m there; the road audit, 2 Dec 2026). The error fades out over 2 VCURVE.
	if div.is_empty() and not spec.get("lead_in", false) and absf(lin[0] - pos[0].y) > 0.005:
		var err0 := lin[0] - pos[0].y
		for k in n:
			pos[k].y += err0 * maxf(0.0, 1.0 - (dist[k] - dist[0]) / (2.0 * VCURVE))
	if mer.is_empty() and absf(lin[n - 1] - pos[n - 1].y) > 0.005:
		var err1 := lin[n - 1] - pos[n - 1].y
		for k in n:
			pos[k].y += err1 * maxf(0.0, 1.0 - (dist[n - 1] - dist[k]) / (2.0 * VCURVE))
	if not div.is_empty():
		var end := 0
		while end < n - 1 and dist[end + 1] <= at[own]:
			end += 1
		var smooth := pos[end].y
		for k in end + 1:
			pos[k].y = _height_on(div, pos[k])
		var err := pos[end].y - smooth
		for k in range(end + 1, n):
			pos[k].y += err * maxf(0.0, 1.0 - (dist[k] - dist[end]) / (2.0 * VCURVE))
	if not mer.is_empty():
		var start := n - 1
		while start > 0 and dist[start - 1] >= at[top]:
			start -= 1
		var smooth := pos[start].y
		for k in range(start, n):
			pos[k].y = _height_on(mer, pos[k])
		var err := pos[start].y - smooth
		for k in start:
			pos[k].y += err * maxf(0.0, 1.0 - (dist[start] - dist[k]) / (2.0 * VCURVE))


## A `round_runs` route with a run at both ends (the knot flyover: off the bridge's edge, into the spur's): between
## where it last runs beside the one and first runs beside the other, a profile laid out directly to meet both in
## height and grade: a sag, a straight, a crest, the crest at RUN_CREST (a car at that speed stays on the road; a
## sag only presses the tyres down, so it may be tighter, RUN_SAG). The straight's grade is solved for.
func _bridge_runs(spec: Dictionary, pos: PackedVector3Array, dist: PackedFloat32Array, at: PackedFloat32Array, own: int, top: int, hold: PackedByteArray, div: Dictionary, mer: Dictionary) -> void:
	var n := pos.size()
	var lo := 0
	while lo < n - 1 and (dist[lo + 1] <= at[own] or hold[lo + 1] == 1):
		lo += 1
	# The far end is where the merge run itself starts: the stretch before it that only runs within a metre of the
	# spur is left to the profile (holding it to the spur's height there leaves too little room for the crest).
	var hi := n - 1
	while hi > 0 and dist[hi - 1] >= at[top]:
		hi -= 1
	for k in lo + 1:
		pos[k].y = _height_on(div, pos[k])
	for k in range(hi, n):
		pos[k].y = _height_on(mer, pos[k])
	var y0 := pos[lo].y
	var g0 := (y0 - pos[lo - 2].y) / (dist[lo] - dist[lo - 2])
	var y1 := pos[hi].y
	var g1 := (pos[hi + 2].y - y1) / (dist[hi + 2] - dist[hi])
	var span := dist[hi] - dist[lo]
	var kc := 9.8 / (RUN_CREST * RUN_CREST)
	var ks := 9.8 / (RUN_SAG * RUN_SAG)
	# Height gained by the shape for a straight's grade gm (bends of curvature ks or kc, by sign of the change).
	var shape := func(gm: float) -> Array:
		var ka := ks if gm > g0 else kc
		var kb := kc if gm > g1 else ks
		var a := absf(gm - g0) / ka
		var c := absf(gm - g1) / kb
		var m := span - a - c
		return [a, m, c, (g0 + gm) / 2.0 * a + gm * m + (gm + g1) / 2.0 * c]
	var lo_g := minf(g0, g1) - 0.2
	var hi_g := maxf(g0, g1) + 0.2
	for i in 60:
		var mid := (lo_g + hi_g) / 2.0
		if float(shape.call(mid)[3]) < y1 - y0:
			lo_g = mid
		else:
			hi_g = mid
	var gm := (lo_g + hi_g) / 2.0
	var parts: Array = shape.call(gm)
	if float(parts[1]) < 0.0:
		push_warning("roads: %s: runs too close for its crest (%.1f m short)" % [spec["name"], -float(parts[1])])
	var a: float = parts[0]
	var m: float = maxf(0.0, parts[1])
	for k in range(lo + 1, hi):
		var u := dist[k] - dist[lo]
		var y := y0
		if u <= a:
			y += g0 * u + (gm - g0) * u * u / (2.0 * maxf(a, 0.001))
		elif u <= a + m:
			y += (g0 + gm) / 2.0 * a + gm * (u - a)
		else:
			var v := dist[hi] - dist[k]           # from the far end, back along the second bend
			var c: float = parts[2]
			y = y1 - g1 * v - (gm - g1) * v * v / (2.0 * maxf(c, 0.001))
		pos[k].y = y


func _insert_anchor(a_s: Array[float], a_y: Array[float], s: float, y: float) -> void:
	var i := 0
	while i < a_s.size() and a_s[i] < s:
		i += 1
	a_s.insert(i, s)
	a_y.insert(i, y)


## Height of route r's centre line nearest p (its sections, straight between them).
func _height_on(r: Dictionary, p: Vector3) -> float:
	var pos: PackedVector3Array = r["pos"]
	var k := _nearest_level(r, p)
	var best := pos[k].y
	var best_d := INF
	for nk in [_wrap(r, k - 1), _wrap(r, k + 1)]:
		if nk == k:
			continue
		var a := pos[k]
		var b: Vector3 = pos[nk]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var c := a.lerp(b, t)
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		if d < best_d:
			best_d = d
			best = c.y
	return best


## A route that joined the old ring: planned against it exactly as before (so every section
## on the ground, at the seawall and on the Heights stays where it was), then cut where it
## first comes near the new ring (less SPLICE_LEAD) and given a new tail: a curve from there,
## its height eased from the old one to the ring's, into a merge run beside the new ring.
func _splice(spec: Dictionary) -> Dictionary:
	var old := _plan_route(spec, legacy)
	var ring := route(spec["merge"])
	var pos: PackedVector3Array = old["pos"]
	var half: PackedFloat32Array = old["half"]
	var dist: PackedFloat32Array = old["s"]
	var step: float = old["step"]
	var top := 0                         # the old merge run's first section
	var anchor_s: float = old["top_s"]
	while top < pos.size() - 1 and dist[top] < anchor_s:
		top += 1
	var cut := top
	var hint := 0
	for k in top + 1:
		hint = nearest_section(ring, pos[k], hint)
		if _gap_to(ring, hint, pos[k], half[k]) < SPLICE_MARGIN:
			cut = k
			break
	cut = clampi(cut - SPLICE_LEAD, 9, top)
	var raw: Array = spec["points"]
	# The tail's crest (road audit round 2): it sheds the climb's whole grade g0 before the merge run, and a car
	# leaves the road where that happens faster than its speed allows (the tails launched at 41-49 m/s). A parabola
	# that sheds g0 at the curvature a SPLICE_CREST m/s car still holds is g0 / kc long and rises g0 * that / 2: the
	# cut moves back down the climb until that much rise is left ...
	var kc := 9.8 / (SPLICE_CREST * SPLICE_CREST)
	var y_ring := _height_on(ring, raw[raw.size() - 1])
	while cut > 9:
		var gc := (pos[cut].y - pos[cut - 1].y) / Vector2(pos[cut].x - pos[cut - 1].x, pos[cut].z - pos[cut - 1].z).length()
		if gc <= 0.0 or y_ring - pos[cut].y >= gc * gc / (2.0 * kc):
			break
		cut -= 1
	# ... and the merge run starts further along the ring (`shift` sections), until the tail is as long as the
	# parabola from the cut's height and grade (2 * rise / grade), so the cubic below comes out as that parabola.
	var g_cut := (pos[cut].y - pos[cut - 1].y) / Vector2(pos[cut].x - pos[cut - 1].x, pos[cut].z - pos[cut - 1].z).length()
	var want := 2.0 * (y_ring - pos[cut].y) / maxf(g_cut, 0.001)
	var pts: Array[Vector3] = []
	var widths: Array[float] = []
	var line := {}
	for shift in SPLICE_SHIFT + 1:
		# The new tail: three old sections to set its direction, then the merge run beside the new ring.
		pts = [pos[cut - 8], pos[cut - 4], pos[cut]]
		widths = [half[cut - 8] * 2.0, half[cut - 4] * 2.0, half[cut] * 2.0]
		var spec2 := spec.duplicate()
		var own: Array[Vector3] = [pos[cut], raw[raw.size() - 1]]
		var own_w: Array[float] = [half[cut] * 2.0, spec["width"]]
		spec2["width"] = spec["width"]
		var flat_was: PackedByteArray = (ring["flat"] as PackedByteArray).duplicate()
		var mtop := _add_merge(spec2, own, own_w, ring, shift)
		for i in range(mtop, own.size()):
			pts.append(own[i])
			widths.append(own_w[i])
		for i in pts.size():
			pts[i].y = 0.0
		line = _spline(pts, widths, false)
		var tail: float = (line["at"] as PackedFloat32Array)[3] - (line["at"] as PackedFloat32Array)[2]
		if tail >= want or g_cut <= 0.0 or shift == SPLICE_SHIFT:
			break
		ring["flat"] = flat_was      # this try's flat marks on the ring are taken back
	var lpos: PackedVector3Array = line["pos"]
	var lw: PackedFloat32Array = line["width"]
	var ls: PackedFloat32Array = line["s"]
	var at: PackedFloat32Array = line["at"]
	# Resample the tail from the cut at the old spacing (the very last interval may be short).
	var s0 := at[2]
	var total := ls[ls.size() - 1]
	var out_pos := PackedVector3Array()
	var out_w := PackedFloat32Array()
	var out_s := PackedFloat32Array()
	for k in cut + 1:
		out_pos.append(pos[k])
		out_w.append(half[k] * 2.0)
		out_s.append(dist[k])
	var u := s0 + step
	var j := 0
	while true:
		var last := u >= total - step * 0.35
		var s := total if last else u
		while j < ls.size() - 2 and ls[j + 1] < s:
			j += 1
		var f := clampf((s - ls[j]) / maxf(ls[j + 1] - ls[j], 0.0001), 0.0, 1.0)
		out_pos.append(lpos[j].lerp(lpos[j + 1], f))
		out_w.append(lerpf(lw[j], lw[j + 1], f))
		out_s.append(dist[cut] + s - s0)
		if last:
			break
		u += step
	# Heights: a cubic from the old height and grade at the cut to the ring's height, level,
	# where the merge run starts; the run itself takes the ring's height.
	var y0 := pos[cut].y
	var g0 := (pos[cut].y - pos[cut - 1].y) / Vector2(pos[cut].x - pos[cut - 1].x, pos[cut].z - pos[cut - 1].z).length()
	var run_s := dist[cut] + at[3] - s0
	var y1 := _height_on(ring, pts[3])
	var length := run_s - dist[cut]
	for k in range(cut + 1, out_pos.size()):
		if out_s[k] >= run_s:
			out_pos[k].y = _height_on(ring, out_pos[k])
			continue
		var t := (out_s[k] - dist[cut]) / length
		var t2 := t * t
		var t3 := t2 * t
		out_pos[k].y = (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * length * g0 + (-2.0 * t3 + 3.0 * t2) * y1
	var r := _finish(spec, out_pos, out_w, out_s, false)
	r["step"] = step
	r["length"] = out_s[out_s.size() - 1]
	r["splice"] = cut
	return r


## Level gap between a deck of half width `h` centred at p and route r's deck (barriers counted).
func _gap_to(r: Dictionary, k: int, p: Vector3, h: float) -> float:
	var pos: PackedVector3Array = r["pos"]
	var best := INF
	for nk in [_wrap(r, k - 1), _wrap(r, k + 1)]:
		if nk == k:
			continue
		var a := pos[k]
		var b: Vector3 = pos[nk]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var c := a.lerp(b, t)
		best = minf(best, Vector2(p.x - c.x, p.z - c.z).length())
	return best - (r["half"] as PackedFloat32Array)[k] - h - 2.0 * BARRIER_W


## The section of r nearest p in plan (heights left out).
func _nearest_level(r: Dictionary, p: Vector3) -> int:
	var pos: PackedVector3Array = r["pos"]
	var best := 0
	var best_d := INF
	for k in pos.size():
		var d := Vector2(pos[k].x - p.x, pos[k].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = k
	return best


func _nearest(r: Dictionary, p: Vector3) -> int:
	var pos: PackedVector3Array = r["pos"]
	var best := 0
	for k in pos.size():
		if pos[k].distance_squared_to(p) < pos[best].distance_squared_to(p):
			best = k
	return best


## Tilts the deck into its bends: the signed curvature (positive turning right) sets a
## bank toward the inside, capped at the route's `bank`, smoothed, and faded out beside
## the sections marked flat (merges) and the cable-stayed towers. Stored as `tilt`, the
## drop in height per metre toward the right edge, which is all the geometry needs.
func _bank(r: Dictionary) -> void:
	var cap := deg_to_rad(float(r["spec"].get("bank", 0.0)))
	if cap <= 0.0:
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var flat: PackedByteArray = r["flat"]
	var step: float = r["step"]
	var closed: bool = r["closed"]
	var n := pos.size()
	for t in r["spec"].get("towers", []):
		for k in n:
			if Vector2(pos[k].x - t.x, pos[k].z - t.y).length() < TOWER_FLAT:
				flat[k] = 1
	var bank := PackedFloat32Array()
	bank.resize(n)
	for k in n:
		var a := right[k - 1] if (k > 0 or closed) else right[k]      # index -1 wraps
		var b := right[(k + 1) % n] if (k < n - 1 or closed) else right[k]
		# The right vectors turn with the heading, so their cross product gives the turn (positive: to the right).
		var turn := a.x * b.z - a.z * b.x
		bank[k] = clampf(asin(clampf(turn, -1.0, 1.0)) / (2.0 * step) * BANK_K, -cap, cap)
	for pass_i in 2:
		var soft := PackedFloat32Array()
		soft.resize(n)
		for k in n:
			var sum := 0.0
			for d in range(-BANK_SMOOTH, BANK_SMOOTH + 1):
				sum += bank[posmod(k + d, n) if closed else clampi(k + d, 0, n - 1)]
			soft[k] = sum / float(2 * BANK_SMOOTH + 1)
		bank = soft
	var stops := PackedInt32Array()
	for k in n:
		if flat[k] != 0:
			stops.append(k)
	# Between two flat stretches closer than BANK_GAP the bank would rise and fall again in a short hump, which
	# throws the outer lanes up and down (a launch near 49 m/s off the harbour bridge's north end): keep it flat.
	var gap_max := int(BANK_GAP / step)
	var filled := PackedInt32Array()
	for i in stops.size():
		var a: int = stops[i]
		var b: int = stops[(i + 1) % stops.size()] if (closed or i + 1 < stops.size()) else -1
		if b < 0:
			continue
		var span := posmod(b - a, n)
		if span > 1 and span <= gap_max:
			for d in range(1, span):
				filled.append((a + d) % n)
	for k in filled:
		flat[k] = 1
	if not filled.is_empty():
		stops = PackedInt32Array()
		for k in n:
			if flat[k] != 0:
				stops.append(k)
	r["flat"] = flat
	var tilt: PackedFloat32Array = r["tilt"]
	for k in n:
		var near := INF
		for f in stops:
			var gap := absi(f - k)
			near = minf(near, float(mini(gap, n - gap) if closed else gap) * step)
		tilt[k] = tan(bank[k] * smoothstep(0.0, BANK_EASE, near))
	r["tilt"] = tilt


## Height profile of a climb: 0 to 1, straight in the middle with parabolic
## ends `b` long (as a fraction), so the grade builds up and eases off smoothly.
func _ease(u: float, b: float) -> float:
	var m := 1.0 / (1.0 - b)
	if u < b:
		return m * u * u / (2.0 * b)
	if u > 1.0 - b:
		return 1.0 - m * (1.0 - u) * (1.0 - u) / (2.0 * b)
	return m * (u - b / 2.0)


## `_ease` with a rounding of its own length at each end: `b0` (the foot, a sag) and `b1` (the top, a crest), as
## fractions. The Crown ramps round their top over twice the foot's length, so the crest holds a fast car.
func _ease2(u: float, b0: float, b1: float) -> float:
	var g := 1.0 / (1.0 - b0 / 2.0 - b1 / 2.0)     # the straight's grade (rise 1 over length 1)
	if u < b0:
		return g * u * u / (2.0 * b0)
	if u > 1.0 - b1:
		return 1.0 - g * (1.0 - u) * (1.0 - u) / (2.0 * b1)
	return g * (u - b0 / 2.0)


## `vsmooth` {len, from, to} (road audit round 3): heights between control points `from` and `to` become their
## running mean over `len` metres (the window shrinks toward the two ends, which keep their heights), so each change
## of grade is rounded over `len`: the Heights' switchback, whose legs and hairpins climb at different grades.
func _vsmooth(pos: PackedVector3Array, dist: PackedFloat32Array, opt: Dictionary, at: PackedFloat32Array) -> void:
	var s0: float = at[int(opt.get("from", 0))]
	var s1: float = at[int(opt.get("to", at.size() - 1))]
	var half_len: float = float(opt["len"]) / 2.0
	var ys := PackedFloat32Array()
	for p in pos:
		ys.append(p.y)
	var height := func(s: float) -> float:
		var j := dist.bsearch(s)
		if j <= 0:
			return ys[0]
		if j >= dist.size():
			return ys[ys.size() - 1]
		var f := (s - dist[j - 1]) / maxf(dist[j] - dist[j - 1], 0.0001)
		return lerpf(ys[j - 1], ys[j], f)
	for k in pos.size():
		var s := dist[k]
		if s <= s0 or s >= s1:
			continue
		var h := minf(half_len, minf(s - s0, s1 - s))
		if h < 0.5:
			continue
		var n := maxi(4, ceili(h * 4.0))
		var sum := 0.0
		for i in n + 1:
			sum += height.call(s - h + 2.0 * h * float(i) / float(n)) * (0.5 if i == 0 or i == n else 1.0)
		pos[k].y = sum / float(n)


## Centripetal Catmull-Rom through the points, resampled every SAMPLE metres (a route's `sample` may cut it finer:
## the Kiln helices, whose 8 m corners turned 21 degrees a section, so each sloping deck quad was twisted and its two
## triangles met at a crease the car felt as a one-tick bump; road audit round 2).
## Widths are interpolated along with the positions. Returns "pos", "width",
## "s" (distance along) and "at" (distance at each control point).
func _spline(pts: Array[Vector3], widths: Array[float], closed: bool, sample := SAMPLE) -> Dictionary:
	var n := pts.size()
	var dense := PackedVector3Array()
	var dense_w := PackedFloat32Array()
	var starts := PackedInt32Array()     # dense index where each control point's span begins
	var steps := 16
	for i in (n if closed else n - 1):
		var p0 := pts[posmod(i - 1, n)] if (closed or i > 0) else pts[0] * 2.0 - pts[1]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n] if (closed or i + 2 < n) else p2 * 2.0 - p1
		starts.append(dense.size())
		for k in steps:
			var t := float(k) / float(steps)
			dense.append(_centripetal(p0, p1, p2, p3, t))
			dense_w.append(lerpf(widths[i], widths[(i + 1) % n], t))
	starts.append(dense.size())
	dense.append(pts[0] if closed else pts[n - 1])
	dense_w.append(widths[0] if closed else widths[n - 1])

	var acc := PackedFloat32Array([0.0])
	for i in range(1, dense.size()):
		acc.append(acc[i - 1] + dense[i].distance_to(dense[i - 1]))
	var total := acc[acc.size() - 1]
	var at := PackedFloat32Array()
	for i in starts:
		at.append(acc[i])
	var count := maxi(2, roundi(total / sample))
	var pos := PackedVector3Array()
	var width := PackedFloat32Array()
	var dist := PackedFloat32Array()
	var j := 0
	for k in (count if closed else count + 1):
		var s := total * float(k) / float(count)
		while j < dense.size() - 2 and acc[j + 1] < s:
			j += 1
		var f := clampf((s - acc[j]) / maxf(acc[j + 1] - acc[j], 0.0001), 0.0, 1.0)
		pos.append(dense[j].lerp(dense[j + 1], f))
		width.append(lerpf(dense_w[j], dense_w[j + 1], f))
		dist.append(s)
	return {"pos": pos, "width": width, "s": dist, "at": at}


func _centripetal(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t1 := sqrt(maxf(p0.distance_to(p1), 0.0001))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.0001))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.0001))
	var u := lerpf(t1, t2, t)
	var a1 := p0.lerp(p1, u / t1)
	var a2 := p1.lerp(p2, (u - t1) / (t2 - t1))
	var a3 := p2.lerp(p3, (u - t2) / (t3 - t2))
	var b1 := a1.lerp(a2, u / t2)
	var b2 := a2.lerp(a3, (u - t1) / (t3 - t1))
	return b1.lerp(b2, (u - t1) / (t2 - t1))


## Files every stretch of deck under the grid cells it covers.
func _index(i: int) -> void:
	var r: Dictionary = routes[i]
	var pos: PackedVector3Array = r["pos"]
	var half: PackedFloat32Array = r["half"]
	for k in pos.size():
		var nk := _next(r, k)
		if nk < 0:
			continue
		var reach := maxf(half[k], half[nk]) + BARRIER_W + 2.0
		var lo := Vector2(minf(pos[k].x, pos[nk].x), minf(pos[k].z, pos[nk].z)) - Vector2(reach, reach)
		var hi := Vector2(maxf(pos[k].x, pos[nk].x), maxf(pos[k].z, pos[nk].z)) + Vector2(reach, reach)
		for cx in range(floori(lo.x / HASH), floori(hi.x / HASH) + 1):
			for cz in range(floori(lo.y / HASH), floori(hi.y / HASH) + 1):
				var cell := Vector2i(cx, cz)
				if not grid.has(cell):
					grid[cell] = []
				grid[cell].append([i, k])


## Leaves out the barrier on any side where another deck carries on at the same
## level, which is what opens a slip road onto the ring. Bit 1 is the right, 2 the left.
func _find_openings(i: int) -> void:
	var r: Dictionary = routes[i]
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var open := PackedByteArray()
	open.resize(pos.size())
	for k in pos.size():
		var bits := 0
		for b in 2:
			var s := 1.0 if b == 0 else -1.0
			var probe := pos[k] + right[k] * s * (half[k] + 0.6)
			var h := deck_height(probe, 0.0, i)
			if not is_nan(h) and absf(h - pos[k].y) < 0.6:
				bits |= 1 << b
		open[k] = bits
	r["open"] = open


## Sides with no barrier by choice (`barriers`, `gaps`), same bits as `open`. Unlike an
## open side, a bare one keeps its edge line, and its lamps stand on the ground.
func _bare(r: Dictionary) -> void:
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var bare: PackedByteArray = r["bare"]
	var bits: int = {"both": 0, "left": 1, "right": 2, "none": 3}[spec.get("barriers", "both")]
	if spec.has("banks"):
		bits = 3
	for k in pos.size():
		bare[k] = bits
		for gap in spec.get("gaps", []):
			var at: Vector2 = gap[0]
			if Vector2(pos[k].x - at.x, pos[k].z - at.y).length() < float(gap[1]):
				bare[k] = 3
	r["bare"] = bare


## Grades every "ground" route into `terrain` (terrain.gd) and marks the sections the
## ground now carries (`graded`). Runs after plan() and before the terrain is finished.
func grade(terrain, key := "") -> void:
	for r in routes:
		if r["spec"].get("ground", false) and str(r["spec"].get("terrain", "")) == key:
			_grade_route(r, terrain)


func _grade_route(r: Dictionary, terrain) -> void:
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var n := pos.size()
	var fill: float = spec.get("fill", FILL)
	var graded: PackedByteArray = r["graded"]
	for k in n:
		var natural: float = terrain.natural_at(pos[k]) if terrain.covers(pos[k]) else -INF
		graded[k] = 1 if natural > w.island.SEA_Y and pos[k].y - natural <= fill else 0   # on land, not on the sea bed
	# Short runs either way would flicker between deck and ground: fold them into their neighbours.
	for value in [1, 0]:
		var k := 0
		while k < n:
			var a := k
			while k < n and graded[k] == graded[a]:
				k += 1
			if graded[a] == value and k - a < MIN_RUN and a > 0 and k < n:
				for m in range(a, k):
					graded[m] = 1 - value
	r["graded"] = graded
	var k := 0
	while k < n:
		if graded[k] == 0:
			k += 1
			continue
		var a := k
		while k < n and graded[k] == 1:
			k += 1
		_stamp_run(r, terrain, a, k - 1)


## Stamps graded sections a..b, and a few raised ones beyond, into the terrain. The ground
## lies SINK under the surface, rising to meet it where the run borders raised deck, so a
## car crosses between ground and deck without meeting a lip.
func _stamp_run(r: Dictionary, terrain, a: int, b: int) -> void:
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var half: PackedFloat32Array = r["half"]
	var n := pos.size()
	var line := PackedVector3Array()
	var widths := PackedFloat32Array()
	for k in range(maxi(0, a - EXTEND), mini(n - 1, b + EXTEND) + 1):
		var edge := INF
		if a > 0:
			edge = float(k - a)
		if b < n - 1:
			edge = minf(edge, float(b - k))
		var sink := SINK * clampf(edge / float(TAPER), 0.0, 1.0)
		line.append(pos[k] - Vector3(0.0, sink, 0.0))
		widths.append(half[k])
	var profile := PackedVector2Array([Vector2(0.0, 0.0), Vector2(BARRIER_W + MARGIN, 0.0)])
	var hide := -0.5
	if spec.has("banks"):
		var bank: Vector2 = spec["banks"]
		# Flat under the foot of the bank, then up under it, then level with the coping.
		profile = PackedVector2Array([Vector2(0.0, 0.0), Vector2(4.0, 0.0), Vector2(bank.y, bank.x - 0.4),
			Vector2(bank.y + 0.1, bank.x), Vector2(bank.y + RIM + 2.0, bank.x)])
		hide = bank.y + RIM - 0.5
	terrain.stamp(line, widths, profile, spec.get("shoulder", SHOULDER), hide, false, spec.get("open_ends", false),
		not spec.has("banks"))


# --- queries ------------------------------------------------------------------------

## Height of the deck surface over or under `p` that is nearest p.y, or NAN if
## no deck is there. `reach` widens the decks (negative narrows them); `skip`
## leaves one route out.
func deck_height(p: Vector3, reach := 0.0, skip := -1) -> float:
	var best := NAN
	for hit in grid.get(Vector2i(floori(p.x / HASH), floori(p.z / HASH)), []):
		var i: int = hit[0]
		if i == skip:
			continue
		var r: Dictionary = routes[i]
		var k: int = hit[1]
		var nk := _next(r, k)
		var pos: PackedVector3Array = r["pos"]
		var a := pos[k]
		var b := pos[nk]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001)
		if t < -0.2 or t > 1.2:
			continue
		t = clampf(t, 0.0, 1.0)
		var c := a.lerp(b, t)
		var side := Vector2(-ab.y, ab.x).normalized()
		var half := lerpf((r["half"] as PackedFloat32Array)[k], (r["half"] as PackedFloat32Array)[nk], t)
		var across := Vector2(p.x - c.x, p.z - c.z).dot(side)
		if absf(across) > half + reach:
			continue
		var tilt: PackedFloat32Array = r["tilt"]
		var h := c.y - across * lerpf(tilt[k], tilt[nk], t)
		if is_nan(best) or absf(h - p.y) < absf(best - p.y):
			best = h
	return best


## Where a vehicle drives: the pose `s` metres along route `r`, `across` of the way from
## the centre (-1) ... (1) to the right edge, nose along the route or against it. The
## body sits on the (banked, pitched) surface, nose +Z like the cars. Sections are evenly
## spaced, so this is a direct lookup, and it allocates nothing.
func lane_pose(r: Dictionary, s: float, across: float, forward := true) -> Transform3D:
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var tilt: PackedFloat32Array = r["tilt"]
	var half: PackedFloat32Array = r["half"]
	var n := pos.size()
	var u: float = s / float(r["step"])
	var k: int
	var nk: int
	if r["closed"]:
		k = posmod(floori(u), n)
		nk = (k + 1) % n
	else:
		k = clampi(floori(u), 0, n - 2)
		nk = k + 1
	var f := clampf(u - floorf(u), 0.0, 1.0) if r["closed"] else clampf(u - float(k), 0.0, 1.0)
	var rt := right[k].lerp(right[nk], f).normalized()
	var slope := lerpf(tilt[k], tilt[nk], f)
	var off := across * lerpf(half[k], half[nk], f)
	var tangent := (pos[nk] - pos[k]).normalized()
	var surface := Vector3(rt.x, -slope, rt.z).normalized()
	var up := surface.cross(tangent).normalized()
	var nose := tangent if forward else -tangent
	return Transform3D(Basis(up.cross(nose), up, nose), pos[k].lerp(pos[nk], f) + rt * off + Vector3(0.0, -off * slope, 0.0))


## The cross-section of route `r` nearest `p`, looking first around `hint` (the answer last
## time, for something that moves) and scanning the whole route only if that is far off.
func nearest_section(r: Dictionary, p: Vector3, hint := 0) -> int:
	var pos: PackedVector3Array = r["pos"]
	var n := pos.size()
	var best := -1
	var best_d := INF
	for d in range(-8, 9):
		var k := posmod(hint + d, n) if r["closed"] else clampi(hint + d, 0, n - 1)
		var dd := Vector2(pos[k].x - p.x, pos[k].z - p.z).length_squared()
		if dd < best_d:
			best_d = dd
			best = k
	if best_d > 400.0:
		return _nearest(r, p)
	return best


## True if `p` is on a deck: at least `inset` in from its edges and close to its surface.
func on_deck(p: Vector3, inset := 0.0) -> bool:
	var h := deck_height(p, -inset)
	return not is_nan(h) and absf(h - p.y) < 0.8


## True if a road deck runs low over (or along) the street at `p`, or it is one of the
## `keep_clear` places, so nothing should be parked there.
func blocks_street(p: Vector3) -> bool:
	for test in keep_clear:
		if test.call(p):
			return true
	var h := deck_height(Vector3(p.x, 0.0, p.z), 2.5)
	return not is_nan(h) and h < 8.0


## Where a deck lower than `below` passes over a stretch of seawall (centre
## `mid`, box `size`): the span it covers along the wall, as offsets (from, to)
## from `mid`, or (0, 0) for none. The island leaves the tall invisible wall out there.
func wall_gap(mid: Vector3, size: Vector3, below: float) -> Vector2:
	var along_x := size.x > size.z
	var length := maxf(size.x, size.z) / 2.0
	var lo := INF
	var hi := -INF
	for r in routes:
		var pos: PackedVector3Array = r["pos"]
		var right: PackedVector3Array = r["right"]
		var half: PackedFloat32Array = r["half"]
		for k in pos.size():
			var p := pos[k]
			if p.y >= below:
				continue
			var across := (p.z - mid.z) if along_x else (p.x - mid.x)
			var on := (p.x - mid.x) if along_x else (p.z - mid.z)
			if absf(across) > SAMPLE or absf(on) > length + half[k] + 2.0:
				continue
			for s in [-1.0, 1.0]:
				var e: Vector3 = p + right[k] * s * (half[k] + BARRIER_W + 0.3)
				var x := (e.x - mid.x) if along_x else (e.z - mid.z)
				lo = minf(lo, x)
				hi = maxf(hi, x)
	if lo > hi:
		return Vector2.ZERO
	return Vector2(clampf(lo, -length, length), clampf(hi, -length, length))


# --- building -----------------------------------------------------------------------

func build() -> void:
	island = w.island
	_settle_pylons()
	for r in routes:
		var n: int = (r["pos"] as PackedVector3Array).size()
		var ground := PackedFloat32Array()
		var graded: PackedByteArray = r["graded"]
		for p in r["pos"]:
			var under: float = w.terrain_at(p)
			ground.append(island.SEA_Y if is_nan(under) else under)
			if graded[ground.size() - 1] == 1:
				ground[ground.size() - 1] = minf(ground[ground.size() - 1], p.y) - BURY
		r["ground"] = ground
		for from in range(0, n, SEGMENT):
			_build_segment(r, from, mini(from + SEGMENT, n))
	# Lamps are all in the pool now, so each segment can take the ones nearest it.
	for seg in segments:
		island._light_materials(seg["mats"], seg["centre"], SAMPLE * SEGMENT * 0.5 + 24.0, w.MAX_LIGHTS)


func _build_segment(r: Dictionary, from: int, to: int) -> void:
	var seg := {"batches": {}, "faces": PackedVector3Array(), "body": StaticBody3D.new(), "mats": [],
		"centre": Vector3.ZERO}
	add_child(seg["body"])
	var spec: Dictionary = r["spec"]
	var pos: PackedVector3Array = r["pos"]
	var dist: PackedFloat32Array = r["s"]
	for k in range(from, to):
		var nk := _next(r, k)
		if nk >= 0:
			_deck(seg, r, k, nk)
		var spacing: float = spec.get("lamps", 0.0)
		if spacing > 0.0 and k > 0 and floori(dist[k] / spacing) != floori(dist[k - 1] / spacing):
			_lamp(seg, r, k, 1.0 if floori(dist[k] / spacing) % 2 == 0 else -1.0)
	for bent in r["pylons"]:
		if bent["k"] >= from and bent["k"] < to:
			_pylon(seg, r, bent)
	for t in spec.get("towers", []):
		var k := _nearest(r, Vector3(t.x, 0.0, t.y))
		if k >= from and k < to:
			_tower(seg, r, k)
	seg["centre"] = pos[(from + to) / 2]
	_commit(seg)
	segments.append(seg)


func _batch(seg: Dictionary, key: String) -> SurfaceTool:
	if not seg["batches"].has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		seg["batches"][key] = st
	return seg["batches"][key]


## A triangle whose front faces `facing` (Godot's front faces wind clockwise).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(facing) > 0.0:
		var p := b
		b = c
		c = p
		var u := ub
		ub = uc
		uc = u
	else:
		n = -n
	n = n.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


## A quad a-b-c-d (in order round its edge), drawn and optionally made solid.
func _quad(seg: Dictionary, key: String, q: Array[Vector3], uv: Array[Vector2], facing: Vector3, solid := false) -> void:
	var st := _batch(seg, key)
	_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], facing)
	_tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], facing)
	if solid:
		seg["faces"].append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))


## A level foot's road-surface collision (`foot_flat`): over the water never under the street's level (y 0), cut at
## the coast, so at the seawall's line it meets the ground flush; over the land as drawn (a `buried` stretch, still
## under the street, has none there: the ground carries it).
func _street_solid(seg: Dictionary, q: Array, buried: bool) -> void:
	var land: Array[bool] = []
	var wet := false
	for p: Vector3 in q:
		var on_land := w != null and not is_nan(w.terrain_at(p))
		land.append(on_land)
		wet = wet or not on_land
	if not wet:
		if not buried:
			seg["faces"].append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
		return
	# The part over the water (the quad cut where its edges cross the coast), never under the street; the part over
	# the land is left to the ground (raising it to the street made the car hop where the two met).
	var poly := PackedVector3Array()
	for i in q.size():
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % q.size()]
		if not land[i]:
			poly.append(Vector3(a.x, maxf(a.y, 0.0), a.z))
		if land[i] != land[(i + 1) % q.size()]:
			var lo := 0.0
			var hi := 1.0
			for n in 12:
				var m := (lo + hi) / 2.0
				if (not is_nan(w.terrain_at(a.lerp(b, m)))) == land[i]:
					lo = m
				else:
					hi = m
			var x := a.lerp(b, (lo + hi) / 2.0)
			poly.append(Vector3(x.x, maxf(x.y, 0.0), x.z))
	for n in range(1, poly.size() - 1):
		seg["faces"].append_array(PackedVector3Array([poly[0], poly[n], poly[n + 1]]))


## One stretch of deck from cross-section k to nk: road surface, barriers or
## open edges, the slab's sides and underside, and the lane markings.
func _deck(seg: Dictionary, r: Dictionary, k: int, nk: int) -> void:
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var ground: PackedFloat32Array = r["ground"]
	var open: PackedByteArray = r["open"]
	# A slip road's level foot (`foot_flat`, road audit round 4): the deck is held a few cm under the street to the
	# seawall's line, so a wheel leaving the land's ground dropped 3-7 cm onto it, and where an outer lane crossed the
	# line obliquely no section was built yet (a hole). Over the water its collision is kept at the street's level at
	# least (`_street_solid`); the drawn deck is unchanged.
	var level_foot: bool = r["spec"].has("foot_flat")
	if pos[k].y < ground[k] and pos[nk].y < ground[nk]:
		if level_foot:
			var half_k: PackedFloat32Array = r["half"]
			_street_solid(seg, [_at(r, k, -half_k[k]), _at(r, k, half_k[k]), _at(r, nk, half_k[nk]), _at(r, nk, -half_k[nk])], true)
		return                                  # the foot of a climb, still under the street
	if half[k] < 0.02 and half[nk] < 0.02:
		return                                  # the tip of a merge
	var spec: Dictionary = r["spec"]
	var ends := [k, nk]
	var s0: float = (r["s"] as PackedFloat32Array)[k]
	var s1 := s0 + pos[k].distance_to(pos[nk])
	var v := [s0 / 4.0, s1 / 4.0]
	if spec.has("banks"):
		_channel(seg, r, k, nk, v)
		return
	var graded: PackedByteArray = r["graded"]
	var carried := graded[k] == 1 and graded[nk] == 1     # the graded ground is the driving surface
	var bare: PackedByteArray = r["bare"]
	var bh: float = spec.get("barrier_h", BARRIER_H)

	# Road surface, cut into strips across so vertex lighting has points to work with.
	var across := maxi(1, ceili(maxf(half[k], half[nk]) * 2.0 / 3.0))
	for j in across:
		var u0 := -1.0 + 2.0 * float(j) / float(across)
		var u1 := -1.0 + 2.0 * float(j + 1) / float(across)
		var q: Array[Vector3] = [_at(r, k, u0 * half[k]), _at(r, k, u1 * half[k]), _at(r, nk, u1 * half[nk]), _at(r, nk, u0 * half[nk])]
		var uv: Array[Vector2] = [Vector2(u0 * half[k] / 4.0, v[0]), Vector2(u1 * half[k] / 4.0, v[0]), Vector2(u1 * half[nk] / 4.0, v[1]), Vector2(u0 * half[nk] / 4.0, v[1])]
		_quad(seg, spec.get("surface", "road"), q, uv, Vector3.UP, not carried and not level_foot)
		if level_foot and not carried:
			_street_solid(seg, q, false)

	var neon := "road_stripe%d" % int(spec.get("neon", 1))   # since 30 Nov a dull reflective stripe, not a lit tube
	var outer := [0.0, 0.0]          # how far out each side's outer face is, per end (filled below)
	for b in 2:
		var s := 1.0 if b == 0 else -1.0
		var is_open := (open[k] & (1 << b)) != 0 or (open[nk] & (1 << b)) != 0
		var is_bare := (bare[k] & (1 << b)) != 0 or (bare[nk] & (1 << b)) != 0
		var raised := pos[k].y > ground[k] + 0.15 and pos[nk].y > ground[nk] + 0.15
		if raised and spec.get("edge_land", false):
			# `edge_land` (road audit round 3, the slip roads' level feet): a side's barrier starts only where that
			# edge has left the land, not the middle (an angled foot's barrier stood a metre into the waterfront).
			for e in ends:
				var land: float = w.terrain_at(_at(r, e, s * half[e]))
				if not is_nan(land) and pos[e].y < land + 0.15:
					raised = false
		var barrier := not is_open and not is_bare and raised
		var tops: Array[float] = []
		var offs: Array[float] = []
		for e in ends:
			offs.append(s * (half[e] + (BARRIER_W if barrier else 0.0)))
			tops.append(pos[e].y + (bh if barrier else 0.0))
		if barrier:
			var q_in: Array[Vector3] = [_at(r, k, s * half[k]), _at(r, nk, s * half[nk]), _at(r, nk, s * half[nk], bh), _at(r, k, s * half[k], bh)]
			_quad(seg, "concrete", q_in, _wall_uv(v, 0.0, bh), -right[k] * s, true)
			var q_top: Array[Vector3] = [_at(r, k, s * half[k], bh), _at(r, nk, s * half[nk], bh), _at(r, nk, offs[1], bh), _at(r, k, offs[0], bh)]
			_quad(seg, "concrete", q_top, _wall_uv(v, 0.0, BARRIER_W), Vector3.UP, true)
			# The stripe along the top, raised a touch so it never fights the concrete.
			var mid0 := s * (half[k] + BARRIER_W / 2.0)
			var mid1 := s * (half[nk] + BARRIER_W / 2.0)
			var q_neon: Array[Vector3] = [_at(r, k, mid0 - 0.23, bh + 0.03), _at(r, nk, mid1 - 0.23, bh + 0.03), _at(r, nk, mid1 + 0.23, bh + 0.03), _at(r, k, mid0 + 0.23, bh + 0.03)]
			_quad(seg, neon, q_neon, _wall_uv(v, 0.0, 1.0), Vector3.UP)
			# A second line low on the outside face, so the edge reads from beside and below too.
			var q_edge: Array[Vector3] = [_at(r, k, offs[0] + 0.02 * s, 0.35), _at(r, nk, offs[1] + 0.02 * s, 0.35), _at(r, nk, offs[1] + 0.02 * s, 0.6), _at(r, k, offs[0] + 0.02 * s, 0.6)]
			_quad(seg, neon, q_edge, _wall_uv(v, 0.0, 1.0), right[k] * s)
		# Outer face, down to the slab's underside, or to the ground where the deck is low.
		var bottoms: Array[float] = []
		for e in ends:
			bottoms.append(ground[e] if pos[e].y - ground[e] < SKIRT else pos[e].y - SLAB)
		var rows := maxi(1, ceili((tops[0] - bottoms[0]) / 2.0))
		for row in rows:
			var f0 := float(row) / float(rows)
			var f1 := float(row + 1) / float(rows)
			var q_out: Array[Vector3] = []
			for c in [[0, f0], [1, f0], [1, f1], [0, f1]]:
				var idx: int = c[0]
				var y := lerpf(tops[idx], bottoms[idx], c[1])
				var e: int = ends[idx]
				q_out.append(_at(r, e, offs[idx], y - pos[e].y))
			var uv_out: Array[Vector2] = [Vector2(v[0], q_out[0].y / 2.0), Vector2(v[1], q_out[1].y / 2.0), Vector2(v[1], q_out[2].y / 2.0), Vector2(v[0], q_out[3].y / 2.0)]
			# A bare edge the ground carries must not be solid, or it is a lip that stops a car; nor a level foot's edge
			# still about level with the street (round 4: its top edge at the street's level threw cars up).
			var low_edge := level_foot and not barrier and maxf(tops[0], tops[1]) < 0.15
			_quad(seg, "concrete", q_out, uv_out, right[k] * s, (barrier or not carried) and not low_edge)
		outer[b] = offs

	# Underside, where the deck stands clear of the ground.
	if pos[k].y - ground[k] >= SKIRT or pos[nk].y - ground[nk] >= SKIRT:
		var o0: Array = outer[0]
		var o1: Array = outer[1]
		var q_under: Array[Vector3] = [_at(r, k, o1[0], -SLAB), _at(r, k, o0[0], -SLAB), _at(r, nk, o0[1], -SLAB), _at(r, nk, o1[1], -SLAB)]
		_quad(seg, "concrete", q_under, _wall_uv(v, 0.0, 3.0), Vector3.DOWN, true)
		# Where the sides stop running down to the ground (SKIRT), the space under the deck opens: close it with an
		# abutment wall across, so nothing drives in under the deck into a wedge that narrows to nothing (the road
		# audit, 2 Dec 2026: under the Crown's ramps a car could drive under the deck until it jammed).
		var hk := pos[k].y - ground[k]
		var hn := pos[nk].y - ground[nk]
		if (hk < SKIRT) != (hn < SKIRT):
			var lo_i := 0 if hk < SKIRT else 1
			var e: int = ends[lo_i]
			var hi_e: int = ends[1 - lo_i]
			if pos[e].y - SLAB - ground[e] > 0.3:
				var a := _at(r, e, o1[lo_i], -SLAB)
				var b := _at(r, e, o0[lo_i], -SLAB)
				var toward := Vector3(pos[hi_e].x - pos[e].x, 0.0, pos[hi_e].z - pos[e].z).normalized()
				var q_end: Array[Vector3] = [Vector3(a.x, ground[e], a.z), Vector3(b.x, ground[e], b.z), b, a]
				var wd := a.distance_to(b)
				_quad(seg, "concrete", q_end, [Vector2(0, 0), Vector2(wd / 2.0, 0), Vector2(wd / 2.0, (b.y - ground[e]) / 2.0), Vector2(0, (a.y - ground[e]) / 2.0)], toward, true)

	_markings(seg, r, k, nk, v)


## Lane lines, dashed between lanes and solid at the edges and down the middle.
func _markings(seg: Dictionary, r: Dictionary, k: int, nk: int, v: Array) -> void:
	var half: PackedFloat32Array = r["half"]
	var open: PackedByteArray = r["open"]
	if minf(half[k], half[nk]) < 1.5:
		return
	var spec: Dictionary = r["spec"]
	var lanes: int = spec.get("lanes", 2)
	var lines: Array = []                 # [fraction across from -1 to 1, solid]
	if spec.has("lane_w"):
		_laid_markings(seg, r, k, nk, v)
		return
	for j in range(1, lanes):
		var f := -1.0 + 2.0 * float(j) / float(lanes)
		lines.append([f, lanes >= 4 and j == lanes / 2])
	for b in 2:
		if (open[k] & (1 << b)) == 0 and (open[nk] & (1 << b)) == 0:
			lines.append([1.0 if b == 0 else -1.0, true])
	for line in lines:
		var f: float = line[0]
		if not line[1] and k % 3 != 0:
			continue                          # dashes: 3 m painted, 6 m clear
		var inset := 0.4 * signf(f) if absf(f) > 0.99 else 0.0
		var o0 := f * half[k] - inset
		var o1 := f * half[nk] - inset
		var q: Array[Vector3] = [_at(r, k, o0 - 0.08, 0.02), _at(r, nk, o1 - 0.08, 0.02), _at(r, nk, o1 + 0.08, 0.02), _at(r, k, o0 + 0.08, 0.02)]
		_quad(seg, "marking", q, _wall_uv(v, 0.0, 0.16), Vector3.UP)


## Offsets from the centre line (metres, right positive) of each lane's middle, for a route
## with a lane layout (`lane_w`); the slip roads share their width evenly. Left half first.
static func lane_offsets(spec: Dictionary) -> Array[float]:
	var lanes: int = spec.get("lanes", 2)
	var out: Array[float] = []
	if not spec.has("lane_w"):
		var half: float = float(spec["width"]) / 2.0
		for j in lanes:
			out.append(((2.0 * j + 1.0) / float(lanes) - 1.0) * half)
		return out
	var lw: float = spec["lane_w"]
	if spec.get("one_way", false):
		var shift: float = spec.get("lane_shift", 0.0)
		for j in lanes:
			out.append(shift + (float(j) - (lanes - 1) / 2.0) * lw)
		return out
	var mid: float = float(spec.get("median", 0.0)) / 2.0
	var each := lanes / 2
	for j in lanes:
		if j < each:
			out.append(-(mid + (float(each - j) - 0.5) * lw))
		else:
			out.append(mid + (float(j - each) + 0.5) * lw)
	return out


## Lines for a laid-out route: dashed between lanes, two solid lines either side of the median,
## solid edge lines at the outer lanes' edges. Each line is where the layout puts it; where the
## deck is narrower (a merge or diverge tapering, a lane dropped) a line that no longer fits ends.
func _laid_markings(seg: Dictionary, r: Dictionary, k: int, nk: int, v: Array) -> void:
	var half: PackedFloat32Array = r["half"]
	var open: PackedByteArray = r["open"]
	var spec: Dictionary = r["spec"]
	var lw: float = spec["lane_w"]
	var mid: float = float(spec.get("median", 0.0)) / 2.0
	var each: int = int(spec.get("lanes", 2)) / 2
	var lines: Array = []                 # [offset, solid, side bit or -1]
	if spec.get("one_way", false):
		var offs := lane_offsets(spec)
		for j in range(1, offs.size()):
			lines.append([(offs[j - 1] + offs[j]) / 2.0, false, -1])
		lines.append([offs[offs.size() - 1] + lw / 2.0, true, 0])
		lines.append([offs[0] - lw / 2.0, true, 1])
	elif mid > 0.15:
		lines.append([mid - 0.12, true, -1])
		lines.append([-(mid - 0.12), true, -1])
	else:
		lines.append([0.0, true, -1])
	if not spec.get("one_way", false):
		for j in range(1, each):
			lines.append([mid + j * lw, false, -1])
			lines.append([-(mid + j * lw), false, -1])
		lines.append([mid + each * lw, true, 0])
		lines.append([-(mid + each * lw), true, 1])
	for line in lines:
		var o: float = line[0]
		var side: int = line[2]
		if side >= 0 and ((open[k] & (1 << side)) != 0 or (open[nk] & (1 << side)) != 0):
			continue
		if not line[1] and k % 3 != 0:
			continue                          # dashes: 3 m painted, 6 m clear
		var room := minf(half[k], half[nk]) - 0.3
		if absf(o) > room:
			continue
		var q: Array[Vector3] = [_at(r, k, o - 0.09, 0.02), _at(r, nk, o - 0.09, 0.02), _at(r, nk, o + 0.09, 0.02), _at(r, k, o + 0.09, 0.02)]
		_quad(seg, "marking", q, _wall_uv(v, 0.0, 0.18), Vector3.UP)


## One stretch of a banked channel ("banks"): a flat floor, solid banks rising each side
## and a coping along their tops, with the ends of the banks closed off. The bank starts
## a little under the floor, so a car rolling across the floor (carried by the graded
## ground) meets its slope and not an edge.
func _channel(seg: Dictionary, r: Dictionary, k: int, nk: int, v: Array) -> void:
	var spec: Dictionary = r["spec"]
	var half: PackedFloat32Array = r["half"]
	var right: PackedVector3Array = r["right"]
	var graded: PackedByteArray = r["graded"]
	var carried := graded[k] == 1 and graded[nk] == 1
	var bank: Vector2 = spec["banks"]
	var floor_key: String = spec.get("surface", "concrete")
	var across := maxi(1, ceili(maxf(half[k], half[nk]) * 2.0 / 3.0))
	for j in across:
		var u0 := -1.0 + 2.0 * float(j) / float(across)
		var u1 := -1.0 + 2.0 * float(j + 1) / float(across)
		var q: Array[Vector3] = [_at(r, k, u0 * half[k]), _at(r, k, u1 * half[k]), _at(r, nk, u1 * half[nk]), _at(r, nk, u0 * half[nk])]
		var uv: Array[Vector2] = [Vector2(u0 * half[k] / 4.0, v[0]), Vector2(u1 * half[k] / 4.0, v[0]), Vector2(u1 * half[nk] / 4.0, v[1]), Vector2(u0 * half[nk] / 4.0, v[1])]
		_quad(seg, floor_key, q, uv, Vector3.UP, not carried)
	# Each side, as (out from the floor's edge, up) pairs: under the floor, up the bank in two
	# strips, along the coping, then down its outer face into the ground.
	var profile := [Vector2(-0.3, -0.15), Vector2(bank.y * 0.5, bank.x * 0.5), Vector2(bank.y, bank.x),
		Vector2(bank.y + RIM, bank.x), Vector2(bank.y + RIM, bank.x - BURY)]
	var bank_key: String = spec.get("bank", floor_key)
	var keys := [bank_key, bank_key, spec.get("rim", "concrete"), "concrete"]
	var solid := [true, true, not carried, false]
	for b in 2:
		var s := 1.0 if b == 0 else -1.0
		for m in 4:
			var a: Vector2 = profile[m]
			var c: Vector2 = profile[m + 1]
			var q: Array[Vector3] = [_at(r, k, s * (half[k] + a.x), a.y), _at(r, nk, s * (half[nk] + a.x), a.y),
				_at(r, nk, s * (half[nk] + c.x), c.y), _at(r, k, s * (half[k] + c.x), c.y)]
			var w0: float = (a - profile[0]).length() if m < 2 else a.x
			var w1: float = (c - profile[0]).length() if m < 2 else c.x
			var uv: Array[Vector2] = [Vector2(v[0], w0 / 4.0), Vector2(v[1], w0 / 4.0), Vector2(v[1], w1 / 4.0), Vector2(v[0], w1 / 4.0)]
			var facing := Vector3.UP if m < 3 else right[k] * s
			if m < 2:
				facing = (Vector3.UP * bank.y - right[k] * s * bank.x).normalized()
			_quad(seg, keys[m], q, uv, facing, solid[m])
		# The open ends of the bank, so nothing can be seen (or driven) under it.
		for e in [[k, -1], [nk, 1]]:
			var at: int = e[0]
			var is_end := (at == 0) if e[1] < 0 else (_next(r, at) < 0)
			if not is_end:
				continue
			var along := Vector3(right[at].z, 0.0, -right[at].x) * float(e[1])
			var root := _at(r, at, s * (half[at] + 0.3), -0.6)
			for m in 4:
				var a: Vector2 = profile[m]
				var c: Vector2 = profile[m + 1]
				var q: Array[Vector3] = [root, _at(r, at, s * (half[at] + a.x), a.y), _at(r, at, s * (half[at] + c.x), c.y), root]
				var uv: Array[Vector2] = [Vector2(0.3, -0.3), Vector2(a.x / 2.0, a.y / 2.0), Vector2(c.x / 2.0, c.y / 2.0), Vector2(0.3, -0.3)]
				var st := _batch(seg, "concrete")
				_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], along)
				seg["faces"].append_array(PackedVector3Array([q[0], q[1], q[2]]))


## A point on cross-section k: `off` metres to the right of centre (level distance), `up`
## above the deck's surface there, which is tilted by the bank.
func _at(r: Dictionary, k: int, off: float, up := 0.0) -> Vector3:
	var lift := up - off * (r["tilt"] as PackedFloat32Array)[k]
	return (r["pos"] as PackedVector3Array)[k] + (r["right"] as PackedVector3Array)[k] * off + Vector3(0.0, lift, 0.0)


func _wall_uv(v: Array, a: float, b: float) -> Array[Vector2]:
	return [Vector2(v[0], a / 2.0), Vector2(v[1], a / 2.0), Vector2(v[1], b / 2.0), Vector2(v[0], b / 2.0)]


## The frame of cross-section k: right, up, along.
func _frame(r: Dictionary, k: int) -> Basis:
	var x: Vector3 = (r["right"] as PackedVector3Array)[k]
	return Basis(x, Vector3.UP, Vector3(x.z, 0.0, -x.x))


## The same, tilted with the deck: x runs across the surface, y is its normal.
func _deck_frame(r: Dictionary, k: int) -> Basis:
	var x: Vector3 = (r["right"] as PackedVector3Array)[k]
	var across := Vector3(x.x, -(r["tilt"] as PackedFloat32Array)[k], x.z).normalized()
	var along := Vector3(x.z, 0.0, -x.x)
	return Basis(across, across.cross(along), along)


## A box in any orientation, its faces cut about every 2.5 m for vertex lighting.
## `size` is along the basis axes. The underside is left out unless `under`.
func _obox(seg: Dictionary, key: String, centre: Vector3, axes: Basis, size: Vector3, under := false, tile := 2.0) -> void:
	var st := _batch(seg, key)
	for a in 3:
		for sg in [-1.0, 1.0]:
			if a == 1 and sg < 0.0 and not under:
				continue
			var n: Vector3 = axes[a] * sg
			var ua := (a + 1) % 3
			var va := (a + 2) % 3
			var lu: float = size[ua]
			var lv: float = size[va]
			var nu := clampi(ceili(lu / 2.5), 1, 12)
			var nv := clampi(ceili(lv / 2.5), 1, 12)
			var face: Vector3 = centre + n * size[a] / 2.0
			for i in nu:
				for j in nv:
					var q: Array[Vector3] = []
					var uv: Array[Vector2] = []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var fu := float(c[0]) / float(nu)
						var fv := float(c[1]) / float(nv)
						q.append(face + axes[ua] * (fu - 0.5) * lu + axes[va] * (fv - 0.5) * lv)
						uv.append(Vector2(fu * lu / tile, fv * lv / tile) if tile > 0.0 else Vector2(fu, fv))
					_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], n)
					_tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], n)


## A thin box from a to b, for cables and arms.
func _beam(seg: Dictionary, key: String, a: Vector3, b: Vector3, thick: float) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.UP).normalized()
	_obox(seg, key, (a + b) / 2.0, Basis(x, x.cross(z), z), Vector3(thick, thick, a.distance_to(b)), true, 0.0)


func _solid_box(seg: Dictionary, centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	seg["body"].add_child(cs)


## Where route i's supports stand, worked out once the decks are planned (so other plans can
## keep clear of them: `pylon_spots`). Every `pylons` metres a bent: one column under a narrow
## deck, two under a wide one, and a crosshead. Where a lower deck runs under the spot the bent
## straddles it: its legs step out along the crosshead to stand clear of that deck on both
## sides (up to STRADDLE_REACH beyond the edge), or the bent is left out.
func _plan_pylons(i: int) -> void:
	var r: Dictionary = routes[i]
	var spacing: float = r["spec"].get("pylons", 0.0)
	if spacing <= 0.0:
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var dist: PackedFloat32Array = r["s"]
	var phase: float = r["spec"].get("pylon_phase", 0.0)
	var out: Array = []
	for k in range(1, pos.size()):
		if floori((dist[k] - phase) / spacing) == floori((dist[k - 1] - phase) / spacing):
			continue
		var p := pos[k]
		if half[k] < 1.5 or p.y - SLAB < 0.0:
			continue
		var legs: Array = [0.0] if half[k] <= BENT_HALF else [-0.45 * half[k], 0.45 * half[k]]
		var blocked := false
		for o in legs:
			blocked = blocked or _under(p + right[k] * o, p.y, i) or _kept(p + right[k] * o)
		var straddle := false
		if blocked:
			var reach := half[k] + STRADDLE_REACH
			var lo := INF
			var hi := -INF
			var o := -reach
			while o <= reach:
				if _under(p + right[k] * o, p.y, i) or _kept(p + right[k] * o):
					lo = minf(lo, o)
					hi = maxf(hi, o)
				o += 0.5
			var left := lo - PIER / 2.0 - 0.5
			var right_leg := hi + PIER / 2.0 + 0.5
			if left < -reach or right_leg > reach or _blocked(p + right[k] * left, p.y, i) or _blocked(p + right[k] * right_leg, p.y, i):
				continue
			legs = [left, right_leg]
			straddle = true
		if r["spec"].has("clear_of") and _near_any(r["spec"]["clear_of"], p, right[k], legs):
			continue
		out.append({"k": k, "legs": legs, "straddle": straddle})
	r["pylons"] = out


## True if a leg of a bent at p (offsets `legs` along `right`) stands within a `clear_of` circle.
func _near_any(clear: Array, p: Vector3, right: Vector3, legs: Array) -> bool:
	for o in legs:
		var at: Vector3 = p + right * float(o)
		for c in clear:
			if Vector2(at.x, at.z).distance_to(c[0]) < float(c[1]):
				return true
	return false


func _blocked(p: Vector3, top: float, skip: int) -> bool:
	return _under(p, top, skip) or _kept(p)


## No column of ours at p: a district street (`_street`), or Kiln Stack's decks (plan.gd), whose own columns carry
## them: anywhere inside the Midline's footprint, or near one of its column spots.
func _kept(p: Vector3) -> bool:
	return _street(p) or _kiln(p)


func _kiln(p: Vector3) -> bool:
	var uv := Plan.kiln_local(p)
	if Plan.mid_block(floori(uv.x / Plan.KILN_PITCH), floori(uv.y / Plan.KILN_PITCH)):
		return true
	if absf(uv.x) > Plan.KILN_LAND.x + 60.0 or absf(uv.y) > Plan.KILN_LAND.y + 60.0:
		return false
	if kiln_cols.is_empty():
		kiln_cols = Plan.kiln_columns()
	var clear := Plan.KILN_COL_R + 0.5 + PIER / 2.0 + 0.5
	for c in kiln_cols:
		if Vector2(p.x - c.x, p.z - c.y).length() < clear:
			return true
	return false


## True if a district's street (expansion/outlands.gd: a district's `on_road`) runs at p, with its
## kerb strips and room for a column: no column stands there. Before the districts are planned
## (or with no world, as in a roads-only test) there are none.
func _street(p: Vector3) -> bool:
	if not streets_known:
		return false
	for d in w.outlands.districts:
		if d.has_method("on_road") and d.on_road(Vector3(p.x, 0.0, p.z), STREET_PAD + PIER / 2.0):
			return true
	return false


## Plans the supports again once the districts know their streets (outlands.plan runs after ours),
## so no column stands on a street. Runs at most once, before anything is built or listed.
func _settle_pylons() -> void:
	if streets_known or w == null or w.get("outlands") == null or w.outlands.districts.is_empty():
		return
	streets_known = true
	for i in routes.size():
		_plan_pylons(i)


## True if some other deck, lower than `top` by more than a slab and a crosshead, covers the
## point p (its edge and barrier plus STRADDLE_CLEAR counted), so no column may stand there.
func _under(p: Vector3, top: float, skip: int) -> bool:
	for hit in grid.get(Vector2i(floori(p.x / HASH), floori(p.z / HASH)), []):
		var i: int = hit[0]
		if i == skip:
			continue
		var r: Dictionary = routes[i]
		var k: int = hit[1]
		var nk := _next(r, k)
		var pos: PackedVector3Array = r["pos"]
		var a := pos[k]
		var b := pos[nk]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001)
		if t < -0.2 or t > 1.2:
			continue
		t = clampf(t, 0.0, 1.0)
		var c := a.lerp(b, t)
		var half := lerpf((r["half"] as PackedFloat32Array)[k], (r["half"] as PackedFloat32Array)[nk], t)
		if half < 0.05:
			continue
		var across := absf(Vector2(p.x - c.x, p.z - c.z).dot(Vector2(-ab.y, ab.x).normalized()))
		if across <= half + BARRIER_W + STRADDLE_CLEAR + PIER / 2.0 and c.y < top - 2.5:
			return true
	return false


## Every support of every route as [Vector2 (x, z), radius]: the columns of the bents and the
## legs of the cable-stayed towers. Ready after plan(); for the districts, to keep clear of them.
## (Bents whose deck turns out to lie on graded ground are not built and not listed.)
func pylon_spots() -> Array:
	_settle_pylons()
	var out: Array = []
	for r in routes:
		var pos: PackedVector3Array = r["pos"]
		var right: PackedVector3Array = r["right"]
		var graded: PackedByteArray = r["graded"]
		for bent in r["pylons"]:
			var k: int = bent["k"]
			if graded[k] == 1 or pos[k].y < SKIRT:
				continue
			for o in bent["legs"]:
				var at: Vector3 = pos[k] + right[k] * float(o)
				out.append([Vector2(at.x, at.z), PIER * 0.75 + 0.5])
		for t in r["spec"].get("towers", []):
			var k := _nearest(r, Vector3(t.x, 0.0, t.y))
			var off: float = (r["half"] as PackedFloat32Array)[k] + BARRIER_W + 1.6
			for s in [-1.0, 1.0]:
				var at: Vector3 = pos[k] + right[k] * s * off
				out.append([Vector2(at.x, at.z), 2.0])
	return out


## A bent: columns from the sea bed (or street) to a crosshead under the deck.
func _pylon(seg: Dictionary, r: Dictionary, bent: Dictionary) -> void:
	var k: int = bent["k"]
	var p: Vector3 = (r["pos"] as PackedVector3Array)[k]
	var ground: float = (r["ground"] as PackedFloat32Array)[k]
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var under := p.y - SLAB
	if under - ground < SKIRT - SLAB or half < 1.5:
		return
	var axes := _frame(r, k)
	var legs: Array = bent["legs"]
	var cap := 0.9 if legs.size() == 1 else 1.3
	var top := under - cap
	for o in legs:
		var at: Vector3 = p + axes.x * float(o)
		var lg: float = w.terrain_at(at) if w != null else NAN
		var low: float = (island.SEA_Y if is_nan(lg) else lg) - 0.6
		if graded_at(r, k):
			low = ground - 0.6
		var tall: float = top - float(o) * (r["tilt"] as PackedFloat32Array)[k] - low
		if tall < 0.5:
			continue
		var size := Vector3(1.8 if half > 4.5 else 1.2, tall, 1.2) if legs.size() == 1 else Vector3(PIER, tall, PIER)
		_obox(seg, "concrete", Vector3(at.x, low + tall / 2.0, at.z), axes, size)
		_solid_box(seg, Vector3(at.x, low + tall / 2.0, at.z), axes, size)
	var lo := minf(-half, float(legs[0]) - PIER / 2.0 - 0.4)
	var hi := maxf(half, float(legs[legs.size() - 1]) + PIER / 2.0 + 0.4)
	var mid := (lo + hi) / 2.0
	var centre := _at(r, k, mid, -SLAB - cap / 2.0)
	_obox(seg, "concrete", centre, _deck_frame(r, k), Vector3(hi - lo, cap, 1.6), true)
	if bent["straddle"]:
		_solid_box(seg, centre, _deck_frame(r, k), Vector3(hi - lo, cap, 1.6))


func graded_at(r: Dictionary, k: int) -> bool:
	return (r["graded"] as PackedByteArray)[k] == 1


## A street lamp standing on the barrier on side `s`, leaning out over the road.
func _lamp(seg: Dictionary, r: Dictionary, k: int, s: float) -> void:
	var open: PackedByteArray = r["open"]
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var ground: float = (r["ground"] as PackedFloat32Array)[k]
	var p: Vector3 = (r["pos"] as PackedVector3Array)[k]
	if (open[k] & (1 << (0 if s > 0.0 else 1))) != 0 or half < 2.0 or p.y < ground + 1.0:
		return
	var axes := _deck_frame(r, k)       # the pole stands square to the tilted deck
	var right: Vector3 = axes.x * s
	var foot := _at(r, k, s * (half + BARRIER_W / 2.0), r["spec"].get("barrier_h", BARRIER_H))
	var bare := ((r["bare"] as PackedByteArray)[k] & (1 << (0 if s > 0.0 else 1))) != 0
	if r["spec"].has("banks"):
		var bank: Vector2 = r["spec"]["banks"]
		foot = _at(r, k, s * (half + bank.y + RIM / 2.0), bank.x)    # on the coping
	elif bare:
		if (r["graded"] as PackedByteArray)[k] == 0:
			return                          # nothing to stand on beside a bare raised deck
		foot = _at(r, k, s * (half + 1.2))  # on the ground beside the road
	var cool: bool = r["spec"].get("light", "warm") == "cool"
	var top := foot + axes.y * (LAMP_UP - 0.05)
	_obox(seg, "metal", foot + axes.y * LAMP_UP / 2.0, axes, Vector3(0.18, LAMP_UP, 0.18))
	_beam(seg, "metal", top, top - right * 1.9, 0.12)
	_obox(seg, "lamp_cool" if cool else "lamp", foot - right * 1.7 + axes.y * (LAMP_UP - 0.18), axes, Vector3(0.5, 0.14, 0.7), true, 0.0)
	island._light(foot - right * 2.2 + axes.y * (LAMP_UP - 0.9), Color(0.6, 0.9, 1.0) if cool else Color(1.0, 0.78, 0.5), 1.0)


## A tower straddling the deck with cable stays fanning down to both barriers.
func _tower(seg: Dictionary, r: Dictionary, k: int) -> void:
	var pos: PackedVector3Array = r["pos"]
	var p := pos[k]
	var half: float = (r["half"] as PackedFloat32Array)[k]
	var ground: float = (r["ground"] as PackedFloat32Array)[k]
	var axes := _frame(r, k)
	var neon := Color(0.85, 0.88, 0.9)    # floodlit white (30 Nov): the colour is in the paint, not the light
	var key := "road_stripe%d" % int(r["spec"].get("neon", 1))
	var leg_off := half + BARRIER_W + 1.6
	var top := p.y + 30.0
	var low := ground - 0.6
	for s in [-1.0, 1.0]:
		var leg: Vector3 = Vector3(p.x, (low + top) / 2.0, p.z) + axes.x * s * leg_off
		var size := Vector3(2.0, top - low, 2.4)
		_obox(seg, "concrete", leg, axes, size)
		_solid_box(seg, leg, axes, size)
		_obox(seg, key, leg - axes.x * s * 1.02, axes, Vector3(0.12, top - low - 4.0, 0.3), false, 0.0)
		_obox(seg, "beacon", Vector3(leg.x, top + 0.4, leg.z), axes, Vector3(0.7, 0.7, 0.7), false, 0.0)
		island._light(p + axes.x * s * (half - 1.0) + Vector3(0.0, 4.0, 0.0), neon, 1.2)
		# Stays: from high on the leg down to the barrier, four each way.
		var anchor: Vector3 = Vector3(p.x, top - 3.0, p.z) + axes.x * s * (leg_off - 0.6)
		for m in [4, 8, 12, 16]:
			for d in [-1, 1]:
				var e := posmod(k + d * m, pos.size())
				_beam(seg, key, anchor, _at(r, e, s * (half + BARRIER_W / 2.0), BARRIER_H + 0.1), 0.12)
	_obox(seg, "concrete", Vector3(p.x, top - 1.0, p.z), axes, Vector3(2.0 * leg_off + 2.0, 1.6, 1.8), true)
	_obox(seg, key, Vector3(p.x, top - 1.9, p.z), axes, Vector3(2.0 * leg_off - 2.0, 0.14, 0.3), true, 0.0)


func _commit(seg: Dictionary) -> void:
	for key in seg["batches"]:
		var d: Dictionary = island.defs[key]
		var m := ShaderMaterial.new()
		m.shader = w.SHADER
		m.set_shader_parameter("albedo_tex", d["tex"])
		m.set_shader_parameter("tint", d["tint"])
		m.set_shader_parameter("emission", d["emission"])
		m.set_shader_parameter("fog_color", w.FOG)
		var mi := MeshInstance3D.new()
		mi.mesh = seg["batches"][key].commit()
		mi.material_override = m
		add_child(mi)
		seg["mats"].append(m)
	var faces: PackedVector3Array = seg["faces"]
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.shape = shape
		seg["body"].add_child(cs)
	seg.erase("batches")
	seg.erase("faces")
