extends Node3D
## ROAN SHALE's boat at KILN EAST QUAY (GAMEPLAY.md "People and interactions": the love interest who runs Tally's
## cargo by sea under the causeway at night). A weathered steel workboat, a converted trawler of about 13 m, moored
## along the east quay south of the causeway portal (local v about -55, well clear of the portal street at v = 48 and
## the kiln link's deck over v = 0), plus the stretch of quay beside it.
##
## Frames: everything is built in the SITE FRAME, laid on the coast where kiln.gd's quay face runs (origin on the
## coast line at y 0; +x along the quay, +z out to sea, y up), found from kiln.gd `coast_r` so it follows the real
## edge. The boat hangs in it at z = BZ: `boat` (static: collision and usables) and its child `hull` (every boat mesh,
## bobbing gently in `_process`). Boat coordinates: x along the hull (bow +x), y height (deck 0.5, sea -0.45), z
## across (+z starboard, out to sea; -z port, against the quay).
##
## The boat: hard-chine steel hull (antifouling, dark boot top, worn teal-grey topsides, rubbing strake, bulwarks with
## a cap rail and a gate on the quay side), an open work deck aft (cargo under a tarp, fish boxes, coils), a deckhouse:
## the CABIN behind (bunk, galley stove and sink, crates, a floor hatch over a hidden compartment, a guitar, a hanging
## lamp) and the WHEELHOUSE forward through the bulkhead (helm console with wheel, throttles, compass, radio, chart
## table and lamp, a stool), mast and radar on the roof, foredeck with winch, anchor and nets. Old tyres for fenders,
## lines to the quay's bollards, a gangplank over the quay wall. The quay: lamp post, fuel pump, bench, crates and
## drums, nets, bollards, a harbour light on a post.
##
## Usables (StaticBody3D, metas prompt/action/tip): the gangplank (aboard / ashore), the cabin door (open / shut), the
## helm (`helm_action`: the sea-runs system replaces it), the radio (on / off), the charts, the bunk (Game.sleep;
## `bunk_ok` is where Roan's say-so will go), the galley (cheap food), the hidden compartment (the hatch opens), the
## guitar, the cargo, the bench (sit), the fuel pump.
## Kiln's 6 m invisible coast wall is cut for the gangplank (`_open_wall`), and put back either side of it.
## No random numbers but its own (fixed seeds) and hashes; nothing outside KEEP moves.

const Kit := preload("res://scripts/story/roan_kit.gd")
const InteriorTex := preload("res://scripts/housing/interior_tex.gd")
const Doors := preload("res://scripts/doors.gd")
const Plan := preload("res://scripts/expansion/plan.gd")

## The quay strip in Kiln's local (u, v) frame that Kiln's own lots must leave empty.
const KEEP := [Rect2(262.0, -70.0, 26.0, 34.0)]

const MOOR_V := -55.0        # the coast point (local v) the site frame sits on
const BZ := 2.95             # the boat's centreline, metres out from the quay face
const DECK := 0.5
const SEA := -0.45
const X0 := -3.4             # deckhouse: aft wall (cabin door)
const X1 := 0.6              # bulkhead between cabin and wheelhouse
const X2 := 3.2              # wheelhouse front
const HW := 1.65             # deckhouse half width
const ROOF := 2.7
const WALL_T := 0.07
const GATE := Vector2(-4.75, -3.85)   # the gate in the port (quay-side) bulwark, boat x
const GANG_X := -4.3
const OUTSIDE := Vector3(0.32, 0.29, 0.42)   # kiln.gd AMBIENTS[OUTER]
const INSIDE := Vector3(0.15, 0.13, 0.15)
const AMBER := Color(1.0, 0.7, 0.4)
const SODIUM := Color(1.0, 0.6, 0.24)

## [x, half beam at the sheer, keel y, sheer y] from the transom to the stem.
const HULL := [
	[-6.0, 1.80, -0.85, 1.05], [-5.0, 1.92, -0.95, 1.05], [-3.0, 2.0, -1.0, 1.08], [-1.0, 2.02, -1.0, 1.12],
	[1.0, 2.0, -1.0, 1.18], [3.0, 1.88, -0.95, 1.28], [4.5, 1.55, -0.85, 1.4], [5.6, 1.0, -0.6, 1.52],
	[6.4, 0.38, -0.35, 1.62], [6.8, 0.0, -0.2, 1.68],
]

## Material keys: [texture kind, colour, metres a tile, emission, inside].
const LOOKS := {
	"hull": ["metal", Color(0.27, 0.31, 0.30), 2.0, 0.0, false],
	"boot": ["metal", Color(0.09, 0.09, 0.09), 2.0, 0.0, false],
	"antifoul": ["rust", Color(0.30, 0.16, 0.12), 2.0, 0.0, false],
	"strake": ["grain", Color(0.19, 0.15, 0.12), 1.5, 0.0, false],
	"rail": ["grain", Color(0.36, 0.29, 0.21), 1.5, 0.0, false],
	"bulwark_in": ["metal", Color(0.44, 0.44, 0.41), 2.0, 0.0, false],
	"deck": ["planks", Color(0.34, 0.30, 0.25), 2.4, 0.0, false],
	"house": ["metal", Color(0.56, 0.55, 0.50), 2.0, 0.0, false],
	"trim": ["metal", Color(0.17, 0.22, 0.22), 1.5, 0.0, false],
	"roof": ["metal", Color(0.33, 0.33, 0.31), 2.0, 0.0, false],
	"steel": ["metal", Color(0.21, 0.22, 0.23), 1.0, 0.0, false],
	"rust": ["rust", Color(0.36, 0.22, 0.14), 1.0, 0.0, false],
	"wood": ["grain", Color(0.44, 0.36, 0.25), 1.0, 0.0, false],
	"tarp": ["sheet", Color(0.24, 0.27, 0.21), 1.5, 0.0, false],
	"rope": ["fabric", Color(0.50, 0.45, 0.35), 0.5, 0.0, false],
	"rubber": ["plastic", Color(0.07, 0.07, 0.07), 1.0, 0.0, false],
	"plastic": ["plastic", Color(0.27, 0.31, 0.33), 1.0, 0.0, false],
	"conc": ["concrete", Color(0.42, 0.41, 0.39), 2.0, 0.0, false],
	"paint_y": ["metal", Color(0.50, 0.45, 0.33), 1.0, 0.0, false],
	"paint_r": ["metal", Color(0.40, 0.29, 0.26), 1.0, 0.0, false],
	"net": ["fabric", Color(0.27, 0.30, 0.27), 0.6, 0.0, false],
	"black": ["metal", Color(0.06, 0.06, 0.07), 1.0, 0.0, false],
	"bulb": ["plastic", Color(1.0, 0.8, 0.55), 1.0, 1.0, false],
	"sodium": ["plastic", Color(1.0, 0.66, 0.32), 1.0, 1.0, false],
	"red_lamp": ["plastic", Color(1.0, 0.25, 0.18), 1.0, 1.0, false],
	"green_lamp": ["plastic", Color(0.35, 1.0, 0.5), 1.0, 1.0, false],
	"white_lamp": ["plastic", Color(0.95, 0.95, 0.9), 1.0, 1.0, false],
	"amber_disp": ["plastic", Color(0.9, 0.6, 0.25), 1.0, 0.9, false],
	# inside
	"panel": ["planks", Color(0.47, 0.45, 0.38), 2.4, 0.0, true],
	"floor": ["planks", Color(0.27, 0.22, 0.17), 2.0, 0.0, true],
	"ceil": ["plaster", Color(0.58, 0.56, 0.5), 2.0, 0.0, true],
	"in_wood": ["grain", Color(0.38, 0.28, 0.19), 1.0, 0.0, true],
	"in_steel": ["metal", Color(0.24, 0.24, 0.25), 1.0, 0.0, true],
	"in_dark": ["metal", Color(0.08, 0.08, 0.09), 1.0, 0.0, true],
	"blanket": ["fabric", Color(0.32, 0.20, 0.16), 1.0, 0.0, true],
	"sheet": ["sheet", Color(0.52, 0.50, 0.45), 1.0, 0.0, true],
	"in_tarp": ["sheet", Color(0.22, 0.25, 0.20), 1.2, 0.0, true],
	"crate": ["grain", Color(0.46, 0.38, 0.27), 0.8, 0.0, true],
	"tins": ["metal", Color(0.45, 0.40, 0.33), 0.5, 0.0, true],
	"screen": ["plastic", Color(0.45, 0.75, 0.55), 1.0, 0.85, true],
	"in_bulb": ["plastic", Color(1.0, 0.8, 0.55), 1.0, 1.0, true],
	"gauge": ["plastic", Color(0.85, 0.8, 0.65), 1.0, 0.5, true],
}

var w: Node3D
var kiln: Node3D
var island: Node3D
var F := Transform3D.IDENTITY        # site frame -> world
var frame_node: Node3D
var boat: Node3D
var hull: Node3D
var boat_body: StaticBody3D
var quay_body: StaticBody3D
var mats := {}
var spots := {}
var helm_action: Callable = _helm_default   # the sea-runs system replaces this
var bunk_ok := true                         # Roan's say-so; open for now
var radio_on := false
var hatch_open := false
var door_open := true
var _radio_line := 0
var _hatch: Node3D
var _door: Node3D
var _t := 0.0
var kb := Kit.new()       # boat, always drawn
var kn := Kit.new()       # boat, near detail (inside, small things)
var kq := Kit.new()       # quay


# --- frame --------------------------------------------------------------------------------------

func _coast_frame() -> void:
	# The coast point at local v = MOOR_V on the east side, and the outward normal there.
	var best_t := 0.0
	var best := INF
	for k in 600:
		var t := deg_to_rad(-30.0 + 30.0 * float(k) / 600.0)
		var r: float = kiln.coast_r(t)
		var d := absf(r * sin(t) - MOOR_V)
		if d < best:
			best = d
			best_t = t
	var t0 := best_t
	var q0 := Vector2.from_angle(t0) * float(kiln.coast_r(t0))
	var qa := Vector2.from_angle(t0 - 0.004) * float(kiln.coast_r(t0 - 0.004))
	var qb := Vector2.from_angle(t0 + 0.004) * float(kiln.coast_r(t0 + 0.004))
	var tan2 := (qb - qa).normalized()
	var n2 := Vector2(tan2.y, -tan2.x)
	if n2.dot(q0) < 0.0:
		n2 = -n2
	var o := Plan.kiln_world(q0.x, q0.y, 0.0)
	var nz := (Plan.kiln_world(q0.x + n2.x, q0.y + n2.y, 0.0) - o).normalized()
	var xa := Vector3.UP.cross(nz).normalized()
	F = Transform3D(Basis(xa, Vector3.UP, nz), o)


## World point of a site-frame point / of a boat point.
func fw(p: Vector3) -> Vector3:
	return F * p


func bw(p: Vector3) -> Vector3:
	return F * (p + Vector3(0.0, 0.0, BZ))


func heading(d_frame: Vector3) -> float:
	var d := F.basis * d_frame
	return atan2(d.x, d.z)


# --- build --------------------------------------------------------------------------------------

