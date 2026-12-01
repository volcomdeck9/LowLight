extends Node3D
## `world.fishing`: fishing on foot. Stand at the water's edge with a rod (bought at a tackle kiosk, tackle.gd) and
## the use prompt reads "Fish". The mode is a small state machine:
##   ready -> charge (hold the reel control: the power meter swings) -> flight (the float flies out 5-25 m)
##   -> wait (nibbles, then a bite) -> bite (a short window to strike) -> fight -> card -> ready.
## The fight: `tension` (0..1, the line parts above 1 for SNAP_TIME, the fish is gone after SLACK_TIME with none) and
## `progress` (line won, 0..1). Reeling pulls tension toward REEL_TENSION and wins line; the fish rests, gives a short
## tell, then surges (by behaviour: steady, darting, diving, thrashing), which adds to the tension and takes line.
## Steering against the run (`dir`) takes most of a surge off the line. Rod tiers (fish_data.gd RODS) divide the
## fish's pull, widen the strike window and win line faster.
##
## Water: `_water_y` is the one place the surface height comes from (the sea's own `height_at` when the island has
## one, else island.SEA_Y; the Heights' reservoir level). `water_at` is the cheap test, `open_water` adds a ray so a
## pier or a boat does not count. `habitat` names the waters a point is in for the species table.
## State is `Game.fishing` (rod, bait, cooler, journal, totals); this script is its only writer. Its own RNG.
## The handset's FISH app (phone.gd), the kiosk menu and the gauge (fishing_ui.gd) only read and call the helpers
## here (`buy_rod`, `buy_bait`, `sell_all`, `sell_one`, `eat`, `use_bait`).
## Test hooks: LOWLIGHT_FISH=1 (on the west dock quay, rod in hand, ready), =wait, =bite, =fight, =card, =menu
## (the kiosk menu), =kiosk (stands in front of the first kiosk); LOWLIGHT_FISH_ID=<species id> picks the fish;
## LOWLIGHT_FISH_SEED=n fixes the RNG.

const Data := preload("res://scripts/fish_data.gd")
const FishMesh := preload("res://scripts/fish_mesh.gd")
const Tackle := preload("res://scripts/tackle.gd")
const Boats := preload("res://scripts/boats.gd")
const Marina := preload("res://scripts/marina.gd")

const REACH := 4.5            # m ahead of the player that must hold water to fish
const MAX_DROP := 22.0        # no fishing from higher than this above the water
const CAST_MIN := 5.0
const CAST_MAX := 25.0
const CHARGE_RATE := 2.3      # the power meter's swing, rad/s
const BITE_MIN := 3.0         # s to a bite, before bait, rod, hotspot and the hour
const BITE_MAX := 15.0
const HOOK_WINDOW := 0.7      # s to strike, before the rod's share
const REEL_TENSION := 0.62    # where reeling alone holds the line
const SAFE_LOW := 0.3         # under this, reeling wins nothing
const SNAP_TIME := 0.4
const SLACK_TIME := 2.0
const SLACK_AT := 0.06
const GAIN := 0.078           # line won a second by a salvage pole from a fish of no strength
const TELL := 0.4             # s of warning before a surge
const COUNTER := 0.62         # share of a surge taken off by steering against it
const FIGHT_LIMIT := 80.0     # s after which the hook works loose
const HOT_REACH := 8.0        # m from a hotspot that counts
const HOT_COUNT := 3          # hotspots alive each night
const STAND_LIMIT := 1.5      # m the player may drift from where he began before the mode ends
const ROD_LEN := [0.0, 1.9, 2.2, 2.4]
const ROD_SECTIONS := 6
const BEND_SHARE := [0.03, 0.07, 0.12, 0.18, 0.25, 0.33]   # of the bend, per section from the butt up

var w
var player
var ui                         # fishing_ui.gd, set by main.gd
var sfx                        # sfx.gd, set by main.gd
var tackle                     # tackle.gd: the kiosks
var rng := RandomNumberGenerator.new()

var state := "off"
var state_t := 0.0             # s in this state
var origin := Vector3.ZERO     # where he stands
var aim := Vector3.FORWARD     # level direction of the cast
var power := 0.0
var cast_dist := 10.0
var target := Vector3.ZERO     # where the float lands
var flight_from := Vector3.ZERO
var flight_time := 1.0
var bob := Vector3.ZERO        # the float (or the fish's place in a fight)
var hab := "harbour"
var hot := false
var bite_in := 0.0
var nibble_in := 0.0
var dip := 0.0                 # how far the float is pulled under, 0..1
var hook_left := 0.0
var hooked := {}               # the catch on the line: {"id", "cm", "kg", "value"}
var card := {}                 # the last catch, for the card: entry + "new", "record", "kept"
# The fight.
var tension := 0.0
var progress := 0.0
var dir := 1.0                 # the way it runs: -1 left, 1 right (seen from the player)
var phase := "rest"            # rest, tell, surge
var phase_left := 1.0
var phase_len := 1.0
var surge := 0.0               # the surge's size at its height
var pull := 0.0                # the fish's pull on the line right now, after steering
var over := 0.0
var slack := 0.0
var lateral := 0.0
var fight_t := 0.0
var f_str := 0.3
var f_beh := "steady"
var reel_tick := 0.0
var stats := {}                # the last fight, for tests: result, time, tension least and most
var can := false               # cached: could he fish from here
var _can_clock := 0.0
var hotspots: Array = []       # every possible spot: Vector3 on the water
var _hot_day := -1
var _hot_now: Array = []
var _hot_clock := 0.0
var _frames := 0
var _hook_done := false
var force_id := ""
var demo := false              # LOWLIGHT_FISH=fight with LOWLIGHT_SHOT: the fight holds still for the picture

var cam: Camera3D
var gear: Node3D               # holds the rod, float, line, held fish and camera
var rod: Node3D
var rod_parts: Array = []      # [pivot, length] of the three sections
var rod_mats: Array = []
var bobber: Node3D
var line: MeshInstance3D
var line_mesh := ImmediateMesh.new()
var trophy: MeshInstance3D
var trophy_len := 0.3
var mats: Array = []
var _fish_mats := {}
var hand_pos := Vector3.ZERO
var rod_dir := Vector3.FORWARD
var rod_bend := 0.0
var tip := Vector3.ZERO
var _swing := 0.0              # the rod's pitch, rad from level
var rod_grip: Node3D           # the butt, reel and grip (rebuilt per tier by `_make_rod`)
var _bend_dir := Vector2(0.0, -1.0)   # which way the blank bows, in the rod's own frame (toward the line)
var _thrash_clock := 0.0
# Fishing from a boat (`boat` is the boat_drive.gd craft he is aboard; null on foot).
var boat = null
var boat_aim := 0.0            # rad off dead astern, turned with the left stick before the cast
var boat_can := false          # cached: stopped in open water aboard a boat, rod owned
# Fish buyers: noodle counters and Nell's stall (`buyers`, wrapped in `_wrap_buyer`).
var buyers: Array = []


func setup(world) -> void:
	w = world
	var seed_env := OS.get_environment("LOWLIGHT_FISH_SEED")
	rng.seed = int(seed_env) if seed_env != "" else Time.get_ticks_usec()   # not world generation
	force_id = OS.get_environment("LOWLIGHT_FISH_ID")
	tackle = Tackle.new()
	_late.call_deferred()


## Once main.gd has made the player and the city's collision is in the physics space.
func _late() -> void:
	player = w.player
	# The gear moves, so it lives beside the world, like the player's body (lighting.gd grimes only scenery).
	gear = Node3D.new()
	gear.name = "FishingGear"
	w.get_parent().add_child(gear)
	_build_gear()
	cam = Camera3D.new()
	cam.fov = 64.0
	cam.near = 0.05
	cam.far = 1400.0
	gear.add_child(cam)
	tackle.place(w, self)
	_plan_hotspots()
	_find_buyers.call_deferred()
	if player != null and player.has_meta("mats"):
		(player.get_meta("mats") as Array).append_array(mats)


func st() -> Dictionary:
	return Game.fishing


func rod_tier() -> int:
	return clampi(int(st().get("equip", 0)), 0, 3)


# --- water --------------------------------------------------------------------------------

## The water's surface height at a point: the one place it comes from.
func _water_y(p: Vector3) -> float:
	if _fresh(p):
		return w.heights.RESERVOIR.y
	var sea = w.island.get("sea")
	if sea != null and sea is Object and sea.has_method("height_at"):
		return float(sea.height_at(Vector2(p.x, p.z)))
	return w.island.SEA_Y


