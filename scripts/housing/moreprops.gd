extends RefCounted
## Round-three catalogue: wall art, rugs, curtains, dividers, bathroom,
## kitchen machines, hobby benches, and a few shop-only rarities.
## Rares are not on the home computer until a shop sells you one.


static func all() -> Array:
	var out: Array = []
	out.append_array(_story())
	out.append_array(_posters())
	out.append_array(_rugs())
	out.append_array(_curtains())
	out.append_array(_dividers())
	out.append_array(_bath())
	out.append_array(_kitchen())
	out.append_array(_hobby())
	out.append_array(_luxury())
	out.append_array(_rares())
	return out


static func P(x: float, y: float, z: float, sx: float, sy: float, sz: float, mat: String) -> Array:
	return [x, y, z, sx, sy, sz, mat]


static func I(id: String, name: String, cat: String, price: int, w: float, d: float, h: float, place: String, parts: Array, use := "", glow := "", rare := false, shop := "") -> Dictionary:
	return {
		"id": id, "name": name, "cat": cat, "price": price,
		"w": w, "d": d, "h": h, "place": place, "parts": parts,
		"surface": 0.0, "flat": h < 0.05, "word": "", "poster": "",
		"surfaces": [], "anim": "", "use": use, "glow": glow,
		"rare": rare, "shop": shop,
	}


static func _story() -> Array:
	return [
		I("paper_note", "Folded note", "decor", 2, 0.14, 0.1, 0.02, "surface", [
			P(0, 0.008, 0, 0.12, 0.012, 0.08, "fabric_sand"),
			P(0.02, 0.016, 0, 0.04, 0.006, 0.02, "glow_amber"),
		], "read"),
		I("pocket_terminal", "Pocket terminal", "tech", 40, 0.22, 0.14, 0.06, "surface", [
			P(0, 0.02, 0, 0.18, 0.03, 0.1, "dark"),
			P(0, 0.04, 0, 0.12, 0.02, 0.06, "screen"),
		], "read", "green"),
		I("eviction_slip", "Eviction slip", "decor", 1, 0.16, 0.12, 0.02, "surface", [
			P(0, 0.008, 0, 0.14, 0.012, 0.1, "fabric_sand"),
			P(0, 0.016, 0, 0.1, 0.006, 0.02, "glow_pink"),
		], "read"),
		I("go_bag", "Half-packed bag", "decor", 8, 0.35, 0.22, 0.28, "floor", [
			P(0, 0.1, 0, 0.28, 0.16, 0.16, "fabric_ink"),
			P(0.08, 0.16, 0.04, 0.1, 0.08, 0.08, "fabric_sand"),
			P(-0.1, 0.04, 0.08, 0.08, 0.04, 0.06, "dark"),
		], "read"),
		I("house_shrine", "Corner shrine", "decor", 30, 0.4, 0.28, 0.45, "floor", [
			P(0, 0.08, 0, 0.32, 0.12, 0.22, "wood"),
			P(0, 0.22, -0.06, 0.28, 0.2, 0.04, "wood_dark"),
			P(0, 0.28, 0.02, 0.04, 0.08, 0.04, "glow_amber"),
			P(-0.08, 0.18, 0.02, 0.05, 0.1, 0.04, "glow_pink"),
		], "read", "amber"),
		I("band_poster", "Band poster", "decor", 12, 0.7, 0.05, 0.95, "wall", [
			P(0, 0.45, 0.02, 0.62, 0.82, 0.02, "dark"),
			P(0, 0.45, 0.035, 0.52, 0.7, 0.012, "poster:band"),
		], "read"),
	]


