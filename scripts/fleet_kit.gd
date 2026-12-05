extends RefCounted
## The fleet's own road cars as plain scenery meshes (5 Dec 2026; the user: "turn all the cars into our models ...
## give them colors I don't have. Don't swap any super cars"). traffic.gd's moving cars and the parked cars on the
## boulevards and car parks are drawn with them instead of the stand-in saloon / lorry / kei boxes.
##
## `model(world, name, lit)` builds that vehicles.gd recipe once through car.gd in white (no cabin, no hover kit:
## scenery is seen from outside), takes every drawn mesh under it with cheap wheels, and merges it into a "paint" mesh
## (tinted per instance) and a "plain" one, in the car's own frame. Cached per (name, lit) for the run. `lit` lights
## the lamps (moving traffic); parked cars keep car.gd's parked glow. Paints come from `paints()`: colours no player
## vehicle wears (every vehicles.gd paint at least PAINT_GAP away in RGB), muted per the look rules. Models are
## SCENERY: everything but the super cars (VESPER GT, LANCE, STRIX), the bike and the buggy, and the aircraft.
## Draws from its own RNG only (car.gd takes the RNG it is handed), so nothing in the city moves.

const Vehicles := preload("res://scripts/vehicles.gd")
const Shape := preload("res://scripts/car_shape.gd")
const FleetKit := preload("res://scripts/fleet_kit.gd")

## Road cars used as scenery, with how many parked bays / traffic cars of each kind to draw (weights) and whether it
## counts as a heavy vehicle (traffic's slow-lane "lorry" class).
const SCENERY := {
	"MERIDIAN": {"weight": 5, "heavy": false},
	"MARSHAL": {"weight": 3, "heavy": false},
	"PIP": {"weight": 3, "heavy": false},
	"BASTION": {"weight": 2, "heavy": false},
	"RIDGE": {"weight": 2, "heavy": false},
	"BRUNT": {"weight": 2, "heavy": true},
	"CARRIER": {"weight": 3, "heavy": true},
	"LOOP 9": {"weight": 1, "heavy": true},
}
## The ones that park in a bay (LOOP 9 is longer than a bay, the CARRIER as wide as one).
const PARKED := ["MERIDIAN", "MARSHAL", "PIP", "BASTION", "RIDGE", "BRUNT"]
## Kept off the street: the user's super cars, and the vehicles that are not cars.
const NOT_SCENERY := ["VESPER GT", "LANCE", "STRIX", "KESTREL", "DUNE RAT"]

## Candidate paints (grounded: muted, mid to dark), filtered at run time against the fleet's own paints.
const CANDIDATES := [
	Color(0.42, 0.44, 0.40), Color(0.20, 0.24, 0.30), Color(0.52, 0.47, 0.38), Color(0.30, 0.18, 0.16),
	Color(0.16, 0.22, 0.17), Color(0.60, 0.58, 0.52), Color(0.12, 0.12, 0.13), Color(0.35, 0.30, 0.42),
	Color(0.48, 0.30, 0.18), Color(0.26, 0.34, 0.38), Color(0.55, 0.20, 0.22), Color(0.70, 0.66, 0.56),
	Color(0.24, 0.20, 0.14), Color(0.38, 0.42, 0.30),
]
const PAINT_GAP := 0.14
const LAMP_LIT := 1.0              # car.gd's shader "glow" for lit head and tail lamps on moving traffic

static var _cache := {}
static var _paints: Array = []
static var _sizes := {}


## Colours no vehicle in vehicles.gd wears (body paint and its two-tone `lower`, if any).
static func paints() -> Array:
	if not _paints.is_empty():
		return _paints
	var own: Array[Color] = []
	for r in Vehicles.all():
		own.append(r["paint"])
		var skin: Dictionary = r.get("skin", {})
		if skin.get("lower", null) is Color:
			own.append(skin["lower"])
	for c in CANDIDATES:
		var clear := true
		for o in own:
			var d := Vector3(c.r - o.r, c.g - o.g, c.b - o.b).length()
			if d < PAINT_GAP:
				clear = false
				break
		if clear:
			_paints.append(c)
	return _paints


static func recipe(name: String) -> Dictionary:
	for r in Vehicles.all():
		if r["name"] == name:
			return r
	return {}


## Road car `name` as scenery: {"paint": ArrayMesh (the body's painted surfaces, built white, to be tinted by a
## MultiMesh instance colour), "plain": ArrayMesh (glass, trim, wheels, lamps: never tinted), "length", "width",
## "height"}. `lit` lights head and tail lamps (moving traffic); parked cars get car.gd's parked glow.
## Built once per (name, lit) for the run; one set of textures per model whatever the colour.
static func model(world, name: String, lit := false) -> Dictionary:
	var key := "%s|%s" % [name, lit]
	if _cache.has(key):
		return _cache[key]
	var car: CharacterBody3D = build_raw(world, name, Color.WHITE, hash(name))
	var painted: Array = car.get_meta("paint_mats", [])
	var lamp_glow: float = LAMP_LIT if lit else 0.25
	var tail_glow: float = LAMP_LIT if lit else 0.45
	var lamps := {car._lamp_mat: lamp_glow, car._tail_mat: tail_glow}
	var out := {
		"paint": _merge(car, func(m): return painted.has(m), lamps),
		"plain": _merge(car, func(m): return not painted.has(m), lamps),
		"length": float(car._length),
		"width": float(car.half_width) * 2.0,
	}
	var aabb: AABB = (out["plain"] as ArrayMesh).get_aabb().merge((out["paint"] as ArrayMesh).get_aabb())
	out["width"] = maxf(out["width"], aabb.size.x)
	out["height"] = aabb.size.y
	var shim = car.get_meta("shim")
	car.free()
	shim.free()
	_cache[key] = out
	return out


