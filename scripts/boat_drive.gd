extends CharacterBody3D
## A boat the player can drive (1 Dec 2026; the user: "i want to be able to drive boats"). Made by marina.gd, one per
## berth; the scenery boats on their loops (boats.gd) are a separate thing and keep running.
## The look comes from boats.gd (`_make`: the same hulls, cabins and lamps); this script takes its meshes into `shell`
## and drives them. It speaks the duck-typed vehicle interface player.gd, main.gd, sfx.gd, music.gd, tips.gd, vfx.gd,
## phone.gd and island.gd expect of car.gd (enter / leave / can_exit / exit_point / toggle_camera / kmh, speed, vel,
## slip, drift_points, flyer = false ...) plus `boat = true`, which island.gd (no salvage drone on the water), sfx.gd
## (engine voice) and tips.gd (the "boat" tip) look for.
## Handling: the hull keeps its momentum (`vel`) apart from where the bow points; the water pulls the sideways part
## back (`grip`), weakly while the power-slide button is held, which also swings the stern harder. Throttle on RT,
## reverse / water brake on LT, steer on the left stick (`drive_gas`, `drive_brake`, `move_left` / `move_right`,
## `jump` for the slide: the same actions as the cars). Steering bites a little at rest (a boat turns on its drive).
## On the water: the origin sits on `island.sea.height_at` (four points under the hull for pitch and roll; foils and
## planing hulls rise with speed), the body stays upright and only `shell` tilts. Collision is one box above the
## waterline, so it meets pontoons, quays and other boats but never the sea bed; hits shed speed.
## Spray puffs (vfx steam) at the bow and stern, `sea.ripple` rings and `sea.hull` foam (sea.gdshader) behind it.

const BoatsScript := preload("res://scripts/boats.gd")

## Handling per kind: top speed m/s, thrust m/s^2, turn rad/s, grip 1/s, rise (m of lift at speed), planing pitch (rad),
## engine voice [pitch x, dB +], name shown on getting in.
const HANDLING := {
	"skimmer": {"top": 21.0, "accel": 6.0, "turn": 1.05, "grip": 2.6, "rise": 0.75, "plane": 0.02, "voice": [1.15, -1.0], "label": "HYDROFOIL TAXI"},
	"bargehand": {"top": 8.0, "accel": 1.3, "turn": 0.22, "grip": 1.6, "rise": 0.0, "plane": 0.0, "voice": [0.55, 3.0], "label": "CONTAINER BARGE"},
	"netwinch": {"top": 11.0, "accel": 2.4, "turn": 0.42, "grip": 2.0, "rise": 0.0, "plane": 0.03, "voice": [0.7, 2.0], "label": "TRAWLER"},
	"warden": {"top": 25.0, "accel": 7.5, "turn": 1.0, "grip": 2.8, "rise": 0.8, "plane": 0.02, "voice": [1.05, 0.5], "label": "PATROL HYDROFOIL"},
	"zephran": {"top": 36.0, "accel": 10.0, "turn": 1.3, "grip": 3.2, "rise": 0.12, "plane": 0.07, "voice": [1.3, 1.5], "label": "OFFSHORE SPORT"},
}
## The helm view (the view button): the eye in the hull's frame (bow +Z, y from the waterline) and whether a roof keeps
## the rain off. The BARGEHAND has no crew: its view is from the sensor mast.
const HELM := {
	"skimmer": {"eye": Vector3(0.0, 1.95, -0.5), "roofed": true},
	"bargehand": {"eye": Vector3(0.0, 10.4, 15.6), "roofed": false},
	"netwinch": {"eye": Vector3(0.0, 3.8, 2.4), "roofed": true},
	"warden": {"eye": Vector3(0.0, 2.0, -0.7), "roofed": true},
	"zephran": {"eye": Vector3(0.55, 2.1, -1.75), "roofed": false},   # 1.9 until the rebuild: it sat low over the dash
}
const SEAT_YAW := 1.9         # how far the R-stick turns the helm view (rad)
const SEAT_PITCH := 0.5
const AGROUND_TIME := 1.5     # seconds on land (a warp, a glitch) before the boat is put back on open water
const MOOR_SWING := 0.05      # rad a moored boat swings on its lines
const MOOR_SURGE := 0.25      # m it surges along its berth
const SLIDE_GRIP := 0.5       # share of the grip left while the power-slide button is held
const SLIDE_YAW := 1.35       # the stern swings this much harder in a power slide
const DRAG := 0.12            # 1/s of speed lost to the water at any pace (plus the throttle's own fade)
const IDLE_DRAG := 0.35       # 1/s more off the throttle
const BRAKE := 0.9            # LT while moving ahead: this share of the thrust, backwards
const REVERSE := 0.3          # top speed astern, a share of the top
const BUMP_KEEP := 0.55       # share of the speed kept after hitting something
const BOX_LIFT := 0.55        # the collision box starts this far above the waterline (clear of the sea bed)

