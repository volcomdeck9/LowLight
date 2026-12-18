extends RefCounted
## The homes' built-in fit-out (1 Dec 2026, the `interiors` branch): what a real flat has that nobody buys from the
## catalogue. Kitchenettes (base units with doors and pulls, a worktop cut round a real sink, a hob, splashback,
## wall units, a hood, small appliances), wet corners, built-in shelving, split AC units, pipes and cable trays,
## ceiling beams and coffers, cornices, pilasters and panelling, window casings with curtains or drapes, a light
## fitting at every listed light, a genkan at the door, switch plates and sockets.
##
## Two looks (`STYLE`): "neo" (the ordinary homes: neo-Tokyo, dense, practical, worn: laminate, steel, white tile,
## enamel shades, paper lanterns, conduit) and "deco" (the rich ones: art-deco futurism: lacquer, marble, bronze and
## brass, stepped cornices and hoods, fluted pilasters, sunbursts, smoked glass). Sub-looks "works" (loft, dock:
## steel beams and cage lamps), "boat" (ribs and brass), "grow" (the vat house's frames), "ruin" (the squat).
##
## Nothing here moves a room: it is dressing geometry inside the room boxes. Anything that takes floor or wall room
## goes into `home["blocked"]` (decorate mode keeps furniture off it); counters, units and columns are solid.
## Everything is one Shapes builder per home (one mesh per material). No random numbers: variety comes from hashes.
## Each home's own pieces are in `PLANS` (sides and spans in the listing's convention: `along` is metres from the
## wall's middle toward its far end, +x on n/s walls and +z on e/w walls).

const Shapes := preload("res://scripts/housing/shapes.gd")
const IN := 0.07   # a wall's inner face, in from the room's edge (half of build.gd THICK)

const STYLE := {
	"capsule": "neo", "unit4c": "neo", "studio": "neo", "onebed": "neo", "family": "neo", "loft": "works",
	"dock": "works", "corp": "deco", "duplex": "deco", "highrise": "deco", "skyhold": "deco", "den": "neo",
	"vat": "grow", "squat": "ruin", "hostel": "neo", "houseboat": "boat", "villa": "deco", "mansion": "deco",
	"sumproom": "neo", "midflat": "neo", "skyglass": "deco", "shedloft": "works", "workshop": "works",
	"spireapex": "deco", "tidecrown": "deco", "kilncrown": "deco",   # 5 Dec tower penthouses (interiors-view)
}
## The Kiln and Saltflats homes (2 Dec) share an older home's floor plan, so they share its fit-out spans.
const SHARES := {"sumproom": "unit4c", "midflat": "onebed", "shedloft": "dock", "workshop": "loft"}


static func plans() -> Dictionary:
	var out := _plans()
	for id in SHARES:
		out[id] = out[SHARES[id]]
	# The glass apartment: the highrise's plan, less the shelves where its north window is.
	out["skyglass"] = [
		{"k": "kitchen", "room": 0, "side": "s", "a": [1.0, 3.35], "sink": 1.6, "hob": 2.7, "upper": true},
		{"k": "hearth", "room": 0, "side": "w", "at": 1.7, "w": 1.7},
		{"k": "sunburst", "room": 0, "side": "n", "at": -3.2, "y": 2.15, "r": 0.75},
	]
	# The tower penthouses (5 Dec): glass on most walls, so a kitchen on the one solid run and planters on terraces.
	out["spireapex"] = [
		{"k": "kitchen", "room": 0, "side": "s", "a": [-3.5, -0.8], "sink": -2.8, "hob": -1.6, "upper": true},
		{"k": "planters", "room": 1},
	]
	out["tidecrown"] = [
		{"k": "kitchen", "room": 0, "side": "n", "a": [0.2, 1.8], "sink": 0.6, "hob": 1.4, "upper": true},
		{"k": "planters", "room": 1},
	]
	out["kilncrown"] = [
		{"k": "kitchen", "room": 0, "side": "s", "a": [-2.6, -0.1], "sink": -2.0, "hob": -0.9, "upper": true},
	]
	return out


static func _plans() -> Dictionary:
	return {
		"capsule": [
			{"k": "ribs", "room": 0, "axis": "z", "every": 0.6},
			{"k": "shelves", "room": 0, "side": "e", "a": [-1.6, -0.5], "y": [1.45, 1.75], "deep": 0.22, "rows": 1},
			{"k": "ac", "room": 0, "side": "n", "at": 0.0, "y": 1.72, "small": true},
			{"k": "tray", "room": 0, "side": "w", "a": [-2.2, 2.0]},
			{"k": "hooks", "room": 0, "side": "w", "at": 1.55},
		],
		"unit4c": [
			{"k": "kitchen", "room": 0, "side": "s", "a": [-2.13, -0.33], "sink": -0.85, "hob": -1.6, "upper": true},   # the fridge ends the run
			{"k": "ac", "room": 0, "side": "n", "at": -0.9},
			{"k": "pipes", "room": 0, "side": "w", "a": [-2.7, 2.0], "n": 2},
			{"k": "laundry", "from": Vector3(1.95, 2.05, -1.9), "to": Vector3(1.95, 2.05, 1.0)},
			{"k": "shelves", "room": 0, "side": "w", "a": [-2.6, -1.6], "y": [1.5, 1.95], "deep": 0.24, "rows": 2},
		],
		"studio": [
			{"k": "kitchen", "room": 0, "side": "e", "a": [0.25, 1.32], "sink": 0.55, "hob": 1.05, "upper": false},
			{"k": "portal", "a": Vector3(-2.83, 0, -1.9), "b": Vector3(0.03, 0, -1.9), "h": 2.35},
			{"k": "shelves", "room": 1, "side": "w", "a": [-0.9, 0.9], "y": [1.5, 1.95], "deep": 0.26, "rows": 2},
			{"k": "ac", "room": 0, "side": "n", "at": 1.9},
			{"k": "tray", "room": 0, "side": "s", "a": [-2.9, 3.0]},
		],
		"onebed": [
			{"k": "kitchen", "room": 2, "side": "n", "a": [-1.08, 1.08], "sink": -0.5, "hob": 0.5, "upper": true},
			{"k": "ac", "room": 0, "side": "n", "at": -1.8},
			{"k": "ac", "room": 1, "side": "e", "at": 0.6, "small": true},
			{"k": "shelves", "room": 1, "side": "w", "a": [-1.1, 1.1], "y": [1.55, 1.95], "deep": 0.26, "rows": 1},
			{"k": "pipes", "room": 2, "side": "e", "a": [-1.1, 1.1], "n": 2},
		],
		"family": [
			{"k": "kitchen", "room": 1, "side": "s", "a": [-1.72, 0.55], "sink": -0.8, "hob": 0.05, "upper": true},
			{"k": "ac", "room": 0, "side": "n", "at": 0.0},
			{"k": "ac", "room": 2, "side": "w", "at": 0.9, "small": true},
			{"k": "shelves", "room": 3, "side": "e", "a": [-1.3, 1.3], "y": [0.0, 1.9], "deep": 0.32, "rows": 5},
			{"k": "laundry", "from": Vector3(-2.9, 2.1, 1.9), "to": Vector3(-1.2, 2.1, 1.9)},
			{"k": "tray", "room": 0, "side": "s", "a": [-3.2, 3.2]},
		],
		"loft": [
			{"k": "beams", "room": 0, "axis": "z", "at": [-3.0, -1.0, 1.0, 3.0], "kind": "steel"},
			{"k": "kitchen", "room": 0, "side": "n", "a": [1.6, 4.1], "sink": 2.2, "hob": 3.4, "upper": false, "rail": false},
			{"k": "shelves", "room": 0, "side": "n", "a": [1.6, 4.1], "y": [1.4, 1.95], "deep": 0.26, "rows": 2, "open": true},
			{"k": "pipes", "room": 0, "side": "s", "a": [-4.2, 4.2], "n": 3, "y": 3.85},
			{"k": "ac", "room": 0, "side": "e", "at": 1.4, "y": 3.2},
		],
		"dock": [
			{"k": "beams", "room": 0, "axis": "z", "at": [-3.5, -1.0, 1.5, 4.0], "kind": "steel"},
			{"k": "kitchen", "room": 0, "side": "s", "a": [-4.85, -3.55], "sink": -4.4, "hob": -3.9, "upper": false},
			{"k": "tray", "room": 0, "side": "e", "a": [-3.9, 3.9], "y": 3.6},
			{"k": "pipes", "room": 0, "side": "w", "a": [-3.9, 3.9], "n": 2, "y": 4.1},
			{"k": "column", "x": 0.85, "z": 3.85, "r": 0.18, "steel": true},
			{"k": "wet", "room": 0, "corner": "ne", "w": 1.1, "d": 1.0},
		],
		"corp": [
			{"k": "kitchen", "room": 1, "side": "n", "a": [-1.63, 1.63], "sink": -0.7, "hob": 0.7, "upper": true, "bar": true},
			{"k": "sunburst", "room": 0, "side": "e", "at": 2.2, "y": 2.35, "r": 0.5},
			{"k": "shelves", "room": 0, "side": "n", "a": [-3.6, -2.3], "y": [0.0, 2.2], "deep": 0.34, "rows": 5},
		],
		"duplex": [
			{"k": "kitchen", "room": 1, "side": "w", "a": [-1.35, 0.35], "sink": -0.95, "hob": -0.1, "upper": true},
			{"k": "hearth", "room": 0, "side": "e", "at": 2.4, "w": 1.6},
			{"k": "shelves", "room": 2, "side": "n", "a": [1.2, 3.6], "y": [0.0, 2.1], "deep": 0.34, "rows": 5, "lift": 2.6},
			{"k": "column", "x": -3.4, "z": 0.15, "r": 0.2},
		],
		"highrise": [
			{"k": "kitchen", "room": 0, "side": "s", "a": [1.0, 3.35], "sink": 1.6, "hob": 2.7, "upper": true},
			{"k": "hearth", "room": 0, "side": "w", "at": 1.7, "w": 1.7},
			{"k": "sunburst", "room": 0, "side": "n", "at": -3.2, "y": 2.15, "r": 0.75},
			{"k": "shelves", "room": 0, "side": "n", "a": [-0.2, 1.4], "y": [0.0, 2.3], "deep": 0.34, "rows": 5},
		],
		"skyhold": [
			{"k": "kitchen", "room": 0, "side": "w", "a": [1.6, 3.0], "sink": 2.0, "hob": 2.6, "upper": true},
			{"k": "sunburst", "room": 0, "side": "s", "at": 1.6, "y": 2.4, "r": 0.6},
			{"k": "pool_rim", "room": 0},
			{"k": "planters", "room": 1},
		],
		"den": [
			{"k": "tray", "room": 0, "side": "e", "a": [-2.0, 2.0], "y": 2.25},
			{"k": "tray", "room": 0, "side": "w", "a": [-2.0, 1.6], "y": 2.25},
			{"k": "pipes", "room": 1, "side": "n", "a": [-1.1, 1.1], "n": 2, "y": 2.3},
			{"k": "rack", "room": 1, "side": "n", "at": -0.55},
			{"k": "rack", "room": 1, "side": "n", "at": 0.55},
			{"k": "shelves", "room": 0, "side": "w", "a": [0.5, 2.0], "y": [1.2, 1.9], "deep": 0.26, "rows": 2, "open": true},
		],
		"vat": [
			{"k": "grow", "room": 0},
			{"k": "kitchen", "room": 0, "side": "s", "a": [1.4, 3.32], "sink": 1.85, "hob": 2.8, "upper": false},
			{"k": "pipes", "room": 0, "side": "w", "a": [-3.6, 3.6], "n": 2, "y": 3.2},
		],
		"squat": [
			{"k": "rubble", "room": 0},
			{"k": "pipes", "room": 0, "side": "n", "a": [-2.5, 2.5], "n": 2, "y": 2.2, "rust": true},
			{"k": "tray", "room": 0, "side": "w", "a": [-2.2, 2.2], "y": 2.15, "bare": true},
		],
		"hostel": [
			{"k": "tray", "room": 0, "side": "n", "a": [-4.0, 4.0], "y": 2.35},
			{"k": "lockers", "room": 0, "side": "s", "a": [-4.0, -1.0]},
			{"k": "basin", "room": 0, "side": "e", "at": 0.2},
			{"k": "ac", "room": 0, "side": "w", "at": -0.9},
		],
		"houseboat": [
			{"k": "ribs", "room": 0, "axis": "x", "every": 0.8},
			{"k": "kitchen", "room": 0, "side": "n", "a": [-1.4, -0.3], "sink": -1.1, "hob": -0.55, "upper": false},
			{"k": "shelves", "room": 0, "side": "s", "a": [0.8, 2.6], "y": [1.45, 1.85], "deep": 0.22, "rows": 1, "open": true},
			{"k": "deck", "room": 1},
		],
		"villa": [
			{"k": "kitchen", "room": 0, "side": "w", "a": [1.0, 3.0], "sink": 1.5, "hob": 2.45, "upper": true},
			{"k": "hearth", "room": 0, "side": "s", "at": 2.4, "w": 1.6},
			{"k": "sunburst", "room": 0, "side": "n", "at": -2.6, "y": 2.45, "r": 0.6},
			{"k": "column", "x": 3.0, "z": -3.0, "r": 0.2},
			{"k": "column", "x": 3.0, "z": 3.0, "r": 0.2},
		],
		"mansion": [
			{"k": "kitchen", "room": 0, "side": "s", "a": [2.5, 5.35], "sink": 3.2, "hob": 4.4, "upper": true, "bar": true},
			{"k": "hearth", "room": 0, "side": "w", "at": -1.2, "w": 1.9},
			{"k": "pool_rim", "room": 0},
			{"k": "sunburst", "room": 0, "side": "n", "at": -3.4, "y": 2.65, "r": 0.85},
			{"k": "shelves", "room": 0, "side": "w", "a": [1.6, 3.6], "y": [0.0, 2.6], "deep": 0.36, "rows": 6},
		],
	}


# --- entry ---------------------------------------------------------------------

