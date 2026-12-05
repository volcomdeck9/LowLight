extends Node3D
## Ground pursuit by car, first step (5 Dec 2026; the user: cars only for now, no foot interaction, corps that suck the
## life out of everyone): `world.heat.patrol`. While Law heat is 2+ and he drives a ground vehicle outdoors, the corps'
## driverless BAILIFF units (vehicles.gd `bailiff`) come after him: UNITS[level] at most, one more every SPAWN_GAP s.
##
## A unit is a car.gd vehicle with nobody in it, driven through its `ai` dictionary {throttle, steer, handbrake}: it
## follows his own trail point by point (`_target`: where he drove, it can drive), cuts straight at him (and where he
## will be, LEAD) once he is within DIRECT_R with a clear way, feels for walls with three rays off its nose (`_feel`),
## brakes and swings the tail for sharp turns, backs out when stuck, rams once close, and holds beside him once he has
## stopped (BOX_R). Where it cannot keep up (a long way behind, out of sight a while, stuck again and again) it is
## taken off and comes back on his trail (`trail`: where his vehicle has been on the floor, every TRAIL_STEP m), RESPAWN_BACK m
## behind him and out of the camera's view, facing his way. Nothing appears or vanishes in view.
##
## Seen: each unit looks for him in turn (a ray, SIGHT m); while one saw him in the last LOST_AFTER s heat.gd keeps the
## heat from cooling (`seeing`). Lose them (outrun them past SIGHT, break the line) and they stop coming back on his
## trail and no new ones join (`_lost`) until one sees him again or the heat rises; the heat cools as usual; under
## Law 1 they peel off (`leaving`: they slow, turn away and are taken off once out of view or FADE_FAR off).
## Busted: stopped (under BUST_SPEED) with a unit within BUST_R for BUST_TIME s: a fine of FINE_PER_LEVEL a level
## (wallet, then bank, the rest as debt), Law heat cleared, the units leave.
## Ramming a unit is a crime (RAM_HEAT, once per RAM_GAP s).
## On foot the units stop where they are (enemies.gd's people on foot are heat.gd's business, as before).
## The light bar on the roof pulses slowly between violet and white (no fast flashes).
## Own RNG; built after the city, so nothing in the world moves. Test: /home/claude/ptests/patrol.gd.

const Car := preload("res://scripts/car.gd")
const Vehicles := preload("res://scripts/vehicles.gd")

const UNITS := {2: 1, 3: 2, 4: 3, 5: 4}   # Law heat level -> units at most
const POOL := 4
const SPAWN_GAP := 6.0          # s between units joining
const TRAIL_STEP := 4.0         # m between trail points
const TRAIL_MAX := 80           # points kept (about 320 m)
const RESPAWN_BACK := 70.0      # m back along his trail a unit comes on
const RESPAWN_MIN := 40.0       # nearest it may come on
const SIGHT := 110.0            # m
const LOST_AFTER := 6.0         # s since any unit saw him before the heat may cool
const RECYCLE_FAR := 170.0      # m: further than this ...
const RECYCLE_UNSEEN := 12.0    # ... or blind this long, it is taken off and comes back on his trail
const LEAD := 1.0               # s of his velocity it aims ahead, at most
const RAM_RANGE := 16.0         # m: closer than this it drives straight at him
const DIRECT_R := 60.0          # m: nearer than this with a clear way, it drives straight at him
const CRUMB_REACH := 6.0        # m: this close to a trail point it heads for the next
const BOX_R := 7.0              # m: this close to him while he is (nearly) stopped, it holds and boxes him in
const FADE_FAR := 220.0         # m: a leaving unit this far off is taken off even in view (lost in the smog)
const BUST_SPEED := 2.5         # m/s
const BUST_R := 9.0             # m
const BUST_TIME := 4.0          # s
const RAM_HEAT := 0.3
const RAM_GAP := 2.0
const STUCK_TIME := 1.0         # s barely moving under throttle before it backs out
const BACK_TIME := 1.1          # s backing out
const BAR_VIOLET := Color(0.62, 0.38, 1.0)
const BAR_WHITE := Color(0.92, 0.94, 1.0)
const BAR_RATE := 1.1           # pulses a second

