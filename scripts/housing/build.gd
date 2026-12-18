extends RefCounted
## Builds one home and the props inside it. Materials are private to the home
## (their own light list) so a room does not depend on the city's 96-light cap.
## Interactables sit on collision layer 2: the raycast finds them, the body walks through.

const Doors := preload("res://scripts/doors.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")
const Shapes := preload("res://scripts/housing/shapes.gd")
const Fitout := preload("res://scripts/housing/fitout.gd")
const Shade := preload("res://scripts/housing/shade.gd")
const Tex := preload("res://scripts/textures.gd")
const SHADER := preload("res://shaders/ps1.gdshader")

const LAYER_WORLD := 1
const LAYER_USE := 2
const THICK := 0.14
const FALLOFF := 0.45       # per-pixel lamps nearer inverse square (ps1_body `falloff`): pools, darker far walls
const LIGHT_RADIUS := 6.5    # an interior lamp's reach (the city's is 16-20): pools of light, darker corners between

static var _tex := {}
static var _art := {}


static func make_home(world, spec: Dictionary, origin: Vector3, host) -> Dictionary:
	_ensure_tex()
	var root := Node3D.new()
	root.name = "home_" + str(spec["id"])
	root.position = origin
	world.add_child(root)
	var home := {
		"id": str(spec["id"]),
		"root": root,
		"spec": spec,
		"rooms": spec["rooms"],
		"walls": [],
		"blocked": [],
		"windows": [],
		"mats": {},
		"light_pos": PackedVector3Array(),
		"light_col": PackedVector3Array(),
		"light_n": 0,
		"spawn": Vector3.ZERO,
		"spawn_yaw": 0.0,
		"host": host,
	}
	_lights(home, world)
	_shell(home)
	_fixtures(home)
	# The listing's old dress boxes are replaced by the fit-out (fitout.gd): kitchens, shelving, services, fittings.
	Fitout.build(home, func(key: String) -> ShaderMaterial: return _mat(home, key))
	_panels(home)   # after the fit-out, so the consoles find the wall beside the door that the kitchen and shelves leave free
	if spec.has("pool"):
		var p: Dictionary = spec["pool"]
		_box(root, _mat(home, "water"), Vector3(p["x"], 0.1, p["z"]), Vector3(p["w"], 0.12, p["d"]), false)
		home["blocked"].append({"x": p["x"], "z": p["z"], "w": p["w"], "d": p["d"], "y": 0.0, "h": 0.4})
	if spec.has("ramp"):
		_ramp(home, spec["ramp"])
	Shade.build(home)   # contact shadows under every floor piece, darkened corners (shade.gd)
	preload("res://scripts/housing/wear.gd").build(home, func(key: String) -> ShaderMaterial: return _mat(home, key))   # wear: grime, scuffs, conduit (wear.gd)
	return home


static func make_prop(home: Dictionary, item: Dictionary, pos: Vector3, yaw_deg: float, tint_name := "") -> Node3D:
	var node := Node3D.new()
	node.name = str(item["id"])
	node.position = pos
	node.rotation.y = deg_to_rad(yaw_deg)
	# Shaped (shapes.gd): one mesh per material, chamfers, round legs, cushions, leaves; same outline as the boxes.
	var shaped := Shapes.item_meshes(item)
	for key in shaped:
		var mat := _part_mat(home, key, item)
		if tint_name != "" and not key.begins_with("poster") and not key.begins_with("word") and not key.begins_with("glow") and key != "screen":
			mat = _tinted(home, mat, key, tint_name)
		var mi := MeshInstance3D.new()
		mi.mesh = shaped[key]
		mi.material_override = mat
		node.add_child(mi)
	if tint_name != "":
		node.set_meta("tint", tint_name)
	node.set_meta("shade", Shade.footprint(item))   # its contact shadow (drawn by shade.gd `sync`; not the ghost's)
	var h := float(item["h"])
	var body: StaticBody3D = null
	if h >= 0.35 and not item.get("flat", false):
		body = StaticBody3D.new()
		body.collision_layer = LAYER_WORLD
		body.collision_mask = 1
		var shape := BoxShape3D.new()
		var ch := minf(h, 2.05)
		shape.size = Vector3(float(item["w"]) * 0.92, ch, float(item["d"]) * 0.92)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position.y = ch * 0.5
		body.add_child(cs)
		node.add_child(body)
	var interact := body
	if str(item.get("use", "")) == "read" and interact == null:
		interact = StaticBody3D.new()
		interact.collision_layer = LAYER_USE
		interact.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(float(item["w"]), 0.22), maxf(h, 0.28), maxf(float(item["d"]), 0.16))
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position.y = shape.size.y * 0.5
		interact.add_child(cs)
		node.add_child(interact)
	_live_prop(node, home, item, interact)
	home["root"].add_child(node)
	return node


static func _live_prop(node: Node3D, home: Dictionary, item: Dictionary, body: StaticBody3D) -> void:
	var anim := str(item.get("anim", ""))
	var glow := str(item.get("glow", ""))
	node.set_meta("anim", anim)
	node.set_meta("glow", glow)
	node.set_meta("glow_h", float(item["h"]) * 0.55)
	node.set_meta("base_y", node.position.y)
	node.set_meta("base_yaw", node.rotation.y)
	var mat := _mat(home, "glow_cyan")
	if anim == "spin":
		var rotor := Node3D.new()
		rotor.name = "rotor"
		rotor.position.y = float(item["h"]) * 0.82
		_box(rotor, _mat(home, "metal"), Vector3.ZERO, Vector3(float(item["w"]) * 0.7, 0.03, 0.06), false)
		_box(rotor, _mat(home, "metal"), Vector3.ZERO, Vector3(0.06, 0.03, float(item["w"]) * 0.7), false)
		node.add_child(rotor)
	elif anim == "fish":
		for i in 3:
			var fish := _box(node, mat, Vector3(0.1 * i - 0.1, 0.28, 0), Vector3(0.08, 0.03, 0.04), false)
			if fish != null:
				fish.name = "fish%d" % i
				fish.set_meta("ph", float(i) * 1.7)
	elif anim == "lava":
		for i in 2:
			var blob := _box(node, _mat(home, "glow_pink"), Vector3(0, 0.18 + float(i) * 0.12, 0), Vector3(0.05, 0.05, 0.05), false)
			if blob != null:
				blob.name = "blob%d" % i
				blob.set_meta("ph", float(i))
	elif anim == "steam":
		for i in 3:
			var puff := _box(node, _mat(home, "glow_warm"), Vector3(0, float(item["h"]), 0), Vector3(0.04, 0.04, 0.04), false)
			if puff != null:
				puff.name = "puff%d" % i
				puff.set_meta("ph", float(i) * 0.33)
	elif anim == "screen":
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			var src = mi.material_override
			if src is ShaderMaterial:
				var dup: ShaderMaterial = (src as ShaderMaterial).duplicate()
				dup.set_shader_parameter("cycle", 0.8)
				dup.set_shader_parameter("cycle_tint", Vector3(1.0, 0.35, 0.7))
				dup.set_shader_parameter("pulse_seed", fmod(node.position.x * 0.17, 1.0))
				mi.material_override = dup
	var use := str(item.get("use", ""))
	var host = home.get("host")
	if use != "" and body != null and host != null:
		var label := str(item["name"])
		body.set_meta("tip", host.prop_tip(use))
		body.set_meta("prompt", func() -> String: return host.prop_prompt(use, label))
		body.set_meta("action", func() -> void: host.prop_use(use, node))


static func ghost_from(prop: Node3D) -> Node3D:
	var g: Node3D = prop.duplicate()
	g.name = "ghost"
	for child in g.get_children():
		if child is StaticBody3D:
			child.queue_free()
	return g


static func paint_ghost(node: Node3D, ok: bool) -> void:
	var tint := Color(0.45, 1.0, 0.6) if ok else Color(1.0, 0.35, 0.35)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var src = mi.material_override
		if src == null or not (src is ShaderMaterial):
			continue
		var m: ShaderMaterial = src.duplicate()
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("emission", 0.45)
		mi.material_override = m


# --- shell --------------------------------------------------------------------

static func _shell(home: Dictionary) -> void:
	var spec: Dictionary = home["spec"]
	var rooms: Array = spec["rooms"]
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var floor_y := float(room["y"])
		_skin(home, "%d:floor" % i, _mat(home, "floor"), Vector3(room["x"], floor_y - 0.08, room["z"]),
			Vector3(room["w"], 0.16, room["d"]), true)
		var platform: bool = room.get("platform", false)
		var outside: bool = room.get("open", false)
		if not platform and not outside:
			_skin(home, "%d:ceil" % i, _mat(home, "ceil"), Vector3(room["x"], floor_y + float(room["h"]) + 0.08, room["z"]),
				Vector3(room["w"], 0.16, room["d"]), true)
		for side in ["n", "s", "e", "w"]:
			if platform:
				if str(room.get("rails", "")).contains(side):
					_rail_side(home, room, side, 0.0, _side_length(room, side))
			elif outside:
				_open_side(home, rooms, i, side)
			else:
				_solid_side(home, rooms, i, side)
		for win in spec.get("windows", []):
			if int(win["room"]) == i:
				_window(home, room, win)


static func _solid_side(home: Dictionary, rooms: Array, index: int, side: String) -> void:
	var room: Dictionary = rooms[index]
	var g := _geom(room, side)
	var length: float = (g["a"] as Vector2).distance_to(g["b"])
	var cuts: Array = []
	var share := _overlap(rooms, index, side)
	if not share.is_empty():
		if share["full"]:
			cuts.append({"t0": share["t0"], "t1": share["t1"]})
		else:
			var mid := (float(share["t0"]) + float(share["t1"])) * 0.5
			cuts.append({"t0": mid - 0.58, "t1": mid + 0.58})
	var spec: Dictionary = home["spec"]
	var entry: Dictionary = spec.get("entry", {})
	if int(entry.get("room", -1)) == index and str(entry.get("side", "")) == side:
		var t := length * 0.5 + float(entry.get("along", 0.0))
		cuts.append({"t0": t - 0.58, "t1": t + 0.58})
		_entry_use(home, room, g, t)
	for run in _runs(cuts, length):
		_wall_run(home, room, g, length, run)


static func _open_side(home: Dictionary, rooms: Array, index: int, side: String) -> void:
	var room: Dictionary = rooms[index]
	var g := _geom(room, side)
	var length: float = (g["a"] as Vector2).distance_to(g["b"])
	var cuts: Array = []
	var share := _overlap(rooms, index, side)
	if not share.is_empty():
		cuts.append({"t0": share["t0"], "t1": share["t1"]})
	for run in _runs(cuts, length):
		_rail_side(home, room, side, run["t0"], run["t1"])


