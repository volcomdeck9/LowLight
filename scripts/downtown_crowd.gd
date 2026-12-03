extends "res://scripts/city_crowd.gd"
## Downtown's street people along the avenues (downtown.gd, expansion piece 4): the downtown blocks an avenue squeezes
## (boulevards.gd `core_lots`). city_crowd.gd's streaming, rings and crossings as they are, on these blocks: each ring
## runs along the middle of the avenue's 4 m sidewalk and the 1.5 m pavements of the side streets (under the Crown's
## deck too: its columns are sampled like any other solid), and a walker crosses to the next downtown block over the
## zebra in a cross street's mouth (crowd.gd `crossing_clear` drops any crossing the solid median or a parked car is in).
## Spots: the avenues' stone benches and bus stops (downtown.gd records them in blvd.people, read by the parent), the
## towers' ground-floor bays (lobbies, shops), and people waiting by the deco lamp standards at the kerb (`_lamp_spots`:
## worked out from downtown.gd's rule for where a block side's lamp stands, read back, never drawn). Own seed per block
## (hash(cell) ^ SEED ^ DT_SALT); nothing here draws from any other RNG.

const DT_SALT := 0x2d7c11
const CROSS_CLEAR := 0.45   # a crossing's whole line keeps this clear of anything solid (knee and chest height)
const LAMP_STAND := 0.75     # metres in from the lamp's foot toward the buildings (the plinth is 0.62 wide)

var _lamps := {}             # cell -> [[pos, face]]
var crossings_cut := 0       # crossings the parent linked that `_link_out` took out again (LOWLIGHT_CROWD_LIST)


func setup(world) -> void:
	super.setup(world)
	name = "DowntownCrowd"
	stay = Vector2i(1, 3)    # the avenues are busier than the side streets
	if blvd == null or people == null:
		return
	_lamp_spots()


func _is_block(cell: Vector2i) -> bool:
	return blvd.core_lots.has(cell)


## Where each block side's lamp standard stands (downtown.gd `_sidewalk`: `c - 2 s` along, KERB + 0.6 out): a stand
## spot just inside it, facing the street. If the lamp was left out (a deck low overhead) the spot is still a sidewalk.
func _lamp_spots() -> void:
	var dt = blvd.downtown
	if dt == null:
		return
	for seg: Array in dt.segments:
		var cells: Array = seg[4]
		for n in cells.size():
			var c: float = float(seg[2]) + n * w.PITCH
			for s in [-1.0, 1.0]:
				var along: float = c - 2.0 * s
				var pos: Vector3 = blvd._p(seg, along, s * (blvd.KERB + 0.6 + LAMP_STAND), PAVE_Y)
				var face: Vector3 = (blvd._p(seg, along, -s) - blvd._p(seg, along, 0.0)).normalized()
				var cell: Vector2i = w.cell_at(pos)
				if not _is_block(cell):
					continue
				if not _lamps.has(cell):
					_lamps[cell] = []
				_lamps[cell].append([pos, face])


## Benches and the bus stop first (the parent's), then the lamp standers, then the bays.
func _spot_lists(cell: Vector2i, r: RandomNumberGenerator) -> Array:
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(cell) ^ SEED ^ DT_SALT
	var lists := super._spot_lists(cell, r)
	var first: Array = lists[0]
	for l: Array in _lamps.get(cell, []):
		var face: Vector3 = l[1]
		var clip: String = ["smoke", "phone", "idle_look", "idle_chill"][r2.randi() % 4]
		first.append({"at": l[0], "people": [{"pos": l[0], "face": Crowd.turn(face, r2.randf_range(-0.6, 0.6)), "clip": clip}]})
	return [first, lists[1]]


## The parent's crossings, then each new one tested along its whole length (crowd.gd `crossing_clear` skips the
## pavement at both ends, where the city's bollards stand beside the zebra): downtown the deck's columns step out onto
## the avenue's sidewalk at the corners (downtown.gd `column_spot`), and a walker cannot step round one on a crossing.
func _link_out(at: int) -> void:
	if _linked.has(at) or not _corner.has(at):
		return
	var before: Array = []
	for l: Array in links[at]:
		before.append(l[0])
	super._link_out(at)
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = CROSS_CLEAR
	q.shape = ball
	if w.player != null:
		q.exclude = [w.player.get_rid()]
	for l: Array in links[at].duplicate():
		if not l[1] or l[0] in before:
			continue
		var a: Vector3 = nodes[at]
		var b: Vector3 = nodes[l[0]]
		var n := maxi(1, int(a.distance_to(b) / 0.5))
		var clear := true
		for i in range(1, n):
			var p := a.lerp(b, float(i) / float(n))
			for y in [0.55, 1.2]:
				q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + y, p.z))
				if not space.intersect_shape(q, 1).is_empty():
					clear = false
					break
			if not clear:
				break
		if not clear:
			crossings_cut += 1
			if _list:
				print("DOWNTOWN CROWD crossing cut %s -> %s" % [a, b])
			links[at].erase(l)
			for m: Array in links[l[0]]:
				if m[0] == at:
					links[l[0]].erase(m)
					break
