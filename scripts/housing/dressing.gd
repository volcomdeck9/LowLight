extends RefCounted
## Hand-placed show dressing. Coordinates are in the interior's own space.
## Nothing here is scattered: if a spot does not fit, it is a miss, not a
## search. `wall` hangs the piece on the nearest wall only if that wall is
## already under the point. `snap` lifts a small thing onto a table placed
## earlier in the same list. `title` and `body` are what E reads.


static func wants(id: String) -> Array:
	match id:
		"capsule": return _capsule()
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
		"sumproom": return _sump_room()
		"midflat": return _mid_flat()
		"skyglass": return _sky_glass()
		"shedloft": return _shed_loft()
		"workshop": return _workshop()
		"spireapex": return _spire_apex()
		"tidecrown": return _tide_crown()
		"kilncrown": return _kiln_crown()
		_: return []


static func F(x: float, z: float, id: String, yaw := 0.0) -> Dictionary:
	return {"abs": true, "x": x, "z": z, "id": id, "yaw": yaw, "snap": false, "wall": false, "title": "", "body": ""}


static func S(x: float, z: float, id: String) -> Dictionary:
	var d := F(x, z, id, 0.0)
	d["snap"] = true
	return d


static func R(x: float, z: float, id: String, title: String, body: String, yaw := 0.0) -> Dictionary:
	var d := F(x, z, id, yaw)
	d["title"] = title
	d["body"] = body
	return d


static func RS(x: float, z: float, id: String, title: String, body: String) -> Dictionary:
	var d := R(x, z, id, title, body, 0.0)
	d["snap"] = true
	return d


static func H(x: float, z: float, id: String, title := "", body := "") -> Dictionary:
	return {"abs": true, "x": x, "z": z, "id": id, "yaw": 0.0, "snap": false, "wall": true, "title": title, "body": body}


static func _capsule() -> Array:
	return [
		F(0.86, -1.05, "toolbox", 90),
		F(-0.86, 1.05, "cable_tangle"),
		F(0.86, 0.45, "laundry_pile", 15),
		F(0.0, 0.72, "damp_stain"),
		S(0.86, -1.0, "noodle_cup"),
		S(0.86, -1.18, "beer_bottle"),
		RS(0.9, -0.88, "paper_note", "NIGHT SHIFT", "K. Voss. Cup is not yours. Dock 4 if I am not back."),
		R(-0.86, 0.15, "eviction_slip", "POD 12", "STACK HOUSE. Three nights late. The vent stays on."),
		R(-0.5, 1.0, "pocket_terminal", "TWO MESSAGES", "MA: you eating?  WORK: dock 4, 22:00. Don't be late again."),
		H(1.0, -0.4, "band_poster", "RED CIRCUIT", "Played the under-city once. He kept the poster. The rest he sold."),
		F(-0.15, -2.05, "paper_lantern"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-0.78, 0.44, "shoe_rack", 90),
		F(-0.95, -2.14, "noodle_stack", 0),
		F(0.91, -2.01, "takeaway_bag", 90),
		F(0.88, -2.23, "sock", 90),
		F(-0.88, -1.37, "beer_pack", 90),
		F(-0.55, -2.13, "cable_coil", 0),
		S(0.79, -1.27, "cigarette_pack"),
		S(0.77, -1.17, "lighter"),
		S(0.78, -0.83, "pill_bottle"),
		S(0.89, -0.82, "chopsticks"),
	]


static func _unit() -> Array:
	return [
		F(1.15, 0.2, "sofa_armless", 90),
		F(0.35, -0.15, "crate_table"),
		F(-1.7, 1.3, "laundry_pile", 20),
		F(1.55, -2.2, "fern_pot"),
		S(0.35, -0.15, "mug_chipped"),
		S(0.5, -0.05, "takeaway_box"),
		R(-1.6, 0.4, "paper_note", "RENT", "If the tube is down, use the stairs. Don't tell the desk."),
		R(1.5, 1.6, "eviction_slip", "UNIT 4-C", "Notice served. Personal effects after the seventh."),
		R(-0.4, 1.7, "pocket_terminal", "INBOX", "FROM DEBT: we know the fridge. FROM MA: call."),
		H(-1.9, -0.4, "poster_sky"),
		H(0.2, -2.5, "poster_noodle"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.84, 0.90, "shoe_rack", 90),
		F(-1.81, 1.85, "laundry_pile", 90),
		F(1.90, -2.57, "bucket", 90),
		F(1.85, -1.47, "pizza_box", 90),
		F(1.94, -2.20, "noodle_stack", 90),
		F(1.58, -2.53, "beer_pack", 0),
		F(0.90, -2.53, "cable_coil", 0),
		F(1.94, -1.84, "book_stack", 90),
		F(1.93, -2.38, "sock", 90),
		S(0.04, -0.37, "cigarette_pack"),
		S(0.02, -0.26, "lighter"),
		S(0.08, -0.15, "chopsticks"),
		S(0.02, -0.07, "remote"),
		S(0.20, -0.33, "stain_ring"),
		S(0.03, 0.06, "pill_bottle"),
	]


