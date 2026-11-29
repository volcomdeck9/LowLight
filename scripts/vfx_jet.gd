extends Node3D
## Engine exhaust for the aircraft (part of vfx.gd's "vehicle" effect). Each nozzle in a recipe's
## `engines` ([x, y, z, radius], pointing back along -z) gets a plume: an outer flame in the craft's
## glow colour, a white-hot inner core and a flare disc at the nozzle (shaders/vfx_flame.gdshader).
## In HOVER the main engines idle as short blue jets; in JET the plume grows with speed, shrinks
## under the airbrake, and on boost kicks out long (with a springy overshoot) with shock diamonds
## and a violet fringe; disabled (DOWN) it sputters. Lift fans blow a short plume down while they
## are folded flat in the air. Parked and folded, nothing is drawn. Reads car.gd and flight.gd
## state only; changes nothing about the flying.

const FLAME := preload("res://shaders/vfx_flame.gdshader")

const SIDES := 10
const RINGS := 10
const HOT := Color(1.0, 0.95, 0.85)
const FRINGE := Color(0.45, 0.3, 1.0)
const FAN := Color(0.3, 0.85, 1.0)
const NEAR := 260.0           # m: craft further from the camera than this draw no exhaust

# Main engine plume length in m: idle, plus this at full power, plus this on boost.
const IDLE_LENGTH := 0.45
const POWER_LENGTH := 2.4
const BOOST_LENGTH := 3.6
const SPRING := 140.0         # the plume's length chases its target on a spring...
const DAMP := 13.0            # ...lightly damped, so lighting the boost overshoots
const CORE_SHARE := 0.32      # the hot core's length as a share of the plume's
const FAN_LENGTH := 1.4       # m of downwash plume from a lift fan at full lift

var w
var tube: ArrayMesh
var quad: QuadMesh
var craft := {}               # car -> {"engines": [...], "fans": [...], "len": m, "vel": m/s, "boost": 0..1}
var clock := 0.0
var _seed := 0.0


func setup(world) -> void:
	w = world
	tube = _tube()
	quad = QuadMesh.new()
	quad.size = Vector2.ONE
	for car in w.cars:
		if car.flyer:
			_fit(car)


## Hides or shows every plume (vfx.gd set_enabled "vehicle").
func set_on(on: bool) -> void:
	visible = on


func tick(delta: float, eye: Vector3) -> void:
	clock += delta
	for car in craft:
		var c: Dictionary = craft[car]
		var near: bool = car.global_position.distance_to(eye) < NEAR
		var parked: bool = car.fold > 0.5 and car.driver == null
		if not near or parked:
			_show(c, false)
			continue
		_show(c, true)
		_engines(car, c, delta)
		_fans(car, c)


# --- per frame ------------------------------------------------------------------------------

func _engines(car, c: Dictionary, delta: float) -> void:
	var jet = car.jet
	var power := 0.0
	var boost := 0.0
	var strength := 1.0
	if jet != null and jet.mode == "jet":
		var lo: float = jet.tune["min"]
		var hi: float = jet.tune["max"]
		power = clampf((jet.speed - lo) / maxf(hi - lo, 1.0), 0.0, 1.0) * (1.0 - 0.7 * jet.brake)
		power = maxf(power, 0.25)
		boost = 1.0 if jet.boosting else 0.0
	elif jet != null and jet.mode == "down":
		# Dying engines: they catch and cut out a few times a second.
		var catch := fmod(clock * 5.0 + _hash(car.get_instance_id()), 1.0) < 0.35
		power = 0.3 if catch else 0.0
		strength = 0.8 if catch else 0.0
	elif car.fold < 0.5:
		power = 0.08 + 0.3 * clampf(absf(car.speed) / maxf(car.max_speed, 1.0), 0.0, 1.0)
	else:
		power = 0.0                   # rolling on the pods: a pilot light
		strength = 0.5
	c["boost"] = move_toward(c["boost"], boost, delta * (6.0 if boost > c["boost"] else 2.5))
	var b: float = c["boost"]
	var target := IDLE_LENGTH + POWER_LENGTH * power + BOOST_LENGTH * b
	if strength <= 0.0:
		target = 0.05
	# Fixed small steps, so a long frame cannot make the spring blow up.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var h := minf(left, 1.0 / 120.0)
		left -= h
		c["vel"] += (SPRING * (target - float(c["len"])) - DAMP * float(c["vel"])) * h
		c["len"] = clampf(float(c["len"]) + float(c["vel"]) * h, 0.05, IDLE_LENGTH + POWER_LENGTH + BOOST_LENGTH * 1.4)
	var length: float = c["len"]
	var swell := 1.0 + 0.12 * power + 0.45 * b
	for e in c["engines"]:
		var r: float = e["radius"]
		var wobble := 1.0 + 0.06 * sin(clock * 37.0 + float(e["seed"]))
		e["outer"].scale = Vector3(r * swell, r * swell, length * wobble)
		e["core"].scale = Vector3(r * 0.45, r * 0.45, length * CORE_SHARE * (1.0 + 0.6 * b))
		e["flare"].scale = Vector3.ONE * r * (3.0 + 2.5 * power + 3.0 * b)
		for m in [e["outer_mat"], e["core_mat"], e["flare_mat"]]:
			m.set_shader_parameter("power", power)
			m.set_shader_parameter("boost", b)
			m.set_shader_parameter("strength", strength)


