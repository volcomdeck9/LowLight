extends CharacterBody3D
## One armed enemy on foot (enemies.gd makes them): a people.gd body (an npc.gd built through enemies.gd `make_body`)
## playing the hero's rifle_ / pistol_ clips, a gun from foot.gd's models in the right hand, a weapons.gd mount
## (team 1, street rounds), a coloured band round the chest (Law teal, CLINKER amber) so sides read at a glance.
##
## The mind is a small state machine, re-thought every THINK s:
## - "move": run to a chosen spot (`_pick_spot`: in range of him, in plain sight of his chest from standing height,
##   with something solid close by on his side for cover, clear of the others; flankers want spots off his facing);
## - "fight": stand at the spot facing him, shoot in bursts while he is in sight; after HOLD_MIN..HOLD_MAX s, when
##   hurt, or when he has been out of sight for LOST_MOVE s, pick a new spot (closer if he is hidden).
## Steering is straight at the spot with a look ahead (a ray at knee and chest height): blocked, it slides along;
## stuck, it gives the spot up. Rounds are aimed at his chest with an error that grows with distance and his speed
## and shrinks while they keep him in sight (`_aim_error`). No navmesh: across a building they get lost.

const SIDES := {
	"law": {"hp": 55.0, "guns": ["lantern", "wren", "lantern", "maul"], "band": Color(0.25, 0.95, 1.0), "skill": 1.0, "range": [9.0, 22.0]},
	"street": {"hp": 42.0, "guns": ["moth", "wren", "bellows", "maul", "cinder"], "band": Color(1.0, 0.55, 0.15), "skill": 1.5, "range": [6.0, 18.0]},
}
const RUN := 3.8
const WALK := 1.6
const GRAVITY := 18.0
const THINK := 0.25
const HOLD_MIN := 3.0
const HOLD_MAX := 7.0
const LOST_MOVE := 3.5
const REACT := 0.55          # s from first seeing him to the first round
const BURST := [3, 6]
const BURST_GAP := [0.5, 1.3]
const MAX_RATE := 6.0        # rounds a second at most, whatever the gun
const EYE := 1.55
const CHEST := 1.25
const SIGHT := 60.0          # m

var hub                      # enemies.gd
var side := "street"
var alive := true
var hp := 40.0
var gun := "wren"
var flanker := false
var pursuit := false         # heat.gd sent him: he leaves when the heat is gone
var since_seen := 99.0       # s since he was last in sight
var state := "move"
var anim: AnimationPlayer    # the body's (enemies.gd stops it when he falls)
var body: Node3D             # npc.gd node
var mount
var rng := RandomNumberGenerator.new()

var _spot := Vector3.INF
var _think := 0.0
var _hold := 0.0
var _seen_for := 0.0
var _burst := 0
var _burst_gap := 0.0
var _cool := 0.0
var _ammo := 0
var _reload := 0.0
var _flinch := 0.0
var _flinch_axis := Vector3.RIGHT
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _gun_mi: MeshInstance3D
var _muzzle := Vector3.ZERO  # in the gun's frame
var _hand := -1
var _elbow := -1
var _clip := ""
var _aim_dir := Vector3.FORWARD
var _err := Vector3.ZERO
var _two := true


func setup(enemies, which: String, seed_: int, flank: bool) -> void:
	hub = enemies
	side = which
	flanker = flank
	rng.seed = seed_
	var s: Dictionary = SIDES[side]
	hp = float(s["hp"])
	var guns: Array = s["guns"]
	gun = guns[rng.randi() % guns.size()]
	_two = bool(hub.w.foot.GUNS[gun]["two_hands"])
	_ammo = int(hub.w.foot.GUNS[gun]["mag"])
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50.0)
	body = hub.make_body(rng.randi(), self)
	anim = body.anim
	var skel: Skeleton3D = body.skeleton
	_hand = skel.find_bone("mixamorig_RightHand")
	_elbow = skel.find_bone("mixamorig_RightForeArm")
	# The gun: foot.gd's model, its muzzle meta.
	_gun_mi = MeshInstance3D.new()
	_gun_mi.mesh = hub.w.foot._meshes[gun]
	add_child(_gun_mi)
	_muzzle = hub.w.foot._spots[gun]["muzzle"]
	# A band round the chest in the side's colour.
	var chest := skel.find_bone("mixamorig_Spine2")
	if chest >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = skel.get_bone_name(chest)
		skel.add_child(att)
		var band := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.37, 0.055, 0.29) / maxf(body.get_child(0).scale.x, 0.001)
		band.mesh = box
		band.material_override = hub.w.mat(_flat_tex(s["band"]), Vector2.ONE, Color.WHITE, 0.9)
		att.add_child(band)
	mount = hub.w.combat.weapons.make_mount(self, Vector3(0, 1.3, 0.5), {gun: -1}, 1)
	mount.street = true
	mount.spread_mult = float(s["skill"]) * 1.6
	_last_pos = global_position
	_think = rng.randf() * THINK
	rotation.y = atan2(hub.w.player.global_position.x - global_position.x, hub.w.player.global_position.z - global_position.z) if hub.w.player != null else 0.0


