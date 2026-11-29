extends RefCounted
## Paint, paper, floors and ceilings. A finish is a material swap on one
## surface of one room, paid for in decorate mode and stored with the home.


static func all() -> Array:
	return [
		_f("floor_concrete", "Bare concrete", "floor", 20, "concrete"),
		_f("floor_tile", "Tiled floor", "floor", 45, "tile"),
		_f("floor_wood", "Wood laminate", "floor", 55, "wood"),
		_f("floor_carpet", "Wall-to-wall carpet", "floor", 50, "fabric_wine"),
		_f("floor_grate", "Floor grating", "floor", 40, "metal"),
		_f("floor_marble", "Marble floor", "floor", 120, "stone"),
		_f("wall_concrete", "Bare concrete wall", "wall", 20, "concrete"),
		_f("wall_tile", "Tiled wall", "wall", 45, "tile"),
		_f("wall_chrome", "Chrome panels", "wall", 80, "metal"),
		_f("wall_graff", "Graffiti", "wall", 35, "graff"),
		_f("wall_pad", "Padded wall", "wall", 60, "fabric_ink"),
		_f("wall_holo", "Holo wallpaper", "wall", 90, "glow_cyan"),
		_f("wall_wood", "Wood panelling", "wall", 50, "wood"),
		_f("ceil_bare", "Bare slab", "ceil", 15, "concrete"),
		_f("ceil_grate", "Ceiling grate", "ceil", 40, "metal"),
		_f("ceil_pad", "Padded ceiling", "ceil", 55, "fabric_sand"),
		_f("ceil_holo", "Holo ceiling", "ceil", 85, "glow_violet"),
		_f("ceil_panel", "Ceiling panels", "ceil", 70, "metal"),
		_f("ceil_wood", "Wood ceiling", "ceil", 50, "wood_dark"),
	]


static func _f(id: String, name: String, kind: String, price: int, mat: String) -> Dictionary:
	return {"id": id, "name": name, "kind": kind, "price": price, "mat": mat}


static func get_finish(id: String) -> Dictionary:
	for it in all():
		if str(it["id"]) == id:
			return it
	return {}


static func of_kind(kind: String) -> Array:
	var out: Array = []
	for it in all():
		if str(it["kind"]) == kind:
			out.append(it)
	return out
