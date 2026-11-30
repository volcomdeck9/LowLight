extends Node3D
## Street-level machines for the guns carried on foot (foot.gd) to shoot, and the pest-control
## contract that pays for clearing them. One node, `world.strays`; one machine is stray.gd.
##
## Strays are small unmanned machines gone feral: they hover about a spot at street level. They
## are harmless (no guns, no body: they never touch the player or block a car) and skittish: hit,
## one darts away and its neighbours scatter. The city stays peaceful: nothing appears without an
## accepted contract (machines come out when the player gets within SPAWN_RANGE of the site), the
## phone's PRACTICE DRONES row (`practice`) or the LOWLIGHT_STRAYS test hook.
##
## `list` holds the live machines. combat.gd adds each one to the weapons' target list, so every
## entry is a Node3D in the tree with `radius` (m), `alive`, `velocity` and
## `take_hit(damage, at, how, mount)`.
##
## Where a machine may be is decided here with rays (`ground_under`, `goal_at`, `_spot`): on land,
## open sky straight above, the ground within RISE / DROP of its home, nothing solid across its
## path. It draws from its own RNG and adds nothing to world generation.
## Add a kind: an entry in STRAYS and its parts in PARTS. Add a site: an entry in SITES (check it
## with /home/claude/ftests/strays/sites.gd: outdoors, on solid ground, open air round it).

const Stray := preload("res://scripts/stray.gd")
const Bogey := preload("res://scripts/bogey.gd")   # its prism builders, `_box` and `_solid`
const Tex := preload("res://scripts/textures.gd")

