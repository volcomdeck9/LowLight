extends Node3D
## Visual effects for the rain-soaked neon look. One node owns them all; it only reads the
## world (materials, light pool, towers, vehicles) and never changes how it is built.
##
## - wet:     road and paving mirror nearby lights as streaks (ps1.gdshader `wet`), except
##            where the Crown's deck roofs the street (`dry_mask`).
## - neon:    a few sign materials flicker like failing tubes or drift in colour; tower
##            beacons blink (ps1.gdshader `flicker`, `cycle`, `blink`).
## - steam:   puffs from street vents, noodle counters and rooftop stacks near the camera,
##            tinted by the lights round each vent (vfx_steam.gd, vfx_puff.gdshader).
## - holo:    a handful of holograms over the city (vfx_holo.gdshader).
## - search:  searchlight beams sweeping the clouds from the tallest towers (vfx_beam.gdshader).
## - strobe:  blinking lights on the air traffic and the tallest towers (vfx_glow.gdshader).
## - vehicle: spray behind fast cars on wet roads, thruster glow and downwash under aircraft.
## - screen:  colour fringe, lightning glow, vignette and scanlines in post.gdshader.
##
## Tune everything in the const block below. `set_enabled(name, on)` switches one effect;
## LOWLIGHT_VFX=off (in world.gd) builds none of this, LOWLIGHT_VFX="steam,holo" leaves those out.
## To add an effect: a name in EFFECTS, a `_build_<name>` called from setup, and a branch in
## set_enabled. Steam vents are planned in vfx_steam.gd.

const Tex := preload("res://scripts/textures.gd")
const Steam := preload("res://scripts/vfx_steam.gd")
const Jet := preload("res://scripts/vfx_jet.gd")
const Plan := preload("res://scripts/expansion/plan.gd")
const Lighting := preload("res://scripts/lighting.gd")
const GLOW_SHADER := preload("res://shaders/vfx_glow.gdshader")
const HOLO_SHADER := preload("res://shaders/vfx_holo.gdshader")
const BEAM_SHADER := preload("res://shaders/vfx_beam.gdshader")

const EFFECTS := ["wet", "neon", "steam", "holo", "search", "strobe", "vehicle", "screen"]
const SEED := 31337

# --- tuning ---------------------------------------------------------------------------
const WET := 1.0                  # ground sheen strength
const DRY_CELL := 2.0             # metres per texel of the dry mask
const KILN_DRY_HALF := 250.0      # the square round Kiln Stack's centre searched for its decks' shelter
const FLICKER_ONE_IN := 8         # one sign material in this many is a failing tube...
const FLICKER := 0.6              # ...dimming this far in its bad moments
const CYCLE_ONE_IN := 12          # one in this many drifts toward another neon colour
const CYCLE_RATE := 0.35          # radians per second
const BLINK := 0.8                # how far tower beacons dim between flashes

const SPRAY_SPEED := 9.0          # m/s above which a car throws up spray
const SPRAY_EVERY := 0.06         # seconds between spray puffs per rear tyre (a faint low mist, not clouds)

const BEAMS := 3
const BEAM_LENGTH := 230.0
const BEAM_STRENGTH := 0.22
const STROBE_TOWERS := 6          # tallest tower tops that carry a red light

## post.gdshader uniforms; 0 switches one off.
const SCREEN := {"fringe": 1.0, "flash": 0.05, "vignette": 0.16, "scanlines": 0.08}

var w                             # the world
var rng := RandomNumberGenerator.new()
var enabled := {}
var clock := 0.0
var busy_usec := 0                # time spent in _process, for profiling
var dry_usec := 0                 # time spent building the dry mask
var post: ShaderMaterial          # main.gd's post-pass material (attach_post)

var ground_mats: Array[ShaderMaterial] = []
var flicker_mats: Array[ShaderMaterial] = []
var cycle_mats: Array[ShaderMaterial] = []
var beacon_mats: Array[ShaderMaterial] = []

var steam: Node3D                 # vfx_steam.gd: vents and the puff pool
var spray_clock := 0.0
var jet: Node3D                   # vfx_jet.gd: engine exhaust on the aircraft

var glows: MultiMesh
var craft_count := 0
var strobe_colours: Array[Color] = []   # per glow slot before the thrusters, for switching off
var thruster_first := 0               # glow slots for aircraft pods start here
const THRUSTER_SLOTS := 28

