extends Node3D
## The marina (1 Dec 2026; the user: "put them in a dock i can warp to so i can playtest and improve them"): floating
## pontoons off Kiln's east quay, north of Roan's boat, with one of each drivable boat moored (boat_drive.gd): SKIMMER,
## BARGEHAND, NETWINCH, WARDEN and the ZEPHRAN GT sport boat. `world.marina`, made right after boats.gd in world.gd, so
## it draws nothing from any other RNG and moves nothing: its meshes are new, and the only change to existing things is
## a 3 m gap cut in Kiln's invisible 6 m coast wall where the gangway meets the quay (`_open_wall`, as roan.gd does).
## Frame: `F`, from the coast point at local v = MOOR_V (kiln.gd `coast_r`): x along the quay, z out to sea, y up.
## Layout (frame metres, deck top DECK): a 3 m spine from the quay out to SPINE_END, fingers either side at FINGERS,
## a T-head across the end with the barge alongside; guide piles, cleats, low sodium lamps (island light pool), a
## lightbox sign at the head. Pontoons are solid (one StaticBody3D in group "sea_float": boats bump them, sea.gd's
## shore map leaves them out).
## Queries: `map_marks()` (MARINA on the phone's MAP), `warp(player)` (CHEATS: WARP TO MARINA), `crafts`.
## A second one stands on the Saltflats' east quay (4 Dec 2026; the user: "add a marina over there too"):
## `setup(world, "flats")` sits the same layout on the seawall at z = FLATS_Z, with its own boats (BERTHS_FLATS,
## boats.gd looks from 100 + FLATS_INDEX + i, so none repeats Kiln's) and FLATS MARINA on the map; world.marina_flats.
## Test hooks: LOWLIGHT_MARINA=1 starts standing on the spine; LOWLIGHT_MARINA=<kind> at the helm of that boat;
## LOWLIGHT_MARINA_STATS=1 prints the frame and a water check of every berth.

const Plan := preload("res://scripts/expansion/plan.gd")
const Tex := preload("res://scripts/textures.gd")
const Craft := preload("res://scripts/boat_drive.gd")

const MOOR_V := -108.0       # Kiln local v of the coast point the frame sits on (Roan's boat is at -55)
const DECK := 0.35           # pontoon top (= kiln.gd QUAY_TOP)
const SPINE_HALF := 1.5
const SPINE_END := 64.0
const FINGERS := [14.0, 28.0, 42.0, 56.0]
const FINGER_LEN := 13.0
const FINGER_HALF := 0.7
const HEAD := [64.0, 67.0, 22.0]          # T-head: z from, z to, half width
const SODIUM := Color(1.0, 0.6, 0.24)
## [kind, side (+1 the +x side of the spine, bow out that way; -1 the other; 0 alongside the T-head), z]
const BERTHS := [
	["zephran", 1, 21.0], ["skimmer", 1, 35.0], ["warden", 1, 49.0],
	["netwinch", -1, 21.0], ["zephran", -1, 49.0],
	["bargehand", 0, 0.0],
]
## The Saltflats marina: on the east quay between the gantry cranes at z -75 and the SALTFLATS QUAY drop at z 34.
const FLATS_Z := -30.0
const FLATS_INDEX := 20
const BERTHS_FLATS := [
	["skimmer", 1, 21.0], ["zephran", 1, 35.0], ["warden", 1, 49.0],
	["skimmer", -1, 21.0], ["netwinch", -1, 35.0], ["zephran", -1, 49.0],
	["bargehand", 0, 0.0],
]

var w
var kiln                     # the district whose quay it is on: Kiln Stack, or the Saltflats for site "flats"
var site := "kiln"
var island
var F := Transform3D.IDENTITY
var frame_node: Node3D
var body: StaticBody3D
var crafts: Array = []
var _parts := {}             # material key -> SurfaceTool
var _mats := {}
var _lights: Array = []
var _hook := ""
var _frames := 0