## label (HUD), hp, radius (m, for hits), hover [low, high] m above the ground, speed [slow, fast]
## m/s, accel m/s2, hop [near, far] m between rests, rest [short, long] s, dart [near, far] m it
## jumps when hit and dart_speed m/s at least, bob [height m, rate rad/s, sideways jitter m],
## pieces of wreckage, paint, accent (self-lit) and mark (pale panel) colours, rotors
## ([centre, span m] each, spinning).
const STRAYS := {
	"gnat": {"label": "GNAT", "hp": 16.0, "radius": 0.45, "hover": [1.5, 4.0], "speed": [3.0, 6.5], "accel": 16.0,
		"hop": [1.5, 6.0], "rest": [0.1, 0.9], "dart": [4.0, 7.0], "dart_speed": 11.0, "bob": [0.1, 7.0, 0.05],
		"pieces": 2, "paint": Color(0.34, 0.4, 0.22), "accent": Color(0.55, 1.0, 0.25), "mark": Color(0.85, 0.87, 0.8),
		"rotors": [[Vector3(0, 0.32, 0), 1.0]]},
	"magpie": {"label": "MAGPIE", "hp": 45.0, "radius": 0.65, "hover": [2.0, 6.0], "speed": [2.0, 4.5], "accel": 9.0,
		"hop": [3.0, 11.0], "rest": [0.6, 2.2], "dart": [7.0, 10.0], "dart_speed": 13.0, "bob": [0.14, 3.2, 0.0],
		"pieces": 3, "paint": Color(0.16, 0.2, 0.34), "accent": Color(0.4, 0.9, 1.0), "mark": Color(0.86, 0.88, 0.92),
		"rotors": [[Vector3(0.72, 0.2, 0), 0.7], [Vector3(-0.72, 0.2, 0), 0.7]]},
	"ox": {"label": "OX", "hp": 170.0, "radius": 1.1, "hover": [1.4, 2.6], "speed": [0.8, 1.8], "accel": 3.0,
		"hop": [3.0, 9.0], "rest": [1.5, 4.0], "dart": [1.0, 2.2], "dart_speed": 3.5, "bob": [0.08, 1.6, 0.0],
		"pieces": 5, "paint": Color(0.52, 0.3, 0.15), "accent": Color(1.0, 0.6, 0.15), "mark": Color(0.8, 0.78, 0.7),
		"rotors": []},
}
## Low-poly parts, nose along +Z: [material, shape, ...] as in bogey.gd. Shapes: "box" centre, size;
## "plate" outline (x, z) points, y, thickness; "fin" side profile (z, y) points, x, half thickness.
## Materials: hull (paint), trim (dark), glow (accent, self-lit), mark (pale panel).
const PARTS := {
	# A palm-sized scout: wedge body, one big eye, a rotor on a mast, a tail fin.
	"gnat": [
		["hull", "plate", [Vector2(0, 0.42), Vector2(0.3, 0.15), Vector2(0.3, -0.25), Vector2(0, -0.4), Vector2(-0.3, -0.25), Vector2(-0.3, 0.15)], 0.0, 0.22],
		["glow", "box", Vector3(0, 0, 0.27), Vector3(0.24, 0.28, 0.14)],
		["trim", "fin", [Vector2(-0.2, 0.1), Vector2(-0.55, 0.1), Vector2(-0.62, 0.44)], 0.0, 0.03],
		["trim", "box", Vector3(0, 0.2, 0), Vector3(0.06, 0.22, 0.06)],
		["glow", "box", Vector3(0, -0.14, -0.05), Vector3(0.18, 0.05, 0.3)],
	],
	# A parcel thief: beaked body with a pale flank, two rotors on an outrigger, a claw on a line.
	"magpie": [
		["hull", "plate", [Vector2(0, 0.8), Vector2(0.3, 0.2), Vector2(0.26, -0.55), Vector2(-0.26, -0.55), Vector2(-0.3, 0.2)], 0.0, 0.32],
		["mark", "box", Vector3(0, -0.02, -0.2), Vector3(0.64, 0.2, 0.4)],
		["trim", "box", Vector3(0, 0.14, 0), Vector3(1.5, 0.07, 0.14)],
		["glow", "box", Vector3(0, 0.05, 0.48), Vector3(0.2, 0.14, 0.34)],
		["trim", "box", Vector3(0, -0.5, -0.05), Vector3(0.05, 0.7, 0.05)],
		["glow", "box", Vector3(0, -0.88, -0.05), Vector3(0.36, 0.07, 0.07)],
	],
	# A heavy hauler: a slab of a body on skids, a sloped cab, a load on its back, running stripes.
	"ox": [
		["hull", "box", Vector3(0, 0, -0.1), Vector3(1.2, 0.8, 1.9)],
		["hull", "fin", [Vector2(0.85, -0.4), Vector2(1.35, -0.4), Vector2(1.35, 0.0), Vector2(0.85, 0.4)], 0.0, 0.5],
		["trim", "box", Vector3(0.45, -0.5, -0.1), Vector3(0.14, 0.2, 1.7)],
		["trim", "box", Vector3(-0.45, -0.5, -0.1), Vector3(0.14, 0.2, 1.7)],
		["glow", "box", Vector3(0.61, 0.12, -0.1), Vector3(0.04, 0.14, 1.5)],
		["glow", "box", Vector3(-0.61, 0.12, -0.1), Vector3(0.04, 0.14, 1.5)],
		["glow", "box", Vector3(0, 0.0, -1.07), Vector3(0.8, 0.14, 0.05)],
		["mark", "box", Vector3(0, 0.52, -0.4), Vector3(0.8, 0.24, 0.9)],
	],
}
## Pest-control sites: title, brief, where (street level), leash (m the machines roam from it),
## groups of [kind, count], pay (cr, before Game.pay_scale), unlock (contracts won before it is
## offered). Every site is outdoors on ground a walker or a ground vehicle can reach.
const SITES := [
	{"title": "TALLOW WARD", "brief": "Gnats nesting over the ward crossing", "where": Vector3(5, 0, -2),
		"leash": 14.0, "groups": [["gnat", 4]], "pay": 90, "unlock": 0},
	{"title": "NIGHT MARKET", "brief": "Gnats and a parcel thief by the market", "where": Vector3(12, 0, 114),
		"leash": 16.0, "groups": [["gnat", 4], ["magpie", 1]], "pay": 150, "unlock": 1},
	{"title": "HARBOUR DOCKS", "brief": "Magpies stripping freight on the west docks", "where": Vector3(-176, 0, -60),
		"leash": 18.0, "groups": [["magpie", 3], ["gnat", 2]], "pay": 210, "unlock": 2},
	{"title": "CROWN PLAZA", "brief": "Strays loose on the upper deck plaza", "where": Vector3(130, 12, 154),
		"leash": 14.0, "groups": [["gnat", 3], ["magpie", 2], ["ox", 1]], "pay": 280, "unlock": 3},
	{"title": "HEIGHTS VILLAGE", "brief": "Rogue haulers and their swarm on the Heights", "where": Vector3(-319, 5, -240),
		"leash": 18.0, "groups": [["ox", 2], ["gnat", 4]], "pay": 340, "unlock": 4},
	{"title": "ROUNDABOUT", "brief": "A hauler convoy circling the east roundabout", "where": Vector3(193, 0, 17),
		"leash": 18.0, "groups": [["ox", 2], ["magpie", 3], ["gnat", 3]], "pay": 420, "unlock": 5},
]
const PRACTICE := [["gnat", 4], ["magpie", 2], ["ox", 1]]   # the phone's PRACTICE DRONES row
const MAX_STRAYS := 16         # live machines at once
const SPAWN_RANGE := 70.0      # m (level) from a site at which its machines come out
const SPAWN_HEIGHT := 40.0     # ...and the player must be within this many metres of its height
const SKY := 330.0             # m: rays come down from here (above every roof) to find open sky
const RISE := 3.0              # m above its home's ground a machine's ground may be (no roofs)
const DROP := 6.0              # m below it
const LEASH_SHARE := 0.92      # share of the leash machines aim to stay inside
const SAMPLE := 1.0            # m between ground checks along a path
const UNDER := 0.3             # m of its lowest hover height a path may give up over a bump
const SCATTER := 9.0           # m: machines this close to one that is hit dart off too...
const SCATTER_SHARE := 0.6     # ...this share as far
const PRACTICE_AHEAD := 18.0   # m in front of the player the practice group's leash is centred
const PRACTICE_NEAR := 12.0    # m from the player its machines start, at least...
const PRACTICE_FAR := 25.0     # ...and at most
const PRACTICE_CONE := 0.6     # rad either side of straight ahead
const PRACTICE_LEASH := 15.0
const BLAST := 0.8             # most a machine's explosion is scaled by (m): this is a street
const GLOW := 0.55             # strength of the light each machine shows, to find it in the dark
const GLOW_SIZE := 0.45        # m, plus half its radius
const BEAM := Color(0.2, 1.0, 0.75)

