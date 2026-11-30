extends RefCounted
## Jet flight for the aircraft. car.gd's `_fly` asks `step` first: in HOVER mode it returns
## false and the hover code runs exactly as before; in JET mode (and while the craft is
## disabled and falling, DOWN) this flies the craft and returns true.
##
## JET is arcade jet-fighter flight: the craft always flies along its nose at a speed the
## throttle sets (cruise with it released, `max` with it forward, `min` with it back), with a
## boost on a short tank. Stick or keys pitch and roll (which control does what is in Game.BINDINGS: on a pad
## the right stick pitches, the left is the throttle, LB/RB roll); banking and pulling turns. A mild
## auto-coordination turns the craft a little with bank alone, and with `Game.flight_assist`
## the roll eases back to wings-level once the stick is let go. Climbs, hard pulls and the
## airbrake bleed speed, dives build it; below `min` the nose drops and the controls soften.
##
## Attitude is a full Basis (`att`, nose +Z, up +Y, +X to the left as on every vehicle). The
## car's root keeps only the heading (so its collision box stays level and `heading()` works);
## the shell carries the rest, so the cockpit camera, which sits in the shell, rolls with it.
## Tuning comes from the recipe's "jet" entry (vehicles.gd) over DEFAULTS.

signal crashed(impact: float)   # m/s into a surface; combat.gd turns it into hull damage
signal grounded                 # a DOWN fall has ended (combat.gd tows the craft home)

const DEFAULTS := {
	"min": 30.0, "cruise": 50.0, "max": 75.0, "boost": 100.0,   # m/s
	"pitch": 1.2, "roll": 2.6, "yaw": 0.3,                      # rad/s at full stick
	"accel": 14.0, "boost_accel": 26.0,                         # m/s^2, most the engine adds
	"boost_time": 4.0, "boost_recharge": 8.0,                   # s to empty / refill the tank
	"cam": Vector3(0.0, 2.6, -11.0),                            # chase camera: up, back
}
const RESPONSE := 7.0          # 1/s: how fast the rates follow the stick (no snapping)
const ENGINE_GAIN := 0.55      # 1/s: share of the gap to the target speed made up each second
const SPOOL := 1.5             # 1/s: extra pull back up to `min` when below it, except climbing steeply
const SPOOL_CLIMB := 0.5       # nose-up (sine) beyond which the engine cannot hold `min` (so climbs stall)
const DRAG := 9.0              # m/s^2: most speed lost per second coming off the throttle
const AIRBRAKE_DRAG := 22.0    # m/s^2: the same with LT held
const AIRBRAKE_TURN := 0.4     # pitch rate gained with LT fully held
const BOOST_TURN := 0.85       # pitch rate kept on boost
const GRAVITY_SHARE := 6.0     # m/s^2 lost per unit of nose-up (vertical climb), gained diving
const TURN_BLEED := 8.0        # m/s^2 lost at a full-stick pull
const COORD := 0.32            # rad/s of turn from a 90 degree bank with the stick centred
const ASSIST_LEVEL := 2.2      # 1/s: how fast assist rolls a released craft back to level
const STALL_SHARE := 0.85      # stall speed as a share of `min`
const STALL_DROP := 1.4        # rad/s the nose falls toward the ground at 30% under `min`
const MIN_AUTHORITY := 0.3     # share of control left in a deep stall
const CRASH_SPEED := 9.0       # m/s into a surface over which a touch is a crash
const SCRAPE_KEEP := 0.97      # share of speed kept scraping along a surface
const CLEAR_TO_JET := 6.0      # m of air needed under the craft to switch to JET
const LOW_STALL := 12.0        # m: stalled lower than this, it drops back into HOVER
const BOOST_DELAY := 1.0       # s after boosting before the tank refills
const BOOST_RELIGHT := 0.35    # share of the tank needed after running it dry
const PROBE_EVERY := 6         # ticks between looks at the ground below
const DOWN_TIME := 2.6         # s a disabled craft falls before it is towed
const DOWN_DROP := 0.8         # rad/s its nose falls
const DOWN_SPIN := 1.1         # rad/s it rolls
const POD_THRUST := 1.2        # rad the pods tip back in JET mode
# Chase camera.
const CAM_FOLLOW := 5.0        # 1/s: how fast the camera's frame catches up with the craft
const CAM_ROLL := 0.6          # share of the craft's bank the camera's horizon follows
const CAM_AHEAD := 30.0        # m ahead of the craft the camera looks
const FOV_BASE := 66.0
const FOV_SPEED := 9.0         # degrees more at top speed
const FOV_BOOST := 4.0         # degrees more on boost
const LOOK_YAW := 2.6          # rad the right stick swings the view round at full tilt
const LOOK_PITCH := 1.0
const LOOK_EASE := 6.0         # 1/s: how fast the view swings out and springs back

