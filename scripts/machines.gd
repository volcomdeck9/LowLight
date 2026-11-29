extends RefCounted
## The sound of machines, read from their public state each frame (audio.gd calls `tick`):
## the player's vehicle (engine, tyres, squeal, wind, rain on the roof, landings, knocks,
## doors), aircraft in HOVER and JET (turbine, roar, boost, airbrake, stall buffet, mode
## clunk), expressway traffic going by, distant air traffic, and air combat (guns, missiles,
## flares, hits, locks and warnings, the hostile machines' engines, explosions).
##
## Engines come from a few archetypes chosen by the recipe's `kind` (ENGINES, KINDS), each a
## one-second loop pitched by a fake rev counter: speed is split into `gears`, revs climb
## through each gear and drop at the shift. The `vehicle` bus's low-pass opens with the
## throttle, so the same loop sounds laden or lifting off.
## Explosions arrive by weapons.gd's `exploded` signal; everything else is polled.

## archetype -> engine loop, gears, pitch at idle, pitch at the top of a gear
const ENGINES := {
	"whine": {"loop": "eng_whine", "gears": 5, "idle": 0.36, "red": 1.3},
	"rumble": {"loop": "eng_rumble", "gears": 4, "idle": 0.45, "red": 1.45},
	"four": {"loop": "eng_four", "gears": 5, "idle": 0.42, "red": 1.35},
	"diesel": {"loop": "eng_diesel", "gears": 4, "idle": 0.55, "red": 1.3},
	"electric": {"loop": "eng_electric", "gears": 1, "idle": 0.3, "red": 1.6},
	"buzz": {"loop": "eng_buzz", "gears": 5, "idle": 0.5, "red": 1.8},
	"rasp": {"loop": "eng_rasp", "gears": 4, "idle": 0.5, "red": 1.6},
}
## Recipe kinds (vehicles.gd) -> archetype. A kind not listed gets one from its speed.
const KINDS := {
	"supercar": "whine", "track special": "whine", "muscle coupe": "rumble", "pickup": "rumble",
	"off-roader": "rumble", "saloon": "four", "courier van": "diesel", "shuttle bus": "diesel",
	"city pod": "electric", "motorcycle": "buzz", "buggy": "rasp",
}
const SHIFT_DIP := 0.18           # s the engine eases off at a gear change
const KNOCK := 3.5                # m/s lost in one tick that counts as hitting something
const HARD := 12.0                # m/s into the ground: a heavy landing (car.gd HARD_LANDING)
const TRAFFIC_VOICES := 4         # nearest traffic vehicles heard
const TRAFFIC_RANGE := 45.0
const AIR_VOICES := 1
const AIR_RANGE := 260.0
const BOGEY_VOICES := 6
const MISSILE_VOICES := 3
const NEAR_BLAST := 250.0         # m: closer explosions are heard in full, further ones late and low
const SOUND_SPEED := 343.0
const GUN_HOLD := 0.1             # s after the last round that the cannon loop keeps going

const TRAFFIC_KEYS := [&"traffic0", &"traffic1", &"traffic2", &"traffic3", &"traffic4", &"traffic5", &"traffic6", &"traffic7"]
const AIR_KEYS := [&"air0"]
const BOGEY_KEYS := [&"bogey0", &"bogey1", &"bogey2", &"bogey3", &"bogey4", &"bogey5", &"bogey6", &"bogey7"]
const MISSILE_KEYS := [&"missile0", &"missile1", &"missile2"]
const VEHICLE_LOOPS := [&"engine", &"tyres", &"wet", &"squeal", &"speedwind", &"roof", &"turbine", &"roar",
	&"burner", &"airbrake", &"buffet"]

## What a weapon mount had done by last frame, to tell what it did since.
class Seen:
	var rounds := 0
	var missiles := 0
	var hits := 0
	var flare_wait := 0.0
	var jammed := false


var a                             # audio.gd
var w                             # the world
var traffic: Node                 # traffic.gd on the ring, if any

