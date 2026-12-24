extends Node3D
## Builds Tallow Ward: a 4x4-block neon district, generated from a fixed seed.

const SHADER := preload("res://shaders/ps1.gdshader")
const SHADER_CUT := preload("res://shaders/ps1_cut.gdshader")   # the same with cut-outs (mat(..., alpha_cut))
const Tex := preload("res://scripts/textures.gd")
const Car := preload("res://scripts/car.gd")
const Vehicles := preload("res://scripts/vehicles.gd")
const Detail := preload("res://scripts/detail.gd")
const Skid := preload("res://scripts/skid.gd")
const Island := preload("res://scripts/island.gd")
const Facades := preload("res://scripts/facades.gd")
const Home := preload("res://scripts/home.gd")
const Roads := preload("res://scripts/roads.gd")
const Traffic := preload("res://scripts/traffic.gd")
const Heights := preload("res://scripts/heights.gd")
const Outlands := preload("res://scripts/expansion/outlands.gd")
const Story := preload("res://scripts/story/sites.gd")
const Contracts := preload("res://scripts/contracts.gd")
const HeatScript := preload("res://scripts/heat.gd")
const Vfx := preload("res://scripts/vfx.gd")
const CigMachines := preload("res://scripts/cig_machines.gd")
const Combat := preload("res://scripts/combat.gd")
const Foot := preload("res://scripts/foot.gd")
const Fishing := preload("res://scripts/fishing.gd")
const Boats := preload("res://scripts/boats.gd")
const Marina := preload("res://scripts/marina.gd")
const Strays := preload("res://scripts/strays.gd")
const Lighting := preload("res://scripts/lighting.gd")

const MAX_LIGHTS := 96       # must match MAX_LIGHTS in ps1.gdshader
const SIGN_LIGHTS := 64      # props and neon signs use the first 64; street lamps the rest
const GRID := 4            # blocks per side; streets are numbered 0..GRID
const BLOCK := 20.0
const STREET := 8.0
const PITCH := BLOCK + STREET
const HALF := (GRID * BLOCK + (GRID + 1) * STREET) / 2.0  # 60
const INSET := 1.5         # pavement strip between kerb and building face
const NPCS_ENABLED := true   # street people (people.gd); LOWLIGHT_NPCS=off leaves them out
const PEOPLE_SEED := 61207   # the street people's own RNG
const FOG := Color(0.11, 0.06, 0.15)   # smog colour; sky.gdshader's horizon must match

const NEON := [
	Color(1.0, 0.15, 0.6), Color(0.1, 0.9, 1.0), Color(1.0, 0.65, 0.1),
	Color(0.55, 0.3, 1.0), Color(0.2, 1.0, 0.45),
]

# The ward's palette (30 Nov): walls pulled toward a worn warm grey (a tint on the mid facades), and its signs
# mapped onto the ward's accent, magenta and teal with warm white, by the same pick (NEON's order).
const WARD_WALL := Color(0.96, 0.92, 0.86)
const WARD_NEON := [
	Color(0.95, 0.2, 0.55), Color(0.15, 0.75, 0.7), Color(1.0, 0.85, 0.65),
	Color(0.85, 0.2, 0.5), Color(0.2, 0.65, 0.6),
]

var rng := RandomNumberGenerator.new()
var materials: Array[ShaderMaterial] = []
var light_pos: Array[Vector3] = []
var light_col: Array[Vector3] = []
var lighting: Node                 # lighting.gd

var wall_tex: Array[ImageTexture] = []
var sign_tex: Array[ImageTexture] = []
var tex_road: ImageTexture
var tex_paving: ImageTexture

