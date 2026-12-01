extends Node3D
## SGT. IMOGEN PIKE's flat on Kiln's Midline (GAMEPLAY.md: a beat cop, secretly bent: takes Clinker money and skims
## Roan's runs). A street door in the deck storey of a Midline building on block BLOCK (the west end, toward the Sump
## helix and its lift), on the face that fronts the deck street, in one of the building's own shopfront bays (worked
## out from kiln_deck_build.gd's record and its bay rule, so the door covers exactly one bay); it leads (a teleport, as
## homes.gd `enter` / `leave`) to the flat, built at Sites.interior_origin(SLOT) far outside the island with its own
## light list. A tidy-but-tired one-bedroom: a hall (uniform jacket, duty belt, boots), a living room (sofa, TV, a gun
## safe, commendations, a window on a painted Midline view behind half-drawn blinds), a kitchenette (takeaway cartons,
## a coffee machine), a bedroom (bed, wardrobe, dresser) and a bathroom door. And the tells: a shoebox of cash under the
## bed, a burner in the dresser drawer, a ledger of payments in code among the precinct binders, a photo of Roan's boat
## with notes pinned over the dresser. Reading one sets Game.social["story"]["pike_clue_<cash|phone|ledger|roan>"];
## all four set "pike_bent_known".
## No random numbers (hashes only). Meshes are batched per material (pike_kit.gd), one collision body for the flat.

const Sites := preload("res://scripts/story/sites.gd")
const Plan := preload("res://scripts/expansion/plan.gd")
const KilnDecks := preload("res://scripts/expansion/kiln_decks.gd")
const Kit := preload("res://scripts/story/pike_kit.gd")
const Doors := preload("res://scripts/doors.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")

const KEEP := []                       # nothing on the ground: the door is in a deck building's own wall
const SLOT := 6
const BLOCK := Rect2(-136.0, 8.0, 32.0, 32.0)   # Midline block (-3, 0) in Kiln's local (u, v)
const TARGET_U := -112.0               # the bay nearest this along the face, clear of the street lamp at u = -120
const H := 2.7                         # ceiling
const T := 0.15                        # wall thickness
const FLAT_TRIM := Color(0.55, 0.82, 0.9)   # the Midline's cold cyan, on the door's lit bar
const CLUES := ["cash", "phone", "ledger", "roan"]

var w
var spots := {}
var origin := Vector3.ZERO
var door_ok := false
var outside := Vector3.ZERO           # where the player stands outside the street door
var outside_yaw := 0.0
var inside := Vector3.ZERO
var inside_yaw := 0.0
var shell: StaticBody3D
var mats := {}                         # key -> ShaderMaterial (inside)
var out_mats := {}
var light_pos := PackedVector3Array()
var light_col := PackedVector3Array()
var light_base: Array = []             # [local pos, Color, strength, group]
var lights_on := true
var tv_on := false
var seated := false
var _say_queue: Array = []
var _say_t := 0.0
var _coffee_at := -1000.0
var _clock := 0.0
var entered := false


# --- the interface (sites.gd) ----------------------------------------------------------------

func build(world) -> void:
	w = world
	origin = Sites.interior_origin(SLOT)
	_interior()
	_street_door()
	set_process(true)


