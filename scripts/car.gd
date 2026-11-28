extends CharacterBody3D
## Drivable car: an original low, wide, red mid-engined wedge in the spirit of
## 1990s supercars. Built from code (no model file). The nose points along +Z.
## The player gets in with E (see player.gd), drives with WASD, brakes with
## Space and gets out with E. The camera follows from behind while driving.

const Tex := preload("res://scripts/textures.gd")

const MAX_SPEED := 24.0   # m/s, about 86 km/h
const REVERSE_SPEED := 7.0
const ACCEL := 10.0
const BRAKE := 22.0
const COAST := 3.0
const TURN := 1.9         # radians per second at full lock
const GRAVITY := 18.0
const WHEEL_RADIUS := 0.31
const HALF_WIDTH := 0.98
const CAM_OFFSET := Vector3(0.0, 2.2, -6.0)

var world
var speed := 0.0
var driver: Node3D = null
var cam: Camera3D
var spinners: Array[Node3D] = []
var front_pivots: Array[Node3D] = []


func build(w, rng: RandomNumberGenerator) -> void:
	world = w
	var paint: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.86, 0.05, 0.07), 0.02))
	var glass: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.05, 0.07, 0.12), 0.02))
	var trim: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.07, 0.07, 0.08), 0.02))
	var tyre: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.05, 0.05, 0.06), 0.03))
	var alloy: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.7, 0.7, 0.75), 0.04))
	var lamp: ShaderMaterial = w.mat(Tex.noise(rng, Color(1.0, 0.95, 0.75), 0.0), Vector2.ONE, Color.WHITE, 1.0)
	var tail: ShaderMaterial = w.mat(Tex.noise(rng, Color(1.0, 0.1, 0.08), 0.0), Vector2.ONE, Color.WHITE, 1.0)
	var amber: ShaderMaterial = w.mat(Tex.noise(rng, Color(1.0, 0.6, 0.1), 0.0), Vector2.ONE, Color.WHITE, 1.0)
	var plate: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.8, 0.8, 0.75), 0.03))
	for m in [paint, glass, trim, tyre, alloy]:
		# Lift the base light a little so the car reads on a dark street.
		m.set_shader_parameter("ambient", Vector3(0.45, 0.42, 0.52))

	# Body: cross-sections lofted from nose to tail. Each station is
	# [z, half width, floor, shoulder height, top height]. The nose is low and
	# narrow, the body widens over the rear wheels and ends in a raised tail lip.
	_loft([
		[2.25, 0.70, 0.22, 0.32, 0.36],
		[2.00, 0.86, 0.17, 0.42, 0.48],
		[1.38, 0.94, 0.17, 0.64, 0.69],
		[0.90, 0.93, 0.17, 0.63, 0.68],
		[0.00, 0.94, 0.17, 0.64, 0.69],
		[-0.80, 0.97, 0.17, 0.67, 0.72],
		[-1.32, 1.00, 0.17, 0.70, 0.75],
		[-2.00, 0.98, 0.20, 0.71, 0.77],
		[-2.22, 0.93, 0.28, 0.70, 0.80],
	], paint)

	# Glasshouse: raked windscreen, short roof, long sloping rear glass,
	# framed by body-coloured pillars and sail panels.
	_prism(PackedVector2Array([
		Vector2(-1.55, 0.74), Vector2(0.92, 0.67), Vector2(0.2, 1.13), Vector2(-0.6, 1.13),
	]), 0.68, glass)
	w.box(Vector3(0.0, 1.14, -0.2), Vector3(1.32, 0.03, 0.84), paint, false, self)
	for s in [-1.0, 1.0]:
		_prism(PackedVector2Array([
			Vector2(0.9, 0.67), Vector2(0.99, 0.67), Vector2(0.27, 1.15), Vector2(0.18, 1.15),
		]), 0.03, paint, 0.67 * s)
		_prism(PackedVector2Array([
			Vector2(-0.58, 1.15), Vector2(-1.62, 0.75), Vector2(-0.58, 0.75),
		]), 0.03, paint, 0.67 * s)

	for s in [-1.0, 1.0]:
		w.box(Vector3(0.9 * s, 0.82, 0.5), Vector3(0.16, 0.09, 0.1), paint, false, self)      # mirrors
		w.box(Vector3(0.5 * s, 0.5, 1.95), Vector3(0.34, 0.03, 0.2), lamp, false, self)       # headlamps
		w.box(Vector3(0.55 * s, 0.29, 2.255), Vector3(0.2, 0.05, 0.03), amber, false, self)   # front indicators
		w.box(Vector3(0.965 * s, 0.45, -0.55), Vector3(0.03, 0.2, 0.6), trim, false, self)    # side intake
		w.box(Vector3(0.95 * s, 0.2, 0.0), Vector3(0.02, 0.06, 2.2), trim, false, self)       # sill
		for z in [0.55, -0.22]:
			w.box(Vector3(0.945 * s, 0.42, z), Vector3(0.012, 0.42, 0.02), trim, false, self)  # door shut lines
		w.box(Vector3(0.6 * s, 0.6, -2.235), Vector3(0.5, 0.12, 0.03), tail, false, self)     # tail lamps
		w.box(Vector3(0.88 * s, 0.6, -2.235), Vector3(0.08, 0.12, 0.03), amber, false, self)  # rear indicators
		w.box(Vector3(0.3 * s, 0.3, -2.24), Vector3(0.14, 0.09, 0.06), alloy, false, self)    # exhausts
	w.box(Vector3(0.0, 0.26, 2.255), Vector3(0.9, 0.07, 0.03), trim, false, self)            # front intake
	w.box(Vector3(0.0, 0.82, -2.2), Vector3(1.8, 0.04, 0.12), paint, false, self)            # tail lip
	w.box(Vector3(0.0, 0.6, -2.232), Vector3(0.62, 0.12, 0.02), trim, false, self)           # panel between lamps
	w.box(Vector3(0.0, 0.31, -2.225), Vector3(1.5, 0.1, 0.02), trim, false, self)            # rear valance
	w.box(Vector3(0.0, 0.43, -2.238), Vector3(0.42, 0.1, 0.02), plate, false, self)          # number plate
	for i in 4:  # engine cover louvres
		w.box(Vector3(0.0, 0.775, -1.62 - 0.1 * float(i)), Vector3(1.3, 0.02, 0.05), trim, false, self)

	for axle in [[1.38, 0.84, 0.944], [-1.32, 0.9, 1.004]]:  # [z, wheel x, arch x]
		for s in [-1.0, 1.0]:
			var arch := Node3D.new()
			arch.position = Vector3(axle[2] * s, WHEEL_RADIUS, axle[0])
			add_child(arch)
			_wheel_part(arch, WHEEL_RADIUS + 0.035, 0.02, 12, trim)  # dark disc that reads as the wheel arch
			var pivot := Node3D.new()
			pivot.position = Vector3(axle[1] * s, WHEEL_RADIUS, axle[0])
			add_child(pivot)
			var spin := Node3D.new()
			pivot.add_child(spin)
			_wheel_part(spin, WHEEL_RADIUS, 0.26, 12, tyre)
			_wheel_part(spin, 0.2, 0.28, 5, alloy)  # five-sided hub reads as a star alloy
			spinners.append(spin)
			if axle[0] > 0.0:
				front_pivots.append(pivot)

	var shape := BoxShape3D.new()
	shape.size = Vector3(HALF_WIDTH * 2.0, 1.0, 4.4)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.5
	add_child(cs)

	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 65.0
	cam.near = 0.05
	cam.far = 120.0
	add_child(cam)

	set_meta("prompt", func() -> String: return "E: Drive")
	set_meta("action", func() -> void: world.player.enter_vehicle(self))


