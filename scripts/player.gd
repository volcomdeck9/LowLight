extends CharacterBody3D
## Player controller. Mouse look is fed in from main.gd. The view is third
## person by default, showing the stand-in body (hero.gd); C switches to first person.
## With a gun out (foot.gd, `foot.drawn`) he strafes facing where the camera looks, walking
## reads the stick-only actions (the triggers shoot and aim), and aiming pulls the camera in
## and narrows it. With the gun put away nothing here behaves differently.

const SPEED := 2.2          # a brisk walk; matches the walk clip without hurrying it much
const SPRINT := 6.2         # 1 Dec 2026, was 4.4 (the user: "so slow"); played with the sprint clip (the user's Mixamo Sprint, about 1.03x)
const ARMED_RUN := 4.4      # running with a gun out: the gun run clips are jogs, faster would slide the feet
const GRAVITY := 18.0
## On-foot momentum (1 Dec 2026; the user asked for smoother movement): speed eases toward what the stick asks for
## instead of jumping to it. Speeding up at ACCEL, slowing or turning back at DECEL (m/s per second); in the air only
## AIR_ACCEL, so a running jump keeps its speed. Clips follow the speed actually moving (_gait: walk, jog, sprint).
const ACCEL := 18.0          # still to full sprint in about a third of a second, to a walk in an eighth
const DECEL := 30.0          # sprint to a stop in about 0.2 s (0.65 m)
const AIR_ACCEL := 4.0
## Gaits (17 Dec 2026): walk, jog ("run") and sprint, each played only at speeds its feet can match (hero.gd `move`
## hurries or slows a clip 0.6 to 1.8 times): the walk covers up to about 2.9 m/s and the sprint from about 3.6, so
## going straight from one to the other (at 2.9, as before) slid the feet in between. The jog (2.37 m/s natural)
## now takes the speeds between, as he speeds up or slows down and on a half-pushed stick. GAIT_BAND either side of
## each line, so a stick held near one does not flick between clips.
const WALK_TOP := 2.6           # m/s: faster than this he jogs
const JOG_TOP := 4.0            # and faster than this he sprints
const GAIT_BAND := 0.2
const BOOM_OUT := 5.0        # third-person camera: share per second it eases back out after a wall pushed it in
const JUMP := 5.5
const EYE_HEIGHT := 1.55
const REACH := 2.6
const Hero := preload("res://scripts/hero.gd")
const BOOM := 3.0          # third-person camera distance
const AIM_BOOM := 1.7      # and while aiming a gun
const SHOULDER := 0.45     # how far right of him the camera sits
const AIM_SHOULDER := 0.75 # further out while aiming, so the gun shows past his shoulder
const AIM_WALK := 0.6      # share of SPEED while aiming
const FOV := 70.0
const FREE_BACK := 9.0     # how fast the camera swings back behind him when free look is let go
const FREE_NECK := 2.0     # first person: how far round (rad) the head turns in free look

var cam: Camera3D
## Smooth motion (17 Dec 2026): physics runs at 60 ticks a second and the screen at whatever the display does, so the
## body is drawn between its last two ticks (physics interpolation, project.godot) and the camera follows that drawn
## place every frame (_process). The camera is its own node in the world (top_level): where it sits relative to him is
## `cam_pos` / `cam_rot` (his frame: the boom, first-person bob, pitch and free look), set as before. A mouse or stick
## turn lands in `turn` at once (the view turns that frame) and goes into his heading at the next tick, so his body
## turns smoothly too instead of in steps between ticks.
var cam_pos := Vector3(0.0, EYE_HEIGHT, 0.0)
var cam_rot := Vector3.ZERO
var turn := 0.0              # heading turned by look() and not yet given to the body (applied in _physics_process)
var _tick_at := Vector3.INF  # where the last tick left him: a move bigger than TELEPORT since then is a teleport
const TELEPORT := 1.0        # m (a fall at 50 m/s moves 0.83 m a tick)
var pitch := 0.0
var free_yaw := 0.0         # free look (hold the "free_look" control): the camera's turn away from his heading
var bob := 0.0
var boom_reach := 1.0       # the third-person camera's share of its arm behind him, eased (_place_camera)
var side_share := 1.0       # and of its reach out to his shoulder
var cam_close := false      # the camera is so close behind him that his head is hidden
const CLOSE_IN := 0.85      # m from his head: hide it nearer than this
const CLOSE_OUT := 1.05     # and show it again past this
const CAM_RADIUS := 0.2     # m: the third-person lens keeps this far from walls
var _cam_ball: PhysicsShapeQueryParameters3D
var focus: Object = null
var vehicle = null  # the car being driven, if any
var body_shape: CollisionShape3D
var hero: Node3D
var third := true
var jump_pressed := false   # set by main.gd when the jump control goes down in the game (not in a menu)
var foot                    # the guns carried on foot (world.foot), set in add_body
var world = null
var fishing := false        # fishing.gd has the rod out: no walking, the body faces the water
var fish_pose := ""         # the clip fishing wants held (played only if the body has it)
var look_locked := false    # fishing: the cast is out, so mouse and stick no longer turn him

