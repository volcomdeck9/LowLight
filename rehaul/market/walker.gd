extends CharacterBody3D
## The player in the rehaul test scene: his own body (scripts/hero.gd) in third person, with a walk and a camera written
## for feel. C / pad Y swaps to first person. What makes it feel the way it does is in the constants below.

const Hero := preload("res://scripts/hero.gd")
const WALK := 1.75          # m/s, the walk clip's own pace: feet do not slide
const HURRY := 3.7
const START := 7.5          # m/s2: he takes about a quarter of a second to get going
const STOP := 10.0
const TURN := 11.0          # how quickly the body comes round to where he is going (a rate, eased)
const RUN_AT := 2.7         # above this he runs, and he walks again below RUN_OFF: no flicker between the two
const RUN_OFF := 2.3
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
	hero.grounded = true
	hero.play("idle", 1.0)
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


## Puts him somewhere at once, facing `to` (radians), with the camera behind him.
func place(at: Vector3, to: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = to
	heading = to
	reset_physics_interpolation()
	_pivot = at + Vector3.UP * EYE
	_arm = ARM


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
	if goal.length() > 0.05:
		var want := atan2(goal.x, goal.z)
		var off := angle_difference(heading, want)
		var before := heading
		heading = lerp_angle(heading, want, 1.0 - exp(-TURN * delta))
		if first:
			heading = yaw
		else:
			goal *= clampf(0.35 + 0.65 * cos(off), 0.2, 1.0)   # he turns into it before he strides out
		_lean = lerpf(_lean, clampf(angle_difference(before, heading) / delta * flat.length() * 0.011, -0.10, 0.10), 1.0 - exp(-8.0 * delta))
	else:
		_lean = lerpf(_lean, 0.0, 1.0 - exp(-8.0 * delta))
		if first:
			heading = yaw
	flat = flat.move_toward(goal, (START if goal.length() > flat.length() * 0.9 else STOP) * delta)
	velocity = Vector3(flat.x, -0.5 if is_on_floor() else velocity.y - 18.0 * delta, flat.z)
	move_and_slide()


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
	if pace < 0.18:
		_still += delta
		hero.play("idle", 1.0)
	else:
		_still = 0.0
		hero.move("run" if running else "walk", pace)
	body.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, heading, _lean)), at)
	body.visible = not first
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
