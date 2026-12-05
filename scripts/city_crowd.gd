extends Node
## The street people of the old city's ordinary blocks (boulevards.gd `lots`: the 3 m pavements, boulevard sidewalks,
## pocket parks and coin car parks). The city is too big to people all at once, so people come out round the camera:
## a block whose centre comes within ACTIVE gets its people (a few a frame), and loses them past RELEASE.
## What a block gets is fixed by its own seed (hash of the cell ^ SEED), so a block looks the same each time you come
## back, and nothing here draws from any other RNG: the city does not move.
##
## Spots: boulevards.gd's records (`people`: park and bus-stop benches, the bus stop, coin car-park pay machines),
## and the island's ground-floor bays (groundfloor.gd `bays`: crowd.gd `bay_spots`: counters, sills, windows, doors,
## pairs). Each spot is tested against the physics world (nothing solid where a body would stand) and kept clear of
## anything usable. Walkers go round their own block's pavement ring (the middle of the pavement, from the lot's
## building line and the kerb), stepping round what stands on it: solid things are found by sampling the physics
## world along the ring once per block, trees from boulevards.gd, people as they come out. At a corner a walker now
## and then crosses to the facing corner of the next ordinary block (CROSSING).

const Npc := preload("res://scripts/npc.gd")
const People := preload("res://scripts/people.gd")
const Crowd := preload("res://scripts/crowd.gd")

const ACTIVE := 60.0        # a block's people come out when its centre is this close to the camera (flat metres)
const RELEASE := 85.0       # and go when it is further than this
const PER_FRAME := 2        # people made per frame at most
const EVERY := 0.4          # seconds between looks round
const STAY := Vector2i(0, 2)   # people who stay put on a block (range; a pair counts once)
const WALK_CHANCE := 0.5    # chance a block has a walker
const SPACING := 2.5        # metres between two groups that stay put
const CLEAR_USE := 1.6      # from anything the player can use
const CLEAR_CAST := 2.5     # from where a named person (cast.gd, cast_sim.gd) stands or will stand
const PAVE_Y := 0.06
const PARK_WALL := 8.85     # a pocket park's low wall stands 8.7 from the block centre (plus its half width)
const SEED := 52817
const CROSSING := 0.3       # chance a walker at a corner crosses to the next block (over the zebra)
const BUCKET := 4.0

var w
var isl
var blvd
var people
var nodes: Array[Vector3] = []    # walkers' rings, made per block on first use
var links: Array = []             # node -> [[other node, false]]
var edge_room := {}               # Vector2i(lo, hi) node pair -> [room toward the wall, room toward the kerb, wall direction]
var live := {}                    # cell -> [npc]
var _rings := {}                  # cell -> [node indices]
var _corner := {}                 # node -> [cell, Vector2i corner sign]
var _linked := {}                 # node -> true once its crossings are linked
var _bays := {}                   # cell -> [bay]
var _kerb_cache := {}             # cell -> `_kerbs`
var _marks := {}                  # cell -> {"seats": [], "stands": []}
var _obstacles := {}              # bucket -> [Vector3 (y = radius)], solid things on the pavements
var _people_obs := {}             # bucket -> [Vector3], people who stay put
var _uses: Array[Vector3] = []
var _lanes: Array = []            # garages' drive-in paths (crowd.gd `garage_lanes`)
var _cast_spots: Array[Vector3] = []   # every cast place's spot the story sites give (world.story)
var _poles: Array[Vector3] = []   # plates.gd's street name poles (not solid: the physics tests miss them)
var _poles_in := false
var _queue: Array = []            # [cell, spec]
var _clock := 0.0
var _awake := false
var stay := STAY                  # a district's crowd may set its own
var _list := OS.get_environment("LOWLIGHT_CROWD_LIST") != ""


