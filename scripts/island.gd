extends Node3D
## The island around Tallow Ward. The ward keeps its own hand-detailed four by
## four blocks; this script lays out everything else on the same 28 m street
## lattice: coast, sea, three kinds of district, landmarks, street lamps and
## air traffic.
##
## Scale rules that differ from the ward:
## - All scenery is merged into one mesh per material per chunk (3 x 3 blocks),
##   with one collision body per chunk.
## - Lights are local. Each chunk's materials get only the lights near that
##   chunk (up to the shader's MAX_LIGHTS), so the island can hold any number.
##   The vehicle being driven is re-lit from the same pool as it moves.

const Sea := preload("res://scripts/sea.gd")
const Tex := preload("res://scripts/textures.gd")
const Facades := preload("res://scripts/facades.gd")
const Stalls := preload("res://scripts/stalls.gd")
const Upper := preload("res://scripts/upper.gd")
const Avenues := preload("res://scripts/avenues.gd")
const GroundFloor := preload("res://scripts/groundfloor.gd")
const Boulevards := preload("res://scripts/boulevards.gd")
const FacadeKit := preload("res://scripts/facade_kit.gd")
const StreetKit := preload("res://scripts/street_kit.gd")
const DecoKit := preload("res://scripts/deco_kit.gd")
const RoofKit := preload("res://scripts/roof_kit.gd")
const RoofPass := preload("res://scripts/roof_pass.gd")
const DeckFronts := preload("res://scripts/deck_fronts.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const TrafficMesh := preload("res://scripts/traffic_mesh.gd")

const LO := -6               # first and last lattice cell on each axis
const HI := 11
const LOW_FOOT := 0.6        # a road deck lower than this over the seawall is a slip road's level foot (`_coast_edges`)
const CHUNK := 3             # cells per chunk side
const CORE := Vector2(6.4, 6.0)     # lattice position of the downtown core
const SPIRE := Vector2i(6, 6)       # the megatower's block
const ZIGGURAT := Vector2i(-2, 5)   # the stepped arcology's block
const HOME := Vector2i(9, 5)        # Harbour Tower, with the player's penthouse on top (home.gd)
const AIRSPACE := 3000.0     # how far from the island centre vehicles may go: the Heights, the new districts (expansion/plan.gd) and beyond
const SEA_Y := -0.45

var w                        # the world
var rng := RandomNumberGenerator.new()
var centre := Vector3.ZERO   # middle of the island
var sea: Node3D               # the water (sea.gd): height_at, normal_at, shore_dist, ripple
var land := {}               # Vector2i -> true
var zone := {}               # Vector2i -> "ward", "core", "mid" or "dock"
var defs := {}               # material key -> {"tex", "emission", "tint"}
var by_zone := {"core": [], "mid": [], "dock": []}   # facade keys per district
var chunks := {}             # Vector2i -> {"batches", "mats", "body", "centre"}
var lights_pos: Array[Vector3] = []
var lights_col: Array[Vector3] = []
var traffic: MultiMesh          # air traffic's bodies
var traffic_lamps: MultiMesh    # and their lamps (self-lit, tinted per craft)
var craft: Array = []        # air traffic: [start, direction, speed, phase, span]
var clock := 0.0
var relight := 0.0
var warned := 0.0
var safe_vehicle = null           # the driven ground vehicle, and the last place it was safely on a road
var safe_spot := Transform3D()
var soaked := 0.0                  # how long it has been in the water
var stalls := Stalls.new()   # night markets and pavement stalls (stalls.gd)
var upper := Upper.new()     # the Crown's raised street level (upper.gd)
var iron := []               # street ironwork drawn: [position, "grate" | "manhole", cell] (vfx_steam.gd steams some)
var avenues := Avenues.new() # the boulevard, roundabout, crescent and plaza cut across the grid (avenues.gd)
var towers: Array = []       # downtown tower parts as they are built: {"kind", "box": AABB} (see _mark)
var roof_items: Array = []   # AABBs of what _roof stood on each roof (roof_kit.gd keeps clear of them)
var containers: Array = []        # every dock container built (AABB): homes.gd puts no door in one
var sink := Callable()       # while set, _batch takes its surfaces from here (upper.gd's own light patches)
var gf := GroundFloor.new()  # ground floors: buildings are noted as they go up, dressed at the end (groundfloor.gd)
var blvd := Boulevards.new() # the widened streets: blocks beside them are squeezed as they are built (boulevards.gd)


func build(world) -> void:
	w = world
	rng.seed = 60606
	gf.setup(self)
	centre = Vector3(w.block_centre(0) + 2.5 * w.PITCH, 0.0, w.block_centre(0) + 2.5 * w.PITCH)
	_plan()
	_materials()
	stalls.plan(self)
	upper.plan(self)
	avenues.plan(self)
	blvd.plan(self)
	_sea()
	blvd.on = true
	for i in range(LO, HI + 1):
		for j in range(LO, HI + 1):
			var cell := Vector2i(i, j)
			if not land.has(cell):
				continue
			_coast(cell)
			if zone[cell] == "ward":
				continue
			if avenues.owns(cell):
				avenues.build_cell(cell)
				continue
			_ground(cell)
			if cell == SPIRE:
				_spire(cell)
			elif cell == ZIGGURAT:
				_ziggurat(cell)
			elif cell == HOME:
				_home_tower(cell)
			elif stalls.markets.has(cell):
				stalls.market(cell)
			elif blvd.open_lots.has(cell):
				_discard(_block.bind(cell))     # a pocket park or a coin car park (boulevards.gd); same numbers drawn
			else:
				_block(cell)
	stalls.dress()
	blvd.build()          # also ends the squeeze (blvd.on = false)
	_courier_points()
	avenues.finish()
	upper.build()
	gf.dress()
	DeckFronts.new().build(self)  # ground floors on the Crown's deck (y = 12) where tower walls meet it
	FacadeKit.new().build(self)   # balconies, AC units, sign stacks, ledges on the ordinary blocks' street faces
	blvd.downtown.facades()       # string courses and mullion fins on downtown's towers along the avenues
	StreetKit.new().build(self)   # utility poles and wires, vending machines in the gaps, traffic mirrors
	DecoKit.new().build(self)     # art-deco crowns on downtown's towers
	RoofKit.new().build(self)     # stair huts, guard rails, water tanks and condensers on the ordinary blocks' roofs
	RoofPass.new().build(self)    # downtown's setback roofs: parapets, cradle track, plant, fans
	_commit()
	_air_traffic()


func _process(delta: float) -> void:
	clock += delta
	for n in craft.size():
		var c: Array = craft[n]
		var p: Vector3 = c[0] + c[1] * fposmod(clock * c[2] + c[3], c[4])
		var xf := Transform3D(Basis.looking_at(c[1], Vector3.UP), p)
		traffic.set_instance_transform(n, xf)
		traffic_lamps.set_instance_transform(n, xf)

	var player: Node3D = w.player
	if player == null:
		return
	warned = maxf(0.0, warned - delta)
	var vehicle = player.vehicle
	if vehicle != null:
		# Keep vehicles inside the airspace around the island.
		var off: Vector3 = vehicle.global_position - centre
		off.y = 0.0
		if off.length() > AIRSPACE:
			vehicle.global_position -= off.normalized() * (off.length() - AIRSPACE)
			if warned <= 0.0:
				warned = 6.0
				Game.message.emit("Airspace limit. Turn back toward the island.")
		relight -= delta
		if relight <= 0.0 and vehicle.has_meta("mats"):
			relight = 0.25
			_light_materials(vehicle.get_meta("mats"), vehicle.global_position, 26.0, 48)
		_rescue_vehicle(vehicle, delta)
		return
	relight -= delta
	if relight <= 0.0 and player.has_meta("mats"):
		relight = 0.25
		_light_materials(player.get_meta("mats"), player.global_position, 26.0, 48)
	# On foot in the sea (a fall from the landing pad, say): back home, unless a
	# vehicle is right there to climb back into.
	var p: Vector3 = player.global_position
	if p.y < -6.0 or (p.y < 0.2 and not w.on_ground_area(p) and player.is_on_floor()):
		for car in w.cars:
			if car.global_position.distance_to(p) < 7.0:
				return
		w.teleport(w.home_arrival, -PI / 2.0)
		Game.message.emit("Somebody fished you out of the harbour and sent you home.")


## A ground vehicle that ends up in the sea (over a barrier, say) is put back
## where it was last safely on a street or a road deck, after a moment.
## Aircraft are left alone: they can lift off the water.
func _rescue_vehicle(vehicle, delta: float) -> void:
	if vehicle.flyer or vehicle.get("boat") == true or vehicle.get("hovering") == true:   # boats (boat_drive.gd) belong on the water; a hovering road car flies
		return
	var p: Vector3 = vehicle.global_position
	var on_land: bool = w.on_ground_area(p)
	if vehicle != safe_vehicle:
		safe_vehicle = vehicle
		safe_spot = vehicle.global_transform
		soaked = 0.0
	if vehicle.is_on_floor() and w.safe_ground(p):
		safe_spot = vehicle.global_transform
	if on_land or p.y >= 0.5:
		soaked = 0.0
		return
	soaked += delta
	if soaked < 1.5:
		return
	soaked = 0.0
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, safe_spot.basis.get_euler().y), safe_spot.origin + Vector3(0, 0.2, 0))
	vehicle.speed = 0.0
	vehicle.vel = Vector3.ZERO
	vehicle.velocity = Vector3.ZERO
	vehicle.sliding = false
	vehicle.slip = 0.0
	vehicle.drift_points = 0.0
	vehicle.reset_physics_interpolation()
	Game.message.emit("A salvage drone hauled the %s out of the sea." % vehicle.title)


# --- layout ---------------------------------------------------------------------

func _centre_of(cell: Vector2i) -> Vector3:
	return Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))


