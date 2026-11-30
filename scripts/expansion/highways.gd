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
const LANDING := 22.0        # and runs level for this long before it, so the grade has eased off at the street
const LOOP_C := Vector2(540.0, 130.0)
const LOOP_R := 50.0


static func routes() -> Array:
	var west: Vector3 = Plan.portal("flats west")[1]
	var east: Vector3 = Plan.portal("flats knot east")[1]
	var north: Vector3 = Plan.portal("flats north")[1]
	var south: Vector3 = Plan.portal("flats south")[1]
	var loop: Array = [Vector3(590, L3, 110), Vector3(590, NAN, 130)]
	for a in [0, 45, 90, 135, 180, 225, 270]:
		var t := deg_to_rad(float(a))
		loop.append(Vector3(LOOP_C.x + LOOP_R * cos(t), NAN, LOOP_C.y + LOOP_R * sin(t)))
	loop.append_array([Vector3(575, L1, 82), Vector3(640, NAN, 86),
		Vector3(east.x - LANDING, FOOT, east.z), Vector3(east.x, FOOT, east.z)])
	return [
		{
			"name": "east bridge", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"diverge": "ring", "taper": 90.0, "grade": true, "bank": 6.0, "flat_ends": [false, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": [Vector3(322, MID, 100), Vector3(326, MID, 45), Vector3(345, MID, 10), Vector3(385, MID, -8),
				Vector3(440, MID, 0), Vector3(500, NAN, 26), Vector3(560, L2, 55), Vector3(590, L2, 68),
				Vector3(620, L2, 79)],
		},
		{
			"name": "arterial south stub", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "bank": 6.0, "flat_ends": [true, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": [Vector3(620, L2, 79), Vector3(650, L2, 90), Vector3(680, NAN, 115), Vector3(693, NAN, 160),
				Vector3(693, NAN, 220), Vector3(south.x, FOOT, south.z - LANDING), Vector3(south.x, FOOT, south.z)],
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
		},
		{
			"name": "knot flyover", "width": 12.0, "lanes": 2, "grade": true, "bank": 6.0,
			"diverge": "east bridge", "merge": "north spur stub", "taper": 51.0,
			"pylons": 26.0, "lamps": 26.0, "light": "cool", "neon": 3,
			"points": [Vector3(500, 0, 8), Vector3(528, NAN, 9), Vector3(552, NAN, -6), Vector3(566, NAN, -28),
				Vector3(573, 0, -50)],
		},
		{
			"name": "flats west ramp", "width": Plan.RAMP_WIDTH, "lanes": 2, "grade": true, "bank": 4.0,
			"diverge": "east bridge", "taper": 51.0,
			"pylons": 26.0, "lamps": 26.0, "light": "warm", "neon": 2,
			"points": [Vector3(384, 0, 9), Vector3(420, NAN, 24), Vector3(455, NAN, 65), Vector3(467, NAN, 110),
				Vector3(west.x, FOOT, west.z - LANDING), Vector3(west.x, FOOT, west.z)],
		},
	]


## The routes traffic runs along end to end (traffic.gd): the arterial through-line.
const THROUGH := ["east bridge", "arterial south stub"]