static func _wall_run(home: Dictionary, room: Dictionary, g: Dictionary, length: float, run: Dictionary) -> void:
	var t0 := float(run["t0"])
	var t1 := float(run["t1"])
	var span := t1 - t0
	if span < 0.12:
		return
	var holes: Array = []
	var spec: Dictionary = home["spec"]
	for win in spec.get("windows", []):
		if int(win["room"]) != _room_index(home, room) or str(win["side"]) != _side_of(g, room):
			continue
		var wt0 := length * 0.5 + float(win["along"]) - float(win["w"]) * 0.5
		var wt1 := wt0 + float(win["w"])
		var a := maxf(wt0, t0)
		var b := minf(wt1, t1)
		if b - a > 0.05:
			holes.append({
				"t0": a - t0, "t1": b - t0,
				"y0": float(win["y"]), "y1": float(win["y"]) + float(win["h"]),
			})
	var inner_a: Vector2 = _at(g, t0 / length) + g["in"] * (THICK * 0.5)
	var inner_b: Vector2 = _at(g, t1 / length) + g["in"] * (THICK * 0.5)
	home["walls"].append({
		"a": inner_a, "b": inner_b, "in": g["in"],
		"floor_y": float(room["y"]), "ceil_y": float(room["y"]) + float(room["h"]),
		"holes": holes,
	})
	var marks: Array = [0.0, span]
	for hole in holes:
		marks.append(float(hole["t0"]))
		marks.append(float(hole["t1"]))
	marks.sort()
	var prev := -1.0
	for mark in marks:
		if prev >= 0.0 and float(mark) - prev > 0.08:
			var mid := (prev + float(mark)) * 0.5
			var spans := [[0.0, float(room["h"])]]
			for hole in holes:
				if float(hole["t0"]) < mid and float(hole["t1"]) > mid:
					spans = _subtract(spans, float(hole["y0"]), float(hole["y1"]))
			for s in spans:
				_wall_piece(home, g, t0 + prev, t0 + float(mark), length, room, s[0], s[1])
		prev = float(mark)


static func _wall_piece(home: Dictionary, g: Dictionary, t0: float, t1: float, length: float, room: Dictionary, y0: float, y1: float) -> void:
	if y1 - y0 < 0.05 or t1 - t0 < 0.08:
		return
	var mid_t := (t0 + t1) * 0.5 / length
	var p2: Vector2 = _at(g, mid_t)
	var y := float(room["y"]) + (y0 + y1) * 0.5
	var pos := Vector3(p2.x, y, p2.y)
	var along := t1 - t0
	var tall := y1 - y0
	var size := Vector3(along, tall, THICK) if g["axis"] == "x" else Vector3(THICK, tall, along)
	var slot := "%d:%s" % [_room_index(home, room), str(g["side"])]
	_skin(home, slot, _mat(home, "wall"), pos, size, true)
	if y0 < 0.02:
		# A skirting board where the wall meets the floor, on the room's side.
		var sk := pos + Vector3(g["in"].x, 0, g["in"].y) * (THICK * 0.5 + 0.012)
		sk.y = float(room["y"]) + 0.06
		_box(home["root"], _mat(home, "skirt"), sk, Vector3(along, 0.12, 0.03) if g["axis"] == "x" else Vector3(0.03, 0.12, along), false)
	if y1 > float(room["h"]) - 0.2:
		var trim_p := pos + Vector3(g["in"].x, 0, g["in"].y) * 0.02
		trim_p.y = float(room["y"]) + float(room["h"]) - 0.06
		var ts := Vector3(along, 0.07, 0.05) if g["axis"] == "x" else Vector3(0.05, 0.07, along)
		_box(home["root"], _mat(home, "skirt"), trim_p, ts, false)   # a plain moulding (was a lit line round every room)


static func _window(home: Dictionary, room: Dictionary, win: Dictionary) -> void:
	var g := _geom(room, str(win["side"]))
	var length: float = (g["a"] as Vector2).distance_to(g["b"])
	var t := (length * 0.5 + float(win["along"])) / length
	if t < 0.02 or t > 0.98:
		return
	var p2: Vector2 = _at(g, t)
	var outward: Vector2 = -g["in"]
	var cy := float(room["y"]) + float(win["y"]) + float(win["h"]) * 0.5
	var ww := float(win["w"])
	var hh := float(win["h"])
	_city_view(home, g, Vector3(p2.x, cy, p2.y), outward, ww, hh)
	# A proper frame: a deep metal surround through the wall, a sill that stands into the room, a mullion on
	# wide panes, and one thin lit line in the home's colour under the head.
	var along3 := Vector3(1, 0, 0) if g["axis"] == "x" else Vector3(0, 0, 1)
	var in3 := Vector3(g["in"].x, 0, g["in"].y)
	var mid := Vector3(p2.x, cy, p2.y)
	var deep := in3.abs() * (THICK + 0.06)
	var bar := 0.08
	var metal := _mat(home, "frame")
	_box(home["root"], metal, mid + Vector3(0, hh * 0.5 - bar * 0.5, 0), along3 * ww + deep + Vector3(0, bar, 0), false)
	_box(home["root"], metal, mid - Vector3(0, hh * 0.5 - bar * 0.5, 0), along3 * ww + deep + Vector3(0, bar, 0), false)
	for side: float in [-1.0, 1.0]:
		_box(home["root"], metal, mid + along3 * side * (ww - bar) * 0.5, along3 * bar + deep + Vector3(0, hh, 0), false)
	var panes := int(clampf(roundf(ww / 1.1), 1.0, 5.0))
	for k in range(1, panes):
		_box(home["root"], metal, mid + along3 * (float(k) / float(panes) - 0.5) * ww,
			along3 * 0.045 + in3.abs() * 0.07 + Vector3(0, hh, 0), false)
	_box(home["root"], _mat(home, "frame"), mid - Vector3(0, hh * 0.5 + 0.02, 0) + in3 * 0.11,
		along3 * (ww + 0.16) + in3.abs() * 0.22 + Vector3(0, 0.045, 0), false)
	_box(home["root"], _mat(home, "trim"), mid + Vector3(0, hh * 0.5 - bar - 0.012, 0) + in3 * 0.05,
		along3 * (ww - bar * 2.0) + in3.abs() * 0.03 + Vector3(0, 0.022, 0), false)


static func _city_view(home: Dictionary, g: Dictionary, at: Vector3, outward: Vector2, ww: float, hh: float) -> void:
	var out3 := Vector3(outward.x, 0, outward.y)
	var holder := Node3D.new()
	holder.name = "view"
	holder.position = at
	home["root"].add_child(holder)
	# What is out there is built, not painted on cards: two rows of buildings standing at real distances
	# (so they slide against each other as you walk past the window) in front of a far painted skyline.
	# The three holders stay "layers" for homes.gd (blinds hide them; its small sideways nudge is harmless).
	var layers: Array = []
	var vista := vista_of(home["spec"])
	var along3 := Vector3(1, 0, 0) if g["axis"] == "x" else Vector3(0, 0, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s view %d" % [str(home["id"]), home["windows"].size()])
	# Per vista: [near count, near tops (lo, hi), mid count, mid tops (lo, hi), how far down the feet go, width (lo, hi)]
	var plan := {
		"street": [3, 7.0, 24.0, 6, 12.0, 44.0, 9.0, 5.0, 9.0],
		"crown": [3, 6.0, 40.0, 6, -4.0, 60.0, 70.0, 7.0, 12.0],
		"sky": [2, -16.0, -3.0, 6, -22.0, 14.0, 90.0, 8.0, 13.0],
		"dock": [3, -1.5, 3.5, 4, 1.0, 11.0, 9.0, 10.0, 17.0],
		"heights": [3, -3.0, 2.5, 4, -6.0, 5.0, 14.0, 6.0, 9.0],
	}
	var pl: Array = plan.get(vista, plan["street"])
	for i in 3:
		var layer := Node3D.new()
		layer.name = "layer%d" % i
		layer.set_meta("base", Vector3.ZERO)
		holder.add_child(layer)
		layers.append(layer)
	for row in 2:
		var count := int(pl[0 + row * 3])
		var far := 9.0 + row * 9.0
		var spread := ww * 0.5 + far * 1.5
		for k in count:
			var wide := rng.randf_range(float(pl[7]), float(pl[8]))
			var deep_b := rng.randf_range(6.0, 9.0)
			var top := rng.randf_range(float(pl[1 + row * 3]), float(pl[2 + row * 3]))
			var foot := -float(pl[6])
			var across := lerpf(-spread, spread, (float(k) + rng.randf_range(0.15, 0.85)) / float(count))
			var dist := far + rng.randf_range(0.0, 5.0) + deep_b * 0.5
			var centre := out3 * dist + along3 * across + Vector3(0, (top + foot) * 0.5, 0)
			var dims := along3 * wide + out3.abs() * deep_b + Vector3(0, top - foot, 0)
			_box(layers[row], _mat(home, "tower_a" if rng.randf() < 0.55 else "tower_b"), centre, dims, false)
			if row == 0 and rng.randf() < 0.7:
				# A sign down the corner that faces us.
				var glow: String = ["glow_pink", "glow_cyan", "glow_amber", "glow_green", "glow_violet"][rng.randi_range(0, 4)]
				var tall := rng.randf_range(2.5, 6.0)
				var hang := clampf(rng.randf_range(-2.0, 3.0), foot + tall, top - tall * 0.5)
				_box(layers[row], _mat(home, glow), out3 * (dist - deep_b * 0.5 - 0.2) + along3 * (across + wide * rng.randf_range(-0.4, 0.4)) + Vector3(0, hang, 0),
					along3 * 0.7 + out3.abs() * 0.25 + Vector3(0, tall, 0), false)
	var back := 34.0
	var bsz := along3 * 130.0 + out3.abs() * 0.1 + Vector3(0, 80.0, 0)
	_box(layers[2], _mat(home, "backdrop_" + vista), out3 * back + Vector3(0, 8.0, 0), bsz, false)   # the painted horizon sits at the window's height
	# Rain on the glass: thin pale runs of water. Each column carries streaks 0.7 m apart, the distance
	# homes.gd slides it through, so the fall never jumps.
	var rain := Node3D.new()
	rain.name = "rain"
	var cols := int(clampf(ww / 0.07, 8.0, 60.0))
	for s in cols:
		var col := Node3D.new()
		col.position = along3 * ((float(s) + rng.randf()) / float(cols) - 0.5) * (ww - 0.2) + out3 * 0.05
		col.set_meta("ph", rng.randf())
		for n in range(-3, 4):
			if absf(float(n) * 0.7) > hh * 0.5 + 0.7 or rng.randf() < 0.35:
				continue
			# Finer than `_box` allows (it drops anything under 2 cm), so the mesh is made here.
			var drop := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = along3 * 0.007 + out3.abs() * 0.004 + Vector3(0, rng.randf_range(0.04, 0.13), 0)
			drop.mesh = dm
			drop.material_override = _mat(home, "streak")
			drop.position = Vector3(0, float(n) * 0.7, 0)
			col.add_child(drop)
		rain.add_child(col)
	holder.add_child(rain)
	var blinds := Node3D.new()
	blinds.name = "blinds"
	blinds.visible = false
	var slats := int(ceilf(hh / 0.085))
	for s in slats:
		var yy := hh * 0.5 - (float(s) + 0.5) * hh / float(slats)
		var ssz := along3 * (ww - 0.04) + out3.abs() * 0.03 + Vector3(0, hh / float(slats) - 0.012, 0)
		_box(blinds, _mat(home, "plastic"), Vector3(0, yy, 0) + out3 * 0.03, ssz, false)
	holder.add_child(blinds)
	var use_sz := Vector3(ww * 0.4, 0.28, 0.12) if g["axis"] == "x" else Vector3(0.12, 0.28, ww * 0.4)
	var use := _box(home["root"], _mat(home, "trim"), at + Vector3(0, -hh * 0.5 - 0.16, 0), use_sz, true, LAYER_USE)
	var host = home.get("host")
	var slot: int = home["windows"].size()
	if use != null and host != null:
		use.set_meta("tip", "blinds")
		use.set_meta("prompt", func() -> String: return host.blind_prompt(str(home["id"]), slot))
		use.set_meta("action", func() -> void: host.toggle_blinds(str(home["id"]), slot))
	home["windows"].append({
		"holder": holder, "layers": layers, "rain": rain, "blinds": blinds,
		"anchor": at, "axis": g["axis"], "open": true, "ww": ww, "hh": hh, "out": out3,
	})


static func _rail_side(home: Dictionary, room: Dictionary, side: String, t0: float, t1: float) -> void:
	if t1 - t0 < 0.2:
		return
	var g := _geom(room, side)
	var length: float = (g["a"] as Vector2).distance_to(g["b"])
	var mid := _at(g, ((t0 + t1) * 0.5) / length)
	var along := t1 - t0
	var pos := Vector3(mid.x, float(room["y"]) + 0.5, mid.y)
	var size := Vector3(along, 1.0, 0.08) if g["axis"] == "x" else Vector3(0.08, 1.0, along)
	# the collision is one box as before; what shows is a railing (shapes.gd), in the wall's own frame
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 1
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	home["root"].add_child(body)
	var s := Shapes.new()
	var dir := Vector3(1, 0, 0) if g["axis"] == "x" else Vector3(0, 0, 1)
	s.xf = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), Vector3(mid.x, float(room["y"]), mid.y))
	var style := str(Fitout.STYLE.get(str(home["id"]), "neo"))
	var deco := style == "deco"
	var post := "brass" if deco else ("wood_dark" if style == "boat" else "steel")
	var half := along * 0.5
	var n := maxi(1, int(ceil(along / 1.2)))
	for k in n + 1:
		var x := -half + 0.03 + (along - 0.06) * float(k) / float(n)
		s.cbox(post, Vector3(x, 0.5, 0), Vector3(0.05, 1.0, 0.05), 0.008)
	s.cyl(post if deco else ("wood" if style != "works" else "steel"), Vector3(-half, 1.0, 0), Vector3(half, 1.0, 0), 0.03, 0.03, 8)
	if deco:
		s.cbox("smoked", Vector3(0, 0.52, 0), Vector3(along - 0.1, 0.82, 0.014), 0.0)
	else:
		for y in [0.38, 0.68]:
			s.cyl(post, Vector3(-half, y, 0), Vector3(half, y, 0), 0.012, 0.012, 6)
		s.cbox(post, Vector3(0, 0.06, 0), Vector3(along, 0.1, 0.02), 0.0)
	s.commit(home["root"], func(key: String) -> ShaderMaterial: return _mat(home, key))


