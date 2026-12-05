extends RefCounted
## The world expansion's shared numbers (30 Nov 2026, after the first playtest): where the new land is,
## where the highway meets each district's streets, and the heights of the stacked levels. Every script
## that builds new land or new highway reads these, so a ramp foot and the street it lands on agree.
## World axes: +x east, +z south (north is -z). The city's ground is y = 0.
##
## The lower a level, the poorer it is: ground under a stack is the Sump (shanties, markets, rust, few
## lights); the middle deck is ordinary; the top deck is rich (glass, gardens, landing pads).

# --- levels ---------------------------------------------------------------------------
const SUMP := 0.0            # ground under any stack
const MIDLINE := 14.0        # the highway's height and the middle deck
const SKYLINE := 30.0        # the top deck (Kiln Stack, piece 2)
const CLEAR := 5.5           # least headroom between a road and the deck over it
const MAX_GRADE := 0.10      # every road, every ramp (the bus must climb it)

# --- highway ---------------------------------------------------------------------------
const HW_LANES := 6          # three each way
const HW_WIDTH := 25.0       # 6 x 3.5 m lanes, a 1 m median strip, 1.5 m shoulders
const SPUR_WIDTH := 22.0     # spurs and the Knot's flyovers may run a little narrower
const RAMP_WIDTH := 9.0      # one-way slip roads (2 lanes) and two-way ramps to street level

# --- airspace --------------------------------------------------------------------------
const AIRSPACE := 3000.0     # replaces island.gd's 920: the new land reaches ~1,060 m from the island centre

# --- the Saltflats (piece 1): flat reclaimed industrial land east of the harbour ----------
const FLATS_CENTRE := Vector2(720.0, 0.0)
const FLATS_HALF := Vector2(300.0, 340.0)   # half-widths of the squircle (straight seawalls, rounded corners)
const FLATS_ROUND := 0.25                   # squircle exponent used by Saltflats.inside(): |x/hx|^(1/e)+|z/hz|^(1/e) <= 1
const FLATS_PITCH := 120.0                  # superblock grid, axis-aligned, lines at FLATS_CENTRE + k * pitch
const FLATS_ROAD := 20.0                    # ground roads: 2+2 lanes and kerb strips
const PERIMETER_INSET := 34.0               # the Perimeter Loop runs this far inside the seawall
const STRAIGHT_X := 720.0                   # the Flats Straight runs north-south along this line

# --- the Knot (piece 1): stacked interchange on the Saltflats' west side ---------------
const KNOT := Vector2(590.0, 70.0)
const KNOT_R := 150.0                       # the Saltflats keep this circle free of buildings except the Knot Sump
const KNOT_LEVELS := [0.0, 9.0, 18.0, 27.0] # four stacked road levels at the centre

# Where highway ramps reach the ground: [name, position on the ground (y = 0), heading the ramp's
# foot faces when you drive OFF it onto the street, in degrees (0 = north, 90 = east)]. The district
# makes a street through each point along that heading; the highway brings a ramp foot to it.
const PORTALS := [
	["flats west", Vector3(470.0, 0.0, 160.0), 180.0],    # off the Knot, south onto the western superblock road
	["flats knot east", Vector3(720.0, 0.0, 90.0), 90.0],  # off the Knot, east toward the Flats Straight
	["flats north", Vector3(600.0, 0.0, -300.0), 0.0],     # end of the north spur stub (piece 2 carries it on to Kiln)
	["flats south", Vector3(690.0, 0.0, 300.0), 180.0],    # end of the arterial's southern stub (piece 3 carries it on)
]

