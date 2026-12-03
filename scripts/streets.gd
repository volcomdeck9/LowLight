extends Node
## Street names (2 Dec 2026, "feels real"): a stable invented name for every street line in the world, and the
## queries the HUD, the phone's MAP, the name plates and the homes' door numbers ask.
## Lines: the city's lattice (every street line between two blocks, x and z), the curved avenues (avenues.gd), the
## Saltflats' roads and Kiln's ground roads (their `roads` polylines), Kiln's deck streets (kiln_decks.gd `lanes`, per
## level), and the highways (roads.gd routes). Each line's name comes from a hash of its key and SEED through a
## syllable generator in a house style per district (`FLAVOURS`: the city, Kiln, the Saltflats), plus a suffix (ST,
## AVE, ROW, LANE, WAY, ...). Names the game already uses (KILN LOOP, PERIMETER LOOP, FLATS STRAIGHT) are kept.
## No random numbers: nothing else moves. Made by world.gd once the districts are built (`world.streets`).
## Queries: `street_at(p)` (the street p is on or nearest, within a few metres, at its level: "" if none),
## `address_of(p)` (number + street for a door at p), `line_at(p)` (the record), `map_labels(rect)` (for the MAP).

const SEED := 61207
const CELL := 16.0            # lookup grid
const REACH := 3.0            # how far past a street's edge still counts as on it

const FLAVOURS := {
	"city": {
		"on": ["K", "T", "M", "V", "R", "S", "D", "N", "L", "B", "H", "Z", "SH", "TR", "DR", "C"],
		"vo": ["A", "E", "I", "O", "U", "A", "E", "AE", "IO", "AU"],
		"co": ["", "", "N", "R", "L", "SK", "TH", "V", "M", "SS", "NE", "RA"],
	},
	"kiln": {
		"on": ["K", "G", "D", "T", "SK", "KR", "GR", "DR", "V", "Z", "CH", "B"],
		"vo": ["A", "O", "U", "Y", "O", "A"],
		"co": ["K", "G", "T", "RN", "LT", "SH", "X", "", "CK", "D"],
	},
	"south": {
		"on": ["W", "H", "P", "L", "C", "M", "SH", "ST", "R", "D", "G"],
		"vo": ["E", "A", "O", "I", "EA", "OO"],
		"co": ["L", "N", "M", "Y", "RD", "SE", "", "LL", "TH"],
	},
	"flats": {
		"on": ["S", "SL", "M", "B", "P", "F", "W", "BR", "H", "N", "T"],
		"vo": ["A", "E", "EE", "O", "AU", "I"],
		"co": ["L", "N", "RT", "SK", "D", "", "LM", "NE", "W"],
	},
}
const KEEP := {"kiln:kiln loop": "KILN LOOP", "flats:perimeter loop": "PERIMETER LOOP", "flats:flats straight": "FLATS STRAIGHT",
	"south:seafront loop": "SEAFRONT LOOP", "downs:road": "DOWNS ROAD"}

var w
var lines := {}               # key -> {"key", "name", "flavour", "kind" (street, deck, highway), "len"}
var segs: Array = []          # [a: Vector2, b: Vector2, key, y (NAN: street level), half width, s0 (metres along)]
var grid := {}                # Vector2i -> [seg index]
var _names := {}              # name -> key (unique names)


func build(world) -> void:
	w = world
	_city()
	_avenues()
	_district_roads()
	_kiln_decks()
	_highways()
	_south()          # last, so piece 3's names never take one an older line already had
	_downtown()       # piece 4's avenues, after that
	for i in segs.size():
		var s: Array = segs[i]
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var r := float(s[4]) + REACH
		var lo := Vector2i(floori((minf(a.x, b.x) - r) / CELL), floori((minf(a.y, b.y) - r) / CELL))
		var hi := Vector2i(floori((maxf(a.x, b.x) + r) / CELL), floori((maxf(a.y, b.y) + r) / CELL))
		for gx in range(lo.x, hi.x + 1):
			for gz in range(lo.y, hi.y + 1):
				var k := Vector2i(gx, gz)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(i)
	if OS.get_environment("LOWLIGHT_STREETS_LIST") != "":
		var keys := lines.keys()
		keys.sort()
		for k in keys:
			print("STREET %s = %s (%.0f m)" % [k, lines[k]["name"], lines[k]["len"]])
		print("STREETS: %d lines, %d segments" % [lines.size(), segs.size()])


