extends Node3D
## One hostile machine: an unmanned drone, interceptor or gunship. combat.gd spawns them for an
## encounter and removes them; weapons.gd carries their guns and missiles.
##
## They fly like the player's JET mode: always along the nose at a speed of their own, turning
## no faster than their `turn` rate, banking into the turn. A small state machine decides where
## the nose should go: PATROL (wander round the encounter's anchor until the player comes near),
## PURSUE (lead pursuit onto the player's tail; ATTACK is pursuing with the player in the gun cone),
## EVADE (break turns and jinks when the player sits on their tail or a missile is inbound),
## EXTEND (fly through and away after an overshoot) and REGROUP (back to the anchor when badly
## hurt). Whatever the state wants, `_avoid` bends it away from the ground, the sea, downtown's
## towers (combat.gd's tower grid), the ceiling and the airspace limit first.
## Add an enemy by adding an entry to BOGEYS and its parts to `PARTS`.

const Tex := preload("res://scripts/textures.gd")

## hp, radius (m, for hits), speed [patrol, top] m/s, turn rad/s, aim_error rad (how far off a
## burst wanders), reaction s (between decisions), aggression 0..1 (stays in a fight hurt),
## evade 0..1 (chance to break when threatened), guns (weapons.gd names, one mount each at
## `muzzles`), missiles (seekers carried), fire_range m, fire_cone rad (how far off the nose a gun
## may aim), min_alt m above ground or sea, pieces of wreckage, colours, engines (glow points).
const BOGEYS := {
	"drone": {"name": "TICK", "label": "DRONE", "hp": 24.0, "radius": 2.4, "speed": [34.0, 50.0], "turn": 1.2,
		"aim_error": 0.05, "reaction": 0.6, "aggression": 0.6, "evade": 0.25, "guns": ["pulse"],
		"muzzles": [Vector3(0, 0, 0.9)], "missiles": 0, "fire_range": 450.0, "fire_cone": 0.18, "min_alt": 25.0,
		"pieces": 3, "paint": Color(0.5, 0.52, 0.58), "accent": Color(1.0, 0.25, 0.7), "engines": [Vector3(0, -0.35, -0.3)],
		"engine_size": 0.6},
	"interceptor": {"name": "VANE", "label": "INTERCEPTOR", "hp": 100.0, "radius": 3.4, "speed": [45.0, 82.0], "turn": 1.35,
		"aim_error": 0.03, "reaction": 0.35, "aggression": 0.85, "evade": 0.7, "guns": ["repeater"],
		"muzzles": [Vector3(0, 0, 3.2)], "missiles": 2, "fire_range": 560.0, "fire_cone": 0.12, "min_alt": 30.0,
		"pieces": 5, "paint": Color(0.66, 0.68, 0.74), "accent": Color(0.2, 0.9, 1.0), "engines": [Vector3(0, 0, -2.75)],
		"engine_size": 0.9},
	"gunship": {"name": "CARAPACE", "label": "GUNSHIP", "hp": 340.0, "radius": 7.5, "speed": [22.0, 30.0], "turn": 0.35,
		"aim_error": 0.06, "reaction": 0.8, "aggression": 1.0, "evade": 0.0, "guns": ["turret", "turret"],
		"muzzles": [Vector3(0, 1.9, 3.6), Vector3(0, -1.9, -0.4)], "missiles": 0, "fire_range": 650.0, "fire_cone": 3.2,
		"min_alt": 60.0, "pieces": 8, "paint": Color(0.46, 0.48, 0.42), "accent": Color(1.0, 0.55, 0.15),
		"engines": [Vector3(3.6, -0.4, -4.3), Vector3(-3.6, -0.4, -4.3)], "engine_size": 1.4},
}
## Low-poly parts, nose along +Z: [material, shape, ...]. Shapes: "box" centre, size;
## "plate" outline (x, z) points, y, thickness; "fin" side profile (z, y) points, x, half thickness.
## Materials: hull (paint), trim (dark), glow (accent, self-lit).
const PARTS := {
	"drone": [
		["hull", "box", Vector3(0, 0, 0), Vector3(1.0, 0.5, 1.4)],
		["glow", "box", Vector3(0, 0, 0.72), Vector3(0.5, 0.22, 0.1)],
		["trim", "plate", [Vector2(-1.5, -1.3), Vector2(-1.2, -1.6), Vector2(1.5, 1.3), Vector2(1.2, 1.6)], 0.0, 0.14],
		["trim", "plate", [Vector2(1.2, -1.6), Vector2(1.5, -1.3), Vector2(-1.2, 1.6), Vector2(-1.5, 1.3)], 0.0, 0.14],
		["glow", "box", Vector3(1.45, 0.1, 1.45), Vector3(0.9, 0.06, 0.9)],
		["glow", "box", Vector3(-1.45, 0.1, 1.45), Vector3(0.9, 0.06, 0.9)],
		["glow", "box", Vector3(1.45, 0.1, -1.45), Vector3(0.9, 0.06, 0.9)],
		["glow", "box", Vector3(-1.45, 0.1, -1.45), Vector3(0.9, 0.06, 0.9)],
	],
	"interceptor": [
		["hull", "plate", [Vector2(0, 3.2), Vector2(0.55, 1.0), Vector2(0.6, -2.4), Vector2(-0.6, -2.4), Vector2(-0.55, 1.0)], 0.0, 0.7],
		["hull", "plate", [Vector2(0.5, 0.8), Vector2(0.5, -2.0), Vector2(3.4, -2.2), Vector2(3.4, -1.6)], 0.0, 0.12],
		["hull", "plate", [Vector2(-0.5, 0.8), Vector2(-3.4, -1.6), Vector2(-3.4, -2.2), Vector2(-0.5, -2.0)], 0.0, 0.12],
		["trim", "fin", [Vector2(-1.2, 0.3), Vector2(-2.4, 0.3), Vector2(-2.6, 1.5), Vector2(-2.0, 1.5)], 0.45, 0.05],
		["trim", "fin", [Vector2(-1.2, 0.3), Vector2(-2.4, 0.3), Vector2(-2.6, 1.5), Vector2(-2.0, 1.5)], -0.45, 0.05],
		["trim", "box", Vector3(0, 0.42, 1.1), Vector3(0.5, 0.22, 1.1)],
		["glow", "box", Vector3(0, 0, -2.45), Vector3(0.9, 0.45, 0.1)],
		["glow", "box", Vector3(3.4, 0, -1.9), Vector3(0.08, 0.12, 0.7)],
		["glow", "box", Vector3(-3.4, 0, -1.9), Vector3(0.08, 0.12, 0.7)],
	],
	"gunship": [
		["hull", "box", Vector3(0, 0, 0), Vector3(5.0, 2.4, 10.0)],
		["hull", "plate", [Vector2(0, 7.5), Vector2(-2.5, 5.0), Vector2(2.5, 5.0)], 0.0, 2.0],
		["trim", "box", Vector3(3.6, -0.4, -1.0), Vector3(1.6, 1.6, 6.0)],
		["trim", "box", Vector3(-3.6, -0.4, -1.0), Vector3(1.6, 1.6, 6.0)],
		["trim", "box", Vector3(0, 1.6, 2.5), Vector3(1.6, 0.8, 1.6)],
		["trim", "box", Vector3(0, -1.6, -1.5), Vector3(1.6, 0.8, 1.6)],
		["hull", "box", Vector3(0, 1.7, 3.5), Vector3(0.22, 0.22, 1.6)],
		["hull", "box", Vector3(0, -1.7, -0.5), Vector3(0.22, 0.22, 1.6)],
		["glow", "box", Vector3(3.6, -0.4, -4.05), Vector3(1.2, 1.2, 0.1)],
		["glow", "box", Vector3(-3.6, -0.4, -4.05), Vector3(1.2, 1.2, 0.1)],
		["glow", "box", Vector3(2.52, 0.4, 0.0), Vector3(0.05, 0.22, 8.0)],
		["glow", "box", Vector3(-2.52, 0.4, 0.0), Vector3(0.05, 0.22, 8.0)],
	],
}
const DETECT := 1500.0          # m: a player craft this close is engaged
const PATROL_RADIUS := 260.0    # m round the anchor
const CITY_CLEAR := 45.0        # m kept above the city's land on top of min_alt (its lower buildings)
const LOOK_AHEAD := [0.7, 1.4, 2.2]   # s ahead the tower grid is checked
const PROBE_EVERY := 6          # ticks between rays along the nose
const BURST := 1.2              # s of fire...
const PAUSE := 0.8              # ...then a breath
const MISSILE_WAIT := 9.0       # s between seeker launches
const OVERSHOOT := 55.0         # m: closer than this, it flies through and extends
const TAIL_CONE := 0.26         # rad: the player's nose this close to pointing at it is a threat
const BANK_GAIN := 1.1          # bank per rad/s of turn
const MAX_BANK := 1.3
const CEILING := 320.0          # car.gd's CEILING: nothing flies above it

