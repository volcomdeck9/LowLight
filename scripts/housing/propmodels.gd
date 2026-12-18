extends RefCounted
## Hand-built models for the small things and clutter seen most in the flats (laundry, books, bags, plants, candles,
## crates, the toolbox, the shrine, the coat rack), drawn into a shapes.gd builder `s`. furniture.gd `build` falls
## through to `build` here; true means the model replaced the piece's boxes. Same contract as furniture.gd: every
## model stays inside the piece's w x d x h (base centre at the origin, front +z), so placement, collision and the
## surface snap are unchanged. Materials keep the catalogue's colours, grounded (fabric, wood, steel, rust, glass);
## glow keys only where something is lit (a flame, a screen). No random numbers: variety comes from fixed offsets.
## Budget: well under 500 triangles a piece (tools/furn_showroom.gd STATS=1 prints them).

const METAL := "fx_metal"


static func build(s, item: Dictionary) -> bool:
	match str(item["id"]):
		"laundry_pile":
			_laundry(s)
		"towel_heap":
			_towels(s)
		"book_stack":
			_books(s)
		"umbrella_stand":
			_umbrellas(s)
		"coat_rack":
			_coat_rack(s)
		"bucket":
			_bucket(s)
		"cable_coil":
			_coil(s)
		"beer_pack":
			_beer_pack(s)
		"takeaway_bag":
			_bag(s)
		"noodle_stack":
			_noodle_stack(s)
		"noodle_cup":
			_noodle_cup(s, Vector3.ZERO, true)
		"pizza_box":
			_pizza(s)
		"teapot":
			_teapot(s)
		"mug_chipped":
			_mug(s)
		"wine_glass":
			_wine_glass(s)
		"paper_note":
			_note(s, 0.12, 0.08, "fabric_sand")
		"eviction_slip":
			_note(s, 0.14, 0.1, "sheet")
			s.cbox("fabric_wine", Vector3(-0.03, 0.007, -0.025), Vector3(0.05, 0.003, 0.012), 0.0)
		"pocket_terminal":
			_terminal(s)
		"cactus":
			_cactus(s)
		"bonsai":
			_bonsai(s)
		"corner_tree":
			_tree(s)
		"candles":
			_candles(s)
		"trophy":
			_trophy(s)
		"statue":
			_statue(s)
		"toolbox":
			_toolbox(s)
		"go_bag":
			_go_bag(s)
		"crate_stack":
			_crates(s)
		"house_shrine":
			_shrine(s)
		"remote":
			_remote(s)
		"lighter":
			_lighter(s)
		"chopsticks":
			_chopsticks(s)
		"magazine":
			_magazine(s)
		"beer_bottle":
			_bottle(s, Vector3.ZERO, "smoked", 0.24, 0.032, "metal")
			s.cbox("sheet", Vector3(0, 0.08, 0.031), Vector3(0.04, 0.05, 0.003), 0.0)
		"sock":
			_sock(s)
		"cigarette_pack":
			_cig_pack(s)
		"pill_bottle":
			_pill_bottle(s)
		"pot_herb":
			_pot(s, 0.1, 0.065, "rust")
			s.blades("plant", Vector3(0, 0.09, 0), Vector3(0.06, 0.12, 0.06), 9)
			s.clump("plant_dark", Vector3(0.0, 0.13, 0.0), Vector3(0.045, 0.035, 0.045), 3)
		"spray_can":
			_spray(s)
		"tumbler":
			_tumbler(s)
		"cigar_box":
			_cigar_box(s)
		"mug_tall":
			_tall_mug(s)
		"tea_glass":
			_tea_glass(s)
		"notebook":
			_notebook(s)
		"cable_tangle":
			_tangle(s)
		"holo_frame":
			_holo_frame(s)
		"coin_dish":
			_coin_dish(s)
		"tea_light":
			s.lathe(METAL, Vector3.ZERO, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.032, 0.018), Vector2(0.028, 0.018), Vector2(0, 0.014)], 10)
			s.cyl("fabric_sand", Vector3(0, 0.003, 0), Vector3(0, 0.015, 0), 0.028, 0.028, 10, 1)
			s.lathe("glow_amber", Vector3(0, 0.017, 0), [Vector2(0, 0), Vector2(0.006, 0.006), Vector2(0.005, 0.015), Vector2(0, 0.026)], 6)
		"book_open":
			_book_open(s)
		"photo_frame":
			_photo_frame(s)
		"rice_bowl":
			_rice_bowl(s)
		"book_upright":
			s.within(_rot(Vector3.BACK, PI * 0.5, Vector3(0, 0.11, 0)), func() -> void:
				_book(s, Vector3.ZERO, Vector3(0.21, 0.05, 0.15), 0.0, "wine"))
		"vinyl_stack":
			_vinyl(s)
		"ashtray_tin":
			_ashtray(s)
		"cell_battery":
			_cell_battery(s)
		"deck_board":
			_deck_board(s)
		"goggles":
			_goggles(s)
		"ramen_brick":
			_ramen_brick(s)
		"pen_cup":
			_pen_cup(s)
		"wine_bottle":
			_wine_bottle(s)
		"headset":
			_headset(s)
		"key_bowl":
			_key_bowl(s)
		"game_controller":
			_game_controller(s)
		"robot_ball":
			_robot_ball(s)
		"incense_stick":
			_incense_stick(s)
		"takeaway_box":
			_takeaway_box(s)
		"snack_bag":
			_snack_bag(s)
		"fig_mascot":
			_fig_mascot(s)
		"speaker_stack":
			_speaker_stack(s)
		"vinyl_sleeve":
			_vinyl_sleeve(s)
		"cassette":
			_cassette(s)
		"data_chip":
			_data_chip(s)
		"synth_flask":
			_synth_flask(s)
		"floppy_box":
			_floppy_box(s)
		"pot_succulent":
			_pot_succulent(s)
		"moss_tray":
			_moss_tray(s)
		"cup_plant":
			_cup_plant(s)
		"candle_stub":
			_candle_stub(s)
		"toothbrush_cup":
			_toothbrush_cup(s)
		"playing_cards":
			_playing_cards(s)
		"fish_food":
			_fish_food(s)
		"radio":
			_radio(s)
		"arcade":
			_arcade(s)
		"fern_pot":
			_fern(s)
		"shoe_rack":
			_shoe_rack(s)
		"aquarium":
			_aquarium(s)
		"locker_bank":
			_lockers(s)
		"battery_rack":
			_battery_rack(s)
		"workbench":
			_workbench(s)
		_:
			return false
	return true


static func _rot(axis: Vector3, ang: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(axis, ang), at)


static func _yaw(ang: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, ang), at)


# --- cloth ---------------------------------------------------------------------------

## A shirt or sheet thrown down: a soft slab sagging over whatever is under it, with a sleeve trailing off.
static func _garment(s, key: String, c: Vector3, size: Vector3, yaw: float, tilt: float, sleeve: float) -> void:
	s.within(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt), c), func() -> void:
		s.rbox(key, Vector3.ZERO, size, minf(size.y * 0.48, 0.035), 1, Vector3(0, size.y * 0.35, 0))
		if sleeve != 0.0:
			var x := size.x * 0.5 * signf(sleeve)
			s.tube(key, [Vector3(x * 0.8, 0.0, -size.z * 0.15), Vector3(x + sleeve * 0.35, -0.01, size.z * 0.05),
				Vector3(x + sleeve * 0.6, -size.y * 0.4, size.z * 0.3)], 0.024, 6))


static func _laundry(s) -> void:
	# 0.45 x 0.4 x 0.22: jeans folded under, a shirt slumped over them, a hoodie on top, a sock and a towel corner
	s.rbox("fabric_ink", Vector3(0, 0.05, 0), Vector3(0.38, 0.1, 0.3), 0.04, 1, Vector3(0, 0.02, 0.01))
	s.tube("fabric_ink", [Vector3(0.12, 0.02, 0.1), Vector3(0.17, 0.02, 0.16), Vector3(0.12, 0.018, 0.19)], 0.032, 6)
	_garment(s, "sheet", Vector3(-0.02, 0.12, 0.0), Vector3(0.32, 0.05, 0.26), 0.35, 0.08, -0.12)
	_garment(s, "fabric_wine", Vector3(0.03, 0.165, -0.02), Vector3(0.24, 0.06, 0.2), -0.25, -0.06, 0.1)
	s.rbox("fabric_wine", Vector3(0.03, 0.2, -0.07), Vector3(0.12, 0.035, 0.07), 0.016, 1, Vector3(0, 0.01, 0))   # its hood
	s.tube("fabric_sand", [Vector3(-0.19, 0.012, 0.12), Vector3(-0.13, 0.012, 0.17), Vector3(-0.1, 0.014, 0.17)], 0.015, 5)
	s.rbox("towel", Vector3(-0.15, 0.035, -0.14), Vector3(0.13, 0.07, 0.09), 0.03, 1, Vector3(0, 0.01, 0))


static func _towels(s) -> void:
	# 0.35 x 0.28 x 0.16: two folded towels, the top one tossed askew with a corner hanging off
	s.rbox("towel", Vector3(0, 0.035, 0), Vector3(0.3, 0.07, 0.22), 0.03, 1, Vector3(0, 0.01, 0))
	for k in 2:
		s.cbox("sheet", Vector3(0, 0.022 + float(k) * 0.023, 0.111), Vector3(0.27, 0.004, 0.003), 0.0)   # fold lines
	s.within(_yaw(0.3, Vector3(0.01, 0.1, 0.0)), func() -> void:
		s.rbox("fabric_teal", Vector3.ZERO, Vector3(0.22, 0.06, 0.15), 0.028, 1, Vector3(0, 0.012, 0))
		s.cbox("fabric_teal", Vector3(0.0, -0.025, 0.08), Vector3(0.2, 0.06, 0.012), 0.004, true))


# --- books and paper -----------------------------------------------------------------

## A closed book lying flat: boards, spine, a page block set in on three sides.
static func _book(s, c: Vector3, size: Vector3, yaw: float, cover: String) -> void:
	s.within(_yaw(yaw, c), func() -> void:
		var t := 0.004
		s.cbox(cover, Vector3(0, -size.y * 0.5 + t * 0.5, 0), Vector3(size.x, t, size.z), 0.0)
		s.cbox(cover, Vector3(0, size.y * 0.5 - t * 0.5, 0), Vector3(size.x, t, size.z), 0.0)
		s.cyl(cover, Vector3(-size.x * 0.5 + 0.004, 0, -size.z * 0.5), Vector3(-size.x * 0.5 + 0.004, 0, size.z * 0.5),
			size.y * 0.5, size.y * 0.5, 6, 2)
		s.cbox("sheet", Vector3(0.002, 0, 0), Vector3(size.x - 0.012, size.y - t * 2.0, size.z - 0.008), 0.0))


static func _books(s) -> void:
	# 0.18 x 0.14 x 0.12
	_book(s, Vector3(0, 0.017, 0), Vector3(0.16, 0.034, 0.12), 0.0, "fabric_ink")
	_book(s, Vector3(0.005, 0.046, -0.002), Vector3(0.15, 0.024, 0.11), 0.08, "fabric_wine")
	_book(s, Vector3(-0.004, 0.07, 0.003), Vector3(0.13, 0.022, 0.1), -0.12, "fabric_olive")
	_book(s, Vector3(0.006, 0.094, 0.0), Vector3(0.12, 0.026, 0.09), 0.2, "fabric_sand")


static func _note(s, w: float, d: float, key: String) -> void:
	# folded once and opened a little, so it stands off the table like a tent
	var lift := 0.012
	var half := d * 0.5
	var ang := atan2(lift, half)
	for side: float in [-1.0, 1.0]:
		s.within(_rot(Vector3.RIGHT, ang * side, Vector3(0, lift * 0.5 + 0.001, side * half * 0.5)), func() -> void:
			s.cbox(key, Vector3.ZERO, Vector3(w, 0.003, half + 0.002), 0.0))
	s.cbox("dark", Vector3(-w * 0.2, lift * 0.5 + 0.0025, half * 0.45), Vector3(w * 0.45, 0.003, 0.004), 0.0)


static func _terminal(s) -> void:
	# 0.22 x 0.14 x 0.06: a rugged handheld with rubber corners, a sunk screen and a thumb pad
	s.rbox("dark", Vector3(0, 0.018, 0), Vector3(0.19, 0.03, 0.11), 0.01, 2)
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.rbox("rubber", Vector3(ex * 0.088, 0.018, ez * 0.048), Vector3(0.026, 0.034, 0.024), 0.008, 1)
	s.frame_flat("metal", Vector3(-0.02, 0.034, 0), 0.118, 0.076, 0.006, 0.003)
	s.cbox("screen", Vector3(-0.02, 0.034, 0), Vector3(0.106, 0.003, 0.064), 0.0)
	for k in 3:
		s.cyl("metal", Vector3(0.068, 0.033, -0.025 + float(k) * 0.025), Vector3(0.068, 0.037, -0.025 + float(k) * 0.025), 0.007, 0.006, 6, 1)
	s.cyl("rubber", Vector3(-0.095, 0.03, -0.03), Vector3(-0.115, 0.04, -0.04), 0.004, 0.004, 4, 1)   # stub aerial


# --- containers ------------------------------------------------------------------------

