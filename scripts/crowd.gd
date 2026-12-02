extends Node
## The ward's street people, placed where people would be: a few walking the pavements (crossing at the
## zebras), the rest staying put — sitting on benches and shop-window sills, eating at noodle counters,
## hanging about beside doors, looking in shop windows, a pair talking. Bodies come from people.gd.
##
## Spots are read from what the ward's builders recorded, never from their RNG:
## - groundfloor.gd's bay record (world meta "gf_ward_bays": doors, noodle counters, sills, room in front),
## - detail.gd's own shop and door spans on each tower face (`gf_x` / `gf_z`), its benches ("ward_benches")
##   and wall props ("ward_props"), and groundfloor.gd's lamp posts ("gf_ward_posts").
## Everything here draws from its own RNG (world.PEOPLE_SEED), so nothing else in the city moves.
## Once the world is complete (housing doors, cigarette machines), anyone standing on something usable
## is taken away (`_tidy`), so nobody blocks a door the player needs.
##
## Walkers follow a graph round each block's pavement (`R` from the block centre) with crossings between
## neighbouring blocks' corners; they step aside for whatever stands on the pavement (`steer`).

const Npc := preload("res://scripts/npc.gd")
const People := preload("res://scripts/people.gd")

## How many of each. Spare on purpose: the ward is 16 blocks.
const WALKERS := 5
const QUOTA := {"bench": 3, "sill": 2, "counter": 2, "door": 4, "window": 2, "pair": 1}
const R := 9.1            # walkers' line, block centre to the middle of the pavement (wall 8.5, kerb 10)
const PAVE_Y := 0.06      # top of the pavement (the block slab)
const SPACING := 3.0      # metres between two groups that stay put
const CLEAR_PROP := 0.95  # from a wall prop (bin, crates, vending machine, bench)
const CLEAR_POST := 0.6   # from a lamp post
const CLEAR_USE := 1.6    # from anything the player can use
const CROSSING := 0.35    # chance a walker at a corner crosses the street rather than turning
const BUCKET := 4.0

var w
var people
var rng := RandomNumberGenerator.new()
var nodes: Array[Vector3] = []     # walkers' graph: corners of every block's pavement ring
var links: Array = []              # node -> [[other node, is_crossing]]
var still: Array = []              # people who stay put: [npc, spot]
var walkers: Array = []
var _obstacles := {}               # Vector2i bucket -> [Vector3 (y = radius)]
var _props: Array = []
var _posts: Array = []
var _taken: Array[Vector3] = []    # group centres already used
var _cig_mats := {}


func setup(world) -> void:
	w = world
	name = "Crowd"
	if not People.available() or OS.get_environment("LOWLIGHT_NPCS") == "off":
		return
	people = People.new(w)
	rng.seed = w.PEOPLE_SEED
	_props = w.get_meta("ward_props", [])
	_posts = w.get_meta("gf_ward_posts", [])
	for p: Vector3 in _props:
		_block(p, 0.55)
	for p: Vector3 in _posts:
		_block(p, 0.2)
	var spots := _spots()
	for kind in ["bench", "counter", "sill", "door", "window", "pair"]:
		var list: Array = spots[kind]
		_shuffle(list)
		var made := 0
		for spot: Dictionary in list:
			if made >= int(QUOTA[kind]):
				break
			if not _room_for(spot):
				continue
			_taken.append(spot["at"])
			for one: Dictionary in spot["people"]:
				_place(one)
			made += 1
	_graph()
	for n in WALKERS:
		var p: Dictionary = people.person(rng)
		var choices: Array = People.walk_choices(p["sex"])
		var npc: Node3D = Npc.new()
		w.add_child(npc)
		npc.setup_person(w, rng, p, choices[rng.randi() % choices.size()], _height(p["sex"]))
		npc.follow(self, rng.randi() % nodes.size(), rng)
		npc.add_to_group("street_people")
		walkers.append(npc)
	_tidy.call_deferred()
	if OS.get_environment("LOWLIGHT_CROWD_LIST") != "":
		for e: Array in still:
			print("CROWD still %s %s" % [e[1]["clip"], (e[0] as Node3D).position])
		print("CROWD %d still, %d walking" % [still.size(), walkers.size()])