## The vehicle itself, built through a Shim on `world` (caller frees it and its meta "shim").
static func build_raw(world, name: String, paint: Color, seed := 1) -> CharacterBody3D:
	var r: Dictionary = recipe(name).duplicate(true)
	r["paint"] = paint
	r["no_cabin"] = true
	r["hover"] = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var shim := Shim.new()
	shim.w = world
	var car: CharacterBody3D = load("res://scripts/car.gd").new()
	car.build(shim, rng, r)
	car.set_meta("shim", shim)
	return car


## Every visible mesh under the car whose material passes `keep`, in the car's frame, merged per material. Wheels
## are swapped for the cheap 12-sided one. `glows`: material -> the "glow" its copy gets.
static func _merge(car: Node3D, keep: Callable, glows: Dictionary) -> ArrayMesh:
	var by_mat := {}            # material -> SurfaceTool
	var stack: Array = [car]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D) or not (n as MeshInstance3D).visible:
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := _local(car, mi)
		var src: Mesh = mi.mesh
		if mi.get_parent() != null and mi.get_parent().has_meta("radius"):
			# A wheel: the cheap 12-sided one (the full lathed wheel is 700-1100 triangles).
			src = Shape.wheel_lite(float(mi.get_parent().get_meta("radius")), mi.mesh.get_aabb().size.x)
		for s in src.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override != null else mi.get_active_material(s)
			if mat == null or not keep.call(mat):
				continue
			if not by_mat.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[mat] = st
			(by_mat[mat] as SurfaceTool).append_from(src, s, xf)
	var mesh := ArrayMesh.new()
	for mat in by_mat:
		var arrays := (by_mat[mat] as SurfaceTool).commit_to_arrays()
		# Every vertex white, so a MultiMesh's instance colour is the paint (and plain parts stay as drawn).
		var cols := PackedColorArray()
		cols.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		cols.fill(Color.WHITE)
		arrays[Mesh.ARRAY_COLOR] = cols
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat is ShaderMaterial:
			var m: ShaderMaterial = (mat as ShaderMaterial).duplicate()
			if glows.has(mat):
				m.set_shader_parameter("glow", glows[mat])
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return mesh


