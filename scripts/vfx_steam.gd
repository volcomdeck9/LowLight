extends Node3D
## Puffs for vfx.gd: steam from street ironwork (manholes and gully grates that island.gd and
## detail.gd draw), noodle counters and rooftop stacks near the camera, and the spray and
## downwash vfx.gd adds through `puff`. One MultiMesh ring buffer; a puff is written once at
## birth and vfx_puff.gdshader moves and fades it from then on. Which iron steams is a hash of
## its position; stacks come from this node's own RNG. Add more in `_plan_emitters` with `_emitter`.

const Tex := preload("res://scripts/textures.gd")
const PUFF_SHADER := preload("res://shaders/vfx_puff.gdshader")

const PUFFS := 384                # the whole pool: steam, spray, downwash, tyre and cigarette smoke share it
const STEAM_RANGE := 80.0         # vents further from the camera than this are idle
const STEAM_VENTS := 14           # and only this many of the nearest ones steam, to fit the pool
const STEAM_LIFE := 3.6           # seconds a steam puff lives
const STEAM_RATE := 1.6           # puffs per second per vent (counters and stacks vary it)
const VENT_ONE_IN := 3            # (the old random street-edge vents: their RNG draws are kept, nothing is built)
const MANHOLE_ONE_IN := 3         # one manhole in this many steams...
const GRATE_ONE_IN := 6           # ...and one gully grate in this many
const SMOKE_TEX_SIZE := 256       # one wisp's cell in the 2 x 2 atlas
const SMOKE_TEX_VERSION := 3      # bump to repaint the cached wisps
const SMOKE_CACHE := "user://texcache/smoke/"
const STACK_ONE_IN := 3           # one rooftop in this many has a steaming stack
const PUFF_WRAP := 60.0           # birth times count round this (some renderers keep them as half floats)
## Where unused instances are parked: shrunk to nothing, below the ground.
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))
const EVERYWHERE := AABB(Vector3(-1000, -10, -1000), Vector3(2000, 400, 2000))

var w                             # the world
var rng := RandomNumberGenerator.new()
var clock := 0.0
var puffs: MultiMesh
var puff_mat: ShaderMaterial
var next_puff := 0
var puff_death := PackedFloat32Array()   # clock time each puff dies; it is parked once past it
var reap := 0.0
var emitters: Array[Dictionary] = []   # {"pos", "rate", "life", "density", "size", "tint" (or null), "due", "dist"}
var active: Array[Dictionary] = []     # emitters steaming now, refreshed a few times a second
var refresh := 0.0


func setup(world, rng_seed: int) -> void:
	w = world
	rng.seed = rng_seed
	puff_mat = ShaderMaterial.new()
	puff_mat.shader = PUFF_SHADER
	Tex.puff(rng)   # the old lumpy puffs: no longer drawn, but painting them draws from this RNG
	puff_mat.set_shader_parameter("puff_tex", smoke_tex())
	puff_mat.set_shader_parameter("fog_color", w.FOG)
	var quad := QuadMesh.new()
	puffs = pool(self, "Puffs", quad, PUFFS, puff_mat)
	puff_death.resize(PUFFS)
	_plan_emitters()


## A MultiMesh of `count` parked instances with colours and custom data, as a child of `parent`.
static func pool(parent: Node, title: String, mesh: Mesh, count: int, material: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, HIDDEN)
		mm.set_instance_custom_data(i, Color(0.0, 1.0, 0.0, 0.0))
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.material_override = material
	node.custom_aabb = EVERYWHERE   # instances are spread over the whole island
	parent.add_child(node)
	return mm


## `stack` > 0: nothing is drawn under this vent, so a vent pipe that tall is put up beneath it (`_build_stacks`).
func _emitter(pos: Vector3, rate: float, life: float, density: float, size: float, rise := 1.0, grow := 1.0, stack := 0.0) -> void:
	emitters.append({"pos": pos, "rate": rate, "life": life, "density": density, "size": size,
		"rise": rise, "grow": grow, "stack": stack, "tint": null, "due": 0.0})