## Every candidate spot, by kind. A spot is {"at": centre, "people": [{pos, face, clip, seat}]}.
func _spots() -> Dictionary:
	var out := {"bench": [], "sill": [], "counter": [], "door": [], "window": [], "pair": []}
	for b: Array in w.get_meta("ward_benches", []):
		var p: Vector3 = b[0]
		var inward: Vector3 = b[1]
		var along := Vector3.UP.cross(inward)
		var seat := Vector3(p.x, PAVE_Y, p.z) + inward * 0.06
		var group := []
		var two := rng.randf() < 0.4
		for off in ([-0.42, 0.42] if two else [rng.randf_range(-0.35, 0.35)]):
			group.append({"pos": seat + along * off, "face": -inward, "clip": "sit_idle", "seat": 0.49, "sit_back": 0.06})
		out["bench"].append({"at": p, "people": group, "skip": [p]})
	bay_spots(out, w.get_meta("gf_ward_bays", []), rng, 0.6)
	# detail.gd's own shop or door on each street face of a tower.
	for twr: Dictionary in w.towers:
		var pos := Vector3(twr["x"], 0.0, twr["z"])
		var size := Vector3(twr["w"], twr["h"], twr["d"])
		for face in ["x", "z"]:
			var span: Array = twr.get("gf_" + face, [])
			if span.size() != 2:
				continue
			var n := Vector3(float(twr["a"]), 0, 0) if face == "x" else Vector3(0, 0, float(twr["b"]))
			var axis := Vector3(0, 0, 1) if face == "x" else Vector3(1, 0, 0)
			var wall := pos + n * absf(size.dot(n)) / 2.0 + Vector3(0, PAVE_Y, 0)
			var mid: Vector3 = wall + axis * float(span[0])
			var width: float = span[1]
			if width <= 1.01:   # a plain door
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var p: Vector3 = mid + axis * side * 0.95 + n * 0.5
				out["door"].append({"at": p, "people": [
					{"pos": p, "face": turn(n, -side * rng.randf_range(0.3, 0.9)), "clip": loiter_clip(rng)}]})
			else:               # a shopfront under its awning
				var p: Vector3 = mid + axis * rng.randf_range(-width / 2.0 + 0.5, width / 2.0 - 0.5) + n * 0.72
				out["window"].append({"at": p, "people": [
					{"pos": p, "face": turn(-n, rng.randf_range(-0.3, 0.3)), "clip": "idle_look"}]})
	return out


static func loiter_clip(r: RandomNumberGenerator) -> String:
	return ["phone", "smoke", "idle_look", "idle_chill", "smoke"][r.randi() % 5]

