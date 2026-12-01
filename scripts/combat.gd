extends Node3D
## Air combat: the player's weapons and airframe, targeting and lock-on, the hostile machines
## (bogey.gd) and the encounters they come in, the combat contract on the home computer, and
## rearming and repair. One node, `world.combat`; weapons.gd (its child) does the shooting.
##
## The city stays peaceful unless the player opts in: machines only ever appear for an accepted
## contract (spawned when the player flies near its marker in an aircraft) or for the
## LOWLIGHT_FIGHT test hook (`instant`). Weapons work only airborne in an aircraft, out of doors.
## Being shot down is never the end: the craft falls, is towed to the penthouse pad and repaired
## for a fee (`TOW_FEE` plus REPAIR per hull point), and a contract in progress fails.
## Add an encounter by adding an entry to ENCOUNTERS: groups are [bogey kind, count].

const Bogey := preload("res://scripts/bogey.gd")
const Weapons := preload("res://scripts/weapons.gd")

const ENCOUNTERS := [
	{"title": "INTERCEPT", "brief": "Rogue drone swarm over the harbour", "where": Vector3(360, 75, -60),
		"groups": [["drone", 4]], "pay": 180, "unlock": 0},
	{"title": "SKY CLEAR", "brief": "Two rogue interceptors between the city and the Heights", "where": Vector3(-250, 120, -150),
		"groups": [["interceptor", 2]], "pay": 360, "unlock": 1},
	{"title": "ESCORT BREAKER", "brief": "Gunship and two interceptors east of the Spire", "where": Vector3(420, 140, 160),
		"groups": [["gunship", 1], ["interceptor", 2]], "pay": 700, "unlock": 2},
]
const SIMS := {"drones": 0, "interceptors": 1, "gunship": 2}   # LOWLIGHT_FIGHT names
const MAX_BOGEYS := 8
const SPAWN_RANGE := 700.0     # m from a contract's marker at which its machines appear
const FLEE_RANGE := 1100.0     # m from it at which a fight in progress counts as abandoned (reachable inside the airspace)
const SPAWN_SPREAD := 90.0     # m between machines at the start
const SIM_AHEAD := 520.0       # m ahead of the player an instant fight starts
const QUEUE_ALT := 60.0        # m: queued practice targets wait until the player flies this high
const PICK_RANGE := 1400.0     # m: farther machines are not picked as targets
const ASSIST_CONE := 0.07      # rad: the gun's rounds bend toward a target this close to the pipper
const ASSIST_SHARE := 0.6      # how far they bend (pad only)
const SHIELD_DELAY := 4.0      # s after a hit before the shield refills...
const SHIELD_RATE := 6.0       # ...at this many points a second
const CRASH_DAMAGE := 1.5      # hull per m/s of a crash beyond the safe touch
const TOW_FEE := 60
const REPAIR := 1              # cr per hull point mended on a pad
const PAD_REACH := 7.0         # m from a pad's centre that counts as landed on it
const TOWER_CELL := 32.0       # m cells of the tower grid the machines steer by
const TOWER_MARGIN := 14.0     # m kept clear of a tower's walls
const SPLASH_TIME := 2.0       # s the kill tick stays on the HUD
const HIT_FLASH := 0.25

## The player craft's armour, separate per aircraft.
class Airframe:
	var car
	var mount
	var hull := 100.0
	var hull_max := 100.0
	var shield := 0.0
	var shield_max := 0.0
	var calm := 99.0           # seconds since the last hit
	var flash := 0.0           # HUD hit flash, seconds left
	var down := false          # disabled, falling, waiting for the tow
	var on_pad := false        # rearmed on this landing already