## Gestures: clips the body plays for what the player does. Each is played only if the body
## has it (tools/import_anims.gd adds them); without it the action simply happens. Names:
##   sit_idle (seated), typing (computer up), phone (phone up), lie_down (before sleeping),
##   fridge, eat, interact (terminals, drops, machines): from an object's "gesture" meta,
##   rail_lean (standing still at something waist-high), idle_look / idle_stretch / idle_chill
##   (now and then when standing still), hard_landing (after a long drop), smoke (smoking, standing still),
##   turn_left / turn_right (setting off from standing in a direction well behind the body's shoulder).
const TURN_FROM := deg_to_rad(100.0)   # setting off this far round from facing steps round first
const TURN_TIME := 0.45
const FIDGETS := ["idle_look", "idle_stretch", "idle_chill"]
const HARD_FALL := 11.0      # m/s down at landing (about a 3.4 m drop) that buckles the knees
const LETHAL_FALL := 22.0    # m/s down at landing (about a 25 m drop): the body is done; harder falls in between hurt
const SMOKE_TIME := 45.0     # seconds one cigarette lasts
var act := ""                # the gesture playing now
var act_left := 0.0
var act_lock := false        # true: no moving until it ends; false: moving cuts it short
var act_then := Callable()   # run when the gesture ends (sleeping after lying down)
var act_back := Vector3.INF  # where to stand again after a gesture that put the body somewhere (a bed)
var pose := ""               # held while a screen is up (phone, typing)
var still := 0.0             # seconds standing still
var next_fidget := 12.0
var fall := 0.0              # the speed of the last fall, read on landing
var smoking := 0.0           # seconds of cigarette left
var puff_clock := 0.0
var turn_to := NAN           # heading the body turns to during a turn-in-place
var gun_state := ""          # the body clip state last started for the gun (foot.body)
var gesture_rng := RandomNumberGenerator.new()   # its own, so nothing else's numbers move


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.85
	add_child(cs)
	body_shape = cs

	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # main.gd turns it off for the rest of the world
	process_priority = -10   # the camera is placed before anything that draws from it (foot.gd's gun in first person)
	cam = Camera3D.new()
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed every frame in _process
	cam.fov = FOV
	cam.near = 0.05
	cam.far = 7000.0
	add_child(cam)
	cam.current = true


## Called by main.gd once the world exists (the body needs a world material).
func add_body(world) -> void:
	hero = Hero.new()
	hero.rotation.y = PI   # the model faces +Z; the player looks along -Z
	add_child(hero)
	self.world = world
	hero.setup(world)
	foot = world.foot
	# island.gd re-lights these as the player moves: the body and the guns he carries.
	set_meta("mats", hero.mats + (foot.materials if foot != null else []))


func toggle_view() -> void:
	third = not third