## Spots in front of ground-floor bays (groundfloor.gd's record): noodle counters, shop-window sills and windows,
## beside doors, a pair talking along a solid stretch. Adds to `out` by kind; shared with city_crowd.gd.
static func bay_spots(out: Dictionary, bays: Array, r: RandomNumberGenerator, room_min: float) -> void:
	for bay: Dictionary in bays:
		var o: Vector3 = bay["o"]
		var n: Vector3 = bay["n"]
		var t: Vector3 = bay["t"]
		var b0: float = bay["b0"]
		var b1: float = bay["b1"]
		var d0: float = bay["d0"]
		var d1: float = bay["d1"]
		var room: float = (bay["room"] as Vector2).x
		var kind: String = bay["name"]
		if room < room_min:
			continue
		var at := func(a: float, depth: float) -> Vector3:
			return Vector3(o.x, PAVE_Y, o.z) + t * a + n * depth
		# The solid stretches of the bay (either side of its door).
		var parts: Array = [Vector2(b0 + 0.3, d0), Vector2(d1, b1 - 0.3)] if d1 > d0 else [Vector2(b0 + 0.3, b1 - 0.3)]
		if kind == "noodle":
			for part: Vector2 in parts:
				if part.y - part.x < 1.0:
					continue
				var a := r.randf_range(part.x + 0.4, part.y - 0.4)
				out["counter"].append({"at": at.call(a, 0.6), "people": [
					{"pos": at.call(a, 0.52), "face": -n, "clip": "eat" if r.randf() < 0.6 else "rail_lean"}]})
		if kind in ["shop", "boutique", "clinic", "capsule"]:
			for part: Vector2 in parts:
				if part.y - part.x < 1.2:
					continue
				var a := r.randf_range(part.x + 0.45, part.y - 0.45)
				out["sill"].append({"at": at.call(a, 0.5), "people": [
					{"pos": at.call(a, 0.2), "face": n, "clip": "sit_idle", "seat": 0.42, "sit_back": 0.0}]})
				var a2 := r.randf_range(part.x + 0.3, part.y - 0.3)
				out["window"].append({"at": at.call(a2, 0.75), "people": [
					{"pos": at.call(a2, 0.72), "face": turn(-n, r.randf_range(-0.3, 0.3)), "clip": "idle_look"}]})
		if d1 > d0:
			var side := 1.0 if r.randf() < 0.5 else -1.0
			var a := (d1 + 0.45) if side > 0.0 else (d0 - 0.45)
			if a > b0 + 0.2 and a < b1 - 0.2:
				out["door"].append({"at": at.call(a, 0.55), "people": [
					{"pos": at.call(a, 0.5), "face": turn(n, side * r.randf_range(0.3, 0.9)), "clip": loiter_clip(r)}]})
		# Two people talking, along any stretch with room.
		for part: Vector2 in parts:
			if part.y - part.x < 1.8:
				continue
			var a := r.randf_range(part.x + 0.5, part.y - 1.3)
			var p1: Vector3 = at.call(a, 0.6)
			var p2: Vector3 = at.call(a + 0.85, 0.6)
			out["pair"].append({"at": (p1 + p2) / 2.0, "people": [
				{"pos": p1, "face": turn(t, -0.5), "clip": "idle_chill"},
				{"pos": p2, "face": turn(-t, 0.5), "clip": "phone" if r.randf() < 0.3 else "idle_look"}]})



## Inside the ward, clear of props, lamp posts, the ward's fixed usable things and other groups.
func _room_for(spot: Dictionary) -> bool:
	var c: Vector3 = spot["at"]
	if absf(c.x) > w.HALF - 1.0 or absf(c.z) > w.HALF - 1.0:
		return false
	for t: Vector3 in _taken:
		if _flat(t, c) < SPACING:
			return false
	var uses: Array = [w.street_door_pos, w.terminal_pos, w.stall_pos]
	for d in w.drop_points:
		uses.append(d.position)
	var skip: Array = spot.get("skip", [])
	for one: Dictionary in spot["people"]:
		var p: Vector3 = one["pos"]
		for u: Vector3 in uses:
			if _flat(u, p) < CLEAR_USE:
				return false
		for q: Vector3 in _props:
			if not skip.has(q) and _flat(q, p) < CLEAR_PROP:
				return false
		for q: Vector3 in _posts:
			if _flat(q, p) < CLEAR_POST:
				return false
	return true


func _place(one: Dictionary) -> void:
	var p: Dictionary = people.person(rng)
	var npc: Node3D = Npc.new()
	var face: Vector3 = one["face"]
	var pos: Vector3 = one["pos"]
	if one.has("seat"):   # sitting: the hips go over the seat, the feet out in front
		pos += face * (0.06 + float(one["sit_back"]))
	npc.position = pos
	npc.rotation.y = atan2(face.x, face.z)
	w.add_child(npc)
	npc.setup_pose(w, rng, p, one["clip"], _height(p["sex"]), float(one.get("seat", -1.0)) - PAVE_Y)
	if one["clip"] == "smoke":
		npc.light_up(_cig_materials())
	still.append([npc, one])
	npc.add_to_group("street_people")
	_block(pos, 0.4)