## Inside the Heights' reservoir, where the bowl's floor is under the water.
func _fresh(p: Vector3) -> bool:
	if w.heights == null:
		return false
	var r: Vector3 = w.heights.RESERVOIR
	if p.x > r.x + 21.0 or Vector2(p.x - r.x, p.z - r.z).length() > 62.0:
		return false
	var land: float = w.heights.land_at(p)
	return not is_nan(land) and land < r.y - 0.25


## Water under this point (the sea, or the reservoir)? Cheap: no physics.
func water_at(p: Vector3) -> bool:
	return is_nan(w.terrain_at(p)) or _fresh(p)


## Water with nothing standing in or over it at the surface (a pier, a quay's foot, a road's embankment).
func open_water(p: Vector3) -> bool:
	if not water_at(p):
		return false
	var y := _water_y(p)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 2.5, p.z), Vector3(p.x, y - 0.15, p.z))
	ray.exclude = _exclude()
	return w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _exclude() -> Array[RID]:
	var out: Array[RID] = []
	if player != null:
		out.append(player.get_rid())
	if boat != null:
		out.append(boat.get_rid())
	return out


## Which waters a point is in: fresh (the reservoir), sump (Kiln's shore but for its east quay, the Saltflats'
## west side, the flood channel's mouth), open (far from the old city, or fished from high up), else harbour.
func habitat(p: Vector3, from_y := 0.0) -> String:
	if _fresh(p):
		return "fresh"
	var q := Vector2(p.x, p.z)
	var flats := Vector2(720.0, 0.0)
	if q.distance_to(Tackle.Plan.KILN_CENTRE) < 420.0:
		# In Kiln's own frame: east of u = 230 is the working quay (open water), the rest is the Sump's run-off.
		return "open" if Tackle.Plan.kiln_local(p).x > 230.0 else "sump"
	if q.x > 380.0 and q.x < 470.0 and absf(q.y - flats.y) < 330.0:
		return "sump"    # the Saltflats' west side, under the Knot
	if q.distance_to(Vector2(-313.0, -103.0)) < 60.0:
		return "sump"    # the flood channel's mouth
	if from_y - _water_y(p) > 6.0:
		return "open"    # off a bridge
	if q.distance_to(Vector2(70.0, 70.0)) > 400.0:
		return "open"
	return "harbour"


## From a point on land, walks toward `d` (level, unit) to the water's edge. Returns the last land point, or INF.
func shore_edge(from: Vector3, d: Vector3, reach := 40.0) -> Vector3:
	if water_at(from):
		return Vector3.INF
	var s := 0.25
	while s <= reach:
		if water_at(from + d * s):
			return from + d * (s - 0.25)
		s += 0.25
	return Vector3.INF


# --- hotspots -----------------------------------------------------------------------------

func _plan_hotspots() -> void:
	hotspots.clear()
	for site in Tackle.SITES + Tackle.SHORES:
		var at: Vector3 = tackle.anchor(site)
		var d: Vector3 = tackle.facing(site)
		var edge := shore_edge(at, d)
		if edge == Vector3.INF:
			continue
		var side := Vector3(-d.z, 0.0, d.x)
		for off in [[11.0, 14.0], [15.0, -22.0]]:
			var p: Vector3 = edge + d * float(off[0]) + side * float(off[1])
			if water_at(p) and water_at(p - d * 3.0):
				hotspots.append(Vector3(p.x, 0.0, p.z))


## Tonight's hotspots: HOT_COUNT of the list, chosen by a hash of the day.
func hot_now() -> Array:
	if _hot_day == Game.day:
		return _hot_now
	_hot_day = Game.day
	_hot_now = []
	if hotspots.is_empty():
		return _hot_now
	var k := 0
	while _hot_now.size() < mini(HOT_COUNT, hotspots.size()) and k < 64:
		var i := int(hash(Game.day * 7919 + k * 104729)) % hotspots.size()
		if i < 0:
			i += hotspots.size()
		if not _hot_now.has(hotspots[i]):
			_hot_now.append(hotspots[i])
		k += 1
	return _hot_now


func _near_hot(p: Vector3) -> bool:
	for h: Vector3 in hot_now():
		if Vector2(h.x - p.x, h.z - p.z).length() < HOT_REACH:
			return true
	return false


## The phone's map: tonight's hotspots and the nearest kiosk (only once he owns a rod or has found a kiosk).
func map_marks() -> Array:
	var out := []
	if tackle == null:
		return out
	var from: Vector3 = player.global_position if player != null else Vector3.ZERO
	var best := INF
	var at := Vector3.ZERO
	for k in tackle.placed:
		var d: float = (k as Node3D).global_position.distance_to(from)
		if d < best:
			best = d
			at = (k as Node3D).global_position
	if best < INF:
		out.append({"name": "NEAREST TACKLE", "pos": at + (tackle.front_of(at))})
	if int(st().get("rod", 0)) > 0:
		var n := 1
		for h: Vector3 in hot_now():
			out.append({"name": "FISH RISING %d" % n, "pos": h})
			n += 1
	return out


## Bubbles over tonight's hotspots, when he is near enough to see them.
func _hot_tick(delta: float) -> void:
	_hot_clock -= delta
	if _hot_clock > 0.0 or w.vfx == null or player == null:
		return
	_hot_clock = 0.45
	for h: Vector3 in hot_now():
		if h.distance_to(player.global_position) > 130.0:
			continue
		var y := _water_y(h)
		var a := rng.randf() * TAU
		var r := rng.randf() * 2.2
		w.vfx.steam.puff(Vector3(h.x + cos(a) * r, y + 0.05, h.z + sin(a) * r), 1.1, Vector2.ZERO, Color(0.5, 0.56, 0.56), 0.22, 0.22, 0.25, 1.6)


# --- can he fish here ---------------------------------------------------------------------

func _can_now() -> bool:
	if player == null or player.vehicle != null or rod_tier() <= 0:
		return false
	if bool(player.get_meta("seated", false)) or not player.is_on_floor() or (w.foot != null and w.foot.drawn):
		return false
	var p: Vector3 = player.global_position
	if w.indoors(p):
		return false
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var s := 1.5
	while s <= REACH:
		var q := p + fwd * s
		if water_at(q):
			var drop := p.y - _water_y(q)
			return drop > -0.5 and drop < MAX_DROP and open_water(p + fwd * (s + 2.0))
		s += 0.5
	return false


## Aboard a boat, stopped, nothing to step off onto, open water astern and a rod: he can fish from the stern.
func _boat_can_now() -> bool:
	if player == null or rod_tier() <= 0:
		return false
	var b = player.vehicle
	if b == null or b.get("boat") != true or b.get("shell") == null:
		return false
	if (b.vel as Vector3).length() > 1.0 or b.can_exit():
		return false
	var back: Vector3 = b.global_transform.basis.z
	back = -Vector3(back.x, 0.0, back.z).normalized()
	var stern: Vector3 = b.global_position + back * (float(b.length) * 0.5 + 4.0)
	return water_at(stern) and water_at(stern + back * 8.0)


## The use prompt main.gd shows when nothing else is in focus.
func prompt() -> String:
	if state != "off":
		return ""
	if player.vehicle != null:
		return "E: Step to the stern and fish" if boat_can else ""
	if not can or player.focus != null:
		return ""
	return "E: Fish"


func active() -> bool:
	return state != "off"


func menu_open() -> bool:
	return ui != null and ui.menu


# --- the mode -----------------------------------------------------------------------------

func start(from_boat = null) -> void:
	boat = from_boat
	if boat != null:
		boat.hold = true
		boat_aim = 0.0
		origin = _stern()
		aim = _boat_aim_dir()
		player.global_position = origin
		player.look_at(origin + aim, Vector3.UP)
		if player.hero != null:
			player.hero.visible = true
			player.hero.play("idle", 1.0)
	else:
		origin = player.global_position
		aim = -player.global_transform.basis.z
		aim = Vector3(aim.x, 0.0, aim.z).normalized()
	player.fishing = true
	player.velocity = Vector3.ZERO
	if player.smoking > 0.0:
		player._put_out()   # the rod hand
	if player.hero != null and not player.hero.has("fishing_idle"):
		player.hero.poser = _pose
	rod.visible = true
	_dress_rod()
	var was: Camera3D = get_viewport().get_camera_3d()
	if was == null:
		was = player.cam
	cam.global_transform = was.global_transform
	cam.fov = was.fov
	cam.make_current()
	_go("ready")
	_swing = 0.9
	_snd("fish_ready")


