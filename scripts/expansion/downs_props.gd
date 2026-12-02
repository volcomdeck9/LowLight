extends RefCounted
## The Downs' buildings and roadside things (piece 3), drawn into downs.gd's batches with flats_props.gd's helpers.
##   cottages     flint-walled cottages with slate roofs and brick chimneys on flats beside the road (COTTAGES:
##                distance along the road, side, setback), facing it; lit windows, one lamp each
##   roadhouse    the HALFWAY HOUSE on its forecourt: a long low diner with a glazed front under a lit band, a
##                fuel canopy over two pumps, a sign on two posts by the road (invented name and script), the
##                drop point and the DOWNS TERMINAL by its door
##   lookout      on the summit pad: a flint wall round the north half (the side facing the city), benches, a coin
##                viewer, a lamp and an information board
##   turbines     five wind turbines on the high ground (TURBINES): tapered tower, nacelle, a three-bladed rotor
##                that turns (downs.gd `rotors`), red lamps on top
##   walls        flint field walls across the downs (WALLS), broken where the road, the track or a pad passes
##   chevrons     black and amber chevron boards on the outside of every bend tighter than CHEVRON_R, back to back,
##                so each way sees its arrows point into the bend
##   posts        white marker posts with amber reflectors every POST_EVERY metres both sides
##   roadside     flint walls or post-and-rail fences VERGE past the road's open edges (none where it has barriers),
##                field gates in them now and then, broken at the track, the forecourt and the cottages
##   studs        cat's-eyes: amber on the centre line, white on the edge lines, every STUD_EVERY metres
##   lamps        extra sodium lamps round the outside of both hairpins, at the lookout track's mouth and the gates
##   power line   lattice pylons across the downs from POWER[0] to POWER[1] with three sagging wires
##   farm         the farmyard at FARM: a timber barn, a feed silo, a lean-to with a tractor-ish box, a yard lamp, a fence
##   pole sign    the roadhouse's tall lit sign on a mast, seen from the ridge and the town
## Everything takes its details from an RNG seeded from its position (`_own`); nothing draws on downs.gd's RNG.

const Plan := preload("res://scripts/expansion/plan.gd")
const Props := preload("res://scripts/expansion/flats_props.gd")
const Paint := preload("res://scripts/sign_paint.gd")
const Hd := preload("res://scripts/textures_hd.gd")

const FAR := 0
const MID := 1
const NEAR := 2
## [metres along the road, side (1 the road's right, -1 its left), setback from the edge to the house's front]
const COTTAGES := [[70.0, 1.0, 9.0], [118.0, 1.0, 10.0], [150.0, -1.0, 11.0], [205.0, 1.0, 12.0],
	[960.0, -1.0, 10.0], [1012.0, -1.0, 12.0], [1040.0, 1.0, 10.0], [1070.0, -1.0, 9.0]]
const TURBINES := [Vector2(395.0, 1035.0), Vector2(445.0, 985.0), Vector2(570.0, 1015.0), Vector2(640.0, 1000.0)]
const FARM := Vector2(718.0, 1046.0)        # the farmyard inside the east end's loop
const FARM_R := 15.0
const POWER := [Vector2(140.0, 975.0), Vector2(860.0, 1000.0)]   # the power line's two ends (pylons every POWER_STEP)
const POWER_STEP := 96.0
const VERGE := 7.0           # field walls and fences stand this far past the road's edge
const STUD_EVERY := 9.0
const WALLS := [
	[Vector2(330, 940), Vector2(360, 1000), Vector2(420, 1060), Vector2(470, 1075)],
	[Vector2(560, 960), Vector2(600, 1010), Vector2(660, 1050)],
	[Vector2(200, 1080), Vector2(260, 1075), Vector2(330, 1062)],
	[Vector2(760, 960), Vector2(790, 1040), Vector2(760, 1070)],
	[Vector2(380, 940), Vector2(520, 955), Vector2(650, 945)],
]
const CHEVRON_R := 75.0
const POST_EVERY := 48.0

var d                        # downs.gd
var built := {}
var drop_spot := Vector3.ZERO
var terminal_spot := Vector3.ZERO
var keep: Array = []         # [Vector2, radius]: walls and the rest stay out


static func _own(p: Vector2) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(roundi(p.x * 4.0), roundi(p.y * 4.0))) ^ 0x0d0a5
	return r


## Where each cottage stands: [flat's centre (at the road's level), radius, front normal (toward the road)].
## Called by downs.gd while planning (its pads are stamped from these) and again when building.
static func cottage_spots(dn) -> Array:
	var r: Dictionary = dn.road_r
	if r.is_empty():
		return []
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var graded: PackedByteArray = r["graded"]
	var step: float = r["step"]
	var out: Array = []
	for c in COTTAGES:
		var k := clampi(roundi(float(c[0]) / step), 0, pos.size() - 1)
		if graded[k] == 0:
			continue
		var side: float = c[1]
		var o: float = half[k] + float(c[2]) + 3.5
		var at: Vector3 = pos[k] + right[k] * side * o - Vector3(0.0, 0.08, 0.0)
		if at.z < Plan.SS_BACK + 18.0:
			continue
		if dn.coast_limit(Vector2(at.x, at.z)) < at.y + 4.0:
			continue
		out.append([at, 8.0, -right[k] * side])
	return out


func build(dn) -> void:
	d = dn
	keep.append([Vector2(d.lookout.x, d.lookout.z), d.PAD_R + 4.0])
	keep.append([Vector2(d.forecourt.x, d.forecourt.z), d.FORECOURT + 4.0])
	keep.append([FARM, FARM_R + 5.0])
	for p in d.track_line:
		keep.append([Vector2(p.x, p.z), 8.0])
	_cottages()
	_roadhouse()
	_lookout()
	_turbines()
	_walls()
	_chevrons()
	_posts()
	_farm()
	_pole_sign()
	_roadside()
	_studs()
	_lamps()
	_power_line()


