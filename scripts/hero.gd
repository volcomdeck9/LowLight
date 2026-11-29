extends Node3D
## The player's stand-in body, seen in the third-person view (idle, walk, run,
## jump). Built from models/hero.scn (tools/bake_hero.gd): a full-detail model with colours baked
## into its vertices, drawn like the street characters: no vertex wobble,
## smooth animation and a strong base light.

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
