extends RefCounted
## Hand-built models for the furniture people look at most (beds, sofas, chairs, tables, desks, wardrobe, kitchen
## pieces, screens, lamps), drawn into a shapes.gd builder `s`. shapes.gd `item_meshes` asks `build(s, item)` first;
## true means the model replaced the piece's boxes. Every model stays inside the piece's w x d x h (base centre at
## the origin, front +z, back -z), so collision, decorate mode, sitting and sleeping are unchanged.
## Style: catalogue meshes are shared by every home, so the parts that change with a home's look use alias keys
## that fitout.gd `style_mats` binds per home: fx_metal (brass in deco homes, steel elsewhere), fx_wood (lacquer /
## timber), fx_trim (brass / dark piping), fx_shell (lacquer / enamel appliance bodies).
## Budget: about 500 triangles a piece (tools/furn_showroom.gd STATS=1 prints them). No random numbers.

const Props := preload("res://scripts/housing/propmodels.gd")
const METAL := "fx_metal"
const WOOD := "fx_wood"
const TRIM := "fx_trim"
const SHELL := "fx_shell"


static func build(s, item: Dictionary) -> bool:
	var id := str(item["id"])
	var w := float(item["w"])
	var d := float(item["d"])
	var h := float(item["h"])
	var fab := _first(item)
	match id:
		"double_bed":
			bed(s, 1.75, 2.25, {"frame": "wood", "linen": "sheet", "throw": "fabric_wine", "head": "panel"})
		"canopy_bed":
			bed(s, 1.75, 2.25, {"frame": "wood_dark", "linen": "sheet", "throw": "fabric_ink", "head": "slab", "canopy": "fabric_gold"})
		"platform_bed":
			bed(s, 1.7, 2.25, {"frame": "wood", "linen": "sheet", "throw": "fabric_ink", "head": "tall", "legs": "plinth", "base": 0.05})
		"futon":
			_futon(s, w, d)
		"waterbed":
			bed(s, 1.9, 2.3, {"frame": "wood_dark", "linen": "sheet", "throw": "fabric_teal", "head": "none", "legs": "plinth", "base": 0.04, "mattress": "glow_cyan"})
		"cot":
			_cot(s)
		"bunk_bed":
			_bunk(s)
		"round_bed":
			_round_bed(s)
		"velvet_daybed":
			_daybed(s, w, d, fab)
		"sofa_deep":
			sofa(s, w, d, h, fab, true, 3)
		"sofa_armless":
			sofa(s, w, d, h, fab, false, 2)
		"loveseat":
			sofa(s, w, d, h, fab, true, 2)
		"chaise_long":
			_chaise(s, fab)
		"sectional_corner":
			_sectional(s, fab)
		"armchair_club":
			_armchair(s, fab, 0.85, true)
		"lounge_recline":
			_armchair(s, fab, 1.05, false)
		"gaming_throne":
			_gaming(s)
		"task_chair":
			_task(s)
		"stool_short":
			_stool_low(s)
		"stool_bar":
			_stool_bar(s)
		"cushion_square":
			s.rbox(fab, Vector3(0, 0.075, 0), Vector3(w - 0.04, 0.15, d - 0.04), 0.06, 1, Vector3(0, 0.025, 0))
			s.cyl(TRIM, Vector3(0, 0.15, 0), Vector3(0, 0.162, 0), 0.025, 0.02, 6, 1)
		"cushion_round":
			s.lathe(fab, Vector3.ZERO, [Vector2(0, 0.0), Vector2(w * 0.42, 0.0), Vector2(w * 0.49, 0.06), Vector2(w * 0.45, 0.12), Vector2(w * 0.25, 0.15), Vector2(0, 0.155)], 14)
		"pouffe":
			s.lathe("fabric_gold", Vector3.ZERO, [Vector2(0, 0), Vector2(0.21, 0), Vector2(0.25, 0.08), Vector2(0.255, 0.22), Vector2(0.22, 0.33), Vector2(0.1, 0.355), Vector2(0, 0.35)], 14)
			s.lathe("fabric_wine", Vector3(0, 0.345, 0), [Vector2(0, 0), Vector2(0.03, 0.005), Vector2(0, 0.015)], 6)
		"slat_bench":
			_bench(s)
		"diner_booth":
			_booth(s)
		"conversation_pit":
			_pit(s)
		"coffee_slab":
			_slab_table(s, w, d, h)
		"coffee_glass":
			_glass_table(s, w, d, h)
		"side_table":
			_leg_table(s, w, d, h, "wood", 0.04, true, false)
		"dining_rect":
			_leg_table(s, w, d, h, "wood", 0.05, false, true)
		"dining_round":
			_pedestal_table(s)
		"nightstand":
			_nightstand(s)
		"kotatsu":
			_kotatsu(s)
		"console_table":
			_console(s)
		"crate_table":
			_crate(s)
		"bar_counter":
			_bar(s)
		"cyberdesk":
			_cyberdesk(s)
		"corner_desk":
			_corner_desk(s)
		"standing_desk":
			_standing_desk(s)
		"kitchen_island":
			_island(s)
		"wardrobe":
			_wardrobe(s)
		"fridge_tall":
			fridge(s, 0.7, 1.7, 0.6, false)
		"fridge_mini":
			fridge(s, 0.5, 0.85, 0.6, true)
		"cabinet_run":
			base_units(s, 1.6, 0.9, 0.55, "cabinet", "wood_dark", "stone", 0.0, 0.0)
		"sink_unit":
			base_units(s, 0.9, 0.9, 0.55, "cabinet", "wood_dark", "stone", 0.0, -1.0)
		"stove":
			_stove(s)
		"microwave":
			_microwave(s)
		"wall_screen":
			_wall_screen(s)
		"crt_stack":
			_crts(s)
		"floor_lamp":
			_floor_lamp(s)
		"desk_lamp":
			_desk_lamp(s)
		"paper_lantern":
			_lantern(s)
		"tube_floor":
			_tube_lamp(s)
		"sling_chair":
			_sling(s)
		_:
			return Props.build(s, item)   # the small things and clutter (propmodels.gd)
	return true


static func _first(item: Dictionary) -> String:
	var parts: Array = item["parts"]
	for p in parts:
		if str(p[6]).begins_with("fabric"):
			return str(p[6])
	return str(parts[0][6]) if not parts.is_empty() else "fabric_ink"


## A small hash in 0..1 for steady variety (wrinkles, lean of a pillow).
static func _jit(a: float, b: float) -> float:
	return float(absi(hash(Vector2i(roundi(a * 1000.0), roundi(b * 1000.0)))) % 1000) / 1000.0


static func _rot(axis: Vector3, ang: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(axis, ang), at)


static func _leg(s, key: String, x: float, z: float, y0: float, y1: float, r0: float, r1: float, sides := 6) -> void:
	s.cyl(key, Vector3(x, y0, z), Vector3(x, y1, z), r0, r1, sides, 0)


# --- beds ----------------------------------------------------------------------------