func setup(world, where := "kiln") -> void:
	w = world
	site = where
	island = w.island
	if w.outlands == null:
		return
	for d in w.outlands.districts:
		if site == "kiln" and d.has_method("coast_r") and d.has_method("portal_gap"):
			kiln = d
		elif site == "flats" and str(d.get_script().resource_path).ends_with("saltflats.gd"):
			kiln = d
	if kiln == null:
		return
	if site == "flats":
		_flats_frame()
	else:
		_frame()
	frame_node = Node3D.new()
	frame_node.name = "MarinaFrame"
	frame_node.transform = F
	add_child(frame_node)
	body = StaticBody3D.new()
	body.name = "Pontoons"
	body.add_to_group("sea_float")   # sea.gd's shore map leaves it out (no foam sheet across the marina)
	frame_node.add_child(body)
	_build()
	_moor()
	_open_wall()
	_hook = OS.get_environment("LOWLIGHT_MARINA")
	if OS.get_environment("LOWLIGHT_MARINA_STATS") != "":
		_stats()


# --- frame ------------------------------------------------------------------------------------

func _frame() -> void:
	var best_t := 0.0
	var best := INF
	for k in 900:
		var t := deg_to_rad(-60.0 + 60.0 * float(k) / 900.0)
		var d := absf(float(kiln.coast_r(t)) * sin(t) - MOOR_V)
		if d < best:
			best = d
			best_t = t
	var q0 := Vector2.from_angle(best_t) * float(kiln.coast_r(best_t))
	var qa := Vector2.from_angle(best_t - 0.004) * float(kiln.coast_r(best_t - 0.004))
	var qb := Vector2.from_angle(best_t + 0.004) * float(kiln.coast_r(best_t + 0.004))
	var tan2 := (qb - qa).normalized()
	var n2 := Vector2(tan2.y, -tan2.x)
	if n2.dot(q0) < 0.0:
		n2 = -n2
	var o := Plan.kiln_world(q0.x, q0.y, 0.0)
	var nz := (Plan.kiln_world(q0.x + n2.x, q0.y + n2.y, 0.0) - o).normalized()
	var xa := Vector3.UP.cross(nz).normalized()
	F = Transform3D(Basis(xa, Vector3.UP, nz), o)


## The Saltflats frame: the seawall's outer face at z = FLATS_Z on the east quay (saltflats.gd `edge` is 0 there), x
## along the quay, z out to sea (+x in the world).
func _flats_frame() -> void:
	var lo := 900.0   # edge() grows outward along +x here: bisect for its zero
	var hi := 1100.0
	for k in 40:
		var mid := (lo + hi) * 0.5
		if kiln.edge(Vector2(mid, FLATS_Z)) < 0.0:
			lo = mid
		else:
			hi = mid
	var nz := Vector3(1, 0, 0)
	F = Transform3D(Basis(Vector3.UP.cross(nz).normalized(), Vector3.UP, nz), Vector3(lo, 0.0, FLATS_Z))


func fw(p: Vector3) -> Vector3:
	return F * p


# --- building ---------------------------------------------------------------------------------