func _note(kind: String) -> void:
	built[kind] = built.get(kind, 0) + 1


func _kept(p: Vector2) -> bool:
	for k in keep:
		if p.distance_to(k[0]) < float(k[1]):
			return true
	return false


## A quad facing `out`, texture u running left to right as seen from in front.
func _face(key: String, centre: Vector3, out: Vector3, wd: float, ht: float, tier := MID, both := false) -> void:
	var rt := (-out).cross(Vector3.UP).normalized() * wd / 2.0
	var up := Vector3(0.0, ht / 2.0, 0.0)
	var st: SurfaceTool = d.batch(key, centre, tier)
	var q := [centre - rt - up, centre + rt - up, centre + rt + up, centre - rt + up]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	d.tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], out)
	d.tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], out)
	if both:
		d.tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], -out)
		d.tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], -out)
	d._count(tier, 4 if both else 2)


## A pitched roof over a box: ridge along `along`, eaves `over` past the walls, gables filled in `gable`.
func _roof(key: String, gable: String, centre: Vector3, along: Vector3, length: float, width: float, rise: float, over := 0.4) -> void:
	var a := along.normalized()
	var s := Vector3(-a.z, 0.0, a.x)
	var hl := length / 2.0 + over
	var hw := width / 2.0 + over
	var ridge := Vector3(0.0, rise, 0.0)
	for sg in [-1.0, 1.0]:
		var e0: Vector3 = centre - a * hl + s * sg * hw - Vector3(0.0, over * rise / hw, 0.0)
		var e1: Vector3 = centre + a * hl + s * sg * hw - Vector3(0.0, over * rise / hw, 0.0)
		var r0: Vector3 = centre - a * hl + ridge
		var r1: Vector3 = centre + a * hl + ridge
		var n: Vector3 = (s * sg * rise + Vector3.UP * hw).normalized()
		var st: SurfaceTool = d.batch(key, centre, FAR)
		var l := hl * 2.0 / 3.0
		var sl := Vector2(hw, rise).length() / 3.0
		d.tri(st, e0, e1, r1, Vector2(0, sl), Vector2(l, sl), Vector2(l, 0), n)
		d.tri(st, e0, r1, r0, Vector2(0, sl), Vector2(l, 0), Vector2(0, 0), n)
		d.tri(st, e0, r1, e1, Vector2(0, sl), Vector2(l, 0), Vector2(l, sl), -n)    # the eaves' underside
		d.tri(st, e0, r0, r1, Vector2(0, sl), Vector2(0, 0), Vector2(l, 0), -n)
		d._count(FAR, 4)
	for sg in [-1.0, 1.0]:
		var c: Vector3 = centre + a * sg * length / 2.0
		var g: SurfaceTool = d.batch(gable, centre, FAR)
		var p0: Vector3 = c - s * width / 2.0
		var p1: Vector3 = c + s * width / 2.0
		var p2: Vector3 = c + ridge
		d.tri(g, p0, p1, p2, Vector2(0, 0), Vector2(width / 2.0, 0), Vector2(width / 4.0, -rise / 2.0), a * sg)
		d._count(FAR, 1)


# --- cottages ---------------------------------------------------------------------------------------------

func _cottages() -> void:
	for c in cottage_spots(d):
		var at: Vector3 = c[0]
		var front: Vector3 = c[2]
		var r := _own(Vector2(at.x, at.z))
		var yaw := atan2(front.x, front.z)
		var along := Vector3(front.z, 0.0, -front.x)
		var wd := r.randf_range(7.5, 10.0)
		var dp := r.randf_range(5.0, 6.2)
		var ht := r.randf_range(4.6, 5.6)
		var base := at + Vector3(0.0, 0.0, 0.0)
		var walls := "dn_flint" if r.randf() < 0.65 else "dn_render"
		Props.box(d, walls, base + Vector3(0.0, ht / 2.0 - 0.3, 0.0), Vector3(wd, ht + 0.6, dp), yaw, FAR, true, 2.5)
		_roof("dn_slate", walls, base + Vector3(0.0, ht, 0.0), along, wd, dp, r.randf_range(2.2, 3.0))
		# Chimney at one gable end.
		var ch: Vector3 = base + along * (wd / 2.0 - 0.6) * (1.0 if r.randf() < 0.5 else -1.0)
		Props.box(d, "dn_flint", ch + Vector3(0.0, ht + 2.0, 0.0), Vector3(0.9, 3.4, 1.0), yaw, MID)
		Props.box(d, "dn_dark", ch + Vector3(0.0, ht + 3.8, 0.0), Vector3(0.5, 0.25, 0.5), yaw, NEAR)
		# Door, windows (lit), a porch hood.
		var face: Vector3 = base + front * (dp / 2.0 + 0.03)
		_face("dn_timber", face + Vector3(0.0, 1.05, 0.0), front, 1.0, 2.1, NEAR)
		Props.box(d, "dn_slate", face + front * 0.35 + Vector3(0.0, 2.35, 0.0), Vector3(1.8, 0.12, 0.8), yaw, NEAR)
		for side in [-1.0, 1.0]:
			for floor_y in [1.5, 3.6]:
				var wc: Vector3 = face + along * side * wd * 0.28 + Vector3(0.0, floor_y, 0.0)
				var lit := r.randf() < 0.55
				_face("dn_window" if lit else "dn_glass", wc, front, 1.0, 1.1, NEAR)
				Props.box(d, "dn_white", wc - Vector3(0.0, 0.6, 0.0) + front * 0.06, Vector3(1.2, 0.1, 0.16), yaw, NEAR)
		d.light_at(face + front * 1.5 + Vector3(0.0, 2.6, 0.0), Color(1.0, 0.74, 0.45), 0.55)
		# A low flint wall along the front of the garden, open at the path.
		var gate: Vector3 = base + front * (dp / 2.0 + 4.0)
		for side in [-1.0, 1.0]:
			Props.box(d, "dn_flint", gate + along * side * (wd / 4.0 + 0.8) + Vector3(0.0, 0.45, 0.0),
				Vector3(wd / 2.0 - 1.6, 0.9, 0.45), yaw, MID, true)
		keep.append([Vector2(at.x, at.z), 10.0])
		_note("cottage")