func stop() -> void:
	if state == "off":
		return
	_go("off")
	player.fishing = false
	player.fish_pose = ""
	player.look_locked = false
	if player.hero != null and player.hero.poser == Callable(self, "_pose"):
		player.hero.poser = Callable()
	rod.visible = false
	bobber.visible = false
	line.visible = false
	trophy.visible = false
	hooked = {}
	if boat != null:
		boat.hold = false
		if player.hero != null and player.vehicle != null:
			player.hero.visible = false
		if player.vehicle == boat:
			boat.toggle_camera()   # back to the view he had at the helm
			boat.toggle_camera()
	boat = null
	if player.vehicle == null:
		player.cam.make_current()


func _go(s: String) -> void:
	state = s
	state_t = 0.0
	if player != null:
		player.look_locked = s != "ready" and s != "charge" and s != "off"
		player.fish_pose = {"ready": "fishing_idle", "charge": "fishing_cast", "flight": "fishing_cast", "wait": "fishing_idle",
			"bite": "fishing_idle", "fight": "fishing_reel", "card": "fishing_idle"}.get(s, "")


## main.gd hands every event here first. True: it was ours.
func handle_input(event: InputEvent) -> bool:
	if state == "off":
		if event.is_action_pressed("interact") and player.vehicle == null and player.focus == null and _can_now():
			start()
			return true
		if event.is_action_pressed("interact") and player.vehicle != null and _boat_can_now():
			start(player.vehicle)
			return true
		return false
	if event is InputEventMouseMotion or event is InputEventJoypadMotion:
		if event is InputEventJoypadMotion and (event.is_action("fish_reel")):
			if event.is_action_pressed("fish_reel"):
				_press()
			elif event.is_action_released("fish_reel"):
				_release()
			return true
		return player.look_locked
	if event.is_action_pressed("fish_quit"):
		if state == "card":
			_card_done()
		else:
			stop()
		return true
	if event.is_action_pressed("fish_reel") or event.is_action_pressed("interact"):
		_press()
	elif event.is_action_released("fish_reel") or event.is_action_released("interact"):
		_release()
	return true


func reel_held() -> bool:
	return Input.is_action_pressed("fish_reel") or Input.is_action_pressed("interact")


func _press() -> void:
	match state:
		"ready":
			if state_t > 0.15:
				_go("charge")
				power = 0.0
		"wait":
			if state_t > 0.4:
				Game.message.emit("Reeled in. Nothing on it.")
				_reel_in()
		"bite":
			_strike()
		"card":
			if state_t > 0.7:
				_card_done()


func _release() -> void:
	if state == "charge":
		_cast()


func _cast() -> void:
	if boat == null:
		aim = -player.global_transform.basis.z
		aim = Vector3(aim.x, 0.0, aim.z).normalized()
	cast_dist = lerpf(CAST_MIN, CAST_MAX, clampf(power, 0.0, 1.0))
	target = origin + aim * cast_dist
	# A cast that would land on something is let run on a little, or pulled short, to the nearest open water.
	var found := false
	for off in [0.0, 1.5, -1.5, 3.0, -3.0, 5.0]:
		var d := cast_dist + float(off)
		if d >= CAST_MIN - 2.0 and open_water(origin + aim * d):
			cast_dist = d
			target = origin + aim * d
			found = true
			break
	if not found:
		Game.message.emit("No open water that way.")
		_go("ready")
		return
	target.y = _water_y(target)
	flight_from = tip
	flight_time = 0.45 + cast_dist * 0.03
	bobber.visible = true
	line.visible = true
	bob = tip
	_go("flight")
	_snd("fish_cast", tip)


func _landed() -> void:
	bob = target
	hab = habitat(target, origin.y)
	if boat != null and _deep(target):
		hab = "deep"
	hot = _near_hot(target)
	_splash(target, 0.8)
	_snd("fish_plop", target)
	_go("wait")
	_plan_bite()


func _plan_bite() -> void:
	var bait := str(st().get("use_bait", ""))
	if bait != "" and int((st()["bait"] as Dictionary).get(bait, 0)) <= 0:
		bait = ""
	var t := rng.randf_range(BITE_MIN, BITE_MAX)
	t *= float(Data.BAITS[bait]["wait"]) if bait != "" else 1.15
	t *= float(Data.RODS[rod_tier()]["wait"])
	if hot:
		t *= 0.6
	if Data.time_of(Game.minutes) != "day":
		t *= 0.85
	bite_in = maxf(2.0, t)
	if Game.cheats.get("bite", false):
		bite_in = 0.6
	nibble_in = rng.randf_range(1.2, 3.0)
	dip = 0.0


func _bite() -> void:
	var bait := str(st().get("use_bait", ""))
	if bait != "" and int((st()["bait"] as Dictionary).get(bait, 0)) <= 0:
		bait = ""
	var ctx := {"hab": hab, "time": Data.time_of(Game.minutes), "rod": rod_tier(), "bait": bait, "dist": cast_dist, "hot": hot}
	hooked = Data.roll(rng, ctx)
	if force_id != "" and not Data.by_id(force_id).is_empty():
		hooked = Data.sized(rng, Data.by_id(force_id)) if not Data.is_junk(force_id) else \
			{"id": force_id, "cm": 0.0, "kg": Data.by_id(force_id)["kg"], "value": Data.by_id(force_id)["value"]}
	hook_left = HOOK_WINDOW * float(Data.RODS[rod_tier()]["hook"])
	_go("bite")
	_splash(bob, 0.7)
	_ripple(bob, 1.2)
	_snd("fish_bite", bob)
	_rumble(0.3, 0.9, 0.3)


func _strike() -> void:
	# The bait goes with the strike, whatever comes of it.
	var bait := str(st().get("use_bait", ""))
	var have := st()["bait"] as Dictionary
	if bait != "" and int(have.get(bait, 0)) > 0:
		have[bait] = int(have[bait]) - 1
		if int(have[bait]) <= 0:
			st()["use_bait"] = ""
			Game.message.emit("That was the last of the %s." % str(Data.BAITS[bait]["name"]).to_lower())
	f_str = Data.strength(hooked)
	f_beh = Data.behaviour(hooked)
	tension = 0.45
	progress = 0.12
	over = 0.0
	slack = 0.0
	lateral = 0.0
	fight_t = 0.0
	phase = "rest"
	phase_left = rng.randf_range(0.9, 1.6)
	phase_len = phase_left
	surge = 0.0
	pull = 0.0
	dir = 1.0 if rng.randf() < 0.5 else -1.0
	stats = {"result": "", "time": 0.0, "low": 1.0, "high": 0.0, "id": hooked["id"]}
	_go("fight")
	_spray(bob, 1.2)   # the strike: the fish breaks the surface
	_snd("fish_hook", bob)
	_snd("fish_splash", bob)
	_rumble(0.2, 0.5, 0.15)


func _reel_in() -> void:
	bobber.visible = false
	line.visible = false
	hooked = {}
	_go("ready")


# --- the fight ----------------------------------------------------------------------------

func _next_phase() -> void:
	match phase:
		"rest":
			phase = "tell"
			phase_left = TELL
			dir = -dir if rng.randf() < 0.7 else dir
			_rumble(0.25, 0.0, 0.12)
		"tell":
			phase = "surge"
			match f_beh:
				"darting":
					phase_left = rng.randf_range(0.55, 0.95)
					surge = f_str * 1.35
				"diving":
					phase_left = rng.randf_range(1.6, 2.5)
					surge = f_str * 1.15
				"thrashing":
					phase_left = rng.randf_range(1.0, 1.7)
					surge = f_str * 1.25
				_:
					phase_left = rng.randf_range(1.7, 2.6)
					surge = f_str * 1.0
			_snd("fish_run", bob)
		_:
			phase = "rest"
			match f_beh:
				"darting": phase_left = rng.randf_range(0.8, 1.7)
				"diving": phase_left = rng.randf_range(1.6, 2.6)
				"thrashing": phase_left = rng.randf_range(1.2, 2.2)
				_: phase_left = rng.randf_range(1.6, 2.7)
			# A tiring fish rests longer.
			phase_left *= 1.0 + 0.5 * progress
	phase_len = phase_left


