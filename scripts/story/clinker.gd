extends Node3D
## The CLINKER crew's two places (GAMEPLAY.md "People and interactions": the Sump gang, lieutenant VEYA RANDT).
##
## THE TENEMENT (block (2, 0) of the Kiln Sump, on the v = 48 street's face): a two-storey block the crew holds.
## Outside: a steel street door that opens (doors.gd leaf and frame, welded plates, caged bulb, a camera), a slotted
## steel shutter over one window and bars on the other, the crew's tag sprayed big on the upper wall and on the shutter,
## throw-ups, drums and a lookout crate by the door, a roof with a tank and an aerial. Inside, the den: two scrap
## sofas round a cable-drum table facing a wall screen and a CRT (four feeds), a pool table under a tube, a bar made of
## two car bonnets on oil drums with bottles and a beer fridge, a small amber neon of the tag, a dice table, a
## dartboard, a gun rack (foot.gd's models), contraband crates, posters and scrawls, a steel stair up. Upstairs, Veya's
## room: a desk under a pinned map of the Sump, a lamp with its own switch, a cot and footlocker, a chair at the window
## over the street, a heavy bag, lockers and two crew mattresses. Under SUMP_TOP (12.3) throughout.
## THE GARAGE (outer streets, north side, off the u = -96 street): a corrugated shed with a forecourt; see
## clinker_garage.gd.
##
## Built in Kiln's local frame (a root node turned onto the grid: x = u, z = v), through clinker_kit.gd: batches per
## group (exterior groups lit from the island's pool, interior groups from their own lamps), one collision body,
## usable bodies on layer 2. Every light also goes into the island's pool (per-pixel on LIGHTING HIGH, and the street
## outside picks up the spill). No random numbers but `fun` (dice, darts: seeded from the clock, gameplay only).

const Plan := preload("res://scripts/expansion/plan.gd")
const Kit := preload("res://scripts/story/clinker_kit.gd")
const Garage := preload("res://scripts/story/clinker_garage.gd")
const Doors := preload("res://scripts/doors.gd")
const Hd := preload("res://scripts/textures_hd.gd")

## Footprints Kiln's ground leaves empty (local u, v): the tenement's lot on block (2, 0)'s v = 48 face, and the
## garage's two lots on block (-2, -3) (the north row, off the u = -96 street).
const KEEP := [Rect2(109.6, 30.6, 15.9, 9.4), Rect2(-88.0, -138.0, 26.5, 20.5)]

# The tenement (local).
const U0 := 110.0
const U1 := 125.0
const V0 := 31.0
const V1 := 39.6
const T := 0.3
const F0 := 0.15      # ground floor
const C0 := 3.35      # its ceiling
const F1 := 3.6       # upper floor
const C1 := 6.6       # its ceiling
const ROOF := 6.9
const AMBER := Color(1.0, 0.6, 0.2)
const WARM := Color(1.0, 0.74, 0.46)
const COLD := Color(0.82, 0.9, 1.0)
const INSIDE_AMB := Vector3(0.13, 0.12, 0.135)
const SUMP_AMB := Vector3(0.15, 0.13, 0.21)

var w
var K                       # clinker_kit.gd
var frame := Transform3D()  # local -> world
var spots := {}
var lights := {}            # group -> [[local pos, Color * strength, pool index], ...]
var groups := {}            # committed group nodes
var seated := false
var stand_at := Vector3.ZERO
var fun := RandomNumberGenerator.new()
var door_open := false
var door_pivot: Node3D
var tv_on := true
var lamp_on := true
var crate_line := 0
var garage                  # clinker_garage.gd
var crowd: Array = []       # kiln_crowd.gd puts generic people here first: the crew hanging about (world points)


func _ready() -> void:
	fun.randomize()


func build(world) -> void:
	w = world
	var a := deg_to_rad(Plan.KILN_ANGLE)
	frame = Transform3D(Basis(Vector3(cos(a), 0, sin(a)), Vector3.UP, Vector3(-sin(a), 0, cos(a))),
		Vector3(Plan.KILN_CENTRE.x, 0.0, Plan.KILN_CENTRE.y))
	var root := Node3D.new()
	root.name = "ClinkerFrame"
	root.transform = frame
	add_child(root)
	K = Kit.new(w, root)
	_defs()
	K.look("out", SUMP_AMB, 20.0)
	K.look("door", SUMP_AMB, 14.0)
	for g in ["in", "tv"]:
		K.look(g, INSIDE_AMB, 9.0)
	_tenement_shell()
	_front()
	_den()
	_bar()
	_lounge()
	_stair()
	_upstairs()
	_roof()
	garage = Garage.new()
	garage.build(self)
	groups = K.commit()
	_door_finish()
	garage.finish()
	_spots()


func light(_world) -> void:
	for g in K.groups:
		var mats: Array = K.mats_of(g)
		if lights.has(g):
			_own_lights(g)
		else:
			var c: Vector3 = W(Vector3(117.0, 2.0, 35.0)) if not str(g).begins_with("g") else W(Vector3(-75.0, 2.0, -127.0))
			w.island._light_materials(mats, c, 36.0, w.MAX_LIGHTS)


## Groups lit by their own lamps (interiors): what `lights` holds for them, in world space.
func _own_lights(g: String) -> void:
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	for l in lights[g]:
		p.append(W(l[0]))
		c.append(Vector3(l[1].r, l[1].g, l[1].b) * (0.0 if l.size() > 3 and not l[3].call() else 1.0))
	while p.size() < w.MAX_LIGHTS:
		p.append(Vector3.ZERO)
		c.append(Vector3.ZERO)
	for m in K.mats_of(g):
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		m.set_shader_parameter("light_count", lights[g].size())


## A light at a local point: into the island's pool and, for interior groups, their own lists. `on` (Callable -> bool)
## makes it switchable.
func _lamp(at: Vector3, col: Color, strength: float, in_groups: Array, on := Callable()) -> void:
	var idx: int = w.island.lights_pos.size()
	w.island._light(W(at), col, strength)
	for g in in_groups:
		if not lights.has(g):
			lights[g] = []
		var e := [at, col * strength, idx]
		if on.is_valid():
			e.append(on)
		lights[g].append(e)


## Switches the pool's copy of a light after a toggle, and asks lighting.gd to pick again.
func _relight(at_local: Vector3, col: Color, strength: float, on: bool) -> void:
	var p := W(at_local)
	for i in w.island.lights_pos.size():
		if (w.island.lights_pos[i] as Vector3).distance_to(p) < 0.01:
			w.island.lights_col[i] = Vector3(col.r, col.g, col.b) * (strength if on else 0.0)
	var lg = w.get("lighting")
	if lg != null:
		lg.pool_size = -1
	for g in lights:
		_own_lights(g)


func W(p: Vector3) -> Vector3:
	return frame * p


## World heading (player rotation.y) facing a local direction.
func heading(d: Vector2) -> float:
	var wd := frame.basis * Vector3(d.x, 0, d.y)
	return atan2(wd.x, wd.z)


func spot4(p: Vector3, face: Vector2) -> Vector4:
	var q := W(p)
	return Vector4(q.x, q.y, q.z, heading(face))


func map_marks() -> Array:
	return [{"name": "CLINKER TENEMENT", "pos": W(Vector3(117.5, 0, 42.0))},
		{"name": "CLINKER GARAGE", "pos": W(Vector3(-86.0, 0, -127.0))}]


# --- materials -------------------------------------------------------------------------------------

func _defs() -> void:
	var it := func(n: String, kind: String, c: Color) -> Texture2D: return Kit.itex(n, kind, c)
	K.def("ext", it.call("ext", "concrete", Color(0.36, 0.34, 0.31)))
	K.def("ext_low", it.call("extlow", "plaster", Color(0.26, 0.25, 0.235)))
	K.def("plaster", it.call("plaster", "plaster", Color(0.42, 0.41, 0.36)))
	K.def("floor", it.call("floor", "concrete", Color(0.30, 0.29, 0.28)))
	K.def("ceil", it.call("ceil", "concrete", Color(0.33, 0.32, 0.31)))
	K.def("planks", it.call("planks", "planks", Color(0.33, 0.25, 0.18)))
	K.def("wood", it.call("wood", "grain", Color(0.38, 0.29, 0.20)))
	K.def("ply", it.call("ply", "grain", Color(0.44, 0.37, 0.28)))
	K.def("metal", it.call("metal", "metal", Color(0.33, 0.34, 0.36)))
	K.def("gun_metal", it.call("gunm", "metal", Color(0.2, 0.21, 0.22)))
	K.def("rust", it.call("rust", "rust", Color(0.36, 0.25, 0.18)))
	K.def("leather", it.call("leather", "fabric", Color(0.30, 0.22, 0.17)))
	K.def("cloth", it.call("cloth", "fabric", Color(0.26, 0.27, 0.25)))
	K.def("blanket", it.call("blanket", "sheet", Color(0.34, 0.30, 0.25)))
	K.def("felt", it.call("felt", "fabric", Color(0.21, 0.29, 0.24)))
	K.def("rug", it.call("rug", "fabric", Color(0.31, 0.22, 0.2)))
	K.def("bonnet", it.call("bonnet", "metal", Color(0.40, 0.29, 0.26)))
	K.def("primer", it.call("primer", "metal", Color(0.40, 0.40, 0.39)))
	K.def("crewpaint", it.call("crewpaint", "metal", Color(0.17, 0.17, 0.18)))
	K.def("chrome", it.call("chrome", "metal", Color(0.55, 0.56, 0.58)))
	K.def("plastic", it.call("plastic", "plastic", Color(0.28, 0.31, 0.30)))
	K.def("plastic_r", it.call("plasticr", "plastic", Color(0.42, 0.31, 0.28)))
	K.def("hazard", it.call("haz", "plastic", Color(0.46, 0.41, 0.31)))
	K.def("booth", it.call("booth", "sheet", Color(0.55, 0.56, 0.54)))
	K.def("steel", Doors.steel())
	K.def("door", Doors.leaf("flat", AMBER))
	K.def("door_lamp", Doors.white(), 1.0, AMBER)
	K.def("black", Kit.plain(Color(0.06, 0.06, 0.065)))
	K.def("rubber", Kit.plain(Color(0.09, 0.09, 0.09)))
	K.def("carglass", Kit.plain(Color(0.07, 0.08, 0.09)))
	K.def("glass_g", Kit.plain(Color(0.20, 0.26, 0.21)))
	K.def("glass_b", Kit.plain(Color(0.30, 0.22, 0.14)))
	K.def("glass_c", Kit.plain(Color(0.46, 0.48, 0.46)))
	K.def("paper", Kit.plain(Color(0.68, 0.66, 0.58)))
	K.def("cash", Kit.plain(Color(0.40, 0.43, 0.35)))
	K.def("white", Kit.plain(Color(0.78, 0.76, 0.72)))
	K.def("stripe", Kit.plain(Color(0.55, 0.43, 0.24)))
	K.def("tail", Kit.plain(Color(0.6, 0.14, 0.1), true))
	K.def("head", Kit.plain(Color(0.72, 0.72, 0.66)))
	K.def("bulb", Kit.plain(Color(1.0, 0.8, 0.55)), 1.0)
	K.def("lampbulb", Kit.plain(Color(1.0, 0.8, 0.55)), 1.0)
	K.def("tube", Kit.plain(Color(0.9, 0.93, 0.96)), 1.0)
	K.def("neon", Kit.plain(Color(1.0, 0.58, 0.2)), 1.0, Color.WHITE, 0.0, 0.25)
	K.def("fire", Kit.plain(Color(1.0, 0.48, 0.14)), 1.0, Color.WHITE, 0.0, 0.5)
	K.def("tv", Kit.paint("tv"), 0.0, Color.WHITE, 0.0, 0.12)
	K.def("tag", Kit.paint("tag_r"), 0.0, Color.WHITE, 0.5)
	K.def("tag_w", Kit.paint("tag_w"), 0.0, Color.WHITE, 0.5)
	K.def("scrawl_a", Kit.paint("scrawl_a"), 0.0, Color.WHITE, 0.5)
	K.def("scrawl_b", Kit.paint("scrawl_b"), 0.0, Color.WHITE, 0.5)
	K.def("map", Kit.paint("map"))
	K.def("dart", Kit.paint("dart"))
	K.def("shutter", Kit.paint("shutter_a"))
	K.def("shutter_b", Kit.paint("shutter_b"))
	K.def("stain", Kit.paint("stain"), 0.0, Color.WHITE, 0.5)
	K.def("crate", Kit.paint("crate_a"))
	K.def("crate_g", Kit.paint("crate_g"))
	K.def("poster", Kit.paint("poster_a"))
	K.def("poster_b", Kit.paint("poster_b"))
	K.def("peg", Kit.paint("peg"))
	K.def("sign", Hd.cached("lightbox", [5]))
	K.def("lamp", Kit.plain(Color(0.95, 0.96, 1.0)), 1.0)
	var isl = w.island
	K.def("corr", isl.defs["kn_corrugated"]["tex"] if isl.defs.has("kn_corrugated") else Kit.itex("corr", "metal", Color(0.35, 0.35, 0.34)))
	K.def("roof", isl.defs["roof"]["tex"] if isl.defs.has("roof") else Kit.itex("roof", "concrete", Color(0.3, 0.3, 0.3)))
	if ResourceLoader.exists("res://models/weapons/colormap.res"):
		K.def("gunkit", load("res://models/weapons/colormap.res"))


