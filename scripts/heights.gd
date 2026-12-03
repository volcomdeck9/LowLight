extends Node3D
## The Heights: a hilly island across the water north-west of the city, built on a
## terrain.gd heightfield. A causeway leaves the expressway ring and lands on its low
## eastern shore, runs north past a small village and climbs a seven-leg switchback up
## the main ridge to a lookout and landing pad on the summit. South of the ridge a
## valley holds a reservoir behind a dam, and below the dam a concrete flood channel
## sweeps down to an apron on the shore. A secondary peak with a radio mast stands
## between the valley and the south coast; the west and north sides are sea cliffs.
##
## The order matters (world.gd): plan() after roads.plan() bakes the ground, has roads.gd
## grade the three Heights routes into it and adds the pads and tracks; build() after the
## island (for its materials) makes the meshes; light() after roads.build() once every
## lamp is in the light pool.

const Terrain := preload("res://scripts/terrain.gd")
const Tex := preload("res://scripts/textures.gd")

const SEED := 4646
const ORIGIN := Vector3(-704.0, 0.0, -404.0)   # corner of the terrain grid
const SIZE := Vector2(432.0, 408.0)
const CELL := 4.0
const CENTRE := Vector2(-470.0, -200.0)
const RADII := Vector4(172.0, 200.0, 188.0, 190.0)   # coast: east, west, north, south half-widths
const DEPTH := -7.0                                 # sea bed around the island
const PART_CHUNK := 48.0                            # structures are merged per material per 48 m square

# The road, uphill: off the ring, over the water, along the low shore, up the switchback.
const RING_END := Vector3(-258.0, 14.0, -22.0)      # replaced by the merge alongside the ring
const CAUSEWAY := [Vector2(-262, -60), Vector2(-272, -94), Vector2(-290, -120)]
const LANDFALL := Vector3(-312.0, 4.6, -138.0)
const LOW_ROAD := [Vector2(-326, -154), Vector2(-334, -182), Vector2(-336, -215), Vector2(-336, -250),
	Vector2(-336, -285), Vector2(-336, -315)]
const FOOT_Y := 5.4                                 # where the climb begins, at the first turn
const ROAD_W := 9.0
const HAIRPIN_W := 12.0                             # decks widen to this at the apex of a turn
const FOOT_TURN := 22.0                             # radius of the turn onto the first leg
const LEG_X := -380.0                               # the first leg runs south along this line
const LEG_STEP := 34.0                              # each leg one hairpin diameter further west
const LEGS := 7
const LEG_NORTH := -315.0
const LEG_SOUTH := -200.0
const HAIRPIN := 17.0                               # hairpin radius on the centreline
const HAIRPIN_GRADE := 0.04                         # turns climb gently; the legs take the rest
const SMOOTH := 34.0                                # metres each change of grade is rounded over (roads.gd vsmooth)
const SUMMIT := Vector3(-584.0, 90.0, -184.0)       # middle of the summit pad
const PAD_R := 15.0

# The valley.
const CHANNEL := [Vector2(-580, -112), Vector2(-556, -96), Vector2(-528, -90), Vector2(-500, -102),
	Vector2(-474, -120), Vector2(-446, -122), Vector2(-418, -106), Vector2(-392, -90), Vector2(-366, -88),
	Vector2(-344, -96), Vector2(-322, -102)]
const CHANNEL_TOP := 26.5
const CHANNEL_BOTTOM := 1.5
const CHANNEL_W := 16.0
const BANKS := Vector2(4.0, 5.7)                    # rise and run: 35 degree banks
const APRON := Vector3(-313.0, 1.5, -103.0)
const RESERVOIR := Vector3(-622.0, 34.0, -112.0)    # bowl centre and water level
const DAM_X := -600.0                               # centre line of the dam crest
const DAM_ENDS := Vector2(-146.0, -78.0)            # z of the dam wall's ends, buried in the valley sides
const DAM_TOP := 37.0
const DAM_ROAD := Vector2(-160.0, -66.0)            # z of the crest road's ends
const P2 := Vector3(-462.0, 58.0, -62.0)            # the secondary peak, with the radio mast
const STACKS := [Vector3(-690, 26, -252), Vector3(-678, 17, -338), Vector3(-566, 21, -398)]

var w                        # the world
var island                   # island.gd: materials, light pool
var rng := RandomNumberGenerator.new()
var terrain: Node3D
var rough := FastNoiseLite.new()     # broken ground and a ragged coast; seeded, so the same every run
var batches := {}            # Vector2i -> {"st": {key: SurfaceTool}, "body", "faces"}
var parts: Array = []        # committed batches: {"mats", "centre"}


# --- the route table entries (roads.gd calls these from all()) -------------------------

