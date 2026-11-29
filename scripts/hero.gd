extends Node3D
## The player's stand-in body, seen in the third-person view (idle, walk, run,
## jump). Built from models/hero.scn (tools/bake_hero.gd): a full-detail model with colours baked
## into its vertices, drawn like the street characters: no vertex wobble,
## smooth animation and a strong base light.
##
## While a gun is out (foot.gd) the arms are posed on top of whatever clip is playing: a
## SkeletonModifier3D runs after the animation each frame and calls `poser`, which uses
## `shoulder` and `reach` to put the hands where the gun is. Nothing is posed while `poser`
## is unset, so the clips play untouched with the gun put away.

const MODEL := preload("res://models/hero.scn")
const Tex := preload("res://scripts/textures.gd")
const HEIGHT := 1.8
const SOLE := 0.01

var anim: AnimationPlayer
var skeleton: Skeleton3D
var model: Node3D
var material: ShaderMaterial
var scale_factor := 1.0
var to_model := Transform3D.IDENTITY   # skeleton space -> model space
var ground := {}       # clip -> ground level in model units
var pace := {}         # clip -> natural speed over the ground, metres per second
var clip := ""
var hold := false      # test hook: freeze on a chosen pose (LOWLIGHT_CLIP)
var poser := Callable()   # called with this body after the clip is applied each frame (foot.gd poses the arms)
var arms := {}         # "Right" / "Left" -> [upper arm, forearm, hand] bone numbers


## Runs after the AnimationPlayer has written the frame's pose, so what it sets is not
## overwritten and does not leak into the clips.
class ArmPose extends SkeletonModifier3D:
	var body

	func _process_modification() -> void:
		if body.poser.is_valid():
			body.poser.call(body)


func setup(world) -> void:
	model = MODEL.instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	# The skeleton sits under scaled, turned nodes (Mixamo rigs are in centimetres
	# and Z-up here), so bone positions are brought into the model's space first.
	to_model = model.global_transform.affine_inverse() * skeleton.global_transform
	var low := INF
	var high := -INF
	for b in skeleton.get_bone_count():
		var y := (to_model * skeleton.get_bone_global_rest(b).origin).y
		low = minf(low, y)
		high = maxf(high, y)
	# Bones stop at the toes and the top of the head bone; allow for sole and hair.
	scale_factor = HEIGHT / maxf((high - low) * 1.05, 0.001)
	model.scale = Vector3.ONE * scale_factor

	var rng := RandomNumberGenerator.new()
	material = world.mat(Tex.noise(rng, Color(1, 1, 1), 0.0))
	material.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
	material.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
	material.set_meta("light_cap", world.SIGN_LIGHTS)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		mi.material_override = material
		mi.lod_bias = 8.0

	for name in anim.get_animation_list():
		ground[name] = _measure_ground(name)
		# How fast each clip's feet cover ground at this body's size.
		pace[name] = float(anim.get_animation(name).get_meta("speed", 0.0)) * scale_factor
	ground["jump"] = ground["run"]   # feet are off the floor for most of it; stand where the run stands
	play("idle", 1.0)
	_find_arms()


## Finds the arm bones by the end of their names (any Mixamo prefix) and adds the modifier.
func _find_arms() -> void:
	for side in ["Right", "Left"]:
		var chain := [-1, -1, -1]
		for b in skeleton.get_bone_count():
			var bone := skeleton.get_bone_name(b)
			if bone.ends_with(side + "Arm"):
				chain[0] = b
			elif bone.ends_with(side + "ForeArm"):
				chain[1] = b
			elif bone.ends_with(side + "Hand"):
				chain[2] = b
		if chain.min() >= 0:
			arms[side] = chain
	var pose := ArmPose.new()
	pose.body = self
	skeleton.add_child(pose)


## Where a shoulder joint is now, in the world. `side` is "Right" or "Left".
func shoulder(side: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(arms[side][0]).origin


## Bends one arm so its wrist reaches `target` (world), the elbow leaning toward `pole` (a
## world direction); an arm too short points straight at it. Returns where the wrist ends up.
## Only for `poser`: outside the modifier the next animation frame would undo it.
func reach(side: String, target: Vector3, pole: Vector3) -> Vector3:
	var chain: Array = arms[side]
	var inv := skeleton.global_transform.affine_inverse()
	var from := skeleton.get_bone_global_pose(chain[0]).origin
	var elbow := skeleton.get_bone_global_pose(chain[1]).origin
	var upper := from.distance_to(elbow)
	var fore := elbow.distance_to(skeleton.get_bone_global_pose(chain[2]).origin)
	var to := inv * target - from
	var dist := clampf(to.length(), absf(upper - fore) + 0.01 * upper, (upper + fore) * 0.999)
	var along := to.normalized()
	var out := inv.basis * pole
	out = (out - along * out.dot(along)).normalized()
	# The elbow sits on the circle both bone lengths allow, on the pole's side.
	var near := clampf((upper * upper + dist * dist - fore * fore) / (2.0 * upper * dist), -1.0, 1.0)
	var bend := from + along * (upper * near) + out * (upper * sqrt(1.0 - near * near))
	_point(chain[0], chain[1], bend - from)
	_point(chain[1], chain[2], from + along * dist - skeleton.get_bone_global_pose(chain[1]).origin)
	return skeleton.global_transform * skeleton.get_bone_global_pose(chain[2]).origin


## Turns `bone` by the shortest arc that lines its child up with `want` (skeleton space).
func _point(bone: int, child: int, want: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var now := (skeleton.get_bone_global_pose(child).origin - pose.origin).normalized()
	want = want.normalized()
	if now.is_zero_approx() or want.is_zero_approx() or now.dot(want) < -0.9999:
		return
	pose.basis = Basis(Quaternion(now, want)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


## Lowest point the feet reach in a clip, so the soles sit on the ground.
func _measure_ground(name: String) -> float:
	anim.play(name)
	var lowest: Array[float] = []
	var length := anim.current_animation_length
	for i in 24:
		anim.seek(length * float(i) / 24.0, true)
		var low := INF
		for b in skeleton.get_bone_count():
			low = minf(low, (to_model * skeleton.get_bone_global_pose(b).origin).y)
		lowest.append(low)
	lowest.sort()
	return lowest[lowest.size() / 4] - SOLE


func play(name: String, rate: float) -> void:
	if hold:
		return
	anim.speed_scale = rate
	if name == clip:
		return
	clip = name
	anim.play(name, 0.18)
	model.position.y = -float(ground[name]) * scale_factor


## Test hook: show one moment of a clip and stay there.
func pose(name: String, at: float) -> void:
	hold = true
	clip = name
	anim.play(name)
	anim.seek(at, true)
	anim.pause()
	model.position.y = -float(ground[name]) * scale_factor


## Plays a moving clip at the rate that matches a speed over the ground, so the
## feet do not slide (within limits: a walk can only be hurried so far).
func move(name: String, speed: float) -> void:
	var natural: float = pace.get(name, 0.0)
	play(name, clampf(speed / natural, 0.6, 1.8) if natural > 0.05 else 1.0)


## Starts the jump clip from its first frame. It does not loop; the player
## script goes back to idle, walk or run once he lands.
func jump() -> void:
	if hold:
		return
	clip = "jump"
	anim.speed_scale = 1.0
	anim.play("jump", 0.08)
	anim.seek(0.0)
	model.position.y = -float(ground["jump"]) * scale_factor
