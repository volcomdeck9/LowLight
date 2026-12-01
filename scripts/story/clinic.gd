extends Node3D
## DR. GUS FERRO's back-room clinic in the Kiln Sump (GAMEPLAY.md "People and interactions"; cast.gd place
## "clinic"). One tenement lot on the north face of Sump block (0, 1), fronting the v = 48 street (Kiln local frame),
## under the Midline: everything stays under kiln.gd SUMP_TOP (12.3 m).
##
## Outside: a three-storey tenement in the Sump's facade, a grimy steel street door (doors.gd) that opens, a cold
## white cross-shaped sign on a bracket, an amber fascia lightbox, a lit glass-block window, a barred frosted
## window, a canopy, an intercom, a camera, pipes, an AC unit, bin bags, a water tank on the roof.
## Inside (walk-in, 3.1 m rooms):
##   WAITING ROOM  beam benches of plastic chairs, a dead TV on a bracket (thump it), posters in invented script,
##                 the hatch window into the surgery with a bell, a water cooler with an empty jug, a dead plant.
##   SURGERY       stained tile to 2 m, an operating chair under a big lamp (a switch by the door), instrument
##                 trolley, drip stands, a monitor on a stand, glass-fronted cabinets, a counter with a sink,
##                 Ferro's desk under the hatch with his ledger, a floor drain.
##   REPRINT ROOM  the body printer: a long tank of lit fluid on a plinth, a print-head gantry over it, tubes and
##                 cables from the ceiling, the glowing chip reader at its head, a gurney beside it (where a
##                 reprinted player stands up: spot "reprint_wake"), a covered slab of rejects, jars, feedstock
##                 drums, a hose reel, a tube light that stutters.
##   FERRO'S COT   (he sleeps 06-11) camp bed, hotplate with a pot, a bottle and a glass, Keel Corp keepsakes
##                 (service certificate, pennant, ID card on a lanyard, a brass emblem, his old jacket), a bare bulb.
## Interactions (StaticBody3D with prompt / action / tip): the street door, the hatch bell, the operating chair
## (`patch_up`: pay PATCH_FEE, a little energy back; the future health system calls `patch_up` too), waiting chairs
## (sit), the gurney (lie down), the print tank and chip reader (read), posters, the ledger and the certificate
## (read), the TV (thump), the lamp switch, the sink, the hotplate (eat), the bottle, Ferro's cot (sleep).
##
## Built in its own frame (a Node3D on the lot, turned onto Kiln's grid: local x along the street face, z into the
## building, y up), one mesh per material (clinic_kit.gd), textures from clinic_tex.gd and interior_tex.gd. Its
## materials are its own ShaderMaterials on ps1.gdshader (not in world.materials, so world.gd's ward lights never
## overwrite them): the outside lit by the island pool's nearest lights (like Kiln's own), the inside by its own
## list (INSIDE lights) so street lamps do not shine through the walls. The inside lights also go into the island
## pool in `light` (after Kiln has taken its share) so the player's body and the per-pixel lights see them; the
## reprint room's tube stays out of it, so its stutter reads on both lighting settings. No random numbers from
## anyone's RNG (the stutter has its own, seeded). Nothing outside KEEP moves.

const Plan := preload("res://scripts/expansion/plan.gd")
const Kit := preload("res://scripts/story/clinic_kit.gd")
const CTex := preload("res://scripts/story/clinic_tex.gd")
const ITex := preload("res://scripts/housing/interior_tex.gd")
const Doors := preload("res://scripts/doors.gd")

## The lot (Kiln local): u from LOT.x, the street face at v = LOT.y; WIDTH along u, DEPTH along v.
const LOT := Vector2(13.0, 56.4)
const WIDTH := 14.0
const DEPTH := 9.0
## Kiln's ground leaves this empty (sites.gd `keep_clear`): the building plus a little round it.
const KEEP := [Rect2(12.5, 56.0, 15.0, 9.4)]

const FY := 0.2          # floor top inside
const CY := 3.3          # ceiling
const STOREY := 3.6      # the ground storey's height outside (string course)
const ROOF := 9.2        # roof slab top
const PATCH_FEE := 30
const PATCH_ENERGY := 15.0
const SLEEP_FROM := 6    # Ferro sleeps 06-11 (cast.gd round)
const SLEEP_TO := 11
const INSIDE_RADIUS := 9.0
const INSIDE_AMBIENT := Vector3(0.085, 0.085, 0.095)
const OUTSIDE_AMBIENT := Vector3(0.15, 0.13, 0.21)   # kiln.gd AMBIENTS[SUMP]

## Rooms: [x0, z0, x1, z1, floor, wall below the split, wall above, split height].
const ROOMS := {
	"waiting": [0.25, 0.25, 6.0, 4.5, "vinyl", "dado", "plaster", 1.1],
	"surgery": [6.2, 0.25, 13.75, 4.5, "floor", "tile", "plaster_s", 2.0],
	"reprint": [4.45, 4.7, 13.75, 8.75, "floor", "tile", "concrete_in", 2.4],
	"cot": [0.25, 4.7, 4.25, 8.75, "vinyl", "plaster_c", "plaster_c", 1.0],
}
## Openings through walls: [axis the wall is thin along, its span c0..c1 on that axis, a0..a1 along the wall,
## y0..y1, kind]. "door" has a threshold, "hole" a sill.
const OPENINGS := [
	["z", 0.0, 0.25, 1.1, 2.1, FY, 2.3, "door"],          # street door
	["z", 0.0, 0.25, 3.4, 5.0, 1.2, 2.2, "hole"],         # waiting room window (frosted, barred)
	["z", 0.0, 0.25, 8.4, 12.4, 1.3, 2.7, "hole"],        # surgery glass block
	["x", 6.0, 6.2, 1.1, 2.1, 1.05, 1.75, "hole"],        # the hatch
	["x", 6.0, 6.2, 3.3, 4.3, FY, 2.3, "door"],           # waiting room -> surgery
	["z", 4.5, 4.7, 11.4, 12.4, FY, 2.3, "door"],         # surgery -> reprint room
	["x", 4.25, 4.45, 7.4, 8.4, FY, 2.3, "door"],         # reprint room -> Ferro's cot
]
## Inside lights (local position, colour, strength, in the island pool too).
const INSIDE := [
	[Vector3(3.1, 3.12, 2.4), Color(0.86, 0.92, 0.95), 0.6, true],      # 0 waiting room tube
	[Vector3(10.35, 2.35, 2.3), Color(1.0, 0.95, 0.86), 1.05, true],    # 1 the big lamp (switch)
	[Vector3(7.6, 3.12, 1.2), Color(0.84, 0.9, 0.95), 0.42, true],      # 2 surgery tube
	[Vector3(8.8, 3.12, 6.6), Color(0.76, 0.95, 0.86), 0.62, false],    # 3 reprint tube (stutters; not pooled)
	[Vector3(8.2, 1.4, 7.6), Color(0.62, 0.74, 0.36), 0.55, true],      # 4 the tank's glow
	[Vector3(11.0, 1.25, 7.6), Color(1.0, 0.6, 0.25), 0.32, true],      # 5 the chip reader
	[Vector3(2.2, 2.55, 6.5), Color(1.0, 0.72, 0.42), 0.55, true],      # 6 cot bulb
	[Vector3(3.0, 1.1, 5.1), Color(1.0, 0.35, 0.12), 0.22, true],       # 7 the hotplate
	[Vector3(12.3, 1.6, 1.5), Color(0.5, 0.95, 0.6), 0.14, true],       # 8 the monitor
	[Vector3(10.4, 2.0, 0.6), Color(1.0, 0.85, 0.6), 0.18, true],       # 9 behind the glass block
]

var world: Node3D
var root: Node3D
var kit := Kit.new()
var mats := {}
var tiles := {}
var inside_keys: Array = []
var outside_keys: Array = []
var body: StaticBody3D            # walls, floor and the solid furniture
var F := Transform3D.IDENTITY      # the current prop frame (local to root)
var spots := {}
var light_on: Array = []          # per INSIDE light: 1 lit, 0 off (the switch, the stutter)
var pool_index: Array = []        # per INSIDE light: its index in the island pool, or -1
var door_pivot: Node3D
var door_open := false
var tv_until := 0.0
var fx := RandomNumberGenerator.new()
var stutter := 0.0
var built_tris := 0


# --- frame -----------------------------------------------------------------------------------------

func _frame() -> Transform3D:
	var a := deg_to_rad(Plan.KILN_ANGLE)
	var b := Basis(Vector3(cos(a), 0.0, sin(a)), Vector3.UP, Vector3(-sin(a), 0.0, cos(a)))
	return Transform3D(b, Plan.kiln_world(LOT.x, LOT.y, 0.0))


## A world point of a local one.
func W(p: Vector3) -> Vector3:
	return root.transform * p


## Vector4(world x, y, z, heading) for a body standing at local p facing local direction f (x, z).
func S(p: Vector3, f: Vector2) -> Vector4:
	var q := W(p)
	var d := root.transform.basis * Vector3(f.x, 0.0, f.y)
	return Vector4(q.x, q.y, q.z, atan2(d.x, d.z))


## The same for the player's own yaw (player.gd looks down -Z): main.gd puts rotation.y straight from it.
func P(p: Vector3, f: Vector2) -> Vector4:
	var q := W(p)
	var d := root.transform.basis * Vector3(f.x, 0.0, f.y)
	return Vector4(q.x, q.y, q.z, atan2(-d.x, -d.z))


func _at(p: Vector3, facing := Vector2(0, 1)) -> void:
	F = Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.y)), p)


func cb(key: String, c: Vector3, size: Vector3, bev := 0.02, tile := 0.5, extra := Basis.IDENTITY) -> void:
	kit.cbox(key, F * c, size, bev, F.basis * extra, tile)


func bx(key: String, c: Vector3, size: Vector3, tile := 0.5, skip := []) -> void:
	kit.box(key, F * c, size, tile, skip, F.basis, 1.0)


func ln(key: String, base: Vector3, prof: Array, sides := 10, extra := Basis.IDENTITY, caps := true) -> void:
	kit.lathe(key, F * base, prof, sides, F.basis * extra, caps, caps)


func rd(key: String, a: Vector3, b: Vector3, r: float, sides := 6) -> void:
	kit.rod(key, F * a, F * b, r, sides)


func pn(key: String, c: Vector3, n: Vector3, right: Vector3, wd: float, ht: float, uv := Rect2(0, 0, 1, 1)) -> void:
	kit.panel(key, F * c, F.basis * n, F.basis * right, wd, ht, uv)


# --- materials ---------------------------------------------------------------------------------------