var combat                      # combat.gd
var w                           # the world
var kind := ""
var spec := {}
var hp := 0.0
var radius := 2.0
var nose := Vector3.FORWARD
var speed := 30.0
var velocity := Vector3.ZERO    # read by missiles and the lead computation
var roll := 0.0
var state := "patrol"
var anchor := Vector3.ZERO
var mounts: Array = []          # weapons.gd Mounts: one per gun, then the seekers
var seeker                      # the missile mount, if it carries any
var lock := 0.0                 # seconds the player has sat in its missile cone
var alive := true
var crashed := false
var _waypoint := Vector3.ZERO
var _think := 0.0
var _state_clock := 0.0
var _burst := 0.0
var _missile_wait := 3.0
var _noise := Vector2.ZERO
var _noise_clock := 0.0
var _jink := 1.0
var _avoid := Vector3.ZERO
var _avoid_clock := 0.0
var _probe := 0
var _want := Vector3.FORWARD
var _up := Vector3.UP
var rng := RandomNumberGenerator.new()


## Builds the mesh for one kind of machine (shared by every one of that kind).
static func make_mesh(world, rng: RandomNumberGenerator, which: String) -> ArrayMesh:
	var s: Dictionary = BOGEYS[which]
	var mats := {
		"hull": world.mat(Tex.noise(rng, s["paint"], 0.05)),
		"trim": world.mat(Tex.noise(rng, Color(0.08, 0.08, 0.1), 0.03)),
		"glow": world.mat(Tex.noise(rng, s["accent"], 0.0), Vector2.ONE, Color.WHITE, 1.0),
	}
	for key in ["hull", "trim"]:
		(mats[key] as ShaderMaterial).set_shader_parameter("ambient", Vector3(0.8, 0.76, 0.88))   # lifted: they must read against the night sky at 320 x 240
	var mesh := ArrayMesh.new()
	for key in mats:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in PARTS[which]:
			if part[0] != key:
				continue
			match part[1]:
				"box":
					_box(st, part[2], part[3])
				"plate":
					_solid(st, PackedVector2Array(part[2]), func(p: Vector2, h: float) -> Vector3: return Vector3(p.x, float(part[3]) + h * float(part[4]), p.y))
				"fin":
					_solid(st, PackedVector2Array(part[2]), func(p: Vector2, h: float) -> Vector3: return Vector3(float(part[3]) + h * float(part[4]) * 2.0, p.y, p.x))
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[key])
	return mesh