func setup(world) -> void:
	w = world
	name = "CityCrowd"
	isl = w.island
	if isl == null or isl.blvd == null or not People.available() or OS.get_environment("LOWLIGHT_NPCS") == "off":
		return
	blvd = isl.blvd
	people = People.new(w)
	for bay: Dictionary in isl.gf.bays:
		var cell: Vector2i = w.cell_at((bay["o"] as Vector3) - (bay["n"] as Vector3) * 0.5)
		if _is_block(cell):
			if not _bays.has(cell):
				_bays[cell] = []
			_bays[cell].append(bay)
	var marks: Dictionary = blvd.people
	for kind in ["seats", "stands"]:
		for m: Array in marks[kind]:
			var cell: Vector2i = w.cell_at(m[0])
			if not _marks.has(cell):
				_marks[cell] = {"seats": [], "stands": []}
			_marks[cell][kind].append(m)
	for t: Vector3 in marks["trees"]:
		_add(_obstacles, t, 0.75)   # the pit's guard rails reach 0.7 out
	_wake.call_deferred()


## Once the world is complete (homes' doors, cigarette machines are placed late), note every usable thing.
func _wake() -> void:
	await w.get_tree().process_frame
	await w.get_tree().process_frame
	await Crowd.wait_for_garages(w)
	_lanes = Crowd.garage_lanes(w)
	await Crowd.wait_for_plates(w)
	_poles = Crowd.pole_feet(w)
	_poles_in = true
	_clear_poles(0)
	for f in _poles:
		_add(_obstacles, f, Crowd.POLE_R)
	for b in w.find_children("*", "StaticBody3D", true, false):
		if b.has_meta("action"):
			_uses.append(b.global_position)
	if w.get("story") != null and w.story.has_method("spot"):
		var Cast = load("res://scripts/cast.gd")
		for place in Cast.PLACES:
			var sp = w.story.spot(place)
			if sp is Vector4:
				_cast_spots.append(Vector3(sp.x, sp.y, sp.z))
	_awake = true


## Where the named people stand or will stand: the story sites' spots, the places cast_sim.gd has resolved so far,
## and wherever each of the seven is now.
func _cast_points() -> Array:
	var out: Array = _cast_spots.duplicate()
	var cast = w.get("cast")
	if cast != null:
		var sp = cast.get("spots")
		if sp is Dictionary:
			for k in sp:
				if (sp[k] as Dictionary).has("pos"):
					out.append(sp[k]["pos"])
		var on = cast.get("on")
		if on is Dictionary:
			for id in on:
				var n = (on[id] as Dictionary).get("npc")
				if n != null and is_instance_valid(n):
					out.append((n as Node3D).global_position)
	return out


func _process(delta: float) -> void:
	if not _awake:
		return
	for n in PER_FRAME:
		if _queue.is_empty():
			break
		var job: Array = _queue.pop_front()
		if live.has(job[0]):
			_make(job[0], job[1])
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = EVERY
	var cam: Camera3D = (get_tree().get_meta("city_eye") if get_tree().has_meta("city_eye") else get_viewport().get_camera_3d())   # a home's city view (housing/window_view.gd)
	if cam == null:
		return
	var p := cam.global_position
	var here_ok := _wanted_here(p)
	for cell: Vector2i in live.keys():
		if not here_ok or _flat(_centre(cell), p) > RELEASE:
			_release(cell)
	if not here_ok:
		return
	var here: Vector2i = _cell_of(p)
	var reach := ceili(ACTIVE / _pitch()) + 1
	for di in range(-reach, reach + 1):
		for dj in range(-reach, reach + 1):
			var cell := here + Vector2i(di, dj)
			if not live.has(cell) and _is_block(cell) and _flat(_centre(cell), p) < ACTIVE:
				_activate(cell)


# --- a block's people --------------------------------------------------------------------------------------------