func light(_world) -> void:
	# The street door's pieces take the lights nearest them in 3D, as the decks' batches do.
	if out_mats.is_empty() or w.island == null:
		return
	var at: Vector3 = outside
	var found: Array = []
	var pos: Array = w.island.lights_pos
	var col: Array = w.island.lights_col
	for i in pos.size():
		var d: Vector3 = pos[i] - at
		d.y *= 2.0
		var dist := d.length()
		if dist < 40.0:
			found.append([dist, pos[i], col[i]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	p.resize(96)
	c.resize(96)
	var n := mini(found.size(), 24)
	for i in n:
		p[i] = found[i][1]
		c[i] = found[i][2]
	for key in out_mats:
		var m: ShaderMaterial = out_mats[key]
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		m.set_shader_parameter("light_count", n)


## Inside the flat (sites.gd `covers`, world.gd `indoors`): no rain, the home music, guns stay away.
func covers(p: Vector3) -> bool:
	var q := p - origin
	return q.x > -0.4 and q.x < 9.4 and q.z > -0.4 and q.z < 7.4 and q.y > -0.6 and q.y < H + 0.5


func is_inside() -> bool:
	return w != null and w.player != null and covers(w.player.global_position)


# --- materials ---------------------------------------------------------------------------------

## [texture source, tint, emission, tile metres]; "itex:<name>" is interior_tex.gd's (housing's) texture of that
## name, "kit:<name>" pike_kit.gd's, "doors" a door leaf.
func _spec(key: String) -> Array:
	match key:
		"wall": return ["itex:plaster", Color(0.74, 0.76, 0.76), 0.0, 3.0]
		"wall_bed": return ["itex:plaster", Color(0.66, 0.66, 0.64), 0.0, 3.0]
		"ceil": return ["itex:plaster", Color(0.82, 0.82, 0.8), 0.0, 3.0]
		"floor": return ["itex:wood_floor", Color(0.82, 0.8, 0.78), 0.0, 2.4]
		"tile": return ["itex:tile", Color(0.8, 0.82, 0.82), 0.0, 1.2]
		"skirt", "wood_dark": return ["itex:wood_dark", Color.WHITE, 0.0, 1.0]
		"wood": return ["itex:wood", Color(0.9, 0.86, 0.82), 0.0, 1.0]
		"metal": return ["itex:metal", Color.WHITE, 0.0, 1.0]
		"steel": return ["itex:metal", Color(0.5, 0.52, 0.55), 0.0, 1.0]
		"safe": return ["itex:metal", Color(0.30, 0.33, 0.31), 0.0, 1.0]
		"sofa": return ["itex:fabric_sand", Color(0.55, 0.42, 0.36), 0.0, 0.8]
		"cloth": return ["itex:fabric_ink", Color.WHITE, 0.0, 0.8]
		"blanket": return ["itex:fabric_olive", Color(0.8, 0.8, 0.8), 0.0, 0.6]
		"sheet": return ["itex:sheet", Color(0.86, 0.86, 0.84), 0.0, 0.8]
		"shade": return ["itex:fabric_sand", Color(0.95, 0.9, 0.8), 0.0, 0.5]
		"cabinet": return ["itex:cabinet", Color(0.8, 0.8, 0.78), 0.0, 0.9]
		"worktop": return ["itex:stone", Color(0.5, 0.5, 0.5), 0.0, 1.2]
		"appliance": return ["itex:plastic", Color(0.78, 0.78, 0.76), 0.0, 1.0]
		"plastic": return ["itex:plastic", Color(0.3, 0.3, 0.32), 0.0, 0.5]
		"dark": return ["itex:dark", Color.WHITE, 0.0, 1.0]
		"rubber": return ["itex:dark", Color(0.5, 0.5, 0.5), 0.0, 0.5]
		"glass": return ["itex:glass", Color(0.5, 0.58, 0.6), 0.0, 0.5]
		"glow_warm": return ["white", Color(1.0, 0.82, 0.6), 1.0, 1.0]
		"glow_cool": return ["white", Color(0.85, 0.94, 1.0), 1.0, 1.0]
		"glow_cyan": return ["white", Color(0.45, 0.85, 0.95), 1.0, 1.0]
		"glow_red": return ["white", Color(0.9, 0.2, 0.15), 1.0, 1.0]
		"leaf": return ["doors", Color.WHITE, 0.0, 1.0]
		"tv_screen": return ["kit:tv_off", Color.WHITE, 0.0, 1.0]
		"uniform", "cash", "ledger", "photo", "cert", "burner", "carton", "shoebox", "cork", "rug", "binders", \
				"coffee", "paper", "buzzer", "plate_no":
			return ["kit:" + key, Color.WHITE, 0.0, 0.6 if key == "uniform" else 1.0]
		"view_far": return ["itex:backdrop_street", Color(0.8, 0.8, 0.85), 1.0, 1.0]
		"view_tower_a": return ["itex:tower_a", Color.WHITE, 0.0, 24.0]
		"view_tower_b": return ["itex:tower_b", Color.WHITE, 0.0, 24.0]
		"view_road": return ["road", Color(0.7, 0.7, 0.7), 0.0, 6.0]
		"view_slab": return ["itex:concrete", Color(0.32, 0.32, 0.34), 0.0, 6.0]
	return ["itex:plaster", Color.WHITE, 0.0, 1.0]


func _tile(key: String) -> float:
	return float(_spec(key)[3])


func _texture(src: String) -> Texture2D:
	if src.begins_with("itex:"):
		var name := src.substr(5)
		var kinds := {"plaster": ["plaster", Color(0.62, 0.6, 0.58)], "dark": ["plaster", Color(0.16, 0.16, 0.18)],
			"concrete": ["concrete", Color(0.5, 0.5, 0.52)], "metal": ["metal", Color(0.55, 0.58, 0.62)],
			"wood": ["grain", Color(0.5, 0.36, 0.24)], "wood_dark": ["grain", Color(0.32, 0.2, 0.13)],
			"wood_floor": ["planks", Color(0.5, 0.36, 0.24)], "tile": ["tile", Color(0.6, 0.62, 0.64)],
			"stone": ["stone", Color(0.7, 0.68, 0.64)], "plastic": ["plastic", Color(0.75, 0.76, 0.8)],
			"cabinet": ["cabinet", Color(0.26, 0.29, 0.36)], "glass": ["glass", Color(0.55, 0.7, 0.78)],
			"sheet": ["sheet", Color(0.82, 0.82, 0.78)], "fabric_ink": ["fabric", Color(0.12, 0.14, 0.22)],
			"fabric_sand": ["fabric", Color(0.7, 0.62, 0.48)], "fabric_olive": ["fabric", Color(0.32, 0.36, 0.2)],
			"tower_a": ["tower", Color(0.30, 0.31, 0.40)], "tower_b": ["tower", Color(0.40, 0.33, 0.32)],
			"backdrop_street": ["backdrop", Color.WHITE]}
		var k: Array = kinds.get(name, ["plaster", Color(0.6, 0.6, 0.6)])
		return ITex.get_tex(name, k[0], k[1])
	if src.begins_with("kit:"):
		return Kit.tex(src.substr(4))
	if src == "doors":
		return Doors.leaf("flat", FLAT_TRIM)
	if src == "road":
		return w.tex_road
	if src == "white":
		return Doors.white()
	return Doors.steel()


func _mat(key: String) -> ShaderMaterial:
	if mats.has(key):
		return mats[key]
	var s := _spec(key)
	var m := ShaderMaterial.new()
	m.shader = w.SHADER
	m.set_shader_parameter("albedo_tex", _texture(s[0]))
	m.set_shader_parameter("tint", s[1])
	m.set_shader_parameter("emission", s[2])
	m.set_shader_parameter("uv_scale", Vector2.ONE)
	m.set_shader_parameter("fog_color", w.FOG)
	m.set_shader_parameter("fog_start", 30.0)
	m.set_shader_parameter("fog_length", 120.0)
	var view := key.begins_with("view_")
	m.set_shader_parameter("ambient", Vector3(0.42, 0.42, 0.50) if view else Vector3(0.17, 0.16, 0.18))
	m.set_shader_parameter("light_radius", 30.0 if view else 7.5)
	m.set_shader_parameter("light_pos", light_pos)
	m.set_shader_parameter("light_col", light_col)
	m.set_shader_parameter("light_count", light_base.size())
	mats[key] = m
	return m


func _out_mat(key: String) -> ShaderMaterial:
	if out_mats.has(key):
		return out_mats[key]
	var s := _spec(key)
	var m: ShaderMaterial = w.mat(_texture(s[0]), Vector2.ONE, s[1], s[2])
	m.set_shader_parameter("ambient", KilnDecks.AMBIENT[1])
	out_mats[key] = m
	return m


# --- the interior's lights -----------------------------------------------------------------------

## [local position, colour, strength, group]. Groups: "main" (the switch by the door), "tv", "fixed".
func _plan_lights() -> void:
	light_base = [
		[Vector3(2.6, 2.55, 2.2), Color(1.0, 0.8, 0.58), 0.7, "main"],
		[Vector3(4.0, 2.55, 5.8), Color(1.0, 0.8, 0.58), 0.45, "main"],
		[Vector3(0.4, 1.5, 3.0), Color(1.0, 0.7, 0.45), 0.6, "fixed"],
		[Vector3(0.4, 1.45, 5.7), Color(0.85, 0.93, 1.0), 0.55, "fixed"],
		[Vector3(8.7, 0.95, 0.6), Color(1.0, 0.68, 0.4), 0.5, "fixed"],
		[Vector3(2.6, 1.7, 0.4), Color(0.55, 0.82, 0.95), 0.45, "fixed"],
		[Vector3(7.3, 1.7, 0.4), Color(0.55, 0.82, 0.95), 0.32, "fixed"],
		[Vector3(4.55, 1.0, 1.8), Color(0.45, 0.6, 1.0), 0.6, "tv"],
		[Vector3(4.5, -6.0, -8.0), Color(1.0, 0.62, 0.32), 1.4, "view"],
		[Vector3(-3.0, 4.0, -15.0), Color(0.5, 0.85, 0.95), 1.0, "view"],
		[Vector3(12.0, 1.0, -18.0), Color(1.0, 0.62, 0.32), 1.0, "view"],
	]
	light_pos.resize(96)
	light_col.resize(96)
	_push_lights()
	# The steady lights also go in the island's pool, so LIGHTING HIGH lights them per pixel (nothing else is near).
	for L in light_base:
		if L[3] == "fixed" and w.island != null:
			w.island._light(origin + (L[0] as Vector3), L[1], L[2])


func _push_lights() -> void:
	var flick := 0.85 + 0.15 * sin(_clock * 7.0) * sin(_clock * 2.3)
	for i in light_base.size():
		var L: Array = light_base[i]
		var s: float = L[2]
		match L[3]:
			"main": s = s if lights_on else 0.0
			"tv": s = s * flick if tv_on else 0.0
		var c: Color = L[1]
		light_pos[i] = origin + (L[0] as Vector3)
		light_col[i] = Vector3(c.r, c.g, c.b) * s
	for key in mats:
		var m: ShaderMaterial = mats[key]
		m.set_shader_parameter("light_pos", light_pos)
		m.set_shader_parameter("light_col", light_col)
		m.set_shader_parameter("light_count", light_base.size())


# --- building helpers -----------------------------------------------------------------------------

var kit
var okit


func _b(key: String, c: Vector3, s: Vector3, bevel := 0.0, rot := Basis(), solid := false) -> void:
	kit.box(key, c, s, bevel, rot, _tile(key))
	if solid:
		_solid(c, s, rot)


func _solid(c: Vector3, s: Vector3, rot := Basis()) -> void:
	var shape := BoxShape3D.new()
	shape.size = s
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(rot, c)
	shell.add_child(cs)


## A usable thing: a StaticBody3D on layer 2 (the player's ray finds it, his body walks through), or solid.
func _use(parent: Node3D, c: Vector3, s: Vector3, prompt: Callable, action: Callable, tip := "use", solid := false,
		rot := Basis()) -> StaticBody3D:
	var body := StaticBody3D.new()
	if not solid:
		body.collision_layer = 2
		body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = s
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	body.transform = Transform3D(rot, c)
	body.set_meta("tip", tip)
	body.set_meta("prompt", prompt)
	body.set_meta("action", action)
	return body


static func _key() -> String:
	return Game.prompt_key("interact")


## Several lines one after another on the HUD's message line.
func _say(lines: Array) -> void:
	_say_queue = lines.duplicate()
	_say_t = 0.0


func _flag(name: String) -> void:
	var story = Game.social.get("story")
	if typeof(story) != TYPE_DICTIONARY:
		story = {}
		Game.social["story"] = story
	story[name] = true


func _has(name: String) -> bool:
	var story = Game.social.get("story", {})
	return typeof(story) == TYPE_DICTIONARY and bool(story.get(name, false))


func _clue(id: String, lines: Array) -> void:
	var first := not _has("pike_clue_" + id)
	_flag("pike_clue_" + id)
	var out := lines.duplicate()
	if first:
		var all := true
		for c in CLUES:
			all = all and _has("pike_clue_" + c)
		if all and not _has("pike_bent_known"):
			_flag("pike_bent_known")
			out.append("Cash, a burner, a ledger, Roan's boat. Sergeant Pike is bent.")
		Game.save_game()
	_say(out)


# --- the interior -----------------------------------------------------------------------------------

func _interior() -> void:
	var root := Node3D.new()
	root.name = "PikeFlat"
	add_child(root)
	root.position = origin
	shell = StaticBody3D.new()
	shell.name = "PikeShell"
	root.add_child(shell)
	_plan_lights()
	kit = Kit.new(root, _mat)
	_shell_walls()
	_living(root)
	_kitchen(root)
	_hall(root)
	_bedroom(root)
	_view()
	kit.commit()
	inside = origin + Vector3(4.0, 0.05, 6.35)
	inside_yaw = 0.0          # facing north, into the flat
	spots["pike_flat"] = Vector4(origin.x + 1.6, origin.y, origin.z + 3.6, atan2(1.0, -0.4))   # by the sofa, toward the TV
	spots["pike_sofa"] = Vector4(origin.x + 0.62, origin.y + 0.0, origin.z + 1.8, PI / 2.0)    # seated, facing the TV (+x)
	spots["pike_bed"] = Vector4(origin.x + 7.3, origin.y + 0.58, origin.z + 1.85, -PI / 2.0)   # lying, head to the east wall
	spots["pike_kitchen"] = Vector4(origin.x + 0.95, origin.y, origin.z + 6.4, -PI / 2.0)      # at the coffee machine


## Floors, ceiling, walls with their openings, skirting and door casings.
func _shell_walls() -> void:
	_b("floor", Vector3(2.6, -0.05, 2.2), Vector3(5.2, 0.1, 4.4))
	_b("floor", Vector3(7.175, -0.05, 2.2), Vector3(3.65, 0.1, 4.4))
	_b("tile", Vector3(1.3375, -0.05, 5.7), Vector3(2.675, 0.1, 2.6))
	_b("tile", Vector3(3.9375, -0.05, 5.7), Vector3(2.525, 0.1, 2.6))
	_b("tile", Vector3(7.1, -0.05, 5.75), Vector3(3.8, 0.1, 2.5))
	_solid(Vector3(4.5, -0.1, 3.5), Vector3(9.6, 0.2, 7.6))
	_b("ceil", Vector3(4.5, H + 0.05, 3.5), Vector3(9.3, 0.1, 7.3))
	_solid(Vector3(4.5, H + 0.15, 3.5), Vector3(9.6, 0.3, 7.6))
	# [axis ("x": runs along x at z = line), line, from, to, holes [[a, b, y0, y1]], key]
	var walls := [
		["x", 0.0, -T / 2.0, 9.0 + T / 2.0, [[1.0, 4.2, 0.9, 2.25], [6.4, 8.2, 0.9, 2.25]], "wall"],
		["x", 7.0, -T / 2.0, 9.0 + T / 2.0, [[3.55, 4.45, 0.0, 2.1]], "wall"],
		["z", 0.0, 0.0, 7.0, [], "wall"],
		["z", 9.0, 0.0, 7.0, [], "wall_bed"],
		["z", 5.275, 0.0, 4.4, [[2.95, 3.85, 0.0, 2.1]], "wall"],
		["z", 5.275, 4.4, 7.0, [], "wall"],
		["x", 4.475, 5.35, 9.0, [], "wall_bed"],
		["z", 2.675, 4.4, 7.0, [], "wall"],
		["x", 4.4, 2.75, 5.2, [[3.35, 4.55, 0.0, 2.1]], "wall"],
	]
	for wl in walls:
		_wall(wl[0], wl[1], wl[2], wl[3], wl[4], wl[5])


func _wall(axis: String, line: float, a: float, b: float, holes: Array, key: String) -> void:
	var piece := func(p0: float, p1: float, y0: float, y1: float) -> void:
		if p1 - p0 < 0.005 or y1 - y0 < 0.005:
			return
		var mid := (p0 + p1) / 2.0
		var c := Vector3(mid, (y0 + y1) / 2.0, line) if axis == "x" else Vector3(line, (y0 + y1) / 2.0, mid)
		var s := Vector3(p1 - p0, y1 - y0, T) if axis == "x" else Vector3(T, y1 - y0, p1 - p0)
		_b(key, c, s, 0.0, Basis(), true)
	var at := a
	var sorted := holes.duplicate()
	sorted.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for hole in sorted:
		piece.call(at, hole[0], 0.0, H)
		piece.call(hole[0], hole[1], 0.0, hole[2])
		piece.call(hole[0], hole[1], hole[3], H)
		if hole[2] <= 0.01:
			_casing(axis, line, hole[0], hole[1], hole[3])
		at = hole[1]
	piece.call(at, b, 0.0, H)
	# Skirting both sides, except across doorways.
	var spans: Array = []
	at = a
	for hole in sorted:
		if hole[2] <= 0.01:
			spans.append([at, hole[0]])
			at = hole[1]
	spans.append([at, b])
	for sp in spans:
		if sp[1] - sp[0] < 0.05:
			continue
		var mid: float = (sp[0] + sp[1]) / 2.0
		var ln: float = sp[1] - sp[0]
		if axis == "x":
			_b("skirt", Vector3(mid, 0.05, line), Vector3(ln, 0.1, T + 0.03))
		else:
			_b("skirt", Vector3(line, 0.05, mid), Vector3(T + 0.03, 0.1, ln))


## Timber casing round a doorway, both faces.
func _casing(axis: String, line: float, a: float, b: float, top: float) -> void:
	for side in [a - 0.035, b + 0.035]:
		var c := Vector3(side, top / 2.0, line) if axis == "x" else Vector3(line, top / 2.0, side)
		var s := Vector3(0.07, top, T + 0.04) if axis == "x" else Vector3(T + 0.04, top, 0.07)
		_b("wood_dark", c, s, 0.01)
	var mid := (a + b) / 2.0
	var c2 := Vector3(mid, top + 0.035, line) if axis == "x" else Vector3(line, top + 0.035, mid)
	var s2 := Vector3(b - a + 0.14, 0.07, T + 0.04) if axis == "x" else Vector3(T + 0.04, 0.07, b - a + 0.14)
	_b("wood_dark", c2, s2, 0.01)


## A window in the north wall (z = 0) from x0 to x1: steel frame, mullion, sill, venetian blinds part way down.
func _window(x0: float, x1: float, slats_down: float) -> void:
	var y0 := 0.9
	var y1 := 2.25
	var mid := (x0 + x1) / 2.0
	var wd := x1 - x0
	_b("steel", Vector3(mid, y1 - 0.03, 0.0), Vector3(wd, 0.06, 0.2))
	_b("steel", Vector3(mid, y0 + 0.03, 0.0), Vector3(wd, 0.06, 0.2))
	for x in [x0 + 0.03, x1 - 0.03, mid]:
		_b("steel", Vector3(x, (y0 + y1) / 2.0, 0.0), Vector3(0.06, y1 - y0, 0.2))
	_b("steel", Vector3(mid, 1.55, -0.02), Vector3(wd, 0.04, 0.08))
	_b("wood_dark", Vector3(mid, y0 - 0.02, 0.12), Vector3(wd + 0.16, 0.04, 0.2), 0.01)
	# Blinds: a head rail and slats from the top down to `slats_down`, a little tilted.
	_b("appliance", Vector3(mid, y1 - 0.1, 0.13), Vector3(wd - 0.06, 0.06, 0.05))
	var y := y1 - 0.16
	var tilt := Basis(Vector3.RIGHT, 0.35)
	while y > slats_down:
		_b("appliance", Vector3(mid, y, 0.13), Vector3(wd - 0.1, 0.008, 0.045), 0.0, tilt)
		y -= 0.045
	_b("appliance", Vector3(mid, y, 0.13), Vector3(wd - 0.08, 0.02, 0.05))
	_b("rubber", Vector3(x1 - 0.15, (y + y1) / 2.0 - 0.2, 0.16), Vector3(0.006, y1 - y + 0.2, 0.006))


# --- living room ---------------------------------------------------------------------------------

func _living(root: Node3D) -> void:
	_window(1.0, 4.2, 1.62)
	# Rug.
	kit.plate("rug", Vector3(2.2, 0.006, 1.85), 2.3, 1.7, Basis(Vector3.RIGHT, -PI / 2.0))
	# The sofa, its back to the west wall, facing the TV.
	_b("sofa", Vector3(0.55, 0.22, 1.8), Vector3(0.85, 0.3, 2.1), 0.04, Basis(), true)
	_b("sofa", Vector3(0.2, 0.62, 1.8), Vector3(0.24, 0.6, 2.1), 0.07)
	_solid(Vector3(0.2, 0.62, 1.8), Vector3(0.24, 0.6, 2.1))
	for z in [0.82, 2.78]:
		_b("sofa", Vector3(0.52, 0.5, z), Vector3(0.9, 0.36, 0.22), 0.07)
	for z in [1.32, 2.28]:
		_b("sofa", Vector3(0.62, 0.44, z), Vector3(0.7, 0.14, 0.92), 0.05)
		_b("sofa", Vector3(0.38, 0.72, z), Vector3(0.18, 0.44, 0.9), 0.07, Basis(Vector3.FORWARD, -0.12))
	for x in [0.2, 0.88]:
		for z in [0.8, 2.8]:
			_b("rubber", Vector3(x, 0.035, z), Vector3(0.06, 0.07, 0.06))
	_b("blanket", Vector3(0.62, 0.66, 2.75), Vector3(0.75, 0.06, 0.34), 0.03, Basis(Vector3.RIGHT, 0.2))
	_b("cloth", Vector3(0.45, 0.6, 1.0), Vector3(0.14, 0.34, 0.4), 0.06, Basis(Vector3.UP, 0.5) * Basis(Vector3.FORWARD, -0.4))
	var sofa := _use(root, Vector3(0.6, 0.45, 1.8), Vector3(0.95, 0.5, 2.0),
		func() -> String: return "%s: %s" % [_key(), "Stand up" if seated else "Sit on the sofa"],
		func() -> void: _toggle_sit(), "props")
	sofa.set_meta("gesture", "")
	# Side table under the window end of the sofa: an ashtray, a mug.
	_b("wood_dark", Vector3(0.35, 0.5, 0.36), Vector3(0.42, 0.04, 0.42), 0.012)
	_b("wood_dark", Vector3(0.35, 0.25, 0.36), Vector3(0.05, 0.48, 0.05))
	_b("wood_dark", Vector3(0.35, 0.02, 0.36), Vector3(0.3, 0.03, 0.3), 0.01)
	kit.cyl("steel", Vector3(0.3, 0.52, 0.32), 0.07, 0.03, 10, Basis(), 0.3, 0.08)
	for k in 3:
		_b("paper", Vector3(0.28 + 0.02 * k, 0.56, 0.3 + 0.015 * k), Vector3(0.05, 0.012, 0.012), 0.0, Basis(Vector3.UP, 0.7 * k))
	kit.cyl("appliance", Vector3(0.44, 0.52, 0.44), 0.04, 0.1, 10)
	# Floor lamp in the corner by the shelf.
	kit.cyl("steel", Vector3(0.4, 0.0, 3.0), 0.15, 0.03, 12)
	kit.cyl("steel", Vector3(0.4, 0.03, 3.0), 0.014, 1.42, 6)
	kit.cyl("shade", Vector3(0.4, 1.38, 3.0), 0.2, 0.3, 12, Basis(), 0.5, 0.13)
	kit.cyl("glow_warm", Vector3(0.4, 1.4, 3.0), 0.11, 0.03, 10)
	_solid(Vector3(0.4, 0.75, 3.0), Vector3(0.3, 1.5, 0.3))
	# Coffee table: a mug ring, the scanner, a carton, the paper.
	_b("wood", Vector3(2.0, 0.42, 1.8), Vector3(0.62, 0.05, 1.15), 0.015, Basis(), true)
	_b("wood", Vector3(2.0, 0.14, 1.8), Vector3(0.54, 0.03, 1.05), 0.01)
	for x in [1.74, 2.26]:
		for z in [1.28, 2.32]:
			_b("wood", Vector3(x, 0.2, z), Vector3(0.05, 0.4, 0.05), 0.01)
	kit.cyl("appliance", Vector3(1.85, 0.445, 1.45), 0.045, 0.1, 10)
	kit.cyl("dark", Vector3(1.85, 0.53, 1.45), 0.038, 0.012, 10)
	_b("dark", Vector3(2.12, 0.48, 1.62), Vector3(0.16, 0.07, 0.24), 0.015)                  # the scanner
	kit.cyl("rubber", Vector3(2.16, 0.51, 1.53), 0.008, 0.22, 5)
	_b("glow_red", Vector3(2.06, 0.505, 1.62), Vector3(0.02, 0.008, 0.02))
	_b("carton", Vector3(1.95, 0.5, 2.1), Vector3(0.14, 0.11, 0.12), 0.01, Basis(Vector3.UP, 0.3))
	kit.plate("paper", Vector3(2.12, 0.447, 2.25), 0.3, 0.42, Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, -PI / 2.0))
	# Cans by the sofa.
	for k in 3:
		kit.cyl("steel", Vector3(1.12 + 0.07 * k, 0.0, 2.55 - 0.11 * k), 0.032, 0.12, 8)
	# The TV on a low unit against the bedroom wall.
	_b("wood_dark", Vector3(4.95, 0.25, 1.8), Vector3(0.42, 0.5, 1.5), 0.02, Basis(), true)
	_b("dark", Vector3(4.735, 0.25, 1.45), Vector3(0.01, 0.34, 0.6))
	_b("plastic", Vector3(4.92, 0.56, 1.25), Vector3(0.28, 0.06, 0.36), 0.01)                 # a box under the set
	_b("dark", Vector3(5.02, 1.0, 1.8), Vector3(0.07, 0.64, 1.08), 0.015)
	_b("dark", Vector3(5.0, 0.62, 1.8), Vector3(0.16, 0.025, 0.36), 0.01)
	_b("dark", Vector3(5.02, 0.66, 1.8), Vector3(0.04, 0.1, 0.06))
	kit.plate("tv_screen", Vector3(4.982, 1.0, 1.8), 0.98, 0.56, Basis(Vector3.UP, -PI / 2.0))
	_use(root, Vector3(4.98, 1.0, 1.8), Vector3(0.14, 0.66, 1.1),
		func() -> String: return "%s: %s" % [_key(), "Turn the TV off" if tv_on else "Turn the TV on"],
		func() -> void: _toggle_tv(), "props")
	# Gun safe in the corner by the window.
	_b("safe", Vector3(4.86, 0.7, 0.4), Vector3(0.52, 1.4, 0.5), 0.03, Basis(), true)
	_b("safe", Vector3(4.86, 0.7, 0.66), Vector3(0.44, 1.3, 0.03), 0.01)
	kit.cyl("steel", Vector3(4.86, 0.95, 0.67), 0.055, 0.03, 12, Basis(Vector3.RIGHT, PI / 2.0))
	for k in 3:
		var a := TAU * float(k) / 3.0
		_b("steel", Vector3(4.72, 0.72, 0.7) + Vector3(cos(a), sin(a), 0) * 0.05, Vector3(0.012, 0.1, 0.012), 0.0,
			Basis(Vector3.BACK, a + PI / 2.0))
	_b("paper", Vector3(4.98, 1.22, 0.684), Vector3(0.07, 0.07, 0.002))
	_use(root, Vector3(4.86, 0.7, 0.42), Vector3(0.56, 1.42, 0.56),
		func() -> String: return "%s: Look at the gun safe" % _key(),
		func() -> void: _say(["A steel gun safe bolted to the floor, dial lock. A sticky note with four digits, crossed out.",
			"Her service piece is not in it. She carries it home."]))
	# Commendations over the sofa.
	for i in 3:
		var z := 1.25 + 0.55 * i
		var y := 1.6 + (0.06 if i == 1 else 0.0)
		_b("wood_dark", Vector3(0.09, y, z), Vector3(0.03, 0.46, 0.37), 0.008)
		kit.plate("cert", Vector3(0.108, y, z), 0.31, 0.39, Basis(Vector3.UP, PI / 2.0))
	_use(root, Vector3(0.12, 1.62, 1.8), Vector3(0.1, 0.5, 1.6),
		func() -> String: return "%s: Read the commendations" % _key(),
		func() -> void: _say(["Three commendations from Kiln Precinct, framed: 'for conduct above the call'.",
			"All from the year before last. Nothing since."]))
	# Shelf of precinct binders by the floor lamp; the ledger sticks out of it.
	_b("wood", Vector3(0.24, 0.9, 3.75), Vector3(0.34, 1.8, 0.04), 0.005, Basis(), false)
	_b("wood", Vector3(0.24, 0.9, 4.31), Vector3(0.34, 1.8, 0.04), 0.005)
	_solid(Vector3(0.24, 0.9, 4.03), Vector3(0.34, 1.8, 0.6))
	for y in [0.04, 0.5, 0.96, 1.42, 1.78]:
		_b("wood", Vector3(0.24, y, 4.03), Vector3(0.34, 0.03, 0.56), 0.005)
	_b("wood", Vector3(0.08, 0.9, 4.03), Vector3(0.02, 1.8, 0.56))
	for y in [0.27, 0.73, 1.19]:
		kit.plate("binders", Vector3(0.3, y, 4.03), 0.52, 0.42, Basis(Vector3.UP, PI / 2.0))
		_b("dark", Vector3(0.19, y, 4.03), Vector3(0.2, 0.42, 0.52))
	_b("cloth", Vector3(0.32, 1.48, 3.98), Vector3(0.22, 0.06, 0.3), 0.01)                     # folded cap
	_b("dark", Vector3(0.38, 0.775, 3.86), Vector3(0.22, 0.03, 0.17), 0.006, Basis(Vector3.UP, 0.3))   # the ledger
	kit.plate("ledger", Vector3(0.39, 0.792, 3.86), 0.2, 0.15, Basis(Vector3.UP, 0.3 - PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0))
	_use(root, Vector3(0.36, 0.8, 3.86), Vector3(0.3, 0.12, 0.3),
		func() -> String: return "%s: %s" % [_key(), "Read the black notebook" if not _has("pike_clue_ledger") else "Read the ledger again"],
		func() -> void: _clue("ledger", ["A black notebook filed among the precinct binders. Not precinct issue.",
			"Dates, initials, sums in a crude code: 'R - 22:40 - 15%'. 'C - wk - 400'.",
			"R and C, every week for a year. Roan's runs. The Clinkers' envelope."]))
	# Ceiling light.
	kit.cyl("steel", Vector3(2.6, H - 0.04, 2.2), 0.2, 0.04, 14)
	kit.cyl("glow_warm", Vector3(2.6, H - 0.07, 2.2), 0.16, 0.03, 14)


# --- kitchenette ----------------------------------------------------------------------------------------

func _kitchen(root: Node3D) -> void:
	# Base run along the west wall, worktop, sink, hob, uppers, a strip light under them.
	_b("cabinet", Vector3(0.36, 0.44, 5.72), Vector3(0.58, 0.8, 2.4), 0.01, Basis(), true)
	_b("rubber", Vector3(0.38, 0.04, 5.72), Vector3(0.52, 0.08, 2.4))
	for k in 5:
		_b("steel", Vector3(0.66, 0.74, 4.72 + 0.5 * k), Vector3(0.02, 0.02, 0.16))
	_b("worktop", Vector3(0.37, 0.87, 5.72), Vector3(0.64, 0.04, 2.5), 0.01)
	_b("steel", Vector3(0.38, 0.86, 5.0), Vector3(0.42, 0.03, 0.46))
	_b("dark", Vector3(0.38, 0.855, 5.0), Vector3(0.36, 0.03, 0.4))
	kit.cyl("steel", Vector3(0.14, 0.89, 5.0), 0.015, 0.26, 6)
	_b("steel", Vector3(0.21, 1.14, 5.0), Vector3(0.16, 0.02, 0.02))
	_b("dark", Vector3(0.38, 0.895, 5.9), Vector3(0.5, 0.01, 0.55))
	for o in [Vector2(-0.12, -0.13), Vector2(0.12, 0.13)]:
		kit.cyl("steel", Vector3(0.38 + o.x, 0.9, 5.9 + o.y), 0.09, 0.008, 12)
	kit.cyl("steel", Vector3(0.42, 0.9, 5.76), 0.1, 0.09, 12)                                        # a pan left on
	_b("tile", Vector3(0.085, 1.2, 5.72), Vector3(0.012, 0.62, 2.45))
	_b("cabinet", Vector3(0.22, 1.86, 5.72), Vector3(0.36, 0.72, 2.4), 0.01)
	_b("glow_cool", Vector3(0.32, 1.485, 5.72), Vector3(0.03, 0.02, 1.9))
	# Microwave and coffee machine at the south end, takeaway cartons on the worktop.
	_b("appliance", Vector3(0.34, 1.04, 6.15), Vector3(0.38, 0.3, 0.46), 0.02)
	_b("dark", Vector3(0.535, 1.04, 6.1), Vector3(0.01, 0.2, 0.3))
	_b("glow_cyan", Vector3(0.536, 1.1, 6.3), Vector3(0.006, 0.03, 0.06))
	_b("dark", Vector3(0.34, 1.07, 6.66), Vector3(0.3, 0.36, 0.26), 0.03)
	kit.plate("coffee", Vector3(0.492, 1.07, 6.66), 0.24, 0.34, Basis(Vector3.UP, PI / 2.0))
	_b("dark", Vector3(0.4, 0.92, 6.66), Vector3(0.18, 0.06, 0.2))
	kit.cyl("appliance", Vector3(0.44, 0.95, 6.66), 0.035, 0.08, 10)
	_use(root, Vector3(0.38, 1.05, 6.66), Vector3(0.4, 0.4, 0.34),
		func() -> String: return "%s: Make a coffee" % _key(),
		func() -> void: _coffee(), "props").set_meta("gesture", "interact")
	for k in 4:
		_b("carton", Vector3(0.4, 0.95 + 0.11 * float(k % 2), 5.42 + 0.02 * k), Vector3(0.15, 0.11, 0.13), 0.012,
			Basis(Vector3.UP, 0.4 * k))
	# Fridge by the hall wall, a magnet or two.
	_b("appliance", Vector3(2.24, 0.9, 6.62), Vector3(0.64, 1.8, 0.62), 0.03, Basis(), true)
	_b("rubber", Vector3(2.24, 1.2, 6.3), Vector3(0.6, 0.01, 0.01))
	_b("steel", Vector3(2.0, 1.45, 6.30), Vector3(0.03, 0.3, 0.03))
	kit.plate("paper", Vector3(2.3, 1.5, 6.306), 0.16, 0.22, Basis(Vector3.UP, PI))
	_use(root, Vector3(2.24, 0.9, 6.6), Vector3(0.68, 1.8, 0.66),
		func() -> String: return "%s: Open the fridge" % _key(),
		func() -> void: _say(["Creamer, a lemon, three cans of something caffeinated. Pike does not cook."]))
	# A small table, one stool, the takeaway tower; a bin by the fridge.
	_b("wood", Vector3(1.55, 0.74, 5.35), Vector3(0.7, 0.04, 0.62), 0.012, Basis(), true)
	kit.cyl("steel", Vector3(1.55, 0.0, 5.35), 0.03, 0.72, 6)
	kit.cyl("steel", Vector3(1.55, 0.0, 5.35), 0.22, 0.02, 10)
	kit.cyl("steel", Vector3(1.6, 0.0, 6.0), 0.02, 0.62, 6)
	kit.cyl("cloth", Vector3(1.6, 0.62, 6.0), 0.17, 0.05, 12)
	for k in 5:
		_b("carton", Vector3(1.4 + 0.01 * k, 0.81 + 0.105 * k, 5.25), Vector3(0.15, 0.1, 0.13), 0.012, Basis(Vector3.UP, 0.25 * k))
	_b("paper", Vector3(1.75, 0.77, 5.45), Vector3(0.05, 0.02, 0.18), 0.0, Basis(Vector3.UP, 0.5))       # chopsticks
	_use(root, Vector3(1.45, 1.0, 5.25), Vector3(0.35, 0.6, 0.35),
		func() -> String: return "%s: Eat the cold noodles" % _key(),
		func() -> void: _leftovers(), "food").set_meta("gesture", "eat")
	kit.cyl("plastic", Vector3(1.75, 0.0, 6.7), 0.17, 0.5, 10, Basis(), 0.6, 0.19)
	_b("carton", Vector3(1.76, 0.53, 6.7), Vector3(0.14, 0.1, 0.12), 0.012, Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.4))
	kit.cyl("steel", Vector3(1.3, H - 0.04, 5.7), 0.14, 0.04, 12)
	kit.cyl("glow_warm", Vector3(1.3, H - 0.07, 5.7), 0.1, 0.03, 12)