func build(world) -> void:
	w = world
	island = w.island
	if w.outlands != null:
		for d in w.outlands.districts:
			if d.has_method("coast_r") and d.has_method("portal_gap"):
				kiln = d
	if kiln == null:
		return
	_coast_frame()
	frame_node = Node3D.new()
	frame_node.name = "RoanFrame"
	frame_node.transform = F
	add_child(frame_node)
	boat = Node3D.new()
	boat.name = "Boat"
	boat.position = Vector3(0.0, 0.0, BZ)
	frame_node.add_child(boat)
	hull = Node3D.new()
	hull.name = "Hull"
	boat.add_child(hull)
	boat_body = StaticBody3D.new()
	boat_body.name = "BoatBody"
	boat.add_child(boat_body)
	quay_body = StaticBody3D.new()
	quay_body.name = "QuayBody"
	frame_node.add_child(quay_body)
	_materials()
	for k in [kb, kn, kq]:
		for key in LOOKS:
			k.tile[key] = LOOKS[key][2]
		k.tile["glass"] = 0.6
		k.tile["chart"] = 0.7
	_hull_shell()
	_deck()
	_deckhouse()
	_cabin()
	_wheelhouse()
	_on_deck()
	_fenders()
	_quay()
	_gangplank()
	_lines()
	_lights()
	_usables()
	_spots()
	kb.commit(hull, mats, 0.0, "boat")
	kn.commit(hull, mats, 140.0, "near")
	kq.commit(frame_node, mats, 260.0, "quay")
	_open_wall()
	set_process(true)


func light(_world) -> void:
	if kiln == null:
		return
	island._light_materials(mats.values(), bw(Vector3.ZERO), 80.0, w.MAX_LIGHTS)


func _materials() -> void:
	for key in LOOKS:
		var l: Array = LOOKS[key]
		var tex: Texture2D = InteriorTex.get_tex("roan_%s_%s" % [key, (l[1] as Color).to_html(false)], l[0], l[1])
		var m: ShaderMaterial = w.mat(tex, Vector2.ONE, Color.WHITE, float(l[3]))
		m.set_shader_parameter("ambient", INSIDE if l[4] else OUTSIDE)
		mats[key] = m
	var g: ShaderMaterial = w.mat(_glass_tex(), Vector2.ONE, Color.WHITE, 0.0, 0.5)
	g.set_shader_parameter("ambient", OUTSIDE)
	mats["glass"] = g
	var c: ShaderMaterial = w.mat(_chart_tex(), Vector2.ONE)
	c.set_shader_parameter("ambient", INSIDE)
	mats["chart"] = c
	var d: ShaderMaterial = w.mat(Doors.leaf("flat", Color(0.42, 0.34, 0.22)), Vector2.ONE)
	d.set_shader_parameter("ambient", OUTSIDE)
	mats["door"] = d
	mats["screen"].set_shader_parameter("emission", 0.0)
	mats["screen"].set_shader_parameter("tint", Color(0.35, 0.4, 0.38))


