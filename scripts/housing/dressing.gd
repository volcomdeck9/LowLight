extends RefCounted
## What a show home is dressed with before anyone buys it. Anchors are placed
## at room-local spots; anything that does not fit is scattered by the housing
## code. Small pieces with `snap` sit on the nearest table or shelf.


static func wants(id: String) -> Array:
	match id:
		"capsule": return _pod()
		"unit4c": return _unit()
		"studio": return _studio()
		"onebed": return _one()
		"family": return _family()
		"loft": return _loft()
		"dock": return _dock()
		"corp": return _corp()
		"duplex": return _duplex()
		"highrise": return _high()
		"skyhold": return _sky()
		"den": return _den()
		"vat": return _vat()
		"squat": return _squat()
		"hostel": return _hostel()
		"houseboat": return _boat()
		"villa": return _villa()
		"mansion": return _mansion()
		_: return []


static func A(room: int, lx: float, lz: float, id: String, yaw := 0.0) -> Dictionary:
	return {"room": room, "lx": lx, "lz": lz, "id": id, "yaw": yaw, "snap": false, "wall": false}


static func S(room: int, lx: float, lz: float, id: String, yaw := 0.0) -> Dictionary:
	return {"room": room, "lx": lx, "lz": lz, "id": id, "yaw": yaw, "snap": true, "wall": false}


static func W(id: String) -> Dictionary:
	return {"id": id, "wall": true, "snap": false, "room": 0, "lx": 0.0, "lz": 0.0, "yaw": 0.0}


static func _pod() -> Array:
	return [
		A(0, 0.45, 1.1, "laundry_pile", 20),
		A(0, -0.4, 0.6, "cable_tangle", -15),
		A(0, 0.35, -0.2, "damp_stain"),
		A(0, -0.35, 1.3, "bucket"),
		S(0, 0.4, 0.2, "noodle_cup"),
		S(0, 0.15, 0.9, "mug_chipped"),
		S(0, -0.2, 1.0, "pill_bottle"),
		S(0, 0.5, 0.4, "ramen_brick"),
		S(0, -0.45, 0.3, "sock"),
		S(0, 0.2, 1.4, "beer_bottle"),
		W("taped_poster"),
		W("neon_bar_short"),
	]


static func _unit() -> Array:
	return [
		A(0, 0.9, 0.4, "sofa_armless", 90),
		A(0, 0.2, 0.5, "crate_table"),
		A(0, 1.3, -0.6, "floor_lamp"),
		A(0, -0.2, 1.6, "laundry_pile", 10),
		S(0, 0.2, 0.5, "mug_chipped"),
		S(0, 0.35, 0.35, "noodle_cup"),
		S(0, 0.05, 0.6, "takeaway_box"),
		S(0, 1.0, -1.2, "book_stack"),
		S(0, -1.2, 0.8, "pot_herb"),
		A(0, -1.3, 1.4, "cable_tangle"),
		W("poster_sky"),
		W("neon_bar"),
	]


static func _studio() -> Array:
	return [
		A(0, 0.8, 0.6, "loveseat", 180),
		A(0, 0.6, -0.4, "coffee_slab"),
		A(0, 2.2, 1.2, "shelf_open"),
		A(0, -1.6, 1.0, "fern_pot"),
		A(0, 1.8, -1.2, "floor_lamp"),
		S(0, 0.6, -0.4, "mug_tall"),
		S(0, 0.85, -0.25, "book_open"),
		S(0, 0.4, -0.55, "holo_frame"),
		S(0, 2.2, 1.2, "book_upright"),
		S(0, 2.15, 1.0, "pot_succulent"),
		S(0, 2.3, 1.35, "game_controller"),
		A(0, -2.0, -0.4, "console_deck"),
		W("poster_circuit"),
	]


static func _one() -> Array:
	return [
		A(0, -0.6, 0.3, "sofa_deep", 180),
		A(0, -0.4, -0.8, "coffee_slab"),
		A(0, 1.6, 0.8, "bookcase"),
		A(0, 1.8, -1.2, "fern_pot"),
		A(1, 0.4, 0.2, "nightstand"),
		S(0, -0.4, -0.8, "mug_tall"),
		S(0, -0.15, -0.7, "magazine"),
		S(0, 1.6, 0.8, "book_upright"),
		S(0, 1.55, 0.55, "photo_frame"),
		S(0, 1.7, 1.05, "pot_succulent"),
		S(1, 0.4, 0.2, "tea_light"),
		A(2, 0.2, -0.2, "kettle"),
		W("poster_face"),
	]