# --- hall --------------------------------------------------------------------------------------------------

func _hall(root: Node3D) -> void:
	# The flat's door (south wall): leaf, frame, a lit bar; leaving puts you back on the deck.
	var foot := Vector3(4.0, 0.0, 7.0 - T / 2.0)
	kit.plate("leaf", foot + Vector3(0, 1.04, -0.01), 0.88, 2.07, Basis(Vector3.UP, PI))
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: _b(m, at, dims), "steel", "glow_cyan", foot, false, 0.9,
		2.08, 0.18, 0.08, 0.12)
	_use(root, foot + Vector3(0, 1.05, 0.0), Vector3(0.9, 2.1, 0.2),
		func() -> String: return "%s: Leave" % _key(), func() -> void: leave(), "transit", true)
	# Light switch beside it: the living room and hall lights.
	_b("appliance", Vector3(4.72, 1.2, 6.915), Vector3(0.09, 0.13, 0.02), 0.005)
	_b("plastic", Vector3(4.72, 1.2, 6.9), Vector3(0.025, 0.05, 0.02))
	_use(root, Vector3(4.72, 1.2, 6.88), Vector3(0.22, 0.25, 0.12),
		func() -> String: return "%s: Lights %s" % [_key(), "off" if lights_on else "on"],
		_toggle_lights, "props")
	# Coat hooks on the kitchen wall: the uniform jacket and the duty belt.
	_b("wood_dark", Vector3(2.77, 1.78, 5.6), Vector3(0.03, 0.08, 1.2), 0.01)
	for z in [5.2, 5.6, 6.0]:
		_b("steel", Vector3(2.8, 1.76, z), Vector3(0.06, 0.02, 0.02))
	# The jacket: shoulders, a body, two sleeves, a collar.
	_b("uniform", Vector3(2.88, 1.36, 5.3), Vector3(0.14, 0.72, 0.5), 0.05)
	_b("uniform", Vector3(2.88, 1.64, 5.3), Vector3(0.16, 0.12, 0.56), 0.05)
	for s in [-1.0, 1.0]:
		_b("uniform", Vector3(2.9, 1.3, 5.3 + s * 0.3), Vector3(0.12, 0.66, 0.12), 0.04, Basis(Vector3.RIGHT, s * 0.08))
	_b("uniform", Vector3(2.86, 1.73, 5.3), Vector3(0.1, 0.08, 0.26), 0.03)
	_b("steel", Vector3(2.955, 1.52, 5.18), Vector3(0.01, 0.06, 0.05))                       # a badge
	_use(root, Vector3(2.9, 1.35, 5.3), Vector3(0.24, 0.8, 0.66),
		func() -> String: return "%s: Look at the uniform jacket" % _key(),
		func() -> void: _say(["Her uniform jacket: sergeant's stripes, the reflective band scuffed grey.",
			"Gum in one pocket. In the other, a Clinker-red rubber band."]))
	# The duty belt: a loop of webbing hanging off the hook, holster (empty), cuff case, torch.
	var bz := 6.0
	# Folded over the hook: two straps hanging side by side, the buckle at the bottom of the front one.
	for dz in [-0.05, 0.05]:
		_b("rubber", Vector3(2.85 + (0.02 if dz > 0.0 else 0.0), 1.47, bz + dz), Vector3(0.012, 0.56, 0.05))
	_b("steel", Vector3(2.875, 1.22, bz + 0.05), Vector3(0.015, 0.05, 0.06))
	_b("dark", Vector3(2.9, 1.2, bz + 0.09), Vector3(0.07, 0.22, 0.1), 0.02)
	_b("dark", Vector3(2.9, 1.18, bz - 0.11), Vector3(0.06, 0.1, 0.08), 0.015)
	kit.cyl("steel", Vector3(2.9, 1.02, bz + 0.02), 0.022, 0.18, 8)
	_use(root, Vector3(2.88, 1.35, bz), Vector3(0.2, 0.75, 0.4),
		func() -> String: return "%s: Look at the duty belt" % _key(),
		func() -> void: _say(["The duty belt: cuffs, torch, an empty holster. The baton is missing.",
			"A sergeant's belt. Hung up neat, like someone who means to come back."]))
	# Boots on a mat by the door.
	_b("rubber", Vector3(3.2, 0.006, 6.55), Vector3(0.55, 0.012, 0.42))
	for s in [-1.0, 1.0]:
		_b("dark", Vector3(3.2 + s * 0.09, 0.1, 6.55), Vector3(0.1, 0.2, 0.28), 0.03)
		_b("dark", Vector3(3.2 + s * 0.09, 0.05, 6.45), Vector3(0.1, 0.09, 0.14), 0.03)
	# The console by the door: a key bowl, mail.
	_b("wood_dark", Vector3(3.15, 0.82, 6.8), Vector3(0.7, 0.03, 0.26), 0.01)
	for x in [2.86, 3.44]:
		_b("wood_dark", Vector3(x, 0.4, 6.8), Vector3(0.03, 0.8, 0.22))
	kit.cyl("steel", Vector3(3.3, 0.835, 6.8), 0.08, 0.04, 10, Basis(), 0.3, 0.1)
	kit.plate("paper", Vector3(3.0, 0.838, 6.79), 0.22, 0.16, Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, -PI / 2.0))
	# The bathroom door on the hall's east wall.
	kit.plate("leaf", Vector3(5.19, 1.03, 5.75), 0.8, 2.05, Basis(Vector3.UP, -PI / 2.0))
	_casing("z", 5.275, 5.35, 6.15, 2.08)
	_b("steel", Vector3(5.17, 1.02, 5.43), Vector3(0.04, 0.03, 0.12))
	_use(root, Vector3(5.17, 1.03, 5.75), Vector3(0.12, 2.0, 0.8),
		func() -> String: return "%s: Look in the bathroom" % _key(),
		func() -> void: _say(["The bathroom. A razor, cheap soap, one toothbrush. The tap drips.",
			"Painkillers in the cabinet, the strong kind, a doctor's label scratched off."]))
	kit.cyl("steel", Vector3(4.0, H - 0.04, 5.8), 0.13, 0.04, 12)
	kit.cyl("glow_warm", Vector3(4.0, H - 0.07, 5.8), 0.09, 0.03, 12)


