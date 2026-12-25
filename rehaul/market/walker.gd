extends CharacterBody3D
## The player in the rehaul test scene: his own body (scripts/hero.gd) in third person, with a walk and a camera written
## for feel. C / pad Y swaps to first person. What makes it feel the way it does is in the constants below.

const Hero := preload("res://scripts/hero.gd")
const Motion := preload("res://rehaul/market/motion.gd")
const WALK := 1.75          # m/s, the walk clip's own pace: feet do not slide
const HURRY := 3.7
const START := 6.5          # m/s2: he takes about a quarter of a second to get going
const STOP := 8.5
const RUN_AT := 2.7         # above this he runs, and he walks again below RUN_OFF: no flicker between the two
const RUN_OFF := 2.3
const SPIN := 13.0          # how hard he turns towards where he is going: a spring, so a turn starts and ends softly
const SPIN_MOST := 8.5      # rad/s
## The gaits, by speed over the ground: walk, jog, sprint. Between two of them he does a mix of both, in step.
const GAITS := [["walk", 1.75], ["run", 2.7], ["sprint", 5.2]]
const ARM := 2.55           # m the camera hangs back
const SHOULDER := 0.38      # m to his right
const EYE := 1.50           # m up: what the camera turns about
const FOLLOW := 15.0        # how tightly the camera keeps up with him
const MOUSE := 0.0021
const STICK := 2.7          # rad/s at full stick
const DRIFT_WAIT := 1.4     # s without looking about before the camera swings in behind him (pad only)

signal stepped(hard: bool)

var cam: Camera3D
var hero: Node3D
var body: Node3D            # carries the hero, placed every drawn frame between two physics ticks
var yaw := PI
var pitch := -0.10
var heading := PI           # where the body faces (the model looks along +Z at 0)
var first := false
var frozen := false         # pictures: no input
var running := false
var tree: AnimationTree
var legs: Motion.Legs
var torso: Motion.Torso
var _stride := []           # metres each gait covers in one loop (two steps)
var _spin := 0.0            # rad/s, how fast he is turning
var _push := 0.0            # m/s2 forward, smoothed: he leans into it
var _was := 0.0
var _off := 0.0             # how far he still has to turn
var _glance := 0.0
var _glance_for := 3.0
var _pivot := Vector3.ZERO
var _arm := ARM
var _fov := 60.0
var _lean := 0.0
var _idle_look := 0.0
var _pad := false
var _feet: Array = []       # [bone, lowest height seen, was up]
var _bob := 0.0
var _still := 0.0


func setup(stand, dress: Callable) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.75
	c.shape = cap
	c.position.y = 0.9
	add_child(c)
	floor_snap_length = 0.2
	collision_mask = 3      # 2 is people
	body = Node3D.new()
	body.top_level = true
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	hero = Hero.new()
	body.add_child(hero)
	hero.setup(stand)
	hero.apply_look(Game.hero_look)
	dress.call(hero.model)
	_rig()
	for side in ["LeftFoot", "RightFoot"]:
		_feet.append([hero._bone_ending(side), 1.0, false])
	cam = Camera3D.new()
	cam.top_level = true
	cam.near = 0.05
	cam.far = 160.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	# A soft light that falls on him alone, from beside the camera, so dark clothes keep their shape against the lane.
	for mi: MeshInstance3D in hero.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= 4
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.86, 0.90, 1.0)
	glow.light_energy = 0.9
	glow.omni_range = 5.0
	glow.light_specular = 0.6
	glow.light_cull_mask = 4
	glow.light_volumetric_fog_energy = 0.0
	glow.position = Vector3(-1.3, 0.9, -0.2)
	cam.add_child(glow)
	place(global_position, yaw)


