extends Node
## Garages (GAMEPLAY.md: "places you own to keep, repair and tune your vehicles"), first pass. Every home you can own
## has a parking place that belongs to it, found at run time beside its street door (homes.gd `_place_door`):
## - "bay": a roller-door garage in the same wall as the home's door. Driving up to it in any of your vehicles rolls the
##   shutter up; drive in and the vehicle (and you) are inside its garage, a room that stands with the others in a row at
##   INSIDE (out over open sea, inside the island's airspace; the same teleport trick as the homes' interiors). Tiers:
##   "lockup" (cheap homes: one bay, rust and a bulb), "garage" (mid: one bay, workbench), "level" (upper homes: a
##   private level, three marked bays, pillars). Drive back out through the shutter, or walk out of the side door.
## - "stall": an open-air place: the carport beside a Heights house, and the penthouse's landing pad (Harbour Tower).
## Park: leave a vehicle inside a garage you own and get out: it is kept there (`Game.garages`, saved; vehicle name ->
## garage id and pose in the garage's frame) and is put back there on every load. Unowned garages stay shut (a red lamp)
## and their shutter offers the home for sale. The squat has none. No random numbers from any shared RNG (the
## shutter textures paint from their own seeded RNG); the world's layout is untouched (only new meshes).
## Phone GARAGE: `where_label` (which garage or the street), `send_home` (a valet drone parks it in your garage).
## Workbench: repairs the hulls of aircraft kept here, for a fee. Test hooks: LOWLIGHT_GARAGE=<home id> (with
## LOWLIGHT_GARAGE_VIEW=out|open|in), LOWLIGHT_GARAGE_STATS=1, LOWLIGHT_GARAGE_TEST=park|check|old.

const Tex := preload("res://scripts/textures.gd")
const Doors := preload("res://scripts/doors.gd")
const Cut := preload("res://scripts/housing/garage_cut.gd")
const SHADER := preload("res://shaders/ps1.gdshader")

const INSIDE := Vector3(-700, 50, 1100)   # the first interior; the rest follow every ROW metres along x
const ROW := 30.0
const REPAIR := 4                         # cr per point of hull
const MAX_LENGTH := 6.6                   # longer vehicles (the bus) do not fit
const DEPTH := 2.6                        # the street portal: a lit recess this deep into the building, shutter at its mouth
const FRAME_D := 0.4                      # the steel frame round the mouth stands this far out (the ground floor's steps)
const SHUT_Z := -0.1                      # the shutter, just behind the wall face
const STREET_OUT := 3.8                   # `street_point`: this far out from the wall face
const BACK := 0.42                        # the portal's dark back block (hides piers, sills, steps and fascia behind it)
const CHEEK := 0.3                        # the portal's side walls
const TIER := {
	# [door width, door height, room width, room depth, room height, label, inner door width]
	"lockup": [3.0, 2.6, 5.8, 7.6, 3.0, "LOCK-UP", 3.0],
	"garage": [3.2, 2.7, 6.6, 8.6, 3.2, "GARAGE", 3.2],
	"level": [3.8, 2.9, 12.4, 10.0, 3.5, "PRIVATE LEVEL", 9.6],
}

var homes          # homes.gd, the parent
var w
var list: Array = []
var by_id := {}
var _last_vehicle = null
var _clock := 0.0
var _cool := 0.0
var _restored := {}
var _warned := {}
var _rng := RandomNumberGenerator.new()
var _tex := {}
var cut_stats: Array = []   # garage_cut.gd: meshes cut, collision boxes replaced, shapes left, ms
var last_hand := NAN
var _why_on := false
var _why_guess := Vector3.INF      # LOWLIGHT_GARAGE_WHY=<home id>: print every refused spot of that home's garage
var last_why := {}        # _wall_ok's refusals while finding one garage: line in _wall_ok -> count (the "no room" warning)      # tests: how far the vehicle's near end was from the wall when it was taken in


func setup(host) -> void:
	homes = host
	w = host.w
	_rng.seed = 7311
	_textures()
	var row := 0
	for id in homes.order:
		var home: Dictionary = homes.places[id]
		var tier := _tier(home["spec"])
		if tier == "":
			continue
		var g: Dictionary = {}
		last_why = {}
		_why_on = OS.get_environment("LOWLIGHT_GARAGE_WHY") == str(id)
		if _why_on:
			print("GARAGE WHY ", id, " door ", home.get("door_spot", {}))
		if tier == "carport":
			g = _find_carport(home)
		else:
			g = _find_bay(home, tier)
		if g.is_empty():
			push_warning("Garages: no room for the garage of %s (refusals by line of _wall_ok: %s)" % [id, str(last_why)])
			continue
		g["id"] = id
		g["name"] = str(home["spec"]["name"])
		g["tier"] = tier
		g["trim"] = home["spec"]["look"]["trim"]
		if g["kind"] == "bay":
			g["room"] = INSIDE + Vector3(ROW * float(row), 0, 0)
			row += 1
			_build_bay(g)
		else:
			_build_carport(g)
		_add(g)
	# The penthouse: a street-level garage in Harbour Tower's own walls (ground vehicles), and its landing pad (flyers).
	if w.island != null:
		var c: Vector3 = w.island._centre_of(w.island.HOME)
		for face in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]:
			var g: Dictionary = _find_bay({"door_spot": {"foot": Vector3(c.x, 0, c.z) + face * 8.0, "n": face}}, "garage")
			if g.is_empty():
				continue
			g["id"] = "penthouse_street"
			g["name"] = "Harbour Tower"
			g["tier"] = "garage"
			g["trim"] = w.NEON[2]
			g["room"] = INSIDE + Vector3(ROW * float(row), 0, 0)
			row += 1
			_build_bay(g)
			_add(g)
			break
		if not by_id.has("penthouse_street"):
			push_warning("Garages: no room for Harbour Tower's street garage")
	var pad :={"id": "penthouse", "name": "Harbour Tower penthouse", "tier": "pad", "kind": "stall",
		"centre": w.APT + Vector3(12.5, 0.0, 0.0), "yaw": 0.0, "half": Vector2(3.6, 4.6), "slots": [Vector3.ZERO]}
	_add(pad)
	_cut()
	_restore_all()
	_hooks()


## Opens every bay's recess in its building: the scenery meshes and the box collision there (garage_cut.gd).
func _cut() -> void:
	var recesses: Array = []
	var skip: Array = []
	for g: Dictionary in list:
		if g["kind"] != "bay":
			continue
		recesses.append({"o": g["foot"], "n": g["n"], "t": g["t"], "half": float(g["width"]) / 2.0, "y0": 0.015,
			"y1": float(g["high"]), "d0": -(DEPTH - BACK) + 0.01, "d1": FRAME_D + 0.05})
		skip.append(g["pivot"])
	var t0 := Time.get_ticks_usec()
	var meshes := Cut.meshes(w, recesses, skip)
	var solids: Array = Cut.solids(w.get_world_3d().direct_space_state, recesses)
	cut_stats = [meshes, solids[0], solids[1], (Time.get_ticks_usec() - t0) / 1000.0]


func _add(g: Dictionary) -> void:
	g["open"] = 0.0
	list.append(g)
	by_id[g["id"]] = g


## Which kind of parking a listing gets: none for the squat, a carport at the Heights, else a bay by price.
func _tier(spec: Dictionary) -> String:
	var id := str(spec["id"])
	if id == "squat":
		return ""
	if str(spec["door"].get("kind", "")) == "heights":
		return "carport"
	var price := int(spec["price"])
	if price >= 4000:
		return "level"
	if price >= 1000:
		return "garage"
	return "lockup"


func owned(g: Dictionary) -> bool:
	if str(g["id"]).begins_with("penthouse"):
		return Game.has_penthouse()
	return homes.owns(str(g["id"]))


# --- finding a wall -------------------------------------------------------------------------------

## A roller door in the wall of the home's own door, a few metres along it either way, or failing that in another
## ground-floor bay of the same block.
func _find_bay(home: Dictionary, tier: String) -> Dictionary:
	var spot: Dictionary = home.get("door_spot", {})
	if spot.is_empty():
		return {}
	var width: float = TIER[tier][0]
	var foot: Vector3 = spot["foot"]
	var n: Vector3 = spot["n"]
	var t := Vector3.UP.cross(n)
	for off in [4.2, -4.2, 5.2, -5.2, 6.4, -6.4, 7.6, -7.6, 9.0, -9.0, 10.5, -10.5, 12.0, -12.0, 14.0, -14.0]:
		var g := _wall_ok(foot + t * float(off), n, width, tier)
		if not g.is_empty():
			return g
	var cell: Vector2i = w.cell_at(foot + n * 1.5)
	var cells: Array = [cell]
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		cells.append(cell + d)
	for c: Vector2i in cells:
		var recs: Array = homes._bays_in(c).duplicate()
		recs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ma: Vector3 = a["o"] + a["t"] * ((float(a["b0"]) + float(a["b1"])) / 2.0)
			var mb: Vector3 = b["o"] + b["t"] * ((float(b["b0"]) + float(b["b1"])) / 2.0)
			var da := ma.distance_squared_to(foot)
			var db := mb.distance_squared_to(foot)
			if da != db:
				return da < db
			return ma.x < mb.x if ma.x != mb.x else ma.z < mb.z)
		for rec: Dictionary in recs:
			if homes._used_bays.has(rec):
				continue
			var mid: Vector3 = rec["o"] + rec["t"] * ((float(rec["b0"]) + float(rec["b1"])) / 2.0)
			var g := _wall_ok(Vector3(mid.x, foot.y, mid.z), rec["n"], width, tier)
			if not g.is_empty():
				return g
	return {}


