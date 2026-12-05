extends RefCounted
## The new highways (piece 1 of the world expansion, 30 Nov 2026): the east bridge from the ring
## to the Saltflats, the Knot (a stacked interchange on the Saltflats' west side) and the ramps
## from it down to the district's streets. Plain roads.gd route entries: roads.gd `all()` appends
## `routes()` after its own, so these can diverge from and merge into the ring and each other.
##
## Read with plan.gd (the shared numbers). The Knot at plan.KNOT stacks four road levels over its
## centre, about (590, 70): the ground (the Saltflats' Knot Sump) at 0, the loop's run east under
## everything at 9, the arterial (the east bridge carrying on) at 18 and the north spur at 27.
##   east bridge         leaves the ring's east side going north, sweeps east over the water at
##                       MIDLINE (14), lands on the Saltflats and climbs to 18 over the centre
##   arterial south stub carries straight on from the bridge, sweeps south and comes down to the
##                       "flats south" portal (piece 3 carries it on)
##   north spur stub     from the "flats north" portal up to 27, south over the centre, narrowing
##   knot loop           carries straight on from the spur: a 270-degree loop down to 9, east under
##                       the centre and down to the "flats knot east" portal
##   knot flyover        leaves the bridge's north edge, swings north and merges into the spur
##                       (bridge to spur and back)
##   flats west ramp     leaves the bridge's south edge and comes down to the "flats west" portal
## Heights: `grade` routes, so a control point's y is a height to pass through (NAN: no say).
## Each ramp's last point is its portal, its last span along the portal's heading.

const Plan := preload("res://scripts/expansion/plan.gd")

const HW := Plan.HW_WIDTH
const MID := Plan.MIDLINE
const L1: float = Plan.KNOT_LEVELS[1]
const L2: float = Plan.KNOT_LEVELS[2]
const L3: float = Plan.KNOT_LEVELS[3]
const FOOT := -0.08          # a ramp's foot sits this far under the street, so it meets it flush
const WEST_OVER := 7.4       # the flats west ramp's height where it crosses the Perimeter Loop
const TOUCHDOWN := 103.0     # z where it reaches the ground, north of the street on z = 120
const WEST_C := Vector2(402.0, 80.0)        # the flats west ramp's first curve: concentric with the bridge's turn
const LANDING := 22.0        # and runs level for this long before it, so the grade has eased off at the street
const LOOP_C := Vector2(540.0, 130.0)
const LOOP_R := 50.0
const BRIDGE_C := Vector2(402.0, 80.0)      # the east bridge's quarter turn off the ring
const BRIDGE_R := 80.0
const EAST_J := Vector2(402.0, 0.0)        # (4 Dec 2026) where the bridge proper starts and its two ramps meet it
const EAST_OFF_C := Vector2(402.0, 92.5)    # the ramp off the ring: a right turn of EAST_OFF_R onto the bridge's south half
const EAST_OFF_R := 86.25
const FLY_R := 56.0                         # the flyover's sweep, from the heading its diverge run ends on
const FLY_A0 := 107.0                       # (the bridge's 23.5 degrees, less the run's drift outward)
const FLY_C := Vector2(500.0 + 0.292 * FLY_R, 7.5 - 0.956 * FLY_R)


