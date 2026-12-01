extends Node3D
## MIREN's garage (GAMEPLAY.md "People and interactions": the love interest, a mechanic and street racer half-raised
## by Nell; the hour-1 junk car is bought here). LOOPSIDE AUTO, an independent two-bay garage on Kiln's outer streets
## in the south-east, block (2, 2): between the outer streets u = 96 / 144 and v = 96 and the inside of the Kiln Loop,
## its forecourt opening toward the Loop. Cleaner and more loved than a chop shop.
##
## Ground floor: bay A (Miren's street racer on a two-post lift; workbench, shadow-board tool wall, tool chest,
## compressor, an engine on a stand, a tyre rack), bay B (the JUNK CAR for sale, a battered hatch in three colours;
## behind it a roller dyno with its fan and screen cart and an exhaust hose), the office (coffee corner with a sofa,
## trophies and race photos, the race-schedule board, a shop counter, the parts cage) and the stairs up to MIREN's
## ROOM over it (pallet bed, Kiln Loop posters, a desk with her helmet under the street window, a record player,
## plants, a clothes rail, fairy lights). Outside: lit fascia sign and a pole sign, roller doors (bay A half up), a
## glass-fronted office door that opens, bench and ashtray, floodlight, a side yard behind a corrugated fence.
##
## Everything is built in the site's own frame (x along Kiln's u, z along v, origin at the building's north-west
## corner, ORIGIN) by miren_kit.gd and merged per material; one StaticBody3D holds the collision. Lights go into the
## island's pool; `light` hands them to the site's materials (outdoor materials do not get the lights inside).
## No random numbers from anyone else (the kit's painters seed their own).

const Plan := preload("res://scripts/expansion/plan.gd")
const Kit := preload("res://scripts/story/miren_kit.gd")
const Doors := preload("res://scripts/doors.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")

## Kiln's ground buildings keep out of this (local u, v): block (2, 2) between its streets and the Loop.
const KEEP := [Rect2(100.0, 100.0, 40.0, 46.0)]
const ORIGIN := Vector2(112.5, 106.0)   # local (u, v) of the building's north-west corner
const NAME := "LOOPSIDE AUTO"
const JUNK_PRICE := 800                 # the hour-1 car (story: GAMEPLAY.md "THE CATCH")

const PARTS := 7          # miren_kit.gd tier the junk hatch is drawn into (taken out into `parts_car`)
const FLOOR := 0.1        # ground floor top
const SLAB := 4.4         # underside of the first floor
const UP := 4.6           # Miren's room floor
const CEIL := 7.4         # room ceiling
const ROOF := 7.6
const TOP := 8.0          # parapet
const BW := 21.0          # building along x
const BD := 15.5          # building along z (front face at z = BD, facing the Loop)

const INSIDE_AMBIENT := Vector3(0.12, 0.11, 0.13)
const OUTSIDE_AMBIENT := Vector3(0.32, 0.29, 0.42)   # kiln.gd AMBIENTS[OUTER]

var spots := {}
var w
var k                        # miren_kit.gd
var solid_body: StaticBody3D
var light_ids := []          # [pool index, inside]
var mat_sets := {}
var record_on := false
var platter: MeshInstance3D
var door_pivot: Node3D
var door_open := false
var parts_car: Node3D       # the junk hatch in bay B (its own node: hidden once you have bought it)
var parts_solid: CollisionShape3D
var parts_use: StaticBody3D
var _coffee_at := -9999.0    # Game.minutes of the last cup
var _nap_at := -9999.0


func build(world) -> void:
	w = world
	var a := deg_to_rad(Plan.KILN_ANGLE)
	position = Plan.kiln_world(ORIGIN.x, ORIGIN.y)
	rotation.y = -a
	k = Kit.new(w)
	solid_body = StaticBody3D.new()
	solid_body.name = "MirenSolid"
	add_child(solid_body)
	_materials()
	_shell()
	_front()
	_bay_a()
	_bay_b()
	_office()
	_stairs()
	_room()
	_outside()
	_yard()
	var leaf_meshes := [[k.take("door", 6), "door"], [k.take("dark", 6), "dark"]]
	var plat_meshes := [[k.take("dark", 5), "dark"], [k.take("atlas", 5), "atlas"]]
	var hatch_meshes := []   # tier PARTS: the junk hatch, drawn into its own node
	for kk in k.batches.keys():
		if str(kk).ends_with("#%d" % PARTS):
			hatch_meshes.append([k.take(str(kk).get_slice("#", 0), PARTS), str(kk).get_slice("#", 0)])
	mat_sets = k.commit(self, INSIDE_AMBIENT, OUTSIDE_AMBIENT)
	for m in leaf_meshes:
		_mover(door_pivot, m[0], m[1])
	for m in plat_meshes:
		_mover(platter, m[0], m[1])
	for m in hatch_meshes:
		_mover(parts_car, m[0], m[1])
	for mi in parts_car.get_children():
		if mi is MeshInstance3D:
			mi.visibility_range_end = Kit.NEAR_RANGE
	show_parts_car(not bool((Game.social.get("story", {}) as Dictionary).get("junk_car", false)))
	_set_record(false, true)
	_spots()


func _mover(parent: Node3D, mesh: ArrayMesh, key: String) -> void:
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = k.mats[key]
	parent.add_child(mi)


func light(_world) -> void:
	var isl = w.island
	var centre := to_global(Vector3(BW / 2.0, 3.0, BD))
	var mine := {}
	for e in light_ids:
		mine[e[0]] = e[1]
	var found := []
	for i in isl.lights_pos.size():
		var p: Vector3 = isl.lights_pos[i]
		var dd := Vector2(p.x - centre.x, p.z - centre.z).length()
		if dd < 80.0:
			found.append([dd, p, isl.lights_col[i], mine.get(i, false)])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for set_name in ["inside", "outside"]:
		var pp := PackedVector3Array()
		var cc := PackedVector3Array()
		for f in found:
			if set_name == "outside" and f[3]:
				continue
			if pp.size() >= w.MAX_LIGHTS:
				break
			pp.append(f[1])
			cc.append(f[2])
		var count := pp.size()
		while pp.size() < w.MAX_LIGHTS:
			pp.append(Vector3.ZERO)
			cc.append(Vector3.ZERO)
		for m in mat_sets.get(set_name, []):
			m.set_shader_parameter("light_pos", pp)
			m.set_shader_parameter("light_col", cc)
			m.set_shader_parameter("light_count", count)


func map_marks() -> Array:
	return [{"name": NAME, "pos": to_global(Vector3(BW / 2.0, 0.0, BD + 4.0))}]


# --- the story's hook ------------------------------------------------------------------------------

## The hour-1 car (GAMEPLAY.md "THE CATCH": the money buys your first junk car from Miren's garage). Charges JUNK_PRICE
## and hands over a drivable car on the forecourt (act1.gd `car_bought` -> `spawn_junk_car`: the DREGS, appended to
## world.cars). The hatch in bay B is then hidden (`show_parts_car`): the DREGS is that car, now out front.
## Returns true when the sale went through.
func buy_junk_car() -> bool:
	var story: Dictionary = Game.social.get("story", {})
	if bool(story.get("junk_car", false)):
		Game.message.emit("Miren: \"Yours is out front. This one's for parts.\"")
		return false
	if Game.credits < JUNK_PRICE:
		Game.message.emit("Miren: \"%d, cash. Come back when you've got it.\"" % JUNK_PRICE)
		return false
	Game.credits -= JUNK_PRICE
	show_parts_car(false)
	Game.message.emit("Miren: \"She's out front. Keys are in her. Don't make me tow you.\"")
	var act = w.get_node_or_null("Act1")
	if act != null:
		act.car_bought()
	else:
		story["junk_car"] = true
		Game.social["story"] = story
		Game.save_game()
	return true


## The junk hatch in bay B: shown while it is for sale, gone (mesh, collision, use) once it is your DREGS.
func show_parts_car(shown: bool) -> void:
	if parts_car != null:
		parts_car.visible = shown
	if parts_solid != null:
		parts_solid.disabled = not shown
	if parts_use != null:
		parts_use.collision_layer = 2 if shown else 0


func _junk_prompt() -> String:
	if bool((Game.social.get("story", {}) as Dictionary).get("junk_car", false)):
		return "%s: Look at the parts car" % _e()
	return "%s: Buy the junk car (%d cr)" % [_e(), JUNK_PRICE]


func _junk_use() -> void:
	if bool((Game.social.get("story", {}) as Dictionary).get("junk_car", false)):
		_look_junk()
	else:
		buy_junk_car()


func _look_junk() -> void:
	if bool((Game.social.get("story", {}) as Dictionary).get("junk_car", false)):
		Game.message.emit("The battered hatch in bay two: Miren's parts car now. Half of yours came out of it.")
		return
	Game.message.emit("A battered hatch: blue doors, a brown back end, a primer bonnet, one odd wheel. The card on the dash says %d cr. Miren says it runs. Mostly." % JUNK_PRICE)


# --- materials -------------------------------------------------------------------------------------

func _materials() -> void:
	var isl = w.island
	# outside
	k.itex("ext_block", "concrete", Color(0.5, 0.49, 0.45), 3.0, false)
	k.def("ext_clad", isl.defs["kn_corrugated"]["tex"], 3.0, Color(0.82, 0.86, 0.84), 0.0, 0.0, false)
	k.itex("ext_trim", "metal", Color(0.22, 0.23, 0.24), 1.5, false)
	k.itex("roof", "concrete", Color(0.3, 0.3, 0.29), 3.0, false)
	k.itex("apron", "concrete", Color(0.4, 0.39, 0.37), 3.0, false)
	k.def("line", Kit.flat(Color(0.66, 0.64, 0.58)), 1.0, Color.WHITE, 0.0, 0.0, false)
	k.def("shutter", isl.defs["kn_shutter"]["tex"], 2.0, Color.WHITE, 0.0, 0.0, false)
	k.def("sign", _sign_tex(), 1.0, Color.WHITE, 0.0, 0.0, false)
	k.def("lamp_out", Kit.flat(Color(1.0, 0.8, 0.55), true), 1.0, Color.WHITE, 0.0, 0.0, false)
	k.def("flood", Kit.flat(Color(0.88, 0.92, 1.0), true), 1.0, Color.WHITE, 0.0, 0.0, false)
	k.def("fence", isl.defs["kn_corrugated"]["tex"], 3.0, Color(0.7, 0.66, 0.6), 0.0, 0.0, false)
	k.itex("o_steel", "metal", Color(0.46, 0.47, 0.48), 1.5, false)
	k.itex("o_wood", "grain", Color(0.4, 0.31, 0.22), 1.0, false)
	k.itex("o_rubber", "plastic", Color(0.08, 0.08, 0.085), 1.0, false)
	k.itex("o_plant", "plant", Color(0.28, 0.38, 0.24), 0.8, false)
	k.itex("o_pot", "plastic", Color(0.36, 0.34, 0.31), 1.0, false)
	k.itex("o_rust", "rust", Color(0.4, 0.27, 0.18), 1.5, false)
	k.itex("tarp", "fabric", Color(0.3, 0.33, 0.3), 1.5, false)
	k.def("stain", _stain_tex(), 1.0, Color.WHITE, 0.0, 0.5, false)
	k.def("atlas_out", Kit.paint_atlas(), 1.0, Color.WHITE, 0.0, 0.0, false)
	k.def("glass_out", Kit.dirty_glass(), 1.2, Color.WHITE, 0.0, 0.5, false)
	# inside
	k.itex("floor", "concrete", Color(0.4, 0.39, 0.37), 3.0)
	k.itex("tile", "tile", Color(0.42, 0.4, 0.36), 2.0)
	k.itex("wall_in", "plaster", Color(0.6, 0.58, 0.53), 3.0)
	k.itex("wall_low", "plaster", Color(0.33, 0.37, 0.35), 3.0)
	k.itex("ceil", "metal", Color(0.3, 0.31, 0.32), 2.0)
	k.itex("plaster", "plaster", Color(0.66, 0.64, 0.6), 3.0)
	k.itex("wood_floor", "planks", Color(0.4, 0.29, 0.2), 2.4)
	k.itex("wood", "grain", Color(0.46, 0.34, 0.22), 1.0)
	k.itex("pallet", "grain", Color(0.55, 0.45, 0.32), 1.0)
	k.itex("steel", "metal", Color(0.52, 0.53, 0.54), 1.5)
	k.itex("dark", "metal", Color(0.13, 0.13, 0.14), 1.5)
	k.itex("red", "plastic", Color(0.46, 0.31, 0.28), 1.0)
	k.itex("lift", "metal", Color(0.36, 0.38, 0.34), 1.5)
	k.def("hazard", isl.defs["hazard"]["tex"], 1.0)
	k.itex("rubber", "plastic", Color(0.07, 0.07, 0.075), 1.0)
	k.itex("sofa", "fabric", Color(0.28, 0.32, 0.33), 1.0)
	k.itex("sheet", "sheet", Color(0.62, 0.6, 0.56), 1.0)
	k.itex("blanket", "fabric", Color(0.44, 0.31, 0.24), 1.0)
	k.itex("rug", "fabric", Color(0.36, 0.3, 0.27), 1.2)
	k.itex("cloth", "fabric", Color(0.3, 0.34, 0.38), 1.0)
	k.itex("leather", "plastic", Color(0.17, 0.15, 0.14), 1.0)
	k.itex("plant", "plant", Color(0.3, 0.4, 0.24), 0.8)
	k.itex("pot", "plastic", Color(0.42, 0.3, 0.24), 1.0)
	k.itex("card", "plastic", Color(0.5, 0.4, 0.28), 1.0)
	k.itex("brass", "metal", Color(0.52, 0.47, 0.36), 1.0)
	k.itex("helmet", "plastic", Color(0.74, 0.72, 0.67), 1.0)
	k.def("atlas", Kit.paint_atlas(), 1.0)
	k.def("mesh", Kit.wire_mesh(), 1.0, Color.WHITE, 0.0, 0.5)
	k.def("glass", Kit.dirty_glass(), 1.2, Color.WHITE, 0.0, 0.5)
	k.def("tube", Kit.flat(Color(0.88, 0.93, 1.0), true), 1.0)
	k.def("bulb", Kit.flat(Color(1.0, 0.78, 0.5), true), 1.0)
	k.def("fairy", Kit.flat(Color(1.0, 0.72, 0.4)), 1.0, Color.WHITE, 0.15)
	k.def("led", Kit.flat(Color(0.9, 0.3, 0.15)), 1.0, Color.WHITE, 0.0)
	k.def("door", Doors.leaf("flat", Color(1.0, 0.62, 0.25)), 1.0)
	# cars
	k.def("mr_tyre", ITex.get_tex("mr_rubber", "plastic", Color(0.07, 0.07, 0.075)), 1.0)
	k.itex("mr_trim", "plastic", Color(0.1, 0.1, 0.11), 1.0)
	k.def("mr_dark", Kit.flat(Color(0.03, 0.03, 0.035)), 1.0)
	k.def("mr_under", Kit.flat(Color(0.06, 0.06, 0.06)), 1.0)
	k.def("mr_plate", Kit.flat(Color(0.7, 0.68, 0.6)), 1.0)
	k.itex("mr_glass", "glass", Color(0.12, 0.14, 0.16), 1.5)
	k.def("mr_head", Kit.flat(Color(0.72, 0.7, 0.64)), 1.0)
	k.def("mr_tail", Kit.flat(Color(0.36, 0.08, 0.06)), 1.0)
	k.itex("mr_rim", "metal", Color(0.42, 0.4, 0.36), 1.0)
	k.itex("mr_rim2", "metal", Color(0.2, 0.2, 0.19), 1.0)
	k.itex("p_racer", "metal", Color(0.17, 0.21, 0.23), 1.5)
	k.itex("p_stripe", "plastic", Color(0.62, 0.58, 0.5), 1.0)
	k.itex("p_blue", "metal", Color(0.33, 0.38, 0.42), 1.5)
	k.itex("p_brown", "metal", Color(0.44, 0.33, 0.27), 1.5)
	k.itex("p_primer", "plastic", Color(0.5, 0.5, 0.47), 1.5)
	k.itex("rust", "rust", Color(0.4, 0.25, 0.15), 1.0)