static func _bucket(s) -> void:
	# 0.22 x 0.22 x 0.24: a dented steel pail, rolled rim, wire handle resting to one side, dark water inside
	s.lathe("metal", Vector3.ZERO, [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.08, 0.01), Vector2(0.088, 0.08),
		Vector2(0.086, 0.085), Vector2(0.1, 0.19), Vector2(0.105, 0.2)], 12)
	s.lathe("metal", Vector3.ZERO, [Vector2(0.105, 0.2), Vector2(0.098, 0.205), Vector2(0.094, 0.19), Vector2(0.075, 0.03)], 12)
	s.cyl("dark", Vector3(0, 0.11, 0), Vector3(0, 0.12, 0), 0.087, 0.087, 12, 1)
	for ex: float in [-1.0, 1.0]:
		s.cyl("metal", Vector3(ex * 0.104, 0.175, 0), Vector3(ex * 0.11, 0.175, 0), 0.012, 0.012, 6, 2)
	var pts: Array = []
	for k in 7:
		var a := PI * float(k) / 6.0
		pts.append(Vector3(-cos(a) * 0.106, 0.175 + sin(a) * 0.045, sin(a) * 0.08))
	s.tube("dark", pts, 0.0035, 4)


static func _coil(s) -> void:
	# 0.16 x 0.16 x 0.05: three loose turns of cable, a plug left trailing
	for turn in 3:
		var r := 0.058 - float(turn) * 0.006
		var pts: Array = []
		for k in 13:
			var a := TAU * float(k) / 12.0 + float(turn) * 0.7
			pts.append(Vector3(cos(a) * r + float(turn) * 0.004, 0.008 + float(turn) * 0.009 + sin(a * 2.0) * 0.002, sin(a) * r))
		s.tube("dark", pts, 0.0065, 5)
	s.tube("dark", [Vector3(0.05, 0.026, 0.03), Vector3(0.068, 0.012, 0.05), Vector3(0.07, 0.008, 0.07)], 0.0065, 5)
	s.cbox("plastic", Vector3(0.07, 0.01, 0.073), Vector3(0.022, 0.016, 0.016), 0.003)
	for ex: float in [-1.0, 1.0]:
		s.cbox("metal", Vector3(0.07 + ex * 0.005, 0.01, 0.075), Vector3(0.003, 0.006, 0.012), 0.0)


static func _bottle(s, c: Vector3, key: String, h: float, r: float, cap: String) -> void:
	s.lathe(key, c, [Vector2(0, 0), Vector2(r * 0.9, 0), Vector2(r, 0.006), Vector2(r, h * 0.58), Vector2(r * 0.85, h * 0.68),
		Vector2(r * 0.36, h * 0.8), Vector2(r * 0.34, h * 0.95)], 8)
	s.cyl(cap, c + Vector3(0, h * 0.94, 0), c + Vector3(0, h, 0), r * 0.4, r * 0.38, 8, 1)


static func _beer_pack(s) -> void:
	# 0.22 x 0.16 x 0.22: four brown bottles in a card carrier (one gone, its slot empty), carry handle on top
	var slots: Array = [Vector3(-0.05, 0, -0.035), Vector3(0.05, 0, -0.035), Vector3(-0.05, 0, 0.035), Vector3(0.05, 0, 0.035)]
	for k in 3:
		_bottle(s, slots[k] + Vector3(0, 0.004, 0), "smoked", 0.2, 0.029, METAL)
	for ez: float in [-1.0, 1.0]:
		s.cbox("fabric_sand", Vector3(0, 0.05, ez * 0.073), Vector3(0.205, 0.1, 0.004), 0.0)
	for ex: float in [-1.0, 1.0]:
		s.cbox("fabric_sand", Vector3(ex * 0.101, 0.05, 0), Vector3(0.004, 0.1, 0.146), 0.0)
	s.cbox("fabric_sand", Vector3(0, 0.002, 0), Vector3(0.205, 0.004, 0.146), 0.0)
	s.cbox("fabric_sand", Vector3(0, 0.1, 0), Vector3(0.004, 0.2, 0.146), 0.0)       # the middle divider and handle
	s.cbox("dark", Vector3(0, 0.17, 0), Vector3(0.006, 0.02, 0.06), 0.0)             # the hand hole
	s.cbox("fabric_wine", Vector3(0, 0.06, 0.0755), Vector3(0.14, 0.05, 0.003), 0.0)  # printed band


static func _bag(s) -> void:
	# 0.14 x 0.1 x 0.18: a kraft takeaway bag, top rolled down twice, a grease stain soaking through
	s.cyl("fabric_sand", Vector3(0, 0, 0), Vector3(0, 0.13, 0), 0.07, 0.066, 4, 1, 1.25)
	s.within(_yaw(PI * 0.25, Vector3.ZERO), func() -> void:
		s.cyl("fabric_sand", Vector3(0, 0.13, 0), Vector3(0, 0.15, 0), 0.068, 0.04, 4, 0, 1.25)
		s.rbox("fabric_sand", Vector3(0, 0.155, 0), Vector3(0.1, 0.02, 0.012), 0.006, 1, Vector3(0, 0.004, 0)))
	s.cbox("wood_dark", Vector3(0.015, 0.055, 0.0475), Vector3(0.05, 0.04, 0.003), 0.0)
	s.cbox("wood_dark", Vector3(0.032, 0.08, 0.0475), Vector3(0.02, 0.02, 0.003), 0.0)


static func _noodle_cup(s, at: Vector3, sticks: bool) -> void:
	s.lathe("fabric_sand", at, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.042, 0.004), Vector2(0.052, 0.1), Vector2(0.055, 0.105)], 12)
	s.lathe("fabric_wine", at, [Vector2(0.0455, 0.04), Vector2(0.05, 0.075)], 12)   # printed band
	s.lathe("sheet", at + Vector3(0, 0.105, 0), [Vector2(0.056, 0.0), Vector2(0.048, 0.006), Vector2(0, 0.008)], 12)   # foil lid
	if sticks:
		s.within(_rot(Vector3.FORWARD, 0.35, at + Vector3(0.0, 0.1, 0.0)), func() -> void:
			for k in 2:
				s.cyl("wood", Vector3(-0.004 + float(k) * 0.008, -0.02, 0.002), Vector3(-0.004 + float(k) * 0.009, 0.04, 0.003), 0.0025, 0.0018, 4, 1))


static func _noodle_stack(s) -> void:
	# 0.16 x 0.14 x 0.22: three empty cups jammed one in the next, the top one leaning
	s.lathe("fabric_sand", Vector3.ZERO, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.042, 0.004), Vector2(0.052, 0.1), Vector2(0.055, 0.105)], 12)
	s.lathe("fabric_wine", Vector3.ZERO, [Vector2(0.0455, 0.04), Vector2(0.05, 0.075)], 12)
	s.lathe("fabric_sand", Vector3(0, 0.035, 0), [Vector2(0.046, 0.06), Vector2(0.052, 0.1), Vector2(0.055, 0.105)], 12)
	s.within(_rot(Vector3.FORWARD, 0.12, Vector3(0.008, 0.07, 0)), func() -> void:
		s.lathe("fabric_sand", Vector3.ZERO, [Vector2(0.046, 0.06), Vector2(0.052, 0.1), Vector2(0.055, 0.105)], 12)
		s.lathe("fabric_wine", Vector3.ZERO, [Vector2(0.0475, 0.075), Vector2(0.05, 0.09)], 12)
		s.lathe("fabric_sand", Vector3(0, 0.105, 0), [Vector2(0.054, 0.0), Vector2(0.05, -0.004), Vector2(0.02, -0.03), Vector2(0, -0.032)], 12))


static func _pizza(s) -> void:
	# 0.32 x 0.32 x 0.05: a closed card box, lid bowed a little, a grease ring and a printed corner
	s.cbox("fabric_sand", Vector3(0, 0.017, 0), Vector3(0.3, 0.034, 0.3), 0.002)
	s.within(_rot(Vector3.RIGHT, 0.03, Vector3(0, 0.036, 0.15)), func() -> void:
		s.cbox("fabric_sand", Vector3(0, 0, -0.152), Vector3(0.302, 0.004, 0.305), 0.0)
		s.cbox("wood_dark", Vector3(0.05, 0.0025, -0.13), Vector3(0.12, 0.003, 0.09), 0.0)
		s.cbox("fabric_wine", Vector3(-0.09, 0.0025, -0.22), Vector3(0.08, 0.003, 0.06), 0.0))
	s.cbox("dark", Vector3(0, 0.03, 0.151), Vector3(0.08, 0.008, 0.003), 0.0)        # the finger notch


static func _teapot(s) -> void:
	# 0.16 x 0.12 x 0.14: a squat glazed pot, spout, bow handle and lid with a knob
	s.lathe("plastic", Vector3.ZERO, [Vector2(0, 0), Vector2(0.035, 0), Vector2(0.04, 0.006), Vector2(0.056, 0.035),
		Vector2(0.058, 0.055), Vector2(0.05, 0.08), Vector2(0.03, 0.094)], 12)
	s.lathe("dark", Vector3(0, 0.092, 0), [Vector2(0.032, 0.0), Vector2(0.028, 0.008), Vector2(0.012, 0.014), Vector2(0.008, 0.022), Vector2(0, 0.024)], 10)
	s.cyl("plastic", Vector3(0.045, 0.035, 0), Vector3(0.072, 0.072, 0), 0.012, 0.006, 6, 1)
	s.tube("dark", [Vector3(-0.035, 0.088, 0), Vector3(-0.055, 0.12, 0), Vector3(-0.01, 0.135, 0), Vector3(0.03, 0.12, 0), Vector3(0.035, 0.09, 0)], 0.004, 4)


static func _mug(s) -> void:
	# 0.12 x 0.12 x 0.12: a heavy mug with a loop handle and dregs inside
	s.lathe("plastic", Vector3.ZERO, [Vector2(0, 0), Vector2(0.033, 0), Vector2(0.036, 0.005), Vector2(0.038, 0.09), Vector2(0.036, 0.094)], 12)
	s.lathe("plastic", Vector3.ZERO, [Vector2(0.036, 0.094), Vector2(0.032, 0.09), Vector2(0.03, 0.02)], 12)
	s.cyl("wood_dark", Vector3(0, 0.03, 0), Vector3(0, 0.032, 0), 0.03, 0.03, 12, 1)
	var pts: Array = []
	for k in 6:
		var a := -PI * 0.5 + PI * float(k) / 5.0
		pts.append(Vector3(0.037 + cos(a) * 0.017, 0.05 + sin(a) * 0.024, 0))
	s.tube("plastic", pts, 0.006, 5)


static func _wine_glass(s) -> void:
	s.lathe("glass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.03, 0.003), Vector2(0.006, 0.008),
		Vector2(0.004, 0.07), Vector2(0.02, 0.085), Vector2(0.034, 0.115), Vector2(0.03, 0.155)], 10)
	s.lathe("glow_wine", Vector3.ZERO, [Vector2(0.018, 0.084), Vector2(0.028, 0.1), Vector2(0, 0.101)], 10)


# --- plants ----------------------------------------------------------------------------

static func _pot(s, h: float, r: float, key: String) -> void:
	s.lathe(key, Vector3.ZERO, [Vector2(0, 0), Vector2(r * 0.72, 0), Vector2(r * 0.76, 0.01), Vector2(r * 0.92, h * 0.82),
		Vector2(r, h * 0.84), Vector2(r, h), Vector2(r * 0.93, h)], 12)
	s.cyl("dark", Vector3(0, h - 0.025, 0), Vector3(0, h - 0.015, 0), r * 0.9, r * 0.9, 12, 1)    # soil


static func _cactus(s) -> void:
	# 0.22 x 0.22 x 0.5: a ribbed column with one raised arm, in a terracotta pot
	_pot(s, 0.12, 0.085, "rust")
	var prof: Array = [Vector2(0.03, 0.1), Vector2(0.042, 0.12), Vector2(0.046, 0.3), Vector2(0.04, 0.42), Vector2(0.02, 0.465), Vector2(0, 0.47)]
	s.lathe("plant", Vector3.ZERO, prof, 8)
	s.tube("plant", [Vector3(0.03, 0.24, 0), Vector3(0.07, 0.25, 0), Vector3(0.078, 0.3, 0), Vector3(0.078, 0.34, 0)], 0.022, 7)
	s.lathe("plant", Vector3(0.078, 0.34, 0), [Vector2(0.022, 0), Vector2(0.016, 0.02), Vector2(0, 0.026)], 7)
	s.tube("plant_dark", [Vector3(-0.03, 0.2, 0.0), Vector3(-0.058, 0.21, 0.01), Vector3(-0.064, 0.25, 0.01)], 0.016, 6)


