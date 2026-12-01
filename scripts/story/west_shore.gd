extends Node3D
## THE WEST SHORE (story site "west_shore", GAMEPLAY.md "People and interactions"): the very start of the game, on
## Kiln Stack's natural west shore (kiln.gd `natural`), where the rubble bank falls into the sea round local
## (u -290, v 8). Three places: NELL HARROW's shack (a corrugated hut on blocks and stilts, half over the bank: cot,
## stove and pot, mending bench, shelves of jars and tins, a radio, a hurricane lamp, photos, nets and floats on the
## wall, a plank door that opens), the player's SQUAT (a lean-to against Nell's wall: mattress on pallets, crate table
## and camp stove, stash box, one bulb, a hook with his jacket) and the SHORE NETS (drying racks, Nell's skiff hauled
## up, a rickety jetty over the water, net piles, crates of catch, a brazier, the gutting table, a sodium pole).
##
## Everything is laid out in the site's own frame (`root`): x along the shore (= Kiln's local +v), z out to sea
## (= local -u), y up; the origin is the coast at v = CENTRE_V, so the coast is near z = 0 (`coast_z(x)` has it exactly).
## Geometry goes through flats_props.gd's static helpers with this node as their district (`batch`, `tri`, `_count`,
## `solid`), merged per material, per tier (FAR structure, NEAR clutter) and per zone (OUT, IN: the rooms get a darker
## ambient). Lights go into the island's pool (`island._light`), and `light()` hands the nearest to our materials.
## Kiln's invisible coast wall and boulders are left out inside KEEP (kiln.gd `_coast`); this site puts its own
## invisible wall a metre out on the bank, open only onto the jetty.
## No RNG but our own (`rng`, fixed seed) and hashes.
##
## Hooks: `nets_action` (Callable) is what checking the nets does; fishing replaces it. `spots` for cast_sim.gd.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")
const Tex := preload("res://scripts/textures.gd")

## Kiln local (u, v) footprint kiln_ground.gd leaves empty: from past the coast to just short of the Kiln Loop's
## pavement (about u -262 here), along the shore v -16..36.
const KEEP := [Rect2(-302.0, -16.0, 40.0, 52.0)]

const CENTRE_V := 8.0          # Kiln local v of the site's origin (on the coast)
const SEED := 52317
const FAR := 0
const NEAR := 1
const RANGE := [0.0, 130.0]
const OUT := 0
const IN := 1
const AMBIENTS := [Vector3(0.30, 0.27, 0.36), Vector3(0.13, 0.115, 0.13)]
const FY := 0.45               # Nell's floor
const SQ_Y := 0.16             # the squat's pallet floor
const JY := 0.55               # the jetty's deck
const JX := 12.0               # the jetty's centre line (x)
const JLEN := 13.5             # how far the jetty runs out past z = 0
const SIT_DROP := 0.46         # sit_idle: how far the feet stand below the seat (hips on the seat)
const NELL_FOOD := 4
const SQUAT_FOOD := 2

const WARM := Color(1.0, 0.68, 0.38)
const BULB := Color(1.0, 0.74, 0.48)
const FIRE := Color(1.0, 0.48, 0.18)
const SODIUM := Color(1.0, 0.6, 0.24)

var w
var island
var kiln                       # kiln.gd (for the coast)
var root: Node3D
var body: StaticBody3D         # every solid of the site
var rng := RandomNumberGenerator.new()
var tier := FAR
var zone := OUT
var _bins := {}                # node -> {"key#tier#zone": SurfaceTool}
var _cur: Node3D
var _defs := {}                # key -> {"tex", "emission", "tint", "cut", "wet"}
var _mats := {}                # "key#tier#zone" -> ShaderMaterial
var lights: Array = []         # [local pos, colour, strength]
var spots := {}
var nets_action: Callable
var radio_on := true
var radio_glow: Node3D
var door_pivot: Node3D
var door_open := false
var _ox := 0.0                 # Kiln local u of the origin


func _init() -> void:
	nets_action = check_nets


# --- the frame ------------------------------------------------------------------------------

func _find_kiln() -> void:
	if w.outlands == null:
		return
	for d in w.outlands.districts:
		var s: Script = d.get_script()
		if s != null and s.resource_path.ends_with("expansion/kiln.gd"):
			kiln = d


## Kiln local (u, v) of a site point.
func kiln_uv(p: Vector3) -> Vector2:
	return Vector2(_ox - p.z, CENTRE_V + p.x)


## World point of a site point.
func wp(p: Vector3) -> Vector3:
	return root.transform * p


## z of the coast line at x (site frame): where the land ends.
func coast_z(x: float) -> float:
	if kiln == null:
		return 0.0
	var lo := -20.0
	var hi := 20.0
	for i in 24:
		var m := (lo + hi) / 2.0
		if kiln.edge(kiln_uv(Vector3(x, 0.0, m))) > 0.0:
			hi = m
		else:
			lo = m
	return (lo + hi) / 2.0


## A cast spot: site position and the direction faced (site x, z), as world Vector4 (heading = atan2(dx, dz)).
func _spot(p: Vector3, face: Vector2) -> Vector4:
	var q := wp(p)
	var d := root.transform.basis * Vector3(face.x, 0.0, face.y)
	return Vector4(q.x, q.y, q.z, atan2(d.x, d.z))


# --- the district interface flats_props.gd draws through ----------------------------------------

func batch(key: String, _p: Vector3, t := -1) -> SurfaceTool:
	var k := "%s#%d#%d" % [key, tier if t < 0 else t, zone]
	if not _bins.has(_cur):
		_bins[_cur] = {}
	var bin: Dictionary = _bins[_cur]
	if not bin.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		bin[k] = st
	return bin[k]


func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua_: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	if n.dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var u := ub
		ub = uc
		uc = u
	n = facing.normalized()
	for v in [[a, ua_], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


func _count(_t: int, _n: int) -> void:
	pass


func solid(centre: Vector3, axes: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(axes, centre)
	body.add_child(cs)


# --- small drawing helpers (site frame) -------------------------------------------------------

func _box(key: String, c: Vector3, size: Vector3, yaw := 0.0, hard := false, tile := 1.0, step := 0.8) -> void:
	Props.box(self, key, c, size, yaw, tier, hard, tile, "", step)


func _part(key: String, c: Vector3, axes: Basis, size: Vector3, tile := 1.0, step := 0.8, under := true) -> void:
	Props.part(self, key, c, axes, size, tier, false, tile, "", step, under)


func _beam(key: String, a: Vector3, b: Vector3, thick: float) -> void:
	Props.beam(self, key, a, b, thick, tier)


func _pipe(key: String, a: Vector3, b: Vector3, r: float, sides := 6) -> void:
	Props.pipe(self, key, a, b, r, sides, tier)


func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, e: Vector3, facing: Vector3, tile := 0.0, both := false) -> void:
	var st := batch(key, a)
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	if tile > 0.0:
		var lu := a.distance_to(b) / tile
		var lv := a.distance_to(e) / tile
		uv = [Vector2(0, lv), Vector2(lu, lv), Vector2(lu, 0), Vector2(0, 0)]
	tri(st, a, b, c, uv[0], uv[1], uv[2], facing)
	tri(st, a, c, e, uv[0], uv[2], uv[3], facing)
	if both:
		tri(st, a, b, c, uv[0], uv[1], uv[2], -facing)
		tri(st, a, c, e, uv[0], uv[2], uv[3], -facing)


## A wall face from a to b (site xz, at y), bottom y0..top (top0 at a, top1 at b), cut every ~0.5 m so the
## per-vertex lights have points to land on. `out` is the side it faces. World-mapped texture (`tile` m).
func _face(key: String, a: Vector2, b: Vector2, y0a: float, y1a: float, y0b: float, y1b: float, out: Vector3, tile := 2.0) -> void:
	var st := batch(key, Vector3(a.x, y0a, a.y))
	var l := a.distance_to(b)
	var nu := maxi(1, ceili(l / 0.5))
	var nv := maxi(1, ceili(maxf(y1a - y0a, y1b - y0b) / 0.5))
	for i in nu:
		for j in nv:
			var q: Array = []
			var uvs: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var fu := float(c[0]) / float(nu)
				var fv := float(c[1]) / float(nv)
				var y0 := lerpf(y0a, y0b, fu)
				var y1 := lerpf(y1a, y1b, fu)
				var p2 := a.lerp(b, fu)
				var y := lerpf(y0, y1, fv)
				q.append(Vector3(p2.x, y, p2.y))
				uvs.append(Vector2(fu * l / tile, -y / tile))
			tri(st, q[0], q[1], q[2], uvs[0], uvs[1], uvs[2], out)
			tri(st, q[0], q[2], q[3], uvs[0], uvs[2], uvs[3], out)


## A wall from a to b (site xz) whose top runs top_a -> top_b, with holes [t0, t1, y_lo, y_hi] (t in metres along).
## Outer face `ko` on the `out` side, inner face `ki` `thick` in, reveals round the holes in `kr`.
func _wall(ko: String, ki: String, kr: String, a: Vector2, b: Vector2, y0: float, top_a: float, top_b: float,
		out: Vector2, thick: float, holes: Array) -> void:
	var l := a.distance_to(b)
	var cuts := [0.0, l]
	for h in holes:
		cuts.append(h[0])
		cuts.append(h[1])
	cuts.sort()
	var o3 := Vector3(out.x, 0.0, out.y)
	for s in 2:
		var key := ko if s == 0 else ki
		var off := Vector2.ZERO if s == 0 else -out * thick
		var face := o3 if s == 0 else -o3
		for i in cuts.size() - 1:
			var t0: float = cuts[i]
			var t1: float = cuts[i + 1]
			if t1 - t0 < 0.01:
				continue
			var pa := a.lerp(b, t0 / l) + off
			var pb := a.lerp(b, t1 / l) + off
			var ta := lerpf(top_a, top_b, t0 / l)
			var tb := lerpf(top_a, top_b, t1 / l)
			var hole = null
			for h in holes:
				if t0 >= h[0] - 0.001 and t1 <= h[1] + 0.001:
					hole = h
			if hole == null:
				_face(key, pa, pb, y0, ta, y0, tb, face)
			else:
				if hole[2] > y0 + 0.01:
					_face(key, pa, pb, y0, hole[2], y0, hole[2], face)
				_face(key, pa, pb, hole[3], ta, hole[3], tb, face)
	# Reveals: the wall's thickness round each hole.
	var dir := (b - a).normalized()
	for h in holes:
		var p0 := a + dir * float(h[0])
		var p1 := a + dir * float(h[1])
		var i0 := p0 - out * thick
		var i1 := p1 - out * thick
		_quad(kr, Vector3(p0.x, h[2], p0.y), Vector3(i0.x, h[2], i0.y), Vector3(i0.x, h[3], i0.y), Vector3(p0.x, h[3], p0.y), Vector3(dir.x, 0, dir.y))
		_quad(kr, Vector3(p1.x, h[2], p1.y), Vector3(i1.x, h[2], i1.y), Vector3(i1.x, h[3], i1.y), Vector3(p1.x, h[3], p1.y), -Vector3(dir.x, 0, dir.y))
		_quad(kr, Vector3(p0.x, h[3], p0.y), Vector3(p1.x, h[3], p1.y), Vector3(i1.x, h[3], i1.y), Vector3(i0.x, h[3], i0.y), Vector3.DOWN)
		if h[2] > y0 + 0.01:
			_quad(kr, Vector3(p0.x, h[2], p0.y), Vector3(p1.x, h[2], p1.y), Vector3(i1.x, h[2], i1.y), Vector3(i0.x, h[2], i0.y), Vector3.UP)


## A solid of revolution: `prof` is [Vector2(radius, height)] from the bottom up. Lid on top if the last radius > 0.
func _lathe(key: String, foot: Vector3, prof: Array, sides := 10, lid := true, tile := 0.0, bottom := false) -> void:
	var st := batch(key, foot)
	var circ := TAU * float(prof[0].x)
	for k in sides:
		var a0 := TAU * float(k) / float(sides)
		var a1 := TAU * float(k + 1) / float(sides)
		var am := (a0 + a1) / 2.0
		for j in prof.size() - 1:
			var r0: float = prof[j].x
			var y0: float = prof[j].y
			var r1: float = prof[j + 1].x
			var y1: float = prof[j + 1].y
			var p := [foot + Vector3(cos(a0) * r0, y0, sin(a0) * r0), foot + Vector3(cos(a1) * r0, y0, sin(a1) * r0),
				foot + Vector3(cos(a1) * r1, y1, sin(a1) * r1), foot + Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
			var n := Vector3(cos(am) * (y1 - y0), r0 - r1, sin(am) * (y1 - y0))
			if n.length_squared() < 1e-9:
				n = Vector3(cos(am), 0.0, sin(am))
			var u0 := float(k) / float(sides)
			var u1 := float(k + 1) / float(sides)
			var v0 := 1.0 - y0 / maxf(prof[-1].y, 0.01)
			var v1 := 1.0 - y1 / maxf(prof[-1].y, 0.01)
			if tile > 0.0:
				u0 *= circ / tile
				u1 *= circ / tile
				v0 = -y0 / tile
				v1 = -y1 / tile
			tri(st, p[0], p[1], p[2], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), n)
			tri(st, p[0], p[2], p[3], Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), n)
		var rt: float = prof[-1].x
		if lid and rt > 0.0:
			var yt: float = prof[-1].y
			var c := foot + Vector3(0, yt, 0)
			tri(st, c, foot + Vector3(cos(a0) * rt, yt, sin(a0) * rt), foot + Vector3(cos(a1) * rt, yt, sin(a1) * rt),
				Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), Vector3.UP)
		var rb: float = prof[0].x
		if bottom and rb > 0.0:
			var yb: float = prof[0].y
			tri(st, foot + Vector3(0, yb, 0), foot + Vector3(cos(a0) * rb, yb, sin(a0) * rb), foot + Vector3(cos(a1) * rb, yb, sin(a1) * rb),
				Vector2(0.5, 0.5), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector3.DOWN)


## A ball (a float, a knot of rope), `r` across, squashed by `sy`.
func _ball(key: String, c: Vector3, r: float, sy := 1.0, sides := 8) -> void:
	var prof := []
	for j in 6:
		var a := -PI / 2.0 + PI * float(j) / 5.0
		prof.append(Vector2(maxf(cos(a) * r, 0.0005), (sin(a) + 1.0) * r * sy))
	_lathe(key, c - Vector3(0, r * sy, 0), prof, sides, false)


