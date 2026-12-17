extends Node3D
## Boats on the sea (30 Nov 2026, experimental branch; the user: "a few futuristic boats" once the sea was good).
## `world.boats`, made after the world is built (world.gd), so it draws nothing from the city's random numbers: every
## choice here is fixed or comes from this script's own seed.
##
## Five invented designs (`KINDS`), built with boat_kit.gd (1 Dec 2026 rebuild, the road cars' standard): a smooth
## Catmull-Rom lofted hull from `HULL_FORM` (deadrise V, spray rail, chine ledge, flared topsides, raked stem, transom,
## cambered deck, bulwarks on the work boats), superstructures from their plans (leaning walls in bands of paint and
## framed, recessed glass, visors, inside faces where a helm view looks out), fittings (rails, cleats, bitts, fenders,
## life rings, masts, nav lights, foils with real sections), and boat_tex.gd's 512 px textures (`LOOK`):
##   SKIMMER   a hydrofoil water taxi: rides up on its foils at speed, glass cabin with benches, amber roof bar.
##   BARGEHAND an autonomous container barge: no crew, a remote-ops pod aft, a lattice sensor mast with a slow red light.
##   NETWINCH  a night trawler: high bow, lit wheelhouse on a deckhouse, outriggers, stern gantry with work lamps, net drum.
##   WARDEN    a harbour patrol hydrofoil: knife hull, fender collar, low cabin, radar dome, searchlight, light bar.
##   ZEPHRAN   GT, an 80s offshore wedge in the VESPER's colours (marina only).
## Each boat runs a closed loop (`ROUTES`: an ellipse over open water). A route is checked at start (`_clear_route`):
## every sample must be open water with room either side, clear of highway columns and of decks too low to pass under;
## a route that fails is left out (and printed with LOWLIGHT_BOAT_STATS=1), so a later change to the city can only
## remove a boat, never strand one on land.
## On the water: the sea's own height (`island.sea.height_at` when the sea has it, else SEA_Y plus a gentle swell),
## pitch and roll from four points under the hull, a wake of spray puffs (vfx steam) and ripples (`sea.ripple`) near
## the camera. Each boat carries its own lamps: its materials are lit by them plus the nearest city lights (`_relight`).
## A boat is an AnimatableBody3D with one box, so cars and the hover car hit it and can land on the barge.
## Test hooks: LOWLIGHT_BOAT_T=<0..1> starts every boat that far round its loop, LOWLIGHT_BOAT_HOLD=1 keeps them there,
## LOWLIGHT_BOAT_STATS=1 prints routes, positions and triangles.

const Tex := preload("res://scripts/textures.gd")
const Kit := preload("res://scripts/boat_kit.gd")
const BoatTex := preload("res://scripts/boat_tex.gd")

## [kind, centre x, centre z, radius along x, radius along z, start (0..1), direction (1 or -1)]
const ROUTES := [
	["skimmer", 150.0, 470.0, 300.0, 70.0, 0.0, 1.0],
	["bargehand", 420.0, 640.0, 520.0, 55.0, 0.35, -1.0],
	["netwinch", 1165.0, 40.0, 55.0, 260.0, 0.2, 1.0],
	["warden", 560.0, -650.0, 80.0, 90.0, 0.6, 1.0],
	["netwinch", -790.0, -170.0, 70.0, 280.0, 0.7, -1.0],
	["skimmer", 770.0, 470.0, 190.0, 55.0, 0.5, -1.0],
	["warden", -500.0, 420.0, 260.0, 80.0, 0.1, 1.0],
]

## length, beam, deck height, keel depth (m), cruising speed (m/s), mast height (for passing under decks),
## hull colour, stripe colour, deck colour
const KINDS := {
	"skimmer": {"len": 11.0, "beam": 3.2, "deck": 0.85, "keel": 0.45, "speed": 13.0, "mast": 3.4,
		"hull": Color(0.5, 0.51, 0.5), "stripe": Color(0.75, 0.52, 0.18), "deck_col": Color(0.26, 0.26, 0.27)},
	"bargehand": {"len": 36.0, "beam": 9.5, "deck": 1.5, "keel": 1.0, "speed": 4.5, "mast": 11.0,
		"hull": Color(0.22, 0.2, 0.18), "stripe": Color(0.62, 0.55, 0.2), "deck_col": Color(0.26, 0.25, 0.23)},
	"netwinch": {"len": 17.0, "beam": 5.2, "deck": 1.3, "keel": 1.1, "speed": 5.5, "mast": 8.0,
		"hull": Color(0.3, 0.17, 0.13), "stripe": Color(0.66, 0.64, 0.58), "deck_col": Color(0.24, 0.22, 0.19)},
	"warden": {"len": 14.0, "beam": 3.6, "deck": 0.95, "keel": 0.6, "speed": 10.0, "mast": 4.6,
		"hull": Color(0.3, 0.32, 0.35), "stripe": Color(0.7, 0.7, 0.68), "deck_col": Color(0.2, 0.21, 0.22)},
	# ZEPHRAN GT (1 Dec 2026, marina only, no route): an 80s offshore wedge in the VESPER GT's spirit; invented.
	"zephran": {"len": 10.6, "beam": 2.9, "deck": 0.78, "keel": 0.55, "speed": 30.0, "mast": 2.2,
		"hull": Color(0.44, 0.06, 0.07), "stripe": Color(0.72, 0.72, 0.7), "deck_col": Color(0.08, 0.08, 0.09),
		"paint": Color(0.5, 0.07, 0.08)},
}

## Hull stations (boat_kit.gd `hull`, Catmull-Rom lofted between them): [t along the length (0 transom, 1 stem),
## share of the beam, deck lift (m), keel share, chine share of the half beam, chine height (m), flare (m the topsides
## bow out), rake (m the forefoot sits back from the stem head)].
const HULL_FORM := {
	"skimmer": [[0.0, 0.9, 0.0, 0.75, 0.9, 0.08, 0.02, 0.0], [0.25, 1.0, 0.0, 1.0, 0.9, 0.06, 0.03, 0.0],
		[0.6, 0.97, 0.04, 1.0, 0.86, 0.08, 0.04, 0.0], [0.82, 0.72, 0.15, 0.85, 0.7, 0.2, 0.06, 0.1],
		[0.93, 0.4, 0.27, 0.6, 0.55, 0.35, 0.05, 0.35], [1.0, 0.02, 0.36, 0.3, 0.5, 0.5, 0.0, 0.7]],
	"bargehand": [[0.0, 0.96, 0.0, 0.55, 0.96, -0.5, 0.0, 0.0], [0.05, 1.0, 0.0, 1.0, 0.97, -0.88, 0.0, 0.0],
		[0.9, 1.0, 0.0, 1.0, 0.97, -0.88, 0.0, 0.0], [0.96, 0.9, 0.2, 0.7, 0.9, -0.5, 0.05, 0.5],
		[1.0, 0.74, 0.4, 0.2, 0.85, 0.1, 0.05, 1.6]],
	"netwinch": [[0.0, 0.86, 0.0, 0.8, 0.86, 0.3, 0.0, 0.0], [0.2, 1.0, 0.05, 1.0, 0.85, 0.2, 0.08, 0.0],
		[0.6, 0.98, 0.2, 1.0, 0.8, 0.25, 0.12, 0.0], [0.85, 0.72, 0.5, 0.85, 0.5, 0.5, 0.15, 0.2],
		[0.95, 0.3, 0.75, 0.6, 0.35, 0.8, 0.06, 0.6], [1.0, 0.03, 0.85, 0.5, 0.3, 1.0, 0.0, 1.0]],
	"warden": [[0.0, 0.84, 0.0, 0.7, 0.88, 0.05, 0.02, 0.0], [0.3, 1.0, 0.0, 1.0, 0.88, 0.04, 0.04, 0.0],
		[0.62, 0.92, 0.08, 1.0, 0.8, 0.08, 0.05, 0.0], [0.86, 0.55, 0.22, 0.85, 0.6, 0.25, 0.05, 0.2],
		[0.95, 0.22, 0.34, 0.6, 0.5, 0.4, 0.03, 0.5], [1.0, 0.0, 0.42, 0.4, 0.5, 0.55, 0.0, 0.9]],
	# A long straight run and then one hard taper to a knife point: the wedge, on a deep V.
	"zephran": [[0.0, 0.94, 0.0, 0.8, 0.9, 0.02, 0.0, 0.0], [0.12, 1.0, 0.0, 0.95, 0.9, 0.02, 0.01, 0.0],
		[0.55, 1.0, 0.02, 1.0, 0.88, 0.03, 0.02, 0.0], [0.8, 0.72, 0.1, 0.92, 0.75, 0.1, 0.03, 0.15],
		[0.93, 0.34, 0.16, 0.7, 0.6, 0.22, 0.02, 0.45], [1.0, 0.0, 0.2, 0.45, 0.6, 0.3, 0.0, 0.8]],
}

