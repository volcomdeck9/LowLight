extends RefCounted
## The tackle kiosks ("SALTLINE TACKLE"): a corrugated shack on the waterfront that sells rods and bait and buys the
## catch (the menu is fishing_ui.gd's; the stock is fish_data.gd's). One per entry in `SITES`.
##
## Placed after the world is built, like the cigarette machines: from each site's anchor the shore is found by
## walking toward the water (fishing.gd `shore_edge`), then a fixed list of spots along it is tried in order and the
## kiosk goes on the first that is level and clear (a physics overlap test). No random numbers are drawn from
## anyone's generator, the island's batches are not touched, and a site with no clear spot simply has no kiosk.
## Each kiosk is one mesh per material (own materials, lit once from the island's light pool with its own lamp
## added) and one StaticBody3D, which is the thing the player uses (tip "tackle").
## `SHORES` are more places on the water that fishing.gd plants hotspots off; they get no kiosk.

const Plan := preload("res://scripts/expansion/plan.gd")
const FishMesh := preload("res://scripts/fish_mesh.gd")
const SHOP := "SALTLINE TACKLE"
const SIZE := Vector3(2.4, 2.3, 1.4)       # the shack: wide, high, deep
## A site: `at` (a point on land near the water) and `dir` (level, toward the water); or `kiln` (local u, v) and
## `kdir` (local direction), turned onto Kiln's grid.
const SITES := [
	{"name": "WEST DOCKS", "at": Vector3(-190.0, 0.0, 14.0), "dir": Vector3(-1, 0, 0)},
	{"name": "SALTFLATS EAST QUAY", "at": Vector3(1012.0, 0.0, 46.0), "dir": Vector3(1, 0, 0)},
	{"name": "KILN EAST QUAY", "kiln": Vector2(274.0, 24.0), "kdir": Vector2(1, 0)},
	{"name": "SOUTH DOCKS", "at": Vector3(-126.0, 0.0, 160.0), "dir": Vector3(0, 0, 1)},
	{"name": "HEIGHTS VILLAGE", "at": Vector3(-306.0, 5.0, -236.0), "dir": Vector3(1, 0, 0)},
]
const SHORES := [
	{"name": "NORTH DOCKS", "at": Vector3(-70.0, 0.0, -160.0), "dir": Vector3(0, 0, -1)},
	{"name": "SALTFLATS WEST", "at": Vector3(430.0, 0.0, 10.0), "dir": Vector3(-1, 0, 0)},
	{"name": "SALTFLATS QUAY SOUTH", "at": Vector3(1012.0, 0.0, -130.0), "dir": Vector3(1, 0, 0)},
	{"name": "KILN WEST SHORE", "kiln": Vector2(-236.0, 0.0), "kdir": Vector2(-1, 0)},
	{"name": "RESERVOIR", "at": Vector3(-646.0, 34.0, -112.0), "dir": Vector3(1, 0, 0)},
]
const ALONG := [0.0, 4.0, -4.0, 8.0, -8.0, 13.0, -13.0, 19.0, -19.0, 26.0, -26.0]
const SETBACK := [1.7, 2.4, 3.2, 4.2, 8.4, 8.0]   # the last two: on a waterfront street's pavement (round 2)

var w
var fishing
var placed: Array[Node3D] = []
var fronts := {}        # kiosk position -> the way its counter faces
var names := {}         # kiosk position -> site name
var _sign: ImageTexture


func anchor(site: Dictionary) -> Vector3:
	if site.has("kiln"):
		return Plan.kiln_world(site["kiln"].x, site["kiln"].y, 0.0)
	return site["at"]


func facing(site: Dictionary) -> Vector3:
	if site.has("kiln"):
		var a := Plan.kiln_world(site["kiln"].x, site["kiln"].y, 0.0)
		var b := Plan.kiln_world(site["kiln"].x + site["kdir"].x, site["kiln"].y + site["kdir"].y, 0.0)
		return (b - a).normalized()
	return site["dir"]


func front_of(at: Vector3) -> Vector3:
	return fronts.get(at, Vector3.FORWARD)


func place(world, fish) -> void:
	w = world
	fishing = fish
	for site: Dictionary in SITES:
		_site(site)


