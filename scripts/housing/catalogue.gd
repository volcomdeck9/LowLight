extends RefCounted
## Furniture catalogue for owned homes. Each entry is a dictionary:
## id, name, cat, price, w, d, h (metres), place ("floor", "wall" or "surface"),
## parts (boxes: x, y, z, sx, sy, sz, material key, relative to the base centre),
## and optionally surface (height of a top you can put things on), flat (a rug),
## word or poster (drawn art). Add an item by appending to _build().
## Colour changes alone are not a new item; each id is a different object.

static var _cache: Array = []
static var _by_id := {}


static func all() -> Array:
	if _cache.is_empty():
		_cache = _build()
		for it in _cache:
			_by_id[it["id"]] = it
	return _cache


static func get_item(id: String) -> Dictionary:
	all()
	return _by_id.get(id, {})


static func counts() -> Dictionary:
	var out := {}
	for it in all():
		var c: String = it["cat"]
		out[c] = int(out.get(c, 0)) + 1
	return out


static func in_cat(cat: String) -> Array:
	var out: Array = []
	for it in all():
		if it["cat"] == cat:
			out.append(it)
	return out


static func P(x: float, y: float, z: float, sx: float, sy: float, sz: float, mat: String) -> Array:
	return [x, y, z, sx, sy, sz, mat]


static func _item(id: String, name: String, cat: String, price: int, w: float, d: float, h: float,
		place: String, parts: Array, surface := 0.0, flat := false, word := "", poster := "") -> Dictionary:
	return {
		"id": id, "name": name, "cat": cat, "price": price,
		"w": w, "d": d, "h": h, "place": place, "parts": parts,
		"surface": surface, "flat": flat, "word": word, "poster": poster,
		"surfaces": [], "anim": "", "use": "", "glow": "",
	}


static func _build() -> Array:
	var out: Array = []
	out.append_array(_seating())
	out.append_array(_beds())
	out.append_array(_tables())
	out.append_array(_desks())
	out.append_array(_storage())
	out.append_array(_kitchen())
	out.append_array(_tech())
	out.append_array(_lights())
	out.append_array(_signs())
	out.append_array(_plants())
	out.append_array(_decor())
	out.append_array(_bath())
	out.append_array(preload("res://scripts/housing/smallprops.gd").all())
	out.append_array(preload("res://scripts/housing/moreprops.gd").all())
	out.append_array(preload("res://scripts/housing/extras.gd").all())
	out.append_array(preload("res://scripts/housing/trophies.gd").all())
	_finish(out)
	return out


## Tags that are easier to keep in one table than on every builder.
static func _finish(items: Array) -> void:
	var sit := {
		"sofa_deep": 1, "sofa_armless": 1, "loveseat": 1, "chaise_long": 1, "sectional_corner": 1,
		"armchair_club": 1, "lounge_recline": 1, "gaming_throne": 1, "task_chair": 1,
		"stool_short": 1, "stool_bar": 1, "cushion_round": 1, "cushion_square": 1,
		"cube_seat": 1, "diner_booth": 1, "slat_bench": 1, "pouffe": 1, "conversation_pit": 1,
	}
	var sleep := {
		"pod_bed": 1, "bunk_bed": 1, "platform_bed": 1, "futon": 1, "waterbed": 1,
		"double_bed": 1, "canopy_bed": 1, "cot": 1, "capsule_bunk": 1, "round_bed": 1,
	}
	var meal := {"fridge_tall": 1, "fridge_mini": 1, "synth_printer": 1, "noodle_cooker": 1}
	var watch := {
		"arcade": 1, "wall_screen": 1, "crt_stack": 1, "floor_terminal": 1,
		"holotable": 1, "holo_projector": 1,
	}
	var glow := {
		"neon_bar": "pink", "neon_bar_short": "cyan", "neon_l": "amber", "neon_u": "violet",
		"neon_pole": "pink", "neon_ring": "cyan", "neon_zig": "green", "floor_lamp": "warm",
		"lava_lamp": "pink", "holo_lamp": "violet", "strip_light": "warm", "desk_lamp": "warm",
		"paper_lantern": "amber", "sconce": "warm", "aquarium": "cyan", "arcade": "pink",
		"wall_screen": "cyan", "crt_stack": "green", "holotable": "cyan", "holo_projector": "violet",
		"server_rack": "green",
	}
	var anim := {
		"neon_bar": "flicker", "neon_bar_short": "flicker", "neon_l": "flicker", "neon_u": "flicker",
		"neon_pole": "flicker", "neon_ring": "flicker", "neon_zig": "flicker", "sconce": "flicker",
		"lava_lamp": "lava", "fan_light": "spin", "wall_fan": "spin", "aquarium": "fish",
		"pirate_radio": "flicker",
		"kettle": "steam", "noodle_cooker": "steam", "coffee_rig": "steam", "robot_pet": "pet",
		"arcade": "screen", "wall_screen": "screen", "crt_stack": "screen", "holotable": "screen",
	}
	for it in items:
		var id := str(it["id"])
		if sit.has(id):
			it["use"] = "sit"
		elif sleep.has(id):
			it["use"] = "sleep"
		elif meal.has(id):
			it["use"] = "meal"
		elif watch.has(id):
			it["use"] = "screen"
		if glow.has(id):
			it["glow"] = glow[id]
		if anim.has(id):
			it["anim"] = anim[id]
		if id == "aquarium":
			it["use"] = "fish"
		if id == "shelf_open":
			it["surfaces"] = [0.35, 0.8, 1.25]
		elif id == "bookcase":
			it["surfaces"] = [0.4, 0.85, 1.3, 1.7]
		elif id == "pallet_rack":
			it["surfaces"] = [0.45, 0.9, 1.3]


# --- seating -----------------------------------------------------------------

static func _seating() -> Array:
	return [
		_sofa("sofa_deep", "Deep sofa", 150, 2.4, 0.95, "fabric_teal", true, true, 3),
		_sofa("sofa_armless", "Armless sofa", 120, 2.1, 0.82, "fabric_ink", false, true, 2),
		_sofa("loveseat", "Loveseat", 100, 1.45, 0.84, "fabric_wine", true, true, 2),
		_chaise("chaise_long", "Chaise longue", 170, "fabric_sand"),
		_corner("sectional_corner", "Corner sectional", 210, "fabric_olive"),
		_armchair("armchair_club", "Club armchair", 80, "fabric_wine", 0.85, true),
		_armchair("lounge_recline", "Recliner", 130, "fabric_ink", 1.05, true),
		_gaming_chair(),
		_task_chair(),
		_stool("stool_short", "Low stool", 30, 0.42, "wood", false),
		_stool("stool_bar", "Bar stool", 45, 0.72, "metal", true),
		_cushion("cushion_round", "Round floor cushion", 15, 0.7, "fabric_wine"),
		_cushion("cushion_square", "Square floor cushion", 15, 0.65, "fabric_teal"),
		_cube_seat(),
		_booth(),
		_bench(),
		_pouffe(),
		_pit(),
	]


static func _sofa(id: String, name: String, price: int, w: float, d: float, fab: String,
		arms: bool, back: bool, seats: int) -> Dictionary:
	var parts: Array = []
	parts.append(P(0, 0.22, 0.04, w - 0.08, 0.28, d - 0.16, fab))
	if back:
		parts.append(P(0, 0.48, -d * 0.36, w - 0.06, 0.46, 0.14, fab))
	if arms:
		parts.append(P(-w * 0.46, 0.36, 0.02, 0.12, 0.32, d - 0.12, fab))
		parts.append(P(w * 0.46, 0.36, 0.02, 0.12, 0.32, d - 0.12, fab))
	var span := w * 0.7
	for i in seats:
		var x := -span * 0.5 + span * (float(i) + 0.5) / float(seats)
		parts.append(P(x, 0.40, 0.08, span / float(seats) - 0.06, 0.1, d * 0.55, "fabric_sand" if i % 2 == 0 else fab))
	parts.append(P(-w * 0.32, 0.06, d * 0.28, 0.08, 0.12, 0.08, "dark"))
	parts.append(P(w * 0.32, 0.06, d * 0.28, 0.08, 0.12, 0.08, "dark"))
	return _item(id, name, "seating", price, w, d, 0.78, "floor", parts)


static func _chaise(id: String, name: String, price: int, fab: String) -> Dictionary:
	var parts: Array = [
		P(-0.15, 0.22, 0.0, 1.7, 0.26, 0.8, fab),
		P(-0.15, 0.5, -0.32, 1.7, 0.42, 0.14, fab),
		P(0.85, 0.2, 0.55, 0.7, 0.22, 1.15, fab),
		P(0.85, 0.36, 1.05, 0.7, 0.16, 0.12, fab),
		P(-0.95, 0.34, 0.0, 0.12, 0.28, 0.72, fab),
	]
	return _item(id, name, "seating", price, 2.15, 1.7, 0.76, "floor", parts)


static func _corner(id: String, name: String, price: int, fab: String) -> Dictionary:
	var parts: Array = [
		P(-0.55, 0.22, 0.15, 1.5, 0.26, 0.85, fab),
		P(-0.55, 0.5, -0.22, 1.5, 0.44, 0.14, fab),
		P(0.45, 0.22, 0.7, 0.85, 0.26, 1.5, fab),
		P(0.82, 0.5, 0.7, 0.14, 0.44, 1.5, fab),
		P(-0.15, 0.4, 0.35, 0.4, 0.1, 0.4, "fabric_sand"),
	]
	return _item(id, name, "seating", price, 2.2, 1.7, 0.78, "floor", parts)


static func _armchair(id: String, name: String, price: int, fab: String, back_h: float, wings: bool) -> Dictionary:
	var parts: Array = [
		P(0, 0.24, 0.05, 0.72, 0.22, 0.7, fab),
		P(0, 0.24 + back_h * 0.45, -0.28, 0.72, back_h, 0.12, fab),
		P(-0.4, 0.36, 0.02, 0.12, 0.28, 0.66, fab),
		P(0.4, 0.36, 0.02, 0.12, 0.28, 0.66, fab),
		P(0, 0.08, 0, 0.5, 0.08, 0.5, "wood_dark"),
	]
	if wings:
		parts.append(P(-0.38, 0.7, -0.2, 0.1, 0.36, 0.28, fab))
		parts.append(P(0.38, 0.7, -0.2, 0.1, 0.36, 0.28, fab))
	return _item(id, name, "seating", price, 0.92, 0.9, 0.5 + back_h, "floor", parts)


