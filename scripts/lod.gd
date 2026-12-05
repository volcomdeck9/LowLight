extends Node
## Distance detail (4 Dec 2026): once the world is built, every static batch mesh that has no visibility range of its
## own (the island's chunks, the ward, the kits, the roads; the outlands districts already tier themselves) gets one
## by how fine its triangles are. Low small-part batches (street furniture, signs, ground floors, rooftop clutter,
## trim) go at NEAR, other parts at MID, big surfaces (facades, roads, roofs, ground) always stay. Flying high or far out, the
## city drops to its buildings and lit windows. Godot measures the distance to each mesh's bounding-box centre.
## Reads the finished world only: no random numbers, nothing moves. `LOWLIGHT_LOD=off` leaves everything drawn;
## `LOWLIGHT_LOD_STATS=1` prints how many batches and triangles went in each tier.

const FINE := 1.2              # mean triangle area (m2) under which a low batch is small parts
const BIG := 2.5               # ... at or over which it is big surfaces (facades, roads, roofs: subdivided ~2 m)
const LOW := 25.0              # a small-part batch taller than this (crowns, masts) goes at MID, not NEAR
const NEAR := 420.0            # small parts drawn to this distance (m)
const MID := 950.0             # mid-size parts to this
const MARGIN := 30.0
const MIN_SPAN := 24.0         # meshes smaller than this are props or vehicles, left alone
const SAMPLE := 3000           # triangles read per surface to judge it

var stats := {"near": [0, 0], "mid": [0, 0], "keep": [0, 0]}


func setup(world: Node) -> void:
	if OS.get_environment("LOWLIGHT_LOD") == "off":
		return
	var t0 := Time.get_ticks_msec()
	_walk(world)
	if OS.get_environment("LOWLIGHT_LOD_STATS") != "":
		print("LOD: near %d meshes %d tris, mid %d / %d, kept %d / %d, %d ms" % [stats["near"][0], stats["near"][1],
			stats["mid"][0], stats["mid"][1], stats["keep"][0], stats["keep"][1], Time.get_ticks_msec() - t0])


func _walk(n: Node) -> void:
	# Anything that moves (vehicles, boats, people, the sea) is a body or has its own script: skip that branch.
	if n is PhysicsBody3D and not (n is StaticBody3D):
		return
	if n.name == "Sea" or n.name == "Mainland":
		return
	if n is MeshInstance3D:
		_judge(n)
	for c in n.get_children():
		_walk(c)


func _judge(mi: MeshInstance3D) -> void:
	if mi.visibility_range_end > 0.0 or not (mi.mesh is ArrayMesh) or mi.skeleton != NodePath("") and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
		return
	var span := mi.mesh.get_aabb().size
	if maxf(span.x, span.z) < MIN_SPAN:
		return
	var area := 0.0
	var count := 0
	var total := 0
	for s in mi.mesh.get_surface_count():
		var arr: Array = mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).is_empty():
			idx = null
		var n_tri: int = (idx.size() if idx != null else v.size()) / 3
		total += n_tri
		var step := maxi(1, n_tri / SAMPLE)
		var t := 0
		while t < n_tri:
			var a: Vector3
			var b: Vector3
			var c: Vector3
			if idx != null:
				a = v[idx[t * 3]]
				b = v[idx[t * 3 + 1]]
				c = v[idx[t * 3 + 2]]
			else:
				a = v[t * 3]
				b = v[t * 3 + 1]
				c = v[t * 3 + 2]
			area += (b - a).cross(c - a).length() * 0.5
			count += 1
			t += step
	if count == 0:
		return
	var mean := area / count
	var tier := "keep"
	var glow := mi.material_override is ShaderMaterial and float((mi.material_override as ShaderMaterial).get_shader_parameter("emission") if (mi.material_override as ShaderMaterial).get_shader_parameter("emission") != null else 0.0) > 0.0
	if mean < FINE and not glow and span.y < LOW:   # glowing bits and tall parts read from the air: MID at least
		tier = "near"
		mi.visibility_range_end = NEAR
	elif mean < BIG:
		tier = "mid"
		mi.visibility_range_end = MID
	if tier != "keep":
		mi.visibility_range_end_margin = MARGIN
	if OS.get_environment("LOWLIGHT_LOD_STATS") == "2":
		print("LODK %s|%s|%.2f|%d|%.0f" % [str(mi.get_meta("key", "")), str(mi.get_parent().name), mean, total, span.y])
	stats[tier][0] += 1
	stats[tier][1] += total