static func _bonsai(s) -> void:
	# 0.32 x 0.26 x 0.45: a shallow glazed tray, a twisted trunk and three flat pads of leaves
	s.rbox("stone", Vector3(0, 0.035, 0), Vector3(0.28, 0.05, 0.2), 0.012, 2)
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cbox("stone", Vector3(ex * 0.11, 0.005, ez * 0.07), Vector3(0.03, 0.01, 0.03), 0.002)
	s.cbox("dark", Vector3(0, 0.06, 0), Vector3(0.25, 0.004, 0.17), 0.0)
	s.rbox("plant_dark", Vector3(0.06, 0.066, 0.04), Vector3(0.08, 0.012, 0.06), 0.006, 1, Vector3(0, 0.004, 0))    # moss
	s.tube("wood_dark", [Vector3(-0.01, 0.06, 0), Vector3(0.02, 0.13, 0.01), Vector3(-0.03, 0.2, -0.01), Vector3(-0.01, 0.27, 0.0)], 0.018, 6)
	s.tube("wood_dark", [Vector3(-0.025, 0.19, -0.01), Vector3(-0.08, 0.23, 0.0), Vector3(-0.1, 0.27, 0.01)], 0.01, 4)
	s.tube("wood_dark", [Vector3(0.01, 0.15, 0.01), Vector3(0.07, 0.2, 0.0), Vector3(0.1, 0.24, -0.01)], 0.009, 4)
	s.clump("plant", Vector3(-0.09, 0.3, 0.01), Vector3(0.06, 0.035, 0.06), 1)
	s.clump("plant_dark", Vector3(0.09, 0.27, -0.01), Vector3(0.055, 0.03, 0.06), 2)
	s.clump("plant", Vector3(-0.005, 0.38, 0.0), Vector3(0.075, 0.045, 0.07), 3)


static func _tree(s) -> void:
	# 0.75 x 0.75 x 1.75: a fig in a big pot, the trunk forking into three, crowns of leaf clumps
	_pot(s, 0.34, 0.21, "stone")
	s.lathe("dark", Vector3.ZERO, [Vector2(0.205, 0.3), Vector2(0.18, 0.31), Vector2(0.05, 0.325), Vector2(0, 0.33)], 12)
	s.tube("wood_dark", [Vector3(0, 0.3, 0), Vector3(0.02, 0.6, 0.01), Vector3(-0.01, 0.85, 0)], 0.03, 7)
	s.tube("wood_dark", [Vector3(-0.01, 0.85, 0), Vector3(-0.08, 1.05, 0.04), Vector3(-0.14, 1.25, 0.06)], 0.018, 6)
	s.tube("wood_dark", [Vector3(-0.01, 0.85, 0), Vector3(0.08, 1.1, -0.03), Vector3(0.12, 1.32, -0.06)], 0.02, 6)
	s.tube("wood_dark", [Vector3(-0.01, 0.85, 0), Vector3(0.0, 1.15, 0.05), Vector3(0.02, 1.45, 0.02)], 0.016, 6)
	s.clump("plant", Vector3(-0.13, 1.3, 0.09), Vector3(0.24, 0.2, 0.24), 1)
	s.clump("plant_dark", Vector3(0.13, 1.36, -0.08), Vector3(0.23, 0.21, 0.23), 2)
	s.clump("plant", Vector3(0.03, 1.54, 0.03), Vector3(0.25, 0.2, 0.25), 3)
	s.clump("plant_dark", Vector3(-0.02, 1.16, -0.1), Vector3(0.2, 0.15, 0.2), 4)


# --- decor -----------------------------------------------------------------------------

static func _candle(s, at: Vector3, h: float, r: float) -> void:
	# a pillar candle burnt down unevenly, wax run down one side, a wick and a small flame
	s.lathe("fabric_sand", at, [Vector2(0, 0), Vector2(r, 0), Vector2(r, h * 0.9), Vector2(r * 0.94, h), Vector2(r * 0.6, h * 0.97), Vector2(0, h * 0.95)], 10)
	s.cyl("fabric_sand", at + Vector3(r * 0.92, h * 0.5, 0), at + Vector3(r * 0.95, h * 0.98, 0), r * 0.22, r * 0.18, 5, 1)
	s.cyl("dark", at + Vector3(0, h * 0.95, 0), at + Vector3(0, h + 0.012, 0), 0.0025, 0.002, 4, 0)
	s.lathe("glow_amber", at + Vector3(0, h + 0.008, 0), [Vector2(0, 0), Vector2(0.008, 0.008), Vector2(0.006, 0.02), Vector2(0, 0.032)], 6)


static func _candles(s) -> void:
	# 0.24 x 0.22 x 0.24: three pillars on an iron dish
	s.lathe(METAL, Vector3.ZERO, [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.11, 0.012), Vector2(0.112, 0.016), Vector2(0, 0.016)], 14)
	_candle(s, Vector3(-0.055, 0.016, 0.01), 0.12, 0.032)
	_candle(s, Vector3(0.05, 0.016, 0.035), 0.165, 0.03)
	_candle(s, Vector3(0.0, 0.016, -0.06), 0.08, 0.028)


static func _trophy(s) -> void:
	# 0.18 x 0.18 x 0.34: a stepped wooden base, a column and a two-handled cup
	s.lathe("wood_dark", Vector3.ZERO, [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.075, 0.035), Vector2(0.06, 0.04), Vector2(0.06, 0.06), Vector2(0, 0.06)], 4)
	s.cbox(METAL, Vector3(0, 0.035, 0.053), Vector3(0.06, 0.018, 0.003), 0.0)       # the plate
	s.lathe(METAL, Vector3(0, 0.06, 0), [Vector2(0, 0), Vector2(0.025, 0), Vector2(0.012, 0.02), Vector2(0.009, 0.1), Vector2(0.016, 0.115),
		Vector2(0.008, 0.13), Vector2(0.03, 0.15), Vector2(0.052, 0.21), Vector2(0.056, 0.26), Vector2(0.05, 0.262)], 12)
	for ex: float in [-1.0, 1.0]:
		s.tube(METAL, [Vector3(ex * 0.045, 0.31, 0), Vector3(ex * 0.08, 0.3, 0), Vector3(ex * 0.08, 0.255, 0), Vector3(ex * 0.04, 0.23, 0)], 0.005, 5)


static func _statue(s) -> void:
	# 0.32 x 0.32 x 0.8: a plaster figure on a block, arms folded, head bowed a little, chipped
	s.rbox("stone", Vector3(0, 0.05, 0), Vector3(0.26, 0.1, 0.26), 0.01, 2)
	s.lathe("plaster_raw", Vector3(0, 0.1, 0), [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.07, 0.12), Vector2(0.062, 0.3), Vector2(0.075, 0.42),
		Vector2(0.085, 0.5), Vector2(0.07, 0.56), Vector2(0.03, 0.58), Vector2(0.025, 0.6), Vector2(0, 0.6)], 10, 1.3)
	s.within(_rot(Vector3.RIGHT, 0.15, Vector3(0, 0.75, 0.01)), func() -> void:
		s.lathe("plaster_raw", Vector3.ZERO, [Vector2(0, -0.05), Vector2(0.04, -0.045), Vector2(0.05, -0.01), Vector2(0.045, 0.03), Vector2(0.025, 0.05), Vector2(0, 0.055)], 10))
	for ex: float in [-1.0, 1.0]:
		s.tube("plaster_raw", [Vector3(ex * 0.075, 0.64, -0.01), Vector3(ex * 0.085, 0.54, 0.03), Vector3(-ex * 0.02, 0.52, 0.07)], 0.022, 6)
	s.cbox("dark", Vector3(0.04, 0.4, 0.06), Vector3(0.03, 0.04, 0.004), 0.0)       # a chip off the robe


static func _toolbox(s) -> void:
	# 0.6 x 0.32 x 0.4 (top at 0.32): a rusty steel box, a pressed rib, the lid's hinge and two latches, a fold-down handle
	s.rbox("rust", Vector3(0, 0.12, 0), Vector3(0.55, 0.22, 0.27), 0.012, 2)
	s.rbox("rust", Vector3(0, 0.275, 0), Vector3(0.56, 0.08, 0.28), 0.014, 2)
	s.cbox("dark", Vector3(0, 0.233, 0), Vector3(0.565, 0.006, 0.285), 0.0)          # lid seam
	s.cbox("rust", Vector3(0, 0.11, 0.137), Vector3(0.48, 0.02, 0.006), 0.003)       # pressed rib
	s.cyl("metal", Vector3(-0.27, 0.235, -0.14), Vector3(0.27, 0.235, -0.14), 0.007, 0.007, 6, 2)
	for ex: float in [-1.0, 1.0]:
		s.cbox("metal", Vector3(ex * 0.18, 0.235, 0.141), Vector3(0.05, 0.05, 0.008), 0.003)
		s.cbox("dark", Vector3(ex * 0.18, 0.225, 0.146), Vector3(0.03, 0.012, 0.004), 0.0)
		s.cbox("metal", Vector3(ex * 0.1, 0.322, 0), Vector3(0.03, 0.018, 0.05), 0.003)
	s.tube("dark", [Vector3(-0.1, 0.33, 0), Vector3(-0.09, 0.365, 0), Vector3(0.09, 0.365, 0), Vector3(0.1, 0.33, 0)], 0.011, 6)


static func _go_bag(s) -> void:
	# 0.35 x 0.22 x 0.28: a canvas duffel, half zipped, a shirt pushed in the gap, straps slack on the floor
	s.within(_rot(Vector3.FORWARD, PI * 0.5, Vector3(0, 0.1, 0)), func() -> void:
		s.lathe("fabric_ink", Vector3(0, -0.15, 0), [Vector2(0, 0), Vector2(0.06, 0.004), Vector2(0.09, 0.03), Vector2(0.098, 0.07),
			Vector2(0.1, 0.15), Vector2(0.098, 0.23), Vector2(0.09, 0.27), Vector2(0.06, 0.296), Vector2(0, 0.3)], 10, 1.0))
	s.cyl("dark", Vector3(-0.14, 0.198, 0), Vector3(0.04, 0.198, 0), 0.004, 0.004, 4, 0)    # zip
	s.rbox("fabric_sand", Vector3(0.085, 0.19, 0.0), Vector3(0.1, 0.05, 0.08), 0.02, 1, Vector3(0, 0.01, 0))
	s.cbox("metal", Vector3(0.04, 0.2, 0.008), Vector3(0.012, 0.006, 0.02), 0.0)       # zip pull
	for ex: float in [-1.0, 1.0]:
		s.tube("fabric_ink", [Vector3(ex * 0.06, 0.19, -0.06), Vector3(ex * 0.07, 0.24, -0.03), Vector3(ex * 0.07, 0.26, 0.02), Vector3(ex * 0.065, 0.2, 0.07)], 0.009, 5)
	s.tube("dark", [Vector3(-0.15, 0.06, 0.07), Vector3(-0.16, 0.01, 0.09), Vector3(-0.1, 0.006, 0.105), Vector3(-0.02, 0.006, 0.1)], 0.006, 4)
	s.cbox("dark", Vector3(-0.11, 0.022, 0.08), Vector3(0.08, 0.04, 0.05), 0.006)      # a pouch beside it


