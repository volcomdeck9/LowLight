extends Node3D
## Street name plates and door numbers (2 Dec 2026, "feels real"), read from streets.gd:
## - at street crossings (any two named lines that cross at the same level: the city's lattice and the Crown deck, the
##   avenues, Kiln's ground and deck streets, the Saltflats' roads), a thin pole in one corner (picked by a hash) with
##   two enamel lightbox plates, each along its own street, the name in capitals over a line of invented script;
## - beside every ground-floor door bay groundfloor.gd records (`gf.bays`, the ward's "gf_ward_bays"): a small number
##   plate, the bay's number on the street it fronts (streets.gd `number_at`). Bays a home's door took get none (the
##   home's door carries its own, homes.gd `_build_door`).
## Hashes only, no random numbers; nothing solid. Built once the world's collision is in the physics space (each pole
## spot is proven clear and floored by the physics world) and the homes' doors are in. Own batches per AREA square and
## atlas, own materials (ps1.gdshader) lit from the island's pool.

const Paint := preload("res://scripts/sign_paint.gd")
const Doors := preload("res://scripts/doors.gd")

const AREA := 128.0
const CELL := Vector2i(256, 32)        # one name in the atlas
const PER_ATLAS := 32                  # 2 x 16 cells in 512 x 512
const NUM_CELL := Vector2i(64, 32)
const NUMS := 128                      # numbers per number atlas (8 x 16)
const POLE_H := 2.95
const PLATE := Vector2(1.5, 0.3)
const DOOR_KINDS := ["glass", "lobby", "dark", "stair"]
## Plate colours by the street's flavour: [ground, legend]. Grounded: dark enamel, the legend lit.
const LOOKS := {
	"city": [Color(0.13, 0.16, 0.2), Color(0.88, 0.9, 0.88)],
	"kiln": [Color(0.16, 0.12, 0.1), Color(1.0, 0.72, 0.36)],
	"deck": [Color(0.12, 0.16, 0.18), Color(0.82, 0.95, 0.97)],
	"flats": [Color(0.17, 0.16, 0.12), Color(0.96, 0.84, 0.36)],
}

var w
var streets
var poles: Array = []          # [Vector3 foot, line key a, line key b]
var numbers := 0
var done := false              # set once the poles are placed (or none will be): the street people wait for it
var _cells := {}               # "look|name" -> [atlas index, cell]
var _atlases: Array = []       # [Image, look]
var _num_atlas: Array = []     # Image per NUMS numbers
var _batches := {}             # "kind|area|atlas" -> {"st", "centre", "tex"}
var _steel_tex: Texture2D


func build(world) -> void:
	w = world
	streets = w.get("streets")
	if streets == null or OS.get_environment("LOWLIGHT_PLATES") == "off":
		done = true
		return
	name = "Plates"
	# Wait for the physics world to hold the city, and for the homes' doors (they take bays first).
	for i in 3:
		await get_tree().physics_frame
	var housing: Node = w.get_node_or_null("Housing")
	var waited := 0
	while housing != null and housing.get("garages") == null and waited < 600:
		await get_tree().physics_frame
		waited += 1
	_steel_tex = Doors.steel()
	_corners(housing)
	_door_numbers(housing)
	_commit()
	done = true
	if OS.get_environment("LOWLIGHT_PLATES_STATS") != "":
		print("PLATES: %d poles, %d number plates, %d names in %d atlases" % [poles.size(), numbers, _cells.size(), _atlases.size()])


# --- corner poles --------------------------------------------------------------------------------------------------