var w: Node3D
var rng := RandomNumberGenerator.new()
var units: Array = []           # every built unit (car.gd), deployed or not
var trail: Array[Vector3] = []  # his vehicle's floor points, newest last
var _trail_dir: Array[Vector3] = []
var _trail_base := 0            # trail points dropped off the old end so far: a point's id is _trail_base + its index
var _spawn_clock := 0.0
var _look_turn := 0
var _last_seen := -100.0
var _clock := 0.0
var bust := 0.0                 # s he has been stopped with a unit on him
var _ram_clock := 0.0
var _warned := false
var _built := 0
var _relight := 0.0
var _lost := false              # they had him and lost him: no more units until one sees him again or the heat rises
var _had := false               # a unit has seen him since this pursuit began
var _level_was := 0


func setup(world: Node3D) -> void:
	w = world
	rng.seed = 5122026


## True while a unit saw him in the last LOST_AFTER s (heat.gd keeps the heat from cooling).
func seeing() -> bool:
	return _clock - _last_seen < LOST_AFTER and deployed() > 0


func deployed() -> int:
	var n := 0
	for u in units:
		if u.visible:
			n += 1
	return n


func chasing() -> int:
	var n := 0
	for u in units:
		if u.visible and not bool(u.get_meta("leaving", false)):
			n += 1
	return n


## heat.gd calls this every frame: `want` units should be chasing (0 sends them home).
func tick(delta: float, want: int, driving: bool) -> void:
	_clock += delta
	_spawn_clock = maxf(0.0, _spawn_clock - delta)
	_ram_clock = maxf(0.0, _ram_clock - delta)
	var car = w.player.vehicle if w.player != null else null
	if car != null and driving and car.is_on_floor():
		_note_trail(car)
	var level := Game.heat_level("law")
	if level > _level_was:
		_lost = false   # a new crime: they come looking again
	_level_was = level
	if seeing():
		_had = true
		_lost = false
	elif _had and not _lost and chasing() > 0:
		_lost = true
		Game.message.emit("You lost the patrol. Keep out of sight and the heat cools.")
	if want <= 0:
		_had = false
		_lost = false
		for u in units:
			if u.visible and not bool(u.get_meta("leaving", false)):
				u.set_meta("leaving", true)
				u.set_meta("left_at", _clock)
	elif driving and chasing() < want and _spawn_clock <= 0.0 and not _lost:
		if _spawn(car):
			_spawn_clock = SPAWN_GAP
			if chasing() == 1:
				Game.message.emit("Corp patrol units on you. Heat %d." % Game.heat_level("law"))
	elif chasing() > want:
		for u in units:
			if u.visible and not bool(u.get_meta("leaving", false)):
				u.set_meta("leaving", true)
				u.set_meta("left_at", _clock)
				break
	_relight -= delta
	var relit := _relight <= 0.0
	if relit:
		_relight = 0.25
	for u in units:
		if u.visible:
			_drive(u, car, driving, delta)
			_bar(u)
			if relit and w.island != null and u.has_meta("mats"):
				w.island._light_materials(u.get_meta("mats"), u.global_position, 26.0, 48)
	if driving and want > 0:
		_look_for(car)
		_bust_check(car, delta)
	else:
		bust = 0.0
		_warned = false


# --- trail and spawning -----------------------------------------------------------------------