# --- bedroom ---------------------------------------------------------------------------------------------------

func _bedroom(root: Node3D) -> void:
	_window(6.4, 8.2, 1.2)
	kit.plate("rug", Vector3(7.0, 0.006, 3.15), 1.3, 0.75, Basis(Vector3.RIGHT, -PI / 2.0))
	# The bed, head to the east wall: frame, mattress, a duvet pushed back, pillows, headboard.
	_b("wood_dark", Vector3(8.0, 0.2, 1.85), Vector3(2.05, 0.26, 1.56), 0.03, Basis(), true)
	_b("sheet", Vector3(7.99, 0.42, 1.85), Vector3(1.96, 0.2, 1.46), 0.06)
	_b("blanket", Vector3(7.6, 0.55, 1.85), Vector3(1.2, 0.08, 1.52), 0.04)
	_b("blanket", Vector3(8.1, 0.58, 2.1), Vector3(0.5, 0.1, 1.0), 0.05, Basis(Vector3.UP, 0.3))
	for z in [1.5, 2.2]:
		_b("sheet", Vector3(8.7, 0.58, z), Vector3(0.38, 0.12, 0.6), 0.05)
	_b("wood_dark", Vector3(8.97, 0.72, 1.85), Vector3(0.06, 0.9, 1.62), 0.02)
	for x in [7.04, 8.92]:
		for z in [1.13, 2.57]:
			_b("wood_dark", Vector3(x, 0.04, z), Vector3(0.07, 0.08, 0.07))
	var bed := _use(root, Vector3(8.0, 0.45, 1.85), Vector3(2.0, 0.4, 1.4),
		func() -> String: return "%s: Lie on the bed" % _key(),
		_lie_down)
	bed.set_meta("gesture", "lie_down")
	bed.set_meta("gesture_first", true)
	bed.set_meta("gesture_spot", Vector4(origin.x + 7.35, origin.y + 0.58, origin.z + 1.85, -PI / 2.0))
	bed.set_meta("gesture_from", -2.0)
	# The shoebox, pushed under the bed, its lid off on one side: banknotes.
	_b("shoebox", Vector3(7.55, 0.07, 2.58), Vector3(0.36, 0.13, 0.24), 0.008)
	kit.plate("cash", Vector3(7.55, 0.1355, 2.58), 0.32, 0.2, Basis(Vector3.RIGHT, -PI / 2.0))
	_b("shoebox", Vector3(7.48, 0.15, 2.66), Vector3(0.38, 0.02, 0.26), 0.006, Basis(Vector3.FORWARD, 0.12) * Basis(Vector3.UP, 0.25))
	_use(root, Vector3(7.55, 0.15, 2.66), Vector3(0.5, 0.3, 0.4),
		func() -> String: return "%s: %s" % [_key(), "Look in the shoebox" if not _has("pike_clue_cash") else "Look at the cash again"],
		func() -> void: _clue("cash", ["A shoebox under the bed. Used notes in bundles, wrapped in Clinker-red rubber bands.",
			"Months of a sergeant's pay, and then some. A slip on top: 'V. - Thursdays.'"]))
	# Bedside table: lamp, clock, a glass, cigarettes.
	_b("wood_dark", Vector3(8.72, 0.27, 0.62), Vector3(0.44, 0.54, 0.4), 0.015, Basis(), true)
	_b("wood", Vector3(8.5, 0.38, 0.62), Vector3(0.01, 0.12, 0.3))
	kit.cyl("steel", Vector3(8.75, 0.54, 0.58), 0.06, 0.25, 8)
	kit.cyl("shade", Vector3(8.75, 0.76, 0.58), 0.13, 0.2, 10, Basis(), 0.5, 0.09)
	kit.cyl("glow_warm", Vector3(8.75, 0.77, 0.58), 0.07, 0.02, 8)
	_b("dark", Vector3(8.62, 0.58, 0.74), Vector3(0.1, 0.06, 0.05), 0.01)
	_b("glow_red", Vector3(8.565, 0.585, 0.74), Vector3(0.002, 0.025, 0.035))
	kit.cyl("glass", Vector3(8.6, 0.54, 0.48), 0.03, 0.1, 8)
	_b("paper", Vector3(8.84, 0.555, 0.76), Vector3(0.06, 0.02, 0.09), 0.003)
	# Wardrobe on the bathroom wall.
	_b("wood", Vector3(6.85, 1.0, 4.11), Vector3(1.3, 2.0, 0.54), 0.015, Basis(), true)
	_b("wood_dark", Vector3(6.85, 1.0, 3.835), Vector3(0.01, 1.9, 0.01))
	for x in [6.79, 6.91]:
		_b("steel", Vector3(x, 1.05, 3.83), Vector3(0.02, 0.22, 0.02))
	_b("wood_dark", Vector3(6.85, 2.02, 4.11), Vector3(1.34, 0.04, 0.58), 0.01)
	_b("plastic", Vector3(6.6, 2.15, 4.1), Vector3(0.5, 0.22, 0.4), 0.03)                       # a holdall on top
	_use(root, Vector3(6.85, 1.0, 3.85), Vector3(1.3, 1.9, 0.1),
		func() -> String: return "%s: Open the wardrobe" % _key(),
		func() -> void: _say(["Pressed uniform shirts. One good civilian coat, never worn, the tags still on.",
			"Too good a coat for a sergeant."]))
	# Dresser on the west wall: three drawers, the top one left open with the burner in it.
	_b("wood", Vector3(5.62, 0.42, 1.0), Vector3(0.5, 0.84, 1.1), 0.015, Basis(), true)
	for k in 3:
		var y := 0.16 + 0.26 * k
		if k == 2:
			continue
		_b("wood_dark", Vector3(5.875, y, 1.0), Vector3(0.012, 0.22, 1.0))
		_b("steel", Vector3(5.89, y, 1.0), Vector3(0.02, 0.02, 0.18))
	# The open drawer.
	_b("wood", Vector3(6.0, 0.68, 1.0), Vector3(0.02, 0.2, 1.0))
	_b("wood", Vector3(5.93, 0.59, 1.0), Vector3(0.14, 0.015, 0.96))
	for z in [0.52, 1.48]:
		_b("wood", Vector3(5.93, 0.66, z), Vector3(0.14, 0.15, 0.015))
	_b("steel", Vector3(6.02, 0.68, 1.0), Vector3(0.02, 0.02, 0.18))
	_b("cloth", Vector3(5.93, 0.62, 1.25), Vector3(0.12, 0.05, 0.3), 0.02)
	_b("dark", Vector3(5.94, 0.605, 0.82), Vector3(0.07, 0.014, 0.13), 0.005)
	kit.plate("burner", Vector3(5.94, 0.6125, 0.82), 0.065, 0.125, Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0))
	kit.cyl("rubber", Vector3(5.95, 0.6, 0.72), 0.004, 0.25, 4, Basis(Vector3.FORWARD, PI / 2.0))
	_use(root, Vector3(5.95, 0.64, 0.9), Vector3(0.22, 0.16, 0.45),
		func() -> String: return "%s: %s" % [_key(), "Look in the open drawer" if not _has("pike_clue_phone") else "Read the burner again"],
		func() -> void: _clue("phone", ["A second phone in the drawer: a cheap burner on charge, not her service handset.",
			"One contact, saved as a single letter. Last message: 'Causeway quiet tonight. Usual cut.'"]))
	# On the dresser: a brush, a can of spray, a photo frame face down.
	_b("dark", Vector3(5.6, 0.87, 0.65), Vector3(0.06, 0.03, 0.2), 0.01)
	kit.cyl("steel", Vector3(5.55, 0.84, 1.35), 0.03, 0.17, 8)
	_b("wood_dark", Vector3(5.65, 0.853, 1.05), Vector3(0.2, 0.025, 0.25), 0.005)
	# Corkboard over the dresser: the photo of Roan's boat, notes, a docket.
	_b("wood_dark", Vector3(5.365, 1.62, 1.0), Vector3(0.03, 0.72, 0.98), 0.008)
	kit.plate("cork", Vector3(5.382, 1.62, 1.0), 0.9, 0.64, Basis(Vector3.UP, PI / 2.0))
	kit.plate("photo", Vector3(5.386, 1.66, 1.05), 0.3, 0.3, Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, 0.06))
	kit.plate("paper", Vector3(5.385, 1.6, 0.7), 0.18, 0.24, Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, -0.1))
	kit.plate("paper", Vector3(5.385, 1.75, 1.35), 0.15, 0.2, Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, 0.08))
	for p in [Vector3(5.39, 1.8, 1.05), Vector3(5.39, 1.71, 0.7), Vector3(5.39, 1.84, 1.35)]:
		_b("glow_red", p, Vector3(0.012, 0.012, 0.012))
	_b("glow_red", Vector3(5.389, 1.75, 0.88), Vector3(0.003, 0.004, 0.36), 0.0, Basis(Vector3.RIGHT, 0.3))    # red string
	_use(root, Vector3(5.42, 1.65, 1.0), Vector3(0.12, 0.7, 0.95),
		func() -> String: return "%s: %s" % [_key(), "Look at the photo on the board" if not _has("pike_clue_roan") else "Look at the boat photo again"],
		func() -> void: _clue("roan", ["A night photo of a long low boat at the east quay, pinned up and ringed in red.",
			"Pen notes round it: run times, '15% or I call it in', and 'R.S.' circled twice."]))
	# A chair under the window with yesterday's clothes; a laundry basket.
	_b("wood_dark", Vector3(6.05, 0.45, 0.45), Vector3(0.42, 0.04, 0.4), 0.01, Basis(), true)
	_b("wood_dark", Vector3(6.05, 0.75, 0.27), Vector3(0.42, 0.56, 0.04), 0.01)
	for x in [5.86, 6.24]:
		for z in [0.29, 0.62]:
			_b("wood_dark", Vector3(x, 0.22, z), Vector3(0.035, 0.44, 0.035))
	_b("cloth", Vector3(6.05, 0.5, 0.48), Vector3(0.38, 0.07, 0.34), 0.03, Basis(Vector3.UP, 0.2))
	_b("uniform", Vector3(6.0, 0.8, 0.31), Vector3(0.36, 0.4, 0.06), 0.02)
	kit.cyl("plastic", Vector3(8.6, 0.0, 3.9), 0.22, 0.42, 10, Basis(), 0.6, 0.25)
	_b("sheet", Vector3(8.6, 0.42, 3.9), Vector3(0.36, 0.06, 0.36), 0.03)
	kit.cyl("steel", Vector3(7.2, H - 0.04, 2.2), 0.16, 0.04, 12)
	kit.cyl("glow_warm", Vector3(7.2, H - 0.07, 2.2), 0.11, 0.03, 12)