var holos: Array[Node3D] = []
var spinner: Node3D                   # the Crown plaza's turning figure
var koi: Node3D
var koi_centre := Vector3.ZERO
var beams: Array[Node3D] = []



func setup(world) -> void:
	w = world
	rng.seed = SEED
	_sort_materials()
	_build_wet()
	_build_neon()
	steam = Steam.new()
	add_child(steam)
	steam.setup(w, SEED + 1)
	_build_holo()
	_build_search()
	_build_strobe()
	jet = Jet.new()
	add_child(jet)
	jet.setup(w)
	for e in EFFECTS:
		enabled[e] = true
	var off := OS.get_environment("LOWLIGHT_VFX")
	for e in off.split(",", false):
		if EFFECTS.has(e.strip_edges()):
			set_enabled(e.strip_edges(), false)


## Gives the post-pass material to the screen effect (main.gd, once the world is built).
func attach_post(material: ShaderMaterial) -> void:
	post = material
	set_enabled("screen", enabled["screen"])


## True where something roofs the street (under the Crown's deck, under Kiln Stack's decks): no rain, no wet sheen.
func sheltered(p: Vector3) -> bool:
	var upper = w.island.upper
	if p.y < upper.DECK - 0.5 and upper.raised(p):
		return true
	if w.outlands != null:   # a district's decks (Kiln Stack's Midline and Skyline)
		for d in w.outlands.districts:
			if d.has_method("sheltered") and d.sheltered(p):
				return true
	return false


func set_enabled(effect: String, on: bool) -> void:
	enabled[effect] = on
	match effect:
		"wet":
			for m in ground_mats:
				m.set_shader_parameter("wet", WET if on else 0.0)
		"neon":
			for m in flicker_mats:
				m.set_shader_parameter("flicker", FLICKER if on else 0.0)
			for m in cycle_mats:
				m.set_shader_parameter("cycle", CYCLE_RATE if on else 0.0)
		"strobe":
			for m in beacon_mats:
				m.set_shader_parameter("blink", BLINK if on else 0.0)
			for n in strobe_colours.size():
				glows.set_instance_color(n, strobe_colours[n] if on else Color(0, 0, 0, 0))
		"vehicle":
			jet.set_on(on)
			for n in THRUSTER_SLOTS:
				glows.set_instance_transform(thruster_first + n, Steam.HIDDEN)
		"steam":
			if not on:
				steam.clear()
		"holo":
			for h in holos:
				h.visible = on
		"search":
			for b in beams:
				b.visible = on
		"screen":
			if post != null:
				for k in SCREEN:
					post.set_shader_parameter(k, SCREEN[k] if on else 0.0)


# --- finding the world's materials ------------------------------------------------------

## Sorts the built world's materials by their texture: the ground (road, paving, the deck's
## tiles, the districts' yards: lighting.gd `ground_textures`), neon signs and tower beacons. Materials are shared per chunk, so this is a few
## hundred lookups, once.
func _sort_materials() -> void:
	var island = w.island
	var ground: Array = Lighting.ground_textures(w)
	var signs: Array = w.sign_tex
	var beacon: Texture2D = island.defs["beacon"]["tex"]
	var seen := {}
	for node in w.find_children("*", "MeshInstance3D", true, false):
		var m := (node as MeshInstance3D).material_override as ShaderMaterial
		if m == null or seen.has(m):
			continue
		seen[m] = true
		var tex = m.get_shader_parameter("albedo_tex")
		if not (tex is ImageTexture):   # imported or viewport textures (people, screens) are none of these
			continue
		if ground.has(tex):
			ground_mats.append(m)
		elif signs.has(tex):
			_roll_sign(m)
		elif tex == beacon:
			beacon_mats.append(m)
			m.set_shader_parameter("pulse_seed", rng.randf())


## Decides, from this node's own RNG, whether a sign material flickers or cycles.
func _roll_sign(m: ShaderMaterial) -> void:
	var roll := rng.randi()
	m.set_shader_parameter("pulse_seed", rng.randf())
	if roll % FLICKER_ONE_IN == 0:
		flicker_mats.append(m)
	elif roll % CYCLE_ONE_IN == 1:
		var neon: Array = w.NEON
		var other: Color = neon[rng.randi() % neon.size()]
		m.set_shader_parameter("cycle_tint", other)
		cycle_mats.append(m)


# --- wet ground ---------------------------------------------------------------------------

