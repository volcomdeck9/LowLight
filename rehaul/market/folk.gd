extends Node3D
## The market's people: vendors at work, diners eating, browsers, pairs talking, walkers who stop at stalls and step round
## each other and the player. Bodies and clips are the game's (scripts/people.gd); work and eating are the arms posed on
## top of a standing or sitting clip. Places come from source/build.py ("people" in market.json).

const People := preload("res://scripts/people.gd")
const IDLES := {"m": ["stand", "pose_pk_m_idle", "pose_pk_g_weight_shift", "pose_pk_sad_idle"],
	"f": ["stand", "pose_pk_f_idle", "pose_pk_g_weight_shift", "pose_pk_happy_idle"]}
const TALK := ["pose_pk_g_acknowledging", "pose_pk_g_happy_hand_gesture", "pose_pk_g_dismissing_gesture", "pose_pk_g_hard_head_nod",
	"pose_pk_g_head_nod_yes", "pose_pk_g_shaking_head_no", "pose_pk_g_thoughtful_head_shake", "pose_pk_g_lengthy_head_nod"]
const LANE := 1.55          # m either side of the middle that walkers keep to
const ENDS := [-37.0, 0.2]  # where they turn round (z)
const STALLS := 4.02        # m from one stall to the next, the first at z -2.6

## Turns the head (and half as much the neck) towards something, over whatever clip is playing.
class Glance extends SkeletonModifier3D:
	var bones: Array = []   # [bone, share]
	var want := 0.0         # radians left (+) or right
	var now := 0.0

	func _process_modification() -> void:
		now = lerpf(now, want, 1.0 - exp(-5.0 * get_process_delta_time()))
		if absf(now) < 0.01:
			return
		var sk := get_skeleton()
		var up := (sk.global_basis.inverse() * Vector3.UP).normalized()
		for b: Array in bones:
			var p := sk.get_bone_global_pose(b[0])
			sk.set_bone_global_pose(b[0], Transform3D(Basis(up, now * float(b[1])) * p.basis, p.origin))

## Puts the hands where they are wanted: upper arm and forearm turned so the wrist gets there, elbow low and out.
class Hands extends SkeletonModifier3D:
	var arms := {}          # side -> [upper arm, forearm, hand]
	var at := {"Right": Vector3.ZERO, "Left": Vector3.ZERO}      # world
	var weight := {"Right": 0.0, "Left": 0.0}
	var tool: Node3D        # chopsticks: held in the right hand, pointing at `aim`
	var aim := Vector3.ZERO

	func _process_modification() -> void:
		var sk := get_skeleton()
		var into := sk.global_transform.affine_inverse()
		for side: String in arms:
			var w: float = weight[side]
			if w < 0.01:
				continue
			var up: int = arms[side][0]
			var fore: int = arms[side][1]
			var hand: int = arms[side][2]
			var a := sk.get_bone_global_pose(up).origin
			var b := sk.get_bone_global_pose(fore).origin
			var c := sk.get_bone_global_pose(hand).origin
			var l1 := a.distance_to(b)
			var l2 := b.distance_to(c)
			var to := c.lerp(into * at[side], w) - a
			var d := clampf(to.length(), absf(l1 - l2) * 1.05 + 0.001, (l1 + l2) * 0.985)
			var dir := to.normalized()
			var out := (into.basis * Vector3.DOWN).normalized()
			var spread := (a - sk.get_bone_global_pose(arms["Left" if side == "Right" else "Right"][0]).origin).normalized()
			var pole := out + spread * 0.28
			pole = (pole - dir * pole.dot(dir)).normalized()
			var cs := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
			var elbow := a + dir * l1 * cs + pole * l1 * sqrt(1.0 - cs * cs)
			_point(sk, up, fore, elbow - a)
			_point(sk, fore, hand, a + dir * d - elbow)
			var tip: int = arms[side][3]
			if tip >= 0 and tool != null:   # an eater's hand follows the sticks or the bowl instead of hanging as the clip had it
				var to_food := into * aim - sk.get_bone_global_pose(hand).origin
				_point(sk, hand, tip, to_food.normalized() + pole * (0.25 if side == "Right" else 0.0))
		if tool != null:
			var h := sk.global_transform * sk.get_bone_global_pose(arms["Right"][2]).origin
			tool.global_position = h
			if h.distance_to(aim) > 0.02:
				tool.look_at(aim, Vector3.UP if absf((aim - h).normalized().y) < 0.95 else Vector3.RIGHT)

	func _point(sk: Skeleton3D, bone: int, child: int, want: Vector3) -> void:
		var p := sk.get_bone_global_pose(bone)
		var have := sk.get_bone_global_pose(child).origin - p.origin
		sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(have.normalized(), want.normalized())) * p.basis, p.origin))