func _fight(delta: float) -> void:
	fight_t += delta
	phase_left -= delta
	if phase_left <= 0.0:
		_next_phase()
	var raw := 0.0
	if phase == "surge":
		var k := 1.0 - phase_left / maxf(phase_len, 0.01)
		match f_beh:
			"diving": raw = surge * lerpf(0.45, 1.15, k)
			"thrashing": raw = surge * (1.0 if fmod(k * phase_len * 3.6, 1.0) < 0.55 else 0.35)
			_: raw = surge
	var steer := Input.get_axis("move_left", "move_right")
	var counter := clampf(-steer * dir, -1.0, 1.0)   # 1: leaning against the run
	var rod: Dictionary = Data.RODS[rod_tier()]
	pull = raw * (1.0 - COUNTER * maxf(counter, 0.0) + 0.25 * maxf(-counter, 0.0)) / float(rod["power"])
	var reel := reel_held()
	var want := (REEL_TENSION if reel else 0.0) + pull
	tension += (want - tension) * (3.2 if want > tension else 2.0) * delta
	tension = clampf(tension, 0.0, 1.3)
	# Line.
	if reel and tension >= SAFE_LOW:
		var gain := GAIN * float(rod["reel"]) / (0.55 + f_str)
		if phase == "surge":
			gain *= lerpf(0.25, 0.8, maxf(counter, 0.0))
		progress += gain * delta
	elif not reel:
		progress -= 0.012 * delta
	if phase == "surge":
		progress -= raw * (0.11 if f_beh == "diving" else 0.06) * (1.0 - 0.7 * maxf(counter, 0.0)) * delta
	progress = clampf(progress, 0.0, 1.0)
	stats["low"] = minf(float(stats["low"]), tension)
	stats["high"] = maxf(float(stats["high"]), tension)
	# Where it is.
	var dist := lerpf(cast_dist, 2.6, progress)
	var side := Vector3(-aim.z, 0.0, aim.x)
	var want_lat := dir * dist * (0.38 if phase == "surge" else 0.12)
	lateral = move_toward(lateral, want_lat, (5.0 if phase == "surge" else 1.2) * (0.5 + f_str) * delta)
	bob = origin + aim * dist + side * lateral
	bob.y = _water_y(bob) - 0.04
	dip = 0.8
	_thrash_clock -= delta
	if phase == "surge" and _thrash_clock <= 0.0:
		_thrash_clock = 0.12 if f_beh == "thrashing" else 0.22
		if f_beh == "thrashing" or f_beh == "darting":
			_spray(bob, 0.5 + 0.5 * f_str)
		else:
			_splash(bob, 0.45 + 0.4 * f_str)
		if rng.randf() < 0.35:
			_snd("fish_thrash", bob, 0.9 + 0.3 * rng.randf())
	elif phase != "surge" and fmod(fight_t, 0.9) < delta:
		_ripple(bob, 0.4)
	if phase == "surge" and raw > 0.3 and fmod(fight_t, 0.3) < delta:
		_rumble(0.0, clampf(pull, 0.2, 0.8), 0.18)
	# The reel's tick: faster as line comes in.
	if reel:
		reel_tick -= delta
		if reel_tick <= 0.0:
			reel_tick = 0.11 if tension >= SAFE_LOW else 0.2
			_snd("fish_reel", hand_pos, 0.85 + 0.5 * tension)
	if demo:   # a held moment for pictures: mid-fight, the fish running right
		tension = 0.7 + 0.16 * sin(fight_t * 1.3)
		progress = 0.45
		phase = "surge"
		phase_left = 1.0
		dir = 1.0
		return
	# Ends.
	over = over + delta if tension > 1.0 else 0.0
	slack = slack + delta if tension < SLACK_AT else 0.0
	if over >= SNAP_TIME:
		_lose("snap")
	elif slack >= SLACK_TIME:
		_lose("slack")
	elif fight_t > FIGHT_LIMIT:
		_lose("loose")
	elif progress >= 1.0:
		_land()


func _lose(why: String) -> void:
	stats["result"] = why
	stats["time"] = fight_t
	st()["lost"] = int(st().get("lost", 0)) + 1
	match why:
		"snap":
			Game.message.emit("The line parted.")
			_snd("fish_snap", hand_pos)
			_rumble(1.0, 1.0, 0.35)
		"slack":
			Game.message.emit("Slack line. It threw the hook.")
		_:
			Game.message.emit("The hook worked loose.")
	_splash(bob, 0.8)
	Game.save_game()
	_reel_in()


func _land() -> void:
	stats["result"] = "landed"
	stats["time"] = fight_t
	card = record(hooked)
	_snd("fish_land")
	_rumble(0.5, 0.3, 0.25)
	_splash(bob, 1.0)
	bobber.visible = false
	_show_trophy(hooked)
	_go("card")
	if ui != null:
		ui.show_card(card)


## Books a catch: the journal, the totals, the cooler (or back in the water if it is full). Returns the entry
## with "new", "record" and "kept" added.
func record(entry: Dictionary) -> Dictionary:
	var out := entry.duplicate()
	var id := str(entry["id"])
	out["new"] = false
	out["record"] = false
	if Data.is_junk(id):
		st()["junk"] = int(st().get("junk", 0)) + 1
	else:
		var j := st()["journal"] as Dictionary
		if not j.has(id):
			out["new"] = true
			j[id] = {"count": 0, "best_cm": 0.0, "best_kg": 0.0, "first_day": Game.day, "where": hab, "time": Data.time_of(Game.minutes)}
		var row: Dictionary = j[id]
		row["count"] = int(row.get("count", 0)) + 1
		if float(entry["cm"]) > float(row.get("best_cm", 0.0)):
			out["record"] = int(row["count"]) > 1
			row["best_cm"] = entry["cm"]
			row["best_kg"] = entry["kg"]
		st()["caught"] = int(st().get("caught", 0)) + 1
	var cooler := st()["cooler"] as Array
	out["kept"] = cooler.size() < Data.COOLER
	if out["kept"]:
		cooler.append({"id": id, "cm": entry["cm"], "kg": entry["kg"], "value": entry["value"]})
	Game.save_game()
	return out


func _card_done() -> void:
	trophy.visible = false
	if ui != null:
		ui.hide_card()
	if not bool(card.get("kept", true)):
		Game.message.emit("The cooler is full. Back it goes.")
	line.visible = false
	hooked = {}
	_go("ready")


# --- the shop's and the phone's helpers ----------------------------------------------------

func buy_rod(tier: int) -> String:
	var r: Dictionary = Data.RODS[tier]
	if int(st().get("rod", 0)) >= tier:
		st()["equip"] = tier
		Game.save_game()
		_dress_rod()
		return "%s IN HAND" % r["name"]
	if Game.credits < int(r["price"]):
		return "NOT ENOUGH CREDITS"
	Game.credits -= int(r["price"])
	st()["rod"] = tier
	st()["equip"] = tier
	Game.save_game()
	_dress_rod()
	return "%s BOUGHT" % r["name"]


func buy_bait(id: String) -> String:
	var b: Dictionary = Data.BAITS[id]
	if Game.credits < int(b["price"]):
		return "NOT ENOUGH CREDITS"
	Game.credits -= int(b["price"])
	var have := st()["bait"] as Dictionary
	have[id] = int(have.get(id, 0)) + int(b["pack"])
	if str(st().get("use_bait", "")) == "":
		st()["use_bait"] = id
	Game.save_game()
	return "+%d %s" % [int(b["pack"]), b["name"]]


## Puts a bait on the hook ("" for a bare hook). False if there is none of it.
func use_bait(id: String) -> bool:
	if id != "" and int((st()["bait"] as Dictionary).get(id, 0)) <= 0:
		return false
	st()["use_bait"] = id
	Game.save_game()
	return true


func bait_count(id: String) -> int:
	return int((st()["bait"] as Dictionary).get(id, 0))


func cooler_value() -> int:
	var sum := 0
	for f: Dictionary in st()["cooler"]:
		sum += int(f["value"])
	return sum


func sell_all() -> int:
	var sum := cooler_value()
	var n := (st()["cooler"] as Array).size()
	if n == 0:
		return 0
	(st()["cooler"] as Array).clear()
	_paid(sum, n)
	return sum


func sell_one(i: int) -> int:
	var cooler := st()["cooler"] as Array
	if i < 0 or i >= cooler.size():
		return 0
	var v := int(cooler[i]["value"])
	cooler.remove_at(i)
	_paid(v, 1)
	return v


func _paid(sum: int, n: int) -> void:
	Game.credits += sum
	st()["sold"] = int(st().get("sold", 0)) + n
	st()["earned"] = int(st().get("earned", 0)) + sum
	Game.save_game()


## Takes the best fish (not junk) out of the cooler to give someone (talk.gd GIVE). Returns its entry, {} if none.
func give_best() -> Dictionary:
	var cooler := st()["cooler"] as Array
	var best := -1
	for i in cooler.size():
		if Data.is_junk(str(cooler[i]["id"])):
			continue
		if best < 0 or int(cooler[i]["value"]) > int(cooler[best]["value"]):
			best = i
	if best < 0:
		return {}
	var f: Dictionary = cooler[best]
	cooler.remove_at(best)
	return f


