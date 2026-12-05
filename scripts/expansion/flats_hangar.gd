extends RefCounted
## The HARROW's hangar on the Saltflats (4 Dec 2026; the user: "put it in a large hangar on the salt flats"): a big
## arched hangar on the open yard east of the Flats Straight, its doors slid open toward the Straight (west), with a
## painted apron, a lead-in line and a landing ring inside where the gunship waits (world.gd `_park_harrow`).
## Built by saltflats.gd `build`, after the props and before `_commit`, into the district's own batches, collision
## and light pool through flats_props.gd's static helpers. It draws no random numbers and the yard it stands on was
## empty, so nothing else moves (layout dump). Returns the district's `hangar` record: "spot" (where the craft stands,
## on the ring), "yaw" (nose out of the door), "warp" (on foot beside it), "centre", "door" (the opening's middle),
## "floor" (Rect2 in x, z: world.gd `indoors` stops the rain in there).
##
## Frame: the door faces -x. Floor plan, world metres: back wall at x = BACK, door at x = BACK - DEPTH, width 2 * HALF
## along z round CENTRE_Z; walls WALL_H tall, the arched roof rising to TOP; the door opening 2 * OPEN_HALF wide and
## OPEN_H tall; the apron runs from the kerb to the door.

const Props := preload("res://scripts/expansion/flats_props.gd")

const BACK := 790.0
const DEPTH := 26.0
const CENTRE_Z := 40.0
const HALF := 15.0
const WALL_H := 7.5
const TOP := 12.5
const OPEN_HALF := 12.5
const OPEN_H := 9.5
const RING := 13.0              # the landing ring's centre, metres in from the door
const APRON_X := 734.0          # the apron's west edge (the Straight's kerb strip ends at x 730)
const FLOOR_Y := 0.08
const ARCH := 12                # roof facets across the span
const RIB_EVERY := 4.0
const WHITE := Color(1.0, 0.94, 0.84)

const FAR := 0
const MID := 1
const NEAR := 2


static func build(d) -> Dictionary:
	var front := BACK - DEPTH
	var c := Vector3((BACK + front) * 0.5, 0.0, CENTRE_Z)
	_floor(d, front)
	_shell(d, front)
	_doors(d, front)
	_inside(d, front)
	var spot := Vector3(front + RING, FLOOR_Y + 0.05, CENTRE_Z)
	return {"spot": spot, "yaw": -PI / 2.0, "warp": spot + Vector3(-3.0, 0.1, 6.5), "centre": c,
		"door": Vector3(front, 0.0, CENTRE_Z), "floor": Rect2(front + 0.5, CENTRE_Z - HALF, DEPTH - 0.5, HALF * 2.0)}


## The arch's profile across the span: ARCH + 1 points (z offset from CENTRE_Z, height), wall top to wall top.
static func _arch() -> Array:
	var out := []
	for k in ARCH + 1:
		var t := float(k) / float(ARCH)
		var a := lerpf(PI, 0.0, t)
		out.append(Vector2(cos(a) * HALF, WALL_H + sin(a) * (TOP - WALL_H)))
	return out


## The arch with points added where it crosses z offsets of +-at (so a gable can be split at the door's edges).
static func _split_arch(arch: Array, at: float) -> Array:
	var out := [arch[0]]
	for k in arch.size() - 1:
		var a: Vector2 = arch[k]
		var b: Vector2 = arch[k + 1]
		for edge in [-at, at]:
			if (a.x - edge) * (b.x - edge) < 0.0:
				var t: float = (edge - a.x) / (b.x - a.x)
				out.append(a.lerp(b, t))
		out.append(b)
	return out


# --- floor and apron ---------------------------------------------------------------------------

