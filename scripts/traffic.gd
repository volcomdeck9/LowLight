extends Node3D
## Cars and lorries on the raised roads (roads.gd), as scenery that behaves: one network over every route it is
## given (4 Dec 2026, the junctions; the user: cars "just disappear and reappear" and the joins made no sense for
## the way they moved). Until then each road was its own loop of cars that vanished out of sight at its ends.
##
## Lanes come from roads.gd `lane_offsets`, each at its own distance from the centre line (absolute metres, so a
## lane that no longer fits where a deck narrows is left before it ends); two-way routes keep right, `one_way`
## routes run all their lanes along s. Cars follow the one ahead in their lane, brake for the player's vehicle,
## change lanes when the lane they are in ends or the turn they chose needs another lane, and are handed on:
## - END TO END: a lane that ends where another lane starts (same place, same heading) carries on into it: the
##   bridge into the arterial, a ramp's end onto one half of a highway (`join_half`), a highway's half onto a ramp.
## - DIVERGE: a one-way route that `diverge`s from a route in the network takes cars from the lane beside it; a car
##   decides EXIT_P of the time, DECIDE metres before, moves over to that lane and leaves.
## - MERGE: a one-way route that `merge`s into another hands its cars into the lane beside it where there is a gap,
##   else they wait at the end of the run.
## - DEAD ENDS (a ramp foot at a district street): a car runs on RUNOFF metres along the street, stops, and once
##   the camera cannot see it is put back on a lane that starts there, when that start is out of sight too. Nothing
##   appears or vanishes in view.
##
## Cheap on purpose: every vehicle is one instance of a MultiMesh (a body and a lamp mesh per kind), posed straight
## from the routes' sections. A few invisible boxes (BODIES) follow the vehicles nearest the player so the player's
## car has something solid to meet. One held up beside the player for WEDGE_TIME drives through without its box.

const Tex := preload("res://scripts/textures.gd")
const TrafficMesh := preload("res://scripts/traffic_mesh.gd")
const Roads := preload("res://scripts/roads.gd")

const PER_LANE_KM := 8.5           # vehicles per kilometre of each lane at the start
const BODIES := 8                  # collision boxes, reused on the vehicles nearest the player
const COLLIDE_RANGE := 60.0        # only vehicles this close to the player get a box
const LANE_SPEED := [Vector2(14.0, 19.0), Vector2(18.0, 24.0), Vector2(22.0, 29.0)]   # m/s: outer, middle, inner lane
const TRUCK_SPEED := Vector2(13.0, 17.0)
const TRUCK_SHARE := 0.2
const ACCEL := 3.0                 # m/s^2
const BRAKE := 14.0
const STOP_GAP := 4.0              # bumper to bumper at a standstill
const FOLLOW := 0.9                # speed allowed per metre of gap beyond STOP_GAP, over the leader's speed
const SEE := 80.0                  # how far ahead a vehicle notices the player's
const LANE_CLEAR := 2.4            # the player blocks a lane when its centre is this near the lane's
const PLAYER_HALF_LENGTH := 2.3
const WEDGE_TIME := 2.0            # s held still beside the player's vehicle before it gives up waiting
const ALONGSIDE := 1.0             # m: a bumper gap to the player under this is beside it, not queueing behind
const RELIGHT := 0.25              # seconds between refreshes of the lamps' light on the bodies
const SEED := 4151
const FIT := 1.1                   # a lane fits where its centre is this far inside the deck's edge
const LOOK := 160.0                # how far ahead a car looks for its lane ending
const DECIDE := 450.0              # how far before a diverge a car decides whether to take it
const EXIT_P := 0.45               # share of cars that take a diverge they pass
const LC_AHEAD := 12.0             # gaps a lane change needs in the new lane (metres, plus speed terms)
const LC_BEHIND := 9.0
const BLEND_TIME := 2.2            # s a car takes to drift from where it was to its new lane's line
const MATCH := 3.0                 # m: an end and a start this close (and heading the same way) join
const RUNOFF := 46.0               # metres a car runs on past a dead end before it stops
const RUN_GAP := 8.0               # stopped cars there queue this far apart
const UNSEEN := 360.0              # past this the camera does not see a car, frustum or not
const THINK := 0.4                 # seconds between a car's lane decisions
const MERGE_ROLL := 22.0           # metres along the run a car may still merge, at speed, before it has to stop
const SQUEEZE := 3.0               # s stopped waiting for a lane change before it pushes in

## Body colours: lit only by ambient and the lamps, so they are brighter than they look.
const PAINT := [
	Color(0.75, 0.16, 0.2), Color(0.2, 0.4, 0.75), Color(0.75, 0.75, 0.8), Color(0.25, 0.6, 0.55),
	Color(0.85, 0.55, 0.15), Color(0.45, 0.28, 0.7), Color(0.4, 0.4, 0.45),
]
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0.0, -500.0, 0.0))
const HEAD := Color(1.0, 0.95, 0.8)
const TAIL := Color(1.0, 0.1, 0.08)

## The vehicle kinds: length and width are the footprint; lamp_y and lamp_x place the lamps.
const KINDS := [
	{"length": 4.4, "width": 1.9, "height": 1.35, "lamp_y": 0.55, "lamp_x": 0.65},
	{"length": 10.1, "width": 2.5, "height": 3.0, "lamp_y": 0.8, "lamp_x": 0.9},
]