func look(rel: Vector2) -> void:
	if look_locked:
		return
	rel *= cam.fov / FOV   # a zoomed view turns slower in proportion, so a far target stays easy to hold (mouse and stick)
	if foot != null:
		rel *= foot.look_scale()   # pad aim friction over a target (foot.gd)
	if free_looking():
		# The camera swings round on its own; his heading (and the way he walks) stays put.
		free_yaw -= rel.x * 0.0025
		free_yaw = wrapf(free_yaw, -PI, PI) if third else clampf(free_yaw, -FREE_NECK, FREE_NECK)
	elif Game.paused:
		rotate_y(-rel.x * 0.0025)   # no ticks while paused (placing furniture): turn him now
	else:
		turn -= rel.x * 0.0025
	pitch = clampf(pitch - rel.y * 0.0025, -1.4, 1.4)
	cam_rot = Vector3(pitch, free_yaw, 0.0)
	_frame_camera()


## Free look: held, mouse and right stick move the camera only. Not with a gun out (he and the
## gun face where the camera looks) and not in a vehicle.
func free_looking() -> bool:
	if vehicle != null or not Input.is_action_pressed("free_look"):
		return false
	return not (foot != null and foot.drawn)


## Let go of free look: the camera eases back behind him (a heading kept, so he walks on the same way).
func _free_tick(delta: float) -> void:
	if free_yaw == 0.0 or free_looking():
		return
	free_yaw = lerp_angle(free_yaw, 0.0, 1.0 - exp(-FREE_BACK * delta))
	if absf(free_yaw) < 0.002:
		free_yaw = 0.0
	cam_rot = Vector3(pitch, free_yaw, 0.0)


func _physics_process(delta: float) -> void:
	if _tick_at != Vector3.INF and global_position.distance_to(_tick_at) > TELEPORT:
		reset_physics_interpolation()   # put somewhere since the last tick: draw him there, not on the way
	if turn != 0.0:
		rotate_y(turn)
		turn = 0.0
	_tick(delta)
	_tick_at = global_position


func _process(_delta: float) -> void:
	if _tick_at != Vector3.INF and global_position.distance_to(_tick_at) > TELEPORT:
		reset_physics_interpolation()
		_tick_at = global_position
	_frame_camera()


## Puts the camera where the body is drawn this frame (between ticks), turned by his heading plus any turn not yet
## given to the body, at `cam_pos` / `cam_rot` in his frame.
func _frame_camera(now := false) -> void:
	if cam == null or vehicle != null or not is_inside_tree():
		return
	var at := global_position if now else get_global_transform_interpolated().origin
	var heading := Basis(Vector3.UP, rotation.y + turn)
	cam.global_transform = Transform3D(heading, at) * Transform3D(Basis.from_euler(cam_rot), cam_pos)