static func _box(st: SurfaceTool, c: Vector3, size: Vector3) -> void:
	var h := size / 2.0
	var outline := PackedVector2Array([Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)])
	_solid(st, outline, func(p: Vector2, k: float) -> Vector3: return c + Vector3(p.x, k * size.y, p.y))


## A closed prism: the outline at k = -0.5 and k = +0.5 (`at` places a point), joined by sides.
## Faces are wound to point away from the prism's middle, so it reads under back-face culling.
static func _solid(st: SurfaceTool, outline: PackedVector2Array, at: Callable) -> void:
	var mid: Vector3 = (at.call(outline[0], 0.0) + at.call(outline[outline.size() / 2], 0.0)) / 2.0
	var tris := Geometry2D.triangulate_polygon(outline)
	for k in [-0.5, 0.5]:
		for i in range(0, tris.size(), 3):
			_tri(st, at.call(outline[tris[i]], k), at.call(outline[tris[i + 1]], k), at.call(outline[tris[i + 2]], k), mid)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_tri(st, at.call(a, -0.5), at.call(b, -0.5), at.call(b, 0.5), mid)
		_tri(st, at.call(a, -0.5), at.call(b, 0.5), at.call(a, 0.5), mid)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, mid: Vector3) -> void:
	var n := (b - a).cross(c - a)
	# Godot's front faces are clockwise seen from outside: flip the ones that face inward.
	if n.dot((a + b + c) / 3.0 - mid) > 0.0:
		var t := b
		b = c
		c = t
	st.set_uv(Vector2(a.x + a.z, a.y) * 0.25)
	st.add_vertex(a)
	st.set_uv(Vector2(b.x + b.z, b.y) * 0.25)
	st.add_vertex(b)
	st.set_uv(Vector2(c.x + c.z, c.y) * 0.25)
	st.add_vertex(c)


