extends "res://scripts/city_crowd.gd"
## Southshore's and the Downs' street people (expansion piece 3, round 2): city_crowd.gd's streaming round the camera
## (a 48 m square of the map is a "block": its people come out within ACTIVE and go past RELEASE, what a square gets
## is fixed by its hash), with these districts' own spots and walks.
## Spots are records the builders leave (southshore_props.gd `people`, downs_props.gd `people`; records only, no RNG
## there): "seat" (boardwalk and harbour benches, the Halfway House bench, the lookout's), "brazier" (the poor edge:
## two or three warming their hands), "front" (shop, arcade and hotel fronts: looking in at the lit ones, hanging
## about, smoking or on the phone at the dark ones, sometimes a pair), "stand" (pier heads, the fish market's tables,
## hotel canopies, beach huts, the roadhouse's pumps and sign), "rail" (leaning at the lookout's wall), "eat" (beside
## the Halfway House's counter). Each is tested against the physics world and kept clear of usable things, as in the
## city. Walkers do not go round blocks here: they walk chains (`_plan_chains`): the boardwalk end to end, the
## promenade's town-side pavement, the middle street's and the back road's north pavements (crossing each cross street
## at its mouth) and the harbour road's; at a chain's end they turn back.

const Plan := preload("res://scripts/expansion/plan.gd")
const SQUARE := 48.0
const EXTRA_WALK := 0.3      # chance of one more walker per chain node in a square (the parent gives one in half)
const PAVE_LINE := 2.0       # walkers' line on a street pavement: this far inside the kerb strip's outer edge
const PAVE_HALF := 1.0
const MOUTH := 14.0          # a cross street's mouth: the pavement stops this far either side of its centre line

var south                     # southshore.gd
var downs                     # downs.gd (may be missing)
var _recs := {}               # square -> [record]
var _chains := {}             # square -> [node]
var _edges: Array = []        # [a, b, half]: pavement links, sampled for obstacles the first time their square wakes
var _edge_done := {}


func setup(world) -> void:
	w = world
	name = "SouthCrowd"
	stay = Vector2i(1, 3)
	if w.outlands == null or not People.available() or OS.get_environment("LOWLIGHT_NPCS") == "off":
		return
	for d in w.outlands.districts:
		if d.get_script() == w.outlands.Southshore:
			south = d
		elif d.get_script() == w.outlands.Downs:
			downs = d
	if south == null or south.get("props") == null or south.props.get("people") == null:
		return
	people = People.new(w)
	for rec: Dictionary in south.props.people:
		_file(rec)
	if downs != null and downs.get("props") != null and downs.props.get("people") != null:
		for rec: Dictionary in downs.props.people:
			_file(rec)
	_plan_chains()
	_wake.call_deferred()


func _file(rec: Dictionary) -> void:
	var cell := _cell_of(rec["pos"])
	if not _recs.has(cell):
		_recs[cell] = []
	_recs[cell].append(rec)


# --- the hooks ---------------------------------------------------------------------------------------------------

func _is_block(cell: Vector2i) -> bool:
	return _recs.has(cell) or _chains.has(cell)


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE))


func _pitch() -> float:
	return SQUARE


func _centre(cell: Vector2i) -> Vector3:
	return Vector3((float(cell.x) + 0.5) * SQUARE, 0.0, (float(cell.y) + 0.5) * SQUARE)


## Fewer out on the Downs' squares (one place each), more along the seafront.
func _want(cell: Vector2i, r: RandomNumberGenerator) -> int:
	if _centre(cell).z > Plan.SS_BACK + SQUARE / 2.0:
		return r.randi_range(2, 4)
	return r.randi_range(stay.x, stay.y)


func _activate(cell: Vector2i) -> void:
	super._activate(cell)
	var r := RandomNumberGenerator.new()
	r.seed = hash(cell) ^ (SEED + 977)
	for n: int in _chains.get(cell, []):
		if r.randf() < EXTRA_WALK:
			_queue.append([cell, {"walk": n, "seed": r.randi()}])


func _spot_lists(cell: Vector2i, r: RandomNumberGenerator) -> Array:
	var first: Array = []
	var rest: Array = []
	for rec: Dictionary in _recs.get(cell, []):
		var p: Vector3 = rec["pos"]
		var face: Vector3 = rec.get("face", Vector3.FORWARD)
		match rec["kind"]:
			"seat":
				first.append({"at": p, "people": [{"pos": p, "face": face, "clip": "sit_idle", "seat": float(rec["seat"]), "sit_back": 0.0}]})
			"brazier":
				var group := []
				var a0 := r.randf() * TAU
				for k in r.randi_range(2, 3):
					var a := a0 + TAU * float(k) / 3.0 + r.randf_range(-0.3, 0.3)
					var off := Vector3(cos(a), 0.0, sin(a)) * r.randf_range(0.9, 1.05)
					group.append({"pos": p + off, "face": -off.normalized(), "clip": ["idle_chill", "idle_look", "smoke"][r.randi() % 3]})
				first.append({"at": p, "people": group})
			"rail":
				first.append({"at": p, "people": [{"pos": p, "face": face, "clip": "rail_lean" if r.randf() < 0.6 else "idle_look"}]})
			"eat":
				first.append({"at": p, "people": [{"pos": p, "face": face, "clip": "eat"}]})
			"stand":
				var clips: Array = rec.get("clips", ["idle_look", "phone", "smoke", "idle_chill"])
				rest.append({"at": p, "people": [{"pos": p, "face": Crowd.turn(face, r.randf_range(-0.4, 0.4)), "clip": clips[r.randi() % clips.size()]}]})
			_:
				if rec.get("lit", false):
					rest.append({"at": p, "people": [{"pos": p - face * 0.2, "face": Crowd.turn(-face, r.randf_range(-0.3, 0.3)), "clip": "idle_look"}]})
				elif r.randf() < 0.25:
					var along := Vector3(face.z, 0.0, -face.x)
					rest.append({"at": p, "people": [
						{"pos": p - along * 0.42, "face": Crowd.turn(along, -0.5), "clip": "idle_chill"},
						{"pos": p + along * 0.42, "face": Crowd.turn(-along, 0.5), "clip": "smoke"}]})
				else:
					rest.append({"at": p, "people": [{"pos": p, "face": Crowd.turn(face, r.randf_range(-0.8, 0.8)), "clip": Crowd.loiter_clip(r)}]})
	_shuffle(first, r)
	_shuffle(rest, r)
	return [first, rest]


