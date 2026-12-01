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
# Walking crowd.gd's pavement graph (`follow`) instead of the street grid.
var graph: Node = null
var at := -1
var to := -1
var base := Vector3.ZERO
var lat := 0.0
var walk_rng := RandomNumberGenerator.new()
# A cigarette for smokers (`light_up`), moved to the right hand each frame.
var cig: Node3D = null
var hand := -1
const CIG_GRIP := Vector3(0.0, 0.085, 0.025)   # as hero.gd, in the hand bone's frame
const SEAT_OVER := 0.1   # hips this far over a seat
const STEP_ASIDE := 1.0  # metres a second a walker moves across to pass something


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


## Someone who stays put, playing one of the person's poses (people.gd POSES) on the spot. `seat` >= 0 is the
## height of a seat over the feet: the body is moved (a few centimetres at most) to put the hips on it.
func setup_pose(w, rng: RandomNumberGenerator, person: Dictionary, clip: String, height: float, seat := -1.0) -> void:
	_setup(w, rng, person["model"], person["walks"], person["stand"], STANDING, height, person["poses"].get(clip), seat, clip)


func _setup(w, rng: RandomNumberGenerator, model: Node3D, walks: Array, stand: Animation, walk_index: int, height: float,
		pose: Animation = null, seat := -1.0, pose_name := "") -> void:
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
	if pose != null:
		# One library per body scene, shared by everyone wearing it (the clips are per body too, so one name each).
		clip = "pose_" + pose_name
		var library := anim.get_animation_library("")
		if not library.has_animation(clip):
			library.add_animation(clip, pose)
	elif walk_index == STANDING:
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

	if seat >= 0.0 and skeleton != null:
		var hips := skeleton.find_bone("mixamorig_Hips")
		var y := (model.transform * skeleton.transform * skeleton.get_bone_global_pose(maxi(hips, 0)).origin).y
		model.position.y += clampf(seat + SEAT_OVER - y, -0.06, 0.06)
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


## Walk crowd.gd's pavement graph from node `start` (called after setup_person with a walk).
func follow(crowd: Node, start: int, rng: RandomNumberGenerator) -> void:
	graph = crowd
	walk_rng.seed = rng.randi()
	at = start
	to = graph.next_node(at, -1, walk_rng)
	base = graph.nodes[at]
	base += (graph.nodes[to] - base) * walk_rng.randf()   # somewhere along the first stretch
	position = base


## Gives a smoker a cigarette in the right hand (materials from crowd.gd, shared).
func light_up(mats: Dictionary) -> void:
	if skeleton == null:
		return
	hand = skeleton.find_bone("mixamorig_RightHand")
	if hand < 0:
		return
	cig = Node3D.new()
	add_child(cig)
	for part in [["paper", 0.07, 0.0], ["filter", 0.028, -0.049], ["ember", 0.014, 0.041]]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.018, 0.018, part[1]) if part[0] != "ember" else Vector3(0.02, 0.02, part[1])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats[part[0]]
		mi.position.z = part[2]
		cig.add_child(mi)


func _walk_graph(delta: float) -> void:
	var step := speed * delta
	var tgt: Vector3 = graph.nodes[to]
	var flat := Vector3(tgt.x - base.x, 0.0, tgt.z - base.z)
	if flat.length() <= step:
		base = tgt
		var from := at
		at = to
		to = graph.next_node(at, from, walk_rng)
		return
	var dir := flat.normalized()
	base += dir * step
	var left := Vector3(dir.z, 0.0, -dir.x)
	var lim_left := 0.6
	var lim_right := 0.6
	if graph.on_pavement(at, to):
		# Toward the wall 0.4 m at most, toward the kerb 0.55 (the line is 0.6 m off the wall).
		var c := Vector3(world.block_centre(world.cell_at(base).x), 0.0, world.block_centre(world.cell_at(base).y))
		var wall_left := left.dot(c - base) > 0.0
		lim_left = 0.4 if wall_left else 0.55
		lim_right = 0.55 if wall_left else 0.4
	var want: float = graph.steer(base, dir, lat, lim_left, lim_right)
	lat = move_toward(lat, want, STEP_ASIDE * delta)
	position = base + left * lat
	position.y = graph.ground_y(position)
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, TURN_SPEED * delta))


func _process(delta: float) -> void:
	if cig != null:
		var bone := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
		var b := bone.basis.orthonormalized()
		cig.global_transform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2.0), bone.origin + b * CIG_GRIP)
	if graph != null:
		_walk_graph(delta)
		return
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
