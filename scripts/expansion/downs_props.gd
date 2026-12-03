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
## Round 2 places with a levelled yard (downs.gd stamps it where the site is clear of the road): id -> [centre, yard
## radius, ground key].
const SITES := {
	"pump": [Vector2(596.0, 978.0), 7.0, "dn_gravel"],
	"mast": [Vector2(548.0, 1058.0), 8.0, "dn_gravel"],
	"barn": [Vector2(402.0, 968.0), 11.0, "dn_dirt"],
	"byre": [Vector2(196.0, 1006.0), 8.0, "dn_dirt"],
}
const BUNKER := Vector2(705.0, 1107.0)          # the pillbox, on the cliff top south of the ridge road
const SOLAR := Rect2(538.0, 950.0, 44.0, 26.0)  # the solar field's tables
const COPSES := [Vector2(352.0, 1040.0), Vector2(660.0, 962.0), Vector2(236.0, 962.0), Vector2(468.0, 944.0), Vector2(800.0, 968.0)]
const WIND := Vector3(0.6, 0.0, -0.8)           # the way the sea wind leans things (from the south-west)
const EDGE_SEG := 4.0                           # a field boundary is built in pieces this long
const SCATTER := 13.0                           # the rough ground's thorns and scrub: one try per square this size
const POST_EVERY := 48.0

var d                        # downs.gd
var built := {}
var drop_spot := Vector3.ZERO
var terminal_spot := Vector3.ZERO
var keep: Array = []         # [Vector2, radius]: walls and the rest stay out
var people: Array = []       # records for south_crowd.gd (records only): {"kind", "pos", "face", ...}
var counter: StaticBody3D    # the Halfway House's food counter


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
	_places()
	_chevrons()
	_posts()
	_farm()
	_pole_sign()
	_roadside()
	_studs()
	_lamps()
	_power_line()
	_field_edges()
	_scatter()
	_bales()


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
	for sx in [-0.75, 0.75]:
		Props.box(d, "dn_steel", front + to_road * 2.2 + along * (3.0 + sx) + Vector3(0.0, 0.2, 0.0), Vector3(0.08, 0.4, 0.44), yaw, NEAR)
	Props.box(d, "dn_dark", front + to_road * 2.2 - along * 3.0 + Vector3(0.0, 0.5, 0.0), Vector3(0.6, 1.0, 0.6), yaw, NEAR, true)
	# The serving hatch in the diner's front: a steel counter under a lit kitchen window and a menu board, two
	# stools. The usable food counter (it joins stalls.gd `counters`: steam and a cigarette machine come with it).
	var hatch: Vector3 = front - along * 5.6
	Props.box(d, "dn_dark", hatch + to_road * 0.22 + Vector3(0.0, 0.5, 0.0), Vector3(3.0, 1.0, 0.4), yaw, NEAR)
	Props.box(d, "dn_steel", hatch + to_road * 0.34 + Vector3(0.0, 1.03, 0.0), Vector3(3.3, 0.08, 0.72), yaw, NEAR)
	_face("dn_dark", hatch + to_road * 0.04 + Vector3(0.0, 1.85, 0.0), to_road, 3.2, 1.75, NEAR)
	_face("dn_window", hatch + to_road * 0.06 + Vector3(0.0, 1.7, 0.0), to_road, 2.8, 1.2, NEAR)
	_face("dn_menu", hatch + to_road * 0.07 + Vector3(0.0, 2.72, 0.0), to_road, 3.0, 0.62, MID)
	for sx in [-0.9, 0.9]:
		Props.post(d, "dn_steel", hatch + to_road * 1.05 + along * sx - Vector3(0.0, 0.08, 0.0), 0.05, 0.7, 6, NEAR)
		Props.cyl(d, "dn_dark", hatch + to_road * 1.05 + along * sx + Vector3(0.0, 0.62, 0.0), 0.19, 0.08, 8, NEAR, 0.0, 0.08, "dn_dark")
	d.light_at(hatch + to_road * 1.3 + Vector3(0.0, 2.4, 0.0), Color(1.0, 0.72, 0.42), 0.9)
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 2.0, 0.8)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.transform = Transform3D(Basis(Vector3.UP, yaw), hatch + to_road * 0.36 + Vector3(0.0, 0.95, 0.0))
	body.name = "HALFWAY HOUSE COUNTER"
	body.set_meta("tip", "food")
	# The Game autoload by path: a roads-only test loads this script before any autoload exists.
	var game: Node = d.get_node("/root/Game")
	body.set_meta("prompt", func() -> String: return "%s: Eat at the counter (%d cr)" % [game.prompt_key("interact"), game.FOOD_COST])
	body.set_meta("action", func() -> void: game.buy_food())
	body.set_meta("gesture", "eat")
	body.set_meta("gesture_time", 4.0)
	d.add_child(body)
	counter = body
	if d.island.get("stalls") != null:
		d.island.stalls.counters.append(body)
	# People (south_crowd.gd): on the bench, eating beside the hatch, by the pumps, smoking under the sign.
	var gy: float = fc.y - 0.08
	var on := func(p: Vector3) -> Vector3: return Vector3(p.x, gy, p.z)
	people.append({"kind": "seat", "pos": on.call(front + to_road * 2.2 + along * 3.0), "face": to_road, "seat": gy + 0.58})
	people.append({"kind": "eat", "pos": on.call(hatch + to_road * 0.95 + along * 2.4), "face": -to_road})
	people.append({"kind": "stand", "pos": on.call(cn + along * 0.4 + to_road * 1.6), "face": -to_road, "clips": ["idle_look", "phone", "idle_chill"]})
	people.append({"kind": "stand", "pos": on.call(fc + to_road * (d.FORECOURT - 4.5) - along * 6.5), "face": -along, "clips": ["smoke", "phone"]})
	people.append({"kind": "stand", "pos": on.call(front + to_road * 1.6 + along * 6.0), "face": to_road, "clips": ["smoke", "idle_chill", "phone"]})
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
	for a in [PI * 1.38, PI * 1.5, PI * 1.62]:
		var out := Vector3(cos(a), 0.0, sin(a))
		people.append({"kind": "rail", "pos": c + out * (R - 0.95), "face": out})
	for a in [PI * 1.3, PI * 1.7]:
		var b := c + Vector3(cos(a) * (R - 2.2), 0.0, sin(a) * (R - 2.2))
		var yaw := atan2(cos(a), sin(a))
		people.append({"kind": "seat", "pos": b, "face": Vector3(cos(a), 0.0, sin(a)), "seat": c.y + 0.5})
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
	people.append({"kind": "stand", "pos": board + Vector3(0.3, 0.0, 1.1), "face": Vector3(0.0, 0.0, -1.0), "clips": ["idle_look", "phone"]})
	people.append({"kind": "stand", "pos": lamp + Vector3(-1.2, 0.0, 0.8), "face": Vector3(-1.0, 0.0, 0.0), "clips": ["smoke", "idle_chill"]})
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