var car                        # the CharacterBody3D (car.gd) this flies
var tune := {}
var mode := "hover"            # "hover", "jet" or "down" (disabled, falling)
var att := Basis()
var speed := 0.0               # m/s along the nose
var rates := Vector3.ZERO      # pitch (+ nose up), yaw (+ right), roll (+ right), rad/s
var fuel := 1.0                # boost tank, 0..1
var boost_lock := false        # run dry: no boost until BOOST_RELIGHT
var since_boost := 0.0
var boosting := false
var brake := 0.0               # LT, 0..1
var stalled := false
var clearance := 999.0         # m of air under the craft (JET mode)
var look := Vector2.ZERO       # free-look angles (yaw, pitch), rad
var _probe := 0
var _cam_basis := Basis()
var _down_clock := 0.0


func _init(craft, recipe_jet: Dictionary) -> void:
	car = craft
	tune = DEFAULTS.duplicate()
	tune.merge(recipe_jet, true)


func active() -> bool:
	return mode != "hover"


## Called first thing in car.gd's `_fly`. False in HOVER mode (the hover code runs), true
## once this has flown the tick.
func step(delta: float) -> bool:
	if mode == "hover":
		if car.driver != null and Input.is_action_just_pressed("fly_mode"):
			to_jet()
		if mode == "hover":
			return false
	elif mode == "jet" and car.driver != null and Input.is_action_just_pressed("fly_mode"):
		to_hover()
		return false
	if mode == "down":
		_fall(delta)
	else:
		_jet(delta)
	if mode != "hover":
		_pose()
		_camera(delta)
	return true


# --- modes ---------------------------------------------------------------------------------

func to_jet() -> void:
	if car.is_on_floor() or _air_below() < CLEAR_TO_JET:
		Game.message.emit("Climb clear of the ground first.")
		return
	mode = "jet"
	att = car.shell.global_transform.basis.orthonormalized()
	speed = maxf(absf(car.speed), tune["min"])
	rates = Vector3.ZERO
	_cam_basis = att
	look = Vector2.ZERO
	Game.message.emit("JET MODE")


## Back to hover flight, keeping the speed the hover code can take and easing the body upright.
func to_hover() -> void:
	if mode == "hover":
		return
	var nose := att.z
	mode = "hover"
	var yaw := _yaw_of(att)
	car.rotation = Vector3(0.0, yaw, 0.0)
	car.speed = clampf(speed * Vector2(nose.x, nose.z).length(), 0.0, car.max_speed)
	car.vy = clampf(nose.y * speed, -car.climb, car.climb)
	car.view_yaw = yaw
	car.shell.rotation = Vector3(clampf(-asin(clampf(nose.y, -1.0, 1.0)), -0.6, 0.6), 0.0, clampf(bank(), -0.8, 0.8))
	if car.cockpit_cam != null:
		car.cockpit_cam.rotation = Vector3(0.0, PI, 0.0)
	car.cam.fov = 65.0
	Game.message.emit("HOVER MODE")