func _note_trail(car) -> void:
	var p: Vector3 = car.global_position
	if not trail.is_empty() and trail[-1].distance_to(p) < TRAIL_STEP:
		return
	if not trail.is_empty() and trail[-1].distance_to(p) > TRAIL_STEP * 6.0:
		_trail_base += trail.size()   # a warp or a summon: the old trail is somewhere else
		trail.clear()
		_trail_dir.clear()
	var dir: Vector3 = car.global_transform.basis.z
	if not trail.is_empty():
		dir = p - trail[-1]
	dir.y = 0.0
	trail.append(p)
	_trail_dir.append(dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD)
	if trail.size() > TRAIL_MAX:
		trail.remove_at(0)
		_trail_dir.remove_at(0)
		_trail_base += 1


## A trail point RESPAWN_BACK m behind him (or the furthest back that is at least RESPAWN_MIN), out of the camera's view,
## clear of the other units. Returns [pos, dir] or [].
func _trail_spot(car) -> Array:
	if trail.size() < 3:
		return []
	var here: Vector3 = car.global_position
	var cam := get_viewport().get_camera_3d()
	var best := []
	for i in range(trail.size() - 1, -1, -1):
		var p: Vector3 = trail[i]
		var d := p.distance_to(here)
		if d < RESPAWN_MIN:
			continue
		if cam != null and cam.is_position_in_frustum(p + Vector3(0, 0.8, 0)) and _clear_line(cam.global_position, p + Vector3(0, 0.8, 0), car):
			continue
		var crowded := false
		for u in units:
			if u.visible and u.global_position.distance_to(p) < 8.0:
				crowded = true
		if crowded:
			continue
		best = [p, _trail_dir[i], _trail_base + i]
		if d >= RESPAWN_BACK:
			break
	return best


func _spawn(car) -> bool:
	if car == null:
		return false
	var spot := _trail_spot(car)
	if spot.is_empty():
		return false
	var u = null
	for v in units:
		if not v.visible:
			u = v
			break
	if u == null:
		if units.size() >= POOL:
			return false
		u = _build()
	_place(u, spot[0], spot[1], spot[2])
	return true


func _build():
	var u := Car.new()
	u.name = "Bailiff%d" % units.size()
	add_child(u)
	var first: int = w.materials.size()
	var recipe := Vehicles.bailiff()
	recipe["seed"] = int(recipe["seed"]) + units.size()
	u.build(w, rng, recipe)
	u.set_meta("mats", w.materials.slice(first))
	# The roof bar: a self-lit strip whose colour heat.gd pulses (`_bar`).
	var top := 0.0
	for st in recipe["canopy"]:
		top = maxf(top, float(st[3]))
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var bar_mat: ShaderMaterial = w.mat(ImageTexture.create_from_image(img), Vector2.ONE, BAR_VIOLET, 1.0)
	var bar: Node3D = w.box(Vector3(0.0, top + 0.06, -0.35), Vector3(1.05, 0.09, 0.24), bar_mat, false, u.shell if u.get("shell") != null else u, 4.0)
	bar.name = "Bar"
	u.set_meta("bar", bar_mat)
	if u.get("_lamp_mat") != null:
		u._lamp_mat.set_shader_parameter("glow", Car.LAMP_GLOW[1])   # headlamps on: nobody drives it, but it is out working
	_hide(u)
	units.append(u)
	return u


func _place(u, pos: Vector3, dir: Vector3, crumb := -1) -> void:
	u.visible = true
	u.process_mode = Node.PROCESS_MODE_INHERIT
	u.global_position = pos + Vector3(0.0, 0.3, 0.0)
	u.rotation = Vector3(0.0, atan2(dir.x, dir.z), 0.0)
	u.vel = dir * 12.0
	u.velocity = u.vel
	u.speed = 12.0
	u.sliding = false
	u.reset_physics_interpolation()
	u.ai = {"throttle": 1.0, "steer": 0.0, "handbrake": false}
	u.set_meta("leaving", false)
	u.set_meta("seen", _clock)
	u.set_meta("stuck", 0.0)
	u.set_meta("back", 0.0)
	u.set_meta("far", 0.0)
	u.set_meta("stuck_n", 0)
	u.set_meta("crumb", crumb)      # the trail point it heads for (an id), -1: none
	u.set_meta("direct", false)
	u.set_meta("look", 0.0)
	if w.island != null:
		w.island._light_materials(u.get_meta("mats"), u.global_position, 26.0, 48)


