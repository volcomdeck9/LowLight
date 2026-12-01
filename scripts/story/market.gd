extends Node3D
## THE KILN NIGHT MARKET's story places (GAMEPLAY.md "People and interactions"): the NOODLE BAR on the market block's
## v = 0 face (a walk-in bar: open front under a fascia and noren, a counter with seven stools, a kitchen of pots on
## burners under a hood, shelves, menu boards in invented script, a back door), TALLY's BACK BOOTH beside it (through
## a bead curtain in the party wall: a horseshoe bench booth round a low table of cards, ledgers, a cash box and burner
## phones, a safe, a rack of screens showing the lane's feeds, a lamp, shelves of other people's things), and NELL's
## FISH STALL in the lane behind (ice trays of fish, a hanging scale, lamps, crates, a chalk price board, a grill).
##
## Everything is drawn in Kiln's local frame (u, y, v; plan.gd `kiln_world`) into this site's own batches, one mesh per
## material, lit by the island's pool (its lamps go into the pool, so the street outside catches them too). The stall
## kit pieces Kiln's ground would have put here are built into nothing (kiln_ground.gd `_kept`), so no number drawn
## from Kiln's RNG moves. No random numbers of anyone else's are drawn here: shapes come from fixed tables and hashes.

const Plan := preload("res://scripts/expansion/plan.gd")
const Doors := preload("res://scripts/doors.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")
const MTex := preload("res://scripts/story/market_tex.gd")

## Kiln local (u, v) footprints Kiln's ground leaves empty: the bar and booth, and Nell's stall with a passage beside it.
const KEEP := [Rect2(-30.5, 8.0, 17.0, 7.3), Rect2(-27.8, 18.9, 5.8, 2.8)]

const FL := 0.12          # the bar's floor (level with the pavement)
const YARD := 0.04        # Kiln's lot ground
const CEIL := 3.0
const U0 := -30.4         # the building: outer faces
const U1 := -13.8
const V0 := 8.3
const V1 := 15.2
const UW := -21.2         # the party wall's middle
const T := 0.2            # wall thickness
const STOOL_H := 0.66     # bar stool seat top over the floor
const BENCH_H := 0.46     # booth seat top over the floor
const SIT_HIPS := 0.47    # sit_idle's hips over the feet (player.gd root goes this far under a seat)
const FISH_COST := 5
const AMBIENT := Vector3(0.17, 0.15, 0.19)

var spots := {}           # place id -> Vector4(x, y, z, heading): see `_spots`
var w
var isl
var R := Basis(Vector3.UP, -deg_to_rad(Plan.KILN_ANGLE))   # local (u, y, v) directions to world
var batches := {}         # material key -> SurfaceTool
var defs := {}            # material key -> [texture, tint, emission, metres per tile, alpha cut]
var mats: Array = []
var solid: StaticBody3D
var tris := 0
var centre := Vector3.ZERO
var seated := false
var stand_at := Vector3.ZERO
var ledger_page := 0
var lamps_local: Array = []   # Kiln's lamp feet (local), to keep the awning clear of them
var steam: Array = []         # world points: pots and the grill


func build(world) -> void:
	w = world
	isl = w.island
	centre = Plan.kiln_world(-22.0, 14.0, 1.5)
	for dd in w.outlands.districts:
		if dd.get("lamps") is Array and dd.has_method("block_rect"):
			lamps_local = dd.lamps
	_materials()
	solid = StaticBody3D.new()
	solid.name = "MarketSolid"
	add_child(solid)
	_shell()
	_noodle_bar()
	_booth()
	_fish_stall()
	_lane()
	_commit()
	_spots()
	_after.call_deferred()


## After the effects and the cigarette machines exist (both are made later in world.gd's `_ready`).
func _after() -> void:
	(func() -> void:
		if w.vfx != null and w.vfx.get("steam") != null:
			for p: Vector3 in steam:
				w.vfx.steam._emitter(p, 2.6, 2.4, 0.7, 0.55, 0.8, 0.8)
		if w.get("cig_machines") != null and w.cig_machines.material != null:
			var a := deg_to_rad(Plan.KILN_ANGLE)
			w.cig_machines._build(_w(Vector3(-29.9, FL + 0.89, 9.05)), -a - PI / 2.0)).call_deferred()


func light(_world) -> void:
	isl._light_materials(mats, centre, 70.0, w.MAX_LIGHTS)


func map_marks() -> Array:
	return [{"name": "KILN NOODLE BAR", "pos": _w(Vector3(-25.5, 0.0, 9.0))}]


# --- frame and drawing ------------------------------------------------------------------------------

func _w(p: Vector3) -> Vector3:
	return Plan.kiln_world(p.x, p.z, p.y)


## World heading (player.gd / cast spots: the body faces (sin h, 0, cos h)) of a local direction (du, dv).
func _heading(du: float, dv: float) -> float:
	var d := R * Vector3(du, 0.0, dv)
	return atan2(d.x, d.z)


func _def(key: String, tex: Texture2D, tint := Color.WHITE, emission := 0.0, metres := 1.0, cut := 0.0) -> void:
	defs[key] = [tex, tint, emission, metres, cut]


func _st(key: String) -> SurfaceTool:
	if not batches.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = s
	return batches[key]


## One triangle (local points, local outward normal), wound to face `n` (front faces are clockwise from outside).
func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, ta: Vector2, tb: Vector2, tc: Vector2, n: Vector3) -> void:
	var wa := _w(a)
	var wb := _w(b)
	var wc := _w(c)
	var wn := (R * n).normalized()
	if (wb - wa).cross(wc - wa).dot(wn) > 0.0:
		var t := wb
		wb = wc
		wc = t
		var u := tb
		tb = tc
		tc = u
	var s := _st(key)
	for v in [[wa, ta], [wb, tb], [wc, tc]]:
		s.set_normal(wn)
		s.set_uv(v[1])
		s.add_vertex(v[0])
	tris += 1


func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], both := false) -> void:
	_tri(key, a, b, c, uv[0], uv[1], uv[2], n)
	_tri(key, a, c, d, uv[0], uv[2], uv[3], n)
	if both:
		_tri(key, a, b, c, uv[0], uv[1], uv[2], -n)
		_tri(key, a, c, d, uv[0], uv[2], uv[3], -n)


## An axis-aligned box in the local frame: foot centre `c` (u, y0, v), size (su, sy, sv). Faces are cut about every
## metre (vertex light). `tile` 0 stretches the texture over each face, otherwise metres per tile from the key.
## `skip` lists faces left out: "b" bottom (default), "t" top, "u-", "u+", "v-", "v+".
func _box(key: String, c: Vector3, size: Vector3, tile := -1.0, skip := "b", is_solid := false, top := "") -> void:
	var m: float = defs[key][3] if tile < 0.0 else tile
	var h := size / 2.0
	var mid := c + Vector3(0, h.y, 0)
	var faces := [["u-", Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), size.z, size.y],
		["u+", Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), size.z, size.y],
		["v-", Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0), size.x, size.y],
		["v+", Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), size.x, size.y],
		["t", Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), size.x, size.z],
		["b", Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), size.x, size.z]]
	for f in faces:
		if _skips(skip, f[0]):
			continue
		var n: Vector3 = f[1]
		var au: Vector3 = f[2]
		var av: Vector3 = f[3]
		var lu: float = f[4]
		var lv: float = f[5]
		var fc: Vector3 = mid + n * Vector3(h.x, h.y, h.z).dot(n.abs())
		var nu := clampi(ceili(lu / 1.0), 1, 16)
		var nv := clampi(ceili(lv / 1.0), 1, 16)
		var k: String = top if (f[0] == "t" and top != "") else key
		for i in nu:
			for j in nv:
				var q: Array = []
				var t: Array = []
				for cc in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var fu := float(cc[0]) / float(nu)
					var fv := float(cc[1]) / float(nv)
					var p: Vector3 = fc + au * (fu - 0.5) * lu + av * (fv - 0.5) * lv
					q.append(p)
					if m <= 0.0:
						t.append(Vector2(fu, 1.0 - fv))
					elif f[0] == "t" or f[0] == "b":
						t.append(Vector2(p.x / m, p.z / m))
					else:
						t.append(Vector2(p.dot(au.abs()) * signf(au.x + au.z) / m, -p.y / m))
				_tri(k, q[0], q[1], q[2], t[0], t[1], t[2], n)
				_tri(k, q[0], q[2], q[3], t[0], t[2], t[3], n)
	if is_solid:
		_solid(c, size)


func _skips(skip: String, face: String) -> bool:
	for s in skip.split(",", false):
		if s.strip_edges() == face:
			return true
	return false


## A box given by its centre (for doors.gd `frame`).
func _cbx(key: String, cen: Vector3, size: Vector3) -> void:
	_box(key, cen - Vector3(0, size.y / 2.0, 0), size, -1.0, "")


## A loft from a to b between two convex profiles (same count, centred), in the plane across a -> b. `caps` closes
## the ends. The length is cut into pieces of at most `seg` metres. UVs: u round the profile, v along (metres/tile
## from the key, or stretched when the key's metres are 0).
func _loft(key: String, a: Vector3, b: Vector3, pa: Array, pb: Array, caps := true, seg := 1.0, spin := Vector3.ZERO) -> void:
	var z := (b - a).normalized()
	var ref := spin if spin != Vector3.ZERO else (Vector3.UP if absf(z.y) < 0.95 else Vector3(1, 0, 0))
	var x := z.cross(ref).normalized()
	var y := x.cross(z).normalized()
	var m: float = defs[key][3]
	var length := a.distance_to(b)
	var pieces := maxi(1, ceili(length / seg))
	var n := pa.size()
	var per := 0.0
	var cum: Array = [0.0]
	for i in n:
		per += (pa[(i + 1) % n] as Vector2).distance_to(pa[i])
		cum.append(per)
	for s in pieces:
		var f0 := float(s) / float(pieces)
		var f1 := float(s + 1) / float(pieces)
		for i in n:
			var j := (i + 1) % n
			var p0: Vector2 = (pa[i] as Vector2).lerp(pb[i], f0)
			var p1: Vector2 = (pa[j] as Vector2).lerp(pb[j], f0)
			var p2: Vector2 = (pa[j] as Vector2).lerp(pb[j], f1)
			var p3: Vector2 = (pa[i] as Vector2).lerp(pb[i], f1)
			var c0 := a + (b - a) * f0
			var c1 := a + (b - a) * f1
			var q0 := c0 + x * p0.x + y * p0.y
			var q1 := c0 + x * p1.x + y * p1.y
			var q2 := c1 + x * p2.x + y * p2.y
			var q3 := c1 + x * p3.x + y * p3.y
			var e := p1 - p0
			var n2 := Vector2(e.y, -e.x).normalized()
			if n2.dot((p0 + p1) / 2.0) < 0.0:
				n2 = -n2
			var nrm := (x * n2.x + y * n2.y).normalized()
			var u0: float = cum[i] / (m if m > 0.0 else per)
			var u1: float = cum[i + 1] / (m if m > 0.0 else per)
			var v0 := f0 * length / (m if m > 0.0 else length)
			var v1 := f1 * length / (m if m > 0.0 else length)
			_tri(key, q0, q1, q2, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), nrm)
			_tri(key, q0, q2, q3, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), nrm)
	if caps:
		for end in [[a, pa, -z], [b, pb, z]]:
			var cpt: Vector3 = end[0]
			var prof: Array = end[1]
			for i in n:
				var j := (i + 1) % n
				var pi: Vector2 = prof[i]
				var pj: Vector2 = prof[j]
				_tri(key, cpt, cpt + x * pi.x + y * pi.y, cpt + x * pj.x + y * pj.y, Vector2(0.5, 0.5),
					Vector2(0.5 + pi.x, 0.5 + pi.y), Vector2(0.5 + pj.x, 0.5 + pj.y), end[2])


static func _ring(r: float, sides: int, rot := 0.0) -> Array:
	var out: Array = []
	for k in sides:
		var a := TAU * float(k) / float(sides) + rot
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


static func _oct(hx: float, hy: float, ch: float) -> Array:
	ch = minf(ch, minf(hx, hy) * 0.9)
	return [Vector2(hx - ch, hy), Vector2(hx, hy - ch), Vector2(hx, -hy + ch), Vector2(hx - ch, -hy),
		Vector2(-hx + ch, -hy), Vector2(-hx, -hy + ch), Vector2(-hx, hy - ch), Vector2(-hx + ch, hy)]