## A bed w x d (head at -z) into `s`. Options: frame (key), linen, throw, head ("panel", "tall", "slab", "deco",
## "rails", "none"), legs ("legs", "plinth", "deco"), base (leg height), canopy (key), mattress (key), poor.
## Mattress with rounded edges, a duvet draped over both sides and the foot with its top turned down, two pillows
## leaning on the headboard.
static func bed(s, w: float, d: float, o: Dictionary) -> void:
	var frame := str(o.get("frame", "wood"))
	var linen := str(o.get("linen", "sheet"))
	var throw := str(o.get("throw", "fabric_wine"))
	var legs := str(o.get("legs", "legs"))
	var base := float(o.get("base", 0.12))
	var rail := 0.16
	# base
	if legs == "deco":
		s.cbox("lacquer", Vector3(0, base * 0.5, 0.02), Vector3(w - 0.12, base, d - 0.14), 0.0)
		s.cbox("brass", Vector3(0, base - 0.012, 0.02), Vector3(w - 0.1, 0.012, d - 0.12), 0.0)
		s.cbox("lacquer", Vector3(0, base + rail * 0.5, 0), Vector3(w, rail, d), 0.025)
		s.cbox("brass", Vector3(0, base + rail - 0.03, 0.0), Vector3(w + 0.006, 0.012, d + 0.006), 0.0)
	elif legs == "plinth":
		s.cbox("dark", Vector3(0, base * 0.5, 0), Vector3(w - 0.2, base, d - 0.2), 0.0)
		s.cbox(frame, Vector3(0, base + rail * 0.5, 0), Vector3(w, rail, d), 0.02)
	else:
		for ex: float in [-1.0, 1.0]:
			for ez: float in [-1.0, 1.0]:
				_leg(s, frame, ex * (w * 0.5 - 0.07), ez * (d * 0.5 - 0.07), 0.0, base + 0.02, 0.022, 0.032)
		s.cbox(frame, Vector3(0, base + rail * 0.5, 0), Vector3(w, rail, d), 0.018)
	var top := base + rail
	# mattress, sunk 6 cm into the frame
	var mat_key := str(o.get("mattress", linen))
	var mt := 0.24
	var my := top - 0.06
	s.cbox(mat_key, Vector3(0, my + mt * 0.5, 0.01), Vector3(w - 0.07, mt, d - 0.08), 0.06, true)
	var surf := my + mt
	# duvet: a grid draped over the top, down both sides and the foot
	var fold := -d * 0.5 + d * 0.33
	var hw := (w - 0.07) * 0.5 + 0.025
	var foot := (d - 0.08) * 0.5 + 0.01 + 0.025
	var drop := minf(float(o.get("drop", 0.3)), surf - 0.1)
	var xs := [-hw, -hw + 0.01, -hw * 0.62, -hw * 0.2, hw * 0.2, hw * 0.62, hw - 0.01, hw]
	var zs := [fold, fold + (foot - fold) * 0.3, fold + (foot - fold) * 0.62, foot - 0.07, foot - 0.005, foot]
	var rows: Array = []
	for i in zs.size():
		var z: float = zs[i]
		var row: Array = []
		var hang_z := i == zs.size() - 1
		var edge_z := i == zs.size() - 2
		for j in xs.size():
			var x: float = xs[j]
			var hang_x := j == 0 or j == xs.size() - 1
			var edge_x := j == 1 or j == xs.size() - 2
			var y := surf + 0.035 + (_jit(x, z) - 0.5) * 0.03
			if i == 0:
				y = surf + 0.04
			var px := x
			var pz := z
			if hang_x or hang_z:
				var dr := drop * (0.82 + 0.18 * _jit(z, x + 1.0))
				y = surf - dr
				if hang_x and hang_z:
					y = surf - dr * 0.7
					px = x * 1.01
					pz = z + 0.03
				elif hang_x:
					px = x + signf(x) * 0.03
				else:
					pz = z + 0.035
			elif edge_x or edge_z:
				y = surf + 0.01
			row.append(Vector3(px, y, pz))
		rows.append(row)
	s.sheet(throw, rows, Vector3(0, surf - 0.3, fold * 0.2 + foot * 0.5))
	# the turned-down top: a soft roll of duvet over a band of sheet
	s.rbox(str(o.get("fold", throw)), Vector3(0, surf + 0.045, fold + 0.04), Vector3(w + 0.02, 0.09, 0.16), 0.04, 1, Vector3(0, 0.01, 0.01))
	s.cbox(linen, Vector3(0, surf + 0.075, fold - 0.035), Vector3(w - 0.02, 0.03, 0.1), 0.012, true)
	# pillows leaning back on the headboard
	var head := -d * 0.5
	var pw := minf(0.62, w * 0.42) if w > 1.1 else w * 0.72
	var n := 2 if w > 1.1 else 1
	for k in n:
		var px := (float(k) - 0.5) * w * 0.47 if n == 2 else 0.0
		var lean := -0.28 - _jit(px, w) * 0.12
		var yaw := (_jit(w, px) - 0.5) * 0.12
		var at := Vector3(px, surf + 0.1, head + 0.24)
		var t := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean), at)
		s.within(t, func() -> void: s.rbox(linen, Vector3.ZERO, Vector3(pw, 0.14, 0.36), 0.06, 1, Vector3(0, 0.035, 0.0)))
	# headboard
	var hb := head + 0.03
	match str(o.get("head", "panel")):
		"panel":
			s.cbox(frame, Vector3(0, (surf + 0.55 + 0.04) * 0.5, hb), Vector3(w + 0.04, surf + 0.55 - 0.04, 0.05), 0.015)
			s.rbox("fabric_sand", Vector3(0, surf + 0.25, hb + 0.045), Vector3(w - 0.14, 0.44, 0.06), 0.03, 1, Vector3(0, 0, 0.02))
		"tall":
			s.cbox("wood_dark", Vector3(0, 0.52, hb - 0.01), Vector3(w + 0.06, 1.0, 0.05), 0.012)
			for e: float in [-1.0, 1.0]:
				s.cbox("wood_dark", Vector3(e * (w * 0.5 - 0.12), surf + 0.06, hb + 0.08), Vector3(0.26, 0.03, 0.14), 0.006)
			s.cbox("glow_warm", Vector3(0, surf + 0.47, hb + 0.03), Vector3(w - 0.3, 0.012, 0.012), 0.0)
		"slab":
			s.cbox(frame, Vector3(0, (surf + 0.5) * 0.5, hb), Vector3(w + 0.04, surf + 0.5, 0.06), 0.015)
		"deco":
			for k in 2:
				var hw2 := w + 0.1 - float(k) * 0.34
				var ty := 0.35 if k == 0 else 0.85
				var th := 0.7 if k == 0 else 0.3
				s.cbox("lacquer", Vector3(0, ty, hb - 0.012 + float(k) * 0.012), Vector3(hw2, th, 0.05), 0.012)
				s.cbox("brass", Vector3(0, (0.7 if k == 0 else 0.83) + 0.005, hb + 0.02 + float(k) * 0.012), Vector3(hw2 + 0.004, 0.012, 0.012), 0.0)
			s.rbox("fabric_ink", Vector3(0, surf + 0.24, hb + 0.04), Vector3(w - 0.3, 0.4, 0.06), 0.03, 1, Vector3(0, 0, 0.02))
		"rails":
			for k in 5:
				var x := -w * 0.5 + 0.04 + float(k) * (w - 0.08) / 4.0
				s.cyl("metal", Vector3(x, top - 0.02, hb), Vector3(x, top + 0.5, hb), 0.012, 0.012, 6, 0)
			s.cyl("metal", Vector3(-w * 0.5 + 0.03, top + 0.5, hb), Vector3(w * 0.5 - 0.03, top + 0.5, hb), 0.018, 0.018, 6, 2)
		_:
			pass
	# canopy: four posts, a frame and a cloth sagging between them
	if o.has("canopy"):
		var ck := str(o["canopy"])
		var ch := 1.95
		for ex: float in [-1.0, 1.0]:
			for ez: float in [-1.0, 1.0]:
				_leg(s, frame, ex * (w * 0.5 - 0.03), ez * (d * 0.5 - 0.03), base, ch, 0.03, 0.026)
		for ez: float in [-1.0, 1.0]:
			s.cbox(frame, Vector3(0, ch - 0.02, ez * (d * 0.5 - 0.03)), Vector3(w, 0.05, 0.05), 0.0)
		for ex: float in [-1.0, 1.0]:
			s.cbox(frame, Vector3(ex * (w * 0.5 - 0.03), ch - 0.02, 0), Vector3(0.05, 0.05, d), 0.0)
		var crow: Array = []
		for i in 4:
			var z := -d * 0.5 + 0.03 + (d - 0.06) * float(i) / 3.0
			var row: Array = []
			for j in 4:
				var x := -w * 0.5 + 0.03 + (w - 0.06) * float(j) / 3.0
				var inner := (i == 1 or i == 2) and (j == 1 or j == 2)
				row.append(Vector3(x, ch - (0.14 if inner else 0.0), z))
			crow.append(row)
		s.sheet(ck, crow, Vector3(0, ch + 1.0, 0), true)
		# a short valance round the frame
		for ez: float in [-1.0, 1.0]:
			s.cbox(ck, Vector3(0, ch - 0.1, ez * (d * 0.5 - 0.005)), Vector3(w + 0.02, 0.16, 0.01), 0.0)


static func _futon(s, w: float, d: float) -> void:
	# a low slatted pallet, a thick folded futon, a quilt, a rolled pillow, the back rail
	s.cbox("wood", Vector3(0, 0.03, 0.05), Vector3(w, 0.06, d - 0.1), 0.008)
	for k in 6:
		s.cbox("wood_dark", Vector3(0, 0.003, -d * 0.4 + float(k) * d * 0.17), Vector3(w - 0.1, 0.006, 0.05), 0.0)
	s.rbox("fabric_olive", Vector3(0, 0.12, 0.05), Vector3(w - 0.08, 0.12, d - 0.2), 0.05, 2)
	var rows: Array = []
	for i in 4:
		var z := -0.3 + float(i) * 0.38
		var row: Array = []
		for j in 6:
			var x := -(w - 0.04) * 0.5 + (w - 0.04) * float(j) / 5.0
			var hang := j == 0 or j == 5
			row.append(Vector3(x * (1.03 if hang else 1.0), 0.08 if hang else 0.215 + (_jit(x, z) - 0.5) * 0.025, z))
		rows.append(row)
	s.sheet("fabric_sand", rows, Vector3(0, -0.2, 0.2))
	s.rbox("fabric_sand", Vector3(0, 0.22, -0.32), Vector3(w - 0.06, 0.06, 0.1), 0.03, 1, Vector3(0, 0.01, 0))
	s.cyl("sheet", Vector3(-0.32, 0.24, -0.62), Vector3(0.32, 0.24, -0.62), 0.07, 0.07, 10, 2)
	s.cbox("wood", Vector3(0, 0.28, -0.9), Vector3(w, 0.4, 0.06), 0.01)
	for e: float in [-1.0, 1.0]:
		s.cbox("wood_dark", Vector3(e * (w * 0.5 - 0.03), 0.26, -0.86), Vector3(0.05, 0.5, 0.05), 0.006)


static func _cot(s) -> void:
	for e: float in [-1.0, 1.0]:
		s.cyl("metal", Vector3(e * 0.38, 0.34, -0.92), Vector3(e * 0.38, 0.34, 0.92), 0.016, 0.016, 6, 2)
	for ez: float in [-0.75, 0.0, 0.75]:
		s.tube("metal", [Vector3(-0.36, 0.0, ez - 0.12), Vector3(0.0, 0.17, ez), Vector3(0.36, 0.34, ez + 0.12)], 0.012, 5)
		s.tube("metal", [Vector3(0.36, 0.0, ez - 0.12), Vector3(0.0, 0.17, ez), Vector3(-0.36, 0.34, ez + 0.12)], 0.012, 5)
	var rows: Array = []
	for i in 4:
		var z := -0.9 + float(i) * 0.6
		rows.append([Vector3(-0.38, 0.35, z), Vector3(-0.2, 0.31, z), Vector3(0.2, 0.31, z), Vector3(0.38, 0.35, z)])
	s.sheet("fabric_olive", rows, Vector3(0, 0.0, 0), true)
	s.rbox("sheet", Vector3(0, 0.37, -0.68), Vector3(0.5, 0.09, 0.28), 0.04, 1, Vector3(0, 0.02, 0))
	s.rbox("fabric_ink", Vector3(0.05, 0.35, 0.45), Vector3(0.6, 0.05, 0.4), 0.02, 1, Vector3(0, 0.012, 0))


