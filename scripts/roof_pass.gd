extends RefCounted
## Roof pass (1 Dec 2026, the detail queue; the user: "point out the top of buildings and address them like we did
## the 1st floor"). Downtown's stepped towers: each lower tier's setback (the ring of roof left round the tier
## above, read back from `island.towers`) was bare. Now: a parapet with coping round its outer edge, the twin rails
## of a window-cleaning cradle (BMU track) round the ring, louvred plant at two corners and a pair of cooling-tower
## fans at a third, and an exhaust stack. Sides where a landing pad (upper.gd `pads`) sits at that height are left
## clear. Drawn after deco_kit.gd (which crowns the top tier). No random numbers (hashes); nothing solid.
## `LOWLIGHT_ROOFPASS=off` leaves it out; `LOWLIGHT_ROOFPASS_STATS=1` prints counts.

const Props := preload("res://scripts/expansion/flats_props.gd")
const Tex := preload("res://scripts/textures.gd")

var isl
var stats := {"setbacks": 0, "plant": 0, "fans": 0, "stacks": 0, "sides_left": 0}


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_ROOFPASS") != "off"


func build(island) -> void:
	if not enabled():
		return
	isl = island
	var rng := RandomNumberGenerator.new()
	rng.seed = 1122027
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile) if Tex.Hd.size() > 0 else tex
	var old_louvre: Texture2D = Tex.panel(rng, Color(0.3, 0.3, 0.29), Color(0.12, 0.12, 0.12))   # drawn for its numbers
	isl._def("rp_louvre", Tex.Hd.cached("louvre") if Tex.Hd.size() > 0 else G.call(old_louvre, "metal"))
	isl._def("rp_fan", G.call(Tex.noise(rng, Color(0.4, 0.4, 0.38), 0.05), "metal"))
	# Tiers of one tower share their centre: group them, lowest first.
	var by := {}
	for part: Dictionary in isl.towers:
		if part["kind"] != "tier":
			continue
		var b: AABB = part["box"]
		var key := Vector2i(roundi(b.get_center().x), roundi(b.get_center().z))
		if not by.has(key):
			by[key] = []
		by[key].append(b)
	for key in by:
		var tiers: Array = by[key]
		tiers.sort_custom(func(p: AABB, q: AABB) -> bool: return p.position.y < q.position.y)
		for i in tiers.size() - 1:
			_setback(tiers[i], tiers[i + 1])
	if OS.get_environment("LOWLIGHT_ROOFPASS_STATS") != "":
		print("ROOF PASS: ", stats)


func _h(v: Vector3, salt: int) -> int:
	return absi(hash(Vector4i(roundi(v.x * 4.0), roundi(v.y * 4.0), roundi(v.z * 4.0), salt)))


## Is there a landing pad hanging off this side of the setback?
func _pad_side(c: Vector3, y: float, n: Vector3, reach: float) -> bool:
	for p: Dictionary in isl.upper.pads:
		var at: Vector3 = p["pos"]
		if absf(at.y - y) > 3.0:
			continue
		var d := Vector3(at.x - c.x, 0, at.z - c.z)
		if d.dot(n) > reach * 0.5 and d.length() < reach + 14.0:
			return true
	return false


