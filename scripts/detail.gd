extends RefCounted
## Detail pass for Tallow Ward: kerbs, road markings, street lamps, shopfronts,
## facade clutter, street furniture, overhead lanterns and bridges, rooftops,
## alley junk, and a few extra things in the apartment.
##
## It runs after the district and vehicles exist and uses its own random
## generator, so adding or removing detail never changes the layout.
## Almost everything is static boxes merged into one mesh per material
## ("batches"), which keeps the draw-call count low. Only things the player
## should bump into (vending machines) are separate nodes with collision.

const Tex := preload("res://scripts/textures.gd")
const Vend := preload("res://scripts/vending.gd")
const GroundFloor := preload("res://scripts/groundfloor.gd")

const WALL := 8.5      # block centre to building face
const EDGE := 10.0     # block centre to kerb
const WARM := Color(1.0, 0.78, 0.5)

var w                  # the world
var rng := RandomNumberGenerator.new()
var batches := {}      # ShaderMaterial -> SurfaceTool
var reserved: Array[Vector3] = []
var m := {}            # named materials
var lamp_count := 0
var gf_props: Array[Vector3] = []   # props stood against the walls, for groundfloor.gd
var benches: Array = []   # [seat centre on the pavement, toward the wall], for crowd.gd


func build(world) -> void:
	w = world
	rng.seed = 4242
	reserved = [w.street_door_pos, w.terminal_pos, w.stall_pos]
	for drop in w.drop_points:
		reserved.append(drop.position)
	_materials()
	_kerbs_and_markings()
	_street_lamps()
	_facades()
	_street_iron()
	_furniture()
	_overhead()
	_alleys()
	GroundFloor.new().ward(self)
	w.set_meta("ward_benches", benches)   # for crowd.gd (records only; nothing drawn from them)
	w.set_meta("ward_props", gf_props)
	for material in batches:
		var mi := MeshInstance3D.new()
		mi.mesh = batches[material].commit()
		mi.material_override = material
		w.add_child(mi)


## A gully grate by the kerb and, on most streets, a manhole in the lane, east and south of
## every block. Placed from a hash of the block, not the RNG, so the rest of the pass is unmoved.
func _street_iron() -> void:
	if Tex.Hd.size() == 0:
		return
	var grate: ShaderMaterial = w.mat(Tex.Hd.cached("grate"))
	var manhole: ShaderMaterial = w.mat(Tex.Hd.cached("manhole"))
	for i in w.GRID:
		for j in w.GRID:
			var c := Vector3(w.block_centre(i), 0.008, w.block_centre(j))
			for street in 2:
				var roll: int = absi(hash(Vector3i(i, j, street + 7)))
				var along := -8.0 + float(roll % 161) / 10.0
				var spots := [[Vector2(EDGE + 0.75, along), grate, 0.9]]
				if (roll / 161) % 4 != 0:
					spots.append([Vector2(EDGE + 2.1, -8.0 + float((roll / 644) % 161) / 10.0), manhole, 1.25])
				for spot in spots:
					var at: Vector2 = spot[0]
					var p := Vector3(at.x, 0.0, at.y) if street == 0 else Vector3(at.y, 0.0, at.x)
					_box(spot[1], c + p, Vector3(spot[2], 0.016, spot[2]), 0.0)
					var seen: Array = w.get_meta("ward_iron", [])   # the island is not built yet: vfx_steam.gd reads this
					seen.append([c + p, "grate" if spot[1] == grate else "manhole"])
					w.set_meta("ward_iron", seen)


# --- helpers -------------------------------------------------------------------

func _noise(c: Color, amount := 0.03, grit := "") -> ShaderMaterial:
	var tex: Texture2D = Tex.noise(rng, c, amount)
	return w.mat(Tex.Hd.gritted(tex, grit) if grit != "" else tex)


func _glow(c: Color) -> ShaderMaterial:
	return w.mat(Tex.noise(rng, c, 0.0), Vector2.ONE, Color.WHITE, 1.0)