var _car = null                   # the vehicle the player was in last frame
var _engine := {}                 # its archetype
var _gear := 0
var _dip := 0.0
var _throttle := 0.0
var _was_air := false
var _vy := 0.0
var _pace := 0.0
var _mode := "hover"
var _gun_last := -1.0
var _counts := {}                 # weapons.gd Mount -> Seen
var _hull := -1.0
var _shield := -1.0
var _down := false
var _splash := 0.0
var _air_clock := 0.0
var _quiet := false               # the vehicle loops are already silenced
var _calm := false                # nothing in the air: combat sounds already silenced
var _bogeys_heard := 0            # bogey channels in use last frame
var _traffic_dist := PackedFloat32Array()
var _traffic_who := PackedInt32Array()
var _near := PackedInt32Array()   # scratch: chosen indices
var _near_d := PackedFloat32Array()


func setup(audio, world) -> void:
	a = audio
	w = world
	for c in w.get_children():
		if c.get("near_i") != null:
			traffic = c
	_traffic_dist.resize(TRAFFIC_KEYS.size())
	_traffic_who.resize(TRAFFIC_KEYS.size())
	_traffic_who.fill(-1)
	_near.resize(8)
	_near_d.resize(8)
	if w.combat != null:
		w.combat.weapons.exploded.connect(_exploded)
	for car in w.cars:
		if car.flyer:
			car.jet.crashed.connect(func(impact: float) -> void: a.play("crash", null, clampf(impact / 20.0, 0.0, 1.0) * 6.0 - 4.0))


func tick(delta: float) -> void:
	var p = w.player
	var car = p.vehicle if p != null else null
	if car != _car:
		_switch(car)
	if car == null or Game.paused:
		if not _quiet:
			_quiet_vehicle()
	elif car.flyer:
		_quiet = false
		_aircraft(car, delta)
	else:
		_quiet = false
		_ground(car, delta)
	_traffic(delta)
	_air_clock -= delta
	if _air_clock <= 0.0:
		_air_clock = 0.2
		_air_traffic()
	if w.combat != null:
		_combat(car)


func _switch(car) -> void:
	var leaving = _car
	_car = car
	if car != null:
		_engine = ENGINES[_archetype(car)]
		_mode = car.jet.mode if car.flyer else "hover"
		_was_air = false
		_pace = car.vel.length() if not car.flyer else absf(car.speed)
		a.play("canopy" if car.flyer else "door_car")
	elif leaving != null:
		a.play("canopy" if leaving.flyer else "door_car")
	_hull = -1.0
	_shield = -1.0


func _archetype(car) -> String:
	var kind: String = car.spec.get("kind", "")
	if KINDS.has(kind):
		return KINDS[kind]
	return "whine" if car.max_speed > 23.0 else ("rumble" if car.accel > 9.0 else "four")


func _quiet_vehicle() -> void:
	_quiet = true
	for k in VEHICLE_LOOPS:
		a.set_loop(k, "", 0.0)
	a.engine_load(a.OPEN)


# --- ground vehicles -------------------------------------------------------------------------

func _ground(car, delta: float) -> void:
	var want := maxf(Input.get_axis("move_back", "move_forward"), 0.0) if car.driver != null else 0.0
	_throttle = move_toward(_throttle, want, delta * 4.0)
	var pace: float = car.vel.length()
	var top: float = car.max_speed
	var gears: int = _engine["gears"]
	var share := clampf(absf(car.speed) / top, 0.0, 1.15)
	# Revs: climbing through each gear's share of the speed, back down at the shift.
	var r := share * float(gears)
	var gear := mini(int(r), gears - 1)
	var revs := r - float(gear)
	if gear > 0:
		revs = lerpf(0.35, 1.0, revs)
	if gear != _gear:
		_dip = SHIFT_DIP if gear > _gear else 0.0
		_gear = gear
	_dip = maxf(0.0, _dip - delta)
	revs = maxf(revs, 0.12 * _throttle)                 # revving at a standstill
	if car.sliding and car.is_on_floor():
		revs = minf(1.0, revs + 0.15 * _throttle)       # wheels spinning in a drift
	var idle: float = _engine["idle"]
	var pitch := idle + (float(_engine["red"]) - idle) * revs
	var level := (0.5 + 0.5 * _throttle) * (0.45 if _dip > 0.0 else 1.0)
	a.set_loop(&"engine", _engine["loop"], level, pitch)
	a.engine_load(lerpf(1400.0, 9000.0, _throttle * (0.5 + 0.5 * revs)))

	var grounded: bool = car.is_on_floor() and not car._air
	var outdoors: bool = not w.indoors(car.global_position) and not a.scape.sheltered(car.global_position)
	var roll := clampf(pace / 22.0, 0.0, 1.0) if grounded else 0.0
	a.set_loop(&"tyres", "tyre_roll", roll * (1.3 if car.off_road else 1.0), (0.6 if car.off_road else 0.7) + pace / 45.0)
	a.set_loop(&"wet", "tyre_wet", roll * 0.9 if outdoors else 0.0, 0.85 + pace / 60.0)
	var slide := 0.0
	if car.sliding and grounded and pace > 4.0:
		slide = clampf((float(car.slip) - 6.0) / 25.0, 0.0, 1.0) * clampf(pace / 10.0, 0.3, 1.0)
	a.set_loop(&"squeal", "squeal", slide, 0.92 + float(car.slip) / 300.0)
	a.set_loop(&"speedwind", "wind", clampf((pace - 12.0) / 20.0, 0.0, 0.7), 1.0 + pace / 60.0)
	a.set_loop(&"roof", "rain_roof", 0.6 if outdoors else 0.0)

	# Landing after a jump: the thud is heavier the faster it came down.
	if _was_air and not car._air:
		var impact := -_vy
		if impact > 2.0:
			a.play("land_thud", null, clampf(impact / HARD, 0.2, 1.0) * 8.0 - 6.0, 0.8 if impact > HARD else 1.0)
	elif not car._air and _pace - pace > KNOCK:
		a.play("crash", null, clampf((_pace - pace) / 12.0, 0.0, 1.0) * 8.0 - 6.0)
	_was_air = car._air
	_vy = car.velocity.y
	_pace = pace


