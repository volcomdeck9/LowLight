extends Node3D
## The sea (built by island.gd `_sea()`, kept as `world.island.sea`): oily black harbour water drawn with
## shaders/sea.gdshader. Owns the mesh, the material, the baked textures and a CPU mirror of the waves.
## - Mesh: one grid of about 23,000 triangles that follows the camera in 8 m steps (2 m cells out to 40 m, 4 m to
##   104 m, 8 m to 200 m, then a few big flat cells out to 4.2 km). Every vertex stays on its own lattice, so nothing
##   swims; the waves are only stood up in the geometry inside 190 m (WAVE_FADE) and are shading beyond.
## - Waves: four sines (WAVES; the shader's table must match). `height_at` / `normal_at` are the same sums on the
##   same clock (`time`, pushed to the shader as `sea_time` every frame), so a float sits on the drawn surface.
## - Shore map (1024 px, 2 m a texel over MAP): metres from each water texel to the nearest land or low solid thing
##   (terrain_at, plus a ray down from 2.6 m: piers, pylons, seawalls, the causeway's embankment). Drives the foam and
##   calms the swell against walls. Baked once, three physics ticks after the world is built, about 5 s; kept in
##   user://texcache/sea/ until one of the scripts in STAMP_FILES changes.
## - Light map (512 px, 4 m a texel): every light in the island's pool and the ward's list splatted where it stands,
##   plus one warm glow per city building (groundfloor.gd notes) by its height, for the lit windows;
##   the shader smears it along the sight line into the long reflections. Rebuilt each run (a fraction of a second).
## - `sheet(state)`: the same water for another level surface (the Heights' reservoir): no shore map, hardly a wave.
## - `ripple(pos, strength)`: up to eight live rings (a float landing, a splash); drawn only, not in `height_at`.
## Own noise seed (the ripples' gusts); draws nothing from the world's. `LOWLIGHT_SEA_STATS=1` prints bake times.

const SHADER := preload("res://shaders/sea.gdshader")

const LEVEL := -0.45            # = island.gd SEA_Y
const SEED := 77031
# Direction (unit), length m, period s, height m. shaders/sea.gdshader WAVE_* must match.
# 1 Dec 2026: each wave is a Stokes-like shape, sin(x) - sharp * cos(2x): narrow crests, broad flat troughs, the mean
# level unchanged. [direction, length, period, height, sharp]
const WAVES := [
	[Vector2(0.8602, 0.5099), 52.0, 8.6, 0.17, 0.22],
	[Vector2(0.5524, 0.8336), 31.0, 6.4, 0.10, 0.28],
	[Vector2(0.9798, -0.2000), 14.0, 3.9, 0.05, 0.34],
	[Vector2(-0.3015, 0.9535), 8.5, 2.9, 0.025, 0.38],
]
# Where each wave leaves the geometry: metres from the camera along the further axis.
const WAVE_FADE := [Vector2(110.0, 190.0), Vector2(110.0, 190.0), Vector2(70.0, 100.0), Vector2(28.0, 40.0)]
const MAX_AMP := 0.43           # the sum of height x (1 + sharp): the surface never leaves LEVEL +- this * sea_state
const HULLS := 8                 # hulls the shader foams round at once (`hull`), nearest the camera
const LAMPS := 6                 # boat lamps the shader lights the water with (`lamps`), nearest the camera
const LAMP_RANGE := 260.0
const SHORE_RANGE := 32.0       # metres the shore map measures out to
const SHORE_CALM := 0.25        # share of the swell left right against the land
const MAP_ORIGIN := Vector2(-820.0, -1100.0)
const MAP_SIZE := 2304.0      # (2048 until piece 3: the Downs reach z ~1150)
const SHORE_N := 1024
const LIGHT_N := 512
const SNAP := 8.0
const RIPPLES := 8
const WINDOW_GLOW := Vector3(0.62, 0.44, 0.24)   # a 50 m building's lit windows as one light in the light map
const CACHE := "user://texcache/sea/"
const STAMP_FILES := ["sea.gd", "marina.gd", "island.gd", "world.gd", "heights.gd", "terrain.gd", "roads.gd",
	"expansion/plan.gd", "expansion/highways.gd", "expansion/saltflats.gd", "expansion/flats_props.gd",
	"expansion/kiln.gd", "expansion/kiln_routes.gd", "expansion/outlands.gd", "expansion/south_routes.gd",
	"expansion/southshore.gd", "expansion/southshore_props.gd", "expansion/downs.gd", "expansion/downs_props.gd"]