# --- the shell ---------------------------------------------------------------------------------------

## A straight wall with holes: along u (at v = `line`) when `along_u`, else along v (at u = `line`). The outer face is
## at `line`, the wall runs `out` (+1 / -1) of the room... i.e. thickness from line - out * T to line. Holes are
## [s0, s1, y0, y1] in the wall's own s. Outer skin `kout` (group "out"), inner skin `kin` (group "in"), collision whole.
func _wall(along_u: bool, line: float, out: float, s0: float, s1: float, y0: float, y1: float, holes: Array,
		kout := "ext", kin := "plaster", gout := "out", gin := "in", tile := 3.0) -> void:
	var pieces: Array = []
	var cuts: Array = holes.duplicate()
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var s := s0
	for h in cuts:
		if h[0] > s:
			pieces.append([s, h[0], y0, y1])
		if h[2] > y0:
			pieces.append([h[0], h[1], y0, h[2]])
		if h[3] < y1:
			pieces.append([h[0], h[1], h[3], y1])
		s = h[1]
	if s < s1:
		pieces.append([s, s1, y0, y1])
	for p in pieces:
		var sm := (float(p[0]) + float(p[1])) / 2.0
		var ln := float(p[1]) - float(p[0])
		var ym := (float(p[2]) + float(p[3])) / 2.0
		var ht := float(p[3]) - float(p[2])
		for skin in [[line - out * T * 0.25, kout, gout], [line - out * T * 0.75, kin, gin]]:
			var c := Vector3(sm, ym, skin[0]) if along_u else Vector3(skin[0], ym, sm)
			var size := Vector3(ln, ht, T * 0.5) if along_u else Vector3(T * 0.5, ht, ln)
			K.box(skin[2], skin[1], c, size, 0.0, tile, 1.0, [])
		var cc := Vector3(sm, ym, line - out * T * 0.5) if along_u else Vector3(line - out * T * 0.5, ym, sm)
		K.solid(cc, Vector3(ln, ht, T) if along_u else Vector3(T, ht, ln))


# Holes in the front wall (v = V1): [u0, u1, y0, y1].
const DOOR := [111.45, 112.65, 0.0, 2.35]
const WIN_A := [115.0, 118.0, 1.0, 2.3]
const WIN_B := [120.5, 123.0, 1.0, 2.3]
const WIN_C := [115.5, 119.0, 4.5, 5.9]
const WIN_D := [121.0, 123.5, 4.5, 5.9]
const WIN_E := [112.0, 113.5, 4.8, 5.6]    # back wall, over the cot


func _tenement_shell() -> void:
	# Walls: front (outer face v = V1), back (outer face v = V0), west (u = U0), east (u = U1).
	_wall(true, V1, 1.0, U0, U1, 0.0, ROOF, [DOOR, WIN_A, WIN_B, WIN_C, WIN_D], "ext", "plaster")
	_wall(true, V0, -1.0, U0, U1, 0.0, ROOF, [WIN_E], "ext", "plaster")
	_wall(false, U0, -1.0, V0 + T, V1 - T, 0.0, ROOF, [], "ext", "plaster")
	_wall(false, U1, 1.0, V0 + T, V1 - T, 0.0, ROOF, [], "ext", "plaster")
	# A dark painted plinth band outside the ground floor, a string course over it, a cornice.
	for f in [[true, V1, 1.0], [true, V0, -1.0], [false, U0, -1.0], [false, U1, 1.0]]:
		var along: bool = f[0]
		var line: float = f[1] + f[2] * 0.02
		var s0 := U0 - 0.02 if along else V0
		var s1 := U1 + 0.02 if along else V1
		var holes: Array = [DOOR, WIN_A, WIN_B] if (along and f[2] > 0.0) else []
		var s := s0
		var cuts: Array = []
		for h in holes:
			cuts.append([h[0], h[1], h[2]])
		cuts.append([s1, s1, 3.0])
		for h in cuts:
			if h[0] > s:
				var c := Vector3((s + h[0]) / 2.0, 1.5, line) if along else Vector3(line, 1.5, (s + h[0]) / 2.0)
				K.box("out", "ext_low", c, Vector3(h[0] - s, 3.0, 0.04) if along else Vector3(0.04, 3.0, h[0] - s), 0.0, 3.0, 1.0, ["bottom"])
			if float(h[2]) > 0.1 and h[1] > h[0]:
				var cl := Vector3((h[0] + h[1]) / 2.0, float(h[2]) / 2.0, line) if along else Vector3(line, float(h[2]) / 2.0, (h[0] + h[1]) / 2.0)
				K.box("out", "ext_low", cl, Vector3(h[1] - h[0], h[2], 0.04) if along else Vector3(0.04, h[2], h[1] - h[0]), 0.0, 3.0, 1.0, ["bottom"])
			s = h[1]
		var sc := Vector3((s0 + s1) / 2.0, 3.45, line + f[2] * 0.06) if along else Vector3(line + f[2] * 0.06, 3.45, (s0 + s1) / 2.0)
		K.box("out", "ext", sc, Vector3(s1 - s0 + 0.12, 0.2, 0.16) if along else Vector3(0.16, 0.2, s1 - s0 + 0.12), 0.0, 3.0, 2.0, [])
	# Floors and ceilings.
	K.box("in", "floor", Vector3((U0 + U1) / 2.0, F0 - 0.06, (V0 + V1) / 2.0), Vector3(U1 - U0 - 2 * T, 0.12, V1 - V0 - 2 * T), 0.0, 3.0, 1.0, ["bottom"])
	K.solid(Vector3((U0 + U1) / 2.0, F0 / 2.0, (V0 + V1) / 2.0), Vector3(U1 - U0, F0, V1 - V0))
	# The upper floor, open over the stair (u 119.2..U1 - T, v V0 + T..32.45).
	for r in [Rect2(U0 + T, 32.45, U1 - U0 - 2 * T, V1 - T - 32.45), Rect2(U0 + T, V0 + T, 119.2 - U0 - T, 32.45 - V0 - T)]:
		var c := Vector3(r.get_center().x, (C0 + F1) / 2.0, r.get_center().y)
		K.box("in", "ceil", c, Vector3(r.size.x, F1 - C0, r.size.y), 0.0, 3.0, 1.0, [], "planks")
		K.solid(c, Vector3(r.size.x, F1 - C0, r.size.y))
	# Roof slab: concrete underside inside, roofing on top outside, a parapet.
	var rc := Vector3((U0 + U1) / 2.0, (C1 + ROOF) / 2.0, (V0 + V1) / 2.0)
	K.box("out", "ext", rc, Vector3(U1 - U0, ROOF - C1, V1 - V0), 0.0, 3.0, 2.0, ["bottom"], "roof")
	K.panel("in", "ceil", Vector3(rc.x, C1, rc.z), Vector3.DOWN, Vector3(1, 0, 0), U1 - U0 - 2 * T, V1 - V0 - 2 * T, false,
		Rect2(0, 0, (U1 - U0) / 3.0, (V1 - V0) / 3.0))
	K.solid(rc, Vector3(U1 - U0, ROOF - C1, V1 - V0))
	for e in [[Vector3(rc.x, ROOF + 0.4, V1 - 0.12), Vector3(U1 - U0, 0.8, 0.24)], [Vector3(rc.x, ROOF + 0.4, V0 + 0.12), Vector3(U1 - U0, 0.8, 0.24)],
			[Vector3(U0 + 0.12, ROOF + 0.4, rc.z), Vector3(0.24, 0.8, V1 - V0 - 0.48)], [Vector3(U1 - 0.12, ROOF + 0.4, rc.z), Vector3(0.24, 0.8, V1 - V0 - 0.48)]]:
		K.box("out", "ext", e[0], e[1], 0.0, 3.0, 2.0, ["bottom"])
	# Window frames: deep steel reveals and sills on every hole but the door.
	for h in [WIN_A, WIN_B, WIN_C, WIN_D]:
		_window_frame(true, V1, 1.0, h)
	_window_frame(true, V0, -1.0, WIN_E)


