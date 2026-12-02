extends RefCounted
## Ground floors: the street-facing bottom storey of every building, dressed as street life (shopfronts, noodle
## bars, lobbies, roller shutters, loading doors, clinics, capsule hotels), so the street level no longer reads as
## the tenth floor.
##
## How it fits in without moving anything:
## - island.gd (and avenues.gd) call `note` as they put up a building, and `avoid` for each sign they hang on a wall;
##   upper.gd calls `avoid` for its under-deck signs. Nothing here draws a random number: every choice comes from a
##   hash of the building's position, the side and the bay (`_h`), so the city's generators are untouched.
## - `dress` runs once the island is complete (before it commits its batches) and draws into the island's chunks
##   under material keys of its own ("gf_..."), so every existing chunk mesh stays byte-identical.
## - `ward(detail)` does the same for Tallow Ward's towers after detail.gd's pass, filling the parts of each street
##   face that detail.gd's shop or door leaves bare, into detail.gd's batches.
## - Nothing it adds is solid (it would move what is placed by overlap tests). Protrusions are kept shallow, and
##   where a pavement prop, lamp post or lift stands close to the wall a bay goes flat (`_room`).
## Textures: two 512 atlases (`fronts`: the bay infills; `kit`: doors, sign bands, awnings, pictograms, trims),
## painted here with mipmaps and cached in user://texcache/gf/ (files "gf_*", pruned here only).
## LOWLIGHT_GF=off leaves the ground floors out (for before/after pictures).

const T := 512
const CACHE := "user://texcache/gf/"
const Hd := preload("res://scripts/textures_hd.gd")   # its palette grade (30 Nov)
const BAND := 3.4          # top of a ground-floor band (the fascia's top) above the street
const FASCIA := 0.55       # fascia height
const LOW_BAND := 2.55     # a band squeezed under a sign lower than this loses its fascia
const PAVE_Y := 0.06       # top of the pavement
const OUT := 0.05          # infill panels stand this far off the wall
const PIER := 0.18         # piers and fascia stand this far out
const PIER_W := 0.3
const LIT_SHARE := 0.68     # lit interiors are painted, then scaled by this
const LIGHT_EVERY := 4     # one face in this many with a lit bay casts a light
const STREET_FACE := 6.5   # a face this far or further from its block's centre fronts a street

## The bays: front cell in the fronts atlas (one picked by hash), lit, its door (kit cell) or "", and the chance of
## an awning, a lobby canopy and a pictogram sign box. `sign` is the chance the fascia carries a lit glyph band.
const VARIANTS := {
	"shop": {"fronts": [0, 1], "lit": true, "door": "glass", "awning": 0.55, "pict": [2, 5, 7], "pict_p": 0.3, "sign": 0.7},
	"boutique": {"fronts": [2], "lit": true, "door": "glass", "canopy": 0.4, "pict": [7], "pict_p": 0.15, "sign": 0.8},
	"noodle": {"fronts": [3], "lit": true, "door": "", "awning": 0.8, "pict": [1, 2], "pict_p": 0.6, "sign": 0.9},
	"clinic": {"fronts": [4], "lit": true, "door": "glass", "pict": [0, 6], "pict_p": 0.95, "sign": 0.6},
	"capsule": {"fronts": [5], "lit": true, "door": "glass", "pict": [3], "pict_p": 0.8, "sign": 0.7},
	"lobby": {"fronts": [6], "lit": true, "door": "lobby", "canopy": 0.9, "sign": 0.2},
	"shutter": {"fronts": [7, 8], "lit": false, "door": "", "sign": 0.15},
	"half": {"fronts": [9], "lit": true, "door": "", "sign": 0.35, "dim": true},
	"loading": {"fronts": [10], "lit": false, "door": "dock", "sign": 0.0, "hazard": true},
	"closed": {"fronts": [11], "lit": false, "door": "dark", "sign": 0.1},
	"stairs": {"fronts": [], "lit": false, "door": "stair", "sign": 0.0},
}
## Weights per district (roughly half the bays lit; the rest shuttered, dark or dim).
const ZONES := {
	"core": [["lobby", 2], ["boutique", 4], ["closed", 2], ["shutter", 2], ["clinic", 1], ["capsule", 1]],
	"mid": [["shop", 4], ["noodle", 2], ["shutter", 4], ["half", 2], ["clinic", 1], ["capsule", 1], ["closed", 2], ["stairs", 1]],
	"dock": [["loading", 5], ["shutter", 4], ["half", 2], ["shop", 2], ["noodle", 1], ["stairs", 1]],
}
const BAY := {"core": 4.4, "mid": 3.4, "dock": 4.6}   # target bay width

# Atlas cells, in pixels.
const FRONT_W := 170
const FRONT_H := 128
const KIT_DOOR := {"glass": Rect2(0, 0, 64, 128), "stair": Rect2(64, 0, 64, 128), "lobby": Rect2(128, 0, 128, 128),
	"dock": Rect2(256, 0, 64, 128), "dark": Rect2(320, 0, 64, 128)}
const KIT_GRILLE := Rect2(384, 0, 64, 128)
const KIT_HATCH := Rect2(448, 0, 64, 128)
const SIGN_ROWS := 6       # lit glyph bands x 0..256 and painted fascias x 256..512, 21 px each from y 128
const AWNINGS := 4         # 128 x 64 each at y 256
const PICTS := 8           # 64 x 64 each at y 320
const TRIM := {"concrete": Rect2(4, 388, 120, 120), "metal": Rect2(132, 388, 120, 120), "stone": Rect2(260, 388, 120, 120),
	"tile": Rect2(388, 388, 56, 56), "warm": Rect2(452, 388, 56, 56), "cool": Rect2(452, 452, 56, 56)}
const HAZARD := Rect2(388, 452, 56, 56)

static var _stamp := ""
static var _made := {}     # name -> ImageTexture, so the ward and the island share one copy

var isl                    # the island (null for the ward)
var w                      # the world
var notes: Array = []      # buildings: {"pos", "size", "zone", "kind"}
var avoids: Array = []     # AABBs hung on walls near the street (signs, fixtures)
var stats := {"faces": 0, "bays": 0, "lit": 0, "lights": 0, "tris": 0}
var _sink := Callable()    # key -> SurfaceTool for the face being drawn
var _obstacles := {}       # Vector2i cell -> [AABB] low solid things on the pavement
var _ward_mats := {}       # key -> ShaderMaterial (ward)
var _sts := {}             # key -> SurfaceTool for the face being drawn (from _sink)
var _detail                # detail.gd while dressing the ward
var _by_cell := {}         # Vector2i -> [note] for the test of what stands in front of a face
## Every bay drawn, for whoever needs to know what a wall shows (homes.gd sets its street doors into them). Only a
## record: nothing reads it back here. {"o", "n", "t", "b0", "b1", "d0", "d1", "name", "zone", "h", "room", "step", "over"}
var bays: Array = []


static func enabled() -> bool:
	return OS.get_environment("LOWLIGHT_GF") != "off"


# --- hooks ---------------------------------------------------------------------------------

## A building that may front a street. `kind`: "" (ordinary), "spire", "home" (Harbour Tower: its lobby door is
## home.gd's), "stepped" (an avenues.gd strip: it may face a curve rather than the grid).
func note(pos: Vector3, size: Vector3, zone: String, kind := "") -> void:
	if isl.blvd.on:
		var fitted: Array = isl.blvd.fit(pos, size)
		if fitted.is_empty():
			return
		pos = fitted[0]
		size = fitted[1]
	notes.append({"pos": pos, "size": size, "zone": zone, "kind": kind})


## Something hung on a wall (a sign) that the band must stay under or keep clear of.
func avoid(pos: Vector3, size: Vector3) -> void:
	if isl.blvd.on:
		var fitted: Array = isl.blvd.fit(pos, size)
		if fitted.is_empty():
			return
		pos = fitted[0]
		size = fitted[1]
	avoids.append(AABB(pos - size / 2.0, size))


## island._discard swaps these out while it builds a block it throws away.
func hold() -> Array:
	var keep := [notes, avoids]
	notes = []
	avoids = []
	return keep


func release(keep: Array) -> void:
	notes = keep[0]
	avoids = keep[1]


# --- the island ------------------------------------------------------------------------------

func setup(island) -> void:
	isl = island
	w = island.w


func materials() -> void:
	isl._def("gf_fronts", fronts())
	isl._def("gf_kit", kit())


func dress() -> void:
	if not enabled():
		return
	var t0 := Time.get_ticks_msec()
	materials()
	_collect_obstacles()
	for fixture in isl.towers:
		if fixture["kind"] == "fixture":
			avoids.append(fixture["box"])
	for b: Dictionary in notes:
		var at: Vector2i = w.cell_at(b["pos"])
		if not _by_cell.has(at):
			_by_cell[at] = []
		_by_cell[at].append(b)
	for b: Dictionary in notes:
		var pos: Vector3 = b["pos"]
		var size: Vector3 = b["size"]
		var cell: Vector2i = w.cell_at(pos)
		var c: Vector3 = isl._centre_of(cell)
		for side in 4:
			var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
			var t := Vector3.UP.cross(n)
			var half_n: float = absf(size.dot(n)) / 2.0
			var width: float = absf(size.dot(t))
			var plane := pos + n * half_n
			var dist := (plane - c).dot(n)
			var curve := false
			var boulevard: bool = isl.blvd.fronts(plane, n)
			if dist < STREET_FACE and not boulevard:
				if b["kind"] != "stepped":
					continue
				# An avenues strip end facing the curve: it fronts open ground if the point in front is open.
				var ahead := plane + n * 2.0
				if isl.avenues.open(Vector2(ahead.x, ahead.z)) > isl.avenues.PAVE + 1.5:
					continue
				curve = true
			if _blocked_ahead(plane, n, t, width, b, _by_cell.get(cell, [])):
				continue
			var origin := Vector3(plane.x, 0.0, plane.z)
			var room := 1.1 if not curve else 0.8
			if not curve:
				room = 1.1 if boulevard else clampf(9.85 - dist, 0.0, 1.1)
			var holes: Array = []
			if b["kind"] == "home" and side == 2:
				holes.append(Vector2(-1.6, 1.6))      # home.gd's lobby door, on the south face's middle
			var key := Vector3(roundf(pos.x * 4.0), side, roundf(pos.z * 4.0))
			_sink = isl._batch.bind(origin + n * 0.5)
			_sts.clear()
			var zone: String = b["zone"]
			if b["kind"] == "spire" or b["kind"] == "home":
				zone = "core"
			var lit := _face(origin, n, t, width, zone, key, room, holes, 0.4, b["kind"])
			if b["kind"] == "home" and side == 2:
				# A canopy over home.gd's lobby door (2.6 m tall), lit underneath.
				_lbox("gf_kit", origin, n, t, -1.75, 1.75, 2.72, 2.88, 0.0, minf(room, 1.0), TRIM["metal"], TRIM["metal"], true)
				_panel_down("gf_kit", origin, n, t, -1.6, 1.6, 2.715, minf(room, 1.0) - 0.3, minf(room, 1.0) - 0.12, TRIM["cool"])
			if lit != Color.BLACK and _h(key, 99) % LIGHT_EVERY == 0:
				isl._light(origin + n * 1.3 + Vector3(0, 2.3, 0), lit, 0.45)
				stats["lights"] += 1
	if OS.get_environment("LOWLIGHT_GF_STATS") != "":
		print("GROUND FLOORS island: ", stats, " in %d ms" % (Time.get_ticks_msec() - t0))


