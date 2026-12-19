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
## Far copies of the island's chunk batches (18 Dec 2026, as kiln.gd's): the batches of GROUP x GROUP chunks that share
## a material and a tier are also built as one mesh, drawn from SWAP (from the group's centre) instead of the per-chunk
## meshes, which become its children through `visibility_parent`, so exactly one of the two shows. The far copy's
## material is a copy of its first child's (normal map, wet and all) lit by the union of its children's lights.
## `LOWLIGHT_HLOD=off` leaves them out.
const GROUP := 2
const SWAP := 320.0

var stats := {"near": [0, 0], "mid": [0, 0], "keep": [0, 0]}


func setup(world: Node) -> void:
	if OS.get_environment("LOWLIGHT_LOD") == "off":
		return
	var t0 := Time.get_ticks_msec()
	_walk(world)
	if OS.get_environment("LOWLIGHT_HLOD") != "off" and world.get("island") != null:
		_far_copies(world, world.island)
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


func _far_copies(world: Node, island: Node) -> void:
	var span: float = world.PITCH * island.CHUNK * GROUP
	var groups := {}   # [cell, key, range] -> [MeshInstance3D]
	for c in island.get_children():
		if not (c is MeshInstance3D) or not c.has_meta("key") or c.visibility_parent != NodePath(""):
			continue
		var mi := c as MeshInstance3D
		if not (mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() != 1 or not (mi.material_override is ShaderMaterial):
			continue
		var at: Vector3 = mi.transform * mi.mesh.get_aabb().get_center()
		var g := [Vector2i(floori(at.x / span), floori(at.z / span)), str(mi.get_meta("key")), mi.visibility_range_end]
		if not groups.has(g):
			groups[g] = []
		groups[g].append(mi)
	var made := 0
	var kids := 0
	for g in groups:
		var list: Array = groups[g]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		var lights := {}   # light position -> colour, from every child's list
		var first: MeshInstance3D = list[0]
		var centre := Vector3.ZERO
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
			centre += mi.transform * mi.mesh.get_aabb().get_center()
			var m := mi.material_override as ShaderMaterial
			var lp = m.get_shader_parameter("light_pos")
			var lc = m.get_shader_parameter("light_col")
			var n := int(m.get_shader_parameter("light_count")) if m.get_shader_parameter("light_count") != null else 0
			for i in mini(n, lp.size() if lp != null else 0):
				lights[lp[i]] = lc[i]
		centre /= float(list.size())
		var fm := (first.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		var order: Array = lights.keys()
		order.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(centre) < b.distance_squared_to(centre))
		var p := PackedVector3Array()
		var c := PackedVector3Array()
		for i in world.MAX_LIGHTS:
			p.append(order[i] if i < order.size() else Vector3.ZERO)
			c.append(lights[order[i]] if i < order.size() else Vector3.ZERO)
		fm.set_shader_parameter("light_pos", p)
		fm.set_shader_parameter("light_col", c)
		fm.set_shader_parameter("light_count", mini(order.size(), world.MAX_LIGHTS))
		var far := MeshInstance3D.new()
		far.name = "far_" + str(g[1])
		far.mesh = st.commit()
		far.material_override = fm
		far.set_meta("far_copy", true)
		far.visibility_range_begin = SWAP
		far.visibility_range_end = float(g[2])
		far.visibility_range_end_margin = first.visibility_range_end_margin
		island.add_child(far)
		for mi: MeshInstance3D in list:
			mi.visibility_parent = mi.get_path_to(far)
		far.set_meta("far_kids", list)   # garage_cut.gd unlinks them while it swaps a mesh
		made += 1
		kids += list.size()
	if OS.get_environment("LOWLIGHT_LOD_STATS") != "":
		print("LOD: far copies %d over %d chunk batches" % [made, kids])