## The palette (30 Nov 2026): muted, worn materials (textures_hd.gd GRIT); the painters run in the same order with
## the same random numbers as before, only their colours changed.
func _materials() -> void:
	var G := func(tex: Texture2D, profile: String) -> Texture2D: return Tex.Hd.gritted(tex, profile)
	m["concrete"] = _noise(Color(0.38, 0.37, 0.36), 0.04, "wall")
	m["metal"] = _noise(Color(0.10, 0.10, 0.11), 0.03, "metal")
	m["rust"] = _noise(Color(0.30, 0.17, 0.11), 0.05, "metal")
	m["marking"] = _noise(Color(0.44, 0.44, 0.40), 0.08)
	m["lamp"] = _glow(WARM)
	m["beacon"] = _glow(Color(1.0, 0.12, 0.1))
	m["amber"] = _glow(Color(1.0, 0.65, 0.1))
	m["cyan"] = _glow(Color(0.2, 0.95, 1.0))
	m["bin"] = _noise(Color(0.15, 0.19, 0.16), 0.04, "plastic")
	m["bag"] = _noise(Color(0.05, 0.05, 0.06), 0.02)
	m["hydrant"] = _noise(Color(0.42, 0.14, 0.1), 0.04, "paint")
	m["dumpster"] = _noise(Color(0.17, 0.21, 0.18), 0.06, "metal")
	m["wood"] = w.mat(G.call(Tex.planks(rng, Color(0.34, 0.26, 0.18)), "wood"))
	m["unit"] = w.mat(G.call(Tex.panel(rng, Color(0.30, 0.30, 0.31), Color(0.2, 0.22, 0.26)), "metal"))
	m["door"] = w.mat(G.call(Tex.panel(rng, Color(0.20, 0.20, 0.21), Color(0.5, 0.42, 0.3)), "paint"))
	m["bridge"] = w.mat(w.wall_tex[1])
	m["lanterns"] = [_glow(Color(1.0, 0.3, 0.25)), _glow(Color(1.0, 0.75, 0.3)), _glow(Color(0.3, 0.9, 1.0))]
	m["shops"] = []
	for pair in [[Color(1.0, 0.84, 0.58), w.NEON[0]], [Color(0.8, 0.9, 1.0), w.NEON[2]],
			[Color(1.0, 0.78, 0.62), w.NEON[1]], [Color(0.86, 0.95, 0.86), w.NEON[0]], [Color(0.95, 0.95, 1.0), w.NEON[4]]]:
		var shop := Tex.shopfront(rng, pair[0], pair[1])
		m["shops"].append(w.mat(shop if shop.get_width() >= 512 else G.call(shop, "lamp")))
	m["awnings"] = []
	for pair in [[Color(0.4, 0.14, 0.12), Color(0.62, 0.6, 0.55)], [Color(0.14, 0.22, 0.27), Color(0.6, 0.62, 0.6)],
			[Color(0.45, 0.38, 0.18), Color(0.2, 0.18, 0.16)], [Color(0.24, 0.18, 0.22), Color(0.55, 0.52, 0.55)]]:
		m["awnings"].append(w.mat(G.call(Tex.awning(rng, pair[0], pair[1]), "cloth")))
	m["vending"] = [w.mat(Tex.vending(rng, w.NEON[1]), w.face_uv(1, 1)), w.mat(Tex.vending(rng, w.NEON[0]), w.face_uv(1, 1))]
	m["blades"] = []    # vertical neon signs and rooftop billboards
	for i in w.NEON.size():
		m["blades"].append(w.mat(w.sign_tex[i % w.sign_tex.size()], Vector2.ONE, w.NEON[i], 1.0))


## Adds an axis-aligned box to the batch for `material`.
## tile > 0 repeats the texture every `tile` metres; tile = 0 stretches one
## copy over each face. `turn` rotates the texture a quarter turn.
func _box(material: ShaderMaterial, pos: Vector3, size: Vector3, tile := 2.0, turn := false) -> void:
	if not batches.has(material):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[material] = fresh
	var st: SurfaceTool = batches[material]
	var half := size / 2.0
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var ua := 0          # which axes run across and up the face
			var va := 1
			if axis == 0:
				ua = 2
			elif axis == 1:
				va = 2
			# Keep textures the right way round when seen from outside.
			var mirror: bool = (axis == 2 and sgn < 0.0) or (axis == 0 and sgn > 0.0)
			var corners: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for c in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var p := pos + n * half[axis]
				p[ua] += c[0] * half[ua]
				p[va] += c[1] * half[va]
				corners.append(p)
				var u: float = (-c[0] if mirror else c[0]) * 0.5 + 0.5
				var v: float = 0.5 - c[1] * 0.5
				if tile > 0.0:
					u *= size[ua] / tile
					v *= size[va] / tile
				uvs.append(Vector2(v, u) if turn else Vector2(u, v))
			for t in [[0, 1, 2], [0, 2, 3]]:
				var order: Array = t
				# Front faces are clockwise seen from outside.
				if (corners[t[1]] - corners[t[0]]).cross(corners[t[2]] - corners[t[0]]).dot(n) > 0.0:
					order = [t[0], t[2], t[1]]
				for i in order:
					st.set_normal(n)
					st.set_uv(uvs[i])
					st.add_vertex(corners[i])