## True if another noted building stands right in front of this face (strips side by side).
func _blocked_ahead(plane: Vector3, n: Vector3, t: Vector3, width: float, me: Dictionary, near: Array) -> bool:
	for f in [-0.3, 0.0, 0.3]:
		var p: Vector3 = plane + n * 0.4 + t * (width * f) + Vector3(0, 1.0, 0)
		for o: Dictionary in near:
			if is_same(o, me):
				continue
			var box := AABB(o["pos"] - o["size"] / 2.0, o["size"]).grow(0.05)
			if box.has_point(p):
				return true
	return false


## Low solid things on the pavement (pavement props, lift booths, column bases) and the lamp posts.
func _collect_obstacles() -> void:
	for id in isl.chunks:
		var body: Node = isl.chunks[id]["body"]
		for node in body.get_children():
			var cs := node as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D):
				continue
			var size: Vector3 = (cs.shape as BoxShape3D).size
			var bottom := cs.position.y - size.y / 2.0
			if size.y > 13.0 or bottom > 4.0 or cs.position.y + size.y / 2.0 < 0.15:
				continue
			if size.x > 9.0 and size.z > 9.0:
				continue                    # ground slabs and big buildings
			var box := AABB(cs.position - size / 2.0, size)
			var cell: Vector2i = w.cell_at(cs.position)
			if not _obstacles.has(cell):
				_obstacles[cell] = []
			_obstacles[cell].append(box)
	for i in isl.lights_pos.size():
		var p: Vector3 = isl.lights_pos[i]
		if is_equal_approx(p.y, 4.2):
			# Street lamps put their light 1.6 m out from the post: the post is 1.6 m back toward the block.
			var cell: Vector2i = w.cell_at(p)
			var c: Vector3 = isl._centre_of(cell)
			var off := p - c
			var out := Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
			var foot := p - out * 1.6
			if not _obstacles.has(cell):
				_obstacles[cell] = []
			_obstacles[cell].append(AABB(Vector3(foot.x - 0.2, 0.0, foot.z - 0.2), Vector3(0.4, 5.2, 0.4)))


# --- Tallow Ward -----------------------------------------------------------------------------

## The ward's towers: detail.gd notes its shop or door span per street face (`gf_x` / `gf_z`) and the props it stood
## against walls (`gf_props`); this fills the rest of each street face.
func ward(detail) -> void:
	if not enabled():
		return
	_detail = detail
	w = detail.w
	for key in ["gf_fronts", "gf_kit"]:
		var tex: Texture2D = fronts() if key == "gf_fronts" else kit()
		_ward_mats[key] = w.mat(tex)
	_sink = _ward_batch
	_sts.clear()
	for p: Vector3 in detail.gf_props:
		var cell: Vector2i = w.cell_at(p)
		if not _obstacles.has(cell):
			_obstacles[cell] = []
		_obstacles[cell].append(AABB(p - Vector3(0.6, 0, 0.6), Vector3(1.2, 2.0, 1.2)))
	for twr: Dictionary in w.towers:
		var pos := Vector3(twr["x"], 0.0, twr["z"])
		var size := Vector3(twr["w"], twr["h"], twr["d"])
		for face in ["x", "z"]:
			var n := Vector3(float(twr["a"]), 0, 0) if face == "x" else Vector3(0, 0, float(twr["b"]))
			var t := Vector3.UP.cross(n)
			var origin := pos + n * absf(size.dot(n)) / 2.0
			var width: float = absf(size.dot(t))
			var holes: Array = []
			var span: Array = twr.get("gf_" + face, [])
			if span.size() == 2:
				# detail.gd's span is along +z (x faces) or +x (z faces), from the tower's centre.
				var axis := Vector3(0, 0, 1) if face == "x" else Vector3(1, 0, 0)
				var mid: float = float(span[0]) * axis.dot(t)
				holes.append(Vector2(mid - float(span[1]) / 2.0 - 0.15, mid + float(span[1]) / 2.0 + 0.15))
			avoids.clear()
			if twr["sign_face"] == face:
				var sy: float = twr["sign_y"]
				var sh: float = twr["sign_h"]
				var sw: float = twr["sign_w"]
				var c := origin + n * 0.2 + Vector3(0, sy, 0)
				avoids.append(AABB(c - (t.abs() * sw + Vector3(0, sh, 0) + n.abs() * 0.4) / 2.0, t.abs() * sw + Vector3(0, sh, 0) + n.abs() * 0.4))
			var key := Vector3(roundf(pos.x * 4.0), 7 if face == "x" else 8, roundf(pos.z * 4.0))
			_face(origin, n, t, width, "mid", key, 0.7, holes, 0.6, "ward", 3.2)
	avoids.clear()
	w.set_meta("gf_ward_bays", bays)   # this instance is not kept: the ward's bay record goes to the world
	w.set_meta("gf_ward_posts", _ward_posts(detail))
	if OS.get_environment("LOWLIGHT_GF_STATS") != "":
		print("GROUND FLOORS ward: ", stats)


## Where the ward's street lamp posts stand. detail.gd draws them without collision and keeps no list, so they are
## read back from its lamp-head glow boxes (4.38 m up, 1.25 m out over the road from the post). Only reads.
func _ward_posts(detail) -> Array:
	var posts: Array = []
	var st: SurfaceTool = detail.batches.get(detail.m.get("lamp"))
	if st == null:
		return posts
	var verts: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var heads: Array = []      # [sum, count]
	for v in verts:
		if v.y < 4.25 or v.y > 4.5:
			continue
		var found := false
		for hd in heads:
			if (hd[0] / hd[1]).distance_to(v) < 0.8:
				hd[0] += v
				hd[1] += 1
				found = true
				break
		if not found:
			heads.append([v, 1])
	for hd in heads:
		var head: Vector3 = hd[0] / hd[1]
		var cell: Vector2i = w.cell_at(head)
		var off := head - Vector3(w.block_centre(cell.x), head.y, w.block_centre(cell.y))
		var out := Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
		var foot := head - out * 1.25
		posts.append(Vector3(foot.x, 0.0, foot.z))
	return posts


func _ward_batch(key: String) -> SurfaceTool:
	var m: ShaderMaterial = _ward_mats[key]
	if not _detail.batches.has(m):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_detail.batches[m] = st
	return _detail.batches[m]


# --- one face --------------------------------------------------------------------------------

## Lays bays along one street face. `origin` is the face's middle at street level, `n` its outward normal, `t` the
## way to the viewer's right. `room` is how far things may stand out from the wall; `holes` are spans (along t)
## left alone; `margin` is kept bare at each end. Returns the colour of a lit bay for a light, or black.
func _face(origin: Vector3, n: Vector3, t: Vector3, width: float, zone: String, key: Vector3, room: float,
		holes: Array, margin: float, kind: String, top := BAND) -> Color:
	var a0 := -width / 2.0 + margin
	var a1 := width / 2.0 - margin
	if a1 - a0 < 1.6:
		return Color.BLACK
	# Under a sign hung low on this wall, the band comes down; a fixture that reaches the street is a hole.
	var h := top
	for box: AABB in avoids:
		var near := (box.position + box.size / 2.0 - origin).dot(n)
		var depth: float = absf(box.size.dot(n)) / 2.0
		if near - depth > 1.2 or near + depth < -0.3:
			continue
		var lo := 1e9
		var hi := -1e9
		for corner in 8:
			var along := (box.get_endpoint(corner) - origin).dot(t)
			lo = minf(lo, along)
			hi = maxf(hi, along)
		if hi < a0 or lo > a1 or box.position.y > h + 0.05:
			continue
		if box.position.y > 2.2:
			h = minf(h, box.position.y - 0.08)
		else:
			holes.append(Vector2(lo - 0.1, hi + 0.1))
	if h < 2.25:
		return Color.BLACK
	var spans := _free_spans(a0, a1, holes)
	var cell: Vector2i = w.cell_at(origin + n * 0.5)
	var lit_col := Color.BLACK
	stats["faces"] += 1
	var bay_index := 0
	for span: Vector2 in spans:
		var length := span.y - span.x
		if length < 1.1:
			continue
		var count := maxi(1, roundi(length / BAY[zone]))
		var bw := length / count
		for k in count:
			var b0 := span.x + bw * k
			var b1 := b0 + bw
			var roll := _h(key, bay_index)
			bay_index += 1
			var name := _pick(zone, roll, bw, kind)
			var lows := _room(cell, origin, n, t, b0, b1, room)
			var col := _bay(origin, n, t, b0, b1, h, name, roll, lows, zone, kind)
			if col != Color.BLACK:
				lit_col = col
	return lit_col


func _free_spans(a0: float, a1: float, holes: Array) -> Array:
	var spans: Array = [Vector2(a0, a1)]
	for hole: Vector2 in holes:
		var next: Array = []
		for s: Vector2 in spans:
			if hole.y <= s.x or hole.x >= s.y:
				next.append(s)
				continue
			if hole.x > s.x:
				next.append(Vector2(s.x, hole.x))
			if hole.y < s.y:
				next.append(Vector2(hole.y, s.y))
		spans = next
	return spans


## How far a bay may stand out from the wall: [below 2.1 m, from 2.1 m up]. A prop, a lamp post or a column
## close in front of it limits that.
func _room(cell: Vector2i, origin: Vector3, n: Vector3, t: Vector3, b0: float, b1: float, room: float) -> Vector2:
	var low := room
	var high := room
	var boxes: Array = []
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		boxes.append_array(_obstacles.get(cell + d, []))
	for box: AABB in boxes:
		var mid := box.position + box.size / 2.0
		var near := (mid - origin).dot(n) - absf(box.size.dot(n)) / 2.0
		if near > 1.6 or near < -0.5:
			continue
		var along := (mid - origin).dot(t)
		var half_along: float = absf(box.size.dot(t)) / 2.0
		if along + half_along < b0 - 0.15 or along - half_along > b1 + 0.15:
			continue
		var gap := maxf(near - 0.12, 0.0)
		if box.position.y < 2.1:
			low = minf(low, gap)
		if box.end.y > 2.1:
			high = minf(high, gap)
	return Vector2(low, high)