func _build_wet() -> void:
	# A dry mask over everything roofed: red where a deck keeps the rain off the ground (the Crown's deck, Kiln's
	# Midline), green where it keeps it off the level above (Kiln's Midline under the Skyline). DRY_CELL m a texel.
	var t0 := Time.get_ticks_usec()
	var upper = w.island.upper
	var crown := Rect2()
	for t in upper.tiles:
		var r: Rect2 = upper._tile_rect(t)
		crown = r if crown.size == Vector2.ZERO else crown.merge(r)
	var kiln := Rect2(Plan.KILN_CENTRE - Vector2(KILN_DRY_HALF, KILN_DRY_HALF), Vector2(KILN_DRY_HALF, KILN_DRY_HALF) * 2.0)
	var shelters: Array = []
	if w.outlands != null:
		for d in w.outlands.districts:
			if d.has_method("sheltered"):
				shelters.append(d)
	var area := crown.merge(kiln) if not shelters.is_empty() else crown
	var size := Vector2i(ceili(area.size.x / DRY_CELL), ceili(area.size.y / DRY_CELL))
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for t in upper.tiles:
		var r: Rect2 = upper._tile_rect(t)
		var a := Vector2i(((r.position - area.position) / DRY_CELL).round())
		var b := Vector2i(((r.end - area.position) / DRY_CELL).round())
		img.fill_rect(Rect2i(a, b - a), Color(1, 0, 0, 1))
	if not shelters.is_empty():
		var k0 := Vector2i(((kiln.position - area.position) / DRY_CELL).floor())
		var k1 := Vector2i(((kiln.end - area.position) / DRY_CELL).ceil())
		for y in range(maxi(k0.y, 0), mini(k1.y, size.y)):
			for x in range(maxi(k0.x, 0), mini(k1.x, size.x)):
				var c := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * DRY_CELL
				var low := false
				var high := false
				for d in shelters:
					low = low or d.sheltered(Vector3(c.x, 1.0, c.y))
					high = high or d.sheltered(Vector3(c.x, Plan.MIDLINE + 1.0, c.y))
				if low or high:
					var old := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(1.0 if low else old.r, 1.0 if high else 0.0, 0, 1))
	var rect := Vector4(area.position.x, area.position.y, size.x * DRY_CELL, size.y * DRY_CELL)
	var mask := ImageTexture.create_from_image(img)
	for m in ground_mats:
		m.set_shader_parameter("dry_mask", mask)
		m.set_shader_parameter("dry_rect", rect)
		m.set_shader_parameter("dry_below", upper.DECK - 1.0)      # the ground under the Crown (12) and the Sump (14)
		m.set_shader_parameter("dry_below2", Plan.SKYLINE - 1.0)   # the Midline under the Skyline
		m.set_shader_parameter("wet", WET)
	dry_usec = Time.get_ticks_usec() - t0


func _build_neon() -> void:
	for m in flicker_mats:
		m.set_shader_parameter("flicker", FLICKER)
	for m in cycle_mats:
		m.set_shader_parameter("cycle", CYCLE_RATE)
	for m in beacon_mats:
		m.set_shader_parameter("blink", BLINK)


# --- vehicles ------------------------------------------------------------------------------

func _vehicles(delta: float) -> void:
	spray_clock -= delta
	var car = w.player.vehicle if w.player != null else null
	var spraying: bool = car != null and not car.flyer and absf(car.speed) > SPRAY_SPEED \
		and car.is_on_floor() and not sheltered(car.global_position)
	if spraying and spray_clock <= 0.0:
		spray_clock = SPRAY_EVERY
		var grey := Color(0.42, 0.44, 0.52)
		var drag: Vector3 = car.vel * 0.3
		var fast: float = clampf((absf(car.speed) - SPRAY_SPEED) / 25.0, 0.0, 1.0)
		for tyre in car.rear_tyres:
			var at: Vector3 = car.global_transform * (tyre as Vector3)
			var jig := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
			# Low and short-lived: it hangs at wheel height and is gone in half a second.
			steam.puff(at + Vector3(0, 0.12, 0), 0.5, Vector2(drag.x, drag.z) + jig, grey,
				0.12 + 0.1 * fast, 0.45, 0.12, 0.7)
	var slot := thruster_first
	for v in w.cars:
		if not v.flyer:
			continue
		var power: float = clampf(1.0 - float(v.fold) * 1.7, 0.0, 1.0)
		for pod in v.pods:
			if slot >= thruster_first + THRUSTER_SLOTS:
				break
			var at: Vector3 = (pod as Node3D).global_position - Vector3(0, 0.25, 0)
			glows.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ONE * 0.9), at) if power > 0.0 else Steam.HIDDEN)
			glows.set_instance_color(slot, Color(0.3, 0.85, 1.0, 0.7 * power))
			slot += 1
		# Downwash: low over the ground or water, the lift fans throw up spray.
		if power > 0.5 and spray_clock <= 0.0 and v == car:
			var below: float = w.ground_at(v.global_position)
			if is_nan(below):
				below = w.island.SEA_Y
			var height: float = v.global_position.y - below
			if height < 9.0:
				spray_clock = SPRAY_EVERY * 1.5
				var out := Vector2.from_angle(rng.randf() * TAU) * 3.5
				var foot := Vector3(v.global_position.x, below + 0.2, v.global_position.z)
				steam.puff(foot, 1.0, out, Color(0.38, 0.4, 0.48), 0.4 * (1.0 - height / 9.0), 0.9, 0.25, 1.3)