## Builds the fit-out into `home` (build.gd's dictionary). `mat_for(key)` gives a material by key.
## The style keys catalogue furniture uses (furniture.gd): bound to this home's own materials, so one shared mesh
## shows brass and lacquer in a deco home and steel and timber elsewhere.
static func style_mats(home: Dictionary, mat_for: Callable) -> void:
	var st := str(STYLE.get(str(home["id"]), "neo"))
	var pick := {
		"deco": {"fx_metal": "brass", "fx_wood": "lacquer", "fx_trim": "brass", "fx_shell": "lacquer"},
		"works": {"fx_metal": "steel", "fx_wood": "steel", "fx_trim": "dark", "fx_shell": "steel"},
		"boat": {"fx_metal": "brass", "fx_wood": "wood_dark", "fx_trim": "dark", "fx_shell": "enamel"},
		"ruin": {"fx_metal": "rust", "fx_wood": "wood", "fx_trim": "dark", "fx_shell": "enamel"},
	}
	var keys: Dictionary = pick.get(st, {"fx_metal": "steel", "fx_wood": "wood", "fx_trim": "dark", "fx_shell": "enamel"})
	for k in keys:
		home["mats"][k] = mat_for.call(keys[k])


static func build(home: Dictionary, mat_for: Callable) -> void:
	var id := str(home["id"])
	style_mats(home, mat_for)
	var c := {
		"home": home, "s": Shapes.new(), "style": str(STYLE.get(id, "neo")), "id": id,
		"rooms": home["spec"]["rooms"], "root": home["root"],
	}
	var s: Shapes = c["s"]
	for f in plans().get(id, []):
		s.xf = Transform3D.IDENTITY
		s.uv_metres = 0.0
		match str(f["k"]):
			"kitchen": _kitchen(c, f)
			"shelves": _shelves(c, f)
			"ac": _ac(c, f)
			"pipes": _pipes(c, f)
			"tray": _tray(c, f)
			"beams": _beams(c, f)
			"ribs": _ribs(c, f)
			"laundry": _laundry(c, f)
			"hooks": _hooks(c, f)
			"portal": _portal(c, f)
			"column": _column(c, f)
			"wet": _wet(c, f)
			"basin": _basin(c, f)
			"lockers": _lockers(c, f)
			"rack": _rack(c, f)
			"hearth": _hearth(c, f)
			"sunburst": _sunburst(c, f)
			"pool_rim": _pool_rim(c, f)
			"planters": _planters(c, f)
			"grow": _grow(c, f)
			"rubble": _rubble(c, f)
			"deck": _deck(c, f)
	s.xf = Transform3D.IDENTITY
	s.uv_metres = 0.0
	_platforms(c)
	_fittings(c)
	_windows(c)
	_details(c)
	if c["style"] == "deco":
		_deco_room(c)
	s.xf = Transform3D.IDENTITY
	var made: Array = s.commit(c["root"], mat_for)
	home["fit_tris"] = s.tris
	for mi in made:
		mi.name = "fit_" + str(mi.get_meta("key"))


# --- frames, blocks, solids ------------------------------------------------------

## A wall's own frame: x along the wall (as seen from inside, to the right), y up from the floor, z into the room
## from the wall's inner face. `sign` turns a listing `along` into x.
static func _frame(c: Dictionary, room_i: int, side: String) -> Dictionary:
	var room: Dictionary = c["rooms"][room_i]
	var x0 := float(room["x"]) - float(room["w"]) * 0.5
	var x1 := float(room["x"]) + float(room["w"]) * 0.5
	var z0 := float(room["z"]) - float(room["d"]) * 0.5
	var z1 := float(room["z"]) + float(room["d"]) * 0.5
	var mid: Vector3
	var inward: Vector3
	var ab: Vector3
	var length: float
	match side:
		"n":
			mid = Vector3(float(room["x"]), 0, z0); inward = Vector3(0, 0, 1); ab = Vector3(1, 0, 0); length = x1 - x0
		"s":
			mid = Vector3(float(room["x"]), 0, z1); inward = Vector3(0, 0, -1); ab = Vector3(1, 0, 0); length = x1 - x0
		"e":
			mid = Vector3(x1, 0, float(room["z"])); inward = Vector3(-1, 0, 0); ab = Vector3(0, 0, 1); length = z1 - z0
		_:
			mid = Vector3(x0, 0, float(room["z"])); inward = Vector3(1, 0, 0); ab = Vector3(0, 0, 1); length = z1 - z0
	var xa := Vector3.UP.cross(inward)
	var origin := mid + inward * IN + Vector3(0, float(room["y"]), 0)
	return {
		"xf": Transform3D(Basis(xa, Vector3.UP, inward), origin), "sign": xa.dot(ab), "len": length - IN * 2.0,
		"h": float(room["h"]), "y": float(room["y"]), "room": room, "side": side,
	}


static func _u(fr: Dictionary, along: float) -> float:
	return along * float(fr["sign"])