func _is_ward(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < w.GRID and cell.y >= 0 and cell.y < w.GRID


func _plan() -> void:
	# An uneven oval with a bite out of it: land where a wobbly radius is under 1.
	for i in range(LO, HI + 1):
		for j in range(LO, HI + 1):
			var dx := (float(i) - 2.5) / 8.4
			var dz := (float(j) - 2.5) / 7.6
			var wobble := 0.11 * sin(i * 1.3 + 0.7) * cos(j * 0.9 + 2.1) + 0.07 * sin((i + j) * 0.8 + 4.0)
			var r := sqrt(dx * dx + dz * dz) + wobble
			var bay := Vector2(float(i) - 10.5, float(j) + 2.0).length() < 3.2   # the harbour mouth
			var near_ward: bool = i >= -1 and i <= w.GRID and j >= -1 and j <= w.GRID
			if (r < 1.0 and not bay) or near_ward or Vector2i(i, j) == HOME:
				land[Vector2i(i, j)] = true
	for cell in land:
		if _is_ward(cell):
			zone[cell] = "ward"
		elif (Vector2(cell) - CORE).length() < 3.0:
			zone[cell] = "core"
		elif _coast_distance(cell) <= 1 and float(cell.x) + float(cell.y) * 0.4 < 1.0:
			zone[cell] = "dock"
		else:
			zone[cell] = "mid"


func _coast_distance(cell: Vector2i) -> int:
	for d in 3:
		for a in range(-d, d + 1):
			for b in range(-d, d + 1):
				if not land.has(cell + Vector2i(a, b)):
					return d - 1
	return 3


# --- materials and batches --------------------------------------------------------

func _def(key: String, tex: Texture2D, emission := 0.0, tint := Color.WHITE) -> void:
	defs[key] = {"tex": tex, "emission": emission, "tint": tint}


func _materials() -> void:
	var frng := RandomNumberGenerator.new()
	frng.seed = 77
	var n := 0
	for f in Facades.all(frng):
		var key := "facade%d" % n
		n += 1
		_def(key, f["tex"])
		for z in f["zones"]:
			by_zone[z].append(key)
		if f["name"] == "Screen wall":
			defs["screens"] = defs[key]
			by_zone["core"].erase(key)    # used for billboards, not whole towers
	_def("road", w.tex_road)
	_def("paving", w.tex_paving)
	if Tex.Hd.size() > 0:
		_def("road_grate", Tex.Hd.cached("grate"))
		_def("road_manhole", Tex.Hd.cached("manhole"))
	# The palette (30 Nov 2026): muted colours, every plain material worn at 512 (textures_hd.gd GRIT). The
	# painters still draw from `rng` in the same order; only colours changed.
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile)
	var roof_old: Texture2D = Tex.roof(rng)   # painted for its draws; the roof pass (1 Dec) uses the 512 membrane
	_def("roof", Tex.Hd.cached("roof") if Tex.Hd.size() > 0 else G.call(roof_old, "ground"))
	_def("concrete", G.call(Tex.noise(rng, Color(0.36, 0.355, 0.345), 0.05), "wall"))
	_def("metal", G.call(Tex.noise(rng, Color(0.10, 0.10, 0.11)), "metal"))
	_def("rust", G.call(Tex.noise(rng, Color(0.32, 0.18, 0.11), 0.06), "metal"))
	_def("marking", G.call(Tex.noise(rng, Color(0.42, 0.42, 0.38), 0.08), "ground"))
	_def("crane", G.call(Tex.noise(rng, Color(0.5, 0.4, 0.17), 0.05), "paint"))
	_def("lamp", Tex.noise(rng, Color(1.0, 0.78, 0.5), 0.0), 1.0)
	_def("lamp_cool", Tex.noise(rng, Color(0.6, 0.9, 1.0), 0.0), 1.0)
	_def("beacon", Tex.noise(rng, Color(1.0, 0.12, 0.1), 0.0), 1.0)
	# The boxes are shipping containers (here, the Saltflats, Kiln's yards): since 30 Nov a 512 px container side in
	# muted paint (textures_hd.gd `container`); the old casing painter still runs for its random numbers.
	var boxes := [Color(0.36, 0.17, 0.13), Color(0.17, 0.24, 0.29), Color(0.44, 0.37, 0.18), Color(0.2, 0.26, 0.2)]
	for i in 4:
		var casing: Texture2D = Tex.panel(rng, boxes[i], Color(0.1, 0.1, 0.12))
		_def("box%d" % i, Tex.Hd.cached("container", [boxes[i]]) if Tex.Hd.size() > 0 else casing)
	for i in w.NEON.size():
		_def("neon%d" % i, Tex.noise(rng, (w.NEON[i] as Color).darkened(0.25), 0.0), 1.0)
		_def("sign%d" % i, w.sign_tex[i % w.sign_tex.size()], 1.0, w.NEON[i])
	# Edge stripes where neon lines used to run along the raised roads and decks (roads.gd, kiln_decks.gd): a dull
	# reflective paint, a faint memory of the route's colour, lit only by the lamps. Own RNG: draws nothing from `rng`.
	var srng := RandomNumberGenerator.new()
	srng.seed = 30112026
	for i in w.NEON.size():
		var c: Color = (w.NEON[i] as Color).lerp(Color(0.62, 0.6, 0.56), 0.78)
		_def("road_stripe%d" % i, G.call(Tex.noise(srng, c, 0.04), "paint"))
	# The neon clean-up (30 Nov): tubes on towers. A dead tube is a grimy grey sleeve; a white tube is a dim cold
	# fluorescent; "neon_dim<n>" is an accent tube at about half the old glow. Own RNG again: nothing from `rng`.
	var trng := RandomNumberGenerator.new()
	trng.seed = 30112027
	_def("tube_dead", G.call(Tex.noise(trng, Color(0.2, 0.2, 0.2), 0.04), "metal"))
	_def("tube_white", Tex.noise(trng, Color(0.46, 0.48, 0.5), 0.0), 1.0)
	for i in w.NEON.size():
		_def("neon_dim%d" % i, Tex.noise(trng, (w.NEON[i] as Color).darkened(0.65), 0.0), 1.0)
	# The LED walls (2 Dec 2026, detail round 2): one ad per billboard face, lit, half-failed or dark. No RNG here.
	for v in SCREEN_LIT:
		_def("screen_l%d" % v, Tex.Hd.cached("led_wall", [v, 0, false]))
	for v in SCREEN_HALF:
		_def("screen_h%d" % v, Tex.Hd.cached("led_wall", [v, 1, false]))
	for v in SCREEN_DARK:
		_def("screen_d%d" % v, Tex.Hd.cached("led_wall", [v, 2, false]))
	_def("screen_sq0", Tex.Hd.cached("led_wall", [1, 0, true]))
	_def("screen_sq1", Tex.Hd.cached("led_wall", [6, 1, true]))
	_def("screen_frame", G.call(Tex.noise(trng, Color(0.09, 0.09, 0.1), 0.04), "metal"))
	# The roof pass (1 Dec 2026): skylight glazing and the parapets' coping. Own RNG: nothing from `rng`.
	var rrng := RandomNumberGenerator.new()
	rrng.seed = 1122026
	for warm in [true, false]:
		var fallback := Tex.noise(rrng, Color(0.6, 0.46, 0.3) if warm else Color(0.42, 0.5, 0.54), 0.0)
		_def("rf_sky_warm" if warm else "rf_sky_cool", Tex.Hd.cached("skylight", [warm]) if Tex.Hd.size() > 0 else fallback)
	_def("rf_coping", G.call(Tex.noise(rrng, Color(0.37, 0.36, 0.34), 0.04), "wall"))


func _chunk(p: Vector3) -> Dictionary:
	var ci := int(floor((p.x - w.block_centre(LO) + w.PITCH / 2.0) / (w.PITCH * CHUNK)))
	var cj := int(floor((p.z - w.block_centre(LO) + w.PITCH / 2.0) / (w.PITCH * CHUNK)))
	var id := Vector2i(ci, cj)
	if not chunks.has(id):
		var body := StaticBody3D.new()
		add_child(body)
		var base: float = w.block_centre(LO) - w.PITCH / 2.0 + w.PITCH * CHUNK / 2.0
		chunks[id] = {"batches": {}, "mats": [], "body": body,
			"centre": Vector3(base + ci * w.PITCH * CHUNK, 0.0, base + cj * w.PITCH * CHUNK)}
	return chunks[id]


func _batch(key: String, p: Vector3) -> SurfaceTool:
	if sink.is_valid():
		return sink.call(key, p)
	var c := _chunk(p)
	if not c["batches"].has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		c["batches"][key] = st
	return c["batches"][key]


