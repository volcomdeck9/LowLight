extends RefCounted
## Small things that live on tables, shelves and the floor. Each one is its own
## shape. `place` is "surface" (sits on a table or shelf, or the floor if it
## has to), "floor", or "wall". Homes snap "surface" pieces onto catalogue
## items that publish a top (`surface` or `surfaces`).


static func all() -> Array:
	var out: Array = []
	out.append_array(_cups())
	out.append_array(_food())
	out.append_array(_bottles())
	out.append_array(_books())
	out.append_array(_tech())
	out.append_array(_vice())
	out.append_array(_plants())
	out.append_array(_frames())
	out.append_array(_creatures())
	out.append_array(_clutter())
	out.append_array(_wash())
	return out


static func P(x: float, y: float, z: float, sx: float, sy: float, sz: float, mat: String) -> Array:
	return [x, y, z, sx, sy, sz, mat]


static func I(id: String, name: String, price: int, w: float, d: float, h: float, place: String, parts: Array, anim := "", glow := "") -> Dictionary:
	return {
		"id": id, "name": name, "cat": "small", "price": price,
		"w": w, "d": d, "h": h, "place": place, "parts": parts,
		"surface": 0.0, "flat": place == "floor" and h < 0.06, "word": "", "poster": "",
		"surfaces": [], "anim": anim, "use": "", "glow": glow,
	}


static func _cups() -> Array:
	return [
		I("mug_chipped", "Chipped mug", 4, 0.12, 0.12, 0.12, "surface", [
			P(0, 0.05, 0, 0.09, 0.09, 0.09, "plastic"),
			P(0.06, 0.05, 0, 0.03, 0.04, 0.02, "plastic"),
			P(0, 0.1, 0, 0.07, 0.015, 0.07, "glow_amber"),
		]),
		I("mug_tall", "Tall glass", 6, 0.1, 0.1, 0.18, "surface", [
			P(0, 0.09, 0, 0.07, 0.16, 0.07, "glass"),
			P(0, 0.04, 0, 0.05, 0.06, 0.05, "glow_cyan"),
		]),
		I("noodle_cup", "Noodle cup", 3, 0.12, 0.12, 0.14, "surface", [
			P(0, 0.06, 0, 0.1, 0.11, 0.1, "fabric_sand"),
			P(0, 0.12, 0, 0.09, 0.02, 0.09, "glow_amber"),
			P(0, 0.15, 0, 0.02, 0.05, 0.02, "wood"),
		], "steam"),
		I("noodle_stack", "Stack of noodle cups", 5, 0.16, 0.14, 0.22, "surface", [
			P(0, 0.05, 0, 0.12, 0.08, 0.11, "fabric_sand"),
			P(0.02, 0.13, 0, 0.11, 0.08, 0.1, "fabric_wine"),
			P(-0.01, 0.2, 0, 0.1, 0.05, 0.09, "glow_amber"),
		]),
		I("tea_glass", "Tea glass", 5, 0.1, 0.1, 0.1, "surface", [
			P(0, 0.04, 0, 0.08, 0.07, 0.08, "glass"),
			P(0, 0.03, 0, 0.06, 0.04, 0.06, "glow_amber"),
		]),
		I("sake_cup", "Sake cup", 6, 0.09, 0.09, 0.06, "surface", [
			P(0, 0.025, 0, 0.07, 0.04, 0.07, "plastic"),
			P(0, 0.04, 0, 0.05, 0.015, 0.05, "glow_warm"),
		]),
	]