## The middle of the penthouse floor, 60 m up Harbour Tower on the east coast
## (set in _ready from the tower's block; see home.gd for the layout).
var APT := Vector3.ZERO
var spawn_point := Vector3.ZERO
var spawn_yaw := -PI / 2.0   # facing the glass and the sea
var home_arrival := Vector3.ZERO   # where the lift and the tube put you
var lobby_pos := Vector3.ZERO      # the street outside the tower's door
var offers: Array = []             # courier contracts on the computer's JOBS screen
var beam: Node3D                   # tall marker over the delivery target, to steer by from the air
var street_door_pos := Vector3.ZERO
var player: CharacterBody3D
var cars: Array[CharacterBody3D] = []
var skid: Node3D            # shared tyre marks and smoke
var towers: Array = []      # one Dictionary per building, used by detail.gd
var island: Node3D          # everything outside the ward (island.gd)
var roads: Node3D           # the raised expressway and its slip roads (roads.gd)
var heights: Node3D         # the hilly island to the north-west (heights.gd)
var heat: Node              # heat.gd: crimes, pursuit, when heat may cool
var story: Node3D           # the story's places (story/sites.gd): squat, clinic, garages, Roan's boat, ...
var gantries                 # gantries.gd: sign gantries over the highways
var streets                  # streets.gd: street names and addresses
var plates                   # plates.gd: name plates at crossings, door numbers
var outlands: Node3D        # the new land beyond the island: Saltflats, ... (expansion/outlands.gd)
var cig_machines := CigMachines.new()   # where cigarettes are bought (cig_machines.gd)
var vfx: Node3D             # visual effects (vfx.gd); null with LOWLIGHT_VFX=off
var combat: Node3D          # air combat: weapons, hostile machines, the combat contract (combat.gd)
var foot: Node3D            # guns carried on foot (foot.gd)
var enemies: Node3D = null  # people in a fight: armed enemies, hurt street people, bodies, blood (enemies.gd)
var boats: Node3D           # the boats on the sea (boats.gd)
var marina: Node3D          # the marina and the drivable boats (marina.gd, boat_drive.gd)
var marina_flats: Node3D    # the Saltflats marina (marina.gd, site "flats")
var hangar := {}            # the Saltflats hangar's record (flats_hangar.gd), for indoors()
var fishing: Node3D         # fishing: the mode, the tackle kiosks, hotspots (fishing.gd)
var strays: Node3D          # street-level machines to shoot and the pest-control contract (strays.gd)
var stall_pos := Vector3.ZERO

signal computer_used
var terminal_pos := Vector3.ZERO
var drop_points: Array[Node3D] = []
var crowd: Node = null                 # crowd.gd: the ward's street people
var city_crowd: Node = null            # city_crowd.gd: the old city's, round the camera
var kiln_crowd: Node = null            # kiln_crowd.gd: the Kiln Sump's, round the camera
var south_crowd: Node = null           # south_crowd.gd: Southshore's and the Downs', round the camera
var downtown_crowd: Node = null        # downtown_crowd.gd: downtown's avenue blocks, round the camera
var flats_crowd: Node = null           # flats_crowd.gd: the Saltflats' (the Knot Sump, docks), round the camera
var cast: Node3D = null                # cast_sim.gd: the named people (cast.gd) on Kiln Stack
var target_drop: Node3D = null
var marker: Node3D


func _ready() -> void:
	rng.seed = 90210
	APT = Vector3(block_centre(Island.HOME.x) - 1.0, 60.0, block_centre(Island.HOME.y))
	spawn_point = APT + Vector3(-1.5, 0.1, -1.2)
	home_arrival = APT + Vector3(-4.8, 0.1, 1.4)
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
	roads = Roads.new()
	add_child(roads)
	roads.plan(self)    # before the island, which opens its seawall where a road climbs over it
	heights = Heights.new()
	add_child(heights)
	heights.plan(self)  # grades its roads into its ground: after the routes are planned, before anything is built
	outlands = Outlands.new()
	add_child(outlands)
	outlands.plan(self) # the new districts: after the routes are planned, before anything is built
	story = Story.new()
	story.name = "Story"
	add_child(story)
	story.plan(self)    # before the districts build: Kiln's ground keeps the sites' KEEP footprints empty
	island.build(self)
	heights.build()
	outlands.build()
	_park_harrow()          # the gunship waits in its hangar on the Saltflats (flats_hangar.gd)
	roads.build()
	gantries = load("res://scripts/gantries.gd").new()   # sign gantries over the highways: hashes only, no RNG
	add_child(gantries)
	gantries.build(self)
	story.build()       # after the districts and roads, before the light pool is handed out
	heights.light()     # once the road lamps are in the light pool
	outlands.light()
	story.light()
	gantries.light()
	streets = load("res://scripts/streets.gd").new()     # street names (no RNG): HUD, MAP, plates, door numbers
	streets.name = "Streets"
	add_child(streets)
	streets.build(self)
	plates = load("res://scripts/plates.gd").new()       # street name plates and door numbers (waits for physics)
	add_child(plates)
	plates.build(self)
	var traffic := Traffic.new()     # one network over the ring, the highways and their ramps (4 Dec 2026)
	traffic.name = "Traffic"
	traffic.setup(self, ["ring"] + Roads.Highways.TRAFFIC + Roads.SouthRoutes.TRAFFIC)
	add_child(traffic)
	if island != null and island.blvd != null:
		var parked := preload("res://scripts/fleet_parked.gd").new()   # the parked cars: fleet models (5 Dec 2026)
		parked.name = "ParkedCars"
		add_child(parked)
		parked.setup(self, island.blvd.parked_cars)
	_spawn_roommate()
	make_offers()
	combat = Combat.new()
	add_child(combat)
	combat.setup(self)
	strays = Strays.new()
	add_child(strays)
	strays.setup(self)
	heat = HeatScript.new()
	heat.name = "Heat"
	add_child(heat)
	heat.setup(self)
	foot = Foot.new()
	add_child(foot)
	foot.setup(self)
	enemies = load("res://scripts/enemies.gd").new()   # own RNG; draws nothing from the world's
	enemies.name = "Enemies"
	add_child(enemies)
	enemies.setup(self)
	if NPCS_ENABLED:
		_spawn_npcs()
	cig_machines.place.call_deferred(self)   # once the city's collision is in the physics space
	if NPCS_ENABLED and OS.get_environment("LOWLIGHT_CAST") != "off" and OS.get_environment("LOWLIGHT_NPCS") != "off":
		cast = load("res://scripts/cast_sim.gd").new()
		add_child(cast)
		cast.setup.call_deferred(self)   # it searches the built collision for standing spots
	fishing = Fishing.new()                  # after the world is built; draws nothing from its random numbers
	add_child(fishing)
	fishing.setup(self)
	boats = Boats.new()                      # boats on the sea (boats.gd); own numbers only
	boats.name = "Boats"
	add_child(boats)
	boats.setup(self)
	marina = Marina.new()                    # pontoons off Kiln's east quay, drivable boats moored (own numbers only)
	marina.name = "Marina"
	add_child(marina)
	marina.setup(self)
	marina_flats = Marina.new()              # a second one on the Saltflats' east quay, its own boats (4 Dec 2026)
	marina_flats.name = "MarinaFlats"
	add_child(marina_flats)
	marina_flats.setup(self, "flats")
	var mainland: Node = load("res://scripts/mainland.gd").new()   # the far city as geometry: own RNG, no collision
	mainland.name = "Mainland"
	add_child(mainland)
	mainland.setup(self)
	_push_lights()
	# The grit pass's lighting: per-pixel lights, derived normal maps, grain, grime (reads the built world).
	lighting = Lighting.new()
	lighting.name = "Lighting"
	add_child(lighting)
	lighting.setup(self)
	var lod: Node = load("res://scripts/lod.gd").new()    # distance detail on the built batches (no RNG)
	lod.name = "Lod"
	add_child(lod)
	lod.setup(self)
	if OS.get_environment("LOWLIGHT_VFX") != "off":   # last: it reads the finished world
		vfx = Vfx.new()
		add_child(vfx)
		vfx.setup(self)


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