## A box sized as (along, height, depth) on a block side. `across` true means
## the side runs along X (so depth is Z); false means it runs along Z.
func _side_box(material: ShaderMaterial, pos: Vector3, along: float, height: float, depth: float, across: bool, tile := 2.0) -> void:
	_box(material, pos, Vector3(along, height, depth) if across else Vector3(depth, height, along), tile)


func _is_clear(pos: Vector3, radius: float) -> bool:
	for r in reserved:
		if Vector2(pos.x - r.x, pos.z - r.z).length() < radius:
			return false
	return true


## The four sides of a block: [across, sign] where the side sits at
## centre + sign * distance along Z (across = true) or X (across = false).
func _sides() -> Array:
	return [[true, -1.0], [true, 1.0], [false, -1.0], [false, 1.0]]


## World position of a point `along` a block side, `out` metres from the centre.
func _on_side(cx: float, cz: float, side: Array, along: float, out: float, y: float) -> Vector3:
	if side[0]:
		return Vector3(cx + along, y, cz + side[1] * out)
	return Vector3(cx + side[1] * out, y, cz + along)


# --- ground --------------------------------------------------------------------

func _kerbs_and_markings() -> void:
	for i in w.GRID:
		for j in w.GRID:
			var cx: float = w.block_centre(i)
			var cz: float = w.block_centre(j)
			for side in _sides():
				for s in 8:  # 2.5 m pieces so the kerb picks up nearby light
					_side_box(m["concrete"], _on_side(cx, cz, side, -8.75 + 2.5 * s, EDGE - 0.125, 0.07), 2.5, 0.14, 0.25, side[0])
	# Lane dashes and zebra crossings on every street, block by block.
	for k in w.GRID + 1:
		var line: float = w.street(k)
		for j in w.GRID:
			var c: float = w.block_centre(j)
			for d in [-6.0, -2.0, 2.0, 6.0]:
				_box(m["marking"], Vector3(line, 0.012, c + d), Vector3(0.15, 0.012, 1.6))
				_box(m["marking"], Vector3(c + d, 0.012, line), Vector3(1.6, 0.012, 0.15))
			for end in [-8.9, 8.9]:
				for stripe in [-3.0, -1.5, 0.0, 1.5, 3.0]:
					_box(m["marking"], Vector3(line + stripe, 0.012, c + end), Vector3(0.6, 0.012, 1.9))
					_box(m["marking"], Vector3(c + end, 0.012, line + stripe), Vector3(1.9, 0.012, 0.6))


func _street_lamps() -> void:
	for i in w.GRID:
		for j in w.GRID:
			var cx: float = w.block_centre(i)
			var cz: float = w.block_centre(j)
			for side in _sides():
				var along := rng.randf_range(-3.0, 3.0)
				var base := _on_side(cx, cz, side, along, EDGE - 0.4, 0.0)
				var tries := 0
				while not _is_clear(base, 2.2) and tries < 4:
					along += 3.0
					if along > 8.0:
						along -= 16.0
					base = _on_side(cx, cz, side, along, EDGE - 0.4, 0.0)
					tries += 1
				_box(m["metal"], base + Vector3(0, 2.25, 0), Vector3(0.12, 4.5, 0.12))
				_box(m["metal"], base + Vector3(0, 0.15, 0), Vector3(0.22, 0.3, 0.22))
				_side_box(m["metal"], _on_side(cx, cz, side, along, EDGE + 0.1, 4.45), 0.1, 0.08, 1.0, side[0])
				var head := _on_side(cx, cz, side, along, EDGE + 0.85, 4.38)
				_side_box(m["lamp"], head, 0.3, 0.08, 0.5, side[0])
				lamp_count += 1
				if lamp_count % 2 == 0:  # every other lamp casts light; the rest only glow
					w.add_light(head - Vector3(0, 0.4, 0), WARM, 0.55)


