extends Node3D
## A heightfield landform: a regular grid of heights, drawn as chunked PS1 meshes with
## one HeightMapShape3D for collision, and queried exactly as it is drawn.
##
## Use:
##   1. setup(origin, size, cell, height_fn): bakes the natural ground once from a
##      height function (Vector2 world x, z -> metres).
##   2. stamp(...) as many times as needed: roads, pads and tracks are graded into the
##      ground. Stamps are collected, not applied, so their order does not matter;
##      natural_at() still reads the ungraded ground (roads.gd uses it to decide where a
##      road can rest on the ground).
##   3. finish(): applies the stamps and works out the normals.
##   4. build(world, looks, choose): meshes and collision. light(island) once the light
##      pool is complete.
##
## Every grid cell is split along the same diagonal as Godot's HeightMapShape3D
## (from its +x/-z corner to its -x/+z corner), so the mesh, the collision and
## height_at() agree to the centimetre.

const CHUNK := 10            # cells per mesh chunk side (40 m at 4 m cells)
const TILE := 4.0            # metres per texture repeat
const UNDERWATER := -0.85    # triangles wholly below this are not drawn (the sea hides them)
const STEEP := 0.6           # faces with a flatter normal than this take their texture from the side

var origin := Vector3.ZERO   # world position of grid vertex (0, 0); y unused
var cell := 4.0
var nx := 0                  # cells along x and z
var nz := 0
var base := PackedFloat32Array()     # natural heights, (nx + 1) * (nz + 1), row by row along z
var h := PackedFloat32Array()        # final heights, after the stamps
var normals := PackedVector3Array()
var hidden := PackedByteArray()      # 1: a road surface covers this vertex, its triangles are not drawn
var paint := PackedByteArray()       # 1: graded ground (tracks and pads): its own material
var _split := Callable()             # build()'s optional `split` (see build)
var _looks := {}
var _weight := PackedFloat32Array()  # per vertex, summed over stamps until finish(): weight^4,
var _target := PackedFloat32Array()  # weight^4 * target,
var _open := PackedFloat32Array()    # and the product of (1 - weight): how much natural ground still shows
var _firm := {}                      # vertex -> [sum, count] of `firm` stamps' flat middles, which beat every other stamp
var chunks: Array = []               # {"mats", "centre"}


# --- making the ground --------------------------------------------------------------

func setup(at: Vector3, size: Vector2, cell_size: float, height_fn: Callable) -> void:
	origin = at
	cell = cell_size
	nx = ceili(size.x / cell)
	nz = ceili(size.y / cell)
	var count := (nx + 1) * (nz + 1)
	base.resize(count)
	for j in nz + 1:
		for i in nx + 1:
			base[j * (nx + 1) + i] = height_fn.call(Vector2(origin.x + i * cell, origin.z + j * cell))
	h = base.duplicate()
	hidden.resize(count)
	paint.resize(count)
	_weight.resize(count)
	_target.resize(count)
	_open.resize(count)
	_open.fill(1.0)