func _tick(delta: float) -> void:
	if Game.paused:
		return
	var jump_now := jump_pressed
	jump_pressed = false
	if vehicle != null:
		# Ride along so position-based things (delivery hints) follow the car.
		global_position = vehicle.global_position
		rotation.y = vehicle.rotation.y + PI
		return
	_smoke_tick(delta)
	_free_tick(delta)
	if hero != null:
		hero.grounded = false   # set again below once he is known to be standing on the floor
	if bool(get_meta("seated", false)):
		velocity = Vector3.ZERO
		if hero != null:
			hero.visible = third
			hero.play("sit_idle" if hero.has("sit_idle") else "idle", 1.0)
		_place_camera()
		_update_focus()
		return
	var armed: bool = foot != null and foot.drawn
	# With a gun out the triggers shoot and aim, so only the stick and keys walk.
	var input := Input.get_vector("move_left", "move_right", "walk_forward" if armed else "move_forward",
		"walk_back" if armed else "move_back")
	if armed and smoking > 0.0:
		_put_out()   # the gun hand is the smoking hand
	if fishing:
		input = Vector2.ZERO
		jump_now = false
	if act != "":
		act_left -= delta
		if act_left <= 0.0 or (not act_lock and input.length() > 0.2):
			_end_act()
		elif act_lock:
			input = Vector2.ZERO
			jump_now = false
		if act_back != Vector3.INF:
			velocity = Vector3.ZERO   # laid on something: held there, no gravity
			_place_camera()
			return
	if act == "" and not armed and still > 0.2 and input.length() > 0.2 and hero != null and is_on_floor():
		var want := atan2(input.x, input.y)
		var off := wrapf(want - hero.rotation.y, -PI, PI)
		var clip := "turn_left" if off > 0.0 else "turn_right"
		if absf(off) > TURN_FROM and hero.has(clip):
			perform(clip, Callable(), true)
			act_left = minf(act_left, TURN_TIME)
			turn_to = want
			input = Vector2.ZERO
	if act.begins_with("turn_") and not is_nan(turn_to) and hero != null:
		hero.rotation.y = lerp_angle(hero.rotation.y, turn_to, minf(1.0, 9.0 * delta))
	var dir := (transform.basis * Vector3(input.x, 0.0, input.y)).limit_length(1.0)   # a half-pushed stick walks slower
	var running := Input.is_action_pressed("sprint")
	var top := ((ARMED_RUN if armed else SPRINT) if running else SPEED) * Game.speed_factor()
	if armed and foot.steady():   # aiming or shooting: no running, and aiming slows the walk
		running = false
		top = SPEED * (AIM_WALK if foot.aiming else 1.0) * Game.speed_factor()
	var want := Vector2(dir.x, dir.z) * top
	var now := Vector2(velocity.x, velocity.z)
	var rate := AIR_ACCEL
	if is_on_floor():
		rate = DECEL if want.length() < now.length() - 0.01 or want.dot(now) < 0.0 else ACCEL
	now = now.move_toward(want, rate * delta)
	velocity.x = now.x
	velocity.z = now.y
	var sp := now.length()   # the speed he really moves at: clips, bob and the gun body follow it
	if is_on_floor():
		if jump_now:
			velocity.y = JUMP
			if hero != null:
				hero.jump()
	else:
		velocity.y -= GRAVITY * delta
	var airborne := not is_on_floor()
	if airborne:
		fall = -velocity.y
	move_and_slide()
	if airborne and is_on_floor() and fall > HARD_FALL:
		Game.hurt(100.0 * pow((fall - HARD_FALL) / (LETHAL_FALL - HARD_FALL), 1.5), "fall")
		if act == "" and Game.health > 0.0:
			perform("hard_landing", Callable(), true)

	var moving := sp > 0.15
	if is_on_floor() and moving:
		bob += delta * sp * 1.8
	if hero != null:
		# First person with a gun out: his arms hold it in view (the head is shrunk away, hero.gd `headless`).
		hero.headless = (not third and armed) or (third and cam_close)
		hero.visible = third or hero.headless or fishing
		if armed or fishing or (foot != null and foot.punch > 0.0):
			# Gun out (or throwing a punch): he faces where the camera looks and steps sideways and backwards.
			hero.rotation.y = lerp_angle(hero.rotation.y, PI, minf(1.0, 14.0 * delta))
		elif moving:
			# The body turns to face the way it is going (where the stick points; coasting to a stop, the way he slides).
			var face := atan2(input.x, input.y) if input.length() > 0.1 else _travel_heading()
			hero.rotation.y = lerp_angle(hero.rotation.y, face, minf(1.0, 10.0 * delta))
		still = 0.0 if moving or not is_on_floor() else still + delta
		var gun: Dictionary = foot.body(hero, moving, running, input) if armed else {"clip": ""}
		if gun["clip"] == "":
			gun_state = ""
		hero.grounded = is_on_floor() and act_back == Vector3.INF
		hero.floor_gap = _floor_gap() if not is_on_floor() and velocity.y < 0.0 else INF
		if hero.clip == "jump" and (not is_on_floor() or (not moving and not armed and hero.playing("jump"))):
			pass   # in the air, or landed and standing: let the jump play out (its last 0.3 s is the landing)
		elif act != "":
			pass   # a gesture is playing
		elif fishing:
			hero.play(fish_pose if hero.has(fish_pose) else "idle", 1.0)
		elif gun["clip"] != "":
			if gun["move"]:
				hero.move(gun["clip"], sp)
			elif gun["state"] != gun_state:
				hero.once(gun["clip"], gun["from"], gun["rate"])   # draw, holster, reload, aim, fire, idle: from the top
			gun_state = gun["state"]
		elif moving:
			# The plain walk everywhere. walk_rain (hunched, head down) was tried outdoors and dropped:
			# it read as miserable, and flipping clips under every awning made the body jump.
			hero.move(_gait(sp), sp)
		else:
			hero.play("idle" if armed else _standing(), 1.0)
			if still > next_fidget:
				still = 0.0
				next_fidget = gesture_rng.randf_range(12.0, 22.0)
				var have := FIDGETS.filter(func(n: String) -> bool: return hero.has(n))
				if smoking <= 0.0 and not armed and not have.is_empty():
					perform(have[gesture_rng.randi() % have.size()])
	_place_camera()
	_update_focus()