static func _slat_crate(s, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cbox("wood_dark", c + Vector3(ex * (h.x - 0.022), 0, ez * (h.z - 0.022)), Vector3(0.04, size.y, 0.04), 0.003)
	var n := 2
	for k in n:
		var y := -h.y + size.y * (float(k) + 0.5) / float(n)
		var sh := size.y / float(n) - 0.02
		for ez: float in [-1.0, 1.0]:
			s.cbox("wood", c + Vector3(0, y, ez * (h.z - 0.008)), Vector3(size.x - 0.05, sh, 0.016), 0.003)
		for ex: float in [-1.0, 1.0]:
			s.cbox("wood", c + Vector3(ex * (h.x - 0.008), y, 0), Vector3(0.016, sh, size.z - 0.05), 0.003)
	s.cbox("wood", c + Vector3(0, h.y - 0.01, 0), Vector3(size.x - 0.01, 0.02, size.z - 0.01), 0.003)


static func _crates(s) -> void:
	# 0.85 x 0.55 x 0.65: a slatted crate, a ribbed steel case beside it, a plastic crate across the top
	_slat_crate(s, Vector3(-0.15, 0.175, 0), Vector3(0.45, 0.35, 0.4))
	s.cbox("sheet", Vector3(-0.08, 0.2, 0.201), Vector3(0.14, 0.09, 0.003), 0.0)       # a shipping label
	s.within(_yaw(0.05, Vector3(0.25, 0.0, 0.05)), func() -> void:
		s.rbox("rust", Vector3(0, 0.15, 0), Vector3(0.32, 0.3, 0.34), 0.02, 2)
		for k in 3:
			s.cbox("rust", Vector3(0, 0.06 + float(k) * 0.09, 0.172), Vector3(0.28, 0.016, 0.008), 0.003)
		s.cbox("hazard", Vector3(-0.07, 0.24, 0.173), Vector3(0.1, 0.04, 0.003), 0.0)
		s.tube("dark", [Vector3(0.16, 0.24, -0.04), Vector3(0.17, 0.25, 0), Vector3(0.16, 0.24, 0.04)], 0.008, 4))
	s.within(_yaw(-0.06, Vector3(-0.14, 0.35, 0)), func() -> void:
		var w := 0.4
		var d := 0.32
		var t := 0.022
		s.cbox("cabinet", Vector3(0, 0.012, 0), Vector3(w, 0.024, d), 0.004)
		for ez: float in [-1.0, 1.0]:
			s.cbox("cabinet", Vector3(0, 0.14, ez * (d * 0.5 - t * 0.5)), Vector3(w, 0.26, t), 0.005)
			for k in 2:
				s.cbox("dark", Vector3(-0.08 + float(k) * 0.16, 0.12, ez * (d * 0.5 - t * 0.5)), Vector3(0.07, 0.11, t + 0.004), 0.0)
		for ex: float in [-1.0, 1.0]:
			s.cbox("cabinet", Vector3(ex * (w * 0.5 - t * 0.5), 0.14, 0), Vector3(t, 0.26, d - t * 2.0), 0.005)
			s.cbox("dark", Vector3(ex * (w * 0.5 - t * 0.5), 0.22, 0), Vector3(t + 0.004, 0.03, 0.1), 0.0))


static func _shrine(s) -> void:
	# 0.4 x 0.28 x 0.45: a little wooden house shrine on a stand: roof, posts, a photo, two cups, a candle, incense
	s.rbox("wood_dark", Vector3(0, 0.07, 0), Vector3(0.34, 0.14, 0.24), 0.01, 2)
	s.cbox("wood", Vector3(0, 0.145, 0), Vector3(0.36, 0.014, 0.26), 0.004)
	s.cbox("wood_dark", Vector3(0, 0.27, -0.1), Vector3(0.3, 0.24, 0.02), 0.004)     # the back
	for ex: float in [-1.0, 1.0]:
		s.cyl("wood", Vector3(ex * 0.14, 0.152, 0.07), Vector3(ex * 0.14, 0.37, 0.07), 0.009, 0.009, 6, 0)
		s.cyl("wood", Vector3(ex * 0.14, 0.152, -0.08), Vector3(ex * 0.14, 0.37, -0.08), 0.009, 0.009, 6, 0)
		s.within(_rot(Vector3.FORWARD, ex * 0.42, Vector3(ex * 0.085, 0.4, -0.005)), func() -> void:
			s.cbox("wood_dark", Vector3.ZERO, Vector3(0.21, 0.014, 0.25), 0.004))
	s.cyl("wood", Vector3(0, 0.44, -0.13), Vector3(0, 0.44, 0.12), 0.01, 0.01, 6, 2)  # ridge
	s.cbox("wood", Vector3(0, 0.36, 0.07), Vector3(0.3, 0.02, 0.016), 0.003)         # lintel
	s.frame("wood_dark", Vector3(0, 0.25, -0.087), 0.09, 0.12, 0.012, 0.008, 0.002)  # the photo
	s.cbox("sheet", Vector3(0, 0.25, -0.088), Vector3(0.066, 0.096, 0.003), 0.0)
	for ex: float in [-1.0, 1.0]:
		s.lathe("plastic", Vector3(ex * 0.08, 0.152, 0.0), [Vector2(0, 0), Vector2(0.014, 0), Vector2(0.02, 0.03), Vector2(0.018, 0.032)], 8)
	s.lathe("fabric_sand", Vector3(0.05, 0.152, 0.06), [Vector2(0, 0), Vector2(0.012, 0), Vector2(0.012, 0.045), Vector2(0, 0.045)], 6)
	s.lathe("glow_amber", Vector3(0.05, 0.2, 0.06), [Vector2(0, 0), Vector2(0.006, 0.006), Vector2(0, 0.022)], 6)
	s.lathe("dark", Vector3(-0.04, 0.152, 0.065), [Vector2(0, 0), Vector2(0.025, 0), Vector2(0.03, 0.02), Vector2(0.028, 0.022)], 8)
	for k in 3:
		s.cyl("wood_dark", Vector3(-0.045 + float(k) * 0.005, 0.165, 0.065), Vector3(-0.05 + float(k) * 0.01, 0.24, 0.06 + float(k) * 0.005), 0.0015, 0.0015, 3, 0)
	s.cyl("glow_pink", Vector3(-0.115, 0.31, 0.08), Vector3(-0.115, 0.345, 0.08), 0.014, 0.012, 6, 2)   # a small paper lamp


# --- stands -------------------------------------------------------------------------

static func _closed_umbrella(s, foot: Vector3, top: Vector3, cloth: String) -> void:
	var up := (top - foot).normalized()
	var ln := foot.distance_to(top)
	var basis := Basis(Quaternion(Vector3.UP, up))   # lathe works along y: turn y onto `up`
	s.within(Transform3D(basis, foot), func() -> void:
		s.cyl("dark", Vector3(0, 0, 0), Vector3(0, 0.02, 0), 0.004, 0.006, 5, 1)    # ferrule
		s.lathe(cloth, Vector3.ZERO, [Vector2(0.006, 0.02), Vector2(0.024, ln * 0.2), Vector2(0.03, ln * 0.45), Vector2(0.018, ln * 0.62),
			Vector2(0.009, ln * 0.68)], 7)
		s.cyl(cloth, Vector3(0.026, ln * 0.32, 0), Vector3(0.026, ln * 0.4, 0), 0.008, 0.008, 4, 2)   # the strap
		s.cyl("dark", Vector3(0, ln * 0.68, 0), Vector3(0, ln * 0.86, 0), 0.006, 0.006, 5, 0)
		var hook: Array = []
		for k in 6:
			var a := PI * float(k) / 5.0
			hook.append(Vector3(-0.025 + cos(a) * 0.025, ln * 0.86 + sin(a) * 0.03, 0))
		s.tube("wood_dark", hook, 0.008, 5))


static func _umbrellas(s) -> void:
	# 0.25 x 0.25 x 0.9: a ribbed steel cylinder, a drip tray, two furled umbrellas leaning in it
	s.lathe("metal", Vector3.ZERO, [Vector2(0, 0), Vector2(0.11, 0), Vector2(0.115, 0.01), Vector2(0.115, 0.018), Vector2(0.095, 0.022)], 12)
	s.lathe(METAL, Vector3.ZERO, [Vector2(0.085, 0.02), Vector2(0.09, 0.03), Vector2(0.09, 0.42), Vector2(0.095, 0.43), Vector2(0.095, 0.45)], 12)
	s.lathe(METAL, Vector3.ZERO, [Vector2(0.095, 0.45), Vector2(0.086, 0.452), Vector2(0.084, 0.3)], 12)
	for k in 2:
		s.lathe("dark", Vector3(0, 0.15 + float(k) * 0.15, 0), [Vector2(0.091, 0), Vector2(0.092, 0.008)], 12)
	_closed_umbrella(s, Vector3(-0.02, 0.03, 0.01), Vector3(-0.06, 0.85, -0.02), "fabric_ink")
	_closed_umbrella(s, Vector3(0.03, 0.03, -0.02), Vector3(0.07, 0.78, 0.03), "fabric_wine")


static func _coat_rack(s) -> void:
	# 0.4 x 0.4 x 1.6: a turned pole on three feet, six pegs, a coat hung on one and a cap on another
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		s.tube("wood_dark", [Vector3(0, 0.12, 0), d * 0.1 + Vector3(0, 0.05, 0), d * 0.18 + Vector3(0, 0.012, 0)], 0.016, 6)
		s.cyl("dark", d * 0.18, d * 0.18 + Vector3(0, 0.014, 0), 0.02, 0.02, 6, 1)
	s.lathe("wood", Vector3.ZERO, [Vector2(0.03, 0.08), Vector2(0.035, 0.14), Vector2(0.022, 0.2), Vector2(0.02, 1.3),
		Vector2(0.03, 1.34), Vector2(0.02, 1.38), Vector2(0.018, 1.5), Vector2(0.03, 1.53), Vector2(0.03, 1.56), Vector2(0.012, 1.59), Vector2(0, 1.6)], 8)
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		var y := 1.42 if k % 2 == 0 else 1.32
		s.tube("wood_dark", [d * 0.02 + Vector3(0, y, 0), d * 0.1 + Vector3(0, y + 0.02, 0), d * 0.13 + Vector3(0, y + 0.07, 0)], 0.011, 5)
		s.cyl("wood_dark", d * 0.13 + Vector3(0, y + 0.07, 0), d * 0.13 + Vector3(0, y + 0.085, 0), 0.016, 0.012, 5, 1)
	# a coat on the peg facing +z: shoulders, a body falling to mid-pole, a sleeve hanging in front
	var c := Vector3(0, 1.12, 0.09)
	s.rbox("fabric_ink", c + Vector3(0, 0.22, -0.02), Vector3(0.3, 0.08, 0.12), 0.035, 1, Vector3(0, 0.02, 0))
	s.lathe("fabric_ink", c + Vector3(0, -0.42, -0.02), [Vector2(0.078, 0), Vector2(0.074, 0.2), Vector2(0.07, 0.5), Vector2(0.07, 0.62), Vector2(0.035, 0.66)], 8, 1.9)
	s.tube("fabric_ink", [c + Vector3(0.13, 0.2, 0.0), c + Vector3(0.14, -0.05, 0.05), c + Vector3(0.12, -0.3, 0.06)], 0.035, 6)
	s.rbox("fabric_ink", c + Vector3(0, 0.27, -0.06), Vector3(0.18, 0.05, 0.05), 0.02, 1)    # collar
	# a cap on the back peg
	var cap := Vector3(-0.092, 1.5, -0.092)
	s.lathe("fabric_olive", cap, [Vector2(0.075, 0), Vector2(0.074, 0.03), Vector2(0.05, 0.065), Vector2(0, 0.075)], 10)
	s.cbox("fabric_olive", cap + Vector3(0, 0.004, -0.07), Vector3(0.1, 0.006, 0.06), 0.003)


# --- bigger pieces ---------------------------------------------------------------------

static func _fern(s) -> void:
	# 0.45 x 0.45 x 0.7: a glazed pot, a fountain of fronds arching out over the rim
	_pot(s, 0.24, 0.15, "stone")
	s.blades("plant", Vector3(0, 0.22, 0), Vector3(0.21, 0.22, 0.21), 13)
	s.blades("plant_dark", Vector3(0, 0.22, 0), Vector3(0.15, 0.17, 0.15), 9)
	s.clump("plant_dark", Vector3(0, 0.27, 0), Vector3(0.08, 0.05, 0.08), 1)


static func _shoe(s, at: Vector3, yaw: float, key: String, boot: bool) -> void:
	s.within(_yaw(yaw, at), func() -> void:
		s.cbox("rubber", Vector3(0, 0.012, 0), Vector3(0.09, 0.024, 0.25), 0.0)
		s.cbox(key, Vector3(0, 0.045, 0.045), Vector3(0.082, 0.05, 0.15), 0.025)      # toe and vamp
		s.cbox(key, Vector3(0, 0.06 if not boot else 0.09, -0.07), Vector3(0.084, 0.08 if not boot else 0.15, 0.1), 0.0)   # heel / shaft
		s.cbox("dark", Vector3(0, 0.095 if not boot else 0.165, -0.065), Vector3(0.06, 0.006, 0.07), 0.0))     # the opening


static func _shoe_rack(s) -> void:
	# 0.85 x 0.35 x 0.45: a two-tier steel rack of round bars, three pairs and a boot on it
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cyl(METAL, Vector3(ex * 0.39, 0, ez * 0.14), Vector3(ex * 0.39, 0.42, ez * 0.14), 0.011, 0.011, 6, 1)
		s.cyl(METAL, Vector3(ex * 0.39, 0.42, -0.14), Vector3(ex * 0.39, 0.42, 0.14), 0.011, 0.011, 6, 0)
	for tier: float in [0.1, 0.3]:
		for k in 3:
			var z := -0.11 + float(k) * 0.11
			s.cyl(METAL, Vector3(-0.39, tier + (0.025 if k == 0 else 0.0), z), Vector3(0.39, tier + (0.025 if k == 0 else 0.0), z), 0.007, 0.007, 5, 0)
	_shoe(s, Vector3(-0.27, 0.107, 0.0), 0.0, "fabric_ink", false)
	_shoe(s, Vector3(-0.17, 0.107, 0.01), 0.06, "fabric_ink", false)
	_shoe(s, Vector3(0.12, 0.107, 0.0), -0.08, "wood_dark", false)
	_shoe(s, Vector3(0.22, 0.107, 0.0), 0.0, "wood_dark", false)
	_shoe(s, Vector3(0.25, 0.307, 0.0), 0.0, "wood_dark", true)


static func _aquarium(s) -> void:
	# 1.0 x 0.5 x 0.8: a cabinet stand, a steel-edged tank of murky water, gravel, weed, a rock, the lid with its tube
	s.cbox("wood_dark", Vector3(0, 0.07, 0), Vector3(0.96, 0.14, 0.46), 0.012)
	s.cbox("dark", Vector3(0, 0.07, 0.231), Vector3(0.004, 0.1, 0.004), 0.0)
	var tw := 0.92
	var td := 0.42
	var y0 := 0.14
	var y1 := 0.7
	s.cbox("dark", Vector3(0, y0 + 0.01, 0), Vector3(tw, 0.02, td), 0.003)
	s.cbox("rubber", Vector3(0, y0 + 0.04, 0), Vector3(tw - 0.03, 0.04, td - 0.03), 0.0)        # gravel
	var wy := (y0 + 0.06 + y1 - 0.04) * 0.5
	var wh := y1 - 0.04 - y0 - 0.06
	s.cbox("water", Vector3(0, wy, -td * 0.5 + 0.015), Vector3(tw - 0.02, wh, 0.01), 0.0)       # the lit back of the tank
	s.cbox("water", Vector3(0, y1 - 0.045, 0), Vector3(tw - 0.02, 0.01, td - 0.02), 0.0)        # the surface
	for ex: float in [-1.0, 1.0]:
		s.cbox("water", Vector3(ex * (tw * 0.5 - 0.012), wy, 0), Vector3(0.01, wh, td - 0.02), 0.0)   # the ends, seen through the glass
	s.blades("plant", Vector3(-0.3, y0 + 0.06, -0.08), Vector3(0.08, 0.2, 0.06), 7)
	s.blades("plant_dark", Vector3(0.32, y0 + 0.06, -0.1), Vector3(0.07, 0.17, 0.05), 6)
	s.clump("stone", Vector3(0.12, y0 + 0.1, -0.05), Vector3(0.09, 0.06, 0.07), 2)
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cbox(METAL, Vector3(ex * (tw * 0.5 - 0.008), (y0 + y1) * 0.5, ez * (td * 0.5 - 0.008)), Vector3(0.016, y1 - y0, 0.016), 0.0)
	s.frame_flat(METAL, Vector3(0, y1 - 0.01, 0), tw, td, 0.016, 0.02)
	s.cbox("dark", Vector3(0, y1 + 0.035, 0), Vector3(tw + 0.01, 0.07, td + 0.01), 0.012)   # the lid
	s.cyl("glow_warm", Vector3(-0.3, y1 + 0.0, 0.1), Vector3(0.3, y1 + 0.0, 0.1), 0.008, 0.008, 6, 1)
	s.cyl("dark", Vector3(0.42, y1 + 0.03, -0.17), Vector3(0.44, y1 + 0.09, -0.24), 0.006, 0.006, 4, 1)   # the pump's hose


static func _lockers(s) -> void:
	# 1.75 x 0.5 x 1.85: three dented steel lockers on a kick plate, vents, recessed doors, handles, keypads
	s.cbox("dark", Vector3(0, 0.04, 0.02), Vector3(1.66, 0.08, 0.42), 0.0)
	for i in 3:
		var x := -0.55 + float(i) * 0.55
		s.cbox("metal", Vector3(x, 0.95, 0), Vector3(0.5, 1.74, 0.46), 0.012)
		s.frame("dark", Vector3(x, 0.98, 0.232), 0.44, 1.6, 0.012, 0.006, 0.0)
		s.cbox("metal", Vector3(x, 0.98, 0.234), Vector3(0.41, 1.57, 0.012), 0.003)
		for k in 3:
			s.cbox("dark", Vector3(x, 1.62 + float(k) * 0.045, 0.241), Vector3(0.24, 0.014, 0.004), 0.0)
			if k < 2:
				s.cbox("dark", Vector3(x, 0.26 + float(k) * 0.045, 0.241), Vector3(0.24, 0.014, 0.004), 0.0)
		s.cbox("dark", Vector3(x + 0.15, 1.05, 0.248), Vector3(0.05, 0.14, 0.02), 0.0)
		s.cbox("glow_cyan", Vector3(x + 0.15, 1.15, 0.243), Vector3(0.022, 0.012, 0.004), 0.0)
		s.cbox("sheet", Vector3(x, 1.45, 0.242), Vector3(0.09, 0.05, 0.004), 0.0)       # the name card
	s.cbox("metal", Vector3(0.55, 1.2, 0.245), Vector3(0.18, 0.12, 0.02), 0.03)   # a dent
	s.cbox("sheet", Vector3(-0.62, 1.3, 0.243), Vector3(0.14, 0.2, 0.004), 0.0)        # a notice taped on


static func _battery(s, c: Vector3, w: float, key: String, led: String) -> void:
	s.cbox(key, c + Vector3(0, 0.1, 0), Vector3(w, 0.2, 0.26), 0.012)
	s.cbox("dark", c + Vector3(0, 0.21, 0), Vector3(w - 0.02, 0.02, 0.24), 0.004)
	for ex: float in [-1.0, 1.0]:
		s.cyl("metal", c + Vector3(ex * w * 0.3, 0.22, -0.06), c + Vector3(ex * w * 0.3, 0.245, -0.06), 0.012, 0.012, 6, 1)
	s.cbox("sheet", c + Vector3(-w * 0.2, 0.11, 0.131), Vector3(w * 0.4, 0.06, 0.003), 0.0)
	s.cbox(led, c + Vector3(w * 0.32, 0.16, 0.131), Vector3(0.018, 0.012, 0.004), 0.0)


static func _battery_rack(s) -> void:
	# 0.75 x 0.4 x 1.0: an angle-iron rack, three boards, salvaged cells wired together
	for ex: float in [-1.0, 1.0]:
		for ez: float in [-1.0, 1.0]:
			s.cbox(METAL, Vector3(ex * 0.35, 0.5, ez * 0.17), Vector3(0.035, 1.0, 0.035), 0.0)
	for y: float in [0.08, 0.5, 0.92]:
		s.cbox("wood", Vector3(0, y, 0), Vector3(0.72, 0.03, 0.36), 0.004)
		for ez: float in [-1.0, 1.0]:
			s.cbox(METAL, Vector3(0, y - 0.025, ez * 0.17), Vector3(0.7, 0.02, 0.02), 0.0)
	_battery(s, Vector3(-0.17, 0.095, 0), 0.3, "rust", "glow_amber")
	_battery(s, Vector3(0.17, 0.095, 0), 0.3, "metal", "glow_green")
	_battery(s, Vector3(-0.15, 0.515, 0), 0.34, "metal", "glow_green")
	s.cbox("plastic", Vector3(0.2, 0.585, 0.0), Vector3(0.2, 0.14, 0.2), 0.01)      # a charger
	s.cbox("screen_amber", Vector3(0.2, 0.6, 0.101), Vector3(0.1, 0.05, 0.003), 0.0)
	s.tube("dark", [Vector3(-0.06, 0.34, -0.06), Vector3(0.0, 0.36, -0.12), Vector3(0.11, 0.34, -0.06)], 0.008, 4)
	s.tube("fabric_wine", [Vector3(-0.27, 0.76, -0.06), Vector3(-0.3, 0.68, -0.15), Vector3(-0.3, 0.4, -0.15), Vector3(-0.25, 0.34, -0.08)], 0.008, 4)
	s.tube("dark", [Vector3(0.24, 0.66, -0.05), Vector3(0.3, 0.6, -0.14), Vector3(0.3, 0.38, -0.14), Vector3(0.27, 0.34, -0.06)], 0.008, 4)


static func _workbench(s) -> void:
	# 1.9 x 0.8 x 1.45 (top at 0.9): a thick scarred top, a steel drawer base, a pegboard with tools, a vise, a clamp lamp
	s.cbox("wood", Vector3(0, 0.86, 0), Vector3(1.8, 0.08, 0.7), 0.012)
	s.cbox("wood_dark", Vector3(0.3, 0.901, 0.1), Vector3(0.4, 0.003, 0.2), 0.0)       # a burn
	s.cbox("cabinet", Vector3(0, 0.41, -0.02), Vector3(1.7, 0.82, 0.6), 0.01)
	for i in 3:
		var x := -0.56 + float(i) * 0.56
		for k in 2:
			var y := 0.6 - float(k) * 0.34
			s.cbox("cabinet", Vector3(x, y, 0.285), Vector3(0.52, 0.31, 0.02), 0.004)
			s.cyl(METAL, Vector3(x - 0.08, y + 0.05, 0.302), Vector3(x + 0.08, y + 0.05, 0.302), 0.008, 0.008, 5, 1)
	s.cbox("dark", Vector3(0, 0.03, 0.27), Vector3(1.66, 0.06, 0.02), 0.0)
	# pegboard and tools
	s.cbox(METAL, Vector3(-0.35, 1.17, -0.31), Vector3(1.0, 0.52, 0.02), 0.004)
	for r in 4:
		s.cbox("dark", Vector3(-0.35, 0.96 + float(r) * 0.13, -0.299), Vector3(0.94, 0.006, 0.003), 0.0)
	s.tube("dark", [Vector3(-0.75, 1.3, -0.29), Vector3(-0.75, 1.05, -0.29)], 0.012, 5)                       # a screwdriver
	s.cbox("fabric_wine", Vector3(-0.75, 1.33, -0.29), Vector3(0.03, 0.08, 0.03), 0.0)
	s.cbox("rust", Vector3(-0.55, 1.18, -0.29), Vector3(0.04, 0.26, 0.012), 0.003)                           # a wrench
	s.cyl("rust", Vector3(-0.55, 1.33, -0.29), Vector3(-0.55, 1.33, -0.282), 0.035, 0.035, 6, 2)
	s.cbox("wood_dark", Vector3(-0.3, 1.15, -0.29), Vector3(0.035, 0.3, 0.03), 0.0)                       # a hammer
	s.cbox("dark", Vector3(-0.3, 1.3, -0.29), Vector3(0.14, 0.045, 0.04), 0.0)
	s.tube("dark", [Vector3(-0.1, 1.38, -0.29), Vector3(-0.02, 1.3, -0.285), Vector3(0.05, 1.32, -0.29), Vector3(0.0, 1.38, -0.29)], 0.008, 4)   # wire loop
	# the vice on the right front corner
	s.cbox("rust", Vector3(0.62, 0.93, 0.18), Vector3(0.2, 0.06, 0.16), 0.0)
	s.cbox("rust", Vector3(0.62, 0.99, 0.13), Vector3(0.22, 0.07, 0.05), 0.0)
	s.cbox("rust", Vector3(0.62, 0.99, 0.29), Vector3(0.22, 0.07, 0.04), 0.0)
	s.cyl(METAL, Vector3(0.62, 0.99, 0.31), Vector3(0.62, 0.99, 0.38), 0.01, 0.01, 6, 1)
	s.cyl(METAL, Vector3(0.55, 0.99, 0.38), Vector3(0.69, 0.99, 0.38), 0.008, 0.008, 5, 2)
	# a clamp lamp on the back edge
	s.cbox("dark", Vector3(0.1, 0.92, -0.31), Vector3(0.06, 0.04, 0.06), 0.0)
	s.tube(METAL, [Vector3(0.1, 0.94, -0.31), Vector3(0.12, 1.2, -0.26), Vector3(0.1, 1.3, -0.1)], 0.008, 5)
	s.within(_rot(Vector3.RIGHT, 0.6, Vector3(0.1, 1.3, -0.08)), func() -> void:
		s.lathe("dark", Vector3.ZERO, [Vector2(0.07, -0.08), Vector2(0.072, -0.075), Vector2(0.04, 0.0), Vector2(0.02, 0.02)], 8)
		s.cyl("glow_amber", Vector3(0, -0.03, 0), Vector3(0, -0.075, 0), 0.03, 0.05, 8, 1))


# --- tabletop clutter --------------------------------------------------------------------

static func _remote(s) -> void:
	# 0.05 x 0.14 x 0.02: a worn remote, rubber buttons, a dead red LED
	s.cbox("plastic", Vector3(0, 0.009, 0), Vector3(0.045, 0.018, 0.14), 0.006)
	for k in 3:
		for j in 2:
			s.cbox("rubber", Vector3(-0.009 + float(j) * 0.018, 0.019, -0.02 + float(k) * 0.022), Vector3(0.012, 0.004, 0.012), 0.0)
	s.cyl("fabric_wine", Vector3(0, 0.017, 0.045), Vector3(0, 0.021, 0.045), 0.008, 0.008, 8, 1)
	s.cbox("dark", Vector3(0, 0.012, -0.068), Vector3(0.02, 0.006, 0.004), 0.0)

static func _lighter(s) -> void:
	s.cbox("teal", Vector3(0, 0.028, 0), Vector3(0.024, 0.056, 0.012), 0.0045)
	s.cbox(METAL, Vector3(0, 0.062, 0), Vector3(0.022, 0.012, 0.011), 0.0)
	s.cyl("dark", Vector3(0.004, 0.07, -0.003), Vector3(0.004, 0.07, 0.003), 0.004, 0.004, 6, 2)

static func _chopsticks(s) -> void:
	for k in 2:
		var x := -0.006 + float(k) * 0.012
		s.cyl("wood", Vector3(x, 0.006, -0.075), Vector3(x + float(k) * 0.004, 0.006, 0.075), 0.004, 0.0025, 5, 2)
	s.cbox("plastic", Vector3(0, 0.005, -0.065), Vector3(0.03, 0.01, 0.018), 0.0)   # the rest

static func _magazine(s) -> void:
	s.within(_yaw(0.12, Vector3.ZERO), func() -> void:
		s.cbox("sheet", Vector3(0, 0.004, 0), Vector3(0.2, 0.008, 0.15), 0.0)
		s.cbox("fabric_wine", Vector3(0, 0.0085, 0), Vector3(0.2, 0.003, 0.15), 0.0)
		s.cbox("teal", Vector3(-0.05, 0.0105, 0.02), Vector3(0.07, 0.003, 0.09), 0.0)
		s.cbox("sheet", Vector3(0.096, 0.012, 0.0), Vector3(0.012, 0.006, 0.148), 0.0))   # the curl of the corner pages

static func _sock(s) -> void:
	s.tube("fabric_ink", [Vector3(-0.03, 0.012, -0.07), Vector3(-0.01, 0.014, -0.02), Vector3(0.02, 0.013, 0.02), Vector3(0.0, 0.012, 0.06)], 0.014, 6)
	s.rbox("fabric_ink", Vector3(-0.012, 0.012, 0.065), Vector3(0.05, 0.022, 0.035), 0.01, 1)

static func _cig_pack(s) -> void:
	s.cbox("sheet", Vector3(0, 0.04, 0), Vector3(0.055, 0.08, 0.022), 0.0)
	s.cbox("fabric_wine", Vector3(0, 0.025, 0.0115), Vector3(0.055, 0.03, 0.003), 0.0)
	s.within(_rot(Vector3.RIGHT, -1.1, Vector3(0, 0.08, -0.011)), func() -> void:   # the lid flipped open
		s.cbox("sheet", Vector3(0, 0.0, 0.011), Vector3(0.055, 0.004, 0.022), 0.0))
	for k in 3:
		s.cyl("fabric_sand", Vector3(-0.015 + float(k) * 0.015, 0.06, 0), Vector3(-0.015 + float(k) * 0.015, 0.088 - float(k % 2) * 0.008, 0), 0.0045, 0.0045, 5, 1)

static func _pill_bottle(s) -> void:
	s.lathe("gold", Vector3.ZERO, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.027, 0.075), Vector2(0, 0.075)], 10)
	s.cyl("sheet", Vector3(0, 0.02, 0), Vector3(0, 0.06, 0), 0.0275, 0.0275, 10, 0)
	s.cyl("enamel", Vector3(0, 0.075, 0), Vector3(0, 0.095, 0), 0.03, 0.029, 10, 1)

