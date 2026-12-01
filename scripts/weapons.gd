extends Node3D
## Every weapon in the game and everything they throw: tracer rounds, homing missiles, decoy
## flares, sparks, explosions, smoke and falling wreckage. One node (combat.gd makes it), all
## drawn from a few pooled MultiMeshes written once a tick, so a fight costs a handful of draw
## calls whatever is in the air.
##
## Weapons are carried by mounts (`make_mount`): an owner node, a muzzle offset in the owner's
## frame, a team and a loadout (weapon name -> rounds, -1 for no limit). Nothing here is tied
## to aircraft: a ground vehicle or the player could carry a mount the same way. Add a weapon
## by adding an entry to WEAPONS with one of the kinds:
##   gun     straight tracer rounds: damage, rate (rounds/s), speed, range, spread (rad),
##           heat (per round, 0 for none; the gun jams at 1 until it cools to UNJAM), colour;
##           optional pellets (rounds thrown per shot, for a scattergun; one round of ammo)
##   missile homing: damage, speed, accel, turn (rad/s), fuel (s), proximity (m), seek_cone (rad:
##           a target that gets further off the missile's nose than this is lost), lock_time,
##           lock_cone (rad), lock_range (m) for whoever aims it (combat.gd), rate
##   decoy   flares: count per press, life, spoof (chance each missile chasing the owner goes
##           for one), rate
## What can be hit is the `targets` list combat.gd keeps: {"node", "team", "radius",
## "hit": Callable(damage, at, kind, mount)}, plus "tall" (m) for a standing body (a capsule) and "flesh"
## (it bleeds: no spark). Rounds stop with a spark on anything solid in the world and damage nothing there;
## people (enemies.gd: enemies, street people, the player on foot) are targets only through that list.

signal exploded(at: Vector3, scale: float)   # every blast, wherever it is (sfx.gd listens)
signal fired(name: String, at: Vector3, team: int)   # a weapon went off at its muzzle (sfx.gd)
signal round_stopped(at: Vector3, machine: bool)   # a round stopped: on a target, or on the world (sfx.gd)

const Tex := preload("res://scripts/textures.gd")
const Steam := preload("res://scripts/vfx_steam.gd")
const GLOW_SHADER := preload("res://shaders/vfx_glow.gdshader")
const STREAK_SHADER := preload("res://shaders/vfx_streak.gdshader")
const PUFF_SHADER := preload("res://shaders/vfx_puff.gdshader")