static func _floor(d, front: float) -> void:
	# One slab from the apron's edge to the back wall, a hair over the yard (y 0.04), solid underfoot.
	var x0 := APRON_X
	var len := BACK - x0
	Props.box(d, "concrete", Vector3(x0 + len * 0.5, FLOOR_Y * 0.5, CENTRE_Z), Vector3(len, FLOOR_Y, HALF * 2.0 + 14.0), 0.0, FAR, true, 4.0)
	var y := FLOOR_Y + 0.006
	# Lead-in line from the apron's edge to the ring, broken every 3 m; edge lines down both sides of the apron.
	var x := x0 + 1.0
	while x < front + RING - 6.0:
		Props.box(d, "fl_amber", Vector3(x + 1.0, y, CENTRE_Z), Vector3(2.0, 0.01, 0.3), 0.0, MID, false, 0.0)
		x += 3.0
	for s in [-1.0, 1.0]:
		Props.box(d, "fl_paint_white", Vector3((x0 + front) * 0.5, y, CENTRE_Z + s * (OPEN_HALF + 1.0)), Vector3(front - x0, 0.01, 0.2), 0.0, MID, false, 0.0)
	# Hazard band across the threshold, under the door track.
	Props.box(d, "hazard", Vector3(front - 0.5, y, CENTRE_Z), Vector3(0.8, 0.012, OPEN_HALF * 2.0), 0.0, MID, false, 0.0)
	# The landing ring where the gunship stands: 24 short segments of a 5.2 m circle, a cross in it.
	var ring := Vector3(front + RING, y, CENTRE_Z)
	for k in 24:
		var a0 := TAU * float(k) / 24.0
		var a1 := TAU * float(k + 1) / 24.0
		var p0 := ring + Vector3(cos(a0), 0.0, sin(a0)) * 5.2
		var p1 := ring + Vector3(cos(a1), 0.0, sin(a1)) * 5.2
		var mid := (p0 + p1) * 0.5
		Props.box(d, "fl_amber", mid, Vector3(p0.distance_to(p1) + 0.05, 0.01, 0.28), -atan2(p1.z - p0.z, p1.x - p0.x), MID, false, 0.0)
	Props.box(d, "fl_paint_white", ring, Vector3(3.0, 0.01, 0.24), 0.0, MID, false, 0.0)
	Props.box(d, "fl_paint_white", ring, Vector3(0.24, 0.01, 3.0), 0.0, MID, false, 0.0)
	# Inset lamps along the apron's edge lines, every 6 m (dim, cool).
	x = x0 + 2.0
	while x < front:
		for s in [-1.0, 1.0]:
			Props.box(d, "lamp_cool", Vector3(x, FLOOR_Y + 0.02, CENTRE_Z + s * (OPEN_HALF + 1.0)), Vector3(0.3, 0.04, 0.3), 0.0, NEAR, false, 0.0)
		x += 6.0


# --- walls, roof, gables -------------------------------------------------------------------------

