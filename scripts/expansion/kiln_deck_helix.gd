extends RefCounted
## The helix ramps' structure (kiln_routes.gd lays the roads; roads.gd draws the decks with no pylons or lamps): a core
## wall inside each helix's inner barrier from its foot to over its top turn, corner posts in the block's corners with a
## bracket under each turn that passes, and lights on the core under each turn. Also the Midline surface of a Skyline
## helix's block, cut away where the helix's foot lies on it (so the two never fight). Static: called with kiln_decks.gd.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Routes := preload("res://scripts/expansion/kiln_routes.gd")

const CORE_IN := 5.3        # the core's face is this far in from the centreline (half 4.5, barrier 0.5, a gap)
const POST := 14.5          # corner posts at (+-POST, +-POST) in the block's frame
const LIGHT_EVERY := 4      # sections (12 m) between lights


static func build(d) -> void:
	for h in Routes.HELICES:
		var r: Dictionary = d.w.roads.route(h[0])
		if r.is_empty():
			continue
		var sky: bool = h[4] > 1.0
		var base: float = Plan.MIDLINE if sky else Plan.SUMP
		var top: float = float(h[5]) + 1.4
		var outline := _outline(h)
		_core(d, h, outline, base, top, sky)
		_posts(d, h, r, base, sky)
		_lights(d, r, outline, sky)


## The core's outline: a rounded square CORE_IN inside the centreline, as local (u, v) points round the block's centre.
static func _outline(h: Array) -> PackedVector2Array:
	var A := Routes.HELIX_A - CORE_IN
	var S := Routes.HELIX_A - Routes.HELIX_RC
	var rc := A - S
	var out := PackedVector2Array()
	var block: Vector2i = h[1]
	var c := Vector2((block.x + 0.5) * Plan.KILN_PITCH, (block.y + 0.5) * Plan.KILN_PITCH)
	for q in 4:
		var cc := Vector2(S if q == 0 or q == 3 else -S, S if q < 2 else -S)
		var a0 := PI / 2.0 * float(q)
		for m in 6:
			var t := a0 + PI / 2.0 * float(m) / 5.0
			var ab := cc + Vector2(cos(t), sin(t)) * rc
			out.append(c + (h[2] as Vector2) * ab.x + (h[3] as Vector2) * ab.y)
	return out


static func _core(d, h: Array, outline: PackedVector2Array, base: float, top: float, sky: bool) -> void:
	var block: Vector2i = h[1]
	var c := Vector2((block.x + 0.5) * Plan.KILN_PITCH, (block.y + 0.5) * Plan.KILN_PITCH)
	var key := "kd_slab"
	var n := outline.size()
	for k in n:
		var a := outline[k]
		var b := outline[(k + 1) % n]
		var mid := (a + b) / 2.0
		var nrm := Vector2(-(b - a).y, (b - a).x).normalized()
		if nrm.dot(mid - c) < 0.0:
			nrm = -nrm
		d.wall(key, a, b, base, top, nrm, d.FAR, 4.0)
	# The cap, and a neon ring round its rim.
	var st: SurfaceTool = d.batch(key, d.wp(Vector3(c.x, top, c.y)), d.FAR)
	var centre: Vector3 = d.wp(Vector3(c.x, top, c.y))
	for k in n:
		var a: Vector3 = d.wp(Vector3(outline[k].x, top, outline[k].y))
		var b: Vector3 = d.wp(Vector3(outline[(k + 1) % n].x, top, outline[(k + 1) % n].y))
		d.tri(st, centre, a, b, Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector3.UP)
	d._count(d.FAR, n)
	var neon := "neon%d" % (1 if sky else 2)
	for k in n:
		var a := outline[k]
		var b := outline[(k + 1) % n]
		var nrm := Vector2(-(b - a).y, (b - a).x).normalized()
		if nrm.dot((a + b) / 2.0 - c) < 0.0:
			nrm = -nrm
		d.wall(neon, a + nrm * 0.04, b + nrm * 0.04, top - 0.35, top - 0.2, nrm, d.MIDT, 4.0)
	var body: Dictionary = d.area(d.wp(Vector3(c.x, (base + top) / 2.0, c.y)))
	var shape := CylinderShape3D.new()
	shape.radius = Routes.HELIX_A - CORE_IN
	shape.height = top - base
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = d.wp(Vector3(c.x, (base + top) / 2.0, c.y))
	body["body"].add_child(cs)