## Dirty glass: see-through but for grime in the corners, a tide line of salt and rain runs (a cut-out).
func _glass_tex() -> ImageTexture:
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 77011
	img.fill(Color(0, 0, 0, 0))
	for y in S:
		for x in S:
			var fx := float(x) / S
			var fy := float(y) / S
			var edge := minf(minf(fx, 1.0 - fx), minf(fy, 1.0 - fy))
			var grime := clampf(0.09 - edge, 0.0, 1.0) * 9.0 + clampf(fy - 0.8, 0.0, 1.0) * 2.5
			if r.randf() < grime:
				var v := r.randf_range(0.22, 0.34)
				img.set_pixel(x, y, Color(v, v * 0.97, v * 0.9, 1.0))
	for k in 14:
		var x := r.randi_range(2, S - 3)
		var y0 := r.randi_range(0, S / 2)
		var ln := r.randi_range(10, 50)
		for y in range(y0, mini(S, y0 + ln)):
			if r.randf() < 0.7:
				img.set_pixel(x, y, Color(0.3, 0.3, 0.28, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A sea chart: pale paper, the coast and depth contours, soundings, a grid, a pencilled course.
func _chart_tex() -> ImageTexture:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 55173
	var n := FastNoiseLite.new()
	n.seed = 55173
	n.frequency = 0.012
	for y in S:
		for x in S:
			var h := n.get_noise_2d(x, y) + float(x) / S * 0.9 - 0.45
			var c := Color(0.62, 0.6, 0.52)
			if h > 0.12:
				c = Color(0.55, 0.5, 0.38)   # land, buff
			elif h > 0.0:
				c = Color(0.5, 0.56, 0.55)   # shallows
			for lv: float in [0.12, 0.0, -0.12, -0.24]:
				if absf(h - lv) < 0.008:
					c = Color(0.25, 0.3, 0.32)
			if x % 42 == 0 or y % 42 == 0:
				c = c.darkened(0.15)
			c = c.darkened(r.randf() * 0.06)
			img.set_pixel(x, y, c)
	for k in 70:
		var x := r.randi_range(4, S - 6)
		var y := r.randi_range(4, S - 6)
		if n.get_noise_2d(x, y) + float(x) / S * 0.9 - 0.45 < 0.0:
			img.fill_rect(Rect2i(x, y, 3, 2), Color(0.3, 0.32, 0.34))
	var a := Vector2(30, 220)
	for b in [Vector2(90, 170), Vector2(140, 160), Vector2(200, 90)]:
		for k in 60:
			var p := a.lerp(b, float(k) / 60.0)
			img.fill_rect(Rect2i(int(p.x), int(p.y), 2, 2), Color(0.18, 0.18, 0.2))
		a = b
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- the hull -----------------------------------------------------------------------------------

## [half beam, keel y, sheer y] at boat x (linear between the stations).
func hull_at(x: float) -> Vector3:
	for i in HULL.size() - 1:
		var a: Array = HULL[i]
		var b: Array = HULL[i + 1]
		if x <= float(b[0]) or i == HULL.size() - 2:
			var t := clampf((x - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
			return Vector3(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t))
	return Vector3.ZERO


## The section's points on side s (+1 starboard): keel, chine, knuckle, deck edge.
func _section(x: float, s: float) -> Array:
	var h := hull_at(x)
	return [Vector3(x, h.y, 0.0), Vector3(x, h.y * 0.45, s * h.x * 0.8), Vector3(x, -0.2, s * h.x * 0.96),
		Vector3(x, DECK, s * h.x)]


## Breakpoints along the hull: the stations, every half metre, and the given extra cuts.
func _xs(extra: Array) -> Array:
	var out := {}
	for st in HULL:
		out[snappedf(float(st[0]), 0.001)] = true
	var x := -6.0
	while x < 6.8:
		out[snappedf(x, 0.001)] = true
		x += 0.5
	for e in extra:
		out[snappedf(float(e), 0.001)] = true
	var arr := out.keys()
	arr.sort()
	return arr.filter(func(v): return v >= -6.0 and v <= 6.8)


func _hull_shell() -> void:
	var bands := ["antifoul", "boot", "hull"]
	for i in HULL.size() - 1:
		var xa := float(HULL[i][0])
		var xb := float(HULL[i + 1][0])
		for s: float in [-1.0, 1.0]:
			var A := _section(xa, s)
			var B := _section(xb, s)
			for k in 3:
				var out := Vector3(0.0, -0.6 if k == 0 else 0.0, s)
				kb.quad(bands[k], A[k], B[k], B[k + 1], A[k + 1], out)
	# Bulwarks: outer skin, inner face and cap rail, every half metre; the gate left open on the port side.
	var xs := _xs([GATE.x, GATE.y, X0, X2])
	for i in xs.size() - 1:
		var xa := float(xs[i])
		var xb := float(xs[i + 1])
		var ha := hull_at(xa)
		var hb := hull_at(xb)
		for s: float in [-1.0, 1.0]:
			var gate := s < 0.0 and xa >= GATE.x - 0.001 and xb <= GATE.y + 0.001
			if gate:
				continue
			var oa := Vector3(xa, DECK, s * ha.x)
			var ob := Vector3(xb, DECK, s * hb.x)
			var ta := Vector3(xa, ha.z, s * ha.x)
			var tb := Vector3(xb, hb.z, s * hb.x)
			kb.quad("hull", oa, ob, tb, ta, Vector3(0, 0, s))
			var ia := Vector3(xa, DECK, s * (ha.x - 0.08))
			var ib := Vector3(xb, DECK, s * (hb.x - 0.08))
			var ja := Vector3(xa, ha.z, s * (ha.x - 0.08))
			var jb := Vector3(xb, hb.z, s * (hb.x - 0.08))
			kb.quad("bulwark_in", ia, ib, jb, ja, Vector3(0, 0, -s))
			# Cap rail: a timber capping a little wider than the bulwark.
			var c := 0.05
			var p := [Vector3(xa, ha.z, s * (ha.x + 0.04)), Vector3(xb, hb.z, s * (hb.x + 0.04)),
				Vector3(xb, hb.z, s * (hb.x - 0.12)), Vector3(xa, ha.z, s * (ha.x - 0.12))]
			var up := Vector3(0, c, 0)
			kb.quad("rail", p[0] + up, p[1] + up, p[2] + up, p[3] + up, Vector3.UP)
			kb.quad("rail", p[0], p[1], p[1] + up, p[0] + up, Vector3(0, 0, s))
			kb.quad("rail", p[3], p[2], p[2] + up, p[3] + up, Vector3(0, 0, -s))
			# Rubbing strake along the deck edge.
			var sa := Vector3(xa, DECK - 0.1, s * (ha.x + 0.07))
			var sb := Vector3(xb, DECK - 0.1, s * (hb.x + 0.07))
			var h2 := Vector3(0, 0.16, 0)
			kb.quad("strake", sa, sb, sb + h2, sa + h2, Vector3(0, 0, s))
			kb.quad("strake", sa + h2, sb + h2, Vector3(xb, DECK + 0.06, s * hb.x), Vector3(xa, DECK + 0.06, s * ha.x), Vector3(0, 1, s))
			kb.quad("strake", sa, sb, Vector3(xb, DECK - 0.1, s * hb.x), Vector3(xa, DECK - 0.1, s * ha.x), Vector3(0, -1, s))
		# Collision for the bulwarks: a wall each side, taller than drawn (keeps the player aboard).
		for s: float in [-1.0, 1.0]:
			if s < 0.0 and xa >= GATE.x - 0.001 and xb <= GATE.y + 0.001:
				continue
			var mid := Vector3((xa + xb) / 2.0, DECK + 0.75, s * ((ha.x + hb.x) / 2.0 - 0.04))
			var along := Vector3(xb - xa, 0.0, s * (hb.x - ha.x))
			var ln := along.length()
			var bas := Basis(along / ln, Vector3.UP, (along / ln).cross(Vector3.UP))
			_solid(boat_body, mid, Vector3(ln + 0.05, 1.5, 0.12), bas)
	# Gate posts.
	for gx: float in [GATE.x, GATE.y]:
		var h := hull_at(gx)
		kb.box("rail", Vector3(gx, (DECK + h.z) / 2.0 + 0.05, -(h.x - 0.04)), Vector3(0.1, h.z - DECK + 0.12, 0.14), Basis.IDENTITY, 0.02)
	# The transom: one face from keel to sheer, and its inner face above the deck.
	var x := -6.0
	var h0 := hull_at(x)
	var ring := []
	for s: float in [-1.0, 1.0]:
		var sec := _section(x, s)
		var pts := [Vector3(x, h0.z, s * h0.x), sec[3], sec[2], sec[1], sec[0]]
		if s > 0.0:
			pts.reverse()
		ring.append_array(pts)
	var ctr := Vector3(x, 0.2, 0.0)
	for i in ring.size():
		kb.tri("hull", ctr, ring[i], ring[(i + 1) % ring.size()], Vector3(-1, 0, 0))
	kb.quad("bulwark_in", Vector3(x + 0.08, DECK, -h0.x + 0.08), Vector3(x + 0.08, DECK, h0.x - 0.08),
		Vector3(x + 0.08, h0.z, h0.x - 0.08), Vector3(x + 0.08, h0.z, -h0.x + 0.08), Vector3(1, 0, 0))
	kb.box("rail", Vector3(x + 0.02, h0.z + 0.025, 0.0), Vector3(0.18, 0.05, h0.x * 2.0 + 0.06))
	_solid(boat_body, Vector3(x + 0.04, DECK + 0.75, 0.0), Vector3(0.12, 1.5, h0.x * 2.0))
	# A name board on the transom (dark plate, pale letters by the paint: a strip of trim).
	kb.box("trim", Vector3(x - 0.02, 0.78, 0.0), Vector3(0.03, 0.2, 1.4), Basis.IDENTITY, 0.01)
	for k in 6:
		kb.box("house", Vector3(x - 0.04, 0.78, -0.5 + k * 0.2), Vector3(0.02, 0.1, 0.11))


func _deck() -> void:
	var xs := _xs([X0, X2])
	for i in xs.size() - 1:
		var xa := float(xs[i])
		var xb := float(xs[i + 1])
		var wa := maxf(hull_at(xa).x - 0.08, 0.0)
		var wb := maxf(hull_at(xb).x - 0.08, 0.0)
		var y := DECK
		if xa >= X0 - 0.001 and xb <= X2 + 0.001:
			for s: float in [-1.0, 1.0]:
				kb.quad("deck", Vector3(xa, y, s * HW), Vector3(xb, y, s * HW), Vector3(xb, y, s * wb), Vector3(xa, y, s * wa), Vector3.UP)
		else:
			kb.quad("deck", Vector3(xa, y, -wa), Vector3(xb, y, -wb), Vector3(xb, y, wb), Vector3(xa, y, wa), Vector3.UP)
	# Floor collision: aft deck and the house, the foredeck narrower.
	_solid(boat_body, Vector3(-1.4, DECK - 0.15, 0.0), Vector3(9.2, 0.3, 3.8))
	_solid(boat_body, Vector3(4.6, DECK - 0.15, 0.0), Vector3(2.8, 0.3, 2.6))


# --- the deckhouse ------------------------------------------------------------------------------

## A wall in the plane through `o` along `ua` (a from a0 to a1, y from y0 to y1), outer face at d = 0 facing `on`,
## inner at d = -t; `holes` [a_lo, a_hi, y_lo, y_hi] (one per run along a). Draws both faces and the reveals, puts
## glass in holes marked with a fifth element true, and solid boxes for the pieces.
func _wall(k, o: Vector3, ua: Vector3, on: Vector3, a0: float, a1: float, y0: float, y1: float, holes: Array,
		kout: String, kin: String, t := WALL_T) -> void:
	var P := func(a: float, y: float, d: float) -> Vector3: return o + ua * a + Vector3.UP * y + on * d
	var cuts := {a0: true, a1: true}
	for hl in holes:
		cuts[float(hl[0])] = true
		cuts[float(hl[1])] = true
	var cs := cuts.keys()
	cs.sort()
	var bas := Basis(ua, Vector3.UP, on)
	for i in cs.size() - 1:
		var c0 := float(cs[i])
		var c1 := float(cs[i + 1])
		var pieces := [[y0, y1]]
		for hl in holes:
			if float(hl[0]) <= c0 + 0.001 and float(hl[1]) >= c1 - 0.001:
				pieces = [[y0, float(hl[2])], [float(hl[3]), y1]]
		for pc in pieces:
			var ya := float(pc[0])
			var yb := float(pc[1])
			if yb - ya < 0.005:
				continue
			kb.quad(kout, P.call(c0, ya, 0.0), P.call(c1, ya, 0.0), P.call(c1, yb, 0.0), P.call(c0, yb, 0.0), on)
			kb.quad(kin, P.call(c0, ya, -t), P.call(c1, ya, -t), P.call(c1, yb, -t), P.call(c0, yb, -t), -on)
			var ctr: Vector3 = P.call((c0 + c1) / 2.0, (ya + yb) / 2.0, -t / 2.0)
			_solid(boat_body, ctr, Vector3(c1 - c0, yb - ya, t + 0.02), bas)
	for hl in holes:
		var al := float(hl[0])
		var ah := float(hl[1])
		var yl := float(hl[2])
		var yh := float(hl[3])
		# Reveals.
		kb.quad(kin, P.call(al, yl, 0.0), P.call(ah, yl, 0.0), P.call(ah, yl, -t), P.call(al, yl, -t), Vector3.UP)
		kb.quad(kin, P.call(al, yh, 0.0), P.call(ah, yh, 0.0), P.call(ah, yh, -t), P.call(al, yh, -t), Vector3.DOWN)
		kb.quad(kin, P.call(al, yl, 0.0), P.call(al, yh, 0.0), P.call(al, yh, -t), P.call(al, yl, -t), ua)
		kb.quad(kin, P.call(ah, yl, 0.0), P.call(ah, yh, 0.0), P.call(ah, yh, -t), P.call(ah, yl, -t), -ua)
		if hl.size() > 4 and hl[4]:
			# A frame proud of the outer face, a sill, and dirty glass seen from both sides.
			var fr := 0.05
			for side in [[al - fr / 2.0, al - fr / 2.0], [ah + fr / 2.0, ah + fr / 2.0]]:
				k.box("trim", P.call(side[0], (yl + yh) / 2.0, 0.015), Vector3(fr, yh - yl + fr * 2.0, 0.05), bas)
			k.box("trim", P.call((al + ah) / 2.0, yh + fr / 2.0, 0.015), Vector3(ah - al + fr * 2.0, fr, 0.05), bas)
			k.box("trim", P.call((al + ah) / 2.0, yl - 0.03, 0.03), Vector3(ah - al + 0.14, 0.05, 0.09), bas, 0.01)
			var g0: Vector3 = P.call(al, yl, -t * 0.5)
			var g1: Vector3 = P.call(ah, yl, -t * 0.5)
			var g2: Vector3 = P.call(ah, yh, -t * 0.5)
			var g3: Vector3 = P.call(al, yh, -t * 0.5)
			k.quad("glass", g0, g1, g2, g3, on)
			k.quad("glass", g0, g1, g2, g3, -on)


func _deckhouse() -> void:
	var L := X2 - X0
	# Sides: starboard (bunk side) and port (galley side). Windows: cabin pair, wheelhouse pair.
	var wh := [[4.25, 5.25, 1.4, 2.35, true], [5.4, 6.4, 1.4, 2.35, true]]
	var sb := [[1.0, 1.6, 1.55, 1.95, true], [2.2, 2.8, 1.55, 1.95, true]] + wh
	var pt := [[0.6, 1.2, 1.55, 1.95, true], [2.65, 3.35, 1.5, 1.95, true]] + wh
	_wall(kb, Vector3(X0, 0.0, HW), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.0, L, DECK, ROOF, sb, "house", "panel")
	_wall(kb, Vector3(X0, 0.0, -HW), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.0, L, DECK, ROOF, pt, "house", "panel")
	# Aft wall with the cabin door (hinged on the starboard jamb) and two small lights.
	var door := [HW - 0.48, HW + 0.48, DECK, DECK + 1.95]
	_wall(kb, Vector3(X0, 0.0, -HW), Vector3(0, 0, 1), Vector3(-1, 0, 0), 0.0, HW * 2.0, DECK, ROOF,
		[[0.3, 0.75, 1.55, 1.95, true], door, [HW * 2.0 - 0.75, HW * 2.0 - 0.3, 1.55, 1.95, true]], "house", "panel")
	# The bulkhead between cabin and wheelhouse, a doorway in the middle.
	_wall(kb, Vector3(X1 + 0.035, 0.0, -HW + WALL_T), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.0, HW * 2.0 - WALL_T * 2.0,
		DECK, ROOF, [[HW - WALL_T - 0.43, HW - WALL_T + 0.43, DECK, DECK + 1.95]], "panel", "panel")
	# Front: three windows across.
	_wall(kb, Vector3(X2, 0.0, -HW), Vector3(0, 0, 1), Vector3(1, 0, 0), 0.0, HW * 2.0, DECK, ROOF,
		[[0.12, 1.02, 1.45, 2.4, true], [1.2, 2.1, 1.45, 2.4, true], [2.28, 3.18, 1.45, 2.4, true]], "house", "panel")
	# Roof with an overhang (a visor over the front windows), the ceilings under it, a grab rail.
	kb.box("roof", Vector3((X0 + X2) / 2.0 + 0.1, ROOF + 0.06, 0.0), Vector3(L + 0.5, 0.12, HW * 2.0 + 0.24), Basis.IDENTITY, 0.04)
	kb.box("trim", Vector3(X2 + 0.32, ROOF - 0.02, 0.0), Vector3(0.18, 0.06, HW * 2.0 + 0.2), Basis(Vector3(0, 0, 1), 0.3), 0.01)
	_solid(boat_body, Vector3((X0 + X2) / 2.0, ROOF + 0.06, 0.0), Vector3(L, 0.12, HW * 2.0))
	for xr in [[X0 + WALL_T, X1], [X1 + WALL_T, X2 - WALL_T]]:
		kb.quad("ceil", Vector3(xr[0], ROOF - 0.04, -HW + WALL_T), Vector3(xr[1], ROOF - 0.04, -HW + WALL_T),
			Vector3(xr[1], ROOF - 0.04, HW - WALL_T), Vector3(xr[0], ROOF - 0.04, HW - WALL_T), Vector3.DOWN)
	for xb: float in [-2.4, -0.9, 1.8]:
		kn.box("in_wood", Vector3(xb, ROOF - 0.09, 0.0), Vector3(0.1, 0.1, HW * 2.0 - 0.16))
	for s: float in [-1.0, 1.0]:
		for xp: float in [X0 + 0.4, X2 - 0.5]:
			kn.cyl("steel", Vector3(xp, ROOF + 0.12, s * (HW - 0.12)), Vector3(xp, ROOF + 0.3, s * (HW - 0.12)), 0.02, 5, false)
		kn.cyl("steel", Vector3(X0 + 0.4, ROOF + 0.3, s * (HW - 0.12)), Vector3(X2 - 0.5, ROOF + 0.3, s * (HW - 0.12)), 0.022, 6)
		# Rust bleeding from the roof's edge and the window corners, and a drip rail.
		kb.box("trim", Vector3((X0 + X2) / 2.0, ROOF - 0.1, s * (HW + 0.03)), Vector3(L, 0.05, 0.04))
	# Floors: cabin (round the hatch) and wheelhouse.
	var hx := Vector2(-2.05, -1.35)
	var hz := 0.35
	var y := DECK + 0.003
	var fl := [[X0, hx.x, -HW, HW], [hx.y, X1, -HW, HW], [hx.x, hx.y, -HW, -hz], [hx.x, hx.y, hz, HW], [X1, X2, -HW, HW]]
	for r in fl:
		kb.quad("floor", Vector3(r[0], y, r[2]), Vector3(r[1], y, r[2]), Vector3(r[1], y, r[3]), Vector3(r[0], y, r[3]), Vector3.UP)
	# Skirting.
	for s: float in [-1.0, 1.0]:
		kn.box("in_wood", Vector3((X0 + X1) / 2.0, DECK + 0.05, s * (HW - WALL_T - 0.012)), Vector3(X1 - X0, 0.1, 0.025))
	# Door frame and leaf.
	var foot := Vector3(X0 + 0.035, DECK, 0.0)
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: kb.box(m, at, dims, Basis.IDENTITY, 0.01),
		"trim", null, foot, true, 0.8, 1.87, 0.12, 0.08, 0.08)
	_door = Node3D.new()
	_door.name = "CabinDoor"
	_door.position = Vector3(X0 + 0.035, DECK + 0.02, 0.4)
	boat.add_child(_door)
	var leaf := MeshInstance3D.new()
	leaf.mesh = _leaf_mesh(0.8, 1.85, 0.045)
	leaf.material_override = mats["door"]
	_door.add_child(leaf)
	var lb := StaticBody3D.new()
	lb.name = "DoorBody"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.06, 1.85, 0.8)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.925, -0.4)
	lb.add_child(cs)
	_door.add_child(lb)
	lb.set_meta("tip", "use")
	lb.set_meta("prompt", func() -> String: return "%s: %s the cabin door" % [Game.prompt_key("interact"), "Shut" if door_open else "Open"])
	lb.set_meta("action", _door_use)
	_set_door()