## A wall at `guess` facing `n` that takes a roller door `width` wide: solid, flat and tall across it, nothing hung in
## front of it, level ground in front, room to drive up (no posts, nothing solid), clear of doors and other garages.
func _no(at: int) -> Dictionary:
	last_why[at] = last_why.get(at, 0) + 1
	if _why_guess != Vector3.INF:
		print("GARAGE WHY ", _why_guess.snappedf(0.1), " refused at line ", at)
	return {}


func _wall_ok(guess: Vector3, n: Vector3, width: float, tier: String) -> Dictionary:
	if _why_on:
		_why_guess = guess
	n = Vector3(n.x, 0, n.z).normalized()
	var t := Vector3.UP.cross(n)
	var high: float = TIER[tier][1]
	var face := NAN
	for h in [0.4, 1.4, 2.4, high + 0.5]:
		for s in [-width / 2.0 - 0.3, -width / 4.0, 0.0, width / 4.0, width / 2.0 + 0.3]:
			var from: Vector3 = guess + n * 0.9 + t * float(s) + Vector3(0, h, 0)
			var hit: Dictionary = homes._ray(from, from - n * 1.8)
			if hit.is_empty() or hit.normal.dot(n) < 0.98:
				return _no(10)
			var d: float = (hit.position - guess).dot(n)
			if is_nan(face):
				face = d
			elif absf(d - face) > 0.08:
				return _no(15)
	var foot: Vector3 = guess + n * face
	# Level ground in front, out to where a car turns in.
	var ground := NAN
	for d in [0.8, 2.5, 4.5]:
		var p: Vector3 = foot + n * float(d)
		var down: Dictionary = homes._ray(p + Vector3(0, 1.5, 0), p + Vector3(0, -2.5, 0))
		if down.is_empty() or down.normal.y < 0.85:
			return _no(23)
		if is_nan(ground):
			ground = down.position.y
		elif absf(down.position.y - ground) > 0.35:
			return _no(27)
	if absf(ground - foot.y) > 0.4:
		return _no(29)
	foot.y = ground
	# Nothing hung over the portal (signs, awnings) and nothing in the way of it or of a car driving up.
	var half_out := width / 2.0 + CHEEK
	for d in [0.45, 1.4, DEPTH + 0.1]:
		for h in [high + 0.3, high + 0.6]:
			var over: Vector3 = foot + n * float(d) + Vector3(0, h, 0)
			if not homes._ray(over - t * (half_out + 0.1), over + t * (half_out + 0.1)).is_empty():
				return _no(37)
	for s in [-half_out, -width / 2.0 + 0.2, 0.0, width / 2.0 - 0.2, half_out]:
		for h in [0.5, 1.4, 2.3]:
			var from: Vector3 = foot + n * 0.3 + t * float(s) + Vector3(0, h, 0)
			if not homes._ray(from, from + n * 6.0).is_empty():
				return _no(42)
	if _gf_clash(foot, n, t, half_out, high):
		return _no(44)
	if w.roads != null and w.roads.blocks_street(foot + n * DEPTH):
		return _no(46)
	for post: Vector3 in homes._lamp_posts():
		if absf(post.y - foot.y) > 3.0:
			continue
		var rel := Vector3(post.x - foot.x, 0, post.z - foot.z)
		if rel.dot(n) > -0.3 and rel.dot(n) < 6.0 and absf(rel.dot(t)) < width / 2.0 + 0.6:
			return _no(52)
	if w.roads != null and w.roads.blocks_street(foot + n * 2.0):
		return _no(54)
	var here := Vector2(foot.x, foot.z)
	for q in [w.street_door_pos, w.terminal_pos, w.stall_pos, w.lobby_pos]:
		if here.distance_to(Vector2(q.x, q.z)) < 4.5:
			return _no(58)
	for q: Vector2 in homes._taken:
		if here.distance_to(q) < width / 2.0 + 1.4:
			return _no(61)
	for g: Dictionary in list:
		if g["kind"] == "bay" and here.distance_to(Vector2(g["foot"].x, g["foot"].z)) < width + 1.5:
			return _no(64)
	# The recess goes DEPTH into the building: the building must be solid all through it (and round its side walls).
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	for d in [-0.4, -DEPTH / 2.0, -DEPTH - 0.2]:
		for s in [-half_out, 0.0, half_out]:
			for h in [0.6, high - 0.2]:
				var q := PhysicsPointQueryParameters3D.new()
				q.position = foot + n * float(d) + t * float(s) + Vector3(0, h, 0)
				q.collide_with_areas = false
				if space.intersect_point(q, 1).is_empty():
					return _no(74)
	return {"kind": "bay", "foot": foot, "n": n, "t": t, "yaw": atan2(n.x, n.z), "width": width, "high": high}


## True if the portal (half_out either side of the door's middle, DEPTH out, up to the header) would meet a sign or
## fixture groundfloor.gd was told to keep clear of, or an awning, canopy or pictogram box over a bay of this face.
## Piers, sills, steps and the fascia behind it are covered by the portal's back block and cheeks.
func _gf_clash(foot: Vector3, n: Vector3, t: Vector3, half_out: float, high: float) -> bool:
	var a: Vector3 = foot - t * half_out
	var b: Vector3 = foot + t * half_out + n * (DEPTH + 0.2) + Vector3(0, high + 0.6, 0)
	var box := AABB(Vector3(minf(a.x, b.x), foot.y + 0.2, minf(a.z, b.z)), Vector3(absf(b.x - a.x), high + 0.4, absf(b.z - a.z)))
	var gf = w.island.get("gf") if w.island != null else null
	if gf != null:
		for av: AABB in gf.avoids:
			if av.intersects(box):
				return true
	var recs: Array = []
	if gf != null:
		recs.append_array(gf.bays)
	if w.has_meta("gf_ward_bays"):
		recs.append_array(w.get_meta("gf_ward_bays"))
	for rec: Dictionary in recs:
		if str(rec.get("over", "")) == "":
			continue
		var rn: Vector3 = rec["n"]
		if rn.dot(n) < 0.98 or absf((rec["o"] - foot).dot(n)) > 0.6:
			continue
		var rt: Vector3 = rec["t"]
		var s0: float = (rec["o"] + rt * float(rec["b0"]) - foot).dot(t)
		var s1: float = (rec["o"] + rt * float(rec["b1"]) - foot).dot(t)
		if maxf(s0, s1) > -half_out - 0.3 and minf(s0, s1) < half_out + 0.3:
			return true
	return false


## The Heights: a carport on level open ground near the house, its long side pointing out from the door.
func _find_carport(home: Dictionary) -> Dictionary:
	var spot: Dictionary = home.get("door_spot", {})
	if spot.is_empty():
		return {}
	var stand: Vector3 = spot["stand"]
	for r in [7.0, 9.0, 11.0, 13.0, 16.0, 19.0, 23.0, 28.0]:
		for k in 24:
			var a := TAU * float(k) / 24.0
			var dir := Vector3(sin(a), 0, cos(a))
			var p: Vector3 = stand + dir * float(r)
			var down: Dictionary = homes._ray(p + Vector3(0, 8, 0), p + Vector3(0, -8, 0))
			if down.is_empty() or down.normal.y < 0.9:
				continue
			var c: Vector3 = down.position
			if not w.safe_ground(c):
				continue
			var basis := Basis(Vector3.UP, a)
			var flat := true
			for corner in [Vector3(-1.8, 0, -3.2), Vector3(1.8, 0, -3.2), Vector3(-1.8, 0, 3.2), Vector3(1.8, 0, 3.2)]:
				var q: Vector3 = c + basis * corner
				var hit: Dictionary = homes._ray(q + Vector3(0, 3, 0), q + Vector3(0, -3, 0))
				if hit.is_empty() or absf(hit.position.y - c.y) > 0.6:
					flat = false
					break
			if not flat or _box_hits(c + Vector3(0, 1.5, 0), basis, Vector3(4.2, 2.6, 7.0)):
				continue
			if w.roads != null and (w.roads.blocks_street(c) or w.roads.on_deck(c + Vector3(0, 0.5, 0), 1.0)):
				continue
			return {"kind": "stall", "centre": c, "yaw": a, "half": Vector2(1.9, 3.3), "slots": [Vector3.ZERO]}
	return {}


func _box_hits(at: Vector3, basis: Basis, size: Vector3) -> bool:
	var shape := BoxShape3D.new()
	shape.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(basis, at)
	return not w.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# --- building ---------------------------------------------------------------------------------------

func _textures() -> void:
	_tex["shutter"] = Tex.shutter(_rng, Color(0.42, 0.44, 0.47), false)
	_tex["shutter_rust"] = Tex.shutter(_rng, Color(0.46, 0.34, 0.26), true)
	_tex["steel"] = Doors.steel()
	_tex["concrete"] = Tex.noise(_rng, Color(0.46, 0.46, 0.47), 0.05)
	_tex["floor"] = Tex.noise(_rng, Color(0.34, 0.35, 0.37), 0.06)
	_tex["epoxy"] = Tex.noise(_rng, Color(0.3, 0.34, 0.4), 0.02)
	_tex["rust"] = Tex.noise(_rng, Color(0.46, 0.3, 0.2), 0.08)
	_tex["block"] = Tex.plaster(_rng, Color(0.5, 0.5, 0.5))
	_tex["panel"] = Tex.panel(_rng, Color(0.24, 0.26, 0.3), Color(0.42, 0.46, 0.52))
	_tex["hazard"] = Tex.hazard(_rng)
	_tex["glow"] = Tex.noise(_rng, Color(1, 1, 1), 0.0)
	_tex["dark"] = Tex.noise(_rng, Color(0.05, 0.05, 0.06), 0.02)
	_tex["wood"] = Tex.planks(_rng, Color(0.42, 0.3, 0.2))
	_tex["door"] = Doors.leaf("flat", Color(0.9, 0.6, 0.2))