## `alpha_cut` > 0 makes a cut-out (texels with alpha under it are not drawn; alpha then no longer means self-lit).
func mat(tex: Texture2D, uv := Vector2.ONE, tint := Color.WHITE, emission := 0.0, alpha_cut := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CUT if alpha_cut > 0.0 else SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	if alpha_cut > 0.0:
		m.set_shader_parameter("alpha_cut", alpha_cut)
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
		Tex.wall(rng, Color(0.30, 0.29, 0.28), Color(1.0, 0.85, 0.5)),
		Tex.wall(rng, Color(0.26, 0.27, 0.27), Color(0.85, 0.9, 0.92)),
		Tex.wall(rng, Color(0.33, 0.28, 0.25), Color(1.0, 0.78, 0.55), 0.25),
		Tex.wall(rng, Color(0.22, 0.22, 0.23), Color(0.9, 0.9, 0.92), 0.15),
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


const PENCIL := 8.0      # a ward tower is at most this many times its narrow side tall (2 Dec 2026, the planning audit)


func _build_tower(cx: float, cz: float, a: float, b: float, lot: float) -> void:
	var w := rng.randf_range(6.8, 8.4)
	var d := rng.randf_range(6.8, 8.4)
	var h := rng.randf_range(9.0, 34.0)
	if rng.randf() < 0.12:
		h = rng.randf_range(45.0, 62.0)
	h = minf(h, PENCIL * minf(w, d))   # the city plan's slenderness rule (island.gd PENCIL): only ever lowers
	# Outer faces sit on the building line; leftover space becomes back alleys.
	var x := cx + a * (lot - w / 2.0)
	var z := cz + b * (lot - d / 2.0)
	var tiles_x := maxf(1.0, roundf(maxf(w, d) / 5.0))
	var tiles_y := maxf(1.0, roundf(h / 5.0))
	var m := mat(wall_tex[rng.randi() % wall_tex.size()], face_uv(tiles_x, tiles_y), WARD_WALL)
	box(Vector3(x, h / 2.0, z), Vector3(w, h, d), m, true)
	var info := {"x": x, "z": z, "w": w, "d": d, "h": h, "a": a, "b": b, "sign_face": ""}
	towers.append(info)

	if rng.randf() < 0.8:
		var col: Color = WARD_NEON[rng.randi() % NEON.size()]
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
	var m := mat(Tex.Hd.gritted(Tex.noise(rng, Color(0.12, 0.12, 0.14)), "plastic"))   # worn sheathing at 512 (2 Dec 2026; was 32 px)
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
	door.set_meta("tip", "transit")
	door.set_meta("prompt", func() -> String:
		if not Game.has_penthouse():
			return "E: Lease the Harbour Tower penthouse (%d cr deposit)" % Game.LEASE_DEPOSIT
		return "E: Tube home (Harbour Tower penthouse)")
	door.set_meta("action", func() -> void:
		if Game.sign_lease():
			teleport(home_arrival, -PI / 2.0))
	add_light(Vector3(kerb - 1.5, 2.0, -10.0), cyan, 0.9)

	# Courier terminal (work).
	var amber: Color = NEON[2]
	terminal_pos = Vector3(-kerb, 0.8, -18.0)
	var terminal := box(terminal_pos, Vector3(1.0, 1.6, 1.0),
		mat(Tex.panel(rng, casing, amber), face_uv(1, 1)), true)
	terminal.set_meta("tip", "terminal")
	terminal.set_meta("prompt", job_prompt)
	terminal.set_meta("action", take_job.bind(terminal_pos))
	terminal.set_meta("gesture", "interact")
	add_light(Vector3(-kerb + 1.5, 1.6, -18.0), amber, 0.9)

	# Noodle stall (food).
	var pink: Color = NEON[0]
	stall_pos = Vector3(kerb, 1.1, 10.0)
	var stall := box(stall_pos, Vector3(1.2, 2.2, 3.0),
		mat(Tex.panel(rng, Color(0.30, 0.20, 0.20), pink), face_uv(1, 1)), true)
	stall.set_meta("tip", "food")
	stall.set_meta("prompt", func() -> String: return "E: Eat noodles (%d cr)" % Game.FOOD_COST)
	stall.set_meta("action", func() -> void: Game.buy_food())
	stall.set_meta("gesture", "eat")
	stall.set_meta("gesture_time", 4.0)   # a few mouthfuls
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
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", _drop_prompt.bind(drop))
		drop.set_meta("action", _drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		drop_points.append(drop)
		add_light(pos + Vector3(-s[2] * 1.2, 1.0, 0.0), green, 0.5)

	marker = box(Vector3.ZERO, Vector3(0.45, 0.45, 0.45),
		mat(Tex.noise(rng, Color(1.0, 0.9, 0.3)), Vector2.ONE, Color.WHITE, 1.0))
	marker.rotation = Vector3(PI / 4.0, 0.0, PI / 4.0)
	marker.visible = false
	beam = box(Vector3.ZERO, Vector3(0.5, 260.0, 0.5),
		mat(Tex.noise(rng, Color(1.0, 0.85, 0.25)), Vector2.ONE, Color.WHITE, 1.0), false, self, 40.0)
	beam.visible = false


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
		if recipe["name"] == "HALCYON":
			# The hover car lives on the penthouse's landing pad, nose out to sea.
			car.position = APT + Vector3(12.5, 0.1, 0.0)
			car.rotation.y = PI / 2.0
		cars.append(car)


## The HARROW lives in the Saltflats hangar (flats_hangar.gd), nose out of the door; with no hangar, on a tower pad.
func _park_harrow() -> void:
	for d in outlands.districts:
		var h = d.get("hangar")
		if typeof(h) == TYPE_DICTIONARY and not h.is_empty():
			hangar = h
			for car in cars:
				if car.title == "HARROW":
					car.global_position = h["spot"]
					car.rotation = Vector3(0.0, h["yaw"], 0.0)
					car.reset_physics_interpolation()
			return
	_park_on_pad("HARROW")


## Moves a vehicle onto the upper.gd landing pad nearest the penthouse that has no lift and no courier drop,
## nose out from the tower. Draws no random numbers; the pads are fixed by the city's seed.
func _park_on_pad(vehicle: String) -> void:
	if island == null or island.upper == null:
		return
	var pads: Array = island.upper.pads
	var best: Dictionary = {}
	var drops := 0
	for p: Dictionary in pads:
		if p["lift"]:
			continue
		drops += 1
		if drops <= island.upper.PAD_DROPS:   # upper.gd `_drops` puts drop boxes on the first non-lift pads
			continue
		if best.is_empty() or (p["pos"] as Vector3).distance_to(APT) < (best["pos"] as Vector3).distance_to(APT):
			best = p
	if best.is_empty():
		return
	for car in cars:
		if car.title == vehicle:
			var d: Vector3 = best["dir"]
			car.global_position = (best["pos"] as Vector3) + Vector3(0.0, 0.1, 0.0) - d * 0.6
			car.rotation = Vector3(0.0, atan2(d.x, d.z), 0.0)
			car.reset_physics_interpolation()


func teleport(pos: Vector3, yaw: float) -> void:
	if player == null:
		return
	player.global_position = pos
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO


func _build_apartment() -> void:
	Home.new().build(self)


## True inside the penthouse room (not on its balcony), and inside a bought
## home (housing/homes.gd keeps those rooms elsewhere): no rain in there.
func indoors(p: Vector3) -> bool:
	var q := p - APT
	if q.x > -6.2 and q.x < 4.0 and absf(q.z) < 6.2 and q.y > -0.5 and q.y < 3.6:
		return true
	if story != null and story.covers(p):
		return true     # a story site's interior (story/sites.gd)
	if not hangar.is_empty() and Rect2(hangar["floor"]).has_point(Vector2(p.x, p.z)) and p.y < 12.0:
		return true     # the Saltflats hangar (flats_hangar.gd)
	var housing := get_node_or_null("Housing")
	return housing != null and housing.covers(p)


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


## The girl in the penthouse: the original character in her pink outfit, standing
## at the window. She is there whether or not the street characters are switched on.
func _spawn_roommate() -> void:
	var Npc = load("res://scripts/npc.gd")
	var girl: Node3D = Npc.new()
	girl.position = APT + Vector3(2.9, 0.0, 3.2)   # by the glass, looking out to sea
	girl.rotation.y = PI / 2.0 - 0.3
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


## The street people (people.gd: the character pack's bodies, heads, faces and outfits), placed by crowd.gd:
## a few walking the pavements, the rest sitting, eating, hanging about by doors. Their own RNG (PEOPLE_SEED),
## so nothing else in the city moves.
## The street people (ward, old city, Kiln Sump; not the cast) standing within `radius` of `p`: the crowd that sees
## what you do (GAMEPLAY.md "How word spreads": street crowds move a side's reputation and heat, never remember faces).
func people_near(p: Vector3, radius: float) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("street_people"):
		if is_instance_valid(n) and (n as Node3D).global_position.distance_to(p) <= radius:
			out.append(n)
	return out


func _spawn_npcs() -> void:
	crowd = load("res://scripts/crowd.gd").new()
	add_child(crowd)
	crowd.setup(self)
	city_crowd = load("res://scripts/city_crowd.gd").new()   # the old city's blocks, round the camera
	add_child(city_crowd)
	city_crowd.setup(self)
	kiln_crowd = load("res://scripts/kiln_crowd.gd").new()   # the Kiln Sump's, round the camera
	add_child(kiln_crowd)
	kiln_crowd.setup(self)
	south_crowd = load("res://scripts/south_crowd.gd").new()   # Southshore's and the Downs', round the camera
	add_child(south_crowd)
	south_crowd.setup(self)
	downtown_crowd = load("res://scripts/downtown_crowd.gd").new()   # downtown's avenue blocks, round the camera
	add_child(downtown_crowd)
	downtown_crowd.setup(self)
	flats_crowd = load("res://scripts/flats_crowd.gd").new()   # the Saltflats', round the camera
	add_child(flats_crowd)
	flats_crowd.setup(self)


# --- courier job ----------------------------------------------------------

func job_prompt() -> String:
	return "Deliver your parcel first" if Game.has_parcel else "E: Take courier job"


## Fee, express bonus and express window for carrying a parcel from one place to another.
func quote(from: Vector3, drop: Node3D, flavour := "mail") -> Dictionary:
	var dist := Vector2(from.x - drop.position.x, from.z - drop.position.z).length() + absf(from.y - drop.position.y)
	var f: Dictionary = Contracts.FLAVOURS.get(flavour, Contracts.FLAVOURS["mail"])
	var side := str(f["side"])
	var pay := int((18.0 + dist * 0.30) * Game.pay_scale() * float(f["mult"]) * Contracts.rep_bonus(side))
	return {"drop": drop, "pay": pay, "bonus": int(pay * 0.5), "time": 40.0 + dist / 7.0, "dist": dist,
		"flavour": flavour, "side": side}


## Contract flavours draw from their own RNG, so the world's (which builds the city) is never touched by them.
var _job_rng := RandomNumberGenerator.new()


func _flavour() -> String:
	if _job_rng.seed == 0 or _job_rng.state == 0:
		_job_rng.seed = 80112026
	return Contracts.pick(_job_rng)


## A terminal hands out one job at random, somewhere not too close.
func take_job(from: Vector3) -> void:
	if Game.has_parcel:
		Game.message.emit("You already carry a parcel.")
		return
	var far: Array = []
	for d in drop_points:
		if d.position.distance_to(from) > 45.0:
			far.append(d)
	_start(quote(from, far[rng.randi() % far.size()], _flavour()))


## Three contracts to choose from on the computer, priced from home. Rebuilt
## whenever one is taken.
func make_offers() -> void:
	offers.clear()
	var pool := drop_points.duplicate()
	while offers.size() < 3 and not pool.is_empty():
		var d: Node3D = pool.pop_at(rng.randi() % pool.size())
		if d.position.distance_to(APT) > 60.0:
			offers.append(quote(APT, d, _flavour()))
	offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pay"] < b["pay"])


## The phone's JOBS app: three courier offers priced from where the player stands (own RNG via `_flavour`; the drop
## is picked by a hash so the world's RNG is not drawn). Rebuilt when one is taken or he has moved LOCAL_STALE away.
const LOCAL_STALE := 150.0
var local_offers: Array = []
var _local_from := Vector3(INF, 0, INF)


func phone_offers(from: Vector3) -> Array:
	if local_offers.is_empty() or Vector2(from.x - _local_from.x, from.z - _local_from.z).length() > LOCAL_STALE:
		_local_from = from
		local_offers.clear()
		var far: Array = []
		for d in drop_points:
			var dd: float = Vector2(d.position.x - from.x, d.position.z - from.z).length()
			if dd > 60.0 and dd < 900.0:
				far.append(d)
		if far.is_empty():
			far = drop_points.duplicate()
		while local_offers.size() < 3 and not far.is_empty():
			if _job_rng.seed == 0:
				_flavour()
			var d: Node3D = far.pop_at(_job_rng.randi() % far.size())
			local_offers.append(quote(from, d, _flavour()))
		local_offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pay"] < b["pay"])
	return local_offers


func accept_local(i: int) -> bool:
	if Game.has_parcel or i < 0 or i >= local_offers.size():
		return false
	_start(local_offers[i])
	local_offers.clear()
	return true


func accept_offer(i: int) -> bool:
	if Game.has_parcel or i < 0 or i >= offers.size():
		return false
	_start(offers[i])
	make_offers()
	return true


## The combat contract on the JOBS screen (combat.gd keeps it and runs the fight).
func accept_sortie() -> bool:
	return combat.accept_offer()


func _start(job: Dictionary) -> void:
	target_drop = job["drop"]
	Game.take_parcel(job["pay"], job["bonus"], job["time"], str(job.get("flavour", "mail")), str(target_drop.name))
	_mark_drop()
	Game.message.emit("%s for %s. Pays %d cr, +%d inside %d s." % [Contracts.label(str(job.get("flavour", "mail"))).capitalize(),
		target_drop.name, job["pay"], job["bonus"], int(job["time"])])


func _mark_drop() -> void:
	marker.position = target_drop.position + Vector3(0.0, 1.6, 0.0)
	marker.visible = true
	beam.position = target_drop.position + Vector3(0.0, 132.0, 0.0)
	beam.visible = true


## A parcel carried over from the save: finds its drop point by name. Some districts add their points a few frames
## after the world is built, so `delivery_hint` asks until it is there.
func _find_saved_drop() -> void:
	for d in drop_points:
		if str(d.name) == Game.parcel_drop:
			target_drop = d
			_mark_drop()
			return


func _drop_prompt(drop: Node3D) -> String:
	if Game.has_parcel and drop == target_drop:
		return "E: Deliver parcel"
	return "Drop point %s" % drop.name


func _drop_use(drop: Node3D) -> void:
	if not (Game.has_parcel and drop == target_drop):
		Game.message.emit("Nothing for this box.")
		return
	Game.note_drop(str(drop.name))
	Game.deliver_parcel()
	target_drop = null
	marker.visible = false
	beam.visible = false


## HUD line for the active delivery, with a rough direction relative to the player.
func delivery_hint(player: Node3D) -> String:
	if Game.has_parcel and target_drop == null and Game.parcel_drop != "":
		_find_saved_drop()
	if not Game.has_parcel or target_drop == null:
		if marker.visible:  # parcel lost overnight
			marker.visible = false
			beam.visible = false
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
	var clock := ""
	if Game.parcel_clock > 0.0:
		clock = "   EXPRESS %d:%02d  +%d" % [int(Game.parcel_clock) / 60, int(Game.parcel_clock) % 60, Game.parcel_bonus]
	return "%s > %s  %dm  %s%s" % [Contracts.label(Game.parcel_flavour), target_drop.name, int(to.length()), arrow, clock]


# --- the phone's garage ---------------------------------------------------

## The lattice cell (island.land's key) that holds a point.
func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - block_centre(0)) / PITCH + 0.5), floori((p.z - block_centre(0)) / PITCH + 0.5))