## A door leaf in its pivot's frame: hinge at the origin, the leaf running along -z, thin along x, both faces mapped
## onto the whole door texture.
func _leaf_mesh(wd: float, ht: float, th: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var x := side * th / 2.0
		var q := [Vector3(x, 0, 0), Vector3(x, 0, -wd), Vector3(x, ht, -wd), Vector3(x, ht, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		if side > 0.0:
			uv = [Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]
		var idx := [0, 1, 2, 0, 2, 3] if side < 0.0 else [0, 2, 1, 0, 3, 2]
		for i in idx:
			s.set_normal(Vector3(side, 0, 0))
			s.set_uv(uv[i])
			s.add_vertex(q[i])
	# Edges (plain steel colour from the texture's frame corner).
	for e in [[Vector3(0, 0, -wd), Vector3(0, ht, -wd), Vector3(0, 0, -1)], [Vector3(0, ht, 0), Vector3(0, ht, -wd), Vector3(0, 1, 0)]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var n: Vector3 = e[2]
		var off := Vector3(th / 2.0, 0, 0)
		var q := [a - off, a + off, b + off, b - off]
		for i: float in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
			s.set_normal(n)
			s.set_uv(Vector2(0.02, 0.02))
			s.add_vertex(q[i])
	return s.commit()


func _door_use() -> void:
	door_open = not door_open
	_set_door()


func _set_door() -> void:
	if _door != null:
		_door.rotation.y = deg_to_rad(168.0) if door_open else 0.0


func _cabin() -> void:
	# THE BUNK along the starboard side: a timber box with a lee board, mattress, rumpled blanket, pillow, a shelf of
	# books and tins over it, a reading light.
	var bx := Vector2(-3.3, -1.2)
	var bz := Vector2(0.85, HW - WALL_T)
	var bc := Vector3((bx.x + bx.y) / 2.0, 0.0, (bz.x + bz.y) / 2.0)
	var blen := bx.y - bx.x
	var bwid := bz.y - bz.x
	kn.box("in_wood", Vector3(bc.x, DECK + 0.2, bc.z), Vector3(blen, 0.4, bwid), Basis.IDENTITY, 0.02)
	kn.box("in_wood", Vector3(bc.x, DECK + 0.47, bz.x + 0.03), Vector3(blen, 0.14, 0.05), Basis.IDENTITY, 0.015)
	kn.box("sheet", Vector3(bc.x, DECK + 0.47, bc.z + 0.02), Vector3(blen - 0.06, 0.12, bwid - 0.08), Basis.IDENTITY, 0.04)
	kn.box("blanket", Vector3(bc.x + 0.35, DECK + 0.55, bc.z + 0.01), Vector3(blen * 0.62, 0.08, bwid - 0.06), Basis(Vector3.UP, 0.04), 0.035)
	kn.box("blanket", Vector3(bc.x - 0.15, DECK + 0.58, bc.z - 0.12), Vector3(0.5, 0.1, 0.45), Basis(Vector3.UP, 0.5), 0.045)
	kn.box("sheet", Vector3(bx.x + 0.28, DECK + 0.6, bc.z + 0.04), Vector3(0.36, 0.13, 0.5), Basis(Vector3.UP, -0.08), 0.05)
	kn.box("in_wood", Vector3(bc.x, 1.95, bz.y - 0.12), Vector3(blen, 0.03, 0.2))
	kn.box("in_wood", Vector3(bc.x, 2.03, bz.y - 0.02), Vector3(blen, 0.14, 0.02))
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	var x := bx.x + 0.08
	while x < bx.y - 0.4:
		var bw2 := r.randf_range(0.03, 0.06)
		var bh := r.randf_range(0.16, 0.24)
		kn.box("blanket" if r.randf() < 0.4 else ("tins" if r.randf() < 0.5 else "in_tarp"), Vector3(x + bw2 / 2.0, 1.965 + bh / 2.0, bz.y - 0.13),
			Vector3(bw2, bh, 0.15), Basis(Vector3(0, 0, 1), r.randf_range(-0.08, 0.08)))
		x += bw2 + 0.005
	kn.cyl("tins", Vector3(bx.y - 0.3, 1.965, bz.y - 0.12), Vector3(bx.y - 0.3, 2.08, bz.y - 0.12), 0.045, 8)
	kn.cyl("tins", Vector3(bx.y - 0.18, 1.965, bz.y - 0.12), Vector3(bx.y - 0.18, 2.1, bz.y - 0.12), 0.035, 8)
	_solid(boat_body, Vector3(bc.x, DECK + 0.25, bc.z), Vector3(blen, 0.5, bwid))
	# A guitar leaning against the bunk's foot: body of two lobes, a neck and head.
	var gb := Basis(Vector3(0, 0, 1), 0.3) * Basis(Vector3.UP, PI / 2.0)
	var gfoot := Vector3(bx.y + 0.2, DECK + 0.02, 1.25)
	var gup := gb * Vector3.UP
	kn.box("crate", gfoot + gup * 0.18, Vector3(0.36, 0.3, 0.1), gb, 0.08)
	kn.box("crate", gfoot + gup * 0.44, Vector3(0.28, 0.24, 0.1), gb, 0.07)
	kn.cyl("in_dark", gfoot + gup * 0.3 + gb * Vector3(0, 0, 0.051), gfoot + gup * 0.3 + gb * Vector3(0, 0, 0.055), 0.05, 10)
	kn.box("in_dark", gfoot + gup * 0.82, Vector3(0.05, 0.6, 0.04), gb)
	kn.box("in_wood", gfoot + gup * 1.17, Vector3(0.08, 0.16, 0.035), gb, 0.01)
	# THE GALLEY along the port side, forward: cupboards, a worktop, a two-ring stove with a pot, a sink, a shelf of
	# tins with a fiddle rail, a kettle.
	var gx := Vector2(-1.25, X1 - 0.02)
	var gz := Vector2(-HW + WALL_T, -1.05)
	var gc := Vector3((gx.x + gx.y) / 2.0, 0.0, (gz.x + gz.y) / 2.0)
	kn.box("in_wood", Vector3(gc.x, DECK + 0.42, gc.z), Vector3(gx.y - gx.x, 0.84, gz.y - gz.x), Basis.IDENTITY, 0.015)
	kn.box("in_steel", Vector3(gc.x, DECK + 0.86, gc.z), Vector3(gx.y - gx.x + 0.02, 0.04, gz.y - gz.x + 0.03), Basis.IDENTITY, 0.01)
	for k in 3:
		var cx := gx.x + (gx.y - gx.x) * (k + 0.5) / 3.0
		kn.box("in_wood", Vector3(cx, DECK + 0.42, gz.y + 0.005), Vector3((gx.y - gx.x) / 3.0 - 0.04, 0.7, 0.02))
		kn.box("in_steel", Vector3(cx, DECK + 0.7, gz.y + 0.02), Vector3(0.12, 0.02, 0.02))
	var stove := Vector3(-0.95, DECK + 0.88, gc.z)
	kn.box("in_dark", stove + Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.44), Basis.IDENTITY, 0.01)
	for dx: float in [-0.12, 0.12]:
		kn.ring("in_steel", stove + Vector3(dx, 0.07, 0), Vector3.UP, 0.09, 0.05, 0.02, 10)
	kn.cyl("tins", stove + Vector3(-0.12, 0.08, 0), stove + Vector3(-0.12, 0.26, 0), 0.11, 10)
	kn.cyl("in_dark", stove + Vector3(-0.12, 0.26, 0), stove + Vector3(-0.12, 0.28, 0), 0.115, 10)
	kn.cyl("in_steel", stove + Vector3(-0.12, 0.27, 0.1), stove + Vector3(-0.12, 0.29, 0.25), 0.012, 5)
	kn.cyl("in_steel", stove + Vector3(0.12, 0.08, 0), stove + Vector3(0.12, 0.2, 0), 0.07, 8, true, 0.045)
	var sink := Vector3(-0.05, DECK + 0.88, gc.z)
	kn.box("in_dark", sink + Vector3(0, 0.0, 0), Vector3(0.4, 0.02, 0.34))
	kn.cyl("in_steel", sink + Vector3(0, 0.0, -0.2), sink + Vector3(0, 0.3, -0.2), 0.015, 5)
	kn.cyl("in_steel", sink + Vector3(0, 0.3, -0.2), sink + Vector3(0, 0.3, -0.08), 0.015, 5)
	kn.box("in_wood", Vector3(gc.x, 1.7, gz.x + 0.1), Vector3(gx.y - gx.x, 0.03, 0.18))
	kn.box("in_wood", Vector3(gc.x, 1.76, gz.x + 0.19), Vector3(gx.y - gx.x, 0.03, 0.015))
	var tx := gx.x + 0.1
	while tx < gx.y - 0.1:
		var tr := 0.035 + float(hash(int(tx * 100.0)) % 3) * 0.01
		kn.cyl("tins", Vector3(tx, 1.715, gz.x + 0.1), Vector3(tx, 1.715 + 0.08 + tr, gz.x + 0.1), tr, 8)
		tx += tr * 2.0 + 0.03
	_solid(boat_body, Vector3(gc.x, DECK + 0.45, gc.z), Vector3(gx.y - gx.x, 0.9, gz.y - gz.x))
	# Crates under a tarp in the aft port corner, lashed.
	var cc := Vector3(-2.8, DECK, -1.22)
	kn.box("crate", cc + Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 0.6), Basis.IDENTITY, 0.02)
	kn.box("crate", cc + Vector3(0.05, 0.72, 0.02), Vector3(0.6, 0.44, 0.5), Basis(Vector3.UP, 0.1), 0.02)
	kn.box("in_tarp", cc + Vector3(0.02, 0.62, 0.0), Vector3(0.86, 0.64, 0.66), Basis(Vector3.UP, 0.04), 0.12)
	kn.box("in_tarp", cc + Vector3(0.05, 0.96, 0.02), Vector3(0.66, 0.08, 0.56), Basis(Vector3.UP, 0.1), 0.04)
	for dz: float in [-0.2, 0.2]:
		kn.box("rope", cc + Vector3(0, 0.55, dz), Vector3(0.9, 1.0, 0.025), Basis.IDENTITY, 0.0, ["+y", "-y"])
	_solid(boat_body, cc + Vector3(0, 0.5, 0), Vector3(0.86, 1.0, 0.66))
	# THE HIDDEN COMPARTMENT: a hatch flush in the floor, a ring pull; under it a lined well with packets and a tin.
	var hc := Vector3(-1.7, DECK, 0.0)
	for k in 4:
		var dims := [Vector3(0.7, 0.4, 0.02), Vector3(0.7, 0.4, 0.02), Vector3(0.02, 0.4, 0.7), Vector3(0.02, 0.4, 0.7)]
		var offs := [Vector3(0, -0.2, -0.35), Vector3(0, -0.2, 0.35), Vector3(-0.35, -0.2, 0), Vector3(0.35, -0.2, 0)]
		kn.box("in_dark", hc + offs[k], dims[k])
	kn.quad("in_dark", hc + Vector3(-0.35, -0.4, -0.35), hc + Vector3(0.35, -0.4, -0.35), hc + Vector3(0.35, -0.4, 0.35), hc + Vector3(-0.35, -0.4, 0.35), Vector3.UP)
	for p: Vector3 in [Vector3(-0.15, -0.31, -0.12), Vector3(0.12, -0.31, -0.1), Vector3(-0.1, -0.31, 0.14), Vector3(0.0, -0.19, 0.0)]:
		kn.box("in_tarp", hc + p, Vector3(0.24, 0.16, 0.2), Basis(Vector3.UP, p.x * 3.0), 0.03)
	kn.box("tins", hc + Vector3(0.2, -0.33, 0.18), Vector3(0.2, 0.12, 0.14), Basis.IDENTITY, 0.01)
	_hatch = Node3D.new()
	_hatch.name = "Hatch"
	_hatch.position = hc + Vector3(0.0, 0.005, -0.35)
	hull.add_child(_hatch)
	var hk := Kit.new()
	hk.tile = kn.tile
	hk.box("floor", Vector3(0, 0.0, 0.35), Vector3(0.7, 0.025, 0.7), Basis.IDENTITY, 0.004)
	hk.box("in_dark", Vector3(0, 0.0, 0.0), Vector3(0.72, 0.03, 0.03))
	hk.box("in_dark", Vector3(0, 0.0, 0.7), Vector3(0.72, 0.03, 0.03))
	hk.ring("in_steel", Vector3(0.0, 0.016, 0.6), Vector3.UP, 0.04, 0.03, 0.01, 8)
	hk.commit(_hatch, mats, 0.0, "hatch")
	# A stool, a bucket, oilskins on a hook by the door, a hanging storm lamp, a calendar of tide tables.
	kn.cyl("in_wood", Vector3(-0.9, DECK, 0.35), Vector3(-0.9, DECK + 0.45, 0.35), 0.17, 10)
	kn.cyl("in_wood", Vector3(-0.9, DECK + 0.45, 0.35), Vector3(-0.9, DECK + 0.49, 0.35), 0.2, 10)
	kn.box("in_tarp", Vector3(X0 + WALL_T + 0.08, 1.55, -0.95), Vector3(0.12, 0.85, 0.42), Basis.IDENTITY, 0.06)
	kn.box("in_tarp", Vector3(X0 + WALL_T + 0.08, 1.75, -0.6), Vector3(0.1, 0.55, 0.3), Basis.IDENTITY, 0.05)
	kn.box("chart", Vector3(X1 - 0.005, 1.55, 1.05), Vector3(0.01, 0.4, 0.3))
	var lamp := Vector3(-1.6, ROOF - 0.42, 0.1)
	kn.cyl("in_steel", lamp + Vector3(0, 0.38, 0), lamp + Vector3(0, 0.14, 0), 0.006, 4, false)
	kn.cyl("in_steel", lamp + Vector3(0, 0.0, 0), lamp + Vector3(0, 0.04, 0), 0.07, 8)
	kn.cyl("in_bulb", lamp + Vector3(0, 0.04, 0), lamp + Vector3(0, 0.12, 0), 0.05, 8, false)
	kn.cyl("in_steel", lamp + Vector3(0, 0.12, 0), lamp + Vector3(0, 0.15, 0), 0.07, 8, true, 0.02)
	# A rag rug on the floor.
	kn.box("blanket", Vector3(-0.6, DECK + 0.008, 0.1), Vector3(0.9, 0.01, 0.6), Basis(Vector3.UP, 0.1))


func _wheelhouse() -> void:
	# The console across the front: a sloped top, the wheel, throttles, a compass, gauges, a radio set.
	var cx := X2 - WALL_T - 0.28
	kn.box("in_wood", Vector3(cx, DECK + 0.48, 0.0), Vector3(0.56, 0.96, HW * 2.0 - 0.2), Basis.IDENTITY, 0.02)
	kn.box("in_dark", Vector3(cx - 0.02, DECK + 1.02, 0.0), Vector3(0.52, 0.06, HW * 2.0 - 0.24), Basis(Vector3(0, 0, 1), 0.35), 0.015)
	_solid(boat_body, Vector3(cx, DECK + 0.5, 0.0), Vector3(0.56, 1.0, HW * 2.0 - 0.2))
	var wheel := Vector3(cx - 0.34, DECK + 1.05, 0.35)
	var wax := Vector3(-1, 0.35, 0).normalized()
	kn.cyl("in_steel", wheel + wax * 0.2, wheel - wax * 0.08, 0.035, 8)
	kn.ring("in_wood", wheel, wax, 0.3, 0.26, 0.04, 14)
	var side := wax.cross(Vector3.UP).normalized()
	var up := side.cross(wax).normalized()
	for k in 6:
		var a := TAU * k / 6.0
		var dir := side * cos(a) + up * sin(a)
		kn.cyl("in_wood", wheel, wheel + dir * 0.27, 0.014, 5, false)
		kn.cyl("in_wood", wheel + dir * 0.3, wheel + dir * 0.4, 0.018, 6, true, 0.012)
	kn.cyl("in_steel", wheel - wax * 0.03, wheel + wax * 0.03, 0.05, 8)
	# Throttles and gear lever to the port side of the wheel.
	for dz: float in [-0.2, -0.32]:
		kn.box("in_steel", Vector3(cx - 0.1, DECK + 1.1, dz), Vector3(0.12, 0.05, 0.05))
		kn.cyl("in_steel", Vector3(cx - 0.12, DECK + 1.12, dz), Vector3(cx - 0.28, DECK + 1.3, dz), 0.012, 5)
		kn.cyl("in_dark", Vector3(cx - 0.28, DECK + 1.3, dz), Vector3(cx - 0.3, DECK + 1.34, dz), 0.03, 6)
	# Compass binnacle on the centreline and three gauges.
	kn.cyl("in_steel", Vector3(cx - 0.02, DECK + 1.07, 0.0), Vector3(cx - 0.02, DECK + 1.2, 0.0), 0.09, 10)
	kn.cyl("gauge", Vector3(cx - 0.02, DECK + 1.2, 0.0), Vector3(cx - 0.02, DECK + 1.23, 0.0), 0.08, 10, true, 0.04)
	for k in 3:
		var gz := 0.7 + k * 0.17
		var gp := Vector3(cx - 0.05, DECK + 1.07, gz)
		kn.cyl("in_dark", gp, gp + Vector3(-0.03, 0.08, 0), 0.06, 8)
		kn.cyl("gauge", gp + Vector3(-0.03, 0.08, 0), gp + Vector3(-0.035, 0.09, 0), 0.05, 8)
	# The radio: a set on a bracket under the port window header, handset on its hook.
	var rp := Vector3(cx + 0.05, DECK + 1.2, -1.05)
	kn.box("in_dark", rp, Vector3(0.28, 0.16, 0.42), Basis.IDENTITY, 0.02)
	kn.box("screen", rp + Vector3(-0.142, 0.03, -0.06), Vector3(0.01, 0.05, 0.18))
	for k in 3:
		kn.cyl("in_steel", rp + Vector3(-0.14, -0.04, 0.05 + k * 0.06), rp + Vector3(-0.17, -0.04, 0.05 + k * 0.06), 0.018, 6)
	kn.box("in_dark", rp + Vector3(-0.12, 0.0, 0.26), Vector3(0.05, 0.14, 0.06), Basis.IDENTITY, 0.015)
	kn.cyl("in_dark", rp + Vector3(-0.1, -0.06, 0.26), rp + Vector3(-0.1, -0.3, 0.32), 0.008, 4, false)
	kn.cyl("in_steel", rp + Vector3(0.1, 0.08, 0.15), rp + Vector3(0.1, 1.1, 0.15), 0.01, 4, false)
	# THE CHART TABLE on the starboard side: a sloped top with a chart, dividers, a mug; a gooseneck lamp.
	var ct := Vector3(1.45, DECK, HW - WALL_T - 0.3)
	kn.box("in_wood", ct + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.6), Basis.IDENTITY, 0.02)
	kn.box("in_wood", ct + Vector3(0, 0.92, 0), Vector3(1.04, 0.05, 0.64), Basis(Vector3(1, 0, 0), -0.08), 0.01)
	kn.box("chart", ct + Vector3(0.05, 0.95, -0.02), Vector3(0.8, 0.006, 0.5), Basis(Vector3(1, 0, 0), -0.08))
	kn.cyl("in_steel", ct + Vector3(-0.15, 0.96, -0.1), ct + Vector3(0.05, 0.965, -0.05), 0.006, 4, false)
	kn.cyl("crate", ct + Vector3(0.38, 0.94, 0.15), ct + Vector3(0.38, 1.04, 0.15), 0.04, 8)
	var lb := ct + Vector3(-0.4, 0.95, 0.22)
	kn.cyl("in_dark", lb, lb + Vector3(0, 0.03, 0), 0.06, 8)
	kn.cyl("in_steel", lb + Vector3(0, 0.03, 0), lb + Vector3(0.05, 0.45, -0.05), 0.01, 5, false)
	kn.cyl("in_steel", lb + Vector3(0.05, 0.45, -0.05), lb + Vector3(0.2, 0.5, -0.15), 0.01, 5, false)
	kn.cyl("in_dark", lb + Vector3(0.2, 0.5, -0.15), lb + Vector3(0.26, 0.4, -0.2), 0.03, 8, false, 0.07)
	kn.cyl("in_bulb", lb + Vector3(0.255, 0.405, -0.195), lb + Vector3(0.26, 0.4, -0.2), 0.06, 8)
	_solid(boat_body, ct + Vector3(0, 0.47, 0), Vector3(1.0, 0.94, 0.6))
	# The helm stool and a coat on a hook.
	var st := Vector3(2.2, DECK, 0.35)
	kn.cyl("in_steel", st, st + Vector3(0, 0.62, 0), 0.03, 6)
	kn.cyl("in_steel", st, st + Vector3(0, 0.03, 0), 0.22, 8)
	kn.cyl("blanket", st + Vector3(0, 0.62, 0), st + Vector3(0, 0.7, 0), 0.19, 10)
	kn.box("in_tarp", Vector3(X1 + 0.12, 1.6, -1.25), Vector3(0.12, 0.8, 0.4), Basis.IDENTITY, 0.05)
	# A dim red night lamp on the ceiling.
	kn.box("in_dark", Vector3(2.2, ROOF - 0.07, -0.6), Vector3(0.16, 0.04, 0.1))
	kn.box("red_lamp", Vector3(2.2, ROOF - 0.095, -0.6), Vector3(0.12, 0.012, 0.07))


func _on_deck() -> void:
	# Aft deck: cargo under a tarp (starboard), fish boxes, a coil, a jerry can, an engine hatch, a work light.
	var cg := Vector3(-4.9, DECK, 1.0)
	kb.box("wood", cg + Vector3(-0.25, 0.3, 0), Vector3(0.7, 0.6, 0.9), Basis.IDENTITY, 0.02)
	kb.box("wood", cg + Vector3(0.45, 0.25, -0.05), Vector3(0.6, 0.5, 0.8), Basis(Vector3.UP, 0.08), 0.02)
	kb.box("wood", cg + Vector3(0.0, 0.78, 0.05), Vector3(0.7, 0.36, 0.7), Basis(Vector3.UP, -0.06), 0.02)
	kb.box("tarp", cg + Vector3(0.05, 0.5, 0.0), Vector3(1.5, 1.0, 1.0), Basis(Vector3.UP, 0.02), 0.22)
	kb.box("tarp", cg + Vector3(-0.05, 0.98, 0.04), Vector3(0.8, 0.1, 0.75), Basis(Vector3.UP, -0.05), 0.05)
	for dx: float in [-0.45, 0.4]:
		kb.box("rope", cg + Vector3(dx, 0.5, 0), Vector3(0.03, 1.04, 1.04), Basis.IDENTITY, 0.0, ["+x", "-x"])
	_solid(boat_body, cg + Vector3(0.05, 0.5, 0), Vector3(1.5, 1.0, 1.0))
	for k in 3:
		var fp := Vector3(-5.55, DECK + 0.14 + k * 0.27, -0.4 + (k % 2) * 0.05)
		kb.box("plastic", fp, Vector3(0.55, 0.26, 0.75), Basis(Vector3.UP, k * 0.06), 0.03)
		kb.box("black", fp + Vector3(0, 0.1, 0), Vector3(0.49, 0.03, 0.69), Basis(Vector3.UP, k * 0.06))
	_solid(boat_body, Vector3(-5.55, DECK + 0.4, -0.38), Vector3(0.6, 0.8, 0.8))
	kb.ring("rope", Vector3(-4.0, DECK + 0.05, 0.25), Vector3.UP, 0.32, 0.12, 0.1, 12)
	kb.ring("rope", Vector3(-4.0, DECK + 0.13, 0.25), Vector3.UP, 0.27, 0.13, 0.08, 12)
	kb.box("paint_r", Vector3(-3.7, DECK + 0.23, 1.45), Vector3(0.18, 0.46, 0.34), Basis.IDENTITY, 0.03)
	kb.box("paint_r", Vector3(-3.7, DECK + 0.5, 1.38), Vector3(0.06, 0.08, 0.1))
	kb.box("steel", Vector3(-4.85, DECK + 0.01, -0.3), Vector3(0.9, 0.03, 0.7), Basis.IDENTITY, 0.01)
	kb.box("rust", Vector3(-4.85, DECK + 0.025, -0.3), Vector3(0.7, 0.01, 0.5))
	# Cleats: stern pair, midships, bow.
	for c: Vector3 in [Vector3(-5.6, 0, -1.45), Vector3(-5.6, 0, 1.45), Vector3(-0.2, 0, -1.85), Vector3(5.3, 0, -0.75), Vector3(5.3, 0, 0.75)]:
		var h := hull_at(c.x)
		var p := Vector3(c.x, h.z + 0.07, c.z)
		kb.box("steel", p + Vector3(0, 0.04, 0), Vector3(0.3, 0.05, 0.07), Basis.IDENTITY, 0.015)
		kb.box("steel", p, Vector3(0.12, 0.07, 0.06))
	# A work light over the aft deck on the deckhouse's back wall.
	kb.box("steel", Vector3(X0 - 0.12, 2.45, -0.9), Vector3(0.2, 0.14, 0.26), Basis.IDENTITY, 0.02)
	kb.box("bulb", Vector3(X0 - 0.2, 2.43, -0.9), Vector3(0.02, 0.1, 0.2))
	# Roof: the mast with a radar scanner, a whip aerial, the masthead light; a life ring; a liferaft canister.
	var m := Vector3(1.9, ROOF + 0.12, 0.0)
	kb.cyl("steel", m, m + Vector3(0, 2.6, 0), 0.06, 8, true, 0.04)
	kb.box("steel", m + Vector3(0, 1.3, 0), Vector3(0.05, 0.05, 1.4))
	kb.box("steel", m + Vector3(0.1, 1.55, 0), Vector3(0.5, 0.18, 0.32), Basis.IDENTITY, 0.03)
	kb.box("roof", m + Vector3(0.1, 1.72, 0), Vector3(0.12, 0.08, 1.3), Basis(Vector3.UP, 0.4), 0.02)
	kb.cyl("white_lamp", m + Vector3(0, 2.6, 0), m + Vector3(0, 2.72, 0), 0.05, 8)
	kb.cyl("black", m + Vector3(0.3, 0.0, -0.9), m + Vector3(0.3, 3.2, -0.9), 0.012, 4)
	kb.box("red_lamp", m + Vector3(0, 1.3, -0.72), Vector3(0.08, 0.1, 0.06))
	kb.box("green_lamp", m + Vector3(0, 1.3, 0.72), Vector3(0.08, 0.1, 0.06))
	kb.cyl("paint_r", Vector3(-1.0, ROOF + 0.12, -0.3), Vector3(-1.0, ROOF + 0.12, 0.5), 0.26, 10)
	kb.box("steel", Vector3(-1.0, ROOF + 0.15, 0.1), Vector3(0.5, 0.05, 0.9))
	kb.ring("paint_y", Vector3(-2.2, 1.6, HW + 0.05), Vector3(0, 0, 1), 0.34, 0.22, 0.1, 14)
	# Foredeck: a winch, the anchor at the stem, chain, a heap of nets, a hatch.
	var wn := Vector3(4.3, DECK, 0.0)
	kb.box("rust", wn + Vector3(0, 0.2, 0), Vector3(0.5, 0.4, 0.7), Basis.IDENTITY, 0.04)
	kb.cyl("steel", wn + Vector3(0, 0.45, -0.5), wn + Vector3(0, 0.45, 0.5), 0.17, 10)
	kb.cyl("rust", wn + Vector3(0, 0.45, -0.62), wn + Vector3(0, 0.45, -0.5), 0.25, 10)
	kb.cyl("rust", wn + Vector3(0, 0.45, 0.5), wn + Vector3(0, 0.45, 0.62), 0.25, 10)
	_solid(boat_body, wn + Vector3(0, 0.35, 0), Vector3(0.6, 0.7, 1.3))
	var an := Vector3(6.55, 1.25, 0.0)
	kb.box("rust", an, Vector3(0.12, 0.6, 0.08), Basis(Vector3(0, 0, 1), -0.5), 0.02)
	kb.box("rust", an + Vector3(0.12, -0.3, 0), Vector3(0.1, 0.08, 0.5), Basis.IDENTITY, 0.03)
	for k in 6:
		var a := wn + Vector3(0.3 + k * 0.33, 0.45 + k * 0.12, 0.0)
		kb.ring("rust", a, Vector3(1, 0, 0) if k % 2 == 0 else Vector3(0, 0, 1), 0.06, 0.035, 0.03, 6)
	var nt := Vector3(5.3, DECK, 0.1)
	kb.box("net", nt + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), Basis(Vector3.UP, 0.3), 0.14)
	kb.box("net", nt + Vector3(0.1, 0.33, -0.05), Vector3(0.55, 0.2, 0.6), Basis(Vector3.UP, -0.2), 0.1)
	for k in 5:
		var fp := nt + Vector3(-0.35 + k * 0.17, 0.3 + (k % 2) * 0.1, 0.4 - (k % 3) * 0.3)
		kb.cyl("paint_y", fp, fp + Vector3(0, 0.08, 0), 0.06, 8)