## An upright cylinder (or a cone when r_top differs) from `foot`.
func _cyl(key: String, foot: Vector3, r: float, h: float, sides := 10, r_top := -1.0, caps := true) -> void:
	_loft(key, foot, foot + Vector3(0, h, 0), _ring(r, sides), _ring(r if r_top < 0.0 else r_top, sides), caps, 1.0, Vector3(1, 0, 0))


## A chamfered box: foot centre c, size, chamfer `ch` on the four edges along the longest horizontal axis.
func _cbox(key: String, c: Vector3, size: Vector3, ch: float) -> void:
	if size.x >= size.z:
		var a := c + Vector3(-size.x / 2.0, size.y / 2.0, 0)
		_loft(key, a, a + Vector3(size.x, 0, 0), _oct(size.z / 2.0, size.y / 2.0, ch), _oct(size.z / 2.0, size.y / 2.0, ch))
	else:
		var a := c + Vector3(0, size.y / 2.0, -size.z / 2.0)
		_loft(key, a, a + Vector3(0, 0, size.z), _oct(size.x / 2.0, size.y / 2.0, ch), _oct(size.x / 2.0, size.y / 2.0, ch))


## A rod between two points (square section).
func _rod(key: String, a: Vector3, b: Vector3, r: float, sides := 4) -> void:
	_loft(key, a, b, _ring(r, sides, PI / 4.0), _ring(r, sides, PI / 4.0), false, 2.0)


func _solid(c: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(R, _w(c + Vector3(0, size.y / 2.0, 0)))
	solid.add_child(cs)


func _light(p: Vector3, col: Color, strength := 1.0) -> void:
	isl._light(_w(p), col, strength)


## A usable thing: an invisible box (foot centre, size) with the player's metas. Walk-through (layer 2) unless solid.
func _use(c: Vector3, size: Vector3, prompt: Callable, action: Callable, tip := "use", walk_through := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.transform = Transform3D(R, _w(c + Vector3(0, size.y / 2.0, 0)))
	if walk_through:
		body.collision_layer = 2
		body.collision_mask = 0
	body.set_meta("prompt", func() -> String: return "E: Stand up" if seated else prompt.call())
	body.set_meta("action", func() -> void:
		if seated:
			_stand()
		else:
			action.call())
	body.set_meta("tip", tip)
	add_child(body)
	return body


# --- sitting ------------------------------------------------------------------------------------------

## Seats the player on a seat whose top is `seat` over the floor at local `at`, facing local (du, dv); `back` is
## where he stands up to.
func _sit(at: Vector3, seat: float, du: float, dv: float, back: Vector3) -> void:
	var p = w.player
	if p == null or p.vehicle != null:
		return
	var h := _heading(du, dv)
	p.global_position = _w(at + Vector3(0, seat - SIT_HIPS, 0))
	p.velocity = Vector3.ZERO
	p.rotation.y = h - PI
	if p.hero != null:
		p.hero.rotation.y = PI
	p.pitch = 0.0
	p.cam.rotation.x = 0.0
	p.set_meta("seated", true)
	seated = true
	stand_at = _w(back)


func _stand() -> void:
	seated = false
	var p = w.player
	if p == null:
		return
	p.set_meta("seated", false)
	p.global_position = stand_at


# --- materials --------------------------------------------------------------------------------------

func _island_tex(key: String) -> Texture2D:
	return isl.defs[key]["tex"] if isl.defs.has(key) else ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8))


func _materials() -> void:
	_def("tile", ITex.get_tex("mk_tile", "tile", Color(0.52, 0.58, 0.54)), Color.WHITE, 0.0, 1.2)
	_def("floor", ITex.get_tex("mk_floor", "tile", Color(0.36, 0.34, 0.31)), Color.WHITE, 0.0, 1.6)
	_def("plaster", ITex.get_tex("plaster", "plaster", Color(0.62, 0.6, 0.58)), Color(0.86, 0.8, 0.66), 0.0, 3.0)
	_def("booth_wall", ITex.get_tex("mk_oxblood", "plaster", Color(0.3, 0.17, 0.15)), Color.WHITE, 0.0, 3.0)
	_def("planks", ITex.get_tex("wood_dark_floor", "planks", Color(0.32, 0.2, 0.13)), Color.WHITE, 0.0, 2.4)
	_def("wood", ITex.get_tex("wood", "grain", Color(0.5, 0.36, 0.24)), Color.WHITE, 0.0, 1.2)
	_def("wood_dark", ITex.get_tex("wood_dark", "grain", Color(0.32, 0.2, 0.13)), Color.WHITE, 0.0, 1.2)
	_def("steel", ITex.get_tex("metal", "metal", Color(0.55, 0.58, 0.62)), Color.WHITE, 0.0, 2.0)
	_def("dark_steel", ITex.get_tex("metal", "metal", Color(0.55, 0.58, 0.62)), Color(0.38, 0.38, 0.4), 0.0, 2.0)
	_def("rust", ITex.get_tex("rust", "rust", Color(0.5, 0.3, 0.18)), Color.WHITE, 0.0, 2.0)
	_def("concrete", ITex.get_tex("concrete", "concrete", Color(0.5, 0.5, 0.52)), Color(0.8, 0.78, 0.74), 0.0, 3.0)
	_def("cushion", ITex.get_tex("fabric_wine", "fabric", Color(0.45, 0.14, 0.24)), Color(0.85, 0.7, 0.66), 0.0, 1.0)
	_def("felt", ITex.get_tex("fabric_olive", "fabric", Color(0.32, 0.36, 0.2)), Color(0.7, 0.85, 0.75), 0.0, 1.0)
	_def("plastic", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(0.9, 0.9, 0.88), 0.0, 1.0)
	_def("blue_plastic", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(0.35, 0.45, 0.55), 0.0, 1.0)
	_def("black", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(0.12, 0.12, 0.13), 0.0, 1.0)
	_def("ceramic", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(0.86, 0.84, 0.78), 0.0, 1.0)
	_def("wall_out", _island_tex("stall_wall0"), Color.WHITE, 0.0, 2.5)
	_def("wall_out2", _island_tex("stall_wall1"), Color.WHITE, 0.0, 2.5)
	_def("roof", _island_tex("roof"), Color.WHITE, 0.0, 3.0)
	_def("shutter", _island_tex("kn_shutter"), Color.WHITE, 0.0, 0.0)
	_def("tarp", _island_tex("stall_tarp1"), Color.WHITE, 0.0, 0.0)
	_def("tarp2", _island_tex("stall_tarp3"), Color.WHITE, 0.0, 0.0)
	_def("noren", _island_tex("stall_noren0"), Color.WHITE, 0.0, 0.0)
	_def("menu0", _island_tex("stall_menu0"), Color(1.0, 0.72, 0.5), 0.0, 0.0)
	_def("menu1", _island_tex("stall_menu1"), Color(1.0, 0.72, 0.5), 0.0, 0.0)
	_def("lantern", _island_tex("stall_lantern0"), Color(1.0, 0.75, 0.5), 0.9, 0.0)
	_def("crate", _island_tex("stall_crate0") if isl.defs.has("stall_crate0") else ITex.get_tex("wood", "grain"), Color.WHITE, 0.0, 0.0)
	_def("sign", _island_tex("sign2"), Color(1.0, 0.62, 0.22), 1.0, 0.0)
	_def("sign_dead", _island_tex("sign5"), Color(0.22, 0.2, 0.18), 0.0, 0.0)
	_def("blade", _island_tex("stall_vsign1"), Color(1.0, 0.3, 0.16), 1.0, 0.0)
	_def("bulb", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(1.0, 0.8, 0.52), 1.0, 1.0)
	_def("tube", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(0.86, 0.92, 0.9), 1.0, 1.0)
	_def("coal", ITex.get_tex("rust", "rust", Color(0.5, 0.3, 0.18)), Color(1.0, 0.42, 0.12), 0.9, 1.0)
	_def("red_lamp", ITex.get_tex("plastic", "plastic", Color(0.75, 0.76, 0.8)), Color(0.9, 0.18, 0.1), 0.9, 1.0)
	_def("door_steel", Doors.steel(), Color.WHITE, 0.0, 1.0)
	_def("door_lamp", Doors.white(), Color(1.0, 0.7, 0.35), 1.0, 1.0)
	_def("door_leaf", Doors.leaf("flat", Color(0.9, 0.55, 0.2)), Color(0.8, 0.78, 0.74), 0.0, 0.0)
	_def("ice", MTex.get_tex("ice"), Color.WHITE, 0.0, 0.6)
	_def("fish", MTex.get_tex("fish"), Color.WHITE, 0.0, 0.0)
	_def("board", MTex.get_tex("board"), Color.WHITE, 0.0, 0.0)
	_def("feeds", MTex.get_tex("feeds"), Color(0.8, 1.0, 0.9), 0.0, 0.0)
	_def("cards", MTex.get_tex("cards"), Color.WHITE, 0.0, 0.0)
	_def("ledger", MTex.get_tex("ledger"), Color.WHITE, 0.0, 0.0)
	_def("notes", MTex.get_tex("notes"), Color.WHITE, 0.0, 0.0)
	_def("beads", MTex.get_tex("beads"), Color.WHITE, 0.0, 0.0, 0.5)
	_def("rug", MTex.get_tex("rug"), Color(0.72, 0.62, 0.58), 0.0, 0.0)


func _commit() -> void:
	for key: String in batches:
		var d: Array = defs[key]
		var m: ShaderMaterial = w.mat(d[0], Vector2.ONE, d[1], d[2], d[4])
		m.set_shader_parameter("ambient", AMBIENT)
		var mi := MeshInstance3D.new()
		mi.name = "mk_" + key
		mi.mesh = (batches[key] as SurfaceTool).commit()
		mi.material_override = m
		mi.visibility_range_end = 260.0
		add_child(mi)
		mats.append(m)
	batches.clear()
	if OS.get_environment("LOWLIGHT_STORY_STATS") != "":
		print("market: %d triangles, %d materials, %d solid shapes" % [tris, mats.size(), solid.get_child_count()])


# --- the building ---------------------------------------------------------------------------------