func _on_land(p: Vector3) -> bool:
	return island != null and island.land.has(cell_at(p))


## Height of the solid land under `p`, roads aside: 0 on the city's land, the ground on the
## Heights, NAN over water. The one notion of "land" for anything that asks where the sea is.
func terrain_at(p: Vector3) -> float:
	if _on_land(p):
		return 0.0
	if heights != null:
		var h: float = heights.land_at(p)
		if not is_nan(h):
			return h
	if outlands != null:
		return outlands.land_at(p)
	return NAN


## Height of whatever a vehicle or the player could stand on at `p`: a road deck or the
## land, whichever surface is nearer p.y; NAN over open water.
func ground_at(p: Vector3) -> float:
	var land := terrain_at(p)
	var deck: float = roads.deck_height(p) if roads != null else NAN
	if outlands != null:
		var od: float = outlands.deck_at(p)
		if not is_nan(od) and (is_nan(deck) or absf(od - p.y) < absf(deck - p.y)):
			deck = od
	if is_nan(deck) or (not is_nan(land) and absf(land - p.y) < absf(deck - p.y)):
		return land
	return deck


## True over land (the city or the Heights), false over the sea.
func on_ground_area(p: Vector3) -> bool:
	return not is_nan(terrain_at(p))


## True where a vehicle at `p` can safely be left: on a road deck, or on land that is not
## too steep, within a metre of it.
func safe_ground(p: Vector3) -> bool:
	if roads != null and roads.on_deck(p, 1.6):
		return true
	if outlands != null and outlands.covers(p):
		return outlands.safe_at(p)
	var land := terrain_at(p)
	if is_nan(land) or absf(p.y - land) > 1.0:
		return false
	return heights == null or not heights.covers(p) or heights.terrain.slope_at(p) < 0.35


