extends RefCounted
## Kiln Stack's own roads.gd routes (piece 2): the four helix ramps between its levels, in roads.gd's route format.
## Owned by the Kiln decks work (kiln_decks.gd draws their cores, corner posts and lights); highways belong in highways.gd.
##
## A helix fills one block (32 m of land): a rounded square HELIX_A from the block's centre (to the centreline) with
## corners of HELIX_RC, so the outer barrier stays half a metre inside the block's edge. It is laid out in the block's
## own frame (a, b): it comes in from the block edge at b = -16 along the side a = -HELIX_A heading +b, goes round
## `quarters` sides (turning toward +a first) and carries straight on along the last side out through the block edge.
## `HELICES` turns that frame onto the Kiln grid (`ax`, `bx`: the (u, v) directions of a and b), so each one meets the
## right streets. Heights are a `grade` profile: flat at the foot (h[9]), one even grade, flat for F1 at the top.
## A square of 71 m a turn at 9.8% puts each turn 6.9 m over the one below; the ends' easing costs a little of that
## where the entry and exit straights cross the turns (6.4 m at least, check.gd's limit is plan.CLEAR + roads.SLAB).
## No pylons (they would stand on the turns below) and no roads.gd lamps (they would poke into the turn above):
## kiln_decks.gd builds a core wall, four corner posts with brackets, and lights under each turn.

const Plan := preload("res://scripts/expansion/plan.gd")

const HELIX_A := 10.5        # centreline from the block's centre (sides of the rounded square)
const HELIX_RC := 8.0        # corner radius of the centreline
const EDGE := 16.0           # block edge from its centre (half of the 32 m of land)
const F1 := 6.0              # flat at the top, inside the block
const EXT := 2.0             # a deck end runs on this far over the deck street's pavement (HS - CW), level, so the
                             # sections where it meets the deck are exactly at the deck's height (kiln_decks.gd leaves
                             # its pavement out there)
const STEP := 2.5            # control point spacing
const WIDTH := 9.0           # plan.RAMP_WIDTH

## A Skyline helix's foot starts 2 cm under the Midline: the deck carries a car onto it, and its sides' top edges stay
## under the car (a side flush with the deck catches a car crossing it at an angle).
## [name, block, ax, bx, y0, y1, quarters, light, neon, flat at the foot (6 m buys the Sump helices 6 cm of headroom;
## the Skyline ones, 16 m to climb, keep 4 so their grade stays under 10%)]
const HELICES := [
	["kiln helix west", Vector2i(-4, 0), Vector2(0, 1), Vector2(1, 0), -0.08, Plan.MIDLINE, 7, "warm", 2, 6.0],
	["kiln helix north", Vector2i(0, -3), Vector2(1, 0), Vector2(0, 1), -0.08, Plan.MIDLINE, 7, "warm", 2, 6.0],
	["kiln sky helix east", Vector2i(2, 0), Vector2(0, -1), Vector2(-1, 0), Plan.MIDLINE - 0.02, Plan.SKYLINE, 8, "cool", 3, 4.0],
	["kiln sky helix west", Vector2i(-3, -1), Vector2(0, 1), Vector2(1, 0), Plan.MIDLINE - 0.02, Plan.SKYLINE, 8, "cool", 3, 4.0],
]


static func routes() -> Array:
	var out: Array = []
	for h in HELICES:
		out.append(helix(h))
	return out