## The fascia's lightbox: a warm diffuser (self-lit) with the garage's name in dark invented script, tube bands,
## a pictogram square at the left, dirt along the bottom. 512 x 128.
func _sign_tex() -> ImageTexture:
	var r := RandomNumberGenerator.new()
	r.seed = 81203
	var img := Image.create(512, 128, false, Image.FORMAT_RGBA8)
	var lit := Color(0.98, 0.86, 0.62, 0.0)
	img.fill(lit)
	for y in 128:   # tube bands: brighter rows over each tube
		var b := 0.86 + 0.14 * pow(absf(sin(float(y) / 128.0 * PI * 3.0)), 3.0)
		img.fill_rect(Rect2i(0, y, 512, 1), Color(lit.r * b, lit.g * b, lit.b * b, 0.0))
	var ink := Color(0.12, 0.1, 0.09, 1.0)
	# pictogram: a dark square with a lit wedge car
	img.fill_rect(Rect2i(14, 14, 100, 100), ink)
	for x in range(24, 104):
		var t := float(x - 24) / 80.0
		var top := int(76 - 22 * sin(t * PI) * (1.0 - t * 0.35))
		img.fill_rect(Rect2i(x, top, 1, 86 - top), Color(1.0, 0.66, 0.3, 0.0))
	for c in [Vector2i(42, 88), Vector2i(88, 88)]:
		img.fill_rect(Rect2i(c.x - 8, c.y - 8, 16, 16), ink)
	# the name: big strokes on a 3 x 4 grid, 9 glyphs
	var x := 136
	for g in 9:
		if g == 6:
			x += 18
		var gw := 30
		var gh := 76
		for s in r.randi_range(2, 4):
			var a := Vector2(x + r.randi_range(0, 2) * gw / 2.0, 26 + r.randi_range(0, 3) * gh / 3.0)
			var b := Vector2(x + r.randi_range(0, 2) * gw / 2.0, 26 + r.randi_range(0, 3) * gh / 3.0)
			if a.distance_to(b) < 2.0:
				b = a + Vector2(0, gh)
			var n := int(a.distance_to(b))
			for kk in n + 1:
				var p := a.lerp(b, float(kk) / n)
				img.fill_rect(Rect2i(int(p.x) - 4, int(p.y) - 4, 9, 9), ink)
		x += gw + 10
	# small script under the name
	for g in 26:
		var gx := 140 + g * 13
		for s in 2:
			var a := Vector2(gx + r.randi_range(0, 2) * 4, 108 + r.randi_range(0, 2) * 5)
			var b := Vector2(gx + r.randi_range(0, 2) * 4, 108 + r.randi_range(0, 2) * 5)
			var n := maxi(1, int(a.distance_to(b)))
			for kk in n + 1:
				var p := a.lerp(b, float(kk) / n)
				img.fill_rect(Rect2i(int(p.x), int(p.y), 2, 2), Color(0.35, 0.22, 0.14, 1.0))
	# grime: specks and a dirty bottom edge (opaque, so not lit)
	for kk in 500:
		var px := r.randi_range(0, 511)
		var py := int(128.0 - pow(r.randf(), 2.0) * 40.0)
		img.fill_rect(Rect2i(px, clampi(py, 0, 127), r.randi_range(1, 3), 1), Color(0.3, 0.26, 0.2, 1.0))
	img.fill_rect(Rect2i(0, 0, 512, 4), Color(0.16, 0.16, 0.17, 1.0))
	img.fill_rect(Rect2i(0, 124, 512, 4), Color(0.16, 0.16, 0.17, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## An oil stain: a soft blob kept (alpha 1), the rest cut away.
func _stain_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var n := FastNoiseLite.new()
	n.seed = 4242
	n.frequency = 0.09
	for y in 64:
		for x in 64:
			var d := Vector2(x - 32, y - 32).length() / 30.0 + n.get_noise_2d(x, y) * 0.45
			if d < 0.85:
				var v := 0.07 + 0.06 * clampf(d, 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v * 0.95, v * 0.9, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- helpers ---------------------------------------------------------------------------------------

func _solid(c: Vector3, s: Vector3, rot := 0.0) -> void:
	_solid_basis(c, s, Basis(Vector3.UP, rot))


func _solid_basis(c: Vector3, s: Vector3, b: Basis) -> void:
	var shape := BoxShape3D.new()
	shape.size = s
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(b, c)
	solid_body.add_child(cs)


func _solids(list: Array) -> void:
	for p in list:
		_solid(p[0], p[1])


## A usable thing: a body the player's ray finds (layer 2: the body walks through it).
func _use(c: Vector3, s: Vector3, prompt: Callable, action: Callable, tip := "use", metas := {}, parent: Node3D = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = s
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = c
	b.set_meta("prompt", prompt)
	b.set_meta("action", action)
	b.set_meta("tip", tip)
	for m in metas:
		b.set_meta(m, metas[m])
	(parent if parent != null else self).add_child(b)
	return b


func _lamp(p: Vector3, col: Color, strength: float, inside: bool) -> void:
	var isl = w.island
	light_ids.append([isl.lights_pos.size(), inside])
	isl._light(to_global(p), col, strength)


## A world heading (radians, as `rotation.y`) for a direction in the site's frame.
func _heading(d: Vector3) -> float:
	var g := global_transform.basis * d
	return atan2(g.x, g.z)


func _spot(p: Vector3, d: Vector3) -> Vector4:
	var g := to_global(p)
	return Vector4(g.x, g.y, g.z, _heading(d))


func _e() -> String:
	return Game.prompt_key("interact")


# --- the shell -------------------------------------------------------------------------------------

func _shell() -> void:
	var T := 0.25
	# north (back) wall, west wall
	_solids(k.wall(true, 0.0, BW, 0.0, TOP, 0.0, T, [], "ext_block", "wall_in", -1.0))
	_solids(k.wall(false, T, BD - T, 0.0, TOP, 0.0, T, [], "ext_block", "wall_in", -1.0))
	# east wall: the room's window over the street
	_solids(k.wall(false, T, BD - T, 0.0, TOP, BW - T, BW, [[1.8, 4.4, UP + 0.7, UP + 2.2]], "ext_block", "wall_in", 1.0))
	# front: bays (clad above), office door and window, room window
	_solids(k.wall(true, 0.0, 13.9, 0.0, UP, BD - T, BD, [[0.8, 6.2, 0.0, 3.6], [7.4, 12.8, 0.0, 3.6]], "ext_block", "wall_in", 1.0))
	_solids(k.wall(true, 0.0, 13.9, UP, TOP, BD - T, BD, [], "ext_clad", "wall_in", 1.0))
	_solids(k.wall(true, 13.9, BW, 0.0, TOP, BD - T, BD, [[14.5, 15.78, 0.0, 2.44], [16.2, 20.2, 0.95, 2.7], [15.0, 18.5, UP + 0.8, UP + 2.3]],
		"ext_block", "wall_in", 1.0))
	# partition between the bays and the office: open at the back (z < 5) downstairs, closed upstairs
	_solids(k.wall(false, 5.0, BD - T, FLOOR, SLAB, 13.8, 14.0, [], "wall_in", "wall_in", 1.0, 0.1, Kit.NEAR))
	_solids(k.wall(false, T, BD - T, UP, CEIL, 13.8, 14.0, [], "wall_in", "wall_in", 1.0, 0.1, Kit.NEAR))
	# floors
	k.box("floor", Vector3(6.95, FLOOR / 2.0, BD / 2.0), Vector3(13.4, FLOOR, BD - 2 * T), Kit.FAR, 0.0, 2.0, ["bottom"])
	k.box("tile", Vector3(17.375, FLOOR / 2.0, BD / 2.0), Vector3(6.75, FLOOR, BD - 2 * T), Kit.FAR, 0.0, 2.0, ["bottom"])
	_solid(Vector3(BW / 2.0, FLOOR / 2.0, BD / 2.0), Vector3(BW, FLOOR, BD))
	# first floor: closed over the bays, the room's floor over the office with the stair hole (x 19.4.., z 7.4..14.9)
	k.box("ceil", Vector3(7.125, (SLAB + UP) / 2.0, BD / 2.0), Vector3(13.75, UP - SLAB, BD - 2 * T), Kit.FAR, 0.0, 2.0, ["top"])
	for p in [[14.0, 19.4, T, BD - T], [19.4, BW - T, T, 7.4], [19.4, BW - T, 14.9, BD - T]]:
		var c := Vector3((p[0] + p[1]) / 2.0, 0.0, (p[2] + p[3]) / 2.0)
		var s := Vector3(p[1] - p[0], 0.0, p[3] - p[2])
		k.box("plaster", Vector3(c.x, SLAB + 0.05, c.z), Vector3(s.x, 0.1, s.z), Kit.FAR, 0.0, 2.0, ["top"])
		k.box("wood_floor", Vector3(c.x, UP - 0.05, c.z), Vector3(s.x, 0.1, s.z), Kit.FAR, 0.0, 2.0, ["bottom"])
		_solid(Vector3(c.x, (SLAB + UP) / 2.0, c.z), Vector3(s.x, UP - SLAB, s.z))
	_solid(Vector3(7.0, (SLAB + UP) / 2.0, BD / 2.0), Vector3(14.0, UP - SLAB, BD))
	# hole's edge trim
	k.box("dark", Vector3(19.4, SLAB + 0.1, 11.15), Vector3(0.04, 0.2, 7.5), Kit.NEAR)
	# roof
	k.box("plaster", Vector3(17.375, CEIL + 0.05, BD / 2.0), Vector3(6.75, 0.1, BD - 2 * T), Kit.FAR, 0.0, 2.0, ["top"])
	k.box("roof", Vector3(BW / 2.0, ROOF - 0.05, BD / 2.0), Vector3(BW - 2 * T, 0.1, BD - 2 * T), Kit.FAR, 0.0, 2.0, ["bottom"])
	_solid(Vector3(BW / 2.0, (CEIL + ROOF) / 2.0, BD / 2.0), Vector3(BW, ROOF - CEIL, BD))
	# coping round the parapet
	for e in [[Vector3(BW / 2.0, TOP + 0.04, T / 2.0), Vector3(BW + 0.1, 0.08, T + 0.1)], [Vector3(BW / 2.0, TOP + 0.04, BD - T / 2.0), Vector3(BW + 0.1, 0.08, T + 0.1)],
			[Vector3(T / 2.0, TOP + 0.04, BD / 2.0), Vector3(T + 0.1, 0.08, BD)], [Vector3(BW - T / 2.0, TOP + 0.04, BD / 2.0), Vector3(T + 0.1, 0.08, BD)]]:
		k.box("ext_trim", e[0], e[1], Kit.FAR)
	# a plinth band round the foot of the outside walls
	k.box("ext_trim", Vector3(BW / 2.0, 0.25, -0.02), Vector3(BW + 0.04, 0.5, 0.05), Kit.FAR)
	k.box("ext_trim", Vector3(-0.02, 0.25, BD / 2.0), Vector3(0.05, 0.5, BD), Kit.FAR)
	# the bays' inside: a painted dado, steel beams under the deck, the roller drums behind the lintels
	k.box("wall_low", Vector3(T + 0.011, 0.7, BD / 2.0), Vector3(0.02, 1.2, BD - 2 * T), Kit.NEAR)
	k.box("wall_low", Vector3(7.0, 0.7, T + 0.011), Vector3(13.5, 1.2, 0.02), Kit.NEAR)
	k.box("wall_low", Vector3(13.789, 0.7, 10.1), Vector3(0.02, 1.2, 10.2), Kit.NEAR)
	for z in [3.5, 7.5, 11.5]:
		k.box("dark", Vector3(7.0, SLAB - 0.1, z), Vector3(13.5, 0.2, 0.12), Kit.NEAR)
		k.box("dark", Vector3(7.0, SLAB - 0.19, z), Vector3(13.5, 0.02, 0.24), Kit.NEAR)
	for d in [[0.8, 6.2], [7.4, 12.8]]:
		var cx: float = (d[0] + d[1]) / 2.0
		k.cyl("dark", Vector3(d[0], 3.92, BD - T - 0.28), Vector3.RIGHT, 0.26, d[1] - d[0], 12, Kit.NEAR)
		k.box("steel", Vector3(cx, 3.6, BD - T - 0.03), Vector3(d[1] - d[0] + 0.2, 0.08, 0.06), Kit.NEAR)
		for side in [d[0] - 0.05, d[1] + 0.05]:   # guide rails
			k.box("steel", Vector3(side, 1.8, BD - T - 0.05), Vector3(0.08, 3.6, 0.1), Kit.NEAR)
	# tube lights over the bays and the bench
	for p in [Vector3(3.5, 4.22, 6.0), Vector3(3.5, 4.22, 11.5), Vector3(10.1, 4.22, 6.0), Vector3(10.1, 4.22, 11.5), Vector3(3.0, 4.22, 1.6)]:
		k.box("steel", p + Vector3(0, 0.07, 0), Vector3(0.22, 0.06, 1.4), Kit.NEAR)
		k.box("tube", p, Vector3(0.08, 0.05, 1.3), Kit.NEAR)
		k.bar("dark", p + Vector3(0, 0.1, -0.5), Vector3(p.x, SLAB, p.z - 0.5), 0.008, Kit.NEAR)
		k.bar("dark", p + Vector3(0, 0.1, 0.5), Vector3(p.x, SLAB, p.z + 0.5), 0.008, Kit.NEAR)
	_lamp(Vector3(3.5, 3.9, 8.7), Color(0.86, 0.92, 1.0), 0.9, true)
	_lamp(Vector3(10.1, 3.9, 8.7), Color(0.86, 0.92, 1.0), 0.9, true)
	_lamp(Vector3(3.0, 3.3, 1.8), Color(0.86, 0.92, 1.0), 0.45, true)


# --- the front -------------------------------------------------------------------------------------

func _front() -> void:
	var F := BD
	# fascia lightbox over the bays
	k.box("ext_trim", Vector3(6.8, 4.1, F + 0.09), Vector3(11.8, 0.78, 0.18), Kit.FAR)
	k.panel("sign", Vector3(6.8, 4.1, F + 0.185), Vector3(0, 0, 1), 11.4, 0.6, Rect2(0, 0, 1, 1), Kit.FAR)
	_lamp(Vector3(6.8, 4.0, F + 1.2), Color(1.0, 0.8, 0.52), 0.85, false)
	# gooseneck lamps over the doors
	for x in [3.5, 10.1]:
		k.bar("ext_trim", Vector3(x, 5.0, F), Vector3(x, 5.0, F + 0.55), 0.025, Kit.FAR, 6)
		k.bar("ext_trim", Vector3(x, 5.0, F + 0.55), Vector3(x, 4.78, F + 0.62), 0.025, Kit.FAR, 6)
		k.cyl("ext_trim", Vector3(x, 4.62, F + 0.62), Vector3.UP, 0.22, 0.16, 10, Kit.FAR, true, 0.06)
		k.cyl("lamp_out", Vector3(x, 4.6, F + 0.62), Vector3.UP, 0.12, 0.02, 8, Kit.FAR)
		_lamp(Vector3(x, 4.3, F + 0.9), Color(1.0, 0.72, 0.42), 0.5, false)
	# bay A's shutter half up (walk under it), bay B's rolled away
	k.panel("shutter", Vector3(3.5, 3.05, F - 0.12), Vector3(0, 0, 1), 5.4, 1.1, Rect2(0, 0, 2.7, 0.55), Kit.FAR)
	k.panel("shutter", Vector3(3.5, 3.05, F - 0.14), Vector3(0, 0, -1), 5.4, 1.1, Rect2(0, 0, 2.7, 0.55), Kit.NEAR)
	k.box("ext_trim", Vector3(3.5, 2.48, F - 0.13), Vector3(5.4, 0.06, 0.06), Kit.FAR)
	k.box("dark", Vector3(4.6, 2.3, F - 0.13), Vector3(0.05, 0.36, 0.02), Kit.NEAR)   # the pull strap
	_solid(Vector3(3.5, 3.05, F - 0.13), Vector3(5.4, 1.1, 0.05))
	# the office door: frame, and a leaf on a hinge that opens (tier 6 is taken for the moving leaf)
	var foot := Vector3(15.14, FLOOR, F - 0.12)
	Doors.frame(func(p: Vector3, s: Vector3, m) -> void: k.box(m, p, s, Kit.NEAR), "steel", "bulb", foot, false, 1.0, 2.1, 0.28)
	door_pivot = Node3D.new()
	door_pivot.name = "OfficeDoor"
	door_pivot.position = Vector3(14.64, FLOOR, F - 0.12)
	add_child(door_pivot)
	k.panel("door", Vector3(0.5, 1.05, 0.026), Vector3(0, 0, 1), 1.0, 2.1, Rect2(0, 0, 1, 1), 6)
	k.panel("door", Vector3(0.5, 1.05, -0.026), Vector3(0, 0, -1), 1.0, 2.1, Rect2(1, 0, -1, 1), 6)
	k.box("dark", Vector3(0.5, 2.09, 0.0), Vector3(1.0, 0.02, 0.05), 6)
	k.box("dark", Vector3(0.99, 1.05, 0.0), Vector3(0.02, 2.1, 0.05), 6)
	var leaf := StaticBody3D.new()
	var ls := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(1.0, 2.1, 0.06)
	ls.shape = lb
	ls.position = Vector3(0.5, 1.05, 0.0)
	leaf.add_child(ls)
	door_pivot.add_child(leaf)
	var dp := func() -> String: return "%s: %s door" % [_e(), "Close" if door_open else "Open"]
	_use(Vector3(0.5, 1.1, 0.0), Vector3(1.0, 2.0, 0.2), dp, _toggle_door, "use", {}, door_pivot)
	# office window: grille outside, dirty glass, frame and sills
	k.panel("glass_out", Vector3(18.2, 1.825, F - 0.1), Vector3(0, 0, 1), 4.0, 1.75, Rect2(0, 0, 3.3, 1.45), Kit.FAR)
	k.panel("glass", Vector3(18.2, 1.825, F - 0.11), Vector3(0, 0, -1), 4.0, 1.75, Rect2(0, 0, 3.3, 1.45), Kit.NEAR)
	for x in [16.2, 18.2, 20.2]:
		k.box("ext_trim", Vector3(x, 1.825, F - 0.1), Vector3(0.06, 1.75, 0.08), Kit.FAR)
	k.box("ext_trim", Vector3(18.2, 0.92, F + 0.06), Vector3(4.2, 0.06, 0.2), Kit.FAR)
	for i in 27:
		var x := 16.3 + i * 0.148
		k.box("ext_trim", Vector3(x, 1.825, F + 0.07), Vector3(0.022, 1.8, 0.022), Kit.FAR)
	for y in [1.1, 2.6]:
		k.box("ext_trim", Vector3(18.2, y, F + 0.07), Vector3(4.0, 0.04, 0.03), Kit.FAR)
	# the room's window over the forecourt
	_window(Vector3(16.75, UP + 1.55, F - 0.125), Vector3(0, 0, 1), 3.5, 1.5)
	# AC unit on the front by the room window, a drip stain under it
	k.cbox("o_steel", Vector3(19.7, UP + 1.3, F + 0.3), Vector3(0.9, 0.6, 0.5), 0.03, Kit.FAR)
	k.cyl("ext_trim", Vector3(19.55, UP + 1.3, F + 0.551), Vector3(0, 0, 1), 0.22, 0.01, 12, Kit.FAR)
	for y in [UP + 1.05, UP + 1.55]:
		k.bar("ext_trim", Vector3(19.3, y, F), Vector3(19.3, y - 0.2, F + 0.5), 0.02, Kit.FAR)
		k.bar("ext_trim", Vector3(20.1, y, F), Vector3(20.1, y - 0.2, F + 0.5), 0.02, Kit.FAR)
	# downpipes
	for x in [0.15, BW - 0.15]:
		k.cyl("ext_trim", Vector3(x, 0.05, F + 0.1), Vector3.UP, 0.06, TOP - 0.1, 8, Kit.FAR)
	# floodlight on the corner, over the forecourt
	k.bar("ext_trim", Vector3(BW - 0.4, 6.6, F), Vector3(BW - 0.4, 6.6, F + 0.4), 0.03, Kit.FAR)
	k.cbox("ext_trim", Vector3(BW - 0.4, 6.5, F + 0.5), Vector3(0.5, 0.36, 0.22), 0.03, Kit.FAR)
	k.panel("flood", Vector3(BW - 0.4, 6.42, F + 0.612), Vector3(0, -0.5, 1).normalized(), 0.42, 0.26, Rect2(0, 0, 1, 1), Kit.FAR)
	_lamp(Vector3(18.5, 5.6, F + 3.5), Color(0.82, 0.9, 1.0), 0.65, false)


## A window in a wall (frame, mullion, dirty glass both sides, sills) facing `n` (one of +-x, +-z).
func _window(c: Vector3, n: Vector3, wd: float, ht: float) -> void:
	var along := Vector3(absf(n.z), 0, absf(n.x))
	var uvr := Rect2(0, 0, wd / 1.2, ht / 1.2)
	k.panel("glass_out", c + n * 0.01, n, wd, ht, uvr, Kit.FAR)
	k.panel("glass", c - n * 0.01, -n, wd, ht, uvr, Kit.NEAR)
	for e in [-0.5, 0.0, 0.5]:
		k.box("ext_trim", c + along * wd * e, along * 0.06 + Vector3(0, ht, 0) + n.abs() * 0.08, Kit.FAR)
	for e in [-0.5, 0.5]:
		k.box("ext_trim", c + Vector3(0, ht * e, 0), along * wd + Vector3(0, 0.06, 0) + n.abs() * 0.08, Kit.FAR)
	k.box("ext_trim", c + Vector3(0, -ht / 2.0 - 0.05, 0) + n * 0.15, along * (wd + 0.2) + Vector3(0, 0.05, 0) + n.abs() * 0.18, Kit.FAR)
	k.box("wood", c + Vector3(0, -ht / 2.0 - 0.03, 0) - n * 0.2, along * (wd + 0.1) + Vector3(0, 0.04, 0) + n.abs() * 0.22, Kit.NEAR)


func _toggle_door() -> void:
	door_open = not door_open
	var tw := create_tween()
	tw.tween_property(door_pivot, "rotation:y", deg_to_rad(100.0) if door_open else 0.0, 0.45)


# --- bay A: Miren's racer on the lift, the bench -----------------------------------------------------

const RACER := {
	"L": 4.3, "hw": 0.9, "wb": 2.55, "r": 0.31, "wd": 0.24, "flare": 0.06,
	"stations": [[-2.15, 0.84, 0.26, 0.8], [-1.95, 0.9, 0.22, 0.86], [-0.3, 0.9, 0.2, 0.86], [1.2, 0.9, 0.2, 0.74], [1.9, 0.86, 0.2, 0.62], [2.15, 0.78, 0.22, 0.5]],
	"greenhouse": [-1.5, 0.95, -1.0, 0.1, 0.84, 1.24, 0.14],
	"glass": "mr_glass", "rim": "mr_rim", "head": "mr_head", "tail": "mr_tail",
}

const HATCH := {
	"L": 3.8, "hw": 0.83, "wb": 2.4, "r": 0.29, "wd": 0.18, "flare": 0.0,
	"stations": [[-1.9, 0.78, 0.36, 0.84], [-1.72, 0.83, 0.32, 0.9], [-0.2, 0.83, 0.3, 0.92], [1.15, 0.83, 0.3, 0.86], [1.72, 0.8, 0.32, 0.74], [1.9, 0.74, 0.38, 0.66]],
	"greenhouse": [-1.62, 1.05, -1.45, 0.15, 0.9, 1.42, 0.1],
	"glass": "mr_glass", "rim": "mr_rim2", "odd_rim": "mr_rim", "head": "mr_head", "tail": "mr_tail",
}


func _bay_a() -> void:
	var cx := 3.5
	var cz := 9.8
	var lift := 1.25
	# the racer, nose to the back wall
	var spec := RACER.duplicate()
	spec["paint"] = func(_seg: int, _side: int) -> String: return "p_racer"
	k.car(spec, Vector3(cx, FLOOR, cz), PI, lift)
	var b := Basis(Vector3.UP, PI)
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(cx, FLOOR + lift, cz) + b * Vector3(x, y, z)
	# bone stripe over the roof and bonnet, roundels on the doors, wing, splitter, exhaust
	k.box("p_stripe", P.call(0, 0.865, 0.6), Vector3(0.36, 0.012, 1.2), Kit.NEAR)
	k.box("p_stripe", P.call(0, 1.262, -0.45), Vector3(0.36, 0.012, 1.0), Kit.NEAR)
	for side in [-1.0, 1.0]:
		k.panel("atlas", P.call(side * 0.906, 0.54, -0.3), b * Vector3(side, 0, 0), 0.42, 0.42, Kit.cell(Kit.C_ROUNDEL), Kit.NEAR)
		k.bar("dark", P.call(side * 0.5, 0.86, -1.85), P.call(side * 0.5, 1.12, -1.95), 0.025, Kit.NEAR)
		k.box("dark", P.call(side * 0.8, 1.14, -1.95), Vector3(0.02, 0.16, 0.36), Kit.NEAR)
	k.box("dark", P.call(0, 1.16, -1.95), Vector3(1.6, 0.035, 0.32), Kit.NEAR)
	k.box("dark", P.call(0, 0.2, 2.18), Vector3(1.66, 0.03, 0.22), Kit.NEAR)
	k.cyl("steel", P.call(0.5, 0.3, -2.0), b * Vector3(0, 0, -1), 0.05, 0.25, 8, Kit.NEAR)
	_solid(Vector3(cx, FLOOR + lift + 0.6, cz), Vector3(1.9, 0.9, 4.3))
	# the lift: two posts, a crossbar, carriages and arms under the sills
	for side in [-1.0, 1.0]:
		var px: float = cx + side * 1.48
		k.cbox("lift", Vector3(px, FLOOR + 1.85, cz), Vector3(0.3, 3.7, 0.34), 0.03, Kit.NEAR)
		k.box("hazard", Vector3(px - side * 0.151, FLOOR + 0.9, cz), Vector3(0.01, 1.4, 0.3), Kit.NEAR)
		k.box("lift", Vector3(px, FLOOR + 0.02, cz), Vector3(0.6, 0.04, 0.6), Kit.NEAR)
		k.cbox("dark", Vector3(px - side * 0.2, FLOOR + lift + 0.1, cz), Vector3(0.18, 0.5, 0.3), 0.02, Kit.NEAR)
		for dz in [-0.95, 0.95]:
			k.bar("dark", Vector3(px - side * 0.25, FLOOR + lift + 0.02, cz), Vector3(cx + side * 0.6, FLOOR + lift + 0.12, cz + dz), 0.04, Kit.NEAR)
			k.cyl("rubber", Vector3(cx + side * 0.6, FLOOR + lift + 0.12, cz + dz), Vector3.UP, 0.07, 0.06, 8, Kit.NEAR)
		_solid(Vector3(px, FLOOR + 1.85, cz), Vector3(0.3, 3.7, 0.34))
	k.box("lift", Vector3(cx, FLOOR + 3.75, cz), Vector3(3.26, 0.16, 0.2), Kit.NEAR)
	k.box("dark", Vector3(cx + 1.3, FLOOR + 1.3, cz + 0.18), Vector3(0.12, 0.22, 0.06), Kit.NEAR)   # control box
	k.cbox("dark", Vector3(cx, FLOOR + 0.03, cz + 1.9), Vector3(0.45, 0.05, 1.0), 0.01, Kit.NEAR)    # creeper
	for dz in [-0.4, 0.4]:
		for dx in [-0.18, 0.18]:
			k.cyl("rubber", Vector3(cx + dx, FLOOR, cz + 1.9 + dz), Vector3.UP, 0.03, 0.01, 6, Kit.NEAR)
	_use(Vector3(cx, FLOOR + lift + 0.6, cz), Vector3(2.0, 1.1, 4.4), func() -> String: return "%s: Look at the racer" % _e(),
		func() -> void: Game.message.emit("Miren's racer, up on the lift. Gunmetal with a bone stripe, a number on the doors, every bolt marked with paint. Don't touch."))
	# back wall: workbench, shadow board, shelf, vice, tool chest, compressor
	k.cbox("wood", Vector3(2.5, FLOOR + 0.9, 0.62), Vector3(4.0, 0.06, 0.7), 0.01)
	for x in [0.6, 4.4]:
		for z in [0.35, 0.9]:
			k.box("steel", Vector3(x, FLOOR + 0.44, z), Vector3(0.05, 0.88, 0.05))
	k.box("wood", Vector3(2.5, FLOOR + 0.2, 0.62), Vector3(3.9, 0.03, 0.6))
	_solid(Vector3(2.5, FLOOR + 0.47, 0.62), Vector3(4.0, 0.94, 0.7))
	for i in 3:
		k.panel("atlas", Vector3(1.17 + i * 1.33, FLOOR + 1.75, 0.262), Vector3(0, 0, 1), 1.3, 1.1, Kit.cell(Kit.C_PEGS))
	k.box("wood", Vector3(2.5, FLOOR + 2.55, 0.4), Vector3(4.0, 0.04, 0.3))
	for i in 9:
		var x := 0.8 + i * 0.42
		k.cyl("red" if i % 3 == 0 else ("steel" if i % 3 == 1 else "pot"), Vector3(x, FLOOR + 2.57, 0.4), Vector3.UP, 0.07, 0.18 + (i % 2) * 0.06, 8)
	k.cbox("dark", Vector3(4.1, FLOOR + 1.0, 0.62), Vector3(0.2, 0.14, 0.16), 0.02)
	k.cbox("dark", Vector3(4.1, FLOOR + 1.12, 0.62), Vector3(0.06, 0.1, 0.24), 0.01)
	k.bar("steel", Vector3(4.1, FLOOR + 1.0, 0.45), Vector3(4.1, FLOOR + 1.0, 0.95), 0.012)
	# a few tools on the bench, a lamp clamped to it
	k.box("steel", Vector3(1.3, FLOOR + 0.94, 0.7), Vector3(0.28, 0.02, 0.04), Kit.NEAR, 0.4)
	k.box("red", Vector3(1.8, FLOOR + 0.95, 0.55), Vector3(0.18, 0.05, 0.05), Kit.NEAR, -0.2)
	k.cbox("card", Vector3(2.9, FLOOR + 1.02, 0.5), Vector3(0.4, 0.18, 0.3), 0.01)
	k.cyl("steel", Vector3(0.9, FLOOR + 0.93, 0.5), Vector3.UP, 0.06, 0.15, 8)
	# rolling tool chest
	k.cbox("red", Vector3(5.35, FLOOR + 0.55, 0.62), Vector3(0.95, 1.0, 0.6), 0.03)
	k.cbox("red", Vector3(5.35, FLOOR + 1.3, 0.6), Vector3(0.95, 0.46, 0.52), 0.03)
	for j in 7:
		var y := FLOOR + 0.18 + j * 0.13 + (0.24 if j > 5 else 0.0)
		k.box("dark", Vector3(5.35, y, 0.925), Vector3(0.85, 0.012, 0.01))
		k.box("steel", Vector3(5.35, y + 0.05, 0.93), Vector3(0.3, 0.02, 0.02))
	for x in [4.95, 5.75]:
		for z in [0.4, 0.84]:
			k.cyl("rubber", Vector3(x, FLOOR, z), Vector3.UP, 0.04, 0.05, 6)
	_solid(Vector3(5.35, FLOOR + 0.8, 0.62), Vector3(0.95, 1.6, 0.6))
	# compressor
	k.cyl("red", Vector3(6.4, FLOOR + 0.32, 0.75), Vector3.RIGHT, 0.24, 1.0, 12)
	k.cbox("dark", Vector3(6.75, FLOOR + 0.68, 0.75), Vector3(0.4, 0.26, 0.3), 0.03)
	k.cyl("steel", Vector3(6.55, FLOOR + 0.68, 0.75), Vector3.RIGHT, 0.12, 0.05, 10)
	for x in [6.5, 7.3]:
		k.box("dark", Vector3(x, FLOOR + 0.05, 0.75), Vector3(0.06, 0.1, 0.4))
	k.cyl("rubber", Vector3(7.0, 1.6, 0.36), Vector3(0, 0, 1), 0.2, 0.06, 12, Kit.NEAR, false)   # coiled hose on the wall
	_solid(Vector3(6.9, FLOOR + 0.45, 0.75), Vector3(1.1, 0.9, 0.6))
	# an engine on a stand
	var e := Vector3(2.2, FLOOR, 4.4)
	k.box("steel", e + Vector3(0, 0.03, 0), Vector3(0.9, 0.06, 0.08))
	k.box("steel", e + Vector3(-0.35, 0.03, 0), Vector3(0.08, 0.06, 0.8))
	k.box("steel", e + Vector3(-0.35, 0.45, 0), Vector3(0.1, 0.9, 0.1))
	k.cbox("steel", e + Vector3(0.15, 0.9, 0), Vector3(0.55, 0.45, 0.6), 0.05)
	k.cbox("dark", e + Vector3(0.15, 1.18, 0), Vector3(0.42, 0.12, 0.66), 0.03)
	for i in 4:
		k.cyl("dark", e + Vector3(0.43, 0.88, -0.24 + i * 0.16), Vector3.RIGHT, 0.035, 0.18, 6)
	k.cyl("dark", e + Vector3(0.15, 0.72, 0.31), Vector3(0, 0, 1), 0.14, 0.04, 12)
	_solid(e + Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.8))
	# tyre rack on the west wall
	for row in 2:
		var y := FLOOR + 0.45 + row * 0.95
		k.bar("steel", Vector3(0.6, y - 0.28, 2.9), Vector3(0.6, y - 0.28, 6.6), 0.02)
		k.bar("steel", Vector3(0.36, y - 0.28, 2.9), Vector3(0.36, y - 0.28, 6.6), 0.02)
		for i in 15:
			k.cyl("rubber", Vector3(0.48, y, 3.0 + i * 0.24), Vector3(0, 0, 1), 0.31, 0.2, 12, Kit.NEAR, true)
	for z in [2.9, 6.6]:
		k.box("steel", Vector3(0.48, FLOOR + 1.0, z), Vector3(0.3, 2.0, 0.05))
	_solid(Vector3(0.48, FLOOR + 1.0, 4.75), Vector3(0.5, 2.0, 3.8))
	# oil drums by the door, a floor jack, a bucket of rags, a stain under the lift
	for p in [Vector3(0.75, FLOOR, 14.3), Vector3(0.75, FLOOR, 13.65), Vector3(1.38, FLOOR, 14.35)]:
		k.cyl("lift" if p.z < 14.0 else "red", p, Vector3.UP, 0.29, 0.88, 12)
		for y in [0.3, 0.6]:
			k.cyl("dark", p + Vector3(0, y, 0), Vector3.UP, 0.3, 0.025, 12, Kit.NEAR, false)
		_solid(p + Vector3(0, 0.44, 0), Vector3(0.58, 0.88, 0.58))
	k.cbox("red", Vector3(5.7, FLOOR + 0.1, 12.6), Vector3(0.35, 0.16, 0.8), 0.02)
	k.bar("steel", Vector3(5.7, FLOOR + 0.18, 13.0), Vector3(5.7, FLOOR + 0.9, 13.6), 0.02)
	k.cyl("steel", Vector3(6.6, FLOOR, 13.9), Vector3.UP, 0.16, 0.32, 10, Kit.NEAR, true, 0.18)
	k.cbox("cloth", Vector3(6.6, FLOOR + 0.34, 13.9), Vector3(0.22, 0.08, 0.2), 0.03)
	k.panel("stain", Vector3(cx + 0.3, FLOOR + 0.004, cz + 0.4), Vector3.UP, 1.6, 1.3, Rect2(0, 0, 1, 1), Kit.NEAR, Vector3(0, 0, -1))
	k.panel("stain", Vector3(cx - 0.4, FLOOR + 0.004, cz - 1.6), Vector3.UP, 0.8, 0.7, Rect2(0, 0, 1, 1), Kit.NEAR, Vector3(0, 0, -1))
	# a fire extinguisher and a calendar on the pier between the doors
	k.cyl("red", Vector3(6.8, FLOOR + 0.6, BD - 0.45), Vector3.UP, 0.08, 0.5, 8)
	k.cyl("dark", Vector3(6.8, FLOOR + 1.1, BD - 0.45), Vector3.UP, 0.03, 0.1, 6)
	k.panel("atlas", Vector3(6.8, FLOOR + 1.9, BD - 0.252), Vector3(0, 0, -1), 0.5, 0.6, Kit.cell(Kit.C_CALENDAR))


# --- bay B: the junk car for sale, the dyno ------------------------------------------------------------

func _bay_b() -> void:
	var cx := 10.1
	var cz := 10.6
	parts_car = Node3D.new()
	parts_car.name = "PartsCar"
	add_child(parts_car)
	var spec := HATCH.duplicate()
	spec["paint"] = func(seg: int, side: int) -> String:
		match seg:
			0: return "p_brown"
			1: return "p_blue" if side < 0 else "p_brown"
			2: return "p_primer" if side < 0 else "p_blue"
			3: return "p_primer" if side == 0 else "p_blue"
		return "p_blue"
	k.car(spec, Vector3(cx, FLOOR, cz), 0.0, 0.0, PARTS)
	# rust on the sills and the wheel lip, gaffer tape on a lamp, the price card on the dash
	for side in [-1.0, 1.0]:
		k.panel("rust", Vector3(cx + side * 0.834, FLOOR + 0.42, cz - 0.9), Vector3(side, 0, 0), 0.6, 0.14, Rect2(0, 0, 1, 1), PARTS)
		k.panel("rust", Vector3(cx + side * 0.834, FLOOR + 0.5, cz + 1.55), Vector3(side, 0, 0), 0.25, 0.12, Rect2(0, 0, 1, 1), PARTS)
	k.panel("sheet", Vector3(cx + 0.57, FLOOR + 0.56, cz + 1.908), Vector3(0, 0, 1), 0.3, 0.05, Rect2(0, 0, 1, 1), PARTS, Vector3(0.3, 1, 0).normalized())
	k.panel("atlas", Vector3(cx - 0.3, FLOOR + 0.99, cz + 0.88), Vector3(0, 0.5, 1).normalized(), 0.34, 0.3, Kit.cell(Kit.C_PRICE), PARTS)
	k.panel("stain", Vector3(cx, FLOOR + 0.004, cz + 0.9), Vector3.UP, 1.2, 1.0, Rect2(0, 0, 1, 1), Kit.NEAR, Vector3(0, 0, -1))
	_solid(Vector3(cx, FLOOR + 0.75, cz), Vector3(1.7, 1.4, 3.8))
	parts_solid = solid_body.get_child(solid_body.get_child_count() - 1)
	parts_use = _use(Vector3(cx, FLOOR + 0.8, cz), Vector3(1.9, 1.6, 3.95), _junk_prompt, _junk_use)
	# the dyno: a plate frame with two rollers let into the floor, its screen cart, a big fan, the exhaust hose
	var dz := 4.6
	k.box("steel", Vector3(cx, FLOOR + 0.01, dz), Vector3(3.2, 0.02, 1.4))
	k.box("mr_dark", Vector3(cx, FLOOR + 0.012, dz), Vector3(2.6, 0.02, 0.9), Kit.NEAR, 0.0, 2.0, ["bottom"])
	for z in [dz - 0.22, dz + 0.22]:
		k.cyl("steel", Vector3(cx - 1.25, FLOOR - 0.12, z), Vector3.RIGHT, 0.15, 2.5, 12)
	k.box("hazard", Vector3(cx, FLOOR + 0.022, dz - 0.74), Vector3(3.2, 0.005, 0.08), Kit.NEAR)
	k.box("hazard", Vector3(cx, FLOOR + 0.022, dz + 0.74), Vector3(3.2, 0.005, 0.08), Kit.NEAR)
	var cart := Vector3(12.85, FLOOR, 2.4)
	k.cbox("dark", cart + Vector3(0, 0.45, 0), Vector3(0.6, 0.8, 0.5), 0.03)
	k.box("steel", cart + Vector3(0, 1.05, 0), Vector3(0.06, 0.4, 0.06))
	k.cbox("dark", cart + Vector3(0, 1.45, 0.02), Vector3(0.6, 0.42, 0.08), 0.02)
	k.panel("atlas", cart + Vector3(0, 1.45, 0.065), Vector3(0, 0, 1), 0.52, 0.34, Kit.cell(Kit.C_DYNO))
	k.cbox("dark", cart + Vector3(0, 0.9, 0.12), Vector3(0.5, 0.03, 0.22), 0.01)
	_solid(cart + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 0.5))
	_use(cart + Vector3(0, 1.2, 0.1), Vector3(0.7, 1.0, 0.6), func() -> String: return "%s: Look at the dyno sheet" % _e(),
		func() -> void: Game.message.emit("Last pull on the rollers: the racer, three runs, the curve flat as a table up top. Miren's scrawled a smiley on the printout."),
		"use", {"gesture": "interact"})
	var fan := Vector3(12.9, FLOOR, 7.6)
	k.box("dark", fan + Vector3(0, 0.03, 0), Vector3(0.6, 0.06, 0.7))
	k.cyl("dark", fan + Vector3(0.1, 0.75, 0), Vector3(-1, 0, 0), 0.62, 0.42, 16, Kit.NEAR, false)
	k.cyl("steel", fan + Vector3(-0.1, 0.75, 0), Vector3(-1, 0, 0), 0.2, 0.18, 10)
	for i in 6:
		var t := TAU * i / 6.0
		k.box("steel", fan + Vector3(-0.15, 0.75 + sin(t) * 0.32, cos(t) * 0.32), Vector3(0.02, 0.1, 0.5), Kit.NEAR, 0.0)
	for side in [-1.0, 1.0]:
		k.bar("dark", fan + Vector3(0, 0.06, side * 0.3), fan + Vector3(0, 0.75, side * 0.6), 0.03)
	_solid(fan + Vector3(0, 0.75, 0), Vector3(0.6, 1.4, 1.3))
	k.cbox("dark", Vector3(cx, SLAB - 0.2, 3.4), Vector3(0.5, 0.3, 0.5), 0.03)
	k.cyl("rubber", Vector3(cx, SLAB - 0.35, 3.4), Vector3.DOWN, 0.08, 2.4, 8, Kit.NEAR, true, 0.08)
	k.cyl("rubber", Vector3(cx, 1.65, 3.4), Vector3(0, -0.3, 1).normalized(), 0.12, 0.3, 8)
	# a spare bumper leaning on the partition, a bucket, a stack of wheels
	k.cbox("p_blue", Vector3(13.65, FLOOR + 0.6, 6.0), Vector3(0.12, 1.3, 0.3), 0.04, Kit.NEAR, 0.0)
	for i in 4:
		k.cyl("rubber", Vector3(12.9, FLOOR + i * 0.21, 13.6), Vector3.UP, 0.3, 0.2, 12)
		k.cyl("mr_rim", Vector3(12.9, FLOOR + i * 0.21 + 0.201, 13.6), Vector3.UP, 0.19, 0.005, 10)
	_solid(Vector3(12.9, FLOOR + 0.42, 13.6), Vector3(0.6, 0.84, 0.6))


# --- the office: coffee corner, trophies, photos, the race board, the counter, the parts cage -----------

func _office() -> void:
	# parts cage in the back corner
	var x0 := 15.3
	var x1 := BW - 0.27
	var z1 := 3.4
	var top := FLOOR + 2.4
	for x in [x0, x0 + 1.35, x0 + 2.7, x0 + 4.05, x1]:
		k.box("steel", Vector3(x, (FLOOR + top) / 2.0, z1), Vector3(0.05, top - FLOOR, 0.05))
	for z in [0.3, 1.85]:
		k.box("steel", Vector3(x0, (FLOOR + top) / 2.0, z), Vector3(0.05, top - FLOOR, 0.05))
	k.box("steel", Vector3((x0 + x1) / 2.0, top, z1), Vector3(x1 - x0, 0.05, 0.05))
	k.box("steel", Vector3(x0, top, (0.27 + z1) / 2.0), Vector3(0.05, 0.05, z1 - 0.27))
	var mh := top - FLOOR
	k.panel("mesh", Vector3((x0 + x1) / 2.0, FLOOR + mh / 2.0, z1), Vector3(0, 0, 1), x1 - x0, mh, Rect2(0, 0, (x1 - x0) / 0.5, mh / 0.5))
	k.panel("mesh", Vector3((x0 + x1) / 2.0, FLOOR + mh / 2.0, z1 - 0.005), Vector3(0, 0, -1), x1 - x0, mh, Rect2(0, 0, (x1 - x0) / 0.5, mh / 0.5))
	k.panel("mesh", Vector3(x0, FLOOR + mh / 2.0, (0.27 + z1) / 2.0), Vector3(-1, 0, 0), z1 - 0.27, mh, Rect2(0, 0, (z1 - 0.27) / 0.5, mh / 0.5))
	k.panel("mesh", Vector3(x0 + 0.005, FLOOR + mh / 2.0, (0.27 + z1) / 2.0), Vector3(1, 0, 0), z1 - 0.27, mh, Rect2(0, 0, (z1 - 0.27) / 0.5, mh / 0.5))
	k.box("dark", Vector3(x0 + 2.0, FLOOR + 1.1, z1 + 0.03), Vector3(0.08, 0.14, 0.04))   # padlock on the gate
	_solid(Vector3((x0 + x1) / 2.0, FLOOR + mh / 2.0, z1), Vector3(x1 - x0, mh, 0.06))
	_solid(Vector3(x0, FLOOR + mh / 2.0, (0.27 + z1) / 2.0), Vector3(0.06, mh, z1 - 0.27))
	# shelving inside with cartons, pipes and a turbo
	for sx in [16.6, 19.1]:
		for x in [sx - 1.0, sx + 1.0]:
			for z in [0.32, 0.9]:
				k.box("steel", Vector3(x, FLOOR + 1.1, z), Vector3(0.04, 2.2, 0.04))
		for j in 4:
			var y := FLOOR + 0.3 + j * 0.6
			k.box("wood", Vector3(sx, y, 0.61), Vector3(2.0, 0.03, 0.6))
			for i in 4:
				var h := 0.18 + float((i * 7 + j * 3) % 5) * 0.05
				var bx: float = sx - 0.72 + i * 0.48
				k.cbox("card", Vector3(bx, y + 0.015 + h / 2.0, 0.6), Vector3(0.42, h, 0.48), 0.01)
				if (i + j) % 3 == 0:
					k.panel("atlas", Vector3(bx, y + 0.015 + h / 2.0, 0.842), Vector3(0, 0, 1), 0.34, minf(h - 0.02, 0.3), Kit.cell(Kit.C_CARTON))
	for i in 3:
		k.bar("steel", Vector3(15.6 + i * 0.12, FLOOR, 2.2), Vector3(15.5 + i * 0.12, FLOOR + 1.9, 1.3), 0.04, Kit.NEAR, 6)
	k.cyl("steel", Vector3(18.0, FLOOR, 2.4), Vector3.UP, 0.16, 0.25, 12, Kit.NEAR, true, 0.12)
	k.cyl("dark", Vector3(18.0, FLOOR + 0.25, 2.4), Vector3.UP, 0.07, 0.08, 8)
	for i in 3:
		k.cyl("rubber", Vector3(19.7, FLOOR + i * 0.22, 2.3), Vector3.UP, 0.32, 0.21, 12)
	# the race-schedule board on the east wall
	var bc := Vector3(BW - 0.27, FLOOR + 1.55, 5.3)
	k.box("dark", bc - Vector3(0.015, 0, 0), Vector3(0.03, 1.28, 2.08))
	k.panel("atlas", bc - Vector3(0.032, 0, 0), Vector3(-1, 0, 0), 2.0, 1.2, Kit.cell(Kit.C_BOARD))
	k.box("steel", bc + Vector3(-0.06, -0.66, 0), Vector3(0.08, 0.03, 1.9))
	k.cbox("red", bc + Vector3(-0.07, -0.63, 0.4), Vector3(0.03, 0.03, 0.12), 0.005)
	_use(bc + Vector3(-0.15, 0, 0), Vector3(0.3, 1.3, 2.1), func() -> String: return "%s: Read the race board" % _e(),
		func() -> void: Game.message.emit("KILN LOOP, late nights, 01:00 to 04:00 when the deck traffic dies. Entry 40 cr, three heats, no cops after two. MIREN chalked at the top of two heats. Someone's added a skull."))
	# coffee counter along the partition, trophies on two shelves above it
	var cc := Vector3(14.32, FLOOR, 6.6)
	k.cbox("wood", cc + Vector3(0, 0.44, 0), Vector3(0.6, 0.88, 2.6), 0.02)
	k.cbox("dark", cc + Vector3(0, 0.9, 0), Vector3(0.66, 0.04, 2.7), 0.01)
	k.box("steel", cc + Vector3(0.301, 0.42, 0.95), Vector3(0.01, 0.75, 0.6))   # under-counter fridge
	k.box("dark", cc + Vector3(0.31, 0.62, 0.95), Vector3(0.02, 0.04, 0.4))
	_solid(cc + Vector3(0, 0.46, 0), Vector3(0.66, 0.92, 2.7))
	var m := cc + Vector3(0, 0.92, -0.8)
	k.cbox("dark", m + Vector3(-0.05, 0.22, 0), Vector3(0.36, 0.44, 0.3), 0.03)
	k.cbox("steel", m + Vector3(0.05, 0.4, 0), Vector3(0.3, 0.06, 0.28), 0.01)
	k.cyl("glass", m + Vector3(0.12, 0.02, 0), Vector3.UP, 0.08, 0.16, 10)
	k.cyl("dark", m + Vector3(0.12, 0.08, 0), Vector3.UP, 0.075, 0.06, 10)
	k.box("led", m + Vector3(0.13, 0.32, 0.08), Vector3(0.01, 0.02, 0.02))
	for i in 4:
		k.cyl(["pot", "helmet", "cloth", "red"][i], cc + Vector3(0.05, 0.92, -0.25 + i * 0.16), Vector3.UP, 0.045, 0.1, 8)
	k.cyl("steel", cc + Vector3(0.0, 0.92, 0.6), Vector3.UP, 0.09, 0.22, 10, Kit.NEAR, true, 0.07)
	k.cyl("glass", cc + Vector3(0.05, 0.92, 0.95), Vector3.UP, 0.06, 0.16, 8)
	var coffee := func() -> void:
		if Game.minutes - _coffee_at < 120.0:
			Game.message.emit("The pot's empty. Miren drinks it faster than it brews.")
			return
		_coffee_at = Game.minutes
		Game.energy = minf(100.0, Game.energy + 8.0)
		Game.message.emit("Coffee from Miren's pot: burnt, strong, free. +energy")
	_use(m + Vector3(0, 0.25, 0), Vector3(0.6, 0.6, 0.55), func() -> String: return "%s: Pour a coffee" % _e(), coffee, "use",
		{"gesture": "fridge", "gesture_time": 3.5})
	for j in 2:
		var y := FLOOR + 1.62 + j * 0.5
		k.cbox("wood", Vector3(14.16, y, 6.6), Vector3(0.3, 0.04, 2.4), 0.01)
		for i in 5:
			var t := Vector3(14.17, y + 0.02, 5.6 + i * 0.5 + j * 0.2)
			if (i + j) % 4 == 3:
				continue
			k.box("dark", t + Vector3(0, 0.04, 0), Vector3(0.14, 0.08, 0.14))
			var h := 0.16 + float((i + j * 2) % 3) * 0.06
			k.cyl("brass", t + Vector3(0, 0.08, 0), Vector3.UP, 0.025, h * 0.5, 8)
			k.cyl("brass", t + Vector3(0, 0.08 + h * 0.5, 0), Vector3.UP, 0.035, h * 0.5, 10, Kit.NEAR, true, 0.08)
	k.cbox("p_racer", Vector3(14.17, FLOOR + 2.17, 7.4), Vector3(0.1, 0.05, 0.22), 0.015)   # a model of the racer
	_use(Vector3(14.25, FLOOR + 1.95, 6.6), Vector3(0.45, 0.9, 2.5), func() -> String: return "%s: Look at the trophies" % _e(),
		func() -> void: Game.message.emit("Dented cups from the Loop. The newest has MIREN scratched into its base with a screwdriver; the oldest has NELL."))
	# sofa against the partition, a crate table, photos above
	var s := Vector3(14.5, FLOOR, 9.8)
	k.cbox("dark", s + Vector3(0, 0.12, 0), Vector3(0.86, 0.2, 2.5), 0.02)
	k.cbox("sofa", s + Vector3(0.06, 0.32, -0.6), Vector3(0.74, 0.2, 1.08), 0.06)
	k.cbox("sofa", s + Vector3(0.06, 0.32, 0.6), Vector3(0.74, 0.2, 1.08), 0.06)
	k.cbox("sofa", s + Vector3(-0.32, 0.62, 0), Vector3(0.22, 0.6, 2.3), 0.07)
	for e in [-1.0, 1.0]:
		k.cbox("sofa", s + Vector3(0, 0.42, e * 1.18), Vector3(0.86, 0.5, 0.16), 0.06)
	k.cbox("blanket", s + Vector3(0.0, 0.47, 0.75), Vector3(0.6, 0.06, 0.5), 0.03, Kit.NEAR, 0.3)
	_solid(s + Vector3(-0.1, 0.4, 0), Vector3(0.7, 0.8, 2.5))
	var sit := Vector3(14.95, FLOOR, 9.6)
	var sit_spot := _spot(sit, Vector3(1, 0, 0))
	_use(s + Vector3(0.15, 0.5, 0), Vector3(0.7, 0.6, 2.3), func() -> String: return "%s: Sit down" % _e(),
		func() -> void: Game.message.emit("The sofa sags in the middle. Somewhere upstairs a record crackles."),
		"use", {"gesture": "sit_idle", "gesture_first": true, "gesture_spot": sit_spot})
	spots["miren_sofa"] = sit_spot   # sitting on the office sofa (sit_idle)
	var t := Vector3(15.95, FLOOR, 9.8)
	k.cbox("pallet", t + Vector3(0, 0.2, 0), Vector3(0.6, 0.4, 1.2), 0.02)
	k.cbox("wood", t + Vector3(0, 0.42, 0), Vector3(0.7, 0.04, 1.3), 0.01)
	k.panel("atlas", t + Vector3(0.05, 0.445, -0.25), Vector3.UP, 0.3, 0.4, Kit.cell(Kit.C_MAG), Kit.NEAR, Vector3(0.2, 0, -1).normalized())
	k.cyl("steel", t + Vector3(-0.1, 0.44, 0.3), Vector3.UP, 0.07, 0.03, 10)
	k.cyl("pot", t + Vector3(0.12, 0.44, 0.1), Vector3.UP, 0.045, 0.1, 8)
	_solid(t + Vector3(0, 0.22, 0), Vector3(0.7, 0.44, 1.3))
	var photos := [[9.0, 1.75, Kit.C_PHOTO_KID], [9.75, 1.6, Kit.C_PHOTO_NIGHT], [10.5, 1.8, Kit.C_PHOTO_CUP], [9.4, 2.25, Kit.C_PHOTO_NIGHT]]
	for ph in photos:
		var pc := Vector3(14.015, FLOOR + ph[1], ph[0])
		k.box("dark", pc, Vector3(0.025, 0.42, 0.38))
		k.panel("atlas", pc + Vector3(0.014, 0, 0), Vector3(1, 0, 0), 0.32, 0.36, Kit.cell(ph[2]))
	k.panel("atlas", Vector3(14.012, FLOOR + 1.6, 12.2), Vector3(1, 0, 0), 0.55, 0.7, Kit.cell(Kit.C_CALENDAR))
	_use(Vector3(14.15, FLOOR + 1.85, 9.75), Vector3(0.3, 1.0, 1.8), func() -> String: return "%s: Look at the photos" % _e(),
		func() -> void: Game.message.emit("Photos: tail lights smeared round the Loop; Miren holding a cup over the racer's roof; and Miren at maybe twelve, in overalls to her chin, beside Nell and a car with no wheels."))
	# the pendant lamp over the corner
	k.bar("dark", Vector3(15.6, SLAB, 9.6), Vector3(15.6, 3.25, 9.6), 0.006)
	k.cyl("dark", Vector3(15.6, 3.0, 9.6), Vector3.UP, 0.26, 0.24, 12, Kit.NEAR, false, 0.06)
	k.cyl("bulb", Vector3(15.6, 3.02, 9.6), Vector3.UP, 0.06, 0.06, 6)
	_lamp(Vector3(15.6, 2.7, 9.6), Color(1.0, 0.74, 0.45), 0.65, true)
	# office tube over the cage
	k.box("steel", Vector3(17.5, 4.29, 4.6), Vector3(1.4, 0.06, 0.22))
	k.box("tube", Vector3(17.5, 4.22, 4.6), Vector3(1.3, 0.05, 0.08))
	_lamp(Vector3(17.5, 3.9, 4.8), Color(0.86, 0.92, 1.0), 0.5, true)
	# the shop counter under the window, a till, a stool, a plant
	var sc := Vector3(17.6, FLOOR, 14.85)
	k.cbox("wood", sc + Vector3(0, 0.5, 0), Vector3(2.6, 1.0, 0.6), 0.02)
	k.cbox("dark", sc + Vector3(0, 1.02, 0), Vector3(2.7, 0.04, 0.66), 0.01)
	k.cbox("dark", sc + Vector3(0.6, 1.1, 0.05), Vector3(0.38, 0.12, 0.3), 0.02)
	k.cbox("dark", sc + Vector3(0.6, 1.3, -0.08), Vector3(0.3, 0.22, 0.04), 0.01, Kit.NEAR, 0.0)
	k.panel("atlas", sc + Vector3(0.6, 1.3, -0.102), Vector3(0, 0, -1), 0.26, 0.18, Kit.cell(Kit.C_DYNO))
	k.cbox("card", sc + Vector3(-0.6, 1.08, 0.05), Vector3(0.5, 0.08, 0.35), 0.01)
	_solid(sc + Vector3(0, 0.52, 0), Vector3(2.7, 1.04, 0.66))
	var st := Vector3(17.6, FLOOR, 13.9)
	k.cyl("steel", st, Vector3.UP, 0.025, 0.65, 6)
	k.cyl("leather", st + Vector3(0, 0.65, 0), Vector3.UP, 0.18, 0.06, 10)
	k.cyl("steel", st + Vector3(0, 0.02, 0), Vector3.UP, 0.2, 0.02, 10)
	_plant(Vector3(16.0, FLOOR, 14.7), 0.9, "pot", "plant", Kit.NEAR)
	spots["miren_counter"] = _spot(Vector3(17.6, FLOOR, 13.95), Vector3(0, 0, 1))   # behind the shop counter


# --- the stairs -------------------------------------------------------------------------------------

func _stairs() -> void:
	var n := 25
	var zb := 14.6
	var zt := 7.4
	var rise := (UP - FLOOR) / n
	var run := (zb - zt) / n
	var x0 := 19.5
	var x1 := BW - 0.28
	for i in n:
		var y := FLOOR + rise * (i + 1)
		var z := zb - run * (i + 0.5)
		k.cbox("wood", Vector3((x0 + x1) / 2.0, y - 0.025, z), Vector3(x1 - x0, 0.05, run + 0.03), 0.01)
		k.box("dark", Vector3((x0 + x1) / 2.0, y - rise / 2.0 - 0.02, z + run / 2.0 - 0.01), Vector3(x1 - x0 - 0.04, rise - 0.04, 0.02))
	# stringers and the handrail on the open side, posts at the bottom and top
	for xs in [x0 + 0.03, x1 - 0.03]:
		k.bar("dark", Vector3(xs, FLOOR - 0.05, zb + 0.1), Vector3(xs, UP - 0.1, zt), 0.06, Kit.NEAR)
	k.bar("steel", Vector3(x0 + 0.02, FLOOR + 1.0, zb), Vector3(x0 + 0.02, UP + 0.95, zt), 0.022, Kit.NEAR, 8)
	k.bar("steel", Vector3(x1 - 0.04, FLOOR + 0.95, zb), Vector3(x1 - 0.04, UP + 0.9, zt), 0.02, Kit.NEAR, 8)
	k.cyl("steel", Vector3(x0 + 0.02, FLOOR, zb), Vector3.UP, 0.03, 1.0, 8)
	for i in range(3, n, 5):
		var y := FLOOR + rise * (i + 1)
		var z := zb - run * (i + 0.5)
		k.cyl("steel", Vector3(x0 + 0.02, y, z), Vector3.UP, 0.015, 0.95, 6)
	# the ramp under it that carries the player (a little above the line of the nosings)
	var a := Vector3(0, FLOOR + rise * 0.5, zb)
	var b := Vector3(0, UP, zt)
	var dir := (b - a).normalized()
	var X := Vector3(-1, 0, 0)
	var Y := dir.cross(X)
	var Z := dir
	var len3 := a.distance_to(b)
	var mid := (a + b) / 2.0 - Y * 0.1
	_solid_basis(Vector3((x0 + x1) / 2.0, mid.y, mid.z), Vector3(x1 - x0, 0.2, len3 + 0.1), Basis(X, Y, Z))
	# railing round the hole upstairs
	var hx := 19.4
	var hz := 14.9
	k.bar("steel", Vector3(hx, UP + 1.0, zt), Vector3(hx, UP + 1.0, hz), 0.024, Kit.NEAR, 8)
	k.bar("steel", Vector3(hx, UP + 0.5, zt), Vector3(hx, UP + 0.5, hz), 0.014, Kit.NEAR, 6)
	k.bar("steel", Vector3(hx, UP + 1.0, hz), Vector3(BW - 0.25, UP + 1.0, hz), 0.024, Kit.NEAR, 8)
	k.bar("steel", Vector3(hx, UP + 0.5, hz), Vector3(BW - 0.25, UP + 0.5, hz), 0.014, Kit.NEAR, 6)
	for z in [zt + 0.3, 9.4, 11.4, 13.4, hz]:
		k.cyl("steel", Vector3(hx, UP, z), Vector3.UP, 0.022, 1.0, 6)
	_solid(Vector3(hx, UP + 0.5, (zt + hz) / 2.0 + 0.15), Vector3(0.08, 1.0, hz - zt - 0.3))
	_solid(Vector3((hx + BW - 0.25) / 2.0, UP + 0.5, hz), Vector3(BW - 0.25 - hx, 1.0, 0.08))


# --- Miren's room -------------------------------------------------------------------------------------

func _room() -> void:
	var Y := UP
	# pallet bed in the north-west corner, head to the north wall
	var bc := Vector3(14.9, Y, 1.4)
	for p in [-0.5, 0.5]:
		k.cbox("pallet", bc + Vector3(0, 0.07, p), Vector3(1.6, 0.14, 1.0), 0.01)
		k.cbox("pallet", bc + Vector3(0, 0.2, p), Vector3(1.6, 0.04, 0.98), 0.005)
	k.cbox("sheet", bc + Vector3(0, 0.32, 0), Vector3(1.45, 0.2, 2.0), 0.06)
	k.cbox("blanket", bc + Vector3(0.02, 0.44, 0.35), Vector3(1.5, 0.08, 1.3), 0.04, Kit.NEAR, 0.03)
	k.cbox("sheet", bc + Vector3(-0.25, 0.47, -0.75), Vector3(0.55, 0.12, 0.35), 0.05, Kit.NEAR, 0.1)
	k.cbox("sheet", bc + Vector3(0.35, 0.46, -0.78), Vector3(0.5, 0.11, 0.33), 0.05, Kit.NEAR, -0.15)
	k.cbox("cloth", bc + Vector3(0.5, 0.5, 0.55), Vector3(0.45, 0.07, 0.35), 0.03, Kit.NEAR, 0.6)   # a hoodie left on the bed
	var lie := bc + Vector3(0, 0.45, 0.65)
	var lie_spot := _spot(lie, Vector3(0, 0, 1))
	var nap := func() -> void:
		if Game.minutes - _nap_at < 240.0:
			Game.message.emit("You doze for a minute. Not tired enough for more.")
			return
		_nap_at = Game.minutes
		Game.minutes += 45.0
		Game.energy = minf(maxf(Game.energy, minf(Game.energy + 15.0, 75.0)), 100.0)
		Game.message.emit("A short nap on Miren's bed. It smells of engine oil and oranges. +energy")
	_use(bc + Vector3(0, 0.4, 0), Vector3(1.7, 0.6, 2.1), func() -> String: return "%s: Nap" % _e(), nap, "use",
		{"gesture": "lie_down", "gesture_first": true, "gesture_spot": lie_spot, "gesture_from": -2.0})
	spots["miren_bed"] = lie_spot   # lying on Miren's bed (lie_down)
	# a crate for a nightstand, a small lamp on it
	var ns := Vector3(14.42, Y, 2.85)
	k.cbox("pallet", ns + Vector3(0, 0.22, 0), Vector3(0.45, 0.44, 0.45), 0.01)
	k.cyl("dark", ns + Vector3(0, 0.44, 0), Vector3.UP, 0.06, 0.2, 8)
	k.cyl("sheet", ns + Vector3(0, 0.62, 0), Vector3.UP, 0.13, 0.14, 10, Kit.NEAR, true, 0.08)
	k.cyl("helmet", ns + Vector3(0.12, 0.44, 0.1), Vector3.UP, 0.04, 0.09, 8)
	_lamp(ns + Vector3(0, 0.7, 0), Color(1.0, 0.72, 0.45), 0.3, true)
	# posters of the Kiln Loop and others
	k.panel("atlas", Vector3(16.75, Y + 1.85, 0.262), Vector3(0, 0, 1), 0.9, 1.2, Kit.cell(Kit.C_LOOP))
	k.panel("atlas", Vector3(18.2, Y + 1.7, 0.262), Vector3(0, 0, 1), 0.8, 1.1, Kit.cell(Kit.C_RACER))
	k.panel("atlas", Vector3(14.012, Y + 1.5, 1.4), Vector3(1, 0, 0), 1.3, 1.0, Kit.cell(Kit.C_LOOP))
	k.panel("atlas", Vector3(14.012, Y + 1.6, 4.4), Vector3(1, 0, 0), 0.8, 1.1, Kit.cell(Kit.C_FLAG))
	k.panel("atlas", Vector3(14.012, Y + 1.7, 11.0), Vector3(1, 0, 0), 0.7, 0.9, Kit.cell(Kit.C_RACER))
	# record player on a low cabinet against the north wall, speakers, a crate of records
	var rc := Vector3(16.75, Y, 0.52)
	k.cbox("wood", rc + Vector3(0, 0.31, 0), Vector3(1.4, 0.62, 0.48), 0.02)
	for x in [-0.35, 0.35]:
		k.box("dark", rc + Vector3(x, 0.3, 0.242), Vector3(0.6, 0.5, 0.01))
	k.cbox("dark", rc + Vector3(-0.1, 0.67, 0), Vector3(0.46, 0.1, 0.36), 0.015)
	k.bar("steel", rc + Vector3(0.08, 0.74, -0.12), rc + Vector3(0.0, 0.74, 0.08), 0.008)
	k.cyl("steel", rc + Vector3(0.08, 0.72, -0.12), Vector3.UP, 0.025, 0.03, 6)
	k.box("led", rc + Vector3(0.08, 0.69, 0.181), Vector3(0.02, 0.015, 0.005))
	platter = MeshInstance3D.new()
	platter.name = "MirenPlatter"
	platter.position = rc + Vector3(-0.15, 0.72, 0)
	add_child(platter)
	k.cyl("dark", Vector3.ZERO, Vector3.UP, 0.15, 0.02, 16, 5)
	k.panel("atlas", Vector3(0, 0.021, 0), Vector3.UP, 0.29, 0.29, Kit.cell(Kit.C_RECORD), 5, Vector3(0, 0, -1))
	for sp in [Vector3(15.8, Y, 0.5), Vector3(17.75, Y, 0.5)]:
		k.cbox("dark", sp + Vector3(0, 0.4, 0), Vector3(0.36, 0.8, 0.34), 0.02)
		k.cyl("rubber", sp + Vector3(0, 0.55, 0.171), Vector3(0, 0, 1), 0.12, 0.01, 12)
		k.cyl("rubber", sp + Vector3(0, 0.25, 0.171), Vector3(0, 0, 1), 0.06, 0.01, 10)
	var cr := Vector3(18.45, Y, 0.55)
	k.cbox("pallet", cr + Vector3(0, 0.17, 0), Vector3(0.5, 0.34, 0.4), 0.01)
	for i in 8:
		k.box(["blanket", "cloth", "sheet", "red", "dark", "sofa", "card", "helmet"][i], cr + Vector3(-0.2 + i * 0.055, 0.37, 0),
			Vector3(0.01, 0.31, 0.31), Kit.NEAR, 0.0, 2.0)
	var rp := func() -> String: return "%s: %s the record player" % [_e(), "Stop" if record_on else "Play"]
	_use(rc + Vector3(-0.1, 0.72, 0), Vector3(0.6, 0.3, 0.45), rp, func() -> void: _set_record(not record_on), "use", {"gesture": "interact"})
	spots["miren_records"] = _spot(Vector3(16.65, Y, 1.25), Vector3(0, 0, -1))   # at the record player
	# the desk under the street window, her helmet on it, a lamp, a chair
	var dc := Vector3(BW - 0.62, Y, 2.8)
	k.cbox("wood", dc + Vector3(0, 0.74, 0), Vector3(0.66, 0.04, 2.2), 0.01)
	for z in [-1.0, 1.0]:
		for x in [-0.28, 0.28]:
			k.box("steel", dc + Vector3(x, 0.36, z), Vector3(0.04, 0.72, 0.04))
	k.cbox("wood", dc + Vector3(0, 0.55, 0.75), Vector3(0.6, 0.3, 0.5), 0.01)
	_solid(dc + Vector3(0, 0.38, 0), Vector3(0.66, 0.76, 2.2))
	var hc := dc + Vector3(-0.05, 0.76, -0.55)
	k.cyl("helmet", hc, Vector3.UP, 0.13, 0.08, 14, Kit.NEAR, false, 0.15)
	k.cyl("helmet", hc + Vector3(0, 0.08, 0), Vector3.UP, 0.15, 0.1, 14, Kit.NEAR, false, 0.145)
	k.cyl("helmet", hc + Vector3(0, 0.18, 0), Vector3.UP, 0.145, 0.07, 14, Kit.NEAR, false, 0.115)
	k.cyl("helmet", hc + Vector3(0, 0.25, 0), Vector3.UP, 0.115, 0.04, 14, Kit.NEAR, true, 0.05)
	k.panel("mr_dark", hc + Vector3(-0.148, 0.15, 0), Vector3(-1, 0, 0), 0.2, 0.09)   # visor
	k.box("p_stripe", hc + Vector3(0, 0.26, 0), Vector3(0.24, 0.02, 0.05))
	k.box("brass", hc + Vector3(0.02, 0.2, 0.146), Vector3(0.08, 0.06, 0.004))
	_use(hc + Vector3(0, 0.15, 0), Vector3(0.4, 0.4, 0.4), func() -> String: return "%s: Look at the helmet" % _e(),
		func() -> void: Game.message.emit("Miren's helmet: scuffed white shell, a bone stripe, amber tape over an old crack, a dozen race stickers. It's warm inside, like she just took it off."),
		"use", {"gesture": "interact"})
	var lc := dc + Vector3(0.1, 0.76, 0.6)
	k.cyl("dark", lc, Vector3.UP, 0.08, 0.02, 10)
	k.bar("dark", lc, lc + Vector3(-0.05, 0.38, -0.05), 0.012)
	k.bar("dark", lc + Vector3(-0.05, 0.38, -0.05), lc + Vector3(-0.22, 0.32, -0.12), 0.012)
	k.cyl("dark", lc + Vector3(-0.22, 0.24, -0.12), Vector3.UP, 0.1, 0.1, 10, Kit.NEAR, false, 0.04)
	_lamp(lc + Vector3(-0.22, 0.15, -0.12), Color(1.0, 0.76, 0.48), 0.32, true)
	k.cbox("card", dc + Vector3(-0.05, 0.775, 0.15), Vector3(0.3, 0.02, 0.22), 0.005, Kit.NEAR, 0.2)
	k.box("steel", dc + Vector3(0.05, 0.77, 0.45), Vector3(0.04, 0.015, 0.22), Kit.NEAR, 0.5)
	k.cyl("pot", dc + Vector3(0.15, 0.76, -0.1), Vector3.UP, 0.045, 0.1, 8)
	_plant(dc + Vector3(0.18, 0.76, 0.95), 0.35, "pot", "plant", Kit.NEAR)
	var ch := Vector3(BW - 1.35, Y, 2.6)
	k.cbox("dark", ch + Vector3(0, 0.46, 0), Vector3(0.44, 0.06, 0.44), 0.02)
	k.cbox("dark", ch + Vector3(-0.21, 0.78, 0), Vector3(0.05, 0.5, 0.42), 0.02)
	k.cyl("steel", ch, Vector3.UP, 0.025, 0.44, 6)
	k.cyl("steel", ch + Vector3(0, 0.02, 0), Vector3.UP, 0.22, 0.02, 5)
	spots["miren_desk"] = _spot(ch, Vector3(1, 0, 0))   # in the desk chair, facing the street window
	# the window over the street
	_window(Vector3(BW - 0.125, Y + 1.45, 3.1), Vector3(1, 0, 0), 2.6, 1.5)
	k.box("sheet", Vector3(BW - 0.3, Y + 1.95, 3.1), Vector3(0.03, 0.5, 2.5))   # blind half down
	k.cyl("steel", Vector3(BW - 0.3, Y + 2.24, 1.8), Vector3(0, 0, 1), 0.035, 2.6, 8)
	# a hanging plant by it, plants on the floor by the front window
	k.bar("dark", Vector3(BW - 0.6, CEIL, 4.9), Vector3(BW - 0.6, Y + 1.9, 4.9), 0.006)
	_plant(Vector3(BW - 0.6, Y + 1.62, 4.9), 0.45, "pot", "plant", Kit.NEAR)
	_plant(Vector3(18.9, Y, 14.7), 1.3, "pot", "plant", Kit.NEAR)
	_plant(Vector3(15.3, Y + 0.83, 14.95), 0.3, "pot", "plant", Kit.NEAR)
	_plant(Vector3(17.6, Y + 0.83, 14.95), 0.35, "pot", "plant", Kit.NEAR)
	# rug, an armchair by the front window, a clothes rail, a low shelf of books and records
	k.box("rug", Vector3(17.1, Y + 0.008, 6.0), Vector3(3.0, 0.016, 3.2), Kit.NEAR)
	var ac := Vector3(15.6, Y, 13.4)
	k.cbox("leather", ac + Vector3(0, 0.25, 0), Vector3(0.85, 0.3, 0.8), 0.05)
	k.cbox("leather", ac + Vector3(0, 0.65, 0.32), Vector3(0.85, 0.6, 0.18), 0.06)
	for e in [-0.38, 0.38]:
		k.cbox("leather", ac + Vector3(e, 0.48, 0), Vector3(0.12, 0.3, 0.8), 0.04)
	k.cbox("blanket", ac + Vector3(0, 0.42, -0.05), Vector3(0.6, 0.06, 0.6), 0.03)
	_solid(ac + Vector3(0, 0.45, 0), Vector3(0.85, 0.9, 0.8))
	var cl := Vector3(14.45, Y, 6.6)
	for z in [-0.8, 0.8]:
		k.cyl("steel", cl + Vector3(0, 0, z), Vector3.UP, 0.02, 1.7, 6)
		k.box("steel", cl + Vector3(0, 0.02, z), Vector3(0.45, 0.03, 0.05))
	k.bar("steel", cl + Vector3(0, 1.68, -0.8), cl + Vector3(0, 1.68, 0.8), 0.015, Kit.NEAR, 6)
	var hang := [["leather", 0.75, -0.55], ["cloth", 0.85, -0.25], ["helmet", 0.6, 0.0], ["blanket", 0.7, 0.25], ["cloth", 1.05, 0.55]]
	for hg in hang:
		k.cbox(hg[0], cl + Vector3(0, 1.62 - float(hg[1]) / 2.0, hg[2]), Vector3(0.45, hg[1], 0.06), 0.02)
	k.cbox("leather", cl + Vector3(0.3, 0.12, 0.2), Vector3(0.3, 0.24, 0.12), 0.03, Kit.NEAR, 0.4)   # boots
	k.cbox("leather", cl + Vector3(0.32, 0.12, 0.4), Vector3(0.3, 0.24, 0.12), 0.03, Kit.NEAR, 0.2)
	var sh := Vector3(14.25, Y, 9.2)
	k.cbox("wood", sh + Vector3(0, 0.45, 0), Vector3(0.4, 0.9, 1.6), 0.02)
	for j in 2:
		for i in 12:
			k.box(["red", "cloth", "sheet", "blanket", "dark", "card"][(i + j * 2) % 6], sh + Vector3(0.05, 0.3 + j * 0.42, -0.7 + i * 0.12),
				Vector3(0.24, 0.26 - float(i % 3) * 0.03, 0.08))
	_plant(sh + Vector3(0, 0.9, 0.5), 0.35, "pot", "plant", Kit.NEAR)
	_solid(sh + Vector3(0, 0.45, 0), Vector3(0.4, 0.9, 1.6))
	# fairy lights along the north wall, a bare bulb in the middle of the ceiling
	for i in 25:
		var x := 14.3 + i * 0.25
		var y := Y + 2.55 - sin(float(i % 8) / 8.0 * PI) * 0.12
		k.box("fairy", Vector3(x, y, 0.3), Vector3(0.035, 0.05, 0.035))
	k.bar("dark", Vector3(14.3, Y + 2.56, 0.29), Vector3(20.3, Y + 2.56, 0.29), 0.004)
	k.bar("dark", Vector3(17.2, CEIL, 7.0), Vector3(17.2, CEIL - 0.45, 7.0), 0.006)
	k.cyl("bulb", Vector3(17.2, CEIL - 0.55, 7.0), Vector3.UP, 0.05, 0.1, 8)
	_lamp(Vector3(17.2, CEIL - 0.7, 7.0), Color(1.0, 0.76, 0.5), 0.55, true)
	spots["miren_room"] = _spot(Vector3(17.2, Y, 3.2), Vector3(0, 0, -1))   # standing in her room, by the records


## A potted plant: a pot and a clump of leaf cards. `h` its height.
func _plant(p: Vector3, h: float, pot: String, leaf: String, tier: int) -> void:
	var r := 0.12 + h * 0.08
	k.cyl(pot, p, Vector3.UP, r * 0.8, h * 0.3, 10, tier, true, r)
	k.cyl("rubber", p + Vector3(0, h * 0.3 - 0.005, 0), Vector3.UP, r * 0.95, 0.01, 10, tier, false)
	for i in 7:
		var t := TAU * float(i) / 7.0 + 0.4
		var lean := 0.25 + float(i % 3) * 0.12
		var len2 := h * (0.45 + float(i % 2) * 0.25)
		var base := p + Vector3(0, h * 0.3, 0)
		var dir := Vector3(cos(t) * lean, 1.0, sin(t) * lean).normalized()
		var mid := base + dir * len2 * 0.55
		k.cbox(leaf, mid, Vector3(0.05 + h * 0.08, len2, 0.02), 0.008, tier, -t)
	k.cbox(leaf, p + Vector3(0, h * 0.55, 0), Vector3(r * 1.6, h * 0.4, r * 1.6), 0.04, tier, 0.6)


func _set_record(on: bool, quiet := false) -> void:
	record_on = on
	if k.mats.has("fairy"):
		k.mats["fairy"].set_shader_parameter("emission", 1.0 if on else 0.15)
	if k.mats.has("led"):
		k.mats["led"].set_shader_parameter("emission", 1.0 if on else 0.0)
	set_process(on)
	if not quiet:
		Game.message.emit("Needle down. Something slow and heavy on the bass; the fairy lights come up with it." if on else "Needle up. The room goes quiet.")


func _process(delta: float) -> void:
	if platter != null and record_on:
		platter.rotation.y -= delta * TAU * 33.3 / 60.0


# --- outside: the forecourt and its things -------------------------------------------------------------

func _outside() -> void:
	var kiln = _kiln()
	# the forecourt's concrete apron: strips 1 m wide from the front (or the side path) to the Loop's pavement
	var apr: SurfaceTool = k.st("apron", Kit.FAR)
	var tl: float = k.tile("apron")
	for i in range(0, 47):
		var xa := float(i) * 0.5
		var xb := minf(xa + 0.5, 23.5)
		var z0 := BD if xa < BW - 0.01 else 0.0
		var za := _reach(kiln, xa, z0)
		var zb := _reach(kiln, xb, z0)
		if minf(za, zb) - z0 < 0.3:
			continue
		var y := 0.08
		var q := [Vector3(xa, y, z0), Vector3(xb, y, z0), Vector3(xb, y, zb), Vector3(xa, y, za)]
		Kit.quad(apr, q[0], q[1], q[2], q[3], Vector2(xa, z0) / tl, Vector2(xb, z0) / tl, Vector2(xb, zb) / tl, Vector2(xa, za) / tl, Vector3.UP)
		Kit.quad(apr, Vector3(xa, y, za), Vector3(xb, y, zb), Vector3(xb, 0.0, zb), Vector3(xa, 0.0, za), Vector2(0, 0), Vector2(0.2, 0),
			Vector2(0.2, 0.03), Vector2(0, 0.03), Vector3(0, 0, 1))
	# painted boxes in front of the doors (keep clear), oil stains
	for d in [[0.8, 6.2], [7.4, 12.8]]:
		var x0: float = d[0]
		var x1: float = d[1]
		k.box("line", Vector3(x0, 0.082, BD + 3.0), Vector3(0.1, 0.004, 6.0), Kit.NEAR)
		k.box("line", Vector3(x1, 0.082, BD + 3.0), Vector3(0.1, 0.004, 6.0), Kit.NEAR)
		k.box("line", Vector3((x0 + x1) / 2.0, 0.082, BD + 6.0), Vector3(x1 - x0, 0.004, 0.1), Kit.NEAR)
		for j in 5:
			var zz := BD + 0.8 + j * 1.1
			k.box("line", Vector3((x0 + x1) / 2.0, 0.082, zz), Vector3(x1 - x0 - 0.3, 0.004, 0.08), Kit.NEAR, 0.0)
	for sp in [Vector3(4.0, 0.083, 18.0), Vector3(10.5, 0.083, 20.5), Vector3(2.0, 0.083, 23.0), Vector3(15.5, 0.083, 22.0)]:
		k.panel("stain", sp, Vector3.UP, 1.4, 1.1, Rect2(0, 0, 1, 1), Kit.NEAR, Vector3(0.3, 0, -1).normalized())
	# the pole sign at the street corner of the forecourt
	var ps := Vector3(22.5, 0.0, 20.0)
	k.cyl("ext_trim", ps, Vector3.UP, 0.13, 5.0, 10, Kit.FAR)
	k.cbox("ext_trim", ps + Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.5), 0.04, Kit.FAR)
	var rot := deg_to_rad(-40.0)
	var b := Basis(Vector3.UP, rot)
	k.cbox("ext_trim", ps + Vector3(0, 5.6, 0), Vector3(2.5, 1.25, 0.3), 0.04, Kit.FAR, rot)
	for side in [-1.0, 1.0]:
		var n: Vector3 = b * Vector3(0, 0, side)
		k.panel("sign", ps + Vector3(0, 5.6, 0) + n * 0.155, n, 2.3, 0.56, Rect2(0, 0, 1, 1), Kit.FAR)
		k.panel("atlas_out", ps + Vector3(0, 4.35, 0) + n * 0.11, n, 0.9, 0.9, Kit.cell(Kit.C_PICTO), Kit.FAR)
	k.cbox("ext_trim", ps + Vector3(0, 4.35, 0), Vector3(1.0, 1.0, 0.2), 0.03, Kit.FAR, rot)
	_lamp(ps + Vector3(0, 5.4, 0) + b * Vector3(0, 0, 1.2), Color(1.0, 0.8, 0.52), 0.6, false)
	_solid(ps + Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.5))
	# bench and ashtray bin by the office door, buckets of plants either side of it
	var bn := Vector3(17.4, 0.08, BD + 0.45)
	k.cbox("o_wood", bn + Vector3(0, 0.45, 0), Vector3(1.6, 0.05, 0.42), 0.01)
	k.cbox("o_wood", bn + Vector3(0, 0.8, -0.2), Vector3(1.6, 0.3, 0.04), 0.01)
	for x in [-0.7, 0.7]:
		k.box("o_steel", bn + Vector3(x, 0.22, 0), Vector3(0.05, 0.44, 0.4))
		k.box("o_steel", bn + Vector3(x, 0.62, -0.2), Vector3(0.05, 0.4, 0.04))
	_solid(bn + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.45))
	k.cyl("o_steel", bn + Vector3(1.2, 0, 0.05), Vector3.UP, 0.18, 0.7, 10)
	k.cyl("o_pot", bn + Vector3(1.2, 0.7, 0.05), Vector3.UP, 0.16, 0.03, 10)
	var bench_spot := _spot(bn + Vector3(-0.2, 0, 0.32), Vector3(0, 0, 1))
	_use(bn + Vector3(0, 0.5, 0), Vector3(1.6, 0.6, 0.5), func() -> String: return "%s: Sit on the bench" % _e(),
		func() -> void: Game.message.emit("The bench by the door: the Loop's lights through the gap in the lots, a full ashtray, the hum of the sign."),
		"use", {"gesture": "sit_idle", "gesture_first": true, "gesture_spot": bench_spot})
	spots["miren_bench"] = bench_spot   # sitting on the bench outside the office door
	spots["miren_smoke"] = _spot(bn + Vector3(1.0, 0, 0.7), Vector3(-0.3, 0, 1))   # standing by the ashtray, smoking
	for x in [14.2, 16.05]:
		_plant(Vector3(x, 0.08, BD + 0.3), 0.8, "o_pot", "o_plant", Kit.NEAR)
	# a tyre stack and an air line post at the forecourt's edge, a sack barrow
	for i in 5:
		k.cyl("o_rubber", Vector3(-0.6, 0.08 + i * 0.21, BD + 1.2), Vector3.UP, 0.3, 0.2, 12)
	_solid(Vector3(-0.6, 0.6, BD + 1.2), Vector3(0.6, 1.05, 0.6))
	var ap := Vector3(20.3, 0.08, BD + 6.0)
	k.cbox("o_steel", ap + Vector3(0, 0.6, 0), Vector3(0.3, 1.2, 0.25), 0.03)
	k.cbox("ext_trim", ap + Vector3(0, 1.3, 0), Vector3(0.34, 0.2, 0.29), 0.03)
	k.cyl("o_rubber", ap + Vector3(0, 0.6, 0.13), Vector3(0, 0, 1), 0.14, 0.05, 10, Kit.NEAR, false)
	_solid(ap + Vector3(0, 0.7, 0), Vector3(0.3, 1.4, 0.25))
	spots["forecourt"] = _spot(Vector3(11.0, 0.08, BD + 4.0), Vector3(0, 0, -1))   # on the forecourt, facing the garage
	# rooftop: a water tank on a stand, an extractor, vent pipes, an aerial
	var rt := Vector3(4.5, ROOF, 4.0)
	for x in [-0.6, 0.6]:
		for z in [-0.6, 0.6]:
			k.box("ext_trim", rt + Vector3(x, 0.5, z), Vector3(0.08, 1.0, 0.08), Kit.FAR)
	k.cyl("o_steel", rt + Vector3(0, 1.0, 0), Vector3.UP, 0.85, 1.4, 12, Kit.FAR)
	k.cbox("ext_trim", Vector3(9.5, ROOF + 0.4, 3.0), Vector3(1.2, 0.8, 1.0), 0.04, Kit.FAR)
	k.cyl("o_steel", Vector3(9.5, ROOF + 0.8, 3.0), Vector3.UP, 0.35, 0.3, 10, Kit.FAR, true, 0.25)
	for p in [Vector3(16.0, ROOF, 2.0), Vector3(12.5, ROOF, 9.0)]:
		k.cyl("o_steel", p, Vector3.UP, 0.08, 0.9, 8, Kit.FAR)
		k.cyl("ext_trim", p + Vector3(0, 0.9, 0), Vector3.UP, 0.14, 0.12, 8, Kit.FAR, true, 0.02)
	k.bar("ext_trim", Vector3(19.5, ROOF, 1.5), Vector3(19.5, ROOF + 3.5, 1.5), 0.02, Kit.FAR)
	for y in [2.6, 3.0, 3.3]:
		k.bar("ext_trim", Vector3(19.0, ROOF + y, 1.5), Vector3(20.0, ROOF + y, 1.5), 0.01, Kit.FAR)


