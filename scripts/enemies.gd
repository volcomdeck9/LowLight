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
const EnemyPose := preload("res://scripts/enemy_pose.gd")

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
const FALL_TIME := 0.85          # s from the hit to lying on the ground (the knees go first, then he topples)
const NAV_N := 96                 # walk grid cells a side (NAV_CELL m each), centred on the player
const NAV_CELL := 1.0
const NAV_ROWS := 8               # grid rows probed a physics tick while it is rebuilt
const NAV_MOVE := 20.0            # m he moves from the grid's centre before it is rebuilt
const NAV_AGE := 6.0              # s before it is rebuilt anyway (things move: cars)
const PUFF_NEAR := 0.09           # a blood puff is at most this share of its distance from the camera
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
var force_crouch := false          # LOWLIGHT_ENEMY_CROUCH: every enemy crouches (pictures)
var nav: AStarGrid2D = null        # the walk grid round the player (`nav_path`), null until built
var nav_origin := Vector2.ZERO     # world xz of cell (0, 0)'s corner
var nav_heights := PackedFloat32Array()
var spot_stats := {"reached": 0, "cover": 0, "cover_sees": 0}   # enemy.gd `_pick_spot`, for tests
var nav_builds := 0                # for tests
var nav_ms := 0.0                  # time the last build took (all its ticks), for tests
var _nav_next: Dictionary = {}     # the grid being built: {"grid", "origin", "heights", "row", "y", "ms"}
var _nav_age := 0.0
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
	force_crouch = OS.get_environment("LOWLIGHT_ENEMY_CROUCH") != ""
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
			out.append({"node": e, "team": 1, "radius": BODY_R, "tall": e.tall_now(BODY_TALL), "street": true, "flesh": true, "hit": e.take_hit})
	for n in _near:
		if is_instance_valid(n) and not (victims.has(n) and victims[n]["state"] == "dead"):
			out.append({"node": n, "team": 3, "radius": BODY_R, "tall": 1.7, "street": true, "flesh": true, "hit": _person_hit.bind(n)})
	return out


## For foot.gd's aim (crosshair, assist, soft lock): {"node", "at" (chest), "radius", "vel", "kind" ("enemy" | "person")}.
func marks() -> Array:
	var out: Array = []
	for e in list:
		if is_instance_valid(e) and e.alive:
			out.append({"node": e, "at": e.global_position + Vector3(0, 1.25 * e.tall_now(1.0), 0), "radius": 0.45, "vel": e.velocity, "kind": "enemy"})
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
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for i in int(2 + amount * 2):
		var j := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08))
		var pos := at + j + dir * 0.1 * i
		var size := rng.randf_range(0.16, 0.28) * (0.6 + amount * 0.4)
		size = puff_size(size, pos, cam)
		if size > 0.0:
			weapons.puff(pos, rng.randf_range(0.35, 0.6), d2, Color(0.3, 0.015, 0.02), 0.95, size)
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


## A puff's size kept small next to the camera (first person, a hit on him): at most PUFF_NEAR of its distance,
## none closer than 0.35 m.
static func puff_size(size: float, pos: Vector3, cam: Camera3D) -> float:
	if cam == null:
		return size
	var d := cam.global_position.distance_to(pos)
	if d < 0.35:
		return 0.0
	return minf(size, d * PUFF_NEAR)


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
		anim.speed_scale = 0.0   # the clip stops where it was; enemy_pose.gd goes limp from there
	var pose = node.get("pose") if node.get("pose") != null else null
	if pose == null:   # a street person: a pose modifier of their own
		var skel: Skeleton3D = node.get("skeleton") if node.get("skeleton") != null else null
		if skel != null:
			pose = EnemyPose.new()
			pose.bind(skel, node)
			pose.limp_side = 1.0 if rng.randf() < 0.5 else -1.0
	bodies.append({"node": node, "t": 0.0, "axis": axis, "base": node.global_transform, "pooled": false, "pose": pose})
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


# --- the walk grid ------------------------------------------------------------------------------