func _pick(zone: String, roll: int, bw: float, kind: String) -> String:
	if kind == "spire" or kind == "home":
		if roll % 5 < 2:
			return "lobby"
	if bw < 2.0:
		return ["stairs", "shutter", "closed"][roll % 3] if zone != "dock" else ["stairs", "shutter"][roll % 2]
	var table: Array = ZONES[zone]
	var total := 0
	for e in table:
		total += int(e[1])
	var r := (roll >> 3) % total
	for e in table:
		r -= int(e[1])
		if r < 0:
			return e[0]
	return table[0][0]


# --- one bay ---------------------------------------------------------------------------------

## Draws one bay between b0 and b1 along the face: piers at its ends, the infill, a door, the fascia with its sign
## band, and an awning, canopy or pictogram box. Returns the bay's light colour if it is lit.
func _bay(o: Vector3, n: Vector3, t: Vector3, b0: float, b1: float, h: float, name: String, roll: int, room: Vector2,
		zone: String, kind: String) -> Color:
	var v: Dictionary = VARIANTS[name]
	var trim: String = {"core": "stone", "mid": "tile", "dock": "concrete"}[zone]
	var fascia := h >= LOW_BAND
	var top_in := h - FASCIA if fascia else h
	stats["bays"] += 1
	# Piers either side (flush where a prop stands close).
	var pier := PIER if room.x >= PIER + 0.02 else OUT + 0.02
	_lbox("gf_kit", o, n, t, b0, b0 + PIER_W, PAVE_Y, top_in, 0.0, pier, TRIM[trim], TRIM[trim], false, fascia)
	_lbox("gf_kit", o, n, t, b1 - PIER_W, b1, PAVE_Y, top_in, 0.0, pier, TRIM[trim], TRIM[trim], false, fascia)
	var i0 := b0 + PIER_W
	var i1 := b1 - PIER_W
	# The door, at one end of the bay (lobbies: the middle).
	var door: String = v["door"]
	var d0 := 0.0
	var d1 := 0.0
	var stepped := false
	if door != "" and i1 - i0 > (2.2 if door != "lobby" else 3.0):
		var dw := 2.0 if door == "lobby" else (1.0 if door != "dock" else 1.1)
		if door == "lobby":
			d0 = (i0 + i1) / 2.0 - dw / 2.0
		elif (roll >> 7) % 2 == 0:
			d0 = i0
		else:
			d0 = i1 - dw
		d1 = d0 + dw
		var dh := minf(2.35, top_in - 0.06)
		_panel("gf_kit", o, n, t, d0, d1, PAVE_Y, PAVE_Y + dh, OUT * 0.6, KIT_DOOR[door])
		if dh < top_in - 0.1:   # transom over the door
			_panel("gf_kit", o, n, t, d0, d1, PAVE_Y + dh, top_in, OUT, TRIM["metal"])
		# Door casing (detail pass round 2: was two 6 cm strips): jambs stepped out in two layers, a head over them with
		# a drip cap that sticks out past the casing, so the door reads as set into the wall. Flush where a prop is close.
		_casing(o, n, t, d0, d1, dh, room.x, top_in)
		if room.x >= 0.4:
			stepped = true
			_lbox("gf_kit", o, n, t, d0 - 0.15, d1 + 0.15, 0.0, PAVE_Y + 0.12, 0.0, 0.38, TRIM["concrete"], TRIM["concrete"])
	elif door == "stair" and i1 - i0 > 1.1:
		d0 = (i0 + i1) / 2.0 - 0.5
		d1 = d0 + 1.0
		_panel("gf_kit", o, n, t, d0, d1, PAVE_Y, PAVE_Y + 2.2, OUT * 0.6, KIT_DOOR["stair"])
		_casing(o, n, t, d0, d1, 2.2, room.x, top_in)
	# The infill either side of the door.
	var cells: Array = v["fronts"]
	var parts: Array = [Vector2(i0, d0), Vector2(d1, i1)] if d1 > d0 else [Vector2(i0, i1)]
	for part: Vector2 in parts:
		if part.y - part.x < 0.25:
			continue
		var rect: Rect2
		if cells.is_empty():
			rect = KIT_GRILLE if (roll >> 9) % 2 == 0 else TRIM[trim]
		else:
			rect = _front(cells[(roll >> 9) % cells.size()])
			# A narrow part shows only a slice of the cell, so a window is not squeezed.
			var share := clampf((part.y - part.x) / 3.6, 0.3, 1.0)
			rect = Rect2(rect.position + Vector2(rect.size.x * (1.0 - share) * (0.5 if (roll >> 11) % 2 == 0 else 0.0), 0), Vector2(rect.size.x * share, rect.size.y))
			if (roll + parts.find(part)) % 2 == 1:   # mirrored (no lettering anywhere, so it reads the same)
				rect = Rect2(rect.position.x + rect.size.x, rect.position.y, -rect.size.x, rect.size.y)
		_panel("gf_fronts" if not cells.is_empty() else "gf_kit", o, n, t, part.x, part.y, PAVE_Y, top_in, OUT, rect)
		# A sill under display glass, or a counter ledge on a noodle bar.
		if v["lit"] and not v.get("dim", false) and room.x >= 0.2 and name != "lobby":
			if name == "noodle":
				_lbox("gf_kit", o, n, t, part.x, part.y, 0.98, 1.06, 0.0, minf(0.32, room.x - 0.02), TRIM["metal"], TRIM["metal"])
			else:
				_lbox("gf_kit", o, n, t, part.x, part.y, PAVE_Y, 0.42, 0.0, 0.1, TRIM[trim], TRIM[trim])
	if v.get("hazard", false) and room.x >= 0.25:
		# Bump posts either side of a loading door.
		for a in [i0 + 0.15, i1 - 0.15]:
			_lbox("gf_kit", o, n, t, a - 0.1, a + 0.1, 0.0, 0.9, 0.0, 0.22, _hazard(), _hazard())
	# Fascia and its band.
	if fascia:
		var fd := PIER + 0.04 if room.y >= PIER + 0.06 else OUT + 0.03
		_lbox("gf_kit", o, n, t, b0, b1, h - FASCIA, h, 0.0, fd, TRIM["metal"], TRIM["metal"])
		var lit_sign: bool = (roll >> 13) % 100 < int(float(v["sign"]) * 100.0)
		var row := (roll >> 17) % SIGN_ROWS
		var band := Rect2((0 if lit_sign else 256), 128 + row * 21, 256, 21)
		var len_share := clampf((b1 - b0 - 0.3) / 4.0, 0.35, 1.0)
		band.size.x *= len_share
		_panel("gf_kit", o, n, t, b0 + 0.12, b1 - 0.12, h - FASCIA + 0.07, h - 0.07, fd + 0.005, band)
	var rec := {"o": o, "n": n, "t": t, "b0": b0, "b1": b1, "d0": d0, "d1": d1, "name": name, "zone": zone, "h": h,
		"room": room, "step": stepped, "over": ""}
	bays.append(rec)
	# Something over the door or the window.
	var awning: float = v.get("awning", 0.0)
	var canopy: float = v.get("canopy", 0.0)
	var pict_p: float = v.get("pict_p", 0.0)
	var r2 := float((roll >> 19) % 100) / 100.0
	var under := (h - FASCIA if fascia else h) - 0.02
	if canopy > r2 and room.y >= 0.6:
		var cd := minf(room.y - 0.05, 1.1)
		var c0 := d0 - 0.3 if d1 > d0 else i0
		var c1 := d1 + 0.3 if d1 > d0 else i1
		_lbox("gf_kit", o, n, t, c0, c1, under - 0.16, under, 0.0, cd, TRIM["metal"], TRIM["metal"], true)
		_panel_down("gf_kit", o, n, t, c0 + 0.1, c1 - 0.1, under - 0.165, cd - 0.25, cd - 0.1, TRIM["cool" if zone == "core" else "warm"])
		rec["over"] = "canopy"
	elif awning > r2 and room.y >= 0.5:
		_awning(o, n, t, i0 - 0.1, i1 + 0.1, under, minf(room.y - 0.05, 0.75), (roll >> 23) % AWNINGS)
		rec["over"] = "awning"
	elif pict_p > r2 and room.y >= 0.6 and v.has("pict"):
		var picts: Array = v["pict"]
		var p: int = picts[(roll >> 23) % picts.size()]
		var at := i1 - 0.1 if (roll >> 7) % 2 == 0 else i0 + 0.1
		_pict_box(o, n, t, at, under - 0.75, p)
		rec["over"] = "pict"
	if not v["lit"] or v.get("dim", false):
		return Color.BLACK
	stats["lit"] += 1
	if zone == "core" or name == "clinic":
		return Color(0.7, 0.92, 1.0)
	return Color(1.0, 0.72, 0.45)


func _front(i: int) -> Rect2:
	return Rect2(1 + (i % 3) * FRONT_W, (i / 3) * FRONT_H, FRONT_W, FRONT_H).grow(-1.0)


func _hazard() -> Rect2:
	return HAZARD


# --- geometry ------------------------------------------------------------------------------

func _l(o: Vector3, n: Vector3, t: Vector3, a: float, y: float, d: float) -> Vector3:
	return o + t * a + Vector3(0, y, 0) + n * d


## A quad facing out from the wall at depth d, UV-mapped to an atlas rectangle (pixels).
## A door's casing between d0 and d1, the leaf `dh` tall: inner jambs and outer architrave in steel, a head, a drip cap.
## Depth is cut back to what the bay's `room` allows (a prop or post in front), the head kept under `top_in`.
func _casing(o: Vector3, n: Vector3, t: Vector3, d0: float, d1: float, dh: float, room: float, top_in: float) -> void:
	var m: Rect2 = TRIM["metal"]
	var deep := clampf(room - 0.02, OUT + 0.04, 0.16)
	var head_top := minf(PAVE_Y + dh + 0.16, top_in)
	# The inner jambs stop under the head where there is one (detail round 3: both ran to head_top at the same depth,
	# so their faces fought over the head's ends).
	var jamb_top := PAVE_Y + dh if head_top > PAVE_Y + dh + 0.02 else head_top
	for e in [[d0 - 0.07, d0], [d1, d1 + 0.07]]:
		_lbox("gf_kit", o, n, t, e[0], e[1], PAVE_Y, jamb_top, 0.0, deep * 0.6, m, m)
	_lbox("gf_kit", o, n, t, d0 - 0.15, d0 - 0.07, PAVE_Y, head_top, 0.0, deep, m, m)
	_lbox("gf_kit", o, n, t, d1 + 0.07, d1 + 0.15, PAVE_Y, head_top, 0.0, deep, m, m)
	if head_top > PAVE_Y + dh + 0.02:
		_lbox("gf_kit", o, n, t, d0 - 0.07, d1 + 0.07, PAVE_Y + dh, head_top, 0.0, deep * 0.6, m, m, true)
	if head_top + 0.06 <= top_in:
		_lbox("gf_kit", o, n, t, d0 - 0.22, d1 + 0.22, head_top, head_top + 0.06, 0.0, deep + 0.06, m, m, true)


