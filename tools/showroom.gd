extends SceneTree
## Vehicle showroom: builds vehicles from vehicles.gd on their own (no city, a few seconds) and saves pictures.
##   OUT=/tmp/cars.png CARS=all VIEW=3q xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/showroom.gd
## CARS: "all", or indices / names separated by commas ("0,10", "VESPER GT,HALCYON").
## VIEW: 3q (front three-quarter, default), rear (rear three-quarter), side, front, top, nose (close on the nose), wheel (close on the
## front wheel), seat (the driver's eye, as LOWLIGHT_VIEW=cabin), seatl / seatr (the same turned 60 degrees left / right). Several views: "3q,rear". One tile per vehicle and view, laid out in a contact sheet.
## HOVER=1 poses road cars in hover (wheels folded flat, body floating). LAMPS=1 lights the lamps and opens pop-ups.
## TILE="480,300" sets a tile's size. STATS=1 prints each vehicle's triangle count and build time.
## A stand-in world gives car.gd the mat()/box()/face_uv() it needs and lights the vehicle with three
## lamps (key, fill, rim) through the shader's per-vertex light list, as the street lamps would.

const SHADER := preload("res://shaders/ps1.gdshader")
var Car: GDScript          # loaded once the Game autoload is up (car.gd refers to it)
var Vehicles: GDScript


class Stand extends Node3D:
	var materials: Array[ShaderMaterial] = []

	func mat(tex: Texture2D, uv := Vector2.ONE, tint := Color.WHITE, emission := 0.0) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("uv_scale", uv)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("emission", emission)
		m.set_shader_parameter("fog_color", Color(0.11, 0.06, 0.15))
		m.set_shader_parameter("fog_start", 200.0)
		materials.append(m)
		return m

	func face_uv(tiles_x: float, tiles_y: float) -> Vector2:
		return Vector2(3.0 * tiles_x, 2.0 * tiles_y)

	func box(pos: Vector3, size: Vector3, material: ShaderMaterial, _collide := false, parent: Node = self, _cell := 2.0) -> Node3D:
		var mesh := BoxMesh.new()
		mesh.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = material
		mi.position = pos
		parent.add_child(mi)
		return mi


var stand: Stand
var cam: Camera3D
var jobs: Array = []        # [recipe index, view]
var tiles: Array[Image] = []
var tile := Vector2i(480, 300)
var current: Node3D = null
var wait := 0
var job := -1
var stats := false


func _initialize() -> void:
	pass


func _setup() -> void:
	Car = load("res://scripts/car.gd")
	Vehicles = load("res://scripts/vehicles.gd")
	if not Car.can_instantiate():
		print("SHOWROOM: car.gd does not compile")
		quit(1)
	if OS.get_environment("TILE") != "":   # (split_floats on an empty string crashes 4.5)
		var t := OS.get_environment("TILE").split_floats(",")
		tile = Vector2i(int(t[0]), int(t[1]))
	root.size = tile
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	stats = OS.get_environment("STATS") != ""
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.07, 0.13)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	stand = Stand.new()
	root.add_child(stand)
	cam = Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.make_current()
	var all: Array = Vehicles.all()
	var want := OS.get_environment("CARS")
	var picks: Array[int] = []
	if want == "" or want == "all":
		for i in all.size():
			picks.append(i)
	else:
		for part in want.split(","):
			part = part.strip_edges()
			if part.is_valid_int():
				picks.append(int(part))
			else:
				for i in all.size():
					if all[i]["name"] == part:
						picks.append(i)
	var views := (OS.get_environment("VIEW") if OS.get_environment("VIEW") != "" else "3q").split(",")
	for i in picks:
		for v in views:
			jobs.append([i, v.strip_edges()])


func _process(_delta: float) -> bool:
	if Car == null:
		_setup()
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			tiles.append(root.get_texture().get_image())
		return false
	if current != null:
		current.queue_free()
		current = null
	job += 1
	if job >= jobs.size():
		_save()
		return true
	_show(jobs[job][0], jobs[job][1])
	wait = 4
	return false