var world
var boats                     # boats.gd: builds the look, relights
var kind := ""
var title := ""
var spec := {"kind": "boat"}
var boat := true
var flyer := false
var jet = null
var in_cockpit := false
var cockpit_cam: Camera3D = null
var cockpit3d: Node3D = null
var rear_tyres: Array[Vector3] = []   # vfx.gd's road spray reads this: boats leave their own
var max_speed := 20.0
var accel := 6.0
var turn := 1.0
var grip := 2.5
var rise := 0.0
var plane := 0.0
var engine_voice := [1.0, 0.0]
var length := 10.0
var beam := 3.0
var speed := 0.0              # along the bow, signed
var vel := Vector3.ZERO       # momentum on the water plane
var vy := 0.0
var sliding := false
var slip := 0.0
var drift_points := 0.0
var driver: Node3D = null
var cam: Camera3D
var shell: Node3D
var look := Vector2.ZERO
var view_yaw := 0.0
var cam_offset := Vector3(0, 3.0, -11.0)
var look_rate := 0.0
var _dict := {}               # boats.gd's record of the look: mats, lamps (for `_relight`)
var _relight_clock := 0.0
var _wake_clock := 0.0
var _lift := 0.0
var _pitch := 0.0
var _roll := 0.0
var _heave := 0.0
var _bumped := 0.0
var roofed := false           # the helm view is under a roof: main.gd draws no rain over it
var _aground := 0.0
var _berth := Transform3D()   # where the boat was moored (taken on the first tick); it rides there on its lines
var _berth_set := false
var _moor_phase := 0.0


const FAR_DRAW := 650.0


func setup(w, boats_node, k: String, index: int) -> void:
	world = w
	boats = boats_node
	kind = k
	var h: Dictionary = HANDLING[k]
	var dims: Dictionary = BoatsScript.KINDS[k]
	title = {"skimmer": "SKIMMER", "bargehand": "BARGEHAND", "netwinch": "NETWINCH", "warden": "WARDEN", "zephran": "ZEPHRAN GT"}[k]
	spec = {"kind": "boat", "label": h["label"]}
	max_speed = h["top"]
	accel = h["accel"]
	turn = h["turn"]
	grip = h["grip"]
	rise = h["rise"]
	plane = h["plane"]
	engine_voice = h["voice"]
	length = dims["len"]
	beam = dims["beam"]
	name = "Craft%d_%s" % [index, k]
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# The look: boats.gd builds it on a body of its own; its meshes move into our shell, the body is dropped.
	_dict = boats_node._make(k, 100 + index)
	var src: Node3D = _dict["body"]
	shell = Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	for c in src.get_children():
		if c is MeshInstance3D:
			src.remove_child(c)
			shell.add_child(c)
			# 15-20 materials a boat: past FAR_DRAW they are specks costing a draw call each (5 Dec 2026, perf)
			(c as MeshInstance3D).visibility_range_end = FAR_DRAW
	src.free()
	_dict["body"] = shell
	var shape := BoxShape3D.new()
	var deck: float = dims["deck"]
	shape.size = Vector3(beam * 0.92, deck + 1.0 - BOX_LIFT, length * 0.9)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, BOX_LIFT + shape.size.y * 0.5, 0)
	add_child(cs)
	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 65.0
	cam.near = 0.05
	cam.far = 7000.0
	add_child(cam)
	cam_offset = Vector3(0.0, 1.9 + deck + beam * 0.25, -(length * 0.62 + 4.5))
	var helm: Dictionary = HELM[k]
	roofed = helm["roofed"]
	cockpit_cam = Camera3D.new()
	cockpit_cam.fov = 72.0
	cockpit_cam.near = 0.05
	cockpit_cam.far = 7000.0
	cockpit_cam.position = helm["eye"]
	cockpit_cam.rotation.y = PI   # Camera3D looks down -Z; the bow is +Z
	shell.add_child(cockpit_cam)
	_moor_phase = float(index) * 1.7
	set_meta("tip", "boat_board")
	set_meta("prompt", func() -> String: return "E: Take the helm of the %s" % title)
	set_meta("action", func() -> void: world.player.enter_vehicle(self))