static func _food() -> Array:
	return [
		I("takeaway_box", "Takeaway box", 3, 0.18, 0.14, 0.08, "surface", [
			P(0, 0.03, 0, 0.16, 0.05, 0.12, "fabric_sand"),
			P(0, 0.06, 0, 0.14, 0.02, 0.1, "glow_amber"),
		]),
		I("takeaway_bag", "Grease-stained bag", 2, 0.14, 0.1, 0.18, "surface", [
			P(0, 0.08, 0, 0.11, 0.14, 0.08, "fabric_sand"),
			P(0, 0.16, 0, 0.04, 0.04, 0.02, "wood"),
		]),
		I("pizza_box", "Pizza box", 4, 0.32, 0.32, 0.05, "surface", [
			P(0, 0.02, 0, 0.3, 0.035, 0.3, "fabric_sand"),
			P(0, 0.04, 0, 0.28, 0.012, 0.28, "fabric_wine"),
		]),
		I("ramen_brick", "Ramen brick", 2, 0.12, 0.08, 0.04, "surface", [
			P(0, 0.015, 0, 0.11, 0.025, 0.07, "glow_amber"),
			P(0, 0.03, 0, 0.1, 0.008, 0.06, "fabric_wine"),
		]),
		I("snack_bag", "Snack bag", 2, 0.12, 0.06, 0.16, "surface", [
			P(0, 0.07, 0, 0.1, 0.12, 0.04, "glow_pink"),
			P(0, 0.14, 0, 0.06, 0.03, 0.02, "metal"),
		]),
		I("bento", "Bento box", 8, 0.22, 0.14, 0.06, "surface", [
			P(0, 0.02, 0, 0.2, 0.03, 0.12, "wood"),
			P(-0.04, 0.04, 0, 0.08, 0.015, 0.08, "glow_green"),
			P(0.05, 0.04, 0, 0.07, 0.015, 0.07, "glow_amber"),
		]),
		I("rice_bowl", "Rice bowl", 4, 0.14, 0.14, 0.08, "surface", [
			P(0, 0.03, 0, 0.12, 0.05, 0.12, "plastic"),
			P(0, 0.06, 0, 0.09, 0.02, 0.09, "fabric_sand"),
		]),
		I("chopsticks", "Chopsticks", 2, 0.16, 0.04, 0.02, "surface", [
			P(-0.01, 0.008, 0, 0.14, 0.008, 0.012, "wood"),
			P(0.01, 0.012, 0.01, 0.14, 0.008, 0.012, "wood_dark"),
		]),
		I("soy_bottle", "Soy bottle", 3, 0.06, 0.06, 0.12, "surface", [
			P(0, 0.05, 0, 0.04, 0.09, 0.04, "dark"),
			P(0, 0.1, 0, 0.025, 0.02, 0.025, "glow_amber"),
		]),
		I("instant_tray", "Instant tray", 3, 0.2, 0.14, 0.05, "surface", [
			P(0, 0.015, 0, 0.18, 0.02, 0.12, "metal"),
			P(0, 0.03, 0, 0.14, 0.015, 0.09, "glow_amber"),
		], "steam"),
	]


static func _bottles() -> Array:
	return [
		I("wine_bottle", "Wine bottle", 14, 0.1, 0.1, 0.3, "surface", [
			P(0, 0.1, 0, 0.07, 0.18, 0.07, "glow_green"),
			P(0, 0.22, 0, 0.025, 0.08, 0.025, "dark"),
		]),
		I("beer_bottle", "Beer bottle", 4, 0.08, 0.08, 0.24, "surface", [
			P(0, 0.08, 0, 0.055, 0.14, 0.055, "glow_amber"),
			P(0, 0.18, 0, 0.02, 0.06, 0.02, "dark"),
		]),
		I("beer_pack", "Four beers", 10, 0.22, 0.16, 0.22, "surface", [
			P(-0.05, 0.08, -0.03, 0.05, 0.14, 0.05, "glow_amber"),
			P(0.05, 0.08, -0.03, 0.05, 0.14, 0.05, "glow_green"),
			P(-0.04, 0.07, 0.05, 0.05, 0.13, 0.05, "glow_amber"),
			P(0.05, 0.07, 0.05, 0.05, 0.13, 0.05, "dark"),
		]),
		I("synth_flask", "Synth flask", 12, 0.1, 0.1, 0.2, "surface", [
			P(0, 0.08, 0, 0.08, 0.14, 0.06, "glass"),
			P(0, 0.06, 0, 0.05, 0.08, 0.03, "glow_cyan"),
			P(0, 0.16, 0, 0.03, 0.03, 0.03, "metal"),
		]),
		I("bottle_row", "Bottle row", 18, 0.34, 0.1, 0.26, "surface", [
			P(-0.1, 0.09, 0, 0.05, 0.16, 0.05, "glow_green"),
			P(0, 0.1, 0, 0.055, 0.18, 0.055, "dark"),
			P(0.1, 0.08, 0, 0.05, 0.15, 0.05, "glow_amber"),
		]),
		I("wine_glass", "Wine glass", 8, 0.08, 0.08, 0.16, "surface", [
			P(0, 0.04, 0, 0.012, 0.08, 0.012, "glass"),
			P(0, 0.1, 0, 0.06, 0.05, 0.06, "glass"),
			P(0, 0.09, 0, 0.04, 0.025, 0.04, "glow_wine"),
		]),
		I("tumbler", "Whiskey tumbler", 8, 0.08, 0.08, 0.1, "surface", [
			P(0, 0.04, 0, 0.06, 0.07, 0.06, "glass"),
			P(0, 0.03, 0, 0.045, 0.04, 0.045, "glow_amber"),
		]),
		I("teapot", "Teapot", 10, 0.16, 0.12, 0.14, "surface", [
			P(0, 0.05, 0, 0.12, 0.08, 0.1, "plastic"),
			P(0.08, 0.06, 0, 0.04, 0.03, 0.03, "plastic"),
			P(0, 0.1, 0, 0.05, 0.03, 0.05, "dark"),
		], "steam"),
	]