## The causeway and the switchback, one two-way road listed from the summit down, so that
## its end merges into the ring (which a car on the ring can also take as an exit).
static func road() -> Dictionary:
	var up := _uphill()
	var pts: Array = up["pts"]
	var widths: Array = up["widths"]
	pts.reverse()
	widths.reverse()
	var hairpin := func(n: int) -> Vector2:    # apex of the turn at the south end of leg n
		return Vector2(LEG_X - LEG_STEP * n - HAIRPIN, LEG_SOUTH + HAIRPIN)
	return {
		"name": "heights road", "width": ROAD_W, "widths": widths, "lanes": 2, "merge": "ring",
		"ground": true, "fill": 14.0, "pylons": 25.0, "lamps": 30.0, "light": "warm", "neon": 0, "barrier_h": 0.75,
		# No barriers along the low shore (the village, the beach) or where the tracks to
		# the channel and the dam leave the outside of two hairpins.
		"gaps": [[Vector2(-330, -176), 30.0], [Vector2(-336, -228), 30.0], [Vector2(-336, -278), 28.0],
			[hairpin.call(0), 7.0], [hairpin.call(2), 7.0]],
		# The legs climb at about 8.8% and the hairpins at HAIRPIN_GRADE: each change of grade is rounded over
		# SMOOTH m (roads.gd `vsmooth`, summit to foot), so no crest throws a car under 55 m/s (it was 41-54).
		"vsmooth": {"len": SMOOTH, "from": 0, "to": up["steps"]},
		"points": pts,
	}


## The flood channel, from below the dam to the apron on the shore.
static func channel() -> Dictionary:
	var plan: Array[Vector2] = []
	for c in CHANNEL:
		plan.append(c)
	var along := _distances(plan)
	var total: float = along[along.size() - 1]
	var pts: Array = []
	for i in plan.size():
		var y := lerpf(CHANNEL_TOP, CHANNEL_BOTTOM, _ramp(along[i] / total, 0.08))
		pts.append(Vector3(plan[i].x, y, plan[i].y))
	return {
		"name": "flood channel", "width": CHANNEL_W, "lanes": 1, "ground": true, "fill": 10.0, "banks": BANKS,
		"surface": "channel_floor", "bank": "concrete", "rim": "hazard", "lamps": 45.0, "light": "warm", "shoulder": 12.0,
		"points": pts,
	}


## The road over the dam's crest, a short spur between the tracks on either side.
static func dam_road() -> Dictionary:
	var pts: Array = []
	for n in 6:
		pts.append(Vector3(DAM_X, DAM_TOP, lerpf(DAM_ROAD.x, DAM_ROAD.y, float(n) / 5.0)))
	return {
		"name": "dam road", "width": 7.0, "lanes": 2, "ground": true, "pylons": 0.0,
		"lamps": 22.0, "light": "cool", "neon": 1, "points": pts,
	}


## The main road in plan, uphill from the ring, with heights: eased down the causeway,
## nearly level along the shore, then the switchback, whose turns climb at HAIRPIN_GRADE
## and whose legs share the rest of the climb to the summit evenly.
static func _uphill() -> Dictionary:
	var plan: Array[Vector2] = [Vector2(RING_END.x, RING_END.z)]
	for c in CAUSEWAY:
		plan.append(c)
	plan.append(Vector2(LANDFALL.x, LANDFALL.z))
	var along := _distances(plan)
	var pts: Array = []
	var widths: Array = []
	for i in plan.size():
		var y := lerpf(RING_END.y, LANDFALL.y, _ramp(along[i] / along[along.size() - 1], 0.14))
		pts.append(Vector3(plan[i].x, y, plan[i].y))
		widths.append(ROAD_W)
	var low: Array[Vector2] = [Vector2(LANDFALL.x, LANDFALL.z)]
	for c in LOW_ROAD:
		low.append(c)
	along = _distances(low)
	for i in range(1, low.size()):
		pts.append(Vector3(low[i].x, lerpf(LANDFALL.y, FOOT_Y, along[i] / along[along.size() - 1]), low[i].y))
		widths.append(ROAD_W)

	# The switchback in plan: [point, width, is a turn] for each step after the foot.
	var steps: Array = []
	var foot: Vector2 = LOW_ROAD[LOW_ROAD.size() - 1]
	_arc(steps, Vector2(foot.x - FOOT_TURN, LEG_NORTH), FOOT_TURN, 0.0, -PI)
	for leg in LEGS:
		var x := LEG_X - LEG_STEP * leg
		var south := leg % 2 == 0
		var z_from := LEG_NORTH if south else LEG_SOUTH
		var z_to := LEG_SOUTH if south else LEG_NORTH
		if leg == LEGS - 1:
			z_to = SUMMIT.z - PAD_R + 3.0        # into the summit pad
		for m in range(1, 6):
			steps.append([Vector2(x, lerpf(z_from, z_to, float(m) / 5.0)), ROAD_W, false])
		if leg < LEGS - 1:
			_arc(steps, Vector2(x - HAIRPIN, z_to), HAIRPIN, 0.0, PI if south else -PI)
	var turns := 0.0
	var legs := 0.0
	var prev := foot
	for st in steps:
		var d: float = (st[0] as Vector2).distance_to(prev)
		if st[2]:
			turns += d
		else:
			legs += d
		prev = st[0]
	var grade := (SUMMIT.y - FOOT_Y - turns * HAIRPIN_GRADE) / legs
	var y := FOOT_Y
	prev = foot
	for st in steps:
		var at: Vector2 = st[0]
		y += at.distance_to(prev) * (HAIRPIN_GRADE if st[2] else grade)
		prev = at
		pts.append(Vector3(at.x, y, at.y))
		widths.append(st[1])
	return {"pts": pts, "widths": widths, "grade": grade, "steps": steps.size()}