func setup(owner_combat, which: String, mesh: Mesh, at: Vector3, heading: Vector3, centre: Vector3, seed_value: int) -> void:
	combat = owner_combat
	w = combat.w
	kind = which
	spec = BOGEYS[which]
	hp = spec["hp"]
	radius = spec["radius"]
	anchor = centre
	rng.seed = seed_value
	nose = heading.normalized()
	speed = spec["speed"][0]
	position = at
	var body := MeshInstance3D.new()
	body.mesh = mesh
	add_child(body)
	var guns: Array = spec["guns"]
	var muzzles: Array = spec["muzzles"]
	for i in guns.size():
		mounts.append(combat.weapons.make_mount(self, muzzles[i], {guns[i]: -1}, 1))
	if int(spec["missiles"]) > 0:
		seeker = combat.weapons.make_mount(self, Vector3(0, -0.5, 0), {"seeker": spec["missiles"]}, 1)
		mounts.append(seeker)
	_think = rng.randf() * float(spec["reaction"])
	_waypoint = _new_waypoint()
	_pose(0.0)


func remove() -> void:
	alive = false
	for m in mounts:
		combat.weapons.drop_mount(m)
	mounts.clear()
	queue_free()


## A hit from the player's weapons (weapons.gd calls this through combat.gd's target list).
func take_hit(damage: float, at: Vector3, _how: String, _by) -> void:
	if not alive:
		return
	hp -= damage
	if hp <= 0.0:
		combat.bogey_down(self, false)
	elif state == "patrol":
		state = "pursue"     # shot at, it fights back
		_state_clock = 0.0


func _physics_process(delta: float) -> void:
	if Game.paused or not alive:
		return
	var started := Time.get_ticks_usec()
	_fly(delta)
	if combat != null:
		combat.busy_usec += Time.get_ticks_usec() - started


func _fly(delta: float) -> void:
	var player: Variant = combat.player_craft()
	_think -= delta
	if _think <= 0.0:
		_think = float(spec["reaction"]) * rng.randf_range(0.6, 1.0)
		_decide(player)
	_state_clock += delta
	_want = _steer(player)
	_want = _avoid_all(_want, delta)
	var before := global_position
	_turn(_want, delta)
	_set_speed(player, delta)
	velocity = nose * speed
	global_position += velocity * delta
	_pose(delta)
	if _hit_world(before, global_position):
		crashed = true
		combat.bogey_down(self, true)
		return
	if player != null and state in ["pursue", "evade", "extend"]:
		_fire(player, delta)
	for e in spec["engines"]:
		combat.weapons.glow_now(global_transform * (e as Vector3), spec["engine_size"], Color(1.0, 0.6, 0.3, 1.1))


# --- deciding ------------------------------------------------------------------------------

func _decide(player) -> void:
	if player == null:
		if state != "patrol" and state != "regroup":
			state = "regroup"
			_state_clock = 0.0
		if state == "regroup" and global_position.distance_to(anchor) < PATROL_RADIUS:
			state = "patrol"
		return
	var to: Vector3 = player.global_position - global_position
	var dist := to.length()
	match state:
		"patrol", "regroup":
			if dist < DETECT and (state == "patrol" or _state_clock > 4.0):
				state = "pursue"
				_state_clock = 0.0
		"pursue":
			if dist < OVERSHOOT and nose.dot(to) < 0.0:
				_enter("extend")
			elif _threatened(player, dist) and rng.randf() < float(spec["evade"]):
				_enter("evade")
				_jink = 1.0 if rng.randf() < 0.5 else -1.0
			elif hp < float(spec["hp"]) * 0.25 and rng.randf() > float(spec["aggression"]):
				_enter("regroup")
		"evade":
			if _state_clock > rng.randf_range(2.5, 4.0):
				_enter("pursue")
			elif fmod(_state_clock, 1.2) < float(spec["reaction"]):
				_jink = -_jink
		"extend":
			if _state_clock > 2.5 or dist > 300.0:
				_enter("pursue")