# --- the Midline outside the windows -------------------------------------------------------------------------

func _view() -> void:
	kit.plate("view_far", Vector3(4.5, 4.0, -55.0), 110.0, 55.0, Basis())
	_b("view_tower_a", Vector3(-2.0, 6.0, -21.0), Vector3(16.0, 36.0, 6.0))
	_b("view_tower_b", Vector3(16.0, 4.0, -27.0), Vector3(12.0, 34.0, 8.0))
	_b("view_tower_a", Vector3(6.5, 12.0, -40.0), Vector3(10.0, 50.0, 6.0))
	_b("view_road", Vector3(4.5, -10.6, -9.0), Vector3(60.0, 0.4, 16.0))
	_b("view_slab", Vector3(4.5, -10.6, -0.5), Vector3(60.0, 0.6, 1.2))
	for k in 4:
		var x := -8.0 + 9.0 * k
		_b("steel", Vector3(x, -7.0, -2.0), Vector3(0.14, 7.0, 0.14))
		_b("glow_warm", Vector3(x, -3.55, -3.4), Vector3(0.6, 0.12, 0.6))
	_b("view_slab", Vector3(4.5, 17.0, -32.0), Vector3(90.0, 1.2, 26.0))
	for k in 8:
		_b("glow_cool", Vector3(-12.0 + 5.0 * k, 16.35, -22.0), Vector3(0.6, 0.06, 0.6))
	# A lit blade sign on the near tower: the Midline's cyan.
	_b("glow_cyan", Vector3(4.0, 3.0, -17.8), Vector3(0.8, 4.5, 0.2))


