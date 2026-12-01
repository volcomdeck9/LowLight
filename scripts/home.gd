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

const CEILING := 3.4

var w
var o := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var m := {}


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


func _noise(c: Color, amount := 0.03) -> ShaderMaterial:
	return w.mat(Tex.noise(rng, c, amount))


func _glow(c: Color) -> ShaderMaterial:
	return w.mat(Tex.noise(rng, c, 0.0), Vector2.ONE, Color.WHITE, 1.0)


func _materials() -> void:
	m["wall"] = w.mat(Tex.plaster(rng, Color(0.20, 0.22, 0.27)), w.face_uv(6, 2))
	m["floor"] = w.mat(Tex.planks(rng, Color(0.24, 0.18, 0.14)), w.face_uv(8, 6))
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


## Shorthand for a box at a position relative to the room.
func _b(at: Vector3, size: Vector3, material: ShaderMaterial, collide := false, cell := 1.0) -> Node3D:
	return w.box(o + at, size, material, collide, w, cell)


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
	_b(Vector3(-1.0, CEILING + 0.15, 0.0), Vector3(10.4, 0.3, 12.4), m["wall"], true)
	_b(Vector3(-6.1, CEILING / 2.0, 0.0), Vector3(0.2, CEILING, 12.4), m["wall"], true)
	_b(Vector3(-1.0, CEILING / 2.0, -6.1), Vector3(10.4, CEILING, 0.2), m["wall"], true)
	_b(Vector3(-1.0, CEILING / 2.0, 6.1), Vector3(10.4, CEILING, 0.2), m["wall"], true)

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
	for z in [-5.6, -4.2]:
		_b(Vector3(6.6, 0.2, z), Vector3(1.9, 0.14, 0.7), m["wood"], true)
		_b(Vector3(5.8, 0.42, z), Vector3(0.5, 0.36, 0.7), m["sheet"])
	_b(Vector3(6.4, 0.18, -4.9), Vector3(0.4, 0.36, 0.4), m["dark"])
	for z in [-7.3, 7.3]:
		_b(Vector3(5.2, 0.3, z), Vector3(1.6, 0.6, 0.7), m["stone"], true)
		_b(Vector3(5.2, 0.95, z), Vector3(1.4, 0.8, 0.5), m["plant"])
	_b(Vector3(6.5, 0.5, 5.2), Vector3(0.9, 0.06, 0.9), m["dark"], true)   # bistro table
	_b(Vector3(6.5, 0.25, 5.2), Vector3(0.1, 0.5, 0.1), m["dark"])


func _bedroom() -> void:
	# North-west corner: a low platform bed under a glowing headboard.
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


func _desk() -> void:
	# North wall, by the window: the cyberdeck, with a wide main screen.
	var use_pc := func() -> void: w.computer_used.emit()
	var pc_prompt := func() -> String: return "E: Use computer"
	var green: Color = w.NEON[4]
	var desk: Node3D = _b(Vector3(1.6, 0.75, -5.5), Vector3(2.4, 0.06, 0.9), m["wood"], true)
	_b(Vector3(0.45, 0.36, -5.5), Vector3(0.06, 0.72, 0.85), m["dark"])
	_b(Vector3(2.75, 0.36, -5.5), Vector3(0.06, 0.72, 0.85), m["dark"])
	var screen: ShaderMaterial = w.mat(Tex.screen(rng, green), w.face_uv(1, 1))
	var monitor: Node3D = _b(Vector3(1.6, 1.22, -5.86), Vector3(1.1, 0.56, 0.05), screen, true)
	_b(Vector3(2.55, 1.15, -5.78), Vector3(0.5, 0.4, 0.05), w.mat(Tex.screen(rng, w.NEON[1]), w.face_uv(1, 1)))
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


func _lounge() -> void:
	# A deep sofa facing the glass, a low table, a rug.
	_b(Vector3(1.0, 0.012, 1.0), Vector3(4.2, 0.024, 4.4), m["rug"])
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
	# Neon piece on the west wall.
	var art: ShaderMaterial = w.mat(w.sign_tex[1], w.face_uv(2, 1), w.NEON[1], 1.0)
	_b(Vector3(-5.97, 1.9, -1.9), Vector3(0.04, 1.4, 2.8), art)
	w.add_light(o + Vector3(-5.2, 1.9, -1.9), w.NEON[1], 0.4)


func _kitchen() -> void:
	# South wall: a run of counters with a lit splashback, a fridge, and a bar.
	_b(Vector3(-1.6, 0.45, 5.62), Vector3(4.6, 0.9, 0.7), m["cabinet"], true)
	_b(Vector3(-1.6, 0.925, 5.6), Vector3(4.7, 0.05, 0.78), m["stone"])
	_b(Vector3(-1.6, 2.35, 5.78), Vector3(4.6, 0.7, 0.4), m["cabinet"])
	_b(Vector3(-1.6, 1.96, 5.7), Vector3(4.4, 0.03, 0.05), m["warm"])
	w.add_light(o + Vector3(-1.6, 1.7, 5.2), Color(1.0, 0.82, 0.58), 0.45)
	_b(Vector3(-0.4, 0.99, 5.6), Vector3(0.5, 0.08, 0.4), m["steel"])           # hob
	_b(Vector3(-2.6, 1.08, 5.7), Vector3(0.24, 0.26, 0.2), m["dark"])           # coffee machine
	var fridge: Node3D = _b(Vector3(-5.0, 1.0, 5.58), Vector3(0.95, 2.0, 0.78),
		w.mat(Tex.panel(rng, Color(0.4, 0.42, 0.46), Color(0.2, 0.9, 1.0)), w.face_uv(1, 1)), true)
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
