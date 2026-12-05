extends RefCounted
## Piece 3's highways (1 Dec 2026), plain roads.gd route entries (roads.gd `all()` appends `routes()` last):
##   south spur     (3+3) diverges from the ring's south-west corner going south-east (outer edge: the side the
##                  ring's anticlockwise lanes run on, so traffic keeping right takes it), a right sweep round to
##                  south, then straight south along x = -200 over the water between the SKIMMER's and the WARDEN's
##                  loops, down (under 5%) onto Southshore's west headland, narrowing to 16 m, to "southshore west".
##   south arterial (3+3) carries the arterial on from the "flats south" portal: level under the Saltflats' street
##                  and out through the seawall (z 340), up (8.5%) to MIDLINE (14) by z 512, straight south over the
##                  water at 14, then down (8.9%) over the town to the "southshore east" portal at its back edge.
##                  16 m wide at both ends (the third lanes start and end over the water and the town).
## Both cross or pass boats.gd's loops: `clear_of` keeps every column out of a circle round each of the boats'
## own sample points (their `_clear_route` test, plus a column's radius and a metre), so no boat is left out; the
## decks span over the loops instead (the arterial is 14 m up where the BARGEHAND's 11 m mast passes under it).
##   downs road     the Downs' road (downs.gd `road()`): a "ground" route graded into the Downs' terrain, from the
##                  "downs west gate" round the downs to the "downs east gate".
## Heights: `grade` routes (a control point's y is a height to pass through, NAN: no say).

const Plan := preload("res://scripts/expansion/plan.gd")
const Downs := preload("res://scripts/expansion/downs.gd")

const HW := Plan.HW_WIDTH
const MID := Plan.MIDLINE
const FOOT := -0.08
const END_W := 16.0          # the decks narrow to this where they meet a town street (2+2 lanes and verges)
const LANDING := 22.0        # level run before a portal
const SPUR_START := Vector3(-221.4, MID, 224.3)   # where the spur's diverge run ends, 25.5 m out from the ring's edge
const SPUR_H0 := 58.0        # its heading there (degrees from +x toward +z: the ring there runs at about 50) ...
const SPUR_X := -200.0       # ... and its right sweep turns round to south (90), ending on this line
const SPUR_J := 400.0        # (4 Dec 2026) z where the spur proper starts and its ramps off and on the ring meet it
const ART_X := 690.0         # the arterial runs straight south along this line
const ART_WALL := 346.0      # just past the Saltflats' seawall (z 340): still level with the street
const ART_UP := 512.0        # MIDLINE from here ...
const ART_DOWN := 705.0      # ... to here (the BARGEHAND's loop passes under at z ~687)
const ART_TOWER := 556.0     # a cable-stayed tower between the SKIMMER's and the BARGEHAND's loops: the spans each
                             # side of it (no columns near the loops) are 75 m
const COLUMN := 1.85         # a column's radius as roads.gd pylon_spots gives it
const BOATS := "res://scripts/boats.gd"