## Vents: every noodle counter, some of the street ironwork (a hash of where it is: one manhole in
## MANHOLE_ONE_IN, one grate in GRATE_ONE_IN; not under a low ramp or a paved-over avenue corner),
## one rooftop in STACK_ONE_IN (this node's RNG).
func _plan_emitters() -> void:
	var island = w.island
	for c in island.stalls.counters:
		_emitter((c as Node3D).global_position + Vector3(0, 1.2, 0), STEAM_RATE * 2.0, 2.4, 0.75, 0.6, 0.8, 0.8)
	# The old street-edge vents rose from bare road. Their draws are kept so the rooftop stacks
	# below stay where they were; nothing is made from them.
	for cell in island.land:
		for side in [Vector2i(1, 0), Vector2i(0, 1)]:
			if rng.randi() % VENT_ONE_IN != 0 or not island.land.has(cell + side):
				continue
			rng.randf_range(-9.0, 9.0)
			rng.randf()
	var iron: Array = island.iron.duplicate()
	iron.append_array(w.get_meta("ward_iron", []))
	for spot in iron:
		var p: Vector3 = spot[0]
		var manhole: bool = spot[1] == "manhole"
		var roll: int = absi(hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))))
		if roll % (MANHOLE_ONE_IN if manhole else GRATE_ONE_IN) != 0:
			continue
		if spot.size() > 2 and island.avenues.owns(spot[2]) and island.avenues.open(Vector2(p.x, p.z)) > 0.0:
			continue   # an avenue's pavement is laid over it
		if w.roads.blocks_street(p):
			continue
		if manhole:   # a steady column through the lid's holes
			_emitter(p + Vector3(0, 0.05, 0), STEAM_RATE * 2.2, STEAM_LIFE, 0.9, 0.75, 1.1, 1.1)
		else:         # thinner, drifting off the kerb
			_emitter(p + Vector3(0, 0.05, 0), STEAM_RATE * 1.4, STEAM_LIFE * 0.8, 0.7, 0.6, 0.8, 0.9)
	# Rooftops: the top of the highest part of each downtown tower, and the ward's towers.
	var tops := {}
	for part in island.towers:
		if part["kind"] != "tier" and part["kind"] != "slab":
			continue
		var box: AABB = part["box"]
		var key := Vector2i(roundi(box.get_center().x), roundi(box.get_center().z))   # a tower's tiers share a centre
		if not tops.has(key) or (tops[key] as AABB).end.y < box.end.y:
			tops[key] = box
	for key in tops:
		var box: AABB = tops[key]
		if rng.randi() % STACK_ONE_IN == 0:
			var p := Vector3(box.position.x + box.size.x * rng.randf_range(0.2, 0.8), box.end.y + 1.5,
				box.position.z + box.size.z * rng.randf_range(0.2, 0.8))
			_emitter(p, STEAM_RATE * 0.8, STEAM_LIFE * 1.4, 0.8, 1.8, 1.0, 1.0, 1.5)
	for t in w.towers:
		if rng.randi() % STACK_ONE_IN == 0:
			_emitter(Vector3(t["x"], float(t["h"]) + 1.0, t["z"]), STEAM_RATE * 0.8, STEAM_LIFE * 1.2, 0.75, 1.3, 1.0, 1.0, 1.0)
	build_stacks.call_deferred()   # after the districts have added theirs (kiln.gd `_vents` is deferred too)


