extends Node3D
## One street machine: a feral unmanned hoverer (kinds in strays.gd's `STRAYS`). strays.gd spawns
## them for a pest-control contract, the phone's practice row or the test hook, and removes them.
##
## They are harmless: no guns, no body, nothing to bump into. Each one wanders between points
## inside its leash (a circle round `home`), always along a straight line that strays.gd has
## ray-tested (`goal_at`: open sky over the whole line, nothing solid across it, clear of the
## ground), resting a moment between hops. Hit, it darts away from the shooter for under a second
## (`flinch`) and its neighbours scatter. Rounds find it by `radius` (weapons.gd), so it needs no
## collider. Far from the player it hangs where it is and casts no rays.

const FAR := 150.0             # m from the player beyond which it stops wandering
const EASE := 2.5              # m from a goal at which it starts to slow
const SLOWEST := 0.2           # share of its speed it keeps right up to the goal
const FLOOR := 1.0             # m: never lower than this above whatever is under it (checked each tick it moves)
const FLINCH_TIME := 0.9       # s a dart may last
const DART_TIME := 0.6         # s a dart should take: longer darts fly faster
const TRIES := 6               # candidate points per decision
const TURN := 7.0              # 1/s it turns to face its travel
const LEAN := 0.3              # rad it tips forward at full speed
const GLOW_RANGE := 220.0      # m from the player its light is drawn

var strays                     # strays.gd
var w                          # the world
var kind := ""
var spec := {}
var group := ""                # "contract" or "practice"
var hp := 0.0
var radius := 0.5
var alive := true
var velocity := Vector3.ZERO   # read by weapons.gd (explosions drift with it)
var home := Vector3.ZERO       # centre of the leash, at ground level
var leash := 12.0              # m (level) it may be from `home`
var rng := RandomNumberGenerator.new()
var _goal := Vector3.ZERO
var _going := false
var _speed := 0.0
var _top := 1.0
var _rest := 0.0
var _flinch := 0.0
var _clock := 0.0
var _body: MeshInstance3D
var _rotors: Array = []
var _glow := Color.WHITE


func setup(owner_strays, which: String, mesh: Mesh, rotor: Mesh, at: Vector3, centre: Vector3, reach: float,
		team: String, seed_value: int) -> void:
	strays = owner_strays
	w = strays.w
	kind = which
	spec = strays.STRAYS[which]
	group = team
	hp = spec["hp"]
	radius = spec["radius"]
	home = centre
	leash = reach
	rng.seed = seed_value
	position = at
	rotation.y = rng.randf_range(0.0, TAU)
	_body = MeshInstance3D.new()
	_body.mesh = mesh
	add_child(_body)
	for r in spec["rotors"]:
		var blade := MeshInstance3D.new()
		blade.mesh = rotor
		blade.position = r[0]
		blade.scale = Vector3(float(r[1]), 1.0, 1.0)
		_body.add_child(blade)
		_rotors.append(blade)
	var accent: Color = spec["accent"]
	_glow = Color(accent.r, accent.g, accent.b, strays.GLOW)
	_clock = rng.randf_range(0.0, 10.0)
	_rest = rng.randf_range(0.0, 1.0)


func remove() -> void:
	alive = false
	queue_free()


## A hit from a gun (weapons.gd calls this through combat.gd's target list). `mount` is the
## weapon mount that fired, or null.
func take_hit(damage: float, at: Vector3, _how: String, mount) -> void:
	if not alive:
		return
	hp -= damage
	if hp <= 0.0:
		strays.down(self)
		return
	var from := at
	if mount != null and is_instance_valid(mount.owner):
		from = mount.owner.global_position
	elif w.player != null:
		from = w.player.global_position
	flinch(from, 1.0)
	strays.scatter(self, from)