func _wheel_part(parent: Node3D, radius: float, width: float, sides: int, material: ShaderMaterial) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = sides
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.rotation.z = PI / 2.0  # lay the cylinder on its side, axle along X
	parent.add_child(mi)


## Skins a row of cross-sections into one body mesh and caps both ends.
func _loft(stations: Array, material: ShaderMaterial) -> void:
	var rings: Array = []
	for st in stations:
		var w: float = st[1]
		var b: float = st[2]
		var sh: float = st[3]
		var t: float = st[4]
		var ring := PackedVector3Array()
		for p in [Vector2(0.9 * w, b), Vector2(w, b + 0.1), Vector2(w, sh), Vector2(0.86 * w, t), Vector2(0.0, t + 0.02),
				Vector2(-0.86 * w, t), Vector2(-w, sh), Vector2(-w, b + 0.1), Vector2(-0.9 * w, b)]:
			ring.append(Vector3(p.x, p.y, st[0]))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		for j in r0.size():
			var k := (j + 1) % r0.size()
			_tri(tool, r0[j], r1[j], r1[k])
			_tri(tool, r0[j], r1[k], r0[k])
	for ring in [rings[0], rings[rings.size() - 1]]:
		var flat := PackedVector2Array()
		for v in ring:
			flat.append(Vector2(v.x, v.y))
		var tris := Geometry2D.triangulate_polygon(flat)
		for i in range(0, tris.size(), 3):
			_tri(tool, ring[tris[i]], ring[tris[i + 1]], ring[tris[i + 2]])
	var mi := MeshInstance3D.new()
	mi.mesh = tool.commit()
	mi.material_override = material
	add_child(mi)