static func _entry_use(home: Dictionary, room: Dictionary, g: Dictionary, t: float) -> void:
	var length: float = (g["a"] as Vector2).distance_to(g["b"])
	var p2: Vector2 = _at(g, t / length)
	var inward: Vector2 = g["in"]
	var spawn := Vector3(p2.x, float(room["y"]) + 0.1, p2.y) + Vector3(inward.x, 0, inward.y) * 0.85
	home["spawn"] = spawn
	home["spawn_yaw"] = atan2(-inward.x, -inward.y)
	var door_pos := Vector3(p2.x, float(room["y"]) + 1.05, p2.y) + Vector3(inward.x, 0, inward.y) * 0.2
	var size := Vector3(1.15, 2.05, 0.28) if g["axis"] == "x" else Vector3(0.28, 2.05, 1.15)
	var body := _box(home["root"], _mat(home, "door"), door_pos, size, true, LAYER_WORLD)
	var foot := door_pos - Vector3(0, 1.05, 0) + Vector3(0, 0.02, 0)
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: _box(home["root"], m, at, dims, false),
		_mat(home, "door_frame"), _mat(home, "trim"), foot, g["axis"] != "x", 1.15, 2.05, 0.34, 0.1, 0.14)
	var id := str(home["id"])
	var host = home["host"]
	if body != null and host != null:
		body.set_meta("tip", "transit")
		body.set_meta("prompt", func() -> String: return "E: Leave")
		body.set_meta("action", func() -> void: host.leave(id))
	# Keep the doorway clear of catalogue furniture.
	var bw := 1.35 if g["axis"] == "x" else 0.9
	var bd := 0.9 if g["axis"] == "x" else 1.35
	var door_block := {
		"x": spawn.x, "z": spawn.z, "w": bw, "d": bd,
		"y": float(room["y"]), "h": 2.1,
	}
	home["blocked"].append(door_block)
	home["door_block"] = door_block
	home["entry_wall"] = {"p": p2, "in": inward, "dir": ((g["b"] as Vector2) - (g["a"] as Vector2)).normalized(),
		"y": float(room["y"]), "h": float(room["h"]),
		"x0": float(room["x"]) - float(room["w"]) * 0.5, "x1": float(room["x"]) + float(room["w"]) * 0.5,
		"z0": float(room["z"]) - float(room["d"]) * 0.5, "z1": float(room["z"]) + float(room["d"]) * 0.5}


static func _fixtures(home: Dictionary) -> void:
	var spec: Dictionary = home["spec"]
	var id := str(home["id"])
	var host = home["host"]
	if spec.has("bed"):
		var b: Dictionary = spec["bed"]
		var node := _furnish(home, b["at"], float(b.get("yaw", 0.0)))
		var w := float(b["w"])
		var d := float(b["d"])
		_bed_shape(home, node, w, d)
		var use := _use_box(node, Vector3(0, 0.4, 0), Vector3(w * 0.8, 0.5, d * 0.7))
		if host != null and use != null:
			use.set_meta("tip", "bed")
			use.set_meta("prompt", func() -> String: return host.bed_prompt(id))
			use.set_meta("action", func() -> void: host.sleep_here(id))
		_solid(home, node, use, b["at"], float(b.get("yaw", 0.0)), w, d, 0.55)
		_block_yaw(home, b["at"], w, d, float(b.get("yaw", 0.0)), 0.0, 0.7)
	if spec.has("fridge"):
		var f: Dictionary = spec["fridge"]
		var node := _furnish(home, f["at"], float(f.get("yaw", 0.0)))
		_fridge_shape(home, node)
		var use := _use_box(node, Vector3(0, 0.85, 0), Vector3(0.72, 1.65, 0.68))
		if host != null and use != null:
			use.set_meta("tip", "food")
			use.set_meta("prompt", func() -> String: return host.fridge_prompt(id))
			use.set_meta("action", func() -> void: host.fridge_use(id))
		_solid(home, node, use, f["at"], float(f.get("yaw", 0.0)), 0.75, 0.7, 1.65)
		_block_yaw(home, f["at"], 0.75, 0.7, float(f.get("yaw", 0.0)), 0.0, 1.7)


## The listing's bed, shaped: a frame on short legs (a low stepped plinth in the rich homes), a mattress, a duvet
## turned down, two pillows, a headboard. Same outline as before (w x d, head at -z).
static func _bed_shape(home: Dictionary, node: Node3D, w: float, d: float) -> void:
	var s := Shapes.new()
	bed_geometry(s, w, d, str(Fitout.STYLE.get(str(home["id"]), "neo")), str(home["id"]))
	s.commit(node, func(key: String) -> ShaderMaterial: return _mat(home, key))


## The bed's shapes into `s` (also used by home.gd for the penthouse's bed): furniture.gd `bed` in the home's style
## (deco: a lacquer plinth with a brass band and a stepped, upholstered headboard; neo: timber on legs with a padded
## panel; works: steel; the hostel and capsule: a metal frame with a rail headboard; the squat: a mattress on the floor).
static func bed_geometry(s, w: float, d: float, style: String, id: String) -> void:
	if id == "squat":
		s.rbox("sheet", Vector3(0, 0.1, 0), Vector3(w - 0.06, 0.2, d - 0.06), 0.06, 2)
		var rows: Array = []
		for i in 4:
			var z := -d * 0.1 + float(i) * d * 0.17
			var row: Array = []
			for j in 6:
				var x := -(w - 0.1) * 0.5 + (w - 0.1) * float(j) / 5.0
				var lump := float(absi(hash(Vector2i(i, j))) % 100) / 100.0
				row.append(Vector3(x, 0.22 + lump * 0.05 - (0.08 if j == 0 else 0.0), z))
			rows.append(row)
		s.sheet("fabric_olive", rows, Vector3(0, -0.3, 0.2))
		s.rbox("sheet", Vector3(-0.1, 0.25, -d * 0.36), Vector3(0.5, 0.1, 0.3), 0.04, 1, Vector3(0, 0.03, 0))
		return
	var o := {"frame": "wood", "linen": "sheet", "throw": "fabric_wine", "head": "panel", "legs": "legs"}
	if style == "deco":
		o = {"frame": "lacquer", "linen": "sheet", "throw": "fabric_sand", "fold": "fabric_ink", "head": "deco", "legs": "deco", "base": 0.1, "drop": 0.15}
	elif id in ["hostel", "capsule"]:
		o = {"frame": "metal", "linen": "sheet", "throw": "fabric_olive", "head": "rails", "legs": "legs", "base": 0.14}
	elif style == "works":
		o = {"frame": "steel", "linen": "sheet", "throw": "fabric_ink", "head": "slab", "legs": "plinth", "base": 0.08}
	elif style == "boat":
		o = {"frame": "wood_dark", "linen": "sheet", "throw": "fabric_teal", "head": "panel", "legs": "plinth", "base": 0.1}
	Shapes.Furn.bed(s, w, d, o)


