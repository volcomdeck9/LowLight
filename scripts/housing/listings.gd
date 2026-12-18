extends RefCounted
## Purchasable homes. A listing is a shell (rooms, windows, lights, a few
## built-ins) plus a door somewhere in the city. Rooms are axis-aligned:
## x, z are the centre, y the floor, h the headroom. Shared edges on the same
## floor become doorways. "platform" is a mezzanine (floor and a railing, no
## walls). "open" is a balcony or pad (rain falls there). "join" names sides
## that open fully onto the neighbour instead of a single doorway.
##
## Doors are not baked coordinates. "zone" picks the nth block of that
## district at runtime and stands the door in the street outside it, so a
## change to the city does not have to move these by hand.


const Pricing := preload("res://scripts/housing/pricing.gd")


static func all() -> Array:
	var out: Array = [
		_capsule(),
		_unit(),
		_studio(),
		_onebed(),
		_family(),
		_loft(),
		_dock(),
		_corp(),
		_duplex(),
		_highrise(),
		_skyhold(),
		_den(),
		_vat(),
		_squat(),
		_hostel(),
		_houseboat(),
		_villa(),
		_mansion(),
		# 2 Dec batch "feels real": Kiln Stack (one per level) and the Saltflats. Appended, so every older home keeps
		# its interior slot (homes.gd lays interiors out by index).
		_sump_room(),
		_mid_flat(),
		_sky_glass(),
		_shed_loft(),
		_workshop(),
		# 5 Dec "real views": three penthouses at the real tops of the tallest towers (window_view.gd `view_at`), each
		# entered by a lobby door in that tower's foot (homes.gd door kind "tower"). Appended, like every new home.
		_spire_apex(),
		_tide_crown(),
		_kiln_crown(),
	]
	for spec in out:
		Pricing.apply(spec)
	return out


static func _look(wall: String, wall_tint: Color, floor: String, floor_tint: Color, trim: Color, city: Color, ambient: Color) -> Dictionary:
	return {
		"wall": wall, "wall_tint": wall_tint, "floor": floor, "floor_tint": floor_tint,
		"trim": trim, "city": city, "ambient": ambient,
	}


static func _L(x: float, y: float, z: float, col: Color, strength := 0.8) -> Dictionary:
	return {"at": Vector3(x, y, z), "col": col, "s": strength}


static func _W(room: int, side: String, along: float, w: float, y: float, h: float) -> Dictionary:
	return {"room": room, "side": side, "along": along, "w": w, "y": y, "h": h}


static func _D(at: Vector3, size: Vector3, mat: String) -> Dictionary:
	return {"at": at, "size": size, "mat": mat}


static func _capsule() -> Dictionary:
	return {
		"id": "capsule",
		"name": "Pod 12",
		"where": "Stack House, Tallow Ward",
		"blurb": "A two-metre sleep tube. Vent, screen, and just enough room to lie down.",
		"district": "ward", "grade": 1.3, "floor": 2, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "ward", "n": 0, "face": "s", "along": -3.0},
		"look": _look("metal", Color(0.55, 0.62, 0.7), "dark", Color(0.7, 0.75, 0.85), Color(0.2, 0.9, 1.0), Color(0.35, 0.7, 0.9), Color(0.22, 0.28, 0.34)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 2.3, "d": 4.8, "y": 0.0, "h": 2.2}],
		"entry": {"room": 0, "side": "s", "along": 0.0},
		"windows": [_W(0, "n", 0.0, 0.55, 1.15, 0.32)],
		"lights": [_L(0, 1.7, 0.4, Color(0.3, 0.85, 1.0), 0.7), _L(0, 1.2, -1.4, Color(1.0, 0.4, 0.7), 0.4)],
		"bed": {"at": Vector3(0, 0, -0.7), "yaw": 0, "w": 1.15, "d": 2.05},
		"dress": [
			_D(Vector3(0, 2.05, 0), Vector3(0.08, 0.05, 3.6), "trim"),
			_D(Vector3(0, 1.15, -2.35), Vector3(0.7, 0.4, 0.04), "screen"),
			_D(Vector3(0.95, 1.0, 0.6), Vector3(0.08, 0.7, 0.5), "trim"),
		],
	}


static func _unit() -> Dictionary:
	return {
		"id": "unit4c",
		"name": "Unit 4-C",
		"where": "Tallow Ward, fourth floor",
		"blurb": "The classic one room. A bed, a hotplate, a window onto the alley.",
		"district": "ward", "grade": 0.9, "floor": 4, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "ward", "n": 1, "face": "s", "along": 2.5},
		"look": _look("plaster", Color(0.85, 0.7, 0.68), "wood", Color(0.75, 0.6, 0.5), Color(1.0, 0.55, 0.25), Color(0.9, 0.45, 0.35), Color(0.36, 0.28, 0.3)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 4.4, "d": 5.6, "y": 0.0, "h": 2.65}],
		"entry": {"room": 0, "side": "s", "along": 1.2},
		"windows": [_W(0, "e", -0.4, 1.5, 0.95, 1.05)],
		"lights": [_L(-0.8, 2.2, 0.2, Color(1.0, 0.72, 0.45), 0.7), _L(1.4, 1.8, -1.6, Color(1.0, 0.35, 0.6), 0.4)],
		"bed": {"at": Vector3(-1.15, 0, -1.6), "yaw": 0, "w": 1.4, "d": 2.05},
		"fridge": {"at": Vector3(0.08, 0, 2.42), "yaw": 180},   # end of the kitchen run, clear of the door (18 Dec)
		"dress": [
			_D(Vector3(1.2, 0.9, 2.65), Vector3(1.3, 0.8, 0.5), "cabinet"),
			_D(Vector3(1.2, 1.35, 2.6), Vector3(1.4, 0.06, 0.55), "stone"),
			_D(Vector3(-2.15, 1.7, -0.2), Vector3(0.04, 0.7, 1.4), "trim"),
			_D(Vector3(0.2, 2.5, 0), Vector3(0.12, 0.05, 3.2), "glow_warm"),
		],
	}