static func helix(h: Array) -> Dictionary:
	var lead := EXT if float(h[4]) > 1.0 else 0.0
	var local := path(h[6], lead, EXT)
	var pts: Array = []
	var dist := 0.0
	var total := 0.0
	for k in range(1, local.size()):
		total += local[k].distance_to(local[k - 1])
	var anchored := [false, false]
	for k in local.size():
		if k > 0:
			dist += local[k].distance_to(local[k - 1])
		var y := NAN
		if k == 0 or k == local.size() - 1:
			y = h[4] if k == 0 else h[5]
		elif dist >= float(h[9]) + lead and not anchored[0]:
			y = h[4]
			anchored[0] = true
		elif dist >= total - F1 - EXT and not anchored[1]:
			y = h[5]
			anchored[1] = true
		var p := to_world(h, local[k])
		pts.append(Vector3(p.x, y, p.z))
	# No barriers where a deck end runs over the pavement: cars turn in and out of the street there.
	var last: Vector3 = pts[pts.size() - 1]
	var gaps: Array = [[Vector2(last.x, last.z), EXT + 0.6]]
	if lead > 0.0:
		gaps.append([Vector2(pts[0].x, pts[0].z), EXT + 6.0])   # a Skyline helix's foot lies on the Midline: nothing to fall off
	return {
		"gaps": gaps, "name": h[0], "width": WIDTH, "lanes": 2, "grade": true, "vcurve": 6.0, "flat_ends": [true, true], "sample": 1.5,
		"pylons": 0.0, "lamps": 0.0, "light": h[7], "neon": h[8], "points": pts,
	}


## The centreline in the block's frame (a, b), points about STEP apart, from `lead` before the entry edge to `tail`
## beyond the exit edge.
static func path(quarters: int, lead := 0.0, tail := 0.0) -> PackedVector2Array:
	var A := HELIX_A
	var S := HELIX_A - HELIX_RC
	var out := PackedVector2Array()
	var sides := [[Vector2(-A, -S), Vector2(-A, S)], [Vector2(-S, A), Vector2(S, A)], [Vector2(A, S), Vector2(A, -S)],
		[Vector2(S, -A), Vector2(-S, -A)]]
	var corners := [[Vector2(-S, S), PI, PI / 2.0], [Vector2(S, S), PI / 2.0, 0.0], [Vector2(S, -S), 0.0, -PI / 2.0],
		[Vector2(-S, -S), -PI / 2.0, -PI]]
	if lead > 0.0:
		_line(out, Vector2(-A, -EDGE - lead), Vector2(-A, -EDGE), true)
	_line(out, Vector2(-A, -EDGE), Vector2(-A, -S), lead <= 0.0)
	var q := 0
	while true:
		var side: Array = sides[q % 4]
		_line(out, side[0], side[1], false)
		if q == quarters:
			var d: Vector2 = (side[1] - side[0]).normalized()
			_line(out, side[1], side[1] + d * (EDGE - S), false)
			if tail > 0.0:
				_line(out, side[1] + d * (EDGE - S), side[1] + d * (EDGE - S + tail), false)
			return out
		var c: Array = corners[q % 4]
		var n := maxi(2, ceili(HELIX_RC * PI / 2.0 / STEP))
		for m in range(1, n + 1):
			var t := lerpf(c[1], c[2], float(m) / float(n))
			out.append(c[0] + Vector2(cos(t), sin(t)) * HELIX_RC)
		q += 1
	return out


static func _line(out: PackedVector2Array, a: Vector2, b: Vector2, first: bool) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / STEP))
	for m in range(0 if first else 1, n + 1):
		var p := a.lerp(b, float(m) / float(n))
		if out.size() > 0 and out[out.size() - 1].distance_to(p) < 0.01:
			continue
		out.append(p)


## Block-frame (a, b) to world (y 0).
static func to_world(h: Array, ab: Vector2) -> Vector3:
	var block: Vector2i = h[1]
	var c := Vector2((block.x + 0.5) * Plan.KILN_PITCH, (block.y + 0.5) * Plan.KILN_PITCH)
	var uv: Vector2 = c + (h[2] as Vector2) * ab.x + (h[3] as Vector2) * ab.y
	return Plan.kiln_world(uv.x, uv.y)


## The helix spec named `name` (an entry of HELICES), or [].
static func find(name: String) -> Array:
	for h in HELICES:
		if h[0] == name:
			return h
	return []