func _activate(cell: Vector2i) -> void:
	live[cell] = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(cell) ^ SEED
	var ring := _ring(cell)
	var lists := _spot_lists(cell, r)
	var first: Array = lists[0]
	var rest: Array = lists[1]
	var want := _want(cell, r)
	var taken: Array[Vector3] = []
	for spot: Dictionary in first + rest:
		if taken.size() >= want:
			break
		if _room_for(spot, taken):
			taken.append(spot["at"])
			for one: Dictionary in spot["people"]:
				_queue.append([cell, one.merged({"seed": r.randi()})])
	if not ring.is_empty() and r.randf() < WALK_CHANCE:
		_queue.append([cell, {"walk": ring[r.randi() % ring.size()], "seed": r.randi()}])


## [spots to try first, the rest], each shuffled. Seats and stops first (they are what a park or a bus stop is for),
## then the bays' spots.
func _spot_lists(cell: Vector2i, r: RandomNumberGenerator) -> Array:
	var first: Array = []
	var marks: Dictionary = _marks.get(cell, {"seats": [], "stands": []})
	for m: Array in marks["seats"]:
		first.append({"at": m[0], "people": [{"pos": m[0] - Vector3(0, (m[0] as Vector3).y - PAVE_Y, 0), "face": m[1],
			"clip": "sit_idle", "seat": (m[0] as Vector3).y, "sit_back": 0.0}]})
	for m: Array in marks["stands"]:
		first.append({"at": m[0], "people": [{"pos": m[0], "face": m[1], "clip": ["phone", "idle_look", "smoke"][r.randi() % 3]}]})
	_shuffle(first, r)
	var out := {"bench": [], "sill": [], "counter": [], "door": [], "window": [], "pair": []}
	Crowd.bay_spots(out, _bays.get(cell, []), r, 0.9)
	var rest: Array = []
	for kind in out:
		rest.append_array(out[kind])
	_shuffle(rest, r)
	return [first, rest]


# --- the hooks a district's crowd overrides (kiln_crowd.gd) -------------------------------------------------------

## How many groups stay put on this block now.
func _want(_cell: Vector2i, r: RandomNumberGenerator) -> int:
	return r.randi_range(stay.x, stay.y)


## False where no one should be out round the camera (kiln_crowd.gd: up on the decks, over the Sump).
func _wanted_here(_p: Vector3) -> bool:
	return true


func _is_block(cell: Vector2i) -> bool:
	return blvd.lots.has(cell)


func _cell_of(p: Vector3) -> Vector2i:
	return w.cell_at(p)


func _pitch() -> float:
	return w.PITCH


func _make(cell: Vector2i, one: Dictionary) -> void:
	if w.get("enemies") != null and w.enemies.dead.has(one["seed"]):
		return   # killed earlier this session (enemies.gd): the block comes back without them
	var r := RandomNumberGenerator.new()
	r.seed = one["seed"]
	var p: Dictionary = people.person(r)
	var npc: Node3D = Npc.new()
	var height := r.randf_range(1.66, 1.84) if p["sex"] == "m" else r.randf_range(1.55, 1.72)
	if one.has("walk"):
		var choices: Array = People.walk_choices(p["sex"])
		w.add_child(npc)
		npc.setup_person(w, r, p, choices[r.randi() % choices.size()], height)
		npc.follow(self, one["walk"], r)
	else:
		var face: Vector3 = one["face"]
		var pos: Vector3 = one["pos"]
		if one.has("seat"):
			pos += face * (0.06 + float(one["sit_back"]))
		npc.position = pos
		npc.rotation.y = atan2(face.x, face.z)
		w.add_child(npc)
		npc.setup_pose(w, r, p, one["clip"], height, float(one.get("seat", -1.0)) - pos.y)
		if one["clip"] == "smoke" and w.crowd != null:
			npc.light_up(w.crowd._cig_materials())
		_add(_people_obs, pos, 0.4)
		npc.set_meta("blocks", pos)
	npc.set_meta("person_seed", one["seed"])   # the same person every visit: a generic recruit later (GAMEPLAY.md)
	npc.add_to_group("street_people")
	live[cell].append(npc)
	if _list:
		print("CITY CROWD %s %s %s" % [cell, one.get("clip", "walk"), npc.position])