## The rest of each look: hull options for boat_kit.gd `hull`, superstructure paint (`house`) and second colour
## (`trim`), deck style (boat_tex.gd `deck`), work boats rust, the registration's seed, fittings that weep rust (u).
const LOOK := {
	"skimmer": {"hull": {"rail": 0.035, "ledge": 0.05}, "house": Color(0.36, 0.37, 0.37), "trim": Color(0.52, 0.52, 0.5),
		"deck": "grit", "work": false, "reg": "SK"},
	"bargehand": {"hull": {"bulwark": 0.55, "bulwark_t": 0.1, "rail": 0.0, "ledge": 0.0, "bulwark_key": "paint"},
		"house": Color(0.3, 0.29, 0.26), "trim": Color(0.46, 0.44, 0.38), "deck": "tread", "work": true, "reg": "BH",
		"rust_at": [0.08, 0.2, 0.35, 0.5, 0.65, 0.8, 0.93]},
	"netwinch": {"hull": {"bulwark": 0.75, "bulwark_t": 0.1, "rail": 0.0, "ledge": 0.0, "bulwark_key": "paint"},
		"house": Color(0.5, 0.49, 0.45), "trim": Color(0.36, 0.34, 0.3), "deck": "tread", "work": true, "reg": "NW",
		"rust_at": [0.06, 0.25, 0.42, 0.55, 0.78, 0.9]},
	"warden": {"hull": {"rail": 0.035, "ledge": 0.05}, "house": Color(0.27, 0.29, 0.31), "trim": Color(0.6, 0.6, 0.58),
		"deck": "grit", "work": false, "reg": "WD", "slash": Color(0.7, 0.7, 0.68)},
	"zephran": {"hull": {"rail": 0.03, "ledge": 0.06}, "house": Color(0.5, 0.07, 0.08), "trim": Color(0.1, 0.1, 0.11),
		"deck": "mat", "work": false, "reg": "ZG", "dark_top": true},
}

const WAKE_RANGE := 220.0     # spray and ripples only this close to the camera
const RELIGHT := 0.25         # seconds between re-lighting a boat's materials
const RELIGHT_RANGE := 400.0   # m: further off, a boat is not relit (it keeps its last lighting)
const OWN_LIGHTS := 4         # light slots kept for a boat's own lamps

var w                          # the world
var boats: Array = []          # {"kind", "body", "route", "t", "speed", "mats", "lamps", "lift", "wake", "relight"}
var _tex := {}
var stats := false
var tris := 0
var hold := false              # LOWLIGHT_BOAT_HOLD=1: boats stay where LOWLIGHT_BOAT_T put them (pictures)


func setup(world) -> void:
	w = world
	stats = OS.get_environment("LOWLIGHT_BOAT_STATS") != ""
	hold = OS.get_environment("LOWLIGHT_BOAT_HOLD") != ""
	var start_t := OS.get_environment("LOWLIGHT_BOAT_T")
	for i in ROUTES.size():
		var r: Array = ROUTES[i]
		var kind: String = r[0]
		var why := _clear_route(r)
		if why != "":
			if stats:
				print("BOATS route %d (%s) left out: %s" % [i, kind, why])
			continue
		var b := _make(kind, i)
		b["route"] = r
		b["t"] = float(start_t) if start_t != "" else float(r[5])
		add_child(b["body"])
		boats.append(b)
		_place(b, 0.0)
	if stats:
		print("BOATS %d of %d routes, %d triangles" % [boats.size(), ROUTES.size(), tris])
		for b in boats:
			var at: Array = _route_at(b["route"], b["t"])
			print("BOAT %s at %s heading %s" % [b["kind"], at[0], at[1]])


# --- routes -------------------------------------------------------------------------

## The point and heading `t` (0..1) of the way round a route.
func _route_at(r: Array, t: float) -> Array:
	var a := TAU * t * float(r[6])
	var p := Vector3(float(r[1]) + cos(a) * float(r[3]), 0.0, float(r[2]) + sin(a) * float(r[4]))
	var d := Vector3(-sin(a) * float(r[3]), 0.0, cos(a) * float(r[4])) * float(r[6])
	return [p, d.normalized()]


func _route_length(r: Array) -> float:
	var a := float(r[3])
	var b := float(r[4])
	return PI * (3.0 * (a + b) - sqrt((3.0 * a + b) * (a + 3.0 * b)))   # Ramanujan


## "" if the route is open water all the way round, else why not.
func _clear_route(r: Array) -> String:
	var k: Dictionary = KINDS[r[0]]
	var room := float(k["beam"]) * 0.5 + 16.0
	var piers: Array = w.roads.pylon_spots() if w.roads != null and w.roads.has_method("pylon_spots") else []
	for i in 96:
		var p: Vector3 = _route_at(r, float(i) / 96.0)[0]
		for j in 9:
			var q := p
			if j > 0:
				var a := TAU * float(j) / 8.0
				q += Vector3(cos(a), 0.0, sin(a)) * room
			if not is_nan(w.terrain_at(q + Vector3(0, 0.5, 0))):
				return "land near (%d, %d)" % [int(q.x), int(q.z)]
		for pp in piers:
			if Vector2(p.x, p.z).distance_to(pp[0]) < room + float(pp[1]):
				return "highway column near (%d, %d)" % [int(p.x), int(p.z)]
		var deck: float = w.roads.deck_height(p + Vector3(0, 30, 0)) if w.roads != null else NAN
		if not is_nan(deck) and deck < float(k["mast"]) + 2.0:
			return "deck too low at (%d, %d)" % [int(p.x), int(p.z)]
	return ""


# --- moving --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var eye := _eye()
	for b in boats:
		var r: Array = b["route"]
		if not hold:
			b["t"] = fposmod(float(b["t"]) + float(b["speed"]) * delta / _route_length(r), 1.0)
		_place(b, delta)
		var body: Node3D = b["body"]
		if not b.has("drawn"):
			b["drawn"] = true
			body.reset_physics_interpolation()   # first placed: drawn there, not slid in from the origin
		# Performance (4 Dec 2026): a boat over RELIGHT_RANGE from the eye keeps its last lighting.
		b["relight"] = float(b["relight"]) - delta
		if b["relight"] <= 0.0 and (not b.has("lit") or eye.distance_to(body.global_position) < RELIGHT_RANGE):
			b["relight"] = RELIGHT
			b["lit"] = true
			_relight(b)
		if eye.distance_to(body.global_position) < WAKE_RANGE:
			_wake(b, delta)
			var sea = w.island.get("sea")
			if sea != null and sea.has_method("hull"):
				var k: Dictionary = KINDS[b["kind"]]
				sea.hull(body, body.global_position, body.global_transform.basis.z, float(k["len"]) * 0.5, float(k["beam"]) * 0.5,
					0.0 if hold else float(b["speed"]))
				sea.lamps(body, world_lamps(b))


func _water(xz: Vector2) -> float:
	var sea = w.island.get("sea") if w.island != null else null
	if sea != null and sea.has_method("height_at"):
		return sea.height_at(xz)
	var t := Time.get_ticks_msec() / 1000.0
	return w.island.SEA_Y + 0.12 * sin(xz.x * 0.09 + t * 0.8) + 0.08 * sin(xz.y * 0.13 - t * 1.1)


func _place(b: Dictionary, delta: float) -> void:
	var k: Dictionary = KINDS[b["kind"]]
	var at: Array = _route_at(b["route"], b["t"])
	var p: Vector3 = at[0]
	var fwd: Vector3 = at[1]
	var side := fwd.cross(Vector3.UP).normalized()
	var half := float(k["len"]) * 0.4
	var bw := float(k["beam"]) * 0.45
	var hb := _water(Vector2(p.x + fwd.x * half, p.z + fwd.z * half))
	var hs := _water(Vector2(p.x - fwd.x * half, p.z - fwd.z * half))
	var hl := _water(Vector2(p.x - side.x * bw, p.z - side.z * bw))
	var hr := _water(Vector2(p.x + side.x * bw, p.z + side.z * bw))
	var y := (hb + hs + hl + hr) * 0.25
	# Hydrofoils ride up on their foils with speed: then the swell barely moves them.
	var lift := 0.0
	if b["kind"] in ["skimmer", "warden"]:
		lift = 0.75
		y = lerpf(y, w.island.SEA_Y, 0.6)
	b["lift"] = lerpf(float(b["lift"]), lift, clampf(delta * 0.8, 0.0, 1.0)) if delta > 0.0 else lift
	var pitch := atan2(hb - hs, half * 2.0) * (0.35 if lift > 0.0 else 1.0)
	var roll := atan2(hr - hl, bw * 2.0) * (0.35 if lift > 0.0 else 1.0)
	# A turning boat leans into its turn.
	roll += 0.06 * float(b["route"][6]) * (0.4 if b["kind"] == "bargehand" else 1.0)
	var basis := Basis.looking_at(-fwd, Vector3.UP)     # the hull is built bow to +Z
	basis = basis * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll)
	var body: AnimatableBody3D = b["body"]
	body.global_transform = Transform3D(basis, Vector3(p.x, y + float(b["lift"]), p.z))


func _eye() -> Vector3:
	var cam: Camera3D = (get_tree().get_meta("city_eye") if get_tree().has_meta("city_eye") else get_viewport().get_camera_3d())   # a home's city view (housing/window_view.gd)
	return cam.global_position if cam != null else Vector3.ZERO


func _wake(b: Dictionary, delta: float) -> void:
	b["wake"] = float(b["wake"]) - delta
	if b["wake"] > 0.0:
		return
	var k: Dictionary = KINDS[b["kind"]]
	b["wake"] = 0.14 if float(k["speed"]) > 8.0 else 0.3
	var body: Node3D = b["body"]
	var tr := body.global_transform
	var stern := tr * Vector3(0, 0, -float(k["len"]) * 0.5)
	var bow := tr * Vector3(0, 0, float(k["len"]) * 0.42)
	var sea_y: float = w.island.SEA_Y
	var steam = w.vfx.steam if w.vfx != null and w.vfx.get("steam") != null else null
	if steam != null:
		var side := tr.basis.x.normalized() * float(k["beam"]) * 0.35
		var fast := float(k["speed"]) / 13.0
		for s in [-1.0, 1.0]:
			steam.puff(Vector3(stern.x, sea_y + 0.15, stern.z) + side * float(s), 1.6, Vector2.ZERO,
				Color(0.5, 0.54, 0.56), 0.12 * fast + 0.04, 0.7 + float(k["beam"]) * 0.08, 0.15, 1.4)
		steam.puff(Vector3(bow.x, sea_y + 0.1, bow.z), 0.6, Vector2.ZERO, Color(0.5, 0.54, 0.56), 0.05 * fast, 0.5, 0.15, 1.2)
	var sea = w.island.get("sea")
	if sea != null and sea.has_method("ripple"):
		sea.ripple(Vector3(stern.x, sea_y, stern.z), clampf(float(k["speed"]) / 13.0, 0.3, 1.0))


