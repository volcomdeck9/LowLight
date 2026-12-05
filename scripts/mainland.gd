extends Node3D
## The mainland (4 Dec 2026): the far megacity across the water as real, low-detail geometry, so it holds its place
## as you fly toward it instead of staying painted on the sky. A band of plain towers on a slab of land in an arc
## round the east (where sky.gdshader paints it thickest), from R_IN to R_OUT metres from the island's centre:
## always beyond the airspace limit (island.gd AIRSPACE), so it is a backdrop you never reach. No collision.
## Own RNG (SEED) and built last among the scenery: it draws nothing from any other generator, so nothing moves.
## Meshes per SECTORS slice of the arc (frustum culling). Facade textures are the island's (`defs`, read only).
## `LOWLIGHT_MAINLAND=off` builds nothing; `LOWLIGHT_MAINLAND_STATS=1` prints counts.

const SEED := 4122026
const R_IN := 4000.0           # the shore, metres from the island's centre (AIRSPACE is 3000)
const R_OUT := 5700.0          # the back of the band
const AZ_FULL := 0.75          # radians either side of due east where the city is solid
const AZ_EDGE := 1.55          # ... thinning out to nothing here
const CELL := 70.0             # lot pitch, metres (radial and along the arc)
const SECTORS := 18
const MAX_FACES := 4
const LAND_Y := 0.8            # the slab's top over the sea
const TILE := 12.0             # metres per facade texture repeat
const AMBIENT := Vector3(0.16, 0.14, 0.24)

var w: Node
var rng := RandomNumberGenerator.new()
var centre := Vector3.ZERO
var batches := {}              # "sector:key" -> SurfaceTool
var mats := {}                 # key -> ShaderMaterial
var towers := 0
var tris := 0


func setup(world: Node) -> void:
	w = world
	if OS.get_environment("LOWLIGHT_MAINLAND") == "off":
		return
	var t0 := Time.get_ticks_msec()
	rng.seed = SEED
	centre = w.island.centre
	var faces: Array = []
	var all_faces: Array = w.island.by_zone["core"] + w.island.by_zone["mid"]
	# At 4-5.7 km in the smog a handful of faces reads the same as all of them, and each face is a draw call per
	# sector (5 Dec 2026, perf: ~190 draws from downtown). Every MAX_FACES-th face, evenly through the list.
	for i in mini(MAX_FACES, all_faces.size()):
		faces.append(all_faces[i * all_faces.size() / mini(MAX_FACES, all_faces.size())])
	_make_materials(faces)
	_land()
	_city(faces)
	_commit()
	if OS.get_environment("LOWLIGHT_MAINLAND_STATS") != "":
		print("MAINLAND: %d towers, %d triangles, %d meshes, %d ms" % [towers, tris, get_child_count(), Time.get_ticks_msec() - t0])


# --- materials ---------------------------------------------------------------------------------

func _mat(key: String, tex: Texture2D, emission := 0.0, tint := Color.WHITE) -> void:
	var m := ShaderMaterial.new()
	m.shader = w.SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("fog_color", w.FOG)
	m.set_shader_parameter("ambient", AMBIENT)
	m.set_shader_parameter("light_count", 0)
	mats[key] = m


func _make_materials(faces: Array) -> void:
	for k in faces:
		var d: Dictionary = w.island.defs[k]
		_mat(k, d["tex"], 0.0, d["tint"])
	_mat("land", w.island.defs["concrete"]["tex"], 0.0, Color(0.55, 0.53, 0.56))
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.12, 0.08, 0.0))   # alpha 0: self-lit
	_mat("beacon", ImageTexture.create_from_image(img), 1.0)


# --- layout ------------------------------------------------------------------------------------

func _presence(az: float) -> float:
	var full := 1.0 - smoothstep(AZ_FULL, AZ_EDGE, absf(az))
	# Gaps and clumps along the arc, so the skyline is not one even wall.
	var wave := 0.5 + 0.5 * sin(az * 7.3 + 1.1) * sin(az * 3.1 + 0.4)
	return full * lerpf(0.55, 1.0, wave)


func _at(r: float, az: float) -> Vector3:
	return centre + Vector3(cos(az) * r, 0.0, sin(az) * r)


func _sector(az: float) -> int:
	return clampi(int((az + AZ_EDGE) / (2.0 * AZ_EDGE) * SECTORS), 0, SECTORS - 1)


