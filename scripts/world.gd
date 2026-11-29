extends Node3D
## Builds Tallow Ward: a 4x4-block neon district, generated from a fixed seed.

const SHADER := preload("res://shaders/ps1.gdshader")
const Tex := preload("res://scripts/textures.gd")
const Car := preload("res://scripts/car.gd")
const Vehicles := preload("res://scripts/vehicles.gd")
const Detail := preload("res://scripts/detail.gd")
const Skid := preload("res://scripts/skid.gd")
const Island := preload("res://scripts/island.gd")
const Facades := preload("res://scripts/facades.gd")

const MAX_LIGHTS := 96       # must match MAX_LIGHTS in ps1.gdshader
const SIGN_LIGHTS := 64      # props and neon signs use the first 64; street lamps the rest
const GRID := 4            # blocks per side; streets are numbered 0..GRID
const BLOCK := 20.0
const STREET := 8.0
const PITCH := BLOCK + STREET
const HALF := (GRID * BLOCK + (GRID + 1) * STREET) / 2.0  # 60
const INSET := 1.5         # pavement strip between kerb and building face
const NPCS_ENABLED := false  # street characters are switched off for now; set true to bring them back
const WALKER_COUNT := 16
const NPC_LOOKS := 8
const FOG := Color(0.11, 0.06, 0.15)   # smog colour; sky.gdshader's horizon must match

const NEON := [
	Color(1.0, 0.15, 0.6), Color(0.1, 0.9, 1.0), Color(1.0, 0.65, 0.1),
	Color(0.55, 0.3, 1.0), Color(0.2, 1.0, 0.45),
]

var rng := RandomNumberGenerator.new()
var materials: Array[ShaderMaterial] = []
var light_pos: Array[Vector3] = []
var light_col: Array[Vector3] = []

var wall_tex: Array[ImageTexture] = []
var sign_tex: Array[ImageTexture] = []
var tex_road: ImageTexture
var tex_paving: ImageTexture

const APT := Vector3(2000.0, 0.0, 0.0)  # the apartment interior sits far out past the sea
var spawn_point := APT + Vector3(-0.2, 0.1, 0.5)
var spawn_yaw := 0.7   # facing the girl by the bed
var street_door_pos := Vector3.ZERO
var player: CharacterBody3D
var cars: Array[CharacterBody3D] = []
var skid: Node3D            # shared tyre marks and smoke
var towers: Array = []      # one Dictionary per building, used by detail.gd
var island: Node3D          # everything outside the ward (island.gd)
var stall_pos := Vector3.ZERO

signal computer_used
var terminal_pos := Vector3.ZERO
var drop_points: Array[Node3D] = []
var target_drop: Node3D = null
var marker: Node3D


func _ready() -> void:
	rng.seed = 90210
	_make_textures()
	_build_ground()
	_build_props()      # first, so their lights always fit in the light list
	_build_apartment()
	_build_blocks()
	_build_cables()
	skid = Skid.new()
	add_child(skid)
	skid.setup(self, rng)
	_build_vehicles()
	Detail.new().build(self)
	island = Island.new()
	add_child(island)
	island.build(self)
	_spawn_roommate()
	_place_figure(load("res://models/droid.res"), APT + Vector3(-1.9, 0.0, 0.95), PI / 2.0, 1.85)
	if NPCS_ENABLED:
		_spawn_npcs()
	_push_lights()


func _process(delta: float) -> void:
	if marker.visible:
		marker.rotate_y(delta * 2.5)


# --- layout helpers -------------------------------------------------------

func street(k: int) -> float:
	return -HALF + STREET / 2.0 + k * PITCH


func block_centre(i: int) -> float:
	return -HALF + STREET + BLOCK / 2.0 + i * PITCH


func intersection(k: int, l: int) -> Vector3:
	return Vector3(street(k), 0.0, street(l))


# --- materials and meshes -------------------------------------------------