## A street spot a vehicle can be set down on: on land and not under a slip road.
func _parkable(p: Vector3) -> bool:
	return _on_land(p) and (roads == null or not roads.blocks_street(p))


## Brings a parked vehicle to the nearest street to the player (the phone's
## GARAGE app). It is set down in a lane a few metres ahead of them, facing
## along the street; from a rooftop or the penthouse it goes to the nearest
## street at ground level. False (with a toast) if it cannot be done.
const PAD_PULL := 26.0      # m from the penthouse pad within which a summon comes to it (the room, balcony and pad)
const PAD_NEAR := 9.0       # m from a tower pad within which a summon comes to it


func summon_vehicle(car) -> bool:
	if car == null or player == null:
		return false
	if car.driver != null:
		Game.message.emit("%s is being driven." % car.title)
		return false
	var facing: Vector3 = -player.global_transform.basis.z
	var pad := _pad_near(player.global_position)
	if not pad.is_empty() and _pad_fits(car):
		var on_it = _on_pad(pad, car)
		if on_it == car:
			Game.message.emit("%s is already on the pad." % car.title)
			return false
		# A parked vehicle in the way (the HALCYON lives on the penthouse pad) goes down to the street first.
		if on_it == null or _summon_from(on_it, player.global_position, facing):
			return _deliver(car, pad["pos"], pad["dir"], pad["name"])
	return _summon_from(car, player.global_position, facing)