## Grades a corridor into the ground. `line` is its centreline with y the surface height
## there; `half` its half width at each point (one point makes a round pad). `profile` is
## the cross-section beyond the half width: (metres out from the edge, height above the
## centreline), piecewise linear; its first y also holds across the middle, and its last x
## is where full grading ends. Beyond that the ground eases back to natural over
## `shoulder` metres. Vertices nearer the centre than half + `hide` are covered by a road
## surface and not drawn; `graded` marks the ground for the track material. With `open_ends`
## the corridor has no round caps: ground past either end of the line is left alone (a graded
## run that carries on as a raised deck must not leave a level shelf poking up beside it).
## `firm`: the stamp's flat middle (out to the profile's last point) is not averaged with other stamps' shoulders:
## a road's graded run stays level across its whole width (the road audit, 2 Dec 2026: the flood channel's shoulder
## pulled the dam road's east lane 0.29 m down).
func stamp(line: PackedVector3Array, half: PackedFloat32Array, profile: PackedVector2Array,
		shoulder: float, hide: float, graded := false, open_ends := false, firm := false) -> void:
	var reach := profile[profile.size() - 1].x + shoulder
	var best := {}      # vertex index -> [distance, centre height, half width]
	var count := maxi(1, line.size() - 1)
	# With open_ends: the planes square to the line through its two ends; nothing past them is stamped.
	var head := Vector2(line[0].x, line[0].z)
	var tail := Vector2(line[line.size() - 1].x, line[line.size() - 1].z)
	var head_dir := Vector2.ZERO
	var tail_dir := Vector2.ZERO
	if line.size() > 1:
		head_dir = (Vector2(line[1].x, line[1].z) - head).normalized()
		tail_dir = (tail - Vector2(line[line.size() - 2].x, line[line.size() - 2].z)).normalized()
	for k in count:
		var a := line[k]
		var b := line[mini(k + 1, line.size() - 1)]
		var r := maxf(half[k], half[mini(k + 1, line.size() - 1)]) + reach
		var i0 := maxi(0, floori((minf(a.x, b.x) - r - origin.x) / cell))
		var i1 := mini(nx, ceili((maxf(a.x, b.x) + r - origin.x) / cell))
		var j0 := maxi(0, floori((minf(a.z, b.z) - r - origin.z) / cell))
		var j1 := mini(nz, ceili((maxf(a.z, b.z) + r - origin.z) / cell))
		var ab := Vector2(b.x - a.x, b.z - a.z)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(origin.x + i * cell, origin.z + j * cell)
				if open_ends and ((p - head).dot(head_dir) < 0.0 or (p - tail).dot(tail_dir) > 0.0):
					continue
				var t := 0.0
				if ab.length_squared() > 0.0001:
					t = clampf((p - Vector2(a.x, a.z)).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var d := p.distance_to(Vector2(a.x, a.z) + ab * t)
				var v := j * (nx + 1) + i
				if not best.has(v) or d < best[v][0]:
					best[v] = [d, lerpf(a.y, b.y, t), lerpf(half[k], half[mini(k + 1, line.size() - 1)], t)]
	var edge := profile[profile.size() - 1].x
	for v in best:
		var e: Array = best[v]
		var out: float = e[0] - e[2]           # metres beyond the edge of the middle
		if out > edge + shoulder:
			continue
		var w := 1.0 - smoothstep(0.0, shoulder, out - edge)
		if firm and out <= edge:
			var f: Array = _firm.get(v, [0.0, 0])
			_firm[v] = [float(f[0]) + float(e[1]) + _across(profile, out), int(f[1]) + 1]
		_weight[v] += pow(w, 4.0)
		_target[v] += pow(w, 4.0) * (float(e[1]) + _across(profile, out))
		_open[v] *= 1.0 - w
		if out < hide:
			hidden[v] = 1
		if graded and w > 0.5:
			paint[v] = 1


func _across(profile: PackedVector2Array, out: float) -> float:
	if out <= profile[0].x:
		return profile[0].y
	for n in range(1, profile.size()):
		if out <= profile[n].x:
			var a := profile[n - 1]
			var b := profile[n]
			return lerpf(a.y, b.y, (out - a.x) / maxf(b.x - a.x, 0.0001))
	return profile[profile.size() - 1].y


## Applies the stamps. Where they overlap they are averaged with weights raised to the
## fourth power, so the flat middle of one (weight 1) wins over the shoulder of another
## and two shoulders meeting share evenly; the natural ground shows through as much as
## no stamp covers it.
func finish() -> void:
	for v in h.size():
		if _weight[v] <= 0.0:
			continue
		h[v] = lerpf(base[v], _target[v] / _weight[v], 1.0 - _open[v])
	for v in _firm:
		h[v] = float(_firm[v][0]) / float(_firm[v][1])
	_firm = {}
	_weight = PackedFloat32Array()
	_target = PackedFloat32Array()
	_open = PackedFloat32Array()
	normals.resize(h.size())
	for j in nz + 1:
		for i in nx + 1:
			var dx := _h(mini(i + 1, nx), j) - _h(maxi(i - 1, 0), j)
			var dz := _h(i, mini(j + 1, nz)) - _h(i, maxi(j - 1, 0))
			var sx := cell * float(mini(i + 1, nx) - maxi(i - 1, 0))
			var sz := cell * float(mini(j + 1, nz) - maxi(j - 1, 0))
			normals[j * (nx + 1) + i] = Vector3(-dx / sx, 1.0, -dz / sz).normalized()


func _h(i: int, j: int) -> float:
	return h[j * (nx + 1) + i]


func _vertex(i: int, j: int) -> Vector3:
	return Vector3(origin.x + i * cell, h[j * (nx + 1) + i], origin.z + j * cell)


# --- queries --------------------------------------------------------------------------

func covers(p: Vector3) -> bool:
	return p.x >= origin.x and p.z >= origin.z and p.x <= origin.x + nx * cell and p.z <= origin.z + nz * cell


## Height of the drawn (and solid) ground at p: the plane of the triangle under it.
func height_at(p: Vector3) -> float:
	return _sample(h, p)


## The same on the ground as it was before grading.
func natural_at(p: Vector3) -> float:
	return _sample(base, p)


func _sample(grid: PackedFloat32Array, p: Vector3) -> float:
	var fx := clampf((p.x - origin.x) / cell, 0.0, float(nx) - 0.0001)
	var fz := clampf((p.z - origin.z) / cell, 0.0, float(nz) - 0.0001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - float(i)
	var v := fz - float(j)
	var row := nx + 1
	var h00 := grid[j * row + i]
	var h10 := grid[j * row + i + 1]
	var h01 := grid[(j + 1) * row + i]
	var h11 := grid[(j + 1) * row + i + 1]
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)


## Face normal of the triangle under p.
func normal_at(p: Vector3) -> Vector3:
	var e := 0.25
	var dx := height_at(p + Vector3(e, 0, 0)) - height_at(p - Vector3(e, 0, 0))
	var dz := height_at(p + Vector3(0, 0, e)) - height_at(p - Vector3(0, 0, e))
	return Vector3(-dx / (2.0 * e), 1.0, -dz / (2.0 * e)).normalized()


## Rise over run of the ground at p (0 flat, 1 a 45 degree slope).
func slope_at(p: Vector3) -> float:
	var n := normal_at(p)
	return Vector2(n.x, n.z).length() / maxf(n.y, 0.001)


# --- meshes and collision -------------------------------------------------------------

## Builds the meshes and the collision. `looks` maps a material key to {"tex", "tint",
## and optionally "ambient", "affine"}; `choose` picks the key for one triangle from
## (face normal, mean height, graded[, centroid]) and returns "" to leave it out.
## Opt-in (the Downs; the Heights pass none and are built exactly as before): `split`, a Callable
## (vertex indices: PackedInt32Array, corners: PackedVector3Array) -> [[key, PackedVector3Array], ...], cuts one grid
## triangle into convex pieces lying on it, each with its own material, wound like the corners. Material edges then
## follow whatever lines the caller cuts along instead of stepping along the grid; the ground's shape does not change.
## A look may then carry "rot" (radians: the texture is turned about the vertical) and "tile" (metres per repeat).
func build(world, looks: Dictionary, choose: Callable, split := Callable()) -> void:
	_split = split
	_looks = looks
	for cj in range(0, nz, CHUNK):
		for ci in range(0, nx, CHUNK):
			_build_chunk(world, looks, choose, ci, cj)
	var shape := HeightMapShape3D.new()
	shape.map_width = nx + 1
	shape.map_depth = nz + 1
	var scaled := PackedFloat32Array()
	scaled.resize(h.size())
	for v in h.size():
		scaled[v] = h[v] / cell          # the shape is scaled by `cell` on every axis
	shape.map_data = scaled
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3(cell, cell, cell)
	var body := StaticBody3D.new()
	body.position = Vector3(origin.x + nx * cell / 2.0, 0.0, origin.z + nz * cell / 2.0)
	body.add_child(cs)
	add_child(body)


func _build_chunk(world, looks: Dictionary, choose: Callable, ci: int, cj: int) -> void:
	var batches := {}
	for j in range(cj, mini(cj + CHUNK, nz)):
		for i in range(ci, mini(ci + CHUNK, nx)):
			# The two triangles of the cell, split from (i + 1, j) to (i, j + 1).
			for tri in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1)],
					[Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]]:
				_triangle(batches, tri, choose)
	if batches.is_empty():
		return
	var mats: Array = []
	for key in batches:
		var look: Dictionary = looks[key]
		var m := ShaderMaterial.new()
		m.shader = world.SHADER
		m.set_shader_parameter("albedo_tex", look["tex"])
		m.set_shader_parameter("tint", look.get("tint", Color.WHITE))
		m.set_shader_parameter("fog_color", world.FOG)
		if look.has("ambient"):
			m.set_shader_parameter("ambient", look["ambient"])
		if look.has("affine"):
			m.set_shader_parameter("affine", look["affine"])
		var mi := MeshInstance3D.new()
		mi.mesh = (batches[key] as SurfaceTool).commit()
		mi.material_override = m
		add_child(mi)
		mats.append(m)
	var mid := Vector3(origin.x + (ci + CHUNK / 2.0) * cell, 0.0, origin.z + (cj + CHUNK / 2.0) * cell)
	mid.y = height_at(mid)
	chunks.append({"mats": mats, "centre": mid})


