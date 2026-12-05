extends RefCounted
## The player's home: a penthouse on top of Harbour Tower, on the east coast.
## A 10 x 12 m open room with a glass wall onto a balcony, and a landing pad
## that sticks out over the sea where the hover car lives. island.gd builds the
## tower under it and the cladding around it; this builds everything you can
## walk on or use up there, plus the lobby door at street level.
##
## Positions are relative to world.APT (the middle of the room's floor):
## the room spans x -6..4 and z -6..6, the balcony x 4..9, the pad x 9..16.
## +x is east, out to sea.

const Doors := preload("res://scripts/doors.gd")
const Tex := preload("res://scripts/textures.gd")
const Build := preload("res://scripts/housing/build.gd")
const Shapes := preload("res://scripts/housing/shapes.gd")
const Fitout := preload("res://scripts/housing/fitout.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")
const Shade := preload("res://scripts/housing/shade.gd")

const CEILING := 3.4
## Corner glass (5 Dec 2026; the user: the penthouse is his favourite because its glass uses the city, wants it as
## panoramic as it can be): the north and south walls are glass from these x to the glass wall at x = 4.
## [from x, sill height]. North sits over the desk; south runs to the floor.
const N_WIN := [0.0, 0.95]
const S_WIN := [1.0, 0.0]
const HEAD := 3.1              # top of the side glass (the cornice and coffers sit above it)

var w
var o := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var m := {}
var ghost := false     # while set, `_b` keeps a box's collision and use but hides its mesh (`_dress` draws it shaped)
var pm := {}           # shaped pieces' materials by key (`_pmat`)


func build(world) -> void:
	w = world
	o = w.APT
	rng.seed = 5150
	_materials()
	_shell()
	_balcony()
	_bedroom()
	_desk()
	_lounge()
	_kitchen()
	_doors()
	_lobby()
	_dress()


func _noise(c: Color, amount := 0.03) -> ShaderMaterial:
	return w.mat(Tex.noise(rng, c, amount))


func _glow(c: Color) -> ShaderMaterial:
	return w.mat(Tex.noise(rng, c, 0.0), Vector2.ONE, Color.WHITE, 1.0)


func _materials() -> void:
	# The shell is the housing's 512 px plaster and boards laid in the world (a pattern keeps its size on any wall).
	# The old 64 px painters still run: their random numbers are shared with what is built after them.
	Tex.plaster(rng, Color(0.20, 0.22, 0.27))
	Tex.planks(rng, Color(0.24, 0.18, 0.14))
	m["wall"] = _laid("plaster", Color(0.44, 0.45, 0.5))
	m["ceil"] = _laid("plaster", Color(0.5, 0.5, 0.53))
	m["floor"] = _laid("wood_floor", Color(0.62, 0.55, 0.52))
	m["deck"] = w.mat(Tex.paving(rng), w.face_uv(4, 6))
	m["dark"] = _noise(Color(0.10, 0.10, 0.13))
	m["steel"] = _noise(Color(0.34, 0.36, 0.40), 0.04)
	m["stone"] = _noise(Color(0.62, 0.60, 0.58), 0.05)
	m["wood"] = w.mat(Tex.planks(rng, Color(0.30, 0.22, 0.16)), w.face_uv(1, 1))
	m["sofa"] = w.mat(Tex.fabric(rng, Color(0.10, 0.26, 0.30)), w.face_uv(1, 1))
	m["sheet"] = w.mat(Tex.fabric(rng, Color(0.78, 0.78, 0.74)), w.face_uv(1, 1))
	m["duvet"] = w.mat(Tex.fabric(rng, Color(0.22, 0.12, 0.34)), w.face_uv(1, 1))
	m["rug"] = w.mat(Tex.fabric(rng, Color(0.40, 0.12, 0.20)), w.face_uv(3, 3))
	m["plant"] = _noise(Color(0.10, 0.36, 0.16), 0.10)
	m["cabinet"] = w.mat(Tex.panel(rng, Color(0.16, 0.17, 0.21), Color(0.3, 0.32, 0.38)), w.face_uv(3, 1))
	m["warm"] = _glow(Color(1.0, 0.82, 0.58))
	m["pink"] = _glow(w.NEON[0])
	m["cyan"] = _glow(w.NEON[1])
	m["amber"] = _glow(w.NEON[2])


## A material laid in the world from the housing's interior textures (build.gd's shell rule).
func _laid(key: String, tint: Color) -> ShaderMaterial:
	Build._ensure_tex()
	var mt: ShaderMaterial = w.mat(Build._tex[key], Vector2.ONE, tint)
	mt.set_shader_parameter("world_uv", 1.0 / ITex.metres(key))
	mt.set_shader_parameter("uv_origin", o)
	return mt


## Shorthand for a box at a position relative to the room.
func _b(at: Vector3, size: Vector3, material: ShaderMaterial, collide := false, cell := 1.0) -> Node3D:
	var node: Node3D = w.box(o + at, size, material, collide, w, cell)
	if ghost:
		if node is MeshInstance3D:
			node.visible = false
		else:
			for c in node.get_children():
				if c is MeshInstance3D:
					(c as MeshInstance3D).visible = false
	return node