func mat(tex: Texture2D, uv := Vector2.ONE, tint := Color.WHITE, emission := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("fog_color", FOG)
	materials.append(m)
	return m


## BoxMesh lays its six faces out on a 3x2 atlas, so (3, 2) shows one tile per face.
func face_uv(tiles_x: float, tiles_y: float) -> Vector2:
	return Vector2(3.0 * tiles_x, 2.0 * tiles_y)


func box(pos: Vector3, size: Vector3, material: ShaderMaterial, collide := false, parent: Node = self, cell := 2.0) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	# Subdivide so vertex lighting and snapping have vertices to work with.
	mesh.subdivide_width = int(size.x / cell)
	mesh.subdivide_height = int(size.y / cell)
	mesh.subdivide_depth = int(size.z / cell)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(cs)
	body.add_child(mi)
	parent.add_child(body)
	return body


func add_light(pos: Vector3, col: Color, strength := 1.5) -> void:
	if light_pos.size() >= MAX_LIGHTS:
		return
	light_pos.append(pos)
	light_col.append(Vector3(col.r, col.g, col.b) * strength)


func _push_lights() -> void:
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	for i in MAX_LIGHTS:
		p.append(light_pos[i] if i < light_pos.size() else Vector3.ZERO)
		c.append(light_col[i] if i < light_col.size() else Vector3.ZERO)
	for m in materials:
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		# A material can opt out of the later (street lamp) lights with a
		# "light_cap" meta; the characters do, to keep their vertex cost down.
		m.set_shader_parameter("light_count", mini(light_pos.size(), int(m.get_meta("light_cap", MAX_LIGHTS))))


func _make_textures() -> void:
	wall_tex = [
		Tex.wall(rng, Color(0.30, 0.28, 0.36), Color(1.0, 0.85, 0.5)),
		Tex.wall(rng, Color(0.24, 0.30, 0.34), Color(0.5, 0.95, 1.0)),
		Tex.wall(rng, Color(0.36, 0.26, 0.28), Color(1.0, 0.5, 0.7), 0.25),
		Tex.wall(rng, Color(0.22, 0.22, 0.26), Color(0.9, 0.9, 1.0), 0.15),
	]
	# The ward's towers wear the residential faces from facades.gd. They are drawn
	# with their own RNG so the district's layout stays the same.
	var frng := RandomNumberGenerator.new()
	frng.seed = 77
	var faces: Array[ImageTexture] = []
	for f in Facades.all(frng):
		if "mid" in f["zones"]:
			faces.append(f["tex"])
	wall_tex = faces
	for i in 4:
		sign_tex.append(Tex.sign(rng))
	tex_road = Tex.road(rng)
	tex_paving = Tex.paving(rng)


# --- world pieces ---------------------------------------------------------

func _build_ground() -> void:
	# The outer half of the ward's edge streets belongs to the island's ground.
	var size := HALF * 2.0 - STREET
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 79
	plane.subdivide_depth = 79
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat(tex_road, Vector2(size / 4.0, size / 4.0))
	add_child(mi)

	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 1.0, size)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position.y = -0.5
	body.add_child(cs)
	add_child(body)


func _build_blocks() -> void:
	var lot := BLOCK / 2.0 - INSET  # 8.5: distance from block centre to building line
	for i in GRID:
		for j in GRID:
			var cx := block_centre(i)
			var cz := block_centre(j)
			box(Vector3(cx, 0.03, cz), Vector3(BLOCK, 0.06, BLOCK), mat(tex_paving, face_uv(5, 5)))
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					_build_tower(cx, cz, a, b, lot)


func _build_tower(cx: float, cz: float, a: float, b: float, lot: float) -> void:
	var w := rng.randf_range(6.8, 8.4)
	var d := rng.randf_range(6.8, 8.4)
	var h := rng.randf_range(9.0, 34.0)
	if rng.randf() < 0.12:
		h = rng.randf_range(45.0, 62.0)
	# Outer faces sit on the building line; leftover space becomes back alleys.
	var x := cx + a * (lot - w / 2.0)
	var z := cz + b * (lot - d / 2.0)
	var tiles_x := maxf(1.0, roundf(maxf(w, d) / 5.0))
	var tiles_y := maxf(1.0, roundf(h / 5.0))
	var m := mat(wall_tex[rng.randi() % wall_tex.size()], face_uv(tiles_x, tiles_y))
	box(Vector3(x, h / 2.0, z), Vector3(w, h, d), m, true)
	var info := {"x": x, "z": z, "w": w, "d": d, "h": h, "a": a, "b": b, "sign_face": ""}
	towers.append(info)

	if rng.randf() < 0.8:
		var col: Color = NEON[rng.randi() % NEON.size()]
		var sw := rng.randf_range(3.0, 5.5)
		var sh := rng.randf_range(1.0, 1.9)
		var sy := rng.randf_range(3.2, 7.0)
		var sm := mat(sign_tex[rng.randi() % sign_tex.size()], face_uv(maxf(1.0, roundf(sw / sh / 2.0)), 1.0), col, 1.0)
		if rng.randf() < 0.5:
			var sx := x + a * (w / 2.0 + 0.12)
			box(Vector3(sx, sy, z), Vector3(0.2, sh, sw), sm)
			if light_pos.size() < SIGN_LIGHTS:
				add_light(Vector3(sx + a * 1.5, sy, z), col)
			info["sign_face"] = "x"
		else:
			var sz := z + b * (d / 2.0 + 0.12)
			box(Vector3(x, sy, sz), Vector3(sw, sh, 0.2), sm)
			if light_pos.size() < SIGN_LIGHTS:
				add_light(Vector3(x, sy, sz + b * 1.5), col)
			info["sign_face"] = "z"
		info["sign_y"] = sy
		info["sign_w"] = sw
		info["sign_h"] = sh