static func _spray(s) -> void:
	s.lathe("hazard", Vector3.ZERO, [Vector2(0, 0), Vector2(0.03, 0.002), Vector2(0.032, 0.012), Vector2(0.032, 0.13), Vector2(0.024, 0.148), Vector2(0.012, 0.152), Vector2(0, 0.152)], 10)
	s.cyl("rust", Vector3(0, 0.002, 0), Vector3(0, 0.03, 0), 0.0325, 0.0325, 10, 0)    # rust creeping up from the rim
	s.cyl("dark", Vector3(0, 0.15, 0), Vector3(0, 0.175, 0), 0.012, 0.011, 8, 1)
	s.cbox("dark", Vector3(0, 0.168, 0.012), Vector3(0.008, 0.006, 0.006), 0.0)

static func _tumbler(s) -> void:
	s.lathe("glass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.038, 0.012), Vector2(0.04, 0.1), Vector2(0.036, 0.1), Vector2(0.034, 0.016), Vector2(0, 0.016)], 10)
	s.cyl("wood", Vector3(0, 0.016, 0), Vector3(0, 0.035, 0), 0.034, 0.035, 10, 1)       # two fingers of something brown

static func _cigar_box(s) -> void:
	s.cbox("wood_dark", Vector3(0, 0.025, 0), Vector3(0.2, 0.05, 0.12), 0.005)
	s.within(_rot(Vector3.RIGHT, -0.35, Vector3(0, 0.05, -0.06)), func() -> void:
		s.cbox("wood_dark", Vector3(0, 0.004, 0.06), Vector3(0.2, 0.008, 0.12), 0.0)
		s.cbox("gold", Vector3(0, 0.009, 0.06), Vector3(0.08, 0.003, 0.05), 0.0))
	for k in 4:
		s.cyl("wood", Vector3(-0.07 + float(k) * 0.045, 0.045, -0.05), Vector3(-0.07 + float(k) * 0.045, 0.045, 0.05), 0.009, 0.009, 6, 1)

static func _tall_mug(s) -> void:
	s.lathe("enamel", Vector3.ZERO, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.042, 0.005), Vector2(0.042, 0.16), Vector2(0.037, 0.16), Vector2(0.036, 0.012), Vector2(0, 0.012)], 12)
	s.cyl("dark", Vector3(0, 0.14, 0), Vector3(0, 0.145, 0), 0.036, 0.036, 12, 1)
	s.tube("enamel", [Vector3(0.042, 0.13, 0), Vector3(0.068, 0.12, 0), Vector3(0.07, 0.06, 0), Vector3(0.042, 0.045, 0)], 0.007, 5)