# --- Kiln Stack (piece 2): the north district, three levels, the lower the poorer ----------------
# Everything in Kiln is laid on one grid turned KILN_ANGLE from the world axes about KILN_CENTRE. Local (u, v):
#   world x = cx + u cos(a) - v sin(a),  world z = cz + u sin(a) + v cos(a)   (use `kiln_world` / `kiln_local`)
# Street centre lines at u = k * KILN_PITCH and v = k * KILN_PITCH; streets are KILN_STREET wide (2+2 lanes of 3 m
# and 2 m pavements); block (i, j) is the square between lines i, i+1 and j, j+1 (32 m of buildable land).
const KILN_CENTRE := Vector2(140.0, -560.0)
const KILN_ANGLE := 18.0                     # degrees
const KILN_PITCH := 48.0
const KILN_STREET := 16.0
const KILN_LAND := Vector2(290.0, 205.0)     # half-axes (local u, v) of the land, roughly an ellipse; the coast may wobble
# Decks cover whole blocks plus the streets round them (half a street beyond the block edge).
# Midline (14 m): block (i, j) is decked when ((i+0.5)*P/MID_R.x)^2 + ((j+0.5)*P/MID_R.y)^2 <= 1: 32 blocks,
#   i -4..3, j -3..2, so the deck reaches u = +-200, v = -152..152. Middle income.
# Skyline (30 m): the same test with SKY_R: 8 blocks, i -2..1, j -1..0 (u +-104, v +-56). Rich.
# The ground under any deck is the Kiln Sump: the poorest streets in the game.
const MID_R := Vector2(190.0, 125.0)
const SKY_R := Vector2(100.0, 65.0)
const SLAB := 1.0                            # deck thickness; the Sump's buildings stay under MIDLINE - SLAB - 0.5
# Light wells: Midline blocks left open (no deck over the block itself; the streets round it are still decked,
# with railings) so you look down into the Sump and up at the Skyline.
const KILN_WELLS := [Vector2i(-2, 1), Vector2i(1, 1), Vector2i(-1, -3)]
# Deck columns stand only at these spots: each decked block's four corners, KILN_COL_INSET in from the block's edges
# (local u = i*P + 8 + inset or (i+1)*P - 8 - inset, the same in v). Never in a street or on a pavement. The Sump
# keeps a circle of KILN_COL_R + 0.5 round each one clear; Skyline columns stand on the same spots (through the Midline).
const KILN_COL_INSET := 3.0
const KILN_COL_R := 1.1
# Helix ramps (two-way, 2 lanes, 9 m), each filling one block, about two turns at 10% or less:
const HELIX_SUMP := [Vector2i(-4, 0), Vector2i(0, -3)]   # ground <-> Midline (those blocks have no deck over them)
const HELIX_SKY := [Vector2i(2, 0), Vector2i(-3, -1)]    # Midline <-> Skyline (on the Midline deck)
# Portals for piece 2 (same format as PORTALS, y is the level):
const KILN_PORTALS := [
	["kiln mid south", Vector3(93.03, 14.0, -415.44), 198.0],   # deck street u = 0 leaves the Midline south edge: the north bridge from the ring
	["kiln mid east", Vector3(330.21, 14.0, -498.2), 108.0],    # deck street v = 0 leaves the Midline east edge: the highway from the Knot
	["kiln ground east", Vector3(391.46, 0.0, -427.82), 108.0], # ground street v = 48 at the east coast: the causeway from the Saltflats
]

# --- Southshore and the Downs (piece 3): a seaside town south of the city and the hills behind it ------------
# The south sea carries four of boats.gd's loops (two SKIMMERs, the BARGEHAND, a WARDEN), which a route leaves out
# when land or a column comes near it. So the town lies south of the BARGEHAND's loop (its north coast at z ~726),
# the spur comes down the open water between the SKIMMER's and the WARDEN's loops (x = -200), the arterial crosses
# the loops on spans with no columns near them, and the Downs rise behind the town (south), not west of it.
# The town: flat ground at y = 0 inside SS_LAND (southshore.gd), a beach and a promenade on its north shore facing
# the city, a fishing harbour on the east end. Its back edge at SS_BACK is where the Downs' ground takes over.
const SS_LAND := [Vector2(-248, 612), Vector2(-232, 572), Vector2(-205, 554), Vector2(-172, 552), Vector2(-148, 566),
	Vector2(-136, 600), Vector2(-134, 668), Vector2(-124, 706), Vector2(-100, 722), Vector2(-40, 726), Vector2(100, 728),
	Vector2(300, 726), Vector2(500, 728), Vector2(700, 726), Vector2(835, 726), Vector2(858, 734), Vector2(872, 752),
	Vector2(876, 800), Vector2(878, 870), Vector2(877, 925),
	Vector2(120, 925),                                   # (876..120 along z = 925: the Downs, not a coast)
	Vector2(108, 931), Vector2(60, 938), Vector2(0, 936), Vector2(-80, 931), Vector2(-160, 921), Vector2(-212, 902),
	Vector2(-238, 862), Vector2(-251, 780), Vector2(-252, 690)]