func _window_frame(along_u: bool, line: float, out: float, h: Array) -> void:
	var cu := (float(h[0]) + float(h[1])) / 2.0
	var wd := float(h[1]) - float(h[0])
	var y0: float = h[2]
	var y1: float = h[3]
	# Sill outside, a lintel line, a thin frame inside the reveal.
	K.bevel("out", "ext", Vector3(cu, y0 - 0.05, line + out * 0.06), Vector3(wd + 0.24, 0.1, 0.2), 0.02)
	for s in [-1.0, 1.0]:
		K.box("out", "metal", Vector3(cu + s * (wd / 2.0 - 0.03), (y0 + y1) / 2.0, line - out * 0.08), Vector3(0.06, y1 - y0, 0.08), 0.0, 1.0, 1.0, [])
	K.box("out", "metal", Vector3(cu, y1 - 0.03, line - out * 0.08), Vector3(wd, 0.06, 0.08), 0.0, 1.0, 1.0, [])
	K.box("out", "metal", Vector3(cu, y0 + 0.03, line - out * 0.08), Vector3(wd, 0.06, 0.08), 0.0, 1.0, 1.0, [])


# --- the street face ------------------------------------------------------------------------------------

func _front() -> void:
	var dz := V1 + 0.02
	# The door: welded plates round a doors.gd frame (built in _door_finish's group).
	K.box("out", "rust", Vector3(112.05, 1.45, dz + 0.01), Vector3(1.9, 2.9, 0.03), 0.0, 1.0, 1.0, ["bottom"])
	for y in [0.6, 1.9]:
		K.box("out", "metal", Vector3(112.05, y, dz + 0.05), Vector3(1.95, 0.08, 0.05), 0.0, 1.0, 1.0, [])
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: K.box("out", m, at, dims, 0.0, 0.0, 1.0, []),
		"steel", "door_lamp", Vector3(HINGE.x + LEAF_W / 2.0, 0.04, V1 - 0.12), false, LEAF_W, LEAF_H + 0.08, 0.36)
	K.solid(Vector3(HINGE.x + LEAF_W / 2.0, 0.07, V1 - 0.12), Vector3(LEAF_W + 0.3, 0.06, 0.4))
	_door_leaf()
	# A caged bulb, a camera on a bracket.
	var bulb := Vector3(112.05, 2.78, dz + 0.28)
	K.lathe("out", "bulb", bulb - Vector3(0, 0.08, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.05, 0.03), Vector2(0.06, 0.08), Vector2(0.03, 0.14), Vector2(0, 0.14)], 8)
	for k in 6:
		var a := TAU * k / 6.0
		K.rod("out", "metal", bulb + Vector3(cos(a) * 0.09, -0.1, sin(a) * 0.09), bulb + Vector3(cos(a) * 0.09, 0.12, sin(a) * 0.09), 0.012)
	K.rod("out", "metal", bulb + Vector3(0, 0.12, 0), Vector3(112.05, 2.9, dz), 0.03)
	K.box("out", "metal", Vector3(112.05, 2.9, dz + 0.03), Vector3(0.18, 0.18, 0.04), 0.0, 1.0, 1.0, [])
	_lamp(bulb, AMBER, 0.75, [])
	var cam := Vector3(113.5, 3.05, dz + 0.32)
	K.rod("out", "metal", Vector3(113.5, 3.05, dz), cam, 0.04)
	K.bevel("out", "white", cam + Vector3(0.05, 0.02, 0.05), Vector3(0.14, 0.13, 0.3), 0.03, 0.4)
	K.box("out", "black", cam + Vector3(0.1, 0.02, 0.2), Vector3(0.08, 0.08, 0.02), 0.4, 0.0, 1.0, [])
	# The shutter over window A: two steel sheets with a slit, the tag on them.
	var wa := WIN_A
	K.panel("out", "shutter", Vector3(116.5, 1.4, dz + 0.04), Vector3(0, 0, 1), Vector3(1, 0, 0), 3.1, 0.82, false, Rect2(0, 0.38, 1, 0.6))
	K.panel("out", "shutter", Vector3(116.5, 2.17, dz + 0.04), Vector3(0, 0, 1), Vector3(1, 0, 0), 3.1, 0.34, false, Rect2(0, 0.02, 1, 0.25))
	K.panel("in", "rust", Vector3(116.5, 1.4, V1 - T - 0.02), Vector3(0, 0, -1), Vector3(-1, 0, 0), 3.0, 0.82)
	K.panel("in", "rust", Vector3(116.5, 2.17, V1 - T - 0.02), Vector3(0, 0, -1), Vector3(-1, 0, 0), 3.0, 0.34)
	K.solid(Vector3(116.5, 1.65, V1 - 0.1), Vector3(wa[1] - wa[0], 1.3, 0.1))
	for x in [115.1, 117.9]:
		K.box("out", "metal", Vector3(x, 1.65, dz + 0.07), Vector3(0.1, 1.42, 0.06), 0.0, 1.0, 1.0, [])
	_lamp(Vector3(116.5, 1.9, V1 + 0.4), WARM, 0.18, [])
	# Bars on window B and the upper windows (D is boarded below the bars).
	for h in [WIN_B, WIN_C, WIN_D]:
		var n := int((float(h[1]) - float(h[0])) / 0.14)
		for k in n:
			var x := float(h[0]) + 0.07 + k * (float(h[1]) - float(h[0]) - 0.14) / float(maxi(1, n - 1))
			K.rod("out", "metal", Vector3(x, float(h[2]), V1 - 0.05), Vector3(x, float(h[3]), V1 - 0.05), 0.022)
		for y in [float(h[2]) + 0.3, float(h[3]) - 0.25]:
			K.rod("out", "metal", Vector3(float(h[0]), y, V1 - 0.05), Vector3(float(h[1]), y, V1 - 0.05), 0.035)
		K.solid(Vector3((float(h[0]) + float(h[1])) / 2.0, (float(h[2]) + float(h[3])) / 2.0, V1 - 0.05),
			Vector3(float(h[1]) - float(h[0]), float(h[3]) - float(h[2]), 0.06))
	for k in 3:
		K.bevel("out", "ply", Vector3(122.25 + (k - 1) * 0.02, 4.75 + k * 0.17, V1 - 0.2), Vector3(2.4, 0.16, 0.025), 0.005, 0.03 * (k - 1))
	K.bevel("in", "ply", Vector3(122.25, 4.9, V1 - T - 0.03), Vector3(2.5, 0.75, 0.02), 0.005)
	# The tag, big on the upper wall; throw-ups along the ground floor and round the corner.
	K.panel("out", "tag", Vector3(113.0, 5.0, V1 + 0.015), Vector3(0, 0, 1), Vector3(1, 0, 0), 2.7, 2.7)
	K.panel("out", "scrawl_a", Vector3(119.25, 0.85, V1 + 0.045), Vector3(0, 0, 1), Vector3(1, 0, 0), 2.2, 1.1)
	K.panel("out", "scrawl_b", Vector3(123.9, 0.6, V1 + 0.045), Vector3(0, 0, 1), Vector3(1, 0, 0), 1.9, 0.9)
	K.panel("out", "scrawl_a", Vector3(U0 - 0.045, 1.5, 35.0), Vector3(-1, 0, 0), Vector3(0, 0, -1), 6.0, 3.0)
	K.panel("out", "tag_w", Vector3(U0 - 0.05, 4.6, 33.0), Vector3(-1, 0, 0), Vector3(0, 0, -1), 2.0, 2.0)
	K.panel("out", "scrawl_b", Vector3(117.5, 1.2, V0 - 0.045), Vector3(0, 0, -1), Vector3(-1, 0, 0), 5.0, 2.5)
	# Drums by the door, the lookout's crate seat and a brazier drum.
	for d in [Vector2(110.45, 39.85), Vector2(110.5, 40.45)]:
		_drum("out", Vector3(d.x, 0.04, d.y), 0.29, 0.88, "rust")
	_drum("out", Vector3(114.35, 0.12, 40.55), 0.28, 0.82, "rust")
	K.lathe("out", "fire", Vector3(114.35, 0.9, 40.55), Vector3.UP, [Vector2(0, 0), Vector2(0.24, 0.0), Vector2(0.12, 0.18), Vector2(0, 0.22)], 8)
	_lamp(Vector3(114.35, 1.3, 40.6), Color(1.0, 0.5, 0.18), 0.45, [])
	K.bevel("out", "plastic", Vector3(113.55, 0.36, 40.7), Vector3(0.55, 0.42, 0.4), 0.03, 0.2)
	K.solid(Vector3(114.35, 0.5, 40.55), Vector3(0.6, 1.0, 0.6))
	K.solid(Vector3(110.47, 0.5, 40.15), Vector3(0.6, 1.0, 1.2))
	# A gas meter and pipes on the west wall; a downpipe.
	K.bevel("out", "metal", Vector3(U0 - 0.18, 1.3, 38.0), Vector3(0.3, 0.5, 0.45), 0.03)
	K.cyl("out", "rust", Vector3(U0 - 0.12, 0.0, 37.6), Vector3(U0 - 0.12, 1.1, 37.6), 0.04, 6)
	K.cyl("out", "rust", Vector3(U1 - 0.3, 0.0, V1 + 0.12), Vector3(U1 - 0.3, ROOF + 0.3, V1 + 0.12), 0.06, 8)
	# Stains on the ground at the door.
	K.panel("out", "stain", Vector3(112.6, 0.135, 40.6), Vector3.UP, Vector3(1, 0, 0), 1.6, 1.2)


func _drum(g: String, foot: Vector3, r: float, h: float, key: String) -> void:
	K.lathe(g, key, foot, Vector3.UP, [Vector2(0, 0), Vector2(r - 0.01, 0), Vector2(r, 0.03), Vector2(r, h * 0.3),
		Vector2(r + 0.012, h * 0.32), Vector2(r, h * 0.34), Vector2(r, h * 0.66), Vector2(r + 0.012, h * 0.68), Vector2(r, h * 0.7),
		Vector2(r, h - 0.03), Vector2(r - 0.015, h), Vector2(0, h - 0.02)], 12, 0.0)


## The street door: a steel leaf (doors.gd) on a hinge that swings in; the frame is drawn in `_front`.
const LEAF_W := 1.06
const LEAF_H := 2.28
const HINGE := Vector3(111.52, 0.12, 39.48)