# --- aircraft --------------------------------------------------------------------------------

func _aircraft(car, delta: float) -> void:
	var jet = car.jet
	a.set_loop(&"engine", "", 0.0)
	a.set_loop(&"tyres", "", 0.0)
	a.set_loop(&"wet", "", 0.0)
	a.set_loop(&"squeal", "", 0.0)
	if jet.mode != _mode:
		a.play("disabled" if jet.mode == "down" else "mode_clunk")
		_mode = jet.mode
	var outdoors: bool = not w.indoors(car.global_position)
	a.set_loop(&"roof", "rain_roof", 0.8 if outdoors else 0.0, 1.1)
	var top: float = car.max_speed
	if jet.mode == "hover":
		var lift: float = 1.0 - car.fold
		var share := clampf(absf(car.speed) / top, 0.0, 1.0)
		var climb := clampf(car.vy / maxf(car.climb, 1.0), -1.0, 1.0)
		a.set_loop(&"turbine", "turbine", 0.3 + 0.45 * lift + 0.25 * share, 0.7 + 0.3 * lift + 0.35 * share + 0.15 * climb)
		a.set_loop(&"roar", "", 0.0)
		a.set_loop(&"burner", "", 0.0)
		a.set_loop(&"airbrake", "", 0.0)
		a.set_loop(&"buffet", "", 0.0)
		a.set_loop(&"speedwind", "wind", clampf(absf(car.speed) / 40.0, 0.0, 0.6), 1.0)
		a.engine_load(lerpf(2500.0, 9000.0, lift))
		return
	var speed: float = jet.speed
	var s := clampf(speed / float(jet.tune["max"]), 0.0, 1.4)
	if jet.mode == "down":
		a.set_loop(&"turbine", "turbine", 0.4, 0.5)
		a.set_loop(&"roar", "jet_roar", 0.3, 0.6)
	else:
		a.set_loop(&"turbine", "turbine", 0.35, 1.25 + 0.5 * s)
		a.set_loop(&"roar", "jet_roar", 0.45 + 0.4 * s, 0.75 + 0.4 * s)
	a.set_loop(&"burner", "afterburner", 1.0 if jet.boosting else 0.0, 1.0)
	a.set_loop(&"airbrake", "rush", float(jet.brake) * clampf(speed / 40.0, 0.0, 1.0), 0.9)
	a.set_loop(&"buffet", "buffet", 0.9 if jet.stalled else 0.0, 1.0)
	a.set_loop(&"speedwind", "wind", clampf(speed / 90.0, 0.0, 0.8), 0.9 + s * 0.5)
	a.engine_load(lerpf(3000.0, 12000.0, clampf(s, 0.0, 1.0)))
	_pace = speed


# --- traffic ---------------------------------------------------------------------------------