func _triangle(batches: Dictionary, tri: Array, choose: Callable) -> void:
	var idx: Array[int] = []
	var pts: Array[Vector3] = []
	var covered := 0
	var low := 0
	var graded := false
	for g: Vector2i in tri:
		var v := g.y * (nx + 1) + g.x
		idx.append(v)
		pts.append(_vertex(g.x, g.y))
		covered += hidden[v]
		graded = graded or paint[v] == 1
		if h[v] < UNDERWATER:
			low += 1
	if covered == 3 or low == 3:
		return
	if _split.is_valid():
		_pieces(batches, idx, pts)
		return
	var face := (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
	var mean := (pts[0].y + pts[1].y + pts[2].y) / 3.0
	# A `choose` that takes a fourth argument is also told where the triangle is (its centroid).
	var key: String = choose.call(face, mean, graded) if choose.get_argument_count() < 4 \
		else choose.call(face, mean, graded, (pts[0] + pts[1] + pts[2]) / 3.0)
	if key == "":
		return
	if not batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = st
	var st: SurfaceTool = batches[key]
	# Steep faces take their texture from the side, so cliffs are not smeared streaks.
	var side := absf(face.y) < STEEP
	var along_x := absf(face.z) > absf(face.x)
	# Wound so the face points up (Godot's front faces wind clockwise seen from the front).
	for n in [0, 1, 2]:
		var p := pts[n]
		var uv := Vector2(p.x, p.z) / TILE
		if side:
			uv = Vector2(p.x if along_x else p.z, -p.y) / TILE
		st.set_normal(normals[idx[n]])
		st.set_uv(uv)
		st.add_vertex(p)


## A `split` build: the pieces the caller cut this triangle into, fanned; normals from the corners' (barycentric).
func _pieces(batches: Dictionary, idx: Array[int], pts: Array[Vector3]) -> void:
	var face := (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
	var side := absf(face.y) < STEEP
	var along_x := absf(face.z) > absf(face.x)
	var a := Vector2(pts[0].x, pts[0].z)
	var e1 := Vector2(pts[1].x, pts[1].z) - a
	var e2 := Vector2(pts[2].x, pts[2].z) - a
	var det := e1.x * e2.y - e1.y * e2.x
	var n0 := normals[idx[0]]
	var n1 := normals[idx[1]]
	var n2 := normals[idx[2]]
	for piece: Array in _split.call(PackedInt32Array(idx), PackedVector3Array(pts)):
		var key: String = piece[0]
		var poly: PackedVector3Array = piece[1]
		if key == "" or poly.size() < 3:
			continue
		if not batches.has(key):
			var nst := SurfaceTool.new()
			nst.begin(Mesh.PRIMITIVE_TRIANGLES)
			batches[key] = nst
		var st: SurfaceTool = batches[key]
		var look: Dictionary = _looks[key]
		var tile: float = look.get("tile", TILE)
		var rot: float = look.get("rot", 0.0)
		var cr := cos(rot)
		var sr := sin(rot)
		for f in range(1, poly.size() - 1):
			var t0 := poly[0]
			var t1 := poly[f]
			var t2 := poly[f + 1]
			if (t1 - t0).cross(t2 - t0).length_squared() < 1e-8:
				continue
			for p: Vector3 in [t0, t1, t2]:
				var q := Vector2(p.x, p.z) - a
				var b1 := (q.x * e2.y - q.y * e2.x) / det
				var b2 := (e1.x * q.y - e1.y * q.x) / det
				var uv := Vector2(p.x * cr + p.z * sr, -p.x * sr + p.z * cr) / tile
				if side:
					uv = Vector2(p.x if along_x else p.z, -p.y) / tile
				st.set_normal((n0 * (1.0 - b1 - b2) + n1 * b1 + n2 * b2).normalized())
				st.set_uv(uv)
				st.add_vertex(p)


## Cuts a convex polygon by a field given at its points: [the part where the field is positive, the rest] (either may
## be empty). For `split` callers; the new points lie on the polygon's edges where the field crosses zero.
static func cut(poly: PackedVector3Array, vals: PackedFloat32Array) -> Array:
	var pos := PackedVector3Array()
	var neg := PackedVector3Array()
	var n := poly.size()
	var any_pos := false
	var any_neg := false
	for i in n:
		any_pos = any_pos or vals[i] > 0.0
		any_neg = any_neg or vals[i] <= 0.0
	if not any_neg:
		return [poly, neg]
	if not any_pos:
		return [pos, poly]
	for i in n:
		var j := (i + 1) % n
		var vi := vals[i]
		var vj := vals[j]
		if vi > 0.0:
			pos.append(poly[i])
		else:
			neg.append(poly[i])
		if (vi > 0.0) != (vj > 0.0):
			var m := poly[i].lerp(poly[j], vi / (vi - vj))
			pos.append(m)
			neg.append(m)
	return [pos, neg]


## Gives each chunk the lights nearest it from the island's pool.
func light(island) -> void:
	for c in chunks:
		island._light_materials(c["mats"], c["centre"], CHUNK * cell * 0.71 + 20.0, island.w.MAX_LIGHTS)