func _height(sex: String) -> float:
	return rng.randf_range(1.66, 1.84) if sex == "m" else rng.randf_range(1.55, 1.72)


static func turn(v: Vector3, angle: float) -> Vector3:
	return v.rotated(Vector3.UP, angle)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var x = a[i]
		a[i] = a[j]
		a[j] = x


# --- walkers ---------------------------------------------------------------------------------

## Corners of each block's pavement ring; ring sides link neighbouring corners, crossings link a corner to
## the facing corner of the next block over (over the zebra).
func _graph() -> void:
	var index := {}
	for i in w.GRID:
		for j in w.GRID:
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					index[Vector4i(i, j, sx, sz)] = nodes.size()
					nodes.append(Vector3(w.block_centre(i) + sx * R, PAVE_Y, w.block_centre(j) + sz * R))
					links.append([])
	for key: Vector4i in index:
		var a: int = index[key]
		var flip_x := Vector4i(key.x, key.y, -key.z, key.w)
		var flip_z := Vector4i(key.x, key.y, key.z, -key.w)
		links[a].append([index[flip_x], false])
		links[a].append([index[flip_z], false])
		var over_x := Vector4i(key.x + key.z, key.y, -key.z, key.w)
		var over_z := Vector4i(key.x, key.y + key.w, key.z, -key.w)
		if index.has(over_x):
			links[a].append([index[over_x], true])
		if index.has(over_z):
			links[a].append([index[over_z], true])


## The next node for a walker at `at` that came from `from`: turn along the ring, or now and then cross.
func next_node(at: int, from: int, r: RandomNumberGenerator) -> int:
	var ring: Array = []
	var over: Array = []
	for l: Array in links[at]:
		if l[0] == from:
			continue
		(over if l[1] else ring).append(l[0])
	if not over.is_empty() and (ring.is_empty() or r.randf() < CROSSING):
		return over[r.randi() % over.size()]
	if ring.is_empty():
		return from
	return ring[r.randi() % ring.size()]


## Whether a walker on the way from node a to b is on the pavement (true) or crossing the road.
func on_pavement(a: int, b: int) -> bool:
	for l: Array in links[a]:
		if l[0] == b:
			return not l[1]
	return true


## How far a walker going `dir` along its line through `base` should stand off it (positive = to its
## left), given what stands ahead, and the furthest it may go each way on that stretch.
func steer(base: Vector3, dir: Vector3, current: float, limit_left: float, limit_right: float) -> float:
	var left := Vector3(dir.z, 0.0, -dir.x)
	var want := 0.0
	var cell := Vector2i(floori(base.x / BUCKET), floori(base.z / BUCKET))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for o: Vector3 in _obstacles.get(cell + Vector2i(dx, dz), []):
				var rel := Vector3(o.x - base.x, 0.0, o.z - base.z)
				var ahead := rel.dot(dir)
				if ahead < -0.4 or ahead > 2.2:
					continue
				var side := rel.dot(left)
				var gap := o.y + 0.3   # its radius plus a walker's half width
				if absf(side - want) >= gap:
					continue
				# Pass on whichever side is allowed and nearer where the walker already is.
				var best := INF
				for c in [side + gap, side - gap]:
					if c <= limit_left and c >= -limit_right and absf(c - current) < absf(best - current):
						best = c
				if best != INF:
					want = best
	return clampf(want, -limit_right, limit_left)


## How far a walker on the way from node a to b, at `base` with `left` to its left, may step aside: (left, right).
## On the pavement 0.4 toward the wall and 0.55 toward the kerb (the line is 0.6 m off the wall); crossing 0.6 each way.
func side_room(a: int, b: int, base: Vector3, left: Vector3) -> Vector2:
	if not on_pavement(a, b):
		return Vector2(0.6, 0.6)
	var c := Vector3(w.block_centre(w.cell_at(base).x), 0.0, w.block_centre(w.cell_at(base).y))
	return Vector2(0.4, 0.55) if left.dot(c - base) > 0.0 else Vector2(0.55, 0.4)