static func _gaming_chair() -> Dictionary:
	var parts: Array = [
		P(0, 0.48, 0.02, 0.5, 0.1, 0.5, "plastic"),
		P(0, 0.85, -0.2, 0.48, 0.7, 0.1, "plastic"),
		P(0, 1.28, -0.18, 0.32, 0.22, 0.12, "dark"),
		P(0, 0.28, 0, 0.08, 0.4, 0.08, "metal"),
		P(0, 0.08, 0, 0.5, 0.06, 0.5, "metal"),
		P(-0.28, 0.55, 0.05, 0.08, 0.08, 0.32, "glow_cyan"),
		P(0.28, 0.55, 0.05, 0.08, 0.08, 0.32, "glow_pink"),
		P(0, 0.95, -0.12, 0.16, 0.1, 0.02, "glow_green"),
	]
	return _item("gaming_throne", "Gaming throne", "seating", 160, 0.7, 0.7, 1.4, "floor", parts)


static func _task_chair() -> Dictionary:
	var parts: Array = [
		P(0, 0.46, 0, 0.46, 0.08, 0.46, "fabric_ink"),
		P(0, 0.72, -0.2, 0.44, 0.42, 0.08, "fabric_ink"),
		P(0, 0.24, 0, 0.06, 0.4, 0.06, "metal"),
		P(-0.18, 0.06, -0.18, 0.06, 0.06, 0.2, "dark"),
		P(0.18, 0.06, -0.18, 0.06, 0.06, 0.2, "dark"),
		P(-0.18, 0.06, 0.18, 0.06, 0.06, 0.2, "dark"),
		P(0.18, 0.06, 0.18, 0.06, 0.06, 0.2, "dark"),
	]
	return _item("task_chair", "Task chair", "seating", 70, 0.55, 0.55, 0.95, "floor", parts)


static func _stool(id: String, name: String, price: int, seat_y: float, mat: String, foot: bool) -> Dictionary:
	var parts: Array = [
		P(0, seat_y, 0, 0.36, 0.06, 0.36, mat),
		P(0, seat_y * 0.5, 0, 0.06, seat_y, 0.06, "metal"),
	]
	if foot:
		parts.append(P(0, 0.22, 0, 0.32, 0.04, 0.32, "metal"))
	else:
		parts.append(P(-0.12, 0.1, -0.12, 0.04, 0.2, 0.04, "wood_dark"))
		parts.append(P(0.12, 0.1, -0.12, 0.04, 0.2, 0.04, "wood_dark"))
		parts.append(P(-0.12, 0.1, 0.12, 0.04, 0.2, 0.04, "wood_dark"))
		parts.append(P(0.12, 0.1, 0.12, 0.04, 0.2, 0.04, "wood_dark"))
	return _item(id, name, "seating", price, 0.4, 0.4, seat_y + 0.1, "floor", parts)


static func _cushion(id: String, name: String, price: int, s: float, fab: String) -> Dictionary:
	return _item(id, name, "seating", price, s, s, 0.16, "floor", [P(0, 0.08, 0, s, 0.14, s, fab)])


static func _cube_seat() -> Dictionary:
	var parts: Array = [
		P(0, 0.22, 0, 0.55, 0.4, 0.55, "fabric_olive"),
		P(0, 0.44, 0, 0.4, 0.06, 0.4, "glow_amber"),
	]
	return _item("cube_seat", "Glow cube seat", "seating", 55, 0.6, 0.6, 0.5, "floor", parts)


static func _booth() -> Dictionary:
	var parts: Array = [
		P(0, 0.28, -0.35, 1.5, 0.5, 0.4, "fabric_wine"),
		P(0, 0.55, -0.52, 1.5, 0.7, 0.12, "fabric_wine"),
		P(0, 0.42, 0.15, 1.2, 0.06, 0.55, "stone"),
		P(0, 0.2, 0.15, 0.12, 0.4, 0.4, "metal"),
	]
	return _item("diner_booth", "Diner booth", "seating", 140, 1.6, 1.15, 0.95, "floor", parts, 0.45)


static func _bench() -> Dictionary:
	var parts: Array = [
		P(0, 0.42, 0, 1.4, 0.06, 0.36, "wood"),
		P(-0.55, 0.2, 0, 0.08, 0.4, 0.28, "metal"),
		P(0.55, 0.2, 0, 0.08, 0.4, 0.28, "metal"),
	]
	return _item("slat_bench", "Slat bench", "seating", 50, 1.5, 0.42, 0.48, "floor", parts)


static func _pouffe() -> Dictionary:
	var parts: Array = [
		P(0, 0.16, 0, 0.48, 0.28, 0.48, "fabric_gold"),
		P(0, 0.32, 0, 0.28, 0.06, 0.28, "fabric_wine"),
	]
	return _item("pouffe", "Pouffe", "seating", 25, 0.52, 0.52, 0.36, "floor", parts)


static func _pit() -> Dictionary:
	var parts: Array = [
		P(0, 0.1, 0, 2.2, 0.16, 2.2, "fabric_ink"),
		P(0, 0.22, -0.95, 2.2, 0.28, 0.3, "fabric_teal"),
		P(0, 0.22, 0.95, 2.2, 0.28, 0.3, "fabric_teal"),
		P(-0.95, 0.22, 0, 0.3, 0.28, 1.6, "fabric_wine"),
		P(0.95, 0.22, 0, 0.3, 0.28, 1.6, "fabric_wine"),
	]
	return _item("conversation_pit", "Conversation pit", "seating", 190, 2.3, 2.3, 0.4, "floor", parts)


# --- beds --------------------------------------------------------------------

static func _beds() -> Array:
	return [
		_pod_bed(),
		_bunk(),
		_platform_bed(),
		_futon(),
		_waterbed(),
		_double_bed("double_bed", "Double bed", 160, "sheet", "fabric_wine", false),
		_double_bed("canopy_bed", "Canopy bed", 240, "fabric_gold", "fabric_ink", true),
		_cot(),
		_capsule_bunk(),
		_round_bed(),
	]


static func _pod_bed() -> Dictionary:
	var parts: Array = [
		P(0, 0.28, 0, 1.05, 0.5, 2.15, "plastic"),
		P(0, 0.55, 0.1, 0.9, 0.4, 1.7, "glow_cyan"),
		P(0, 0.22, 0, 1.15, 0.12, 2.25, "dark"),
		P(0, 0.7, -1.0, 0.7, 0.28, 0.08, "screen"),
	]
	return _item("pod_bed", "Sleep pod", "beds", 220, 1.25, 2.3, 0.85, "floor", parts)


static func _bunk() -> Dictionary:
	var parts: Array = [
		P(-0.45, 0.9, 0, 0.06, 1.8, 0.06, "metal"),
		P(0.45, 0.9, 0, 0.06, 1.8, 0.06, "metal"),
		P(-0.45, 0.9, -0.95, 0.06, 1.8, 0.06, "metal"),
		P(0.45, 0.9, -0.95, 0.06, 1.8, 0.06, "metal"),
		P(0, 0.28, -0.15, 0.9, 0.08, 1.9, "sheet"),
		P(0, 1.15, -0.15, 0.9, 0.08, 1.9, "sheet"),
		P(0, 0.55, 0.85, 0.7, 0.06, 0.35, "metal"),
		P(0, 1.28, -1.0, 0.85, 0.2, 0.06, "glow_pink"),
	]
	return _item("bunk_bed", "Bunk bed", "beds", 180, 1.05, 2.1, 1.55, "floor", parts)


static func _platform_bed() -> Dictionary:
	var parts: Array = [
		P(0, 0.16, 0, 1.7, 0.28, 2.2, "wood"),
		P(0, 0.36, 0, 1.5, 0.12, 2.0, "sheet"),
		P(0, 0.44, -0.3, 1.45, 0.06, 1.1, "fabric_ink"),
		P(-0.4, 0.48, -0.95, 0.4, 0.08, 0.28, "sheet"),
		P(0.4, 0.48, -0.95, 0.4, 0.08, 0.28, "sheet"),
		P(0, 0.7, -1.12, 1.75, 0.7, 0.06, "wood_dark"),
	]
	return _item("platform_bed", "Platform bed", "beds", 140, 1.8, 2.3, 1.05, "floor", parts)


static func _futon() -> Dictionary:
	var parts: Array = [
		P(0, 0.08, 0, 1.4, 0.1, 2.0, "fabric_olive"),
		P(0, 0.28, -0.85, 1.4, 0.4, 0.12, "wood"),
		P(0, 0.16, -0.2, 1.2, 0.06, 1.2, "fabric_sand"),
	]
	return _item("futon", "Futon", "beds", 90, 1.5, 2.1, 0.5, "floor", parts)


static func _waterbed() -> Dictionary:
	var parts: Array = [
		P(0, 0.12, 0, 1.9, 0.16, 2.3, "wood_dark"),
		P(0, 0.32, 0, 1.7, 0.28, 2.05, "glow_cyan"),
		P(0, 0.48, 0, 1.55, 0.06, 1.85, "sheet"),
		P(-0.95, 0.28, 0, 0.08, 0.4, 2.2, "plastic"),
		P(0.95, 0.28, 0, 0.08, 0.4, 2.2, "plastic"),
	]
	return _item("waterbed", "Waterbed", "beds", 200, 2.0, 2.4, 0.55, "floor", parts)


static func _double_bed(id: String, name: String, price: int, linen: String, throw: String, canopy: bool) -> Dictionary:
	var parts: Array = [
		P(0, 0.2, 0, 1.7, 0.28, 2.15, "wood"),
		P(0, 0.4, 0.05, 1.55, 0.14, 1.95, linen),
		P(0, 0.5, -0.15, 1.5, 0.08, 1.15, throw),
		P(-0.45, 0.52, -0.9, 0.42, 0.1, 0.3, linen),
		P(0.45, 0.52, -0.9, 0.42, 0.1, 0.3, linen),
		P(0, 0.65, -1.08, 1.75, 0.55, 0.08, "wood_dark"),
	]
	if canopy:
		parts.append(P(-0.8, 1.15, -0.95, 0.08, 1.5, 0.08, "wood_dark"))
		parts.append(P(0.8, 1.15, -0.95, 0.08, 1.5, 0.08, "wood_dark"))
		parts.append(P(-0.8, 1.15, 0.95, 0.08, 1.5, 0.08, "wood_dark"))
		parts.append(P(0.8, 1.15, 0.95, 0.08, 1.5, 0.08, "wood_dark"))
		parts.append(P(0, 1.9, 0, 1.7, 0.06, 2.05, "fabric_gold"))
	var h := 2.0 if canopy else 0.95
	return _item(id, name, "beds", price, 1.85, 2.3, h, "floor", parts)


