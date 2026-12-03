extends RefCounted
## The Saltflats' buildings and props (saltflats.gd calls `build`). The land is split into zones of use (`ZONES`):
## sheds and warehouses with loading docks, the tank farm, container stacks and gantry cranes on the east quay, a
## datacentre, a power plant with chimneys, fenced yards and long empty stretches, and the Knot Sump under the
## interchange: corrugated shacks stacked two high, tarps, laundry, braziers, puddles and a scrap market.
##
## A structure goes up only where `_ok` finds its footprint clear: off the roads and kerbs, inside the seawall, out of
## the Knot's circle (the Sump excepted), clear of the highway's pylons (`roads.pylon_spots`, when the highway has
## it) and of any deck lower than the structure. The layout draws its numbers from the district's RNG whether or not
## a structure is built, and each structure takes its details from an RNG of its own seeded from its position, so a
## structure left out (a new pylon, say) moves nothing else.
##
## The static helpers (box, part, post, cyl, beam, sheet) draw into the district's batches; flats code may use them.

const Plan := preload("res://scripts/expansion/plan.gd")

const FAR := 0
const MID := 1
const NEAR := 2
const KNOT_CLEAR := 6.0      # buildings keep this far outside the Knot's circle
## [x0, z0, x1, z1, use]: the land between the roads, by use. Footprints are tested, so a zone may overlap roads.
const ZONES := [
	[464.0, -296.0, 586.0, -130.0, "warehouse"],
	[614.0, -296.0, 710.0, -130.0, "yard"],          # the north spur comes down over x = 600: kept open
	[730.0, -296.0, 830.0, -130.0, "sheds"],
	[850.0, -296.0, 976.0, -130.0, "tanks"],
	[730.0, -110.0, 830.0, -10.0, "datacentre"],
	[850.0, -110.0, 976.0, 80.0, "containers"],
	[730.0, 10.0, 830.0, 80.0, "yard"],
	[730.0, 100.0, 830.0, 296.0, "power"],
	[850.0, 100.0, 976.0, 296.0, "sheds"],
	[464.0, 222.0, 590.0, 296.0, "smallsheds"],
	[610.0, 222.0, 710.0, 296.0, "smallsheds"],
	[464.0, -110.0, 710.0, 110.0, "yard"],           # the parts of the Knot's square outside its circle
]
const CRANES := [-160.0, -75.0, 100.0, 175.0]   # z of the east quay's gantry cranes

var d                         # saltflats.gd
var w
var rng: RandomNumberGenerator
var pylons: Array = []        # [Vector2, radius]
var lights := 0
var built := {}               # use -> count
## Where people can be, for flats_crowd.gd (records only: nothing here reads them, no numbers drawn for them), in
## south_crowd.gd's format: {"kind": brazier | stand | front, "pos", "face", "lit"?, "clips"?}.
var people: Array = []


func build(district) -> void:
	d = district
	w = d.w
	rng = d.rng
	if w.roads != null and w.roads.has_method("pylon_spots"):
		pylons = w.roads.pylon_spots()
	# Painted concrete and steel (chimney bands, posts): a dull oxide red and a dirty white (30 Nov palette).
	d.island._def("fl_paint_red", d.island.defs["concrete"]["tex"], 0.0, Color(0.95, 0.45, 0.36))
	d.island._def("fl_paint_white", d.island.defs["concrete"]["tex"], 0.0, Color(1.35, 1.33, 1.27))
	for z in ZONES:
		var zone := Rect2(z[0], z[1], z[2] - z[0], z[3] - z[1]).grow(-4.0)
		match z[4]:
			"warehouse": _sheds(zone, Vector2(34.0, 44.0), Vector2(40.0, 80.0), Vector2(11.0, 16.0), "pitch")
			"sheds": _sheds(zone, Vector2(24.0, 34.0), Vector2(30.0, 56.0), Vector2(8.0, 13.0), "mixed")
			"smallsheds": _sheds(zone, Vector2(14.0, 22.0), Vector2(16.0, 30.0), Vector2(6.0, 9.0), "flat")
			"tanks": _tank_farm(zone)
			"containers": _container_yard(zone)
			"datacentre": _datacentre(zone)
			"power": _power(zone)
			"yard": _yard(zone)
	for z in CRANES:
		_gantry(z)
	_sump()
	if OS.get_environment("LOWLIGHT_FLATS_STATS") != "":
		print("SALTFLATS: structures ", built)


func _note(use: String) -> void:
	built[use] = built.get(use, 0) + 1


func _light(pos: Vector3, col: Color, strength := 1.0) -> void:
	d.light_at(pos, col, strength)
	lights += 1


## A private RNG for one structure, from its position.
static func _own(p: Vector2) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(roundi(p.x * 4.0), roundi(p.y * 4.0))) ^ 0x5a17
	return r


## True if a footprint (grown by `pad`) is clear for a structure `top` metres tall.
func _ok(rect: Rect2, top: float, sump := false, pad := 0.0) -> bool:
	var r := rect.grow(pad)
	var nx := maxi(1, ceili(r.size.x / 4.0))
	var nz := maxi(1, ceili(r.size.y / 4.0))
	for i in nx + 1:
		for j in nz + 1:
			var p := r.position + Vector2(r.size.x * float(i) / float(nx), r.size.y * float(j) / float(nz))
			if d.field(p) < d.KERB + (1.5 if sump else 3.0) or d.edge(p) > -7.0:
				return false
			if not sump and p.distance_to(Plan.KNOT) < Plan.KNOT_R + KNOT_CLEAR:
				return false
			if w.roads != null:
				var deck: float = w.roads.deck_height(Vector3(p.x, 0.0, p.y), 1.5)
				if not is_nan(deck) and deck < top + 2.0:
					return false
	for s in pylons:
		var c: Vector2 = s[0]
		var rad: float = s[1] + 2.0
		var q := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
		if q.distance_to(c) < rad:
			return false
	return true


# --- drawing helpers (static: any flats script may use them with the district) ----------------

## An upright box turned `yaw` about the vertical.
static func box(dd, key: String, centre: Vector3, size: Vector3, yaw := 0.0, tier := FAR, solid := false, tile := 2.0,
		top := "", step := 2.5, under := false) -> void:
	part(dd, key, centre, Basis(Vector3.UP, yaw), size, tier, solid, tile, top, step, under)


## The planning audit's hook (LOWLIGHT_PART_LOG=1; /home/claude/cityplan_tests/audit2.gd): every `part` and wide `cyl`.
static var part_log: Array = []
static var part_log_on := OS.get_environment("LOWLIGHT_PART_LOG") != ""


## A box in any orientation (`axes` columns are its local x, y, z), faces cut about every `step` metres. Side faces
## map the texture with v down from world height, so storeys line up with the ground; `tile` 0 stretches it over
## each face. `top` gives the top face its own material; the underside is drawn only with `under`.
static func part(dd, key: String, centre: Vector3, axes: Basis, size: Vector3, tier := FAR, solid := false, tile := 2.0,
		top := "", step := 2.5, under := false) -> void:
	if part_log_on:
		part_log.append([key, centre, axes, size, solid, dd])
	for a in 3:
		for sg in [-1.0, 1.0]:
			if a == 1 and sg < 0.0 and not under:
				continue
			var n: Vector3 = axes[a] * sg
			var ua := 2 if a == 0 else 0     # the face's horizontal axis (or x on the top)
			var va := 2 if a == 1 else 1     # z on the top, y on the sides
			var lu: float = size[ua]
			var lv: float = size[va]
			var nu := clampi(ceili(lu / step), 1, 24)
			var nv := clampi(ceili(lv / step), 1, 24)
			var face: Vector3 = centre + n * size[a] / 2.0
			var st: SurfaceTool = dd.batch(top if (a == 1 and sg > 0.0 and top != "") else key, centre, tier)
			for i in nu:
				for j in nv:
					var q: Array[Vector3] = []
					var uv: Array[Vector2] = []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var fu := float(c[0]) / float(nu)
						var fv := float(c[1]) / float(nv)
						var p: Vector3 = face + axes[ua] * (fu - 0.5) * lu + axes[va] * (fv - 0.5) * lv
						q.append(p)
						if tile <= 0.0:
							uv.append(Vector2(fu, 1.0 - fv))
						elif a == 1:
							uv.append(Vector2(p.x / tile, p.z / tile))
						else:
							uv.append(Vector2(p.dot(axes[ua]) / tile, -p.y / tile))
					dd.tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], n)
					dd.tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], n)
					dd._count(tier, 2)
	if solid:
		dd.solid(centre, axes, size)