## The listing's fridge, shaped: a rounded cabinet, freezer and fridge doors with a gap, pulls, a kick grille,
## a note under a magnet and a box on top. Same 0.7 x 0.65 footprint.
static func _fridge_shape(home: Dictionary, node: Node3D) -> void:
	var s := Shapes.new()
	var deco := str(Fitout.STYLE.get(str(home["id"]), "neo")) == "deco"
	Shapes.Furn.fridge(s, 0.7, 1.72, 0.65, false, "lacquer" if deco else "enamel", "brass" if deco else "steel")
	s.cbox("sheet", Vector3(-0.14, 0.95, 0.32), Vector3(0.14, 0.18, 0.003), 0.0)
	s.cbox("fabric_wine", Vector3(-0.14, 1.03, 0.325), Vector3(0.03, 0.03, 0.008), 0.003)
	s.cbox("paper", Vector3(0.0, 0.66, 0.32), Vector3(0.12, 0.09, 0.003), 0.0)
	s.cbox("cabinet", Vector3(-0.08, 1.83, -0.05), Vector3(0.32, 0.22, 0.22), 0.01)
	s.commit(node, func(key: String) -> ShaderMaterial: return _mat(home, key))


## The door's two consoles (decorate, and the home's own menu), mounted flat on the wall beside the door at hand
## height (18 Dec 2026, Sergio: "the standing kiosks are dumb"; door panels as in Cyberpunk 2077's flats). They go on
## the left of the door as you walk in, where nothing else is (the switch and intercom are on the right, fitout.gd
## `_details`), else on the right past the intercom, else on a side wall just round the corner from the door, else one
## above the other where there is room for only one; a stretch with a window, a doorway, a kitchen run or a shelf in
## front is skipped. The mood lamp stands on the other side of the door.
static func _panels(home: Dictionary) -> void:
	var host = home["host"]
	if host == null:
		return
	var id := str(home["id"])
	var spawn: Vector3 = home["spawn"]
	var yaw: float = home["spawn_yaw"]
	# To the player's right as they walk in: local +X of the facing basis.
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var floor_y := spawn.y - 0.1
	var found := _panel_spots(home, right)
	var spots: Array = found.get("spots", [])
	var side := float(found.get("side", 1.0))
	var face: Vector3 = found.get("face", Vector3.ZERO)
	var on_wall := not spots.is_empty()
	var stack := bool(found.get("stack", false))
	if not on_wall:
		push_warning("Housing: %s has no free wall beside the door for its consoles" % id)
		spots = [spawn + right * 0.7, spawn + right * 1.25]
	for i in 2:
		var at: Vector3 = spots[i]
		var body: Node3D
		if on_wall:
			at.y = floor_y + PANEL_Y + ((-0.18 if i == 0 else 0.2) if stack else 0.0)
			var sz := Vector3(0.36, 0.32, 0.12) if absf(face.z) > 0.5 else Vector3(0.12, 0.32, 0.36)
			body = _box(home["root"], _mat(home, "trim" if i == 0 else "screen"), at + face * 0.06, sz, true, LAYER_USE)
		else:
			at.y = floor_y + 1.15
			body = _box(home["root"], _mat(home, "trim" if i == 0 else "screen"), at, Vector3(0.28, 0.48, 0.28), true, LAYER_USE)
		if body == null:
			continue
		body.set_meta("tip", "decorate")
		if i == 0:
			body.set_meta("prompt", func() -> String: return host.panel_prompt(id))
			body.set_meta("action", func() -> void: host.panel_use(id))
		else:
			body.set_meta("prompt", func() -> String: return host.home_prompt(id))
			body.set_meta("action", func() -> void: host.home_use(id))
		if on_wall:
			_wall_unit(home, body, at, face, "panel" if i == 0 else "terminal")
			# keep catalogue furniture from covering the panel (a shoe rack under it is fine)
			var foot := at + face * 0.14
			home["blocked"].append({"x": foot.x, "z": foot.z, "w": 0.4 if absf(face.z) > 0.5 else 0.28,
				"d": 0.28 if absf(face.z) > 0.5 else 0.4, "y": at.y - 0.2, "h": 0.4})
		else:
			_stand(home, body, "panel" if i == 0 else "terminal", -right)
	var lamp_at := spawn - right * side * 0.75
	lamp_at.y = floor_y + 1.15
	var lamp := _box(home["root"], _mat(home, "glow_amber"), lamp_at, Vector3(0.22, 0.36, 0.22), true, LAYER_USE)
	if lamp != null:
		lamp.set_meta("tip", "lights")
		lamp.set_meta("prompt", func() -> String: return host.mood_prompt(id))
		lamp.set_meta("action", func() -> void: host.cycle_mood(id))
		_stand(home, lamp, "lamp", right * side)


const PANEL_Y := 1.36      # the consoles' centre above the floor
const PANEL_GAP := 0.4     # centre to centre (the units are 0.36 wide)


## Two free places for the consoles: {"spots": [wall-face points], "face": the way they look, "side": the door's
## side they are on, +1 right / -1 left as you walk in}, or {} when no wall near the door has room. Tried in order:
## the door's wall to the left, to the right past the switch, then the side walls round the corner, left and right.
## A place is free where the wall is solid there (not past its end, no window or doorway) and nothing stands in front
## of it at hand height.
static func _panel_spots(home: Dictionary, right: Vector3) -> Dictionary:
	var ew: Dictionary = home.get("entry_wall", {})
	if ew.is_empty():
		return {}
	var p: Vector2 = ew["p"]
	var inn: Vector2 = ew["in"]
	var r2 := Vector2(right.x, right.z)
	var tries: Array = []   # [wall normal, a point on the wall line, the way along it, first offset, last offset, side]
	tries.append([inn, p, -r2, 0.9, 2.8, -1.0])
	tries.append([inn, p, r2, 1.3, 2.8, 1.0])
	for side: float in [-1.0, 1.0]:
		# the corner on that side: how far the room runs from the door to its side wall
		var w := r2 * side
		var reach := 0.0
		if absf(w.x) > 0.5:
			reach = (float(ew["x1"]) - p.x) if w.x > 0.0 else (p.x - float(ew["x0"]))
		else:
			reach = (float(ew["z1"]) - p.y) if w.y > 0.0 else (p.y - float(ew["z0"]))
		if reach > 2.4:
			continue   # the side wall is too far from the door to read as beside it
		tries.append([-w, p + w * reach, inn, 0.45, 1.8, side])
	for t: Array in tries:
		var n: Vector2 = t[0]
		var off := float(t[3])
		while off <= float(t[4]) + 0.001:
			var pts: Array = []
			for k in 2:
				var q: Vector2 = (t[1] as Vector2) + (t[2] as Vector2) * (off + float(k) * PANEL_GAP)
				if not _wall_free(home, n, float(ew["y"]), q):
					break
				pts.append(q)
			if pts.size() == 2:
				var spots: Array = []
				for q: Vector2 in pts:
					var f := q + n * (THICK * 0.5 + 0.004)
					spots.append(Vector3(f.x, 0.0, f.y))
				return {"spots": spots, "face": Vector3(n.x, 0.0, n.y), "side": float(t[5])}
			off += 0.05
	# No room for two side by side (a door hard by a corner of glass, a kitchen run beside it): one above the other.
	for t: Array in tries:
		var n: Vector2 = t[0]
		var off := float(t[3]) - 0.04
		while off <= float(t[4]) + 0.001:
			var q: Vector2 = (t[1] as Vector2) + (t[2] as Vector2) * off
			if _wall_free(home, n, float(ew["y"]), q, 0.18, 0.02):   # the unit's own width, tight to a corner
				var f := q + n * (THICK * 0.5 + 0.004)
				var at := Vector3(f.x, 0.0, f.y)
				return {"spots": [at, at], "face": Vector3(n.x, 0.0, n.y), "side": float(t[5]), "stack": true}
			off += 0.05
	return {}


## True where the wall with inner normal `inn` through `q` (on the room's edge) is solid for a console's width at hand
## height, with nothing in front of it (the doorway's own clear box excepted).
static func _wall_free(home: Dictionary, inn: Vector2, floor_y: float, q: Vector2, half := 0.2, margin := 0.06) -> bool:
	var face := q + inn * (THICK * 0.5)
	var solid := false
	for w: Dictionary in home["walls"]:
		if (w["in"] as Vector2).distance_to(inn) > 0.01 or absf(float(w["floor_y"]) - floor_y) > 0.05:
			continue
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		if absf((face - a).dot(inn)) > 0.03:
			continue
		var run_len := a.distance_to(b)
		var d := (b - a).normalized()
		var t := (face - a).dot(d)
		if t < half + margin or t > run_len - half - margin:
			continue
		var hit := false
		for h: Dictionary in w["holes"]:
			if t + half > float(h["t0"]) - 0.06 and t - half < float(h["t1"]) + 0.06:
				hit = true
		if not hit:
			solid = true
			break
	if not solid:
		return false
	var across := Vector2(inn.y, -inn.x).abs()
	var lo := face - across * half
	var hi := face + inn * 0.4 + across * half
	var box_min := Vector2(minf(lo.x, hi.x), minf(lo.y, hi.y))
	var box_max := Vector2(maxf(lo.x, hi.x), maxf(lo.y, hi.y))
	for bl: Dictionary in home["blocked"]:
		if bl == home.get("door_block"):
			continue
		var by := float(bl["y"])
		if by > floor_y + PANEL_Y + 0.25 or by + float(bl["h"]) < floor_y + 0.9:
			continue
		var bx := float(bl["x"])
		var bz := float(bl["z"])
		var hw := float(bl["w"]) * 0.5
		var hd := float(bl["d"]) * 0.5
		if bx + hw > box_min.x and bx - hw < box_max.x and bz + hd > box_min.y and bz - hd < box_max.y:
			return false
	return true


## A console mounted flat on the wall at `at` (the wall's face, its centre height), looking along `face`: a dark back
## plate, a rounded lacquer (deco, with a brass bezel) or enamel housing, a lit screen and a status LED. The use box
## stays as the target, hidden.
static func _wall_unit(home: Dictionary, body: Node3D, at: Vector3, face: Vector3, kind: String) -> void:
	for c in body.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	var s := Shapes.new()
	var z := face.normalized()
	var x := Vector3.UP.cross(z).normalized()
	s.xf = Transform3D(Basis(x, Vector3.UP, z), at)
	var style := str(Fitout.STYLE.get(str(home["id"]), "neo"))
	var deco := style == "deco"
	s.rbox("dark", Vector3(0, 0, 0.008), Vector3(0.36, 0.32, 0.016), 0.006, 1)
	s.rbox("lacquer" if deco else "enamel", Vector3(0, 0, 0.034), Vector3(0.32, 0.27, 0.04), 0.014, 2)
	if deco:
		s.frame("brass", Vector3(0, 0.016, 0.055), 0.29, 0.2, 0.012, 0.006, 0.0)
	else:
		s.cbox("dark", Vector3(0, 0.016, 0.053), Vector3(0.28, 0.19, 0.004), 0.0)
	s.cbox("screen" if kind == "terminal" else "screen_amber", Vector3(0, 0.016, 0.056), Vector3(0.26, 0.17, 0.004), 0.0)
	s.cbox("dark", Vector3(-0.04, -0.103, 0.055), Vector3(0.15, 0.016, 0.004), 0.0)
	s.cbox("glow_green" if kind == "terminal" else "glow_cyan", Vector3(0.12, -0.103, 0.056), Vector3(0.016, 0.016, 0.004), 0.0)
	if style == "works" or style == "ruin":
		# surface-run cable up to the ceiling, as the rest of the wiring in these homes
		var top := float(home["entry_wall"]["y"]) + float(home["entry_wall"]["h"]) - at.y
		s.cyl("steel", Vector3(0.1, 0.135, 0.012), Vector3(0.1, top - 0.03, 0.012), 0.011, 0.011, 6, 0)
	s.commit(home["root"], func(key: String) -> ShaderMaterial: return _mat(home, key))


