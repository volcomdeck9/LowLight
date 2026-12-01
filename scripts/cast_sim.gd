extends Node3D
## `world.cast`: the named people of cast.gd in the world (GAMEPLAY.md "People and interactions", build chunk 2).
## Each of the seven stands at the place their daily round names for the hour, in the pose their activity calls for,
## with a fixed look (cast.gd `look`). Asleep or off the map (Roan's night runs) they are not drawn.
## Places are resolved once, after the world is built. A story site (story/sites.gd `spot(place)`: Vector4 x, y, z, heading as
## rotation.y) that builds a place decides its spot outright. Otherwise: from a hint in Kiln's local
## frame (plan.gd `kiln_world`) the nearest clear floor is searched (`_find`: a ray for the floor, a capsule for room,
## off the carriageway), so a moved stall never strands anyone. People sharing a place get separate spots.
## Moving between places: when the round moves someone, they are moved only while the player is at least NEAR from
## both spots (so nobody pops in or out in front of him). Story pins (act1.gd) move them as soon as neither the old nor
## the new spot is in the camera's view (`_seen`), so a beat is never held up long and nobody pops in on screen. They do
## not yet walk the way there (rough edge).
## Reads the built world and changes nothing in it; no RNG draws (looks are fixed, poses start at a hashed time).
## `LOWLIGHT_CAST=off` leaves them out; `LOWLIGHT_CAST_LIST=1` prints where each place resolved; `LOWLIGHT_CAST_HOUR=h`
## pins the clock hour the cast follows (pictures). The phone's MAP lists people you know (`marks`).

const Cast := preload("res://scripts/cast.gd")
const Plan := preload("res://scripts/expansion/plan.gd")
const People := preload("res://scripts/people.gd")
const Npc := preload("res://scripts/npc.gd")

const NEAR := 70.0          # m: nobody is moved while the player is this close to where they are or where they go
const TICK := 1.0           # s between checks of the clock
const SEEN_RANGE := 120.0   # m: a story pin waits while either end of the move is this close and in the camera's view
const HIDDEN := ["sleep", "run"]
const SPACING := 1.1        # m between two people's spots at one place
const PERSON_R := 0.35
const PERSON_H := 1.75

## Places, in Kiln's local frame: `at` (u, v) hint, `y` the floor level (NAN: any, for the rubble shore), `face` the
## way they look (local u, v), `r` how far to search, `road` true if standing on a carriageway is fine.
## `shore` (a v line): the hint is found by walking in from the sea along that line to `inset` metres inside the coast.
## `garage` (a hint): the forecourt of the Kiln garage nearest to it (kiln_ground.gd `garages`), facing the street.
const SPOTS := {
	"nell_shack": {"shore": -70.0, "inset": 8.0, "y": NAN, "face": Vector2(-1, 0), "r": 8.0},
	"shore_nets": {"shore": -78.0, "inset": 3.0, "y": NAN, "face": Vector2(-1, 0), "r": 6.0},
	"market_stall": {"at": Vector2(-18.0, 24.0), "y": 0.0, "face": Vector2(0, 1), "r": 4.0},
	"market_lane": {"at": Vector2(-31.0, 24.0), "y": 0.0, "face": Vector2(1, 0), "r": 4.0},
	"noodle_bar": {"at": Vector2(-25.4, 5.6), "y": 0.12, "face": Vector2(0, 1), "r": 3.0},
	"tally_booth": {"at": Vector2(-21.4, 5.6), "y": 0.12, "face": Vector2(-1, 0), "r": 3.0},
	"clinker_tenement": {"at": Vector2(88.8, -66.0), "y": 0.12, "face": Vector2(1, 0), "r": 8.0},
	"clinker_garage": {"garage": Vector2(-160.0, 110.0), "y": 0.0, "face": Vector2(0, 1), "r": 6.0},
	"miren_garage": {"garage": Vector2(165.0, 125.0), "y": 0.0, "face": Vector2(0, 1), "r": 6.0},
	"sump_beat": {"at": Vector2(-41.0, 70.0), "y": 0.12, "face": Vector2(-1, 0), "r": 8.0},
	"causeway_foot": {"at": Vector2(258.0, 55.5), "y": 0.12, "face": Vector2(1, 0), "r": 10.0},
	"vending_row": {"at": Vector2(41.0, -70.0), "y": 0.12, "face": Vector2(1, 0), "r": 8.0},
	"clinic": {"at": Vector2(-88.8, -66.0), "y": 0.12, "face": Vector2(-1, 0), "r": 8.0},
	"pike_flat": {"at": Vector2(6.5, 96.0), "y": 14.0, "face": Vector2(1, 0), "r": 8.0},
	"kiln_loop": {"at": Vector2(0.0, -180.0), "y": 0.12, "face": Vector2(0, 1), "r": 10.0},
	"roan_boat": {"at": Vector2(277.0, -4.0), "y": NAN, "face": Vector2(1, 0), "r": 8.0},
	"east_quay": {"at": Vector2(270.0, 24.0), "y": NAN, "face": Vector2(1, 0), "r": 8.0},
}