func _hide(u) -> void:
	u.visible = false
	u.ai = {}
	u.vel = Vector3.ZERO
	u.velocity = Vector3.ZERO
	u.process_mode = Node.PROCESS_MODE_DISABLED
	u.global_position = Vector3(0.0, -400.0, 0.0)


## Takes every unit off at once (a reprint, a new game, a warp): nothing to watch it happen.
func clear() -> void:
	for u in units:
		if u.visible:
			_hide(u)
	_trail_base += trail.size()
	trail.clear()
	_trail_dir.clear()
	bust = 0.0


# --- driving ----------------------------------------------------------------------------------

func _drive(u, car, driving: bool, delta: float) -> void:
	var p: Vector3 = u.global_position
	var cam := get_viewport().get_camera_3d()
	var in_view: bool = cam != null and cam.is_position_in_frustum(p + Vector3(0, 0.8, 0))
	if p.y < -3.0:
		_hide(u)   # off a barrier into the sea: under the water, out of view
		return
	var him: Vector3 = car.global_position if car != null else w.player.global_position
	var d := Vector2(him.x - p.x, him.z - p.z).length()
	if bool(u.get_meta("leaving", false)):
		var gone: bool = not in_view and (d > 30.0 or _clock - float(u.get_meta("left_at", _clock)) > 25.0)
		if gone or d > FADE_FAR:
			_hide(u)
			return
		_steer_to(u, p + (p - him), 0.5, delta)   # away from him, gently
		return
	if not driving:
		u.ai = {"throttle": 0.0, "steer": 0.0, "handbrake": d < 30.0}   # he got out: hold where it is
		if d > RECYCLE_FAR and not in_view:
			_hide(u)
		return
	# Too far or blind too long: back on his trail behind him (only while it cannot be seen going).
	var far: float = float(u.get_meta("far", 0.0))
	far = far + delta if d > RECYCLE_FAR else 0.0
	u.set_meta("far", far)
	var blind: float = _clock - float(u.get_meta("seen", _clock))
	if not in_view and (far > 4.0 or blind > RECYCLE_UNSEEN or int(u.get_meta("stuck_n", 0)) >= 3):
		var spot := [] if _lost else _trail_spot(car)
		if not spot.is_empty() and spot[0].distance_to(car.global_position) < d - 10.0:
			_place(u, spot[0], spot[1], spot[2])
			return
		if _lost or spot.is_empty():
			_hide(u)   # it has lost him (or there is nowhere behind him to put it): off, out of view
			return
	if d < BOX_R and absf(float(car.speed)) < BUST_SPEED * 1.6:
		u.ai = {"throttle": 0.0, "steer": 0.0, "handbrake": true}   # he has stopped: box him in and wait
		u.set_meta("stuck", 0.0)
		return
	_steer_to(u, _target(u, car, d, delta), 1.0, delta)