## What the door's use boxes look like (the boxes stay as the targets, hidden): a console on a post with a lit face
## (decorate, the home's own menu), and a dimmer lamp on a stand for the light moods.
static func _stand(home: Dictionary, body: Node3D, kind: String, facing: Vector3) -> void:
	for c in body.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	var s := Shapes.new()
	var z := facing.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var foot := Vector3(body.position.x, body.position.y - 1.15, body.position.z)
	s.xf = Transform3D(Basis(x, Vector3.UP, z), foot)
	var deco := str(Fitout.STYLE.get(str(home["id"]), "neo")) == "deco"
	var metal := "brass" if deco else "steel"
	if kind == "lamp":
		s.lathe("dark", Vector3.ZERO, [Vector2(0, 0), Vector2(0.15, 0.0), Vector2(0.15, 0.015), Vector2(0.07, 0.04), Vector2(0.02, 0.05), Vector2(0, 0.05)], 14)
		s.cyl(metal, Vector3(0, 0.04, 0), Vector3(0, 1.0, 0), 0.013, 0.013, 6, 0)
		s.cyl(metal, Vector3(0, 0.5, 0), Vector3(0, 0.53, 0), 0.02, 0.02, 6, 2)
		if deco:
			for k in 3:
				s.lathe("smoked", Vector3(0, 0.98 + float(k) * 0.11, 0), [Vector2(0.14 - float(k) * 0.025, 0.0), Vector2(0.14 - float(k) * 0.025, 0.1), Vector2(0.12 - float(k) * 0.025, 0.1)], 12)
				s.lathe("brass", Vector3(0, 0.975 + float(k) * 0.11, 0), [Vector2(0.142 - float(k) * 0.025, 0.0), Vector2(0.142 - float(k) * 0.025, 0.01)], 12)
		else:
			s.lathe("paper", Vector3(0, 0.98, 0), [Vector2(0.09, 0.0), Vector2(0.135, 0.07), Vector2(0.14, 0.17), Vector2(0.12, 0.29), Vector2(0.07, 0.34)], 12)
			for k in 3:
				s.lathe("wood_dark", Vector3(0, 1.03 + float(k) * 0.09, 0), [Vector2(0.142, 0.0), Vector2(0.142, 0.006)], 12)
		s.cyl("glow_amber", Vector3(0, 1.02, 0), Vector3(0, 1.28, 0), 0.06, 0.05, 8)
	else:
		s.rbox("dark", Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.24), 0.02, 1)
		s.cbox(metal, Vector3(0, 0.5, -0.02), Vector3(0.07, 0.9, 0.05), 0.012)
		s.cbox("dark", Vector3(0, 0.5, 0.008), Vector3(0.02, 0.8, 0.006), 0.0)
		s.xf = s.xf * Transform3D(Basis(Vector3(1, 0, 0), -0.5), Vector3(0, 1.08, 0))
		s.rbox("lacquer" if deco else "enamel", Vector3(0, 0.0, 0), Vector3(0.32, 0.26, 0.06), 0.02, 2)
		if deco:
			s.frame("brass", Vector3(0, 0.01, 0.031), 0.29, 0.21, 0.012, 0.006, 0.0)
		s.cbox("screen" if kind == "terminal" else "screen_amber", Vector3(0, 0.01, 0.031), Vector3(0.26, 0.18, 0.006), 0.0)
		s.cbox("glow_green" if kind == "terminal" else "glow_cyan", Vector3(0.12, -0.11, 0.031), Vector3(0.016, 0.016, 0.006), 0.0)
	s.commit(home["root"], func(key: String) -> ShaderMaterial: return _mat(home, key))


static func _ramp(home: Dictionary, ramp: Dictionary) -> void:
	var length := float(ramp["d"])
	var width := float(ramp["w"])
	var y0 := float(ramp["y0"])
	var y1 := float(ramp["y1"])
	var rise := y1 - y0
	var angle := atan2(rise, length)
	var box_len := sqrt(length * length + rise * rise)
	var mid_y := (y0 + y1) * 0.5 + 0.02
	var body := StaticBody3D.new()
	body.position = Vector3(ramp["x"], mid_y, ramp["z"])
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 1
	var size := Vector3(box_len, 0.16, width) if str(ramp["axis"]) == "x" else Vector3(width, 0.16, box_len)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	if str(ramp["axis"]) == "x":
		body.rotation.z = angle
	else:
		body.rotation.x = -angle
	home["root"].add_child(body)
	# What shows is a stair (the slope stays the walking surface): treads with nosings and risers on two stringers,
	# a handrail with balusters each side. Each tread's middle sits on the slope, so feet are never more than half a
	# rise off a step.
	var run := Vector3(1, 0, 0) if str(ramp["axis"]) == "x" else Vector3(0, 0, 1)
	var across := run.cross(Vector3.UP)
	var frame := Transform3D(Basis(run, Vector3.UP, across), Vector3(ramp["x"], mid_y + 0.08, ramp["z"]))
	var s := Shapes.new()
	var style := str(Fitout.STYLE.get(str(home["id"]), "neo"))
	var deco := style == "deco"
	var tread := "marble" if deco else ("steel" if style == "works" else "wood")
	var frame_key := "lacquer" if deco else ("steel" if style == "works" else "wood_dark")
	var rail := "brass" if deco else "steel"
	var n := maxi(3, int(ceil(absf(rise) / 0.19)))
	var du := length / float(n)
	s.xf = frame
	for i in n:
		var u := -length * 0.5 + du * (float(i) + 0.5)
		var top := u / length * rise
		s.cbox(tread, Vector3(u, top - 0.022, 0), Vector3(du + 0.03, 0.045, width - 0.1), 0.006)
		var low_side := -1.0 if rise > 0.0 else 1.0
		s.cbox(frame_key, Vector3(u + low_side * du * 0.5, top - 0.13, 0), Vector3(0.025, 0.2, width - 0.14), 0.0)
		for e: float in [-1.0, 1.0]:
			s.cyl(rail, Vector3(u, top, e * (width * 0.5 - 0.04)), Vector3(u, top + 0.92, e * (width * 0.5 - 0.04)), 0.011, 0.011, 6, 0)
	for e: float in [-1.0, 1.0]:
		s.cyl(rail, Vector3(-length * 0.5 - 0.05, -rise * 0.5 + 0.92, e * (width * 0.5 - 0.04)), Vector3(length * 0.5 + 0.05, rise * 0.5 + 0.92, e * (width * 0.5 - 0.04)), 0.024, 0.024, 8)
	s.xf = frame * Transform3D(Basis(Vector3(0, 0, 1), angle), Vector3.ZERO)
	for e: float in [-1.0, 1.0]:
		s.cbox(frame_key, Vector3(0, -0.12, e * (width * 0.5 - 0.03)), Vector3(box_len, 0.3, 0.05), 0.008)
	s.cbox(frame_key, Vector3(0, -0.2, 0), Vector3(box_len, 0.02, width - 0.1), 0.0)
	s.commit(home["root"], func(key: String) -> ShaderMaterial: return _mat(home, key))
	var reach := maxf(absf(rise), 0.4) + 0.5
	home["blocked"].append({
		"x": ramp["x"], "z": ramp["z"],
		"w": length if str(ramp["axis"]) == "x" else width,
		"d": width if str(ramp["axis"]) == "x" else length,
		"y": minf(y0, y1), "h": reach,
	})


# --- geometry helpers ---------------------------------------------------------

static func _geom(room: Dictionary, side: String) -> Dictionary:
	var x0 := float(room["x"]) - float(room["w"]) * 0.5
	var x1 := float(room["x"]) + float(room["w"]) * 0.5
	var z0 := float(room["z"]) - float(room["d"]) * 0.5
	var z1 := float(room["z"]) + float(room["d"]) * 0.5
	match side:
		"n":
			return {"a": Vector2(x0, z0), "b": Vector2(x1, z0), "in": Vector2(0, 1), "axis": "x", "side": side}
		"s":
			return {"a": Vector2(x0, z1), "b": Vector2(x1, z1), "in": Vector2(0, -1), "axis": "x", "side": side}
		"e":
			return {"a": Vector2(x1, z0), "b": Vector2(x1, z1), "in": Vector2(-1, 0), "axis": "z", "side": side}
		_:
			return {"a": Vector2(x0, z0), "b": Vector2(x0, z1), "in": Vector2(1, 0), "axis": "z", "side": side}


static func _opposite(side: String) -> String:
	match side:
		"n": return "s"
		"s": return "n"
		"e": return "w"
		_: return "e"


static func _joined(room: Dictionary, side: String) -> bool:
	return str(room.get("join", "")).contains(side)


static func _overlap(rooms: Array, index: int, side: String) -> Dictionary:
	var room: Dictionary = rooms[index]
	if room.get("platform", false):
		return {}
	var g := _geom(room, side)
	var other_side := _opposite(side)
	var best := {}
	var best_len := 0.0
	for j in rooms.size():
		if j == index:
			continue
		var other: Dictionary = rooms[j]
		if other.get("platform", false):
			continue
		if absf(float(room["y"]) - float(other["y"])) > 0.45:
			continue
		var og := _geom(other, other_side)
		var lo: float
		var hi: float
		var t0: float
		var t1: float
		if g["axis"] == "x":
			if absf(g["a"].y - og["a"].y) > 0.08:
				continue
			lo = maxf(g["a"].x, og["a"].x)
			hi = minf(g["b"].x, og["b"].x)
			t0 = lo - g["a"].x
			t1 = hi - g["a"].x
		else:
			if absf(g["a"].x - og["a"].x) > 0.08:
				continue
			lo = maxf(g["a"].y, og["a"].y)
			hi = minf(g["b"].y, og["b"].y)
			t0 = lo - g["a"].y
			t1 = hi - g["a"].y
		if hi - lo < 0.8 or hi - lo <= best_len:
			continue
		best_len = hi - lo
		best = {
			"t0": t0, "t1": t1,
			"full": _joined(room, side) or _joined(other, other_side),
		}
	return best


