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
const AIRSPACE := 1500.0     # replaces island.gd's 920: the new land reaches ~1,060 m from the island centre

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

# --- later pieces (footprints only, so nothing in piece 1 lands on them) --------------------
const KILN_CENTRE := Vector2(140.0, -560.0)    # piece 2
const KILN_HALF := Vector2(280.0, 190.0)
const SOUTH_STRIP := [Vector2(-300, 520), Vector2(-150, 500), Vector2(0, 490), Vector2(150, 500), Vector2(300, 515),
	Vector2(450, 500), Vector2(600, 470), Vector2(760, 420)]  # piece 3, Southshore's spine (strip ~150 m wide)
const DOWNS_CENTRE := Vector2(-520.0, 430.0)   # piece 3
const DOWNS_R := 260.0


static func portal(name: String) -> Array:
	for p in PORTALS:
		if p[0] == name:
			return p
	push_error("plan.gd: no portal %s" % name)
	return []