func _door_leaf() -> void:
	# Built round the hinge (x along the leaf, z through it); `_door_finish` stands the group on the hinge.
	var c := Vector3(LEAF_W / 2.0, LEAF_H / 2.0, 0)
	K.panel("door", "door", c + Vector3(0, 0, 0.036), Vector3(0, 0, 1), Vector3(1, 0, 0), LEAF_W, LEAF_H)
	K.panel("door", "door", c - Vector3(0, 0, 0.036), Vector3(0, 0, -1), Vector3(-1, 0, 0), LEAF_W, LEAF_H)
	K.box("door", "steel", c + Vector3(LEAF_W / 2.0 - 0.01, 0, 0), Vector3(0.02, LEAF_H, 0.072), 0.0, 0.0, 1.0, [])
	K.box("door", "steel", c - Vector3(LEAF_W / 2.0 - 0.01, 0, 0), Vector3(0.02, LEAF_H, 0.072), 0.0, 0.0, 1.0, [])
	K.box("door", "steel", c + Vector3(0, LEAF_H / 2.0 - 0.01, 0), Vector3(LEAF_W, 0.02, 0.072), 0.0, 0.0, 1.0, [])
	# A welded bar bracket and a sliding view slot outside.
	K.box("door", "rust", c + Vector3(0, 0.25, 0.045), Vector3(LEAF_W - 0.1, 0.07, 0.02), 0.0, 1.0, 1.0, [])
	K.box("door", "black", c + Vector3(0, 0.42, 0.04), Vector3(0.22, 0.05, 0.012), 0.0, 1.0, 1.0, [])


func _door_finish() -> void:
	var holder: Node3D = groups["door"]
	holder.transform = Transform3D(Basis(), HINGE)
	door_pivot = holder
	var leaf := StaticBody3D.new()
	leaf.name = "ClinkerDoorLeaf"
	leaf.position = Vector3(LEAF_W / 2.0, LEAF_H / 2.0, 0)
	holder.add_child(leaf)
	var shape := BoxShape3D.new()
	shape.size = Vector3(LEAF_W, LEAF_H, 0.07)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	leaf.add_child(cs)
	leaf.set_meta("tip", "use")
	leaf.set_meta("prompt", func() -> String: return _p("Shut the door" if door_open else "Open the door"))
	leaf.set_meta("action", func() -> void: _swing())


func _swing() -> void:
	door_open = not door_open
	var tw := create_tween()
	tw.tween_property(door_pivot, "rotation:y", deg_to_rad(95.0) if door_open else 0.0, 0.6).set_trans(Tween.TRANS_SINE)


# --- the den ----------------------------------------------------------------------------------------------

func _den() -> void:
	# Hanging bulbs and the pool table's tube; pipes along the ceiling.
	for b in [[Vector3(111.6, 2.75, 37.4), 0.45], [Vector3(119.8, 2.75, 33.6), 0.4]]:
		_hanging_bulb("in", b[0], C0)
		_lamp(b[0], WARM, b[1], ["in", "tv"])
	K.cyl("in", "metal", Vector3(U0 + T, 3.12, 38.85), Vector3(U1 - T, 3.12, 38.85), 0.05, 6)
	K.cyl("in", "rust", Vector3(U0 + T, 3.2, 38.6), Vector3(U1 - T, 3.2, 38.6), 0.035, 6)
	for x in [112.0, 116.0, 120.0, 124.0]:
		K.box("in", "metal", Vector3(x, 3.25, 38.7), Vector3(0.04, 0.2, 0.4), 0.0, 1.0, 1.0, [])
	# Rug under the lounge, stains on the floor.
	K.panel("in", "rug", Vector3(122.4, F0 + 0.004, 36.4), Vector3.UP, Vector3(1, 0, 0), 3.2, 2.8, false, Rect2(0, 0, 2, 2))
	K.panel("in", "stain", Vector3(116.6, F0 + 0.006, 37.8), Vector3.UP, Vector3(1, 0, 0), 1.3, 1.1)
	K.panel("in", "stain", Vector3(113.6, F0 + 0.006, 33.9), Vector3.UP, Vector3(0, 0, 1), 1.0, 0.9)
	# Pool table under a tube.
	_pool_table(Vector3(116.8, F0, 35.6))
	# Dice table: a cable drum with crates to sit on.
	var dc := Vector3(113.3, F0, 37.0)
	K.lathe("in", "wood", dc, Vector3.UP, [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.42, 0.06), Vector2(0.17, 0.06), Vector2(0.17, 0.64),
		Vector2(0.46, 0.64), Vector2(0.46, 0.71), Vector2(0, 0.71)], 14, 0.0)
	for d in [Vector3(0.05, 0.72, 0.03), Vector3(-0.06, 0.72, 0.09)]:
		K.bevel("in", "white", dc + d + Vector3(0, 0.009, 0), Vector3(0.018, 0.018, 0.018), 0.003, 0.4)
	K.bevel("in", "cash", dc + Vector3(0.18, 0.735, -0.12), Vector3(0.16, 0.03, 0.08), 0.005, 0.3)
	K.bevel("in", "cash", dc + Vector3(-0.2, 0.73, -0.05), Vector3(0.16, 0.02, 0.08), 0.005, -0.5)
	K.lathe("in", "plastic_r", dc + Vector3(0.0, 0.71, -0.22), Vector3.UP, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.055, 0.1), Vector2(0.05, 0.1), Vector2(0, 0.01)], 8)
	_bottle("in", dc + Vector3(-0.25, 0.71, 0.18), "glass_b")
	for s in [Vector3(-0.75, 0, 0.05), Vector3(0.72, 0, -0.15)]:
		K.bevel("in", "crate_g", dc + s + Vector3(0, 0.22, 0), Vector3(0.5, 0.44, 0.4), 0.02, s.x * 0.4)
	K.solid(dc + Vector3(0, 0.36, 0), Vector3(0.9, 0.72, 0.9))
	K.usable("DiceTable", dc + Vector3(0, 0.8, 0), Vector3(1.1, 1.6, 1.1), 0.0,
		func() -> String: return _p("Roll dice (5 cr)"), func() -> void: _dice()).set_meta("gesture", "interact")
	# Darts on the front wall between the windows; a throw line.
	var board := Vector3(119.25, 1.73, V1 - T - 0.03)
	K.bevel("in", "rust", board + Vector3(0, 0, 0.01), Vector3(0.62, 0.62, 0.03), 0.01)
	K.panel("in", "dart", board - Vector3(0, 0, 0.012), Vector3(0, 0, -1), Vector3(-1, 0, 0), 0.46, 0.46)
	for d in [Vector3(0.03, 0.02, 0), Vector3(-0.08, -0.05, 0), Vector3(0.11, 0.09, 0)]:
		K.rod("in", "metal", board + d - Vector3(0, 0, 0.012), board + d - Vector3(0, 0, 0.12), 0.006)
		K.panel("in", "stripe", board + d - Vector3(0, 0, 0.12), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.04, 0.03, true)
	K.panel("in", "stripe", Vector3(119.25, F0 + 0.005, 37.0), Vector3.UP, Vector3(1, 0, 0), 0.8, 0.05)
	K.usable("Darts", board - Vector3(0, 0, 0.3), Vector3(0.9, 1.0, 0.6), 0.0,
		func() -> String: return _p("Throw darts"), func() -> void: _darts()).set_meta("gesture", "interact")
	# Gun rack on the west wall.
	_gun_rack()
	# Posters and scrawls inside.
	K.panel("in", "poster", Vector3(113.85, 1.7, V1 - T - 0.012), Vector3(0, 0, -1), Vector3(-1, 0, 0), 0.55, 0.82)
	K.panel("in", "poster_b", Vector3(114.5, 1.55, V1 - T - 0.014), Vector3(0, 0, -1), Vector3(-1, 0, 0), 0.5, 0.75)
	K.panel("in", "scrawl_b", Vector3(117.3, 2.5, V0 + T + 0.012), Vector3(0, 0, 1), Vector3(1, 0, 0), 3.4, 1.6)
	K.panel("in", "tag", Vector3(U1 - T - 0.012, 2.4, 33.4), Vector3(-1, 0, 0), Vector3(0, 0, 1), 1.3, 1.3)
	# Contraband crates along the back wall, and under the stair.
	var crates := [[Vector3(115.85, 0, 31.75), Vector3(0.8, 0.6, 0.75), "crate"], [Vector3(116.7, 0, 31.75), Vector3(0.8, 0.6, 0.75), "crate_g"],
		[Vector3(117.6, 0, 31.8), Vector3(0.9, 0.7, 0.8), "crate"], [Vector3(118.55, 0, 31.75), Vector3(0.8, 0.55, 0.75), "crate_g"],
		[Vector3(116.25, 0.6, 31.75), Vector3(0.8, 0.6, 0.75), "crate"], [Vector3(117.3, 0.7, 31.8), Vector3(0.8, 0.55, 0.75), "crate_g"],
		[Vector3(116.4, 1.2, 31.75), Vector3(0.7, 0.45, 0.6), "crate"], [Vector3(119.8, 0, 31.85), Vector3(0.9, 0.7, 0.8), "crate"],
		[Vector3(120.7, 0, 31.85), Vector3(0.7, 0.5, 0.7), "crate_g"], [Vector3(119.8, 0.7, 31.85), Vector3(0.8, 0.55, 0.75), "crate_g"]]
	for c in crates:
		var p: Vector3 = c[0] + Vector3(0, F0 + float(c[1].y) / 2.0, 0)
		K.bevel("in", c[2], p, c[1], 0.025, 0.04 * sin(p.x * 7.0))
	K.solid(Vector3(117.2, 0.9, 31.8), Vector3(3.3, 1.8, 0.9))
	K.solid(Vector3(120.25, 0.7, 31.85), Vector3(1.9, 1.4, 1.0))
	# A tarp thrown over the stack.
	K.quad("in", "blanket", Vector3(115.5, 1.36, 31.4), Vector3(116.9, 1.66, 31.4), Vector3(116.9, 1.62, 32.2), Vector3(115.5, 1.2, 32.3),
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.UP)
	K.quad("in", "blanket", Vector3(115.5, 1.2, 32.3), Vector3(116.9, 1.62, 32.2), Vector3(116.9, 0.9, 32.2), Vector3(115.6, 0.6, 32.25),
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(0, 0, 1))
	K.usable("Crates", Vector3(117.2, 1.0, 32.0), Vector3(3.4, 2.0, 1.2), 0.0,
		func() -> String: return _p("Look in the crates"), func() -> void: _crates())


func _hanging_bulb(g: String, at: Vector3, ceil_y: float) -> void:
	K.rod(g, "black", at + Vector3(0, 0.1, 0), Vector3(at.x, ceil_y, at.z), 0.012)
	K.lathe(g, "black", at + Vector3(0, 0.04, 0), Vector3.UP, [Vector2(0.025, 0), Vector2(0.025, 0.07), Vector2(0, 0.07)], 6)
	K.lathe(g, "bulb", at - Vector3(0, 0.07, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.035, 0.02), Vector2(0.045, 0.07), Vector2(0.025, 0.11), Vector2(0, 0.11)], 8)


