extends CharacterBody3D
## Drivable car: an original low, wide, red mid-engined supercar with a glass
## teardrop canopy. Built from code (no model file): the body and canopy are
## smooth skins over interpolated cross-sections, textured by textures.gd.
## The nose points along +Z.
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
const HALF_WIDTH := 1.0
const CAM_OFFSET := Vector3(0.0, 2.2, -6.0)
const NOSE_Z := 2.30
const LENGTH := 4.55
const CANOPY_POINTS := 13

## Body stations, nose to tail: [z, half width, floor, shoulder height, top height].
## Low narrow nose, a crest over the front wheels, a pinched waist, wide rear
## haunches and a raised tail.
const BODY := [
	[2.30, 0.55, 0.24, 0.28, 0.30],
	[2.10, 0.80, 0.17, 0.36, 0.40],
	[1.75, 0.92, 0.16, 0.50, 0.55],
	[1.38, 0.97, 0.16, 0.63, 0.68],
	[0.95, 0.94, 0.16, 0.62, 0.67],
	[0.20, 0.93, 0.16, 0.63, 0.68],
	[-0.60, 0.97, 0.16, 0.67, 0.72],
	[-1.32, 1.03, 0.16, 0.72, 0.77],
	[-1.90, 1.00, 0.19, 0.73, 0.79],
	[-2.25, 0.94, 0.30, 0.71, 0.81],
]
## Canopy stations: [z, half width, base height, top height].
const CANOPY := [
	[1.05, 0.50, 0.66, 0.67],
	[0.70, 0.62, 0.66, 0.86],
	[0.20, 0.68, 0.67, 1.06],
	[-0.30, 0.68, 0.69, 1.10],
	[-0.90, 0.62, 0.72, 0.98],
	[-1.50, 0.48, 0.74, 0.82],
	[-1.85, 0.30, 0.76, 0.775],
]

var world
var speed := 0.0
var driver: Node3D = null
var cam: Camera3D
var spinners: Array[Node3D] = []
var front_pivots: Array[Node3D] = []


func build(w, rng: RandomNumberGenerator) -> void:
	world = w
	var red := Color(0.86, 0.05, 0.07)
	var skin: ShaderMaterial = w.mat(Tex.car_skin(rng, red, [13, 51], LENGTH / 64.0))
	var paint: ShaderMaterial = w.mat(Tex.noise(rng, red, 0.02))
	var glass: ShaderMaterial = w.mat(Tex.car_glass(rng))
	var tail_panel: ShaderMaterial = w.mat(Tex.car_tail(rng))
	var wheel: ShaderMaterial = w.mat(Tex.car_wheel(rng))
	var trim: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.07, 0.07, 0.08), 0.02))
	var alloy: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.7, 0.7, 0.75), 0.04))
	var lamp: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.9, 0.97, 1.0), 0.0), Vector2.ONE, Color.WHITE, 1.0)
	var tail: ShaderMaterial = w.mat(Tex.noise(rng, Color(1.0, 0.1, 0.08), 0.0), Vector2.ONE, Color.WHITE, 1.0)
	var glow: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.2, 0.95, 1.0), 0.0), Vector2.ONE, Color.WHITE, 1.0)
	for m in [skin, paint, glass, tail_panel, wheel, trim, alloy]:
		# Lift the base light a little so the car reads on a dark street.
		m.set_shader_parameter("ambient", Vector3(0.45, 0.42, 0.52))

	# Body: a smooth skin over interpolated cross-sections.
	var grid: Array = []
	var uvs: Array = []
	for st in _smooth(BODY, 3):
		var half := _half_ring(st[1], st[2], st[3], st[4])
		var last := half.size() - 1
		var u := _texel((NOSE_Z - float(st[0])) / LENGTH)
		var ring := PackedVector3Array()
		var ring_uv := PackedVector2Array()
		for j in half.size():                    # right side, floor to roof
			ring.append(Vector3(half[j].x, half[j].y, st[0]))
			ring_uv.append(Vector2(u, _texel(float(j) / float(last))))
		for j in range(last - 1, 0, -1):          # left side, roof back to floor
			ring.append(Vector3(-half[j].x, half[j].y, st[0]))
			ring_uv.append(Vector2(u, _texel(float(j) / float(last))))
		grid.append(ring)
		uvs.append(ring_uv)
	_skin_mesh(grid, uvs, true, 0.45, skin)
	_cap(grid[0], Vector3(0, 0, 1), trim)
	_cap(grid[grid.size() - 1], Vector3(0, 0, -1), tail_panel)

	# Canopy: one teardrop of glass from the bonnet to the engine cover.
	grid = []
	uvs = []
	var canopy := _smooth(CANOPY, 3)
	for i in canopy.size():
		var st: Array = canopy[i]
		var ring := PackedVector3Array()
		var ring_uv := PackedVector2Array()
		for j in CANOPY_POINTS:
			var angle := PI * (1.0 - float(j) / float(CANOPY_POINTS - 1))
			ring.append(Vector3(st[1] * cos(angle), st[2] + (st[3] - st[2]) * sin(angle), st[0]))
			ring_uv.append(Vector2(_texel(float(i) / float(canopy.size() - 1)), _texel(float(j) / float(CANOPY_POINTS - 1))))
		grid.append(ring)
		uvs.append(ring_uv)
	_skin_mesh(grid, uvs, false, 0.6, glass)

	# Aero and lights.
	w.box(Vector3(0.0, 1.03, -2.05), Vector3(1.72, 0.035, 0.3), paint, false, self)          # wing blade
	w.box(Vector3(0.0, 0.2, 2.18), Vector3(1.5, 0.03, 0.34), trim, false, self)              # front splitter
	w.box(Vector3(0.0, 0.66, -2.265), Vector3(1.72, 0.035, 0.03), tail, false, self)         # rear light bar
	for s in [-1.0, 1.0]:
		w.box(Vector3(0.86 * s, 0.99, -2.05), Vector3(0.03, 0.17, 0.36), paint, false, self)  # wing end plates
		_prism(PackedVector2Array([
			Vector2(-1.72, 0.76), Vector2(-1.94, 0.76), Vector2(-2.12, 1.02), Vector2(-2.0, 1.02),
		]), 0.025, paint, 0.46 * s)                                                           # swept wing pylons
		w.box(Vector3(0.8 * s, 0.85, 0.58), Vector3(0.22, 0.045, 0.09), paint, false, self)   # mirror blades
		w.box(Vector3(0.42 * s, 0.437, 2.08), Vector3(0.5, 0.02, 0.05), lamp, false, self)    # front light strips
		w.box(Vector3(0.9 * s, 0.13, 0.0), Vector3(0.04, 0.02, 2.6), glow, false, self)       # underglow
		w.box(Vector3(0.25 * s, 0.42, -2.27), Vector3(0.16, 0.08, 0.05), alloy, false, self)  # exhausts
	for i in 5:
		w.box(Vector3(-0.6 + 0.3 * float(i), 0.3, -2.18), Vector3(0.03, 0.09, 0.26), trim, false, self)  # diffuser fins

	for axle in [[1.38, 0.855], [-1.32, 0.915]]:  # [z, wheel x]
		for s in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(axle[1] * s, WHEEL_RADIUS, axle[0])
			add_child(pivot)
			var spin := Node3D.new()
			pivot.add_child(spin)
			var mesh := CylinderMesh.new()
			mesh.top_radius = WHEEL_RADIUS
			mesh.bottom_radius = WHEEL_RADIUS
			mesh.height = 0.26
			mesh.radial_segments = 20
			mesh.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = wheel
			mi.rotation.z = PI / 2.0  # lay the cylinder on its side, axle along X
			spin.add_child(mi)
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