var all: Array = []            # one Dictionary a person
var player: Node3D
var _maker
var _rng := RandomNumberGenerator.new()
var _blocks: Array = []        # [x, z, radius]: tables, the cart, whoever stands in the lane
var _clock := 0.0


func setup(stand, dress: Callable, list: Array, boxes: Array) -> void:
	if not People.available():
		return
	_rng.seed = 4711
	_maker = People.new(stand)
	for b: Dictionary in boxes:
		if absf(b["p"][0]) < 2.0 and float(b["p"][2]) < 0.0 and float(b["d"][0]) < 2.0:
			_blocks.append([float(b["p"][0]), float(b["p"][2]), 0.95])
	for d: Dictionary in list:
		_add(d, dress)


func _add(d: Dictionary, dress: Callable) -> void:
	var who: Dictionary = _maker.person(_rng)
	while _wrong(who["outfit"], d["a"]):
		(who["model"] as Node).free()
		who = _maker.person(_rng)
	var model: Node3D = who["model"]
	var skel: Skeleton3D = model.get_node("Skeleton3D")
	dress.call(model)
	var holder := Node3D.new()
	add_child(holder)
	holder.add_child(model)
	var tall := -INF
	var low := INF
	for b in skel.get_bone_count():
		var y := skel.get_bone_global_rest(b).origin.y
		tall = maxf(tall, y)
		low = minf(low, y)
	var s := (1.62 if who["sex"] == "f" else 1.74) / maxf(tall - low, 0.01) * _rng.randf_range(0.97, 1.03)
	model.scale = Vector3.ONE * s
	var p := {"a": d["a"], "d": d, "sex": who["sex"], "holder": holder, "model": model, "skel": skel, "low": {}, "clip": "",
		"anim": model.find_children("*", "AnimationPlayer", true, false)[0], "face": deg_to_rad(180.0 + float(d["f"])),
		"next": _rng.randf_range(2.0, 12.0), "phase": _rng.randf() * TAU, "care": _rng.randf_range(0.0, 6.0), "caring": false}
	holder.position = Vector3(d["p"][0], d["p"][1], d["p"][2])
	holder.rotation.y = p["face"]
	var g := Glance.new()
	for n: String in ["Neck", "Head"]:
		var b := _bone(skel, n)
		if b >= 0:
			g.bones.append([b, 0.35 if n == "Neck" else 0.55])
	skel.add_child(g)
	p["glance"] = g
	match d["a"]:
		"walk":
			var i: int = People.walk_choices(who["sex"])[0]
			p["walk"] = "walk_%d" % i
			p["pace"] = float((who["walks"][i] as Animation).get_meta("speed", 1.2)) * s
			p["way"] = -1.0 if absf(float(d["f"])) < 90.0 else 1.0
			p["lane"] = holder.position.x
			p["state"] = "walk"
			p["speed"] = p["pace"]
			_play(p, p["walk"])
		"sit":
			_play(p, "pose_sit_idle")
			_arms(p)
			var h := _bone(skel, "Hips")
			p["model"].position.y += float(d["seat"]) + 0.12 - (model.transform * skel.transform * skel.get_bone_global_pose(h)).origin.y
			p["bite"] = _rng.randf_range(0.0, 5.0)
			var sticks := Node3D.new()
			for k in 2:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.006, 0.006, 0.21)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("5a3418")
				bm.material = mat
				mi.mesh = bm
				mi.position = Vector3(-0.012 + 0.024 * k, 0.0, -0.135)
				mi.rotation.y = 0.05 - 0.1 * k
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sticks.add_child(mi)
			add_child(sticks)
			(p["hands"] as Hands).tool = sticks
		"vend":
			_play(p, _idle(p))
			if not (d["tasks"] as Array).is_empty():
				_arms(p)
				p["job"] = 0
		"talk":
			_play(p, TALK[_rng.randi() % TALK.size()])
		_:
			_play(p, _idle(p))
	(p["anim"] as AnimationPlayer).seek(_rng.randf() * (p["anim"] as AnimationPlayer).current_animation_length, true)
	_solid(holder)
	if d["a"] != "walk" and absf(holder.position.x) < 2.3 and holder.position.z < 0.0:
		_blocks.append([holder.position.x, holder.position.z, 0.42])
	all.append(p)


