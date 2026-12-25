extends Node3D
## The market's people: vendors at work, diners eating, browsers, pairs talking, walkers who stop at stalls and step round
## each other and the player. Bodies and clips are the game's (scripts/people.gd); on top of the clip go feet that stay put, a
## back that bends to what the hands do, and hands with a tool in them (motion.gd). A vendor's work is a list of beats in
## `_beat`: where the tip of the tool goes next, how long it takes and how long it stays. Places come from source/build.py ("people" in market.json).

const People := preload("res://scripts/people.gd")
const Motion := preload("res://rehaul/market/motion.gd")
const IDLES := {"m": ["stand", "pose_pk_m_idle", "pose_pk_g_weight_shift"],
	"f": ["stand", "pose_pk_f_idle", "pose_pk_g_weight_shift", "pose_pk_happy_idle"]}
const SAYS := ["pose_pk_g_acknowledging", "pose_pk_g_happy_hand_gesture", "pose_pk_g_dismissing_gesture", "pose_pk_g_hard_head_nod"]
const HEARS := ["pose_pk_g_head_nod_yes", "pose_pk_g_lengthy_head_nod", "pose_pk_g_thoughtful_head_shake", "pose_pk_g_shaking_head_no"]
const TURN := 3.1           # rad/s: how fast anyone turns on the spot
const NEAR := 24.0          # m from the player: past this only the clips play
const FEET := 13.0          # m: past this nobody can see a foot slide
## What is in the right hand, by trade and by which of its jobs; and in the left.
const TOOLS := {"noodle": ["ladle", "cloth"], "fish": ["scoop"], "parts": ["driver"], "grill": ["tongs"], "tea": ["pot", ""]}
const LEFT := {"noodle": ["bowl", ""], "tea": ["cup", ""]}
const LANE := 1.55          # m either side of the middle that walkers keep to
const ENDS := [-37.0, 0.2]  # where they turn round (z)
const STALLS := 4.02        # m from one stall to the next, the first at z -2.6

var all: Array = []            # one Dictionary a person
var player: Node3D
var _maker
var _rng := RandomNumberGenerator.new()
var _blocks: Array = []        # [x, z, radius]: tables, the cart, whoever stands in the lane
var _clock := 0.0
var _moves := RandomNumberGenerator.new()    # how they move; apart from _rng, so who they are stays as it was