func _build_cables() -> void:
	var m := mat(Tex.noise(rng, Color(0.12, 0.12, 0.14)))
	for n in 12:
		var k := rng.randi_range(1, GRID - 1)
		var along := block_centre(rng.randi_range(0, GRID - 1)) + rng.randf_range(-6.0, 6.0)
		var y := rng.randf_range(6.0, 11.0)
		var span := STREET + INSET * 2.0
		if rng.randf() < 0.5:
			box(Vector3(street(k), y, along), Vector3(span, 0.12, 0.12), m)
		else:
			box(Vector3(along, y, street(k)), Vector3(0.12, 0.12, span), m)


func _build_props() -> void:
	var kerb := STREET / 2.0 + INSET / 2.0  # centre of the pavement strip
	var casing := Color(0.22, 0.22, 0.27)

	# Street door to the apartment (home).
	var cyan: Color = NEON[1]
	street_door_pos = Vector3(kerb, 1.2, -10.0)
	var door := box(street_door_pos, Vector3(1.2, 2.4, 2.4),
		mat(Tex.panel(rng, casing, cyan), face_uv(1, 1)), true)
	door.set_meta("prompt", func() -> String: return "E: Enter apartment (Unit 4-C)")
	door.set_meta("action", func() -> void: teleport(APT + Vector3(1.8, 0.1, 1.2), PI / 2.0))
	add_light(Vector3(kerb - 1.5, 2.0, -10.0), cyan, 0.9)

	# Courier terminal (work).
	var amber: Color = NEON[2]
	terminal_pos = Vector3(-kerb, 0.8, -18.0)
	var terminal := box(terminal_pos, Vector3(1.0, 1.6, 1.0),
		mat(Tex.panel(rng, casing, amber), face_uv(1, 1)), true)
	terminal.set_meta("prompt", func() -> String:
		return "Deliver your parcel first" if Game.has_parcel else "E: Take courier job")
	terminal.set_meta("action", _take_job)
	add_light(Vector3(-kerb + 1.5, 1.6, -18.0), amber, 0.9)

	# Noodle stall (food).
	var pink: Color = NEON[0]
	stall_pos = Vector3(kerb, 1.1, 10.0)
	var stall := box(stall_pos, Vector3(1.2, 2.2, 3.0),
		mat(Tex.panel(rng, Color(0.30, 0.20, 0.20), pink), face_uv(1, 1)), true)
	stall.set_meta("prompt", func() -> String: return "E: Eat noodles (%d cr)" % Game.FOOD_COST)
	stall.set_meta("action", func() -> void: Game.buy_food())
	add_light(Vector3(kerb - 1.5, 1.8, 10.0), pink, 0.9)

	# Drop boxes for deliveries: (street index, block index, side of street).
	var green: Color = NEON[4]
	var drop_mat := mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), face_uv(1, 1))
	var spots := [
		[0, 0, 1.0], [4, 3, -1.0], [1, 3, 1.0], [3, 0, -1.0],
		[0, 2, 1.0], [4, 1, -1.0], [1, 1, -1.0], [3, 2, 1.0],
	]
	for n in spots.size():
		var s: Array = spots[n]
		var pos := Vector3(street(s[0]) + s[2] * kerb, 0.6, block_centre(s[1]))
		var drop := box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true)
		drop.name = "%s-%d" % [String.chr(65 + int(s[0])), int(s[1]) + 1]
		drop.set_meta("prompt", _drop_prompt.bind(drop))
		drop.set_meta("action", _drop_use.bind(drop))
		drop_points.append(drop)
		add_light(pos + Vector3(-s[2] * 1.2, 1.0, 0.0), green, 0.5)

	marker = box(Vector3.ZERO, Vector3(0.45, 0.45, 0.45),
		mat(Tex.noise(rng, Color(1.0, 0.9, 0.3)), Vector2.ONE, Color.WHITE, 1.0))
	marker.rotation = Vector3(PI / 4.0, 0.0, PI / 4.0)
	marker.visible = false