## An invisible wall.
func _block(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = o + at
	body.add_child(cs)
	w.add_child(body)


func _shell() -> void:
	_b(Vector3(-1.0, -0.15, 0.0), Vector3(10.4, 0.3, 12.4), m["floor"], true)
	_b(Vector3(-1.0, CEILING + 0.15, 0.0), Vector3(10.4, 0.3, 12.4), m["ceil"], true)
	_b(Vector3(-6.1, CEILING / 2.0, 0.0), Vector3(0.2, CEILING, 12.4), m["wall"], true)
	_side_wall(-6.1, N_WIN)
	_side_wall(6.1, S_WIN)

	# The glass wall: slim posts, a head beam, and nothing else to block the view.
	# The middle two metres are the open doorway to the balcony.
	for z in [-6.0, -4.0, -2.0, -1.0, 1.0, 2.0, 4.0, 6.0]:
		_b(Vector3(4.0, CEILING / 2.0, z), Vector3(0.08, CEILING, 0.08), m["dark"])
	_b(Vector3(4.0, CEILING - 0.12, 0.0), Vector3(0.12, 0.24, 12.0), m["dark"])
	_b(Vector3(4.0, 0.04, -3.5), Vector3(0.1, 0.08, 5.0), m["dark"])
	_b(Vector3(4.0, 0.04, 3.5), Vector3(0.1, 0.08, 5.0), m["dark"])
	_block(Vector3(4.0, CEILING / 2.0, -3.5), Vector3(0.1, CEILING, 5.0))
	_block(Vector3(4.0, CEILING / 2.0, 3.5), Vector3(0.1, CEILING, 5.0))

	# Two recessed light strips in the ceiling.
	var warm := Color(1.0, 0.82, 0.58)
	for x in [-3.4, 1.2]:
		_b(Vector3(x, CEILING - 0.02, 0.0), Vector3(0.14, 0.04, 9.0), m["warm"])
	w.add_light(o + Vector3(-3.4, 2.7, -3.0), warm, 0.6)
	w.add_light(o + Vector3(-3.0, 2.7, 3.2), warm, 0.6)
	w.add_light(o + Vector3(1.4, 2.7, 0.0), warm, 0.6)


## A side wall (north or south) with its corner glass: solid to the window, the head over it and the sill under it,
## a mullion, a transom and a sill cap in the glass wall's dark steel, an invisible pane.
func _side_wall(z: float, win: Array) -> void:
	var x0 := float(win[0])
	var sill := float(win[1])
	var solid := x0 + 6.2
	_b(Vector3(-6.2 + solid * 0.5, CEILING / 2.0, z), Vector3(solid, CEILING, 0.2), m["wall"], true)
	var span := 4.2 - x0
	var cx := x0 + span * 0.5
	_b(Vector3(cx, (CEILING + HEAD) * 0.5, z), Vector3(span, CEILING - HEAD, 0.2), m["wall"], true)
	if sill > 0.0:
		_b(Vector3(cx, sill * 0.5, z), Vector3(span, sill, 0.2), m["wall"], true)
		_b(Vector3(x0 + (4.0 - x0) * 0.5, sill + 0.02, z - signf(z) * 0.06), Vector3(4.0 - x0, 0.04, 0.32), m["dark"])
	else:
		_b(Vector3(x0 + (4.0 - x0) * 0.5, 0.04, z - signf(z) * 0.06), Vector3(4.0 - x0, 0.08, 0.1), m["dark"])
	var zi := z - signf(z) * 0.06
	for x in [x0 + 0.04, x0 + (4.0 - x0) * 0.5]:
		_b(Vector3(x, (sill + HEAD) * 0.5, zi), Vector3(0.08, HEAD - sill, 0.08), m["dark"])
	_b(Vector3(x0 + (4.0 - x0) * 0.5, HEAD - 0.06, zi), Vector3(4.0 - x0, 0.12, 0.1), m["dark"])
	_block(Vector3(cx, (sill + HEAD) * 0.5, zi), Vector3(span, HEAD - sill, 0.1))


func _balcony() -> void:
	_b(Vector3(6.5, -0.15, 0.0), Vector3(5.0, 0.3, 16.0), m["deck"], true)
	# Landing pad for the hover car, out over the water.
	_b(Vector3(12.5, -0.15, 0.0), Vector3(7.0, 0.3, 9.0), m["steel"], true)
	for z in [-4.4, 4.4]:
		_b(Vector3(12.5, 0.03, z), Vector3(6.8, 0.06, 0.1), m["amber"])
	_b(Vector3(15.9, 0.03, 0.0), Vector3(0.1, 0.06, 8.8), m["amber"])
	for k in 8:   # a ring of markers to land inside
		var a := TAU * float(k) / 8.0
		_b(Vector3(12.5 + cos(a) * 2.6, 0.02, sin(a) * 2.6), Vector3(0.5, 0.04, 0.5), m["cyan"])
	w.add_light(o + Vector3(12.5, 1.2, 0.0), w.NEON[1], 0.7)

	# Rails: along both ends of the balcony and either side of the pad's mouth.
	for z in [-7.95, 7.95]:
		_b(Vector3(6.5, 0.55, z), Vector3(5.0, 1.1, 0.08), m["dark"], true)
		_b(Vector3(6.5, 1.12, z), Vector3(5.0, 0.04, 0.1), m["cyan"])
	for z in [-6.25, 6.25]:
		_b(Vector3(8.96, 0.55, z), Vector3(0.08, 1.1, 3.5), m["dark"], true)
		_b(Vector3(8.96, 1.12, z), Vector3(0.1, 0.04, 3.5), m["cyan"])

	# Two loungers and a low table, facing the sea, and planters at the ends.
	ghost = true
	for z in [-5.6, -4.2]:
		_b(Vector3(6.6, 0.2, z), Vector3(1.9, 0.14, 0.7), m["wood"], true)
		_b(Vector3(5.8, 0.42, z), Vector3(0.5, 0.36, 0.7), m["sheet"])
	_b(Vector3(6.4, 0.18, -4.9), Vector3(0.4, 0.36, 0.4), m["dark"])
	for z in [-7.3, 7.3]:
		_b(Vector3(5.2, 0.3, z), Vector3(1.6, 0.6, 0.7), m["stone"], true)
		_b(Vector3(5.2, 0.95, z), Vector3(1.4, 0.8, 0.5), m["plant"])
	_b(Vector3(6.5, 0.5, 5.2), Vector3(0.9, 0.06, 0.9), m["dark"], true)   # bistro table
	_b(Vector3(6.5, 0.25, 5.2), Vector3(0.1, 0.5, 0.1), m["dark"])
	ghost = false


func _bedroom() -> void:
	# North-west corner: a low platform bed under a glowing headboard.
	ghost = true
	var bed: Node3D = _b(Vector3(-4.4, 0.15, -4.5), Vector3(2.6, 0.3, 2.8), m["wood"], true)
	_b(Vector3(-4.4, 0.42, -4.5), Vector3(2.2, 0.24, 2.4), m["sheet"])
	_b(Vector3(-4.4, 0.56, -4.0), Vector3(2.24, 0.08, 1.5), m["duvet"])
	for x in [-4.95, -3.85]:
		_b(Vector3(x, 0.6, -5.4), Vector3(0.8, 0.12, 0.42), m["sheet"])
	_b(Vector3(-4.4, 0.8, -5.92), Vector3(2.8, 1.3, 0.12), m["dark"])
	_b(Vector3(-4.4, 1.5, -5.84), Vector3(2.6, 0.05, 0.04), m["pink"])
	w.add_light(o + Vector3(-4.4, 1.5, -5.0), w.NEON[0], 0.45)
	bed.set_meta("tip", "bed")
	bed.set_meta("prompt", func() -> String:
		return "E: Sleep" if Game.owns_home() else "E: Sleep (rent %d cr)" % Game.RENT)
	bed.set_meta("action", func() -> void: Game.sleep())
	bed.set_meta("gesture", "lie_down")
	bed.set_meta("gesture_first", true)   # lie down, then sleep
	# On the duvet, the last 2 s of the clip (lying back, settled), then the night passes.
	var lie: Vector3 = o + Vector3(-4.4, 0.6, -3.5)
	bed.set_meta("gesture_spot", Vector4(lie.x, lie.y, lie.z, 0.0))
	bed.set_meta("gesture_from", -2.0)
	# Bedside table and lamp, and a wardrobe along the wall.
	_b(Vector3(-2.75, 0.25, -5.6), Vector3(0.5, 0.5, 0.5), m["wood"], true)
	_b(Vector3(-2.75, 0.62, -5.6), Vector3(0.2, 0.24, 0.2), m["warm"])
	_b(Vector3(-1.2, 1.1, -5.68), Vector3(1.8, 2.2, 0.6), m["cabinet"], true)
	ghost = false


func _desk() -> void:
	# North wall, by the window: the cyberdeck, with a wide main screen.
	var use_pc := func() -> void: w.computer_used.emit()
	var pc_prompt := func() -> String: return "E: Use computer"
	var green: Color = w.NEON[4]
	ghost = true
	var desk: Node3D = _b(Vector3(1.6, 0.75, -5.5), Vector3(2.4, 0.06, 0.9), m["wood"], true)
	_b(Vector3(0.45, 0.36, -5.5), Vector3(0.06, 0.72, 0.85), m["dark"])
	_b(Vector3(2.75, 0.36, -5.5), Vector3(0.06, 0.72, 0.85), m["dark"])
	ghost = false
	var screen: ShaderMaterial = w.mat(Tex.screen(rng, green), w.face_uv(1, 1))
	var monitor: Node3D = _b(Vector3(1.6, 1.22, -5.86), Vector3(1.1, 0.56, 0.05), screen, true)
	_b(Vector3(2.55, 1.15, -5.78), Vector3(0.5, 0.4, 0.05), w.mat(Tex.screen(rng, w.NEON[1]), w.face_uv(1, 1)))
	ghost = true
	_b(Vector3(1.6, 0.86, -5.84), Vector3(0.3, 0.16, 0.08), m["dark"])
	_b(Vector3(1.6, 0.795, -5.4), Vector3(0.5, 0.03, 0.18), m["dark"])
	_b(Vector3(0.75, 0.26, -5.6), Vector3(0.24, 0.5, 0.5), w.mat(Tex.panel(rng, Color(0.2, 0.2, 0.24), green), w.face_uv(1, 1)))
	for node in [desk, monitor]:
		node.set_meta("tip", "computer")
		node.set_meta("prompt", pc_prompt)
		node.set_meta("action", use_pc)
	w.add_light(o + Vector3(1.6, 1.2, -5.0), green, 0.35)
	# Chair.
	_b(Vector3(1.6, 0.45, -4.6), Vector3(0.5, 0.06, 0.5), m["dark"], true)
	_b(Vector3(1.6, 0.21, -4.6), Vector3(0.08, 0.42, 0.08), m["dark"])
	_b(Vector3(1.6, 0.78, -4.36), Vector3(0.5, 0.6, 0.05), m["dark"])

	# Courier uplink: take work without leaving home.
	var uplink: Node3D = _b(Vector3(3.3, 0.8, -3.2), Vector3(0.6, 1.6, 0.6),
		w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), w.NEON[2]), w.face_uv(1, 1)), true)
	uplink.set_meta("tip", "terminal")
	uplink.set_meta("prompt", w.job_prompt)
	uplink.set_meta("action", w.take_job.bind(o + Vector3(3.3, 0.0, -3.2)))
	uplink.set_meta("gesture", "interact")
	ghost = false