## The pose each activity plays (people.gd POSES), per person where it differs.
const POSE := {"work": "idle_look", "sell": "idle_chill", "eat": "eat", "hang": "smoke", "patrol": "idle_look",
	"race": "phone", "mend": "idle_chill"}
const POSE_FOR := {
	"tally": {"work": "smoke"}, "veya": {"work": "smoke", "hang": "smoke"}, "miren": {"work": "idle_chill"},
	"gus": {"work": "idle_chill"}, "roan": {"mend": "idle_chill", "hang": "smoke"}, "pike": {"eat": "phone"},
}

var w
var people
var kiln = null
var on := {}          # id -> {"npc", "place", "act", "clip", "pos", "mats"}
var spots := {}       # "place#slot" -> {"pos": Vector3, "face": Vector3} ({} when none was found)
var _clock := 0.0
var _hour_pin := -1.0
## Story pins (act1.gd): id -> [place, activity] that wins over the round, moved at once (a story beat needs them).
var pins := {}
## Date pins (talk.gd `_pin_dates`): the same, for a date's window; story pins win.
var date_pins := {}
## talk.gd's ring: called with the person's id when the player uses them.
var talk_to: Callable


func setup(world) -> void:
	w = world
	name = "Cast"
	var crowd = w.get("crowd")
	people = crowd.people if crowd != null and crowd.get("people") != null else People.new(w)
	for d in w.outlands.districts if w.outlands != null else []:
		if d.has_method("zone_of") and d.get("ground") != null:
			kiln = d
	if kiln == null or not People.available():
		push_warning("cast_sim: no Kiln Stack or no character pack; the cast is left out")
		return
	var pin := OS.get_environment("LOWLIGHT_CAST_HOUR")
	if pin != "":
		_hour_pin = float(pin)
	_tick(true)
	if OS.get_environment("LOWLIGHT_CAST_LIST") == "1":
		for key in spots:
			var s: Dictionary = spots[key]
			print("CAST SPOT %s %s" % [key, "NONE" if s.is_empty() else str((s["pos"] as Vector3).snappedf(0.01))])
		for id in on:
			print("CAST %s at %s (%s) %s" % [id, on[id]["place"], on[id]["act"], "hidden" if not on[id]["npc"].visible else str((on[id]["pos"] as Vector3).snappedf(0.01))])


func _process(delta: float) -> void:
	if kiln == null:
		return
	_clock += delta
	if _clock < TICK:
		return
	_clock = 0.0
	_tick(false)


## Puts pinned people where their pins say now (act1.gd calls it when a step changes).
func repin() -> void:
	if kiln != null and not on.is_empty():
		_tick(false)


func hour() -> float:
	return _hour_pin if _hour_pin >= 0.0 else fposmod(Game.minutes / 60.0, 24.0)