func _release(cell: Vector2i) -> void:
	for npc in live[cell]:   # untyped: enemies.gd may have freed one (fled out of sight, a body cleared)
		if is_instance_valid(npc):
			if npc.has_meta("blocks"):
				_remove(_people_obs, npc.get_meta("blocks"))
			npc.queue_free()
	live.erase(cell)


## Nothing solid where the bodies would be, clear of usable things and of the block's other groups.
func _room_for(spot: Dictionary, taken: Array[Vector3]) -> bool:
	var c: Vector3 = spot["at"]
	for t in taken:
		if _flat(t, c) < SPACING:
			return false
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.25
	q.shape = ball
	for one: Dictionary in spot["people"]:
		var p: Vector3 = one["pos"]
		if Crowd.in_lane(_lanes, p) or Crowd.near_pole(_poles, p):
			return false
		for u in _uses:
			if _flat(u, p) < CLEAR_USE:
				return false
		for cs in _cast_points():
			if absf(cs.y - p.y) < 3.0 and _flat(cs, p) < CLEAR_CAST:
				return false
		var y := (float(one["seat"]) + 0.45) if one.has("seat") else p.y + 1.05
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y, p.z))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true


# --- walkers' rings ----------------------------------------------------------------------------------------------

## The block's ring along the middle of its pavement (four corners), made once. Per side: the kerb (the block's
## edge, or a boulevard's kerb), the building line (the lot; a park's wall). Solid things on it are sampled now.
func _ring(cell: Vector2i) -> Array:
	if _rings.has(cell):
		return _rings[cell]
	var c := _centre(cell)
	var lot: Dictionary = blvd.lot_of(cell)   # an ordinary block's lot, or a downtown block's (downtown_crowd.gd)
	var park: bool = blvd.open_lots.get(cell, "") == "park"
	var kerb := _kerbs(cell)
	var face := {}
	for ax in [0, 2]:
		var f: Vector2 = lot[ax]
		var mid: float = c.x if ax == 0 else c.z
		if park:
			f = Vector2(mid - PARK_WALL, mid + PARK_WALL)
		face[ax] = f
	var line := {}
	var half := {}
	for ax in [0, 2]:
		var k: Vector2 = kerb[ax]
		var f: Vector2 = face[ax]
		line[ax] = Vector2((k.x + f.x) / 2.0, (k.y + f.y) / 2.0)
		half[ax] = Vector2((f.x - k.x) / 2.0, (k.y - f.y) / 2.0)
	var lx: Vector2 = line[0]
	var lz: Vector2 = line[2]
	if lx.y - lx.x < 4.0 or lz.y - lz.x < 4.0 or (half[0] as Vector2).x < 0.4 or (half[2] as Vector2).x < 0.4:
		_rings[cell] = []
		return []
	var corners := [Vector3(lx.x, PAVE_Y, lz.x), Vector3(lx.y, PAVE_Y, lz.x), Vector3(lx.y, PAVE_Y, lz.y), Vector3(lx.x, PAVE_Y, lz.y)]
	# Sides: 0 low z, 1 high x, 2 high z, 3 low x; each with its pavement's half width and the way to the wall.
	var sides := [[(half[2] as Vector2).x, Vector3(0, 0, 1)], [(half[0] as Vector2).y, Vector3(-1, 0, 0)],
		[(half[2] as Vector2).y, Vector3(0, 0, -1)], [(half[0] as Vector2).x, Vector3(1, 0, 0)]]
	return _ring_from(cell, corners, sides)