# --- buildings -----------------------------------------------------------------

func _facades() -> void:
	for t in w.towers:
		var x: float = t["x"]
		var z: float = t["z"]
		var tw: float = t["w"]
		var td: float = t["d"]
		var h: float = t["h"]
		# First-floor band and roof parapet.
		_box(m["concrete"], Vector3(x, 4.25, z), Vector3(tw + 0.2, 0.18, td + 0.2))
		_box(m["concrete"], Vector3(x, h + 0.05, z), Vector3(tw + 0.3, 0.3, td + 0.3))
		# The two faces that look onto streets.
		_face(t, true, x + float(t["a"]) * tw / 2.0, z, td, t["a"])
		_face(t, false, z + float(t["b"]) * td / 2.0, x, tw, t["b"])
		_roof(t)


## One street-facing wall. `on_x` true: the wall is at x = plane and runs along Z
## around `centre`; false: at z = plane, running along X. `out` is +1 or -1.
func _face(t: Dictionary, on_x: bool, plane: float, centre: float, width: float, out: float) -> void:
	var h: float = t["h"]
	var at := func(along: float, y: float, off: float) -> Vector3:
		if on_x:
			return Vector3(plane + out * off, y, centre + along)
		return Vector3(centre + along, y, plane + out * off)
	var sized := func(along: float, height: float, depth: float) -> Vector3:
		return Vector3(depth, height, along) if on_x else Vector3(along, height, depth)

	# Ground floor: a shop with an awning, or a plain door with a lamp.
	if rng.randf() < 0.55:
		var sw := minf(width - 1.2, rng.randf_range(3.0, 5.0))
		var along := rng.randf_range(-1.0, 1.0) * (width - sw - 0.6) / 2.0
		_box(m["shops"][rng.randi() % m["shops"].size()], at.call(along, 1.25, 0.05), sized.call(sw, 2.5, 0.1), 0.0)
		var awn: ShaderMaterial = m["awnings"][rng.randi() % m["awnings"].size()]
		for k in 4:   # a canopy falling away from the wall in four strips, a valance, and steel arms at the ends
			_box(awn, at.call(along, 2.84 - 0.065 * float(k), 0.16 + 0.25 * float(k)), sized.call(sw + 0.3, 0.05, 0.27), 1.0)
		_box(awn, at.call(along, 2.5, 1.04), sized.call(sw + 0.3, 0.26, 0.03), 1.0)
		for e in [-1.0, 1.0]:
			_box(m["unit"], at.call(along + e * (sw / 2.0 + 0.12), 2.7, 0.55), sized.call(0.04, 0.04, 1.0), 0.0)
			_box(awn, at.call(along + e * (sw / 2.0 + 0.15), 2.7, 0.55), sized.call(0.02, 0.22, 1.0), 1.0)
		t["gf_" + ("x" if on_x else "z")] = [along, sw]
	else:
		var along := rng.randf_range(-1.0, 1.0) * (width / 2.0 - 1.0)
		_box(m["door"], at.call(along, 1.05, 0.04), sized.call(1.0, 2.1, 0.08), 0.0)
		_box(m["lamp"], at.call(along, 2.35, 0.08), sized.call(0.3, 0.08, 0.14))
		t["gf_" + ("x" if on_x else "z")] = [along, 1.0]

	# Air-conditioning units on the lower floors, kept clear of the neon sign.
	var face_name := "x" if on_x else "z"
	for n in rng.randi_range(0, 3):
		var y := rng.randf_range(3.6, minf(h - 1.5, 16.0))
		var along := rng.randf_range(-1.0, 1.0) * (width / 2.0 - 0.8)
		if t["sign_face"] == face_name and absf(y - float(t["sign_y"])) < float(t["sign_h"]) / 2.0 + 0.6 \
				and absf(along) < float(t["sign_w"]) / 2.0 + 0.7:
			continue
		_box(m["unit"], at.call(along, y, 0.2), sized.call(0.9, 0.55, 0.4), 0.0)
	# A drainpipe or conduit near one edge.
	if rng.randf() < 0.45:
		var edge := (width / 2.0 - 0.45) * (1.0 if rng.randf() < 0.5 else -1.0)
		var run := minf(h, 22.0)
		_box(m["rust"] if rng.randf() < 0.5 else m["metal"], at.call(edge, run / 2.0, 0.07), sized.call(0.14, run, 0.14))
	# A vertical neon blade sign sticking out from the wall.
	if t["sign_face"] != face_name and rng.randf() < 0.3:
		var along := rng.randf_range(-1.0, 1.0) * (width / 2.0 - 1.0)
		var y := rng.randf_range(5.6, minf(h - 2.0, 10.0))
		var blade: ShaderMaterial = m["blades"][rng.randi() % m["blades"].size()]
		_box(blade, at.call(along, y, 0.55), sized.call(0.18, 3.6, 0.9), 0.0, true)
		_box(m["metal"], at.call(along, y + 1.9, 0.5), sized.call(0.1, 0.08, 1.0))