var w
var roads
var routes: Array = []             # the route dictionaries (roads.gd), in network order
var names: Array = []
var lane_off: Array = []           # per route: Array[float] of lane centres (metres right of the centre line)
var lane_dir: Array = []           # per route: PackedInt32Array, +1 along s, -1 against
var lane_rank: Array = []          # per route: PackedInt32Array, index into LANE_SPEED (0: the slow outer lane)
var fits: Array = []               # per route, per lane: PackedByteArray per section (1: the lane fits there)
var end_link: Array = []           # per route, per lane: [route, lane, s] where it carries on, or []
var divs: Array = []               # {p, lp, sp, r, lr, sr}: leave route p's lane lp at sp onto r's lane lr at sr
var mers: Array = []               # {r, lr, sr, p, lp, sp}: route r's lane lr at sr into p's lane lp at sp
var div_of: Array = []             # per route: Array of div indices that leave it
var mer_of: Array = []             # per route: the merge index of a route that merges, or -1
var rlen := PackedFloat32Array()   # per route: length, closed, section step (copies, for speed)
var rclosed := PackedByteArray()
var rstep := PackedFloat32Array()
var rpos: Array = []               # per route: its sections' positions, right vectors and tilt
var rright: Array = []
var rtilt: Array = []
var khalf := PackedFloat32Array([2.2, 5.05])   # half length per kind
var vdir := PackedInt32Array()     # per car: its lane's direction
var starts_free: Array = []        # [route, lane, Vector3]: lane starts nothing hands cars into (where recycled cars come back)
var dead_spawn := {}               # "route:lane" of a dead end -> Array of starts_free indices near it

# One entry per vehicle.
var count := 0
var kind := PackedInt32Array()
var slot := PackedInt32Array()     # its instance within its kind's MultiMesh
var vr := PackedInt32Array()       # route index
var vl := PackedInt32Array()       # lane index
var vs := PackedFloat32Array()     # distance along the route
var speed := PackedFloat32Array()
var cruise := PackedFloat32Array()
var temper := PackedFloat32Array() # 0..1: where in its lane's speed band it likes to be
var want := PackedInt32Array()     # lane it is moving toward, -1 none
var must := PackedFloat32Array()   # progress (s * dir) by which it has to be there (INF: no hurry)
var exit_div := PackedInt32Array() # the diverge it chose to take, -1 none
var last_div := PackedInt32Array() # the last diverge it decided about
var think := PackedFloat32Array()
var blend: Array[Vector3] = []     # world offset from its lane line, fading over BLEND_TIME
var blend_t := PackedFloat32Array()
var state := PackedInt32Array()    # 0 driving, 1 running off a dead end, 2 waiting out of sight to come back
var run := PackedFloat32Array()    # metres past the dead end
var run_at: Array[Transform3D] = []   # the dead end's pose
var held := PackedFloat32Array()   # seconds stopped beside the player's vehicle
var waiting := PackedFloat32Array()   # seconds stopped wanting a lane change
var passing := PackedByteArray()   # 1: wedged beside the player, so it ignores them (and is not solid) until clear
var home := PackedInt32Array()     # state 2: the starts_free index it will come back at

var buckets := {}                  # route * 16 + lane -> cars in that lane, by progress
var lead_of := PackedInt32Array()  # the next car ahead in the same lane (this tick's sort)
var pose_now: Array[Transform3D] = []

var bodies: Array[StaticBody3D] = []
var shapes: Array[BoxShape3D] = []
var body_kind: Array[int] = []
var multis: Array[MultiMesh] = []  # per kind
var lamp_multis: Array[MultiMesh] = []
var body_mats: Array[ShaderMaterial] = []
var relight := 0.0
var rng := RandomNumberGenerator.new()

# The player's vehicle as an obstacle, refreshed each physics tick.
var block_r := -1
var block_s := 0.0
var block_off := 0.0               # metres right of the centre line
var block_speed := 0.0             # along the route's s
var hints := PackedInt32Array()
var near_i := PackedInt32Array()
var near_d := PackedFloat32Array()
var stats := {"div": 0, "mer": 0, "end": 0, "lc": 0, "runoff": 0, "back": 0}


func setup(world, route_names) -> void:
	w = world
	roads = w.roads
	var list: Array = route_names if route_names is Array else [route_names]
	for n in list:
		var r: Dictionary = roads.route(n)
		if r.is_empty():
			continue
		routes.append(r)
		names.append(n)
		hints.append(0)
	rng.seed = SEED
	for r in routes:
		rlen.append(float(r["length"]))
		rclosed.append(1 if r["closed"] else 0)
		rstep.append(float(r["step"]))
		rpos.append(r["pos"])
		rright.append(r["right"])
		rtilt.append(r["tilt"])
	_lanes()
	_links()
	_populate()
	_build_instances()
	_build_bodies()
	if OS.get_environment("LOWLIGHT_TRAFFIC_STATS") != "":
		print("TRAFFIC: %d vehicles on %d routes, %d diverges, %d merges, %d free starts" % [count, routes.size(), divs.size(), mers.size(), starts_free.size()])
		for d in divs:
			print("  DIV %s lane %d at %.0f -> %s lane %d at %.0f" % [names[d["p"]], d["lp"], d["sp"], names[d["r"]], d["lr"], d["sr"]])
		for m in mers:
			print("  MER %s lane %d at %.0f -> %s lane %d at %.0f" % [names[m["r"]], m["lr"], m["sr"], names[m["p"]], m["lp"], m["sp"]])
		for ri in routes.size():
			for li in lane_off[ri].size():
				var e: Array = end_link[ri][li]
				if not e.is_empty():
					print("  END %s lane %d -> %s lane %d" % [names[ri], li, names[e[0]], e[1]])


# --- the network ----------------------------------------------------------------------

