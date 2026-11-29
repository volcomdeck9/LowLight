extends Node3D
## Tyre marks and smoke for sliding vehicles. One shared node for the whole
## world: each kind is a single MultiMesh, so hundreds of marks cost one draw
## call. Marks are a ring buffer, so the oldest are overwritten.

const Tex := preload("res://scripts/textures.gd")

const MARKS := 500
const PUFFS := 90
const PUFF_LIFE := 0.7
const EVERYWHERE := AABB(Vector3(-320, -5, -320), Vector3(640, 100, 640))   # the island and the expressway ring

var marks: MultiMesh
var puffs: MultiMesh
var next_mark := 0
var next_puff := 0
var puff_pos: Array[Vector3] = []
var puff_vel: Array[Vector3] = []
var puff_age: Array[float] = []
## Where unused instances are parked: shrunk to nothing, below the ground.
var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0))


func setup(world, rng: RandomNumberGenerator) -> void:
	marks = _pool(Vector3(0.2, 0.01, 0.6), MARKS, world.mat(Tex.noise(rng, Color(0.025, 0.025, 0.03), 0.01)))
	puffs = _pool(Vector3(0.34, 0.34, 0.34), PUFFS, world.mat(Tex.noise(rng, Color(0.62, 0.62, 0.68), 0.05), Vector2.ONE, Color.WHITE, 0.35))
	for i in PUFFS:
		puff_pos.append(Vector3.ZERO)
		puff_vel.append(Vector3.ZERO)
		puff_age.append(PUFF_LIFE)


func _pool(size: Vector3, count: int, material: ShaderMaterial) -> MultiMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, hidden)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.custom_aabb = EVERYWHERE  # instances are spread over the whole island
	add_child(node)
	return mm


## Lays one tyre mark on the road under `pos` (a tyre's contact point), pointing along `yaw`.
func mark(pos: Vector3, yaw: float) -> void:
	marks.set_instance_transform(next_mark, Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.024, 0)))
	next_mark = (next_mark + 1) % MARKS


## Starts one puff of tyre smoke.
func puff(pos: Vector3, drift: Vector3) -> void:
	puff_pos[next_puff] = pos + Vector3(randf_range(-0.15, 0.15), 0.2, randf_range(-0.15, 0.15))
	puff_vel[next_puff] = drift * 0.15 + Vector3(randf_range(-0.4, 0.4), randf_range(0.9, 1.6), randf_range(-0.4, 0.4))
	puff_age[next_puff] = 0.0
	next_puff = (next_puff + 1) % PUFFS


func _process(delta: float) -> void:
	if Game.paused:
		return
	for i in PUFFS:
		if puff_age[i] >= PUFF_LIFE:
			continue
		puff_age[i] += delta
		if puff_age[i] >= PUFF_LIFE:
			puffs.set_instance_transform(i, hidden)
			continue
		puff_pos[i] += puff_vel[i] * delta
		var t := puff_age[i] / PUFF_LIFE
		var size := 0.35 + 1.1 * t if t < 0.6 else 1.01 * (1.0 - t) / 0.4  # swell, then shrink away
		puffs.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(size, 0.01)), puff_pos[i]))