## The best fish give_best would hand over ({} if none), without taking it.
func best_fish() -> Dictionary:
	var cooler := st()["cooler"] as Array
	var out := {}
	for f: Dictionary in cooler:
		if not Data.is_junk(str(f["id"])) and (out.is_empty() or int(f["value"]) > int(out["value"])):
			out = f
	return out


## Eats a fish from the cooler, raw. Junk is not food. Returns a note for the screen.
func eat(i: int) -> String:
	var cooler := st()["cooler"] as Array
	if i < 0 or i >= cooler.size():
		return ""
	var f: Dictionary = cooler[i]
	if Data.is_junk(str(f["id"])):
		return "THAT IS NOT FOOD"
	if Game.hunger >= 99.0:
		return "NOT HUNGRY"
	var food := clampf(8.0 + float(f["kg"]) * 14.0, 8.0, 45.0)
	Game.hunger = minf(100.0, Game.hunger + food)
	cooler.remove_at(i)
	Game.save_game()
	return "EATEN. FOOD +%d" % int(food)


## CHEATS: every rod, a pile of each bait.
func give_kit() -> void:
	st()["rod"] = 3
	st()["equip"] = 3
	for id in Data.BAIT_ORDER:
		(st()["bait"] as Dictionary)[id] = maxi(bait_count(id), 20)
	if str(st().get("use_bait", "")) == "":
		st()["use_bait"] = "crumb"
	_dress_rod()
	Game.save_game()


## CHEATS: one of every species in the journal and a full cooler, for looking at the screens.
func fill_journal() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	(st()["cooler"] as Array).clear()
	for s: Dictionary in Data.SPECIES:
		var e := Data.sized(r, s)
		hab = str(s["hab"][0])
		record(e)
	Game.save_game()


# --- every frame ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null or gear == null:
		return
	_frames += 1
	if not _hook_done and _frames >= 25:
		_hook_done = true
		_test_hook()
	if Game.paused:
		return
	_hot_tick(delta)
	if state == "off":
		_can_clock -= delta
		if _can_clock <= 0.0:
			_can_clock = 0.15
			can = _can_now()
			boat_can = _boat_can_now() if player.vehicle != null else false
		return
	state_t += delta
	if boat != null:
		if player.vehicle != boat or (boat.vel as Vector3).length() > 2.0:
			stop()
			return
		origin = _stern()
		player.global_position = origin
		if state == "ready" or state == "charge":
			boat_aim = clampf(boat_aim - Input.get_axis("move_left", "move_right") * 1.1 * delta, -1.3, 1.3)
			aim = _boat_aim_dir()
		player.look_at(player.global_position + aim, Vector3.UP)
	elif player.vehicle != null or player.global_position.distance_to(origin) > STAND_LIMIT or (w.foot != null and w.foot.drawn):
		stop()
		return
	match state:
		"ready":
			if boat == null:
				aim = -player.global_transform.basis.z
				aim = Vector3(aim.x, 0.0, aim.z).normalized()
			_swing = lerpf(_swing, 0.95, minf(1.0, 6.0 * delta))
			rod_bend = lerpf(rod_bend, 0.0, minf(1.0, 6.0 * delta))
		"charge":
			if boat == null:
				aim = -player.global_transform.basis.z
				aim = Vector3(aim.x, 0.0, aim.z).normalized()
			power = 0.5 - 0.5 * cos(state_t * CHARGE_RATE)
			_swing = lerpf(_swing, 1.5 + 0.7 * power, minf(1.0, 8.0 * delta))   # back over the shoulder
		"flight":
			var k := clampf(state_t / flight_time, 0.0, 1.0)
			_swing = lerpf(_swing, 0.5, minf(1.0, 14.0 * delta))
			rod_bend = lerpf(rod_bend, 0.25 * (1.0 - k), minf(1.0, 10.0 * delta))
			var arc := 1.2 + cast_dist * 0.11
			bob = flight_from.lerp(target, k) + Vector3.UP * arc * 4.0 * k * (1.0 - k)
			if k >= 1.0:
				_landed()
		"wait":
			_swing = lerpf(_swing, 0.7, minf(1.0, 4.0 * delta))
			rod_bend = lerpf(rod_bend, 0.03, minf(1.0, 4.0 * delta))
			dip = move_toward(dip, 0.0, delta * 1.6)
			nibble_in -= delta
			bite_in -= delta
			if bite_in <= 0.0:
				_bite()
			elif nibble_in <= 0.0 and bite_in > 0.7:
				nibble_in = rng.randf_range(1.4, 4.0)
				dip = rng.randf_range(0.25, 0.45)
				_snd("fish_nibble", bob)
				_splash(bob, 0.25)
			bob = target + Vector3(0.0, 0.025 * sin(state_t * 2.3) - 0.11 * dip, 0.0)
		"bite":
			dip = 1.0
			rod_bend = lerpf(rod_bend, 0.3, minf(1.0, 12.0 * delta))
			bob = target + Vector3(0.0, -0.16 + 0.02 * sin(state_t * 30.0), 0.0)
			hook_left -= delta
			if hook_left <= 0.0:
				Game.message.emit("Too slow. It is gone.")
				hooked = {}
				_go("wait")
				_plan_bite()
		"fight":
			_fight(delta)
			if state == "fight":
				_swing = lerpf(_swing, 0.75 + 0.45 * clampf(tension, 0.0, 1.0), minf(1.0, 7.0 * delta))
				rod_bend = lerpf(rod_bend, 0.12 + 0.75 * clampf(tension, 0.0, 1.1), minf(1.0, 9.0 * delta))
		"card":
			_swing = lerpf(_swing, 1.25, minf(1.0, 5.0 * delta))
			rod_bend = lerpf(rod_bend, 0.3, minf(1.0, 5.0 * delta))
	_place_rod()
	_place_line()
	_place_camera(delta)


# --- the body, the rod, the line -------------------------------------------------------------

## hero.gd calls this after the clip each frame (only while no fishing clips exist): the right hand holds the
## rod out in front, the left hand its grip.
func _pose(hero) -> void:
	if state == "off" or not hero.arms.has("Right"):
		return
	var frame: Basis = player.global_transform.basis
	var fwd := -frame.z
	var from: Vector3 = hero.shoulder("Right")
	var lift := 0.05 + 0.1 * clampf((_swing - 0.7), -0.3, 0.9)
	var grip := from + fwd * (0.36 - 0.12 * clampf(_swing - 1.0, 0.0, 1.0)) - frame.y * (0.3 - lift) + frame.x * 0.04
	if state == "fight":
		grip += frame.x * 0.05 * dir * (1.0 if phase == "surge" else 0.3) + frame.y * 0.03 * sin(fight_t * 11.0) * (1.0 if reel_held() else 0.0)
	hand_pos = hero.reach("Right", grip, -frame.y * 0.8 + frame.x * 0.5)
	if hero.arms.has("Left"):
		var at := hand_pos + rod_dir * 0.2 - frame.x * 0.05
		if state == "fight" and reel_held():
			at += frame.y * 0.035 * sin(fight_t * 14.0) + rod_dir * 0.035 * cos(fight_t * 14.0)   # winding
		hero.reach("Left", at, -frame.y * 0.8 - frame.x * 0.6)


