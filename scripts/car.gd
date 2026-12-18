extends CharacterBody3D
## A drivable vehicle, built from a recipe in vehicles.gd (no model files).
## The body and canopy are smooth skins over interpolated cross-sections,
## textured by textures.gd, with shared neon trim. The nose points along +Z.
## The player gets in with E (see player.gd), drives with WASD, brakes with
## Space and gets out with E. The camera follows from behind while driving.

const Cabin := preload("res://scripts/cabin.gd")
const Cockpit3D := preload("res://scripts/cockpit3d.gd")
const Tex := preload("res://scripts/textures.gd")
const Flight := preload("res://scripts/flight.gd")
const Shape := preload("res://scripts/car_shape.gd")
const Contour := preload("res://scripts/car_contour.gd")
const VTex := preload("res://scripts/vehicle_tex.gd")

signal bumped(hit: float)     # m/s of speed lost into something in one tick, past BUMP_SIGNAL (feel.gd: shake, rumble, sound)
signal landed(impact: float)  # m/s into the ground at a touchdown from a jump or a drop (feel.gd)

const REVERSE_SPEED := 7.0
const BRAKE := 22.0
const COAST := 3.0
const HOVER_DRIFT_MIN := 8.0     # m/s: slower than this, holding drift just steers
const HOVER_DRIFT_YAW := 0.35    # extra nose swing while drifting, as a share of the turn rate
const HOVER_DRIFT_GRIP := 2.0    # how fast the line of travel follows the nose while drifting (per s)
const HOVER_DRIFT_MAX := deg_to_rad(70.0)   # the nose never gets further than this off the line
const HOVER_GRIP_BACK := 5.0     # and once let go, until it lines up again
const HOVER_DRIFT_DRAG := 14.0   # m/s per s of speed lost when sliding fully sideways
const POWER_FADE := 0.45  # share of `accel` gone at top speed: pull fades toward the top (squared), not a wall
const HANDBRAKE := 5.0     # how hard the handbrake slows a car that can drift
const SLIP_START := 4.5    # sideways speed (m/s) at which gripping tyres break loose
const SPIN_SHED := 5.0     # sliding, the tail's swing can only be slowed or reversed this fast (x the car's turn rate, per s)
const SNAP_KICK := 1.5     # tyres hooking up while the nose is still swinging back whip it on this much harder (snapback)
const SNAP_GRIP := 0.6     # share of the grip the tyres have for that time (so a held lock throws it the other way)
const SNAP_TIME := 0.4     # s after they hook up that the swing still carries on
const SLIP_END := 1.2      # sideways speed below which sliding tyres hook up again
const GRAVITY := 18.0

# Hills. A slope pulls the car downhill along its momentum; the tyres can only drive it up
# so steep a grade (`hill` per recipe), and stop it from creeping when it is left standing.
const GRADE_PULL := 0.6    # share of GRAVITY that pulls along a slope: 10.8 m/s^2 times the sine of it
const SPIN_BAND := 0.08    # grade (rise over run) beyond `hill` over which the tyres' drive fades to none
const UPHILL_TOP := 0.5    # uphill, top speed falls by this times the share of `accel` the slope takes
const OVERSPEED := 0.15    # downhill a car may run this far over max_speed (a fraction of it)
const SPEED_BLEED := 4.0   # m/s^2: speed over the top speed allowed here bleeds off this fast
const DOWNHILL_FREE := 1.0 # m/s^2 of downhill pull at which coasting stops slowing the car
const ROLL_BACK := 3.0     # m/s: fastest a car rolls back down a hill it cannot climb, throttle held
const HOLD_SPEED := 0.5    # m/s: slower than this with no throttle, the brakes hold the car on a slope
const HOLD_GRADE := 0.84   # grade (40 degrees) beyond which nothing holds: a parked car slides
const BANK_SLIDE := 8.0    # m/s of sideways slide down a slope per unit of grade beyond `hill`
const WALL_RIDE := 16.0    # m/s: at this pace and over, a car rides a bank without sliding down it
const ROUGH_TOP := 0.65    # share of max_speed kept off the road by a car with `rough` 0
const ROUGH_DRAG := 1.0    # m/s^2 of rolling resistance off the road with `rough` 0
const GROUND_CHECK := 0.25 # seconds between looks at what is under the car (road or open ground)
# Jumps. Snapping keeps the wheels down over small crests; where the ground falls away
# faster than LAUNCH_SPEED the car flies on its momentum and lands on its springs.
const SNAP := 0.5          # m: floor snap on level ground (more on a slope, see _physics_process)
const LAUNCH_SPEED := 4.5  # m/s: open ground falling away from the wheels faster than this is a jump
const ROAD_LAUNCH := 9.0   # m/s: the same on a road, which keeps a car planted over its crests and bank rims
const AIR_YAW := 0.2       # share of the steering that still turns the car in the air
const AIR_NOSE := 0.3      # rad/s: the body's nose drops this fast through a jump...
const AIR_PITCH := 0.3     # rad: ...down to this
const SQUASH := 0.012      # m the body dips per m/s of landing speed (into the ground)...
const SQUASH_MAX := 0.25   # m: ...up to this, twice that for a hard landing
const SETTLE := 0.3        # s after a landing in which the car stays planted (no bounce)
const HARD_LANDING := 12.0 # m/s into the ground: a heavy landing, which costs speed
const HARD_KEEP := 0.75    # share of the speed kept through a hard landing
const BUMP_SIGNAL := 2.5   # m/s lost in one tick that counts as a knock (`bumped`)
const BUMP_GAP := 0.25     # s: knocks closer than this are one (a scrape along a wall is not a drum roll)
const CHASE_FOV := 65.0    # the chase camera's field of view standing still...
const CHASE_FOV_RUSH := 11.0   # ...and degrees more at top speed (times speed squared), as flight.gd does in JET
const CEILING := 3000.0    # aircraft cannot climb above this (600 until 18 Dec: the user hit it); the Spire's beacon is at 273 m

var world
var spec := {}
var title := ""
var max_speed := 20.0
var accel := 8.0
var turn := 1.8
var lean := 0.0           # how far the body rolls into a turn (motorcycles)
var half_width := 1.0
var cam_offset := Vector3(0.0, 2.2, -6.0)
var flyer := false        # an aircraft: Space climbs, Shift descends, no wheels needed
var climb := 9.0          # vertical speed in m/s
var vy := 0.0
var clock := 0.0
var cockpit_cam: Camera3D # only on vehicles with a "cockpit" eye position
var in_cockpit := false
var cockpit3d: Node3D = null   # an aircraft's 3D cockpit (cockpit3d.gd)
var pods: Array[Node3D] = []
var fold := 1.0           # 1 = pods upright as wheels, 0 = pods flat as lift thrusters
var ground_speed := 18.0  # top speed of a hover vehicle while rolling on its pods
var air_speed := 20.0     # top speed in the air (max_speed for aircraft; HOVER_TOP of it for a road car)
# Road car hover (4 Dec 2026; the user: every car can hover, the wheels folding flat under the body like the
# period film's flying car, no jet cockpit). `fly_mode` toggles it on the ground or in the air; while `hovering` the
# car flies `_fly`'s HOVER mode exactly as the hover cars do (no JET); `landing` sets it down, then the wheels come
# back. `hover_f` is the wheels' fold, 0 down (rolling) to 1 flat under the floor (turbines).
var hover_able := false
var hovering := false
var landing := false
var hover_f := 0.0
var wheel_pivots: Array[Node3D] = []
const HOVER_TOP := 0.85       # share of the road top speed in the air
const HOVER_LOW := 0.6        # share of it hovering low over the ground
const HOVER_LIFT := 0.38      # metres the body floats over the road while hovering low
const HOVER_FOLD := 2.2       # fold rate (1/s): about half a second
const HOVER_POP := 3.0        # m/s up when it lifts off
var jet                   # flight.gd: JET mode and the disabled fall (aircraft only)

var speed := 0.0           # along the nose, signed
var vel := Vector3.ZERO    # momentum on the ground plane; differs from the nose when sliding
var sliding := false
var spin := 0.0            # rad/s the nose is turning; while sliding it has momentum (see SPIN_SHED)
var _snap := 0.0           # s left of carried swing after the tyres hook up
var _slide_side := 0.0     # which way the momentum lay off the nose in the slide (+ left)
var slip := 0.0            # drift angle in degrees
var hover_slide := false   # HOVER mode drift: moving along `travel` while the nose points elsewhere
var travel := 0.0          # its line of travel (a heading, like rotation.y)
var drift_points := 0.0
var grip := 30.0           # sideways grip in m/s^2 while the tyres hold
var slide_grip := 14.0     # sideways grip once they have let go (at 36 km/h); lower = wider slides
var can_drift := true
var hill := 0.42           # steepest grade (rise over run) the tyres climb from a standstill
var rough := 0.3           # how well it copes off the road: 0 road car ... 1 no worse than on the road
var boost := 0.0           # m/s over max_speed earned running downhill, bleeding away off the slope
var off_road := false      # on open ground rather than a road or graded track (looked at every GROUND_CHECK)
var _ground_clock := 0.0
var _air := false          # flying: off the ground by a jump or a drop, not by a small crest
var _settle_clock := 0.0   # counts down SETTLE after a landing
var rear_tyres: Array[Vector3] = []
var fx_clock := 0.0
var view_yaw := 0.0        # where the chase camera is looking from
var look := Vector2.ZERO   # right-stick look while driving or in HOVER (yaw, pitch in rad), eased; JET has its own (flight.gd)
var seat_rest := Vector3.ZERO   # the seat / cockpit camera's resting rotation, which `look` turns away from
var driver: Node3D = null
var _bump_clock := 0.0
## A driver with no body (patrol.gd's corp units): {throttle, steer, handbrake} read in place of the pad while
## nobody is in the seat. Empty for every other vehicle.
var ai := {}
var cam: Camera3D
var shell: Node3D          # holds every visible part, so the body can lean
var spinners: Array[Node3D] = []
var front_pivots: Array[Node3D] = []
var steering_wheel: Node3D = null   # the cabin's wheel (cabin.gd); turned with the front wheels
var steering_base := Basis()
var _body_rows: Array = []

var _nose_z := 0.0
var _length := 1.0
var _box_front := 1.0      # how far the collision box reaches ahead of and behind the origin
var _box_back := 1.0
var _top_ratio := 0.8
# A contoured body (car_contour.gd; recipe "contour"): its params, lofted rows, and what the section needs.
var _contour := {}
var _contour_rows: Array = []
var _contour_wheels: Array = []
var _glass_front := 0.0
var _glass_rear := 0.0
var _tail_z := 0.0
var _skin_faces := PackedVector3Array()   # the body skin's triangles, for `_surface_y` (parts laid flush on it)

# Lamps (`_lamps`): the "lamp" and "tail" materials, where the beams start (body space), and what is lit now.
var _lamp_mat: ShaderMaterial = null
var _tail_mat: ShaderMaterial = null
var _beam_at := Vector3.ZERO
var _brake_at := Vector3.ZERO
var _lamp_state := -1          # 0 parked, 1 driving, 2 braking