func _bottle(g: String, foot: Vector3, key: String, s := 1.0) -> void:
	K.lathe(g, key, foot, Vector3.UP, [Vector2(0, 0), Vector2(0.034 * s, 0), Vector2(0.036 * s, 0.17 * s), Vector2(0.014 * s, 0.23 * s),
		Vector2(0.012 * s, 0.3 * s), Vector2(0, 0.3 * s)], 8)


func _pool_table(c: Vector3) -> void:
	var L := 2.4
	var D := 1.32
	K.bevel("in", "wood", c + Vector3(0, 0.7, 0), Vector3(L, 0.2, D), 0.04)
	K.box("in", "felt", c + Vector3(0, 0.81, 0), Vector3(L - 0.26, 0.02, D - 0.26), 0.0, 1.0, 1.0, ["bottom"])
	for e in [[Vector3(0, 0.84, D / 2.0 - 0.07), Vector3(L - 0.04, 0.08, 0.14)], [Vector3(0, 0.84, -D / 2.0 + 0.07), Vector3(L - 0.04, 0.08, 0.14)],
			[Vector3(L / 2.0 - 0.07, 0.84, 0), Vector3(0.14, 0.08, D - 0.2)], [Vector3(-L / 2.0 + 0.07, 0.84, 0), Vector3(0.14, 0.08, D - 0.2)]]:
		K.bevel("in", "wood", c + e[0], e[1], 0.025)
	for x in [-L / 2.0 + 0.16, 0.0, L / 2.0 - 0.16]:
		for z in [-D / 2.0 + 0.16, D / 2.0 - 0.16]:
			K.lathe("in", "black", c + Vector3(x, 0.79, z), Vector3.UP, [Vector2(0, 0), Vector2(0.055, 0), Vector2(0.055, 0.03), Vector2(0, 0.03)], 8)
	for x in [-L / 2.0 + 0.2, L / 2.0 - 0.2]:
		for z in [-D / 2.0 + 0.2, D / 2.0 - 0.2]:
			K.bevel("in", "wood", c + Vector3(x, 0.31, z), Vector3(0.16, 0.62, 0.16), 0.03)
	var balls := [[Vector3(0.5, 0, 0.1), "white"], [Vector3(-0.42, 0, -0.12), "plastic_r"], [Vector3(-0.5, 0, 0.0), "hazard"],
		[Vector3(-0.47, 0, 0.18), "plastic"], [Vector3(0.1, 0, -0.3), "black"], [Vector3(-0.2, 0, 0.32), "plastic_r"]]
	for b in balls:
		K.lathe("in", b[1], c + b[0] + Vector3(0, 0.82, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.02, 0.006), Vector2(0.028, 0.028),
			Vector2(0.02, 0.05), Vector2(0, 0.056)], 8)
	K.rod("in", "wood", c + Vector3(-0.3, 0.87, 0.5), c + Vector3(0.95, 0.87, -0.05), 0.022)
	K.rod("in", "wood", Vector3(c.x + 1.5, F0 + 0.05, V0 + T + 2.5), Vector3(c.x + 1.42, F0 + 1.45, V0 + T + 2.48), 0.025)
	K.solid(c + Vector3(0, 0.45, 0), Vector3(L, 0.9, D))
	# The tube over it, on two chains.
	var tc := c + Vector3(0, 2.3, 0)
	K.bevel("in", "metal", tc + Vector3(0, 0.05, 0), Vector3(1.5, 0.07, 0.24), 0.02)
	K.box("in", "tube", tc - Vector3(0, 0.0, 0), Vector3(1.35, 0.04, 0.05), 0.0, 0.0, 1.0, [])
	for x in [-0.6, 0.6]:
		K.rod("in", "metal", tc + Vector3(x, 0.08, 0), Vector3(c.x + x, C0, c.z), 0.012)
	_lamp(tc - Vector3(0, 0.1, 0), COLD, 0.9, ["in", "tv"])
	K.usable("PoolTable", c + Vector3(0, 0.9, 0), Vector3(L + 0.1, 1.2, D + 0.1), 0.0,
		func() -> String: return _p("Rack up"), func() -> void: _pool()).set_meta("gesture", "rail_lean")


func _gun_rack() -> void:
	var x := U0 + T
	K.bevel("in", "ply", Vector3(x + 0.02, 1.7, 35.2), Vector3(0.03, 1.5, 2.9), 0.008)
	for y in [1.15, 1.65, 2.15]:
		K.box("in", "metal", Vector3(x + 0.06, y, 35.2), Vector3(0.05, 0.04, 2.8), 0.0, 1.0, 1.0, [])
		for z in [34.2, 35.0, 35.8, 36.4]:
			K.rod("in", "metal", Vector3(x + 0.06, y, z), Vector3(x + 0.16, y + 0.02, z), 0.02)
	# A shelf of ammo boxes, a chain through the trigger guards.
	K.bevel("in", "wood", Vector3(x + 0.15, 0.85, 35.2), Vector3(0.3, 0.04, 2.6), 0.01)
	for k in 6:
		K.bevel("in", "crate_g", Vector3(x + 0.15, 0.93, 34.2 + k * 0.38), Vector3(0.22, 0.13 + 0.02 * (k % 2), 0.3), 0.012)
	K.rod("in", "chrome", Vector3(x + 0.18, 1.32, 34.0), Vector3(x + 0.18, 1.28, 36.5), 0.015)
	var guns := [["brace", 2.15], ["needle", 1.65], ["maul", 1.15]]
	var tri_before: int = K.tris
	if K.defs.has("gunkit"):
		var root: Node3D = K.root
		for g in guns:
			var path := "res://models/weapons/%s.res" % g[0]
			if not ResourceLoader.exists(path):
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = load(path)
			mi.material_override = K.mat("in", "gunkit")
			# Lying along the wall, barrel toward the front, side to the room.
			mi.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(x + 0.18, float(g[1]) + 0.07, 34.6))
			root.add_child(mi)
		for p in [["wren", Vector3(x + 0.2, 1.42, 36.2)], ["tithe", Vector3(x + 0.2, 1.92, 36.25)]]:
			var path2 := "res://models/weapons/%s.res" % p[0]
			if ResourceLoader.exists(path2):
				var mp := MeshInstance3D.new()
				mp.mesh = load(path2)
				mp.material_override = K.mat("in", "gunkit")
				mp.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-70.0)), p[1])
				root.add_child(mp)
	tri_before = tri_before
	K.solid(Vector3(x + 0.15, 1.5, 35.2), Vector3(0.3, 1.6, 2.9))
	K.usable("GunRack", Vector3(x + 0.35, 1.5, 35.2), Vector3(0.5, 1.8, 3.0), 0.0,
		func() -> String: return _p("Look over the rack"), func() -> void:
			Game.message.emit("The crew's guns, chained through the guards. Not for sale here: the ARMS app on your phone sells them."))


# --- the bar -----------------------------------------------------------------------------------------

func _bar() -> void:
	var v := 32.5
	for u in [111.15, 112.6, 114.05]:
		_drum("in", Vector3(u, F0, v), 0.29, 0.88, "rust" if u != 112.6 else "metal")
	K.panel("in", "corr", Vector3(112.6, F0 + 0.45, v + 0.33), Vector3(0, 0, 1), Vector3(1, 0, 0), 3.5, 0.86, false, Rect2(0, 0, 1.3, 0.35))
	# Two bonnets end to end: a crowned panel with a raised bulge and a stripe.
	for b in [[111.75, "bonnet", 0.03], [113.45, "primer", -0.04]]:
		var bc := Vector3(b[0], F0 + 0.95, v)
		K.bevel("in", b[1], bc, Vector3(1.66, 0.06, 1.08), 0.025, b[2])
		K.bevel("in", b[1], bc + Vector3(0, 0.035, 0), Vector3(1.2, 0.03, 0.42), 0.012, b[2])
		if b[1] == "bonnet":
			K.box("in", "stripe", bc + Vector3(0, 0.0525, 0), Vector3(1.22, 0.004, 0.12), b[2], 0.0, 1.0, [])
	K.solid(Vector3(112.6, F0 + 0.49, v), Vector3(3.4, 0.98, 1.1))
	# Shelves of bottles on the back wall, the tag in amber neon over them.
	for y in [1.45, 1.9]:
		K.bevel("in", "wood", Vector3(112.6, y, V0 + T + 0.14), Vector3(3.6, 0.04, 0.26), 0.01)
		for u in [111.0, 114.2]:
			K.box("in", "metal", Vector3(u, y - 0.08, V0 + T + 0.12), Vector3(0.03, 0.12, 0.22), 0.0, 1.0, 1.0, [])
	var keys := ["glass_g", "glass_b", "glass_c", "glass_b", "glass_g", "glass_c", "glass_b"]
	for k in 14:
		var y := 1.47 if k < 7 else 1.92
		var u := 111.05 + float(k % 7) * 0.5 + (0.12 if k >= 7 else 0.0)
		_bottle("in", Vector3(u, y, V0 + T + 0.14), keys[(k * 3) % keys.size()], 0.9 + 0.2 * float((k * 7) % 3) / 2.0)
	var nc := Vector3(112.6, 2.6, V0 + T + 0.05)
	var hexa: Array = []
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		hexa.append(nc + Vector3(cos(a) * 0.32, sin(a) * 0.28, 0))
	for k in 6:
		if k != 4:
			K.rod("in", "neon", hexa[k], hexa[(k + 1) % 6], 0.022)
	K.rod("in", "neon", nc + Vector3(0, 0.3, 0), nc - Vector3(0, 0.32, 0), 0.022)
	K.rod("in", "neon", nc + Vector3(-0.12, 0.12, 0), nc + Vector3(-0.1, -0.16, 0), 0.02)
	K.rod("in", "neon", nc + Vector3(0.12, 0.12, 0), nc + Vector3(0.1, -0.16, 0), 0.02)
	K.bevel("in", "black", nc - Vector3(0, 0, 0.02), Vector3(0.8, 0.72, 0.02), 0.01)
	_lamp(nc + Vector3(0, 0, 0.5), AMBER, 0.55, ["in", "tv"])
	# Beer fridge at the end of the bar, stools in front.
	K.bevel("in", "white", Vector3(114.85, F0 + 0.43, 31.75), Vector3(0.6, 0.86, 0.62), 0.04)
	K.box("in", "chrome", Vector3(114.62, F0 + 0.6, 32.07), Vector3(0.03, 0.3, 0.03), 0.0, 0.0, 1.0, [])
	K.solid(Vector3(114.85, F0 + 0.43, 31.75), Vector3(0.6, 0.86, 0.62))
	for u in [111.4, 112.6, 113.8]:
		var f := Vector3(u, F0, 33.4)
		K.lathe("in", "metal", f, Vector3.UP, [Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.02), Vector2(0.03, 0.05), Vector2(0.03, 0.68), Vector2(0, 0.68)], 10)
		K.lathe("in", "leather", f + Vector3(0, 0.68, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.18, 0.04), Vector2(0.16, 0.08), Vector2(0, 0.08)], 10)
		K.lathe("in", "metal", f + Vector3(0, 0.26, 0), Vector3.UP, [Vector2(0.13, 0), Vector2(0.14, 0.02), Vector2(0.13, 0.04)], 10)
	var bar_body: StaticBody3D = K.usable("Bar", Vector3(112.6, 1.2, v), Vector3(3.4, 1.2, 1.2), 0.0,
		func() -> String: return _p("Take a beer from the fridge (4 cr)"), func() -> void: _beer())
	bar_body.set_meta("gesture", "fridge")
	bar_body.set_meta("gesture_time", 3.5)