## A vent pipe with a cowl under every rooftop vent that has nothing drawn beneath it: two MultiMeshes,
## one draw each. Built once; no shared RNG (the texture is a flat colour).
var stacks_built := false
func build_stacks() -> void:
	if stacks_built:
		return
	stacks_built = true
	var spots: Array = []
	for e in emitters:
		if float(e.get("stack", 0.0)) > 0.0:
			spots.append(e)
	if spots.is_empty():
		return
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.2, 0.22))
	var tex := ImageTexture.create_from_image(img)
	var metal: ShaderMaterial = w.mat(tex)
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.28
	pipe.bottom_radius = 0.32
	pipe.height = 1.0
	pipe.radial_segments = 10
	pipe.rings = 1
	var cowl := CylinderMesh.new()
	cowl.top_radius = 0.12
	cowl.bottom_radius = 0.5
	cowl.height = 0.22
	cowl.radial_segments = 10
	cowl.rings = 1
	for part in [[pipe, "VentPipes"], [cowl, "VentCowls"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			var p: Vector3 = spots[i]["pos"]
			var h: float = spots[i]["stack"]
			if part[1] == "VentPipes":
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, h, 1)), p - Vector3(0, h * 0.5, 0)))
			else:   # the cowl: a hood 6 cm over the pipe's mouth, so the steam comes out from under it
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.28, 0)))
		var node := MultiMeshInstance3D.new()
		node.name = part[1]
		node.multimesh = mm
		node.material_override = metal
		node.custom_aabb = EVERYWHERE
		add_child(node)
	for e in spots:   # the puffs leave from under the cowl
		e["pos"] = (e["pos"] as Vector3) + Vector3(0, 0.12, 0)


## The colour of the light round a vent: a smoggy grey plus the nearest lamps and signs.
func _tint_at(p: Vector3) -> Color:
	var sum := Vector3(0.36, 0.34, 0.42)
	var island = w.island
	for pool in [[island.lights_pos, island.lights_col], [w.light_pos, w.light_col]]:
		var at: Array = pool[0]
		var col: Array = pool[1]
		for i in at.size():
			var d: float = (at[i] as Vector3).distance_to(p)
			if d < 14.0:
				var f := 1.0 - d / 14.0
				sum += (col[i] as Vector3) * f * f * 0.4
	return Color(minf(sum.x, 0.85), minf(sum.y, 0.85), minf(sum.z, 0.85))


## One puff. `rise` and `grow` scale how fast it climbs and how wide it spreads (1 = the material's).
func puff(pos: Vector3, life: float, drift: Vector2, tint: Color, density: float, size: float, rise := 1.0, grow := 1.0) -> void:
	puffs.set_instance_transform(next_puff, Transform3D(Basis.from_scale(Vector3(size, size * rise, size * grow)), pos))
	puffs.set_instance_custom_data(next_puff, Color(fposmod(clock, PUFF_WRAP), life, drift.x, drift.y))
	puff_death[next_puff] = clock + life
	puffs.set_instance_color(next_puff, Color(tint.r, tint.g, tint.b, density))
	next_puff = (next_puff + 1) % PUFFS


func clear() -> void:
	for i in PUFFS:
		puffs.set_instance_transform(i, HIDDEN)
		puff_death[i] = 0.0


## Parks puffs that have died, so their birth time cannot come round again on the wrapped clock.
func _reap(delta: float) -> void:
	reap -= delta
	if reap > 0.0:
		return
	reap = 1.0
	for i in PUFFS:
		if puff_death[i] > 0.0 and puff_death[i] < clock:
			puffs.set_instance_transform(i, HIDDEN)
			puff_death[i] = 0.0