## A material lit by the world's lights (the street side).
func _street_mat(key: String, tint := Color.WHITE, emission := 0.0, uv := Vector2(3, 2)) -> ShaderMaterial:
	var m: ShaderMaterial = w.mat(_tex[key], uv, tint, emission)
	m.set_shader_parameter("ambient", Vector3(0.5, 0.46, 0.55))
	return m


## A material lit by an interior's own lamps (a room far from the city's lights), like housing/build.gd's.
func _room_mat(g: Dictionary, key: String, tint := Color.WHITE, emission := 0.0, uv := Vector2(3, 2)) -> ShaderMaterial:
	var cache: Dictionary = g["mats"]
	var k := "%s|%s|%s" % [key, tint.to_html(), str(emission)]
	if cache.has(k) and uv == Vector2(3, 2):
		return cache[k]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", _tex[key])
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("fog_color", w.FOG)
	m.set_shader_parameter("fog_start", 28.0)
	m.set_shader_parameter("fog_length", 90.0)
	m.set_shader_parameter("ambient", g["ambient"])
	_bind(g, m)
	if uv == Vector2(3, 2):
		cache[k] = m
	return m


func _bind(g: Dictionary, m: ShaderMaterial) -> void:
	m.set_shader_parameter("light_pos", g["light_pos"])
	m.set_shader_parameter("light_col", g["light_col"])
	m.set_shader_parameter("light_count", g["light_n"])
	m.set_shader_parameter("light_radius", 14.0)


func _box(parent: Node3D, at: Vector3, size: Vector3, m: ShaderMaterial, solid := false) -> Node3D:
	return w.box(at, size, m, solid, parent)


## The street side (detail round 3, 1 Dec 2026: it was a box 2.6 m out over the pavement): a recess DEPTH into the
## building behind the wall face (garage_cut.gd opens the wall, the ground floor's dressing and the building's
## collision there): side walls, a roof, a lit floor, a dark back block where the drive goes on into the building, a
## steel frame round the mouth (as deep as the ground floor's piers and steps), the shutter just behind the wall face
## (rolls up; solid while shut), a lamp on the frame (green yours, red not), the home's colour bar and the use plate.
## A car is taken inside once its near end is deep in the recess.
func _build_bay(g: Dictionary) -> void:
	var pivot := Node3D.new()
	pivot.name = "Garage_%s" % str(g["id"])
	w.add_child(pivot)
	pivot.global_transform = Transform3D(Basis(Vector3.UP, g["yaw"]), g["foot"])
	g["pivot"] = pivot
	var width: float = g["width"]
	var high: float = g["high"]
	var steel := _street_mat("steel", Color(0.7, 0.72, 0.76), 0.0, w.face_uv(1, 2))
	var wall := _street_mat("concrete", Color(0.44, 0.44, 0.46), 0.0, Vector2(2, 2))
	var floor_m := _street_mat("floor", Color(0.6, 0.6, 0.62), 0.0, Vector2(2, 2))
	var dark := _street_mat("dark", Color(0.4, 0.4, 0.42))
	var hazard := _street_mat("hazard", Color.WHITE, 0.0, Vector2(3, 2))
	var rusty: bool = g["tier"] == "lockup"
	var half := width / 2.0
	var mid := -(DEPTH + BACK) / 2.0          # the middle of the open part of the recess
	var open := DEPTH - BACK
	# Side walls, roof, floor (drawn a touch over the cut pavement in front), the solid floor under it, back block.
	for side in [-1.0, 1.0]:
		_box(pivot, Vector3(side * (half + CHEEK / 2.0), (high + 0.3) / 2.0, -DEPTH / 2.0), Vector3(CHEEK, high + 0.3, DEPTH), wall, true)
		_box(pivot, Vector3(side * (half - 0.08), 0.045, mid), Vector3(0.12, 0.02, open - 0.2), hazard)
	_box(pivot, Vector3(0, high + 0.15, -DEPTH / 2.0), Vector3(width + 0.02, 0.3, DEPTH), wall)
	_box(pivot, Vector3(0, -0.02, -DEPTH / 2.0 + FRAME_D / 2.0 + 0.03), Vector3(width + 0.3, 0.1, DEPTH + FRAME_D + 0.06), floor_m)
	_box(pivot, Vector3(0, -0.25, -DEPTH / 2.0), Vector3(width, 0.5, DEPTH), dark, true).visible = false
	_box(pivot, Vector3(0, (high + 0.06) / 2.0, -DEPTH + BACK / 2.0), Vector3(width + 0.02, high + 0.06, BACK), dark, true)
	# The frame round the mouth: jambs and a header, hazard plates on the jambs' faces.
	for side in [-1.0, 1.0]:
		_box(pivot, Vector3(side * (half + 0.13), (high + 0.32) / 2.0, FRAME_D / 2.0 - 0.03), Vector3(0.26, high + 0.32, FRAME_D + 0.06), steel, true)
		_box(pivot, Vector3(side * (half + 0.13), 0.5, FRAME_D + 0.005), Vector3(0.2, 1.0, 0.02), hazard)
	_box(pivot, Vector3(0, high + 0.16, FRAME_D / 2.0 - 0.03), Vector3(width + 0.52, 0.32, FRAME_D + 0.06), steel)
	# The lit ceiling and the strip lamps down each wall.
	var warm := _street_mat("glow", Color(1.0, 0.86, 0.6), 1.0)
	_box(pivot, Vector3(0, high - 0.02, mid), Vector3(width * 0.5, 0.04, 0.16), warm)
	for side in [-1.0, 1.0]:
		_box(pivot, Vector3(side * (half - 0.02), high - 0.25, mid), Vector3(0.03, 0.05, open - 0.4), warm)
	var glow := _street_mat("glow", (g["trim"] as Color).lightened(0.1), 1.0)
	_box(pivot, Vector3(0, high + 0.16, FRAME_D + 0.01), Vector3(width * 0.7, 0.07, 0.03), glow)
	# The shutter just behind the wall face.
	var shutter := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, high, 0.06)
	shutter.mesh = mesh
	shutter.material_override = _street_mat("shutter_rust" if rusty else "shutter")
	shutter.position = Vector3(0, high / 2.0, SHUT_Z)
	pivot.add_child(shutter)
	g["shutter"] = shutter
	var gate := StaticBody3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(width, high, 0.12)
	var gcs := CollisionShape3D.new()
	gcs.shape = gshape
	gate.add_child(gcs)
	gate.position = Vector3(0, high / 2.0, SHUT_Z)
	pivot.add_child(gate)
	g["gate"] = gcs
	var red := _street_mat("glow", Color(1.0, 0.18, 0.12), 1.0)
	var green := _street_mat("glow", Color(0.3, 1.0, 0.45), 1.0)
	var lamp := _box(pivot, Vector3(half + 0.13, high - 0.3, FRAME_D + 0.02), Vector3(0.14, 0.14, 0.04), red)
	g["lamp"] = lamp
	g["lamp_mats"] = [red, green]
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 2.2, 0.3)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.position = Vector3(0, 1.1, 0.2)
	pivot.add_child(body)
	body.set_meta("tip", "garage")
	body.set_meta("prompt", func() -> String: return _door_prompt(g))
	body.set_meta("action", func() -> void: _door_use(g))
	var mats: Array = [steel, wall, floor_m, dark, hazard, warm, glow, shutter.material_override, red, green]
	g["street_mats"] = mats
	if w.island != null:
		w.island._light_materials(mats, g["foot"], 26.0, 48)
	# The bay's own lamp under its roof, first in its materials' lists.
	var lamp_at: Vector3 = (g["foot"] as Vector3) + (g["n"] as Vector3) * (-(DEPTH + BACK) / 2.0) + Vector3(0, high - 0.2, 0)
	for m: ShaderMaterial in mats:
		var lp: PackedVector3Array = m.get_shader_parameter("light_pos")
		var lc: PackedVector3Array = m.get_shader_parameter("light_col")
		if lp == null or lp.is_empty():
			continue
		lp.insert(0, lamp_at)
		lc.insert(0, Vector3(1.0, 0.82, 0.55) * 0.45)   # detail round 3: was 0.9; inside the recess it lit the walls white
		lp.resize(w.MAX_LIGHTS)
		lc.resize(w.MAX_LIGHTS)
		m.set_shader_parameter("light_pos", lp)
		m.set_shader_parameter("light_col", lc)
		m.set_shader_parameter("light_count", mini(int(m.get_shader_parameter("light_count")) + 1, w.MAX_LIGHTS))
	_build_room(g)