func build(w, rng: RandomNumberGenerator, recipe: Dictionary) -> void:
	world = w
	spec = recipe
	title = spec["name"]
	max_speed = spec["max_speed"]
	accel = spec["accel"]
	turn = spec["turn"]
	lean = spec.get("lean", 0.0)
	flyer = spec.get("fly", false)
	climb = spec.get("climb", 9.0)
	ground_speed = spec.get("ground_speed", 18.0)
	grip = spec.get("grip", 30.0)
	slide_grip = spec.get("slide", 14.0)
	can_drift = spec.get("drift", true) and not flyer
	hill = spec.get("hill", 0.42)
	rough = spec.get("rough", 0.3)
	_top_ratio = spec.get("top_ratio", 0.8)
	if flyer:
		jet = Flight.new(self, spec.get("jet", {}))
	air_speed = max_speed
	hover_able = not flyer and not spec.get("wheels", []).is_empty() and spec.get("hover", true)
	if hover_able:
		air_speed = max_speed * HOVER_TOP
		ground_speed = spec.get("hover_low", max_speed * HOVER_LOW)
	# A "facet" body is hard-edged: crisp chamfers, flat-shaded panels, more stations along it.
	var facet: bool = spec.get("facet", false)
	if spec.has("seed"):
		# Its own random numbers, so adding the vehicle draws nothing from the world's.
		rng = RandomNumberGenerator.new()
		rng.seed = spec["seed"]

	var body: Array = spec["body"]
	var canopy: Array = spec["canopy"]
	body = _squared(spec)
	if spec.has("wheels"):
		spec["wheels"] = _tucked(spec)
	if not flyer and not spec.get("no_cabin", false):
		# Every road car with a glasshouse gets a 3D cabin and a driver's seat view (cabin.gd), sized from its shape.
		spec["cabin"] = Cabin.auto(spec)
		spec["cockpit"] = spec["cabin"]["eye"]
	var wheels: Array = spec.get("wheels", [])
	var nose: Array = body[0]
	var tail_st: Array = body[body.size() - 1]
	var mid: Array = body[body.size() / 2]
	_nose_z = nose[0]
	_length = float(nose[0]) - float(tail_st[0])
	_beam_at = Vector3(0.0, (float(nose[2]) + float(nose[4])) / 2.0 + 0.05, float(nose[0]) + 0.05)
	_brake_at = Vector3(0.0, float(tail_st[2]) + 0.7 * (float(tail_st[4]) - float(tail_st[2])), float(tail_st[0]) - 0.6)
	var height := 0.0
	var widest := 0.0
	for st in body:
		height = maxf(height, st[4])
		widest = maxf(widest, st[1])
	for st in canopy:
		height = maxf(height, st[3])
	height = spec.get("height", height)
	half_width = spec.get("half_width", widest)
	cam_offset = Vector3(0.0, 1.3 + height * 0.8, -(_length * 0.75 + 2.6))

	shell = Node3D.new()
	add_child(shell)

	# Materials.
	var colour: Color = spec["paint"]
	var glow_colour: Color = spec["glow"]
	var skin_opts: Dictionary = spec.get("skin", {}).duplicate()
	var axle_px: Array = []
	for wh in wheels:
		axle_px.append(int(round((_nose_z - float(wh[0])) / _length * 63.0)))
	skin_opts["axles"] = axle_px
	skin_opts["metres_per_px"] = _length / 64.0
	skin_opts["floor"] = mid[2]
	skin_opts["shoulder"] = mid[3]
	if not wheels.is_empty():
		skin_opts["wheel_radius"] = wheels[0][2]
	skin_opts["glow"] = glow_colour
	var mats := {
		"paint": w.mat(Tex.noise(rng, colour, 0.02)),
		"trim": w.mat(Tex.noise(rng, Color(0.07, 0.07, 0.08), 0.02)),
		"alloy": w.mat(Tex.noise(rng, Color(0.7, 0.7, 0.75), 0.04)),
		"lamp": w.mat(Tex.noise(rng, Color(0.9, 0.97, 1.0), 0.0), Vector2.ONE, Color.WHITE, 1.0),
		"tail": w.mat(Tex.noise(rng, Color(1.0, 0.1, 0.08), 0.0), Vector2.ONE, Color.WHITE, 1.0),
		"glow": w.mat(Tex.noise(rng, glow_colour, 0.0), Vector2.ONE, Color.WHITE, 1.0),
	}
	_lamp_mat = mats["lamp"]
	_tail_mat = mats["tail"]
	# The 64 px painters still run on the world's RNG, in the same order as before, so the city's random
	# numbers come out unchanged (vehicles are built before the rest of the city); their results are not
	# used. The vehicle wears vehicle_tex.gd's textures, which draw nothing from it.
	Tex.car_skin(rng, colour, skin_opts)
	Tex.car_glass(rng)
	Tex.car_tail(rng)
	Tex.car_wheel(rng, glow_colour)
	var hd_opts := {"length": _length, "glow": glow_colour, "doors": skin_opts.get("doors", 2)}
	for k in ["intake", "vents", "louvres", "stripe", "band", "lower", "windows", "markers"]:
		if skin_opts.has(k):
			hd_opts[k] = skin_opts[k]
	var axle_u: Array = []
	for wh in wheels:
		axle_u.append((_nose_z - float(wh[0])) / _length)
	hd_opts["axles"] = axle_u
	if not wheels.is_empty():
		hd_opts["wheel_r"] = wheels[0][2]
	var skin: ShaderMaterial = w.mat(VTex.skin(colour, hd_opts))
	var glass: ShaderMaterial = w.mat(VTex.glass())
	var tail_panel: ShaderMaterial = w.mat(VTex.tail())
	var rim: Array = spec.get("rim", ["dish", Color(0.72, 0.74, 0.8)])
	var wheel_mat: ShaderMaterial = w.mat(VTex.wheel(rim[0], rim[1], glow_colour, spec.get("tread", "road")))
	for m in [skin, glass, tail_panel, wheel_mat, mats["paint"], mats["trim"], mats["alloy"]]:
		# Lift the base light a little so the vehicle reads on a dark street.
		m.set_shader_parameter("ambient", Vector3(0.45, 0.42, 0.52))
	glass.set_shader_parameter("ambient", Vector3(0.6, 0.6, 0.7))
	set_meta("paint_mats", [skin, mats["paint"]])   # fleet_kit.gd tints these per instance (scenery cars)

	if spec.has("contour") and not facet:
		_contour = Contour.params(spec)
		_contour_rows = Contour.loft(body)
		_contour_wheels = wheels
		_glass_front = float(canopy[0][0])
		_glass_rear = float(canopy[canopy.size() - 1][0])
		_tail_z = float(body[body.size() - 1][0])
	# Wheel wells: road vehicles with arches get openings cut in the body's sides, lined, with an arch lip.
	var wells: bool = not flyer and not wheels.is_empty() and skin_opts.get("arches", true)
	var cuts: Array = []
	if wells:
		_body_rows = body
		var lip: float = 0.09 if spec.get("flares", false) else 0.06
		for wh in wheels:
			var parts := Shape.arch(wh[0], wh[2], float(mid[2]), lip)
			cuts.append(parts[0])
			var inner: float = float(wh[1]) - float(wh[3]) / 2.0 - 0.05
			var out: float = 0.06 if spec.get("flares", false) else (0.012 if not _contour.is_empty() else 0.028)   # a contoured fender rolls its edge
			var lip_mat: ShaderMaterial = mats["trim"] if spec.get("flares", false) else mats["paint"]
			for sd in [-1.0, 1.0]:
				_arch_surround(parts[1], inner, out, lip_mat, mats["trim"], sd, _contour.is_empty() or spec.get("flares", false))   # lip and well tunnel, on the body's curve
				_prism(parts[3], 0.01, mats["trim"], sd * inner)                 # the well's back wall

	# Body skin.
	var grid: Array = []
	var uvs: Array = []
	var contoured := not _contour.is_empty()
	var sections: Array = _smooth(body, 6) if facet else (_contour_rows if contoured else Shape.loft(body, 0.8))
	for st in sections:
		var half: PackedVector2Array
		var vs := PackedFloat32Array()
		if contoured:
			var r := Contour.ring(st, _top_ratio, wheels, _contour, _glass_front, _glass_rear, _nose_z, _tail_z)
			half = r[0]
			vs = r[1]
		else:
			half = _half_ring(st[1], st[2], st[3], st[4], true) if facet else Shape.wedge_ring(st[1], st[2], st[3], st[4], _top_ratio)
		var last := half.size() - 1
		var u := clampf((_nose_z - float(st[0])) / _length, 0.002, 0.998)
		var ring := PackedVector3Array()
		var ring_uv := PackedVector2Array()
		for j in half.size():                    # right side, floor to roof
			ring.append(Vector3(half[j].x, half[j].y, st[0]))
			ring_uv.append(Vector2(u, clampf(vs[j], 0.004, 0.996) if contoured else _ring_v(j, last, facet)))
		for j in range(last - 1, 0, -1):          # left side, roof back to floor
			ring.append(Vector3(-half[j].x, half[j].y, st[0]))
			ring_uv.append(Vector2(u, clampf(vs[j], 0.004, 0.996) if contoured else _ring_v(j, last, facet)))
		grid.append(ring)
		uvs.append(ring_uv)
	var deck_hole := PackedVector2Array()
	if spec.has("cabin"):
		deck_hole = Cabin.deck_hole(canopy, spec["cabin"])
	var axis_y := (float(mid[2]) + float(mid[4])) / 2.0
	var skin_mesh: ArrayMesh
	if contoured:
		skin_mesh = Contour.skin(grid, uvs, axis_y, cuts, 0.4 * float(mid[1]), deck_hole, bool(_contour.get("boxy", false)))
	else:
		skin_mesh = Shape.flat_skin(grid, uvs, true, axis_y, cuts, 0.4 * float(mid[1]), deck_hole)
	_add_array_mesh(skin_mesh, skin)
	_skin_faces = skin_mesh.get_faces()
	# The nose's end face in the body colour (1 Dec 2026: it was black trim, which read as a ragged bolted-on
	# bumper on the contoured noses); the facet craft keep their dark nose.
	if contoured and bool(_contour.get("boxy", false)):
		_facet_nose(grid[0], mats)                              # boxy: a nose of angled flat panels
		_boxy_trim(body, wheels, mats["trim"])
	elif contoured:
		_round_cap(grid[0], Vector3(0, 0, 1), mats["paint"])   # shaded as a roll into the smooth skin, no hard seam
	else:
		_cap(grid[0], Vector3(0, 0, 1), mats["trim"] if facet else mats["paint"])
	_cap(grid[grid.size() - 1], Vector3(0, 0, -1), tail_panel)

	# Greenhouse: faceted glass, black frames, a body-colour roof where it runs flat.
	var house := Shape.greenhouse(canopy, spec.get("greenhouse", "framed"), not _contour.is_empty())
	var roof_mat: ShaderMaterial = mats["paint"]
	match spec.get("roof", "paint"):
		"trim": roof_mat = mats["trim"]
		"glass": roof_mat = glass
	for part in [["glass", glass], ["roof", roof_mat], ["frame", mats["trim"]]]:
		if house[part[0]] != null:
			_add_array_mesh(house[part[0]], part[1])
	if spec.get("rear_louvres", false):
		_rear_louvres(canopy, mats["trim"])

	# Shared trim, placed from the body's own dimensions.
	if spec.get("auto_trim", true):
		var n1: Array = body[1]
		var tail_y: float = float(tail_st[2]) + 0.7 * (float(tail_st[4]) - float(tail_st[2]))
		w.box(Vector3(0.0, tail_y, float(tail_st[0]) - 0.004), Vector3(1.83 * tail_st[1], 0.035, 0.012), mats["tail"], false, shell)  # rear light bar, flush on the tail
		var glow_len: float = _length * 0.5
		var glow_z: float = _nose_z - _length / 2.0
		if not wheels.is_empty():
			glow_len = float(wheels[0][0]) - float(wheels[wheels.size() - 1][0]) - 0.1
			glow_z = (float(wheels[0][0]) + float(wheels[wheels.size() - 1][0])) / 2.0
			if wells:   # stop short of the wheel openings
				glow_len -= 2.0 * (float(wheels[0][2]) + 0.25)
		if not facet and not flyer and _facet_front.is_empty():
			_nose_lamps(grid[0], body, mats)
		for s in [-1.0, 1.0]:
			if facet or flyer:
				w.box(Vector3(0.52 * n1[1] * s, float(n1[4]) + 0.037, float(n1[0]) - 0.02), Vector3(0.6 * n1[1], 0.02, 0.05), mats["lamp"], false, shell)  # front light strips
			w.box(Vector3(0.9 * mid[1] * s, float(mid[2]) - 0.03, glow_z), Vector3(0.04, 0.02, glow_len), mats["glow"], false, shell)                  # underglow
	if spec.get("mirrors", true):
		var c1: Array = canopy[1]
		for s in [-1.0, 1.0]:
			_mirror(Vector3(float(c1[1]) - 0.02, float(c1[2]) + 0.04, float(c1[0]) - 0.1),
				Vector3(float(c1[1]) + 0.17, float(c1[2]) + 0.16, float(c1[0]) - 0.14), s, 1.0, glass, w, mats)
	if spec.get("sport", false):
		# (The black front splitter slab that stood out under the nose was taken off 1 Dec 2026.)
		for s in [-1.0, 1.0]:
			w.box(Vector3(0.25 * s, float(tail_st[2]) + 0.12, float(tail_st[0]) - 0.02), Vector3(0.16, 0.08, 0.05), mats["alloy"], false, shell)  # exhausts
		for i in 5:
			w.box(Vector3(-0.6 + 0.3 * float(i), float(tail_st[2]), float(tail_st[0]) + 0.07), Vector3(0.03, 0.09, 0.26), mats["trim"], false, shell)  # diffuser fins
	if spec.has("wing"):
		var wing: Array = spec["wing"]  # [z, y, width]
		var wz: float = wing[0]
		var wy: float = wing[1]
		w.box(Vector3(0.0, wy, wz), Vector3(wing[2], 0.035, 0.3), mats["paint"], false, shell)
		for s in [-1.0, 1.0]:
			w.box(Vector3(wing[2] / 2.0 * s, wy - 0.04, wz), Vector3(0.03, 0.17, 0.36), mats["paint"], false, shell)  # end plates
			_prism(PackedVector2Array([
				Vector2(wz + 0.33, wy - 0.27), Vector2(wz + 0.11, wy - 0.27), Vector2(wz - 0.07, wy - 0.01), Vector2(wz + 0.05, wy - 0.01),
			]), 0.025, mats["paint"], 0.27 * wing[2] * s)                                                             # swept pylons
	for part in spec.get("extras", []):
		if part[0] == "mirror":   # [ "mirror", housing centre (x > 0), scale ]: a stalked mirror each side
			var at: Vector3 = part[1]
			for s in [-1.0, 1.0]:
				_mirror(Vector3(at.x - 0.2 * float(part[2]), at.y - 0.06, at.z + 0.02), at, s, float(part[2]), glass, w, mats)
			continue
		w.box(part[1], part[2], mats[part[0]], false, shell)
	for plate in spec.get("plates", []):      # flat shapes such as wings: [material, outline (x, z), y, thickness]
		_plate(PackedVector2Array(plate[1]), plate[2], plate[3], mats[plate[0]])
	for fin in spec.get("fins", []):          # upright shapes: [material, side profile (z, y), half thickness, x]
		_prism(PackedVector2Array(fin[1]), fin[2], mats[fin[0]], fin[3])
	for fin in spec.get("canted_fins", []):   # fins leaning outward: [material, side profile (z, y), half thickness, x, cant (rad), root height]
		var hinge := Node3D.new()             # turned about the fin's root line, so the root stays on the body
		hinge.position = Vector3(fin[3], fin[5], 0.0)
		hinge.rotation.z = fin[4]
		shell.add_child(hinge)
		var lowered := PackedVector2Array()
		for q in fin[1]:
			lowered.append(Vector2(q.x, q.y - float(fin[5])))
		_prism(lowered, fin[2], mats[fin[0]], 0.0, hinge)
	# Thruster pods: [x, y, z, radius] (a fifth value sets the duct's depth). On the ground they stand
	# upright and act as wheels; in the air they fold flat to push down, and tilt to push forward.
	# `pods_fixed` craft (the HARROW) keep their fans flat on the ground too and stand on skids.
	for pod in spec.get("pods", []):
		var pivot := Node3D.new()
		pivot.position = Vector3(pod[0], pod[1], pod[2])
		pivot.set_meta("side", signf(pod[0]))
		shell.add_child(pivot)
		var spin := Node3D.new()
		spin.set_meta("radius", pod[3])
		pivot.add_child(spin)
		_nacelle(spin, pod[3], mats, float(pod[4]) if pod.size() > 4 else 0.26)   # every craft's pods are ducted fans now (30 Nov)
		pods.append(pivot)
	_pose_pods(0.0)
	if spec.has("cockpit"):                   # pilot's eye position, for the cockpit view
		cockpit_cam = Camera3D.new()
		cockpit_cam.position = spec["cockpit"]
		cockpit_cam.rotation.y = PI           # cameras look along -Z; the nose is +Z
		cockpit_cam.fov = 78.0
		cockpit_cam.near = 0.05
		cockpit_cam.far = 7000.0
		shell.add_child(cockpit_cam)
		if spec.has("cabin"):
			# A road car's 3D cabin (cabin.gd). Draws nothing from the world's RNG, unlike the craft dash below.
			cockpit_cam.rotation.x = float(spec["cabin"].get("pitch", -0.08))
			cockpit_cam.fov = float(spec["cabin"].get("fov", 78.0))
			var cabin_look := OS.get_environment("LOWLIGHT_CABIN_LOOK")   # "yaw,pitch" degrees: turn the seat view, for pictures
			if cabin_look != "":
				var lp := cabin_look.split_floats(",")
				cockpit_cam.rotation.y += deg_to_rad(lp[0])
				if lp.size() > 1:
					cockpit_cam.rotation.x += deg_to_rad(lp[1])
			Cabin.build(self, w, spec, mats, glow_colour)
		else:
			Tex.screen(rng, glow_colour)   # the old dash's screen texture, unused: its random numbers are shared with the city
			cockpit3d = Cockpit3D.build(self, w, spec["cockpit"], glow_colour)   # the 3D cockpit (cockpit3d.gd)
		seat_rest = cockpit_cam.rotation

	# Wheels: [z, x, radius, width]. x = 0 is a single centre wheel.
	for wh in wheels:
		var sides := [1.0] if is_zero_approx(wh[1]) else [-1.0, 1.0]
		for s in sides:
			var pivot := Node3D.new()
			pivot.position = Vector3(float(wh[1]) * s, wh[2], wh[0])
			pivot.set_meta("base", pivot.position)
			pivot.set_meta("side", 0.0 if is_zero_approx(wh[1]) else s)
			pivot.set_meta("r", float(wh[2]))
			pivot.set_meta("wd", float(wh[3]))
			pivot.set_meta("floor", float(_at_floor(body, float(wh[0]))))
			wheel_pivots.append(pivot)
			shell.add_child(pivot)
			if hover_able:
				# The lift glow: a disc on the wheel's outer face, which faces the road once it folds flat. Shown in hover.
				var ring := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.78 * float(wh[2])
				cm.bottom_radius = cm.top_radius
				cm.height = 0.01
				cm.radial_segments = 16
				ring.mesh = cm
				ring.material_override = mats["glow"]
				ring.rotation.z = PI / 2.0
				ring.position = Vector3((float(wh[3]) / 2.0 + 0.012) * (s if not is_zero_approx(wh[1]) else 1.0), 0.0, 0.0)
				ring.visible = false
				ring.name = "LiftGlow"
				pivot.add_child(ring)
			var spin := Node3D.new()
			spin.set_meta("radius", wh[2])
			pivot.add_child(spin)
			var mi := MeshInstance3D.new()
			mi.mesh = Shape.wheel_mesh(wh[2], wh[3], rim[0])   # axle along X, rim face towards +X
			if rim[0] == "spoke" or rim[0] == "turbine":
				# The brake caliper: on the steering pivot, so it turns with the wheel's steer but not its spin.
				var dish := minf(0.09, float(wh[3]) / 2.0 * 0.6)
				var cal := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.07, 0.2 * float(wh[2]), 0.3 * float(wh[2]))
				cal.mesh = bm
				cal.material_override = _caliper_mat(w)
				cal.position = Vector3(s * (float(wh[3]) / 2.0 - dish - 0.06), 0.36 * float(wh[2]) * cos(0.9), -0.36 * float(wh[2]) * sin(0.9))
				cal.rotation.x = 0.9
				pivot.add_child(cal)
			mi.material_override = wheel_mat
			if s < 0.0:
				mi.rotation.y = PI                     # rim face outward on the left too
			spin.add_child(mi)
			spinners.append(spin)
			if wh[0] > 0.0:
				front_pivots.append(pivot)
			else:
				rear_tyres.append(Vector3(float(wh[1]) * s, 0.0, wh[0]))

	floor_snap_length = SNAP  # holds the wheels to the road over the crest of a ramp
	var shape := BoxShape3D.new()
	shape.size = Vector3(half_width * 2.0, minf(height, 1.2), _length * 0.96)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, shape.size.y / 2.0, _nose_z - _length / 2.0)
	add_child(cs)
	_box_front = cs.position.z + shape.size.z / 2.0
	_box_back = shape.size.z / 2.0 - cs.position.z

	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = CHASE_FOV
	cam.near = 0.05
	cam.far = 7000.0
	add_child(cam)

	var verb := "Fly" if flyer else ("Ride" if lean > 0.0 else "Drive")
	set_meta("tip", "aircraft" if flyer else "vehicle")
	set_meta("prompt", func() -> String: return "E: %s the %s" % [verb, title])
	set_meta("action", func() -> void: world.player.enter_vehicle(self))