## Darts away from `from` (the shooter): 4 to 10 m by kind, times `share`, still inside the
## leash and still along a tested line. Does nothing if there is nowhere to go.
func flinch(from: Vector3, share: float) -> void:
	var away := Vector3(position.x - from.x, 0.0, position.z - from.z)
	if away.length() < 0.1:
		away = Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
	away = away.normalized()
	var dart: Array = spec["dart"]
	for i in TRIES:
		var spread := 0.5 * (1.0 + float(i) * 0.6)
		var reach: float = rng.randf_range(dart[0], dart[1]) * share
		var to := _leashed(position + away.rotated(Vector3.UP, rng.randf_range(-spread, spread)) * reach)
		if Vector2(to.x - position.x, to.z - position.z).length() < minf(1.0, reach * 0.5):
			continue
		var goal: Vector3 = strays.goal_at(self, to)
		if goal == Vector3.INF:
			continue
		_goal = goal
		_going = true
		_flinch = FLINCH_TIME
		_top = maxf(float(spec["dart_speed"]), position.distance_to(goal) / DART_TIME)
		_speed = _top * 0.7
		return


func _physics_process(delta: float) -> void:
	if Game.paused or not alive:
		return
	var started := Time.get_ticks_usec()
	var p = w.player
	var gap := INF if p == null else global_position.distance_to(p.global_position)
	if gap < FAR:
		_move(delta)
	else:
		velocity = Vector3.ZERO
	_pose(delta)
	if gap < GLOW_RANGE:
		w.combat.weapons.glow_now(global_position, strays.GLOW_SIZE + radius * 0.5, _glow)
	strays.busy_usec += Time.get_ticks_usec() - started


func _move(delta: float) -> void:
	if _flinch > 0.0:
		_flinch = maxf(0.0, _flinch - delta)
		if _flinch == 0.0:     # the dart is over; it drifts the rest of the way
			_top = minf(_top, float(spec["speed"][1]))
	if not _going:
		_speed = 0.0
		velocity = Vector3.ZERO
		_rest -= delta
		if _rest <= 0.0:
			_pick()
		return
	var to := _goal - position
	var left := to.length()
	_speed = move_toward(_speed, _top * clampf(left / EASE, SLOWEST, 1.0), float(spec["accel"]) * delta)
	var step := _speed * delta
	if left <= step or left < 0.03:
		position = _goal
		_going = false
		_rest = 0.0 if _flinch > 0.0 else rng.randf_range(spec["rest"][0], spec["rest"][1])
		velocity = Vector3.ZERO
	else:
		var dir := to / left
		position += dir * step
		velocity = dir * _speed
	_keep_clear()


## Chooses the next point to drift to: a hop from where it is, or anywhere in the leash.
func _pick() -> void:
	var hop: Array = spec["hop"]
	for i in TRIES:
		var to: Vector3
		if i < TRIES / 2:
			to = _leashed(position + Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(0.0, TAU)) * rng.randf_range(hop[0], hop[1]))
		else:
			to = home + Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(0.0, TAU)) * sqrt(rng.randf()) * leash * strays.LEASH_SHARE
		var goal: Vector3 = strays.goal_at(self, to)
		if goal != Vector3.INF:
			_goal = goal
			_going = true
			_top = rng.randf_range(spec["speed"][0], spec["speed"][1])
			return
	_rest = 0.5     # boxed in for now; look again shortly


## `p` pulled back inside the leash (level distance from `home`).
func _leashed(p: Vector3) -> Vector3:
	var off := Vector2(p.x - home.x, p.z - home.z)
	var most: float = leash * strays.LEASH_SHARE
	if off.length() > most:
		off = off.normalized() * most
	return Vector3(home.x + off.x, p.y, home.z + off.y)


## The backstop under the tested lines: something under the path between two ground samples (a
## parked car's roof, a bin) or that has arrived since never gets closer than FLOOR.
func _keep_clear() -> void:
	var under: float = strays.drop_under(position, float(spec["hover"][1]) + 3.0)
	if not is_nan(under) and position.y - under < FLOOR:
		position.y = under + FLOOR
		if _going:
			_goal.y = maxf(_goal.y, position.y)


func _pose(delta: float) -> void:
	_clock += delta
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.y), minf(1.0, TURN * delta))
	var bob: Array = spec["bob"]
	_body.position = Vector3(sin(_clock * float(bob[1]) * 1.7) * float(bob[2]), sin(_clock * float(bob[1])) * float(bob[0]),
		cos(_clock * float(bob[1]) * 1.3) * float(bob[2]))
	_body.rotation.x = lerpf(_body.rotation.x, LEAN * clampf(_speed / maxf(_top, 0.1), 0.0, 1.0), minf(1.0, 6.0 * delta))
	for blade in _rotors:
		blade.rotation.y += 31.0 * delta
