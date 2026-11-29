extends RefCounted
## Mid-tier personality and luxury pieces. Each id is its own silhouette.


static func all() -> Array:
	var out: Array = []
	for spec in _specs():
		out.append(_item(spec))
	return out


static func _specs() -> Array:
	# id, name, cat, price, w, d, h, place, style, mat, accent
	return [
		["booth_corner", "Corner booth", "seating", 140, 1.4, 1.1, 0.9, "floor", 0, "fabric_wine", "wood"],
		["velvet_stool", "Velvet stool", "seating", 45, 0.4, 0.4, 0.55, "floor", 0, "fabric_ink", "metal"],
		["sling_chair", "Sling chair", "seating", 70, 0.7, 0.7, 0.85, "floor", 0, "fabric_sand", "metal"],
		["floor_cushion_wide", "Wide floor cushion", "seating", 25, 0.9, 0.9, 0.18, "floor", 5, "fabric_teal", "fabric_olive"],
		["diner_stool", "Diner stool", "seating", 40, 0.38, 0.38, 0.75, "floor", 0, "plastic", "metal"],
		["lounge_pod", "Lounge pod", "seating", 220, 1.1, 1.1, 1.05, "floor", 0, "fabric_ink", "glow_cyan"],
		["bench_pad", "Padded bench", "seating", 80, 1.6, 0.5, 0.48, "floor", 1, "fabric_olive", "wood"],
		["throne_low", "Low throne", "seating", 160, 0.8, 0.75, 1.05, "floor", 0, "fabric_gold", "wood_dark"],
		["lacquer_low", "Lacquer table", "tables", 90, 1.1, 0.6, 0.28, "floor", 1, "wood_dark", "glow_amber"],
		["glass_round", "Round glass table", "tables", 100, 0.9, 0.9, 0.4, "floor", 1, "glass", "metal"],
		["altar_table", "Altar table", "tables", 130, 1.2, 0.45, 0.7, "floor", 1, "wood", "glow_pink"],
		["tea_stand", "Tea stand", "tables", 55, 0.4, 0.4, 0.62, "floor", 1, "wood", "plastic"],
		["console_slim", "Slim console", "tables", 75, 1.4, 0.32, 0.7, "floor", 1, "cabinet", "metal"],
		["scroll_hang", "Hanging scroll", "decor", 40, 0.45, 0.05, 1.2, "wall", 2, "fabric_sand", "glow_amber"],
		["neon_kanji_sign", "Neon kanji", "signs", 60, 0.7, 0.06, 0.7, "wall", 2, "dark", "glow_pink"],
		["photo_triptych", "Photo triptych", "decor", 35, 0.9, 0.05, 0.4, "wall", 2, "wood", "screen"],
		["tapestry_ink", "Ink tapestry", "decor", 70, 1.1, 0.06, 1.4, "wall", 2, "fabric_ink", "glow_violet"],
		["mirror_round", "Round mirror", "decor", 50, 0.55, 0.06, 0.55, "wall", 2, "metal", "glass"],
		["window_fake", "Fake window", "decor", 45, 0.8, 0.08, 1.0, "wall", 2, "wood_dark", "glow_cyan"],
		["holo_portrait", "Holo portrait", "decor", 85, 0.6, 0.06, 0.45, "wall", 2, "dark", "glow_cyan"],
		["tube_floor", "Tube lamp", "lights", 40, 0.2, 0.2, 1.3, "floor", 3, "metal", "glow_warm"],
		["orb_lamp", "Orb lamp", "lights", 55, 0.35, 0.35, 0.45, "floor", 3, "dark", "glow_violet"],
		["strip_cornice", "Cornice strip", "lights", 30, 1.2, 0.08, 0.08, "wall", 2, "metal", "glow_amber"],
		["lantern_pair", "Paired lanterns", "lights", 35, 0.5, 0.2, 0.4, "floor", 3, "wood", "glow_amber"],
		["bulb_cluster", "Bulb cluster", "lights", 48, 0.4, 0.4, 0.55, "floor", 3, "metal", "glow_warm"],
		["bar_neon_corner", "Corner neon", "lights", 65, 0.15, 0.15, 1.1, "floor", 3, "dark", "glow_pink"],
		["velvet_daybed", "Velvet daybed", "beds", 240, 1.9, 0.8, 0.55, "floor", 0, "fabric_wine", "wood_dark"],
		["marble_basin", "Marble basin", "bath", 180, 0.6, 0.45, 0.7, "floor", 4, "stone", "metal"],
		["gold_screen", "Gilded screen", "decor", 200, 1.4, 0.12, 1.6, "floor", 4, "wood_dark", "glow_amber"],
		["crystal_stand", "Crystal stand", "decor", 160, 0.35, 0.35, 0.9, "floor", 4, "glass", "glow_cyan"],
		["silk_rug", "Silk rug", "decor", 110, 2.2, 1.4, 0.03, "floor", 5, "fabric_gold", "fabric_wine"],
		["ebony_chest", "Ebony chest", "storage", 150, 0.9, 0.45, 0.5, "floor", 4, "wood_dark", "glow_amber"],
		["fountain_bowl", "Fountain bowl", "decor", 190, 0.7, 0.7, 0.45, "floor", 4, "stone", "glow_cyan"],
		["canopy_drape", "Canopy drape", "decor", 130, 1.5, 0.4, 2.0, "floor", 4, "fabric_ink", "metal"],
		["noodle_stool", "Noodle stool", "seating", 22, 0.35, 0.35, 0.48, "floor", 0, "wood", "plastic"],
		["crate_seat", "Crate seat", "seating", 15, 0.45, 0.45, 0.42, "floor", 1, "wood", "rust"],
		["radio_crate", "Radio crate", "tech", 40, 0.5, 0.4, 0.35, "floor", 4, "wood", "glow_green"],
		["plant_stand", "Plant stand", "plants", 30, 0.35, 0.35, 0.7, "floor", 4, "metal", "plant"],
		["shoe_shelf", "Shoe shelf", "storage", 35, 0.7, 0.3, 0.5, "floor", 1, "wood", "fabric_sand"],
		["coat_hook_rack", "Coat rack", "decor", 28, 0.4, 0.4, 1.5, "floor", 3, "wood", "metal"],
		["wall_clock_round", "Round wall clock", "decor", 32, 0.4, 0.06, 0.4, "wall", 2, "metal", "glow_amber"],
		["mail_slot", "Mail slot", "decor", 18, 0.3, 0.08, 0.16, "wall", 2, "metal", "dark"],
		["incense_bowl", "Incense bowl", "decor", 20, 0.2, 0.2, 0.1, "surface", 4, "stone", "glow_amber"],
		["velvet_ottoman", "Velvet ottoman", "seating", 60, 0.6, 0.45, 0.4, "floor", 1, "fabric_wine", "wood"],
	]


