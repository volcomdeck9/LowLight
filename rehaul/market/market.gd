extends Node3D
## THE REHAUL TEST PIECE: Kiln's night market rebuilt with Godot's own lighting (real lights, shadows, wet reflections,
## fog) and modelled props, to compare with the market in the game. Nothing in the game loads this; open market.tscn
## and press F6. Walk: WASD or left stick, look: mouse or right stick, Shift / LB hurry, Esc frees the mouse.
## The models and the lights' places come from source/build.py (Blender), the materials from source/textures.py; this
## script gives every material name its look (`_look`), places the lights, steam, people and walls, and sets the air.
## Pictures: SLICE_SHOTS=<file of name|x,y,z|at x,y,z|fov lines> SLICE_OUT=<folder> saves each and quits.

const DIR := "res://rehaul/market/"
const People := preload("res://scripts/people.gd")
const PS1 := preload("res://shaders/ps1.gdshader")
## Tiling materials: texture set, metres a tile covers, tint, normal strength, roughness scale.
const TILED := {
	"paving": ["paving", 4.0, "ffffff", 1.0, 1.0], "asphalt": ["asphalt", 4.0, "ffffff", 1.0, 1.0],
	"concrete": ["concrete", 4.0, "ffffff", 1.0, 1.0], "plaster": ["plaster", 4.0, "c8c0b4", 1.0, 1.0],
	"planks": ["planks", 1.4, "ffffff", 0.7, 1.15], "planks_green": ["planks_green", 1.4, "ffffff", 0.7, 1.15],
	"planks_red": ["planks_red", 1.4, "ffffff", 0.7, 1.15], "timber": ["timber", 0.9, "ffffff", 1.0, 0.9],
	"steel": ["steel", 1.0, "ffffff", 0.7, 1.0], "steel_dark": ["steel", 1.0, "4a4a4c", 0.7, 1.25],
	"iron": ["steel", 0.7, "2b2a29", 1.0, 1.7], "brass": ["steel", 0.6, "d8a850", 0.7, 1.0],
	"corrugated": ["corrugated", 2.0, "ffffff", 1.0, 1.0], "tile": ["tile", 1.0, "ffffff", 1.0, 1.0],
	"tile_dark": ["tile", 1.4, "6f8078", 1.0, 1.2], "canvas_red": ["canvas_red", 2.0, "ffffff", 0.7, 1.0],
	"canvas_teal": ["canvas_teal", 2.0, "ffffff", 0.7, 1.0], "canvas_tan": ["canvas_tan", 2.0, "ffffff", 0.7, 1.0],
	"cardboard": ["cardboard", 1.0, "ffffff", 1.0, 1.0], "tape": ["cardboard", 0.5, "e8c890", 0.3, 0.4],
	"ice": ["ice", 0.6, "ffffff", 1.0, 1.0], "wicker": ["wicker", 0.5, "ffffff", 1.0, 1.0], "sack": ["cloth", 0.5, "8a7452", 1.6, 1.0],
	"paint_dark": ["paintmetal", 1.1, "22262a", 1.0, 1.0], "paint_red": ["paintmetal", 1.1, "6b1712", 1.0, 1.0],
	"paint_teal": ["paintmetal", 1.1, "1e4a48", 1.0, 1.0], "paint_grey": ["paintmetal", 1.3, "5a5e5e", 1.0, 1.0],
	"paint_white": ["paintmetal", 1.1, "a8a89e", 1.0, 1.0], "lacquer_red": ["timber", 1.1, "ff5a3c", 0.5, 0.45],
	"wash_a": ["cloth", 0.5, "8a8c88", 1.0, 1.0], "wash_b": ["cloth", 0.5, "33485e", 1.0, 1.0],
	"wash_c": ["cloth", 0.5, "7a3028", 1.0, 1.0], "wash_d": ["cloth", 0.5, "a08a58", 1.0, 1.0],
	"tassel": ["cloth", 0.3, "8c1a10", 1.0, 1.0], "roadpaint": ["paintmetal", 1.5, "80806f", 0.6, 1.3],
	"fish": ["fish", 0.0, "ffffff", 1.0, 1.0], "fish_red": ["fish", 0.0, "ff8a70", 1.0, 1.0],
	"f_orange": ["skin", 0.3, "e87a18", 0.8, 0.9], "f_red": ["skin", 0.3, "a81c14", 0.4, 0.5], "f_green": ["skin", 0.3, "5f8a24", 0.4, 0.7],
	"f_melon": ["skin", 0.4, "3f6a34", 0.8, 0.9], "f_purple": ["skin", 0.3, "35183c", 0.3, 0.4], "f_yellow": ["skin", 0.3, "dcae2c", 0.5, 0.7],
	"f_leaf": ["skin", 0.2, "7d9c48", 1.6, 1.1], "f_pink": ["skin", 0.2, "b83a5c", 1.4, 0.9], "f_white": ["skin", 0.3, "ddd6c0", 0.4, 0.8],
	"meat_a": ["skin", 0.15, "6a2c16", 1.6, 0.6], "meat_b": ["skin", 0.15, "8c4a20", 1.6, 0.6], "noodles": ["wicker", 0.09, "fff0c0", 1.6, 0.5],
	"tea_a": ["skin", 0.05, "3a2a18", 2.0, 1.6], "tea_b": ["skin", 0.05, "4e5a2c", 2.0, 1.6], "tea_c": ["skin", 0.05, "8c3a1a", 2.0, 1.6],
	"tea_d": ["skin", 0.05, "b8923c", 2.0, 1.6], "tea_e": ["skin", 0.05, "2a1712", 2.0, 1.6],
	"herb_a": ["skin", 0.12, "55602f", 2.0, 1.6], "herb_b": ["skin", 0.12, "6c4a2c", 2.0, 1.6],
}
## Plain ones: colour, roughness, metal.
const PLAIN := {
	"dark": ["0a0a0a", 0.9, 0.0], "rubber": ["0b0b0c", 0.6, 0.0], "lacquer": ["0d0807", 0.22, 0.0], "ceramic": ["d8d4c6", 0.16, 0.0],
	"ceramic_blue": ["4a6c94", 0.16, 0.0], "chop": ["8a5a2c", 0.6, 0.0], "broth": ["7a3c12", 0.08, 0.0], "lid": ["7a1410", 0.35, 0.2],
	"shade": ["1c3a34", 0.25, 0.1], "shade_green": ["1f4a3c", 0.25, 0.1], "vinyl_red": ["7a120e", 0.28, 0.0], "vinyl_teal": ["14504c", 0.28, 0.0],
	"plastic_blue": ["17407c", 0.42, 0.0], "plastic_white": ["b4b4aa", 0.45, 0.0], "plastic_red": ["941c14", 0.42, 0.0],
	"plastic_grey": ["6a6a62", 0.5, 0.0], "plastic_dark": ["18191b", 0.42, 0.0], "pcb": ["0f4a2a", 0.35, 0.0], "cable_red": ["8c1812", 0.45, 0.0],
	"cable_yel": ["b88a14", 0.45, 0.0], "fin": ["3c4448", 0.3, 0.0], "eye": ["050505", 0.05, 0.0], "tag": ["d8cfae", 0.8, 0.0], "dial": ["d8d4c4", 0.3, 0.0],
	"label_a": ["b8301c", 0.6, 0.0], "label_b": ["d8c89a", 0.6, 0.0], "label_c": ["1f4c58", 0.6, 0.0], "blister_a": ["b83a1c", 0.2, 0.0],
	"blister_b": ["2c6c8c", 0.2, 0.0], "window_off": ["07090c", 0.08, 0.0], "bag": ["0a0a0b", 0.26, 0.0],
}
## Self-lit: texture ("" for a plain colour), colour, strength.
const LIT := {
	"bulb": ["", "ffd49a", 9.0], "lamp_sodium": ["", "ffb060", 7.0], "tube_cold": ["", "dcf0ff", 2.6], "crt_a": ["crt_a", "ffffff", 2.2],
	"crt_b": ["crt_b", "ffffff", 2.2], "crt_c": ["crt_c", "ffffff", 2.2], "shade_in": ["", "ffd8a4", 0.9],
	"lantern_0": ["lantern_0", "ffffff", 1.25], "lantern_1": ["lantern_1", "ffffff", 1.0],
	"sign_0": ["sign_0", "ffffff", 1.25], "sign_1": ["sign_1", "ffe8c8", 0.55], "sign_2": ["sign_2", "ffffff", 1.5], "sign_3": ["sign_3", "ffffff", 0.95],
	"sign_4": ["sign_4", "e8f0ff", 0.5], "blade_0": ["blade_0", "ffffff", 1.4], "blade_1": ["blade_1", "ffffff", 1.6], "blade_2": ["blade_2", "ffffff", 0.5],
	"blade_3": ["blade_3", "ffffff", 1.0], "window_0": ["window_0", "ffffff", 0.75], "window_1": ["window_1", "ffffff", 0.55],
	"window_2": ["window_2", "ffffff", 0.7], "window_3": ["window_3", "ffffff", 0.7],
}
## Pictures that light falls on: roughness, how much light comes through (cloth).
const PRINT := {"gate": [0.35, 0.0], "noren_0": [0.9, 0.5], "noren_1": [0.9, 0.5], "noren_2": [0.9, 0.5], "menu_0": [0.6, 0.0], "menu_1": [0.8, 0.0],
	"menu_2": [0.6, 0.0], "menu_3": [0.6, 0.0], "poster_0": [0.8, 0.0], "poster_1": [0.8, 0.0], "poster_2": [0.8, 0.0], "poster_3": [0.8, 0.0]}