## The hatch's menu board: rows of invented script, each with a price, on black; a warm rule under the top row.
static func menu_tex() -> ImageTexture:
	var img := Image.create(384, 80, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.03, 0.035))
	var warm := Color(1.0, 0.78, 0.45)
	for col in 3:
		var x0 := 10 + col * 126
		Paint.script_line(img, Vector2i(x0, 8), 100, 12, "menu%d" % col, warm)
		for row in 3:
			var y := 30 + row * 16
			Paint.script_line(img, Vector2i(x0, y), 70, 9, "dish%d%d" % [col, row], Color(0.8, 0.82, 0.8))
			Paint.text(img, Vector2i(x0 + 82, y), str(8 + (col * 7 + row * 5) % 14), 1, warm)
		for x in range(x0, x0 + 108):
			img.set_pixel(x, 24, warm)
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
	# A floodlight on the barn's gable and a lit side window: the farm reads from the ridge road and the air.
	Props.box(d, "dn_lit", barn + ax * 8.1 + Vector3(0.0, 5.2, 0.0), Vector3(0.25, 0.3, 0.6), yaw, FAR)
	d.light_at(barn + ax * 9.5 + Vector3(0.0, 4.6, 0.0), Color(1.0, 0.82, 0.6), 0.9)
	_face("dn_window", barn - bx * 4.56 + ax * 3.0 + Vector3(0.0, 2.6, 0.0), -bx, 1.4, 1.0, FAR)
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


# =====================================================================================================================
# Round 2 (2 Dec 2026): the Downs filled in. Field boundaries on downs.gd's field lattice (hedges with gaps and
# hedgerow trees, flint walls, fences), copses, wind-bent thorns and scrub on the rough ground, round bales on the
# stubble, and more places: a Dutch barn, a ruined byre, a pump house, a relay mast with red beacons, an old coast
# bunker, a small solar field. Hashes only; nothing draws on a shared RNG.
# =====================================================================================================================

func _h01(a: int, b: int, c: int) -> float:
	return float(absi(hash(Vector3i(a, b, c))) % 10000) / 9999.0


func _g3(p: Vector2) -> Vector3:
	return Vector3(p.x, d.ground_y(p.x, p.y), p.y)


func _road_gap(p: Vector2) -> float:
	var near: Array = d.road_near(p)
	return INF if near.is_empty() else float(near[0]) - float(near[2])


# --- field boundaries ----------------------------------------------------------------------------------

func _field_edges() -> void:
	var rows: PackedFloat32Array = d.field_rows()
	for k in range(1, rows.size() - 1):
		_edge_run(Vector2(250.0, rows[k]), Vector2(1150.0, rows[k]), k * 1000, 24)
	for r in rows.size() - 1:
		var cols: PackedFloat32Array = d.field_cols(r)
		for m in range(1, cols.size() - 1):
			_edge_run(Vector2(cols[m], rows[r]), Vector2(cols[m], rows[r + 1]), 500000 + r * 1000 + m, 1000)


## One boundary line (in the field lattice's u, v), in EDGE_SEG pieces: each stretch of `stretch` pieces is a hedge,
## a flint wall, a fence or open, by hash; hedges have gaps and now and then a tree.
func _edge_run(a: Vector2, b: Vector2, salt: int, stretch: int) -> void:
	var n := ceili(a.distance_to(b) / EDGE_SEG)
	for i in n:
		var q0: Vector2 = d.field_xz(a.lerp(b, float(i) / float(n)))
		var q1: Vector2 = d.field_xz(a.lerp(b, float(i + 1) / float(n)))
		var mid := (q0 + q1) / 2.0
		if mid.x < d.BACK_X.x or mid.x > d.BACK_X.y or mid.y < Plan.SS_BACK or mid.y > 1140.0:
			continue
		if d.farm_field(mid) < 1.4 or d.farm_field(q0) < 0.4 or d.farm_field(q1) < 0.4 or _kept(mid):
			continue
		var kind := absi(hash(Vector3i(salt, i / stretch, 4))) % 100
		if kind >= 92:
			continue
		if absi(hash(Vector3i(salt, i, 9))) % 17 == 0:
			continue                                   # a gap: a gateway, a break
		var p0 := _g3(q0)
		var p1 := _g3(q1)
		if kind < 56:
			_hedge(p0, p1)
			_note("hedge")
			if absi(hash(Vector3i(salt, i, 5))) % 8 == 0:
				_tree(mid, 1.25 + 0.6 * _h01(salt, i, 6))
		elif kind < 76:
			var g := minf(p0.y, p1.y)
			var top := maxf(p0.y, p1.y) + 1.0
			Props.box(d, "dn_flint", Vector3(mid.x, (g - 0.4 + top) / 2.0, mid.y), Vector3(q0.distance_to(q1) + 0.15, top - g + 0.4, 0.6),
				atan2(q1.x - q0.x, q1.y - q0.y) + PI / 2.0, MID, true)
			_note("wall")
		else:
			_fence(p0, p1)
			_note("fence")