# --- holograms -----------------------------------------------------------------------------

func _holo(mesh: Mesh, mask: Texture2D, colour: Color, strength: float, face: bool, at: Vector3) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = HOLO_SHADER
	m.set_shader_parameter("mask", mask)
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("face", 1.0 if face else 0.0)
	m.set_shader_parameter("seed", float(holos.size()) * 0.37)
	m.set_shader_parameter("fog_color", w.FOG)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	add_child(mi)
	holos.append(mi)
	return mi


func _quad(width: float, height: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	return q


## Five holograms, all invented: a turning grid figure over the Crown plaza, a glyph banner
## on the Spire, a koi swimming over the nearest night market, a brand emblem out over the
## harbour (the penthouse's view), and a small banner over the ward's middle crossing.
func _build_holo() -> void:
	var island = w.island
	var spire: Vector3 = island._centre_of(island.SPIRE)
	var diamond := SphereMesh.new()
	diamond.radius = 5.0
	diamond.height = 10.0
	diamond.radial_segments = 4
	diamond.rings = 2
	spinner = _holo(diamond, Tex.holo_grid(), Color(1.0, 0.25, 0.75), 0.55, false, Vector3(126, 27, 154))
	(spinner.material_override as ShaderMaterial).set_shader_parameter("uv_scale", Vector2(2, 2))
	_holo(_quad(9.0, 28.0), Tex.holo_glyphs(rng), Color(0.25, 0.9, 1.0), 0.45, false, spire + Vector3(0, 88, 10.6))
	koi_centre = _nearest_market(Vector3(70, 0, 14)) + Vector3(0, 10, 0)
	koi = _holo(_quad(7.0, 7.0), Tex.holo_koi(rng), Color(1.0, 0.5, 0.2), 0.5, false, koi_centre)
	_holo(_quad(1.0, 1.0), Tex.holo_emblem(rng), Color(1.0, 0.3, 0.6), 0.4, true, Vector3(320, 52, 98)).scale = Vector3(40, 40, 1)
	_holo(_quad(1.0, 1.0), Tex.holo_glyphs(rng), Color(0.4, 1.0, 0.6), 0.4, true, Vector3(0, 10, 0)).scale = Vector3(3.5, 7, 1)


func _nearest_market(near: Vector3) -> Vector3:
	var best := near
	var best_d := INF
	for cell in w.island.stalls.markets:
		var c: Vector3 = w.island._centre_of(cell)
		if c.distance_to(near) < best_d:
			best_d = c.distance_to(near)
			best = c
	return best


func _animate_holo() -> void:
	spinner.rotation = Vector3(0.0, clock * 0.5, 0.0)
	# The koi swims a slow circle, nose first (its nose is the quad's -x side).
	var a := clock * 0.25
	var ahead := Vector3(-sin(a), 0.0, cos(a))
	koi.position = koi_centre + Vector3(cos(a), 0.15 * sin(clock * 1.3), sin(a)) * 7.0
	koi.basis = Basis(-ahead, Vector3.UP, (-ahead).cross(Vector3.UP))


# --- searchlights -----------------------------------------------------------------------

## Beams from the Spire's top and the tallest downtown towers, each leaning out and sweeping
## round at its own pace.
func _build_search() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 20.0
	cone.bottom_radius = 0.4
	cone.height = BEAM_LENGTH
	cone.radial_segments = 10
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = BEAM_SHADER
	m.set_shader_parameter("beam_length", BEAM_LENGTH)
	m.set_shader_parameter("strength", BEAM_STRENGTH)
	m.set_shader_parameter("fog_color", w.FOG)
	for top in _tallest_tops(BEAMS, 40.0):
		var pivot := Node3D.new()
		pivot.position = top + Vector3(0, 1.0, 0)
		var lean := Node3D.new()
		lean.rotation.x = rng.randf_range(0.35, 0.6)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = m
		mi.position.y = BEAM_LENGTH / 2.0
		lean.add_child(mi)
		pivot.add_child(lean)
		pivot.set_meta("speed", rng.randf_range(0.12, 0.22) * (1.0 if rng.randf() < 0.5 else -1.0))
		pivot.set_meta("phase", rng.randf() * TAU)
		add_child(pivot)
		beams.append(pivot)


## The tops of the `count` tallest downtown towers (the Spire first), at least `apart` metres apart.
func _tallest_tops(count: int, apart: float) -> Array[Vector3]:
	var parts: Array = w.island.towers.filter(func(p: Dictionary) -> bool: return p["kind"] != "fixture")
	parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["box"] as AABB).end.y > (b["box"] as AABB).end.y)
	var out: Array[Vector3] = []
	for p in parts:
		var box: AABB = p["box"]
		var top := Vector3(box.get_center().x, box.end.y, box.get_center().z)
		var clear := true
		for q in out:
			if Vector2(q.x - top.x, q.z - top.z).length() < apart:
				clear = false
		if clear:
			out.append(top)
		if out.size() >= count:
			break
	return out