func _mat(key: String, tex: Texture2D, tile: float, inside: bool, tint := Color.WHITE, emission := 0.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = world.SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("uv_scale", Vector2.ONE)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("fog_color", world.FOG)
	m.set_shader_parameter("ambient", INSIDE_AMBIENT if inside else OUTSIDE_AMBIENT)
	mats[key] = m
	tiles[key] = tile
	(inside_keys if inside else outside_keys).append(key)


static func _white() -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	return ImageTexture.create_from_image(img)


func _materials() -> void:
	var white := _white()
	var I := func(name: String, kind: String, col: Color) -> Texture2D: return ITex.get_tex("clinic_" + name, kind, col)
	# Inside.
	_mat("vinyl", CTex.get_tex("vinyl"), 3.0, true)
	_mat("floor", CTex.get_tex("floor"), 2.4, true)
	_mat("tile", CTex.get_tex("tile"), 1.2, true)
	_mat("dado", I.call("dado", "plaster", Color(0.33, 0.39, 0.37)), 3.0, true)
	_mat("plaster", I.call("plaster", "plaster", Color(0.56, 0.55, 0.5)), 3.0, true)
	_mat("plaster_s", I.call("plaster_s", "plaster", Color(0.5, 0.52, 0.5)), 3.0, true)
	_mat("plaster_c", I.call("plaster_c", "plaster", Color(0.52, 0.47, 0.37)), 3.0, true)
	_mat("ceiling", I.call("ceiling", "concrete", Color(0.42, 0.41, 0.39)), 3.0, true)
	_mat("concrete_in", I.call("concrete_in", "concrete", Color(0.38, 0.38, 0.36)), 3.0, true)
	_mat("steel", I.call("steel", "metal", Color(0.62, 0.64, 0.64)), 1.0, true)
	_mat("steel_dark", I.call("steel_dark", "metal", Color(0.27, 0.28, 0.29)), 1.0, true)
	_mat("cabinet", I.call("cabinet", "metal", Color(0.5, 0.55, 0.51)), 1.0, true)
	_mat("chair", I.call("chair", "plastic", Color(0.5, 0.41, 0.32)), 1.0, true)
	_mat("chair_b", I.call("chair_b", "plastic", Color(0.34, 0.4, 0.42)), 1.0, true)
	_mat("plastic_white", I.call("plastic_white", "plastic", Color(0.7, 0.7, 0.66)), 1.0, true)
	_mat("pad", I.call("pad", "plastic", Color(0.2, 0.25, 0.25)), 1.0, true)
	_mat("rubber", I.call("rubber", "plastic", Color(0.09, 0.09, 0.09)), 1.0, true)
	_mat("sheet", I.call("sheet", "sheet", Color(0.7, 0.7, 0.66)), 1.0, true)
	_mat("blanket", I.call("blanket", "fabric", Color(0.3, 0.31, 0.23)), 1.0, true)
	_mat("jacket", I.call("jacket", "fabric", Color(0.18, 0.21, 0.28)), 1.0, true)
	_mat("wood", I.call("wood", "grain", Color(0.42, 0.32, 0.22)), 1.0, true)
	_mat("rust", I.call("rust", "rust", Color(0.4, 0.27, 0.18)), 1.0, true)
	_mat("glass_dark", I.call("glass_dark", "glass", Color(0.2, 0.24, 0.24)), 1.0, true)
	_mat("bag", I.call("bag", "plastic", Color(0.72, 0.76, 0.68)), 1.0, true)
	_mat("bottle", I.call("bottle", "glass", Color(0.24, 0.3, 0.2)), 1.0, true)
	_mat("drum", I.call("drum", "metal", Color(0.3, 0.34, 0.3)), 1.0, true)
	_mat("jar", I.call("jar", "glass", Color(0.5, 0.55, 0.42)), 1.0, true, Color(1, 1, 1), 0.25)
	_mat("flesh", I.call("flesh", "plastic", Color(0.58, 0.48, 0.42)), 1.0, true)
	_mat("posters", CTex.get_tex("posters"), 0.0, true)
	_mat("keep", CTex.get_tex("keepsakes"), 0.0, true)
	_mat("screen", CTex.get_tex("screen"), 0.0, true)
	_mat("fluid", CTex.get_tex("fluid"), 0.0, true)
	_mat("chip", CTex.get_tex("chip"), 0.0, true)
	_mat("tv", CTex.get_tex("tv_dead"), 0.0, true)
	_mat("glassblock_in", CTex.get_tex("glassblock"), 0.0, true, Color(0.9, 0.85, 0.75))
	_mat("frost", I.call("frost", "glass", Color(0.45, 0.5, 0.5)), 0.0, true, Color(1, 1, 1), 0.12)
	_mat("lamp_face", white, 0.0, true, Color(1.0, 0.96, 0.88), 1.0)
	_mat("tube", white, 0.0, true, Color(0.86, 0.92, 0.95), 1.0)
	_mat("tube_r", white, 0.0, true, Color(0.76, 0.95, 0.86), 1.0)
	_mat("bulb", white, 0.0, true, Color(1.0, 0.75, 0.45), 1.0)
	_mat("hot", white, 0.0, true, Color(1.0, 0.32, 0.1), 0.9)
	# Outside.
	_mat("ext_render", I.call("ext_render", "concrete", Color(0.34, 0.32, 0.29)), 3.0, false)
	var fac: Texture2D = null
	var defs = world.island.get("defs") if world.island != null else null
	if defs is Dictionary and defs.has("facade14"):
		fac = defs["facade14"]["tex"]
	_mat("facade", fac if fac != null else I.call("facade", "concrete", Color(0.36, 0.33, 0.3)), 5.0, false)
	_mat("roof", I.call("roof", "concrete", Color(0.26, 0.25, 0.24)), 3.0, false)
	_mat("ext_metal", I.call("ext_metal", "metal", Color(0.3, 0.3, 0.3)), 1.0, false)
	_mat("ext_rust", I.call("ext_rust", "rust", Color(0.38, 0.26, 0.18)), 1.0, false)
	_mat("ext_bag", I.call("ext_bag", "plastic", Color(0.12, 0.12, 0.12)), 1.0, false)
	_mat("sign", CTex.get_tex("sign"), 0.0, false)
	_mat("fascia", CTex.get_tex("fascia"), 0.0, false)
	_mat("glassblock", CTex.get_tex("glassblock"), 0.0, false, Color(0.95, 0.88, 0.75))
	_mat("frost_out", I.call("frost", "glass", Color(0.45, 0.5, 0.5)), 0.0, false, Color(1, 1, 1), 0.18)
	_mat("door_leaf", Doors.leaf("flat", Color(1.0, 0.6, 0.2)), 0.0, false)
	_mat("door_frame", Doors.steel(), 1.0, false)
	_mat("door_bar", Doors.white(), 0.0, false, Color(1.0, 0.66, 0.3), 1.0)
	_mat("cam_led", white, 0.0, false, Color(1.0, 0.15, 0.1), 1.0)


# --- build -------------------------------------------------------------------------------------------

func build(w: Node3D) -> void:
	world = w
	name = "Story_clinic"
	fx.seed = 0x7e44
	root = Node3D.new()
	root.name = "Clinic"
	add_child(root)
	root.transform = _frame()
	body = StaticBody3D.new()
	body.name = "ClinicBody"
	root.add_child(body)
	for L in INSIDE:
		light_on.append(1.0)
		pool_index.append(-1)
	_materials()
	_shell()
	for id in ROOMS:
		_room(ROOMS[id])
	_reveals()
	_collision()
	_outside()
	_waiting()
	_surgery()
	_reprint()
	_cot()
	built_tris = kit.tris
	var all := {}
	for k in mats:
		all[k] = mats[k]
	kit.commit(root, all, "c_")
	_door()
	_spots()
	# Outside lights go into the pool now, before Kiln hands its lights out.
	_pool(Vector3(5.9, 3.5, -0.95), Color(0.88, 0.92, 0.95), 0.55)   # the cross sign
	_pool(Vector3(2.9, 2.6, -0.9), Color(1.0, 0.62, 0.28), 0.4)      # fascia over the door
	_pool(Vector3(10.4, 2.0, -0.7), Color(1.0, 0.82, 0.55), 0.22)    # glass block spill
	if OS.get_environment("LOWLIGHT_STORY_STATS") != "":
		print("clinic: %d triangles, %d materials" % [built_tris, mats.size()])


func _pool(p: Vector3, col: Color, s: float) -> int:
	if world.island == null:
		return -1
	world.island._light(W(p), col, s)
	return world.island.lights_pos.size() - 1


## After the island pool is complete: the outside materials take the nearest lights (as Kiln's batches do), the
## inside lights join the pool for the body and the per-pixel lights, and the inside materials get their own list.
func light(_w: Node3D) -> void:
	var centre := W(Vector3(WIDTH / 2.0, 2.0, DEPTH / 2.0))
	if world.island != null:
		var found: Array = []
		var lp: Array = world.island.lights_pos
		var lc: Array = world.island.lights_col
		for i in lp.size():
			var d := Vector2(lp[i].x - centre.x, lp[i].z - centre.z).length()
			if d < 90.0:
				found.append([d, lp[i], lc[i]])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var p := PackedVector3Array()
		var c := PackedVector3Array()
		p.resize(world.MAX_LIGHTS)
		c.resize(world.MAX_LIGHTS)
		for i in mini(found.size(), world.MAX_LIGHTS):
			p[i] = found[i][1]
			c[i] = found[i][2]
		for k in outside_keys:
			var m: ShaderMaterial = mats[k]
			m.set_shader_parameter("light_pos", p)
			m.set_shader_parameter("light_col", c)
			m.set_shader_parameter("light_count", mini(found.size(), world.MAX_LIGHTS))
		for i in INSIDE.size():
			if INSIDE[i][3]:
				pool_index[i] = _pool(INSIDE[i][0], INSIDE[i][1], INSIDE[i][2])
	_push_inside()


func _push_inside() -> void:
	var p := PackedVector3Array()
	var c := PackedVector3Array()
	p.resize(world.MAX_LIGHTS)
	c.resize(world.MAX_LIGHTS)
	for i in INSIDE.size():
		var col: Color = INSIDE[i][1]
		p[i] = W(INSIDE[i][0])
		c[i] = Vector3(col.r, col.g, col.b) * float(INSIDE[i][2]) * float(light_on[i])
	for k in inside_keys:
		var m: ShaderMaterial = mats[k]
		m.set_shader_parameter("light_pos", p)
		m.set_shader_parameter("light_col", c)
		m.set_shader_parameter("light_count", INSIDE.size())
		m.set_shader_parameter("light_radius", INSIDE_RADIUS)


## Switches an inside light; `pooled` also updates the island pool (and has the per-pixel picker re-read it).
func _set_light(i: int, on: float, pooled := true) -> void:
	light_on[i] = on
	_push_inside()
	if pooled and pool_index[i] >= 0 and world.island != null:
		var col: Color = INSIDE[i][1]
		world.island.lights_col[pool_index[i]] = Vector3(col.r, col.g, col.b) * float(INSIDE[i][2]) * on
		var lg = world.get("lighting")
		if lg != null and "pool_size" in lg:
			lg.pool_size = -1


# --- the shell -----------------------------------------------------------------------------------------

## A wall face: from `o` along `along` for `length`, y0..y1, facing n; holes [a0, a1, y0, y1]; the texture is `lo`
## below `split` and `hi` above, mapped on the local frame.
func _face(lo: String, hi: String, split: float, o: Vector3, along: Vector3, length: float, y0: float, y1: float,
		n: Vector3, holes: Array) -> void:
	var a_cuts := [0.0, length]
	var y_cuts := [y0, y1]
	if split > y0 and split < y1:
		y_cuts.append(split)
	for h in holes:
		for a in [h[0], h[1]]:
			if a > 0.0 and a < length:
				a_cuts.append(a)
		for y in [h[2], h[3]]:
			if y > y0 and y < y1:
				y_cuts.append(y)
	a_cuts = _fine(a_cuts, 1.0)
	y_cuts = _fine(y_cuts, 1.0)
	for i in a_cuts.size() - 1:
		for j in y_cuts.size() - 1:
			var am: float = (a_cuts[i] + a_cuts[i + 1]) / 2.0
			var ym: float = (y_cuts[j] + y_cuts[j + 1]) / 2.0
			var cut := false
			for h in holes:
				if am > h[0] and am < h[1] and ym > h[2] and ym < h[3]:
					cut = true
			if cut:
				continue
			var key := lo if ym < split else hi
			var t: float = tiles[key]
			var q: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for cc in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var p: Vector3 = o + along * float(a_cuts[cc[0]]) + Vector3(0.0, float(y_cuts[cc[1]]) - o.y, 0.0)
				q.append(p)
				var u := (p.x * absf(along.x) + p.z * absf(along.z))
				uv.append(Vector2(u / t, -p.y / t) if t > 0.0 else Vector2(float(a_cuts[cc[0]]) / length, 1.0 - (p.y - y0) / (y1 - y0)))
			kit.quad(key, q[0], q[1], q[2], q[3], uv[0], uv[1], uv[2], uv[3], n)


## Sorted cuts with no span longer than `step`.
static func _fine(cuts: Array, step: float) -> Array:
	cuts.sort()
	var out: Array = []
	for i in cuts.size():
		if i > 0:
			var a: float = cuts[i - 1]
			var b: float = cuts[i]
			if b - a < 0.002:
				continue
			var n := ceili((b - a) / step)
			for k in range(1, n):
				out.append(a + (b - a) * float(k) / float(n))
		out.append(cuts[i])
	return out


## Holes in the wall face on plane `axis` = c, along its other axis.
func _holes(axis: String, c: float) -> Array:
	var out: Array = []
	for o in OPENINGS:
		if o[0] == axis and c >= float(o[1]) - 0.01 and c <= float(o[2]) + 0.01:
			out.append([o[3], o[4], o[5], o[6]])
	return out


## A flat grid (floor facing up or ceiling facing down) over x0..x1, z0..z1 at y.
func _flat(key: String, x0: float, z0: float, x1: float, z1: float, y: float, n: Vector3) -> void:
	var xs := _fine([x0, x1], 1.0)
	var zs := _fine([z0, z1], 1.0)
	var t: float = tiles[key]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var q := [Vector3(xs[i], y, zs[j]), Vector3(xs[i + 1], y, zs[j]), Vector3(xs[i + 1], y, zs[j + 1]), Vector3(xs[i], y, zs[j + 1])]
			var uv: Array[Vector2] = []
			for p: Vector3 in q:
				uv.append(Vector2(p.x / t, p.z / t))
			kit.quad(key, q[0], q[1], q[2], q[3], uv[0], uv[1], uv[2], uv[3], n)


func _room(r: Array) -> void:
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	var lo: String = r[5]
	var hi: String = r[6]
	var split: float = r[7]
	_flat(r[4], x0, z0, x1, z1, FY, Vector3.UP)
	_flat("ceiling", x0, z0, x1, z1, CY, Vector3.DOWN)
	# Holes are given in the local frame's own coordinates along the wall: shift them to the face's start.
	var sh := func(hs: Array, start: float) -> Array:
		var out: Array = []
		for h in hs:
			out.append([h[0] - start, h[1] - start, h[2], h[3]])
		return out
	_face(lo, hi, split, Vector3(x0, FY, z0), Vector3.RIGHT, x1 - x0, FY, CY, Vector3.BACK, sh.call(_holes("z", z0), x0))
	_face(lo, hi, split, Vector3(x0, FY, z1), Vector3.RIGHT, x1 - x0, FY, CY, Vector3.FORWARD, sh.call(_holes("z", z1), x0))
	_face(lo, hi, split, Vector3(x0, FY, z0), Vector3.BACK, z1 - z0, FY, CY, Vector3.RIGHT, sh.call(_holes("x", x0), z0))
	_face(lo, hi, split, Vector3(x1, FY, z0), Vector3.BACK, z1 - z0, FY, CY, Vector3.LEFT, sh.call(_holes("x", x1), z0))
	# A skirting strip along the foot of every wall.
	var sk := "steel_dark" if lo == "tile" else "wood"
	for e in [[Vector3((x0 + x1) / 2.0, FY + 0.05, z0 + 0.01), Vector3(x1 - x0, 0.1, 0.02)], [Vector3((x0 + x1) / 2.0, FY + 0.05, z1 - 0.01), Vector3(x1 - x0, 0.1, 0.02)],
			[Vector3(x0 + 0.01, FY + 0.05, (z0 + z1) / 2.0), Vector3(0.02, 0.1, z1 - z0)], [Vector3(x1 - 0.01, FY + 0.05, (z0 + z1) / 2.0), Vector3(0.02, 0.1, z1 - z0)]]:
		_skirt(sk, e[0], e[1])


## A skirting strip, broken where a doorway crosses it.
func _skirt(key: String, c: Vector3, size: Vector3) -> void:
	var along_x := size.x > size.z
	var a0 := (c.x if along_x else c.z) - (size.x if along_x else size.z) / 2.0
	var a1 := a0 + (size.x if along_x else size.z)
	var plane := c.z if along_x else c.x
	var cuts := [a0, a1]
	var doors: Array = []
	for o in OPENINGS:
		if o[7] == "door" and o[0] == ("z" if along_x else "x") and plane >= float(o[1]) - 0.05 and plane <= float(o[2]) + 0.05:
			doors.append([o[3], o[4]])
			cuts.append(clampf(o[3], a0, a1))
			cuts.append(clampf(o[4], a0, a1))
	cuts.sort()
	for i in cuts.size() - 1:
		var m: float = (cuts[i] + cuts[i + 1]) / 2.0
		var gone := false
		for d in doors:
			if m > d[0] and m < d[1]:
				gone = true
		if gone or cuts[i + 1] - cuts[i] < 0.01:
			continue
		var cc := Vector3(m, c.y, c.z) if along_x else Vector3(c.x, c.y, m)
		var ss := Vector3(cuts[i + 1] - cuts[i], size.y, size.z) if along_x else Vector3(size.x, size.y, cuts[i + 1] - cuts[i])
		kit.box(key, cc, ss, 0.5)


## The inner faces of every opening: jambs, head, and a sill or a threshold.
func _reveals() -> void:
	for o in OPENINGS:
		var ax: String = o[0]
		var c0: float = o[1]
		var c1: float = o[2]
		var a0: float = o[3]
		var a1: float = o[4]
		var y0: float = o[5]
		var y1: float = o[6]
		var outer := c0 == 0.0
		var key := "plaster" if not outer else "ext_render"
		var mid := (c0 + c1) / 2.0
		var thick := c1 - c0
		var P := func(a: float, y: float, c: float) -> Vector3:
			return Vector3(a, y, c) if ax == "z" else Vector3(c, y, a)
		var ad := Vector3.RIGHT if ax == "z" else Vector3.BACK
		for side in [[a0, ad], [a1, -ad]]:
			var cen: Vector3 = P.call(side[0], (y0 + y1) / 2.0, mid)
			var sz := Vector3(0.001, y1 - y0, thick) if ax == "z" else Vector3(thick, y1 - y0, 0.001)
			kit.panel(key, cen, side[1], Vector3.BACK if ax == "z" else Vector3.RIGHT, thick, y1 - y0, Rect2(0, 0, thick / 3.0, (y1 - y0) / 3.0))
		var top: Vector3 = P.call((a0 + a1) / 2.0, y1, mid)
		kit.panel(key, top, Vector3.DOWN, ad, a1 - a0, thick, Rect2(0, 0, (a1 - a0) / 3.0, thick / 3.0))
		var bot: Vector3 = P.call((a0 + a1) / 2.0, y0 + (0.004 if o[7] == "door" else 0.0), mid)
		kit.panel("floor" if o[7] == "door" else "steel_dark" if not outer else "ext_metal", bot, Vector3.UP, ad, a1 - a0, thick + (0.0 if o[7] != "door" else 0.04),
			Rect2(0, 0, (a1 - a0) / 2.4, thick / 2.4))


## The outside: render on the ground storey, the Sump's facade above, a string course, cornice, roof and parapet.
func _shell() -> void:
	_face("ext_render", "facade", STOREY, Vector3(0, 0, 0), Vector3.RIGHT, WIDTH, 0.0, ROOF, Vector3.FORWARD, _holes("z", 0.0))
	_face("ext_render", "facade", STOREY, Vector3(0, 0, DEPTH), Vector3.RIGHT, WIDTH, 0.0, ROOF, Vector3.BACK, [])
	_face("ext_render", "facade", STOREY, Vector3(0, 0, 0), Vector3.BACK, DEPTH, 0.0, ROOF, Vector3.LEFT, [])
	_face("ext_render", "facade", STOREY, Vector3(WIDTH, 0, 0), Vector3.BACK, DEPTH, 0.0, ROOF, Vector3.RIGHT, [])
	_flat("roof", 0.0, 0.0, WIDTH, DEPTH, ROOF, Vector3.UP)
	# String course over the ground storey, cornice and parapet.
	kit.box("ext_render", Vector3(WIDTH / 2.0, STOREY - 0.09, -0.08), Vector3(WIDTH + 0.12, 0.18, 0.16), 3.0, ["-y"])
	kit.box("ext_render", Vector3(WIDTH / 2.0, ROOF - 0.1, -0.1), Vector3(WIDTH + 0.2, 0.2, 0.2), 3.0)
	for e in [[Vector3(WIDTH / 2.0, ROOF + 0.25, 0.1), Vector3(WIDTH, 0.5, 0.2)], [Vector3(WIDTH / 2.0, ROOF + 0.25, DEPTH - 0.1), Vector3(WIDTH, 0.5, 0.2)],
			[Vector3(0.1, ROOF + 0.25, DEPTH / 2.0), Vector3(0.2, 0.5, DEPTH)], [Vector3(WIDTH - 0.1, ROOF + 0.25, DEPTH / 2.0), Vector3(0.2, 0.5, DEPTH)]]:
		kit.box("roof", e[0], e[1], 3.0, ["-y"])
	kit.box("ext_metal", Vector3(WIDTH / 2.0, ROOF + 0.52, 0.1), Vector3(WIDTH, 0.04, 0.24), 1.0)
	# The slab the rooms stand on, seen at the door: a step.
	kit.box("ext_render", Vector3(1.6, 0.1, -0.28), Vector3(1.5, FY, 0.56), 1.0, ["-y"])


func _collision() -> void:
	# Floor slab and the storeys above.
	_solid(Vector3(WIDTH / 2.0, FY / 2.0, DEPTH / 2.0), Vector3(WIDTH, FY, DEPTH))
	_solid(Vector3(WIDTH / 2.0, (CY + ROOF) / 2.0, DEPTH / 2.0), Vector3(WIDTH, ROOF - CY, DEPTH))
	_solid(Vector3(1.6, 0.1, -0.28), Vector3(1.5, FY, 0.56))
	# Walls: each wall's span minus its doorways, full height.
	var walls := [["z", 0.0, 0.25, 0.0, WIDTH], ["z", DEPTH - 0.25, DEPTH, 0.0, WIDTH], ["x", 0.0, 0.25, 0.0, DEPTH],
		["x", WIDTH - 0.25, WIDTH, 0.0, DEPTH], ["x", 6.0, 6.2, 0.25, 4.5], ["z", 4.5, 4.7, 0.25, WIDTH - 0.25],
		["x", 4.25, 4.45, 4.7, DEPTH - 0.25]]
	for wl in walls:
		var cuts := [float(wl[3]), float(wl[4])]
		var gaps: Array = []
		for o in OPENINGS:
			if o[7] == "door" and o[0] == wl[0] and absf(float(o[1]) - float(wl[1])) < 0.05:
				gaps.append([o[3], o[4]])
				cuts.append(o[3])
				cuts.append(o[4])
		cuts.sort()
		for i in cuts.size() - 1:
			var m: float = (cuts[i] + cuts[i + 1]) / 2.0
			var gone := false
			for g in gaps:
				if m > g[0] and m < g[1]:
					gone = true
			var span: float = cuts[i + 1] - cuts[i]
			var t: float = float(wl[2]) - float(wl[1])
			var c: float = (float(wl[1]) + float(wl[2])) / 2.0
			if gone:   # over the doorway
				var top := 2.3
				var p := Vector3(m, (top + CY) / 2.0, c) if wl[0] == "z" else Vector3(c, (top + CY) / 2.0, m)
				_solid(p, Vector3(span, CY - top, t) if wl[0] == "z" else Vector3(t, CY - top, span))
				continue
			if span < 0.01:
				continue
			var p := Vector3(m, CY / 2.0, c) if wl[0] == "z" else Vector3(c, CY / 2.0, m)
			_solid(p, Vector3(span, CY, t) if wl[0] == "z" else Vector3(t, CY, span))


func _solid(c: Vector3, size: Vector3, into: StaticBody3D = null) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = c
	(into if into != null else body).add_child(cs)


## A solid box in the current prop frame (into the shared body).
func sol(c: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = F * Transform3D(Basis.IDENTITY, c)
	body.add_child(cs)


## A usable thing in the current prop frame: a StaticBody3D of its own (solid: layer 1, else layer 2 only, walked
## through) carrying the prompt, action and tip metas.
func use(c: Vector3, size: Vector3, prompt: Callable, action: Callable, tip := "use", solid := false) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1 if solid else 2
	b.collision_mask = 0
	b.transform = F * Transform3D(Basis.IDENTITY, c)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.set_meta("prompt", prompt)
	b.set_meta("action", action)
	b.set_meta("tip", tip)
	root.add_child(b)
	return b


func _key() -> String:
	return Game.prompt_key("interact")


func _say(text: String) -> void:
	Game.message.emit(text)


static func _hour() -> int:
	return int(Game.minutes / 60.0) % 24


static func ferro_asleep() -> bool:
	var h := _hour()
	return h >= SLEEP_FROM and h < SLEEP_TO


## Ferro's patch-up: takes `fee` from the wallet and gives PATCH_ENERGY energy back. Returns false (and says why)
## when the wallet is short. Called by the operating chair; the health system (GAMEPLAY.md "Body") can call it with
## its own fee (0 for a retainer's free patch-up) and add healing beside it.
func patch_up(fee := PATCH_FEE) -> bool:
	if Game.credits < fee:
		_say("Ferro looks at your wallet, then at the door. A patch-up is %d cr, cash." % fee)
		return false
	Game.credits -= fee
	var before := Game.energy
	Game.energy = minf(100.0, Game.energy + PATCH_ENERGY)
	var got := int(round(Game.energy - before))
	_say("Ferro swabs, staples and jabs you with something warm. Energy +%d.%s" % [got, (" -%d cr" % fee) if fee > 0 else ""])
	Game.save_game()
	return true


# --- outside --------------------------------------------------------------------------------------------

func _outside() -> void:
	_at(Vector3.ZERO)
	# The cross sign on its bracket, out over the pavement: two lit arms, a dark steel edge.
	var sc := Vector3(5.9, 3.5, -0.75)
	var k := (112.0 / 256.0) / 0.9
	for arm in [[0.3, 0.9], [0.9, 0.3]]:
		var aw: float = arm[0]
		var ah: float = arm[1]
		cb("ext_metal", sc, Vector3(0.16, ah + 0.04, aw + 0.04), 0.015)
		for side in [-1.0, 1.0]:
			var uv := Rect2(0.5 - aw / 2.0 * k, 0.42 - ah / 2.0 * k, aw * k, ah * k)
			pn("sign", sc + Vector3(side * 0.082, 0, 0), Vector3(side, 0, 0), Vector3(0, 0, -side), aw, ah, uv)
	rd("ext_metal", Vector3(5.9, 3.95, -0.04), Vector3(5.9, 3.95, -0.6), 0.025)
	rd("ext_metal", Vector3(5.9, 3.05, -0.04), Vector3(5.9, 3.05, -0.6), 0.025)
	rd("ext_metal", Vector3(5.9, 3.95, -0.6), Vector3(5.9, 3.05, -0.3), 0.018)
	cb("ext_metal", Vector3(5.9, 3.5, -0.03), Vector3(0.2, 1.1, 0.06), 0.01)
	# Fascia lightbox over the door and window, canopy over the door.
	cb("ext_metal", Vector3(3.05, 3.1, -0.11), Vector3(4.9, 0.66, 0.2), 0.02)
	pn("fascia", Vector3(3.05, 3.1, -0.215), Vector3(0, 0, -1), Vector3(1, 0, 0), 4.76, 0.54)
	cb("ext_metal", Vector3(1.6, 2.62, -0.45), Vector3(1.7, 0.06, 0.9), 0.015)
	for x in [0.85, 2.35]:
		rd("ext_metal", Vector3(x, 2.6, -0.88), Vector3(x, 3.05, -0.02), 0.02)
	# Intercom and camera.
	cb("ext_metal", Vector3(2.45, 1.35, -0.03), Vector3(0.16, 0.26, 0.06), 0.01)
	cb("cam_led", Vector3(2.45, 1.44, -0.065), Vector3(0.025, 0.025, 0.01), 0.004)
	cb("ext_metal", Vector3(0.6, 2.95, -0.1), Vector3(0.1, 0.06, 0.2), 0.01)
	cb("ext_metal", Vector3(0.6, 2.88, -0.28), Vector3(0.14, 0.12, 0.26), 0.02, 0.5, Basis(Vector3.RIGHT, deg_to_rad(18)))
	cb("cam_led", Vector3(0.66, 2.88, -0.41), Vector3(0.02, 0.02, 0.01), 0.004)
	# The waiting room window: frosted, four bars outside, a sill.
	pn("frost_out", Vector3(4.2, 1.7, 0.12), Vector3(0, 0, -1), Vector3(1, 0, 0), 1.6, 1.0)
	for i in 5:
		rd("ext_metal", Vector3(3.5 + i * 0.35, 1.18, -0.06), Vector3(3.5 + i * 0.35, 2.22, -0.06), 0.014)
	cb("ext_metal", Vector3(4.2, 1.18, -0.06), Vector3(1.7, 0.03, 0.05), 0.008)
	cb("ext_metal", Vector3(4.2, 2.22, -0.06), Vector3(1.7, 0.03, 0.05), 0.008)
	cb("ext_render", Vector3(4.2, 1.16, -0.05), Vector3(1.8, 0.06, 0.14), 0.01, 1.0)
	# The glass block, lit from inside (both faces).
	pn("glassblock", Vector3(10.4, 2.0, 0.1), Vector3(0, 0, -1), Vector3(1, 0, 0), 4.0, 1.4)
	pn("glassblock_in", Vector3(10.4, 2.0, 0.15), Vector3(0, 0, 1), Vector3(-1, 0, 0), 4.0, 1.4)
	cb("ext_render", Vector3(10.4, 1.26, -0.06), Vector3(4.1, 0.06, 0.14), 0.01, 1.0)
	# Pipes: a downpipe, a waste stack, a cable bundle along the string course.
	rd("ext_rust", Vector3(13.82, 0.0, -0.1), Vector3(13.82, ROOF + 0.3, -0.1), 0.07, 8)
	for y in [1.0, 4.0, 7.0]:
		cb("ext_metal", Vector3(13.82, y, -0.04), Vector3(0.2, 0.05, 0.1), 0.01)
	rd("ext_metal", Vector3(0.1, 3.42, -0.06), Vector3(13.6, 3.42, -0.06), 0.03)
	rd("ext_metal", Vector3(0.1, 3.36, -0.07), Vector3(13.6, 3.36, -0.07), 0.02)
	rd("ext_metal", Vector3(7.4, 3.42, -0.06), Vector3(7.4, 2.8, -0.06), 0.02)
	cb("ext_metal", Vector3(7.4, 2.7, -0.06), Vector3(0.22, 0.26, 0.1), 0.01)
	# An AC unit over the surgery, dripping; another upstairs.
	for p in [Vector3(12.6, 4.4, -0.24), Vector3(4.0, 6.9, -0.24)]:
		cb("ext_metal", p, Vector3(0.82, 0.56, 0.42), 0.03)
		for i in 6:
			cb("ext_rust", p + Vector3(-0.3 + i * 0.12, 0, -0.215), Vector3(0.03, 0.4, 0.01), 0.004)
		cb("ext_metal", p + Vector3(0, -0.34, 0.08), Vector3(0.8, 0.04, 0.3), 0.01)
	# Bin bags and a crate against the wall by the glass block.
	_at(Vector3(13.0, 0.04, -0.45))
	for b in [[Vector3(0, 0, 0), 0.34], [Vector3(-0.5, 0, 0.1), 0.3], [Vector3(-0.25, 0.42, 0.05), 0.26], [Vector3(0.35, 0, -0.2), 0.24]]:
		var r: float = b[1]
		ln("ext_bag", b[0], [Vector2(r * 0.7, 0), Vector2(r, r * 0.4), Vector2(r * 0.9, r * 1.1), Vector2(r * 0.35, r * 1.45), Vector2(0.04, r * 1.7)], 7)
	_at(Vector3.ZERO)
	cb("wood", Vector3(11.9, 0.3, -0.35), Vector3(0.6, 0.52, 0.45), 0.02)
	# The roof: a water tank on a stand, a vent.
	_at(Vector3(10.5, ROOF, 6.0))
	for p in [Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6), Vector3(0.6, 0, 0.6)]:
		rd("ext_metal", p, p + Vector3(0, 0.9, 0), 0.04)
	ln("ext_metal", Vector3(0, 0.9, 0), [Vector2(0.85, 0), Vector2(0.9, 0.05), Vector2(0.9, 1.4), Vector2(0.8, 1.55), Vector2(0.1, 1.7)], 12)
	_at(Vector3(3.0, ROOF, 7.5))
	ln("ext_metal", Vector3.ZERO, [Vector2(0.15, 0), Vector2(0.15, 0.9), Vector2(0.3, 0.95), Vector2(0.0, 1.15)], 8)
	_at(Vector3.ZERO)


## The street door: a doors.gd leaf on a pivot at its hinge, solid, that swings in; the frame on the outer face.
func _door() -> void:
	var fk := Kit.new()
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: fk.cbox(str(m), at, dims, 0.012, Basis.IDENTITY, 1.0),
		"door_frame", "door_bar", Vector3(1.6, FY, -0.02), false, 1.0, 2.1, 0.12, 0.12, 0.2)
	fk.commit(root, {"door_frame": mats["door_frame"], "door_bar": mats["door_bar"]}, "door_")
	door_pivot = Node3D.new()
	door_pivot.name = "ClinicDoor"
	door_pivot.position = Vector3(1.12, FY, 0.12)
	root.add_child(door_pivot)
	var leaf := StaticBody3D.new()
	leaf.position = Vector3(0.49, 1.05, 0.0)
	door_pivot.add_child(leaf)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.98, 2.1, 0.06)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	leaf.add_child(cs)
	var lk := Kit.new()
	lk.box("door_leaf", Vector3.ZERO, Vector3(0.98, 2.1, 0.06), 0.0, [], Basis.IDENTITY, 1.0)
	lk.commit(leaf, {"door_leaf": mats["door_leaf"]}, "leaf_")
	leaf.set_meta("tip", "use")
	leaf.set_meta("prompt", func() -> String: return "%s: %s the door" % [_key(), "Close" if door_open else "Open"])
	leaf.set_meta("action", func() -> void: _swing(not door_open))