## Floor slabs, walls, ceiling, roof, front piers, fascia, awning, the booth's shuttered front, the party wall with
## its curtained doorway, the back wall with the bar's back door.
func _shell() -> void:
	# Floors: tile in the bar, planks in the booth; the slab's top is level with the pavement.
	_box("floor", Vector3((U0 + UW) / 2.0, YARD, (V0 - 0.3 + V1) / 2.0), Vector3(UW - U0, FL - YARD, V1 - V0 + 0.3), -1.0, "b", true)
	_box("planks", Vector3((UW + U1) / 2.0, YARD, (V0 + V1) / 2.0), Vector3(U1 - UW, FL - YARD + 0.004, V1 - V0), -1.0, "b", true)
	var wh := CEIL - FL
	# Outer walls (outside faces in render, inside faces in tile / oxblood), drawn as thin skins on one solid core.
	# West wall.
	_box("wall_out", Vector3(U0 + T / 2.0, YARD, (V0 + V1) / 2.0), Vector3(T, CEIL + 0.3 - YARD, V1 - V0), -1.0, "b,u+,t", true)
	_box("tile", Vector3(U0 + T + 0.01, FL, (V0 + V1) / 2.0), Vector3(0.02, 1.3, V1 - V0 - 0.4), -1.0, "b,u-,t,v-,v+")
	_box("plaster", Vector3(U0 + T + 0.005, FL + 1.3, (V0 + V1) / 2.0), Vector3(0.01, wh - 1.3, V1 - V0 - 0.4), -1.0, "b,u-,v-,v+")
	# East wall (the booth's).
	_box("wall_out", Vector3(U1 - T / 2.0, YARD, (V0 + V1) / 2.0), Vector3(T, CEIL + 0.3 - YARD, V1 - V0), -1.0, "b,u-,t", true)
	_box("booth_wall", Vector3(U1 - T - 0.005, FL, (V0 + V1) / 2.0), Vector3(0.01, wh, V1 - V0 - 0.4), -1.0, "b,u+,v-,v+")
	# Back wall, with the back door's opening in the kitchen (u -22.95 .. -22.05).
	var dl := -22.95
	var dr := -22.05
	var dh := 2.1
	for span in [[U0, dl], [dr, U1]]:
		var a: float = span[0]
		var b: float = span[1]
		_box("wall_out2", Vector3((a + b) / 2.0, YARD, V1 - T / 2.0), Vector3(b - a, CEIL + 0.3 - YARD, T), -1.0, "b,v-,t", true)
	_box("wall_out2", Vector3((dl + dr) / 2.0, FL + dh, V1 - T / 2.0), Vector3(dr - dl, CEIL + 0.3 - FL - dh, T), -1.0, "b,v-,t", true)
	_box("steel", Vector3((U0 + T + dl) / 2.0, FL, V1 - T - 0.005), Vector3(dl - U0 - T, 1.6, 0.01), -1.0, "b,v+,u-,u+")
	_box("plaster", Vector3((U0 + T + dl) / 2.0, FL + 1.6, V1 - T - 0.005), Vector3(dl - U0 - T, wh - 1.6, 0.01), -1.0, "b,v+,u-,u+")
	_box("tile", Vector3((dr + UW - T / 2.0) / 2.0, FL, V1 - T - 0.005), Vector3(UW - T / 2.0 - dr, 1.3, 0.01), -1.0, "b,v+,u-,u+,t")
	_box("plaster", Vector3((dr + UW - T / 2.0) / 2.0, FL + 1.3, V1 - T - 0.005), Vector3(UW - T / 2.0 - dr, wh - 1.3, 0.01), -1.0, "b,v+,u-,u+")
	_box("booth_wall", Vector3((UW + T / 2.0 + U1 - T) / 2.0, FL, V1 - T - 0.005), Vector3(U1 - T - UW - T / 2.0, wh, 0.01), -1.0, "b,v+,u-,u+")
	_back_door(dl, dr, dh)
	# The party wall, with the curtained doorway (v 9.0 .. 10.2) near the front.
	var d0 := 9.0
	var d1 := 10.2
	var ph := 2.15
	for span in [[V0 + T, d0], [d1, V1 - T]]:
		var a: float = span[0]
		var b: float = span[1]
		_box("tile", Vector3(UW - T / 2.0, FL, (a + b) / 2.0), Vector3(0.01, 1.3, b - a), -1.0, "b,u+,v-,v+,t")
		_box("plaster", Vector3(UW - T / 2.0, FL + 1.3, (a + b) / 2.0), Vector3(0.01, wh - 1.3, b - a), -1.0, "b,u+,v-,v+")
		_box("booth_wall", Vector3(UW + T / 2.0, FL, (a + b) / 2.0), Vector3(0.01, wh, b - a), -1.0, "b,u-,v-,v+")
		_solid(Vector3(UW, FL, (a + b) / 2.0), Vector3(T, wh, b - a))
	_box("plaster", Vector3(UW - T / 2.0, FL + ph, (d0 + d1) / 2.0), Vector3(0.01, wh - ph, d1 - d0), -1.0, "b,u+,v-,v+")
	_box("booth_wall", Vector3(UW + T / 2.0, FL + ph, (d0 + d1) / 2.0), Vector3(0.01, wh - ph, d1 - d0), -1.0, "u-,v-,v+")
	_box("wood_dark", Vector3(UW, FL + ph, (d0 + d1) / 2.0), Vector3(T + 0.06, 0.1, d1 - d0 + 0.12), -1.0, "")
	for v in [d0 - 0.03, d1 + 0.03]:
		_box("wood_dark", Vector3(UW, FL, v), Vector3(T + 0.06, ph, 0.06), -1.0, "b")
	# Bead strands across the doorway: cut-out sheets, both sides, nothing solid.
	var n := 16
	for k in n:
		var v := d0 + 0.05 + (d1 - d0 - 0.1) * (float(k) + 0.5) / float(n)
		var sway := 0.03 * sin(float(k) * 1.7)
		var top := Vector3(UW + sway, FL + ph - 0.02, v)
		_quad("beads", top + Vector3(0, -2.0, -0.035), top + Vector3(0, -2.0, 0.035), top + Vector3(0, 0, 0.035), top + Vector3(0, 0, -0.035),
			Vector3(1, 0, 0), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], true)
	# Ceiling (plaster in the bar, oxblood in the booth) and the roof over both.
	_box("plaster", Vector3((U0 + UW) / 2.0, CEIL, (V0 + V1) / 2.0), Vector3(UW - U0 - T, 0.02, V1 - V0 - T), -1.0, "t,u-,u+,v-,v+,x")
	_quad("plaster", Vector3(U0 + T, CEIL, V0), Vector3(UW, CEIL, V0), Vector3(UW, CEIL, V1 - T), Vector3(U0 + T, CEIL, V1 - T), Vector3(0, -1, 0),
		[Vector2(0, 0), Vector2(3, 0), Vector2(3, 2.3), Vector2(0, 2.3)])
	_quad("booth_wall", Vector3(UW, CEIL - 0.1, V0), Vector3(U1 - T, CEIL - 0.1, V0), Vector3(U1 - T, CEIL - 0.1, V1 - T), Vector3(UW, CEIL - 0.1, V1 - T), Vector3(0, -1, 0),
		[Vector2(0, 0), Vector2(2.4, 0), Vector2(2.4, 2.3), Vector2(0, 2.3)])
	_box("roof", Vector3((U0 + U1) / 2.0, CEIL, (V0 + V1) / 2.0), Vector3(U1 - U0, 0.3, V1 - V0), -1.0, "b", true)
	_box("concrete", Vector3((U0 + U1) / 2.0, CEIL + 0.3, V0 + 0.1), Vector3(U1 - U0, 0.35, 0.2), -1.0, "b")
	_box("concrete", Vector3((U0 + U1) / 2.0, CEIL + 0.3, V1 - 0.1), Vector3(U1 - U0, 0.35, 0.2), -1.0, "b")
	_box("concrete", Vector3(U0 + 0.1, CEIL + 0.3, (V0 + V1) / 2.0), Vector3(0.2, 0.35, V1 - V0 - 0.4), -1.0, "b")
	_box("concrete", Vector3(U1 - 0.1, CEIL + 0.3, (V0 + V1) / 2.0), Vector3(0.2, 0.35, V1 - V0 - 0.4), -1.0, "b")
	_rooftop()
	# The bar's open front: piers either side, a rolled shutter box, the fascia sign, noren, an awning.
	var bu0 := U0 + T
	var bu1 := UW - 0.25
	_box("wall_out", Vector3(U0 + 0.25, YARD, V0 + 0.15), Vector3(0.5, CEIL + 0.3 - YARD, 0.3), -1.0, "b,t", true)
	_box("wall_out", Vector3(UW, YARD, V0 + 0.15), Vector3(0.5, CEIL + 0.3 - YARD, 0.3), -1.0, "b,t", true)
	_box("wall_out", Vector3((U0 + UW) / 2.0, 2.6, V0 + 0.15), Vector3(UW - U0, CEIL + 0.3 - 2.6, 0.3), -1.0, "b,t")
	_box("dark_steel", Vector3((bu0 + bu1) / 2.0, 2.3, V0 + 0.2), Vector3(bu1 - bu0, 0.3, 0.32), -1.0, "")
	_cbox("sign", Vector3((U0 + UW) / 2.0, 2.68, V0 - 0.1), Vector3(UW - U0 - 0.6, 0.6, 0.18), 0.03)
	_box("dark_steel", Vector3((U0 + UW) / 2.0, 2.64, V0 - 0.1), Vector3(UW - U0 - 0.5, 0.04, 0.24), -1.0, "")
	_box("dark_steel", Vector3((U0 + UW) / 2.0, 3.28, V0 - 0.1), Vector3(UW - U0 - 0.5, 0.04, 0.24), -1.0, "")
	var panels := 5
	var pw := (bu1 - bu0 - 0.2) / float(panels)
	for k in panels:
		if k == 2:
			continue   # the middle panel is tied back: the way in
		var u := bu0 + 0.1 + pw * (float(k) + 0.5)
		_quad("noren", Vector3(u - pw / 2.0 + 0.02, 1.82, V0 + 0.04), Vector3(u + pw / 2.0 - 0.02, 1.82, V0 + 0.04),
			Vector3(u + pw / 2.0 - 0.02, 2.3, V0 + 0.04), Vector3(u - pw / 2.0 + 0.02, 2.3, V0 + 0.04), Vector3(0, 0, -1), [Vector2(float(k) / panels, 1), Vector2(float(k + 1) / panels, 1), Vector2(float(k + 1) / panels, 0), Vector2(float(k) / panels, 0)], true)
	_rod("wood_dark", Vector3(bu0, 2.3, V0 + 0.02), Vector3(bu1, 2.3, V0 + 0.02), 0.02)
	# Awning: a tarp on two arms, short where a street lamp stands close.
	var reach := 1.0
	for f: Vector2 in lamps_local:
		if f.x > U0 - 0.6 and f.x < UW + 0.6 and f.y > V0 - 1.6 and f.y < V0:
			reach = minf(reach, maxf(0.4, V0 - f.y - 0.35))
	_quad("tarp", Vector3(U0, 2.62, V0), Vector3(UW + 0.25, 2.62, V0), Vector3(UW + 0.25, 2.38, V0 - reach), Vector3(U0, 2.38, V0 - reach),
		Vector3(0, 1, -0.3), [Vector2(0, 0), Vector2(3, 0), Vector2(3, 1), Vector2(0, 1)], true)
	for u in [U0 + 0.1, UW + 0.15]:
		_rod("dark_steel", Vector3(u, 2.62, V0), Vector3(u, 2.38, V0 - reach), 0.015)
	# Two paper lanterns at the front corners.
	for u in [U0 + 0.6, UW - 0.6]:
		_cyl("lantern", Vector3(u, 1.95, V0 - 0.25), 0.17, 0.42, 10, 0.17)
		_cyl("dark_steel", Vector3(u, 2.37, V0 - 0.25), 0.06, 0.04, 6)
		_rod("dark_steel", Vector3(u, 2.41, V0 - 0.25), Vector3(u, 2.62, V0 - 0.05), 0.008)
		_light(Vector3(u, 2.1, V0 - 0.3), Color(1.0, 0.62, 0.32), 0.55)
	# A blade sign standing off the west corner.
	_cbox("blade", Vector3(U0 + 0.1, 3.7, V0 - 0.5), Vector3(0.14, 1.9, 0.75), 0.02)
	_rod("dark_steel", Vector3(U0 + 0.1, 4.2, V0 - 0.1), Vector3(U0 + 0.1, 4.2, V0 + 0.2), 0.02)
	_rod("dark_steel", Vector3(U0 + 0.1, 5.4, V0 - 0.1), Vector3(U0 + 0.1, 5.4, V0 + 0.2), 0.02)
	_light(Vector3(U0 - 0.3, 4.6, V0 - 0.6), Color(1.0, 0.32, 0.18), 0.4)
	# The booth's front: a solid wall behind a pulled-down, tagged roller shutter, a dead sign over it.
	_box("wall_out", Vector3((UW + U1) / 2.0, YARD, V0 + T / 2.0), Vector3(U1 - UW, CEIL + 0.3 - YARD, T), -1.0, "b,t,v+", true)
	_box("booth_wall", Vector3((UW + U1) / 2.0, FL, V0 + T + 0.005), Vector3(U1 - UW - T, CEIL - FL, 0.01), -1.0, "b,v-,u-,u+")
	_quad("shutter", Vector3(UW + 0.35, 0.06, V0 - 0.04), Vector3(U1 - 0.35, 0.06, V0 - 0.04), Vector3(U1 - 0.35, 2.4, V0 - 0.04), Vector3(UW + 0.35, 2.4, V0 - 0.04), Vector3(0, 0, -1))
	_box("dark_steel", Vector3((UW + U1) / 2.0, 2.4, V0 - 0.1), Vector3(U1 - UW - 0.6, 0.28, 0.22), -1.0, "")
	for u in [UW + 0.3, U1 - 0.3]:
		_box("dark_steel", Vector3(u, YARD, V0 - 0.05), Vector3(0.08, 2.42, 0.1), -1.0, "b")
	_cbox("sign_dead", Vector3((UW + U1) / 2.0, 2.72, V0 - 0.08), Vector3(U1 - UW - 1.4, 0.48, 0.14), 0.03)
	_box("dark_steel", Vector3(UW + 1.0, 0.06, V0 - 0.08), Vector3(0.14, 0.08, 0.1), -1.0, "")   # the shutter's padlock hasp