static func _studio() -> Array:
	return [
		F(1.7, 0.3, "loveseat", 180),
		F(1.55, -0.7, "coffee_slab"),
		F(2.75, 0.15, "shelf_open", 90),
		F(-2.3, 1.4, "fern_pot"),
		S(1.55, -0.7, "mug_tall"),
		S(1.75, -0.55, "book_open"),
		S(2.75, 0.15, "photo_frame"),
		R(2.2, 1.2, "paper_note", "ALCOVE", "She slept in the alcove so the window could stay hers."),
		R(-2.2, 0.2, "pocket_terminal", "STUDIO 9", "LISTING SAVED. Midline. Do not forward to the landlord."),
		H(-2.8, 0.6, "poster_circuit", "CIRCUIT", "She traced it until the lines were the floor plan."),
		H(0.2, -1.6, "poster_cat"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-0.86, 2.34, "shoe_rack", 0),
		F(-0.06, 2.39, "umbrella_stand", 0),
		F(-2.64, 2.16, "book_stack", 90),
		F(-1.86, 2.31, "laundry_pile", 0),
		F(-2.60, 2.43, "cactus", 90),
		F(1.87, 2.46, "takeaway_bag", 0),
		F(3.03, 2.45, "cable_coil", 90),
		F(3.04, 1.84, "pot_herb", 90),
		F(3.03, 2.16, "headset", 90),
		S(1.02, -0.88, "remote"),
		S(1.11, -0.70, "magazine"),
		S(1.05, -0.50, "tea_glass"),
		S(1.08, -0.58, "chopsticks"),
		S(1.31, -0.88, "rice_bowl"),
		S(1.31, -0.70, "notebook"),
	]


static func _one() -> Array:
	return [
		F(-1.3, 0.6, "sofa_deep", 180),
		F(-1.1, -0.5, "coffee_slab"),
		F(1.7, 0.4, "bookcase", 90),
		F(1.55, -1.3, "fern_pot"),
		S(-1.1, -0.5, "mug_tall"),
		S(-0.9, -0.35, "magazine"),
		S(1.65, 0.4, "book_upright"),
		R(1.85, 0.1, "paper_note", "2B", "Keys in the bowl. The kitchen door sticks. Don't force it."),
		RS(-1.45, -0.6, "photo_frame", "TWO PEOPLE", "A balcony that was never theirs. Someone cropped the third face."),
		H(1.55, -3.4, "poster_face"),
		H(0.2, -1.4, "poster_moon", "THE MOON", "A print from a stall. The frame was never bought."),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-2.34, 1.64, "shoe_rack", 90),
		F(-2.39, 2.44, "umbrella_stand", 90),
		F(2.35, -1.31, "coat_rack", 0),
		F(1.54, -4.19, "book_stack", 90),
		F(-2.16, -1.31, "laundry_pile", 0),
		F(1.50, -4.67, "cactus", 90),
		F(-2.51, -1.46, "takeaway_bag", 0),
		F(0.74, -4.64, "pot_herb", 0),
		F(-2.36, -0.58, "vinyl_stack", 90),
		S(-1.63, -0.68, "remote"),
		S(-1.59, -0.50, "key_bowl"),
		S(-1.57, -0.31, "teapot"),
		S(-1.35, -0.70, "tea_glass"),
		S(-1.34, -0.50, "notebook"),
		S(-1.34, -0.40, "game_controller"),
	]


static func _family() -> Array:
	return [
		F(1.6, -0.9, "sofa_deep", 0),
		F(1.5, 0.5, "coffee_slab"),
		F(2.4, -1.6, "bookcase"),
		F(-2.4, 1.4, "fern_pot"),
		S(1.5, 0.5, "snack_bag"),
		S(1.7, 0.35, "mug_chipped"),
		S(2.35, -1.6, "fig_mascot"),
		R(2.1, -1.3, "paper_note", "HAB COURT", "Two beds. One of them was never slept in. Leave it made."),
		R(-2.2, -0.8, "eviction_slip", "COURT 6", "Family rate withdrawn. Vacate before the Friday count."),
		R(0.8, 1.4, "go_bag", "HALF PACKED", "Clothes for a smaller room. The mascot was put back on the shelf."),
		H(2.9, 0.6, "poster_heart"),
		H(-1.6, -2.0, "poster_koi"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-2.94, -0.76, "shoe_rack", 90),
		F(-2.99, 1.77, "umbrella_stand", 90),
		F(2.91, 1.37, "coat_rack", 90),
		F(2.91, 1.84, "laundry_pile", 90),
		F(3.04, -1.09, "book_stack", 90),
		F(-3.04, 1.47, "robot_ball", 90),
		F(2.12, 1.87, "towel_heap", 0),
		F(-1.77, 1.90, "cactus", 0),
		F(-2.46, 1.94, "pot_herb", 0),
		F(-2.72, 1.90, "bucket", 0),
		S(0.98, 0.32, "remote"),
		S(1.02, 0.50, "rice_bowl"),
		S(1.03, 0.61, "chopsticks"),
		S(1.03, 0.69, "teapot"),
		S(1.27, 0.30, "game_controller"),
		S(1.28, 0.50, "magazine"),
	]