func _lanes() -> void:
	for ri in routes.size():
		var r: Dictionary = routes[ri]
		var spec: Dictionary = r["spec"]
		var offs: Array[float] = Roads.lane_offsets(spec)
		var dirs := PackedInt32Array()
		var one: bool = spec.get("one_way", false)
		for o in offs:
			dirs.append(1 if one or o > 0.0 else -1)
		# Rank: within each direction, the lane furthest to its right is the slow one; the innermost is always the
		# fastest band, however many lanes a direction has.
		var ranks := PackedInt32Array()
		ranks.resize(offs.size())
		for li in offs.size():
			var outer := 0
			var n := 0
			for lj in offs.size():
				if dirs[lj] != dirs[li]:
					continue
				n += 1
				if offs[lj] * dirs[li] > offs[li] * dirs[li]:
					outer += 1
			ranks[li] = clampi(outer + (LANE_SPEED.size() - n), 0, LANE_SPEED.size() - 1)
		var half: PackedFloat32Array = r["half"]
		var per: Array = []
		for li in offs.size():
			var f := PackedByteArray()
			f.resize(half.size())
			for k in half.size():
				f[k] = 1 if absf(offs[li]) + FIT <= half[k] else 0
			per.append(f)
		lane_off.append(offs)
		lane_dir.append(dirs)
		lane_rank.append(ranks)
		fits.append(per)
		div_of.append([])
		mer_of.append(-1)


func _links() -> void:
	# End to end: where each lane's travel ends, and where each starts.
	var ends: Array = []       # [ri, li, Vector3 pos, Vector3 heading]
	var begins: Array = []
	for ri in routes.size():
		var r: Dictionary = routes[ri]
		var per: Array = []
		for li in lane_off[ri].size():
			per.append([])
		end_link.append(per)
		if r["closed"]:
			continue
		var length: float = r["length"]
		for li in lane_off[ri].size():
			var d: int = lane_dir[ri][li]
			var e := _pose(ri, li, length if d > 0 else 0.0, d)
			var b := _pose(ri, li, 0.0 if d > 0 else length, d)
			ends.append([ri, li, e.origin, e.basis.z])
			begins.append([ri, li, b.origin, b.basis.z])
	var fed := {}
	for e in ends:
		var best := -1
		var best_d := MATCH
		for bi in begins.size():
			var b: Array = begins[bi]
			if b[0] == e[0]:
				continue
			var dd: float = (b[2] as Vector3).distance_to(e[2])
			if dd < best_d and (b[3] as Vector3).dot(e[3]) > 0.7:
				best = bi
				best_d = dd
		if best >= 0:
			var b: Array = begins[best]
			var d: int = lane_dir[b[0]][b[1]]
			end_link[e[0]][e[1]] = [b[0], b[1], 0.0 if d > 0 else float(routes[b[0]]["length"])]
			fed["%d:%d" % [b[0], b[1]]] = true
	# Diverges and merges between routes of the network.
	for ri in routes.size():
		var spec: Dictionary = routes[ri]["spec"]
		if not spec.get("one_way", false):
			continue
		var taper: float = spec.get("taper", 60.0)
		if spec.has("diverge") and names.has(spec["diverge"]):
			var pi: int = names.find(spec["diverge"])
			var d := _hand(ri, taper, pi)
			if not d.is_empty():
				divs.append({"p": pi, "lp": d[1], "sp": d[2], "r": ri, "lr": d[0], "sr": taper})
				div_of[pi].append(divs.size() - 1)
				fed["%d:%d" % [ri, d[0]]] = true
		if spec.has("merge") and names.has(spec["merge"]):
			var pi: int = names.find(spec["merge"])
			var sr: float = float(routes[ri].get("top_s", float(routes[ri]["length"]) - taper)) + 4.0
			var m := _hand(ri, sr, pi)
			if not m.is_empty():
				mers.append({"r": ri, "lr": m[0], "sr": sr, "p": pi, "lp": m[1], "sp": m[2]})
				mer_of[ri] = mers.size() - 1
	# Lane starts nothing feeds: where cars sent off a dead end come back. (A one-way ramp's other lanes are fed by
	# lane changes from the one its cars arrive in.)
	for b in begins:
		var key := "%d:%d" % [b[0], b[1]]
		if fed.has(key):
			continue
		var spec: Dictionary = routes[b[0]]["spec"]
		if spec.get("one_way", false):
			continue
		var d: int = lane_dir[b[0]][b[1]]
		var s0 := 0.0 if d > 0 else float(routes[b[0]]["length"])
		if not _fits_at(b[0], b[1], s0):
			continue
		starts_free.append([b[0], b[1], b[2]])
	for e in ends:
		if not (end_link[e[0]][e[1]] as Array).is_empty():
			continue
		var near: Array = []
		for fi in starts_free.size():
			if (starts_free[fi][2] as Vector3).distance_to(e[2]) < 40.0:
				near.append(fi)
		if near.is_empty():
			for fi in starts_free.size():
				near.append(fi)
		dead_spawn["%d:%d" % [e[0], e[1]]] = near


## Where route ri (one-way) at sr meets route pi: [ri's lane nearest pi, pi's lane beside it, pi's s there], or [].
func _hand(ri: int, sr: float, pi: int) -> Array:
	var p: Dictionary = routes[pi]
	var mid := _pose(ri, 0, sr, 1).origin
	var k: int = roads.nearest_section(p, mid, 0)
	var at: Vector3 = (p["pos"] as PackedVector3Array)[k]
	var best_l := -1
	var best_d := INF
	for li in lane_off[ri].size():
		var dd := _pose(ri, li, sr, 1).origin.distance_to(at)
		if dd < best_d:
			best_d = dd
			best_l = li
	var from := _pose(ri, best_l, sr, 1)
	var sp := float((p["s"] as PackedFloat32Array)[k])
	var lp := -1
	best_d = INF
	for lj in lane_off[pi].size():
		var d: int = lane_dir[pi][lj]
		var q := _pose(pi, lj, sp, d)
		if q.basis.z.dot(from.basis.z) < 0.5:
			continue
		var dd := q.origin.distance_to(from.origin)
		if dd < best_d:
			best_d = dd
			lp = lj
	if lp < 0:
		return []
	return [best_l, lp, sp]


func _fits_at(ri: int, li: int, s: float) -> bool:
	var f: PackedByteArray = fits[ri][li]
	var k := clampi(int(round(s / float(routes[ri]["step"]))), 0, f.size() - 1)
	return f[k] == 1