## An upright prism (a post, a bollard, a barrel): `sides` faces, radius r, from foot up `height`, with a lid.
static func post(dd, key: String, foot: Vector3, r: float, height: float, sides := 6, tier := MID) -> void:
	cyl(dd, key, foot, r, height, sides, tier, 0.0, height, key, 0.0)


## A vertical cylinder: walls cut every `step_y`, texture every `tile` metres (0: stretched), lid in `lid` (none if
## ""), raised to a cone `cone` high in the middle.
static func cyl(dd, key: String, foot: Vector3, r: float, height: float, sides := 16, tier := FAR, tile := 4.0,
		step_y := 4.0, lid := "", cone := 0.0, r_top := -1.0) -> void:
	if r_top < 0.0:
		r_top = r
	if part_log_on and r >= 1.5:
		part_log.append([key, foot + Vector3(0, height / 2.0, 0), Basis.IDENTITY, Vector3(r * 1.8, height, r * 1.8), false, dd, "cyl"])
	var st: SurfaceTool = dd.batch(key, foot, tier)
	var rows := maxi(1, ceili(height / step_y))
	var circ := TAU * r
	for k in sides:
		var a0 := TAU * float(k) / float(sides)
		var a1 := TAU * float(k + 1) / float(sides)
		var mid := Vector3(cos((a0 + a1) / 2.0), 0.0, sin((a0 + a1) / 2.0))
		for j in rows:
			var y0 := height * float(j) / float(rows)
			var y1 := height * float(j + 1) / float(rows)
			var r0 := lerpf(r, r_top, y0 / height)
			var r1 := lerpf(r, r_top, y1 / height)
			var p := [foot + Vector3(cos(a0) * r0, y0, sin(a0) * r0), foot + Vector3(cos(a1) * r0, y0, sin(a1) * r0),
				foot + Vector3(cos(a1) * r1, y1, sin(a1) * r1), foot + Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
			var u0 := float(k) / float(sides) * (circ / tile if tile > 0.0 else 1.0)
			var u1 := float(k + 1) / float(sides) * (circ / tile if tile > 0.0 else 1.0)
			var v0 := -(foot.y + y0) / tile if tile > 0.0 else 1.0 - y0 / height
			var v1 := -(foot.y + y1) / tile if tile > 0.0 else 1.0 - y1 / height
			var uv := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
			dd.tri(st, p[0], p[1], p[2], uv[0], uv[1], uv[2], mid)
			dd.tri(st, p[0], p[2], p[3], uv[0], uv[2], uv[3], mid)
			dd._count(tier, 2)
	if lid == "":
		return
	var lst: SurfaceTool = dd.batch(lid, foot, tier)
	var apex := foot + Vector3(0.0, height + cone, 0.0)
	for k in sides:
		var a0 := TAU * float(k) / float(sides)
		var a1 := TAU * float(k + 1) / float(sides)
		var p0 := foot + Vector3(cos(a0) * r_top, height, sin(a0) * r_top)
		var p1 := foot + Vector3(cos(a1) * r_top, height, sin(a1) * r_top)
		var nrm := (p1 - p0).cross(apex - p0).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		dd.tri(lst, p0, p1, apex, Vector2(p0.x, p0.z) / 4.0, Vector2(p1.x, p1.z) / 4.0, Vector2(apex.x, apex.z) / 4.0, nrm)
		dd._count(tier, 1)


## A four-sided rod from a to b (no ends): rails, struts, arms, cables.
static func beam(dd, key: String, a: Vector3, b: Vector3, thick: float, tier := MID) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).normalized()
	var y := z.cross(x)
	var st: SurfaceTool = dd.batch(key, (a + b) / 2.0, tier)
	var l := a.distance_to(b)
	var h := thick / 2.0
	for f in [[x, y], [y, -x], [-x, -y], [-y, x]]:
		var n: Vector3 = f[0]
		var s: Vector3 = f[1]
		var q := [a + n * h - s * h, b + n * h - s * h, b + n * h + s * h, a + n * h + s * h]
		dd.tri(st, q[0], q[1], q[2], Vector2(0, 0), Vector2(l, 0), Vector2(l, 1), n)
		dd.tri(st, q[0], q[2], q[3], Vector2(0, 0), Vector2(l, 1), Vector2(0, 1), n)
		dd._count(tier, 2)


## A round pipe from a to b with `sides` faces.
static func pipe(dd, key: String, a: Vector3, b: Vector3, r: float, sides := 6, tier := MID) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).normalized()
	var y := z.cross(x)
	var st: SurfaceTool = dd.batch(key, (a + b) / 2.0, tier)
	var l := a.distance_to(b) / 2.0
	for k in sides:
		var a0 := TAU * float(k) / float(sides)
		var a1 := TAU * float(k + 1) / float(sides)
		var o0 := (x * cos(a0) + y * sin(a0)) * r
		var o1 := (x * cos(a1) + y * sin(a1)) * r
		var n := (x * cos((a0 + a1) / 2.0) + y * sin((a0 + a1) / 2.0))
		dd.tri(st, a + o0, b + o0, b + o1, Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.5), n)
		dd.tri(st, a + o0, b + o1, a + o1, Vector2(0, 0), Vector2(l, 0.5), Vector2(0, 0.5), n)
		dd._count(tier, 2)


## A flat four-cornered sheet through a, b, c, e (in order), drawn from both sides when `both`.
static func sheet(dd, key: String, a: Vector3, b: Vector3, c: Vector3, e: Vector3, tier := MID, both := true, tile := 0.0) -> void:
	var st: SurfaceTool = dd.batch(key, (a + c) / 2.0, tier)
	var n := (b - a).cross(e - a).normalized()
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	if tile > 0.0:
		var lu := a.distance_to(b) / tile
		var lv := a.distance_to(e) / tile
		uv = [Vector2(0, 0), Vector2(lu, 0), Vector2(lu, lv), Vector2(0, lv)]
	for side in ([n, -n] if both else [n]):
		dd.tri(st, a, b, c, uv[0], uv[1], uv[2], side)
		dd.tri(st, a, c, e, uv[0], uv[2], uv[3], side)
		dd._count(tier, 2)


## A wall-mounted flat panel (a shutter, a door) on a face: centre, outward normal, width, height. Stretched texture.
static func panel(dd, key: String, centre: Vector3, out: Vector3, wd: float, ht: float, tier := MID) -> void:
	var across := out.cross(Vector3.UP).normalized() * wd / 2.0
	var up := Vector3(0.0, ht / 2.0, 0.0)
	var st: SurfaceTool = dd.batch(key, centre, tier)
	var q := [centre - across - up, centre + across - up, centre + across + up, centre - across + up]
	dd.tri(st, q[0], q[1], q[2], Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), out)
	dd.tri(st, q[0], q[2], q[3], Vector2(0, 1), Vector2(1, 0), Vector2(0, 0), out)
	dd._count(tier, 2)


# --- sheds and warehouses -----------------------------------------------------------------

## Fills a zone with rows of sheds along its long side, a service yard between each pair of rows.
func _sheds(zone: Rect2, depth: Vector2, length: Vector2, height: Vector2, roof: String) -> void:
	var long_x := zone.size.x >= zone.size.y
	var along0 := zone.position.x if long_x else zone.position.y
	var along1 := zone.end.x if long_x else zone.end.y
	var across := (zone.position.y if long_x else zone.position.x) + 2.0
	var across1 := zone.end.y if long_x else zone.end.x
	var row := 0
	while across < across1 - depth.x * 0.6:
		var dp := minf(rng.randf_range(depth.x, depth.y), across1 - across)
		var at := along0 + rng.randf_range(0.0, 6.0)
		var dock := 1.0 if row % 2 == 0 else -1.0     # docks face the service yard between the rows
		if across + dp + 16.0 > across1:
			dock = -1.0 if row > 0 else 1.0
		while at < along1 - length.x * 0.6:
			var ln := minf(rng.randf_range(length.x, length.y), along1 - at)
			var h := rng.randf_range(height.x, height.y)
			var gap := rng.randf_range(10.0, 18.0)
			var rect := Rect2(at, across, ln, dp) if long_x else Rect2(across, at, dp, ln)
			var face := Vector2(0.0, dock) if long_x else Vector2(dock, 0.0)
			var apron := rect.merge(Rect2(rect.get_center() + face * (dp / 2.0 + 6.0) - Vector2(1, 1), Vector2(2, 2)))
			if _ok(rect, h + 3.0) and _ok(apron, 1.0):
				_shed(rect, h, face, roof)
			at += ln + gap
		across += dp + 18.0
		row += 1


