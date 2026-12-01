extends RefCounted
## The CLINKER GARAGE (story/clinker.gd): a chop shop on Kiln's outer streets, north side, on block (-2, -3) facing
## the u = -96 street. A corrugated shed on steel portal frames under a pitched roof, a concrete forecourt with the
## crew's car parked on it, floodlights on poles. One bay's roller door stands open (it rolls down and up from a
## control box on the jamb) on a two-post lift holding a half-stripped coupe (it lowers and rises); the other bay is
## shuttered with the crew's tag. Inside: an engine on a stand under a hoist, tyre stacks, parts racking, a spray
## booth behind plastic curtains, a workbench under a pegboard (the repair point: `repair_action`), a tool chest,
## a compressor, a sofa and fridge in the corner, oil on the floor, and a stash in an ammo box under the bench.

const Kit := preload("res://scripts/story/clinker_kit.gd")

const F := 0.1          # floor
const UF := -80.5       # front wall (faces -u, the street)
const UB := -63.5       # back wall
const VN := -134.0
const VS := -120.0
const EAVES := 5.2
const RIDGE := 6.2
const LIFT_UP := 1.3
const COLD := Color(0.85, 0.92, 1.0)
const WARM := Color(1.0, 0.74, 0.46)
const AMBER := Color(1.0, 0.6, 0.2)
const OUTER_AMB := Vector3(0.30, 0.27, 0.38)
const IN_AMB := Vector3(0.12, 0.115, 0.13)

var S          # the site (clinker.gd)
var K          # its kit
var lift_up := true
var roller_open := true
var lift_node: Node3D
var roller_node: Node3D
var roller_shape: CollisionShape3D


func build(site) -> void:
	S = site
	K = site.K
	K.look("gout", OUTER_AMB, 20.0)
	for g in ["gin", "lift", "roller"]:
		K.look(g, IN_AMB, 11.0)
	_shed()
	_forecourt()
	_lift()
	_engine()
	_racking()
	_booth()
	_bench()
	_corner()
	_lights()


func _lamp(at: Vector3, col: Color, s: float, inside := true) -> void:
	S._lamp(at, col, s, ["gin", "lift", "roller"] if inside else [])