## Lane li of route ri at distance s, facing the way `d` (+1 along s): absolute offset, banked with the deck.
func _pose(ri: int, li: int, s: float, d: int) -> Transform3D:
	var pos: PackedVector3Array = rpos[ri]
	var right: PackedVector3Array = rright[ri]
	var tilt: PackedFloat32Array = rtilt[ri]
	var n := pos.size()
	var u: float = s / rstep[ri]
	var k: int
	var nk: int
	var f: float
	if rclosed[ri] == 1:
		k = posmod(floori(u), n)
		nk = (k + 1) % n
		f = u - floorf(u)
	else:
		k = clampi(floori(u), 0, n - 2)
		nk = k + 1
		f = clampf(u - float(k), 0.0, 1.0)
	var rt := right[k].lerp(right[nk], f).normalized()
	var slope := lerpf(tilt[k], tilt[nk], f)
	var off: float = lane_off[ri][li]
	var tangent := (pos[nk] - pos[k]).normalized()
	var surface := Vector3(rt.x, -slope, rt.z).normalized()
	var up := surface.cross(tangent).normalized()
	var nose := tangent if d > 0 else -tangent
	return Transform3D(Basis(up.cross(nose), up, nose), pos[k].lerp(pos[nk], f) + rt * off + Vector3(0.0, -off * slope, 0.0))


# --- the vehicles -----------------------------------------------------------------------

func _populate() -> void:
	var spots: Array = []      # [ri, li, s]
	for ri in routes.size():
		var r: Dictionary = routes[ri]
		var length: float = r["length"]
		for li in lane_off[ri].size():
			var n := maxi(1, roundi(PER_LANE_KM * length / 1000.0))
			var spacing := length / float(n)
			for m in n:
				var s := (float(m) + rng.randf_range(0.1, 0.9)) * spacing
				if _fits_at(ri, li, s):
					spots.append([ri, li, s])
	count = spots.size()
	for arr in [kind, slot, vr, vl, want, exit_div, last_div, state, home, lead_of, vdir]:
		arr.resize(count)
	for arr in [vs, speed, cruise, temper, must, think, blend_t, run, held, waiting]:
		arr.resize(count)
	passing.resize(count)
	blend.resize(count)
	run_at.resize(count)
	pose_now.resize(count)
	var kind_counts := [0, 0]
	for i in count:
		var sp: Array = spots[i]
		vr[i] = sp[0]
		vl[i] = sp[1]
		vs[i] = sp[2]
		vdir[i] = lane_dir[vr[i]][vl[i]]
		var truck: bool = rng.randf() < TRUCK_SHARE and lane_rank[vr[i]][vl[i]] == 0
		kind[i] = 1 if truck else 0
		slot[i] = kind_counts[kind[i]]
		kind_counts[kind[i]] += 1
		temper[i] = rng.randf()
		_set_cruise(i)
		speed[i] = cruise[i]
		want[i] = -1
		must[i] = INF
		exit_div[i] = -1
		last_div[i] = -1
		think[i] = rng.randf() * THINK
		blend[i] = Vector3.ZERO
		home[i] = -1
	multis_counts = kind_counts


var multis_counts := [0, 0]


func _set_cruise(i: int) -> void:
	if kind[i] == 1:
		cruise[i] = lerpf(TRUCK_SPEED.x, TRUCK_SPEED.y, temper[i])
		return
	var band: Vector2 = LANE_SPEED[lane_rank[vr[i]][vl[i]]]
	cruise[i] = lerpf(band.x, band.y, temper[i])


func _build_instances() -> void:
	var flat := Tex.noise(rng, Color.WHITE, 0.0)
	var colours: Array[Color] = []
	for i in count:
		colours.append(PAINT[rng.randi() % PAINT.size()])
	var bounds := AABB((routes[0]["pos"] as PackedVector3Array)[0], Vector3.ZERO)
	for r in routes:
		for p in r["pos"]:
			bounds = bounds.expand(p)
	bounds = bounds.grow(80.0)
	for k in KINDS.size():
		var spec: Dictionary = KINDS[k]
		var n: int = multis_counts[k]
		var body := _multi(_body_mesh(spec), n)
		var lamps := _multi(_lamp_mesh(spec), n)
		multis.append(body)
		lamp_multis.append(lamps)
		var mat := _material(flat, 0.0)
		body_mats.append(mat)
		_instance(body, mat, bounds)
		_instance(lamps, _material(flat, 1.0), bounds)
		for m in n:
			lamps.set_instance_color(m, Color.WHITE)
	for i in count:
		multis[kind[i]].set_instance_color(slot[i], colours[i])