func _rooftop() -> void:
	var y := CEIL + 0.3
	# An AC unit and a condenser over the kitchen, a tank on legs over the booth, the hood's flue.
	_cbox("steel", Vector3(-27.0, y, 13.6), Vector3(1.1, 0.75, 0.7), 0.04)
	_cyl("dark_steel", Vector3(-27.0, y + 0.75, 13.6), 0.28, 0.03, 12)
	_cbox("steel", Vector3(-24.6, y, 14.1), Vector3(0.8, 0.55, 0.55), 0.03)
	for c in [Vector2(-17.6, 12.6), Vector2(-16.4, 12.6), Vector2(-17.6, 13.8), Vector2(-16.4, 13.8)]:
		_rod("rust", Vector3(c.x, y, c.y), Vector3(c.x, y + 0.7, c.y), 0.04)
	_cyl("blue_plastic", Vector3(-17.0, y + 0.7, 13.2), 0.75, 1.1, 14)
	_cyl("dark_steel", Vector3(-27.8, CEIL, 14.5), 0.16, 1.4, 8)
	_cyl("dark_steel", Vector3(-27.8, CEIL + 1.4, 14.5), 0.24, 0.12, 8, 0.05)
	_rod("rust", Vector3(-30.2, y + 0.1, 15.3), Vector3(-30.2, YARD, 15.3), 0.04, 6)   # downpipe


func _back_door(dl: float, dr: float, dh: float) -> void:
	var foot := Vector3((dl + dr) / 2.0, FL, V1 - T / 2.0)
	var width := dr - dl - 0.06
	Doors.frame(func(c: Vector3, s: Vector3, key) -> void: _cbx(str(key), c, s), "door_steel", "door_lamp", foot, false, width, dh - 0.06, T + 0.06, 0.05, 0.06)
	# The leaf hangs in its own pivot (hinge at the west jamb) so it can swing out into the yard.
	var pivot := Node3D.new()
	pivot.name = "BackDoor"
	pivot.transform = Transform3D(R, _w(Vector3(dl + 0.03, FL, V1 - 0.04)))
	add_child(pivot)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, dh - 0.08, 0.05)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m: ShaderMaterial = w.mat(defs["door_leaf"][0], Vector2(3, 2), Color(0.85, 0.82, 0.78))
	m.set_shader_parameter("ambient", AMBIENT)
	mats.append(m)
	mi.material_override = m
	mi.position = Vector3(width / 2.0, (dh - 0.08) / 2.0, 0)
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.add_child(mi)
	body.position = mi.position
	mi.position = Vector3.ZERO
	pivot.add_child(body)
	var open := [false]
	body.set_meta("tip", "use")
	body.set_meta("prompt", func() -> String: return "E: Close the back door" if open[0] else "E: Open the back door")
	body.set_meta("action", func() -> void:
		open[0] = not open[0]
		var tw := create_tween()
		tw.tween_property(pivot, "rotation:y", pivot.rotation.y + (-1.0 if open[0] else 1.0) * deg_to_rad(100.0), 0.45))


# --- the noodle bar -------------------------------------------------------------------------------

func _noodle_bar() -> void:
	var cu0 := U0 + T          # the counter runs from the west wall
	var cu1 := -23.0
	# Counter: slatted front, chamfered top overhanging the stools, a raised pass at the back, a foot rail.
	_box("wood_dark", Vector3((cu0 + cu1) / 2.0, FL, 11.22), Vector3(cu1 - cu0, 0.92, 0.56), -1.0, "b", true)
	for k in int((cu1 - cu0) / 0.18):
		var u := cu0 + 0.09 + float(k) * 0.18
		_box("wood", Vector3(u, FL + 0.06, 10.93), Vector3(0.12, 0.82, 0.03), -1.0, "b,t")
	_cbox("wood", Vector3((cu0 + cu1) / 2.0, FL + 0.92, 11.12), Vector3(cu1 - cu0 + 0.04, 0.06, 0.8), 0.02)
	_cbox("steel", Vector3((cu0 + cu1) / 2.0, FL + 0.98, 11.45), Vector3(cu1 - cu0, 0.24, 0.16), 0.02)
	_rod("steel", Vector3(cu0, FL + 0.2, 10.78), Vector3(cu1, FL + 0.2, 10.78), 0.02, 8)
	_box("wood_dark", Vector3(cu1 - 0.05, FL, 11.12), Vector3(0.1, 0.98, 0.8), -1.0, "b")   # the end post
	# On the counter: a row of things for each seat and bowls on the pass.
	for k in 7:
		var u := -29.15 + float(k) * 0.82
		if k % 2 == 0:
			_cyl("ceramic", Vector3(u + 0.22, FL + 0.95, 11.0), 0.05, 0.11, 8, 0.045)   # a cup
		_box("wood", Vector3(u - 0.15, FL + 0.95, 11.05), Vector3(0.03, 0.01, 0.22), -1.0, "b")   # chopsticks
	for k in 6:
		var u := -29.3 + float(k) * 1.05
		_cyl("ceramic", Vector3(u, FL + 1.22, 11.45), 0.11, 0.07, 10, 0.15, true)
		_cyl("ceramic", Vector3(u + 0.32, FL + 1.22, 11.45), 0.11, 0.07, 10, 0.15, true)
		_cyl("ceramic", Vector3(u + 0.32, FL + 1.29, 11.45), 0.11, 0.07, 10, 0.15, true)
	# Condiments: a caddy every two seats.
	for k in 3:
		var u := -28.6 + float(k) * 1.7
		_box("dark_steel", Vector3(u, FL + 0.95, 11.3), Vector3(0.22, 0.04, 0.12), -1.0, "b")
		_cyl("red_lamp" if k == 1 else "ceramic", Vector3(u - 0.06, FL + 0.99, 11.3), 0.03, 0.14, 6)
		_cyl("black", Vector3(u + 0.06, FL + 0.99, 11.3), 0.03, 0.16, 6)
	# Stools.
	for k in 7:
		_stool(Vector3(-29.15 + float(k) * 0.82, FL, 10.42), k)
	# The counter you eat at: solid, with a tall reach above it so a look from a stool or standing finds it.
	var bar := _use(Vector3((cu0 + cu1) / 2.0, FL + 0.95, 11.15), Vector3(cu1 - cu0, 0.9, 0.7),
		func() -> String: return "E: Eat at the counter (%d cr)" % Game.FOOD_COST,
		func() -> void:
			Game.buy_food()
			if w.player != null and w.player.has_method("perform"):
				w.player.perform("eat", Callable(), false, Vector4.ZERO, 0.0, 4.0), "food")
	# The kitchen buys fish off the counter (fishing.gd wraps the use: with fish in the cooler it opens a buyer's list).
	bar.set_meta("fish_buyer", {"name": "NOODLE BAR", "rate": 0.85, "own": "EAT AT THE COUNTER  (%d CR)" % Game.FOOD_COST})
	bar.add_to_group("fish_buyer")
	# Menu boards hung over the counter, facing the stools.
	for k in 4:
		var u := -29.25 + float(k) * 1.42
		var key := "menu%d" % (k % 2)
		_cbox("wood_dark", Vector3(u, 1.98, 11.62), Vector3(1.28, 0.64, 0.05), 0.01)
		_quad(key, Vector3(u - 0.6, 2.01, 11.59), Vector3(u + 0.6, 2.01, 11.59), Vector3(u + 0.6, 2.59, 11.59), Vector3(u - 0.6, 2.59, 11.59), Vector3(0, 0, -1))
		for s in [-0.5, 0.5]:
			_rod("dark_steel", Vector3(u + s, 2.62, 11.62), Vector3(u + s, CEIL, 11.62), 0.006)
	_use(Vector3(-27.1, 1.95, 11.62), Vector3(5.7, 0.7, 0.12), func() -> String: return "E: Read the menu",
		func() -> void: Game.message.emit("KILN RED, broth of bones and chilli. SALT LINE, clear and cheap. Ask about the fish. %d cr a bowl." % Game.FOOD_COST))
	# The kitchen: a steel bench of burners and pots along the back wall, a hood, a fridge, shelves, a prep table.
	_box("steel", Vector3(-26.2, FL, 14.67), Vector3(5.6, 0.9, 0.62), -1.0, "b", true)
	_box("dark_steel", Vector3(-26.2, FL, 14.4), Vector3(5.6, 0.12, 0.08), -1.0, "b")
	var pots := [[-28.3, 0.27, 0.46], [-27.35, 0.24, 0.38], [-26.45, 0.22, 0.34]]
	for p in pots:
		var u: float = p[0]
		_cyl("black", Vector3(u, FL + 0.9, 14.68), 0.24, 0.05, 8)
		_cyl("coal", Vector3(u, FL + 0.95, 14.68), 0.12, 0.01, 8)
		_cyl("steel", Vector3(u, FL + 0.96, 14.68), p[1], p[2], 14, -1.0, false)
		_cyl("dark_steel", Vector3(u, FL + 0.96 + p[2] - 0.02, 14.68), p[1] - 0.015, 0.02, 14)   # the broth
		for s in [-1.0, 1.0]:
			_box("dark_steel", Vector3(u + s * (p[1] + 0.03), FL + 0.96 + p[2] - 0.08, 14.68), Vector3(0.06, 0.03, 0.1), -1.0, "")
		steam.append(_w(Vector3(u, FL + 1.0 + p[2], 14.68)))
	_rod("steel", Vector3(-27.35, FL + 1.3, 14.55), Vector3(-27.6, FL + 1.65, 14.9), 0.012, 6)   # a ladle
	# The wok burner and the prep board.
	_cyl("black", Vector3(-25.1, FL + 0.9, 14.68), 0.26, 0.08, 10)
	_cyl("dark_steel", Vector3(-25.1, FL + 0.98, 14.68), 0.12, 0.12, 12, 0.3, false)
	_rod("wood_dark", Vector3(-24.8, FL + 1.08, 14.6), Vector3(-24.45, FL + 1.12, 14.45), 0.02, 6)
	_cbox("wood", Vector3(-24.0, FL + 0.9, 14.65), Vector3(0.6, 0.05, 0.4), 0.01)
	_box("steel", Vector3(-23.95, FL + 0.95, 14.6), Vector3(0.28, 0.005, 0.07), -1.0, "b")   # a cleaver
	# The hood over the pots and its duct.
	_box("steel", Vector3(-27.4, 2.05, 14.55), Vector3(3.0, 0.35, 0.9), -1.0, "", true)
	_quad("steel", Vector3(-28.9, 2.05, 14.1), Vector3(-25.9, 2.05, 14.1), Vector3(-25.9, 2.4, 14.1), Vector3(-28.9, 2.4, 14.1), Vector3(0, 0, -1))
	_box("dark_steel", Vector3(-27.8, 2.4, 14.55), Vector3(0.36, CEIL - 2.4, 0.36), -1.0, "b,t")
	_box("tube", Vector3(-27.4, 2.03, 14.55), Vector3(2.6, 0.02, 0.06), -1.0, "t")
	_light(Vector3(-27.4, 1.8, 14.3), Color(0.9, 0.95, 0.9), 0.55)
	# A tall fridge in the west corner.
	_cbox("steel", Vector3(-29.75, FL, 14.4), Vector3(0.82, 1.95, 0.72), 0.03)
	_box("dark_steel", Vector3(-29.75, FL + 0.95, 14.03), Vector3(0.78, 0.02, 0.01), -1.0, "b")
	_rod("dark_steel", Vector3(-29.45, FL + 1.2, 14.0), Vector3(-29.45, FL + 1.7, 14.0), 0.015)
	_solid(Vector3(-29.75, FL, 14.4), Vector3(0.82, 1.95, 0.72))
	# Shelves over the wok: tins, jars, stacked bowls, bottles.
	for s in 2:
		var y := FL + 1.5 + float(s) * 0.45
		_box("wood", Vector3(-24.4, y, 14.85), Vector3(1.8, 0.04, 0.3), -1.0, "b")
		for k in 6:
			var u := -25.15 + float(k) * 0.3
			var hh := 0.04 * absf(sin(float(k * 3 + s) * 2.1))
			match (k + s) % 3:
				0: _cyl("steel", Vector3(u, y + 0.04, 14.85), 0.07, 0.16 + hh, 8)
				1: _cyl("ceramic", Vector3(u, y + 0.04, 14.85), 0.1, 0.18, 10, 0.12)
				_: _cyl("black", Vector3(u, y + 0.04, 14.85), 0.035, 0.24 + hh, 6, 0.02)
	# A prep table in the kitchen, a crate of greens, a sack of noodles, a gas bottle.
	_cbox("steel", Vector3(-28.3, FL + 0.85, 12.75), Vector3(1.4, 0.04, 0.6), 0.01)
	for c in [Vector2(-28.95, 12.5), Vector2(-27.65, 12.5), Vector2(-28.95, 13.0), Vector2(-27.65, 13.0)]:
		_rod("steel", Vector3(c.x, FL, c.y), Vector3(c.x, FL + 0.85, c.y), 0.018, 6)
	_box("steel", Vector3(-28.3, FL + 0.25, 12.75), Vector3(1.3, 0.02, 0.5), -1.0, "b")
	_solid(Vector3(-28.3, FL, 12.75), Vector3(1.4, 0.9, 0.6))
	for k in 4:
		_box("ceramic", Vector3(-28.75 + float(k) * 0.12, FL + 0.89, 12.65), Vector3(0.09, 0.15 - float(k) * 0.02, 0.09), -1.0, "b")
	_box("crate", Vector3(-27.7, FL + 0.27, 12.75), Vector3(0.5, 0.25, 0.38), 0.0, "b")
	_box("plastic", Vector3(-23.6, FL, 12.9), Vector3(0.45, 0.55, 0.35), -1.0, "b", true)
	_cyl("rust", Vector3(-23.55, FL, 13.65), 0.15, 0.55, 10, 0.12)
	# The bar's lights: a tube over the counter, two shaded bulbs over the stools.
	_box("tube", Vector3(-26.6, CEIL - 0.06, 12.4), Vector3(1.5, 0.04, 0.06), -1.0, "t")
	_box("dark_steel", Vector3(-26.6, CEIL - 0.03, 12.4), Vector3(1.6, 0.03, 0.12), -1.0, "")
	_light(Vector3(-26.6, 2.6, 12.5), Color(0.88, 0.94, 0.92), 0.6)
	for u in [-28.4, -25.2]:
		_shade(Vector3(u, 2.25, 10.6), Color(1.0, 0.72, 0.42), 0.75)
	# A standing ledge along the west wall by the door, with a calendar and a shrine shelf above it.
	_cbox("wood", Vector3(U0 + T + 0.15, FL + 1.05, 9.7), Vector3(0.3, 0.04, 1.2), 0.01)
	_quad("menu1", Vector3(U0 + T + 0.02, 1.45, 9.3), Vector3(U0 + T + 0.02, 1.45, 10.1), Vector3(U0 + T + 0.02, 2.0, 10.1), Vector3(U0 + T + 0.02, 2.0, 9.3), Vector3(1, 0, 0))
	_shrine(Vector3(U0 + T + 0.12, 2.25, 12.0), Vector3(1, 0, 0))