static func _flat_tex(c: Color) -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(c.r, c.g, c.b, 1.0))
	return ImageTexture.create_from_image(img)


## weapons.gd: a round (or foot.gd's fists) hit him.
func take_hit(damage: float, at: Vector3, _how: String, m) -> void:
	if not alive:
		return
	var head: bool = at.y - global_position.y > hub.HEAD_FROM - 0.05
	var dir: Vector3 = hub.w.combat.weapons.hit_dir
	hurt(damage * (hub.HEAD_MULT if head else 1.0), at, dir, m != null and m.team == 0)


func hurt(damage: float, at: Vector3, dir: Vector3, by_player: bool) -> void:
	if not alive:
		return
	hp -= damage
	hub.blood(at, dir, 1.0)
	hub._sound("hit_body", at)
	since_seen = minf(since_seen, 1.0)   # he knows where it came from
	_flinch = 0.28
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	_flinch_axis = Vector3.UP.cross(flat).normalized() if flat.length() > 0.1 else Vector3.RIGHT
	velocity += flat * 1.6
	if hp <= 0.0:
		_die(dir, by_player)
	elif state == "fight" and rng.randf() < 0.45:
		state = "move"   # hurt: get out of the line of fire
		_spot = _pick_spot()


func _die(dir: Vector3, by_player: bool) -> void:
	alive = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	hub.w.combat.weapons.drop_mount(mount)
	set_physics_process(false)
	# The gun drops beside him.
	var drop := _gun_mi.global_transform
	_gun_mi.top_level = true
	_gun_mi.global_transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5),
		Vector3(drop.origin.x, global_position.y + 0.04, drop.origin.z) + Vector3(dir.x, 0, dir.z).normalized() * 0.4)
	hub.enemy_down(self, dir, by_player)


# --- mind ---------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Game.paused or not alive:
		return
	var p = hub.w.player
	if p == null:
		return
	var target: Node3D = p.vehicle if p.vehicle != null else p
	var chest: Vector3 = target.global_position + Vector3(0, CHEST if p.vehicle == null else 0.8, 0)
	var eye := global_position + Vector3(0, EYE, 0)
	_think -= delta
	if _think <= 0.0:
		_think = THINK
		var sees := eye.distance_to(chest) < SIGHT and _clear(eye, chest, target)
		if sees:
			since_seen = 0.0
		else:
			since_seen += THINK
		_seen_for = _seen_for + THINK if sees else 0.0
		_decide(chest)
	if _flinch > 0.0:
		_flinch -= delta
	var to_him := chest - eye
	var want := Vector3.ZERO
	var facing := Vector3(to_him.x, 0, to_him.z).normalized()
	if state == "move" and _spot != Vector3.INF:
		var d := _spot - global_position
		d.y = 0.0
		if d.length() < 0.5:
			state = "fight"
			_hold = rng.randf_range(HOLD_MIN, HOLD_MAX)
		else:
			want = _steer(d.normalized()) * (RUN if d.length() > 2.0 else WALK)
			if since_seen > 1.0 or want.length() < 0.1:
				facing = want.normalized() if want.length() > 0.1 else facing
	if _flinch > 0.0:
		want *= 0.2
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, 20.0 * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if facing.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), minf(1.0, 9.0 * delta))
	# Stuck on something: give the spot up.
	if state == "move":
		if global_position.distance_to(_last_pos) < RUN * delta * 0.25:
			_stuck += delta
		else:
			_stuck = maxf(0.0, _stuck - delta)
		if _stuck > 1.2:
			_stuck = 0.0
			_spot = _pick_spot()
	_last_pos = global_position
	_shoot(delta, chest, p)
	_animate(flat.length())