func _multi(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _instance(mm: MultiMesh, mat: ShaderMaterial, bounds: AABB) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.custom_aabb = bounds
	add_child(node)


func _material(tex: Texture2D, emission: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = w.SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("fog_color", w.FOG)
	return m


## One mesh from coloured boxes, cut about every 2 m along its length for vertex lighting.
func _mesh_from(boxes: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for b in boxes:
		var box := BoxMesh.new()
		box.size = b[1]
		box.subdivide_depth = maxi(0, ceili(box.size.z / 2.2) - 1)
		var a := box.get_mesh_arrays()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var base := verts.size()
		for q in v.size():
			verts.append(v[q] + b[0])
			normals.append(nm[q])
			uvs.append(uv[q])
			colours.append(b[2])
		for q in ix:
			indices.append(base + q)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The shaped body (traffic_mesh.gd, about 350 triangles a car and 550 a lorry).
func _body_mesh(spec: Dictionary) -> ArrayMesh:
	var b = TrafficMesh.new()
	if float(spec["length"]) > 6.0:
		return b.lorry(spec["length"], spec["width"], spec["height"])
	return b.car(spec["length"], spec["width"], spec["height"])


## Two white lamps at the front, two red at the back, standing just clear of the body.
func _lamp_mesh(spec: Dictionary) -> ArrayMesh:
	var half: float = float(spec["length"]) / 2.0 + 0.04
	var size := Vector3(0.55, 0.22, 0.1)
	var boxes := []
	for x in [-1.0, 1.0]:
		var at: float = x * float(spec["width"]) * float(spec["lamp_x"]) * 0.5
		boxes.append([Vector3(at, spec["lamp_y"], half), size, HEAD])
		boxes.append([Vector3(at, spec["lamp_y"], -half), size, TAIL])
	return _mesh_from(boxes)


func _build_bodies() -> void:
	for b in BODIES:
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
		body.position = Vector3(0.0, -500.0, 0.0)
		bodies.append(body)
		shapes.append(shape)
		body_kind.append(-1)
	near_i.resize(BODIES)
	near_d.resize(BODIES)


# --- simulation ---------------------------------------------------------------------

var prof_us := 0
var prof_n := 0


func _physics_process(delta: float) -> void:
	if Game.paused or w.player == null:
		return
	var t0 := Time.get_ticks_usec()
	_tick(delta)
	prof_us += Time.get_ticks_usec() - t0
	prof_n += 1


func _tick(delta: float) -> void:
	var focus := _watch_player()
	_sort()
	for i in count:
		match state[i]:
			0:
				_drive(i, delta)
			1:
				_run_off(i, delta)
			2:
				_come_back(i)
		if blend_t[i] > 0.0:
			blend_t[i] = maxf(blend_t[i] - delta, 0.0)
	_place_bodies(focus)


func _progress(i: int) -> float:
	return vs[i] * vdir[i]


func _sort() -> void:
	buckets.clear()
	for i in count:
		if state[i] != 0:
			continue
		var key := vr[i] * 16 + vl[i]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(i)
	for key in buckets:
		var arr: Array = buckets[key]
		var keyed: Array[Vector2] = []
		for j in arr:
			keyed.append(Vector2(_progress(j), j))
		keyed.sort()
		for m in arr.size():
			arr[m] = int(keyed[m].y)
		var closed: bool = routes[key / 16]["closed"]
		for m in arr.size():
			var nxt: int = m + 1
			if nxt >= arr.size():
				lead_of[arr[m]] = arr[0] if closed else -1
			else:
				lead_of[arr[m]] = arr[nxt]


## Gap (bumper to bumper) to the car ahead of car i and its speed: (gap, speed), INF if none within reach. The car
## ahead is the next in its lane's bucket; the last car of an open route looks on into the lane it carries on into.
func _ahead(i: int) -> Vector2:
	var ri := vr[i]
	var li := vl[i]
	var length: float = rlen[ri]
	var half_len: float = khalf[kind[i]]
	var j := lead_of[i]
	if j >= 0 and j != i and state[j] == 0 and vr[j] == ri and vl[j] == li:
		var gap := (vs[j] - vs[i]) * vdir[i]
		if rclosed[ri] == 1:
			gap = fposmod(gap, length)
		return Vector2(gap - half_len - khalf[kind[j]], speed[j])
	if rclosed[ri] == 1:
		return Vector2(INF, 0.0)
	var e: Array = end_link[ri][li]
	if e.is_empty():
		return Vector2(INF, 0.0)
	var to_end := (length - vs[i]) if vdir[i] > 0 else vs[i]
	if to_end > 120.0:
		return Vector2(INF, 0.0)
	var arr: Array = buckets.get(int(e[0]) * 16 + int(e[1]), [])
	if arr.is_empty():
		return Vector2(INF, 0.0)
	var k: int = arr[0]
	var from_start: float = (vs[k] - float(e[2])) * vdir[k]
	return Vector2(to_end + from_start - half_len - khalf[kind[k]], speed[k])


## Finds where the player's vehicle is on the network, and whether it is in the way.
func _watch_player() -> Vector3:
	var vehicle = w.player.vehicle
	var p: Vector3 = w.player.global_position if vehicle == null else vehicle.global_position
	block_r = -1
	if vehicle == null:
		return p
	for c in routes.size():
		var r: Dictionary = routes[c]
		var pos: PackedVector3Array = r["pos"]
		if pos[0].distance_to(p) > float(r["length"]) + 60.0 and pos[pos.size() - 1].distance_to(p) > float(r["length"]) + 60.0:
			continue
		var right: PackedVector3Array = r["right"]
		hints[c] = roads.nearest_section(r, p, hints[c])
		var k := hints[c]
		var off := p - pos[k]
		var across := off.x * right[k].x + off.z * right[k].z
		var along := off.x * right[k].z - off.z * right[k].x
		var half: float = (r["half"] as PackedFloat32Array)[k]
		var deck: float = pos[k].y - across * (r["tilt"] as PackedFloat32Array)[k]
		if absf(across) > half + 2.0 or absf(p.y - deck) > 3.0:
			continue
		block_r = c
		block_s = float((r["s"] as PackedFloat32Array)[k]) + along
		block_off = across
		var v: Vector3 = vehicle.velocity
		block_speed = v.x * right[k].z - v.z * right[k].x
		return p
	return p


## One vehicle for one tick: decide, pace, move, hand on.
func _drive(i: int, delta: float) -> void:
	var ri := vr[i]
	var li := vl[i]
	var d: int = vdir[i]
	var closed := rclosed[ri] == 1
	var length: float = rlen[ri]
	var half_len: float = khalf[kind[i]]
	think[i] -= delta
	if think[i] <= 0.0:
		think[i] = THINK
		_decide(i)
	var p := _progress(i)
	var lead := _ahead(i)
	var allowed := cruise[i]
	if lead.x < INF:
		allowed = minf(allowed, lead.y + (lead.x - STOP_GAP) * FOLLOW)
	# The player's vehicle.
	var beside := false
	var blocked := false
	if block_r == ri and absf(block_off - float(lane_off[ri][li])) < LANE_CLEAR:
		var ahead := (block_s - vs[i]) * d
		if closed:
			ahead = fposmod(ahead + 0.5 * length, length) - 0.5 * length
		var gap_p := absf(ahead) - half_len - PLAYER_HALF_LENGTH
		beside = gap_p < ALONGSIDE
		blocked = ahead > 0.0 and ahead < SEE
		if blocked and passing[i] == 0:
			allowed = minf(allowed, block_speed * d + (gap_p - STOP_GAP) * FOLLOW)
	_unwedge(i, beside, blocked, delta)
	# A lane it must leave, or the end of a merge with no gap yet: slow to a stop short of it.
	if must[i] < INF and want[i] >= 0 and want[i] != li:
		allowed = minf(allowed, maxf(must[i] - p - 6.0, 0.0) * FOLLOW + 2.0)
	var m: int = mer_of[ri]
	var hold_merge := false
	if m >= 0:
		var mer: Dictionary = mers[m]
		var to_m: float = float(mer["sr"]) - vs[i]
		if li == int(mer["lr"]) and to_m < 45.0 and to_m > -MERGE_ROLL and not _merge_clear(mer, speed[i]):
			allowed = minf(allowed, maxf(to_m + MERGE_ROLL - 3.0, 0.0) * FOLLOW)
			hold_merge = true
	var target := clampf(allowed, 0.0, cruise[i])
	speed[i] += clampf(target - speed[i], -BRAKE * delta, ACCEL * delta)
	if lead.x < 1.5 and speed[i] > lead.y:
		speed[i] = lead.y
	speed[i] = maxf(speed[i], 0.0)
	var old_s := vs[i]
	vs[i] += d * speed[i] * delta
	if closed:
		vs[i] = fposmod(vs[i], length)
	# Lane change, when it wants one and the new lane has room (or, held up waiting for one for SQUEEZE s, anyway).
	if want[i] >= 0 and want[i] != li:
		if speed[i] < 0.5:
			waiting[i] += delta
		_try_change(i, waiting[i] > SQUEEZE)
		li = vl[i]
	# Diverge it chose.
	if exit_div[i] >= 0:
		var dv: Dictionary = divs[exit_div[i]]
		if int(dv["p"]) == ri and int(dv["lp"]) == li and _crossed(routes[ri], old_s, vs[i], float(dv["sp"]), d):
			_hand_to(i, int(dv["r"]), int(dv["lr"]), float(dv["sr"]))
			exit_div[i] = -1
			stats["div"] += 1
			return
	# Merge.
	if m >= 0:
		var mer: Dictionary = mers[m]
		if vs[i] >= float(mer["sr"]):
			if li == int(mer["lr"]) and _merge_clear(mer, speed[i]):
				var dp: int = lane_dir[int(mer["p"])][int(mer["lp"])]
				_hand_to(i, int(mer["p"]), int(mer["lp"]), float(mer["sp"]) + dp * (vs[i] - float(mer["sr"])))
				stats["mer"] += 1
				return
			if vs[i] > float(mer["sr"]) + MERGE_ROLL:
				vs[i] = float(mer["sr"]) + MERGE_ROLL
				speed[i] = 0.0
	# The end of the lane.
	if not closed and (vs[i] >= length or vs[i] <= 0.0):
		var over := (vs[i] - length) if d > 0 else -vs[i]
		var e: Array = end_link[ri][li]
		if e.is_empty():
			state[i] = 1
			run[i] = maxf(over, 0.0)
			run_at[i] = _pose(ri, li, length if d > 0 else 0.0, d)
			stats["runoff"] += 1
			return
		var d2: int = lane_dir[e[0]][e[1]]
		_hand_to(i, int(e[0]), int(e[1]), float(e[2]) + d2 * maxf(over, 0.0), false)
		stats["end"] += 1


func _crossed(r: Dictionary, a: float, b: float, at: float, d: int) -> bool:
	if r["closed"]:
		var length: float = r["length"]
		var da := fposmod((at - a) * d, length)
		var db := fposmod((at - b) * d, length)
		return da < length * 0.5 and (db > length * 0.5 or db == 0.0)
	return (a - at) * d < 0.0 and (b - at) * d >= 0.0


## Moves car i onto another lane (and route), keeping where it was on screen as a fading offset.
func _hand_to(i: int, ri: int, li: int, s: float, smooth := true) -> void:
	var was := _world_pose(i).origin
	vr[i] = ri
	vl[i] = li
	vdir[i] = lane_dir[ri][li]
	vs[i] = s
	want[i] = -1
	must[i] = INF
	waiting[i] = 0.0
	think[i] = 0.0
	_set_cruise(i)
	if smooth:
		var now := _pose(ri, li, s, lane_dir[ri][li]).origin
		blend[i] = was - now
		blend_t[i] = BLEND_TIME
	# The lane it is in starts a new bucket next tick; that is soon enough for following.


## Room to merge into the lane beside at the hand-over point for a car doing `v`: a gap ahead and behind that grows
## with how much faster the car behind (or slower the car ahead) is going.
func _merge_clear(mer: Dictionary, v := 0.0) -> bool:
	var pi: int = mer["p"]
	var lp: int = mer["lp"]
	var d: int = lane_dir[pi][lp]
	var sp: float = mer["sp"]
	var length: float = routes[pi]["length"]
	for j in buckets.get(pi * 16 + lp, []):
		var rel := (vs[j] - sp) * d
		if routes[pi]["closed"]:
			rel = fposmod(rel + length * 0.5, length) - length * 0.5
		var room: float = absf(rel) - 2.2 - float(KINDS[kind[j]]["length"]) * 0.5
		if rel >= 0.0 and room < 6.0 + maxf(v - speed[j], 0.0) * 1.0:
			return false
		if rel < 0.0 and room < 6.0 + maxf(speed[j] - v, 0.0) * 1.6:
			return false
	return true


func _try_change(i: int, force := false) -> void:
	var ri := vr[i]
	var li := vl[i]
	var d: int = lane_dir[ri][li]
	var step := 1 if want[i] > li else -1
	var lj := li + step
	if lj < 0 or lj >= lane_off[ri].size() or lane_dir[ri][lj] != d:
		want[i] = -1
		return
	if not _fits_at(ri, lj, vs[i]) and not force:
		return
	var p := _progress(i)
	var half_len: float = KINDS[kind[i]]["length"] * 0.5
	var length: float = routes[ri]["length"]
	for j in buckets.get(ri * 16 + lj, []):
		var rel := _progress(j) - p
		if routes[ri]["closed"]:
			rel = fposmod(rel + length * 0.5, length) - length * 0.5
		var other: float = KINDS[kind[j]]["length"] * 0.5
		if force:
			if absf(rel) < other + half_len + 1.0:
				return
			continue
		if rel > 0.0 and rel - other - half_len < LC_AHEAD + speed[i] * 0.4:
			return
		if rel <= 0.0 and -rel - other - half_len < LC_BEHIND + speed[j] * 0.5:
			return
	var was := _world_pose(i).origin
	vl[i] = lj
	waiting[i] = 0.0
	_set_cruise(i)
	var now := _pose(ri, lj, vs[i], d).origin
	blend[i] = was - now
	blend_t[i] = BLEND_TIME
	stats["lc"] += 1
	if want[i] == lj:
		want[i] = -1
		must[i] = INF
	# Keep the bucket honest for this tick's later cars.
	buckets.get(ri * 16 + li, []).erase(i)
	if not buckets.has(ri * 16 + lj):
		buckets[ri * 16 + lj] = []
	buckets[ri * 16 + lj].append(i)


## A car's lane plan: leave a lane that ends ahead, get over for the diverge it chose (deciding about the next one
## first), get over for the merge at the end of a ramp, or drift toward the lane its temper likes.
func _decide(i: int) -> void:
	var ri := vr[i]
	var li := vl[i]
	var d: int = lane_dir[ri][li]
	var r: Dictionary = routes[ri]
	var length: float = r["length"]
	var p := _progress(i)
	# A diverge ahead it has not decided about.
	for di in div_of[ri]:
		var dv: Dictionary = divs[di]
		if lane_dir[ri][int(dv["lp"])] != d or last_div[i] == di:
			continue
		var to := (float(dv["sp"]) - vs[i]) * d
		if r["closed"]:
			to = fposmod(to, length)
		if to > 60.0 and to < DECIDE:
			last_div[i] = di
			if exit_div[i] < 0 and rng.randf() < EXIT_P:
				exit_div[i] = di
	if exit_div[i] >= 0:
		var dv: Dictionary = divs[exit_div[i]]
		var to := (float(dv["sp"]) - vs[i]) * d
		if r["closed"]:
			to = fposmod(to, length)
		if int(dv["p"]) != ri or to < 0.0 or to > DECIDE + 50.0:
			exit_div[i] = -1
		else:
			want[i] = int(dv["lp"])
			must[i] = p + to - 10.0
			if want[i] == li:
				want[i] = -1
				must[i] = INF
			return
	# The merge at the end of this ramp.
	var m: int = mer_of[ri]
	if m >= 0:
		var mer: Dictionary = mers[m]
		want[i] = -1 if li == int(mer["lr"]) else int(mer["lr"])
		must[i] = INF if li == int(mer["lr"]) else float(mer["sr"]) - 30.0
		return
	# The lane ending ahead (the deck narrowing, or no lane to carry on into).
	if not r["closed"]:
		var f: PackedByteArray = fits[ri][li]
		var step: float = r["step"]
		var k0 := int(vs[i] / step)
		var reach := int(LOOK / step)
		for m2 in reach:
			var k := k0 + m2 * d
			if k < 0 or k >= f.size():
				break
			if f[k] == 0:
				var best := -1
				for lj in lane_off[ri].size():
					if lane_dir[ri][lj] == d and (fits[ri][lj] as PackedByteArray)[k] == 1:
						if best < 0 or absi(lj - li) < absi(best - li):
							best = lj
				if best >= 0:
					want[i] = best
					must[i] = float(k) * step * d - 4.0
					return
				break
		# Carrying on into a lane that does not fit at its start.
		var to_end := (length - vs[i]) if d > 0 else vs[i]
		var e: Array = end_link[ri][li]
		if to_end < LOOK and not e.is_empty() and not _fits_at(e[0], e[1], float(e[2])):
			for lj in lane_off[ri].size():
				var e2: Array = end_link[ri][lj]
				if lane_dir[ri][lj] == d and not e2.is_empty() and _fits_at(e2[0], e2[1], float(e2[2])):
					if want[i] < 0 or absi(lj - li) < absi(want[i] - li):
						want[i] = lj
						must[i] = p + to_end - 6.0
			if want[i] >= 0:
				return
	# Its own liking: lorries keep to the slow lane; cars drift toward the lane of their temper, now and then.
	if want[i] < 0 and rng.randf() < 0.15:
		var like := 0 if kind[i] == 1 else clampi(int(temper[i] * 3.0), 0, 2)
		var best := -1
		var best_gap := 99
		for lj in lane_off[ri].size():
			if lane_dir[ri][lj] != d or not _fits_at(ri, lj, vs[i]):
				continue
			var g := absi(int(lane_rank[ri][lj]) - like)
			if g < best_gap:
				best_gap = g
				best = lj
		if best >= 0 and best != li:
			want[i] = best
			must[i] = INF


## A car off a dead end: runs on along the street and stops in the queue; once out of sight it waits to come back.
func _run_off(i: int, delta: float) -> void:
	var ahead_stop := RUNOFF
	for j in count:
		if j != i and state[j] == 1 and run_at[j].origin.distance_to(run_at[i].origin) < 1.0 and run[j] > run[i]:
			ahead_stop = minf(ahead_stop, run[j] - RUN_GAP)
	var room := maxf(ahead_stop - run[i], 0.0)
	var target := minf(cruise[i], room * 0.8)
	speed[i] += clampf(target - speed[i], -BRAKE * delta, ACCEL * delta)
	speed[i] = maxf(speed[i], 0.0)
	run[i] = minf(run[i] + speed[i] * delta, maxf(ahead_stop, run[i]))
	if not _seen(_world_pose(i).origin):
		var key := "%d:%d" % [vr[i], vl[i]]
		var near: Array = dead_spawn.get(key, [])
		if near.is_empty():
			return
		state[i] = 2
		home[i] = int(near[rng.randi() % near.size()])


## Waiting out of sight: comes back at the start of its lane once that start is out of sight and clear.
func _come_back(i: int) -> void:
	if home[i] < 0 or rng.randf() > 0.1:
		return
	var st: Array = starts_free[home[i]]
	var ri: int = st[0]
	var li: int = st[1]
	var at: Vector3 = st[2]
	if _seen(at):
		return
	var d: int = lane_dir[ri][li]
	var s0 := 0.0 if d > 0 else float(routes[ri]["length"])
	for j in buckets.get(ri * 16 + li, []):
		if absf(vs[j] - s0) < 30.0:
			return
	vr[i] = ri
	vl[i] = li
	vdir[i] = lane_dir[ri][li]
	vs[i] = s0
	state[i] = 0
	run[i] = 0.0
	want[i] = -1
	must[i] = INF
	exit_div[i] = -1
	blend_t[i] = 0.0
	_set_cruise(i)
	speed[i] = cruise[i] * 0.7
	stats["back"] += 1


func _seen(p: Vector3) -> bool:
	var cam: Camera3D = (get_tree().get_meta("city_eye") if get_tree().has_meta("city_eye") else get_viewport().get_camera_3d()) if is_inside_tree() else null   # a home's city view (housing/window_view.gd)
	if cam == null:
		return false
	if p.distance_to(cam.global_position) > UNSEEN:
		return false
	return cam.is_position_in_frustum(p)


## A vehicle the player has pulled up beside (or into the side of) would wait for them for ever: after WEDGE_TIME
## stopped there, held up by them (`blocked`), it drives on through them without its collision box until clear.
func _unwedge(i: int, beside: bool, blocked: bool, delta: float) -> void:
	if not beside:
		held[i] = 0.0
		passing[i] = 0
		return
	held[i] = held[i] + delta if blocked and speed[i] < 0.5 else 0.0
	if held[i] > WEDGE_TIME:
		passing[i] = 1


## Where car i is drawn at distance s (default: where it is), with its blend.
func _world_pose(i: int, at := NAN) -> Transform3D:
	if state[i] == 2:
		return HIDDEN
	if state[i] == 1:
		var t: Transform3D = run_at[i]
		t.origin += t.basis.z * run[i]
		if blend_t[i] > 0.0:
			var f := blend_t[i] / BLEND_TIME
			t.origin += blend[i] * (f * f * (3.0 - 2.0 * f))
		return t
	var s := vs[i] if is_nan(at) else at
	var t := _pose(vr[i], vl[i], s, lane_dir[vr[i]][vl[i]])
	if blend_t[i] > 0.0:
		var f := blend_t[i] / BLEND_TIME
		t.origin += blend[i] * (f * f * (3.0 - 2.0 * f))
	return t


## Moves the collision boxes onto the vehicles nearest the player (within COLLIDE_RANGE).
func _place_bodies(focus: Vector3) -> void:
	var found := 0
	for i in count:
		if passing[i] == 1 or state[i] == 2:
			continue
		if state[i] == 0:
			var r: Dictionary = routes[vr[i]]
			var pos: PackedVector3Array = r["pos"]
			var k := clampi(int(vs[i] / float(r["step"])), 0, pos.size() - 1)
			if pos[k].distance_squared_to(focus) > (COLLIDE_RANGE + 20.0) * (COLLIDE_RANGE + 20.0):
				continue
		var pose := _world_pose(i)
		pose_now[i] = pose
		var dd := pose.origin.distance_squared_to(focus)
		if dd > COLLIDE_RANGE * COLLIDE_RANGE:
			continue
		if found < BODIES:
			near_i[found] = i
			near_d[found] = dd
			found += 1
			continue
		var worst := 0
		for q in BODIES:
			if near_d[q] > near_d[worst]:
				worst = q
		if dd < near_d[worst]:
			near_i[worst] = i
			near_d[worst] = dd
	for b in BODIES:
		if b >= found:
			if body_kind[b] != -1:
				body_kind[b] = -1
				bodies[b].global_position = Vector3(0.0, -500.0, 0.0)
			continue
		var i := near_i[b]
		var spec: Dictionary = KINDS[kind[i]]
		if body_kind[b] != kind[i]:
			body_kind[b] = kind[i]
			shapes[b].size = Vector3(spec["width"], spec["height"], spec["length"])
		var pose: Transform3D = pose_now[i]
		pose.origin += pose.basis.y * (float(spec["height"]) / 2.0 + 0.1)
		bodies[b].global_transform = pose


# --- drawing ------------------------------------------------------------------------

func _process(delta: float) -> void:
	# Physics runs at a fixed rate, drawing may not: carry each vehicle on a little by the time since the last tick
	# so its motion stays smooth.
	var t0 := Time.get_ticks_usec()
	var ahead := Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)
	for i in count:
		var pose: Transform3D
		if state[i] == 0:
			var d: int = lane_dir[vr[i]][vl[i]]
			pose = _world_pose(i, vs[i] + d * speed[i] * ahead)
		else:
			pose = _world_pose(i)
		multis[kind[i]].set_instance_transform(slot[i], pose)
		lamp_multis[kind[i]].set_instance_transform(slot[i], pose)
	prof_us += Time.get_ticks_usec() - t0
	relight -= delta
	if relight <= 0.0 and w.player != null:
		relight = RELIGHT
		var vehicle = w.player.vehicle
		var at: Vector3 = w.player.global_position if vehicle == null else vehicle.global_position
		w.island._light_materials(body_mats, at, 45.0, 48)