func _hedge_h(p: Vector3) -> float:
	return 1.35 + 0.9 * _h01(roundi(p.x * 10.0), roundi(p.z * 10.0), 3)


## A hedge from p0 to p1 (on the ground): a lumpy bank of leaves, wider at the foot, its top height a hash of each
## end (so pieces meet), ends closed. Solid.
func _hedge(p0: Vector3, p1: Vector3) -> void:
	var dir := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var mid := (p0 + p1) / 2.0
	var st: SurfaceTool = d.batch("dn_leaf", mid, MID)
	var ends: Array = []
	for p: Vector3 in [p0, p1]:
		var h := _hedge_h(p)
		var lean := (_h01(roundi(p.x * 10.0), roundi(p.z * 10.0), 8) - 0.5) * 0.5
		ends.append([p - side * 0.85 - Vector3(0, 0.2, 0), p + side * 0.85 - Vector3(0, 0.2, 0),
			p + side * (0.42 + lean) + Vector3(0, h, 0), p - side * (0.42 - lean) + Vector3(0, h, 0)])
	var a: Array = ends[0]
	var b: Array = ends[1]
	var l := p0.distance_to(p1) / 2.0
	d.quad(st, [a[0], b[0], b[3], a[3]], [Vector2(0, 1), Vector2(l, 1), Vector2(l, 0), Vector2(0, 0)], -side + Vector3(0, 0.35, 0))
	d.quad(st, [a[1], b[1], b[2], a[2]], [Vector2(0, 1), Vector2(l, 1), Vector2(l, 0), Vector2(0, 0)], side + Vector3(0, 0.35, 0))
	d.quad(st, [a[3], b[3], b[2], a[2]], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.4), Vector2(0, 0.4)], Vector3.UP)
	d.quad(st, [a[0], a[1], a[2], a[3]], [Vector2(0, 1), Vector2(0.8, 1), Vector2(0.6, 0), Vector2(0.2, 0)], -dir)
	d.quad(st, [b[0], b[1], b[2], b[3]], [Vector2(0, 1), Vector2(0.8, 1), Vector2(0.6, 0), Vector2(0.2, 0)], dir)
	d._count(MID, 10)
	# A lumpy crown along the top, so the hedge's line is broken and leafy, not a box.
	var hh := (_hedge_h(p0) + _hedge_h(p1)) / 2.0
	var seed_v := roundi(mid.x * 7.0) * 31 + roundi(mid.z * 7.0)
	_clump(mid + Vector3(0.0, hh - 0.15, 0.0) + dir * (_h01(seed_v, 1, 41) - 0.5) * 1.2, 0.95 + 0.35 * _h01(seed_v, 2, 41), seed_v, MID, WIND * 0.1, 0.75)
	d.solid(mid + Vector3(0.0, 0.6, 0.0), Basis(Vector3.UP, atan2(dir.x, dir.z) + PI / 2.0), Vector3(p0.distance_to(p1), 1.6, 1.0))


# --- trees, thorns, scrub -------------------------------------------------------------------------------

## One clump of leaves (kiln_sky.gd's lumpy ball: 7 sides, 3 rings, flat-shaded), `lean` pushing its top over.
func _clump(c: Vector3, r: float, seed_v: int, tier: int, lean := Vector3.ZERO, squash := 0.85) -> void:
	const SIDES := 7
	const RINGS := 3
	var st: SurfaceTool = d.batch("dn_leaf", c, tier)
	var pts: Array = []
	for j in RINGS + 2:
		var lat := -PI / 2.0 + PI * float(j) / float(RINGS + 1)
		var row: Array = []
		for k in SIDES:
			var lon := TAU * (float(k) + 0.5 * float(j % 2)) / float(SIDES)
			var bump := 0.78 + 0.44 * float(absi(hash(Vector3i(seed_v, j, k))) % 100) / 100.0
			var sq := 0.62 if lat < 0.0 else squash
			var p := Vector3(cos(lat) * cos(lon), sin(lat) * sq, cos(lat) * sin(lon)) * r * bump
			p += lean * maxf(0.0, p.y / r + 0.3)
			row.append(c + p)
			if j == 0 or j == RINGS + 1:
				break
		pts.append(row)
	for j in RINGS + 1:
		var lo: Array = pts[j]
		var hi: Array = pts[j + 1]
		var v0 := float(j) / float(RINGS + 1)
		var v1 := float(j + 1) / float(RINGS + 1)
		for k in SIDES:
			var u0 := 2.0 * float(k) / float(SIDES)
			var u1 := 2.0 * float(k + 1) / float(SIDES)
			var a: Vector3 = lo[k % lo.size()]
			var b: Vector3 = lo[(k + 1) % lo.size()]
			var e: Vector3 = hi[k % hi.size()]
			var g: Vector3 = hi[(k + 1) % hi.size()]
			if lo.size() > 1:
				d.tri(st, a, b, g, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), (a + b + g) / 3.0 - c)
				d._count(tier, 1)
			if hi.size() > 1:
				d.tri(st, a, g, e, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), (a + g + e) / 3.0 - c)
				d._count(tier, 1)