func _fenders() -> void:
	for x: float in [-2.4, 0.4, 2.8]:
		var h := hull_at(x)
		var c := Vector3(x, 0.15, -(h.x + 0.2))
		kb.ring("rubber", c, Vector3(0, 0, 1), 0.33, 0.17, 0.22, 14)
		kb.cyl("rope", Vector3(x, h.z + 0.05, -(h.x - 0.04)), c + Vector3(0, 0.33, 0.0), 0.016, 5, false)
	# Rust streaks from the hawse pipes and scuppers: thin plates on the topsides.
	for s: float in [-1.0, 1.0]:
		for x: float in [-4.5, -1.5, 1.5]:
			var h := hull_at(x)
			kb.quad("rust", Vector3(x - 0.05, -0.15, s * (h.x * 0.98 + 0.006)), Vector3(x + 0.05, -0.15, s * (h.x * 0.98 + 0.006)),
				Vector3(x + 0.06, DECK - 0.12, s * (h.x + 0.006)), Vector3(x - 0.06, DECK - 0.12, s * (h.x + 0.006)), Vector3(0, 0, s))


# --- the quay -------------------------------------------------------------------------------------

const QY := 0.04        # the yard's level
const WALL_TOP := 0.35  # the quay wall's top (kiln.gd QUAY_TOP)