var w                          # the world
var list: Array = []           # live machines
var live := false              # the accepted contract's machines are out
var offer := {}                # the pest contract on JOBS
var beam: Node3D               # marker over an accepted contract's site
var rng := RandomNumberGenerator.new()
var busy_usec := 0             # script time here and in the machines, for profiling
var _meshes := {}              # kind -> ArrayMesh
var _rotor: ArrayMesh
var _seed := 100
var _hook := ""                # LOWLIGHT_STRAYS, until it has been acted on
var _frame0 := 0               # the frame `setup` ran in


func setup(world) -> void:
	w = world
	rng.seed = 5151
	for kind in STRAYS:
		_meshes[kind] = make_mesh(w, rng, PARTS[kind], STRAYS[kind])
	_rotor = make_mesh(w, rng, [["trim", "box", Vector3.ZERO, Vector3(1.0, 0.02, 0.1)]], {"trim": Color(0.3, 0.31, 0.36)})
	beam = w.box(Vector3.ZERO, Vector3(1.2, 300.0, 1.2),
		w.mat(Tex.noise(rng, BEAM), Vector2.ONE, Color.WHITE, 1.0), false, self, 40.0)
	beam.visible = false
	if Game.pest >= SITES.size():   # a save from a build with more sites
		Game.pest = -1
		Game.pest_pay = 0
	make_offer()
	_show_beam()
	_hook = OS.get_environment("LOWLIGHT_STRAYS")
	_frame0 = Engine.get_process_frames()