## A hedgerow or copse tree: a trunk, two limbs and four clumps, leaning a little from the sea wind. Solid trunk.
func _tree(at: Vector2, s: float) -> void:
	var f := _g3(at) - Vector3(0.0, 0.3, 0.0)
	var h := absi(hash(Vector3i(roundi(f.x * 10.0), roundi(f.z * 10.0), 77)))
	var turn := float(h % 360) * PI / 180.0
	var lean := WIND * 0.5 * s
	Props.cyl(d, "dn_bark", f, 0.2 * s, 2.9 * s, 6, MID, 0.0, 3.0, "", 0.0, 0.11 * s)
	for k in 2:
		var a := turn + PI * float(k) + 0.5
		var from := f + Vector3(0.0, 2.4 * s, 0.0)
		Props.beam(d, "dn_bark", from, from + Vector3(cos(a) * 0.8 * s, 0.9 * s, sin(a) * 0.8 * s) + lean * 0.4, 0.09 * s, NEAR)
	var clumps := [[Vector3(0.0, 3.7, 0.0), 1.35], [Vector3(0.9, 3.2, 0.15), 1.0], [Vector3(-0.8, 3.3, 0.4), 1.0], [Vector3(0.0, 3.25, -0.9), 0.95]]
	for i in clumps.size():
		var o: Vector3 = clumps[i][0]
		var jx := float((h >> (i * 3)) % 7) / 7.0 - 0.5
		var jz := float((h >> (i * 3 + 9)) % 7) / 7.0 - 0.5
		o = Vector3(o.x + jx * 0.4, o.y + jz * 0.25, o.z + jz * 0.4).rotated(Vector3.UP, turn)
		_clump(f + o * s + lean, float(clumps[i][1]) * s * (0.9 + 0.2 * float((h >> (i + 4)) % 5) / 4.0), h + i * 7919, MID, lean * 0.6)
	d.solid(f + Vector3(0.0, 1.6, 0.0), Basis.IDENTITY, Vector3(0.5, 3.2, 0.5))
	_note("tree")


## A wind-bent thorn: a leaning trunk and two or three flattened clumps streaming downwind.
func _thorn(at: Vector2) -> void:
	var f := _g3(at) - Vector3(0.0, 0.2, 0.0)
	var h := absi(hash(Vector3i(roundi(f.x * 10.0), roundi(f.z * 10.0), 78)))
	var s := 0.8 + 0.5 * float(h % 100) / 100.0
	var top := f + Vector3(0.0, 1.7 * s, 0.0) + WIND * 1.1 * s
	Props.beam(d, "dn_bark", f, f + Vector3(0.0, 0.9 * s, 0.0) + WIND * 0.25 * s, 0.2 * s, NEAR)
	Props.beam(d, "dn_bark", f + Vector3(0.0, 0.9 * s, 0.0) + WIND * 0.25 * s, top, 0.13 * s, NEAR)
	for i in 2 + h % 2:
		var c := top + WIND * (0.3 + 0.95 * float(i)) * s + Vector3(0.0, 0.25 - 0.22 * float(i), 0.0) * s
		_clump(c, (1.15 - 0.2 * float(i)) * s, h + i * 131, MID, WIND * 0.7 * s, 0.6)
	_note("thorn")


func _scatter() -> void:
	var gx := 122.0
	while gx < 878.0:
		var gz := 934.0
		while gz < 1134.0:
			var ix := roundi(gx)
			var iz := roundi(gz)
			var p := Vector2(gx + (_h01(ix, iz, 1) - 0.5) * 10.0, gz + (_h01(ix, iz, 2) - 0.5) * 10.0)
			gz += SCATTER
			var pick := _h01(ix, iz, 3)
			if pick > 0.42:
				continue
			var y: float = d.ground_y(p.x, p.y)
			if y < 2.0 or d.farm_field(p) > -2.0 or _road_gap(p) < 9.5 or _kept(p):
				continue
			if d._inland(p) - d.coast_limit(p) > -1.5:
				continue                                # on the cliff face or its lip
			if pick < 0.09:
				_thorn(p)
			else:
				var r := 0.7 + 0.7 * _h01(ix, iz, 4)
				_clump(Vector3(p.x, y + r * 0.25, p.y), r, ix * 31 + iz, NEAR, WIND * 0.25, 0.7)
				if _h01(ix, iz, 5) < 0.5:
					_clump(Vector3(p.x + r * 1.1, y + r * 0.15, p.y + r * 0.5), r * 0.75, ix * 37 + iz, NEAR, WIND * 0.2, 0.7)
				_note("scrub")
		gx += SCATTER
	for c: Vector2 in COPSES:
		for k in 9:
			var o := Vector2(_h01(roundi(c.x), k, 11) - 0.5, _h01(roundi(c.y), k, 12) - 0.5) * 30.0
			var p := c + o
			if _kept(p) or _road_gap(p) < 10.0 or d.ground_y(p.x, p.y) < 2.0:
				continue
			_tree(p, 1.3 + 0.7 * _h01(roundi(c.x), k, 13))
		keep.append([c, 14.0])


# --- bales ----------------------------------------------------------------------------------------------

func _disc(key: String, c: Vector3, axis: Vector3, r: float, tier: int) -> void:
	var x := axis.cross(Vector3.UP).normalized()
	var y := axis.cross(x).normalized()
	var st: SurfaceTool = d.batch(key, c, tier)
	for k in 8:
		var a0 := TAU * float(k) / 8.0
		var a1 := TAU * float(k + 1) / 8.0
		d.tri(st, c, c + (x * cos(a0) + y * sin(a0)) * r, c + (x * cos(a1) + y * sin(a1)) * r,
			Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), axis)
	d._count(tier, 8)