## Pass-by hums on the nearest traffic vehicles; each channel follows one collision box
## (traffic.gd keeps them on the vehicles nearest the player), pitched by a rough doppler.
func _traffic(delta: float) -> void:
	if traffic == null:
		return
	var ear: Vector3 = a.ear()
	var bodies: Array = traffic.bodies
	var kinds: Array = traffic.body_kind
	var found := 0
	for b in bodies.size():
		if int(kinds[b]) == -1:
			continue
		var d := ((bodies[b] as Node3D).global_position).distance_to(ear)
		if d < TRAFFIC_RANGE:
			_near[found] = b
			_near_d[found] = d
			found += 1
	for b in TRAFFIC_KEYS.size():
		var keep := false
		var d := 0.0
		for q in found:
			if _near[q] == b:
				d = _near_d[q]
				var closer := 0
				for o in found:
					if _near_d[o] < d:
						closer += 1
				keep = closer < TRAFFIC_VOICES
		if not keep:
			a.set_loop(TRAFFIC_KEYS[b], "traffic_pass", 0.0)
			_traffic_who[b] = -1
			continue
		var who: int = traffic.near_i[b]
		var closing := 0.0
		if _traffic_who[b] == who and delta > 0.0:
			closing = (_traffic_dist[b] - d) / delta
		_traffic_who[b] = who
		_traffic_dist[b] = d
		var pace: float = traffic.speed[who]
		var doppler := clampf(SOUND_SPEED / (SOUND_SPEED - clampf(closing, -60.0, 60.0)), 0.85, 1.18)
		a.set_loop(TRAFFIC_KEYS[b], "traffic_pass", clampf(pace / 18.0, 0.3, 1.0), (0.75 + pace / 40.0) * doppler,
			(bodies[b] as Node3D).global_position)


## The nearest decorative aircraft (island.gd's `craft`) whine faintly overhead.
func _air_traffic() -> void:
	var island = w.island
	var ear: Vector3 = a.ear()
	for k in AIR_VOICES:
		_near_d[k] = INF
		_near[k] = -1
	var n := 0
	for c in island.craft:
		var p: Vector3 = c[0] + c[1] * fposmod(island.clock * float(c[2]) + float(c[3]), float(c[4]))
		var d := p.distance_to(ear)
		if d < AIR_RANGE:
			var slot := 0 if d < _near_d[0] else (1 if d < _near_d[1] else -1)
			if slot == 0:
				_near_d[1] = _near_d[0]
				_near[1] = _near[0]
			if slot >= 0:
				_near_d[slot] = d
				_near[slot] = n
		n += 1
	for k in AIR_VOICES:
		if _near[k] < 0:
			a.set_loop(AIR_KEYS[k], "air_whine", 0.0)
			continue
		var c: Array = island.craft[_near[k]]
		var p: Vector3 = c[0] + c[1] * fposmod(island.clock * float(c[2]) + float(c[3]), float(c[4]))
		a.set_loop(AIR_KEYS[k], "air_whine", 1.0, 0.8 + float(c[2]) / 60.0, p)


# --- combat ------------------------------------------------------------------------------------

func _combat(car) -> void:
	var combat = w.combat
	var weapons = combat.weapons
	var frame = combat._frames.get(car) if car != null and car.flyer else null
	var idle: bool = frame == null and combat.bogeys.is_empty() and weapons.missiles.is_empty() and _gun_last < 0.0
	if idle and _calm:
		return
	_calm = idle
	var mine = frame.mount if frame != null else null
	if _counts.size() > weapons.mounts.size() + 8:
		_counts.clear()                              # machines come and go: forget the gone
	var firing := false
	for m in weapons.mounts:
		var seen: Seen = _counts.get(m)
		if seen == null:
			seen = Seen.new()
			_counts[m] = seen
			_remember(seen, m)
			continue
		var origin: Vector3 = m.owner.global_position
		if m.rounds_fired > seen.rounds:
			if m == mine:
				firing = true
			else:
				a.play("gun_" + _gun_of(m), origin)
		if m.missiles_fired > seen.missiles:
			a.play("missile_launch", origin, 3.0 if m == mine else 0.0)
		if m == mine:
			if m.rounds_hit > seen.hits:
				a.play("hit_tick")
			if float(m.wait.get("flare", 0.0)) > seen.flare_wait + 0.1:
				a.play("flare")
			if m.jammed and not seen.jammed:
				a.play("overheat")
		_remember(seen, m)
	_cannon(firing)
	_player_hits(frame, car)
	var locked: bool = combat.locked and frame != null
	var searching: bool = not locked and frame != null and combat.target != null and float(combat.lock) > 0.0
	a.set_loop(&"lock", "lock_tone" if locked else "lock_search", 1.0 if (locked or searching) else 0.0)
	var incoming: int = weapons.incoming(car) if car != null and frame != null else 0
	a.set_loop(&"warn", "warn_loop", 1.0 if incoming > 0 else 0.0)
	if float(combat.splash_clock) > _splash + 0.5:
		a.play("splash")
	_splash = combat.splash_clock
	_bogeys(combat.bogeys)
	_missiles(weapons.missiles)


