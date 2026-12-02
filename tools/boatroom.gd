extends SceneTree
## Boat showroom (1 Dec 2026): builds boats.gd's boats on their own (no city, a few seconds) and saves pictures.
##   OUT=/tmp/boats.png BOATS=all VIEW=3q xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/boatroom.gd
## BOATS: "all" or kinds separated by commas ("zephran,warden"). VIEW: 3q (bow three-quarter, default), rear (stern
## three-quarter), side, front, top, low (three-quarter from under the waterline: the hull's bottom), helm (boat_drive.gd's
## HELM eye, looking ahead). Several views: "3q,side". One tile per boat and view, laid out in a contact sheet.
## TILE="480,300" sets a tile's size. STATS=1 prints each boat's triangles and build time. WATER=1 draws a dark plane
## at the waterline (y = 0, plus the foil lift for the hydrofoils is not applied: they are shown resting).
## A stand-in world gives boats.gd the mat() it needs and lights the boat with three lamps (key, fill, rim) plus its own.

const SHADER := preload("res://shaders/ps1.gdshader")
var Boats: GDScript
var Drive: GDScript

class Stand extends Node3D:
	const MAX_LIGHTS := 96
	var materials: Array[ShaderMaterial] = []

	func mat(tex: Texture2D, uv := Vector2.ONE, tint := Color.WHITE, emission := 0.0, _alpha_cut := 0.0) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("uv_scale", uv)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("emission", emission)
		m.set_shader_parameter("fog_color", Color(0.11, 0.06, 0.15))
		m.set_shader_parameter("fog_start", 400.0)
		materials.append(m)
		return m


var stand: Stand
var boats: Node3D
var cam: Camera3D
var jobs: Array = []
var tiles: Array[Image] = []
var tile := Vector2i(480, 300)
var current: Node3D = null
var wait := 0
var job := -1
var stats := false
var water := false


func _process(_delta: float) -> bool:
	if Boats == null:
		_setup()
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			tiles.append(root.get_texture().get_image())
		return false
	job += 1
	if job >= jobs.size():
		_save()
		return true
	_show(jobs[job][0], jobs[job][1])
	wait = 4
	return false


func _setup() -> void:
	Boats = load("res://scripts/boats.gd")
	Drive = load("res://scripts/boat_drive.gd")
	if not Boats.can_instantiate():
		print("BOATROOM: boats.gd does not compile")
		quit(1)
		return
	if OS.get_environment("TILE") != "":
		var t := OS.get_environment("TILE").split_floats(",")
		tile = Vector2i(int(t[0]), int(t[1]))
	root.size = tile
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	stats = OS.get_environment("STATS") != ""
	water = OS.get_environment("WATER") != ""
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.07, 0.13)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	stand = Stand.new()
	root.add_child(stand)
	boats = Boats.new()
	boats.w = stand
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 600.0
	root.add_child(cam)
	cam.make_current()
	var want := OS.get_environment("BOATS")
	var kinds: Array = []
	if want == "" or want == "all":
		kinds = ["skimmer", "bargehand", "netwinch", "warden", "zephran"]
	else:
		for k in want.split(","):
			kinds.append(k.strip_edges())
	var views := (OS.get_environment("VIEW") if OS.get_environment("VIEW") != "" else "3q").split(",")
	for k in kinds:
		for v in views:
			jobs.append([k, v.strip_edges()])


func _show(kind: String, view: String) -> void:
	for c in stand.get_children():
		c.queue_free()
	stand.materials.clear()
	var t0 := Time.get_ticks_usec()
	var b: Dictionary = boats._make(kind, 0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var body: Node3D = b["body"]
	stand.add_child(body)
	current = body
	var k: Dictionary = Boats.KINDS[kind]
	var aabb := _bounds(body)
	if stats:
		print("BOATROOM %-10s %6d triangles  %7.1f ms  size %s  len %.2f beam %.2f" % [kind, _triangles(body), ms,
			str(aabb.size.snappedf(0.01)), float(k["len"]), float(k["beam"])])
	var floor_mat := stand.mat(_flat_tex(Color(0.10, 0.10, 0.12)))
	if view != "low":
		_slab(Vector3(0, aabb.position.y - 0.03, 0), Vector3(80, 0.04, 80), floor_mat)
	if water and view != "low":
		var wm := stand.mat(_flat_tex(Color(0.05, 0.07, 0.08)))
		_slab(Vector3(0, -0.01, 0), Vector3(80, 0.02, 80), wm)
	var centre := aabb.get_center()
	var reach := maxf(aabb.size.z, aabb.size.x) * 1.15 + 1.2
	var dir := Vector3(1.0, 0.42, 1.25)
	match view:
		"rear": dir = Vector3(-1.0, 0.42, -1.2)
		"side": dir = Vector3(1.0, 0.1, 0.0)
		"front": dir = Vector3(0.0, 0.2, 1.0)
		"top": dir = Vector3(0.3, 2.2, 0.5)
		"low": dir = Vector3(1.0, -0.35, 1.1)
	cam.fov = 40.0
	cam.near = 0.05
	cam.position = centre + dir.normalized() * reach
	cam.look_at(centre, Vector3.UP)
	if view == "helm":
		var helm: Dictionary = Drive.HELM[kind]
		cam.position = helm["eye"]
		cam.rotation = Vector3(0.0, PI, 0.0)
		cam.fov = 72.0
	var span := maxf(aabb.size.z, 8.0)
	var lights := [
		[centre + Vector3(span * 0.4, span * 0.45 + 2.0, span * 0.4), Vector3(1.0, 0.92, 0.85) * 1.6],
		[centre + Vector3(-span * 0.5, span * 0.25 + 1.0, span * 0.2), Vector3(0.45, 0.6, 1.0) * 1.0],
		[centre + Vector3(span * 0.05, span * 0.3 + 1.0, -span * 0.55), Vector3(1.0, 0.35, 0.75) * 1.2],
	]
	var pos := PackedVector3Array()
	var col := PackedVector3Array()
	for l in b["lamps"]:
		pos.append(l[0])
		col.append(l[1])
	for l in lights:
		pos.append(l[0])
		col.append(l[1])
	var count := pos.size()
	while pos.size() < Stand.MAX_LIGHTS:
		pos.append(Vector3.ZERO)
		col.append(Vector3.ZERO)
	for m in stand.materials + (b["mats"] as Array):
		m.set_shader_parameter("light_pos", pos)
		m.set_shader_parameter("light_col", col)
		m.set_shader_parameter("light_count", count)
		m.set_shader_parameter("light_radius", maxf(14.0, span * 1.1))


func _slab(pos: Vector3, size: Vector3, m: ShaderMaterial) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	stand.add_child(mi)


func _flat_tex(c: Color) -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _triangles(n: Node) -> int:
	var count := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(s)
			var idx = a[Mesh.ARRAY_INDEX]
			count += (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return count


func _save() -> void:
	var out := OS.get_environment("OUT")
	if out == "" or tiles.is_empty():
		return
	var cols := mini(int(OS.get_environment("COLS")) if OS.get_environment("COLS") != "" else 4, tiles.size())
	var rows := (tiles.size() + cols - 1) / cols
	var sheet := Image.create(cols * tile.x, rows * tile.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.04, 0.07))
	for i in tiles.size():
		var img := tiles[i]
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % cols) * tile.x, (i / cols) * tile.y))
	sheet.save_png(out)
	print("BOATROOM: saved %d tiles to %s" % [tiles.size(), out])