func _shed() -> void:
	# Walls (corrugated both faces), the open bay and the shuttered bay in the front.
	S._wall(false, UF, -1.0, VN, VS, 0.0, EAVES, [[-127.0, -122.0, 0.0, 4.2], [-133.0, -128.6, 0.0, 4.0]], "corr", "corr", "gout", "gin", 2.6)
	S._wall(false, UB, 1.0, VN, VS, 0.0, EAVES, [], "corr", "corr", "gout", "gin", 2.6)
	S._wall(true, VN, -1.0, UF + 0.3, UB - 0.3, 0.0, EAVES, [], "corr", "corr", "gout", "gin", 2.6)
	S._wall(true, VS, 1.0, UF + 0.3, UB - 0.3, 0.0, EAVES, [], "corr", "corr", "gout", "gin", 2.6)
	# A concrete plinth round the foot outside.
	for e in [[Vector3(UF - 0.05, 0.25, -127.0), Vector3(0.1, 0.5, 14.1)], [Vector3(UB + 0.05, 0.25, -127.0), Vector3(0.1, 0.5, 14.1)],
			[Vector3(-72.0, 0.25, VN - 0.05), Vector3(17.1, 0.5, 0.1)], [Vector3(-72.0, 0.25, VS + 0.05), Vector3(17.1, 0.5, 0.1)]]:
		K.box("gout", "ext", e[0], e[1], 0.0, 2.0, 2.0, ["bottom"])
	# Gables and the roof.
	var vm := (VN + VS) / 2.0
	for g in [[UF, -1.0], [UB, 1.0]]:
		var u: float = g[0]
		var a := Vector3(u, EAVES, VN)
		var b := Vector3(u, EAVES, VS)
		var c := Vector3(u, RIDGE, vm)
		var uvs := [Vector2(VN / 2.6, -EAVES / 2.6), Vector2(VS / 2.6, -EAVES / 2.6), Vector2(vm / 2.6, -RIDGE / 2.6)]
		K.tri(K.st("gout", "corr"), a + Vector3(g[1] * 0.01, 0, 0), b + Vector3(g[1] * 0.01, 0, 0), c + Vector3(g[1] * 0.01, 0, 0), uvs[0], uvs[1], uvs[2], Vector3(g[1], 0, 0))
		K.tri(K.st("gin", "corr"), a - Vector3(g[1] * 0.3, 0, 0), b - Vector3(g[1] * 0.3, 0, 0), c - Vector3(g[1] * 0.3, 0, 0), uvs[0], uvs[1], uvs[2], Vector3(-g[1], 0, 0))
	var uv4 := [Vector2(0, 0), Vector2(17.6 / 2.6, 0), Vector2(17.6 / 2.6, 7.3 / 2.6), Vector2(0, 7.3 / 2.6)]
	for side in [[VN - 0.25, -1.0], [VS + 0.25, 1.0]]:
		var ve: float = side[0]
		var a := Vector3(UF - 0.25, EAVES - 0.08, ve)
		var b := Vector3(UB + 0.25, EAVES - 0.08, ve)
		var c := Vector3(UB + 0.25, RIDGE + 0.02, vm)
		var d := Vector3(UF - 0.25, RIDGE + 0.02, vm)
		var n := Vector3(0, 7.0, side[1]).normalized()
		K.quad("gout", "corr", a, b, c, d, uv4, n)
		K.quad("gin", "corr", a - Vector3(0, 0.04, 0), b - Vector3(0, 0.04, 0), c - Vector3(0, 0.04, 0), d - Vector3(0, 0.04, 0), uv4, -n)
		K.rod("gout", "metal", a + Vector3(0, -0.03, 0), b + Vector3(0, -0.03, 0), 0.08)
	K.rod("gout", "metal", Vector3(UF - 0.25, RIDGE + 0.06, vm), Vector3(UB + 0.25, RIDGE + 0.06, vm), 0.12)
	# Portal frames inside: columns, rafters, a tie.
	for u in [-77.0, -72.0, -67.0]:
		for v in [VN + 0.4, VS - 0.4]:
			K.box("gin", "hazard" if u == -72.0 else "metal", Vector3(u, EAVES / 2.0, v), Vector3(0.2, EAVES, 0.2), 0.0, 1.0, 2.0, [])
			K.rod("gin", "metal", Vector3(u, EAVES - 0.1, v), Vector3(u, RIDGE - 0.15, vm), 0.18)
		K.rod("gin", "metal", Vector3(u, EAVES - 0.1, VN + 0.4), Vector3(u, EAVES - 0.1, VS - 0.4), 0.08)
		K.solid(Vector3(u, EAVES / 2.0, VN + 0.4), Vector3(0.22, EAVES, 0.22))
		K.solid(Vector3(u, EAVES / 2.0, VS - 0.4), Vector3(0.22, EAVES, 0.22))
	# Floor slab and the forecourt apron.
	K.def("gfloor", Kit.itex("gfloor", "concrete", Color(0.31, 0.30, 0.29)))
	K.def("apron", Kit.itex("apron", "concrete", Color(0.34, 0.33, 0.31)))
	K.box("gin", "gfloor", Vector3((UF + UB) / 2.0, F / 2.0, vm), Vector3(UB - UF - 0.6, F, VS - VN - 0.6), 0.0, 3.0, 1.5, ["bottom"])
	K.solid(Vector3((UF + UB) / 2.0, F / 2.0, vm), Vector3(UB - UF, F, VS - VN))
	K.box("gout", "apron", Vector3((-88.0 + UF) / 2.0, F / 2.0, vm), Vector3(UF + 88.0, F, VS - VN), 0.0, 3.0, 1.5, ["bottom"])
	K.solid(Vector3((-88.0 + UF) / 2.0, F / 2.0, vm), Vector3(UF + 88.0, F, VS - VN))
	# The shuttered bay: the tagged shutter outside, rust inside, a drum housing over it.
	K.panel("gout", "shutter", Vector3(UF - 0.02, 2.0, -130.8), Vector3(-1, 0, 0), Vector3(0, 0, -1), 4.4, 4.0)
	K.panel("gin", "shutter_b", Vector3(UF + 0.32, 2.0, -130.8), Vector3(1, 0, 0), Vector3(0, 0, 1), 4.4, 4.0)
	K.solid(Vector3(UF + 0.15, 2.0, -130.8), Vector3(0.3, 4.0, 4.4))
	K.bevel("gout", "metal", Vector3(UF - 0.2, 4.3, -130.8), Vector3(0.4, 0.45, 4.6), 0.06)
	# The open bay's drum housing and guides.
	K.bevel("gout", "metal", Vector3(UF - 0.2, 4.45, -124.5), Vector3(0.42, 0.5, 5.2), 0.06)
	for v in [-127.0, -122.0]:
		K.box("gout", "metal", Vector3(UF - 0.06, 2.1, v), Vector3(0.12, 4.2, 0.1), 0.0, 1.0, 2.0, [])
	# The sign over the shuttered bay, a lamp over the open one.
	K.bevel("gout", "black", Vector3(UF - 0.08, 4.85, -130.8), Vector3(0.12, 0.62, 3.6), 0.02)
	K.panel("gout", "sign", Vector3(UF - 0.15, 4.85, -130.8), Vector3(-1, 0, 0), Vector3(0, 0, -1), 3.4, 0.52, false, Rect2(0, 0.25, 1, 0.5))
	S._lamp(Vector3(UF - 1.5, 4.6, -130.8), AMBER, 0.55, [])
	K.rod("gout", "metal", Vector3(UF, 4.95, -124.5), Vector3(UF - 0.6, 5.0, -124.5), 0.05)
	K.bevel("gout", "metal", Vector3(UF - 0.7, 4.95, -124.5), Vector3(0.35, 0.22, 0.5), 0.03)
	K.box("gout", "lamp", Vector3(UF - 0.7, 4.83, -124.5), Vector3(0.3, 0.02, 0.44), 0.0, 0.0, 1.0, [])
	S._lamp(Vector3(UF - 1.6, 4.2, -124.5), COLD, 0.6, [])
	# Throw-ups on the side wall to the street corner.
	K.panel("gout", "scrawl_a", Vector3(-76.0, 1.4, VS + 0.03), Vector3(0, 0, 1), Vector3(1, 0, 0), 5.0, 2.5)
	K.panel("gout", "tag_w", Vector3(-69.0, 2.6, VS + 0.03), Vector3(0, 0, 1), Vector3(1, 0, 0), 2.2, 2.2)
	K.panel("gout", "scrawl_b", Vector3(-72.0, 1.2, VN - 0.03), Vector3(0, 0, -1), Vector3(-1, 0, 0), 4.0, 2.0)
	K.bevel("gin", "black", Vector3(UF + 0.32, 1.4, -121.5), Vector3(0.06, 0.22, 0.14), 0.02)
	K.bevel("gout", "black", Vector3(UF - 0.03, 1.4, -121.5), Vector3(0.06, 0.22, 0.14), 0.02)
	# The roller door that moves (its group stands on the drum; `finish` hangs it there).
	K.panel("roller", "shutter_b", Vector3(0, -2.1, -0.04), Vector3(-1, 0, 0), Vector3(0, 0, -1), 5.0, 4.2)
	K.panel("roller", "shutter_b", Vector3(0, -2.1, 0.04), Vector3(1, 0, 0), Vector3(0, 0, 1), 5.0, 4.2)
	K.box("roller", "metal", Vector3(0, -4.15, 0), Vector3(0.1, 0.1, 5.0), 0.0, 1.0, 1.0, [])


