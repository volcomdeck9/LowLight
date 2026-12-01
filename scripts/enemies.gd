extends Node3D
## People in a fight (1 Dec 2026, first pass of on-foot combat): `world.enemies`. One node that owns
## - the armed enemies (enemy.gd): Law cops and CLINKER gangers built from people.gd bodies, holding the hero's gun clips;
##   spawned by heat.gd's ground pursuit (`spawn_squad`), the CHEATS row SPAWN ENEMIES and LOWLIGHT_ENEMIES=n;
## - the street people near the player as targets (crowd.gd / city_crowd.gd / kiln_crowd.gd people, group
##   "street_people"): hit, they are taken off their crowd (`_seize`), bleed, flee or fall; shooting near them makes
##   them run (`panic`, world.people_near). Hurting them is a crime: Law heat (PERSON_HIT_HEAT, PERSON_KILL_HEAT);
## - the player as a target for the enemies' rounds (on foot: Game.hurt, a capsule; in a ground vehicle: the car);
## - gore: blood puffs (weapons.gd's smoke pool, dark red), blood decals on the wall or ground behind a hit and a pool
##   under a body (flat cut-out quads, `DECALS` at most), and bodies that fall and stay BODY_TIME (`MAX_BODIES`).
## combat.gd `_refresh_targets` appends `targets()`: every body is a "tall" capsule target (weapons.gd `_strike`).
## Own RNG; nothing here touches world generation. The dead are remembered by `person_seed` for the session
## (`dead`), so a city_crowd block that streams back in does not bring them back.

const People := preload("res://scripts/people.gd")
const Npc := preload("res://scripts/npc.gd")
const Enemy := preload("res://scripts/enemy.gd")

const PEOPLE_RANGE := 70.0        # m: street people this near the player are targets
const PEOPLE_EVERY := 0.3         # s between refreshes of that list
const BODY_R := 0.38              # m: a body's capsule radius as a target (more than enemy.gd's 0.3 collision: a round stops on that)
const BODY_TALL := 1.78           # m
const HEAD_FROM := 1.48           # m above the feet: a hit this high is a head shot
const HEAD_MULT := 2.5
const PERSON_HP := 28.0
const ENEMY_DAMAGE := 0.3         # share of a round's damage that reaches the player on foot
const CAR_DAMAGE := 0.12          # ...and in a ground vehicle
const PERSON_HIT_HEAT := 0.35     # Law heat for wounding a street person
const PERSON_KILL_HEAT := 1.0     # ...and for killing one
const COP_KILL_HEAT := 1.0        # Law heat for killing a cop
const GANGER_KILL_HEAT := 0.5     # Street heat for killing a Clinker
const PANIC_R := 28.0             # m: people this near a gunshot run
const FLEE_SPEED := 4.6
const FLEE_TIME := 10.0           # s before a fleeing person may vanish (out of sight and far)
const BODY_TIME := 150.0          # s a body stays
const MAX_BODIES := 16
const DECALS := 64
const FALL_TIME := 0.55
const MAX_ENEMIES := 10
const SEEN_FOR := 12.0            # s after an enemy last saw him that the pursuit is "on him" (heat does not cool)
const GIVE_UP := 140.0            # m: enemies this far from him are dropped (out of sight)
const SPAWN_NEAR := 26.0          # m: pursuit squads come in this far out...
const SPAWN_FAR := 44.0           # ...to this far

var w
var people                         # people.gd instance (bodies)
var rng := RandomNumberGenerator.new()
var list: Array = []               # enemy.gd nodes, living and dying
var dead := {}                     # person_seed -> true: street people killed this session
var victims := {}                  # npc -> {"hp", "state" ("flee" | "dead"), "t", "from", "dir", "speed"}
var bodies: Array = []             # {"node", "t", "axis", "fall", "base"}
var decals: Array = []             # MeshInstance3D, oldest first
var kills := {"law": 0, "street": 0, "people": 0}   # for tests
var player_hits := 0               # rounds that hit the player, for tests
var passive := false               # LOWLIGHT_ENEMY_PASSIVE: enemies do not shoot (pictures)
var hurt_from := Vector3.INF       # where the last round that hit the player came from (foot_hud.gd)
var hurt_clock := 0.0              # s since then
var sfx: Node = null