func _site(site: Dictionary) -> void:
	var from := anchor(site)
	var d := facing(site)
	var side := Vector3(-d.z, 0.0, d.x)
	for along: float in ALONG:
		var a := from + side * along
		var edge: Vector3 = fishing.shore_edge(a, d, 30.0)
		if edge == Vector3.INF:
			continue
		for back: float in SETBACK:
			var c := edge - d * (back + SIZE.z * 0.5)
			var g: float = w.ground_at(Vector3(c.x, from.y + 0.6, c.z))
			if is_nan(g):
				continue
			var level := true
			for probe in [side * 1.1, -side * 1.1, -d * 1.6]:
				var q: Vector3 = c + probe
				var gq: float = w.ground_at(Vector3(q.x, g + 0.6, q.z))
				if is_nan(gq) or absf(gq - g) > 0.14:
					level = false
			if not level:
				continue
			var yaw := atan2(-d.x, -d.z)    # the counter looks inland
			if _in_street(c, d):
				continue
			if _clear(Vector3(c.x, g, c.z), yaw, d):
				_build(Vector3(c.x, g, c.z), yaw, -d, str(site["name"]))
				return
			# On a waterfront street's narrow pavement (road audit round 2) the counter may face the street and the sea.
			if back > 5.0 and _clear(Vector3(c.x, g, c.z), yaw + PI, -d):
				_build(Vector3(c.x, g, c.z), yaw + PI, d, str(site["name"]))
				return


## True if the shack would stand in a city street's carriageway (past a block's kerb, 10.1 m from its centre, or a
## stepped-back side's own kerb): on the
## city's narrow waterfront lanes it blocked the lane (the road audit, 2 Dec 2026), so it goes back onto the pavement.
func _in_street(c: Vector3, d: Vector3) -> bool:
	var cell: Vector2i = w.cell_at(c)
	if w.island == null or not w.island.land.has(cell):
		return false
	var half := (d.abs() * SIZE.z + Vector3(d.z, 0.0, d.x).abs() * SIZE.x) * 0.5
	if absf(c.x - w.block_centre(cell.x)) + half.x > 10.1 or absf(c.z - w.block_centre(cell.y)) + half.z > 10.1:
		return true
	# A stepped-back side (a boulevard, a frontage lane, the waterfront since round 2) has its kerb nearer the block.
	var blvd = w.island.get("blvd")
	if blvd != null:
		for m in blvd.maps.get(cell, []):
			var ax: int = m[0]
			var kerb: float = float(m[1]) - float(m[2]) * blvd.kerb_of(m)
			var near: float = c[ax] + float(m[2]) * half[ax]       # the shack's side toward that street
			if (near - kerb) * float(m[2]) > 0.0:
				return true
	return false


## Room for the shack and for someone to stand at its counter.
func _clear(foot: Vector3, yaw: float, d: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	for spec in [[Vector3.ZERO, SIZE + Vector3(1.6, -0.3, 0.5)], [-d * 1.6, Vector3(2.0, 1.6, 1.6)]]:
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(Vector3.UP, yaw), foot + spec[0] + Vector3(0, SIZE.y * 0.5 + 0.2, 0))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true


# --- building ---------------------------------------------------------------------------------

var _tools := {}      # material key -> SurfaceTool, while one kiosk is being built