const GLASS := {"glass": "dfeaea", "glass_green": "2f6a3c", "glass_brown": "5a2c10", "glass_amber": "a8661c"}
const LIGHT_K := 1.0          # every light's energy times this

## people.gd only asks its world for a material; the slice gives the bodies Godot's own afterwards.
class Stand:
	const SIGN_LIGHTS := 64
	func mat(tex: Texture2D) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = PS1
		m.set_shader_parameter("albedo_tex", tex)
		return m

var _mats := {}
var _walkers: Array = []      # [node, direction along z, speed]
var _body: CharacterBody3D
var _cam: Camera3D
var _head := Vector3(0.0, 1.62, 0.0)
var _pitch := 0.0
var _bob := 0.0
var _shots: Array = []
var _shot := -1
var _wait := 0
var env: Environment


func _ready() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "models/market.json"))
	var model: Node3D = (load(DIR + "models/market.glb") as PackedScene).instantiate()
	add_child(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, look(was.resource_name if was != null else "concrete"))
		if mi.name.begins_with("lantern"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = 2      # the lights that stand for the lanterns do not fall on the lanterns
	_air()
	for l: Dictionary in plan["lights"]:
		_light(l)
	for s: Dictionary in plan["steam"]:
		_steam(_v(s["p"]), float(s["s"]))
	_walls(plan["boxes"])
	_people(plan["people"])
	_player()
	var list := OS.get_environment("SLICE_SHOTS")
	if list != "":
		for line in FileAccess.get_file_as_string(list).split("\n", false):
			_shots.append(line.split("|"))
		_shot = 0
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# --- materials ---------------------------------------------------------------------------------

func _tex(n: String) -> Texture2D:
	return load(DIR + "textures/%s.png" % n)


func look(n: String) -> Material:
	if not _mats.has(n):
		_mats[n] = _look(n)
	return _mats[n]


## One material by name: tiling, plain, self-lit, printed or glass (the tables above).
func _look(n: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if TILED.has(n):
		var t: Array = TILED[n]
		m.albedo_texture = _tex(t[0] + "_c")
		m.albedo_color = Color(t[2])
		m.normal_enabled = true
		m.normal_texture = _tex(t[0] + "_n")
		m.normal_scale = t[3]
		var orm := _tex(t[0] + "_o")
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = t[4]
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		if float(t[1]) > 0.0:
			m.uv1_scale = Vector3.ONE / float(t[1])
		if n.begins_with("canvas") or n.begins_with("wash"):
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.backlight_enabled = true
			m.backlight = m.albedo_color * 0.28
		if n.begins_with("f_") or n == "ice":
			m.rim_enabled = n != "ice"
			m.rim = 0.25
			m.rim_tint = 0.7
	elif n == "coal":
		m.albedo_texture = _tex("coal_c")
		m.emission_enabled = true
		m.emission_texture = _tex("coal_e")
		m.emission_energy_multiplier = 4.0
		m.uv1_scale = Vector3.ONE * 3.0
	elif PLAIN.has(n):
		m.albedo_color = Color(PLAIN[n][0])
		m.roughness = PLAIN[n][1]
		m.metallic = PLAIN[n][2]
		if n.begins_with("ceramic"):
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
			m.clearcoat_roughness = 0.1
	elif LIT.has(n):
		var c := Color(LIT[n][1])
		m.albedo_color = c * 0.35
		m.emission_enabled = true
		m.emission = c if LIT[n][0] == "" else Color.BLACK
		m.emission_energy_multiplier = LIT[n][2]
		m.roughness = 0.35
		if LIT[n][0] != "":
			m.albedo_color = Color(0.4, 0.4, 0.4)
			m.albedo_texture = _tex(LIT[n][0])
			m.emission_texture = m.albedo_texture
		if n == "shade_in":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif PRINT.has(n):
		m.albedo_texture = _tex(n)
		m.roughness = PRINT[n][0]
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if PRINT[n][1] > 0.0:
			m.backlight_enabled = true
			m.backlight = Color(1, 0.8, 0.6) * float(PRINT[n][1]) * 0.4
	elif GLASS.has(n):
		m.albedo_color = Color(Color(GLASS[n]), 0.16 if n == "glass" else 0.72)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic_specular = 0.7
	else:
		push_warning("market: no look for material " + n)
	return m


# --- light and air -----------------------------------------------------------------------------

func _air() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.020, 0.018, 0.030)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.50, 0.66)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.45
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.42
	env.glow_bloom = 0.03
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.4
	env.ssao_light_affect = 0.25
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 1.0
	env.ssr_enabled = true
	env.ssr_max_steps = 400
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.6
	env.ssr_depth_tolerance = 0.25
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.013
	env.volumetric_fog_albedo = Color(0.82, 0.84, 0.92)
	env.volumetric_fog_emission = Color(0.010, 0.011, 0.018)
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_ambient_inject = 0.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.positional_shadow_atlas_size = 8192
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	# What the wet ground and the metal show where the screen itself has no answer: one probe a stretch of lane.
	for i in 3:
		var pr := ReflectionProbe.new()
		pr.position = Vector3(0.0, 2.2, -5.0 - 13.0 * i)
		pr.size = Vector3(15.0, 9.0, 15.0)
		pr.box_projection = true
		pr.interior = true
		pr.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		pr.max_distance = 40.0
		pr.intensity = 0.8
		add_child(pr)