func _land() -> void:
	# The slab: rings of quads from just inside the shore to past the back, with a sea wall face at the shore.
	var steps := 96
	var r0 := R_IN - 40.0
	var r1 := R_OUT + 400.0
	for i in steps:
		var a0 := lerpf(-AZ_EDGE - 0.1, AZ_EDGE + 0.1, float(i) / steps)
		var a1 := lerpf(-AZ_EDGE - 0.1, AZ_EDGE + 0.1, float(i + 1) / steps)
		var key := "%d:land" % _sector((a0 + a1) * 0.5)
		var p00 := _at(r0, a0) + Vector3(0, LAND_Y, 0)
		var p01 := _at(r0, a1) + Vector3(0, LAND_Y, 0)
		var p10 := _at(r1, a0) + Vector3(0, LAND_Y, 0)
		var p11 := _at(r1, a1) + Vector3(0, LAND_Y, 0)
		_quad(key, [p00, p01, p11, p10], Vector3.UP, 40.0)
		var d00 := p00 - Vector3(0, LAND_Y + 3.0, 0)
		var d01 := p01 - Vector3(0, LAND_Y + 3.0, 0)
		var out := -((_at(r0, (a0 + a1) * 0.5) - centre).normalized())
		_quad(key, [p00, p01, d01, d00], out, 8.0)


func _city(faces: Array) -> void:
	var rows := int((R_OUT - R_IN) / CELL)
	for row in rows:
		var r := R_IN + 60.0 + (row + 0.5) * CELL
		var cols := int(2.0 * AZ_EDGE * r / CELL)
		for col in cols:
			var az := -AZ_EDGE + (col + 0.5) * CELL / r
			# Every lot draws the same numbers whether it is built or not.
			var roll := rng.randf()
			var jr := rng.randf_range(-0.25, 0.25) * CELL
			var ja := rng.randf_range(-0.25, 0.25) * CELL / r
			var wx := rng.randf_range(18.0, 46.0)
			var wz := rng.randf_range(18.0, 46.0)
			var tall := pow(rng.randf(), 5.0)
			var low := rng.randf_range(16.0, 55.0)
			var face: String = faces[rng.randi() % faces.size()]
			var tiers := rng.randi_range(1, 3)
			var turn := rng.randf_range(-0.2, 0.2)
			var p := _presence(az)
			if roll > p:
				continue
			# Taller toward due east and the middle of the band: a downtown on the horizon.
			var core := (1.0 - smoothstep(0.0, AZ_FULL * 1.4, absf(az))) * (1.0 - absf(float(row) / rows - 0.45) * 1.6)
			var h := low + tall * 260.0 * clampf(0.35 + core, 0.2, 1.0)
			var at := _at(r + jr, az + ja)
			_tower(_sector(az + ja), face, at, Vector2(wx, wz), h, tiers if h > 80.0 else 1, az + ja + turn)
			towers += 1


func _tower(sector: int, face: String, at: Vector3, size: Vector2, h: float, tiers: int, yaw: float) -> void:
	var split: Array = [[1.0], [0.6, 0.4], [0.5, 0.3, 0.2]][tiers - 1]
	var y := LAND_Y
	var s := size
	for f in split:
		var th := maxf(h * float(f), 6.0)
		_box("%d:%s" % [sector, face], at + Vector3(0, y, 0), s, th, yaw)
		y += th
		s *= 0.72
	if h > 150.0:
		_box("%d:beacon" % sector, at + Vector3(0, y, 0), Vector2(2.5, 2.5), 3.0, yaw)


# --- geometry ----------------------------------------------------------------------------------

func _st(key: String) -> SurfaceTool:
	if not batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = st
	return batches[key]


func _quad(key: String, c: Array, n: Vector3, tile: float) -> void:
	# Front faces wind clockwise seen from outside (Godot's rule): swap if these do not.
	var a: Vector3 = c[0]
	var b: Vector3 = c[1]
	var d: Vector3 = c[2]
	if (b - a).cross(d - a).dot(n) > 0.0:
		c = [c[0], c[3], c[2], c[1]]
	var st := _st(key)
	var u := (c[1] - c[0]) as Vector3
	var v := (c[3] - c[0]) as Vector3
	var uv := [Vector2(0, 0), Vector2(u.length() / tile, 0), Vector2(u.length() / tile, v.length() / tile), Vector2(0, v.length() / tile)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uv[i])
		st.add_vertex(c[i])
	tris += 2


func _box(key: String, foot: Vector3, size: Vector2, h: float, yaw: float) -> void:
	var ax := Vector3(cos(yaw), 0, sin(yaw)) * size.x * 0.5
	var az := Vector3(-sin(yaw), 0, cos(yaw)) * size.y * 0.5
	var up := Vector3(0, h, 0)
	var corners := [foot - ax - az, foot + ax - az, foot + ax + az, foot - ax + az]
	for i in 4:
		var p0: Vector3 = corners[i]
		var p1: Vector3 = corners[(i + 1) % 4]
		var n := (p1 - p0).cross(Vector3.UP).normalized()
		if n.dot((p0 + p1) * 0.5 - foot) < 0.0:
			n = -n
		_quad(key, [p0 + up, p1 + up, p1, p0], n, TILE)
	_quad(key, [corners[0] + up, corners[1] + up, corners[2] + up, corners[3] + up], Vector3.UP, TILE)


func _commit() -> void:
	for key in batches:
		var parts: PackedStringArray = (key as String).split(":")
		var mi := MeshInstance3D.new()
		mi.mesh = (batches[key] as SurfaceTool).commit()
		mi.material_override = mats[parts[1]]
		mi.set_meta("key", "mainland_" + parts[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