static func _cot() -> Dictionary:
	var parts: Array = [
		P(0, 0.32, 0, 0.8, 0.08, 1.9, "sheet"),
		P(-0.38, 0.2, -0.85, 0.05, 0.4, 0.05, "metal"),
		P(0.38, 0.2, -0.85, 0.05, 0.4, 0.05, "metal"),
		P(-0.38, 0.2, 0.85, 0.05, 0.4, 0.05, "metal"),
		P(0.38, 0.2, 0.85, 0.05, 0.4, 0.05, "metal"),
	]
	return _item("cot", "Camp cot", "beds", 40, 0.85, 2.0, 0.42, "floor", parts)


static func _capsule_bunk() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0, 1.0, 0.7, 2.1, "dark"),
		P(0, 0.45, 0.55, 0.7, 0.4, 0.04, "glow_green"),
		P(0, 0.15, 0, 1.1, 0.12, 2.2, "metal"),
		P(0, 0.85, -0.9, 0.5, 0.16, 0.04, "screen"),
	]
	return _item("capsule_bunk", "Capsule bunk", "beds", 150, 1.15, 2.2, 0.95, "floor", parts)


static func _round_bed() -> Dictionary:
	var parts: Array = [
		P(0, 0.18, 0, 2.1, 0.22, 2.1, "plastic"),
		P(0, 0.36, 0, 1.9, 0.14, 1.9, "sheet"),
		P(0, 0.46, 0, 1.2, 0.06, 1.2, "fabric_wine"),
		P(0, 0.55, -0.7, 0.45, 0.1, 0.35, "sheet"),
	]
	return _item("round_bed", "Round bed", "beds", 260, 2.2, 2.2, 0.65, "floor", parts)


# --- tables ------------------------------------------------------------------

static func _tables() -> Array:
	return [
		_table("coffee_slab", "Slab coffee table", 60, 1.2, 0.6, 0.32, "stone", 0.06),
		_table("coffee_glass", "Glass coffee table", 80, 1.1, 0.55, 0.36, "glow_cyan", 0.04),
		_table("side_table", "Side table", 35, 0.45, 0.45, 0.5, "wood", 0.05),
		_table("dining_rect", "Dining table", 110, 1.6, 0.85, 0.74, "wood", 0.06),
		_round_table(),
		_bar_counter(),
		_nightstand(),
		_kotatsu(),
		_console_table(),
		_crate_table(),
	]


static func _table(id: String, name: String, price: int, w: float, d: float, h: float, top: String, thick: float) -> Dictionary:
	var parts: Array = [
		P(0, h - thick * 0.5, 0, w, thick, d, top),
		P(-w * 0.4, h * 0.45, -d * 0.35, 0.06, h * 0.9, 0.06, "metal"),
		P(w * 0.4, h * 0.45, -d * 0.35, 0.06, h * 0.9, 0.06, "metal"),
		P(-w * 0.4, h * 0.45, d * 0.35, 0.06, h * 0.9, 0.06, "metal"),
		P(w * 0.4, h * 0.45, d * 0.35, 0.06, h * 0.9, 0.06, "metal"),
	]
	return _item(id, name, "tables", price, w, d, h, "floor", parts, h)


static func _round_table() -> Dictionary:
	var parts: Array = [
		P(0, 0.72, 0, 1.0, 0.06, 1.0, "wood"),
		P(0, 0.36, 0, 0.1, 0.7, 0.1, "metal"),
		P(0, 0.08, 0, 0.45, 0.06, 0.45, "metal"),
	]
	return _item("dining_round", "Round table", "tables", 90, 1.05, 1.05, 0.76, "floor", parts, 0.76)


static func _bar_counter() -> Dictionary:
	var parts: Array = [
		P(0, 0.5, 0, 1.8, 1.0, 0.5, "cabinet"),
		P(0, 1.04, 0, 1.9, 0.06, 0.6, "stone"),
		P(0, 0.7, -0.22, 1.6, 0.04, 0.04, "glow_pink"),
	]
	return _item("bar_counter", "Bar counter", "tables", 150, 2.0, 0.7, 1.08, "floor", parts, 1.08)


static func _nightstand() -> Dictionary:
	var parts: Array = [
		P(0, 0.24, 0, 0.42, 0.46, 0.4, "wood"),
		P(0, 0.3, 0.18, 0.3, 0.08, 0.02, "wood_dark"),
		P(0, 0.5, 0, 0.46, 0.04, 0.44, "wood_dark"),
	]
	return _item("nightstand", "Nightstand", "tables", 40, 0.5, 0.46, 0.54, "floor", parts, 0.54)


static func _kotatsu() -> Dictionary:
	var parts: Array = [
		P(0, 0.32, 0, 1.0, 0.06, 1.0, "wood"),
		P(0, 0.16, 0, 0.9, 0.28, 0.9, "fabric_wine"),
		P(-0.4, 0.14, -0.4, 0.06, 0.28, 0.06, "wood_dark"),
		P(0.4, 0.14, -0.4, 0.06, 0.28, 0.06, "wood_dark"),
		P(-0.4, 0.14, 0.4, 0.06, 0.28, 0.06, "wood_dark"),
		P(0.4, 0.14, 0.4, 0.06, 0.28, 0.06, "wood_dark"),
	]
	return _item("kotatsu", "Kotatsu", "tables", 85, 1.1, 1.1, 0.38, "floor", parts, 0.36)


static func _console_table() -> Dictionary:
	var parts: Array = [
		P(0, 0.55, 0, 1.3, 0.05, 0.32, "wood_dark"),
		P(-0.55, 0.28, 0, 0.08, 0.55, 0.26, "metal"),
		P(0.55, 0.28, 0, 0.08, 0.55, 0.26, "metal"),
		P(0, 0.22, 0, 1.0, 0.28, 0.22, "cabinet"),
	]
	return _item("console_table", "Console table", "tables", 70, 1.4, 0.38, 0.6, "floor", parts, 0.58)


static func _crate_table() -> Dictionary:
	var parts: Array = [
		P(0, 0.2, 0, 0.7, 0.36, 0.5, "wood"),
		P(0, 0.4, 0, 0.78, 0.05, 0.55, "wood_dark"),
	]
	return _item("crate_table", "Crate table", "tables", 25, 0.8, 0.58, 0.44, "floor", parts, 0.44)


# --- desks -------------------------------------------------------------------

static func _desks() -> Array:
	return [
		_cyberdesk(),
		_corner_desk(),
		_standing_desk(),
		_workbench(),
		_island(),
		_vanity(),
	]


static func _cyberdesk() -> Dictionary:
	var parts: Array = [
		P(0, 0.72, 0, 1.5, 0.06, 0.7, "wood_dark"),
		P(-0.65, 0.36, 0, 0.08, 0.7, 0.6, "metal"),
		P(0.65, 0.36, 0, 0.08, 0.7, 0.6, "metal"),
		P(0, 1.05, -0.28, 0.7, 0.4, 0.05, "screen"),
		P(0.5, 1.0, -0.26, 0.32, 0.28, 0.04, "screen_amber"),
		P(-0.2, 0.78, 0.1, 0.35, 0.03, 0.14, "dark"),
		P(0, 0.3, -0.1, 0.4, 0.4, 0.4, "cabinet"),
	]
	return _item("cyberdesk", "Cyberdesk", "desks", 180, 1.6, 0.8, 1.3, "floor", parts, 0.76)


static func _corner_desk() -> Dictionary:
	var parts: Array = [
		P(-0.4, 0.72, 0.15, 1.3, 0.06, 0.55, "wood"),
		P(0.45, 0.72, -0.35, 0.55, 0.06, 1.2, "wood"),
		P(-0.95, 0.36, 0.15, 0.06, 0.7, 0.5, "metal"),
		P(0.45, 0.36, -0.85, 0.45, 0.7, 0.06, "metal"),
		P(-0.15, 1.0, -0.05, 0.4, 0.28, 0.04, "screen"),
	]
	return _item("corner_desk", "Corner desk", "desks", 150, 1.7, 1.3, 1.2, "floor", parts, 0.76)


static func _standing_desk() -> Dictionary:
	var parts: Array = [
		P(0, 1.05, 0, 1.2, 0.05, 0.55, "metal"),
		P(-0.45, 0.52, 0, 0.08, 1.05, 0.08, "metal"),
		P(0.45, 0.52, 0, 0.08, 1.05, 0.08, "metal"),
		P(0, 1.28, -0.2, 0.5, 0.28, 0.04, "screen"),
	]
	return _item("standing_desk", "Standing desk", "desks", 130, 1.3, 0.65, 1.45, "floor", parts, 1.08)


static func _workbench() -> Dictionary:
	var parts: Array = [
		P(0, 0.86, 0, 1.8, 0.08, 0.7, "wood"),
		P(0, 0.42, 0, 1.7, 0.8, 0.6, "cabinet"),
		P(-0.5, 1.15, -0.28, 0.5, 0.5, 0.08, "metal"),
		P(0.45, 0.95, 0.05, 0.25, 0.12, 0.18, "rust"),
		P(0.1, 0.95, 0.15, 0.08, 0.2, 0.08, "glow_amber"),
	]
	return _item("workbench", "Workbench", "desks", 120, 1.9, 0.8, 1.45, "floor", parts, 0.9)


static func _island() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0, 1.4, 0.85, 0.7, "cabinet"),
		P(0, 0.9, 0, 1.5, 0.06, 0.8, "stone"),
		P(0, 1.05, 0, 0.4, 0.2, 0.35, "metal"),
	]
	return _item("kitchen_island", "Kitchen island", "desks", 160, 1.6, 0.9, 1.2, "floor", parts, 0.94)


static func _vanity() -> Dictionary:
	var parts: Array = [
		P(0, 0.7, 0, 1.0, 0.06, 0.45, "plastic"),
		P(-0.4, 0.35, 0, 0.16, 0.7, 0.4, "cabinet"),
		P(0.4, 0.35, 0, 0.16, 0.7, 0.4, "cabinet"),
		P(0, 1.15, -0.18, 0.7, 0.55, 0.04, "glow_warm"),
		P(0, 0.76, 0.05, 0.3, 0.04, 0.16, "dark"),
	]
	return _item("vanity", "Vanity", "desks", 100, 1.1, 0.5, 1.45, "floor", parts, 0.74)


# --- storage -----------------------------------------------------------------

static func _storage() -> Array:
	return [
		_wardrobe(),
		_lockers(),
		_chest(),
		_crates(),
		_shelf("shelf_open", "Open shelf", 55, 0.9, 1.6, 0.35, 4),
		_shelf("bookcase", "Bookcase", 80, 1.0, 1.9, 0.32, 5),
		_wall_shelf(),
		_filing(),
		_weapon_crate(),
		_shoe_rack(),
		_wall_cabinet(),
		_toolbox(),
		_pallet(),
	]


