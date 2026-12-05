extends SceneTree
## Furniture showroom: builds catalogue pieces (shapes.gd) and the listing's built-in bed and fridge (build.gd) on their
## own, no city, and saves a contact sheet, one tile per piece and style.
##   OUT=/tmp/furn.png xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/furn_showroom.gd
## IDS: catalogue ids separated by commas (default: the main furniture), plus "bed", "bed_poor", "fridge", "stand".
## STYLES: "neo,deco" (default) - each style is its own stand-in home, so fitout.gd's style materials apply.
## TILE="360,270" sets a tile's size; COLS (default 6). STATS=1 prints each piece's triangles and quits (headless ok).
## Lit by three lamps (key, fill, rim) through the shader's per-vertex light list, as a home's lamps would.

const DEFAULT := "double_bed,canopy_bed,platform_bed,futon,bunk_bed,round_bed,sofa_deep,loveseat,chaise_long,sectional_corner,armchair_club,lounge_recline,gaming_throne,task_chair,stool_bar,dining_rect,dining_round,coffee_slab,coffee_glass,side_table,nightstand,kotatsu,cyberdesk,corner_desk,wardrobe,fridge_tall,cabinet_run,stove,sink_unit,wall_screen,floor_lamp,desk_lamp,bed,bed_poor,fridge,stand"

var Build: GDScript
var Shapes: GDScript
var Fitout: GDScript
var Cat: GDScript
var cam: Camera3D
var jobs: Array = []        # [node, size, home]
var homes: Array = []
var tiles: Array[Image] = []
var tile := Vector2i(360, 270)
var step := 0
var wait := 0


func _initialize() -> void:
	Build = load("res://scripts/housing/build.gd")
	Shapes = load("res://scripts/housing/shapes.gd")
	Fitout = load("res://scripts/housing/fitout.gd")
	Cat = load("res://scripts/housing/catalogue.gd")
	var t := OS.get_environment("TILE")
	if t != "":
		tile = Vector2i(int(t.split(",")[0]), int(t.split(",")[1]))
	var ids := OS.get_environment("IDS")
	if ids == "":
		ids = DEFAULT
	var styles := OS.get_environment("STYLES")
	if styles == "":
		styles = "neo,deco"
	if OS.get_environment("STATS") != "":
		for id in ids.split(","):
			var it: Dictionary = Cat.get_item(id)
			if it.is_empty():
				continue
			var n := 0
			var ms: Dictionary = Shapes.item_meshes(it)
			for k in ms:
				n += (ms[k] as ArrayMesh).surface_get_array_len(0) / 3
			print("PIECE %s %d" % [id, n])
		quit()
		return
	RenderingServer.set_default_clear_color(Color(0.05, 0.04, 0.07))
	Build._ensure_tex()
	var holder := Node3D.new()
	root.add_child(holder)
	cam = Camera3D.new()
	cam.fov = 40.0
	holder.add_child(cam)
	for style in styles.split(","):
		var home := _home(holder, style)
		homes.append(home)
		for id in ids.split(","):
			var node: Node3D
			var size := Vector3.ONE
			if id == "bed" or id == "bed_poor":
				node = Node3D.new()
				home["root"].add_child(node)
				var s = Shapes.new()
				var hid := "unit4c" if style == "neo" else "highrise"
				if id == "bed_poor":
					hid = "hostel"
				Build.bed_geometry(s, 1.6 if id == "bed" else 0.95, 2.1, style, hid)
				s.commit(node, func(key: String) -> ShaderMaterial: return Build._mat(home, key))
				size = Vector3(1.6, 1.1, 2.1)
			elif id == "fridge":
				node = Node3D.new()
				home["root"].add_child(node)
				home["id"] = "unit4c" if style == "neo" else "highrise"
				Build._fridge_shape(home, node)
				size = Vector3(0.7, 1.9, 0.7)
			elif id == "stand":
				node = Node3D.new()
				home["root"].add_child(node)
				home["id"] = "unit4c" if style == "neo" else "highrise"
				var saved: Node3D = home["root"]
				home["root"] = node
				for k in 3:
					var b := Node3D.new()
					b.position = Vector3(-0.6 + 0.6 * k, 1.15, 0)
					node.add_child(b)
					Build._stand(home, b, ["panel", "terminal", "lamp"][k], Vector3(0, 0, 1))
				home["root"] = saved
				size = Vector3(1.6, 1.4, 0.4)
			else:
				var it: Dictionary = Cat.get_item(id)
				if it.is_empty():
					print("no item ", id)
					continue
				node = Build.make_prop(home, it, Vector3.ZERO, 0.0)
				size = Vector3(float(it["w"]), float(it["h"]), float(it["d"]))
			node.visible = false
			jobs.append([node, size, home, id + " " + style])