static func _posters() -> Array:
	var specs := [
		["poster_moon", "Moon poster", "moon", 0.55, 0.8],
		["poster_noodle", "Noodle poster", "noodle", 0.7, 0.5],
		["poster_skull", "Skull poster", "skull", 0.5, 0.7],
		["poster_wave", "Wave poster", "wave", 0.9, 0.45],
		["poster_cat", "Cat poster", "catart", 0.5, 0.6],
		["poster_tower", "Tower poster", "tower", 0.45, 0.95],
		["poster_heart", "Heart poster", "heart", 0.55, 0.55],
		["poster_static", "Static poster", "static", 0.8, 0.55],
		["poster_dragon", "Dragon poster", "dragon", 0.85, 0.6],
		["poster_ferry", "Ferry poster", "ferry", 0.75, 0.48],
		["poster_saint", "Saint poster", "saint", 0.42, 0.9],
		["poster_rain", "Rain poster", "rainart", 0.6, 0.75],
		["poster_koi", "Koi poster", "koi", 0.8, 0.5],
		["poster_wire", "Wire poster", "wire", 0.5, 0.85],
		["poster_dock", "Dock poster", "dockart", 0.72, 0.48],
		["poster_mask", "Mask poster", "maskart", 0.48, 0.7],
	]
	var out: Array = []
	for s in specs:
		var ww := float(s[3])
		var hh := float(s[4])
		out.append(I(str(s[0]), str(s[1]), "decor", 10, ww + 0.08, 0.05, hh + 0.08, "wall", [
			P(0, hh * 0.5, 0.02, ww, hh, 0.02, "wood_dark"),
			P(0, hh * 0.5, 0.035, ww - 0.08, hh - 0.08, 0.012, "poster:" + str(s[2])),
		]))
	return out


static func _rugs() -> Array:
	return [
		I("rug_ink", "Ink rug", "decor", 45, 2.4, 1.6, 0.03, "floor", [P(0, 0.012, 0, 2.3, 0.02, 1.5, "fabric_ink")]),
		I("rug_sand", "Sand rug", "decor", 40, 1.8, 1.2, 0.03, "floor", [P(0, 0.012, 0, 1.7, 0.02, 1.1, "fabric_sand")]),
		I("rug_olive", "Olive rug", "decor", 42, 2.0, 1.3, 0.03, "floor", [P(0, 0.012, 0, 1.9, 0.02, 1.2, "fabric_olive")]),
		I("rug_gold_edge", "Gold-edge rug", "decor", 80, 2.6, 1.8, 0.04, "floor", [
			P(0, 0.012, 0, 2.5, 0.02, 1.7, "fabric_wine"),
			P(0, 0.028, 0, 2.2, 0.012, 1.4, "glow_amber"),
		]),
		I("rug_hall", "Narrow hall rug", "decor", 28, 0.7, 2.6, 0.03, "floor", [P(0, 0.012, 0, 0.62, 0.02, 2.4, "fabric_teal")]),
		I("rug_round_ink", "Round ink rug", "decor", 36, 1.5, 1.5, 0.03, "floor", [P(0, 0.012, 0, 1.4, 0.02, 1.4, "fabric_ink")]),
	]


static func _curtains() -> Array:
	return [
		I("curtain_heavy", "Heavy curtains", "decor", 35, 1.4, 0.12, 1.8, "wall", [
			P(-0.3, 0.8, 0.04, 0.35, 1.5, 0.06, "fabric_ink"),
			P(0.3, 0.8, 0.04, 0.35, 1.5, 0.06, "fabric_ink"),
			P(0, 1.55, 0.04, 1.2, 0.06, 0.08, "metal"),
		]),
		I("curtain_sheer", "Sheer curtains", "decor", 28, 1.3, 0.08, 1.6, "wall", [
			P(-0.28, 0.7, 0.03, 0.3, 1.3, 0.03, "fabric_sand"),
			P(0.28, 0.7, 0.03, 0.3, 1.3, 0.03, "fabric_sand"),
			P(0, 1.4, 0.04, 1.15, 0.05, 0.06, "wood"),
		]),
		I("blind_roll", "Roller blind", "decor", 22, 1.2, 0.08, 1.3, "wall", [
			P(0, 1.15, 0.03, 1.1, 0.08, 0.06, "metal"),
			P(0, 0.55, 0.04, 1.05, 1.0, 0.03, "fabric_ink"),
		]),
		I("noren", "Noren split curtain", "decor", 24, 1.1, 0.06, 1.1, "wall", [
			P(-0.22, 0.45, 0.03, 0.32, 0.8, 0.03, "fabric_wine"),
			P(0.22, 0.45, 0.03, 0.32, 0.8, 0.03, "fabric_wine"),
			P(0, 0.95, 0.04, 1.0, 0.05, 0.05, "wood"),
		]),
	]