func _lounge() -> void:
	# A deep sofa facing the glass, a low table, a rug.
	_b(Vector3(1.0, 0.012, 1.0), Vector3(4.2, 0.024, 4.4), m["rug"])
	ghost = true
	_b(Vector3(0.0, 0.21, 1.0), Vector3(1.1, 0.42, 3.4), m["sofa"], true)
	_b(Vector3(-0.5, 0.62, 1.0), Vector3(0.28, 0.6, 3.4), m["sofa"])
	for z in [-0.82, 2.82]:
		_b(Vector3(0.0, 0.5, z), Vector3(1.1, 0.34, 0.24), m["sofa"])
	_b(Vector3(0.05, 0.5, 0.2), Vector3(0.5, 0.2, 0.5), m["duvet"])
	_b(Vector3(0.05, 0.5, 2.0), Vector3(0.5, 0.2, 0.5), m["rug"])
	_b(Vector3(1.9, 0.17, 1.0), Vector3(0.8, 0.34, 1.6), m["dark"], true)
	_b(Vector3(1.9, 0.36, 0.7), Vector3(0.3, 0.04, 0.22), _noise(Color(0.7, 0.2, 0.3)))   # a book
	# Floor lamp behind the sofa, and a tall plant by the glass.
	_b(Vector3(-0.9, 0.85, 3.3), Vector3(0.06, 1.7, 0.06), m["dark"])
	_b(Vector3(-0.9, 1.75, 3.3), Vector3(0.36, 0.3, 0.36), m["warm"])
	w.add_light(o + Vector3(-0.6, 1.6, 3.0), Color(1.0, 0.82, 0.58), 0.5)
	_b(Vector3(3.4, 0.22, 5.3), Vector3(0.5, 0.44, 0.5), m["stone"], true)
	_b(Vector3(3.4, 1.0, 5.3), Vector3(0.8, 1.2, 0.8), m["plant"])
	ghost = false
	# Neon piece on the west wall.
	var art: ShaderMaterial = w.mat(w.sign_tex[1], w.face_uv(2, 1), w.NEON[1], 1.0)
	_b(Vector3(-5.97, 1.9, -1.9), Vector3(0.04, 1.4, 2.8), art)
	w.add_light(o + Vector3(-5.2, 1.9, -1.9), w.NEON[1], 0.4)


