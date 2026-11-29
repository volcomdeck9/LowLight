extends RefCounted
## Decor the city hands you for having lived in it. Locked until the stat
## is true. Placing one is free; the price of it was the work.


static func all() -> Array:
	var out: Array = []
	for spec in _specs():
		out.append(_item(spec))
	return out


static func unlocked(id: String) -> bool:
	match id:
		"receipt_frame": return Game.deliveries >= 1
		"plaque_courier": return Game.deliveries >= 4
		"plaque_pilot": return Game.deliveries >= 10
		"plaque_fixer": return Game.deliveries >= 20
		"plaque_legend": return Game.deliveries >= 35
		"route_pin": return Game.deliveries >= 6
		"express_tag": return Game.deliveries >= 8
		"chip_one": return Game.poker_wins >= 1
		"trophy_chips": return Game.poker_wins >= 5
		"trophy_case": return Game.poker_wins >= 12
		"drift_cup": return Game.best_drift >= 40
		"drift_gold": return Game.best_drift >= 180
		"heights_scope": return _drop("HEIGHTS")
		"spire_shard": return _drop("SPIRE")
		"dock_buoy": return _drop("DOCK")
		"crown_key": return _drop("CROWN")
		"arcology_chip": return _drop("ARCOLOGY")
		"block_ticket": return _drop("BLOCK")
		"lease_stub": return Game.lease_paid >= Game.LEASE_STEP
		"lease_seal": return Game.owns_home()
		"week_clock": return Game.day >= 8
		"night_stamp": return Game.day >= 3
		_: return false


static func _drop(prefix: String) -> bool:
	var drops = Game.get("drops")
	if typeof(drops) != TYPE_DICTIONARY:
		return false
	for k in drops.keys():
		if str(k).begins_with(prefix) and int(drops[k]) > 0:
			return true
	return false


static func _specs() -> Array:
	return [
		["receipt_frame", "First receipt", "wall", 0.42, 0.06, 0.32],
		["plaque_courier", "Courier plaque", "wall", 0.5, 0.06, 0.28],
		["plaque_pilot", "Pilot plaque", "wall", 0.5, 0.06, 0.28],
		["plaque_fixer", "Fixer plaque", "wall", 0.55, 0.06, 0.32],
		["plaque_legend", "Legend plaque", "wall", 0.6, 0.06, 0.36],
		["route_pin", "Route pin board", "wall", 0.46, 0.06, 0.4],
		["express_tag", "Express tag", "wall", 0.28, 0.05, 0.2],
		["chip_one", "Poker chip", "floor", 0.16, 0.16, 0.04],
		["trophy_chips", "Poker chip stack", "floor", 0.18, 0.18, 0.12],
		["trophy_case", "Chip case", "floor", 0.28, 0.2, 0.1],
		["drift_cup", "Drift cup", "floor", 0.22, 0.22, 0.32],
		["drift_gold", "Gold drift cup", "floor", 0.24, 0.24, 0.38],
		["heights_scope", "Heights scope", "floor", 0.2, 0.36, 0.28],
		["spire_shard", "Spire shard", "floor", 0.16, 0.16, 0.34],
		["dock_buoy", "Dock buoy", "floor", 0.22, 0.22, 0.4],
		["crown_key", "Crown key", "floor", 0.28, 0.1, 0.06],
		["arcology_chip", "Arcology chip", "floor", 0.14, 0.1, 0.04],
		["block_ticket", "Block ticket", "wall", 0.26, 0.04, 0.16],
		["lease_stub", "Lease stub", "wall", 0.24, 0.04, 0.16],
		["lease_seal", "Lease seal", "floor", 0.2, 0.2, 0.06],
		["week_clock", "Week clock", "floor", 0.16, 0.1, 0.22],
		["night_stamp", "Night stamp", "wall", 0.22, 0.04, 0.22],
	]


static func _item(spec: Array) -> Dictionary:
	var id := str(spec[0])
	var place := str(spec[2])
	var w := float(spec[3])
	var d := float(spec[4])
	var h := float(spec[5])
	var parts: Array = []
	if place == "wall":
		parts = [
			[0, h * 0.5, 0.02, w * 0.9, h * 0.85, 0.02, "wood_dark"],
			[0, h * 0.55, 0.04, w * 0.55, h * 0.4, 0.012, "glow_amber"],
			[0, h * 0.28, 0.04, w * 0.4, 0.04, 0.01, "metal"],
		]
	elif id.begins_with("drift"):
		parts = [
			[0, 0.04, 0, w, 0.06, d, "wood"],
			[0, h * 0.45, 0, w * 0.55, h * 0.7, d * 0.55, "glow_amber" if id.ends_with("gold") else "metal"],
			[0, h * 0.86, 0, w * 0.35, 0.06, d * 0.35, "glow_cyan"],
		]
	elif id.begins_with("chip"):
		parts = [
			[0, 0.02, 0, w, 0.03, d, "dark"],
			[0, h * 0.6, 0, w * 0.8, maxf(h * 0.5, 0.03), d * 0.8, "glow_pink"],
			[0.04, h * 0.7, 0, w * 0.3, 0.02, d * 0.3, "glow_amber"],
		]
	else:
		parts = [
			[0, h * 0.35, 0, w * 0.8, h * 0.55, d * 0.7, "metal"],
			[0, h * 0.75, 0, w * 0.35, h * 0.3, d * 0.35, "glow_cyan"],
			[0, 0.02, 0, w, 0.04, d, "wood_dark"],
		]
	return {
		"id": id, "name": str(spec[1]), "cat": "decor", "price": 0,
		"w": w, "d": d, "h": h, "place": place, "parts": parts,
		"surface": 0.0, "flat": h < 0.05, "word": "", "poster": "",
		"surfaces": [], "anim": "", "use": "", "glow": "",
		"trophy": true,
	}