# --- the roadhouse ----------------------------------------------------------------------------------------

func _roadhouse() -> void:
	var r: Dictionary = d.road_r
	if r.is_empty():
		return
	var fc: Vector3 = d.forecourt + Vector3(0.0, 0.08, 0.0)
	var k: int = d.w.roads.nearest_section(r, fc)
	var rp: Vector3 = r["pos"][k]
	var to_road := Vector3(rp.x - fc.x, 0.0, rp.z - fc.z).normalized()
	var along := Vector3(to_road.z, 0.0, -to_road.x)
	var yaw := atan2(to_road.x, to_road.z)
	# The diner at the back of the forecourt, its glazed front to the road.
	var back: Vector3 = fc - to_road * (d.FORECOURT - 6.5)
	var L := 20.0
	var D := 9.0
	var H := 4.6
	Props.box(d, "dn_render", back + Vector3(0.0, H / 2.0 - 0.3, 0.0), Vector3(L, H + 0.6, D), yaw, FAR, true, 2.5, "roof")
	var front: Vector3 = back + to_road * (D / 2.0 + 0.04)
	_face("dn_glass", front + Vector3(0.0, 1.5, 0.0), to_road, L - 3.0, 2.2, MID)
	_face("dn_window", front + to_road * 0.02 + Vector3(0.0, 1.05, 0.0), to_road, L - 3.0, 0.5, MID)
	Props.box(d, "dn_cyan", front + to_road * 0.12 + Vector3(0.0, 3.4, 0.0), Vector3(L, 0.25, 0.2), yaw, MID)
	Props.box(d, "dn_dark", front + to_road * 1.4 + Vector3(0.0, 3.05, 0.0), Vector3(L + 1.0, 0.2, 2.8), yaw, MID)
	for i in 5:
		Props.box(d, "dn_steel", front + to_road * 2.6 + along * lerpf(-L / 2.0, L / 2.0, float(i) / 4.0) + Vector3(0.0, 1.5, 0.0),
			Vector3(0.14, 3.0, 0.14), yaw, NEAR, true)
	d.light_at(front + to_road * 2.0 + Vector3(0.0, 2.6, 0.0), Color(0.55, 0.9, 1.0), 0.9)
	# Rooftop plant and a chimney flue.
	Props.box(d, "dn_steel", back + along * 5.0 + Vector3(0.0, H + 0.6, -0.0), Vector3(2.4, 1.2, 1.6), yaw, MID)
	Props.cyl(d, "dn_steel", back - along * 6.0 + Vector3(0.0, H, 0.0), 0.3, 2.2, 8, MID, 0.0, 2.2, "dn_dark")
	# The fuel canopy between the diner and the road, two pumps under it.
	var cn: Vector3 = fc + to_road * 3.5 + along * 2.0
	Props.box(d, "dn_white", cn + Vector3(0.0, 5.2, 0.0), Vector3(12.0, 0.7, 7.0), yaw, FAR, false, 2.0, "", 2.5, true)
	Props.box(d, "dn_amber", cn + Vector3(0.0, 5.2, 0.0) + Vector3(0.0, 0.0, 0.0), Vector3(12.1, 0.18, 7.1), yaw, MID)
	for sx in [-4.5, 4.5]:
		Props.box(d, "dn_steel", cn + along * sx + Vector3(0.0, 2.45, 0.0), Vector3(0.4, 4.9, 0.4), yaw, MID, true)
		var pump: Vector3 = cn + along * sx * 0.55
		Props.box(d, "dn_dark", pump + Vector3(0.0, 0.8, 0.0), Vector3(0.7, 1.6, 1.1), yaw, NEAR, true)
		_face("dn_cyan", pump + Vector3(0.0, 1.25, 0.0) + to_road * 0.56, to_road, 0.4, 0.3, NEAR)
		_face("dn_cyan", pump + Vector3(0.0, 1.25, 0.0) - to_road * 0.56, -to_road, 0.4, 0.3, NEAR)
	d.light_at(cn + Vector3(0.0, 4.6, 0.0), Color(0.9, 0.95, 1.0), 1.2)
	# The roadside sign on two posts, near the forecourt's road edge, facing along the road both ways.
	var sp: Vector3 = fc + to_road * (d.FORECOURT - 2.0) - along * 9.0
	sp.y = d.ground_y(sp.x, sp.z)
	for sx in [-1.6, 1.6]:
		Props.box(d, "dn_steel", sp + to_road * sx + Vector3(0.0, 3.0, 0.0), Vector3(0.2, 6.0, 0.2), 0.0, MID, true)
	var board: Vector3 = sp + Vector3(0.0, 5.0, 0.0)
	_face("dn_sign", board + along * 0.08, along, 4.4, 1.6, MID)
	_face("dn_sign", board - along * 0.08, -along, 4.4, 1.6, MID)
	Props.box(d, "dn_dark", board, Vector3(0.12, 1.75, 4.55), atan2(along.x, along.z) + PI / 2.0, MID)
	d.light_at(board + Vector3(0.0, -1.2, 0.0), Color(1.0, 0.6, 0.3), 0.7)
	# Benches and bins by the door; the drop point and terminal.
	drop_spot = front + to_road * 3.2 + along * (L / 2.0 - 1.5) + Vector3(0.0, 0.6, 0.0)
	terminal_spot = front + to_road * 3.2 - along * (L / 2.0 - 1.5) + Vector3(0.0, 0.8, 0.0)
	Props.box(d, "dn_timber", front + to_road * 2.2 + along * 3.0 + Vector3(0.0, 0.45, 0.0), Vector3(1.8, 0.1, 0.5), yaw, NEAR)
	Props.box(d, "dn_dark", front + to_road * 2.2 - along * 3.0 + Vector3(0.0, 0.5, 0.0), Vector3(0.6, 1.0, 0.6), yaw, NEAR, true)
	keep.append([Vector2(fc.x, fc.z), d.FORECOURT + 6.0])
	_note("roadhouse")