func _forecourt() -> void:
	# The crew's car, nose up the street, the tag on its door.
	var cc := Vector3(-84.4, F, -130.3)
	K.car("gout", cc, PI, {"paint": "crewpaint", "stripe": "stripe", "wheels": "all", "tail": "tail", "head": "head"})
	K.panel("gout", "tag", cc + Vector3(-0.905, 0.42, 0.25), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.5, 0.5)
	K.solid(cc + Vector3(0, 0.65, 0), Vector3(1.9, 1.3, 4.3))
	K.usable("CrewCar", cc + Vector3(0, 0.9, 0), Vector3(2.1, 1.0, 4.4), 0.0,
		func() -> String: return S._p("Look over the crew's car"),
		func() -> void: Game.message.emit("Charcoal, an amber stripe, the tag on the door. Locked, and no key in it. Nobody here leaves a key in anything."))
	# Tyre stacks, drums, a scrap heap, stains.
	for t in [[Vector3(-81.5, F, -133.4), 4], [Vector3(-82.25, F, -132.9), 3], [Vector3(-79.6, F, -121.1), 5], [Vector3(-78.9, F, -121.0), 2]]:
		for k in int(t[1]):
			_tyre(t[0] + Vector3(0.02 * (k % 2), k * 0.23, 0.02 * ((k + 1) % 2)))
		K.solid(t[0] + Vector3(0, float(t[1]) * 0.115, 0), Vector3(0.62, float(t[1]) * 0.23, 0.62))
	for d in [Vector3(-81.0, F, -121.0), Vector3(-81.6, F, -120.6), Vector3(-81.0, F, -133.6)]:
		S._drum("gout", d, 0.29, 0.88, "rust" if d.z > -130 else "metal")
		K.solid(d + Vector3(0, 0.44, 0), Vector3(0.58, 0.88, 0.58))
	var heap := Vector3(-86.2, F, -134.7)
	K.pbox("gout", "primer", heap + Vector3(0, 0.55, 0), Basis(Vector3.UP, 0.3) * Basis(Vector3(0, 0, 1), 0.35), Vector3(1.1, 1.0, 0.06), 0.0, 1.0, [])
	K.pbox("gout", "bonnet", heap + Vector3(0.6, 0.35, 0.3), Basis(Vector3.UP, -0.4) * Basis(Vector3(1, 0, 0), 0.5), Vector3(1.5, 0.05, 1.0), 0.0, 1.0, [])
	K.rod("gout", "chrome", heap + Vector3(-0.6, 0.15, 0.4), heap + Vector3(1.2, 0.3, 0.6), 0.09)
	K.solid(heap + Vector3(0.2, 0.5, 0.2), Vector3(2.0, 1.0, 1.4))
	for s in [[Vector3(-84.2, F + 0.004, -126.0), 2.2], [Vector3(-85.0, F + 0.004, -130.6), 1.6], [Vector3(-82.0, F + 0.004, -124.0), 1.4]]:
		K.panel("gout", "stain", s[0], Vector3.UP, Vector3(1, 0, 0.3), s[1], s[1] * 0.8)
	# Floodlights on two poles.
	for p in [Vector3(-87.3, F, -133.5), Vector3(-87.3, F, -120.5)]:
		K.lathe("gout", "metal", p, Vector3.UP, [Vector2(0, 0), Vector2(0.12, 0), Vector2(0.09, 0.3), Vector2(0.07, 5.6), Vector2(0, 5.6)], 8)
		var head: Vector3 = p + Vector3(0.5, 5.4, 0)
		K.rod("gout", "metal", p + Vector3(0, 5.5, 0), head, 0.06)
		K.pbox("gout", "black", head, Basis(Vector3(0, 0, 1), -0.5), Vector3(0.5, 0.22, 0.55), 0.0, 1.0, [])
		K.pbox("gout", "lamp", head + Basis(Vector3(0, 0, 1), -0.5) * Vector3(0, -0.115, 0), Basis(Vector3(0, 0, 1), -0.5), Vector3(0.44, 0.01, 0.48), 0.0, 1.0, [])
		K.solid(p + Vector3(0, 2.8, 0), Vector3(0.2, 5.6, 0.2))
		S._lamp(p + Vector3(2.2, 4.4, 0.0), COLD, 0.95, [])
	# A low fence along the north edge.
	for k in 9:
		var u := -87.8 + k * 3.0
		K.rod("gout", "metal", Vector3(u, 0.04, VN - 0.6), Vector3(u, 1.8, VN - 0.6), 0.05)
	for y in [0.9, 1.75]:
		K.rod("gout", "metal", Vector3(-87.8, y, VN - 0.6), Vector3(-63.8, y, VN - 0.6), 0.04)
	K.solid(Vector3(-75.8, 0.9, VN - 0.6), Vector3(24.0, 1.8, 0.08))


func _tyre(foot: Vector3, ax := Vector3.UP) -> void:
	K.lathe("gout" if foot.x < UF else "gin", "rubber", foot, ax, [Vector2(0.18, 0.0), Vector2(0.27, 0.0), Vector2(0.31, 0.03), Vector2(0.31, 0.19),
		Vector2(0.27, 0.22), Vector2(0.18, 0.22), Vector2(0.18, 0.0)], 12)


