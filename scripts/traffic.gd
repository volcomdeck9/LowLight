extends Node3D
## Cars and lorries on one raised road (roads.gd), as scenery that behaves: they stay in
## their lanes, hold their own pace, queue behind slower ones and brake for the player's
## vehicle. To put traffic on another route, add `Traffic.new()` with
## `setup(world, "route name")` in world.gd; the route needs `lanes` in its table.
##
## Cheap on purpose. Every vehicle is one instance of a MultiMesh (a body mesh and a
## lamp mesh per kind), placed straight from the route's sections each frame; there is
## no body per vehicle. Instead a few invisible boxes (BODIES) are moved each physics
## tick onto the vehicles nearest the player, so the player's car has something solid
## to meet. The player's own vehicle is treated like any other vehicle in the lane
## ahead, so traffic slows for it instead of running it over.

const Tex := preload("res://scripts/textures.gd")

const PER_KM := 38.0               # vehicles per kilometre of route, all lanes together
const BODIES := 8                  # collision boxes, reused on the vehicles nearest the player
const COLLIDE_RANGE := 60.0        # only vehicles this close to the player get a box
const LANE_SPEED := [Vector2(14.0, 19.0), Vector2(17.0, 24.0)]   # m/s: outer lane, inner lane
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

## Body colours: lit only by ambient and the lamps, so they are brighter than they look.
const PAINT := [
	Color(0.75, 0.16, 0.2), Color(0.2, 0.4, 0.75), Color(0.75, 0.75, 0.8), Color(0.25, 0.6, 0.55),
	Color(0.85, 0.55, 0.15), Color(0.45, 0.28, 0.7), Color(0.4, 0.4, 0.45),
]
const HEAD := Color(1.0, 0.95, 0.8)
const TAIL := Color(1.0, 0.1, 0.08)

## The vehicle kinds. parts: [centre, size, shade] boxes of the body (origin on the road,
## nose +Z); length and width are the footprint; lamp_y and lamp_x place the lamps.
const KINDS := [
	{
		"length": 4.4, "width": 1.9, "height": 1.35, "lamp_y": 0.55, "lamp_x": 0.65,
		"parts": [
			[Vector3(0.0, 0.5, 0.0), Vector3(1.9, 0.65, 4.4), Color(1, 1, 1)],
			[Vector3(0.0, 1.05, -0.3), Vector3(1.6, 0.5, 2.3), Color(0.45, 0.5, 0.6)],
		],
	},
	{
		"length": 10.1, "width": 2.5, "height": 3.0, "lamp_y": 0.8, "lamp_x": 0.9,
		"parts": [
			[Vector3(0.0, 1.35, 3.85), Vector3(2.4, 2.0, 2.4), Color(0.8, 0.8, 0.85)],
			[Vector3(0.0, 1.7, -1.3), Vector3(2.5, 2.7, 7.6), Color(1, 1, 1)],
		],
	},
]

var w
var roads: Node3D
var route: Dictionary
var total := 0.0                   # route length: the wrap-around for distances
var lanes: Array[float] = []       # across-fraction of each lane's centre, -1 (left edge) to 1

# One entry per vehicle.
var count := 0
var kind_counts_by: Array[int] = []   # vehicles of each kind
var kind := PackedInt32Array()
var slot := PackedInt32Array()     # its instance within its kind's MultiMesh
var lane := PackedInt32Array()
var dir := PackedFloat32Array()    # +1 along the route's direction, -1 against it
var lead := PackedInt32Array()     # the vehicle ahead in the same lane
var s := PackedFloat32Array()      # distance along the route
var speed := PackedFloat32Array()
var cruise := PackedFloat32Array()
var held := PackedFloat32Array()   # seconds stopped beside the player's vehicle
var passing := PackedByteArray()   # 1: wedged beside the player, so it ignores them (and is not solid) until clear

var bodies: Array[StaticBody3D] = []
var shapes: Array[BoxShape3D] = []
var body_kind: Array[int] = []
var multis: Array[MultiMesh] = []  # per kind
var lamp_multis: Array[MultiMesh] = []
var body_mats: Array[ShaderMaterial] = []
var relight := 0.0