static func _wardrobe() -> Dictionary:
	var parts: Array = [
		P(0, 1.0, 0, 1.2, 2.0, 0.55, "wood"),
		P(-0.3, 1.05, 0.26, 0.5, 1.7, 0.04, "wood_dark"),
		P(0.3, 1.05, 0.26, 0.5, 1.7, 0.04, "wood_dark"),
		P(0, 1.7, 0.3, 0.9, 0.04, 0.02, "glow_amber"),
	]
	return _item("wardrobe", "Wardrobe", "storage", 130, 1.3, 0.6, 2.05, "floor", parts)


static func _lockers() -> Dictionary:
	var parts: Array = []
	for i in 3:
		var x := -0.55 + float(i) * 0.55
		parts.append(P(x, 0.9, 0, 0.48, 1.75, 0.45, "metal"))
		parts.append(P(x, 1.1, 0.24, 0.28, 0.5, 0.02, "dark"))
		parts.append(P(x + 0.14, 1.05, 0.26, 0.04, 0.08, 0.03, "glow_cyan"))
	return _item("locker_bank", "Locker bank", "storage", 110, 1.75, 0.5, 1.85, "floor", parts)


static func _chest() -> Dictionary:
	var parts: Array = [
		P(0, 0.22, 0, 0.9, 0.4, 0.48, "wood"),
		P(0, 0.46, 0, 0.94, 0.08, 0.52, "wood_dark"),
		P(0, 0.42, 0.22, 0.2, 0.06, 0.04, "metal"),
	]
	return _item("chest", "Chest", "storage", 45, 1.0, 0.55, 0.52, "floor", parts, 0.5)


static func _crates() -> Dictionary:
	var parts: Array = [
		P(-0.15, 0.18, 0, 0.45, 0.35, 0.4, "wood"),
		P(0.28, 0.16, 0.05, 0.4, 0.3, 0.36, "rust"),
		P(0.05, 0.48, 0, 0.4, 0.28, 0.34, "cabinet"),
	]
	return _item("crate_stack", "Crate stack", "storage", 30, 0.85, 0.55, 0.65, "floor", parts)


static func _shelf(id: String, name: String, price: int, w: float, h: float, d: float, rows: int) -> Dictionary:
	var parts: Array = [
		P(-w * 0.48, h * 0.5, 0, 0.05, h, d, "wood_dark"),
		P(w * 0.48, h * 0.5, 0, 0.05, h, d, "wood_dark"),
	]
	for i in rows:
		var y := 0.12 + (h - 0.2) * float(i) / float(rows - 1)
		parts.append(P(0, y, 0, w, 0.04, d, "wood"))
		if i % 2 == 0:
			parts.append(P(-0.15, y + 0.12, 0, 0.18, 0.2, 0.12, "fabric_wine"))
		else:
			parts.append(P(0.12, y + 0.1, 0, 0.22, 0.16, 0.14, "cabinet"))
	return _item(id, name, "storage", price, w, d, h, "floor", parts)


static func _wall_shelf() -> Dictionary:
	var parts: Array = [
		P(0, 0.06, 0.1, 1.0, 0.05, 0.22, "wood"),
		P(-0.4, 0.16, 0.1, 0.12, 0.16, 0.1, "fabric_ink"),
		P(0.05, 0.18, 0.08, 0.08, 0.22, 0.08, "glow_cyan"),
		P(0.3, 0.14, 0.1, 0.16, 0.1, 0.12, "stone"),
	]
	return _item("wall_shelf", "Wall shelf", "storage", 25, 1.05, 0.28, 0.32, "wall", parts, 0.1)


static func _filing() -> Dictionary:
	var parts: Array = [
		P(0, 0.65, 0, 0.5, 1.25, 0.6, "metal"),
		P(0, 0.35, 0.28, 0.4, 0.22, 0.02, "dark"),
		P(0, 0.7, 0.28, 0.4, 0.22, 0.02, "dark"),
		P(0, 1.05, 0.28, 0.4, 0.22, 0.02, "dark"),
	]
	return _item("filing", "Filing cabinet", "storage", 60, 0.55, 0.65, 1.3, "floor", parts, 1.28)


static func _weapon_crate() -> Dictionary:
	var parts: Array = [
		P(0, 0.25, 0, 1.1, 0.45, 0.45, "rust"),
		P(0, 0.5, 0, 1.15, 0.08, 0.5, "metal"),
		P(0, 0.42, 0, 0.7, 0.04, 0.04, "glow_amber"),
	]
	return _item("weapon_crate", "Weapon crate", "storage", 70, 1.2, 0.55, 0.56, "floor", parts, 0.54)


static func _shoe_rack() -> Dictionary:
	var parts: Array = [
		P(0, 0.12, 0, 0.8, 0.04, 0.3, "metal"),
		P(0, 0.32, 0, 0.8, 0.04, 0.3, "metal"),
		P(-0.38, 0.2, 0, 0.04, 0.4, 0.28, "metal"),
		P(0.38, 0.2, 0, 0.04, 0.4, 0.28, "metal"),
		P(-0.15, 0.18, 0, 0.2, 0.08, 0.1, "fabric_ink"),
		P(0.15, 0.38, 0, 0.18, 0.06, 0.1, "fabric_wine"),
	]
	return _item("shoe_rack", "Shoe rack", "storage", 20, 0.85, 0.35, 0.45, "floor", parts)


static func _wall_cabinet() -> Dictionary:
	var parts: Array = [
		P(0, 0.25, 0.08, 0.9, 0.45, 0.3, "cabinet"),
		P(0, 0.25, 0.24, 0.7, 0.28, 0.02, "dark"),
		P(0, 0.48, 0.1, 0.7, 0.03, 0.02, "glow_warm"),
	]
	return _item("wall_cabinet", "Wall cabinet", "storage", 40, 0.95, 0.36, 0.55, "wall", parts)


static func _toolbox() -> Dictionary:
	var parts: Array = [
		P(0, 0.16, 0, 0.55, 0.28, 0.28, "rust"),
		P(0, 0.34, 0, 0.2, 0.1, 0.06, "metal"),
		P(0, 0.22, 0.15, 0.3, 0.08, 0.02, "dark"),
	]
	return _item("toolbox", "Toolbox", "storage", 25, 0.6, 0.32, 0.4, "floor", parts, 0.32)


static func _pallet() -> Dictionary:
	var parts: Array = [
		P(-0.55, 0.7, 0, 0.08, 1.4, 0.45, "metal"),
		P(0.55, 0.7, 0, 0.08, 1.4, 0.45, "metal"),
		P(0, 0.4, 0, 1.05, 0.04, 0.4, "wood"),
		P(0, 0.85, 0, 1.05, 0.04, 0.4, "wood"),
		P(0, 1.25, 0, 1.05, 0.04, 0.4, "wood"),
		P(-0.2, 0.58, 0, 0.3, 0.25, 0.28, "cabinet"),
		P(0.15, 1.05, 0, 0.35, 0.2, 0.25, "rust"),
	]
	return _item("pallet_rack", "Pallet rack", "storage", 90, 1.25, 0.5, 1.45, "floor", parts)


# --- kitchen -----------------------------------------------------------------

static func _kitchen() -> Array:
	return [
		_synth(),
		_noodle(),
		_fridge(false),
		_fridge(true),
		_kettle(),
		_microwave(),
		_sink(),
		_cabinets(),
		_stove(),
		_vending(),
		_icebox(),
		_coffee(),
		_bar_back(),
	]


static func _synth() -> Dictionary:
	var parts: Array = [
		P(0, 0.4, 0, 0.55, 0.75, 0.5, "plastic"),
		P(0, 0.85, 0, 0.4, 0.2, 0.35, "dark"),
		P(0, 0.55, 0.26, 0.3, 0.18, 0.03, "screen"),
		P(0, 0.95, 0, 0.18, 0.08, 0.18, "glow_green"),
	]
	return _item("synth_printer", "Synth-food printer", "kitchen", 140, 0.6, 0.55, 1.05, "floor", parts)


static func _noodle() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0, 0.5, 0.65, 0.45, "metal"),
		P(0, 0.75, 0, 0.42, 0.2, 0.38, "rust"),
		P(0, 0.55, 0.2, 0.22, 0.12, 0.04, "glow_amber"),
		P(0, 0.9, 0, 0.1, 0.15, 0.1, "dark"),
	]
	return _item("noodle_cooker", "Noodle cooker", "kitchen", 90, 0.55, 0.5, 1.0, "floor", parts)


static func _fridge(mini: bool) -> Dictionary:
	var h := 0.85 if mini else 1.7
	var w := 0.5 if mini else 0.7
	var parts: Array = [
		P(0, h * 0.5, 0, w, h, 0.6, "metal"),
		P(0, h * 0.72, 0.31, w * 0.7, h * 0.35, 0.03, "dark"),
		P(w * 0.28, h * 0.55, 0.33, 0.04, 0.2, 0.03, "glow_cyan"),
	]
	var id := "fridge_mini" if mini else "fridge_tall"
	var name := "Mini fridge" if mini else "Fridge"
	return _item(id, name, "kitchen", 70 if mini else 160, w + 0.05, 0.65, h, "floor", parts)


static func _kettle() -> Dictionary:
	var parts: Array = [
		P(0, 0.12, 0, 0.16, 0.2, 0.14, "metal"),
		P(0.1, 0.16, 0, 0.08, 0.04, 0.04, "dark"),
		P(0, 0.24, 0, 0.1, 0.04, 0.1, "plastic"),
	]
	return _item("kettle", "Kettle", "kitchen", 15, 0.22, 0.2, 0.28, "surface", parts)


static func _microwave() -> Dictionary:
	var parts: Array = [
		P(0, 0.16, 0, 0.48, 0.28, 0.35, "plastic"),
		P(0, 0.16, 0.16, 0.28, 0.18, 0.02, "dark"),
		P(0.16, 0.2, 0.18, 0.06, 0.08, 0.02, "glow_green"),
	]
	return _item("microwave", "Microwave", "kitchen", 35, 0.52, 0.4, 0.34, "surface", parts)


static func _sink() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0, 0.9, 0.85, 0.55, "cabinet"),
		P(0, 0.9, 0, 0.95, 0.06, 0.6, "stone"),
		P(0, 0.96, 0, 0.4, 0.06, 0.32, "metal"),
		P(0, 1.15, -0.2, 0.06, 0.3, 0.06, "metal"),
	]
	return _item("sink_unit", "Sink unit", "kitchen", 100, 1.0, 0.65, 1.3, "floor", parts, 0.94)