func _build_vehicles() -> void:
	# The fleet from vehicles.gd, each parked at its own spot. cars[0] sits
	# across the street from the apartment door.
	for recipe in Vehicles.all():
		var spot: Array = recipe["spot"]
		var car := Car.new()
		car.position = Vector3(spot[0], 0.05, spot[1])
		car.rotation.y = spot[2]
		add_child(car)
		var first := materials.size()
		car.build(self, rng, recipe)
		car.set_meta("mats", materials.slice(first))   # island.gd re-lights these as it moves
		cars.append(car)


func teleport(pos: Vector3, yaw: float) -> void:
	if player == null:
		return
	player.global_position = pos
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO


func _build_apartment() -> void:
	# A 5 x 4 m bedroom. Interior spans x -2.5..2.5, z -2..2 around APT.
	var fine := 1.0  # small cells so vertex lighting reads indoors
	var plaster := mat(Tex.plaster(rng, Color(0.34, 0.38, 0.36)), face_uv(3, 2))
	var floor_m := mat(Tex.planks(rng, Color(0.36, 0.26, 0.18)), face_uv(4, 3))
	var dark := mat(Tex.noise(rng, Color(0.16, 0.16, 0.19), 0.03))
	var wood := mat(Tex.planks(rng, Color(0.30, 0.22, 0.16)), face_uv(1, 1))

	box(APT + Vector3(0, -0.1, 0), Vector3(5.4, 0.2, 4.4), floor_m, true, self, fine)
	box(APT + Vector3(0, 2.9, 0), Vector3(5.4, 0.2, 4.4), plaster, true, self, fine)
	box(APT + Vector3(0, 1.4, -2.1), Vector3(5.4, 2.8, 0.2), plaster, true, self, fine)
	box(APT + Vector3(0, 1.4, 2.1), Vector3(5.4, 2.8, 0.2), plaster, true, self, fine)
	box(APT + Vector3(-2.6, 1.4, 0), Vector3(0.2, 2.8, 4.0), plaster, true, self, fine)
	box(APT + Vector3(2.6, 1.4, 0), Vector3(0.2, 2.8, 4.0), plaster, true, self, fine)

	# Ceiling lamp.
	var warm := Color(1.0, 0.85, 0.6)
	box(APT + Vector3(0, 2.76, 0), Vector3(0.5, 0.06, 0.5),
		mat(Tex.noise(rng, warm, 0.02), Vector2.ONE, Color.WHITE, 1.0))
	add_light(APT + Vector3(0, 2.3, 0), warm, 0.9)

	# Bed, against the west wall.
	var bed := box(APT + Vector3(-2.0, 0.2, -1.0), Vector3(1.0, 0.4, 2.0), wood, true, self, fine)
	box(APT + Vector3(-2.0, 0.47, -1.0), Vector3(0.95, 0.14, 1.95), mat(Tex.fabric(rng, Color(0.75, 0.75, 0.7)), face_uv(1, 1)), false, self, fine)
	box(APT + Vector3(-2.0, 0.56, -0.55), Vector3(0.97, 0.05, 1.1), mat(Tex.fabric(rng, Color(0.25, 0.3, 0.5)), face_uv(1, 1)), false, self, fine)
	box(APT + Vector3(-2.0, 0.59, -1.72), Vector3(0.6, 0.1, 0.35), mat(Tex.fabric(rng, Color(0.85, 0.85, 0.82)), face_uv(1, 1)))
	bed.set_meta("prompt", func() -> String: return "E: Sleep (rent %d cr)" % Game.RENT)
	bed.set_meta("action", func() -> void: Game.sleep())

	# Desk with the computer, against the east wall.
	var use_pc := func() -> void: computer_used.emit()
	var pc_prompt := func() -> String: return "E: Use computer"
	var desk := box(APT + Vector3(2.15, 0.75, -0.8), Vector3(0.6, 0.06, 1.3), wood, true, self, fine)
	box(APT + Vector3(2.15, 0.36, -1.42), Vector3(0.55, 0.72, 0.05), wood)
	box(APT + Vector3(2.15, 0.36, -0.18), Vector3(0.55, 0.72, 0.05), wood)
	var green: Color = NEON[4]
	var monitor := box(APT + Vector3(2.3, 1.05, -0.8), Vector3(0.06, 0.38, 0.52),
		mat(Tex.screen(rng, green), face_uv(1, 1)), true)
	box(APT + Vector3(2.3, 0.82, -0.8), Vector3(0.08, 0.08, 0.2), dark)
	box(APT + Vector3(2.02, 0.795, -0.8), Vector3(0.16, 0.03, 0.42), dark)
	box(APT + Vector3(2.2, 0.26, -1.15), Vector3(0.42, 0.5, 0.2),
		mat(Tex.panel(rng, Color(0.2, 0.2, 0.24), green), face_uv(1, 1)))
	for node in [desk, monitor]:
		node.set_meta("prompt", pc_prompt)
		node.set_meta("action", use_pc)
	add_light(APT + Vector3(1.8, 1.05, -0.8), green, 0.35)

	# Chair.
	box(APT + Vector3(1.5, 0.45, -0.8), Vector3(0.45, 0.06, 0.45), dark, true)
	box(APT + Vector3(1.5, 0.21, -0.8), Vector3(0.08, 0.42, 0.08), dark)
	box(APT + Vector3(1.28, 0.76, -0.8), Vector3(0.05, 0.56, 0.45), dark)

	# Locker and a window onto the ward, on the south wall.
	box(APT + Vector3(-1.2, 0.9, 1.75), Vector3(0.9, 1.8, 0.45),
		mat(Tex.panel(rng, Color(0.26, 0.28, 0.3), Color(0.5, 0.5, 0.55)), face_uv(1, 1)), true)
	box(APT + Vector3(0.6, 1.5, 1.98), Vector3(1.5, 0.9, 0.05),
		mat(wall_tex[2], face_uv(2, 1), Color(0.8, 0.7, 1.0)))
	add_light(APT + Vector3(0.6, 1.5, 1.4), NEON[0], 0.3)

	# Door out to the street, on the east wall.
	var amber: Color = NEON[2]
	var exit_door := box(APT + Vector3(2.47, 1.05, 1.2), Vector3(0.06, 2.1, 0.9),
		mat(Tex.panel(rng, Color(0.3, 0.3, 0.34), amber), face_uv(1, 1)), true)
	exit_door.set_meta("prompt", func() -> String: return "E: Go out to the street")
	exit_door.set_meta("action", func() -> void:
		teleport(Vector3(street_door_pos.x - 1.6, 0.1, street_door_pos.z), PI / 2.0))