func _place_rod() -> void:
	var hero = player.hero
	if hero != null and hero.poser != Callable(self, "_pose") and hero.hand >= 0:
		hand_pos = hero.skeleton.global_transform * hero.skeleton.get_bone_global_pose(hero.hand).origin
	elif hero == null:
		hand_pos = player.global_position + Vector3(0, 1.1, 0)
	if hand_pos == Vector3.ZERO:
		hand_pos = player.global_position + Vector3(0, 1.1, 0) + aim * 0.4
	# The rod points along the cast (toward the fish in a fight), raised by the swing.
	var flat := aim
	if state == "fight" or state == "wait" or state == "bite":
		var to := bob - hand_pos
		to.y = 0.0
		if to.length() > 0.5:
			flat = to.normalized()
	var pitch := _swing
	rod_dir = (flat * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
	var side := flat.cross(Vector3.UP).normalized()
	var up := side.cross(rod_dir).normalized()
	rod.global_transform = Transform3D(Basis(side, up, -rod_dir), hand_pos - rod_dir * 0.12)
	# The bend: each section tips a little further toward the line (down and to the side the fish pulls), so the
	# blank bows in one curve, most of it in the top third.
	if line.visible and state != "flight":
		var to_line: Vector3 = rod.global_transform.basis.inverse() * (bob - tip)
		var across := Vector2(to_line.x, to_line.y)
		if across.length() > 0.05:
			_bend_dir = _bend_dir.lerp(across.normalized(), 0.25).normalized()
	else:
		_bend_dir = _bend_dir.lerp(Vector2(0.0, -1.0), 0.1).normalized()
	var axis := Vector3(_bend_dir.y, -_bend_dir.x, 0.0).normalized()
	for i in rod_parts.size():
		var share: float = BEND_SHARE[i] if i < BEND_SHARE.size() else 0.3
		(rod_parts[i][0] as Node3D).basis = Basis(axis, rod_bend * share * 1.35)
	var last: Node3D = rod_parts[rod_parts.size() - 1][0]
	tip = last.global_transform * Vector3(0.0, 0.0, -float(rod_parts[rod_parts.size() - 1][1]))
	# The float.
	var eye: Vector3 = cam.global_position if cam.current else player.cam.global_position
	if bobber.visible:
		bobber.global_position = bob
		# Drawn larger the further off it floats, so it still reads at the end of a long cast.
		bobber.scale = Vector3.ONE * clampf(eye.distance_to(bob) / 7.0, 1.2, 3.2)
	if trophy.visible:
		# Hung by the mouth from the rod's tip, its flank to the camera.
		var len := trophy_len
		var n := eye - tip
		n = Vector3(n.x, 0.0, n.z).normalized()
		var x := Vector3.DOWN
		trophy.global_transform = Transform3D(Basis(x, n.cross(x), n).scaled(Vector3.ONE * len), tip - Vector3(0.0, 0.2 + len * 0.5, 0.0))


func _place_line() -> void:
	line_mesh.clear_surfaces()
	if not line.visible:
		return
	var a := tip
	var b := bob
	if state == "card":
		b = tip - Vector3(0.0, 0.2, 0.0)
	var eye: Vector3 = cam.global_position if cam.current else player.cam.global_position
	# Slack line bellies down (and lies on the water); under tension it pulls straight.
	var sag := 0.0
	match state:
		"flight": sag = a.distance_to(b) * 0.04
		"wait": sag = a.distance_to(b) * (0.09 - 0.05 * dip)
		"bite": sag = a.distance_to(b) * 0.015
		"fight": sag = a.distance_to(b) * 0.12 * clampf(1.0 - tension * 1.7, 0.0, 1.0)
		"ready", "charge": sag = 0.0
	var water := _water_y(b) + 0.015 if state != "card" else -INF
	var n := 16
	var along := (b - a).normalized()
	for flip in [1.0, -1.0]:   # drawn from both sides
		line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in n + 1:
			var k := float(i) / float(n)
			var p := a.lerp(b, k) - Vector3.UP * sag * 4.0 * k * (1.0 - k)
			p.y = maxf(p.y, water) if k > 0.0 else p.y
			var to_eye: Vector3 = eye - p
			var wide := maxf(0.004, to_eye.length() * 0.0014)
			var side: Vector3 = along.cross(to_eye).normalized() * wide * float(flip)
			line_mesh.surface_set_normal(Vector3.UP)
			line_mesh.surface_set_uv(Vector2(k, 0.0))
			line_mesh.surface_add_vertex(p - side)
			line_mesh.surface_set_normal(Vector3.UP)
			line_mesh.surface_set_uv(Vector2(k, 1.0))
			line_mesh.surface_add_vertex(p + side)
		line_mesh.surface_end()


func _place_camera(delta: float) -> void:
	if not cam.current:
		return   # a test's free camera has the view
	var base: Vector3 = player.global_position
	var side := Vector3(-aim.z, 0.0, aim.x)
	var pivot := base + Vector3(0.0, 1.55, 0.0)
	var want := base + Vector3(0.0, 2.0, 0.0) - aim * 2.9 + side * 1.05
	var look := base + aim * 7.0 + Vector3(0.0, 0.7, 0.0)
	if state == "flight" or state == "wait" or state == "bite" or state == "fight":
		look = look.lerp(bob + Vector3(0.0, 0.4, 0.0), 0.6)
		# Fishing from a height: look down at the float, from higher up.
		var drop := base.y - bob.y
		if drop > 3.0:
			want += Vector3(0.0, minf(2.0, drop * 0.15), 0.0)
	elif state == "card":
		want = base + Vector3(0.0, 1.75, 0.0) - aim * 2.3 + side * 1.2
		look = tip - Vector3(0.0, 0.5, 0.0)
	# Pulled in if something is in the way.
	var ray := PhysicsRayQueryParameters3D.create(pivot, want)
	ray.exclude = _exclude()
	var hit: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		want = pivot.lerp(hit["position"], 0.9)
	var k := 1.0 - exp(-4.5 * delta)
	var pos := cam.global_position.lerp(want, k)
	var goal := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
	cam.global_transform = Transform3D(cam.global_transform.basis.slerp(goal.basis, k).orthonormalized(), pos)
	cam.fov = lerpf(cam.fov, 58.0 if state == "fight" else 64.0, k)


func _plain(c: Color, lit := false) -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(c.r, c.g, c.b, 0.0 if lit else 1.0))
	return ImageTexture.create_from_image(img)


func _mat(c: Color, lit := false) -> ShaderMaterial:
	var m: ShaderMaterial = w.mat(_plain(c, lit))
	m.set_shader_parameter("ambient", Vector3(0.6, 0.58, 0.62))   # small things, lit like the body
	m.set_meta("light_cap", w.SIGN_LIGHTS)
	mats.append(m)
	return m


func _part(parent: Node3D, size: Vector3, at: Vector3, m: ShaderMaterial) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	return mi


## The rod (along its own -Z from the grip), the float, the line and the fish held up on a catch.
func _build_gear() -> void:
	rod = Node3D.new()
	rod.top_level = true
	rod.visible = false
	gear.add_child(rod)
	var grip := _mat(Color(0.12, 0.11, 0.1))
	var blank := _mat(Color(0.3, 0.28, 0.26))
	var metal := _mat(Color(0.4, 0.41, 0.42))
	var cork := _mat(Color(0.42, 0.33, 0.22))
	rod_mats = [grip, blank, metal, cork]
	_make_rod(1)

	bobber = Node3D.new()
	bobber.top_level = true
	bobber.visible = false
	gear.add_child(bobber)
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.14
	ball.radial_segments = 8
	ball.rings = 4
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, Color(0.66, 0.3, 0.2) if y < 4 else Color(0.74, 0.72, 0.66))
	var float_mat: ShaderMaterial = w.mat(ImageTexture.create_from_image(img))
	float_mat.set_shader_parameter("ambient", Vector3(0.7, 0.68, 0.7))
	mats.append(float_mat)
	var body := MeshInstance3D.new()
	body.mesh = ball
	body.material_override = float_mat
	body.position.y = 0.02
	bobber.add_child(body)
	_part(bobber, Vector3(0.012, 0.11, 0.012), Vector3(0, 0.13, 0), _mat(Color(0.2, 0.2, 0.2)))
	_part(bobber, Vector3(0.022, 0.03, 0.022), Vector3(0, 0.2, 0), _mat(Color(1.0, 0.62, 0.2), true))   # the night tip

	line = MeshInstance3D.new()
	line.top_level = true
	line.mesh = line_mesh
	line.visible = false
	var lm: ShaderMaterial = w.mat(_plain(Color(0.46, 0.5, 0.5), true))
	lm.set_shader_parameter("glow", 0.55)
	line.material_override = lm
	line.extra_cull_margin = 40.0
	gear.add_child(line)

	trophy = MeshInstance3D.new()
	trophy.top_level = true
	trophy.visible = false
	gear.add_child(trophy)


## The rod wears its tier: salvage is short and brown, carbon black, deepwire long with a pale blank.
func _dress_rod() -> void:
	var tier := maxi(1, rod_tier())
	var col: Color = Data.RODS[tier]["col"]
	(rod_mats[1] as ShaderMaterial).set_shader_parameter("albedo_tex", _plain(col))
	_make_rod(tier)


