extends RefCounted
## Cigarette machines: where a pack is bought (Game.buy_cigs). One beside the ward's noodle stall, one in
## Harbour Tower's lobby, and one by each usable market counter (stalls.gd `counters`).
##
## Placed after the world is built, in the first clear spot found round each anchor: a fixed list of
## spots tried in order and a physics overlap test, so no random numbers are drawn from anyone's RNG and
## nothing else in the city moves. A counter with no clear spot near it simply has no machine.

const Tex := preload("res://scripts/textures.gd")
const SIZE := Vector3(0.8, 1.7, 0.55)
const GLOW := Color(0.95, 0.35, 0.55)
const SEED := 4417   # its own, for the texture only

var w
var material: ShaderMaterial
var placed: Array[Node3D] = []


func place(world) -> void:
	w = world
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	material = w.mat(Tex.vending(rng, GLOW), w.face_uv(1, 1))
	material.set_meta("light_cap", w.SIGN_LIGHTS)
	_near(w.stall_pos, Vector3.FORWARD, Vector3.RIGHT, 0.6, 1.5)
	_near(w.lobby_pos, Vector3.FORWARD, Vector3.RIGHT, 0.0, 1.0)
	for counter in w.island.stalls.counters:
		var hw := 1.0
		for child in counter.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				hw = maxf(hw, (child.shape as BoxShape3D).size.x / 2.0)
		var b: Basis = counter.global_transform.basis.orthonormalized()
		_near(counter.global_position, b.z, b.x, hw, 1.0)


## Tries spots beside and in front of an anchor (either side, both ways along `ahead`) and builds a
## machine at the first one that is clear, on the ground, and level with the anchor's floor.
func _near(at: Vector3, ahead: Vector3, side: Vector3, half: float, out: float) -> void:
	var floor_y: float = w.ground_at(at + Vector3(0, 0.5, 0)) if at.y < 4.0 else at.y - 1.0
	var tries := []
	for s in [1.0, -1.0]:
		for a in [-out, out, 0.0, -out * 1.8, out * 1.8]:
			tries.append(side * s * (half + 0.55) + ahead * a)
	tries.append(ahead * (out + 1.2))
	tries.append(-ahead * (out + 1.2))
	for d in tries:
		var p: Vector3 = Vector3(at.x, 0.0, at.z) + d
		var g: float = w.ground_at(Vector3(p.x, floor_y + 0.5, p.z))
		if is_nan(g) or absf(g - floor_y) > 0.25:
			continue
		var centre := Vector3(p.x, g + SIZE.y / 2.0 + 0.04, p.z)
		var facing := atan2(-d.x, -d.z)   # its front looks back toward the anchor
		if _clear(centre, facing):
			_build(centre, facing)
			return


func _clear(centre: Vector3, yaw: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = SIZE + Vector3(0.3, -0.06, 0.3)   # a little room round it to walk up to
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(Vector3.UP, yaw), centre)
	return w.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _build(centre: Vector3, yaw: float) -> void:
	var m: Node3D = w.box(centre, SIZE, material, true)
	m.rotation.y = yaw
	m.set_meta("tip", "cigs")
	m.set_meta("prompt", func() -> String:
		return "E: Buy cigarettes (%d cr, %d left)" % [Game.CIG_PACK_COST, Game.cigs] if Game.cigs > 0 \
			else "E: Buy cigarettes (%d cr)" % Game.CIG_PACK_COST)
	m.set_meta("action", func() -> void: Game.buy_cigs())
	m.set_meta("gesture", "interact")
	placed.append(m)