static func _bunk(s) -> void:
	var w := 1.0
	var d := 2.05
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cbox("metal", Vector3(ex * (w * 0.5 - 0.03), 0.775, ez * (d * 0.5 - 0.03)), Vector3(0.05, 1.55, 0.05), 0.0)
	for y: float in [0.22, 1.0]:
		for ex: float in [-1.0, 1.0]:
			s.cbox("metal", Vector3(ex * (w * 0.5 - 0.03), y, 0), Vector3(0.04, 0.08, d - 0.06), 0.0)
		for ez: float in [-1.0, 1.0]:
			s.cbox("metal", Vector3(0, y, ez * (d * 0.5 - 0.03)), Vector3(w - 0.06, 0.08, 0.04), 0.0)
		s.cbox("sheet", Vector3(0, y + 0.1, 0), Vector3(w - 0.1, 0.14, d - 0.1), 0.045, true)
		var rows: Array = []
		for i in 3:
			var z := -0.35 + float(i) * 0.65
			var row: Array = []
			for j in 5:
				var x := -0.46 + 0.92 * float(j) / 4.0
				var hang := j == 0 or j == 4
				row.append(Vector3(x * (1.02 if hang else 1.0), y + (0.0 if hang else 0.19 + (_jit(x, z + y) - 0.5) * 0.04), z))
			rows.append(row)
		s.sheet("fabric_ink" if y < 0.5 else "fabric_wine", rows, Vector3(0, y - 0.3, 0))
		s.rbox("sheet", Vector3(0, y + 0.22, -0.78), Vector3(0.55, 0.11, 0.3), 0.05, 1, Vector3(0, 0.025, 0))
	# guard rail on the top bunk, ladder at the foot
	s.cyl("metal", Vector3(0.47, 1.3, -0.9), Vector3(0.47, 1.3, 0.3), 0.015, 0.015, 6, 2)
	for z: float in [-0.9, 0.3]:
		s.cyl("metal", Vector3(0.47, 1.04, z), Vector3(0.47, 1.3, z), 0.013, 0.013, 6, 0)
	for e: float in [-1.0, 1.0]:
		s.cyl("metal", Vector3(e * 0.18, 0.0, 1.03), Vector3(e * 0.18, 1.32, 1.03), 0.014, 0.014, 6, 1)
	for k in 4:
		s.cyl("metal", Vector3(-0.18, 0.3 + float(k) * 0.27, 1.03), Vector3(0.18, 0.3 + float(k) * 0.27, 1.03), 0.011, 0.011, 5, 0)
	s.cbox("glow_pink", Vector3(0, 1.4, -1.0), Vector3(0.7, 0.02, 0.02), 0.0)


static func _round_bed(s) -> void:
	s.lathe("plastic", Vector3.ZERO, [Vector2(0.9, 0.0), Vector2(1.02, 0.06), Vector2(1.05, 0.2), Vector2(1.0, 0.28), Vector2(0.9, 0.28)], 16)
	s.lathe("glow_violet", Vector3.ZERO, [Vector2(0.88, 0.0), Vector2(0.92, 0.04)], 16)
	s.lathe("sheet", Vector3.ZERO, [Vector2(0, 0.24), Vector2(0.94, 0.24), Vector2(0.97, 0.32), Vector2(0.9, 0.42), Vector2(0, 0.43)], 16)
	s.lathe("fabric_wine", Vector3(0.1, 0, 0.15), [Vector2(0.76, 0.41), Vector2(0.7, 0.45), Vector2(0.55, 0.465), Vector2(0, 0.47)], 14)
	for k in 2:
		var px := (float(k) - 0.5) * 0.6
		s.within(Transform3D(Basis(Vector3.UP, px * 0.5) * Basis(Vector3.RIGHT, -0.3), Vector3(px, 0.52, -0.66)),
			func() -> void: s.rbox("sheet", Vector3.ZERO, Vector3(0.5, 0.13, 0.32), 0.06, 1, Vector3(0, 0.03, 0)))
	# a low curved headboard: one bent upholstered panel
	var rows: Array = []
	for y: float in [0.3, 0.72, 0.8]:
		var row: Array = []
		for k in 8:
			var ang := PI * 0.5 + (float(k) - 3.5) * 0.17
			var r := 1.0 if y < 0.79 else 0.97
			row.append(Vector3(cos(ang) * r, y, -sin(ang) * r))
		rows.append(row)
	s.sheet("fabric_ink", rows, Vector3(0, 0.4, 0), true)


static func _daybed(s, w: float, d: float, fab: String) -> void:
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			_leg(s, METAL, ex * (w * 0.5 - 0.08), ez * (d * 0.5 - 0.08), 0.0, 0.14, 0.012, 0.022)
	s.cbox(WOOD, Vector3(0, 0.19, 0), Vector3(w, 0.1, d), 0.015)
	s.rbox(fab, Vector3(0, 0.3, 0.02), Vector3(w - 0.06, 0.14, d - 0.1), 0.05, 2)
	s.rbox(fab, Vector3(-w * 0.5 + 0.1, 0.4, 0), Vector3(0.14, 0.3, d - 0.04), 0.06, 1, Vector3(0.02, 0.0, 0))
	s.cyl(fab, Vector3(-w * 0.5 + 0.2, 0.44, -d * 0.3), Vector3(-w * 0.5 + 0.2, 0.44, d * 0.3), 0.08, 0.08, 10, 2)
	for k in 6:
		s.cbox(TRIM, Vector3(-w * 0.3 + float(k) * w * 0.14, 0.375, 0.02), Vector3(0.012, 0.004, d - 0.2), 0.0)


# --- seating ---------------------------------------------------------------------

## A sofa w x d x h: feet, a base, seat cushions with gaps, back cushions leaning back, rounded arms.
static func sofa(s, w: float, d: float, h: float, fab: String, arms: bool, seats: int) -> void:
	var arm := 0.16 if arms else 0.0
	var seat_y := 0.27
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			_leg(s, METAL, ex * (w * 0.5 - 0.1), ez * (d * 0.5 - 0.1), 0.0, 0.1, 0.014, 0.022)
	s.cbox(fab, Vector3(0, 0.1 + (seat_y - 0.1) * 0.5, 0.0), Vector3(w - 0.02, seat_y - 0.1, d - 0.04), 0.03, true)
	s.cbox(TRIM, Vector3(0, 0.105, 0.0), Vector3(w - 0.04, 0.012, d - 0.06), 0.0)
	# back frame
	s.cbox(fab, Vector3(0, (seat_y + h) * 0.5 - 0.02, -d * 0.5 + 0.09), Vector3(w - 0.02, h - seat_y - 0.04, 0.18), 0.05, true)
	var inner := w - arm * 2.0 - 0.02
	var cw := inner / float(seats)
	var sz0 := -d * 0.5 + 0.2
	var sz1 := d * 0.5 - 0.02
	for k in seats:
		var x := -inner * 0.5 + cw * (float(k) + 0.5)
		s.rbox(fab, Vector3(x, seat_y + 0.07, (sz0 + sz1) * 0.5), Vector3(cw - 0.015, 0.15, sz1 - sz0), 0.055, 1, Vector3(0, 0.025, 0.01))
		var t := Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(x, seat_y + 0.3, -d * 0.5 + 0.27))
		s.within(t, func() -> void: s.rbox(fab, Vector3.ZERO, Vector3(cw - 0.02, h - seat_y - 0.1, 0.17), 0.07, 1, Vector3(0.0, 0.0, 0.035)))
	if arms:
		for e: float in [-1.0, 1.0]:
			s.rbox(fab, Vector3(e * (w * 0.5 - arm * 0.5), (0.1 + 0.62) * 0.5, 0.0), Vector3(arm, 0.52, d - 0.02), 0.07, 1, Vector3(0.015, 0.03, 0.0))


static func _chaise(s, fab: String) -> void:
	# main run along the back (x -1.07..1.07, z -0.85..0), the chaise forward at +x to z 0.85, an arm at -x
	var seat_y := 0.27
	for p: Vector3 in [Vector3(-0.97, 0, -0.75), Vector3(-0.97, 0, -0.08), Vector3(0.97, 0, -0.75), Vector3(0.97, 0, 0.75), Vector3(0.4, 0, 0.75)]:
		_leg(s, METAL, p.x, p.z, 0.0, 0.1, 0.014, 0.022)
	s.cbox(fab, Vector3(0, 0.185, -0.43), Vector3(2.12, 0.17, 0.84), 0.0)
	s.cbox(fab, Vector3(0.7, 0.185, 0.43), Vector3(0.72, 0.17, 0.86), 0.0)
	s.cbox(fab, Vector3(0, 0.5, -0.76), Vector3(2.12, 0.46, 0.18), 0.05, true)
	for k in 2:
		var x := -0.88 + 0.5 * float(k) + 0.25
		s.rbox(fab, Vector3(x - 0.02, seat_y + 0.07, -0.3), Vector3(0.5, 0.15, 0.6), 0.055, 1, Vector3(0, 0.025, 0))
		s.within(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(x - 0.02, seat_y + 0.28, -0.6)),
			func() -> void: s.rbox(fab, Vector3.ZERO, Vector3(0.5, 0.4, 0.16), 0.07, 1, Vector3(0, 0, 0.035)))
	s.rbox(fab, Vector3(0.7, seat_y + 0.07, 0.0), Vector3(0.7, 0.15, 1.66), 0.055, 1, Vector3(0, 0.03, 0))
	s.within(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0.7, seat_y + 0.28, -0.6)),
		func() -> void: s.rbox(fab, Vector3.ZERO, Vector3(0.7, 0.4, 0.16), 0.07, 1, Vector3(0, 0, 0.035)))
	s.rbox(fab, Vector3(-0.99, 0.36, -0.43), Vector3(0.16, 0.5, 0.84), 0.07, 1, Vector3(0.015, 0.03, 0))
	s.cyl("fabric_sand", Vector3(0.45, 0.43, 0.5), Vector3(0.95, 0.43, 0.5), 0.07, 0.07, 10, 2)