func _shed(rect: Rect2, h: float, dock: Vector2, roof_kind: String) -> void:
	var c := rect.get_center()
	var r := _own(c)
	var keys := ["facade19", "facade20", "facade22", "facade21"]
	var key: String = keys[r.randi() % 3]
	if roof_kind == "pitch":
		key = ["facade22", "facade20", "facade19"][r.randi() % 3]
	if not d.island.defs.has(key):
		key = "concrete"
	var kind := roof_kind
	if kind == "mixed":
		kind = ["flat", "saw", "pitch"][r.randi() % 3]
	var size := Vector3(rect.size.x, h, rect.size.y)
	box(d, key, Vector3(c.x, h / 2.0, c.y), size, 0.0, FAR, true, 5.0, "roof", 4.0)
	var long_x := rect.size.x >= rect.size.y
	if kind == "pitch":
		_pitch(rect, h, long_x, key)
	elif kind == "saw":
		_saw(rect, h, long_x)
	else:
		# Parapet lip and roof plant.
		box(d, "metal", Vector3(c.x, h + 0.3, c.y), Vector3(rect.size.x + 0.3, 0.6, rect.size.y + 0.3), 0.0, MID, false, 2.0, "roof", 8.0)
		for k in r.randi_range(1, 3):
			var p := c + Vector2(r.randf_range(-0.35, 0.35) * rect.size.x, r.randf_range(-0.35, 0.35) * rect.size.y)
			box(d, "stall_ac", Vector3(p.x, h + 0.9, p.y), Vector3(r.randf_range(2.0, 4.0), 1.2, r.randf_range(1.5, 3.0)), 0.0, MID, false, 0.0)
	_dock(rect, h, dock, r)
	if r.randf() < 0.22 and h > 9.0:
		_roof_sign(rect, h, dock, r, kind)
	_note("shed")


## A gabled roof along the long side, its gable ends in the wall's material.
func _pitch(rect: Rect2, h: float, long_x: bool, key: String) -> void:
	var c := rect.get_center()
	var hx := rect.size.x / 2.0 + 0.4
	var hz := rect.size.y / 2.0 + 0.4
	var rise := minf(rect.size.x, rect.size.y) * 0.14
	var top := Vector3(c.x, h + rise, c.y)
	if long_x:
		var ridge_a := Vector3(c.x - hx, h + rise, c.y)
		var ridge_b := Vector3(c.x + hx, h + rise, c.y)
		for s in [-1.0, 1.0]:
			var e0 := Vector3(c.x - hx, h - 0.2, c.y + s * hz)
			var e1 := Vector3(c.x + hx, h - 0.2, c.y + s * hz)
			sheet(d, "roof", ridge_a, ridge_b, e1, e0, FAR, true, 4.0)
		for s in [-1.0, 1.0]:
			var st: SurfaceTool = d.batch(key, top, FAR)
			var x: float = c.x + s * (hx - 0.4)
			var a := Vector3(x, h, c.y - hz + 0.4)
			var b := Vector3(x, h, c.y + hz - 0.4)
			var p := Vector3(x, h + rise - 0.3, c.y)
			d.tri(st, a, b, p, Vector2(a.z / 5.0, -a.y / 5.0), Vector2(b.z / 5.0, -b.y / 5.0), Vector2(p.z / 5.0, -p.y / 5.0), Vector3(s, 0, 0))
	else:
		var ridge_a := Vector3(c.x, h + rise, c.y - hz)
		var ridge_b := Vector3(c.x, h + rise, c.y + hz)
		for s in [-1.0, 1.0]:
			var e0 := Vector3(c.x + s * hx, h - 0.2, c.y - hz)
			var e1 := Vector3(c.x + s * hx, h - 0.2, c.y + hz)
			sheet(d, "roof", ridge_a, ridge_b, e1, e0, FAR, true, 4.0)
		for s in [-1.0, 1.0]:
			var st: SurfaceTool = d.batch(key, top, FAR)
			var z: float = c.y + s * (hz - 0.4)
			var a := Vector3(c.x - hx + 0.4, h, z)
			var b := Vector3(c.x + hx - 0.4, h, z)
			var p := Vector3(c.x, h + rise - 0.3, z)
			d.tri(st, a, b, p, Vector2(a.x / 5.0, -a.y / 5.0), Vector2(b.x / 5.0, -b.y / 5.0), Vector2(p.x / 5.0, -p.y / 5.0), Vector3(0, 0, s))
	d._count(FAR, 6)


## A sawtooth roof: teeth across the long side, each a slope and a steep glazed face with a faint lit strip.
func _saw(rect: Rect2, h: float, long_x: bool) -> void:
	var c := rect.get_center()
	var ln := rect.size.x if long_x else rect.size.y
	var wd := rect.size.y if long_x else rect.size.x
	var teeth := maxi(2, int(ln / 9.0))
	var pitch := ln / float(teeth)
	var rise := 2.6
	for k in teeth:
		var s0 := -ln / 2.0 + pitch * k
		var s1 := s0 + pitch
		var pts := [Vector2(s0, 0.0), Vector2(s1, rise)]
		var to3 := func(s: float, y: float, t: float) -> Vector3:
			return Vector3(c.x + s, h + y, c.y + t) if long_x else Vector3(c.x + t, h + y, c.y + s)
		var a: Vector3 = to3.call(s0, 0.0, -wd / 2.0)
		var b: Vector3 = to3.call(s0, 0.0, wd / 2.0)
		var e: Vector3 = to3.call(s1, rise, -wd / 2.0)
		var f: Vector3 = to3.call(s1, rise, wd / 2.0)
		sheet(d, "roof", a, b, f, e, FAR, true, 4.0)
		var g: Vector3 = to3.call(s1, 0.0, -wd / 2.0)
		var hh: Vector3 = to3.call(s1, 0.0, wd / 2.0)
		sheet(d, "fl_steel", g, hh, f, e, FAR, true, 4.0)
		var strip: Vector3 = to3.call(s1 + 0.05, rise * 0.55, 0.0)
		box(d, "lamp_cool", strip, Vector3(0.06, 0.25, wd * 0.8) if long_x else Vector3(wd * 0.8, 0.25, 0.06), 0.0, MID, false, 0.0)
		for side in [-1.0, 1.0]:   # end triangles
			var st: SurfaceTool = d.batch("fl_steel", a, FAR)
			var p0: Vector3 = to3.call(s0, 0.0, side * wd / 2.0)
			var p1: Vector3 = to3.call(s1, 0.0, side * wd / 2.0)
			var p2: Vector3 = to3.call(s1, rise, side * wd / 2.0)
			var nrm := Vector3(0, 0, side) if long_x else Vector3(side, 0, 0)
			d.tri(st, p0, p1, p2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), nrm)
			d._count(FAR, 1)