## Keeps the sea bed's body out of our collisions (the box never reaches it, but a big swell could).
func ignore(body: PhysicsBody3D) -> void:
	add_collision_exception_with(body)


# --- the vehicle interface -------------------------------------------------------------------

func enter(who: Node3D) -> void:
	driver = who
	view_yaw = rotation.y
	cam.global_position = global_transform * cam_offset
	_aim_camera()
	_use_camera()
	Game.message.emit("%s  //  %s" % [title, str(spec["label"])])


func leave() -> void:
	driver = null
	look = Vector2.ZERO


func toggle_camera() -> void:
	in_cockpit = not in_cockpit
	if not in_cockpit:
		cam.global_position = global_transform * cam_offset
		_aim_camera()
	_use_camera()


func _use_camera() -> void:
	if in_cockpit:
		cockpit_cam.current = true
	else:
		cam.current = true


## Why the use control does not step off here (player.gd shows it instead of the cars' message).
func exit_hint() -> String:
	if vel.length() >= 4.0:
		return "Slow down and pull alongside a pontoon or quay to step off."
	return "Pull alongside a pontoon or quay to step off."


## Out onto a pontoon or a quay beside the hull, nearly stopped.
func can_exit() -> bool:
	return vel.length() < 4.0 and _step_off() != Vector3.INF


func exit_point() -> Vector3:
	var p := _step_off()
	return p if p != Vector3.INF else global_position + Vector3(0, 1.0, 0)


func _step_off() -> Vector3:
	var space := get_world_3d().direct_space_state
	var tries: Array[Vector3] = []
	for reach in [0.9, 1.8, 3.0]:
		for side in [1.0, -1.0]:
			for along in [0.0, -0.3, 0.3]:
				tries.append(Vector3(side * (beam * 0.5 + reach), 0.0, along * length))
		tries.append(Vector3(0.0, 0.0, -(length * 0.5 + reach)))
		tries.append(Vector3(0.0, 0.0, length * 0.5 + reach))
	for t in tries:
		var at: Vector3 = global_transform * t
		var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, global_position.y + 3.0, at.z), Vector3(at.x, global_position.y - 1.5, at.z))
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.normal.y < 0.7 or hit.position.y < -0.1:
			continue
		# Room to stand: nothing in the way at chest height between the deck and there.
		var q2 := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), hit.position + Vector3(0, 1.0, 0))
		q2.exclude = [get_rid()]
		if not space.intersect_ray(q2).is_empty():
			continue
		return hit.position + Vector3(0, 0.1, 0)
	return Vector3.INF


func kmh() -> int:
	return int(vel.length() * 3.6)


# --- driving ---------------------------------------------------------------------------------