static func _loft() -> Array:
	return [
		F(-2.2, -1.3, "sofa_armless", 0),
		F(-2.0, -0.3, "crate_table"),
		F(-3.2, 1.3, "arcade", 90),
		F(0.8, -1.6, "vinyl_stack"),
		S(-2.0, -0.3, "noodle_cup"),
		S(-1.8, -0.15, "beer_bottle"),
		S(-2.25, -0.45, "ashtray_tin"),
		R(-1.4, -1.5, "paper_note", "ABOVE THE SHOP", "The shutter sticks at dawn. Noodles are free if you worked the pass."),
		R(0.6, -1.2, "pocket_terminal", "SET LIST", "Fri: under-city. Sat: don't. The amp is not yours."),
		H(-1.0, -2.05, "band_poster", "RED CIRCUIT", "Three dates, one of them a lie. The poster stayed."),
		H(-3.6, 0.4, "poster_wire"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-3.91, 1.77, "speaker_stack", 90),
		F(-3.28, 1.96, "vinyl_stack", 0),
		F(-4.03, 1.28, "cable_coil", 90),
		F(-3.57, 2.03, "beer_pack", 0),
		F(-3.51, -1.91, "laundry_pile", 0),
		F(-4.11, -2.06, "takeaway_bag", 0),
		F(-3.95, -1.28, "toolbox", 90),
		F(-3.84, -2.04, "book_stack", 0),
		F(-3.99, 0.87, "umbrella_stand", 90),
		S(-2.21, -0.25, "vinyl_sleeve"),
		S(-1.87, -0.46, "headset"),
		S(-2.33, -0.53, "lighter"),
		S(-2.31, -0.09, "cigarette_pack"),
		S(-2.15, -0.51, "cassette"),
		S(-2.00, -0.50, "beer_bottle"),
	]


static func _dock() -> Array:
	return [
		F(-3.5, 1.35, "workbench", 180),
		F(-3.6, -2.6, "locker_bank"),
		F(3.6, 2.4, "crate_stack"),
		F(4.0, 0.8, "bucket"),
		S(-3.5, 1.35, "mug_chipped"),
		S(-3.2, 1.5, "spray_can"),
		RS(-3.7, 1.2, "paper_note", "BAY 3", "Crane 2 is dead. Don't sign for a box you didn't watch land."),
		R(3.2, 1.6, "eviction_slip", "DRYDOCK", "Bay reclaimed. Tools left on the bench become the yard's."),
		R(-3.8, 0.4, "go_bag", "STILL HERE", "A change of clothes and a drive he was paid not to copy."),
		H(-4.6, 0.5, "poster_dock"),
		H(1.2, -3.6, "poster_skull"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-4.65, -3.58, "toolbox", 90),
		F(-3.90, -3.73, "cable_coil", 0),
		F(-4.70, -2.82, "bucket", 90),
		F(4.53, 3.34, "crate_stack", 90),
		F(3.77, 3.61, "battery_rack", 0),
		F(-4.34, -3.77, "spray_can", 0),
		F(4.61, 2.54, "laundry_pile", 90),
		F(-4.73, -3.12, "beer_pack", 90),
		F(-3.35, 3.69, "umbrella_stand", 0),
		F(-4.15, -3.74, "noodle_stack", 0),
		S(-4.36, 1.03, "cell_battery"),
		S(-4.31, 1.20, "deck_board"),
		S(-4.32, 1.35, "goggles"),
		S(-4.34, 1.51, "ramen_brick"),
		S(-4.35, 1.65, "pen_cup"),
		S(-3.94, 1.02, "lighter"),
	]


static func _corp() -> Array:
	return [
		F(-2.4, 0.2, "task_chair", 70),
		F(-1.2, 1.6, "side_table"),
		F(-2.8, -1.6, "fern_pot"),
		F(-1.4, -1.2, "filing"),
		S(-1.2, 1.6, "mug_tall"),
		F(-0.4, 1.9, "notebook"),
		R(-1.5, 1.2, "paper_note", "SUITE 18", "The harbour in the brochure is a recording. Don't tell the client."),
		R(-2.6, 1.8, "pocket_terminal", "KEEL", "FROM HR: smile on the glass. FROM ME: I have not."),
		H(-2.4, 3.1, "poster_tower", "THE KEEL", "The tower on the poster is not this tower. He preferred it."),
		H(0.4, -2.1, "poster_static"),
		F(-2.2, 2.4, "book_stack"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-0.25, 2.64, "corner_tree", 0),   # off the door panels (18 Dec)
		F(0.94, 2.89, "umbrella_stand", 0),
		F(-3.31, -1.73, "coat_rack", 90),
		F(-3.19, 2.94, "book_stack", 0),
		F(-3.40, 2.03, "cactus", 90),
		F(3.35, 1.75, "bonsai", 0),
		F(-3.42, 2.96, "trophy", 90),
		F(3.3, 2.85, "fern_pot", 0),
		S(-1.34, 1.47, "tumbler"),
		S(-1.32, 1.53, "holo_frame"),
		S(-1.32, 1.66, "coin_dish"),
		S(-1.20, 1.48, "pen_cup"),
		S(-1.51, -1.40, "magazine"),
		S(-1.34, 1.75, "data_chip"),
	]


static func _duplex() -> Array:
	return [
		F(-2.2, 1.2, "sofa_deep", 90),
		F(-2.0, -1.3, "coffee_glass"),
		F(-2.6, -0.8, "bookcase", 0),
		F(0.4, 2.8, "floor_lamp"),
		S(-2.0, -1.3, "wine_glass"),
		S(-2.35, -1.3, "book_open"),
		S(-2.55, -0.8, "book_upright"),
		R(-1.4, 1.6, "paper_note", "STACK 7", "Upstairs is yours. The ramp is steeper after midnight."),
		R(-2.4, 2.6, "pocket_terminal", "TWO FLOORS", "She pays the lower bill. He pretends the upper one is a view."),
		H(-3.3, 1.0, "poster_face"),
		H(0.6, -3.5, "poster_moon", "UPSTAIRS", "She hung it where the ramp ends. He never looked up."),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-2.31, 3.74, "corner_tree", 0),
		F(0.64, 3.99, "umbrella_stand", 0),
		F(-0.42, 3.91, "coat_rack", 0),   # off the door panels (18 Dec)
		F(-3.44, 4.09, "book_stack", 90),
		F(0.28, 3.98, "bonsai", 0),
		F(-0.91, 4.00, "candles", 0),
		F(-4.84, 1.28, "trophy", 0),
		F(-5.12, 1.30, "cactus", 0),
		S(-2.46, -1.48, "tumbler"),
		S(-2.40, -1.13, "cigar_box"),
		S(-1.81, -1.41, "candles"),
		S(-2.00, -1.45, "remote"),
		S(-2.23, -1.49, "incense_stick"),
		S(-2.22, -1.13, "coin_dish"),
	]