## Loading docks on one face: a raised plinth, roller shutters, a canopy with lamps under it, bumpers.
func _dock(rect: Rect2, h: float, face: Vector2, r: RandomNumberGenerator) -> void:
	var c := rect.get_center()
	var out := Vector3(face.x, 0.0, face.y)
	var half_depth := (rect.size.y if face.y != 0.0 else rect.size.x) / 2.0
	var length := (rect.size.x if face.y != 0.0 else rect.size.y) - 6.0
	var along := Vector3(absf(face.y), 0.0, absf(face.x))
	var wall := Vector3(c.x, 0.0, c.y) + out * half_depth
	var yaw := 0.0 if face.y != 0.0 else PI / 2.0
	var plinth := 1.2
	box(d, "concrete", wall + out * 1.75 + Vector3(0.0, plinth / 2.0, 0.0), Vector3(length, plinth, 3.5), yaw, MID, true, 2.0)
	box(d, "hazard", wall + out * 3.52 + Vector3(0.0, plinth - 0.15, 0.0), Vector3(length, 0.3, 0.06), yaw, MID, false, 1.0)
	var bays := maxi(1, int(length / 6.5))
	var shutter := "fl_shutter" if r.randf() < 0.6 else "fl_shutter2"
	var canopy_y := minf(h - 1.0, 6.4)
	box(d, "metal", wall + out * 2.4 + Vector3(0.0, canopy_y, 0.0), Vector3(length + 1.0, 0.3, 4.8), yaw, MID, false, 2.0, "", 4.0, true)
	for k in bays:
		var s := (float(k) - float(bays - 1) / 2.0) * (length / float(bays))
		var at := wall + along * s
		var open := r.randf() < 0.15
		panel(d, "metal" if open else shutter, at + out * 0.04 + Vector3(0.0, plinth + 2.1, 0.0), out, 4.0, 4.2, MID)
		if open:   # a lit inside behind a raised shutter
			panel(d, "lamp", at + out * 0.05 + Vector3(0.0, plinth + 0.9, 0.0), out, 3.8, 1.6, MID)
		for b in [-1.0, 1.0]:   # rubber bumpers
			box(d, "fl_bollard", at + along * b * 1.6 + out * 3.6 + Vector3(0.0, plinth - 0.4, 0.0), Vector3(0.4, 0.5, 0.25), yaw, NEAR, false, 0.0)
		box(d, "lamp", at + out * 1.2 + Vector3(0.0, canopy_y - 0.2, 0.0), Vector3(1.6, 0.1, 0.3), yaw, MID, false, 0.0)
		if k % 2 == 0:
			_light(at + out * 3.0 + Vector3(0.0, canopy_y - 0.8, 0.0), Color(1.0, 0.78, 0.5), 0.75)
		# Workers: on the plinth by an open bay (looking in), in the yard in front of every other one.
		if open:
			people.append({"kind": "stand", "pos": at + out * 0.9 + Vector3(0.0, plinth, 0.0), "face": -out,
				"clips": ["idle_look", "idle_chill", "phone"]})
		elif k % 2 == 1:
			people.append({"kind": "stand", "pos": at + out * 4.9 + Vector3(0.0, d.Y_YARD, 0.0), "face": out,
				"clips": ["smoke", "phone", "idle_chill", "idle_look"]})


## A lit sign on a frame on the roof edge over the docks: one of the city's own invented signs.
func _roof_sign(rect: Rect2, h: float, face: Vector2, r: RandomNumberGenerator, kind: String) -> void:
	var c := rect.get_center()
	var out := Vector3(face.x, 0.0, face.y)
	var half_depth := (rect.size.y if face.y != 0.0 else rect.size.x) / 2.0
	var base := Vector3(c.x, h + (minf(rect.size.x, rect.size.y) * 0.14 if kind == "pitch" else 0.0), c.y) + out * (half_depth - 1.0)
	var along := Vector3(absf(face.y), 0.0, absf(face.x))
	var wd := minf(14.0, (rect.size.x if face.y != 0.0 else rect.size.y) * 0.5)
	for s in [-1.0, 1.0]:
		beam(d, "metal", base + along * s * wd * 0.4, base + along * s * wd * 0.4 + Vector3(0.0, 4.6, 0.0), 0.25, MID)
	var i: int = r.randi() % w.NEON.size()
	var yaw := 0.0 if face.y != 0.0 else PI / 2.0
	box(d, "sign%d" % i, base + Vector3(0.0, 3.4, 0.0), Vector3(wd, 2.6, 0.25), yaw, FAR, false, 0.0)
	_light(base + out * 2.0 + Vector3(0.0, 3.0, 0.0), w.NEON[i], 1.2)


# --- the tank farm ----------------------------------------------------------------------------

func _tank_farm(zone: Rect2) -> void:
	var spots: Array = []
	var x := zone.position.x + 16.0
	var row := 0
	while x < zone.end.x - 10.0:
		var z := zone.position.y + 16.0 + (12.0 if row % 2 == 1 else 0.0)
		while z < zone.end.y - 10.0:
			var rad := rng.randf_range(6.5, 9.0)
			var h := rng.randf_range(10.0, 16.0)
			var c := Vector2(x, z) + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
			if _ok(Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), h + 2.0, false, 1.5):
				_tank(c, rad, h)
				spots.append(c)
			z += 25.0
		x += 24.0
		row += 1
	if spots.is_empty():
		return
	# Pipe runs between neighbouring tanks on low sleepers, and a bund wall round the lot.
	var bound := Rect2(spots[0], Vector2.ZERO)
	for s: Vector2 in spots:
		bound = bound.expand(s)
	for k in spots.size() - 1:
		var a: Vector2 = spots[k]
		var b: Vector2 = spots[k + 1]
		if a.distance_to(b) > 40.0:
			continue
		for lane in [-0.6, 0.0, 0.6]:
			var off: Vector2 = (b - a).normalized().orthogonal() * lane
			pipe(d, "fl_steel", Vector3(a.x + off.x, 1.1, a.y + off.y), Vector3(b.x + off.x, 1.1, b.y + off.y), 0.22, 6, MID)
		var steps := int(a.distance_to(b) / 6.0)
		for m in range(1, steps):
			var p := a.lerp(b, float(m) / float(steps))
			box(d, "concrete", Vector3(p.x, 0.4, p.y), Vector3(2.0, 0.8, 0.6), atan2(b.x - a.x, b.y - a.y), NEAR, false, 2.0)
	_fence(bound.grow(14.0), 0.0)
	for corner in [bound.position + Vector2(-10, -10), bound.end + Vector2(10, 10)]:
		_mast(Vector3(corner.x, 0.0, corner.y), Color(1.0, 0.78, 0.5))


## One storage tank: painted plate, a shallow cone roof, a ladder up the side and a handrail round the top.
func _tank(c: Vector2, rad: float, h: float) -> void:
	var r := _own(c)
	var foot := Vector3(c.x, 0.0, c.y)
	box(d, "concrete", foot + Vector3(0.0, 0.2, 0.0), Vector3(rad * 2.0 + 1.6, 0.4, rad * 2.0 + 1.6), 0.0, MID, false, 2.0)
	cyl(d, "fl_tank", foot + Vector3(0.0, 0.4, 0.0), rad, h, 16, FAR, 4.0, 4.0, "roof", rad * 0.18)
	d.solid(foot + Vector3(0.0, h / 2.0, 0.0), Basis.IDENTITY, Vector3(rad * 1.6, h, rad * 1.6))
	if r.randf() < 0.5:   # a painted band
		cyl(d, "fl_paint_red" if r.randf() < 0.5 else "fl_paint_white", foot + Vector3(0.0, 0.4 + h * 0.62, 0.0), rad + 0.03, 1.4, 16, MID, 0.0, 2.0)
	# Ladder on the side facing the farm's lane, with a cage.
	var a := r.randf() * TAU
	var out := Vector3(cos(a), 0.0, sin(a))
	var side := out.cross(Vector3.UP)
	var lf := foot + out * (rad + 0.35)
	for s in [-0.25, 0.25]:
		beam(d, "metal", lf + side * s, lf + side * s + Vector3(0.0, h + 1.4, 0.0), 0.06, MID)
	var y := 0.8
	while y < h:
		beam(d, "metal", lf - side * 0.25 + Vector3(0.0, y, 0.0), lf + side * 0.25 + Vector3(0.0, y, 0.0), 0.04, NEAR)
		y += 0.6
	for k in 4:   # cage hoops
		var hy := 3.0 + (h - 3.0) * float(k) / 3.0
		beam(d, "metal", lf - side * 0.35 + Vector3(0.0, hy, 0.0), lf - side * 0.35 + out * 0.7 + Vector3(0.0, hy, 0.0), 0.04, NEAR)
		beam(d, "metal", lf + side * 0.35 + Vector3(0.0, hy, 0.0), lf + side * 0.35 + out * 0.7 + Vector3(0.0, hy, 0.0), 0.04, NEAR)
		beam(d, "metal", lf - side * 0.35 + out * 0.7 + Vector3(0.0, hy, 0.0), lf + side * 0.35 + out * 0.7 + Vector3(0.0, hy, 0.0), 0.04, NEAR)
	# Handrail round the roof edge.
	var top := 0.4 + h
	for k in 12:
		var a0 := TAU * float(k) / 12.0
		var a1 := TAU * float(k + 1) / 12.0
		var p0 := foot + Vector3(cos(a0) * (rad - 0.2), top, sin(a0) * (rad - 0.2))
		var p1 := foot + Vector3(cos(a1) * (rad - 0.2), top, sin(a1) * (rad - 0.2))
		beam(d, "metal", p0, p0 + Vector3(0.0, 1.0, 0.0), 0.05, NEAR)
		beam(d, "metal", p0 + Vector3(0.0, 1.0, 0.0), p1 + Vector3(0.0, 1.0, 0.0), 0.05, MID)
	if r.randf() < 0.3:
		box(d, "beacon", foot + Vector3(0.0, top + rad * 0.18 + 0.3, 0.0), Vector3(0.35, 0.35, 0.35), 0.0, MID, false, 0.0)
	_note("tank")