## The garage itself, out at INSIDE: the shutter at local z = 0 (the room runs to -depth), x across it.
func _build_room(g: Dictionary) -> void:
	var tier: String = g["tier"]
	var spec: Array = TIER[tier]
	var dw: float = spec[6]
	var dh: float = spec[1]
	var rw: float = spec[2]
	var rd: float = spec[3]
	var rh: float = spec[4]
	g["size"] = Vector3(rw, rh, rd)
	var root := Node3D.new()
	root.name = "garage_room_%s" % str(g["id"])
	w.add_child(root)
	root.global_position = g["room"]
	g["root"] = root
	g["mats"] = {}
	# Lamps of its own, as a home's.
	var lp := PackedVector3Array()
	var lc := PackedVector3Array()
	lp.resize(w.MAX_LIGHTS)
	lc.resize(w.MAX_LIGHTS)
	var lights: Array = []
	match tier:
		"lockup":
			lights = [[Vector3(0, rh - 0.4, -rd * 0.45), Color(1.0, 0.78, 0.5), 1.1], [Vector3(0, 2.2, -0.8), Color(1.0, 0.6, 0.3), 0.4]]
		"garage":
			lights = [[Vector3(0, rh - 0.3, -rd * 0.3), Color(0.9, 0.95, 1.0), 1.0], [Vector3(0, rh - 0.3, -rd * 0.75), Color(0.9, 0.95, 1.0), 1.0],
				[Vector3(-rw / 2.0 + 0.6, 1.6, -rd + 0.8), g["trim"], 0.5]]
		_:
			for x in [-3.8, 0.0, 3.8]:
				lights.append([Vector3(x, rh - 0.3, -rd * 0.5), Color(0.92, 0.96, 1.0), 1.0])
			lights.append([Vector3(0, rh - 0.4, -1.2), g["trim"], 0.6])
			lights.append([Vector3(-rw / 2.0 + 0.6, 1.4, -rd + 0.8), g["trim"], 0.5])
	for i in lights.size():
		lp[i] = g["room"] + (lights[i][0] as Vector3)
		var col: Color = lights[i][1]
		lc[i] = Vector3(col.r, col.g, col.b) * float(lights[i][2])
	g["light_pos"] = lp
	g["light_col"] = lc
	g["light_n"] = lights.size()
	var amb := Color(0.3, 0.28, 0.3) if tier == "lockup" else Color(0.36, 0.37, 0.42)
	g["ambient"] = Vector3(amb.r, amb.g, amb.b)
	# Shell.
	var wall_key := "rust" if tier == "lockup" else "block"
	var wall := _room_mat(g, wall_key, Color(0.85, 0.85, 0.88))
	var floor_m := _room_mat(g, "epoxy" if tier == "level" else "floor", Color(1, 1, 1))
	var ceil_m := _room_mat(g, "concrete", Color(0.7, 0.7, 0.72))
	_box(root, Vector3(0, -0.15, -rd / 2.0), Vector3(rw + 0.6, 0.3, rd + 0.6), floor_m, true)
	_box(root, Vector3(0, rh + 0.15, -rd / 2.0), Vector3(rw + 0.6, 0.3, rd + 0.6), ceil_m, true)
	_box(root, Vector3(0, rh / 2.0, -rd - 0.15), Vector3(rw + 0.6, rh, 0.3), wall, true)
	_box(root, Vector3(0, rh / 2.0, 0.15), Vector3(rw + 0.6, rh, 0.3), wall, true)
	for side in [-1.0, 1.0]:
		_box(root, Vector3(side * (rw / 2.0 + 0.15), rh / 2.0, -rd / 2.0), Vector3(0.3, rh, rd), wall, true)
	# The inside of the shutter, the walk-out door beside it.
	var steel := _room_mat(g, "steel", Color(0.75, 0.77, 0.8))
	var inner := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(dw, dh, 0.06)
	inner.mesh = mesh
	inner.material_override = _room_mat(g, "shutter_rust" if tier == "lockup" else "shutter")
	inner.position = Vector3(0, dh / 2.0, -0.04)
	root.add_child(inner)
	g["inner"] = inner
	for side in [-1.0, 1.0]:
		_box(root, Vector3(side * (dw / 2.0 + 0.12), (dh + 0.3) / 2.0, -0.12), Vector3(0.24, dh + 0.3, 0.2), steel)
	_box(root, Vector3(0, dh + 0.2, -0.16), Vector3(dw + 0.48, 0.4, 0.3), steel)
	var walk_x: float = minf(dw / 2.0 + 0.8, rw / 2.0 - 0.55)
	var leaf := _room_mat(g, "door", Color.WHITE, 0.0, Vector2(3, 2))
	_box(root, Vector3(walk_x, 1.05, -0.03), Vector3(0.95, 2.1, 0.06), leaf)
	_box(root, Vector3(walk_x, 2.2, -0.05), Vector3(0.6, 0.06, 0.04), _room_mat(g, "glow", Color(0.3, 1.0, 0.45), 1.0))
	var out := StaticBody3D.new()
	out.collision_layer = 2
	out.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 2.1, 0.3)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	out.add_child(cs)
	out.position = Vector3(walk_x, 1.05, -0.2)
	root.add_child(out)
	out.set_meta("tip", "garage")
	out.set_meta("prompt", func() -> String: return "%s: Out to the street" % Game.prompt_key("interact"))
	out.set_meta("action", func() -> void: _walk_out(g))
	g["walk_in"] = Vector3(walk_x, 0.1, -1.3)
	# Lamps you can see.
	var lit := _room_mat(g, "glow", Color(1.0, 0.95, 0.85), 1.0)
	for L in lights:
		var at: Vector3 = L[0]
		if at.y > rh - 0.6:
			if tier == "lockup":
				_box(root, at + Vector3(0, 0.1, 0), Vector3(0.18, 0.22, 0.18), lit)
				_box(root, at + Vector3(0, 0.3 + (rh - at.y - 0.3) / 2.0 - 0.1, 0), Vector3(0.02, rh - at.y - 0.3, 0.02), steel)
			else:
				_box(root, Vector3(at.x, rh - 0.04, at.z), Vector3(0.24, 0.06, 2.4), lit)
	# Floor paint and the bays.
	var paint := _room_mat(g, "glow", Color(0.85, 0.78, 0.35), 0.25)
	var slots: Array = []
	if tier == "level":
		for x in [-3.8, 0.0, 3.8]:
			slots.append(Vector3(x, 0.0, -rd * 0.52))
		for x in [-5.7, -1.9, 1.9, 5.7]:
			_box(root, Vector3(x, 0.01, -rd * 0.56), Vector3(0.1, 0.02, 5.6), paint)
		for x in [-1.9, 1.9]:
			_box(root, Vector3(x, rh / 2.0, -rd + 0.5), Vector3(0.5, rh, 0.5), _room_mat(g, "concrete", Color(0.8, 0.8, 0.82)), true)
			_box(root, Vector3(x, 0.55, -rd + 0.5), Vector3(0.54, 1.1, 0.54), _room_mat(g, "hazard"))
		var trim_m := _room_mat(g, "glow", g["trim"], 1.0)
		_box(root, Vector3(0, rh - 0.5, -rd + 0.02), Vector3(rw - 1.0, 0.06, 0.03), trim_m)
		_box(root, Vector3(-rw / 2.0 + 0.02, rh - 0.5, -rd / 2.0), Vector3(0.03, 0.06, rd - 1.0), trim_m)
		_box(root, Vector3(rw / 2.0 - 0.02, rh - 0.5, -rd / 2.0), Vector3(0.03, 0.06, rd - 1.0), trim_m)
	else:
		slots.append(Vector3(0, 0.0, -rd * 0.5))
		for x in [-1.5, 1.5]:
			_box(root, Vector3(x, 0.01, -rd * 0.5), Vector3(0.08, 0.02, 5.0), paint)
		var oil := _room_mat(g, "dark", Color(1, 1, 1))
		_box(root, Vector3(0.3, 0.012, -rd * 0.55), Vector3(1.1, 0.02, 0.8), oil)
	g["slots"] = slots
	# The workbench and the tool wall at the back, left: repairs.
	var bx := -rw / 2.0 + 1.3
	var bench_m := _room_mat(g, "wood" if tier == "lockup" else "panel", Color(0.9, 0.9, 0.92))
	_box(root, Vector3(bx, 0.45, -rd + 0.4), Vector3(2.0, 0.9, 0.6), bench_m, true)
	_box(root, Vector3(bx, 1.7, -rd + 0.04), Vector3(2.0, 1.1, 0.04), _room_mat(g, "panel", Color(0.6, 0.62, 0.66)))
	for k in 5:
		_box(root, Vector3(bx - 0.8 + 0.4 * float(k), 1.55 + 0.15 * float(k % 2), -rd + 0.1), Vector3(0.05, 0.36, 0.05), steel)
	_box(root, Vector3(bx + 0.5, 1.0, -rd + 0.45), Vector3(0.5, 0.2, 0.3), _room_mat(g, "glow", Color(1.0, 0.2, 0.15), 0.4))
	var bench := StaticBody3D.new()
	bench.collision_layer = 2
	bench.collision_mask = 0
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(2.0, 1.0, 0.8)
	var bcs := CollisionShape3D.new()
	bcs.shape = bshape
	bench.add_child(bcs)
	bench.position = Vector3(bx, 0.9, -rd + 0.55)
	root.add_child(bench)
	bench.set_meta("tip", "garage")
	bench.set_meta("prompt", func() -> String: return _bench_prompt(g))
	bench.set_meta("action", func() -> void: _bench_use(g))
	# A plate with the place's name: a lit bar in the home's colour over the shutter.
	_box(root, Vector3(0, dh + 0.55, -0.04), Vector3(dw * 0.8, 0.12, 0.03), _room_mat(g, "glow", g["trim"], 1.0))