## Builds one mesh from a parts list (shared by every machine of the kind): one surface per
## material. `look` holds the paint, accent and mark colours (and optionally trim).
static func make_mesh(world, random: RandomNumberGenerator, parts: Array, look: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in ["hull", "trim", "mark", "glow"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for part in parts:
			if part[0] != key:
				continue
			any = true
			match part[1]:
				"box":
					Bogey._box(st, part[2], part[3])
				"plate":
					Bogey._solid(st, PackedVector2Array(part[2]), func(p: Vector2, h: float) -> Vector3: return Vector3(p.x, float(part[3]) + h * float(part[4]), p.y))
				"fin":
					Bogey._solid(st, PackedVector2Array(part[2]), func(p: Vector2, h: float) -> Vector3: return Vector3(float(part[3]) + h * float(part[4]) * 2.0, p.y, p.x))
		if not any:
			continue
		var material: ShaderMaterial
		match key:
			"hull": material = world.mat(Tex.noise(random, look["paint"], 0.05))
			"trim": material = world.mat(Tex.noise(random, look.get("trim", Color(0.1, 0.1, 0.13)), 0.03))
			"mark": material = world.mat(Tex.noise(random, look["mark"], 0.04))
			_: material = world.mat(Tex.noise(random, look["accent"], 0.0), Vector2.ONE, Color.WHITE, 1.0)
		if key != "glow":
			material.set_shader_parameter("ambient", Vector3(0.62, 0.6, 0.7))   # lifted: small things in a dark street at 320 x 240
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


func _physics_process(_delta: float) -> void:
	var started := Time.get_ticks_usec()
	# The hook waits a few drawn frames: the physics world is up by then and main.gd's debug
	# camera (LOWLIGHT_CAM, LOWLIGHT_LOOK) has put the player where the picture is taken from.
	if _hook != "" and w.player != null and Engine.get_process_frames() >= _frame0 + 4:
		_test_hook()
	if not Game.paused:
		_contract()
	busy_usec += Time.get_ticks_usec() - started


# --- where a machine may be ------------------------------------------------------------------

func _ray(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query)


## Height of the ground at (x, z) if a machine homed at height `base` may be over it: on land,
## nothing above it (the ray comes down from above every roof, so a spot inside a building, under
## a deck or under a bridge shows as that roof and is turned down), and within RISE / DROP of
## `base`. NAN anywhere else.
func ground_under(x: float, z: float, base: float) -> float:
	if is_nan(w.terrain_at(Vector3(x, base, z))):
		return NAN
	var hit := _ray(Vector3(x, SKY, z), Vector3(x, base - DROP - 1.0, z))
	if hit.is_empty():
		return NAN
	var y: float = hit.position.y
	return y if y <= base + RISE and y >= base - DROP else NAN


## Height of whatever is straight under `p` within `reach` metres (a short ray), or NAN.
func drop_under(p: Vector3, reach: float) -> float:
	var hit := _ray(p + Vector3(0, 0.3, 0), p - Vector3(0, reach, 0))
	return NAN if hit.is_empty() else float(hit.position.y)


## The point a machine may fly to above `to` (its height is chosen here), or Vector3.INF if the
## straight line there is no good: outside its leash, over water, under or inside anything,
## too low over something on the way, or blocked.
func goal_at(stray, to: Vector3) -> Vector3:
	var home: Vector3 = stray.home
	if Vector2(to.x - home.x, to.z - home.z).length() > float(stray.leash):
		return Vector3.INF
	var ground := ground_under(to.x, to.z, home.y)
	if is_nan(ground):
		return Vector3.INF
	var hover: Array = stray.spec["hover"]
	var goal := Vector3(to.x, ground + rng.randf_range(hover[0], hover[1]), to.z)
	var from: Vector3 = stray.position
	var span := from.distance_to(goal)
	if span < 0.3:
		return Vector3.INF
	var least: float = float(hover[0]) - UNDER
	var steps := int(ceil(span / SAMPLE))
	for i in range(1, steps):
		var mid := from.lerp(goal, float(i) / float(steps))
		var under := ground_under(mid.x, mid.z, home.y)
		if is_nan(under) or mid.y - under < least:
			return Vector3.INF
	var dir := (goal - from) / span
	var r: float = stray.radius
	var side := dir.cross(Vector3.UP)
	side = (side.normalized() if side.length() > 0.01 else Vector3.RIGHT) * r * 0.8
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		if not _ray(from + off, goal + off + dir * (r + 0.4)).is_empty():
			return Vector3.INF
	return goal if _roomy(goal, r + 0.5, 4) else Vector3.INF


## True if nothing solid is within `reach` of `p` on the level, tried in `rays` directions.
func _roomy(p: Vector3, reach: float, rays: int) -> bool:
	for k in rays:
		if not _ray(p, p + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(k) / float(rays)) * reach).is_empty():
			return false
	return true


## A place to put a new machine of `kind` over (x, z), homed at `home`: its hover point, or
## Vector3.INF. With `eye`, the spot must also be in plain sight of it.
func _spot(x: float, z: float, home: Vector3, kind: String, eye := Vector3.INF) -> Vector3:
	var ground := ground_under(x, z, home.y)
	if is_nan(ground):
		return Vector3.INF
	var s: Dictionary = STRAYS[kind]
	var at := Vector3(x, ground + rng.randf_range(s["hover"][0], s["hover"][1]), z)
	if not _roomy(at, float(s["radius"]) + 0.8, 6):
		return Vector3.INF
	for other in list:
		if other.position.distance_to(at) < other.radius + float(s["radius"]) + 0.6:
			return Vector3.INF
	if eye != Vector3.INF:
		var skip: Array[RID] = []
		if w.player != null:
			skip.append(w.player.get_rid())
		if not _ray(eye, at, skip).is_empty():
			return Vector3.INF
	return at


# --- machines ---------------------------------------------------------------------------------

func count(group: String) -> int:
	var n := 0
	for s in list:
		if s.group == group:
			n += 1
	return n


func _add(kind: String, at: Vector3, home: Vector3, leash: float, group: String) -> void:
	var s := Stray.new()
	add_child(s)
	_seed += 1
	s.setup(self, kind, _meshes[kind], _rotor, at, home, leash, group, _seed)
	list.append(s)


## Puts a group in the air round `home`: each machine at a spot `pick` (a Callable returning a
## level point to try) offers that passes `_spot`. Returns how many came out.
func _spawn(groups: Array, home: Vector3, leash: float, group: String, pick: Callable, eye := Vector3.INF) -> int:
	var out := 0
	for g in groups:
		for i in int(g[1]):
			if list.size() >= MAX_STRAYS:
				return out
			for attempt in 60:
				var to: Vector3 = pick.call()
				var at := _spot(to.x, to.z, home, g[0], eye)
				if at != Vector3.INF:
					_add(g[0], at, home, leash, group)
					out += 1
					break
	return out


func _clear(group: String) -> void:
	for s in list.duplicate():
		if s.group == group:
			list.erase(s)
			s.remove()


## A machine has been shot down.
func down(s) -> void:
	if not s.alive:
		return
	w.combat.weapons.explode(s.global_position, s.velocity, minf(s.radius, BLAST), int(s.spec["pieces"]))
	list.erase(s)
	s.remove()
	Game.strays_down += 1
	if s.group == "contract" and Game.pest >= 0:
		Game.pest_down += 1
	if count(s.group) > 0:
		if s.group == "contract":
			Game.save_game()   # so a reload mid-fight keeps these down
		return
	if s.group == "contract":
		live = false
		if Game.pest >= 0:
			Game.win_pest()
			make_offer()
	else:
		Game.message.emit("Practice drones cleared.")


## One was hit: the others close by dart away from the shooter too.
func scatter(hit, from: Vector3) -> void:
	for s in list:
		if s != hit and s.position.distance_to(hit.position) < SCATTER:
			s.flinch(from, SCATTER_SHARE)


# --- practice ---------------------------------------------------------------------------------

## The phone's PRACTICE DRONES row: a group that pays nothing, hovering in the open in front of
## the player. Asked again while one is out, it is cleared instead. Returns what happened:
## "out", "cleared", "indoors" (nothing done) or "none" (no open air to put them in).
func practice() -> String:
	var p = w.player
	if p == null:
		return "none"
	if count("practice") > 0:
		_clear("practice")
		return "cleared"
	var feet: Vector3 = p.global_position
	if w.indoors(feet):
		return "indoors"
	var ahead: Vector3 = -p.global_transform.basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	var eye := feet + Vector3(0, 1.5, 0)
	var home := feet + ahead * PRACTICE_AHEAD
	var in_front := func() -> Vector3:
		return feet + ahead.rotated(Vector3.UP, rng.randf_range(-PRACTICE_CONE, PRACTICE_CONE)) * rng.randf_range(PRACTICE_NEAR, PRACTICE_FAR)
	var around := func() -> Vector3:
		return feet + Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(0.0, TAU)) * rng.randf_range(6.0, PRACTICE_FAR * LEASH_SHARE)
	var out := _spawn(PRACTICE, home, PRACTICE_LEASH, "practice", in_front, eye)
	if out == 0:    # facing a wall: anywhere in sight round the player instead
		out = _spawn(PRACTICE, feet, PRACTICE_FAR, "practice", around, eye)
	if out == 0:
		return "none"
	Game.message.emit("Practice drones out: %d. They are harmless." % out)
	return "out"