static func _studio() -> Dictionary:
	return {
		"id": "studio",
		"name": "Studio 9",
		"where": "The mid blocks, a housing block",
		"blurb": "One room and a bed alcove, with a kitchenette under the window.",
		"district": "mid", "grade": 0.8, "floor": 3, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "mid", "n": 1, "face": "s", "along": -2.0},
		"look": _look("plaster", Color(0.78, 0.74, 0.66), "wood", Color(0.85, 0.7, 0.5), Color(0.2, 0.85, 0.8), Color(0.45, 0.7, 0.85), Color(0.34, 0.32, 0.3)),
		"rooms": [
			{"x": 0.2, "z": 0.4, "w": 6.2, "d": 4.6, "y": 0.0, "h": 2.8},
			{"x": -1.4, "z": -3.0, "w": 3.0, "d": 2.2, "y": 0.0, "h": 2.8},
		],
		"entry": {"room": 0, "side": "s", "along": 0.6},
		"windows": [_W(0, "e", 0.2, 2.2, 0.9, 1.2)],
		"lights": [_L(0.5, 2.3, 0.6, Color(1.0, 0.8, 0.55), 0.75), _L(-1.4, 2.2, -2.8, Color(0.3, 0.9, 0.85), 0.4)],
		"bed": {"at": Vector3(-1.4, 0, -3.0), "yaw": 0, "w": 1.5, "d": 1.9},
		"fridge": {"at": Vector3(2.5, 0, 2.1), "yaw": 90},
		"dress": [
			_D(Vector3(2.4, 0.45, 1.0), Vector3(0.6, 0.85, 1.6), "cabinet"),
			_D(Vector3(2.35, 0.92, 1.0), Vector3(0.66, 0.05, 1.7), "stone"),
			_D(Vector3(0.4, 2.65, 0.4), Vector3(2.4, 0.05, 0.1), "trim"),
		],
	}


static func _onebed() -> Dictionary:
	return {
		"id": "onebed",
		"name": "Flat 2B",
		"where": "Kite Block",
		"blurb": "A separate bedroom, a living room, and a kitchen you can shut the door on.",
		"district": "mid", "grade": 1.0, "floor": 2, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "mid", "n": 3, "face": "e", "along": 1.5},
		"look": _look("plaster", Color(0.7, 0.74, 0.82), "wood", Color(0.7, 0.58, 0.45), Color(0.45, 0.6, 1.0), Color(0.4, 0.55, 0.9), Color(0.3, 0.32, 0.4)),
		"rooms": [
			{"x": 0.0, "z": 0.5, "w": 5.4, "d": 4.4, "y": 0.0, "h": 2.75},
			{"x": 0.0, "z": -3.3, "w": 3.6, "d": 3.2, "y": 0.0, "h": 2.75},
			{"x": 3.85, "z": 0.9, "w": 2.3, "d": 2.4, "y": 0.0, "h": 2.75},
		],
		"entry": {"room": 0, "side": "s", "along": -1.2},
		"windows": [_W(0, "w", 0.0, 1.8, 0.9, 1.15), _W(1, "n", 0.0, 1.2, 1.0, 0.9)],
		"lights": [
			_L(0, 2.3, 0.6, Color(0.7, 0.8, 1.0), 0.6),
			_L(0, 2.2, -3.2, Color(1.0, 0.6, 0.7), 0.4),
			_L(3.8, 2.2, 0.9, Color(1.0, 0.8, 0.5), 0.45),
		],
		"bed": {"at": Vector3(0, 0, -3.5), "yaw": 0, "w": 1.6, "d": 2.1},
		"fridge": {"at": Vector3(4.5, 0, 1.6), "yaw": 90},
		"dress": [
			_D(Vector3(3.7, 0.45, 0.3), Vector3(1.8, 0.85, 0.55), "cabinet"),
			_D(Vector3(3.7, 0.92, 0.3), Vector3(1.9, 0.05, 0.6), "stone"),
		],
	}


static func _family() -> Dictionary:
	return {
		"id": "family",
		"name": "Hab Court 6",
		"where": "Hab Court",
		"blurb": "Two bedrooms off a living room. Built for more people than it ever held.",
		"district": "mid", "grade": 1.0, "floor": 1, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "mid", "n": 5, "face": "n", "along": -1.0},
		"look": _look("plaster", Color(0.9, 0.82, 0.65), "wood", Color(0.8, 0.65, 0.45), Color(0.4, 0.9, 0.45), Color(0.85, 0.7, 0.4), Color(0.38, 0.34, 0.26)),
		"rooms": [
			{"x": 0.0, "z": 0.0, "w": 6.6, "d": 4.4, "y": 0.0, "h": 2.8},
			{"x": 0.0, "z": 3.45, "w": 3.6, "d": 2.5, "y": 0.0, "h": 2.8},
			{"x": -1.65, "z": -3.85, "w": 3.3, "d": 3.3, "y": 0.0, "h": 2.8},
			{"x": 1.7, "z": -3.75, "w": 3.2, "d": 3.1, "y": 0.0, "h": 2.8},
		],
		"entry": {"room": 0, "side": "w", "along": 0.4},
		"windows": [_W(0, "e", 0.0, 2.0, 0.9, 1.2), _W(2, "n", 0.0, 1.1, 1.0, 0.85), _W(3, "n", 0.2, 1.0, 1.0, 0.85)],
		"lights": [
			_L(0, 2.3, 0.2, Color(1.0, 0.82, 0.55), 0.7),
			_L(0, 2.2, 3.3, Color(0.5, 1.0, 0.6), 0.4),
			_L(-1.6, 2.2, -3.8, Color(1.0, 0.45, 0.6), 0.35),
			_L(1.7, 2.2, -3.7, Color(0.5, 0.7, 1.0), 0.35),
		],
		"bed": {"at": Vector3(-1.65, 0, -4.15), "yaw": 0, "w": 1.5, "d": 2.05},
		"fridge": {"at": Vector3(1.3, 0, 4.2), "yaw": 180},
		"dress": [
			_D(Vector3(-0.8, 0.45, 4.2), Vector3(1.5, 0.85, 0.55), "cabinet"),
			_D(Vector3(-0.8, 0.92, 4.15), Vector3(1.6, 0.05, 0.6), "stone"),
		],
	}


static func _loft() -> Dictionary:
	return {
		"id": "loft",
		"name": "Noodle Loft",
		"where": "Over a shop on Noodle Row",
		"blurb": "A long room above a shuttered counter. The bed is up a ramp, under the pipes.",
		"district": "ward", "grade": 1.4, "floor": 1, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "ward", "n": 4, "face": "e", "along": -2.5},
		"look": _look("plaster", Color(0.72, 0.48, 0.4), "wood", Color(0.65, 0.5, 0.38), Color(1.0, 0.25, 0.6), Color(1.0, 0.4, 0.55), Color(0.36, 0.24, 0.26)),
		"rooms": [
			{"x": 0.0, "z": 0.0, "w": 8.6, "d": 4.6, "y": 0.0, "h": 4.3},
			{"x": 2.4, "z": 0.0, "w": 3.6, "d": 4.6, "y": 2.2, "h": 2.05, "platform": true, "rails": "w"},
		],
		"entry": {"room": 0, "side": "w", "along": 0.0},
		"windows": [_W(0, "s", -1.5, 2.4, 0.7, 1.5), _W(0, "n", 1.2, 1.4, 2.5, 0.7)],
		"lights": [
			_L(-1.5, 3.4, 0, Color(1.0, 0.35, 0.6), 0.7),
			_L(2.4, 3.6, 0, Color(1.0, 0.7, 0.4), 0.5),
			_L(-2.5, 2.0, -1.6, Color(0.3, 0.8, 1.0), 0.35),
		],
		"bed": {"at": Vector3(2.6, 2.2, -0.8), "yaw": 90, "w": 1.5, "d": 2.05},
		"ramp": {"x": -0.6, "z": 1.35, "w": 1.25, "d": 3.5, "y0": 0.05, "y1": 2.2, "axis": "x"},
		"dress": [
			_D(Vector3(0.5, 3.9, -2.1), Vector3(4.5, 0.18, 0.22), "rust"),
			_D(Vector3(0.5, 3.55, -2.05), Vector3(4.2, 0.12, 0.12), "metal"),
			_D(Vector3(-3.6, 3.6, 0), Vector3(0.1, 0.08, 3.2), "trim"),
			_D(Vector3(2.4, 3.9, 0), Vector3(2.4, 0.06, 0.08), "trim"),
		],
	}