## Appends a half turn round `centre` from angle a0 to a1 (x, z plane), every 30 degrees,
## widening toward its apex.
static func _arc(steps: Array, centre: Vector2, radius: float, a0: float, a1: float) -> void:
	for m in range(1, 7):
		var a := lerpf(a0, a1, float(m) / 6.0)
		var wide := ROAD_W + (HAIRPIN_W - ROAD_W) * sin(PI * float(m) / 6.0)
		steps.append([centre + Vector2(cos(a), sin(a)) * radius, wide, true])


static func _distances(plan: Array[Vector2]) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in range(1, plan.size()):
		out.append(out[i - 1] + plan[i].distance_to(plan[i - 1]))
	return out


## 0 to 1 at an even grade, with parabolic ends `b` long (a fraction), as roads.gd eases a climb.
static func _ramp(u: float, b: float) -> float:
	var m := 1.0 / (1.0 - b)
	if u < b:
		return m * u * u / (2.0 * b)
	if u > 1.0 - b:
		return 1.0 - m * (1.0 - u) * (1.0 - u) / (2.0 * b)
	return m * (u - b / 2.0)


# --- planning: the ground ------------------------------------------------------------

func plan(world) -> void:
	w = world
	rng.seed = SEED
	rough.seed = SEED
	rough.frequency = 0.018
	rough.fractal_octaves = 4
	terrain = Terrain.new()
	add_child(terrain)
	terrain.setup(ORIGIN, SIZE, CELL, _natural)
	w.roads.grade(terrain)
	_grade_places()
	terrain.finish()


## The ground before any grading: a low rolling shore, the main ridge, the secondary
## peak and a plateau between them in the west, the valley and the reservoir's bowl
## carved out of that, all cut off by the coast (cliffs west and north, beaches east and
## south), with rock stacks offshore.
func _natural(p: Vector2) -> float:
	var land := 4.0 + 1.6 * sin(p.x * 0.045 + 1.0) * cos(p.y * 0.038) + 0.7 * sin((p.x + p.y) * 0.11)
	land = maxf(land, _ridge(p))
	# Broken ground, rougher the higher it stands.
	land += rough.get_noise_2d(p.x, p.y) * (1.5 + land * 0.12)
	land = maxf(land, P2.y * pow(clampf(1.0 - p.distance_to(Vector2(P2.x, P2.z)) / 105.0, 0.0, 1.0), 1.25))
	land = maxf(land, 44.0 * smoothstep(-420.0, -545.0, p.x) * smoothstep(-205.0, -165.0, p.y))
	var valley := _valley(p)
	land = clampf(land, valley.y, valley.x)
	var r := maxf(0.0, p.distance_to(Vector2(RESERVOIR.x, RESERVOIR.z)) - 12.0)
	land = minf(land, RESERVOIR.y - 7.0 + 0.6 * r + 0.01 * r * r)
	var h := minf(land, _coast(p))
	for s: Vector3 in STACKS:
		var d := p.distance_to(Vector2(s.x, s.z))
		h = maxf(h, lerpf(DEPTH, s.y * (1.0 - 0.3 * d / 9.0), smoothstep(9.0, 6.0, d)))
	return maxf(h, DEPTH)


## The main ridge: its crest runs north-south at x = -598, highest at its south end
## (by the summit pad), with a long east face for the switchback and a short west one.
func _ridge(p: Vector2) -> float:
	var crest := lerpf(84.0, 97.0, clampf((p.y + 330.0) / 145.0, 0.0, 1.0))
	var dx := p.x + 598.0
	var t := dx / 260.0 if dx > 0.0 else -dx / 90.0
	var beyond := maxf(0.0, -330.0 - p.y) / 80.0 + maxf(0.0, p.y + 185.0) / 70.0
	return crest * pow(clampf(1.0 - Vector2(t, beyond).length(), 0.0, 1.0), 1.1)


## The valley floor follows the channel a few metres above it, and its sides steepen
## with distance from it: x is the most the land may rise to there. Where the island is
## low, the channel runs on a raised bed that falls away to either side: y is the least.
func _valley(p: Vector2) -> Vector2:
	var best := INF
	var floor_y := 0.0
	var along := 0.0
	var total := 0.0
	for i in CHANNEL.size() - 1:
		total += (CHANNEL[i + 1] as Vector2).distance_to(CHANNEL[i])
	for i in CHANNEL.size() - 1:
		var a: Vector2 = CHANNEL[i]
		var b: Vector2 = CHANNEL[i + 1]
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var d := p.distance_to(a.lerp(b, t))
		if d < best:
			best = d
			floor_y = lerpf(CHANNEL_TOP, CHANNEL_BOTTOM, (along + a.distance_to(b) * t) / total)
		along += a.distance_to(b)
	var out := maxf(0.0, best - 20.0)
	return Vector2(floor_y + 4.5 + 0.55 * out + 0.012 * out * out, floor_y + 4.5 - 0.35 * out)