func _corners(housing) -> void:
	var segs: Array = streets.segs
	var seen := {}
	var keys: Array = streets.grid.keys()
	keys.sort()
	for gk in keys:
		var list: Array = streets.grid[gk]
		for ia in list.size():
			for ib in range(ia + 1, list.size()):
				var sa: Array = segs[list[ia]]
				var sb: Array = segs[list[ib]]
				if sa[2] == sb[2] or str(sa[2]).begins_with("hw:") or str(sb[2]).begins_with("hw:"):
					continue
				var ya: float = sa[3]
				var yb: float = sb[3]
				if is_nan(ya) != is_nan(yb) or (not is_nan(ya) and absf(ya - yb) > 1.0):
					continue
				var x: Variant = Geometry2D.segment_intersects_segment(sa[0], sa[1], sb[0], sb[1])
				if x == null:
					continue
				var c: Vector2 = x
				if Vector2i(floori(c.x / streets.CELL), floori(c.y / streets.CELL)) != gk:
					continue          # counted in its own grid cell only
				var pair := "%s|%s" % [sa[2], sb[2]] if str(sa[2]) < str(sb[2]) else "%s|%s" % [sb[2], sa[2]]
				var near := false
				for q: Vector2 in seen.get(pair, []):
					if q.distance_to(c) < 20.0:
						near = true
				if near:
					continue
				if not seen.has(pair):
					seen[pair] = []
				seen[pair].append(c)
				_pole(c, sa, sb, 0.0 if is_nan(ya) else ya, housing)


## A pole in one corner of the crossing at c of segments sa and sb: beside both carriageways, the corner picked by a
## hash and the others tried in turn; the spot must be floored at the street's level and clear of anything solid.
func _pole(c: Vector2, sa: Array, sb: Array, level: float, housing) -> void:
	var da: Vector2 = (sa[1] - sa[0]).normalized()
	var db: Vector2 = (sb[1] - sb[0]).normalized()
	var na := Vector2(-da.y, da.x)
	var nb := Vector2(-db.y, db.x)
	var det := na.x * nb.y - na.y * nb.x
	if absf(det) < 0.3:
		return                    # a glancing crossing: no clear corner
	var h := absi(hash(Vector2i(roundi(c.x * 10.0), roundi(c.y * 10.0))))
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		var s: Vector2 = corners[(h + i) % 4]
		# Solve x . na = s.x (half a + 0.8), x . nb = s.y (half b + 0.8).
		var ra := s.x * (float(sa[4]) + 0.8)
		var rb := s.y * (float(sb[4]) + 0.8)
		var off := Vector2((ra * nb.y - na.y * rb) / det, (na.x * rb - ra * nb.x) / det)
		var p := c + off
		var foot := _floor(Vector3(p.x, level, p.y))
		if is_nan(foot.y):
			continue
		if housing != null and _near_door(housing, foot):
			continue
		if _past_kerb(foot):
			continue
		_add_pole(foot, da, db, str(sa[2]), str(sb[2]), s)
		poles.append([foot, sa[2], sb[2]])
		return


## The floor under p near its level, if the pole has room there: NAN y otherwise.
func _floor(p: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), p + Vector3(0, -1.2, 0))
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.85 or absf(hit.position.y - p.y) > 0.6:
		return Vector3(p.x, NAN, p.z)
	var foot: Vector3 = hit.position
	var shape := SphereShape3D.new()
	shape.radius = 0.35
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	for y in [0.9, 1.9, 2.8]:
		sq.transform = Transform3D(Basis(), foot + Vector3(0, y, 0))
		if not space.intersect_shape(sq, 1).is_empty():
			return Vector3(p.x, NAN, p.z)
	# The plates reach 0.8 m either way along their streets: room for them too.
	for d in [Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]:
		sq.transform = Transform3D(Basis(), foot + Vector3(0, POLE_H - 0.3, 0) + d)
		if not space.intersect_shape(sq, 1).is_empty():
			return Vector3(p.x, NAN, p.z)
	return foot