var w: Node3D
var time := 0.0
var sea_state := 1.0
var material: ShaderMaterial
var mesh_node: MeshInstance3D
var grid_centre := Vector2.ZERO      # the camera's xz: the waves stand in the geometry near it (WAVE_FADE)
var sheets: Array[ShaderMaterial] = []
var shore := PackedByteArray()      # SHORE_N x SHORE_N, 0..255 = 0..SHORE_RANGE metres; empty until baked
var baked := false
var _wait := 3
var _ripples := PackedVector4Array()
var _next_ripple := 0
var _stats := false
var _lamps := {}                    # key (a boat) -> [time, [[world position, Vector3 colour], ...]]
var _hulls := {}                    # key (the boat node) -> [Vector4(x, z, bow x, bow z), Vector4(half length, half beam, speed, time)]


func setup(world: Node3D) -> void:
	w = world
	_stats = OS.get_environment("LOWLIGHT_SEA_STATS") != ""
	process_mode = Node.PROCESS_MODE_ALWAYS   # the water keeps moving behind the title screen and the phone, like the rain
	_ripples.resize(RIPPLES)
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("fog_color", w.FOG)
	material.set_shader_parameter("map_rect", Vector4(MAP_ORIGIN.x, MAP_ORIGIN.y, MAP_SIZE, MAP_SIZE))
	material.set_shader_parameter("sea_state", sea_state)
	material.set_shader_parameter("ripples", _ripples)
	if DisplayServer.get_name() != "headless":
		material.set_shader_parameter("noise_tex", _noise_texture())
	mesh_node = MeshInstance3D.new()
	mesh_node.mesh = _grid_mesh()
	mesh_node.material_override = material
	mesh_node.position = Vector3(0.0, LEVEL, 0.0)
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_node)
	_load_shore()


## The same water for another level surface (the Heights' reservoir): no shore map, `state` of the swell.
func sheet(state := 0.04) -> ShaderMaterial:
	var m: ShaderMaterial = material.duplicate()
	m.set_shader_parameter("sea_state", state)
	m.set_shader_parameter("shore_on", 0.0)
	m.set_shader_parameter("rain", 0.6)
	sheets.append(m)
	return m


# --- queries ---------------------------------------------------------------------------------

## The water surface's y at a point, now: exactly what the shader draws there (ripples and rain rings aside).
func height_at(xz: Vector2) -> float:
	var calm := _shore_factor(shore_dist(xz)) * sea_state
	var reach := maxf(absf(xz.x - grid_centre.x), absf(xz.y - grid_centre.y))
	var h := 0.0
	for i in WAVES.size():
		var wv: Array = WAVES[i]
		var keep := 1.0 - smoothstep(WAVE_FADE[i].x, WAVE_FADE[i].y, reach)
		if keep <= 0.0:
			continue
		var ph: float = (wv[0] as Vector2).dot(xz) * TAU / wv[1] - time * TAU / wv[2]
		h += wv[3] * keep * (sin(ph) - wv[4] * cos(2.0 * ph))
	return LEVEL + h * calm