static func _dock() -> Dictionary:
	return {
		"id": "dock",
		"name": "Drydock Bay 3",
		"where": "The docks",
		"blurb": "A shed that someone panelled and called a home. The office is up the stair.",
		"district": "dock", "grade": 1.1, "floor": 0, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "dock", "n": 0, "face": "s", "along": 2.0},
		"look": _look("concrete", Color(0.7, 0.68, 0.64), "concrete", Color(0.55, 0.5, 0.45), Color(1.0, 0.65, 0.2), Color(0.9, 0.6, 0.3), Color(0.32, 0.3, 0.28)),
		"rooms": [
			{"x": 0.0, "z": 0.0, "w": 10.0, "d": 8.0, "y": 0.0, "h": 4.6},
			{"x": 2.8, "z": -2.1, "w": 3.8, "d": 3.2, "y": 2.25, "h": 2.25, "platform": true, "rails": "ws"},
		],
		"entry": {"room": 0, "side": "s", "along": -2.5},
		"windows": [
			_W(0, "n", -2.2, 2.2, 2.7, 0.7), _W(0, "n", 1.6, 2.0, 2.7, 0.7),
			_W(0, "s", 2.0, 2.0, 2.7, 0.7),
		],
		"lights": [
			_L(-2, 3.6, 1, Color(1.0, 0.7, 0.35), 0.8),
			_L(2.8, 3.8, -2.1, Color(0.4, 0.8, 1.0), 0.45),
			_L(-3.5, 2.4, -2.5, Color(1.0, 0.4, 0.2), 0.4),
		],
		"bed": {"at": Vector3(3.2, 2.25, -2.5), "yaw": 0, "w": 1.5, "d": 2.0},
		"fridge": {"at": Vector3(-4.2, 0, 3.2), "yaw": 180},
		"ramp": {"x": -0.75, "z": -2.1, "w": 1.3, "d": 3.7, "y0": 0.05, "y1": 2.25, "axis": "x"},
		"dress": [
			_D(Vector3(-4.3, 2.2, 0), Vector3(0.35, 0.35, 5.5), "rust"),
			_D(Vector3(-3.6, 3.8, -3.6), Vector3(1.4, 0.5, 0.5), "metal"),
			_D(Vector3(4.6, 1.2, 3.4), Vector3(0.5, 2.2, 0.8), "rust"),
			_D(Vector3(0, 4.35, 0), Vector3(6.0, 0.08, 0.1), "trim"),
		],
	}


static func _corp() -> Dictionary:
	return {
		"id": "corp",
		"name": "Keel Suite 18",
		"where": "Keel Corp, mid floors",
		"blurb": "Grey carpet, a glass nook, and a view the brochure calls the harbour.",
		"district": "core", "grade": 0.8, "floor": 12, "view": true,   # price and fee: pricing.gd
		"door": {"zone": "core", "n": 1, "face": "w", "along": 2.0},
		"look": _look("plaster", Color(0.78, 0.8, 0.84), "tile", Color(0.65, 0.68, 0.72), Color(0.35, 0.85, 1.0), Color(0.45, 0.75, 1.0), Color(0.32, 0.34, 0.4)),
		"rooms": [
			{"x": 0.0, "z": 0.4, "w": 7.4, "d": 5.6, "y": 0.0, "h": 2.9},
			{"x": 0.0, "z": -3.4, "w": 3.4, "d": 2.0, "y": 0.0, "h": 2.9},
		],
		"entry": {"room": 0, "side": "s", "along": 1.8},
		"windows": [_W(0, "e", 0.0, 3.2, 0.55, 1.7), _W(0, "w", -0.5, 1.8, 0.7, 1.3)],
		"lights": [_L(0, 2.4, 0.5, Color(0.7, 0.85, 1.0), 0.65), _L(0, 2.3, -3.3, Color(0.4, 0.9, 1.0), 0.4)],
		"bed": {"at": Vector3(2.6, 0, -1.35), "yaw": 0, "w": 1.55, "d": 2.1},   # head to the north wall, clear of the door (18 Dec)
		"fridge": {"at": Vector3(-3.1, 0, 2.5), "yaw": 0},
		"dress": [
			_D(Vector3(0, 0.74, -3.3), Vector3(1.6, 0.06, 0.6), "stone"),
			_D(Vector3(-0.7, 0.36, -3.3), Vector3(0.06, 0.7, 0.55), "metal"),
			_D(Vector3(0.7, 0.36, -3.3), Vector3(0.06, 0.7, 0.55), "metal"),
			_D(Vector3(0, 1.15, -3.55), Vector3(1.0, 0.45, 0.04), "screen"),
			_D(Vector3(0, 2.75, 0.4), Vector3(4.0, 0.04, 0.08), "trim"),
		],
	}