# --- containers and cranes ------------------------------------------------------------------------

func _container_yard(zone: Rect2) -> void:
	var x := zone.position.x + 6.0
	while x < zone.end.x - 14.0:
		var cols := rng.randi_range(4, 6)
		var z := zone.position.y + 6.0
		while z < zone.end.y - 12.0:
			var rows := rng.randi_range(2, 4)
			var rect := Rect2(x, z, cols * 2.6, rows * 12.8)
			var heights: Array = []
			for k in cols * rows:
				heights.append(rng.randi_range(0, 4))
			if _ok(rect, 12.0):
				var n := 0
				for i in cols:
					for j in rows:
						var hgt: int = heights[n]
						n += 1
						for lvl in hgt:
							var p := Vector3(x + 1.3 + i * 2.6, 1.3 + lvl * 2.6, z + 6.4 + j * 12.8)
							var r := _own(Vector2(p.x, p.z + lvl * 31.0))
							box(d, "box%d" % (r.randi() % 4), p, Vector3(2.44, 2.59, 12.19), 0.0, FAR, lvl == 0, 2.6, "", 4.2)
						if hgt > 1:
							d.solid(Vector3(x + 1.3 + i * 2.6, 2.6 * hgt / 2.0, z + 6.4 + j * 12.8), Basis.IDENTITY, Vector3(2.44, 2.6 * hgt, 12.19))
				_note("container block")
			z += rows * 12.8 + 8.0
		x += cols * 2.6 + 10.0
	_mast(Vector3(zone.position.x + 3.0, 0.0, zone.get_center().y), Color(1.0, 0.66, 0.32))
	_mast(Vector3(zone.end.x - 3.0, 0.0, zone.position.y + 3.0), Color(1.0, 0.66, 0.32))


## A ship-to-shore gantry crane straddling the east quay: four legs on rails, the portal, a boom out over the
## water, the machinery house, the trolley, stays, a red light on top.
func _gantry(z: float) -> void:
	var r := _own(Vector2(1000.0, z))
	var x_land := Plan.FLATS_CENTRE.x + Plan.FLATS_HALF.x - 21.0
	var x_sea := x_land + 16.0
	var span := 7.0
	var top := 34.0 + r.randf_range(-2.0, 3.0)
	for x in [x_land, x_sea]:
		for s in [-1.0, 1.0]:
			var foot := Vector3(x, 0.0, z + s * span)
			part(d, "crane", foot + Vector3(0.0, top / 2.0, 0.0), Basis.IDENTITY, Vector3(1.4, top, 1.4), FAR, true, 2.0, "", 6.0)
			box(d, "fl_steel", foot + Vector3(0.0, 0.6, 0.0), Vector3(2.4, 1.2, 3.2), 0.0, MID, false, 1.0)
		beam(d, "crane", Vector3(x, top * 0.45, z - span), Vector3(x, top * 0.45, z + span), 1.0, FAR)
		beam(d, "crane", Vector3(x, 2.0, z - span), Vector3(x, top * 0.45, z + span), 0.5, MID)
	for s in [-1.0, 1.0]:
		box(d, "crane", Vector3((x_land + x_sea) / 2.0, top + 0.8, z + s * span), Vector3(x_sea - x_land + 1.4, 1.6, 1.4), 0.0, FAR, false, 2.0, "", 4.0, true)
	# The boom: back-reach over the yard, out over the water.
	var boom_y := top + 2.6
	var x0 := x_land - 14.0
	var x1 := x_sea + 46.0
	for s in [-1.0, 1.0]:
		box(d, "crane", Vector3((x0 + x1) / 2.0, boom_y, z + s * 1.6), Vector3(x1 - x0, 1.8, 0.9), 0.0, FAR, false, 2.0, "", 6.0, true)
	for k in int((x1 - x0) / 6.0):
		var px := x0 + 3.0 + k * 6.0
		beam(d, "crane", Vector3(px, boom_y - 0.8, z - 1.6), Vector3(px + 3.0, boom_y - 0.8, z + 1.6), 0.2, MID)
	box(d, "facade19" if d.island.defs.has("facade19") else "metal", Vector3(x_land - 4.0, boom_y + 2.4, z), Vector3(8.0, 3.2, 5.0), 0.0, FAR, false, 4.0, "roof")
	var apex := Vector3((x_land + x_sea) / 2.0, top + 14.0, z)
	beam(d, "crane", Vector3(x_land, top + 1.6, z), apex, 0.8, FAR)
	beam(d, "crane", Vector3(x_sea, top + 1.6, z), apex, 0.8, FAR)
	beam(d, "metal", apex, Vector3(x1 - 2.0, boom_y + 0.6, z), 0.12, MID)
	beam(d, "metal", apex, Vector3(x0 + 1.0, boom_y + 0.6, z), 0.12, MID)
	var trolley := lerpf(x_sea, x1 - 6.0, r.randf())
	box(d, "metal", Vector3(trolley, boom_y - 1.4, z), Vector3(3.0, 1.2, 3.6), 0.0, MID, false, 1.0, "", 4.0, true)
	beam(d, "metal", Vector3(trolley, boom_y - 2.0, z), Vector3(trolley, boom_y - 14.0, z), 0.06, MID)
	box(d, "fl_steel", Vector3(trolley, boom_y - 14.6, z), Vector3(2.6, 0.8, 12.0), 0.0, MID, false, 1.0, "", 4.0, true)
	box(d, "beacon", apex + Vector3(0.0, 0.6, 0.0), Vector3(0.6, 0.6, 0.6), 0.0, FAR, false, 0.0)
	box(d, "beacon", Vector3(x1 - 0.5, boom_y + 1.2, z), Vector3(0.5, 0.5, 0.5), 0.0, FAR, false, 0.0)
	box(d, "lamp", Vector3((x_land + x_sea) / 2.0, top - 0.2, z), Vector3(3.0, 0.15, 1.0), 0.0, MID, false, 0.0)
	_light(Vector3((x_land + x_sea) / 2.0, 12.0, z), Color(1.0, 0.78, 0.5), 1.1)
	_light(apex, Color(1.0, 0.15, 0.1), 0.6)
	_note("crane")


# --- datacentre and power plant -------------------------------------------------------------------