var w                          # the world
var weapons: Node3D
var bogeys: Array = []
var anchor := Vector3.ZERO     # centre of the fight in progress
var live := false              # an encounter's machines are in the air
var from_contract := false
var pursuit := false            # the machines up are the Law's, sent by heat.gd
var queued := ""               # practice targets asked for on the phone, waiting for the player to fly (`queue`)
var target: Node3D             # the player's selected target
var lock := 0.0                # seconds the target has sat in the missile cone
var locked := false
var splash := ""               # "SPLASH  DRONE" for SPLASH_TIME after a kill
var splash_clock := 0.0
var crashes := 0               # machines that flew into something (should stay 0)
var offer := {}                # the combat contract on JOBS
var beam: Node3D               # marker over an accepted contract's area
var rng := RandomNumberGenerator.new()
var _frames := {}              # car -> Airframe
var _meshes := {}              # bogey kind -> ArrayMesh
var _towers := {}              # Vector2i cell -> Array[AABB], inflated by TOWER_MARGIN
var _exclude: Array[RID] = []
var _seed := 1
var _smoke := 0.0
var busy_usec := 0             # script time in this node and the machines' flying, for profiling


func setup(world) -> void:
	w = world
	rng.seed = 7070
	weapons = Weapons.new()
	add_child(weapons)
	weapons.setup(w)
	weapons.exclude = _exclude
	for kind in Bogey.BOGEYS:
		_meshes[kind] = Bogey.make_mesh(w, rng, kind)
	for t in w.island.towers:
		var box: AABB = (t["box"] as AABB).grow(TOWER_MARGIN)
		for i in range(floori(box.position.x / TOWER_CELL), floori(box.end.x / TOWER_CELL) + 1):
			for j in range(floori(box.position.z / TOWER_CELL), floori(box.end.z / TOWER_CELL) + 1):
				var key := Vector2i(i, j)
				if not _towers.has(key):
					_towers[key] = []
				_towers[key].append(box)
	beam = w.box(Vector3.ZERO, Vector3(1.2, 300.0, 1.2),
		w.mat(w.Tex.noise(rng, Color(1.0, 0.25, 0.6)), Vector2.ONE, Color.WHITE, 1.0), false, self, 40.0)
	beam.visible = false
	make_offer()
	_show_beam()


# --- the player's side ---------------------------------------------------------------------

## The armour and weapons of an aircraft, made the first time it is flown.
func airframe(car) -> Airframe:
	if _frames.has(car):
		return _frames[car]
	var a := Airframe.new()
	a.car = car
	var armour: Dictionary = car.spec.get("armour", {"hull": 100.0, "shield": 0.0})
	a.hull_max = armour["hull"]
	a.hull = clampf(float(Game.hulls.get(str(car.spec["name"]), a.hull_max)), 1.0, a.hull_max)   # damage is saved
	a.shield_max = armour["shield"]
	a.shield = a.shield_max
	a.mount = weapons.make_mount(car, car.spec.get("muzzle", Vector3(0, 0.5, 2.5)), car.spec.get("weapons", {}), 0)
	car.jet.crashed.connect(func(impact: float) -> void: _crash(a, impact))
	car.jet.grounded.connect(func() -> void: _tow(a))
	_frames[car] = a
	return a


## The aircraft the player is flying, if it is in the air and in the fight; else null.
func player_craft():
	var p = w.player
	if p == null or p.vehicle == null or not p.vehicle.flyer:
		return null
	var a := airframe(p.vehicle)
	if a.down or p.vehicle.is_on_floor():
		return null
	return p.vehicle


## Where the player's craft points: the nose in JET mode, the body (with its small tilt) in HOVER.
func player_nose() -> Vector3:
	var car = w.player.vehicle if w.player != null else null
	if car == null:
		return Vector3.FORWARD
	return (car.shell.global_transform.basis.z as Vector3).normalized()


## True where the player's weapons may fire: airborne in an aircraft, not disabled, outdoors.
func armed() -> bool:
	var car = player_craft()
	return car != null and not w.indoors(car.global_position) and not Game.paused


func ray_exclude() -> Array[RID]:
	return _exclude