# --- the lines ---------------------------------------------------------------------------------------------------

## The city's lattice: each street line, the stretches of it that run beside land on either hand.
func _city() -> void:
	var isl = w.island
	if isl == null:
		return
	var blvd := {}
	var bl = isl.get("blvd")
	if bl != null:
		for sg in bl.SEGMENTS:
			blvd["%s:%d" % [sg[0], int(sg[1]) + 1]] = true    # SEGMENTS name the block before the line
	for axis in ["x", "z"]:
		for k in range(-7, 14):
			var line: float = w.street(k)
			var key := "city:%s:%d" % [axis, k]
			var runs: Array = []
			var run_from := 99999
			for j in range(-8, 16):
				# The line between cells k-1 and k; the stretch beside cell row j.
				var a := Vector2i(k - 1, j) if axis == "x" else Vector2i(j, k - 1)
				var b := Vector2i(k, j) if axis == "x" else Vector2i(j, k)
				var on: bool = j < 15 and (isl.land.has(a) or isl.land.has(b))
				if on and run_from == 99999:
					run_from = j
				elif not on and run_from != 99999:
					runs.append([run_from, j - 1])
					run_from = 99999
			var wide := blvd.has("%s:%d" % [axis, k])
			# Downtown's avenues (downtown.gd) are lines of their own (`_downtown`): cut out of the lattice's runs.
			var cuts: Array = []
			if bl != null:
				for av in bl.downtown.AVENUES:
					if av[0] == axis and int(av[1]) + 1 == k:
						cuts.append(Vector2(w.block_centre(int(av[2])) - 14.0, w.block_centre(int(av[3])) + 14.0))
			for run in runs:
				var c0: float = w.block_centre(run[0]) - 14.0
				var c1: float = w.block_centre(run[1]) + 14.0
				var pieces: Array = [Vector2(c0, c1)]
				for cut: Vector2 in cuts:
					var next: Array = []
					for pc: Vector2 in pieces:
						if cut.y <= pc.x or cut.x >= pc.y:
							next.append(pc)
							continue
						if cut.x > pc.x:
							next.append(Vector2(pc.x, cut.x))
						if cut.y < pc.y:
							next.append(Vector2(cut.y, pc.y))
					pieces = next
				for pc: Vector2 in pieces:
					var p0 := Vector2(line, pc.x) if axis == "x" else Vector2(pc.x, line)
					var p1 := Vector2(line, pc.y) if axis == "x" else Vector2(pc.y, line)
					_line(key, "city", "blvd" if wide else axis, [p0, p1], NAN, 8.6 if wide else 4.0)


	# The Crown's raised streets (upper.gd STREETS) carry the names of the street lines they stand over.
	var up = isl.get("upper")
	if up != null:
		for st in up.STREETS + up.LOOPS:   # LOOPS: the deck streets the road audit added (2 Dec)
			var key := "city:%s:%d" % [st[0], int(st[1])]
			var line: float = w.street(int(st[1]))
			var c0: float = w.street(int(st[2]))
			var c1: float = w.street(int(st[3]))
			var p0 := Vector2(line, c0) if st[0] == "x" else Vector2(c0, line)
			var p1 := Vector2(line, c1) if st[0] == "x" else Vector2(c1, line)
			_line(key, "city", str(st[0]), [p0, p1], float(up.DECK), 6.0)