## The surface's normal at a point, now (the swell and chop waves; no fine detail).
func normal_at(xz: Vector2) -> Vector3:
	var calm := _shore_factor(shore_dist(xz)) * sea_state
	var reach := maxf(absf(xz.x - grid_centre.x), absf(xz.y - grid_centre.y))
	var slope := Vector2.ZERO
	for i in WAVES.size():
		var wv: Array = WAVES[i]
		var keep := 1.0 - smoothstep(WAVE_FADE[i].x, WAVE_FADE[i].y, reach)
		var k: float = TAU / wv[1]
		var ph: float = (wv[0] as Vector2).dot(xz) * k - time * TAU / wv[2]
		slope += (wv[0] as Vector2) * (wv[3] * k * keep * (cos(ph) + 2.0 * wv[4] * sin(2.0 * ph)))
	slope *= calm
	return Vector3(-slope.x, 1.0, -slope.y).normalized()


## Metres from a point on the water to the nearest land or low structure, up to SHORE_RANGE (0 on land; SHORE_RANGE
## outside the map or before the map is baked).
func shore_dist(xz: Vector2) -> float:
	if shore.is_empty():
		return SHORE_RANGE
	var u := (xz.x - MAP_ORIGIN.x) / MAP_SIZE * SHORE_N - 0.5
	var v := (xz.y - MAP_ORIGIN.y) / MAP_SIZE * SHORE_N - 0.5
	if u < -0.5 or v < -0.5 or u > SHORE_N - 0.5 or v > SHORE_N - 0.5:
		return SHORE_RANGE
	var i0 := clampi(floori(u), 0, SHORE_N - 1)
	var j0 := clampi(floori(v), 0, SHORE_N - 1)
	var i1 := mini(i0 + 1, SHORE_N - 1)
	var j1 := mini(j0 + 1, SHORE_N - 1)
	var fx := clampf(u - i0, 0.0, 1.0)
	var fy := clampf(v - j0, 0.0, 1.0)
	var a := lerpf(shore[j0 * SHORE_N + i0], shore[j0 * SHORE_N + i1], fx)
	var b := lerpf(shore[j1 * SHORE_N + i0], shore[j1 * SHORE_N + i1], fx)
	return lerpf(a, b, fy) / 255.0 * SHORE_RANGE


## A ring spreading from `pos` (strength about 0.3 for a float, 1 for a heavy splash). Drawn only.
func ripple(pos: Vector3, strength: float) -> void:
	_ripples[_next_ripple] = Vector4(pos.x, pos.z, time, clampf(strength, 0.0, 2.0))
	_next_ripple = (_next_ripple + 1) % RIPPLES
	material.set_shader_parameter("ripples", _ripples)


## A hull on the water this frame (boats.gd, boat_drive.gd): the shader draws foam round its waterline and a wake behind
## it (a white centre wash and the two arms of the V). Marks older than a third of a second are dropped.
func hull(key: Object, pos: Vector3, bow: Vector3, half_len: float, half_beam: float, speed: float) -> void:
	var f := Vector2(bow.x, bow.z).normalized()
	_hulls[key] = [Vector4(pos.x, pos.z, f.x, f.y), Vector4(half_len, half_beam, speed, time)]


## A boat's own lamps this frame (boats.gd, boat_drive.gd): world points and colours (x strength). The LAMPS nearest
## the camera light the water (a pool round the hull and a streak toward the eye). Dropped after a third of a second.
func lamps(key: Object, list: Array) -> void:
	_lamps[key] = [time, list]


func _push_lamps(eye: Vector3) -> void:
	var all: Array = []
	for key in _lamps.keys():
		var e: Array = _lamps[key]
		if not is_instance_valid(key) or time - float(e[0]) > 0.35:
			_lamps.erase(key)
			continue
		for l in e[1]:
			all.append([(l[0] as Vector3).distance_squared_to(eye), l])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var lp := PackedVector4Array()
	var lc := PackedVector4Array()
	for i in LAMPS:
		if i < all.size() and all[i][0] < LAMP_RANGE * LAMP_RANGE:
			var pos: Vector3 = all[i][1][0]
			var c: Vector3 = all[i][1][1]
			var s := maxf(c.x, maxf(c.y, c.z))
			lp.append(Vector4(pos.x, pos.y, pos.z, s))
			lc.append(Vector4(c.x / s, c.y / s, c.z / s, 1.0) if s > 0.0 else Vector4.ZERO)
		else:
			lp.append(Vector4.ZERO)
			lc.append(Vector4.ZERO)
	var n := 0
	while n < LAMPS and lp[n].w > 0.0:
		n += 1
	material.set_shader_parameter("boat_lamps", n)
	material.set_shader_parameter("boat_lp", lp)
	material.set_shader_parameter("boat_lc", lc)