## Puts everyone where their round says, now (`force`) or once the player is out of the way.
func _tick(force: bool) -> void:
	var h := hour()
	var from := _player_pos()
	for id in Cast.PEOPLE:
		var pinned: bool = pins.has(id) or date_pins.has(id)
		var want: Array = pins[id] if pins.has(id) else (date_pins[id] if date_pins.has(id) else Cast.where_at(id, h))
		var place: String = want[0]
		var act: String = want[1]
		var cur: Dictionary = on.get(id, {})
		if not cur.is_empty() and cur["place"] == place and cur["act"] == act:
			continue
		var spot := _spot(id, place)
		if not force and not cur.is_empty():
			var old: Vector3 = cur["pos"]
			var new_pos: Vector3 = spot["pos"] if not spot.is_empty() else old
			if pinned:
				# a story pin moves them as soon as neither end is in the camera's view (never a pop in front of him)
				var shown: bool = (cur["npc"] as Node3D).visible
				if (shown and _seen(old)) or _seen(new_pos):
					continue
			elif _flat(from, old) < NEAR or _flat(from, new_pos) < NEAR:
				continue
		_put(id, place, act, spot)


func _put(id: String, place: String, act: String, spot: Dictionary) -> void:
	var cur: Dictionary = on.get(id, {})
	var hidden := HIDDEN.has(act) or spot.is_empty()
	var clip: String = (POSE_FOR.get(id, {}) as Dictionary).get(act, POSE.get(act, "idle_look"))
	var npc: Node3D = cur.get("npc")
	if npc == null or cur.get("clip", "") != clip:
		if npc != null:
			npc.queue_free()
		npc = _body(id, clip)
		if npc == null:
			return
	var pos: Vector3 = spot["pos"] if not spot.is_empty() else (cur.get("pos", Vector3.ZERO) as Vector3)
	if not spot.is_empty():
		var face: Vector3 = spot["face"]
		npc.global_position = pos
		npc.rotation.y = atan2(face.x, face.z)
	npc.visible = not hidden
	var use := npc.get_node_or_null("Use") as StaticBody3D
	if use != null:
		use.collision_layer = 0 if hidden else 2
	npc.process_mode = Node.PROCESS_MODE_DISABLED if hidden else Node.PROCESS_MODE_INHERIT
	on[id] = {"npc": npc, "place": place, "act": act, "clip": clip, "pos": pos, "mats": cur.get("mats", [])}
	if cur.get("npc") != npc:
		on[id]["mats"] = _own_materials(npc)
	if not hidden:
		w.island._light_materials(on[id]["mats"], pos, 26.0, 48)


func _body(id: String, clip: String) -> Node3D:
	var spec: Dictionary = Cast.PEOPLE[id]
	var look: Dictionary = spec["look"]
	var p: Dictionary = people.person_look(look)
	if p.is_empty():
		push_warning("cast_sim: %s's look %s is not in the catalogue" % [id, look])
		return null
	var npc: Node3D = Npc.new()
	npc.name = "Cast_" + id
	add_child(npc)
	var r := RandomNumberGenerator.new()
	r.seed = hash(id + clip)   # where in the pose clip they start, and its speed: fixed per person
	npc.setup_pose(w, r, p, clip, float(look.get("height", 1.72)))
	_use_body(npc, id)
	if clip == "smoke" and w.get("crowd") != null and w.crowd.has_method("_cig_materials"):
		npc.light_up(w.crowd._cig_materials())
	return npc


## The use body the player's ray finds (layer 2: not solid): prompt and action open talk.gd's ring.
func _use_body(npc: Node3D, id: String) -> void:
	var b := StaticBody3D.new()
	b.name = "Use"
	b.collision_layer = 2
	b.collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, 0.95, 0)
	b.add_child(cs)
	b.set_meta("tip", "talk")
	b.set_meta("prompt", func() -> String:
		var st: Dictionary = Game.social["people"].get(id, {})
		var who: String = Cast.PEOPLE[id]["short"] if bool(st.get("met", false)) else "the " + str(Cast.PEOPLE[id]["role"]).get_slice(",", 0)
		return "E: Talk to %s" % who)
	b.set_meta("action", func() -> void:
		if talk_to.is_valid():
			talk_to.call(id))
	npc.add_child(b)