## True if p (street level) is past the kerb of a stepped-back side of its block (boulevards.gd: a boulevard, frontage
## lane or the waterfront): a corner worked out from the lattice street's width stood in the new carriageway (road
## audit round 4: a pole in the middle of the waterfront at each coastal crossing).
func _past_kerb(p: Vector3) -> bool:
	if p.y > 3.0 or w.island == null or w.island.get("blvd") == null:
		return false
	var blvd = w.island.blvd
	var av = w.island.get("avenues")
	if av != null and av.owns(w.cell_at(p)) and av.open(Vector2(p.x, p.z)) < 0.3:
		return true                 # on a carriageway avenues.gd cut (a curve, the ring, a waterfront corner)
	for m in blvd.maps.get(w.cell_at(p), []):
		var kerb: float = float(m[1]) - float(m[2]) * blvd.kerb_of(m)
		if (p[int(m[0])] - kerb) * float(m[2]) > -0.3:
			return true
	return false


func _near_door(housing, p: Vector3) -> bool:
	for q: Vector2 in housing.get("_taken"):
		if q.distance_to(Vector2(p.x, p.z)) < 2.5:
			return true
	return false


func _look_of(key: String) -> String:
	if key.begins_with("kdeck:"):
		return "deck"
	if key.begins_with("kiln:"):
		return "kiln"
	if key.begins_with("flats:"):
		return "flats"
	return "city"


func _add_pole(foot: Vector3, da: Vector2, db: Vector2, ka: String, kb: String, _s: Vector2) -> void:
	var st := _batch("steel", foot, -1, _steel_tex)
	_box(st, foot + Vector3(0, POLE_H / 2.0, 0), Basis(), Vector3(0.07, POLE_H, 0.07))
	_box(st, foot + Vector3(0, POLE_H + 0.03, 0), Basis(), Vector3(0.1, 0.06, 0.1))
	var i := 0
	for pair in [[ka, da], [kb, db]]:
		var key: String = pair[0]
		var d: Vector2 = pair[1]
		var along := Vector3(d.x, 0, d.y)
		var nrm := Vector3(-d.y, 0, d.x)
		var y := POLE_H - 0.2 - 0.36 * float(i)
		var centre := foot + Vector3(0, y, 0)
		var look := _look_of(key)
		var nm := str(streets.lines[key]["name"])
		var cell: Array = _cell_for(look, nm)
		var pb := _batch("plate", foot, int(cell[0]), null)
		var u0 := float((int(cell[1]) % 2) * CELL.x) / 512.0
		var v0 := float((int(cell[1]) / 2) * CELL.y) / 512.0
		var uv := Rect2(u0 + 1.0 / 512.0, v0 + 1.0 / 512.0, float(CELL.x - 2) / 512.0, float(CELL.y - 2) / 512.0)
		# Both faces, each reading left to right; a thin steel frame round them.
		_plate(pb, centre + nrm * 0.03, along, nrm, uv)
		_plate(pb, centre - nrm * 0.03, -along, -nrm, uv)
		_box(st, centre, Basis(along, Vector3.UP, nrm), Vector3(PLATE.x + 0.06, PLATE.y + 0.06, 0.05))
		i += 1


func _cell_for(look: String, nm: String) -> Array:
	var key := "%s|%s" % [look, nm]
	if _cells.has(key):
		return _cells[key]
	var n := _cells.size()
	var ai := n / PER_ATLAS
	while _atlases.size() <= ai:
		var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.1, 0.1, 0.1, 1.0))
		_atlases.append(img)
	var img: Image = _atlases[ai]
	var cell := n % PER_ATLAS
	var o := Vector2i((cell % 2) * CELL.x, (cell / 2) * CELL.y)
	var cols: Array = LOOKS[look]
	img.fill_rect(Rect2i(o, CELL), cols[0])
	var ink: Color = cols[1]
	ink.a = 0.0                   # self-lit legend
	var edge := Color(cols[1].r * 0.55, cols[1].g * 0.55, cols[1].b * 0.55, 1.0)
	img.fill_rect(Rect2i(o + Vector2i(2, 2), Vector2i(CELL.x - 4, 1)), edge)
	img.fill_rect(Rect2i(o + Vector2i(2, CELL.y - 3), Vector2i(CELL.x - 4, 1)), edge)
	var scale := 2
	var tw := Paint.text_width(nm, scale)
	Paint.text(img, o + Vector2i(maxi(4, (CELL.x - tw) / 2), 5), nm, scale, ink)
	Paint.script_line(img, o + Vector2i(20, 22), CELL.x - 40, 6, nm, Color(ink.r, ink.g, ink.b, 0.0))
	_cells[key] = [ai, cell]
	return _cells[key]


