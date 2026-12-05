extends Node
## Heat and pursuit, first pass (GAMEPLAY.md "Heat"): `world.heat`. The numbers live in `Game.heat` (law, street: 0..5,
## saved); this node watches for crimes, spawns pursuit and decides when the heat may cool.
##
## Crimes so far (more come with human enemies and ground pursuit):
## - guns fired on foot in the open outside a sanctioned fight (no pest contract or practice drones live): Law,
##   SHOT_HEAT a shot, at most up to 2 from shooting alone;
## - hot cargo (a contract flavour whose side is the Street) carried in the open: every SCAN_EVERY game minutes a patrol
##   drone may scan it (SCAN_CHANCE): Law +1;
## - bagging evidence for the Law (contracts.gd "evidence"): Street +1 on delivery (Game.deliver_parcel).
## Pursuit: Law heat 2+ while flying above PURSUIT_ALT brings the Law's machines (combat.gd `spawn`, `pursuit` flag;
## downing one is Law +0.5). Driving a ground vehicle (5 Dec 2026), Law 2+ brings the corps' driverless patrol cars
## (patrol.gd, `patrol`) and nobody on foot from either side. On foot, Law 2+ brings cops on foot and
## Street 2+ brings CLINKER gangers (enemies.gd `spawn_squad`, out of sight 26-44 m off): up to GROUND_SQUAD[level]
## alive per side, topped up every GROUND_GAP s; under heat 1 that side's people leave. Hurting street people, killing
## cops (Law) and killing Clinkers (Street) are enemies.gd's crimes.
## Cooling: Game._process cools it unless `seen`; indoors (world.indoors, a bought home, a story interior) it cools
## HIDE_MULT times faster. Sleeping halves it; going to bed at Law 3+ brings a raid (Game.sleep). Paying it off: the
## phone's BANK app (FINES / TRIBUTE).

const SHOT_HEAT := 0.12
const SHOT_CAP := 2.0
const SCAN_EVERY := 30.0         # game minutes between patrol scans of hot cargo
const SCAN_CHANCE := 0.3
const PURSUIT_ALT := 35.0        # m: above this the Law's air units come for you
const PURSUIT_GAP := 45.0        # real seconds between waves
## Waves by Law heat level: [bogey kind, count] groups (bogey.gd BOGEYS).
const WAVES := {
	2: [["drone", 2]],
	3: [["drone", 2], ["interceptor", 1]],
	4: [["interceptor", 3]],
	5: [["interceptor", 3], ["gunship", 1]],
}

var w: Node3D
var patrol: Node3D              # patrol.gd: the BAILIFF units
var rng := RandomNumberGenerator.new()
var _scan_clock := 0.0
var _wave_clock := 0.0
var _ground_clock := {"law": 4.0, "street": 4.0}
const GROUND_GAP := 22.0         # s between ground squads per side
const GROUND_SQUAD := {2: 2, 3: 3, 4: 4, 5: 6}   # heat level -> how many of that side at most


func setup(world: Node3D) -> void:
	w = world
	rng.seed = 51120261
	patrol = Patrol.new()
	patrol.name = "Patrol"
	w.add_child(patrol)
	patrol.setup(w)
	Game.reprinted.connect(func(_c = "", _l = 0) -> void: patrol.clear())
	if w.combat != null and w.combat.get("weapons") != null:
		w.combat.weapons.fired.connect(_on_fired)


func _on_fired(_name: String, at: Vector3, team: int) -> void:
	if team != 0 or w.player == null or w.player.vehicle != null:
		return
	if Game.pest >= 0 or (w.strays != null and bool(w.strays.get("live"))):
		return   # a sanctioned fight
	if w.get("enemies") != null and w.enemies.live():
		return   # shooting back (enemies.gd counts what he hits)
	if w.indoors(at):
		return
	if float(Game.heat["law"]) < SHOT_CAP:
		Game.add_heat("law", minf(SHOT_HEAT, SHOT_CAP - float(Game.heat["law"])))