## A bar stool: a cast foot, a post, a foot ring, a padded round seat; usable (sit at the counter).
func _stool(at: Vector3, k: int) -> void:
	_cyl("dark_steel", at, 0.2, 0.03, 10, 0.17)
	_cyl("steel", at + Vector3(0, 0.03, 0), 0.03, STOOL_H - 0.1, 6)
	_loft("dark_steel", at + Vector3(0, 0.26, 0), at + Vector3(0, 0.285, 0), _ring(0.13, 10), _ring(0.13, 10), true)
	_cyl("dark_steel", at + Vector3(0, STOOL_H - 0.08, 0), 0.07, 0.03, 8)
	_cyl("cushion", at + Vector3(0, STOOL_H - 0.06, 0), 0.17, 0.06, 12, 0.16)
	var back := at + Vector3(0, 0, -0.75)
	_use(at, Vector3(0.4, STOOL_H + 0.1, 0.4), func() -> String: return "E: Sit at the counter",
		func() -> void: _sit(at, STOOL_H, 0.0, 1.0, back))


## A shaded bulb hung on a cord from the ceiling, with its light.
func _shade(at: Vector3, col: Color, strength: float) -> void:
	_rod("black", at + Vector3(0, 0.2, 0), Vector3(at.x, CEIL, at.z), 0.006)
	_cyl("dark_steel", at, 0.2, 0.2, 12, 0.05, false)
	_cyl("dark_steel", at + Vector3(0, 0.2, 0), 0.05, 0.03, 8)
	_cyl("bulb", at + Vector3(0, 0.02, 0), 0.05, 0.08, 8, 0.03)
	_light(at + Vector3(0, -0.15, 0), col, strength)


## A small shrine shelf on a wall (`out` points into the room): a red lamp, an offering, incense.
func _shrine(at: Vector3, out: Vector3) -> void:
	var side := Vector3(-out.z, 0, out.x)
	_box("wood_dark", at - out * 0.0 + Vector3(0, 0, 0), Vector3(0.3 if absf(out.x) > 0.5 else 0.6, 0.04, 0.6 if absf(out.x) > 0.5 else 0.3), -1.0, "")
	_cbox("wood_dark", at + Vector3(0, 0.04, 0) + out * -0.05, Vector3(0.18 if absf(out.x) > 0.5 else 0.36, 0.34, 0.36 if absf(out.x) > 0.5 else 0.18), 0.02)
	_cyl("red_lamp", at + Vector3(0, 0.04, 0) + out * 0.08 + side * 0.18, 0.04, 0.1, 8)
	_cyl("ceramic", at + Vector3(0, 0.04, 0) + out * 0.08 - side * 0.16, 0.05, 0.06, 8, 0.07)
	_rod("wood", at + Vector3(0, 0.1, 0) + out * 0.08 - side * 0.16, at + Vector3(0, 0.3, 0) + out * 0.08 - side * 0.16, 0.004)
	_light(at + Vector3(0, 0.2, 0) + out * 0.2, Color(1.0, 0.25, 0.12), 0.25)


# --- Tally's back booth ------------------------------------------------------------------------------