## The gaits as loops in step with each other, mixed by an AnimationTree in place of hero.gd's one clip at a time, and the
## feet, back and head on top (motion.gd). hero.gd's own foot and arm passes are switched off here.
func _rig() -> void:
	var sk: Skeleton3D = hero.skeleton
	for c in sk.get_children():
		if c is SkeletonModifier3D:
			(c as SkeletonModifier3D).active = false
	hero.model.position.y = 0.0
	var anim: AnimationPlayer = hero.anim
	anim.speed_scale = 1.0
	var lib := AnimationLibrary.new()
	var up: Vector3 = (body.global_transform.affine_inverse() * sk.global_transform).basis.inverse() * Vector3.UP
	var stand := Motion.read(anim, "idle", sk, body)
	var sole: float = stand["low"]
	# The toe joint stands this far off the floor in the idle; every other clip is set to the same.
	var lift: float = Hero.SOLE + 0.02 - sole
	lib.add_animation("idle", Motion.cycle(anim.get_animation("idle"), 0.0, sk, up * lift, true))
	for g: Array in GAITS:
		var r := Motion.read(anim, g[0], sk, body)
		var src := anim.get_animation(g[0])
		lib.add_animation(g[0], Motion.cycle(src, r["start"], sk, up * (Hero.SOLE + 0.02 - float(r["low"]))))
		_stride.append(float(hero.pace[g[0]]) * src.length)
	anim.add_animation_library("step", lib)
	anim.stop()
	var mix := AnimationNodeBlendSpace1D.new()
	mix.min_space = 0.0
	mix.max_space = 2.0
	mix.sync = true
	for i in GAITS.size():
		var n := AnimationNodeAnimation.new()
		n.animation = "step/" + GAITS[i][0]
		mix.add_blend_point(n, float(i))
	var idle := AnimationNodeAnimation.new()
	idle.animation = "step/idle"
	var graph := AnimationNodeBlendTree.new()
	graph.add_node("idle", idle)
	graph.add_node("gait", mix)
	graph.add_node("rate", AnimationNodeTimeScale.new())
	graph.add_node("seek", AnimationNodeTimeSeek.new())
	graph.add_node("go", AnimationNodeBlend2.new())
	graph.connect_node("seek", 0, "gait")
	graph.connect_node("rate", 0, "seek")
	graph.connect_node("go", 0, "idle")
	graph.connect_node("go", 1, "rate")
	graph.connect_node("output", 0, "go")
	tree = AnimationTree.new()
	tree.tree_root = graph
	anim.get_parent().add_child(tree)
	tree.anim_player = tree.get_path_to(anim)
	tree.active = true
	tree.advance(0.0)
	torso = Motion.Torso.new()
	sk.add_child(torso)
	torso.setup(sk, body)
	torso.breath = 0.012
	legs = Motion.Legs.new()
	sk.add_child(legs)
	legs.setup(sk, body)
	legs.stepped = func() -> void: stepped.emit(false)