func _build() -> void:
	_materials()
	# The spine, from the quay face out; a short ramp plate over the quay's lip.
	_deck(Vector3(0, 0, SPINE_END * 0.5 + 0.5), Vector3(SPINE_HALF * 2.0, 0, SPINE_END - 1.0))
	_box("steel", Vector3(0, DECK - 0.04, -0.6), Vector3(3.0, 0.08, 2.4), true)
	for z in FINGERS:
		for s in [-1.0, 1.0]:
			_deck(Vector3(s * (SPINE_HALF + FINGER_LEN * 0.5), 0, z), Vector3(FINGER_LEN, 0, FINGER_HALF * 2.0))
			# A guide pile at the finger's end, a cleat each side of it.
			var tip := Vector3(s * (SPINE_HALF + FINGER_LEN - 0.4), 0, z)
			_pile(tip + Vector3(0, 0, FINGER_HALF + 0.3))
			for c in [-0.45, 0.45]:
				_box("steel", tip + Vector3(-s * 3.0, DECK + 0.07, c), Vector3(0.36, 0.1, 0.12), false)
	_deck(Vector3(0, 0, (HEAD[0] + HEAD[1]) * 0.5), Vector3(HEAD[2] * 2.0, 0, HEAD[1] - HEAD[0]))
	for x in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		_pile(Vector3(x, 0, HEAD[1] + 0.35))
	for z in [8.0, 21.0, 35.0, 49.0]:
		_pile(Vector3(-SPINE_HALF - 0.35, 0, z))
		_pile(Vector3(SPINE_HALF + 0.35, 0, z))
	# Low lamp posts down the spine and on the head; their light goes into the island's pool.
	for z in [4.0, 21.0, 35.0, 49.0, 63.0]:
		_lamp(Vector3(SPINE_HALF - 0.2, 0, z))
	for x in [-20.0, 20.0]:
		_lamp(Vector3(x, 0, HEAD[0] + 0.3))
	# The sign on the head of the spine: a worn lightbox on two posts.
	for x in [-1.3, 1.3]:
		_box("steel", Vector3(x, DECK + 1.3, 1.2), Vector3(0.12, 2.6, 0.12), true)
	_box("steel", Vector3(0, DECK + 2.45, 1.2), Vector3(3.0, 0.9, 0.22), false)
	_box("sign", Vector3(0, DECK + 2.45, 1.08), Vector3(2.8, 0.75, 0.02), false)
	_box("sign", Vector3(0, DECK + 2.45, 1.32), Vector3(2.8, 0.75, 0.02), false)
	_lights.append([Vector3(0, DECK + 2.0, 0.6), Color(0.85, 0.9, 1.0), 0.5])
	# Commit: one mesh per material, lit by our lamps and the city's.
	for key in _parts:
		var st: SurfaceTool = _parts[key]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Marina_" + key
		mi.mesh = st.commit()
		mi.material_override = _mats[key]
		frame_node.add_child(mi)
	for l in _lights:
		island._light(fw(l[0]), l[1], l[2])
	island._light_materials(_mats.values(), fw(Vector3(0, 0, 35)), 90.0, w.MAX_LIGHTS)


func _materials() -> void:
	var looks := {
		"deck": [_planks(), Vector2(0.5, 0.5), 0.0],
		"float": [_plain(Color(0.13, 0.13, 0.14), "plastic"), Vector2(0.5, 0.5), 0.0],
		"steel": [_plain(Color(0.33, 0.33, 0.32), "metal"), Vector2(0.5, 0.5), 0.0],
		"edge": [_plain(Color(0.3, 0.24, 0.17), "wood"), Vector2(0.5, 0.5), 0.0],
		"pile": [_plain(Color(0.2, 0.19, 0.17), "metal"), Vector2(0.5, 0.5), 0.0],
		"lamp": [_plain(SODIUM, ""), Vector2.ONE, 1.0],
		"sign": [Tex.Hd.cached("lightbox", [5]) if Tex.Hd.size() > 0 else _plain(Color(0.7, 0.7, 0.75), ""), Vector2(1, 1), 0.6],
	}
	for key in looks:
		var l: Array = looks[key]
		var m: ShaderMaterial = w.mat(l[0], l[1], Color.WHITE, l[2])
		m.set_shader_parameter("ambient", Vector3(0.36, 0.34, 0.42))
		_mats[key] = m


func _st(key: String) -> SurfaceTool:
	if not _parts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[key] = st
	return _parts[key]


## A box in the frame, UVs in metres (each face mapped on its own two axes); `solid` adds it to the pontoons' body.
func _box(key: String, c: Vector3, s: Vector3, solid: bool) -> void:
	var st := _st(key)
	var h := s * 0.5
	for axis in 3:
		for sign_v in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sign_v
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			v[(axis + 2) % 3] = 1.0
			var hu: float = h[(axis + 1) % 3]
			var hv: float = h[(axis + 2) % 3]
			var centre: Vector3 = c + n * h[axis]
			var corners := [centre - u * hu - v * hv, centre + u * hu - v * hv, centre + u * hu + v * hv, centre - u * hu + v * hv]
			var uvs := [Vector2(-hu, -hv), Vector2(hu, -hv), Vector2(hu, hv), Vector2(-hu, hv)]
			var order := [0, 2, 1, 0, 3, 2] if sign_v > 0.0 else [0, 1, 2, 0, 2, 3]   # clockwise from outside (Godot's front)
			for i in order:
				st.set_uv(uvs[i] + Vector2(c.x + c.z, c.y))
				st.add_vertex(corners[i])
	if solid:
		var shape := BoxShape3D.new()
		shape.size = s
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = c
		body.add_child(cs)