static func _sectional(s, fab: String) -> void:
	var seat_y := 0.27
	for p: Vector3 in [Vector3(-1.0, 0, -0.75), Vector3(-1.0, 0, -0.05), Vector3(1.0, 0, -0.75), Vector3(1.0, 0, 0.75), Vector3(0.35, 0, 0.75)]:
		_leg(s, METAL, p.x, p.z, 0.0, 0.1, 0.014, 0.022)
	s.cbox(fab, Vector3(0, 0.185, -0.43), Vector3(2.18, 0.17, 0.84), 0.0)
	s.cbox(fab, Vector3(0.68, 0.185, 0.43), Vector3(0.82, 0.17, 0.86), 0.0)
	s.cbox(fab, Vector3(-0.09, 0.5, -0.76), Vector3(2.0, 0.46, 0.18), 0.05, true)
	s.cbox(fab, Vector3(1.0, 0.5, 0.0), Vector3(0.18, 0.46, 1.68), 0.05, true)
	for k in 3:
		var x := -0.86 + float(k) * 0.6
		s.rbox(fab, Vector3(x, seat_y + 0.07, -0.33), Vector3(0.58, 0.15, 0.62), 0.055, 1, Vector3(0, 0.025, 0))
		s.within(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(x, seat_y + 0.28, -0.6)),
			func() -> void: s.rbox(fab, Vector3.ZERO, Vector3(0.58, 0.4, 0.16), 0.07, 1, Vector3(0, 0, 0.035)))
	s.rbox(fab, Vector3(0.6, seat_y + 0.07, 0.4), Vector3(0.62, 0.15, 0.78), 0.055, 1, Vector3(0, 0.025, 0))
	s.within(Transform3D(Basis(Vector3.FORWARD, 0.2), Vector3(0.82, seat_y + 0.28, 0.4)),
		func() -> void: s.rbox(fab, Vector3.ZERO, Vector3(0.16, 0.4, 0.74), 0.07, 1, Vector3(0.035, 0, 0)))
	s.rbox(fab, Vector3(-1.02, 0.36, -0.43), Vector3(0.16, 0.5, 0.84), 0.07, 1, Vector3(0.015, 0.03, 0))
	s.rbox(fab, Vector3(0.6, 0.36, 0.77), Vector3(0.62, 0.5, 0.16), 0.07, 1, Vector3(0, 0.03, 0.015))


static func _armchair(s, fab: String, back_h: float, wings: bool) -> void:
	var w := 0.9
	var d := 0.88
	var seat_y := 0.3
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			_leg(s, WOOD, ex * 0.36, ez * 0.34, 0.0, 0.12, 0.016, 0.024)
	s.cbox(fab, Vector3(0, 0.21, 0.0), Vector3(w - 0.04, 0.18, d - 0.04), 0.03, true)
	s.rbox(fab, Vector3(0, seat_y + 0.07, 0.07), Vector3(w - 0.32, 0.14, d - 0.26), 0.05, 1, Vector3(0, 0.025, 0.01))
	var top := 0.5 + back_h - 0.05
	s.within(Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, (seat_y + top) * 0.5 + 0.02, -d * 0.5 + 0.12)),
		func() -> void: s.rbox(fab, Vector3.ZERO, Vector3(w - 0.08 if wings else w - 0.2, top - seat_y, 0.2), 0.08, 1, Vector3(0.0, 0.02, 0.03)))
	for e: float in [-1.0, 1.0]:
		s.rbox(fab, Vector3(e * (w * 0.5 - 0.08), 0.42, 0.03), Vector3(0.16, 0.38, d - 0.12), 0.075, 1, Vector3(0.015, 0.03, 0))
		if wings:
			s.rbox(fab, Vector3(e * (w * 0.5 - 0.06), top - 0.24, -d * 0.5 + 0.22), Vector3(0.1, 0.42, 0.26), 0.05, 1, Vector3(0.012, 0, 0))
	if back_h > 1.0:
		# the recliner's head pillow and lever
		s.rbox(fab, Vector3(0, top - 0.14, -d * 0.5 + 0.2), Vector3(0.42, 0.18, 0.12), 0.05, 1, Vector3(0, 0.0, 0.03))
		s.cyl("dark", Vector3(w * 0.5, 0.3, 0.1), Vector3(w * 0.5 - 0.01, 0.42, 0.18), 0.01, 0.01, 5, 1)


static func _star_base(s, r: float, hub_y: float) -> void:
	for k in 5:
		var a := TAU * float(k) / 5.0
		var tip := Vector3(cos(a) * r, 0.06, sin(a) * r)
		s.cyl("dark", Vector3(0, hub_y, 0), tip, 0.022, 0.016, 4, 0)
		s.cyl("dark", tip + Vector3(0, -0.06, 0), tip + Vector3(0, 0.0, 0), 0.025, 0.025, 5, 1)


static func _gaming(s) -> void:
	_star_base(s, 0.32, 0.1)
	s.cyl("metal", Vector3(0, 0.1, 0), Vector3(0, 0.3, 0), 0.03, 0.03, 8, 0)
	s.cyl("dark", Vector3(0, 0.3, 0), Vector3(0, 0.42, 0), 0.022, 0.022, 8, 0)
	s.cbox("dark", Vector3(0, 0.43, 0.0), Vector3(0.3, 0.04, 0.3), 0.008)
	s.rbox("plastic", Vector3(0, 0.49, 0.03), Vector3(0.5, 0.1, 0.5), 0.04, 1, Vector3(0, 0.015, 0))
	var t := Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 0.9, -0.22))
	s.within(t, func() -> void:
		s.rbox("plastic", Vector3(0, 0, 0), Vector3(0.46, 0.76, 0.1), 0.045, 1, Vector3(0, 0, 0.02))
		for e: float in [-1.0, 1.0]:
			s.rbox("plastic", Vector3(e * 0.21, -0.05, 0.04), Vector3(0.08, 0.6, 0.1), 0.035, 1)
		s.rbox("dark", Vector3(0, 0.27, 0.06), Vector3(0.24, 0.12, 0.08), 0.035, 1, Vector3(0, 0, 0.015))
		s.cbox("glow_green", Vector3(0, 0.08, 0.052), Vector3(0.14, 0.08, 0.005), 0.0)
		for e: float in [-1.0, 1.0]:
			s.cbox("glow_cyan" if e < 0.0 else "glow_pink", Vector3(e * 0.252, -0.05, 0.04), Vector3(0.006, 0.5, 0.02), 0.0))
	for e: float in [-1.0, 1.0]:
		s.cyl("dark", Vector3(e * 0.29, 0.45, 0.05), Vector3(e * 0.29, 0.66, 0.05), 0.018, 0.018, 6, 0)
		s.rbox("dark", Vector3(e * 0.29, 0.67, 0.07), Vector3(0.08, 0.035, 0.26), 0.015, 1)
		s.cbox("glow_cyan" if e < 0.0 else "glow_pink", Vector3(e * 0.333, 0.67, 0.07), Vector3(0.004, 0.012, 0.2), 0.0)


static func _task(s) -> void:
	_star_base(s, 0.25, 0.09)
	s.cyl("metal", Vector3(0, 0.09, 0), Vector3(0, 0.36, 0), 0.022, 0.022, 8, 0)
	s.cbox("dark", Vector3(0, 0.38, 0.0), Vector3(0.24, 0.04, 0.24), 0.008)
	s.rbox("fabric_ink", Vector3(0, 0.44, 0.02), Vector3(0.46, 0.08, 0.44), 0.035, 1, Vector3(0, 0.012, 0))
	s.tube("dark", [Vector3(0, 0.39, -0.12), Vector3(0, 0.4, -0.22), Vector3(0, 0.56, -0.24)], 0.016, 5)
	s.within(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.72, -0.23)),
		func() -> void: s.rbox("fabric_ink", Vector3.ZERO, Vector3(0.42, 0.38, 0.07), 0.035, 1, Vector3(0, 0, 0.015)))
	for e: float in [-1.0, 1.0]:
		s.tube("dark", [Vector3(e * 0.16, 0.42, 0.0), Vector3(e * 0.23, 0.46, -0.02), Vector3(e * 0.23, 0.62, 0.0)], 0.012, 5)
		s.rbox("dark", Vector3(e * 0.23, 0.63, 0.02), Vector3(0.06, 0.03, 0.2), 0.012, 1)


static func _stool_low(s) -> void:
	s.lathe("wood", Vector3(0, 0.38, 0), [Vector2(0, 0), Vector2(0.15, 0.0), Vector2(0.18, 0.025), Vector2(0.175, 0.05), Vector2(0.12, 0.058), Vector2(0, 0.05)], 12)
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * float(k)
		var top := Vector3(cos(a) * 0.1, 0.39, sin(a) * 0.1)
		var bot := Vector3(cos(a) * 0.16, 0.0, sin(a) * 0.16)
		s.cyl("wood_dark", bot, top, 0.016, 0.02, 6, 0)
		var a1 := a + PI * 0.5
		var r0 := Vector3(cos(a) * 0.14, 0.13, sin(a) * 0.14)
		var r1 := Vector3(cos(a1) * 0.14, 0.13, sin(a1) * 0.14)
		s.cyl("wood_dark", r0, r1, 0.008, 0.008, 4, 0)