static func _tea_glass(s) -> void:
	s.lathe("glass", Vector3(0, 0.012, 0), [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.02, 0.03), Vector2(0.03, 0.075), Vector2(0.027, 0.075), Vector2(0.018, 0.03), Vector2(0.023, 0.004), Vector2(0, 0.004)], 10)
	s.lathe("rust", Vector3(0, 0.016, 0), [Vector2(0, 0), Vector2(0.022, 0), Vector2(0.018, 0.028), Vector2(0.026, 0.06), Vector2(0, 0.06)], 10)
	s.lathe("brass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.048, 0.008), Vector2(0.046, 0.012), Vector2(0, 0.012)], 12)   # the saucer

static func _notebook(s) -> void:
	s.cbox("ink", Vector3(0, 0.0015, 0), Vector3(0.15, 0.003, 0.115), 0.0)
	s.cbox("sheet", Vector3(0.003, 0.012, 0), Vector3(0.144, 0.018, 0.11), 0.0)
	s.cbox("ink", Vector3(0, 0.0225, 0), Vector3(0.15, 0.003, 0.115), 0.0)
	s.cbox("fabric_wine", Vector3(0.05, 0.022, 0.055), Vector3(0.005, 0.003, 0.03), 0.0)    # a ribbon marker hanging out
	s.cyl("dark", Vector3(-0.073, 0.012, -0.05), Vector3(-0.073, 0.012, 0.05), 0.003, 0.003, 4, 0)   # elastic

static func _tangle(s) -> void:
	# 0.4 x 0.3 x 0.08: a knot of chargers and leads, a brick and a plug
	s.tube("dark", [Vector3(-0.17, 0.006, -0.1), Vector3(-0.05, 0.02, -0.12), Vector3(0.06, 0.01, -0.04), Vector3(-0.02, 0.03, 0.03), Vector3(-0.12, 0.008, 0.06), Vector3(0.0, 0.012, 0.12), Vector3(0.15, 0.006, 0.08)], 0.005, 4)
	s.tube("rubber", [Vector3(-0.1, 0.006, 0.12), Vector3(-0.03, 0.02, 0.0), Vector3(0.05, 0.03, -0.02), Vector3(0.12, 0.012, -0.1), Vector3(0.18, 0.006, -0.04)], 0.005, 4)
	s.tube("plastic", [Vector3(-0.18, 0.006, 0.02), Vector3(-0.08, 0.025, -0.04), Vector3(0.02, 0.04, 0.05), Vector3(0.1, 0.02, 0.1)], 0.004, 4)
	s.cbox("dark", Vector3(0.06, 0.018, 0.0), Vector3(0.07, 0.036, 0.045), 0.006)        # a power brick
	s.cbox("glow_green", Vector3(0.09, 0.03, 0.023), Vector3(0.006, 0.004, 0.003), 0.0)
	s.cbox("plastic", Vector3(-0.17, 0.012, -0.1), Vector3(0.03, 0.024, 0.03), 0.0)
	s.cbox(METAL, Vector3(-0.17, 0.012, -0.122), Vector3(0.012, 0.004, 0.014), 0.0)

static func _holo_frame(s) -> void:
	s.cbox("dark", Vector3(0, 0.01, 0), Vector3(0.11, 0.02, 0.055), 0.0045)
	s.within(_rot(Vector3.RIGHT, -0.18, Vector3(0, 0.02, 0)), func() -> void:
		s.frame(METAL, Vector3(0, 0.07, 0.0), 0.1, 0.12, 0.008, 0.012, 0.0)
		s.cbox("screen", Vector3(0, 0.07, 0.0), Vector3(0.086, 0.106, 0.004), 0.0))
	s.cbox("glow_cyan", Vector3(0.04, 0.013, 0.028), Vector3(0.006, 0.004, 0.003), 0.0)

static func _coin_dish(s) -> void:
	s.lathe("brass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.058, 0.018), Vector2(0.054, 0.02), Vector2(0.042, 0.006), Vector2(0, 0.006)], 12)
	for k in 5:
		var a := float(k) * 2.1
		s.cyl("gold" if k % 2 == 0 else METAL, Vector3(cos(a) * 0.022, 0.006 + float(k) * 0.0015, sin(a) * 0.018), Vector3(cos(a) * 0.022, 0.009 + float(k) * 0.0015, sin(a) * 0.018), 0.011, 0.011, 8, 1)
	s.cbox(METAL, Vector3(0.02, 0.014, -0.015), Vector3(0.045, 0.004, 0.012), 0.0)   # a key

static func _book_open(s) -> void:
	for side: float in [-1.0, 1.0]:
		s.within(_rot(Vector3.BACK, side * -0.08, Vector3.ZERO), func() -> void:
			s.cbox("ink", Vector3(side * 0.07, 0.0015, 0), Vector3(0.14, 0.003, 0.2), 0.0)
			s.cbox("sheet", Vector3(side * 0.068, 0.009, 0), Vector3(0.132, 0.012, 0.19), 0.0)
			s.cyl("sheet", Vector3(side * 0.004, 0.012, -0.095), Vector3(side * 0.004, 0.012, 0.095), 0.006, 0.006, 5, 0))

static func _photo_frame(s) -> void:
	s.within(_rot(Vector3.RIGHT, -0.22, Vector3(0, 0, 0.01)), func() -> void:
		s.frame("wood_dark", Vector3(0, 0.075, 0.01), 0.11, 0.15, 0.014, 0.012, 0.0)
		s.cbox("sheet", Vector3(0, 0.075, 0.008), Vector3(0.085, 0.125, 0.003), 0.0)
		s.cbox("teal", Vector3(0, 0.06, 0.0095), Vector3(0.06, 0.05, 0.003), 0.0))
	s.cbox("wood_dark", Vector3(0, 0.05, -0.016), Vector3(0.012, 0.1, 0.004), 0.0)   # the strut

static func _rice_bowl(s) -> void:
	s.lathe("enamel", Vector3.ZERO, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.032, 0.008), Vector2(0.06, 0.035), Vector2(0.068, 0.07), Vector2(0.063, 0.07), Vector2(0.055, 0.04), Vector2(0, 0.02)], 12)
	s.lathe("fabric_sand", Vector3(0, 0.03, 0), [Vector2(0, 0.045), Vector2(0.03, 0.04), Vector2(0.062, 0.035), Vector2(0, 0.0)], 10)   # the rice, heaped
	s.cyl("wood", Vector3(-0.05, 0.07, 0.02), Vector3(0.08, 0.08, -0.02), 0.004, 0.003, 5, 1)
	s.cyl("wood", Vector3(-0.05, 0.07, 0.03), Vector3(0.08, 0.075, 0.0), 0.004, 0.003, 5, 1)

static func _vinyl(s) -> void:
	# 0.3 x 0.3 x 0.08: sleeves stacked a little askew, a record half out of the top one
	for k in 4:
		s.within(_yaw(float((k * 37) % 7 - 3) * 0.03, Vector3(0, 0.008 + float(k) * 0.012, 0)), func() -> void:
			s.cbox(["ink", "fabric_wine", "sheet", "teal"][k], Vector3.ZERO, Vector3(0.3, 0.01, 0.3), 0.0))
	s.cyl("dark", Vector3(0.09, 0.054, 0.0), Vector3(0.09, 0.056, 0.0), 0.145, 0.145, 16, 2)
	s.cyl("gold", Vector3(0.09, 0.056, 0.0), Vector3(0.09, 0.057, 0.0), 0.045, 0.045, 10, 1)

static func _ashtray(s) -> void:
	s.lathe(METAL, Vector3.ZERO, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.06, 0.02), Vector2(0.057, 0.022), Vector2(0.047, 0.006), Vector2(0, 0.006)], 12)
	s.clump("dark", Vector3(0.0, 0.008, 0.0), Vector3(0.035, 0.006, 0.035), 4)          # ash
	for k in 3:
		var a := float(k) * 2.4 + 0.3
		s.cyl("fabric_sand", Vector3(cos(a) * 0.02, 0.01, sin(a) * 0.02), Vector3(cos(a) * 0.065, 0.022, sin(a) * 0.065), 0.0045, 0.0045, 5, 1)


# --- the last of the small things, and three tech pieces ---------------------------------

static func _cell_battery(s) -> void:
	s.cbox("teal", Vector3(0, 0.018, 0), Vector3(0.075, 0.036, 0.045), 0.0045)
	s.cbox("sheet", Vector3(0, 0.018, 0.0226), Vector3(0.05, 0.02, 0.003), 0.0)
	for ex: float in [-1.0, 1.0]:
		s.cyl(METAL, Vector3(ex * 0.022, 0.036, 0), Vector3(ex * 0.022, 0.042, 0), 0.006, 0.006, 6, 1)

static func _deck_board(s) -> void:
	# a cyberdeck's bare board: green PCB, chips, a ribbon cable
	s.cbox("olive", Vector3(0, 0.003, 0), Vector3(0.18, 0.006, 0.1), 0.0)
	s.cbox("dark", Vector3(-0.03, 0.009, 0.0), Vector3(0.04, 0.006, 0.04), 0.0)
	s.cbox("dark", Vector3(0.04, 0.008, 0.025), Vector3(0.03, 0.004, 0.02), 0.0)
	s.cbox(METAL, Vector3(0.06, 0.009, -0.03), Vector3(0.03, 0.008, 0.02), 0.0)
	s.cbox("fabric_sand", Vector3(-0.07, 0.011, 0.0), Vector3(0.012, 0.01, 0.06), 0.0)
	s.cbox("glow_green", Vector3(0.075, 0.008, 0.035), Vector3(0.005, 0.004, 0.005), 0.0)

