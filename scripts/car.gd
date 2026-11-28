extends CharacterBody3D
## A drivable vehicle, built from a recipe in vehicles.gd (no model files).
## The body and canopy are smooth skins over interpolated cross-sections,
## textured by textures.gd, with shared neon trim. The nose points along +Z.
## The player gets in with E (see player.gd), drives with WASD, brakes with
## Space and gets out with E. The camera follows from behind while driving.

const Tex := preload("res://scripts/textures.gd")

const REVERSE_SPEED := 7.0
const BRAKE := 22.0
const COAST := 3.0
const GRAVITY := 18.0
const CANOPY_POINTS := 13

var world
var spec := {}
var title := ""
var max_speed := 20.0
var accel := 8.0
var turn := 1.8
var lean := 0.0           # how far the body rolls into a turn (motorcycles)
var half_width := 1.0
var cam_offset := Vector3(0.0, 2.2, -6.0)

var speed := 0.0
var driver: Node3D = null
var cam: Camera3D
var shell: Node3D          # holds every visible part, so the body can lean
var spinners: Array[Node3D] = []
var front_pivots: Array[Node3D] = []

var _nose_z := 0.0
var _length := 1.0
var _top_ratio := 0.8


func build(w, rng: RandomNumberGenerator, recipe: Dictionary) -> void:
	world = w
	spec = recipe
	title = spec["name"]
	max_speed = spec["max_speed"]
	accel = spec["accel"]
	turn = spec["turn"]
	lean = spec.get("lean", 0.0)
	_top_ratio = spec.get("top_ratio", 0.8)

	var body: Array = spec["body"]
	var canopy: Array = spec["canopy"]
	var wheels: Array = spec["wheels"]
	var nose: Array = body[0]
	var tail_st: Array = body[body.size() - 1]
	var mid: Array = body[body.size() / 2]
	_nose_z = nose[0]
	_length = float(nose[0]) - float(tail_st[0])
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
	var skin: ShaderMaterial = w.mat(Tex.car_skin(rng, colour, skin_opts))
	var glass: ShaderMaterial = w.mat(Tex.car_glass(rng))
	var tail_panel: ShaderMaterial = w.mat(Tex.car_tail(rng))
	var wheel_mat: ShaderMaterial = w.mat(Tex.car_wheel(rng, glow_colour))
	for m in [skin, glass, tail_panel, wheel_mat, mats["paint"], mats["trim"], mats["alloy"]]:
		# Lift the base light a little so the vehicle reads on a dark street.
		m.set_shader_parameter("ambient", Vector3(0.45, 0.42, 0.52))

	# Body skin.
	var grid: Array = []
	var uvs: Array = []
	for st in _smooth(body, 3):
		var half := _half_ring(st[1], st[2], st[3], st[4])
		var last := half.size() - 1
		var u := _texel((_nose_z - float(st[0])) / _length)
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
	_skin_mesh(grid, uvs, true, (float(mid[2]) + float(mid[4])) / 2.0, skin)
	_cap(grid[0], Vector3(0, 0, 1), mats["trim"])
	_cap(grid[grid.size() - 1], Vector3(0, 0, -1), tail_panel)

	# Glass canopy.
	grid = []
	uvs = []
	var smooth_canopy := _smooth(canopy, 3)
	for i in smooth_canopy.size():
		var st: Array = smooth_canopy[i]
		var ring := PackedVector3Array()
		var ring_uv := PackedVector2Array()
		for j in CANOPY_POINTS:
			var angle := PI * (1.0 - float(j) / float(CANOPY_POINTS - 1))
			ring.append(Vector3(st[1] * cos(angle), st[2] + (st[3] - st[2]) * sin(angle), st[0]))
			ring_uv.append(Vector2(_texel(float(i) / float(smooth_canopy.size() - 1)), _texel(float(j) / float(CANOPY_POINTS - 1))))
		grid.append(ring)
		uvs.append(ring_uv)
	_skin_mesh(grid, uvs, false, float(canopy[canopy.size() / 2][2]) - 0.1, glass)

	# Shared trim, placed from the body's own dimensions.
	if spec.get("auto_trim", true):
		var n1: Array = body[1]
		var tail_y: float = float(tail_st[2]) + 0.7 * (float(tail_st[4]) - float(tail_st[2]))
		w.box(Vector3(0.0, tail_y, float(tail_st[0]) - 0.015), Vector3(1.83 * tail_st[1], 0.035, 0.03), mats["tail"], false, shell)  # rear light bar
		var glow_len: float = float(wheels[0][0]) - float(wheels[wheels.size() - 1][0]) - 0.1
		var glow_z: float = (float(wheels[0][0]) + float(wheels[wheels.size() - 1][0])) / 2.0
		for s in [-1.0, 1.0]:
			w.box(Vector3(0.52 * n1[1] * s, float(n1[4]) + 0.037, float(n1[0]) - 0.02), Vector3(0.6 * n1[1], 0.02, 0.05), mats["lamp"], false, shell)  # front light strips
			w.box(Vector3(0.9 * mid[1] * s, float(mid[2]) - 0.03, glow_z), Vector3(0.04, 0.02, glow_len), mats["glow"], false, shell)                  # underglow
	if spec.get("mirrors", true):
		var c1: Array = canopy[1]
		for s in [-1.0, 1.0]:
			w.box(Vector3((float(c1[1]) + 0.18) * s, float(c1[2]) + 0.19, float(c1[0]) - 0.12), Vector3(0.22, 0.045, 0.09), mats["paint"], false, shell)
	if spec.get("sport", false):
		var n1: Array = body[1]
		w.box(Vector3(0.0, float(n1[2]) + 0.03, _nose_z - 0.12), Vector3(1.88 * n1[1], 0.03, 0.34), mats["trim"], false, shell)  # front splitter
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
		w.box(part[1], part[2], mats[part[0]], false, shell)

	# Wheels: [z, x, radius, width]. x = 0 is a single centre wheel.
	for wh in wheels:
		var sides := [1.0] if is_zero_approx(wh[1]) else [-1.0, 1.0]
		for s in sides:
			var pivot := Node3D.new()
			pivot.position = Vector3(float(wh[1]) * s, wh[2], wh[0])
			shell.add_child(pivot)
			var spin := Node3D.new()
			spin.set_meta("radius", wh[2])
			pivot.add_child(spin)
			var mesh := CylinderMesh.new()
			mesh.top_radius = wh[2]
			mesh.bottom_radius = wh[2]
			mesh.height = wh[3]
			mesh.radial_segments = 20
			mesh.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = wheel_mat
			mi.rotation.z = PI / 2.0  # lay the cylinder on its side, axle along X
			spin.add_child(mi)
			spinners.append(spin)
			if wh[0] > 0.0:
				front_pivots.append(pivot)

	var shape := BoxShape3D.new()
	shape.size = Vector3(half_width * 2.0, minf(height, 1.2), _length * 0.96)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, shape.size.y / 2.0, _nose_z - _length / 2.0)
	add_child(cs)

	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 65.0
	cam.near = 0.05
	cam.far = 120.0
	add_child(cam)

	var verb := "Ride" if lean > 0.0 else "Drive"
	set_meta("prompt", func() -> String: return "E: %s the %s" % [verb, title])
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
		Vector2(_top_ratio * w, top), Vector2(0.55 * _top_ratio * w, top + 0.025), Vector2(0.0, top + 0.035),
	]
	var out := PackedVector2Array([key[0]])
	for i in key.size() - 1:
		out.append(key[i].lerp(key[i + 1], 0.25))
		out.append(key[i].lerp(key[i + 1], 0.75))
	out.append(key[key.size() - 1])
	return out