## A tapered cylinder along -Z from the node's origin (CylinderMesh stands on Y: turned down onto -Z).
func _taper(parent: Node3D, r0: float, r1: float, length: float, z: float, m: ShaderMaterial, sides := 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = r0
	cm.top_radius = r1
	cm.height = length
	cm.radial_segments = sides
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.basis = Basis(Vector3.RIGHT, -PI * 0.5)   # +Y (top) to -Z
	mi.position = Vector3(0, 0, z - length * 0.5)
	parent.add_child(mi)
	return mi


## The rod (original design): a rubber butt cap, a cork grip in two pieces either side of a reel seat, a spinning
## reel hung under it (body, spool, bail arm, crank), then the blank in ROD_SECTIONS tapered sections on pivots so it
## can bow, a guide ring under each joint and a tip-top. The grip is at the node's origin, the blank runs along -Z.
func _make_rod(tier: int) -> void:
	for c in rod.get_children():
		c.queue_free()
	rod_parts.clear()
	var grip: ShaderMaterial = rod_mats[0]
	var blank: ShaderMaterial = rod_mats[1]
	var metal: ShaderMaterial = rod_mats[2]
	var cork: ShaderMaterial = rod_mats[3]
	var len: float = ROD_LEN[tier]
	_taper(rod, 0.019, 0.019, 0.03, 0.15, grip)            # butt cap
	_taper(rod, 0.017, 0.015, 0.2, 0.12, cork)             # rear grip, under the hand
	_taper(rod, 0.012, 0.012, 0.1, -0.08, metal)           # reel seat
	_taper(rod, 0.015, 0.012, 0.1, -0.18, cork)            # fore grip
	# The reel, hung under the seat: a stem, the body, the spool facing up the rod, the bail and the crank.
	_part(rod, Vector3(0.008, 0.05, 0.014), Vector3(0, -0.035, -0.13), metal)
	var body := _taper(rod, 0.026, 0.026, 0.05, -0.1, grip, 10)
	body.position.y = -0.068
	var spool := _taper(rod, 0.022, 0.024, 0.03, -0.15, metal, 10)
	spool.position.y = -0.068
	var bail := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.026
	tm.outer_radius = 0.03
	tm.rings = 10
	tm.ring_segments = 4
	bail.mesh = tm
	bail.material_override = metal
	bail.basis = Basis(Vector3.RIGHT, PI * 0.5)
	bail.position = Vector3(0, -0.068, -0.17)
	rod.add_child(bail)
	_part(rod, Vector3(0.05, 0.006, 0.006), Vector3(0.045, -0.068, -0.1), metal)   # crank arm
	_part(rod, Vector3(0.012, 0.022, 0.012), Vector3(0.07, -0.058, -0.1), grip)    # knob
	# The blank.
	var parent: Node3D = rod
	var at := -0.23
	var each := (len - 0.23) / float(ROD_SECTIONS)
	var r_butt := 0.0115 if tier < 3 else 0.0105
	for i in ROD_SECTIONS:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0, at)
		parent.add_child(pivot)
		var ra := lerpf(r_butt, 0.0022, float(i) / float(ROD_SECTIONS))
		var rb := lerpf(r_butt, 0.0022, float(i + 1) / float(ROD_SECTIONS))
		_taper(pivot, ra, rb, each + 0.004, 0.0, blank, 6)
		# A guide ring under the joint (the tip gets the tip-top).
		var ring := MeshInstance3D.new()
		var rt := TorusMesh.new()
		var gr := 0.013 - 0.0016 * float(i)
		rt.inner_radius = gr * 0.7
		rt.outer_radius = gr
		rt.rings = 8
		rt.ring_segments = 3
		ring.mesh = rt
		ring.material_override = metal
		ring.basis = Basis(Vector3.RIGHT, PI * 0.5)
		ring.position = Vector3(0, -rb - gr - 0.004 if i < ROD_SECTIONS - 1 else 0.0, -each + 0.01)
		pivot.add_child(ring)
		if i < ROD_SECTIONS - 1:
			_part(pivot, Vector3(0.002, gr + 0.004, 0.004), Vector3(0, -rb - (gr + 0.004) * 0.5, -each + 0.01), metal)   # its foot
		rod_parts.append([pivot, each])
		parent = pivot
		at = -each


func fish_material(id: String) -> ShaderMaterial:
	if not _fish_mats.has(id):
		var m: ShaderMaterial = w.mat(FishMesh.skin(id))
		m.set_shader_parameter("ambient", Vector3(0.78, 0.76, 0.8))
		m.set_meta("light_cap", w.SIGN_LIGHTS)
		_fish_mats[id] = m
		if player != null and player.has_meta("mats"):
			(player.get_meta("mats") as Array).append(m)
	return _fish_mats[id]


func _show_trophy(entry: Dictionary) -> void:
	var id := str(entry["id"])
	trophy.mesh = FishMesh.mesh(id)
	trophy.material_override = fish_material(id)
	var len := maxf(0.12, float(entry["cm"]) / 100.0) if not Data.is_junk(id) else 1.0
	trophy_len = len
	trophy.visible = true


func _sea():
	var sea = w.island.get("sea")
	return sea if sea != null and sea is Object and sea.has_method("ripple") else null


## Rings spreading on the water (the sea's own, drawn by its shader; the reservoir is a sheet of the same sea).
func _ripple(at: Vector3, strength: float) -> void:
	var sea = _sea()
	if sea != null:
		sea.ripple(Vector3(at.x, _water_y(at), at.z), strength)


## Spray thrown up: a fish breaking the surface (the strike, a thrashing run).
func _spray(at: Vector3, size: float) -> void:
	_ripple(at, 0.6 + 0.6 * size)
	if w.vfx == null or w.vfx.get("steam") == null:
		return
	var y := _water_y(at)
	for i in int(4 + 6 * size):
		var a := rng.randf() * TAU
		var r := rng.randf() * 0.3
		w.vfx.steam.puff(Vector3(at.x + cos(a) * r, y + 0.1 + rng.randf() * 0.3 * size, at.z + sin(a) * r), 0.35 + 0.25 * size,
			Vector2(cos(a), sin(a)) * (0.8 + rng.randf()) * size, Color(0.62, 0.66, 0.68), 0.35, 0.1 + 0.14 * size, 2.2 + 1.5 * size, 1.2)


func _splash(at: Vector3, size: float) -> void:
	_ripple(at, 0.35 + 0.7 * size)
	if w.vfx == null or w.vfx.get("steam") == null:
		return
	var y := _water_y(at)
	for i in int(3 + 4 * size):
		var a := rng.randf() * TAU
		w.vfx.steam.puff(Vector3(at.x + cos(a) * 0.15, y + 0.06, at.z + sin(a) * 0.15), 0.55 + 0.25 * size,
			Vector2(cos(a), sin(a)) * 0.5 * size, Color(0.56, 0.6, 0.62), 0.3, 0.16 + 0.2 * size, 0.5, 1.5)


func _snd(name: String, at = null, pitch := 1.0) -> void:
	if sfx == null:
		return
	if at == null:
		sfx.play(name)
	else:
		sfx.play_at(name, at, 0.0, pitch)


func _rumble(weak: float, strong: float, time: float) -> void:
	if not Game.using_pad:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, weak, strong, time)


## The help line while the mode is up, named for the device in use.
func help_line() -> String:
	var k := Game.prompt_key
	match state:
		"ready":
			if boat != null:
				return "%s hold to cast   %s aim   %s back to the helm" % [k.call("fish_reel"), k.call("move_left"), k.call("fish_quit")]
			return "%s hold to cast   %s look to aim   %s pack up   %s phone" % [k.call("fish_reel"), k.call("look_left"), k.call("fish_quit"), k.call("phone")]
		"charge": return "%s let go to cast" % k.call("fish_reel")
		"wait": return "wait for the float to go under   %s reel in   %s pack up" % [k.call("fish_reel"), k.call("fish_quit")]
		"bite": return "%s strike!" % k.call("fish_reel")
		"fight": return "%s hold to reel, ease off when it runs   %s lean against the run   %s give up" % [
			k.call("fish_reel"), k.call("move_left"), k.call("fish_quit")]
		"card": return "%s carry on" % k.call("fish_reel")
	return ""


# --- from a boat ------------------------------------------------------------------------------

## Where he stands aboard: on the deck a metre in from the stern, riding the hull's pitch and roll (boats.gd KINDS'
## `deck` is the deck's height over the waterline in the hull's frame, bow +Z).
func _stern() -> Vector3:
	var k: Dictionary = Boats.KINDS.get(boat.kind, {})
	var deck := float(k.get("deck", 0.9))
	var shell: Node3D = boat.shell
	return shell.global_transform * Vector3(0.0, deck, -float(boat.length) * 0.5 + 1.1)


func _boat_aim_dir() -> Vector3:
	var back: Vector3 = -boat.global_transform.basis.z
	back = Vector3(back.x, 0.0, back.z).normalized()
	return back.rotated(Vector3.UP, boat_aim)