func _decide(chest: Vector3) -> void:
	if hub.passive:   # pictures and tests: they stand and watch
		_spot = global_position
		state = "fight"
		_hold = 99.0
		return
	if _spot == Vector3.INF:
		_spot = _pick_spot()
		state = "move"
		return
	if state == "fight":
		_hold -= THINK
		var far: float = global_position.distance_to(chest)
		var rng_band: Array = SIDES[side]["range"]
		if _hold <= 0.0 or since_seen > LOST_MOVE or far > float(rng_band[1]) * 1.5 or far < 3.0:
			_spot = _pick_spot()
			state = "move"


## A spot to fight from: sampled round him, scored.
func _pick_spot() -> Vector3:
	var p = hub.w.player
	if p == null:
		return global_position
	var him: Vector3 = p.global_position
	var space := get_world_3d().direct_space_state
	var band: Array = SIDES[side]["range"]
	var lost := since_seen > LOST_MOVE
	var heading: Vector3 = -p.global_transform.basis.z
	var best := Vector3.INF
	var best_score := -INF
	var from_him := global_position - him
	var base_ang := atan2(from_him.x, from_him.z)
	for i in 14:
		var ang := base_ang + rng.randf_range(-1.2, 1.2)
		if flanker:
			ang = base_ang + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.8, 1.7)
		var dist := rng.randf_range(float(band[0]), float(band[1]))
		if lost:
			dist = minf(dist, global_position.distance_to(him) * 0.7)
		var c := him + Vector3(sin(ang), 0, cos(ang)) * dist
		# Ground there, near his level.
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 3.0, 0), c - Vector3(0, 4.0, 0))
		q.exclude = [get_rid(), p.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(float(hit.position.y) - global_position.y) > 1.2:
			continue
		c = hit.position
		# The way there must be open (straight: there is no navmesh).
		if not _open(global_position + Vector3(0, 0.6, 0), c + Vector3(0, 0.6, 0)) or not _open(global_position + Vector3(0, 1.4, 0), c + Vector3(0, 1.4, 0)):
			continue
		var score := 0.0
		var sees := _open(c + Vector3(0, EYE, 0), him + Vector3(0, CHEST, 0))
		score += 4.0 if sees else -3.0
		# Cover: something solid within 1.6 m toward him at waist height.
		var toward := (him - c)
		toward.y = 0.0
		if _open(c + Vector3(0, 0.9, 0), c + Vector3(0, 0.9, 0) + toward.normalized() * 1.6) == false:
			score += 2.0
		if flanker:
			var off := Vector3(c.x - him.x, 0, c.z - him.z).normalized()
			score += 2.0 * (1.0 - absf(off.dot(Vector3(heading.x, 0, heading.z).normalized())))
		for e in hub.list:
			if e != self and is_instance_valid(e) and e.alive and e._spot != Vector3.INF and e._spot.distance_to(c) < 3.0:
				score -= 3.0
		score -= global_position.distance_to(c) * 0.05
		if score > best_score:
			best_score = score
			best = c
	return best if best != Vector3.INF else global_position


func _open(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	var ex: Array[RID] = [get_rid()]
	if hub.w.player != null:
		ex.append(hub.w.player.get_rid())
		if hub.w.player.vehicle != null:
			ex.append(hub.w.player.vehicle.get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _clear(eye: Vector3, chest: Vector3, _target: Node3D) -> bool:
	return _open(eye, chest)


## Straight at the spot, sliding along whatever stands in the way.
func _steer(dir: Vector3) -> Vector3:
	var at := global_position + Vector3(0, 0.7, 0)
	if _open(at, at + dir * 1.2):
		return dir
	for turn in [0.7, -0.7, 1.4, -1.4]:
		var d := dir.rotated(Vector3.UP, turn)
		if _open(at, at + d * 1.2):
			return d
	return Vector3.ZERO


# --- the gun ------------------------------------------------------------------------------------

func _shoot(delta: float, chest: Vector3, p) -> void:
	_cool -= delta
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_ammo = int(hub.w.foot.GUNS[gun]["mag"])
		return
	if hub.passive or since_seen > 0.3 or _seen_for < REACT or _flinch > 0.0 or Game.health <= 0.0:
		return
	if state == "move" and global_position.distance_to(_spot) > 2.0 and rng.randf() < 0.7:
		return   # mostly no shooting on the run
	if _burst <= 0:
		_burst_gap -= delta
		if _burst_gap > 0.0:
			return
		_burst = rng.randi_range(BURST[0], BURST[1])
		_err = _aim_error(chest, p)
	if _cool > 0.0:
		return
	var spec: Dictionary = hub.w.combat.weapons.WEAPONS[gun]
	var muzzle: Vector3 = _gun_mi.global_transform * _muzzle
	mount.muzzle = global_transform.affine_inverse() * muzzle
	var aim := (chest + _err - muzzle).normalized()
	mount.wait[gun] = 0.0
	if hub.w.combat.weapons.fire(mount, gun, aim):
		_aim_dir = aim
		_cool = 1.0 / minf(float(spec["rate"]), MAX_RATE)
		_burst -= 1
		_ammo -= 1
		hub.w.combat.weapons.glow_now(muzzle, 0.09, Color(1.0, 0.8, 0.4, 1.2))
		_err = _err.lerp(Vector3.ZERO, 0.25) + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.1, 0.2), rng.randf_range(-0.15, 0.15))
		if _burst <= 0:
			_burst_gap = rng.randf_range(BURST_GAP[0], BURST_GAP[1])
		if _ammo <= 0:
			_reload = float(hub.w.foot.GUNS[gun]["reload"]) * 1.3
			_burst = 0


## How far off his chest this burst is aimed: more at range and when he moves, less the longer he has been in sight.
func _aim_error(chest: Vector3, p) -> Vector3:
	var dist := global_position.distance_to(chest)
	var moving: float = (p.velocity as Vector3).length() if p.get("velocity") != null else 0.0
	var r := (0.25 + dist * 0.045) * (1.0 + moving * 0.18) * float(SIDES[side]["skill"]) / (1.0 + minf(_seen_for, 6.0) * 0.12)
	return Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.8), rng.randf_range(-1, 1)) * r