## The inflated tower box holding `p`, or null.
func tower_at(p: Vector3) -> Variant:
	var key := Vector2i(floori(p.x / TOWER_CELL), floori(p.z / TOWER_CELL))
	if not _towers.has(key):
		return null
	for box in _towers[key]:
		if (box as AABB).has_point(p):
			return box
	return null


func _physics_process(delta: float) -> void:
	if Game.paused:
		return
	var started := Time.get_ticks_usec()
	_tick(delta)
	busy_usec += Time.get_ticks_usec() - started


func _tick(delta: float) -> void:
	var car = w.player.vehicle if w.player != null else null
	_exclude.clear()
	if w.player != null:
		_exclude.append(w.player.get_rid())   # rounds fired on foot (foot.gd) leave from inside the body
	if car != null:
		_exclude.append(car.get_rid())
	_refresh_targets(car)
	splash_clock = maxf(0.0, splash_clock - delta)
	if car != null and car.flyer:
		var a := airframe(car)
		_recover(a, delta)
		_smoke -= delta
		if a.down and _smoke <= 0.0:
			_smoke = 0.08     # a disabled craft trails thick smoke
			weapons.puff(car.global_position, 2.0, Vector2.ZERO, Color(0.1, 0.1, 0.1), 0.9, 1.4)
		elif armed():
			_aim(car, delta)
			_trigger(car, a)
		else:
			lock = 0.0
			locked = false
		_landed(a)
		if car.jet.boosting:
			weapons.glow_now(car.global_transform * Vector3(0, 0.6, -3.0), 0.9, Color(0.5, 0.8, 1.0, 1.2))
	_contract()
	_spawn_queued()


func _refresh_targets(car) -> void:
	var list: Array = []
	if car != null and car.flyer:
		var a := airframe(car)
		if not a.down:
			list.append({"node": car, "team": 0, "radius": 2.2, "hit": func(d: float, at: Vector3, how: String, _m) -> void: _player_hit(a, d, at, how)})
	for b in bogeys:
		list.append({"node": b, "team": 1, "radius": b.radius, "hit": b.take_hit})
	if w.strays != null:   # street-level machines, for the guns carried on foot
		for s in w.strays.list:
			list.append({"node": s, "team": 1, "radius": s.radius, "hit": s.take_hit, "street": true})
	if w.get("enemies") != null:   # people: armed enemies, street people near the player, the player on foot
		list.append_array(w.enemies.targets())
	weapons.targets = list


## Target picking and lock-on.
func _aim(car, delta: float) -> void:
	if Input.is_action_just_pressed("next_target"):
		_cycle()
	if target == null or not is_instance_valid(target) or not target.alive:
		target = _best_target()
		lock = 0.0
	locked = false
	if target == null:
		lock = 0.0
		return
	var spec: Dictionary = weapons.WEAPONS["missile"]
	var to: Vector3 = target.global_position - car.global_position
	var off := player_nose().angle_to(to)
	if to.length() < float(spec["lock_range"]) and off < float(spec["lock_cone"]):
		lock = minf(lock + delta, float(spec["lock_time"]))
	else:
		lock = maxf(0.0, lock - delta * 2.0)
	locked = lock >= float(spec["lock_time"])


## Nearest to the nose, weighing angle over distance.
func _best_target() -> Node3D:
	var best: Node3D = null
	var score := INF
	var car = w.player.vehicle
	for b in bogeys:
		var to: Vector3 = b.global_position - car.global_position
		if to.length() > PICK_RANGE:
			continue
		var s := player_nose().angle_to(to) + to.length() / PICK_RANGE * 0.5
		if s < score:
			score = s
			best = b
	return best


func _cycle() -> void:
	if bogeys.is_empty():
		return
	var i := bogeys.find(target)
	target = bogeys[(i + 1) % bogeys.size()]
	lock = 0.0