## Kiln's ground district (kiln.gd), for its road field.
func _kiln():
	if w.outlands == null:
		return null
	for d in w.outlands.districts:
		if d.has_method("under_deck") and d.has_method("field"):
			return d
	return null


## How far the forecourt runs (z) at x from z0 before the pavement (0.1 m steps).
func _reach(kiln, x: float, z0: float) -> float:
	var z := z0
	while z < 40.0 and _lot_ok(kiln, x, z + 0.1):
		z += 0.1
	return z


## True where the site-frame point (x, z) is lot ground (not pavement or road).
func _lot_ok(kiln, x: float, z: float) -> bool:
	if kiln == null:
		return z < BD + 10.0 and x < 23.0
	return kiln.field(ORIGIN + Vector2(x, z)) >= kiln.KERB + 0.4


# --- the side yard -------------------------------------------------------------------------------------

func _yard() -> void:
	var x0 := -8.2
	var z0 := 0.3
	# corrugated fence along the west and north, on posts
	for run in [[Vector3(x0, 0, z0), Vector3(x0, 0, BD + 0.5)], [Vector3(x0, 0, z0), Vector3(0, 0, z0)]]:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var n := int(a.distance_to(b) / 2.5)
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			k.box("ext_trim", p + Vector3(0, 1.1, 0), Vector3(0.08, 2.2, 0.08), Kit.FAR)
		var c := (a + b) / 2.0
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var s := Vector3(a.distance_to(b), 2.0, 0.04) if along_x else Vector3(0.04, 2.0, a.distance_to(b))
		k.box("fence", c + Vector3(0, 1.1, 0), s, Kit.FAR)
		_solid(c + Vector3(0, 1.1, 0), s + Vector3(0.1, 0, 0.1))
	# a car shell under a tarp, a pile of tyres, pallets, an engine block, gas bottles in a cage
	var cs := Vector3(-4.3, 0.04, 6.5)
	k.cbox("tarp", cs + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 4.0), 0.25, Kit.NEAR, 0.15)
	k.cbox("tarp", cs + Vector3(-0.05, 1.05, -0.2), Vector3(1.4, 0.4, 2.0), 0.18, Kit.NEAR, 0.15)
	for p in [Vector3(-1.0, -0.5, 1.6), Vector3(0.9, -0.5, -1.6)]:
		k.cyl("o_rubber", cs + Basis(Vector3.UP, 0.15) * Vector3(p.x, 0.0, p.z), Vector3.UP, 0.3, 0.2, 10)
	_solid(cs + Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 4.1), 0.15)
	for i in 9:
		var p := Vector3(-6.6 + (i % 3) * 0.35, 0.04 + (i / 3) * 0.2, 12.4 + (i % 2) * 0.3)
		k.cyl("o_rubber", p, Vector3.UP, 0.32, 0.2, 12)
	_solid(Vector3(-6.25, 0.35, 12.55), Vector3(1.4, 0.7, 1.0))
	for j in 5:
		k.cbox("o_wood", Vector3(-2.0, 0.08 + j * 0.15, 1.4), Vector3(1.2, 0.13, 1.0), 0.01, Kit.NEAR, 0.05 * (j % 2))
	_solid(Vector3(-2.0, 0.4, 1.4), Vector3(1.2, 0.8, 1.0))
	var eb := Vector3(-2.2, 0.04, 11.5)
	k.cbox("o_wood", eb + Vector3(0, 0.07, 0), Vector3(1.1, 0.14, 1.0), 0.01)
	k.cbox("o_rust", eb + Vector3(0, 0.45, 0), Vector3(0.6, 0.6, 0.75), 0.06)
	k.cbox("o_rust", eb + Vector3(0, 0.8, 0), Vector3(0.45, 0.12, 0.8), 0.03)
	_solid(eb + Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 1.0))
	var gb := Vector3(-7.5, 0.04, 2.0)
	for i in 3:
		k.cyl("o_steel", gb + Vector3(0, 0, i * 0.42), Vector3.UP, 0.17, 1.1, 10, Kit.NEAR, true, 0.12)
	k.box("ext_trim", gb + Vector3(0.22, 0.7, 0.42), Vector3(0.03, 1.4, 1.3), Kit.NEAR)
	_solid(gb + Vector3(0, 0.6, 0.42), Vector3(0.5, 1.2, 1.3))


# --- spots ------------------------------------------------------------------------------------------

func _spots() -> void:
	spots["miren_garage"] = _spot(Vector3(3.9, FLOOR, 12.8), Vector3(0, 0, 1))   # Miren at the tail of the racer on the lift, out from under it, turned to the bay door (whoever walks in meets her face on)
	spots["junk_car"] = _spot(Vector3(11.45, FLOOR, 10.9), Vector3(-1, 0, 0))     # beside the junk car's driver door