func setup(stand, dress: Callable, list: Array, boxes: Array) -> void:
	if not People.available():
		return
	_rng.seed = 4711
	_moves.seed = 90210
	_maker = People.new(stand)
	for b: Dictionary in boxes:
		if absf(b["p"][0]) < 2.0 and float(b["p"][2]) < 0.0 and float(b["d"][0]) < 2.0:
			_blocks.append([float(b["p"][0]), float(b["p"][2]), 0.95])
	for d: Dictionary in list:
		_add(d, dress)
	for p: Dictionary in all:      # who talks to whom
		if p["a"] == "talk" and not p.has("with"):
			for q: Dictionary in all:
				if q != p and q["a"] == "talk" and p["holder"].position.distance_to(q["holder"].position) < 1.6:
					var chat := {"who": p["holder"], "left": 0.0}
					p["with"] = q["holder"]
					q["with"] = p["holder"]
					p["chat"] = chat
					q["chat"] = chat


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
		"high": tall - low, "next": _rng.randf_range(2.0, 12.0), "phase": _rng.randf() * TAU, "care": _rng.randf_range(0.0, 6.0), "caring": false}
	holder.position = Vector3(d["p"][0], d["p"][1], d["p"][2])
	holder.rotation.y = p["face"]
	p["hold"] = 0.0
	p["browse"] = _moves.randf_range(0.5, 4.0)
	p["lean"] = _moves.randf_range(-0.03, 0.09)     # how he carries himself
	p["gaze"] = Vector2.ZERO
	match d["a"]:
		"walk":
			var i: int = People.walk_choices(who["sex"])[_moves.randi() % (People.walk_choices(who["sex"]) as Array).size()]
			p["walk"] = "walk_%d" % i
			p["pace"] = float((who["walks"][i] as Animation).get_meta("speed", 1.2)) * s
			p["stride"] = p["pace"]                        # what the clip covers at its own rate
			p["pace"] = clampf(float(p["pace"]) * _moves.randf_range(0.90, 1.08), 0.8, 1.65)
			p["way"] = -1.0 if absf(float(d["f"])) < 90.0 else 1.0
			p["lane"] = holder.position.x
			p["state"] = "walk"
			p["speed"] = p["pace"]
			_play(p, p["walk"])
		"sit":
			_play(p, "pose_sit_idle")
			var h := _bone(skel, "Hips")
			p["model"].position.y += float(d["seat"]) + 0.15 - (model.transform * skel.transform * skel.get_bone_global_pose(h)).origin.y
			# Drawn up to the counter: on the front of the stool, elbows able to bend.
			var gap := Vector2(float(d["bowl"][0]) - holder.position.x, float(d["bowl"][2]) - holder.position.z).length()
			p["model"].position.z += clampf(gap - 0.42, 0.0, 0.14)
			p["bite"] = _rng.randf_range(0.0, 5.0)
			p["tools"] = {"right": _tool("sticks"), "left": null}
		"vend":
			_play(p, _idle(p))
			if not (d["tasks"] as Array).is_empty():
				p["job"] = 0
				p["kit"] = []
				for i in (d["tasks"] as Array).size():
					p["kit"].append([_tool((TOOLS.get(d["kind"], []) as Array)[i]), _tool((LEFT.get(d["kind"], ["", ""]) as Array)[i])])
				p["beat"] = 0
				p["tip"] = Vector3(0.0, 0.05, -0.12)
				p["tip_from"] = p["tip"]
				p["tip_to"] = p["tip"]
				p["left_at"] = Vector3(0.24, 0.02, -0.2)
				p["left_to"] = p["left_at"]
				p["t"] = 0.0
				p["move"] = 0.5
				p["stay"] = 0.0
				p["circle"] = 0.0
				p["ring"] = 0.0
		"talk":
			_play(p, _idle(p))
		_:
			_play(p, _idle(p))
	(p["anim"] as AnimationPlayer).seek(_rng.randf() * (p["anim"] as AnimationPlayer).current_animation_length, true)
	_rig(p)
	if d["a"] == "walk" and _moves.randf() < 0.45:
		p["bag"] = true
		(p["hands"] as Motion.Hands).other = _tool("bag")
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


## The layers over the clip: the back, then the hands (which start from where the back has put the shoulders), then feet.
func _rig(p: Dictionary) -> void:
	var sk: Skeleton3D = p["skel"]
	var torso := Motion.Torso.new()
	sk.add_child(torso)
	torso.setup(sk, p["holder"])
	torso.breath = 0.010
	p["torso"] = torso
	var hands := Motion.Hands.new()
	sk.add_child(hands)
	hands.setup(sk, p["holder"])
	p["hands"] = hands
	if p["a"] == "sit":
		hands.tool = p["tools"]["right"]
	else:
		var legs := Motion.Legs.new()
		sk.add_child(legs)
		legs.setup(sk, p["holder"])
		p["legs"] = legs