# The player's vehicle as an obstacle, refreshed each physics tick.
var block := false
var block_s := 0.0
var block_across := 0.0            # lateral position as a fraction of the half width
var block_speed := 0.0             # along the route's direction
var near_hint := 0
var near_i := PackedInt32Array()
var near_d := PackedFloat32Array()


func setup(world, route_name: String) -> void:
	w = world
	roads = w.roads
	route = roads.route(route_name)
	total = route["length"]
	var n_lanes: int = route["spec"].get("lanes", 2)
	for j in n_lanes:
		lanes.append((2.0 * j + 1.0) / float(n_lanes) - 1.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_populate(rng)
	_build_instances(rng)
	_build_bodies()


## Fills every lane with vehicles spread round the route, each in the order it would meet
## them driving, so `lead` is just the next one.
func _populate(rng: RandomNumberGenerator) -> void:
	var per_lane := maxi(2, roundi(PER_KM * total / 1000.0 / float(lanes.size())))
	count = per_lane * lanes.size()
	for arr in [kind, slot, lane, lead]:
		arr.resize(count)
	for arr in [dir, s, speed, cruise, held]:
		arr.resize(count)
	passing.resize(count)
	var spacing := total / float(per_lane)
	var kind_counts: Array[int] = [0, 0]
	for j in lanes.size():
		var heading := 1.0 if lanes[j] > 0.0 else -1.0
		var outer := absf(lanes[j]) > 0.5
		for m in per_lane:
			var i := j * per_lane + m
			var travelled := (float(m) + rng.randf_range(-0.2, 0.2)) * spacing
			lane[i] = j
			dir[i] = heading
			s[i] = fposmod(travelled if heading > 0.0 else total - travelled, total)
			lead[i] = j * per_lane + (m + 1) % per_lane
			var truck := rng.randf() < TRUCK_SHARE and outer
			kind[i] = 1 if truck else 0
			slot[i] = kind_counts[kind[i]]
			kind_counts[kind[i]] += 1
			var band: Vector2 = TRUCK_SPEED if truck else LANE_SPEED[0 if outer else 1]
			cruise[i] = rng.randf_range(band.x, band.y)
			speed[i] = cruise[i]
	kind_counts_by = kind_counts


func _build_instances(rng: RandomNumberGenerator) -> void:
	var flat := Tex.noise(rng, Color.WHITE, 0.0)
	var colours: Array[Color] = []
	for i in count:
		colours.append(PAINT[rng.randi() % PAINT.size()])
	var bounds := AABB(route["pos"][0], Vector3.ZERO)
	for p in route["pos"]:
		bounds = bounds.expand(p)
	bounds = bounds.grow(60.0)
	for k in KINDS.size():
		var spec: Dictionary = KINDS[k]
		var n: int = kind_counts_by[k]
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


func _body_mesh(spec: Dictionary) -> ArrayMesh:
	return _mesh_from(spec["parts"])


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

func _physics_process(delta: float) -> void:
	if Game.paused or w.player == null:
		return
	var focus := _watch_player()
	for i in count:
		_drive(i, delta)
	_place_bodies(focus)


## Finds where the player's vehicle is on the route, and whether it is in the way.
func _watch_player() -> Vector3:
	var vehicle = w.player.vehicle
	var p: Vector3 = w.player.global_position if vehicle == null else vehicle.global_position
	block = false
	if vehicle == null:
		return p
	var pos: PackedVector3Array = route["pos"]
	var right: PackedVector3Array = route["right"]
	near_hint = roads.nearest_section(route, p, near_hint)
	var k := near_hint
	var off := p - pos[k]
	var across := off.x * right[k].x + off.z * right[k].z
	var along := off.x * right[k].z - off.z * right[k].x
	var half: float = (route["half"] as PackedFloat32Array)[k]
	var deck: float = pos[k].y - across * (route["tilt"] as PackedFloat32Array)[k]
	if absf(across) > half + 2.0 or absf(p.y - deck) > 3.0:
		return p
	block = true
	block_s = fposmod((route["s"] as PackedFloat32Array)[k] + along, total)
	block_across = across / half
	var v: Vector3 = vehicle.velocity
	block_speed = v.x * right[k].z - v.z * right[k].x
	return p


## One vehicle for one tick: the pace its leader (or the player) allows, then the move.
func _drive(i: int, delta: float) -> void:
	var l := lead[i]
	var d := dir[i]
	var gap := fposmod((s[l] - s[i]) * d, total) - 0.5 * (_length(i) + _length(l))
	var allowed := speed[l] + (gap - STOP_GAP) * FOLLOW
	var beside := false
	var blocked := false
	if block and absf(block_across - lanes[lane[i]]) * float(_half_at(i)) < LANE_CLEAR:
		# Signed distance to the player's vehicle along the way this one drives.
		var ahead := fposmod((block_s - s[i]) * d + 0.5 * total, total) - 0.5 * total
		var gap_p := absf(ahead) - 0.5 * _length(i) - PLAYER_HALF_LENGTH
		beside = gap_p < ALONGSIDE
		blocked = ahead > 0.0 and ahead < SEE
		if blocked and passing[i] == 0:
			allowed = minf(allowed, block_speed * d + (gap_p - STOP_GAP) * FOLLOW)
	_unwedge(i, beside, blocked, delta)
	var target := clampf(allowed, 0.0, cruise[i])
	speed[i] += clampf(target - speed[i], -BRAKE * delta, ACCEL * delta)
	if gap < 1.5:
		speed[i] = minf(speed[i], speed[l])      # never ride up into the one in front
	s[i] = fposmod(s[i] + d * speed[i] * delta, total)


## A vehicle the player has pulled up beside (or into the side of) would wait for them
## for ever: after WEDGE_TIME stopped there, held up by them (`blocked`), it drives on
## through them without its collision box until they no longer overlap.
func _unwedge(i: int, beside: bool, blocked: bool, delta: float) -> void:
	if not beside:
		held[i] = 0.0
		passing[i] = 0
		return
	held[i] = held[i] + delta if blocked and speed[i] < 0.5 else 0.0
	if held[i] > WEDGE_TIME:
		passing[i] = 1


func _length(i: int) -> float:
	return KINDS[kind[i]]["length"]


## Half width of the road at vehicle i.
func _half_at(i: int) -> float:
	var half: PackedFloat32Array = route["half"]
	return half[mini(int(s[i] / float(route["step"])), half.size() - 1)]


## Moves the collision boxes onto the vehicles nearest the player (within COLLIDE_RANGE).
func _place_bodies(focus: Vector3) -> void:
	var found := 0
	for i in count:
		if passing[i] == 1:
			continue
		var pose := roads.lane_pose(route, s[i], lanes[lane[i]], dir[i] > 0.0) as Transform3D
		var d := pose.origin.distance_squared_to(focus)
		if d > COLLIDE_RANGE * COLLIDE_RANGE:
			continue
		if found < BODIES:
			near_i[found] = i
			near_d[found] = d
			found += 1
			continue
		var worst := 0
		for q in BODIES:
			if near_d[q] > near_d[worst]:
				worst = q
		if d < near_d[worst]:
			near_i[worst] = i
			near_d[worst] = d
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
		var pose := roads.lane_pose(route, s[i], lanes[lane[i]], dir[i] > 0.0) as Transform3D
		pose.origin += pose.basis.y * (float(spec["height"]) / 2.0 + 0.1)
		bodies[b].global_transform = pose


# --- drawing ------------------------------------------------------------------------

func _process(delta: float) -> void:
	# Physics runs at a fixed rate, drawing may not: carry each vehicle on a little
	# by the time since the last tick so its motion stays smooth.
	var ahead := Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)
	for i in count:
		var pose := roads.lane_pose(route, s[i] + dir[i] * speed[i] * ahead, lanes[lane[i]], dir[i] > 0.0) as Transform3D
		multis[kind[i]].set_instance_transform(slot[i], pose)
		lamp_multis[kind[i]].set_instance_transform(slot[i], pose)
	relight -= delta
	if relight <= 0.0 and w.player != null:
		relight = RELIGHT
		var vehicle = w.player.vehicle
		var at: Vector3 = w.player.global_position if vehicle == null else vehicle.global_position
		w.island._light_materials(body_mats, at, 45.0, 48)