func _push_hulls(eye: Vector3) -> void:
	var live: Array = []
	for key in _hulls.keys():
		var e: Array = _hulls[key]
		if not is_instance_valid(key) or time - (e[1] as Vector4).w > 0.35:
			_hulls.erase(key)
			continue
		var a: Vector4 = e[0]
		live.append([Vector2(a.x - eye.x, a.y - eye.z).length(), e])
	live.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var ha := PackedVector4Array()
	var hb := PackedVector4Array()
	for i in HULLS:
		if i < live.size():
			ha.append(live[i][1][0])
			hb.append(live[i][1][1])
		else:
			ha.append(Vector4.ZERO)
			hb.append(Vector4.ZERO)
	material.set_shader_parameter("hull_a", ha)
	material.set_shader_parameter("hull_b", hb)


func set_state(state: float) -> void:
	sea_state = state
	material.set_shader_parameter("sea_state", state)


func _shore_factor(metres: float) -> float:
	return lerpf(SHORE_CALM, 1.0, smoothstep(0.5, 20.0, metres))


# --- every frame -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	time += delta
	var cam: Camera3D = (get_tree().get_meta("city_eye") if get_tree().has_meta("city_eye") else get_viewport().get_camera_3d())   # a home's city view (housing/window_view.gd)
	if cam != null:
		var p := cam.global_position
		# The grid moves in steps; the waves' fade-out is measured from the camera itself, so nothing pops on a step.
		grid_centre = Vector2(p.x, p.z)
		mesh_node.global_position = Vector3(snappedf(p.x, SNAP), LEVEL, snappedf(p.z, SNAP))
		_push_hulls(p)
		_push_lamps(p)
	material.set_shader_parameter("sea_time", time)
	material.set_shader_parameter("grid_centre", grid_centre)
	for m in sheets:
		m.set_shader_parameter("sea_time", time)


func _physics_process(_delta: float) -> void:
	# The bakes read the finished world: its solid bodies (in the physics space from the second tick) and light pool.
	_wait -= 1
	if _wait > 0:
		return
	set_physics_process(false)
	var t0 := Time.get_ticks_msec()
	if not baked:
		_bake_shore()
	var t1 := Time.get_ticks_msec()
	if DisplayServer.get_name() != "headless":
		_bake_lights()
	if _stats:
		print("SEA: shore %d ms, lights %d ms" % [t1 - t0, Time.get_ticks_msec() - t1])


# --- the mesh --------------------------------------------------------------------------------

func _grid_mesh() -> ArrayMesh:
	var half := PackedFloat32Array()
	var x := 0.0
	for band in [[40.0, 2.0], [104.0, 4.0], [200.0, 8.0]]:
		while x < band[0] - 0.01:
			x += band[1]
			half.append(x)
	for far in [264.0, 400.0, 700.0, 1300.0, 2500.0, 4200.0, 7000.0]:
		half.append(far)
	var line := PackedFloat32Array()
	for i in range(half.size() - 1, -1, -1):
		line.append(-half[i])
	line.append(0.0)
	line.append_array(half)
	var n := line.size()
	var verts := PackedVector3Array()
	verts.resize(n * n)
	for j in n:
		for i in n:
			verts[j * n + i] = Vector3(line[i], 0.0, line[j])
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array(PackedInt32Array([a, a + 1, a + n, a + 1, a + n + 1, a + n]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-4300.0, -2.0, -4300.0), Vector3(8600.0, 4.0, 8600.0))
	return mesh


# --- textures --------------------------------------------------------------------------------