static func routes() -> Array:
	var west: Vector3 = Plan.portal("southshore west")[1]
	var east: Vector3 = Plan.portal("southshore east")[1]
	# (4 Dec 2026, the junctions) The spur proper starts at SPUR_J, where its ramps off and on the ring meet it, and
	# runs straight down to the headland at an even grade.
	var spur_pts: Array = [Vector3(SPUR_X, MID, SPUR_J), Vector3(SPUR_X, MID, SPUR_J + 14.0),
		Vector3(west.x, FOOT, west.z - LANDING), Vector3(west.x, FOOT, west.z)]
	var spur_w: Array = [HW, HW, END_W, END_W]
	var off_pts: Array = [Vector3(-216.1, MID, 221.0), Vector3(-210.5, MID, 240.0), Vector3(-207.3, MID, 262.0),
		Vector3(SPUR_X - HW / 4.0, MID, 290.0), Vector3(SPUR_X - HW / 4.0, MID, 340.0), Vector3(0, MID, 0)]
	var on_pts: Array = [Vector3(0, MID, 0), Vector3(-193.5, MID, 370.0), Vector3(-190.0, MID, 345.0),
		Vector3(-181.0, MID, 323.0), Vector3(-166.0, MID, 306.0), Vector3(-146.0, MID, 296.0), Vector3(-122.0, MID, 291.0),
		Vector3(-112.0, MID, 289.0)]
	var art_pts: Array = [Vector3(ART_X, FOOT, 300.0), Vector3(ART_X, FOOT, ART_WALL), Vector3(ART_X, MID, ART_UP),
		Vector3(ART_X, MID, ART_DOWN), Vector3(ART_X, FOOT, east.z - LANDING), Vector3(ART_X, FOOT, east.z)]
	return [
		{
			"name": "south spur", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "bank": 6.0, "flat_ends": [true, true],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": spur_pts, "widths": spur_w, "clear_of": boat_clearance(spur_pts),
		},
		# The junction with the ring (4 Dec 2026; highways.gd east_ramps tells the story): the ring's outer carriageway
		# here runs south-east. OFF leaves it and turns right down onto the spur's western half; ON leaves the
		# spur's eastern half going north, turns right and merges into it along the ring's south side going east.
		{
			"name": "south spur off", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"diverge": "ring", "taper": 60.0, "grade": true, "bank": 6.0, "flat_ends": [false, true],
			"join_half": {"route": "south spur", "at": "end", "side": 1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": off_pts, "clear_of": boat_clearance(off_pts),
		},
		{
			"name": "south spur on", "width": HW / 2.0, "lanes": 3, "lane_w": 3.5, "one_way": true, "lane_shift": -0.5,
			"merge": "ring", "taper": 60.0, "grade": true, "bank": 6.0, "flat_ends": [true, false],
			"join_half": {"route": "south spur", "at": "start", "side": -1},
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": on_pts, "clear_of": boat_clearance(on_pts),
		},
		{
			"name": "south arterial", "width": HW, "lanes": Plan.HW_LANES, "lane_w": 3.5, "median": 1.0,
			"grade": true, "flat_ends": [true, true], "towers": [Vector2(ART_X, ART_TOWER)],
			"pylons": 30.0, "lamps": 30.0, "light": "cool", "neon": 1,
			"points": art_pts, "widths": [END_W, END_W, HW, HW, END_W, END_W], "clear_of": boat_clearance(art_pts),
		},
		Downs.road(),
	]


## Circles no column may stand in: each of boats.gd's route sample points (96 round each loop, as `_clear_route`
## takes them) within 160 m of the route's control polyline, with that boat's room plus a column and a metre.
static func boat_clearance(pts: Array) -> Array:
	var boats = load(BOATS)
	var out: Array = []
	for r in boats.ROUTES:
		var k: Dictionary = boats.KINDS[r[0]]
		var room := float(k["beam"]) * 0.5 + 16.0 + COLUMN + 1.0
		for i in 96:
			var a := TAU * float(i) / 96.0
			var p := Vector2(float(r[1]) + cos(a) * float(r[3]), float(r[2]) + sin(a) * float(r[4]))
			for j in pts.size() - 1:
				var s0 := Vector2(pts[j].x, pts[j].z)
				var s1 := Vector2(pts[j + 1].x, pts[j + 1].z)
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, s0, s1)) < 160.0:
					out.append([p, room])
					break
	return out


## Points every `step` degrees round a circle (centre c, radius r) from angle a0 to a1 (0 is +x, 90 is +z),
## heights left to the profile (NAN).
static func _arc(c: Vector2, r: float, a0: float, a1: float, step: float) -> Array:
	var out: Array = []
	var n := maxi(1, roundi(absf(a1 - a0) / step))
	for i in n + 1:
		var t := deg_to_rad(lerpf(a0, a1, float(i) / float(n)))
		out.append(Vector3(c.x + r * cos(t), NAN, c.y + r * sin(t)))
	return out


## Traffic chains (world.gd): the arterial joins the east bridge's through-line (Highways.THROUGH); the spur runs alone.
const THROUGH := [["south spur"]]
## (4 Dec 2026) Routes traffic.gd's network runs on (with highways.gd TRAFFIC and the ring).
const TRAFFIC := ["south spur", "south spur off", "south spur on"]