# --- the street door on the Midline ---------------------------------------------------------------------------

func _decks():
	if w.outlands == null:
		return null
	for d in w.outlands.districts:
		if d.get_script() == KilnDecks:
			return d
	return null


## The bay of the deck storey the door covers: [wall foot (local u, v), outward normal (local), bay width], or [].
## Follows kiln_deck_build.gd `shopfront`'s bay rule, so the door sits exactly on one bay between two piers.
func _find_bay(d) -> Array:
	var feet: Array = []
	for b in d.buildings:
		var r: Rect2 = b["rect"]
		if int(b["level"]) == 1 and BLOCK.grow(0.1).encloses(r):
			feet.append(r)
	var best: Array = []
	var best_d := INF
	for n: Vector2 in [Vector2(0, -1), Vector2(0, 1)]:
		for r: Rect2 in feet:
			var len := r.size.x
			var c := r.get_center()
			var mid: Vector2 = c + n * (r.size.y / 2.0)
			var facing_other := false
			for o: Rect2 in feet:
				if o != r and o.grow(0.1).has_point(mid + n * 2.5):
					facing_other = true
			if facing_other:
				continue
			var right := Vector2(n.y, -n.x)
			var start := mid - right * len / 2.0
			var nb := maxi(1, roundi(len / 3.4))
			var bw := len / float(nb)
			if bw < 2.3:
				continue
			for k in nb:
				var h := absi(hash(Vector3i(roundi(start.x * 10.0), roundi(start.y * 10.0), k)))
				if h % 5 == 0:
					continue               # that bay has an awning
				var at: Vector2 = start + right * (bw * (float(k) + 0.5))
				var clear := true
				for lp: Vector3 in d.lamps:
					if absf(lp.y - Plan.MIDLINE) < 3.0 and Vector2(lp.x, lp.z).distance_to(at + n * 1.5) < 2.6:
						clear = false
				for L in KilnDecks.LIFTS:
					var hi: Vector3 = L[2]
					if absf(hi.y - Plan.MIDLINE) < 1.0 and Vector2(hi.x, hi.z).distance_to(at) < 5.0:
						clear = false
				if not clear:
					continue
				# The north face first (it fronts the Midline's main street), then the nearest to TARGET_U.
				var score := absf(at.x - TARGET_U) + (0.0 if n.y < 0.0 else 100.0)
				if score < best_d:
					best_d = score
					best = [at, n, bw]
	return best