func _roof(t: Dictionary) -> void:
	var x: float = t["x"]
	var z: float = t["z"]
	var h: float = t["h"]
	_roof_edge(t)
	if rng.randf() < 0.4:   # antenna mast with a warning beacon
		var mast := rng.randf_range(4.0, 8.0)
		var p := Vector3(x + rng.randf_range(-2.0, 2.0), h, z + rng.randf_range(-2.0, 2.0))
		_box(m["metal"], p + Vector3(0, mast / 2.0, 0), Vector3(0.1, mast, 0.1))
		_box(m["beacon"], p + Vector3(0, mast + 0.1, 0), Vector3(0.24, 0.24, 0.24))
	if rng.randf() < 0.35:  # the stair hut (roof pass, 1 Dec 2026: it was a black cube): slab, door, caged lamp
		var hc := Vector3(x - float(t["a"]) * 1.5, h + 0.2, z - float(t["b"]) * 1.5)
		_box(m["concrete"], hc + Vector3(0, 1.1, 0), Vector3(2.2, 2.2, 2.2))
		_box(m["concrete"], hc + Vector3(0, 2.27, 0), Vector3(2.6, 0.14, 2.6))
		_box(m["door"], hc + Vector3(float(t["a"]) * 1.12, 1.0, 0), Vector3(0.06, 2.0, 0.9), 0.0)
		_box(m["lamp"], hc + Vector3(float(t["a"]) * 1.16, 2.1, 0), Vector3(0.1, 0.1, 0.24))
	if h < 30.0 and rng.randf() < 0.18:  # rooftop billboard facing the street
		var board: ShaderMaterial = m["blades"][rng.randi() % m["blades"].size()]
		var bx: float = x + float(t["a"]) * (float(t["w"]) / 2.0 - 0.2)
		_box(board, Vector3(bx, h + 2.3, z), Vector3(0.2, 2.4, 5.6), 0.0)
		for s in [-2.0, 2.0]:
			_box(m["metal"], Vector3(bx - float(t["a"]) * 0.2, h + 0.6, z + s), Vector3(0.12, 1.2, 0.12))


## The roof pass (1 Dec 2026): a parapet with coping round the ward's roof slab (it ended in a bare edge), and a row
## of condensers on a rail along the back. A hash of the tower picks the row's side; no random numbers.
func _roof_edge(t: Dictionary) -> void:
	var x: float = t["x"]
	var z: float = t["z"]
	var h: float = t["h"] + 0.2
	var tw: float = t["w"]
	var td: float = t["d"]
	for s in [-1.0, 1.0]:
		_box(m["concrete"], Vector3(x + s * (tw / 2.0 - 0.1), h + 0.35, z), Vector3(0.24, 0.7, td))
		_box(m["concrete"], Vector3(x, h + 0.35, z + s * (td / 2.0 - 0.1)), Vector3(tw - 0.44, 0.7, 0.24))
		_box(m["concrete"], Vector3(x + s * (tw / 2.0 - 0.08), h + 0.74, z), Vector3(0.38, 0.08, td + 0.1))
		_box(m["concrete"], Vector3(x, h + 0.74, z + s * (td / 2.0 - 0.08)), Vector3(tw - 0.6, 0.08, 0.38))
	var hv := absi(hash(Vector2i(roundi(x * 4.0), roundi(z * 4.0))))
	# Along the edge away from the stair hut (which stands toward -a, -b), from the middle toward -a: clear of the
	# billboard on the +a edge.
	var a: float = -float(t["a"])
	var b: float = float(t["b"])
	var n := 2 + hv % 3
	for i in n:
		var p := Vector3(x + a * (0.2 + float(i) * 1.05), h, z + b * (td / 2.0 - 0.6))
		if absf(p.x - x) > tw / 2.0 - 0.8:
			continue
		_box(m["unit"], p + Vector3(0, 0.4, 0), Vector3(0.85, 0.66, 0.4), 0.0)
		_box(m["metal"], p + Vector3(0, 0.03, 0), Vector3(0.95, 0.06, 0.5))