static func _stool_bar(s) -> void:
	s.lathe("metal", Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.015), Vector2(0.1, 0.03), Vector2(0, 0.035)], 12)
	s.cyl(METAL, Vector3(0, 0.03, 0), Vector3(0, 0.66, 0), 0.025, 0.02, 8, 0)
	s.lathe(METAL, Vector3(0, 0.25, 0), [Vector2(0.15, 0.0), Vector2(0.16, 0.01), Vector2(0.15, 0.02), Vector2(0.14, 0.01), Vector2(0.15, 0.0)], 14)
	for k in 3:
		var a := TAU * float(k) / 3.0
		s.cyl(METAL, Vector3(0, 0.27, 0), Vector3(cos(a) * 0.15, 0.26, sin(a) * 0.15), 0.007, 0.007, 4, 0)
	s.lathe("dark", Vector3(0, 0.64, 0), [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.15, 0.03), Vector2(0, 0.03)], 12)
	s.lathe("fabric_wine", Vector3(0, 0.66, 0), [Vector2(0, 0.0), Vector2(0.16, 0.0), Vector2(0.18, 0.03), Vector2(0.17, 0.065), Vector2(0.1, 0.08), Vector2(0, 0.082)], 14)


static func _bench(s) -> void:
	for k in 5:
		s.cbox("wood", Vector3(0, 0.42, -0.14 + float(k) * 0.07), Vector3(1.4, 0.04, 0.058), 0.008)
	for e: float in [-1.0, 1.0]:
		var x := e * 0.55
		s.tube(METAL, [Vector3(x, 0.0, -0.15), Vector3(x, 0.39, -0.15), Vector3(x, 0.39, 0.15), Vector3(x, 0.0, 0.15)], 0.016, 6)
		s.cyl(METAL, Vector3(x, 0.0, -0.17), Vector3(x, 0.0, 0.17), 0.018, 0.018, 6, 2)
	s.cyl(METAL, Vector3(-0.55, 0.12, 0.0), Vector3(0.55, 0.12, 0.0), 0.012, 0.012, 6, 0)


static func _booth(s) -> void:
	# a padded bench and tall back on a plinth, the table on a pedestal in front
	s.cbox("dark", Vector3(0, 0.06, -0.33), Vector3(1.5, 0.12, 0.42), 0.0)
	s.cbox("fabric_wine", Vector3(0, 0.25, -0.34), Vector3(1.56, 0.26, 0.44), 0.03, true)
	for k in 2:
		s.rbox("fabric_wine", Vector3(-0.38 + 0.76 * float(k), 0.44, -0.3), Vector3(0.74, 0.12, 0.46), 0.05, 1, Vector3(0, 0.02, 0))
	s.cbox("fabric_wine", Vector3(0, 0.58, -0.52), Vector3(1.56, 0.74, 0.1), 0.03, true)
	for k in 4:
		s.rbox("fabric_wine", Vector3(-0.57 + 0.38 * float(k), 0.68, -0.44), Vector3(0.36, 0.42, 0.08), 0.035, 1, Vector3(0, 0, 0.025))
	s.cbox("metal", Vector3(0, 0.96, -0.52), Vector3(1.58, 0.02, 0.12), 0.006)
	s.cbox("stone", Vector3(0, 0.45, 0.18), Vector3(1.2, 0.045, 0.6), 0.012)
	s.cbox(METAL, Vector3(0, 0.425, 0.18), Vector3(1.22, 0.012, 0.62), 0.0)
	s.cyl("metal", Vector3(0, 0.02, 0.18), Vector3(0, 0.42, 0.18), 0.04, 0.04, 8, 0)
	s.lathe("metal", Vector3(0, 0, 0.18), [Vector2(0, 0.0), Vector2(0.22, 0.0), Vector2(0.2, 0.02), Vector2(0, 0.025)], 10)


static func _pit(s) -> void:
	s.rbox("fabric_ink", Vector3(0, 0.08, 0), Vector3(2.2, 0.16, 2.2), 0.06, 2)
	for k in 4:
		var a := PI * 0.5 * float(k)
		var t := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		var key := "fabric_teal" if k % 2 == 0 else "fabric_wine"
		s.within(t, func() -> void:
			s.within(Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 0.27, -0.95)),
				func() -> void: s.rbox(key, Vector3.ZERO, Vector3(1.55, 0.26, 0.24), 0.1, 1, Vector3(0, 0.02, 0.03))))
	for p: Vector3 in [Vector3(-0.95, 0, -0.95), Vector3(0.95, 0, -0.95), Vector3(-0.95, 0, 0.95), Vector3(0.95, 0, 0.95)]:
		s.lathe("fabric_sand", p, [Vector2(0, 0.16), Vector2(0.18, 0.16), Vector2(0.18, 0.3), Vector2(0, 0.37)], 8)


static func _sling(s) -> void:
	for e: float in [-1.0, 1.0]:
		s.tube(METAL, [Vector3(e * 0.3, 0.0, 0.3), Vector3(e * 0.3, 0.4, 0.28), Vector3(e * 0.3, 0.42, -0.1), Vector3(e * 0.3, 0.83, -0.3), Vector3(e * 0.3, 0.0, -0.3)], 0.014, 6)
	var rows: Array = []
	var path := [Vector3(0, 0.44, 0.26), Vector3(0, 0.33, 0.08), Vector3(0, 0.33, -0.08), Vector3(0, 0.55, -0.2), Vector3(0, 0.82, -0.29)]
	for p: Vector3 in path:
		rows.append([p + Vector3(-0.29, 0.02, 0), p + Vector3(0, -0.01, 0), p + Vector3(0.29, 0.02, 0)])
	s.sheet("fabric_sand", rows, Vector3(0, 1.2, 0.6), true)


# --- tables ----------------------------------------------------------------------

## A top with a bevelled edge on tapered legs; `shelf` adds a low shelf, `apron` a rail under the top.
static func _leg_table(s, w: float, d: float, h: float, top: String, thick: float, shelf: bool, apron: bool) -> void:
	s.cbox(top, Vector3(0, h - thick * 0.5, 0), Vector3(w, thick, d), thick * 0.35)
	var ix := w * 0.5 - 0.07
	var iz := d * 0.5 - 0.07
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cyl(WOOD, Vector3(ex * ix, 0.0, ez * iz), Vector3(ex * ix, h - thick, ez * iz), 0.016, 0.026, 4, 0)
			s.cyl(METAL, Vector3(ex * ix, 0.0, ez * iz), Vector3(ex * ix, 0.025, ez * iz), 0.018, 0.017, 4, 0)
	if apron:
		for ez: float in [-1.0, 1.0]:
			s.cbox(WOOD, Vector3(0, h - thick - 0.05, ez * iz), Vector3(w - 0.2, 0.09, 0.025), 0.004)
		for ex: float in [-1.0, 1.0]:
			s.cbox(WOOD, Vector3(ex * ix, h - thick - 0.05, 0), Vector3(0.025, 0.09, d - 0.2), 0.004)
	if shelf:
		s.cbox(top, Vector3(0, h * 0.3, 0), Vector3(w - 0.1, 0.02, d - 0.1), 0.004)


static func _slab_table(s, w: float, d: float, h: float) -> void:
	s.cbox("stone", Vector3(0, h - 0.03, 0), Vector3(w, 0.06, d), 0.018)
	for e: float in [-1.0, 1.0]:
		s.cbox("stone", Vector3(e * (w * 0.5 - 0.14), (h - 0.06) * 0.5, 0), Vector3(0.08, h - 0.06, d - 0.12), 0.01)
	s.cbox(METAL, Vector3(0, h - 0.066, 0), Vector3(w - 0.2, 0.012, d - 0.16), 0.0)
	s.cbox("dark", Vector3(0, 0.08, 0), Vector3(w - 0.4, 0.03, d - 0.2), 0.006)


static func _glass_table(s, w: float, d: float, h: float) -> void:
	s.cbox("glow_cyan", Vector3(0, h - 0.015, 0), Vector3(w - 0.04, 0.02, d - 0.04), 0.006)
	s.frame_flat(METAL, Vector3(0, h - 0.015, 0), w, d, 0.025, 0.03)
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cyl(METAL, Vector3(ex * (w * 0.5 - 0.02), 0.0, ez * (d * 0.5 - 0.02)), Vector3(ex * (w * 0.5 - 0.02), h - 0.03, ez * (d * 0.5 - 0.02)), 0.011, 0.011, 4, 0)
	s.cbox("smoked", Vector3(0, 0.1, 0), Vector3(w - 0.06, 0.015, d - 0.06), 0.004)
	s.cbox("paper", Vector3(-0.2, 0.115, 0.05), Vector3(0.3, 0.02, 0.22), 0.003)


static func _pedestal_table(s) -> void:
	s.lathe("wood", Vector3(0, 0.69, 0), [Vector2(0, 0), Vector2(0.48, 0.0), Vector2(0.505, 0.012), Vector2(0.51, 0.04), Vector2(0.49, 0.06), Vector2(0, 0.06)], 20)
	s.lathe(WOOD, Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.26, 0.0), Vector2(0.25, 0.03), Vector2(0.12, 0.06), Vector2(0.06, 0.12), Vector2(0.05, 0.5), Vector2(0.07, 0.62), Vector2(0.14, 0.69), Vector2(0, 0.69)], 12)
	s.lathe(METAL, Vector3.ZERO, [Vector2(0.262, 0.0), Vector2(0.262, 0.012), Vector2(0.255, 0.012)], 12)


static func _nightstand(s) -> void:
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			_leg(s, METAL, ex * 0.18, ez * 0.16, 0.0, 0.1, 0.01, 0.014, 5)
	s.cbox("wood", Vector3(0, 0.3, 0), Vector3(0.44, 0.4, 0.4), 0.008)
	s.cbox("wood_dark", Vector3(0, 0.515, 0), Vector3(0.48, 0.03, 0.44), 0.01)
	for k in 2:
		var y := 0.2 + float(k) * 0.19
		s.cbox("wood_dark", Vector3(0, y, 0.205), Vector3(0.4, 0.17, 0.016), 0.004)
		s.cyl(METAL, Vector3(-0.06, y + 0.03, 0.218), Vector3(0.06, y + 0.03, 0.218), 0.006, 0.006, 5, 2)