## The carport: four posts, a roof, a slab, a lamp. Built in its own frame on the ground.
func _build_carport(g: Dictionary) -> void:
	var pivot := Node3D.new()
	pivot.name = "Garage_%s" % str(g["id"])
	w.add_child(pivot)
	pivot.global_transform = Transform3D(Basis(Vector3.UP, g["yaw"]), g["centre"])
	g["pivot"] = pivot
	var steel := _street_mat("steel", Color(0.6, 0.62, 0.66), 0.0, w.face_uv(1, 2))
	var roof := _street_mat("rust", Color(0.8, 0.8, 0.82))
	var slab := _street_mat("concrete", Color(0.8, 0.8, 0.8))
	var glow := _street_mat("glow", g["trim"], 1.0)
	_box(pivot, Vector3(0, 0.04, 0), Vector3(3.8, 0.1, 6.6), slab)
	for x in [-1.85, 1.85]:
		for z in [-3.1, 3.1]:
			_box(pivot, Vector3(x, 1.35, z), Vector3(0.14, 2.7, 0.14), steel, true)
	_box(pivot, Vector3(0, 2.78, 0), Vector3(4.2, 0.12, 7.0), roof)
	_box(pivot, Vector3(0, 2.68, 0), Vector3(0.1, 0.06, 5.6), glow)
	var red := _street_mat("glow", Color(1.0, 0.18, 0.12), 1.0)
	var green := _street_mat("glow", Color(0.3, 1.0, 0.45), 1.0)
	g["lamp"] = _box(pivot, Vector3(1.85, 2.2, 3.18), Vector3(0.16, 0.16, 0.04), red)
	g["lamp_mats"] = [red, green]
	if w.island != null:
		w.island._light_materials([steel, roof, slab, glow, red, green], g["centre"], 26.0, 48)


# --- use -----------------------------------------------------------------------------------------------

func _door_prompt(g: Dictionary) -> String:
	var key := Game.prompt_key("interact")
	if owned(g):
		return "%s: Walk into the garage (%s)" % [key, str(g["name"])]
	if not homes.places.has(g["id"]):
		return "Garage locked: it comes with the Harbour Tower lease (%d cr deposit at the tower door)" % Game.LEASE_DEPOSIT
	return "Garage locked: %s is for sale (%d cr). %s: Listing" % [str(g["name"]), int(homes.places[g["id"]]["spec"]["price"]), key]


func _door_use(g: Dictionary) -> void:
	if not owned(g):
		if homes.places.has(g["id"]):
			homes.open_board(str(g["id"]))
		else:
			Game.message.emit("Lease the Harbour Tower penthouse at the tower's door and this garage is yours.")
		return
	walk_in(g)


func walk_in(g: Dictionary) -> void:
	var p = homes.player
	p.global_position = (g["room"] as Vector3) + (g["walk_in"] as Vector3)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.pitch = 0.0
	p.cam.rotation.x = 0.0
	_cool = 0.5


func _walk_out(g: Dictionary) -> void:
	var p = homes.player
	var n: Vector3 = g["n"]
	var t: Vector3 = g["t"]
	p.global_position = (g["foot"] as Vector3) + n * 1.4 - t * (float(g["width"]) / 2.0 + CHEEK + 0.75) + Vector3(0, 0.12, 0)
	p.velocity = Vector3.ZERO
	p.rotation.y = g["yaw"]
	p.pitch = 0.0
	p.cam.rotation.x = 0.0
	_cool = 0.5


func _damaged_here(g: Dictionary) -> Array:
	var out: Array = []
	for car in w.cars:
		if not car.flyer or not _inside(g, car.global_position):
			continue
		var name := str(car.spec["name"])
		var most := float(car.spec.get("armour", {"hull": 100.0})["hull"])
		var hull := float(Game.hulls.get(name, most))
		if hull < most - 0.5:
			out.append([car, most - hull])
	return out


func _bench_prompt(g: Dictionary) -> String:
	var hurt := _damaged_here(g)
	if hurt.is_empty():
		return "Workbench: nothing here needs repairs"
	var cost := 0
	for h in hurt:
		cost += int(ceil(float(h[1]))) * REPAIR
	return "%s: Repair hulls here (%d cr)" % [Game.prompt_key("interact"), cost]


func _bench_use(g: Dictionary) -> void:
	var hurt := _damaged_here(g)
	if hurt.is_empty():
		Game.message.emit("Nothing parked here needs repairs.")
		return
	var cost := 0
	for h in hurt:
		cost += int(ceil(float(h[1]))) * REPAIR
	if Game.credits + Game.bank < cost:
		Game.message.emit("Repairs cost %d cr. You have %d." % [cost, Game.credits + Game.bank])
		return
	Game.pay_bill(cost)
	for h in hurt:
		var car = h[0]
		Game.hulls.erase(str(car.spec["name"]))
		var combat = w.get("combat")
		if combat != null and combat.get("_frames") != null and combat._frames.has(car):
			combat._frames[car].hull = combat._frames[car].hull_max
	Game.message.emit("Hulls patched. -%d cr" % cost)
	Game.save_game()


# --- where things are ----------------------------------------------------------------------------------

## True inside one of the garage rooms (no rain; homes.gd `covers` asks).
func covers(p: Vector3) -> bool:
	for g: Dictionary in list:
		if g["kind"] == "bay" and _inside(g, p):
			return true
	return false


## Only the garage room he is in is drawn, with the vehicles kept in it (5 Dec 2026, perf). The rooms stand in a row
## at INSIDE, inside the 7000 m far plane: all of them, and every car parked in them, were drawn from the city (about
## 600 draw calls from the ward). Hidden rooms keep their collision.
var _room_in := "?"
var _hidden_cars := {}
var _car_tick := 0


func _show_rooms(p, car) -> void:
	var here: Vector3 = car.global_position if car != null else p.global_position
	var now := ""
	for g: Dictionary in list:
		if g["kind"] == "bay" and _inside(g, here):
			now = str(g["id"])
			break
	_car_tick -= 1
	if now == _room_in and _car_tick > 0:
		return
	_car_tick = 15
	if now != _room_in:
		_room_in = now
		for g: Dictionary in list:
			if g.has("root") and g["root"] is Node3D:
				(g["root"] as Node3D).visible = str(g["id"]) == now
	for c in w.cars:
		if not is_instance_valid(c) or c == car:
			continue
		var g := garage_at(c.global_position)
		var hide: bool = not g.is_empty() and g["kind"] == "bay" and str(g["id"]) != now
		if hide and not _hidden_cars.has(c):
			_hidden_cars[c] = true
			c.visible = false
		elif not hide and _hidden_cars.has(c):
			_hidden_cars.erase(c)
			c.visible = true


func _inside(g: Dictionary, p: Vector3) -> bool:
	if g["kind"] == "bay":
		var l: Vector3 = p - (g["room"] as Vector3)
		var s: Vector3 = g["size"]
		return absf(l.x) < s.x / 2.0 + 0.3 and l.z < 0.6 and l.z > -s.z - 0.3 and l.y > -1.0 and l.y < s.y + 1.0
	var l: Vector3 = Basis(Vector3.UP, g["yaw"]).inverse() * (p - (g["centre"] as Vector3))
	var half: Vector2 = g["half"]
	return absf(l.x) < half.x and absf(l.z) < half.y and l.y > -1.0 and l.y < 3.0


## Where a point inside a garage room is on the street: the middle of the pavement before its portal (the phone's
## SUMMON and MAP use this, not the far-off room). Points elsewhere come back as they are.
func street_point(p: Vector3) -> Vector3:
	for g: Dictionary in list:
		if g["kind"] == "bay" and _inside(g, p):
			return (g["foot"] as Vector3) + (g["n"] as Vector3) * STREET_OUT + Vector3(0, 0.1, 0)
	return p


func garage_at(p: Vector3) -> Dictionary:
	for g: Dictionary in list:
		if _inside(g, p):
			return g
	return {}


## The frame a parked vehicle's pose is kept in.
func _frame(g: Dictionary) -> Transform3D:
	if g["kind"] == "bay":
		return Transform3D(Basis(), g["room"])
	return Transform3D(Basis(Vector3.UP, g["yaw"]), g["centre"])


func _car(name: String):
	for car in w.cars:
		if str(car.spec["name"]) == name:
			return car
	return null


## For the phone's GARAGE list: where a vehicle is kept.
func where_label(car) -> String:
	var rec = Game.garages.get(str(car.spec["name"]))
	if rec is Dictionary and by_id.has(str(rec.get("at", ""))):
		var g: Dictionary = by_id[str(rec["at"])]
		return "PAD" if g["tier"] == "pad" else str(g["name"]).to_upper()
	return ""


## Which slot each kept vehicle holds in `g`: slot index -> vehicle name (records without a slot are given the
## nearest one on load, `_restore`).
func _held(g: Dictionary) -> Dictionary:
	var out := {}
	for name in Game.garages.keys():
		var rec = Game.garages[name]
		if rec is Dictionary and str(rec.get("at", "")) == str(g["id"]) and rec.has("slot"):
			out[int(rec["slot"])] = str(name)
	return out


## A free slot in `g` for `car` (-1 if every one is taken): not held by another kept vehicle and no other vehicle
## standing on it. `near` picks the free one nearest that point (else the first in order).
func _free_slot(g: Dictionary, car, near = null) -> int:
	var held := _held(g)
	var name := str(car.spec["name"]) if car != null else ""
	var best := -1
	var best_d := INF
	var slots: Array = g["slots"]
	for i in slots.size():
		if held.has(i) and held[i] != name:
			continue
		var spot: Vector3 = _frame(g) * (slots[i] as Vector3)
		var taken := false
		for other in w.cars:
			if other != car and Vector2(other.global_position.x - spot.x, other.global_position.z - spot.z).length() < 2.4:
				taken = true
		if taken:
			continue
		var d := 0.0 if near == null else Vector2(spot.x - near.x, spot.z - near.z).length()
		if d < best_d:
			best_d = d
			best = i
	return best