const FAR_TICK := 250.0   # m from the camera: a boat tied up at its berth further off ticks every FAR_STEP ticks
const FAR_STEP := 6
var _far_skip := 0
var _lit := false   # relit at least once


## Smooth motion (17 Dec 2026): drawn between physics ticks, as car.gd; a jump between ticks is drawn at once.
var _tick_at := Vector3.INF


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func _physics_process(delta: float) -> void:
	if _tick_at != Vector3.INF and global_position.distance_squared_to(_tick_at) > 1.0:
		reset_physics_interpolation()
	_boat_tick(delta)
	_tick_at = global_position


func _boat_tick(delta: float) -> void:
	if Game.paused:
		return
	# Performance (4 Dec 2026): far off and tied up, nobody sees the surge and swing tick by tick, nor its relight
	# and spray.
	var far := false
	if driver != null or not _berth_set or vel.length_squared() > 0.25 or not _far_from_camera():
		_far_skip = 0
	else:
		_far_skip += 1
		if _far_skip < FAR_STEP:
			return
		_far_skip = 0
		delta *= FAR_STEP
		far = true
	var throttle := 0.0
	var steer := 0.0
	var slide := false
	if driver != null:
		throttle = Input.get_axis("drive_brake", "drive_gas")
		steer = Input.get_axis("move_right", "move_left")
		slide = Input.is_action_pressed("jump")
	var fwd := global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var along := vel.dot(fwd)
	var pace := vel.length()
	# Steering: a little at rest, full from 7 m/s, easing off near the top; reversed going astern.
	var bite := clampf(0.3 + pace / 10.0, 0.3, 1.0) * lerpf(1.0, 0.75, clampf(pace / max_speed, 0.0, 1.0))
	var yaw := steer * turn * bite * (SLIDE_YAW if slide and pace > 5.0 else 1.0)
	if along < -0.5:
		yaw = -yaw
	rotate_y(yaw * delta)
	fwd = global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	along = vel.dot(fwd)
	var side := vel.dot(right)
	if throttle > 0.0:
		if along >= -0.5:
			var fade := 1.0 - 0.75 * pow(clampf(along / max_speed, 0.0, 1.0), 2.0)
			along += accel * throttle * fade * delta
		else:
			along += accel * BRAKE * throttle * delta
	elif throttle < 0.0:
		if along > 0.5:
			along -= accel * BRAKE * -throttle * delta
		else:
			along -= accel * 0.5 * -throttle * delta
	else:
		along = move_toward(along, 0.0, absf(along) * IDLE_DRAG * delta + 0.3 * delta)
	along -= along * DRAG * delta
	along = clampf(along, -max_speed * REVERSE, max_speed)
	# The water pulls the sideways drift back; held, the slide button lets it run (and bleeds a little speed).
	var g := grip * (SLIDE_GRIP if slide else 1.0)
	side = move_toward(side, 0.0, absf(side) * g * delta + 0.5 * delta)
	if slide and pace > 5.0:
		along -= along * 0.1 * delta
	vel = fwd * along + right * side
	speed = along
	pace = vel.length()
	slip = rad_to_deg(absf(atan2(side, maxf(absf(along), 0.1)))) if pace > 2.0 else 0.0
	sliding = slip > 12.0 and pace > 6.0
	_score(delta, pace)
	# Across the water: a box above the waterline meets pontoons, quays and boats.
	var col := move_and_collide(Vector3(vel.x, 0.0, vel.z) * delta)
	if col != null:
		var n := col.get_normal()
		n.y = 0.0
		if n.length() > 0.1:
			n = n.normalized()
			var into := vel.dot(n)
			if into < 0.0:
				vel -= n * into * 1.25
				var hard := -into
				vel *= lerpf(1.0, BUMP_KEEP, clampf(hard / 8.0, 0.0, 1.0))
				var main = get_tree().current_scene
				if hard > 3.0 and _bumped <= 0.0 and main != null and main.get("sfx") != null:
					_bumped = 0.6
					main.sfx.play_at("fish_run", global_position)
	_bumped = maxf(0.0, _bumped - delta)
	velocity = vel
	_moored(delta, pace)
	_check_aground(delta)
	_ride(delta, yaw)
	if driver != null:
		_look(delta)
		if in_cockpit:
			cockpit_cam.rotation = Vector3(look.y * SEAT_PITCH / LOOK_PITCH, PI + look.x * SEAT_YAW / LOOK_YAW, 0.0)
		else:
			_follow_camera(delta)
	if far and _lit:
		return
	_relight_clock -= delta
	if _relight_clock <= 0.0:
		_relight_clock = 0.25
		_lit = true
		boats._relight(_dict)
	if far:
		return
	_effects(delta, pace)