func _swing(open: bool) -> void:
	door_open = open
	var tw := create_tween()
	tw.tween_property(door_pivot, "rotation:y", deg_to_rad(-100.0) if open else 0.0, 0.45).set_trans(Tween.TRANS_SINE)


# --- the waiting room -------------------------------------------------------------------------------------

## A beam bench: n moulded plastic chairs on a steel rail, starting at local p, running along `along`, facing `f`.
func _bench(p: Vector3, along: Vector2, f: Vector2, n: int, key: String) -> void:
	_at(p, f)
	var sd: float = signf((F.basis.inverse() * Vector3(along.x, 0, along.y)).x)
	var pitch := 0.54
	var span := pitch * float(n)
	rd("steel_dark", Vector3(sd * 0.05, 0.36, -0.05), Vector3(sd * (span - 0.05), 0.36, -0.05), 0.03)
	for e in [sd * 0.12, sd * (span - 0.12)]:
		rd("steel_dark", Vector3(e, 0.0, -0.05), Vector3(e, 0.36, -0.05), 0.025)
		cb("steel_dark", Vector3(e, 0.015, -0.05), Vector3(0.06, 0.03, 0.5), 0.01)
	for i in n:
		var x := sd * (float(i) * pitch + pitch / 2.0)
		var seat_key := key if i != 2 else "chair_b"
		cb("steel_dark", Vector3(x, 0.39, -0.05), Vector3(0.05, 0.06, 0.3), 0.01)
		cb(seat_key, Vector3(x, 0.45, 0.02), Vector3(0.46, 0.05, 0.42), 0.02, 0.5)
		cb(seat_key, Vector3(x, 0.49, 0.22), Vector3(0.46, 0.06, 0.06), 0.025, 0.5)
		cb(seat_key, Vector3(x, 0.74, -0.2), Vector3(0.44, 0.44, 0.04), 0.02, 0.5, Basis(Vector3.RIGHT, deg_to_rad(-12)))
		rd("steel_dark", Vector3(x, 0.42, -0.12), Vector3(x, 0.6, -0.2), 0.012)
	sol(Vector3(sd * span / 2.0, 0.26, 0.0), Vector3(span, 0.52, 0.5))