func _keep(car, g: Dictionary) -> void:
	var local: Transform3D = _frame(g).affine_inverse() * car.global_transform
	var name := str(car.spec["name"])
	var was = Game.garages.get(name)
	var slot := -1
	if was is Dictionary and str(was.get("at", "")) == str(g["id"]) and was.has("slot"):
		slot = int(was["slot"])
	else:
		slot = _free_slot(g, car, car.global_position)
	if slot < 0:
		Game.message.emit("Every bay in the %s garage is taken: the %s is not kept here." % [str(g["name"]), car.title])
		_forget(car)
		return
	var y: float = maxf(local.origin.y, 0.0) if g["kind"] == "bay" else local.origin.y
	Game.garages[name] = {"at": str(g["id"]), "p": [local.origin.x, y, local.origin.z],
		"yaw": local.basis.get_euler().y, "slot": slot}
	if not (was is Dictionary and str(was.get("at", "")) == str(g["id"])):
		var where := "on the pad" if g["tier"] == "pad" else "in the %s garage" % str(g["name"])
		Game.message.emit("%s parked %s. It stays there." % [car.title, where])
	Game.save_game()


func _forget(car) -> void:
	var name := str(car.spec.get("name", ""))   # boats (boat_drive.gd) have no name here and are never kept
	if name == "":
		return
	if Game.garages.has(name):
		Game.garages.erase(name)
		Game.save_game()


func _place(car, g: Dictionary, local_pos: Vector3, yaw: float) -> void:
	var xf: Transform3D = _frame(g) * Transform3D(Basis(Vector3.UP, yaw), local_pos)
	car.global_transform = Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin + Vector3(0, 0.05, 0))
	car.speed = 0.0
	car.vel = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.vy = 0.0
	car.sliding = false
	if car.flyer:
		car.fold = 1.0
		car._pose_pods(0.0)
	car.reset_physics_interpolation()
	_light_car(car)


## Puts every saved vehicle back where it was parked (vehicles that appear later, the junk car, on the next check).
func _restore_all() -> void:
	for name in Game.garages.keys():
		_restore(str(name))


func _restore(name: String) -> void:
	var rec = Game.garages.get(name)
	if not (rec is Dictionary) or not by_id.has(str(rec.get("at", ""))):
		Game.garages.erase(name)          # a garage that is gone (or a broken entry): the vehicle stays where it is
		return
	var car = _car(name)
	if car == null or car.driver != null:
		return
	var p: Array = rec.get("p", [0, 0, 0])
	var g: Dictionary = by_id[str(rec["at"])]
	var local := Vector3(float(p[0]), float(p[1]), float(p[2]))
	if not rec.has("slot"):    # a save from before slots: the nearest slot not yet held
		var held := _held(g)
		var best := -1
		var best_d := INF
		for i in (g["slots"] as Array).size():
			var d: float = (g["slots"][i] as Vector3).distance_to(local)
			if not held.has(i) and d < best_d:
				best_d = d
				best = i
		if best < 0:
			Game.garages.erase(name)
			return
		rec["slot"] = best
	_place(car, g, local, float(rec.get("yaw", 0.0)))
	_restored[name] = true


## Lights a vehicle (or the player) standing in a garage room with the room's lamps (the island lights it from the
## street's lamps otherwise, which are far away).
func _light_car(node) -> void:
	if not node.has_meta("mats"):
		return
	var g := garage_at(node.global_position)
	if g.is_empty() or g["kind"] != "bay":
		return
	for m: ShaderMaterial in node.get_meta("mats"):
		m.set_shader_parameter("light_pos", g["light_pos"])
		m.set_shader_parameter("light_col", g["light_col"])
		m.set_shader_parameter("light_count", g["light_n"])


## The phone's SEND HOME: a valet drone takes the vehicle to a free bay in the garage of the home you wake in (else
## any garage you own; flyers to the penthouse pad first if it is yours). Returns what to show.
func send_home(car) -> String:
	if car.driver != null:
		return "GET OUT FIRST"
	if car._length > MAX_LENGTH:
		return "TOO BIG FOR A GARAGE"
	var order: Array = []
	var home := str(Game.housing.get("home", ""))
	if car.flyer and by_id.has("penthouse"):
		order.append(by_id["penthouse"])
	if not car.flyer and by_id.has("penthouse_street") and (home == "" or home == "penthouse"):
		order.append(by_id["penthouse_street"])
	if by_id.has(home):
		order.append(by_id[home])
	for g: Dictionary in list:
		if not order.has(g):
			order.append(g)
	for g: Dictionary in order:
		if not owned(g) or (g["tier"] == "pad" and not car.flyer):
			continue
		if not garage_at(car.global_position).is_empty() and garage_at(car.global_position)["id"] == g["id"]:
			return "ALREADY THERE"
		var slot := _free_slot(g, car)
		if slot < 0:
			continue
		_place(car, g, g["slots"][slot], 0.0)
		Game.garages.erase(str(car.spec["name"]))
		var local: Vector3 = g["slots"][slot]
		Game.garages[str(car.spec["name"])] = {"at": str(g["id"]), "p": [local.x, local.y, local.z], "yaw": 0.0, "slot": slot}
		Game.save_game()
		_restored[str(car.spec["name"])] = true
		return "SENT TO %s" % ("THE PAD" if g["tier"] == "pad" else str(g["name"]).to_upper())
	return "NO GARAGE WITH ROOM"


# --- driving in and out ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if list.is_empty() or Game.paused:
		return
	_cool = maxf(0.0, _cool - delta)
	var p = homes.player
	var car = p.vehicle
	_show_rooms(p, car)
	# Got out: parked if inside a garage of yours, else no longer kept anywhere.
	if _last_vehicle != null and car == null:
		var g := garage_at(_last_vehicle.global_position)
		if not g.is_empty() and owned(g) and (g["tier"] != "pad" or _last_vehicle.flyer) and _last_vehicle.get("boat") != true:
			_keep(_last_vehicle, g)
		else:
			_forget(_last_vehicle)
	_last_vehicle = car
	for g: Dictionary in list:
		if g["kind"] == "bay":
			_door(g, car, delta)
	if car != null:
		_light_car(car)
	elif p.has_meta("mats"):
		_light_car(p)
	_clock -= delta
	if _clock <= 0.0:
		_clock = 1.0
		_check()


## The street door: rolls up for a vehicle of yours coming at it, takes it in once it is at the shutter; the room's
## shutter lets it out the same way.
func _door(g: Dictionary, car, delta: float) -> void:
	var want := 0.0
	var foot: Vector3 = g["foot"]
	var n: Vector3 = g["n"]
	var t: Vector3 = g["t"]
	var mine := owned(g)
	if car != null:
		var rel: Vector3 = car.global_position - foot
		var dn := rel.dot(n)
		var dt := rel.dot(t)
		if dn > -DEPTH - 1.0 and dn < 14.0 and absf(dt) < 8.0 and absf(rel.y) < 3.0:
			if mine:
				want = 1.0
			elif dn < 7.0 and not _warned.has(g["id"]):
				_warned[g["id"]] = true
				if homes.places.has(g["id"]):
					Game.message.emit("Garage locked. It comes with %s (HOMES app)." % str(g["name"]))
				else:
					Game.message.emit("Garage locked. It comes with the Harbour Tower lease.")
			if mine and _cool <= 0.0 and float(g["open"]) > 0.6:
				_try_in(g, car, dn, dt)
		elif _warned.has(g["id"]) and rel.length() > 25.0:
			_warned.erase(g["id"])
		var inside: Vector3 = car.global_position - (g["room"] as Vector3)
		var s: Vector3 = g["size"]
		if absf(inside.x) < s.x / 2.0 + 0.5 and inside.z < 0.5 and inside.z > -s.z and absf(inside.y) < 3.0:
			want = 1.0 if inside.z > -6.0 else 0.0
			if _cool <= 0.0:
				_try_out(g, car, inside)
	if g.get("hold_open", false):    # pictures
		want = 1.0
	g["open"] = move_toward(float(g["open"]), want, delta * 1.6)
	var o: float = g["open"]
	var high: float = g["high"]
	var keep := maxf(1.0 - o, 0.06)
	g["shutter"].scale = Vector3(1, keep, 1)
	g["shutter"].position.y = high - high * keep / 2.0
	var dh: float = TIER[g["tier"]][1]
	g["inner"].scale = Vector3(1, keep, 1)
	g["inner"].position.y = dh - dh * keep / 2.0
	_set_gate(g)


func _try_in(g: Dictionary, car, dn: float, dt: float) -> void:
	var n: Vector3 = g["n"]
	# In the portal, its near end deep in the bay (nose-first or backing in), lined up with it.
	if absf(dt) > float(g["width"]) / 2.0 - 0.2 or dn - car._length / 2.0 > -DEPTH + BACK + 0.6:
		return
	var fwd: Vector3 = car.global_transform.basis.z
	if absf(fwd.dot(n)) < 0.75:
		return
	if not _pushing(car, -n):
		return
	if car._length > MAX_LENGTH:
		_say(g, "big", "The %s is too big for this garage." % car.title)
		return
	if car.flyer and not car.is_on_floor() and car.global_position.y - (g["foot"] as Vector3).y > 2.0:
		return
	var slot := _free_slot(g, car)
	if slot < 0:
		var n_slots: int = (g["slots"] as Array).size()
		_say(g, "full", "The %s garage is full (%d %s)." % [str(g["name"]), n_slots, "bay" if n_slots == 1 else "bays"])
		return
	var lane: float = (g["slots"][slot] as Vector3).x
	var spot: Vector3 = (g["room"] as Vector3) + Vector3(lane, 0.3, -(car._length / 2.0 + 1.0))
	for other in w.cars:
		if other == car:
			continue
		var d: Vector3 = other.global_position - spot
		if absf(d.x) < 2.2 and absf(d.z) < 4.2 and absf(d.y) < 3.0:
			_say(g, "inway", "The %s is in the way inside." % other.title)
			return
	var yaw := PI if fwd.dot(n) < 0.0 else 0.0     # straight in, nose-first or backing in
	last_hand = dn - car._length / 2.0
	_shift(car, spot, yaw)
	_cool = 1.0