## Pavement height on a block, road height (0) between them.
func ground_y(p: Vector3) -> float:
	var c: Vector2i = w.cell_at(p)
	if absf(p.x - w.block_centre(c.x)) <= w.BLOCK / 2.0 and absf(p.z - w.block_centre(c.y)) <= w.BLOCK / 2.0:
		return PAVE_Y
	return 0.0


func _block(p: Vector3, radius: float) -> void:
	var cell := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
	if not _obstacles.has(cell):
		_obstacles[cell] = []
	_obstacles[cell].append(Vector3(p.x, radius, p.z))


# --- after the world is complete -------------------------------------------------------------

## Takes away anyone standing on something usable (homes' street doors, cigarette machines and the like
## are only placed after the world is built).
func _tidy() -> void:
	await w.get_tree().process_frame
	await w.get_tree().process_frame
	await wait_for_garages(w)
	var lanes := garage_lanes(w)
	_round_portals(lanes)
	await wait_for_plates(w)
	var poles := pole_feet(w)
	for i in nodes.size():
		var c: Vector2i = w.cell_at(nodes[i])
		nodes[i] = off_poles(nodes[i], Vector3(w.block_centre(c.x), nodes[i].y, w.block_centre(c.y)), poles)
	for f: Vector3 in poles:
		_block(f, POLE_R)
	for a in nodes.size():
		for l: Array in links[a].duplicate():
			if l[1] and l[0] > a and not crossing_clear(w, nodes[a], nodes[l[0]]):
				_unlink(a, l[0])
	var uses: Array[Vector3] = []
	for b in w.find_children("*", "StaticBody3D", true, false):
		if b.has_meta("action") and absf(b.global_position.x) < w.HALF + 2.0 and absf(b.global_position.z) < w.HALF + 2.0:
			uses.append(b.global_position)
	for entry: Array in still.duplicate():
		var npc: Node3D = entry[0]
		if in_lane(lanes, npc.position) or near_pole(poles, npc.position):
			still.erase(entry)
			npc.queue_free()
			continue
		for u in uses:
			if _flat(u, npc.position) < CLEAR_USE * 0.8:
				still.erase(entry)
				npc.queue_free()
				break


## Splits every pavement link that runs past a garage portal into a way round it (`detour`); a walker already on such
## a link (they were placed before the garages went in) starts it again from its first node.
func _round_portals(lanes: Array) -> void:
	var split := {}
	for a in nodes.size():
		for l: Array in links[a].duplicate():
			var b: int = l[0]
			if l[1] or b < a:
				continue
			var pts := detour(lanes, nodes[a], nodes[b])
			if pts.is_empty():
				continue
			_unlink(a, b)
			var prev := a
			for p: Vector3 in pts:
				nodes.append(Vector3(p.x, PAVE_Y, p.z))
				links.append([])
				_link(prev, nodes.size() - 1)
				prev = nodes.size() - 1
			_link(prev, b)
			split[Vector2i(a, b)] = [a, nodes.size() - pts.size(), nodes.size() - 1]
	for npc in walkers:
		var at: int = npc.at
		var to: int = npc.to
		var key := Vector2i(mini(at, to), maxi(at, to))
		if split.has(key):
			var e: Array = split[key]
			npc.to = e[1] if at == e[0] else e[2]
			npc.base = nodes[at]
			npc.position = npc.base


func _link(a: int, b: int) -> void:
	links[a].append([b, false])
	links[b].append([a, false])


func _unlink(a: int, b: int) -> void:
	for pair in [[a, b], [b, a]]:
		for l: Array in links[pair[0]]:
			if l[0] == pair[1]:
				links[pair[0]].erase(l)
				break