## The clip for moving at `sp` m/s on foot (gun put away): walk, jog or sprint, held a little past each line.
func _gait(sp: float) -> String:
	var fast := "sprint" if hero.has("sprint") else "run"
	var mid := "run" if hero.has("run") else fast
	var now: String = hero.clip
	var walk_top := WALK_TOP + (GAIT_BAND if now == "walk" else -GAIT_BAND)
	var jog_top := JOG_TOP + (GAIT_BAND if now == mid else -GAIT_BAND)
	if sp <= walk_top:
		return "walk"
	return mid if sp <= jog_top else fast


## The body's heading (hero.rotation.y, in the player's frame) that faces along the way he is sliding.
func _travel_heading() -> float:
	var local := transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	return atan2(local.x, local.z)


## Coming down: metres from the feet to the floor below (INF if none within a metre). The body
## uses it to put the feet down as they reach the floor (hero.gd `_plant`).
func _floor_gap() -> float:
	var from := global_position + Vector3(0, 0.3, 0)
	var ray := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.3, 0))
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else maxf(0.0, global_position.y - hit["position"].y)


## The clip for standing still: smoking, leaning on a rail, or plain idle.
func _standing() -> String:
	if smoking > 0.0 and hero.has("smoke"):
		return "smoke"
	if still > 2.5 and hero.has("rail_lean") and _at_rail():
		return "rail_lean"
	return "idle"


## Something waist-high just in front of the body, and nothing at head height: a railing,
## a counter or a balcony edge.
func _at_rail() -> bool:
	var ahead := hero.global_transform.basis.z.normalized()   # the model faces +Z
	var space := get_world_3d().direct_space_state
	var waist := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, 1.0, 0) + ahead * 0.75)
	waist.exclude = [get_rid()]
	var head := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.65, 0), global_position + Vector3(0, 1.65, 0) + ahead * 0.9)
	head.exclude = [get_rid()]
	return not space.intersect_ray(waist).is_empty() and space.intersect_ray(head).is_empty()


## Plays a gesture once. `then` runs when it ends; with no such clip it runs at once.
## `lock` holds the player still until it ends; otherwise moving cuts it short.
## `spot` (feet, and the heading the body faces as `spot.w`) moves the body there for the gesture and
## back afterwards; `from` starts the clip that far in.
## `time` plays it for that long instead of once through (a looping clip repeats).
func perform(name: String, then := Callable(), lock := false, spot := Vector4.ZERO, from := 0.0, time := 0.0) -> bool:
	if hero == null or not hero.has(name) or vehicle != null:
		if then.is_valid():
			then.call()
		return false
	if act != "":
		_end_act()
	act = name
	from = clampf(from if from >= 0.0 else hero.length(name) + from, 0.0, hero.length(name))
	act_left = time if time > 0.0 else hero.length(name) - from
	act_lock = lock
	act_then = then
	if spot != Vector4.ZERO:
		act_back = global_position
		global_position = Vector3(spot.x, spot.y, spot.z)
		hero.rotation.y = spot.w - rotation.y
	hero.once(name, from)
	return true


func _end_act() -> void:
	act = ""
	if act_back != Vector3.INF:
		global_position = act_back
		act_back = Vector3.INF
	var then := act_then
	act_then = Callable()
	if then.is_valid():
		then.call()