## Grid lines across a span: fine where the player can get close, coarse above.
func _cuts(from: float, to: float, vertical: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array([from])
	var at := from
	while true:
		var step := 4.0
		if vertical:
			step = 2.0 if at < 8.0 else (4.0 if at < 16.0 else 14.0)
		at += step
		if at >= to - step * 0.3:
			break
		out.append(at)
	out.append(to)
	return out


## An axis-aligned box in the batch for `key`. The texture repeats every `tile`
## metres (0 stretches it over each face) and storeys line up with the ground.
## `top` gives the roof its own material. The underside is never drawn.
## LOWLIGHT_BOX_NEAR="x,z,r" prints every box drawn within r of (x, z) (finding what a picture shows).
var _box_log: PackedFloat64Array = OS.get_environment("LOWLIGHT_BOX_NEAR").split_floats(",") if OS.get_environment("LOWLIGHT_BOX_NEAR") != "" else PackedFloat64Array()


func _near_log(pos: Vector3) -> bool:
	for i in range(0, _box_log.size() - 2, 3):
		if Vector2(pos.x - _box_log[i], pos.z - _box_log[i + 1]).length() < _box_log[i + 2]:
			return true
	return false


func _box(key: String, pos: Vector3, size: Vector3, tile := 5.0, collide := false, top := "") -> bool:
	if blvd.on:
		var fitted := blvd.fit(pos, size)
		if fitted.is_empty():
			return false
		pos = fitted[0]
		size = fitted[1]
	if _box_log.size() >= 3 and _near_log(pos):
		print("BOX ", key, " ", pos, " ", size, " tile ", tile)
	if _box_log.size() == 1 and size.y < 0.8 and size.x * size.z > 3.0 and tile == 0.0:
		print("FLATLIT ", key, " ", pos, " ", size)
	var half := size / 2.0
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			if axis == 1 and sgn < 0.0:
				continue
			var st := _batch(top if (axis == 1 and top != "") else key, pos)
			var n := Vector3.ZERO
			n[axis] = sgn
			var ua := 2 if axis == 0 else 0
			var va := 2 if axis == 1 else 1
			var us := _cuts(pos[ua] - half[ua], pos[ua] + half[ua], false)
			var vs := _cuts(pos[va] - half[va], pos[va] + half[va], va == 1)
			for a in us.size() - 1:
				for b in vs.size() - 1:
					var quad: Array[Vector3] = []
					var uvs: Array[Vector2] = []
					for c in [[a, b], [a + 1, b], [a + 1, b + 1], [a, b + 1]]:
						var p := pos + n * half[axis]
						p[ua] = us[c[0]]
						p[va] = vs[c[1]]
						quad.append(p)
						if tile > 0.0:
							uvs.append(Vector2(p[ua] / tile, -p[va] / tile))
						else:
							uvs.append(Vector2((p[ua] - pos[ua]) / size[ua] + 0.5, 0.5 - (p[va] - pos[va]) / size[va]))
					for t in [[0, 1, 2], [0, 2, 3]]:
						var order: Array = t
						if (quad[t[1]] - quad[t[0]]).cross(quad[t[2]] - quad[t[0]]).dot(n) > 0.0:
							order = [t[0], t[2], t[1]]
						for i in order:
							st.set_normal(n)
							st.set_uv(uvs[i])
							st.add_vertex(quad[i])
	if collide:
		var was: bool = blvd.on
		blvd.on = false        # already fitted
		_solid(pos, size)
		blvd.on = was
	return true


func _solid(pos: Vector3, size: Vector3) -> void:
	if blvd.on:
		var fitted := blvd.fit(pos, size, true)
		if fitted.is_empty():
			return
		pos = fitted[0]
		size = fitted[1]
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	_chunk(pos)["body"].add_child(cs)


func _light(pos: Vector3, col: Color, strength := 1.0) -> void:
	if blvd.on:
		pos = blvd.fit_light(pos)
		if is_nan(pos.x):
			return
	lights_pos.append(pos)
	lights_col.append(Vector3(col.r, col.g, col.b) * strength)


## Gives materials the lights nearest to `at`, from the island's and the ward's.
func _light_materials(mats: Array, at: Vector3, reach: float, most: int) -> void:
	var found: Array = []
	for i in lights_pos.size():
		var d := Vector2(lights_pos[i].x - at.x, lights_pos[i].z - at.z).length()
		if d < reach:
			found.append([d, lights_pos[i], lights_col[i]])
	for i in w.light_pos.size():
		var d := Vector2(w.light_pos[i].x - at.x, w.light_pos[i].z - at.z).length()
		if d < reach:
			found.append([d, w.light_pos[i], w.light_col[i]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	for i in w.MAX_LIGHTS:
		p.append(found[i][1] if i < found.size() else Vector3.ZERO)
		c.append(found[i][2] if i < found.size() else Vector3.ZERO)
	for m in mats:
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		m.set_shader_parameter("light_count", mini(found.size(), most))


func _commit() -> void:
	for id in chunks:
		var c: Dictionary = chunks[id]
		for key in c["batches"]:
			var d: Dictionary = defs[key]
			var m := ShaderMaterial.new()
			m.shader = w.SHADER
			m.set_shader_parameter("albedo_tex", d["tex"])
			m.set_shader_parameter("tint", d["tint"])
			m.set_shader_parameter("emission", d["emission"])
			m.set_shader_parameter("fog_color", w.FOG)
			var mi := MeshInstance3D.new()
			mi.mesh = c["batches"][key].commit()
			mi.material_override = m
			mi.set_meta("key", key)        # for layout dumps: which material a batch is
			add_child(mi)
			c["mats"].append(m)
		_light_materials(c["mats"], c["centre"], w.PITCH * CHUNK * 0.71 + 20.0, w.MAX_LIGHTS)


# --- sea and coast ----------------------------------------------------------------

func _sea() -> void:
	# The water itself is sea.gd (its own mesh, shader and baked maps). The old scrolling texture is still painted
	# and dropped: its random numbers are shared with the city.
	Tex.water(rng)
	sea = Sea.new()
	sea.name = "Sea"
	add_child(sea)
	sea.setup(w)
	# The sea bed sits just under the surface, so the hover car can set down on the water.
	var shape := BoxShape3D.new()
	shape.size = Vector3(AIRSPACE * 2.0 + 400.0, 1.0, AIRSPACE * 2.0 + 400.0)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = centre + Vector3(0, SEA_Y - 0.75, 0)
	body.add_child(cs)
	add_child(body)


## Seawall along every edge of a land cell that faces water. Built outside the boulevards' squeeze: an ordinary
## block's sea edge is a waterfront street now (boulevards.gd `waterfront`), and the squeeze would drop the wall that
## stands on its line; its dock cranes stand back on the new pavement (road audit round 2). No draws added or moved.
func _coast(cell: Vector2i) -> void:
	var was: bool = blvd.on
	blvd.on = false
	_coast_edges(cell)
	blvd.on = was


func _coast_edges(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var h: float = w.PITCH / 2.0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if land.has(cell + d):
			continue
		var mid := c + Vector3(d.x, 0, d.y) * (h - 0.4)
		var size := Vector3(0.8, 2.4, w.PITCH) if d.x != 0 else Vector3(w.PITCH, 2.4, 0.8)
		# Where a slip road's foot runs out level with the street (roads.gd `foot_flat`, road audit round 3) the wall
		# is left out under it: the waterfront crosses the foot at street level and the deck starts at the line.
		var low: Vector2 = w.roads.wall_gap(mid, size, LOW_FOOT) if w.roads != null else Vector2.ZERO
		var along := Vector3(0, 0, 1) if d.x != 0 else Vector3(1, 0, 0)
		for piece in _wall_pieces(low):
			var at: Vector3 = mid + along * (piece.x + piece.y) / 2.0
			var span: float = piece.y - piece.x
			_box("concrete", at + Vector3(0, -0.3, 0), Vector3(0.8, 2.4, span) if d.x != 0 else Vector3(span, 2.4, 0.8), 2.0)
			# A dull reflective stripe along the top (a glowing line until 30 Nov).
			_box("road_stripe1", at + Vector3(0, 0.94, 0), Vector3(0.3, 0.08, span) if d.x != 0 else Vector3(span, 0.08, 0.3), 0.0)
		_wall_solid(mid, size, low)
		for s in [-9.0, 0.0, 9.0]:
			if low.y > low.x and s > low.x - 0.3 and s < low.y + 0.3:
				continue
			var p := mid + (Vector3(0, 1.05, s) if d.x != 0 else Vector3(s, 1.05, 0))
			_box("lamp" if s == 0.0 else "metal", p, Vector3(0.3, 0.3, 0.3), 0.0)   # one small sodium lamp per cell edge
		if zone[cell] == "dock" and rng.randf() < 0.7:
			var out := c + Vector3(d.x, 0, d.y) * (h + 11.0)
			out += Vector3(0, 0, rng.randf_range(-7.0, 7.0)) if d.x != 0 else Vector3(rng.randf_range(-7.0, 7.0), 0, 0)
			# No pier under a slip road's level foot (round 3: the deck runs out a few cm over the water there, and
			# the pier's top stood through it); its numbers are drawn all the same.
			if not _low_deck_over(out, Vector3(d.x, 0, d.y)):
				_box("concrete", out + Vector3(0, -0.1, 0), Vector3(22.0, 1.0, 4.0) if d.x != 0 else Vector3(4.0, 1.0, 22.0), 2.0, true)
				# A pier-head bollard with a small green harbour light on it (it was a glowing green post).
				var head := out + Vector3(d.x, 0, d.y) * 10.5
				_box("metal", head + Vector3(0, 0.65, 0), Vector3(0.32, 0.5, 0.32), 1.0)
				_box("neon_dim4", head + Vector3(0, 1.0, 0), Vector3(0.18, 0.2, 0.18), 0.0)
			if rng.randf() < 0.6:
				_crane(c + Vector3(d.x, 0, d.y) * (h - (9.0 if blvd.on_waterfront(cell, d) else 5.0)), d)


## True if a road deck lower than 1.6 m (its underside would meet the pier's top) passes over a pier centred at
## `out`, running 11 m either way along `d` and 2 m across.
func _low_deck_over(out: Vector3, d: Vector3) -> bool:
	if w.roads == null:
		return false
	var side := Vector3(d.z, 0, d.x)
	for i in 12:
		for j in [-1.0, 0.0, 1.0]:
			var p: Vector3 = out + d * (-11.0 + 2.0 * float(i)) + side * 2.0 * float(j)
			var y: float = w.roads.deck_height(p, 0.5)
			if not is_nan(y) and y < 1.6:
				return true
	return false


## The seawall's collision: taller than it looks, so nothing on the ground goes
## over the edge, except where a slip road (roads.gd) climbs out over it. There
## the wall is solid only as high as it is drawn, under the road deck.
func _wall_solid(mid: Vector3, size: Vector3, low := Vector2.ZERO) -> void:
	var gap := Vector2.ZERO
	if w.roads != null:
		gap = w.roads.wall_gap(mid, size, 6.5)
	if gap.y <= gap.x:
		_solid(mid + Vector3(0, 2.0, 0), Vector3(size.x, 6.0, size.z))
		return
	var along := Vector3(1, 0, 0) if size.x > size.z else Vector3(0, 0, 1)
	var length := maxf(size.x, size.z)
	var thick := minf(size.x, size.z)
	for piece in [Vector2(-length / 2.0, gap.x), Vector2(gap.y, length / 2.0)]:
		if piece.y - piece.x > 0.05:
			var span: float = piece.y - piece.x
			var centre: Vector3 = mid + along * (piece.x + piece.y) / 2.0 + Vector3(0, 2.0, 0)
			_solid(centre, along * span + Vector3(thick, 6.0, thick) - along * thick)
	# Under the deck the wall is solid as high as it is drawn; where a level foot crosses (`low`) not at all.
	for piece in _wall_pieces(low, gap):
		var span: float = piece.y - piece.x
		_solid(mid + along * (piece.x + piece.y) / 2.0 + Vector3(0, -0.3, 0), along * span + Vector3(thick, 2.4, thick) - along * thick)


## The stretches of a seawall edge (offsets along it from its middle, within `span`) outside `gap`.
func _wall_pieces(gap: Vector2, span := Vector2(-INF, INF)) -> Array:
	var half: float = w.PITCH / 2.0
	var a := maxf(-half, span.x)
	var b := minf(half, span.y)
	if gap.y <= gap.x:
		return [Vector2(a, b)] if b - a > 0.05 else []
	var out := []
	for piece in [Vector2(a, minf(b, gap.x)), Vector2(maxf(a, gap.y), b)]:
		if piece.y - piece.x > 0.05:
			out.append(piece)
	return out


func _crane(at: Vector3, d: Vector2i) -> void:
	var across := Vector3(d.y, 0, d.x)        # along the quay
	var out := Vector3(d.x, 0, d.y)           # toward the water
	for s in [-4.0, 4.0]:
		_box("crane", at + across * s + Vector3(0, 10.0, 0), Vector3(1.0, 20.0, 1.0), 2.0, true)
	_box("crane", at + Vector3(0, 20.6, 0), Vector3(9.0, 1.2, 1.4) if d.x == 0 else Vector3(1.4, 1.2, 9.0), 2.0)
	var boom := Vector3(26.0, 1.4, 1.6) if d.x != 0 else Vector3(1.6, 1.4, 26.0)
	_box("crane", at + out * 8.0 + Vector3(0, 22.0, 0), boom, 2.0)
	_box("metal", at + out * 3.0 + Vector3(0, 19.6, 0), Vector3(2.4, 2.2, 2.4), 2.0)
	_box("beacon", at + out * 20.5 + Vector3(0, 23.0, 0), Vector3(0.5, 0.5, 0.5), 0.0)
	_box("lamp", at + out * 3.0 + Vector3(0, 18.4, 0), Vector3(1.2, 0.15, 1.2), 0.0)


func _ground(cell: Vector2i) -> void:
	_street_surface(cell)
	_street_dressing(cell)


## The road surface over the whole cell, and the cell's ground collision.
func _street_surface(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var h: float = w.PITCH / 2.0
	var steps := 10
	for a in steps:
		for b in steps:
			var x0: float = c.x - h + a * w.PITCH / steps
			var z0: float = c.z - h + b * w.PITCH / steps
			var x1: float = x0 + w.PITCH / steps
			var z1: float = z0 + w.PITCH / steps
			# Under the Crown's raised streets the road is the wet floor of the under-city.
			var st := _batch("road_wet" if upper.raised(Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0)) else "road", c)
			for p in [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(p.x / 4.0, p.z / 4.0))
				st.add_vertex(p)
	_solid(c + Vector3(0, -0.5, 0), Vector3(w.PITCH, 1.0, w.PITCH))
	_street_iron(cell)


## A gully grate by the kerb and, on most streets, a manhole in the lane, on the two streets
## this cell owns. Placed from a hash of the cell, not the RNG, so nothing else moves.
func _street_iron(cell: Vector2i) -> void:
	if not defs.has("road_grate"):
		return
	var c := _centre_of(cell)
	for street in 2:
		var roll: int = absi(hash(Vector3i(cell.x, cell.y, street)))
		var along := -9.0 + float(roll % 181) / 10.0
		var spots := [[Vector2(10.85, along), "road_grate", 0.9]]
		if (roll / 181) % 4 != 0:
			spots.append([Vector2(12.1, -9.0 + float((roll / 724) % 181) / 10.0), "road_manhole", 1.25])
		for spot in spots:
			var at: Vector2 = spot[0]
			var p := Vector3(at.x, 0.008, at.y) if street == 0 else Vector3(at.y, 0.008, at.x)
			if not _box(spot[1], c + p, Vector3(spot[2], 0.016, spot[2]), 0.0):
				continue      # a boulevard took that stretch of street
			iron.append([c + p, "grate" if spot[1] == "road_grate" else "manhole", cell])


## The block's pavement, the lane dashes down its two streets, its kerb line and lamps.
func _street_dressing(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var h: float = w.PITCH / 2.0
	_box("paving", c + Vector3(0, 0.03, 0), Vector3(w.BLOCK, 0.06, w.BLOCK), 4.0)
	# Lane dashes down the two streets this cell owns.
	for k in 5:
		var s := -11.2 + k * 5.6
		_box("marking", c + Vector3(h, 0.012, s), Vector3(0.16, 0.02, 1.6), 1.0)
		_box("marking", c + Vector3(s, 0.012, h), Vector3(1.6, 0.02, 0.16), 1.0)
	# A kerb stripe round the block: dull reflective paint (since 30 Nov; it was a glowing line), a memory of
	# each district's colour.
	var kerb: String = {"core": "road_stripe1", "mid": "road_stripe2", "dock": "road_stripe4"}[zone[cell]]
	for s in [-1.0, 1.0]:
		_box(kerb, c + Vector3(s * 10.1, 0.05, 0), Vector3(0.2, 0.08, 20.4), 0.0)
		_box(kerb, c + Vector3(0, 0.05, s * 10.1), Vector3(20.0, 0.08, 0.2), 0.0)
	# A street lamp on each side of the block, so the streets read as lit from above.
	var cool: bool = zone[cell] == "core"
	for side in 4:
		var s := 1.0 if side < 2 else -1.0
		var along := rng.randf_range(-7.0, 7.0)
		var out := Vector3(s, 0, 0) if side % 2 == 0 else Vector3(0, 0, s)
		var foot := c + out * 9.3 + (Vector3(0, 0, along) if side % 2 == 0 else Vector3(along, 0, 0))
		if w.roads.blocks_street(foot + out * 1.0):
			# A ramp passes low beside it and the lamp head would poke through its deck:
			# leave the lamp out but keep its light, which the pavement props steer round.
			_light(foot + out * 1.6 + Vector3(0, 4.2, 0), Color(0.6, 0.9, 1.0) if cool else Color(1.0, 0.78, 0.5), 0.75)
			continue
		_box("metal", foot + Vector3(0, 2.5, 0), Vector3(0.14, 5.0, 0.14), 1.0)
		_box("metal", foot + out * 0.5 + Vector3(0, 4.95, 0), Vector3(1.0, 0.1, 0.12) if side % 2 == 0 else Vector3(0.12, 0.1, 1.0), 1.0)
		_box("lamp_cool" if cool else "lamp", foot + out * 1.0 + Vector3(0, 4.84, 0), Vector3(0.6, 0.14, 0.6), 0.0)
		_light(foot + out * 1.6 + Vector3(0, 4.2, 0), Color(0.6, 0.9, 1.0) if cool else Color(1.0, 0.78, 0.5), 0.75)


# --- districts ----------------------------------------------------------------------

func _pick(z: String) -> String:
	var list: Array = by_zone[z]
	return list[rng.randi() % list.size()]


## A street-level neon sign on one outward face of a building, sometimes with a light.
func _sign(x: float, z: float, wd: float, dp: float, a: float, b: float) -> void:
	var i: int = rng.randi() % w.NEON.size()
	var sw := rng.randf_range(3.0, 5.5)
	var sh := rng.randf_range(1.0, 1.9)
	var y := rng.randf_range(3.2, 7.0)
	var p: Vector3
	if rng.randf() < 0.5:
		p = Vector3(x + a * (wd / 2.0 + 0.12), y, z)
		_box("sign%d" % i, p, Vector3(0.2, sh, sw), 0.0)
		gf.avoid(p, Vector3(0.2, sh, sw))
		p.x += a * 1.5
	else:
		p = Vector3(x, y, z + b * (dp / 2.0 + 0.12))
		_box("sign%d" % i, p, Vector3(sw, sh, 0.2), 0.0)
		gf.avoid(p, Vector3(sw, sh, 0.2))
		p.z += b * 1.5
	if rng.randf() < 0.45:
		_light(p, w.NEON[i], 1.3)


func _beacon(top: Vector3) -> void:
	var mast := rng.randf_range(3.0, 9.0)
	_box("metal", top + Vector3(0, mast / 2.0, 0), Vector3(0.2, mast, 0.2), 1.0)
	_box("beacon", top + Vector3(0, mast + 0.25, 0), Vector3(0.5, 0.5, 0.5), 0.0)


func _mid_block(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var lot: float = w.BLOCK / 2.0 - w.INSET
	if rng.randf() < 0.22:
		# Two long slabs instead of four towers.
		for s in [-1.0, 1.0]:
			var drawn := rng.randf_range(18.0, 52.0)
			var h := minf(drawn, _mid_cap(cell, lot * 2.0, 7.8))
			var key := _pick("mid")
			var pos := Vector3(c.x, h / 2.0, c.z + s * (lot - 3.9))
			_box(key, pos, Vector3(lot * 2.0, h, 7.8), 5.0, true, "roof")
			gf.note(pos, Vector3(lot * 2.0, h, 7.8), "mid")
			_roof(Vector3(pos.x, h, pos.z), lot * 2.0, 7.8)
			_sign(pos.x, pos.z, lot * 2.0, 7.8, s, s)
			if drawn > 40.0:
				if h > 40.0:
					_beacon(Vector3(pos.x, h, pos.z))
				else:
					rng.randf_range(3.0, 9.0)      # the beacon's draw: capped below a beacon's height, nothing else moves
		return
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			if rng.randf() < 0.08:
				_infill(cell, c, a, b, lot)      # was an empty lot (bare paving); built without random numbers
				continue
			var wd := rng.randf_range(6.8, 8.4)
			var dp := rng.randf_range(6.8, 8.4)
			var drawn := rng.randf_range(10.0, 38.0)
			if rng.randf() < 0.14:
				drawn = rng.randf_range(46.0, 74.0)
			var h := minf(drawn, _mid_cap(cell, wd, dp))
			var x: float = c.x + a * (lot - wd / 2.0)
			var z: float = c.z + b * (lot - dp / 2.0)
			_box(_pick("mid"), Vector3(x, h / 2.0, z), Vector3(wd, h, dp), 5.0, true, "roof")
			gf.note(Vector3(x, h / 2.0, z), Vector3(wd, h, dp), "mid")
			_roof(Vector3(x, h, z), wd, dp)
			if rng.randf() < 0.65:
				_sign(x, z, wd, dp, a, b)
			if drawn > 44.0:
				if h > 44.0:
					_beacon(Vector3(x, h, z))
				else:
					rng.randf_range(3.0, 9.0)      # the beacon's draw (see the slabs above)


## Height zoning for the housing blocks (2 Dec 2026, the city-plan audit: towers of 55-74 m stood on 3.5-6 m
## footprints, and lone skyscrapers among 20 m walk-ups far from downtown). A building is capped by its footprint
## as finally built (after boulevards.gd's squeeze): no taller than 8 times its narrow side (a Tokyo pencil building),
## and by its distance from the core, so the city grades from downtown's towers down to mid-rise housing at the
## edges. Heights are only ever lowered; the random numbers are drawn exactly as before.
const MID_CAPS := [[4.0, 74.0], [5.5, 52.0], [7.0, 42.0], [99.0, 34.0]]   # [lattice cells from CORE under, cap]
const PENCIL := 8.0


func _mid_cap(cell: Vector2i, wd: float, dp: float) -> float:
	var k := _squeeze(cell)
	var side := minf(wd * k.x, dp * k.y)
	var dist := (Vector2(cell) - CORE).length()
	var cap := 74.0
	for row in MID_CAPS:
		if dist < row[0]:
			cap = row[1]
			break
	return minf(cap, maxf(12.0, PENCIL * side))


## A downtown tower beside one of downtown.gd's avenues is squeezed into a narrower lot; its height is held to
## CORE_PENCIL times its narrow side as built (never under CORE_FLOOR), so it does not become a needle. Only lowered;
## every number is still drawn. Other downtown blocks: no cap.
## A small footprint is held harder (avenues-2, 3 Dec 2026: a corner block squeezed on both axes left a ~10 m square
## tower 99 m tall that read as a spindle): the ratio falls from CORE_PENCIL where the footprint's WIDE side is SLIM_WIDE
## or more to SLIM_PENCIL where it is SLIM_NARROW or less, so only towers small both ways (the corners) are held
## harder; one squeezed on one axis keeps CORE_PENCIL.
const CORE_PENCIL := 10.0
const SLIM_PENCIL := 6.0
const SLIM_NARROW := 10.0
const SLIM_WIDE := 14.0
const CORE_FLOOR := 40.0


func _core_cap(cell: Vector2i, wd: float, dp: float) -> float:
	if not blvd.core_lots.has(cell):
		return INF
	var k := _squeeze(cell)
	var narrow := minf(wd * k.x, dp * k.y)
	var wide := maxf(wd * k.x, dp * k.y)
	var ratio := lerpf(SLIM_PENCIL, CORE_PENCIL, clampf((wide - SLIM_NARROW) / (SLIM_WIDE - SLIM_NARROW), 0.0, 1.0))
	return maxf(CORE_FLOOR, ratio * narrow)


## How much boulevards.gd squeezes a block's lot on each axis (x, z): 1 where it does not.
func _squeeze(cell: Vector2i) -> Vector2:
	var lot: Dictionary = blvd.lot_of(cell)
	if lot.is_empty():
		return Vector2.ONE
	return Vector2((lot[0].y - lot[0].x) / (2.0 * blvd.LOT), (lot[2].y - lot[2].x) / (2.0 * blvd.LOT))


## A corner lot the layout leaves empty (one in twelve: bare paving behind the kerb, a gap no city leaves) gets a low
## walk-up instead: 3 to 5 storeys on the 2.5 m storey grid, a mid facade, a shop floor (groundfloor.gd) and a parapet
## (roof_kit.gd adds the stair hut and tank). Size, height and facade come from a hash of the lot, so no random
## numbers are drawn and nothing else in the city moves.
func _infill(cell: Vector2i, c: Vector3, a: float, b: float, lot: float) -> void:
	var hh := absi(hash(Vector3i(cell.x, cell.y, int(a + 1.0) * 2 + int(b + 1.0))))
	var wd := 6.8 + 0.2 * float(hh % 9)
	var dp := 6.8 + 0.2 * float((hh / 9) % 9)
	var h := 7.5 + 2.5 * float((hh / 81) % 3)
	var list: Array = by_zone["mid"]
	var key: String = list[(hh / 243) % list.size()]
	var pos := Vector3(c.x + a * (lot - wd / 2.0), h / 2.0, c.z + b * (lot - dp / 2.0))
	_box(key, pos, Vector3(wd, h, dp), 5.0, true, "roof")
	gf.note(pos, Vector3(wd, h, dp), "mid")
	_parapet(Vector3(pos.x, h, pos.z), wd, dp)


## Rooftop clutter: a parapet, plant, the odd tank, skylight or billboard. It is
## what gives the city a texture when seen from above.
## The roof pass (1 Dec 2026): the parapet has a coping that overhangs it; the neon line that ran round one roof in
## seven is gone (its numbers are still drawn); the lit skylight is a framed, glazed light on a curb, not a slab of
## lamp; and a piece that would stand in one already on this roof is left out (its numbers drawn all the same).
func _roof(top: Vector3, wd: float, dp: float) -> void:
	_parapet(top, wd, dp)
	if rng.randf() < 0.14:                                 # was a neon line round the roof edge: drawn, not built
		rng.randi()
	var rx := wd / 2.0 - 1.4
	var rz := dp / 2.0 - 1.4
	var taken: Array[AABB] = []
	for n in rng.randi_range(1, 3):
		var at := top + Vector3(rng.randf_range(-rx, rx), 0, rng.randf_range(-rz, rz))
		var roll := rng.randf()
		var foot := AABB(at + Vector3(-0.9, 0, -0.9), Vector3(1.8, 3.4, 1.8))
		var clash := false
		for o in taken:
			if o.intersects(foot):
				clash = true
		var cool := roll >= 0.65 and roll < 0.85 and rng.randf() >= 0.6   # the skylight's draw, made here as before
		if clash:
			continue
		taken.append(foot)
		_note_roof(at + Vector3(0, 1.6, 0), Vector3(1.8, 3.4, 1.8))   # what stands here, for roof_kit.gd (no draws)
		if roll < 0.45:                                    # air handling unit on a plinth, a duct into the roof
			_box("metal", at + Vector3(0, 0.6, 0), Vector3(1.6, 1.1, 1.2), 2.0)
			_box("roof", at + Vector3(0, 1.18, 0), Vector3(1.1, 0.06, 0.8), 2.0)
			_box("concrete", at + Vector3(0, 0.03, 0), Vector3(1.8, 0.06, 1.4), 2.0)
			_box("metal", at + Vector3(0.95, 0.35, 0), Vector3(0.3, 0.4, 0.4), 1.0)
		elif roll < 0.65:                                  # water tank on legs
			_box("rust", at + Vector3(0, 1.5, 0), Vector3(1.4, 1.6, 1.4), 2.0)
			_box("rust", at + Vector3(0, 2.33, 0), Vector3(1.5, 0.06, 1.5), 2.0)
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					_box("metal", at + Vector3(a * 0.6, 0.35, b * 0.6), Vector3(0.1, 0.7, 0.1), 1.0)
		elif roll < 0.85:                                  # skylight: a curb, a hipped frame of wired glass
			_box("concrete", at + Vector3(0, 0.15, 0), Vector3(1.5, 0.3, 1.5), 2.0)
			_box("rf_sky_cool" if cool else "rf_sky_warm", at + Vector3(0, 0.38, 0), Vector3(1.3, 0.16, 1.3), 0.0)
			_box("metal", at + Vector3(0, 0.5, 0), Vector3(1.32, 0.06, 0.08), 1.0)
		else:                                              # aerial with a marker light
			_box("metal", at + Vector3(0, 1.6, 0), Vector3(0.1, 3.2, 0.1), 2.0)
			_box("metal", at + Vector3(0, 0.05, 0), Vector3(0.5, 0.1, 0.5), 1.0)
			_box("beacon", at + Vector3(0, 3.3, 0), Vector3(0.24, 0.24, 0.24), 0.0)
	if rng.randf() < 0.14 and wd > 6.0:                    # rooftop billboard, lit from within, on a steel frame
		var i: int = rng.randi() % w.NEON.size()
		var face_x := rng.randf() < 0.5
		var span := minf(dp, 6.0) if face_x else minf(wd, 6.0)
		_box("sign%d" % i, top + Vector3(0, 3.0, 0), Vector3(0.2, 2.4, span) if face_x else Vector3(span, 2.4, 0.2), 0.0)
		_note_roof(top + Vector3(0, 2.1, 0), Vector3(0.6, 4.2, span) if face_x else Vector3(span, 4.2, 0.6))
		for e in [-0.38, 0.38]:
			var leg := Vector3(0, 0.9, e * span) if face_x else Vector3(e * span, 0.9, 0)
			_box("metal", top + leg - (Vector3(0.25, 0, 0) if face_x else Vector3(0, 0, 0.25)), Vector3(0.14, 1.8, 0.14), 2.0)
			_box("metal", top + leg + (Vector3(0.0, 0.0, 0.0)), Vector3(0.14, 1.8, 0.14), 2.0)
		_box("metal", top + Vector3(0, 1.78, 0), Vector3(0.3, 0.08, span) if face_x else Vector3(span, 0.08, 0.3), 1.0)


## A roof's parapet and its coping (no random numbers).
func _parapet(top: Vector3, wd: float, dp: float) -> void:
	for s in [-1.0, 1.0]:
		_box("concrete", top + Vector3(s * (wd / 2.0 - 0.12), 0.25, 0), Vector3(0.24, 0.5, dp), 2.0)
		_box("concrete", top + Vector3(0, 0.25, s * (dp / 2.0 - 0.12)), Vector3(wd - 0.48, 0.5, 0.24), 2.0)
		_box("rf_coping", top + Vector3(s * (wd / 2.0 - 0.1), 0.54, 0), Vector3(0.36, 0.08, dp + 0.08), 2.0)
		_box("rf_coping", top + Vector3(0, 0.54, s * (dp / 2.0 - 0.1)), Vector3(wd - 0.64, 0.08, 0.36), 2.0)


## Notes something standing on a roof (after the boulevards' squeeze), so roof_kit.gd keeps clear of it.
func _note_roof(pos: Vector3, size: Vector3) -> void:
	if blvd.on:
		var fitted := blvd.fit(pos, size)
		if fitted.is_empty():
			return
		pos = fitted[0]
		size = fitted[1]
	roof_items.append(AABB(pos - size / 2.0, size))


## One stepped tower: tiers that narrow as they rise, each crowned with a neon band.
func _stepped(c: Vector3, base: float, height: float, key: String, band: String, tiers: int) -> void:
	var y := 0.0
	var size := base
	for t in tiers:
		var share: float = [0.5, 0.3, 0.2][t] if tiers == 3 else ([0.62, 0.38][t] if tiers == 2 else 1.0)
		var th: float = height * share
		_box(key, c + Vector3(0, y + th / 2.0, 0), Vector3(size, th, size), 5.0, true, "roof")
		# Under a setback (a tier above, so roof_pass.gd's parapet sits on this edge) the band drops a storey, so it
		# no longer draws a lit line right under the parapet's coping. The mark stays where it was: upper.gd is unchanged.
		var drop := 2.8 if t < tiers - 1 else 0.0
		_box(band, c + Vector3(0, y + th - 0.3 - drop, 0), Vector3(size + 0.3, 0.5, size + 0.3), 0.0)
		_mark("tier", c + Vector3(0, y + th / 2.0, 0), Vector3(size, th, size))
		if t == 0:
			gf.note(c + Vector3(0, th / 2.0, 0), Vector3(size, th, size), "core")
		_mark("fixture", c + Vector3(0, y + th - 0.3, 0), Vector3(size + 0.3, 0.5, size + 0.3))
		y += th
		size *= 0.72
	_beacon(c + Vector3(0, y, 0))


const SCREEN_LIT := 6        # led_wall variants painted lit, half-failed and dark (textures_hd.gd)
const SCREEN_HALF := 3
const SCREEN_DARK := 2

## A billboard: an LED wall (textures_hd.gd `led_wall`, one ad over the whole face) in a steel frame, on the wall at
## `at` (the old screen box: its mark is unchanged). By a hash of the cell four in ten are lit, three half-failed and
## three dark; a lit one throws its own tone, nearly white, on the street (half-failed: less; dark: none). No RNG.
func _screen(cell: Vector2i, at: Vector3, size: Vector3, out: Vector3) -> void:
	var hh := _cell_hash(cell) / 3
	var state: int = [0, 1, 2, 0, 2, 1, 0, 1, 0, 2][hh % 10]
	var v := (hh / 10) % ([SCREEN_LIT, SCREEN_HALF, SCREEN_DARK][state] as int)
	var key := "screen_%s%d" % [["l", "h", "d"][state], v]
	var grow := Vector3(0.5, 0.5, 0.5) - out.abs() * 0.5
	_box("screen_frame", at - out * 0.02, size + grow - out.abs() * 0.04, 2.0)
	_box(key, at, size, 0.0, false, "screen_frame")
	if state < 2:
		var tone: Color = Tex.Hd.LED_TONES[v % Tex.Hd.LED_TONES.size()][0]
		var glow := tone.lerp(Color(0.8, 0.82, 0.84), 0.8)
		_light(at + out * 2.35 - Vector3(0, 5.0, 0), glow, 1.0 if state == 0 else 0.45)


const FIN_FROM := 18.0       # accent fins are lit from here up (the Crown deck is at 12)


## A fixed hash of a cell (no random numbers), for choices that must not move the city.
func _cell_hash(cell: Vector2i) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ 0x5bd1e995) >> 3


## Notes a downtown tower part, so upper.gd can fit its decks and pads round it.
## "tier" and "slab" are the tower bodies (pads hang off their sides), "spire" the
## megatower's, "fixture" anything else on the walls (fins, screens, bands, decks).
func _mark(kind: String, pos: Vector3, size: Vector3) -> void:
	if blvd.on:
		var fitted := blvd.fit(pos, size)      # a downtown avenue squeezed the block (downtown.gd): mark it as built
		if fitted.is_empty():
			return
		pos = fitted[0]
		size = fitted[1]
	towers.append({"kind": kind, "box": AABB(pos - size / 2.0, size)})


## The ordinary buildings of a block in its district.
func _block(cell: Vector2i) -> void:
	match zone[cell]:
		"core": _core_block(cell)
		"mid": _mid_block(cell)
		"dock": _dock_block(cell)


func _core_block(cell: Vector2i) -> void:
	if upper.PLAZAS.has(cell):
		_discard(_core_tower.bind(cell))
		upper.podium(cell)
		return
	_core_tower(cell)


## Runs `build` (a block's buildings, say) into scratch batches and throws the result
## away. The random numbers it draws are still drawn, so every other block of the city
## comes out exactly as it did before the block was given over to something else.
## Returns the lights it would have added: {"pos": [Vector3], "col": [Vector3]}.
func _discard(build: Callable) -> Dictionary:
	var keep := [chunks, lights_pos, lights_col, towers, gf.hold(), roof_items.size(), containers.size()]
	chunks = {}
	lights_pos = []
	lights_col = []
	towers = []
	build.call()
	for id in chunks:
		(chunks[id]["body"] as Node).free()
	var thrown := {"pos": lights_pos, "col": lights_col}
	chunks = keep[0]
	lights_pos = keep[1]
	lights_col = keep[2]
	towers = keep[3]
	gf.release(keep[4])
	roof_items.resize(keep[5])
	containers.resize(keep[6])
	return thrown


func _core_tower(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var neon: int = rng.randi() % w.NEON.size()
	var near := 1.0 - clampf((Vector2(cell) - CORE).length() / 3.2, 0.0, 1.0)   # taller toward the middle
	# The neon clean-up (30 Nov): one tower in three keeps its colour, dimmed (`neon_dim`); the rest are a cold white
	# tube (tier bands) and dead sleeves (the fins). Chosen by a hash of the cell: the random numbers are as before.
	var accent := _cell_hash(cell) % 3 == 0
	var band := ("neon_dim%d" % neon) if accent else "tube_white"
	if rng.randf() < 0.62:
		var h := rng.randf_range(70.0, 110.0) + near * 70.0
		var base := rng.randf_range(15.0, 17.0)
		h = minf(h, _core_cap(cell, base, base))
		_stepped(c, base, h, _pick("core"), band, rng.randi_range(2, 3))
		# A billboard of screens on one face, lighting the street below. Over a
		# raised street it is lifted clear of the deck's traffic.
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		var by := rng.randf_range(10.0, 22.0)
		if rng.randf() < 0.5:
			var at := c + Vector3(s * (base / 2.0 + 0.15), by, 0)
			at.y = upper.above_deck(at, 3.75)
			_screen(cell, at, Vector3(0.3, 7.5, 10.0), Vector3(s, 0, 0))
			_mark("fixture", at, Vector3(0.3, 7.5, 10.0))
		else:
			var at := c + Vector3(0, by, s * (base / 2.0 + 0.15))
			at.y = upper.above_deck(at, 3.75)
			_screen(cell, at, Vector3(10.0, 7.5, 0.3), Vector3(0, 0, s))
			_mark("fixture", at, Vector3(10.0, 7.5, 0.3))
		# Fins up two corners: a dim accent tube, narrower, on one tower in three; a dead sleeve on the rest. The accent
		# tube starts FIN_FROM up (2 Dec 2026: from the street it stood at the corner like a lit pole, on the Crown deck
		# beside the screens; the green and magenta "poles"). The mark keeps the whole fin, so upper.gd is unchanged.
		for k in [-1.0, 1.0]:
			var fin := c + Vector3(k * (base / 2.0 + 0.1), h * 0.25, k * (base / 2.0 + 0.1))
			if accent:
				# Round 2 (2 Dec 2026): lit only over the fin's top third (at least FIN_FROM up), so from the Crown deck
				# the corner reads as a dead sleeve and the colour is a mark high on the tower, not a green line.
				var from := maxf(FIN_FROM, h / 3.0)
				var lit := Vector3(fin.x, (from + h * 0.5) / 2.0, fin.z)
				_box("neon_dim%d" % neon, lit, Vector3(0.16, h * 0.5 - from, 0.16), 0.0)
				_box("tube_dead", Vector3(fin.x, from / 2.0, fin.z), Vector3(0.2, from, 0.2), 0.0)
			else:
				_box("tube_dead", fin, Vector3(0.3, h * 0.5, 0.3), 0.0)
			_mark("fixture", fin, Vector3(0.3, h * 0.5, 0.3))
	else:
		# A pair of slab towers joined by a bridge.
		var h1 := minf(rng.randf_range(55.0, 95.0) + near * 30.0, _core_cap(cell, 17.0, 6.6))
		var h2 := minf(rng.randf_range(55.0, 95.0) + near * 30.0, _core_cap(cell, 17.0, 6.6))
		var key := _pick("core")
		_box(key, c + Vector3(0, h1 / 2.0, -5.2), Vector3(17.0, h1, 6.6), 5.0, true, "roof")
		_box(key, c + Vector3(0, h2 / 2.0, 5.2), Vector3(17.0, h2, 6.6), 5.0, true, "roof")
		_mark("slab", c + Vector3(0, h1 / 2.0, -5.2), Vector3(17.0, h1, 6.6))
		_mark("slab", c + Vector3(0, h2 / 2.0, 5.2), Vector3(17.0, h2, 6.6))
		gf.note(c + Vector3(0, h1 / 2.0, -5.2), Vector3(17.0, h1, 6.6), "core")
		gf.note(c + Vector3(0, h2 / 2.0, 5.2), Vector3(17.0, h2, 6.6), "core")
		var by := minf(h1, h2) * rng.randf_range(0.5, 0.8)
		var bridge := c + Vector3(rng.randf_range(-5.0, 5.0), by, 0)
		_box("metal", bridge, Vector3(3.0, 2.6, 3.8), 2.0)
		_mark("fixture", bridge, Vector3(3.0, 2.6, 3.8))
		_box(band, c + Vector3(0, h1 + 0.2, -5.2), Vector3(17.3, 0.4, 6.9), 0.0)
		_box(band, c + Vector3(0, h2 + 0.2, 5.2), Vector3(17.3, 0.4, 6.9), 0.0)
		_beacon(c + Vector3(0, h1, -5.2))
		_sign(c.x, c.z - 5.2, 17.0, 6.6, 1.0, -1.0)
		_sign(c.x, c.z + 5.2, 17.0, 6.6, -1.0, 1.0)


func _dock_block(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var roll := rng.randf()
	if roll < 0.5:
		var h := rng.randf_range(6.0, 11.0)
		var along_x := rng.randf() < 0.5
		var size := Vector3(17.0, h, 11.0) if along_x else Vector3(11.0, h, 17.0)
		var off := Vector3(0, 0, -3.0) if along_x else Vector3(-3.0, 0, 0)
		_box(_pick("dock"), c + off + Vector3(0, h / 2.0, 0), size, 5.0, true, "roof")
		gf.note(c + off + Vector3(0, h / 2.0, 0), size, "dock")
		# The shed's roof (the roof pass, 1 Dec 2026; it was three slabs of lamp): a low parapet with coping, a row of
		# framed skylights on curbs, and roof ventilators between them. No random numbers.
		var len_v := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var wid_v := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
		var sl: float = size.x if along_x else size.z
		var sw: float = size.z if along_x else size.x
		var roof_c := c + off + Vector3(0, h, 0)
		for e in [-1.0, 1.0]:
			_box("concrete", roof_c + wid_v * e * (sw / 2.0 - 0.1) + Vector3(0, 0.2, 0), len_v * sl + wid_v * 0.2 + Vector3(0, 0.4, 0), 2.0)
			_box("concrete", roof_c + len_v * e * (sl / 2.0 - 0.1) + Vector3(0, 0.2, 0), wid_v * (sw - 0.4) + len_v * 0.2 + Vector3(0, 0.4, 0), 2.0)
			_box("rf_coping", roof_c + wid_v * e * (sw / 2.0 - 0.08) + Vector3(0, 0.43, 0), len_v * (sl + 0.06) + wid_v * 0.3 + Vector3(0, 0.06, 0), 2.0)
			_box("rf_coping", roof_c + len_v * e * (sl / 2.0 - 0.08) + Vector3(0, 0.43, 0), wid_v * (sw - 0.5) + len_v * 0.3 + Vector3(0, 0.06, 0), 2.0)
		for k in 3:
			var along := (float(k) - 1.0) * 5.0
			var sk := roof_c + len_v * along
			_box("concrete", sk + Vector3(0, 0.12, 0), len_v * 2.6 + wid_v * 1.2 + Vector3(0, 0.24, 0), 2.0)
			_box("rf_sky_warm", sk + Vector3(0, 0.3, 0), len_v * 2.4 + wid_v * 1.0 + Vector3(0, 0.12, 0), 0.0)
			if k < 2:
				var v := roof_c + len_v * (along + 2.5)
				if blvd.on:   # squeezed with the shed (Props draws straight into the batch)
					var fitted := blvd.fit(v + Vector3(0, 0.36, 0), Vector3(0.84, 0.72, 0.84))
					if fitted.is_empty():
						continue
					v = fitted[0] - Vector3(0, 0.36, 0)
				Props.cyl(blvd, "metal", v, 0.32, 0.5, 10, 0, 0.0, 1.0)
				Props.cyl(blvd, "metal", v + Vector3(0, 0.5, 0), 0.42, 0.22, 10, 0, 0.0, 1.0)
		var vent := roof_c + wid_v * (sw / 2.0 - 1.4) + len_v * (sl / 2.0 - 1.6)
		_box("metal", vent + Vector3(0, 0.55, 0), Vector3(1.4, 1.1, 1.4), 2.0)
		_box("metal", vent + Vector3(0, 1.16, 0), Vector3(1.6, 0.08, 1.6), 1.0)
		_box("lamp", c + off + Vector3(0, h - 1.0, 0) - off.normalized() * 5.6, Vector3(1.0, 0.2, 0.2) if along_x else Vector3(0.2, 0.2, 1.0), 0.0)
		_light(c - off * 1.2 + Vector3(0, 4.0, 0), Color(1.0, 0.78, 0.5), 0.9)
		# The yard beside the shed: a row of containers end to end along it (they used to stand in a stack across the
		# yard that ran into the shed's wall and out over the kerb).
		var yard_ax := 2 if along_x else 0
		var yard := (_lot_map(cell, yard_ax, c[yard_ax] + 2.5) + _lot_span(cell, yard_ax).y) / 2.0
		var at := c
		at[yard_ax] = yard
		_container_row(cell, at, 0 if along_x else 2, along_x, rng.randi_range(2, 5), 6.5)
	elif roll < 0.8:
		# Two rows of containers side by side (they were two stacks laid over each other); where a boulevard has
		# narrowed the lot below two lengths, one row in the middle (the second's numbers are still drawn).
		var sx := _lot_span(cell, 0)
		var mid := Vector3((sx.x + sx.y) / 2.0, 0, _lot_map(cell, 2, c.z))
		var two: bool = sx.y - sx.x >= 12.4
		_container_row(cell, mid + Vector3(-3.4 if two else 0.0, 0, 0), 2, true, rng.randi_range(4, 7), 2.7)
		_container_row(cell, mid + Vector3(3.4, 0, 0), 2, true, rng.randi_range(3, 7), 2.7, two)
	else:
		# Storage tanks and pipework.
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				if rng.randf() < 0.75:
					var h := rng.randf_range(5.0, 12.0)
					_tank(c + Vector3(a * 4.6, h / 2.0, b * 4.6), Vector3(6.4, h, 6.4), "rust" if rng.randf() < 0.5 else "concrete")
		_box("metal", c + Vector3(0, 3.0, 0), Vector3(16.0, 0.4, 0.4), 1.0)
		_box("metal", c + Vector3(0, 3.6, 0), Vector3(0.4, 0.4, 16.0), 1.0)
		_light(c + Vector3(0, 3.0, 0), w.NEON[2], 0.8)


## A storage tank in the box `size` round `pos` (squeezed like any box by the boulevards): a drum with a coned lid,
## two hoops, a rail round the top and a ladder up the side facing the block's middle. Solid as its box.
## (1 Dec 2026; it was a box with a yellow neon cap. No random numbers.)
func _tank(pos: Vector3, size: Vector3, key: String) -> void:
	if blvd.on:
		var fitted := blvd.fit(pos, size)
		if fitted.is_empty():
			return
		pos = fitted[0]
		size = fitted[1]
	var r := minf(size.x, size.z) / 2.0 - 0.15
	var foot := pos - Vector3(0, size.y / 2.0, 0)
	Props.cyl(blvd, key, foot, r, size.y, 18, 0, 4.0, 4.0, "roof", 0.7)
	for k in [0.33, 0.66]:
		Props.cyl(blvd, "metal", foot + Vector3(0, size.y * k, 0), r + 0.05, 0.14, 18, 0, 0.0, 1.0)
	Props.cyl(blvd, "metal", foot + Vector3(0, size.y + 1.0, 0), r - 0.1, 0.05, 18, 0, 0.0, 1.0)
	for k in 8:
		var a := TAU * float(k) / 8.0
		var q := foot + Vector3(cos(a) * (r - 0.1), size.y, sin(a) * (r - 0.1))
		var was: bool = blvd.on
		blvd.on = false
		_box("metal", q + Vector3(0, 0.5, 0), Vector3(0.05, 1.0, 0.05), 0.0)
		blvd.on = was
	# The ladder, on the side toward the cell's middle.
	var cell_c := _centre_of(w.cell_at(pos))
	var to := Vector3(cell_c.x - pos.x, 0, cell_c.z - pos.z)
	to = Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.z) else Vector3(0, 0, signf(to.z))
	var side := Vector3(to.z, 0, to.x)
	var was2: bool = blvd.on
	blvd.on = false
	for e in [-0.22, 0.22]:
		_box("metal", foot + to * (r + 0.12) + side * e + Vector3(0, (size.y + 1.0) / 2.0, 0), Vector3(0.04, size.y + 1.0, 0.04), 0.0)
	for k in int(size.y / 0.35):
		_box("metal", foot + to * (r + 0.12) + Vector3(0, 0.3 + 0.35 * float(k), 0), side.abs() * 0.44 + to.abs() * 0.03 + Vector3(0, 0.03, 0), 0.0)
	_solid(pos, Vector3(r * 1.6, size.y, r * 1.6))
	blvd.on = was2


## A row of `count` container stacks (1-3 high) round `at`, spaced `pitch` along axis `ax` (0 x, 2 z), each 6.1 m
## long along x if `long_x`. Laid out at their real size in the block's lot as built (boulevards.gd's squeeze is
## not applied to them: squeezed, they shrank and ran into each other); a stack that would leave the lot is not
## built, but its random numbers are still drawn, so nothing else moves. `at` is a point in the built lot.
## (2 Dec 2026, the city-plan audit; it was `_containers`, which drew the same numbers.)
func _container_row(cell: Vector2i, at: Vector3, ax: int, long_x: bool, count: int, pitch: float, build := true) -> void:
	var span := _lot_span(cell, ax)
	var size := Vector3(6.1, 2.6, 2.44) if long_x else Vector3(2.44, 2.6, 6.1)
	var was: bool = blvd.on
	for n in count:
		var slot := (float(n) - float(count - 1) / 2.0) * pitch
		var foot := at
		foot[ax] += slot
		var fits: bool = build and foot[ax] - size[ax] / 2.0 >= span.x - 0.6 and foot[ax] + size[ax] / 2.0 <= span.y + 0.6
		for level in rng.randi_range(1, 3):
			var key := "box%d" % (rng.randi() % 4)
			if not fits:
				continue
			var p := foot + Vector3(0, 1.3 + level * 2.6, 0)
			blvd.on = false
			_box(key, p, size, 2.6, true)
			blvd.on = was
			containers.append(AABB(p - size / 2.0, size))


## A block's lot as built on axis `ax` (0 x, 2 z): boulevards.gd's `lots` span, else the old one (8.5 m each side).
func _lot_span(cell: Vector2i, ax: int) -> Vector2:
	var c: float = w.block_centre(cell.x if ax == 0 else cell.y)
	var lot: Dictionary = blvd.lot_of(cell)
	if not lot.is_empty():
		return lot[ax]
	return Vector2(c - blvd.LOT, c + blvd.LOT)


## Where a point of the old lot (axis `ax`) is in the lot as built (boulevards.gd `fit`'s linear map).
func _lot_map(cell: Vector2i, ax: int, v: float) -> float:
	var c: float = w.block_centre(cell.x if ax == 0 else cell.y)
	var span := _lot_span(cell, ax)
	return span.x + (v - (c - blvd.LOT)) * (span.y - span.x) / (2.0 * blvd.LOT)


# --- landmarks ----------------------------------------------------------------------

## The megatower at the heart of the core: six narrowing tiers and a needle.
func _spire(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var y := 0.0
	var sizes := [19.0, 16.0, 13.0, 10.0, 7.0, 4.0]
	var heights := [60.0, 50.0, 44.0, 36.0, 30.0, 24.0]
	var keys := ["facade4", "facade2", "facade4", "facade0", "facade4", "facade2"]
	for t in sizes.size():
		var s: float = sizes[t]
		var h: float = heights[t]
		_box(keys[t], c + Vector3(0, y + h / 2.0, 0), Vector3(s, h, s), 5.0, true, "roof")
		_box("neon_dim0", c + Vector3(0, y + h - 0.4, 0), Vector3(s + 0.6, 0.8, s + 0.6), 0.0)
		_mark("spire", c + Vector3(0, y + h / 2.0, 0), Vector3(s, h, s))
		if t == 0:
			gf.note(c + Vector3(0, h / 2.0, 0), Vector3(s, h, s), "core", "spire")
		_mark("fixture", c + Vector3(0, y + h - 0.4, 0), Vector3(s + 0.6, 0.8, s + 0.6))
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				_box("tube_dead", c + Vector3(a * (s / 2.0 + 0.1), y + h / 2.0, b * (s / 2.0 + 0.1)), Vector3(0.35, h, 0.35), 0.0)
				_mark("fixture", c + Vector3(a * (s / 2.0 + 0.1), y + h / 2.0, b * (s / 2.0 + 0.1)), Vector3(0.35, h, 0.35))
		if t == 1 or t == 3:
			# Landing decks jutting out on two sides.
			for a in [-1.0, 1.0]:
				_box("metal", c + Vector3(a * (s / 2.0 + 4.0), y + 2.0, 0), Vector3(8.0, 0.6, 7.0), 2.0, true)
				_mark("fixture", c + Vector3(a * (s / 2.0 + 4.0), y + 2.0, 0), Vector3(8.0, 0.6, 7.0))
				_box("road_stripe2", c + Vector3(a * (s / 2.0 + 7.8), y + 2.35, 0), Vector3(0.3, 0.1, 7.0), 0.0)   # was an amber neon edge
		y += h
	_box("metal", c + Vector3(0, y + 14.0, 0), Vector3(0.8, 28.0, 0.8), 2.0, true)
	_box("beacon", c + Vector3(0, y + 28.6, 0), Vector3(1.4, 1.4, 1.4), 0.0)
	for a in [-1.0, 1.0]:
		# The Spire's two LED walls (2 Dec 2026): one lit, one half-failed, each in a steel frame.
		_box("screen_frame", c + Vector3(a * 9.68, 24.0, 0), Vector3(0.26, 15.6, 15.6), 2.0)
		_box("screen_sq0" if a < 0.0 else "screen_sq1", c + Vector3(a * 9.7, 24.0, 0), Vector3(0.3, 15.0, 15.0), 0.0, false, "screen_frame")
		_mark("fixture", c + Vector3(a * 9.7, 24.0, 0), Vector3(0.3, 15.0, 15.0))
		_light(c + Vector3(a * 13.0, 8.0, 0), Color(0.78, 0.82, 0.86), 1.2 if a < 0.0 else 0.6)
		_light(c + Vector3(0, 8.0, a * 13.0), Color(0.8, 0.8, 0.8), 1.0)


## A stepped arcology filling a whole block: housing for people who never come down.
func _ziggurat(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	var y := 0.0
	var size := 19.5
	for t in 6:
		var h := 14.0
		_box("facade11" if t % 2 == 0 else "facade12", c + Vector3(0, y + h / 2.0, 0), Vector3(size, h, size), 5.0, true, "roof")
		if t == 0:
			gf.note(c + Vector3(0, h / 2.0, 0), Vector3(size, h, size), "mid")
		# The terrace's parapet and coping (the roof pass, 1 Dec 2026: it was a neon line round every step).
		for e in [-1.0, 1.0]:
			_box("concrete", c + Vector3(e * (size / 2.0 - 0.12), y + h + 0.45, 0), Vector3(0.24, 0.9, size), 2.0)
			_box("concrete", c + Vector3(0, y + h + 0.45, e * (size / 2.0 - 0.12)), Vector3(size - 0.48, 0.9, 0.24), 2.0)
			_box("rf_coping", c + Vector3(e * (size / 2.0 - 0.08), y + h + 0.94, 0), Vector3(0.4, 0.08, size + 0.1), 2.0)
			_box("rf_coping", c + Vector3(0, y + h + 0.94, e * (size / 2.0 - 0.08)), Vector3(size - 0.6, 0.08, 0.4), 2.0)
		y += h
		size -= 3.0
	_box("lamp", c + Vector3(0, y + 1.5, 0), Vector3(2.0, 3.0, 2.0), 0.0)
	_beacon(c + Vector3(0, y + 3.0, 0))
	for a in [-1.0, 1.0]:
		_light(c + Vector3(a * 12.5, 5.0, 0), w.NEON[2], 1.5)
		_light(c + Vector3(0, 5.0, a * 12.5), w.NEON[2], 1.5)


# --- air traffic ----------------------------------------------------------------------

func _air_traffic() -> void:
	# A dark pod with lamps (traffic_mesh.gd, detail pass round 2): the whole box used to be self-lit, so from above
	# every craft read as a glowing beige or red slab. The body is drawn by `traffic`, the lamps by `traffic_lamps`.
	var tm = TrafficMesh.new()
	var mesh: ArrayMesh = tm.pod()
	var lamp_mesh: ArrayMesh = TrafficMesh.new().pod_lamps()
	var flat := Tex.noise(rng, Color.WHITE, 0.0)
	var m := ShaderMaterial.new()
	m.shader = w.SHADER
	m.set_shader_parameter("albedo_tex", flat)
	m.set_shader_parameter("emission", 1.0)
	m.set_shader_parameter("fog_color", w.FOG)
	var body_mat := ShaderMaterial.new()
	body_mat.shader = w.SHADER
	body_mat.set_shader_parameter("albedo_tex", flat)
	body_mat.set_shader_parameter("emission", 0.0)
	body_mat.set_shader_parameter("fog_color", w.FOG)

	# High lanes: craft crossing the whole sky in straight lines at fixed heights.
	var tints: Array = []
	for n in 9:
		var along_x := n % 2 == 0
		var offset := rng.randf_range(-220.0, 220.0)
		var height := rng.randf_range(70.0, 230.0)
		var axis := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var mid := centre + (Vector3(0, height, offset) if along_x else Vector3(offset, height, 0))
		for k in 5:
			var forward := k % 2 == 0
			var dir := axis if forward else -axis
			var side := Vector3(axis.z, 0, axis.x) * (4.0 if forward else -4.0)
			craft.append([mid - dir * 700.0 + side, dir, rng.randf_range(16.0, 34.0), rng.randf_range(0.0, 1400.0), 1400.0])
			tints.append([Color(1.0, 0.9, 0.7), Color(0.4, 0.95, 1.0)][rng.randi() % 2])

	var high_lanes := craft.size()
	# Street lanes: slower traffic threading between the buildings, above every
	# other street, from one coast to the other. White going one way, red the other.
	for axis_i in 2:
		for k in range(LO + 1, HI + 1, 2):
			var first := 99
			var last := -99
			for j in range(LO, HI + 1):
				var a := Vector2i(k, j) if axis_i == 0 else Vector2i(j, k)
				var b := Vector2i(k - 1, j) if axis_i == 0 else Vector2i(j, k - 1)
				if land.has(a) and land.has(b):
					first = mini(first, j)
					last = maxi(last, j)
			if last - first < 5:
				continue
			var line: float = w.block_centre(k) - w.PITCH / 2.0
			var from: float = w.block_centre(first) - w.PITCH / 2.0
			var span: float = float(last - first + 1) * w.PITCH
			var height := rng.randf_range(17.0, 30.0)
			var axis := Vector3(0, 0, 1) if axis_i == 0 else Vector3(1, 0, 0)
			var base := Vector3(line, height, from) if axis_i == 0 else Vector3(from, height, line)
			for n in int(span / 34.0):
				var forward := n % 2 == 0
				var side := Vector3(axis.z, 0, axis.x) * (1.6 if forward else -1.6)
				var start := base + side + (Vector3.ZERO if forward else axis * span) + Vector3(0, 0.0 if forward else 2.2, 0)
				craft.append([start, axis if forward else -axis, rng.randf_range(9.0, 15.0), rng.randf_range(0.0, span), span])
				tints.append(Color(1.0, 0.92, 0.75) if forward else Color(1.0, 0.2, 0.15))

	traffic = MultiMesh.new()
	traffic.transform_format = MultiMesh.TRANSFORM_3D
	traffic.mesh = mesh
	traffic.instance_count = craft.size()
	traffic_lamps = MultiMesh.new()
	traffic_lamps.transform_format = MultiMesh.TRANSFORM_3D
	traffic_lamps.use_colors = true
	traffic_lamps.mesh = lamp_mesh
	traffic_lamps.instance_count = craft.size()
	for n in craft.size():
		# Street lanes used to be white one way and red the other: now every pod shows white heads and a red tail, so
		# the old tints only colour the high lanes' lamps.
		var tint: Color = tints[n] if n < high_lanes else Color.WHITE
		traffic_lamps.set_instance_color(n, tint)
		traffic.set_instance_transform(n, Transform3D(Basis.IDENTITY, craft[n][0]))
		traffic_lamps.set_instance_transform(n, Transform3D(Basis.IDENTITY, craft[n][0]))
	for pair in [[traffic, body_mat], [traffic_lamps, m]]:
		var node := MultiMeshInstance3D.new()
		node.multimesh = pair[0]
		node.material_override = pair[1]
		node.custom_aabb = AABB(Vector3(-1500, 0, -1500), Vector3(3000, 400, 3000))
		add_child(node)


# --- home and courier points ----------------------------------------------------------

## Harbour Tower: the shaft under the player's penthouse, and the cladding and
## roof around the room that home.gd builds on top (floor level 60 m).
func _home_tower(cell: Vector2i) -> void:
	var c := _centre_of(cell)
	_box("facade1", c + Vector3(0, 29.0, 0), Vector3(16.0, 58.0, 16.0), 5.0, true, "roof")
	gf.note(c + Vector3(0, 29.0, 0), Vector3(16.0, 58.0, 16.0), "core", "home")
	_box("concrete", c + Vector3(0, 58.9, 0), Vector3(16.6, 1.8, 16.6), 2.0, true)
	_box("tube_white", c + Vector3(0, 57.9, 0), Vector3(16.8, 0.3, 16.8), 0.0)   # was an amber neon band round the top
	# Brackets under the landing pad.
	for z in [-3.5, 3.5]:
		_box("metal", c + Vector3(11.0, 59.2, z), Vector3(6.4, 0.9, 0.5), 2.0)
		_box("metal", c + Vector3(9.0, 56.5, z), Vector3(0.5, 5.0, 0.5), 2.0)
	# Cladding outside the room's three solid walls, and a roof that overhangs the balcony.
	var room := c + Vector3(-2.0, 0, 0)   # the room's centre line (it spans x -7..3 from the tower's centre)
	# The north and south cladding stops at the penthouse's corner glass (home.gd N_WIN / S_WIN, 5 Dec 2026): solid to
	# the window, a band over it and, on the north, a sill under it. Room x below is home.gd's (room = its x -1).
	for side in [[-6.3, 0.0, 0.95], [6.3, 1.0, 0.0]]:
		var z: float = side[0]
		var x0: float = float(side[1]) + 1.0   # home.gd x -> this frame (room centre 0)
		var sill: float = side[2]
		_box("metal", room + Vector3((-5.3 + x0) * 0.5, 61.8, z), Vector3(x0 + 5.3, 3.6, 0.16), 2.0)
		_box("metal", room + Vector3((x0 + 5.3) * 0.5, 63.35, z), Vector3(5.3 - x0, 0.5, 0.16), 2.0)
		if sill > 0.0:
			_box("metal", room + Vector3((x0 + 5.3) * 0.5, 60.0 + sill * 0.5, z), Vector3(5.3 - x0, sill, 0.16), 2.0)
	_box("metal", room + Vector3(-5.3, 61.8, 0), Vector3(0.16, 3.6, 12.6), 2.0)
	_box("roof", c + Vector3(-0.6, 63.95, 0), Vector3(13.8, 0.5, 13.6), 5.0)
	_box("neon_dim0", c + Vector3(-0.6, 63.9, 0), Vector3(14.0, 0.14, 13.8), 0.0)   # the penthouse's rim, dimmed
	_box("metal", c + Vector3(-4.0, 67.0, -3.0), Vector3(0.3, 6.0, 0.3), 2.0)
	_box("beacon", c + Vector3(-4.0, 70.2, -3.0), Vector3(0.5, 0.5, 0.5), 0.0)
	for k in [-1.0, 1.0]:
		_box("tube_dead", c + Vector3(-8.1, 29.0, k * 8.1), Vector3(0.3, 58.0, 0.3), 0.0)   # dead since 30 Nov
	_light(c + Vector3(0, 3.0, 10.0), w.NEON[2], 1.2)


## Places to deliver to, and two more courier terminals, spread over the island:
## street corners in each kind of district, plus three you can only reach by air.
func _courier_points() -> void:
	var green: Color = w.NEON[4]
	var drop_mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.18, 0.24, 0.20), green), w.face_uv(1, 1))
	var places: Array = []     # [name, position]
	var spire := _centre_of(SPIRE)
	places.append(["SPIRE DECK", spire + Vector3(13.5, 62.9, 2.0)])
	places.append(["SPIRE HIGH", spire + Vector3(-10.5, 156.9, -2.0)])
	places.append(["ARCOLOGY ROOF", _centre_of(ZIGGURAT) + Vector3(1.65, 84.6, -1.65)])
	var by := {"core": [], "mid": [], "dock": []}
	for i in range(LO, HI + 1):
		for j in range(LO, HI + 1):
			var cell := Vector2i(i, j)
			if land.has(cell) and by.has(zone[cell]) and cell != SPIRE and cell != ZIGGURAT and cell != HOME:
				by[zone[cell]].append(cell)
	var titles := {"core": "CROWN", "mid": "BLOCK", "dock": "DOCK"}
	var terminals: Array = []
	for z in ["core", "mid", "dock"]:
		var cells: Array = by[z]
		for n in (5 if z == "mid" else 3):
			if cells.is_empty():
				break
			var cell: Vector2i = cells.pop_at(rng.randi() % cells.size())
			places.append(["%s %d" % [titles[z], n + 1], blvd.relocate(_centre_of(cell) + Vector3(9.4, 0.6, 2.0))])
		if z != "mid" and not cells.is_empty():
			terminals.append(blvd.relocate(_centre_of(cells.pop_at(rng.randi() % cells.size())) + Vector3(-9.4, 0.8, 2.0)))
	for place in places:
		var pos: Vector3 = place[1]
		var drop: Node3D = w.box(pos, Vector3(0.8, 1.2, 0.8), drop_mat, true)
		drop.name = place[0]
		drop.set_meta("tip", "drop")
		drop.set_meta("prompt", w._drop_prompt.bind(drop))
		drop.set_meta("action", w._drop_use.bind(drop))
		drop.set_meta("gesture", "interact")
		w.drop_points.append(drop)
		_light(pos + Vector3(-1.2, 1.0, 0.0), green, 0.6)
	var amber: Color = w.NEON[2]
	for pos in terminals:
		var terminal: Node3D = w.box(pos, Vector3(1.0, 1.6, 1.0),
			w.mat(Tex.panel(rng, Color(0.22, 0.22, 0.27), amber), w.face_uv(1, 1)), true)
		terminal.set_meta("tip", "terminal")
		terminal.set_meta("prompt", w.job_prompt)
		terminal.set_meta("action", w.take_job.bind(pos))
		terminal.set_meta("gesture", "interact")
		_light(pos + Vector3(1.4, 0.8, 0.0), amber, 1.0)