## The two-post lift and the half-stripped coupe on it (its own group, moved by `_lift_toggle`).
func _lift() -> void:
	var c := Vector3(-73.5, F, -124.5)
	for v in [-126.55, -122.45]:
		var p := Vector3(c.x, F, v)
		K.bevel("gin", "hazard", p + Vector3(0, 1.85, 0), Vector3(0.34, 3.7, 0.34), 0.03)
		K.bevel("gin", "metal", p + Vector3(0, 0.03, 0), Vector3(0.7, 0.06, 0.6), 0.02)
		K.solid(p + Vector3(0, 1.85, 0), Vector3(0.36, 3.7, 0.36))
	K.box("gin", "hazard", c + Vector3(0, 3.75, 0), Vector3(0.24, 0.14, 4.45), 0.0, 1.0, 1.0, [])
	K.cyl("gin", "black", c + Vector3(0.12, 3.68, -2.05), c + Vector3(0.12, 3.68, 2.05), 0.02, 6, 0.0, false)
	# The lift group: arms and the car, built round the lift's foot.
	for v in [-1.8, 1.8]:
		for u in [-0.9, 0.9]:
			K.rod("lift", "hazard", Vector3(0, 0.25, v * 1.15), Vector3(u * 1.4, 0.2, v * 0.45), 0.09)
			K.lathe("lift", "rubber", Vector3(u * 1.4, 0.22, v * 0.45), Vector3.UP, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.07, 0.05), Vector2(0, 0.05)], 8)
		K.box("lift", "hazard", Vector3(0, 0.25, v * 1.13), Vector3(0.4, 0.3, 0.3), 0.0, 1.0, 1.0, [])
	K.car("lift", Vector3(0, 0.05, 0), -PI / 2.0, {"paint": "primer", "deck": "", "wheels": "rear", "door": "bonnet", "head": "black"})
	# The empty bay: a few hoses and the strut tops.
	for s in [-0.4, 0.4]:
		K.cyl("lift", "metal", Vector3(-1.5, 0.6, s), Vector3(-1.5, 0.78, s), 0.06, 8)
	K.rod("lift", "black", Vector3(-1.2, 0.68, -0.3), Vector3(-1.9, 0.7, 0.25), 0.04)
	K.rod("lift", "black", Vector3(-1.1, 0.66, 0.35), Vector3(-1.7, 0.72, -0.2), 0.035)
	# Its bonnet against the south wall, the front wheels on the floor by the posts.
	K.pbox("gin", "primer", Vector3(-75.6, F + 0.55, VS - 0.45), Basis(Vector3(1, 0, 0), -0.25), Vector3(1.5, 1.1, 0.05), 0.0, 1.0, [])
	for k in 2:
		_tyre(Vector3(-71.6, F + k * 0.23, -121.0))
		K.lathe("gin", "chrome", Vector3(-71.6, F + k * 0.23 + 0.22, -121.0), Vector3.UP, [Vector2(0.19, 0), Vector2(0.07, 0.01), Vector2(0, 0.01)], 10)
	K.solid(Vector3(-71.6, F + 0.23, -121.0), Vector3(0.62, 0.46, 0.62))
	K.panel("gin", "stain", c + Vector3(-0.5, 0.005, 0), Vector3.UP, Vector3(1, 0, 0), 2.6, 2.0)
	K.panel("gin", "stain", Vector3(-66.8, F + 0.005, -124.8), Vector3.UP, Vector3(0, 0, 1), 1.2, 1.0)
	# The pendant control on the near post.
	var pc := Vector3(c.x - 0.25, F + 1.35, -122.2)
	K.bevel("gin", "black", pc, Vector3(0.08, 0.22, 0.12), 0.02)
	K.box("gin", "tail", pc + Vector3(-0.042, 0.05, 0), Vector3(0.005, 0.03, 0.03), 0.0, 0.0, 1.0, [])
	K.rod("gin", "black", pc + Vector3(0, 0.11, 0), Vector3(c.x - 0.18, F + 2.4, -122.4), 0.01)
	K.usable("LiftControl", pc, Vector3(0.6, 0.8, 0.6), 0.0,
		func() -> String: return S._p("Lower the lift" if lift_up else "Raise the lift"), func() -> void: _lift_toggle()).set_meta("gesture", "interact")