## The craft is out of the fight: it falls, trailing smoke (combat.gd), then is towed.
func disable() -> void:
	if mode == "hover":
		att = car.shell.global_transform.basis.orthonormalized()
		speed = maxf(absf(car.speed), 12.0)
		_cam_basis = att
	mode = "down"
	_down_clock = 0.0


## Puts a towed craft down on its pad in HOVER mode, stopped.
func reset_hover() -> void:
	mode = "hover"
	speed = 0.0
	car.speed = 0.0
	car.vy = 0.0
	car.shell.rotation = Vector3.ZERO
	if car.cockpit_cam != null:
		car.cockpit_cam.rotation = Vector3(0.0, PI, 0.0)
	fuel = 1.0
	boost_lock = false


# --- flying --------------------------------------------------------------------------------

func _jet(delta: float) -> void:
	var pitch_in := 0.0
	var roll_in := 0.0
	var yaw_in := 0.0
	var throttle := 0.0
	brake = 0.0
	var want_boost := false
	if car.driver != null:
		pitch_in = Input.get_axis("fly_pitch_down", "fly_pitch_up") * (-1.0 if Game.invert_y else 1.0)
		roll_in = Input.get_axis("fly_roll_left", "fly_roll_right")
		yaw_in = Input.get_axis("fly_yaw_left", "fly_yaw_right")
		throttle = Input.get_action_strength("fly_throttle")
		brake = Input.get_action_strength("fly_brake")
		want_boost = Input.is_action_pressed("fly_boost")
	_boost(want_boost, delta)

	var stall_speed: float = tune["min"] * STALL_SHARE
	stalled = speed < stall_speed
	var authority := clampf((speed - stall_speed * 0.6) / (stall_speed * 0.4), MIN_AUTHORITY, 1.0)
	var pull: float = tune["pitch"] * authority * (1.0 + AIRBRAKE_TURN * brake) * (BOOST_TURN if boosting else 1.0)
	var want := Vector3(pitch_in * pull, yaw_in * float(tune["yaw"]) * authority, roll_in * float(tune["roll"]) * authority)
	var b := bank()
	if Game.flight_assist and absf(roll_in) < 0.1 and absf(pitch_in) < 0.3:
		var level: float = tune["roll"] * 0.5
		want.z += clampf(-b * ASSIST_LEVEL, -level, level)
	rates = rates.lerp(want, 1.0 - exp(-RESPONSE * delta))
	_turn(rates, b, authority, delta)

	var nose := att.z
	var target: float = tune["cruise"] + throttle * (float(tune["max"]) - float(tune["cruise"])) \
		- brake * (float(tune["cruise"]) - float(tune["min"]))
	if boosting:
		target = tune["boost"]
	var gain := (target - speed) * ENGINE_GAIN * (2.0 if boosting else 1.0)
	if speed < float(tune["min"]) and nose.y < SPOOL_CLIMB:
		gain += (float(tune["min"]) - speed) * SPOOL     # hard turns with the airbrake stay flyable
	var top: float = tune["boost_accel"] if boosting else tune["accel"]
	speed += clampf(gain, -(DRAG + AIRBRAKE_DRAG * brake), top) * delta
	speed -= GRAVITY_SHARE * nose.y * delta
	speed -= TURN_BLEED * absf(rates.x) / maxf(float(tune["pitch"]), 0.01) * delta
	speed = clampf(speed, 5.0, float(tune["boost"]) * 1.25)
	_move(delta)
	_probe -= 1
	if _probe <= 0:
		_probe = PROBE_EVERY
		clearance = _air_below()
	if mode == "jet" and stalled and clearance < LOW_STALL:
		to_hover()