# --- mesh building -------------------------------------------------------------

## v on the body skin of ring point j of last: the wedge ring's points land on vehicle_tex.gd's bands; a
## facet ring spreads its 18 points evenly, as before.
func _ring_v(j: int, last: int, facet: bool) -> float:
	if facet:
		return clampf(float(j) / float(last), 0.004, 0.996)
	return clampf(Shape.RING_V[j], 0.004, 0.996)


func _add_array_mesh(mesh: ArrayMesh, material: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	shell.add_child(mi)


## Slats across the rear glass, where the greenhouse falls away behind its roof.
func _rear_louvres(canopy: Array, material: ShaderMaterial) -> void:
	var top := 0.0
	for st in canopy:
		top = maxf(top, st[3])
	var k := 0
	for i in canopy.size():
		if float(canopy[i][3]) > top - 0.06:
			k = i
	var a: Array = canopy[k]
	var b: Array = canopy[canopy.size() - 1]
	var run := float(a[0]) - float(b[0])
	if run < 0.3:
		return
	var slope := (float(a[3]) - float(b[3])) / run
	for n in 6:
		var t := 0.12 + 0.76 * float(n) / 5.0
		var z := lerpf(a[0], b[0], t)
		var y := lerpf(a[3], b[3], t) + 0.025
		if not _contour.is_empty():     # the curved glasshouse crowns its roof: sit on it, not under it
			y += Shape.ROOF_CROWN * (lerpf(a[3], b[3], t) - lerpf(a[2], b[2], t))
		var half := lerpf(a[1], b[1], t) * 0.8
		var slat: Node3D = world.box(Vector3(0.0, y, z), Vector3(2.0 * half, 0.02, 0.1), material, false, shell)
		slat.rotation.x = -atan(slope)


## Catmull-Rom interpolation through a list of stations (arrays of floats).
func _smooth(control: Array, steps: int) -> Array:
	var out: Array = []
	var n := control.size()
	for i in n - 1:
		var p0: Array = control[maxi(i - 1, 0)]
		var p1: Array = control[i]
		var p2: Array = control[i + 1]
		var p3: Array = control[mini(i + 2, n - 1)]
		for k in steps:
			var t := float(k) / float(steps)
			var row: Array = []
			for c in p1.size():
				row.append(0.5 * ((2.0 * p1[c]) + (-p0[c] + p2[c]) * t
					+ (2.0 * p0[c] - 5.0 * p1[c] + 4.0 * p2[c] - p3[c]) * t * t
					+ (-p0[c] + 3.0 * p1[c] - 3.0 * p2[c] + p3[c]) * t * t * t))
			out.append(row)
	out.append(control[n - 1])
	return out


## Right half of a body cross-section, from the centre of the floor up the side
## to the centre of the top, with the corners rounded off. Always 18 points, so
## a given point index is the same feature (sill, flank, shoulder) at every
## station; the body texture relies on that.
func _half_ring(w: float, floor_y: float, shoulder: float, top: float, facet := false) -> PackedVector2Array:
	var h := shoulder - floor_y
	var key := [
		Vector2(0.0, floor_y), Vector2(0.80 * w, floor_y), Vector2(0.97 * w, floor_y + 0.12 * h),
		Vector2(w, floor_y + 0.33 * h), Vector2(w, floor_y + 0.80 * h), Vector2(0.95 * w, shoulder),
		Vector2(_top_ratio * w, top), Vector2(0.55 * _top_ratio * w, top + 0.025), Vector2(0.0, top + 0.035),
	]
	if facet:
		# Hard-surface: a chined sill, a flat flank with a crease, a sharp shoulder line and a
		# raised spine, each edge only lightly chamfered.
		key = [
			Vector2(0.0, floor_y), Vector2(0.72 * w, floor_y), Vector2(0.98 * w, floor_y + 0.22 * h),
			Vector2(w, floor_y + 0.45 * h), Vector2(0.97 * w, floor_y + 0.86 * h), Vector2(0.99 * w, shoulder),
			Vector2(_top_ratio * w, top - 0.01), Vector2(0.30 * _top_ratio * w, top + 0.01), Vector2(0.0, top + 0.05),
		]
	var lo := 0.1 if facet else 0.25
	var out := PackedVector2Array([key[0]])
	for i in key.size() - 1:
		out.append(key[i].lerp(key[i + 1], lo))
		out.append(key[i].lerp(key[i + 1], 1.0 - lo))
	out.append(key[key.size() - 1])
	return out


## A ducted lift fan for a facet craft, axis along y like the cylinder pods: a faceted shroud
## with chamfered lips, an open duct, a lit fan face set in it and blades on a hub that turn
## with the pod (rolling on the ground, spinning up in the air).
func _nacelle(spin: Node3D, r: float, mats: Dictionary, h := 0.26) -> void:
	var sides := 12
	var ring := func(rad: float, y: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in sides:
			var a := TAU * (float(i) + 0.5) / float(sides)
			out.append(Vector3(cos(a) * rad, y, sin(a) * rad))
		return out
	# Shroud profile [radius share, y], outside then in: bottom lip, outer wall, top lip, inner wall.
	var profile := [
		[0.80, -h / 2.0], [0.92, -h / 2.0], [1.0, -h / 2.0 + 0.05], [1.0, h / 2.0 - 0.05],
		[0.92, h / 2.0], [0.80, h / 2.0], [0.74, h / 2.0 - 0.04], [0.74, -h / 2.0 + 0.04], [0.80, -h / 2.0],
	]
	var shroud := SurfaceTool.new()
	shroud.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lips := SurfaceTool.new()
	lips.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in profile.size() - 1:
		var a: PackedVector3Array = ring.call(r * float(profile[k][0]), profile[k][1])
		var b: PackedVector3Array = ring.call(r * float(profile[k + 1][0]), profile[k + 1][1])
		var st: SurfaceTool = shroud if k >= 1 and k <= 3 else lips
		for i in sides:
			var j := (i + 1) % sides
			_tri(st, a[i], b[i], b[j])
			_tri(st, a[i], b[j], a[j])
	_add_mesh_to(shroud, mats["paint"], spin)
	_add_mesh_to(lips, mats["trim"], spin)
	# The lit fan face, set into the bottom of the duct (the side that faces down in the air).
	var disc := SurfaceTool.new()
	disc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face: PackedVector3Array = ring.call(r * 0.74, -h / 2.0 + 0.06)
	var centre := Vector3(0.0, -h / 2.0 + 0.06, 0.0)
	for i in sides:
		_tri(disc, centre, face[i], face[(i + 1) % sides])
	_add_mesh_to(disc, mats["glow"], spin)
	# Hub and seven blades in front of the glow, so they cut dark shapes across it.
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub_lo: PackedVector3Array = ring.call(r * 0.2, -0.06)
	var hub_hi: PackedVector3Array = ring.call(r * 0.15, 0.08)
	var cap := Vector3(0.0, 0.1, 0.0)
	for i in sides:
		var j := (i + 1) % sides
		_tri(blades, hub_lo[i], hub_hi[i], hub_hi[j])
		_tri(blades, hub_lo[i], hub_hi[j], hub_lo[j])
		_tri(blades, hub_hi[i], cap, hub_hi[j])
	for n in 7:
		var a := TAU * float(n) / 7.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var t := Vector3(-d.z, 0.0, d.x)
		var up := Vector3(0.0, 0.03, 0.0)
		# A flat blade pitched across the flow: leading edge high, trailing edge low.
		var p0 := d * r * 0.18
		var p1 := d * r * 0.73
		_tri(blades, p0 + t * 0.04 + up, p1 + t * 0.08 + up, p1 - t * 0.08 - up)
		_tri(blades, p0 + t * 0.04 + up, p1 - t * 0.08 - up, p0 - t * 0.04 - up)
	_add_mesh_to(blades, mats["alloy"], spin)


## Flat end cap over a ring of points, textured edge to edge.
func _cap(ring: PackedVector3Array, facing: Vector3, material: ShaderMaterial) -> void:
	var kept := PackedVector3Array()     # a contoured ring doubles its crease points: one of each will do
	for v in ring:
		if kept.is_empty() or kept[kept.size() - 1].distance_squared_to(v) > 1e-10:
			kept.append(v)
	if kept.size() > 2 and kept[0].distance_squared_to(kept[kept.size() - 1]) < 1e-10:
		kept.remove_at(kept.size() - 1)
	ring = kept
	var flat := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in ring:
		flat.append(Vector2(v.x, v.y))
		lo = lo.min(Vector2(v.x, v.y))
		hi = hi.max(Vector2(v.x, v.y))
	var idx := Geometry2D.triangulate_polygon(flat)
	if idx.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, idx.size(), 3):
		var t := [idx[i], idx[i + 1], idx[i + 2]]
		var n := (ring[t[1]] - ring[t[0]]).cross(ring[t[2]] - ring[t[0]])
		if n.dot(facing) > 0.0:
			t = [t[0], t[2], t[1]]
		for v in t:
			st.set_normal(facing)
			st.set_uv(Vector2((ring[v].x - lo.x) / (hi.x - lo.x), 1.0 - (ring[v].y - lo.y) / (hi.y - lo.y)))
			st.add_vertex(ring[v])
	_add_mesh(st, material)


## The faceted nose of a boxy road car (4 Dec 2026, the user: a few extra panels with angles, the 80s wedge's
## angularity for few triangles). A short loft forward from the nose ring through NOSE_FACETS sections, each
## [forward m, side chamfer m, top drop, chin rise (shares of the face's height)], every panel flat-shaded: a raked
## lip off the bonnet, chamfered corners, a chin raked back (in trim black: the spoiler), a narrow rim, then the
## flat front face with a black lamp band and lamps let into it. About 100 triangles.
const NOSE_FACETS := [[0.0, 0.0, 0.0, 0.0], [0.13, 0.045, 0.30, 0.22], [0.165, 0.075, 0.36, 0.30]]
const NOSE_FACETS_TALL := [[0.0, 0.0, 0.0, 0.0], [0.11, 0.045, 0.16, 0.14], [0.14, 0.07, 0.2, 0.2]]   # quad and bar lamps need a taller face
var _facet_front := PackedVector3Array()
func _facet_nose(ring: PackedVector3Array, mats: Dictionary) -> void:
	var kept := PackedVector3Array()
	for v in ring:
		if kept.is_empty() or kept[kept.size() - 1].distance_squared_to(v) > 1e-10:
			kept.append(v)
	if kept.size() > 2 and kept[0].distance_squared_to(kept[kept.size() - 1]) < 1e-10:
		kept.remove_at(kept.size() - 1)
	if kept.size() < 3:
		return
	var lo := INF
	var hi := -INF
	var wmax := 0.0
	for v in kept:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
		wmax = maxf(wmax, absf(v.x))
	var f := hi - lo
	if f < 0.05 or wmax < 0.1:
		_cap(ring, Vector3(0, 0, 1), mats["paint"])
		return
	var secs: Array = []
	for row in (NOSE_FACETS if spec.get("lamp_style", "quad") == "popup" else NOSE_FACETS_TALL):
		var s := PackedVector3Array()
		var sx := 1.0 - float(row[1]) / wmax
		var y0 := lo + float(row[3]) * f
		var sy := (f - (float(row[2]) + float(row[3])) * f) / f
		for v in kept:
			s.append(Vector3(v.x * sx, y0 + (v.y - lo) * sy, v.z + float(row[0])))
		secs.append(s)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chin := SurfaceTool.new()
	chin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := kept.size()
	for k in secs.size() - 1:
		var a_s: PackedVector3Array = secs[k]
		var b_s: PackedVector3Array = secs[k + 1]
		for j in n:
			var jn := (j + 1) % n
			var q := [a_s[j], a_s[jn], b_s[jn], b_s[j]]
			var nrm: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
			if nrm.length_squared() < 1e-12:
				nrm = (q[2] - q[1]).cross(q[3] - q[1])
			if nrm.length_squared() < 1e-12:
				continue
			nrm = nrm.normalized()
			var mid: Vector3 = (q[0] + q[2]) * 0.5
			if nrm.dot(Vector3(mid.x, mid.y - (lo + f * 0.5), 0.6)) < 0.0:
				nrm = -nrm
			var st := chin if nrm.y < -0.35 else paint
			for t in [[0, 1, 2], [0, 2, 3]]:
				var tri := [q[t[0]], q[t[1]], q[t[2]]]
				if ((tri[1] - tri[0]).cross(tri[2] - tri[0])).dot(nrm) > 0.0:
					tri = [tri[0], tri[2], tri[1]]
				for p in tri:
					st.set_normal(nrm)
					st.set_uv(Vector2(0.5 + p.x / (2.0 * wmax), 1.0 - (p.y - lo) / f))
					st.add_vertex(p)
	_add_mesh(paint, mats["paint"])
	_add_mesh(chin, mats["trim"])
	_facet_front = secs[secs.size() - 1]
	_cap(_facet_front, Vector3(0, 0, 1), mats["paint"])
	_headlamps(kept, hi, mats)
	_nose_details(kept, lo, hi, f, secs, mats)


## Headlamps on the faceted nose (4 Dec 2026, the user: the headlights matter, give them real shape). The recipe's
## "lamp_style": "quad" (default: two square lenses a side, each in a bright frame on a black bezel band), "popup"
## (pods in the bonnet that swing up when someone gets in and lie flush when parked; a slim parking-lamp strip on
## the face), "bar" (one light bar across the face over black louvres: the work vehicles). Every style has amber
## corner lamps on the chamfers. No random numbers.
const POD_LEN := 0.3
const POD_DEPTH := 0.11
const POD_OPEN := 0.62        # radians the pods swing up
var _pods: Array = []         # [pivot, closed angle]
func _headlamps(nose_ring: PackedVector3Array, hi: float, mats: Dictionary) -> void:
	var style: String = spec.get("lamp_style", "quad")
	var flo := INF
	var fhi := -INF
	for v in _facet_front:
		flo = minf(flo, v.y)
		fhi = maxf(fhi, v.y)
	var fz := _facet_front[0].z
	var fh := fhi - flo
	var fy := (flo + fhi) * 0.5 + 0.03 * fh
	var half := _ring_half(_facet_front, fy) - 0.025
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var amber := SurfaceTool.new()
	amber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bh := clampf(0.82 * fh, 0.05, 0.2)        # bezel band height
	_slab(trim, Vector3(-half, fy - bh / 2.0, fz - 0.004), Vector3(half, fy + bh / 2.0, fz + 0.006))
	for e in [fy - bh / 2.0, fy + bh / 2.0]:      # a bright lip along the bezel's top and bottom edges
		_slab(metal, Vector3(-half - 0.004, e - 0.004, fz - 0.004), Vector3(half + 0.004, e + 0.004, fz + 0.009))
	match style:
		"popup":
			var sh := clampf(0.22 * bh, 0.012, 0.025)    # parking strip, the pods do the real work
			for s in [-1.0, 1.0]:
				var x0: float = 0.5 * half * s
				var x1: float = 0.86 * half * s
				_slab(lamp, Vector3(minf(x0, x1), fy - sh / 2.0, fz + 0.005), Vector3(maxf(x0, x1), fy + sh / 2.0, fz + 0.009))
			_popup_pods(nose_ring, hi, mats)
		"bar":
			var lh := clampf(0.3 * bh, 0.018, 0.04)
			var ly := fy + bh / 2.0 - lh / 2.0 - 0.008
			_slab(lamp, Vector3(-0.84 * half, ly - lh / 2.0, fz + 0.005), Vector3(0.84 * half, ly + lh / 2.0, fz + 0.011))
			var lou := 0.012
			var y := ly - lh / 2.0 - 0.014
			while y - lou > fy - bh / 2.0 + 0.008:     # louvres under the bar
				_slab(metal, Vector3(-0.8 * half, y - lou * 0.4, fz + 0.005), Vector3(0.8 * half, y, fz + 0.012))
				y -= lou * 2.0
		_:   # quad
			var side := clampf(0.86 * bh, 0.05, 0.14)
			var gap := 0.18 * side
			var fr := clampf(0.12 * side, 0.005, 0.01)   # frame bar width
			for s in [-1.0, 1.0]:
				for k in 2:
					var xc: float = s * (0.92 * half - side * 0.5 - float(k) * (side + gap))
					var a := Vector3(xc - side / 2.0, fy - side / 2.0, fz)
					var c := Vector3(xc + side / 2.0, fy + side / 2.0, fz)
					_slab(lamp, a + Vector3(fr, fr, 0.003), c + Vector3(-fr, -fr, 0.007))       # lens, set back in its frame
					for bar in [[a, Vector3(c.x, a.y + fr, 0)], [Vector3(a.x, c.y - fr, 0), c],
							[a, Vector3(a.x + fr, c.y, 0)], [Vector3(c.x - fr, a.y, 0), c]]:
						_slab(metal, Vector3(bar[0].x, bar[0].y, fz + 0.004), Vector3(bar[1].x, bar[1].y, fz + 0.013))
					var d := 0.3 * side                 # the projector: a dark ring round a bright centre
					_slab(trim, Vector3(xc - d / 2.0, fy - d / 2.0, fz + 0.007), Vector3(xc + d / 2.0, fy + d / 2.0, fz + 0.0085))
					_slab(lamp, Vector3(xc - d / 4.0, fy - d / 4.0, fz + 0.0085), Vector3(xc + d / 4.0, fy + d / 4.0, fz + 0.0095))
					_slab(metal, Vector3(xc - side / 2.0 + fr, fy - side * 0.32 - 0.002, fz + 0.007), Vector3(xc + side / 2.0 - fr, fy - side * 0.32 + 0.002, fz + 0.0095))   # lens split
			var gx := 0.92 * half - 2.0 * side - gap - 0.012     # grille between the lamp pairs
			var bars := maxi(3, int((side * 0.9) / 0.016))
			for i in bars:
				var y := fy - side * 0.42 + side * 0.84 * float(i) / float(bars - 1)
				_slab(metal, Vector3(-gx, y - 0.0035, fz + 0.005), Vector3(gx, y + 0.0035, fz + 0.012))
			_slab(trim, Vector3(-0.012, fy - side * 0.45, fz + 0.012), Vector3(0.012, fy + side * 0.45, fz + 0.016))   # the badge bar
	# Amber corner lamps on the side chamfers, just behind the face.
	var ah := clampf(0.45 * bh, 0.03, 0.07)
	for s in [-1.0, 1.0]:
		var xo := _ring_half(_facet_front, fy)
		_slab(amber, Vector3(s * (xo + 0.004) - (0.03 if s > 0 else 0.0), fy - ah / 2.0, fz - 0.03),
			Vector3(s * (xo + 0.004) + (0.0 if s > 0 else 0.03), fy + ah / 2.0, fz + 0.002))
	_add_mesh(trim, mats["trim"])
	_add_mesh(lamp, mats["lamp"])
	_add_mesh(metal, mats["alloy"])
	_add_mesh(amber, _amber_mat(world))


## More panels on the faceted nose (4 Dec 2026, the user: more detail): an alloy splitter lip under the chin, fog lamps
## and a plate recess on the black chin (quad and bar styles; the pop-up cars get two intake slots instead), and a raised
## shut lines round the bonnet panel. All flat panels, a few dozen triangles. No random numbers.
func _nose_details(ring: PackedVector3Array, lo: float, hi: float, f: float, secs: Array, mats: Dictionary) -> void:
	var style: String = spec.get("lamp_style", "quad")
	var z0 := ring[0].z
	var hw := _ring_half(ring, lo + 0.25 * f)
	var s1: PackedVector3Array = secs[1]
	var y1 := INF
	for v in s1:
		y1 = minf(y1, v.y)
	var z1 := s1[0].z
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Splitter lip: a thin alloy blade along the chin's foot, standing a little proud.
	_slab(metal, Vector3(-0.86 * hw, lo - 0.006, z0 - 0.02), Vector3(0.86 * hw, lo + 0.006, z0 + 0.045))
	# The chin's plane: from its foot (z0, lo) to its top (z1, y1); a point at share t across it.
	var cn := Vector3(0.0, -(z1 - z0), y1 - lo).normalized()      # outward normal (forward and down)
	if cn.z < 0.0:
		cn = -cn
	var at := func(x: float, t: float, out: float) -> Vector3: return Vector3(x, lerpf(lo, y1, t), lerpf(z0, z1, t)) + cn * out
	if style == "popup":
		for sd in [-1.0, 1.0]:      # two intake slots, a dark recess framed in alloy
			var xa: float = sd * 0.3 * hw
			var xb: float = sd * 0.72 * hw
			_pod_quad(metal, at.call(xa, 0.3, 0.004), at.call(xb, 0.3, 0.004), at.call(xb, 0.8, 0.004), at.call(xa, 0.8, 0.004))
			_pod_quad(dark, at.call(xa + sd * 0.01, 0.38, 0.006), at.call(xb - sd * 0.01, 0.38, 0.006), at.call(xb - sd * 0.01, 0.72, 0.006), at.call(xa + sd * 0.01, 0.72, 0.006))
	else:
		var pw := minf(0.26, 0.36 * hw)       # plate recess: an alloy plate in a dark surround
		_pod_quad(dark, at.call(-pw, 0.22, 0.004), at.call(pw, 0.22, 0.004), at.call(pw, 0.86, 0.004), at.call(-pw, 0.86, 0.004))
		_pod_quad(metal, at.call(-pw + 0.012, 0.3, 0.006), at.call(pw - 0.012, 0.3, 0.006), at.call(pw - 0.012, 0.78, 0.006), at.call(-pw + 0.012, 0.78, 0.006))
		for sd in [-1.0, 1.0]:      # fog lamps out by the corners
			var xa: float = sd * 0.62 * hw
			var xb: float = sd * 0.8 * hw
			_pod_quad(metal, at.call(xa, 0.3, 0.004), at.call(xb, 0.3, 0.004), at.call(xb, 0.78, 0.004), at.call(xa, 0.78, 0.004))
			_pod_quad(lamp, at.call(xa + sd * 0.008, 0.38, 0.006), at.call(xb - sd * 0.008, 0.38, 0.006), at.call(xb - sd * 0.008, 0.7, 0.006), at.call(xa + sd * 0.008, 0.7, 0.006))
	# Bonnet shut lines: a thin dark gap round the bonnet panel, laid on the skin (dark, so they sit on any paint).
	var bw := 0.78 * _ring_half(ring, hi - 0.03)
	var zf := z0 - 0.05
	var zb := z0 - 0.05 - minf(1.1, 0.28 * _length)
	var lw := 0.007
	var line := func(a: Vector3, b: Vector3) -> void:
		var d := Vector3(b.x - a.x, 0, b.z - a.z)
		var n := maxi(1, int(ceil(d.length() / 0.12)))
		var side := Vector3(d.normalized().z, 0, -d.normalized().x) * lw * 0.5
		var prev := Vector3.INF
		for k in n + 1:
			var q: Vector3 = a.lerp(b, float(k) / float(n))
			var y := _surface_y(q.x, q.z)
			if y == -INF:
				prev = Vector3.INF
				continue
			var cur := Vector3(q.x, y + 0.005, q.z)
			if prev != Vector3.INF:
				_pod_quad(dark, prev - side, prev + side, cur + side, cur - side)
			prev = cur
	for sd in [-1.0, 1.0]:
		line.call(Vector3(sd * bw, 0, zf), Vector3(sd * bw, 0, zb))
	line.call(Vector3(-bw, 0, zb), Vector3(bw, 0, zb))
	_add_mesh(metal, mats["alloy"])
	_add_mesh(dark, mats["trim"])
	_add_mesh(lamp, mats["lamp"])
	_add_mesh(paint, mats["paint"])


## Pop-up pods: a wedge on a hinge at its back edge, its lid flush with the bonnet when shut; its lens face leans
## forward so it stands upright once swung open (the lens face is hidden in the body while shut).
func _popup_pods(nose_ring: PackedVector3Array, hi: float, mats: Dictionary) -> void:
	var z0 := nose_ring[0].z
	var hw := _ring_half(nose_ring, hi - 0.03)
	var zr := z0 - 0.04 - POD_LEN
	var yr := _surface_y(0.65 * hw, zr)
	var yf := _surface_y(0.65 * hw, z0 - 0.04)
	if yr == -INF or yf == -INF:
		return
	var slope := atan2(yf - yr, POD_LEN)          # the bonnet's rise toward the nose (negative: falls away)
	var ca := cos(POD_OPEN)
	var sa := sin(POD_OPEN)
	var lens_bot := Vector2(POD_LEN - POD_DEPTH * sa, -POD_DEPTH * ca)   # (z, y) in the pod's frame
	for s in [-1.0, 1.0]:
		var xa: float = 0.42 * hw * s
		var xb: float = 0.86 * hw * s
		var m: float = 0.012 * s
		var paint := SurfaceTool.new()
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dark := SurfaceTool.new()
		dark.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lens := SurfaceTool.new()
		lens.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top := 0.004
		var P := func(x: float, zy: Vector2) -> Vector3: return Vector3(x, zy.y, zy.x)
		var prof := [Vector2(0, top), Vector2(POD_LEN, top), lens_bot, Vector2(0, -POD_DEPTH * ca)]
		_pod_quad(paint, P.call(xa, prof[0]), P.call(xb, prof[0]), P.call(xb, prof[1]), P.call(xa, prof[1]))   # lid
		for x in [xa, xb]:
			_pod_quad(paint, P.call(x, prof[0]), P.call(x, prof[1]), P.call(x, prof[2]), P.call(x, prof[3]))  # sides
		_pod_quad(dark, P.call(xa, prof[1]), P.call(xb, prof[1]), P.call(xb, prof[2]), P.call(xa, prof[2]))    # lens face
		_pod_quad(dark, P.call(xa, prof[3]), P.call(xb, prof[3]), P.call(xb, prof[2]), P.call(xa, prof[2]))    # bottom
		# The lens: inset on the face, a few millimetres proud of it.
		var t0: Vector2 = prof[1].lerp(prof[2], 0.12)
		var t1: Vector2 = prof[1].lerp(prof[2], 0.88)
		var off := Vector3(0, sa, ca) * 0.003
		var xm := (xa + xb) * 0.5
		var g: float = 0.006 * s
		_pod_quad(lens, P.call(xa + m, t0) + off, P.call(xm - g, t0) + off, P.call(xm - g, t1) + off, P.call(xa + m, t1) + off)
		_pod_quad(lens, P.call(xm + g, t0) + off, P.call(xb - m, t0) + off, P.call(xb - m, t1) + off, P.call(xm + g, t1) + off)
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, yr, zr)
		pivot.rotation.x = -slope
		shell.add_child(pivot)
		for e in [[paint, mats["paint"]], [dark, mats["trim"]], [lens, mats["lamp"]]]:
			var mi := MeshInstance3D.new()
			mi.mesh = e[0].commit()
			mi.material_override = e[1]
			pivot.add_child(mi)
		_pods.append([pivot, -slope])