func _engine() -> void:
	var e := Vector3(-76.6, F, -130.5)
	# The stand: a T base on castors, an upright, a mounting head.
	K.rod("gin", "hazard", e + Vector3(-0.6, 0.08, 0), e + Vector3(0.5, 0.08, 0), 0.07)
	K.rod("gin", "hazard", e + Vector3(-0.6, 0.08, -0.45), e + Vector3(-0.6, 0.08, 0.45), 0.07)
	for p in [Vector3(0.5, 0, 0), Vector3(-0.6, 0, -0.45), Vector3(-0.6, 0, 0.45)]:
		K.cyl("gin", "rubber", e + p + Vector3(0, 0.035, -0.03), e + p + Vector3(0, 0.035, 0.03), 0.035, 8)
	K.rod("gin", "hazard", e + Vector3(-0.6, 0.08, 0), e + Vector3(-0.6, 0.85, 0), 0.08)
	K.rod("gin", "hazard", e + Vector3(-0.6, 0.85, 0), e + Vector3(-0.38, 0.85, 0), 0.08)
	# The engine: block, head, cam cover, sump, pulleys and belt, manifold.
	var b := e + Vector3(0.0, 0.85, 0)
	K.bevel("gin", "gun_metal", b, Vector3(0.62, 0.42, 0.5), 0.04)
	K.bevel("gin", "metal", b + Vector3(0, 0.27, 0), Vector3(0.64, 0.12, 0.4), 0.02)
	K.bevel("gin", "plastic_r", b + Vector3(0, 0.37, 0), Vector3(0.6, 0.08, 0.3), 0.03)
	K.bevel("gin", "metal", b + Vector3(0, -0.27, 0), Vector3(0.56, 0.12, 0.44), 0.03)
	for p in [[Vector3(0.33, 0.05, 0.0), 0.11], [Vector3(0.33, -0.12, 0.12), 0.07], [Vector3(0.33, 0.16, -0.12), 0.06]]:
		K.cyl("gin", "black", b + p[0], b + p[0] + Vector3(0.05, 0, 0), p[1], 12)
	for k in 4:
		var z := -0.18 + k * 0.12
		K.rod("gin", "rust", b + Vector3(-0.15 + k * 0.1, 0.18, 0.24), b + Vector3(-0.05 + k * 0.1, -0.1, 0.36), 0.035)
	K.rod("gin", "rust", b + Vector3(-0.2, -0.12, 0.36), b + Vector3(0.25, -0.15, 0.36), 0.05)
	K.solid(e + Vector3(-0.05, 0.6, 0), Vector3(1.2, 1.2, 0.9))
	# The hoist over it.
	var h := e + Vector3(1.2, 0, 0)
	for z in [-0.5, 0.5]:
		K.rod("gin", "hazard", h + Vector3(0, 0.06, z), h + Vector3(-1.3, 0.06, z * 0.8), 0.07)
	K.rod("gin", "hazard", h + Vector3(0, 0.06, -0.5), h + Vector3(0, 0.06, 0.5), 0.07)
	K.rod("gin", "hazard", h + Vector3(0, 0.06, 0), h + Vector3(0, 1.7, 0), 0.1)
	K.rod("gin", "hazard", h + Vector3(0, 1.65, 0), h + Vector3(-1.2, 1.9, 0), 0.09)
	K.rod("gin", "chrome", h + Vector3(-1.2, 1.85, 0), h + Vector3(-1.2, 1.35, 0), 0.02)
	K.lathe("gin", "metal", h + Vector3(-1.2, 1.28, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.04, 0.03), Vector2(0.02, 0.08), Vector2(0, 0.08)], 6)
	K.solid(h + Vector3(0, 0.9, 0), Vector3(0.2, 1.8, 0.2))
	K.usable("Engine", b, Vector3(0.9, 0.9, 0.8), 0.0,
		func() -> String: return S._p("Turn the engine over by hand"),
		func() -> void: Game.message.emit("It turns, stiff, with a scrape on every second stroke. Somebody pulled this one out of a car that was not theirs.")).set_meta("gesture", "interact")


func _racking() -> void:
	var v := VN + 0.62
	for u in [-79.7, -77.3, -74.9, -72.5]:
		for dv in [-0.28, 0.28]:
			K.box("gin", "hazard", Vector3(u, F + 1.25, v + dv), Vector3(0.07, 2.5, 0.07), 0.0, 1.0, 1.0, [])
	for y in [0.15, 0.95, 1.75, 2.45]:
		K.box("gin", "ply", Vector3(-76.1, F + y, v), Vector3(7.3, 0.04, 0.62), 0.0, 1.5, 2.0, [])
		K.box("gin", "hazard", Vector3(-76.1, F + y - 0.05, v + 0.3), Vector3(7.3, 0.06, 0.04), 0.0, 1.0, 2.0, [])
	K.solid(Vector3(-76.1, F + 1.25, v), Vector3(7.4, 2.5, 0.65))
	# What is on it, placed by a hash of the slot (no random numbers).
	for row in 3:
		var y: float = F + [0.15, 0.95, 1.75][row] + 0.02
		for k in 9:
			var u := -79.4 + k * 0.78
			var h := absi(hash(Vector2i(k, row * 7 + 3))) % 6
			match h:
				0, 1:
					K.bevel("gin", "crate" if h == 0 else "crate_g", Vector3(u, y + 0.2, v), Vector3(0.62, 0.4, 0.5), 0.02, 0.05 * (k % 3 - 1))
				2:
					_tyre(Vector3(u, y, v))
				3:
					for j in 3:
						K.lathe("gin", ["plastic_r", "metal", "plastic"][j], Vector3(u - 0.2 + j * 0.2, y, v), Vector3.UP,
							[Vector2(0, 0), Vector2(0.08, 0), Vector2(0.08, 0.24), Vector2(0.03, 0.28), Vector2(0, 0.28)], 8)
				4:
					K.rod("gin", "chrome", Vector3(u - 0.35, y + 0.08, v - 0.15), Vector3(u + 0.35, y + 0.08, v + 0.1), 0.09)
				_:
					K.bevel("gin", "black", Vector3(u, y + 0.1, v), Vector3(0.5, 0.2, 0.32), 0.04)
					K.box("gin", "head", Vector3(u, y + 0.1, v + 0.165), Vector3(0.4, 0.12, 0.01), 0.0, 0.0, 1.0, [])
	# Exhaust pipes and a bumper on the top.
	K.rod("gin", "rust", Vector3(-79.5, F + 2.55, v - 0.1), Vector3(-75.0, F + 2.55, v), 0.12)
	K.pbox("gin", "plastic", Vector3(-73.8, F + 2.62, v), Basis(), Vector3(1.6, 0.25, 0.3), 0.0, 1.0, [])