static func _shell(d, front: float) -> void:
	var arch := _arch()
	var depth := BACK - front
	var cx := (BACK + front) * 0.5
	# Side walls: corrugated, solid, a concrete plinth along their foot.
	for s in [-1.0, 1.0]:
		var z: float = CENTRE_Z + s * HALF
		Props.box(d, "fl_corrugated", Vector3(cx, WALL_H * 0.5, z), Vector3(depth, WALL_H, 0.3), 0.0, FAR, true, 4.0)
		Props.box(d, "concrete", Vector3(cx, 0.4, z + s * 0.05), Vector3(depth + 0.4, 0.8, 0.5), 0.0, MID, false, 2.0)
		# Buttress posts every RIB_EVERY metres outside the wall.
		var x := front
		while x <= BACK + 0.01:
			Props.box(d, "fl_steel", Vector3(x, WALL_H * 0.5, z + s * 0.35), Vector3(0.4, WALL_H, 0.4), 0.0, MID, false, 2.0)
			x += RIB_EVERY
	# The roof: one corrugated strip per facet, front to back, drawn both sides; a solid slab under each.
	for k in ARCH:
		var a: Vector2 = arch[k]
		var b: Vector2 = arch[k + 1]
		var pa := Vector3(front - 0.6, a.y, CENTRE_Z + a.x)
		var pb := Vector3(front - 0.6, b.y, CENTRE_Z + b.x)
		var qa := Vector3(BACK + 0.3, a.y, CENTRE_Z + a.x)
		var qb := Vector3(BACK + 0.3, b.y, CENTRE_Z + b.x)
		Props.sheet(d, "fl_corrugated", pa, qa, qb, pb, FAR, true, 4.0)
		var along := (pb - pa)
		var zaxis := along.normalized()
		var yaxis := zaxis.cross(Vector3.RIGHT).normalized()
		if yaxis.y < 0.0:   # keep the basis right-handed: flip the facet's direction with its normal
			yaxis = -yaxis
			zaxis = -zaxis
		d.solid((pa + qb) * 0.5 + yaxis * 0.15, Basis(Vector3.RIGHT, yaxis, zaxis), Vector3(qa.x - pa.x, 0.3, along.length() + 0.1))
	# Ribs under the roof every RIB_EVERY metres, and a ridge beam.
	var rx := front + 3.0
	while rx < BACK:
		for k in ARCH:
			var a: Vector2 = arch[k]
			var b: Vector2 = arch[k + 1]
			Props.beam(d, "fl_steel", Vector3(rx, a.y - 0.25, CENTRE_Z + a.x * 0.985), Vector3(rx, b.y - 0.25, CENTRE_Z + b.x * 0.985), 0.32, MID)
		Props.beam(d, "fl_steel", Vector3(rx, WALL_H - 0.4, CENTRE_Z - HALF + 0.4), Vector3(rx, WALL_H - 0.4, CENTRE_Z + HALF - 0.4), 0.18, NEAR)   # tie
		rx += RIB_EVERY
	Props.beam(d, "fl_steel", Vector3(front, TOP - 0.3, CENTRE_Z), Vector3(BACK, TOP - 0.3, CENTRE_Z), 0.4, MID)
	# Back gable: the wall up to WALL_H, then the arch filled as a fan from a point at WALL_H in the middle.
	Props.box(d, "fl_corrugated", Vector3(BACK, WALL_H * 0.5, CENTRE_Z), Vector3(0.3, WALL_H, HALF * 2.0), 0.0, FAR, true, 4.0)
	var hub := Vector3(BACK, WALL_H, CENTRE_Z)
	for k in ARCH:
		var a: Vector2 = arch[k]
		var b: Vector2 = arch[k + 1]
		Props.sheet(d, "fl_corrugated", hub, Vector3(BACK, a.y, CENTRE_Z + a.x), Vector3(BACK, b.y, CENTRE_Z + b.x), hub, FAR, true, 4.0)
	d.solid(Vector3(BACK, (WALL_H + TOP) * 0.5, CENTRE_Z), Basis.IDENTITY, Vector3(0.3, TOP - WALL_H, HALF * 1.4))
	# Front gable: the header over the opening (OPEN_H up to the arch), and the wall's ends either side of it.
	for s in [-1.0, 1.0]:
		var wz: float = CENTRE_Z + s * (OPEN_HALF + (HALF - OPEN_HALF) * 0.5)
		Props.box(d, "fl_corrugated", Vector3(front, WALL_H * 0.5, wz), Vector3(0.3, WALL_H, HALF - OPEN_HALF), 0.0, FAR, true, 4.0)
		Props.box(d, "fl_steel", Vector3(front - 0.1, OPEN_H * 0.5, CENTRE_Z + s * (OPEN_HALF + 0.2)), Vector3(0.5, OPEN_H, 0.4), 0.0, MID, true, 2.0)   # door jambs
	# Over the wall's ends the gable fills from the wall top to the arch; over the opening, from the lintel up.
	var cut := _split_arch(arch, OPEN_HALF)
	for k in cut.size() - 1:
		var a: Vector2 = cut[k]
		var b: Vector2 = cut[k + 1]
		var base := WALL_H if absf((a.x + b.x) * 0.5) > OPEN_HALF else OPEN_H
		if a.y <= base + 0.01 and b.y <= base + 0.01:
			continue
		Props.sheet(d, "fl_corrugated", Vector3(front, base, CENTRE_Z + a.x), Vector3(front, maxf(a.y, base), CENTRE_Z + a.x),
			Vector3(front, maxf(b.y, base), CENTRE_Z + b.x), Vector3(front, base, CENTRE_Z + b.x), FAR, true, 4.0)
	d.solid(Vector3(front, (OPEN_H + TOP) * 0.5, CENTRE_Z), Basis.IDENTITY, Vector3(0.3, TOP - OPEN_H, HALF * 1.6))
	# Lintel over the door with a lit strip, and the hangar number as lit blocks over it (original: "07" in bars).
	Props.box(d, "fl_steel", Vector3(front - 0.25, OPEN_H + 0.3, CENTRE_Z), Vector3(0.5, 0.6, OPEN_HALF * 2.0 + 1.0), 0.0, MID, false, 2.0)
	Props.box(d, "lamp_cool", Vector3(front - 0.52, OPEN_H + 0.1, CENTRE_Z), Vector3(0.04, 0.12, OPEN_HALF * 2.0 - 2.0), 0.0, MID, false, 0.0)
	_number(d, Vector3(front - 0.2, OPEN_H + 1.7, CENTRE_Z))