static func _books() -> Array:
	return [
		I("book_upright", "Upright book", 6, 0.06, 0.16, 0.22, "surface", [
			P(0, 0.1, 0, 0.035, 0.18, 0.14, "fabric_wine"),
			P(0, 0.1, 0.06, 0.04, 0.16, 0.01, "fabric_sand"),
		]),
		I("book_stack", "Stack of books", 8, 0.18, 0.14, 0.12, "surface", [
			P(0, 0.02, 0, 0.16, 0.03, 0.12, "fabric_ink"),
			P(0.01, 0.05, 0, 0.15, 0.03, 0.11, "fabric_wine"),
			P(-0.01, 0.08, 0, 0.14, 0.025, 0.12, "glow_cyan"),
		]),
		I("book_open", "Open book", 6, 0.28, 0.2, 0.03, "surface", [
			P(-0.07, 0.01, 0, 0.12, 0.015, 0.16, "fabric_sand"),
			P(0.07, 0.01, 0, 0.12, 0.015, 0.16, "fabric_sand"),
			P(0, 0.02, 0, 0.015, 0.02, 0.14, "wood_dark"),
		]),
		I("magazine", "Magazine", 4, 0.22, 0.16, 0.02, "surface", [
			P(0, 0.008, 0, 0.2, 0.012, 0.14, "glow_pink"),
			P(0, 0.016, 0, 0.08, 0.006, 0.06, "fabric_sand"),
		]),
		I("notebook", "Notebook", 5, 0.16, 0.12, 0.03, "surface", [
			P(0, 0.01, 0, 0.14, 0.02, 0.1, "dark"),
			P(0.04, 0.022, 0, 0.04, 0.006, 0.06, "glow_cyan"),
		]),
		I("pen_cup", "Pen cup", 4, 0.1, 0.1, 0.12, "surface", [
			P(0, 0.04, 0, 0.07, 0.07, 0.07, "metal"),
			P(-0.01, 0.09, 0, 0.012, 0.06, 0.012, "glow_pink"),
			P(0.015, 0.1, 0, 0.01, 0.07, 0.01, "glow_cyan"),
		]),
	]


