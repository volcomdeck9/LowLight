extends "res://scripts/city_crowd.gd"
## Kiln Stack's street people, in the Kiln Sump (the blocks under the Midline, plan.mid_block, less the helix blocks
## and the light wells; the night market's block too): city_crowd.gd's streaming, rings and crossings on Kiln's turned
## grid (48 m pitch, 2 m pavements), with Kiln's own spots: kiln_ground.gd's `people` record (the bays along each
## tenement face, the braziers in the corner yards, the stalls' fronts). The night market (block MARKET) fills up in
## market hours (BUSY, the game clock) with customers at the stalls and eating at the noodle bars and carts, and its
## lane joins the walkers' ring at both gates. Story sites (story/sites.gd) can offer spots of their own: a site's
## `crowd` array of {pos, face, clip, seat?}; and no one stands within CLEAR_CAST of a cast member's place. Round a brazier stand two or three people warming their
## hands; in front of shutters and dark doorways people hang about, smoke, look at their phones; at lit shops and
## menus they look in. Nobody comes out while the camera is up on the decks (KILN_UP). Own seed per block.

const Plan := preload("res://scripts/expansion/plan.gd")
const KILN_UP := 10.0         # camera this high: on (or over) the Midline, so the Sump stays empty
const WALK_LINE := 0.8        # walkers' line: this far out from the block's lot edge (the pavement is 2 m)
const WALK_HALF := 1.15

var kiln                      # kiln.gd
var _fronts := {}             # cell -> [front record]
var _braziers := {}           # cell -> [foot]
var _stalls := {}             # cell -> [stall record]
const MARKET := Vector2i(-1, 0)   # kiln_ground.gd MARKET: the night market's block
const BUSY := [18 * 60, 4 * 60]   # market hours (GAMEPLAY.md: Tally holds court 18-04): more people out
const LANE_HALF := 1.6


func setup(world) -> void:
	w = world
	name = "KilnCrowd"
	stay = Vector2i(1, 3)     # the Sump is crowded
	if w.outlands == null or not People.available() or OS.get_environment("LOWLIGHT_NPCS") == "off":
		return
	# Kiln's land district by its script (a duck-typed `ground` test caught the Downs once, which had a method of
	# that name); its ground builder must have made the `people` record.
	for d in w.outlands.districts:
		if d.get_script() == w.outlands.Kiln and d.get("ground") is Object and d.ground.get("people") != null:
			kiln = d
	if kiln == null:
		return
	people = People.new(w)
	for f: Array in kiln.ground.people["fronts"]:
		if not f[3]:
			continue
		var cell := _cell_of((f[0] as Vector3) - (f[1] as Vector3) * 1.5)
		if not _fronts.has(cell):
			_fronts[cell] = []
		_fronts[cell].append(f)
	for st: Array in kiln.ground.people.get("stalls", []):
		var cell := _cell_of((st[0] as Vector3) - (st[1] as Vector3) * 1.5)
		if not _stalls.has(cell):
			_stalls[cell] = []
		_stalls[cell].append(st)
	for b: Vector3 in kiln.ground.people["braziers"]:
		var cell := _cell_of(b)
		if not _braziers.has(cell):
			_braziers[cell] = []
		_braziers[cell].append(b)
	_wake.call_deferred()


## The night market fills up in its hours; the Sump keeps its own count.
func _want(cell: Vector2i, r: RandomNumberGenerator) -> int:
	if cell == MARKET:
		return r.randi_range(4, 7) if _busy() else r.randi_range(1, 2)
	return r.randi_range(stay.x, stay.y)


func _busy() -> bool:
	var m := fposmod(float(Game.minutes), 1440.0)
	return m >= BUSY[0] or m < BUSY[1]


func _wanted_here(p: Vector3) -> bool:
	return p.y < KILN_UP


func _is_block(cell: Vector2i) -> bool:
	return Plan.mid_block(cell.x, cell.y) and not (cell in Plan.HELIX_SUMP) and not (cell in Plan.KILN_WELLS)


func _cell_of(p: Vector3) -> Vector2i:
	var q := Plan.kiln_local(p)
	return Vector2i(floori(q.x / Plan.KILN_PITCH), floori(q.y / Plan.KILN_PITCH))


func _pitch() -> float:
	return Plan.KILN_PITCH


func _centre(cell: Vector2i) -> Vector3:
	return kiln.Wq(kiln.block_rect(cell).get_center(), 0.0)