# --- the lounge ---------------------------------------------------------------------------------------

func _lounge() -> void:
	_sofa(Vector3(121.35, F0, 36.0), Vector2(1, 0), 2.2, "leather")
	_sofa(Vector3(123.1, F0, 38.75), Vector2(0, -1), 2.0, "cloth")
	var tc := Vector3(123.0, F0, 36.2)
	K.lathe("in", "ply", tc, Vector3.UP, [Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.05), Vector2(0.16, 0.05), Vector2(0.16, 0.42),
		Vector2(0.48, 0.42), Vector2(0.48, 0.48), Vector2(0, 0.48)], 14)
	_bottle("in", tc + Vector3(0.1, 0.48, 0.05), "glass_g")
	_bottle("in", tc + Vector3(-0.12, 0.48, -0.1), "glass_b")
	K.bevel("in", "metal", tc + Vector3(0.0, 0.5, 0.25), Vector3(0.16, 0.03, 0.16), 0.01)
	K.solid(tc + Vector3(0, 0.24, 0), Vector3(0.9, 0.48, 0.9))
	# The screen on the east wall and a CRT on a crate beside it.
	var sc := Vector3(U1 - T - 0.06, 1.6, 35.8)
	K.bevel("tv", "black", sc, Vector3(0.08, 0.8, 1.36), 0.02)
	K.panel("tv", "tv", sc - Vector3(0.045, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1), 1.26, 0.7)
	K.box("in", "metal", sc + Vector3(0.04, 0, 0), Vector3(0.04, 0.3, 0.3), 0.0, 1.0, 1.0, [])
	K.rod("in", "black", sc + Vector3(-0.02, -0.4, 0.5), Vector3(sc.x - 0.02, F0, 35.9), 0.01)
	var crt := Vector3(U1 - T - 0.35, F0, 37.55)
	K.bevel("in", "crate", crt + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.7), 0.02)
	K.bevel("tv", "plastic", crt + Vector3(0.02, 0.82, 0), Vector3(0.5, 0.44, 0.52), 0.05)
	K.panel("tv", "tv", crt + Vector3(-0.235, 0.84, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1), 0.38, 0.3, false, Rect2(0.5, 0.5, 0.5, 0.5))
	K.solid(crt + Vector3(0, 0.55, 0), Vector3(0.6, 1.1, 0.7))
	_lamp(sc - Vector3(0.7, 0, 0), Color(0.55, 0.65, 0.8), 0.35, ["in", "tv"], func() -> bool: return tv_on)
	K.usable("Screen", sc - Vector3(0.25, 0, 0), Vector3(0.5, 0.9, 1.5), 0.0,
		func() -> String: return _p("Switch the screen off" if tv_on else "Switch the screen on"), func() -> void: _tv())
	# A floor lamp by window B.
	var fl := Vector3(120.75, F0, 38.85)
	K.lathe("in", "black", fl, Vector3.UP, [Vector2(0, 0), Vector2(0.16, 0), Vector2(0.16, 0.03), Vector2(0.02, 0.04), Vector2(0.02, 1.45), Vector2(0, 1.45)], 8)
	K.lathe("in", "cloth", fl + Vector3(0, 1.35, 0), Vector3.UP, [Vector2(0.2, 0), Vector2(0.12, 0.3), Vector2(0.0, 0.3)], 10)
	K.lathe("in", "bulb", fl + Vector3(0, 1.33, 0), Vector3.UP, [Vector2(0.19, 0), Vector2(0.0, 0.0)], 10)
	_lamp(fl + Vector3(0, 1.2, -0.3), WARM, 0.5, ["in", "tv"])


## A sofa from scrap: a base, cushions, back and arms (bevelled), feet; usable to sit. `face` is where it looks.
func _sofa(c: Vector3, face: Vector2, L: float, key: String, g := "in") -> void:
	var yaw := atan2(face.x, face.y)
	var B := Basis(Vector3.UP, yaw)
	var P := func(o: Vector3) -> Vector3: return c + B * o
	K.bevel(g, key, P.call(Vector3(0, 0.24, -0.02)), Vector3(L, 0.3, 0.84), 0.05, yaw)
	var n := 2 if L < 2.1 else 3
	for k in n:
		var x := (float(k) - float(n - 1) / 2.0) * (L - 0.4) / float(n)
		K.bevel(g, key, P.call(Vector3(x, 0.47, 0.06)), Vector3((L - 0.4) / float(n) - 0.02, 0.16, 0.64), 0.06, yaw + 0.02 * (k - 1))
	K.bevel(g, key, P.call(Vector3(0, 0.72, -0.33)), Vector3(L - 0.36, 0.52, 0.2), 0.07, yaw)
	for s in [-1.0, 1.0]:
		K.bevel(g, key, P.call(Vector3(s * (L / 2.0 - 0.1), 0.5, -0.02)), Vector3(0.22, 0.42, 0.84), 0.06, yaw)
		for z in [-0.34, 0.32]:
			K.bevel(g, "black", P.call(Vector3(s * (L / 2.0 - 0.1), 0.045, z)), Vector3(0.08, 0.09, 0.08), 0.01, yaw)
	# A torn seam patched with tape.
	K.panel(g, "paper", P.call(Vector3(-L * 0.18, 0.555, 0.12)), Vector3.UP, B * Vector3(1, 0, 0), 0.22, 0.05)
	K.solid(P.call(Vector3(0, 0.38, -0.02)), Vector3(L, 0.76, 0.84), yaw)
	var seat: Vector3 = P.call(Vector3(0, 0.0, 0.08))
	K.usable("Sofa", P.call(Vector3(0, 0.75, 0.05)), Vector3(L, 0.9, 0.95), yaw,
		func() -> String: return _p("Stand up" if seated else "Sit down"), func() -> void: _sit(seat, face, P.call(Vector3(0, 0, 0.9))))


# --- the stair -----------------------------------------------------------------------------------------

func _stair() -> void:
	var n := 18
	var u_bot := 124.4
	var u_top := 119.2
	var run := (u_bot - u_top) / float(n)
	var rise := (F1 - F0) / float(n)
	var z0 := V0 + T
	var z1 := 32.42
	for i in n:
		var top := F0 + (i + 1) * rise
		var uc := u_bot - (i + 0.5) * run
		K.box("in", "metal", Vector3(uc, top - 0.02, (z0 + z1) / 2.0), Vector3(run + 0.03, 0.04, z1 - z0 - 0.06), 0.0, 1.0, 1.0, [])
		K.box("in", "black", Vector3(uc + run / 2.0 - 0.01, top - 0.06, (z0 + z1) / 2.0), Vector3(0.02, 0.06, z1 - z0 - 0.06), 0.0, 1.0, 1.0, [])
	# Stringers, the handrail on the open side.
	for z in [z0 + 0.02, z1 - 0.02]:
		K.rod("in", "metal", Vector3(u_bot + 0.05, F0 - 0.05, z), Vector3(u_top, F1 - 0.18, z), 0.06)
	for k in 6:
		var t := float(k) / 5.0
		var p := Vector3(lerpf(u_bot - 0.1, u_top + 0.15, t), lerpf(F0, F1, t), z1)
		K.rod("in", "metal", p + Vector3(0, rise, 0), p + Vector3(0, 1.0, 0), 0.025)
	K.rod("in", "metal", Vector3(u_bot - 0.1, F0 + 1.0 + rise, z1), Vector3(u_top + 0.15, F1 + 1.0, z1), 0.04)
	# The ramp the body walks on.
	var a := atan2(F1 - F0, u_bot - u_top)
	var L := Vector2(u_bot - u_top, F1 - F0).length()
	var axes := Basis(Vector3(0, 0, 1), -a)
	var mid := Vector3((u_bot + u_top) / 2.0, (F0 + F1) / 2.0, (z0 + z1) / 2.0) - axes.y * 0.06
	K.solid_b(mid, axes, Vector3(L, 0.1, z1 - z0))
	K.solid(Vector3(u_top + 1.6, 0.9, z1 - 0.03), Vector3(3.0, 1.8, 0.05))
	# Upstairs: a rail round the opening.
	for k in 6:
		var u := 119.5 + k * 1.03
		K.rod("in", "metal", Vector3(u, F1, 32.5), Vector3(u, F1 + 1.0, 32.5), 0.03)
	K.rod("in", "metal", Vector3(119.45, F1 + 1.0, 32.5), Vector3(U1 - T, F1 + 1.0, 32.5), 0.045)
	K.rod("in", "metal", Vector3(119.45, F1 + 0.5, 32.5), Vector3(U1 - T, F1 + 0.5, 32.5), 0.03)
	K.solid(Vector3(122.1, F1 + 0.55, 32.5), Vector3(5.2, 1.1, 0.08))
	_hanging_bulb("in", Vector3(122.6, 3.1 + 2.6, 31.9), C1)
	_lamp(Vector3(122.6, 5.6, 31.9), WARM, 0.45, ["in", "tv"])


# --- upstairs: Veya's room -------------------------------------------------------------------------------