## A stretch of floating pontoon centred at c (y ignored), size x by z: plank deck on dark floats, timber edges.
func _deck(c: Vector3, s: Vector3) -> void:
	var top := Vector3(c.x, DECK - 0.06, c.z)
	_box("deck", top, Vector3(s.x, 0.12, s.z), false)
	_box("float", Vector3(c.x, DECK - 0.42, c.z), Vector3(s.x - 0.2, 0.6, s.z - 0.2), false)
	# Timber walers down the long sides.
	if s.x > s.z:
		for e in [-1.0, 1.0]:
			_box("edge", Vector3(c.x, DECK - 0.12, c.z + e * (s.z * 0.5 + 0.06)), Vector3(s.x, 0.22, 0.12), false)
	else:
		for e in [-1.0, 1.0]:
			_box("edge", Vector3(c.x + e * (s.x * 0.5 + 0.06), DECK - 0.12, c.z), Vector3(0.12, 0.22, s.z), false)
	# Solid from just under the waterline to the deck.
	var shape := BoxShape3D.new()
	shape.size = Vector3(s.x + 0.24, DECK + 0.45, s.z + 0.24)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(c.x, (DECK - 0.45) * 0.5, c.z)
	body.add_child(cs)


func _pile(at: Vector3) -> void:
	_box("pile", Vector3(at.x, -0.6, at.z), Vector3(0.36, 3.6, 0.36), true)
	_box("steel", Vector3(at.x, 1.25, at.z), Vector3(0.44, 0.06, 0.44), false)


func _lamp(at: Vector3) -> void:
	_box("steel", Vector3(at.x, DECK + 0.6, at.z), Vector3(0.1, 1.2, 0.1), true)
	_box("steel", Vector3(at.x, DECK + 1.24, at.z), Vector3(0.3, 0.08, 0.3), false)
	_box("lamp", Vector3(at.x, DECK + 1.16, at.z), Vector3(0.22, 0.06, 0.22), false)
	_lights.append([Vector3(at.x, DECK + 1.5, at.z), SODIUM, 0.8])


func _planks() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 51208
	for y in 64:
		var board := y / 8
		var tone := 0.27 + 0.05 * float(hash(board) % 7) / 6.0
		for x in 64:
			var c := Color(tone, tone * 0.86, tone * 0.7).darkened(rng.randf() * 0.12)
			if y % 8 == 0:
				c = c.darkened(0.55)
			elif (x + board * 23) % 48 == 0:
				c = c.darkened(0.35)
			img.set_pixel(x, y, c)
	var t: Texture2D = Tex._finish(img)
	return Tex.Hd.gritted(t, "wood") if Tex.Hd.size() > 0 else t


func _plain(col: Color, profile: String) -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(col.to_html() + profile)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, col.darkened(rng.randf() * 0.08))
	var t: Texture2D = Tex._finish(img)
	return Tex.Hd.gritted(t, profile) if profile != "" and Tex.Hd.size() > 0 else t


# --- the boats -------------------------------------------------------------------------------

func _moor() -> void:
	var seabed := _seabed()
	var i := FLATS_INDEX if site == "flats" else 0
	for b in (BERTHS_FLATS if site == "flats" else BERTHS):
		var kind: String = b[0]
		var k: Dictionary = w.boats.KINDS[kind]
		var side := int(b[1])
		var at: Vector3
		var bow: Vector3
		if side == 0:
			# Alongside the T-head, bow along +x.
			at = Vector3(0, 0, HEAD[1] + 0.35 + float(k["beam"]) * 0.5 + 0.2)
			bow = Vector3(1, 0, 0)
		else:
			at = Vector3(side * (SPINE_HALF + 0.5 + float(k["len"]) * 0.5), 0, float(b[2]))
			bow = Vector3(side, 0, 0)
		var c := Craft.new()
		add_child(c)
		c.setup(w, w.boats, kind, i)
		var p := fw(at)
		var d := F.basis * bow
		c.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(p.x, island.SEA_Y, p.z))
		if seabed != null:
			c.ignore(seabed)
		crafts.append(c)
		i += 1


## island.gd's sea bed body (a 3200 m box just under the surface).
func _seabed() -> PhysicsBody3D:
	for c in island.get_children():
		if c is StaticBody3D:
			for s in c.get_children():
				if s is CollisionShape3D and s.shape is BoxShape3D and (s.shape as BoxShape3D).size.x > 3000.0:
					return c
	return null