static func _kotatsu(s) -> void:
	s.cbox("wood", Vector3(0, 0.335, 0), Vector3(1.0, 0.035, 1.0), 0.01)
	s.cbox("wood_dark", Vector3(0, 0.31, 0), Vector3(0.84, 0.02, 0.84), 0.004)
	# the quilt: a ring of cloth from under the top out and down to the floor, a little flared and rumpled
	var ring: Array = []
	var pts: Array = []
	for k in 16:
		var a := TAU * float(k) / 16.0
		var c := Vector2(cos(a), sin(a))
		var sq := c / maxf(absf(c.x), absf(c.y))
		pts.append(sq)
	pts.append(pts[0])
	for lev in 3:
		var row: Array = []
		for k in pts.size():
			var p: Vector2 = pts[k]
			var j := _jit(float(k % 16), float(lev))
			var r: float = [0.45, 0.5, 0.54 + j * 0.04][lev]
			var y: float = [0.3, 0.22, 0.0][lev]
			row.append(Vector3(p.x * r, y, p.y * r))
		ring.append(row)
	s.sheet("fabric_wine", ring, Vector3(0, 0.1, 0))
	s.cbox("fabric_wine", Vector3(0, 0.305, 0), Vector3(0.92, 0.012, 0.92), 0.0)


static func _console(s) -> void:
	s.cbox("wood_dark", Vector3(0, 0.575, 0), Vector3(1.3, 0.045, 0.32), 0.012)
	for e: float in [-1.0, 1.0]:
		s.cbox(METAL, Vector3(e * 0.6, 0.28, 0), Vector3(0.03, 0.56, 0.26), 0.006)
		s.cbox(METAL, Vector3(e * 0.6, 0.012, 0), Vector3(0.06, 0.024, 0.3), 0.004)
	s.cbox("cabinet", Vector3(0, 0.44, 0), Vector3(1.1, 0.2, 0.26), 0.006)
	for k in 2:
		var x := -0.275 + 0.55 * float(k)
		s.cbox("wood_dark", Vector3(x, 0.44, 0.132), Vector3(0.53, 0.17, 0.012), 0.003)
		s.cyl(METAL, Vector3(x - 0.05, 0.44, 0.142), Vector3(x + 0.05, 0.44, 0.142), 0.006, 0.006, 5, 2)
	s.cbox("wood_dark", Vector3(0, 0.12, 0), Vector3(1.14, 0.02, 0.24), 0.004)


static func _crate(s) -> void:
	# a slatted shipping crate on its side with a board top
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cbox("wood_dark", Vector3(ex * 0.32, 0.19, ez * 0.22), Vector3(0.05, 0.38, 0.05), 0.0)
	for ez: float in [-1.0, 1.0]:
		for k in 3:
			s.cbox("wood", Vector3(0, 0.06 + float(k) * 0.13, ez * 0.235), Vector3(0.6, 0.09, 0.02), 0.004)
	for ex: float in [-1.0, 1.0]:
		for k in 3:
			s.cbox("wood", Vector3(ex * 0.335, 0.06 + float(k) * 0.13, 0), Vector3(0.02, 0.09, 0.4), 0.004)
	s.cbox("wood", Vector3(0, 0.015, 0), Vector3(0.66, 0.03, 0.46), 0.0)
	for k in 4:
		s.cbox("wood_dark" if k % 2 == 0 else "wood", Vector3(-0.29 + float(k) * 0.193, 0.415, 0), Vector3(0.185, 0.04, 0.56), 0.0)
	s.cbox("paper", Vector3(0.2, 0.25, 0.247), Vector3(0.16, 0.1, 0.003), 0.0)


static func _bar(s) -> void:
	s.cbox("dark", Vector3(0, 0.05, -0.02), Vector3(1.7, 0.1, 0.42), 0.0)
	s.cbox("cabinet", Vector3(0, 0.55, -0.02), Vector3(1.8, 0.9, 0.46), 0.006)
	for k in 9:
		var x := -0.8 + float(k) * 0.2
		s.cyl(WOOD, Vector3(x, 0.12, 0.22), Vector3(x, 0.98, 0.22), 0.03, 0.03, 6, 0)
	s.cbox("stone", Vector3(0, 1.04, 0.0), Vector3(1.94, 0.06, 0.6), 0.018)
	s.cbox(METAL, Vector3(0, 1.0, 0.0), Vector3(1.9, 0.015, 0.56), 0.0)
	s.cbox("glow_pink", Vector3(0, 0.99, 0.26), Vector3(1.75, 0.012, 0.02), 0.0)
	s.cyl(METAL, Vector3(-0.85, 0.15, 0.31), Vector3(0.85, 0.15, 0.31), 0.018, 0.018, 8, 2)
	for x: float in [-0.7, 0.0, 0.7]:
		s.cyl(METAL, Vector3(x, 0.15, 0.31), Vector3(x, 0.15, 0.24), 0.01, 0.01, 5, 0)


# --- desks -----------------------------------------------------------------------

## A monitor on a stand: foot, neck, bezel and screen, at `at` (foot centre), facing +z.
static func _monitor(s, at: Vector3, sw: float, sh: float, screen: String, lift: float) -> void:
	s.cbox("dark", at + Vector3(0, 0.008, 0), Vector3(sw * 0.35, 0.016, 0.16), 0.0)
	s.cbox("dark", at + Vector3(0, lift * 0.5, -0.03), Vector3(0.04, lift, 0.025), 0.0)
	var c := at + Vector3(0, lift + sh * 0.5 - 0.04, -0.01)
	s.cbox("dark", c + Vector3(0, 0, -0.015), Vector3(sw, sh, 0.03), 0.008)
	s.cbox(screen, c + Vector3(0, 0.006, 0.001), Vector3(sw - 0.03, sh - 0.042, 0.005), 0.0)


static func _keyboard(s, at: Vector3) -> void:
	s.cbox("dark", at + Vector3(0, 0.01, 0), Vector3(0.38, 0.02, 0.13), 0.0)
	s.cbox("plastic", at + Vector3(0, 0.022, 0.005), Vector3(0.35, 0.006, 0.1), 0.0)
	s.rbox("dark", at + Vector3(0.27, 0.012, 0.02), Vector3(0.055, 0.024, 0.09), 0.012, 1)


static func _cyberdesk(s) -> void:
	s.cbox("wood_dark", Vector3(0, 0.72, 0), Vector3(1.5, 0.045, 0.7), 0.012)
	s.cbox("glow_cyan", Vector3(0, 0.697, 0.33), Vector3(1.4, 0.008, 0.01), 0.0)
	for e: float in [-1.0, 1.0]:
		# A-frame legs: two splayed posts and a foot bar
		s.cyl("metal", Vector3(e * 0.68, 0.0, -0.28), Vector3(e * 0.66, 0.7, -0.15), 0.018, 0.018, 4, 0)
		s.cyl("metal", Vector3(e * 0.68, 0.0, 0.28), Vector3(e * 0.66, 0.7, 0.15), 0.018, 0.018, 4, 0)
		s.cbox("metal", Vector3(e * 0.68, 0.015, 0), Vector3(0.04, 0.03, 0.62), 0.0)
		s.cbox("metal", Vector3(e * 0.66, 0.68, 0), Vector3(0.04, 0.04, 0.6), 0.0)
	s.cbox("cabinet", Vector3(-0.38, 0.33, -0.05), Vector3(0.4, 0.58, 0.5), 0.008)
	for k in 3:
		var y := 0.13 + float(k) * 0.19
		s.cbox("dark", Vector3(-0.38, y, 0.205), Vector3(0.37, 0.17, 0.012), 0.003)
		s.cbox(METAL, Vector3(-0.38, y + 0.05, 0.216), Vector3(0.14, 0.015, 0.01), 0.003)
	_monitor(s, Vector3(-0.05, 0.745, -0.2), 0.7, 0.4, "screen", 0.14)
	s.within(Transform3D(Basis(Vector3.UP, -0.45), Vector3(0.5, 0.745, -0.17)), func() -> void: _monitor(s, Vector3.ZERO, 0.34, 0.26, "screen_amber", 0.1))
	_keyboard(s, Vector3(-0.1, 0.745, 0.12))
	s.cyl("dark", Vector3(0.45, 0.745, 0.15), Vector3(0.45, 0.84, 0.15), 0.035, 0.04, 8, 1)


static func _corner_desk(s) -> void:
	s.cbox("wood", Vector3(-0.4, 0.72, 0.15), Vector3(1.3, 0.04, 0.55), 0.01)
	s.cbox("wood", Vector3(0.53, 0.72, -0.1), Vector3(0.56, 0.04, 1.06), 0.01)
	s.cbox(METAL, Vector3(-1.0, 0.36, 0.15), Vector3(0.04, 0.7, 0.5), 0.006)
	s.cbox(METAL, Vector3(0.53, 0.36, -0.6), Vector3(0.5, 0.7, 0.04), 0.006)
	s.cbox(METAL, Vector3(0.75, 0.36, 0.38), Vector3(0.04, 0.7, 0.04), 0.006)
	s.cbox("cabinet", Vector3(-0.3, 0.35, -0.1), Vector3(1.1, 0.6, 0.02), 0.004)
	s.within(Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.15, 0.74, -0.15)), func() -> void:
		_monitor(s, Vector3.ZERO, 0.5, 0.3, "screen", 0.12)
		_keyboard(s, Vector3(0, 0, 0.3)))