static func _duplex() -> Dictionary:
	return {
		"id": "duplex",
		"name": "Stack 7 Duplex",
		"where": "Stack 7",
		"blurb": "Two floors in the height of one and a half. The bed looks down on the kitchen.",
		"district": "mid", "grade": 1.6, "floor": 7, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "mid", "n": 8, "face": "w", "along": -2.0},
		"look": _look("plaster", Color(0.55, 0.5, 0.62), "wood_dark", Color(0.8, 0.7, 0.6), Color(0.6, 0.4, 1.0), Color(0.55, 0.4, 0.85), Color(0.28, 0.24, 0.36)),
		"rooms": [
			{"x": 0.0, "z": 0.2, "w": 7.4, "d": 8.2, "y": 0.0, "h": 5.3},
			{"x": -4.85, "z": 2.4, "w": 2.3, "d": 2.8, "y": 0.0, "h": 2.7},
			{"x": 0.0, "z": -1.85, "w": 7.4, "d": 4.1, "y": 2.6, "h": 2.65, "platform": true, "rails": "s"},
		],
		"entry": {"room": 0, "side": "s", "along": 1.5},
		"windows": [_W(0, "e", -1.0, 2.2, 0.8, 1.3), _W(0, "n", 0.0, 2.4, 3.3, 1.0)],
		"lights": [
			_L(0, 4.4, 1.5, Color(0.65, 0.5, 1.0), 0.7),
			_L(0, 4.2, -1.8, Color(1.0, 0.7, 0.45), 0.5),
			_L(-4.8, 2.2, 2.4, Color(0.4, 0.9, 0.8), 0.35),
		],
		"bed": {"at": Vector3(-1.6, 2.6, -2.6), "yaw": 0, "w": 1.6, "d": 2.1},
		"fridge": {"at": Vector3(-5.4, 0, 3.2), "yaw": 270},
		"ramp": {"x": 2.7, "z": 1.55, "w": 1.3, "d": 3.7, "y0": 2.6, "y1": 0.05, "axis": "z"},
		"dress": [
			_D(Vector3(-4.7, 0.45, 1.6), Vector3(1.8, 0.85, 0.55), "cabinet"),
			_D(Vector3(0, 5.05, -1.8), Vector3(4.0, 0.05, 0.08), "trim"),
			_D(Vector3(-2.5, 4.6, 2.5), Vector3(0.2, 0.2, 1.5), "metal"),
		],
	}


static func _highrise() -> Dictionary:
	return {
		"id": "highrise",
		"name": "Residence 40",
		"where": "A tower off the Spire",
		"blurb": "One glass wall, a stone floor, and enough empty floor to hear yourself.",
		"district": "core", "grade": 1.1, "floor": 40, "view": true,   # price and fee: pricing.gd
		"vista": "crown",   # pinned: the view it had when it cost 7800 (build.gd vista_of reads the price otherwise)
		"door": {"zone": "core", "n": 3, "face": "s", "along": -3.0},
		"look": _look("plaster", Color(0.88, 0.88, 0.9), "stone", Color(0.85, 0.84, 0.8), Color(0.95, 0.8, 0.4), Color(0.7, 0.75, 0.95), Color(0.4, 0.4, 0.44)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 9.6, "d": 7.8, "y": 0.0, "h": 3.35}],
		"entry": {"room": 0, "side": "s", "along": -2.4},
		"windows": [   # 5 Dec: taller glass (was 0.4 to 2.6 m) for the real view
			_W(0, "e", -2.2, 2.2, 0.25, 2.7),
			_W(0, "e", 0.4, 2.2, 0.25, 2.7),
			_W(0, "e", 2.8, 1.6, 0.25, 2.7),
		],
		"lights": [
			_L(-1.5, 2.8, 0, Color(1.0, 0.9, 0.7), 0.6),
			_L(2.5, 2.6, -2, Color(0.95, 0.75, 0.4), 0.45),
			_L(-3, 2.4, 2.5, Color(0.5, 0.75, 1.0), 0.4),
		],
		"bed": {"at": Vector3(-3.2, 0, -2.4), "yaw": 0, "w": 1.8, "d": 2.15},
		"fridge": {"at": Vector3(4.0, 0, 3.1), "yaw": 180},
		"dress": [
			_D(Vector3(2.2, 0.5, 2.6), Vector3(2.2, 1.0, 0.55), "cabinet"),
			_D(Vector3(2.2, 1.04, 2.6), Vector3(2.4, 0.06, 0.7), "stone"),
			_D(Vector3(0, 3.15, -3.7), Vector3(4.5, 0.06, 0.08), "trim"),
			_D(Vector3(-4.6, 1.8, 0.5), Vector3(0.04, 0.9, 2.2), "trim"),
		],
	}


static func _skyhold() -> Dictionary:
	return {
		"id": "skyhold",
		"name": "Skyhold",
		"where": "The Crown deck",
		"blurb": "Pool, balcony, and a pad for whatever you fly. The lease on the Harbour penthouse is a different bill.",
		"district": "deck", "grade": 1.0, "floor": 0, "view": true,   # price and fee: pricing.gd
		"door": {"kind": "deck"},
		"look": _look("plaster", Color(0.4, 0.38, 0.48), "stone", Color(0.7, 0.68, 0.74), Color(1.0, 0.25, 0.7), Color(0.85, 0.4, 0.7), Color(0.3, 0.24, 0.36)),
		"rooms": [
			{"x": -1.2, "z": 0.0, "w": 8.2, "d": 7.2, "y": 0.0, "h": 3.5, "join": "e"},
			{"x": 4.9, "z": 0.0, "w": 4.0, "d": 7.2, "y": 0.0, "h": 3.2, "open": true, "join": "we"},
			{"x": 9.6, "z": 0.0, "w": 5.4, "d": 6.2, "y": 0.0, "h": 1.2, "open": true, "join": "w"},
		],
		"entry": {"room": 0, "side": "s", "along": -2.0},
		"windows": [_W(0, "n", 0.0, 3.0, 0.6, 2.0), _W(0, "w", 0.0, 2.2, 0.7, 1.6)],
		"lights": [
			_L(-1.5, 2.8, 0, Color(1.0, 0.35, 0.7), 0.7),
			_L(-2.5, 2.2, -2.2, Color(0.3, 0.85, 1.0), 0.45),
			_L(4.9, 2.0, 0, Color(0.4, 0.9, 1.0), 0.55),
			_L(9.6, 1.4, 0, Color(1.0, 0.7, 0.3), 0.6),
		],
		"bed": {"at": Vector3(-3.4, 0, -2.0), "yaw": 0, "w": 1.9, "d": 2.2},
		"fridge": {"at": Vector3(-4.4, 0, 2.6), "yaw": 270},
		"pool": {"x": -0.6, "z": 1.3, "w": 3.0, "d": 2.0},
		"dress": [
			_D(Vector3(-3.6, 0.5, 2.4), Vector3(1.4, 1.0, 0.55), "cabinet"),
			_D(Vector3(-3.6, 1.05, 2.4), Vector3(1.55, 0.06, 0.7), "stone"),
			_D(Vector3(9.6, 0.04, 0), Vector3(4.6, 0.04, 5.4), "metal"),
			_D(Vector3(9.6, 0.06, -2.5), Vector3(4.4, 0.04, 0.1), "trim"),
			_D(Vector3(9.6, 0.06, 2.5), Vector3(4.4, 0.04, 0.1), "trim"),
			_D(Vector3(12.1, 0.06, 0), Vector3(0.1, 0.04, 5.2), "glow_amber"),
			_D(Vector3(-1.2, 3.3, -3.4), Vector3(5.0, 0.06, 0.08), "trim"),
		],
	}