## Downtown's avenues (downtown.gd, expansion piece 4): their own names (NAMES), kept like KEEP's.
func _downtown() -> void:
	var bl = w.island.get("blvd") if w.island != null else null
	if bl == null:
		return
	var ls: Array = bl.downtown.map_lines()
	for i in ls.size():
		var key := "city:downtown:%d" % i
		if not lines.has(key):
			lines[key] = {"key": key, "name": str(ls[i][0]), "flavour": "city", "kind": "avenue", "len": 0.0}
			_names[str(ls[i][0])] = key
		_line(key, "city", "avenue", ls[i][1], NAN, float(ls[i][2]))


func _avenues() -> void:
	var av = w.island.get("avenues") if w.island != null else null
	if av == null or not av.has_method("map_lines"):
		return
	var ls: Array = av.map_lines()
	var kinds := ["avenue", "circus", "crescent"]
	for i in ls.size():
		var pts: PackedVector2Array = ls[i]
		var arr: Array = []
		for p in pts:
			arr.append(p)
		_line("city:avenue:%d" % i, "city", kinds[mini(i, 2)], arr, NAN, 7.0)


## The Saltflats' and Kiln's ground roads (their `roads` polylines; Kiln's are local and turned to the world).
func _district_roads() -> void:
	if w.get("outlands") == null or w.outlands == null:
		return
	for d in w.outlands.districts:
		var file := str(d.get_script().resource_path)
		var flats := file.ends_with("/saltflats.gd")
		var kiln := file.ends_with("/kiln.gd")
		if not flats and not kiln:
			continue
		for rd: Dictionary in d.roads:
			var arr: Array = []
			for q: Vector2 in rd["pts"]:
				if kiln:
					var p: Vector3 = d.W(q.x, q.y, 0.0)
					arr.append(Vector2(p.x, p.z))
				else:
					arr.append(q)
			if bool(rd.get("closed", false)) and arr.size() > 1:
				arr.append(arr[0])
			var key := "%s:%s" % ["flats" if flats else "kiln", str(rd["name"])]
			var half := 7.0 if flats else (7.0 if bool(rd.get("fast", false)) else 6.0)
			_line(key, "flats" if flats else "kiln", "loop" if bool(rd.get("closed", false)) else "road", arr, NAN, half)


## Kiln's deck streets, per level: kiln_decks.gd `lanes` (a street tile's stretch, local), joined per line.
func _kiln_decks() -> void:
	if w.get("outlands") == null or w.outlands == null:
		return
	for d in w.outlands.districts:
		if not str(d.get_script().resource_path).ends_with("/kiln_decks.gd"):
			continue
		var y_of := {1: 14.0, 2: 30.0}
		for ln: Dictionary in d.lanes:
			var level := int(ln["level"])
			var a: Vector2 = ln["a"]
			var b: Vector2 = ln["b"]
			var along_v := absf(a.x - b.x) < 0.01
			var key := "kdeck:%d:%s:%d" % [level, "u" if along_v else "v", roundi(a.x if along_v else a.y)]
			var pa: Vector3 = d.wp(Vector3(a.x, 0, a.y))
			var pb: Vector3 = d.wp(Vector3(b.x, 0, b.y))
			_line(key, "kiln", "mid" if level == 1 else "sky", [Vector2(pa.x, pa.z), Vector2(pb.x, pb.z)], float(y_of.get(level, 14.0)), 8.0)


## Piece 3: Southshore's streets (its `roads` polylines) and the Downs road (a ground route, at its own heights).
func _south() -> void:
	if w.get("outlands") == null or w.outlands == null:
		return
	for d in w.outlands.districts:
		if not str(d.get_script().resource_path).ends_with("/southshore.gd"):
			continue
		for rd: Dictionary in d.roads:
			var arr: Array = []
			for q: Vector2 in rd["pts"]:
				arr.append(q)
			if bool(rd.get("closed", false)) and arr.size() > 1:
				arr.append(arr[0])
			_line("south:%s" % str(rd["name"]), "south", "loop" if bool(rd.get("closed", false)) else "road", arr, NAN, 7.0)
	if w.roads == null:
		return
	var r: Dictionary = w.roads.route("downs road")
	if r.is_empty():
		return
	var pos: PackedVector3Array = r["pos"]
	_ensure("downs:road", "south", "road")
	var k := 0
	while k < pos.size() - 1:
		var nk := mini(k + 2, pos.size() - 1)
		# At its own height where it climbs (street_at matches within 3.5 m of it); street level near the town.
		var y := (pos[k].y + pos[nk].y) / 2.0
		_seg("downs:road", Vector2(pos[k].x, pos[k].z), Vector2(pos[nk].x, pos[nk].z), NAN if y < 3.0 else y, 6.0)
		k = nk