func _upstairs() -> void:
	var f := F1
	# The desk against the west wall, under the map.
	var dc := Vector3(U0 + T + 0.42, f, 35.0)
	K.bevel("in", "wood", dc + Vector3(0, 0.75, 0), Vector3(0.8, 0.05, 1.7), 0.015)
	K.bevel("in", "metal", dc + Vector3(0, 0.37, 0.55), Vector3(0.7, 0.72, 0.45), 0.02)
	for z in [-0.78]:
		for x in [-0.33, 0.33]:
			K.box("in", "metal", dc + Vector3(x, 0.37, z), Vector3(0.04, 0.74, 0.04), 0.0, 1.0, 1.0, [])
	for k in 3:
		K.box("in", "chrome", dc + Vector3(0.355, 0.15 + k * 0.22, 0.55), Vector3(0.01, 0.02, 0.12), 0.0, 0.0, 1.0, [])
	K.solid(dc + Vector3(0, 0.39, 0), Vector3(0.8, 0.78, 1.7))
	# On it: papers, a radio, a mug, an ashtray, a pistol, a cash box, the lamp.
	for p in [[Vector3(0.05, 0.776, -0.2), 0.3], [Vector3(-0.08, 0.778, 0.1), -0.2], [Vector3(0.12, 0.78, 0.25), 0.6]]:
		K.box("in", "paper", dc + p[0], Vector3(0.21, 0.004, 0.3), p[1], 0.0, 1.0, [])
	K.bevel("in", "plastic", dc + Vector3(-0.15, 0.85, 0.55), Vector3(0.18, 0.14, 0.32), 0.02)
	K.panel("in", "metal", dc + Vector3(-0.059, 0.86, 0.55), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.24, 0.08)
	K.lathe("in", "white", dc + Vector3(0.2, 0.775, -0.45), Vector3.UP, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.045, 0.1), Vector2(0.04, 0.1), Vector2(0, 0.01)], 8)
	K.lathe("in", "metal", dc + Vector3(0.1, 0.775, -0.65), Vector3.UP, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.075, 0.025), Vector2(0.05, 0.02), Vector2(0, 0.01)], 8)
	K.bevel("in", "gun_metal", dc + Vector3(0.05, 0.82, -0.1), Vector3(0.3, 0.08, 0.2), 0.015, 0.2)
	if K.defs.has("gunkit") and ResourceLoader.exists("res://models/weapons/wren.res"):
		var mp := MeshInstance3D.new()
		mp.mesh = load("res://models/weapons/wren.res")
		mp.material_override = K.mat("in", "gunkit")
		mp.transform = Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3(0, 0, 1), PI / 2.0), dc + Vector3(0.18, 0.79, 0.15))
		K.root.add_child(mp)
	var lamp := dc + Vector3(-0.22, 0.775, -0.6)
	K.lathe("in", "black", lamp, Vector3.UP, [Vector2(0, 0), Vector2(0.09, 0), Vector2(0.09, 0.03), Vector2(0, 0.03)], 10)
	K.rod("in", "black", lamp + Vector3(0, 0.03, 0), lamp + Vector3(0.05, 0.38, 0.0), 0.018)
	K.rod("in", "black", lamp + Vector3(0.05, 0.38, 0), lamp + Vector3(0.25, 0.42, 0.05), 0.016)
	var shade := lamp + Vector3(0.26, 0.42, 0.05)
	K.lathe("in", "metal", shade, Vector3.DOWN, [Vector2(0.03, 0), Vector2(0.1, 0.12), Vector2(0.09, 0.12)], 10)
	K.lathe("in", "lampbulb", shade - Vector3(0, 0.1, 0), Vector3.UP, [Vector2(0.085, 0), Vector2(0, 0)], 10)
	var lamp_at := shade - Vector3(0, 0.2, 0)
	_lamp(lamp_at, WARM, 1.1, ["in", "tv"], func() -> bool: return lamp_on)
	K.usable("DeskLamp", shade, Vector3(0.4, 0.6, 0.4), 0.0,
		func() -> String: return _p("Switch the lamp off" if lamp_on else "Switch the lamp on"), func() -> void: _lamp_switch(lamp_at))
	# The map, pinned on a board over the desk.
	var mc := Vector3(U0 + T + 0.03, f + 1.85, 35.0)
	K.bevel("in", "ply", mc, Vector3(0.03, 1.4, 1.6), 0.008)
	K.panel("in", "map", mc + Vector3(0.018, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), 1.25, 1.25)
	K.panel("in", "paper", mc + Vector3(0.02, 0.45, 0.68), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.2, 0.28)
	K.panel("in", "paper", mc + Vector3(0.02, -0.5, -0.7), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.15, 0.2)
	K.usable("VeyaMap", mc + Vector3(0.3, 0, 0), Vector3(0.6, 1.4, 1.6), 0.0,
		func() -> String: return _p("Read Veya's map"), func() -> void: _read_map())
	# The chair at the desk.
	var ch := Vector3(U0 + T + 1.15, f, 35.05)
	K.lathe("in", "black", ch, Vector3.UP, [Vector2(0, 0), Vector2(0.3, 0), Vector2(0.3, 0.03), Vector2(0.03, 0.06), Vector2(0.03, 0.44), Vector2(0, 0.44)], 5)
	K.bevel("in", "leather", ch + Vector3(0, 0.48, 0), Vector3(0.48, 0.08, 0.48), 0.03, 0.15)
	K.bevel("in", "leather", ch + Vector3(0.23, 0.82, 0.04), Vector3(0.07, 0.6, 0.44), 0.03, 0.15)
	K.usable("DeskChair", ch + Vector3(0, 0.6, 0), Vector3(0.6, 1.0, 0.6), 0.0,
		func() -> String: return _p("Stand up" if seated else "Sit at the desk"), func() -> void: _sit(ch, Vector2(-1, 0), ch + Vector3(0.7, 0, 0)))
	# The cot along the back wall, a footlocker at its end.
	var cc := Vector3(112.25, f, V0 + T + 0.45)
	for x in [-0.95, 0.95]:
		for z in [-0.36, 0.36]:
			K.box("in", "metal", cc + Vector3(x, 0.2, z), Vector3(0.04, 0.4, 0.04), 0.0, 1.0, 1.0, [])
	for z in [-0.37, 0.37]:
		K.rod("in", "metal", cc + Vector3(-0.97, 0.36, z), cc + Vector3(0.97, 0.36, z), 0.04)
	K.bevel("in", "cloth", cc + Vector3(0, 0.43, 0), Vector3(1.9, 0.13, 0.74), 0.05)
	K.bevel("in", "blanket", cc + Vector3(0.25, 0.505, 0.02), Vector3(1.3, 0.04, 0.8), 0.015, 0.05)
	K.bevel("in", "white", cc + Vector3(-0.72, 0.53, 0), Vector3(0.4, 0.1, 0.55), 0.04, -0.1)
	K.solid(cc + Vector3(0, 0.25, 0), Vector3(2.0, 0.5, 0.8))
	K.usable("Cot", cc + Vector3(0, 0.6, 0), Vector3(2.0, 0.8, 0.9), 0.0,
		func() -> String: return _p("Lie on the cot"), func() -> void: Game.message.emit("Veya's cot. It smells of gun oil and cheap tobacco. Sleep somewhere of your own."))
	var fc := Vector3(113.75, f, V0 + T + 0.45)
	K.bevel("in", "crate_g", fc + Vector3(0, 0.22, 0), Vector3(0.6, 0.44, 0.8), 0.03)
	K.box("in", "chrome", fc + Vector3(0.31, 0.3, 0), Vector3(0.02, 0.08, 0.06), 0.0, 0.0, 1.0, [])
	K.solid(fc + Vector3(0, 0.22, 0), Vector3(0.6, 0.44, 0.8))
	K.usable("Footlocker", fc + Vector3(0, 0.5, 0), Vector3(0.7, 0.8, 0.9), 0.0,
		func() -> String: return _p("Try the footlocker"), func() -> void: Game.message.emit("Padlocked. Veya keeps the key on a chain round his neck."))
	# A chair at the street window, and the window to lean at.
	var wc := Vector3(117.25, f, 38.25)
	K.bevel("in", "cloth", wc + Vector3(0, 0.25, 0), Vector3(0.8, 0.3, 0.75), 0.06)
	K.bevel("in", "cloth", wc + Vector3(0, 0.42, 0.05), Vector3(0.62, 0.12, 0.6), 0.05)
	K.bevel("in", "cloth", wc + Vector3(0, 0.7, -0.3), Vector3(0.78, 0.55, 0.18), 0.06)
	for s in [-1.0, 1.0]:
		K.bevel("in", "cloth", wc + Vector3(s * 0.35, 0.5, 0), Vector3(0.14, 0.32, 0.75), 0.05)
	K.solid(wc + Vector3(0, 0.35, 0), Vector3(0.8, 0.7, 0.75))
	K.usable("WindowChair", wc + Vector3(0, 0.7, 0), Vector3(0.85, 0.9, 0.8), 0.0,
		func() -> String: return _p("Stand up" if seated else "Sit by the window"), func() -> void: _sit(wc + Vector3(0, 0, 0.05), Vector2(0, 1), wc + Vector3(0, 0, -0.8)))
	K.usable("StreetWindow", Vector3(118.4, f + 1.3, V1 - T - 0.1), Vector3(0.8, 1.0, 0.3), 0.0,
		func() -> String: return _p("Look down at the street"), func() -> void: _window()).set_meta("gesture", "rail_lean")
	# A blanket hung half over the window as a curtain.
	K.quad("in", "blanket", Vector3(115.5, 6.0, V1 - T - 0.06), Vector3(116.9, 6.0, V1 - T - 0.06), Vector3(117.0, 4.3, V1 - T - 0.1),
		Vector3(115.5, 4.3, V1 - T - 0.08), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(0, 0, -1))
	K.quad("in", "blanket", Vector3(115.5, 6.0, V1 - T - 0.06), Vector3(116.9, 6.0, V1 - T - 0.06), Vector3(117.0, 4.3, V1 - T - 0.1),
		Vector3(115.5, 4.3, V1 - T - 0.08), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3(0, 0, 1))
	K.rod("in", "metal", Vector3(115.3, 6.02, V1 - T - 0.06), Vector3(119.2, 6.02, V1 - T - 0.06), 0.02)
	# The east end: lockers, a heavy bag on a chain, two crew mattresses on pallets.
	for k in 3:
		var lc := Vector3(U1 - T - 0.26, f, 34.0 + k * 0.52)
		K.bevel("in", "metal" if k != 1 else "gun_metal", lc + Vector3(0, 0.92, 0), Vector3(0.5, 1.84, 0.5), 0.015)
		for y in [1.6, 1.66, 1.72]:
			K.box("in", "black", lc + Vector3(-0.252, y, 0), Vector3(0.005, 0.02, 0.3), 0.0, 0.0, 1.0, [])
		K.box("in", "chrome", lc + Vector3(-0.255, 1.0, 0.17), Vector3(0.01, 0.1, 0.03), 0.0, 0.0, 1.0, [])
	K.solid(Vector3(U1 - T - 0.26, f + 0.92, 34.52), Vector3(0.52, 1.84, 1.56))
	var bag := Vector3(121.7, f, 35.9)
	K.rod("in", "chrome", Vector3(bag.x, C1, bag.z), bag + Vector3(0, 1.85, 0), 0.015)
	K.lathe("in", "leather", bag + Vector3(0, 0.75, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.17, 0.02), Vector2(0.19, 0.12), Vector2(0.19, 0.98),
		Vector2(0.17, 1.08), Vector2(0.04, 1.1), Vector2(0, 1.1)], 12)
	K.solid(bag + Vector3(0, 1.3, 0), Vector3(0.4, 1.1, 0.4))
	K.usable("HeavyBag", bag + Vector3(0, 1.3, 0), Vector3(0.6, 1.2, 0.6), 0.0,
		func() -> String: return _p("Hit the bag"), func() -> void: _bag()).set_meta("gesture", "interact")
	for k in 2:
		var mc2 := Vector3(122.6, f, 37.6 + k * 0.95)
		for s in [-0.4, 0.0, 0.4]:
			K.box("in", "ply", mc2 + Vector3(0, 0.06, s * 0.9), Vector3(1.9, 0.12, 0.08), 0.0, 1.0, 1.0, [])
		K.box("in", "wood", mc2 + Vector3(0, 0.14, 0), Vector3(1.95, 0.03, 0.85), 0.0, 1.0, 1.0, [])
		K.bevel("in", "cloth" if k == 0 else "blanket", mc2 + Vector3(0, 0.23, 0), Vector3(1.85, 0.15, 0.8), 0.05, 0.02 * (k * 2 - 1))
	K.solid(Vector3(122.6, f + 0.15, 38.05), Vector3(2.0, 0.3, 1.9))
	# Bulbs, a poster, scrawls.
	_hanging_bulb("in", Vector3(115.5, 6.05, 35.4), C1)
	_lamp(Vector3(115.5, 5.95, 35.4), WARM, 0.7, ["in", "tv"])
	_hanging_bulb("in", Vector3(121.5, 6.05, 37.2), C1)
	_lamp(Vector3(121.5, 5.95, 37.2), WARM, 0.5, ["in", "tv"])
	K.panel("in", "poster_b", Vector3(U0 + T + 0.012, f + 1.7, 37.6), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.55, 0.82)
	K.panel("in", "scrawl_a", Vector3(118.0, f + 1.9, V0 + T + 0.012), Vector3(0, 0, 1), Vector3(1, 0, 0), 2.4, 1.2)
	K.panel("in", "rug", Vector3(113.0, f + 0.004, 35.2), Vector3.UP, Vector3(1, 0, 0), 2.2, 1.6, false, Rect2(0, 0, 1.5, 1))