func _light(d: Dictionary) -> void:
	var l: Light3D
	if d["k"] == "spot":
		var s := SpotLight3D.new()
		s.spot_range = d["r"]
		s.spot_angle = d["a"]
		s.spot_angle_attenuation = 0.8
		s.spot_attenuation = 1.1
		l = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = d["r"]
		o.omni_attenuation = 1.25
		o.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
		l = o
	l.light_color = Color(d["c"][0], d["c"][1], d["c"][2])
	l.light_energy = float(d["e"]) * LIGHT_K
	l.light_size = d["z"]
	l.light_volumetric_fog_energy = {"lane": 0.35, "fill": 0.12, "leak": 0.3, "spot": 0.8}.get(d["k"], 0.6)
	l.light_specular = {"lane": 0.25, "fill": 0.0, "leak": 0.0, "spot": 0.45}.get(d["k"], 0.5)
	if d["k"] == "lane" or d["k"] == "fill":
		l.light_cull_mask = 1
	l.shadow_enabled = d["s"]
	l.shadow_bias = 0.04
	l.shadow_normal_bias = 1.0
	l.shadow_blur = 1.4
	l.distance_fade_enabled = true      # far lamps keep their light but stop casting shadows
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 10.0
	l.distance_fade_shadow = 17.0
	add_child(l)
	l.position = _v(d["p"])
	if d["to"] != null:
		var at := _v(d["to"])
		var up := Vector3.UP if absf((at - l.position).normalized().y) < 0.95 else Vector3.RIGHT
		l.look_at_from_position(l.position, at, up)