func _far_from_camera() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var off := global_position - _berth.origin
	off.y = 0.0
	return off.length() <= 2.5 and cam.global_position.distance_to(global_position) > FAR_TICK


## Tied up at its berth (never driven off, or brought back and left there): it surges and swings a little on its
## lines instead of sitting dead still. Taken from the berth on the first tick.
func _moored(delta: float, pace: float) -> void:
	if not _berth_set:
		_berth = global_transform
		_berth_set = true
	if driver != null or pace > 0.5:
		return
	var off := global_position - _berth.origin
	off.y = 0.0
	if off.length() > 2.5:
		return
	var t := Time.get_ticks_msec() / 1000.0 + _moor_phase
	var bow := _berth.basis.z
	var side := _berth.basis.x
	var want := _berth.origin + bow * (MOOR_SURGE * sin(t * 0.37)) + side * (MOOR_SURGE * 0.4 * sin(t * 0.23 + 1.1))
	var k := clampf(delta * 0.8, 0.0, 1.0)
	global_position.x = lerpf(global_position.x, want.x, k)
	global_position.z = lerpf(global_position.z, want.z, k)
	var yaw := _berth.basis.get_euler().y + MOOR_SWING * sin(t * 0.29) * (8.0 / maxf(length, 8.0))
	rotation.y = lerp_angle(rotation.y, yaw, k)
	vel = Vector3.ZERO


## Somewhere a boat cannot float (a warp onto a quay, a glitch through a wall): after a moment it is put on the nearest
## open water.
func _check_aground(delta: float) -> void:
	var p := global_position
	if is_nan(world.terrain_at(Vector3(p.x, 0.5, p.z))):
		_aground = 0.0
		return
	_aground += delta
	if _aground < AGROUND_TIME:
		return
	_aground = 0.0
	var at := open_water(p)
	if at == Vector3.INF:
		return
	place(at)
	if driver != null:
		driver.global_position = global_position
	Game.message.emit("The %s was towed back onto open water." % title)


## Stops the boat at `at` (on the sea, keeping its heading).
func place(at: Vector3) -> void:
	global_position = Vector3(at.x, world.island.SEA_Y, at.z)
	_heave = 0.0
	vel = Vector3.ZERO
	velocity = Vector3.ZERO
	speed = 0.0
	sliding = false
	slip = 0.0
	drift_points = 0.0
	reset_physics_interpolation()


## The nearest point to `near` where this hull floats clear: water (terrain_at NAN), the sea's shore map at least
## beam + 3 m from land or anything low and solid, and nothing solid at the waterline round it. Rings out to 900 m;
## Vector3.INF if none.
func open_water(near: Vector3) -> Vector3:
	var sea = world.island.get("sea")
	var space := get_world_3d().direct_space_state
	var clear := beam * 0.5 + 3.0
	var r := 0.0
	while r <= 900.0:
		var n := 1 if r == 0.0 else int(ceil(TAU * r / 10.0))
		for i in n:
			var p := near + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * float(i) / float(n))
			if _floats(p, sea, space, clear):
				return Vector3(p.x, world.island.SEA_Y, p.z)
		r += 8.0
	return Vector3.INF