## How high the coast lets the land be: a ramp up from the shoreline, near vertical on
## the cliff sides (west and north), gentle on the beach sides facing the city.
func _coast(p: Vector2) -> float:
	var d := p - CENTRE
	var q := Vector2(d.x / (RADII.x if d.x > 0.0 else RADII.y), d.y / (RADII.z if d.y < 0.0 else RADII.w))
	var a := atan2(d.y, d.x)
	var r := pow(pow(absf(q.x), 3.5) + pow(absf(q.y), 3.5), 1.0 / 3.5) + 0.035 * sin(5.0 * a + 1.0) + 0.02 * sin(11.0 * a + 2.0)
	var inland := (1.0 - r) * 185.0 + 10.0 * rough.get_noise_2d(p.y * 1.7 + 500.0, p.x * 1.7)
	var dir := d.normalized()
	var cliff := smoothstep(-0.1, 0.5, -dir.x * 0.8 - dir.y * 0.6)
	return inland * lerpf(0.13, 3.5, cliff) + maxf(0.0, inland - 25.0) * 3.0   # past the beach it no longer limits


## Pads and tracks graded into the ground: the summit lookout, the village forecourt, the
## channel's head and apron, the dam's ends and the tracks that link them to the road.
func _grade_places() -> void:
	var flat := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0)])
	var road: Dictionary = w.roads.route("heights road")
	var sink: float = w.roads.SINK
	_pad(SUMMIT - Vector3(0.0, sink, 0.0), PAD_R, 10.0)
	_pad(_on_road(road, Vector2(-318, -240)) + Vector3(18.0, -sink, 0.0), 9.0, 8.0)
	var head := Vector3(CHANNEL[0].x - 11.0, CHANNEL_TOP - sink, CHANNEL[0].y)
	_pad(head, 8.0, 8.0)
	_pad(APRON - Vector3(0.0, sink, 0.0), 10.0, 8.0)
	_pad(Vector3(DAM_X, DAM_TOP - sink, DAM_ROAD.x - 4.0), 7.0, 8.0)
	_pad(Vector3(DAM_X, DAM_TOP - sink, DAM_ROAD.y + 5.0), 10.0, 8.0)
	# From the outside of the first turn at the south end down to the channel's head.
	_track([_outside(road, 0), Vector2(-412, -160), Vector2(-445, -149), Vector2(-500, -147),
		Vector2(-552, -145), Vector2(-576, -132), Vector2(head.x, head.z - 8.0)], head.y, flat)
	# From the outside of the second turn at the south end across to the dam, on a ledge
	# between that track and the turns above.
	_track([_outside(road, 2), Vector2(-478, -162), Vector2(-500, -158), Vector2(-570, -159),
		Vector2(DAM_X, DAM_ROAD.x - 6.0)], DAM_TOP - sink, flat)
	# From the apron up to the shore road, meeting it from the landward side.
	var shore := _on_road(road, Vector2(-330, -165))
	_track([Vector2(APRON.x - 8.0, APRON.z - 9.0), Vector2(-332, -132), Vector2(-340, -155), Vector2(shore.x - 5.0, shore.z)],
		shore.y - sink, flat, APRON.y - sink)


func _pad(centre: Vector3, radius: float, shoulder: float) -> void:
	terrain.stamp(PackedVector3Array([centre]), PackedFloat32Array([radius]),
		PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0)]), shoulder, -100.0, true)


## A graded track through `plan`: it starts at the height of its first point (a Vector3,
## or `start` when that is a Vector2) and ends at `end_y`, at an even grade.
func _track(plan: Array, end_y: float, profile: PackedVector2Array, start := NAN) -> void:
	var flat: Array[Vector2] = []
	for p in plan:
		flat.append(Vector2(p.x, p.z) if p is Vector3 else p)
	var y0: float = plan[0].y if plan[0] is Vector3 else start
	var along := _distances(flat)
	var line := PackedVector3Array()
	var half := PackedFloat32Array()
	for i in flat.size():
		line.append(Vector3(flat[i].x, lerpf(y0, end_y, along[i] / along[along.size() - 1]), flat[i].y))
		half.append(3.5)
	terrain.stamp(line, half, profile, 8.0, -100.0, true)


## The middle of the road's cross-section nearest `at`.
func _on_road(road: Dictionary, at: Vector2) -> Vector3:
	var k: int = w.roads.nearest_section(road, Vector3(at.x, 0.0, at.y))
	return (road["pos"] as PackedVector3Array)[k]


## Just outside the apex of the turn at the south end of leg n, at road level less the sink.
func _outside(road: Dictionary, n: int) -> Vector3:
	var apex := Vector2(LEG_X - LEG_STEP * n - HAIRPIN, LEG_SOUTH + HAIRPIN)
	var k: int = w.roads.nearest_section(road, Vector3(apex.x, 0.0, apex.y))
	var pos: Vector3 = (road["pos"] as PackedVector3Array)[k]
	var half: float = (road["half"] as PackedFloat32Array)[k]
	return Vector3(apex.x, pos.y - w.roads.SINK, apex.y + half + 1.0)


# --- queries ----------------------------------------------------------------------------

## True inside the Heights' patch of the map (its land and the water round it).
func covers(p: Vector3) -> bool:
	return terrain != null and terrain.covers(p)


## Height of the Heights' land at p, or NAN where it is under the sea or off the patch.
func land_at(p: Vector3) -> float:
	if not covers(p):
		return NAN
	var y: float = terrain.height_at(p)
	return y if y > w.island.SEA_Y else NAN