func _home(holder: Node3D, style: String) -> Dictionary:
	var r := Node3D.new()
	holder.add_child(r)
	var lp := PackedVector3Array()
	var lc := PackedVector3Array()
	lp.resize(96)
	lc.resize(96)
	var home := {
		"id": "unit4c" if style == "neo" else "highrise", "root": r, "mats": {}, "fog": Color(0.05, 0.04, 0.07),
		"spec": {"look": {"wall": "plaster", "wall_tint": Color(0.7, 0.68, 0.66), "floor": "wood", "floor_tint": Color(0.8, 0.7, 0.6),
			"trim": Color(0.3, 0.8, 1.0), "city": Color(0.4, 0.6, 0.9), "ambient": Color(0.3, 0.28, 0.3)}},
		"light_pos": lp, "light_col": lc, "light_n": 3, "host": null,
	}
	if Fitout.has_method("style_mats"):
		Fitout.style_mats(home, func(key: String) -> ShaderMaterial: return Build._mat(home, key))
	var fl := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8, 0.1, 8)
	fl.mesh = bm
	fl.position.y = -0.05
	fl.material_override = Build._mat(home, "floor")
	r.add_child(fl)
	return home


func _light(home: Dictionary, size: Vector3) -> void:
	var k := maxf(size.x, maxf(size.y, size.z))
	var lp: PackedVector3Array = home["light_pos"]
	var lc: PackedVector3Array = home["light_col"]
	lp[0] = Vector3(k * 1.2, k * 1.4 + 0.6, k * 1.4)
	lc[0] = Vector3(1.0, 0.85, 0.7) * 0.9
	lp[1] = Vector3(-k * 1.6, k * 0.8 + 0.4, k * 0.9)
	lc[1] = Vector3(0.4, 0.6, 1.0) * 0.45
	lp[2] = Vector3(-k * 0.5, k * 1.2 + 0.5, -k * 1.6)
	lc[2] = Vector3(1.0, 0.4, 0.7) * 0.5
	for key in home["mats"]:
		var m: ShaderMaterial = home["mats"][key]
		m.set_shader_parameter("light_pos", lp)
		m.set_shader_parameter("light_col", lc)
		m.set_shader_parameter("light_count", 3)
		m.set_shader_parameter("light_radius", 16.0)


func _process(_d: float) -> bool:
	if jobs.is_empty():
		return false
	if step >= jobs.size():
		_save()
		quit()
		return true
	var j: Array = jobs[step]
	var node: Node3D = j[0]
	if wait == 0:
		var size: Vector3 = j[1]
		node.visible = true
		for h in homes:
			(h["root"] as Node3D).visible = h == j[2]
		_light(j[2], size)
		var k := maxf(size.x * 0.9, maxf(size.y, size.z * 0.9))
		var at := Vector3(0, size.y * 0.42, 0)
		cam.position = at + Vector3(k * 0.8, k * 0.55 + 0.2, k * 1.2)
		cam.look_at(at)
	wait += 1
	if wait >= 5:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(tile.x, tile.y, Image.INTERPOLATE_BILINEAR)
		tiles.append(img)
		node.visible = false
		wait = 0
		step += 1
	return false


func _save() -> void:
	var cols := int(OS.get_environment("COLS")) if OS.get_environment("COLS") != "" else 6
	var rows := int(ceil(float(tiles.size()) / float(cols)))
	var sheet := Image.create(tile.x * cols, tile.y * rows, false, tiles[0].get_format())
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, tile), Vector2i((i % cols) * tile.x, (i / cols) * tile.y))
	var out := OS.get_environment("OUT")
	sheet.save_png(out if out != "" else "/tmp/furn.png")
	var names: Array = []
	for j in jobs:
		names.append(j[3])
	print("SHOWROOM ", names)