static func _den() -> Dictionary:
	return {
		"id": "den",
		"name": "Node 0",
		"where": "The Heights shore",
		"blurb": "No windows. The light is whatever the racks throw on the wall.",
		"district": "shore", "grade": 1.0, "floor": 0, "view": false,   # price and fee: pricing.gd
		"door": {"kind": "heights"},
		"look": _look("dark", Color(0.8, 0.85, 0.8), "dark", Color(0.6, 0.65, 0.6), Color(0.3, 1.0, 0.45), Color(0.2, 0.5, 0.3), Color(0.16, 0.22, 0.18)),
		"rooms": [
			{"x": 0.0, "z": 0.3, "w": 5.6, "d": 4.4, "y": 0.0, "h": 2.5},
			{"x": 0.0, "z": -2.7, "w": 2.4, "d": 1.6, "y": 0.0, "h": 2.5},
		],
		"entry": {"room": 0, "side": "s", "along": 1.4},
		"windows": [],
		"lights": [_L(1.2, 1.8, 0.2, Color(0.3, 1.0, 0.45), 0.65), _L(-1.6, 1.5, -0.8, Color(0.2, 0.8, 0.5), 0.35)],
		"bed": {"at": Vector3(-1.5, 0, 1.4), "yaw": 180, "w": 1.3, "d": 2.0},
		"dress": [
			_D(Vector3(2.15, 1.0, -0.4), Vector3(0.6, 1.9, 0.55), "dark"),
			_D(Vector3(2.15, 0.5, -0.1), Vector3(0.4, 0.1, 0.04), "trim"),
			_D(Vector3(2.15, 0.9, -0.1), Vector3(0.4, 0.08, 0.04), "glow_green"),
			_D(Vector3(2.15, 1.35, -0.1), Vector3(0.4, 0.08, 0.04), "glow_cyan"),
			_D(Vector3(0, 2.35, 0.3), Vector3(3.5, 0.05, 0.08), "trim"),
			_D(Vector3(-0.4, 2.15, -1.9), Vector3(2.2, 0.12, 0.16), "rust"),
		],
	}


static func _vat() -> Dictionary:
	return {
		"id": "vat",
		"name": "Vat House",
		"where": "A glasshouse in the mid blocks",
		"blurb": "Grow lights, troughs, and a ceiling that pretends to be weather.",
		"district": "mid", "grade": 1.4, "floor": 0, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "mid", "n": 11, "face": "n", "along": 2.0},
		"look": _look("plaster", Color(0.75, 0.82, 0.74), "tile", Color(0.6, 0.65, 0.6), Color(0.45, 1.0, 0.55), Color(0.4, 0.75, 0.5), Color(0.26, 0.34, 0.28)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 6.8, "d": 7.4, "y": 0.0, "h": 3.5}],
		"entry": {"room": 0, "side": "s", "along": 0.0},
		"windows": [_W(0, "n", -1.4, 1.6, 1.3, 1.2), _W(0, "n", 1.4, 1.6, 1.3, 1.2), _W(0, "e", 0.0, 2.0, 1.2, 1.3)],
		"lights": [
			_L(-1.5, 3.0, -1, Color(0.45, 1.0, 0.55), 0.7),
			_L(1.5, 3.0, 1, Color(0.5, 0.9, 0.7), 0.55),
			_L(0, 2.4, 2.4, Color(0.3, 0.8, 1.0), 0.35),
		],
		"bed": {"at": Vector3(-2.1, 0, -2.4), "yaw": 0, "w": 1.45, "d": 2.0},
		"fridge": {"at": Vector3(2.6, 0, 3.0), "yaw": 180},
		"dress": [
			_D(Vector3(-1.6, 3.25, -1.2), Vector3(1.4, 0.08, 1.4), "glow_green"),
			_D(Vector3(1.5, 3.25, 0.8), Vector3(1.6, 0.08, 1.2), "glow_green"),
			_D(Vector3(0, 3.25, -2.6), Vector3(1.2, 0.08, 0.8), "glow_cyan"),
			_D(Vector3(1.6, 0.35, -1.2), Vector3(1.8, 0.4, 0.55), "plastic"),
			_D(Vector3(1.6, 0.6, -1.2), Vector3(1.6, 0.12, 0.4), "plant"),
			_D(Vector3(-1.8, 0.35, 1.4), Vector3(1.6, 0.4, 0.55), "plastic"),
			_D(Vector3(-1.8, 0.6, 1.4), Vector3(1.4, 0.12, 0.4), "glow_green"),
		],
	}


static func _squat() -> Dictionary:
	return {
		"id": "squat",
		"name": "The Squat",
		"where": "An empty lot behind Tallow Ward",
		"blurb": "The lock is gone and the stain is not. Someone lived here last week.",
		"district": "ward", "grade": 0.2, "floor": 0, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "ward", "n": 8, "face": "n", "along": 2.0},
		"look": _look("concrete", Color(0.55, 0.5, 0.46), "concrete", Color(0.4, 0.36, 0.32), Color(0.4, 1.0, 0.35), Color(0.35, 0.4, 0.3), Color(0.2, 0.2, 0.18)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 5.2, "d": 4.6, "y": 0.0, "h": 2.45}],
		"entry": {"room": 0, "side": "s", "along": 1.2},
		"windows": [_W(0, "e", 0.4, 0.7, 1.3, 0.45)],
		"lights": [_L(-1.2, 2.0, 0.4, Color(0.5, 1.0, 0.4), 0.35), _L(1.0, 1.6, -1.2, Color(1.0, 0.45, 0.2), 0.25)],
		"bed": {"at": Vector3(-1.2, 0, -1.2), "yaw": 10, "w": 1.2, "d": 1.9},
		"dress": [
			_D(Vector3(1.6, 1.3, -1.8), Vector3(0.9, 0.5, 0.08), "rust"),
			_D(Vector3(0, 2.3, 0), Vector3(2.4, 0.06, 0.08), "trim"),
		],
	}


static func _hostel() -> Dictionary:
	return {
		"id": "hostel",
		"name": "Bunk 7",
		"where": "Capsule hostel, Stack House",
		"blurb": "Three bunks, one locker, and a rule about shoes. The rent is the point.",
		"district": "ward", "grade": 0.3, "floor": 1, "view": false,   # price and fee: pricing.gd
		"door": {"zone": "ward", "n": 9, "face": "e", "along": -1.5},
		"look": _look("plaster", Color(0.7, 0.68, 0.62), "tile", Color(0.6, 0.58, 0.52), Color(0.3, 0.85, 1.0), Color(0.4, 0.55, 0.7), Color(0.28, 0.28, 0.26)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 8.2, "d": 3.4, "y": 0.0, "h": 2.55}],
		"entry": {"room": 0, "side": "s", "along": 2.4},
		"windows": [_W(0, "n", -2.0, 0.8, 1.2, 0.5), _W(0, "n", 1.6, 0.8, 1.2, 0.5)],
		"lights": [_L(-2, 2.1, 0, Color(0.6, 0.85, 1.0), 0.4), _L(2, 2.1, 0, Color(1.0, 0.75, 0.4), 0.35)],
		"bed": {"at": Vector3(3.6, 0, -0.65), "yaw": 0, "w": 0.9, "d": 1.9},   # in the far corner, clear of the door (18 Dec)
		"dress": [_D(Vector3(0, 2.4, -1.55), Vector3(6.0, 0.05, 0.06), "trim")],
	}