## A rope or wire from a to b, sagging `sag` in the middle.
func _rope(key: String, a: Vector3, b: Vector3, sag: float, thick := 0.025, segs := 6) -> void:
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		_beam(key, prev, p, thick)
		prev = p


## A hung net: from the line a -> b (sagging `sag`) it falls `drop`, in folds `amp` deep. Both sides.
func _drape(key: String, a: Vector3, b: Vector3, drop: float, sag: float, amp: float, seed_n: int, tile := 0.5) -> void:
	var st := batch(key, a)
	var along := b - a
	var n := along.cross(Vector3.UP).normalized()
	var nu := maxi(2, ceili(along.length() / 0.3))
	var nv := maxi(2, ceili(drop / 0.3))
	var grid: Array = []
	for i in nu + 1:
		var col: Array = []
		var fu := float(i) / float(nu)
		for j in nv + 1:
			var fv := float(j) / float(nv)
			var top := a + along * fu - Vector3(0, sag * 4.0 * fu * (1.0 - fu), 0)
			var fold := sin(fu * along.length() * 5.3 + float(seed_n)) * amp * (0.4 + fv)
			var hang := 1.0 - 0.25 * sin(fu * PI) * fv
			col.append(top - Vector3(0, drop * fv * hang, 0) + n * fold)
		grid.append(col)
	for i in nu:
		for j in nv:
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			var uv := [Vector2(float(i), float(j)), Vector2(float(i + 1), float(j)), Vector2(float(i + 1), float(j + 1)), Vector2(float(i), float(j + 1))]
			var su := along.length() / float(nu) / tile
			var sv := drop / float(nv) / tile
			for k in 4:
				uv[k] = Vector2(uv[k].x * su, uv[k].y * sv)
			var f: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
			tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], f)
			tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], f)
			tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], -f)
			tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], -f)


## A lumpy heap (nets, rags, a sleeping bag): an ellipse rx x rz, h tall, turned `yaw`.
func _mound(key: String, c: Vector3, rx: float, rz: float, h: float, seed_n: int, yaw := 0.0, tile := 0.4) -> void:
	var st := batch(key, c)
	var rings := 4
	var sides := 12
	var pts: Array = []
	var bs := Basis(Vector3.UP, yaw)
	for j in rings + 1:
		var row: Array = []
		var e := float(j) / float(rings)
		for k in sides:
			var a := TAU * float(k) / float(sides)
			var lump := 1.0 + 0.16 * sin(a * 3.0 + float(seed_n)) + 0.1 * sin(a * 5.0 + float(seed_n) * 1.7)
			var rr := cos(e * PI / 2.0) * lump
			var hy := sin(e * PI / 2.0) * h * (1.0 + 0.2 * sin(a * 2.0 + float(seed_n) * 0.6) * (1.0 - e))
			row.append(c + bs * Vector3(cos(a) * rx * rr, hy, sin(a) * rz * rr))
		pts.append(row)
	for j in rings:
		for k in sides:
			var k1 := (k + 1) % sides
			var q := [pts[j][k], pts[j][k1], pts[j + 1][k1], pts[j + 1][k]]
			var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
			var f := (mid - c - Vector3(0, -h * 0.3, 0)).normalized()
			var uv := []
			for p in q:
				uv.append(Vector2((p.x + p.y * 0.7) / tile, (p.z - p.y * 0.5) / tile))
			tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], f)
			tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], f)


# --- textures ------------------------------------------------------------------------------------

static var _paint_cache := {}


func _def(key: String, tex: Texture2D, emission := 0.0, tint := Color.WHITE, cut := 0.0, wet := 0.0) -> void:
	_defs[key] = {"tex": tex, "emission": emission, "tint": tint, "cut": cut, "wet": wet}


func _isl(key: String, fallback: Color) -> Texture2D:
	if island != null and island.defs.has(key):
		return island.defs[key]["tex"]
	return Tex.noise(rng, fallback, 0.06)


func _materials() -> void:
	var it := func(name: String, kind: String, col: Color) -> Texture2D: return ITex.get_tex(name, kind, col)
	_def("corr", _isl("kn_corrugated", Color(0.4, 0.4, 0.4)), 0.0, Color(0.92, 0.88, 0.84))
	_def("corr_rust", _isl("kn_corrugated", Color(0.4, 0.33, 0.28)), 0.0, Color(0.78, 0.58, 0.44))
	_def("rust", _isl("rust", Color(0.35, 0.22, 0.14)))
	_def("metal", _isl("metal", Color(0.3, 0.3, 0.3)))
	_def("dark", _isl("kn_dark", Color(0.08, 0.08, 0.09)))
	_def("rock", _isl("kn_rock", Color(0.2, 0.19, 0.18)))
	_def("concrete", _isl("concrete", Color(0.36, 0.35, 0.34)))
	_def("tarp", _isl("stall_tarp0", Color(0.3, 0.34, 0.36)))
	_def("tarp2", _isl("stall_tarp2", Color(0.34, 0.3, 0.24)))
	_def("crate", _isl("stall_crate0", Color(0.4, 0.3, 0.2)))
	_def("sodium", _isl("kn_sodium", SODIUM), 1.0)
	_def("bulb", _isl("kn_bulb", BULB), 1.0)
	_def("fire", _isl("kn_fire", FIRE), 1.0)
	_def("coal", _isl("stall_coal", Color(1.0, 0.36, 0.08)), 1.0)
	_def("water", _isl("kn_water", Color(0.1, 0.12, 0.14)), 0.0, Color(0.5, 0.52, 0.56))
	_def("floor", it.call("ws_floor", "planks", Color(0.34, 0.27, 0.2)))
	_def("deck", it.call("ws_deck", "planks", Color(0.27, 0.24, 0.2)), 0.0, Color.WHITE, 0.0, 0.55)
	_def("timber", it.call("ws_timber", "grain", Color(0.33, 0.26, 0.19)))
	_def("pile", it.call("ws_pile", "grain", Color(0.2, 0.18, 0.15)))
	_def("ply", it.call("ws_ply", "grain", Color(0.46, 0.39, 0.29)))
	_def("hull", it.call("ws_hull", "planks", Color(0.33, 0.37, 0.38)))
	_def("blanket", it.call("ws_blanket", "fabric", Color(0.33, 0.24, 0.2)))
	_def("blanket2", it.call("ws_blanket2", "fabric", Color(0.24, 0.27, 0.24)))
	_def("mattress", it.call("ws_mattress", "sheet", Color(0.5, 0.46, 0.38)))
	_def("cloth", it.call("ws_cloth", "fabric", Color(0.2, 0.2, 0.22)))
	_def("oilskin", it.call("ws_oilskin", "plastic", Color(0.42, 0.38, 0.24)))
	_def("float", it.call("ws_float", "plastic", Color(0.56, 0.45, 0.35)))
	_def("float2", it.call("ws_float2", "plastic", Color(0.36, 0.4, 0.38)))
	_def("pcrate", it.call("ws_pcrate", "plastic", Color(0.3, 0.34, 0.37)))
	_def("iron", it.call("ws_iron", "metal", Color(0.17, 0.16, 0.15)))
	_def("enamel", it.call("ws_enamel", "metal", Color(0.46, 0.47, 0.43)))
	_def("glass", it.call("ws_glass", "glass", Color(0.4, 0.42, 0.36)))
	_def("jar", it.call("ws_jar", "glass", Color(0.5, 0.44, 0.3)))
	_def("rope", Tex.noise(rng, Color(0.4, 0.36, 0.28), 0.08))
	_def("wire", Tex.noise(rng, Color(0.06, 0.06, 0.06), 0.02))
	_def("lampglass", _isl("kn_glow", WARM), 0.75)
	_def("window_lit", _paint("window"), 0.0)
	_def("net", _paint("net"), 0.0, Color.WHITE, 0.5)
	_def("netpile", _paint("netpile"))
	_def("fishbed", _paint("fishbed"))
	_def("photos", _paint("photos"))
	_def("radio", _paint("radio"))
	_def("dial", _paint("dial"), 1.0)
	_def("tins", _paint("tins"))
	_def("paper", _paint("paper"))
	_def("chalk", _paint("chalk"))


func _paint(name: String) -> Texture2D:
	if _paint_cache.has(name):
		return _paint_cache[name]
	var r := RandomNumberGenerator.new()
	r.seed = SEED + name.hash()
	var img: Image
	match name:
		"net", "netpile":
			img = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			var base := Color(0.13, 0.15, 0.13, 1.0) if name == "netpile" else Color(0, 0, 0, 0)
			img.fill(base)
			for y in 128:
				for x in 128:
					var a := absf(fposmod(float(x + y), 32.0) - 16.0)
					var b := absf(fposmod(float(x - y), 32.0) - 16.0)
					var d := minf(16.0 - a, 16.0 - b)
					var knot := (16.0 - a) + (16.0 - b) < 5.0
					if d < 1.6 or knot:
						var v := 0.85 + 0.15 * sin(float(x * 7 + y * 3))
						var c := Color(0.36, 0.38, 0.31) * v
						if knot:
							c = c.darkened(0.35)
						if name == "netpile":
							c = c.lerp(Color(0.42, 0.4, 0.3), 0.2)
						c.a = 1.0
						img.set_pixel(x, y, c)
		"window":
			# Dirty glass with a warm room behind: lamp-lit, streaked, a dark frame of grime at the edges.
			img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for y in 64:
				for x in 64:
					var e := minf(minf(x, 63 - x), minf(y, 63 - y)) / 32.0
					var streak := 0.8 + 0.2 * sin(float(x) * 1.7 + r.randf() * 0.4)
					var c := Color(0.95, 0.66, 0.36) * (0.35 + 0.65 * sqrt(e)) * streak
					c.a = 0.0 if e > 0.12 else 1.0    # self-lit but for the grimy rim
					if e <= 0.12:
						c = Color(0.18, 0.15, 0.12)
					img.set_pixel(x, y, c)
		"fishbed":
			img = Image.create(256, 256, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.55, 0.58, 0.6))
			for i in 900:
				img.set_pixel(r.randi() % 256, r.randi() % 256, Color(0.7, 0.74, 0.76))
			for i in 26:
				var cx := r.randf_range(0, 256)
				var cy := r.randf_range(0, 256)
				var ang := r.randf() * TAU
				var ln := r.randf_range(50, 80)
				var dx := Vector2.from_angle(ang)
				var silver := Color(0.5, 0.53, 0.52).lerp(Color(0.32, 0.34, 0.33), r.randf())
				for s in int(ln):
					var t := float(s) / ln
					var half := sin(t * PI) * 9.0 + (6.0 if t > 0.93 else 0.0)
					for o in range(-int(half), int(half) + 1):
						var px := Vector2(cx, cy) + dx * float(s) + dx.orthogonal() * float(o)
						var shade := 1.0 - 0.35 * float(o + half) / (2.0 * half + 1.0)
						var col := silver * shade
						if o < -half * 0.3:
							col = col.darkened(0.3)
						if s == int(ln * 0.12) and absi(o) < 3:
							col = Color(0.05, 0.05, 0.05)
						col.a = 1.0
						img.set_pixel(posmod(int(px.x), 256), posmod(int(px.y), 256), col)
		"photos":
			img = Image.create(256, 128, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.1, 0.09, 0.08))
			for i in 3:
				var x0 := 8 + i * 84
				var y0 := 10 + (i % 2) * 8
				var pw := 72
				var ph := 100
				img.fill_rect(Rect2i(x0, y0, pw, ph), Color(0.72, 0.68, 0.6))
				var tone: Color = [Color(0.46, 0.38, 0.28), Color(0.38, 0.38, 0.36), Color(0.5, 0.42, 0.32)][i]
				img.fill_rect(Rect2i(x0 + 5, y0 + 5, pw - 10, ph - 26), tone)
				# Sea and sky line, and a figure or a boat.
				img.fill_rect(Rect2i(x0 + 5, y0 + 50, pw - 10, ph - 71), tone.darkened(0.25))
				if i == 1:
					img.fill_rect(Rect2i(x0 + 20, y0 + 44, 30, 10), tone.darkened(0.55))
					img.fill_rect(Rect2i(x0 + 33, y0 + 22, 2, 22), tone.darkened(0.55))
				else:
					for fy in 30:
						var hw := 4 if fy < 8 else 8 - fy / 10
						img.fill_rect(Rect2i(x0 + 30 + i * 4 - hw, y0 + 22 + fy, hw * 2, 1), tone.darkened(0.5))
					if i == 2:
						for fy in 22:
							img.fill_rect(Rect2i(x0 + 48 - 3, y0 + 32 + fy, 6, 1), tone.darkened(0.45))
				for k in 160:
					img.set_pixel(x0 + 5 + r.randi() % (pw - 10), y0 + 5 + r.randi() % (ph - 26), tone.lightened(0.25))
		"radio":
			img = Image.create(128, 64, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.24, 0.17, 0.12))
			for y in range(8, 56):
				for x in range(8, 60):
					var g := 0.11 if (x + y) % 4 < 2 else 0.17
					img.set_pixel(x, y, Color(g, g * 0.95, g * 0.9))
			img.fill_rect(Rect2i(68, 10, 52, 26), Color(0.12, 0.1, 0.08))
			for k in 11:
				img.fill_rect(Rect2i(72 + k * 4, 14, 1, 4 + (k % 2) * 3), Color(0.5, 0.45, 0.35))
			for k in 2:
				img.fill_rect(Rect2i(74 + k * 26, 42, 14, 14), Color(0.08, 0.07, 0.06))
				img.fill_rect(Rect2i(79 + k * 26, 44, 3, 6), Color(0.4, 0.38, 0.34))
			for k in 300:
				img.set_pixel(r.randi() % 128, r.randi() % 64, Color(0.3, 0.24, 0.18))
		"dial":
			img = Image.create(32, 16, false, Image.FORMAT_RGBA8)
			for y in 16:
				for x in 32:
					var c := Color(1.0, 0.62, 0.26) * (0.7 + 0.3 * float(y) / 16.0)
					if x % 4 == 0 and y < 6:
						c = Color(0.3, 0.16, 0.06)
					if x == 19:
						c = Color(0.8, 0.12, 0.05)
					c.a = 0.0
					img.set_pixel(x, y, c)
		"tins":
			img = Image.create(256, 64, false, Image.FORMAT_RGBA8)
			var cols := [Color(0.48, 0.36, 0.3), Color(0.34, 0.38, 0.4), Color(0.5, 0.46, 0.34), Color(0.38, 0.32, 0.36)]
			for b in 4:
				img.fill_rect(Rect2i(b * 64, 0, 64, 64), cols[b])
				img.fill_rect(Rect2i(b * 64, 4, 64, 3), cols[b].darkened(0.4))
				img.fill_rect(Rect2i(b * 64, 57, 64, 3), cols[b].darkened(0.4))
				img.fill_rect(Rect2i(b * 64 + 10, 18, 44, 22), Color(0.66, 0.62, 0.54))
				for line in 3:
					var x := b * 64 + 14
					while x < b * 64 + 48:
						var ln := 2 + r.randi() % 5
						img.fill_rect(Rect2i(x, 22 + line * 6, ln, 2), Color(0.18, 0.14, 0.12))
						x += ln + 2
			for k in 900:
				img.set_pixel(r.randi() % 256, r.randi() % 64, Color(0.36, 0.22, 0.14))
		"paper", "chalk":
			img = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			var bg := Color(0.66, 0.63, 0.56) if name == "paper" else Color(0.1, 0.11, 0.1)
			var ink := Color(0.12, 0.12, 0.16) if name == "paper" else Color(0.62, 0.62, 0.58)
			img.fill(bg)
			for k in 600:
				img.set_pixel(r.randi() % 128, r.randi() % 128, bg.darkened(r.randf() * 0.15))
			for line in 9:
				var x := 12
				var y := 14 + line * 12
				var end := 110 - r.randi() % 40
				while x < end:
					var ln := 3 + r.randi() % 9
					for s in ln:
						var yy := y + int(sin(float(x + s) * 1.3) * 2.0)
						img.set_pixel(x + s, yy, ink)
						img.set_pixel(x + s, yy + 1, ink.lerp(bg, 0.5))
					x += ln + 3 + r.randi() % 3
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_paint_cache[name] = tex
	return tex