func _street_door() -> void:
	var d = _decks()
	if d == null:
		push_warning("pike.gd: no Kiln decks; Pike's flat has no street door")
		return
	var bay := _find_bay(d)
	if bay.is_empty():
		push_warning("pike.gd: no bay found for Pike's street door")
		return
	var at: Vector2 = bay[0]
	var n: Vector2 = bay[1]
	var bw: float = bay[2]
	var base: float = Plan.MIDLINE + KilnDecks.KERB_Y
	var foot: Vector3 = Plan.kiln_world(at.x, at.y, base)
	var out: Vector3 = d.wd(Vector3(n.x, 0, n.y)).normalized()
	var pivot := Node3D.new()
	pivot.name = "PikeStreetDoor"
	add_child(pivot)
	pivot.global_transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), foot)
	okit = Kit.new(pivot, _out_mat)
	var ob := func(key: String, c: Vector3, s: Vector3, bevel := 0.0) -> void:
		okit.box(key, c, s, bevel, Basis(), _tile(key))
	# A concrete surround over the whole bay up to the fascia (it hides the bay's shopfront picture), the door in it.
	var sw := bw - 0.32
	ob.call("view_slab", Vector3(0, 1.7, 0.085), Vector3(sw, 3.4, 0.07))
	ob.call("dark", Vector3(0, 1.08, 0.125), Vector3(1.12, 2.16, 0.01))
	okit.plate("leaf", Vector3(0, 1.04, 0.14), 0.96, 2.07, Basis())
	Doors.frame(func(c: Vector3, dims: Vector3, m) -> void: ob.call(m, c, dims), "steel", "glow_cyan",
		Vector3(0, 0, 0.14), false, 0.98, 2.08, 0.22, 0.12, 0.2)
	# Step-out canopy, caged lamp, the flat's lit number, the buzzer panel and mailboxes, a camera on a bracket.
	ob.call("steel", Vector3(0, 2.62, 0.45), Vector3(1.5, 0.06, 0.7), 0.01)
	ob.call("steel", Vector3(0, 2.52, 0.78), Vector3(1.5, 0.14, 0.04))
	ob.call("glow_cool", Vector3(0, 2.57, 0.45), Vector3(0.5, 0.02, 0.1))
	okit.plate("plate_no", Vector3(0, 2.95, 0.125), 0.42, 0.2, Basis())
	ob.call("steel", Vector3(0.82, 1.3, 0.14), Vector3(0.2, 0.34, 0.04), 0.008)
	okit.plate("buzzer", Vector3(0.82, 1.3, 0.162), 0.16, 0.3, Basis())
	if sw > 2.6:
		for r in 3:
			for c in 2:
				ob.call("steel", Vector3(-0.98 + 0.2 * c, 1.0 + 0.2 * r, 0.16), Vector3(0.18, 0.18, 0.1), 0.006)
				ob.call("dark", Vector3(-0.98 + 0.2 * c, 1.06 + 0.2 * r, 0.212), Vector3(0.12, 0.012, 0.004))
	ob.call("steel", Vector3(-sw / 2.0 + 0.2, 3.0, 0.2), Vector3(0.05, 0.05, 0.25))
	ob.call("dark", Vector3(-sw / 2.0 + 0.2, 2.94, 0.36), Vector3(0.1, 0.1, 0.2), 0.02)
	ob.call("glow_red", Vector3(-sw / 2.0 + 0.2, 2.94, 0.462), Vector3(0.015, 0.015, 0.004))
	ob.call("rubber", Vector3(0, 0.008, 0.6), Vector3(1.1, 0.016, 0.6))
	okit.commit()
	w.island._light(pivot.global_transform * Vector3(0, 2.4, 0.6), Color(0.8, 0.92, 1.0), 0.55)
	var body := _use(pivot, Vector3(0, 1.05, 0.14), Vector3(0.98, 2.1, 0.08),
		func() -> String: return "%s: Enter Pike's flat" % _key(), func() -> void: enter(), "use", true)
	body.name = "PikeDoor"
	outside = pivot.global_transform * Vector3(0, 0.08, 1.25)
	outside_yaw = atan2(-out.x, -out.z) + PI      # facing away from the door, out to the street
	spots["pike_door"] = Vector4(outside.x, base, outside.z, atan2(out.x, out.z))
	door_ok = true
	if OS.get_environment("LOWLIGHT_STORY_STATS") != "":
		print("PIKE door at local (%.1f, %.1f) n %s bay %.2f; world foot %s, stand %s; flat %s, %d triangles inside" % [
			at.x, at.y, n, bw, foot, outside, origin, kit.tris])