func _perp(v: Vector3) -> Vector3:
	return Vector3(-v.z, 0.0, v.x).normalized()


# --- the lookout ------------------------------------------------------------------------------------------

func _lookout() -> void:
	var c: Vector3 = d.lookout + Vector3(0.0, 0.0, 0.0)
	var R: float = d.PAD_R + 0.8
	var n := 18
	for i in n:
		var a0 := PI + PI * float(i) / float(n)          # the north half: angles PI..2PI (z negative)
		var a1 := PI + PI * float(i + 1) / float(n)
		var p0 := c + Vector3(cos(a0) * R, 0.0, sin(a0) * R)
		var p1 := c + Vector3(cos(a1) * R, 0.0, sin(a1) * R)
		var m := (p0 + p1) / 2.0
		Props.box(d, "dn_flint", m + Vector3(0.0, 0.35, 0.0), Vector3(p0.distance_to(p1) + 0.1, 1.3, 0.6),
			atan2(p1.x - p0.x, p1.z - p0.z) + PI / 2.0, MID, true)
		Props.box(d, "dn_white", m + Vector3(0.0, 1.05, 0.0), Vector3(p0.distance_to(p1) + 0.12, 0.1, 0.7),
			atan2(p1.x - p0.x, p1.z - p0.z) + PI / 2.0, NEAR)
	for a in [PI * 1.3, PI * 1.7]:
		var b := c + Vector3(cos(a) * (R - 2.2), 0.0, sin(a) * (R - 2.2))
		var yaw := atan2(cos(a), sin(a))
		Props.box(d, "dn_timber", b + Vector3(0.0, 0.45, 0.0), Vector3(2.0, 0.1, 0.55), yaw + PI / 2.0, NEAR)
		Props.box(d, "dn_steel", b + Vector3(0.0, 0.22, 0.0), Vector3(1.8, 0.44, 0.12), yaw + PI / 2.0, NEAR)
	var scope := c + Vector3(0.0, 0.0, -(R - 2.0))
	Props.post(d, "dn_steel", scope, 0.08, 1.2, 6, NEAR)
	Props.box(d, "dn_dark", scope + Vector3(0.0, 1.35, 0.1), Vector3(0.3, 0.3, 0.6), 0.0, NEAR)
	var lamp := c + Vector3(R - 3.0, 0.0, 0.0)
	Props.post(d, "dn_steel", lamp, 0.09, 5.0, 6, MID)
	Props.box(d, "dn_amber", lamp + Vector3(0.0, 5.0, 0.0), Vector3(0.45, 0.18, 0.45), 0.0, MID)
	d.light_at(lamp + Vector3(0.0, 4.6, 0.0), Color(1.0, 0.75, 0.45), 0.8)
	var board := c + Vector3(-(R - 3.0), 0.0, -2.0)
	Props.post(d, "dn_steel", board + Vector3(-0.6, 0.0, 0.0), 0.06, 1.4, 6, NEAR)
	Props.post(d, "dn_steel", board + Vector3(0.6, 0.0, 0.0), 0.06, 1.4, 6, NEAR)
	_face("dn_sign", board + Vector3(0.0, 1.3, 0.0), Vector3(0.0, 0.0, 1.0), 1.5, 0.55, NEAR, true)
	_note("lookout")


# --- turbines ---------------------------------------------------------------------------------------------

func _turbines() -> void:
	for t: Vector2 in TURBINES:
		var near: Array = d.road_near(t)
		if not near.is_empty() and float(near[0]) < 34.0:
			continue
		if _kept(t):
			continue
		var g: float = d.ground_y(t.x, t.y)
		if g < 6.0:
			continue
		var r := _own(t)
		var foot := Vector3(t.x, g - 0.5, t.y)
		var tall := r.randf_range(40.0, 46.0)
		Props.cyl(d, "dn_white", foot, 1.7, tall, 12, FAR, 0.0, 6.0, "", 0.0, 1.0)
		Props.cyl(d, "dn_dark", foot, 2.6, 1.2, 12, MID, 0.0, 1.2, "dn_dark")
		var face := r.randf_range(-0.6, 0.6)                 # roughly facing the sea breeze from the south
		var dir := Vector3(sin(face), 0.0, cos(face))
		var hub := foot + Vector3(0.0, tall + 1.4, 0.0)
		Props.box(d, "dn_white", hub - dir * 1.2, Vector3(2.2, 2.4, 6.0), face, FAR, false, 2.0, "", 2.5, true)
		Props.box(d, "dn_red", hub - dir * 2.0 + Vector3(0.0, 1.3, 0.0), Vector3(0.3, 0.3, 0.3), face, FAR)
		var rotor := _rotor(r, hub)
		rotor.position = hub + dir * 2.0
		rotor.rotation.y = face
		d.add_child(rotor)
		d.rotors.append([rotor, r.randf_range(0.7, 1.0)])
		d.solid(foot + Vector3(0.0, tall / 2.0, 0.0), Basis(), Vector3(2.4, tall, 2.4))
		keep.append([t, 8.0])
		_note("turbine")