func _highways() -> void:
	if w.roads == null:
		return
	for r: Dictionary in w.roads.routes:
		var rname := str(r["name"])
		var spec: Dictionary = r["spec"]
		if spec.get("ground", false) or rname.begins_with("kiln helix") or rname.begins_with("kiln sky helix") or rname == "flood channel":
			continue
		var pos: PackedVector3Array = r["pos"]
		var half: PackedFloat32Array = r["half"]
		var key := "hw:%s" % rname
		_ensure(key, "city", _hw_kind(rname))
		var step := 4
		var k := 0
		while k < pos.size() - 1:
			var nk := mini(k + step, pos.size() - 1)
			_seg(key, Vector2(pos[k].x, pos[k].z), Vector2(pos[nk].x, pos[nk].z), (pos[k].y + pos[nk].y) / 2.0, half[k])
			k = nk
		if bool(r["closed"]) and pos.size() > 1:
			_seg(key, Vector2(pos[pos.size() - 1].x, pos[pos.size() - 1].z), Vector2(pos[0].x, pos[0].z), pos[0].y, half[0])


static func _hw_kind(rname: String) -> String:
	if rname == "ring":
		return "ring"
	if "bridge" in rname:
		return "bridge"
	if "ramp" in rname or "flyover" in rname:
		return "ramp"
	if "link" in rname or "spur" in rname or "stub" in rname:
		return "link"
	if "causeway" in rname:
		return "causeway"
	return "road"


func _line(key: String, flavour: String, kind: String, pts: Array, y: float, half: float) -> void:
	_ensure(key, flavour, kind)
	for i in pts.size() - 1:
		_seg(key, pts[i], pts[i + 1], y, half)


func _seg(key: String, a: Vector2, b: Vector2, y: float, half: float) -> void:
	var rec: Dictionary = lines[key]
	segs.append([a, b, key, y, half, float(rec["len"])])
	rec["len"] = float(rec["len"]) + a.distance_to(b)


func _ensure(key: String, flavour: String, kind: String) -> void:
	if lines.has(key):
		return
	var nm := _name_for(key, flavour, kind)
	lines[key] = {"key": key, "name": nm, "flavour": flavour, "kind": kind, "len": 0.0}


# --- names -------------------------------------------------------------------------------------------------------

## The line's name: KEEP's if it has one, else syllables from a hash of the key (re-hashed until unused).
func _name_for(key: String, flavour: String, kind: String) -> String:
	if KEEP.has(key):
		_names[KEEP[key]] = key
		return KEEP[key]
	var salt := 0
	while true:
		var h := absi(hash("%d|%s|%d" % [SEED, key, salt]))
		var nm := "%s %s" % [word(h, flavour), _suffix(h, flavour, kind)]
		if not _names.has(nm):
			_names[nm] = key
			return nm
		salt += 1
	return key


## An invented word: two syllables (three now and then) in the flavour's house style.
static func word(h: int, flavour: String) -> String:
	var f: Dictionary = FLAVOURS.get(flavour, FLAVOURS["city"])
	var on: Array = f["on"]
	var vo: Array = f["vo"]
	var co: Array = f["co"]
	var n := 2 + (1 if (h >> 20) % 5 == 0 else 0)
	var out := ""
	for i in n:
		var g := absi(hash(h * 31 + i * 7919))
		out += str(on[g % on.size()]) + str(vo[(g >> 6) % vo.size()])
		if i == n - 1:
			out += str(co[(g >> 12) % co.size()])
	return out