## A walk grid (AStarGrid2D) NAV_N x NAV_N cells of NAV_CELL round the player, from physics probes: a cell is open
## where a ray finds a floor near his level and a box from 0.5 to 1.4 m over it touches nothing (kerbs and steps
## pass, walls, cars, railings and posts do not). Built over a few physics ticks (NAV_ROWS rows each) while enemies
## are up, rebuilt when he moves NAV_MOVE from its centre or after NAV_AGE s; the old grid serves meanwhile.
func _nav_tick(delta: float) -> void:
	if alive_count() == 0 or w.player == null:
		return
	_nav_age += delta
	var pp: Vector3 = w.player.global_position
	if _nav_next.is_empty():
		var centre := nav_origin + Vector2.ONE * NAV_N * NAV_CELL * 0.5
		if nav == null or Vector2(pp.x, pp.z).distance_to(centre) > NAV_MOVE or _nav_age > NAV_AGE:
			var g := AStarGrid2D.new()
			g.region = Rect2i(0, 0, NAV_N, NAV_N)
			g.cell_size = Vector2.ONE * NAV_CELL
			g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			g.update()
			var h := PackedFloat32Array()
			h.resize(NAV_N * NAV_N)
			var o := Vector2(snappedf(pp.x, 4.0), snappedf(pp.z, 4.0)) - Vector2.ONE * NAV_N * NAV_CELL * 0.5
			_nav_next = {"grid": g, "origin": o, "heights": h, "row": 0, "y": pp.y, "ms": 0.0}
		return
	var t0 := Time.get_ticks_usec()
	var g: AStarGrid2D = _nav_next["grid"]
	var o: Vector2 = _nav_next["origin"]
	var h: PackedFloat32Array = _nav_next["heights"]
	var ref: float = _nav_next["y"]
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [w.player.get_rid()]
	if w.player.vehicle != null:
		ex.append(w.player.vehicle.get_rid())
	for e in list:
		if is_instance_valid(e):
			ex.append(e.get_rid())
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.9, 0.6)
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = box
	sq.collision_mask = 1
	sq.exclude = ex
	var row: int = _nav_next["row"]
	for y in range(row, mini(row + NAV_ROWS, NAV_N)):
		for x in NAV_N:
			var c := o + (Vector2(x, y) + Vector2.ONE * 0.5) * NAV_CELL
			var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, ref + 1.9, c.y), Vector3(c.x, ref - 4.0, c.y), 1)
			q.exclude = ex
			var hit := space.intersect_ray(q)
			var open := false
			if not hit.is_empty() and (hit.normal as Vector3).y > 0.7 and absf(float(hit.position.y) - ref) < 1.6:
				var fy: float = hit.position.y
				h[y * NAV_N + x] = fy
				sq.transform = Transform3D(Basis(), Vector3(c.x, fy + 0.95, c.y))
				open = space.intersect_shape(sq, 1).is_empty()
			if not open:
				g.set_point_solid(Vector2i(x, y), true)
	_nav_next["row"] = row + NAV_ROWS
	_nav_next["ms"] = float(_nav_next["ms"]) + (Time.get_ticks_usec() - t0) / 1000.0
	if row + NAV_ROWS >= NAV_N:
		nav = g
		nav_origin = o
		nav_heights = h
		nav_ms = _nav_next["ms"]
		nav_builds += 1
		_nav_next = {}
		_nav_age = 0.0


func _nav_cell(p: Vector3) -> Vector2i:
	var f := (Vector2(p.x, p.z) - nav_origin) / NAV_CELL
	return Vector2i(floori(f.x), floori(f.y))


## True if the walk grid is built and `p` is on it.
func nav_covers(p: Vector3) -> bool:
	if nav == null:
		return false
	var c := _nav_cell(p)
	return c.x >= 0 and c.y >= 0 and c.x < NAV_N and c.y < NAV_N


## The nearest open cell within two of `c` (a body at a wall stands in a cell the probes call shut).
func _nav_open_near(c: Vector2i) -> Vector2i:
	if not nav.is_point_solid(c):
		return c
	for r in [1, 2]:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if nav.is_in_boundsv(n) and not nav.is_point_solid(n):
					return n
	return Vector2i(-1, -1)