func _panel(key: String, o: Vector3, n: Vector3, t: Vector3, a0: float, a1: float, y0: float, y1: float, d: float, rect: Rect2) -> void:
	_quad(key, _l(o, n, t, a0, y0, d), _l(o, n, t, a1, y0, d), _l(o, n, t, a1, y1, d), _l(o, n, t, a0, y1, d), n, rect)


## A horizontal quad facing down (under a canopy), from depth d0 to d1 at height y.
func _panel_down(key: String, o: Vector3, n: Vector3, t: Vector3, a0: float, a1: float, y: float, d0: float, d1: float, rect: Rect2) -> void:
	_quad(key, _l(o, n, t, a0, y, d1), _l(o, n, t, a1, y, d1), _l(o, n, t, a1, y, d0), _l(o, n, t, a0, y, d0), Vector3.DOWN, rect)


## A box against the wall from depth 0 to d1 (no back face; a bottom only if it is off the ground or `under`).
func _lbox(key: String, o: Vector3, n: Vector3, t: Vector3, a0: float, a1: float, y0: float, y1: float, d0: float, d1: float,
		front: Rect2, side: Rect2, under := false, capped := false) -> void:
	# Corners: l/r along t, b/u in height, i/x at depth d0 (in) or d1 (out).
	var lbi := o + t * a0 + Vector3(0, y0, 0) + n * d0
	var da := t * (a1 - a0)
	var dy := Vector3(0, y1 - y0, 0)
	var dd := n * (d1 - d0)
	var lbx := lbi + dd
	var rbx := lbx + da
	var lux := lbx + dy
	var rux := rbx + dy
	var rbi := lbi + da
	var lui := lbi + dy
	var rui := rbi + dy
	_quad(key, lbx, rbx, rux, lux, n, front)
	if not capped:   # (capped: something sits on top of it, so its top is never seen)
		_quad(key, lux, rux, rui, lui, Vector3.UP, side)
	_quad(key, rbx, rbi, rui, rux, t, side)
	_quad(key, lbi, lbx, lux, lui, -t, side)
	if under or y0 > 0.3:
		_quad(key, lbi, rbi, rbx, lbx, Vector3.DOWN, side)


## A sloped fabric awning: top sheet from the wall down to the front, a valance, two cheeks and the underside.
func _awning(o: Vector3, n: Vector3, t: Vector3, a0: float, a1: float, y: float, depth: float, which: int) -> void:
	var r := Rect2((which % 4) * 128 + 2, 258, 124, 44)       # the sheet
	var val := Rect2((which % 4) * 128 + 2, 302, 124, 16)     # the scalloped valance
	var drop := 0.42
	var vh := 0.22
	var p := func(a: float, yy: float, d: float) -> Vector3: return _l(o, n, t, a, yy, d)
	var slope_n := (n * drop + Vector3.UP * depth).normalized()
	_quad("gf_kit", p.call(a0, y - drop, depth), p.call(a1, y - drop, depth), p.call(a1, y, 0.0), p.call(a0, y, 0.0), slope_n, r)
	_quad("gf_kit", p.call(a0, y - drop - vh, depth), p.call(a1, y - drop - vh, depth), p.call(a1, y - drop, depth), p.call(a0, y - drop, depth), n, val)
	_quad("gf_kit", p.call(a0, y - drop - vh, 0.0), p.call(a1, y - drop - vh, 0.0), p.call(a1, y - drop - vh, depth), p.call(a0, y - drop - vh, depth), Vector3.DOWN, val)
	for end in [[a0, -t], [a1, t]]:
		var a: float = end[0]
		var cheek: Array[Vector3] = [p.call(a, y - drop - vh, 0.0), p.call(a, y - drop - vh, depth), p.call(a, y - drop, depth), p.call(a, y, 0.0)]
		_quad("gf_kit", cheek[0], cheek[1], cheek[2], cheek[3], end[1], val)
	# Two thin rods from the wall to the front edge.
	for a in [a0 + 0.15, a1 - 0.15]:
		_lbox("gf_kit", o, n, t, a - 0.02, a + 0.02, y - drop - 0.05, y - drop - 0.01, 0.0, depth, TRIM["metal"], TRIM["metal"], true)


## A lit pictogram box standing out from the wall on a bracket, its two faces along the street.
func _pict_box(o: Vector3, n: Vector3, t: Vector3, a: float, y: float, which: int) -> void:
	var r := Rect2((which % PICTS) * 64 + 2, 322, 60, 60)
	var d0 := 0.1
	var d1 := 0.62
	var y0 := y - 0.26
	var y1 := y + 0.26
	var p := func(aa: float, yy: float, d: float) -> Vector3: return _l(o, n, t, aa, yy, d)
	var e := 0.06
	# Faces seen from either way along the street, so the symbol reads to someone walking toward it.
	_quad("gf_kit", p.call(a + e, y0, d0), p.call(a + e, y0, d1), p.call(a + e, y1, d1), p.call(a + e, y1, d0), t, r)
	_quad("gf_kit", p.call(a - e, y0, d1), p.call(a - e, y0, d0), p.call(a - e, y1, d0), p.call(a - e, y1, d1), -t, r)
	_quad("gf_kit", p.call(a - e, y1, d0), p.call(a + e, y1, d0), p.call(a + e, y1, d1), p.call(a - e, y1, d1), Vector3.UP, TRIM["metal"])
	_quad("gf_kit", p.call(a - e, y0, d1), p.call(a + e, y0, d1), p.call(a + e, y0, d0), p.call(a - e, y0, d0), Vector3.DOWN, TRIM["metal"])
	_quad("gf_kit", p.call(a - e, y0, d1), p.call(a + e, y0, d1), p.call(a + e, y1, d1), p.call(a - e, y1, d1), n, TRIM["metal"])
	_lbox("gf_kit", o, n, t, a - 0.03, a + 0.03, y1, y1 + 0.05, 0.0, d1 - 0.05, TRIM["metal"], TRIM["metal"], true)


## One quad (c0 bottom-left, c1 bottom-right, c2 top-right, c3 top-left as seen from its front), cut into pieces
## about 2 m across so vertex lighting has vertices to work with, UV-mapped onto `rect` of the atlas.
func _quad(key: String, c0: Vector3, c1: Vector3, c2: Vector3, c3: Vector3, n: Vector3, rect: Rect2) -> void:
	var st: SurfaceTool = _sts.get(key)
	if st == null:
		st = _sink.call(key)
		_sts[key] = st
	var nu := maxi(1, ceili(c0.distance_to(c1) / 2.0))
	var nv := maxi(1, ceili(c0.distance_to(c3) / 2.0))
	var uv0 := rect.position / float(T)
	var uv1 := rect.end / float(T)
	# All pieces are coplanar, so the winding is settled once: front faces are clockwise seen from outside.
	var flip := (c1 - c0).cross(c3 - c0).dot(n) > 0.0
	st.set_normal(n)
	for i in nu:
		var s0 := float(i) / nu
		var s1 := float(i + 1) / nu
		var b0 := c0.lerp(c1, s0)
		var b1 := c0.lerp(c1, s1)
		var t0_ := c3.lerp(c2, s0)
		var t1_ := c3.lerp(c2, s1)
		var u0 := lerpf(uv0.x, uv1.x, s0)
		var u1 := lerpf(uv0.x, uv1.x, s1)
		for j in nv:
			var v0 := float(j) / nv
			var v1 := float(j + 1) / nv
			var p0 := b0.lerp(t0_, v0)
			var p1 := b1.lerp(t1_, v0)
			var p2 := b1.lerp(t1_, v1)
			var p3 := b0.lerp(t0_, v1)
			var w0 := lerpf(uv1.y, uv0.y, v0)
			var w1 := lerpf(uv1.y, uv0.y, v1)
			if flip:
				_vert(st, p0, Vector2(u0, w0)); _vert(st, p2, Vector2(u1, w1)); _vert(st, p1, Vector2(u1, w0))
				_vert(st, p0, Vector2(u0, w0)); _vert(st, p3, Vector2(u0, w1)); _vert(st, p2, Vector2(u1, w1))
			else:
				_vert(st, p0, Vector2(u0, w0)); _vert(st, p1, Vector2(u1, w0)); _vert(st, p2, Vector2(u1, w1))
				_vert(st, p0, Vector2(u0, w0)); _vert(st, p2, Vector2(u1, w1)); _vert(st, p3, Vector2(u0, w1))
	stats["tris"] += 2 * nu * nv