# --- mesh building -------------------------------------------------------------

## Centre of a texel, so 0 and 1 do not wrap round to the opposite edge.
func _texel(t: float) -> float:
	return (0.5 + clampf(t, 0.0, 1.0) * 63.0) / 64.0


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
func _half_ring(w: float, floor_y: float, shoulder: float, top: float) -> PackedVector2Array:
	var h := shoulder - floor_y
	var key := [
		Vector2(0.0, floor_y), Vector2(0.80 * w, floor_y), Vector2(0.97 * w, floor_y + 0.12 * h),
		Vector2(w, floor_y + 0.33 * h), Vector2(w, floor_y + 0.80 * h), Vector2(0.95 * w, shoulder),
		Vector2(0.80 * w, top), Vector2(0.45 * w, top + 0.025), Vector2(0.0, top + 0.035),
	]
	var out := PackedVector2Array([key[0]])
	for i in key.size() - 1:
		out.append(key[i].lerp(key[i + 1], 0.25))
		out.append(key[i].lerp(key[i + 1], 0.75))
	out.append(key[key.size() - 1])
	return out


## Builds a smooth-shaded surface over a grid of points: grid[row][column].
## `closed` joins the last column back to the first. Triangles are wound and
## normals pointed away from the line y = axis_y running along the car.
func _skin_mesh(grid: Array, uvs: Array, closed: bool, axis_y: float, material: ShaderMaterial) -> void:
	var rows := grid.size()
	var cols: int = grid[0].size()
	var normals: Array = []
	for i in rows:
		var row := PackedVector3Array()
		row.resize(cols)
		normals.append(row)
	var tris: Array = []
	for i in rows - 1:
		for j in (cols if closed else cols - 1):
			var k := (j + 1) % cols
			for t in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, k)], [Vector2i(i, j), Vector2i(i + 1, k), Vector2i(i, k)]]:
				var a: Vector3 = grid[t[0].x][t[0].y]
				var b: Vector3 = grid[t[1].x][t[1].y]
				var c: Vector3 = grid[t[2].x][t[2].y]
				var n := (b - a).cross(c - a)
				if n.length_squared() < 1e-12:
					continue
				var mid := (a + b + c) / 3.0
				var outward := n.dot(mid - Vector3(0.0, axis_y, mid.z)) > 0.0
				if not outward:
					n = -n
				for v in t:
					normals[v.x][v.y] += n
				# Front faces are clockwise seen from outside.
				tris.append([t[0], t[2], t[1]] if outward else t)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		for v in t:
			st.set_normal(normals[v.x][v.y].normalized())
			st.set_uv(uvs[v.x][v.y])
			st.add_vertex(grid[v.x][v.y])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	add_child(mi)


## Flat end cap over a ring of points, textured edge to edge.
func _cap(ring: PackedVector3Array, facing: Vector3, material: ShaderMaterial) -> void:
	var flat := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in ring:
		flat.append(Vector2(v.x, v.y))
		lo = lo.min(Vector2(v.x, v.y))
		hi = hi.max(Vector2(v.x, v.y))
	var idx := Geometry2D.triangulate_polygon(flat)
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
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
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