static func _runs(cuts: Array, length: float) -> Array:
	var clean: Array = []
	for cut in cuts:
		var a := clampf(float(cut["t0"]), 0.0, length)
		var b := clampf(float(cut["t1"]), 0.0, length)
		if b - a > 0.05:
			clean.append({"t0": a, "t1": b})
	clean.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["t0"]) < float(q["t0"]))
	var merged: Array = []
	for cut in clean:
		if merged.is_empty() or float(cut["t0"]) > float(merged[-1]["t1"]) - 0.02:
			merged.append({"t0": cut["t0"], "t1": cut["t1"]})
		else:
			merged[-1]["t1"] = maxf(float(merged[-1]["t1"]), float(cut["t1"]))
	var out: Array = []
	var cursor := 0.0
	for cut in merged:
		if float(cut["t0"]) - cursor > 0.12:
			out.append({"t0": cursor, "t1": float(cut["t0"])})
		cursor = float(cut["t1"])
	if length - cursor > 0.12:
		out.append({"t0": cursor, "t1": length})
	return out


static func _subtract(spans: Array, y0: float, y1: float) -> Array:
	var out: Array = []
	for s in spans:
		var a := float(s[0])
		var b := float(s[1])
		if y1 <= a + 0.02 or y0 >= b - 0.02:
			out.append([a, b])
		else:
			if y0 > a + 0.05:
				out.append([a, y0])
			if y1 < b - 0.05:
				out.append([y1, b])
	return out


static func _at(g: Dictionary, t: float) -> Vector2:
	return g["a"].lerp(g["b"], clampf(t, 0.0, 1.0))


static func _side_length(room: Dictionary, side: String) -> float:
	return float(room["w"]) if side == "n" or side == "s" else float(room["d"])


static func _room_index(home: Dictionary, room: Dictionary) -> int:
	var rooms: Array = home["spec"]["rooms"]
	for i in rooms.size():
		if rooms[i] == room:
			return i
	return -1


static func _side_of(g: Dictionary, _room: Dictionary) -> String:
	return str(g["side"])