static func _dividers() -> Array:
	return [
		I("divider_slat", "Slat screen", "decor", 55, 1.4, 0.12, 1.6, "floor", [
			P(-0.6, 0.75, 0, 0.06, 1.45, 0.06, "wood"),
			P(0.6, 0.75, 0, 0.06, 1.45, 0.06, "wood"),
			P(0, 0.8, 0, 1.15, 1.2, 0.03, "wood_dark"),
		]),
		I("divider_neon", "Neon screen", "decor", 70, 1.3, 0.1, 1.55, "floor", [
			P(-0.55, 0.75, 0, 0.06, 1.45, 0.06, "metal"),
			P(0.55, 0.75, 0, 0.06, 1.45, 0.06, "metal"),
			P(0, 0.8, 0, 1.0, 1.15, 0.03, "dark"),
			P(0, 1.15, 0.02, 0.8, 0.04, 0.02, "glow_pink"),
		], "", "pink"),
		I("divider_bead", "Bead curtain", "decor", 32, 1.0, 0.08, 1.7, "floor", [
			P(0, 1.6, 0, 0.9, 0.05, 0.05, "wood"),
			P(-0.25, 0.75, 0, 0.04, 1.4, 0.04, "glow_amber"),
			P(0, 0.75, 0, 0.04, 1.4, 0.04, "glow_cyan"),
			P(0.25, 0.75, 0, 0.04, 1.4, 0.04, "glow_pink"),
		]),
	]


static func _bath() -> Array:
	return [
		I("bath_mat", "Bath mat", "bath", 8, 0.5, 0.7, 0.03, "floor", [P(0, 0.012, 0, 0.45, 0.02, 0.62, "fabric_sand")]),
		I("medicine_cabinet", "Medicine cabinet", "bath", 40, 0.55, 0.16, 0.6, "wall", [
			P(0, 0.28, 0.04, 0.48, 0.5, 0.12, "plastic"),
			P(0, 0.3, 0.1, 0.36, 0.32, 0.02, "glow_cyan"),
		]),
		I("towel_hook", "Towel on a hook", "bath", 6, 0.2, 0.1, 0.45, "wall", [
			P(0, 0.35, 0.04, 0.06, 0.06, 0.04, "metal"),
			P(0, 0.16, 0.06, 0.16, 0.28, 0.04, "fabric_sand"),
		]),
		I("scale_pad", "Floor scale", "bath", 15, 0.3, 0.3, 0.04, "floor", [
			P(0, 0.015, 0, 0.26, 0.025, 0.26, "plastic"),
			P(0, 0.03, 0, 0.08, 0.01, 0.04, "glow_green"),
		]),
		I("laundry_basket", "Laundry basket", "bath", 12, 0.4, 0.3, 0.4, "floor", [
			P(0, 0.18, 0, 0.34, 0.32, 0.24, "fabric_olive"),
			P(0, 0.36, 0, 0.3, 0.04, 0.2, "dark"),
		]),
		I("heater_bar", "Wall heater", "bath", 30, 0.6, 0.1, 0.25, "wall", [
			P(0, 0.1, 0.04, 0.5, 0.16, 0.06, "metal"),
			P(0, 0.1, 0.07, 0.4, 0.04, 0.02, "glow_amber"),
		], "", "amber"),
	]