static func _cabinets() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0, 1.6, 0.85, 0.55, "cabinet"),
		P(0, 0.9, 0, 1.65, 0.05, 0.6, "stone"),
		P(-0.4, 0.5, 0.26, 0.6, 0.5, 0.03, "wood_dark"),
		P(0.45, 0.5, 0.26, 0.55, 0.5, 0.03, "wood_dark"),
	]
	return _item("cabinet_run", "Cabinet run", "kitchen", 120, 1.7, 0.65, 0.95, "floor", parts, 0.93)


static func _stove() -> Dictionary:
	var parts: Array = [
		P(0, 0.4, 0, 0.7, 0.75, 0.6, "metal"),
		P(0, 0.8, 0, 0.68, 0.04, 0.58, "dark"),
		P(-0.15, 0.84, -0.1, 0.16, 0.02, 0.16, "glow_amber"),
		P(0.15, 0.84, 0.1, 0.16, 0.02, 0.16, "glow_amber"),
		P(0, 0.55, 0.32, 0.1, 0.2, 0.04, "dark"),
	]
	return _item("stove", "Hotplate", "kitchen", 80, 0.75, 0.65, 0.9, "floor", parts, 0.84)


static func _vending() -> Dictionary:
	var parts: Array = [
		P(0, 0.9, 0, 0.8, 1.75, 0.55, "plastic"),
		P(0, 1.15, 0.28, 0.55, 0.7, 0.03, "screen"),
		P(0, 0.45, 0.28, 0.4, 0.25, 0.04, "dark"),
		P(0, 1.7, 0, 0.7, 0.08, 0.08, "glow_pink"),
	]
	return _item("vending", "Room vendor", "kitchen", 180, 0.85, 0.6, 1.85, "floor", parts)


static func _icebox() -> Dictionary:
	var parts: Array = [
		P(0, 0.4, 0, 0.7, 0.75, 0.55, "rust"),
		P(0, 0.8, 0, 0.74, 0.08, 0.58, "metal"),
		P(0, 0.55, 0.28, 0.15, 0.1, 0.03, "glow_cyan"),
	]
	return _item("icebox", "Icebox", "kitchen", 50, 0.78, 0.6, 0.88, "floor", parts, 0.84)


static func _coffee() -> Dictionary:
	var parts: Array = [
		P(0, 0.2, 0, 0.28, 0.35, 0.32, "dark"),
		P(0, 0.42, 0, 0.16, 0.12, 0.16, "metal"),
		P(0.1, 0.25, 0.16, 0.06, 0.08, 0.02, "glow_amber"),
		P(-0.05, 0.08, 0.12, 0.1, 0.08, 0.1, "stone"),
	]
	return _item("coffee_rig", "Coffee rig", "kitchen", 40, 0.34, 0.36, 0.5, "surface", parts)


static func _bar_back() -> Dictionary:
	var parts: Array = [
		P(0, 0.7, 0, 1.4, 1.35, 0.35, "wood_dark"),
		P(-0.4, 0.45, 0.12, 0.35, 0.4, 0.12, "glow_pink"),
		P(0.15, 0.85, 0.12, 0.3, 0.45, 0.1, "glow_cyan"),
		P(0.45, 0.4, 0.1, 0.15, 0.3, 0.12, "glow_amber"),
		P(0, 1.25, 0.05, 1.1, 0.08, 0.16, "glass"),
	]
	return _item("bar_back", "Back bar", "kitchen", 150, 1.5, 0.4, 1.45, "floor", parts)


# --- tech --------------------------------------------------------------------

static func _tech() -> Array:
	return [
		_crts(),
		_holo(),
		_server(),
		_terminal(),
		_arcade(),
		_vr(),
		_radio(),
		_speakers(),
		_drone(),
		_wall_screen(),
		_keys(),
		_camera(),
		_dish(),
		_console(),
		_holotable(),
		_antenna(),
		_battery(),
	]


static func _crts() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0.1, 0.7, 0.55, 0.5, "plastic"),
		P(0, 0.4, 0.34, 0.5, 0.38, 0.04, "screen"),
		P(0.15, 0.85, -0.05, 0.4, 0.32, 0.35, "plastic"),
		P(0.15, 0.88, 0.12, 0.28, 0.2, 0.03, "screen_amber"),
		P(-0.2, 1.15, 0, 0.28, 0.24, 0.28, "dark"),
		P(-0.2, 1.18, 0.14, 0.18, 0.14, 0.02, "glow_green"),
	]
	return _item("crt_stack", "CRT stack", "tech", 90, 0.85, 0.6, 1.35, "floor", parts)


static func _holo() -> Dictionary:
	var parts: Array = [
		P(0, 0.08, 0, 0.4, 0.1, 0.4, "dark"),
		P(0, 0.45, 0, 0.18, 0.6, 0.18, "glow_cyan"),
		P(0, 0.85, 0, 0.28, 0.28, 0.28, "glow_violet"),
	]
	return _item("holo_projector", "Holo projector", "tech", 160, 0.45, 0.45, 1.05, "floor", parts)


static func _server() -> Dictionary:
	var parts: Array = [
		P(0, 1.0, 0, 0.65, 1.95, 0.7, "dark"),
	]
	for i in 6:
		parts.append(P(0, 0.25 + float(i) * 0.28, 0.34, 0.5, 0.12, 0.03, "glow_green" if i % 2 == 0 else "glow_cyan"))
	return _item("server_rack", "Server rack", "tech", 280, 0.7, 0.75, 2.0, "floor", parts)


static func _terminal() -> Dictionary:
	var parts: Array = [
		P(0, 0.55, 0, 0.5, 1.05, 0.4, "cabinet"),
		P(0, 1.15, 0, 0.55, 0.4, 0.12, "dark"),
		P(0, 1.15, 0.08, 0.4, 0.26, 0.03, "screen"),
		P(0, 0.4, 0.2, 0.2, 0.08, 0.04, "glow_amber"),
	]
	return _item("floor_terminal", "Floor terminal", "tech", 120, 0.6, 0.5, 1.4, "floor", parts)


static func _arcade() -> Dictionary:
	var parts: Array = [
		P(0, 0.7, 0.1, 0.7, 1.2, 0.7, "plastic"),
		P(0, 1.25, -0.15, 0.65, 0.7, 0.45, "dark"),
		P(0, 1.35, 0.05, 0.5, 0.4, 0.04, "screen"),
		P(0, 0.85, 0.46, 0.3, 0.08, 0.08, "glow_pink"),
		P(0, 1.85, 0, 0.55, 0.12, 0.08, "glow_cyan"),
	]
	return _item("arcade", "Arcade cabinet", "tech", 220, 0.8, 0.85, 1.95, "floor", parts)


static func _vr() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0, 0.7, 0.15, 1.5, "plastic"),
		P(0, 0.7, -0.15, 0.65, 0.4, 0.7, "fabric_ink"),
		P(0, 0.95, -0.45, 0.55, 0.45, 0.12, "dark"),
		P(-0.4, 0.3, 0.3, 0.08, 0.55, 0.08, "metal"),
		P(0.4, 0.3, 0.3, 0.08, 0.55, 0.08, "metal"),
		P(0, 1.15, 0, 0.9, 0.04, 0.9, "glow_violet"),
	]
	return _item("vr_chair", "VR chair", "tech", 260, 0.9, 1.6, 1.25, "floor", parts)


static func _radio() -> Dictionary:
	var parts: Array = [
		P(0, 0.14, 0, 0.36, 0.22, 0.2, "rust"),
		P(0, 0.18, 0.1, 0.16, 0.1, 0.02, "glow_amber"),
		P(0.12, 0.3, 0, 0.02, 0.2, 0.02, "metal"),
	]
	return _item("radio", "Shortwave radio", "tech", 30, 0.4, 0.25, 0.42, "surface", parts)


static func _speakers() -> Dictionary:
	var parts: Array = [
		P(-0.28, 0.4, 0, 0.28, 0.75, 0.28, "dark"),
		P(0.28, 0.55, 0, 0.32, 1.05, 0.32, "dark"),
		P(-0.28, 0.55, 0.14, 0.14, 0.14, 0.02, "fabric_ink"),
		P(0.28, 0.7, 0.16, 0.16, 0.16, 0.02, "fabric_ink"),
		P(0, 0.08, 0, 0.7, 0.06, 0.35, "metal"),
	]
	return _item("speaker_stack", "Speaker stack", "tech", 80, 0.75, 0.4, 1.15, "floor", parts)


static func _drone() -> Dictionary:
	var parts: Array = [
		P(0, 0.12, 0, 0.4, 0.08, 0.4, "metal"),
		P(0, 0.28, 0, 0.22, 0.12, 0.22, "plastic"),
		P(-0.2, 0.32, 0, 0.16, 0.03, 0.06, "dark"),
		P(0.2, 0.32, 0, 0.16, 0.03, 0.06, "dark"),
		P(0, 0.32, -0.2, 0.06, 0.03, 0.16, "dark"),
		P(0, 0.32, 0.2, 0.06, 0.03, 0.16, "dark"),
		P(0, 0.22, 0.12, 0.06, 0.04, 0.02, "glow_green"),
	]
	return _item("drone_dock", "Drone on a pad", "tech", 110, 0.5, 0.5, 0.36, "surface", parts)


static func _wall_screen() -> Dictionary:
	var parts: Array = [
		P(0, 0.4, 0.03, 1.3, 0.75, 0.06, "dark"),
		P(0, 0.4, 0.07, 1.15, 0.6, 0.02, "screen"),
	]
	return _item("wall_screen", "Wall screen", "tech", 150, 1.4, 0.12, 0.85, "wall", parts)


static func _keys() -> Dictionary:
	var parts: Array = [
		P(0, 0.02, 0, 0.45, 0.03, 0.16, "dark"),
		P(0, 0.04, -0.02, 0.4, 0.02, 0.1, "plastic"),
		P(0.12, 0.03, 0.08, 0.1, 0.02, 0.08, "glow_cyan"),
	]
	return _item("deck_keys", "Deck keyboard", "tech", 25, 0.5, 0.22, 0.06, "surface", parts)


static func _camera() -> Dictionary:
	var parts: Array = [
		P(0, 0.55, 0, 0.06, 1.05, 0.06, "metal"),
		P(0, 1.1, 0.08, 0.14, 0.1, 0.22, "dark"),
		P(0, 1.1, 0.2, 0.08, 0.08, 0.04, "glow_warm"),
		P(0, 0.08, 0, 0.3, 0.06, 0.3, "metal"),
	]
	return _item("camera_rig", "Camera rig", "tech", 70, 0.35, 0.35, 1.2, "floor", parts)