## Market clothes only; no ties behind a counter.
func _wrong(outfit: String, does: String) -> bool:
	if outfit.contains("scrubs") or outfit.contains("guard") or outfit.contains("flight"):
		return true
	return does == "vend" and outfit in ["m_pants2", "m_pants3", "m_pants5", "m_pants6"] and _rng.randf() < 0.8


func _solid(holder: Node3D) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.22
	cap.height = 1.6
	c.shape = cap
	c.position.y = 0.85
	b.add_child(c)
	holder.add_child(b)


static func _bone(skel: Skeleton3D, suffix: String) -> int:
	for b in skel.get_bone_count():
		if skel.get_bone_name(b).trim_prefix("mixamorig_").trim_prefix("mixamorig:") == suffix:
			return b
	return -1


## The first joint of a finger, to know which way a hand points; -1 if the body has none.
static func _finger(skel: Skeleton3D, side: String) -> int:
	for n: String in ["HandMiddle1", "HandIndex1", "Hand_end"]:
		var b := _bone(skel, side + n)
		if b >= 0:
			return b
	var kids := skel.get_bone_children(_bone(skel, side + "Hand"))
	return kids[0] if not kids.is_empty() else -1


func _arms(p: Dictionary) -> void:
	var h := Hands.new()
	for side: String in ["Right", "Left"]:
		h.arms[side] = [_bone(p["skel"], side + "Arm"), _bone(p["skel"], side + "ForeArm"), _bone(p["skel"], side + "Hand"), _finger(p["skel"], side)]
	(p["skel"] as Skeleton3D).add_child(h)
	p["hands"] = h


func _idle(p: Dictionary) -> String:
	var pool: Array = IDLES[p["sex"]]
	return pool[_rng.randi() % pool.size()]


## Changes clip with a blend, and eases the model to the height that clip stands at.
func _play(p: Dictionary, clip: String) -> void:
	var anim: AnimationPlayer = p["anim"]
	if not anim.has_animation(clip):
		clip = "stand"
	if p["clip"] == clip:
		return
	if not (p["low"] as Dictionary).has(clip):
		p["low"][clip] = _lowest(p, clip)
	anim.play(clip, 0.0 if p["clip"] == "" else 0.35)
	if p["clip"] == "":
		p["model"].position.y = -float(p["low"][clip])
	p["clip"] = clip


## The lowest a foot goes in a clip, read from the clip on a spare pose so nobody on show is disturbed.
func _lowest(p: Dictionary, clip: String) -> float:
	var anim: AnimationPlayer = p["anim"]
	var was: String = p["clip"]
	var at := anim.current_animation_position if was != "" else 0.0
	anim.play(clip, 0.0)
	var skel: Skeleton3D = p["skel"]
	var low := INF
	for i in 10:
		anim.seek(anim.current_animation_length * i / 10.0, true)
		for b in skel.get_bone_count():
			low = minf(low, (skel.transform * skel.get_bone_global_pose(b)).origin.y)
	if was != "":
		anim.play(was, 0.0)
		anim.seek(at, true)
	return low * (p["model"] as Node3D).scale.y


func _process(delta: float) -> void:
	_clock += delta
	for p: Dictionary in all:
		var h: Node3D = p["holder"]
		if p["a"] != "sit":
			p["model"].position.y = lerpf(p["model"].position.y, -float(p["low"][p["clip"]]), 1.0 - exp(-8.0 * delta))
		match p["a"]:
			"walk": _walk(p, delta)
			"vend": _vend(p, delta)
			"sit": _eat(p, delta)
			"talk":
				p["next"] -= delta
				if p["next"] < 0.0:
					p["next"] = _rng.randf_range(2.5, 6.0)
					_play(p, TALK[_rng.randi() % TALK.size()] if _rng.randf() < 0.7 else _idle(p))
			_:
				p["next"] -= delta
				if p["next"] < 0.0:
					p["next"] = _rng.randf_range(7.0, 18.0)
					_play(p, _idle(p))
		h.rotation.y = lerp_angle(h.rotation.y, p["face"], 1.0 - exp(-4.5 * delta))
		_notice(p, delta)