# --- the contract -----------------------------------------------------------------------------

## Picks the pest contract on offer: one of the sites unlocked by contracts won so far (not the
## one just offered, if there is another).
func make_offer() -> void:
	var open: Array = []
	for i in SITES.size():
		if int(SITES[i]["unlock"]) <= Game.pests_won:
			open.append(i)
	if open.size() > 1 and not offer.is_empty():
		open.erase(int(offer["index"]))
	var i: int = open[rng.randi() % open.size()]
	var e: Dictionary = SITES[i]
	offer = {"index": i, "title": e["title"], "brief": e["brief"], "where": e["where"],
		"pay": int(float(e["pay"]) * Game.pay_scale()), "groups": e["groups"]}


func accept_offer() -> bool:
	if Game.pest >= 0 or offer.is_empty():
		return false
	Game.take_pest(offer["index"], offer["pay"])
	_show_beam()
	var how := "Go on foot with your gun." if Game.guns["held"] != "" else "Get a gun first: ARMS on the phone."
	Game.message.emit("PEST CONTROL, %s: %s. %s Pays %d cr." % [offer["title"], offer["brief"], how, offer["pay"]])
	return true


func _show_beam() -> void:
	beam.visible = Game.pest >= 0 and not live
	if beam.visible:
		var at: Vector3 = SITES[Game.pest]["where"]
		beam.position = Vector3(at.x, at.y + 150.0, at.z)