const SS_INLAND := [19, 20]                  # SS_LAND[19] -> SS_LAND[20] is the back edge against the Downs
const SS_BACK := 925.0
const SS_SHORE := 726.0                      # the north coast (the beach's waterline), roughly
const SS_PROMENADE := 768.0                  # the promenade's centreline
const SS_ROAD := 20.0                        # town streets: 2+2 lanes of 3.5 m and kerb strips, like the Saltflats'
# The Downs: rolling hills on a terrain.gd heightfield (downs.gd) behind the town, x 118..880, z 925..~1140.
const DOWNS_ORIGIN := Vector3(100.0, 0.0, 917.0)
const DOWNS_SIZE := Vector2(800.0, 248.0)
# Where piece 3's roads meet the town's streets (PORTALS' convention: the heading you drive OFF the route along).
const SOUTH_PORTALS := [
	["southshore west", Vector3(-200.0, 0.0, 640.0), 180.0],   # the south spur's foot, on the west headland
	["southshore east", Vector3(690.0, 0.0, 885.0), 180.0],    # the south arterial's foot, at the back of the town
	["downs west gate", Vector3(300.0, 0.0, 925.0), 0.0],      # the Downs road's two ends, at the town's back edge
	["downs east gate", Vector3(690.0, 0.0, 925.0), 0.0],
]
const KILN_HALF := Vector2(280.0, 190.0)       # (old rough footprint, kept for anything that read it)


static func kiln_world(u: float, v: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(KILN_ANGLE)
	return Vector3(KILN_CENTRE.x + u * cos(a) - v * sin(a), y, KILN_CENTRE.y + u * sin(a) + v * cos(a))


static func kiln_local(p: Vector3) -> Vector2:
	var a := deg_to_rad(KILN_ANGLE)
	var dx := p.x - KILN_CENTRE.x
	var dz := p.z - KILN_CENTRE.y
	return Vector2(dx * cos(a) + dz * sin(a), -dx * sin(a) + dz * cos(a))


static func mid_block(i: int, j: int) -> bool:
	return pow((i + 0.5) * KILN_PITCH / MID_R.x, 2) + pow((j + 0.5) * KILN_PITCH / MID_R.y, 2) <= 1.0


static func sky_block(i: int, j: int) -> bool:
	return pow((i + 0.5) * KILN_PITCH / SKY_R.x, 2) + pow((j + 0.5) * KILN_PITCH / SKY_R.y, 2) <= 1.0


static func kiln_columns() -> Array:
	## Every deck column spot (Vector2 world xz) under the Midline (and the Skyline over it).
	var out := []
	var seen := {}
	for i in range(-6, 6):
		for j in range(-5, 5):
			if not mid_block(i, j) or Vector2i(i, j) in HELIX_SUMP:
				continue
			for cu in [i * KILN_PITCH + KILN_STREET / 2 + KILN_COL_INSET, (i + 1) * KILN_PITCH - KILN_STREET / 2 - KILN_COL_INSET]:
				for cv in [j * KILN_PITCH + KILN_STREET / 2 + KILN_COL_INSET, (j + 1) * KILN_PITCH - KILN_STREET / 2 - KILN_COL_INSET]:
					var key := Vector2i(roundi(cu * 10), roundi(cv * 10))
					if seen.has(key):
						continue
					seen[key] = true
					var p := kiln_world(cu, cv)
					out.append(Vector2(p.x, p.z))
	return out


static func portal(name: String) -> Array:
	for p in PORTALS + KILN_PORTALS + SOUTH_PORTALS:
		if p[0] == name:
			return p
	push_error("plan.gd: no portal %s" % name)
	return []