static func _tech() -> Array:
	return [
		I("data_chip", "Data chip", 8, 0.08, 0.05, 0.015, "surface", [
			P(0, 0.006, 0, 0.06, 0.008, 0.035, "dark"),
			P(0.01, 0.012, 0, 0.02, 0.006, 0.015, "glow_cyan"),
		]),
		I("chip_stack", "Chip stack", 14, 0.1, 0.08, 0.06, "surface", [
			P(0, 0.01, 0, 0.07, 0.012, 0.04, "dark"),
			P(0.005, 0.025, 0, 0.07, 0.012, 0.04, "metal"),
			P(-0.004, 0.04, 0, 0.07, 0.012, 0.04, "glow_green"),
		]),
		I("chip_case", "Chip case", 10, 0.14, 0.1, 0.04, "surface", [
			P(0, 0.015, 0, 0.12, 0.025, 0.08, "plastic"),
			P(0, 0.03, 0, 0.06, 0.008, 0.04, "glow_cyan"),
		]),
		I("deck_board", "Bare circuit board", 16, 0.18, 0.1, 0.02, "surface", [
			P(0, 0.006, 0, 0.16, 0.01, 0.08, "glow_green"),
			P(-0.04, 0.014, 0, 0.03, 0.01, 0.03, "dark"),
			P(0.04, 0.014, 0.01, 0.025, 0.012, 0.02, "metal"),
		]),
		I("cable_coil", "Cable coil", 5, 0.16, 0.16, 0.05, "floor", [
			P(0, 0.02, 0, 0.14, 0.03, 0.14, "dark"),
			P(0, 0.035, 0, 0.08, 0.02, 0.08, "glow_cyan"),
		]),
		I("loose_drive", "Loose drive", 12, 0.12, 0.08, 0.03, "surface", [
			P(0, 0.012, 0, 0.1, 0.02, 0.06, "metal"),
			P(0.03, 0.024, 0, 0.02, 0.008, 0.02, "glow_amber"),
		]),
		I("cell_battery", "Cell battery", 6, 0.08, 0.05, 0.04, "surface", [
			P(0, 0.015, 0, 0.06, 0.025, 0.035, "glow_green"),
			P(0.02, 0.03, 0, 0.015, 0.008, 0.02, "metal"),
		]),
		I("game_controller", "Controller", 18, 0.16, 0.1, 0.04, "surface", [
			P(0, 0.015, 0, 0.14, 0.025, 0.07, "dark"),
			P(-0.04, 0.03, 0, 0.03, 0.012, 0.03, "glow_pink"),
			P(0.04, 0.03, 0, 0.03, 0.012, 0.03, "glow_cyan"),
		]),
		I("headset", "Headset", 22, 0.18, 0.16, 0.1, "surface", [
			P(0, 0.05, 0, 0.14, 0.04, 0.02, "dark"),
			P(-0.07, 0.03, 0.02, 0.03, 0.05, 0.06, "plastic"),
			P(0.07, 0.03, 0.02, 0.03, 0.05, 0.06, "plastic"),
			P(0, 0.06, 0.02, 0.04, 0.015, 0.02, "glow_green"),
		]),
		I("cassette", "Cassette", 5, 0.1, 0.07, 0.02, "surface", [
			P(0, 0.008, 0, 0.09, 0.012, 0.055, "plastic"),
			P(0, 0.014, 0, 0.04, 0.006, 0.025, "dark"),
		]),
		I("floppy_box", "Disk box", 7, 0.16, 0.12, 0.08, "surface", [
			P(0, 0.03, 0, 0.14, 0.05, 0.1, "plastic"),
			P(0, 0.06, 0.02, 0.08, 0.015, 0.04, "glow_amber"),
		]),
		I("remote", "Remote", 6, 0.05, 0.14, 0.02, "surface", [
			P(0, 0.008, 0, 0.035, 0.012, 0.12, "dark"),
			P(0, 0.016, -0.02, 0.012, 0.006, 0.012, "glow_pink"),
		]),
	]