# --- pavement ------------------------------------------------------------------

func _furniture() -> void:
	for i in w.GRID:
		for j in w.GRID:
			var cx: float = w.block_centre(i)
			var cz: float = w.block_centre(j)
			for side in _sides():
				for slot in [-5.5, 0.0, 5.5]:
					if rng.randf() > 0.65:
						continue
					var along: float = slot + rng.randf_range(-1.2, 1.2)
					var p := _on_side(cx, cz, side, along, WALL + 0.42, 0.0)
					if _is_clear(p, 2.6):
						_item(p, side)
						gf_props.append(p)
				# Bollards at both ends of the kerb.
				for end in [-9.4, 9.4]:
					var b := _on_side(cx, cz, side, end, EDGE - 0.45, 0.0)
					_box(m["metal"], b + Vector3(0, 0.4, 0), Vector3(0.16, 0.8, 0.16))
					_box(m["amber"], b + Vector3(0, 0.83, 0), Vector3(0.18, 0.06, 0.18))


func _item(p: Vector3, side: Array) -> void:
	var across: bool = side[0]
	var inward := Vector3(0, 0, -side[1]) if across else Vector3(-side[1], 0, 0)  # toward the wall
	match rng.randi() % 7:
		0:  # litter bin
			_box(m["bin"], p + Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 0.5))
			_box(m["metal"], p + Vector3(0, 0.93, 0), Vector3(0.56, 0.06, 0.56))
		1:  # stacked crates
			for n in rng.randi_range(1, 3):
				_box(m["wood"], p + Vector3(rng.randf_range(-0.06, 0.06), 0.28 + 0.56 * n, rng.randf_range(-0.06, 0.06)), Vector3(0.6, 0.56, 0.6), 0.6)
			_box(m["wood"], p + Vector3(0, 0.28, 0), Vector3(0.62, 0.56, 0.62), 0.6)
		2:  # vending machine (solid): one of the user's models (vending.gd), back to the wall
			rng.randi()                     # (the old box's skin: drawn so nothing reshuffles)
			Vend.node(w, w, p, -inward, 1.6)
		3:  # bench against the wall
			benches.append([p, inward])
			_side_box(m["wood"], p + Vector3(0, 0.45, 0), 1.6, 0.08, 0.45, across, 0.8)
			_side_box(m["wood"], p + inward * 0.2 + Vector3(0, 0.75, 0), 1.6, 0.5, 0.06, across, 0.8)
			for e in [-0.7, 0.7]:
				var leg := p + (Vector3(e, 0.22, 0) if across else Vector3(0, 0.22, e))
				_side_box(m["metal"], leg, 0.08, 0.44, 0.4, across)
		4:  # rubbish bags
			for n in rng.randi_range(2, 4):
				_box(m["bag"], p + Vector3(rng.randf_range(-0.5, 0.5), 0.18, rng.randf_range(-0.15, 0.15)),
					Vector3(rng.randf_range(0.35, 0.55), 0.36, rng.randf_range(0.35, 0.5)))
		5:  # hydrant
			_box(m["hydrant"], p + Vector3(0, 0.3, 0), Vector3(0.22, 0.6, 0.22))
			_box(m["hydrant"], p + Vector3(0, 0.62, 0), Vector3(0.3, 0.08, 0.3))
		6:  # dead public terminal
			_side_box(m["unit"], p + Vector3(0, 0.65, 0), 0.5, 1.3, 0.4, across, 0.0)


# --- above the street ----------------------------------------------------------