func _pod_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for t in [[a, b, c], [a, c, d], [a, c, b], [a, d, c]]:   # both windings, each with its own face normal
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
		for v in t:
			st.set_normal(n)
			st.add_vertex(v)


## Swing the pods open with a driver in, shut when parked.
func _pop_lamps(open: bool) -> void:
	for p in _pods:
		var pivot: Node3D = p[0]
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation:x", float(p[1]) - (POD_OPEN if open else 0.0), 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Boxy panels with depth (4 Dec 2026, the user: "give some dimensions with panels... hard edges"): black bumper
## bands standing proud of the nose and tail faces at the bottom, and a rocker skirt along each sill between the
## wheels, BUMP_OUT proud of the skin. Hard boxes in the trim colour. Only on boxy road cars with arches.
const BUMP_OUT := 0.025
const BUMP_H := 0.11
func _boxy_trim(body: Array, wheels: Array, trim: ShaderMaterial) -> void:
	if wheels.is_empty() or not spec.get("skin", {}).get("arches", true) or flyer:
		return
	var nose_st: Array = body[0]
	var tail_st: Array = body[body.size() - 1]
	for e in [[nose_st, 1.0], [tail_st, -1.0]]:
		if e[1] > 0.0 and not _facet_front.is_empty():
			continue    # the faceted nose has its own black chin
		var st: Array = e[0]
		var fl := float(st[2])
		var wdt := 2.0 * 0.8 * float(st[1])
		world.box(Vector3(0.0, fl + BUMP_H / 2.0, float(st[0]) + e[1] * BUMP_OUT / 2.0), Vector3(wdt, BUMP_H, BUMP_OUT + 0.02), trim, false, shell)
	if wheels.size() >= 2:
		var zf := float(wheels[0][0]) - float(wheels[0][2]) - 0.08
		var zr := float(wheels[wheels.size() - 1][0]) + float(wheels[wheels.size() - 1][2]) + 0.08
		if zf > zr:
			var zm := (zf + zr) / 2.0
			var fl := Contour._at(body, zm, 2)
			var h := 0.2 * (Contour._at(body, zm, 3) - fl)
			for sd in [-1.0, 1.0]:
				var x := _body_x(zm, fl + 0.5 * h) + BUMP_OUT / 2.0 - 0.01
				world.box(Vector3(sd * x, fl + 0.5 * h, zm), Vector3(BUMP_OUT + 0.02, h, zf - zr), trim, false, shell)