## One character look: the painted model recoloured through the shader's outfit,
## hair and skin tints.
func _npc_look(outfit: Color, hair: Color, skin: Color) -> ShaderMaterial:
	var body := mat(Tex.noise(rng, Color(1, 1, 1), 0.0))
	# Characters are detailed models, so they skip the vertex wobble and get a
	# strong base light; otherwise they shimmer and turn muddy in the dark.
	body.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
	body.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
	body.set_shader_parameter("recolour", 1.0)
	body.set_meta("light_cap", SIGN_LIGHTS)
	body.set_shader_parameter("outfit_tint", outfit)
	body.set_shader_parameter("hair_tint", hair)
	body.set_shader_parameter("skin_tint", skin)
	return body


## The girl in the apartment: the original character in her pink outfit, standing
## by the bed. She is there whether or not the street characters are switched on.
func _spawn_roommate() -> void:
	var Npc = load("res://scripts/npc.gd")
	var girl: Node3D = Npc.new()
	girl.position = APT + Vector3(-0.6, 0.0, -1.1)
	girl.rotation.y = 0.5
	add_child(girl)
	girl.setup(self, rng, _npc_look(Color(0.95, 0.2, 0.55), Color(0.16, 0.09, 0.06), Color(1.0, 1.0, 1.0)), Npc.STANDING, 1.68)


## A static, vertex-coloured figure (tools/bake_figure.gd), stood on the floor
## at `pos` and scaled to `height`. It has no skeleton, so it cannot move.
func _place_figure(mesh: Mesh, pos: Vector3, yaw: float, height: float) -> MeshInstance3D:
	var body := mat(Tex.noise(rng, Color(1, 1, 1), 0.0))
	body.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
	body.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
	body.set_meta("light_cap", SIGN_LIGHTS)
	var box := mesh.get_aabb()
	var s := height / box.size.y
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = body
	mi.scale = Vector3.ONE * s
	mi.rotation.y = yaw
	mi.position = pos + Vector3(0.0, -box.position.y * s, 0.0)
	add_child(mi)
	return mi