func _waiting() -> void:
	# West wall: four chairs facing the door's wall; back wall: three facing the street.
	_bench(Vector3(0.6, FY, 1.25), Vector2(0, 1), Vector2(1, 0), 4, "chair")
	_bench(Vector3(1.75, FY, 4.1), Vector2(1, 0), Vector2(0, -1), 3, "chair")
	# Sit on them: the second chair of each.
	for seat in [[Vector3(0.62, FY, 2.06), Vector2(1, 0)], [Vector3(2.48, FY, 4.08), Vector2(0, -1)]]:
		_at(seat[0], seat[1])
		var b := use(Vector3(0, 0.55, 0), Vector3(0.5, 0.5, 0.5), func() -> String: return "%s: Sit and wait" % _key(),
			func() -> void: _say(_wait_line()))
		b.set_meta("gesture", "sit_idle")
		b.set_meta("gesture_first", true)
		var sp := S(seat[0] + Vector3(seat[1].x * 0.12, 0.0, seat[1].y * 0.12), seat[1])
		b.set_meta("gesture_spot", sp)
	spots["clinic_waiting"] = S(Vector3(0.74, FY, 2.06), Vector2(1, 0))   # a patient on the west bench (sit_idle)
	# A low table in the corner with a tray of old magazines and a full ashtray.
	_at(Vector3(0.7, FY, 4.1))
	cb("steel_dark", Vector3(0, 0.4, 0), Vector3(0.6, 0.03, 0.6), 0.01)
	for p in [Vector3(-0.26, 0, -0.26), Vector3(0.26, 0, -0.26), Vector3(-0.26, 0, 0.26), Vector3(0.26, 0, 0.26)]:
		rd("steel_dark", p, p + Vector3(0, 0.39, 0), 0.015)
	pn("posters", Vector3(-0.08, 0.425, 0.05), Vector3.UP, Vector3(1, 0, 0.2), 0.24, 0.3, Rect2(0.5, 0.5, 0.5, 0.5))
	pn("posters", Vector3(0.1, 0.428, -0.08), Vector3.UP, Vector3(1, 0, -0.3), 0.24, 0.3, Rect2(0, 0, 0.5, 0.5))
	ln("steel", Vector3(0.18, 0.415, 0.16), [Vector2(0.06, 0), Vector2(0.08, 0.03), Vector2(0.065, 0.035)], 8)
	for i in 5:
		rd("plastic_white", Vector3(0.18 + 0.01 * i, 0.44, 0.16 + 0.012 * i), Vector3(0.21 + 0.03 * i, 0.45, 0.13 + 0.02 * i), 0.006, 4)
	sol(Vector3(0, 0.21, 0), Vector3(0.6, 0.42, 0.6))
	# The dead TV on its bracket in the front corner, looking at the benches.
	_at(Vector3(5.55, FY, 0.65), Vector2(-0.75, 0.66).normalized())
	cb("steel_dark", Vector3(0, 2.45, -0.38), Vector3(0.12, 0.2, 0.06), 0.01)
	rd("steel_dark", Vector3(0, 2.45, -0.36), Vector3(0, 2.45, -0.18), 0.025)
	cb("rubber", Vector3(0, 2.45, 0.0), Vector3(0.72, 0.5, 0.36), 0.04)
	cb("rubber", Vector3(0, 2.45, -0.24), Vector3(0.5, 0.36, 0.14), 0.03)
	pn("tv", Vector3(0, 2.47, 0.182), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.6, 0.38)
	use(Vector3(0, 2.45, 0.0), Vector3(0.8, 0.6, 0.45), func() -> String: return "%s: Thump the TV" % _key(), _thump)
	# Posters (readable): health notice over the west bench, the reprint over the back bench, the prices by the hatch.
	_poster(Vector3(0.26, FY + 1.85, 2.45), Vector2(1, 0), 0.62, 0.62, Rect2(0, 0, 0.5, 0.5),
		"A health notice, ink and hand-drawn arrows. The script is old Sump; the body is everyone's: where to press, where not to.")
	_poster(Vector3(2.6, FY + 1.75, 4.49), Vector2(0, -1), 0.6, 0.6, Rect2(0.5, 0.5, 0.5, 0.5),
		"REPRINT, says the big line, more or less. A head, a chip at the nape, and the small print: the body is credit, the chip is you.")
	_poster(Vector3(5.99, FY + 1.6, 2.7), Vector2(-1, 0), 0.5, 0.5, Rect2(0, 0.5, 0.5, 0.5),
		"Ferro's prices, hand-corrected upward in red. Patch-up %d cr. Bodies: ask. Cash only, and not on credit." % PATCH_FEE)
	_poster(Vector3(4.6, FY + 1.75, 4.49), Vector2(0, -1), 0.44, 0.44, Rect2(0.5, 0, 0.5, 0.5),
		"A Keel Corp recruiting poster, sun-faded to a ghost. Somebody kept it anyway.")
	# The hatch from this side: a frame, a ledge with a bell, the glass slid half across.
	_at(Vector3(6.0, FY, 1.6), Vector2(-1, 0))
	for x in [-0.53, 0.53]:
		cb("steel_dark", Vector3(x, 1.2, -0.01), Vector3(0.06, 0.82, 0.06), 0.01)
	cb("steel_dark", Vector3(0, 1.58, -0.01), Vector3(1.12, 0.06, 0.06), 0.01)
	cb("steel", Vector3(0, 0.84, 0.12), Vector3(1.2, 0.04, 0.32), 0.01)
	for x in [-0.4, 0.4]:
		rd("steel_dark", Vector3(x, 0.82, 0.04), Vector3(x, 0.6, 0.02), 0.012)
	pn("glass_dark", Vector3(-0.26, 1.2, -0.1), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.52, 0.68)
	ln("steel", Vector3(0.26, 0.86, 0.14), [Vector2(0.05, 0), Vector2(0.055, 0.01), Vector2(0.04, 0.05), Vector2(0.0, 0.065)], 10)
	rd("steel_dark", Vector3(0.26, 0.925, 0.14), Vector3(0.26, 0.95, 0.14), 0.008)
	use(Vector3(0.1, 1.1, 0.12), Vector3(1.0, 0.6, 0.35), func() -> String: return "%s: Ring the bell" % _key(), _bell)
	# Water cooler with an empty jug, a dead plant, a bin by the door.
	_at(Vector3(4.35, FY, 4.15), Vector2(0, -1))
	cb("plastic_white", Vector3(0, 0.5, 0), Vector3(0.32, 1.0, 0.32), 0.03)
	cb("steel_dark", Vector3(0, 0.82, 0.165), Vector3(0.2, 0.1, 0.02), 0.005)
	ln("glass_dark", Vector3(0, 1.0, 0), [Vector2(0.06, 0), Vector2(0.13, 0.08), Vector2(0.14, 0.36), Vector2(0.06, 0.44), Vector2(0.03, 0.46)], 10)
	sol(Vector3(0, 0.5, 0), Vector3(0.34, 1.0, 0.34))
	_at(Vector3(3.0, FY, 0.55))
	ln("rust", Vector3.ZERO, [Vector2(0.14, 0), Vector2(0.18, 0.32), Vector2(0.17, 0.34)], 8)
	for i in 5:
		var a := float(i) * 1.3
		rd("wood", Vector3(0, 0.3, 0), Vector3(cos(a) * 0.22, 0.75 + 0.1 * sin(a * 2.0), sin(a) * 0.22), 0.01, 4)
	_at(Vector3(2.55, FY, 0.5))
	ln("steel_dark", Vector3.ZERO, [Vector2(0.15, 0), Vector2(0.17, 0.5), Vector2(0.18, 0.52)], 10, Basis.IDENTITY, false)
	# The ceiling tube.
	_tube(Vector3(3.1, CY, 2.4), "tube", Vector3(1, 0, 0))