## A soft tiling noise, 512 px, mipmapped: gusts and bends the shader's ripples and breaks up the foam.
func _noise_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.014
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 2
	noise.fractal_gain = 0.45
	var height := noise.get_seamless_image(512, 512, false, false, 0.25)
	height.convert(Image.FORMAT_RGBA8)
	height.generate_mipmaps()
	return ImageTexture.create_from_image(height)


func _stamp() -> String:
	var all := ""
	for f in STAMP_FILES:
		all += FileAccess.get_file_as_string("res://scripts/" + f)
	return "%x" % (all.hash() if all != "" else 1)


func _shore_path() -> String:
	return CACHE + "shore_%s.png" % _stamp()


func _load_shore() -> void:
	var path := _shore_path()
	if not FileAccess.file_exists(path):
		return
	var img := Image.load_from_file(path)
	if img == null or img.get_width() != SHORE_N:
		return
	img.convert(Image.FORMAT_R8)
	_use_shore(img)


func _use_shore(img: Image) -> void:
	shore = img.get_data()
	baked = true
	material.set_shader_parameter("shore_tex", ImageTexture.create_from_image(img))


## True where something stands in or over the water at sea level: land, or a solid static thing under 2.6 m.
func _solid(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, x: float, z: float) -> bool:
	if not is_nan(w.terrain_at(Vector3(x, 0.0, z))):
		return true
	q.from = Vector3(x, 2.6, z)
	q.to = Vector3(x, LEVEL + 0.05, z)
	var hit := space.intersect_ray(q)
	# Floating things (the marina's pontoons, group "sea_float") and boats (AnimatableBody3D) ride the water: not land.
	return not hit.is_empty() and hit["collider"] is StaticBody3D and not hit["collider"] is AnimatableBody3D and not (hit["collider"] as Node).is_in_group("sea_float")


func _bake_shore() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	var cn := SHORE_N / 2        # the coarse pass: 4 m
	var cell := MAP_SIZE / SHORE_N
	var coarse := PackedByteArray()
	coarse.resize(cn * cn)
	for j in cn:
		var z := MAP_ORIGIN.y + (j + 0.5) * cell * 2.0
		for i in cn:
			coarse[j * cn + i] = 1 if _solid(space, q, MAP_ORIGIN.x + (i + 0.5) * cell * 2.0, z) else 0
	# Fine texels: sampled one by one only where the coarse cells round them disagree.
	var land := PackedByteArray()
	land.resize(SHORE_N * SHORE_N)
	var mixed := PackedInt32Array()
	for j in cn:
		for i in cn:
			var c := coarse[j * cn + i]
			var same := true
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					var ni: int = clampi(i + di, 0, cn - 1)
					var nj: int = clampi(j + dj, 0, cn - 1)
					if coarse[nj * cn + ni] != c:
						same = false
			for fj in 2:
				for fi in 2:
					var at := (j * 2 + fj) * SHORE_N + i * 2 + fi
					if same:
						land[at] = c
					else:
						land[at] = 1 if _solid(space, q, MAP_ORIGIN.x + (i * 2 + fi + 0.5) * cell,
							MAP_ORIGIN.y + (j * 2 + fj + 0.5) * cell) else 0
			if not same:
				mixed.append(j * cn + i)
	# Distances: spread outward from the coast's land texels, each water texel keeping its nearest one.
	var dist := PackedFloat32Array()
	dist.resize(SHORE_N * SHORE_N)
	dist.fill(1e9)
	var src := PackedInt32Array()
	src.resize(SHORE_N * SHORE_N)
	var front := PackedInt32Array()
	for m in mixed:
		var ci := m % cn
		var cj := m / cn
		for fj in 2:
			for fi in 2:
				var at := (cj * 2 + fj) * SHORE_N + ci * 2 + fi
				if land[at] == 1:
					src[at] = at
					front.append(at)
	var reach := SHORE_RANGE / cell + 1.0
	while not front.is_empty():
		var next := PackedInt32Array()
		for at in front:
			var s := src[at]
			var sx := s % SHORE_N
			var sy := s / SHORE_N
			var ax := at % SHORE_N
			var ay := at / SHORE_N
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					var nx: int = ax + di
					var ny: int = ay + dj
					if nx < 0 or ny < 0 or nx >= SHORE_N or ny >= SHORE_N:
						continue
					var nat := ny * SHORE_N + nx
					if land[nat] == 1:
						continue
					var d := sqrt(float((nx - sx) * (nx - sx) + (ny - sy) * (ny - sy)))
					if d < dist[nat] - 0.001 and d <= reach:
						dist[nat] = d
						src[nat] = s
						next.append(nat)
		front = next
	var bytes := PackedByteArray()
	bytes.resize(SHORE_N * SHORE_N)
	for at in SHORE_N * SHORE_N:
		if land[at] == 1:
			bytes[at] = 0
		elif dist[at] > 1e8:
			bytes[at] = 255
		else:
			bytes[at] = clampi(roundi(maxf(dist[at] * cell - cell * 0.5, 0.0) / SHORE_RANGE * 255.0), 0, 255)
	var img := Image.create_from_data(SHORE_N, SHORE_N, false, Image.FORMAT_R8, bytes)
	_use_shore(img)
	DirAccess.make_dir_recursive_absolute(CACHE)
	var dir := DirAccess.open(CACHE)
	if dir != null:
		for f in dir.get_files():
			if f.begins_with("shore_"):
				dir.remove(f)
	img.save_png(_shore_path())
	if _stats:
		print("SEA: shore map %d coast cells of %d" % [mixed.size(), cn * cn])