static func _kitchen() -> Array:
	return [
		I("rice_cooker", "Rice cooker", "kitchen", 35, 0.28, 0.28, 0.26, "surface", [
			P(0, 0.1, 0, 0.22, 0.16, 0.22, "plastic"),
			P(0, 0.2, 0, 0.18, 0.06, 0.18, "metal"),
			P(0.06, 0.12, 0.1, 0.03, 0.02, 0.01, "glow_amber"),
		], "", "amber"),
		I("toaster", "Toaster", "kitchen", 18, 0.22, 0.14, 0.16, "surface", [
			P(0, 0.06, 0, 0.18, 0.1, 0.1, "metal"),
			P(-0.04, 0.12, 0, 0.04, 0.04, 0.02, "dark"),
			P(0.04, 0.12, 0, 0.04, 0.04, 0.02, "dark"),
		]),
		I("range_hood", "Range hood", "kitchen", 60, 0.7, 0.4, 0.35, "wall", [
			P(0, 0.12, 0.12, 0.62, 0.18, 0.28, "metal"),
			P(0, 0.02, 0.16, 0.5, 0.03, 0.2, "glow_warm"),
		]),
		I("dish_rack", "Dish rack", "kitchen", 12, 0.4, 0.22, 0.28, "surface", [
			P(0, 0.04, 0, 0.34, 0.04, 0.16, "metal"),
			P(-0.08, 0.14, 0, 0.04, 0.16, 0.1, "plastic"),
			P(0.06, 0.12, 0, 0.08, 0.12, 0.08, "glow_cyan"),
		]),
		I("water_boiler", "Water boiler", "kitchen", 22, 0.16, 0.16, 0.28, "surface", [
			P(0, 0.12, 0, 0.12, 0.2, 0.12, "metal"),
			P(0, 0.24, 0, 0.06, 0.04, 0.06, "dark"),
			P(0.04, 0.14, 0.06, 0.02, 0.02, 0.01, "glow_green"),
		], "", "green"),
		I("chopping_block", "Chopping block", "kitchen", 14, 0.4, 0.28, 0.08, "surface", [
			P(0, 0.03, 0, 0.36, 0.05, 0.24, "wood"),
			P(0.1, 0.06, 0, 0.04, 0.01, 0.16, "metal"),
		]),
		I("spice_rack", "Spice rack", "kitchen", 16, 0.32, 0.1, 0.28, "wall", [
			P(0, 0.12, 0.04, 0.28, 0.22, 0.06, "wood"),
			P(-0.08, 0.14, 0.06, 0.04, 0.08, 0.04, "glow_amber"),
			P(0, 0.14, 0.06, 0.04, 0.1, 0.04, "glow_green"),
			P(0.08, 0.12, 0.06, 0.04, 0.07, 0.04, "glow_pink"),
		]),
		I("trash_bin", "Trash bin", "kitchen", 10, 0.28, 0.28, 0.4, "floor", [
			P(0, 0.18, 0, 0.24, 0.32, 0.24, "metal"),
			P(0, 0.36, 0, 0.22, 0.04, 0.2, "dark"),
		]),
	]