const WEAPONS := {
	# The player's craft.
	"cannon": {"kind": "gun", "damage": 6.0, "rate": 14.0, "speed": 460.0, "range": 750.0, "spread": 0.006,
		"heat": 0.026, "colour": Color(1.0, 0.82, 0.35), "length": 9.0, "width": 0.16},
	"missile": {"kind": "missile", "damage": 60.0, "speed": 150.0, "accel": 70.0, "turn": 2.4, "fuel": 5.0,
		"proximity": 5.0, "seek_cone": 0.9, "lock_time": 1.2, "lock_cone": 0.26, "lock_range": 850.0, "rate": 1.6},
	"flare": {"kind": "decoy", "count": 3, "life": 2.6, "spoof": 0.8, "rate": 1.2},
	# Hostile machines (bogey.gd).
	"pulse": {"kind": "gun", "damage": 2.5, "rate": 5.0, "speed": 300.0, "range": 520.0, "spread": 0.03,
		"heat": 0.0, "colour": Color(1.0, 0.3, 0.75), "length": 6.0, "width": 0.2},
	"repeater": {"kind": "gun", "damage": 3.5, "rate": 8.0, "speed": 380.0, "range": 600.0, "spread": 0.022,
		"heat": 0.0, "colour": Color(1.0, 0.36, 0.28), "length": 8.0, "width": 0.16},
	"turret": {"kind": "gun", "damage": 4.0, "rate": 2.0, "speed": 260.0, "range": 650.0, "spread": 0.04,
		"heat": 0.0, "colour": Color(1.0, 0.55, 0.2), "length": 7.0, "width": 0.24},
	"seeker": {"kind": "missile", "damage": 30.0, "speed": 120.0, "accel": 50.0, "turn": 1.7, "fuel": 5.0,
		"proximity": 5.0, "seek_cone": 0.9, "lock_time": 2.2, "lock_cone": 0.3, "lock_range": 650.0, "rate": 0.2},
	# Guns carried on foot (foot.gd; handling and prices are in its GUNS table under the same ids).
	"wren": {"kind": "gun", "damage": 9.0, "rate": 5.0, "speed": 240.0, "range": 90.0, "spread": 0.012,
		"heat": 0.0, "colour": Color(0.45, 0.95, 1.0), "length": 2.2, "width": 0.05},
	"maul": {"kind": "gun", "damage": 18.0, "rate": 2.2, "speed": 260.0, "range": 110.0, "spread": 0.01,
		"heat": 0.0, "colour": Color(1.0, 0.62, 0.3), "length": 2.4, "width": 0.06},
	"tithe": {"kind": "gun", "damage": 26.0, "rate": 1.6, "speed": 280.0, "range": 120.0, "spread": 0.008,
		"heat": 0.0, "colour": Color(1.0, 0.9, 0.55), "length": 2.6, "width": 0.065},
	"moth": {"kind": "gun", "damage": 5.0, "rate": 13.0, "speed": 220.0, "range": 70.0, "spread": 0.035,
		"heat": 0.0, "colour": Color(1.0, 0.8, 0.35), "length": 1.8, "width": 0.045},
	"cinder": {"kind": "gun", "damage": 6.0, "rate": 15.0, "speed": 260.0, "range": 95.0, "spread": 0.025,
		"heat": 0.0, "colour": Color(0.4, 0.75, 1.0), "length": 2.0, "width": 0.045},
	"brace": {"kind": "gun", "damage": 9.0, "rate": 3.0, "speed": 190.0, "range": 30.0, "spread": 0.09,
		"heat": 0.0, "colour": Color(1.0, 0.45, 0.2), "length": 1.3, "width": 0.05, "pellets": 9},
	"bellows": {"kind": "gun", "damage": 6.0, "rate": 1.3, "speed": 200.0, "range": 40.0, "spread": 0.07,
		"heat": 0.0, "colour": Color(1.0, 0.55, 0.25), "length": 1.4, "width": 0.045, "pellets": 7},
	"lantern": {"kind": "gun", "damage": 14.0, "rate": 6.0, "speed": 320.0, "range": 160.0, "spread": 0.008,
		"heat": 0.0, "colour": Color(0.55, 1.0, 0.6), "length": 2.8, "width": 0.05},
	"toll": {"kind": "gun", "damage": 9.0, "rate": 10.0, "speed": 330.0, "range": 180.0, "spread": 0.018,
		"heat": 0.0, "colour": Color(0.75, 1.0, 0.4), "length": 2.6, "width": 0.05},
	"needle": {"kind": "gun", "damage": 70.0, "rate": 0.8, "speed": 520.0, "range": 320.0, "spread": 0.001,
		"heat": 0.0, "colour": Color(1.0, 0.35, 0.85), "length": 5.0, "width": 0.07},
}
const COOL := 0.32             # gun heat lost per second
const UNJAM := 0.4             # a jammed gun fires again once cooled to this
const ROUNDS := 128            # pool sizes
const GLOWS := 160
const PUFFS := 256
const MISSILES := 16
const CHUNKS := 40
const PUFF_WRAP := 60.0        # as vfx_steam.gd: birth times count round this
const TRAIL_EVERY := 0.06      # s between smoke puffs behind a missile
const SPENT_TIME := 1.5        # s a missile out of fuel falls before it burns out
const FLARE_SPEED := 14.0      # m/s flares are thrown out of the craft
const DEBRIS_LIFE := 3.5       # s wreckage falls (or less, if it reaches the ground or sea)
const GRAVITY := 9.8
const EVERYWHERE := AABB(Vector3(-1100, -20, -1100), Vector3(2200, 420, 2200))
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))


class Mount:
	var owner: Node3D          # what carries it
	var muzzle := Vector3.ZERO # where rounds leave, in the owner's frame (nose along +Z)
	var team := 0
	var street := false        # guns carried on foot: their rounds hit only street targets (machines, people; marked "street")
	var spread_mult := 1.0     # the shooter's handling (foot.gd: hip fire, moving, bloom; enemy.gd: skill) times the gun's spread
	var ammo := {}             # weapon name -> rounds left, -1 for no limit
	var full := {}             # the loadout as issued, for refill
	var wait := {}             # weapon name -> seconds until it may fire again
	var heat := 0.0
	var jammed := false
	var velocity := Vector3.ZERO
	var last := Vector3.INF
	var rounds_fired := 0
	var rounds_hit := 0
	var missiles_fired := 0
	var missiles_hit := 0

	func has(name: String) -> bool:
		return ammo.has(name) and int(ammo[name]) != 0

	func origin() -> Vector3:
		return owner.global_transform * muzzle