## Where a summoned vehicle goes on the Heights: a lane of the nearest Heights road a few
## metres ahead of the player, clear of other vehicles. [position, direction] or [].
func summon_spot(at: Vector3, facing: Vector3, car) -> Array:
	var best_r := {}
	var best_k := -1
	var best_d := INF
	for route_name in ["heights road", "dam road"]:
		var r: Dictionary = w.roads.route(route_name)
		var k: int = w.roads.nearest_section(r, at)
		var d := Vector2(r["pos"][k].x - at.x, r["pos"][k].z - at.z).length()
		if d < best_d and covers(r["pos"][k]):
			best_d = d
			best_r = r
			best_k = k
	if best_k < 0 or best_d > 150.0:
		return []
	var pos: PackedVector3Array = best_r["pos"]
	var forward := (pos[mini(best_k + 1, pos.size() - 1)] - pos[maxi(best_k - 1, 0)]).dot(facing) >= 0.0
	var step: float = best_r["step"]
	for slide in [2, 4, -2, 6, -4, 8, -6, 10, -8]:
		var s := (float(best_k) + float(slide) * (1.0 if forward else -1.0)) * step
		if s < 0.0 or s > float(best_r["length"]):
			continue
		var pose: Transform3D = w.roads.lane_pose(best_r, s, 0.5 if forward else -0.5, forward)
		var clear := Vector2(pose.origin.x - at.x, pose.origin.z - at.z).length() > 3.0
		for other in w.cars:
			if other != car and other.global_position.distance_to(pose.origin) < 4.5:
				clear = false
		if clear and covers(pose.origin):
			return [pose.origin, pose.basis.z]
	return []


# --- building -----------------------------------------------------------------------------

func build() -> void:
	island = w.island
	island._def("hazard", Tex.hazard(rng))
	island._def("channel_floor", Tex.channel_floor(rng))
	var looks := {
		# Brighter ambient than the city's: the hills have few lamps, and must read as hills.
		"rock": {"tex": Tex.rock(rng), "ambient": Vector3(0.46, 0.40, 0.56), "affine": 0.15},
		"scrub": {"tex": Tex.scrub(rng), "ambient": Vector3(0.44, 0.40, 0.52), "affine": 0.2},
		"shore": {"tex": Tex.shore(rng), "ambient": Vector3(0.40, 0.37, 0.52), "affine": 0.2},
		"gravel": {"tex": Tex.gravel(rng), "ambient": Vector3(0.46, 0.41, 0.54), "affine": 0.2},
	}
	terrain.build(w, looks, _look)
	_summit()
	_dam()
	_reservoir()
	_village()
	_mast()
	_channel_markers()
	_courier_points()
	_commit()


func light() -> void:
	terrain.light(island)
	for p in parts:
		island._light_materials(p["mats"], p["centre"], PART_CHUNK * 0.71 + 20.0, w.MAX_LIGHTS)


## The ground material for one triangle: wet shore at the waterline, rock where it is
## steep, gravel where it was graded for a track or pad, scrub elsewhere.
func _look(face: Vector3, mean_y: float, graded: bool) -> String:
	if mean_y < 1.0 and face.y > 0.6:
		return "shore"
	if face.y < 0.8:
		return "rock"
	return "gravel" if graded else "scrub"


# --- structures ---------------------------------------------------------------------------

func _batch(key: String, p: Vector3) -> SurfaceTool:
	var b := _cell(p)
	if not b["st"].has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		b["st"][key] = st
	return b["st"][key]


func _cell(p: Vector3) -> Dictionary:
	var id := Vector2i(floori(p.x / PART_CHUNK), floori(p.z / PART_CHUNK))
	if not batches.has(id):
		var body := StaticBody3D.new()
		add_child(body)
		batches[id] = {"st": {}, "body": body, "faces": PackedVector3Array(),
			"centre": Vector3((id.x + 0.5) * PART_CHUNK, p.y, (id.y + 0.5) * PART_CHUNK)}
	return batches[id]


## A box in any orientation (`axes` columns are its local x, y, z), faces cut about every
## 2.5 m so vertex lighting has points to work on. `solid` gives it a collision box.
func _part(key: String, centre: Vector3, axes: Basis, size: Vector3, solid := false, tile := 2.0) -> void:
	var st := _batch(key, centre)
	for a in 3:
		for sg in [-1.0, 1.0]:
			var n: Vector3 = axes[a] * sg
			var ua := (a + 1) % 3
			var va := (a + 2) % 3
			var lu: float = size[ua]
			var lv: float = size[va]
			var nu := clampi(ceili(lu / 2.5), 1, 16)
			var nv := clampi(ceili(lv / 2.5), 1, 16)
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
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(axes, centre)
		_cell(centre)["body"].add_child(cs)


## An upright box, turned `yaw` about the vertical.
func _box(key: String, centre: Vector3, size: Vector3, yaw := 0.0, solid := false, tile := 2.0) -> void:
	_part(key, centre, Basis(Vector3.UP, yaw), size, solid, tile)


## A thin box from a to b.
func _beam(key: String, a: Vector3, b: Vector3, thick: float) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).normalized()
	_part(key, (a + b) / 2.0, Basis(x, z.cross(x), z), Vector3(thick, thick, a.distance_to(b)), false, 0.0)


## A triangle whose front faces `facing` (Godot's front faces wind clockwise).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var u := ub
		ub = uc
		uc = u
	n = facing.normalized()
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


func _quad(key: String, q: Array[Vector3], uv: Array[Vector2], facing: Vector3, solid := false) -> void:
	var st := _batch(key, (q[0] + q[2]) / 2.0)
	_tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], facing)
	_tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], facing)
	if solid:
		_cell((q[0] + q[2]) / 2.0)["faces"].append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))