func _datacentre(zone: Rect2) -> void:
	var halls := [Rect2(zone.position + Vector2(8.0, 8.0), Vector2(zone.size.x - 16.0, zone.size.y * 0.42)),
		Rect2(zone.position + Vector2(8.0, zone.size.y * 0.55), Vector2(zone.size.x - 16.0, zone.size.y * 0.37))]
	var any := false
	for hall: Rect2 in halls:
		var h := rng.randf_range(9.0, 12.0)
		if not _ok(hall, h + 4.0):
			continue
		any = true
		var c := hall.get_center()
		var key := "facade21" if d.island.defs.has("facade21") else "concrete"
		box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(hall.size.x, h, hall.size.y), 0.0, FAR, true, 5.0, "roof", 4.0)
		box(d, "metal", Vector3(c.x, h + 0.25, c.y), Vector3(hall.size.x + 0.3, 0.5, hall.size.y + 0.3), 0.0, MID, false, 2.0, "roof", 8.0)
		# Rows of chillers on the roof, each with a dark fan disc and a cool status strip.
		var nx := int((hall.size.x - 8.0) / 5.0)
		for i in nx:
			for j in 2:
				var p := Vector3(hall.position.x + 6.5 + i * 5.0, h + 0.5, c.y + (j - 0.5) * hall.size.y * 0.45)
				box(d, "stall_ac", p + Vector3(0.0, 0.8, 0.0), Vector3(3.6, 1.6, 2.4), 0.0, MID, false, 0.0)
				cyl(d, "metal", p + Vector3(0.0, 1.6, 0.0), 0.9, 0.12, 8, NEAR, 0.0, 1.0, "fl_bollard")
				if (i + j) % 3 == 0:
					box(d, "lamp_cool", p + Vector3(0.0, 1.0, 1.22), Vector3(2.4, 0.08, 0.04), 0.0, NEAR, false, 0.0)
		# A cool-lit entrance and a strip of light round the parapet.
		box(d, "lamp_cool", Vector3(c.x, h + 0.45, hall.end.y + 0.17), Vector3(hall.size.x * 0.7, 0.08, 0.04), 0.0, MID, false, 0.0)
		_light(Vector3(c.x, 4.0, hall.end.y + 3.0), Color(0.6, 0.9, 1.0), 1.0)
		_light(Vector3(hall.position.x - 2.0, 4.0, c.y), Color(0.6, 0.9, 1.0), 0.7)
		_note("datacentre hall")
	if any:
		_fence(zone.grow(-2.0), 0.0)


## The power plant: a turbine hall, three chimneys with painted bands and red lights on top, a pipe bridge from the
## hall to the chimneys, and a fenced transformer yard.
func _power(zone: Rect2) -> void:
	var hall := Rect2(zone.position + Vector2(6.0, 10.0), Vector2(zone.size.x - 12.0, 46.0))
	var h := 18.0
	if _ok(hall, h + 4.0):
		var c := hall.get_center()
		var key := "facade20" if d.island.defs.has("facade20") else "concrete"
		box(d, key, Vector3(c.x, h / 2.0, c.y), Vector3(hall.size.x, h, hall.size.y), 0.0, FAR, true, 5.0, "roof", 4.0)
		_pitch(hall, h, hall.size.x >= hall.size.y, key)
		_dock(hall, h, Vector2(-1.0, 0.0), _own(c))
		_note("turbine hall")
	var stacks: Array = []
	for k in 3:
		var c := Vector2(zone.position.x + 22.0 + k * 28.0, zone.position.y + 96.0 + (k % 2) * 10.0)
		var tall := rng.randf_range(52.0, 68.0)
		var rad := rng.randf_range(3.2, 4.0)
		if _ok(Rect2(c - Vector2(rad + 2.0, rad + 2.0), Vector2(rad + 2.0, rad + 2.0) * 2.0), tall):
			_chimney(c, rad, tall)
			stacks.append(c)
	if not stacks.is_empty() and _ok(hall, h + 4.0):
		var from := Vector3(stacks[0].x, 9.0, hall.end.y)
		var to := Vector3(stacks[stacks.size() - 1].x, 9.0, stacks[stacks.size() - 1].y)
		for off in [-0.7, 0.7]:
			pipe(d, "fl_steel", from + Vector3(off, 0.0, 0.0), Vector3(from.x + off, 9.0, to.z), 0.45, 8, MID)
		var z := from.z + 6.0
		while z < to.z:
			for s in [-1.5, 1.5]:
				beam(d, "metal", Vector3(from.x + s, 0.0, z), Vector3(from.x + s, 9.0, z), 0.3, MID)
			beam(d, "metal", Vector3(from.x - 1.5, 8.4, z), Vector3(from.x + 1.5, 8.4, z), 0.25, MID)
			z += 8.0
	# Transformer yard.
	var tyard := Rect2(zone.position.x + 8.0, zone.end.y - 62.0, zone.size.x - 16.0, 50.0)
	if _ok(tyard, 8.0):
		for i in 4:
			for j in 3:
				var p := tyard.position + Vector2(8.0 + i * (tyard.size.x - 16.0) / 3.0, 9.0 + j * 15.0)
				box(d, "fl_steel", Vector3(p.x, 1.6, p.y), Vector3(4.0, 3.2, 3.0), 0.0, MID, true, 2.0)
				for s in [-1.0, 0.0, 1.0]:
					post(d, "fl_paint_white", Vector3(p.x + s * 1.2, 3.2, p.y), 0.15, 1.6, 6, NEAR)
				if j < 2:
					beam(d, "metal", Vector3(p.x, 6.5, p.y), Vector3(p.x, 6.5, p.y + 15.0), 0.06, NEAR)
				beam(d, "metal", Vector3(p.x, 0.0, p.y + 7.5), Vector3(p.x, 7.0, p.y + 7.5), 0.25, MID)
		_fence(tyard.grow(2.0), 0.0)
		_light(Vector3(tyard.get_center().x, 6.0, tyard.get_center().y), Color(0.6, 0.9, 1.0), 0.8)


func _chimney(c: Vector2, rad: float, tall: float) -> void:
	var foot := Vector3(c.x, 0.0, c.y)
	box(d, "concrete", foot + Vector3(0.0, 1.5, 0.0), Vector3(rad * 2.0 + 3.0, 3.0, rad * 2.0 + 3.0), 0.0, MID, false, 2.0)
	cyl(d, "concrete", foot, rad, tall, 12, FAR, 4.0, 6.0, "", 0.0, rad * 0.72)
	d.solid(foot + Vector3(0.0, tall / 2.0, 0.0), Basis.IDENTITY, Vector3(rad * 1.5, tall, rad * 1.5))
	var r_at := func(y: float) -> float: return lerpf(rad, rad * 0.72, y / tall)
	for k in 3:   # red and white bands near the top
		var y := tall - 9.0 + k * 3.0
		cyl(d, "fl_paint_red" if k % 2 == 0 else "fl_paint_white", foot + Vector3(0.0, y, 0.0), r_at.call(y) + 0.05, 3.0, 12, FAR, 0.0, 3.0, "", 0.0, r_at.call(y + 3.0) + 0.05)
	var lip: float = r_at.call(tall)
	cyl(d, "metal", foot + Vector3(0.0, tall, 0.0), lip + 0.3, 0.6, 12, MID, 0.0, 1.0, "fl_bollard")
	for k in 3:
		var a := TAU * float(k) / 3.0
		box(d, "beacon", foot + Vector3(cos(a) * (lip + 0.4), tall + 0.9, sin(a) * (lip + 0.4)), Vector3(0.5, 0.5, 0.5), 0.0, FAR, false, 0.0)
	box(d, "beacon", foot + Vector3(rad + 0.1, tall * 0.5, 0.0), Vector3(0.4, 0.4, 0.4), 0.0, FAR, false, 0.0)
	_light(foot + Vector3(0.0, tall + 1.0, 0.0), Color(1.0, 0.15, 0.1), 0.8)
	_note("chimney")


# --- yards, fences, masts --------------------------------------------------------------------------

## An open yard: mostly empty hardstanding with a fence, a few parked trailers and a light mast. The empty
## stretches are deliberate.
func _yard(zone: Rect2) -> void:
	var lots: Array = []
	var x := zone.position.x + 4.0
	while x < zone.end.x - 30.0:
		var z := zone.position.y + 4.0
		while z < zone.end.y - 30.0:
			var sz := Vector2(rng.randf_range(34.0, 52.0), rng.randf_range(30.0, 46.0))
			var fill := rng.randf()
			var rect := Rect2(Vector2(x, z), sz)
			if rect.end.x <= zone.end.x and rect.end.y <= zone.end.y and _ok(rect, 6.0):
				lots.append([rect, fill])
			z += sz.y + rng.randf_range(16.0, 30.0)
		x += rng.randf_range(44.0, 64.0)
	for lot in lots:
		var rect: Rect2 = lot[0]
		var fill: float = lot[1]
		var r := _own(rect.get_center())
		if fill < 0.3:
			continue           # nothing at all: a long empty stretch
		_fence(rect, 0.0)
		if fill > 0.55:
			# Trailers parked in a row along the back.
			var n := r.randi_range(2, 5)
			for k in n:
				var p := Vector3(rect.position.x + 5.0 + k * 4.2, 0.0, rect.end.y - 9.0)
				if p.x > rect.end.x - 4.0:
					break
				box(d, "box%d" % (r.randi() % 4), p + Vector3(0.0, 2.4, 0.0), Vector3(2.6, 2.9, 13.0), 0.0, MID, true, 2.6, "", 4.4)
				for wz in [-4.5, -3.2, 4.0]:
					box(d, "fl_bollard", p + Vector3(0.0, 0.5, wz), Vector3(2.4, 1.0, 1.0), 0.0, NEAR, false, 0.0)
		if fill > 0.75:
			_mast(Vector3(rect.position.x + 2.0, 0.0, rect.position.y + 2.0), Color(1.0, 0.66, 0.32))
		_note("yard")