## Applies the body rates (local), the auto-coordination turn (about world up) and the stall
## nose drop (toward the ground) to the attitude.
func _turn(r: Vector3, b: float, authority: float, delta: float) -> void:
	att = att * Basis(Vector3.RIGHT, -r.x * delta)     # +X is the left wing: a negative turn lifts the nose
	att = att * Basis(Vector3.UP, -r.y * delta)        # and a negative turn about up yaws right
	att = att * Basis(Vector3.BACK, r.z * delta)       # +Z is the nose: positive rolls right
	var level := 1.0 - absf(att.z.y)                   # coordination fades with the nose near vertical
	att = Basis(Vector3.UP, -sin(b) * COORD * authority * level * delta) * att
	# Below `min` the wings stop holding the nose up: it falls toward the ground, harder the slower.
	var deficit := clampf((float(tune["min"]) - speed) / (float(tune["min"]) * 0.3), 0.0, 1.0)
	if deficit > 0.0:
		_drop_nose(STALL_DROP * deficit * delta)
	att = att.orthonormalized()


func _drop_nose(angle: float) -> void:
	var axis := att.z.cross(Vector3.DOWN)
	if axis.length() > 0.05:
		att = Basis(axis.normalized(), angle) * att


func _boost(want: bool, delta: float) -> void:
	if Game.cheats["boost"]:
		fuel = 1.0
		boost_lock = false
	boosting = want and fuel > 0.0 and not boost_lock
	if boosting:
		fuel = maxf(0.0, fuel - delta / float(tune["boost_time"]))
		since_boost = 0.0
		if fuel <= 0.0:
			boost_lock = true
	else:
		since_boost += delta
		if since_boost >= BOOST_DELAY:
			fuel = minf(1.0, fuel + delta / float(tune["boost_recharge"]))
	if boost_lock and fuel >= BOOST_RELIGHT:
		boost_lock = false


## Flies along the nose; a hard touch is a crash (back to HOVER), a glancing one a scrape.
func _move(delta: float) -> void:
	var nose := att.z
	if car.global_position.y >= car.CEILING and nose.y > 0.0:
		_level_off(delta)
		nose = att.z
	car.velocity = nose * speed
	car.move_and_slide()
	car.speed = speed
	car.vy = car.velocity.y
	var impact := 0.0
	var normal := Vector3.ZERO
	for i in car.get_slide_collision_count():
		var n: Vector3 = car.get_slide_collision(i).get_normal()
		var into := maxf(-nose.dot(n), 0.0) * speed
		if into > impact:
			impact = into
			normal = n
	if normal == Vector3.ZERO:
		return
	if mode == "down":
		speed *= 0.5
		return
	if impact > CRASH_SPEED:
		crashed.emit(impact)
		if mode == "jet":
			speed = 0.0
			to_hover()
			car.vy = 3.0          # bounce up off it
			car.speed = 0.0
		return
	# Glancing: slide the nose along the surface.
	var along := (nose - normal * nose.dot(normal)).normalized()
	var axis := nose.cross(along)
	if axis.length() > 0.001:
		att = (Basis(axis.normalized(), nose.angle_to(along)) * att).orthonormalized()
	speed *= SCRAPE_KEEP
	if car.is_on_floor():
		to_hover()


func _level_off(delta: float) -> void:
	var nose := att.z
	var flat := Vector3(nose.x, 0.0, nose.z)
	if flat.length() < 0.05:
		flat = -att.y
	var axis := nose.cross(flat.normalized())
	if axis.length() > 0.001:
		att = (Basis(axis.normalized(), minf(nose.angle_to(flat), 1.5 * delta)) * att).orthonormalized()
	car.global_position.y = car.CEILING


## Disabled: no controls, the nose drops and it rolls slowly as it falls.
func _fall(delta: float) -> void:
	_down_clock += delta
	_drop_nose(DOWN_DROP * delta)
	att = (att * Basis(Vector3.BACK, DOWN_SPIN * delta)).orthonormalized()
	speed = move_toward(speed, 28.0, 10.0 * delta)
	boosting = false
	brake = 0.0
	_move(delta)
	if _down_clock >= DOWN_TIME or car.get_slide_collision_count() > 0:
		grounded.emit()


# --- body and camera -------------------------------------------------------------------------