## Every ShaderMaterial on the body, so they can be lit from the island's pool where the person stands (people.gd
## gives the cast materials of their own, not shared with the street people).
func _own_materials(npc: Node3D) -> Array:
	var out: Array = []
	for mi in npc.find_children("*", "MeshInstance3D", true, false):
		var m = (mi as MeshInstance3D).material_override
		if m is ShaderMaterial and not out.has(m):
			out.append(m)
	return out


# --- places ------------------------------------------------------------------------------------------------

## The spot for `id` at `place`: each person sharing a place gets the next slot (in PEOPLE's order).
func _spot(id: String, place: String) -> Dictionary:
	var slot := 0
	for other in Cast.PEOPLE:
		if other == id:
			break
		for span in Cast.PEOPLE[other]["round"]:
			if span[2] == place:
				slot += 1
				break
		if Cast.PEOPLE[other]["home"] == place and not (Cast.PEOPLE[other]["round"] as Array).any(func(s) -> bool: return s[2] == place):
			slot += 1
	var key := "%s#%d" % [place, slot]
	if not spots.has(key):
		spots[key] = _resolve(place, slot)
	return spots[key]


func _resolve(place: String, slot: int) -> Dictionary:
	if not SPOTS.has(place):
		push_warning("cast_sim: no spot for %s" % place)
		return {}
	var s: Dictionary = SPOTS[place]
	# A story site (story/sites.gd) that builds this place says exactly where its person stands: the first person there
	# stands on it; anyone else sharing the place is searched for round it.
	var site = w.story.spot(place) if w.get("story") != null and w.story.has_method("spot") else null
	if site is Vector4:
		var at := Vector3(site.x, site.y, site.z)
		var heading := Vector3(sin(site.w), 0.0, cos(site.w))
		if slot == 0:
			return {"pos": at, "face": heading}
		var near: Vector2 = Plan.kiln_local(at)
		var found := _find(near, at.y, 4.0, true, [at])
		return {} if is_nan(found.x) else {"pos": found, "face": heading}
	var hint := Vector2.ZERO
	if s.has("shore"):
		hint = _shore(float(s["shore"]), float(s["inset"]))
		if is_nan(hint.x):
			return {}
	elif s.has("garage"):
		var g := _garage(s["garage"], place)
		if g.is_empty():
			return {}
		hint = g["at"]
		s = s.duplicate()
		s["face"] = g["face"]
	else:
		hint = s["at"]
	var taken: Array = []
	for k in slot:   # the lower slots first, so two people never get one spot
		var lower := "%s#%d" % [place, k]
		if not spots.has(lower):
			spots[lower] = _resolve(place, k)
		var other: Dictionary = spots[lower]
		if not other.is_empty():
			taken.append(other["pos"])
	var p := _find(hint, float(s["y"]), float(s["r"]), bool(s.get("road", false)), taken)
	if is_nan(p.x):
		push_warning("cast_sim: no room at %s (slot %d)" % [place, slot])
		return {}
	var f2: Vector2 = s["face"]
	var face := Plan.kiln_world(f2.x, f2.y) - Plan.kiln_world(0.0, 0.0)
	return {"pos": p, "face": face.normalized()}


## Walking in from the sea along local v = `v` to `inset` metres inside the coast.
func _shore(v: float, inset: float) -> Vector2:
	var u := -330.0
	while u < 0.0:
		var q := Vector2(u, v)
		if kiln.edge(q) < -inset:
			return q
		u += 0.5
	return Vector2(NAN, NAN)


var _garage_used := {}   # garage index -> place that took it