## A boat's own lamps in world space, [position, colour] each (sea.gd `lamps`: they light the water).
func world_lamps(b: Dictionary) -> Array:
	var body: Node3D = b["body"]
	var out: Array = []
	for l in b["lamps"]:
		out.append([body.global_transform * (l[0] as Vector3), l[1]])
	return out


## Each boat's materials: its own lamps first, then the nearest city lights.
func _relight(b: Dictionary) -> void:
	var body: Node3D = b["body"]
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	for l in b["lamps"]:
		p.append(body.global_transform * (l[0] as Vector3))
		c.append(l[1])
	var at := body.global_position
	var found: Array = []
	var isl = w.island
	for i in isl.lights_pos.size():
		var d: float = Vector2(isl.lights_pos[i].x - at.x, isl.lights_pos[i].z - at.z).length()
		if d < 60.0:
			found.append([d, isl.lights_pos[i], isl.lights_col[i]])
	found.sort_custom(func(a: Array, bb: Array) -> bool: return a[0] < bb[0])
	for f in found:
		if p.size() >= w.MAX_LIGHTS:
			break
		p.append(f[1])
		c.append(f[2])
	var count := p.size()
	while p.size() < w.MAX_LIGHTS:
		p.append(Vector3.ZERO)
		c.append(Vector3.ZERO)
	for m in b["mats"]:
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		m.set_shader_parameter("light_count", count)


# --- building ------------------------------------------------------------------------
# (The boat rebuild, 1 Dec 2026: every boat is now built with boat_kit.gd to the road cars' standard: a smooth lofted
# hull with a deadrise V, spray rail, chine ledge, flared topsides, transom, deck and bulwark; superstructures from
# their plans with leaning walls and framed glass; masts, rails, cleats, fenders, lamps on real geometry; 512 px
# textures from boat_tex.gd. Sizes, collision boxes, lamps lists and routes are as they were.)

func _make(kind: String, index: int) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var look: Dictionary = LOOK[kind]
	var body := AnimatableBody3D.new()
	body.name = "Boat%d_%s" % [index, kind]
	body.sync_to_physics = false
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # moved in the tick, drawn between ticks
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(k["beam"]), float(k["deck"]) + float(k["keel"]) + 1.0, float(k["len"]) * 0.9)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, (float(k["deck"]) - float(k["keel"])) * 0.5 + 0.5, 0)
	body.add_child(cs)
	var b := {"kind": kind, "body": body, "t": 0.0, "speed": float(k["speed"]), "mats": [], "lamps": [], "lift": 0.0,
		"wake": 0.0, "relight": 0.0}
	var K := Kit.new()
	K.metres = {"deck": 2.0, "paint": 2.0, "trim": 2.0, "metal": 1.0, "dark": 1.0, "inner": 2.0, "rubber": 0.5, "net": 0.5}
	var info: Dictionary = K.hull(HULL_FORM[kind], k, look["hull"])
	b["hull"] = info
	match kind:
		"skimmer": _skimmer(K, b, k, info)
		"bargehand": _bargehand(K, b, k, info)
		"netwinch": _netwinch(K, b, k, info)
		"warden": _warden(K, b, k, info)
		"zephran": _zephran(K, b, k, info)
	var sheer := PackedFloat32Array()
	for i in 64:
		var z := (float(i) / 63.0 - 0.5) * float(k["len"])
		sheer.append(float(Kit.at(info, z)[2]))
	var hull_tex := BoatTex.hull(kind, {"paint": k["hull"], "stripe": k["stripe"], "v_top": info["v_top"], "v_bot": info["v_bot"],
		"len": k["len"], "sheer": sheer, "work": look["work"], "rust_at": look.get("rust_at", []), "reg": look["reg"],
		"dark_top": look.get("dark_top", false), "slash": look.get("slash"), "rubs": 14 if look["work"] else 8})
	var house: Color = look["house"]
	var mats := {
		"hull": _m(b, hull_tex),
		"deck": _m(b, BoatTex.deck(k["deck_col"], look["deck"], look["work"])),
		"paint": _m(b, BoatTex.plate(house, look["work"])),
		"trim": _m(b, BoatTex.plate(look["trim"], look["work"])),
		"metal": _m(b, BoatTex.plate(Color(0.34, 0.35, 0.35), look["work"], false)),
		"dark": _m(b, BoatTex.plate(Color(0.08, 0.08, 0.09), false, false)),
		"inner": _m(b, BoatTex.plate(Color(0.2, 0.2, 0.21), false)),
		"rubber": _m(b, BoatTex.flat(Color(0.06, 0.06, 0.065))),
		"ring": _m(b, BoatTex.flat(Color(0.56, 0.45, 0.37))),
		"net": _m(b, BoatTex.flat(Color(0.18, 0.2, 0.17))),
		"seat": _m(b, BoatTex.flat(Color(0.12, 0.11, 0.11))),
		"glass": _m(b, BoatTex.glass(false)),
		"lit_glass": _m(b, BoatTex.glass(true)),
	}
	for key in K.parts:
		var st: SurfaceTool = K.parts[key]
		var mi := MeshInstance3D.new()
		mi.name = key.replace(":", "_")
		mi.mesh = st.commit()
		if mats.has(key):
			mi.material_override = mats[key]
		elif key.begins_with("lamp:"):
			mi.material_override = _m(b, BoatTex.flat(Color.html(key.substr(5)), false), 1.0)
		elif key.begins_with("box:"):
			mi.material_override = _m(b, Tex.Hd.cached("container", [Color.html(key.substr(4))]) if Tex.Hd.size() > 0 \
				else BoatTex.flat(Color.html(key.substr(4))))
		body.add_child(mi)
	tris += K.tris
	b["tris"] = K.tris
	return b