func _poster(p: Vector3, n: Vector2, wd: float, ht: float, uv: Rect2, text: String) -> void:
	_at(p, n)
	pn("posters", Vector3(0, 0, 0.004), Vector3(0, 0, 1), Vector3(1, 0, 0), wd, ht, uv)
	use(Vector3(0, 0, 0.02), Vector3(wd, ht, 0.03), func() -> String: return "%s: Read" % _key(), func() -> void: _say(text))


## A ceiling tube light: a steel batten, a lit tube, two clips.
func _tube(p: Vector3, key: String, along: Vector3) -> void:
	_at(p)
	var ax := Vector3(1, 0, 0) if absf(along.x) > 0.5 else Vector3(0, 0, 1)
	var long := Vector3(1.3, 0.06, 0.12) if ax.x > 0.5 else Vector3(0.12, 0.06, 1.3)
	cb("steel_dark", Vector3(0, -0.04, 0), long, 0.01)
	rd(key, -ax * 0.6 + Vector3(0, -0.12, 0), ax * 0.6 + Vector3(0, -0.12, 0), 0.022, 6)


func _wait_line() -> String:
	if ferro_asleep():
		return "You wait. Through the wall, snoring. The doctor sleeps 06-11."
	return ["You wait. The TV stays dead. Somewhere behind the wall, a pump.",
		"You wait. The chair is cold and the number on the wall never changes.",
		"You wait. Someone left a bloody print on the armrest and wiped half of it."][_hour() % 3]


func _thump() -> void:
	var tv: ShaderMaterial = mats["tv"]
	tv.set_shader_parameter("albedo_tex", CTex.get_tex("tv_static"))
	tv.set_shader_parameter("emission", 0.35)
	_say("You thump the set. It hisses into snow for a few seconds, then dies again.")
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		tv.set_shader_parameter("albedo_tex", CTex.get_tex("tv_dead"))
		tv.set_shader_parameter("emission", 0.0))


func _bell() -> void:
	if ferro_asleep():
		_say("Ding. Snoring from the back. Ferro sleeps 06-11; the sign says knock harder, so you don't.")
	else:
		_say("Ding. \"Chair's through the door,\" Ferro calls. \"Cash first, then the needle.\"")


# --- the surgery ----------------------------------------------------------------------------------------

