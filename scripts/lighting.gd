extends Node
## The grit pass's lighting plumbing (world.lighting, made in world.gd's _ready before the effects). It reads the
## finished world and never changes how it is built.
##
## - Per-pixel lights (LIGHTING HIGH): every frame the PIXEL_LIGHTS lights that matter most to the camera (nearest to
##   a point a few metres ahead of it, brighter lights counting nearer) are put into the shader globals gr_lp* /
##   gr_lc*. ps1.gdshader lights them per pixel (with the normal map and highlights) and leaves their share out of its
##   per-vertex loop, which still carries every other light. A light's share (w) eases from 1 to 0 as it nears the
##   cut, so lights hand over between the two paths without a pop. Candidates come from a 32 m grid over the island's
##   pool and the ward's 96; inside a bought home, from that home's live lights.
## - Materials: one walk over the built scene (and every mesh added later, through SceneTree.node_added) gives each
##   ps1.gdshader material its derived normal map (normals.gd) and its strengths by kind, and each scenery
##   material its grime (`grime`, and `grime_floor` from the lowest of its meshes). Signs and self-lit textures stay flat; vehicles,
##   characters, machines and effects get no grime and no grain.
## - The detail grain texture (gr_detail), painted once and cached in user://texcache/detail/.
## - Game.lighting_high switches gr_quality (LOW = the old per-vertex picture).

const Normals := preload("res://scripts/normals.gd")

const PIXEL_LIGHTS := 6        # slots in the shader (gr_lp0..5); keep in step with ps1.gdshader
const CELL := 32.0             # candidate grid
const REACH := 44.0            # lights further than this from the focus are not considered
const AHEAD := 6.0             # the focus sits this far in front of the camera
const BAND := 4.0              # score metres over which a light's per-pixel share eases out at the cut
const GROUND_KEYS := ["deck_tiles", "fl_yard", "kn_yard"]   # island material keys of ground (kn_dirt/kn_waste share kn_yard's)
const FLAT_PREFIXES := ["road_stripe", "screen_"]   # screen_: island.gd's LED walls (a picture is not a relief)
## Island keys whose surfaces shine more than their kind's gloss (3 Dec 2026: the avenues' rubbed bronze).
const GLOSS := {"dt_bronze": 0.42}
const DETAIL_SIZE := 256
const DETAIL_VERSION := "1"
const DETAIL_CACHE := "user://texcache/detail/"

# Strengths by kind: [normal_strength, detail, gloss].
const KIND_GROUND := [0.9, 0.8, 0.0]
const KIND_WALL := [1.0, 1.0, 0.12]
const KIND_SMALL := [0.55, 0.7, 0.10]       # 64 px and smaller textures: their texels are big, so softer bumps
const KIND_INTERIOR := [0.8, 0.6, 0.15]

var w                            # the world
var pos := PackedVector3Array()  # candidate pool: island lights then the ward's
var col := PackedVector3Array()
var grid := {}                   # Vector2i -> PackedInt32Array
var pool_size := -1
var quality := -1.0
var walk_usec := 0
var materials_done := {}         # ShaderMaterial -> true
var floors := {}                 # ShaderMaterial -> lowest y of the scenery drawn with it
var grime_off := {}              # ShaderMaterial -> true once a moving or indoor mesh uses it
var flat_cache := {}             # textures that get no normal map (see _flat_tex)
var gloss_cache := {}            # texture -> gloss for the island keys in GLOSS (see _gloss_tex)
var window_cache := {}           # building-face textures whose windows come and go (see _window_tex)
var pending: Array = []          # meshes added since the last frame
var picked: Array = []           # for the readout and tests: [[pos, col, share], ...]
var shader: Shader


func setup(world) -> void:
	w = world
	shader = w.SHADER
	_detail()
	_apply_quality(true)
	var t0 := Time.get_ticks_usec()
	_walk(w.get_parent() if w.get_parent() != null else w)
	walk_usec = Time.get_ticks_usec() - t0
	get_tree().node_added.connect(_on_added)
	if OS.get_environment("LOWLIGHT_GRIT_STATS") == "1":
		print("GRIT walk %.2f s, materials %d, normal maps made %d read %d (%.2f s)" % [walk_usec / 1e6,
			materials_done.size(), Normals.made, Normals.read, Normals.usec / 1e6])