static func _vice() -> Array:
	return [
		I("ashtray_glass", "Glass ashtray", 6, 0.14, 0.14, 0.04, "surface", [
			P(0, 0.012, 0, 0.12, 0.02, 0.12, "glass"),
			P(0, 0.02, 0, 0.04, 0.012, 0.02, "glow_amber"),
		]),
		I("ashtray_tin", "Tin ashtray", 3, 0.12, 0.12, 0.03, "surface", [
			P(0, 0.01, 0, 0.1, 0.018, 0.1, "metal"),
			P(0.02, 0.02, 0, 0.02, 0.01, 0.02, "glow_amber"),
		]),
		I("cigarette_pack", "Cigarette pack", 4, 0.08, 0.05, 0.09, "surface", [
			P(0, 0.04, 0, 0.06, 0.07, 0.035, "fabric_sand"),
			P(0, 0.08, 0, 0.04, 0.015, 0.02, "glow_pink"),
		]),
		I("lighter", "Lighter", 3, 0.04, 0.03, 0.07, "surface", [
			P(0, 0.03, 0, 0.025, 0.05, 0.015, "metal"),
			P(0, 0.055, 0, 0.02, 0.01, 0.012, "glow_pink"),
		]),
		I("vinyl_sleeve", "Record sleeve", 9, 0.28, 0.28, 0.015, "surface", [
			P(0, 0.006, 0, 0.26, 0.01, 0.26, "fabric_ink"),
			P(0, 0.012, 0, 0.1, 0.006, 0.1, "glow_pink"),
		]),
		I("vinyl_stack", "Stack of records", 16, 0.3, 0.3, 0.08, "floor", [
			P(0, 0.02, 0, 0.28, 0.03, 0.28, "dark"),
			P(0, 0.05, 0, 0.27, 0.025, 0.27, "fabric_wine"),
			P(0.02, 0.075, 0, 0.26, 0.02, 0.26, "glow_cyan"),
		]),
		I("cigar_box", "Cigar box", 12, 0.2, 0.12, 0.06, "surface", [
			P(0, 0.02, 0, 0.18, 0.035, 0.1, "wood"),
			P(0, 0.04, 0, 0.16, 0.012, 0.08, "wood_dark"),
		]),
		I("dice_cup", "Dice and a cup", 5, 0.1, 0.1, 0.1, "surface", [
			P(0, 0.04, 0, 0.06, 0.07, 0.06, "plastic"),
			P(0.04, 0.015, 0.03, 0.02, 0.02, 0.02, "glow_amber"),
			P(-0.03, 0.012, 0.02, 0.018, 0.018, 0.018, "glow_pink"),
		]),
		I("playing_cards", "Playing cards", 4, 0.1, 0.08, 0.02, "surface", [
			P(0, 0.006, 0, 0.07, 0.008, 0.05, "fabric_sand"),
			P(0.01, 0.012, 0.005, 0.07, 0.006, 0.05, "glow_pink"),
		]),
	]


static func _plants() -> Array:
	return [
		I("pot_herb", "Herb pot", 8, 0.14, 0.14, 0.22, "surface", [
			P(0, 0.04, 0, 0.1, 0.07, 0.1, "stone"),
			P(0, 0.12, 0, 0.1, 0.1, 0.1, "plant"),
			P(0.03, 0.16, 0.02, 0.06, 0.06, 0.06, "plant_dark"),
		]),
		I("pot_succulent", "Succulent", 7, 0.12, 0.12, 0.12, "surface", [
			P(0, 0.03, 0, 0.08, 0.05, 0.08, "stone"),
			P(0, 0.07, 0, 0.07, 0.04, 0.07, "glow_green"),
			P(0.03, 0.09, 0, 0.04, 0.03, 0.04, "plant"),
		]),
		I("cup_plant", "Plant in a mug", 5, 0.12, 0.12, 0.16, "surface", [
			P(0, 0.04, 0, 0.08, 0.07, 0.08, "plastic"),
			P(0, 0.1, 0, 0.08, 0.08, 0.08, "plant_dark"),
		]),
		I("tea_light", "Tea light", 3, 0.08, 0.08, 0.05, "surface", [
			P(0, 0.015, 0, 0.05, 0.025, 0.05, "metal"),
			P(0, 0.035, 0, 0.015, 0.02, 0.015, "glow_warm"),
		], "", "warm"),
		I("incense_stick", "Incense stick", 3, 0.08, 0.06, 0.14, "surface", [
			P(0, 0.01, 0, 0.05, 0.015, 0.04, "wood"),
			P(0, 0.08, 0, 0.008, 0.1, 0.008, "wood_dark"),
			P(0, 0.14, 0, 0.012, 0.012, 0.012, "glow_amber"),
		], "steam", "amber"),
		I("candle_stub", "Candle stub", 3, 0.07, 0.07, 0.08, "surface", [
			P(0, 0.03, 0, 0.045, 0.05, 0.045, "fabric_sand"),
			P(0, 0.06, 0, 0.012, 0.02, 0.012, "glow_warm"),
		], "flicker", "warm"),
	]