## A node's transform in the car's frame, from the parent chain (the car is not in a tree).
static func _local(car: Node3D, n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != car:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## Triangles of a model.
static func triangles(mesh: ArrayMesh) -> int:
	var t := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var ix = a[Mesh.ARRAY_INDEX]
		t += ((ix as PackedInt32Array).size() if ix != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


## What car.gd asks of its world while building: materials from the real world (so they are lit and fogged like the
## city's), boxes as plain meshes under the given parent.
class Shim extends Node3D:
	var w
	func mat(tex: Texture2D, uv := Vector2.ONE, tint := Color.WHITE, emission := 0.0, alpha_cut := 0.0) -> ShaderMaterial:
		return w.mat(tex, uv, tint, emission, alpha_cut) if alpha_cut > 0.0 else w.mat(tex, uv, tint, emission)
	func face_uv(tiles_x: float, tiles_y: float) -> Vector2:
		return w.face_uv(tiles_x, tiles_y)
	func box(pos: Vector3, size: Vector3, material: ShaderMaterial, _collide := false, parent: Node = self, _cell := 2.0) -> Node3D:
		var mesh := BoxMesh.new()
		mesh.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = material
		mi.position = pos
		parent.add_child(mi)
		return mi


## Draws many scenery cars of the SCENERY models: near the camera the full model (one MultiMesh for the painted
## surfaces, instance colour = paint, and one for the rest), further off traffic_mesh.gd's cheap saloon or van in the
## model's size and paint (with lamp boxes when `lit`). Each frame: `begin(focus)`, `add(model, xf, paint)` per car,
## `finish()`. Instances are packed (visible_instance_count), so nothing hidden is drawn.
class Drawer extends Node3D:
	const TrafficMesh := preload("res://scripts/traffic_mesh.gd")
	var w
	var lit := false
	var near := 60.0
	var far := 1e9
	var model_names: Array = []
	var dims: Array = []                     # per model: [length, width, height]
	var near_paint: Array[MultiMesh] = []
	var near_plain: Array[MultiMesh] = []
	var far_body: Array[MultiMesh] = []
	var far_lamp: Array[MultiMesh] = []
	var nodes: Array[MultiMeshInstance3D] = []
	var near_used := PackedInt32Array()
	var far_used := PackedInt32Array()
	var mats: Array[ShaderMaterial] = []     # every material drawn: the caller relights them (island._light_materials)
	var focus := Vector3.ZERO
	var near_n := 0
	var far_n := 0

	## Builds the models (their sizes are in `dims` at once); `size_to` makes the MultiMeshes.
	func setup(world, names: Array, lamps_lit: bool, near_m: float, far_m := 1e9) -> void:
		w = world
		lit = lamps_lit
		near = near_m
		far = far_m
		model_names = names
		for m in names.size():
			var md: Dictionary = FleetKit.model(w, names[m], lit)
			dims.append([md["length"], md["width"], md["height"]])
		near_used.resize(names.size())
		far_used.resize(names.size())

	## `caps`: per model, the most cars of it that will ever be added.
	func size_to(caps: Array) -> void:
		var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		var flat := ImageTexture.create_from_image(white)
		var body_mat: ShaderMaterial = w.mat(flat)
		body_mat.set_shader_parameter("ambient", Vector3(0.45, 0.42, 0.52))
		var lamp_mat: ShaderMaterial = w.mat(flat, Vector2.ONE, Color.WHITE, 1.0)
		mats.append(body_mat)
		for m in model_names.size():
			var md: Dictionary = FleetKit.model(w, model_names[m], lit)
			var cap: int = caps[m]
			near_paint.append(_multi(md["paint"], cap, true, null))
			near_plain.append(_multi(md["plain"], cap, false, null))
			for mesh in [md["paint"], md["plain"]]:
				for s in (mesh as ArrayMesh).get_surface_count():
					mats.append((mesh as ArrayMesh).surface_get_material(s))
			var tm = TrafficMesh.new()
			var heavy: bool = FleetKit.SCENERY[model_names[m]]["heavy"]
			var cheap: ArrayMesh = tm.lorry(md["length"], md["width"], md["height"]) if heavy else tm.car(md["length"], md["width"], md["height"])
			far_body.append(_multi(cheap, cap, true, body_mat))
			far_lamp.append(_multi(_lamp_mesh(md["length"], md["width"], heavy), cap, false, lamp_mat) if lit else null)

	func _multi(mesh: Mesh, cap: int, colours: bool, mat: ShaderMaterial) -> MultiMesh:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = colours
		mm.mesh = mesh
		mm.instance_count = maxi(cap, 1)
		mm.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if mat != null:
			node.material_override = mat
		add_child(node)
		nodes.append(node)
		return mm

	## Two white lamps at the front, two red at the back, standing just clear of the cheap body.
	func _lamp_mesh(length: float, width: float, heavy: bool) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half := length / 2.0 + 0.04
		var y := 0.8 if heavy else 0.55
		var box := BoxMesh.new()
		box.size = Vector3(0.45, 0.2, 0.1)
		for x in [-1.0, 1.0]:
			for end in [[half, Color(1.0, 0.95, 0.8)], [-half, Color(1.0, 0.1, 0.08)]]:
				st.set_color(end[1])
				var a := box.get_mesh_arrays()
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
				for q in a[Mesh.ARRAY_INDEX]:
					st.set_color(end[1])
					st.set_normal(nm[q])
					st.set_uv(uv[q])
					st.add_vertex(v[q] + Vector3(x * width * 0.33, y, end[0]))
		return st.commit()

	func begin(at: Vector3) -> void:
		focus = at
		near_used.fill(0)
		far_used.fill(0)
		near_n = 0
		far_n = 0

	func add(m: int, xf: Transform3D, paint: Color) -> void:
		var d := xf.origin.distance_squared_to(focus)
		if d < near * near:
			var k := near_used[m]
			near_paint[m].set_instance_transform(k, xf)
			near_paint[m].set_instance_color(k, paint)
			near_plain[m].set_instance_transform(k, xf)
			near_used[m] = k + 1
			near_n += 1
		elif d < far * far:
			var k := far_used[m]
			far_body[m].set_instance_transform(k, xf)
			far_body[m].set_instance_color(k, paint)
			if far_lamp[m] != null:
				far_lamp[m].set_instance_transform(k, xf)
			far_used[m] = k + 1
			far_n += 1

	## `bounds`: what the far cars may cover (the near ones are within `near` of the focus).
	func finish(bounds: AABB) -> void:
		var near_box := AABB(focus - Vector3(near + 8.0, near + 8.0, near + 8.0), Vector3.ONE * (2.0 * near + 16.0))
		var i := 0
		for m in model_names.size():
			near_paint[m].visible_instance_count = near_used[m]
			near_plain[m].visible_instance_count = near_used[m]
			far_body[m].visible_instance_count = far_used[m]
			if far_lamp[m] != null:
				far_lamp[m].visible_instance_count = far_used[m]
		for node in nodes:
			var mm := node.multimesh
			node.custom_aabb = near_box if (near_paint.has(mm) or near_plain.has(mm)) else bounds
			node.visible = mm.visible_instance_count > 0