## Garages (housing/garages.gd) go into the walls a couple of physics frames after the world; wait for them (at
## most GARAGE_WAIT frames: a run without housing goes on without).
const GARAGE_WAIT := 240
const LANE_DEPTH := 7.0     # a shutter's drive-in path: this far out past the portal's frame (garages.gd FRAME_D)
const PORTAL_CLEAR := 0.65  # walkers pass a garage portal this far out past its mouth (in the road where it pokes out)
const PORTAL_RAMP := 1.6    # and leave their line this far before it (and rejoin it this far after)
const LANE_SIDE := 0.8      # and this much wider than the door each side


static func wait_for_garages(world) -> void:
	for i in GARAGE_WAIT:
		var h = world.get_node_or_null("Housing")
		if h != null and h.get("garages") != null:
			return
		await world.get_tree().process_frame


## plates.gd's street name poles (2 Dec) are not solid, so the physics tests never see them, and one stands in a corner
## of every crossing, 0.8 m off the carriageway: right on the walkers' corners. Wait for them (at most PLATE_WAIT
## frames), then corners are pushed off them toward the block (`off_poles`), they go in the obstacles walkers step
## round, and nobody stays put within POLE_STAND of one.
const PLATE_WAIT := 600
const POLE_CLEAR := 0.55    # a walkers' corner this far from a pole at least (pole 0.06, a body 0.25, room to spare)
const POLE_R := 0.12        # the pole as an obstacle for `steer`
const POLE_STAND := 0.7     # nobody stays put closer


static func wait_for_plates(world) -> void:
	for i in PLATE_WAIT:
		var pl = world.get("plates")
		if pl == null or pl.get("done") != false:
			return
		await world.get_tree().process_frame


static func pole_feet(world) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var pl = world.get("plates")
	if pl == null or pl.get("poles") == null:
		return out
	for e: Array in pl.poles:
		out.append(e[0])
	return out


## p moved toward `inward` (the block's middle) until it is POLE_CLEAR from every pole at its level (at most 1 m).
static func off_poles(p: Vector3, inward: Vector3, poles: Array[Vector3]) -> Vector3:
	var dir := Vector3(inward.x - p.x, 0.0, inward.z - p.z)
	if dir.length() < 0.01:
		return p
	dir = dir.normalized()
	var q := p
	for step in 20:
		var hit := false
		for f in poles:
			if absf(f.y - q.y) < 2.0 and Vector2(f.x - q.x, f.z - q.z).length() < POLE_CLEAR:
				hit = true
				break
		if not hit:
			return q
		q += dir * 0.05
	return q


static func near_pole(poles: Array[Vector3], p: Vector3, r := POLE_STAND) -> bool:
	for f in poles:
		if absf(f.y - p.y) < 2.0 and Vector2(f.x - p.x, f.z - p.z).length() < r:
			return true
	return false


## Whether a crossing from a to b is free to walk: the road between the kerbs (`end_a` / `end_b` metres in from each
## end, default CROSS_END: the pavement, where lamp posts, poles, bollards and corner rails stand) sampled every half metre at knee, waist and head height. A parked vehicle across
## the zebra (the ward's LANCE at (-2, 21)) or a ramp coming down over it (the Crown west ramp at x = -33.5) blocks it.
const CROSS_END := 1.2


static func crossing_clear(world, a: Vector3, b: Vector3, end_a := CROSS_END, end_b := CROSS_END) -> bool:
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	if length <= end_a + end_b:
		return true
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	q.shape = ball
	if world.get("player") != null and world.player is CollisionObject3D:
		q.exclude = [world.player.get_rid()]
	var s := end_a
	while s <= length - end_b:
		var p := a.lerp(b, s / length)
		for h in [0.5, 1.0, 1.5]:
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, minf(a.y, b.y) + h, p.z))
			if not space.intersect_shape(q, 1).is_empty():
				return false
		s += 0.5
	return true