func _booth() -> void:
	var u0 := -71.2
	var u1 := UB - 0.35
	var v0 := VN + 0.35
	var v1 := -128.4
	var top := 3.2
	for p in [Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1)]:
		K.box("gin", "metal", Vector3(p.x, F + top / 2.0, p.y), Vector3(0.08, top, 0.08), 0.0, 1.0, 1.0, [])
	K.rod("gin", "metal", Vector3(u0, F + top, v0), Vector3(u0, F + top, v1), 0.06)
	K.rod("gin", "metal", Vector3(u0, F + top, v1), Vector3(u1, F + top, v1), 0.06)
	# Plastic curtains in strips, one pulled aside for the way in.
	for k in 8:
		var a := u0 + k * (u1 - u0) / 8.0
		var b := a + (u1 - u0) / 8.0 - 0.02
		if k == 1 or k == 2:
			continue
		var sway := 0.03 * float(k % 2)
		K.quad("gin", "booth", Vector3(a, F + top, v1), Vector3(b, F + top, v1), Vector3(b, F + 0.05, v1 + sway), Vector3(a, F + 0.05, v1 + sway),
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(0, 0, 1))
		K.quad("gin", "booth", Vector3(a, F + top, v1), Vector3(b, F + top, v1), Vector3(b, F + 0.05, v1 + sway), Vector3(a, F + 0.05, v1 + sway),
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(0, 0, -1))
	K.quad("gin", "booth", Vector3(u0 + 0.85, F + top, v1 + 0.05), Vector3(u0 + 1.3, F + top, v1 + 0.05), Vector3(u0 + 1.35, F + 0.4, v1 + 0.25), Vector3(u0 + 0.9, F + 0.3, v1 + 0.3),
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(0, 0, 1))
	for k in 5:
		var a := v0 + k * (v1 - v0) / 5.0
		var b := a + (v1 - v0) / 5.0 - 0.02
		K.quad("gin", "booth", Vector3(u0, F + top, a), Vector3(u0, F + top, b), Vector3(u0, F + 0.05, b), Vector3(u0, F + 0.05, a),
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(-1, 0, 0))
		K.quad("gin", "booth", Vector3(u0, F + top, a), Vector3(u0, F + top, b), Vector3(u0, F + 0.05, b), Vector3(u0, F + 0.05, a),
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(1, 0, 0))
	K.solid(Vector3(u0, F + 1.6, (v0 + v1) / 2.0), Vector3(0.06, 3.2, v1 - v0))
	K.solid(Vector3((u0 + 0.8 + u1) / 2.0 + 0.4, F + 1.6, v1), Vector3(u1 - u0 - 1.6, 3.2, 0.06))
	# Tubes overhead, an extractor on the back wall, a door on a stand being painted, the gun on a hook.
	for v in [-132.2, -130.0]:
		K.box("gin", "tube", Vector3((u0 + u1) / 2.0, F + top - 0.05, v), Vector3(3.0, 0.04, 0.06), 0.0, 0.0, 1.0, [])
	_lamp(Vector3((u0 + u1) / 2.0, F + 2.7, -131.1), COLD, 0.7)
	K.bevel("gin", "metal", Vector3(UB - 0.45, F + 1.6, -131.0), Vector3(0.3, 1.2, 1.2), 0.04)
	K.lathe("gin", "black", Vector3(UB - 0.61, F + 1.6, -131.0), Vector3(-1, 0, 0), [Vector2(0.5, 0), Vector2(0.48, 0.02), Vector2(0.0, 0.02)], 14)
	for k in 6:
		var a := TAU * k / 6.0
		K.rod("gin", "metal", Vector3(UB - 0.63, F + 1.6, -131.0), Vector3(UB - 0.63, F + 1.6 + sin(a) * 0.45, -131.0 + cos(a) * 0.45), 0.02)
	var ds := Vector3(-67.8, F, -131.0)
	K.rod("gin", "metal", ds + Vector3(0, 0, -0.5), ds + Vector3(0, 1.4, 0), 0.04)
	K.rod("gin", "metal", ds + Vector3(0, 0, 0.5), ds + Vector3(0, 1.4, 0), 0.04)
	K.pbox("gin", "crewpaint", ds + Vector3(0, 0.95, 0), Basis(Vector3.UP, PI / 2.0), Vector3(1.1, 0.75, 0.06), 0.0, 1.0, [])
	K.panel("gin", "stain", ds + Vector3(0, 0.006, 0), Vector3.UP, Vector3(1, 0, 0), 2.4, 2.0)
	K.rod("gin", "black", Vector3(u0 + 0.1, F + 1.7, -130.0), Vector3(u0 + 0.35, F + 1.5, -130.0), 0.03)
	K.bevel("gin", "metal", Vector3(u0 + 0.4, F + 1.45, -130.0), Vector3(0.14, 0.2, 0.06), 0.02)
	K.usable("SprayBooth", Vector3(u0 + 1.1, F + 1.4, v1), Vector3(1.2, 1.6, 0.6), 0.0,
		func() -> String: return S._p("Look in the spray booth"),
		func() -> void: Game.message.emit("A door in the crew's charcoal, still tacky. Resprays are what make a car somebody else's. Not for you, not yet."))