## "07" in lit bars on the front gable (a seven-segment hand, no font).
static func _number(d, at: Vector3) -> void:
	var segs := {"0": [0, 1, 2, 4, 5, 6], "7": [0, 2, 5]}
	var digit := 1.1
	var x := [at.z - 1.0, at.z + 1.0]   # z on the face, read from outside (looking east, +z is on the right)
	var chars := ["0", "7"]
	for i in 2:
		var z0: float = x[i]
		for sgi in segs[chars[i]]:
			var cz := z0
			var cy := at.y
			var sz := Vector3(0.12, 0.18, digit * 0.8)
			match sgi:
				0: cy = at.y + digit
				3: cy = at.y
				6: cy = at.y - digit
				1, 2, 4, 5:
					sz = Vector3(0.12, digit * 0.8, 0.18)
					cz = z0 + (-digit * 0.5 if sgi in [1, 4] else digit * 0.5)
					cy = at.y + (digit * 0.5 if sgi in [1, 2] else -digit * 0.5)
			Props.box(d, "fl_sodium", Vector3(at.x - 0.08, cy, cz), sz, 0.0, MID, false, 0.0)
	d.light_at(Vector3(at.x - 2.0, at.y, at.z), Color(1.0, 0.7, 0.3), 0.4)


# --- doors ---------------------------------------------------------------------------------------

## Four sliding leaves, slid clear of the opening, two each side on a track that runs out past the walls.
static func _doors(d, front: float) -> void:
	var leaf := OPEN_HALF * 0.5 + 0.3
	var track_end := OPEN_HALF + leaf * 2.0 - 0.6
	Props.box(d, "fl_steel", Vector3(front - 1.2, OPEN_H + 0.45, CENTRE_Z), Vector3(0.3, 0.3, track_end * 2.0), 0.0, MID, false, 2.0)
	for s: float in [-1.0, 1.0]:
		Props.box(d, "fl_steel", Vector3(front - 1.2, (OPEN_H + 0.6) * 0.5, CENTRE_Z + s * track_end), Vector3(0.4, OPEN_H + 0.6, 0.4), 0.0, MID, true, 2.0)
		for k in 2:
			var x := front - 0.6 - 0.45 * float(k)
			var z0: float = CENTRE_Z + s * (OPEN_HALF + 0.2 + leaf * (float(k) + 0.5) - 0.3 * float(k))
			Props.box(d, "fl_shutter", Vector3(x, OPEN_H * 0.5 + 0.05, z0), Vector3(0.18, OPEN_H - 0.1, leaf), 0.0, FAR, true, 0.0)
			Props.box(d, "fl_paint_white", Vector3(x - 0.1, 1.1, z0), Vector3(0.02, 0.3, leaf - 0.4), 0.0, NEAR, false, 0.0)


# --- inside --------------------------------------------------------------------------------------