## Every frame: advances the clock and parks dead puffs; with `vents`, the vents near `eye` steam.
func tick(delta: float, eye: Vector3, vents: bool) -> void:
	clock += delta
	puff_mat.set_shader_parameter("now", fposmod(clock, PUFF_WRAP))
	_reap(delta)
	if not vents:
		return
	refresh -= delta
	if refresh <= 0.0:
		refresh = 0.4
		active.clear()
		for e in emitters:
			var d := (e["pos"] as Vector3).distance_to(eye)
			if d < STEAM_RANGE:
				e["dist"] = d
				active.append(e)
		active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["dist"] < b["dist"])
		active.resize(mini(active.size(), STEAM_VENTS))
		for e in active:
			if e["tint"] == null:
				e["tint"] = _tint_at(e["pos"])
	for e in active:
		e["due"] = float(e["due"]) - delta
		if e["due"] > 0.0:
			continue
		e["due"] = (0.6 + rng.randf() * 0.8) / float(e["rate"])
		var p: Vector3 = e["pos"] + Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
		var drift := Vector2(0.25 + rng.randf_range(-0.2, 0.2), 0.1 + rng.randf_range(-0.2, 0.2))   # a light breeze
		puff(p, float(e["life"]) * rng.randf_range(0.8, 1.2), drift, e["tint"], e["density"], e["size"],
			float(e.get("rise", 1.0)), float(e.get("grow", 1.0)))


## The four smoke wisps, 2 x 2 in one atlas (A density, R light from the top-left, G fine detail the
## shader erodes by). Fractal noise inside a noise-warped round edge, so each reads as a ragged
## wisp, not a ball. Painted once and kept in SMOKE_CACHE; mipmapped. Draws on no shared RNG.
static var _smoke: ImageTexture


static func smoke_tex() -> ImageTexture:
	if _smoke != null:
		return _smoke
	var path := SMOKE_CACHE + "wisps_%d_%d.res" % [SMOKE_TEX_SIZE, SMOKE_TEX_VERSION]
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			_smoke = hit
			return _smoke
	var n := SMOKE_TEX_SIZE
	var img := Image.create(n * 2, n * 2, false, Image.FORMAT_RGBA8)
	for cell in 4:
		var fine := FastNoiseLite.new()
		fine.seed = 5101 + cell * 17
		fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fine.fractal_type = FastNoiseLite.FRACTAL_FBM
		fine.fractal_octaves = 4
		fine.fractal_gain = 0.42
		fine.frequency = 2.4 / n
		var broad := FastNoiseLite.new()
		broad.seed = 7303 + cell * 29
		broad.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		broad.fractal_octaves = 2
		broad.frequency = 1.6 / n
		var a := fine.get_image(n, n, false, false, true).get_data()
		var b := broad.get_image(n, n, false, false, true).get_data()
		var ox := (cell % 2) * n
		var oy := (cell / 2) * n
		var half := n * 0.5
		var lift := int(n * 0.04)   # how far up-left the light is sampled from
		for y in n:
			for x in n:
				var i := y * n + x
				var f := a[i] / 255.0
				var dx := (x - half + 0.5) / half
				var dy := (y - half + 0.5) / half
				# A ragged edge: the radius pushed in and out by the broad noise.
				var dist := sqrt(dx * dx + dy * dy)
				var r := dist * (0.8 + (b[i] / 255.0) * 0.55)
				# Never reaches the cell's border (turned quads and mipmaps would cut or bleed it).
				var edge := clampf((0.95 - r) / 0.55, 0.0, 1.0) * clampf((0.9 - dist) / 0.15, 0.0, 1.0)
				edge = edge * edge * (3.0 - 2.0 * edge)
				var dens := clampf(edge * 1.35 - (1.0 - f) * 0.8, 0.0, 1.0)
				if dens <= 0.0:
					continue
				var up := a[maxi(y - lift, 0) * n + maxi(x - lift, 0)] / 255.0
				var light := clampf(0.55 + (f - up) * 1.8 - dy * 0.22 - dx * 0.1, 0.0, 1.0)
				img.set_pixel(ox + x, oy + y, Color(light, f, 0.0, pow(dens, 0.85)))
	img.generate_mipmaps()
	_smoke = ImageTexture.create_from_image(img)
	DirAccess.make_dir_recursive_absolute(SMOKE_CACHE)
	ResourceSaver.save(_smoke, path)
	return _smoke