## Makes a block's ring from its four corners (in order round the block, starting at the block frame's (-, -)
## corner, then (+, -), (+, +), (-, +)) and its four sides ([half width, way to the wall], side i from corner i to
## i + 1); samples what stands on it.
func _ring_from(cell: Vector2i, corners: Array, sides: Array) -> Array:
	var start := nodes.size()
	var signs := [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
	for i in 4:
		_corner[nodes.size()] = [cell, signs[i]]
		nodes.append(corners[i])
		links.append([])
	var ring: Array = []
	for i in 4:
		var a := start + i
		var b := start + (i + 1) % 4
		links[a].append([b, false])
		links[b].append([a, false])
		var hw: float = sides[i][0]
		edge_room[Vector2i(mini(a, b), maxi(a, b))] = [maxf(hw - 0.35, 0.0), maxf(hw - 0.25, 0.0), sides[i][1]]
		_sample(nodes[a], nodes[b], hw)
		_round_portal(a, b)
		ring.append(a)
	_rings[cell] = ring
	if _poles_in:
		_clear_poles(start)
	return ring


## Walkers' corners from node `from` on pushed off plates.gd's poles toward their block (crowd.gd `off_poles`).
func _clear_poles(from: int) -> void:
	for i in range(from, nodes.size()):
		if _corner.has(i):
			nodes[i] = Crowd.off_poles(nodes[i], _centre(_corner[i][0]), _poles)


## A garage portal standing on the side from a to b: the walkers' way round it (crowd.gd `detour`) replaces the link.
func _round_portal(a: int, b: int) -> void:
	var pts := Crowd.detour(_lanes, nodes[a], nodes[b])
	if pts.is_empty():
		return
	for pair in [[a, b], [b, a]]:
		for l: Array in links[pair[0]]:
			if l[0] == pair[1]:
				links[pair[0]].erase(l)
				break
	var room: Array = edge_room[Vector2i(mini(a, b), maxi(a, b))]
	var line := [nodes[a], (nodes[b] - nodes[a]).normalized()]
	var prev := a
	for p: Vector3 in pts:
		nodes.append(Vector3(p.x, nodes[a].y, p.z))
		links.append([])
		_join(prev, nodes.size() - 1, room, line)
		prev = nodes.size() - 1
	_join(prev, b, room, line)


## Links a stretch of a way round a portal: on the pavement's own line it keeps the pavement's room to step aside,
## off it none toward the wall and a little toward the street.
func _join(a: int, b: int, room: Array, line: Array) -> void:
	links[a].append([b, false])
	links[b].append([a, false])
	var on := true
	for i in [a, b]:
		var rel: Vector3 = nodes[i] - (line[0] as Vector3)
		on = on and (rel - (line[1] as Vector3) * rel.dot(line[1])).length() < 0.1
	edge_room[Vector2i(mini(a, b), maxi(a, b))] = room if on else [0.0, 0.2, room[2]]


## Solid things standing on one side's pavement: a ball every 0.5 m along and 0.35 m across, at waist height.
func _sample(a: Vector3, b: Vector3, hw: float) -> void:
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	q.shape = ball
	if w.player != null:
		q.exclude = [w.player.get_rid()]
	var dir := (b - a).normalized()
	var across := Vector3(dir.z, 0.0, -dir.x)
	var length := a.distance_to(b)
	var seen := {}
	for s in range(0, int(length / 0.5) + 1):
		var off := -hw + 0.2
		while off <= hw - 0.2:
			var p := a + dir * (s * 0.5) + across * off
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + 0.9, p.z))
			if not space.intersect_shape(q, 1).is_empty():
				var key := Vector2i(roundi(p.x / 0.4), roundi(p.z / 0.4))
				if not seen.has(key):
					seen[key] = true
					_add(_obstacles, p, 0.3)
			off += 0.35


# --- the interface npc.gd's walkers use (as crowd.gd) ------------------------------------------------------------