var _near: Array = []              # street people near the player (refreshed every PEOPLE_EVERY)
var _near_clock := 0.0
var _decal_mats: Array = []
var _pool_mat: ShaderMaterial
var _light_clock := 0.0
var _hook_done := false
var _gun_clips := {}               # name -> Animation (the hero's), loaded once
var _hero_hips := -1.0


func setup(world) -> void:
	w = world
	rng.seed = 120161
	if People.available():
		people = People.new(w)
	for i in 3:
		var m: ShaderMaterial = w.mat(_splat_tex(i), Vector2.ONE, Color(0.36, 0.03, 0.03), 0.0, 0.45)
		m.set_shader_parameter("ambient", Vector3(0.3, 0.27, 0.3))
		_decal_mats.append(m)
	_pool_mat = w.mat(_splat_tex(7, true), Vector2.ONE, Color(0.24, 0.02, 0.02), 0.0, 0.45)
	_pool_mat.set_shader_parameter("ambient", Vector3(0.3, 0.27, 0.3))
	if w.combat != null and w.combat.get("weapons") != null:
		w.combat.weapons.fired.connect(_on_fired)
	Game.reprinted.connect(_on_reprinted)
	passive = OS.get_environment("LOWLIGHT_ENEMY_PASSIVE") != ""
	if people != null:
		_load_gun_clips()   # now, while the world is built: instancing hero.scn mid-play next to the player's hero crashed