## A chain-link fence round a rect: posts, three rails and an outrigger; a gate gap on each side that faces a road,
## and no fence where the rect reaches a road, its kerb or the seawall (the fence is cut into runs between posts).
func _fence(rect: Rect2, _unused: float) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var mid := (a + b) / 2.0
		var out := (mid - rect.get_center()).normalized()
		var gate: bool = d.field(mid + out * 14.0) < d.KERB + 2.0
		var n := maxi(1, int(a.distance_to(b) / 4.0))
		var run := PackedVector2Array()
		for m in n + 1:
			var p := a.lerp(b, float(m) / float(n))
			var ok: bool = d.field(p) >= d.KERB + 1.5 and d.edge(p) < -3.0
			if gate and p.distance_to(mid) < 5.0:
				ok = false
			if ok:
				run.append(p)
			if (not ok or m == n) and run.size() > 1:
				_fence_run(run[0], run[run.size() - 1], n, a.distance_to(b))
			if not ok:
				run = PackedVector2Array()


func _fence_run(p0: Vector2, p1: Vector2, _n: int, _len: float) -> void:
	for y in [0.15, 1.1, 2.1]:
		beam(d, "metal", Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), 0.05, NEAR)
	beam(d, "metal", Vector3(p0.x, 2.45, p0.y), Vector3(p1.x, 2.45, p1.y), 0.03, NEAR)
	var n := maxi(1, roundi(p0.distance_to(p1) / 4.0))
	for m in n + 1:
		var p := p0.lerp(p1, float(m) / float(n))
		beam(d, "metal", Vector3(p.x, 0.0, p.y), Vector3(p.x, 2.5, p.y), 0.08, NEAR)
	var c := (p0 + p1) / 2.0
	var along := p1 - p0
	d.solid(Vector3(c.x, 1.25, c.y), Basis(Vector3.UP, atan2(along.x, along.y)), Vector3(0.1, 2.5, along.length()))


## A floodlight mast: a tall pole with a lamp frame, lighting a yard.
func _mast(foot: Vector3, col: Color) -> void:
	if not _ok(Rect2(Vector2(foot.x, foot.z) - Vector2(1, 1), Vector2(2, 2)), 18.0):
		return
	post(d, "metal", foot, 0.22, 16.0, 6, MID)
	box(d, "metal", foot + Vector3(0.0, 16.2, 0.0), Vector3(2.4, 0.3, 0.6), 0.0, MID, false, 1.0)
	for s in [-0.8, 0.0, 0.8]:
		box(d, "fl_sodium", foot + Vector3(s, 16.0, 0.32), Vector3(0.5, 0.4, 0.1), 0.0, MID, false, 0.0)
	d.solid(foot + Vector3(0.0, 2.0, 0.0), Basis.IDENTITY, Vector3(0.45, 4.0, 0.45))
	_light(foot + Vector3(0.0, 14.0, 4.0), col, 1.2)


# --- the Knot Sump -----------------------------------------------------------------------------------

## Under the interchange: the poorest place in the game so far. Shacks of corrugated sheet in clusters, two high
## in places, with tarps and lean-tos; laundry across the lanes; braziers; puddles; a scrap market along the street.
## Few lights, and dim ones.
func _sump() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = d.SEED + 3
	noise.frequency = 0.035
	var pitch := 7.0
	var n := int(Plan.KNOT_R / pitch)
	var shacks := 0
	var fires := 0
	for gi in range(-n, n + 1):
		for gj in range(-n, n + 1):
			var jitter := Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
			var roll := rng.randf()
			var p := Plan.KNOT + Vector2(gi, gj) * pitch + jitter
			if p.distance_to(Plan.KNOT) > Plan.KNOT_R - 6.0:
				continue
			var lane := posmod(gi, 5) == 0 or posmod(gj, 4) == 0
			if lane:
				if roll < 0.05 and fires < 14 and _ok(Rect2(p - Vector2(1, 1), Vector2(2, 2)), 2.0, true):
					_brazier(p)
					fires += 1
				elif roll < 0.13 and _ok(Rect2(p - Vector2(2, 2), Vector2(4, 4)), 0.1, true):
					_puddle(p, _own(p))
				elif roll < 0.25 and posmod(gi, 5) != 0:
					_laundry(p, true)
				elif roll < 0.35 and posmod(gj, 4) != 0:
					_laundry(p, false)
				continue
			if noise.get_noise_2d(p.x, p.y) < -0.25 or shacks >= 460:
				continue
			if _shack(p):
				shacks += 1
	_scrap_market()
	built["shack"] = shacks
	built["brazier"] = fires


func _shack(p: Vector2) -> bool:
	var r := _own(p)
	var wd := r.randf_range(3.2, 5.2)
	var dp := r.randf_range(3.0, 4.6)
	var two := r.randf() < 0.42
	var h := 2.5
	var top := h * 2.0 + 0.6 if two else h + 0.5
	if not _ok(Rect2(p - Vector2(wd, dp) / 2.0, Vector2(wd, dp)), top + 0.5, true, 0.3):
		return false
	var yaw := (PI / 2.0 if r.randf() < 0.5 else 0.0) + r.randf_range(-0.12, 0.12)
	var axes := Basis(Vector3.UP, yaw)
	var fwd := axes.z
	var right := axes.x
	var base := Vector3(p.x, 0.0, p.y)
	var wall: String = "fl_corrugated" if r.randf() < 0.7 else ["rust", "stall_wall1", "concrete"][r.randi() % 3]
	if not d.island.defs.has(wall):
		wall = "rust"
	box(d, wall, base + Vector3(0.0, h / 2.0, 0.0), Vector3(wd, h, dp), yaw, MID, true, 2.6, "", 2.6)
	_tin_roof(base, axes, wd, dp, h, r)
	# Door: dark, or open on a lit room now and then (a bare bulb).
	var door := base + fwd * (dp / 2.0 + 0.03) + right * r.randf_range(-wd * 0.25, wd * 0.25) + Vector3(0.0, 1.0, 0.0)
	var lit := r.randf() < 0.12
	panel(d, "lamp" if lit else "fl_bollard", door, fwd, 0.9, 2.0, MID)
	people.append({"kind": "front", "pos": Vector3(door.x, d.Y_YARD, door.z) + fwd * 0.55, "face": fwd, "lit": lit})
	if lit and r.randf() < 0.5:
		_light(door + fwd * 1.2 + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.7, 0.4), 0.35)
	if r.randf() < 0.5:   # a scrap of window
		panel(d, "lamp" if r.randf() < 0.25 else "metal", base + fwd * (dp / 2.0 + 0.03) - right * wd * 0.3 + Vector3(0.0, 1.5, 0.0), fwd, 0.7, 0.5, NEAR)
	if two:
		var w2 := wd * r.randf_range(0.7, 0.95)
		var d2 := dp * r.randf_range(0.7, 0.95)
		var off := right * r.randf_range(-0.4, 0.4) - fwd * (dp - d2) / 2.0
		var b2 := base + off + Vector3(0.0, h + 0.15, 0.0)
		box(d, "fl_corrugated" if r.randf() < 0.6 else "rust", b2 + Vector3(0.0, (h - 0.2) / 2.0, 0.0), Vector3(w2, h - 0.2, d2), yaw, MID, true, 2.6, "", 2.6)
		_tin_roof(b2, axes, w2, d2, h - 0.2, r)
		panel(d, "fl_bollard", b2 + fwd * (d2 / 2.0 + 0.03) + Vector3(0.0, 1.0, 0.0), fwd, 0.8, 1.9, NEAR)
		# A ladder up the front.
		var lf := base + fwd * (dp / 2.0 + 0.5) + right * (wd / 2.0 - 0.5)
		for s in [-0.22, 0.22]:
			beam(d, "rust", lf + right * s, lf + right * s + Vector3(0.0, h + 1.2, 0.0) - fwd * 0.4, 0.05, NEAR)
		for k in 4:
			var y := 0.5 + k * 0.6
			beam(d, "rust", lf - right * 0.22 + Vector3(0.0, y, 0.0) - fwd * 0.4 * y / (h + 1.2), lf + right * 0.22 + Vector3(0.0, y, 0.0) - fwd * 0.4 * y / (h + 1.2), 0.04, NEAR)
	if r.randf() < 0.45:   # a tarp lean-to off the front on two poles
		var tarp := "stall_tarp%d" % (r.randi() % 6)
		var reach := r.randf_range(1.6, 2.6)
		var lo := h - 0.5
		var a := base + fwd * (dp / 2.0) - right * wd * 0.45 + Vector3(0.0, h - 0.1, 0.0)
		var b := base + fwd * (dp / 2.0) + right * wd * 0.45 + Vector3(0.0, h - 0.1, 0.0)
		var c := b + fwd * reach + Vector3(0.0, lo - h, 0.0)
		var e := a + fwd * reach + Vector3(0.0, lo - h, 0.0)
		sheet(d, tarp, a, b, c, e, NEAR, true)
		for q in [c, e]:
			beam(d, "metal", Vector3(q.x, 0.0, q.z), q, 0.05, NEAR)
	if r.randf() < 0.4:   # junk against a wall: barrels and crates
		var j := base - right * (wd / 2.0 + 0.5) + fwd * r.randf_range(-dp * 0.3, dp * 0.3)
		post(d, "rust", j, 0.3, 0.9, 8, NEAR)
		box(d, "stall_crate0", j + fwd * 0.8 + Vector3(0.0, 0.25, 0.0), Vector3(0.6, 0.5, 0.5), yaw, NEAR, false, 0.0)
	return true