## A pose held while a screen is up ("phone", "typing"), or "" to let go. The game is paused
## then, so the body is set here rather than in _physics_process.
func hold_pose(name: String) -> void:
	if name == pose or hero == null:
		return
	pose = name
	if name != "" and hero.has(name) and vehicle == null:
		hero.play(name, 1.0)
	elif name == "" and vehicle == null:
		hero.play("idle", 1.0)


## The smoke control: lights a cigarette, or flicks away the one in hand.
func smoke() -> void:
	if vehicle != null or hero == null or bool(get_meta("seated", false)) or act_lock:
		return
	if smoking > 0.0:
		_put_out()
		return
	if not Game.take_cig():
		return
	smoking = SMOKE_TIME
	puff_clock = 0.0
	still = 0.0
	hero.show_cig(true)


func _put_out() -> void:
	smoking = 0.0
	hero.show_cig(false)


## While smoking: a thin wisp off the ember, and now and then a breath of smoke from the
## mouth when standing still.
func _smoke_tick(delta: float) -> void:
	if smoking <= 0.0:
		return
	smoking -= delta
	if smoking <= 0.0 or vehicle != null:
		_put_out()
		return
	if world == null or world.vfx == null or not hero.visible:
		return
	puff_clock += delta
	var steam = world.vfx.steam
	if fmod(puff_clock, 0.6) < delta:
		steam.puff(hero.ember_pos(), 1.4, Vector2(0.05, 0.02), Color(0.7, 0.72, 0.76), 0.4, 0.14)
	if hero.clip == "smoke" and fmod(puff_clock, 4.5) < delta:
		var mouth := hero.global_position + Vector3(0, 1.62, 0) + hero.global_transform.basis.z.normalized() * 0.25
		var out := hero.global_transform.basis.z.normalized() * 0.3
		steam.puff(mouth, 1.8, Vector2(out.x, out.z), Color(0.72, 0.74, 0.78), 0.55, 0.32)


func _place_camera() -> void:
	# Aiming a gun narrows the view to the gun's zoom and pulls the third-person camera in.
	var aim: float = foot.aim if foot != null else 0.0
	cam.fov = lerpf(FOV, foot.zoom(), aim) if aim > 0.0 else FOV
	if not third or hero == null:
		cam_pos = Vector3(0.0, EYE_HEIGHT + sin(bob) * 0.04, 0.0)
		return
	# Over the right shoulder, pulled in if a wall is in the way.
	var pivot := Vector3(0.0, 1.5, 0.0)
	# A gun that zooms tighter than 45 degrees (NEEDLE) would push him off the side of the frame: the shoulder
	# and height offsets shrink with the view, so he sits where he does at 45.
	var narrow := minf(1.0, tan(deg_to_rad(cam.fov * 0.5)) / tan(deg_to_rad(22.5)))
	var arm := Basis(Vector3.UP, free_yaw) * Basis(Vector3.RIGHT, pitch) * (Vector3(SHOULDER, 0.2, BOOM) if aim <= 0.0
		else Vector3(lerpf(SHOULDER, AIM_SHOULDER * narrow, aim), 0.2 * lerpf(1.0, narrow, aim), lerpf(BOOM, AIM_BOOM, aim)))
	# Two legs (17 Dec 2026): out to the shoulder, then back, each swept with a ball the size of CAM_RADIUS so the
	# lens never comes nearer a wall than that (the near plane cut into walls with a bare ray). A wall behind him (a
	# small room) shortens only the back leg, so he stays off to the left of the frame instead of his head filling it;
	# a wall at his side shortens the shoulder leg. If that bent path leaves something between his head and the lens
	# (a corner, a shelf), it falls back to the straight arm. Pulled in at once (never through the wall), eased back
	# out, so passing a post or a corner does not pop the view.
	var side := Vector3(arm.x, arm.y, 0.0)
	var back := arm - side
	var b := global_transform.basis
	var head := global_position + pivot
	var side_reach := _cam_sweep(head, b * side)
	var back_reach := _cam_sweep(head + b * side * side_reach, b * back)
	var lens := head + b * (side * side_reach + back * back_reach)
	if _cam_blocked(head, lens):
		side_reach = 0.0
		back = arm
		back_reach = _cam_sweep(head, b * arm)
	var ease := minf(1.0, BOOM_OUT * get_physics_process_delta_time())
	side_share = side_reach if side_reach < side_share else minf(side_reach, side_share + (1.0 - side_share) * ease + 0.002)
	boom_reach = back_reach if back_reach < boom_reach else minf(back_reach, boom_reach + (1.0 - boom_reach) * ease + 0.002)
	cam_pos = pivot + side * side_share + back * boom_reach
	# Very close behind him (a cupboard of a room), his head is shrunk away (hero.gd `headless`) so it does not fill
	# the screen; the band stops it flicking.
	var gap := (cam_pos - pivot).length()
	cam_close = gap < CLOSE_IN or (cam_close and gap < CLOSE_OUT)