static func routes() -> Array:
	var west: Vector3 = Plan.portal("flats west")[1]
	var east: Vector3 = Plan.portal("flats knot east")[1]
	var north: Vector3 = Plan.portal("flats north")[1]
	var south: Vector3 = Plan.portal("flats south")[1]
	var loop: Array = [Vector3(590, L3, 110)]
	loop.append_array(_arc(LOOP_C, LOOP_R, 0.0, 270.0, 11.25))
	loop[1].y = L3          # level for its first 20 m, so the descent rounds in after the join with the spur, not on it
	loop.append_array([Vector3(575, L1, 82), Vector3(640, NAN, 86),
		Vector3(east.x - LANDING, FOOT, east.z), Vector3(east.x, FOOT, east.z)])
	var out: Array = [
		{
			"name": "east bridge", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "bank": 6.0, "flat_ends": [true, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			# (4 Dec 2026, the junctions) From EAST_J, where the ramps off and on the ring meet it (`east bridge off` /
			# `east bridge on` below), east over the water at 14, lands on the Saltflats and climbs to 18 over the centre.
			"points": [Vector3(EAST_J.x, MID, EAST_J.y), Vector3(EAST_J.x + 14.0, MID, EAST_J.y)] + [
				Vector3(445, MID, 6), Vector3(500, NAN, 26), Vector3(560, L2, 55), Vector3(590, L2, 68), Vector3(620, L2, 79)],
		},
		{
			"name": "arterial south stub", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "bank": 0.0, "flat_ends": [true, true], "lead_in": true, "vcurves": [26.0, 40.0],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			# Straight on from the bridge, a 75 m radius sweep to the south, then down to the street. (2 Dec: the
			# descent starts at the bridge's end (7.5%, was 8.6%) and the sweep is not banked (was 6 degrees): a bank
			# fading in or out on the way down steepened the outer lanes to 12-13%. Steepest lane now 9.2%.)
			"points": [Vector3(620, L2, 79), Vector3(650, NAN, 90), Vector3(670.2, NAN, 101), Vector3(685.9, NAN, 117.5),
				Vector3(696, NAN, 138), Vector3(699.5, NAN, 160.5), Vector3(698, NAN, 200), Vector3(693, NAN, 240),
				Vector3(south.x, FOOT, south.z - LANDING), Vector3(south.x, FOOT, south.z)],
		},
		{
			"name": "north spur stub", "width": Plan.SPUR_WIDTH, "lanes": Plan.HW_LANES, "lane_w": 3.3, "median": 0.8,
			"grade": true, "flat_ends": [true, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 3,
			"widths": [Plan.SPUR_WIDTH, Plan.SPUR_WIDTH, Plan.SPUR_WIDTH, Plan.SPUR_WIDTH, Plan.SPUR_WIDTH, Plan.SPUR_WIDTH, 12.0],
			"points": [Vector3(north.x, FOOT, north.z), Vector3(north.x, FOOT, north.z + LANDING), Vector3(597, NAN, -180),
				Vector3(592, NAN, -60), Vector3(590, L3, 22), Vector3(590, L3, 70), Vector3(590, L3, 110)],
		},
		{
			"name": "knot loop", "width": 12.0, "lanes": 2, "grade": true, "bank": 8.0, "flat_ends": [true, true],
			"pylons": 26.0, "lamps": 26.0, "light": "cool", "neon": 3,
			"points": loop,
			# Widens to the portal street's 14 m carriageway over its landing, so the street's outer lanes run on to the
			# ramp instead of into its side (the road audit, 2 Dec 2026).
			"widths": _loop_widths(loop.size()),
		},
		{
			"name": "knot flyover", "width": 12.0, "lanes": 2, "grade": true, "bank": 6.0,
			"diverge": "east bridge", "merge": "north spur stub", "taper": 51.0,
			# It climbs off the bridge and must meet the spur going down at 9%: a crest that sheds 18% of grade. Laid out
			# between the two runs as one sag, straight and crest (roads.gd `_bridge_runs`), the crest at RUN_CREST; it
			# launched a car at 35 m/s where the old rounding was cut off by the merge run.
			"round_runs": true,
			"pylons": 26.0, "lamps": 26.0, "light": "cool", "neon": 3,
			# A left-hand sweep of FLY_R from the bridge's heading round to north, then the merge.
			"points": [Vector3(500, 0, 7.5)] + _arc(FLY_C, FLY_R, FLY_A0, 0.0, 7.13).slice(1) + [Vector3(573, 0, -58)],
		},
		{
			"name": "flats west ramp", "width": Plan.RAMP_WIDTH, "lanes": 2, "grade": true, "bank": 4.0,
			"diverge": "east bridge off", "taper": 51.0,
			"pylons": 26.0, "lamps": 26.0, "light": "warm", "neon": 2,
			# Off the inside of the bridge's quarter turn on a 60 m circle (WEST_C), over the Perimeter
			# Loop's west side high enough to clear it (WEST_OVER at x = 455), a right turn of 34 m round to
			# south beside the Loop, and down; it touches the ground north of the street on z = 120
			# (TOUCHDOWN) and runs on at street level (under the district's road surface) to the portal.
			# The portal is 9 m east of the Loop's carriageway, so that last turn cannot be wider.
			"vcurve": 24.0, "round_runs": true,
			"points": [Vector3(357.4, 0, 35.4)] + _arc(WEST_C, 60.0, 236.0, 290.0, 13.5) + [Vector3(438, NAN, 29.3),
				Vector3(455, WEST_OVER, 35.5), Vector3(465.3, NAN, 41.5), Vector3(472.8, NAN, 50.5), Vector3(476.9, NAN, 61.6),
				Vector3(477.2, NAN, 70), Vector3(475.5, NAN, 85), Vector3(west.x + 1.0, FOOT, TOUCHDOWN),
				Vector3(west.x, FOOT, west.z - LANDING), Vector3(west.x, FOOT, west.z)],
		},
	]
	# The ramps off and on the ring come right after the bridge: the flats west ramp leaves the one off.
	return out.slice(0, 1) + east_ramps() + out.slice(1)


## The east bridge's junction with the ring (4 Dec 2026; the user: cars vanished and the join made no sense for the
## way they moved). The bridge used to grow out of the ring's outer edge as a two-way road: its westbound lanes ran
## into the ring's northbound side head on, and the ring's cars had to cross them to get on. Now two one-way ramps,
## both on the ring's outer (northbound) carriageway: OFF leaves it going north and turns right onto the bridge's
## eastbound half; ON leaves the bridge's westbound half, turns right and merges into it further north. Both meet the
## bridge's first cross-section at EAST_J edge to edge (roads.gd `join_half`), so they read as its two carriageways.
static func east_ramps() -> Array:
	var off_arc := _arc(EAST_OFF_C, EAST_OFF_R, 180.0, 247.5, 22.5)
	for p in off_arc:
		p.y = MID
	return [
		{
			"name": "east bridge off", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"diverge": "ring", "taper": 90.0, "grade": true, "bank": 6.0, "flat_ends": [false, true],
			"join_half": {"route": "east bridge", "at": "end", "side": 1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": [Vector3(EAST_OFF_C.x - EAST_OFF_R, MID, EAST_OFF_C.y + 17.5)] + off_arc + [Vector3(EAST_J.x, MID, EAST_J.y)],
		},
		{
			"name": "east bridge on", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"merge": "ring", "taper": 60.0, "grade": true, "bank": 6.0, "flat_ends": [true, false],
			"join_half": {"route": "east bridge", "at": "start", "side": -1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": [Vector3(EAST_J.x, MID, EAST_J.y), Vector3(362, MID, -8.5), Vector3(341, MID, -12.5),
				Vector3(318.4, MID, -17.1), Vector3(300, MID, -28.8), Vector3(287, MID, -46.3)],
		},
	]


## Piece 2 (Kiln Stack, to the north). Kiln's portals give the heading a street leaves the district along, so these
## routes arrive the opposite way (`_into`): their last spans lie on the portal street's line, ending at the portal.
## Each 3+3 highway narrows to KILN_STREET over its last NARROW_LEN (the third lanes end), so it meets the deck street
## flush, edge to edge.
const KILN_STREET := Plan.KILN_STREET
const NARROW_LEN := 30.0
# Where a diverge's run ends, its centre line is already heading out from the route it leaves by atan(half the width
# / taper) (12 degrees for the north bridge, 15.5 for the kiln link): each bend starts on that heading, so it meets
# the run without a kink.
const NB_C := Vector2(-63.34, -408.42)      # the north bridge's left sweep off the ring (radius NB_R, 78.2 to 18 degrees)
const NB_R := 146.55
const NB_A0 := 78.23
const LINK_START := Vector3(572.65, NAN, -157.0)   # the kiln link: where its run beside the spur ends; 156 m straight on
const LINK_C := Vector2(303.67, -254.72)    # ... then a left bend of LINK_R (-13.1 to -72 degrees) over the water
const LINK_R := 239.76
const LINK_A0 := -13.12
const LINK_J_AT := 2                        # (4 Dec 2026) the kiln link proper starts at this point of its bend
const LINK_J_Y := 11.3                      # at this height (where the old link was)
const NB_IN_C := Vector2(-76.4, -412.5)     # the north bridge's ramp on: back round the old sweep (radius NB_IN_R) ...
const NB_IN_R := 154.0                      # ... to heading west beside the ring's north edge
const CW_C1 := Vector2(520.0, -345.15)      # the causeway: a left bend of 80 m out of the bridgehead (0 to -114 degrees) ...
const CW_C2 := Vector2(454.92, -491.31)     # ... and a right bend of 80 m (66 to 108) onto the line of Kiln's street
const CW_R := 80.0
const CW_TOP := 2.0          # the causeway's deck over the water (the sea is at -0.45)
const CW_WALL := -338.0      # z of the Saltflats' seawall where the causeway leaves it


static func kiln_routes() -> Array:
	var south: Array = Plan.portal("kiln mid south")
	var east: Array = Plan.portal("kiln mid east")
	var ground: Array = Plan.portal("kiln ground east")
	var hw_w := [HW, KILN_STREET, KILN_STREET]
	var link_arc := _arc(LINK_C, LINK_R, LINK_A0, -72.0, 9.0)
	var nb_j: Vector3 = _arc(NB_C, NB_R, 18.0, 18.0, 1.0)[0]
	nb_j.y = MID
	var nb_t := Vector3(sin(deg_to_rad(18.0)), 0.0, -cos(deg_to_rad(18.0)))
	var link_j: Vector3 = link_arc[LINK_J_AT]
	link_j.y = LINK_J_Y
	var a := deg_to_rad(LINK_A0 - 9.0 * LINK_J_AT)
	var link_t := Vector3(sin(a), 0.0, -cos(a))
	var cw_arcs := _arc(CW_C1, CW_R, 0.0, -114.0, 12.0) + _arc(CW_C2, CW_R, 66.0, 108.0, 10.5).slice(1)
	cw_arcs[0].y = FOOT        # level under the street until the bend starts, 7 m past the wall
	for i in range(2, cw_arcs.size()):
		cw_arcs[i].y = CW_TOP
	return [
		{
			"name": "north bridge", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "bank": 6.0, "flat_ends": [true, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			# (4 Dec 2026) From where its ramps off and on the ring meet it (the end of the old left sweep, NB_J), on
			# the deck street's line to the portal, level at 14.
			"points": [nb_j, nb_j + nb_t * 14.0] + _into(south).slice(1),
			"widths": [HW, HW, KILN_STREET, KILN_STREET],
		},
		{
			"name": "kiln link", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "bank": 6.0, "flat_ends": [true, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 3,
			# (4 Dec 2026) From LINK_J, where its ramps off and on the spur meet it, along the long left bend of 240 m
			# over the water and the causeway onto Kiln's deck street v = 0, climbing gently back to 14.
			"points": [link_j, link_j + link_t * 14.0] + link_arc.slice(LINK_J_AT + 1) + _into(east),
			"widths": _widths(link_arc.size() - LINK_J_AT + 1, hw_w),
		},
		{
			"name": "kiln causeway", "width": 14.0, "lanes": 4, "lane_w": 3.4, "median": 0.4,
			"grade": true, "bank": 4.0, "flat_ends": [true, true], "vcurve": 30.0,
			"pylons": 0.0, "lamps": 30.0, "light": "warm", "neon": 2,
			# From the Saltflats' x = 600 street (under its surface) out through the seawall, a left bend of 80 m and a
			# right one back onto the line of Kiln's ground street v = 48, low over the water, down to the shore.
			"points": [Vector3(600, FOOT, CW_WALL + 20.0), Vector3(600, FOOT, CW_WALL)] + cw_arcs + _into(ground, true),
		},
	]


## The north bridge's and the kiln link's junctions (4 Dec 2026; see east_ramps). The ring's outer carriageway on its
## north side runs west: OFF leaves it on the north-east corner going north-west and turns right onto the bridge's
## eastern half; ON leaves the bridge's western half, swings right round the old sweep and merges into it going west.
## The spur's western carriageway runs south (to the Knot) and the link lies west of the spur: ON leaves the link's
## western half and merges into the spur's western edge (where the link used to leave it); OFF leaves the spur's
## eastern (northbound) edge, stays level while the spur falls away toward its portal, crosses over it once there is
## headroom, and meets the link's eastern half.
static func kiln_ramps() -> Array:
	var in_arc := _arc(NB_IN_C, NB_IN_R, 30.0, 90.0, 15.0)
	for p in in_arc:
		p.y = MID
	var link_back := _arc(LINK_C, LINK_R - HW / 4.0, LINK_A0 - 9.0 * (LINK_J_AT - 1), LINK_A0, 9.0)
	var lead := LINK_START + Vector3(-0.974, 0.0, 0.227) * (HW / 4.0)
	return [
		{
			"name": "north bridge off", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"diverge": "ring", "taper": 60.0, "grade": true, "bank": 6.0, "flat_ends": [false, true],
			"join_half": {"route": "north bridge", "at": "end", "side": 1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": [Vector3(181.4, MID, -222.7), Vector3(142.0, MID, -257.0), Vector3(101.4, MID, -281.0),
				Vector3(88.7, MID, -296.4), Vector3(80.7, MID, -315.7), Vector3(78.5, MID, -333.0), Vector3(0, MID, 0)],
		},
		{
			"name": "north bridge on", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"merge": "ring", "taper": 60.0, "grade": true, "bank": 6.0, "flat_ends": [true, false],
			"join_half": {"route": "north bridge", "at": "start", "side": -1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": [Vector3(0, MID, 0)] + in_arc,
		},
		{
			"name": "kiln link off", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"diverge": "north spur stub", "taper": 45.0, "grade": true, "bank": 6.0, "flat_ends": [false, true],
			"join_half": {"route": "kiln link", "at": "end", "side": 1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 3,
			"points": [Vector3(615.5, NAN, -160.0), Vector3(619.0, NAN, -188.0), Vector3(619.5, 11.2, -214.0),
				Vector3(611.0, 11.4, -240.0), Vector3(592.0, NAN, -268.0), Vector3(560.0, NAN, -318.0), Vector3(0, LINK_J_Y, 0)],
		},
		{
			"name": "kiln link on", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"merge": "north spur stub", "taper": 45.0, "grade": true, "bank": 6.0, "flat_ends": [true, false],
			"round_runs": true,
			"join_half": {"route": "kiln link", "at": "start", "side": -1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 3,
			"points": [Vector3(0, LINK_J_Y, 0)] + link_back + [lead.lerp(link_back[link_back.size() - 1], 0.5), lead],
		},
	]


## The last control points of a route arriving at a Kiln portal, after the bend that brings it onto the portal
## street's line: (for a highway) where the narrowing starts and ends, and the portal itself. A ground road levels
## off at FOOT 10 m out.
static func _into(portal: Array, ground := false) -> Array:
	var at: Vector3 = portal[1]
	var h := deg_to_rad(float(portal[2]))
	var out := Vector3(sin(h), 0.0, -cos(h))          # along the street, away from the district
	if ground:
		var foot := Vector3(at.x, FOOT, at.z)
		return [foot + out * 10.0, foot]
	var y := at.y
	return [Vector3(at.x, y, at.z) + out * (NARROW_LEN + 15.0),
		Vector3(at.x, y, at.z) + out * 15.0, Vector3(at.x, y, at.z)]


## Widths per control point: `n` points of full width, then those of `_into`.
static func _widths(n: int, tail: Array) -> Array:
	var out: Array = []
	for i in n:
		out.append(HW)
	return out + tail


## Points every `step` degrees round a circle (centre c, radius r) from angle a0 to a1 (degrees; 0 is
## +x, 90 is +z), heights left to the profile (NAN).
static func _arc(c: Vector2, r: float, a0: float, a1: float, step: float) -> Array:
	var out: Array = []
	var n := maxi(1, roundi(absf(a1 - a0) / step))
	for i in n + 1:
		var t := deg_to_rad(lerpf(a0, a1, float(i) / float(n)))
		out.append(Vector3(c.x + r * cos(t), NAN, c.y + r * sin(t)))
	return out


## The knot loop's widths: 12 m, then 14 m (the Saltflats' carriageway) at its last two points, the landing.
static func _loop_widths(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(14.0 if i >= n - 2 else 12.0)
	return out


## The routes traffic runs along end to end (traffic.gd): the arterial through-line (since piece 3 on over the
## "flats south" portal and the water to Southshore: south_routes.gd).
const THROUGH := ["east bridge", "arterial south stub", "south arterial"]
## Piece 2's: each its own chain (both start in a diverge, so the first HIDE_START metres stay empty).
const KILN_THROUGH := [["north bridge"], ["kiln link"]]
## (4 Dec 2026) Every route traffic.gd's one network runs on: it hands cars between them where they join.
const TRAFFIC := ["east bridge", "arterial south stub", "south arterial", "east bridge off", "east bridge on",
	"north bridge", "north bridge off", "north bridge on", "kiln link", "kiln link off", "kiln link on",
	"north spur stub", "knot loop"]