func next_node(at: int, from: int, r: RandomNumberGenerator) -> int:
	_link_out(at)
	var ring: Array = []
	var over: Array = []
	for l: Array in links[at]:
		if l[0] != from:
			(over if l[1] else ring).append(l[0])
	if not over.is_empty() and r.randf() < CROSSING:
		return over[r.randi() % over.size()]
	if ring.is_empty():
		return from
	if from < 0 or not _corner.has(at):
		return ring[r.randi() % ring.size()]
	# Once going round, keep going the same way: the ring corner that is not where it came from (after a crossing,
	# either way).
	return ring[0] if ring.size() == 1 or not _corner.has(from) or _corner[from][0] != _corner[at][0] or r.randf() < 0.5 else ring[1]


## A corner's crossings to the facing corners of the next blocks over (their rings made now if need be).
func _link_out(at: int) -> void:
	if _linked.has(at) or not _corner.has(at):
		return
	_linked[at] = true
	var cell: Vector2i = _corner[at][0]
	var sg: Vector2i = _corner[at][1]
	for step in [[Vector2i(sg.x, 0), Vector2i(-sg.x, sg.y)], [Vector2i(0, sg.y), Vector2i(sg.x, -sg.y)]]:
		var other: Vector2i = cell + step[0]
		if not _is_block(other):
			continue
		var ring := _ring(other)
		if ring.is_empty():
			continue
		for n in ring:
			if _corner[n][1] == step[1]:
				var known := false
				for l: Array in links[at]:
					known = known or l[0] == n
				if not known and Crowd.crossing_clear(w, nodes[at], nodes[n], _kerb_off(at, nodes[n]), _kerb_off(n, nodes[at])):
					links[at].append([n, true])
					links[n].append([at, true])


## How far a crossing from corner `at` toward `to` runs on its own pavement before the kerb: the half width of the
## ring side whose wall lies along the crossing (`edge_room` keeps it less 0.25), plus 0.7 (bollards and lamp posts
## stand on the kerb line beside the zebra; the walkers pass those as before).
func _kerb_off(at: int, to: Vector3) -> float:
	var dir := Vector3(to.x - nodes[at].x, 0.0, to.z - nodes[at].z).normalized()
	var best := Crowd.CROSS_END
	for l: Array in links[at]:
		if l[1]:
			continue
		var room = edge_room.get(Vector2i(mini(at, l[0]), maxi(at, l[0])))
		if room is Array and absf((room[2] as Vector3).dot(dir)) > 0.9:
			best = maxf(best, float(room[1]) + 0.25 + 0.7)
	return best


func on_pavement(a: int, b: int) -> bool:
	for l: Array in links[a]:
		if l[0] == b:
			return not l[1]
	return true


func side_room(a: int, b: int, _base: Vector3, left: Vector3) -> Vector2:
	if not on_pavement(a, b):
		return Vector2(0.6, 0.6)
	var e: Array = edge_room.get(Vector2i(mini(a, b), maxi(a, b)), [0.3, 0.3, Vector3.ZERO])
	return Vector2(e[0], e[1]) if left.dot(e[2]) > 0.0 else Vector2(e[1], e[0])


## How far to the left of the line (negative: right) to walk past what stands ahead: the free offset nearest the
## walker's own (`current`), the line itself if that is free. Every ball within reach blocks [side - gap, side + gap];
## a wide box sampled as several balls is one blocked stretch, so the walker goes round its end, not into it.
func steer(base: Vector3, dir: Vector3, current: float, limit_left: float, limit_right: float) -> float:
	var left := Vector3(dir.z, 0.0, -dir.x)
	var blocked: Array[Vector2] = []
	var cell := Vector2i(floori(base.x / BUCKET), floori(base.z / BUCKET))
	for store in [_obstacles, _people_obs]:
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for o: Vector3 in store.get(cell + Vector2i(dx, dz), []):
					var rel := Vector3(o.x - base.x, 0.0, o.z - base.z)
					var ahead := rel.dot(dir)
					if ahead < -0.4 or ahead > 2.2:
						continue
					var side := rel.dot(left)
					var gap := o.y + 0.3
					blocked.append(Vector2(side - gap, side + gap))
	if blocked.is_empty():
		return clampf(0.0, -limit_right, limit_left)
	var tries: Array[float] = [0.0, limit_left, -limit_right]
	for b in blocked:
		tries.append(b.x)
		tries.append(b.y)
	var best := INF
	for c in tries:
		if c > limit_left + 0.001 or c < -limit_right - 0.001:
			continue
		var free := true
		for b in blocked:
			if c > b.x + 0.001 and c < b.y - 0.001:
				free = false
				break
		if free and (c == 0.0 or absf(c - current) < absf(best - current)) and best != 0.0:
			best = c
	if best != INF:
		return clampf(best, -limit_right, limit_left)
	return _steer_one(base, dir, current, limit_left, limit_right)