## Where a unit heads: straight for him (and where he is going) while the way is clear and he is near; otherwise along
## his trail, point by point, from the one it was heading for.
func _target(u, car, d: float, delta: float) -> Vector3:
	var p: Vector3 = u.global_position
	var look: float = float(u.get_meta("look", 0.0)) - delta
	if look <= 0.0:
		look = 0.25
		u.set_meta("direct", d < DIRECT_R and _clear_line(p + Vector3(0, 0.8, 0), car.global_position + Vector3(0, 0.8, 0), car, u)
			and _clear_line(p + Vector3(0, 0.8, 0) + u.global_transform.basis.x * 0.9, car.global_position + Vector3(0, 0.8, 0), car, u)
			and _clear_line(p + Vector3(0, 0.8, 0) - u.global_transform.basis.x * 0.9, car.global_position + Vector3(0, 0.8, 0), car, u))
	u.set_meta("look", look)
	var crumb: int = int(u.get_meta("crumb", -1))
	var i := crumb - _trail_base
	if bool(u.get_meta("direct", false)) or i < 0 or i >= trail.size():
		var target: Vector3 = car.global_position
		if d > RAM_RANGE:
			target += Vector3(car.velocity.x, 0.0, car.velocity.z) * clampf(d / 40.0, 0.0, LEAD)
		if i < 0 or i >= trail.size():
			u.set_meta("crumb", _nearest_crumb(p))
		u.set_meta("bend", 0.0)
		return target
	# Along the trail: on to the next point once close, or skip ahead to one it can see straight to.
	while i < trail.size() - 1 and Vector2(trail[i].x - p.x, trail[i].z - p.z).length() < CRUMB_REACH:
		i += 1
	if look == 0.25 and i + 3 < trail.size() and _clear_line(p + Vector3(0, 0.8, 0), trail[i + 3] + Vector3(0, 0.8, 0), car, u):
		i += 3
	u.set_meta("crumb", _trail_base + i)
	# A bend coming up on the trail: slow for it (`_steer_to` reads "bend").
	var j := mini(i + 6, trail.size() - 1)
	var a := Vector2(trail[i].x - p.x, trail[i].z - p.z)
	var b := Vector2(trail[j].x - trail[i].x, trail[j].z - trail[i].z)
	u.set_meta("bend", absf(a.angle_to(b)) if a.length() > 0.5 and b.length() > 0.5 else 0.0)
	return trail[i]


## The id of the trail point nearest p (newest first on a tie), or -1.
func _nearest_crumb(p: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in range(trail.size() - 1, -1, -1):
		var dd := trail[i].distance_squared_to(p)
		if dd < best_d:
			best_d = dd
			best = i
	return _trail_base + best if best >= 0 and best_d < 30.0 * 30.0 else -1


## Throttle and steering toward `target`, with the wall rays and the back-out.
func _steer_to(u, target: Vector3, power: float, delta: float) -> void:
	var fwd: Vector3 = u.global_transform.basis.z
	var left: Vector3 = u.global_transform.basis.x
	var to := Vector3(target.x - u.global_position.x, 0.0, target.z - u.global_position.z)
	var ang := atan2(to.dot(left), to.dot(fwd))     # + : target on the left
	var spd: float = absf(float(u.speed))
	var back: float = float(u.get_meta("back", 0.0))
	if back > 0.0:
		back -= delta
		u.set_meta("back", back)
		u.ai = {"throttle": -1.0, "steer": -signf(ang) if absf(ang) > 0.2 else 0.0, "handbrake": false}
		return
	var steer := clampf(ang * 1.8, -1.0, 1.0)
	var feel := _feel(u, spd)
	steer = clampf(steer + feel, -1.0, 1.0)
	var throttle := power
	var hand := false
	if absf(ang) > 1.2 and spd > 14.0:
		throttle = -1.0          # far too fast for that turn: brake ...
		hand = absf(ang) > 1.6   # ... and swing the tail round
	elif absf(ang) > 0.6 and spd > 13.0:
		throttle = -1.0 if spd > 17.0 else 0.0
	elif float(u.get_meta("bend", 0.0)) > 0.7 and spd > 13.0:
		throttle = -1.0 if spd > 17.0 else 0.0   # a corner on his trail just ahead
	# Stuck: throttle on, hardly moving, for a while: back out.
	var stuck: float = float(u.get_meta("stuck", 0.0))
	stuck = stuck + delta if throttle > 0.0 and spd < 1.2 else maxf(0.0, stuck - delta * 2.0)
	if stuck > STUCK_TIME:
		stuck = 0.0
		u.set_meta("back", BACK_TIME)
		u.set_meta("stuck_n", int(u.get_meta("stuck_n", 0)) + 1)
	elif spd > 8.0:
		u.set_meta("stuck_n", 0)
	u.set_meta("stuck", stuck)
	u.ai = {"throttle": throttle, "steer": steer, "handbrake": hand}


## Three rays off the nose at bumper height: a steering nudge away from whatever is close ahead (+ = left).
func _feel(u, spd: float) -> float:
	var space := get_world_3d().direct_space_state
	var basis: Basis = u.global_transform.basis
	var from: Vector3 = u.global_transform * Vector3(0.0, 0.7, 2.2)
	var reach := 7.0 + spd * 0.55
	var push := 0.0
	var ex := [u.get_rid()]
	if w.player.vehicle != null:
		ex.append(w.player.vehicle.get_rid())
	for side in [-1.0, 0.0, 1.0]:
		var dir: Vector3 = (basis.z + basis.x * side * 0.45).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach)
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if n.y > 0.6:
			continue   # floor or a ramp ahead, not a wall
		var close := 1.0 - from.distance_to(hit["position"]) / reach
		if side == 0.0:
			push += close * (1.0 if n.dot(basis.x) >= 0.0 else -1.0)   # turn the way the wall faces
		else:
			push -= side * close * 1.2   # a wall on the left ray pushes right
	return push