func _bale(at: Vector2, yaw: float) -> void:
	var c := _g3(at) + Vector3(0.0, 0.62, 0.0)
	var ax := Vector3(cos(yaw), 0.0, sin(yaw))
	Props.pipe(d, "dn_hay", c - ax * 0.6, c + ax * 0.6, 0.65, 8, NEAR)
	_disc("dn_hay", c - ax * 0.6, -ax, 0.65, NEAR)
	_disc("dn_hay", c + ax * 0.6, ax, 0.65, NEAR)
	d.solid(c, Basis(Vector3.UP, -yaw), Vector3(1.2, 1.2, 1.2))
	_note("bale")


func _bales() -> void:
	var rows: PackedFloat32Array = d.field_rows()
	for r in rows.size() - 1:
		var cols: PackedFloat32Array = d.field_cols(r)
		for m in cols.size() - 1:
			if d.FIELD_KEYS[d.field_kind(r, m)] != "dn_stubble":
				continue
			for k in 9:
				var q := Vector2(lerpf(cols[m] + 5.0, cols[m + 1] - 5.0, _h01(r, m * 16 + k, 21)), lerpf(rows[r] + 5.0, rows[r + 1] - 5.0, _h01(r, m * 16 + k, 22)))
				var p: Vector2 = d.field_xz(q)
				if p.x < d.BACK_X.x or p.x > d.BACK_X.y or p.y < Plan.SS_BACK or d.farm_field(p) < 3.0 or _kept(p):
					continue
				_bale(p, d.FIELD_ROT + (PI / 2.0 if _h01(r, m, 23) < 0.5 else 0.0) + (_h01(r, k, 24) - 0.5) * 0.3)


# --- the new places -----------------------------------------------------------------------------------

## A chain-link compound fence round a circle (posts and two rails), open over `gate` radians round angle `gate_at`.
func _ring_fence(c: Vector3, radius: float, gate_at: float, gate := 0.5) -> void:
	var n := maxi(8, roundi(TAU * radius / 3.0))
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		if absf(wrapf((a0 + a1) / 2.0 - gate_at, -PI, PI)) < gate:
			continue
		var p0 := _g3(Vector2(c.x + cos(a0) * radius, c.z + sin(a0) * radius))
		var p1 := _g3(Vector2(c.x + cos(a1) * radius, c.z + sin(a1) * radius))
		Props.post(d, "dn_steel", p0 - Vector3(0.0, 0.2, 0.0), 0.05, 2.3, 4, NEAR)
		for h: float in [0.3, 1.15, 2.0]:
			Props.beam(d, "dn_steel", p0 + Vector3(0.0, h, 0.0), p1 + Vector3(0.0, h, 0.0), 0.05, NEAR)


## A yard lamp on a post: lit head (reads from far off) and a light in the pool.
func _yard_lamp(foot: Vector3, tall: float, col: Color, strength: float, head := "dn_amber") -> void:
	Props.post(d, "dn_steel", foot - Vector3(0.0, 0.2, 0.0), 0.09, tall + 0.2, 6, MID)
	Props.box(d, head, foot + Vector3(0.0, tall, 0.0), Vector3(0.55, 0.2, 0.55), 0.0, FAR)
	d.light_at(foot + Vector3(0.0, tall - 0.5, 0.0), col, strength)
	d.solid(foot + Vector3(0.0, 1.5, 0.0), Basis.IDENTITY, Vector3(0.3, 3.0, 0.3))


func _places() -> void:
	for id: String in d.sites:
		var c: Vector3 = d.sites[id]
		match id:
			"pump": _pump(c)
			"mast": _mast(c)
			"barn": _dutch_barn(c)
			"byre": _byre(c)
	_bunker()
	_solar()