class Shot:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var life := 0.0            # seconds left before it is spent
	var walled := false        # it ends on something solid (spark there)
	var damage := 0.0
	var team := 0
	var mount: Mount
	var colour := Color.WHITE
	var length := 6.0
	var width := 0.15


class Missile:
	var pos := Vector3.ZERO
	var dir := Vector3.FORWARD
	var speed := 0.0
	var spec := {}
	var target: Node3D         # what it homes on, or null (fired without a lock)
	var decoy: Glow            # a flare that has stolen it
	var fuel := 0.0
	var spent := 0.0
	var team := 0
	var mount: Mount
	var trail := 0.0


class Glow:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var size := 1.0
	var grow := 0.0            # m/s the glow swells (explosions)
	var colour := Color.WHITE
	var life := 0.3
	var age := 0.0
	var fall := 0.0            # share of gravity it feels
	var drag := 0.0            # 1/s
	var smoke := 0.0           # s between smoke puffs it leaves (0 none)
	var smoke_clock := 0.0


class Chunk:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var axis := Vector3.UP
	var angle := 0.0
	var spin := 0.0
	var size := Vector3.ONE
	var life := 0.0
	var smoke_clock := 0.0


var w                          # the world
var targets: Array = []        # set by combat.gd
var exclude: Array[RID] = []   # bodies the world rays look through (targets are hit by radius instead): combat.gd
var mounts: Array[Mount] = []
var shots: Array[Shot] = []
var missiles: Array[Missile] = []
var glows: Array[Glow] = []
var chunks: Array[Chunk] = []
var lit_now: Array = []        # [pos, size, colour] glows for this tick only (engines): `glow_now`
var busy_usec := 0             # time spent in _physics_process, for profiling
var rng := RandomNumberGenerator.new()
var hit_at := Vector3.ZERO     # where the last round to strike a body ("tall" target) met it (`_strike`)
var hit_dir := Vector3.FORWARD # the way the last round to strike anything was flying

var _streak_mm: MultiMesh
var _glow_mm: MultiMesh
var _puff_mm: MultiMesh
var _missile_mm: MultiMesh
var _chunk_mm: MultiMesh
var _puff_mat: ShaderMaterial
var _next_puff := 0
var _puff_death := PackedFloat32Array()
var _clock := 0.0
var _reap := 0.0
var _tpos: Array[Vector3] = []
var _bufs := {}                # MultiMesh -> its whole buffer, rewritten up to the live count each tick


func setup(world) -> void:
	w = world
	rng.seed = 4242
	var streak := ShaderMaterial.new()
	streak.shader = STREAK_SHADER
	streak.set_shader_parameter("fog_color", w.FOG)
	_streak_mm = _pool("Rounds", QuadMesh.new(), ROUNDS, streak, true, false)
	var glow := ShaderMaterial.new()
	glow.shader = GLOW_SHADER
	glow.set_shader_parameter("fog_color", w.FOG)
	_glow_mm = _pool("Glows", QuadMesh.new(), GLOWS, glow, true, true)
	_puff_mat = ShaderMaterial.new()
	_puff_mat.shader = PUFF_SHADER
	Tex.puff(rng)   # the old lumpy puffs: painting them draws from the shared RNG, so it still runs
	_puff_mat.set_shader_parameter("puff_tex", Steam.smoke_tex())
	_puff_mat.set_shader_parameter("fog_color", w.FOG)
	_puff_mat.set_shader_parameter("wrap", PUFF_WRAP)
	_puff_mat.set_shader_parameter("rise", 0.5)
	_puff_mat.set_shader_parameter("size_start", 0.8)
	_puff_mat.set_shader_parameter("size_end", 3.4)
	_puff_mm = Steam.pool(self, "Smoke", QuadMesh.new(), PUFFS, _puff_mat)
	_puff_death.resize(PUFFS)
	var body := BoxMesh.new()
	body.size = Vector3(0.22, 0.22, 1.4)
	var metal: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.75, 0.76, 0.8), 0.04))
	metal.set_shader_parameter("ambient", Vector3(0.5, 0.5, 0.55))
	_missile_mm = _pool("Missiles", body, MISSILES, metal, false, false)
	var burnt: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.12, 0.11, 0.11), 0.08))
	burnt.set_shader_parameter("ambient", Vector3(0.35, 0.3, 0.3))
	_chunk_mm = _pool("Wreckage", BoxMesh.new(), CHUNKS, burnt, false, false)