# --- the body -----------------------------------------------------------------------------------

func _animate(speed: float) -> void:
	var kind := "rifle_" if _two else "pistol_"
	var c := kind + "idle"
	if _reload > 0.0:
		c = kind + "reload"
	elif speed > 2.4:
		c = kind + "run"
	elif speed > 0.4:
		c = kind + "walk"
	elif since_seen < 1.0:
		c = kind + ("fire" if _cool > -0.3 else "aim")
	var name := "gun_" + c
	if name != _clip and anim.has_animation(name):
		_clip = name
		anim.play(name, 0.2)
		anim.speed_scale = 1.0
		if c.ends_with("run") or c.ends_with("walk"):
			anim.speed_scale = clampf(speed / (RUN if c.ends_with("run") else WALK * 1.5), 0.6, 1.4)


func _process(_delta: float) -> void:
	if not alive or _hand < 0:
		return
	var skel: Skeleton3D = body.skeleton
	var hand: Vector3 = skel.global_transform * skel.get_bone_global_pose(_hand).origin
	var elbow: Vector3 = skel.global_transform * skel.get_bone_global_pose(_elbow).origin
	var along := (hand - elbow).normalized()
	if since_seen < 1.0 and _reload <= 0.0 and hub.w.player != null:
		var aim_at: Vector3 = hub.w.player.global_position + Vector3(0, CHEST, 0)
		along = (aim_at - hand).normalized()
	var up := Vector3.UP if absf(along.y) < 0.95 else global_transform.basis.z
	_gun_mi.global_transform = Transform3D(Basis.looking_at(along, up), hand + along * 0.08)
	# A hit jolts the body back for a moment.
	if _flinch > 0.0:
		body.transform.basis = Basis(global_transform.basis.inverse() * _flinch_axis, -sin(_flinch / 0.28 * PI) * 0.25)
	else:
		body.transform.basis = Basis()