func _show(index: int, view: String) -> void:
	for c in stand.get_children():
		c.queue_free()
	stand.materials.clear()
	var recipe: Dictionary = (Vehicles.all() as Array)[index]
	var car: CharacterBody3D = Car.new()
	stand.add_child(car)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var t0 := Time.get_ticks_usec()
	car.build(stand, rng, recipe)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	car.set_physics_process(false)
	car.cam.current = false
	if OS.get_environment("LAMPS") == "1":
		for p in car._pods:
			p[0].rotation.x = float(p[1]) - car.POD_OPEN
		if car._lamp_mat != null:
			car._lamp_mat.set_shader_parameter("glow", car.LAMP_GLOW[1])
	if OS.get_environment("HOVER") == "1" and car.hover_able:
		# HOVER=1: a road car posed in hover, wheels folded flat and the body floating (car.gd `_fold_wheels`).
		car.hovering = true
		car.hover_f = 1.0
		car._fold_wheels(0.0)
		car.shell.position.y = car.HOVER_LIFT
	current = car
	# Floor: a dark wet slab under the vehicle.
	var floor_mat := stand.mat(_flat_tex(Color(0.10, 0.10, 0.12)))
	stand.box(Vector3(0, -0.02, 0), Vector3(16, 0.04, 16), floor_mat)
	var aabb := _bounds(car)
	if stats:
		print("%-12s %6d triangles  %5.1f ms  %s" % [recipe["name"], _triangles(car), ms, str(aabb.size.snappedf(0.01))])
	var centre := aabb.get_center()
	var reach := maxf(aabb.size.z, aabb.size.x) * 1.15 + 1.2
	var dir := Vector3(1.0, 0.42, 1.25)
	match view:
		"rear": dir = Vector3(-1.0, 0.42, -1.2)
		"side": dir = Vector3(1.0, 0.12, 0.0)
		"front": dir = Vector3(0.0, 0.2, 1.0)
		"top": dir = Vector3(0.3, 2.2, 0.5)
		"wheel": dir = Vector3(1.0, 0.25, 0.55)
		"nose": dir = Vector3(0.75, 0.45, 1.0)
		"chin": dir = Vector3(0.35, 0.05, 1.0)
	var look := centre
	if view == "nose" or view == "chin":   # close on the nose: bonnet, lamps and bumper (chin: from low down)
		look = Vector3(0.0, aabb.position.y + aabb.size.y * 0.3, aabb.end.z - 0.4)
		reach = 3.0
	if view == "wheel":
		var wheels: Array = recipe.get("wheels", [])
		if not wheels.is_empty():
			var wh: Array = wheels[0]
			look = Vector3(wh[1], wh[2], wh[0])
			reach = 2.4
	cam.position = look + dir.normalized() * reach
	cam.look_at(look, Vector3.UP)
	if view.begins_with("seat") and car.cockpit_cam != null:   # seat: the driver's eye; seatl / seatr turned 60 degrees
		cam.global_transform = car.cockpit_cam.global_transform
		if view == "seatl":
			cam.rotate_y(deg_to_rad(60.0))
		elif view == "seatr":
			cam.rotate_y(deg_to_rad(-60.0))
		cam.fov = car.cockpit_cam.fov
		cam.near = 0.05
	else:
		cam.fov = 40.0
	# Three lamps (key, fill, rim) through the shader's light list.
	var lights := [
		[centre + Vector3(4.0, 4.5, 4.0), Vector3(1.0, 0.92, 0.85) * 1.6],
		[centre + Vector3(-5.0, 2.5, 2.0), Vector3(0.45, 0.6, 1.0) * 1.0],
		[centre + Vector3(0.5, 3.0, -5.5), Vector3(1.0, 0.35, 0.75) * 1.2],
	]
	var pos := PackedVector3Array()
	var col := PackedVector3Array()
	for l in lights:
		pos.append(l[0])
		col.append(l[1])
	for m in stand.materials:
		m.set_shader_parameter("light_pos", pos)
		m.set_shader_parameter("light_col", col)
		m.set_shader_parameter("light_count", pos.size())
		m.set_shader_parameter("light_radius", 14.0)


func _flat_tex(c: Color) -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _triangles(n: Node) -> int:
	var count := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null or not (mi as MeshInstance3D).visible:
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
	var cols := mini(4, tiles.size())
	var rows := (tiles.size() + cols - 1) / cols
	var sheet := Image.create(cols * tile.x, rows * tile.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.04, 0.07))
	for i in tiles.size():
		var img := tiles[i]
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % cols) * tile.x, (i / cols) * tile.y))
	sheet.save_png(out)
	print("SHOWROOM: saved %d tiles to %s" % [tiles.size(), out])