# --- door numbers --------------------------------------------------------------------------------------------------

func _door_numbers(housing) -> void:
	var recs: Array = []
	var isl = w.island
	if isl != null and isl.get("gf") != null:
		recs.append_array(isl.gf.bays)
	if w.has_meta("gf_ward_bays"):
		recs.append_array(w.get_meta("gf_ward_bays"))
	var used: Array = housing.get("_used_bays") if housing != null else []
	var vf := VariantsDoor.new()
	for rec: Dictionary in recs:
		if used.has(rec):
			continue
		var d0: float = rec["d0"]
		var d1: float = rec["d1"]
		if d1 - d0 < 0.6 or not vf.is_door(rec):
			continue
		var t: Vector3 = rec["t"]
		var n: Vector3 = rec["n"]
		var o: Vector3 = rec["o"]
		var mid: Vector3 = o + t * ((d0 + d1) / 2.0)
		var num: int = streets.number_at(mid + n * 2.5)
		if num <= 0:
			continue
		var side := d1 + 0.24
		if side + 0.16 > float(rec["b1"]):
			side = d0 - 0.24
			if side - 0.16 < float(rec["b0"]):
				continue
		var at: Vector3 = o + t * side + n * 0.035 + Vector3(0, 2.0 + (0.12 if rec["step"] else 0.0), 0)
		var cell := (num - 1) % (NUMS * 2)
		var ai := cell / NUMS
		var pb := _batch("num", at, ai, null)
		var c := cell % NUMS
		var uv := Rect2(float((c % 8) * NUM_CELL.x + 1) / 512.0, float((c / 8) * NUM_CELL.y + 1) / 512.0,
			float(NUM_CELL.x - 2) / 512.0, float(NUM_CELL.y - 2) / 512.0)
		var right := -n.cross(Vector3.UP).normalized()
		_plate(pb, at, right, n, uv, Vector2(0.3, 0.15))
		numbers += 1


class VariantsDoor:
	## A bay with a single door people use: groundfloor.gd's glass, lobby, dark and stair doors (not loading docks).
	func is_door(rec: Dictionary) -> bool:
		return str(rec["name"]) in ["shop", "boutique", "clinic", "capsule", "lobby", "closed", "stairs"]


func _number_atlas(i: int) -> Image:
	while _num_atlas.size() <= i:
		var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.14, 0.17, 0.2, 1.0))
		var base := _num_atlas.size() * NUMS
		for c in NUMS:
			var o := Vector2i((c % 8) * NUM_CELL.x, (c / 8) * NUM_CELL.y)
			img.fill_rect(Rect2i(o + Vector2i(1, 1), NUM_CELL - Vector2i(2, 2)), Color(0.12, 0.15, 0.18, 1.0))
			var s := str(base + c + 1)
			var tw := Paint.text_width(s, 3)
			Paint.text(img, o + Vector2i((NUM_CELL.x - tw) / 2, 5), s, 3, Color(0.9, 0.9, 0.86, 0.0))
		_num_atlas.append(img)
	return _num_atlas[i]


# --- batches -----------------------------------------------------------------------------------------------------