static func _family() -> Array:
	return [
		A(0, -1.2, 0.2, "sofa_deep", 90),
		A(0, 0.4, 0.3, "coffee_slab"),
		A(0, 2.2, -0.4, "bookcase"),
		A(0, 2.4, 1.2, "corner_tree"),
		A(3, 0.4, 0.3, "cushion_square"),
		S(0, 0.4, 0.3, "mug_chipped"),
		S(0, 0.65, 0.15, "snack_bag"),
		S(0, 2.2, -0.4, "book_stack"),
		S(0, 2.15, -0.15, "fig_mascot"),
		S(0, 2.3, -0.65, "photo_cluster"),
		A(2, -0.3, 0.2, "laundry_pile"),
		A(1, 0.2, 0.4, "pot_herb"),
		W("poster_kanji"),
		W("sconce"),
	]


static func _loft() -> Array:
	return [
		A(0, -1.8, 0.2, "sofa_armless", 90),
		A(0, -1.2, -0.8, "crate_table"),
		A(0, -2.6, -1.4, "arcade", 0),
		A(0, 0.4, -1.5, "vinyl_stack"),
		A(0, -3.2, 1.2, "cable_tangle"),
		S(0, -1.2, -0.8, "noodle_cup"),
		S(0, -1.0, -0.65, "beer_bottle"),
		S(0, -1.4, -0.95, "ashtray_tin"),
		S(0, -2.4, 0.6, "vinyl_sleeve"),
		W("poster_circuit"),
		W("neon_zig"),
		W("taped_poster"),
	]


static func _dock() -> Array:
	return [
		A(0, -2.4, 1.2, "workbench", 90),
		A(0, -3.2, -1.0, "locker_bank"),
		A(0, 1.2, 2.2, "crate_stack"),
		A(0, 2.4, 1.4, "bucket"),
		A(0, -1.0, 2.6, "cable_tangle"),
		S(0, -2.4, 1.2, "mug_chipped"),
		S(0, -2.2, 1.45, "loose_drive"),
		S(0, -2.6, 1.0, "spray_can"),
		A(0, 3.2, -0.6, "floor_lamp"),
		W("neon_l"),
		W("taped_poster"),
	]


static func _corp() -> Array:
	return [
		A(0, -2.2, 0.4, "task_chair", 40),
		A(0, 1.6, 0.8, "side_table"),
		A(0, 2.4, -1.4, "fern_pot"),
		A(0, -1.0, 1.8, "filing"),
		S(0, 1.6, 0.8, "mug_tall"),
		S(0, 1.75, 0.65, "notebook"),
		S(1, 0.3, 0.1, "pen_cup"),
		S(0, -0.8, 1.6, "holo_frame"),
		A(0, 0.4, 1.6, "book_stack"),
		W("poster_sky"),
		W("strip_light"),
	]


static func _duplex() -> Array:
	return [
		A(0, -1.6, 1.4, "sofa_deep", 180),
		A(0, -1.4, 0.2, "coffee_glass"),
		A(0, 2.2, 1.6, "bookcase"),
		A(0, 2.6, 2.8, "floor_lamp"),
		A(2, -1.2, 0.2, "nightstand"),
		S(0, -1.4, 0.2, "wine_glass"),
		S(0, -1.15, 0.35, "book_open"),
		S(0, 2.2, 1.6, "book_upright"),
		S(0, 2.15, 1.35, "photo_frame"),
		S(2, -1.2, 0.2, "tea_light"),
		W("poster_face"),
		W("sconce"),
	]


static func _high() -> Array:
	return [
		A(0, -2.4, 1.2, "sofa_deep", 90),
		A(0, -0.6, 1.0, "coffee_glass"),
		A(0, 2.6, -1.6, "aquarium"),
		A(0, 3.2, 1.4, "floor_lamp"),
		A(0, -3.4, 2.2, "statue"),
		S(0, -0.6, 1.0, "wine_glass"),
		S(0, -0.35, 1.15, "wine_bottle"),
		S(0, -0.8, 0.8, "holo_frame_wide"),
		A(0, 1.4, 2.4, "bar_counter", 180),
		S(0, 1.2, 2.4, "tumbler"),
		S(0, 1.6, 2.35, "bottle_row"),
		W("poster_sky"),
		W("neon_bar"),
	]


static func _sky() -> Array:
	return [
		A(0, -2.2, 1.4, "chaise_long", 70),
		A(0, 1.6, 1.2, "coffee_glass"),
		A(0, 2.4, -1.8, "aquarium"),
		A(0, -3.2, 0.4, "statue"),
		A(0, 2.8, 2.2, "floor_lamp"),
		S(0, 1.6, 1.2, "wine_glass"),
		S(0, 1.85, 1.05, "wine_bottle"),
		S(0, 1.4, 1.35, "holo_frame"),
		A(0, -3.6, 2.0, "bar_back"),
		S(0, -3.5, 1.7, "tumbler"),
		A(1, 0.4, 1.2, "slat_bench", 90),
		W("neon_u"),
		W("poster_kanji"),
	]