func _kitchen() -> void:
	# South wall: a run of counters with a lit splashback, a fridge, and a bar.
	ghost = true
	_b(Vector3(-1.6, 0.45, 5.62), Vector3(4.6, 0.9, 0.7), m["cabinet"], true)
	_b(Vector3(-1.6, 0.925, 5.6), Vector3(4.7, 0.05, 0.78), m["stone"])
	_b(Vector3(-1.6, 2.35, 5.78), Vector3(4.6, 0.7, 0.4), m["cabinet"])
	_b(Vector3(-1.6, 1.96, 5.7), Vector3(4.4, 0.03, 0.05), m["warm"])
	w.add_light(o + Vector3(-1.6, 1.7, 5.2), Color(1.0, 0.82, 0.58), 0.45)
	_b(Vector3(-0.4, 0.99, 5.6), Vector3(0.5, 0.08, 0.4), m["steel"])           # hob
	_b(Vector3(-2.6, 1.08, 5.7), Vector3(0.24, 0.26, 0.2), m["dark"])           # coffee machine
	var fridge: Node3D = _b(Vector3(-5.0, 1.0, 5.58), Vector3(0.95, 2.0, 0.78),
		w.mat(Tex.panel(rng, Color(0.4, 0.42, 0.46), Color(0.2, 0.9, 1.0)), w.face_uv(1, 1)), true)
	ghost = true
	fridge.set_meta("tip", "food")
	fridge.set_meta("prompt", func() -> String: return "E: Eat from the fridge (%d cr)" % Game.HOME_FOOD_COST)
	fridge.set_meta("action", func() -> void: Game.eat_at_home())
	fridge.set_meta("gesture", "fridge")
	fridge.set_meta("gesture_time", 3.5)   # the first swig of the drinking clip
	# Breakfast bar with three stools.
	_b(Vector3(-1.8, 0.5, 3.6), Vector3(2.6, 1.0, 0.7), m["cabinet"], true)
	_b(Vector3(-1.8, 1.02, 3.6), Vector3(2.8, 0.05, 0.9), m["stone"])
	for x in [-2.7, -1.8, -0.9]:
		_b(Vector3(x, 0.66, 2.85), Vector3(0.36, 0.06, 0.36), m["dark"], true)
		_b(Vector3(x, 0.33, 2.85), Vector3(0.07, 0.66, 0.07), m["steel"])
	ghost = false


func _doors() -> void:
	# West wall: the lift down to the street, and the tube back to Tallow Ward.
	# The leaves are doors.gd's lift doors. The old panel textures are still painted and thrown away: the
	# random numbers they draw are shared with what is built after them.
	Tex.panel(rng, Color(0.3, 0.3, 0.34), w.NEON[2])
	var metal: ShaderMaterial = w.mat(Doors.steel(), w.face_uv(1, 2))
	var frame_box := func(at: Vector3, dims: Vector3, m) -> void: w.box(at, dims, m, false, w, 1.0)
	var lift: Node3D = _b(Vector3(-5.96, 1.1, 0.7), Vector3(0.08, 2.2, 1.1),
		w.mat(Doors.leaf("lift", w.NEON[2]), w.face_uv(1, 1)), true)
	Doors.frame(frame_box, metal, w.mat(Doors.white(), w.face_uv(1, 1), w.NEON[2], 1.0), o + Vector3(-5.96, 0.0, 0.7), true, 1.1, 2.2, 0.16, 0.08, 0.12)
	lift.set_meta("tip", "transit")
	lift.set_meta("prompt", func() -> String: return "E: Lift to the street (Harbour Tower)")
	lift.set_meta("action", func() -> void: w.teleport(w.lobby_pos, 0.0))
	Tex.panel(rng, Color(0.3, 0.3, 0.34), w.NEON[1])
	var tube: Node3D = _b(Vector3(-5.96, 1.1, 2.2), Vector3(0.08, 2.2, 1.1),
		w.mat(Doors.leaf("lift", w.NEON[1]), w.face_uv(1, 1)), true)
	Doors.frame(frame_box, metal, w.mat(Doors.white(), w.face_uv(1, 1), w.NEON[1], 1.0), o + Vector3(-5.96, 0.0, 2.2), true, 1.1, 2.2, 0.16, 0.08, 0.12)
	tube.set_meta("tip", "transit")
	tube.set_meta("prompt", func() -> String: return "E: Tube to Tallow Ward")
	tube.set_meta("action", func() -> void:
		w.teleport(Vector3(w.street_door_pos.x - 1.6, 0.1, w.street_door_pos.z), PI / 2.0))