## A Dutch barn: an open steel frame under a curved rusted roof, one side and the back sheeted, hay stacked inside,
## a flat trailer, a yard lamp.
func _dutch_barn(c: Vector3) -> void:
	var yaw: float = d.FIELD_ROT
	var ax := Vector3(cos(yaw), 0.0, sin(yaw))      # along the barn
	var bx := Vector3(-sin(yaw), 0.0, cos(yaw))
	var b := c - bx * 2.0
	var L := 15.0
	var W := 8.0
	var eave := 5.4
	for i in 4:
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = b + ax * lerpf(-L / 2.0, L / 2.0, float(i) / 3.0) + bx * s * W / 2.0
			Props.box(d, "dn_rust", foot + Vector3(0.0, eave / 2.0 - 0.2, 0.0), Vector3(0.22, eave + 0.4, 0.22), -yaw, MID, true)
	var R := 5.0
	var a_max := asin(W / 2.0 / R)
	var steps := 6
	for k in steps:
		var a0 := lerpf(-a_max, a_max, float(k) / float(steps))
		var a1 := lerpf(-a_max, a_max, float(k + 1) / float(steps))
		var o0 := bx * sin(a0) * R + Vector3(0.0, eave + (cos(a0) - cos(a_max)) * R, 0.0)
		var o1 := bx * sin(a1) * R + Vector3(0.0, eave + (cos(a1) - cos(a_max)) * R, 0.0)
		Props.sheet(d, "dn_rust", b - ax * (L / 2.0 + 0.4) + o0, b + ax * (L / 2.0 + 0.4) + o0, b + ax * (L / 2.0 + 0.4) + o1, b - ax * (L / 2.0 + 0.4) + o1, FAR, true, 2.0)
	# The weather side (south-west) sheeted down to a metre off the ground, and the west gable.
	Props.sheet(d, "dn_rust", b - ax * L / 2.0 + bx * W / 2.0 + Vector3(0, 1.0, 0), b + ax * L / 2.0 + bx * W / 2.0 + Vector3(0, 1.0, 0),
		b + ax * L / 2.0 + bx * W / 2.0 + Vector3(0, eave, 0), b - ax * L / 2.0 + bx * W / 2.0 + Vector3(0, eave, 0), MID, true, 2.0)
	Props.sheet(d, "dn_rust", b - ax * L / 2.0 - bx * W / 2.0 + Vector3(0, 1.6, 0), b - ax * L / 2.0 + bx * W / 2.0 + Vector3(0, 1.6, 0),
		b - ax * L / 2.0 + bx * W / 2.0 + Vector3(0, eave, 0), b - ax * L / 2.0 - bx * W / 2.0 + Vector3(0, eave, 0), MID, true, 2.0)
	# Hay: two bays stacked high, one half gone.
	Props.box(d, "dn_hay", b - ax * 4.8 + Vector3(0.0, 2.0, 0.0), Vector3(4.6, 4.0, 6.6), -yaw, MID, true, 1.2)
	Props.box(d, "dn_hay", b - ax * 0.2 + bx * 1.2 + Vector3(0.0, 1.2, 0.0), Vector3(4.4, 2.4, 4.2), -yaw, MID, true, 1.2)
	Props.box(d, "dn_hay", b - ax * 0.4 + bx * 1.6 + Vector3(0.0, 2.9, 0.0), Vector3(2.4, 1.2, 2.4), -yaw + 0.2, NEAR, false, 1.2)
	# A flat trailer in the yard with a couple of bales on it.
	var t := c + bx * 6.0 + ax * 3.0
	Props.box(d, "dn_timber", t + Vector3(0.0, 0.95, 0.0), Vector3(4.6, 0.16, 2.2), -yaw - 0.3, NEAR, true)
	Props.box(d, "dn_dark", t + Vector3(0.0, 0.45, 0.0), Vector3(1.0, 0.8, 2.3), -yaw - 0.3, NEAR)
	Props.box(d, "dn_hay", t + Vector3(0.3, 1.55, 0.0), Vector3(2.2, 1.0, 1.6), -yaw - 0.3, NEAR, false, 1.2)
	_yard_lamp(c + bx * 3.4 - ax * 8.6, 6.0, Color(1.0, 0.68, 0.36), 1.0)
	_face("dn_lit", b + ax * (L / 2.0 + 0.02) + Vector3(0.0, eave - 0.5, 0.0), ax, 0.9, 0.35, FAR)
	d.light_at(b + ax * (L / 2.0 + 1.5) + Vector3(0.0, eave - 1.2, 0.0), Color(1.0, 0.8, 0.55), 0.7)
	keep.append([Vector2(c.x, c.z), float(SITES["barn"][1]) + 4.0])
	_note("dutch_barn")


## A ruined flint byre: the back wall standing, the sides stepping down, bare rafters, rubble.
func _byre(c: Vector3) -> void:
	var yaw := 0.5
	var ax := Vector3(cos(yaw), 0.0, sin(yaw))
	var bx := Vector3(-sin(yaw), 0.0, cos(yaw))
	var L := 10.0
	var W := 5.2
	Props.box(d, "dn_flint", c - bx * W / 2.0 + Vector3(0.0, 1.5, 0.0), Vector3(L, 3.4, 0.6), -yaw, MID, true)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var hh := 3.0 - 0.9 * float(k) - (0.5 if s > 0.0 else 0.0)
			var at: Vector3 = c + ax * s * (L / 2.0 - 0.3) + bx * (-W / 2.0 + 0.9 + 1.7 * float(k))
			Props.box(d, "dn_flint", at + Vector3(0.0, hh / 2.0 - 0.2, 0.0), Vector3(0.6, hh + 0.4, 1.7), -yaw, MID, true)
	Props.box(d, "dn_flint", c + bx * W / 2.0 - ax * 3.4 + Vector3(0.0, 0.5, 0.0), Vector3(2.6, 1.4, 0.6), -yaw, MID, true)
	Props.box(d, "dn_flint", c + bx * W / 2.0 + ax * 3.8 + Vector3(0.0, 0.25, 0.0), Vector3(1.8, 0.9, 0.6), -yaw, MID, true)
	for k in 3:
		var at: Vector3 = c + ax * (-3.0 + 3.0 * float(k)) + Vector3(0.0, 3.0, 0.0)
		Props.beam(d, "dn_timber", at - bx * W / 2.0, at + bx * 0.2 + Vector3(0.0, 1.5, 0.0), 0.16, NEAR)
		if k != 1:
			Props.beam(d, "dn_timber", at + bx * 0.2 + Vector3(0.0, 1.5, 0.0), at + bx * (W / 2.0 - 0.6) + Vector3(0.0, -1.6 - 0.6 * float(k), 0.0), 0.16, NEAR)
	for k in 6:
		var o := ax * (_h01(k, 1, 31) - 0.5) * 8.0 + bx * (_h01(k, 2, 31) * 3.0 + 0.5)
		Props.box(d, "dn_flint", c + o + Vector3(0.0, 0.2, 0.0), Vector3(0.7, 0.5, 0.6), _h01(k, 3, 31) * 3.0, NEAR)
	_thorn(Vector2(c.x, c.z) + Vector2(ax.x, ax.z) * 7.0)
	keep.append([Vector2(c.x, c.z), float(SITES["byre"][1]) + 3.0])
	_note("byre")