## Now and then someone near looks at the player as he goes by, for a second or two, then loses interest.
func _notice(p: Dictionary, delta: float) -> void:
	var g: Glance = p["glance"]
	p["care"] -= delta
	if player == null:
		return
	var h: Node3D = p["holder"]
	var to := player.global_position - h.global_position
	to.y = 0.0
	var side := angle_difference(h.rotation.y, atan2(to.x, to.z))
	var near := to.length() < 3.4 and absf(side) < 1.75
	if p["care"] < 0.0:
		p["caring"] = near and not p["caring"] and _rng.randf() < 0.75
		p["care"] = _rng.randf_range(1.4, 3.2) if p["caring"] else _rng.randf_range(1.5, 6.0)
	g.want = clampf(side, -1.15, 1.15) if p["caring"] and near else 0.0


func _vend(p: Dictionary, delta: float) -> void:
	var tasks: Array = p["d"]["tasks"]
	p["next"] -= delta
	if tasks.is_empty():
		if p["next"] < 0.0:
			p["next"] = _rng.randf_range(6.0, 14.0)
			_play(p, _idle(p))
		return
	if p["next"] < 0.0:   # on to the next job, or a breather with the arms down
		p["next"] = _rng.randf_range(6.0, 13.0)
		p["job"] = -1 if int(p["job"]) >= 0 and _rng.randf() < 0.3 else _rng.randi() % tasks.size()
	var hands: Hands = p["hands"]
	var busy: bool = int(p["job"]) >= 0 and not p["caring"]
	if int(p["job"]) >= 0:
		var t: Dictionary = tasks[p["job"]]
		p["face"] = deg_to_rad(180.0 + float(t["f"]))
		p["phase"] += delta * float(t["w"]) * TAU * (1.0 if busy else 0.0)
		var c := _v(t["c"])
		var f: float = p["phase"]
		var left := (p["holder"] as Node3D).global_basis.x
		var ready := absf(angle_difference((p["holder"] as Node3D).rotation.y, p["face"])) < 0.4
		hands.at["Right"] = c + _v(t["u"]) * cos(f) + _v(t["v"]) * sin(f) + Vector3.UP * float(t["l"]) * (1.0 + sin(f * 2.0)) - left * 0.06
		hands.at["Left"] = c + left * 0.34 - _v(t["v"]).normalized() * 0.03
		busy = busy and ready
	hands.weight["Right"] = move_toward(hands.weight["Right"], 1.0 if busy else 0.0, delta * 2.2)
	hands.weight["Left"] = move_toward(hands.weight["Left"], 0.85 if busy else 0.0, delta * 1.8)


## A mouthful: down to the bowl, up, a chew, and now and then a rest.
func _eat(p: Dictionary, delta: float) -> void:
	p["bite"] += delta
	if p["bite"] > 5.2:
		p["bite"] = _rng.randf_range(-2.5, 0.0)
	var t: float = maxf(0.0, p["bite"])
	var up := smoothstep(1.2, 2.0, t) * (1.0 - smoothstep(2.7, 3.5, t))
	var h: Node3D = p["holder"]
	var front := h.global_basis.z
	var left := h.global_basis.x
	var bowl := _v(p["d"]["bowl"])
	var skel: Skeleton3D = p["skel"]
	var mouth := (skel.global_transform * skel.get_bone_global_pose(_bone(skel, "Head"))).origin + front * 0.10 - Vector3.UP * 0.045
	var hands: Hands = p["hands"]
	var dip := Vector3.UP * 0.015 * sin(p["bite"] * 9.0) * (1.0 - up)
	hands.at["Right"] = (bowl - front * 0.13 + Vector3.UP * 0.13 - left * 0.09 + dip).lerp(mouth + front * 0.10 - left * 0.11 - Vector3.UP * 0.15, up)
	hands.aim = bowl.lerp(mouth, up)
	hands.at["Left"] = bowl + left * 0.11 - front * 0.02
	hands.weight["Right"] = 1.0
	hands.weight["Left"] = 0.9