func _surgery() -> void:
	# The operating chair: pedestal, seat, reclined back, headrest, arms, footrest. Head toward +x.
	_at(Vector3(10.0, FY, 2.3), Vector2(1, 0))      # prop z = +x (the head end)
	ln("steel_dark", Vector3.ZERO, [Vector2(0.34, 0), Vector2(0.34, 0.06), Vector2(0.12, 0.1), Vector2(0.1, 0.5), Vector2(0.14, 0.55)], 12)
	cb("steel", Vector3(0, 0.58, 0), Vector3(0.5, 0.08, 0.5), 0.02)
	cb("pad", Vector3(0, 0.66, -0.05), Vector3(0.58, 0.1, 0.6), 0.04)
	cb("pad", Vector3(0, 0.88, 0.52), Vector3(0.56, 0.1, 0.72), 0.04, 0.5, Basis(Vector3.RIGHT, deg_to_rad(-30)))
	cb("pad", Vector3(0, 1.17, 0.98), Vector3(0.3, 0.1, 0.24), 0.04, 0.5, Basis(Vector3.RIGHT, deg_to_rad(-40)))
	cb("pad", Vector3(0, 0.52, -0.62), Vector3(0.5, 0.09, 0.56), 0.04, 0.5, Basis(Vector3.RIGHT, deg_to_rad(28)))
	cb("pad", Vector3(0, 0.33, -0.92), Vector3(0.44, 0.24, 0.08), 0.03)
	for x in [-0.36, 0.36]:
		cb("pad", Vector3(x, 0.84, 0.05), Vector3(0.1, 0.07, 0.5), 0.03)
		rd("steel", Vector3(x, 0.8, 0.2), Vector3(x * 0.8, 0.62, 0.2), 0.016)
		# Straps: the clinic is clean where it matters.
		cb("rubber", Vector3(x, 0.885, 0.12), Vector3(0.11, 0.012, 0.06), 0.004)
	var chair := use(Vector3(0, 0.6, 0), Vector3(0.7, 1.0, 1.4), _chair_prompt, _chair_use, "use", true)
	chair.set_meta("gesture", "sit_idle")
	chair.set_meta("gesture_first", true)
	chair.set_meta("gesture_spot", S(Vector3(9.95, FY + 0.24, 2.3), Vector2(-1, 0)))
	# The big lamp on a ceiling arm, its dish over the chair.
	_at(Vector3(10.35, CY, 2.3))
	cb("steel_dark", Vector3(0, -0.03, 0), Vector3(0.3, 0.06, 0.3), 0.01)
	rd("steel", Vector3(0, -0.05, 0), Vector3(0, -0.55, 0), 0.03)
	rd("steel", Vector3(0, -0.55, 0), Vector3(-0.1, -0.85, 0.25), 0.025)
	_at(Vector3(10.25, CY - 0.95, 2.55))
	ln("steel", Vector3.ZERO, [Vector2(0.0, 0.18), Vector2(0.12, 0.17), Vector2(0.28, 0.08), Vector2(0.34, 0.0), Vector2(0.33, -0.01)], 14, Basis(Vector3.RIGHT, deg_to_rad(-18)), false)
	ln("lamp_face", Vector3(0, 0.0, 0), [Vector2(0.0, 0.03), Vector2(0.3, 0.0)], 14, Basis(Vector3.RIGHT, deg_to_rad(-18)) * Basis(Vector3.RIGHT, PI), false)
	# Instrument trolley: two steel trays on four castors, instruments laid out, a kidney dish.
	_at(Vector3(9.0, FY, 3.55), Vector2(0, -1))
	for y in [0.32, 0.86]:
		cb("steel", Vector3(0, y, 0), Vector3(0.7, 0.03, 0.45), 0.01)
		cb("steel", Vector3(0, y + 0.03, 0.215), Vector3(0.7, 0.04, 0.02), 0.005)
	for p in [Vector3(-0.32, 0, -0.2), Vector3(0.32, 0, -0.2), Vector3(-0.32, 0, 0.2), Vector3(0.32, 0, 0.2)]:
		rd("steel", p + Vector3(0, 0.06, 0), p + Vector3(0, 0.88, 0), 0.012)
		ln("rubber", p + Vector3(0, 0.0, 0), [Vector2(0.03, 0), Vector2(0.035, 0.03), Vector2(0.03, 0.06)], 6)
	for i in 7:
		var x := -0.28 + i * 0.07
		rd("steel", Vector3(x, 0.885, -0.12), Vector3(x + 0.01, 0.885, 0.08 + 0.02 * (i % 3)), 0.005, 4)
	ln("steel", Vector3(0.16, 0.875, 0.08), [Vector2(0.06, 0), Vector2(0.1, 0.03), Vector2(0.1, 0.035)], 10, Basis.IDENTITY, false)
	cb("plastic_white", Vector3(-0.15, 0.37, 0.0), Vector3(0.3, 0.07, 0.25), 0.01)
	cb("cabinet", Vector3(0.15, 0.39, 0.0), Vector3(0.2, 0.1, 0.2), 0.01)
	sol(Vector3(0, 0.45, 0), Vector3(0.72, 0.9, 0.46))
	# Drip stands with bags.
	for p in [Vector3(11.3, FY, 3.45), Vector3(11.45, FY, 1.25)]:
		_drip_stand(p)
	# Monitor on a rolling stand, facing the chair.
	_at(Vector3(12.3, FY, 1.5), Vector2(-1, 0.3).normalized())
	for i in 5:
		var a := TAU * float(i) / 5.0
		rd("steel_dark", Vector3(0, 0.08, 0), Vector3(cos(a) * 0.28, 0.04, sin(a) * 0.28), 0.015)
		ln("rubber", Vector3(cos(a) * 0.28, 0, sin(a) * 0.28), [Vector2(0.025, 0), Vector2(0.03, 0.04)], 6)
	rd("steel", Vector3(0, 0.08, 0), Vector3(0, 1.32, 0), 0.025)
	cb("steel_dark", Vector3(0, 1.55, 0.02), Vector3(0.48, 0.38, 0.16), 0.03)
	pn("screen", Vector3(0, 1.56, 0.103), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.4, 0.3)
	cb("steel_dark", Vector3(0, 1.1, 0.08), Vector3(0.3, 0.08, 0.16), 0.01)
	use(Vector3(0, 1.55, 0.05), Vector3(0.5, 0.42, 0.2), func() -> String: return "%s: Read the monitor" % _key(),
		func() -> void: _say("Three traces, none of them yours. The top one is a heartbeat. It is the only steady thing in the room."))
	# Cables from the monitor and the lamp to a socket on the east wall.
	for t in [[Vector3(12.3, FY + 0.01, 1.5), Vector3(13.7, FY + 0.01, 1.2)], [Vector3(13.7, FY + 0.01, 1.2), Vector3(13.72, FY + 0.4, 1.2)]]:
		kit.rod("rubber", t[0], t[1], 0.012, 4)
	kit.cbox("steel_dark", Vector3(13.72, FY + 0.42, 1.2), Vector3(0.04, 0.12, 0.1), 0.01)
	# Glass-fronted cabinets on the east wall, two units, bottles and boxes inside, labels.
	for i in 2:
		_at(Vector3(13.47, FY, 2.0 + i * 0.85), Vector2(-1, 0))
		cb("cabinet", Vector3(0, 1.0, 0), Vector3(0.82, 2.0, 0.5), 0.02)
		pn("glass_dark", Vector3(0, 1.38, 0.252), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.7, 1.1)
		for y in [0.95, 1.3, 1.65]:
			cb("steel", Vector3(0, y, 0.18), Vector3(0.7, 0.02, 0.08), 0.004)
		pn("keep", Vector3(0.2, 0.5, 0.252), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.16, 0.08, Rect2(0.52, 0.6, 0.46, 0.25))
		cb("steel_dark", Vector3(-0.3, 0.55, 0.26), Vector3(0.02, 0.12, 0.02), 0.005)
		sol(Vector3(0, 1.0, 0), Vector3(0.82, 2.0, 0.5))
		for j in 4:
			ln("bottle" if j % 2 == 0 else "plastic_white", Vector3(-0.25 + j * 0.15, 0.96, 0.05), [Vector2(0.04, 0), Vector2(0.04, 0.14), Vector2(0.015, 0.18), Vector2(0.015, 0.21)], 8)
	# Counter and sink along the front wall, by the waiting room door; a mirror over it.
	_at(Vector3(7.3, FY, 0.56), Vector2(0, 1))
	cb("cabinet", Vector3(0, 0.44, 0), Vector3(1.9, 0.88, 0.6), 0.02)
	cb("steel", Vector3(0, 0.9, 0.02), Vector3(1.96, 0.04, 0.64), 0.01)
	ln("steel", Vector3(-0.3, 0.92, 0.04), [Vector2(0.2, -0.0), Vector2(0.22, 0.0), Vector2(0.21, -0.16), Vector2(0.06, -0.2), Vector2(0.0, -0.2)], 12, Basis.IDENTITY, false)
	rd("steel", Vector3(-0.3, 0.92, -0.22), Vector3(-0.3, 1.2, -0.22), 0.015)
	rd("steel", Vector3(-0.3, 1.2, -0.22), Vector3(-0.3, 1.18, -0.06), 0.013)
	pn("glass_dark", Vector3(-0.3, 1.55, -0.29), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.5, 0.6)
	cb("plastic_white", Vector3(0.5, 1.02, -0.18), Vector3(0.12, 0.2, 0.08), 0.01)
	cb("steel_dark", Vector3(0.65, 1.3, -0.29), Vector3(0.26, 0.34, 0.06), 0.01)
	sol(Vector3(0, 0.45, 0), Vector3(1.96, 0.9, 0.64))
	use(Vector3(-0.3, 1.0, 0.0), Vector3(0.6, 0.3, 0.6), func() -> String: return "%s: Wash your hands" % _key(),
		func() -> void: _say("The water runs brown, then clear. The soap smells of hospital. It is the cleanest thing down here."))
	kit.cbox("steel_dark", Vector3(6.215, FY + 1.3, 3.0), Vector3(0.02, 0.14, 0.09), 0.004)
	_at(Vector3(6.22, FY, 3.0), Vector2(1, 0))
	use(Vector3(0, 1.3, 0.02), Vector3(0.1, 0.25, 0.12), func() -> String:
		return "%s: Switch the big lamp %s" % [_key(), "off" if light_on[1] > 0.5 else "on"], _lamp_switch)
	# Ferro's desk under the hatch: a steel desk, a stool, the ledger, a phone, an ashtray.
	_at(Vector3(6.55, FY, 1.6), Vector2(1, 0))
	cb("steel_dark", Vector3(0, 0.74, 0), Vector3(1.1, 0.04, 0.6), 0.01)
	for p in [Vector3(-0.5, 0, -0.25), Vector3(0.5, 0, -0.25), Vector3(-0.5, 0, 0.25), Vector3(0.5, 0, 0.25)]:
		rd("steel_dark", p, p + Vector3(0, 0.72, 0), 0.015)
	cb("cabinet", Vector3(0.36, 0.42, 0.0), Vector3(0.34, 0.6, 0.55), 0.015)
	pn("posters", Vector3(-0.15, 0.765, 0.05), Vector3.UP, Vector3(1, 0, 0), 0.3, 0.22, Rect2(0.02, 0.52, 0.46, 0.46))
	cb("rubber", Vector3(0.3, 0.79, 0.1), Vector3(0.12, 0.06, 0.2), 0.01)
	ln("steel", Vector3(-0.38, 0.76, -0.15), [Vector2(0.05, 0), Vector2(0.06, 0.02)], 8)
	sol(Vector3(0, 0.38, 0), Vector3(1.1, 0.76, 0.6))
	use(Vector3(-0.15, 0.8, 0.05), Vector3(0.36, 0.1, 0.3), func() -> String: return "%s: Read the ledger" % _key(), func() -> void:
		_say("Patients by first name and wound. Payments, debts, a column headed with the Keel mark. One line: NELL. Paid in full, for ever."))
	_at(Vector3(7.15, FY, 1.6))
	ln("steel_dark", Vector3.ZERO, [Vector2(0.18, 0), Vector2(0.06, 0.04), Vector2(0.04, 0.55), Vector2(0.17, 0.58), Vector2(0.17, 0.62), Vector2(0.0, 0.64)], 8)
	# Floor drain under the chair, a stain round it; a bin, a mop and bucket in the corner.
	kit.cbox("steel_dark", Vector3(9.85, FY + 0.003, 2.3), Vector3(0.3, 0.006, 0.3), 0.002)
	for i in 5:
		kit.box("rubber", Vector3(9.72 + i * 0.065, FY + 0.007, 2.3), Vector3(0.025, 0.002, 0.24), 0.5)
	_at(Vector3(8.1, FY, 4.2))
	ln("steel", Vector3.ZERO, [Vector2(0.16, 0), Vector2(0.18, 0.5), Vector2(0.19, 0.52), Vector2(0.19, 0.56), Vector2(0.0, 0.58)], 10)
	_at(Vector3(13.3, FY, 4.1))
	ln("plastic_white", Vector3.ZERO, [Vector2(0.15, 0), Vector2(0.18, 0.28), Vector2(0.19, 0.3)], 10, Basis.IDENTITY, false)
	rd("wood", Vector3(0.05, 0.12, 0.0), Vector3(-0.25, 1.4, 0.15), 0.014)
	# The tube.
	_tube(Vector3(7.6, CY, 1.2), "tube", Vector3(1, 0, 0))
	spots["clinic"] = S(Vector3(10.3, FY, 3.25), Vector2(0, -1))        # Ferro at work, by the chair, facing it
	spots["clinic_hatch"] = S(Vector3(7.2, FY, 1.6), Vector2(-1, 0))     # Ferro on the stool at his desk, at the hatch (sit_idle)


func _chair_prompt() -> String:
	if ferro_asleep():
		return "%s: Sit in the chair (Ferro is asleep)" % _key()
	return "%s: Patch-up (%d cr)" % [_key(), PATCH_FEE]


func _chair_use() -> void:
	if ferro_asleep():
		_say("The chair creaks. Ferro is asleep in the back until 11; nobody comes.")
	else:
		patch_up()