static func _standing_desk(s) -> void:
	s.cbox("metal", Vector3(0, 1.05, 0), Vector3(1.2, 0.04, 0.55), 0.012)
	s.cbox(WOOD, Vector3(0, 1.075, 0), Vector3(1.18, 0.012, 0.53), 0.004)
	for e: float in [-1.0, 1.0]:
		s.cbox("dark", Vector3(e * 0.45, 0.02, 0), Vector3(0.06, 0.04, 0.55), 0.0)
		s.cbox("metal", Vector3(e * 0.45, 0.32, 0), Vector3(0.08, 0.6, 0.06), 0.008)
		s.cbox("dark", Vector3(e * 0.45, 0.8, 0), Vector3(0.065, 0.48, 0.05), 0.0)
	s.cbox("metal", Vector3(0, 0.98, 0), Vector3(0.84, 0.05, 0.04), 0.0)
	s.cbox("dark", Vector3(0.4, 1.04, 0.27), Vector3(0.1, 0.03, 0.012), 0.003)
	s.cbox("glow_green", Vector3(0.38, 1.04, 0.277), Vector3(0.012, 0.01, 0.003), 0.0)
	_monitor(s, Vector3(0, 1.08, -0.15), 0.5, 0.32, "screen", 0.08)
	_keyboard(s, Vector3(-0.05, 1.08, 0.12))


static func _island(s) -> void:
	base_units(s, 1.4, 0.9, 0.7, "cabinet", "wood_dark", "stone", 0.0, 0.0, 0.8)
	s.cyl("metal", Vector3(0.0, 0.9, -0.2), Vector3(0.0, 1.15, -0.2), 0.014, 0.012, 8, 0)
	s.cyl("metal", Vector3(0.0, 1.15, -0.2), Vector3(0.0, 1.17, -0.05), 0.012, 0.011, 8, 1)
	s.cbox("metal", Vector3(0.0, 0.905, 0.0), Vector3(0.42, 0.01, 0.32), 0.004)
	s.cbox("dark", Vector3(0.0, 0.906, 0.0), Vector3(0.36, 0.01, 0.26), 0.0)


# --- storage ---------------------------------------------------------------------

static func _wardrobe(s) -> void:
	s.cbox("dark", Vector3(0, 0.04, 0), Vector3(1.14, 0.08, 0.5), 0.0)
	s.cbox("wood", Vector3(0, 1.03, 0), Vector3(1.2, 1.9, 0.55), 0.008)
	s.cbox("wood", Vector3(0, 1.99, 0.005), Vector3(1.26, 0.04, 0.58), 0.01)
	s.cbox("wood_dark", Vector3(0, 2.025, 0.0), Vector3(1.22, 0.03, 0.56), 0.008)
	for e: float in [-1.0, 1.0]:
		var x := e * 0.3
		s.cbox("wood_dark", Vector3(x, 1.03, 0.285), Vector3(0.58, 1.82, 0.02), 0.004)
		s.frame("wood", Vector3(x, 1.25, 0.298), 0.46, 1.1, 0.03, 0.01, 0.0)
		s.frame("wood", Vector3(x, 0.42, 0.298), 0.46, 0.44, 0.03, 0.01, 0.0)
		s.cyl(METAL, Vector3(x - e * 0.25, 0.92, 0.31), Vector3(x - e * 0.25, 1.18, 0.31), 0.008, 0.008, 6, 2)
	s.cbox("glow_amber", Vector3(0, 1.95, 0.29), Vector3(0.9, 0.012, 0.01), 0.0)


# --- kitchen ---------------------------------------------------------------------

## A fridge w x h (deep d), body on a kick plate, door(s) with a shadow gap and long pulls, hinge caps, a top grille.
static func fridge(s, w: float, h: float, d: float, mini: bool, shell := SHELL, pull := METAL) -> void:
	s.cbox("dark", Vector3(0, 0.03, -0.02), Vector3(w - 0.06, 0.06, d - 0.1), 0.0)
	s.rbox(shell, Vector3(0, 0.06 + (h - 0.06) * 0.5, -0.03), Vector3(w, h - 0.06, d - 0.06), 0.03, 2)
	var fz := d * 0.5 - 0.035
	if mini:
		s.rbox(shell, Vector3(0, 0.06 + (h - 0.08) * 0.5, fz), Vector3(w - 0.02, h - 0.1, 0.04), 0.015, 1)
		s.cyl(pull, Vector3(w * 0.5 - 0.06, h * 0.45, fz + 0.035), Vector3(w * 0.5 - 0.06, h - 0.1, fz + 0.035), 0.01, 0.01, 6, 2)
		s.cbox("glow_cyan", Vector3(-w * 0.2, h - 0.08, fz + 0.022), Vector3(0.05, 0.012, 0.004), 0.0)
	else:
		var split := h * 0.66
		s.rbox(shell, Vector3(0, (split + h - 0.02) * 0.5, fz), Vector3(w - 0.02, h - split - 0.03, 0.045), 0.015, 1)
		s.rbox(shell, Vector3(0, (0.08 + split - 0.01) * 0.5, fz), Vector3(w - 0.02, split - 0.09, 0.045), 0.015, 1)
		s.cbox("dark", Vector3(0, split - 0.008, fz - 0.01), Vector3(w - 0.03, 0.012, 0.03), 0.0)
		var px := w * 0.5 - 0.07
		for seg in [[split + 0.06, split + 0.3], [split - 0.45, split - 0.07]]:
			s.cyl(pull, Vector3(px, seg[0], fz + 0.06), Vector3(px, seg[1], fz + 0.06), 0.011, 0.011, 6, 2)
			for y: float in [seg[0], seg[1]]:
				s.cyl(pull, Vector3(px, y, fz + 0.02), Vector3(px, y, fz + 0.06), 0.007, 0.007, 4, 0)
		s.cbox("glow_cyan", Vector3(-w * 0.25, split + 0.12, fz + 0.025), Vector3(0.09, 0.03, 0.004), 0.0)
	for k in 5:
		s.cbox("dark", Vector3(-w * 0.3 + float(k) * w * 0.15, 0.035, d * 0.5 - 0.06), Vector3(w * 0.1, 0.03, 0.004), 0.0)


## A run of base units w wide (top at `top`, deep d): kick, carcass, doors with handles, a worktop with an overhang
## and a bevelled front. `hob` / `sink` (x along the run, or 0 / -1 for none / the middle) add a hob or a basin.
static func base_units(s, w: float, top: float, d: float, body: String, front: String, work: String, hob: float, sink: float, top_d := 0.0) -> void:
	var td := top_d if top_d > 0.0 else d + 0.05
	s.cbox("dark", Vector3(0, 0.05, -0.03), Vector3(w - 0.02, 0.1, d - 0.08), 0.0)
	s.cbox(body, Vector3(0, 0.1 + (top - 0.14) * 0.5, -0.01), Vector3(w, top - 0.14, d - 0.02), 0.004)
	var n := maxi(1, int(round(w / 0.5)))
	var dw := w / float(n)
	for i in n:
		var x0 := -w * 0.5 + dw * float(i) + 0.004
		var cx := x0 + (dw - 0.008) * 0.5
		var fz := d * 0.5 - 0.01
		if i == 0 and n > 2:
			for k in 3:
				var hh := (top - 0.16) / 3.0
				var y := 0.11 + hh * (float(k) + 0.5)
				s.cbox(front, Vector3(cx, y, fz), Vector3(dw - 0.008, hh - 0.008, 0.02), 0.004)
				s.cyl(METAL, Vector3(cx - 0.08, y + hh * 0.28, fz + 0.022), Vector3(cx + 0.08, y + hh * 0.28, fz + 0.022), 0.007, 0.007, 5, 2)
		else:
			s.cbox(front, Vector3(cx, 0.11 + (top - 0.16) * 0.5, fz), Vector3(dw - 0.008, top - 0.17, 0.02), 0.004)
			var hx := x0 + dw - 0.06 if i % 2 == 0 else x0 + 0.06
			s.cyl(METAL, Vector3(hx, top - 0.3, fz + 0.022), Vector3(hx, top - 0.13, fz + 0.022), 0.007, 0.007, 5, 2)
	# worktop: overhang at the front, a bevelled edge
	s.cbox(work, Vector3(0, top - 0.02, (td - d) * 0.5 if top_d <= 0.0 else 0.0), Vector3(w + 0.04, 0.04, td), 0.012)
	if sink != 0.0:
		var sx := 0.0
		s.cbox("steel", Vector3(sx, top + 0.002, 0.0), Vector3(0.5, 0.006, 0.38), 0.003)
		s.cbox("dark", Vector3(sx, top + 0.004, 0.02), Vector3(0.42, 0.006, 0.3), 0.0)
		s.cyl("steel", Vector3(sx, top, -0.19), Vector3(sx, top + 0.28, -0.19), 0.014, 0.012, 8, 0)
		s.cyl("steel", Vector3(sx, top + 0.28, -0.19), Vector3(sx, top + 0.3, -0.04), 0.012, 0.011, 8, 0)
		s.cyl("steel", Vector3(sx, top + 0.3, -0.04), Vector3(sx, top + 0.24, -0.0), 0.011, 0.01, 8, 1)
		s.cyl("steel", Vector3(sx + 0.03, top + 0.1, -0.19), Vector3(sx + 0.1, top + 0.13, -0.19), 0.007, 0.006, 5, 1)
	elif top_d <= 0.0 and w > 1.2:
		# a cutting board and a jar on the worktop
		s.cbox("wood", Vector3(-w * 0.25, top + 0.012, 0.02), Vector3(0.36, 0.02, 0.24), 0.005)
		s.cyl("glass", Vector3(w * 0.32, top, -0.12), Vector3(w * 0.32, top + 0.16, -0.12), 0.05, 0.05, 8, 1)
		s.cyl("wood_dark", Vector3(w * 0.32, top + 0.16, -0.12), Vector3(w * 0.32, top + 0.19, -0.12), 0.052, 0.052, 8, 1)