func _walk(p: Dictionary, delta: float) -> void:
	var h: Node3D = p["holder"]
	var at := h.position
	var goal_speed := 0.0
	var way: float = p["way"]
	match p["state"]:
		"walk":
			goal_speed = p["pace"]
			var x := _clear_lane(p)
			p["next"] -= delta
			if p["next"] < 0.0:
				# Passing the middle of a stall: stop and look, if there is room at the counter.
				var i := roundi((-at.z - 2.6) / STALLS)
				if absf(-at.z - 2.6 - i * STALLS) < 0.12 and i >= 0 and i < 9:
					p["next"] = _rng.randf_range(3.0, 14.0)
					var side := signf(at.x) if absf(at.x) > 0.2 else (1.0 if _rng.randf() < 0.5 else -1.0)
					if _rng.randf() < 0.6 and _room_at(p, Vector3(side * 1.95, 0, at.z)):
						p["state"] = "over"
						p["spot"] = Vector3(side * 1.95, 0.0, at.z + way * 0.5)
						return
			var dx := clampf((x - at.x) * 1.3, -0.65, 0.65)
			if _blocked(p):
				goal_speed = 0.0
				dx = 0.0
			p["speed"] = move_toward(p["speed"], goal_speed, 3.2 * delta)
			if p["speed"] > 0.1:
				p["face"] = atan2(dx * minf(1.0, p["speed"]), way * p["speed"])
			h.position.x += dx * minf(1.0, p["speed"]) * delta
			h.position.z += way * float(p["speed"]) * delta
			if (way < 0.0 and h.position.z < ENDS[0]) or (way > 0.0 and h.position.z > ENDS[1]):
				p["way"] = -way
				p["lane"] = clampf(-float(p["lane"]) + _rng.randf_range(-0.3, 0.3), -1.3, 1.3)
		"over", "back":
			var to: Vector3 = (p["spot"] as Vector3) - at
			to.y = 0.0
			if to.length() < 0.12:
				p["speed"] = 0.0
				if p["state"] == "over":
					p["state"] = "look"
					p["wait"] = _rng.randf_range(4.0, 11.0)
					p["face"] = PI * 0.5 * signf(at.x)
				else:
					p["state"] = "walk"
				return
			p["speed"] = move_toward(p["speed"], 0.0 if _blocked(p) else float(p["pace"]) * 0.75, 2.5 * delta)
			p["face"] = atan2(to.x, to.z)
			h.position += to.normalized() * minf(float(p["speed"]) * delta, to.length())
		"look":
			p["wait"] -= delta
			if p["wait"] < 0.0:
				p["state"] = "back"
				p["spot"] = Vector3(float(p["lane"]), 0.0, at.z + way * 1.1)
	if p["speed"] > 0.12:
		_play(p, p["walk"])
		(p["anim"] as AnimationPlayer).speed_scale = clampf(float(p["speed"]) / float(p["pace"]), 0.5, 1.2)
	else:
		(p["anim"] as AnimationPlayer).speed_scale = 1.0
		if p["clip"] == p["walk"]:
			_play(p, _idle(p))


## Where across the lane to walk: his own line, moved aside for whatever is ahead.
func _clear_lane(p: Dictionary) -> float:
	var at: Vector3 = (p["holder"] as Node3D).position
	var x: float = p["lane"]
	var things := _blocks.duplicate()
	if player != null:
		things.append([player.global_position.x, player.global_position.z, 0.40])
	for q: Dictionary in all:
		if q["a"] == "walk" and q != p:
			things.append([(q["holder"] as Node3D).position.x, (q["holder"] as Node3D).position.z, 0.40])
	for t: Array in things:
		var ahead := (float(t[1]) - at.z) * float(p["way"])
		var need := float(t[2]) + 0.34
		if ahead > -0.3 and ahead < 2.6 and absf(x - float(t[0])) < need:
			var right := float(t[0]) + need
			var left := float(t[0]) - need
			if right > LANE:
				x = left
			elif left < -LANE:
				x = right
			else:
				x = right if absf(right - at.x) < absf(left - at.x) else left
	return clampf(x, -LANE, LANE)


## The player (or someone) right in front of his feet.
func _blocked(p: Dictionary) -> bool:
	var h: Node3D = p["holder"]
	var ahead := h.basis.z
	var near: Array = [] if player == null else [player.global_position]
	for q: Dictionary in all:
		if q != p and q["a"] == "walk" and q["way"] == p["way"]:
			near.append((q["holder"] as Node3D).position)
	for o: Vector3 in near:
		var to := o - h.position
		to.y = 0.0
		if to.length() < 0.72 and to.normalized().dot(ahead) > 0.55:
			return true
	return false


func _room_at(p: Dictionary, spot: Vector3) -> bool:
	for b: Array in _blocks:
		if Vector2(spot.x - float(b[0]), spot.z - float(b[1])).length() < 0.85:
			return false
	for q: Dictionary in all:
		if q != p and Vector2(spot.x - q["holder"].position.x, spot.z - q["holder"].position.z).length() < 0.9:
			return false
	return true


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