func _vert(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.add_vertex(p)


static func _h(key: Vector3, k: int) -> int:
	return absi(hash(Vector4i(int(key.x), int(key.y), int(key.z), k)))


# --- textures --------------------------------------------------------------------------------

static func fronts() -> ImageTexture:
	return _cached("fronts")


static func kit() -> ImageTexture:
	return _cached("kit")


## A painted atlas from user://texcache/gf/, painting and storing it on a miss. The key holds a hash of this
## script and textures_hd.gd (its grade), so any change repaints; stale "gf_" files are removed once a run (only those).
static func _cached(name: String) -> ImageTexture:
	if _made.has(name):
		return _made[name]
	_made[name] = _load_or_paint(name)
	return _made[name]


static func _load_or_paint(name: String) -> ImageTexture:
	if _stamp == "":
		var src := FileAccess.get_file_as_string("res://scripts/groundfloor.gd") + FileAccess.get_file_as_string("res://scripts/textures_hd.gd")
		_stamp = "%x" % (src.hash() if src != "" else 1)
		_prune()
	var path := CACHE + "gf_%s_%s.res" % [name, _stamp]
	if FileAccess.file_exists(path):
		var hit = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if hit is ImageTexture:
			return hit
	var t0 := Time.get_ticks_msec()
	var img: Image = _paint_fronts() if name == "fronts" else _paint_kit()
	if OS.get_environment("LOWLIGHT_GF_STATS") != "":
		print("GROUND FLOORS painted %s in %d ms" % [name, Time.get_ticks_msec() - t0])
	# The palette (30 Nov 2026, textures_hd.gd): fronts, frames and fascias muted; the lit interiors keep their light
	# but lose the candy (pastel pinks and mints).
	Hd.grade(img, 0.3, 0.92, 0.03, 0.42)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	DirAccess.make_dir_recursive_absolute(CACHE)
	ResourceSaver.save(tex, path)
	return tex


static func _prune() -> void:
	var dir := DirAccess.open(CACHE)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("gf_") and not f.ends_with("_" + _stamp + ".res"):
			dir.remove(f)


# Painting kit. Alpha 0 is a self-lit pixel.

static func _rng(name: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("gf_" + name)
	return r


static func _lit(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


static func _r(img: Image, x: int, y: int, wd: int, ht: int, c: Color) -> void:
	if wd > 0 and ht > 0:
		img.fill_rect(Rect2i(x, y, wd, ht), c)


## Fills a rectangle with grain: each pixel nudged lighter or darker, keeping its alpha.
static func _grain(img: Image, x: int, y: int, wd: int, ht: int, amount: float, rng: RandomNumberGenerator) -> void:
	for yy in range(y, y + ht):
		for xx in range(x, x + wd):
			var c := img.get_pixel(xx, yy)
			var f := rng.randf_range(-amount, amount)
			img.set_pixel(xx, yy, Color(clampf(c.r + f, 0, 1), clampf(c.g + f, 0, 1), clampf(c.b + f, 0, 1), c.a))


## Darkens toward the bottom (grime), keeping alpha.
static func _grime(img: Image, x: int, y: int, wd: int, ht: int, amount: float) -> void:
	for yy in range(y, y + ht):
		var f := amount * pow(float(yy - y) / float(ht), 2.0)
		for xx in range(x, x + wd):
			var c := img.get_pixel(xx, yy)
			img.set_pixel(xx, yy, Color(c.r * (1.0 - f), c.g * (1.0 - f), c.b * (1.0 - f), c.a))


## A vertical gradient of lit colour (an interior lit from above).
static func _glow_fill(img: Image, x: int, y: int, wd: int, ht: int, top: Color, bottom: Color) -> void:
	for yy in range(y, y + ht):
		var c := top.lerp(bottom, float(yy - y) / maxf(1.0, float(ht - 1)))
		img.fill_rect(Rect2i(x, yy, wd, 1), _lit(c))


## Lit glass streaks: thin diagonal lighter lines over a glass area (keeps alpha).
static func _glare(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	for k in 3:
		var start := rng.randi_range(-ht, wd)
		var thick := rng.randi_range(2, 5)
		for yy in ht:
			for d in thick:
				var xx := start + (ht - yy) / 2 + d
				if xx >= 0 and xx < wd:
					var c := img.get_pixel(x + xx, y + yy)
					img.set_pixel(x + xx, y + yy, Color(minf(c.r + 0.06, 1), minf(c.g + 0.06, 1), minf(c.b + 0.07, 1), c.a))


## A frame: a dark border with a lighter top-left edge.
static func _frame(img: Image, x: int, y: int, wd: int, ht: int, c: Color, thick := 3) -> void:
	_r(img, x, y, wd, thick, c)
	_r(img, x, y + ht - thick, wd, thick, c)
	_r(img, x, y, thick, ht, c)
	_r(img, x + wd - thick, y, thick, ht, c)
	_r(img, x, y, wd, 1, c.lightened(0.25))
	_r(img, x, y, 1, ht, c.lightened(0.18))


## Shelves of goods inside lit glass: rows of small shapes (bottles, boxes, cans) in muted colours, lit.
static func _goods(img: Image, x: int, y: int, wd: int, ht: int, rows: int, shelf: Color, rng: RandomNumberGenerator, palette: Array) -> void:
	var gap := ht / rows
	for r in rows:
		var base := y + (r + 1) * gap - 3
		_r(img, x, base, wd, 3, _lit(shelf))
		_r(img, x, base + 3, wd, 1, _lit(shelf.darkened(0.5)))
		var xx := x + rng.randi_range(1, 4)
		while xx < x + wd - 4:
			var kind := rng.randi() % 4
			var col: Color = palette[rng.randi() % palette.size()]
			col = col.darkened(rng.randf_range(0.0, 0.35))
			var gw := 0
			var gh := 0
			match kind:
				0:  # bottle
					gw = 3
					gh = rng.randi_range(9, 14)
					_r(img, xx, base - gh, gw, gh - 3, _lit(col))
					_r(img, xx + 1, base - gh - 3, 1, 3, _lit(col.darkened(0.3)))
				1:  # box
					gw = rng.randi_range(5, 9)
					gh = rng.randi_range(6, 12)
					_r(img, xx, base - gh, gw, gh, _lit(col))
					_r(img, xx, base - gh, gw, 1, _lit(col.lightened(0.25)))
					_r(img, xx + gw - 1, base - gh, 1, gh, _lit(col.darkened(0.35)))
				2:  # cans
					gw = 4
					for s in rng.randi_range(1, 3):
						_r(img, xx, base - 5 * (s + 1), 4, 5, _lit(col))
						_r(img, xx, base - 5 * (s + 1), 4, 1, _lit(col.lightened(0.3)))
				_:
					gw = rng.randi_range(2, 5)   # a gap
			xx += gw + rng.randi_range(1, 3)


# --- the fronts atlas ------------------------------------------------------------------------------

static func _paint_fronts() -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.07, 0.09))
	var painters := [_f_shop, _f_deli, _f_boutique, _f_noodle, _f_clinic, _f_capsule, _f_lobby, _f_shutter,
		_f_shutter_paint, _f_half, _f_loading, _f_dark]
	for i in painters.size():
		var x := 1 + (i % 3) * FRONT_W
		var y := (i / 3) * FRONT_H
		(painters[i] as Callable).call(img, x, y, FRONT_W, FRONT_H, _rng("front%d" % i))
	# Lit interiors are kept a little under the windows above them, so a street of shops does not glare.
	for yy in T:
		for xx in T:
			var c := img.get_pixel(xx, yy)
			if c.a < 0.5:
				img.set_pixel(xx, yy, Color(c.r * LIT_SHARE, c.g * LIT_SHARE, c.b * LIT_SHARE, 0.0))
	return img


## The glazing of a shopfront: kick plate, frame, transom bar, mullions; returns the glass rect.
static func _glazing(img: Image, x: int, y: int, wd: int, ht: int, frame: Color, mullions: int, kick: int) -> Rect2i:
	_r(img, x, y, wd, ht, frame)
	_r(img, x, y + ht - kick, wd, kick, frame.darkened(0.3))
	_r(img, x, y + ht - kick, wd, 1, frame.lightened(0.3))
	var g := Rect2i(x + 3, y + 4, wd - 6, ht - kick - 6)
	return g


static func _mullions(img: Image, g: Rect2i, frame: Color, count: int) -> void:
	for k in range(1, count):
		var mx := g.position.x + g.size.x * k / count
		_r(img, mx - 1, g.position.y, 3, g.size.y, frame)
		_r(img, mx - 1, g.position.y, 1, g.size.y, frame.lightened(0.25))
	_r(img, g.position.x, g.position.y + 14, g.size.x, 2, frame)       # transom bar


static func _f_shop(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.12, 0.11, 0.12)
	var g := _glazing(img, x, y, wd, ht, frame, 2, 20)
	_glow_fill(img, g.position.x, g.position.y, g.size.x, g.size.y, Color(0.62, 0.5, 0.36), Color(0.36, 0.26, 0.2))
	_r(img, g.position.x, g.position.y + 2, g.size.x, 3, _lit(Color(0.95, 0.88, 0.7)))      # ceiling lights
	var pal := [Color(0.8, 0.3, 0.25), Color(0.3, 0.55, 0.7), Color(0.85, 0.7, 0.3), Color(0.4, 0.65, 0.4), Color(0.75, 0.45, 0.6), Color(0.85, 0.8, 0.75)]
	_goods(img, g.position.x + 2, g.position.y + 18, g.size.x - 4, g.size.y - 20, 4, Color(0.35, 0.28, 0.22), rng, pal)
	_glare(img, g.position.x, g.position.y, g.size.x, g.size.y, rng)
	_mullions(img, g, frame, 2)
	_grain(img, x, y + ht - 20, wd, 20, 0.03, rng)


static func _f_deli(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.2, 0.1, 0.12)
	var g := _glazing(img, x, y, wd, ht, frame, 3, 18)
	_glow_fill(img, g.position.x, g.position.y, g.size.x, g.size.y, Color(0.66, 0.42, 0.44), Color(0.34, 0.2, 0.24))
	# A chiller cabinet glowing cyan at one side.
	var cw := g.size.x / 3
	_glow_fill(img, g.position.x + g.size.x - cw, g.position.y + 16, cw - 2, g.size.y - 18, Color(0.45, 0.8, 0.85), Color(0.2, 0.42, 0.5))
	var pal := [Color(0.9, 0.85, 0.8), Color(0.7, 0.3, 0.3), Color(0.9, 0.6, 0.2), Color(0.4, 0.7, 0.5)]
	_goods(img, g.position.x + g.size.x - cw + 2, g.position.y + 18, cw - 6, g.size.y - 22, 4, Color(0.25, 0.45, 0.5), rng, pal)
	# Hanging goods on a rail and a counter.
	var rail := g.position.y + 20
	_r(img, g.position.x + 2, rail, g.size.x - cw - 4, 2, Color(0.15, 0.12, 0.12))
	for k in 9:
		var hx := g.position.x + 6 + k * (g.size.x - cw - 12) / 9
		var hh := rng.randi_range(10, 22)
		_r(img, hx, rail + 2, 3, hh, _lit(Color(0.55, 0.22, 0.18).darkened(rng.randf_range(0, 0.4))))
	var counter := g.position.y + g.size.y - 26
	_r(img, g.position.x, counter, g.size.x - cw, 26, Color(0.18, 0.14, 0.14))
	_r(img, g.position.x, counter, g.size.x - cw, 2, _lit(Color(0.8, 0.7, 0.6)))
	_glare(img, g.position.x, g.position.y, g.size.x, g.size.y, rng)
	_mullions(img, g, frame, 3)


static func _f_boutique(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.55, 0.57, 0.6)
	var g := _glazing(img, x, y, wd, ht, frame, 2, 10)
	_glow_fill(img, g.position.x, g.position.y, g.size.x, g.size.y, Color(0.4, 0.44, 0.5), Color(0.5, 0.54, 0.6))
	# Back wall panels and a lit floor line.
	for k in 4:
		_r(img, g.position.x + k * g.size.x / 4, g.position.y + 16, 1, g.size.y - 40, _lit(Color(0.38, 0.42, 0.5)))
	_r(img, g.position.x, g.position.y + g.size.y - 24, g.size.x, 2, _lit(Color(0.9, 0.95, 1.0)))
	# Plinths with a single object on each, and a rail of hanging garments.
	for k in 3:
		var px := g.position.x + 12 + k * (g.size.x - 30) / 2
		var py := g.position.y + g.size.y - 24
		_r(img, px, py - 18, 14, 18, _lit(Color(0.85, 0.87, 0.9)))
		_r(img, px + 13, py - 18, 1, 18, _lit(Color(0.6, 0.62, 0.66)))
		var oc: Color = [Color(0.85, 0.25, 0.45), Color(0.2, 0.25, 0.3), Color(0.9, 0.75, 0.3)][k]
		_r(img, px + 3, py - 30, 8, 12, _lit(oc))
		_r(img, px + 5, py - 34, 4, 4, _lit(oc.darkened(0.3)))
	var rail := g.position.y + 22
	_r(img, g.position.x + 30, rail, g.size.x - 60, 2, _lit(Color(0.3, 0.3, 0.32)))
	for k in 6:
		var gx := g.position.x + 34 + k * (g.size.x - 72) / 6
		var gc := Color.from_hsv(rng.randf(), 0.35, 0.45)
		_r(img, gx, rail + 2, 9, 26, _lit(gc))
		_r(img, gx + 1, rail + 28, 7, 6, _lit(gc.darkened(0.2)))
	_glare(img, g.position.x, g.position.y, g.size.x, g.size.y, rng)
	_mullions(img, g, frame, 2)


static func _f_noodle(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.16, 0.1, 0.08)
	_r(img, x, y, wd, ht, frame)
	# Kitchen behind, lit warm.
	_glow_fill(img, x + 3, y + 30, wd - 6, 58, Color(0.75, 0.48, 0.25), Color(0.5, 0.28, 0.14))
	# Steel hood, pots and a row of bowls.
	_r(img, x + 20, y + 32, wd - 40, 10, _lit(Color(0.42, 0.42, 0.44)))
	_r(img, x + 20, y + 41, wd - 40, 1, _lit(Color(0.2, 0.2, 0.22)))
	for k in 3:
		var px := x + 30 + k * 40
		_r(img, px, y + 58, 20, 14, _lit(Color(0.25, 0.25, 0.27)))
		_r(img, px - 2, y + 58, 24, 2, _lit(Color(0.5, 0.5, 0.52)))
		_r(img, px + 4, y + 52, 3, 6, _lit(Color(0.9, 0.85, 0.8)))   # steam
		_r(img, px + 11, y + 48, 2, 7, _lit(Color(0.85, 0.8, 0.78)))
	# Hanging lanterns.
	for k in 4:
		var lx := x + 12 + k * (wd - 30) / 3
		_r(img, lx + 3, y + 26, 1, 6, Color(0.1, 0.1, 0.1))
		_r(img, lx, y + 32, 8, 11, _lit(Color(0.95, 0.28, 0.2)))
		_r(img, lx + 1, y + 31, 6, 1, _lit(Color(0.4, 0.15, 0.1)))
		_r(img, lx + 1, y + 43, 6, 1, _lit(Color(0.4, 0.15, 0.1)))
	# The counter and stools (dark against the low wall).
	_r(img, x + 3, y + 86, wd - 6, 5, _lit(Color(0.7, 0.55, 0.38)))
	_r(img, x + 3, y + 91, wd - 6, ht - 94, Color(0.2, 0.12, 0.09))
	for k in 5:
		var sx := x + 12 + k * (wd - 30) / 4
		_r(img, sx, y + 98, 12, 3, Color(0.08, 0.06, 0.06))
		_r(img, sx + 5, y + 101, 2, ht - 104, Color(0.08, 0.06, 0.06))
	_grain(img, x + 3, y + 91, wd - 6, ht - 94, 0.03, rng)
	# Cloth strips across the top: indigo with a pale disc, slit into panels.
	_r(img, x, y, wd, 30, Color(0.16, 0.16, 0.34))
	for k in 6:
		var cx := x + k * wd / 6
		_r(img, cx, y, 1, 30, Color(0.06, 0.06, 0.12))
	_disc(img, x + wd / 2, y + 14, 8, Color(0.75, 0.72, 0.66))
	_disc(img, x + wd / 2, y + 14, 4, Color(0.16, 0.16, 0.34))
	_grain(img, x, y, wd, 30, 0.025, rng)


static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for yy in range(-r, r + 1):
		for xx in range(-r, r + 1):
			if xx * xx + yy * yy <= r * r:
				img.set_pixel(cx + xx, cy + yy, c)


static func _f_clinic(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.62, 0.65, 0.66)
	var g := _glazing(img, x, y, wd, ht, frame, 2, 12)
	_glow_fill(img, g.position.x, g.position.y, g.size.x, g.size.y, Color(0.46, 0.62, 0.57), Color(0.3, 0.42, 0.4))
	var pal := [Color(0.92, 0.94, 0.94), Color(0.7, 0.85, 0.95), Color(0.95, 0.75, 0.8), Color(0.8, 0.95, 0.8)]
	_goods(img, g.position.x + 4, g.position.y + 18, g.size.x / 2 - 8, g.size.y - 40, 4, Color(0.75, 0.8, 0.8), rng, pal)
	# A counter and a frosted band across the lower glass.
	_r(img, g.position.x + g.size.x / 2 + 6, g.position.y + g.size.y - 34, g.size.x / 2 - 10, 34, _lit(Color(0.62, 0.66, 0.66)))
	_r(img, g.position.x + g.size.x / 2 + 6, g.position.y + g.size.y - 34, g.size.x / 2 - 10, 2, _lit(Color(0.4, 0.85, 0.6)))
	_r(img, g.position.x, g.position.y + g.size.y - 22, g.size.x, 10, _lit(Color(0.52, 0.6, 0.58)))
	for k in 12:
		_r(img, g.position.x + k * g.size.x / 12, g.position.y + g.size.y - 22, 1, 10, _lit(Color(0.55, 0.65, 0.64)))
	_glare(img, g.position.x, g.position.y, g.size.x, g.size.y, rng)
	_mullions(img, g, frame, 2)


static func _f_capsule(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.18, 0.19, 0.22)
	_r(img, x, y, wd, ht, frame)
	_grain(img, x, y, wd, ht, 0.02, rng)
	# Two rows of three capsule hatches; some lit (open), some shut with an amber dot.
	for row in 2:
		for col in 3:
			var hx := x + 8 + col * (wd - 16) / 3
			var hy := y + 10 + row * 52
			var hw := (wd - 16) / 3 - 8
			var hh := 44
			_r(img, hx - 2, hy - 2, hw + 4, hh + 4, Color(0.3, 0.31, 0.34))
			_r(img, hx - 2, hy - 2, hw + 4, 1, Color(0.45, 0.46, 0.5))
			if rng.randf() < 0.55:
				var c := Color(0.85, 0.62, 0.4) if rng.randf() < 0.6 else Color(0.5, 0.7, 0.9)
				_glow_fill(img, hx, hy, hw, hh, c, c.darkened(0.45))
				_r(img, hx + 2, hy + hh - 8, hw - 4, 6, _lit(c.darkened(0.6)))   # bedding
			else:
				_r(img, hx, hy, hw, hh, Color(0.24, 0.25, 0.28))
				for k in 6:
					_r(img, hx, hy + 4 + k * 7, hw, 1, Color(0.18, 0.19, 0.21))
				_r(img, hx + hw - 6, hy + hh / 2, 3, 3, _lit(Color(1.0, 0.6, 0.15)))
	# A ladder rail between the rows.
	_r(img, x + 4, y + 59, wd - 8, 2, Color(0.4, 0.4, 0.42))


static func _f_lobby(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.32, 0.34, 0.38)
	_r(img, x, y, wd, ht, frame)
	var g := Rect2i(x + 2, y + 2, wd - 4, ht - 4)
	_glow_fill(img, g.position.x, g.position.y, g.size.x, g.size.y, Color(0.5, 0.52, 0.56), Color(0.32, 0.3, 0.3))
	# Back wall stone panels, ceiling light lines, the reception desk, a plant.
	for k in 5:
		_r(img, g.position.x + k * g.size.x / 5, g.position.y + 12, 1, 70, _lit(Color(0.36, 0.36, 0.4)))
	for k in 3:
		_r(img, g.position.x + 10 + k * 52, g.position.y + 5, 36, 2, _lit(Color(0.95, 0.95, 0.9)))
	_r(img, g.position.x + 40, g.position.y + 74, 80, 24, _lit(Color(0.16, 0.15, 0.16)))
	_r(img, g.position.x + 40, g.position.y + 74, 80, 2, _lit(Color(0.85, 0.75, 0.55)))
	_r(img, g.position.x + 8, g.position.y + 66, 14, 30, _lit(Color(0.12, 0.25, 0.14)))
	_r(img, g.position.x + 10, g.position.y + 94, 10, 10, _lit(Color(0.22, 0.2, 0.2)))
	_r(img, g.position.x, g.position.y + g.size.y - 12, g.size.x, 12, _lit(Color(0.42, 0.42, 0.44)))   # polished floor
	_glare(img, g.position.x, g.position.y, g.size.x, g.size.y, rng)
	for k in range(1, 4):
		var mx := g.position.x + g.size.x * k / 4
		_r(img, mx - 1, g.position.y, 2, g.size.y, frame)
	_r(img, g.position.x, g.position.y + 30, g.size.x, 2, frame)


static func _ribs(img: Image, x: int, y: int, wd: int, ht: int, base: Color, rng: RandomNumberGenerator) -> void:
	_r(img, x, y, wd, ht, base)
	for yy in range(y, y + ht, 5):
		_r(img, x, yy, wd, 1, base.lightened(0.22))
		_r(img, x, yy + 3, wd, 1, base.darkened(0.3))
	_grain(img, x, y, wd, ht, 0.035, rng)
	# Rust streaks.
	for k in 5:
		var sx := x + rng.randi_range(2, wd - 4)
		var len := rng.randi_range(10, ht / 2)
		for yy in range(ht - len, ht):
			var c := img.get_pixel(sx, y + yy)
			img.set_pixel(sx, y + yy, c.lerp(Color(0.35, 0.18, 0.1), 0.35))


static func _f_shutter(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	_r(img, x, y, wd, 8, Color(0.14, 0.14, 0.15))                    # the roller box
	_r(img, x, y + 7, wd, 1, Color(0.06, 0.06, 0.07))
	_ribs(img, x, y + 8, wd, ht - 12, Color(0.36, 0.37, 0.38), rng)
	_r(img, x, y + ht - 6, wd, 6, Color(0.18, 0.18, 0.19))           # bottom rail
	_r(img, x + wd / 2 - 4, y + ht - 12, 8, 6, Color(0.1, 0.1, 0.1))  # lock
	# Old paint on it: a few abstract blobs, no lettering.
	for k in 3:
		var bx := x + rng.randi_range(10, wd - 40)
		var by := y + rng.randi_range(40, ht - 40)
		var c := Color.from_hsv(rng.randf(), 0.45, 0.42)
		for s in 26:
			_r(img, bx + rng.randi_range(0, 28), by + rng.randi_range(0, 16), rng.randi_range(2, 6), 2, c)
	_grime(img, x, y + 8, wd, ht - 8, 0.45)


static func _f_shutter_paint(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	_r(img, x, y, wd, 8, Color(0.12, 0.12, 0.13))
	_ribs(img, x, y + 8, wd, ht - 12, Color(0.18, 0.34, 0.36), rng)
	_r(img, x, y + ht - 6, wd, 6, Color(0.1, 0.12, 0.12))
	# A painted emblem: a ring and three bars (an invented mark).
	var cx := x + wd / 2
	var cy := y + 52
	for yy in range(-20, 21):
		for xx in range(-20, 21):
			var d := sqrt(xx * xx + yy * yy)
			if d <= 20.0 and d >= 14.0:
				img.set_pixel(cx + xx, cy + yy, Color(0.78, 0.66, 0.3))
	for k in 3:
		_r(img, cx - 9, cy - 8 + k * 6, 18, 3, Color(0.78, 0.66, 0.3))
	_grain(img, cx - 21, cy - 21, 42, 42, 0.05, rng)
	_grime(img, x, y + 8, wd, ht - 8, 0.4)


static func _f_half(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var cut := 72
	# Below the shutter: a lit glimpse of crates and legs.
	_glow_fill(img, x, y + cut, wd, ht - cut, Color(0.7, 0.55, 0.35), Color(0.4, 0.28, 0.16))
	for k in 5:
		var cx := x + rng.randi_range(4, wd - 30)
		var cw := rng.randi_range(16, 28)
		var chh := rng.randi_range(14, 30)
		_r(img, cx, y + ht - chh, cw, chh, _lit(Color(0.3, 0.22, 0.14)))
		_r(img, cx, y + ht - chh, cw, 1, _lit(Color(0.55, 0.42, 0.26)))
	for k in 2:
		var lx := x + rng.randi_range(20, wd - 30)
		_r(img, lx, y + cut + 2, 4, 32, _lit(Color(0.1, 0.08, 0.08)))
		_r(img, lx + 8, y + cut + 2, 4, 32, _lit(Color(0.1, 0.08, 0.08)))
	_r(img, x, y, wd, 8, Color(0.14, 0.14, 0.15))
	_ribs(img, x, y + 8, wd, cut - 8, Color(0.4, 0.36, 0.3), rng)
	_r(img, x, y + cut - 4, wd, 4, Color(0.16, 0.15, 0.14))
	_grime(img, x, y + 8, wd, cut - 8, 0.25)


static func _f_loading(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	_r(img, x, y, wd, ht, Color(0.15, 0.15, 0.14))
	var inner := Rect2i(x + 10, y + 6, wd - 20, ht - 6)
	# Sectional door: four panels with ribs, a row of dark windows.
	_r(img, inner.position.x, inner.position.y, inner.size.x, inner.size.y, Color(0.42, 0.44, 0.4))
	for k in 4:
		var py := inner.position.y + k * inner.size.y / 4
		_r(img, inner.position.x, py, inner.size.x, 2, Color(0.22, 0.23, 0.21))
		_r(img, inner.position.x, py + 2, inner.size.x, 1, Color(0.6, 0.62, 0.58))
		for yy in range(py + 6, py + inner.size.y / 4 - 2, 4):
			_r(img, inner.position.x + 2, yy, inner.size.x - 4, 1, Color(0.36, 0.38, 0.34))
	for k in 4:
		_r(img, inner.position.x + 10 + k * (inner.size.x - 20) / 4, inner.position.y + inner.size.y / 4 + 6, 22, 8, Color(0.08, 0.09, 0.1))
	_grain(img, inner.position.x, inner.position.y, inner.size.x, inner.size.y, 0.04, rng)
	_grime(img, inner.position.x, inner.position.y, inner.size.x, inner.size.y, 0.5)
	# Hazard stripes down both jambs.
	for side in [x, x + wd - 10]:
		for yy in range(y, y + ht):
			for xx in 10:
				var on := ((xx + yy) / 6) % 2 == 0
				img.set_pixel(side + xx, yy, Color(0.75, 0.6, 0.1) if on else Color(0.08, 0.08, 0.08))
	_grime(img, x, y, wd, ht, 0.3)


static func _f_dark(img: Image, x: int, y: int, wd: int, ht: int, rng: RandomNumberGenerator) -> void:
	var frame := Color(0.1, 0.1, 0.11)
	var g := _glazing(img, x, y, wd, ht, frame, 2, 20)
	for yy in g.size.y:
		var c := Color(0.07, 0.08, 0.11).lerp(Color(0.13, 0.13, 0.17), float(yy) / g.size.y)
		_r(img, g.position.x, g.position.y + yy, g.size.x, 1, c)
	# Empty shelves, a few blank sheets taped up, and one standby light.
	for k in 3:
		_r(img, g.position.x + 4, g.position.y + 30 + k * 24, g.size.x - 8, 2, Color(0.16, 0.16, 0.19))
	for k in 3:
		var sx := g.position.x + rng.randi_range(6, g.size.x - 24)
		var sy := g.position.y + rng.randi_range(18, g.size.y - 30)
		_r(img, sx, sy, 16, 22, Color(0.5, 0.5, 0.46))
		_r(img, sx + 2, sy + 4, 12, 1, Color(0.38, 0.38, 0.35))
		_r(img, sx + 2, sy + 8, 9, 1, Color(0.38, 0.38, 0.35))
	_r(img, g.position.x + g.size.x - 10, g.position.y + g.size.y - 10, 2, 2, _lit(Color(0.2, 0.9, 0.4)))
	_glare(img, g.position.x, g.position.y, g.size.x, g.size.y, rng)
	_mullions(img, g, frame, 2)
	_grain(img, x, y + ht - 20, wd, 20, 0.03, rng)


# --- the kit atlas ---------------------------------------------------------------------------------

static func _paint_kit() -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.1, 0.11))
	var rng := _rng("kit")
	_k_door_glass(img, KIT_DOOR["glass"], rng)
	_k_door_stair(img, KIT_DOOR["stair"], rng)
	_k_door_lobby(img, KIT_DOOR["lobby"], rng)
	_k_door_dock(img, KIT_DOOR["dock"], rng)
	_k_door_dark(img, KIT_DOOR["dark"], rng)
	_k_grille(img, KIT_GRILLE, rng)
	_k_hatch(img, KIT_HATCH, rng)
	var lit_cols := [Color(1.0, 0.3, 0.6), Color(0.3, 0.95, 1.0), Color(1.0, 0.7, 0.2), Color(0.4, 1.0, 0.5), Color(0.7, 0.45, 1.0), Color(0.95, 0.95, 0.9)]
	var paint_cols := [Color(0.42, 0.12, 0.12), Color(0.1, 0.3, 0.32), Color(0.5, 0.38, 0.12), Color(0.24, 0.24, 0.26), Color(0.12, 0.16, 0.34), Color(0.26, 0.3, 0.14)]
	for k in SIGN_ROWS:
		_k_sign(img, 0, 128 + k * 21, lit_cols[k], true, rng)
		_k_sign(img, 256, 128 + k * 21, paint_cols[k], false, rng)
	var awn := [[Color(0.55, 0.1, 0.12), Color(0.78, 0.74, 0.66)], [Color(0.08, 0.28, 0.36), Color(0.7, 0.74, 0.72)],
		[Color(0.5, 0.36, 0.08), Color(0.16, 0.14, 0.12)], [Color(0.26, 0.12, 0.36), Color(0.62, 0.58, 0.68)]]
	for k in AWNINGS:
		_k_awning(img, k * 128, 256, awn[k][0], awn[k][1], rng)
	for k in PICTS:
		_k_pict(img, k * 64, 320, k)
	_k_trims(img, rng)
	return img


static func _k_door_glass(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 64, 128, Color(0.14, 0.14, 0.15))
	_glow_fill(img, x + 6, y + 6, 52, 100, Color(0.7, 0.6, 0.45), Color(0.42, 0.34, 0.26))
	_glare(img, x + 6, y + 6, 52, 100, rng)
	_r(img, x + 8, y + 60, 48, 3, Color(0.6, 0.6, 0.62))            # push bar
	_r(img, x + 4, y + 106, 56, 22, Color(0.2, 0.2, 0.22))          # kick plate
	_r(img, x + 4, y + 106, 56, 1, Color(0.45, 0.45, 0.48))
	_frame(img, x, y, 64, 128, Color(0.14, 0.14, 0.15), 4)


static func _k_door_stair(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 64, 128, Color(0.26, 0.27, 0.3))
	_grain(img, x, y, 64, 128, 0.03, rng)
	_r(img, x + 22, y + 16, 20, 26, Color(0.1, 0.1, 0.1))
	_glow_fill(img, x + 24, y + 18, 16, 22, Color(0.6, 0.5, 0.3), Color(0.35, 0.28, 0.18))
	for k in 3:                                                      # wired glass
		_r(img, x + 24 + k * 6, y + 18, 1, 22, _lit(Color(0.25, 0.2, 0.14)))
	_r(img, x + 50, y + 66, 6, 3, Color(0.6, 0.6, 0.6))             # handle
	for k in 4:                                                      # scuffs
		_r(img, x + rng.randi_range(4, 50), y + rng.randi_range(80, 120), rng.randi_range(4, 10), 1, Color(0.36, 0.37, 0.4))
	_grime(img, x, y, 64, 128, 0.35)
	_frame(img, x, y, 64, 128, Color(0.12, 0.12, 0.13), 3)


static func _k_door_lobby(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 128, 128, Color(0.58, 0.6, 0.64))
	for leaf in 2:
		var lx := x + 5 + leaf * 60
		_glow_fill(img, lx, y + 6, 58, 120, Color(0.72, 0.74, 0.76), Color(0.42, 0.4, 0.4))
		_glare(img, lx, y + 6, 58, 120, rng)
		_r(img, lx + (50 if leaf == 0 else 4), y + 50, 3, 30, Color(0.8, 0.8, 0.82))   # pull handles
	_r(img, x + 63, y + 4, 2, 124, Color(0.58, 0.6, 0.64))
	_frame(img, x, y, 128, 128, Color(0.58, 0.6, 0.64), 5)


static func _k_door_dock(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 64, 128, Color(0.24, 0.3, 0.26))
	_grain(img, x, y, 64, 128, 0.04, rng)
	_r(img, x + 20, y + 14, 24, 14, Color(0.06, 0.07, 0.08))
	_r(img, x + 50, y + 64, 6, 3, Color(0.6, 0.6, 0.55))
	for yy in range(y + 112, y + 128):
		for xx in 64:
			img.set_pixel(x + xx, yy, Color(0.72, 0.56, 0.1) if ((xx + yy) / 5) % 2 == 0 else Color(0.08, 0.08, 0.08))
	_grime(img, x, y, 64, 128, 0.4)
	_frame(img, x, y, 64, 128, Color(0.12, 0.13, 0.12), 3)


static func _k_door_dark(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 64, 128, Color(0.12, 0.12, 0.13))
	for yy in 100:
		_r(img, x + 6, y + 6 + yy, 52, 1, Color(0.06, 0.07, 0.1).lerp(Color(0.12, 0.12, 0.16), float(yy) / 100.0))
	_glare(img, x + 6, y + 6, 52, 100, rng)
	_r(img, x + 8, y + 60, 48, 3, Color(0.3, 0.3, 0.32))
	_frame(img, x, y, 64, 128, Color(0.12, 0.12, 0.13), 4)


static func _k_grille(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 64, 128, Color(0.05, 0.05, 0.06))
	for yy in 128:
		for xx in 64:
			if (xx + yy) % 10 == 0 or (xx - yy + 640) % 10 == 0:
				img.set_pixel(x + xx, y + yy, Color(0.3, 0.3, 0.32))
	_frame(img, x, y, 64, 128, Color(0.2, 0.2, 0.22), 3)


static func _k_hatch(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := int(r.position.x)
	var y := int(r.position.y)
	_r(img, x, y, 64, 128, Color(0.3, 0.3, 0.32))
	_grain(img, x, y, 64, 128, 0.04, rng)
	_frame(img, x + 8, y + 30, 48, 48, Color(0.2, 0.2, 0.22), 2)
	_grime(img, x, y, 64, 128, 0.4)


## A sign band 256 x 21: lit glyph blocks on a dark lit field (lit), or a painted fascia with raised marks (painted).
static func _k_sign(img: Image, x: int, y: int, c: Color, lit: bool, rng: RandomNumberGenerator) -> void:
	if lit:
		_r(img, x, y, 256, 21, Color(0.08, 0.08, 0.09))
		_r(img, x + 2, y + 2, 252, 17, _lit(c.darkened(0.78)))
		# A disc mark, then invented glyphs from a 3 x 5 grid of blocks (never letters of a real script).
		_disc(img, x + 11, y + 10, 6, _lit(c))
		_disc(img, x + 11, y + 10, 3, _lit(c.darkened(0.6)))
		var gx := x + 24
		var count := rng.randi_range(5, 9)
		for g in count:
			var mask := rng.randi()
			for row in 5:
				for col in 3:
					if (mask >> (row * 3 + col)) & 1 and not (row == 2 and col == 1):
						_r(img, gx + col * 3, y + 3 + row * 3, 3, 3, _lit(c))
			_r(img, gx, y + 18, 9, 1, _lit(c.darkened(0.5)))
			gx += 14
			if gx > x + 240:
				break
		_r(img, x + 248, y + 4, 3, 13, _lit(c.darkened(0.3)))
	else:
		_r(img, x, y, 256, 21, c)
		_r(img, x, y, 256, 1, c.lightened(0.25))
		_r(img, x, y + 20, 256, 1, c.darkened(0.5))
		var gx := x + 20
		for g in rng.randi_range(3, 6):
			var mask := rng.randi()
			for row in 5:
				for col in 3:
					if (mask >> (row * 3 + col)) & 1:
						_r(img, gx + col * 3, y + 3 + row * 3, 3, 3, c.lightened(0.16))
			gx += 16
		for k in [x + 4, x + 250]:                                   # bolts
			_r(img, k, y + 9, 2, 2, c.lightened(0.4))
		_grain(img, x, y, 256, 21, 0.03, rng)
		_grime(img, x, y, 256, 21, 0.25)


static func _k_awning(img: Image, x: int, y: int, a: Color, b: Color, rng: RandomNumberGenerator) -> void:
	for yy in 64:
		for xx in 128:
			var c := a if (xx / 16) % 2 == 0 else b
			if yy < 46:
				c = c.darkened(0.25 * (1.0 - float(yy) / 46.0))     # the sheet, darker toward the wall
			img.set_pixel(x + xx, y + yy, c)
	# The valance (y 46..62): a scalloped lower edge.
	for xx in 128:
		var dip := int(4.0 * absf(sin(float(xx) * PI / 16.0)))
		for yy in range(62 - 4 + dip, 64):
			img.set_pixel(x + xx, y + yy, Color(0.06, 0.06, 0.07))
	_r(img, x, y + 45, 128, 1, a.darkened(0.5))
	_grain(img, x, y, 128, 62, 0.03, rng)


## A pictogram on a lit square: 0 cross, 1 bowl, 2 cup, 3 capsule, 4 gear, 5 fish, 6 pill, 7 diamond.
static func _k_pict(img: Image, x: int, y: int, which: int) -> void:
	var fields := [Color(0.1, 0.55, 0.3), Color(0.7, 0.18, 0.1), Color(0.6, 0.4, 0.1), Color(0.1, 0.4, 0.6),
		Color(0.3, 0.3, 0.34), Color(0.1, 0.3, 0.6), Color(0.65, 0.2, 0.45), Color(0.4, 0.2, 0.6)]
	var ink := Color(0.95, 0.95, 0.9)
	_r(img, x, y, 64, 64, Color(0.08, 0.08, 0.09))
	_r(img, x + 4, y + 4, 56, 56, _lit(fields[which]))
	_r(img, x + 4, y + 4, 56, 2, _lit(fields[which].lightened(0.3)))
	var cx := x + 32
	var cy := y + 32
	match which:
		0:
			_r(img, cx - 6, cy - 18, 12, 36, _lit(ink))
			_r(img, cx - 18, cy - 6, 36, 12, _lit(ink))
		1:
			for yy in range(0, 14):
				var half := int(sqrt(maxf(0.0, 196.0 - yy * yy)) * 1.3)
				_r(img, cx - half, cy + yy - 2, half * 2, 1, _lit(ink))
			_r(img, cx - 18, cy - 4, 36, 2, _lit(ink))
			_r(img, cx + 2, cy - 22, 2, 16, _lit(ink))
			_r(img, cx + 7, cy - 20, 2, 14, _lit(ink))
		2:
			_r(img, cx - 10, cy - 10, 18, 22, _lit(ink))
			_r(img, cx + 8, cy - 6, 6, 2, _lit(ink))
			_r(img, cx + 12, cy - 6, 2, 10, _lit(ink))
			_r(img, cx + 8, cy + 2, 6, 2, _lit(ink))
			_r(img, cx - 14, cy + 14, 26, 3, _lit(ink))
		3:
			_r(img, cx - 20, cy - 12, 40, 24, _lit(ink))
			_r(img, cx - 16, cy - 8, 32, 16, _lit(fields[which]))
			_r(img, cx - 14, cy - 2, 12, 8, _lit(ink))
		4:
			_disc(img, cx, cy, 15, _lit(ink))
			for k in 8:
				var ang := k * PI / 4.0
				_r(img, cx + int(cos(ang) * 17) - 3, cy + int(sin(ang) * 17) - 3, 6, 6, _lit(ink))
			_disc(img, cx, cy, 6, _lit(fields[which]))
		5:
			for xx in range(-16, 10):
				var half := int(9.0 * sqrt(maxf(0.0, 1.0 - pow((xx + 3) / 13.0, 2))))
				_r(img, cx + xx, cy - half, 1, half * 2, _lit(ink))
			for k in 10:
				_r(img, cx + 10 + k, cy - k / 2 - 1, 1, k + 2, _lit(ink))
			_r(img, cx - 10, cy - 3, 3, 3, _lit(fields[which]))
		6:
			_disc(img, cx - 8, cy, 9, _lit(ink))
			_disc(img, cx + 8, cy, 9, _lit(ink.darkened(0.25)))
			_r(img, cx - 8, cy - 9, 16, 19, _lit(ink))
			_r(img, cx, cy - 9, 8, 19, _lit(ink.darkened(0.25)))
		_:
			for yy in range(-18, 19):
				var half := 18 - absi(yy)
				_r(img, cx - half, cy + yy, half * 2 + 1, 1, _lit(ink))
			for yy in range(-8, 9):
				var half := 8 - absi(yy)
				_r(img, cx - half, cy + yy, half * 2 + 1, 1, _lit(fields[which]))


static func _k_trims(img: Image, rng: RandomNumberGenerator) -> void:
	_r(img, 0, 384, 128, 128, Color(0.36, 0.35, 0.38))
	_grain(img, 0, 384, 128, 128, 0.05, rng)
	_r(img, 128, 384, 128, 128, Color(0.14, 0.14, 0.16))
	_grain(img, 128, 384, 128, 128, 0.025, rng)
	for k in 6:
		_r(img, 128, 390 + k * 20, 128, 1, Color(0.22, 0.22, 0.25))
	# Polished dark stone with pale veins.
	_r(img, 256, 384, 128, 128, Color(0.16, 0.15, 0.17))
	_grain(img, 256, 384, 128, 128, 0.02, rng)
	for k in 5:
		var vx := 256 + rng.randi_range(0, 120)
		for yy in 128:
			vx = clampi(vx + rng.randi_range(-1, 1), 256, 383)
			img.set_pixel(vx, 384 + yy, Color(0.34, 0.33, 0.35))
	# Small square tiles (mid), with a hazard-striped patch below them.
	_r(img, 384, 384, 64, 64, Color(0.32, 0.36, 0.34))
	for yy in range(384, 448, 6):
		_r(img, 384, yy, 64, 1, Color(0.18, 0.2, 0.19))
	for xx in range(384, 448, 6):
		_r(img, xx, 384, 1, 64, Color(0.18, 0.2, 0.19))
	_grain(img, 384, 384, 64, 64, 0.04, rng)
	for yy in range(448, 512):
		for xx in range(384, 448):
			img.set_pixel(xx, yy, Color(0.75, 0.6, 0.1) if ((xx + yy) / 6) % 2 == 0 else Color(0.08, 0.08, 0.08))
	# Lamp strips (lit), warm and cool.
	_r(img, 448, 384, 64, 64, _lit(Color(1.0, 0.82, 0.55)))
	_r(img, 448, 448, 64, 64, _lit(Color(0.75, 0.92, 1.0)))