## Each roller-door garage's drive-in path: [foot, out normal, half width, depth, half length along the wall].
## Nobody stays put in one: from the wall face (the portal is recessed; its frame stands FRAME_D out) to LANE_DEPTH past
## the frame (the
## shutter's use point is its centre, so CLEAR_USE alone left room for someone at its edge, in the car's way).
static func garage_lanes(world) -> Array:
	var out: Array = []
	var h = world.get_node_or_null("Housing")
	if h == null or h.get("garages") == null:
		return out
	var G = load("res://scripts/housing/garages.gd")
	for g: Dictionary in h.garages.list:
		if g.get("kind", "") == "bay" and g.has("foot") and g.has("n"):
			var half := float(g.get("width", 3.0)) / 2.0
			# Since detail round 3 the portal is recessed into the building: only its frame stands FRAME_D (0.4 m) out.
			out.append([g["foot"], g["n"], half + LANE_SIDE, float(G.FRAME_D) + LANE_DEPTH, half + 0.4])
	return out


static func in_lane(lanes: Array, p: Vector3) -> bool:
	for l: Array in lanes:
		var rel: Vector3 = p - l[0]
		if absf(rel.y) > 3.0:
			continue
		var n: Vector3 = l[1]
		var o := rel.x * n.x + rel.z * n.z
		if o > -0.3 and o < float(l[3]) and absf(rel.x * -n.z + rel.z * n.x) < float(l[2]):
			return true
	return false


## A garage portal's frame stands FRAME_D (0.4 m) out from the wall (the portal itself is recessed into the building
## since detail round 3; it stood 2.6 m out, across the pavement). Walkers whose line passes that close go round it: the points a pavement stretch from `a` to `b` must pass through instead of its straight
## line (empty if no portal stands on it): off the line PORTAL_RAMP before the portal, out to PORTAL_CLEAR past its
## mouth, along, and back. A portal by a corner is gone round from the corner itself (a diagonal step out).
static func detour(lanes: Array, a: Vector3, b: Vector3) -> Array:
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := dir.length()
	if length < 0.5:
		return []
	dir /= length
	var best: Array = []
	var best_s := INF
	for l: Array in lanes:
		var n: Vector3 = l[1]
		if absf(dir.x * n.x + dir.z * n.z) > 0.3:
			continue   # a crossing or a stretch at right angles to the wall
		var rel: Vector3 = a - (l[0] as Vector3)
		if absf(rel.y) > 3.0:
			continue
		var o := rel.x * n.x + rel.z * n.z   # the line's distance out from the wall
		var out: float = float(l[3]) - LANE_DEPTH + PORTAL_CLEAR
		if o < -0.5 or o >= out:
			continue
		var c := -(rel.x * dir.x + rel.z * dir.z)   # the portal's middle along the stretch
		var half: float = float(l[4]) + 0.3
		if c + half < -0.3 or c - half > length + 0.3 or c >= best_s:
			continue
		var side := Vector3(n.x, 0.0, n.z) * (out - o)
		var pts: Array = []
		var s0 := c - half - PORTAL_RAMP
		if s0 > 0.3:
			pts.append(a + dir * s0)
		pts.append(a + dir * maxf(c - half, 0.0) + side)
		pts.append(a + dir * minf(c + half, length) + side)
		var s1 := c + half + PORTAL_RAMP
		if s1 < length - 0.3:
			pts.append(a + dir * s1)
		best = pts
		best_s = c
	return best


func _cig_materials() -> Dictionary:
	if _cig_mats.is_empty():
		var Tex = load("res://scripts/textures.gd")
		var paper: ShaderMaterial = w.mat(Tex.noise(RandomNumberGenerator.new(), Color(0.92, 0.9, 0.86), 0.02))
		var filter: ShaderMaterial = w.mat(Tex.noise(RandomNumberGenerator.new(), Color(0.78, 0.52, 0.28), 0.05))
		for m in [paper, filter]:
			m.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
			m.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
			m.set_meta("light_cap", w.SIGN_LIGHTS)
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		img.fill(Color(1.0, 0.42, 0.12, 0.0))   # alpha 0: self-lit, so the ember glows
		_cig_mats = {"paper": paper, "filter": filter, "ember": w.mat(ImageTexture.create_from_image(img))}
	return _cig_mats