## Puts him somewhere at once, facing `to` (radians), with the camera behind him.
func place(at: Vector3, to: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = to
	heading = to
	reset_physics_interpolation()
	_pivot = at + Vector3.UP * EYE
	_arm = ARM
	_spin = 0.0
	if legs != null:
		legs.reset()


func look_by(by: Vector2, pad: bool) -> void:
	yaw -= by.x
	pitch = clampf(pitch - by.y, -1.2, 0.75)
	_pad = pad
	if by.length() > 0.0005:
		_idle_look = 0.0


func _physics_process(delta: float) -> void:
	var stick := Vector2.ZERO if frozen else Input.get_vector("move_left", "move_right", "walk_forward", "walk_back")
	var hurry := not frozen and Input.is_action_pressed("sprint") and stick.length() > 0.5
	# yaw 0 looks along +Z, so that is forward.
	var goal := Basis(Vector3.UP, yaw) * Vector3(-stick.x, 0.0, -stick.y) * (HURRY if hurry else WALK)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	_off = 0.0
	if first:
		heading = yaw
		_spin = 0.0
	elif goal.length() > 0.05:
		_off = angle_difference(heading, atan2(goal.x, goal.z))
	# The turn is a spring with a top speed: it winds up, comes round and settles, and running swings wider.
	var most := SPIN_MOST * (0.72 if flat.length() > RUN_AT else 1.0)
	_spin += (_off * SPIN * SPIN * 0.62 - _spin * SPIN * 1.45) * delta
	_spin = clampf(_spin, -most, most)
	if not first:
		heading = wrapf(heading + _spin * delta, -PI, PI)
		if goal.length() > 0.05 and absf(_off) > 0.5:
			# Well off his line he goes where he is facing, slower the more he has to come round.
			var pull := clampf((absf(_off) - 0.5) / 1.2, 0.0, 1.0)
			var ahead := Vector3(sin(heading), 0.0, cos(heading)) * goal.length()
			goal = goal.lerp(ahead, pull) * clampf(1.15 - absf(_off) * 0.42, 0.12, 1.0)
	_lean = lerpf(_lean, clampf(_spin * flat.length() * 0.013, -0.13, 0.13), 1.0 - exp(-7.0 * delta))
	flat = flat.move_toward(goal, (START if goal.length() > flat.length() * 0.9 else STOP) * delta)
	velocity = Vector3(flat.x, -0.5 if is_on_floor() else velocity.y - 18.0 * delta, flat.z)
	move_and_slide()
	var along := Vector2(velocity.x, velocity.z).length()
	_push = lerpf(_push, (along - _was) / delta, 1.0 - exp(-9.0 * delta))
	_was = along


func _process(delta: float) -> void:
	var at := get_global_transform_interpolated().origin if is_physics_interpolated_and_enabled() else global_position
	var pace := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if not frozen:
		var s := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if s != Vector2.ZERO:
			look_by(s * s.length() * Vector2(STICK, STICK * 0.7) * delta, true)
	_idle_look += delta
	if _pad and _idle_look > DRIFT_WAIT and pace > 0.8 and not first:
		var side := angle_difference(yaw, heading)
		if absf(side) < 2.2:   # walking towards the camera leaves it be
			yaw += side * (1.0 - exp(-0.9 * delta))
	_animate(at, pace, delta)
	_camera(at, pace, delta)


func _animate(at: Vector3, pace: float, delta: float) -> void:
	running = pace > (RUN_OFF if running else RUN_AT)
	# Which gaits, and how many strides a second: the mix's own stride covers the ground at this speed.
	var g := 0.0
	for i in GAITS.size() - 1:
		g = maxf(g, i + clampf(inverse_lerp(GAITS[i][1], GAITS[i + 1][1], pace), 0.0, 1.0) if pace > GAITS[i][1] else 0.0)
	var i0 := mini(int(g), GAITS.size() - 2)
	var stride: float = lerpf(_stride[i0], _stride[i0 + 1], g - i0)
	var go := smoothstep(0.05, 1.15, pace)
	tree.set("parameters/gait/blend_position", g)
	tree.set("parameters/go/blend_amount", go)
	tree.set("parameters/rate/scale", clampf(pace / (stride * maxf(go, 0.45)), 0.35, 2.0) if pace > 0.05 else 0.0)
	if pace < 0.05:
		_still += delta
	else:
		if _still > 0.12:   # he sets off with his feet together and the right one just leaving the floor
			tree.set("parameters/seek/seek_request", 0.17)
		_still = 0.0
	legs.moving = pace
	hero.clip = "idle" if pace < 0.18 else ("run" if running else "walk")      # for anyone who asks what he is doing
	body.global_transform = Transform3D(Basis.from_euler(Vector3(clampf(_push * 0.011, -0.07, 0.07), heading, -_lean)), at)
	body.visible = not first
	# The head goes first into a turn and the shoulders after it. Standing, he looks where the camera looks, or about him.
	torso.turn = clampf(_off * 0.30, -0.45, 0.45)
	torso.bow = clampf(_push * 0.012, -0.09, 0.12) + (0.07 if running else 0.0)
	var view := angle_difference(heading, yaw)
	if absf(_off) > 0.3:
		torso.look = clampf(_off * 0.6, -0.9, 0.9)
		torso.nod = 0.0
	elif pace < 0.2:
		_glance_for -= delta
		if _glance_for < 0.0:
			_glance_for = randf_range(1.6, 4.5)
			_glance = randf_range(-0.35, 0.35) if randf() < 0.6 else 0.0
		torso.look = clampf((view if absf(view) < 1.9 else 0.0) * 0.6, -0.95, 0.95) + _glance
		torso.nod = clampf(-pitch * 0.35 - 0.03, -0.25, 0.25)
	else:
		torso.look = clampf((view if absf(view) < 1.6 else 0.0) * 0.45, -0.6, 0.6)
		torso.nod = 0.0
	for f: Array in _feet:   # a step is a foot coming down to the lowest it goes
		var y: float = (hero.skeleton.global_transform * hero.skeleton.get_bone_global_pose(f[0])).origin.y - at.y
		f[1] = minf(f[1] + 0.02 * delta, y)
		if y > float(f[1]) + 0.055:
			f[2] = true
		elif f[2] and y < float(f[1]) + 0.025:
			f[2] = false
			if pace > 0.5:
				stepped.emit(running)


func _camera(at: Vector3, pace: float, delta: float) -> void:
	var turn := Basis.from_euler(Vector3(-pitch, yaw, 0.0))   # +Z of this is where he looks
	if first:
		_bob += pace * delta * 2.1
		var up := sin(_bob * 2.0) * 0.010 * minf(pace / WALK, 1.3)
		cam.fov = lerpf(cam.fov, 68.0, 1.0 - exp(-8.0 * delta))
		cam.global_transform = Transform3D(turn * Basis(Vector3.UP, PI), at + Vector3.UP * (1.62 + up))
		_pivot = at + Vector3.UP * EYE
		return
	_pivot = _pivot.lerp(at + Vector3.UP * EYE, 1.0 - exp(-FOLLOW * delta))
	# First out to the shoulder, then back along the view, each only as far as there is room.
	var side := turn.x * -SHOULDER
	var from := _pivot + side * maxf(0.0, _room(_pivot, side, 0.19) - 0.08)
	var back := turn.z * -ARM
	var room := _room(from, back, 0.15) * ARM
	# In at once so it never looks through a wall; out again slowly so passing a post does not pump it.
	_arm = room if room < _arm else lerpf(_arm, room, 1.0 - exp(-3.5 * delta))
	var seen := from + turn.z * -_arm
	cam.global_transform = Transform3D(turn * Basis(Vector3.UP, PI), seen)
	_fov = lerpf(_fov, 64.0 if running else 59.0, 1.0 - exp(-3.0 * delta))
	cam.fov = _fov
	if _arm < 0.55:
		body.visible = false


## How much of `by` a small ball can travel from `from`, 0 to 1.
func _room(from: Vector3, by: Vector3, ball_size: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = ball_size
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = by
	q.collision_mask = 1      # people are on layer 2: the camera passes them
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.cast_motion(q)[0]