static func _houseboat() -> Dictionary:
	return {
		"id": "houseboat",
		"name": "Berth 12",
		"where": "A houseboat on the docks",
		"blurb": "Narrow as a corridor, with a deck that is mostly rope and a lantern.",
		"district": "dock", "grade": 3.2, "floor": 0, "view": true,   # price and fee: pricing.gd
		# n 32: block (0, -5) on the north docks, the door on its waterfront face (road audit round 2: n 2 fell on a
		# west docks block the waterfront and a boulevard squeeze to 5 m wide, with no wall beside the door for its garage).
		"door": {"zone": "dock", "n": 32, "face": "n", "along": -2.0},
		"look": _look("wood", Color(0.75, 0.62, 0.45), "wood_dark", Color(0.7, 0.55, 0.4), Color(1.0, 0.65, 0.25), Color(0.85, 0.55, 0.3), Color(0.32, 0.26, 0.2)),
		"rooms": [
			{"x": -0.8, "z": 0.0, "w": 6.4, "d": 3.2, "y": 0.0, "h": 2.35, "join": "e"},
			{"x": 3.6, "z": 0.0, "w": 2.4, "d": 3.2, "y": 0.0, "h": 2.2, "open": true, "join": "w"},
		],
		"entry": {"room": 0, "side": "w", "along": 0.0},
		"windows": [_W(0, "n", 0.0, 1.6, 0.9, 0.7), _W(0, "s", -0.6, 1.4, 0.9, 0.7)],
		"lights": [_L(-1.5, 1.9, 0, Color(1.0, 0.7, 0.35), 0.55), _L(3.2, 1.5, 0, Color(1.0, 0.55, 0.2), 0.4)],
		"bed": {"at": Vector3(-1.6, 0, 0.92), "yaw": 90, "w": 1.3, "d": 1.9},   # under the south window, clear of the door (18 Dec)
		"dress": [
			_D(Vector3(-0.8, 2.2, 0), Vector3(4.0, 0.05, 0.06), "trim"),
		],
	}


static func _villa() -> Dictionary:
	return {
		"id": "villa",
		"name": "Cliff Villa",
		"where": "Above the Heights shore",
		"blurb": "Stone, a long window, and a balcony that pretends the drop is a view.",
		"district": "cliff", "grade": 1.3, "floor": 0, "view": true,   # price and fee: pricing.gd
		"door": {"kind": "heights", "n": 1},
		"look": _look("plaster", Color(0.82, 0.78, 0.7), "stone", Color(0.75, 0.72, 0.66), Color(1.0, 0.72, 0.35), Color(0.7, 0.55, 0.4), Color(0.36, 0.32, 0.28)),
		"rooms": [
			{"x": -0.8, "z": 0.0, "w": 8.0, "d": 6.2, "y": 0.0, "h": 3.2, "join": "e"},
			{"x": 4.8, "z": 0.0, "w": 3.2, "d": 6.2, "y": 0.0, "h": 2.6, "open": true, "join": "w"},
		],
		"entry": {"room": 0, "side": "s", "along": -1.6},
		"windows": [_W(0, "n", 0.0, 3.2, 0.7, 1.6), _W(0, "w", 0.0, 1.6, 0.8, 1.3)],
		"lights": [
			_L(-1.5, 2.6, 0.4, Color(1.0, 0.82, 0.55), 0.6),
			_L(1.2, 2.4, -1.6, Color(1.0, 0.6, 0.3), 0.4),
			_L(4.8, 1.8, 0, Color(0.5, 0.8, 1.0), 0.35),
		],
		"bed": {"at": Vector3(-3.2, 0, -1.6), "yaw": 0, "w": 1.8, "d": 2.15},
		"fridge": {"at": Vector3(-3.4, 0, 2.0), "yaw": 270},
		"dress": [_D(Vector3(-0.8, 3.05, -2.9), Vector3(4.5, 0.05, 0.08), "trim")],
	}


static func _mansion() -> Dictionary:
	return {
		"id": "mansion",
		"name": "Executive Sky",
		"where": "Above the Crown deck",
		"blurb": "A whole floor bought to be empty, then filled with things that glow on purpose.",
		"district": "deck", "grade": 1.2, "floor": 12, "view": true,   # price and fee: pricing.gd
		"door": {"kind": "deck"},
		"look": _look("plaster", Color(0.45, 0.42, 0.55), "stone", Color(0.72, 0.7, 0.78), Color(0.75, 0.45, 1.0), Color(0.55, 0.4, 0.9), Color(0.28, 0.24, 0.36)),
		"rooms": [{"x": 0.0, "z": 0.0, "w": 11.0, "d": 8.4, "y": 0.0, "h": 3.8}],
		"entry": {"room": 0, "side": "s", "along": -3.0},
		"windows": [   # 5 Dec: taller glass (was 0.5 to 2.9 m) for the real view
			_W(0, "e", -2.4, 2.4, 0.3, 3.0),
			_W(0, "e", 1.2, 2.2, 0.3, 3.0),
			_W(0, "n", 0.0, 3.4, 0.3, 3.0),
		],
		"lights": [
			_L(-2, 3.0, 0.5, Color(0.7, 0.5, 1.0), 0.65),
			_L(2.5, 2.8, -1.5, Color(0.4, 0.85, 1.0), 0.5),
			_L(0, 2.6, 2.4, Color(1.0, 0.7, 0.4), 0.4),
		],
		"bed": {"at": Vector3(-3.6, 0, -2.4), "yaw": 0, "w": 2.0, "d": 2.2},
		"fridge": {"at": Vector3(4.4, 0, 3.2), "yaw": 180},
		"pool": {"x": 2.2, "z": 1.6, "w": 3.4, "d": 2.2},
		"dress": [
			_D(Vector3(0, 3.55, -4.0), Vector3(6.0, 0.06, 0.08), "trim"),
			_D(Vector3(-5.3, 1.8, 0), Vector3(0.05, 1.2, 2.4), "trim"),
		],
	}


# --- Kiln Stack and the Saltflats (2 Dec 2026). Each reuses the floor plan of an older home whose fit-out and show
# dressing are proven to fit (fitout.gd and dressing.gd follow the same spans), with its own look, lights and door.
# The doors name a district kind (homes.gd `_wall_door`): "kiln_sump", "kiln_mid", "kiln_sky" with `at` a Kiln local
# (u, v) to stand near, or "flats" with `at` a world (x, z) on the Saltflats.