## Builds a smooth-shaded surface over a grid of points: grid[row][column].
## `closed` joins the last column back to the first. Triangles are wound and
## normals pointed away from the line y = axis_y running along the vehicle.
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
				var centre := (a + b + c) / 3.0
				var outward := n.dot(centre - Vector3(0.0, axis_y, centre.z)) > 0.0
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
	_add_mesh(st, material)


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


## Extrudes a side profile (z, y points) across a width centred on x = centre.
func _prism(profile: PackedVector2Array, half: float, material: ShaderMaterial, centre := 0.0) -> void:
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
	_add_mesh(st, material)


func _add_mesh(st: SurfaceTool, material: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	shell.add_child(mi)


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
	cam.global_position = global_transform * cam_offset
	_aim_camera()
	cam.current = true
	Game.message.emit("%s  //  %s" % [title, str(spec["kind"]).to_upper()])


func leave() -> void:
	driver = null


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
		speed += (accel if speed >= 0.0 else BRAKE) * delta
	elif throttle < 0.0:
		speed -= (BRAKE if speed > 0.0 else accel * 0.6) * delta
	else:
		speed = move_toward(speed, 0.0, COAST * delta)
	if handbrake:
		speed = move_toward(speed, 0.0, BRAKE * 1.5 * delta)
	speed = clampf(speed, -REVERSE_SPEED, max_speed)

	# Steering needs some speed to bite, and reverses when backing up.
	var grip := clampf(absf(speed) / 6.0, 0.0, 1.0)
	rotate_y(steer * turn * grip * signf(speed) * delta)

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
		spin.rotate_x(speed * delta / float(spin.get_meta("radius")))
	for pivot in front_pivots:
		pivot.rotation.y = lerpf(pivot.rotation.y, steer * 0.45, minf(1.0, 10.0 * delta))
	if lean > 0.0:
		# Roll into the turn; negative z rotation tips the top toward +X (the left).
		var target := -steer * lean * clampf(absf(speed) / 12.0, 0.0, 1.0) * signf(speed)
		shell.rotation.z = lerpf(shell.rotation.z, target, minf(1.0, 6.0 * delta))

	if driver != null:
		_follow_camera(delta)


func _follow_camera(delta: float) -> void:
	var focus := global_position + Vector3(0.0, 1.0, 0.0)
	var want := global_transform * cam_offset
	# Pull the camera in if a building is between it and the vehicle.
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