static func _dish() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0, 0.06, 0.65, 0.06, "metal"),
		P(0, 0.75, 0.05, 0.45, 0.4, 0.08, "metal"),
		P(0, 0.75, 0.1, 0.12, 0.08, 0.04, "glow_amber"),
	]
	return _item("sat_dish", "Window dish", "tech", 60, 0.5, 0.25, 1.0, "floor", parts)


static func _console() -> Dictionary:
	var parts: Array = [
		P(0, 0.06, 0, 0.32, 0.08, 0.22, "plastic"),
		P(0, 0.12, 0, 0.22, 0.04, 0.14, "dark"),
		P(0.1, 0.1, 0.1, 0.04, 0.02, 0.02, "glow_green"),
	]
	return _item("console_deck", "Game slab", "tech", 45, 0.36, 0.26, 0.14, "surface", parts)


static func _holotable() -> Dictionary:
	var parts: Array = [
		P(0, 0.7, 0, 1.1, 0.08, 0.7, "dark"),
		P(-0.45, 0.35, -0.25, 0.08, 0.7, 0.08, "metal"),
		P(0.45, 0.35, -0.25, 0.08, 0.7, 0.08, "metal"),
		P(-0.45, 0.35, 0.25, 0.08, 0.7, 0.08, "metal"),
		P(0.45, 0.35, 0.25, 0.08, 0.7, 0.08, "metal"),
		P(0, 0.95, 0, 0.4, 0.4, 0.4, "glow_cyan"),
	]
	return _item("holotable", "Holo table", "tech", 240, 1.2, 0.8, 1.2, "floor", parts, 0.76)


static func _antenna() -> Dictionary:
	var parts: Array = [
		P(0, 0.6, 0, 0.08, 1.15, 0.08, "metal"),
		P(0, 1.15, 0, 0.35, 0.04, 0.04, "metal"),
		P(0, 0.9, 0, 0.22, 0.04, 0.04, "glow_pink"),
		P(0, 0.08, 0, 0.3, 0.1, 0.3, "dark"),
	]
	return _item("antenna", "Roof antenna", "tech", 40, 0.4, 0.4, 1.25, "floor", parts)


static func _battery() -> Dictionary:
	var parts: Array = [
		P(-0.22, 0.35, 0, 0.32, 0.65, 0.28, "rust"),
		P(0.18, 0.45, 0, 0.36, 0.85, 0.3, "metal"),
		P(-0.22, 0.7, 0, 0.16, 0.06, 0.12, "glow_amber"),
		P(0.18, 0.9, 0, 0.16, 0.06, 0.12, "glow_green"),
	]
	return _item("battery_rack", "Battery rack", "tech", 100, 0.75, 0.4, 1.0, "floor", parts)


# --- lights ------------------------------------------------------------------

static func _lights() -> Array:
	return [
		_neon_bar("neon_bar", "Neon bar", 35, 1.4, "glow_pink"),
		_neon_bar("neon_bar_short", "Short neon", 25, 0.7, "glow_cyan"),
		_neon_l(),
		_neon_u(),
		_neon_pole(),
		_neon_ring(),
		_neon_zig(),
		_floor_lamp(),
		_lava(),
		_holo_lamp(),
		_strip(),
		_desk_lamp(),
		_lantern(),
		_sconce(),
		_zapper(),
		_candles(),
		_fan_light(),
	]


static func _neon_bar(id: String, name: String, price: int, length: float, mat: String) -> Dictionary:
	var parts: Array = [
		P(0, length * 0.5, 0.04, 0.08, length, 0.08, "dark"),
		P(0, length * 0.5, 0.09, 0.04, length - 0.08, 0.04, mat),
	]
	return _item(id, name, "lights", price, 0.16, 0.14, length, "wall", parts)


static func _neon_l() -> Dictionary:
	var parts: Array = [
		P(-0.3, 0.55, 0.06, 0.06, 0.9, 0.06, "glow_amber"),
		P(0.1, 0.12, 0.06, 0.7, 0.06, 0.06, "glow_amber"),
	]
	return _item("neon_l", "Neon elbow", "lights", 40, 0.85, 0.12, 1.05, "wall", parts)


static func _neon_u() -> Dictionary:
	var parts: Array = [
		P(-0.35, 0.4, 0.06, 0.06, 0.7, 0.06, "glow_violet"),
		P(0.35, 0.4, 0.06, 0.06, 0.7, 0.06, "glow_violet"),
		P(0, 0.08, 0.06, 0.76, 0.06, 0.06, "glow_violet"),
	]
	return _item("neon_u", "Neon U", "lights", 45, 0.85, 0.12, 0.8, "wall", parts)


static func _neon_pole() -> Dictionary:
	var parts: Array = [
		P(0, 0.7, 0, 0.08, 1.4, 0.08, "dark"),
		P(0, 1.15, 0, 0.12, 0.45, 0.12, "glow_pink"),
		P(0, 0.06, 0, 0.3, 0.08, 0.3, "metal"),
	]
	return _item("neon_pole", "Neon pole", "lights", 55, 0.35, 0.35, 1.45, "floor", parts)


static func _neon_ring() -> Dictionary:
	var parts: Array = [
		P(0, 0.08, 0, 0.7, 0.08, 0.08, "glow_cyan"),
		P(0, 0.08, 0, 0.08, 0.08, 0.7, "glow_cyan"),
		P(0.24, 0.08, 0.24, 0.4, 0.06, 0.08, "glow_cyan"),
		P(-0.24, 0.08, -0.24, 0.4, 0.06, 0.08, "glow_cyan"),
		P(0.24, 0.08, -0.24, 0.08, 0.06, 0.4, "glow_cyan"),
		P(-0.24, 0.08, 0.24, 0.08, 0.06, 0.4, "glow_cyan"),
	]
	return _item("neon_ring", "Neon ring", "lights", 50, 0.8, 0.8, 0.14, "floor", parts)


static func _neon_zig() -> Dictionary:
	var parts: Array = [
		P(-0.3, 0.35, 0.05, 0.4, 0.06, 0.06, "glow_green"),
		P(0.05, 0.55, 0.05, 0.4, 0.06, 0.06, "glow_green"),
		P(0.3, 0.75, 0.05, 0.35, 0.06, 0.06, "glow_green"),
	]
	return _item("neon_zig", "Neon zigzag", "lights", 40, 0.9, 0.12, 0.85, "wall", parts)


static func _floor_lamp() -> Dictionary:
	var parts: Array = [
		P(0, 0.75, 0, 0.06, 1.45, 0.06, "dark"),
		P(0, 1.5, 0, 0.32, 0.28, 0.32, "glow_warm"),
		P(0, 0.04, 0, 0.28, 0.06, 0.28, "metal"),
	]
	return _item("floor_lamp", "Floor lamp", "lights", 45, 0.35, 0.35, 1.65, "floor", parts)


static func _lava() -> Dictionary:
	var parts: Array = [
		P(0, 0.28, 0, 0.16, 0.5, 0.16, "glow_pink"),
		P(0, 0.28, 0, 0.2, 0.55, 0.2, "glass"),
		P(0, 0.04, 0, 0.18, 0.06, 0.18, "dark"),
		P(0, 0.56, 0, 0.16, 0.05, 0.16, "dark"),
	]
	return _item("lava_lamp", "Lava lamp", "lights", 30, 0.24, 0.24, 0.6, "surface", parts)


static func _holo_lamp() -> Dictionary:
	var parts: Array = [
		P(0, 0.06, 0, 0.22, 0.08, 0.22, "dark"),
		P(0, 0.35, 0, 0.1, 0.45, 0.1, "glow_violet"),
	]
	return _item("holo_lamp", "Holo lamp", "lights", 55, 0.26, 0.26, 0.6, "surface", parts)


static func _strip() -> Dictionary:
	var parts: Array = [
		P(0, 0.04, 0.03, 1.2, 0.06, 0.05, "dark"),
		P(0, 0.04, 0.06, 1.1, 0.03, 0.02, "glow_warm"),
	]
	return _item("strip_light", "Strip light", "lights", 20, 1.25, 0.1, 0.1, "wall", parts)


static func _desk_lamp() -> Dictionary:
	var parts: Array = [
		P(0, 0.03, 0, 0.14, 0.04, 0.14, "metal"),
		P(0, 0.2, 0, 0.04, 0.32, 0.04, "metal"),
		P(0.1, 0.36, 0, 0.18, 0.06, 0.12, "glow_warm"),
	]
	return _item("desk_lamp", "Desk lamp", "lights", 25, 0.28, 0.2, 0.42, "surface", parts)


static func _lantern() -> Dictionary:
	var parts: Array = [
		P(0, 0.2, 0, 0.22, 0.32, 0.22, "glow_amber"),
		P(0, 0.2, 0, 0.26, 0.36, 0.26, "wood"),
		P(0, 0.4, 0, 0.04, 0.1, 0.04, "dark"),
	]
	return _item("paper_lantern", "Paper lantern", "lights", 20, 0.3, 0.3, 0.5, "floor", parts)


static func _sconce() -> Dictionary:
	var parts: Array = [
		P(0, 0.15, 0.04, 0.16, 0.22, 0.06, "dark"),
		P(0, 0.15, 0.1, 0.1, 0.16, 0.08, "glow_warm"),
	]
	return _item("sconce", "Wall sconce", "lights", 25, 0.22, 0.16, 0.32, "wall", parts)


static func _zapper() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0.05, 0.2, 0.55, 0.1, "plastic"),
		P(0, 0.4, 0.1, 0.12, 0.3, 0.04, "glow_violet"),
		P(0, 0.08, 0.06, 0.16, 0.08, 0.1, "dark"),
	]
	return _item("bug_zapper", "Bug zapper", "lights", 30, 0.24, 0.16, 0.65, "wall", parts)


static func _candles() -> Dictionary:
	var parts: Array = [
		P(-0.08, 0.08, 0, 0.06, 0.14, 0.06, "fabric_sand"),
		P(0.06, 0.1, 0.04, 0.06, 0.18, 0.06, "fabric_sand"),
		P(0.0, 0.06, -0.08, 0.05, 0.1, 0.05, "fabric_sand"),
		P(-0.08, 0.16, 0, 0.02, 0.04, 0.02, "glow_amber"),
		P(0.06, 0.2, 0.04, 0.02, 0.04, 0.02, "glow_amber"),
		P(0, 0.12, -0.08, 0.02, 0.03, 0.02, "glow_amber"),
	]
	return _item("candles", "Candle cluster", "lights", 15, 0.24, 0.22, 0.24, "surface", parts)