func _pool(title: String, mesh: Mesh, count: int, material: Material, colours: bool, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colours
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var stride := 12 + (4 if colours else 0) + (4 if custom else 0)
	var buf := PackedFloat32Array()
	buf.resize(count * stride)
	_bufs[mm] = buf
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.material_override = material
	node.custom_aabb = EVERYWHERE
	add_child(node)
	return mm


# --- mounts --------------------------------------------------------------------------------

func make_mount(owner: Node3D, muzzle: Vector3, loadout: Dictionary, team: int) -> Mount:
	var m := Mount.new()
	m.owner = owner
	m.muzzle = muzzle
	m.team = team
	m.full = loadout.duplicate()
	m.ammo = loadout.duplicate()
	for name in loadout:
		m.wait[name] = 0.0
	mounts.append(m)
	return m


func drop_mount(m: Mount) -> void:
	mounts.erase(m)


func refill(m: Mount) -> void:
	m.ammo = m.full.duplicate()
	m.heat = 0.0
	m.jammed = false


## Fires one of the mount's weapons if it is ready and has rounds. `aim` is the direction to
## fire in; a missile homes on `target` (null: it flies straight).
func fire(m: Mount, name: String, aim: Vector3, target: Node3D = null) -> bool:
	if not m.has(name) or float(m.wait.get(name, 0.0)) > 0.0:
		return false
	var spec: Dictionary = WEAPONS[name]
	var free: bool = m.team == 0 and Game.cheats["ammo"]   # the player's, with the ammo cheat on
	match spec["kind"]:
		"gun":
			if m.jammed:
				return false
			for i in int(spec.get("pellets", 1)):
				_round(m, spec, aim)
			if not free:
				m.heat += float(spec["heat"])
			if m.heat >= 1.0:
				m.jammed = true
		"missile":
			_launch(m, spec, aim, target)
		"decoy":
			_flares(m, spec)
	m.wait[name] = 1.0 / float(spec["rate"])
	fired.emit(name, m.origin(), m.team)
	if int(m.ammo[name]) > 0 and not free:
		m.ammo[name] = int(m.ammo[name]) - 1
	return true


## How many missiles are chasing `node` (not counting ones a flare has stolen).
func incoming(node: Node3D) -> int:
	var n := 0
	for ms in missiles:
		if ms.target == node and ms.decoy == null and ms.fuel > 0.0:
			n += 1
	return n


func _round(m: Mount, spec: Dictionary, aim: Vector3) -> void:
	var s := Shot.new()
	var spread: float = float(spec["spread"]) * m.spread_mult
	var dir := aim.normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	dir = dir.rotated(side, rng.randf_range(-spread, spread)).rotated(dir, rng.randf_range(0.0, TAU))
	s.pos = m.origin()
	var speed: float = float(spec["speed"]) + maxf(m.velocity.dot(dir), 0.0)
	s.vel = dir * speed
	var reach: float = spec["range"]
	# Rounds fly straight, so one look along the whole path says where they would stop.
	var query := PhysicsRayQueryParameters3D.create(s.pos, s.pos + dir * reach)
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		reach = s.pos.distance_to(hit.position)
		s.walled = true
	s.life = reach / speed
	s.damage = spec["damage"]
	s.team = m.team
	s.mount = m
	s.colour = spec["colour"]
	s.length = spec["length"]
	s.width = spec["width"]
	shots.append(s)
	m.rounds_fired += 1
	if shots.size() > ROUNDS:
		shots.pop_front()


func _launch(m: Mount, spec: Dictionary, aim: Vector3, target: Node3D) -> void:
	var ms := Missile.new()
	ms.pos = m.origin() - m.owner.global_transform.basis.y * 0.6
	ms.dir = aim.normalized()
	ms.speed = maxf(m.velocity.dot(ms.dir), 0.0) + 10.0
	ms.spec = spec
	ms.target = target
	ms.fuel = spec["fuel"]
	ms.team = m.team
	ms.mount = m
	missiles.append(ms)
	m.missiles_fired += 1
	if missiles.size() > MISSILES:
		missiles.pop_front()


func _flares(m: Mount, spec: Dictionary) -> void:
	var basis := m.owner.global_transform.basis
	var thrown: Array[Glow] = []
	for i in int(spec["count"]):
		var g := Glow.new()
		g.pos = m.owner.global_position - basis.z * 2.0
		var out := (-basis.z + basis.x * rng.randf_range(-1.2, 1.2) - basis.y * rng.randf_range(0.2, 0.9)).normalized()
		g.vel = m.velocity * 0.6 + out * FLARE_SPEED
		g.size = 0.7
		g.colour = Color(1.0, 0.92, 0.7, 1.6)
		g.life = spec["life"]
		g.fall = 0.35
		g.drag = 0.8
		g.smoke = 0.12
		glows.append(g)
		thrown.append(g)
	for ms in missiles:
		if ms.target == m.owner and ms.decoy == null and rng.randf() < float(spec["spoof"]):
			ms.decoy = thrown[rng.randi() % thrown.size()]


# --- effects anyone can call -----------------------------------------------------------------

func spark(at: Vector3, colour := Color(1.0, 0.8, 0.45)) -> void:
	var g := Glow.new()
	g.pos = at
	g.size = 0.5
	g.grow = 4.0
	g.colour = Color(colour, 1.4)
	g.life = 0.12
	glows.append(g)


## A machine blowing up: a short swelling fireball, smoke, and `pieces` burning chunks that
## fall and are gone within DEBRIS_LIFE. `scale` is about the craft's radius in metres.
func explode(at: Vector3, drift: Vector3, scale: float, pieces: int) -> void:
	exploded.emit(at, scale)
	for i in 3:
		var g := Glow.new()
		g.pos = at + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * scale * 0.4
		g.vel = drift * 0.3
		g.size = scale * 0.6
		g.grow = scale * (5.0 - float(i))
		g.colour = [Color(1.0, 0.75, 0.35, 1.3), Color(1.0, 0.45, 0.15, 1.1), Color(0.9, 0.25, 0.1, 0.9)][i]
		g.life = 0.3 + 0.12 * float(i)
		glows.append(g)
	for i in 6:
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1), rng.randf_range(-1, 1)) * scale
		puff(at + off, 2.4, Vector2(drift.x, drift.z) * 0.15, Color(0.16, 0.14, 0.15), 0.9, scale * 0.7)
	for i in pieces:
		var c := Chunk.new()
		c.pos = at
		c.vel = drift * 0.5 + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.4), rng.randf_range(-1, 1)) * 9.0
		c.axis = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		c.spin = rng.randf_range(3.0, 8.0)
		c.size = Vector3(rng.randf_range(0.4, 1.0), rng.randf_range(0.15, 0.4), rng.randf_range(0.5, 1.3)) * scale * 0.5
		c.life = DEBRIS_LIFE * rng.randf_range(0.7, 1.0)
		chunks.append(c)
		if chunks.size() > CHUNKS:
			chunks.pop_front()