## A rotor: a nose cone and three slender blades, its own mesh (it turns about its local z).
func _rotor(r: RandomNumberGenerator, at: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := r.randf_range(19.0, 22.0)
	for b in 3:
		var a := TAU * float(b) / 3.0
		var out := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-sin(a), cos(a), 0.0)
		var root := out * 1.0
		var tip := out * span
		var pts := [root - side * 0.9, root + side * 0.6, tip + side * 0.15, tip - side * 0.25]
		for nz in [-1.0, 1.0]:
			var off := Vector3(0.0, 0.0, 0.12 * nz)
			d.tri(st, pts[0] + off, pts[1] + off, pts[2] + off, Vector2(0, 0), Vector2(1, 0), Vector2(1, 4), Vector3(0, 0, nz))
			d.tri(st, pts[0] + off, pts[2] + off, pts[3] + off, Vector2(0, 0), Vector2(1, 4), Vector2(0, 4), Vector3(0, 0, nz))
	for k in 8:
		var a0 := TAU * float(k) / 8.0
		var a1 := TAU * float(k + 1) / 8.0
		var p0 := Vector3(cos(a0), sin(a0), 0.0) * 1.1
		var p1 := Vector3(cos(a1), sin(a1), 0.0) * 1.1
		var nose := Vector3(0.0, 0.0, 1.6)
		d.tri(st, p0, p1, nose, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1), ((p0 + p1) / 2.0 + Vector3(0, 0, 0.6)).normalized())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var def: Dictionary = d.island.defs["dn_white"]
	var m := ShaderMaterial.new()
	m.shader = d.w.SHADER
	m.set_shader_parameter("albedo_tex", def["tex"])
	m.set_shader_parameter("tint", def["tint"])
	m.set_shader_parameter("fog_color", d.w.FOG)
	m.set_shader_parameter("ambient", d.AMBIENT)
	mi.material_override = m
	d.parts.append({"mats": [m], "centre": at})
	return mi


# --- field walls ------------------------------------------------------------------------------------------

func _walls() -> void:
	for line in WALLS:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var n := ceili(a.distance_to(b) / 3.0)
			for m in n:
				var p0 := a.lerp(b, float(m) / float(n))
				var p1 := a.lerp(b, float(m + 1) / float(n))
				var c := (p0 + p1) / 2.0
				var near: Array = d.road_near(c)
				if not near.is_empty() and float(near[0]) - float(near[2]) < 7.0:
					continue
				if _kept(c) or d.coast_limit(c) < d.ground_y(c.x, c.y) + 2.0:
					continue
				var y0: float = d.ground_y(p0.x, p0.y)
				var y1: float = d.ground_y(p1.x, p1.y)
				var g := minf(y0, y1)
				var top := maxf(y0, y1) + 1.0
				Props.box(d, "dn_flint", Vector3(c.x, (g - 0.4 + top) / 2.0, c.y), Vector3(p0.distance_to(p1) + 0.15, top - g + 0.4, 0.6),
					atan2(p1.x - p0.x, p1.y - p0.y) + PI / 2.0, MID, true)
				_note("wall")


# --- chevrons and marker posts ----------------------------------------------------------------------------

func _chevrons() -> void:
	var r: Dictionary = d.road_r
	if r.is_empty():
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var graded: PackedByteArray = r["graded"]
	var n := pos.size()
	var k := 6
	while k < n - 6:
		var a := Vector2(pos[k - 5].x, pos[k - 5].z)
		var b := Vector2(pos[k].x, pos[k].z)
		var c := Vector2(pos[k + 5].x, pos[k + 5].z)
		var turn := (b - a).angle_to(c - b)          # positive: a right turn (x east, z south)
		var radius := (a.distance_to(b) + b.distance_to(c)) / 2.0 / maxf(absf(turn), 0.0001)
		if radius > CHEVRON_R or graded[k] == 0:
			k += 1
			continue
		var outside := -1.0 if turn > 0.0 else 1.0      # the outside of a right turn is the road's left
		var tan3 := (pos[k + 1] - pos[k - 1])
		tan3.y = 0.0
		tan3 = tan3.normalized()
		var at: Vector3 = pos[k] + right[k] * outside * (half[k] + 3.0)
		at.y = d.ground_y(at.x, at.z)
		Props.post(d, "dn_dark", at, 0.06, 1.6, 4, NEAR)
		# Facing traffic travelling along +tangent; its arrows point into the bend for it, and (mirrored on the
		# back) for the other way too.
		var bend_right := turn > 0.0
		var out := -tan3
		var rt := (-out).cross(Vector3.UP).normalized() * 0.6
		var up := Vector3(0.0, 0.35, 0.0)
		var ctr := at + Vector3(0.0, 1.25, 0.0)
		var q := [ctr - rt - up, ctr + rt - up, ctr + rt + up, ctr - rt + up]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		if not bend_right:     # the texture's chevrons point right
			uv = [Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]
		var st: SurfaceTool = d.batch("dn_chevron", ctr, MID)
		for f in [out, -out]:
			d.tri(st, q[0], q[1], q[2], uv[0], uv[1], uv[2], f)
			d.tri(st, q[0], q[2], q[3], uv[0], uv[2], uv[3], f)
		d._count(MID, 4)
		_note("chevron")
		k += 4