func _tin_roof(base: Vector3, axes: Basis, wd: float, dp: float, h: float, r: RandomNumberGenerator) -> void:
	var fwd := axes.z
	var right := axes.x
	var back := h + 0.45
	var front := h + 0.05
	var o := 0.3
	var a := base + (-right * (wd / 2.0 + o) - fwd * (dp / 2.0 + o)) + Vector3(0.0, back, 0.0)
	var b := base + (right * (wd / 2.0 + o) - fwd * (dp / 2.0 + o)) + Vector3(0.0, back, 0.0)
	var c := base + (right * (wd / 2.0 + o) + fwd * (dp / 2.0 + o)) + Vector3(0.0, front, 0.0)
	var e := base + (-right * (wd / 2.0 + o) + fwd * (dp / 2.0 + o)) + Vector3(0.0, front, 0.0)
	sheet(d, "rust" if r.randf() < 0.6 else "fl_corrugated", a, b, c, e, MID, true, 2.6)
	if r.randf() < 0.3:   # a weight on the roof: a tyre, a block
		box(d, "fl_bollard", (a + c) / 2.0 + Vector3(0.0, 0.15, 0.0), Vector3(0.7, 0.25, 0.7), 0.0, NEAR, false, 0.0)


func _brazier(p: Vector2) -> void:
	var foot := Vector3(p.x, d.Y_YARD, p.y)
	cyl(d, "rust", foot, 0.34, 0.85, 8, NEAR, 0.0, 1.0, "")
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		box(d, "fl_fire", foot + Vector3(cos(a) * 0.12, 0.92, sin(a) * 0.12), Vector3(0.2, 0.22 + 0.1 * k, 0.2), a, NEAR, false, 0.0)
	d.solid(foot + Vector3(0.0, 0.45, 0.0), Basis.IDENTITY, Vector3(0.6, 0.9, 0.6))
	people.append({"kind": "brazier", "pos": foot})
	_light(foot + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.5, 0.2), 0.6)


func _puddle(p: Vector2, r: RandomNumberGenerator) -> void:
	var st: SurfaceTool = d.batch("fl_water", Vector3(p.x, 0.0, p.y), NEAR)
	var y: float = d.Y_YARD + 0.012
	var rad := r.randf_range(1.2, 2.6)
	var pts: Array[Vector3] = []
	for k in 9:
		var a := TAU * float(k) / 9.0
		var rr := rad * r.randf_range(0.6, 1.0)
		pts.append(Vector3(p.x + cos(a) * rr * 1.3, y, p.y + sin(a) * rr))
	var c := Vector3(p.x, y, p.y)
	for k in 9:
		var a := pts[k]
		var b := pts[(k + 1) % 9]
		d.tri(st, c, a, b, Vector2(c.x, c.z) / 8.0, Vector2(a.x, a.z) / 8.0, Vector2(b.x, b.z) / 8.0, Vector3.UP)
		d._count(NEAR, 1)


## A washing line across a lane, with a few things hung out.
func _laundry(p: Vector2, along_x: bool) -> void:
	var r := _own(p + Vector2(0.5, 0.5))
	var dir := Vector3(1.0, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, 1.0)
	var y := r.randf_range(2.8, 3.4)
	var a := Vector3(p.x, y, p.y) - dir * 3.4
	var b := Vector3(p.x, y, p.y) + dir * 3.4
	if not _ok(Rect2(p - Vector2(1, 1), Vector2(2, 2)), y + 1.0, true):
		return
	beam(d, "metal", a, b, 0.025, NEAR)
	for end in [a, b]:
		beam(d, "metal", Vector3(end.x, 0.0, end.z), end + Vector3(0.0, 0.2, 0.0), 0.06, NEAR)
	var side := dir.cross(Vector3.UP)
	for k in r.randi_range(3, 6):
		var t := r.randf_range(-2.8, 2.8)
		var wd := r.randf_range(0.4, 0.9)
		var ht := r.randf_range(0.5, 1.0)
		var top := Vector3(p.x, y - 0.02, p.y) + dir * t
		var key := "stall_cloth%d" % (r.randi() % 3) if r.randf() < 0.7 else "stall_tarp%d" % (r.randi() % 6)
		sheet(d, key, top - dir * wd / 2.0, top + dir * wd / 2.0, top + dir * wd / 2.0 + Vector3(0.0, -ht, 0.0) + side * 0.05,
			top - dir * wd / 2.0 + Vector3(0.0, -ht, 0.0) + side * 0.05, NEAR, true)


## The scrap market: stall-kit stalls and heaps (stalls.gd, drawn into the district's batches with its own numbers)
## along the north side of the street that crosses the Sump.
func _scrap_market() -> void:
	var stalls = d.island.stalls
	var keep_rng: RandomNumberGenerator = stalls.rng
	var keep_pending: Array = stalls.pending
	stalls.rng = rng
	stalls.pending = []
	d.island.sink = func(key: String, p: Vector3) -> SurfaceTool: return d.batch(key, p, NEAR)
	var z: float = 120.0 - d.KERB - 1.5
	var x := Plan.KNOT.x - 100.0
	var placed := 0
	while x < Plan.KNOT.x - 10.0:
		var wd := rng.randf_range(2.2, 3.4)
		var dp := rng.randf_range(1.8, 2.6)
		var kind := rng.randf()
		var rect := Rect2(x - wd / 2.0, z - dp, wd, dp)
		if Vector2(x, z).distance_to(Plan.KNOT) < Plan.KNOT_R - 4.0 and _ok(rect, 3.2, true, -0.2):
			stalls._face(Vector3(x, d.Y_YARD, z), Vector3(0.0, 0.0, 1.0))
			if kind < 0.65:
				stalls._stall(wd, dp, true)
				people.append({"kind": "stand", "pos": Vector3(x, d.Y_YARD, z + 0.75), "face": Vector3(0.0, 0.0, -1.0),
					"clips": ["idle_look", "idle_look", "eat", "phone"]})
			else:
				stalls._heap(wd, dp, true)
				people.append({"kind": "stand", "pos": Vector3(x, d.Y_YARD, z + 0.6), "face": Vector3(0.0, 0.0, -1.0),
					"clips": ["idle_look", "idle_chill"]})
			placed += 1
		x += wd + rng.randf_range(0.6, 2.4)
	d.island.sink = Callable()
	var kept := 0
	for req in stalls.pending:
		if kept % 3 == 0:
			_light(req[0], req[1], req[2] * 0.6)
		kept += 1
	stalls.pending = keep_pending
	stalls.rng = keep_rng
	built["market stall"] = placed