## Corners of a walk from `from` to `to` over the grid (the last point is `to`), straightened where a straight line is
## open at knee and chest height. Empty if the grid does not cover both ends or has no way.
func nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not nav_covers(from) or not nav_covers(to):
		return out
	var a := _nav_open_near(_nav_cell(from))
	var b := _nav_open_near(_nav_cell(to))
	if a.x < 0 or b.x < 0:
		return out
	var ids: Array[Vector2i] = nav.get_id_path(a, b)
	if ids.is_empty():
		return out
	var pts: Array = []
	for c in ids:
		var xz := nav_origin + (Vector2(c) + Vector2.ONE * 0.5) * NAV_CELL
		pts.append(Vector3(xz.x, nav_heights[c.y * NAV_N + c.x], xz.y))
	pts.append(to)
	# String-pull: from each kept point, skip ahead to the farthest one in a clear straight line.
	var cur: Vector3 = from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not _walk_clear(cur, pts[j]):
			j -= 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


func _walk_clear(a: Vector3, b: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for hgt in [0.6, 1.4]:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, hgt, 0), b + Vector3(0, hgt, 0), 1)
		var ex: Array[RID] = []
		if w.player != null:
			ex.append(w.player.get_rid())
		q.exclude = ex
		if not space.intersect_ray(q).is_empty():
			return false
	return true


static func path_length(from: Vector3, path: PackedVector3Array) -> float:
	var d := 0.0
	var p := from
	for q in path:
		d += p.distance_to(q)
		p = q
	return d


func _physics_process(delta: float) -> void:
	if Game.paused or w == null:
		return
	_nav_tick(delta)


# --- the uniform ----------------------------------------------------------------------------------

## A vest skinned to the body: the torso's own triangles (those weighted to the spine bones), pushed out a little
## along their normals, in a dark cloth with a band of the side's colour across the chest (self-lit, so sides read at
## night). Law: dark slate with a teal band; Clinkers: dark oiled brown with an amber band.
func vest(body: Node3D, band: Color, side: String) -> void:
	var skel: Skeleton3D = body.skeleton
	var src: MeshInstance3D = null
	for c in skel.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).skin != null:
			src = c
			break
	if src == null or src.mesh == null:
		return
	var key := "%s:%s" % [src.mesh.get_instance_id(), side]
	if not _vests.has(key):
		_vests[key] = _vest_mesh(src, side)
	var mesh: ArrayMesh = _vests[key]
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.skin = src.skin
	skel.add_child(mi)
	mi.transform = src.transform
	mi.skeleton = mi.get_path_to(skel)
	if not _vest_mats.has(side):
		_vest_mats[side] = people._character(w.mat(_vest_tex(band, side), Vector2.ONE, Color.WHITE, 0.0))
	mi.material_override = _vest_mats[side]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


var _vests := {}
var _vest_mats := {}