func _posts() -> void:
	var r: Dictionary = d.road_r
	if r.is_empty():
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var graded: PackedByteArray = r["graded"]
	var every := int(POST_EVERY / float(r["step"]))
	for k in range(4, pos.size() - 4, every):
		if graded[k] == 0:
			continue
		for side in [-1.0, 1.0]:
			var at: Vector3 = pos[k] + right[k] * side * (half[k] + 1.6)
			if _kept(Vector2(at.x, at.z)) or at.z < Plan.SS_BACK + 4.0:
				continue
			at.y = d.ground_y(at.x, at.z)
			Props.box(d, "dn_white", at + Vector3(0.0, 0.5, 0.0), Vector3(0.14, 1.0, 0.14), 0.0, NEAR)
			Props.box(d, "dn_amber", at + Vector3(0.0, 0.85, 0.0), Vector3(0.16, 0.12, 0.16), 0.0, NEAR)
			_note("post")


# --- textures ---------------------------------------------------------------------------------------------

## Chevron board: amber chevrons pointing right on black, a thin amber border (the back is mirrored).
static func chevron_tex() -> ImageTexture:
	var t := 256
	var img := Image.create(t, t / 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.03, 0.035))
	var amber := Color(1.0, 0.66, 0.16)
	for y in t / 2:
		for x in t:
			var edge := x < 6 or x >= t - 6 or y < 6 or y >= t / 2 - 6
			var u := float(x) + absf(float(y) - t / 4.0) * 0.9
			var band := fposmod(u, 84.0) < 30.0 and x > 14 and x < t - 14 and y > 12 and y < t / 2 - 12
			if edge or band:
				img.set_pixel(x, y, amber)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The roadside sign: HALFWAY HOUSE in warm capitals over a line of invented script, on dark blue, a lit rim.