func _booth() -> void:
	var cu := -17.6          # the booth's middle (u)
	# The horseshoe: a back bench along the back wall and two arms, tufted cushions, a dark plinth, high backs.
	var back_v0 := 14.3
	var back_v1 := V1 - T
	var arm_v0 := 12.5
	_box("wood_dark", Vector3(cu, FL, (back_v0 + back_v1) / 2.0), Vector3(3.4, BENCH_H - 0.08, back_v1 - back_v0), -1.0, "b", true)
	_cbox("cushion", Vector3(cu, FL + BENCH_H - 0.1, (back_v0 + back_v1) / 2.0 - 0.02), Vector3(3.3, 0.12, back_v1 - back_v0 - 0.06), 0.04)
	_cbox("cushion", Vector3(cu, FL + BENCH_H, back_v1 - 0.12), Vector3(3.3, 0.66, 0.2), 0.06)
	_cbox("wood_dark", Vector3(cu, FL + BENCH_H + 0.64, back_v1 - 0.12), Vector3(3.42, 0.05, 0.26), 0.02)
	for s in [-1.0, 1.0]:
		var au: float = cu + s * 1.4      # the arm's middle
		var outer: float = cu + s * 1.62
		_box("wood_dark", Vector3(au, FL, (arm_v0 + back_v0) / 2.0), Vector3(0.6, BENCH_H - 0.08, back_v0 - arm_v0), -1.0, "b", true)
		_cbox("cushion", Vector3(au, FL + BENCH_H - 0.1, (arm_v0 + back_v0) / 2.0), Vector3(0.56, 0.12, back_v0 - arm_v0), 0.04)
		_cbox("cushion", Vector3(outer, FL + BENCH_H, (arm_v0 + back_v1) / 2.0), Vector3(0.18, 0.56, back_v1 - arm_v0), 0.05)
		_box("wood_dark", Vector3(outer + s * 0.06, FL, (arm_v0 + back_v1) / 2.0), Vector3(0.12, BENCH_H + 0.6, back_v1 - arm_v0), -1.0, "b", true)
		# Tufting: buttons down the backs.
		for k in 4:
			_cyl("black", Vector3(outer - s * 0.1, FL + BENCH_H + 0.3, arm_v0 + 0.3 + float(k) * 0.5), 0.015, 0.01, 6)
	for k in 6:
		_cyl("black", Vector3(cu - 1.25 + float(k) * 0.5, FL + BENCH_H + 0.32, back_v1 - 0.23), 0.015, 0.01, 6)
	# The rug, the table (a chamfered top on a pedestal).
	_quad("rug", Vector3(cu - 1.3, FL + 0.006, 11.4), Vector3(cu + 1.3, FL + 0.006, 11.4), Vector3(cu + 1.3, FL + 0.006, 14.25), Vector3(cu - 1.3, FL + 0.006, 14.25), Vector3(0, 1, 0))
	var tv0 := 12.8
	var tv1 := 14.05
	var th := 0.68
	var tc := (tv0 + tv1) / 2.0
	_cbox("wood_dark", Vector3(cu, FL + th - 0.06, tc), Vector3(1.8, 0.06, tv1 - tv0), 0.02)
	_quad("felt", Vector3(cu - 0.82, FL + th + 0.001, tv0 + 0.08), Vector3(cu + 0.82, FL + th + 0.001, tv0 + 0.08), Vector3(cu + 0.82, FL + th + 0.001, tv1 - 0.08), Vector3(cu - 0.82, FL + th + 0.001, tv1 - 0.08), Vector3(0, 1, 0),
		[Vector2(0, 0), Vector2(1.6, 0), Vector2(1.6, 1.1), Vector2(0, 1.1)])
	_cyl("dark_steel", Vector3(cu, FL, tc), 0.3, 0.04, 10, 0.24)
	_cyl("dark_steel", Vector3(cu, FL + 0.04, tc), 0.06, th - 0.1, 8)
	_solid(Vector3(cu, FL, tc), Vector3(1.8, th, tv1 - tv0))
	var top := FL + th + 0.002
	# On the table: a spread of cards and chip stacks, the ledger, the cash box, burner phones, an ashtray, a bottle.
	var cards := [[-0.3, 0.0, 0.1, 0], [-0.16, 0.05, -0.15, 1], [0.02, -0.02, 0.2, 2], [0.18, 0.03, -0.05, 3], [0.33, -0.01, 0.12, 0]]
	for c in cards:
		_card(Vector3(cu + c[0], top + 0.002, tc - 0.25 + c[1]), c[2], c[3], false)
	for k in 6:
		_card(Vector3(cu + 0.45, top + 0.002 + float(k) * 0.003, tc + 0.1), 0.3 + float(k) * 0.02, 0, true)
	for k in 5:
		var at := Vector3(cu - 0.55 + float(k % 3) * 0.08, top, tc - 0.05 + float(k / 3) * 0.09)
		_cyl("red_lamp" if k % 2 == 0 else "ceramic", at, 0.028, 0.02 + 0.01 * float(k % 3) * 2.0, 8)
	# The ledger, open (pages, then the cover under them).
	var lc := Vector3(cu - 0.3, top, tc + 0.33)
	_box("black", lc, Vector3(0.46, 0.018, 0.33), -1.0, "b")
	_quad("ledger", lc + Vector3(-0.22, 0.02, -0.15), lc + Vector3(0.22, 0.02, -0.15), lc + Vector3(0.22, 0.02, 0.15), lc + Vector3(-0.22, 0.02, 0.15), Vector3(0, 1, 0),
		[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	_rod("black", lc + Vector3(0.1, 0.025, -0.1), lc + Vector3(0.2, 0.025, 0.05), 0.005, 6)   # a pen
	_use(lc + Vector3(0, -0.02, 0), Vector3(0.5, 0.15, 0.38), func() -> String: return "E: Look at the ledger", _read_ledger)
	# The cash box: open, banded notes inside.
	var bc := Vector3(cu + 0.5, top, tc + 0.38)
	_cbox("dark_steel", bc, Vector3(0.32, 0.1, 0.22), 0.01)
	_quad("dark_steel", bc + Vector3(-0.16, 0.1, 0.11), bc + Vector3(0.16, 0.1, 0.11), bc + Vector3(0.16, 0.3, 0.16), bc + Vector3(-0.16, 0.3, 0.16), Vector3(0, 0.3, -1), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], true)
	for k in 2:
		_quad("notes", bc + Vector3(-0.14 + float(k) * 0.14, 0.104, -0.09), bc + Vector3(0.0 + float(k) * 0.14, 0.104, -0.09), bc + Vector3(0.0 + float(k) * 0.14, 0.104, 0.09), bc + Vector3(-0.14 + float(k) * 0.14, 0.104, 0.09), Vector3(0, 1, 0),
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	_use(bc, Vector3(0.34, 0.3, 0.26), func() -> String: return "E: Look in the cash box",
		func() -> void: Game.message.emit("Tally's float, banded by the hundred. Every band has a name pencilled on it. None of them is yours."))
	# Burner phones in a row, screens lit.
	for k in 3:
		var pc := Vector3(cu + 0.05 + float(k) * 0.12, top, tc + 0.45)
		_cbox("black", pc, Vector3(0.07, 0.015, 0.14), 0.005)
		_box("feeds", pc + Vector3(0, 0.016, -0.01), Vector3(0.05, 0.001, 0.07), 0.0, "b,u-,u+,v-,v+")
	_use(Vector3(cu + 0.17, top, tc + 0.45), Vector3(0.36, 0.08, 0.18), func() -> String: return "E: Look at the phones",
		func() -> void: Game.message.emit("Three burners, one per side. The one on the left buzzes: \"Quay. 03:00. Bring the case.\""))
	_cyl("ceramic", Vector3(cu - 0.65, top, tc + 0.4), 0.07, 0.025, 10, 0.08)   # ashtray
	_cyl("black", Vector3(cu + 0.72, top, tc - 0.4), 0.04, 0.24, 8, 0.035)      # a bottle
	_cyl("black", Vector3(cu + 0.72, top + 0.24, tc - 0.4), 0.015, 0.08, 6)
	_cyl("ceramic", Vector3(cu + 0.6, top, tc - 0.35), 0.03, 0.07, 8)           # a glass
	# The card game: sit in on a hand (the home computer's poker).
	_use(Vector3(cu, top, tc - 0.2), Vector3(1.0, 0.1, 0.5), func() -> String: return "E: Sit in on a hand (poker)", _poker)
	# The lamp over the table.
	_rod("black", Vector3(cu, 2.0, tc), Vector3(cu, CEIL - 0.1, tc), 0.006)
	_cyl("dark_steel", Vector3(cu, 1.62, tc), 0.32, 0.22, 14, 0.08, false)
	_cyl("bulb", Vector3(cu, 1.6, tc), 0.06, 0.08, 8, 0.04)
	_light(Vector3(cu, 1.4, tc), Color(1.0, 0.7, 0.42), 0.95)
	# Seats: the guest's stool in front of the table, and the booth itself.
	var gs := Vector3(cu, FL, 12.08)
	_cyl("wood_dark", gs, 0.2, BENCH_H - 0.05, 10, 0.18)
	_cyl("cushion", gs + Vector3(0, BENCH_H - 0.05, 0), 0.2, 0.05, 12, 0.19)
	_use(gs, Vector3(0.44, BENCH_H + 0.05, 0.44), func() -> String: return "E: Sit across from Tally",
		func() -> void: _sit(gs, BENCH_H, 0.0, 1.0, Vector3(cu, FL, 11.4)))
	var side := Vector3(cu + 1.4, FL, 13.35)
	_use(side, Vector3(0.56, BENCH_H + 0.1, back_v0 - arm_v0 - 0.2), func() -> String: return "E: Slide into the booth",
		func() -> void: _sit(side + Vector3(-0.05, 0, 0), BENCH_H, -1.0, 0.0, Vector3(cu + 0.7, FL, 11.9)))
	# The safe in the back corner (east), with a dial and a handle.
	var sc := Vector3(U1 - T - 0.42, FL, 14.5)
	_cbox("dark_steel", sc, Vector3(0.72, 1.0, 0.76), 0.03)
	_box("steel", sc + Vector3(-0.37, 0.2, 0), Vector3(0.02, 0.6, 0.56), -1.0, "")
	_loft("steel", sc + Vector3(-0.38, 0.68, 0.12), sc + Vector3(-0.42, 0.68, 0.12), _ring(0.06, 12), _ring(0.06, 12), true)
	_rod("steel", sc + Vector3(-0.4, 0.45, -0.1), sc + Vector3(-0.44, 0.45, -0.1), 0.015)
	_rod("steel", sc + Vector3(-0.44, 0.45, -0.1), sc + Vector3(-0.44, 0.3, -0.1), 0.015)
	_solid(sc, Vector3(0.72, 1.0, 0.76))
	_use(sc + Vector3(-0.2, 0, 0), Vector3(0.4, 1.0, 0.76), func() -> String: return "E: Try the safe",
		func() -> void: Game.message.emit("Locked. A dial, a keypad, and a scorch mark where someone already tried."))
	# The screens: a rack of four monitors on the east wall showing the lane's feeds, cables down to a cabinet.
	var wx := U1 - T
	_cbox("wood_dark", Vector3(wx - 0.25, FL, 11.8), Vector3(0.48, 0.78, 2.6), 0.02)
	_solid(Vector3(wx - 0.25, FL, 11.8), Vector3(0.48, 0.78, 2.6))
	_cbox("black", Vector3(wx - 0.3, FL + 0.78, 12.6), Vector3(0.34, 0.12, 0.5), 0.01)   # a recorder
	_box("red_lamp", Vector3(wx - 0.47, FL + 0.84, 12.45), Vector3(0.005, 0.02, 0.02), -1.0, "")
	_cbox("black", Vector3(wx - 0.28, FL + 0.78, 11.2), Vector3(0.28, 0.22, 0.45), 0.02)  # a radio
	for k in 4:
		var mv := 11.25 + float(k % 2) * 0.66
		var my := 1.3 + float(k / 2) * 0.5
		_cbox("black", Vector3(wx - 0.2, my, mv), Vector3(0.36, 0.46, 0.6), 0.03)
		var q := k
		var uv0 := Vector2(float(q % 2) * 0.5, float(q / 2) * 0.5)
		_quad("feeds", Vector3(wx - 0.385, my + 0.06, mv + 0.26), Vector3(wx - 0.385, my + 0.06, mv - 0.26), Vector3(wx - 0.385, my + 0.4, mv - 0.26), Vector3(wx - 0.385, my + 0.4, mv + 0.26), Vector3(-1, 0, 0),
			[Vector2(uv0.x, uv0.y + 0.5), Vector2(uv0.x + 0.5, uv0.y + 0.5), Vector2(uv0.x + 0.5, uv0.y), uv0])
	_box("dark_steel", Vector3(wx - 0.04, 1.2, 11.58), Vector3(0.08, 1.1, 1.5), -1.0, "")
	for k in 5:
		_rod("black", Vector3(wx - 0.05, 1.3, 11.1 + float(k) * 0.25), Vector3(wx - 0.08, FL + 0.8, 11.3 + float(k) * 0.2), 0.008, 4)
	_light(Vector3(wx - 1.0, 1.8, 11.6), Color(0.6, 0.85, 0.75), 0.35)
	_use(Vector3(wx - 0.3, 1.25, 11.58), Vector3(0.5, 1.0, 1.4), func() -> String: return "E: Watch the feeds",
		func() -> void: Game.message.emit("Four feeds: the lane, both gates, the bar's back door. Tally sees you coming before you see him."))
	# Shelves along the party wall: boxes, crates, a filing cabinet; a coat stand; a small shrine.
	var su := UW + T / 2.0 + 0.2
	for k in 4:
		_box("wood", Vector3(su, FL + 0.3 + float(k) * 0.55, 12.9), Vector3(0.38, 0.03, 3.6), -1.0, "")
	for e in [11.1, 14.7]:
		_box("wood_dark", Vector3(su, FL, e), Vector3(0.4, 2.0, 0.05), -1.0, "")
	_solid(Vector3(su, FL, 12.9), Vector3(0.4, 2.0, 3.6))
	var junk := [[0, 11.4, 0.3, 0.25, "crate"], [0, 12.0, 0.4, 0.3, "plastic"], [0, 13.2, 0.5, 0.22, "dark_steel"], [0, 14.2, 0.35, 0.28, "crate"],
		[1, 11.5, 0.6, 0.3, "plastic"], [1, 12.6, 0.3, 0.35, "crate"], [1, 13.6, 0.45, 0.2, "steel"],
		[2, 11.3, 0.25, 0.22, "black"], [2, 12.3, 0.7, 0.3, "crate"], [2, 14.0, 0.4, 0.25, "plastic"],
		[3, 12.0, 0.5, 0.2, "crate"], [3, 13.5, 0.3, 0.3, "dark_steel"]]
	for j in junk:
		var y := FL + 0.3 + float(j[0]) * 0.55 + 0.03
		_box(j[4], Vector3(su, y, j[1]), Vector3(0.32, j[3], j[2]), 0.0 if j[4] == "crate" else -1.0, "b")
	_cbox("dark_steel", Vector3(su - 0.02, FL, 10.65), Vector3(0.44, 1.3, 0.5), 0.02)   # filing cabinet
	for k in 3:
		_box("steel", Vector3(su + 0.21, FL + 0.25 + float(k) * 0.4, 10.65), Vector3(0.01, 0.03, 0.18), -1.0, "")
	_solid(Vector3(su - 0.02, FL, 10.65), Vector3(0.44, 1.3, 0.5))
	_cyl("black", Vector3(-15.0, FL, 9.2), 0.18, 0.03, 8)
	_rod("black", Vector3(-15.0, FL, 9.2), Vector3(-15.0, FL + 1.8, 9.2), 0.015, 6)
	for s in [-1.0, 1.0]:
		_rod("black", Vector3(-15.0, FL + 1.7, 9.2), Vector3(-15.0 + s * 0.15, FL + 1.8, 9.2), 0.01, 4)
	_cbox("cushion", Vector3(-14.9, FL + 0.95, 9.2), Vector3(0.12, 0.75, 0.42), 0.05)   # a coat on it
	_shrine(Vector3(U1 - T - 0.14, 2.0, 9.6), Vector3(-1, 0, 0))
	# Contraband in the front corner: crates under a tarp.
	_box("crate", Vector3(-20.3, FL, 9.2), Vector3(0.7, 0.5, 0.55), 0.0, "b", true)
	_box("crate", Vector3(-20.35, FL + 0.5, 9.25), Vector3(0.6, 0.4, 0.5), 0.0, "b")
	_quad("tarp2", Vector3(-20.7, FL + 0.92, 8.95), Vector3(-19.95, FL + 0.92, 8.95), Vector3(-19.95, FL + 0.6, 9.5), Vector3(-20.7, FL + 0.6, 9.5), Vector3(0, 1, -0.5), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], true)
	# A ceiling fan and a sconce by the curtain.
	var fc := Vector3(cu, CEIL - 0.1, 10.9)
	_rod("black", fc + Vector3(0, -0.3, 0), fc, 0.015, 6)
	_cyl("dark_steel", fc + Vector3(0, -0.4, 0), 0.08, 0.1, 10)
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		_quad("wood_dark", fc + Vector3(0, -0.35, 0) + d * 0.08 - Vector3(-d.z, 0, d.x) * 0.06, fc + Vector3(0, -0.35, 0) + d * 0.6 - Vector3(-d.z, 0, d.x) * 0.07,
			fc + Vector3(0, -0.35, 0) + d * 0.6 + Vector3(-d.z, 0, d.x) * 0.07, fc + Vector3(0, -0.35, 0) + d * 0.08 + Vector3(-d.z, 0, d.x) * 0.06, Vector3(0, -1, 0),
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], true)
	_cyl("red_lamp", Vector3(UW + T / 2.0 + 0.06, 2.0, 10.7), 0.07, 0.18, 8, 0.05)
	_light(Vector3(UW + 0.5, 2.0, 10.7), Color(1.0, 0.3, 0.15), 0.35)