func _vest_mesh(src: MeshInstance3D, _side: String) -> ArrayMesh:
	var arr: Array = src.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bones = arr[Mesh.ARRAY_BONES]
	var weights = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if verts.is_empty() or bones == null or weights == null or norms.is_empty():
		return null
	var per := int(bones.size() / verts.size())
	var skin: Skin = src.skin
	var torso := {}
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		if n == "":
			var bi := skin.get_bind_bone(i)
			var sk: Skeleton3D = src.get_parent()
			if bi >= 0 and sk != null:
				n = sk.get_bone_name(bi)
		if n.ends_with("Spine") or n.ends_with("Spine1") or n.ends_with("Spine2"):
			torso[i] = true
	if torso.is_empty():
		return null
	var keep := PackedByteArray()
	keep.resize(verts.size())
	var lo := INF
	var hi := -INF
	for v in verts.size():
		var share := 0.0
		for k in per:
			if torso.has(int(bones[v * per + k])):
				share += float(weights[v * per + k])
		keep[v] = 1 if share > 0.55 else 0
		if keep[v] == 1:
			lo = minf(lo, verts[v].y)
			hi = maxf(hi, verts[v].y)
	if idx.is_empty():
		idx.resize(verts.size())
		for i in verts.size():
			idx[i] = i
	var push := (hi - lo) * 0.035   # in the mesh's own units: the torso is about 0.45 m tall, so about 1.6 cm
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	var out_b := PackedInt32Array()
	var out_w := PackedFloat32Array()
	var remap := {}
	var out_i := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if keep[idx[t]] == 0 or keep[idx[t + 1]] == 0 or keep[idx[t + 2]] == 0:
			continue
		for k in 3:
			var v := idx[t + k]
			if not remap.has(v):
				remap[v] = out_v.size()
				out_v.append(verts[v] + norms[v] * push)
				out_n.append(norms[v])
				out_uv.append(Vector2(0.5 + atan2(verts[v].x, verts[v].z) / TAU, 1.0 - (verts[v].y - lo) / maxf(hi - lo, 0.001)))
				for j in per:
					out_b.append(int(bones[v * per + j]))
					out_w.append(weights[v * per + j])
			out_i.append(remap[v])
	if out_i.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = out_v
	a[Mesh.ARRAY_NORMAL] = out_n
	a[Mesh.ARRAY_TEX_UV] = out_uv
	a[Mesh.ARRAY_BONES] = out_b
	a[Mesh.ARRAY_WEIGHTS] = out_w
	a[Mesh.ARRAY_INDEX] = out_i
	var m := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return m


## The vest's cloth: dark, grained, seams down the sides, a band of the side's colour across the chest (alpha 0: lit)
## and a darker hem. 64 x 64; u runs round the body, v down it (0 at the shoulders).
func _vest_tex(band: Color, side: String) -> ImageTexture:
	var r := RandomNumberGenerator.new()
	r.seed = 7700 + (1 if side == "law" else 2)
	var base := Color(0.11, 0.13, 0.15) if side == "law" else Color(0.17, 0.12, 0.08)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var c := base.lightened(r.randf_range(-0.04, 0.06))
			var v := y / 63.0
			if v > 0.9:
				c = c.darkened(0.35)
			if (x % 32) < 2:
				c = c.darkened(0.3)
			var a := 1.0
			var lo := 0.3 if side == "law" else 0.42
			var hi := 0.4 if side == "law" else 0.47
			if v > lo and v < hi:
				c = Color(band.r, band.g, band.b).darkened(0.25 + r.randf() * 0.1)
				a = 0.0
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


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
		var base: Transform3D = b["base"]
		# The knees go (the limp pose comes in over the first 70%), then he topples, quicker at the end, with a
		# small settle as he lands.
		var limp := clampf(t / (FALL_TIME * 0.7), 0.0, 1.0)
		if b["pose"] != null and is_instance_valid(b["pose"]):
			b["pose"].dead = maxf(0.001, smoothstep(0.0, 1.0, limp))
		var k := clampf((t - FALL_TIME * 0.15) / (FALL_TIME * 0.85), 0.0, 1.0)
		k = k * k
		var settle := 0.0
		if t > FALL_TIME:
			settle = sin(clampf((t - FALL_TIME) / 0.25, 0.0, 1.0) * PI) * 0.06
		var turn := Basis((b["axis"] as Vector3), k * PI * 0.5 - settle)
		var sink := -0.12 * sin(limp * PI * 0.5) * (1.0 - k)   # the buckle drops him a little before he goes over
		(n as Node3D).global_transform = Transform3D(turn * base.basis, base.origin + Vector3(0, 0.14 * k + sink, 0))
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
## straight ahead from that distance (the first dead ahead, the rest stepped aside); LOWLIGHT_ENEMY_CROUCH=1 has them
## crouch; LOWLIGHT_ENEMY_DEAD=1 drops them all a moment after they come (bodies for pictures).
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
	if OS.get_environment("LOWLIGHT_ENEMY_DEAD") != "":   # pictures: they fall at once (shot from the player's side)
		await get_tree().create_timer(0.3).timeout
		for e in list.duplicate():
			if is_instance_valid(e) and e.alive:
				e.hurt(999.0, e.global_position + Vector3(0, 1.2, 0), (e.global_position - w.player.global_position).normalized(), false)