func _commit() -> void:
	for node in _bins:
		for k: String in _bins[node]:
			var key := k.get_slice("#", 0)
			var t := int(k.get_slice("#", 1))
			if not _mats.has(k):
				var d: Dictionary = _defs[key]
				var m := ShaderMaterial.new()
				m.shader = w.SHADER_CUT if float(d["cut"]) > 0.0 else w.SHADER
				m.set_shader_parameter("albedo_tex", d["tex"])
				m.set_shader_parameter("tint", d["tint"])
				m.set_shader_parameter("emission", d["emission"])
				m.set_shader_parameter("fog_color", w.FOG)
				m.set_shader_parameter("ambient", AMBIENTS[int(k.get_slice("#", 2))])
				if float(d["cut"]) > 0.0:
					m.set_shader_parameter("alpha_cut", d["cut"])
				if float(d["wet"]) > 0.0:
					m.set_shader_parameter("wet", d["wet"])
				_mats[k] = m
			var mi := MeshInstance3D.new()
			mi.mesh = (_bins[node][k] as SurfaceTool).commit()
			mi.material_override = _mats[k]
			if RANGE[t] > 0.0:
				mi.visibility_range_end = RANGE[t]
				mi.visibility_range_end_margin = 20.0
			node.add_child(mi)
	_bins.clear()


# --- build -----------------------------------------------------------------------------------

func build(world) -> void:
	w = world
	island = w.island
	rng.seed = SEED
	_find_kiln()
	root = Node3D.new()
	root.name = "WestShore"
	add_child(root)
	var t0 := atan2(CENTRE_V, -290.0)
	var r0: float = kiln.coast_r(t0) if kiln != null else 290.0
	_ox = cos(t0) * r0
	var a := deg_to_rad(Plan.KILN_ANGLE)
	var ua := Vector3(cos(a), 0.0, sin(a))
	var va := Vector3(-sin(a), 0.0, cos(a))
	root.transform = Transform3D(Basis(va, Vector3.UP, -ua), Plan.kiln_world(_ox, CENTRE_V, 0.0))
	body = StaticBody3D.new()
	body.name = "WestShoreSolid"
	root.add_child(body)
	_cur = root
	_materials()
	_nell_shack()
	_squat()
	_shore()
	_jetty()
	_edge()
	_commit()
	for l in lights:
		island._light(wp(l[0]), l[1], l[2])
	_spots()


func light(_world) -> void:
	var mats: Array = _mats.values()
	island._light_materials(mats, wp(Vector3(0, 0, -4)), 70.0, w.MAX_LIGHTS)


## Indoors (sites.gd `covers` -> world.gd `indoors`): no rain drawn, the home music. Nell's room and the squat.
func covers(p: Vector3) -> bool:
	if root == null:
		return false
	var q := root.transform.affine_inverse() * p
	if q.y < -0.5 or q.y > 3.0:
		return false
	return (q.x > -10.35 and q.x < -5.65 and q.z > -3.35 and q.z < 0.75 and q.y > FY - 0.3) \
		or (q.x > -5.55 and q.x < -2.25 and q.z > -3.35 and q.z < -0.05)


func map_marks() -> Array:
	return [{"name": "WEST SHORE", "pos": wp(Vector3(-4.0, 0.0, -3.0))}]


func _spots() -> void:
	spots = {
		"nell_shack": _spot(Vector3(-8.3, FY, -0.3), Vector2(0, 1)),       # Nell at her mending bench, facing the window
		"squat": _spot(Vector3(-3.4, SQ_Y, -2.2), Vector2(0, -1)),          # inside the squat, facing out of the doorway
		"squat_bed": _spot(Vector3(-4.3, SQ_Y, -1.5), Vector2(1, -0.3)),    # where the player wakes (NEW GAME): standing beside the mattress, facing into the room
		"shore_nets": _spot(Vector3(2.6, 0.04, -4.6), Vector2(0, 1)),       # at the drying racks, facing the sea
		"jetty_end": _spot(Vector3(JX, JY, JLEN - 0.6), Vector2(0, 1)),     # the end of the jetty, looking out
		"nell_cot": _spot(Vector3(-9.85, FY + 0.5, -0.4), Vector2(0, -1)),  # lying on Nell's cot (head at the sea wall)
		"nell_stove": _spot(Vector3(-9.2, FY, -2.2), Vector2(-0.6, -1)),    # at Nell's stove
		"nell_door": _spot(Vector3(-6.6, 0.04, -4.6), Vector2(0, -1)),     # outside Nell's door, on the step
		"brazier": _spot(Vector3(6.3, 0.04, -6.1), Vector2(0.5, 1)),       # standing at the brazier
		"gutting_table": _spot(Vector3(9.4, 0.04, -4.1), Vector2(0, 1)),   # working at the gutting table
		"boat": _spot(Vector3(4.2, 0.04, -2.4), Vector2(0.4, 1)),          # beside Nell's skiff
	}


# --- Nell's shack --------------------------------------------------------------------------------

## Nell's shack: x -10.4..-5.6, z -3.4 (inland, door) .. 0.8 (sea, window), floor FY on blocks and stilts.
func _nell_shack() -> void:
	var x0 := -10.4
	var x1 := -5.6
	var z0 := -3.4
	var z1 := 0.8
	var th := 0.1
	var top_in := FY + 2.05     # the roof is low inland (the gutter and the rain barrel) ...
	var top_sea := FY + 2.5     # ... and high over the sea
	var top_at := func(z: float) -> float: return lerpf(top_in, top_sea, (z - z0) / (z1 - z0))
	var door_x := -6.75         # the door's centre
	var dw := 0.82
	# Floor: planks on joists on blocks (inland) and timber stilts down the bank (seaward).
	tier = FAR
	zone = IN
	_box("floor", Vector3((x0 + x1) / 2.0, FY - 0.04, (z0 + z1) / 2.0), Vector3(x1 - x0 - th * 2.0, 0.08, z1 - z0 - th * 2.0), 0.0, false, 2.4, 0.6)
	zone = OUT
	solid(Vector3((x0 + x1) / 2.0, FY - 0.06, (z0 + z1) / 2.0), Basis.IDENTITY, Vector3(x1 - x0, 0.12, z1 - z0))
	for i in 5:
		var x := lerpf(x0 + 0.1, x1 - 0.1, float(i) / 4.0)
		_box("pile", Vector3(x, FY - 0.17, (z0 + z1) / 2.0), Vector3(0.1, 0.14, z1 - z0 + 0.1))
	_box("pile", Vector3((x0 + x1) / 2.0, FY - 0.29, z0 + 0.05), Vector3(x1 - x0 + 0.1, 0.1, 0.12))
	_box("pile", Vector3((x0 + x1) / 2.0, FY - 0.29, z1 - 0.05), Vector3(x1 - x0 + 0.1, 0.1, 0.12))
	for x in [x0 + 0.15, (x0 + x1) / 2.0, x1 - 0.15]:
		for z in [z0 + 0.15, z0 + 1.6]:
			_box("concrete", Vector3(x + _jit(x, z) * 0.05, 0.1, z), Vector3(0.4, 0.22, 0.3), _jit(z, x) * 0.15)
		for z in [z1 - 0.12, z1 - 1.2]:
			var cz := coast_z(x)
			var foot := -1.4 if z > cz else 0.0
			_box("pile", Vector3(x, (FY - 0.34 + foot) / 2.0, z), Vector3(0.14, FY - 0.34 - foot, 0.14))
			if z > cz:
				_beam("pile", Vector3(x, foot + 0.3, z), Vector3(x + (0.6 if x < -8.0 else -0.6), FY - 0.36, z), 0.08)
	# Walls: corrugated outside, ply lining inside.
	_wall("corr", "ply", "timber", Vector2(x0, z0), Vector2(x1, z0), FY - 0.36, top_in, top_in, Vector2(0, -1), th,
		[[door_x - dw / 2.0 - x0, door_x + dw / 2.0 - x0, FY, FY + 1.9]])
	_wall("corr_rust", "ply", "timber", Vector2(x1, z1), Vector2(x0, z1), FY - 0.36, top_sea, top_sea, Vector2(0, 1), th,
		[[1.6, 2.9, FY + 0.95, FY + 1.75]])
	_wall("corr", "ply", "timber", Vector2(x0, z1), Vector2(x0, z0), FY - 0.36, top_sea, top_in, Vector2(-1, 0), th, [])
	_wall("corr", "ply", "timber", Vector2(x1, z0), Vector2(x1, z1), FY - 0.36, top_in, top_sea, Vector2(1, 0), th, [])
	for s in [[Vector3(x0, 0, (z0 + z1) / 2.0), Vector3(0.12, 0, z1 - z0)], [Vector3(x1, 0, (z0 + z1) / 2.0), Vector3(0.12, 0, z1 - z0)],
			[Vector3((x0 + x1) / 2.0, 0, z1), Vector3(x1 - x0, 0, 0.12)]]:
		solid(s[0] + Vector3(0, FY + 1.2, 0), Basis.IDENTITY, s[1] + Vector3(0, 2.4, 0))
	var left := door_x - dw / 2.0 - x0
	solid(Vector3(x0 + left / 2.0, FY + 1.2, z0), Basis.IDENTITY, Vector3(left, 2.4, 0.12))
	var right := x1 - (door_x + dw / 2.0)
	solid(Vector3(x1 - right / 2.0, FY + 1.2, z0), Basis.IDENTITY, Vector3(right, 2.4, 0.12))
	solid(Vector3(door_x, FY + 2.1, z0), Basis.IDENTITY, Vector3(dw, 0.4, 0.12))
	# Corner battens and a trim line where sheets lap.
	for c in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		var top: float = top_at.call(c.y)
		_box("timber", Vector3(c.x, (FY - 0.36 + top) / 2.0, c.y), Vector3(0.14, top - FY + 0.36, 0.14))
	_box("timber", Vector3((x0 + x1) / 2.0, FY + 0.92, z0 - 0.02), Vector3(x1 - x0, 0.05, 0.03))
	# Roof: corrugated sheets on rafters, an overhang all round, one rusty patch, a tarp weighed down with tyres.
	var slope := atan2(top_sea - top_in, z1 - z0)
	var rb := Basis(Vector3.RIGHT, -slope)
	var rlen := (z1 - z0) / cos(slope) + 0.7
	var rmid := Vector3((x0 + x1) / 2.0, (top_in + top_sea) / 2.0 + 0.05, (z0 + z1) / 2.0)
	_part("corr", rmid, rb, Vector3(x1 - x0 + 0.6, 0.04, rlen), 2.0, 0.6)
	_part("corr_rust", rmid + rb * Vector3(-1.1, 0.03, 0.5), rb, Vector3(1.4, 0.03, rlen * 0.55), 2.0, 0.6)
	for i in 4:
		var x := lerpf(x0 + 0.3, x1 - 0.3, float(i) / 3.0)
		zone = IN
		_part("timber", Vector3(x, (top_in + top_sea) / 2.0 - 0.07, (z0 + z1) / 2.0), rb, Vector3(0.07, 0.1, z1 - z0), 1.0, 0.6)
		zone = OUT
	var tarp_c := rmid + rb * Vector3(0.9, 0.06, -0.2)
	_part("tarp", tarp_c, rb * Basis(Vector3.UP, 0.08), Vector3(2.6, 0.02, 2.9), 1.5, 0.6)
	_drape("tarp", tarp_c + rb * Vector3(-1.3, 0, -1.45), tarp_c + rb * Vector3(-1.3, 0, 1.45), 0.55, 0.05, 0.03, 7)
	for p in [Vector3(-1.0, 0.0, -1.0), Vector3(0.6, 0.0, 0.3), Vector3(-0.3, 0.0, 1.1)]:
		_lathe("dark", tarp_c + rb * p, [Vector2(0.28, 0.0), Vector2(0.32, 0.06), Vector2(0.28, 0.14), Vector2(0.16, 0.14), Vector2(0.14, 0.06)], 10, false)
	# Gutter on the inland eave down to the rain barrel; the flue.
	var eave := Vector3(0, top_in - 0.02, z0 - 0.38)
	_pipe("rust", Vector3(x0 - 0.25, eave.y, eave.z), Vector3(x1 + 0.2, eave.y + 0.04, eave.z), 0.06)
	_pipe("rust", Vector3(x0 + 0.35, eave.y, eave.z), Vector3(x0 + 0.35, 0.95, -3.95), 0.04)
	_lathe("rust", Vector3(x0 + 0.4, 0.04, -4.05), [Vector2(0.3, 0.0), Vector2(0.34, 0.45), Vector2(0.3, 0.9), Vector2(0.29, 0.9)], 12, false, 0.0, false)
	_lathe("water", Vector3(x0 + 0.4, 0.82, -4.05), [Vector2(0.29, 0.0)], 12, false)
	_quad_disc("water", Vector3(x0 + 0.4, 0.84, -4.05), 0.29)
	_lathe("dark", Vector3(x0 + 0.4, 0.04, -4.05), [Vector2(0.345, 0.2), Vector2(0.355, 0.24), Vector2(0.345, 0.28)], 12, false)
	_lathe("dark", Vector3(x0 + 0.4, 0.04, -4.05), [Vector2(0.345, 0.62), Vector2(0.355, 0.66), Vector2(0.345, 0.7)], 12, false)
	solid(Vector3(x0 + 0.4, 0.5, -4.05), Basis.IDENTITY, Vector3(0.6, 0.9, 0.6))
	_use_box(Vector3(x0 + 0.4, 0.6, -4.05), Vector3(0.7, 1.0, 0.7), "use",
		func() -> String: return "%s: Splash your face (rain barrel)" % _k(),
		func() -> void: Game.message.emit("Rainwater, cold enough to wake you up. It tastes of the roof."))
	# The door: steps, a frame, and a ledged-and-braced plank leaf on a hinge.
	_door(door_x, z0, dw)
	# A hand-painted plate by the door and an old buoy hung as a sign.
	_box("timber", Vector3(door_x + 0.75, FY + 1.5, z0 - 0.04), Vector3(0.4, 0.22, 0.03))
	_ball("float", Vector3(door_x - 0.7, FY + 1.75, z0 - 0.2), 0.16, 1.0, 10)
	_rope("rope", Vector3(door_x - 0.7, top_in - 0.1, z0 - 0.3), Vector3(door_x - 0.7, FY + 1.9, z0 - 0.2), 0.0, 0.015, 1)
	_window(x1 - 1.6, x1 - 2.9, z1, FY + 0.95, FY + 1.75)
	_nell_room(x0, x1, z0, z1, door_x)