func _spawn_npcs() -> void:
	# Loaded here, not preloaded, so the character model costs nothing while NPCs are off.
	var Npc = load("res://scripts/npc.gd")
	# Each look is one material: the painted character recoloured through the
	# shader's outfit, hair and skin tints.
	var outfits := [
		Color(0.95, 0.2, 0.55), Color(0.1, 0.8, 0.9), Color(0.92, 0.92, 0.95), Color(0.12, 0.12, 0.16),
		Color(0.95, 0.8, 0.15), Color(0.85, 0.12, 0.12), Color(0.5, 0.25, 0.9), Color(0.35, 0.9, 0.3),
	]
	var hairs := [
		Color(0.16, 0.09, 0.06), Color(0.04, 0.04, 0.05), Color(0.8, 0.65, 0.3),
		Color(0.45, 0.14, 0.06), Color(0.1, 0.5, 0.9), Color(0.9, 0.3, 0.6),
	]
	var skins := [Color(1.0, 1.0, 1.0), Color(1.15, 1.1, 1.05), Color(0.8, 0.72, 0.68), Color(0.55, 0.47, 0.43)]
	var looks: Array[ShaderMaterial] = []
	for i in NPC_LOOKS:
		looks.append(_npc_look(outfits[i % outfits.size()], hairs[rng.randi() % hairs.size()], skins[rng.randi() % skins.size()]))

	for n in WALKER_COUNT:
		var npc: Node3D = Npc.new()
		add_child(npc)
		npc.setup(self, rng, looks[n % looks.size()], n % Npc.WALKS.size(), rng.randf_range(1.58, 1.78))

	# A few dancers: one outside the apartment door, the rest on street corners.
	var corner := STREET / 2.0 + INSET / 2.0
	var spots: Array[Vector3] = [
		Vector3(-2.0, 0.0, -7.0),
		intersection(2, 2) + Vector3(corner, 0.0, corner),
		intersection(1, 1) + Vector3(-corner, 0.0, corner),
	]
	for n in spots.size():
		var npc: Node3D = Npc.new()
		npc.position = spots[n]
		npc.rotation.y = rng.randf() * TAU
		add_child(npc)
		npc.setup(self, rng, looks[(n * 3 + 1) % looks.size()], -1, rng.randf_range(1.58, 1.78))


# --- courier job ----------------------------------------------------------

func _take_job() -> void:
	if Game.has_parcel:
		Game.message.emit("You already carry a parcel.")
		return
	target_drop = drop_points[rng.randi() % drop_points.size()]
	var dist := terminal_pos.distance_to(target_drop.position)
	Game.take_parcel(int(15.0 + dist * 0.6))
	marker.position = target_drop.position + Vector3(0.0, 1.6, 0.0)
	marker.visible = true
	Game.message.emit("Parcel for drop box %s. Pays %d cr." % [target_drop.name, Game.parcel_pay])


func _drop_prompt(drop: Node3D) -> String:
	if Game.has_parcel and drop == target_drop:
		return "E: Deliver parcel"
	return "Drop box %s" % drop.name


func _drop_use(drop: Node3D) -> void:
	if not (Game.has_parcel and drop == target_drop):
		Game.message.emit("Nothing for this box.")
		return
	Game.deliver_parcel()
	target_drop = null
	marker.visible = false


## HUD line for the active delivery, with a rough direction relative to the player.
func delivery_hint(player: Node3D) -> String:
	if not Game.has_parcel or target_drop == null:
		if marker.visible:  # parcel lost overnight
			marker.visible = false
			target_drop = null
		return ""
	var to := target_drop.global_position - player.global_position
	to.y = 0.0
	var fwd := -player.global_transform.basis.z
	var ang := fwd.signed_angle_to(to, Vector3.UP)
	var arrow := "v"
	if absf(ang) < PI / 4.0:
		arrow = "^"
	elif ang >= PI / 4.0 and ang < PI * 0.75:
		arrow = "<"
	elif ang <= -PI / 4.0 and ang > -PI * 0.75:
		arrow = ">"
	return "PARCEL > %s  %dm  %s" % [target_drop.name, int(to.length()), arrow]