static func _frames() -> Array:
	return [
		I("holo_frame", "Holo photo", 20, 0.12, 0.06, 0.16, "surface", [
			P(0, 0.07, 0, 0.08, 0.12, 0.02, "dark"),
			P(0, 0.07, 0.02, 0.06, 0.09, 0.015, "glow_cyan"),
		], "screen", "cyan"),
		I("holo_frame_wide", "Wide holo", 28, 0.22, 0.06, 0.14, "surface", [
			P(0, 0.06, 0, 0.18, 0.1, 0.02, "dark"),
			P(0, 0.06, 0.02, 0.15, 0.07, 0.012, "glow_violet"),
		], "screen", "violet"),
		I("photo_frame", "Photo frame", 8, 0.12, 0.04, 0.16, "surface", [
			P(0, 0.07, 0, 0.09, 0.12, 0.015, "wood"),
			P(0, 0.07, 0.012, 0.06, 0.08, 0.01, "fabric_sand"),
		]),
		I("photo_cluster", "Cluster of photos", 10, 0.22, 0.08, 0.14, "surface", [
			P(-0.05, 0.06, 0, 0.07, 0.1, 0.012, "wood"),
			P(0.04, 0.05, 0.02, 0.06, 0.08, 0.012, "metal"),
			P(0.0, 0.08, -0.02, 0.05, 0.06, 0.01, "glow_warm"),
		]),
	]


static func _creatures() -> Array:
	return [
		I("fig_mecha", "Mecha figurine", 18, 0.08, 0.08, 0.16, "surface", [
			P(0, 0.05, 0, 0.04, 0.08, 0.03, "metal"),
			P(0, 0.11, 0, 0.035, 0.035, 0.035, "dark"),
			P(-0.03, 0.07, 0, 0.02, 0.04, 0.015, "glow_pink"),
			P(0.03, 0.07, 0, 0.02, 0.04, 0.015, "glow_cyan"),
		]),
		I("fig_cat", "Ceramic cat", 9, 0.08, 0.1, 0.1, "surface", [
			P(0, 0.03, 0, 0.06, 0.05, 0.08, "plastic"),
			P(0.02, 0.07, 0.02, 0.035, 0.03, 0.03, "plastic"),
			P(0.03, 0.08, 0.03, 0.01, 0.01, 0.01, "glow_green"),
		]),
		I("fig_saint", "Neon saint", 14, 0.08, 0.06, 0.18, "surface", [
			P(0, 0.07, 0, 0.04, 0.12, 0.03, "stone"),
			P(0, 0.12, 0.02, 0.02, 0.04, 0.01, "glow_amber"),
		], "flicker", "amber"),
		I("fig_mascot", "Mascot figure", 11, 0.1, 0.08, 0.14, "surface", [
			P(0, 0.04, 0, 0.07, 0.06, 0.05, "glow_pink"),
			P(0, 0.09, 0, 0.05, 0.04, 0.045, "plastic"),
			P(0, 0.12, 0, 0.03, 0.02, 0.03, "dark"),
		]),
		I("cat_loaf", "Loaf cat", 0, 0.22, 0.16, 0.12, "floor", [
			P(0, 0.04, 0, 0.18, 0.07, 0.12, "fabric_sand"),
			P(0.06, 0.08, 0.02, 0.06, 0.04, 0.05, "fabric_sand"),
			P(0.07, 0.09, 0.04, 0.012, 0.012, 0.012, "glow_green"),
		], "pet"),
		I("cat_sit", "Sitting cat", 0, 0.16, 0.18, 0.22, "floor", [
			P(0, 0.05, 0, 0.12, 0.08, 0.14, "dark"),
			P(0, 0.13, 0.02, 0.07, 0.08, 0.06, "dark"),
			P(0.02, 0.16, 0.04, 0.015, 0.015, 0.01, "glow_green"),
			P(0, 0.02, -0.06, 0.03, 0.02, 0.06, "dark"),
		], "pet"),
		I("robot_crab", "Crab bot", 24, 0.18, 0.14, 0.08, "floor", [
			P(0, 0.03, 0, 0.1, 0.04, 0.08, "metal"),
			P(-0.07, 0.02, 0.03, 0.04, 0.02, 0.03, "dark"),
			P(0.07, 0.02, 0.03, 0.04, 0.02, 0.03, "dark"),
			P(-0.06, 0.02, -0.03, 0.04, 0.02, 0.03, "dark"),
			P(0.06, 0.02, -0.03, 0.04, 0.02, 0.03, "dark"),
			P(0, 0.05, 0.02, 0.02, 0.015, 0.02, "glow_green"),
		], "pet", "green"),
		I("robot_ball", "Ball bot", 20, 0.14, 0.14, 0.14, "floor", [
			P(0, 0.06, 0, 0.1, 0.1, 0.1, "plastic"),
			P(0, 0.06, 0.05, 0.04, 0.03, 0.015, "glow_cyan"),
		], "pet", "cyan"),
	]