## Steam off a pot or a grill: soft sprites that rise, spread and thin out, lit by the lamps they pass.
func _steam(at: Vector3, strength: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = int(20 + 22 * strength)
	p.lifetime = 3.2
	p.preprocess = 6.0
	p.randomness = 0.5
	p.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 5, 4))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.10
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0.05, 0.06, 0.03)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -14.0
	pm.angular_velocity_max = 14.0
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.22))
	grow.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = grow
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.15, Color(1, 1, 1, 0.20 * strength))
	g.add_point(0.55, Color(1, 1, 1, 0.09 * strength))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.95
	q.material = look_steam()
	p.draw_pass_1 = q
	add_child(p)
	p.position = at


func look_steam() -> StandardMaterial3D:
	if _mats.has("_steam"):
		return _mats["_steam"]
	var n := 128
	var noise := FastNoiseLite.new()
	noise.frequency = 0.028
	noise.fractal_octaves = 4
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * clampf(0.55 + noise.get_noise_2d(x, y) * 1.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.roughness = 1.0
	m.backlight_enabled = true
	m.backlight = Color(0.8, 0.8, 0.8)
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.35
	_mats["_steam"] = m
	return m


# --- people, walls, the walker -------------------------------------------------------------------

func _people(list: Array) -> void:
	if not People.available():
		return
	var maker = People.new(Stand.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for d: Dictionary in list:
		var who: Dictionary = maker.person(rng)
		while who["outfit"].contains("scrubs") or who["outfit"].contains("guard") or who["outfit"].contains("flight"):
			(who["model"] as Node).free()      # market clothes only
			who = maker.person(rng)
		var model: Node3D = who["model"]
		var skel: Skeleton3D = model.get_node("Skeleton3D")
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var old := mi.material_override as ShaderMaterial
			var m := StandardMaterial3D.new()
			m.albedo_texture = old.get_shader_parameter("albedo_tex")
			var t = old.get_shader_parameter("tint")
			m.albedo_color = t if t is Color else Color.WHITE
			m.roughness = 0.78
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mi.material_override = m
		var holder := Node3D.new()
		add_child(holder)
		holder.add_child(model)
		var tall := 0.0
		var low := INF
		for b in skel.get_bone_count():
			var y := skel.get_bone_global_rest(b).origin.y
			tall = maxf(tall, y)
			low = minf(low, y)
		var s := (1.62 if who["sex"] == "f" else 1.74) / maxf(tall - low, 0.01) * rng.randf_range(0.97, 1.03)
		model.scale = Vector3.ONE * s
		holder.position = _v(d["p"])
		holder.rotation.y = deg_to_rad(180.0 + float(d["f"]))
		var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		if d["a"] == "walk":
			var i: int = People.walk_choices(who["sex"])[0]
			anim.play("walk_%d" % i)
			anim.seek(rng.randf() * anim.current_animation_length, true)
			var pace := float((who["walks"][i] as Animation).get_meta("speed", 1.2)) * s
			_walkers.append([holder, -1.0 if absf(float(d["f"])) < 90.0 else 1.0, pace])
		else:
			var calm := ["stand", "pose_pk_m_idle" if who["sex"] == "m" else "pose_pk_f_idle", "pose_pk_g_weight_shift", "pose_pk_sad_idle", "pose_pk_g_lengthy_head_nod"]
			var pick: String = calm[rng.randi() % calm.size()]
			anim.play(pick if anim.has_animation(pick) else "stand")
			anim.seek(rng.randf() * anim.current_animation_length, true)
		_ground(model, skel, anim)


## Feet on the floor: the clips stand at their own height, so the lowest foot over a stride is measured.
func _ground(model: Node3D, skel: Skeleton3D, anim: AnimationPlayer) -> void:
	var at := anim.current_animation_position
	var low := INF
	for i in 12:
		anim.seek(anim.current_animation_length * i / 12.0, true)
		for b in skel.get_bone_count():
			low = minf(low, (model.transform * skel.transform * skel.get_bone_global_pose(b)).origin.y)
	model.position.y -= low
	anim.seek(at, true)


func _walls(list: Array) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var add := func(p: Vector3, size: Vector3) -> void:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		c.shape = b
		body.add_child(c)
		c.position = p
	add.call(Vector3(0, -0.5, -20), Vector3(40, 1, 60))
	add.call(Vector3(0, 2, 1.7), Vector3(40, 6, 0.2))       # the kerb: the street is only scenery
	for b: Dictionary in list:
		add.call(_v(b["p"]), _v(b["d"]))


func _player() -> void:
	_body = CharacterBody3D.new()
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.75
	c.shape = cap
	c.position.y = 0.9
	_body.add_child(c)
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(_body)
	_body.position = Vector3(0.0, 0.05, 1.0)
	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.near = 0.05
	_cam.far = 120.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn(event.relative * 0.0022)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _turn(by: Vector2) -> void:
	_body.rotation.y -= by.x
	_pitch = clampf(_pitch - by.y, -1.35, 1.35)


func _physics_process(delta: float) -> void:
	var want := Input.get_vector("move_left", "move_right", "walk_forward", "walk_back")
	var pace := 4.6 if Input.is_action_pressed("sprint") else 2.3
	var goal := _body.basis * Vector3(want.x, 0.0, want.y) * pace
	var v := _body.velocity
	v.x = move_toward(v.x, goal.x, (13.0 if want != Vector2.ZERO else 17.0) * delta)
	v.z = move_toward(v.z, goal.z, (13.0 if want != Vector2.ZERO else 17.0) * delta)
	v.y = -0.5 if _body.is_on_floor() else v.y - 18.0 * delta
	_body.velocity = v
	_body.move_and_slide()


func _process(delta: float) -> void:
	for w: Array in _walkers:
		var n: Node3D = w[0]
		if _shot < 0:
			n.position.z += float(w[1]) * float(w[2]) * delta
			if n.position.z < -38.0 or n.position.z > 0.6:   # turn round at the ends of the lane
				n.position.z = clampf(n.position.z, -38.0, 0.6)
				w[1] = -float(w[1])
				n.rotation.y += PI
	if _shot >= 0:
		_picture()
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_turn(stick * stick.length() * 2.6 * delta)
	var speed := Vector2(_body.velocity.x, _body.velocity.z).length()
	_bob += speed * delta * 2.1
	var lift := sin(_bob * 2.0) * 0.012 * minf(speed / 2.3, 1.0)
	_cam.global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _body.rotation.y, 0.0)),
		_body.get_global_transform_interpolated().origin + _head + Vector3(0.0, lift, 0.0))


func _picture() -> void:
	if _shot >= _shots.size():
		get_tree().quit()
		return
	var s: PackedStringArray = _shots[_shot]
	var e := s[1].split_floats(",")
	var a := s[2].split_floats(",")
	_cam.fov = float(s[3])
	_cam.look_at_from_position(Vector3(e[0], e[1], e[2]), Vector3(a[0], a[1], a[2]))
	_wait += 1
	if _wait >= (16 if _shot == 0 else 8):
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SLICE_OUT") + "/" + s[0] + ".png")
		print("SHOT ", s[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		_wait = 0
		_shot += 1