func _try_out(g: Dictionary, car, inside: Vector3) -> void:
	if inside.z < -(car._length / 2.0 + 0.9) or absf(inside.x) > float(TIER[g["tier"]][6]) / 2.0:
		return
	if not _pushing(car, Vector3(0, 0, 1)):
		return
	var n: Vector3 = g["n"]
	var spot: Vector3 = (g["foot"] as Vector3) + n * (-DEPTH + BACK + car._length / 2.0 + 0.4) + Vector3(0, 0.3, 0)
	for other in w.cars:
		if other != car and other.global_position.distance_to(spot) < 3.0:
			_say(g, "blocked", "The %s is blocking the door outside." % other.title)
			return
	g["open"] = 1.0
	_set_gate(g)
	var out_yaw: float = float(g["yaw"]) if car.global_transform.basis.z.z > 0.0 else float(g["yaw"]) + PI
	_shift(car, spot, out_yaw)
	_cool = 1.0


func _set_gate(g: Dictionary) -> void:
	var shut: bool = float(g["open"]) < 0.5
	if g["gate"].disabled == shut:
		g["gate"].set_deferred("disabled", not shut)


## True while the driver moves the vehicle along `dir`, or drives it at a wall that way (stopped against it).
func _pushing(car, dir: Vector3) -> bool:
	var fwd: Vector3 = car.global_transform.basis.z
	var ahead := fwd.dot(dir)
	if car.velocity.dot(dir) > 0.3 or car.speed * ahead > 0.3:
		return true
	if ahead > 0.5 and Input.get_action_strength("drive_gas") > 0.2:
		return true
	return ahead < -0.5 and Input.get_action_strength("drive_brake") > 0.2 and car.speed < 0.5


## Moves a driven vehicle through a garage door: same speed (at most a crawl), same heading relative to the door.
func _shift(car, spot: Vector3, yaw: float) -> void:
	var pace: float = clampf(car.speed, -4.0, 5.0)
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), spot)
	car.rotation = Vector3(0, yaw, 0)
	var fwd: Vector3 = car.global_transform.basis.z
	car.speed = pace
	car.vel = fwd * pace
	car.velocity = fwd * pace
	car.vy = 0.0
	car.sliding = false
	car.view_yaw = yaw
	car.cam.global_position = car.global_transform * car.cam_offset
	car._aim_camera()
	car.reset_physics_interpolation()
	car.cam.reset_physics_interpolation()
	_light_car(car)
	if w.island != null and garage_at(spot).is_empty() and car.has_meta("mats"):
		w.island._light_materials(car.get_meta("mats"), spot, 26.0, 48)


func _say(g: Dictionary, what: String, text: String) -> void:
	var k := "%s|%s" % [g["id"], what]
	if _warned.has(k):
		return
	_warned[k] = true
	Game.message.emit(text)
	get_tree().create_timer(4.0).timeout.connect(func() -> void: _warned.erase(k))


## Once a second: lamps show whose the garage is; parked vehicles that have left (summoned, driven off) are let go;
## vehicles that appeared since the last check (the junk car) are put back.
func _check() -> void:
	for g: Dictionary in list:
		if g.has("lamp"):
			g["lamp"].material_override = g["lamp_mats"][1 if owned(g) else 0]
	for name in Game.garages.keys():
		var car = _car(str(name))
		if car == null:
			continue
		if not _restored.has(name):
			_restore(str(name))
			continue
		if car.driver != null:
			continue
		var g := garage_at(car.global_position)
		var rec: Dictionary = Game.garages[name]
		if g.is_empty() or str(g["id"]) != str(rec.get("at", "")):
			Game.garages.erase(name)
			Game.save_game()


## For tips.gd: true while driving at or inside a garage of yours.
func at_own(car) -> bool:
	if car == null:
		return false
	for g: Dictionary in list:
		if not owned(g):
			continue
		if _inside(g, car.global_position):
			return true
		if g["kind"] == "bay" and car.global_position.distance_to(g["foot"]) < 12.0:
			return true
	return false


# --- test hooks ------------------------------------------------------------------------------------------

func _hooks() -> void:
	if OS.get_environment("LOWLIGHT_GARAGE_STATS") != "":
		for g: Dictionary in list:
			var at: Vector3 = g["foot"] if g["kind"] == "bay" else g["centre"]
			var n: Vector3 = g.get("n", Vector3.ZERO)
			print("GARAGE %s %s %s at (%.2f, %.2f, %.2f) n (%.2f, %.2f) room %s" % [g["id"], g["tier"], g["kind"], at.x, at.y,
				at.z, n.x, n.z, str(g.get("room", "-"))])
		var missing: Array = []
		for id in homes.order:
			if not by_id.has(id):
				missing.append(id)
		var gf = w.island.get("gf") if w.island != null else null
		print("GARAGES: %d built, none for %s (gf avoids %d)" % [list.size(), str(missing), gf.avoids.size() if gf != null else -1])
		print("GARAGE CUT: %d meshes cut, %d collision boxes replaced, %d shapes left, %.0f ms" % cut_stats)
	var test := OS.get_environment("LOWLIGHT_GARAGE_TEST")
	if test != "":
		_run_test.call_deferred(test)
		return
	var shot := OS.get_environment("LOWLIGHT_GARAGE")
	if shot != "" and by_id.has(shot):
		_shot.call_deferred(by_id[shot], OS.get_environment("LOWLIGHT_GARAGE_VIEW"))


## Pictures: "out" stands in the street before the closed shutter (the home not yet bought), "open" sits in a car of
## yours in front of it (it rolls up), "in" stands in the room with a car parked.
func _shot(g: Dictionary, view: String) -> void:
	var p = homes.player
	var car = w.cars[0]
	if view != "out" and not owned(g):
		homes.owned.append(str(g["id"]))
		homes._write()
	if g["kind"] == "stall":
		_place(car, g, Vector3.ZERO, 0.0)
		var c: Vector3 = g["centre"]
		var b := Basis(Vector3.UP, g["yaw"])
		p.global_position = c + b * Vector3(4.5, 0.2, 7.0)
		p.rotation.y = atan2(b.z.x, b.z.z) + 0.5
		return
	var n: Vector3 = g["n"]
	var foot: Vector3 = g["foot"]
	if view == "in":
		_place(car, g, g["slots"][0], 0.0)
		_keep(car, g)
		if g["tier"] == "level" and w.cars.size() > 13:
			_place(w.cars[16], g, g["slots"][2], 0.0)
		p.global_position = (g["room"] as Vector3) + Vector3(0.8, 0.1, -float(g["size"].z) + 1.6)
		p.rotation.y = PI * 0.92
		return
	if view == "enter":    # driving into the open portal, the hand-off held back: the chase camera sees it go in
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), foot + n * 7.0 + Vector3(0, 0.3, 0))
		car.reset_physics_interpolation()
		p.enter_vehicle(car)
		g["open"] = 1.0
		g["hold_open"] = true
		_set_gate(g)
		_cool = 1000.0
		Input.action_press("drive_gas")
		get_tree().create_timer(0.6).timeout.connect(func() -> void: Input.action_release("drive_gas"))
		return
	if view == "open":
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), foot + n * 7.5 + Vector3(0, 0.3, 0))
		car.reset_physics_interpolation()
		p.enter_vehicle(car)
		g["open"] = 1.0
		return
	p.global_position = foot + n * 8.0 + Vector3(0, 0.15, 0)
	p.rotation.y = atan2(n.x, n.z)