static func _goggles(s) -> void:
	for ex: float in [-1.0, 1.0]:
		s.within(_rot(Vector3.RIGHT, PI * 0.5, Vector3(ex * 0.04, 0.03, 0.0)), func() -> void:
			s.cyl("dark", Vector3(0, -0.02, 0), Vector3(0, 0.02, 0), 0.03, 0.026, 10, 0)
			s.cyl("smoked", Vector3(0, 0.02, 0), Vector3(0, 0.022, 0), 0.026, 0.026, 10, 1))
	s.cbox("dark", Vector3(0, 0.035, 0.0), Vector3(0.025, 0.01, 0.012), 0.0)
	s.tube("rubber", [Vector3(-0.07, 0.03, -0.005), Vector3(-0.06, 0.008, -0.05), Vector3(0.0, 0.006, -0.07), Vector3(0.06, 0.008, -0.05), Vector3(0.07, 0.03, -0.005)], 0.006, 4)

static func _ramen_brick(s) -> void:
	s.rbox("sheet", Vector3(0, 0.018, 0), Vector3(0.115, 0.036, 0.075), 0.012, 1, Vector3(0, 0.004, 0))
	s.cbox("fabric_wine", Vector3(0, 0.03, 0.0), Vector3(0.06, 0.008, 0.07), 0.0)

static func _pen_cup(s) -> void:
	s.lathe(METAL, Vector3.ZERO, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.042, 0.1), Vector2(0.038, 0.1), Vector2(0.036, 0.006), Vector2(0, 0.006)], 10)
	var pens := [[-0.012, 0.01, 0.12, 0.15, "ink"], [0.014, -0.006, 0.13, -0.18, "fabric_wine"], [0.0, 0.016, 0.11, 0.05, "hazard"], [-0.01, -0.014, 0.125, -0.25, "dark"]]
	for pn in pens:
		s.within(_rot(Vector3.BACK, float(pn[3]), Vector3(float(pn[0]), 0.006, float(pn[1]))), func() -> void:
			s.cyl(str(pn[4]), Vector3.ZERO, Vector3(0, float(pn[2]), 0), 0.005, 0.005, 5, 1))

static func _wine_bottle(s) -> void:
	s.lathe("smoked", Vector3.ZERO, [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.038, 0.008), Vector2(0.038, 0.19), Vector2(0.03, 0.22), Vector2(0.013, 0.245), Vector2(0.013, 0.29), Vector2(0, 0.29)], 10)
	s.cyl("wine", Vector3(0, 0.245, 0), Vector3(0, 0.292, 0), 0.0145, 0.0145, 8, 1)       # the foil
	s.cyl("sheet", Vector3(0, 0.07, 0), Vector3(0, 0.14, 0), 0.0385, 0.0385, 10, 0)

static func _headset(s) -> void:
	# lying on its side: the band in an arc, two cups
	var arc: Array = []
	for k in 7:
		var a := PI * float(k) / 6.0
		arc.append(Vector3(cos(a) * 0.07, 0.012, -sin(a) * 0.08 + 0.02))
	s.tube("dark", arc, 0.008, 5)
	for ex: float in [-1.0, 1.0]:
		s.within(_rot(Vector3.BACK, ex * 0.25, Vector3(ex * 0.07, 0.035, 0.03)), func() -> void:
			s.cyl("dark", Vector3(0, -0.025, 0), Vector3(0, 0.0, 0), 0.04, 0.04, 10, 1)
			s.cyl("fabric_ink", Vector3(0, -0.035, 0), Vector3(0, -0.025, 0), 0.036, 0.04, 10, 1))
	s.tube("dark", [Vector3(-0.07, 0.015, 0.06), Vector3(-0.03, 0.02, 0.075)], 0.004, 4)        # the mic boom
	s.cbox("glow_cyan", Vector3(0.07, 0.04, 0.072), Vector3(0.01, 0.004, 0.003), 0.0)

static func _key_bowl(s) -> void:
	s.lathe("enamel", Vector3.ZERO, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.05, 0.025), Vector2(0.058, 0.045), Vector2(0.052, 0.045), Vector2(0.042, 0.02), Vector2(0, 0.008)], 12)
	s.tube(METAL, [Vector3(-0.015, 0.014, 0.0), Vector3(0.0, 0.02, -0.015), Vector3(0.015, 0.014, 0.0), Vector3(0.0, 0.012, 0.015), Vector3(-0.015, 0.014, 0.0)], 0.0025, 4)
	s.cbox("brass", Vector3(0.025, 0.016, -0.005), Vector3(0.035, 0.004, 0.01), 0.0)
	s.cbox(METAL, Vector3(-0.02, 0.018, 0.02), Vector3(0.008, 0.004, 0.035), 0.0)
	s.cbox("plastic", Vector3(0.005, 0.02, 0.025), Vector3(0.025, 0.008, 0.016), 0.0)   # a fob

static func _game_controller(s) -> void:
	s.rbox("dark", Vector3(0, 0.014, 0.008), Vector3(0.1, 0.026, 0.05), 0.012, 1)
	for ex: float in [-1.0, 1.0]:
		s.within(_yaw(ex * 0.35, Vector3(ex * 0.05, 0.014, -0.02)), func() -> void:
			s.rbox("dark", Vector3(0, 0, -0.01), Vector3(0.04, 0.026, 0.06), 0.012, 1))
		s.cyl("rubber", Vector3(ex * 0.022, 0.026, -0.005), Vector3(ex * 0.022, 0.036, -0.005), 0.008, 0.007, 8, 1)
	for k in 4:
		var a := float(k) * PI * 0.5
		s.cyl(["fabric_wine", "teal", "hazard", "olive"][k], Vector3(0.05 + cos(a) * 0.01, 0.026, -0.022 + sin(a) * 0.01), Vector3(0.05 + cos(a) * 0.01, 0.03, -0.022 + sin(a) * 0.01), 0.004, 0.004, 6, 1)
	s.cbox("rubber", Vector3(-0.05, 0.027, -0.022), Vector3(0.02, 0.004, 0.006), 0.0)
	s.cbox("rubber", Vector3(-0.05, 0.027, -0.022), Vector3(0.006, 0.004, 0.02), 0.0)

static func _robot_ball(s) -> void:
	# a toy drone ball: two shells, a seam, one eye, three stub feet
	s.lathe("enamel", Vector3(0, 0.012, 0), [Vector2(0, 0), Vector2(0.04, 0.008), Vector2(0.062, 0.035), Vector2(0.066, 0.06), Vector2(0, 0.06)], 12)
	s.lathe("plastic", Vector3(0, 0.072, 0), [Vector2(0.066, 0), Vector2(0.062, 0.025), Vector2(0.04, 0.052), Vector2(0, 0.06)], 12)
	s.cyl("dark", Vector3(0, 0.07, 0), Vector3(0, 0.075, 0), 0.068, 0.068, 12, 0)
	s.within(_rot(Vector3.RIGHT, -PI * 0.5 + 0.3, Vector3(0, 0.09, 0.055)), func() -> void:
		s.cyl("dark", Vector3(0, -0.006, 0), Vector3(0, 0.004, 0), 0.018, 0.016, 10, 1)
		s.cyl("glow_cyan", Vector3(0, 0.004, 0), Vector3(0, 0.006, 0), 0.01, 0.01, 8, 1))
	for k in 3:
		var a := float(k) * TAU / 3.0
		s.cyl("dark", Vector3(cos(a) * 0.03, 0.0, sin(a) * 0.03), Vector3(cos(a) * 0.035, 0.016, sin(a) * 0.035), 0.008, 0.008, 5, 1)

static func _incense_stick(s) -> void:
	s.cbox("wood_dark", Vector3(0, 0.005, 0), Vector3(0.075, 0.01, 0.022), 0.0)
	s.within(_rot(Vector3.BACK, -0.35, Vector3(-0.025, 0.01, 0)), func() -> void:
		s.cyl("wood", Vector3.ZERO, Vector3(0, 0.12, 0), 0.0015, 0.0015, 4, 0)
		s.cyl("rust", Vector3(0, 0.03, 0), Vector3(0, 0.11, 0), 0.0025, 0.0025, 4, 0)
		s.cyl("glow_amber", Vector3(0, 0.11, 0), Vector3(0, 0.115, 0), 0.0028, 0.002, 4, 1))
	s.cbox("plaster_raw", Vector3(0.02, 0.011, 0.0), Vector3(0.03, 0.003, 0.012), 0.0)     # fallen ash

static func _takeaway_box(s) -> void:
	# an oyster pail with its flaps folded up and a wire handle
	s.lathe("sheet", Vector3.ZERO, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.075, 0.07), Vector2(0, 0.07)], 4, 1.3)
	for ez: float in [-1.0, 1.0]:
		s.within(_rot(Vector3.RIGHT, ez * 0.5, Vector3(0, 0.07, ez * 0.05)), func() -> void:
			s.cbox("sheet", Vector3(0, 0.018, 0), Vector3(0.12, 0.036, 0.003), 0.0))
	s.tube(METAL, [Vector3(-0.07, 0.06, 0), Vector3(-0.05, 0.1, 0), Vector3(0.05, 0.1, 0), Vector3(0.07, 0.06, 0)], 0.0018, 4)
	s.cbox("fabric_wine", Vector3(0, 0.04, 0.062), Vector3(0.03, 0.03, 0.003), 0.0)

static func _snack_bag(s) -> void:
	s.rbox("teal", Vector3(0, 0.07, 0), Vector3(0.11, 0.13, 0.05), 0.02, 2, Vector3(0, 0, 0.012))
	s.cbox("teal", Vector3(0, 0.14, 0), Vector3(0.11, 0.02, 0.006), 0.0)
	s.cbox("hazard", Vector3(0, 0.075, 0.033), Vector3(0.06, 0.04, 0.003), 0.0)

static func _fig_mascot(s) -> void:
	# a vinyl figure: big round head, small body, a stand
	s.cyl("dark", Vector3(0, 0, 0), Vector3(0, 0.008, 0), 0.04, 0.04, 10, 1)
	s.rbox("enamel", Vector3(0, 0.035, 0), Vector3(0.04, 0.05, 0.03), 0.012, 1)
	s.lathe("enamel", Vector3(0, 0.06, 0), [Vector2(0, 0), Vector2(0.03, 0.006), Vector2(0.044, 0.035), Vector2(0.036, 0.068), Vector2(0, 0.075)], 10)
	for ex: float in [-1.0, 1.0]:
		s.cyl("dark", Vector3(ex * 0.014, 0.1, 0.036), Vector3(ex * 0.014, 0.1, 0.042), 0.006, 0.006, 6, 1)
		s.cyl("fabric_wine", Vector3(ex * 0.022, 0.125, 0.0), Vector3(ex * 0.03, 0.142, 0.0), 0.01, 0.004, 5, 1)   # ears

static func _vinyl_sleeve(s) -> void:
	s.cbox("fabric_wine", Vector3(0, 0.003, 0), Vector3(0.28, 0.006, 0.28), 0.0)
	s.cbox("ink", Vector3(-0.04, 0.0065, 0.03), Vector3(0.12, 0.002 + 0.001, 0.12), 0.0)
	s.cyl("dark", Vector3(0.06, 0.007, -0.02), Vector3(0.06, 0.009, -0.02), 0.13, 0.13, 16, 1)

static func _cassette(s) -> void:
	s.cbox("dark", Vector3(0, 0.008, 0), Vector3(0.1, 0.016, 0.064), 0.0)
	s.cbox("sheet", Vector3(0, 0.0165, -0.005), Vector3(0.08, 0.003, 0.035), 0.0)
	for ex: float in [-1.0, 1.0]:
		s.cyl("enamel", Vector3(ex * 0.022, 0.016, -0.005), Vector3(ex * 0.022, 0.018, -0.005), 0.008, 0.008, 8, 1)

static func _data_chip(s) -> void:
	s.cbox("dark", Vector3(0, 0.004, 0), Vector3(0.07, 0.008, 0.04), 0.0)
	s.cbox("gold", Vector3(0.032, 0.0045, 0), Vector3(0.012, 0.007, 0.032), 0.0)
	s.cbox("glow_cyan", Vector3(-0.025, 0.0085, 0.012), Vector3(0.006, 0.003, 0.006), 0.0)
	s.cbox("sheet", Vector3(-0.01, 0.0085, 0), Vector3(0.03, 0.003, 0.025), 0.0)