## A playing card lying flat (face from the sheet's top row, or a back), turned `turn` radians.
func _card(at: Vector3, turn: float, face: int, back: bool) -> void:
	var hx := 0.032
	var hz := 0.045
	var c := cos(turn)
	var s := sin(turn)
	var pts: Array = []
	for p in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
		pts.append(at + Vector3(p.x * c - p.y * s, 0, p.x * s + p.y * c))
	var u0 := float(face) * 0.25
	var v0 := 0.5 if back else 0.0
	_quad("cards", pts[0], pts[1], pts[2], pts[3], Vector3(0, 1, 0), [Vector2(u0, v0 + 0.5), Vector2(u0 + 0.25, v0 + 0.5), Vector2(u0 + 0.25, v0), Vector2(u0, v0)])


func _read_ledger() -> void:
	var lines := [
		"N. HARROW - fish, paid in fish. Again. (\"Leave her be.\")",
		"R. SHALE - three runs under the causeway. Owed: one. Underlined twice.",
		"V. RANDT - the Clinker cut, the 1st and the 15th. Paid early. Why?",
		"P. - nothing written. A drawn badge with a line through it.",
		"M. - the loaner, the Loop. \"Ask about the back seat.\"",
		"A new page: a case. No name yet. Three buyers pencilled in the margin.",
	]
	Game.message.emit(lines[ledger_page % lines.size()])
	ledger_page += 1


## The card table opens the poker module of the deck (computer.gd), as Tally's game.
func _poker() -> void:
	var cons: Array = w.computer_used.get_connections()
	w.computer_used.emit()
	for c in cons:
		var pc = (c["callable"] as Callable).get_object()
		if pc != null and pc.get("poker") != null:
			pc.mode = "poker"
			pc.note = "TALLY DEALS. HOUSE RULES: JACKS OR BETTER."
			pc.queue_redraw()


# --- Nell's fish stall ----------------------------------------------------------------------------

func _fish_stall() -> void:
	var u0 := -27.55
	var u1 := -23.65
	var vb := 19.2       # back
	var vf := 21.5       # front, on the lane
	var cu := (u0 + u1) / 2.0
	# Duckboards under it, posts, a sloping tarp with a front beam for the lamps, the scale and the board.
	for k in 9:
		_box("wood", Vector3(cu, YARD, vb + 0.15 + float(k) * 0.24), Vector3(u1 - u0, 0.04, 0.16), -1.0, "b")
	for c in [Vector2(u0 + 0.05, vb + 0.05), Vector2(u1 - 0.05, vb + 0.05), Vector2(u0 + 0.05, vf - 0.05), Vector2(u1 - 0.05, vf - 0.05)]:
		var hgt: float = 2.45 if c.y < 20.0 else 2.7
		_box("dark_steel", Vector3(c.x, YARD, c.y), Vector3(0.07, hgt, 0.07), -1.0, "b", true)
	_rod("dark_steel", Vector3(u0, 2.68, vf - 0.05), Vector3(u1, 2.68, vf - 0.05), 0.03)
	_rod("dark_steel", Vector3(u0, 2.43, vb + 0.05), Vector3(u1, 2.43, vb + 0.05), 0.03)
	_quad("tarp2", Vector3(u0 - 0.1, 2.72, vf + 0.25), Vector3(u1 + 0.1, 2.72, vf + 0.25), Vector3(u1 + 0.1, 2.45, vb - 0.05), Vector3(u0 - 0.1, 2.45, vb - 0.05), Vector3(0, 1, 0.1),
		[Vector2(0, 0), Vector2(2, 0), Vector2(2, 1), Vector2(0, 1)], true)
	_quad("tarp2", Vector3(u0 - 0.1, 2.72, vf + 0.25), Vector3(u1 + 0.1, 2.72, vf + 0.25), Vector3(u1 + 0.1, 2.5, vf + 0.25), Vector3(u0 - 0.1, 2.5, vf + 0.25), Vector3(0, 0, 1),
		[Vector2(0, 0.85), Vector2(2, 0.85), Vector2(2, 1), Vector2(0, 1)], true)
	# The display table: a steel frame and a tilted tray of ice with a lip, fish laid in rows.
	var tu0 := u0 + 0.25
	var tu1 := u1 - 0.45
	var tv0 := 20.55
	var tv1 := vf - 0.08
	_box("steel", Vector3((tu0 + tu1) / 2.0, YARD, (tv0 + tv1) / 2.0), Vector3(tu1 - tu0, 0.75, tv1 - tv0), -1.0, "b", true)
	var yb := YARD + 0.98    # the ice at the back
	var yf := YARD + 0.8     # and at the front
	_quad("ice", Vector3(tu0, yf, tv1), Vector3(tu1, yf, tv1), Vector3(tu1, yb, tv0), Vector3(tu0, yb, tv0), Vector3(0, 1, 0.25),
		[Vector2(0, 0), Vector2(5, 0), Vector2(5, 1.5), Vector2(0, 1.5)])
	_quad("steel", Vector3(tu0, YARD + 0.75, tv0), Vector3(tu1, YARD + 0.75, tv0), Vector3(tu1, yb, tv0), Vector3(tu0, yb, tv0), Vector3(0, 0, -1))
	for s in [tu0, tu1]:
		_quad("steel", Vector3(s, YARD + 0.75, tv0), Vector3(s, YARD + 0.75, tv1), Vector3(s, yf, tv1), Vector3(s, yb, tv0), Vector3(signf(s - cu), 0, 0), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], true)
	_box("steel", Vector3((tu0 + tu1) / 2.0, yf - 0.03, tv1 + 0.02), Vector3(tu1 - tu0 + 0.04, 0.1, 0.04), -1.0, "b")
	var slope := func(v: float) -> float: return lerpf(yb, yf, (v - tv0) / (tv1 - tv0))
	var rows := 3
	for r in rows:
		var v := tv0 + 0.16 + float(r) * 0.26
		var n := 6 - r % 2
		for k in n:
			var u := tu0 + 0.2 + (tu1 - tu0 - 0.4) * (float(k) + 0.5) / float(n)
			var hsh := absf(sin(float(r * 7 + k) * 12.9898))
			var length := 0.3 + 0.12 * hsh
			var dir := 1.0 if (k + r) % 2 == 0 else -1.0
			_fish(Vector3(u, slope.call(v) + 0.025, v), length, dir, slope)
	# A small tray of shellfish at the end.
	for k in 10:
		var a := float(k) * 2.4
		var p := Vector3(tu1 - 0.15 + cos(a) * 0.08 * float(k % 3), 0, tv0 + 0.2 + sin(a) * 0.07 * float(k % 3))
		p.y = slope.call(p.z) + 0.02
		_cyl("black", p, 0.035, 0.03, 6, 0.02)
	# The side bench: a charcoal grill with skewers, a cutting board and a cleaver.
	var gu := u1 - 0.25
	_box("rust", Vector3(gu, YARD, 20.1), Vector3(0.38, 0.85, 0.9), -1.0, "b", true)
	_box("coal", Vector3(gu, YARD + 0.85, 20.25), Vector3(0.3, 0.02, 0.5), -1.0, "b")
	for k in 4:
		_rod("wood", Vector3(gu - 0.18, YARD + 0.9, 20.05 + float(k) * 0.12), Vector3(gu + 0.18, YARD + 0.9, 20.05 + float(k) * 0.12), 0.005)
		_cbox("fish", Vector3(gu, YARD + 0.885, 20.05 + float(k) * 0.12), Vector3(0.16, 0.03, 0.04), 0.01)
	_light(Vector3(gu, YARD + 1.0, 20.25), Color(1.0, 0.45, 0.15), 0.35)
	steam.append(_w(Vector3(gu, YARD + 0.95, 20.25)))
	_cbox("wood", Vector3(gu, YARD + 0.85, 19.65), Vector3(0.34, 0.04, 0.3), 0.01)
	# Behind the table: Nell's stool, stacked foam boxes, crates, a tub of water and a bucket.
	_cyl("blue_plastic", Vector3(cu + 0.35, YARD, 19.95), 0.17, 0.45, 10, 0.15)
	for k in 3:
		_cbox("plastic", Vector3(u0 + 0.4, YARD + float(k) * 0.32, 19.55), Vector3(0.62, 0.3, 0.42), 0.03)
	_box("crate", Vector3(u0 + 0.35, YARD, 20.2), Vector3(0.5, 0.4, 0.45), 0.0, "b", true)
	_solid(Vector3(u0 + 0.4, YARD, 19.55), Vector3(0.62, 0.96, 0.42))
	_cyl("blue_plastic", Vector3(cu - 0.35, YARD, 19.6), 0.32, 0.4, 12, 0.36, false)
	_cyl("ice", Vector3(cu - 0.35, YARD + 0.38, 19.6), 0.33, 0.005, 12)
	_cyl("dark_steel", Vector3(cu + 0.75, YARD, 19.55), 0.14, 0.3, 10, 0.16, false)
	_solid(Vector3(cu - 0.35, YARD, 19.6), Vector3(0.66, 0.4, 0.66))
	# The scale hung from the front beam at the east end: a dial, a pan on three chains.
	var scu := u1 - 0.3
	var sv := vf - 0.05
	_rod("dark_steel", Vector3(scu, 2.68, sv), Vector3(scu, 2.0, sv), 0.008)
	_loft("ceramic", Vector3(scu, 1.86, sv - 0.03), Vector3(scu, 1.86, sv + 0.03), _ring(0.12, 14), _ring(0.12, 14), true)
	_loft("dark_steel", Vector3(scu, 1.86, sv - 0.04), Vector3(scu, 1.86, sv - 0.03), _ring(0.13, 14), _ring(0.13, 14), true)
	_rod("red_lamp", Vector3(scu, 1.86, sv + 0.032), Vector3(scu + 0.07, 1.92, sv + 0.032), 0.004)
	for k in 3:
		var a := TAU * float(k) / 3.0
		_rod("dark_steel", Vector3(scu, 1.72, sv), Vector3(scu + cos(a) * 0.15, 1.32, sv + sin(a) * 0.15), 0.004)
	_rod("dark_steel", Vector3(scu, 1.74, sv), Vector3(scu, 1.86 - 0.12, sv), 0.006)
	_cyl("steel", Vector3(scu, 1.28, sv), 0.17, 0.05, 12, 0.19, false)
	_use(Vector3(scu, 1.25, sv), Vector3(0.36, 0.75, 0.3), func() -> String: return "E: Look at the scale",
		func() -> void: Game.message.emit("The needle sits at a little over nothing. Nell's thumb has worn the pan bright."))
	# Two hanging lamps and the price board between them.
	for u in [u0 + 0.75, cu + 0.55]:
		_rod("black", Vector3(u, 2.25, vf - 0.05), Vector3(u, 2.68, vf - 0.05), 0.005)
		_cyl("dark_steel", Vector3(u, 2.05, vf - 0.05), 0.17, 0.2, 12, 0.04, false)
		_cyl("bulb", Vector3(u, 2.05, vf - 0.05), 0.05, 0.08, 8, 0.03)
		_light(Vector3(u, 1.8, vf), Color(1.0, 0.86, 0.66), 0.6)
	var bu := cu - 0.15
	_cbox("wood_dark", Vector3(bu, 2.12, vf + 0.02), Vector3(0.68, 0.5, 0.03), 0.01)
	_quad("board", Vector3(bu - 0.32, 2.14, vf + 0.04), Vector3(bu + 0.32, 2.14, vf + 0.04), Vector3(bu + 0.32, 2.6, vf + 0.04), Vector3(bu - 0.32, 2.6, vf + 0.04), Vector3(0, 0, 1))
	for s in [-0.25, 0.25]:
		_rod("dark_steel", Vector3(bu + s, 2.62, vf + 0.02), Vector3(bu + s, 2.68, vf - 0.05), 0.004)
	_use(Vector3(bu, 2.1, vf), Vector3(0.7, 0.55, 0.12), func() -> String: return "E: Read the price board",
		func() -> void: Game.message.emit("Chalk: SILVER RUNNER, BANK EEL, the little grey ones by the bucket. A skewer off the grill, %d cr." % FISH_COST))
	# Buying: the ice table.
	var ice := _use(Vector3((tu0 + tu1) / 2.0, YARD, (tv0 + tv1) / 2.0), Vector3(tu1 - tu0, 1.2, tv1 - tv0 + 0.1),
		func() -> String: return "E: Buy a grilled fish skewer (%d cr)" % FISH_COST, _buy_fish, "food", false)
	# Nell buys your catch at what it is worth (fishing.gd `_wrap_buyer`).
	ice.set_meta("fish_buyer", {"name": "NELL'S FISH STALL", "rate": 1.0, "own": "A GRILLED SKEWER  (%d CR)" % FISH_COST})
	ice.add_to_group("fish_buyer")
	_gift_crate(u1 - 0.24, 20.95)