func _trigger(car, a: Airframe) -> void:
	var nose := player_nose()
	if Input.is_action_pressed("fire_gun"):
		var aim := nose
		var lead := lead_point()
		if Game.using_pad and lead != Vector3.INF:
			var to_lead: Vector3 = (lead - a.mount.origin()).normalized()
			if nose.angle_to(to_lead) < ASSIST_CONE:
				aim = nose.slerp(to_lead, ASSIST_SHARE)
		weapons.fire(a.mount, "cannon", aim)
	if Input.is_action_just_pressed("fire_missile"):
		if weapons.fire(a.mount, "missile", nose, target if locked else null):
			pass
		elif not a.mount.has("missile"):
			Game.message.emit("Missiles spent. Land on a pad to rearm.")
	if Input.is_action_just_pressed("flares"):
		weapons.fire(a.mount, "flare", nose)


## Where to put the nose so the cannon's rounds meet the selected target; INF without one.
func lead_point() -> Vector3:
	var car = w.player.vehicle if w.player != null else null
	if car == null or target == null or not is_instance_valid(target):
		return Vector3.INF
	var a := airframe(car)
	var from: Vector3 = a.mount.origin()
	var round_speed: float = float(weapons.WEAPONS["cannon"]["speed"]) + maxf(a.mount.velocity.length(), 0.0)
	var p: Vector3 = target.global_position
	for i in 2:
		p = target.global_position + (target.velocity as Vector3) * (from.distance_to(p) / round_speed)
	return p


func _player_hit(a: Airframe, damage: float, at: Vector3, _how: String) -> void:
	if Game.cheats["armour"]:
		weapons.spark(at, Color(0.5, 0.8, 1.0))
		return
	a.calm = 0.0
	a.flash = HIT_FLASH
	var soak := minf(a.shield, damage)
	a.shield -= soak
	a.hull -= damage - soak
	_note(a)
	weapons.spark(at, Color(0.5, 0.8, 1.0) if soak > 0.0 else Color(1.0, 0.6, 0.3))
	if a.hull <= 0.0 and not a.down:
		_disable(a)


func _crash(a: Airframe, impact: float) -> void:
	if a.down or Game.cheats["armour"]:
		return
	var damage: float = (impact - float(a.car.jet.CRASH_SPEED)) * CRASH_DAMAGE
	a.hull -= damage
	_note(a)
	a.flash = HIT_FLASH
	a.calm = 0.0
	Game.message.emit("Hard impact. Hull %d%%" % int(maxf(a.hull, 0.0) / a.hull_max * 100.0))
	if a.hull <= 0.0:
		_disable(a)


## Keeps an aircraft's hull in the save (`Game.hulls`, by vehicle name), so damage outlasts a reload.
func _note(a: Airframe) -> void:
	Game.hulls[str(a.car.spec["name"])] = maxf(a.hull, 0.0)


func _disable(a: Airframe) -> void:
	a.hull = 0.0
	a.down = true
	a.car.jet.disable()
	lock = 0.0
	locked = false
	Game.message.emit("Hull breached. Systems down.")


## After the fall: towed to the penthouse pad, repaired and rearmed, for a fee.
func _tow(a: Airframe) -> void:
	if not a.down:
		return
	a.down = false
	var car = a.car
	car.jet.reset_hover()
	car.global_position = w.APT + Vector3(12.5, 0.1, 0.0)
	car.rotation = Vector3(0.0, PI / 2.0, 0.0)
	car.velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	var fee := TOW_FEE + int(a.hull_max) * REPAIR
	Game.charge(fee)
	a.hull = a.hull_max
	_note(a)
	a.shield = a.shield_max
	weapons.refill(a.mount)
	if live:
		if from_contract and Game.sortie >= 0:
			Game.fail_sortie("craft disabled")
		end_encounter()
	Game.message.emit("Towed home and patched up. -%d cr" % fee)


func _recover(a: Airframe, delta: float) -> void:
	a.calm += delta
	a.flash = maxf(0.0, a.flash - delta)
	if a.calm > SHIELD_DELAY and not a.down:
		a.shield = minf(a.shield_max, a.shield + SHIELD_RATE * delta)