## Share (0 to 1) of `motion` a ball of CAM_RADIUS can move from `from` before it touches anything but him.
func _cam_sweep(from: Vector3, motion: Vector3) -> float:
	if motion.length() < 0.001:
		return 1.0
	if _cam_ball == null:
		_cam_ball = PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = CAM_RADIUS
		_cam_ball.shape = ball
		_cam_ball.exclude = [get_rid()]
		_cam_ball.collision_mask = 1   # solid things only: layer 2 is the boxes that make furniture usable (housing build.gd LAYER_USE), which the old camera ray bumped into
	_cam_ball.transform = Transform3D(Basis.IDENTITY, from)
	_cam_ball.motion = motion
	var safe := get_world_3d().direct_space_state.cast_motion(_cam_ball)
	return safe[0]


## Whether something stands on the straight line from his head to the lens.
func _cam_blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _update_focus() -> void:
	var from := global_position + Vector3(0.0, 1.5, 0.0)   # from the head, in either view
	var to := from - cam.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	focus = null
	if not hit.is_empty() and hit.collider.has_meta("action"):
		focus = hit.collider


func enter_vehicle(car) -> void:
	vehicle = car
	focus = null
	body_shape.disabled = true
	if hero != null:
		hero.visible = false
	velocity = Vector3.ZERO
	car.enter(self)


func exit_vehicle() -> void:
	var car = vehicle
	vehicle = null
	global_position = car.exit_point()
	rotation.y = car.rotation.y + PI  # face the way the car is pointing
	pitch = 0.0
	free_yaw = 0.0
	turn = 0.0
	cam_rot = Vector3.ZERO
	velocity = Vector3.ZERO
	body_shape.disabled = false
	reset_physics_interpolation()
	car.leave()
	_place_camera()
	_frame_camera(true)
	cam.current = true


func prompt() -> String:
	if vehicle != null:
		return ""
	if focus == null:
		return ""
	return focus.get_meta("prompt").call()


func interact() -> void:
	if vehicle != null:
		if vehicle.can_exit():
			exit_vehicle()
		else:
			Game.message.emit(vehicle.exit_hint() if vehicle.has_method("exit_hint") else "Land and stop before getting out.")
		return
	if focus != null:
		var gesture: String = focus.get_meta("gesture", "")
		if gesture == "":
			focus.get_meta("action").call()
			return
		_face(focus.global_position)
		if bool(focus.get_meta("gesture_first", false)):
			# e.g. lie down on the bed, then sleep
			perform(gesture, focus.get_meta("action"), true, focus.get_meta("gesture_spot", Vector4.ZERO),
				float(focus.get_meta("gesture_from", 0.0)))
		else:
			focus.get_meta("action").call()
			perform(gesture, Callable(), false, Vector4.ZERO, 0.0, float(focus.get_meta("gesture_time", 0.0)))


## Turns the body to face a point (the camera stays where it is).
func _face(at: Vector3) -> void:
	var d := to_local(at)
	hero.rotation.y = atan2(d.x, d.z)