static func _synth_flask(s) -> void:
	# a lab flask of synthetic something, a stopper, a label
	s.lathe("glass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.048, 0.01), Vector2(0.046, 0.06), Vector2(0.02, 0.13), Vector2(0.016, 0.17), Vector2(0, 0.17)], 10)
	s.lathe("glow_violet", Vector3(0, 0.004, 0), [Vector2(0, 0), Vector2(0.0485, 0), Vector2(0.0495, 0.006), Vector2(0.0485, 0.052), Vector2(0, 0.052)], 10)   # the liquid, drawn just proud of the glass (the glass is opaque)
	s.cyl("rubber", Vector3(0, 0.165, 0), Vector3(0, 0.19, 0), 0.018, 0.016, 8, 1)
	s.cbox("sheet", Vector3(0, 0.08, 0.034), Vector3(0.04, 0.03, 0.003), 0.0)

static func _floppy_box(s) -> void:
	s.cbox("plastic", Vector3(0, 0.03, 0), Vector3(0.15, 0.06, 0.11), 0.0045)
	s.within(_rot(Vector3.RIGHT, -0.9, Vector3(0, 0.06, -0.055)), func() -> void:
		s.cbox("smoked", Vector3(0, 0.003, 0.055), Vector3(0.152, 0.006, 0.112), 0.0))
	for k in 5:
		s.cbox(["dark", "ink", "dark", "fabric_wine", "dark"][k], Vector3(0, 0.068, -0.04 + float(k) * 0.02), Vector3(0.09, 0.03 + float(k % 2) * 0.006, 0.004), 0.0)

static func _pot_succulent(s) -> void:
	_pot(s, 0.07, 0.055, "plaster_raw")
	for k in 7:
		var a := float(k) * 2.4
		var r := 0.012 + float(k % 3) * 0.008
		s.within(_rot(Vector3(cos(a + 1.57), 0, sin(a + 1.57)), 0.5 + float(k % 2) * 0.3, Vector3(cos(a) * r * 0.5, 0.075, sin(a) * r * 0.5)), func() -> void:
			s.lathe("plant", Vector3.ZERO, [Vector2(0, 0), Vector2(0.012, 0.012), Vector2(0.008, 0.035), Vector2(0, 0.045)], 5))

static func _moss_tray(s) -> void:
	# 0.6 x 0.4 x 0.12: a steel tray of moss and stones, a little bridge
	s.cbox(METAL, Vector3(0, 0.02, 0), Vector3(0.58, 0.04, 0.38), 0.0045)
	for k in 3:
		var x := -0.17 + float(k) * 0.15
		s.clump("plant" if k % 2 == 0 else "plant_dark", Vector3(x, 0.045, float((k * 3) % 5 - 2) * 0.05), Vector3(0.12, 0.022, 0.11), k)
	s.clump("stone", Vector3(0.15, 0.06, 0.08), Vector3(0.05, 0.035, 0.04), 7)
	s.clump("stone", Vector3(-0.18, 0.055, -0.1), Vector3(0.035, 0.025, 0.03), 8)
	s.tube("wood_dark", [Vector3(-0.05, 0.045, 0.05), Vector3(0.0, 0.075, 0.05), Vector3(0.05, 0.045, 0.05)], 0.01, 4)

static func _cup_plant(s) -> void:
	# a plant living in an old mug
	s.lathe("enamel", Vector3.ZERO, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.047, 0.09), Vector2(0, 0.09)], 10)
	s.tube("enamel", [Vector3(0.046, 0.075, 0), Vector3(0.068, 0.065, 0), Vector3(0.066, 0.03, 0), Vector3(0.046, 0.022, 0)], 0.006, 4)
	s.blades("plant", Vector3(0, 0.085, 0), Vector3(0.05, 0.08, 0.05), 7)

static func _candle_stub(s) -> void:
	s.lathe("brass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.034, 0), Vector2(0.034, 0.006), Vector2(0.012, 0.01), Vector2(0, 0.01)], 10)
	_candle(s, Vector3(0, 0.01, 0), 0.045, 0.016)

static func _toothbrush_cup(s) -> void:
	s.lathe("glass", Vector3.ZERO, [Vector2(0, 0), Vector2(0.033, 0), Vector2(0.036, 0.09), Vector2(0.032, 0.09), Vector2(0.03, 0.006), Vector2(0, 0.006)], 10)
	for k in 2:
		s.within(_rot(Vector3.BACK, -0.2 + float(k) * 0.4, Vector3(-0.008 + float(k) * 0.016, 0.006, 0)), func() -> void:
			s.cyl(["teal", "fabric_wine"][k], Vector3.ZERO, Vector3(0, 0.13, 0), 0.004, 0.004, 5, 1)
			s.cbox("enamel", Vector3(0, 0.13, 0.004), Vector3(0.008, 0.022, 0.008), 0.0))

static func _playing_cards(s) -> void:
	s.cbox("sheet", Vector3(0, 0.008, 0), Vector3(0.06, 0.016, 0.088), 0.0)
	s.cbox("fabric_wine", Vector3(0, 0.0165, 0), Vector3(0.06, 0.003, 0.088), 0.0)
	for k in 3:
		s.within(_yaw(0.35 + float(k) * 0.3, Vector3(0.03, 0.0015 + float(k) * 0.0012, 0.0)), func() -> void:
			s.cbox("sheet", Vector3(0.0, 0, 0.0), Vector3(0.06, 0.003, 0.088), 0.0))

static func _fish_food(s) -> void:
	s.cyl("hazard", Vector3(0, 0, 0), Vector3(0, 0.1, 0), 0.03, 0.03, 10, 1)
	s.cyl("fabric_wine", Vector3(0, 0.1, 0), Vector3(0, 0.12, 0), 0.032, 0.032, 10, 1)
	s.cbox("sheet", Vector3(0, 0.05, 0.029), Vector3(0.035, 0.04, 0.003), 0.0)

static func _radio(s) -> void:
	# 0.4 x 0.25 x 0.42: a shortwave set, a perforated speaker, the tuning dial lit, knobs, the aerial up
	s.cbox("rust", Vector3(0, 0.12, 0), Vector3(0.36, 0.22, 0.2), 0.008)
	s.cbox("dark", Vector3(0, 0.12, 0.101), Vector3(0.34, 0.2, 0.003), 0.0)
	for r in 4:
		for c in 4:
			s.cbox("rust", Vector3(-0.13 + float(c) * 0.025, 0.07 + float(r) * 0.03, 0.103), Vector3(0.012, 0.012, 0.003), 0.0)
	s.cbox("glow_amber", Vector3(0.06, 0.17, 0.104), Vector3(0.18, 0.05, 0.003), 0.0)
	s.cbox("dark", Vector3(0.04, 0.17, 0.106), Vector3(0.004, 0.05, 0.003), 0.0)       # the needle
	for k in 3:
		s.cyl(METAL, Vector3(0.0 + float(k) * 0.06, 0.08, 0.1), Vector3(0.0 + float(k) * 0.06, 0.08, 0.122), 0.014, 0.012, 8, 1)
	s.tube(METAL, [Vector3(-0.12, 0.235, 0.0), Vector3(-0.12, 0.26, 0.0), Vector3(-0.14, 0.42, -0.02)], 0.004, 4)
	s.tube("dark", [Vector3(-0.1, 0.23, -0.04), Vector3(0.0, 0.25, -0.06), Vector3(0.1, 0.23, -0.04)], 0.008, 4)   # the handle
	for ex: float in [-1.0, 1.0]:
		s.cbox("rubber", Vector3(ex * 0.15, 0.006, 0), Vector3(0.03, 0.012, 0.18), 0.0)

static func _speaker_stack(s) -> void:
	# 0.75 x 0.4 x 1.15: two cabinets on a dolly, cones and tweeters, corners capped, a cable down the back
	s.cbox(METAL, Vector3(0, 0.05, 0), Vector3(0.72, 0.04, 0.36), 0.0045)
	for ex: float in [-1.0, 1.0]:
		s.cyl("rubber", Vector3(ex * 0.3, 0.0, 0.13), Vector3(ex * 0.3, 0.03, 0.13), 0.025, 0.025, 6, 2)
		s.cyl("rubber", Vector3(ex * 0.3, 0.0, -0.13), Vector3(ex * 0.3, 0.03, -0.13), 0.025, 0.025, 6, 2)
	var cabs := [[-0.18, 0.34, 0.5, 0.34], [0.18, 0.36, 1.0, 0.36]]
	for cab in cabs:
		var x := float(cab[0])
		var w := float(cab[1])
		var h := float(cab[2])
		s.cbox("dark", Vector3(x, 0.07 + h * 0.5, 0), Vector3(w, h, 0.34), 0.008)
		for ey: float in [-1.0, 1.0]:
			for ex2: float in [-1.0, 1.0]:
				s.cbox(METAL, Vector3(x + ex2 * (w * 0.5 - 0.015), 0.07 + h * 0.5 + ey * (h * 0.5 - 0.015), 0.16), Vector3(0.035, 0.035, 0.03), 0.0)
		var cones := 1 if h < 0.6 else 2
		for k in cones:
			var cy := 0.07 + h * (0.35 if cones == 1 else 0.3 + float(k) * 0.4)
			s.lathe("rubber", Vector3(x, cy, 0.17), [Vector2(w * 0.38, 0), Vector2(w * 0.34, 0.012), Vector2(w * 0.12, -0.03), Vector2(0, -0.032)], 10)
			s.within(_rot(Vector3.RIGHT, PI * 0.5, Vector3(x, cy, 0.17)), func() -> void:
				s.cyl("fabric_ink", Vector3(0, -0.035, 0), Vector3(0, -0.02, 0), w * 0.08, w * 0.08, 8, 1))
		s.within(_rot(Vector3.RIGHT, PI * 0.5, Vector3(x, 0.07 + h - 0.08, 0.17)), func() -> void:
			s.cyl(METAL, Vector3(0, -0.01, 0), Vector3(0, 0.005, 0), 0.03, 0.03, 8, 1))
	s.tube("dark", [Vector3(0.1, 0.9, -0.17), Vector3(0.0, 0.6, -0.19), Vector3(-0.1, 0.3, -0.18), Vector3(-0.2, 0.08, -0.17)], 0.008, 4)
	s.cbox("glow_green", Vector3(0.3, 1.0, 0.171), Vector3(0.012, 0.006, 0.003), 0.0)

static func _arcade(s) -> void:
	# 0.8 x 0.85 x 1.95: a stand-up cabinet with its sloped screen, a lit marquee, the control deck, coin door,
	# scuffed side art and a kick plate
	# the side panel's outline (z, y), fanned from the top back corner, which sees every edge
	var side := PackedVector2Array([Vector2(-0.32, 1.9), Vector2(-0.32, 0.0), Vector2(0.38, 0.0), Vector2(0.38, 0.95),
		Vector2(0.1, 1.55), Vector2(0.18, 1.62), Vector2(0.18, 1.9)])
	for ex: float in [-1.0, 1.0]:
		var pts: Array = []
		for v in side:
			pts.append(Vector3(ex * 0.37, v.y, v.x))
		s.poly("plastic", pts, Vector3(ex, 0, 0), [], AABB(Vector3(-0.4, 0, -0.35), Vector3(0.8, 1.95, 0.8)))
		s.cbox("fabric_wine", Vector3(ex * 0.372, 1.2, -0.05), Vector3(0.004, 0.5, 0.35), 0.0)     # the side art
	s.cbox("plastic", Vector3(0, 0.95, -0.32), Vector3(0.72, 1.9, 0.02), 0.0)                       # back
	s.cbox("plastic", Vector3(0, 1.89, -0.07), Vector3(0.72, 0.02, 0.5), 0.0)                       # top
	s.cbox("dark", Vector3(0, 0.45, 0.37), Vector3(0.72, 0.9, 0.02), 0.0)                            # front below the deck
	s.cbox("rust", Vector3(0, 0.05, 0.381), Vector3(0.72, 0.1, 0.004), 0.0)                          # the kick plate
	s.cbox(METAL, Vector3(0, 0.45, 0.382), Vector3(0.2, 0.26, 0.006), 0.0)                            # the coin door
	for k in 2:
		s.cbox("glow_amber", Vector3(-0.04 + float(k) * 0.08, 0.52, 0.387), Vector3(0.03, 0.05, 0.004), 0.0)
	# the control deck
	s.within(_rot(Vector3.RIGHT, 0.25, Vector3(0, 0.95, 0.2)), func() -> void:
		s.cbox("dark", Vector3(0, 0, 0), Vector3(0.72, 0.05, 0.4), 0.006)
		s.cbox("fabric_ink", Vector3(0, 0.026, 0.0), Vector3(0.68, 0.003, 0.36), 0.0)
		for ex: float in [-1.0, 1.0]:
			s.cyl("dark", Vector3(ex * 0.18 - 0.06, 0.025, 0.02), Vector3(ex * 0.18 - 0.06, 0.08, 0.02), 0.006, 0.006, 6, 0)
			s.lathe("fabric_wine", Vector3(ex * 0.18 - 0.06, 0.08, 0.02), [Vector2(0, -0.012), Vector2(0.016, 0.0), Vector2(0.012, 0.016), Vector2(0, 0.02)], 8)
			for k in 3:
				s.cyl(["hazard", "teal", "enamel"][k], Vector3(ex * 0.18 + 0.03 + float(k) * 0.035, 0.025, 0.02 - float(k % 2) * 0.02), Vector3(ex * 0.18 + 0.03 + float(k) * 0.035, 0.035, 0.02 - float(k % 2) * 0.02), 0.012, 0.012, 8, 1))
	# the screen in its bezel, sloped back
	var tilt := atan2(0.28, 0.55)
	s.within(_rot(Vector3.RIGHT, -tilt, Vector3(0, 1.27, 0.2)), func() -> void:
		s.cbox("dark", Vector3(0, 0, -0.005), Vector3(0.68, 0.6, 0.02), 0.0)
		s.cbox("screen", Vector3(0, 0.0, 0.007), Vector3(0.54, 0.44, 0.004), 0.0)
		s.cbox("smoked", Vector3(0, 0.0, 0.012), Vector3(0.6, 0.52, 0.003), 0.0))
	# the marquee
	s.cbox("dark", Vector3(0, 1.76, 0.17), Vector3(0.72, 0.28, 0.02), 0.0)
	s.cbox("glow_pink", Vector3(0, 1.76, 0.182), Vector3(0.62, 0.18, 0.004), 0.0)
	s.cbox("glow_cyan", Vector3(0, 1.64, 0.18), Vector3(0.6, 0.015, 0.02), 0.0)