## Extrudes a side profile (z, y points) across a width centred on x = centre.
func _prism(profile: PackedVector2Array, half_width: float, material: ShaderMaterial, centre := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := centre - half_width
	var hi := centre + half_width
	var tris := Geometry2D.triangulate_polygon(profile)
	for x in [lo, hi]:
		for i in range(0, tris.size(), 3):
			_tri(st, _at(profile[tris[i]], x), _at(profile[tris[i + 1]], x), _at(profile[tris[i + 2]], x))
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		_tri(st, _at(a, lo), _at(b, lo), _at(b, hi))
		_tri(st, _at(a, lo), _at(b, hi), _at(a, hi))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	add_child(mi)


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

func enter(who: Node3D) -> void:
	driver = who
	cam.global_position = global_transform * CAM_OFFSET
	_aim_camera()
	cam.current = true


func leave() -> void:
	driver = null


## A clear spot beside the car for the driver to step out to.
func exit_point() -> Vector3:
	var from := global_position + Vector3(0.0, 0.9, 0.0)
	var space := get_world_3d().direct_space_state
	for side in [1.0, -1.0]:
		var to := global_transform * Vector3(1.75 * side, 0.9, 0.0)
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = [get_rid()]
		if space.intersect_ray(query).is_empty():
			return Vector3(to.x, global_position.y + 0.1, to.z)
	return global_transform * Vector3(0.0, 0.1, -3.2)  # boxed in on both sides: out the back


func kmh() -> int:
	return int(absf(speed) * 3.6)


func _physics_process(delta: float) -> void:
	if Game.paused:
		return
	var throttle := 0.0
	var steer := 0.0
	var handbrake := false
	if driver != null:
		throttle = Input.get_axis("move_back", "move_forward")
		steer = Input.get_axis("move_right", "move_left")
		handbrake = Input.is_action_pressed("jump")

	if throttle > 0.0:
		speed += (ACCEL if speed >= 0.0 else BRAKE) * delta
	elif throttle < 0.0:
		speed -= (BRAKE if speed > 0.0 else ACCEL * 0.6) * delta
	else:
		speed = move_toward(speed, 0.0, COAST * delta)
	if handbrake:
		speed = move_toward(speed, 0.0, BRAKE * 1.5 * delta)
	speed = clampf(speed, -REVERSE_SPEED, MAX_SPEED)

	# Steering needs some speed to bite, and reverses when backing up.
	var grip := clampf(absf(speed) / 6.0, 0.0, 1.0)
	rotate_y(steer * TURN * grip * signf(speed) * delta)

	var forward := global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	var actual := Vector3(velocity.x, 0.0, velocity.z).dot(forward)
	if absf(actual) < absf(speed):
		speed = lerpf(speed, actual, 0.5)  # scraping or hitting a wall costs speed

	for spin in spinners:
		spin.rotate_x(speed * delta / WHEEL_RADIUS)
	for pivot in front_pivots:
		pivot.rotation.y = lerpf(pivot.rotation.y, steer * 0.45, minf(1.0, 10.0 * delta))

	if driver != null:
		_follow_camera(delta)


func _follow_camera(delta: float) -> void:
	var focus := global_position + Vector3(0.0, 1.0, 0.0)
	var want := global_transform * CAM_OFFSET
	# Pull the camera in if a building is between it and the car.
	var query := PhysicsRayQueryParameters3D.create(focus, want)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		want = focus.lerp(hit.position, 0.85)
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-8.0 * delta))
	_aim_camera()


func _aim_camera() -> void:
	var target := global_position + Vector3(0.0, 1.0, 0.0) + global_transform.basis.z * 2.0
	if not cam.global_position.is_equal_approx(target):
		cam.look_at(target, Vector3.UP)
