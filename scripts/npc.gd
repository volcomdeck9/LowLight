extends Node3D
## Street character built from models/character.fbx (Mixamo rig) with the
## painted mesh from tools/paint_character.gd. Each one either walks the street
## grid with one of the walk loops in models/anims/, or dances on the spot.

const MODEL := preload("res://models/character.fbx")
const PAINTED := preload("res://models/character_painted.res")
const WALKS := [
	preload("res://models/anims/walk_standard.res"),
	preload("res://models/anims/walk_brisk.res"),
	preload("res://models/anims/walk_relaxed.res"),
	preload("res://models/anims/walk_catwalk.res"),
]
const STAND := preload("res://models/anims/stand.res")
const STANDING := -2   # walk_index for standing still
const LOD_BIAS := 8.0      # high value = always use the full-detail mesh
const SOLE := 0.01         # model units between the lowest foot bone and the sole
const TURN_SPEED := 6.0

## Ground level (model units) per animation (name and instance), measured once and shared.
static var ground := {}

var world
var anim: AnimationPlayer
var skeleton: Skeleton3D
var walking := false
var speed := 0.0
var side := 0.0
var k := 0
var l := 0
var prev_k := -1
var prev_l := -1
var target := Vector3.ZERO


## walk_index picks an entry of WALKS; -1 means dance on the spot, STANDING means stand still.
func setup(w, rng: RandomNumberGenerator, body: ShaderMaterial, walk_index: int, height: float) -> void:
	var model: Node3D = MODEL.instantiate()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		mi.mesh = PAINTED
		mi.material_override = body
		mi.lod_bias = LOD_BIAS
	_setup(w, rng, model, WALKS, STAND, walk_index, height)


## A street person from people.gd (`person` is what its `person()` returns): their own body, head and
## outfit, and the walk clips fitted to that body. No dancing (the clip is the old character's).
func setup_person(w, rng: RandomNumberGenerator, person: Dictionary, walk_index: int, height: float) -> void:
	_setup(w, rng, person["model"], person["walks"], person["stand"], walk_index, height)


func _setup(w, rng: RandomNumberGenerator, model: Node3D, walks: Array, stand: Animation, walk_index: int, height: float) -> void:
	world = w

	# Scale the model to the requested height using its rest pose.
	var feet := 0.0
	var top := 1.0
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		skeleton = skeletons[0]
		feet = INF
		top = -INF
		for b in skeleton.get_bone_count():
			var y := skeleton.get_bone_global_rest(b).origin.y
			feet = minf(feet, y)
			top = maxf(top, y)
	var s := height / maxf(top - feet, 0.001)
	model.scale = Vector3.ONE * s
	add_child(model)

	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		model.position.y = -feet * s
		return
	anim = players[0]
	var clip := ""
	if walk_index == STANDING:
		clip = "stand"
		var library := anim.get_animation_library("")
		if not library.has_animation(clip):
			library.add_animation(clip, stand)
	elif walk_index >= 0:
		clip = "walk_%d" % walk_index
		var library := anim.get_animation_library("")
		if not library.has_animation(clip):
			library.add_animation(clip, walks[walk_index])
	else:
		for n in anim.get_animation_list():
			if not n.begins_with("walk_"):
				clip = n
				break
		if clip == "":
			model.position.y = -feet * s
			return
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play(clip)

	# Stand on the ground. Animations place the feet at a different height from
	# the rest pose (this model rests with its origin at the waist), so the
	# ground level is measured from the animation itself.
	var key := "%s:%d" % [clip, anim.get_animation(clip).get_instance_id()]   # clips differ per body
	if not ground.has(key):
		ground[key] = _measure_ground(feet)
	model.position.y = -float(ground[key]) * s

	anim.seek(rng.randf() * anim.current_animation_length, true)
	anim.speed_scale = rng.randf_range(0.9, 1.1)

	if walk_index >= 0:
		walking = true
		speed = float(walks[walk_index].get_meta("speed", 1.2)) * s * anim.speed_scale
		# Walk close to the kerb, outside the parked vehicles.
		side = rng.randf_range(3.2, 3.75) * (1.0 if rng.randf() < 0.5 else -1.0)
		k = rng.randi_range(0, world.GRID)
		l = rng.randi_range(0, world.GRID)
		position = _node_pos(k, l)
		_pick_next()
		var to := target - position
		rotation.y = atan2(to.x, to.z)


func _measure_ground(fallback: float) -> float:
	if skeleton == null:
		return fallback
	var lowest: Array[float] = []
	var length := anim.current_animation_length
	for i in 40:
		anim.seek(length * float(i) / 40.0, true)
		var low := INF
		for b in skeleton.get_bone_count():
			low = minf(low, skeleton.get_bone_global_pose(b).origin.y)
		lowest.append(low)
	lowest.sort()
	return lowest[lowest.size() / 4] - SOLE  # lower quartile: ignore lifted feet


func _node_pos(a: int, b: int) -> Vector3:
	return world.intersection(a, b) + Vector3(side, 0.0, side)


func _pick_next() -> void:
	var options: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = Vector2i(k, l) + d
		if n.x < 0 or n.y < 0 or n.x > world.GRID or n.y > world.GRID:
			continue
		if n.x == prev_k and n.y == prev_l:
			continue
		options.append(n)
	if options.is_empty():
		options.append(Vector2i(prev_k, prev_l))
	var pick: Vector2i = options[randi() % options.size()]
	prev_k = k
	prev_l = l
	k = pick.x
	l = pick.y
	target = _node_pos(k, l)


func _process(delta: float) -> void:
	if not walking:
		return
	var to := target - position
	to.y = 0.0
	if to.length() < 0.3:
		_pick_next()
		return
	var dir := to.normalized()
	position += dir * speed * delta
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, TURN_SPEED * delta))