static func _item(spec: Array) -> Dictionary:
	var w := float(spec[4])
	var d := float(spec[5])
	var h := float(spec[6])
	var style := int(spec[8])
	var mat := str(spec[9])
	var accent := str(spec[10])
	var parts: Array = []
	match style:
		0:
			parts = [
				[0, 0.22, 0, w * 0.9, 0.16, d * 0.85, mat],
				[0, h * 0.62, -d * 0.35, w * 0.9, h * 0.55, 0.08, mat],
				[-w * 0.42, 0.28, 0, 0.08, 0.4, d * 0.7, accent],
				[w * 0.42, 0.28, 0, 0.08, 0.4, d * 0.7, accent],
			]
		1:
			parts = [
				[0, h * 0.85, 0, w, 0.06, d, mat],
				[-w * 0.35, h * 0.4, -d * 0.3, 0.06, h * 0.75, 0.06, accent],
				[w * 0.35, h * 0.4, -d * 0.3, 0.06, h * 0.75, 0.06, accent],
				[-w * 0.35, h * 0.4, d * 0.3, 0.06, h * 0.75, 0.06, accent],
				[w * 0.35, h * 0.4, d * 0.3, 0.06, h * 0.75, 0.06, accent],
			]
		2:
			parts = [
				[0, h * 0.5, 0.02, w * 0.92, h * 0.9, 0.02, mat],
				[0, h * 0.5, 0.035, w * 0.7, h * 0.65, 0.012, accent],
			]
		3:
			parts = [
				[0, 0.04, 0, w * 0.8, 0.06, d * 0.8, mat],
				[0, h * 0.45, 0, 0.06, h * 0.7, 0.06, mat],
				[0, h * 0.82, 0, w * 0.55, 0.1, d * 0.55, accent],
			]
		4:
			parts = [
				[0, h * 0.35, 0, w * 0.85, h * 0.55, d * 0.85, mat],
				[0, h * 0.75, 0, w * 0.45, h * 0.25, d * 0.45, accent],
				[0, 0.03, 0, w, 0.05, d, "dark"],
			]
		_:
			parts = [
				[0, 0.012, 0, w * 0.96, 0.02, d * 0.96, mat],
				[0, 0.02, 0, w * 0.55, 0.012, d * 0.4, accent],
			]
	var surface := h if style == 1 else 0.0
	return {
		"id": str(spec[0]), "name": str(spec[1]), "cat": str(spec[2]), "price": int(spec[3]),
		"w": w, "d": d, "h": h, "place": str(spec[7]), "parts": parts,
		"surface": surface, "flat": h < 0.05, "word": "", "poster": "",
		"surfaces": [], "anim": "", "use": "sit" if style == 0 else "",
		"glow": "amber" if accent.begins_with("glow") else "",
		"extra": true,
	}