## The tower's street door, on its south face.
func _lobby() -> void:
	var c := Vector3(o.x + 1.0, 0.0, o.z)   # the tower's centre line at street level
	Tex.panel(rng, Color(0.22, 0.22, 0.27), w.NEON[2])   # drawn and dropped: keeps the shared random numbers in step
	var door: Node3D = w.box(c + Vector3(0.0, 1.2, 8.2), Vector3(2.0, 2.4, 0.2),
		w.mat(Doors.leaf("lift", w.NEON[2]), w.face_uv(1, 1)), true)
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: w.box(at, dims, m, false), w.mat(Doors.steel(), w.face_uv(1, 2)),
		w.mat(Doors.white(), w.face_uv(1, 1), w.NEON[2], 1.0), c + Vector3(0.0, 0.0, 8.2), false, 2.0, 2.4, 0.44, 0.3, 0.3)
	door.set_meta("tip", "transit")
	door.set_meta("prompt", func() -> String:
		if not Game.has_penthouse():
			return "E: Lease the penthouse upstairs (%d cr deposit)" % Game.LEASE_DEPOSIT
		return "E: Lift to your penthouse")
	door.set_meta("action", func() -> void:
		if Game.sign_lease():
			w.teleport(w.home_arrival, -PI / 2.0))
	w.lobby_pos = c + Vector3(0.0, 0.1, 10.6)


# --- the shaped penthouse (interiors branch) ------------------------------------------
# The boxes above keep their collision and their use (bed, computer, uplink, fridge); their meshes are hidden and
# what shows is drawn here with the housing kit (shapes.gd, fitout.gd's kitchen, build.gd's bed): art-deco futurism
# for the harbour penthouse. No random numbers, no new lights: the fittings hang where the ward lights already are.

func _pmat(key: String) -> ShaderMaterial:
	if pm.has(key):
		return pm[key]
	Build._ensure_tex()
	var tex: Texture2D = Build._tex.get(key, Build._tex["dark"])
	var mt: ShaderMaterial
	if key.begins_with("glow"):
		mt = w.mat(Build._tex["glow"], Vector2(3, 2), Build._glow_tint(key), 1.0)
	elif key == "paper":
		mt = w.mat(tex, Vector2(3, 2), Color(1.0, 0.85, 0.62), 0.45)
	elif key == "screen" or key == "screen_amber":
		mt = w.mat(tex, Vector2(3, 2), Color.WHITE, 1.0)
	else:
		mt = w.mat(tex, Vector2(3, 2))
	pm[key] = mt
	return mt