static func _high() -> Array:
	return [
		F(2.2, 0.4, "sofa_deep", 180),
		F(2.0, -0.8, "coffee_glass"),
		F(3.4, -2.6, "aquarium"),
		F(-0.4, 1.6, "statue"),
		F(3.6, 1.2, "floor_lamp"),
		S(2.0, -0.8, "wine_glass"),
		S(2.2, -0.65, "magazine"),
		R(1.6, -1.0, "paper_note", "RESIDENCE 40", "The glass wall is not a window. It is a screen of the harbour."),
		R(3.2, -2.2, "pocket_terminal", "EMPTY ON PURPOSE", "Do not furnish the east wall. The lease photos need the space."),
		H(-1.5, -3.5, "poster_tower", "FOR THE PHOTOS", "Leave the wall empty, the note said. The poster went up anyway."),
		H(-4.4, -0.9, "poster_wave"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(4.24, -3.41, "corner_tree", 90),
		F(-1.53, 3.59, "umbrella_stand", 0),
		F(-0.75, 3.51, "coat_rack", 0),
		F(4.54, -2.69, "book_stack", 90),
		F(-1.14, 3.58, "bonsai", 0),
		F(3.49, -3.60, "candles", 0),
		F(0.02, 3.49, "fern_pot", 0),
		F(4.50, -1.92, "cactus", 90),
		F(4.52, -2.89, "trophy", 90),
		S(1.54, -0.99, "tumbler"),
		S(1.60, -0.88, "cigar_box"),
		S(1.56, -0.80, "holo_frame"),
		S(1.52, -0.65, "remote"),
		S(1.77, -0.99, "tea_light"),
		S(1.79, -0.88, "book_stack"),
	]


static func _sky() -> Array:
	return [
		F(1.9, -1.6, "coffee_glass"),
		F(1.8, -2.6, "aquarium"),
		F(1.9, 2.5, "statue"),
		F(-4.6, 1.2, "floor_lamp"),
		S(1.9, -1.6, "wine_glass"),
		S(2.05, -1.45, "wine_bottle"),
		R(1.0, 1.9, "paper_note", "SKYHOLD", "The pool is six centimetres. Tell guests it is a tide."),
		R(-4.2, 0.2, "pocket_terminal", "PAD LOG", "Last landing: not you. Wipe the log before the agent."),
		R(-4.7, -0.2, "house_shrine", "SMALL ALTAR", "A coin, a fuse, and a name he would not say out loud."),
		H(-1.0, 3.35, "poster_kanji"),
		H(1.5, 3.35, "poster_moon"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.33, 3.03, "corner_tree", 0),
		F(-1.82, 3.28, "umbrella_stand", 0),
		F(2.55, 3.21, "coat_rack", 0),
		F(2.56, -3.34, "book_stack", 0),
		F(1.88, -3.28, "bonsai", 0),
		F(2.02, 3.30, "candles", 0),
		F(1.09, -3.18, "fern_pot", 0),
		F(-2.11, 3.32, "trophy", 0),
		S(1.44, -1.79, "tumbler"),
		S(1.50, -1.68, "cigar_box"),
		S(1.51, -1.60, "holo_frame_wide"),
		S(1.42, -1.45, "remote"),
		S(1.67, -1.79, "tea_light"),
		S(1.70, -1.46, "magazine"),
	]


static func _den() -> Array:
	return [
		F(1.6, -0.6, "gaming_throne", 200),
		F(0.8, -1.2, "crt_stack", 20),
		F(2.0, 0.6, "cable_tangle"),
		F(1.8, -1.5, "pizza_box"),
		F(2.2, 0.85, "synth_flask"),
		F(2.2, 0.15, "pill_bottle"),
		R(0.4, -0.8, "paper_note", "NODE 0", "No windows on purpose. If you can see the mast, you are outside."),
		R(2.1, -1.0, "pocket_terminal", "UNREAD", "FROM FIXER: burn the drive. FROM ME: I kept a copy in the plant."),
		R(2.15, -1.45, "go_bag", "STILL PACKED", "Three days by the door. He kept sitting down instead."),
		H(2.4, -1.6, "taped_poster", "VOID", "Someone wrote a frequency on the tape. It does not scan."),
		F(-2.2, -1.5, "paper_lantern"),
		H(-2.5, 0.2, "poster_static"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-2.60, -1.63, "cable_coil", 0),
		F(2.54, 1.60, "noodle_stack", 90),
		F(2.56, 2.23, "beer_pack", 0),
		F(-2.41, -0.75, "laundry_pile", 90),
		F(2.56, -1.41, "takeaway_bag", 90),
		F(2.58, -1.65, "floppy_box", 0),
		F(-2.41, 1.00, "battery_rack", 90),
		F(-2.53, 1.82, "sock", 90),
		F(0.25, 2.14, "shoe_rack", 0),
	]


static func _vat() -> Array:
	return [
		F(-2.2, 1.2, "stool_short"),
		F(2.2, -2.4, "hydro_rack"),
		F(0.5, -2.9, "fern_pot"),
		F(2.4, 1.4, "crate_table"),
		S(2.4, 1.4, "mug_tall"),
		S(2.55, 1.25, "pot_succulent"),
		R(2.0, 1.7, "paper_note", "VAT HOUSE", "The fern is the only real thing. Don't tell the inspector."),
		R(-2.0, 2.2, "pocket_terminal", "GROW LOG", "Day 40. Leaves yellow. Day 41. I named it anyway."),
		H(2.8, 0.2, "poster_koi", "DAY 12", "The koi is a drawing. The fern is not. Don't mix them up."),
		H(-1.2, -3.3, "poster_rain"),
		F(0.8, 2.4, "bucket"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.07, 3.44, "pot_herb", 0),
		F(3.01, -3.23, "moss_tray", 90),
		F(2.23, -3.40, "bucket", 0),
		F(3.01, -2.46, "laundry_pile", 90),
		F(2.65, -3.43, "cable_coil", 0),
		F(-1.16, 3.34, "shoe_rack", 0),
		F(-1.95, 3.44, "noodle_stack", 0),
		F(-2.77, 3.40, "cactus", 0),
		F(-3.11, 3.37, "towel_heap", 0),
		S(2.11, 1.22, "cup_plant"),
		S(2.08, 1.40, "pill_bottle"),
		S(2.07, 1.29, "lighter"),
		S(2.13, 1.51, "chopsticks"),
		S(2.27, 1.22, "notebook"),
	]


static func _squat() -> Array:
	return [
		F(1.6, 0.3, "laundry_pile", -10),
		F(-1.8, 0.9, "cable_tangle"),
		F(1.7, -0.4, "damp_stain"),
		F(-1.9, -0.2, "bucket"),
		F(-1.85, 1.55, "crate_stack"),
		F(-0.4, 1.7, "noodle_cup"),
		F(0.3, 1.7, "beer_bottle"),
		R(1.8, -1.6, "paper_note", "NO LOCK", "If you can read this you already live here. Sweep first."),
		R(-1.7, 1.4, "eviction_slip", "VOID UNIT", "This notice is for the people before you. They left it as a welcome."),
		R(1.2, -1.8, "go_bag", "NOT UNPACKED", "A shirt, a drive, and a key that fits nothing on this floor."),
		H(2.2, -0.6, "taped_poster"),
		F(0.15, 0.15, "paper_lantern"),
		H(-2.2, -1.4, "poster_skull"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-2.25, -2.02, "pizza_box", 90),
		F(2.36, -2.11, "takeaway_bag", 90),
		F(-2.43, 2.03, "sock", 0),
		F(2.27, -1.65, "towel_heap", 90),
		F(0.10, 2.04, "noodle_stack", 0),
		F(-1.97, 2.03, "beer_pack", 0),
		F(1.91, -2.07, "spray_can", 0),
		F(-2.20, 2.03, "cable_coil", 0),
		F(-2.37, 1.51, "candle_stub", 90),
	]


static func _hostel() -> Array:
	return [
		F(-2.8, 0.05, "bunk_bed", 0),
		F(0.15, -1.15, "side_table"),
		F(-0.55, 0.15, "locker_bank", 90),
		F(1.15, -1.15, "laundry_pile"),
		F(1.7, 0.15, "towel_heap"),
		S(0.15, -1.15, "noodle_cup"),
		S(0.28, -1.05, "mug_chipped"),
		RS(0.02, -1.2, "paper_note", "BUNK 7", "Shoes off. Top bunk is taken even when it looks empty."),
		R(-1.7, 1.05, "eviction_slip", "HOSTEL", "Locker 7 will be cut on Friday. Claim the drive or lose it."),
		R(-1.45, 0.95, "pocket_terminal", "SHARED", "FROM BUNK 6: your alarm. FROM BUNK 8: your noodles. Both are lies."),
		H(-3.6, -0.4, "poster_wire"),
		H(0.4, -1.4, "poster_mask"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.25, 1.33, "shoe_rack", 0),
		F(-3.77, -1.21, "towel_heap", 90),
		F(-3.00, -1.31, "laundry_pile", 0),
		F(-3.83, -1.53, "sock", 90),
		F(-3.42, -1.43, "beer_pack", 0),
		F(-3.84, 0.40, "noodle_stack", 90),
		F(-3.86, 1.09, "takeaway_bag", 90),
		F(0.48, 1.40, "bucket", 0),
		F(3.28, 1.38, "umbrella_stand", 0),
		S(0.02, -1.28, "toothbrush_cup"),
		S(0.06, -1.07, "chopsticks"),
		S(0.01, -1.00, "pill_bottle"),
		S(0.07, -1.31, "lighter"),
	]


static func _boat() -> Array:
	return [
		F(0.6, 0.7, "slat_bench", 90),
		F(0.5, -0.5, "crate_table"),
		F(1.6, 0.9, "paper_lantern"),
		F(1.4, -0.9, "fern_pot"),
		S(0.5, -0.5, "beer_bottle"),
		S(0.65, -0.35, "playing_cards"),
		R(0.2, -0.85, "paper_note", "BERTH 12", "The rope is the address. Knock on the hull, not the door."),
		R(1.5, 0.2, "pocket_terminal", "TIDE", "High at 02:10. The floor tilts. Sleep with your head to the bow."),
		R(1.7, -0.4, "go_bag", "STILL ABOARD", "He packed for the city and then the kettle boiled."),
		H(0.8, -1.35, "poster_ferry"),
		H(1.8, 1.2, "poster_wave"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.03, 1.30, "bucket", 0),
		F(1.30, -1.33, "cable_coil", 0),
		F(-2.35, -1.28, "umbrella_stand", 0),
		F(-3.15, -1.23, "shoe_rack", 0),
		F(0.89, -1.21, "laundry_pile", 0),
		F(-3.77, -1.33, "beer_pack", 0),
		F(0.07, 1.25, "toolbox", 0),
		F(-3.74, -1.06, "pot_herb", 90),
		F(-3.67, 1.18, "towel_heap", 90),
		S(0.19, -0.71, "fish_food"),
		S(0.17, -0.61, "lighter"),
		S(0.20, -0.50, "tea_glass"),
		S(0.19, -0.39, "cigarette_pack"),
		S(0.23, -0.28, "chopsticks"),
	]


static func _villa() -> Array:
	return [
		F(1.2, -0.6, "sofa_deep", 180),
		F(1.1, -1.8, "coffee_glass"),
		F(2.2, 1.4, "aquarium"),
		F(2.4, -2.2, "bonsai"),
		F(-1.0, 2.6, "floor_lamp"),
		S(1.1, -1.8, "wine_glass"),
		S(1.3, -1.65, "book_open"),
		R(0.6, -1.5, "paper_note", "CLIFF", "The drop is the view. Don't lean out for a photo. The last one did."),
		R(2.0, 1.8, "pocket_terminal", "HEIGHTS", "Wind warning. The bonsai is tied down. You should be too."),
		R(-0.2, 1.8, "house_shrine", "FOR THE MAST", "A fuse, a coin, and a leaf from the only real plant."),
		H(-0.4, 3.0, "poster_tower"),
		H(-3.6, -2.6, "poster_moon"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.69, -2.53, "corner_tree", 0),
		F(-1.53, 2.78, "umbrella_stand", 0),
		F(-4.41, -2.78, "coat_rack", 90),
		F(2.56, -2.84, "book_stack", 0),
		F(-4.48, -2.02, "bonsai", 90),
		F(-4.50, -2.41, "candles", 90),
		F(-4.02, -2.80, "cactus", 0),
		F(2.21, -2.82, "trophy", 0),
		F(-4.39, -1.25, "fern_pot", 90),
		S(0.68, -1.96, "teapot"),
		S(0.65, -1.80, "tea_glass"),
		S(0.70, -1.63, "cigar_box"),
		S(0.86, -1.95, "remote"),
		S(0.87, -1.80, "incense_stick"),
		S(0.91, -1.65, "magazine"),
	]


static func _mansion() -> Array:
	return [
		F(2.4, -1.2, "sofa_deep", 90),
		F(1.2, -2.4, "coffee_glass"),
		F(-1.6, -3.0, "aquarium"),
		F(4.2, -2.8, "statue"),
		F(-4.6, 1.2, "floor_lamp"),
		F(-4.2, 2.6, "bar_back", 0),
		S(1.2, -2.4, "wine_glass"),
		S(1.4, -2.25, "wine_bottle"),
		R(0.6, -2.6, "paper_note", "EXECUTIVE", "The floor was bought empty. The art is a rental. Act like it isn't."),
		R(-4.0, 2.2, "pocket_terminal", "CROWN", "Agent at 19:00. Hide the bust. It is not on the inventory."),
		R(-1.2, 2.8, "house_shrine", "QUIET", "Even this high, someone left a coin for the lift."),
		H(4.0, -4.0, "poster_dragon"),
		H(4.8, -0.4, "poster_saint"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(4.93, -3.70, "corner_tree", 90),
		F(-3.85, 3.88, "umbrella_stand", 0),
		F(-4.68, 3.81, "coat_rack", 0),
		F(-5.29, 3.94, "book_stack", 0),
		F(-1.84, 3.88, "bonsai", 0),
		F(-4.26, 3.90, "candles", 0),
		F(-4.99, 3.92, "trophy", 0),
		F(5.08, -2.95, "fern_pot", 90),
		F(-1.08, 3.63, "corner_tree", 0),
		F(4.38, -3.90, "cactus", 0),
		S(0.74, -2.59, "tumbler"),
		S(0.80, -2.48, "cigar_box"),
		S(0.76, -2.40, "holo_frame"),
		S(0.73, -2.25, "remote"),
		S(0.97, -2.59, "tea_light"),
		S(0.98, -2.48, "coin_dish"),
	]


# --- Kiln and the Saltflats (2 Dec). Same spots as the homes whose floor plans they share (unit4c, onebed, highrise,
# dock, loft), so every piece is known to fit; the notes are their own.

static func _sump_room() -> Array:
	return [
		F(1.15, 0.2, "sofa_armless", 90),
		F(0.35, -0.15, "crate_table"),
		F(-1.7, 1.3, "laundry_pile", 20),
		F(1.55, -2.2, "bucket"),
		S(0.35, -0.15, "noodle_cup"),
		S(0.5, -0.05, "ashtray_tin"),
		R(-1.6, 0.4, "paper_note", "ASH ROW", "Water off 02:00-05:00. The column outside is not a wall. Don't hang things on it."),
		R(1.5, 1.6, "eviction_slip", "ROOM 3", "Rent to the stair, not the door. The Clinkers collect Thursdays."),
		R(-0.4, 1.7, "pocket_terminal", "INBOX", "NELL: fish at the stall if you want it. NO NAME: we saw the light on."),
		H(-1.9, -0.4, "taped_poster"),
		H(0.2, -2.5, "poster_noodle"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(1.84, 0.90, "shoe_rack", 90),
		F(-1.81, 1.85, "laundry_pile", 90),
		F(1.87, -2.50, "towel_heap", 90),
		F(1.85, -1.47, "pizza_box", 90),
		F(1.94, -2.10, "noodle_stack", 90),
		F(1.53, -2.53, "beer_pack", 0),
		F(0.90, -2.53, "cable_coil", 0),
		F(1.22, -2.53, "sock", 0),
		F(-1.96, -1.21, "takeaway_bag", 90),
		S(0.04, -0.37, "cigarette_pack"),
		S(0.02, -0.26, "lighter"),
		S(0.08, -0.15, "chopsticks"),
		S(0.03, -0.05, "pill_bottle"),
		S(0.20, -0.33, "stain_ring"),
		S(0.06, 0.05, "ramen_brick"),
	]


static func _mid_flat() -> Array:
	return [
		F(-1.3, 0.6, "sofa_deep", 180),
		F(-1.1, -0.5, "coffee_slab"),
		F(1.7, 0.4, "bookcase", 90),
		F(1.55, -1.3, "fern_pot"),
		S(-1.1, -0.5, "mug_tall"),
		S(-0.9, -0.35, "magazine"),
		S(1.65, 0.4, "book_upright"),
		R(1.85, 0.1, "paper_note", "14-6", "Lift is on the odd floors this month. The deck sweeper comes at six. Shoes off."),
		RS(-1.45, -0.6, "photo_frame", "UP ONE LEVEL", "A family on the Midline rail, the Sump behind them out of focus on purpose."),
		H(1.55, -3.4, "poster_face"),
		H(0.2, -1.4, "poster_moon", "THE MOON", "From a stall on the deck. The tube light makes it look cold."),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-2.34, 1.64, "shoe_rack", 90),
		F(-2.39, 2.44, "umbrella_stand", 90),
		F(2.35, -1.31, "coat_rack", 0),
		F(1.54, -4.19, "book_stack", 90),
		F(-2.16, -1.31, "laundry_pile", 0),
		F(1.50, -4.67, "cactus", 90),
		F(-2.51, -1.46, "takeaway_bag", 0),
		F(0.74, -4.64, "pot_herb", 0),
		F(-2.44, -0.56, "robot_ball", 90),
		F(1.15, -4.57, "towel_heap", 0),
		S(-1.63, -0.68, "remote"),
		S(-1.59, -0.50, "key_bowl"),
		S(-1.58, -0.32, "rice_bowl"),
		S(-1.34, -0.73, "chopsticks"),
		S(-1.34, -0.50, "notebook"),
		S(-1.35, -0.60, "tea_glass"),
	]


static func _sky_glass() -> Array:
	return [
		F(2.2, 0.4, "sofa_deep", 180),
		F(2.0, -0.8, "coffee_glass"),
		F(3.4, -2.6, "aquarium"),
		F(-0.4, 1.6, "statue"),
		F(3.6, 1.2, "floor_lamp"),
		S(2.0, -0.8, "wine_glass"),
		S(2.2, -0.65, "magazine"),
		R(1.6, -1.0, "paper_note", "GLASSHOUSE 31", "Staff come at ten. The Sump is not visible from any window: that is in the lease."),
		R(3.2, -2.2, "pocket_terminal", "INVITATIONS", "Three dinners, one gallery, a bid you did not make. Reply through the concierge."),
		H(-1.5, -3.5, "poster_tower", "THE TOWER", "The building, framed, in the building. The concierge insists it stays."),
		H(-4.4, -0.9, "poster_wave"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(4.24, -3.41, "corner_tree", 90),
		F(-1.53, 3.59, "umbrella_stand", 0),
		F(-0.75, 3.51, "coat_rack", 0),
		F(4.54, -2.69, "book_stack", 90),
		F(-1.14, 3.58, "bonsai", 0),
		F(3.49, -3.60, "candles", 0),
		F(0.02, 3.49, "fern_pot", 0),
		F(4.50, -1.92, "cactus", 90),
		F(4.52, -2.89, "trophy", 90),
		S(1.54, -0.99, "tumbler"),
		S(1.60, -0.88, "cigar_box"),
		S(1.56, -0.80, "holo_frame"),
		S(1.52, -0.65, "remote"),
		S(1.77, -0.99, "tea_light"),
		S(1.78, -0.88, "coin_dish"),
	]


static func _shed_loft() -> Array:
	return [
		F(-3.5, 1.35, "workbench", 180),
		F(-3.6, -2.6, "locker_bank"),
		F(3.6, 2.4, "crate_stack"),
		F(4.0, 0.8, "bucket"),
		S(-3.5, 1.35, "mug_chipped"),
		S(-3.2, 1.5, "spray_can"),
		RS(-3.7, 1.2, "paper_note", "SHED 9", "Forklift charges overnight. Unplug it and you are walking the loop."),
		R(3.2, 1.6, "eviction_slip", "YARD NOTICE", "Living in a shed is not a use class. Pay the yard and it is."),
		R(-3.8, 0.4, "go_bag", "NIGHT SHIFT", "Gloves, a flask, a hazard vest two sizes up."),
		H(-4.6, 0.5, "poster_dock"),
		H(1.2, -3.6, "poster_wire"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-4.65, -3.58, "toolbox", 90),
		F(-3.90, -3.73, "cable_coil", 0),
		F(4.61, 3.44, "battery_rack", 90),
		F(3.82, 3.54, "crate_stack", 0),
		F(4.34, 3.77, "spray_can", 0),
		F(4.61, 2.64, "laundry_pile", 90),
		F(-4.73, -2.82, "beer_pack", 90),
		F(-4.30, -3.74, "noodle_stack", 0),
		F(-1.33, 3.64, "shoe_rack", 0),
		F(-3.35, 3.69, "umbrella_stand", 0),
		S(-4.36, 1.03, "cell_battery"),
		S(-4.32, 1.20, "goggles"),
		S(-4.34, 1.35, "ramen_brick"),
		S(-4.35, 1.50, "pen_cup"),
		S(-4.38, 1.69, "lighter"),
		S(-3.90, 1.05, "deck_board"),
	]


static func _workshop() -> Array:
	return [
		F(-2.2, -1.3, "sofa_armless", 0),
		F(-2.0, -0.3, "crate_table"),
		F(-3.2, 1.3, "toolbox", 90),
		F(0.8, -1.6, "cable_tangle"),
		S(-2.0, -0.3, "noodle_cup"),
		S(-1.8, -0.15, "beer_bottle"),
		S(-2.25, -0.45, "ashtray_tin"),
		R(-1.4, -1.5, "paper_note", "OVER THE WORKS", "The lathe is off after ten. If it is running, it is not us. Call the yard."),
		R(0.6, -1.2, "pocket_terminal", "JOBS", "Two runs to the Knot, one to the quay. Cash at the gate."),
		H(-1.0, -2.05, "poster_dock", "QUAY 4", "A shipping line that went under. The lathe man keeps it for the colour."),
		H(-3.6, 0.4, "poster_wire"),
		# clutter (5 Dec, measured spots: tools/dress_placer.py)
		F(-4.03, 1.73, "cable_coil", 90),
		F(-4.00, 2.06, "bucket", 90),
		F(-3.41, 1.91, "battery_rack", 0),
		F(-3.71, -1.84, "crate_stack", 0),
		F(-4.07, -1.09, "spray_can", 90),
		F(-3.91, 1.27, "laundry_pile", 90),
		F(-2.97, -2.03, "beer_pack", 0),
		F(-4.06, -1.46, "takeaway_bag", 90),
		F(-2.63, 1.99, "radio", 0),
		S(-2.31, -0.30, "cell_battery"),
		S(-2.26, -0.21, "deck_board"),
		S(-2.33, -0.53, "lighter"),
		S(-2.31, -0.09, "cigarette_pack"),
		S(-2.13, -0.30, "goggles"),
		S(-2.13, -0.52, "chopsticks"),
	]


# --- The tower penthouses (5 Dec 2026, interiors-view). Their own block, kept apart from the older homes' dressing.
# Floor pieces stand clear of the glass and the kitchen runs; nothing hangs on the glass walls.

static func _spire_apex() -> Array:
	return [
		F(-1.2, 0.6, "sofa_deep", 0),
		F(-1.2, -0.9, "coffee_glass"),
		F(2.6, -2.6, "statue"),
		F(-6.6, 0.8, "floor_lamp"),
		F(2.4, 2.2, "aquarium"),
		S(-1.2, -0.9, "wine_glass"),
		S(-1.0, -0.75, "wine_bottle"),
		R(-1.5, -1.1, "paper_note", "APEX 62", "The window cleaners come up the outside on Thursdays. Close the blinds or wave."),
		R(-6.4, 2.6, "pocket_terminal", "BUILDING", "Wind advisory: terrace closed above force seven. The terrace has no door. Use judgement."),
		R(2.2, 1.4, "house_shrine", "THE TOP", "Someone before you left incense at the highest floor they could rent. You left it there."),
	]


static func _tide_crown() -> Array:
	return [
		F(1.0, -0.4, "sofa_deep", 180),
		F(1.0, 0.9, "coffee_glass"),
		F(-1.4, 1.6, "floor_lamp"),
		F(3.8, 1.8, "statue"),
		S(1.0, 0.9, "magazine"),
		R(0.8, 1.1, "paper_note", "TIDECROWN", "The harbour authority asks residents not to signal ships with the terrace lights. Again."),
		R(-3.8, -0.4, "pocket_terminal", "MOORING", "Berth 4 is yours with the lease. You do not own a boat. The berth does not care."),
		R(-0.8, 2.2, "house_shrine", "SALT", "A dish of sea salt by the door, topped up by whoever had the floor before."),
	]


static func _kiln_crown() -> Array:
	return [
		F(-2.4, 0.2, "sofa_deep", 0),
		F(-2.4, -1.2, "coffee_glass"),
		F(-6.0, -2.6, "floor_lamp"),
		F(1.0, 2.6, "statue"),
		F(2.6, 1.8, "aquarium"),
		S(-2.4, -1.2, "wine_glass"),
		R(-2.6, -1.4, "paper_note", "SKYLINE 54", "Three decks down, someone is paying for this view with their daylight. The concierge says not to think about it."),
		R(-6.2, 1.4, "pocket_terminal", "STACK NEWS", "Midline lift out again. Sump flooding at Ash Row. Skyline gala moved to the roof."),
		R(0.6, -2.8, "house_shrine", "KILN", "A brick from the old kiln, polished, on a stand. Nobody remembers which kiln."),
	]