func _m(b: Dictionary, tex: Texture2D, emission := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = w.mat(tex, Vector2.ONE, Color.WHITE, emission)
	m.set_shader_parameter("ambient", Vector3(0.42, 0.4, 0.48))
	(b["mats"] as Array).append(m)
	return m


# --- fittings shared by the designs --------------------------------------------------------

func _lamp(K, b: Dictionary, at: Vector3, size: float, col: Color, light := 0.0) -> void:
	K.cbox("lamp:" + col.to_html(false), at, Vector3.ONE * size, size * 0.3)
	if light > 0.0 and (b["lamps"] as Array).size() < OWN_LIGHTS:
		(b["lamps"] as Array).append([at + Vector3(0, 0.3, 0), Vector3(col.r, col.g, col.b) * light])


## A side light in a dark hood, its lens facing out (`side` +1 port, red; -1 starboard, green).
func _side_light(K, at: Vector3, side: float) -> void:
	var col := Color(0.95, 0.15, 0.1) if side > 0.0 else Color(0.15, 0.95, 0.35)
	K.cbox("dark", at + Vector3(-side * 0.03, 0, 0), Vector3(0.06, 0.1, 0.16), 0.015)
	K.cbox("lamp:" + col.to_html(false), at + Vector3(side * 0.012, 0, 0.02), Vector3(0.03, 0.07, 0.09), 0.01)


## The masthead light: a white lens on a short base.
func _mast_light(K, at: Vector3) -> void:
	K.cyl("dark", at - Vector3(0, 0.07, 0), at - Vector3(0, 0.03, 0), 0.05, 0.05, 6)
	K.cyl("lamp:" + Color(1.0, 0.96, 0.86).to_html(false), at - Vector3(0, 0.03, 0), at + Vector3(0, 0.05, 0), 0.04, 0.035, 6)


## A deck cleat: a base and a horn across it, along `along` (unit, in the deck plane).
func _cleat(K, at: Vector3, along: Vector3, size := 1.0) -> void:
	var s := size
	var basis := Basis(along.cross(Vector3.UP).normalized(), Vector3.UP, along.normalized())
	K.cbox("metal", at + Vector3(0, 0.03 * s, 0), Vector3(0.07 * s, 0.06 * s, 0.12 * s), 0.015, basis)
	K.cbox("metal", at + Vector3(0, 0.075 * s, 0), Vector3(0.05 * s, 0.035 * s, 0.3 * s), 0.015, basis)


## A pair of bitts (two posts on a plate) for the work boats.
func _bitts(K, at: Vector3, along: Vector3) -> void:
	var a := along.normalized()
	K.cbox("metal", at + Vector3(0, 0.02, 0), Vector3(0.36, 0.04, 0.9), 0.02, Basis(a.cross(Vector3.UP).normalized(), Vector3.UP, a))
	for s in [-0.25, 0.25]:
		var p: Vector3 = at + a * float(s)
		K.cyl("metal", p, p + Vector3(0, 0.42, 0), 0.11, 0.1, 8, false, true)
		K.cyl("metal", p + Vector3(0, 0.4, 0), p + Vector3(0, 0.46, 0), 0.15, 0.15, 8)


## A guard rail at `h` over the points (on the deck), stanchions at every point but `skip`.
func _rail(K, pts: Array, h: float, key := "metal", r := 0.022, skip: Array = []) -> void:
	var top: Array = []
	for p in pts:
		top.append((p as Vector3) + Vector3(0, h, 0))
	K.tube(key, top, r, 5)
	for i in pts.size():
		if i in skip:
			continue
		K.cyl(key, pts[i], top[i], r * 0.9, r * 0.9, 5, false, false)


## Deck-edge points along one side from z0 to z1, `inset` m in from the hull's side, on the deck.
func _edge(info: Dictionary, side: float, z0: float, z1: float, n: int, inset: float) -> Array:
	var out: Array = []
	for i in n:
		var z := lerpf(z0, z1, float(i) / float(maxi(n - 1, 1)))
		var s := Kit.at(info, z)
		var x := maxf(float(s[0]) - inset, 0.0)
		out.append(Vector3(side * x, _deck_y(info, x, z), z))
	return out


## The deck's height at (x, z) (it is cambered: CAMBER over the half beam at the centre line).
func _deck_y(info: Dictionary, x: float, z: float) -> float:
	var s := Kit.at(info, z)
	var hb: float = info["hb"] if info.has("hb") else float(s[0])
	return float(s[1]) + 0.04 * maxf(float(s[0]) - absf(x), 0.0) / maxf(hb, 0.5)


## The hull's bottom height at (x, z) (between keel and chine).
func _bottom_y(info: Dictionary, x: float, z: float) -> float:
	var s := Kit.at(info, z)
	var cw: float = s[4]
	return lerpf(float(s[3]), float(s[5]), clampf(absf(x) / maxf(cw, 0.01), 0.0, 1.0))


## A hanging fender (a soft cylinder on a line) over the side at z.
func _fender(K, info: Dictionary, side: float, z: float, length := 0.55, r := 0.1) -> void:
	var s := Kit.at(info, z)
	var x := float(s[0]) + r + 0.01
	var top: float = s[2]
	var c := Vector3(side * x, top - 0.25 - length * 0.5, z)
	K.cyl("rubber", c - Vector3(0, length * 0.5, 0), c + Vector3(0, length * 0.5, 0), r, r, 7)
	K.cyl("rubber", c + Vector3(0, length * 0.5, 0), c + Vector3(0, length * 0.5 + 0.04, 0), r * 0.6, r * 0.4, 6, false, true)
	K.cyl("net", c + Vector3(0, length * 0.5 + 0.04, 0), Vector3(side * (float(s[0]) - 0.05), top + 0.03, z), 0.008, 0.008, 3, false, false)


func _life_ring(K, c: Vector3, facing: Vector3, r := 0.3) -> void:
	K.torus("ring", c, facing, r * 0.75, r * 0.25, 10, 5)
	K.cbox("dark", c - facing.normalized() * 0.02 + Vector3(0, r * 0.9, 0), Vector3(0.08, 0.06, 0.04), 0.01,
		Basis.looking_at(-facing.normalized(), Vector3.UP))


## A foil (strut or wing): a lens section of `chord` (along z, leading edge forward) and `thick`, from a to b.
func _foil(K, key: String, a: Vector3, b: Vector3, chord: float, thick: float) -> void:
	var span := b - a
	var zax := span.normalized()
	var xax := Vector3(0, 0, 1)
	var yax := zax.cross(xax).normalized()
	if yax.length_squared() < 0.5:
		yax = Vector3.UP
	xax = yax.cross(zax).normalized()
	var c := chord * 0.5
	var t := thick * 0.5
	var sec := [Vector2(c, 0), Vector2(c * 0.6, t * 0.85), Vector2(0.0, t), Vector2(-c * 0.55, t * 0.55), Vector2(-c, 0),
		Vector2(-c * 0.55, -t * 0.55), Vector2(0.0, -t), Vector2(c * 0.6, -t * 0.85)]
	K.prism(key, sec, Transform3D(Basis(xax, yax, zax), a), 0.0, span.length(), true, true)


## Hydrofoils: a strut each side at `zf` (front) and `zr` (rear) down to the foils at `y`; the front foil a shallow V.
func _foils(K, info: Dictionary, zf: float, xf: float, zr: float, xr: float, y: float, chord: float) -> void:
	for s in [-1.0, 1.0]:
		_foil(K, "metal", Vector3(s * xf, y + 0.02, zf), Vector3(s * xf, _bottom_y(info, xf, zf) + 0.05, zf), chord * 0.6, 0.07)
		_foil(K, "metal", Vector3(s * xr, y + 0.02, zr), Vector3(s * xr, _bottom_y(info, xr, zr) + 0.05, zr), chord * 0.55, 0.07)
		# The front foil: from the centre out past the strut, rising (a V), a small pod where it meets the strut.
		_foil(K, "metal", Vector3(0, y - 0.08, zf), Vector3(s * (xf + 0.35), y + 0.06, zf), chord, 0.06)
		K.cyl("dark", Vector3(s * xf, y, zf - chord * 0.6), Vector3(s * xf, y, zf + chord * 0.6), 0.05, 0.07, 6)
	_foil(K, "metal", Vector3(-(xr + 0.25), y, zr), Vector3(xr + 0.25, y, zr), chord * 0.85, 0.06)


## A short whip aerial.
func _aerial(K, at: Vector3, h: float) -> void:
	K.cyl("dark", at, at + Vector3(0, 0.08, 0), 0.03, 0.03, 5)
	K.cyl("dark", at + Vector3(0, 0.08, 0), at + Vector3(0, h, 0), 0.01, 0.004, 3, false, false)


## Bench seat: cushion and back, `w` wide, facing +z.
func _bench(K, c: Vector3, w: float, back := true) -> void:
	K.cbox("seat", c, Vector3(w, 0.1, 0.45), 0.04)
	K.cbox("metal", c - Vector3(0, 0.22, 0), Vector3(w * 0.9, 0.34, 0.4), 0.02)
	if back:
		K.cbox("seat", c + Vector3(0, 0.3, -0.24), Vector3(w, 0.5, 0.09), 0.035, Basis(Vector3.RIGHT, -0.18))


## A helm console with a wheel (the helm views look over it).
func _console(K, c: Vector3, w: float, h: float, wheel := 0.18) -> void:
	K.cbox("inner", c + Vector3(0, -h * 0.5, 0), Vector3(w, h, 0.4), 0.04)
	K.cbox("dark", c + Vector3(0, 0.03, 0.05), Vector3(w * 0.9, 0.06, 0.34), 0.02, Basis(Vector3.RIGHT, 0.35))
	K.cbox("lamp:" + Color(0.32, 0.62, 0.6).to_html(false), c + Vector3(-w * 0.18, 0.07, 0.02), Vector3(0.22, 0.012, 0.13), 0.004, Basis(Vector3.RIGHT, 0.35))
	if wheel > 0.0:
		var at := c + Vector3(0, 0.1, -0.28)
		K.torus("dark", at, Vector3(0, 0.45, -1.0), wheel, 0.018, 10, 4)
		K.cyl("dark", at, at + Vector3(0, -0.04, 0.12), 0.025, 0.025, 5)


# --- the designs -----------------------------------------------------------------------------

## SKIMMER: a hydrofoil water taxi. A long glass cabin over the middle (passenger benches inside, the helm at its
## front), an open stern deck with a bench and a rail, foils on struts, two stern pods with cyan rings, an amber roof bar.
func _skimmer(K, b: Dictionary, k: Dictionary, info: Dictionary) -> void:
	var d := float(k["deck"])
	var y0 := d - 0.01
	var plan := [Vector2(-1.32, -2.7), Vector2(1.32, -2.7), Vector2(1.38, 1.0), Vector2(1.0, 2.3), Vector2(-1.0, 2.3), Vector2(-1.38, 1.0)]
	var top := d + 1.5
	K.house({"plan": plan, "y0": y0, "top": [top, top, top, top - 0.15, top - 0.15, top], "lean": [0.08, 0.12, 0.45, 0.7, 0.45, 0.12],
		"bands": [[0.0, 0.3, "paint"], [0.3, 0.93, "glass"], [0.93, 1.0, "dark"]], "roof": "trim", "visor": 0.06, "inner": "inner",
		"pane": 1.0})
	# Inside: the helm forward, benches facing it.
	_console(K, Vector3(0.0, d + 0.62, 1.35), 1.2, 0.6, 0.15)
	for z in [-0.6, -1.5, -2.3]:
		for s in [-0.68, 0.68]:
			_bench(K, Vector3(s, d + 0.42, z), 0.95)
	# Roof: the amber bar, a short mast with the masthead light, an aerial.
	K.cbox("dark", Vector3(0, d + 1.6, -1.1), Vector3(1.9, 0.08, 0.3), 0.02)
	K.cbox("lamp:" + Color(0.95, 0.62, 0.2).to_html(false), Vector3(0, d + 1.65, -1.1), Vector3(1.7, 0.04, 0.16), 0.01)
	(b["lamps"] as Array).append([Vector3(0, d + 2.2, -1.1), Vector3(0.95, 0.62, 0.2) * 0.9])
	K.cyl("metal", Vector3(0, d + 1.55, -2.0), Vector3(0, d + 2.33, -2.0), 0.04, 0.03, 6, false, false)
	_mast_light(K, Vector3(0, d + 2.4, -2.0))
	_aerial(K, Vector3(0.7, d + 1.55, -2.2), 1.1)
	_side_light(K, Vector3(1.38 + 0.03, d + 0.3, 1.0), 1.0)
	_side_light(K, Vector3(-1.38 - 0.03, d + 0.3, 1.0), -1.0)
	_strake(K, info, 0.045, "rubber")
	# Stern deck: a bench across, a rail round it with a boarding gap at the transom.
	_bench(K, Vector3(0, d + 0.42, -4.4), 2.4)
	for s in [-1.0, 1.0]:
		var side := _edge(info, s, -5.35, -2.9, 4, 0.1)
		_rail(K, side, 0.75)
		var aft := [side[0], Vector3(s * 0.55, side[0].y, side[0].z)]
		_rail(K, aft, 0.75)
		_cleat(K, Vector3(s * 1.25, _deck_y(info, 1.25, -5.0), -5.0), Vector3(0, 0, 1))
		_cleat(K, Vector3(s * 0.35, _deck_y(info, 0.35, 4.3), 4.3), Vector3(0, 0, 1), 0.8)
		_fender(K, info, s, -1.2)
		_fender(K, info, s, 1.4)
	# Foredeck: a hatch and a bow rail.
	K.cbox("trim", Vector3(0, _deck_y(info, 0, 3.2) + 0.03, 3.2), Vector3(0.75, 0.06, 0.7), 0.02)
	var pu: Array = _edge(info, 1.0, 3.4, 4.7, 3, 0.12)
	var ps: Array = _edge(info, -1.0, 3.4, 4.7, 3, 0.12)
	_rail(K, [pu[0], pu[1], pu[2], Vector3(0, pu[2].y, pu[2].z + 0.25), ps[2], ps[1], ps[0]], 0.55, "metal", 0.02, [3])
	_life_ring(K, Vector3(0.75, d + 0.85, -2.72), Vector3(0, 0, -1))
	# Foils and the stern pods.
	_foils(K, info, 2.6, 1.2, -3.4, 1.0, -1.55, 0.6)
	for s in [-1.0, 1.0]:
		K.cyl("dark", Vector3(s * 0.85, -0.2, -4.2), Vector3(s * 0.85, -0.2, -5.55), 0.24, 0.27, 9, true, true)
		K.cyl("lamp:" + Color(0.4, 0.85, 1.0).to_html(false), Vector3(s * 0.85, -0.2, -5.55), Vector3(s * 0.85, -0.2, -5.62), 0.2, 0.2, 9)
		K.cyl("dark", Vector3(s * 0.85, -0.2, -5.62), Vector3(s * 0.85, -0.2, -5.64), 0.09, 0.09, 6)


## The rubbing strake: a round band along the hull just under the sheer (or the deck, on a bulwarked hull).
func _strake(K, info: Dictionary, r: float, key: String, z0 := -INF, z1 := INF) -> void:
	var rows: Array = info["rows"]
	var a := maxf(float(rows[0][0]), z0)
	var c := minf(float(rows[rows.size() - 1][0]) - 0.15, z1)
	var n := maxi(8, int((c - a) / maxf(float(info["len"]) / 16.0, 0.5)))
	for s in [-1.0, 1.0]:
		var pts: Array = []
		for i in n + 1:
			var z := lerpf(a, c, float(i) / float(n))
			var at := Kit.at(info, z)
			var y: float = (float(at[1]) if float(info["bulwark"]) > 0.0 else float(at[2])) - 0.06 - r * 0.5
			pts.append(Vector3(s * (Kit.side_x(info, z, y) + r * 0.35), y, z))
		K.tube(key, pts, r, 5)


## WARDEN: the harbour patrol hydrofoil. A knife hull with a heavy fender collar, a low cabin with a raked screen,
## the white and blue light bar, a radar dome on a pedestal, a searchlight on the roof, a tow bitt aft, foils.
func _warden(K, b: Dictionary, k: Dictionary, info: Dictionary) -> void:
	var d := float(k["deck"])
	var plan := [Vector2(-1.45, -3.0), Vector2(1.45, -3.0), Vector2(1.5, 0.8), Vector2(0.85, 3.0), Vector2(-0.85, 3.0), Vector2(-1.5, 0.8)]
	var top := d + 1.4
	K.house({"plan": plan, "y0": d - 0.01, "top": [top, top, top, top - 0.1, top - 0.1, top], "lean": [0.1, 0.15, 0.5, 0.75, 0.5, 0.15],
		"bands": [[0.0, 0.32, "paint"], [0.32, 0.92, "glass"], [0.92, 1.0, "dark"]], "roof": "trim", "visor": 0.07, "inner": "inner",
		"pane": 0.9})
	_console(K, Vector3(0.0, d + 0.62, 1.6), 1.3, 0.6, 0.15)
	for s in [-0.5, 0.5]:
		K.cbox("seat", Vector3(s, d + 0.5, -0.5), Vector3(0.5, 0.12, 0.5), 0.05)
		K.cbox("seat", Vector3(s, d + 0.85, -0.78), Vector3(0.5, 0.6, 0.1), 0.04, Basis(Vector3.RIGHT, -0.15))
		K.cyl("metal", Vector3(s, d, -0.5), Vector3(s, d + 0.44, -0.5), 0.05, 0.05, 6, false, false)
	# The light bar, the radar dome, the masthead light.
	K.cbox("dark", Vector3(0, d + 1.5, -1.0), Vector3(2.0, 0.12, 0.34), 0.03)
	K.cbox("lamp:" + Color(0.85, 0.9, 1.0).to_html(false), Vector3(-0.5, d + 1.58, -1.0), Vector3(0.8, 0.05, 0.2), 0.01)
	K.cbox("lamp:" + Color(0.25, 0.45, 1.0).to_html(false), Vector3(0.5, d + 1.58, -1.0), Vector3(0.8, 0.05, 0.2), 0.01)
	(b["lamps"] as Array).append([Vector3(0, d + 2.2, -1.0), Vector3(0.6, 0.66, 0.9) * 0.7])
	K.cyl("trim", Vector3(0, d + 1.42, -2.2), Vector3(0, d + 1.8, -2.2), 0.24, 0.18, 8, false, true)
	K.cyl("trim", Vector3(0, d + 1.8, -2.2), Vector3(0, d + 1.86, -2.2), 0.4, 0.4, 12)
	K.dome("trim", Vector3(0, d + 1.86, -2.2), 0.4, 12, 3, 0.75)
	K.cyl("metal", Vector3(0, d + 2.14, -2.2), Vector3(0, d + 2.83, -2.2), 0.03, 0.025, 5, false, false)
	_mast_light(K, Vector3(0, d + 2.9, -2.2))
	_aerial(K, Vector3(-0.8, d + 1.45, -2.4), 1.3)
	_aerial(K, Vector3(0.8, d + 1.45, -2.4), 0.9)
	# Searchlight: a yoke on the roof's front, a barrel and a pale lens looking ahead.
	var sl := Vector3(0.62, d + 1.45, 1.2)
	K.cyl("dark", sl, sl + Vector3(0, 0.12, 0), 0.08, 0.07, 6)
	K.cbox("dark", sl + Vector3(0, 0.2, 0), Vector3(0.36, 0.16, 0.06), 0.015)
	K.cyl("trim", sl + Vector3(0, 0.3, -0.16), sl + Vector3(0, 0.3, 0.16), 0.13, 0.15, 9)
	K.cyl("lamp:" + Color(0.88, 0.9, 0.95).to_html(false), sl + Vector3(0, 0.3, 0.16), sl + Vector3(0, 0.3, 0.18), 0.12, 0.12, 9)
	_side_light(K, Vector3(1.5 + 0.03, d + 0.3, 0.8), 1.0)
	_side_light(K, Vector3(-1.5 - 0.03, d + 0.3, 0.8), -1.0)
	_strake(K, info, 0.1, "rubber")
	# Bow rail, cleats, aft rail and tow bitt.
	var pu: Array = _edge(info, 1.0, 4.0, 6.2, 3, 0.15)
	var ps: Array = _edge(info, -1.0, 4.0, 6.2, 3, 0.15)
	_rail(K, [pu[0], pu[1], pu[2], Vector3(0, pu[2].y, pu[2].z + 0.3), ps[2], ps[1], ps[0]], 0.6, "metal", 0.022, [3])
	for s in [-1.0, 1.0]:
		_rail(K, _edge(info, s, -6.6, -3.4, 5, 0.15), 0.7)
		_cleat(K, Vector3(s * 1.4, _deck_y(info, 1.4, -6.2), -6.2), Vector3(0, 0, 1))
		_cleat(K, Vector3(s * 0.4, _deck_y(info, 0.4, 5.0), 5.0), Vector3(0, 0, 1), 0.8)
	_bitts(K, Vector3(0, _deck_y(info, 0, -5.4), -5.4), Vector3(1, 0, 0))
	K.cbox("trim", Vector3(0, _deck_y(info, 0, 3.8) + 0.03, 3.8), Vector3(0.8, 0.06, 0.8), 0.02)
	_life_ring(K, Vector3(-0.8, d + 0.8, -3.02), Vector3(0, 0, -1))
	_foils(K, info, 3.4, 1.3, -4.6, 1.1, -1.7, 0.65)
	for s in [-1.0, 1.0]:
		K.cyl("dark", Vector3(s * 0.95, -0.25, -5.4), Vector3(s * 0.95, -0.25, -7.05), 0.27, 0.3, 9, true, true)
		K.cyl("lamp:" + Color(0.4, 0.85, 1.0).to_html(false), Vector3(s * 0.95, -0.25, -7.05), Vector3(s * 0.95, -0.25, -7.12), 0.22, 0.22, 9)


## NETWINCH: a night trawler. High bow and bulwarks, a keel; a deckhouse forward with the wheelhouse on it (lit,
## raked-out glass, a visor), a mast with radar and work lamps, raised outrigger booms, the stern A-frame gantry with
## its work lamps over a net drum, a winch, fish bins, tyre fenders, rust.
func _netwinch(K, b: Dictionary, k: Dictionary, info: Dictionary) -> void:
	var d := float(k["deck"])
	var y0 := float(Kit.at(info, 0.6)[1]) - 0.03
	K.house({"plan": [Vector2(-1.75, 0.6), Vector2(1.75, 0.6), Vector2(1.75, 3.9), Vector2(1.3, 4.6), Vector2(-1.3, 4.6), Vector2(-1.75, 3.9)],
		"y0": y0, "top": d + 1.75, "lean": 0.03, "bands": [[0.0, 1.0, "paint"]], "roof": "trim"})
	K.house({"plan": [Vector2(-1.65, 0.9), Vector2(1.65, 0.9), Vector2(1.65, 3.7), Vector2(1.2, 4.4), Vector2(-1.2, 4.4), Vector2(-1.65, 3.7)],
		"y0": d + 1.75, "top": d + 3.05, "lean": [0.03, 0.05, -0.12, -0.22, -0.12, 0.05],
		"bands": [[0.0, 0.2, "paint"], [0.2, 0.88, "lit_glass"], [0.88, 1.0, "paint"]], "roof": "trim", "visor": 0.22,
		"visor_key": "paint", "inner": "inner", "pane": 0.8})
	(b["lamps"] as Array).append([Vector3(0, d + 3.0, 4.8), Vector3(1.0, 0.8, 0.5) * 0.5])
	_console(K, Vector3(0.0, d + 2.2, 3.95), 1.8, 0.45, 0.18)
	# Deckhouse: a door each side, portholes, a ladder up the back.
	for s in [-1.0, 1.0]:
		K.cbox("dark", Vector3(s * 1.77, y0 + 0.85, 1.6), Vector3(0.04, 1.6, 0.7), 0.01)
		K.cbox("metal", Vector3(s * 1.79, y0 + 1.0, 1.85), Vector3(0.04, 0.1, 0.05), 0.01)
		for z in [2.7, 3.4]:
			K.cyl("metal", Vector3(s * 1.75, y0 + 1.1, z), Vector3(s * 1.79, y0 + 1.1, z), 0.17, 0.17, 8, false, true)
			K.cyl("lit_glass", Vector3(s * 1.79, y0 + 1.1, z), Vector3(s * 1.795, y0 + 1.1, z), 0.12, 0.12, 8, false, true)
		_life_ring(K, Vector3(s * 1.69, d + 2.15, 1.25), Vector3(s, 0, 0), 0.25)
		_side_light(K, Vector3(s * 1.43, d + 2.95, 4.26), s)
	for i in 6:
		var y := y0 + 0.26 * float(i + 1)
		K.cyl("metal", Vector3(-0.3, y, 0.52), Vector3(0.3, y, 0.52), 0.02, 0.02, 4, false, false)
	for s in [-0.3, 0.3]:
		K.cyl("metal", Vector3(s, y0, 0.5), Vector3(s, d + 1.75, 0.5), 0.025, 0.025, 4, false, false)
	# Mast: from the wheelhouse roof, a crossbar with lamps, a radar scanner, the masthead light; a horn.
	var rt := d + 3.1
	K.cyl("metal", Vector3(0, rt, 3.6), Vector3(0, d + 6.33, 3.6), 0.09, 0.05, 7, false, false)
	K.tube("metal", [Vector3(-1.1, d + 5.8, 3.6), Vector3(1.1, d + 5.8, 3.6)], 0.04, 5)
	for s in [-1.0, 1.0]:
		K.cbox("dark", Vector3(s * 0.9, d + 5.68, 3.68), Vector3(0.2, 0.16, 0.14), 0.02)
		K.cbox("lamp:" + Color(1.0, 0.94, 0.82).to_html(false), Vector3(s * 0.9, d + 5.6, 3.68), Vector3(0.16, 0.02, 0.1), 0.005)
	K.cyl("dark", Vector3(0, d + 4.7, 3.6), Vector3(0, d + 4.9, 3.6), 0.12, 0.1, 6)
	K.cbox("dark", Vector3(0, d + 4.96, 3.6), Vector3(1.7, 0.08, 0.16), 0.03)
	K.cyl("trim", Vector3(0.3, rt, 2.2), Vector3(0.3, rt + 0.3, 2.2), 0.08, 0.08, 6)
	K.cyl("trim", Vector3(0.3, rt + 0.3, 2.2), Vector3(0.3, rt + 0.3, 2.55), 0.08, 0.16, 7)
	_mast_light(K, Vector3(0, d + 6.4, 3.6))
	_aerial(K, Vector3(-0.9, rt, 1.4), 1.6)
	# Rubbing band, hawse pipes and bitts at the bow; tyre fenders on the topsides.
	_strake(K, info, 0.07, "dark")
	for s in [-1.0, 1.0]:
		var z := 7.1
		var at := Kit.at(info, z)
		var hy: float = float(at[1]) + 0.25
		K.cyl("dark", Vector3(s * (Kit.side_x(info, z, hy) - 0.1), hy, z), Vector3(s * (Kit.side_x(info, z, hy) + 0.04), hy, z), 0.16, 0.18, 8)
		_bitts(K, Vector3(s * 0.8, _deck_y(info, 0.8, 5.6), 5.6), Vector3(0, 0, 1))
		_bitts(K, Vector3(s * 1.7, _deck_y(info, 1.7, -6.4), -6.4), Vector3(0, 0, 1))
		for z2 in [-3.5, 0.0, 3.0]:
			var t := Kit.at(info, z2)
			K.torus("rubber", Vector3(s * (float(t[0]) + 0.12), float(t[1]) - 0.15, z2), Vector3(s, 0, 0), 0.27, 0.11, 8, 4)
			K.cyl("net", Vector3(s * (float(t[0]) + 0.12), float(t[1]) + 0.07, z2), Vector3(s * (float(t[0]) - 0.05), float(t[2]) + 0.02, z2), 0.01, 0.01, 3, false, false)
	# Keel and skeg, a rudder and a propeller.
	var kz0 := -7.2
	var kz1 := 5.4
	var ky := -float(k["keel"])
	K.prism("dark", [Vector2(-0.09, 0.04), Vector2(0.09, 0.04), Vector2(0.06, -0.32), Vector2(-0.06, -0.32)],
		Transform3D(Basis(), Vector3(0, ky, 0)), kz0, kz1, false, true)
	K.cbox("dark", Vector3(0, ky - 0.05, -7.95), Vector3(0.07, 1.0, 0.7), 0.02)
	K.cyl("metal", Vector3(0, ky + 0.35, -7.25), Vector3(0, ky + 0.35, -7.45), 0.12, 0.08, 6)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		K.cbox("metal", Vector3(0, ky + 0.35, -7.38) + Vector3(cos(a), sin(a), 0) * 0.28, Vector3(0.22, 0.04, 0.32), 0.01,
			Basis(Vector3(0, 0, 1), a) * Basis(Vector3(1, 0, 0), 0.5))
	# The stern gantry: two legs leaning in, a beam, braces forward; work lamps under the beam; a block and cable.
	var gz := -7.6
	var gy := d + 4.8
	var dy := float(Kit.at(info, gz)[1])
	for s in [-1.0, 1.0]:
		K.cyl("paint", Vector3(s * 2.05, dy, gz), Vector3(s * 1.85, gy, gz), 0.15, 0.12, 8, true, false)
		K.cyl("paint", Vector3(s * 1.95, d + 2.4, gz), Vector3(s * 1.75, _deck_y(info, 1.75, -5.4), -5.4), 0.07, 0.07, 6)
	K.cbox("paint", Vector3(0, gy, gz), Vector3(4.2, 0.34, 0.34), 0.05)
	for s in [-1.2, 1.2]:
		K.cbox("dark", Vector3(s, d + 4.55 + 0.08, -7.4), Vector3(0.36, 0.14, 0.26), 0.03)
		_lamp(K, b, Vector3(s, d + 4.55, -7.4), 0.2, Color(1.0, 0.94, 0.82), 1.3)
	K.cyl("dark", Vector3(-0.18, gy - 0.5, gz), Vector3(0.18, gy - 0.5, gz), 0.22, 0.22, 10)
	K.cyl("net", Vector3(0, gy - 0.72, gz), Vector3(0, d + 1.35, -4.6), 0.015, 0.015, 3, false, false)
	# Net drum on its stands, the winch, fish bins.
	var dc := Vector3(0, d + 0.85, -4.2)
	K.cyl("net", dc + Vector3(-1.3, 0, 0), dc + Vector3(1.3, 0, 0), 0.55, 0.55, 12, false, false)
	for s in [-1.0, 1.0]:
		K.cyl("paint", dc + Vector3(s * 1.3, 0, 0), dc + Vector3(s * 1.38, 0, 0), 0.75, 0.75, 12)
		K.cbox("paint", Vector3(s * 1.5, d + 0.42, -4.2), Vector3(0.14, 0.9, 0.9), 0.03)
	K.cbox("paint", Vector3(0, d + 0.35, -2.4), Vector3(1.6, 0.6, 0.8), 0.04)
	for s in [-0.45, 0.45]:
		K.cyl("metal", Vector3(s - 0.25, d + 0.82, -2.4), Vector3(s + 0.25, d + 0.82, -2.4), 0.2, 0.2, 9)
	K.cbox("trim", Vector3(1.3, d + 0.4, -0.9), Vector3(1.1, 0.75, 1.4), 0.06)
	K.cbox("trim", Vector3(-1.3, d + 0.4, -1.1), Vector3(1.1, 0.75, 1.1), 0.06)
	K.cbox("dark", Vector3(1.3, d + 0.79, -0.9), Vector3(1.0, 0.04, 1.3), 0.02)
	# Outrigger booms, raised and leaning out from pivots on the bulwark.
	for s in [-1.0, 1.0]:
		var foot := Vector3(s * 2.35, float(Kit.at(info, 0.4)[2]) + 0.1, 0.4)
		K.cbox("paint", foot - Vector3(0, 0.05, 0), Vector3(0.3, 0.3, 0.4), 0.04)
		K.cyl("metal", foot, Vector3(s * 3.05, d + 7.2, 0.8), 0.08, 0.05, 6, false, true)
		K.cyl("net", Vector3(s * 3.0, d + 7.0, 0.8), Vector3(s * 0.2, d + 5.8, 3.6), 0.01, 0.01, 3, false, false)


## BARGEHAND: the crewless container barge. Container stacks on bed rails, a V breakwater at the bow, a lattice
## sensor mast with its head and slow red light (the helm view is from here), deck floods on posts, a machinery house
## aft with the remote-ops pod on it (dark glass, aerials, exhausts), bitts along the deck edges, rust.
func _bargehand(K, b: Dictionary, k: Dictionary, info: Dictionary) -> void:
	var d := float(k["deck"])
	var cols := ["8a4b2f", "3d4a52", "6b6a5a", "5a3a32"]
	for row in 5:
		var z := -11.0 + row * 6.3
		for side in [-1.0, 1.0]:
			var h := 1 + int(abs(hash(row * 7 + int(side))) % 2)
			for lev in h:
				var c: String = cols[(row * 3 + lev + int(side + 1.0)) % cols.size()]
				K.box("box:" + c, Vector3(side * 2.25, d + 1.3 + lev * 2.6, z), Vector3(2.4, 2.55, 6.1))
			K.cbox("dark", Vector3(side * 2.25, d + 0.02, z - 2.6), Vector3(2.5, 0.08, 0.2), 0.01)
			K.cbox("dark", Vector3(side * 2.25, d + 0.02, z + 2.6), Vector3(2.5, 0.08, 0.2), 0.01)
		# Lashing posts between the stacks.
		for s in [-1.0, 0.0, 1.0]:
			K.cyl("metal", Vector3(s * 3.6, d, z + 3.15), Vector3(s * 3.6, d + 1.6, z + 3.15), 0.06, 0.05, 5, false, true)
	# The breakwater: a V of plate across the foredeck, stayed from behind.
	var bz := 17.45
	var by := float(Kit.at(info, bz)[1])
	var bw := float(Kit.at(info, bz - 0.25)[0]) - 0.15
	var wing := [Vector3(-bw, by, bz - 0.25), Vector3(0, by, bz + 0.25), Vector3(bw, by, bz - 0.25)]
	for i in 2:
		var a: Vector3 = wing[i]
		var c: Vector3 = wing[i + 1]
		var hint := (c - a).cross(Vector3.UP).normalized() * (1.0 if i == 0 else -1.0)
		if hint.z < 0.0:
			hint = -hint
		K.quad("paint", a, c, c + Vector3(0, 0.9, 0), a + Vector3(0, 0.9, 0), hint)
		K.quad("paint", a, c, c + Vector3(0, 0.9, 0), a + Vector3(0, 0.9, 0), -hint)
		K.quad("trim", a + Vector3(0, 0.9, 0), c + Vector3(0, 0.9, 0), c + Vector3(0, 0.94, -0.08), a + Vector3(0, 0.94, -0.08), Vector3.UP)
		for f in [0.25, 0.65]:
			var p := a.lerp(c, f)
			K.cyl("paint", p + Vector3(0, 0.8, 0), p + Vector3(0, 0, -0.18), 0.04, 0.04, 5, false, false)
	# Sensor mast: four posts tapering to the head, rings every 2 m, diagonals; the sensor head, a dome, the red light.
	var mz := 15.0       # (was 16: the head now sits just behind the helm eye at z 15.6, not over it)
	var my := float(Kit.at(info, mz)[1])
	var head := d + 9.2
	var posts: Array = []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var a := Vector3(c.x * 0.45, my, mz + c.y * 0.45)
		var t := Vector3(c.x * 0.2, head - 0.45, mz + c.y * 0.2)
		posts.append([a, t])
		K.cyl("metal", a, t, 0.06, 0.045, 5, false, false)
	for lv in [2.0, 4.0, 6.0, 8.0]:
		var f: float = (d + lv - my) / (head - 0.45 - my)
		var ring: Array = []
		for p in posts:
			ring.append((p[0] as Vector3).lerp(p[1], f))
		ring.append(ring[0])
		K.tube("metal", ring, 0.03, 4, false)
	for i in 4:
		var p0: Array = posts[i]
		var p1: Array = posts[(i + 1) % 4]
		for seg in [[0.0, 0.33], [0.33, 0.66]]:
			K.cyl("metal", (p0[0] as Vector3).lerp(p0[1], seg[0]), (p1[0] as Vector3).lerp(p1[1], seg[1]), 0.025, 0.025, 4, false, false)
	K.tube("metal", [Vector3(-0.8, d + 8.0, mz + 0.05), Vector3(0.8, d + 8.0, mz + 0.05)], 0.04, 5)
	K.cbox("dark", Vector3(0, head, mz - 0.05), Vector3(0.9, 0.7, 0.6), 0.08)
	K.cbox("lamp:" + Color(0.3, 0.55, 0.55).to_html(false), Vector3(0, head - 0.2, mz + 0.26), Vector3(0.5, 0.05, 0.02), 0.005)
	for s in [-1.0, 1.0]:
		K.cyl("dark", Vector3(s * 0.45, head, mz - 0.05), Vector3(s * 0.62, head, mz - 0.05), 0.16, 0.14, 8)
	K.dome("trim", Vector3(0, head + 0.35, mz - 0.05), 0.3, 10, 2, 0.8)
	K.cyl("metal", Vector3(0, head + 0.57, mz + 0.0), Vector3(0, d + 9.95, mz), 0.03, 0.03, 5, false, false)
	_lamp(K, b, Vector3(0, d + 10.1, mz), 0.26, Color(1.0, 0.15, 0.1), 0.6)
	K.cyl("metal", Vector3(0, d + 10.23, mz), Vector3(0, d + 10.5, mz), 0.025, 0.025, 4, false, false)
	_mast_light(K, Vector3(0, d + 10.6, mz))
	# Deck floods on posts by the bow stacks.
	for s in [-1.0, 1.0]:
		var p := Vector3(s * 4.3, _deck_y(info, 4.3, 13.4), 13.4)
		K.cyl("metal", p, Vector3(s * 4.3, d + 2.45, 13.4), 0.05, 0.04, 5, false, false)
		K.cbox("dark", Vector3(s * 4.3, d + 2.62, 13.45), Vector3(0.34, 0.24, 0.2), 0.03)
		_lamp(K, b, Vector3(s * 4.3, d + 2.6, 13.4), 0.18, Color(1.0, 0.82, 0.55), 0.9)
	# Machinery house aft, louvred; the remote-ops pod on it; exhausts and aerials.
	var mt := d + 1.9
	K.house({"plan": [Vector2(-3.6, -17.5), Vector2(3.6, -17.5), Vector2(3.6, -14.7), Vector2(-3.6, -14.7)], "y0": d - 0.02, "top": mt,
		"lean": 0.04, "bands": [[0.0, 1.0, "paint"]], "roof": "trim"})
	for s in [-1.0, 1.0]:
		for i in 6:
			K.cbox("dark", Vector3(s * 3.58, d + 0.5 + 0.17 * i, -16.1), Vector3(0.04, 0.05, 1.6), 0.01, Basis(Vector3(0, 0, 1), s * 0.5))
		K.cyl("metal", Vector3(s * 2.6, mt, -16.8), Vector3(s * 2.6, mt + 1.7, -16.8), 0.2, 0.18, 8, false, true)
		K.cyl("dark", Vector3(s * 2.6, mt + 1.7, -16.8), Vector3(s * 2.6, mt + 1.78, -16.8), 0.2, 0.2, 8, false, true)
		_aerial(K, Vector3(s * 1.8, mt + 1.2, -16.6), 2.4)
	K.house({"plan": [Vector2(-1.4, -16.9), Vector2(1.4, -16.9), Vector2(1.5, -15.7), Vector2(1.0, -15.0), Vector2(-1.0, -15.0), Vector2(-1.5, -15.7)],
		"y0": mt, "top": mt + 1.2, "lean": [0.05, 0.08, 0.3, 0.45, 0.3, 0.08],
		"bands": [[0.0, 0.25, "paint"], [0.25, 0.85, "glass"], [0.85, 1.0, "dark"]], "roof": "trim", "visor": 0.1, "pane": 0.9})
	K.dome("trim", Vector3(0, mt + 1.27, -16.2), 0.32, 10, 2, 0.8)
	for s in [-1.0, 1.0]:
		K.cbox("lamp:" + Color(0.4, 0.85, 1.0).to_html(false), Vector3(s * 2.6, -0.3, -18.04), Vector3(1.4, 0.66, 0.04), 0.03)
		K.cbox("dark", Vector3(s * 2.6, -0.3, -18.01), Vector3(1.5, 0.76, 0.03), 0.02)
	# Bitts along the deck edges, the bulwark's rubbing band, the running lights on the bulwark cap.
	for z in [-13.0, -4.0, 5.0, 12.0]:
		for s in [-1.0, 1.0]:
			_bitts(K, Vector3(s * 4.2, _deck_y(info, 4.2, z), z), Vector3(0, 0, 1))
	_strake(K, info, 0.09, "dark")
	var rz := float(k["len"]) * 0.18
	var ra := Kit.at(info, rz)
	_side_light(K, Vector3(float(ra[0]) - 0.03, float(ra[2]) + 0.09, rz), 1.0)
	_side_light(K, Vector3(-float(ra[0]) + 0.03, float(ra[2]) + 0.09, rz), -1.0)


## ZEPHRAN GT: a flat, sharp 80s offshore wedge (the VESPER's colours: oxblood, a cyan glow line down each flank, red
## tail bars). A deep-V hull with spray rails, a raked faceted wedge screen with a hard top over the dash, two bucket
## seats, a louvred engine hatch, swept fins and a foil wing over the transom, twin surface drives. Original design.
func _zephran(K, b: Dictionary, k: Dictionary, info: Dictionary) -> void:
	var d := float(k["deck"])
	var cyan := Color(0.2, 0.95, 1.0)
	var red := Color(1.0, 0.12, 0.1)
	# The screen: a faceted wedge of smoked glass running forward to a point, framed; open at the back.
	var plan := [Vector2(-1.2, -1.3), Vector2(1.2, -1.3), Vector2(1.16, 0.2), Vector2(0.86, 1.5), Vector2(0.36, 2.5),
		Vector2(-0.36, 2.5), Vector2(-0.86, 1.5), Vector2(-1.16, 0.2)]
	K.house({"plan": plan, "y0": d - 0.01, "top": [d + 0.62, d + 0.62, d + 0.56, d + 0.3, d + 0.06, d + 0.06, d + 0.3, d + 0.56],
		"lean": [0.12, 0.3, 0.38, 0.3, 0.2, 0.3, 0.38, 0.3], "bands": [[0.0, 0.9, "glass"], [0.9, 1.0, "dark"]],
		"roof": "dark", "inner": "inner", "skip": [0], "pane": 0.9, "inset": 0.035})
	# The foredeck ridge from the screen to the bow (two flat panels meeting in a crease).
	var ridge := 0.15
	K.quad("paint", Vector3(-0.95, d + 0.01, 2.5), Vector3(0, d + ridge, 2.5), Vector3(0, d + 0.06, 4.6), Vector3(-0.2, d + 0.01, 4.6), Vector3(-0.3, 1, 0))
	K.quad("paint", Vector3(0, d + ridge, 2.5), Vector3(0.95, d + 0.01, 2.5), Vector3(0.2, d + 0.01, 4.6), Vector3(0, d + 0.06, 4.6), Vector3(0.3, 1, 0))
	K.quad("paint", Vector3(-0.95, d + 0.01, 2.5), Vector3(0.95, d + 0.01, 2.5), Vector3(0, d + ridge, 2.5), Vector3(0, d + ridge, 2.5), Vector3(0, 0, -1))
	# Cockpit: coaming round it, a dash with the wheel under the screen, two buckets, a bench behind.
	_console(K, Vector3(0.0, d + 0.5, -0.95), 2.0, 0.5, 0.0)
	var wheel := Vector3(0.55, d + 0.66, -1.32)
	K.torus("dark", wheel, Vector3(0, 0.55, -1.0), 0.17, 0.018, 10, 4)
	K.cyl("dark", wheel, wheel + Vector3(0, -0.05, 0.16), 0.025, 0.025, 5)
	for s in [-0.55, 0.55]:
		K.cbox("seat", Vector3(s, d + 0.28, -1.85), Vector3(0.56, 0.16, 0.56), 0.06)
		K.cbox("seat", Vector3(s, d + 0.7, -2.12), Vector3(0.56, 0.7, 0.12), 0.05, Basis(Vector3.RIGHT, -0.2))
		for e in [-0.3, 0.3]:
			K.cbox("seat", Vector3(s + e, d + 0.5, -1.95), Vector3(0.08, 0.32, 0.5), 0.03)
		K.cbox("dark", Vector3(s, d + 0.1, -1.85), Vector3(0.4, 0.2, 0.4), 0.02)
	K.cbox("dark", Vector3(0.0, d + 0.55, -1.6), Vector3(0.12, 0.08, 0.2), 0.02)
	for s in [-0.03, 0.03]:
		K.cyl("metal", Vector3(s, d + 0.58, -1.6), Vector3(s, d + 0.76, -1.66), 0.012, 0.012, 4)
	for s in [-1.0, 1.0]:
		var e := _edge(info, s, -2.6, -0.9, 4, 0.06)
		var top: Array = []
		for p in e:
			top.append((p as Vector3) + Vector3(0, 0.08, 0))
		K.tube("dark", top, 0.05, 5)
	# Engine hatch: a raised lid with a dark well and six raked louvres across it.
	K.cbox("paint", Vector3(0, d + 0.13, -3.55), Vector3(2.15, 0.26, 2.2), 0.09, Basis(Vector3.UP, PI * 0.5))
	K.cbox("dark", Vector3(0, d + 0.255, -3.5), Vector3(1.9, 0.02, 1.6), 0.02)
	for i in 6:
		K.cbox("paint", Vector3(0, d + 0.3, -2.85 - float(i) * 0.27), Vector3(1.9, 0.025, 0.2), 0.008, Basis(Vector3.RIGHT, 0.45))
	# Fins (swept, tapered) and the foil wing; red bars along its trailing edge and across the transom.
	for s in [-1.0, 1.0]:
		var fin := [Vector2(-4.25, d + 0.12), Vector2(-5.2, d + 0.12), Vector2(-5.22, d + 0.95), Vector2(-4.82, d + 0.95)]
		K.prism("paint", fin, Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(s * 1.05, 0, 0)), -0.045, 0.045, false, true)
	_foil(K, "dark", Vector3(-1.3, d + 0.97, -4.88), Vector3(1.3, d + 0.97, -4.88), 0.62, 0.08)
	K.cbox("lamp:" + red.to_html(false), Vector3(0, d + 0.96, -5.19), Vector3(2.2, 0.035, 0.03), 0.008)
	K.cbox("lamp:" + red.to_html(false), Vector3(0, d - 0.12, -5.31), Vector3(2.2, 0.06, 0.03), 0.01)
	(b["lamps"] as Array).append([Vector3(0, d + 0.6, -5.6), Vector3(red.r, red.g, red.b) * 0.5])
	# The glow line down each flank just under the sheer, and a dark strake at the chine.
	for s in [-1.0, 1.0]:
		var line := Kit.side_line(info, 1.0, 0.012, -5.15, 3.9, 0.45, s)
		for i in line.size():
			line[i] = (line[i] as Vector3) - Vector3(0, 0.14, 0)
			line[i] = Vector3(s * (Kit.side_x(info, (line[i] as Vector3).z, (line[i] as Vector3).y) + 0.012), (line[i] as Vector3).y, (line[i] as Vector3).z)
		K.tube("lamp:" + cyan.to_html(false), line, 0.017, 4)
	(b["lamps"] as Array).append([Vector3(0, d + 0.2, 0.0), Vector3(cyan.r, cyan.g, cyan.b) * 0.35])
	_strake(K, info, 0.03, "dark")
	# Twin surface drives: housings, cavitation plates, propellers, rudders.
	for s in [-0.6, 0.6]:
		K.cyl("dark", Vector3(s, -0.1, -5.15), Vector3(s, -0.12, -5.95), 0.2, 0.15, 9, true, false)
		K.cyl("metal", Vector3(s, -0.12, -5.95), Vector3(s, -0.12, -6.1), 0.08, 0.03, 6, true, false)
		K.cbox("metal", Vector3(s, 0.05, -5.75), Vector3(0.5, 0.04, 0.6), 0.01)
		for i in 4:
			var a := TAU * float(i) / 4.0
			K.cbox("metal", Vector3(s, -0.12, -6.0) + Vector3(cos(a), sin(a), 0) * 0.17, Vector3(0.18, 0.035, 0.14), 0.008,
				Basis(Vector3(0, 0, 1), a) * Basis(Vector3(1, 0, 0), 0.55))
		K.cbox("dark", Vector3(s, -0.4, -5.85), Vector3(0.04, 0.45, 0.3), 0.01)
	# Running lights on the deck edge forward, the masthead light on a post on the wing, cleats.
	var rz := float(k["len"]) * 0.18
	var ra := Kit.at(info, rz)
	_side_light(K, Vector3(float(ra[0]) - 0.02, float(ra[2]) + 0.05, rz), 1.0)
	_side_light(K, Vector3(-float(ra[0]) + 0.02, float(ra[2]) + 0.05, rz), -1.0)
	K.cyl("dark", Vector3(0, d + 1.0, -4.85), Vector3(0, d + 0.98, -4.85), 0.02, 0.02, 4, false, false)
	_mast_light(K, Vector3(0, d + 1.08, -4.85))
	for s in [-1.0, 1.0]:
		_cleat(K, Vector3(s * 1.2, _deck_y(info, 1.2, -4.7), -4.7), Vector3(0, 0, 1), 0.8)
		_cleat(K, Vector3(s * 0.3, _deck_y(info, 0.3, 4.0), 4.0), Vector3(0, 0, 1), 0.7)
		_fender(K, info, s, -0.5, 0.5, 0.09)