## Posts in the block's corners, each with a bracket under every turn of the deck that passes it. A post that would
## stand on the helix's own entry or exit straight is left out.
static func _posts(d, h: Array, r: Dictionary, base: float, sky: bool) -> void:
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var foot: Vector3 = Routes.to_world(h, Vector2(sx * POST, sz * POST))
			var p2 := Vector2(foot.x, foot.z)
			var dists := PackedFloat32Array()
			var blocked := false
			for k in pos.size():
				var dd := p2.distance_to(Vector2(pos[k].x, pos[k].z))
				dists.append(dd)
				if dd < half[k] + 0.5 + 1.0:
					blocked = true
			if blocked:
				continue
			var tops := 0.0
			for k in range(1, pos.size() - 1):
				if dists[k] > dists[k - 1] or dists[k] > dists[k + 1] or dists[k] > 17.5:
					continue
				var s := 1.0 if (p2 - Vector2(pos[k].x, pos[k].z)).dot(Vector2(right[k].x, right[k].z)) > 0.0 else -1.0
				var edge: Vector3 = pos[k] + right[k] * s * (half[k] + 0.5)
				var y := pos[k].y - 0.95
				if y < base + 1.0:
					continue
				Props.beam(d, "metal" if not sky else "kd_steel", Vector3(foot.x, y, foot.z), Vector3(edge.x, y, edge.z), 0.4, d.MIDT)
				tops = maxf(tops, y)
			if tops <= 0.0:
				continue
			var tall := tops + 0.8 - base
			Props.cyl(d, "concrete" if not sky else "kd_steel", Vector3(foot.x, base, foot.z), 0.45, tall, 8, d.FAR, 4.0, 3.0, "metal")
			d.solid(Vector3(foot.x, base + tall / 2.0, foot.z), Basis.IDENTITY, Vector3(0.9, tall, 0.9))


## A light on the core wall under each stretch of the turn above, every LIGHT_EVERY sections.
static func _lights(d, r: Dictionary, outline: PackedVector2Array, sky: bool) -> void:
	var pos: PackedVector3Array = r["pos"]
	var col: Color = d.COOL if sky else Color(1.0, 0.6, 0.3)
	var every := maxi(1, roundi(LIGHT_EVERY * 3.0 / float(r["step"])))   # LIGHT_EVERY is in 3 m sections (the helices are cut finer now)
	for k in range(every / 2, pos.size(), every):
		var l: Vector2 = Plan.kiln_local(pos[k])
		var best := outline[0]
		for q in outline:
			if q.distance_to(l) < best.distance_to(l):
				best = q
		var out := (l - best).normalized()
		var y := pos[k].y + 3.2
		d.lbox("kd_white" if sky else "kd_warm", Vector3(best.x + out.x * 0.1, y, best.y + out.y * 0.1), Vector3(0.6, 0.12, 0.6),
			d.MIDT, false, 0.0)
		d.light_at(d.wp(Vector3(best.x + out.x * 2.0, y - 0.6, best.y + out.y * 2.0)), col, 0.5)


## The Midline surface of a Skyline helix's block: 1 m cells, leaving out those the helix's own deck covers while it is
## still within a few centimetres of the Midline (its foot), drawn 2 cm under the deck top (the collision is the top).
static func helix_block(d, t: Vector2i) -> void:
	var r: Rect2 = d.rect_of(t)
	var y: float = Plan.MIDLINE
	for j in int(r.size.y):
		var run := -1
		for i in int(r.size.x) + 1:
			var keep := false
			if i < int(r.size.x):
				keep = not _covered(d, r.position + Vector2(i, j))
			if keep and run < 0:
				run = i
			if not keep and run >= 0:
				d.flat("kd_slab", y - 0.02, Rect2(r.position.x + run, r.position.y + j, i - run, 1.0), d.FAR, true, 4.0, 4.0)
				run = -1


static func _covered(d, c: Vector2) -> bool:
	for o in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p: Vector3 = d.wp(Vector3(c.x + o.x, Plan.MIDLINE, c.y + o.y))
		var h: float = d.w.roads.deck_height(p, 0.0)
		if is_nan(h) or h > Plan.MIDLINE + 0.35 or h < Plan.MIDLINE - 0.1:
			return false
	return true