## Landing pads a summoned vehicle prefers (4 Dec 2026; the user: at the penthouse the car came to the street, not the
## helipad): the penthouse pad while he is up there, an upper.gd tower pad he stands near, the HARROW's hangar ring.
## Returns {pos (pad surface), dir (nose), name} or {}.
func _pad_near(p: Vector3) -> Dictionary:
	var home_pad := APT + Vector3(12.5, 0.0, 0.0)
	if Vector2(p.x - home_pad.x, p.z - home_pad.z).length() < PAD_PULL and absf(p.y - home_pad.y) < 4.0:
		return {"pos": home_pad, "dir": Vector3(1, 0, 0), "name": "the pad"}
	if island != null and island.upper != null:
		for up: Dictionary in island.upper.pads:
			var c: Vector3 = up["pos"]
			if Vector2(p.x - c.x, p.z - c.z).length() < PAD_NEAR and absf(p.y - c.y) < 4.0:
				return {"pos": c + Vector3(0.0, 0.05, 0.0), "dir": up["dir"], "name": "the pad"}
	if not hangar.is_empty() and Rect2(hangar["floor"]).grow(6.0).has_point(Vector2(p.x, p.z)) and p.y < 12.0:
		var yaw: float = hangar["yaw"]
		return {"pos": hangar["spot"] - Vector3(0.0, 0.05, 0.0), "dir": Vector3(sin(yaw), 0.0, cos(yaw)), "name": "the hangar"}
	return {}