## Landed and stopped on the home pad or a tower pad: rearm free, mend the hull for credits.
func _landed(a: Airframe) -> void:
	var car = a.car
	if not car.can_exit():
		a.on_pad = false
		return
	if a.on_pad or not _near_pad(car.global_position):
		return
	a.on_pad = true
	weapons.refill(a.mount)
	var hurt := int(ceil(a.hull_max - a.hull))
	if hurt > 0:
		var mend := mini(hurt, Game.credits / maxi(REPAIR, 1))
		Game.credits -= mend * REPAIR
		a.hull += mend
		_note(a)
		Game.save_game()
		Game.message.emit("Rearmed. Hull mended %d. -%d cr" % [mend, mend * REPAIR])
	else:
		Game.message.emit("Rearmed.")


func _near_pad(p: Vector3) -> bool:
	if p.distance_to(w.APT + Vector3(12.5, 0.0, 0.0)) < PAD_REACH:
		return true
	for pad in w.island.upper.pads:
		if p.distance_to(pad["pos"]) < PAD_REACH:
			return true
	return false


# --- encounters ------------------------------------------------------------------------------

## Puts an encounter's machines in the air round `centre`, facing `facing`.
func spawn(groups: Array, centre: Vector3, facing: Vector3) -> void:
	end_encounter()
	anchor = centre
	live = true
	var flat := Vector3(facing.x, 0.0, facing.z).normalized()
	var side := flat.cross(Vector3.UP)
	var n := 0
	for g in groups:
		for i in int(g[1]):
			if bogeys.size() >= MAX_BOGEYS:
				break
			var b := Bogey.new()
			add_child(b)
			var at := centre + side * (float(n) - 2.0) * SPAWN_SPREAD * 0.5 + Vector3(0, rng.randf_range(-15.0, 15.0), 0) \
				- flat * float(n % 2) * SPAWN_SPREAD * 0.4
			_seed += 1
			b.setup(self, g[0], _meshes[g[0]], at, facing, centre, _seed)
			bogeys.append(b)
			n += 1
	target = null


## Every aircraft the player has flown: full hull and shield, full racks, cool guns (the
## phone's cheats call this when one is switched on).
func service_all() -> void:
	for car in _frames:
		var a: Airframe = _frames[car]
		if a.down:
			continue
		a.hull = a.hull_max
		a.shield = a.shield_max
		weapons.refill(a.mount)


## Practice targets on request (the phone's cheats): `what` is a SIMS name, or "" for none.
## They appear ahead of the player's aircraft once it is flying above QUEUE_ALT, in whichever
## mode it is in; "" also clears a practice fight in progress (never a contract's).
func queue(what: String) -> void:
	queued = what
	if what == "" and live and not from_contract:
		end_encounter()


func _spawn_queued() -> void:
	var car = player_craft()
	if queued == "" or live or car == null or Game.sortie >= 0 or car.global_position.y < QUEUE_ALT:
		return
	var nose := player_nose()
	nose = Vector3(nose.x, 0.0, nose.z).normalized()
	from_contract = false
	spawn(ENCOUNTERS[SIMS[queued]]["groups"], car.global_position + nose * SIM_AHEAD, -nose)
	Game.message.emit("Practice targets ahead: %s." % queued)
	queued = ""


## The test and fun hook: an encounter (a SIMS name, or a number for a mixed swarm of that many)
## spawned ahead of the player's craft, which is put in JET mode.
func instant(what: String) -> void:
	var car = w.player.vehicle
	if car == null or not car.flyer:
		return
	var groups: Array
	if SIMS.has(what):
		groups = ENCOUNTERS[SIMS[what]]["groups"]
	else:
		var count := clampi(int(what), 1, MAX_BOGEYS)
		groups = [["interceptor", count / 2], ["drone", count - count / 2]]
	var nose: Vector3 = car.global_transform.basis.z
	car.jet.to_jet()
	from_contract = false
	spawn(groups, car.global_position + nose * SIM_AHEAD, -nose)