func _overhead() -> void:
	var span: float = w.STREET + w.INSET * 2.0
	# Strings of lanterns across the inner streets.
	for n in 12:
		var k := rng.randi_range(1, w.GRID - 1)
		var along: float = w.block_centre(rng.randi_range(0, w.GRID - 1)) + rng.randf_range(-7.0, 7.0)
		var y := rng.randf_range(5.0, 6.4)
		var lantern: ShaderMaterial = m["lanterns"][rng.randi() % 3]
		var north_south := rng.randf() < 0.5
		for s in 7:
			var off := -span / 2.0 + span * (float(s) + 0.5) / 7.0
			var sag := 0.25 * (1.0 - absf(off) / (span / 2.0))
			if north_south:
				_box(lantern, Vector3(w.street(k) + off, y - 0.25 - sag, along), Vector3(0.26, 0.32, 0.26))
			else:
				_box(lantern, Vector3(along, y - 0.25 - sag, w.street(k) + off), Vector3(0.26, 0.32, 0.26))
		if north_south:
			_box(m["metal"], Vector3(w.street(k), y, along), Vector3(span, 0.04, 0.04))
		else:
			_box(m["metal"], Vector3(along, y, w.street(k)), Vector3(0.04, 0.04, span))

	# Enclosed footbridges between towers tall enough to carry them.
	var built := 0
	var tries := 0
	while built < 5 and tries < 80:
		tries += 1
		var k := rng.randi_range(1, w.GRID - 1)
		var along: float = w.block_centre(rng.randi_range(0, w.GRID - 1)) + (4.25 if rng.randf() < 0.5 else -4.25)
		var north_south := rng.randf() < 0.5
		var y := rng.randf_range(9.5, 13.0)
		var a := Vector3(w.street(k) - 7.0, 0, along) if north_south else Vector3(along, 0, w.street(k) - 7.0)
		var b := Vector3(w.street(k) + 7.0, 0, along) if north_south else Vector3(along, 0, w.street(k) + 7.0)
		if _height_at(a) < y + 2.0 or _height_at(b) < y + 2.0:
			continue
		var centre := Vector3(w.street(k), y, along) if north_south else Vector3(along, y, w.street(k))
		for piece in 4:  # in pieces so it picks up light along its length
			var off := -span / 2.0 + span * (float(piece) + 0.5) / 4.0
			var size := Vector3(span / 4.0, 2.6, 3.0) if north_south else Vector3(3.0, 2.6, span / 4.0)
			_box(m["bridge"], centre + (Vector3(off, 0, 0) if north_south else Vector3(0, 0, off)), size, 5.0)
		_box(m["cyan"], centre - Vector3(0, 1.33, 0), Vector3(span, 0.05, 0.2) if north_south else Vector3(0.2, 0.05, span))
		built += 1


## Height of the tower standing over a point, or 0 if there is none.
func _height_at(p: Vector3) -> float:
	for t in w.towers:
		if absf(p.x - float(t["x"])) < float(t["w"]) / 2.0 and absf(p.z - float(t["z"])) < float(t["d"]) / 2.0:
			return t["h"]
	return 0.0


# --- back alleys ---------------------------------------------------------------

func _alleys() -> void:
	# Where the four towers of a block leave a gap in the middle, fill it with junk.
	for i in w.GRID:
		for j in w.GRID:
			var cx: float = w.block_centre(i)
			var cz: float = w.block_centre(j)
			var gap_x := INF
			var gap_z := INF
			for t in w.towers:
				if absf(float(t["x"]) - cx) < EDGE and absf(float(t["z"]) - cz) < EDGE:
					gap_x = minf(gap_x, WALL - float(t["w"]))
					gap_z = minf(gap_z, WALL - float(t["d"]))
			if gap_x < 0.5 or gap_z < 0.5:
				continue
			_box(m["dumpster"], Vector3(cx, 0.6, cz), Vector3(minf(1.7, gap_x * 2.0 - 0.3), 1.2, minf(0.9, gap_z * 2.0 - 0.3)))
			_box(m["metal"], Vector3(cx, 1.23, cz), Vector3(minf(1.76, gap_x * 2.0 - 0.24), 0.06, minf(0.96, gap_z * 2.0 - 0.24)))
			_box(m["wood"], Vector3(cx + gap_x * 0.5, 0.25, cz + gap_z + 1.2), Vector3(0.5, 0.5, 0.5), 0.5)
			_box(m["bag"], Vector3(cx - gap_x * 0.4, 0.18, cz - gap_z - 1.0), Vector3(0.5, 0.36, 0.45))


# --- apartment -----------------------------------------------------------------