## No free offset between the limits: the old one-ball-at-a-time dodge (it squeezes past as best it can).
func _steer_one(base: Vector3, dir: Vector3, current: float, limit_left: float, limit_right: float) -> float:
	var left := Vector3(dir.z, 0.0, -dir.x)
	var want := 0.0
	var cell := Vector2i(floori(base.x / BUCKET), floori(base.z / BUCKET))
	for store in [_obstacles, _people_obs]:
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for o: Vector3 in store.get(cell + Vector2i(dx, dz), []):
					var rel := Vector3(o.x - base.x, 0.0, o.z - base.z)
					var ahead := rel.dot(dir)
					if ahead < -0.4 or ahead > 2.2:
						continue
					var side := rel.dot(left)
					var gap := o.y + 0.3
					if absf(side - want) >= gap:
						continue
					var best := INF
					for c in [side + gap, side - gap]:
						if c <= limit_left and c >= -limit_right and absf(c - current) < absf(best - current):
							best = c
					if best != INF:
						want = best
	return clampf(want, -limit_right, limit_left)


## A block's kerbs per axis ({0: x span, 2: z span}): the block's edge, or a boulevard's or avenue's kerb.
func _kerbs(cell: Vector2i) -> Dictionary:
	if _kerb_cache.has(cell):
		return _kerb_cache[cell]
	var c := _centre(cell)
	var kerb := {0: Vector2(c.x - w.BLOCK / 2.0, c.x + w.BLOCK / 2.0), 2: Vector2(c.z - w.BLOCK / 2.0, c.z + w.BLOCK / 2.0)}
	for m in blvd.maps.get(cell, []):
		var ax: int = m[0]
		var k: Vector2 = kerb[ax]
		if float(m[2]) > 0.0:
			k.y = float(m[1]) - blvd.kerb_of(m)
		else:
			k.x = float(m[1]) + blvd.kerb_of(m)
		kerb[ax] = k
	_kerb_cache[cell] = kerb
	return kerb


## Pavement height inside a block's kerbs, road height (0) on a crossing (a boulevard's or avenue's carriageway runs
## into the old block square: its kerb stands 5.4 m from the block's centre).
func ground_y(p: Vector3) -> float:
	var c: Vector2i = w.cell_at(p)
	var k := _kerbs(c)
	var kx: Vector2 = k[0]
	var kz: Vector2 = k[2]
	if p.x >= kx.x and p.x <= kx.y and p.z >= kz.x and p.z <= kz.y:
		return PAVE_Y
	return 0.0


# --- helpers -----------------------------------------------------------------------------------------------------

func _centre(cell: Vector2i) -> Vector3:
	return Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _add(store: Dictionary, p: Vector3, radius: float) -> void:
	var key := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
	if not store.has(key):
		store[key] = []
	store[key].append(Vector3(p.x, radius, p.z))


func _remove(store: Dictionary, p: Vector3) -> void:
	var key := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
	var list: Array = store.get(key, [])
	for i in list.size():
		if absf(list[i].x - p.x) < 0.01 and absf(list[i].z - p.z) < 0.01:
			list.remove_at(i)
			return


func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var x = a[i]
		a[i] = a[j]
		a[j] = x