## Keeps decorate mode off a box given in a frame (x0..x1 along, z0..z1 out from the wall, y0..y1 up).
static func _block(c: Dictionary, xf: Transform3D, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for x: float in [x0, x1]:
		for y: float in [y0, y1]:
			for z: float in [z0, z1]:
				var p: Vector3 = xf * Vector3(x, y, z)
				lo = lo.min(p)
				hi = hi.max(p)
	c["home"]["blocked"].append({
		"x": (lo.x + hi.x) * 0.5, "z": (lo.z + hi.z) * 0.5, "w": hi.x - lo.x, "d": hi.z - lo.z,
		"y": lo.y, "h": hi.y - lo.y, "fit": true,
	})


## A solid box (collision only) given by its centre and size in a frame.
static func _solid(c: Dictionary, xf: Transform3D, centre: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.transform = xf * Transform3D(Basis.IDENTITY, centre)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	(c["root"] as Node3D).add_child(body)


static func _h(a: float, b := 0.0) -> int:
	return absi(hash(Vector2i(roundi(a * 100.0), roundi(b * 100.0))))


static func _deco(c: Dictionary) -> bool:
	return str(c["style"]) == "deco"


# --- kitchen -------------------------------------------------------------------

## Base units, worktop cut round the sink, the sink, the hob, splashback, wall units with a light under them, a hood,
## and a few small appliances on the worktop.
static func _kitchen(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	var deco := _deco(c)
	var ua := _u(fr, float(f["a"][0]))
	var ub := _u(fr, float(f["a"][1]))
	var u0 := minf(ua, ub)
	var u1 := maxf(ua, ub)
	var sink := _u(fr, float(f.get("sink", 99.0)))
	var hob := _u(fr, float(f.get("hob", 99.0)))
	var room_h := float(fr["h"])
	var top := 0.9
	var deep := 0.6
	var body := "lacquer" if deco else ("laminate" if c["style"] != "works" else "steel")
	var front := "wood_dark" if deco else ("cabinet" if c["style"] == "neo" else "steel")
	var work := "marble" if deco else ("steel" if c["style"] == "works" or c["style"] == "grow" else "laminate_top")
	var pull := "brass" if deco else "steel"
	var xf: Transform3D = fr["xf"]
	s.xf = xf
	# carcass and kick
	s.cbox("dark", Vector3((u0 + u1) * 0.5, 0.05, (deep - 0.08) * 0.5), Vector3(u1 - u0, 0.1, deep - 0.08), 0.0)
	s.cbox(body, Vector3((u0 + u1) * 0.5, 0.1 + (top - 0.14) * 0.5, deep * 0.5 - 0.02), Vector3(u1 - u0, top - 0.14, deep - 0.04), 0.004)
	# fronts: doors about 0.5 m, a drawer stack under the hob
	var n := maxi(1, int(round((u1 - u0) / 0.55)))
	var dw := (u1 - u0) / float(n)
	for i in n:
		var x0 := u0 + dw * float(i) + 0.003
		var x1 := x0 + dw - 0.006
		var cx := (x0 + x1) * 0.5
		var fz := deep - 0.02 + 0.01
		if absf(cx - hob) < dw * 0.6:
			for k in 3:
				var hh := (top - 0.16) / 3.0
				var y := 0.11 + hh * (float(k) + 0.5)
				s.cbox(front, Vector3(cx, y, fz), Vector3(x1 - x0, hh - 0.006, 0.02), 0.004)
				s.cyl(pull, Vector3(cx - 0.09, y + hh * 0.28, fz + 0.02), Vector3(cx + 0.09, y + hh * 0.28, fz + 0.02), 0.007, 0.007, 6)
		else:
			s.cbox(front, Vector3(cx, 0.11 + (top - 0.16) * 0.5, fz), Vector3(x1 - x0, top - 0.17, 0.02), 0.004)
			if deco:
				# a raised-and-fielded door: a moulded frame proud of the panel
				s.frame("lacquer", Vector3(cx, 0.11 + (top - 0.16) * 0.5, fz + 0.013), x1 - x0 - 0.03, top - 0.2, 0.045, 0.008, 0.0)
			else:
				# a dark shadow line at the top: the finger pull of a handleless front
				s.cbox("dark", Vector3(cx, top - 0.075, fz + 0.0105), Vector3(x1 - x0 - 0.01, 0.012, 0.002), 0.0)
			var hx := x1 - 0.05 if i % 2 == 0 else x0 + 0.05
			if deco:
				s.cyl(pull, Vector3(hx, top - 0.3, fz + 0.022), Vector3(hx, top - 0.12, fz + 0.022), 0.008, 0.008, 6)
			else:
				s.cbox(pull, Vector3(hx, top - 0.16, fz + 0.016), Vector3(0.02, 0.12, 0.014), 0.004)
	# worktop, cut round the sink
	var t0 := top - 0.04
	var sw := 0.5
	var over := deep + 0.03
	var has_sink := sink > u0 + 0.2 and sink < u1 - 0.2
	if has_sink:
		var a0 := maxf(u0, sink - sw * 0.5)
		var a1 := minf(u1, sink + sw * 0.5)
		if a0 - u0 > 0.01:
			s.cbox(work, Vector3((u0 + a0) * 0.5, t0 + 0.02, over * 0.5), Vector3(a0 - u0, 0.04, over), 0.012)
		if u1 - a1 > 0.01:
			s.cbox(work, Vector3((a1 + u1) * 0.5, t0 + 0.02, over * 0.5), Vector3(u1 - a1, 0.04, over), 0.012)
		s.cbox(work, Vector3(sink, t0 + 0.02, 0.05), Vector3(a1 - a0, 0.04, 0.1), 0.004)
		s.cbox(work, Vector3(sink, t0 + 0.02, over - 0.06), Vector3(a1 - a0, 0.04, 0.12), 0.004)
		# the basin: a steel tub let into the gap
		var bz0 := 0.1
		var bz1 := over - 0.12
		var bd := 0.2
		s.cbox("steel", Vector3(sink, top - bd, (bz0 + bz1) * 0.5), Vector3(a1 - a0, 0.01, bz1 - bz0), 0.0)
		s.cbox("steel", Vector3(a0 + 0.005, top - bd * 0.5, (bz0 + bz1) * 0.5), Vector3(0.01, bd, bz1 - bz0), 0.0)
		s.cbox("steel", Vector3(a1 - 0.005, top - bd * 0.5, (bz0 + bz1) * 0.5), Vector3(0.01, bd, bz1 - bz0), 0.0)
		s.cbox("steel", Vector3(sink, top - bd * 0.5, bz0 + 0.005), Vector3(a1 - a0, bd, 0.01), 0.0)
		s.cbox("steel", Vector3(sink, top - bd * 0.5, bz1 - 0.005), Vector3(a1 - a0, bd, 0.01), 0.0)
		s.cyl("dark", Vector3(sink, top - bd + 0.006, (bz0 + bz1) * 0.5), Vector3(sink, top - bd + 0.012, (bz0 + bz1) * 0.5), 0.035, 0.035, 8)
		# tap: a riser and a swan neck, a lever
		var tap := pull if deco else "steel"
		s.cyl(tap, Vector3(sink, top, 0.05), Vector3(sink, top + 0.3, 0.05), 0.014, 0.012, 8)
		s.cyl(tap, Vector3(sink, top + 0.3, 0.05), Vector3(sink, top + 0.32, 0.2), 0.012, 0.011, 8)
		s.cyl(tap, Vector3(sink, top + 0.32, 0.2), Vector3(sink, top + 0.24, 0.24), 0.011, 0.01, 8)
		s.cyl(tap, Vector3(sink + 0.03, top + 0.12, 0.05), Vector3(sink + 0.1, top + 0.15, 0.05), 0.007, 0.006, 6)
		# a rack and a cloth
		if not deco:
			var rx := sink + (0.42 if sink + 0.6 < u1 else -0.42)
			if rx > u0 + 0.15 and rx < u1 - 0.15 and absf(rx - hob) > 0.45:
				for k in 6:
					s.cyl("metal", Vector3(rx - 0.12 + float(k) * 0.05, top, 0.2), Vector3(rx - 0.12 + float(k) * 0.05, top + 0.14, 0.24), 0.004, 0.004, 4, 0)
				s.cbox("metal", Vector3(rx, top + 0.01, 0.25), Vector3(0.32, 0.02, 0.26), 0.003)
				s.cbox("enamel", Vector3(rx - 0.02, top + 0.09, 0.27), Vector3(0.012, 0.16, 0.16), 0.003)
				s.cbox("enamel", Vector3(rx + 0.04, top + 0.08, 0.27), Vector3(0.012, 0.14, 0.14), 0.003)
	else:
		s.cbox(work, Vector3((u0 + u1) * 0.5, t0 + 0.02, over * 0.5), Vector3(u1 - u0, 0.04, over), 0.012)
	# hob
	var has_hob := hob > u0 + 0.2 and hob < u1 - 0.2
	if has_hob:
		if deco or c["style"] == "grow":
			s.cbox("lacquer", Vector3(hob, top + 0.004, 0.32), Vector3(0.56, 0.008, 0.48), 0.003)
			for k in 4:
				var hx := hob + (-0.13 if k % 2 == 0 else 0.13)
				var hz := 0.2 if k < 2 else 0.44
				s.cyl("steel", Vector3(hx, top + 0.008, hz), Vector3(hx, top + 0.01, hz), 0.08 if k == 0 else 0.065, 0.08 if k == 0 else 0.065, 12, 1)
				s.cyl("lacquer", Vector3(hx, top + 0.009, hz), Vector3(hx, top + 0.011, hz), 0.07 if k == 0 else 0.056, 0.07 if k == 0 else 0.056, 12, 1)
		else:
			# a two-ring gas hob with trivets and front knobs
			s.cbox("steel", Vector3(hob, top + 0.04, 0.3), Vector3(0.56, 0.08, 0.46), 0.01)
			for k in 2:
				var hx := hob + (-0.13 if k == 0 else 0.13)
				s.cyl("dark", Vector3(hx, top + 0.08, 0.3), Vector3(hx, top + 0.095, 0.3), 0.07, 0.05, 10)
				for b in 4:
					var ang := PI * 0.25 + PI * 0.5 * float(b)
					s.cbox("dark", Vector3(hx + cos(ang) * 0.07, top + 0.1, 0.3 + sin(ang) * 0.07), Vector3(0.11 * absf(cos(ang)) + 0.012, 0.012, 0.11 * absf(sin(ang)) + 0.012), 0.0)
				s.cyl("dark", Vector3(hx, top + 0.04, 0.53), Vector3(hx, top + 0.04, 0.56), 0.022, 0.02, 8)
			# a pan
			s.cyl("metal", Vector3(hob + 0.13, top + 0.105, 0.3), Vector3(hob + 0.13, top + 0.17, 0.3), 0.11, 0.12, 12, 1)
			s.cyl("dark", Vector3(hob + 0.24, top + 0.15, 0.3), Vector3(hob + 0.42, top + 0.16, 0.3), 0.012, 0.012, 6)
		# hood
		var hood_y := minf(1.55, room_h - 0.75)
		if deco:
			for k in 3:
				var hw := 0.78 - float(k) * 0.18
				var hd := 0.52 - float(k) * 0.12
				var hy := hood_y + float(k) * 0.16
				s.cbox("lacquer", Vector3(hob, hy + 0.08, hd * 0.5), Vector3(hw, 0.16, hd), 0.01)
				s.cbox("brass", Vector3(hob, hy + 0.005, hd * 0.5 + 0.002), Vector3(hw + 0.01, 0.012, hd + 0.01), 0.002)
			var cy := hood_y + 0.48
			s.cbox("lacquer", Vector3(hob, (cy + room_h) * 0.5, 0.14), Vector3(0.3, room_h - cy, 0.28), 0.006)
		else:
			s.cbox("steel", Vector3(hob, hood_y + 0.07, 0.25), Vector3(0.62, 0.14, 0.5), 0.01)
			s.cbox("dark", Vector3(hob, hood_y - 0.002, 0.27), Vector3(0.5, 0.006, 0.38), 0.0)
			s.cbox("steel", Vector3(hob, (hood_y + 0.14 + room_h) * 0.5, 0.12), Vector3(0.22, room_h - hood_y - 0.14, 0.2), 0.004)
	# the worktop's front edge: a brass nosing in deco, a dark lip elsewhere (the overhang throws a line on the doors)
	s.cbox("brass" if deco else "dark", Vector3((u0 + u1) * 0.5, t0 - 0.004, over - 0.008), Vector3(u1 - u0, 0.008, 0.016), 0.0)
	s.cbox("dark", Vector3((u0 + u1) * 0.5, t0 - 0.02, deep - 0.005), Vector3(u1 - u0, 0.03, 0.006), 0.0)
	# splashback
	var sp := "marble" if deco else "tile_white"
	var sp_top := 1.45 if bool(f.get("upper", true)) else minf(1.5, room_h - 0.4)
	if c["style"] == "works":
		sp = "steel"
	var spl := Shapes.new()
	s.uv_metres = 0.6 if not deco else 1.2
	s.cbox(sp, Vector3((u0 + u1) * 0.5, (top + sp_top) * 0.5, 0.006), Vector3(u1 - u0, sp_top - top, 0.012), 0.0)
	s.uv_metres = 0.0
	if deco:
		s.cbox("brass", Vector3((u0 + u1) * 0.5, sp_top, 0.012), Vector3(u1 - u0, 0.014, 0.02), 0.003)
	# wall units
	if bool(f.get("upper", true)):
		var y0 := 1.45
		var y1 := minf(2.15, room_h - 0.08)
		var segs: Array = []
		if has_hob:
			if hob - 0.36 > u0 + 0.2:
				segs.append([u0, hob - 0.36])
			if u1 - (hob + 0.36) > 0.2:
				segs.append([hob + 0.36, u1])
		else:
			segs.append([u0, u1])
		for seg in segs:
			var a0 := float(seg[0])
			var a1 := float(seg[1])
			s.cbox(body, Vector3((a0 + a1) * 0.5, (y0 + y1) * 0.5, 0.16), Vector3(a1 - a0, y1 - y0, 0.32), 0.004)
			var m := maxi(1, int(round((a1 - a0) / 0.5)))
			var ww := (a1 - a0) / float(m)
			for i in m:
				var x0 := a0 + ww * float(i) + 0.003
				var cx := x0 + (ww - 0.006) * 0.5
				var glassy := deco and i % 2 == 1
				s.cbox("smoked" if glassy else front, Vector3(cx, (y0 + y1) * 0.5, 0.33), Vector3(ww - 0.006, y1 - y0 - 0.006, 0.018), 0.004)
				if glassy:
					s.frame("brass", Vector3(cx, (y0 + y1) * 0.5, 0.343), ww - 0.006, y1 - y0 - 0.006, 0.02, 0.008, 0.0)
				var hx := x0 + ww - 0.05 if i % 2 == 0 else x0 + 0.05
				s.cbox(pull, Vector3(hx, y0 + 0.09, 0.348), Vector3(0.018, 0.1, 0.014), 0.004)
			s.cbox("glow_warm", Vector3((a0 + a1) * 0.5, y0 - 0.006, 0.26), Vector3(a1 - a0 - 0.1, 0.008, 0.025), 0.0)
		_block(c, xf, u0, u1, 0.0, 0.34, y0 - 0.05, room_h)
	elif bool(f.get("rail", true)):
		# a rail with utensils, and a shelf over it
		s.cyl("steel", Vector3(u0 + 0.1, 1.3, 0.04), Vector3(u1 - 0.1, 1.3, 0.04), 0.008, 0.008, 6)
		var k := 0
		var x := u0 + 0.2
		while x < u1 - 0.15:
			if absf(x - hob) > 0.3:
				s.cyl("steel" if k % 2 == 0 else "wood_dark", Vector3(x, 1.28, 0.05), Vector3(x, 1.05 + float(k % 3) * 0.03, 0.05), 0.006, 0.012, 5)
			x += 0.11
			k += 1
	# small appliances along the worktop, clear of the sink and hob
	var spots: Array = []
	var x := u0 + 0.18
	while x < u1 - 0.18:
		if (not has_sink or absf(x - sink) > 0.42) and (not has_hob or absf(x - hob) > 0.42):
			spots.append(x)
			x += 0.36
		else:
			x += 0.1
	var kinds := ["kettle", "cooker", "jars", "board", "micro"] if not deco else ["jars", "kettle", "bottles", "board"]
	for i in spots.size():
		_appliance(s, kinds[(i + _h(u0, u1)) % kinds.size()], Vector3(float(spots[i]), top, 0.27), deco, u1 - u0)
	# a bar ledge on the room side
	if bool(f.get("bar", false)):
		s.cbox("marble_dark" if deco else work, Vector3((u0 + u1) * 0.5, 1.08, deep + 0.17), Vector3(u1 - u0, 0.04, 0.26), 0.006)
		s.cbox(body, Vector3((u0 + u1) * 0.5, 0.54, deep + 0.03), Vector3(u1 - u0, 1.08, 0.06), 0.004)
		if deco:
			s.cbox("brass", Vector3((u0 + u1) * 0.5, 0.11, deep + 0.065), Vector3(u1 - u0, 0.02, 0.012), 0.002)
			for k in int((u1 - u0) / 0.16):
				var fx := u0 + 0.08 + float(k) * 0.16
				s.cyl("bronze", Vector3(fx, 0.14, deep + 0.065), Vector3(fx, 1.04, deep + 0.065), 0.018, 0.018, 6, 0)
		_block(c, xf, u0, u1, 0.0, deep + 0.32, 0.0, 1.15)
		_solid(c, xf, Vector3((u0 + u1) * 0.5, 0.55, (deep + 0.3) * 0.5), Vector3(u1 - u0, 1.1, deep + 0.3))
	_block(c, xf, u0, u1, 0.0, deep + 0.04, 0.0, top + 0.35)
	_solid(c, xf, Vector3((u0 + u1) * 0.5, top * 0.5, deep * 0.5), Vector3(u1 - u0, top, deep))


static func _appliance(s: Shapes, kind: String, at: Vector3, deco: bool, _span: float) -> void:
	match kind:
		"kettle":
			s.cyl("dark", at, at + Vector3(0, 0.02, 0), 0.09, 0.09, 12, 1)
			s.cyl("brass" if deco else "enamel", at + Vector3(0, 0.02, 0), at + Vector3(0, 0.2, 0), 0.08, 0.06, 12, 1)
			s.cyl("dark", at + Vector3(0.05, 0.17, 0), at + Vector3(0.1, 0.06, 0), 0.012, 0.012, 6)
			s.cyl("brass" if deco else "enamel", at + Vector3(-0.06, 0.12, 0), at + Vector3(-0.13, 0.19, 0), 0.012, 0.007, 6)
		"cooker":
			s.cyl("enamel", at, at + Vector3(0, 0.17, 0), 0.13, 0.13, 14, 1)
			s.cyl("steel", at + Vector3(0, 0.17, 0), at + Vector3(0, 0.21, 0), 0.13, 0.09, 14, 1)
			s.cbox("dark", at + Vector3(0, 0.1, 0.12), Vector3(0.1, 0.05, 0.03), 0.006)
			s.cbox("glow_amber", at + Vector3(0.03, 0.1, 0.134), Vector3(0.012, 0.012, 0.004), 0.0)
		"jars":
			for k in 3:
				var p := at + Vector3(-0.09 + float(k) * 0.09, 0, -0.08)
				var hh := 0.12 + float(k % 2) * 0.05
				s.cyl("glass", p, p + Vector3(0, hh, 0), 0.04, 0.04, 8, 1)
				s.cyl("wood_dark" if k != 1 else "steel", p + Vector3(0, hh, 0), p + Vector3(0, hh + 0.025, 0), 0.041, 0.041, 8, 1)
		"bottles":
			for k in 3:
				var p := at + Vector3(-0.08 + float(k) * 0.08, 0, -0.1)
				s.cyl("smoked", p, p + Vector3(0, 0.2, 0), 0.032, 0.032, 8, 1)
				s.cyl("smoked", p + Vector3(0, 0.2, 0), p + Vector3(0, 0.29, 0), 0.032, 0.012, 8, 1)
		"board":
			s.cbox("wood", at + Vector3(0, 0.15, -0.2), Vector3(0.3, 0.3, 0.02), 0.006)
			s.cbox("wood_dark", at + Vector3(0.12, 0.08, 0.0), Vector3(0.1, 0.16, 0.08), 0.008)
			for k in 3:
				s.cyl("dark", at + Vector3(0.1 + float(k) * 0.02, 0.16, 0.0), at + Vector3(0.1 + float(k) * 0.02, 0.24, 0.0), 0.008, 0.008, 4)
		"micro":
			s.cbox("enamel", at + Vector3(0, 0.15, -0.02), Vector3(0.46, 0.28, 0.34), 0.014)
			s.cbox("smoked", at + Vector3(-0.05, 0.15, 0.152), Vector3(0.3, 0.2, 0.008), 0.003)
			s.cbox("dark", at + Vector3(0.17, 0.15, 0.152), Vector3(0.08, 0.22, 0.008), 0.003)
			s.cbox("glow_green", at + Vector3(0.17, 0.24, 0.158), Vector3(0.05, 0.016, 0.003), 0.0)


# --- storage, services ------------------------------------------------------------

## Built-in shelving: a wall rack (y[0] above the floor) or a floor-to-height unit, stocked with books, boxes and jars.
static func _shelves(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	var xf: Transform3D = fr["xf"]
	if f.has("lift"):
		xf = xf.translated(Vector3(0, float(f["lift"]) - float(fr["y"]), 0))
	s.xf = xf
	var deco := _deco(c)
	var ua := _u(fr, float(f["a"][0]))
	var ub := _u(fr, float(f["a"][1]))
	var u0 := minf(ua, ub)
	var u1 := maxf(ua, ub)
	var y0 := float(f["y"][0])
	var y1 := float(f["y"][1])
	var deep := float(f.get("deep", 0.3))
	var rows := int(f.get("rows", 3))
	var wood := "wood_dark" if deco else ("steel" if c["style"] == "works" or c["style"] == "neo" and bool(f.get("open", false)) else "wood")
	var floor_unit := y0 < 0.2
	if floor_unit:
		# sides, top, back, plinth
		s.cbox(wood, Vector3(u0 + 0.015, y1 * 0.5, deep * 0.5), Vector3(0.03, y1, deep), 0.004)
		s.cbox(wood, Vector3(u1 - 0.015, y1 * 0.5, deep * 0.5), Vector3(0.03, y1, deep), 0.004)
		s.cbox(wood, Vector3((u0 + u1) * 0.5, y1 - 0.02, deep * 0.5), Vector3(u1 - u0, 0.04, deep), 0.006)
		s.cbox("dark", Vector3((u0 + u1) * 0.5, 0.05, deep * 0.5 - 0.02), Vector3(u1 - u0 - 0.06, 0.1, deep - 0.04), 0.0)
		s.cbox(wood, Vector3((u0 + u1) * 0.5, y1 * 0.5, 0.008), Vector3(u1 - u0, y1, 0.016), 0.0)
		if deco:
			s.cbox("brass", Vector3((u0 + u1) * 0.5, y1 - 0.045, deep + 0.002), Vector3(u1 - u0, 0.012, 0.006), 0.0)
			# a stepped crown
			s.cbox(wood, Vector3((u0 + u1) * 0.5, y1 + 0.03, deep * 0.5), Vector3(u1 - u0 - 0.1, 0.06, deep - 0.04), 0.004)
		# low doors on the bottom row
		var n := maxi(1, int(round((u1 - u0) / 0.45)))
		var dw := (u1 - u0 - 0.06) / float(n)
		for i in n:
			var cx := u0 + 0.03 + dw * (float(i) + 0.5)
			s.cbox("lacquer" if deco else "cabinet", Vector3(cx, 0.1 + 0.25, deep - 0.01), Vector3(dw - 0.006, 0.5, 0.02), 0.004)
			s.cbox("brass" if deco else "steel", Vector3(cx + (dw * 0.35 if i % 2 == 0 else -dw * 0.35), 0.5, deep + 0.006), Vector3(0.016, 0.08, 0.012), 0.003)
		var shelf_y := 0.62
		var step := (y1 - 0.1 - shelf_y) / float(maxi(rows - 1, 1))
		for r in rows - 1:
			var y := shelf_y + step * float(r)
			s.cbox(wood, Vector3((u0 + u1) * 0.5, y, deep * 0.5), Vector3(u1 - u0 - 0.06, 0.03, deep - 0.02), 0.004)
			_stock(s, Vector3((u0 + u1) * 0.5, y + 0.015, deep * 0.5), u1 - u0 - 0.12, deep - 0.06, step - 0.06, _h(u0 + y, u1))
		_block(c, xf, u0, u1, 0.0, deep + 0.03, 0.0, y1 + 0.08)
		_solid(c, xf, Vector3((u0 + u1) * 0.5, y1 * 0.5, deep * 0.5), Vector3(u1 - u0, y1, deep))
		return
	var step2 := (y1 - y0) / float(maxi(rows, 1))
	for r in rows + 1:
		var y := y0 + step2 * float(r)
		if r < rows or bool(f.get("open", false)):
			s.cbox(wood, Vector3((u0 + u1) * 0.5, y, deep * 0.5), Vector3(u1 - u0, 0.025, deep), 0.004)
		if r < rows:
			_stock(s, Vector3((u0 + u1) * 0.5, y + 0.0125, deep * 0.5), u1 - u0 - 0.08, deep - 0.05, step2 - 0.05, _h(u0 + y, u1))
	if bool(f.get("open", false)):
		# brackets on a rail
		for x: float in [u0 + 0.12, u1 - 0.12]:
			s.cbox("steel", Vector3(x, (y0 + y1) * 0.5, 0.012), Vector3(0.02, y1 - y0 + 0.1, 0.024), 0.0)
			for r in rows + 1:
				s.cbox("steel", Vector3(x, y0 + step2 * float(r) - 0.02, deep * 0.45), Vector3(0.012, 0.03, deep * 0.85), 0.0)
	else:
		s.cbox(wood, Vector3(u0 + 0.012, (y0 + y1) * 0.5, deep * 0.5), Vector3(0.024, y1 - y0, deep), 0.003)
		s.cbox(wood, Vector3(u1 - 0.012, (y0 + y1) * 0.5, deep * 0.5), Vector3(0.024, y1 - y0, deep), 0.003)
	_block(c, xf, u0, u1, 0.0, deep + 0.03, y0 - 0.05, y1 + 0.05)


## Things on a shelf: books standing and lying, boxes, jars, a plant now and then.
static func _stock(s: Shapes, at: Vector3, span: float, deep: float, room: float, salt: int) -> void:
	var books := ["fabric_wine", "fabric_ink", "fabric_teal", "fabric_sand", "fabric_olive", "sheet", "cabinet"]
	var x := -span * 0.5
	var k := salt
	while x < span * 0.5 - 0.06:
		k = absi(hash(k + 7))
		var kind := k % 10
		if kind < 5:
			# a run of books
			var run := 3 + k % 6
			for b in run:
				k = absi(hash(k + 3))
				var t := 0.02 + float(k % 25) / 1000.0
				var hh := minf(room - 0.02, 0.15 + float(k % 9) / 100.0)
				if x + t > span * 0.5:
					break
				s.cbox(books[k % books.size()], at + Vector3(x + t * 0.5, hh * 0.5, 0), Vector3(t, hh, deep * (0.7 + float(k % 3) * 0.1)), 0.003)
				x += t + 0.002
		elif kind == 5:
			for b in 3:
				var t := 0.035
				s.cbox(books[(k + b) % books.size()], at + Vector3(x + 0.11, t * (float(b) + 0.5), 0), Vector3(0.2 - float(b) * 0.02, t, deep * 0.7), 0.003)
			x += 0.24
		elif kind == 6:
			var bw := minf(0.3, span * 0.5 - x)
			if bw > 0.12:
				s.cbox("cabinet" if k % 2 == 0 else "plastic", at + Vector3(x + bw * 0.5, minf(room - 0.02, 0.18) * 0.5, 0), Vector3(bw - 0.02, minf(room - 0.02, 0.18), deep * 0.8), 0.01)
			x += bw
		elif kind == 7:
			for j in 2:
				s.cyl("glass", at + Vector3(x + 0.05 + float(j) * 0.08, 0, 0), at + Vector3(x + 0.05 + float(j) * 0.08, minf(room - 0.03, 0.14), 0), 0.035, 0.035, 8, 1)
			x += 0.2
		elif kind == 8:
			var p := at + Vector3(x + 0.08, 0, 0)
			s.cyl("plastic", p, p + Vector3(0, 0.1, 0), 0.05, 0.06, 8, 1)
			s.clump("plant", p + Vector3(0, 0.15, 0), Vector3(0.08, minf(0.07, room * 0.4), 0.08))
			x += 0.18
		else:
			x += 0.1 + float(k % 10) / 100.0


static func _ac(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	var u := _u(fr, float(f["at"]))
	var small := bool(f.get("small", false))
	var w := 0.62 if small else 0.86
	var y := float(f.get("y", float(fr["h"]) - 0.42))
	s.xf = fr["xf"]
	s.cbox("enamel", Vector3(u, y, 0.11), Vector3(w, 0.28, 0.22), 0.04)
	s.cbox("dark", Vector3(u, y - 0.11, 0.18), Vector3(w - 0.08, 0.03, 0.06), 0.004)
	for k in 5:
		s.cbox("plastic", Vector3(u, y + 0.08 - float(k) * 0.022, 0.222), Vector3(w - 0.2, 0.006, 0.004), 0.0)
	s.cbox("glow_cyan", Vector3(u + w * 0.38, y - 0.02, 0.222), Vector3(0.012, 0.012, 0.004), 0.0)
	# the condensate pipe and the refrigerant line, down and away
	var px := u + w * 0.5 - 0.06
	s.cyl("plastic", Vector3(px, y - 0.12, 0.05), Vector3(px, 0.06, 0.05), 0.012, 0.012, 6)
	s.cbox("enamel", Vector3(px + 0.05, (y - 0.12) * 0.5 + 0.1, 0.035), Vector3(0.07, y - 0.32, 0.06), 0.01)
	_block(c, fr["xf"], u - w * 0.5, u + w * 0.5 + 0.1, 0.0, 0.25, y - 0.2, y + 0.2)


static func _pipes(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var ua := _u(fr, float(f["a"][0]))
	var ub := _u(fr, float(f["a"][1]))
	var u0 := minf(ua, ub)
	var u1 := maxf(ua, ub)
	var y := float(f.get("y", float(fr["h"]) - 0.18))
	var key := "rust" if bool(f.get("rust", false)) else ("steel" if _deco(c) else "metal")
	var n := int(f.get("n", 2))
	for i in n:
		var r := 0.03 + float(i % 2) * 0.015
		var z := 0.06 + float(i) * 0.09
		var yy := y - float(i) * 0.02
		s.cyl(key, Vector3(u0, yy, z), Vector3(u1, yy, z), r, r, 8)
		# couplings every metre or so
		var x := u0 + 0.4
		while x < u1 - 0.2:
			s.cyl("dark", Vector3(x - 0.03, yy, z), Vector3(x + 0.03, yy, z), r + 0.008, r + 0.008, 8)
			x += 1.1
	# brackets
	var bx := u0 + 0.25
	while bx < u1:
		s.cbox("dark", Vector3(bx, y + 0.0, 0.04 + 0.045 * float(n)), Vector3(0.03, 0.05, 0.09 * float(n) + 0.02), 0.0)
		bx += 1.2
	# one drops to a valve near the floor at the start
	s.cyl(key, Vector3(u0 + 0.06, y, 0.06), Vector3(u0 + 0.06, 0.25, 0.06), 0.03, 0.03, 8)
	s.cyl("fabric_wine", Vector3(u0 + 0.06, 0.95, 0.06), Vector3(u0 + 0.06, 0.95, 0.15), 0.01, 0.01, 6)
	s.cyl("fabric_wine", Vector3(u0 + 0.06, 0.95, 0.15), Vector3(u0 + 0.06, 0.95, 0.152), 0.05, 0.05, 8)


static func _tray(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var ua := _u(fr, float(f["a"][0]))
	var ub := _u(fr, float(f["a"][1]))
	var u0 := minf(ua, ub)
	var u1 := maxf(ua, ub)
	var y := float(f.get("y", float(fr["h"]) - 0.16))
	if not bool(f.get("bare", false)):
		s.cbox("steel", Vector3((u0 + u1) * 0.5, y - 0.04, 0.14), Vector3(u1 - u0, 0.008, 0.2), 0.0)
		s.cbox("steel", Vector3((u0 + u1) * 0.5, y, 0.04), Vector3(u1 - u0, 0.08, 0.006), 0.0)
		s.cbox("steel", Vector3((u0 + u1) * 0.5, y, 0.24), Vector3(u1 - u0, 0.08, 0.006), 0.0)
	for k in 4:
		var z := 0.08 + float(k) * 0.045
		var sag := 0.0 if not bool(f.get("bare", false)) else 0.08
		var key: String = ["rubber", "dark", "fabric_ink", "rubber"][k]
		var prev := Vector3(u0, y - 0.025, z)
		var steps := 6
		for i in range(1, steps + 1):
			var t := float(i) / float(steps)
			var p := Vector3(lerpf(u0, u1, t), y - 0.025 - sin(t * PI * 3.0) * sag * 0.5 - sag * 0.5 * float(i % 2), z)
			s.cyl(key, prev, p, 0.011, 0.011, 5, 0)
			prev = p
	# a junction box and a drop to a switch
	s.cbox("enamel", Vector3(u0 + 0.3, y - 0.2, 0.05), Vector3(0.14, 0.14, 0.08), 0.01)
	s.cyl("rubber", Vector3(u0 + 0.3, y - 0.27, 0.05), Vector3(u0 + 0.3, 1.25, 0.03), 0.01, 0.01, 5, 0)
	s.cbox("enamel", Vector3(u0 + 0.3, 1.2, 0.02), Vector3(0.09, 0.12, 0.03), 0.006)


## Exposed beams across the ceiling: steel I-sections or concrete downstands.
static func _beams(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	var top := float(room["y"]) + float(room["h"])
	var along_z := str(f["axis"]) == "z"
	var span := float(room["d"]) if along_z else float(room["w"])
	for at in f["at"]:
		var p := Vector3(float(room["x"]) + float(at), top, float(room["z"])) if along_z else Vector3(float(room["x"]), top, float(room["z"]) + float(at))
		var sz := func(w: float, hh: float) -> Vector3: return Vector3(w, hh, span) if along_z else Vector3(span, hh, w)
		if str(f.get("kind", "steel")) == "steel":
			s.cbox("steel", p - Vector3(0, 0.02, 0), sz.call(0.2, 0.03), 0.0)
			s.cbox("steel", p - Vector3(0, 0.17, 0), sz.call(0.012, 0.28), 0.0)
			s.cbox("steel", p - Vector3(0, 0.31, 0), sz.call(0.2, 0.025), 0.0)
			# rivet plates at the walls
			for e: float in [-1.0, 1.0]:
				var q := p + (Vector3(0, -0.17, e * (span * 0.5 - 0.2)) if along_z else Vector3(e * (span * 0.5 - 0.2), -0.17, 0))
				s.cbox("rust", q, Vector3(0.03, 0.26, 0.18) if along_z else Vector3(0.18, 0.26, 0.03), 0.0)
		else:
			s.cbox("concrete", p - Vector3(0, 0.15, 0), sz.call(0.3, 0.3), 0.02)


## Low ribs across a curved ceiling: the capsule's moulded shell, a hull's frames.
static func _ribs(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	var top := float(room["y"]) + float(room["h"])
	var along_z := str(f["axis"]) == "z"
	var length := float(room["d"]) if along_z else float(room["w"])
	var span := float(room["w"]) if along_z else float(room["d"])
	var key := "wood_dark" if c["style"] == "boat" else "plastic"
	var every := float(f.get("every", 0.6))
	var n := int(length / every)
	for i in n:
		var t := -length * 0.5 + every * (float(i) + 0.5) + (length - every * float(n)) * 0.5
		# a rib: a flat across the ceiling and a knee down each wall
		var p := Vector3(float(room["x"]), top - 0.035, float(room["z"]) + t) if along_z else Vector3(float(room["x"]) + t, top - 0.035, float(room["z"]))
		var across := Vector3(span - 0.14, 0.07, 0.06) if along_z else Vector3(0.06, 0.07, span - 0.14)
		s.cbox(key, p, across, 0.01)
		for e: float in [-1.0, 1.0]:
			var side := Vector3(e * (span * 0.5 - IN - 0.035), 0, 0) if along_z else Vector3(0, 0, e * (span * 0.5 - IN - 0.035))
			var hh := 0.55 if c["style"] == "boat" else 0.3
			s.cbox(key, p + side - Vector3(0, hh * 0.5, 0), Vector3(0.07, hh, 0.06) if along_z else Vector3(0.06, hh, 0.07), 0.01)


static func _laundry(c: Dictionary, f: Dictionary) -> void:
	var s: Shapes = c["s"]
	var a: Vector3 = f["from"]
	var b: Vector3 = f["to"]
	s.cyl("dark", a, b, 0.005, 0.005, 4, 0)
	for e: Vector3 in [a, b]:
		s.cbox("steel", e + Vector3(0, 0.03, 0), Vector3(0.05, 0.08, 0.05), 0.0)
	var cloth := ["sheet", "fabric_ink", "fabric_teal", "towel", "fabric_sand", "fabric_wine"]
	var length := a.distance_to(b)
	var n := int(length / 0.42)
	var dir := (b - a).normalized()
	var across := Vector3(-dir.z, 0, dir.x)
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var p := a.lerp(b, t) - Vector3(0, 0.02 + sin(t * PI) * 0.05, 0)
		var k := _h(p.x, p.z + float(i))
		var hh := 0.35 + float(k % 30) / 100.0
		var ww := 0.26 + float(k % 13) / 100.0
		var size := Vector3(absf(dir.x) * ww + absf(across.x) * 0.02, hh, absf(dir.z) * ww + absf(across.z) * 0.02)
		s.cbox(cloth[k % cloth.size()], p - Vector3(0, hh * 0.5, 0), size + Vector3(0.012, 0, 0.012), 0.008, true)
		s.cbox("plastic", p + Vector3(0, 0.01, 0), Vector3(0.02, 0.04, 0.02), 0.0)
	var lo := a.min(b)
	var hi := a.max(b)
	c["home"]["blocked"].append({"x": (lo.x + hi.x) * 0.5, "z": (lo.z + hi.z) * 0.5, "w": hi.x - lo.x + 0.1,
		"d": hi.z - lo.z + 0.1, "y": a.y - 0.75, "h": 0.8, "fit": true})


## A row of hooks with a jacket and a bag on them.
static func _hooks(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var u := _u(fr, float(f["at"]))
	s.cbox("wood_dark", Vector3(u, 1.62, 0.012), Vector3(0.5, 0.07, 0.024), 0.004)
	for k in 3:
		s.cyl("steel", Vector3(u - 0.16 + float(k) * 0.16, 1.62, 0.02), Vector3(u - 0.16 + float(k) * 0.16, 1.66, 0.08), 0.006, 0.006, 5)
	s.cbox("fabric_ink", Vector3(u - 0.12, 1.3, 0.07), Vector3(0.36, 0.6, 0.1), 0.04, true)
	s.cbox("fabric_ink", Vector3(u - 0.12, 1.06, 0.07), Vector3(0.4, 0.14, 0.12), 0.04, true)
	s.cbox("fabric_olive", Vector3(u + 0.16, 1.38, 0.06), Vector3(0.24, 0.3, 0.1), 0.05, true)
	_block(c, fr["xf"], u - 0.3, u + 0.3, 0.0, 0.14, 0.95, 1.72)


## A door frame between two rooms: posts and a lintel on the line from `a` to `b` (home space, floor y).
static func _portal(c: Dictionary, f: Dictionary) -> void:
	var s: Shapes = c["s"]
	var a: Vector3 = f["a"]
	var b: Vector3 = f["b"]
	var hh := float(f.get("h", 2.3))
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var deco := _deco(c)
	var key := "wood_dark" if not deco else "lacquer"
	var post := Vector3(0.12, hh, 0.24) if along_x else Vector3(0.24, hh, 0.12)
	for p: Vector3 in [a, b]:
		s.cbox(key, p + Vector3(0, hh * 0.5, 0), post, 0.01)
	var mid := (a + b) * 0.5
	var lint := Vector3(absf(b.x - a.x) + 0.12, 0.16, 0.26) if along_x else Vector3(0.26, 0.16, absf(b.z - a.z) + 0.12)
	s.cbox(key, mid + Vector3(0, hh + 0.08, 0), lint, 0.01)
	# a noren curtain half across the opening
	var cloth := Vector3(absf(b.x - a.x) * 0.48, 0.55, 0.02) if along_x else Vector3(0.02, 0.55, absf(b.z - a.z) * 0.48)
	for side: float in [-1.0, 1.0]:
		var off := Vector3(absf(b.x - a.x) * 0.25 * side, 0, 0) if along_x else Vector3(0, 0, absf(b.z - a.z) * 0.25 * side)
		s.cbox("fabric_ink", mid + off + Vector3(0, hh - 0.28, 0), cloth, 0.008, true)
	s.cyl("wood", mid - (Vector3(absf(b.x - a.x) * 0.5, 0, 0) if along_x else Vector3(0, 0, absf(b.z - a.z) * 0.5)) + Vector3(0, hh - 0.02, 0),
		mid + (Vector3(absf(b.x - a.x) * 0.5, 0, 0) if along_x else Vector3(0, 0, absf(b.z - a.z) * 0.5)) + Vector3(0, hh - 0.02, 0), 0.012, 0.012, 6)
	for p: Vector3 in [a, b]:
		c["home"]["blocked"].append({"x": p.x, "z": p.z, "w": post.x + 0.04, "d": post.z + 0.04, "y": a.y, "h": hh + 0.2, "fit": true})


static func _column(c: Dictionary, f: Dictionary) -> void:
	var s: Shapes = c["s"]
	var x := float(f["x"])
	var z := float(f["z"])
	var r := float(f.get("r", 0.2))
	var room := _room_at(c, Vector3(x, 0.5, z))
	if room.is_empty():
		return
	var y0 := float(room["y"])
	var y1 := y0 + float(room["h"])
	if bool(f.get("steel", false)):
		s.cbox("steel", Vector3(x, (y0 + y1) * 0.5, z), Vector3(r * 2.0, y1 - y0, 0.02), 0.0)
		s.cbox("steel", Vector3(x, (y0 + y1) * 0.5, z - r + 0.01), Vector3(r * 2.0, y1 - y0, 0.02), 0.0)
		s.cbox("steel", Vector3(x, (y0 + y1) * 0.5, z + r - 0.01), Vector3(r * 2.0, y1 - y0, 0.02), 0.0)
		s.cbox("steel", Vector3(x, (y0 + y1) * 0.5, z), Vector3(0.02, y1 - y0, r * 2.0), 0.0)
		s.cbox("rust", Vector3(x, y0 + 0.02, z), Vector3(r * 2.4, 0.04, r * 2.4), 0.004)
		s.cbox("hazard", Vector3(x, y0 + 0.55, z), Vector3(r * 2.04, 0.9, r * 2.04), 0.0)
	elif _deco(c):
		# a round column, fluted, with a stepped bronze base and capital
		s.cyl("marble", Vector3(x, y0 + 0.2, z), Vector3(x, y1 - 0.3, z), r, r, 16, 0)
		for k in 12:
			var ang := TAU * float(k) / 12.0
			var p := Vector3(x + cos(ang) * r, 0, z + sin(ang) * r)
			s.cyl("bronze", Vector3(p.x, y0 + 0.3, p.z), Vector3(p.x, y1 - 0.4, p.z), 0.006, 0.006, 4, 0)
		for k in 3:
			var rr := r + 0.12 - float(k) * 0.04
			s.cyl("bronze", Vector3(x, y0 + float(k) * 0.07, z), Vector3(x, y0 + float(k) * 0.07 + 0.07, z), rr, rr, 16, 1)
			s.cyl("bronze", Vector3(x, y1 - 0.3 + float(k) * 0.1, z), Vector3(x, y1 - 0.2 + float(k) * 0.1, z), r + 0.03 + float(k) * 0.05, r + 0.03 + float(k) * 0.05, 16, 2)
		s.cyl("brass", Vector3(x, y1 - 0.42, z), Vector3(x, y1 - 0.4, z), r + 0.012, r + 0.012, 16, 0)
	else:
		s.cbox("concrete", Vector3(x, (y0 + y1) * 0.5, z), Vector3(r * 2.0, y1 - y0, r * 2.0), 0.02)
	c["home"]["blocked"].append({"x": x, "z": z, "w": r * 2.0 + 0.24, "d": r * 2.0 + 0.24, "y": y0, "h": y1 - y0, "fit": true})
	_solid(c, Transform3D.IDENTITY, Vector3(x, (y0 + y1) * 0.5, z), Vector3(r * 2.0, y1 - y0, r * 2.0))


## A shower in a room's corner: tray, tiled walls, a frosted screen, a riser and head, a towel.
static func _wet(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	var cn := str(f["corner"])
	var w := float(f.get("w", 0.9))
	var d := float(f.get("d", 0.9))
	var sx := 1.0 if cn.contains("e") else -1.0
	var sz := 1.0 if cn.contains("s") else -1.0
	var cx := float(room["x"]) + sx * (float(room["w"]) * 0.5 - IN - w * 0.5)
	var cz := float(room["z"]) + sz * (float(room["d"]) * 0.5 - IN - d * 0.5)
	var y := float(room["y"])
	var th := 2.05
	s.uv_metres = 0.6
	s.cbox("tile_white", Vector3(cx, y + 0.04, cz), Vector3(w, 0.08, d), 0.01)
	s.cbox("tile_white", Vector3(cx + sx * (w * 0.5 - 0.006), y + th * 0.5, cz), Vector3(0.012, th, d), 0.0)
	s.cbox("tile_white", Vector3(cx, y + th * 0.5, cz + sz * (d * 0.5 - 0.006)), Vector3(w, th, 0.012), 0.0)
	s.uv_metres = 0.0
	s.cyl("steel", Vector3(cx, y + 0.08, cz), Vector3(cx, y + 0.085, cz), 0.04, 0.04, 8, 1)
	# screen on the open long side, a gap to step in on the other
	var gx := cx - sx * (w * 0.5 - 0.01)
	s.cbox("smoked", Vector3(gx, y + 1.05, cz + sz * d * 0.18), Vector3(0.012, 1.9, d * 0.62), 0.0)
	s.cbox("steel", Vector3(gx, y + 2.01, cz + sz * d * 0.18), Vector3(0.03, 0.03, d * 0.62), 0.0)
	s.cbox("steel", Vector3(gx, y + 1.05, cz + sz * (d * 0.49)), Vector3(0.03, 1.9, 0.03), 0.0)
	# riser, head, mixer
	var wx := cx + sx * (w * 0.5 - 0.04)
	s.cyl("steel", Vector3(wx, y + 0.95, cz), Vector3(wx, y + 1.95, cz), 0.012, 0.012, 6)
	s.cyl("steel", Vector3(wx, y + 1.95, cz), Vector3(wx - sx * 0.25, y + 1.98, cz), 0.01, 0.01, 6)
	s.cyl("steel", Vector3(wx - sx * 0.25, y + 1.98, cz), Vector3(wx - sx * 0.25, y + 1.93, cz), 0.1, 0.1, 12)
	s.cbox("steel", Vector3(wx, y + 1.0, cz), Vector3(0.05, 0.12, 0.18), 0.01)
	s.cbox("towel", Vector3(gx - sx * 0.04, y + 1.25, cz - sz * (d * 0.32)), Vector3(0.05, 0.55, 0.3), 0.02, true)
	c["home"]["blocked"].append({"x": cx, "z": cz, "w": w + 0.1, "d": d + 0.1, "y": y, "h": th + 0.1, "fit": true})
	_solid(c, Transform3D.IDENTITY, Vector3(gx, y + 1.0, cz + sz * d * 0.18), Vector3(0.04, 2.0, d * 0.62))


## A wall basin with a mirror cabinet and a towel rail.
static func _basin(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var u := _u(fr, float(f["at"]))
	s.cbox("enamel", Vector3(u, 0.8, 0.22), Vector3(0.52, 0.12, 0.42), 0.04)
	s.cbox("steel", Vector3(u, 0.86, 0.24), Vector3(0.38, 0.012, 0.28), 0.0)
	s.cyl("enamel", Vector3(u, 0.1, 0.1), Vector3(u, 0.74, 0.1), 0.04, 0.05, 8)
	s.cyl("steel", Vector3(u, 0.86, 0.04), Vector3(u, 1.02, 0.04), 0.012, 0.012, 6)
	s.cyl("steel", Vector3(u, 1.02, 0.04), Vector3(u, 1.0, 0.16), 0.01, 0.01, 6)
	s.cbox("cabinet", Vector3(u, 1.55, 0.07), Vector3(0.5, 0.6, 0.14), 0.01)
	s.cbox("glass", Vector3(u, 1.55, 0.143), Vector3(0.44, 0.54, 0.006), 0.0)
	s.cbox("glow_white", Vector3(u, 1.88, 0.1), Vector3(0.46, 0.02, 0.05), 0.0)
	s.cyl("steel", Vector3(u + 0.4, 0.95, 0.07), Vector3(u + 0.4, 0.95, 0.1), 0.01, 0.01, 6)
	s.cyl("steel", Vector3(u + 0.4, 0.95, 0.1), Vector3(u + 0.72, 0.95, 0.1), 0.01, 0.01, 6)
	s.cbox("towel", Vector3(u + 0.56, 0.75, 0.1), Vector3(0.26, 0.42, 0.05), 0.02, true)
	_block(c, fr["xf"], u - 0.3, u + 0.78, 0.0, 0.46, 0.0, 1.95)
	_solid(c, fr["xf"], Vector3(u, 0.8, 0.22), Vector3(0.52, 0.14, 0.42))


static func _lockers(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var ua := _u(fr, float(f["a"][0]))
	var ub := _u(fr, float(f["a"][1]))
	var u0 := minf(ua, ub)
	var u1 := maxf(ua, ub)
	var n := int((u1 - u0) / 0.4)
	var w := (u1 - u0) / float(n)
	s.cbox("steel", Vector3((u0 + u1) * 0.5, 0.95, 0.2), Vector3(u1 - u0, 1.9, 0.4), 0.006)
	for i in n:
		var cx := u0 + w * (float(i) + 0.5)
		for r in 2:
			var cy := 0.5 + float(r) * 0.9
			s.cbox("metal", Vector3(cx, cy, 0.405), Vector3(w - 0.012, 0.86, 0.012), 0.003)
			for k in 4:
				s.cbox("dark", Vector3(cx, cy + 0.3 - float(k) * 0.025, 0.413), Vector3(w * 0.5, 0.008, 0.004), 0.0)
			s.cbox("dark", Vector3(cx + w * 0.32, cy - 0.05, 0.415), Vector3(0.025, 0.07, 0.012), 0.003)
			s.cbox("sheet", Vector3(cx - w * 0.2, cy + 0.36, 0.414), Vector3(0.08, 0.04, 0.003), 0.0)
	_block(c, fr["xf"], u0, u1, 0.0, 0.44, 0.0, 1.95)
	_solid(c, fr["xf"], Vector3((u0 + u1) * 0.5, 0.95, 0.2), Vector3(u1 - u0, 1.9, 0.4))


## A server rack against a wall: frame, units with lit fronts, cables.
static func _rack(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var u := _u(fr, float(f["at"]))
	var w := 0.6
	var d := 0.7
	var hh := 2.0
	s.cbox("lacquer", Vector3(u, hh * 0.5, d * 0.5), Vector3(w, hh, d), 0.01)
	s.frame("steel", Vector3(u, hh * 0.5, d + 0.005), w, hh, 0.04, 0.01, 0.0)
	var k := _h(u, 3.0)
	for i in 14:
		k = absi(hash(k + i))
		var y := 0.15 + float(i) * 0.12
		s.cbox("dark", Vector3(u, y, d - 0.01), Vector3(w - 0.08, 0.1, 0.02), 0.004)
		for l in 3:
			if (k >> l) % 2 == 0:
				s.cbox("glow_green" if (k >> (l + 3)) % 3 != 0 else "glow_amber", Vector3(u - 0.2 + float(l) * 0.02, y + 0.02, d + 0.002), Vector3(0.008, 0.008, 0.004), 0.0)
		s.cbox("plastic", Vector3(u + 0.08, y, d + 0.002), Vector3(0.24, 0.05, 0.004), 0.0)
	for i in 5:
		s.cyl(["rubber", "fabric_teal", "rubber", "fabric_wine", "dark"][i], Vector3(u + 0.22, 0.3 + float(i) * 0.3, d + 0.02), Vector3(u + 0.27 + float(i) * 0.01, 0.05, d + 0.08), 0.008, 0.008, 4, 0)
	_block(c, fr["xf"], u - w * 0.5, u + w * 0.5, 0.0, d + 0.06, 0.0, hh + 0.05)
	_solid(c, fr["xf"], Vector3(u, hh * 0.5, d * 0.5), Vector3(w, hh, d))


## A fireplace for the deco homes: a stepped bronze and marble surround, a lit firebox, a hearth slab.
static func _hearth(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	s.xf = fr["xf"]
	var u := _u(fr, float(f["at"]))
	var w := float(f.get("w", 1.6))
	s.cbox("marble_dark", Vector3(u, 0.05, 0.3), Vector3(w + 0.3, 0.1, 0.6), 0.01)
	for k in 3:
		var ww := w - float(k) * 0.22
		var hh := 1.25 + float(k) * 0.18
		s.cbox("marble" if k % 2 == 0 else "lacquer", Vector3(u, 0.1 + hh * 0.5, 0.06 + float(k) * 0.05), Vector3(ww, hh, 0.12), 0.01)
		s.cbox("brass", Vector3(u, 0.1 + hh + 0.006, 0.12 + float(k) * 0.05), Vector3(ww + 0.01, 0.014, 0.012), 0.0)
	s.cbox("lacquer", Vector3(u, 0.55, 0.21), Vector3(w * 0.55, 0.62, 0.04), 0.006)
	s.frame("brass", Vector3(u, 0.55, 0.232), w * 0.55, 0.62, 0.03, 0.012, 0.0)
	s.cbox("glow_amber", Vector3(u, 0.33, 0.22), Vector3(w * 0.45, 0.06, 0.03), 0.0)
	for k in 7:
		var x := u - w * 0.2 + float(k) * w * 0.4 / 6.0
		s.cbox("glow_warm", Vector3(x, 0.4 + float(k % 3) * 0.04, 0.215), Vector3(0.03, 0.1 + float(k % 3) * 0.06, 0.02), 0.0)
	# a mantel with two objects
	s.cbox("marble", Vector3(u, 1.68, 0.2), Vector3(w + 0.1, 0.06, 0.28), 0.01)
	s.cyl("bronze", Vector3(u - w * 0.35, 1.71, 0.2), Vector3(u - w * 0.35, 1.95, 0.2), 0.06, 0.03, 10)
	s.cbox("smoked", Vector3(u + w * 0.3, 1.8, 0.2), Vector3(0.12, 0.18, 0.12), 0.01)
	_block(c, fr["xf"], u - w * 0.5 - 0.15, u + w * 0.5 + 0.15, 0.0, 0.62, 0.0, 2.0)
	_solid(c, fr["xf"], Vector3(u, 0.85, 0.15), Vector3(w, 1.7, 0.3))


## A deco sunburst over a wall: rays of brass fanning up from a half disc.
static func _sunburst(c: Dictionary, f: Dictionary) -> void:
	var fr := _frame(c, int(f["room"]), str(f["side"]))
	var s: Shapes = c["s"]
	var u := _u(fr, float(f["at"]))
	var y := float(f.get("y", 2.2))
	var r := float(f.get("r", 0.6))
	var base: Transform3D = fr["xf"]
	s.xf = base
	s.cyl("bronze", Vector3(u, y, 0.0), Vector3(u, y, 0.03), r * 0.28, r * 0.28, 16, 1)
	s.cyl("brass", Vector3(u, y, 0.0), Vector3(u, y, 0.04), r * 0.2, r * 0.2, 16, 1)
	for k in 13:
		var ang := PI * float(k) / 12.0
		var len := r * (1.0 if k % 2 == 0 else 0.72)
		var t := Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(u, y, 0.0))
		s.xf = base * t
		s.cbox("brass" if k % 2 == 0 else "bronze", Vector3(r * 0.32 + len * 0.5 - r * 0.1, 0, 0.012), Vector3(len - r * 0.2, 0.022 if k % 2 == 0 else 0.014, 0.02), 0.003)
	s.xf = base
	s.cbox("brass", Vector3(u, y - 0.01, 0.01), Vector3(r * 2.2, 0.018, 0.02), 0.003)


static func _pool_rim(c: Dictionary, _f: Dictionary) -> void:
	var spec: Dictionary = c["home"]["spec"]
	if not spec.has("pool"):
		return
	var p: Dictionary = spec["pool"]
	var s: Shapes = c["s"]
	var x := float(p["x"])
	var z := float(p["z"])
	var w := float(p["w"])
	var d := float(p["d"])
	for e: float in [-1.0, 1.0]:
		s.cbox("marble", Vector3(x + e * (w * 0.5 + 0.08), 0.12, z), Vector3(0.16, 0.24, d + 0.32), 0.02)
		s.cbox("marble", Vector3(x, 0.12, z + e * (d * 0.5 + 0.08)), Vector3(w, 0.24, 0.16), 0.02)
		s.cbox("brass", Vector3(x, 0.245, z + e * (d * 0.5 + 0.08)), Vector3(w, 0.01, 0.03), 0.0)
	# steps down and a rail
	s.cyl("steel", Vector3(x - w * 0.5 + 0.3, 0.24, z - d * 0.5 - 0.08), Vector3(x - w * 0.5 + 0.3, 0.8, z - d * 0.5 - 0.08), 0.015, 0.015, 6)
	s.cyl("steel", Vector3(x - w * 0.5 + 0.3, 0.8, z - d * 0.5 - 0.08), Vector3(x - w * 0.5 + 0.3, 0.8, z - d * 0.5 + 0.15), 0.015, 0.015, 6)
	s.cyl("steel", Vector3(x - w * 0.5 + 0.3, 0.8, z - d * 0.5 + 0.15), Vector3(x - w * 0.5 + 0.3, 0.3, z - d * 0.5 + 0.15), 0.015, 0.015, 6)
	s.cbox("glow_cyan", Vector3(x, 0.04, z), Vector3(w - 0.3, 0.01, 0.04), 0.0)


static func _planters(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	for e: float in [-1.0, 1.0]:
		var x := float(room["x"])
		var z := float(room["z"]) + e * (float(room["d"]) * 0.5 - 0.45)
		s.cbox("marble_dark", Vector3(x, 0.25, z), Vector3(2.4, 0.5, 0.5), 0.02)
		s.cbox("brass", Vector3(x, 0.5, z), Vector3(2.42, 0.012, 0.52), 0.0)
		for k in 4:
			s.clump("plant_dark" if k % 2 == 0 else "plant", Vector3(x - 0.9 + float(k) * 0.6, 0.72, z), Vector3(0.32, 0.3, 0.22), k)
		c["home"]["blocked"].append({"x": x, "z": z, "w": 2.5, "d": 0.6, "y": 0.0, "h": 1.1, "fit": true})
		_solid(c, Transform3D.IDENTITY, Vector3(x, 0.25, z), Vector3(2.4, 0.5, 0.5))


## The vat house: a glasshouse frame over the ceiling, grow-light bars on chains, troughs with leaves, a mister.
static func _grow(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	var top := float(room["y"]) + float(room["h"])
	var w := float(room["w"])
	var d := float(room["d"])
	var x0 := float(room["x"]) - w * 0.5 + IN
	var z0 := float(room["z"]) - d * 0.5 + IN
	var k := 0
	var x := x0 + 0.85
	while x < x0 + w - 0.5:
		s.cbox("steel", Vector3(x, top - 0.05, float(room["z"])), Vector3(0.05, 0.1, d - 0.14), 0.0)
		x += 0.85
	var z := z0 + 1.2
	while z < z0 + d - 0.5:
		s.cbox("steel", Vector3(float(room["x"]), top - 0.04, z), Vector3(w - 0.14, 0.05, 0.04), 0.0)
		z += 1.2
	# the troughs from the listing: leaves in them
	for dd in c["home"]["spec"].get("dress", []):
		if str(dd["mat"]) == "plastic":
			var at: Vector3 = dd["at"]
			var sz: Vector3 = dd["size"]
			s.cbox("plastic", at, sz, 0.02)
			s.cbox("rust", at + Vector3(0, sz.y * 0.5 - 0.02, 0), Vector3(sz.x - 0.08, 0.04, sz.z - 0.08), 0.0)
			var n := int(sz.x / 0.22)
			for i in n:
				var p := at + Vector3(-sz.x * 0.5 + 0.11 + float(i) * 0.22, sz.y * 0.5, 0)
				s.blades("plant" if i % 2 == 0 else "plant_dark", p, Vector3(0.14, 0.16 + float(i % 3) * 0.04, 0.14), 6)
			# legs
			for e: float in [-1.0, 1.0]:
				s.cbox("steel", at + Vector3(e * (sz.x * 0.5 - 0.05), -sz.y * 0.5 - at.y * 0.5 + 0.0, 0), Vector3(0.04, maxf(at.y - sz.y * 0.5, 0.01), sz.z - 0.1), 0.0)
			k += 1
		elif str(dd["mat"]).begins_with("glow") and float((dd["at"] as Vector3).y) > 2.0:
			var at: Vector3 = dd["at"]
			var sz: Vector3 = dd["size"]
			# hang the light panel on chains, lower than the listing had it
			s.cbox("steel", at - Vector3(0, 0.55, 0), Vector3(sz.x, 0.05, sz.z), 0.006)
			for e: float in [-1.0, 1.0]:
				s.cyl("dark", at - Vector3(e * sz.x * 0.42, 0.53, 0), at + Vector3(-e * sz.x * 0.42, 0.25, 0), 0.006, 0.006, 4, 0)
	# a mister line along the north wall
	s.cyl("plastic", Vector3(x0 + 0.2, top - 0.55, z0 + 0.15), Vector3(x0 + w - 0.35, top - 0.55, z0 + 0.15), 0.012, 0.012, 6)
	var mx := x0 + 0.5
	while mx < x0 + w - 0.4:
		s.cyl("steel", Vector3(mx, top - 0.55, z0 + 0.15), Vector3(mx, top - 0.62, z0 + 0.17), 0.01, 0.006, 5)
		mx += 0.7


## The squat: plaster down to the block, a broken ceiling panel hanging, debris, a mattress-side milk crate.
static func _rubble(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	var top := float(room["y"]) + float(room["h"])
	var x := float(room["x"])
	var z := float(room["z"])
	var w := float(room["w"])
	var d := float(room["d"])
	# missing ceiling tiles: the joists behind
	for k in 4:
		s.cbox("wood_dark", Vector3(x - 0.9 + float(k) * 0.3, top + 0.005, z + 0.6), Vector3(0.06, 0.02, 1.6), 0.0)
	s.cbox("plaster_raw", Vector3(x - 0.45, top - 0.25, z + 1.1), Vector3(0.9, 0.02, 0.6), 0.0)
	# a hanging panel, tilted
	var t := Transform3D(Basis(Vector3(1, 0, 0), 0.6), Vector3(x - 0.45, top - 0.25, z + 0.3))
	s.xf = t
	s.cbox("plaster_raw", Vector3(0, 0, 0), Vector3(0.6, 0.02, 0.55), 0.0)
	s.xf = Transform3D.IDENTITY
	# debris along the walls
	var k := 0
	for i in 22:
		k = absi(hash(k + i * 13))
		var px := x - w * 0.5 + 0.2 + float(k % 100) / 100.0 * (w - 0.4)
		var edge := (k / 100) % 4
		var p := Vector3(px, 0.0, z - d * 0.5 + 0.15) if edge == 0 else (Vector3(px, 0.0, z + d * 0.5 - 0.15) if edge == 1 else
			Vector3(x - w * 0.5 + 0.15 if edge == 2 else x + w * 0.5 - 0.15, 0.0, z - d * 0.5 + 0.3 + float(k % 97) / 97.0 * (d - 0.6)))
		var sz := 0.03 + float(k % 7) * 0.012
		s.cbox("concrete" if k % 3 != 0 else "plaster_raw", p + Vector3(0, sz * 0.4, 0), Vector3(sz * 1.6, sz * 0.8, sz * 1.2), sz * 0.3)


## The houseboat's deck: planks over the frame, a rope rail, cleats, a lifebelt, a lantern pole.
static func _deck(c: Dictionary, f: Dictionary) -> void:
	var room: Dictionary = c["rooms"][int(f["room"])]
	var s: Shapes = c["s"]
	var x := float(room["x"])
	var z := float(room["z"])
	var w := float(room["w"])
	var d := float(room["d"])
	for e: float in [-1.0, 1.0]:
		s.cyl("wood", Vector3(x - w * 0.5 + 0.1, 0.9, z + e * (d * 0.5 - 0.06)), Vector3(x + w * 0.5 - 0.1, 0.9, z + e * (d * 0.5 - 0.06)), 0.02, 0.02, 6)
		for k in 3:
			var px := x - w * 0.5 + 0.1 + float(k) * (w - 0.2) * 0.5
			s.cbox("steel", Vector3(px, 0.08, z + e * (d * 0.5 - 0.15)), Vector3(0.18, 0.05, 0.06), 0.01)
	s.cyl("fabric_wine", Vector3(x + w * 0.5 - 0.06, 1.0, z - 0.6), Vector3(x + w * 0.5 - 0.04, 1.0, z - 0.6), 0.28, 0.28, 14)
	s.cyl("sheet", Vector3(x + w * 0.5 - 0.065, 1.0, z - 0.6), Vector3(x + w * 0.5 - 0.035, 1.0, z - 0.6), 0.16, 0.16, 14)
	# a coil of rope
	for k in 3:
		s.cyl("fabric_sand", Vector3(x - 0.5, 0.02 + float(k) * 0.035, z + 0.9), Vector3(x - 0.5, 0.05 + float(k) * 0.035, z + 0.9), 0.22 - float(k) * 0.03, 0.22 - float(k) * 0.03, 12)


# --- every home: lights, windows, little things --------------------------------------

static func _room_at(c: Dictionary, p: Vector3) -> Dictionary:
	for room in c["rooms"]:
		if room.get("open", false) or room.get("platform", false):
			continue
		if absf(p.x - float(room["x"])) < float(room["w"]) * 0.5 and absf(p.z - float(room["z"])) < float(room["d"]) * 0.5 \
				and p.y >= float(room["y"]) - 0.05 and p.y <= float(room["y"]) + float(room["h"]) + 0.05:
			return room
	for room in c["rooms"]:
		if absf(p.x - float(room["x"])) < float(room["w"]) * 0.5 and absf(p.z - float(room["z"])) < float(room["d"]) * 0.5:
			return room
	return {}


## A fitting at every light the listing names: a pendant from the ceiling over the room, a sconce on a wall.
static func _fittings(c: Dictionary) -> void:
	var s: Shapes = c["s"]
	s.xf = Transform3D.IDENTITY
	var style := str(c["style"])
	var n := 0
	for L in c["home"]["spec"].get("lights", []):
		var p: Vector3 = L["at"]
		var room := _room_at(c, p)
		if room.is_empty():
			continue
		var open: bool = room.get("open", false) or room.get("platform", false)
		var ceil := float(room["y"]) + float(room["h"])
		var col: Color = L["col"]
		var glow := "glow_warm" if col.r > 0.8 and col.g > 0.6 else "glow_white"
		# a wall close by: a sconce on it
		var wall := _near_wall(room, p)
		if not wall.is_empty() and ceil - p.y > 0.7 and not open:
			var fr := _frame(c, c["rooms"].find(room), str(wall["side"]))
			var local: Vector3 = (fr["xf"] as Transform3D).affine_inverse() * Vector3(p.x, p.y, p.z)
			s.xf = fr["xf"]
			var y := clampf(local.y, 1.4, ceil - float(room["y"]) - 0.35)
			if style == "deco":
				s.cbox("bronze", Vector3(local.x, y, 0.015), Vector3(0.14, 0.3, 0.03), 0.004)
				for k in 3:
					s.cbox("smoked" if k != 1 else glow, Vector3(local.x, y - 0.06 + float(k) * 0.08, 0.06), Vector3(0.22 - float(k) * 0.05, 0.06, 0.08), 0.008)
				s.cbox("brass", Vector3(local.x, y + 0.17, 0.05), Vector3(0.24, 0.012, 0.09), 0.0)
			else:
				s.cbox("steel", Vector3(local.x, y, 0.012), Vector3(0.1, 0.14, 0.024), 0.004)
				s.cyl("steel", Vector3(local.x, y, 0.02), Vector3(local.x, y + 0.04, 0.16), 0.008, 0.008, 6)
				s.cyl("enamel" if style != "works" else "steel", Vector3(local.x, y + 0.08, 0.18), Vector3(local.x, y - 0.06, 0.2), 0.04, 0.09, 12, 0)
				s.cyl(glow, Vector3(local.x, y - 0.02, 0.2), Vector3(local.x, y - 0.05, 0.2), 0.03, 0.035, 8)
			s.xf = Transform3D.IDENTITY
			n += 1
			continue
		if open and room.get("open", false):
			# a post lamp on a balcony
			s.cyl("steel", Vector3(p.x, float(room["y"]), p.z), Vector3(p.x, float(room["y"]) + 1.0, p.z), 0.03, 0.025, 8)
			s.cyl(glow, Vector3(p.x, float(room["y"]) + 1.0, p.z), Vector3(p.x, float(room["y"]) + 1.18, p.z), 0.07, 0.07, 10)
			s.cyl("steel", Vector3(p.x, float(room["y"]) + 1.18, p.z), Vector3(p.x, float(room["y"]) + 1.22, p.z), 0.1, 0.03, 10)
			c["home"]["blocked"].append({"x": p.x, "z": p.z, "w": 0.3, "d": 0.3, "y": float(room["y"]), "h": 1.3, "fit": true})
			continue
		if room.get("platform", false):
			# the platform's own room has no ceiling: hang it from the main room's
			for r in c["rooms"]:
				if not r.get("platform", false) and absf(p.x - float(r["x"])) < float(r["w"]) * 0.5 and absf(p.z - float(r["z"])) < float(r["d"]) * 0.5:
					ceil = float(r["y"]) + float(r["h"])
		var drop := clampf(ceil - p.y - 0.15, 0.25, 1.3)
		var top := Vector3(p.x, ceil, p.z)
		var at := top - Vector3(0, drop, 0)
		s.cyl("steel", top - Vector3(0, 0.03, 0), top, 0.06, 0.06, 10)
		s.cyl("rubber", top, at + Vector3(0, 0.1, 0), 0.005, 0.005, 4, 0)
		match style:
			"deco":
				for k in 3:
					var rr := 0.26 - float(k) * 0.07
					s.cyl("smoked" if k != 1 else "bronze", at + Vector3(0, float(k) * 0.07, 0), at + Vector3(0, float(k) * 0.07 + 0.06, 0), rr, rr - 0.02, 16, 1)
					s.cyl("brass", at + Vector3(0, float(k) * 0.07 + 0.06, 0), at + Vector3(0, float(k) * 0.07 + 0.07, 0), rr - 0.015, rr - 0.025, 16, 0)
				s.cyl(glow, at - Vector3(0, 0.02, 0), at, 0.2, 0.22, 16)
				s.cyl("brass", at + Vector3(0, 0.21, 0), at + Vector3(0, 0.27, 0), 0.03, 0.02, 8)
			"works", "ruin":
				# a cage lamp, or a bare bulb in the squat
				s.cyl("steel", at + Vector3(0, 0.1, 0), at + Vector3(0, 0.06, 0), 0.04, 0.05, 8)
				s.cyl(glow, at + Vector3(0, 0.06, 0), at - Vector3(0, 0.06, 0), 0.04, 0.035, 8)
				if style == "works":
					for k in 6:
						var ang := TAU * float(k) / 6.0
						s.cyl("dark", at + Vector3(cos(ang) * 0.05, 0.06, sin(ang) * 0.05), at + Vector3(cos(ang) * 0.09, -0.08, sin(ang) * 0.09), 0.004, 0.004, 4, 0)
					s.cyl("steel", at + Vector3(0, 0.05, 0), at + Vector3(0, -0.02, 0), 0.06, 0.24, 14, 0)
			"boat":
				s.cyl("brass", at + Vector3(0, 0.1, 0), at - Vector3(0, 0.12, 0), 0.07, 0.07, 10, 2)
				s.cyl("glass" if n % 2 == 0 else glow, at + Vector3(0, 0.06, 0), at - Vector3(0, 0.08, 0), 0.06, 0.06, 10)
				for k in 4:
					var ang := TAU * float(k) / 4.0
					s.cyl("brass", at + Vector3(cos(ang) * 0.065, 0.08, sin(ang) * 0.065), at + Vector3(cos(ang) * 0.065, -0.1, sin(ang) * 0.065), 0.006, 0.006, 4, 0)
			_:
				if (n + _h(p.x, p.z)) % 2 == 0:
					# a paper lantern
					var lr := 0.17 if float(room["h"]) > 2.4 else 0.11
					s.cyl("paper", at + Vector3(0, lr * 0.7, 0), at - Vector3(0, lr * 0.7, 0), lr, lr, 12)
					for k in 3:
						s.cyl("dark", at + Vector3(0, -lr * 0.6 + float(k) * lr * 0.6, 0), at + Vector3(0, -lr * 0.6 + 0.005 + float(k) * lr * 0.6, 0), lr + 0.005, lr + 0.005, 12, 0)
					s.cyl(glow, at - Vector3(0, 0.125, 0), at - Vector3(0, 0.13, 0), 0.08, 0.08, 10)
				else:
					# an enamel cone shade
					s.cyl("enamel", at + Vector3(0, 0.1, 0), at - Vector3(0, 0.06, 0), 0.05, 0.2, 14, 0)
					s.cyl("dark", at - Vector3(0, 0.055, 0), at - Vector3(0, 0.06, 0), 0.19, 0.2, 14, 0)
					s.cyl(glow, at - Vector3(0, 0.02, 0), at - Vector3(0, 0.05, 0), 0.05, 0.05, 8)
		n += 1


static func _near_wall(room: Dictionary, p: Vector3) -> Dictionary:
	var best := {}
	var best_d := 0.55
	var hx := float(room["w"]) * 0.5
	var hz := float(room["d"]) * 0.5
	var dx := p.x - float(room["x"])
	var dz := p.z - float(room["z"])
	var cand := {"w": dx + hx, "e": hx - dx, "n": dz + hz, "s": hz - dz}
	for side in cand:
		if float(cand[side]) < best_d:
			best_d = float(cand[side])
			best = {"side": side}
	return best


## Window dressing: a casing on the wall round each window and, by style, curtains, drapes under a pelmet,
## or a roller-blind box.
static func _windows(c: Dictionary) -> void:
	var s: Shapes = c["s"]
	var style := str(c["style"])
	for win in c["home"]["spec"].get("windows", []):
		var ri := int(win["room"])
		var room: Dictionary = c["rooms"][ri]
		var fr := _frame(c, ri, str(win["side"]))
		s.xf = fr["xf"]
		var u := _u(fr, float(win["along"]))
		var ww := float(win["w"])
		var y0 := float(win["y"])
		var y1 := y0 + float(win["h"])
		var rh := float(room["h"])
		var deco := style == "deco"
		var case_key := "wood_dark" if deco else ("steel" if style == "works" or style == "grow" else ("wood" if style == "boat" else "enamel"))
		# the casing: architrave round the opening
		s.frame(case_key, Vector3(u, (y0 + y1) * 0.5, 0.012), ww + 0.16, y1 - y0 + 0.16, 0.08, 0.024, 0.006)
		if deco:
			s.frame("brass", Vector3(u, (y0 + y1) * 0.5, 0.026), ww + 0.08, y1 - y0 + 0.08, 0.012, 0.006, 0.0)
		if style == "ruin" or style == "grow" or ww < 0.7 and style != "deco" or y0 > 1.6:
			if style == "ruin":
				# boards nailed over half of it
				for k in 2:
					s.cbox("wood", Vector3(u + ww * 0.15, y0 + float(win["h"]) * (0.3 + float(k) * 0.4), 0.03), Vector3(ww * 0.9, 0.09, 0.02), 0.004)
			continue
		var top := minf(y1 + 0.18, rh - 0.06)
		if deco:
			# a stepped pelmet, drapes to the floor tied back
			s.cbox("lacquer", Vector3(u, top, 0.1), Vector3(ww + 0.7, 0.18, 0.2), 0.01)
			s.cbox("lacquer", Vector3(u, top - 0.11, 0.08), Vector3(ww + 0.5, 0.05, 0.16), 0.008)
			s.cbox("brass", Vector3(u, top - 0.04, 0.202), Vector3(ww + 0.7, 0.014, 0.008), 0.0)
			for e: float in [-1.0, 1.0]:
				var cx := u + e * (ww * 0.5 + 0.17)
				var fold := 4
				for k in fold:
					s.cbox("fabric_wine" if c["id"] == "villa" else "fabric_ink", Vector3(cx + e * (float(k) - 1.5) * 0.06, (top - 0.1) * 0.5, 0.1 + float(k % 2) * 0.025), Vector3(0.08, top - 0.12, 0.05), 0.02, true)
				s.cyl("brass", Vector3(cx - 0.14, 1.0, 0.14), Vector3(cx + 0.14, 1.0, 0.14), 0.012, 0.012, 6)
		elif style == "neo" and _h(u, float(ri)) % 3 == 0:
			# a roller blind box, half down
			s.cbox("enamel", Vector3(u, top, 0.06), Vector3(ww + 0.12, 0.09, 0.1), 0.012)
			s.cbox("paper", Vector3(u, top - 0.05 - (y1 - y0) * 0.22, 0.09), Vector3(ww, (y1 - y0) * 0.44, 0.006), 0.0)
			s.cbox("dark", Vector3(u, top - 0.05 - (y1 - y0) * 0.44, 0.09), Vector3(ww + 0.02, 0.02, 0.014), 0.0)
		else:
			# a rail and two gathered curtains, pushed aside
			s.cyl("steel" if style != "boat" else "brass", Vector3(u - ww * 0.5 - 0.4, top, 0.1), Vector3(u + ww * 0.5 + 0.4, top, 0.1), 0.012, 0.012, 6)
			var cloth := "fabric_sand" if style != "neo" else ("sheet" if _h(u, 1.0) % 2 == 0 else "fabric_teal")
			var bottom := maxf(y0 - 0.15, 0.05) if style == "neo" else 0.05
			for e: float in [-1.0, 1.0]:
				var cx := u + e * (ww * 0.5 + 0.14)
				for k in 3:
					s.cbox(cloth, Vector3(cx + e * (float(k) - 1.0) * 0.07, (top + bottom) * 0.5 - 0.02, 0.1 + float(k % 2) * 0.02), Vector3(0.09, top - bottom - 0.04, 0.04), 0.015, true)
	s.xf = Transform3D.IDENTITY


## Little things in every home: a genkan inside the door (neo), a switch plate, sockets, a ceiling vent and alarm.
static func _details(c: Dictionary) -> void:
	var s: Shapes = c["s"]
	var spec: Dictionary = c["home"]["spec"]
	var entry: Dictionary = spec.get("entry", {})
	var style := str(c["style"])
	if not entry.is_empty():
		var fr := _frame(c, int(entry["room"]), str(entry["side"]))
		s.xf = fr["xf"]
		var u := _u(fr, float(entry.get("along", 0.0)))
		if style != "deco" and style != "ruin":
			# a genkan: a tiled square a step lower in look, an edge strip, slippers
			s.uv_metres = 0.4
			s.cbox("tile_dark", Vector3(u, 0.004, 0.45), Vector3(1.1, 0.008, 0.86), 0.0)
			s.uv_metres = 0.0
			s.cbox("wood_dark", Vector3(u, 0.012, 0.9), Vector3(1.14, 0.024, 0.06), 0.004)
			for e: float in [-1.0, 1.0]:
				s.cbox("fabric_ink" if style != "boat" else "fabric_sand", Vector3(u + 0.35 + e * 0.06, 0.02, 0.98), Vector3(0.09, 0.025, 0.24), 0.01, true)
		elif style == "deco":
			# an inlaid mat of dark marble with a brass edge
			s.cbox("marble_dark", Vector3(u, 0.004, 0.55), Vector3(1.3, 0.008, 1.0), 0.0)
			s.frame_flat("brass", Vector3(u, 0.009, 0.55), 1.3, 1.0, 0.02, 0.004)
		# switch plate and intercom beside the door, sockets low along the wall
		var sx := u - 0.85
		s.cbox("enamel" if style != "deco" else "brass", Vector3(sx, 1.15, 0.006), Vector3(0.09, 0.12, 0.012), 0.002)
		s.cbox("dark", Vector3(sx, 1.15, 0.013), Vector3(0.03, 0.05, 0.004), 0.0)
		if style == "neo" or style == "works":
			s.cbox("enamel", Vector3(sx, 1.42, 0.012), Vector3(0.12, 0.2, 0.024), 0.004)
			s.cbox("smoked", Vector3(sx, 1.46, 0.025), Vector3(0.08, 0.06, 0.004), 0.0)
			s.cbox("glow_green", Vector3(sx + 0.04, 1.36, 0.025), Vector3(0.008, 0.008, 0.003), 0.0)
	s.xf = Transform3D.IDENTITY
	for ri in c["rooms"].size():
		var room: Dictionary = c["rooms"][ri]
		if room.get("open", false) or room.get("platform", false):
			continue
		var top := float(room["y"]) + float(room["h"])
		var x := float(room["x"]) + float(room["w"]) * 0.22
		var z := float(room["z"]) - float(room["d"]) * 0.22
		if style != "ruin":
			# a ceiling vent and a smoke alarm
			s.cbox("enamel", Vector3(x, top - 0.01, z), Vector3(0.34, 0.02, 0.34), 0.004)
			for k in 5:
				s.cbox("dark", Vector3(x, top - 0.021, z - 0.12 + float(k) * 0.06), Vector3(0.28, 0.004, 0.02), 0.0)
			s.cyl("enamel", Vector3(float(room["x"]) - 0.4, top, float(room["z"]) + 0.3), Vector3(float(room["x"]) - 0.4, top - 0.04, float(room["z"]) + 0.3), 0.06, 0.055, 10)
			s.cbox("glow_red", Vector3(float(room["x"]) - 0.4 + 0.03, top - 0.042, float(room["z"]) + 0.3), Vector3(0.008, 0.004, 0.008), 0.0)
		# sockets on two walls
		for side in ["n", "e"]:
			var fr := _frame(c, ri, side)
			s.xf = fr["xf"]
			var u := float(fr["len"]) * 0.3 - float(fr["len"]) * 0.5
			s.cbox("enamel" if style != "deco" else "brass", Vector3(u, 0.3, 0.006), Vector3(0.14, 0.08, 0.012), 0.002)
			s.cbox("dark", Vector3(u - 0.03, 0.3, 0.013), Vector3(0.02, 0.03, 0.003), 0.0)
			s.cbox("dark", Vector3(u + 0.03, 0.3, 0.013), Vector3(0.02, 0.03, 0.003), 0.0)
		s.xf = Transform3D.IDENTITY


## The rich homes' main rooms: a stepped cornice with a brass line, a coffered ceiling where it is big enough,
## fluted pilasters in the corners, and panelling to dado height with a brass rail.
static func _deco_room(c: Dictionary) -> void:
	var s: Shapes = c["s"]
	for ri in c["rooms"].size():
		var room: Dictionary = c["rooms"][ri]
		if room.get("open", false) or room.get("platform", false):
			continue
		var h := float(room["h"])
		var main: bool = ri == 0
		for side in ["n", "s", "e", "w"]:
			var fr := _frame(c, ri, side)
			s.xf = fr["xf"]
			var L := float(fr["len"])
			# cornice: three steps
			for k in 3:
				s.cbox("plaster_deco", Vector3(0, h - 0.04 - float(k) * 0.05, 0.02 + float(k) * 0.025), Vector3(L, 0.05, 0.04 + float(k) * 0.05), 0.006)
			s.cbox("brass", Vector3(0, h - 0.17, 0.012), Vector3(L, 0.012, 0.024), 0.0)
			if not main:
				continue
			# panelling to dado height, wall by wall, broken at doors and low windows by the holes it finds
			var panels := int(L / 1.1)
			for k in panels:
				var px := -L * 0.5 + L * (float(k) + 0.5) / float(panels)
				if _wall_open(c, ri, side, px * float(fr["sign"]), 0.4, 1.0):
					continue
				s.frame("wood_dark", Vector3(px, 0.55, 0.012), L / float(panels) - 0.14, 0.7, 0.05, 0.02, 0.004)
			s.cbox("wood_dark", Vector3(0, 0.98, 0.02), Vector3(L, 0.05, 0.04), 0.006)
			s.cbox("brass", Vector3(0, 1.005, 0.035), Vector3(L, 0.008, 0.012), 0.0)
			# corner pilasters
			for e: float in [-1.0, 1.0]:
				var px := e * (L * 0.5 - 0.17)
				if _wall_open(c, ri, side, px * float(fr["sign"]), 0.2, 2.2):
					continue
				s.cbox("plaster_deco", Vector3(px, h * 0.5, 0.03), Vector3(0.28, h - 0.3, 0.06), 0.008)
				for f in 4:
					s.cyl("bronze", Vector3(px - 0.09 + float(f) * 0.06, 0.35, 0.058), Vector3(px - 0.09 + float(f) * 0.06, h - 0.45, 0.058), 0.012, 0.012, 4, 0)
				for k in 3:
					s.cbox("bronze", Vector3(px, h - 0.24 - float(k) * 0.05, 0.035 + float(k) * 0.01), Vector3(0.34 - float(k) * 0.03, 0.04, 0.07 + float(k) * 0.02), 0.004)
				s.cbox("bronze", Vector3(px, 0.1, 0.04), Vector3(0.34, 0.2, 0.08), 0.006)
		s.xf = Transform3D.IDENTITY
		if main and float(room["w"]) * float(room["d"]) > 30.0:
			# coffers: shallow beams on a grid, a brass line under each
			var top := float(room["y"]) + h
			var nx := int(float(room["w"]) / 2.2)
			var nz := int(float(room["d"]) / 2.2)
			for k in range(1, nx):
				var x := float(room["x"]) - float(room["w"]) * 0.5 + float(room["w"]) * float(k) / float(nx)
				s.cbox("plaster_deco", Vector3(x, top - 0.07, float(room["z"])), Vector3(0.22, 0.14, float(room["d"]) - 0.2), 0.01)
				s.cbox("brass", Vector3(x, top - 0.142, float(room["z"])), Vector3(0.03, 0.006, float(room["d"]) - 0.24), 0.0)
			for k in range(1, nz):
				var z := float(room["z"]) - float(room["d"]) * 0.5 + float(room["d"]) * float(k) / float(nz)
				s.cbox("plaster_deco", Vector3(float(room["x"]), top - 0.07, z), Vector3(float(room["w"]) - 0.2, 0.14, 0.22), 0.01)
				s.cbox("brass", Vector3(float(room["x"]), top - 0.142, z), Vector3(float(room["w"]) - 0.24, 0.006, 0.03), 0.0)


## True where a wall has a doorway, the entry or a window low enough to cut panelling at `along` (listing convention).
static func _wall_open(c: Dictionary, ri: int, side: String, along: float, half: float, below: float) -> bool:
	var spec: Dictionary = c["home"]["spec"]
	for win in spec.get("windows", []):
		if int(win["room"]) == ri and str(win["side"]) == side and float(win["y"]) < below \
				and absf(along - float(win["along"])) < float(win["w"]) * 0.5 + half:
			return true
	var entry: Dictionary = spec.get("entry", {})
	if int(entry.get("room", -1)) == ri and str(entry.get("side", "")) == side and absf(along - float(entry.get("along", 0.0))) < 0.7 + half:
		return true
	# a doorway to a neighbouring room
	var room: Dictionary = c["rooms"][ri]
	for j in c["rooms"].size():
		if j == ri:
			continue
		var o: Dictionary = c["rooms"][j]
		if absf(float(o["y"]) - float(room["y"])) > 0.45:
			continue
		var touch := false
		var lo := 0.0
		var hi := 0.0
		match side:
			"n":
				touch = absf((float(room["z"]) - float(room["d"]) * 0.5) - (float(o["z"]) + float(o["d"]) * 0.5)) < 0.08
				lo = maxf(float(room["x"]) - float(room["w"]) * 0.5, float(o["x"]) - float(o["w"]) * 0.5) - float(room["x"])
				hi = minf(float(room["x"]) + float(room["w"]) * 0.5, float(o["x"]) + float(o["w"]) * 0.5) - float(room["x"])
			"s":
				touch = absf((float(room["z"]) + float(room["d"]) * 0.5) - (float(o["z"]) - float(o["d"]) * 0.5)) < 0.08
				lo = maxf(float(room["x"]) - float(room["w"]) * 0.5, float(o["x"]) - float(o["w"]) * 0.5) - float(room["x"])
				hi = minf(float(room["x"]) + float(room["w"]) * 0.5, float(o["x"]) + float(o["w"]) * 0.5) - float(room["x"])
			"e":
				touch = absf((float(room["x"]) + float(room["w"]) * 0.5) - (float(o["x"]) - float(o["w"]) * 0.5)) < 0.08
				lo = maxf(float(room["z"]) - float(room["d"]) * 0.5, float(o["z"]) - float(o["d"]) * 0.5) - float(room["z"])
				hi = minf(float(room["z"]) + float(room["d"]) * 0.5, float(o["z"]) + float(o["d"]) * 0.5) - float(room["z"])
			_:
				touch = absf((float(room["x"]) - float(room["w"]) * 0.5) - (float(o["x"]) + float(o["w"]) * 0.5)) < 0.08
				lo = maxf(float(room["z"]) - float(room["d"]) * 0.5, float(o["z"]) - float(o["d"]) * 0.5) - float(room["z"])
				hi = minf(float(room["z"]) + float(room["d"]) * 0.5, float(o["z"]) + float(o["d"]) * 0.5) - float(room["z"])
		if touch and hi - lo > 0.8 and along + half > lo and along - half < hi:
			return true
	return false


## Mezzanines: joists and an edge beam under the deck, and a post under each open corner, so a platform reads as
## built rather than floating.
static func _platforms(c: Dictionary) -> void:
	var s: Shapes = c["s"]
	s.xf = Transform3D.IDENTITY
	var works: bool = c["style"] == "works"
	var beam := "steel" if works else ("lacquer" if _deco(c) else "wood_dark")
	for room in c["rooms"]:
		if not room.get("platform", false):
			continue
		var y := float(room["y"]) - 0.16
		var x0 := float(room["x"]) - float(room["w"]) * 0.5
		var x1 := float(room["x"]) + float(room["w"]) * 0.5
		var z0 := float(room["z"]) - float(room["d"]) * 0.5
		var z1 := float(room["z"]) + float(room["d"]) * 0.5
		var along_x := float(room["w"]) < float(room["d"])
		var span := float(room["w"]) if along_x else float(room["d"])
		var n := int(span / 0.6)
		for k in range(1, n):
			var t := float(k) / float(n)
			if along_x:
				s.cbox(beam, Vector3(lerpf(x0, x1, t), y - 0.11, float(room["z"])), Vector3(0.07, 0.22, float(room["d"]) - 0.1), 0.006)
			else:
				s.cbox(beam, Vector3(float(room["x"]), y - 0.11, lerpf(z0, z1, t)), Vector3(float(room["w"]) - 0.1, 0.22, 0.07), 0.006)
		var rails := str(room.get("rails", ""))
		for side in ["n", "s", "e", "w"]:
			if not rails.contains(side):
				continue
			var p := Vector3(float(room["x"]), y - 0.15, z0 + 0.06 if side == "n" else z1 - 0.06) if side in ["n", "s"] else Vector3(x0 + 0.06 if side == "w" else x1 - 0.06, y - 0.15, float(room["z"]))
			var sz := Vector3(float(room["w"]), 0.3, 0.12) if side in ["n", "s"] else Vector3(0.12, 0.3, float(room["d"]))
			s.cbox(beam, p, sz, 0.01)
			if works:
				s.cbox("steel", p + Vector3(0, -0.15, 0), sz * Vector3(1, 0, 1) + Vector3(0, 0.02, 0) + (Vector3(0, 0, 0.08) if side in ["n", "s"] else Vector3(0.08, 0, 0)), 0.0)
		# posts under the open corners (a corner by a wall of the main room needs none)
		var floor_y := 0.0
		for r in c["rooms"]:
			if not r.get("platform", false) and float(r["x"]) - float(r["w"]) * 0.5 <= x0 + 0.01 and float(r["x"]) + float(r["w"]) * 0.5 >= x1 - 0.01:
				floor_y = float(r["y"])
		for cx in [x0 + 0.1, x1 - 0.1]:
			for cz in [z0 + 0.1, z1 - 0.1]:
				var wall := false
				for r in c["rooms"]:
					if r.get("platform", false):
						continue
					var rx0 := float(r["x"]) - float(r["w"]) * 0.5
					var rx1 := float(r["x"]) + float(r["w"]) * 0.5
					var rz0 := float(r["z"]) - float(r["d"]) * 0.5
					var rz1 := float(r["z"]) + float(r["d"]) * 0.5
					if absf(float(cx) - rx0) < 0.35 or absf(float(cx) - rx1) < 0.35 or absf(float(cz) - rz0) < 0.35 or absf(float(cz) - rz1) < 0.35:
						wall = true
				if wall:
					continue
				var p := Vector3(float(cx), 0, float(cz))
				s.cbox(beam, Vector3(p.x, (floor_y + y) * 0.5, p.z), Vector3(0.14, y - floor_y, 0.14), 0.012)
				c["home"]["blocked"].append({"x": p.x, "z": p.z, "w": 0.3, "d": 0.3, "y": floor_y, "h": y - floor_y, "fit": true})
				_solid(c, Transform3D.IDENTITY, Vector3(p.x, (floor_y + y) * 0.5, p.z), Vector3(0.14, y - floor_y, 0.14))