func _bench() -> void:
	var bc := Vector3(UB - 0.68, F, -125.4)
	K.bevel("gin", "wood", bc + Vector3(0, 0.9, 0), Vector3(0.75, 0.06, 3.6), 0.015)
	K.box("gin", "metal", bc + Vector3(0, 0.3, 0), Vector3(0.65, 0.03, 3.5), 0.0, 1.0, 1.5, [])
	for z in [-1.7, 1.7]:
		for x in [-0.3, 0.3]:
			K.box("gin", "metal", bc + Vector3(x, 0.44, z), Vector3(0.05, 0.88, 0.05), 0.0, 1.0, 1.0, [])
	K.solid(bc + Vector3(0, 0.46, 0), Vector3(0.75, 0.92, 3.6))
	# Pegboard and its tools.
	K.panel("gin", "peg", Vector3(UB - 0.31, F + 1.8, -125.4), Vector3(-1, 0, 0), Vector3(0, 0, 1), 3.4, 1.2)
	for k in 7:
		var z := -126.9 + k * 0.48
		K.rod("gin", "chrome", Vector3(UB - 0.34, F + 2.25, z), Vector3(UB - 0.34, F + 1.75 - 0.04 * (k % 3), z + 0.02), 0.025)
	for k in 4:
		var z := -126.7 + k * 0.7
		K.rod("gin", "plastic_r", Vector3(UB - 0.35, F + 1.4, z), Vector3(UB - 0.35, F + 1.25, z + 0.25), 0.04)
	# A vice, a grinder, cans, a radio, rags, a part being worked on.
	K.bevel("gin", "gun_metal", bc + Vector3(-0.2, 1.0, -1.4), Vector3(0.22, 0.14, 0.2), 0.02)
	K.bevel("gin", "gun_metal", bc + Vector3(-0.32, 1.0, -1.4), Vector3(0.06, 0.12, 0.24), 0.01)
	K.bevel("gin", "hazard", bc + Vector3(0.0, 1.02, -0.6), Vector3(0.3, 0.18, 0.16), 0.03)
	K.cyl("gin", "metal", bc + Vector3(0.0, 1.05, -0.5), bc + Vector3(0.0, 1.05, -0.38), 0.08, 12)
	for k in 3:
		K.lathe("gin", ["plastic_r", "metal", "hazard"][k], bc + Vector3(0.15, 0.93, 0.4 + k * 0.14), Vector3.UP,
			[Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.16), Vector2(0.02, 0.19), Vector2(0, 0.19)], 8)
	K.bevel("gin", "plastic", bc + Vector3(0.1, 1.0, 1.25), Vector3(0.18, 0.14, 0.32), 0.02)
	K.bevel("gin", "cloth", bc + Vector3(-0.1, 0.94, 0.9), Vector3(0.3, 0.03, 0.25), 0.01, 0.4)
	K.lathe("gin", "gun_metal", bc + Vector3(-0.1, 0.93, 0.0), Vector3.UP, [Vector2(0, 0), Vector2(0.16, 0), Vector2(0.16, 0.05), Vector2(0.07, 0.07),
		Vector2(0.07, 0.12), Vector2(0, 0.12)], 12)
	# The bench lamp.
	var lp := bc + Vector3(0.2, 0.93, -0.95)
	K.rod("gin", "black", lp, lp + Vector3(-0.1, 0.55, 0), 0.02)
	K.rod("gin", "black", lp + Vector3(-0.1, 0.55, 0), lp + Vector3(-0.35, 0.6, 0.1), 0.02)
	K.lathe("gin", "metal", lp + Vector3(-0.37, 0.6, 0.1), Vector3.DOWN, [Vector2(0.03, 0), Vector2(0.1, 0.12), Vector2(0.09, 0.12)], 10)
	K.lathe("gin", "bulb", lp + Vector3(-0.37, 0.5, 0.1), Vector3.UP, [Vector2(0.085, 0), Vector2(0, 0)], 10)
	_lamp(lp + Vector3(-0.45, 0.35, 0.1), WARM, 0.5)
	# The tool chest at the bench's end, the stash under the bench.
	var tc := Vector3(UB - 0.55, F, -122.75)
	K.bevel("gin", "plastic_r", tc + Vector3(0, 0.5, 0), Vector3(0.55, 1.0, 0.75), 0.03)
	for k in 6:
		K.box("gin", "chrome", tc + Vector3(-0.28, 0.2 + k * 0.14, 0), Vector3(0.01, 0.015, 0.4), 0.0, 0.0, 1.0, [])
	K.solid(tc + Vector3(0, 0.5, 0), Vector3(0.55, 1.0, 0.75))
	var sb := Vector3(UB - 0.6, F, -126.6)
	K.bevel("gin", "crate_g", sb + Vector3(0, 0.15, 0), Vector3(0.32, 0.3, 0.5), 0.02)
	K.box("gin", "metal", sb + Vector3(0, 0.31, 0), Vector3(0.06, 0.03, 0.3), 0.0, 1.0, 1.0, [])
	K.usable("GarageStash", sb + Vector3(-0.2, 0.4, 0), Vector3(0.6, 0.8, 0.7), 0.0,
		func() -> String: return S._p("Open the ammo box under the bench"), func() -> void: _stash())
	K.usable("Workbench", bc + Vector3(-0.1, 1.2, 0.2), Vector3(0.9, 0.7, 2.6), 0.0,
		func() -> String: return S._p("Use the workbench (repairs)"), func() -> void: repair_action()).set_meta("gesture", "interact")


func _corner() -> void:
	S._sofa(Vector3(-68.0, F, VS - 0.75), Vector2(0, -1), 2.0, "leather", "gin")
	var fr := Vector3(UB - 0.55, F, VS - 0.62)
	K.bevel("gin", "white", fr + Vector3(0, 0.75, 0), Vector3(0.62, 1.5, 0.62), 0.04)
	K.box("gin", "chrome", fr + Vector3(-0.32, 1.0, -0.2), Vector3(0.03, 0.4, 0.03), 0.0, 0.0, 1.0, [])
	K.panel("gin", "poster", fr + Vector3(-0.315, 1.1, 0.05), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.3, 0.45)
	K.solid(fr + Vector3(0, 0.75, 0), Vector3(0.62, 1.5, 0.62))
	K.usable("GarageFridge", fr + Vector3(-0.2, 1.0, 0), Vector3(0.8, 1.2, 0.7), 0.0,
		func() -> String: return S._p("Take a can from the fridge (3 cr)"), func() -> void: _can()).set_meta("gesture", "fridge")
	# The compressor: a tank on its side under a motor.
	var cp := Vector3(-71.0, F, VS - 0.6)
	K.lathe("gin", "hazard", cp + Vector3(-0.45, 0.32, 0), Vector3(1, 0, 0), [Vector2(0, 0), Vector2(0.2, 0.02), Vector2(0.24, 0.1), Vector2(0.24, 0.8),
		Vector2(0.2, 0.88), Vector2(0, 0.9)], 12)
	K.bevel("gin", "gun_metal", cp + Vector3(0.0, 0.68, 0), Vector3(0.4, 0.26, 0.3), 0.04)
	K.rod("gin", "black", cp + Vector3(0.3, 0.6, 0.1), Vector3(-73.0, F + 0.02, -121.6), 0.025)
	K.solid(cp + Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 0.5))
	K.panel("gin", "poster_b", Vector3(-69.5, F + 1.8, VS - 0.31), Vector3(0, 0, -1), Vector3(-1, 0, 0), 0.6, 0.9)