## Small things to hold, a few boxes and cylinders each. A tool's business end is along -Z.
func _tool(kind: String) -> Node3D:
	if kind == "":
		return null
	var n := Node3D.new()
	var steel := _stuff(Color("8d9092"), 0.35, 0.8)
	var wood := _stuff(Color("5a3418"), 0.7, 0.0)
	var pale := _stuff(Color("c9c2b2"), 0.35, 0.0)
	match kind:
		"sticks":
			for k in 2:
				_part(n, _box(0.006, 0.006, 0.21), wood, Vector3(-0.012 + 0.024 * k, 0.0, -0.135), Vector3(0.0, 0.05 - 0.1 * k, 0.0))
		"ladle":
			_part(n, _box(0.014, 0.007, 0.30), steel, Vector3(0.0, 0.0, -0.10))
			_part(n, _tube(0.045, 0.03, 0.035), steel, Vector3(0.0, -0.01, -0.27))
		"cloth":
			_part(n, _box(0.13, 0.025, 0.11), _stuff(Color("6d6a5e"), 1.0, 0.0), Vector3(0.0, -0.01, -0.09))
			_part(n, _box(0.09, 0.02, 0.06), _stuff(Color("7a7668"), 1.0, 0.0), Vector3(0.02, 0.005, -0.05), Vector3(0.1, 0.5, 0.1))
		"scoop":
			_part(n, _box(0.02, 0.02, 0.10), wood, Vector3(0.0, 0.0, -0.03))
			_part(n, _box(0.085, 0.006, 0.13), steel, Vector3(0.0, -0.012, -0.14))
			for k: float in [-0.04, 0.04]:
				_part(n, _box(0.005, 0.03, 0.13), steel, Vector3(k, 0.0, -0.14))
		"driver":
			_part(n, _tube(0.011, 0.011, 0.09), _stuff(Color("8a3a1c"), 0.5, 0.0), Vector3(0.0, 0.0, -0.02), Vector3(PI * 0.5, 0.0, 0.0))
			_part(n, _tube(0.003, 0.003, 0.09), steel, Vector3(0.0, 0.0, -0.11), Vector3(PI * 0.5, 0.0, 0.0))
		"tongs":
			for k: float in [-1.0, 1.0]:
				_part(n, _box(0.013, 0.005, 0.25), steel, Vector3(0.014 * k, 0.0, -0.13), Vector3(0.0, 0.05 * k, 0.0))
		"pot":
			_part(n, _tube(0.055, 0.065, 0.11), _stuff(Color("3a3230"), 0.4, 0.2), Vector3(0.0, -0.02, -0.12))
			_part(n, _tube(0.008, 0.013, 0.09), _stuff(Color("3a3230"), 0.4, 0.2), Vector3(0.0, 0.01, -0.21), Vector3(-1.0, 0.0, 0.0))
			_part(n, _box(0.014, 0.012, 0.09), wood, Vector3(0.0, 0.01, -0.03))
		"bowl":
			_part(n, _tube(0.075, 0.04, 0.055), pale, Vector3(0.0, 0.035, 0.0))
		"cup":
			_part(n, _tube(0.032, 0.026, 0.06), pale, Vector3(0.0, 0.03, 0.0))
		"bag":
			var tint: Color = [Color("5b5f5a"), Color("6b5a48"), Color("4a4f58"), Color("70685a")][_moves.randi() % 4]
			var film := _stuff(tint, 0.45, 0.0)
			_part(n, _box(0.11, 0.24, 0.22), film, Vector3(0.0, -0.30, 0.0))
			_part(n, _box(0.08, 0.07, 0.14), film, Vector3(0.0, -0.15, 0.0))
			for k: float in [-0.045, 0.045]:
				_part(n, _box(0.008, 0.14, 0.014), film, Vector3(0.0, -0.06, k), Vector3(k * 6.0, 0.0, 0.0))
	add_child(n)
	return n


