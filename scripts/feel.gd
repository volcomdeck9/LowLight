extends Node
## Game feel (17 Dec 2026, the polish pass): camera shake and controller rumble, in one place.
##
## Like sfx.gd it mostly listens, so other scripts need not know it exists. It watches the vehicle the player is in
## (car.gd's `bumped` and `landed` signals, and its slide, speed and rough ground every frame), weapons.gd's `fired`
## and `exploded`, and Game.health (any hurt: a hard fall, a round, a blow). Anything else can call `kick` on the node
## main.gd names Feel.
##
## Shake is "trauma" (0..1) that decays; the camera moves by trauma squared, so small knocks stay small and a big hit
## reads. It is applied as the current camera's h_offset / v_offset (a shift of the picture, not of the camera), so
## no script that places a camera has to change, and the chase camera's wall ray is unaffected. A camera that stops
## being current is put back to zero. Game.shake_on (SETTINGS: CAMERA SHAKE) switches it off.
## Rumble goes to every connected pad, only while the pad is the device in use, and Game.rumble_on (SETTINGS:
## CONTROLLER RUMBLE) switches it off. One-off bursts (`kick`) win over the held rumble of a slide for their length.
## Car impacts also play their sound here (sfx.gd "car_bump", "car_crash", "car_land"): a knock and its sound are one
## event. Headless runs have no pads: rumble does nothing there, and shake only moves numbers.
## Test: /home/claude/feeltests/feel.gd (headless, LOWLIGHT_DRIVE): drives into a wall and prints `last` (shake,
## rumble and sound for each event).

const SHAKE_DECAY := 1.5       # trauma lost per second
const SHAKE_REACH := 0.32      # m: picture shift at full trauma (times trauma squared)
const SHAKE_PAD := 0.2         # trauma kept under while the car runs near top speed on the ground (times speed^3): ~1 cm
const BUMP_MIN := 2.5          # m/s of speed lost into something in one tick: a knock (car.gd emits from here)
const BUMP_FULL := 20.0        # m/s lost: the hardest crash
const LAND_MIN := 4.0          # m/s into the ground: a landing you feel
const LAND_FULL := 18.0
const BLAST_REACH := 70.0      # m: a blast further from the camera than this is not felt
const HURT_MIN := 1.0          # health lost in a frame that counts as a hit
const HOLD_STEP := 0.1         # s between refreshes of a held rumble (each lasts a little longer than this)
const GUN_GAP := 0.045         # s: a gun's rumble is not restarted faster than this (the cannon fires ~12 a second)

var main: Node                 # main.gd
var trauma := 0.0
var last := {}                 # the last event: {"kind", "trauma", "weak", "strong", "time"} (tests read it)
var _cam: Camera3D
var _t := 0.0
var _car = null
var _burst := 0.0              # s left of a one-off rumble
var _hold_clock := 0.0
var _holding := false
var _gun_clock := 0.0
var _health := -1.0
var _wired := false
var _still := false            # LOWLIGHT_SHOT pictures: the camera is never shifted, so before/after pictures match


## Called once main.gd has built the world (weapons live in world.combat).
func attach() -> void:
	var combat = main.world.combat
	if combat != null and combat.weapons != null:
		combat.weapons.fired.connect(_on_fired)
		combat.weapons.exploded.connect(_on_exploded)
	_health = Game.health
	_still = OS.get_environment("LOWLIGHT_SHOT") != ""
	_wired = true


## A knock: `amount` trauma (0..1) and, on a pad, a rumble burst of `weak` / `strong` motor (0..1) for `time` s.
func kick(amount: float, weak := 0.0, strong := 0.0, time := 0.0, kind := "kick") -> void:
	trauma = clampf(maxf(trauma, amount) + amount * 0.25, 0.0, 1.0)
	if time > 0.0:
		_rumble(weak, strong, time)
		_burst = maxf(_burst, time)
	last = {"kind": kind, "trauma": amount, "weak": weak, "strong": strong, "time": time}


func _process(delta: float) -> void:
	if not _wired:
		return
	_t += delta
	_burst = maxf(0.0, _burst - delta)
	_gun_clock = maxf(0.0, _gun_clock - delta)
	if Game.paused:
		# A screen is up: time has stopped. Let go of the pad and hold the picture still.
		_stop_hold()
		_apply(0.0)
		return
	_watch_car()
	_watch_health()
	var floor_t := 0.0
	var hold := Vector2.ZERO
	if _car != null and is_instance_valid(_car):
		var r: Array = _car_feel(_car)
		floor_t = r[0]
		hold = r[1]
	trauma = maxf(trauma - SHAKE_DECAY * delta, 0.0)
	_apply(maxf(trauma, floor_t))
	_hold(hold, delta)


## Shift the current camera's picture by `t` trauma (0 puts it back).
func _apply(t: float) -> void:
	var cam: Camera3D = main.view3d.get_camera_3d() if main.view3d != null else null
	if cam != _cam:
		if _cam != null and is_instance_valid(_cam):
			_cam.h_offset = 0.0
			_cam.v_offset = 0.0
		_cam = cam
	if _cam == null:
		return
	var k := t * t * SHAKE_REACH if Game.shake_on and not _still else 0.0
	# Two sums of sines per axis at unrelated rates: smooth, never a repeating pattern you can see.
	_cam.h_offset = k * (sin(_t * 37.0) * 0.6 + sin(_t * 23.3 + 1.7) * 0.4)
	_cam.v_offset = k * (sin(_t * 31.1 + 0.6) * 0.6 + sin(_t * 19.7 + 2.9) * 0.4)