## Whether a vehicle may be set down on a pad: anything that flies, and road cars that can hover off it (not boats).
func _pad_fits(car) -> bool:
	if car.get("boat") == true:
		return false
	return car.get("flyer") == true or car.get("hover_able") == true


## The parked vehicle sitting on a pad, or null.
func _on_pad(pad: Dictionary, car) -> Variant:
	var c: Vector3 = pad["pos"]
	for other in cars:
		if other.driver == null and Vector2(other.global_position.x - c.x, other.global_position.z - c.z).length() < 5.0 \
				and absf(other.global_position.y - c.y) < 3.0:
			return other
	return null


## The road delivery: the nearest street, road or deck lane to `from`.
func _summon_from(car, from: Vector3, facing: Vector3) -> bool:
	var at: Vector3 = from
	var housing := get_node_or_null("Housing")
	if housing != null and housing.has_method("street_point"):
		at = housing.street_point(at)     # inside a garage room or a home: its street door
	if heights != null and heights.covers(at):
		var spot: Array = heights.summon_spot(at, facing, car)
		if spot.is_empty():
			Game.message.emit("No room on the road here.")
			return false
		return _deliver(car, spot[0], spot[1], "the road")
	if outlands != null and outlands.covers(at):
		for d in outlands.districts:
			if d.covers(at) and d.has_method("summon_spot"):
				var spot: Array = d.summon_spot(at, facing, car)
				if spot.is_empty():
					Game.message.emit("No room on the road here.")
					return false
				return _deliver(car, spot[0], spot[1], "the road")
	# Standing on the Crown's raised streets: bring it up to the deck, not the street below.
	if island != null and island.upper != null and island.upper.on_deck(at):
		var lane: Dictionary = island.upper.deck_lane(at)
		if not lane.is_empty():
			var ahead: Vector3 = lane["dir"]
			if facing.dot(ahead) < 0.0:
				ahead = -ahead
			var spot: Vector3 = lane["pos"] + ahead * 5.0
			if island.upper.on_deck(spot):
				return _deliver(car, spot, ahead, "the deck")
	var best := Vector3.ZERO
	var best_dir := Vector3.FORWARD
	var best_score := INF
	# Streets run along the lattice lines on both axes. Try the point on every
	# line that is nearest the player, and the middle of every block along it.
	for axis in 2:
		var dir := Vector3(0, 0, 1) if axis == 0 else Vector3(1, 0, 0)   # the way the street runs
		if facing.dot(dir) < 0.0:
			dir = -dir
		var right := dir.cross(Vector3.UP)
		var here: float = (at.z if axis == 0 else at.x) + 5.0 * (dir.z if axis == 0 else dir.x)
		var alongs: Array[float] = [here]
		for j in range(Island.LO, Island.HI + 1):
			alongs.append(block_centre(j))
		for i in range(Island.LO, Island.HI + 2):
			var line: float = block_centre(i) - PITCH / 2.0
			for along in alongs:
				var mid := Vector3(line, 0.0, along) if axis == 0 else Vector3(along, 0.0, line)
				var lane: float = island.blvd.downtown.lane_offset(mid) if island != null else 2.0   # downtown's avenues: the inner lane
				for side in [1.0, -1.0]:
					var spot: Vector3 = mid + right * (lane * side)
					if not _parkable(spot):
						continue
					var score: float = Vector2(spot.x - at.x, spot.z - at.z).length()
					if side < 0.0:
						score += 0.5    # prefer the lane that suits the way it faces
					if not _on_land(mid - right * (2.0 * side)):
						score += 6.0    # a coast road with the seawall beside it: only if nothing else is close
					if score < best_score:
						best_score = score
						best = spot
						best_dir = dir
	if best_score == INF:
		Game.message.emit("No street in range.")
		return false

	# Keep clear of other vehicles (and of the player): slide along the street.
	var placed := false
	for step in [0, 1, 2, 3, 4, 5, -1, -2, -3, -4, -5]:
		var spot: Vector3 = best + best_dir * (6.0 * float(step))
		if not _parkable(spot):
			continue
		var clear := true
		if at.y < 6.0 and Vector2(spot.x - at.x, spot.z - at.z).length() < 3.0:
			clear = false
		for other in cars:
			if other != car and other.global_position.distance_to(spot) < 4.0:
				clear = false
		if clear:
			best = spot
			placed = true
			break
	if not placed:
		Game.message.emit("No room at the kerb here.")
		return false
	return _deliver(car, Vector3(best.x, 0.0, best.z), best_dir, "the street below" if at.y > 6.0 else "the kerb")


## Sets a summoned vehicle down at `spot` (on the surface), nose along `dir`, at rest.
func _deliver(car, spot: Vector3, dir: Vector3, where: String) -> bool:
	car.global_position = spot + Vector3(0.0, 0.3, 0.0)
	car.rotation = Vector3(0.0, atan2(dir.x, dir.z), 0.0)
	car.speed = 0.0
	car.vel = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.vy = 0.0
	car.sliding = false
	car.slip = 0.0
	car.drift_points = 0.0
	if car.flyer:
		car.fold = 1.0          # pods down as wheels: parked, not hovering
		car._pose_pods(0.0)
	car.reset_physics_interpolation()
	if island != null and car.has_meta("mats"):
		island._light_materials(car.get_meta("mats"), car.global_position, 26.0, 48)
	Game.message.emit("%s delivered to %s." % [car.title, where])
	return true