## One dithered smoke puff (vfx_puff.gdshader moves and fades it).
func puff(at: Vector3, life: float, drift: Vector2, tint: Color, density: float, size: float) -> void:
	_puff_mm.set_instance_transform(_next_puff, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
	_puff_mm.set_instance_custom_data(_next_puff, Color(fposmod(_clock, PUFF_WRAP), life, drift.x, drift.y))
	_puff_mm.set_instance_color(_next_puff, Color(tint.r, tint.g, tint.b, density))
	_puff_death[_next_puff] = _clock + life
	_next_puff = (_next_puff + 1) % PUFFS


## A light shown for this tick only (engine glows): combat.gd and bogey.gd call it every tick.
func glow_now(at: Vector3, size: float, colour: Color) -> void:
	lit_now.append([at, size, colour])


## Takes everything out of the air at once (no wreckage or rounds are left over).
func clear() -> void:
	shots.clear()
	missiles.clear()
	glows.clear()
	chunks.clear()
	lit_now.clear()
	for i in PUFFS:
		_puff_mm.set_instance_transform(i, HIDDEN)
		_puff_death[i] = 0.0
	_write()


func counts() -> Dictionary:
	return {"rounds": shots.size(), "missiles": missiles.size(), "glows": glows.size(), "chunks": chunks.size(), "mounts": mounts.size()}


# --- every tick ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Game.paused:
		return
	var started := Time.get_ticks_usec()
	_clock += delta
	_puff_mat.set_shader_parameter("now", fposmod(_clock, PUFF_WRAP))
	for m in mounts:
		_cool(m, delta)
	_tpos.clear()
	for t in targets:
		_tpos.append((t["node"] as Node3D).global_position)
	_fly_shots(delta)
	_fly_missiles(delta)
	_age_glows(delta)
	_fall_chunks(delta)
	_reap_puffs(delta)
	_write()
	lit_now.clear()
	busy_usec += Time.get_ticks_usec() - started


func _cool(m: Mount, delta: float) -> void:
	for name in m.wait:
		m.wait[name] = maxf(0.0, float(m.wait[name]) - delta)
	m.heat = maxf(0.0, m.heat - COOL * delta)
	if m.jammed and m.heat <= UNJAM:
		m.jammed = false
	if not is_instance_valid(m.owner):
		return
	var p := m.owner.global_position
	if m.last != Vector3.INF and delta > 0.0:
		m.velocity = (p - m.last) / delta
	m.last = p


func _fly_shots(delta: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var s := shots[i]
		var step := minf(delta, s.life)
		var from := s.pos
		s.pos += s.vel * step
		s.life -= step
		var struck := _strike(from, s.pos, s.team, s.mount.street)
		if struck >= 0:
			var t: Dictionary = targets[struck]
			var at := s.pos
			if t.has("tall"):
				at = hit_at   # a body: where the round met it (enemies.gd reads `hit_dir` for the blood)
			hit_dir = s.vel.normalized()
			(t["hit"] as Callable).call(s.damage, at, "gun", s.mount)
			s.mount.rounds_hit += 1
			if not t.get("flesh", false):   # flesh bleeds instead (enemies.gd), with its own sound
				spark(s.pos)
				round_stopped.emit(s.pos, true)
			shots.remove_at(i)
		elif s.life <= 0.0:
			if s.walled:
				spark(s.pos, Color(1.0, 0.9, 0.7))
				round_stopped.emit(s.pos, false)
			shots.remove_at(i)
		i -= 1


## Index in `targets` of the nearest one on another team that the segment a..b passes within
## its radius of, or -1. A target with "tall" (m) is a standing body: a capsule of that radius from its
## node's position (the feet) up to that height; `hit_at` is then where the round met it.
func _strike(a: Vector3, b: Vector3, team: int, street := false) -> int:
	var ab := b - a
	var len2 := ab.length_squared()
	var best := -1
	var best_u := INF
	for k in targets.size():
		var t: Dictionary = targets[k]
		if int(t["team"]) == team or (street and not t.get("street", false)):
			continue
		var c: Vector3 = _tpos[k]
		var r: float = t["radius"]
		if t.has("tall"):
			var tall: float = t["tall"]
			var near := _seg_to_upright(a, ab, c + Vector3(0, r, 0), maxf(0.0, tall - 2.0 * r))
			if near.x < r * r and near.y < best_u:
				best = k
				best_u = near.y
				hit_at = a + ab * near.y
			continue
		var u := clampf((c - a).dot(ab) / len2, 0.0, 1.0) if len2 > 0.0 else 0.0
		if (a + ab * u).distance_squared_to(c) < r * r and u < best_u:
			best = k
			best_u = u
	return best


## Closest approach of the segment a + ab*u (u in 0..1) to the upright segment from `base` up `h` m:
## (squared distance, u). Sampled finely enough for rounds a few metres a tick.
static func _seg_to_upright(a: Vector3, ab: Vector3, base: Vector3, h: float) -> Vector2:
	var best := Vector2(INF, 0.0)
	var steps := 8
	for i in steps + 1:
		var u := float(i) / float(steps)
		var p := a + ab * u
		var y := clampf(p.y - base.y, 0.0, h)
		var d := p.distance_squared_to(Vector3(base.x, base.y + y, base.z))
		if d < best.x:
			best = Vector2(d, u)
	# Refine round the best sample.
	var lo := maxf(0.0, best.y - 1.0 / float(steps))
	var hi := minf(1.0, best.y + 1.0 / float(steps))
	for i in 9:
		var u := lerpf(lo, hi, float(i) / 8.0)
		var p := a + ab * u
		var y := clampf(p.y - base.y, 0.0, h)
		var d := p.distance_squared_to(Vector3(base.x, base.y + y, base.z))
		if d < best.x:
			best = Vector2(d, u)
	return best


func _fly_missiles(delta: float) -> void:
	var i := missiles.size() - 1
	while i >= 0:
		var ms := missiles[i]
		if _missile_step(ms, delta):
			missiles.remove_at(i)
		i -= 1


## Moves one missile; true when it is finished with.
func _missile_step(ms: Missile, delta: float) -> bool:
	var spec := ms.spec
	var from := ms.pos
	var aim := Vector3.INF
	if ms.fuel > 0.0:
		ms.fuel -= delta
		ms.speed = minf(ms.speed + float(spec["accel"]) * delta, spec["speed"])
		if ms.decoy != null:
			if ms.decoy.age < ms.decoy.life:
				aim = ms.decoy.pos
			else:
				ms.decoy = null
				ms.target = null       # the flare burnt out and took the lock with it
		elif ms.target != null and is_instance_valid(ms.target) and ms.target.is_inside_tree():
			var tv: Vector3 = ms.target.get("velocity") if ms.target.get("velocity") != null else Vector3.ZERO
			var go := ms.target.global_position.distance_to(ms.pos) / maxf(ms.speed, 1.0)
			aim = ms.target.global_position + tv * go * 0.5
		if aim != Vector3.INF and ms.dir.angle_to(aim - ms.pos) > float(spec["seek_cone"]):
			ms.target = null           # out-turned: the seeker has lost it
			ms.decoy = null
			aim = Vector3.INF
		if aim != Vector3.INF:
			var want := (aim - ms.pos).normalized()
			var angle := ms.dir.angle_to(want)
			var most: float = float(spec["turn"]) * delta
			ms.dir = ms.dir.slerp(want, minf(1.0, most / maxf(angle, 0.0001))).normalized()
	else:
		ms.spent += delta
		ms.dir = (ms.dir * ms.speed + Vector3.DOWN * GRAVITY * delta).normalized()
		if ms.spent >= SPENT_TIME:
			puff(ms.pos, 1.2, Vector2.ZERO, Color(0.3, 0.3, 0.32), 0.6, 1.0)
			return true
	ms.pos += ms.dir * ms.speed * delta
	ms.trail -= delta
	if ms.trail <= 0.0 and ms.fuel > 0.0:
		ms.trail = TRAIL_EVERY
		puff(ms.pos - ms.dir * 0.8, 1.3, Vector2.ZERO, Color(0.55, 0.55, 0.6), 0.7, 0.45)
	if ms.fuel > 0.0:
		lit_now.append([ms.pos - ms.dir * 0.9, 0.45, Color(1.0, 0.85, 0.5, 1.4)])
	# Close enough to what it chases: it goes off. A decoy takes the blast harmlessly.
	var prox: float = spec["proximity"]
	if ms.decoy != null and ms.pos.distance_to(ms.decoy.pos) < prox:
		explode(ms.pos, Vector3.ZERO, 1.2, 0)
		return true
	if ms.decoy == null and ms.target != null and is_instance_valid(ms.target):
		var k := _target_index(ms.target)
		if k >= 0 and ms.pos.distance_to(_tpos[k]) < prox + float(targets[k]["radius"]):
			(targets[k]["hit"] as Callable).call(float(spec["damage"]), ms.pos, "missile", ms.mount)
			ms.mount.missiles_hit += 1
			explode(ms.pos, Vector3.ZERO, 1.4, 0)
			return true
	var query := PhysicsRayQueryParameters3D.create(from, ms.pos)
	query.exclude = exclude
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		explode(ms.pos, Vector3.ZERO, 1.2, 0)
		return true
	return false


func _target_index(node: Node3D) -> int:
	for k in targets.size():
		if targets[k]["node"] == node:
			return k
	return -1


func _age_glows(delta: float) -> void:
	var i := glows.size() - 1
	while i >= 0:
		var g := glows[i]
		g.age += delta
		if g.age >= g.life:
			glows.remove_at(i)
		else:
			g.vel += Vector3.DOWN * GRAVITY * g.fall * delta
			g.vel *= maxf(0.0, 1.0 - g.drag * delta)
			g.pos += g.vel * delta
			g.size += g.grow * delta
			if g.smoke > 0.0:
				g.smoke_clock -= delta
				if g.smoke_clock <= 0.0:
					g.smoke_clock = g.smoke
					puff(g.pos, 1.4, Vector2.ZERO, Color(0.6, 0.58, 0.6), 0.5, 0.5)
		i -= 1
	if glows.size() > GLOWS - 24:
		glows = glows.slice(glows.size() - (GLOWS - 24))


func _fall_chunks(delta: float) -> void:
	var i := chunks.size() - 1
	while i >= 0:
		var c := chunks[i]
		c.life -= delta
		c.vel += Vector3.DOWN * GRAVITY * delta
		c.pos += c.vel * delta
		c.angle += c.spin * delta
		var ground: float = w.terrain_at(c.pos)
		if is_nan(ground):
			ground = w.island.SEA_Y
		if c.life <= 0.0 or c.pos.y <= ground:
			puff(c.pos, 1.5, Vector2.ZERO, Color(0.2, 0.18, 0.18), 0.6, 1.2)
			chunks.remove_at(i)
		else:
			c.smoke_clock -= delta
			if c.smoke_clock <= 0.0:
				c.smoke_clock = 0.09
				puff(c.pos, 1.6, Vector2.ZERO, Color(0.13, 0.12, 0.12), 0.75, 0.8)
				lit_now.append([c.pos, 0.5, Color(1.0, 0.5, 0.15, 1.0)])
		i -= 1


func _reap_puffs(delta: float) -> void:
	_reap -= delta
	if _reap > 0.0:
		return
	_reap = 1.0
	for i in PUFFS:
		if _puff_death[i] > 0.0 and _puff_death[i] < _clock:
			_puff_mm.set_instance_transform(i, HIDDEN)
			_puff_death[i] = 0.0


# --- drawing ---------------------------------------------------------------------------------

## Writes every pool's live instances in one buffer each.
func _write() -> void:
	var n := mini(shots.size(), ROUNDS)
	var buf: PackedFloat32Array = _bufs[_streak_mm]
	for i in n:
		var s := shots[i]
		var dir := s.vel.normalized()
		var tail := -dir * minf(s.length, s.vel.length() * 0.03)
		_put(buf, i * 16, Basis(Vector3(s.width, 0, 0), Vector3.UP, tail), s.pos)
		_colour(buf, i * 16 + 12, Color(s.colour, 1.3))
	_upload(_streak_mm, buf, n)

	var lights := glows.size() + lit_now.size()
	n = mini(lights, GLOWS)
	buf = _bufs[_glow_mm]
	for i in n:
		var at: Vector3
		var size: float
		var c: Color
		if i < glows.size():
			var g := glows[i]
			at = g.pos
			size = g.size
			var fade := 1.0 - g.age / g.life
			c = Color(g.colour.r, g.colour.g, g.colour.b, g.colour.a * (0.4 + 0.6 * fade))
		else:
			var e: Array = lit_now[i - glows.size()]
			at = e[0]
			size = e[1]
			c = e[2]
		_put(buf, i * 20, Basis.from_scale(Vector3.ONE * size), at)
		_colour(buf, i * 20 + 12, c)
		_colour(buf, i * 20 + 16, Color(0, 0, 0, 0))
	_upload(_glow_mm, buf, n)

	n = mini(missiles.size(), MISSILES)
	buf = _bufs[_missile_mm]
	for i in n:
		var ms := missiles[i]
		_put(buf, i * 12, Basis.looking_at(ms.dir, Vector3.UP if absf(ms.dir.y) < 0.98 else Vector3.RIGHT, true), ms.pos)
	_upload(_missile_mm, buf, n)

	n = mini(chunks.size(), CHUNKS)
	buf = _bufs[_chunk_mm]
	for i in n:
		var c := chunks[i]
		_put(buf, i * 12, Basis(c.axis, c.angle) * Basis.from_scale(c.size), c.pos)
	_upload(_chunk_mm, buf, n)


func _upload(mm: MultiMesh, buf: PackedFloat32Array, n: int) -> void:
	if n > 0 or mm.visible_instance_count > 0:
		mm.buffer = buf
	mm.visible_instance_count = n


## A transform into a MultiMesh buffer: three rows of (basis x, y, z components, origin).
func _put(buf: PackedFloat32Array, at: int, b: Basis, o: Vector3) -> void:
	buf[at] = b.x.x
	buf[at + 1] = b.y.x
	buf[at + 2] = b.z.x
	buf[at + 3] = o.x
	buf[at + 4] = b.x.y
	buf[at + 5] = b.y.y
	buf[at + 6] = b.z.y
	buf[at + 7] = o.y
	buf[at + 8] = b.x.z
	buf[at + 9] = b.y.z
	buf[at + 10] = b.z.z
	buf[at + 11] = o.z


func _colour(buf: PackedFloat32Array, at: int, c: Color) -> void:
	buf[at] = c.r
	buf[at + 1] = c.g
	buf[at + 2] = c.b
	buf[at + 3] = c.a