# --- the player's vehicle ------------------------------------------------------------------

func _watch_car() -> void:
	var car = main.player.vehicle if main.player != null else null
	if car == _car:
		return
	if _car != null and is_instance_valid(_car):
		if _car.has_signal("bumped") and _car.bumped.is_connected(_on_bumped):
			_car.bumped.disconnect(_on_bumped)
		if _car.has_signal("landed") and _car.landed.is_connected(_on_landed):
			_car.landed.disconnect(_on_landed)
	_car = car
	_stop_hold()
	if _car != null and _car.has_signal("bumped"):
		_car.bumped.connect(_on_bumped)
		_car.landed.connect(_on_landed)


## [trauma floor, held rumble (weak, strong)] for the car he drives: a slide buzzes the light motor with its angle,
## open ground rattles it, and near top speed on the ground the picture keeps a faint tremble.
func _car_feel(car) -> Array:
	if car.get("boat") == true or car.get("sliding") == null:
		return [0.0, Vector2.ZERO]   # a boat (boat_drive.gd): not this script's yet
	var hold := Vector2.ZERO
	var t := 0.0
	var pace: float = Vector2(car.velocity.x, car.velocity.z).length()
	var top: float = maxf(float(car.max_speed), 1.0)
	var on_floor: bool = car.is_on_floor() and not bool(car.get("hovering")) and not bool(car.flyer)
	if on_floor:
		if car.sliding and pace > 6.0:
			var angle := clampf(float(car.slip) / 45.0, 0.0, 1.0)
			hold = Vector2(0.12 + 0.22 * angle, 0.04 * angle)
		if bool(car.get("off_road")) and pace > 3.0:
			hold.x = maxf(hold.x, 0.1 + 0.15 * clampf(pace / top, 0.0, 1.0))
		var share := clampf(pace / top, 0.0, 1.2)
		t = SHAKE_PAD * share * share * share if not car.in_cockpit else 0.0
	return [t, hold]


func _on_bumped(hit: float) -> void:
	if hit < BUMP_MIN:
		return
	var s := clampf((hit - BUMP_MIN) / (BUMP_FULL - BUMP_MIN), 0.0, 1.0)
	kick(0.18 + 0.62 * s, 0.35 + 0.5 * s, 0.15 + 0.85 * s, 0.1 + 0.3 * s, "bump")
	if main.sfx != null and _car != null:
		var at: Vector3 = _car.global_position + Vector3(0.0, 0.6, 0.0)
		main.sfx.play_at("car_crash" if s > 0.3 else "car_bump", at, -6.0 + 8.0 * s, 1.05 - 0.15 * s)


func _on_landed(impact: float) -> void:
	if impact < LAND_MIN:
		return
	var s := clampf((impact - LAND_MIN) / (LAND_FULL - LAND_MIN), 0.0, 1.0)
	kick(0.12 + 0.5 * s, 0.25 + 0.4 * s, 0.1 + 0.8 * s, 0.1 + 0.25 * s, "land")
	if main.sfx != null and _car != null:
		main.sfx.play_at("car_land", _car.global_position, -8.0 + 8.0 * s, 1.0 - 0.2 * s)


# --- weapons and hurt ----------------------------------------------------------------------

func _on_fired(weapon: String, _at: Vector3, team: int) -> void:
	if team != 0 or _gun_clock > 0.0:
		return   # the enemy's guns are heard, not felt
	_gun_clock = GUN_GAP
	if weapon == "missile" or weapon == "seeker":
		kick(0.08, 0.3, 0.25, 0.18, "missile")
	elif main.player != null and main.player.vehicle == null:
		kick(0.1, 0.3, 0.45, 0.08, "gun")      # a gun in the hand kicks
	else:
		kick(0.02, 0.2, 0.0, 0.05, "cannon")   # a mounted gun hums


func _on_exploded(at: Vector3, scale: float) -> void:
	var eye: Vector3 = _cam.global_position if _cam != null and is_instance_valid(_cam) else at
	var near := 1.0 - clampf(eye.distance_to(at) / BLAST_REACH, 0.0, 1.0)
	if near <= 0.0:
		return
	var s := clampf(scale / 4.0, 0.2, 1.0) * near * near
	kick(0.7 * s, 0.4 * s, s, 0.15 + 0.35 * s, "blast")


func _watch_health() -> void:
	var h := float(Game.health)
	if _health >= 0.0 and h < _health - HURT_MIN:
		var s := clampf((_health - h) / 40.0, 0.0, 1.0)
		kick(0.25 + 0.5 * s, 0.4 + 0.4 * s, 0.3 + 0.7 * s, 0.15 + 0.25 * s, "hurt")
	_health = h


# --- the pad --------------------------------------------------------------------------------

func _rumble(weak: float, strong: float, time: float) -> void:
	if not Game.rumble_on or not Game.using_pad:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), time)


## A rumble held while a state lasts (a slide), refreshed every HOLD_STEP; a burst running wins over it.
func _hold(motors: Vector2, delta: float) -> void:
	if motors == Vector2.ZERO:
		_stop_hold()
		return
	_hold_clock -= delta
	if _burst > 0.0 or _hold_clock > 0.0:
		return
	_hold_clock = HOLD_STEP
	_holding = true
	_rumble(motors.x, motors.y, HOLD_STEP * 1.6)


func _stop_hold() -> void:
	if not _holding:
		return
	_holding = false
	_hold_clock = 0.0
	if _burst <= 0.0:
		for id in Input.get_connected_joypads():
			Input.stop_joy_vibration(id)