static func _clutter() -> Array:
	return [
		I("laundry_pile", "Laundry pile", 0, 0.45, 0.4, 0.22, "floor", [
			P(0, 0.06, 0, 0.4, 0.1, 0.34, "fabric_ink"),
			P(0.05, 0.12, 0.02, 0.28, 0.08, 0.22, "fabric_wine"),
			P(-0.04, 0.16, -0.02, 0.2, 0.06, 0.16, "fabric_sand"),
		]),
		I("cable_tangle", "Cable tangle", 0, 0.4, 0.3, 0.08, "floor", [
			P(0, 0.02, 0, 0.32, 0.03, 0.08, "dark"),
			P(0.05, 0.03, 0.06, 0.2, 0.025, 0.06, "glow_cyan"),
			P(-0.06, 0.025, -0.04, 0.18, 0.02, 0.05, "glow_pink"),
		]),
		I("damp_stain", "Damp stain", 0, 0.7, 0.55, 0.02, "floor", [
			P(0, 0.008, 0, 0.6, 0.012, 0.45, "dark"),
			P(0.08, 0.012, 0.05, 0.25, 0.008, 0.2, "glow_green"),
		]),
		I("taped_poster", "Taped poster", 2, 0.7, 0.04, 0.9, "wall", [
			P(0, 0.42, 0.01, 0.62, 0.8, 0.015, "fabric_sand"),
			P(0, 0.42, 0.02, 0.5, 0.65, 0.01, "poster:graff"),
			P(-0.28, 0.8, 0.025, 0.06, 0.04, 0.01, "fabric_sand"),
			P(0.28, 0.8, 0.025, 0.06, 0.04, 0.01, "fabric_sand"),
		]),
		I("sock", "Single sock", 0, 0.1, 0.16, 0.03, "floor", [
			P(0, 0.01, 0, 0.06, 0.015, 0.12, "fabric_ink"),
			P(0.02, 0.012, 0.04, 0.04, 0.012, 0.04, "fabric_ink"),
		]),
		I("towel_heap", "Towel heap", 0, 0.35, 0.28, 0.16, "floor", [
			P(0, 0.04, 0, 0.3, 0.06, 0.22, "fabric_sand"),
			P(0.02, 0.09, 0, 0.22, 0.05, 0.16, "glow_cyan"),
		]),
		I("bucket", "Bucket", 4, 0.22, 0.22, 0.24, "floor", [
			P(0, 0.1, 0, 0.18, 0.18, 0.18, "metal"),
			P(0, 0.2, 0, 0.16, 0.02, 0.04, "dark"),
		]),
		I("spray_can", "Spray can", 5, 0.08, 0.08, 0.18, "surface", [
			P(0, 0.07, 0, 0.05, 0.12, 0.05, "glow_pink"),
			P(0, 0.14, 0, 0.03, 0.03, 0.03, "metal"),
		]),
		I("stain_ring", "Mug ring", 0, 0.12, 0.12, 0.01, "surface", [
			P(0, 0.004, 0, 0.09, 0.006, 0.09, "glow_amber"),
		]),
		I("coin_dish", "Coin dish", 6, 0.12, 0.12, 0.03, "surface", [
			P(0, 0.01, 0, 0.1, 0.015, 0.1, "metal"),
			P(0.02, 0.02, 0, 0.025, 0.008, 0.025, "glow_amber"),
			P(-0.02, 0.02, 0.01, 0.02, 0.008, 0.02, "glow_warm"),
		]),
		I("key_bowl", "Key bowl", 4, 0.12, 0.1, 0.05, "surface", [
			P(0, 0.015, 0, 0.1, 0.025, 0.08, "stone"),
			P(0.01, 0.03, 0, 0.04, 0.01, 0.015, "metal"),
		]),
		I("mask", "Street mask", 7, 0.16, 0.08, 0.1, "surface", [
			P(0, 0.04, 0, 0.12, 0.06, 0.04, "plastic"),
			P(-0.03, 0.05, 0.02, 0.025, 0.02, 0.01, "glow_cyan"),
			P(0.03, 0.05, 0.02, 0.025, 0.02, 0.01, "glow_pink"),
		]),
		I("goggles", "Goggles", 12, 0.16, 0.08, 0.06, "surface", [
			P(0, 0.02, 0, 0.12, 0.03, 0.04, "dark"),
			P(-0.035, 0.03, 0.01, 0.04, 0.025, 0.02, "glow_cyan"),
			P(0.035, 0.03, 0.01, 0.04, 0.025, 0.02, "glow_cyan"),
		]),
	]