static func _furnish(home: Dictionary, at: Vector3, yaw_deg: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = deg_to_rad(yaw_deg)
	home["root"].add_child(node)
	return node


static func _use_box(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = LAYER_USE
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


## The listing's bed and fridge were only use boxes (layer 2), so he walked through them and the camera sat inside
## them (17 Dec 2026). Now each is solid like a catalogue prop (make_prop: 92% of its footprint), carrying the use
## box's prompt so the player's ray finds it either way. Not where it stands on the way in (the door block): five
## listings put the fridge or bed there (unit4c, sumproom, corp, hostel, houseboat), and a solid one would trap him
## at the door; those stay walk-through until their layouts are fixed.
static func _solid(home: Dictionary, node: Node3D, use: StaticBody3D, at: Vector3, yaw_deg: float, w: float, d: float, h: float) -> void:
	var db: Dictionary = home.get("door_block", {})
	if not db.is_empty():
		var swapped := int(round(fposmod(yaw_deg, 360.0))) % 180 == 90
		var fw := d if swapped else w
		var fd := w if swapped else d
		var mine := Rect2(at.x - fw * 0.5, at.z - fd * 0.5, fw, fd)
		var door := Rect2(float(db["x"]) - float(db["w"]) * 0.5, float(db["z"]) - float(db["d"]) * 0.5, float(db["w"]), float(db["d"]))
		if mine.intersects(door) and absf(at.y - float(db["y"])) < 1.0:
			return
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(w * 0.92, h, d * 0.92)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = h * 0.5
	body.add_child(cs)
	if use != null:
		for key in ["tip", "prompt", "action"]:
			if use.has_meta(key):
				body.set_meta(key, use.get_meta(key))
	node.add_child(body)


static func _block_yaw(home: Dictionary, at: Vector3, w: float, d: float, yaw_deg: float, y: float, h: float) -> void:
	var swapped := int(round(fposmod(yaw_deg, 360.0))) % 180 == 90
	home["blocked"].append({
		"x": at.x, "z": at.z,
		"w": d if swapped else w,
		"d": w if swapped else d,
		"y": y, "h": h,
	})


# --- materials ----------------------------------------------------------------

static func _lights(home: Dictionary, world) -> void:
	var lp := PackedVector3Array()
	var lc := PackedVector3Array()
	lp.resize(96)
	lc.resize(96)
	var spec: Dictionary = home["spec"]
	var origin: Vector3 = home["root"].position
	var n := 0
	var keys: Array = []
	for L in spec.get("lights", []):
		if n >= 16:
			break
		var at: Vector3 = L["at"]
		var col: Color = L["col"]
		lp[n] = origin + at
		lc[n] = Vector3(col.r, col.g, col.b) * float(L.get("s", 0.8))
		# The room's main lamps (the first, and any as strong as 0.5) light the room in near-white; the rest are
		# coloured accents (homes.gd `_push_live_lights` colours them by the mood).
		keys.append(n == 0 or float(L.get("s", 0.8)) >= 0.5)
		n += 1
	home["light_pos"] = lp
	home["light_col"] = lc
	home["light_n"] = n
	home["light_key"] = keys
	home["fog"] = world.FOG


static func _mat(home: Dictionary, key: String) -> ShaderMaterial:
	if home["mats"].has(key):
		return home["mats"][key]
	var look: Dictionary = home["spec"]["look"]
	var tex: Texture2D = _tex["dark"]
	var tint := Color.WHITE
	var emission := 0.0
	var uv := Vector2(3, 2)
	# The shell (walls, floors, ceilings) is mapped in the world, so a pattern keeps its size whatever the
	# room's: "wall", "floor", "ceil", and "shell:<key>" for a finish laid on one of them.
	var laid := 0.0
	if key == "wall":
		var wall_key := _laid_key(str(look["wall"]))
		tex = _tex[wall_key]
		tint = look["wall_tint"]
		laid = ITex.metres(wall_key)
	elif key == "floor":
		var floor_key := _laid_key(str(look["floor"]))
		tex = _tex[floor_key]
		tint = look["floor_tint"]
		laid = ITex.metres(floor_key)
	elif key == "ceil":
		tex = _tex["plaster"]
		tint = (look["wall_tint"] as Color).lerp(Color(1, 1, 1), 0.4)
		laid = ITex.metres("plaster")
	elif key.begins_with("shell:"):
		var inner := _laid_key(key.substr(6))
		if inner.begins_with("glow"):
			tex = _tex["glow"]
			tint = _glow_tint(inner)
			emission = 1.0
		elif _tex.has(inner):
			tex = _tex[inner]
		laid = ITex.metres(inner)
	elif key == "skirt":
		tex = _tex["plastic"]
		tint = (look["wall_tint"] as Color) * 0.4
		tint.a = 1.0
	elif key == "frame":
		tex = _tex["metal"]
		tint = Color(0.5, 0.52, 0.56)
		laid = 1.0
	elif key.begins_with("tower_"):
		tex = _tex[key]
		tint = Color(0.8, 0.8, 0.85).lerp(look["city"], 0.3)
		laid = ITex.metres(key)
	elif key.begins_with("backdrop"):
		tex = _tex[key]
		tint = Color(1, 1, 1).lerp(look["city"], 0.25)
		emission = 1.0
		uv = Vector2(3, 2)
	elif key == "streak":
		tex = _tex["streak"]
		emission = 1.0
		uv = Vector2(3, 2)
	elif key == "trim":
		tex = _tex["glow"]
		tint = look["trim"]
		emission = 1.0
	elif key == "door":
		tex = Doors.leaf("flat", look["trim"])
	elif key == "door_frame":
		tex = Doors.steel()
	elif key.begins_with("city"):
		tex = _tex[key] if _tex.has(key) else _tex["city"]
		tint = look["city"]
		emission = 1.0
		uv = Vector2(3, 2)
	elif key == "rain":
		tex = _tex["rain"]
		tint = Color(0.9, 0.95, 1.0)
		emission = 1.0
		uv = Vector2(3, 2)
	elif key == "water":
		tex = _tex["water"]
		tint = Color(0.5, 0.85, 1.0)
		emission = 0.4
	elif key.begins_with("glow"):
		tex = _tex["glow"]
		tint = _glow_tint(key)
		emission = 1.0
	elif key == "paper":
		tex = _tex["paper"]
		tint = Color(1.0, 0.85, 0.62)
		emission = 0.45
	elif _tex.has(key):
		tex = _tex[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("uv_scale", uv)
	if laid > 0.0:
		m.set_shader_parameter("world_uv", 1.0 / laid)
		m.set_shader_parameter("uv_origin", (home["root"] as Node3D).position)
	m.set_shader_parameter("fog_color", home["fog"])
	m.set_shader_parameter("fog_start", 28.0)
	m.set_shader_parameter("fog_length", 90.0)
	m.set_shader_parameter("ambient", ambient_for(home, key))
	if key.begins_with("glow") or key == "trim":
		m.set_shader_parameter("flicker", 0.55)
		m.set_shader_parameter("pulse_seed", fmod(float(absi(key.hash() % 997)) / 997.0, 1.0))
	_bind(home, m)
	home["mats"][key] = m
	return m


## Timber laid as a floor, wall or ceiling is boards; the same key on furniture is one piece of wood.
static func _laid_key(key: String) -> String:
	return key + "_floor" if key == "wood" or key == "wood_dark" else key


static func _part_mat(home: Dictionary, key: String, item: Dictionary) -> ShaderMaterial:
	if key.begins_with("word:"):
		return _art_mat(home, "word:" + str(item.get("word", key.substr(5))), false)
	if key.begins_with("poster:"):
		return _art_mat(home, key, null)
	return _mat(home, key)


static func _art_mat(home: Dictionary, key: String, _unused) -> ShaderMaterial:
	if home["mats"].has(key):
		return home["mats"][key]
	var tex: Texture2D
	if key.begins_with("word:"):
		tex = _word_tex(key.substr(5))
	else:
		tex = _poster_tex(key.substr(7))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("tint", Color.WHITE)
	m.set_shader_parameter("emission", 0.0)
	m.set_shader_parameter("uv_scale", Vector2(3, 2))
	m.set_shader_parameter("fog_color", home["fog"])
	m.set_shader_parameter("fog_start", 28.0)
	m.set_shader_parameter("ambient", ambient_for(home, key))
	_bind(home, m)
	home["mats"][key] = m
	return m


static func _bind(home: Dictionary, m: ShaderMaterial) -> void:
	m.set_shader_parameter("light_pos", home["light_pos"])
	m.set_shader_parameter("light_col", home["light_col"])
	m.set_shader_parameter("light_count", home["light_n"])
	m.set_shader_parameter("light_radius", LIGHT_RADIUS)
	m.set_shader_parameter("falloff", FALLOFF)


## The base light a material gets with no lamp near (5 Dec 2026). The mood (homes.gd `_apply_mood`) writes
## home["amb"]: "room" for floors, furniture and everything else (near neutral, so a marble floor stays marble),
## "wall" for the bare walls and ceiling (they carry the mood's colour). Before a mood is set: the listing's
## ambient, mostly greyed and dimmed. The window views' tower faces are lit by the city, not the room.
static func ambient_for(home: Dictionary, key: String) -> Vector3:
	var look: Dictionary = home["spec"]["look"]
	var base: Color = look["ambient"]
	if key.begins_with("tower_"):
		var t: Color = base * 1.9 + (look["city"] as Color) * 0.16     # no lamp of ours reaches them
		return Vector3(t.r, t.g, t.b)
	var amb: Dictionary = home.get("amb", {})
	var room: Color = amb.get("room", neutral_ambient(base) * 0.6)
	var c: Color = room
	if key == "wall" or key == "ceil" or key == "skirt":
		c = amb.get("wall", room)
	return Vector3(c.r, c.g, c.b)


## A listing's ambient with most of its colour taken out (its brightness kept).
static func neutral_ambient(base: Color) -> Color:
	var lum := base.r * 0.3 + base.g * 0.5 + base.b * 0.2
	return Color(lum, lum, lum).lerp(base, 0.3)


static func _glow_tint(key: String) -> Color:
	match key:
		"glow_pink": return Color(1.0, 0.3, 0.65)
		"glow_cyan": return Color(0.3, 0.9, 1.0)
		"glow_amber": return Color(1.0, 0.7, 0.25)
		"glow_green": return Color(0.35, 1.0, 0.5)
		"glow_violet": return Color(0.65, 0.4, 1.0)
		"glow_warm": return Color(1.0, 0.82, 0.55)
		"glow_wine": return Color(0.7, 0.15, 0.25)
		"glow_white": return Color(0.92, 0.95, 1.0)
		"glow_red": return Color(1.0, 0.2, 0.15)
		_: return Color(1, 1, 1)


static func _box(parent: Node3D, mat: Material, pos: Vector3, size: Vector3, collide: bool, layer := 1) -> Node3D:
	if size.x < 0.02 or size.y < 0.02 or size.z < 0.02:
		return null
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.subdivide_width = clampi(int(size.x / 1.3), 0, 12)
	mesh.subdivide_height = clampi(int(size.y / 1.3), 0, 8)
	mesh.subdivide_depth = clampi(int(size.z / 1.3), 0, 12)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = layer
	body.collision_mask = 0 if layer != LAYER_WORLD else 1
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.position = Vector3.ZERO
	body.add_child(mi)
	parent.add_child(body)
	return body


static func _ensure_tex() -> void:
	if not _tex.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	_tex["plaster"] = Tex.plaster(rng, Color(0.62, 0.6, 0.58))
	_tex["dark"] = Tex.plaster(rng, Color(0.16, 0.16, 0.18))
	_tex["concrete"] = Tex.noise(rng, Color(0.5, 0.5, 0.52), 0.05)
	_tex["rust"] = Tex.noise(rng, Color(0.5, 0.3, 0.18), 0.06)
	_tex["metal"] = Tex.noise(rng, Color(0.55, 0.58, 0.62), 0.04)
	_tex["wood"] = Tex.planks(rng, Color(0.5, 0.36, 0.24))
	_tex["wood_dark"] = Tex.planks(rng, Color(0.32, 0.2, 0.13))
	_tex["tile"] = Tex.paving(rng)
	_tex["stone"] = Tex.noise(rng, Color(0.7, 0.68, 0.64), 0.04)
	_tex["plastic"] = Tex.noise(rng, Color(0.75, 0.76, 0.8), 0.03)
	_tex["cabinet"] = Tex.panel(rng, Color(0.22, 0.24, 0.3), Color(0.4, 0.45, 0.55))
	_tex["glass"] = Tex.noise(rng, Color(0.55, 0.7, 0.78), 0.02)
	_tex["sheet"] = Tex.fabric(rng, Color(0.82, 0.82, 0.78))
	_tex["fabric_teal"] = Tex.fabric(rng, Color(0.15, 0.4, 0.42))
	_tex["fabric_wine"] = Tex.fabric(rng, Color(0.45, 0.14, 0.24))
	_tex["fabric_ink"] = Tex.fabric(rng, Color(0.12, 0.14, 0.22))
	_tex["fabric_sand"] = Tex.fabric(rng, Color(0.7, 0.62, 0.48))
	_tex["fabric_olive"] = Tex.fabric(rng, Color(0.32, 0.36, 0.2))
	_tex["fabric_gold"] = Tex.fabric(rng, Color(0.62, 0.48, 0.22))
	_tex["plant"] = Tex.noise(rng, Color(0.18, 0.48, 0.24), 0.08)
	_tex["plant_dark"] = Tex.noise(rng, Color(0.08, 0.26, 0.14), 0.08)
	_tex["screen"] = Tex.screen(rng, Color(0.4, 1.0, 0.75))
	_tex["screen_amber"] = Tex.screen(rng, Color(1.0, 0.7, 0.3))
	_tex["glow"] = Tex.noise(rng, Color(1, 1, 1), 0.0)
	_tex["water"] = Tex.water(rng)
	_tex["graff"] = _graff_tex(rng)
	for vista in ["street", "dock", "crown", "heights", "sky"]:
		_tex["city_%s_near" % vista] = _city_tex(vista, 0)
		_tex["city_%s_mid" % vista] = _city_tex(vista, 1)
		_tex["city_%s_far" % vista] = _city_tex(vista, 2)
	_tex["city"] = _tex["city_street_mid"]
	_tex["city_far"] = _tex["city_street_far"]
	_tex["city_mid"] = _tex["city_street_mid"]
	_tex["city_near"] = _tex["city_street_near"]
	_tex["rain"] = _rain_tex()
	# The repaint for the clean picture (interior_tex.gd). The old painters above still run: `graff` and the
	# screens are still theirs, and their random numbers come from this function's own generator.
	var repaint := {
		"plaster": ["plaster", Color(0.62, 0.6, 0.58)], "dark": ["plaster", Color(0.16, 0.16, 0.18)],
		"concrete": ["concrete", Color(0.5, 0.5, 0.52)], "rust": ["rust", Color(0.5, 0.3, 0.18)],
		"metal": ["metal", Color(0.55, 0.58, 0.62)], "wood": ["grain", Color(0.5, 0.36, 0.24)],
		"wood_dark": ["grain", Color(0.32, 0.2, 0.13)], "wood_floor": ["planks", Color(0.5, 0.36, 0.24)],
		"wood_dark_floor": ["planks", Color(0.32, 0.2, 0.13)], "tile": ["tile", Color(0.6, 0.62, 0.64)],
		"stone": ["stone", Color(0.7, 0.68, 0.64)], "plastic": ["plastic", Color(0.75, 0.76, 0.8)],
		"cabinet": ["cabinet", Color(0.26, 0.29, 0.36)], "glass": ["glass", Color(0.55, 0.7, 0.78)],
		"sheet": ["sheet", Color(0.82, 0.82, 0.78)], "fabric_teal": ["fabric", Color(0.15, 0.4, 0.42)],
		"fabric_wine": ["fabric", Color(0.45, 0.14, 0.24)], "fabric_ink": ["fabric", Color(0.12, 0.14, 0.22)],
		"fabric_sand": ["fabric", Color(0.7, 0.62, 0.48)], "fabric_olive": ["fabric", Color(0.32, 0.36, 0.2)],
		"fabric_gold": ["fabric", Color(0.62, 0.48, 0.22)], "plant": ["plant", Color(0.18, 0.48, 0.24)],
		"plant_dark": ["plant", Color(0.08, 0.26, 0.14)],
		"tower_a": ["tower", Color(0.30, 0.31, 0.40)], "tower_b": ["tower", Color(0.40, 0.33, 0.32)],
		"streak": ["streak", Color.WHITE],
		# fit-out (fitout.gd)
		"laminate": ["plastic", Color(0.6, 0.57, 0.5)], "laminate_top": ["stone", Color(0.5, 0.48, 0.44)],
		"steel": ["metal", Color(0.4, 0.41, 0.43)], "enamel": ["plastic", Color(0.78, 0.77, 0.73)],
		"tile_white": ["tile", Color(0.74, 0.74, 0.71)], "tile_dark": ["tile", Color(0.2, 0.21, 0.21)],
		"marble": ["stone", Color(0.74, 0.72, 0.68)], "marble_dark": ["stone", Color(0.15, 0.14, 0.14)],
		"brass": ["metal", Color(0.6, 0.48, 0.3)], "bronze": ["metal", Color(0.36, 0.28, 0.2)],
		"lacquer": ["plastic", Color(0.09, 0.09, 0.1)], "smoked": ["glass", Color(0.2, 0.22, 0.24)],
		"paper": ["sheet", Color(0.86, 0.8, 0.66)], "rubber": ["plastic", Color(0.1, 0.1, 0.1)],
		"towel": ["fabric", Color(0.68, 0.66, 0.6)], "plaster_raw": ["concrete", Color(0.55, 0.52, 0.48)],
		"plaster_deco": ["plaster", Color(0.62, 0.6, 0.57)], "hazard": ["plastic", Color(0.55, 0.47, 0.18)],
	}
	for key in repaint:
		_tex[key] = ITex.get_tex(key, repaint[key][0], repaint[key][1])
	for vista in ["street", "dock", "crown", "heights", "sky"]:
		_tex["backdrop_" + vista] = ITex.get_tex("backdrop_" + vista, "backdrop")


static func _rain_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.02, 0.04, 0.08, 1))
	for i in 18:
		var x := 2 + (i * 3) % 60
		for y in 64:
			if (y + i * 7) % 6 < 3:
				img.set_pixel(x, y, Color(0.85, 0.95, 1.0, 0))
				if x + 1 < 64:
					img.set_pixel(x + 1, y, Color(0.7, 0.85, 1.0, 0))
	return ImageTexture.create_from_image(img)


static func vista_of(spec: Dictionary) -> String:
	if spec.has("vista"):
		return str(spec["vista"])     # a listing may name its view (listings.gd: Kiln, the Saltflats, the highrise)
	var door: Dictionary = spec.get("door", {})
	var kind := str(door.get("kind", "zone"))
	var price := int(spec.get("price", 0))
	if kind == "heights":
		return "heights"
	if kind == "deck":
		return "sky" if price >= 12000 else "crown"
	var zone := str(door.get("zone", "ward"))
	if zone == "dock":
		return "dock"
	if zone == "core":
		return "sky" if price >= 10000 else "crown"
	return "street"


static func _graff_tex(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.35, 0.34, 0.32, 1))
	for i in 8:
		var c := Color(rng.randf_range(0.2, 1.0), rng.randf_range(0.1, 0.6), rng.randf_range(0.3, 0.9), 1)
		img.fill_rect(Rect2i(rng.randi_range(0, 40), rng.randi_range(4, 40), rng.randi_range(8, 28), rng.randi_range(4, 16)), c)
	# Detail round 3: the 512 px wall (textures_hd.gd `graffiti`) takes over; the draws above stay (shared generator).
	if Tex.Hd.size() > 0:
		return Tex.Hd.cached("graffiti", [])
	return ImageTexture.create_from_image(img)