static func sign_tex() -> ImageTexture:
	var img := Image.create(512, 192, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.04, 0.06, 0.12))
	var warm := Color(1.0, 0.72, 0.36)
	for x in 512:
		for y in [0, 1, 2, 3, 188, 189, 190, 191]:
			img.set_pixel(x, y, Color(0.3, 0.85, 1.0))
	for y in 192:
		for x in [0, 1, 2, 3, 508, 509, 510, 511]:
			img.set_pixel(x, y, Color(0.3, 0.85, 1.0))
	var line1 := "HALFWAY"
	var line2 := "HOUSE"
	Paint.text(img, Vector2i((512 - Paint.text_width(line1, 8)) / 2, 18), line1, 8, warm)
	Paint.text(img, Vector2i((512 - Paint.text_width(line2, 8)) / 2, 86), line2, 8, warm)
	Paint.script_line(img, Vector2i(96, 156), 320, 20, "halfway", Color(0.4, 0.85, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- the farm ---------------------------------------------------------------------------------------------

func _farm() -> void:
	var c: Vector3 = d.farm_pos()
	var r := _own(FARM)
	var yaw := 0.35
	var ax := Vector3(cos(yaw), 0.0, -sin(yaw))     # the barn's long axis
	var bx := Vector3(sin(yaw), 0.0, cos(yaw))
	var barn: Vector3 = c - bx * 5.0
	Props.box(d, "dn_boards", barn + Vector3(0.0, 2.6, 0.0), Vector3(16.0, 6.0, 9.0), yaw, FAR, true, 3.0)
	_roof("dn_slate", "dn_boards", barn + Vector3(0.0, 5.6, 0.0), ax, 16.0, 9.0, 3.6, 0.5)
	_face("dn_dark", barn + bx * 4.56 + Vector3(0.0, 2.2, 0.0), bx, 4.5, 4.4, MID)
	Props.cyl(d, "dn_steel", c + ax * 9.0 + bx * 3.0 + Vector3(0.0, -0.3, 0.0), 2.6, 13.0, 12, FAR, 0.0, 4.0, "dn_steel", 1.4)
	Props.box(d, "dn_timber", c + ax * -9.5 + bx * 2.0 + Vector3(0.0, 1.6, 0.0), Vector3(5.0, 0.2, 4.0), yaw, MID)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Props.post(d, "dn_timber", c + ax * (-9.5 + sx * 2.3) + bx * (2.0 + sz * 1.8) - Vector3(0.0, 0.3, 0.0), 0.08, 1.9, 4, NEAR)
	Props.box(d, "dn_red", c + ax * -9.5 + bx * 2.0 + Vector3(0.0, 0.7, 0.0), Vector3(2.4, 1.4, 1.6), yaw, NEAR, true)
	d.light_at(c + bx * 1.0 + Vector3(0.0, 5.0, 0.0), Color(1.0, 0.7, 0.4), 0.9)
	Props.post(d, "dn_steel", c + bx * 1.0, 0.1, 5.4, 6, MID)
	Props.box(d, "dn_amber", c + bx * 1.0 + Vector3(0.0, 5.4, 0.0), Vector3(0.5, 0.2, 0.5), 0.0, MID)
	# A post-and-rail fence round the yard, open toward the road (south-east).
	var n := 28
	for i in n:
		var a0 := TAU * float(i) / float(n)
		if absf(wrapf(a0 - 0.6, -PI, PI)) < 0.45:
			continue
		var a1 := TAU * float(i + 1) / float(n)
		var p0 := c + Vector3(cos(a0), 0.0, sin(a0)) * (FARM_R + 1.5)
		var p1 := c + Vector3(cos(a1), 0.0, sin(a1)) * (FARM_R + 1.5)
		p0.y = d.ground_y(p0.x, p0.z)
		p1.y = d.ground_y(p1.x, p1.z)
		_fence(p0, p1)
	_note("farm")
	r = r


# --- the roadhouse's pole sign -------------------------------------------------------------------------

func _pole_sign() -> void:
	var fc: Vector3 = d.forecourt
	var at := fc + Vector3(-6.0, 0.0, 10.0)
	at.y = d.ground_y(at.x, at.z)
	Props.cyl(d, "dn_steel", at, 0.35, 14.0, 8, FAR, 0.0, 4.0)
	var top := at + Vector3(0.0, 14.5, 0.0)
	_face("dn_sign", top + Vector3(0.0, 0.0, 0.25), Vector3(0.0, 0.0, 1.0), 6.0, 2.2, FAR)
	_face("dn_sign", top - Vector3(0.0, 0.0, 0.25), Vector3(0.0, 0.0, -1.0), 6.0, 2.2, FAR)
	Props.box(d, "dn_dark", top, Vector3(6.3, 2.5, 0.45), 0.0, FAR)
	Props.box(d, "dn_cyan", top + Vector3(0.0, 1.32, 0.0), Vector3(6.3, 0.14, 0.5), 0.0, FAR)
	d.light_at(top + Vector3(0.0, -2.0, 1.5), Color(1.0, 0.65, 0.35), 0.8)
	_note("pole_sign")


# --- roadside walls, fences and gates -------------------------------------------------------------------

func _fence(p0: Vector3, p1: Vector3) -> void:
	Props.post(d, "dn_timber", p0 - Vector3(0.0, 0.2, 0.0), 0.07, 1.35, 4, NEAR)
	for h in [0.55, 1.0]:
		Props.beam(d, "dn_timber", p0 + Vector3(0.0, h, 0.0), p1 + Vector3(0.0, h, 0.0), 0.09, NEAR)


func _roadside() -> void:
	var r: Dictionary = d.road_r
	if r.is_empty():
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var half: PackedFloat32Array = r["half"]
	var graded: PackedByteArray = r["graded"]
	var bare: PackedByteArray = r["bare"]
	var s: PackedFloat32Array = r["s"]
	var n := pos.size()
	for side in [1.0, -1.0]:
		var bit := 1 << (0 if side > 0.0 else 1)
		var k := 2
		while k < n - 3:
			var k2 := k + 2
			if graded[k] == 0 or graded[k2] == 0 or (bare[k] & bit) == 0 or (bare[k2] & bit) == 0:
				k = k2
				continue
			var p0: Vector3 = pos[k] + right[k] * side * (half[k] + VERGE)
			var p1: Vector3 = pos[k2] + right[k2] * side * (half[k2] + VERGE)
			var m2 := Vector2((p0.x + p1.x) / 2.0, (p0.z + p1.z) / 2.0)
			var near: Array = d.road_near(m2)
			if p0.z < Plan.SS_BACK + 12.0 or _kept(m2) or (not near.is_empty() and float(near[0]) - float(near[2]) < VERGE - 1.0) \
					or d.coast_limit(m2) < pos[k].y + 3.0:
				k = k2
				continue
			var stretch := int(s[k] / 60.0)
			var h := hash(Vector3i(stretch, int(side), 7)) % 100
			var gate := hash(Vector3i(int(s[k] / 6.0), int(side), 3)) % 29 == 0
			p0.y = d.ground_y(p0.x, p0.z)
			p1.y = d.ground_y(p1.x, p1.z)
			if gate:
				# A five-bar gate between two stone posts.
				Props.post(d, "dn_flint", p0 - Vector3(0.0, 0.2, 0.0), 0.3, 1.5, 4, MID)
				Props.post(d, "dn_flint", p1 - Vector3(0.0, 0.2, 0.0), 0.3, 1.5, 4, MID)
				for b in 5:
					Props.beam(d, "dn_white", p0.lerp(p1, 0.08) + Vector3(0.0, 0.3 + 0.2 * b, 0.0), p0.lerp(p1, 0.92) + Vector3(0.0, 0.3 + 0.2 * b, 0.0), 0.07, NEAR)
				Props.beam(d, "dn_white", p0.lerp(p1, 0.08) + Vector3(0.0, 0.3, 0.0), p0.lerp(p1, 0.92) + Vector3(0.0, 1.1, 0.0), 0.07, NEAR)
				_note("gate")
			elif h < 62:
				var g := minf(p0.y, p1.y)
				var top := maxf(p0.y, p1.y) + 0.95
				Props.box(d, "dn_flint", Vector3((p0.x + p1.x) / 2.0, (g - 0.4 + top) / 2.0, (p0.z + p1.z) / 2.0),
					Vector3(Vector2(p1.x - p0.x, p1.z - p0.z).length() + 0.12, top - g + 0.4, 0.55),
					atan2(p1.x - p0.x, p1.z - p0.z) + PI / 2.0, MID, true)
				_note("roadside_wall")
			else:
				_fence(p0, p1)
				_note("fence")
			k = k2


# --- cat's-eyes ----------------------------------------------------------------------------------------

func _studs() -> void:
	var r: Dictionary = d.road_r
	if r.is_empty():
		return
	var pos: PackedVector3Array = r["pos"]
	var right: PackedVector3Array = r["right"]
	var every := maxi(1, int(STUD_EVERY / float(r["step"])))
	var edge := 4.0      # the edge lines (lane_w 3.75 and half the 0.5 m median)
	for k in range(2, pos.size() - 2, every):
		for o in [-edge, 0.0, edge]:
			var at: Vector3 = pos[k] + right[k] * float(o) + Vector3(0.0, 0.025, 0.0)
			Props.box(d, "dn_amber" if o == 0.0 else "dn_white", at, Vector3(0.12, 0.05, 0.1), atan2(right[k].x, right[k].z), NEAR)
			_note("stud")


# --- extra lamps ---------------------------------------------------------------------------------------

func _lamp(foot: Vector3, toward: Vector3) -> void:
	var t := Vector3(toward.x, 0.0, toward.z).normalized()
	Props.post(d, "dn_dark", foot - Vector3(0.0, 0.3, 0.0), 0.12, 8.3, 6, MID)
	var top := foot + Vector3(0.0, 8.0, 0.0)
	Props.beam(d, "dn_dark", top, top + t * 2.2, 0.12, MID)
	Props.box(d, "dn_amber", top + t * 2.3 - Vector3(0.0, 0.1, 0.0), Vector3(0.55, 0.16, 0.8), atan2(t.x, t.z), MID)
	d.light_at(top + t * 2.5 - Vector3(0.0, 0.8, 0.0), Color(1.0, 0.62, 0.3), 1.0)
	d.solid(foot + Vector3(0.0, 2.0, 0.0), Basis(), Vector3(0.3, 4.0, 0.3))
	_note("lamp")


func _lamps() -> void:
	var r: Dictionary = d.road_r
	if r.is_empty():
		return
	# Round the outside of each hairpin, at angles on its arc (downs.gd `plan_points`), facing its centre.
	for hp in [[d.west_hairpin(), d.WEST_R, [200.0, 150.0, 100.0]], [Vector2(800.0, 1088.0 - d.EAST_R), d.EAST_R, [55.0, 0.0, -55.0]]]:
		var c: Vector2 = hp[0]
		for a in hp[2]:
			var q: Vector2 = c + Vector2.from_angle(deg_to_rad(float(a))) * (float(hp[1]) + 6.0 + 2.6)
			var near: Array = d.road_near(q)
			if not near.is_empty() and float(near[0]) < float(near[2]) + 2.0:
				continue
			var foot := Vector3(q.x, d.ground_y(q.x, q.y), q.y)
			_lamp(foot, Vector3(c.x - q.x, 0.0, c.y - q.y))
	# Beside the road at the lookout track's mouth and just inside both gates.
	for sp in [d.TRACK_FROM + Vector2(10.0, 0.0), Vector2(300.0, 940.0), Vector2(690.0, 940.0)]:
		var k: int = d.w.roads.nearest_section(r, Vector3(sp.x, 0.0, sp.y))
		var p: Vector3 = r["pos"][k]
		var rt: Vector3 = r["right"][k]
		var side := -1.0 if sp == d.TRACK_FROM + Vector2(10.0, 0.0) and rt.z > 0.0 else 1.0
		var q := p + rt * side * (float(r["half"][k]) + 2.6)
		var near: Array = d.road_near(Vector2(q.x, q.z))
		if not near.is_empty() and float(near[0]) < float(near[2]) + 2.0:
			continue
		q.y = d.ground_y(q.x, q.z)
		_lamp(q, -rt * side)


# --- the power line ------------------------------------------------------------------------------------

func _power_line() -> void:
	var a: Vector2 = POWER[0]
	var b: Vector2 = POWER[1]
	var n := ceili(a.distance_to(b) / POWER_STEP)
	var dir := (b - a).normalized()
	var side := Vector3(-dir.y, 0.0, dir.x)
	var tops: Array = []
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		# Step along the line off roads, pads and the rest.
		for tries in 6:
			var near: Array = d.road_near(p)
			if not _kept(p) and (near.is_empty() or float(near[0]) - float(near[2]) > 10.0):
				break
			p += dir * 9.0
		var g: float = d.ground_y(p.x, p.y)
		if g < 2.0:
			continue
		var foot := Vector3(p.x, g - 0.5, p.y)
		var H := 24.0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var base: Vector3 = foot + side * sx * 2.6 + Vector3(dir.x, 0.0, dir.y) * sz * 2.6
				var head: Vector3 = foot + side * sx * 0.7 + Vector3(dir.x, 0.0, dir.y) * sz * 0.7 + Vector3(0.0, H, 0.0)
				Props.beam(d, "dn_steel", base, head, 0.22, FAR)
		for lv in [6.0, 12.0, 18.0]:
			var w2 := lerpf(2.6, 0.7, lv / H)
			for sz in [-1.0, 1.0]:
				var o: Vector3 = Vector3(dir.x, 0.0, dir.y) * sz * w2
				Props.beam(d, "dn_steel", foot + o - side * w2 + Vector3(0.0, lv, 0.0), foot + o + side * w2 + Vector3(0.0, lv, 0.0), 0.12, MID)
		var arm := foot + Vector3(0.0, H - 2.0, 0.0)
		Props.beam(d, "dn_steel", arm - side * 6.0, arm + side * 6.0, 0.3, FAR)
		Props.box(d, "dn_red", foot + Vector3(0.0, H + 0.3, 0.0), Vector3(0.3, 0.3, 0.3), 0.0, FAR)
		d.solid(foot + Vector3(0.0, 3.0, 0.0), Basis(), Vector3(5.2, 6.0, 5.2))
		keep.append([p, 6.0])
		tops.append(arm)
		_note("pylon")
	for i in tops.size() - 1:
		for o in [-5.5, 0.0, 5.5]:
			var p0: Vector3 = tops[i] + side * o - Vector3(0.0, 0.6, 0.0)
			var p1: Vector3 = tops[i + 1] + side * o - Vector3(0.0, 0.6, 0.0)
			var span := p0.distance_to(p1)
			var segs := 8
			for j in segs:
				var t0 := float(j) / segs
				var t1 := float(j + 1) / segs
				var q0 := p0.lerp(p1, t0) - Vector3(0.0, 4.0 * span / 100.0 * 4.0 * t0 * (1.0 - t0), 0.0)
				var q1 := p0.lerp(p1, t1) - Vector3(0.0, 4.0 * span / 100.0 * 4.0 * t1 * (1.0 - t1), 0.0)
				Props.beam(d, "dn_dark", q0, q1, 0.05, MID)