static func _suffix(h: int, flavour: String, kind: String) -> String:
	var pick := (h >> 9) % 4
	match kind:
		"blvd": return "BOULEVARD"
		"avenue": return "AVE"
		"circus": return "CIRCLE"
		"crescent": return "CRESCENT"
		"ring": return "RING"
		"bridge": return "BRIDGE"
		"ramp": return "RAMP"
		"link": return "LINK"
		"causeway": return "CAUSEWAY"
		"mid": return ["WAY", "WALK", "WAY", "ROW"][pick]
		"sky": return ["PARADE", "AVE", "WAY", "PARADE"][pick]
		"loop": return "LOOP"
	match flavour:
		"kiln": return ["ROW", "CUT", "LANE", "STAIR"][pick]
		"flats": return ["ROAD", "WAY", "ROAD", "DRIVE"][pick]
		"south": return ["ROAD", "STREET", "TERRACE", "PARADE"][pick]
	return ["ST", "AVE", "LANE", "ROW"][pick] if kind == "x" else ["ST", "ROW", "WAY", "LANE"][pick]


# --- queries -----------------------------------------------------------------------------------------------------

## The nearest street line to p at p's level (street level under 6 m; a deck or highway within 3 m of its surface),
## within `reach` metres past its edge: {"key", "name", "seg", "dist", "along", "side"}, or {}.
func line_at(p: Vector3, reach := REACH) -> Dictionary:
	var best := {}
	var best_d := INF
	for i in grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		var s: Array = segs[i]
		var y: float = s[3]
		if is_nan(y):
			if p.y > 6.0 or p.y < -2.0:
				continue
		elif absf(p.y - y) > 3.5:
			continue
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var q := Vector2(p.x, p.z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var c := a + ab * t
		var d := q.distance_to(c)
		if d > float(s[4]) + reach:
			continue
		# A narrower street wins a tie at a crossing only if p is nearer its centre.
		if d < best_d:
			best_d = d
			var side := signf(ab.x * (q.y - a.y) - ab.y * (q.x - a.x))
			best = {"key": s[2], "name": lines[s[2]]["name"], "seg": i, "dist": d, "along": float(s[5]) + ab.length() * t,
				"side": side}
	return best


func street_at(p: Vector3, reach := REACH) -> String:
	var l := line_at(p, reach)
	return "" if l.is_empty() else str(l["name"])


## A door's number on the street it fronts: about every 5 m along the line, odd on one hand and even on the other.
func number_at(p: Vector3) -> int:
	var l := line_at(p, 12.0)
	if l.is_empty():
		return 0
	var n := int(float(l["along"]) / 5.0)
	return n * 2 + (1 if float(l["side"]) >= 0.0 else 2)


func address_of(p: Vector3) -> String:
	var l := line_at(p, 12.0)
	if l.is_empty():
		return ""
	return "%d %s" % [number_at(p), str(l["name"])]


## For the phone's MAP: [{"name", "pts": [Vector2 world], "rank"}] for every line, rank 0 = main (boulevards, avenues,
## loops, highways, district roads), 1 = the rest. The MAP picks by its zoom.
func map_lines() -> Array:
	var by := {}
	for s: Array in segs:
		var key: String = s[2]
		if not by.has(key):
			by[key] = []
		by[key].append(s)
	var out: Array = []
	var keys := by.keys()
	keys.sort()
	for key in keys:
		var rec: Dictionary = lines[key]
		var kind := str(rec["kind"])
		var rank := 0 if kind in ["blvd", "avenue", "crescent", "circus", "loop", "ring", "bridge", "link"] or str(key).begins_with("flats:") else 1
		if str(key).begins_with("hw:") and kind == "ramp":
			rank = 1
		out.append({"name": rec["name"], "segs": by[key], "rank": rank, "len": rec["len"], "key": key})
	return out