func _bollard(a: float) -> void:
	var p := Vector3(a, WALL_TOP, -0.6)
	kq.cyl("black", p, p + Vector3(0, 0.5, 0), 0.16, 10)
	kq.cyl("black", p + Vector3(0, 0.5, 0), p + Vector3(0, 0.6, 0), 0.23, 10)
	kq.cyl("rust", p, p + Vector3(0, 0.04, 0), 0.24, 10)
	_solid(quay_body, p + Vector3(0, 0.3, 0), Vector3(0.4, 0.6, 0.4))


func _quay() -> void:
	_bollard(-9.0)
	_bollard(4.2)
	_bollard(9.5)
	# The lamp post on the quay, its arm over the gangway.
	var lp := Vector3(-2.0, QY, -3.4)
	kq.box("conc", lp + Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.5), Basis.IDENTITY, 0.04)
	kq.cyl("steel", lp + Vector3(0, 0.3, 0), lp + Vector3(0, 5.6, 0), 0.09, 8, true, 0.07)
	kq.cyl("steel", lp + Vector3(0, 5.5, 0), lp + Vector3(0, 5.75, 1.8), 0.05, 6)
	kq.box("steel", lp + Vector3(0, 5.72, 1.9), Vector3(0.38, 0.14, 0.55), Basis(Vector3(1, 0, 0), 0.1), 0.03)
	kq.box("sodium", lp + Vector3(0, 5.64, 1.92), Vector3(0.3, 0.02, 0.42))
	kq.box("paint_y", lp + Vector3(0, 0.6, 0.0), Vector3(0.2, 0.18, 0.2))
	_solid(quay_body, lp + Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))
	# The fuel pump on its island: cabinet, lit price window, hose looped onto its holster.
	var fp := Vector3(6.4, QY, -3.6)
	kq.box("conc", fp + Vector3(0, 0.08, 0), Vector3(1.4, 0.16, 0.9), Basis.IDENTITY, 0.05)
	kq.box("paint_r", fp + Vector3(0, 0.95, 0), Vector3(0.7, 1.6, 0.48), Basis.IDENTITY, 0.05)
	kq.box("black", fp + Vector3(0, 1.45, 0.245), Vector3(0.5, 0.36, 0.02))
	kq.box("amber_disp", fp + Vector3(0, 1.5, 0.258), Vector3(0.36, 0.12, 0.01))
	kq.box("amber_disp", fp + Vector3(-0.08, 1.37, 0.258), Vector3(0.18, 0.06, 0.01))
	kq.box("steel", fp + Vector3(0.36, 1.05, 0.05), Vector3(0.06, 0.2, 0.14))
	kq.box("black", fp + Vector3(0.42, 1.02, 0.05), Vector3(0.08, 0.16, 0.05), Basis(Vector3(0, 0, 1), 0.5))
	kq.rope("rubber", fp + Vector3(0.36, 1.3, 0.1), fp + Vector3(0.38, 1.0, 0.08), 0.75, 0.025, 10, 6)
	kq.box("paint_y", fp + Vector3(0, 1.85, 0), Vector3(0.74, 0.1, 0.52), Basis.IDENTITY, 0.02)
	kq.box("conc", fp + Vector3(-0.6, 0.45, 0.35), Vector3(0.16, 0.6, 0.16), Basis.IDENTITY, 0.03)
	_solid(quay_body, fp + Vector3(0, 0.9, 0), Vector3(0.75, 1.8, 0.55))
	# The bench, facing the boat.
	var bn := Vector3(1.6, QY, -4.4)
	for dx: float in [-0.75, 0.75]:
		kq.box("steel", bn + Vector3(dx, 0.22, 0), Vector3(0.06, 0.44, 0.45))
		kq.box("steel", bn + Vector3(dx, 0.62, -0.22), Vector3(0.06, 0.4, 0.05), Basis(Vector3(1, 0, 0), -0.15))
	for k in 3:
		kq.box("wood", bn + Vector3(0, 0.46, -0.15 + k * 0.15), Vector3(1.8, 0.04, 0.12), Basis.IDENTITY, 0.01)
	for k in 2:
		kq.box("wood", bn + Vector3(0, 0.62 + k * 0.17, -0.25), Vector3(1.8, 0.11, 0.035), Basis(Vector3(1, 0, 0), -0.15), 0.01)
	kq.cyl("tins", bn + Vector3(0.95, QY, 0.35), bn + Vector3(0.95, 0.15, 0.35), 0.04, 8)
	_solid(quay_body, bn + Vector3(0, 0.25, 0), Vector3(1.8, 0.5, 0.5))
	# Crates on a pallet under a tarp, and loose ones; oil drums.
	var cr := Vector3(-7.8, QY, -4.4)
	kq.box("wood", cr + Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.0), Basis.IDENTITY, 0.01)
	kq.box("wood", cr + Vector3(-0.28, 0.44, 0), Vector3(0.6, 0.6, 0.9), Basis.IDENTITY, 0.02)
	kq.box("wood", cr + Vector3(0.3, 0.4, 0.05), Vector3(0.56, 0.52, 0.8), Basis(Vector3.UP, 0.05), 0.02)
	kq.box("tarp", cr + Vector3(0, 0.5, 0), Vector3(1.24, 0.78, 1.0), Basis.IDENTITY, 0.16)
	kq.box("wood", cr + Vector3(1.2, 0.3, 0.4), Vector3(0.6, 0.6, 0.6), Basis(Vector3.UP, 0.4), 0.02)
	kq.box("wood", cr + Vector3(1.15, 0.85, 0.42), Vector3(0.5, 0.5, 0.5), Basis(Vector3.UP, 0.2), 0.02)
	_solid(quay_body, cr + Vector3(0.3, 0.5, 0.1), Vector3(2.2, 1.0, 1.2))
	for k in 3:
		var d := Vector3(-10.4 + k * 0.62, QY, -3.6 - (k % 2) * 0.4)
		kq.cyl("plastic" if k == 1 else "rust", d, d + Vector3(0, 0.88, 0), 0.29, 12)
		kq.ring("steel", d + Vector3(0, 0.3, 0), Vector3.UP, 0.3, 0.27, 0.03, 12)
		kq.ring("steel", d + Vector3(0, 0.6, 0), Vector3.UP, 0.3, 0.27, 0.03, 12)
	_solid(quay_body, Vector3(-9.8, 0.5, -3.8), Vector3(2.0, 1.0, 1.1))
	# Nets heaped over a fish box, floats strung through them, and a stack of old tyres.
	var nt := Vector3(9.6, QY, -4.4)
	kq.box("plastic", nt + Vector3(0, 0.2, 0), Vector3(0.9, 0.4, 0.6), Basis.IDENTITY, 0.03)
	kq.box("net", nt + Vector3(0.1, 0.3, 0.05), Vector3(1.6, 0.56, 1.2), Basis(Vector3.UP, 0.3), 0.24)
	kq.box("net", nt + Vector3(-0.3, 0.6, 0.0), Vector3(0.8, 0.3, 0.7), Basis(Vector3.UP, -0.4), 0.13)
	for k in 7:
		var p := nt + Vector3(-0.6 + k * 0.2, 0.42 + (k % 3) * 0.08, 0.5 - (k % 2) * 0.9)
		kq.cyl("paint_y", p, p + Vector3(0, 0.09, 0), 0.07, 8)
	_solid(quay_body, nt + Vector3(0.1, 0.4, 0.05), Vector3(1.6, 0.8, 1.2))
	for k in 3:
		kq.ring("rubber", Vector3(11.4, QY + 0.11 + k * 0.21, -3.2), Vector3.UP, 0.36, 0.2, 0.2, 14)
	_solid(quay_body, Vector3(11.4, 0.35, -3.2), Vector3(0.75, 0.7, 0.75))
	# The harbour light on its post at the quay's edge: a red lantern on a banded column.
	var hl := Vector3(13.0, WALL_TOP, -0.65)
	kq.cyl("conc", hl, hl + Vector3(0, 0.2, 0), 0.32, 10)
	kq.cyl("paint_r", hl + Vector3(0, 0.2, 0), hl + Vector3(0, 1.6, 0), 0.2, 10)
	kq.cyl("house", hl + Vector3(0, 0.75, 0), hl + Vector3(0, 1.05, 0), 0.205, 10)
	kq.cyl("black", hl + Vector3(0, 1.6, 0), hl + Vector3(0, 1.66, 0), 0.26, 10)
	kq.cyl("red_lamp", hl + Vector3(0, 1.66, 0), hl + Vector3(0, 1.92, 0), 0.13, 10)
	kq.cyl("black", hl + Vector3(0, 1.92, 0), hl + Vector3(0, 2.02, 0), 0.18, 10, true, 0.05)
	_solid(quay_body, hl + Vector3(0, 1.0, 0), Vector3(0.6, 2.0, 0.6))
	# Puddles of oil and rust stains on the yard by the pump and the wall.
	kq.quad("black", Vector3(5.2, QY + 0.006, -2.8), Vector3(7.0, QY + 0.006, -2.6), Vector3(6.8, QY + 0.006, -2.0), Vector3(5.5, QY + 0.006, -2.2), Vector3.UP)