func _b(key: String, c: Vector3, s: Vector3, tilt := 0.0, tile := 1.2, yaw := 0.0) -> void:
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	var st: SurfaceTool = _tools[key]
	var h := s * 0.5
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	# Each face: its normal, and the two axes across it with their lengths.
	for f in [[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
			[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
			[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]:
		var n: Vector3 = f[0]
		var ax: Vector3 = f[1]
		var ay: Vector3 = f[2]
		var hu := absf(ax.dot(h))
		var hv := absf(ay.dot(h))
		var mid := n * absf(n.dot(h))
		var uv_w := maxf(1.0, roundf(hu * 2.0 / tile)) if tile > 0.0 else 1.0
		var uv_h := maxf(1.0, roundf(hv * 2.0 / tile)) if tile > 0.0 else 1.0
		var corners := [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
		for i in [0, 2, 1, 0, 3, 2]:
			var k: Array = corners[i]
			st.set_normal(turn * n)
			st.set_uv(Vector2((k[0] * 0.5 + 0.5) * uv_w, (0.5 - k[1] * 0.5) * uv_h))
			st.add_vertex(c + turn * (mid + ax * hu * k[0] + ay * hv * k[1]))


## A texture, tint and glow for a kiosk material: borrowed from the island's and the stall kit's, so the shack
## wears the same worn surfaces as the street.
func _look(key: String) -> Array:
	var defs: Dictionary = w.island.defs
	var pick := {
		"conc": ["concrete"], "sheet": ["fl_corrugated", "kn_corrugated", "metal"], "rust": ["rust", "metal"],
		"wood": ["stall_wood", "rust"], "tarp": ["stall_tarp1", "stall_tarp0", "rust"], "panel": ["stall_kiosk1", "metal"],
		"crate": ["stall_crate1", "metal"], "foam": ["stall_crate3", "concrete"], "metal": ["metal"],
		"script": ["sign2", "sign0"], "tube": ["tube_white", "lamp"],
	}
	for name: String in pick.get(key, ["metal"]):
		if defs.has(name):
			var d: Dictionary = defs[name]
			return [d["tex"], d["tint"], d["emission"]]
	return [w.sign_tex[0], Color.WHITE, 0.0]


## The kiosk's own sign: a worn lightbox with a fish and a hook on it. No letters.
func _sign_tex() -> ImageTexture:
	if _sign != null:
		return _sign
	var size := Vector2i(256, 96)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var fish := FishMesh.outline("rustscale")
	var poly := PackedVector2Array()
	for p in fish:
		poly.append(Vector2(52.0 + p.x * 150.0, 48.0 + p.y * 150.0))
	for y in size.y:
		for x in size.x:
			var edge := mini(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y))
			var n := FishMesh._noise(x * 0.06, y * 0.09, 77)
			var c := Color(0.86, 0.74, 0.5) * (0.62 + 0.3 * n)    # a tired warm diffuser
			var lit := true
			if absf(float(y) - 30.0) < 2.0 or absf(float(y) - 66.0) < 2.0:
				c = c * 1.12   # the tubes behind it
			if edge < 6:
				c = Color(0.13, 0.13, 0.14) * (0.8 + 0.4 * n)
				lit = false
			elif Geometry2D.is_point_in_polygon(Vector2(x, y), poly):
				c = Color(0.1, 0.13, 0.14)
				lit = false
				if Vector2(x - 66, y - 44).length() < 3.0:
					c = Color(0.86, 0.74, 0.5) * 0.8
					lit = true
			else:
				# The hook and its line, right of the fish.
				var hx := float(x) - 222.0
				var hy := float(y) - 56.0
				var ring := absf(Vector2(hx, hy).length() - 11.0) < 1.8 and (hy > -2.0 or hx > 0.0)
				var shank := absf(hx - 11.0) < 1.8 and y > 12 and y < 56
				if ring or shank:
					c = Color(0.1, 0.13, 0.14)
					lit = false
				elif FishMesh._noise(x * 0.5, y * 0.2, 5) > 0.83:
					c = c * 0.6     # rain runs and fly specks
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0 if lit else 1.0))
	img.generate_mipmaps()
	_sign = ImageTexture.create_from_image(img)
	return _sign


func _build(foot: Vector3, yaw: float, front: Vector3, site: String) -> void:
	_tools = {}
	var W := SIZE.x
	var H := SIZE.y
	var D := SIZE.z
	_b("conc", Vector3(0, 0.06, 0.1), Vector3(W + 0.3, 0.12, D + 0.5))
	_b("sheet", Vector3(0, 1.2, -D * 0.5 + 0.04), Vector3(W, 2.16, 0.08))
	for sx in [-1.0, 1.0]:
		_b("sheet", Vector3(sx * (W * 0.5 - 0.04), 1.2, 0.0), Vector3(0.08, 2.16, D - 0.08))
		_b("rust", Vector3(sx * (W * 0.5 - 0.04), 1.2, D * 0.5), Vector3(0.1, 2.3, 0.1), 0.0, 0.0)      # corner posts
		_b("rust", Vector3(sx * (W * 0.5 + 0.1), 1.06, 1.42), Vector3(0.05, 2.0, 0.05), 0.0, 0.0)       # awning poles
	_b("panel", Vector3(0, 0.52, D * 0.5 - 0.05), Vector3(W - 0.16, 0.82, 0.1))
	_b("wood", Vector3(0, 0.96, D * 0.5 - 0.02), Vector3(W + 0.04, 0.06, 0.4))
	_b("rust", Vector3(0, H + 0.02, 0.05), Vector3(W + 0.3, 0.08, D + 0.3))
	_b("tarp", Vector3(0, 2.14, 1.02), Vector3(W + 0.3, 0.04, 0.95), 0.27)
	_b("script", Vector3(0, 2.07, D * 0.5 + 0.04), Vector3(W - 0.2, 0.2, 0.05), 0.0, 0.0)
	# The sign on the roof, on two stub posts.
	_b("sign", Vector3(0, H + 0.52, 0.5), Vector3(1.9, 0.7, 0.12), 0.0, 0.0)
	_b("rust", Vector3(0, H + 0.52, 0.42), Vector3(2.0, 0.8, 0.06), 0.0, 0.0)
	for sx in [-0.7, 0.7]:
		_b("rust", Vector3(sx, H + 0.1, 0.44), Vector3(0.06, 0.2, 0.06), 0.0, 0.0)
	# Inside: shelves of tubs and reels, the strip light.
	for sy in [1.35, 1.75]:
		_b("wood", Vector3(0, sy, -D * 0.5 + 0.2), Vector3(W - 0.3, 0.04, 0.26))
		for i in 6:
			var kind: String = ["crate", "foam", "rust", "crate", "metal", "foam"][(i + int(sy * 4.0)) % 6]
			_b(kind, Vector3(-0.85 + 0.34 * i, sy + 0.1 + 0.02 * (i % 2), -D * 0.5 + 0.2), Vector3(0.2 + 0.04 * (i % 3), 0.16 + 0.04 * (i % 2), 0.18), 0.0, 0.0)
	_b("tube", Vector3(0, H - 0.12, 0.2), Vector3(1.3, 0.05, 0.08), 0.0, 0.0)
	_b("metal", Vector3(0, H - 0.07, 0.2), Vector3(1.4, 0.05, 0.14), 0.0, 0.0)
	# Outside: a rack of rods leaning on the right wall, a foam cooler and a bucket on the left.
	for i in 4:
		_b("rust" if i % 2 == 0 else "metal", Vector3(W * 0.5 + 0.12 + 0.07 * i, 1.05, -0.2 + 0.13 * i), Vector3(0.025, 2.1, 0.025), 0.12 - 0.02 * i, 0.0)
	_b("metal", Vector3(W * 0.5 + 0.22, 1.5, 0.0), Vector3(0.34, 0.03, 0.6), 0.0, 0.0)
	_b("foam", Vector3(-W * 0.5 - 0.42, 0.34, 0.25), Vector3(0.62, 0.44, 0.42), 0.0, 0.0)
	_b("crate", Vector3(-W * 0.5 - 0.42, 0.59, 0.25), Vector3(0.66, 0.07, 0.46), 0.0, 0.0)
	_b("metal", Vector3(-W * 0.5 - 0.36, 0.28, 0.82), Vector3(0.3, 0.32, 0.3), 0.0, 0.0, 0.4)
	# A line of the day's catch drying under the awning.
	_b("metal", Vector3(0, 1.93, 1.36), Vector3(W + 0.2, 0.012, 0.012), 0.0, 0.0)

	var node := StaticBody3D.new()
	node.name = "Tackle"
	w.add_child(node)
	node.global_transform = Transform3D(Basis(Vector3.UP, yaw), foot)
	var mats: Array = []
	for key: String in _tools:
		var st: SurfaceTool = _tools[key]
		var look := [_sign_tex(), Color.WHITE, 0.0] if key == "sign" else _look(key)
		var m: ShaderMaterial = w.mat(look[0], Vector2.ONE, look[1], look[2])
		mats.append(m)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		node.add_child(mi)
	for i in 4:
		var id: String = ["sprat", "mackerel", "rustscale", "sprat"][i]
		var f := MeshInstance3D.new()
		f.mesh = FishMesh.mesh(id)
		var fm: ShaderMaterial = w.mat(FishMesh.skin(id))
		mats.append(fm)
		f.material_override = fm
		var len: float = [0.2, 0.3, 0.36, 0.17][i]
		f.transform = Transform3D(Basis(Vector3(0, 0, 1), -PI / 2.0).scaled(Vector3.ONE * len), Vector3(-0.8 + 0.5 * i, 1.92 - len * 0.5, 1.36))
		node.add_child(f)
	_tools = {}
	for spec in [[Vector3(0, H * 0.5, 0), SIZE], [Vector3(-W * 0.5 - 0.42, 0.32, 0.25), Vector3(0.66, 0.64, 0.46)]]:
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = spec[0]
		node.add_child(cs)
	# Its lamp joins the island's pool (the per-pixel lights find it there), then its materials take the nearest.
	var lamp: Vector3 = node.global_transform * Vector3(0, H - 0.2, 0.7)
	w.island._light(lamp, Color(1.0, 0.86, 0.62), 0.8)
	w.island._light_materials(mats, foot, 34.0, w.MAX_LIGHTS)
	node.set_meta("tip", "tackle")
	node.set_meta("prompt", func() -> String: return "E: %s" % SHOP.capitalize())
	node.set_meta("action", func() -> void:
		if fishing.ui != null:
			fishing.ui.open_menu())
	node.set_meta("gesture", "interact")
	placed.append(node)
	fronts[node.global_position] = front
	names[node.global_position] = site
