extends Node3D
## Boats on the sea (30 Nov 2026, experimental branch; the user: "a few futuristic boats" once the sea was good).
## `world.boats`, made after the world is built (world.gd), so it draws nothing from the city's random numbers: every
## choice here is fixed or comes from this script's own seed.
##
## Four invented designs (`KINDS`), each built in code from a lofted hull (`_hull`: stations along the length, a
## five-point section: deck edge, chine, keel), a lofted cabin (`_cabin`: a trapezoid section that leans in) and boxes:
##   SKIMMER   a hydrofoil water taxi: rides up on its foils at speed, smoked canopy, amber roof bar.
##   BARGEHAND an autonomous container barge: no crew, no bridge, a sensor mast with a slow red light.
##   NETWINCH  a night trawler: high bow, lit wheelhouse, stern gantry with work lamps over the deck.
##   WARDEN    a harbour patrol hydrofoil: knife hull, low cabin, radar dome, a dim white and blue bar.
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

## Hull stations: [t along the length (0 stern, 1 bow), share of the beam, deck lift (m), keel share]
const HULLS := {
	"skimmer": [[0.0, 0.86, 0.0, 0.7], [0.25, 1.0, 0.0, 1.0], [0.6, 0.96, 0.05, 1.0], [0.85, 0.62, 0.2, 0.8], [1.0, 0.02, 0.35, 0.3]],
	"bargehand": [[0.0, 0.98, 0.0, 0.9], [0.06, 1.0, 0.0, 1.0], [0.88, 1.0, 0.0, 1.0], [0.97, 0.86, 0.25, 0.6], [1.0, 0.72, 0.4, 0.2]],
	"netwinch": [[0.0, 0.84, 0.0, 0.8], [0.2, 1.0, 0.05, 1.0], [0.6, 0.98, 0.25, 1.0], [0.85, 0.7, 0.8, 0.85], [1.0, 0.04, 1.3, 0.5]],
	"warden": [[0.0, 0.8, 0.0, 0.6], [0.3, 1.0, 0.0, 1.0], [0.62, 0.9, 0.08, 1.0], [0.88, 0.48, 0.25, 0.85], [1.0, 0.0, 0.4, 0.4]],
	# A long straight run and then one hard taper to a knife point: the wedge.
	"zephran": [[0.0, 0.94, 0.0, 0.8], [0.12, 1.0, 0.0, 0.95], [0.55, 1.0, 0.02, 1.0], [0.8, 0.72, 0.1, 0.92], [0.93, 0.34, 0.16, 0.7], [1.0, 0.0, 0.2, 0.45]],
}

const WAKE_RANGE := 220.0     # spray and ripples only this close to the camera
const RELIGHT := 0.25         # seconds between re-lighting a boat's materials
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
		b["relight"] = float(b["relight"]) - delta
		if b["relight"] <= 0.0:
			b["relight"] = RELIGHT
			_relight(b)
		var body: Node3D = b["body"]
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
	var cam := get_viewport().get_camera_3d()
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