# --- sight, busting, ramming, the bar ---------------------------------------------------------

func _look_for(car) -> void:
	var live := []
	for u in units:
		if u.visible and not bool(u.get_meta("leaving", false)):
			live.append(u)
	if live.is_empty():
		return
	_look_turn = (_look_turn + 1) % live.size()
	var u = live[_look_turn]
	var eye: Vector3 = u.global_position + Vector3(0, 1.3, 0)
	var at: Vector3 = car.global_position + Vector3(0, 1.0, 0)
	if eye.distance_to(at) < SIGHT and _clear_line(eye, at, car, u):
		u.set_meta("seen", _clock)
		_last_seen = _clock
	# Ramming one is a crime.
	for v in live:
		for i in v.get_slide_collision_count():
			if v.get_slide_collision(i).get_collider() == car and _ram_clock <= 0.0 and car.velocity.length() > 8.0:
				_ram_clock = RAM_GAP
				Game.add_heat("law", RAM_HEAT)
				Game.message.emit("Ramming a corp unit adds to your heat.")
				break


func _clear_line(a: Vector3, b: Vector3, car, u = null) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	var ex := []
	if car != null:
		ex.append(car.get_rid())
	if u != null:
		ex.append(u.get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _bust_check(car, delta: float) -> void:
	var near := false
	for u in units:
		if u.visible and not bool(u.get_meta("leaving", false)) and u.global_position.distance_to(car.global_position) < BUST_R:
			near = true
	if near and absf(float(car.speed)) < BUST_SPEED:
		if not _warned:
			_warned = true
			Game.message.emit("CORP UNIT: STAY WHERE YOU ARE.")
		bust += delta
	else:
		bust = maxf(0.0, bust - delta * 2.0)
		if bust <= 0.0:
			_warned = false
	if bust >= BUST_TIME:
		_busted()


func _busted() -> void:
	var lvl := maxi(1, int(ceil(float(Game.heat["law"]))))
	var fine := lvl * Game.FINE_PER_LEVEL
	var owed := Game.pay_bill(fine)
	if owed > 0:
		Game.debt += owed
	Game.heat["law"] = 0.0
	bust = 0.0
	_warned = false
	for u in units:
		if u.visible:
			u.set_meta("leaving", true)
			u.set_meta("left_at", _clock)
	Game.message.emit("BUSTED. Fined %d cr%s. Law heat cleared." % [fine, " (%d cr added to your debt)" % owed if owed > 0 else ""])
	Game.save_game()


func _bar(u) -> void:
	var m: ShaderMaterial = u.get_meta("bar", null)
	if m == null:
		return
	var t := 0.5 + 0.5 * sin(_clock * TAU * BAR_RATE + float(u.get_instance_id() % 7))
	m.set_shader_parameter("tint", BAR_VIOLET.lerp(BAR_WHITE, t))