func _batch(kind: String, p: Vector3, atlas: int, tex: Texture2D) -> SurfaceTool:
	var a := Vector2i(floori(p.x / AREA), floori(p.z / AREA))
	var key := "%s|%d|%d|%d|%d" % [kind, a.x, a.y, atlas, roundi(p.y / 10.0)]
	if not _batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[key] = {"st": st, "kind": kind, "atlas": atlas, "tex": tex, "centre": Vector3((a.x + 0.5) * AREA, p.y, (a.y + 0.5) * AREA)}
	return _batches[key]["st"]


func _commit() -> void:
	var atlas_tex: Array = []
	for img: Image in _atlases:
		img.generate_mipmaps()
		atlas_tex.append(ImageTexture.create_from_image(img))
	var num_tex := {}
	var keys := _batches.keys()
	keys.sort()
	for key in keys:
		var b: Dictionary = _batches[key]
		var tex: Texture2D = b["tex"]
		var tint := Color(0.6, 0.62, 0.64)
		if b["kind"] == "plate":
			tex = atlas_tex[int(b["atlas"])]
			tint = Color(1, 1, 1)
		elif b["kind"] == "num":
			var ai := int(b["atlas"])
			if not num_tex.has(ai):
				var img := _number_atlas(ai)
				img.generate_mipmaps()
				num_tex[ai] = ImageTexture.create_from_image(img)
			tex = num_tex[ai]
			tint = Color(1, 1, 1)
		var m := ShaderMaterial.new()
		m.shader = w.SHADER
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("uv_scale", Vector2.ONE)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("emission", 0.0)
		m.set_shader_parameter("fog_color", w.FOG)
		var st: SurfaceTool = b["st"]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		add_child(mi)
		if w.island != null:
			w.island._light_materials([m], b["centre"], AREA * 0.71 + 24.0, w.MAX_LIGHTS)


# --- geometry ----------------------------------------------------------------------------------------------------

## A plate's face: centre, right (reading direction), out (the face's normal), the atlas rectangle.
func _plate(st: SurfaceTool, c: Vector3, right: Vector3, _out: Vector3, uv: Rect2, size := PLATE) -> void:
	var hr := right * size.x / 2.0
	var hu := Vector3.UP * size.y / 2.0
	var a := c - hr - hu
	var b := c + hr - hu
	var d := c + hr + hu
	var e := c - hr + hu
	var u0 := uv.position.x
	var u1 := uv.end.x
	var v0 := uv.position.y
	var v1 := uv.end.y
	for t in [[a, Vector2(u0, v1)], [e, Vector2(u0, v0)], [d, Vector2(u1, v0)], [a, Vector2(u0, v1)], [d, Vector2(u1, v0)], [b, Vector2(u1, v1)]]:
		st.set_uv(t[1])
		st.add_vertex(t[0])


func _box(st: SurfaceTool, c: Vector3, axes: Basis, size: Vector3) -> void:
	var hx: Vector3 = axes.x * size.x / 2.0
	var hy: Vector3 = axes.y * size.y / 2.0
	var hz: Vector3 = axes.z * size.z / 2.0
	_face(st, c + hx, -hz, hy, size.z, size.y)
	_face(st, c - hx, hz, hy, size.z, size.y)
	_face(st, c + hy, hx, -hz, size.x, size.z)
	_face(st, c - hy, hx, hz, size.x, size.z)
	_face(st, c + hz, hx, hy, size.x, size.y)
	_face(st, c - hz, -hx, hy, size.x, size.y)


func _face(st: SurfaceTool, c: Vector3, hu: Vector3, hv: Vector3, su: float, sv: float) -> void:
	var a := c - hu - hv
	var b := c + hu - hv
	var d := c + hu + hv
	var e := c - hu + hv
	for t in [[a, Vector2(0, sv / 2.0)], [e, Vector2(0, 0)], [d, Vector2(su / 2.0, 0)], [a, Vector2(0, sv / 2.0)], [d, Vector2(su / 2.0, 0)], [b, Vector2(su / 2.0, sv / 2.0)]]:
		st.set_uv(t[1])
		st.add_vertex(t[0])