## A splat: a dark blot with ragged edges and drops round it (alpha cut at 0.45). `pool` is rounder and solid.
func _splat_tex(seed_: int, pool := false) -> ImageTexture:
	var r := RandomNumberGenerator.new()
	r.seed = 9000 + seed_
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var blobs: Array = []
	var count := 5 if pool else 9
	for i in count:
		var c := Vector2(n * 0.5, n * 0.5) + Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * (n * (0.12 if pool else 0.2))
		blobs.append([c, n * r.randf_range(0.14, 0.24 if pool else 0.2)])
	if not pool:
		for i in 14:   # flung drops
			var a := r.randf() * TAU
			var d := n * r.randf_range(0.25, 0.46)
			blobs.append([Vector2(n * 0.5, n * 0.5) + Vector2(cos(a), sin(a)) * d, n * r.randf_range(0.012, 0.04)])
	for y in n:
		for x in n:
			var p := Vector2(x, y)
			var v := 0.0
			for b in blobs:
				var d: float = p.distance_to(b[0]) / float(b[1])
				v = maxf(v, 1.0 - d)
			if v > 0.0:
				var shade := 0.75 + 0.25 * sin(x * 0.37 + y * 0.21)   # a little unevenness, wet-dark in the middle
				img.set_pixel(x, y, Color(shade, shade, shade, clampf(v * 3.0, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- targets ------------------------------------------------------------------------------------

## For combat.gd: every person who can be hit this tick.
func targets() -> Array:
	var out: Array = []
	var p = w.player
	if p != null:
		if p.vehicle == null:
			out.append({"node": p, "team": 0, "radius": BODY_R, "tall": BODY_TALL, "street": true, "flesh": true, "hit": _player_hit})
		elif not p.vehicle.flyer or p.vehicle.global_position.y < 6.0:
			out.append({"node": p.vehicle, "team": 0, "radius": 1.1, "tall": 1.5, "street": true, "hit": _car_hit})
	for e in list:
		if is_instance_valid(e) and e.alive:
			out.append({"node": e, "team": 1, "radius": BODY_R, "tall": BODY_TALL, "street": true, "flesh": true, "hit": e.take_hit})
	for n in _near:
		if is_instance_valid(n) and not (victims.has(n) and victims[n]["state"] == "dead"):
			out.append({"node": n, "team": 3, "radius": BODY_R, "tall": 1.7, "street": true, "flesh": true, "hit": _person_hit.bind(n)})
	return out


## For foot.gd's aim (crosshair, assist, soft lock): {"node", "at" (chest), "radius", "vel", "kind" ("enemy" | "person")}.
func marks() -> Array:
	var out: Array = []
	for e in list:
		if is_instance_valid(e) and e.alive:
			out.append({"node": e, "at": e.global_position + Vector3(0, 1.25, 0), "radius": 0.45, "vel": e.velocity, "kind": "enemy"})
	for n in _near:
		if is_instance_valid(n) and not (victims.has(n) and victims[n]["state"] == "dead"):
			out.append({"node": n, "at": (n as Node3D).global_position + Vector3(0, 1.2, 0), "radius": 0.42, "vel": Vector3.ZERO, "kind": "person"})
	return out


func live() -> bool:
	return alive_count() > 0


func alive_count(side := "", pursuit_only := false) -> int:
	var c := 0
	for e in list:
		if is_instance_valid(e) and e.alive and (side == "" or e.side == side) and (e.pursuit or not pursuit_only):
			c += 1
	return c


## True while an enemy has seen him lately (heat.gd: the heat does not cool).
func hunting() -> bool:
	for e in list:
		if is_instance_valid(e) and e.alive and e.since_seen < SEEN_FOR:
			return true
	return false


# --- hits ---------------------------------------------------------------------------------------

func _player_hit(damage: float, at: Vector3, _how: String, m) -> void:
	player_hits += 1
	hurt_from = m.origin() if m != null and is_instance_valid(m.owner) else at
	hurt_clock = 0.0
	blood(at, w.combat.weapons.hit_dir, 0.6, false)
	_sound("hit_body", at)
	Game.hurt(damage * ENEMY_DAMAGE, "shot")


func _car_hit(damage: float, at: Vector3, _how: String, m) -> void:
	player_hits += 1
	hurt_from = m.origin() if m != null and is_instance_valid(m.owner) else at
	hurt_clock = 0.0
	w.combat.weapons.spark(at)
	Game.hurt(damage * CAR_DAMAGE, "shot")


func _person_hit(damage: float, at: Vector3, _how: String, m, npc) -> void:
	if not is_instance_valid(npc):
		return
	var head := at.y - (npc as Node3D).global_position.y > HEAD_FROM - 0.05
	var dir: Vector3 = w.combat.weapons.hit_dir
	hurt_person(npc, damage * (HEAD_MULT if head else 1.0), at, dir, m != null and m.team == 0, m.origin() if m != null else at)


## Damage to a street person (rounds or fists). `by_player` makes it a crime.
func hurt_person(npc, damage: float, at: Vector3, dir: Vector3, by_player: bool, from: Vector3) -> void:
	var v := _seize(npc)
	if v.is_empty() or v["state"] == "dead":
		return
	v["hp"] = float(v["hp"]) - damage
	blood(at, dir, 1.0)
	_sound("hit_body", at)
	if by_player:
		Game.add_heat("law", PERSON_HIT_HEAT)
	if float(v["hp"]) <= 0.0:
		_fall(npc, dir)
		v["state"] = "dead"
		v["t"] = 0.0
		dead[npc.get_meta("person_seed", -1)] = true
		kills["people"] += 1
		if by_player:
			Game.add_heat("law", PERSON_KILL_HEAT)
			if w.foot != null:
				w.foot.kill_mark = 0.35
	else:
		v["state"] = "flee"
		v["from"] = from
		v["t"] = 0.0
		v["flinch"] = 0.3
	panic(at, PANIC_R)


## Takes a street person off their crowd: out of "street_people" (people_near stops counting them), their own
## walking stopped. Returns their state (empty if they cannot be taken).
func _seize(npc) -> Dictionary:
	if victims.has(npc):
		return victims[npc]
	if not is_instance_valid(npc) or npc.get("anim") == null:
		return {}
	npc.remove_from_group("street_people")
	npc.set_process(false)
	npc.graph = null
	npc.walking = false
	if npc.cig != null:
		npc.cig.queue_free()
		npc.cig = null
	var v := {"hp": PERSON_HP, "state": "calm", "t": 0.0, "from": npc.global_position, "flinch": 0.0,
		"speed": FLEE_SPEED * rng.randf_range(0.8, 1.15), "turn": 0.0}
	victims[npc] = v
	_near.erase(npc)
	_near.append(npc)
	return v


## Gunfire near people: they run from it.
func panic(at: Vector3, radius: float) -> void:
	for n in w.people_near(at, radius):
		if rng.randf() < 0.85:
			var v := _seize(n)
			if not v.is_empty() and v["state"] == "calm":
				v["state"] = "flee"
				v["from"] = at
				v["t"] = -rng.randf_range(0.0, 0.5)   # a moment to react
	for n in victims:
		if is_instance_valid(n) and victims[n]["state"] == "flee" and (n as Node3D).global_position.distance_to(at) < radius:
			victims[n]["from"] = at
			victims[n]["t"] = minf(float(victims[n]["t"]), 1.0)


func _on_fired(_name: String, at: Vector3, team: int) -> void:
	if w.player == null or at.distance_to(w.player.global_position) > 120.0:
		return
	if team == 0 and w.player.vehicle != null:
		return
	panic(at, PANIC_R)


## An enemy died (enemy.gd): heat for the killer's side, the body falls.
func enemy_down(e, dir: Vector3, by_player: bool) -> void:
	kills[e.side] += 1
	if by_player:
		if e.side == "law":
			Game.add_heat("law", COP_KILL_HEAT)
		else:
			Game.add_heat("street", GANGER_KILL_HEAT)
		if w.foot != null:
			w.foot.kill_mark = 0.35
	_fall(e, dir)


# --- gore ---------------------------------------------------------------------------------------

## A hit: a dark red puff, a splat on whatever is behind it within reach and drops on the ground below.
func blood(at: Vector3, dir: Vector3, amount: float, splat := true) -> void:
	var weapons = w.combat.weapons
	var d2 := Vector2(dir.x, dir.z) * 1.4
	for i in int(2 + amount * 2):
		var j := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08))
		weapons.puff(at + j + dir * 0.1 * i, rng.randf_range(0.35, 0.6), d2, Color(0.3, 0.015, 0.02), 0.95, rng.randf_range(0.16, 0.28) * (0.6 + amount * 0.4))
	if not splat:
		return
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if w.player != null:
		ex.append(w.player.get_rid())
	for e in list:
		if is_instance_valid(e):
			ex.append(e.get_rid())
	var q := PhysicsRayQueryParameters3D.create(at, at + dir.normalized() * 3.2)
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		decal(hit.position, hit.normal, rng.randf_range(0.35, 0.75) * (0.6 + amount * 0.4))
	var spot := at + dir.normalized() * rng.randf_range(0.3, 1.1)
	q = PhysicsRayQueryParameters3D.create(spot, spot - Vector3(0, 3.0, 0))
	q.exclude = ex
	hit = space.intersect_ray(q)
	if not hit.is_empty():
		decal(hit.position, hit.normal, rng.randf_range(0.25, 0.5) * (0.6 + amount * 0.4))


## A flat splat on a surface (oldest goes past DECALS).
func decal(at: Vector3, normal: Vector3, size: float, pool := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mi.mesh = quad
	mi.material_override = _pool_mat if pool else _decal_mats[rng.randi() % _decal_mats.size()]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var n := normal.normalized()
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var b := Basis.looking_at(-n, up)   # the quad faces +Z: turn it to face out of the surface
	b = b * Basis(Vector3(0, 0, 1), rng.randf() * TAU)
	mi.global_transform = Transform3D(b.scaled(Vector3(size, size, 1.0)), at + n * (0.012 + 0.002 * (decals.size() % 5)))
	decals.append(mi)
	while decals.size() > DECALS:
		var old = decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return mi


## A body falls: away from the shot, over FALL_TIME, and stays.
func _fall(node: Node3D, dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.1:
		flat = -node.global_transform.basis.z
	flat = flat.normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
	var axis := Vector3.UP.cross(flat).normalized()
	var anim: AnimationPlayer = node.get("anim") if node.get("anim") != null else null
	if anim != null:
		anim.speed_scale = 0.0   # the pose stops where it was
	bodies.append({"node": node, "t": 0.0, "axis": axis, "base": node.global_transform, "pooled": false})
	while bodies.size() > MAX_BODIES:
		_drop_body(0)


func _drop_body(i: int) -> void:
	var b: Dictionary = bodies[i]
	bodies.remove_at(i)
	var n = b["node"]
	if is_instance_valid(n):
		victims.erase(n)
		list.erase(n)
		_near.erase(n)
		n.queue_free()


# --- spawning -----------------------------------------------------------------------------------

## A squad of `count` on `side` ("law" | "street") round `centre`, out of his sight where possible.
## `ahead` puts them in front of the player at 14-24 m instead (tests and the cheat); `pursuit` marks heat.gd's, which
## leave when the heat is gone (`clear`). Returns how many came.
func spawn_squad(side: String, count: int, centre: Vector3, ahead := false, pursuit := false) -> int:
	if people == null:
		return 0
	var made := 0
	var cam: Camera3D = w.player.cam if w.player != null else null
	var fwd := -cam.global_transform.basis.z if cam != null else Vector3.FORWARD
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var flank := 0
	for i in count:
		if alive_count() >= MAX_ENEMIES:
			break
		var at := _spawn_spot(centre, fwd, ahead, i)
		if at == Vector3.INF:
			continue
		var e = Enemy.new()
		add_child(e)
		e.global_position = at
		e.setup(self, side, rng.randi(), flank % 3 == 1)
		e.pursuit = pursuit
		flank += 1
		list.append(e)
		made += 1
	return made


func _spawn_spot(centre: Vector3, fwd: Vector3, ahead: bool, i: int) -> Vector3:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.75
	for attempt in 24:
		var ang: float
		var dist: float
		if ahead and OS.get_environment("LOWLIGHT_ENEMY_AHEAD") != "":   # pictures: in a row straight ahead, that far
			dist = float(OS.get_environment("LOWLIGHT_ENEMY_AHEAD")) + 1.5 * i + 0.3 * attempt
			ang = atan2(fwd.x, fwd.z) + (float(i % 2) * 2.0 - 1.0) * float(i) * 1.6 / dist
		elif ahead:
			ang = atan2(fwd.x, fwd.z) + rng.randf_range(-0.6, 0.6)
			dist = rng.randf_range(12.0, 22.0)
		else:
			ang = atan2(-fwd.x, -fwd.z) + rng.randf_range(-1.6, 1.6) if attempt < 16 else rng.randf() * TAU
			dist = rng.randf_range(SPAWN_NEAR, SPAWN_FAR) if attempt < 18 else rng.randf_range(14.0, SPAWN_NEAR)
		var p := centre + Vector3(sin(ang), 0, cos(ang)) * dist
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6.0, 0), p - Vector3(0, 8.0, 0))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var y: float = hit.position.y
		if absf(y - centre.y) > 4.0 or (hit.normal as Vector3).y < 0.8 or w.indoors(Vector3(p.x, y, p.z)):
			continue
		var foot := Vector3(p.x, y, p.z)
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = shape
		sq.transform = Transform3D(Basis(), foot + Vector3(0, 0.95, 0))
		if not space.intersect_shape(sq, 1).is_empty():
			continue
		var too_close := false
		for e in list:
			if is_instance_valid(e) and e.global_position.distance_to(foot) < 1.5:
				too_close = true
		if too_close:
			continue
		return foot + Vector3(0, 0.05, 0)
	return Vector3.INF


## Everyone of `side` (or all) goes: the pursuit is over (`pursuit_only`: heat.gd's squads) or he was reprinted.
func clear(side := "", pursuit_only := false) -> void:
	for e in list.duplicate():
		if is_instance_valid(e) and (side == "" or e.side == side) and e.alive and (e.pursuit or not pursuit_only):
			list.erase(e)
			e.queue_free()


func _on_reprinted(_cause: String, _lost: int) -> void:
	clear()


## The enemies' body and clips: a people.gd person with the hero's gun clips added to its library (scaled to it).
func make_body(seed_: int, parent: Node) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var person: Dictionary = people.person(r, "m" if r.randf() < 0.8 else "")
	var npc: Node3D = Npc.new()
	parent.add_child(npc)
	npc.setup_pose(w, r, person, "idle_look", r.randf_range(1.7, 1.86) if person["sex"] == "m" else r.randf_range(1.6, 1.72))
	_load_gun_clips()
	var clips := {}
	var kp := People._hips(npc.skeleton) / _hero_hips
	for n in _gun_clips:
		clips["gun_" + n] = people._scaled(_gun_clips[n], kp)
	swap_player(npc, clips, "gun_rifle_idle")
	return npc


## A body scene's AnimationPlayer library is shared by everyone wearing it, and adding clips to it (or to a copy on a
## playing AnimationPlayer) while others play crashed the engine (1 Dec 2026, Godot 4.5). A person who needs clips of
## their own (enemies, the fleeing) gets a fresh AnimationPlayer holding only those, built before it enters the tree;
## their old one is dropped. `npc.anim` points at the new one.
static func swap_player(npc, clips: Dictionary, start: String) -> AnimationPlayer:
	var old: AnimationPlayer = npc.anim
	var lib := AnimationLibrary.new()
	for n in clips:
		lib.add_animation(n, clips[n])
	var anim := AnimationPlayer.new()
	anim.add_animation_library("", lib)
	var host := old.get_parent()
	var root := old.root_node
	old.stop()
	host.remove_child(old)
	old.queue_free()
	anim.root_node = root
	host.add_child(anim)
	anim.play(start)
	npc.anim = anim
	return anim


func _load_gun_clips() -> void:
	if _hero_hips > 0.0:
		return
	var h: Node = (load(People.HERO) as PackedScene).instantiate()
	var sk: Skeleton3D = h.find_children("*", "Skeleton3D", true, false)[0]
	_hero_hips = People._hips(sk)
	var ap: AnimationPlayer = h.find_children("*", "AnimationPlayer", true, false)[0]
	for kind in ["rifle", "pistol"]:
		for c in ["idle", "aim", "fire", "walk", "run", "reload"]:
			var n: String = kind + "_" + c
			if ap.has_animation(n):
				var a: Animation = ap.get_animation(n).duplicate(true)
				a.loop_mode = Animation.LOOP_NONE if c == "reload" else Animation.LOOP_LINEAR
				_gun_clips[n] = a
	h.free()


# --- every frame --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if Game.paused or w == null or w.player == null:
		return
	if not _hook_done:
		_hook_done = true
		_test_hook.call_deferred()
	hurt_clock += delta
	var pp: Vector3 = w.player.global_position
	_near_clock -= delta
	if _near_clock <= 0.0:
		_near_clock = PEOPLE_EVERY
		var keep: Array = []
		for n in _near:   # the ones taken off their crowd stay listed while they are near
			if is_instance_valid(n) and victims.has(n) and (n as Node3D).global_position.distance_to(pp) < PEOPLE_RANGE * 1.3:
				keep.append(n)
		for n in w.people_near(pp, PEOPLE_RANGE):
			if not keep.has(n):
				keep.append(n)
		_near = keep
	_victims(delta, pp)
	_bodies(delta, pp)
	for e in list.duplicate():
		if not is_instance_valid(e):
			list.erase(e)
		elif e.alive and e.global_position.distance_to(pp) > GIVE_UP and e.since_seen > 6.0:
			list.erase(e)
			e.queue_free()
	_light_clock -= delta
	if _light_clock <= 0.0 and w.get("island") != null and w.island != null:
		_light_clock = 0.5
		w.island._light_materials(_decal_mats + [_pool_mat], pp, 26.0, 48)


func _victims(delta: float, pp: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	for n in victims.keys():
		if not is_instance_valid(n):
			victims.erase(n)
			continue
		var v: Dictionary = victims[n]
		if v["state"] != "flee":
			continue
		v["t"] = float(v["t"]) + delta
		var node: Node3D = n
		if float(v["t"]) < 0.0:
			continue
		var anim: AnimationPlayer = n.anim
		if float(v["flinch"]) > 0.0:
			v["flinch"] = float(v["flinch"]) - delta
			continue
		if not anim.has_animation("flee"):
			var skel: Skeleton3D = n.skeleton
			var a: Animation = people._scaled(People.WALKS[1], People._hips(skel) / People._old_hips()) if people != null else People.WALKS[1].duplicate()
			a.loop_mode = Animation.LOOP_LINEAR
			anim = swap_player(n, {"flee": a}, "flee")
			anim.speed_scale = 2.1
		var away: Vector3 = node.global_position - (v["from"] as Vector3)
		away.y = 0.0
		if away.length() < 0.1:
			away = -node.global_transform.basis.z
		var dir := away.normalized().rotated(Vector3.UP, float(v["turn"]))
		var eye := node.global_position + Vector3(0, 0.9, 0)
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 1.6)
		q.exclude = [w.player.get_rid()]
		if not space.intersect_ray(q).is_empty():
			v["turn"] = float(v["turn"]) + (1.2 if rng.randf() < 0.5 else -1.2)   # blocked: try another way
			continue
		v["turn"] = move_toward(float(v["turn"]), 0.0, delta * 0.3)
		var step := dir * float(v["speed"]) * delta
		var to := node.global_position + step
		q = PhysicsRayQueryParameters3D.create(to + Vector3(0, 1.0, 0), to - Vector3(0, 2.5, 0))
		q.exclude = [w.player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(float(hit.position.y) - node.global_position.y) > 0.6:
			v["turn"] = float(v["turn"]) + 1.0
			continue
		node.global_position = Vector3(to.x, hit.position.y, to.z)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), minf(1.0, 8.0 * delta))
		if float(v["t"]) > FLEE_TIME and node.global_position.distance_to(pp) > 35.0:
			victims.erase(n)
			_near.erase(n)
			n.queue_free()