## The pump house at the head of the combe: a brick box under a concrete slab, a steel door under a caged lamp,
## mains rising out of the ground with valve wheels, a pressure tank, a compound fence.
func _pump(c: Vector3) -> void:
	var yaw := -0.15
	var ax := Vector3(cos(yaw), 0.0, sin(yaw))
	var bx := Vector3(-sin(yaw), 0.0, cos(yaw))
	var b := c - ax * 1.2
	Props.box(d, "dn_brick", b + Vector3(0.0, 1.7, 0.0), Vector3(5.6, 3.8, 4.4), -yaw, FAR, true, 2.0, "dn_concrete")
	Props.box(d, "dn_concrete", b + Vector3(0.0, 3.72, 0.0), Vector3(6.3, 0.28, 5.1), -yaw, MID, false, 3.0, "", 2.5, true)
	var front := b + bx * 2.22
	_face("dn_rust", front + ax * 1.2 + Vector3(0.0, 1.05, 0.0), bx, 1.1, 2.1, NEAR)
	_face("dn_dark", front - ax * 1.3 + Vector3(0.0, 2.4, 0.0), bx, 1.4, 0.7, NEAR)
	Props.box(d, "dn_lit", front + ax * 1.2 + bx * 0.12 + Vector3(0.0, 2.5, 0.0), Vector3(0.3, 0.2, 0.2), -yaw, FAR)
	d.light_at(front + ax * 1.2 + bx * 1.4 + Vector3(0.0, 2.3, 0.0), Color(0.82, 0.92, 1.0), 0.8)
	for s: float in [-1.0, 1.0]:
		var out := b + ax * 2.8 + bx * s * 1.0 + Vector3(0.0, 1.0, 0.0)
		Props.pipe(d, "dn_steel", out, out + ax * 2.4, 0.26, 8, MID)
		Props.pipe(d, "dn_steel", out + ax * 2.4, out + ax * 2.4 - Vector3(0.0, 1.5, 0.0), 0.26, 8, MID)
		Props.cyl(d, "dn_red", out + ax * 1.2 + Vector3(0.0, 0.3, 0.0), 0.3, 0.06, 8, NEAR, 0.0, 0.06, "dn_red")
		Props.post(d, "dn_steel", out + ax * 1.2 + Vector3(0.0, 0.2, 0.0), 0.05, 0.12, 4, NEAR)
	Props.cyl(d, "dn_steel", c + ax * 3.4 - bx * 3.6 - Vector3(0.0, 0.3, 0.0), 1.5, 3.8, 12, MID, 4.0, 3.8, "dn_steel", 0.5)
	d.solid(c + ax * 3.4 - bx * 3.6 + Vector3(0.0, 1.6, 0.0), Basis.IDENTITY, Vector3(2.6, 3.6, 2.6))
	_ring_fence(c, float(SITES["pump"][1]) + 1.2, atan2(bx.z, bx.x), 0.4)
	keep.append([Vector2(c.x, c.z), float(SITES["pump"][1]) + 4.0])
	_note("pump_house")


## The relay mast: a tapering lattice tower with dishes and whips, red beacons at the top and half way, an
## equipment cabin and a compound fence.
func _mast(c: Vector3) -> void:
	var H := 46.0
	var base := 3.0
	var top := 0.55
	var foot := c - Vector3(0.0, 0.3, 0.0)
	var sections := 8
	var corner := func(k: int, y: float) -> Vector3:
		var hw := lerpf(base, top, y / H)
		return foot + Vector3(hw if k == 0 or k == 1 else -hw, y, hw if k == 1 or k == 2 else -hw)
	for sct in sections:
		var y0 := H * float(sct) / float(sections)
		var y1 := H * float(sct + 1) / float(sections)
		for k in 4:
			Props.beam(d, "dn_steel", corner.call(k, y0), corner.call(k, y1), 0.2, FAR)
			Props.beam(d, "dn_steel", corner.call(k, y1), corner.call((k + 1) % 4, y1), 0.1, MID)
			Props.beam(d, "dn_steel", corner.call(k, y0), corner.call((k + 1) % 4, y1), 0.09, MID)
	for dish in [[30.0, 0.4, 1.1], [36.5, 2.4, 0.8], [40.0, 4.3, 0.9]]:
		var a: float = dish[1]
		var out := Vector3(cos(a), 0.0, sin(a))
		var at := foot + Vector3(0.0, float(dish[0]), 0.0) + out * (lerpf(base, top, float(dish[0]) / H) + 0.5)
		Props.pipe(d, "dn_white", at, at + out * 0.5, float(dish[2]), 8, MID)
		_disc("dn_white", at + out * 0.5, out, float(dish[2]), MID)
		_disc("dn_steel", at, -out, float(dish[2]), MID)
	Props.post(d, "dn_steel", foot + Vector3(0.0, H, 0.0), 0.05, 5.0, 4, MID)
	Props.post(d, "dn_steel", foot + Vector3(0.4, H - 4.0, 0.3), 0.04, 6.0, 4, NEAR)
	Props.box(d, "dn_red", foot + Vector3(0.0, H + 0.3, 0.0), Vector3(0.5, 0.5, 0.5), 0.0, FAR)
	d.light_at(foot + Vector3(0.0, H, 0.0), Color(1.0, 0.15, 0.1), 0.9)
	for k: int in [0, 2]:
		Props.box(d, "dn_red", corner.call(k, H / 2.0), Vector3(0.4, 0.4, 0.4), 0.0, FAR)
	d.light_at(foot + Vector3(0.0, H / 2.0, 0.0), Color(1.0, 0.15, 0.1), 0.6)
	d.solid(foot + Vector3(0.0, 3.0, 0.0), Basis.IDENTITY, Vector3(5.0, 6.0, 5.0))
	# The cabin and its lamp.
	var cab := c + Vector3(5.2, 0.0, -1.0)
	Props.box(d, "dn_steel", cab + Vector3(0.0, 1.2, 0.0), Vector3(2.6, 2.6, 3.4), 0.0, MID, true, 2.0, "dn_dark")
	_face("dn_dark", cab + Vector3(-1.32, 1.0, 0.6), Vector3(-1, 0, 0), 0.9, 1.9, NEAR)
	Props.box(d, "dn_lit", cab + Vector3(-1.36, 2.2, 0.6), Vector3(0.12, 0.16, 0.3), 0.0, FAR)
	d.light_at(cab + Vector3(-2.4, 2.0, 0.6), Color(0.82, 0.92, 1.0), 0.6)
	Props.box(d, "dn_steel", cab + Vector3(0.0, 2.75, -0.6), Vector3(1.4, 0.5, 1.2), 0.0, NEAR)
	_ring_fence(c, float(SITES["mast"][1]) + 1.0, PI * 0.5, 0.35)
	keep.append([Vector2(c.x, c.z), float(SITES["mast"][1]) + 4.0])
	_note("mast")