func _enter(next: String) -> void:
	state = next
	_state_clock = 0.0


## The player sits behind it with the nose on it, or a missile is coming.
func _threatened(player, dist: float) -> bool:
	if combat.weapons.incoming(self) > 0:
		return true
	if dist > 500.0:
		return false
	var from_player: Vector3 = (global_position - player.global_position).normalized()
	return combat.player_nose().angle_to(from_player) < TAIL_CONE


# --- flying --------------------------------------------------------------------------------

## Where the state wants the nose.
func _steer(player) -> Vector3:
	match state:
		"patrol":
			if global_position.distance_to(_waypoint) < 60.0 or _state_clock > 25.0:
				_waypoint = _new_waypoint()
				_state_clock = 0.0
			return (_waypoint - global_position).normalized()
		"regroup":
			return (anchor - global_position).normalized()
		"extend":
			return (nose + Vector3(0, 0.15, 0)).normalized()
		"evade":
			var side := nose.cross(Vector3.UP).normalized()
			return (nose * 0.3 + side * _jink + Vector3(0, 0.35 * _jink, 0)).normalized()
	if player == null:
		return (anchor - global_position).normalized()
	# Pursue: lead the player by part of the time it takes to close.
	var pv: Vector3 = player.velocity
	var to: Vector3 = player.global_position - global_position
	var lead := clampf(to.length() / maxf(speed, 20.0), 0.0, 2.0) * 0.6
	return (to + pv * lead).normalized()


func _new_waypoint() -> Vector3:
	var a := rng.randf() * TAU
	var r := rng.randf_range(0.3, 1.0) * PATROL_RADIUS
	return anchor + Vector3(cos(a) * r, rng.randf_range(-40.0, 50.0), sin(a) * r)


func _turn(want: Vector3, delta: float) -> void:
	var angle := nose.angle_to(want)
	var most: float = float(spec["turn"]) * delta
	var before := nose
	if angle > 0.0001:
		nose = nose.slerp(want, minf(1.0, most / angle)).normalized()
	# Bank into the turn: positive yaw (about +Y) is to the left, positive roll to the right.
	var yaw_rate := before.cross(nose).y / maxf(delta, 0.0001)
	roll = lerpf(roll, clampf(-yaw_rate * BANK_GAIN * 3.0, -MAX_BANK, MAX_BANK), minf(1.0, 3.0 * delta))


func _set_speed(player, delta: float) -> void:
	var lo: float = spec["speed"][0]
	var hi: float = spec["speed"][1]
	var target := lo
	if state == "evade" or state == "extend":
		target = hi
	elif state == "pursue" and player != null:
		var dist: float = player.global_position.distance_to(global_position)
		target = hi if dist > 350.0 else clampf(player.velocity.length() + 4.0, lo, hi)
	speed = move_toward(speed, target, 12.0 * delta)


func _pose(_delta: float) -> void:
	if absf(nose.y) < 0.97:
		_up = Vector3.UP
	var b := Basis.looking_at(nose, _up, true)
	_up = b.y
	global_transform.basis = b * Basis(Vector3.BACK, roll)