## Braziers first (a group round each), then the bays, shuffled.
func _spot_lists(cell: Vector2i, r: RandomNumberGenerator) -> Array:
	var first: Array = []
	for b: Vector3 in _braziers.get(cell, []):
		var group := []
		var a0 := r.randf() * TAU
		for k in r.randi_range(2, 3):
			var a := a0 + TAU * float(k) / 3.0 + r.randf_range(-0.3, 0.3)
			var off := Vector3(cos(a), 0.0, sin(a)) * r.randf_range(0.85, 1.0)
			group.append({"pos": b + off, "face": -off.normalized(), "clip": ["idle_chill", "idle_look", "smoke"][r.randi() % 3]})
		first.append({"at": b, "people": group})
	var rest: Array = []
	# A story site's own spots in this block (a site script's `crowd`: [{pos, face, clip, seat?}]) come first.
	for sp: Dictionary in _site_spots(cell):
		first.append({"at": sp["pos"], "people": [sp]})
	# Customers at the market's stalls: looking, or eating at a noodle bar or cart.
	for st: Array in _stalls.get(cell, []):
		if st[2] == "heap":
			continue
		var clip := "eat" if st[2] in ["noodle", "cart"] and r.randf() < 0.6 else "idle_look"
		rest.append({"at": st[0], "people": [{"pos": st[0], "face": Crowd.turn(-(st[1] as Vector3), r.randf_range(-0.25, 0.25)), "clip": clip}]})
	for f: Array in _fronts.get(cell, []):
		var p: Vector3 = f[0]
		var face: Vector3 = f[1]
		match f[2]:
			"shop", "glow":
				rest.append({"at": p, "people": [{"pos": p + face * 0.15, "face": Crowd.turn(-face, r.randf_range(-0.3, 0.3)), "clip": "idle_look"}]})
			_:
				if r.randf() < 0.25:
					var along := Vector3(face.z, 0.0, -face.x)
					rest.append({"at": p, "people": [
						{"pos": p - along * 0.42, "face": Crowd.turn(along, -0.5), "clip": "idle_chill"},
						{"pos": p + along * 0.42, "face": Crowd.turn(-along, 0.5), "clip": "smoke"}]})
				else:
					rest.append({"at": p, "people": [{"pos": p, "face": Crowd.turn(face, r.randf_range(-0.8, 0.8)), "clip": Crowd.loiter_clip(r)}]})
	_shuffle(rest, r)
	return [first, rest]


## The ring along the middle of the block's pavement, on Kiln's grid.
func _ring(cell: Vector2i) -> Array:
	if _rings.has(cell):
		return _rings[cell]
	var R: Rect2 = kiln.block_rect(cell).grow(WALK_LINE)
	var y: float = kiln.Y_KERB
	var corners := [kiln.Wq(R.position, y), kiln.Wq(Vector2(R.end.x, R.position.y), y), kiln.Wq(R.end, y),
		kiln.Wq(Vector2(R.position.x, R.end.y), y)]
	var sides := [[WALK_HALF, kiln.va], [WALK_HALF, -kiln.ua], [WALK_HALF, -kiln.va], [WALK_HALF, kiln.ua]]
	var ring := _ring_from(cell, corners, sides)
	if cell == MARKET and ring.size() == 4:
		# The market lane (along u through the block's middle, gates at both ends): its two mouths on the ring's
		# west and east sides, joined through the lane.
		var vc := R.get_center().y
		var a := nodes.size()
		for x in [R.position.x, R.end.x]:
			nodes.append(kiln.Wq(Vector2(x, vc), y))
			links.append([])
		var b := a + 1
		for pair in [[a, ring[0]], [a, ring[3]], [b, ring[1]], [b, ring[2]]]:
			links[pair[0]].append([pair[1], false])
			links[pair[1]].append([pair[0], false])
			var wall: Vector3 = kiln.ua if pair[0] == a else -kiln.ua
			edge_room[Vector2i(mini(pair[0], pair[1]), maxi(pair[0], pair[1]))] = [WALK_HALF - 0.35, WALK_HALF - 0.25, wall]
		links[a].append([b, false])
		links[b].append([a, false])
		edge_room[Vector2i(a, b)] = [LANE_HALF, LANE_HALF, Vector3.ZERO]
		_sample(nodes[a], nodes[b], LANE_HALF)
	return ring


## Pavement height round the blocks, yard height inside one (the market lane), road height between them.
func ground_y(p: Vector3) -> float:
	var q := Plan.kiln_local(p)
	var R: Rect2 = kiln.block_rect(_cell_of(p))
	if R.grow(-0.2).has_point(q):
		return kiln.Y_YARD
	return kiln.Y_KERB if R.grow(2.0).has_point(q) else 0.0


## Spots a story site offers for the street crowd in this block (its `crowd` array), if any site is built there.
func _site_spots(cell: Vector2i) -> Array:
	var out: Array = []
	if w.get("story") == null:
		return out
	for id in w.story.sites:
		var c = w.story.sites[id].get("crowd")
		if c is Array:
			for sp: Dictionary in c:
				if _cell_of(sp["pos"]) == cell:
					out.append(sp)
	return out