# --- the quay's invisible wall ------------------------------------------------------------------

## Cuts SPINE_HALF either side of the gangway out of every 6 m wall box near it (Kiln's coast wall), putting the rest
## back in our own body (roan.gd `_open_wall`, wider).
func _open_wall() -> void:
	var gate := fw(Vector3(0, 2.0, -0.6))
	var half_gap := SPINE_HALF + 0.1
	for b in kiln.get_children():
		if not b is StaticBody3D:
			continue
		for cs in b.get_children():
			if not cs is CollisionShape3D or not cs.shape is BoxShape3D:
				continue
			var sh: BoxShape3D = cs.shape
			if absf(sh.size.y - 6.0) > 0.01:
				continue
			var xf: Transform3D = (b as Node3D).global_transform * (cs as Node3D).transform
			if Vector2(xf.origin.x - gate.x, xf.origin.z - gate.z).length() > 8.0:
				continue
			var g := (xf.affine_inverse() * gate).x
			var half := sh.size.x / 2.0
			if g < -half - half_gap or g > half + half_gap:
				continue
			for piece in [Vector2(-half, g - half_gap), Vector2(g + half_gap, half)]:
				if piece.y - piece.x < 0.05:
					continue
				var c := xf * Vector3((piece.x + piece.y) / 2.0, 0.0, 0.0)
				var s := BoxShape3D.new()
				s.size = Vector3(piece.y - piece.x, sh.size.y, sh.size.z)
				var n := CollisionShape3D.new()
				n.shape = s
				n.transform = F.affine_inverse() * Transform3D(xf.basis, c)
				body.add_child(n)
			b.remove_child(cs)
			cs.queue_free()


# --- the phone ---------------------------------------------------------------------------------

func map_marks() -> Array:
	if kiln == null:
		return []
	return [{"name": "FLATS MARINA" if site == "flats" else "MARINA", "pos": fw(Vector3(0, 0.55, 6.0))}]


## CHEATS: WARP TO MARINA. On foot: onto the spine by the sign. At the helm of a boat: the boat comes too, stopped in
## open water off the T-head. In a car or aircraft: "" is not returned, the reason is.
func warp(player) -> String:
	if kiln == null:
		return "NO MARINA"
	var v = player.vehicle
	if v != null:
		if v.get("boat") != true:
			return "GET OUT FIRST"
		var p := fw(Vector3(0, 0, HEAD[1] + 22.0))
		var d := F.basis.z
		v.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(p.x, island.SEA_Y, p.z))
		v.place(v.global_position)
		player.global_position = v.global_position
		return ""
	var at := fw(Vector3(0, DECK + 1.0, 5.0))
	player.global_position = at
	var d2 := F.basis.z
	player.rotation.y = atan2(-d2.x, -d2.z)
	player.velocity = Vector3.ZERO
	return ""


func _process(_delta: float) -> void:
	if _hook == "":
		set_process(false)
		return
	_frames += 1
	if _frames < 3 or w.player == null:
		return
	set_process(false)
	if _hook == "1":
		warp(w.player)
		return
	for c in crafts:
		if c.kind == _hook:
			w.player.global_position = c.global_position
			w.player.enter_vehicle(c)
			return


func _stats() -> void:
	print("MARINA frame origin %s out %s along %s" % [F.origin, F.basis.z, F.basis.x])
	var piers: Array = w.roads.pylon_spots() if w.roads != null and w.roads.has_method("pylon_spots") else []
	for z in range(4, 110, 6):
		var line := "MARINA z %3d " % z
		for x in range(-44, 45, 4):
			var p := fw(Vector3(x, 0, z))
			var ch := "."
			if not is_nan(w.terrain_at(p + Vector3(0, 0.5, 0))):
				ch = "#"
			for pp in piers:
				if Vector2(p.x, p.z).distance_to(pp[0]) < float(pp[1]) + 2.0:
					ch = "P"
			var deck: float = w.roads.deck_height(p + Vector3(0, 30, 0)) if w.roads != null else NAN
			if ch == "." and not is_nan(deck) and deck < 12.0:
				ch = "D"
			line += ch
		print(line)
	for c in crafts:
		print("MARINA berth %s at %s" % [c.title, c.global_position])