static func _fan_light() -> Dictionary:
	var parts: Array = [
		P(0, 1.3, 0, 0.08, 1.3, 0.08, "metal"),
		P(0, 1.85, 0, 0.7, 0.04, 0.1, "dark"),
		P(0, 1.85, 0, 0.1, 0.04, 0.7, "dark"),
		P(0, 1.7, 0, 0.16, 0.1, 0.16, "glow_warm"),
	]
	return _item("fan_light", "Fan light", "lights", 60, 0.75, 0.75, 1.95, "floor", parts)


# --- signs, plants, decor, bath ----------------------------------------------

static func _signs() -> Array:
	var words := ["OPEN", "BAR", "NOODLE", "LOVE", "DREAM", "EXIT", "24HR", "LIVE", "VOID", "HOT", "BYTE", "MOON"]
	var out: Array = []
	for i in words.size():
		var word: String = words[i]
		var parts: Array = [
			P(0, 0.22, 0.02, 1.35, 0.4, 0.05, "dark"),
			P(0, 0.22, 0.06, 1.2, 0.28, 0.02, "word:" + word),
		]
		out.append(_item("sign_" + word.to_lower(), word + " sign", "signs", 30 + (i % 3) * 5, 1.45, 0.1, 0.48, "wall", parts, 0.0, false, word))
	return out


static func _plants() -> Array:
	return [
		_hydro(),
		_bonsai(),
		_fungus(),
		_fern(),
		_vine(),
		_cactus(),
		_flowerbox(),
		_moss(),
		_corner_tree(),
	]


static func _hydro() -> Dictionary:
	var parts: Array = [
		P(0, 0.7, 0, 0.7, 1.35, 0.35, "metal"),
		P(0, 0.4, 0.1, 0.55, 0.18, 0.12, "glow_green"),
		P(0, 0.75, 0.1, 0.55, 0.18, 0.12, "plant"),
		P(0, 1.1, 0.1, 0.55, 0.18, 0.12, "glow_cyan"),
	]
	return _item("hydro_rack", "Hydroponic rack", "plants", 100, 0.8, 0.45, 1.45, "floor", parts)


static func _bonsai() -> Dictionary:
	var parts: Array = [
		P(0, 0.06, 0, 0.28, 0.08, 0.2, "stone"),
		P(0, 0.2, 0, 0.06, 0.22, 0.06, "wood_dark"),
		P(-0.08, 0.32, 0.02, 0.16, 0.1, 0.12, "plant"),
		P(0.08, 0.36, -0.02, 0.14, 0.1, 0.12, "plant_dark"),
	]
	return _item("bonsai", "Bonsai", "plants", 40, 0.32, 0.26, 0.45, "surface", parts)


static func _fungus() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0, 0.4, 0.65, 0.4, "glass"),
		P(0, 0.25, 0, 0.28, 0.3, 0.28, "glow_violet"),
		P(0, 0.5, 0, 0.16, 0.2, 0.16, "glow_pink"),
		P(0, 0.04, 0, 0.36, 0.06, 0.36, "dark"),
	]
	return _item("fungus_tank", "Fungus tank", "plants", 70, 0.45, 0.45, 0.72, "floor", parts)


static func _fern() -> Dictionary:
	var parts: Array = [
		P(0, 0.12, 0, 0.28, 0.2, 0.28, "stone"),
		P(0, 0.4, 0, 0.4, 0.4, 0.4, "plant"),
		P(0.1, 0.55, 0.05, 0.22, 0.25, 0.22, "plant_dark"),
	]
	return _item("fern_pot", "Fern pot", "plants", 25, 0.45, 0.45, 0.7, "floor", parts)


static func _vine() -> Dictionary:
	var parts: Array = [
		P(0, 0.55, 0.04, 0.4, 1.0, 0.08, "plant"),
		P(-0.1, 0.3, 0.08, 0.2, 0.5, 0.06, "plant_dark"),
		P(0, 1.05, 0.05, 0.45, 0.06, 0.1, "wood"),
	]
	return _item("hanging_vine", "Hanging vine", "plants", 30, 0.5, 0.16, 1.15, "wall", parts)


static func _cactus() -> Dictionary:
	var parts: Array = [
		P(0, 0.08, 0, 0.18, 0.1, 0.18, "stone"),
		P(0, 0.3, 0, 0.1, 0.35, 0.1, "plant"),
		P(0.08, 0.32, 0, 0.1, 0.16, 0.08, "plant_dark"),
	]
	return _item("cactus", "Cactus", "plants", 20, 0.22, 0.22, 0.5, "surface", parts)


static func _flowerbox() -> Dictionary:
	var parts: Array = [
		P(0, 0.1, 0, 0.8, 0.16, 0.22, "wood"),
		P(-0.2, 0.24, 0, 0.2, 0.16, 0.16, "plant"),
		P(0.15, 0.28, 0, 0.22, 0.2, 0.16, "glow_pink"),
		P(0.0, 0.22, 0, 0.12, 0.12, 0.12, "fabric_wine"),
	]
	return _item("flower_box", "Flower box", "plants", 30, 0.85, 0.28, 0.4, "floor", parts)


static func _moss() -> Dictionary:
	var parts: Array = [
		P(0, 0.04, 0, 0.55, 0.06, 0.35, "stone"),
		P(0, 0.08, 0, 0.45, 0.04, 0.25, "glow_green"),
	]
	return _item("moss_tray", "Moss tray", "plants", 20, 0.6, 0.4, 0.12, "surface", parts)


static func _corner_tree() -> Dictionary:
	var parts: Array = [
		P(0, 0.15, 0, 0.4, 0.25, 0.4, "stone"),
		P(0, 0.8, 0, 0.1, 1.1, 0.1, "wood_dark"),
		P(0, 1.35, 0, 0.7, 0.45, 0.7, "plant"),
		P(0.15, 1.55, 0.1, 0.4, 0.3, 0.4, "plant_dark"),
	]
	return _item("corner_tree", "Corner tree", "plants", 60, 0.75, 0.75, 1.75, "floor", parts)


static func _decor() -> Array:
	var out: Array = [
		_poster("poster_sky", "Skyline poster", "sky"),
		_poster("poster_face", "Portrait poster", "face"),
		_poster("poster_kanji", "Kanji poster", "kanji"),
		_poster("poster_circuit", "Circuit poster", "circuit"),
		_rug("rug_rect", "Rectangle rug", 40, 2.2, 1.4, "fabric_wine"),
		_rug("rug_runner", "Hall runner", 30, 0.8, 2.4, "fabric_ink"),
		_rug("rug_round", "Round rug", 35, 1.6, 1.6, "fabric_gold"),
		_aquarium(),
		_pet(),
		_katana(),
		_graffiti(),
		_blinds(),
		_statue(),
		_clock(),
		_mirror(),
		_wall_fan(),
		_coat_rack(),
		_umbrella(),
		_dart(),
		_trophy(),
		_photos(),
		_incense(),
		_skate(),
		_guitar(),
		_bag(),
		_divider(),
	]
	return out


static func _poster(id: String, name: String, kind: String) -> Dictionary:
	var tall := kind == "kanji" or kind == "face"
	var w := 0.55 if tall else 0.9
	var h := 1.05 if tall else 0.6
	var parts: Array = [
		P(0, h * 0.5, 0.02, w + 0.06, h + 0.06, 0.03, "wood_dark"),
		P(0, h * 0.5, 0.045, w, h, 0.015, "poster:" + kind),
	]
	return _item(id, name, "decor", 25, w + 0.1, 0.08, h + 0.1, "wall", parts, 0.0, false, "", kind)


static func _rug(id: String, name: String, price: int, w: float, d: float, mat: String) -> Dictionary:
	return _item(id, name, "decor", price, w, d, 0.03, "floor", [P(0, 0.015, 0, w, 0.02, d, mat)], 0.0, true)


static func _aquarium() -> Dictionary:
	var parts: Array = [
		P(0, 0.4, 0, 0.9, 0.55, 0.4, "glass"),
		P(0, 0.28, 0, 0.78, 0.25, 0.3, "glow_cyan"),
		P(-0.15, 0.4, 0, 0.1, 0.08, 0.12, "glow_pink"),
		P(0.2, 0.32, 0.05, 0.12, 0.06, 0.08, "glow_amber"),
		P(0, 0.08, 0, 0.95, 0.1, 0.45, "dark"),
		P(0, 0.72, 0, 0.7, 0.06, 0.25, "glow_warm"),
	]
	return _item("aquarium", "Aquarium", "decor", 150, 1.0, 0.5, 0.8, "floor", parts)


static func _pet() -> Dictionary:
	var parts: Array = [
		P(0, 0.16, 0, 0.28, 0.18, 0.4, "plastic"),
		P(0.12, 0.28, 0.12, 0.16, 0.14, 0.16, "dark"),
		P(0.16, 0.3, 0.2, 0.06, 0.04, 0.02, "glow_green"),
		P(-0.08, 0.1, 0.14, 0.06, 0.12, 0.06, "metal"),
		P(0.08, 0.1, 0.14, 0.06, 0.12, 0.06, "metal"),
		P(-0.08, 0.1, -0.12, 0.06, 0.12, 0.06, "metal"),
		P(0.08, 0.1, -0.12, 0.06, 0.12, 0.06, "metal"),
		P(0, 0.2, -0.22, 0.06, 0.06, 0.1, "metal"),
	]
	return _item("robot_pet", "Robot pet", "decor", 120, 0.4, 0.5, 0.4, "floor", parts)


static func _katana() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0.04, 0.35, 0.8, 0.08, "wood"),
		P(-0.08, 0.5, 0.08, 0.04, 0.65, 0.03, "metal"),
		P(0.08, 0.42, 0.08, 0.04, 0.5, 0.03, "glow_cyan"),
		P(-0.08, 0.84, 0.08, 0.06, 0.08, 0.04, "fabric_ink"),
		P(0.08, 0.7, 0.08, 0.06, 0.08, 0.04, "fabric_wine"),
	]
	return _item("katana_rack", "Katana rack", "decor", 80, 0.45, 0.14, 0.95, "wall", parts)


static func _graffiti() -> Dictionary:
	var parts: Array = [
		P(0, 0.55, 0.02, 1.3, 1.0, 0.04, "concrete"),
		P(0, 0.55, 0.045, 1.15, 0.85, 0.015, "poster:graff"),
	]
	return _item("graffiti_panel", "Graffiti panel", "decor", 45, 1.4, 0.08, 1.15, "wall", parts)


static func _blinds() -> Dictionary:
	var parts: Array = []
	for i in 6:
		parts.append(P(0, 0.12 + float(i) * 0.1, 0.04, 1.15, 0.04, 0.05, "plastic"))
	parts.append(P(0, 0.72, 0.05, 1.2, 0.05, 0.06, "metal"))
	return _item("blinds", "Venetian blinds", "decor", 35, 1.25, 0.1, 0.8, "wall", parts)