# --- strobes ------------------------------------------------------------------------------

## One glow per aircraft (moved every frame), red lights on the tallest towers and a white
## strobe on the Spire (set once), and spare slots for aircraft thrusters.
func _build_strobe() -> void:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("fog_color", w.FOG)
	var tops := _tallest_tops(STROBE_TOWERS, 25.0)
	craft_count = w.island.craft.size()
	thruster_first = craft_count + tops.size()
	glows = Steam.pool(self, "Glows", QuadMesh.new(), thruster_first + THRUSTER_SLOTS, m)
	for n in craft_count:
		strobe_colours.append(Color(1.0, 0.95, 0.9, 1.0))
		glows.set_instance_custom_data(n, Color(1.1 + rng.randf() * 0.4, rng.randf(), 0.16, 0.0))
	for n in tops.size():
		var spire := n == 0
		glows.set_instance_transform(craft_count + n, Transform3D(Basis.from_scale(Vector3.ONE * 1.2), tops[n] + Vector3(0, 2.0, 0)))
		strobe_colours.append(Color(1.0, 1.0, 1.0, 1.0) if spire else Color(1.0, 0.12, 0.08, 0.9))
		glows.set_instance_custom_data(craft_count + n, Color(2.0, 0.0, 0.1, 0.0) if spire else Color(1.8, rng.randf(), 0.6, 0.0))
	for n in strobe_colours.size():
		glows.set_instance_color(n, strobe_colours[n])
	for n in THRUSTER_SLOTS:
		glows.set_instance_custom_data(thruster_first + n, Color(0.0, 0.0, 0.0, 0.0))


func _strobes() -> void:
	var island = w.island
	for n in craft_count:
		var c: Array = island.craft[n]
		var p: Vector3 = c[0] + c[1] * fposmod(island.clock * float(c[2]) + float(c[3]), float(c[4]))
		glows.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * 0.6), p + Vector3(0, -0.35, 0)))


# --- every frame ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	clock += delta
	var cam: Camera3D = (get_tree().get_meta("city_eye") if get_tree().has_meta("city_eye") else get_viewport().get_camera_3d())   # a home's city view (housing/window_view.gd)
	steam.tick(delta, cam.global_position if cam != null else Vector3.ZERO, cam != null and enabled["steam"])
	if enabled["vehicle"]:
		_vehicles(delta)
		jet.tick(delta, cam.global_position if cam != null else Vector3.ZERO)
	if enabled["strobe"]:
		_strobes()
	if enabled["holo"]:
		_animate_holo()
	if enabled["search"]:
		for b in beams:
			b.rotation.y = float(b.get_meta("phase")) + clock * float(b.get_meta("speed"))
	busy_usec += Time.get_ticks_usec() - started