func _remember(seen: Seen, m) -> void:
	seen.rounds = m.rounds_fired
	seen.missiles = m.missiles_fired
	seen.hits = m.rounds_hit
	seen.flare_wait = float(m.wait.get("flare", 0.0))
	seen.jammed = m.jammed


## The first gun in a machine's loadout names its sound.
func _gun_of(m) -> String:
	for n in m.full:
		if n == "pulse" or n == "repeater" or n == "turret":
			return n
	return "repeater"


func _cannon(firing: bool) -> void:
	if firing:
		_gun_last = a.clock
	var on: bool = _gun_last >= 0.0 and a.clock - _gun_last < GUN_HOLD
	if not on and _gun_last >= 0.0:
		_gun_last = -1.0
		a.play("cannon_tail")
	a.set_loop(&"cannon", "cannon_loop", 1.0 if on else 0.0)


func _player_hits(frame, car) -> void:
	if frame == null:
		a.set_loop(&"alarm", "hull_alarm", 0.0)
		_hull = -1.0
		return
	if _hull >= 0.0:
		if frame.hull < _hull - 0.01 and not frame.down:
			a.play("hit_hull")
		elif frame.shield < _shield - 0.01:
			a.play("hit_shield")
	_hull = frame.hull
	_shield = frame.shield
	var low: bool = not frame.down and frame.hull < frame.hull_max * 0.3 and not car.is_on_floor()
	a.set_loop(&"alarm", "hull_alarm", 1.0 if low else 0.0)


## Engines on the hostile machines, as 3D sources.
func _bogeys(bogeys: Array) -> void:
	var heard := mini(bogeys.size(), BOGEY_VOICES)
	for k in maxi(heard, _bogeys_heard):
		if k >= heard:
			a.set_loop(BOGEY_KEYS[k], "bogey_buzz", 0.0)
			continue
		var b = bogeys[k]
		var heavy: bool = b.kind == "gunship"
		var pitch: float = (0.8 + b.speed / 160.0) if heavy else (0.9 + b.speed / 90.0) * (1.25 if b.kind == "drone" else 1.0)
		a.set_loop(BOGEY_KEYS[k], "bogey_heavy" if heavy else "bogey_buzz", 1.0, pitch, b.global_position)
	_bogeys_heard = heard


## The nearest missiles in flight hiss past.
func _missiles(missiles: Array) -> void:
	var ear: Vector3 = a.ear()
	for k in MISSILE_VOICES:
		_near[k] = -1
		_near_d[k] = INF
	for i in missiles.size():
		var ms = missiles[i]
		if ms.fuel <= 0.0:
			continue
		var d: float = (ms.pos as Vector3).distance_to(ear)
		for k in MISSILE_VOICES:
			if d < _near_d[k]:
				for j in range(MISSILE_VOICES - 1, k, -1):
					_near_d[j] = _near_d[j - 1]
					_near[j] = _near[j - 1]
				_near_d[k] = d
				_near[k] = i
				break
	for k in MISSILE_VOICES:
		if _near[k] < 0:
			a.set_loop(MISSILE_KEYS[k], "missile_loop", 0.0)
		else:
			a.set_loop(MISSILE_KEYS[k], "missile_loop", 1.0, 1.0, missiles[_near[k]].pos)


## weapons.gd's `exploded`: a full blast near by, a late, low one far away.
func _exploded(at: Vector3, size: float) -> void:
	var d := at.distance_to(a.ear())
	var big := clampf(size / 3.0, 0.4, 1.3)
	if d < NEAR_BLAST:
		a.play("explosion", at, linear_to_db(big), 1.1 - 0.25 * big)
	else:
		a.play_later(d / SOUND_SPEED, "explosion_far", null, linear_to_db(big) - 10.0 * log(d / NEAR_BLAST) / log(10.0))