func _floats(p: Vector3, sea, space: PhysicsDirectSpaceState3D, clear: float) -> bool:
	for o in [Vector3.ZERO, Vector3(clear, 0, 0), Vector3(-clear, 0, 0), Vector3(0, 0, clear), Vector3(0, 0, -clear)]:
		if not is_nan(world.terrain_at(Vector3(p.x + o.x, 0.5, p.z + o.z))):
			return false
	if sea != null and sea.has_method("shore_dist") and sea.baked and sea.shore_dist(Vector2(p.x, p.z)) < clear:
		return false
	# Nothing solid from just over the waterline to mast height (pontoons, piers, a low deck, another boat).
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(clear * 2.0, 4.0, maxf(length, clear * 2.0))
	q.shape = box
	q.transform = Transform3D(Basis(), Vector3(p.x, world.island.SEA_Y + BOX_LIFT + 2.0, p.z))
	q.exclude = [get_rid()]
	return space.intersect_shape(q, 1).is_empty()


## Long power slides score like drifts (style pay while carrying a parcel).
func _score(delta: float, pace: float) -> void:
	if sliding and driver != null:
		drift_points += slip * pace * delta * 1.5
	elif drift_points > 0.0:
		if drift_points >= 150.0:
			Game.note_style(drift_points * 0.5)
			Game.message.emit("POWER SLIDE  +%d" % int(drift_points))
		drift_points = 0.0


func _water(xz: Vector2) -> float:
	return boats._water(xz)


## Sits the hull on the waves: heave toward the mean of four points, pitch and roll from their differences, lift and a
## bow-up trim with speed, a lean into turns. Only the shell tilts; the body keeps level for its box.
func _ride(delta: float, yaw: float) -> void:
	var p := global_position
	var fwd := global_transform.basis.z
	var right := global_transform.basis.x
	var half := length * 0.4
	var bw := beam * 0.45
	var hb := _water(Vector2(p.x + fwd.x * half, p.z + fwd.z * half))
	var hs := _water(Vector2(p.x - fwd.x * half, p.z - fwd.z * half))
	var hl := _water(Vector2(p.x + right.x * bw, p.z + right.z * bw))
	var hr := _water(Vector2(p.x - right.x * bw, p.z - right.z * bw))
	var share := clampf(absf(speed) / max_speed, 0.0, 1.0)
	_lift = lerpf(_lift, rise * smoothstep(0.35, 0.7, share), clampf(delta * 1.2, 0.0, 1.0))
	var flat := 1.0 - 0.65 * clampf(_lift / maxf(rise, 0.01), 0.0, 1.0) if rise > 0.0 else 1.0 - 0.4 * share
	var mean := (hb + hs + hl + hr) * 0.25
	var target := lerpf(world.island.SEA_Y, mean, flat) + _lift
	# Heavy hulls follow the swell slowly; small fast ones snap to it.
	var follow := clampf(delta * (2.0 + 30.0 / length), 0.0, 1.0)
	_heave = lerpf(_heave, target, follow) if _heave != 0.0 else target
	global_position.y = _heave
	var trim := plane * sin(clampf(share * 1.6, 0.0, 1.0) * PI * 0.5) * (1.0 - 0.4 * share)   # bow up, flattening near the top
	var want_pitch := atan2(hb - hs, half * 2.0) * flat + trim
	var want_roll := atan2(hr - hl, bw * 2.0) * flat + yaw * clampf(absf(speed) / 12.0, 0.0, 1.0) * (0.12 if beam < 4.0 else 0.04)
	_pitch = lerpf(_pitch, want_pitch, follow)
	_roll = lerpf(_roll, want_roll, follow)
	shell.basis = Basis(Vector3.RIGHT, -_pitch) * Basis(Vector3.BACK, _roll)