static func _inside(d, front: float) -> void:
	var cz := CENTRE_Z
	# Floodlights hung under the ribs over the ring and down the hall; their light goes into the district's pool.
	for p in [Vector3(front + 5.0, 0, cz), Vector3(front + RING, 0, cz - 6.0), Vector3(front + RING, 0, cz + 6.0), Vector3(front + 21.0, 0, cz)]:
		var y := 9.0
		Props.beam(d, "fl_steel", Vector3(p.x, y + 0.5, p.z), Vector3(p.x, TOP - 0.6 - absf(p.z - cz) * 0.06, p.z), 0.06, NEAR)
		Props.box(d, "fl_steel", Vector3(p.x, y + 0.2, p.z), Vector3(1.4, 0.3, 1.4), 0.0, MID, false, 2.0)
		Props.box(d, "lamp", Vector3(p.x, y + 0.02, p.z), Vector3(1.2, 0.04, 1.2), 0.0, MID, false, 0.0)
		d.light_at(Vector3(p.x, y - 1.0, p.z), WHITE, 1.4)
	# Back wall: a mezzanine office in the north-east corner (glazed, lit), stairs up to it.
	var ox := BACK - 4.0
	var oz := cz + HALF - 6.0
	Props.box(d, "concrete", Vector3(ox, 2.8, oz), Vector3(7.6, 0.4, 11.6), 0.0, MID, true, 2.0)                         # office floor slab
	for s in [-1.0, 1.0]:
		Props.box(d, "fl_steel", Vector3(ox - 3.6, 1.3, oz + s * 5.6), Vector3(0.3, 2.6, 0.3), 0.0, MID, true, 2.0)       # columns
	Props.box(d, "fl_corrugated", Vector3(ox + 0.4, 4.6, oz - 5.6), Vector3(6.8, 3.2, 0.2), 0.0, MID, true, 2.0)         # office end wall
	Props.box(d, "fl_steel", Vector3(ox - 3.7, 3.4, oz), Vector3(0.12, 0.8, 11.4), 0.0, MID, false, 2.0)                  # sill under the glass
	Props.box(d, "lamp_cool", Vector3(ox - 3.72, 4.95, oz), Vector3(0.05, 2.1, 10.6), 0.0, MID, false, 0.0)               # lit glazing
	Props.box(d, "fl_steel", Vector3(ox - 3.7, 6.15, oz), Vector3(0.3, 0.3, 11.6), 0.0, MID, false, 2.0)                   # head
	Props.box(d, "concrete", Vector3(ox, 6.3, oz), Vector3(7.6, 0.3, 11.6), 0.0, MID, true, 2.0)                        # office roof
	d.light_at(Vector3(ox - 5.0, 4.6, oz), Color(0.8, 0.9, 1.0), 0.5)
	for k in 8:   # stairs along the office's south end, up from the floor toward the back wall
		var t := float(k)
		Props.box(d, "fl_steel", Vector3(ox - 3.4 + t * 0.42, 0.2 + t * 0.35, oz - 7.0), Vector3(0.42, 0.12, 1.2), 0.0, NEAR, true, 2.0)
	Props.beam(d, "fl_paint_white", Vector3(ox - 3.6, 1.1, oz - 7.65), Vector3(ox, 3.9, oz - 7.65), 0.06, NEAR)
	# The south wall: a workshop run, benches, tool boards, cabinets, a compressor.
	var wz := cz - HALF + 0.9
	var x := front + 8.0
	while x < BACK - 4.0:
		Props.box(d, "fl_steel", Vector3(x, 0.5, wz), Vector3(3.6, 1.0, 1.0), 0.0, NEAR, true, 2.0)                        # bench
		Props.box(d, "metal", Vector3(x, 1.03, wz), Vector3(3.7, 0.06, 1.1), 0.0, NEAR, false, 2.0)                        # its top
		Props.box(d, "rust", Vector3(x, 2.4, wz - 0.42), Vector3(3.2, 1.6, 0.06), 0.0, NEAR, false, 0.0)                   # tool board
		Props.box(d, "lamp_cool", Vector3(x, 3.4, wz - 0.3), Vector3(2.8, 0.06, 0.12), 0.0, NEAR, false, 0.0)              # bench light
		Props.box(d, "fl_paint_red", Vector3(x + 2.4, 0.9, wz - 0.1), Vector3(0.9, 1.8, 0.7), 0.0, NEAR, true, 0.0)        # tool cabinet
		x += 6.0
	Props.cyl(d, "fl_paint_white", Vector3(front + 4.0, 0.0, wz + 0.4), 0.55, 1.6, 12, NEAR, 0.0, 1.6, "metal")          # compressor
	# The north wall: crates and parts racks, a fuel bowser by the door.
	var nz := cz + HALF - 1.2
	x = front + 5.0
	while x < BACK - 10.0:
		for lvl in 3:
			Props.box(d, "fl_steel", Vector3(x, 0.1 + float(lvl) * 1.5, nz), Vector3(4.0, 0.08, 1.4), 0.0, NEAR, lvl == 0, 2.0)
			if lvl < 2:
				Props.box(d, "stall_crate0", Vector3(x - 0.8 + float(lvl) * 1.1, 0.75 + float(lvl) * 1.5, nz), Vector3(1.2, 1.1, 1.0), 0.0, NEAR, lvl == 0, 0.0)
		for s in [-1.0, 1.0]:
			Props.box(d, "fl_steel", Vector3(x + s * 2.0, 2.0, nz), Vector3(0.1, 4.0, 1.4), 0.0, NEAR, false, 2.0)
		x += 5.0
	var bz := cz + OPEN_HALF - 2.5
	Props.box(d, "fl_paint_white", Vector3(front + 5.0, 1.0, bz), Vector3(4.2, 1.6, 1.8), 0.0, NEAR, true, 0.0)          # bowser tank
	Props.box(d, "fl_steel", Vector3(front + 5.0, 0.25, bz), Vector3(4.6, 0.3, 1.9), 0.0, NEAR, false, 2.0)
	Props.box(d, "hazard", Vector3(front + 5.0, 1.0, bz - 0.91), Vector3(4.0, 0.3, 0.02), 0.0, NEAR, false, 0.0)
	# A tow tractor parked by the back wall, in hazard yellow.
	Props.box(d, "fl_amber", Vector3(BACK - 6.0, 0.7, cz - 8.0), Vector3(2.6, 0.9, 1.6), 0.0, NEAR, true, 0.0)
	Props.box(d, "fl_steel", Vector3(BACK - 6.6, 1.5, cz - 8.0), Vector3(1.0, 0.7, 1.4), 0.0, NEAR, false, 2.0)