func _ground(x: float, z: float) -> float:
	return terrain.height_at(Vector3(x, 0.0, z))


func _commit() -> void:
	for id in batches:
		var b: Dictionary = batches[id]
		var mats: Array = []
		for key in b["st"]:
			var d: Dictionary = island.defs[key]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			var mi := MeshInstance3D.new()
			mi.mesh = (b["st"][key] as SurfaceTool).commit()
			mi.material_override = m
			add_child(mi)
			mats.append(m)
		var faces: PackedVector3Array = b["faces"]
		if not faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			shape.backface_collision = true
			var cs := CollisionShape3D.new()
			cs.shape = shape
			b["body"].add_child(cs)
		parts.append({"mats": mats, "centre": b["centre"]})
	batches.clear()


## The lookout on the summit: a landing pad marked like the penthouse's, a small
## observatory with an antenna, and a rail along the edge that faces the city.
func _summit() -> void:
	var pad := SUMMIT + Vector3(5.0, 0.0, 3.0)
	# Drawn a touch above the graded ground, which carries the vehicles; nothing to trip on.
	_box("metal", pad + Vector3(0.0, -0.1, 0.0), Vector3(9.0, 0.1, 9.0))
	for z in [-4.4, 4.4]:
		_box("lamp", pad + Vector3(0.0, -0.03, z), Vector3(8.8, 0.04, 0.12), 0.0, false, 0.0)
	for k in 8:
		var a := TAU * float(k) / 8.0
		_box("tube_white", pad + Vector3(cos(a) * 3.0, -0.03, sin(a) * 3.0), Vector3(0.5, 0.04, 0.5), 0.0, false, 0.0)   # was cyan neon
	island._light(pad + Vector3(0.0, 1.5, 0.0), Color(0.78, 0.84, 0.88), 0.6)
	var obs := SUMMIT + Vector3(-10.0, 0.0, 6.0)
	_box("concrete", obs + Vector3(0.0, 2.0, 0.0), Vector3(8.0, 4.2, 8.0), 0.0, true)
	_box("concrete", obs + Vector3(0.0, 2.0, 0.0), Vector3(8.0, 4.2, 8.0), PI / 4.0, true)
	for t in 3:   # a stepped dome
		var s := 7.0 - 2.0 * float(t)
		_box("metal", obs + Vector3(0.0, 4.5 + 0.8 * float(t), 0.0), Vector3(s, 0.8, s), PI / 8.0 * float(t))
	_box("lamp", obs + Vector3(0.0, 5.4, 2.2), Vector3(0.6, 1.4, 0.3), 0.0, false, 0.0)   # the slit, lit
	_box("lamp", obs + Vector3(4.05, 1.2, 0.0), Vector3(0.1, 2.2, 1.2), 0.0, false, 0.0)   # the door
	island._light(obs + Vector3(5.5, 2.4, 0.0), Color(1.0, 0.78, 0.5), 1.0)
	var mast := obs + Vector3(-1.5, 6.0, -6.0)
	_box("metal", mast + Vector3(0.0, 7.0, 0.0), Vector3(0.3, 14.0, 0.3))
	_box("metal", mast + Vector3(0.0, 10.0, 0.6), Vector3(2.2, 2.2, 0.2))       # dish
	_box("beacon", mast + Vector3(0.0, 14.3, 0.0), Vector3(0.6, 0.6, 0.6), 0.0, false, 0.0)
	# A low rail round the east side, where the pad looks out at the city.
	for k in 7:
		var a := lerpf(-1.1, 1.1, float(k) / 6.0)
		var p := SUMMIT + Vector3(cos(a), 0.0, sin(a)) * (PAD_R - 0.5)
		_box("metal", Vector3(p.x, _ground(p.x, p.z) + 0.5, p.z), Vector3(0.15, 1.0, 0.15))
		if k < 6:
			var b := lerpf(-1.1, 1.1, float(k + 1) / 6.0)
			var p2 := SUMMIT + Vector3(cos(b), 0.0, sin(b)) * (PAD_R - 0.5)
			_beam("road_stripe0", Vector3(p.x, p.y + 1.0, p.z), Vector3(p2.x, p2.y + 1.0, p2.z), 0.1)