func _part(to: Node3D, mesh: Mesh, mat: Material, at: Vector3, turn := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 18.0
	to.add_child(mi)


func _stuff(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func _tube(top: float, bottom: float, high: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = high
	m.radial_segments = 10
	m.rings = 1
	return m


static func _bone(skel: Skeleton3D, suffix: String) -> int:
	return Motion.bone(skel, suffix)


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
	anim.play(clip, 0.0 if p["clip"] == "" else 0.45)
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
	var eye := get_viewport().get_camera_3d() if player != null else null
	for p: Dictionary in all:
		var h: Node3D = p["holder"]
		# The layers run only for people in front of the camera, and their feet only close by.
		var far := 0.0 if player == null else h.position.distance_to(player.global_position)
		var front := eye == null or (h.position - eye.global_position).dot(-eye.global_basis.z) > -1.5
		var close := front and far < NEAR
		if front != bool(p.get("front", true)):      # nobody sees the ones behind: their clips wait
			p["front"] = front
			(p["anim"] as AnimationPlayer).active = front
		var feet := close and far < FEET
		if close != bool(p.get("close", true)):
			p["close"] = close
			(p["torso"] as SkeletonModifier3D).active = close
			(p["hands"] as SkeletonModifier3D).active = close
		if p.has("legs") and feet != bool(p.get("feet", true)):
			p["feet"] = feet
			(p["legs"] as Motion.Legs).active = feet
			(p["legs"] as Motion.Legs).reset()
		if p["a"] != "sit":
			p["model"].position.y = lerpf(p["model"].position.y, -float(p["low"][p["clip"]]), 1.0 - exp(-8.0 * delta))
		match p["a"]:
			"walk": _walk(p, delta)
			"vend": _vend(p, delta)
			"sit": _eat(p, delta)
			"talk": _talk(p, delta)
			_:
				p["next"] -= delta
				if p["next"] < 0.0:
					p["next"] = _rng.randf_range(7.0, 18.0)
					_play(p, _idle(p))
				_browse(p, delta)
		if p["a"] != "sit":   # a turn has a top speed, and eases in at the end
			var off := angle_difference(h.rotation.y, p["face"])
			h.rotation.y += clampf(off * 4.5, -TURN, TURN) * delta
			(p["legs"] as Motion.Legs).moving = p.get("speed", 0.0)
		_notice(p, delta)


## Now and then someone near looks at the player as he goes by, for a second or two, then loses interest.
func _notice(p: Dictionary, delta: float) -> void:
	var t: Motion.Torso = p["torso"]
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
	if p["caring"] and near:
		t.look = clampf(side - t.turn, -1.1, 1.1)
		t.nod = -t.bow * 0.7


## One speaks, with the hands, while the other listens and nods; then they change over.
func _talk(p: Dictionary, delta: float) -> void:
	var t: Motion.Torso = p["torso"]
	var h: Node3D = p["holder"]
	if not p.has("with"):
		return
	var chat: Dictionary = p["chat"]
	var to: Vector3 = (p["with"] as Node3D).position - h.position
	p["face"] = atan2(to.x, to.z)
	if chat["who"] == h:
		chat["left"] -= delta
		if chat["left"] < 0.0:
			chat["left"] = _moves.randf_range(3.0, 7.0)
			chat["who"] = p["with"]
			p["next"] = _moves.randf_range(0.2, 0.7)
	var speaks: bool = chat["who"] == h
	if speaks != bool(p.get("speaks", false)):
		p["speaks"] = speaks
		p["next"] = _moves.randf_range(0.0, 0.5)
	p["next"] -= delta
	if p["next"] < 0.0:
		p["next"] = _moves.randf_range(2.2, 4.0)
		if speaks:
			_play(p, SAYS[_moves.randi() % SAYS.size()])
		else:
			_play(p, HEARS[_moves.randi() % HEARS.size()] if _moves.randf() < 0.45 else _idle(p))
		# A speaker looks away to think; a listener mostly does not.
		p["gaze"] = Vector2(_moves.randf_range(-0.5, 0.5), _moves.randf_range(-0.08, 0.12)) if _moves.randf() < (0.4 if speaks else 0.12) else Vector2.ZERO
	t.bow = p["lean"] + (0.05 if speaks else 0.0)
	t.look = angle_difference(h.rotation.y, p["face"]) + float(p["gaze"].x)
	t.nod = p["gaze"].y


## At a counter: the eyes go over the goods, he leans in for a closer look, and picks at something now and then.
func _browse(p: Dictionary, delta: float) -> void:
	var t: Motion.Torso = p["torso"]
	var hands: Motion.Hands = p["hands"]
	var h: Node3D = p["holder"]
	p["browse"] -= delta
	if p["browse"] < 0.0:
		var what := _moves.randf()
		p["gaze"] = Vector2(_moves.randf_range(-0.6, 0.6), _moves.randf_range(0.12, 0.34))
		p["stoop"] = 0.0
		p["touch"] = false
		p["browse"] = _moves.randf_range(1.2, 3.2)
		if what < 0.30:
			p["stoop"] = _moves.randf_range(0.12, 0.26)
		elif what < 0.58:
			p["stoop"] = 0.14
			p["touch"] = true
			p["browse"] = _moves.randf_range(1.6, 2.6)
			p["thing"] = Vector3(-0.10 + float(p["gaze"].x) * 0.35, _moves.randf_range(1.02, 1.12), 0.50)
		elif what > 0.88:     # up and along the lane
			p["gaze"] = Vector2(_moves.randf_range(0.7, 1.0) * (1.0 if _moves.randf() < 0.5 else -1.0), -0.02)
	t.bow = float(p["lean"]) + float(p.get("stoop", 0.0))
	t.look = p["gaze"].x * 0.75
	t.turn = p["gaze"].x * 0.35
	t.nod = p["gaze"].y - float(p.get("stoop", 0.0)) * 0.3
	var on: bool = p.get("touch", false)
	if on:
		var goods: Vector3 = p["thing"]
		var tip := h.position + h.basis * goods
		hands.aim["Right"] = tip - Vector3.UP * 0.05
		hands.at["Right"] = tip - h.basis.z * 0.13 + Vector3.UP * (0.06 + 0.012 * sin(_clock * 3.0 + float(p["phase"])))
	hands.grip["Right"] = 0.35
	hands.weight["Right"] = move_toward(hands.weight["Right"], 1.0 if on else 0.0, delta * 1.7)


func _vend(p: Dictionary, delta: float) -> void:
	var tasks: Array = p["d"]["tasks"]
	var t: Motion.Torso = p["torso"]
	var h: Node3D = p["holder"]
	p["next"] -= delta
	if tasks.is_empty():          # calls to the lane, looks up and down it
		if p["next"] < 0.0:
			p["next"] = _rng.randf_range(4.0, 9.0)
			_play(p, SAYS[_moves.randi() % 3] if _moves.randf() < 0.45 else _idle(p))
			p["gaze"] = Vector2(_moves.randf_range(-0.8, 0.8), _moves.randf_range(-0.05, 0.25))
		t.bow = p["lean"]
		t.look = p["gaze"].x * 0.7
		t.turn = p["gaze"].x * 0.3
		t.nod = p["gaze"].y
		return
	var hands: Motion.Hands = p["hands"]
	if p["next"] < 0.0:   # on to the next job, or a breather with the arms down
		p["next"] = _rng.randf_range(9.0, 17.0)
		p["job"] = -1 if int(p["job"]) >= 0 and _rng.randf() < 0.2 else _rng.randi() % tasks.size()
		p["beat"] = 0
	var job: int = p["job"]
	if job < 0:
		job = p.get("was", 0)
		p["resting"] = true
		p["face"] = deg_to_rad(180.0 + float(p["d"]["f"]))
	else:
		p["resting"] = false
		p["was"] = job
		p["face"] = deg_to_rad(180.0 + float(tasks[job]["f"]))
	var kit: Array = p["kit"][job]
	for i in (p["kit"] as Array).size():
		for n: Node3D in p["kit"][i]:
			if n != null:
				n.visible = i == job
	hands.tool = kit[0]
	hands.other = kit[1]
	var off := absf(angle_difference(h.rotation.y, p["face"]))
	var ready: bool = off < 0.45 and not p["resting"]
	var pause: bool = p["caring"] and p["stay"] <= 0.0    # someone at the counter: he finishes the reach, then looks up
	if ready and not pause:
		p["t"] += delta
		if p["t"] > float(p["move"]) + float(p["stay"]):
			p["tip_from"] = p["tip_to"]
			p["left_from"] = p["left_to"]
			p["t"] = 0.0
			p["circle"] = 0.0
			_beat(p, p["d"]["kind"], job)
			p["beat"] += 1
	var k := clampf(float(p["t"]) / float(p["move"]), 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	var a: Vector3 = p["tip_from"]
	var b: Vector3 = p["tip_to"]
	# A reach is a low arc, not a ruled line.
	var tip := a.lerp(b, k) + Vector3.UP * sin(k * PI) * minf(0.05, a.distance_to(b) * 0.18)
	p["ring"] = lerpf(p["ring"], p["circle"], 1.0 - exp(-5.0 * delta))
	p["phase"] += delta * (3.6 if ready else 0.0)
	tip += Vector3(cos(p["phase"]), 0.0, sin(p["phase"])) * float(p["ring"])
	p["left_at"] = (p.get("left_from", p["left_to"]) as Vector3).lerp(p["left_to"], k)
	# x to his left, y up, z away from him, from the middle of the job.
	var c := _v(tasks[job]["c"])
	var frame := Basis(Vector3.UP, p["face"])
	var place := c + frame * tip
	var grip: Vector3 = p.get("grip", Vector3(-0.05, 0.13, -0.17))
	hands.at["Right"] = place + frame * grip
	hands.aim["Right"] = place
	hands.tool_aim = place
	hands.at["Left"] = c + frame * (p["left_at"] as Vector3)
	hands.aim["Left"] = c + frame * ((p["left_at"] as Vector3) + (p.get("left_aim", Vector3(-0.12, 0.0, 0.10)) as Vector3))
	hands.grip["Right"] = 0.95 if kit[0] != null else 0.4
	hands.grip["Left"] = 0.55
	hands.weight["Right"] = move_toward(hands.weight["Right"], 1.0 if ready else 0.0, delta * 2.0)
	hands.weight["Left"] = move_toward(hands.weight["Left"], 1.0 if ready else 0.0, delta * 1.7)
	# The back goes with the hands: down and forward to a long reach, round to the side they are on; the eyes on the work.
	var from := h.global_position + Vector3.UP * 1.35
	var local := h.global_basis.inverse() * (place - from)
	if ready:
		var far := Vector2(local.x, local.z).length()
		t.bow = clampf(0.05 + (far - 0.42) * 0.55 + float(p.get("close_work", 0.0)), 0.02, 0.42)
		t.turn = clampf(atan2(local.x + 0.12, maxf(local.z, 0.2)) * 0.55, -0.5, 0.5)
		t.look = clampf(atan2(local.x, maxf(local.z, 0.2)) - t.turn, -0.6, 0.6)
		t.nod = clampf(atan2(0.15 - local.y, maxf(far, 0.3)) * 0.62 - t.bow * 0.5, -0.1, 0.5)
	else:
		t.bow = p["lean"]
		t.turn = 0.0
		t.look = clampf(angle_difference(h.rotation.y, p["face"]) * 0.6, -0.8, 0.8)
		t.nod = 0.0
	t.quick = 4.5


## The next thing a pair of hands does. x is to his left, y up, z away from him, metres from the middle of the job.
func _beat(p: Dictionary, kind: String, job: int) -> void:
	var n: int = p["beat"]
	var r := _moves
	p["close_work"] = 0.0
	p["grip"] = Vector3(-0.05, 0.13, -0.17)
	p["left_aim"] = Vector3(-0.12, 0.0, 0.10)
	match "%s%d" % [kind, job]:
		"noodle0":       # stirs the pot, lifts a ladleful, tips it in the bowl he holds
			p["left_to"] = Vector3(0.20, 0.0, -0.30)
			match n % 4:
				0: _to(p, Vector3(0.0, -0.05, 0.0), 0.7, r.randf_range(2.6, 4.2), 0.06)
				1: _to(p, Vector3(-0.02, 0.10, -0.04), 0.6, 0.35)
				2: _to(p, Vector3(0.14, 0.09, -0.20), 0.7, 0.8)
				3: _to(p, Vector3(0.02, 0.06, -0.06), 0.6, 0.1)
		"noodle1":       # wipes the counter down, a hand on it
			p["left_to"] = Vector3(0.30, 0.02, -0.10)
			p["left_aim"] = Vector3(-0.04, -0.03, 0.14)
			p["grip"] = Vector3(-0.02, 0.07, -0.12)
			var stroke := n % 8
			if stroke < 6:
				_to(p, Vector3(-0.20 + 0.34 * (stroke % 2), -0.05, -0.05 + 0.03 * stroke), r.randf_range(0.42, 0.6), 0.03)
			else:
				_to(p, Vector3(-0.08, 0.02, -0.12), 0.6, r.randf_range(0.5, 1.4))
		"fish0":         # ice from one end over the catch
			p["left_to"] = Vector3(0.30, 0.03, -0.12)
			p["left_aim"] = Vector3(-0.04, -0.04, 0.14)
			var lay := 0.02 + 0.13 * (int(n / 4.0) % 3)
			match n % 4:
				0: _to(p, Vector3(-0.28, 0.0, -0.05), 0.7, 0.05)
				1: _to(p, Vector3(-0.22, -0.04, 0.08), 0.4, 0.15)
				2: _to(p, Vector3(lay, 0.10, 0.0), 0.9, 0.1)
				3: _to(p, Vector3(lay, 0.0, 0.05), 0.35, r.randf_range(0.4, 0.8), 0.012)
		"parts0":        # small, close work: holds still, moves a little
			p["close_work"] = 0.16
			p["grip"] = Vector3(-0.06, 0.09, -0.10)
			p["left_to"] = Vector3(0.10, 0.03, -0.08)
			if n % 5 == 4:   # sits back and looks at it
				_to(p, Vector3(-0.16, 0.06, -0.12), 0.6, r.randf_range(0.8, 1.6))
				p["close_work"] = 0.02
			else:
				_to(p, Vector3(r.randf_range(-0.05, 0.05), -0.01, r.randf_range(-0.03, 0.04)), 0.35, r.randf_range(1.0, 2.4), 0.004)
		"grill0":        # along the skewers, turning each
			p["left_to"] = Vector3(0.26, -0.10, -0.24)
			var at := -0.24 + 0.12 * (int(n / 3.0) % 5)
			match n % 3:
				0: _to(p, Vector3(at, 0.03, 0.0), 0.5, 0.05)
				1: _to(p, Vector3(at, -0.07, 0.02), 0.3, 0.25)
				2: _to(p, Vector3(at + 0.05, -0.03, -0.01), 0.3, r.randf_range(0.1, 0.9))
		"tea0":          # fills the cups one by one
			p["left_to"] = Vector3(0.24, -0.02, -0.12)
			p["grip"] = Vector3(-0.05, 0.16, -0.19)
			var cup := -0.12 + 0.12 * (int(n / 3.0) % 3)
			match n % 3:
				0:
					_to(p, Vector3(cup, 0.12, 0.02), 0.8, 0.1)
				1:
					p["grip"] = Vector3(-0.04, 0.22, -0.13)
					_to(p, Vector3(cup, 0.0, 0.0), 0.5, r.randf_range(1.1, 1.7))
				2: _to(p, Vector3(cup, 0.12, -0.04), 0.5, 0.2)
		_:               # takes a tin down with both hands, looks at it, puts it back
			var spot := -0.14 + 0.14 * (int(n / 3.0) % 3)
			p["grip"] = Vector3(-0.03, 0.02, -0.12)
			match n % 3:
				0:
					_to(p, Vector3(spot, 0.04, 0.0), 0.8, 0.3)
					p["left_to"] = Vector3(spot + 0.14, 0.04, -0.12)
				1:
					_to(p, Vector3(0.0, -0.14, -0.26), 0.9, r.randf_range(0.9, 1.8))
					p["left_to"] = Vector3(0.13, -0.13, -0.36)
				2:
					_to(p, Vector3(spot + 0.05, 0.04, 0.0), 0.9, 0.4)
					p["left_to"] = Vector3(spot + 0.19, 0.04, -0.12)


func _to(p: Dictionary, tip: Vector3, move: float, stay: float, circle := 0.0) -> void:
	p["tip_to"] = tip
	p["move"] = move
	p["stay"] = stay
	p["circle"] = circle


## A mouthful: down to the bowl, and the head comes down to meet it; a chew sitting up, and now and then a rest.
func _eat(p: Dictionary, delta: float) -> void:
	p["bite"] += delta
	if p["bite"] > 5.2:
		p["bite"] = _rng.randf_range(-2.5, 0.0)
		p["gaze"] = Vector2(_moves.randf_range(-0.6, 0.6), 0.0) if _moves.randf() < 0.45 else Vector2.ZERO
	var t: float = maxf(0.0, p["bite"])
	var up := smoothstep(1.2, 2.0, t) * (1.0 - smoothstep(2.8, 3.7, t))
	var over := smoothstep(0.1, 1.5, t) * (1.0 - smoothstep(2.6, 3.8, t))       # bent over the bowl
	var h: Node3D = p["holder"]
	var front := h.global_basis.z
	var left := h.global_basis.x
	var bowl := _v(p["d"]["bowl"])
	var back: Motion.Torso = p["torso"]
	back.quick = 5.0
	back.bow = 0.12 + 0.26 * over
	back.nod = 0.10 + 0.16 * over + (0.02 * sin(_clock * 9.0) if t > 3.0 else 0.0)      # chews
	back.look = p["gaze"].x * (1.0 - over)
	back.turn = 0.0
	var hands: Motion.Hands = p["hands"]
	var mouth := hands.head_at + front * 0.10 - Vector3.UP * 0.03
	var dip := Vector3.UP * 0.02 * maxf(0.0, sin(p["bite"] * 9.0)) * (1.0 - up) * over
	var food := bowl + dip
	hands.tool_aim = food.lerp(mouth, up)
	hands.aim["Right"] = hands.tool_aim
	hands.at["Right"] = (food - front * 0.17 + Vector3.UP * lerpf(0.05, 0.10, over) - left * 0.11).lerp(mouth + front * 0.12 - left * 0.13 - Vector3.UP * 0.12, up)
	hands.at["Left"] = bowl + left * 0.15 - front * 0.13 - Vector3.UP * 0.015
	hands.aim["Left"] = bowl + left * 0.03 + front * 0.04
	hands.grip["Right"] = 0.8
	hands.grip["Left"] = 0.4
	hands.weight["Right"] = 1.0
	hands.weight["Left"] = 1.0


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
			if goal_speed > 0.0:
				p["face"] = atan2(dx, way * goal_speed)
			goal_speed *= _round(p)
			p["speed"] = move_toward(p["speed"], goal_speed, (3.2 if goal_speed < float(p["speed"]) else 2.2) * delta)
			h.position.x += dx * minf(1.0, float(p["speed"]) / float(p["pace"])) * delta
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
			p["face"] = atan2(to.x, to.z)
			p["speed"] = move_toward(p["speed"], 0.0 if _blocked(p) else clampf(to.length() * 1.6, 0.35, float(p["pace"]) * 0.8) * _round(p), 2.5 * delta)
			h.position += to.normalized() * minf(float(p["speed"]) * delta, to.length())
		"look":
			p["speed"] = 0.0
			_browse(p, delta)
			p["wait"] -= delta
			if p["wait"] < 0.0:
				p["state"] = "back"
				p["spot"] = Vector3(float(p["lane"]), 0.0, at.z + way * 1.1)
	if p["speed"] > 0.12:
		_play(p, p["walk"])
		(p["anim"] as AnimationPlayer).speed_scale = clampf(float(p["speed"]) / float(p["stride"]), 0.45, 1.3)
	else:
		(p["anim"] as AnimationPlayer).speed_scale = 1.0
		if p["clip"] == p["walk"]:
			_play(p, _idle(p))
	var hands: Motion.Hands = p["hands"]
	if p["state"] != "look":      # along the lane the eyes wander over the stalls
		var t: Motion.Torso = p["torso"]
		p["browse"] -= delta
		if p["browse"] < 0.0:
			p["browse"] = _moves.randf_range(0.9, 3.0)
			p["gaze"] = Vector2(_moves.randf_range(-0.8, 0.8), _moves.randf_range(-0.04, 0.10)) if _moves.randf() < 0.5 else Vector2.ZERO
			p["touch"] = false
		var off := angle_difference(h.rotation.y, p["face"])
		t.bow = float(p["lean"])
		t.turn = clampf(off * 0.3, -0.35, 0.35)
		t.look = clampf(off * 0.5, -0.7, 0.7) + float(p["gaze"].x) * 0.8
		t.nod = p["gaze"].y
		hands.weight["Right"] = move_toward(hands.weight["Right"], 0.0, delta * 1.7)
	if p.has("bag"):   # its weight keeps that arm down
		var tall: float = (p["model"] as Node3D).scale.y * float(p["high"])
		var swing := sin(_clock * 5.5 + float(p["phase"])) * 0.03 * minf(1.0, float(p["speed"]))
		hands.at["Left"] = h.position + h.basis * Vector3(0.135 * tall, 0.505 * tall, 0.02 + swing)
		hands.aim["Left"] = (hands.at["Left"] as Vector3) + Vector3.DOWN
		hands.weight["Left"] = 0.9
		hands.grip["Left"] = 0.95


## How far round he is to the way he wants to go, 1 when he faces it: nobody walks sideways.
func _round(p: Dictionary) -> float:
	var off := absf(angle_difference((p["holder"] as Node3D).rotation.y, p["face"]))
	return clampf(1.35 - off * 0.9, 0.0, 1.0)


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
