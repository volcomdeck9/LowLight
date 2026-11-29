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

## The cigarette (smoking, player.gd): a filter, a paper stick and an ember, carried in the
## right hand. It is not parented to the skeleton (that sits under scaled, turned nodes); it is
## moved to the hand bone each frame while shown.
var cig: Node3D
var ember: MeshInstance3D
var hand := -1
var mats: Array = []   # every material on the body, for re-lighting (player.gd "mats" meta)
const CIG_GRIP := Vector3(0.0, 0.085, 0.025)   # from the hand bone, metres in the bone's frame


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
	_make_cig(world)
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


## True if the body has a clip of that name (clips come from tools/import_anims.gd).
func has(name: String) -> bool:
	return anim.has_animation(name)


func length(name: String) -> float:
	return anim.get_animation(name).length if anim.has_animation(name) else 0.0


func _make_cig(world) -> void:
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).ends_with("RightHand"):
			hand = b
	cig = Node3D.new()
	cig.visible = false
	add_child(cig)
	var paper: ShaderMaterial = world.mat(Tex.noise(RandomNumberGenerator.new(), Color(0.92, 0.9, 0.86), 0.02))
	var filter: ShaderMaterial = world.mat(Tex.noise(RandomNumberGenerator.new(), Color(0.78, 0.52, 0.28), 0.05))
	# Oversized on purpose (about twice a real one): at 320 x 240 a true-to-life stick is under a pixel.
	for part in [[paper, 0.07, 0.0], [filter, 0.028, -0.049]]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.018, 0.018, part[1])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = part[0]
		mi.position.z = part[2]
		cig.add_child(mi)
	# The ember: an all-self-lit texel (alpha 0), so it glows in the dark.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.42, 0.12, 0.0))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.02, 0.02, 0.014)
	ember = MeshInstance3D.new()
	ember.mesh = mesh
	ember.material_override = world.mat(ImageTexture.create_from_image(img))
	ember.position.z = 0.041
	cig.add_child(ember)
	for m in [paper, filter]:
		m.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))   # lit like the body, or it is a dark speck
		m.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
		m.set_meta("light_cap", world.SIGN_LIGHTS)
	mats = [material, paper, filter, ember.material_override]


func show_cig(on: bool) -> void:
	cig.visible = on and hand >= 0


## Where the lit end is, for the smoke (player.gd).
func ember_pos() -> Vector3:
	return ember.global_position


func _process(_delta: float) -> void:
	if cig == null or not cig.visible:
		return
	var bone := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
	var basis := bone.basis.orthonormalized()
	# Held between the fingers, pointing out across the palm.
	cig.global_transform = Transform3D(basis * Basis(Vector3.RIGHT, PI / 2.0), bone.origin + basis * CIG_GRIP)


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


## Plays a clip from its first frame, even if it is already playing (gestures, player.gd).
func once(name: String, from := 0.0, rate := 1.0) -> void:
	if hold or not has(name):
		return
	clip = name
	anim.speed_scale = rate   # below 0 plays it backwards from `from`
	anim.play(name, 0.15)
	anim.seek(from)
	model.position.y = -float(ground[name]) * scale_factor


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