## The dam: a wall across the valley under the crest road, upright on the water side and
## battered on the other, from deep in the ground up to just under the deck.
func _dam() -> void:
	var top := DAM_TOP - 0.8
	var foot := 18.0
	var up_x := DAM_X - 3.5           # the upstream face
	var crest_x := DAM_X + 3.5
	var toe_x := crest_x + (top - foot)
	var steps := 17
	for n in steps:
		var z0 := lerpf(DAM_ENDS.x, DAM_ENDS.y, float(n) / float(steps))
		var z1 := lerpf(DAM_ENDS.x, DAM_ENDS.y, float(n + 1) / float(steps))
		var v0 := z0 / 4.0
		var v1 := z1 / 4.0
		for row in 6:
			var y0 := lerpf(foot, top, float(row) / 6.0)
			var y1 := lerpf(foot, top, float(row + 1) / 6.0)
			_quad("concrete", [Vector3(up_x, y0, z0), Vector3(up_x, y0, z1), Vector3(up_x, y1, z1), Vector3(up_x, y1, z0)],
				[Vector2(v0, y0 / 4.0), Vector2(v1, y0 / 4.0), Vector2(v1, y1 / 4.0), Vector2(v0, y1 / 4.0)], Vector3.LEFT, true)
			var x0 := toe_x - (y0 - foot)
			var x1 := toe_x - (y1 - foot)
			_quad("concrete", [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)],
				[Vector2(v0, y0 / 3.0), Vector2(v1, y0 / 3.0), Vector2(v1, y1 / 3.0), Vector2(v0, y1 / 3.0)],
				Vector3(1.0, 1.0, 0.0).normalized(), true)
		_quad("concrete", [Vector3(up_x, top, z0), Vector3(up_x, top, z1), Vector3(crest_x, top, z1), Vector3(crest_x, top, z0)],
			[Vector2(0, v0), Vector2(0, v1), Vector2(2, v1), Vector2(2, v0)], Vector3.UP, true)
		if n % 4 == 2:   # amber spill lights down the face
			var mid := Vector3(toe_x - (top - foot) * 0.55, foot + (top - foot) * 0.55, (z0 + z1) / 2.0)
			_box("lamp", mid + Vector3(0.12, 0.0, 0.0), Vector3(0.3, 0.3, 1.2), 0.0, false, 0.0)
			island._light(mid + Vector3(2.5, 0.0, 0.0), w.NEON[2], 0.9)


## The reservoir behind the dam: a level sheet of water over the bowl, stopping at the
## dam's upstream face. Cells where the ground stands above the water are left out.
func _reservoir() -> void:
	# The sea's water (sea.gd), almost still. The old texture is still painted: its numbers come from this RNG.
	var old_tex := Tex.water(rng)
	var m: ShaderMaterial
	if island.sea != null:
		m = island.sea.sheet()
	else:
		m = w.mat(old_tex, Vector2(1.0 / 8.0, 1.0 / 8.0))
		m.set_shader_parameter("uv_scroll", Vector2(0.004, 0.007))
		m.set_shader_parameter("affine", 0.0)
		m.set_shader_parameter("ambient", Vector3(0.5, 0.45, 0.62))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face_x := DAM_X - 3.5
	var y := RESERVOIR.y
	var x := RESERVOIR.x - 60.0
	while x < face_x:
		var x1 := minf(x + CELL, face_x)
		var z := RESERVOIR.z - 60.0
		while z < RESERVOIR.z + 60.0:
			var low := minf(minf(_ground(x, z), _ground(x1, z)), minf(_ground(x, z + CELL), _ground(x1, z + CELL)))
			if low < y:
				for p in [Vector3(x, y, z), Vector3(x1, y, z), Vector3(x1, y, z + CELL),
						Vector3(x, y, z), Vector3(x1, y, z + CELL), Vector3(x, y, z + CELL)]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(p.x, p.z))
					st.add_vertex(p)
			z += CELL
		x = x1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)


## The village on the low shore: a charging station on the forecourt by the road, three
## buildings on stilts on the slope behind, a jetty, a courier terminal and a drop box.
func _village() -> void:
	var road: Dictionary = w.roads.route("heights road")
	var fore := _on_road(road, Vector2(-318, -240)) + Vector3(18.0, 0.0, 0.0)
	fore.y = _ground(fore.x, fore.z)
	# The canopy: four posts, a roof with a lit underside and a green band round its edge.
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			_box("metal", fore + Vector3(a * 4.5, 2.6, b * 3.0), Vector3(0.35, 5.2, 0.35), 0.0, true)
	_box("concrete", fore + Vector3(0.0, 5.4, 0.0), Vector3(11.0, 0.5, 8.0))
	_box("tube_white", fore + Vector3(0.0, 5.4, 0.0), Vector3(11.2, 0.14, 8.2), 0.0, false, 0.0)   # the canopy's edge: a white tube (was green neon)
	for z in [-1.5, 1.5]:
		_box("lamp_cool", fore + Vector3(0.0, 5.12, z), Vector3(8.0, 0.06, 0.4), 0.0, false, 0.0)
		_box("box1", fore + Vector3(0.0, 0.8, z * 1.4), Vector3(0.8, 1.6, 0.6), 0.0, true)     # chargers
	island._light(fore + Vector3(0.0, 4.0, 0.0), Color(0.6, 0.9, 1.0), 1.3)
	# Houses on stilts, their floors level with the uphill side of the slope.
	var homes := [[Vector2(-358, -268), 0.2, "facade%d" % 5], [Vector2(-360, -236), -0.15, "facade%d" % 9],
		[Vector2(-356, -298), 0.05, "facade%d" % 7]]
	for home in homes:
		var at: Vector2 = home[0]
		var yaw: float = home[1]
		var key: String = home[2] if island.defs.has(home[2]) else "concrete"
		var high := maxf(_ground(at.x - 5.0, at.y), _ground(at.x + 5.0, at.y))
		var low := minf(_ground(at.x - 5.0, at.y), _ground(at.x + 5.0, at.y))
		var floor_y := high + 0.6
		_box(key, Vector3(at.x, floor_y + 2.6, at.y), Vector3(8.0, 5.2, 7.0), yaw, true, 5.0)
		_box("roof", Vector3(at.x, floor_y + 5.3, at.y), Vector3(8.6, 0.2, 7.6), yaw)
		var axes := Basis(Vector3.UP, yaw)
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var leg := Vector3(at.x, 0.0, at.y) + axes * Vector3(a * 3.6, 0.0, b * 3.1)
				var g := _ground(leg.x, leg.z)
				_box("metal", Vector3(leg.x, (g + floor_y) / 2.0, leg.z), Vector3(0.3, floor_y - g + 0.4, 0.3), yaw)
		var porch := Vector3(at.x, floor_y, at.y) + axes * Vector3(4.6, 0.0, 0.0)
		_box("lamp", porch + Vector3(0.0, 2.6, 0.0), Vector3(0.12, 0.5, 1.4), yaw, false, 0.0)
		island._light(porch + Vector3(1.2, 2.0, 0.0), Color(1.0, 0.78, 0.5), 0.9)
		if floor_y - low > 1.5:
			_box("rust", Vector3(at.x, (low + floor_y) / 2.0, at.y), Vector3(1.2, floor_y - low, 1.2), yaw)  # services
	# A jetty out from the beach, with lamps at its end.
	var jetty := Vector3(-292.0, 0.5, -268.0)
	_box("concrete", jetty, Vector3(26.0, 1.6, 4.0), 0.0, true)
	for z in [-1.8, 1.8]:
		_box("lamp", jetty + Vector3(12.5, 1.1, z), Vector3(0.3, 0.6, 0.3), 0.0, false, 0.0)
	island._light(jetty + Vector3(10.0, 2.5, 0.0), Color(1.0, 0.78, 0.5), 1.0)