## The forecourt of the Kiln garage nearest `near` not taken by another place: {"at": local, "face": local dir}.
func _garage(near: Vector2, place: String) -> Dictionary:
	var list: Array = kiln.ground.get("garages") if kiln.ground.get("garages") != null else []
	var best := -1
	var best_d := INF
	for i in list.size():
		if _garage_used.has(i) and _garage_used[i] != place:
			continue
		var d: float = (list[i][0] as Vector2).distance_to(near)
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return {}
	_garage_used[best] = place
	var front: Vector2 = list[best][1]
	return {"at": (list[best][0] as Vector2) + front * 2.6, "face": front}


## The nearest clear standing spot to `hint` (local) within `radius`: a floor at `y` (any height if NAN) under a ray,
## room for a person (a capsule on mask 1), off the carriageway unless `road`, and SPACING from `taken`.
func _find(hint: Vector2, y: float, radius: float, road: bool, taken: Array) -> Vector3:
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var top := (y if not is_nan(y) else 0.0) + (3.0 if not is_nan(y) else 12.0)
	var low := (y - 3.0) if not is_nan(y) else -6.0
	var shape := CapsuleShape3D.new()
	shape.radius = PERSON_R
	shape.height = PERSON_H
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var r := 0.0
	while r <= radius:
		var steps := maxi(1, int(TAU * r / 0.6))
		for k in steps:
			var a := TAU * float(k) / float(steps)
			var q := hint + Vector2(cos(a), sin(a)) * r
			var base := Plan.kiln_world(q.x, q.y)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(base.x, top, base.z), Vector3(base.x, low, base.z), 1)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty():
				continue
			var p: Vector3 = hit["position"]
			if (hit["normal"] as Vector3).y < 0.85 or (not is_nan(y) and absf(p.y - y) > 1.0):
				continue
			if p.y < 0.0 and is_nan(y):   # the shore: never in the sea
				continue
			if not road and kiln.on_road(p, 0.6):
				continue
			var near_taken := false
			for t in taken:
				if _flat(t, p) < SPACING:
					near_taken = true
			if near_taken:
				continue
			query.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, PERSON_H / 2.0 + 0.08, 0))
			if not space.intersect_shape(query, 1).is_empty():
				continue
			return _drawn(p)
		r += 0.5
	return Vector3(NAN, NAN, NAN)


## Kiln's ground collision is flat at 0; the pavement is drawn Y_KERB up and lot ground Y_YARD up (kiln.gd `_surface`).
## Feet go on what is drawn.
func _drawn(p: Vector3) -> Vector3:
	if absf(p.y) > 0.05:
		return p
	var f: float = kiln.field(kiln.L(p))
	if f < kiln.CARRIAGE:
		return p
	return p + Vector3(0.0, kiln.Y_KERB if f < kiln.KERB else kiln.Y_YARD, 0.0)


# --- queries ------------------------------------------------------------------------------------------------

## For the phone's MAP: people you know (met, bond Friend or more) where they are now. [{"name", "pos", "id"}].
func marks() -> Array:
	var out: Array = []
	for id in on:
		var st: Dictionary = Game.social["people"].get(id, {})
		if not bool(st.get("met", false)) or int(st.get("bond", 0)) < 40:
			continue
		var asleep: bool = HIDDEN.has(on[id]["act"])
		out.append({"id": id, "name": str(Cast.PEOPLE[id]["short"]) + (" (ASLEEP)" if on[id]["act"] == "sleep" else ""),
			"pos": on[id]["pos"], "away": asleep})
	return out


func _player_pos() -> Vector3:
	var pl = w.get("player")
	return (pl as Node3D).global_position if pl != null else Vector3(1e9, 0, 1e9)


## True if a person standing at `p` could be on screen now: within SEEN_RANGE of the camera and inside its view.
func _seen(p: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return _flat(_player_pos(), p) < NEAR
	if cam.global_position.distance_to(p) > SEEN_RANGE:
		return false
	for y in [0.2, 1.0, 1.8]:
		if cam.is_position_in_frustum(p + Vector3(0, y, 0)):
			return true
	return cam.global_position.distance_to(p) < 4.0   # right beside the camera: counts as seen


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