func _setback(low: AABB, high: AABB) -> void:
	var c := low.get_center()
	var y := low.end.y
	var s := minf(low.size.x, low.size.z)
	var inner := minf(high.size.x, high.size.z)
	var ring := (s - inner) / 2.0
	if ring < 1.4:
		return
	stats["setbacks"] += 1
	var hv := _h(Vector3(c.x, y, c.z), 5)
	var sides: Array = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var clear := []
	for n: Vector3 in sides:
		clear.append(not _pad_side(c, y, n, s / 2.0))
	# Parapet and coping round the outer edge (sides with a pad keep a low kerb only, the pad's own rail does the rest).
	for k in 4:
		var n: Vector3 = sides[k]
		var along := Vector3(absf(n.z), 0, absf(n.x))
		var tall := 0.9 if clear[k] else 0.25
		if not clear[k]:
			stats["sides_left"] += 1
		isl._box("concrete", c + n * (s / 2.0 - 0.12) + Vector3(0, y - c.y + tall / 2.0, 0), along * (s - 0.02) + n.abs() * 0.24 + Vector3(0, tall, 0), 2.0)
		isl._box("rf_coping", c + n * (s / 2.0 - 0.1) + Vector3(0, y - c.y + tall + 0.04, 0), along * (s + 0.1) + n.abs() * 0.38 + Vector3(0, 0.08, 0), 2.0)
	# The cradle track: two rails on sleepers round the middle of the ring.
	var mid := inner / 2.0 + ring / 2.0
	for k in 4:
		if not clear[k]:
			continue
		var n: Vector3 = sides[k]
		var along := Vector3(absf(n.z), 0, absf(n.x))
		var run := mid * 2.0
		for e in [-0.35, 0.35]:
			isl._box("metal", c + n * (mid + e) + Vector3(0, y - c.y + 0.12, 0), along * run + n.abs() * 0.1 + Vector3(0, 0.12, 0), 1.0)
		var sleepers := int(run / 1.5)
		for i in sleepers:
			var u := (float(i) - float(sleepers - 1) / 2.0) * 1.5
			isl._box("concrete", c + n * mid + along * u + Vector3(0, y - c.y + 0.03, 0), along * 0.25 + n.abs() * 1.0 + Vector3(0, 0.06, 0), 1.0)
	# Corners: plant, plant, fans, a stack (turned by the hash).
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var cell := minf(ring - 0.5, 2.6)
	for k in 4:
		var cc: Vector2 = corners[(hv + k) % 4]
		# A corner is clear when both its sides are.
		var sx := 0 if cc.x > 0.0 else 1
		var sz := 2 if cc.y > 0.0 else 3
		if not clear[sx] or not clear[sz]:
			continue
		var at := c + Vector3(cc.x * (s / 2.0 - 0.35 - cell / 2.0), y - c.y, cc.y * (s / 2.0 - 0.35 - cell / 2.0))
		match k:
			0, 1:
				var ht := 1.4 + float((hv >> (3 + k)) % 3) * 0.3
				isl._box("rp_louvre", at + Vector3(0, ht / 2.0, 0), Vector3(cell, ht, cell), 1.2)
				isl._box("metal", at + Vector3(0, ht + 0.04, 0), Vector3(cell + 0.1, 0.08, cell + 0.1), 1.0)
				isl._box("metal", at + Vector3(0, ht + 0.3, 0), Vector3(cell * 0.4, 0.5, cell * 0.4), 1.0)
				# A caged bulkhead lamp over the plant's door, on the face toward the ring's middle (self-lit, no light).
				var inward := Vector3(-cc.x, 0, 0) if k == 0 else Vector3(0, 0, -cc.y)
				var lamp := at + inward * (cell / 2.0 + 0.09) + Vector3(0, ht - 0.35, 0)
				isl._box("metal", lamp, Vector3(0.26, 0.2, 0.26), 1.0)
				isl._box("lamp", lamp + inward * 0.05 - Vector3(0, 0.02, 0), Vector3(0.18, 0.12, 0.18), 0.0)
				stats["plant"] += 1
			2:
				var r := cell * 0.45
				isl._box("metal", at + Vector3(0, 0.6, 0), Vector3(cell, 1.2, cell), 1.0)
				Props.cyl(isl.blvd, "rp_fan", at + Vector3(0, 1.2, 0), r, 0.7, 12, 0, 2.0, 1.0)
				Props.cyl(isl.blvd, "metal", at + Vector3(0, 1.75, 0), r * 0.85, 0.05, 12, 0, 0.0, 1.0)
				stats["fans"] += 1
			3:
				Props.cyl(isl.blvd, "metal", at + Vector3(0, 0.0, 0), 0.3, 2.6, 8, 0, 0.0, 1.0)
				Props.cyl(isl.blvd, "rust", at + Vector3(0, 2.6, 0), 0.38, 0.25, 8, 0, 0.0, 1.0)
				stats["stacks"] += 1