## Road car hover: lift off (wheels fold, the body floats) or, in the air, start setting down.
func _toggle_hover() -> void:
	if not hovering:
		var forward := global_transform.basis.z
		hovering = true
		landing = false
		speed = clampf(vel.dot(forward), -REVERSE_SPEED, air_speed)
		vy = HOVER_POP
		hover_slide = false
		travel = rotation.y
		_air = false
		drift_points = 0.0
		Game.message.emit("HOVER")
	elif not landing:
		landing = true
		Game.message.emit("LANDING")


## Back on the wheels: the momentum carries on along the nose.
func _end_hover() -> void:
	hovering = false
	landing = false
	hover_slide = false
	var forward := global_transform.basis.z
	vel = Vector3(forward.x, 0.0, forward.z) * speed
	vy = 0.0
	_air = false
	shell.rotation = Vector3.ZERO


## The wheels fold flat under the floor while hovering (tread down, turbines spinning) and come back down after.
## Each turns a quarter about the car's length, outer face down, and moves in and up so the flat disc sits under the
## body inside its well, not out past it. Centre wheels (the motorcycle) only rise.
func _fold_wheels(delta: float) -> void:
	hover_f = move_toward(hover_f, 1.0 if hovering else 0.0, HOVER_FOLD * delta)
	var e := hover_f * hover_f * (3.0 - 2.0 * hover_f)    # eased
	for pivot in wheel_pivots:
		var base: Vector3 = pivot.get_meta("base")
		var side: float = pivot.get_meta("side")
		var r: float = pivot.get_meta("r")
		var wd: float = pivot.get_meta("wd")
		var flat := Vector3(base.x - side * (r * 0.75), float(pivot.get_meta("floor")) - 0.5 * wd + 0.02, base.z)
		pivot.position = base.lerp(flat, e)
		pivot.rotation.z = -side * PI / 2.0 * e
		var glow := pivot.get_node_or_null("LiftGlow")
		if glow != null:
			glow.visible = e > 0.6
		if hovering:
			pivot.rotation.y = lerpf(pivot.rotation.y, 0.0, minf(1.0, 8.0 * delta))
	if hovering:
		for spin in spinners:
			spin.rotate_x((6.0 + absf(speed) * 0.4) * delta * e)   # turbines


## The body's floor height at z (stations, straight between).
static func _at_floor(body: Array, z: float) -> float:
	return Contour._at(body, z, 2)


## Wheels tucked into their wells (4 Dec 2026, the user: wheels sit in the wells, not out past the body like an
## open-wheeler's). A wheel in an arched body has its outer face TUCK of the body's width in at its axle (wedge ring
## K4, where the fender meets the tyre's top half), never further out than the recipe put it. Visual only: the
## physics never read a wheel's x. Open wheels (arches false), centre wheels and flyers are left alone.
const TUCK := 0.95
static func _tucked(spec: Dictionary) -> Array:
	var out: Array = []
	var arched: bool = not spec.get("fly", false) and spec.get("skin", {}).get("arches", true) and not spec.get("facet", false)
	for wh in spec.get("wheels", []):
		var row: Array = (wh as Array).duplicate()
		if arched and not is_zero_approx(float(row[1])):
			var w := Contour._at(spec["body"], float(row[0]), 1)
			row[1] = minf(float(row[1]), TUCK * w - float(row[3]) / 2.0)
		out.append(row)
	return out


## Squared ends for boxy road cars (4 Dec 2026): in plan an 80s wedge keeps nearly its full width to the nose and
## tail (a blunt, wide front and a chopped tail), where the old tables pinched both ends round. Every station's half
## width is raised to at least SQUARE of the body's widest; heights are left alone. Road cars with a boxy contour
## only (not flyers, facet craft, open-wheelers or "boxy": false). Writes spec["body"] so everything that reads the
## body (cabin, trim, lamps) sees the same one.
const SQUARE := 0.9
const END_DROP := 0.07
static func _squared(spec: Dictionary) -> Array:
	var body: Array = spec["body"]
	var c: Dictionary = spec.get("contour", {})
	if spec.get("fly", false) or spec.get("facet", false) or not spec.has("contour") or not c.get("boxy", true) \
			or not spec.get("skin", {}).get("arches", true):
		return body
	var widest := 0.0
	for st in body:
		widest = maxf(widest, float(st[1]))
	var out: Array = []
	for st in body:
		var row: Array = (st as Array).duplicate()
		row[1] = maxf(float(row[1]), SQUARE * widest)
		out.append(row)
	# A blunt end face, not a beak: the end station's shoulder and top stand at most END_DROP under the next one's.
	for e in [[0, 1], [out.size() - 1, out.size() - 2]]:
		var a: Array = out[e[0]]
		var b: Array = out[e[1]]
		a[3] = maxf(float(a[3]), float(b[3]) - END_DROP)
		a[4] = maxf(float(a[4]), float(b[4]) - END_DROP)
	spec["body"] = out
	return out


## A contoured nose's end face (1 Dec 2026: the flat cap met the smooth skin at a hard edge and showed faint steps):
## the same flat polygon, but laid as rings shrinking to its centre (CAP_RINGS shares of the way in) whose normals
## turn from the skin's outward lean at the rim to straight ahead in the middle, so the shading rolls over the edge.
## Flat in space, so the lamps let into the face (`_nose_lamps`) stay where they were.
const CAP_RINGS := [1.0, 0.93, 0.82, 0.62, 0.0]
const CAP_LEAN := [0.55, 1.1, 1.8, 3.2, 1.0]   # how far ahead (against the outward pull) each ring's normal leans


func _round_cap(ring: PackedVector3Array, facing: Vector3, material: ShaderMaterial) -> void:
	var kept := PackedVector3Array()
	for v in ring:
		if kept.is_empty() or kept[kept.size() - 1].distance_squared_to(v) > 1e-10:
			kept.append(v)
	if kept.size() > 2 and kept[0].distance_squared_to(kept[kept.size() - 1]) < 1e-10:
		kept.remove_at(kept.size() - 1)
	if kept.size() < 3:
		return
	var c := Vector3.ZERO
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in kept:
		c += v
		lo = lo.min(Vector2(v.x, v.y))
		hi = hi.max(Vector2(v.x, v.y))
	c /= float(kept.size())
	var span := hi - lo
	if span.x < 1e-4 or span.y < 1e-4:
		return
	var rings: Array = []
	var norms: Array = []
	for k in CAP_RINGS.size():
		var sh: float = CAP_RINGS[k]
		var pts := PackedVector3Array()
		var ns := PackedVector3Array()
		for v in kept:
			var p: Vector3 = c + (v - c) * sh
			p.z = v.z
			pts.append(p)
			var out := Vector3(v.x - c.x, (v.y - c.y) * (span.x / span.y), 0.0).normalized()
			ns.append(facing if sh == 0.0 else (out + facing * float(CAP_LEAN[k])).normalized())
		rings.append(pts)
		norms.append(ns)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := kept.size()
	var uv := func(p: Vector3) -> Vector2: return Vector2((p.x - lo.x) / span.x, 1.0 - (p.y - lo.y) / span.y)
	for k in rings.size() - 1:
		for j in n:
			var jn := (j + 1) % n
			var quad := [[k, j], [k + 1, j], [k + 1, jn], [k, j], [k + 1, jn], [k, jn]]
			for t in [quad.slice(0, 3), quad.slice(3, 6)]:
				var a: Vector3 = rings[t[0][0]][t[0][1]]
				var b: Vector3 = rings[t[1][0]][t[1][1]]
				var d: Vector3 = rings[t[2][0]][t[2][1]]
				var fn := (b - a).cross(d - a)
				if fn.length_squared() < 1e-14:
					continue
				var order := [0, 1, 2] if fn.dot(facing) < 0.0 else [0, 2, 1]
				for o in order:
					var e: Array = t[o]
					st.set_normal(norms[e[0]][e[1]])
					st.set_uv(uv.call(rings[e[0]][e[1]]))
					st.add_vertex(rings[e[0]][e[1]])
	_add_mesh(st, material)


## Extrudes a side profile (z, y points) across a width centred on x = centre.
## The body skin's top at (x, z): a ray straight down onto its triangles (-INF where it misses).
func _surface_y(x: float, z: float) -> float:
	var best := -INF
	var from := Vector3(x, 10.0, z)
	for i in range(0, _skin_faces.size(), 3):
		var a := _skin_faces[i]
		var b := _skin_faces[i + 1]
		var c := _skin_faces[i + 2]
		if minf(a.z, minf(b.z, c.z)) > z or maxf(a.z, maxf(b.z, c.z)) < z or minf(a.x, minf(b.x, c.x)) > x or maxf(a.x, maxf(b.x, c.x)) < x:
			continue
		var hit = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, a, b, c)
		if hit != null:
			best = maxf(best, (hit as Vector3).y)
	return best


## The nose ring's half width at height y (its widest crossing).
func _ring_half(ring: PackedVector3Array, y: float) -> float:
	var best := 0.0
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if (a.y - y) * (b.y - y) <= 0.0 and not is_equal_approx(a.y, b.y):
			best = maxf(best, absf(lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))))
	return best