static func _statue() -> Dictionary:
	var parts: Array = [
		P(0, 0.06, 0, 0.28, 0.08, 0.28, "stone"),
		P(0, 0.35, 0, 0.16, 0.5, 0.14, "stone"),
		P(0, 0.68, 0, 0.14, 0.16, 0.14, "stone"),
		P(0, 0.4, 0.02, 0.28, 0.08, 0.08, "stone"),
	]
	return _item("statue", "Plaster figure", "decor", 50, 0.32, 0.32, 0.8, "floor", parts)


static func _clock() -> Dictionary:
	var parts: Array = [
		P(0, 0.22, 0.03, 0.4, 0.4, 0.05, "dark"),
		P(0, 0.22, 0.06, 0.3, 0.3, 0.02, "glow_amber"),
		P(0, 0.22, 0.08, 0.02, 0.12, 0.02, "dark"),
	]
	return _item("wall_clock", "Wall clock", "decor", 25, 0.45, 0.1, 0.48, "wall", parts)


static func _mirror() -> Dictionary:
	var parts: Array = [
		P(0, 0.5, 0.02, 0.55, 0.9, 0.04, "metal"),
		P(0, 0.5, 0.045, 0.42, 0.75, 0.02, "glow_cyan"),
	]
	return _item("mirror", "Mirror", "decor", 40, 0.6, 0.08, 1.0, "wall", parts)


static func _wall_fan() -> Dictionary:
	var parts: Array = [
		P(0, 0.25, 0.06, 0.4, 0.4, 0.08, "metal"),
		P(0, 0.25, 0.1, 0.08, 0.28, 0.04, "dark"),
		P(0, 0.25, 0.1, 0.28, 0.08, 0.04, "dark"),
	]
	return _item("wall_fan", "Wall fan", "decor", 30, 0.45, 0.16, 0.5, "wall", parts)


static func _coat_rack() -> Dictionary:
	var parts: Array = [
		P(0, 0.8, 0, 0.08, 1.55, 0.08, "wood"),
		P(0, 0.06, 0, 0.35, 0.08, 0.35, "wood_dark"),
		P(-0.16, 1.4, 0, 0.28, 0.04, 0.06, "wood"),
		P(0.16, 1.25, 0, 0.28, 0.04, 0.06, "wood"),
	]
	return _item("coat_rack", "Coat rack", "decor", 30, 0.4, 0.4, 1.6, "floor", parts)


static func _umbrella() -> Dictionary:
	var parts: Array = [
		P(0, 0.25, 0, 0.2, 0.45, 0.2, "metal"),
		P(-0.04, 0.55, 0, 0.04, 0.5, 0.04, "fabric_ink"),
		P(0.05, 0.6, 0, 0.04, 0.55, 0.04, "fabric_wine"),
	]
	return _item("umbrella_stand", "Umbrella stand", "decor", 20, 0.25, 0.25, 0.9, "floor", parts)


static func _dart() -> Dictionary:
	var parts: Array = [
		P(0, 0.28, 0.02, 0.5, 0.5, 0.04, "dark"),
		P(0, 0.28, 0.045, 0.32, 0.32, 0.02, "glow_green"),
		P(0, 0.28, 0.06, 0.12, 0.12, 0.015, "glow_pink"),
	]
	return _item("dartboard", "Dartboard", "decor", 25, 0.55, 0.08, 0.58, "wall", parts)


static func _trophy() -> Dictionary:
	var parts: Array = [
		P(0, 0.04, 0, 0.14, 0.06, 0.14, "wood"),
		P(0, 0.16, 0, 0.04, 0.18, 0.04, "metal"),
		P(0, 0.28, 0, 0.1, 0.08, 0.08, "glow_amber"),
	]
	return _item("trophy", "Trophy", "decor", 20, 0.18, 0.18, 0.34, "surface", parts)


static func _photos() -> Dictionary:
	var parts: Array = []
	for i in 4:
		var x := -0.22 + float(i) * 0.15
		parts.append(P(x, 0.12, 0.03, 0.12, 0.18, 0.02, "glow_warm" if i % 2 == 0 else "screen"))
	return _item("photo_strip", "Photo strip", "decor", 15, 0.7, 0.06, 0.28, "wall", parts)


static func _incense() -> Dictionary:
	var parts: Array = [
		P(0, 0.03, 0, 0.16, 0.04, 0.1, "wood"),
		P(0, 0.1, 0, 0.02, 0.12, 0.02, "glow_amber"),
	]
	return _item("incense", "Incense burner", "decor", 15, 0.2, 0.14, 0.18, "surface", parts)


static func _skate() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0.05, 0.5, 0.06, 0.14, "wood"),
		P(0.15, 0.55, 0.05, 0.5, 0.06, 0.14, "plastic"),
		P(-0.1, 0.75, 0.04, 0.45, 0.05, 0.12, "glow_pink"),
	]
	return _item("skate_rack", "Skate rack", "decor", 30, 0.6, 0.2, 0.85, "wall", parts)


static func _guitar() -> Dictionary:
	var parts: Array = [
		P(0, 0.35, 0.04, 0.22, 0.4, 0.08, "wood"),
		P(0, 0.85, 0.04, 0.06, 0.7, 0.04, "wood_dark"),
		P(0, 0.2, 0.06, 0.1, 0.1, 0.02, "dark"),
	]
	return _item("guitar", "Guitar", "decor", 55, 0.3, 0.12, 1.25, "wall", parts)


static func _bag() -> Dictionary:
	var parts: Array = [
		P(0, 0.9, 0, 0.08, 1.7, 0.08, "metal"),
		P(0, 0.55, 0, 0.35, 0.55, 0.35, "fabric_ink"),
		P(0, 1.55, 0, 0.3, 0.06, 0.3, "metal"),
	]
	return _item("punching_bag", "Punching bag", "decor", 70, 0.45, 0.45, 1.7, "floor", parts)


static func _divider() -> Dictionary:
	var parts: Array = [
		P(-0.7, 0.8, 0, 0.08, 1.55, 0.08, "wood"),
		P(0.7, 0.8, 0, 0.08, 1.55, 0.08, "wood"),
		P(0, 0.9, 0, 1.35, 1.3, 0.04, "fabric_sand"),
		P(0, 1.2, 0.03, 1.0, 0.4, 0.02, "fabric_wine"),
	]
	return _item("room_divider", "Folding screen", "decor", 65, 1.5, 0.2, 1.6, "floor", parts)


static func _bath() -> Array:
	return [
		_toilet(),
		_bath_sink(),
		_shower(),
		_tub(),
		_mirror_cab(),
		_towel(),
		_washer(),
		_bidet(),
	]


static func _toilet() -> Dictionary:
	var parts: Array = [
		P(0, 0.2, 0.05, 0.4, 0.35, 0.55, "plastic"),
		P(0, 0.42, -0.15, 0.38, 0.12, 0.38, "plastic"),
		P(0, 0.55, -0.28, 0.4, 0.45, 0.08, "plastic"),
	]
	return _item("toilet", "Toilet", "bath", 40, 0.48, 0.7, 0.8, "floor", parts)


static func _bath_sink() -> Dictionary:
	var parts: Array = [
		P(0, 0.4, 0, 0.5, 0.75, 0.4, "plastic"),
		P(0, 0.82, 0, 0.48, 0.08, 0.38, "stone"),
		P(0, 1.05, -0.12, 0.04, 0.22, 0.04, "metal"),
		P(0, 0.88, 0.05, 0.22, 0.04, 0.16, "glow_cyan"),
	]
	return _item("bath_sink", "Pedestal sink", "bath", 50, 0.55, 0.45, 1.2, "floor", parts, 0.86)


static func _shower() -> Dictionary:
	var parts: Array = [
		P(0, 1.0, -0.35, 0.85, 2.0, 0.06, "glass"),
		P(-0.4, 1.0, 0, 0.06, 2.0, 0.75, "glass"),
		P(0.4, 1.0, 0, 0.06, 2.0, 0.75, "glass"),
		P(0, 0.04, 0, 0.85, 0.06, 0.8, "stone"),
		P(0, 1.85, -0.2, 0.15, 0.06, 0.15, "metal"),
	]
	return _item("shower", "Shower stall", "bath", 140, 0.95, 0.85, 2.05, "floor", parts)


static func _tub() -> Dictionary:
	var parts: Array = [
		P(0, 0.28, 0, 0.8, 0.5, 1.7, "plastic"),
		P(0, 0.4, 0, 0.6, 0.2, 1.4, "glow_cyan"),
		P(0, 0.55, -0.75, 0.12, 0.2, 0.08, "metal"),
	]
	return _item("bathtub", "Bathtub", "bath", 160, 0.9, 1.85, 0.6, "floor", parts)


static func _mirror_cab() -> Dictionary:
	var parts: Array = [
		P(0, 0.28, 0.04, 0.6, 0.5, 0.12, "plastic"),
		P(0, 0.3, 0.1, 0.48, 0.36, 0.02, "glow_cyan"),
	]
	return _item("mirror_cabinet", "Mirror cabinet", "bath", 45, 0.65, 0.16, 0.58, "wall", parts)


static func _towel() -> Dictionary:
	var parts: Array = [
		P(0, 0.08, 0.05, 0.55, 0.04, 0.08, "metal"),
		P(0, -0.12, 0.08, 0.35, 0.28, 0.06, "fabric_sand"),
	]
	return _item("towel_rail", "Towel rail", "bath", 15, 0.6, 0.14, 0.4, "wall", parts)


static func _washer() -> Dictionary:
	var parts: Array = [
		P(0, 0.45, 0, 0.6, 0.85, 0.6, "metal"),
		P(0, 0.55, 0.3, 0.32, 0.32, 0.03, "dark"),
		P(0, 0.55, 0.32, 0.18, 0.18, 0.02, "glow_cyan"),
		P(0, 0.85, 0.28, 0.2, 0.08, 0.02, "dark"),
	]
	return _item("washer", "Washer", "bath", 110, 0.65, 0.65, 0.95, "floor", parts)


static func _bidet() -> Dictionary:
	var parts: Array = [
		P(0, 0.22, 0, 0.4, 0.4, 0.55, "plastic"),
		P(0, 0.48, 0, 0.28, 0.12, 0.28, "glow_cyan"),
		P(0, 0.62, -0.1, 0.08, 0.16, 0.08, "metal"),
	]
	return _item("bidet_pod", "Wash pod", "bath", 80, 0.48, 0.6, 0.75, "floor", parts)