## The odds-and-ends crate at the stall's end: paper flowers in a bucket, bottles, tins, a tape, a ring box. Using it
## opens talk.gd's gift list (`open_shop`): gifts for the cast (GIVE).
func _gift_crate(u: float, v: float) -> void:
	_box("crate", Vector3(u, YARD, v), Vector3(0.36, 0.62, 0.42), -1.0, "b", true)
	var top := YARD + 0.62
	_cyl("dark_steel", Vector3(u - 0.07, top, v - 0.1), 0.08, 0.2, 10, 0.1, true)
	for k in 5:
		var a := float(k) * 1.3
		_cbox("cushion" if k % 2 == 0 else "felt", Vector3(u - 0.07 + cos(a) * 0.04, top + 0.27 + float(k % 3) * 0.03, v - 0.1 + sin(a) * 0.04), Vector3(0.06, 0.06, 0.06), 0.02)
	for k in 3:
		_cyl("blue_plastic" if k == 1 else "black", Vector3(u + 0.08, top, v - 0.14 + float(k) * 0.08), 0.028, 0.2, 8, 0.012, true)
	_cbox("steel", Vector3(u - 0.06, top + 0.04, v + 0.1), Vector3(0.09, 0.08, 0.09), 0.01)
	_cbox("black", Vector3(u + 0.08, top + 0.015, v + 0.12), Vector3(0.1, 0.03, 0.07), 0.005)
	_cbox("wood_dark", Vector3(u + 0.02, top + 0.02, v + 0.02), Vector3(0.05, 0.04, 0.05), 0.008)
	_use(Vector3(u, YARD, v), Vector3(0.5, 1.1, 0.55), func() -> String: return "%s: Look through the odds and ends (gifts)" % Game.prompt_key("interact"),
		func() -> void:
			var t := get_tree().get_first_node_in_group("talk")
			if t != null:
				t.open_shop(), "gifts")


## A fish lying on its side on the ice: lofted sections (round in the back, thin at the tail) and a forked tail, nose
## toward local u `dir`; `slope` keeps it on the tilted tray.
func _fish(at: Vector3, length: float, dir: float, slope: Callable) -> void:
	var secs := [[0.0, 0.02, 0.01], [0.12, 0.085, 0.035], [0.35, 0.11, 0.045], [0.62, 0.08, 0.035], [0.86, 0.03, 0.012]]
	var ax := Vector3(dir, 0, 0)
	var start := at - ax * length / 2.0
	var prev: Array = []
	var prev_c := Vector3.ZERO
	for s in secs:
		var c: Vector3 = start + ax * float(s[0]) * length
		c.y = slope.call(c.z) + 0.03
		var hh: float = s[1] * length * 1.6
		var ww: float = s[2] * length * 2.2
		var ring: Array = []
		for k in 8:
			var a := TAU * float(k) / 8.0
			ring.append([c + Vector3(0, 0, cos(a) * hh) + Vector3(0, sin(a) * ww, 0), (1.0 - cos(a)) / 2.0])
		if not prev.is_empty():
			for k in 8:
				var j := (k + 1) % 8
				var n: Vector3 = ((ring[k][0] + ring[j][0]) / 2.0 - c).normalized()
				var u0 := float(secs.find(s) - 1) / 4.0
				var u1 := float(secs.find(s)) / 4.0
				_tri("fish", prev[k][0], prev[j][0], ring[j][0], Vector2(u0 * 0.88, prev[k][1]), Vector2(u0 * 0.88, prev[j][1]), Vector2(u1 * 0.88, ring[j][1]), n)
				_tri("fish", prev[k][0], ring[j][0], ring[k][0], Vector2(u0 * 0.88, prev[k][1]), Vector2(u1 * 0.88, ring[j][1]), Vector2(u1 * 0.88, ring[k][1]), n)
				_tri("fish", prev[k][0], prev[j][0], ring[j][0], Vector2(u0 * 0.88, prev[k][1]), Vector2(u0 * 0.88, prev[j][1]), Vector2(u1 * 0.88, ring[j][1]), -n)
				_tri("fish", prev[k][0], ring[j][0], ring[k][0], Vector2(u0 * 0.88, prev[k][1]), Vector2(u1 * 0.88, ring[j][1]), Vector2(u1 * 0.88, ring[k][1]), -n)
		prev = ring
		prev_c = c
	# The tail: a fork of two flat blades.
	var tip := prev_c + ax * length * 0.16
	_quad("fish", prev_c, prev_c + Vector3(0, 0.004, 0.06 * length * 1.6), tip + Vector3(0, 0.004, 0.11 * length), tip + Vector3(0, 0.004, 0.02 * length), Vector3(0, 1, 0),
		[Vector2(0.9, 0.5), Vector2(0.9, 0.1), Vector2(1.0, 0.0), Vector2(1.0, 0.4)], true)
	_quad("fish", prev_c, prev_c + Vector3(0, 0.004, -0.06 * length * 1.6), tip + Vector3(0, 0.004, -0.11 * length), tip + Vector3(0, 0.004, -0.02 * length), Vector3(0, 1, 0),
		[Vector2(0.9, 0.5), Vector2(0.9, 0.9), Vector2(1.0, 1.0), Vector2(1.0, 0.6)], true)


func _buy_fish() -> void:
	if Game.credits < FISH_COST:
		Game.message.emit("Not enough credits. Nell looks away, which is a kindness.")
		return
	Game.credits -= FISH_COST
	Game.hunger = minf(100.0, Game.hunger + 25.0)
	Game.message.emit("A skewer of runner off Nell's grill, salt and smoke. -%d cr" % FISH_COST)
	if w.player != null and w.player.has_method("perform"):
		w.player.perform("eat", Callable(), false, Vector4.ZERO, 0.0, 3.0)


# --- the lane -----------------------------------------------------------------------------------------

## A little more life over the lane: a bundle of cables with drop bulbs and hanging cloth strips, crates and a puddle
## round Nell's stall, a sign over the passage to the bar's back door.
func _lane() -> void:
	var vc := 24.0
	for k in 3:
		var u := -31.0 + float(k) * 4.8
		var a := Vector3(u, 4.3, vc - 2.9)
		var b := Vector3(u + 2.2, 4.1, vc + 2.9)
		var m := (a + b) / 2.0 - Vector3(0, 0.35, 0)
		_rod("black", a, m, 0.02, 4)
		_rod("black", m, b, 0.02, 4)
		_rod("black", m + Vector3(0, -0.02, 0), m + Vector3(0, -0.55, 0), 0.006, 4)
		_cyl("bulb", m + Vector3(0, -0.66, 0), 0.05, 0.1, 8, 0.03)
		_light(m + Vector3(0, -0.8, 0), Color(1.0, 0.72, 0.45), 0.35)
		for s in 3:
			var t := 0.2 + float(s) * 0.3
			var p := a.lerp(m, t * 2.0) if t < 0.5 else m.lerp(b, (t - 0.5) * 2.0)
			_quad("noren" if s % 2 == 0 else "tarp", p + Vector3(-0.12, -0.6, 0), p + Vector3(0.12, -0.6, 0), p + Vector3(0.12, 0, 0), p + Vector3(-0.12, 0, 0), Vector3(0, 0, 1),
				[Vector2(0.2 * s, 1), Vector2(0.2 * s + 0.2, 1), Vector2(0.2 * s + 0.2, 0), Vector2(0.2 * s, 0)], true)
	# Crates and a stack of empties at the passage beside the stall, a sign pointing down it.
	_box("crate", Vector3(-22.4, YARD, 19.45), Vector3(0.5, 0.42, 0.45), 0.0, "b", true)
	_box("crate", Vector3(-22.4, YARD + 0.42, 19.45), Vector3(0.46, 0.38, 0.42), 0.0, "b")
	_cbox("blade", Vector3(-22.15, 2.2, 21.55), Vector3(0.1, 0.9, 0.5), 0.02)
	_rod("dark_steel", Vector3(-22.15, 3.1, 21.55), Vector3(-22.15, 3.4, 21.55), 0.01)
	# Behind the bar: a bin and a cage of gas bottles by the back door, a hose on the wall.
	_cbox("dark_steel", Vector3(-25.0, YARD, 15.7), Vector3(1.0, 1.0, 0.6), 0.04)
	_box("black", Vector3(-25.0, YARD + 1.0, 15.75), Vector3(1.02, 0.04, 0.62), -1.0, "b")
	_solid(Vector3(-25.0, YARD, 15.7), Vector3(1.0, 1.04, 0.6))
	for k in 3:
		_cyl("rust", Vector3(-20.6 + float(k) * 0.34, YARD, 15.6), 0.15, 1.0, 10, 0.08)
	for k in 4:
		_rod("dark_steel", Vector3(-20.85, YARD + 0.2 + float(k) * 0.3, 15.35), Vector3(-19.8, YARD + 0.2 + float(k) * 0.3, 15.35), 0.01)
	_solid(Vector3(-20.3, YARD, 15.6), Vector3(1.1, 1.2, 0.5))
	# A caged bulb over the back door.
	_box("dark_steel", Vector3(-22.5, 2.42, V1 + 0.05), Vector3(0.16, 0.06, 0.1), -1.0, "")
	_cyl("bulb", Vector3(-22.5, 2.28, V1 + 0.1), 0.05, 0.14, 8, 0.04)
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		_rod("dark_steel", Vector3(-22.5 + cos(a) * 0.07, 2.26, V1 + 0.1 + sin(a) * 0.07), Vector3(-22.5 + cos(a) * 0.07, 2.42, V1 + 0.1 + sin(a) * 0.07), 0.004)
	_light(Vector3(-22.5, 2.1, 15.8), Color(1.0, 0.72, 0.42), 0.7)


# --- spots ---------------------------------------------------------------------------------------------

## Where people stand or sit (y is the floor; a seated one has a seat STOOL_H or BENCH_H over it).
func _spots() -> void:
	var at := func(u: float, v: float, y: float, du: float, dv: float) -> Vector4:
		var p := _w(Vector3(u, y, v))
		return Vector4(p.x, p.y, p.z, _heading(du, dv))
	spots["noodle_bar"] = at.call(-26.69, 10.42, FL, 0.0, 1.0)      # on the fifth stool, facing the counter (seat STOOL_H)
	spots["noodle_stool_a"] = at.call(-28.33, 10.42, FL, 0.0, 1.0)  # the second stool (seat STOOL_H)
	spots["noodle_stool_b"] = at.call(-25.05, 10.42, FL, 0.0, 1.0)  # the seventh stool (seat STOOL_H)
	spots["noodle_cook"] = at.call(-27.0, 13.7, FL, 0.0, 1.0)       # behind the counter, at the pots
	spots["tally_booth"] = at.call(-17.6, 14.6, FL, 0.0, -1.0)      # Tally on the booth's back bench, facing the door (seat BENCH_H)
	spots["booth_guest"] = at.call(-17.6, 12.08, FL, 0.0, 1.0)      # the stool across the table from Tally (seat BENCH_H)
	spots["booth_side"] = at.call(-16.25, 13.35, FL, -1.0, 0.0)     # on the booth's east arm (seat BENCH_H)
	spots["booth_door"] = at.call(-20.4, 9.6, FL, 1.0, 0.0)         # standing inside the bead curtain: muscle at the door
	spots["market_stall"] = at.call(-25.3, 20.15, YARD, 0.0, 1.0)   # Nell behind her ice table, facing the lane
	spots["market_lane"] = at.call(-23.4, 23.6, YARD, 0.0, -1.0)    # in the lane in front of Nell's stall
	spots["bar_front"] = at.call(-25.5, 7.2, 0.12, 0.0, 1.0)        # on the pavement outside the bar