static func _hobby() -> Array:
	return [
		I("cyber_bench", "Cyberware bench", "tech", 220, 1.4, 0.7, 0.95, "floor", [
			P(0, 0.4, 0, 1.3, 0.75, 0.6, "cabinet"),
			P(0, 0.8, 0, 1.35, 0.06, 0.65, "metal"),
			P(-0.3, 0.95, 0, 0.2, 0.25, 0.15, "glow_cyan"),
			P(0.35, 0.9, 0.05, 0.15, 0.12, 0.1, "glow_pink"),
		], "", "cyan"),
		I("synth_keys", "Synth keyboard", "tech", 160, 1.1, 0.35, 0.12, "surface", [
			P(0, 0.04, 0, 1.0, 0.06, 0.28, "dark"),
			P(0, 0.08, 0, 0.85, 0.02, 0.08, "plastic"),
			P(-0.3, 0.09, 0.08, 0.08, 0.02, 0.04, "glow_pink"),
			P(0.2, 0.09, 0.08, 0.08, 0.02, 0.04, "glow_cyan"),
		], "", "pink"),
		I("synth_rack", "Synth module rack", "tech", 180, 0.5, 0.35, 0.7, "floor", [
			P(0, 0.32, 0, 0.42, 0.6, 0.28, "dark"),
			P(0, 0.45, 0.15, 0.3, 0.08, 0.02, "glow_green"),
			P(0, 0.3, 0.15, 0.3, 0.06, 0.02, "glow_amber"),
			P(0, 0.16, 0.15, 0.3, 0.05, 0.02, "glow_pink"),
		], "", "green"),
		I("pirate_radio", "Pirate radio", "tech", 90, 0.4, 0.28, 0.35, "surface", [
			P(0, 0.12, 0, 0.32, 0.2, 0.2, "rust"),
			P(0, 0.16, 0.1, 0.12, 0.06, 0.02, "glow_amber"),
			P(0.1, 0.28, 0, 0.015, 0.16, 0.015, "metal"),
		], "", "amber"),
		I("mic_stand", "Mic on a stand", "tech", 40, 0.25, 0.25, 1.2, "floor", [
			P(0, 0.55, 0, 0.04, 1.05, 0.04, "metal"),
			P(0, 1.1, 0.04, 0.06, 0.1, 0.06, "dark"),
			P(0, 0.04, 0, 0.18, 0.04, 0.18, "metal"),
		]),
		I("soldering_station", "Soldering station", "tech", 70, 0.45, 0.32, 0.2, "surface", [
			P(0, 0.06, 0, 0.38, 0.08, 0.26, "metal"),
			P(-0.1, 0.14, 0, 0.06, 0.1, 0.06, "dark"),
			P(0.08, 0.12, 0.04, 0.1, 0.04, 0.08, "glow_amber"),
		], "", "amber"),
		I("parts_tray", "Parts tray", "tech", 15, 0.3, 0.2, 0.05, "surface", [
			P(0, 0.015, 0, 0.26, 0.025, 0.16, "metal"),
			P(-0.06, 0.03, 0, 0.04, 0.015, 0.04, "glow_green"),
			P(0.05, 0.03, 0.02, 0.03, 0.012, 0.03, "glow_pink"),
		]),
		I("amp_head", "Amp head", "tech", 85, 0.5, 0.28, 0.28, "floor", [
			P(0, 0.12, 0, 0.44, 0.2, 0.22, "fabric_ink"),
			P(0, 0.16, 0.11, 0.16, 0.1, 0.02, "dark"),
			P(0.12, 0.18, 0.12, 0.03, 0.03, 0.01, "glow_green"),
		], "", "green"),
	]


static func _luxury() -> Array:
	return [
		I("marble_plinth", "Marble plinth", "decor", 140, 0.45, 0.45, 0.7, "floor", [
			P(0, 0.32, 0, 0.36, 0.6, 0.36, "stone"),
			P(0, 0.64, 0, 0.4, 0.06, 0.4, "stone"),
		]),
		I("wine_wall", "Wine wall", "kitchen", 260, 1.2, 0.25, 1.5, "floor", [
			P(0, 0.7, 0, 1.1, 1.35, 0.18, "wood_dark"),
			P(-0.3, 0.5, 0.1, 0.06, 0.22, 0.06, "glow_green"),
			P(0, 0.8, 0.1, 0.06, 0.24, 0.06, "glow_wine"),
			P(0.3, 0.45, 0.1, 0.06, 0.2, 0.06, "glow_amber"),
			P(-0.15, 1.05, 0.1, 0.06, 0.2, 0.06, "dark"),
		], "", "wine"),
		I("chaise_gold", "Gilded chaise", "seating", 320, 1.8, 0.7, 0.7, "floor", [
			P(0, 0.22, 0, 1.6, 0.24, 0.55, "fabric_gold"),
			P(-0.7, 0.45, -0.1, 0.2, 0.4, 0.5, "fabric_gold"),
			P(0, 0.08, 0, 1.5, 0.06, 0.4, "glow_amber"),
		], "sit", "amber"),
		I("floor_vase", "Floor vase", "decor", 90, 0.3, 0.3, 0.7, "floor", [
			P(0, 0.28, 0, 0.18, 0.5, 0.18, "stone"),
			P(0, 0.55, 0, 0.12, 0.08, 0.12, "glow_cyan"),
		]),
		I("art_plinth_light", "Lit plinth", "decor", 180, 0.4, 0.4, 1.0, "floor", [
			P(0, 0.4, 0, 0.3, 0.75, 0.3, "dark"),
			P(0, 0.85, 0, 0.16, 0.2, 0.16, "glow_violet"),
			P(0, 0.2, 0, 0.34, 0.04, 0.34, "glow_cyan"),
		], "", "violet"),
	]


