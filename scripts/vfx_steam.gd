extends Node3D
## Puffs for vfx.gd: steam from street vents, noodle counters and rooftop stacks near the
## camera, and the spray and downwash vfx.gd adds through `puff`. One MultiMesh ring buffer;
## a puff is written once at birth and vfx_puff.gdshader moves and fades it from then on.
## Vents are fixed from this node's own RNG; add more in `_plan_emitters` with `_emitter`.

const Tex := preload("res://scripts/textures.gd")
const PUFF_SHADER := preload("res://shaders/vfx_puff.gdshader")

const PUFFS := 256                # the whole pool: steam, spray, downwash, tyre and cigarette smoke share it
const STEAM_RANGE := 80.0         # vents further from the camera than this are idle
const STEAM_VENTS := 14           # and only this many of the nearest ones steam, to fit the pool
const STEAM_LIFE := 3.6           # seconds a steam puff lives
const STEAM_RATE := 1.6           # puffs per second per vent (counters and stacks vary it)
const VENT_ONE_IN := 3            # one street edge in this many has a steaming vent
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
	puff_mat.set_shader_parameter("puff_tex", Tex.puff(rng))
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


func _emitter(pos: Vector3, rate: float, life: float, density: float, size: float) -> void:
	emitters.append({"pos": pos, "rate": rate, "life": life, "density": density, "size": size,
		"tint": null, "due": 0.0})


## Vents, fixed from this node's RNG: every noodle counter, one street edge in VENT_ONE_IN
## (between two land cells, not under a low ramp), one rooftop in STACK_ONE_IN.
func _plan_emitters() -> void:
	var island = w.island
	for c in island.stalls.counters:
		_emitter((c as Node3D).global_position + Vector3(0, 1.2, 0), STEAM_RATE * 1.5, 2.4, 0.7, 0.7)
	var h: float = w.PITCH / 2.0
	for cell in island.land:
		for side in [Vector2i(1, 0), Vector2i(0, 1)]:
			if rng.randi() % VENT_ONE_IN != 0 or not island.land.has(cell + side):
				continue
			var along := rng.randf_range(-9.0, 9.0) + (2.0 if rng.randf() < 0.5 else -2.0)
			var c: Vector3 = island._centre_of(cell)
			var p := c + (Vector3(h, 0.05, along) if side.x == 1 else Vector3(along, 0.05, h))
			if not w.roads.blocks_street(p):
				_emitter(p, STEAM_RATE, STEAM_LIFE, 0.8, 1.1)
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
			_emitter(p, STEAM_RATE * 0.8, STEAM_LIFE * 1.4, 0.8, 1.8)
	for t in w.towers:
		if rng.randi() % STACK_ONE_IN == 0:
			_emitter(Vector3(t["x"], float(t["h"]) + 1.0, t["z"]), STEAM_RATE * 0.8, STEAM_LIFE * 1.2, 0.75, 1.3)


## The colour of the light round a vent: a smoggy grey plus the nearest lamps and signs.
func _tint_at(p: Vector3) -> Color:
	var sum := Vector3(0.28, 0.26, 0.33)
	var island = w.island
	for pool in [[island.lights_pos, island.lights_col], [w.light_pos, w.light_col]]:
		var at: Array = pool[0]
		var col: Array = pool[1]
		for i in at.size():
			var d: float = (at[i] as Vector3).distance_to(p)
			if d < 14.0:
				var f := 1.0 - d / 14.0
				sum += (col[i] as Vector3) * f * f * 0.3
	return Color(minf(sum.x, 0.8), minf(sum.y, 0.8), minf(sum.z, 0.8))


func puff(pos: Vector3, life: float, drift: Vector2, tint: Color, density: float, size: float) -> void:
	puffs.set_instance_transform(next_puff, Transform3D(Basis.from_scale(Vector3.ONE * size), pos))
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
		puff(p, float(e["life"]) * rng.randf_range(0.8, 1.2), drift, e["tint"], e["density"], e["size"])