func bogey_down(b, crashed: bool) -> void:
	if not b.alive:
		return
	if crashed:
		crashes += 1
	weapons.explode(b.global_position, b.velocity, b.radius, b.spec["pieces"])
	bogeys.erase(b)
	if target == b:
		target = null
		lock = 0.0
	b.remove()
	Game.kills += 1
	if pursuit:
		Game.add_heat("law", 0.5)   # shooting down the Law's machines
	splash = "SPLASH  %s" % str(b.spec["label"])
	splash_clock = SPLASH_TIME
	if bogeys.is_empty() and live:
		live = false
		if from_contract and Game.sortie >= 0:
			Game.win_sortie()
			make_offer()
		elif pursuit:
			pursuit = false
			Game.message.emit("That wave is down. More will come while the heat is on.")
		else:
			Game.message.emit("All targets down.")


func end_encounter() -> void:
	pursuit = false
	for b in bogeys:
		b.remove()
	bogeys.clear()
	live = false
	target = null
	lock = 0.0
	locked = false


# --- the contract ------------------------------------------------------------------------------

## Picks the combat contract on offer: one of the encounters unlocked by contracts won so far.
func make_offer() -> void:
	var open: Array = []
	for i in ENCOUNTERS.size():
		if int(ENCOUNTERS[i]["unlock"]) <= Game.sorties_won:
			open.append(i)
	var i: int = open[rng.randi() % open.size()]
	var e: Dictionary = ENCOUNTERS[i]
	offer = {"index": i, "title": e["title"], "brief": e["brief"], "where": e["where"],
		"pay": int(float(e["pay"]) * Game.pay_scale()), "groups": e["groups"]}


func accept_offer() -> bool:
	if Game.sortie >= 0 or offer.is_empty():
		return false
	Game.take_sortie(offer["index"], offer["pay"])
	_show_beam()
	Game.message.emit("%s: %s. Fly an aircraft to the marker. Pays %d cr." % [offer["title"], offer["brief"], offer["pay"]])
	return true


func _show_beam() -> void:
	beam.visible = Game.sortie >= 0 and not live
	if beam.visible:
		var at: Vector3 = ENCOUNTERS[Game.sortie]["where"]
		beam.position = Vector3(at.x, 150.0, at.z)


## Spawns an accepted contract's machines when the player flies near; fails it if they flee.
func _contract() -> void:
	if Game.sortie < 0:
		beam.visible = false
		if live and from_contract:
			end_encounter()     # the contract was dropped overnight
		return
	var e: Dictionary = ENCOUNTERS[Game.sortie]
	var where: Vector3 = e["where"]
	var car = player_craft()
	if not live:
		_show_beam()
		if car != null and car.global_position.distance_to(where) < SPAWN_RANGE:
			from_contract = true
			var facing: Vector3 = (car.global_position - where)
			facing.y = 0.0
			spawn(e["groups"], where, facing.normalized())
			beam.visible = false
			Game.message.emit("Contacts. Weapons free.")
		return
	if from_contract and w.player.global_position.distance_to(anchor) > FLEE_RANGE:
		Game.fail_sortie("left the area")
		end_encounter()


## HUD line for an accepted contract.
func hint(player: Node3D) -> String:
	if Game.sortie < 0:
		return ""
	var e: Dictionary = ENCOUNTERS[Game.sortie]
	if live:
		return "%s  %d CONTACTS" % [e["title"], bogeys.size()]
	var where: Vector3 = e["where"]
	return "%s > %s  %dm" % [e["title"], e["brief"].to_upper(), int(Vector2(where.x - player.global_position.x, where.z - player.global_position.z).length())]


## Live missiles chasing the player's craft, and the strongest lock any machine has on it (0..1).
func warnings() -> Vector2:
	var car = player_craft()
	if car == null:
		return Vector2.ZERO
	var most := 0.0
	for b in bogeys:
		most = maxf(most, b.lock / float(weapons.WEAPONS["seeker"]["lock_time"]))
	return Vector2(weapons.incoming(car), most)
