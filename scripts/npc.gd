extends Node3D
## Street character: the imported model (models/character.fbx) playing its
## animation on the spot. Its colours are baked into vertex colours in
## models/character_painted.res by tools/paint_character.gd.

const MODEL := preload("res://models/character.fbx")
const PAINTED := preload("res://models/character_painted.res")
const HEIGHT := 1.7        # metres, feet to top of head
const LOD_BIAS := 8.0      # high value = always use the full-detail mesh

const SOLE := 0.01        # model units between the lowest foot bone and the sole

static var ground_y := NAN

var anim: AnimationPlayer


func setup(rng: RandomNumberGenerator, body: ShaderMaterial) -> void:
	var model: Node3D = MODEL.instantiate()

	# Scale the model to HEIGHT using its rest pose.
	var feet := 0.0
	var top := 1.0
	var sk: Skeleton3D = null
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		sk = skeletons[0]
		feet = INF
		top = -INF
		for b in sk.get_bone_count():
			var y := sk.get_bone_global_rest(b).origin.y
			feet = minf(feet, y)
			top = maxf(top, y)
	var s := HEIGHT / maxf(top - feet, 0.001)
	model.scale = Vector3.ONE * s
	add_child(model)

	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		mi.mesh = PAINTED
		mi.material_override = body
		mi.lod_bias = LOD_BIAS

	var players := model.find_children("*", "AnimationPlayer", true, false)
	var names := PackedStringArray()
	if not players.is_empty():
		anim = players[0]
		names = anim.get_animation_list()
	if names.is_empty():
		anim = null
		model.position.y = -feet * s
		return
	anim.get_animation(names[0]).loop_mode = Animation.LOOP_LINEAR
	anim.play(names[0])

	# Stand her on the ground. The animation puts the feet at a different height
	# from the rest pose (this model rests with its origin at the waist), so the
	# ground level is measured from the animation itself, once, and shared.
	if is_nan(ground_y):
		ground_y = feet
		if sk != null:
			var lowest: Array[float] = []
			var length := anim.current_animation_length
			for i in 40:
				anim.seek(length * float(i) / 40.0, true)
				var low := INF
				for b in sk.get_bone_count():
					low = minf(low, sk.get_bone_global_pose(b).origin.y)
				lowest.append(low)
			lowest.sort()
			ground_y = lowest[lowest.size() / 4] - SOLE  # lower quartile: ignore lifted feet
	model.position.y = -ground_y * s

	anim.seek(rng.randf() * anim.current_animation_length, true)
	anim.speed_scale = rng.randf_range(0.9, 1.1)