## Bends `want` away from anything it would fly into. Ground and sea first, then towers,
## then whatever the ray along the nose finds, then the ceiling and the airspace edge.
func _avoid_all(want: Vector3, delta: float) -> Vector3:
	var p := global_position
	var ahead := p + nose * speed * 1.5
	var floor_y := maxf(_floor_at(p), _floor_at(ahead))
	if p.y < floor_y + 20.0:
		want.y = maxf(want.y, clampf((floor_y + 20.0 - p.y) / 40.0, 0.25, 0.9))
	if nose.y < 0.0 and p.y - floor_y < -nose.y * speed * 3.0:
		want = (want + Vector3.UP * 1.5).normalized()
	for t in LOOK_AHEAD:
		var box: Variant = combat.tower_at(p + nose * speed * float(t))
		if box != null:
			var top: float = (box as AABB).end.y
			if top < p.y + 60.0:
				_avoid = Vector3.UP * 2.0 + nose
			else:
				var away: Vector3 = p - (box as AABB).get_center()
				away.y = 0.0
				_avoid = away.normalized() * 2.0 + Vector3(0, 0.3, 0)
			_avoid_clock = 1.0
			break
	_probe -= 1
	if _probe <= 0:
		_probe = PROBE_EVERY
		var reach := maxf(80.0, speed * 2.5)
		var query := PhysicsRayQueryParameters3D.create(p, p + nose * reach)
		query.exclude = combat.ray_exclude()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			_avoid = (hit.normal as Vector3) * 2.0 + Vector3.UP
			_avoid_clock = 1.2
	if _avoid_clock > 0.0:
		_avoid_clock -= delta
		want = (want + _avoid).normalized()
	if p.y > CEILING - 50.0:
		want.y = minf(want.y, -0.25)
	var off: Vector3 = p - w.island.centre
	off.y = 0.0
	if off.length() > w.island.AIRSPACE - 220.0:
		want = (want - off.normalized() * 1.5).normalized()
	return want.normalized()


## Lowest height it should fly at over `p`: min_alt over the sea or the Heights' ground, more
## over the city's land, whose ordinary buildings the tower grid does not hold.
func _floor_at(p: Vector3) -> float:
	var g: float = w.terrain_at(p)
	if is_nan(g):
		return float(spec["min_alt"])
	if g == 0.0 and w.on_ground_area(p) and (w.heights == null or not w.heights.covers(p)):
		return float(spec["min_alt"]) + CITY_CLEAR
	return g + float(spec["min_alt"])


func _hit_world(a: Vector3, b: Vector3) -> bool:
	if b.y < 0.0:
		return true
	if b.y > 300.0:
		return false
	var query := PhysicsRayQueryParameters3D.create(a, b + (b - a).normalized() * radius * 0.5)
	query.exclude = combat.ray_exclude()
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# --- shooting ------------------------------------------------------------------------------

func _fire(player, delta: float) -> void:
	_noise_clock -= delta
	if _noise_clock <= 0.0:
		_noise_clock = 0.5
		var e: float = spec["aim_error"]
		_noise = Vector2(rng.randf_range(-e, e), rng.randf_range(-e, e))
	_burst += delta
	if fmod(_burst, BURST + PAUSE) > BURST:
		return
	var target: Vector3 = player.global_position
	var range_m: float = spec["fire_range"]
	if global_position.distance_to(target) > range_m:
		lock = 0.0
		return
	for m in mounts:
		if m == seeker:
			continue
		var from: Vector3 = m.origin()
		var round_speed: float = combat.weapons.WEAPONS[m.full.keys()[0]]["speed"]
		var lead: Vector3 = target + player.velocity * (from.distance_to(target) / round_speed)
		var aim := (lead - from).normalized()
		if aim.angle_to(nose) > float(spec["fire_cone"]):
			continue
		var side := aim.cross(Vector3.UP).normalized()
		aim = aim.rotated(side, _noise.y).rotated(Vector3.UP, _noise.x)
		combat.weapons.fire(m, m.full.keys()[0], aim)
	_try_missile(player, delta)


func _try_missile(player, delta: float) -> void:
	if seeker == null or not seeker.has("seeker"):
		return
	_missile_wait -= delta
	var spec_m: Dictionary = combat.weapons.WEAPONS["seeker"]
	var to: Vector3 = player.global_position - global_position
	if to.length() < float(spec_m["lock_range"]) and nose.angle_to(to) < float(spec_m["lock_cone"]):
		lock += delta
	else:
		lock = maxf(0.0, lock - delta * 2.0)
	if lock >= float(spec_m["lock_time"]) and _missile_wait <= 0.0:
		combat.weapons.fire(seeker, "seeker", nose, player)
		_missile_wait = MISSILE_WAIT
		lock = 0.0
