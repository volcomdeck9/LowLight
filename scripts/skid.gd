extends Node3D
## Tyre marks and smoke for sliding vehicles. One shared node for the whole world. Marks are a
## single MultiMesh ring buffer, so hundreds cost one draw call and the oldest are overwritten.
## The smoke is billow puffs in vfx.gd's shared pool (vfx_steam.gd), so it looks like the rest
## of the city's smoke and steam; with the effects switched off there is no tyre smoke.

const Tex := preload("res://scripts/textures.gd")

const MARKS := 500
const SMOKE_LIFE := 1.7          # s a puff of tyre smoke lasts
const SMOKE_SIZE := 0.6          # its scale in the shared puff pool (grows to ~2 m)
const SMOKE_TINT := Color(0.7, 0.7, 0.75)
const SMOKE_RISE := 0.3          # rises slowly and rolls out low behind the car
const SMOKE_GROW := 1.15
const EVERYWHERE := AABB(Vector3(-320, -5, -320), Vector3(640, 100, 640))   # the island and the expressway ring

var w                            # the world
var marks: MultiMesh
var next_mark := 0
## Where unused instances are parked: shrunk to nothing, below the ground.
var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0))


func setup(world, rng: RandomNumberGenerator) -> void:
	w = world
	marks = _pool(Vector3(0.2, 0.01, 0.6), MARKS, world.mat(Tex.noise(rng, Color(0.025, 0.025, 0.03), 0.01)))
	# The old box smoke's texture: no longer used, but painting it draws from the world's RNG,
	# and everything built after this depends on those draws. Keep it.
	Tex.noise(rng, Color(0.62, 0.62, 0.68), 0.05)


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


## Starts one puff of tyre smoke at a tyre, carried a little along the car's slide `drift`.
func puff(pos: Vector3, drift: Vector3) -> void:
	if w == null or w.vfx == null or w.vfx.steam == null:
		return
	var at := pos + Vector3(randf_range(-0.15, 0.15), 0.25, randf_range(-0.15, 0.15))
	var carry := Vector2(drift.x, drift.z) * 0.12 + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
	w.vfx.steam.puff(at, SMOKE_LIFE * randf_range(0.8, 1.2), carry, SMOKE_TINT, 0.6,
		SMOKE_SIZE * randf_range(0.85, 1.15), SMOKE_RISE, SMOKE_GROW)