func _run_test(kind: String) -> void:
	for i in 10:
		await get_tree().physics_frame
	var fails: Array = []
	var g: Dictionary = {}
	for x: Dictionary in list:
		if x["kind"] == "bay" and x["tier"] == "garage":
			g = x
			break
	if g.is_empty():
		print("GARAGE TEST: FAIL no bay garage")
		get_tree().quit()
		return
	var car = w.cars[0]
	var name := str(car.spec["name"])
	print("GARAGE TEST %s: %s at %s, car %s" % [kind, str(g["id"]), str(g["foot"]), name])
	if kind == "park":
		Game.garages = {}
		if not owned(g):
			homes.owned.append(str(g["id"]))
			homes._write()
		var p = homes.player
		var n: Vector3 = g["n"]
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), (g["foot"] as Vector3) + n * 9.0 + Vector3(0, 0.3, 0))
		car.reset_physics_interpolation()
		p.enter_vehicle(car)
		Input.action_press("drive_gas")
		var inside := false
		for i in 600:
			await get_tree().physics_frame
			if covers(car.global_position):
				inside = true
				break
		Input.action_release("drive_gas")
		if not inside:
			fails.append("never got in: car at %s, open %.2f" % [str(car.global_position), float(g["open"])])
		print("GARAGE TEST park: taken in with its near end %.2f m from the wall face (recess %.1f deep)" % [last_hand, DEPTH])
		if not (last_hand < 0.0):
			fails.append("taken in outside the portal: %.2f" % last_hand)
		for i in 150:
			await get_tree().physics_frame
		print("GARAGE TEST park: rolled to %s, speed %.2f" % [str(car.global_position - (g["room"] as Vector3)), car.speed])
		p.exit_vehicle()
		for i in 5:
			await get_tree().physics_frame
		if not Game.garages.has(name):
			fails.append("not kept after getting out")
		var rec: Dictionary = Game.garages.get(name, {})
		print("GARAGE TEST park: kept %s, car %s" % [str(rec), str(car.global_position)])
		Game.save_game()
		# Walk out and back in on foot.
		_walk_out(g)
		await get_tree().physics_frame
		if covers(p.global_position):
			fails.append("walk out left him inside")
		walk_in(g)
		await get_tree().physics_frame
		if not covers(p.global_position):
			fails.append("walk in did not put him inside")
	elif kind == "check":
		for i in 30:
			await get_tree().physics_frame
		var rec = Game.garages.get(name)
		if not (rec is Dictionary):
			fails.append("nothing kept after the reload: %s" % str(Game.garages))
		elif garage_at(car.global_position).get("id", "") != str(rec["at"]):
			fails.append("car not back in its garage: %s" % str(car.global_position))
		else:
			var p: Array = rec["p"]
			var want: Vector3 = _frame(by_id[str(rec["at"])]) * Vector3(float(p[0]), float(p[1]), float(p[2]))
			if car.global_position.distance_to(want) > 0.6:
				fails.append("car moved: %s, want %s" % [str(car.global_position), str(want)])
		print("GARAGE TEST check: car %s kept %s" % [str(car.global_position), str(rec)])
		# Drive it out through the shutter.
		var p = homes.player
		p.enter_vehicle(car)
		var yaw0: float = car.rotation.y
		car.rotation.y = 0.0     # nose at the shutter
		car.reset_physics_interpolation()
		Input.action_press("drive_gas")
		var out := false
		for i in 400:
			await get_tree().physics_frame
			if not covers(car.global_position):
				out = true
				break
		Input.action_release("drive_gas")
		if not out:
			fails.append("never drove out: %s (was yaw %.2f)" % [str(car.global_position), yaw0])
		else:
			var rel: Vector3 = car.global_position - (g["foot"] as Vector3)
			print("GARAGE TEST out: %.2f m out from the wall" % rel.dot(g["n"]))
			p.exit_vehicle()
			for i in 5:
				await get_tree().physics_frame
			if Game.garages.has(name):
				fails.append("still kept after leaving it in the street")
	elif kind == "old":
		if not Game.garages.is_empty():
			fails.append("old save loaded with garages: %s" % str(Game.garages))
		# PARK HOME (the phone): a valet sends a street car into the garage of a home you own.
		if not owned(g):
			homes.owned.append(str(g["id"]))
		var other = w.cars[2]
		var said := send_home(other)
		print("GARAGE TEST send_home: %s -> %s" % [other.title, said])
		if not said.begins_with("SENT") or str(garage_at(other.global_position).get("id", "")) != str(Game.garages.get(str(other.spec["name"]), {}).get("at", "?")):
			fails.append("send_home: %s" % said)
	elif kind == "slots":
		var lv: Dictionary = _first("level")
		homes.owned.clear()
		homes.owned.append(str(lv["id"]))
		Game.housing["home"] = str(lv["id"])
		Game.garages = {}
		var ground: Array = []
		for c in w.cars:
			if c.get("boat") != true and not c.flyer and c._length <= MAX_LENGTH:
				ground.append(c)
		var said: Array = []
		for i in 5:
			said.append(send_home(ground[i]))
		print("GARAGE TEST slots: %s" % str(said))
		var held := _held(lv)
		if held.size() != 3:
			fails.append("level holds %d, want 3: %s" % [held.size(), str(held)])
		for i in 3:
			if not str(said[i]).begins_with("SENT TO %s" % str(lv["name"]).to_upper()):
				fails.append("car %d: %s" % [i, said[i]])
		var tower_ok: bool = by_id.has("penthouse_street")
		if tower_ok and not str(said[3]).begins_with("SENT TO HARBOUR TOWER"):
			fails.append("4th not to Harbour Tower: %s" % said[3])
		if str(said[4 if tower_ok else 3]) != "NO GARAGE WITH ROOM":
			fails.append("over-full garage took one: %s" % str(said))
		# A sixth driven at the full level's door is refused.
		var sixth = ground[5]
		var got := await _drive_in(lv, sixth, 300)
		homes.player.exit_vehicle()
		if got:
			fails.append("a car got into the full level")
		Game.garages = {}
	elif kind == "tower":
		if not by_id.has("penthouse_street"):
			fails.append("no Harbour Tower garage")
		else:
			var tg: Dictionary = by_id["penthouse_street"]
			print("GARAGE TEST tower: at %s n %s" % [str(tg["foot"]), str(tg["n"])])
			Game.garages = {}
			if not await _drive_in(tg, car, 600):
				fails.append("never got into the Harbour Tower garage: %s" % str(car.global_position))
			for i in 60:
				await get_tree().physics_frame
			homes.player.exit_vehicle()
			for i in 5:
				await get_tree().physics_frame
			if str(Game.garages.get(name, {}).get("at", "")) != "penthouse_street":
				fails.append("not kept at Harbour Tower: %s" % str(Game.garages))
			# SUMMON and MAP from inside the room: the street outside.
			var here: Vector3 = homes.street_point(homes.player.global_position)
			if here.distance_to(tg["foot"]) > 6.0:
				fails.append("street_point inside: %s" % str(here))
			var other = w.cars[2]
			if not w.summon_vehicle(other):
				fails.append("summon from inside the garage failed")
			elif Vector2(other.global_position.x - here.x, other.global_position.z - here.z).length() > 60.0:
				fails.append("summoned to %s, far from the door %s" % [str(other.global_position), str(here)])
			print("GARAGE TEST tower: summoned %s to %s" % [other.title, str(other.global_position)])
			Game.garages = {}
	elif kind == "pad":
		var pad: Dictionary = by_id["penthouse"]
		var fl = w.cars[10]
		Game.garages = {}
		var p = homes.player
		_place(fl, pad, Vector3(0, 0.6, 0), 0.0)
		p.enter_vehicle(fl)
		for i in 60:
			await get_tree().physics_frame
		p.exit_vehicle()
		for i in 5:
			await get_tree().physics_frame
		if str(Game.garages.get(str(fl.spec["name"]), {}).get("at", "")) != "penthouse":
			fails.append("flyer not kept on the pad: %s at %s (vehicle %s)" % [str(Game.garages), str(fl.global_position), str(p.vehicle)])
		# A ground car on the pad is not kept there.
		_place(car, pad, Vector3(0, 0.6, 0), 0.0)
		p.enter_vehicle(car)
		for i in 30:
			await get_tree().physics_frame
		p.exit_vehicle()
		for i in 5:
			await get_tree().physics_frame
		if Game.garages.has(name):
			fails.append("ground car kept on the pad")
		Game.garages = {}
	elif kind == "carport":
		var cp: Dictionary = _first("carport")
		if cp.is_empty():
			fails.append("no carport")
		else:
			homes.owned.append(str(cp["id"]))
			Game.garages = {}
			var p = homes.player
			_place(car, cp, Vector3(0, 0.5, 0), 0.0)
			p.enter_vehicle(car)
			for i in 30:
				await get_tree().physics_frame
			p.exit_vehicle()
			for i in 5:
				await get_tree().physics_frame
			if str(Game.garages.get(name, {}).get("at", "")) != str(cp["id"]):
				fails.append("not kept in the carport: %s, car %s" % [str(Game.garages), str(car.global_position)])
			Game.garages = {}
	elif kind == "bench":
		var fl = w.cars[10]
		if not owned(g):
			homes.owned.append(str(g["id"]))
		_place(fl, g, g["slots"][0], 0.0)
		var fname := str(fl.spec["name"])
		var most := float(fl.spec.get("armour", {"hull": 100.0})["hull"])
		Game.hulls[fname] = most - 30.0
		Game.credits = 1000
		var before: int = Game.credits + Game.bank
		print("GARAGE TEST bench: %s" % _bench_prompt(g))
		_bench_use(g)
		if Game.hulls.has(fname):
			fails.append("hull not patched: %s" % str(Game.hulls))
		if Game.credits + Game.bank != before - 30 * REPAIR:
			fails.append("charged %d, want %d" % [before - Game.credits - Game.bank, 30 * REPAIR])
	print("GARAGE TEST: OK" if fails.is_empty() else "GARAGE TEST: FAIL %s" % str(fails))
	get_tree().quit()


func _first(tier: String) -> Dictionary:
	for x: Dictionary in list:
		if x["tier"] == tier:
			return x
	return {}


## Test: drives `car` straight at `g`'s portal from 9 m out; true once it is inside the room.
func _drive_in(g: Dictionary, car, frames: int) -> bool:
	if not owned(g):
		homes.owned.append(str(g["id"]))
	var n: Vector3 = g["n"]
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), (g["foot"] as Vector3) + n * 9.0 + Vector3(0, 0.3, 0))
	car.reset_physics_interpolation()
	homes.player.enter_vehicle(car)
	Input.action_press("drive_gas")
	var inside := false
	for i in frames:
		await get_tree().physics_frame
		if _inside(g, car.global_position):
			inside = true
			break
	Input.action_release("drive_gas")
	return inside