func _effects(delta: float, pace: float) -> void:
	var eye: Vector3 = boats._eye()
	if eye.distance_to(global_position) > 220.0:
		return
	var sea = world.island.get("sea")
	var tr := global_transform
	if sea != null and sea.has_method("hull"):
		sea.hull(self, global_position, tr.basis.z, length * 0.5, beam * 0.5, pace)
		sea.lamps(self, boats.world_lamps(_dict))
	_wake_clock -= delta
	if pace < 1.5 or _wake_clock > 0.0:
		return
	_wake_clock = lerpf(0.3, 0.06, clampf(pace / 30.0, 0.0, 1.0))
	var steam = world.vfx.steam if world.vfx != null and world.vfx.get("steam") != null else null
	var sea_y: float = world.island.SEA_Y
	var fast := clampf(pace / 25.0, 0.0, 1.0)
	var stern := tr * Vector3(0, 0, -length * 0.5)
	var bow := tr * Vector3(0, 0, length * 0.38)
	var side := tr.basis.x.normalized() * beam * 0.4
	if steam != null:
		var back := -tr.basis.z * pace * 0.25
		for s in [-1.0, 1.0]:
			# Low thin spray off the transom (1 Dec: big dense puffs read as cotton clouds on the wake).
			steam.puff(Vector3(stern.x, sea_y + 0.1, stern.z) + side * float(s), 0.8 + 0.4 * fast, Vector2(back.x, back.z),
				Color(0.5, 0.54, 0.56), 0.05 + 0.08 * fast, 0.45 + beam * 0.05 + fast * 0.35, 0.1, 1.0 + 0.5 * fast)
		# Bow spray: thrown out to both sides, more in a slide (on the side the hull is skidding into).
		var out := 0.04 + 0.1 * fast + (0.12 if sliding else 0.0)
		for s in [-1.0, 1.0]:
			var fling: Vector3 = tr.basis.x * float(s) * (1.5 + pace * 0.15)
			steam.puff(Vector3(bow.x, sea_y + 0.25, bow.z) + side * float(s) * 0.6, 0.5 + fast * 0.6, Vector2(fling.x, fling.z),
				Color(0.55, 0.58, 0.6), out, 0.45 + fast * 0.4, 0.15, 0.8)
	if sea != null and sea.has_method("ripple") and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.12:
		sea.ripple(Vector3(stern.x, sea_y, stern.z), clampf(pace / 15.0, 0.3, 1.2))


# --- the camera ------------------------------------------------------------------------------

const LOOK_YAW := 2.6
const LOOK_PITCH := 0.6
const LOOK_EASE := 6.0


func _look(delta: float) -> void:
	var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_down", "look_up"))
	look = look.lerp(Vector2(-stick.x * LOOK_YAW, stick.y * LOOK_PITCH), 1.0 - exp(-LOOK_EASE * delta))


func _follow_camera(delta: float) -> void:
	var facing := rotation.y
	if absf(speed) > 2.0 and vel.length() > 4.0:
		facing = lerp_angle(facing, atan2(vel.x, vel.z), 0.5)   # a slide shows as the hull angled across the screen
	view_yaw = lerp_angle(view_yaw, facing, minf(1.0, 6.0 * delta))
	var base := Vector3(global_position.x, world.island.SEA_Y, global_position.z)
	var frame := Transform3D(Basis(Vector3.UP, view_yaw + look.x) * Basis(Vector3.RIGHT, -look.y), base)
	var focus := base + Vector3(0.0, 1.6, 0.0)
	var want := frame * cam_offset
	var query := PhysicsRayQueryParameters3D.create(focus, want)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		want = focus.lerp(hit.position, 0.85)
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-6.0 * delta))
	var target := focus + frame.basis.z * 3.0
	if not cam.global_position.is_equal_approx(target):
		cam.look_at(target, Vector3.UP)


func _aim_camera() -> void:
	var target := global_position + Vector3(0.0, 1.6, 0.0) + global_transform.basis.z * 3.0
	if not cam.global_position.is_equal_approx(target):
		cam.look_at(target, Vector3.UP)