func _fans(car, c: Dictionary) -> void:
	var out := clampf(1.0 - car.fold * 2.0, 0.0, 1.0)            # only while folded flat
	var lift := clampf(0.45 + car.vy * 0.06, 0.15, 1.0)
	if car.jet != null and car.jet.mode != "hover":
		lift = 0.25                                             # wings and engine carry it in JET
	for f in c["fans"]:
		var node: Node3D = f["node"]
		node.visible = out > 0.05
		if not node.visible:
			continue
		var r: float = f["radius"]
		node.scale = Vector3(r * 0.75, r * 0.75, maxf(0.05, FAN_LENGTH * lift * out))
		f["mat"].set_shader_parameter("power", lift * 0.6)
		f["mat"].set_shader_parameter("strength", 1.1 * out)


func _show(c: Dictionary, on: bool) -> void:
	if c["shown"] == on:
		return
	c["shown"] = on
	for e in c["engines"]:
		for k in ["outer", "core", "flare"]:
			e[k].visible = on
	for f in c["fans"]:
		f["node"].visible = on


# --- building -------------------------------------------------------------------------------

func _fit(car) -> void:
	var glow: Color = car.spec["glow"]
	var c := {"engines": [], "fans": [], "len": IDLE_LENGTH, "vel": 0.0, "boost": 0.0, "shown": true}
	for spec in car.spec.get("engines", []):
		var at := Vector3(spec[0], spec[1], spec[2])
		var e := {"radius": float(spec[3]), "seed": _next_seed()}
		e["outer_mat"] = _mat(glow, HOT, e["seed"], false)
		e["core_mat"] = _mat(glow.lerp(HOT, 0.75), Color.WHITE, e["seed"] + 3.0, false)
		e["flare_mat"] = _mat(glow, HOT, e["seed"], true)
		e["outer"] = _piece(car.shell, tube, e["outer_mat"], at, PI)
		e["core"] = _piece(car.shell, tube, e["core_mat"], at, PI)
		e["flare"] = _piece(car.shell, quad, e["flare_mat"], at - Vector3(0, 0, 0.02), 0.0)
		c["engines"].append(e)
	for pivot in car.pods:
		var r: float = pivot.get_child(0).get_meta("radius")
		var mat := _mat(FAN, HOT, _next_seed(), false)
		var node := MeshInstance3D.new()
		node.mesh = tube
		node.material_override = mat
		node.position = Vector3(0.0, -0.14, 0.0)
		node.rotation.x = PI / 2.0            # the tube's +z points down out of the fan face
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(node)
		c["fans"].append({"node": node, "mat": mat, "radius": r})
	craft[car] = c


func _piece(parent: Node3D, mesh: Mesh, mat: ShaderMaterial, at: Vector3, turn: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = turn                      # the tube runs along +z; PI points it out of the back
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _mat(colour: Color, hot: Color, seed: float, flare: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLAME
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("hot", hot)
	m.set_shader_parameter("fringe", FRINGE)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("flare", flare)
	m.set_shader_parameter("fog_color", w.FOG)
	return m


## A unit plume: a tube from radius 1 at z = 0 (the nozzle) swelling a little, then tapering
## to a point at z = 1. uv.x runs round it, uv.y along it.
func _tube() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in RINGS + 1:
		var t := float(i) / float(RINGS)
		var r := pow(1.0 - t, 0.6) * (1.0 + 0.35 * sin(PI * minf(t * 1.6, 1.0)))
		var row: Array = []
		for j in SIDES + 1:
			var a := TAU * float(j) / float(SIDES)
			row.append([Vector3(cos(a) * r, sin(a) * r, t), Vector3(cos(a), sin(a), 0.3).normalized(), Vector2(float(j) / float(SIDES), t)])
		rows.append(row)
	for i in RINGS:
		for j in SIDES:
			for v in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	return st.commit()


func _next_seed() -> float:
	_seed += 1.0
	return _seed * 7.3


func _hash(n: int) -> float:
	return fposmod(sin(float(n) * 12.9898) * 43758.5453, 1.0)
