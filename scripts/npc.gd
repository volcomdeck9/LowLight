extends Node3D
## Street character: the imported model (models/character.fbx) playing its
## animation on the spot. Its colours are baked into vertex colours in
## models/character_painted.res by tools/paint_character.gd.

const MODEL := preload("res://models/character.fbx")
const PAINTED := preload("res://models/character_painted.res")
const HEIGHT := 1.7        # metres, feet to top of head
const LOD_BIAS := 0.12     # low value = coarser mesh, for the low-poly look
const ANIM_FPS := 12.0     # stepped playback for era-correct stiffness

var anim: AnimationPlayer
var clock := 0.0
var speed := 1.0


func setup(rng: RandomNumberGenerator, body: ShaderMaterial) -> void:
	var model: Node3D = MODEL.instantiate()

	# Fit the model to HEIGHT and stand it on the ground, whatever its own origin is.
	var feet := 0.0
	var top := 1.0
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var sk: Skeleton3D = skeletons[0]
		feet = INF
		top = -INF
		for b in sk.get_bone_count():
			var y := sk.get_bone_global_rest(b).origin.y
			feet = minf(feet, y)
			top = maxf(top, y)
	var s := HEIGHT / maxf(top - feet, 0.001)
	model.scale = Vector3.ONE * s
	model.position.y = -feet * s
	add_child(model)

	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		mi.mesh = PAINTED
		mi.material_override = body
		mi.lod_bias = LOD_BIAS

	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	anim = players[0]
	var names := anim.get_animation_list()
	if names.is_empty():
		anim = null
		return
	anim.get_animation(names[0]).loop_mode = Animation.LOOP_LINEAR
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play(names[0])
	anim.seek(rng.randf() * anim.current_animation_length, true)
	speed = rng.randf_range(0.9, 1.1)


func _process(delta: float) -> void:
	if anim == null:
		return
	clock += delta * speed
	var step := 1.0 / ANIM_FPS
	if clock >= step:
		anim.advance(clock)
		clock = 0.0