## Headlamps that sit on the skin (1 Dec 2026; they were boxes floating over the bonnet). A nose with a face at
## least FACE_LAMPS tall gets two lamp strips let into that face, just proud of it; a low wedge nose gets two slit
## lamps laid on the bonnet's own curve, a few millimetres over it. A recipe's "nose_lamps": 2 doubles each
## strip into a twin-lamp cluster; "nose_lamp_y" sets their height as a share of the face (default 0.66).
const FACE_LAMPS := 0.16
func _nose_lamps(ring: PackedVector3Array, body: Array, mats: Dictionary) -> void:
	var lo := INF
	var hi := -INF
	for v in ring:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var face := hi - lo
	var twin: bool = int(spec.get("nose_lamps", 1)) == 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if face >= FACE_LAMPS:
		var y := lo + float(spec.get("nose_lamp_y", 0.66)) * face   # share of the face's height
		var half := _ring_half(ring, y) - 0.06
		var tall := clampf(0.2 * face, 0.035, 0.075)
		var z := _nose_z + 0.004
		for s in [-1.0, 1.0]:
			var spans := [[0.42, 0.92]] if not twin else [[0.38, 0.62], [0.68, 0.92]]
			for sp in spans:
				var x0: float = half * float(sp[0]) * s
				var x1: float = half * float(sp[1]) * s
				_slab(st, Vector3(minf(x0, x1), y - tall / 2.0, z - 0.006), Vector3(maxf(x0, x1), y + tall / 2.0, z))
		_add_mesh(st, mats["lamp"])
		return
	var n1: Array = body[1]
	var zc := float(n1[0]) - 0.02
	var w: float = float(n1[1])
	for s in [-1.0, 1.0]:
		var xs := []
		for k in 5:
			xs.append(s * w * lerpf(0.22, 0.82, float(k) / 4.0))
		for k in 4:
			var quad := []
			for c in [[xs[k], zc + 0.025], [xs[k + 1], zc + 0.025], [xs[k + 1], zc - 0.025], [xs[k], zc - 0.025]]:
				var y := _surface_y(c[0], c[1])
				if y == -INF:
					y = float(n1[4])
				quad.append(Vector3(c[0], y + 0.006, c[1]))
			Cabin._quad(st, quad[0], quad[1], quad[2], quad[3])
	_add_mesh(st, mats["lamp"])


## A box between two corners into a SurfaceTool (its six faces, double-sided not needed: closed).
func _slab(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var p := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z),
		Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	for f in [[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3], [5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4]]:
		Cabin._quad(st, p[f[0]], p[f[1]], p[f[2]], p[f[3]])


## The body's half width at (z, y): its wedge section at z, read at height y.
func _body_x(z: float, y: float) -> float:
	if not _contour.is_empty():
		return Contour.half_x(_contour_rows, z, y, _top_ratio, _contour_wheels, _contour, _glass_front, _glass_rear, _nose_z, _tail_z)
	var ring := Shape.wedge_ring(Cabin._body_at(_body_rows, z, 1), Cabin._body_at(_body_rows, z, 2),
		Cabin._body_at(_body_rows, z, 3), Cabin._body_at(_body_rows, z, 4), _top_ratio)
	for i in range(1, ring.size() - 1):
		var a := ring[i]
		var b := ring[i + 1]
		if y >= a.y and y <= b.y:
			return lerpf(a.x, b.x, (y - a.y) / maxf(b.y - a.y, 0.0001))
	return ring[1].x if y < ring[1].y else ring[ring.size() - 2].x


## A wheel arch's lip and the tunnel of its well, one side (sd). The lip follows the body's own curve at every
## height (sunk 2 cm into it, standing `out` proud), so there is no gap where the side tucks in or undercuts,
## and the tunnel runs from the well's inner edge right out to the skin, closing the opening's edge.
## `band` is Shape.arch's lip outline: the opening's edge (0..5), then the lip's outer edge back (6..11).
func _arch_surround(band: PackedVector2Array, inner: float, out: float, lip_mat: ShaderMaterial, well_mat: ShaderMaterial, sd: float, lip_on := true) -> void:
	# The band is the opening's edge (first half) and the lip's outer edge (second half, back the other way), the same
	# number of points each (car_shape.gd `arch`; since 4 Dec 2026 a curve, so not a fixed count).
	var m := band.size() / 2
	var steps := maxi(1, 20 / maxi(m - 1, 1))
	var ins: Array = []
	var outs: Array = []
	for i in m - 1:
		for k in steps:
			var t := float(k) / float(steps)
			ins.append(band[i].lerp(band[i + 1], t))
			outs.append(band[band.size() - 1 - i].lerp(band[band.size() - 2 - i], t))
	ins.append(band[m - 1])
	outs.append(band[m])
	var lip := SurfaceTool.new()
	lip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var well := SurfaceTool.new()
	well.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(p: Vector2, dx: float) -> Vector3:          # p is (z, y) in side view
		return Vector3(sd * (_body_x(p.x, p.y) + dx), p.y, p.x)
	for i in ins.size() - 1:
		var p0: Vector2 = ins[i]
		var p1: Vector2 = ins[i + 1]
		var q0: Vector2 = outs[i]
		var q1: Vector2 = outs[i + 1]
		if not lip_on:      # a contoured fender keeps a crisp cut edge: only the well's tunnel
			Cabin._quad(well, Vector3(sd * inner, p0.y, p0.x), at.call(p0, -0.005), at.call(p1, -0.005), Vector3(sd * inner, p1.y, p1.x))
			continue
		Cabin._quad(lip, at.call(p0, out), at.call(q0, out), at.call(q1, out), at.call(p1, out))       # face
		Cabin._quad(lip, at.call(p0, -0.02), at.call(p0, out), at.call(p1, out), at.call(p1, -0.02))   # edge at the opening
		Cabin._quad(lip, at.call(q0, out), at.call(q0, -0.02), at.call(q1, -0.02), at.call(q1, out))   # outer edge
		Cabin._quad(well, Vector3(sd * inner, p0.y, p0.x), at.call(p0, -0.005), at.call(p1, -0.005), Vector3(sd * inner, p1.y, p1.x))
	for e in ([0, ins.size() - 1] if lip_on else []):
		Cabin._quad(lip, at.call(ins[e], -0.02), at.call(ins[e], out), at.call(outs[e], out), at.call(outs[e], -0.02))
	_add_mesh(lip, lip_mat)
	_add_mesh(well, well_mat)


## A door mirror (side s): a stalk from the body to a wedge housing in body colour that toes out, a rounded
## front cap, the mirror glass facing back, and an amber repeater along its outer edge.
func _mirror(root: Vector3, at: Vector3, s: float, k: float, glass: ShaderMaterial, w, mats: Dictionary) -> void:
	var house := SurfaceTool.new()
	var stalk := SurfaceTool.new()
	var face := SurfaceTool.new()
	var lamp := SurfaceTool.new()
	for st in [house, stalk, face, lamp]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(at.x * s, at.y, at.z)
	var r := Vector3(root.x * s, root.y, root.z)
	var hb := Basis.from_euler(Vector3(0.0, -0.18 * s, 0.0))
	Cabin._strut(stalk, r, c + hb * Vector3(-0.07 * s * k, -0.02 * k, 0.0), 0.022 * k)
	Cabin._cbox(house, Transform3D(hb, c), Vector3(0.19, 0.085, 0.06) * k, 0.022 * k)
	Cabin._cbox(house, Transform3D(hb, c + hb * Vector3(0.0, 0.0, 0.03 * k)), Vector3(0.17, 0.07, 0.04) * k, 0.03 * k)
	var hx := 0.08 * k
	var hy := 0.032 * k
	var z := -0.0305 * k
	Cabin._quad(face, c + hb * Vector3(-hx, -hy, z), c + hb * Vector3(hx, -hy, z), c + hb * Vector3(hx, hy, z), c + hb * Vector3(-hx, hy, z))
	Cabin._obox(lamp, Transform3D(hb, c + hb * Vector3(0.07 * s * k, -0.036 * k, 0.012 * k)), Vector3(0.05, 0.008, 0.03) * k)
	_add_mesh(house, mats["paint"])
	_add_mesh(stalk, mats["trim"])
	var mirror_glass: ShaderMaterial = glass.duplicate()
	mirror_glass.set_shader_parameter("ambient", Vector3(0.75, 0.78, 0.9))
	_add_mesh(face, mirror_glass)
	_add_mesh(lamp, _amber_mat(w))


static var _cal_mat: ShaderMaterial = null
static var _amb_mat: ShaderMaterial = null


func _caliper_mat(w) -> ShaderMaterial:
	if _cal_mat == null:
		_cal_mat = w.mat(Cabin._flat("caliper", Color(0.78, 0.12, 0.1)))
		_cal_mat.set_shader_parameter("ambient", Vector3(0.45, 0.42, 0.52))
	return _cal_mat


func _amber_mat(w) -> ShaderMaterial:
	if _amb_mat == null:
		_amb_mat = w.mat(Cabin._flat("repeater", Color(1.0, 0.62, 0.15)), Vector2.ONE, Color.WHITE, 1.0)
	return _amb_mat


func _prism(profile: PackedVector2Array, half: float, material: ShaderMaterial, centre := 0.0, parent: Node3D = null) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := centre - half
	var hi := centre + half
	var tris := Geometry2D.triangulate_polygon(profile)
	for x in [lo, hi]:
		for i in range(0, tris.size(), 3):
			_tri(st, _at(profile[tris[i]], x), _at(profile[tris[i + 1]], x), _at(profile[tris[i + 2]], x))
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		_tri(st, _at(a, lo), _at(b, lo), _at(b, hi))
		_tri(st, _at(a, lo), _at(b, hi), _at(a, hi))
	_add_mesh_to(st, material, shell if parent == null else parent)


## A flat shape (such as a wing) from an outline of (x, z) points, `thick` deep, centred on height y.
func _plate(outline: PackedVector2Array, y: float, thick: float, material: ShaderMaterial) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	var lo := y - thick / 2.0
	var hi := y + thick / 2.0
	for level in [lo, hi]:
		for i in range(0, tris.size(), 3):
			_tri(st, _flat(outline[tris[i]], level), _flat(outline[tris[i + 1]], level), _flat(outline[tris[i + 2]], level))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_tri(st, _flat(a, lo), _flat(b, lo), _flat(b, hi))
		_tri(st, _flat(a, lo), _flat(b, hi), _flat(a, hi))
	_add_mesh(st, material)