static func _wash() -> Array:
	return [
		I("toothbrush_cup", "Toothbrush cup", 3, 0.08, 0.08, 0.12, "surface", [
			P(0, 0.04, 0, 0.05, 0.07, 0.05, "plastic"),
			P(0, 0.09, 0, 0.012, 0.05, 0.012, "glow_cyan"),
			P(0.015, 0.08, 0, 0.01, 0.04, 0.01, "fabric_sand"),
		]),
		I("soap_bar", "Soap", 2, 0.1, 0.06, 0.03, "surface", [
			P(0, 0.012, 0, 0.08, 0.02, 0.045, "fabric_sand"),
		]),
		I("toilet_roll", "Toilet roll", 2, 0.1, 0.1, 0.1, "surface", [
			P(0, 0.04, 0, 0.08, 0.07, 0.08, "fabric_sand"),
			P(0, 0.04, 0, 0.03, 0.07, 0.03, "wood"),
		]),
		I("shampoo", "Shampoo bottle", 4, 0.08, 0.06, 0.18, "surface", [
			P(0, 0.07, 0, 0.05, 0.12, 0.04, "glow_cyan"),
			P(0, 0.14, 0, 0.03, 0.03, 0.025, "plastic"),
		]),
		I("rubber_duck", "Rubber duck", 5, 0.1, 0.08, 0.08, "surface", [
			P(0, 0.03, 0, 0.07, 0.045, 0.05, "glow_amber"),
			P(0.03, 0.05, 0.01, 0.03, 0.025, 0.025, "glow_amber"),
			P(0.04, 0.055, 0.02, 0.008, 0.008, 0.008, "dark"),
		]),
		I("fish_food", "Fish food", 4, 0.08, 0.06, 0.12, "surface", [
			P(0, 0.05, 0, 0.05, 0.09, 0.04, "glow_green"),
			P(0, 0.1, 0, 0.03, 0.02, 0.03, "plastic"),
		]),
		I("coral_chunk", "Coral chunk", 9, 0.14, 0.1, 0.1, "surface", [
			P(0, 0.03, 0, 0.1, 0.04, 0.07, "glow_pink"),
			P(0.02, 0.06, 0, 0.04, 0.05, 0.04, "glow_violet"),
			P(-0.02, 0.055, 0.01, 0.035, 0.04, 0.03, "glow_amber"),
		]),
		I("pill_bottle", "Pill bottle", 6, 0.06, 0.06, 0.1, "surface", [
			P(0, 0.04, 0, 0.04, 0.07, 0.04, "plastic"),
			P(0, 0.08, 0, 0.035, 0.015, 0.035, "glow_amber"),
		]),
		I("blister_pack", "Blister pack", 5, 0.12, 0.08, 0.015, "surface", [
			P(0, 0.004, 0, 0.1, 0.006, 0.06, "metal"),
			P(-0.02, 0.01, 0, 0.015, 0.008, 0.015, "glow_pink"),
			P(0.02, 0.01, 0, 0.015, 0.008, 0.015, "glow_cyan"),
		]),
		I("inhaler", "Inhaler", 7, 0.06, 0.04, 0.08, "surface", [
			P(0, 0.03, 0, 0.035, 0.05, 0.02, "plastic"),
			P(0, 0.055, 0, 0.02, 0.02, 0.015, "glow_cyan"),
		]),
	]