func _dress() -> void:
	var root := Node3D.new()
	root.name = "penthouse_dress"
	root.position = o
	w.add_child(root)
	var s := Shapes.new()
	var room := {"x": -1.0, "z": 0.0, "w": 10.14, "d": 12.14, "y": 0.0, "h": CEILING}
	var c := {"home": {"blocked": [], "spec": {"windows": [], "lights": []}, "id": "penthouse"}, "s": s, "style": "deco",
		"id": "penthouse", "rooms": [room], "root": root}
	# kitchen along the south wall (x -3.9 .. 0.7), sink at -2.0, hob at -0.4, wall units over
	Fitout._kitchen(c, {"room": 0, "side": "s", "a": [-2.9, 1.7], "sink": -1.0, "hob": 0.6, "upper": true})
	s.xf = Transform3D.IDENTITY
	# bed, on a stepped plinth, with a sunburst over it
	s.xf = Transform3D(Basis.IDENTITY, Vector3(-4.4, 0, -4.6))
	Build.bed_geometry(s, 2.5, 2.7, "deco", "penthouse")
	s.xf = Transform3D.IDENTITY
	var north := Fitout._frame(c, 0, "n")
	s.xf = north["xf"]
	var bu := Fitout._u(north, -3.4)
	s.cyl("bronze", Vector3(bu, 2.45, 0.0), Vector3(bu, 2.45, 0.03), 0.16, 0.16, 16, 1)
	for k in 13:
		var ang := PI * float(k) / 12.0
		var ln := 0.62 if k % 2 == 0 else 0.44
		s.xf = (north["xf"] as Transform3D) * Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(bu, 2.45, 0.0))
		s.cbox("brass" if k % 2 == 0 else "bronze", Vector3(0.2 + ln * 0.5, 0, 0.012), Vector3(ln, 0.02, 0.02), 0.003)
	s.xf = Transform3D.IDENTITY
	# nightstand and its lamp
	s.cbox("lacquer", Vector3(-2.75, 0.25, -5.6), Vector3(0.5, 0.5, 0.48), 0.012)
	for k in 2:
		s.cbox("brass", Vector3(-2.75, 0.15 + float(k) * 0.2, -5.355), Vector3(0.14, 0.012, 0.012), 0.0)
	s.cyl("bronze", Vector3(-2.75, 0.5, -5.6), Vector3(-2.75, 0.72, -5.6), 0.05, 0.03, 10)
	s.cyl("paper", Vector3(-2.75, 0.7, -5.6), Vector3(-2.75, 0.9, -5.6), 0.14, 0.1, 12)
	# wardrobe: two doors, fluted, a stepped top
	s.cbox("lacquer", Vector3(-1.2, 1.08, -5.7), Vector3(1.8, 2.16, 0.56), 0.012)
	for e: float in [-1.0, 1.0]:
		s.cbox("wood_dark", Vector3(-1.2 + e * 0.45, 1.08, -5.41), Vector3(0.86, 2.0, 0.02), 0.006)
		for f in 5:
			s.cyl("bronze", Vector3(-1.2 + e * 0.45 - 0.24 + float(f) * 0.12, 0.2, -5.4), Vector3(-1.2 + e * 0.45 - 0.24 + float(f) * 0.12, 1.96, -5.4), 0.008, 0.008, 4, 0)
		s.cyl("brass", Vector3(-1.2 + e * 0.05, 0.9, -5.38), Vector3(-1.2 + e * 0.05, 1.3, -5.38), 0.011, 0.011, 6)
	s.cbox("lacquer", Vector3(-1.2, 2.2, -5.72), Vector3(1.7, 0.08, 0.5), 0.01)
	# desk: a slab on two pedestals, a tower, bezels round the two screens, a chair
	s.cbox("wood_dark", Vector3(1.6, 0.75, -5.5), Vector3(2.4, 0.05, 0.86), 0.012)
	s.cbox("brass", Vector3(1.6, 0.722, -5.07), Vector3(2.4, 0.012, 0.01), 0.0)
	for e: float in [-1.0, 1.0]:
		s.cbox("lacquer", Vector3(1.6 + e * 1.05, 0.36, -5.5), Vector3(0.12, 0.72, 0.8), 0.01)
	s.cbox("lacquer", Vector3(0.75, 0.26, -5.6), Vector3(0.24, 0.5, 0.5), 0.012)
	s.cbox("glow_green", Vector3(0.75, 0.42, -5.348), Vector3(0.012, 0.12, 0.004), 0.0)
	s.frame("dark", Vector3(1.6, 1.22, -5.84), 1.16, 0.62, 0.035, 0.07, 0.006)
	s.frame("dark", Vector3(2.55, 1.15, -5.78), 0.56, 0.46, 0.03, 0.07, 0.006)
	s.cbox("dark", Vector3(1.6, 1.22, -5.9), Vector3(1.1, 0.56, 0.04), 0.01)
	s.cyl("steel", Vector3(1.6, 0.78, -5.84), Vector3(1.6, 0.95, -5.86), 0.03, 0.025, 8)
	s.cbox("steel", Vector3(1.6, 0.785, -5.82), Vector3(0.28, 0.012, 0.18), 0.004)
	s.cbox("dark", Vector3(1.6, 0.795, -5.4), Vector3(0.5, 0.025, 0.17), 0.006)
	_chair(s, Vector3(1.6, 0, -4.55))
	# courier uplink: a kiosk with a hooded amber screen
	s.cbox("steel", Vector3(3.3, 0.05, -3.2), Vector3(0.62, 0.1, 0.62), 0.01)
	s.cbox("lacquer", Vector3(3.3, 0.6, -3.2), Vector3(0.46, 1.0, 0.46), 0.02)
	for k in 6:
		s.cbox("dark", Vector3(3.3 - 0.235, 0.3 + float(k) * 0.05, -3.2), Vector3(0.004, 0.012, 0.3), 0.0)
	s.xf = Transform3D(Basis(Vector3(0, 0, 1), 0.45), Vector3(3.3, 1.3, -3.2))
	s.cbox("lacquer", Vector3.ZERO, Vector3(0.1, 0.5, 0.56), 0.012)
	s.cbox("screen_amber", Vector3(-0.052, 0, 0), Vector3(0.006, 0.38, 0.46), 0.0)
	s.xf = Transform3D.IDENTITY
	s.cbox("glow_amber", Vector3(3.3, 1.58, -3.2), Vector3(0.48, 0.02, 0.48), 0.0)
	# sofa facing the glass: base, three seat and back cushions, arms; a marble table on a bronze plinth
	s.cbox("dark", Vector3(0.0, 0.07, 1.0), Vector3(1.04, 0.12, 3.3), 0.01)
	s.cbox("fabric_teal", Vector3(0.0, 0.2, 1.0), Vector3(1.1, 0.2, 3.4), 0.05, true)
	for k in 3:
		var z := 1.0 - 1.04 + float(k) * 1.04
		s.cbox("fabric_teal", Vector3(0.1, 0.38, z), Vector3(0.86, 0.16, 1.0), 0.06, true)
		s.cbox("fabric_teal", Vector3(-0.38, 0.68, z), Vector3(0.26, 0.5, 1.0), 0.08, true)
	for z: float in [-0.82, 2.82]:
		s.cbox("fabric_teal", Vector3(0.0, 0.48, z), Vector3(1.1, 0.36, 0.22), 0.07, true)
	s.cbox("fabric_wine", Vector3(0.05, 0.55, 0.2), Vector3(0.45, 0.3, 0.14), 0.07, true)
	s.cbox("fabric_gold", Vector3(0.05, 0.55, 2.0), Vector3(0.45, 0.3, 0.14), 0.07, true)
	for k in 3:
		s.cbox("bronze", Vector3(1.9, 0.08 + float(k) * 0.08, 1.0), Vector3(0.6 - float(k) * 0.1, 0.08, 1.3 - float(k) * 0.12), 0.008)
	s.cbox("marble", Vector3(1.9, 0.32, 1.0), Vector3(0.8, 0.04, 1.6), 0.01)
	s.cbox("fabric_wine", Vector3(1.9, 0.355, 0.7), Vector3(0.3, 0.03, 0.22), 0.005)
	s.cyl("smoked", Vector3(1.95, 0.34, 1.4), Vector3(1.95, 0.5, 1.4), 0.05, 0.04, 10)
	# rug border
	s.frame_flat("bronze", Vector3(1.0, 0.028, 1.0), 4.2, 4.4, 0.08, 0.008)
	# floor lamp and a palm by the glass
	s.cyl("dark", Vector3(-0.9, 0, 3.3), Vector3(-0.9, 0.03, 3.3), 0.18, 0.16, 14)
	s.cyl("brass", Vector3(-0.9, 0.03, 3.3), Vector3(-0.9, 1.6, 3.3), 0.016, 0.016, 6)
	s.cyl("paper", Vector3(-0.9, 1.6, 3.3), Vector3(-0.9, 1.9, 3.3), 0.22, 0.14, 14)
	s.cyl("marble_dark", Vector3(3.4, 0, 5.3), Vector3(3.4, 0.44, 5.3), 0.2, 0.26, 12)
	s.cyl("brass", Vector3(3.4, 0.42, 5.3), Vector3(3.4, 0.45, 5.3), 0.27, 0.27, 12)
	s.blades("plant", Vector3(3.4, 0.44, 5.3), Vector3(0.45, 0.6, 0.45), 11)
	s.clump("plant_dark", Vector3(3.4, 0.7, 5.3), Vector3(0.22, 0.2, 0.22))
	# breakfast bar: lacquer with bronze reeds, a marble top, three stools
	s.cbox("lacquer", Vector3(-1.8, 0.5, 3.6), Vector3(2.6, 1.0, 0.66), 0.012)
	for k in 16:
		s.cyl("bronze", Vector3(-3.05 + float(k) * 0.165, 0.08, 3.27), Vector3(-3.05 + float(k) * 0.165, 0.94, 3.27), 0.012, 0.012, 6, 0)
	s.cbox("marble", Vector3(-1.8, 1.02, 3.6), Vector3(2.8, 0.05, 0.9), 0.01)
	s.cbox("brass", Vector3(-1.8, 0.995, 3.15), Vector3(2.8, 0.01, 0.012), 0.0)
	for x: float in [-2.7, -1.8, -0.9]:
		s.cyl("fabric_ink", Vector3(x, 0.63, 2.85), Vector3(x, 0.69, 2.85), 0.18, 0.17, 14)
		s.cyl("bronze", Vector3(x, 0.02, 2.85), Vector3(x, 0.63, 2.85), 0.025, 0.025, 8)
		s.cyl("bronze", Vector3(x, 0.0, 2.85), Vector3(x, 0.03, 2.85), 0.2, 0.18, 14)
		s.cyl("brass", Vector3(x, 0.26, 2.85), Vector3(x, 0.28, 2.85), 0.15, 0.15, 12, 0)
	# pendants over the bar (no light of their own: the ceiling strip lights them)
	for x: float in [-2.6, -1.0]:
		s.cyl("rubber", Vector3(x, CEILING, 3.6), Vector3(x, 2.15, 3.6), 0.005, 0.005, 4, 0)
		s.cyl("smoked", Vector3(x, 2.15, 3.6), Vector3(x, 1.95, 3.6), 0.05, 0.16, 14)
		s.cyl("glow_warm", Vector3(x, 1.96, 3.6), Vector3(x, 1.94, 3.6), 0.1, 0.1, 10)
	# fridge: a tall lacquer cabinet with brass pulls
	s.cbox("lacquer", Vector3(-5.0, 1.0, 5.6), Vector3(0.95, 2.0, 0.76), 0.03)
	for e: float in [-1.0, 1.0]:
		s.cbox("lacquer", Vector3(-5.0 + e * 0.235, 1.02, 5.21), Vector3(0.46, 1.92, 0.03), 0.01)
		s.cyl("brass", Vector3(-5.0 + e * 0.04, 0.8, 5.18), Vector3(-5.0 + e * 0.04, 1.4, 5.18), 0.012, 0.012, 6)
	s.cbox("glow_cyan", Vector3(-5.27, 1.6, 5.19), Vector3(0.08, 0.04, 0.006), 0.0)
	# west wall: a bronze frame round the neon piece, dado and pilasters, a cornice all round
	var west := Fitout._frame(c, 0, "w")
	s.xf = west["xf"]
	var au := Fitout._u(west, -1.9)
	s.frame("bronze", Vector3(au, 1.9, 0.03), 2.94, 1.54, 0.06, 0.05, 0.006)
	for side in ["n", "s", "w"]:
		var fr := Fitout._frame(c, 0, side)
		s.xf = fr["xf"]
		var L := float(fr["len"])
		for k in 3:
			s.cbox("plaster_deco", Vector3(0, CEILING - 0.04 - float(k) * 0.05, 0.02 + float(k) * 0.025), Vector3(L, 0.05, 0.04 + float(k) * 0.05), 0.006)
		s.cbox("brass", Vector3(0, CEILING - 0.17, 0.012), Vector3(L, 0.012, 0.024), 0.0)
		for e: float in [-1.0, 1.0]:
			var px := e * (L * 0.5 - 0.17)
			if side != "w" and ((fr["xf"] as Transform3D) * Vector3(px, 0, 0)).x > 2.0:
				continue   # the east end of the north and south walls is corner glass now
			s.cbox("plaster_deco", Vector3(px, CEILING * 0.5, 0.03), Vector3(0.28, CEILING - 0.3, 0.06), 0.008)
			for k in 3:
				s.cbox("bronze", Vector3(px, CEILING - 0.24 - float(k) * 0.05, 0.035 + float(k) * 0.01), Vector3(0.34 - float(k) * 0.03, 0.04, 0.07 + float(k) * 0.02), 0.004)
			s.cbox("bronze", Vector3(px, 0.1, 0.04), Vector3(0.34, 0.2, 0.08), 0.006)
	s.xf = Transform3D.IDENTITY
	# drapes gathered at the glass wall's ends, on a track under the head beam
	s.cbox("dark", Vector3(3.86, CEILING - 0.3, 0.0), Vector3(0.06, 0.05, 11.8), 0.0)
	for zc: float in [-5.6, 5.6]:
		for k in 4:
			s.cbox("fabric_ink", Vector3(3.8 - float(k % 2) * 0.03, (CEILING - 0.3) * 0.5, zc + (float(k) - 1.5) * 0.09 * signf(-zc)), Vector3(0.05, CEILING - 0.34, 0.1), 0.02, true)
	# coffers on the ceiling (the two light strips run in the middle of their bays)
	for x: float in [-4.6, -2.2, -0.2, 2.4]:
		s.cbox("plaster_deco", Vector3(x, CEILING - 0.07, 0.0), Vector3(0.2, 0.14, 11.8), 0.01)
		s.cbox("brass", Vector3(x, CEILING - 0.142, 0.0), Vector3(0.03, 0.006, 11.7), 0.0)
	for z: float in [-3.0, 0.0, 3.0]:
		s.cbox("plaster_deco", Vector3(-1.0, CEILING - 0.07, z), Vector3(9.8, 0.14, 0.2), 0.01)
	# balcony: slatted loungers, stone planters with leaves, a round bistro table
	for z: float in [-5.6, -4.2]:
		for k in 7:
			s.cbox("wood", Vector3(6.6 - 0.84 + float(k) * 0.28, 0.24, z), Vector3(0.24, 0.035, 0.66), 0.006)
		for ex: float in [-0.8, 0.8]:
			s.cbox("steel", Vector3(6.6 + ex, 0.11, z), Vector3(0.05, 0.22, 0.62), 0.005)
		s.xf = Transform3D(Basis(Vector3(0, 0, 1), -0.55), Vector3(5.75, 0.42, z))
		s.cbox("wood", Vector3.ZERO, Vector3(0.6, 0.04, 0.66), 0.006)
		s.cbox("fabric_sand", Vector3(0, 0.05, 0), Vector3(0.56, 0.06, 0.6), 0.025, true)
		s.xf = Transform3D.IDENTITY
	s.cbox("dark", Vector3(6.4, 0.18, -4.9), Vector3(0.4, 0.36, 0.4), 0.02)
	for z: float in [-7.3, 7.3]:
		s.cbox("concrete", Vector3(5.2, 0.3, z), Vector3(1.6, 0.6, 0.7), 0.02)
		s.cbox("bronze", Vector3(5.2, 0.6, z), Vector3(1.62, 0.02, 0.72), 0.0)
		for k in 3:
			s.clump("plant" if k % 2 == 0 else "plant_dark", Vector3(4.7 + float(k) * 0.5, 0.85, z), Vector3(0.32, 0.3, 0.26), k)
	s.cyl("dark", Vector3(6.5, 0.48, 5.2), Vector3(6.5, 0.52, 5.2), 0.45, 0.45, 18)
	s.cyl("dark", Vector3(6.5, 0.0, 5.2), Vector3(6.5, 0.48, 5.2), 0.03, 0.03, 8)
	s.cyl("dark", Vector3(6.5, 0.0, 5.2), Vector3(6.5, 0.02, 5.2), 0.25, 0.25, 12)
	s.commit(root, _pmat)
	_shade(c, root, room)