static func _rares() -> Array:
	return [
		I("antique_radio", "Pre-collapse radio", "tech", 480, 0.4, 0.25, 0.28, "surface", [
			P(0, 0.1, 0, 0.32, 0.16, 0.18, "wood"),
			P(0, 0.12, 0.09, 0.14, 0.08, 0.02, "fabric_sand"),
			P(0.1, 0.16, 0, 0.04, 0.04, 0.04, "metal"),
		], "read", "", true, "market"),
		I("real_fern", "Real fern", "plants", 640, 0.4, 0.4, 0.55, "floor", [
			P(0, 0.08, 0, 0.22, 0.14, 0.22, "stone"),
			P(0, 0.28, 0, 0.28, 0.28, 0.28, "plant"),
			P(0.06, 0.4, 0.04, 0.16, 0.16, 0.16, "plant_dark"),
		], "", "", true, "market"),
		I("signed_poster", "Signed band poster", "decor", 520, 0.7, 0.05, 0.95, "wall", [
			P(0, 0.45, 0.02, 0.62, 0.82, 0.02, "wood"),
			P(0, 0.45, 0.035, 0.52, 0.68, 0.012, "poster:band"),
			P(0.15, 0.2, 0.045, 0.12, 0.04, 0.01, "glow_amber"),
		], "read", "", true, "market"),
		I("porcelain_cat", "Porcelain cat", "decor", 390, 0.16, 0.18, 0.22, "surface", [
			P(0, 0.06, 0, 0.12, 0.08, 0.14, "plastic"),
			P(0, 0.14, 0.02, 0.07, 0.07, 0.06, "plastic"),
			P(0.02, 0.16, 0.05, 0.015, 0.015, 0.01, "glow_amber"),
		], "", "", true, "market"),
		I("prewar_clock", "Pre-war clock", "decor", 450, 0.22, 0.1, 0.28, "surface", [
			P(0, 0.12, 0, 0.16, 0.2, 0.06, "wood"),
			P(0, 0.14, 0.035, 0.1, 0.1, 0.015, "fabric_sand"),
			P(0, 0.14, 0.045, 0.01, 0.05, 0.01, "dark"),
		], "read", "", true, "market"),
		I("jade_bonsai", "Jade bonsai", "plants", 1400, 0.28, 0.22, 0.32, "surface", [
			P(0, 0.04, 0, 0.22, 0.06, 0.16, "stone"),
			P(0, 0.14, 0, 0.04, 0.14, 0.04, "wood_dark"),
			P(-0.05, 0.22, 0, 0.1, 0.06, 0.08, "glow_green"),
			P(0.05, 0.24, 0.02, 0.08, 0.05, 0.07, "plant"),
		], "", "", true, "crown"),
		I("gold_record", "Gold pressing", "decor", 1800, 0.32, 0.32, 0.04, "wall", [
			P(0, 0.16, 0.02, 0.28, 0.28, 0.02, "dark"),
			P(0, 0.16, 0.035, 0.2, 0.2, 0.012, "glow_amber"),
		], "read", "amber", true, "crown"),
		I("holo_bust", "Holo bust", "decor", 2200, 0.3, 0.3, 0.55, "floor", [
			P(0, 0.08, 0, 0.24, 0.12, 0.24, "dark"),
			P(0, 0.28, 0, 0.14, 0.28, 0.12, "glow_violet"),
			P(0, 0.42, 0.04, 0.08, 0.08, 0.06, "glow_cyan"),
		], "", "violet", true, "crown"),
	]
