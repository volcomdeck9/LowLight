extends RefCounted
## Deck fronts (1 Dec 2026): ground floors on the Crown's upper level. Where a downtown tower's wall meets a raised
## street or plaza at y = 12 (upper.gd DECK), groundfloor.gd lays its bays along that stretch of wall at deck level,
## exactly as it does at the street: shopfronts, lobbies, noodle bars, shutters, fascias, awnings. The tower parts come
## from island.towers (tiers and slabs reaching past the deck); the stretch is where points 0.7 m out from the wall are
## on the deck (upper.gd `on_deck`) and outside every other tower part. groundfloor.gd's tests (signs hung low on the
## wall, props standing in front) are fed the deck-level ones, moved down to its street-level frame, and its bay
## record is put back as it was afterwards (homes' doors and the crowds use street-level bays only).
## No random numbers: groundfloor.gd chooses by hashes. Nothing solid. `LOWLIGHT_DECKFRONTS=off` leaves it out;
## `LOWLIGHT_DECKFRONTS_STATS=1` prints counts.

const STEP := 0.5          # sampling along a wall
const OUT := 0.7           # how far out from the wall the deck is looked for
const MIN_RUN := 2.4       # shorter stretches are left plain

var isl
var stats := {"faces": 0, "runs": 0, "lights": 0}


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_DECKFRONTS") != "off"


func build(island) -> void:
	if not enabled():
		return
	isl = island
	var gf = island.gf
	var up = island.upper
	var deck: float = up.DECK
	# What stands at deck level, moved down by the deck's height into groundfloor.gd's street frame.
	var obstacles := {}
	for id in isl.chunks:
		for node in (isl.chunks[id]["body"] as Node).get_children():
			var cs := node as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D):
				continue
			var size: Vector3 = (cs.shape as BoxShape3D).size
			var bottom := cs.position.y - size.y / 2.0
			if bottom < deck - 0.5 or bottom > deck + 4.0 or size.y > 13.0 or (size.x > 9.0 and size.z > 9.0):
				continue
			var box := AABB(cs.position - size / 2.0 - Vector3(0, deck, 0), size)
			var cell: Vector2i = isl.w.cell_at(cs.position)
			if not obstacles.has(cell):
				obstacles[cell] = []
			obstacles[cell].append(box)
	var avoids: Array = []
	for a: AABB in gf.avoids:
		if a.end.y > deck and a.position.y < deck + 5.0:
			avoids.append(AABB(a.position - Vector3(0, deck, 0), a.size))
	var keep := [gf.avoids, gf._obstacles, gf.bays.size()]
	gf.avoids = avoids
	gf._obstacles = obstacles
	var bodies: Array = []
	for part: Dictionary in isl.towers:
		if part["kind"] == "tier" or part["kind"] == "slab" or part["kind"] == "spire":
			bodies.append(part["box"])
	for part: Dictionary in isl.towers:
		if part["kind"] != "tier" and part["kind"] != "slab":
			continue
		var b: AABB = part["box"]
		if b.position.y > deck - 1.0 or b.end.y < deck + 5.0:
			continue
		_walls(gf, up, b, bodies, deck)
	gf.avoids = keep[0]
	gf._obstacles = keep[1]
	gf.bays.resize(keep[2])
	if OS.get_environment("LOWLIGHT_DECKFRONTS_STATS") != "":
		print("DECK FRONTS: ", stats)


func _walls(gf, up, b: AABB, bodies: Array, deck: float) -> void:
	var c := b.get_center()
	for side in 4:
		var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var t := Vector3.UP.cross(n)
		var half_n: float = absf(b.size.dot(n)) / 2.0
		var width: float = absf(b.size.dot(t))
		var plane := Vector3(c.x, deck, c.z) + n * half_n
		# Runs of the wall with deck in front of them.
		var runs: Array = []
		var start := NAN
		var a := -width / 2.0 + 0.3
		while a <= width / 2.0 - 0.3 + 0.001:
			var p := plane + n * OUT + t * a + Vector3(0, 0.1, 0)
			var open: bool = up.on_deck(p) and not _inside(p, bodies)
			if open and is_nan(start):
				start = a
			elif not open and not is_nan(start):
				runs.append(Vector2(start, a - STEP))
				start = NAN
			a += STEP
		if not is_nan(start):
			runs.append(Vector2(start, a - STEP))
		var k := 0
		for r: Vector2 in runs:
			if r.y - r.x < MIN_RUN:
				continue
			var mid := (r.x + r.y) / 2.0
			var origin := plane + t * mid
			gf._sink = isl._batch.bind(origin + n * 0.5)
			gf._sts.clear()
			var key := Vector3(roundf(c.x * 4.0), side + 20, roundf(c.z * 4.0) + float(k))
			var lit: Color = gf._face(origin, n, t, r.y - r.x + 0.6, "core", key, 1.1, [], 0.3, "deck")
			k += 1
			stats["runs"] += 1
			if lit != Color.BLACK and gf._h(key, 99) % gf.LIGHT_EVERY == 0:
				isl._light(origin + n * 1.3 + Vector3(0, 2.3, 0), lit, 0.45)
				stats["lights"] += 1
		if k > 0:
			stats["faces"] += 1


func _inside(p: Vector3, bodies: Array) -> bool:
	for b: AABB in bodies:
		if b.grow(0.05).has_point(p):
			return true
	return false