## Every light in the pool splatted into a 512 px map (4 m a texel); high lights count for less.
func _bake_lights() -> void:
	var px := PackedFloat32Array()
	px.resize(LIGHT_N * LIGHT_N * 3)
	var pos: Array = []
	var col: Array = []
	if w.island != null:
		pos.append_array(w.island.lights_pos)
		col.append_array(w.island.lights_col)
	pos.append_array(w.light_pos)
	col.append_array(w.light_col)
	# The city's lit windows are texture, not lights: every building the ground-floor pass noted stands in as one
	# warm glow by its height, so the skyline lies on the water too.
	var buildings := 0
	if w.island != null and w.island.gf != null:
		for note in w.island.gf.notes:
			var size: Vector3 = note["size"]
			var at: Vector3 = note["pos"]
			pos.append(Vector3(at.x, 0.0, at.z))
			col.append(WINDOW_GLOW * clampf(size.y / 50.0, 0.15, 2.5))
			buildings += 1
	var scale := LIGHT_N / MAP_SIZE
	for k in pos.size():
		var p: Vector3 = pos[k]
		if p.y < LEVEL:
			continue
		var c: Vector3 = col[k] / (1.0 + maxf(p.y, 0.0) / 25.0)
		var u := (p.x - MAP_ORIGIN.x) * scale - 0.5
		var v := (p.z - MAP_ORIGIN.y) * scale - 0.5
		var i0 := floori(u)
		var j0 := floori(v)
		if i0 < 0 or j0 < 0 or i0 >= LIGHT_N - 1 or j0 >= LIGHT_N - 1:
			continue
		var fx := u - i0
		var fy := v - j0
		for t in [[0, 0, (1.0 - fx) * (1.0 - fy)], [1, 0, fx * (1.0 - fy)], [0, 1, (1.0 - fx) * fy], [1, 1, fx * fy]]:
			var at: int = ((j0 + t[1]) * LIGHT_N + i0 + t[0]) * 3
			px[at] += c.x * t[2]
			px[at + 1] += c.y * t[2]
			px[at + 2] += c.z * t[2]
	var img := Image.create_from_data(LIGHT_N, LIGHT_N, false, Image.FORMAT_RGBF, px.to_byte_array())
	img.convert(Image.FORMAT_RGBH)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	material.set_shader_parameter("light_tex", tex)
	for m in sheets:
		m.set_shader_parameter("light_tex", tex)
	if _stats:
		print("SEA: light map from %d lights, %d of them buildings" % [pos.size(), buildings])