## An old coast-defence pillbox on the cliff top by the ridge road: a six-sided concrete drum under a thick slab,
## firing slits to seaward, a blast wall at its door. Sunk into the turf; solid.
func _bunker() -> void:
	var p := BUNKER
	if _road_gap(p) < 6.0 or d._inland(p) - d.coast_limit(p) > -2.5 or _kept(p):
		return
	var c := _g3(p)
	var foot := c - Vector3(0.0, 1.0, 0.0)
	Props.cyl(d, "dn_concrete", foot, 4.0, 3.3, 6, FAR, 4.0, 3.3, "")
	Props.cyl(d, "dn_concrete", foot + Vector3(0.0, 3.3, 0.0), 4.6, 0.5, 6, FAR, 4.0, 0.5, "dn_concrete", 0.12)
	for k in 6:
		var a := TAU * (float(k) + 0.5) / 6.0
		var out := Vector3(cos(a), 0.0, sin(a))
		if out.z > -0.2:                                # seaward (south) and the flanks
			_face("dn_dark", foot + out * (4.0 * cos(PI / 6.0) + 0.03) + Vector3(0.0, 2.55, 0.0), out, 1.7, 0.36, MID)
		else:
			_face("dn_rust", foot + out * (4.0 * cos(PI / 6.0) + 0.03) + Vector3(0.0, 1.95, 0.0), out, 0.9, 1.7, NEAR)
			Props.box(d, "dn_concrete", c + out * 6.0 + Vector3(0.0, 0.7, 0.0), Vector3(3.2, 2.2, 0.5), -a + PI / 2.0, MID, true, 4.0)
			break
	Props.cyl(d, "dn_concrete", foot + Vector3(1.2, 3.8, 0.6), 0.7, 0.5, 8, NEAR, 4.0, 0.5, "dn_rust")
	d.solid(foot + Vector3(0.0, 1.9, 0.0), Basis.IDENTITY, Vector3(6.6, 3.8, 6.6))
	keep.append([p, 8.0])
	_note("bunker")


## A small solar field: rows of tilted tables facing south, an inverter cabinet under a cold lamp, a wire fence.
func _solar() -> void:
	var r := SOLAR
	var z := r.position.y + 3.0
	while z < r.end.y - 1.0:
		var x := r.position.x + 2.6
		while x < r.end.x - 2.0:
			var p := Vector2(x, z)
			if not _kept(p) and _road_gap(p) > 12.0:
				var y: float = d.ground_y(x, z)
				var lo := y + 0.8
				var hi := y + 2.0
				Props.sheet(d, "dn_panel", Vector3(x - 2.2, lo, z + 1.3), Vector3(x + 2.2, lo, z + 1.3), Vector3(x + 2.2, hi, z - 1.3),
					Vector3(x - 2.2, hi, z - 1.3), MID, true, 1.1)
				for s: float in [-1.4, 1.4]:
					Props.post(d, "dn_steel", Vector3(x + s, y - 0.2, z), 0.06, 1.6, 4, NEAR)
				_note("solar_table")
			x += 4.8
		z += 5.2
	var inv := _g3(r.position + Vector2(-2.0, r.size.y / 2.0))
	Props.box(d, "dn_steel", inv + Vector3(0.0, 0.9, 0.0), Vector3(1.4, 2.0, 2.6), 0.0, MID, true, 2.0, "dn_dark")
	Props.box(d, "dn_lit", inv + Vector3(-0.72, 1.5, 0.0), Vector3(0.05, 0.12, 0.4), 0.0, MID)
	_yard_lamp(inv + Vector3(0.0, 0.0, 2.4), 5.0, Color(0.82, 0.92, 1.0), 0.8, "dn_lit")
	var g := r.grow(4.0)
	var corners := [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var n := ceili(a.distance_to(b) / 3.5)
		for k in n:
			if i == 3 and k == n / 2:
				continue                                # the gate, on the west side by the inverter
			var p0 := _g3(a.lerp(b, float(k) / float(n)))
			var p1 := _g3(a.lerp(b, float(k + 1) / float(n)))
			Props.post(d, "dn_steel", p0 - Vector3(0.0, 0.2, 0.0), 0.05, 2.0, 4, NEAR)
			for h: float in [0.4, 1.1, 1.75]:
				Props.beam(d, "dn_steel", p0 + Vector3(0.0, h, 0.0), p1 + Vector3(0.0, h, 0.0), 0.04, NEAR)
	keep.append([r.get_center(), 28.0])
	_note("solar_field")