# --- walkers' chains ---------------------------------------------------------------------------------------------

func _plan_chains() -> void:
	var ss = south
	var walk_z: float = ss.PROM - ss.KERB - ss.WALK / 2.0 + 0.3
	_chain(Vector3(ss.BEACH_X.x + 18.0, ss.Y_WALK, walk_z), Vector3(ss.BEACH_X.y - 60.0, ss.Y_WALK, walk_z), 1.9, Vector3(0, 0, -1), [])
	var off: float = ss.KERB - PAVE_LINE
	_chain(Vector3(ss.WEST_X + 22.0, ss.Y_KERB, ss.PROM + off), Vector3(ss.EAST_X - 22.0, ss.Y_KERB, ss.PROM + off), PAVE_HALF, Vector3(0, 0, 1), ss.CROSS_X)
	var mid_x: Array = []
	for x: float in ss.CROSS_X:
		if x < 590.0:
			mid_x.append(x)
	_chain(Vector3(ss.WEST_X + 22.0, ss.Y_KERB, ss.MIDDLE - off), Vector3(578.0, ss.Y_KERB, ss.MIDDLE - off), PAVE_HALF, Vector3(0, 0, -1), mid_x)
	_chain(Vector3(ss.WEST_X + 22.0, ss.Y_KERB, ss.BACK_ROAD - off), Vector3(ss.EAST_X - 22.0, ss.Y_KERB, ss.BACK_ROAD - off), PAVE_HALF, Vector3(0, 0, -1), ss.CROSS_X)
	_chain(Vector3(ss.EAST_X - off, ss.Y_KERB, ss.PROM + 24.0), Vector3(ss.EAST_X - off, ss.Y_KERB, ss.BACK_ROAD - 24.0), PAVE_HALF, Vector3(-1, 0, 0), [])


## A straight chain from a to b along x or z: a node at least every SQUARE, and where a cross street (x in `cross`)
## cuts it a node either side of its mouth with a crossing between (walked at road height).
func _chain(a: Vector3, b: Vector3, half: float, wall: Vector3, cross: Array) -> void:
	var stops: Array = [[a, false]]                # [point, the link to it is a crossing]
	for x: float in cross:
		if x - MOUTH > a.x + 4.0 and x + MOUTH < b.x - 4.0:
			stops.append([Vector3(x - MOUTH, a.y, a.z), false])
			stops.append([Vector3(x + MOUTH, a.y, a.z), true])
	stops.append([b, false])
	var prev := -1
	for i in stops.size():
		var p: Vector3 = stops[i][0]
		if prev >= 0 and not stops[i][1]:
			var from := nodes[prev]
			var n := ceili(from.distance_to(p) / SQUARE)
			for k in range(1, n):
				prev = _link(prev, from.lerp(p, float(k) / float(n)), false, half, wall)
		prev = _link(prev, p, stops[i][1], half, wall)


func _link(prev: int, p: Vector3, crossing: bool, half: float, wall: Vector3) -> int:
	var at := nodes.size()
	nodes.append(p)
	links.append([])
	var cell := _cell_of(p)
	if not _chains.has(cell):
		_chains[cell] = []
	_chains[cell].append(at)
	if prev >= 0:
		links[prev].append([at, crossing])
		links[at].append([prev, crossing])
		if not crossing:
			edge_room[Vector2i(prev, at)] = [maxf(half - 0.35, 0.0), maxf(half - 0.35, 0.0), wall]
			_edges.append([prev, at, half])
	return at


## A square's chain nodes; the pavement links that touch them are sampled for solid things now (lamp posts, benches).
func _ring(cell: Vector2i) -> Array:
	var ring: Array = _chains.get(cell, [])
	for e: Array in _edges:
		var key := Vector2i(e[0], e[1])
		if _edge_done.has(key):
			continue
		if _cell_of(nodes[e[0]]) == cell or _cell_of(nodes[e[1]]) == cell:
			_edge_done[key] = true
			_sample(nodes[e[0]], nodes[e[1]], float(e[2]))
	return ring


## The Downs' ground, the boardwalk, a pavement, a lot, or the road.
func ground_y(p: Vector3) -> float:
	if p.z > Plan.SS_BACK:
		return downs.ground_y(p.x, p.z) if downs != null else 0.0
	var q := Vector2(p.x, p.z)
	if south.beach(q) and p.z > south.PROM - south.KERB - south.WALK - 0.05:
		if p.z < south.PROM - south.KERB + 0.05:
			return south.Y_WALK
	var f: float = south.field(q)
	if f < south.CARRIAGE:
		return 0.0
	return south.Y_KERB if f < south.KERB else south.Y_LOT


## Along a chain: on to the next node that is not where it came from (crossing a cross street at its mouth);
## at a chain's end, back the way it came.
func next_node(at: int, from: int, r: RandomNumberGenerator) -> int:
	var opts: Array = []
	for l: Array in links[at]:
		if l[0] != from:
			opts.append(l[0])
	if opts.is_empty():
		return from
	return opts[r.randi() % opts.size()]