static func _sump_room() -> Dictionary:
	var spec := _unit()
	spec["id"] = "sumproom"
	spec["name"] = "Room 3, Ash Row"
	spec["where"] = "A tenement in the Kiln Sump"
	spec["blurb"] = "One room under the deck. The window looks at a column, and the column drips."
	spec["district"] = "kiln_sump"
	spec["grade"] = 0.6
	spec["floor"] = 1
	spec["view"] = false
	spec["vista"] = "street"
	spec["door"] = {"kind": "kiln_sump", "at": Vector2(30.0, -30.0)}
	spec["look"] = _look("concrete", Color(0.66, 0.6, 0.54), "wood", Color(0.6, 0.48, 0.38), Color(1.0, 0.6, 0.18), Color(0.85, 0.5, 0.25), Color(0.3, 0.25, 0.22))
	spec["lights"] = [_L(-0.8, 2.2, 0.2, Color(1.0, 0.66, 0.36), 0.6), _L(1.4, 1.8, -1.6, Color(1.0, 0.3, 0.16), 0.35)]
	return spec


static func _mid_flat() -> Dictionary:
	var spec := _onebed()
	spec["id"] = "midflat"
	spec["name"] = "Flat 14-6"
	spec["where"] = "A Midline block, sixth floor"
	spec["blurb"] = "Three rooms over the deck street. Clean tile, cold light, a lift that mostly works."
	spec["district"] = "kiln_mid"
	spec["grade"] = 1.0
	spec["floor"] = 6
	spec["view"] = false
	spec["vista"] = "crown"
	spec["door"] = {"kind": "kiln_mid", "at": Vector2(60.0, -40.0)}
	spec["look"] = _look("plaster", Color(0.8, 0.84, 0.86), "tile", Color(0.7, 0.72, 0.74), Color(0.3, 0.9, 0.95), Color(0.5, 0.8, 0.9), Color(0.3, 0.34, 0.38))
	spec["lights"] = [
		_L(0, 2.3, 0.6, Color(0.85, 0.95, 1.0), 0.6),
		_L(0, 2.2, -3.2, Color(0.4, 0.9, 0.95), 0.4),
		_L(3.8, 2.2, 0.9, Color(0.9, 0.95, 1.0), 0.45),
	]
	return spec


static func _sky_glass() -> Dictionary:
	var spec := _highrise()
	spec["id"] = "skyglass"
	spec["name"] = "Glasshouse 31"
	spec["where"] = "A glass tower on the Kiln Skyline"
	spec["blurb"] = "Two walls of glass above the smog line. The Sump is a rumour from up here."
	spec["district"] = "kiln_sky"
	spec["grade"] = 1.0
	spec["floor"] = 12
	spec["view"] = true
	spec["vista"] = "sky"
	spec["door"] = {"kind": "kiln_sky", "at": Vector2(70.0, 20.0)}
	spec["look"] = _look("plaster", Color(0.9, 0.9, 0.92), "stone", Color(0.8, 0.8, 0.78), Color(1.0, 0.85, 0.55), Color(0.75, 0.8, 0.95), Color(0.42, 0.42, 0.46))
	spec["windows"] = [   # 5 Dec: taller glass (was 0.4 to 2.6 m) for the real view
		_W(0, "e", -2.2, 2.2, 0.25, 2.7),
		_W(0, "e", 0.4, 2.2, 0.25, 2.7),
		_W(0, "e", 2.8, 1.6, 0.25, 2.7),
		_W(0, "n", 1.6, 2.4, 0.25, 2.7),
	]
	spec["lights"] = [
		_L(-1.5, 2.8, 0, Color(1.0, 0.92, 0.78), 0.6),
		_L(2.5, 2.6, -2, Color(1.0, 0.8, 0.5), 0.45),
		_L(-3, 2.4, 2.5, Color(0.85, 0.9, 1.0), 0.4),
	]
	return spec


static func _shed_loft() -> Dictionary:
	var spec := _dock()
	spec["id"] = "shedloft"
	spec["name"] = "Shed 9 Loft"
	spec["where"] = "A shed on the Saltflats"
	spec["blurb"] = "A cold shed with a bed in the old office. Trucks at four, gulls at five."
	spec["district"] = "flats"
	spec["grade"] = 0.7
	spec["floor"] = 0
	spec["view"] = false
	spec["vista"] = "dock"
	spec["door"] = {"kind": "flats", "at": Vector2(520.0, 240.0)}
	spec["look"] = _look("concrete", Color(0.66, 0.66, 0.62), "concrete", Color(0.5, 0.5, 0.46), Color(1.0, 0.82, 0.2), Color(0.95, 0.7, 0.3), Color(0.3, 0.3, 0.27))
	spec["lights"] = [
		_L(-2, 3.6, 1, Color(1.0, 0.75, 0.4), 0.8),
		_L(2.8, 3.8, -2.1, Color(0.9, 0.92, 0.85), 0.45),
		_L(-3.5, 2.4, -2.5, Color(1.0, 0.8, 0.2), 0.4),
	]
	return spec


static func _workshop() -> Dictionary:
	var spec := _loft()
	spec["id"] = "workshop"
	spec["name"] = "Over the Works"
	spec["where"] = "Quarters over a workshop, Saltflats"
	spec["blurb"] = "A long room above a lathe nobody runs at night. The bed is up the stair, by the warm pipe."
	spec["district"] = "flats"
	spec["grade"] = 0.7
	spec["floor"] = 1
	spec["view"] = false
	spec["vista"] = "dock"
	spec["door"] = {"kind": "flats", "at": Vector2(650.0, 250.0)}
	spec["look"] = _look("plaster", Color(0.62, 0.56, 0.5), "wood", Color(0.6, 0.5, 0.4), Color(1.0, 0.78, 0.25), Color(0.9, 0.65, 0.3), Color(0.32, 0.28, 0.24))
	spec["lights"] = [
		_L(-1.5, 3.4, 0, Color(1.0, 0.7, 0.35), 0.7),
		_L(2.4, 3.6, 0, Color(1.0, 0.82, 0.5), 0.5),
		_L(-2.5, 2.0, -1.6, Color(1.0, 0.85, 0.25), 0.35),
	]
	return spec


# --- The tower penthouses (5 Dec 2026, branch interiors-view). The glass runs floor to ceiling on two or three sides and
# the view is the real city from the tower's top (window_view.gd: `view_at` is where the home's own origin stands in
# the city, `view_yaw` turns it). The door is a lobby in the tower's foot: kind "tower", `at` the tower's centre (world
# x, z), `y` the level of the street or deck round it, `tall` how high the roof over the wall must be (proves it is
# that tower), found by homes.gd `_tower_wall`.