func _drip_stand(p: Vector3) -> void:
	_at(p)
	for i in 5:
		var a := TAU * float(i) / 5.0
		rd("steel", Vector3(0, 0.05, 0), Vector3(cos(a) * 0.25, 0.03, sin(a) * 0.25), 0.012)
	rd("steel", Vector3(0, 0.03, 0), Vector3(0, 1.95, 0), 0.014)
	rd("steel", Vector3(-0.18, 1.95, 0), Vector3(0.18, 1.95, 0), 0.01)
	for x in [-0.15, 0.15]:
		ln("bag", Vector3(x, 1.6, 0), [Vector2(0.01, 0), Vector2(0.06, 0.04), Vector2(0.075, 0.2), Vector2(0.05, 0.3), Vector2(0.0, 0.32)], 8)
		rd("plastic_white", Vector3(x, 1.6, 0), Vector3(x * 0.5, 0.9, 0.1), 0.004, 3)


func _lamp_switch() -> void:
	var on: bool = light_on[1] < 0.5
	_set_light(1, 1.0 if on else 0.0)
	(mats["lamp_face"] as ShaderMaterial).set_shader_parameter("emission", 1.0 if on else 0.0)
	(mats["lamp_face"] as ShaderMaterial).set_shader_parameter("tint", Color(1.0, 0.96, 0.88) if on else Color(0.35, 0.35, 0.33))
	_say("Clack. The big lamp %s." % ("burns white over the chair" if on else "dies; the chair sinks into the dark"))


# --- the reprint room --------------------------------------------------------------------------------------

func _reprint() -> void:
	# The tank: a long capsule of steel on a plinth, a window along its top full of lit fluid, ribbed ends.
	var tc := Vector3(8.2, FY + 1.05, 7.75)
	_at(tc, Vector2(1, 0))     # prop z runs along +x (head end at +x)
	var rot := Basis(Vector3.RIGHT, PI / 2.0)    # lathe y -> prop z
	ln("steel", Vector3(0, 0, -1.9), [Vector2(0.0, -0.18), Vector2(0.4, -0.12), Vector2(0.56, 0.0), Vector2(0.58, 0.1),
		Vector2(0.58, 3.7), Vector2(0.56, 3.8), Vector2(0.4, 3.92), Vector2(0.0, 3.98)], 16, rot)
	for z in [-1.55, -0.6, 0.4, 1.4]:
		ln("steel_dark", Vector3(0, 0, z), [Vector2(0.6, 0), Vector2(0.6, 0.08)], 16, rot)
	# The window: a lit strip of fluid along the top, framed.
	pn("fluid", Vector3(0, 0.585, 0.0), Vector3.UP, Vector3(0, 0, 1), 0.5, 3.4)
	for x in [-0.27, 0.27]:
		cb("steel_dark", Vector3(x, 0.565, 0.0), Vector3(0.05, 0.05, 3.5), 0.01)
	# A viewing strip along the side that faces the room: you see what is setting in there.
	pn("fluid", Vector3(0.592, 0.05, 0.0), Vector3(1, 0, 0), Vector3(0, 0, -1), 2.9, 0.34, Rect2(0, 0.3, 1, 0.25))
	for y in [-0.14, 0.24]:
		cb("steel_dark", Vector3(0.6, y, 0.0), Vector3(0.04, 0.05, 3.0), 0.01)
	for z in [-1.47, 1.47]:
		cb("steel_dark", Vector3(0.6, 0.05, z), Vector3(0.04, 0.42, 0.05), 0.01)
	for z in [-1.72, 1.72]:
		cb("steel_dark", Vector3(0, 0.565, z), Vector3(0.6, 0.05, 0.05), 0.01)
	# Plinth and cradles.
	cb("concrete_in", Vector3(0, -0.72, 0), Vector3(1.0, 0.66, 3.6), 0.03, 1.0)
	for z in [-1.2, 1.2]:
		cb("steel_dark", Vector3(0, -0.42, z), Vector3(1.2, 0.18, 0.18), 0.02)
	sol(Vector3(0, -0.25, 0), Vector3(1.25, 1.7, 4.1))
	# Tubes and cables: from the ceiling and the wall into the tank's top and ends.
	for t in [[Vector3(0.25, 2.2, -1.2), Vector3(0.25, 0.52, -1.2), 0.03], [Vector3(-0.2, 2.2, -0.1), Vector3(-0.2, 0.55, -0.1), 0.025],
			[Vector3(0.1, 2.2, 1.1), Vector3(0.15, 0.5, 1.15), 0.035], [Vector3(-0.62, 0.3, 1.95), Vector3(-0.15, 0.1, 1.95), 0.03]]:
		rd("rubber", t[0], t[1], t[2], 6)
	for i in 4:
		rd("rubber", Vector3(-0.45 + i * 0.08, 0.6 - i * 0.05, -1.95), Vector3(-0.5 + i * 0.08, -0.3, -2.25), 0.02, 5)
		rd("rubber", Vector3(-0.5 + i * 0.08, -0.3, -2.25), Vector3(-0.55 + i * 0.05, -1.04, -2.3), 0.02, 5)
	# The print head on its gantry over the tank.
	for z in [-1.75, 1.75]:
		rd("steel_dark", Vector3(-0.68, -1.05, z), Vector3(-0.68, 1.15, z), 0.04, 8)
		rd("steel_dark", Vector3(0.62, -0.78, z), Vector3(0.62, 1.15, z), 0.04, 8)
		rd("steel_dark", Vector3(-0.68, 1.15, z), Vector3(0.62, 1.15, z), 0.035, 8)
	for x in [-0.68, 0.62]:
		cb("steel_dark", Vector3(x, 1.18, 0), Vector3(0.08, 0.06, 3.6), 0.01)
	cb("steel", Vector3(-0.03, 1.12, 0.6), Vector3(1.4, 0.12, 0.22), 0.02)
	cb("cabinet", Vector3(-0.03, 0.98, 0.6), Vector3(0.28, 0.2, 0.2), 0.02)
	ln("steel", Vector3(-0.03, 0.88, 0.6), [Vector2(0.06, 0.0), Vector2(0.01, -0.12)], 8)
	use(Vector3(0, 0.3, 0), Vector3(1.2, 1.0, 3.9), func() -> String: return "%s: Look into the print tank" % _key(), func() -> void:
		_say("Under the glass the fluid turns slowly, warm and faintly green. Something pale has started to set along the bottom. It has fingers."))
	# The chip reader at the head end: a pedestal, an angled face, the slot glowing.
	_at(Vector3(10.95, FY, 7.65), Vector2(-1, -0.4).normalized())
	cb("steel_dark", Vector3(0, 0.5, 0), Vector3(0.42, 1.0, 0.36), 0.03)
	cb("steel", Vector3(0, 1.05, 0.02), Vector3(0.48, 0.1, 0.42), 0.02, 0.5, Basis(Vector3.RIGHT, deg_to_rad(30)))
	pn("chip", Vector3(0, 1.11, 0.04), Vector3(0, cos(deg_to_rad(30)), sin(deg_to_rad(30))), Vector3(1, 0, 0), 0.36, 0.32)
	rd("rubber", Vector3(0.12, 0.2, -0.18), Vector3(0.5, 0.25, -0.6), 0.03, 5)
	sol(Vector3(0, 0.55, 0), Vector3(0.44, 1.1, 0.4))
	use(Vector3(0, 0.9, 0.02), Vector3(0.5, 0.5, 0.45), func() -> String: return "%s: Look at the chip reader" % _key(), func() -> void:
		_say("The slot is warm and the light in it is the colour of a cigarette end. This is where they put you back in."))
	# The gurney beside the tank, where a reprint stands up.
	_at(Vector3(7.4, FY, 6.2), Vector2(1, 0))
	for z in [-0.82, 0.82]:
		for x in [-0.28, 0.28]:
			rd("steel", Vector3(x, 0.08, z), Vector3(x, 0.78, z), 0.016)
			ln("rubber", Vector3(x, 0.0, z), [Vector2(0.045, 0), Vector2(0.05, 0.05), Vector2(0.045, 0.09)], 8)
	cb("steel", Vector3(0, 0.79, 0), Vector3(0.62, 0.04, 1.9), 0.01)
	cb("steel", Vector3(0, 0.3, 0), Vector3(0.56, 0.02, 1.7), 0.005)
	cb("pad", Vector3(0, 0.86, 0.05), Vector3(0.58, 0.08, 1.78), 0.03)
	cb("sheet", Vector3(0, 0.905, 0.62), Vector3(0.56, 0.03, 0.52), 0.01)
	cb("sheet", Vector3(0.04, 0.92, -0.4), Vector3(0.5, 0.05, 0.3), 0.02)
	for x in [-0.32, 0.32]:
		rd("steel", Vector3(x, 0.82, -0.9), Vector3(x, 1.0, -0.95), 0.012)
	var g := use(Vector3(0, 0.45, 0), Vector3(0.66, 0.9, 1.9), func() -> String: return "%s: Lie on the gurney" % _key(),
		func() -> void: _say("The pad is still warm, and it smells of the tank. You get up again quickly."), "use", true)
	g.set_meta("gesture", "lie_down")
	g.set_meta("gesture_first", true)
	g.set_meta("gesture_spot", S(Vector3(6.55, FY + 0.66, 6.2), Vector2(-1, 0)))
	g.set_meta("gesture_from", -2.0)
	# A reprinted body stands up here beside the gurney, facing the way out (the door to the surgery). main.gd sets
	# the player's rotation.y from it, and the player looks down his own -Z, so this one heading is the player's
	# yaw (`P`), not the +Z facing the cast's spots use.
	spots["reprint_wake"] = P(Vector3(7.4, FY, 5.35), Vector2(1, 0))
	spots["clinic_gurney"] = S(Vector3(6.55, FY + 0.66, 6.2), Vector2(-1, 0))   # lie_down from here (foot end)
	spots["clinic_tank"] = S(Vector3(9.4, FY, 6.75), Vector2(0, 1))      # Ferro tending the tank
	# The slab of rejects on the east wall under a sheet, a hand showing; jars on a shelf; drums; a hose reel.
	_at(Vector3(13.3, FY, 6.0), Vector2(-1, 0))
	cb("steel", Vector3(0, 0.8, 0), Vector3(1.8, 0.05, 0.75), 0.01, 0.5, Basis(Vector3.UP, PI / 2.0))
	for p in [Vector3(-0.3, 0, -0.8), Vector3(0.3, 0, -0.8), Vector3(-0.3, 0, 0.8), Vector3(0.3, 0, 0.8)]:
		rd("steel", Vector3(p.x, 0, p.z), Vector3(p.x, 0.78, p.z), 0.02)
	ln("sheet", Vector3(0, 0.82, 0.0), [Vector2(0.0, -0.9), Vector2(0.22, -0.82), Vector2(0.26, -0.3), Vector2(0.3, 0.2), Vector2(0.2, 0.62),
		Vector2(0.14, 0.7), Vector2(0.16, 0.86), Vector2(0.0, 0.92)], 10, Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3(0, 1, 0), 0.0))
	cb("flesh", Vector3(0.3, 0.74, 0.15), Vector3(0.07, 0.16, 0.1), 0.02)
	for i in 3:
		cb("flesh", Vector3(0.31, 0.64, 0.12 + i * 0.03), Vector3(0.02, 0.06, 0.018), 0.006)
	sol(Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 1.9))
	use(Vector3(0, 0.95, 0), Vector3(0.8, 0.5, 1.9), func() -> String: return "%s: Lift the sheet" % _key(), func() -> void:
		_say("You lift a corner. A print that did not take: the face is right and nothing else is. You put the sheet back."))
	_at(Vector3(4.47, FY, 5.9), Vector2(1, 0))
	for y in [1.15, 1.6]:
		cb("steel_dark", Vector3(0, y, 0.13), Vector3(1.3, 0.03, 0.26), 0.005)
		for i in 4:
			var x := -0.48 + i * 0.32
			ln("jar", Vector3(x, y + 0.015, 0.13), [Vector2(0.08, 0), Vector2(0.09, 0.02), Vector2(0.09, 0.24), Vector2(0.06, 0.27), Vector2(0.07, 0.3)], 10)
			cb("steel_dark", Vector3(x, y + 0.33, 0.13), Vector3(0.13, 0.03, 0.13), 0.008)
			cb("flesh", Vector3(x, y + 0.1 + 0.02 * i, 0.13), Vector3(0.08 - 0.01 * (i % 2), 0.09, 0.06), 0.02)
	_at(Vector3(12.9, FY, 8.2))
	for p in [Vector3(0, 0, 0), Vector3(0.6, 0, -0.1), Vector3(0.3, 0, -0.62)]:
		ln("drum", p, [Vector2(0.28, 0), Vector2(0.29, 0.02), Vector2(0.29, 0.86), Vector2(0.28, 0.88), Vector2(0.0, 0.88)], 12)
		for y in [0.3, 0.6]:
			ln("steel_dark", p + Vector3(0, y, 0), [Vector2(0.3, 0), Vector2(0.3, 0.03)], 12)
		sol(p + Vector3(0, 0.44, 0), Vector3(0.58, 0.88, 0.58))
	_at(Vector3(6.4, FY, 8.72), Vector2(0, -1))
	ln("steel_dark", Vector3(0, 1.2, -0.05), [Vector2(0.24, 0), Vector2(0.24, 0.2)], 12, Basis(Vector3.RIGHT, PI / 2.0))
	ln("rubber", Vector3(0, 1.2, -0.1), [Vector2(0.2, 0), Vector2(0.2, 0.12)], 12, Basis(Vector3.RIGHT, PI / 2.0))
	rd("rubber", Vector3(0.15, 1.05, 0.1), Vector3(0.3, FY - FY + 0.01, 0.5), 0.02, 5)
	# A floor drain in the middle and a stain that leads to it.
	kit.cbox("steel_dark", Vector3(9.4, FY + 0.003, 5.6), Vector3(0.32, 0.006, 0.32), 0.002)
	for i in 5:
		kit.box("rubber", Vector3(9.27 + i * 0.065, FY + 0.007, 5.6), Vector3(0.025, 0.002, 0.26), 0.5)
	# The tube that stutters.
	_tube(Vector3(8.8, CY, 6.6), "tube_r", Vector3(1, 0, 0))
	_tube(Vector3(12.2, CY, 6.0), "tube", Vector3(0, 0, 1))