## Heading on the root (yaw only), everything else on the shell; pods tipped back as jets.
func _pose() -> void:
	var yaw := _yaw_of(att)
	car.rotation = Vector3(0.0, yaw, 0.0)
	car.shell.basis = Basis(Vector3.UP, -yaw) * att
	car.shell.position = Vector3.ZERO
	car.fold = 0.0
	car._pose_pods(POD_THRUST)
	for pivot in car.pods:
		(pivot.get_child(0) as Node3D).rotate_y(0.3)


func _yaw_of(b: Basis) -> float:
	var f := b.z
	if Vector2(f.x, f.z).length() < 0.05:
		f = -b.y     # nose straight up or down: the belly faces the way it is going
	return atan2(f.x, f.z)


func _camera(delta: float) -> void:
	var look_in := Vector2.ZERO     # no free look in JET: the right stick is the pitch (twin-stick layout)
	look = look.lerp(Vector2(-look_in.x * LOOK_YAW, look_in.y * LOOK_PITCH), 1.0 - exp(-LOOK_EASE * delta))
	if car.in_cockpit:
		car.cockpit_cam.rotation = Vector3(look.y, PI + look.x, 0.0)
		return
	if car.driver == null:
		return
	var q := Quaternion(_cam_basis.orthonormalized()).slerp(Quaternion(att), 1.0 - exp(-CAM_FOLLOW * delta))
	_cam_basis = Basis(q)
	var nose := _cam_basis.z
	# The horizon tilts with a share of the bank; with the nose near vertical it follows the craft.
	var up := _cam_basis.y
	var flat_up := Vector3.UP - nose * nose.y
	var w := clampf((1.0 - absf(nose.y)) / 0.3, 0.0, 1.0)
	if flat_up.length() > 0.01:
		var rolled := flat_up.normalized().rotated(nose, _cam_bank(bank()))
		up = up.lerp(rolled, w).normalized()
	var dir := nose.rotated(up, look.x)
	dir = dir.rotated(dir.cross(up).normalized(), look.y) if dir.cross(up).length() > 0.01 else dir
	var off: Vector3 = tune["cam"]
	var focus: Vector3 = car.global_position + up * 1.0
	var eye := focus - dir * -off.z + up * off.y
	var query := PhysicsRayQueryParameters3D.create(focus, eye)
	query.exclude = [car.get_rid()]
	var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		eye = focus.lerp(hit.position, 0.85)
	car.cam.global_position = eye
	var aim := focus + dir * CAM_AHEAD
	if not eye.is_equal_approx(aim):
		car.cam.look_at(aim, up)
	var share := clampf((speed - float(tune["min"])) / maxf(float(tune["max"]) - float(tune["min"]), 1.0), 0.0, 1.0)
	var fov := FOV_BASE + FOV_SPEED * share + (FOV_BOOST if boosting else 0.0)
	car.cam.fov = lerpf(car.cam.fov, fov, 1.0 - exp(-3.0 * delta))


## The camera's share of the bank. Up to a 90 degree bank the horizon tilts with it; past that it eases
## back, level again when the craft is inverted. `bank()` jumps from +PI to -PI there, and a camera that
## followed it straight flipped over in the middle of every barrel roll.
func _cam_bank(b: float) -> float:
	var a := absf(b)
	return signf(b) * CAM_ROLL * (a if a <= PI * 0.5 else PI - a)


# --- read-outs -----------------------------------------------------------------------------

## Bank in radians, + to the right, from -PI to PI.
func bank() -> float:
	return atan2(att.x.y, att.y.y)


## Pitch in the shell's sense: negative is nose up.
func pitch() -> float:
	return -asin(clampf(att.z.y, -1.0, 1.0))


func _air_below() -> float:
	var from: Vector3 = car.global_position + Vector3(0, 0.4, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 400.0, 0))
	query.exclude = [car.get_rid()]
	var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(query)
	return 999.0 if hit.is_empty() else maxf(0.0, from.y - 0.4 - float(hit.position.y))