static func _spire_apex() -> Dictionary:
	return {
		"id": "spireapex",
		"name": "Apex 62",
		"where": "The Spire, sixty-second floor",
		"blurb": "The narrow floors near the needle. Three walls of glass, a terrace in the wind, and the whole island under it.",
		"district": "spire", "grade": 1.0, "floor": 62, "view": true,   # price and fee: pricing.gd
		"view_at": Vector3(127.5, 200.0, 126.0), "view_yaw": 0.0,   # north over the Crown towers to Kiln Stack (south is mostly sea)
		"door": {"kind": "tower", "at": Vector2(126.0, 126.0), "y": 12.0, "tall": 50.0},
		"look": _look("plaster", Color(0.86, 0.86, 0.9), "stone", Color(0.2, 0.2, 0.23), Color(0.95, 0.8, 0.45), Color(0.6, 0.7, 1.0), Color(0.36, 0.36, 0.42)),
		"rooms": [
			{"x": -1.5, "z": 0.0, "w": 12.0, "d": 9.0, "y": 0.0, "h": 4.2, "join": "e"},
			{"x": 6.0, "z": 0.0, "w": 3.0, "d": 9.0, "y": 0.0, "h": 3.0, "open": true, "join": "w"},
		],
		"entry": {"room": 0, "side": "s", "along": -4.6},
		"windows": [
			_W(0, "n", 0.0, 11.3, 0.1, 3.85),
			_W(0, "w", 0.0, 8.3, 0.1, 3.85),
			_W(0, "s", 3.0, 5.0, 0.1, 3.85),
		],
		"lights": [
			_L(-1.5, 3.6, 0, Color(1.0, 0.9, 0.72), 0.6),
			_L(-5.0, 2.6, -2.6, Color(0.95, 0.75, 0.45), 0.45),
			_L(-3.6, 2.8, 3.2, Color(1.0, 0.85, 0.6), 0.4),
			_L(2.4, 2.8, -2.0, Color(0.5, 0.7, 1.0), 0.35),
			_L(6.0, 2.2, 0, Color(0.6, 0.85, 1.0), 0.4),
		],
		"bed": {"at": Vector3(-5.0, 0, -3.0), "yaw": 0, "w": 2.0, "d": 2.2},
		"fridge": {"at": Vector3(-1.7, 0, 4.1), "yaw": 180},
		"dress": [],
	}


static func _tide_crown() -> Dictionary:
	return {
		"id": "tidecrown",
		"name": "Tidecrown 33",
		"where": "A Crown tower over the seawall",
		"blurb": "The top floor of the tower at the Crown's sea edge. Glass east and west, and a terrace that hangs over the harbour.",
		"district": "deck", "grade": 1.1, "floor": 33, "view": true,   # price and fee: pricing.gd
		"view_at": Vector3(160.0, 105.5, 183.0), "view_yaw": 0.0,
		"door": {"kind": "tower", "at": Vector2(160.0, 185.0), "y": 0.0, "tall": 60.0},
		"look": _look("plaster", Color(0.5, 0.52, 0.58), "stone", Color(0.74, 0.74, 0.76), Color(0.3, 0.85, 1.0), Color(0.45, 0.7, 0.9), Color(0.3, 0.32, 0.38)),
		"rooms": [
			{"x": 0.0, "z": -0.8, "w": 10.6, "d": 7.6, "y": 0.0, "h": 3.7, "join": "s"},
			{"x": 0.0, "z": 4.6, "w": 10.6, "d": 3.2, "y": 0.0, "h": 3.0, "open": true, "join": "n"},
		],
		"entry": {"room": 0, "side": "n", "along": 2.6},
		"windows": [
			_W(0, "e", 0.0, 7.0, 0.1, 3.35),
			_W(0, "w", 0.0, 7.0, 0.1, 3.35),
			_W(0, "n", -2.2, 4.4, 0.6, 2.6),
		],
		"lights": [
			_L(0, 3.2, -0.8, Color(0.85, 0.95, 1.0), 0.6),
			_L(-3.4, 2.6, -2.8, Color(0.4, 0.85, 1.0), 0.45),
			_L(3.4, 2.4, 1.2, Color(1.0, 0.8, 0.5), 0.4),
			_L(0, 2.2, 4.6, Color(0.5, 0.8, 1.0), 0.4),
		],
		"bed": {"at": Vector3(-3.6, 0, -2.6), "yaw": 0, "w": 1.9, "d": 2.2},
		"fridge": {"at": Vector3(4.5, 0, -4.2), "yaw": 0},
		"dress": [],
	}


static func _kiln_crown() -> Dictionary:
	return {
		"id": "kilncrown",
		"name": "Skyline 54",
		"where": "The tallest tower on the Kiln Skyline",
		"blurb": "A glass corner floor at the top of Kiln Stack, above three decks of everyone else. The island glows to the south.",
		"district": "kiln_sky", "grade": 1.1, "floor": 54, "view": true,   # price and fee: pricing.gd
		"view_at": Vector3(156.0, 172.0, -523.0), "view_yaw": 180.0,   # the south glass just outside the tower's face (z about -520)
		"door": {"kind": "tower", "at": Vector2(156.0, -530.0), "y": 30.0, "tall": 100.0},
		"look": _look("plaster", Color(0.92, 0.9, 0.86), "wood_dark", Color(0.6, 0.5, 0.42), Color(1.0, 0.7, 0.35), Color(0.9, 0.7, 0.5), Color(0.38, 0.34, 0.3)),
		"rooms": [
			{"x": -2.5, "z": 0.0, "w": 9.0, "d": 8.0, "y": 0.0, "h": 3.8, "join": "e"},
			{"x": 4.5, "z": 0.0, "w": 5.0, "d": 8.0, "y": 0.0, "h": 3.4, "join": "w"},
		],
		"entry": {"room": 0, "side": "s", "along": -3.4},
		"windows": [
			_W(0, "n", 0.0, 8.3, 0.1, 3.45),
			_W(0, "w", 0.0, 7.3, 0.1, 3.45),
			_W(1, "n", 0.0, 4.3, 0.1, 3.05),
			_W(1, "e", 0.0, 7.3, 0.1, 3.05),
			_W(0, "s", 2.0, 3.6, 0.6, 2.6),
		],
		"lights": [
			_L(-2.5, 3.2, 0, Color(1.0, 0.82, 0.6), 0.6),
			_L(-5.0, 2.4, 2.6, Color(1.0, 0.7, 0.4), 0.4),
			_L(4.5, 2.8, 0, Color(1.0, 0.85, 0.65), 0.5),
			_L(0.5, 2.6, -2.6, Color(0.6, 0.75, 1.0), 0.3),
		],
		"bed": {"at": Vector3(4.6, 0, -2.4), "yaw": 0, "w": 1.9, "d": 2.2},
		"fridge": {"at": Vector3(6.2, 0, 3.6), "yaw": 180},
		"dress": [],
	}