## Brings an accepted contract's machines out when the player comes near its site (on foot or in
## any vehicle). Leaving does not fail it; it lapses overnight (Game.sleep), and its machines go.
func _contract() -> void:
	if Game.pest < 0 or Game.pest >= SITES.size():
		beam.visible = false
		if live or count("contract") > 0:
			_clear("contract")
			live = false
		return
	if live:
		beam.visible = false
		return
	_show_beam()
	var p = w.player
	if p == null:
		return
	var where: Vector3 = SITES[Game.pest]["where"]
	var gap: Vector3 = p.global_position - where
	if Vector2(gap.x, gap.z).length() < SPAWN_RANGE and absf(gap.y) < SPAWN_HEIGHT:
		_release()


## Puts the accepted contract's machines out over its site.
func _release() -> void:
	var e: Dictionary = SITES[Game.pest]
	var where: Vector3 = e["where"]
	var leash: float = e["leash"]
	var round_site := func() -> Vector3:
		return where + Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(0.0, TAU)) * sqrt(rng.randf()) * leash * 0.85
	var out := _spawn(e["groups"], where, leash, "contract", round_site)
	if out == 0:    # should not happen at a checked site; never leave a contract that cannot be won
		_add(e["groups"][0][0], where + Vector3(0, 2.5, 0), where, leash, "contract")
	# Back from a reload mid-fight: those already shot down stay down (at least one is left to win it on).
	var gone := mini(Game.pest_down, count("contract") - 1)
	for s in list.duplicate():
		if gone <= 0:
			break
		if s.group == "contract":
			list.erase(s)
			s.remove()
			gone -= 1
	live = true
	beam.visible = false
	Game.message.emit("Strays ahead: %d. Guns only hurt machines." % count("contract"))


## HUD line for an accepted pest-control contract, else "".
func hint(player: Node3D) -> String:
	if Game.pest < 0 or Game.pest >= SITES.size():
		return ""
	if live:
		return "PEST CONTROL  %d LEFT" % count("contract")
	var e: Dictionary = SITES[Game.pest]
	var where: Vector3 = e["where"]
	return "PEST CONTROL > %s  %dm" % [e["title"], int(Vector2(where.x - player.global_position.x, where.z - player.global_position.z).length())]


# --- test hook --------------------------------------------------------------------------------

## LOWLIGHT_STRAYS=practice puts the practice group in front of the player at the start;
## LOWLIGHT_STRAYS=<site index> accepts that site's contract (in memory, nothing saved) and puts
## its machines out at once, wherever the player is.
func _test_hook() -> void:
	var what := _hook
	_hook = ""
	if what == "practice":
		practice()
	elif what.is_valid_int():
		var i := clampi(int(what), 0, SITES.size() - 1)
		_clear("contract")
		Game.pest = i
		Game.pest_pay = int(float(SITES[i]["pay"]) * Game.pay_scale())
		_release()