## The gangplank from the yard over the quay wall to the gate: a timber ramp up onto the wall, the plank with cleats,
## stanchions and rope rails. Collision: two sloped slabs and rails.
func _gangplank() -> void:
	var gx := GANG_X
	var y_in := DECK + 0.03
	var p0 := Vector3(gx, QY, -3.6)
	var p1 := Vector3(gx, WALL_TOP + 0.04, -1.3)
	var p2 := Vector3(gx, y_in, BZ - hull_at(gx).x + 0.25)
	# Ramp (a timber wedge) up onto the wall.
	var hw := 0.5
	for s: float in [-1.0, 1.0]:
		kq.quad("wood", Vector3(gx + s * hw, QY, p0.z), Vector3(gx + s * hw, QY, p1.z), Vector3(gx + s * hw, p1.y, p1.z), Vector3(gx + s * hw, QY, p0.z), Vector3(s, 0, 0))
	kq.quad("wood", Vector3(gx - hw, QY, p0.z), Vector3(gx + hw, QY, p0.z), Vector3(gx + hw, p1.y, p1.z), Vector3(gx - hw, p1.y, p1.z), Vector3(0, 1, 0.3))
	kq.quad("wood", Vector3(gx - hw, QY, p1.z), Vector3(gx + hw, QY, p1.z), Vector3(gx + hw, p1.y, p1.z), Vector3(gx - hw, p1.y, p1.z), Vector3(0, 0, 1))
	# The plank.
	var d := p2 - p1
	var ln := d.length()
	var bas := Basis(Vector3(1, 0, 0), (d / ln).cross(Vector3(1, 0, 0)), d / ln)
	kq.box("wood", (p1 + p2) / 2.0 + bas.y * 0.03, Vector3(0.8, 0.06, ln + 0.2), bas, 0.015)
	var k := 0.3
	while k < ln:
		kq.box("wood", p1 + d / ln * k + bas.y * 0.075, Vector3(0.74, 0.03, 0.05), bas)
		k += 0.4
	for s: float in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		for t: float in [0.05, 0.5, 0.95]:
			var foot := p1.lerp(p2, t) + Vector3(s * 0.38, 0.06, 0)
			kq.cyl("steel", foot, foot + Vector3(0, 0.95, 0), 0.018, 5)
			if t > 0.05:
				kq.rope("rope", prev + Vector3(0, 0.95, 0), foot + Vector3(0, 0.95, 0), 0.06, 0.014, 5, 5)
				kq.rope("rope", prev + Vector3(0, 0.5, 0), foot + Vector3(0, 0.5, 0), 0.05, 0.012, 5, 5)
			prev = foot
		kq.rope("rope", Vector3(gx + s * 0.38, WALL_TOP + 1.0, -1.3), Vector3(gx + s * 0.5, QY + 0.1, -2.6), 0.08, 0.014, 5, 5)
	# Collision: the ramp, the plank, and rails both sides.
	var dr := p1 - p0
	var rb := Basis(Vector3(1, 0, 0), (dr.normalized()).cross(Vector3(1, 0, 0)), dr.normalized())
	_solid(quay_body, (p0 + p1) / 2.0 - rb.y * 0.1, Vector3(1.0, 0.2, dr.length()), rb)
	_solid(quay_body, (p1 + p2) / 2.0 - bas.y * 0.1, Vector3(0.9, 0.2, ln + 0.3), bas)
	for s: float in [-1.0, 1.0]:
		_solid(quay_body, (p1 + p2) / 2.0 + Vector3(s * 0.45, 0.7, 0), Vector3(0.06, 1.4, ln), bas)


func _lines() -> void:
	var bz := Vector3(0, 0, BZ)
	kq.rope("rope", Vector3(5.3, hull_at(5.3).z + 0.12, -0.75) + bz, Vector3(9.5, WALL_TOP + 0.55, -0.6), 0.35, 0.025, 12, 6)
	kq.rope("rope", Vector3(-5.6, hull_at(-5.6).z + 0.12, -1.45) + bz, Vector3(-9.0, WALL_TOP + 0.55, -0.6), 0.3, 0.025, 12, 6)
	kq.rope("rope", Vector3(-0.2, hull_at(-0.2).z + 0.12, -1.85) + bz, Vector3(4.2, WALL_TOP + 0.55, -0.6), 0.18, 0.022, 10, 6)
	# Eyes round the bollards.
	for a: float in [-9.0, 4.2, 9.5]:
		kq.ring("rope", Vector3(a, WALL_TOP + 0.55, -0.6), Vector3.UP, 0.2, 0.17, 0.05, 10)


func _lights() -> void:
	_lt(Vector3(-1.6, ROOF - 0.5, 0.1), Color(1.0, 0.72, 0.42), 0.42, true)     # cabin storm lamp
	_lt(Vector3(1.2, 1.5, HW - 0.5), Color(1.0, 0.74, 0.45), 0.3, true)         # chart lamp
	_lt(Vector3(2.2, ROOF - 0.3, -0.6), Color(1.0, 0.2, 0.12), 0.12, true)      # night lamp
	_lt(Vector3(X0 - 0.8, 2.2, -0.9), Color(1.0, 0.78, 0.5), 0.5, true)         # work light over the aft deck
	_lt(Vector3(1.9, ROOF + 2.9, 0.0), Color(0.9, 0.9, 0.85), 0.25, true)       # masthead
	_lt(Vector3(-2.0, 5.2, -1.5), SODIUM, 0.95, false)                    # quay lamp post
	_lt(Vector3(13.0, WALL_TOP + 2.2, -0.65), Color(1.0, 0.2, 0.12), 0.4, false)   # harbour light
	_lt(Vector3(6.4, 1.6, -3.0), AMBER, 0.2, false)                       # the pump's window


func _lt(p: Vector3, c: Color, s: float, on_boat: bool) -> void:
	island._light(bw(p) if on_boat else fw(p), c, s)


# --- usables -------------------------------------------------------------------------------------

func _use(parent: Node3D, centre: Vector3, size: Vector3, prompt: Callable, action: Callable, tip := "use", metas := {}) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.position = centre
	b.add_child(cs)
	parent.add_child(b)
	b.set_meta("tip", tip)
	b.set_meta("prompt", prompt)
	b.set_meta("action", action)
	for k in metas:
		b.set_meta(k, metas[k])
	return b