static func _stove(s) -> void:
	s.cbox("dark", Vector3(0, 0.04, -0.03), Vector3(0.64, 0.08, 0.52), 0.0)
	s.rbox("metal", Vector3(0, 0.44, -0.01), Vector3(0.7, 0.72, 0.58), 0.02, 2)
	s.cbox("dark", Vector3(0, 0.8, 0.0), Vector3(0.68, 0.025, 0.58), 0.006)
	s.cbox("smoked", Vector3(0, 0.38, 0.285), Vector3(0.56, 0.36, 0.012), 0.004)
	s.cyl("metal", Vector3(-0.24, 0.6, 0.33), Vector3(0.24, 0.6, 0.33), 0.01, 0.01, 6, 2)
	for e: float in [-1.0, 1.0]:
		s.cyl("metal", Vector3(e * 0.24, 0.6, 0.29), Vector3(e * 0.24, 0.6, 0.33), 0.007, 0.007, 4, 0)
	for k in 4:
		s.cyl("dark", Vector3(-0.22 + float(k) * 0.146, 0.72, 0.29), Vector3(-0.22 + float(k) * 0.146, 0.72, 0.32), 0.022, 0.02, 8, 1)
	for p: Vector3 in [Vector3(-0.15, 0.81, -0.1), Vector3(0.15, 0.81, 0.1)]:
		s.cyl("glow_amber", p, p + Vector3(0, 0.006, 0), 0.08, 0.08, 14, 1)
		s.cyl("dark", p + Vector3(0, 0.006, 0), p + Vector3(0, 0.009, 0), 0.05, 0.05, 12, 1)
	s.cyl("metal", Vector3(0.15, 0.82, 0.1), Vector3(0.15, 0.88, 0.1), 0.1, 0.11, 12, 1)
	s.cyl("dark", Vector3(0.26, 0.86, 0.1), Vector3(0.36, 0.865, 0.1), 0.01, 0.01, 5, 2)


static func _microwave(s) -> void:
	s.rbox("plastic", Vector3(0, 0.155, 0), Vector3(0.48, 0.29, 0.35), 0.02, 2)
	s.cbox("smoked", Vector3(-0.05, 0.155, 0.176), Vector3(0.3, 0.2, 0.006), 0.003)
	s.cbox("dark", Vector3(0.17, 0.155, 0.176), Vector3(0.09, 0.24, 0.006), 0.003)
	s.cbox("glow_green", Vector3(0.17, 0.23, 0.18), Vector3(0.06, 0.02, 0.003), 0.0)
	s.cyl("metal", Vector3(0.105, 0.06, 0.19), Vector3(0.105, 0.25, 0.19), 0.006, 0.006, 5, 2)
	for k in 4:
		s.cbox("dark", Vector3(-0.21 if k < 2 else 0.21, 0.003, -0.15 + float(k % 2) * 0.3), Vector3(0.03, 0.006, 0.03), 0.0)


# --- screens and lamps -------------------------------------------------------------

static func _wall_screen(s) -> void:
	# a slim panel on a wall bracket: back box, bezel, glass, a lit strip underneath
	s.cbox("dark", Vector3(0, 0.4, 0.015), Vector3(0.5, 0.3, 0.03), 0.004)
	s.rbox("dark", Vector3(0, 0.4, 0.05), Vector3(1.3, 0.75, 0.04), 0.012, 2)
	s.cbox("screen", Vector3(0, 0.41, 0.071), Vector3(1.24, 0.66, 0.004), 0.0)
	s.cbox("glow_cyan", Vector3(0, 0.03, 0.05), Vector3(0.9, 0.008, 0.02), 0.0)
	s.cbox("glow_green", Vector3(0.6, 0.055, 0.0705), Vector3(0.012, 0.008, 0.003), 0.0)


static func _crt(s, c: Vector3, sz: Vector3, screen: String) -> void:
	s.rbox("plastic", c + Vector3(0, 0, sz.z * 0.1), Vector3(sz.x, sz.y, sz.z * 0.8), 0.03, 2 if sz.x > 0.5 else 1)
	s.rbox("plastic", c + Vector3(0, 0, -sz.z * 0.35), Vector3(sz.x * 0.65, sz.y * 0.7, sz.z * 0.3), 0.04, 1)
	var fz := c.z + sz.z * 0.5
	s.rbox(screen, Vector3(c.x - sz.x * 0.08, c.y + sz.y * 0.03, fz - 0.01), Vector3(sz.x * 0.7, sz.y * 0.72, 0.03), 0.02, 1, Vector3(0, 0, 0.012))
	s.cyl("dark", Vector3(c.x + sz.x * 0.4, c.y - sz.y * 0.2, fz - 0.005), Vector3(c.x + sz.x * 0.4, c.y - sz.y * 0.2, fz + 0.01), 0.018, 0.016, 6, 1)


static func _crts(s) -> void:
	s.cbox("metal", Vector3(0, 0.04, 0.05), Vector3(0.8, 0.08, 0.55), 0.008)
	_crt(s, Vector3(0, 0.35, 0.08), Vector3(0.7, 0.55, 0.5), "screen")
	_crt(s, Vector3(0.15, 0.82, 0.02), Vector3(0.42, 0.36, 0.36), "screen_amber")
	s.cbox("dark", Vector3(-0.2, 1.13, 0), Vector3(0.28, 0.26, 0.28), 0.01)
	s.cbox("glow_green", Vector3(-0.2, 1.16, 0.142), Vector3(0.18, 0.12, 0.004), 0.0)
	s.tube("dark", [Vector3(-0.3, 0.1, -0.18), Vector3(-0.38, 0.4, -0.22), Vector3(-0.3, 1.0, -0.12)], 0.01, 4)


static func _floor_lamp(s) -> void:
	s.lathe("dark", Vector3.ZERO, [Vector2(0, 0), Vector2(0.14, 0.0), Vector2(0.14, 0.015), Vector2(0.06, 0.045), Vector2(0, 0.05)], 14)
	s.cyl(METAL, Vector3(0, 0.04, 0), Vector3(0, 1.4, 0), 0.012, 0.012, 6, 0)
	s.cyl(METAL, Vector3(0, 0.75, 0), Vector3(0, 0.78, 0), 0.02, 0.02, 6, 2)
	s.lathe("paper", Vector3(0, 1.32, 0), [Vector2(0.16, 0.0), Vector2(0.155, 0.14), Vector2(0.11, 0.3), Vector2(0.105, 0.31)], 14)
	s.lathe("paper", Vector3(0, 1.32, 0), [Vector2(0.105, 0.305), Vector2(0.11, 0.295), Vector2(0.155, 0.135), Vector2(0.16, -0.005)], 14)
	s.cyl("glow_warm", Vector3(0, 1.35, 0), Vector3(0, 1.48, 0), 0.04, 0.03, 8, 2)
	s.lathe(METAL, Vector3(0, 1.32, 0), [Vector2(0.163, -0.006), Vector2(0.163, 0.012), Vector2(0.155, 0.012)], 14)


static func _desk_lamp(s) -> void:
	s.lathe("dark", Vector3.ZERO, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.065, 0.02), Vector2(0.02, 0.03), Vector2(0, 0.03)], 10)
	s.tube(METAL, [Vector3(0, 0.03, 0), Vector3(-0.02, 0.22, -0.02), Vector3(0.08, 0.36, 0.0)], 0.007, 5)
	s.cyl(METAL, Vector3(-0.02, 0.22, -0.035), Vector3(-0.02, 0.22, -0.005), 0.013, 0.013, 6, 2)
	var t := Transform3D(Basis(Vector3.FORWARD, -0.7), Vector3(0.09, 0.36, 0.0))
	s.within(t, func() -> void:
		s.lathe("dark", Vector3.ZERO, [Vector2(0.065, -0.075), Vector2(0.07, -0.07), Vector2(0.04, 0.0), Vector2(0.025, 0.03)], 10)
		s.cyl("glow_warm", Vector3(0, -0.02, 0), Vector3(0, -0.07, 0), 0.035, 0.05, 8, 1))


static func _lantern(s) -> void:
	# a ribbed paper lantern on a little stand
	s.lathe("wood", Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.11, 0.0), Vector2(0.1, 0.03), Vector2(0, 0.03)], 8)
	s.lathe("paper", Vector3(0, 0.04, 0), [Vector2(0.06, 0.0), Vector2(0.11, 0.05), Vector2(0.135, 0.17), Vector2(0.11, 0.3), Vector2(0.06, 0.35)], 12)
	for k in 4:
		var y := 0.06 + float(k) * 0.085
		var r: float = [0.1, 0.13, 0.13, 0.1][k]
		s.lathe("wood_dark", Vector3(0, y, 0), [Vector2(r + 0.004, 0.0), Vector2(r + 0.004, 0.006)], 12)
	s.cyl("glow_amber", Vector3(0, 0.1, 0), Vector3(0, 0.3, 0), 0.05, 0.05, 6, 2)
	s.cyl("dark", Vector3(0, 0.39, 0), Vector3(0, 0.48, 0), 0.015, 0.015, 6, 2)


static func _tube_lamp(s) -> void:
	s.lathe("metal", Vector3.ZERO, [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.08, 0.02), Vector2(0.03, 0.04), Vector2(0, 0.04)], 10)
	s.cyl("glow_warm", Vector3(0, 0.06, 0), Vector3(0, 1.24, 0), 0.03, 0.03, 8, 0)
	for k in 3:
		var a := TAU * float(k) / 3.0
		s.cyl("metal", Vector3(cos(a) * 0.042, 0.05, sin(a) * 0.042), Vector3(cos(a) * 0.042, 1.25, sin(a) * 0.042), 0.006, 0.006, 4, 0)
	s.cyl("metal", Vector3(0, 1.24, 0), Vector3(0, 1.29, 0), 0.045, 0.04, 8, 1)
	s.cyl("metal", Vector3(0, 0.04, 0), Vector3(0, 0.07, 0), 0.045, 0.045, 8, 0)