func _process(_delta: float) -> void:
	_apply_quality(false)
	if not pending.is_empty():
		var batch := pending
		pending = []
		for n in batch:
			if is_instance_valid(n) and n.is_inside_tree():
				_mesh(n)
	_pick()


func _apply_quality(force: bool) -> void:
	var q := 1.0 if Game.lighting_high else 0.0
	if q == quality and not force:
		return
	quality = q
	RenderingServer.global_shader_parameter_set("gr_quality", q)
	if q < 0.5:
		_clear_slots()


func _clear_slots() -> void:
	for i in PIXEL_LIGHTS:
		RenderingServer.global_shader_parameter_set("gr_lp%d" % i, Vector4.ZERO)
		RenderingServer.global_shader_parameter_set("gr_lc%d" % i, Vector4.ZERO)
	picked = []


# --- the per-pixel lights -------------------------------------------------------------------

func _rebuild_pool() -> void:
	pos = PackedVector3Array()
	col = PackedVector3Array()
	if w.island != null:
		pos.append_array(PackedVector3Array(w.island.lights_pos))
		col.append_array(PackedVector3Array(w.island.lights_col))
	pos.append_array(PackedVector3Array(w.light_pos))
	col.append_array(PackedVector3Array(w.light_col))
	grid = {}
	for i in pos.size():
		var k := Vector2i(floori(pos[i].x / CELL), floori(pos[i].z / CELL))
		if not grid.has(k):
			grid[k] = PackedInt32Array()
		grid[k].append(i)
	pool_size = _pool_count()


func _pool_count() -> int:
	return (w.island.lights_pos.size() if w.island != null else 0) + w.light_pos.size()


func _pick() -> void:
	if quality < 0.5:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var focus := eye - cam.global_basis.z * AHEAD
	var cand: Array = []   # [score, pos, col]
	var home := _home_lights()
	if home.is_empty():
		if _pool_count() != pool_size:
			_rebuild_pool()
		var c0 := Vector2i(floori((focus.x - REACH) / CELL), floori((focus.z - REACH) / CELL))
		var c1 := Vector2i(floori((focus.x + REACH) / CELL), floori((focus.z + REACH) / CELL))
		for x in range(c0.x, c1.x + 1):
			for z in range(c0.y, c1.y + 1):
				var ids = grid.get(Vector2i(x, z))
				if ids == null:
					continue
				for i in ids:
					var d := focus.distance_to(pos[i])
					if d < REACH:
						cand.append([_score(d, col[i]), pos[i], col[i]])
	else:
		for l in home:
			cand.append([_score(focus.distance_to(l[0]), l[1]), l[0], l[1]])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cut: float = cand[PIXEL_LIGHTS][0] if cand.size() > PIXEL_LIGHTS else INF
	picked = []
	for i in PIXEL_LIGHTS:
		if i < cand.size():
			var share := clampf((cut - float(cand[i][0])) / BAND, 0.0, 1.0)
			var p: Vector3 = cand[i][1]
			var c: Vector3 = cand[i][2]
			RenderingServer.global_shader_parameter_set("gr_lp%d" % i, Vector4(p.x, p.y, p.z, share))
			RenderingServer.global_shader_parameter_set("gr_lc%d" % i, Vector4(c.x, c.y, c.z, 0.0))
			picked.append([p, c, share])
		else:
			RenderingServer.global_shader_parameter_set("gr_lp%d" % i, Vector4.ZERO)


## Brighter lights count as nearer: a lamp's pool matters more than a dim sign's glow.
func _score(d: float, c: Vector3) -> float:
	return d / sqrt(clampf(maxf(c.x, maxf(c.y, c.z)), 0.15, 4.0))