func _key() -> String:
	return Game.prompt_key("interact")


func _say(text: String) -> void:
	Game.message.emit(text)


func _usables() -> void:
	# The gangplank: aboard or ashore.
	_use(frame_node, Vector3(GANG_X, 0.7, -0.2), Vector3(0.9, 0.5, 2.2),
		func() -> String: return "%s: %s" % [_key(), "Go ashore" if _aboard() else "Go aboard"],
		_gang_use, "transit")
	# The helm.
	_use(boat, Vector3(X2 - WALL_T - 0.62, DECK + 1.05, 0.35), Vector3(0.3, 0.75, 0.75),
		func() -> String: return "%s: Take the helm" % _key(), func() -> void: helm_action.call(), "use",
		{"gesture": "interact"})
	# The radio.
	_use(boat, Vector3(X2 - WALL_T - 0.23 - 0.05, DECK + 1.2, -1.05), Vector3(0.34, 0.24, 0.5),
		func() -> String: return "%s: Radio %s" % [_key(), "off" if radio_on else "on"], _toggle_radio, "use",
		{"gesture": "interact"})
	# The charts.
	_use(boat, Vector3(1.45, DECK + 1.0, HW - WALL_T - 0.3), Vector3(1.04, 0.2, 0.64),
		func() -> String: return "%s: Read the charts" % _key(), _read_charts)
	# The bunk.
	var lie := bw(Vector3(-1.55, DECK + 0.53, 1.22))
	_use(boat, Vector3(-2.25, DECK + 0.55, (0.85 + HW - WALL_T) / 2.0), Vector3(2.14, 0.2, 0.82),
		func() -> String: return "%s: Sleep in the bunk" % _key(), _sleep, "bed",
		{"gesture": "lie_down", "gesture_first": true, "gesture_from": -2.0,
		"gesture_spot": Vector4(lie.x, lie.y, lie.z, heading(Vector3(1, 0, 0)))})
	# The galley.
	_use(boat, Vector3(-0.55, DECK + 1.0, -1.35), Vector3(1.4, 0.3, 0.6),
		func() -> String: return "%s: Eat from the pot (%d cr)" % [_key(), GALLEY_COST], _eat, "food",
		{"gesture": "eat", "gesture_time": 3.0})
	# The hidden compartment.
	_use(boat, Vector3(-1.7, DECK + 0.04, 0.0), Vector3(0.72, 0.1, 0.72),
		func() -> String: return "%s: %s the floor hatch" % [_key(), "Close" if hatch_open else "Lift"], _hatch_use)
	# The guitar.
	_use(boat, Vector3(-0.95, DECK + 0.6, 1.25), Vector3(0.3, 1.2, 0.4),
		func() -> String: return "%s: Look at the guitar" % _key(),
		func() -> void: _say("A six-string with a cracked top, glued and clamped twice. The low string is new. Someone plays it."))
	# The cargo (aft deck and cabin).
	var cargo := func() -> void: _say("Crates under a tarp, lashed tight. No marks but a chalked tally number. Tally's, then.")
	_use(boat, Vector3(-4.85, DECK + 0.55, 1.0), Vector3(1.56, 1.1, 1.06), func() -> String: return "%s: Look under the tarp" % _key(), cargo)
	_use(boat, Vector3(-2.8, DECK + 0.55, -1.22), Vector3(0.9, 1.1, 0.7), func() -> String: return "%s: Look at the crates" % _key(), cargo)
	# The bench (sit).
	var seat := fw(Vector3(1.6, QY + 0.47, -4.38))
	_use(frame_node, Vector3(1.6, QY + 0.5, -4.4), Vector3(1.84, 0.12, 0.54),
		func() -> String: return "%s: Sit and watch the water" % _key(), func() -> void: pass, "use",
		{"gesture": "sit_idle", "gesture_first": true, "gesture_spot": Vector4(seat.x, seat.y, seat.z, heading(Vector3(0, 0, 1)))})
	# The fuel pump.
	_use(frame_node, Vector3(6.4, QY + 1.2, -3.6), Vector3(0.8, 1.0, 0.6),
		func() -> String: return "%s: Use the pump" % _key(),
		func() -> void: _say("PUMP 2. ACCOUNT HOLDERS ONLY. The account card in the slot says SHALE, and it is not yours."),
		"use", {"gesture": "interact"})


const GALLEY_COST := 5
const RADIO := [
	"...harbour control, east quay, traffic on the causeway channel, keep clear of the piers...",
	"...static... two hulls out past the breakwater, running dark... static...",
	"...weather on the hour: rain, wind north-east four, sea slight, fog by the Knot after three...",
	"...somebody humming, badly, on the fishing band. Then a laugh, and the carrier drops...",
	"...Keel Corp patrol launch, channel nine: all vessels, stand by for inspection south of the stack...",
]


func _toggle_radio() -> void:
	radio_on = not radio_on
	var m: ShaderMaterial = mats["screen"]
	m.set_shader_parameter("emission", 0.85 if radio_on else 0.0)
	m.set_shader_parameter("tint", Color.WHITE if radio_on else Color(0.35, 0.4, 0.38))
	if radio_on:
		_say("The set warms up. " + RADIO[_radio_line % RADIO.size()])
		_radio_line += 1
	else:
		_say("The radio clicks off. Just the hull ticking against the tyres.")


func _read_charts() -> void:
	_say("Charts of the east water, soft from use. A pencil line runs from the quay under the causeway's piers and out past the Saltflats, then stops. No marks after it.")


func _helm_default() -> void:
	_say("The wheel is chained to the console and the key is on Roan's belt. She runs at night, and not with you. Not yet.")


func _sleep() -> void:
	if not bunk_ok:
		_say("Roan's bunk. Not without his say-so.")
		return
	Game.sleep()


func _eat() -> void:
	if Game.credits < GALLEY_COST:
		_say("Not enough credits. Roan keeps a tin for the pot; it is empty.")
		return
	Game.credits -= GALLEY_COST
	Game.hunger = minf(100.0, Game.hunger + 35.0)
	_say("Fish stew from the pot on the stove, still warm. You leave coins in the tin. -%d cr" % GALLEY_COST)


func _hatch_use() -> void:
	hatch_open = not hatch_open
	_hatch.rotation.x = deg_to_rad(-105.0) if hatch_open else 0.0
	if hatch_open:
		_say("Under the floor: a lined well, packets wrapped in oilcloth and a cash tin. The kind of space a patrol walks straight over.")


func _gang_use() -> void:
	if _aboard():
		_put(Vector3(GANG_X, QY + 0.1, -3.4), Vector3(0, 0, -1), false)
	else:
		_put(Vector3(GANG_X, DECK + 0.1, BZ - hull_at(GANG_X).x + 0.7), Vector3(0, 0, 1), true)


func _aboard() -> bool:
	var p: Node3D = w.player
	if p == null:
		return false
	return (F.affine_inverse() * p.global_position).z > 0.2


func _put(p: Vector3, face: Vector3, _aboard_now: bool) -> void:
	w.teleport(fw(p), heading(face) + PI)


# --- spots, the wall, the bob ---------------------------------------------------------------------

func _spot(p_world: Vector3, face_frame: Vector3) -> Vector4:
	return Vector4(p_world.x, p_world.y, p_world.z, heading(face_frame))


func _spots() -> void:
	spots["roan_boat"] = _spot(bw(Vector3(-4.6, DECK, -0.2)), Vector3(-0.3, 0, 1))      # Roan aboard, on the aft deck by the cargo
	spots["east_quay"] = _spot(fw(Vector3(0.2, QY, -3.0)), Vector3(0, 0, 1))             # on the quay by the boat, looking at her
	spots["helm"] = _spot(bw(Vector3(2.25, DECK, 0.35)), Vector3(1, 0, 0))               # at the wheel, facing forward
	spots["bunk"] = _spot(bw(Vector3(-1.55, DECK + 0.53, 1.22)), Vector3(1, 0, 0))       # lying in the bunk (lie_down spot)
	spots["gangplank_top"] = _spot(bw(Vector3(GANG_X, DECK, -1.2)), Vector3(0, 0, 1))    # on deck at the gate, coming aboard
	spots["galley"] = _spot(bw(Vector3(-0.5, DECK, -0.55)), Vector3(0, 0, -1))          # at the stove
	spots["chart_table"] = _spot(bw(Vector3(1.45, DECK, 0.55)), Vector3(0, 0, 1))       # at the chart table
	spots["cabin"] = _spot(bw(Vector3(-0.9, DECK + 0.49, 0.35)), Vector3(0, 0, 1))      # sitting on the cabin stool (seat height)
	spots["quay_bench"] = _spot(fw(Vector3(1.6, QY + 0.47, -4.38)), Vector3(0, 0, 1))    # sitting on the quay bench
	spots["quay_pump"] = _spot(fw(Vector3(6.4, QY, -2.8)), Vector3(0, 0, -1))           # at the fuel pump


## Kiln's invisible 6 m coast wall would stop anyone walking the gangplank: cut the stretch it crosses out of every
## wall box near it and put the rest back in our own body, leaving a gap 1.2 m wide.
func _open_wall() -> void:
	var gate := fw(Vector3(GANG_X, 2.0, -0.6))
	var cut := 0
	for body in kiln.get_children():
		if not body is StaticBody3D:
			continue
		for cs in body.get_children():
			if not cs is CollisionShape3D or not cs.shape is BoxShape3D:
				continue
			var sh: BoxShape3D = cs.shape
			if absf(sh.size.y - 6.0) > 0.01:
				continue
			var xf: Transform3D = (body as Node3D).transform * (cs as Node3D).transform
			if Vector2(xf.origin.x - gate.x, xf.origin.z - gate.z).length() > 4.5:
				continue
			var g := (xf.affine_inverse() * gate).x
			var half := sh.size.x / 2.0
			if g < -half - 0.6 or g > half + 0.6:
				continue
			for piece in [Vector2(-half, g - 0.6), Vector2(g + 0.6, half)]:
				if piece.y - piece.x < 0.05:
					continue
				var c := xf * Vector3((piece.x + piece.y) / 2.0, 0.0, 0.0)
				var s := BoxShape3D.new()
				s.size = Vector3(piece.y - piece.x, sh.size.y, sh.size.z)
				var n := CollisionShape3D.new()
				n.shape = s
				n.transform = F.affine_inverse() * Transform3D(xf.basis, c)
				quay_body.add_child(n)
			body.remove_child(cs)
			cs.queue_free()
			cut += 1
	if OS.get_environment("LOWLIGHT_STORY_STATS") != "":
		print("roan: cut %d coast wall boxes for the gangplank" % cut)


func _solid(body: StaticBody3D, centre: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var s := BoxShape3D.new()
	s.size = size
	var cs := CollisionShape3D.new()
	cs.shape = s
	cs.transform = Transform3D(basis, centre)
	body.add_child(cs)


func _process(delta: float) -> void:
	if hull == null:
		return
	var p: Node3D = w.player
	if p != null and p.global_position.distance_squared_to(F.origin) > 250.0 * 250.0:
		return
	_t += delta
	var roll := sin(_t * 0.73) * 0.011 + sin(_t * 1.9) * 0.003
	var pitch := sin(_t * 0.51 + 1.0) * 0.005
	hull.transform = Transform3D(Basis(Vector3(1, 0, 0), roll) * Basis(Vector3(0, 0, 1), pitch),
		Vector3(0.0, sin(_t * 0.9) * 0.03 + sin(_t * 2.3) * 0.008, 0.0))