## Deep water: well clear of every shore (the sea's shore map saturates at 32 m) and out past the old city's coast.
func _deep(p: Vector3) -> bool:
	var sea = _sea()
	if sea != null and sea.has_method("shore_dist") and float(sea.shore_dist(Vector2(p.x, p.z))) < 30.0:
		return false
	return Vector2(p.x - 70.0, p.z - 70.0).length() > 330.0 or habitat(p) == "open"


# --- fish buyers -------------------------------------------------------------------------------

const BUY_COUNTER := 0.8      # noodle counters pay this share of a fish's value (the kiosk pays it all)
const BUY_NELL := 1.0         # Nell pays what the fish is worth

## The noodle counters (stalls.gd `counters`, the ward's stall, the night market's bar: group "fish_buyer") and Nell's
## ice table also buy fish. Their use control eats (or buys a skewer) as before; with fish in the cooler it opens a small
## buyer's list instead (fishing_ui.gd `open_buyer`) with that first. Junk is not bought here.
func _find_buyers() -> void:
	var seen := {}
	if w.island != null and w.island.get("stalls") != null:
		for c in w.island.stalls.counters:
			if is_instance_valid(c):
				_wrap_buyer(c, "NOODLE COUNTER", BUY_COUNTER, "EAT HERE  (%d CR)" % Game.FOOD_COST, seen)
	for c in get_tree().get_nodes_in_group("fish_buyer"):
		var m: Dictionary = c.get_meta("fish_buyer", {})
		_wrap_buyer(c, str(m.get("name", "NOODLE COUNTER")), float(m.get("rate", BUY_COUNTER)), str(m.get("own", "EAT HERE")), seen)


func _wrap_buyer(body: Node, title: String, rate: float, own_label: String, seen: Dictionary) -> void:
	if seen.has(body) or not body.has_meta("action"):
		return
	seen[body] = true
	var old_prompt: Callable = body.get_meta("prompt")
	var old_action: Callable = body.get_meta("action")
	var gesture := str(body.get_meta("gesture", ""))
	var gtime := float(body.get_meta("gesture_time", 0.0))
	body.remove_meta("gesture")
	var own := func() -> void:
		old_action.call()
		if gesture != "" and player != null:
			player.perform(gesture, Callable(), false, Vector4.ZERO, 0.0, gtime)
	body.set_meta("fish_buyer", {"name": title, "rate": rate, "own": own_label})
	body.set_meta("prompt", func() -> String:
		var p := str(old_prompt.call())
		return p + "  /  sell fish" if sellable() > 0 and not p.contains("Stand up") else p)
	body.set_meta("action", func() -> void:
		if sellable() > 0 and ui != null and not str(old_prompt.call()).contains("Stand up"):
			ui.open_buyer(title, rate, own_label, own)
		else:
			own.call())
	buyers.append(body)


## Fish (not junk) in the cooler.
func sellable() -> int:
	var n := 0
	for f: Dictionary in st()["cooler"]:
		if not Data.is_junk(str(f["id"])):
			n += 1
	return n


func price_at(f: Dictionary, rate: float) -> int:
	return 0 if Data.is_junk(str(f["id"])) else maxi(1, roundi(float(f["value"]) * rate))


## Sells every fish (junk stays in the cooler) at `rate`. Returns the credits.
func sell_fish(rate: float) -> int:
	var cooler := st()["cooler"] as Array
	var sum := 0
	var n := 0
	for i in range(cooler.size() - 1, -1, -1):
		if Data.is_junk(str(cooler[i]["id"])):
			continue
		sum += price_at(cooler[i], rate)
		cooler.remove_at(i)
		n += 1
	if n > 0:
		_paid(sum, n)
	return sum


## Sells cooler slot `i` at `rate` (0 for junk: left where it is).
func sell_at(i: int, rate: float) -> int:
	var cooler := st()["cooler"] as Array
	if i < 0 or i >= cooler.size() or Data.is_junk(str(cooler[i]["id"])):
		return 0
	var v := price_at(cooler[i], rate)
	cooler.remove_at(i)
	_paid(v, 1)
	return v


# --- test hooks -------------------------------------------------------------------------------

func _test_hook() -> void:
	var mode := OS.get_environment("LOWLIGHT_FISH")
	if mode == "":
		return
	if int(st().get("rod", 0)) <= 0:
		st()["rod"] = 1
		st()["equip"] = 1
	if OS.get_environment("LOWLIGHT_SHOT") != "" and OS.get_environment("LOWLIGHT_TIP") == "":
		Game.tips_on = false   # pictures of the mode without a tip card over them
	if mode.begins_with("boat"):
		_boat_hook.call_deferred(mode.trim_prefix("boat"))
		return
	if mode == "buyer":
		# In front of the night market's noodle bar with a cooler of fish (pictures of the buyer's list).
		fill_journal()
		for b in buyers:
			if str((b as Node).get_meta("fish_buyer", {}).get("name", "")) == "NELL'S FISH STALL":
				(b as Node).get_meta("action").call()
				return
		return
	if mode == "kiosk" or mode == "menu":
		if not tackle.placed.is_empty():
			var k: Node3D = tackle.placed[0]
			var out: Vector3 = tackle.front_of(k.global_position)
			player.global_position = k.global_position + out.normalized() * 2.6 + Vector3(0, 0.1, 0)
			player.look_at(Vector3(k.global_position.x, player.global_position.y, k.global_position.z), Vector3.UP)
		if mode == "menu" and ui != null:
			ui.open_menu()
		return
	if OS.get_environment("LOWLIGHT_CAM") == "":
		var site: Dictionary = Tackle.SITES[0]
		var edge := shore_edge(tackle.anchor(site), tackle.facing(site))
		if edge != Vector3.INF:
			var d: Vector3 = tackle.facing(site)
			var side := Vector3(-d.z, 0.0, d.x)
			player.global_position = edge - d * 1.3 + side * 6.0 + Vector3(0, 0.1, 0)
			player.look_at(player.global_position + d, Vector3.UP)
	player.velocity = Vector3.ZERO
	_hook_step.call_deferred(mode)


## LOWLIGHT_FISH=boat[<step>]: aboard a marina boat (LOWLIGHT_FISH_BOAT, default zephran) moved out to open water
## LOWLIGHT_FISH_OUT metres (default 90) off the marina's head, then at the stern with the rod; <step> as below
## ("", "wait", "fight", "card", ...).
func _boat_hook(mode: String) -> void:
	var m = w.get("marina")
	if m == null or m.crafts.is_empty():
		print("FISH HOOK: no marina")
		return
	var kind := OS.get_environment("LOWLIGHT_FISH_BOAT")
	var craft = m.crafts[0]
	for c in m.crafts:
		if c.kind == (kind if kind != "" else "zephran"):
			craft = c
			break
	player.global_position = craft.global_position
	player.enter_vehicle(craft)
	var out := float(OS.get_environment("LOWLIGHT_FISH_OUT")) if OS.get_environment("LOWLIGHT_FISH_OUT") != "" else 90.0
	var p: Vector3 = m.fw(Vector3(0, 0, Marina.HEAD[1] + out))
	var d: Vector3 = m.F.basis.z
	craft.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), Vector3(p.x, w.island.SEA_Y, p.z))   # bow to shore
	craft.place(craft.global_position)
	for i in 20:
		await get_tree().physics_frame
	boat_can = _boat_can_now()
	if not boat_can:
		print("FISH HOOK: cannot fish from the boat at ", craft.global_position, " exit ", craft.can_exit())
		return
	start(craft)
	print("FISH HOOK: boat ", craft.kind, " stern ", origin, " deep ", _deep(origin + aim * 15.0))
	_hook_step(mode if mode != "" else "ready", true)


func _hook_step(mode: String, started := false) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not started:
		if not _can_now():
			print("FISH HOOK: cannot fish from ", player.global_position)
			return
		start()
	if mode == "1" or mode == "ready":
		return
	if mode == "charge":
		_go("charge")
		set_process(true)
		return
	power = 0.55
	_go("charge")
	_place_rod()
	_cast()
	if state != "flight":
		return
	if mode == "cast":
		return
	state_t = flight_time
	bob = target
	_landed()
	if mode == "wait":
		bite_in = 9999.0
		return
	_bite()
	if mode == "bite":
		hook_left = 9999.0
		return
	_strike()
	if mode == "fight":
		progress = 0.45
		demo = OS.get_environment("LOWLIGHT_SHOT") != ""
		return
	progress = 1.0
	_land()