## A radio mast on the secondary peak: a tall tapering lattice with red beacons, the
## Heights' silhouette from the city.
func _mast() -> void:
	var base := Vector3(P2.x, _ground(P2.x, P2.z), P2.z)
	var tall := 46.0
	var legs: Array[Vector3] = []
	for k in 3:
		var a := TAU * float(k) / 3.0
		legs.append(Vector3(cos(a), 0.0, sin(a)))
	for k in 3:
		_beam("metal", base + legs[k] * 3.2, base + Vector3(0.0, tall, 0.0) + legs[k] * 0.5, 0.3)
	for level in 7:
		var y := tall * float(level + 1) / 8.0
		var r := lerpf(3.2, 0.5, y / tall)
		for k in 3:
			_beam("metal", base + Vector3(0.0, y, 0.0) + legs[k] * r, base + Vector3(0.0, y, 0.0) + legs[(k + 1) % 3] * r, 0.15)
		if level % 3 == 1:
			_box("beacon", base + Vector3(0.0, y, 0.0) + legs[0] * (r + 0.2), Vector3(0.4, 0.4, 0.4), 0.0, false, 0.0)
	_box("metal", base + Vector3(0.0, tall + 3.0, 0.0), Vector3(0.25, 6.0, 0.25))
	_box("beacon", base + Vector3(0.0, tall + 6.4, 0.0), Vector3(0.9, 0.9, 0.9), 0.0, false, 0.0)
	_box("concrete", base + Vector3(4.5, 1.2, 2.0), Vector3(4.0, 2.6, 3.0), 0.4, true)   # the equipment hut


## A few green markers along the top of the channel's banks, so its line reads from the air.
func _channel_markers() -> void:
	var r: Dictionary = w.roads.route("flood channel")
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	for k in range(8, pos.size() - 4, 20):
		for s in [-1.0, 1.0]:
			var p: Vector3 = pos[k] + right[k] * s * (half[k] + BANKS.y + 0.3) + Vector3(0.0, BANKS.x + 0.6, 0.0)
			_box("neon_dim4", p, Vector3(0.25, 1.2, 0.25), 0.0, false, 0.0)


## Two drop points (the summit, the dock) and a courier terminal at the village, made the
## way island.gd makes its own, so they join the courier work.
func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var summit := SUMMIT + Vector3(-6.0, 0.0, -9.0)
	var dock := Vector3(-306.0, 0.0, -262.0)
	for place in [["HEIGHTS SUMMIT", summit], ["HEIGHTS DOCK", dock]]:
		var at: Vector3 = place[1]
		var pos := Vector3(at.x, _ground(at.x, at.z) + 0.6, at.z)
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		island._light(pos + Vector3(-1.2, 1.0, 0.0), green, 0.6)
	var road: Dictionary = w.roads.route("heights road")
	var at := _on_road(road, Vector2(-318, -240)) + Vector3(18.0, 0.0, 8.0)
	var pos := Vector3(at.x, _ground(at.x, at.z) + 0.8, at.z)
	var amber: Color = w.NEON[2]
	var terminal: Node3D = w.box(pos, Vector3(1.0, 1.6, 1.0),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true)
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", w.job_prompt)
	terminal.set_meta("action", w.take_job.bind(pos))
	terminal.set_meta("gesture", "interact")
	island._light(pos + Vector3(1.4, 0.8, 0.0), amber, 1.0)


## Points on the Heights' land every `step` metres, at their ground height, for the phone's map.
func map_samples(step: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := ORIGIN.x
	while x <= ORIGIN.x + SIZE.x:
		var z := ORIGIN.z
		while z <= ORIGIN.z + SIZE.y:
			var y := land_at(Vector3(x, 0.0, z))
			if not is_nan(y):
				out.append(Vector3(x, y, z))
			z += step
		x += step
	return out