# --- travel and use ---------------------------------------------------------------------------------------------

func enter() -> void:
	if w.player == null:
		return
	if w.player.vehicle != null:
		Game.message.emit("Get out of the vehicle first.")
		return
	w.teleport(inside, inside_yaw)
	w.player.pitch = 0.0
	w.player.cam.rotation.x = 0.0
	if not entered:
		entered = true
		_say(["The lock is a cheap one. Pike's shift runs till two."])


func leave() -> void:
	if seated:
		_stand()
	if w.player == null:
		return
	var at: Vector3 = outside if door_ok else w.spawn_point
	w.teleport(at, outside_yaw)
	w.player.pitch = 0.0
	w.player.cam.rotation.x = 0.0


func _toggle_sit() -> void:
	if seated:
		_stand()
		return
	var p = w.player
	p.global_position = origin + Vector3(0.66, 0.15, 1.8)
	p.velocity = Vector3.ZERO
	p.rotation.y = -PI / 2.0       # facing +x, the TV
	p.pitch = 0.0
	p.cam.rotation.x = 0.0
	p.set_meta("seated", true)
	seated = true


func _stand() -> void:
	seated = false
	var p = w.player
	if p == null:
		return
	p.set_meta("seated", false)
	p.global_position = origin + Vector3(1.35, 0.05, 1.8)


func _toggle_lights() -> void:
	lights_on = not lights_on
	_push_lights()


func _lie_down() -> void:
	Game.energy = minf(100.0, Game.energy + 6.0)
	_say(["Pike's bed. It smells of gun oil and cheap soap. You don't stay long."])


func _toggle_tv() -> void:
	tv_on = not tv_on
	_mat("tv_screen").set_shader_parameter("albedo_tex", Kit.tex("tv_on" if tv_on else "tv_off"))
	_push_lights()
	if tv_on:
		_say(["The news loop: a fire on the Sump, 'no suspects'. Then the weather. Rain."])


func _coffee() -> void:
	if _clock - _coffee_at < 30.0:
		Game.message.emit("The machine is still hissing from the last one.")
		return
	_coffee_at = _clock
	Game.energy = minf(100.0, Game.energy + 12.0)
	_say(["Pike's coffee, black, strong enough to strip paint. You feel more awake."])


func _leftovers() -> void:
	if _has("pike_ate_noodles"):
		Game.message.emit("Only empty cartons left.")
		return
	_flag("pike_ate_noodles")
	Game.hunger = minf(100.0, Game.hunger + 15.0)
	_say(["Cold noodles from the night market. Every carton in the tower is the same order."])


func _process(delta: float) -> void:
	_clock += delta
	if not _say_queue.is_empty():
		_say_t -= delta
		if _say_t <= 0.0:
			Game.message.emit(str(_say_queue.pop_front()))
			_say_t = 3.8
	if tv_on and is_inside():
		_push_lights()
	if seated and w.player != null:
		var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if move.length() > 0.5:
			_stand()