func _lights() -> void:
	for t in [[Vector3(-75.0, EAVES - 0.3, -124.5), 1.0], [Vector3(-75.0, EAVES - 0.3, -131.0), 0.75], [Vector3(-67.0, EAVES - 0.3, -124.5), 0.8]]:
		var p: Vector3 = t[0]
		K.bevel("gin", "metal", p + Vector3(0, 0.06, 0), Vector3(1.6, 0.08, 0.26), 0.02)
		K.box("gin", "tube", p, Vector3(1.45, 0.04, 0.06), 0.0, 0.0, 1.0, [])
		K.rod("gin", "metal", p + Vector3(-0.6, 0.1, 0), p + Vector3(-0.6, 0.55, 0), 0.01)
		K.rod("gin", "metal", p + Vector3(0.6, 0.1, 0), p + Vector3(0.6, 0.55, 0), 0.01)
		_lamp(p - Vector3(0, 0.4, 0), COLD, t[1])
	S._hanging_bulb("gin", Vector3(-68.0, 2.7, VS - 1.0), EAVES)
	_lamp(Vector3(-68.0, 2.6, VS - 1.0), WARM, 0.35)


## After commit: hang the moving groups where they belong and give them bodies.
func finish() -> void:
	lift_node = S.groups["lift"]
	lift_node.transform = Transform3D(Basis(), Vector3(-73.5, F + LIFT_UP, -124.5))
	var car_body := StaticBody3D.new()
	car_body.name = "LiftCar"
	lift_node.add_child(car_body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.3, 1.1, 1.85)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, 0.75, 0)
	car_body.add_child(cs)
	roller_node = S.groups["roller"]
	roller_node.transform = Transform3D(Basis(), Vector3(UF - 0.12, 4.2, -124.5))
	roller_node.scale = Vector3(1, 0.04, 1)
	var rb := StaticBody3D.new()
	rb.name = "Roller"
	S.K.root.add_child(rb)
	rb.position = Vector3(UF - 0.12, 2.1, -124.5)
	var rs := BoxShape3D.new()
	rs.size = Vector3(0.12, 4.2, 5.0)
	roller_shape = CollisionShape3D.new()
	roller_shape.shape = rs
	roller_shape.disabled = true
	rb.add_child(roller_shape)
	K.usable("RollerControl", Vector3(UF + 0.1, 1.4, -121.5), Vector3(1.4, 0.9, 0.5), 0.0,
		func() -> String: return S._p("Roll the door down" if roller_open else "Roll the door up"), func() -> void: _roller())


func spots(out: Dictionary) -> void:
	out["clinker_garage"] = S.spot4(Vector3(-77.6, F, -124.6), Vector2(1, 0))       # Veya by day: at the lift
	out["garage_bench"] = S.spot4(Vector3(UB - 1.45, F, -125.4), Vector2(1, 0))      # at the workbench
	out["garage_sofa"] = S.spot4(Vector3(-68.0, F, VS - 0.7), Vector2(0, -1))         # on the corner sofa (sit)
	out["garage_forecourt"] = S.spot4(Vector3(-82.6, F, -125.2), Vector2(-1, 0))      # on the forecourt, watching the street
	out["garage_lift"] = S.spot4(Vector3(-74.6, F, -126.95), Vector2(0, 1))          # beside the car on the lift
	out["garage_booth"] = S.spot4(Vector3(-69.0, F, -130.4), Vector2(1, 0))          # in the spray booth


# --- interactions ----------------------------------------------------------------------------------

## The repair point for road cars. combat.gd repairs aircraft on pads; road cars have no damage model yet, so this is
## the hook a repair of the player's car goes through when they do (cost, time, the car within reach of the bay).
func repair_action() -> void:
	var car = S.w.player.get("vehicle") if S.w.player != null else null
	if car != null:
		Game.message.emit("Get out first.")
		return
	Game.message.emit("The bench is the crew's. Road cars can't be repaired yet: bring one here when they can, and pay the crew's rate.")


func _lift_toggle() -> void:
	lift_up = not lift_up
	var tw: Tween = S.create_tween()
	tw.tween_property(lift_node, "position:y", F + (LIFT_UP if lift_up else 0.0), 3.0).set_trans(Tween.TRANS_SINE)


func _roller() -> void:
	roller_open = not roller_open
	var tw: Tween = S.create_tween()
	tw.tween_property(roller_node, "scale:y", 0.04 if roller_open else 1.0, 2.5)
	roller_shape.set_deferred("disabled", roller_open)


func _stash() -> void:
	var story: Dictionary = Game.social.get("story", {})
	if int(story.get("clinker_stash_day", -1)) == Game.day:
		Game.message.emit("Empty now. You already helped yourself today.")
		return
	story["clinker_stash_day"] = Game.day
	Game.social["story"] = story
	Game.credits += 30
	var rep: Dictionary = Game.social.get("rep", {})
	rep["street"] = int(rep.get("street", 0)) - 3
	Game.message.emit("Crew money, rolled in a rag. You pocket 30 cr. If the Clinkers notice, they'll know who.")


func _can() -> void:
	if Game.credits < 3:
		Game.message.emit("Not enough credits.")
		return
	Game.credits -= 3
	Game.energy = minf(100.0, Game.energy + 5.0)
	Game.message.emit("A can of something sweet and fizzy. -3 cr")