static func _skin(home: Dictionary, slot: String, mat: Material, pos: Vector3, size: Vector3, collide: bool) -> void:
	var node := _box(home["root"], mat, pos, size, collide)
	if node == null:
		return
	if not home.has("skin"):
		home["skin"] = {}
	if not (home["skin"] as Dictionary).has(slot):
		home["skin"][slot] = []
	if node is MeshInstance3D:
		home["skin"][slot].append(node)
	else:
		for child in node.get_children():
			if child is MeshInstance3D:
				home["skin"][slot].append(child)


static func _tinted(home: Dictionary, base: ShaderMaterial, key: String, tint_name: String) -> ShaderMaterial:
	var cache := key + "@" + tint_name
	if home["mats"].has(cache):
		return home["mats"][cache]
	var m: ShaderMaterial = base.duplicate()
	var col := _tint_color(tint_name)
	var cur = m.get_shader_parameter("tint")
	var tint := Color(col.r, col.g, col.b)
	if cur is Color:
		tint = Color((cur as Color).r * col.r, (cur as Color).g * col.g, (cur as Color).b * col.b)
	m.set_shader_parameter("tint", tint)
	_bind(home, m)
	home["mats"][cache] = m
	return m


static func _tint_color(name: String) -> Color:
	match name:
		"pink": return Color(1.0, 0.45, 0.7)
		"cyan": return Color(0.4, 0.9, 1.0)
		"amber": return Color(1.0, 0.72, 0.35)
		"wine": return Color(0.75, 0.28, 0.4)
		"ink": return Color(0.35, 0.4, 0.6)
		"sand": return Color(0.9, 0.78, 0.55)
		"chrome": return Color(0.78, 0.82, 0.88)
		_: return Color.WHITE


static func _city_tex(vista: String, layer: int) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var top := Color(0.1, 0.06, 0.2)
	var horizon := Color(0.85, 0.4, 0.55)
	var block := Color(0.12, 0.1, 0.16)
	var water_y := -1
	match vista:
		"dock":
			top = Color(0.05, 0.08, 0.14)
			horizon = Color(0.15, 0.35, 0.4)
			block = Color(0.1, 0.12, 0.14)
			water_y = 36
		"crown":
			top = Color(0.12, 0.05, 0.22)
			horizon = Color(0.7, 0.2, 0.55)
			block = Color(0.08, 0.07, 0.14)
		"heights":
			top = Color(0.08, 0.1, 0.22)
			horizon = Color(0.35, 0.28, 0.4)
			block = Color(0.16, 0.14, 0.18)
		"sky":
			top = Color(0.05, 0.04, 0.16)
			horizon = Color(0.95, 0.45, 0.55)
			block = Color(0.06, 0.05, 0.12)
		_:
			top = Color(0.14, 0.08, 0.16)
			horizon = Color(0.9, 0.5, 0.3)
			block = Color(0.14, 0.1, 0.12)
	for y in 64:
		for x in 64:
			var t := float(y) / 63.0
			img.set_pixel(x, y, top.lerp(horizon, t * t))
	if water_y > 0:
		img.fill_rect(Rect2i(0, water_y, 64, 64 - water_y), Color(0.05, 0.12, 0.18, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = vista.hash() + layer * 41
	var towers := 8 if vista == "sky" else (16 if vista == "street" else 11)
	var min_top := 8 if vista == "sky" else (28 if vista == "heights" else 16)
	for i in towers:
		var bw := rng.randi_range(4, 14 if layer == 0 else 9)
		var bx := rng.randi_range(0, maxi(1, 64 - bw))
		var roof := rng.randi_range(min_top, 46)
		if vista == "heights":
			roof = int(lerp(50, 28, float(bx) / 64.0)) + rng.randi_range(-4, 4)
		img.fill_rect(Rect2i(bx, roof, bw, 64 - roof), block)
		for wy in range(roof + 2, 62, 3 + layer):
			for wx in range(bx + 1, bx + bw - 1, 2):
				if rng.randf() < (0.55 if layer == 0 else 0.3):
					var lit := Color(rng.randf_range(0.8, 1.0), rng.randf_range(0.5, 0.95), rng.randf_range(0.3, 0.75), 0)
					img.set_pixel(wx, wy, lit)
	for x in 64:
		img.set_pixel(x, 48, Color(horizon.r, horizon.g, horizon.b, 0))
	return ImageTexture.create_from_image(img)


static func _word_tex(word: String) -> ImageTexture:
	if _art.has("w" + word):
		return _art["w" + word]
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.04, 0.04, 0.07, 1))
	var glyphs := _glyphs()
	var scale := 2 if word.length() > 5 else 3
	var gw := 5 * scale
	var gap := scale
	var total := word.length() * gw + (word.length() - 1) * gap
	var x0 := (64 - total) / 2
	var y0 := (32 - 5 * scale) / 2
	for i in word.length():
		var ch := word.substr(i, 1)
		var rows: Array = glyphs.get(ch, glyphs[" "])
		for ry in rows.size():
			var row: String = rows[ry]
			for rx in row.length():
				if row.substr(rx, 1) != "1":
					continue
				for dy in scale:
					for dx in scale:
						var px := x0 + i * (gw + gap) + rx * scale + dx
						var py := y0 + ry * scale + dy
						if px >= 0 and px < 64 and py >= 0 and py < 32:
							img.set_pixel(px, py, Color(1, 1, 1, 0))
	var tex := ImageTexture.create_from_image(img)
	_art["w" + word] = tex
	return tex


static func _poster_tex(kind: String) -> ImageTexture:
	if _art.has("p" + kind):
		return _art["p" + kind]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.08, 0.07, 0.1, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	match kind:
		"sky":
			img.fill_rect(Rect2i(0, 0, 64, 30), Color(0.1, 0.05, 0.16, 1))
			for i in 8:
				var x := 4 + i * 7
				var h := rng.randi_range(12, 28)
				img.fill_rect(Rect2i(x, 34, 5, h), Color(0.15, 0.12, 0.2, 1))
				img.set_pixel(x + 2, 36, Color(1, 0.4, 0.7, 0))
		"face":
			img.fill(Color(0.2, 0.08, 0.14, 1))
			img.fill_rect(Rect2i(18, 10, 28, 36), Color(0.85, 0.7, 0.6, 1))
			img.fill_rect(Rect2i(24, 22, 4, 4), Color(0.1, 0.1, 0.15, 1))
			img.fill_rect(Rect2i(36, 22, 4, 4), Color(0.1, 0.1, 0.15, 1))
			img.fill_rect(Rect2i(28, 36, 8, 3), Color(0.4, 0.15, 0.2, 1))
			img.set_pixel(26, 24, Color(0.3, 0.9, 1, 0))
		"kanji":
			img.fill(Color(0.85, 0.8, 0.7, 1))
			for x in [16, 32, 48]:
				img.fill_rect(Rect2i(x, 8, 3, 48), Color(0.1, 0.05, 0.08, 1))
			img.fill_rect(Rect2i(12, 20, 40, 3), Color(0.1, 0.05, 0.08, 1))
			img.fill_rect(Rect2i(12, 40, 40, 3), Color(0.5, 0.05, 0.1, 1))
		"circuit":
			img.fill(Color(0.05, 0.1, 0.12, 1))
			for i in 12:
				var y := 4 + i * 5
				img.fill_rect(Rect2i(4, y, 56, 1), Color(0.1, 0.35, 0.4, 1))
				img.set_pixel(8 + (i * 5) % 48, y, Color(0.3, 1, 0.7, 0))
		_:
			for i in 30:
				var x := rng.randi_range(2, 60)
				var y := rng.randi_range(2, 60)
				var c := Color(rng.randf(), rng.randf() * 0.4, rng.randf() * 0.8, 0 if rng.randf() < 0.5 else 1)
				img.fill_rect(Rect2i(x, y, rng.randi_range(2, 8), rng.randi_range(2, 6)), c)
	var tex := ImageTexture.create_from_image(img)
	# Detail round 3: the 512 px print (textures_hd.gd `poster`) takes over; the 64 px painter above still runs.
	if Tex.Hd.size() > 0:
		tex = Tex.Hd.cached("poster", [kind])
	_art["p" + kind] = tex
	return tex


static func _glyphs() -> Dictionary:
	return {
		"A": ["01110", "10001", "11111", "10001", "10001"],
		"B": ["11110", "10001", "11110", "10001", "11110"],
		"C": ["01111", "10000", "10000", "10000", "01111"],
		"D": ["11110", "10001", "10001", "10001", "11110"],
		"E": ["11111", "10000", "11110", "10000", "11111"],
		"F": ["11111", "10000", "11110", "10000", "10000"],
		"G": ["01111", "10000", "10111", "10001", "01111"],
		"H": ["10001", "10001", "11111", "10001", "10001"],
		"I": ["11111", "00100", "00100", "00100", "11111"],
		"J": ["00111", "00010", "00010", "10010", "01100"],
		"K": ["10001", "10010", "11100", "10010", "10001"],
		"L": ["10000", "10000", "10000", "10000", "11111"],
		"M": ["10001", "11011", "10101", "10001", "10001"],
		"N": ["10001", "11001", "10101", "10011", "10001"],
		"O": ["01110", "10001", "10001", "10001", "01110"],
		"P": ["11110", "10001", "11110", "10000", "10000"],
		"Q": ["01110", "10001", "10101", "10010", "01101"],
		"R": ["11110", "10001", "11110", "10010", "10001"],
		"S": ["01111", "10000", "01110", "00001", "11110"],
		"T": ["11111", "00100", "00100", "00100", "00100"],
		"U": ["10001", "10001", "10001", "10001", "01110"],
		"V": ["10001", "10001", "10001", "01010", "00100"],
		"W": ["10001", "10001", "10101", "11011", "10001"],
		"X": ["10001", "01010", "00100", "01010", "10001"],
		"Y": ["10001", "01010", "00100", "00100", "00100"],
		"Z": ["11111", "00010", "00100", "01000", "11111"],
		"0": ["01110", "10011", "10101", "11001", "01110"],
		"1": ["00100", "01100", "00100", "00100", "01110"],
		"2": ["01110", "10001", "00110", "01000", "11111"],
		"3": ["11110", "00001", "01110", "00001", "11110"],
		"4": ["10010", "10010", "11111", "00010", "00010"],
		"5": ["11111", "10000", "11110", "00001", "11110"],
		"6": ["01110", "10000", "11110", "10001", "01110"],
		"7": ["11111", "00010", "00100", "01000", "01000"],
		"8": ["01110", "10001", "01110", "10001", "01110"],
		"9": ["01110", "10001", "01111", "00001", "01110"],
		" ": ["00000", "00000", "00000", "00000", "00000"],
	}