## Contact shadows and darkened corners (housing/shade.gd, the bought homes' kit): the wall runs as build.gd records
## them (corner glass left as holes, the glass wall none) and floor footprints for the furniture drawn above.
func _shade(c: Dictionary, root: Node3D, room: Dictionary) -> void:
	var home: Dictionary = c["home"]
	home["root"] = root
	home["walls"] = [
		{"a": Vector2(-6, -6), "b": Vector2(-6, 6), "in": Vector2(1, 0), "floor_y": 0.0, "ceil_y": CEILING, "holes": []},
		{"a": Vector2(-6, -6), "b": Vector2(4, -6), "in": Vector2(0, 1), "floor_y": 0.0, "ceil_y": CEILING,
			"holes": [{"t0": float(N_WIN[0]) + 6.0, "t1": 10.0, "y0": float(N_WIN[1]), "y1": HEAD}]},
		{"a": Vector2(-6, 6), "b": Vector2(4, 6), "in": Vector2(0, -1), "floor_y": 0.0, "ceil_y": CEILING,
			"holes": [{"t0": float(S_WIN[0]) + 6.0, "t1": 10.0, "y0": float(S_WIN[1]), "y1": HEAD}]},
	]
	var spec: Dictionary = home["spec"]
	spec["rooms"] = [room]
	spec["bed"] = {"at": Vector3(-4.4, 0, -4.6), "w": 2.5, "d": 2.7}
	spec["fridge"] = {"at": Vector3(-5.0, 0, 5.6)}
	# [x, z, w, d, h]: sofa, table, bar, desk, wardrobe, nightstand, uplink, palm, balcony planters, loungers, bistro
	for r in [[0.0, 1.0, 1.1, 3.4, 0.8], [1.9, 1.0, 0.8, 1.6, 0.34], [-1.8, 3.6, 2.6, 0.66, 1.0],
			[1.6, -5.5, 2.4, 0.86, 0.75], [-1.2, -5.7, 1.8, 0.56, 2.16], [-2.75, -5.6, 0.5, 0.48, 0.5],
			[3.3, -3.2, 0.62, 0.62, 1.6], [3.4, 5.3, 0.5, 0.5, 0.44], [5.2, -7.3, 1.6, 0.7, 0.6], [5.2, 7.3, 1.6, 0.7, 0.6],
			[6.4, -5.6, 2.0, 0.66, 0.3], [6.4, -4.2, 2.0, 0.66, 0.3], [6.5, 5.2, 0.9, 0.9, 0.5]]:
		(home["blocked"] as Array).append({"x": r[0], "z": r[1], "w": r[2], "d": r[3], "y": 0.0, "h": r[4], "fit": true})
	Shade.build(home)


## A desk chair: a five-star base on castors, a gas column, a padded seat and back.
func _chair(s: Shapes, at: Vector3) -> void:
	for k in 5:
		var ang := TAU * float(k) / 5.0
		var tip := at + Vector3(cos(ang) * 0.3, 0.06, sin(ang) * 0.3)
		s.cyl("dark", at + Vector3(0, 0.08, 0), tip, 0.02, 0.016, 6)
		s.cyl("rubber", tip - Vector3(0, 0.06, 0), tip - Vector3(0, 0.02, 0), 0.03, 0.03, 8)
	s.cyl("steel", at + Vector3(0, 0.08, 0), at + Vector3(0, 0.42, 0), 0.025, 0.025, 8)
	s.cbox("fabric_ink", at + Vector3(0, 0.46, 0), Vector3(0.5, 0.08, 0.48), 0.035, true)
	s.cbox("dark", at + Vector3(0, 0.62, 0.24), Vector3(0.06, 0.3, 0.04), 0.01)
	s.cbox("fabric_ink", at + Vector3(0, 0.86, 0.26), Vector3(0.46, 0.5, 0.07), 0.035, true)