func _flat(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _add_mesh(st: SurfaceTool, material: ShaderMaterial) -> void:
	_add_mesh_to(st, material, shell)


func _add_mesh_to(st: SurfaceTool, material: ShaderMaterial, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	parent.add_child(mi)


func _at(p: Vector2, x: float) -> Vector3:
	return Vector3(x, p.y, p.x)


## Adds a triangle facing both ways, each side with its own outward normal, so
## the winding order of the profile does not matter under back-face culling.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for pts in [[a, b, c], [a, c, b]]:
		var n: Vector3 = (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
		for p in pts:
			st.set_normal(n)
			st.set_uv(Vector2(p.z + p.x, p.y) * 0.5)
			st.add_vertex(p)


# --- driving -------------------------------------------------------------------

## Headlights and brake lights. Parked, the lamps are dark and the tail lights dim. With someone at the
## controls the headlamps light up and throw a beam ahead (the shader's gr_hl_* globals, so it lights the road,
## walls and people); braking (the brake held while rolling forward, or the handbrake) brightens the tail lights
## and casts red on the ground behind (gr_bl_pos). Only the driven vehicle writes the globals.
func _lamps() -> void:
	var state := 0
	if driver != null:
		state = 1
		var braking := Input.get_action_strength("drive_brake") > 0.1 and speed > 0.5
		if not flyer and Input.is_action_pressed("jump") and absf(speed) > 0.5:
			braking = true
		if braking:
			state = 2
	if state != _lamp_state:
		if _lamp_mat != null:
			_lamp_mat.set_shader_parameter("glow", LAMP_GLOW[state])
			_tail_mat.set_shader_parameter("glow", TAIL_GLOW[state])
		if state == 0 and _lamp_state > 0:
			RenderingServer.global_shader_parameter_set("gr_hl_pos", Vector4.ZERO)
			RenderingServer.global_shader_parameter_set("gr_bl_pos", Vector4.ZERO)
		_lamp_state = state
	if state == 0:
		return
	var frame := shell.global_transform
	var beam := frame * _beam_at
	var aim := (frame.basis.z.normalized() - frame.basis.y.normalized() * BEAM_DIP).normalized()
	RenderingServer.global_shader_parameter_set("gr_hl_pos", Vector4(beam.x, beam.y, beam.z, BEAM_STRENGTH))
	RenderingServer.global_shader_parameter_set("gr_hl_dir", Vector4(aim.x, aim.y, aim.z, BEAM_REACH))
	var back := frame * _brake_at
	RenderingServer.global_shader_parameter_set("gr_bl_pos", Vector4(back.x, back.y, back.z, BRAKE_STRENGTH if state == 2 else 0.0))


func enter(who: Node3D) -> void:
	driver = who
	view_yaw = rotation.y
	cam.global_position = global_transform * cam_offset
	_aim_camera()
	in_cockpit = cockpit_cam != null and (flyer or OS.get_environment("LOWLIGHT_VIEW") == "cabin")   # road cars start in the chase view
	_use_camera()
	Game.message.emit("%s  //  %s" % [title, str(spec["kind"]).to_upper()])
	_pop_lamps(true)


func leave() -> void:
	driver = null
	if hovering:
		_end_hover()
	_lamps()
	_pop_lamps(false)
	look = Vector2.ZERO
	if cockpit_cam != null:
		cockpit_cam.rotation = seat_rest
	in_cockpit = false


## Switches between the chase view and the cockpit view, where there is one.
func toggle_camera() -> void:
	if cockpit_cam == null:
		return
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


## Aircraft can only be left once they are down and nearly stopped.
func can_exit() -> bool:
	if hovering:
		return is_on_floor() and absf(speed) < 3.0
	return not flyer or (is_on_floor() and absf(speed) < 3.0)


func altitude() -> int:
	return int(maxf(global_position.y, 0.0))


## Compass heading in degrees: 0 is north (-Z), 90 is east (+X).
func heading() -> int:
	var f := global_transform.basis.z
	return int(fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0))


func bank() -> float:
	return jet.bank() if jet != null and jet.active() else shell.rotation.z


func pitch() -> float:
	return jet.pitch() if jet != null and jet.active() else shell.rotation.x


## A clear spot beside the vehicle for the driver to step out to.
func exit_point() -> Vector3:
	var from := global_position + Vector3(0.0, 0.9, 0.0)
	var space := get_world_3d().direct_space_state
	for side in [1.0, -1.0]:
		var to := global_transform * Vector3((half_width + 0.8) * side, 0.9, 0.0)
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = [get_rid()]
		if space.intersect_ray(query).is_empty():
			return Vector3(to.x, global_position.y + 0.1, to.z)
	return global_transform * Vector3(0.0, 0.1, -(_length / 2.0 + 1.0))  # boxed in on both sides: out the back


func kmh() -> int:
	return int((absf(speed) if flyer or hovering else vel.length()) * 3.6)


const REST_TICKS := 30
var _rest := 0
var _rest_at := Vector3(0.0, -1.0e6, 0.0)
## Smooth motion (17 Dec 2026): a vehicle is drawn between its last two physics ticks (physics interpolation), with
## its chase camera (moved in the tick too). Put somewhere else between ticks (a summon, a warp, a garage) by more
## than TELEPORT, it is drawn there at once rather than sliding across; the places that move one also say so
## (reset_physics_interpolation), this catches any that do not.
const TELEPORT := 1.0
var _tick_at := Vector3.INF


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # main.gd turns it off for the rest of the world


func _physics_process(delta: float) -> void:
	if _tick_at != Vector3.INF and global_position.distance_squared_to(_tick_at) > TELEPORT * TELEPORT:
		reset_physics_interpolation()
	_drive_tick(delta)
	_tick_at = global_position


func _drive_tick(delta: float) -> void:
	if Game.paused:
		return
	_lamps()
	# Performance (4 Dec 2026): a ground vehicle nobody drives that has sat still on the floor for REST_TICKS rests:
	# its physics tick is skipped until it is driven, given speed (vel) or moved (a summon or warp).
	if hover_able and driver != null and Input.is_action_just_pressed("fly_mode"):
		_toggle_hover()
	if hovering:
		_fly(delta)
		if landing and is_on_floor():
			_end_hover()
		_fold_wheels(delta)
		return
	if hover_f > 0.0:
		_fold_wheels(delta)
	if not flyer and driver == null and ai.is_empty() and not _air and vel.length_squared() < 0.0025 and is_on_floor() and hover_f <= 0.0:
		if global_position.distance_squared_to(_rest_at) > 1.0e-6:
			_rest = 0
			_rest_at = global_position
		_rest += 1
		if _rest > REST_TICKS:
			return
	else:
		_rest = 0
	if flyer:
		_fly(delta)
		return
	var throttle := 0.0
	var steer := 0.0
	var handbrake := false
	if driver != null:
		throttle = Input.get_axis("drive_brake", "drive_gas")
		steer = Input.get_axis("move_right", "move_left")
		handbrake = Input.is_action_pressed("jump")
	elif not ai.is_empty():
		throttle = float(ai.get("throttle", 0.0))
		steer = float(ai.get("steer", 0.0))
		handbrake = bool(ai.get("handbrake", false))

	# The car keeps its momentum (`vel`) separately from where the nose points.
	# Tyres pull the sideways part of that momentum back toward zero: quickly
	# when they grip, slowly once they have broken loose. That gap is the drift.
	var planar := Vector3(vel.x, 0.0, vel.z)
	var pace := planar.length()
	var forward := global_transform.basis.z
	var along := planar.dot(forward)

	# Steering needs some speed to bite, eases off at high speed, reverses when
	# backing up, and swings the tail faster while sliding.
	var yaw := steer * turn * clampf(pace / 6.0, 0.0, 1.0) * lerpf(1.0, 0.72, clampf(pace / max_speed, 0.0, 1.0))
	if along < -0.5:
		yaw = -yaw
	if sliding:
		yaw *= 1.5 if handbrake else 1.25  # the handbrake whips the tail round
	# Flying (`_air`) the car keeps its momentum: no drive, no brakes, no grip, a little yaw.
	# Off the floor for a tick or two without a jump (a seam in the road) it drives on.
	var grounded := is_on_floor() and not _air
	if _air:
		yaw *= AIR_YAW
	# Gripping, the nose goes where the wheel says at once. Sliding, the swing of the tail has momentum:
	# more lock in the same direction still whips it round at once (the entry is unchanged), but slowing
	# or reversing the swing takes time, so a correction has to be started early and let go early.
	if _air or not can_drift or not (sliding or _snap > 0.0):
		spin = yaw
	elif yaw * spin >= 0.0 and absf(yaw) >= absf(spin):
		spin = yaw
	else:
		spin = move_toward(spin, yaw, turn * SPIN_SHED * delta)
	if not sliding:
		_snap = maxf(0.0, _snap - delta)
	rotate_y(spin * delta)
	forward = global_transform.basis.z
	var left := global_transform.basis.x
	along = planar.dot(forward)
	var side := planar.dot(left)

	if not _air:
		_ground_clock -= delta
		if _ground_clock <= 0.0:
			_ground_clock = GROUND_CHECK
			off_road = _on_open_ground()
		var n := get_floor_normal() if grounded else Vector3.UP
		var pull := _grade_pull(n)
		var down := pull.dot(forward)                         # m/s^2 along the nose, + downhill
		var up := -n.dot(forward) / maxf(n.y, 0.5)            # grade ahead, + uphill
		var tilt := Vector2(n.x, n.z).length() / maxf(n.y, 0.01)
		# The level collision box rests on one end on a slope, so where the slope eases its
		# origin drops further than on the flat: let the snap reach that far.
		floor_snap_length = SNAP + maxf(_box_front, _box_back) * minf(tilt, 1.0)
		if down * along <= 0.0:
			boost = move_toward(boost, 0.0, SPEED_BLEED * delta)   # kept only while the slope still pulls it on
		var start := along
		if throttle > 0.0:
			along += (_drive(along) if along >= 0.0 else BRAKE) * _traction(up) * delta   # spinning tyres neither drive nor brake
		elif throttle < 0.0:
			along -= (BRAKE if along > 0.0 else accel * 0.6 * _traction(-up)) * delta
		else:
			along = move_toward(along, 0.0, COAST * _coast_share(down * signf(along)) * delta)
		if handbrake:
			along = move_toward(along, 0.0, (HANDBRAKE if can_drift else BRAKE * 1.5) * delta)
		if off_road:
			along = move_toward(along, 0.0, ROUGH_DRAG * (1.0 - rough) * delta)
		along = clampf(along, -REVERSE_SPEED, _speed_cap(start, maxf(-down, 0.0), delta))
		var holding := _holds(throttle, handbrake, along, tilt)
		if not holding:
			along = _roll(along, down, throttle, delta)

		# The handbrake breaks the tyres loose; so does being thrown sideways hard
		# enough. They hook up again once the slide has nearly stopped.
		if can_drift and grounded:
			if (handbrake and pace > 5.0) or absf(side) > SLIP_START:
				sliding = true
			elif absf(side) < SLIP_END and not handbrake:
				# Snapback: the tyres bite while the nose is still swinging toward the line of travel
				# (opposite lock held too long), and it whips on past it.
				if sliding and pace > 6.0 and spin * _slide_side > 0.0:
					spin *= SNAP_KICK
					_snap = SNAP_TIME
				sliding = false
			if sliding and absf(side) > SLIP_END:
				_slide_side = signf(side)
		else:
			sliding = false
		# Sliding grip scales with speed, so a drift holds a similar angle (and still
		# makes the corner) whether it is taken slowly or fast.
		var hold := slide_grip * clampf(pace / 10.0, 0.7, 1.8) if sliding else grip * (SNAP_GRIP if _snap > 0.0 else 1.0)
		if sliding and handbrake:
			hold *= 0.6
		var drift_down := 0.0 if holding else _side_slip(n, left, pace)
		side = move_toward(side, drift_down, hold * delta)
	else:
		sliding = false

	planar = forward * along + left * side
	velocity.x = planar.x
	velocity.z = planar.z
	if grounded:
		velocity.y = _climb_rate(planar)
	else:
		velocity.y -= GRAVITY * delta
	var start_y := global_position.y
	var start_vy := velocity.y
	move_and_slide()
	vel = Vector3(velocity.x, 0.0, velocity.z)
	var lost := planar.length() - vel.length()
	_bump_clock = maxf(0.0, _bump_clock - delta)
	if lost > BUMP_SIGNAL and _bump_clock <= 0.0:
		_bump_clock = BUMP_GAP
		bumped.emit(lost)
	if lost > 0.05:
		vel *= 0.9  # scraping or hitting a wall costs speed
	if grounded:
		_keep_or_launch(start_y, start_vy, delta)
	elif not is_on_floor():
		_take_off()
	elif _air:
		_land(start_vy, planar)
	speed = vel.dot(forward)
	pace = vel.length()

	# Drift angle, score, tyre marks and smoke.
	slip = rad_to_deg(atan2(absf(vel.dot(left)), maxf(absf(speed), 0.1))) if pace > 2.0 else 0.0
	var drifting := sliding and pace > 6.0 and slip > 10.0
	if drifting and driver != null:
		drift_points += slip * pace * delta * 2.0
	elif drift_points > 0.0:
		if drift_points >= 150.0:
			Game.best_drift = maxi(Game.best_drift, int(drift_points))
			Game.note_style(drift_points)
			Game.message.emit("DRIFT  +%d" % int(drift_points))
		drift_points = 0.0
	fx_clock += delta
	if sliding and pace > 4.0 and is_on_floor() and fx_clock >= 0.045 and world.skid != null:
		fx_clock = 0.0
		var travel := atan2(vel.x, vel.z)
		for tyre in rear_tyres:
			var at: Vector3 = global_transform * tyre
			world.skid.mark(at, travel)
			if randf() < 0.5:
				world.skid.puff(at, vel)

	for spin in spinners:
		spin.rotate_x(speed * delta / float(spin.get_meta("radius")))
	for pivot in front_pivots:
		pivot.rotation.y = lerpf(pivot.rotation.y, steer * 0.45, minf(1.0, 10.0 * delta))
	if steering_wheel != null and not front_pivots.is_empty():
		# The cabin's wheel: about 140 degrees of lock each way, following the front wheels.
		steering_wheel.transform.basis = steering_base * Basis(Vector3(0, 0, 1), front_pivots[0].rotation.y / 0.45 * 2.4)
	var camber := _settle(forward, left, delta)
	if lean > 0.0:
		# Roll into the turn; negative z rotation tips the top toward +X (the left).
		var target := -steer * lean * clampf(absf(speed) / 12.0, 0.0, 1.0) * signf(speed)
		shell.rotation.z = lerpf(shell.rotation.z, target + camber, minf(1.0, 6.0 * delta))
	else:
		# Cars lean away from the way they are sliding.
		shell.rotation.z = lerpf(shell.rotation.z, clampf(vel.dot(left) * 0.012, -0.09, 0.09) + camber, minf(1.0, 6.0 * delta))

	if driver != null:
		_look(delta)
		_follow_camera(delta)


## Vertical speed that keeps a ground velocity on the floor's slope, so a ramp
## is climbed at the same ground speed as the flat (zero on level ground).
func _climb_rate(planar: Vector3) -> float:
	var n := get_floor_normal()
	return -(n.x * planar.x + n.z * planar.z) / maxf(n.y, 0.5)


# --- hills and jumps -----------------------------------------------------------

## Gravity's pull along the floor with normal n, as a level acceleration (m/s^2) pointing
## downhill; zero on the flat.
func _grade_pull(n: Vector3) -> Vector3:
	return Vector3(n.x, 0.0, n.z) * (GRADE_PULL * GRAVITY)


## Share of the engine's drive the tyres can put down on a grade (+ uphill): all of it up
## to `hill`, fading to none over SPIN_BAND beyond (they spin).
func _traction(grade: float) -> float:
	return clampf((hill + SPIN_BAND - grade) / SPIN_BAND, 0.0, 1.0)


## Share of the usual coasting drag left when the slope pulls the car on at `downhill`
## m/s^2: rolling down a hill, it gathers speed instead of slowing.
func _coast_share(downhill: float) -> float:
	return clampf(1.0 - downhill / DOWNHILL_FREE, 0.0, 1.0)


## Forward drive in m/s^2 at this speed: the recipe's `accel` off the line, fading by POWER_FADE (on the
## square of the share of top speed) as the car nears max_speed.
func _drive(along: float) -> float:
	var share := clampf(along / maxf(max_speed, 1.0), 0.0, 1.0)
	return accel * (1.0 - POWER_FADE * share * share)


## The highest forward speed allowed this tick: max_speed, less uphill (by the share of the
## engine the slope `uphill` m/s^2 takes) and off the road, plus what a downhill run earned.
## Above a lower limit the car slows to it at SPEED_BLEED rather than at once.
func _speed_cap(start: float, uphill: float, delta: float) -> float:
	var top := max_speed * (1.0 - UPHILL_TOP * clampf(uphill / accel, 0.0, 1.0))
	if off_road:
		top *= lerpf(ROUGH_TOP, 1.0, rough)
	top += boost
	if top >= max_speed:
		return top
	return maxf(top, minf(start, max_speed) - SPEED_BLEED * delta)


## True when the brakes keep a slow car standing on its slope: a parked car, a driver
## off the throttle on a grade the tyres hold, or the handbrake; never past HOLD_GRADE.
func _holds(throttle: float, handbrake: bool, along: float, tilt: float) -> bool:
	if tilt >= HOLD_GRADE:
		return false
	if handbrake:
		return true
	return is_zero_approx(throttle) and absf(along) < HOLD_SPEED and (driver == null or tilt <= hill)


## Adds the slope's pull (`down` m/s^2 along the nose) to the forward speed. Speed gained
## past max_speed downhill is kept as `boost` up to OVERSPEED; a car that cannot climb rolls
## back no faster than ROLL_BACK while the throttle is held.
func _roll(along: float, down: float, throttle: float, delta: float) -> float:
	var rolled := along + down * delta
	if throttle > 0.0:
		rolled = maxf(rolled, minf(along, -ROLL_BACK))
	if rolled > max_speed:
		rolled = minf(rolled, max_speed * (1.0 + OVERSPEED))
		boost = maxf(boost, rolled - max_speed)
	return rolled


## Sideways speed the tyres settle to across a slope (+ toward `left`): none where they hold
## the grade, otherwise a slide downhill that speed cancels (riding a bank).
func _side_slip(n: Vector3, left: Vector3, pace: float) -> float:
	var across := n.dot(left) / maxf(n.y, 0.01)          # + when the ground falls away to the left
	var beyond := maxf(absf(across) - hill, 0.0)
	return signf(across) * beyond * BANK_SLIDE * clampf(1.0 - pace / WALL_RIDE, 0.0, 1.0)


## After a move that started on the ground: stay planted over a small crest, or take off
## where the ground falls away from the car's own vertical speed faster than LAUNCH_SPEED
## (ROAD_LAUNCH on a road): a sharp crest at speed. Beyond the snap's reach (a drop) it flies anyway.
func _keep_or_launch(start_y: float, start_vy: float, delta: float) -> void:
	if not is_on_floor():
		apply_floor_snap()
		if not is_on_floor():
			return          # a drop, or a seam in the road: the next tick tells
	_settle_clock -= delta
	var free_y := start_y + start_vy * delta              # where the car would be without the snap
	var launch := LAUNCH_SPEED if off_road else ROAD_LAUNCH
	if _settle_clock <= 0.0 and start_vy - _climb_rate(vel) > launch and global_position.y < free_y:
		global_position.y = free_y
		_take_off()


func _take_off() -> void:
	_air = true
	floor_snap_length = 0.0   # nothing pulls it back to the ground but gravity


## Touchdown with vertical speed `vy`: the springs take the part of the velocity into the
## ground (the body dips), the speed carries on, and the tyres grip again (and stay down for
## SETTLE). A heavy landing costs speed and dips further.
func _land(vy: float, planar: Vector3) -> void:
	_air = false
	floor_snap_length = SNAP
	_settle_clock = SETTLE
	var impact := maxf(-Vector3(planar.x, vy, planar.z).dot(get_floor_normal()), 0.0)
	var hard := impact > HARD_LANDING
	landed.emit(impact)
	vel = planar * (HARD_KEEP if hard else 1.0)
	shell.position.y -= minf(SQUASH * impact, SQUASH_MAX) * (2.0 if hard else 1.0)


## True on the Heights' open ground: on the terrain, off any road deck, and not on ground
## a road, channel or graded track or pad covers.
func _on_open_ground() -> bool:
	var h = world.heights
	var p := global_position
	if h == null or not h.covers(p):
		return false
	var ground = h.terrain
	if absf(float(ground.height_at(p)) - p.y) > 0.6 or world.roads.on_deck(p):
		return false
	var cell: float = ground.cell
	var i := clampi(floori((p.x - float(ground.origin.x)) / cell), 0, int(ground.nx) - 1)
	var j := clampi(floori((p.z - float(ground.origin.z)) / cell), 0, int(ground.nz) - 1)
	var row: int = int(ground.nx) + 1
	var hidden: PackedByteArray = ground.hidden
	var paint: PackedByteArray = ground.paint
	for v in [j * row + i, j * row + i + 1, (j + 1) * row + i, (j + 1) * row + i + 1]:
		if hidden[v] == 1 or paint[v] == 1:
			return false
	return true


## Pitches the body to the slope it is on and returns the roll the surface asks
## for (a banked deck). In the air the nose drops gently from the pitch it left the road with.
func _settle(forward: Vector3, left: Vector3, delta: float) -> float:
	if _air:
		shell.rotation.x = move_toward(shell.rotation.x, AIR_PITCH, AIR_NOSE * delta)
		return 0.0
	if not is_on_floor():
		return 0.0
	var n := get_floor_normal()
	var ease := minf(1.0, 10.0 * delta)
	# Negative x rotation lifts the nose; climbing, the normal tips back against it.
	shell.rotation.x = lerpf(shell.rotation.x, asin(clampf(n.dot(forward), -1.0, 1.0)), ease)
	shell.position.y = lerpf(shell.position.y, -_sag(n, forward), ease)
	return -asin(clampf(n.dot(left), -1.0, 1.0))


## How far the road under the origin is below it on a slope. The collision box
## stays level, so it rests on its uphill end; the tilted body is lowered by this
## much to sit on the road.
func _sag(n: Vector3, forward: Vector3) -> float:
	var grade := n.dot(forward) / maxf(n.y, 0.5)    # negative while climbing
	return (_box_front if grade < 0.0 else _box_back) * absf(grade)


## Hover vehicles. On the ground they roll on their pods and steer like a
## car. Space lifts off: the pods fold flat and the craft hovers wherever it
## is left, so it can be set down anywhere flat, rooftops included.
## W/S thrust, A/D turn, Space climb, Shift descend.
func _fly(delta: float) -> void:
	if jet != null and jet.step(delta):   # JET mode and the disabled fall are flown by flight.gd (aircraft only)
		hover_slide = false
		return
	var throttle := 0.0
	var steer := 0.0
	var lift := 0.0
	if driver != null:
		throttle = Input.get_axis("drive_brake", "drive_gas")
		steer = Input.get_axis("move_right", "move_left")
		lift = Input.get_axis("hover_down", "hover_up")
	if landing:
		lift = -1.0
	var grounded := is_on_floor()

	if throttle > 0.0:
		speed += (accel if speed >= 0.0 else BRAKE) * delta
	elif throttle < 0.0:
		speed -= (BRAKE * 0.6 if speed > 0.0 else accel * 0.5) * delta
	else:
		speed = move_toward(speed, 0.0, (COAST if grounded else COAST * 0.7) * delta)
	speed = clampf(speed, -REVERSE_SPEED, ground_speed if grounded else air_speed)
	if grounded:
		# Rolling: steering needs speed to bite, and reverses when backing up.
		rotate_y(steer * turn * clampf(absf(speed) / 6.0, 0.0, 1.0) * signf(speed) * delta)
	else:
		rotate_y(steer * turn * delta)
	var drift := _hover_drift(steer, delta)

	# With no pilot it settles to the ground instead of hanging in the air.
	var want := lift * climb if driver != null else -4.0
	if global_position.y >= CEILING and want > 0.0:
		want = 0.0
	if driver != null and not grounded and is_zero_approx(lift):
		# Left hovering just above a surface: set it down the rest of the way.
		var below := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 0.7, 0))
		below.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(below).is_empty():
			want = -2.0
	vy = move_toward(vy, want, 22.0 * delta)
	var rolling := grounded and want <= 0.0
	var forward := global_transform.basis.z
	var along := drift if hover_slide else forward   # the way it moves: the nose, or the drift's line
	if rolling:
		vy = _climb_rate(along * speed) - 0.5  # follow the slope and keep contact with the ground
		var n := get_floor_normal()
		if not _holds(throttle, false, speed, Vector2(n.x, n.z).length() / maxf(n.y, 0.01)):
			speed += _grade_pull(n).dot(forward) * delta   # it rolls with the slope like a car (but can always lift off)

	velocity = Vector3(along.x * speed, vy, along.z * speed)
	move_and_slide()
	if rolling and not is_on_floor():
		apply_floor_snap()
	var actual := Vector3(velocity.x, 0.0, velocity.z).dot(along)
	if absf(actual) < absf(speed):
		speed = lerpf(speed, actual, 0.5)  # clipping a tower costs speed
	if is_on_ceiling() and vy > 0.0:
		vy = 0.0

	# Bank into turns, nose up when climbing, and a slight bob while hovering.
	clock += delta
	var airborne := not is_on_floor()
	var roll := -steer * 0.5 * clampf(absf(speed) / 14.0, 0.25, 1.0) if airborne else 0.0
	if hover_slide:
		roll += clampf(-wrapf(rotation.y - travel, -PI, PI) * 0.45, -0.35, 0.35) * (1.0 if airborne else 0.3)   # leans into the slide
	var tilt := clampf(-vy * 0.02 + speed * 0.003, -0.25, 0.25) if airborne else asin(clampf(get_floor_normal().dot(forward), -1.0, 1.0))
	var ease := minf(1.0, 5.0 * delta)
	shell.rotation.z = lerpf(shell.rotation.z, roll, ease)
	shell.rotation.x = lerpf(shell.rotation.x, tilt, ease)
	var floated := HOVER_LIFT * hover_f if hover_able else 0.0     # a road car's body floats over its folded wheels
	shell.position.y = lerpf(shell.position.y, (sin(clock * 2.0) * 0.05 if airborne else -_sag(get_floor_normal(), forward)) + floated, ease)

	# Pods: wheels on the ground, flat thrusters in the air, tilted for thrust.
	fold = move_toward(fold, 0.0 if (airborne or lift > 0.0) else 1.0, 3.5 * delta)
	_pose_pods(clampf(speed / air_speed, -0.3, 1.0) * 0.75 if airborne else 0.0)
	var fixed: bool = spec.get("pods_fixed", false)
	for pivot in pods:
		var spin: Node3D = pivot.get_child(0)
		if fixed and fold > 0.5:
			if driver != null:
				spin.rotate_y(5.0 * delta)                                                                  # idling on the skids
		elif fold > 0.5:
			spin.rotate_y(-float(pivot.get_meta("side")) * speed * delta / float(spin.get_meta("radius")))  # rolling
		else:
			spin.rotate_y(16.0 * delta)                                                                     # turbine

	_hover_marks(delta)
	if driver != null:
		_look(delta)
		if not in_cockpit:
			_follow_camera(delta)