func _process(delta: float) -> void:
	if Game.paused or w == null or w.player == null:
		return
	var p: Vector3 = w.player.global_position
	var inside: bool = w.indoors(p) or p.x > 3000.0   # bought homes and story interiors stand far off the island
	Game.heat_hiding = inside
	Game.heat_seen = (w.combat != null and w.combat.live and bool(w.combat.get("pursuit"))) or (w.get("enemies") != null and w.enemies.hunting()) \
			or patrol.seeing()
	# Hot cargo in the open.
	if Game.has_parcel and not inside and Contracts.side_of(Game.parcel_flavour) == "street":
		_scan_clock += delta * Game.MINUTES_PER_SECOND
		if _scan_clock >= SCAN_EVERY:
			_scan_clock = 0.0
			if rng.randf() < SCAN_CHANCE:
				Game.message.emit("A patrol drone scanned your cargo.")
				Game.add_heat("law", 1.0)
	else:
		_scan_clock = 0.0
	_pursue(delta)
	_ground(delta, inside)
	_patrol(delta, inside)


## True while he drives a ground vehicle on its wheels (not an aircraft, a boat or a road car in HOVER).
func driving() -> bool:
	var car = w.player.vehicle if w.player != null else null
	return car != null and not car.flyer and car.get("boat") != true and car.get("hovering") != true


## The patrol cars: UNITS[level] at Law 2+, no new ones at Law 1, home under 1.
func _patrol(delta: float, inside: bool) -> void:
	var level := Game.heat_level("law")
	var want := 0
	if level >= 2:
		want = int(Patrol.UNITS[mini(level, 5)])
	elif level == 1:
		want = patrol.chasing()
	patrol.tick(delta, want, driving() and not inside and Game.health > 0.0)


## Ground pursuit: people on foot come for him while he is on the ground (on foot or driving) and outdoors.
func _ground(delta: float, inside: bool) -> void:
	var en = w.get("enemies")
	if en == null or w.player == null:
		return
	var car = w.player.vehicle
	var low: bool = car == null or not car.flyer or car.global_position.y < PURSUIT_ALT
	for side in ["law", "street"]:
		var level := Game.heat_level(side)
		if level < 1 and en.alive_count(side, true) > 0 and not en.hunting():
			en.clear(side, true)
			Game.message.emit("The Law loses interest." if side == "law" else "The Clinkers lose interest.")
		_ground_clock[side] = maxf(0.0, float(_ground_clock[side]) - delta)
		if level < 2 or inside or not low or driving() or float(_ground_clock[side]) > 0.0 or Game.health <= 0.0:
			continue
		var want: int = GROUND_SQUAD[mini(level, 5)]
		var have: int = en.alive_count(side)
		if have >= want:
			continue
		_ground_clock[side] = GROUND_GAP
		var came: int = en.spawn_squad(side, mini(want - have, 3), w.player.global_position, false, true)
		if came > 0:
			Game.message.emit(("Law on foot closing in. Heat %d." if side == "law" else "Clinker crew coming for you. Heat %d.") % level)


func _pursue(delta: float) -> void:
	_wave_clock = maxf(0.0, _wave_clock - delta)
	var combat = w.combat
	if combat == null:
		return
	var level := Game.heat_level("law")
	if combat.live and bool(combat.get("pursuit")):
		if level < 1:   # they lost you
			combat.end_encounter()
			combat.pursuit = false
			Game.message.emit("The Law's machines peel away.")
		return
	if combat.live or level < 2 or _wave_clock > 0.0 or Game.sortie >= 0:
		return
	var car = combat.player_craft()
	if car == null or car.global_position.y < PURSUIT_ALT:
		return
	var nose: Vector3 = combat.player_nose()
	nose = Vector3(nose.x, 0.0, nose.z).normalized()
	combat.from_contract = false
	combat.spawn(WAVES[mini(level, 5)], car.global_position - nose * 320.0 + Vector3(0, 20, 0), nose)
	combat.pursuit = true
	_wave_clock = PURSUIT_GAP
	Game.message.emit("Law air units inbound. Heat %d." % level)


const Contracts := preload("res://scripts/contracts.gd")
const Patrol := preload("res://scripts/patrol.gd")