func _bodies(delta: float, pp: Vector3) -> void:
	var i := bodies.size() - 1
	while i >= 0:
		var b: Dictionary = bodies[i]
		var n = b["node"]
		if not is_instance_valid(n):
			bodies.remove_at(i)
			i -= 1
			continue
		b["t"] = float(b["t"]) + delta
		var t: float = b["t"]
		var k := clampf(t / FALL_TIME, 0.0, 1.0)
		k = k * k   # it drops, quicker at the end
		var base: Transform3D = b["base"]
		var turn := Basis((b["axis"] as Vector3), k * PI * 0.5)
		(n as Node3D).global_transform = Transform3D(turn * base.basis, base.origin + Vector3(0, 0.14 * k, 0))
		if t > FALL_TIME and not b["pooled"]:
			b["pooled"] = true
			var lie: Vector3 = (turn * Vector3.UP) * 0.8
			var q := PhysicsRayQueryParameters3D.create(base.origin + lie + Vector3(0, 0.6, 0), base.origin + lie - Vector3(0, 1.0, 0))
			q.exclude = [w.player.get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var d := decal(hit.position, hit.normal, 0.3, true)
				b["pool"] = d
			_sound("body_fall", base.origin)
		if b.has("pool") and is_instance_valid(b["pool"]):   # the pool spreads for a few seconds
			var s := lerpf(0.3, 1.5, clampf((t - FALL_TIME) / 6.0, 0.0, 1.0))
			var d: MeshInstance3D = b["pool"]
			var bb := d.global_transform.basis.orthonormalized()
			d.global_transform = Transform3D(bb.scaled(Vector3(s, s, 1.0)), d.global_transform.origin)
		if t > BODY_TIME and (n as Node3D).global_position.distance_to(pp) > 30.0:
			_drop_body(i)
		i -= 1


func _sound(name: String, at: Vector3) -> void:
	if sfx == null:
		var main = get_tree().current_scene
		if main != null and main.get("sfx") != null:
			sfx = main.sfx
	if sfx != null and sfx.has_method("play_at"):
		sfx.play_at(name, at)


# --- test hooks ---------------------------------------------------------------------------------

## LOWLIGHT_ENEMIES=n puts n enemies 12-22 m in front of the player (LOWLIGHT_ENEMY_SIDE=law|street, default
## street); LOWLIGHT_ENEMY_PASSIVE=1 keeps them standing where they came, not shooting (pictures); LOWLIGHT_ENEMY_AHEAD=m lines them up
## straight ahead from that distance (the first dead ahead, the rest stepped aside).
func _test_hook() -> void:
	var n := OS.get_environment("LOWLIGHT_ENEMIES")
	if n == "" or w.player == null:
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	var side := OS.get_environment("LOWLIGHT_ENEMY_SIDE")
	var centre: Vector3 = w.player.global_position
	if OS.get_environment("LOWLIGHT_ENEMY_AHEAD") != "":   # on the crosshair's line: from the camera, not his feet
		var c: Vector3 = w.player.cam.global_position
		centre = Vector3(c.x, centre.y, c.z)
	spawn_squad(side if side in ["law", "street"] else "street", int(n), centre, true)