## A hashed wobble in -1..1 for small irregularities.
func _jit(a: float, b: float) -> float:
	return float(hash(Vector2i(roundi(a * 37.0), roundi(b * 53.0))) % 2001) / 1000.0 - 1.0


func _quad_disc(key: String, c: Vector3, r: float) -> void:
	var st := batch(key, c)
	for k in 12:
		var a0 := TAU * float(k) / 12.0
		var a1 := TAU * float(k + 1) / 12.0
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		tri(st, c, p0, p1, Vector2(c.x, c.z), Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector3.UP)


func _k() -> String:
	return Game.prompt_key("interact")


## An invisible usable body (collision layer 2: the player's ray finds it, his body walks through).
func _use_box(c: Vector3, size: Vector3, tip: String, prompt: Callable, action: Callable, parent: Node3D = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = c
	(parent if parent != null else root).add_child(b)
	b.set_meta("tip", tip)
	b.set_meta("prompt", prompt)
	b.set_meta("action", action)
	return b


func _door(cx: float, z0: float, dw: float) -> void:
	tier = FAR
	zone = OUT
	# Two timber steps up to the sill, a pallet landing; the collision is one ramp.
	_box("timber", Vector3(cx, 0.1, z0 - 0.95), Vector3(1.1, 0.12, 0.45), 0.0, false, 1.0)
	_box("timber", Vector3(cx, 0.28, z0 - 0.55), Vector3(1.1, 0.1, 0.4), 0.0, false, 1.0)
	for x in [cx - 0.5, cx + 0.5]:
		_box("pile", Vector3(x, 0.15, z0 - 0.75), Vector3(0.08, 0.26, 0.8))
	var ang := atan2(FY - 0.04, 1.3)
	var rb := Basis(Vector3.RIGHT, -ang)
	solid(Vector3(cx, (FY + 0.04) / 2.0 - 0.05, z0 - 0.65), rb, Vector3(1.1, 0.1, 1.38))
	# Frame.
	var fy := FY
	for s in [-1.0, 1.0]:
		_box("timber", Vector3(cx + s * (dw / 2.0 + 0.04), fy + 0.97, z0 - 0.02), Vector3(0.08, 1.94, 0.16))
	_box("timber", Vector3(cx, fy + 1.94, z0 - 0.02), Vector3(dw + 0.16, 0.08, 0.16))
	_box("timber", Vector3(cx, fy + 0.01, z0 - 0.02), Vector3(dw + 0.16, 0.03, 0.2))
	# The leaf, built in its own pivot at the hinge (left side seen from outside), opening inwards.
	door_pivot = Node3D.new()
	door_pivot.name = "NellDoor"
	door_pivot.position = Vector3(cx - dw / 2.0 + 0.01, fy + 0.02, z0 - 0.03)
	root.add_child(door_pivot)
	var prev := _cur
	_cur = door_pivot
	var lw := dw - 0.03
	for i in 5:
		var pw := lw / 5.0
		_box("timber", Vector3(pw * (float(i) + 0.5), 0.93, 0.0), Vector3(pw - 0.012, 1.86 - 0.02 * float(i % 2), 0.035), 0.0, false, 1.0)
	for y in [0.25, 1.6]:
		_box("ply", Vector3(lw / 2.0, y, 0.035), Vector3(lw - 0.08, 0.12, 0.03), 0.0, false, 1.0)
	var brace := Vector3(lw - 0.06, 1.35, 0.0) - Vector3(0.06, 0.25, 0.0)
	_part("ply", Vector3(lw / 2.0, 0.925, 0.035), Basis(Vector3.BACK, atan2(brace.y, brace.x)), Vector3(brace.length(), 0.1, 0.03), 1.0)
	for y in [0.25, 1.6]:
		_box("rust", Vector3(0.12, y, -0.025), Vector3(0.24, 0.05, 0.012))
	_lathe("rust", Vector3(lw - 0.1, 0.95, -0.02), [Vector2(0.025, 0.0), Vector2(0.025, 0.07)], 6)
	_box("rust", Vector3(lw - 0.1, 1.0, -0.04), Vector3(0.03, 0.12, 0.03))
	_cur = prev
	var db := StaticBody3D.new()
	db.collision_layer = 3
	var shape := BoxShape3D.new()
	shape.size = Vector3(lw, 1.86, 0.06)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	db.add_child(cs)
	db.position = Vector3(lw / 2.0, 0.93, 0.0)
	door_pivot.add_child(db)
	db.set_meta("tip", "use")
	db.set_meta("prompt", func() -> String: return "%s: %s the door" % [_k(), "Close" if door_open else "Open"])
	db.set_meta("action", toggle_door)


func toggle_door() -> void:
	door_open = not door_open
	var tw := create_tween()
	tw.tween_property(door_pivot, "rotation:y", -1.75 if door_open else 0.0, 0.6).set_trans(Tween.TRANS_SINE)


## The sea-facing window: frame, sill, a mullion, warm dirty glass seen from outside, dark glass from inside.
func _window(xa: float, xb: float, z: float, y0: float, y1: float) -> void:
	var lo := minf(xa, xb)
	var hi := maxf(xa, xb)
	tier = FAR
	zone = OUT
	_box("timber", Vector3((lo + hi) / 2.0, y0 - 0.03, z + 0.06), Vector3(hi - lo + 0.24, 0.05, 0.16))
	_box("timber", Vector3((lo + hi) / 2.0, y1 + 0.03, z + 0.03), Vector3(hi - lo + 0.16, 0.06, 0.1))
	for x in [lo - 0.03, hi + 0.03, (lo + hi) / 2.0]:
		_box("timber", Vector3(x, (y0 + y1) / 2.0, z - 0.05), Vector3(0.05, y1 - y0, 0.1))
	_box("timber", Vector3((lo + hi) / 2.0, (y0 + y1) / 2.0 + 0.05, z - 0.05), Vector3(hi - lo, 0.04, 0.08))
	_quad("window_lit", Vector3(lo, y0, z - 0.04), Vector3(hi, y0, z - 0.04), Vector3(hi, y1, z - 0.04), Vector3(lo, y1, z - 0.04), Vector3.BACK)
	zone = IN
	_quad("glass", Vector3(lo, y0, z - 0.06), Vector3(hi, y0, z - 0.06), Vector3(hi, y1, z - 0.06), Vector3(lo, y1, z - 0.06), Vector3.FORWARD, 0.6)
	zone = OUT


func _nell_room(x0: float, x1: float, z0: float, z1: float, door_x: float) -> void:
	zone = IN
	tier = NEAR
	var f := FY
	# The cot along the west wall: steel frame, thin mattress, a heavy blanket, a pillow, an oilskin over the foot.
	var cx := x0 + 0.55
	var cz0 := -1.6
	var cz1 := 0.55
	for z in [cz0, cz1]:
		for x in [cx - 0.38, cx + 0.38]:
			_box("iron", Vector3(x, f + 0.2, z), Vector3(0.04, 0.4, 0.04))
	for x in [cx - 0.38, cx + 0.38]:
		_pipe("iron", Vector3(x, f + 0.38, cz0), Vector3(x, f + 0.38, cz1), 0.02)
	_pipe("iron", Vector3(cx - 0.38, f + 0.62, cz1), Vector3(cx + 0.38, f + 0.62, cz1), 0.02)
	_box("iron", Vector3(cx - 0.38, f + 0.5, cz1), Vector3(0.04, 0.25, 0.04))
	_box("iron", Vector3(cx + 0.38, f + 0.5, cz1), Vector3(0.04, 0.25, 0.04))
	_box("mattress", Vector3(cx, f + 0.44, (cz0 + cz1) / 2.0), Vector3(0.74, 0.1, cz1 - cz0 - 0.06), 0.0, false, 0.6, 0.4)
	_mound("blanket", Vector3(cx, f + 0.48, (cz0 + cz1) / 2.0 - 0.25), 0.42, 0.75, 0.12, 4, 0.0, 0.5)
	_mound("mattress", Vector3(cx, f + 0.49, cz1 - 0.28), 0.3, 0.16, 0.1, 9, 0.1, 0.4)
	_mound("oilskin", Vector3(cx + 0.05, f + 0.5, cz0 + 0.25), 0.32, 0.2, 0.08, 2, 0.4, 0.5)
	solid(Vector3(cx, f + 0.25, (cz0 + cz1) / 2.0), Basis.IDENTITY, Vector3(0.85, 0.5, cz1 - cz0))
	# Photos and keepsakes over the cot: three prints on a board, a shell, a medal on a ribbon.
	_quad("photos", Vector3(x0 + 0.11, f + 1.15, -0.2), Vector3(x0 + 0.11, f + 1.15, -1.0), Vector3(x0 + 0.11, f + 1.55, -1.0),
		Vector3(x0 + 0.11, f + 1.55, -0.2), Vector3.RIGHT)
	_box("timber", Vector3(x0 + 0.105, f + 1.12, -0.6), Vector3(0.02, 0.03, 0.86))
	_lathe("enamel", Vector3(x0 + 0.2, f + 1.62, -0.35), [Vector2(0.05, 0.0), Vector2(0.03, 0.06), Vector2(0.0, 0.09)], 6)
	_lathe("float2", Vector3(x0 + 0.22, f + 1.62, -0.8), [Vector2(0.03, 0.0), Vector2(0.045, 0.06), Vector2(0.02, 0.16), Vector2(0.012, 0.2)], 8)
	# The stove in the inland west corner: a cast-iron box on legs, a flue through the roof, the pot, the kettle, a
	# tin splashback, a box of driftwood.
	var sx := x0 + 0.55
	var sz := z0 + 0.5
	for dx in [-0.22, 0.22]:
		for dz in [-0.18, 0.18]:
			_box("iron", Vector3(sx + dx, f + 0.08, sz + dz), Vector3(0.05, 0.16, 0.05))
	_box("iron", Vector3(sx, f + 0.4, sz), Vector3(0.56, 0.48, 0.46), 0.0, false, 0.6, 0.3)
	_box("iron", Vector3(sx, f + 0.66, sz), Vector3(0.62, 0.04, 0.52), 0.0, false, 0.6, 0.3)
	_box("coal", Vector3(sx + 0.1, f + 0.3, sz + 0.235), Vector3(0.22, 0.12, 0.01))
	_box("iron", Vector3(sx + 0.1, f + 0.42, sz + 0.24), Vector3(0.24, 0.07, 0.012))
	_pipe("iron", Vector3(sx - 0.1, f + 0.68, sz - 0.1), Vector3(sx - 0.1, f + 1.75, sz - 0.1), 0.06, 8)
	_pipe("iron", Vector3(sx - 0.1, f + 1.75, sz - 0.1), Vector3(sx - 0.1, FY + 2.9, sz - 0.1), 0.06, 8)
	_lathe("enamel", Vector3(sx + 0.1, f + 0.68, sz + 0.05), [Vector2(0.13, 0.0), Vector2(0.15, 0.02), Vector2(0.15, 0.17), Vector2(0.16, 0.18), Vector2(0.155, 0.19)], 12)
	_lathe("dark", Vector3(sx + 0.1, f + 0.87, sz + 0.05), [Vector2(0.15, 0.0), Vector2(0.06, 0.03), Vector2(0.02, 0.05), Vector2(0.0, 0.06)], 12, false)
	_pipe("enamel", Vector3(sx + 0.26, f + 0.82, sz + 0.05), Vector3(sx + 0.36, f + 0.84, sz + 0.05), 0.012, 4)
	_pipe("enamel", Vector3(sx - 0.06, f + 0.82, sz + 0.05), Vector3(sx - 0.16, f + 0.84, sz + 0.05), 0.012, 4)
	_lathe("iron", Vector3(sx - 0.15, f + 0.68, sz + 0.12), [Vector2(0.09, 0.0), Vector2(0.1, 0.06), Vector2(0.07, 0.15), Vector2(0.03, 0.17), Vector2(0.02, 0.19)], 8)
	_pipe("iron", Vector3(sx - 0.07, f + 0.75, sz + 0.12), Vector3(sx + 0.0, f + 0.82, sz + 0.12), 0.012, 4)
	_quad("rust", Vector3(x0 + 0.12, f + 0.2, sz - 0.4), Vector3(x0 + 0.12, f + 0.2, sz + 0.4), Vector3(x0 + 0.12, f + 1.3, sz + 0.4),
		Vector3(x0 + 0.12, f + 1.3, sz - 0.4), Vector3.RIGHT, 0.8)
	_box("crate", Vector3(sx + 0.62, f + 0.17, sz - 0.05), Vector3(0.42, 0.34, 0.36), 0.15, false, 0.5)
	for i in 5:
		var a := float(i) * 0.7
		_pipe("pile", Vector3(sx + 0.5 + cos(a) * 0.1, f + 0.32, sz - 0.2), Vector3(sx + 0.7 - cos(a) * 0.08, f + 0.4 + float(i % 2) * 0.05, sz + 0.12), 0.035, 5)
	solid(Vector3(sx, f + 0.4, sz), Basis.IDENTITY, Vector3(0.62, 0.8, 0.52))
	var stove := _use_box(Vector3(sx, f + 0.8, sz), Vector3(0.7, 0.5, 0.6), "food",
		func() -> String: return "%s: A bowl from Nell's pot (%d cr)" % [_k(), NELL_FOOD], eat_nell)
	stove.set_meta("gesture", "eat")
	stove.set_meta("gesture_time", 4.0)
	# The mending bench under the window: a heavy table, a heap of net with its needle and floats, a stool.
	var bx := -8.3
	var bz := z1 - 0.42
	_box("timber", Vector3(bx, f + 0.74, bz), Vector3(1.7, 0.06, 0.6), 0.0, false, 1.0)
	for dx in [-0.78, 0.78]:
		for dz in [-0.24, 0.24]:
			_box("timber", Vector3(bx + dx, f + 0.36, bz + dz), Vector3(0.07, 0.72, 0.07))
	_box("timber", Vector3(bx, f + 0.18, bz), Vector3(1.56, 0.04, 0.5))
	_mound("netpile", Vector3(bx - 0.25, f + 0.77, bz + 0.02), 0.45, 0.24, 0.14, 5, 0.2, 0.3)
	_drape("net", Vector3(bx + 0.2, f + 0.78, bz - 0.3), Vector3(bx + 0.75, f + 0.78, bz - 0.3), 0.5, 0.03, 0.03, 2, 0.3)
	_box("timber", Vector3(bx + 0.35, f + 0.785, bz + 0.12), Vector3(0.18, 0.01, 0.03), 0.4)
	for i in 3:
		_ball("float", Vector3(bx + 0.55 + float(i) * 0.1, f + 0.82, bz + 0.15 - float(i) * 0.04), 0.05, 0.8, 8)
	_lathe("jar", Vector3(bx - 0.62, f + 0.77, bz + 0.15), [Vector2(0.04, 0.0), Vector2(0.045, 0.1), Vector2(0.03, 0.12)], 8)
	_box("dark", Vector3(bx + 0.05, f + 0.775, bz + 0.18), Vector3(0.14, 0.02, 0.08), 0.3)
	_box("float2", Vector3(bx + 0.05, f + 0.788, bz + 0.18), Vector3(0.05, 0.01, 0.12), 0.3)
	_lathe("timber", Vector3(bx, f, bz - 0.75), [Vector2(0.17, 0.42), Vector2(0.17, 0.46)], 10)
	for k in 3:
		var a := TAU * float(k) / 3.0
		_beam("timber", Vector3(bx + cos(a) * 0.13, f + 0.42, bz - 0.75 + sin(a) * 0.13), Vector3(bx + cos(a) * 0.2, f, bz - 0.75 + sin(a) * 0.2), 0.035)
	solid(Vector3(bx, f + 0.4, bz), Basis.IDENTITY, Vector3(1.7, 0.8, 0.6))
	var stool := _use_box(Vector3(bx, f + 0.4, bz - 0.75), Vector3(0.45, 0.6, 0.45), "use",
		func() -> String: return "%s: Sit at the mending bench" % _k(),
		func() -> void: sit(Vector3(bx, f + 0.46, bz - 0.72), Vector2(0, 1), "Nets to mend, a needle, the sea in the dark window."))
	stool.name = "NellStool"
	# Shelves on the east wall (the squat's side): jars, tins, a bottle, the radio.
	var shx := x1 - 0.12
	for y in [1.0, 1.42, 1.84]:
		_box("timber", Vector3(shx - 0.15, f + y, -1.6), Vector3(0.3, 0.03, 1.7), 0.0, false, 1.0)
		for z in [-2.35, -0.85]:
			_part("timber", Vector3(shx - 0.08, f + y - 0.1, z), Basis(Vector3.RIGHT, 0.0) * Basis(Vector3.BACK, 0.8), Vector3(0.18, 0.03, 0.03))
	var srng := RandomNumberGenerator.new()
	srng.seed = SEED + 7
	for y in [1.0, 1.42, 1.84]:
		var z := -2.35
		while z < -0.95:
			var kind := srng.randi() % 4
			var px := shx - 0.15 + srng.randf_range(-0.05, 0.05)
			if y == 1.0 and z > -1.6 and z < -0.95:
				z += 0.1
				continue
			if kind == 0:
				var h := srng.randf_range(0.12, 0.2)
				_lathe("jar", Vector3(px, f + y + 0.015, z), [Vector2(0.05, 0.0), Vector2(0.055, h * 0.8), Vector2(0.04, h), Vector2(0.042, h + 0.02)], 8)
				z += 0.13
			elif kind == 1:
				var h2 := srng.randf_range(0.08, 0.14)
				Props.cyl(self, "tins", Vector3(px, f + y + 0.015, z), 0.04, h2, 8, tier, 0.0, h2, "metal")
				z += 0.1
			elif kind == 2:
				_lathe("glass", Vector3(px, f + y + 0.015, z), [Vector2(0.035, 0.0), Vector2(0.036, 0.18), Vector2(0.012, 0.24), Vector2(0.012, 0.29)], 8)
				z += 0.09
			else:
				_box("crate", Vector3(px, f + y + 0.07, z + 0.05), Vector3(0.2, 0.12, 0.16), srng.randf_range(-0.2, 0.2), false, 0.4)
				z += 0.22
	# The radio on the bottom shelf: a wooden case, a grille, a dial that lights when it is on, an aerial.
	var rp := Vector3(shx - 0.17, f + 1.015, -1.3)
	_box("ply", rp + Vector3(0, 0.11, 0), Vector3(0.18, 0.22, 0.36), 0.0, false, 0.5)
	_quad("radio", rp + Vector3(-0.091, 0.015, -0.17), rp + Vector3(-0.091, 0.015, 0.17), rp + Vector3(-0.091, 0.205, 0.17),
		rp + Vector3(-0.091, 0.205, -0.17), Vector3.LEFT)
	_pipe("metal", rp + Vector3(0.0, 0.22, 0.13), rp + Vector3(-0.1, 0.62, 0.22), 0.004, 4)
	radio_glow = Node3D.new()
	radio_glow.name = "RadioDial"
	root.add_child(radio_glow)
	var prev := _cur
	_cur = radio_glow
	_quad("dial", rp + Vector3(-0.093, 0.1, 0.012), rp + Vector3(-0.093, 0.1, 0.15), rp + Vector3(-0.093, 0.175, 0.15),
		rp + Vector3(-0.093, 0.175, 0.012), Vector3.LEFT)
	_cur = prev
	_use_box(rp + Vector3(0, 0.12, 0), Vector3(0.3, 0.3, 0.45), "use",
		func() -> String: return "%s: Switch the radio %s" % [_k(), "off" if radio_on else "on"], toggle_radio)
	# Nets and floats hung on the inland wall between the stove and the door; an oilskin and boots by the door.
	_drape("net", Vector3(x0 + 1.25, f + 1.85, z0 + 0.14), Vector3(door_x - 0.6, f + 1.8, z0 + 0.14), 1.35, 0.08, 0.04, 11)
	for i in 6:
		var t := float(i) / 5.0
		var p := Vector3(lerpf(x0 + 1.3, door_x - 0.65, t), f + 1.86 - 0.32 * t * (1.0 - t), z0 + 0.2)
		_ball("float" if i % 2 == 0 else "float2", p, 0.07, 0.85, 8)
	for i in 3:
		_box("timber", Vector3(lerpf(x0 + 1.25, door_x - 0.6, float(i) / 2.0), f + 1.88, z0 + 0.13), Vector3(0.03, 0.03, 0.08))
	_box("timber", Vector3(door_x + 0.62, f + 1.6, z0 + 0.13), Vector3(0.03, 0.03, 0.1))
	_drape("oilskin", Vector3(door_x + 0.45, f + 1.6, z0 + 0.2), Vector3(door_x + 0.8, f + 1.6, z0 + 0.2), 0.95, 0.0, 0.04, 6, 0.8)
	for dx in [0.0, 0.18]:
		_box("dark", Vector3(door_x + 0.55 + dx, f + 0.17, z0 + 0.3), Vector3(0.13, 0.34, 0.12), 0.1)
		_box("dark", Vector3(door_x + 0.55 + dx, f + 0.04, z0 + 0.4), Vector3(0.12, 0.08, 0.2), 0.1)
	# A rag rug, a bucket, a chalked tally board of the week's catch and what she is owed (readable).
	_box("blanket2", Vector3(-8.2, f + 0.006, -1.3), Vector3(1.4, 0.012, 0.9), 0.06, false, 0.6)
	_lathe("metal", Vector3(x1 - 0.45, f, z1 - 0.35), [Vector2(0.13, 0.0), Vector2(0.16, 0.26), Vector2(0.165, 0.27)], 10, false)
	_lathe("dark", Vector3(x1 - 0.45, f + 0.005, z1 - 0.35), [Vector2(0.13, 0.0)], 10)
	_quad("chalk", Vector3(x1 - 0.12, f + 1.0, -0.2), Vector3(x1 - 0.12, f + 1.0, 0.45), Vector3(x1 - 0.12, f + 1.6, 0.45),
		Vector3(x1 - 0.12, f + 1.6, -0.2), Vector3.LEFT)
	_use_box(Vector3(x1 - 0.2, f + 1.3, 0.12), Vector3(0.2, 0.7, 0.75), "use",
		func() -> String: return "%s: Read the chalk board" % _k(),
		func() -> void: Game.message.emit("MULLET 6. EEL 9. CRAB 4 A DOZEN.  TALLY OWES 30.  GUS - TUES.  KID - FEED HIM."))
	# The hurricane lamp hung from a rafter: the room's warm light.
	var lp := Vector3(-8.0, FY + 1.85, -1.1)
	_rope("wire", Vector3(lp.x, FY + 2.3, lp.z), lp + Vector3(0, 0.3, 0), 0.0, 0.012, 1)
	_lathe("rust", lp, [Vector2(0.08, 0.0), Vector2(0.09, 0.04), Vector2(0.05, 0.05)], 8, false)
	_lathe("lampglass", lp + Vector3(0, 0.05, 0), [Vector2(0.05, 0.0), Vector2(0.065, 0.08), Vector2(0.04, 0.17)], 8, false)
	_lathe("rust", lp + Vector3(0, 0.22, 0), [Vector2(0.06, 0.0), Vector2(0.03, 0.06), Vector2(0.01, 0.1)], 8)
	for k in 2:
		var a := PI * float(k)
		_pipe("rust", lp + Vector3(cos(a) * 0.09, 0.03, sin(a) * 0.09), lp + Vector3(cos(a) * 0.06, 0.23, sin(a) * 0.06), 0.006, 3)
	lights.append([lp + Vector3(0, 0.1, 0), WARM, 0.9])
	lights.append([Vector3(-8.0, FY + 1.2, z1 + 0.6), WARM, 0.22])   # the window's spill on the bank
	tier = FAR
	zone = OUT


# --- the squat ---------------------------------------------------------------------------------

## The player's squat: a lean-to against Nell's east wall, x -5.6..-2.2, z -3.4..0, pallets for a floor.
func _squat() -> void:
	var x0 := -5.6
	var x1 := -2.2
	var z0 := -3.4
	var z1 := 0.0
	var top_hi := 2.4
	var top_lo := 1.95
	var top_at := func(x: float) -> float: return lerpf(top_hi, top_lo, (x - x0) / (x1 - x0))
	tier = FAR
	zone = IN
	# Pallets on the ground, cardboard over the gaps.
	for i in 3:
		for j in 3:
			var pc := Vector3(x0 + 0.62 + float(i) * 1.08, 0.0, z0 + 0.6 + float(j) * 1.12)
			if pc.x > x1 - 0.3 or pc.z > z1 - 0.3:
				continue
			var yaw := _jit(pc.x, pc.z) * 0.04
			for k in 5:
				_box("timber", pc + Vector3(-0.42 + float(k) * 0.21, SQ_Y - 0.012, 0), Vector3(0.15, 0.024, 1.06), yaw, false, 1.0)
			for k in 3:
				_box("pile", pc + Vector3(0, 0.07, -0.45 + float(k) * 0.45), Vector3(1.02, 0.1, 0.09), yaw)
	_box("crate", Vector3(-4.1, SQ_Y + 0.002, -2.3), Vector3(0.9, 0.006, 0.7), 0.3, false, 1.0)
	zone = OUT
	solid(Vector3((x0 + x1) / 2.0, SQ_Y / 2.0, (z0 + z1) / 2.0), Basis.IDENTITY, Vector3(x1 - x0, SQ_Y, z1 - z0))
	solid(Vector3(-3.8, SQ_Y / 2.0 - 0.04, z0 - 0.3), Basis(Vector3.RIGHT, -atan2(SQ_Y, 0.7)), Vector3(1.2, 0.08, 0.75))
	# Walls: scrap sheets, each its own size and lean. East: corrugated low, ply high with a scratched plastic window.
	zone = OUT
	for s in [[x1, z0 + 0.0, z0 + 1.7, "corr_rust"], [x1 + 0.02, z0 + 1.6, z1, "corr"]]:
		var za: float = s[1]
		var zb: float = s[2]
		_box(s[3], Vector3(s[0], 0.55, (za + zb) / 2.0), Vector3(0.03, 1.1, zb - za), 0.0, false, 2.0, 0.5)
	_box("ply", Vector3(x1 - 0.01, 1.5, z0 + 0.8), Vector3(0.03, 0.8, 1.6), 0.0, false, 1.2, 0.5)
	_box("ply", Vector3(x1 + 0.01, 1.52, z1 - 0.6), Vector3(0.03, 0.84, 1.2), 0.0, false, 1.2, 0.5)
	_quad("glass", Vector3(x1 + 0.03, 1.2, z0 + 1.65), Vector3(x1 + 0.03, 1.2, z0 + 2.2), Vector3(x1 + 0.03, 1.75, z0 + 2.2), Vector3(x1 + 0.03, 1.75, z0 + 1.65), Vector3.RIGHT, 0.6, true)
	_box("timber", Vector3(x1 + 0.04, 1.47, z0 + 1.6), Vector3(0.04, 0.6, 0.05))
	_box("timber", Vector3(x1 + 0.04, 1.47, z0 + 2.25), Vector3(0.04, 0.6, 0.05))
	_box("timber", Vector3(x1 + 0.04, 1.18, z0 + 1.92), Vector3(0.04, 0.04, 0.7))
	_box("timber", Vector3(x1 + 0.04, 1.77, z0 + 1.92), Vector3(0.04, 0.04, 0.7))
	_quad("corr", Vector3(x1 + 0.02, 1.9, z0), Vector3(x1 + 0.02, 1.9, z1), Vector3(x1 + 0.02, top_lo, z1), Vector3(x1 + 0.02, top_lo, z0), Vector3.RIGHT, 2.0, true)
	# Sea wall: planks with gaps and a sheet of ply.
	for i in 9:
		var x := x0 + 0.25 + float(i) * 0.37
		if x > x1 - 0.1:
			continue
		var h: float = top_at.call(x) - 0.05
		_box("timber" if i % 3 != 1 else "ply", Vector3(x, h / 2.0, z1 + _jit(x, 1.0) * 0.015), Vector3(0.33, h, 0.025), _jit(x, 2.0) * 0.03, false, 1.0, 0.5)
	# Inland wall: a sheet each side of the doorway, a tarp curtain half across it.
	var dx0 := -4.3
	var dx1 := -3.3
	_box("corr", Vector3((x0 + dx0) / 2.0, 1.1, z0), Vector3(dx0 - x0, 2.2, 0.03), 0.0, false, 2.0, 0.5)
	_box("ply", Vector3((dx1 + x1) / 2.0, 0.95, z0 - 0.01), Vector3(x1 - dx1, 1.9, 0.03), 0.0, false, 1.2, 0.5)
	_box("timber", Vector3((dx0 + dx1) / 2.0, 2.02, z0), Vector3(1.3, 0.08, 0.06))
	for x in [dx0, dx1]:
		_box("timber", Vector3(x, 1.02, z0), Vector3(0.06, 2.04, 0.06))
	_pipe("metal", Vector3(dx0 - 0.1, 1.98, z0 + 0.06), Vector3(dx1 + 0.1, 1.98, z0 + 0.06), 0.012, 4)
	_drape("tarp2", Vector3(dx0 + 0.02, 1.97, z0 + 0.07), Vector3(dx0 + 0.5, 1.97, z0 + 0.07), 1.82, 0.0, 0.05, 5, 1.0)
	for s in [[Vector3(x1, 1.1, (z0 + z1) / 2.0), Vector3(0.1, 2.2, z1 - z0)], [Vector3((x0 + x1) / 2.0, 1.1, z1), Vector3(x1 - x0, 2.2, 0.1)],
			[Vector3((x0 + dx0) / 2.0, 1.1, z0), Vector3(dx0 - x0, 2.2, 0.1)], [Vector3((dx1 + x1) / 2.0, 1.1, z0), Vector3(x1 - dx1, 2.2, 0.1)]]:
		solid(s[0], Basis.IDENTITY, s[1])
	# Roof: one long corrugated sheet and a shorter rusty one on two poles, a tyre and bricks holding them down.
	var slope := atan2(top_hi - top_lo, x1 - x0)
	var rb := Basis(Vector3.BACK, -slope)
	var rmid := Vector3((x0 + x1) / 2.0 + 0.1, (top_hi + top_lo) / 2.0 + 0.03, (z0 + z1) / 2.0)
	_part("corr", rmid + Vector3(0, 0, -0.7), rb, Vector3((x1 - x0) / cos(slope) + 0.5, 0.03, 2.3), 2.0, 0.6)
	_part("corr_rust", rmid + Vector3(0, 0.03, 1.0), rb * Basis(Vector3.UP, 0.04), Vector3((x1 - x0) / cos(slope) + 0.4, 0.03, 1.6), 2.0, 0.6)
	_lathe("dark", rmid + rb * Vector3(0.5, 0.05, -0.6), [Vector2(0.26, 0.0), Vector2(0.3, 0.06), Vector2(0.26, 0.13), Vector2(0.15, 0.13), Vector2(0.13, 0.06)], 10, false)
	_box("concrete", rmid + rb * Vector3(-0.6, 0.08, 1.1), Vector3(0.22, 0.1, 0.1), 0.3)
	_box("concrete", rmid + rb * Vector3(0.9, 0.08, 0.9), Vector3(0.22, 0.1, 0.1), -0.5)
	for z in [z0 + 0.1, z1 - 0.1]:
		_box("pile", Vector3(x1 - 0.08, top_lo / 2.0, z), Vector3(0.09, top_lo, 0.09))
	zone = IN
	_part("timber", Vector3((x0 + x1) / 2.0, (top_hi + top_lo) / 2.0 - 0.05, (z0 + z1) / 2.0), rb, Vector3(x1 - x0, 0.08, 0.08))
	_part("timber", Vector3((x0 + x1) / 2.0, (top_hi + top_lo) / 2.0 - 0.05, z0 + 0.4), rb, Vector3(x1 - x0, 0.08, 0.08))
	_squat_room(x0, x1, z0, z1)
	tier = FAR
	zone = OUT


func _squat_room(x0: float, x1: float, z0: float, z1: float) -> void:
	tier = NEAR
	zone = IN
	var f := SQ_Y
	# The mattress on its own pallet along the sea wall, a grey blanket kicked back, a rolled sweater for a pillow.
	var mx := -4.4
	var mz := z1 - 0.55
	_box("pile", Vector3(mx, f + 0.06, mz), Vector3(1.95, 0.12, 0.92), 0.02)
	_box("mattress", Vector3(mx, f + 0.19, mz), Vector3(1.9, 0.14, 0.85), 0.02, false, 0.7, 0.4)
	_mound("blanket2", Vector3(mx + 0.25, f + 0.25, mz + 0.02), 0.62, 0.42, 0.11, 13, 0.1, 0.5)
	_mound("cloth", Vector3(mx - 0.72, f + 0.26, mz + 0.05), 0.22, 0.34, 0.1, 3, 0.0, 0.3)
	var bed := _use_box(Vector3(mx, f + 0.3, mz), Vector3(1.9, 0.4, 0.85), "bed",
		func() -> String: return "%s: Sleep" % _k(), func() -> void: Game.sleep())
	bed.name = "SquatBed"
	bed.set_meta("gesture", "lie_down")
	bed.set_meta("gesture_first", true)
	var lie := wp(Vector3(mx + 0.55, f + 0.26, mz))
	var dir := root.transform.basis * Vector3(-1, 0, 0)
	bed.set_meta("gesture_spot", Vector4(lie.x, lie.y, lie.z, atan2(dir.x, dir.z)))
	bed.set_meta("gesture_from", -2.0)
	# The crate table and the camp stove, a dented pot, two tins, a mug, a water jug.
	var tx := x1 - 0.45
	var tz := -1.7
	_box("crate", Vector3(tx, f + 0.3, tz), Vector3(0.48, 0.6, 0.42), 0.05, false, 0.5)
	_box("crate", Vector3(tx - 0.62, f + 0.22, tz + 0.05), Vector3(0.36, 0.44, 0.3), -0.2, false, 0.5)
	_box("metal", Vector3(tx, f + 0.64, tz + 0.04), Vector3(0.26, 0.08, 0.2), 0.05, false, 0.4)
	_lathe("dark", Vector3(tx, f + 0.68, tz + 0.04), [Vector2(0.06, 0.0), Vector2(0.065, 0.02)], 8)
	_lathe("metal", Vector3(tx - 0.13, f + 0.6, tz - 0.06), [Vector2(0.05, 0.0), Vector2(0.055, 0.2), Vector2(0.03, 0.24)], 8)
	_lathe("enamel", Vector3(tx, f + 0.7, tz + 0.04), [Vector2(0.08, 0.0), Vector2(0.09, 0.08), Vector2(0.092, 0.085)], 10)
	Props.cyl(self, "tins", Vector3(tx + 0.14, f + 0.6, tz - 0.12), 0.035, 0.1, 8, tier, 0.0, 0.1, "metal")
	Props.cyl(self, "tins", Vector3(tx + 0.12, f + 0.6, tz + 0.15), 0.035, 0.1, 8, tier, 0.0, 0.1, "metal")
	_lathe("float", Vector3(tx - 0.62, f + 0.44, tz + 0.05), [Vector2(0.04, 0.0), Vector2(0.042, 0.09)], 8, false)
	solid(Vector3(tx, f + 0.3, tz), Basis.IDENTITY, Vector3(0.48, 0.6, 0.42))
	var stv := _use_box(Vector3(tx, f + 0.7, tz), Vector3(0.5, 0.3, 0.45), "food",
		func() -> String: return "%s: Heat a tin on the camp stove (%d cr)" % [_k(), SQUAT_FOOD], eat_squat)
	stv.set_meta("gesture", "eat")
	stv.set_meta("gesture_time", 3.0)
	# The stash: a battered ammo-style tin box under the mattress's foot.
	var sp := Vector3(x1 - 0.4, f, -0.4)
	_box("float2", sp + Vector3(0, 0.12, 0), Vector3(0.42, 0.24, 0.24), 0.2, false, 0.4)
	_box("metal", sp + Vector3(0, 0.25, 0), Vector3(0.44, 0.03, 0.26), 0.2, false, 0.4)
	_box("dark", sp + Vector3(0, 0.275, 0), Vector3(0.12, 0.02, 0.04), 0.2)
	_use_box(sp + Vector3(0, 0.15, 0), Vector3(0.5, 0.35, 0.35), "use",
		func() -> String: return "%s: Open your stash box" % _k(),
		func() -> void: Game.message.emit("Your stash: a lighter, a spare shirt, a phone charger with no phone. Nothing worth stealing yet."))
	# The jacket on a nail in Nell's wall, and Nell's note pinned beside it.
	var hk := Vector3(x0 + 0.06, 1.62, -2.6)
	_box("rust", hk, Vector3(0.08, 0.02, 0.02))
	_drape("cloth", hk + Vector3(0.1, -0.02, -0.25), hk + Vector3(0.1, -0.02, 0.25), 0.78, 0.0, 0.05, 8, 0.6)
	_box("cloth", hk + Vector3(0.1, -0.05, 0.0), Vector3(0.1, 0.1, 0.5))
	_use_box(hk + Vector3(0.12, -0.35, 0), Vector3(0.25, 0.8, 0.6), "use",
		func() -> String: return "%s: Your jacket" % _k(),
		func() -> void: Game.message.emit("Your jacket, still damp from the shore. One button left. It smells of diesel and the sea."))
	_quad("paper", Vector3(x0 + 0.06, 1.25, -1.55), Vector3(x0 + 0.06, 1.25, -1.85), Vector3(x0 + 0.06, 1.55, -1.85), Vector3(x0 + 0.06, 1.55, -1.55), Vector3.RIGHT)
	_use_box(Vector3(x0 + 0.12, 1.4, -1.7), Vector3(0.2, 0.4, 0.4), "use",
		func() -> String: return "%s: Read the note" % _k(),
		func() -> void: Game.message.emit("\"Pot's on at mine when the lamp's lit. Don't touch the blue nets. Don't bring trouble to my door. - N.\""))
	# The bulb on its flex from the rafter, the flex run along to Nell's wall; a bucket, bottles, an ashtray tin.
	var bp := Vector3(-3.8, 1.82, -1.6)
	_rope("wire", Vector3(bp.x, 2.2, bp.z), bp + Vector3(0, 0.1, 0), 0.0, 0.01, 1)
	_rope("wire", Vector3(x0 + 0.05, 2.25, -1.6), Vector3(bp.x, 2.2, bp.z), 0.08, 0.01, 4)
	_lathe("dark", bp + Vector3(0, 0.06, 0), [Vector2(0.02, 0.0), Vector2(0.02, 0.05)], 6)
	_ball("bulb", bp, 0.04, 1.2, 8)
	lights.append([bp, BULB, 0.55])
	_lathe("pcrate", Vector3(x0 + 0.35, f, z0 + 0.4), [Vector2(0.12, 0.0), Vector2(0.15, 0.3), Vector2(0.155, 0.31)], 10, false)
	_lathe("dark", Vector3(x0 + 0.35, f + 0.01, z0 + 0.4), [Vector2(0.12, 0.0)], 10)
	for i in 3:
		_lathe("glass", Vector3(x0 + 0.75 + float(i) * 0.09, f, z0 + 0.25), [Vector2(0.035, 0.0), Vector2(0.036, 0.2), Vector2(0.012, 0.26), Vector2(0.012, 0.3)], 6)
	Props.cyl(self, "tins", Vector3(mx + 1.15, f, mz - 0.55), 0.04, 0.05, 8, tier, 0.0, 0.05, "dark")
	_box("cloth", Vector3(mx + 0.9, f + 0.02, mz - 0.7), Vector3(0.35, 0.04, 0.3), 0.7)


# --- the shore and the nets ------------------------------------------------------------------------

func _shore() -> void:
	tier = FAR
	zone = OUT
	# The sodium pole: a leaning steel post with an arm, the one cold-orange spill over the shore.
	var pf := Vector3(1.0, 0.04, -9.0)
	var top := pf + Vector3(0.25, 6.4, 0.3)
	Props.cyl(self, "metal", pf, 0.11, 0.6, 8, FAR, 0.0, 0.6)
	_pipe("metal", pf, top, 0.08, 8)
	var head := top + Vector3(0.0, 0.1, 1.6)
	_pipe("metal", top, head, 0.05, 6)
	_box("metal", head + Vector3(0, -0.06, 0.15), Vector3(0.3, 0.14, 0.6))
	_box("sodium", head + Vector3(0, -0.14, 0.15), Vector3(0.24, 0.02, 0.48))
	lights.append([head + Vector3(0, -0.4, 0.2), SODIUM, 1.25])
	# A wire from the pole to Nell's roof (where her bulb and the squat's come from).
	_rope("wire", top + Vector3(0, -0.4, 0), Vector3(-5.7, 2.45, -3.3), 0.55, 0.012, 10)
	# Drying racks: posts and rails along the shore, nets hung over them, floats on the ropes.
	tier = NEAR
	for rack in [[0.4, 6.6, -5.4], [1.2, 7.4, -3.2]]:
		var xa: float = rack[0]
		var xb: float = rack[1]
		var rz: float = rack[2]
		var n := 3
		for i in n + 1:
			var x := lerpf(xa, xb, float(i) / float(n))
			var lean := _jit(x, rz) * 0.06
			_beam("pile", Vector3(x, -0.2, rz - 0.25), Vector3(x + lean, 1.9, rz), 0.08)
			_beam("pile", Vector3(x, -0.2, rz + 0.25), Vector3(x + lean, 1.9, rz), 0.08)
		_beam("timber", Vector3(xa, 1.85, rz), Vector3(xb, 1.85, rz), 0.07)
		_beam("timber", Vector3(xa, 0.9, rz - 0.15), Vector3(xb, 0.9, rz - 0.15), 0.05)
		for i in n:
			var p0 := Vector3(lerpf(xa, xb, float(i) / float(n)) + 0.05, 1.88, rz)
			var p1 := Vector3(lerpf(xa, xb, float(i + 1) / float(n)) - 0.05, 1.88, rz)
			_drape("net", p0 + Vector3(0, 0, 0.03), p1 + Vector3(0, 0, 0.03), 1.55 - float((i + int(rz)) % 2) * 0.35, 0.12, 0.06, i * 5 + int(rz))
			_drape("net", p0 - Vector3(0, 0, 0.03), p1 - Vector3(0, 0, 0.03), 1.2, 0.1, 0.05, i * 3 + 2)
		for i in 7:
			var t := (float(i) + 0.5) / 7.0
			_ball("float" if i % 3 else "float2", Vector3(lerpf(xa, xb, t), 1.82 - 0.04 * sin(t * 9.0), rz + 0.1), 0.065, 0.85, 8)
	var nets := _use_box(Vector3(3.8, 1.0, -4.3), Vector3(7.0, 2.0, 3.2), "use",
		func() -> String: return "%s: Check the nets" % _k(), func() -> void: nets_action.call())
	nets.name = "ShoreNets"
	# Net piles on the ground, a coil of rope, a tangle of floats.
	_mound("netpile", Vector3(8.1, 0.04, -5.8), 0.9, 0.6, 0.38, 3, 0.3)
	_mound("netpile", Vector3(-0.3, 0.04, -3.9), 0.7, 0.55, 0.3, 8, -0.4)
	_mound("netpile", Vector3(7.9, 0.04, -1.4), 0.6, 0.45, 0.22, 12, 1.0)
	for k in 5:
		_lathe("rope", Vector3(8.9, 0.04 + float(k) * 0.045, -6.6), [Vector2(0.28 - float(k) * 0.015, 0.0), Vector2(0.3 - float(k) * 0.015, 0.025), Vector2(0.28 - float(k) * 0.015, 0.045)], 12, false)
	for i in 6:
		_ball("float" if i % 2 else "float2", Vector3(7.6 + _jit(float(i), 1.0) * 0.5, 0.48 - float(i % 3) * 0.08, -5.8 + _jit(float(i), 2.0) * 0.4), 0.09, 0.85, 8)
	# Nell's skiff hauled up the bank on keel blocks, bow to the sea, oars across the thwarts.
	_boat(Vector3(5.4, 0.18, coast_z(5.4) - 1.6))
	# The gutting table: trestles, a tin top, a board, a knife, a bucket of guts; crates of catch round it.
	var gx := 9.6
	var gz := -3.4
	_box("rust", Vector3(gx, 0.9, gz), Vector3(1.8, 0.03, 0.7), 0.05, false, 1.0)
	_box("timber", Vector3(gx, 0.87, gz), Vector3(1.85, 0.04, 0.75), 0.05, false, 1.0)
	for dx in [-0.75, 0.75]:
		for dz in [-0.28, 0.28]:
			_beam("timber", Vector3(gx + dx, 0.04, gz + dz * 1.2), Vector3(gx + dx * 0.95, 0.86, gz + dz), 0.06)
		_beam("timber", Vector3(gx + dx, 0.4, gz - 0.3), Vector3(gx + dx, 0.4, gz + 0.3), 0.05)
	_box("timber", Vector3(gx - 0.3, 0.93, gz + 0.05), Vector3(0.6, 0.04, 0.35), 0.1)
	_quad("fishbed", Vector3(gx + 0.15, 0.925, gz - 0.25), Vector3(gx + 0.85, 0.925, gz - 0.25), Vector3(gx + 0.85, 0.925, gz + 0.2), Vector3(gx + 0.15, 0.925, gz + 0.2), Vector3.UP)
	_box("metal", Vector3(gx - 0.2, 0.955, gz - 0.02), Vector3(0.22, 0.006, 0.03), 0.4)
	_box("dark", Vector3(gx - 0.36, 0.96, gz - 0.06), Vector3(0.1, 0.02, 0.035), 0.4)
	_lathe("metal", Vector3(gx + 1.15, 0.04, gz + 0.2), [Vector2(0.15, 0.0), Vector2(0.19, 0.34), Vector2(0.195, 0.35)], 10, false)
	_lathe("dark", Vector3(gx + 1.15, 0.3, gz + 0.2), [Vector2(0.17, 0.0)], 10)
	solid(Vector3(gx, 0.47, gz), Basis.IDENTITY, Vector3(1.85, 0.94, 0.75))
	_use_box(Vector3(gx, 1.0, gz), Vector3(1.9, 0.4, 0.8), "use",
		func() -> String: return "%s: Look at the gutting table" % _k(),
		func() -> void: Game.message.emit("Scales, a dull knife and the morning's mullet. Nell guts them before the market at nine."))
	var crates := [[gx + 0.2, gz - 1.0, 0.0, 0.1], [gx + 0.75, gz - 1.05, 0.0, -0.08], [gx + 0.45, gz - 1.0, 0.32, 0.25],
		[gx - 1.4, gz + 0.1, 0.0, 0.5], [gx - 1.45, gz + 0.65, 0.0, 0.45]]
	for c in crates:
		var cp := Vector3(c[0], 0.04 + float(c[2]), c[1])
		_box("pcrate", cp + Vector3(0, 0.15, 0), Vector3(0.56, 0.3, 0.38), c[3], false, 0.5)
		if float(c[2]) > 0.0 or c[1] > gz:
			var bs := Basis(Vector3.UP, c[3])
			_quad("fishbed", cp + bs * Vector3(-0.25, 0.27, -0.16), cp + bs * Vector3(0.25, 0.27, -0.16), cp + bs * Vector3(0.25, 0.27, 0.16), cp + bs * Vector3(-0.25, 0.27, 0.16), Vector3.UP, 0.35)
	solid(Vector3(gx + 0.47, 0.35, gz - 1.02), Basis.IDENTITY, Vector3(1.2, 0.62, 0.45))
	# The brazier: an oil drum with holes punched round it, a grate, coals and flames; a crate and a chair round it.
	var bf := Vector3(6.8, 0.04, -6.9)
	_brazier(bf)
	_box("crate", Vector3(bf.x - 0.95, 0.27, bf.z + 0.35), Vector3(0.5, 0.46, 0.4), 0.5, false, 0.5)
	solid(Vector3(bf.x - 0.95, 0.25, bf.z + 0.35), Basis(Vector3.UP, 0.5), Vector3(0.5, 0.5, 0.4))
	var seat_dir := Vector2(0.95, -0.35).normalized()
	_use_box(Vector3(bf.x - 0.95, 0.6, bf.z + 0.35), Vector3(0.6, 0.6, 0.6), "use",
		func() -> String: return "%s: Sit by the brazier" % _k(),
		func() -> void: sit(Vector3(bf.x - 0.98, 0.5, bf.z + 0.36), seat_dir, "You hold your hands to the fire. Driftwood spits; the Midline hums overhead."))
	_chair(Vector3(bf.x + 0.6, 0.04, bf.z + 0.85), 2.6)


func _brazier(bf: Vector3) -> void:
	tier = FAR
	Props.cyl(self, "rust", bf, 0.29, 0.78, 12, FAR, 1.0, 0.39)
	_lathe("rust", bf + Vector3(0, 0.76, 0), [Vector2(0.3, 0.0), Vector2(0.3, 0.04)], 12, false)
	for k in 10:
		var a := TAU * (float(k) + 0.5) / 10.0
		var y := 0.25 + float(k % 2) * 0.2
		var c := bf + Vector3(cos(a) * 0.292, y, sin(a) * 0.292)
		var t := Vector3(-sin(a), 0, cos(a)) * 0.035
		_quad("coal", c - t - Vector3(0, 0.035, 0), c + t - Vector3(0, 0.035, 0), c + t + Vector3(0, 0.035, 0), c - t + Vector3(0, 0.035, 0), Vector3(cos(a), 0, sin(a)))
	_quad_disc("coal", bf + Vector3(0, 0.7, 0), 0.27)
	for k in 4:
		var a := float(k) * 0.8
		_beam("metal", bf + Vector3(cos(a) * 0.3, 0.82, sin(a) * 0.3), bf + Vector3(-cos(a) * 0.3, 0.82, -sin(a) * 0.3), 0.02)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.3
		var c := bf + Vector3(cos(a) * 0.1, 0.72, sin(a) * 0.1)
		var h := 0.28 + 0.12 * float(k % 3)
		_lathe("fire", c, [Vector2(0.07, 0.0), Vector2(0.05, h * 0.5), Vector2(0.0, h)], 5, false)
	for k in 3:
		var a := float(k) * 2.1
		_pipe("pile", bf + Vector3(cos(a) * 0.22, 0.76, sin(a) * 0.22), bf + Vector3(-cos(a) * 0.12, 0.9, -sin(a) * 0.1), 0.04, 5)
	solid(bf + Vector3(0, 0.4, 0), Basis.IDENTITY, Vector3(0.6, 0.8, 0.6))
	lights.append([bf + Vector3(0, 1.15, 0), FIRE, 1.0])
	tier = NEAR


## A cheap moulded chair, sun-bleached, one leg mended with tape.
func _chair(foot: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	_part("pcrate", foot + bs * Vector3(0, 0.44, 0), bs * Basis(Vector3.RIGHT, -0.05), Vector3(0.44, 0.04, 0.42), 0.5, 0.5)
	_part("pcrate", foot + bs * Vector3(0, 0.72, -0.22), bs * Basis(Vector3.RIGHT, 0.2), Vector3(0.42, 0.5, 0.04), 0.5, 0.5)
	for dx in [-0.19, 0.19]:
		for dz in [-0.18, 0.18]:
			_beam("pcrate", foot + bs * Vector3(dx * 1.1, 0.0, dz * 1.1), foot + bs * Vector3(dx, 0.43, dz), 0.04)
	_box("dark", foot + bs * Vector3(0.19, 0.18, 0.18), Vector3(0.06, 0.08, 0.06), yaw)
	solid(foot + Vector3(0, 0.25, 0), bs, Vector3(0.45, 0.5, 0.45))


## The skiff: a lofted hull (painted outside, bare planks inside), thwarts, a transom, oars, keel blocks. Bow to +z.
func _boat(c: Vector3) -> void:
	tier = FAR
	var tf := Transform3D(Basis(Vector3.UP, -0.12) * Basis(Vector3.BACK, 0.07) * Basis(Vector3.RIGHT, -0.05), c)
	var L := 4.4
	var stations := 9
	var secs: Array = []
	for i in stations:
		var t := float(i) / float(stations - 1)   # 0 transom, 1 bow
		var beam := 0.72 * (1.0 - pow(t, 2.4)) * (0.8 + 0.2 * sin(t * PI)) + 0.02
		beam = maxf(beam, 0.02) if t < 0.99 else 0.0
		var sheer := 0.55 + 0.22 * pow(t, 2.0)
		var keel := 0.0 + 0.12 * pow(t, 3.0)
		var z := (t - 0.5) * L
		secs.append([Vector3(-beam, sheer, z), Vector3(-beam * 0.82, 0.16 + keel, z), Vector3(0, keel, z),
			Vector3(beam * 0.82, 0.16 + keel, z), Vector3(beam, sheer, z)])
	var sto := batch("hull", c)
	var sti := batch("timber", c)
	for i in stations - 1:
		for k in 4:
			var a: Vector3 = tf * secs[i][k]
			var b: Vector3 = tf * secs[i][k + 1]
			var cc: Vector3 = tf * secs[i + 1][k + 1]
			var d: Vector3 = tf * secs[i + 1][k]
			var mid := (a + b + cc + d) / 4.0
			var out := (mid - tf * Vector3(0, 0.45, secs[i][2].z)).normalized()
			var uv := [Vector2(a.z, a.y) / 0.6, Vector2(b.z, b.y) / 0.6, Vector2(cc.z, cc.y) / 0.6, Vector2(d.z, d.y) / 0.6]
			tri(sto, a, b, cc, uv[0], uv[1], uv[2], out)
			tri(sto, a, cc, d, uv[0], uv[2], uv[3], out)
			tri(sti, a, b, cc, uv[0], uv[1], uv[2], -out)
			tri(sti, a, cc, d, uv[0], uv[2], uv[3], -out)
	# Transom board.
	var s0: Array = secs[0]
	var tr := [tf * s0[0], tf * s0[1], tf * s0[2], tf * s0[3], tf * s0[4]]
	var back := tf.basis * Vector3(0, 0, -1)
	for side in [back, -back]:
		tri(sto if side == back else sti, tr[0], tr[1], tr[2], Vector2(0, 0), Vector2(0.2, 1), Vector2(0.5, 1.2), side)
		tri(sto if side == back else sti, tr[0], tr[2], tr[4], Vector2(0, 0), Vector2(0.5, 1.2), Vector2(1, 0), side)
		tri(sto if side == back else sti, tr[2], tr[3], tr[4], Vector2(0.5, 1.2), Vector2(0.8, 1), Vector2(1, 0), side)
	# Gunwale rails, thwarts, oars, keel blocks.
	for k in [0, 4]:
		for i in stations - 1:
			var a: Vector3 = tf * (secs[i][k] + Vector3(0, 0.02, 0))
			var b: Vector3 = tf * (secs[i + 1][k] + Vector3(0, 0.02, 0))
			_beam("timber", a, b, 0.06)
	for z in [-1.2, 0.0, 0.9]:
		var t := float(z) / L + 0.5
		var bw := 0.72 * (1.0 - pow(t, 2.4)) * (0.8 + 0.2 * sin(t * PI))
		_part("timber", tf * Vector3(0, 0.42, z), tf.basis, Vector3(bw * 1.75, 0.04, 0.22), 1.0)
	for s in [-1.0, 1.0]:
		var a := tf * Vector3(s * 0.25, 0.5, -1.6)
		var b := tf * Vector3(s * 0.1, 0.48, 1.3)
		_pipe("timber", a, b, 0.025, 5)
		var blade := tf * Vector3(s * 0.08, 0.48, 1.45)
		_part("timber", blade, tf.basis * Basis(Vector3.UP, s * 0.05), Vector3(0.12, 0.015, 0.4), 1.0)
	for z in [-1.4, 0.2, 1.4]:
		var p := tf * Vector3(0, -0.1, z)
		_box("concrete", Vector3(p.x, (p.y + 0.04) / 2.0 - 0.02, p.z), Vector3(0.36, maxf(0.1, p.y + 0.2), 0.3), 0.1)
	_rope("rope", tf * Vector3(0, 0.7, 2.18), Vector3(c.x + 1.2, 0.05, c.z - 3.2), 0.4, 0.02, 8)
	_lathe("rust", Vector3(c.x + 1.2, 0.04, c.z - 3.2), [Vector2(0.04, 0.0), Vector2(0.04, 0.35), Vector2(0.06, 0.38)], 6)
	solid(tf * Vector3(0, 0.35, 0), tf.basis, Vector3(1.4, 0.75, 4.2))
	_use_box(tf * Vector3(0, 0.6, 0), Vector3(1.6, 1.0, 4.2), "use",
		func() -> String: return "%s: Nell's skiff" % _k(),
		func() -> void: Game.message.emit("Nell's skiff, hauled up above the tide line. Patched twice, bailed every morning."))
	tier = NEAR


# --- the jetty -------------------------------------------------------------------------------------

func _jetty() -> void:
	tier = FAR
	zone = OUT
	var z0 := coast_z(JX) - 1.6
	var z1 := JLEN
	var half := 0.78
	# Approach: a ramp of planks from the ground up onto the deck.
	var ramp_len := 1.5
	var rz0 := z0 - ramp_len
	var ang := atan2(JY - 0.04, ramp_len)
	solid(Vector3(JX, (JY + 0.04) / 2.0 - 0.06, rz0 + ramp_len / 2.0), Basis(Vector3.RIGHT, -ang), Vector3(half * 2.0, 0.1, ramp_len / cos(ang) + 0.1))
	for i in 7:
		var t := (float(i) + 0.5) / 7.0
		var z := rz0 + t * ramp_len
		_part("deck", Vector3(JX, lerpf(0.04, JY, t) - 0.02, z), Basis(Vector3.RIGHT, -ang), Vector3(half * 2.0, 0.04, ramp_len / 7.0 - 0.02), 1.0)
	# Piles every 2 m in pairs, cross bearers, two stringers.
	var z := z0
	while z <= z1 + 0.01:
		for s in [-1.0, 1.0]:
			var lean := _jit(z, s) * 0.05
			var top := JY + (0.55 if absf(z - z1) < 0.1 or int(z) % 4 == 0 else -0.05)
			_lathe("pile", Vector3(JX + s * (half - 0.05), -2.6, z), [Vector2(0.12, 0.0), Vector2(0.11, 2.6 + top)], 7, true)
			if lean > 0.0:
				_beam("pile", Vector3(JX + s * (half - 0.05), -1.2, z), Vector3(JX - s * (half - 0.05), JY - 0.2, z), 0.06)
		_box("pile", Vector3(JX, JY - 0.14, z), Vector3(half * 2.0 + 0.2, 0.1, 0.12))
		z += 2.0
	for s in [-1.0, 1.0]:
		_box("pile", Vector3(JX + s * (half - 0.25), JY - 0.08, (z0 + z1) / 2.0), Vector3(0.08, 0.1, z1 - z0))
	# Deck planks, one by one: a few gone, a few askew, the end ones newer and paler.
	var n := int((z1 - z0) / 0.22)
	for i in n:
		var pz := z0 + (float(i) + 0.5) * (z1 - z0) / float(n)
		var hsh := hash(i * 7919 + 13) % 100
		if hsh < 5 and pz > z0 + 1.5 and pz < z1 - 1.5:
			continue
		var skew := 0.06 if hsh > 94 else 0.0
		var lift := 0.015 if hsh % 7 == 0 else 0.0
		var plen := half * 2.0 - (0.0 if hsh % 5 else 0.18)
		_box("deck", Vector3(JX + (0.09 if hsh % 5 == 0 else 0.0), JY - 0.02 + lift, pz), Vector3(plen, 0.04, 0.19), skew, false, 1.0)
	solid(Vector3(JX, JY - 0.07, (z0 + z1) / 2.0), Basis.IDENTITY, Vector3(half * 2.0, 0.14, z1 - z0))
	# Rails: posts on the south side with a sagging rope, a broken run of timber rail on the north; invisible walls.
	var posts: Array = []
	z = z0 + 1.0
	while z < z1:
		posts.append(z)
		_beam("pile", Vector3(JX + half - 0.05, JY, z), Vector3(JX + half - 0.05 + _jit(z, 3.0) * 0.05, JY + 1.0, z), 0.07)
		z += 2.0
	for i in posts.size() - 1:
		_rope("rope", Vector3(JX + half - 0.05, JY + 0.95, posts[i]), Vector3(JX + half - 0.05, JY + 0.95, posts[i + 1]), 0.12, 0.02, 5)
	_beam("timber", Vector3(JX - half + 0.05, JY + 0.9, z0 + 1.0), Vector3(JX - half + 0.05, JY + 0.95, z0 + 5.0), 0.07)
	_beam("timber", Vector3(JX - half + 0.05, JY + 0.92, z0 + 5.0), Vector3(JX - half + 0.25, JY + 0.4, z0 + 6.4), 0.06)
	for zz in [z0 + 1.0, z0 + 3.0, z0 + 5.0, z0 + 9.0]:
		_beam("pile", Vector3(JX - half + 0.05, JY, zz), Vector3(JX - half + 0.05, JY + 0.95, zz), 0.07)
	for s in [-1.0, 1.0]:
		solid(Vector3(JX + s * (half + 0.05), JY + 0.8, (z0 + z1) / 2.0), Basis.IDENTITY, Vector3(0.1, 1.6, z1 - z0))
	solid(Vector3(JX, JY + 0.8, z1 + 0.1), Basis.IDENTITY, Vector3(half * 2.0 + 0.2, 1.6, 0.1))
	# The end: a bollard, a ladder down into the water, a lantern on its post, a cleat with a frayed line.
	tier = NEAR
	_lathe("dark", Vector3(JX + 0.45, JY, z1 - 0.35), [Vector2(0.11, 0.0), Vector2(0.09, 0.25), Vector2(0.13, 0.3), Vector2(0.12, 0.34)], 8)
	_rope("rope", Vector3(JX + 0.45, JY + 0.28, z1 - 0.35), Vector3(JX + 1.6, -0.45, z1 + 1.2), 0.2, 0.02, 6)
	for s in [-1.0, 1.0]:
		_beam("rust", Vector3(JX - 0.3 + s * 0.2, JY + 0.4, z1 + 0.05), Vector3(JX - 0.3 + s * 0.2, -1.4, z1 + 0.05), 0.04)
	for k in 6:
		_beam("rust", Vector3(JX - 0.5, JY - 0.1 - float(k) * 0.3, z1 + 0.05), Vector3(JX - 0.1, JY - 0.1 - float(k) * 0.3, z1 + 0.05), 0.025)
	var lp := Vector3(JX - half + 0.05, JY + 1.4, z1 - 0.15)
	_beam("pile", Vector3(lp.x, JY, lp.z), lp + Vector3(0, 0.15, 0), 0.08)
	_beam("rust", lp + Vector3(0, 0.1, 0), lp + Vector3(0.3, 0.1, 0), 0.02)
	var lantern := lp + Vector3(0.3, -0.18, 0)
	_lathe("rust", lantern, [Vector2(0.06, 0.0), Vector2(0.07, 0.03), Vector2(0.04, 0.04)], 8, false)
	_lathe("lampglass", lantern + Vector3(0, 0.04, 0), [Vector2(0.04, 0.0), Vector2(0.05, 0.06), Vector2(0.03, 0.13)], 8, false)
	_lathe("rust", lantern + Vector3(0, 0.17, 0), [Vector2(0.05, 0.0), Vector2(0.01, 0.07)], 8)
	lights.append([lantern + Vector3(0, 0.05, 0), WARM, 0.4])
	# A notice nailed to the first post (readable).
	_quad("paper", Vector3(JX + half + 0.0, JY + 0.55, z0 + 1.16), Vector3(JX + half + 0.0, JY + 0.55, z0 + 0.84), Vector3(JX + half + 0.0, JY + 0.9, z0 + 0.84),
		Vector3(JX + half + 0.0, JY + 0.9, z0 + 1.16), Vector3.RIGHT)
	_use_box(Vector3(JX + half - 0.1, JY + 0.72, z0 + 1.0), Vector3(0.3, 0.5, 0.45), "use",
		func() -> String: return "%s: Read the notice" % _k(),
		func() -> void: Game.message.emit("KILN STACK HARBOUR WARDEN: NO MOORING, NO LANDING, NO SALVAGE. Under it, in pen: \"warden drowned 09\"."))
	var edge_dir := Vector2(0, 1)
	_use_box(Vector3(JX, JY + 0.4, z1 - 0.5), Vector3(half * 2.0, 0.8, 0.9), "use",
		func() -> String: return "%s: Sit on the end of the jetty" % _k(),
		func() -> void: sit(Vector3(JX - 0.15, JY + 0.02, z1 - 0.05), edge_dir, "Your legs over the black water. The causeway's lamps string off east; the stack hums behind you."))
	tier = FAR


## The shore's own edge: an invisible wall a metre out on the bank (open onto the jetty), and the bank's slope
## under foot down to it, in place of Kiln's coast wall (kiln.gd leaves it out inside KEEP).
func _edge() -> void:
	var xa := -24.0
	var xb := 28.0
	var x := xa
	var step := 2.0
	while x < xb:
		var mid := x + step / 2.0
		var za := coast_z(x)
		var zb := coast_z(x + step)
		var zm := (za + zb) / 2.0
		var yaw := -atan2(zb - za, step)
		var bs := Basis(Vector3.UP, yaw)
		if absf(mid - JX) > 1.4:
			solid(Vector3(mid, 1.5, zm + 1.1), bs, Vector3(step + 0.3, 4.0, 0.2))
		# The bank under foot: from the coast (y 0) down to y -0.6 one metre out.
		var tilt := Basis(Vector3.RIGHT, atan2(0.6, 1.0))
		solid(Vector3(mid, -0.35, zm + 0.5), bs * tilt, Vector3(step + 0.3, 0.1, 1.25))
		x += step


# --- actions -------------------------------------------------------------------------------------

## Sits the player at a seat: `seat` is the seat's top (site frame), `face` the way he faces. Moving gets him up.
func sit(seat: Vector3, face: Vector2, line := "") -> void:
	var p = w.player
	if p == null:
		return
	if line != "":
		Game.message.emit(line)
	p.perform("sit_idle", Callable(), false, _spot(seat - Vector3(0, SIT_DROP, 0), face), 0.0, 900.0)


func eat_nell() -> void:
	if Game.credits < NELL_FOOD:
		Game.message.emit("Nell's stew is %d cr. She doesn't do credit, not even for you." % NELL_FOOD)
		return
	Game.credits -= NELL_FOOD
	Game.hunger = minf(100.0, Game.hunger + 40.0)
	Game.message.emit("Fish stew from Nell's pot, more bones than fish. -%d cr" % NELL_FOOD)


func eat_squat() -> void:
	if Game.credits < SQUAT_FOOD:
		Game.message.emit("Not even %d cr for a tin." % SQUAT_FOOD)
		return
	Game.credits -= SQUAT_FOOD
	Game.hunger = minf(100.0, Game.hunger + 22.0)
	Game.message.emit("A tin of something brown, warmed on the burner. -%d cr" % SQUAT_FOOD)


func toggle_radio() -> void:
	radio_on = not radio_on
	radio_glow.visible = radio_on
	if radio_on:
		var lines := ["Static, then a slow song from a Midline station.", "A shipping forecast for waters nobody fishes any more.",
			"Two men arguing about the Loop races, then a jingle for cheap reprints."]
		Game.message.emit(lines[(Game.day + int(Game.minutes / 60.0)) % lines.size()])
	else:
		Game.message.emit("The radio clicks off. Rain on the tin roof.")


## The default for the nets (fishing replaces `nets_action`).
func check_nets() -> void:
	var lines := ["The nets are dry and empty. Nell sets them before five.", "A crab in the mesh, too small to keep. You let it go.",
		"Weed, a bottle, a torn glove. Nothing worth the market.", "Nell's knots, tight and neat. Somebody else's mend, sloppy: yours."]
	Game.message.emit(lines[(Game.day * 3 + int(Game.minutes / 37.0)) % lines.size()])