# --- Ferro's cot -----------------------------------------------------------------------------------------

func _cot() -> void:
	# The camp bed along the west wall: steel frame, canvas, a thin mattress, blanket, pillow at the front end.
	_at(Vector3(0.78, FY, 6.35), Vector2(0, 1))
	for x in [-0.36, 0.36]:
		rd("steel_dark", Vector3(x, 0.38, -1.0), Vector3(x, 0.38, 1.0), 0.02)
	for z in [-0.95, -0.1, 0.95]:
		rd("steel_dark", Vector3(-0.36, 0.38, z), Vector3(0.36, 0.0, z), 0.015)
		rd("steel_dark", Vector3(0.36, 0.38, z), Vector3(-0.36, 0.0, z), 0.015)
	cb("blanket", Vector3(0, 0.4, 0), Vector3(0.74, 0.03, 2.0), 0.01)
	cb("sheet", Vector3(0, 0.46, 0), Vector3(0.7, 0.08, 1.9), 0.03)
	cb("blanket", Vector3(0.02, 0.52, 0.35), Vector3(0.74, 0.06, 1.2), 0.03)
	cb("blanket", Vector3(0.1, 0.56, -0.2), Vector3(0.6, 0.08, 0.25), 0.04, 0.5, Basis(Vector3.UP, 0.2))
	cb("sheet", Vector3(0, 0.55, -0.78), Vector3(0.5, 0.12, 0.32), 0.05)
	var bed := use(Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 2.05), _cot_prompt, _cot_use, "bed", true)
	bed.set_meta("gesture", "lie_down")
	bed.set_meta("gesture_first", true)
	bed.set_meta("gesture_spot", S(Vector3(0.78, FY + 0.42, 7.2), Vector2(0, 1)))
	bed.set_meta("gesture_from", -2.0)
	spots["ferro_cot"] = S(Vector3(0.78, FY + 0.42, 7.2), Vector2(0, 1))   # Ferro asleep 06-11: lie_down from here (foot end)
	# The hotplate on a steel cabinet against the front partition, a pot on it, tins.
	_at(Vector3(3.0, FY, 4.98), Vector2(0, 1))
	cb("cabinet", Vector3(0, 0.42, 0), Vector3(1.0, 0.84, 0.5), 0.02)
	cb("steel_dark", Vector3(0, 0.89, 0.0), Vector3(0.5, 0.08, 0.36), 0.02)
	ln("hot", Vector3(-0.1, 0.932, 0), [Vector2(0.08, 0), Vector2(0.09, 0.003)], 12)
	ln("steel", Vector3(-0.1, 0.94, 0), [Vector2(0.11, 0), Vector2(0.12, 0.14), Vector2(0.125, 0.145)], 12, Basis.IDENTITY, false)
	rd("rubber", Vector3(-0.22, 1.06, 0), Vector3(-0.38, 1.08, 0.06), 0.012)
	for i in 4:
		ln("steel", Vector3(0.25 + (i % 2) * 0.12, 0.84 + (i / 2) * 0.11, 0.12), [Vector2(0.045, 0), Vector2(0.045, 0.1)], 8)
	sol(Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.5))
	var hp := use(Vector3(-0.1, 0.95, 0), Vector3(0.5, 0.2, 0.4), func() -> String: return "%s: Heat a tin of Ferro's stew (6 cr)" % _key(), _stew, "food")
	hp.set_meta("gesture", "eat")
	# The crate by the cot: bottle, glass, ashtray, the ID card on its lanyard, the brass emblem.
	_at(Vector3(1.6, FY, 6.0), Vector2(1, 0))
	cb("wood", Vector3(0, 0.27, 0), Vector3(0.5, 0.54, 0.44), 0.02)
	ln("bottle", Vector3(0.1, 0.54, 0.08), [Vector2(0.045, 0), Vector2(0.05, 0.02), Vector2(0.05, 0.2), Vector2(0.018, 0.27), Vector2(0.018, 0.33)], 10)
	ln("glass_dark", Vector3(-0.08, 0.54, 0.1), [Vector2(0.03, 0), Vector2(0.035, 0.09)], 8, Basis.IDENTITY, false)
	ln("steel", Vector3(-0.1, 0.54, -0.1), [Vector2(0.06, 0), Vector2(0.07, 0.02)], 8)
	pn("keep", Vector3(0.12, 0.545, -0.12), Vector3.UP, Vector3(1, 0, 0.3), 0.09, 0.06, Rect2(0.52, 0.59, 0.46, 0.31))
	sol(Vector3(0, 0.27, 0), Vector3(0.5, 0.54, 0.44))
	use(Vector3(0.1, 0.7, 0.08), Vector3(0.16, 0.36, 0.16), func() -> String: return "%s: Take a pull from the bottle" % _key(), _bottle)
	# A folding chair.
	_at(Vector3(2.5, FY, 6.9), Vector2(-0.6, -1).normalized())
	cb("steel_dark", Vector3(0, 0.45, 0), Vector3(0.42, 0.03, 0.4), 0.01)
	cb("steel_dark", Vector3(0, 0.75, -0.2), Vector3(0.42, 0.22, 0.02), 0.01)
	for x in [-0.2, 0.2]:
		rd("steel_dark", Vector3(x, 0.0, 0.2), Vector3(x, 0.9, -0.2), 0.012)
		rd("steel_dark", Vector3(x, 0.0, -0.2), Vector3(x, 0.45, 0.15), 0.012)
	cb("jacket", Vector3(0, 0.72, -0.24), Vector3(0.46, 0.4, 0.05), 0.02)
	# Keel Corp on the walls: the certificate over the cot, the pennant, his old jacket on a hook by the door.
	_at(Vector3(0.26, FY + 1.6, 6.6), Vector2(1, 0))
	cb("wood", Vector3(0, 0, 0.015), Vector3(0.46, 0.46, 0.03), 0.01)
	pn("keep", Vector3(0, 0, 0.032), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.4, 0.4, Rect2(0, 0, 0.5, 0.5))
	use(Vector3(0, 0, 0.05), Vector3(0.48, 0.48, 0.06), func() -> String: return "%s: Read the certificate" % _key(), func() -> void:
		_say("Keel Corp, Medical Division: ten years' service, G. FERRO. The frame is the only clean thing he owns."))
	_at(Vector3(0.26, FY + 1.75, 5.4), Vector2(1, 0))
	pn("keep", Vector3(0, 0, 0.01), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.5, 0.5, Rect2(0.5, 0, 0.5, 0.5))
	rd("steel_dark", Vector3(-0.27, 0.26, 0.02), Vector3(0.27, 0.26, 0.02), 0.01)
	_at(Vector3(1.2, FY, 8.74), Vector2(0, -1))
	rd("steel_dark", Vector3(0, 1.8, 0), Vector3(0, 1.8, 0.1), 0.012)
	cb("jacket", Vector3(0, 1.4, 0.07), Vector3(0.5, 0.75, 0.08), 0.03)
	cb("jacket", Vector3(0, 1.75, 0.08), Vector3(0.22, 0.1, 0.1), 0.03)
	pn("keep", Vector3(-0.12, 1.55, 0.115), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.08, 0.08, Rect2(0, 0.5, 0.5, 0.5))
	# A mirror shard and a towel by the door, a bare bulb on its flex.
	_at(Vector3(4.24, FY, 6.0), Vector2(-1, 0))
	pn("glass_dark", Vector3(0, 1.55, 0.01), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.3, 0.4)
	cb("sheet", Vector3(0.45, 1.2, 0.02), Vector3(0.3, 0.5, 0.03), 0.01)
	_at(Vector3(2.2, CY, 6.5))
	rd("rubber", Vector3.ZERO, Vector3(0, -0.6, 0), 0.006, 4)
	ln("rubber", Vector3(0, -0.66, 0), [Vector2(0.025, 0), Vector2(0.025, 0.06)], 8)
	ln("bulb", Vector3(0, -0.66, 0), [Vector2(0.0, -0.1), Vector2(0.04, -0.08), Vector2(0.03, -0.01), Vector2(0.02, 0.0)], 8)


func _cot_prompt() -> String:
	if ferro_asleep():
		return "%s: Ferro's cot (he's in it)" % _key()
	return "%s: Sleep on Ferro's cot" % _key()


func _cot_use() -> void:
	if ferro_asleep():
		_say("Ferro is in it, snoring, one boot still on. Not tonight.")
	else:
		Game.sleep()


func _stew() -> void:
	if Game.credits < 6:
		_say("Six credits in the tin by the hotplate, says the note. You haven't got six.")
		return
	Game.credits -= 6
	Game.hunger = minf(100.0, Game.hunger + 25.0)
	_say("Ferro's stew, out of the tin, off the hotplate. Mostly beans. -6 cr")


func _bottle() -> void:
	Game.energy = minf(100.0, Game.energy + 3.0)
	_say("Medical alcohol, cut with something brown. It burns all the way down. Ferro will notice the level.")


# --- spots, marks, the stutter ---------------------------------------------------------------------------

func _spots() -> void:
	spots["clinic_door"] = S(Vector3(1.6, 0.12, -1.25), Vector2(0, -1))   # on the pavement outside the street door, facing the street
	spots["clinic_inside"] = S(Vector3(2.8, FY, 1.6), Vector2(0, -1))     # just inside the street door


func map_marks() -> Array:
	return [{"name": "FERRO'S CLINIC", "pos": W(Vector3(1.6, 0.0, -1.0))}]


func _process(delta: float) -> void:
	if root == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(W(Vector3(9.0, 1.5, 6.5))) > 30.0:
		return
	# The reprint room's tube: steady, then now and then a stutter of a few blinks (never faster than ~3 a second).
	stutter -= delta
	if stutter <= 0.0:
		if light_on[3] > 0.5 and fx.randf() < 0.35:
			_tube_r(0.25)
			stutter = fx.randf_range(0.12, 0.3)
		else:
			_tube_r(1.0)
			stutter = fx.randf_range(0.4, 3.5)


func _tube_r(level: float) -> void:
	if absf(light_on[3] - level) < 0.01:
		return
	_set_light(3, level, false)
	(mats["tube_r"] as ShaderMaterial).set_shader_parameter("emission", level)