func _roof() -> void:
	var tc := Vector3(122.6, ROOF, 33.0)
	for x in [-0.6, 0.6]:
		for z in [-0.6, 0.6]:
			K.rod("out", "metal", tc + Vector3(x, 0, z), tc + Vector3(x, 0.8, z), 0.06)
	K.lathe("out", "rust", tc + Vector3(0, 0.8, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.8, 0), Vector2(0.8, 1.6), Vector2(0.5, 1.75), Vector2(0, 1.78)], 14, 2.0)
	K.rod("out", "metal", Vector3(111.0, ROOF, 32.0), Vector3(111.0, ROOF + 3.6, 32.0), 0.05)
	for k in 4:
		var y := ROOF + 2.4 + k * 0.35
		K.rod("out", "metal", Vector3(110.4, y, 32.0), Vector3(111.6, y, 32.0), 0.025)
	K.lathe("out", "white", Vector3(114.0, ROOF + 0.9, 32.0), Vector3(0.3, 0.6, 0.7), [Vector2(0, 0), Vector2(0.45, 0.12), Vector2(0.5, 0.16), Vector2(0, 0.06)], 12)
	K.rod("out", "metal", Vector3(114.0, ROOF, 32.0), Vector3(114.0, ROOF + 0.9, 32.0), 0.05)
	for c in [Vector3(117.0, ROOF, 37.5), Vector3(118.0, ROOF, 37.8)]:
		K.bevel("out", "plastic", c + Vector3(0, 0.22, 0), Vector3(0.45, 0.44, 0.45), 0.03, c.x)


# --- interactions ---------------------------------------------------------------------------------------

func _p(what: String) -> String:
	return "%s: %s" % [Game.prompt_key("interact"), what]


func _sit(feet: Vector3, face: Vector2, stand: Vector3) -> void:
	var p = w.player
	if p == null:
		return
	if seated:
		_stand()
		return
	p.global_position = W(feet + Vector3(0, 0.15, 0))
	p.velocity = Vector3.ZERO
	p.rotation.y = heading(face)
	if p.get("hero") != null:
		p.hero.rotation.y = 0.0
	p.set("pitch", 0.0)
	p.set_meta("seated", true)
	seated = true
	stand_at = stand


func _stand() -> void:
	seated = false
	var p = w.player
	if p != null:
		p.set_meta("seated", false)
		p.global_position = W(stand_at + Vector3(0, 0.05, 0))


func _dice() -> void:
	if seated:
		_stand()
		return
	if Game.credits < 5:
		Game.message.emit("The crew won't roll with you for nothing.")
		return
	Game.credits -= 5
	var a := fun.randi_range(1, 6) + fun.randi_range(1, 6)
	var b := fun.randi_range(1, 6) + fun.randi_range(1, 6)
	if a > b:
		Game.credits += 10
		Game.message.emit("You roll %d, the house rolls %d. +10 cr" % [a, b])
	elif a == b:
		Game.credits += 5
		Game.message.emit("You roll %d, the house rolls %d. A push." % [a, b])
	else:
		Game.message.emit("You roll %d, the house rolls %d. -5 cr" % [a, b])


func _darts() -> void:
	var s := [fun.randi_range(1, 20) * fun.randi_range(1, 3), fun.randi_range(1, 20) * fun.randi_range(1, 3), fun.randi_range(0, 20)]
	var t: int = s[0] + s[1] + s[2]
	var line := "Three darts: %d, %d, %d. %d." % [s[0], s[1], s[2], t]
	if t >= 100:
		line += " Somebody on the sofa whistles."
	elif t < 25:
		line += " One of them is in the wall."
	Game.message.emit(line)


func _pool() -> void:
	var lines := ["You rack them up. Nobody wants a game with you yet.", "The felt is burnt in two places. The cue has a crack taped over.",
		"A note under the chalk: winner pays the bar."]
	Game.message.emit(lines[fun.randi() % lines.size()])


func _beer() -> void:
	if Game.credits < 4:
		Game.message.emit("Not enough credits.")
		return
	Game.credits -= 4
	Game.energy = minf(100.0, Game.energy + 6.0)
	Game.message.emit("Warm beer from a cold fridge. -4 cr")


func _crates() -> void:
	var lines := ["Cartons of smokes with no tax strips.", "Battery cells wrapped in foam, the corp stamps ground off.",
		"Car parts. Too many of the same model to be honest.", "Medical gel packs, two days past their date.",
		"Empty. Someone took the lot."]
	Game.message.emit(lines[crate_line % lines.size()])
	crate_line += 1


func _tv() -> void:
	tv_on = not tv_on
	var m: ShaderMaterial = K.mat("tv", "tv")
	m.set_shader_parameter("tint", Color.WHITE if tv_on else Color(0.05, 0.05, 0.05))
	_relight(Vector3(U1 - T - 0.06, 1.6, 35.8) - Vector3(0.7, 0, 0), Color(0.55, 0.65, 0.8), 0.35, tv_on)
	if tv_on:
		var feeds := ["Four feeds: a street camera on the market gate, a race on the Loop, the Midline news, static.",
			"The news: a raid on a Knot Sump workshop. The Loop feed shows a car going sideways at the hairpin."]
		Game.message.emit(feeds[fun.randi() % feeds.size()])


func _lamp_switch(at: Vector3) -> void:
	lamp_on = not lamp_on
	K.mat("in", "lampbulb").set_shader_parameter("tint", Color.WHITE if lamp_on else Color(0.08, 0.07, 0.06))
	_relight(at, WARM, 1.1, lamp_on)


func _read_map() -> void:
	Game.message.emit("The Sump in grease pencil. A red ring round the four blocks east of the night market: Clinker ground. " +
		"Crosses on the Knot side and the west shore, an arrow north to the garage on the outer streets, and the market " +
		"gate underlined twice: collection night.")


func _window() -> void:
	var lines := ["From here you can see both ends of the street and the market's lanterns. Whoever stands here sees everyone coming.",
		"A Sump lamp hums under the deck. The lookout below is smoking on his crate."]
	Game.message.emit(lines[fun.randi() % lines.size()])


func _bag() -> void:
	Game.energy = maxf(0.0, Game.energy - 2.0)
	Game.message.emit("You put a few into the bag. It hardly moves.")


# --- spots ------------------------------------------------------------------------------------------------

func _spots() -> void:
	spots["clinker_tenement"] = spot4(Vector3(115.2, F0, 34.2), Vector2(1, 0.4))      # Veya, late: by the pool table
	spots["clinker_bar"] = spot4(Vector3(112.6, F0, 33.85), Vector2(0, -1))            # standing at the bar
	spots["clinker_sofa"] = spot4(Vector3(121.45, F0, 36.0), Vector2(1, 0))            # on the leather sofa (sit)
	spots["clinker_pool"] = spot4(Vector3(118.6, F0, 36.7), Vector2(-1, -0.3))         # with a cue at the table
	spots["clinker_lookout"] = spot4(Vector3(113.55, 0.12, 40.95), Vector2(0, 1))      # on the crate outside the door
	spots["veya_desk"] = spot4(Vector3(U0 + T + 1.15, F1, 35.05), Vector2(-1, 0))       # Veya at his desk (sit)
	spots["veya_cot"] = spot4(Vector3(112.4, F1 + 0.5, V0 + T + 0.45), Vector2(1, 0))   # asleep on the cot (lie)
	spots["veya_window"] = spot4(Vector3(118.3, F1, 38.6), Vector2(0, 1))              # at the street window
	garage.spots(spots)
	# The crew, for kiln_crowd.gd: a lookout smoking at the door, one at the bar, one on the sofa, one at the pool table.
	var crew := [[Vector3(115.3, 0.12, 40.9), Vector2(0, 1), "smoke", -1.0], [Vector3(113.6, F0, 33.75), Vector2(0, -1), "rail_lean", -1.0],
		[Vector3(123.1, F0, 38.65), Vector2(0, -1), "sit_idle", F0 + 0.55], [Vector3(118.9, F0, 35.0), Vector2(-1, 0.2), "idle_look", -1.0]]
	for c in crew:
		var e := {"pos": W(c[0]), "face": frame.basis * Vector3(c[1].x, 0, c[1].y).normalized(), "clip": c[2]}
		if float(c[3]) > 0.0:
			e["seat"] = W(Vector3(c[0].x, c[3], c[0].z)).y
		crowd.append(e)