## Inside a bought home: its live lights as [[pos, col], ...]; empty on the street.
func _home_lights() -> Array:
	var housing: Node = w.get_node_or_null("Housing")
	if housing == null or str(housing.get("inside_id")) == "":
		return []
	var place = housing.places.get(housing.inside_id)
	if place == null:
		return []
	var lp = place.get("live_pos", place.get("light_pos", []))
	var lc = place.get("live_col", place.get("light_col", []))
	var n := int(place.get("live_n", place.get("light_n", 0)))
	var out: Array = []
	for i in mini(n, mini(lp.size(), lc.size())):
		out.append([lp[i], lc[i]])
	return out


# --- materials ------------------------------------------------------------------------------

func _on_added(n: Node) -> void:
	if n is MeshInstance3D:
		pending.append(n)


func _walk(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		_mesh(n)


## Kinds: scenery meshes get grime and grain; anything that moves (vehicles, the body, machines, effects) only the
## normal map. The penthouse and bought homes are indoors: no grime.
func _mesh(mi: MeshInstance3D) -> void:
	var m := mi.material_override as ShaderMaterial
	if m == null or (m.shader != shader and m.shader != w.SHADER_CUT):
		return
	var moving := _moving(mi)
	var inside := _indoors(mi)
	# Grime per material: on while every mesh drawn with it is still scenery; floor = their lowest point.
	var lowest := (mi.global_transform * mi.get_aabb()).position.y
	if moving or inside:
		grime_off[m] = true
		m.set_shader_parameter("grime", 0.0)
	elif not grime_off.has(m):
		var floor_y: float = minf(float(floors.get(m, INF)), lowest)
		floors[m] = floor_y
		m.set_shader_parameter("grime", 1.0)
		m.set_shader_parameter("grime_floor", floor_y)
	if materials_done.has(m):
		return
	materials_done[m] = true
	var tex = m.get_shader_parameter("albedo_tex")
	if _window_tex().get(tex, false):
		m.set_shader_parameter("windows", 1.0)    # rooms' lights go on and off over time (ps1_body `window_on`)
		m.set_shader_parameter("window_shift", float(OS.get_environment("LOWLIGHT_WINDOW_SHIFT")))
	var emission = m.get_shader_parameter("emission")
	if not (tex is Texture2D) or (emission != null and float(emission) > 0.5) or (tex is ImageTexture and w.sign_tex.has(tex)) or _flat_tex().has(tex):
		return   # self-lit surfaces stay flat
	var kind: Array = KIND_SMALL if (tex as Texture2D).get_width() < 256 else KIND_WALL
	if _ground(tex):
		kind = KIND_GROUND
	elif inside:
		kind = KIND_INTERIOR
	var nmap := Normals.for_texture(tex)
	if nmap != null:
		m.set_shader_parameter("normal_tex", nmap)
		m.set_shader_parameter("normal_strength", kind[0])
	if not moving:
		m.set_shader_parameter("detail", kind[1])
	m.set_shader_parameter("gloss", float(_gloss_tex().get(tex, kind[2])))


## Textures that stay flat besides signs and self-lit ones: the island's keys starting with FLAT_PREFIXES (the
## road and deck edge stripes).
func _flat_tex() -> Dictionary:
	if flat_cache.is_empty() and w.island != null:
		flat_cache[null] = true
		for key in w.island.defs:
			for pre in FLAT_PREFIXES:
				if str(key).begins_with(pre):
					flat_cache[w.island.defs[key]["tex"]] = true
	return flat_cache


## Textures of the island keys in GLOSS -> their gloss.
func _gloss_tex() -> Dictionary:
	if gloss_cache.is_empty() and w.island != null:
		gloss_cache[null] = 0.0
		for key in GLOSS:
			if w.island.defs.has(key):
				gloss_cache[w.island.defs[key]["tex"]] = GLOSS[key]
	return gloss_cache


## The building faces whose lit windows come and go (every island facade but the screen wall; the ward's are the same
## textures). `LOWLIGHT_WINDOWS=off` leaves them steady.
func _window_tex() -> Dictionary:
	if window_cache.is_empty() and w.island != null:
		window_cache[null] = false
		if OS.get_environment("LOWLIGHT_WINDOWS") == "off":
			return window_cache
		var screens = w.island.defs.get("screens", {}).get("tex")
		for key in w.island.defs:
			var t = w.island.defs[key]["tex"]
			if str(key).begins_with("facade") and t != screens:
				window_cache[t] = true
		for t in w.wall_tex:
			window_cache[t] = true
	return window_cache


func _ground(tex) -> bool:
	return ground_textures(w).has(tex)


## The ground's textures (road, paving, the Crown's deck tiles, the districts' yards): wet in the rain (vfx.gd) and
## given the ground's strengths here. A new ground texture goes in GROUND_KEYS (an island material key) or here.
static func ground_textures(world) -> Array:
	var out: Array = [world.tex_road, world.tex_paving]
	if world.island != null:
		for key in GROUND_KEYS:
			if world.island.defs.has(key):
				out.append(world.island.defs[key]["tex"])
	return out


func _moving(n: Node) -> bool:
	var p := n
	while p != null and p != w:
		if p is CharacterBody3D or p is RigidBody3D or p is Skeleton3D:
			return true
		if p == w.get("combat") or p == w.get("strays") or p == w.get("foot") or p == w.get("vfx"):
			return true
		p = p.get_parent()
	return p == null   # outside the world (the player's body, a viewport elsewhere)


func _indoors(n: Node3D) -> bool:
	var p: Node = n
	while p != null and p != w:
		if p.name == &"Housing":
			return true
		p = p.get_parent()
	return w.indoors(n.global_position) or w.indoors((n.global_transform * (n as MeshInstance3D).get_aabb()).get_center())


# --- the detail grain -------------------------------------------------------------------------

## A tiling grain around mid grey: concrete pores, a coarser mottle and fine scratches. Painted once, cached.
func _detail() -> void:
	var path := DETAIL_CACHE + "grain_" + DETAIL_VERSION + ".png"
	var img: Image = null
	if FileAccess.file_exists(path):
		img = Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null or img.is_empty():
		img = _paint_grain()
		DirAccess.make_dir_recursive_absolute(DETAIL_CACHE)
		img.save_png(path)
	img.generate_mipmaps()
	RenderingServer.global_shader_parameter_set("gr_detail", ImageTexture.create_from_image(img))


static func _paint_grain() -> Image:
	var fine := FastNoiseLite.new()
	fine.seed = 7101
	fine.noise_type = FastNoiseLite.TYPE_VALUE
	fine.frequency = 0.35
	var coarse := FastNoiseLite.new()
	coarse.seed = 7102
	coarse.noise_type = FastNoiseLite.TYPE_CELLULAR
	coarse.frequency = 0.03
	var a := fine.get_seamless_image(DETAIL_SIZE, DETAIL_SIZE)
	var b := coarse.get_seamless_image(DETAIL_SIZE, DETAIL_SIZE)
	var img := Image.create(DETAIL_SIZE, DETAIL_SIZE, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7103
	for y in DETAIL_SIZE:
		for x in DETAIL_SIZE:
			var v := 0.5 + (a.get_pixel(x, y).r - 0.5) * 0.55 + (b.get_pixel(x, y).r - 0.5) * 0.35
			if rng.randf() < 0.025:
				v -= 0.18   # a pore
			img.set_pixel(x, y, Color(v, v, v))
	# Fine scratches: short straight runs a shade darker or lighter, wrapping round the tile.
	for s in 70:
		var p := Vector2(rng.randf() * DETAIL_SIZE, rng.randf() * DETAIL_SIZE)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var dv := -0.12 if rng.randf() < 0.7 else 0.1
		for t in rng.randi_range(8, 40):
			var q := p + dir * t
			var x := posmod(int(q.x), DETAIL_SIZE)
			var y := posmod(int(q.y), DETAIL_SIZE)
			var c := img.get_pixel(x, y).r + dv
			img.set_pixel(x, y, Color(c, c, c))
	img.convert(Image.FORMAT_RGBA8)
	return img