## HOVER mode drift (the "hover_drift" control held): the nose swings round harder while the car
## keeps moving along its old line (`travel`), which follows the nose only slowly, and sideways
## sliding costs speed. Let go and the line catches up with the nose. Returns the line as a
## direction. Not drifting, `travel` is the heading and nothing here changes the flight.
func _hover_drift(steer: float, delta: float) -> Vector3:
	var held := driver != null and Input.is_action_pressed("hover_drift") and speed > HOVER_DRIFT_MIN
	if held and not hover_slide:
		hover_slide = true
		travel = rotation.y
	if not hover_slide:
		travel = rotation.y
		slip = 0.0
		_hover_score(false, delta)
		return global_transform.basis.z
	if held:
		rotate_y(steer * turn * HOVER_DRIFT_YAW * delta)
	travel = lerp_angle(travel, rotation.y, 1.0 - exp(-(HOVER_DRIFT_GRIP if held else HOVER_GRIP_BACK) * delta))
	var off := wrapf(rotation.y - travel, -PI, PI)
	if absf(off) > HOVER_DRIFT_MAX:   # past the limit the line is dragged round with the nose
		off = signf(off) * HOVER_DRIFT_MAX
		travel = rotation.y - off
	speed = move_toward(speed, 0.0, HOVER_DRIFT_DRAG * absf(sin(off)) * delta)
	slip = rad_to_deg(absf(off))
	_hover_score(slip > 10.0 and absf(speed) > 6.0, delta)
	if not held and absf(off) < 0.01:
		hover_slide = false
		travel = rotation.y
		return global_transform.basis.z
	return Vector3(sin(travel), 0.0, cos(travel))


## Drift score for the hover car, as the ground cars count it.
func _hover_score(drifting: bool, delta: float) -> void:
	if drifting and driver != null:
		drift_points += slip * absf(speed) * delta * 2.0
	elif drift_points > 0.0:
		if drift_points >= 150.0:
			# Hover drifts score far higher than tyres can; they keep their own best.
			Game.best_hover_drift = maxi(Game.best_hover_drift, int(drift_points))
			Game.note_style(drift_points * 0.5)
			Game.message.emit("HOVER DRIFT  +%d" % int(drift_points))
		drift_points = 0.0


## Drifting on its wheels: marks and smoke from the rear pods, like tyres.
func _hover_marks(delta: float) -> void:
	fx_clock += delta
	if not hover_slide or slip < 6.0 or absf(speed) < 4.0 or not is_on_floor() or fold < 0.5 or spec.get("pods_fixed", false):
		return
	if fx_clock < 0.045 or world == null or world.skid == null:
		return
	fx_clock = 0.0
	var moving := Vector3(velocity.x, 0.0, velocity.z)
	for pivot in pods:
		if pivot.position.z < 0.0:   # the back pair
			var at: Vector3 = pivot.global_position
			at.y = global_position.y
			world.skid.mark(at, travel)
			if randf() < 0.5:
				world.skid.puff(at, moving)


## Sets every pod's angle. `thrust` tips the flat pods forward (radians).
func _pose_pods(thrust: float) -> void:
	var fixed: bool = spec.get("pods_fixed", false)
	for pivot in pods:
		var side: float = pivot.get_meta("side")
		# Folding is a quarter turn about the car's length, outer face outward. Fixed fans never stand up.
		pivot.rotation = Vector3(thrust * (1.0 - fold), 0.0, 0.0 if fixed else -side * PI / 2.0 * fold)


func _follow_camera(delta: float) -> void:
	# Sit behind a direction halfway between the nose and the direction of
	# travel, so a slide shows as the car angled across the screen.
	var facing := rotation.y
	if not flyer and speed > 2.0 and vel.length() > 4.0:
		facing = lerp_angle(facing, atan2(vel.x, vel.z), 0.5)
	elif flyer and hover_slide:
		facing = lerp_angle(facing, travel, 0.5)
	view_yaw = lerp_angle(view_yaw, facing, minf(1.0, 10.0 * delta))
	var frame := Transform3D(Basis(Vector3.UP, view_yaw + look.x) * Basis(Vector3.RIGHT, -look.y), global_position)
	var focus := global_position + Vector3(0.0, 1.0, 0.0)
	var want := frame * cam_offset
	# Pull the camera in if a building is between it and the vehicle.
	var query := PhysicsRayQueryParameters3D.create(focus, want)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		want = focus.lerp(hit.position, 0.85)
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-8.0 * delta))
	var target := focus + frame.basis.z * 2.0
	if not cam.global_position.is_equal_approx(target):
		cam.look_at(target, Vector3.UP)
	# Speed shows as a wider view (17 Dec 2026, the polish pass): the street streams past the edges at the top end.
	var rush := clampf(Vector2(velocity.x, velocity.z).length() / maxf(max_speed, 1.0), 0.0, 1.15)
	cam.fov = lerpf(cam.fov, CHASE_FOV + CHASE_FOV_RUSH * rush * rush, 1.0 - exp(-3.0 * delta))


const LAMP_GLOW := [0.25, 1.6, 1.6]     # the headlamp parts' glow: parked, driving, braking (was 0.85 always)
const TAIL_GLOW := [0.45, 0.85, 2.6]    # the tail lights' glow
const BEAM_STRENGTH := 7.0
const BEAM_REACH := 34.0              # m
const BEAM_DIP := 0.07                # the beam aims a little down, onto the road
const BRAKE_STRENGTH := 3.0
const LOOK_YAW := 2.6     # rad the right stick swings the view round at full tilt (as JET, flight.gd)
const LOOK_PITCH := 0.6
const LOOK_EASE := 6.0    # 1/s: how fast the view swings out and springs back when the stick is let go
const SEAT_YAW := 1.85    # rad: from the seat the view stops at the side window, short of the seat backs


## Right-stick look while driving (chase and seat view) and in HOVER: the view swings round while the stick
## is held and springs back behind the car when it is let go. JET flies its own look (flight.gd).
func _look(delta: float) -> void:
	var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_down", "look_up"))
	var reach := SEAT_YAW if in_cockpit else LOOK_YAW
	look = look.lerp(Vector2(-stick.x * reach, stick.y * LOOK_PITCH), 1.0 - exp(-LOOK_EASE * delta))
	if in_cockpit and cockpit_cam != null:
		cockpit_cam.rotation = seat_rest + Vector3(look.y, look.x, 0.0)


func _aim_camera() -> void:
	var target := global_position + Vector3(0.0, 1.0, 0.0) + global_transform.basis.z * 2.0
	if not cam.global_position.is_equal_approx(target):
		cam.look_at(target, Vector3.UP)