func _make(kind: String, index: int) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var body := AnimatableBody3D.new()
	body.name = "Boat%d_%s" % [index, kind]
	body.sync_to_physics = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(k["beam"]), float(k["deck"]) + float(k["keel"]) + 1.0, float(k["len"]) * 0.9)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, (float(k["deck"]) - float(k["keel"])) * 0.5 + 0.5, 0)
	body.add_child(cs)
	var b := {"kind": kind, "body": body, "t": 0.0, "speed": float(k["speed"]), "mats": [], "lamps": [], "lift": 0.0,
		"wake": 0.0, "relight": 0.0}
	var parts := {}   # material key -> SurfaceTool
	var hull_mat := _m(b, "hull_" + kind, _hull_tex(k["hull"], k["stripe"]), Vector2(2.0, 1.0))
	_hull(parts, "hull", k, HULLS[kind])
	_deck(parts, "deck", k, HULLS[kind])
	match kind:
		"skimmer": _skimmer(parts, b, k)
		"bargehand": _bargehand(parts, b, k)
		"netwinch": _netwinch(parts, b, k)
		"warden": _warden(parts, b, k)
		"zephran": _zephran(parts, b, k)
	var mats := {
		"hull": hull_mat,
		"deck": _m(b, "deck_" + kind, _plain(k["deck_col"], "deck"), Vector2(4.0, 1.0)),
		"metal": _m(b, "metal", _plain(Color(0.3, 0.31, 0.32), "metal"), Vector2(2.0, 2.0)),
		"dark": _m(b, "dark", _plain(Color(0.09, 0.09, 0.1), "metal"), Vector2(2.0, 2.0)),
		"paint": _m(b, "paint_" + kind, _plain(k.get("paint", (k["hull"] as Color).lightened(0.25)), "paint"), Vector2(2.0, 2.0)),
		"glass": _m(b, "glass", _glass(), Vector2(3.0, 1.0)),
		"lit_glass": _m(b, "lit_glass", _glass(true), Vector2(3.0, 1.0)),
	}
	for key in parts:
		var st: SurfaceTool = parts[key]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		tris += mi.mesh.surface_get_array_len(0) / 3
		if mats.has(key):
			mi.material_override = mats[key]
		elif key.begins_with("lamp:"):
			var col := Color.html(key.substr(5))
			mi.material_override = _m(b, key, _plain(col, ""), Vector2.ONE, 1.0)
		elif key.begins_with("box:"):
			mi.material_override = _m(b, key, Tex.Hd.cached("container", [Color.html(key.substr(4))]) if Tex.Hd.size() > 0 \
				else _plain(Color.html(key.substr(4)), "metal"), Vector2(1.0, 1.0))
		body.add_child(mi)
	return b


func _m(b: Dictionary, _key: String, tex: Texture2D, uv: Vector2, emission := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = w.mat(tex, uv, Color.WHITE, emission)
	m.set_shader_parameter("ambient", Vector3(0.42, 0.4, 0.48))
	(b["mats"] as Array).append(m)
	return m


func _st(parts: Dictionary, key: String) -> SurfaceTool:
	if not parts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[key] = st
	return parts[key]


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	for v in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])


## The hull's section at one station: deck edge, chine, keel, chine, deck edge (left to right), in metres.
func _ring(k: Dictionary, s: Array) -> Array:
	var z := (float(s[0]) - 0.5) * float(k["len"])
	var hw := float(k["beam"]) * 0.5 * float(s[1])
	var deck := float(k["deck"]) + float(s[2])
	var keel := -float(k["keel"]) * float(s[3])
	return [Vector3(-hw, deck, z), Vector3(-hw * 0.86, 0.05, z), Vector3(0.0, keel, z), Vector3(hw * 0.86, 0.05, z), Vector3(hw, deck, z)]


func _hull(parts: Dictionary, key: String, k: Dictionary, stations: Array) -> void:
	var st := _st(parts, key)
	var vs := [0.0, 0.42, 0.5, 0.58, 1.0]    # v: deck edge 0, chine, keel; the texture's bands follow it
	for i in stations.size() - 1:
		var r0 := _ring(k, stations[i])
		var r1 := _ring(k, stations[i + 1])
		var u0 := float(stations[i][0])
		var u1 := float(stations[i + 1][0])
		for j in 4:
			_quad(st, r0[j], r1[j], r1[j + 1], r0[j + 1], Vector2(u0, vs[j]), Vector2(u1, vs[j]), Vector2(u1, vs[j + 1]), Vector2(u0, vs[j + 1]))
	# The transom (stern plate).
	var r := _ring(k, stations[0])
	_quad(st, r[0], r[4], r[3], r[1], Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.4), Vector2(0, 0.4))
	_quad(st, r[1], r[3], r[2], r[2], Vector2(0, 0.4), Vector2(1, 0.4), Vector2(0.5, 0.5), Vector2(0.5, 0.5))


func _deck(parts: Dictionary, key: String, k: Dictionary, stations: Array) -> void:
	var st := _st(parts, key)
	for i in stations.size() - 1:
		var r0 := _ring(k, stations[i])
		var r1 := _ring(k, stations[i + 1])
		_quad(st, r0[4], r1[4], r1[0], r0[0], Vector2(0, stations[i][0]), Vector2(0, stations[i + 1][0]), Vector2(1, stations[i + 1][0]), Vector2(1, stations[i][0]))