static func _den() -> Array:
	return [
		A(0, 0.6, 0.4, "gaming_throne", 200),
		A(0, -0.8, -0.2, "crt_stack"),
		A(0, 1.4, 1.2, "cable_tangle"),
		A(0, -1.6, 1.2, "server_rack"),
		S(0, 0.2, 0.6, "synth_flask"),
		S(0, 0.45, 0.35, "pill_bottle"),
		S(0, -0.6, 0.5, "data_chip"),
		S(0, -0.4, 0.7, "chip_stack"),
		A(0, 1.6, -0.4, "pizza_box"),
		W("neon_zig"),
		W("taped_poster"),
	]


static func _vat() -> Array:
	return [
		A(0, -1.6, 0.4, "stool_short"),
		A(0, 1.4, -1.6, "hydro_rack"),
		A(0, -2.0, -2.2, "fern_pot"),
		A(0, 2.2, 1.6, "corner_tree"),
		A(0, 0.4, 1.8, "crate_table"),
		S(0, 0.4, 1.8, "mug_tall"),
		S(0, 0.6, 1.65, "pot_herb"),
		S(0, 0.2, 1.95, "cup_plant"),
		A(0, -0.8, 2.4, "pot_succulent"),
		A(0, 2.0, -0.2, "bucket"),
		W("strip_light"),
	]


static func _squat() -> Array:
	return [
		A(0, 0.6, 0.2, "cot", 15),
		A(0, -1.2, 0.8, "crate_stack"),
		A(0, 1.2, 1.0, "laundry_pile", -20),
		A(0, -0.4, 1.2, "cable_tangle"),
		A(0, 0.8, -0.8, "damp_stain"),
		A(0, -1.4, -0.6, "bucket"),
		S(0, -1.0, 0.6, "noodle_cup"),
		S(0, -1.3, 0.9, "beer_bottle"),
		S(0, 0.4, 0.8, "takeaway_box"),
		S(0, 1.0, 0.4, "spray_can"),
		S(0, -0.2, 1.3, "pill_bottle"),
		W("taped_poster"),
		W("neon_bar_short"),
	]


static func _hostel() -> Array:
	return [
		A(0, -2.4, 0.15, "bunk_bed", 0),
		A(0, 0.2, 0.15, "bunk_bed", 0),
		A(0, 2.4, 0.2, "locker_bank", 90),
		A(0, -1.0, 0.9, "laundry_pile"),
		A(0, 1.2, 0.85, "towel_heap"),
		S(0, -2.2, -0.7, "noodle_cup"),
		S(0, 0.4, -0.6, "mug_chipped"),
		S(0, 2.2, -0.5, "pill_bottle"),
		S(0, 1.0, 0.7, "sock"),
		A(0, 3.2, -0.4, "bucket"),
		W("taped_poster"),
		W("strip_light"),
	]


static func _boat() -> Array:
	return [
		A(0, -1.2, 0.2, "slat_bench", 90),
		A(0, 0.4, 0.15, "crate_table"),
		A(0, 1.8, -0.6, "paper_lantern"),
		A(0, -2.2, 0.7, "vinyl_stack"),
		A(0, 2.2, 0.6, "fern_pot"),
		S(0, 0.4, 0.15, "beer_bottle"),
		S(0, 0.55, 0.0, "ashtray_tin"),
		S(0, 0.25, 0.3, "playing_cards"),
		A(1, 0.2, 0.4, "bucket"),
		W("neon_ring"),
		W("poster_sky"),
	]


static func _villa() -> Array:
	return [
		A(0, -1.8, 0.8, "sofa_deep", 180),
		A(0, -1.6, -0.6, "coffee_glass"),
		A(0, 2.4, -1.4, "aquarium"),
		A(0, 2.8, 1.6, "bonsai"),
		A(0, -3.0, 1.8, "floor_lamp"),
		A(0, 0.2, 2.0, "armchair_club", 160),
		S(0, -1.6, -0.6, "wine_glass"),
		S(0, -1.35, -0.45, "holo_frame"),
		S(0, -1.85, -0.75, "book_open"),
		A(0, -2.8, -1.6, "statue"),
		W("poster_kanji"),
		W("sconce"),
	]


static func _mansion() -> Array:
	return [
		A(0, -2.6, 1.4, "sofa_deep", 90),
		A(0, -0.8, 1.2, "coffee_glass"),
		A(0, 3.2, -2.0, "aquarium"),
		A(0, -4.0, -1.2, "statue"),
		A(0, 3.6, 2.2, "floor_lamp"),
		A(0, 1.2, 2.6, "chaise_long", -20),
		A(0, -3.4, 2.4, "bar_back"),
		S(0, -0.8, 1.2, "wine_glass"),
		S(0, -0.55, 1.35, "wine_bottle"),
		S(0, -1.05, 1.0, "holo_frame_wide"),
		S(0, -3.3, 2.1, "tumbler"),
		S(0, -3.5, 2.55, "bottle_row"),
		A(0, 0.4, -2.4, "canopy_bed", 0),
		W("neon_u"),
		W("poster_face"),
	]