## An axis-aligned box (in the boat's frame), every face mapped once.
func _box(parts: Dictionary, key: String, c: Vector3, s: Vector3) -> void:
	var st := _st(parts, key)
	var h := s * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return c + Vector3(x * h.x, y * h.y, z * h.z)
	var faces := [
		[p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1)],
		[p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1)],
		[p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1)],
		[p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1)],
		[p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1)],
		[p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1)],
	]
	for f in faces:   # wound the other way from the lofts: these faces are listed counter-clockwise from outside
		_quad(st, f[0], f[3], f[2], f[1], Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))


## A cabin lofted between stations [z, half width at the base, half width at the roof, base y, roof y]; the sides
## lean in. Glass on the sides and ends, the roof in `roof_key`.
func _cabin(parts: Dictionary, glass_key: String, roof_key: String, stations: Array) -> void:
	var g := _st(parts, glass_key)
	var rf := _st(parts, roof_key)
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		var a0 := Vector3(-float(a[1]), float(a[3]), float(a[0]))
		var a1 := Vector3(-float(a[2]), float(a[4]), float(a[0]))
		var a2 := Vector3(float(a[2]), float(a[4]), float(a[0]))
		var a3 := Vector3(float(a[1]), float(a[3]), float(a[0]))
		var b0 := Vector3(-float(b[1]), float(b[3]), float(b[0]))
		var b1 := Vector3(-float(b[2]), float(b[4]), float(b[0]))
		var b2 := Vector3(float(b[2]), float(b[4]), float(b[0]))
		var b3 := Vector3(float(b[1]), float(b[3]), float(b[0]))
		_quad(g, a0, b0, b1, a1, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		_quad(g, b3, a3, a2, b2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		_quad(rf, a1, b1, b2, a2, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	for e in [[stations[0], -1.0], [stations[stations.size() - 1], 1.0]]:
		var s: Array = e[0]
		var q0 := Vector3(-float(s[1]), float(s[3]), float(s[0]))
		var q1 := Vector3(-float(s[2]), float(s[4]), float(s[0]))
		var q2 := Vector3(float(s[2]), float(s[4]), float(s[0]))
		var q3 := Vector3(float(s[1]), float(s[3]), float(s[0]))
		if float(e[1]) > 0.0:
			_quad(g, q3, q0, q1, q2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		else:
			_quad(g, q0, q3, q2, q1, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))


func _lamp(parts: Dictionary, b: Dictionary, at: Vector3, size: float, col: Color, light := 0.0) -> void:
	_box(parts, "lamp:" + col.to_html(false), at, Vector3.ONE * size)
	if light > 0.0 and (b["lamps"] as Array).size() < OWN_LIGHTS:
		(b["lamps"] as Array).append([at + Vector3(0, 0.3, 0), Vector3(col.r, col.g, col.b) * light])


func _running_lights(parts: Dictionary, b: Dictionary, k: Dictionary, mast_top: Vector3) -> void:
	var z := float(k["len"]) * 0.18
	var x := float(k["beam"]) * 0.5
	var y := float(k["deck"]) + 0.5
	# Bow +Z, so +X is port (left): red there, green to starboard. Small (1 Dec: they read oversized).
	_lamp(parts, b, Vector3(x, y, z), 0.07, Color(0.95, 0.15, 0.1))     # port, red
	_lamp(parts, b, Vector3(-x, y, z), 0.07, Color(0.15, 0.95, 0.35))   # starboard, green
	_lamp(parts, b, mast_top, 0.09, Color(1.0, 0.96, 0.86))


func _skimmer(parts: Dictionary, b: Dictionary, k: Dictionary) -> void:
	var d := float(k["deck"])
	_cabin(parts, "glass", "paint", [[-2.6, 1.3, 1.0, d, d + 1.45], [0.6, 1.4, 1.05, d, d + 1.55], [2.6, 1.0, 0.45, d, d + 0.8]])
	_box(parts, "dark", Vector3(0, d + 1.62, -1.1), Vector3(1.9, 0.08, 0.3))           # roof bar housing
	_box(parts, "lamp:" + Color(0.95, 0.62, 0.2).to_html(false), Vector3(0, d + 1.67, -1.1), Vector3(1.7, 0.05, 0.16))
	(b["lamps"] as Array).append([Vector3(0, d + 2.2, -1.1), Vector3(0.95, 0.62, 0.2) * 0.9])
	for s in [-1.0, 1.0]:
		_box(parts, "dark", Vector3(s * 0.85, -0.2, -4.9), Vector3(0.55, 0.55, 1.4))   # stern pods
		_box(parts, "lamp:" + Color(0.4, 0.85, 1.0).to_html(false), Vector3(s * 0.85, -0.2, -5.62), Vector3(0.36, 0.36, 0.04))
		_box(parts, "metal", Vector3(s * 1.2, -0.9, 2.6), Vector3(0.1, 1.3, 0.3))         # foil struts
		_box(parts, "metal", Vector3(s * 1.0, -0.9, -3.4), Vector3(0.1, 1.3, 0.3))
	_box(parts, "metal", Vector3(0, -1.55, 2.6), Vector3(2.8, 0.06, 0.6))                # foils
	_box(parts, "metal", Vector3(0, -1.55, -3.4), Vector3(2.4, 0.06, 0.5))
	_box(parts, "paint", Vector3(0, d + 0.15, -4.6), Vector3(2.6, 0.3, 1.2))             # stern bench
	_running_lights(parts, b, k, Vector3(0, d + 2.4, -2.0))
	_box(parts, "metal", Vector3(0, d + 1.95, -2.0), Vector3(0.06, 0.8, 0.06))


func _bargehand(parts: Dictionary, b: Dictionary, k: Dictionary) -> void:
	var d := float(k["deck"])
	var cols := ["8a4b2f", "3d4a52", "6b6a5a", "5a3a32"]
	for row in 5:
		for side in [-1.0, 1.0]:
			var h := 1 + int(abs(hash(row * 7 + int(side))) % 2)
			for lev in h:
				var c: String = cols[(row * 3 + lev + int(side + 1.0)) % cols.size()]
				_box(parts, "box:" + c, Vector3(side * 2.25, d + 1.3 + lev * 2.6, -11.0 + row * 6.3), Vector3(2.4, 2.55, 6.1))
	_box(parts, "paint", Vector3(0, d + 0.6, 15.3), Vector3(8.6, 1.2, 2.0))              # bow coaming
	_box(parts, "dark", Vector3(0, d + 0.45, -16.6), Vector3(7.0, 0.9, 1.6))             # stern machinery
	for s in [-1.0, 1.0]:
		_box(parts, "lamp:" + Color(0.4, 0.85, 1.0).to_html(false), Vector3(s * 2.6, -0.3, -18.05), Vector3(1.4, 0.7, 0.04))
	# Sensor mast: lattice of thin posts, a dome and a slow red light.
	_box(parts, "metal", Vector3(0, d + 5.0, 16.0), Vector3(0.2, 10.0, 0.2))
	_box(parts, "metal", Vector3(0, d + 8.0, 16.0), Vector3(1.6, 0.12, 0.12))
	_box(parts, "dark", Vector3(0, d + 9.2, 16.0), Vector3(0.9, 0.6, 0.9))
	_lamp(parts, b, Vector3(0, d + 10.1, 16.0), 0.3, Color(1.0, 0.15, 0.1), 0.6)
	for s in [-1.0, 1.0]:                                                                 # deck floods on the containers
		_lamp(parts, b, Vector3(s * 4.3, d + 2.6, 13.4), 0.22, Color(1.0, 0.82, 0.55), 0.9)
	_running_lights(parts, b, k, Vector3(0, d + 10.6, 16.0))


func _netwinch(parts: Dictionary, b: Dictionary, k: Dictionary) -> void:
	var d := float(k["deck"])
	# Wheelhouse forward of midships: a box with a band of lit windows, a roof with a mast.
	_box(parts, "paint", Vector3(0, d + 1.0, 2.6), Vector3(3.4, 2.0, 3.6))
	_cabin(parts, "lit_glass", "paint", [[0.8, 1.72, 1.6, d + 2.0, d + 3.0], [4.4, 1.72, 1.5, d + 2.0, d + 2.9]])
	_box(parts, "dark", Vector3(0, d + 3.1, 2.6), Vector3(3.8, 0.16, 4.2))
	_box(parts, "metal", Vector3(0, d + 4.8, 3.6), Vector3(0.14, 3.4, 0.14))
	_box(parts, "metal", Vector3(0, d + 5.8, 3.6), Vector3(2.2, 0.08, 0.08))
	(b["lamps"] as Array).append([Vector3(0, d + 3.0, 4.8), Vector3(1.0, 0.8, 0.5) * 0.5])
	# The stern gantry (an A-frame), its work lamps pointing down at the deck, the net drum.
	for s in [-1.0, 1.0]:
		_box(parts, "paint", Vector3(s * 2.1, d + 2.4, -7.6), Vector3(0.28, 4.8, 0.28))
	_box(parts, "paint", Vector3(0, d + 4.8, -7.6), Vector3(4.5, 0.32, 0.32))
	_lamp(parts, b, Vector3(-1.2, d + 4.55, -7.4), 0.28, Color(1.0, 0.94, 0.82), 1.3)
	_lamp(parts, b, Vector3(1.2, d + 4.55, -7.4), 0.28, Color(1.0, 0.94, 0.82), 1.3)
	_box(parts, "dark", Vector3(0, d + 0.7, -4.2), Vector3(3.2, 1.3, 1.4))              # net drum
	_box(parts, "box:" + "6b6a5a", Vector3(1.3, d + 0.55, -1.0), Vector3(1.2, 1.1, 1.6))  # fish bins
	_box(parts, "box:" + "3d4a52", Vector3(-1.3, d + 0.55, -1.2), Vector3(1.2, 1.1, 1.2))
	for s in [-1.0, 1.0]:                                                                 # outrigger booms, raised
		_box(parts, "metal", Vector3(s * 3.0, d + 4.0, 0.6), Vector3(0.12, 6.4, 0.12))
	_running_lights(parts, b, k, Vector3(0, d + 6.4, 3.6))


func _warden(parts: Dictionary, b: Dictionary, k: Dictionary) -> void:
	var d := float(k["deck"])
	_cabin(parts, "glass", "paint", [[-3.0, 1.45, 1.1, d, d + 1.3], [1.0, 1.5, 1.05, d, d + 1.4], [3.2, 0.9, 0.35, d, d + 0.55]])
	_box(parts, "dark", Vector3(0, d + 1.5, -1.0), Vector3(2.0, 0.12, 0.34))             # light bar
	_box(parts, "lamp:" + Color(0.85, 0.9, 1.0).to_html(false), Vector3(-0.5, d + 1.58, -1.0), Vector3(0.8, 0.06, 0.2))
	_box(parts, "lamp:" + Color(0.25, 0.45, 1.0).to_html(false), Vector3(0.5, d + 1.58, -1.0), Vector3(0.8, 0.06, 0.2))
	(b["lamps"] as Array).append([Vector3(0, d + 2.2, -1.0), Vector3(0.6, 0.66, 0.9) * 0.7])
	_box(parts, "paint", Vector3(0, d + 1.85, -2.2), Vector3(0.9, 0.5, 0.9))             # radar dome base
	_box(parts, "paint", Vector3(0, d + 2.25, -2.2), Vector3(0.7, 0.3, 0.7))
	for s in [-1.0, 1.0]:
		_box(parts, "dark", Vector3(s * 0.95, -0.25, -6.3), Vector3(0.6, 0.6, 1.6))
		_box(parts, "lamp:" + Color(0.4, 0.85, 1.0).to_html(false), Vector3(s * 0.95, -0.25, -7.12), Vector3(0.4, 0.4, 0.04))
		_box(parts, "metal", Vector3(s * 1.3, -1.0, 3.4), Vector3(0.1, 1.4, 0.3))
		_box(parts, "metal", Vector3(s * 1.1, -1.0, -4.6), Vector3(0.1, 1.4, 0.3))
		_box(parts, "dark", Vector3(s * 1.55, d + 0.35, 0.0), Vector3(0.12, 0.5, 8.0))   # fenders
	_box(parts, "metal", Vector3(0, -1.7, 3.4), Vector3(3.0, 0.06, 0.6))
	_box(parts, "metal", Vector3(0, -1.7, -4.6), Vector3(2.6, 0.06, 0.5))
	_running_lights(parts, b, k, Vector3(0, d + 2.9, -2.2))
	_box(parts, "metal", Vector3(0, d + 2.6, -2.2), Vector3(0.06, 0.5, 0.06))


## ZEPHRAN GT: a flat, sharp wedge. A raked faceted screen low over a two-seat cockpit, an engine deck with louvres
## behind it, twin fins and a wing over the transom, a cyan glow line down each flank and red tail bars (the VESPER's
## colours), twin surface drives. Original design.
func _zephran(parts: Dictionary, b: Dictionary, k: Dictionary) -> void:
	var d := float(k["deck"])
	var cyan := Color(0.2, 0.95, 1.0)
	var red := Color(1.0, 0.12, 0.1)
	# The screen: a wedge of smoked glass that runs forward to nothing.
	_cabin(parts, "glass", "dark", [[-1.3, 1.2, 1.0, d, d + 0.62], [0.2, 1.16, 0.84, d, d + 0.56], [1.5, 0.86, 0.34, d, d + 0.28], [2.5, 0.5, 0.05, d, d + 0.02]])
	# A raised foredeck crease (two flat panels meeting in a ridge) from the screen to the bow.
	var st := _st(parts, "paint")
	var ridge := 0.16
	_quad(st, Vector3(-1.05, d + 0.01, 2.5), Vector3(0, d + ridge, 2.5), Vector3(0, d + 0.06, 4.9), Vector3(-0.2, d + 0.01, 4.9),
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_quad(st, Vector3(0, d + ridge, 2.5), Vector3(1.05, d + 0.01, 2.5), Vector3(0.2, d + 0.01, 4.9), Vector3(0, d + 0.06, 4.9),
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# Two bucket seats and a dash.
	for s in [-0.55, 0.55]:
		_box(parts, "dark", Vector3(s, d + 0.22, -1.7), Vector3(0.62, 0.44, 0.7))
		_box(parts, "dark", Vector3(s, d + 0.62, -2.05), Vector3(0.62, 0.7, 0.14))
	_box(parts, "metal", Vector3(0, d + 0.4, -0.75), Vector3(1.9, 0.12, 0.28))
	# Engine deck: a low hump with five louvres across it.
	_box(parts, "paint", Vector3(0, d + 0.17, -3.55), Vector3(2.3, 0.34, 2.2))
	for i in 5:
		_box(parts, "dark", Vector3(0, d + 0.36, -2.75 - float(i) * 0.38), Vector3(1.9, 0.05, 0.16))
	# Fins and the wing over the transom; red tail bars across its trailing edge.
	for s in [-1.0, 1.0]:
		_box(parts, "paint", Vector3(s * 1.05, d + 0.55, -4.75), Vector3(0.1, 0.75, 0.9))
	_box(parts, "dark", Vector3(0, d + 0.95, -4.85), Vector3(2.5, 0.07, 0.62))
	_box(parts, "lamp:" + red.to_html(false), Vector3(0, d + 0.92, -5.17), Vector3(2.2, 0.05, 0.04))
	_box(parts, "lamp:" + red.to_html(false), Vector3(0, d - 0.12, -5.31), Vector3(2.2, 0.06, 0.03))
	(b["lamps"] as Array).append([Vector3(0, d + 0.6, -5.6), Vector3(red.r, red.g, red.b) * 0.5])
	# The glow line down each flank, just under the sheer, and a dark strake at the chine.
	for s in [-1.0, 1.0]:
		for seg in [[-5.0, -1.0, 1.0], [-1.0, 2.6, 1.0], [2.6, 4.0, 0.86]]:
			var z0: float = seg[0]
			var z1: float = seg[1]
			var hw := _half_beam(k, HULLS["zephran"], (z0 + z1) * 0.5) * 0.985
			_box(parts, "lamp:" + cyan.to_html(false), Vector3(s * hw, d - 0.14, (z0 + z1) * 0.5), Vector3(0.03, 0.04, z1 - z0 - 0.1))
	(b["lamps"] as Array).append([Vector3(0, d + 0.2, 0.0), Vector3(cyan.r, cyan.g, cyan.b) * 0.35])
	# Twin surface drives under the transom.
	for s in [-0.6, 0.6]:
		_box(parts, "dark", Vector3(s, -0.1, -5.6), Vector3(0.42, 0.42, 0.8))
		_box(parts, "metal", Vector3(s, -0.32, -6.05), Vector3(0.5, 0.06, 0.3))
	_running_lights(parts, b, k, Vector3(0, d + 1.05, -4.85))


## Half the hull's beam at boat z (metres), from the stations.
func _half_beam(k: Dictionary, stations: Array, z: float) -> float:
	var t := z / float(k["len"]) + 0.5
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var c: Array = stations[i + 1]
		if t >= float(a[0]) and t <= float(c[0]):
			var f := (t - float(a[0])) / maxf(float(c[0]) - float(a[0]), 0.001)
			return float(k["beam"]) * 0.5 * lerpf(float(a[1]), float(c[1]), f)
	return float(k["beam"]) * 0.5


# --- textures --------------------------------------------------------------------------

## Hull paint (64 px, then worn by Hd.gritted): v runs deck edge (0) to keel (0.5) and back up the other side; a
## pale boot stripe at the waterline, dark antifouling below, a thin sheer stripe under the deck edge.
func _hull_tex(paint: Color, stripe: Color) -> Texture2D:
	var key := "hull%s%s" % [paint.to_html(), stripe.to_html()]
	if _tex.has(key):
		return _tex[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var v := float(y) / 63.0
		var dk := absf(v - 0.5) * 2.0          # 1 at the deck edge, 0 at the keel
		for x in 64:
			var c := paint
			if dk < 0.3:
				c = Color(0.16, 0.1, 0.09)          # antifouling under the water
			elif dk < 0.36:
				c = Color(0.55, 0.53, 0.48)         # boot stripe
			elif dk > 0.88 and dk < 0.93:
				c = stripe
			c = c.darkened(rng.randf() * 0.06)
			img.set_pixel(x, y, c)
	var t: Texture2D = Tex._finish(img)
	if Tex.Hd.size() > 0:
		t = Tex.Hd.gritted(t, "paint")
	_tex[key] = t
	return t


func _plain(col: Color, profile: String) -> Texture2D:
	var key := "plain%s%s" % [col.to_html(), profile]
	if _tex.has(key):
		return _tex[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var c := col.darkened(rng.randf() * 0.07)
			if profile == "deck" and (x % 8 == 0):
				c = c.darkened(0.25)                 # plank or plate seams
			img.set_pixel(x, y, c)
	var t: Texture2D = Tex._finish(img)
	if profile != "" and Tex.Hd.size() > 0:
		t = Tex.Hd.gritted(t, "ground" if profile == "deck" else profile)
	_tex[key] = t
	return t


## Smoked glass; `lit` adds a band of warm lit panes (alpha 0 = self-lit).
func _glass(lit := false) -> Texture2D:
	var key := "glass%s" % lit
	if _tex.has(key):
		return _tex[key]
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 64:
			var c := Color(0.06, 0.08, 0.1).lerp(Color(0.16, 0.2, 0.24), float(31 - y) / 31.0 * 0.6)
			if x % 16 == 0:
				c = Color(0.05, 0.05, 0.05)          # mullions
			elif lit and y > 6 and y < 24:
				c = Color(0.72, 0.56, 0.36, 0.0)      # warm cabin light, self-lit
			img.set_pixel(x, y, c)
	var t: Texture2D = Tex._finish(img)
	_tex[key] = t
	return t
