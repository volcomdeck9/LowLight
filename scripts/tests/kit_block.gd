extends Node3D
## TRY (16 Dec 2026, branch try/psx-kit-test): a free building kit and a free PS1 shader plugin on one small block,
## outside the game. Findings: KIT_TRY.md. Nothing in the game loads this scene, and the plugin is not enabled in
## project.godot (its six shader globals are added here at run time, so project.godot is untouched).
## The kit is seven models of Kenney's city starter kit (CC0; models/kits/kenney_city/LICENSE.txt), scaled 14 times.
## Run: `godot --path . res://scenes/tests/kit_block.tscn` (or open the scene in the editor and press F6).
## Keys 1-4 (pad: D-pad left / right) switch the look:
##   1 "psx"      the kit through addons/psx_visuals_gd4 as it ships (its own material swap and dither layer, its
##                default settings, fog set to the game's smog), lit by Godot light nodes (it has no other way)
##   2 "lowlight" the kit through the game's shaders/ps1.gdshader, clean (what world.mat() makes), lit by a light list
##   3 "retro"    the same with the game's own `retro` switch on (screen-space vertex snap, texture swim)
##   4 "raw"      the kit as it imports (StandardMaterial3D), lit by Godot light nodes
## Fly with the game's own actions, laid out like HOVER: move_* (left stick / WASD), look_* (right stick), hover_up
## (RB / Space), hover_down (LB / Shift); hold the right mouse button to look with the mouse; Esc quits.
## Pictures: KIT_SHOT=/tmp/a.png KIT_MODE=psx KIT_EYE="x,y,z" KIT_AT="x,y,z" [KIT_FRAMES=n] [KIT_HUD=off] saves a
## frame and quits. KIT_STATS=1 prints the block's meshes, triangles and textures. KIT_PSX="psx_snap_distance=0.2,
## psx_fog_far=40" overrides the plugin's float globals for a picture. KIT_SELFTEST=1 goes through every look, flies
## forward and up for half a second and prints "KIT SELFTEST: OK" (run it with --fixed-fps 60).

const KIT := "res://models/kits/kenney_city/"
const PSX := "res://addons/psx_visuals_gd4/"
const GAME_SHADER := preload("res://shaders/ps1.gdshader")
const FOG := Color(0.11, 0.06, 0.15)           # world.gd FOG
const AMBIENT := Vector3(0.24, 0.21, 0.34)     # ps1_body.gdshaderinc `ambient`
const TILE := 14.0                             # metres a kit tile (1 unit) is scaled to: the Crown's deck tile
const MODES := ["psx", "lowlight", "retro", "raw"]
const TITLES := {
	"psx": "1  PSX VISUALS PLUGIN (as shipped)",
	"lowlight": "2  LOWLIGHT SHADER (clean, as the game is now)",
	"retro": "3  LOWLIGHT SHADER, RETRO SWITCH ON",
	"raw": "4  KIT AS IMPORTED (no treatment)",
}
## b building, r street along z, R street along x, x crossing. Row = z, column = x.
const PLAN := ["bbrbb", "bbrbb", "RRxRR", "bbrbb", "bbrbb"]
const BUILDINGS := ["building-small-a", "building-small-b", "building-small-c", "building-small-d", "building-garage"]
const SODIUM := Vector3(1.0, 0.58, 0.22)
const COLD := Vector3(0.72, 0.84, 1.0)
const LIGHT_RADIUS := 22.0
const GODOT_LIGHT := 22.0                       # light node energy that matches the light list's brightness on this block
const FLY_SPEED := 16.0
const LOOK_SPEED := 2.2
## The plugin's Shader Globals with the values its own setup writes (Psx.gd `touch_shader_globals`), except the fog,
## which it ships switched off: here it is the game's smog so the block does not stand against the sky unfaded.
const PSX_GLOBALS := {
	"psx_affine_strength": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0],
	"psx_bit_depth": [RenderingServer.GLOBAL_VAR_TYPE_INT, 5],
	"psx_fog_color": [RenderingServer.GLOBAL_VAR_TYPE_COLOR, Color(0.11, 0.06, 0.15, 0.9)],
	"psx_fog_far": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 190.0],
	"psx_fog_near": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 8.0],
	"psx_snap_distance": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.025],
}

var mode := "psx"
var block: Node3D
var lamps: Array = []          # [position, colour * strength]
var cam: Camera3D
var env: Environment
var label: Label
var yaw := 0.0
var pitch := 0.0
var game_mats := {}            # texture -> ShaderMaterial, per build
var shot := ""
var frames_left := -1
var selftest := -1             # frames into KIT_SELFTEST, -1 off
var selftest_from := Vector3.ZERO


func _ready() -> void:
	_psx_globals()
	_lamps()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(AMBIENT.x, AMBIENT.y, AMBIENT.z)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 700.0
	add_child(cam)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	label = Label.new()
	label.position = Vector2(24, 18)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.visible = OS.get_environment("KIT_HUD") != "off"
	layer.add_child(label)
	_place_camera(_vec(OS.get_environment("KIT_EYE"), Vector3(4.0, 7.5, 44.0)), _vec(OS.get_environment("KIT_AT"), Vector3(0.0, 6.0, 0.0)))
	var want := OS.get_environment("KIT_MODE")
	set_mode(want if MODES.has(want) else "psx")
	if OS.get_environment("KIT_SELFTEST") != "":
		selftest = 0
	shot = OS.get_environment("KIT_SHOT")
	if shot != "":
		var n := OS.get_environment("KIT_FRAMES")
		frames_left = int(n) if n != "" else 20


## The plugin's global uniforms must exist before any of its shaders is loaded.
func _psx_globals() -> void:
	var root := get_tree().root
	for key in PSX_GLOBALS:
		# In project.godot once the plugin has been enabled in the editor; else added here, once a run.
		if not ProjectSettings.has_setting("shader_globals/" + key) and not root.has_meta("kit_" + key):
			RenderingServer.global_shader_parameter_add(key, PSX_GLOBALS[key][0], PSX_GLOBALS[key][1])
			root.set_meta("kit_" + key, true)
	for pair in OS.get_environment("KIT_PSX").split(",", false):
		var kv := pair.strip_edges().split("=")
		if kv.size() == 2 and PSX_GLOBALS.has(kv[0]) and PSX_GLOBALS[kv[0]][0] == RenderingServer.GLOBAL_VAR_TYPE_FLOAT:
			RenderingServer.global_shader_parameter_set(kv[0], float(kv[1]))


func _lamps() -> void:
	lamps.clear()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			lamps.append([Vector3(sx * 6.6, 6.5, sz * 6.6), COLD * 1.5])
			lamps.append([Vector3(sx * 6.6, 6.5, sz * 24.0), SODIUM * 1.9])
			lamps.append([Vector3(sx * 24.0, 6.5, sz * 6.6), SODIUM * 1.9])


func set_mode(to: String) -> void:
	mode = to
	if block != null:
		# The plugin gives every surface a material of its own; freed in the same breath as their meshes they leave
		# the renderer asking after dead materials (four errors a switch), so they are held one step longer.
		var held: Array = []
		for mi in block.find_children("*", "MeshInstance3D", true, false):
			for i in mi.get_surface_override_material_count():
				held.append(mi.get_surface_override_material(i))
		remove_child(block)
		block.free()
		held.clear()
	game_mats.clear()
	block = Node3D.new()
	block.name = "Block"
	add_child(block)
	var godot_lit := mode == "psx" or mode == "raw"
	get_viewport().msaa_3d = Viewport.MSAA_4X if (mode == "lowlight" or mode == "raw") else Viewport.MSAA_DISABLED
	if mode == "psx":
		# The plugin's two autoloads, as its setup would add them: the material swap first, so it sees every mesh.
		var swap: Node = load(PSX + "scripts/AutoApply.gd").new()
		swap.name = "PsxAutoApply"
		block.add_child(swap)
		var dither: Node = load(PSX + "scripts/AutoLoad.gd").new()
		dither.name = "PsxDither"
		block.add_child(dither)
	if godot_lit:
		for lamp in lamps:
			var l := OmniLight3D.new()
			l.position = lamp[0]
			var c: Vector3 = lamp[1]
			var top := maxf(c.x, maxf(c.y, c.z))
			l.light_color = Color(c.x / top, c.y / top, c.z / top)
			l.light_energy = top * GODOT_LIGHT
			l.omni_range = LIGHT_RADIUS
			l.omni_attenuation = 2.0
			l.shadow_enabled = false
			block.add_child(l)
	var count := 0
	for cz in PLAN.size():
		for cx in PLAN[cz].length():
			var kind: String = PLAN[cz][cx]
			var model := "road-straight"
			var turn := 0.0
			match kind:
				"b":
					model = BUILDINGS[(cx * 7 + cz * 3) % BUILDINGS.size()]
					# Fronts to the nearest street: the x street for the rows beside it, else the z street.
					if cz == 1:
						turn = 0.0
					elif cz == 3:
						turn = PI
					elif cx < 2:
						turn = PI * 0.5
					else:
						turn = -PI * 0.5
				"r":
					turn = 0.0
				"R":
					turn = PI * 0.5
				"x":
					model = "road-intersection"
			var tile: Node3D = load(KIT + model + ".glb").instantiate()
			tile.scale = Vector3.ONE * TILE
			tile.rotation.y = turn
			tile.position = Vector3((cx - 2) * TILE, 0.0, (cz - 2) * TILE)
			block.add_child(tile)
			count += 1
	if mode == "lowlight" or mode == "retro":
		_game_shader(block, 1.0 if mode == "retro" else 0.0)
	label.text = "%s\nkeys 1-4 or D-pad: look    fly: sticks or WASD, RB / Space up, LB / Shift down" % TITLES[mode]
	if OS.get_environment("KIT_STATS") != "":
		_stats(count)


## What the game would do with a kit mesh: every surface on ps1.gdshader with its own lights, no StandardMaterial3D.
func _game_shader(node: Node, retro: float) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for i in node.mesh.get_surface_count():
			var was := node.get_active_material(i) as StandardMaterial3D
			var tex: Texture2D = was.albedo_texture if was != null else null
			if not game_mats.has(tex):
				var m := ShaderMaterial.new()
				m.shader = GAME_SHADER
				m.set_shader_parameter("albedo_tex", tex)
				m.set_shader_parameter("tint", was.albedo_color if was != null else Color.WHITE)
				m.set_shader_parameter("fog_color", FOG)
				m.set_shader_parameter("retro", retro)
				m.set_shader_parameter("light_radius", LIGHT_RADIUS)
				var p := PackedVector3Array()
				var c := PackedVector3Array()
				for lamp in lamps:
					p.append(lamp[0])
					c.append(lamp[1])
				m.set_shader_parameter("light_count", p.size())
				p.resize(96)   # the shader's MAX_LIGHTS
				c.resize(96)
				m.set_shader_parameter("light_pos", p)
				m.set_shader_parameter("light_col", c)
				game_mats[tex] = m
			node.set_surface_override_material(i, game_mats[tex])
	for child in node.get_children():
		_game_shader(child, retro)


func _stats(tiles: int) -> void:
	var meshes := 0
	var tris := 0
	var textures := {}
	var todo: Array = [block]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if n is MeshInstance3D and n.mesh != null:
			meshes += 1
			for i in n.mesh.get_surface_count():
				tris += n.mesh.surface_get_array_len(i) if n.mesh.surface_get_array_index_len(i) == 0 else n.mesh.surface_get_array_index_len(i)
				var mat := n.mesh.surface_get_material(i) as StandardMaterial3D
				if mat != null and mat.albedo_texture != null:
					textures[mat.albedo_texture.resource_path] = mat.albedo_texture.get_size()
	print("KIT STATS: mode %s, %d tiles, %d meshes (one draw each), %d triangles, textures %s" % [mode, tiles, meshes, tris / 3, textures])


func _place_camera(eye: Vector3, at: Vector3) -> void:
	cam.position = eye
	var d := (at - eye).normalized()
	yaw = atan2(-d.x, -d.z)
	pitch = asin(clampf(d.y, -1.0, 1.0))
	cam.rotation = Vector3(pitch, yaw, 0.0)


func _vec(text: String, fallback: Vector3) -> Vector3:
	if text == "":   # split_floats on an empty string aborts Godot 4.5.1
		return fallback
	var f := text.split_floats(",")
	if f.size() < 3:
		return fallback
	return Vector3(f[0], f[1], f[2])


func _axis(neg: String, pos: String) -> float:
	if not InputMap.has_action(neg) or not InputMap.has_action(pos):
		return 0.0
	return Input.get_action_strength(pos) - Input.get_action_strength(neg)


func _process(delta: float) -> void:
	yaw -= _axis("look_left", "look_right") * LOOK_SPEED * delta
	pitch = clampf(pitch - _axis("look_up", "look_down") * LOOK_SPEED * delta, -1.5, 1.5)
	cam.rotation = Vector3(pitch, yaw, 0.0)
	var move := Vector3(_axis("move_left", "move_right"), _axis("hover_down", "hover_up"), _axis("move_forward", "move_back"))
	cam.position += (cam.basis.x * move.x + Vector3.UP * move.y + cam.basis.z * move.z) * FLY_SPEED * delta
	if selftest >= 0:
		_selftest()
	if frames_left > 0:
		frames_left -= 1
		if frames_left == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot)
			print("KIT SHOT: ", shot, " mode ", mode)
			get_tree().quit()


## Every look for 20 frames each (the plugin's swap is deferred, so it gets frames to run), then 30 frames flying.
func _selftest() -> void:
	var looks := MODES.size() * 20
	if selftest < looks:
		if selftest % 20 == 0:
			set_mode(MODES[selftest / 20])
	elif selftest == looks:
		selftest_from = cam.position
		Input.action_press("move_forward")
		Input.action_press("hover_up")
	elif selftest == looks + 30:
		Input.action_release("move_forward")
		Input.action_release("hover_up")
		var went := cam.position - selftest_from
		var ahead := -went.dot(cam.basis.z)
		print("KIT SELFTEST: %s (looks %d, flew %.1f m ahead, %.1f m up)" % ["OK" if ahead > 4.0 and went.y > 4.0 else "FAILED", MODES.size(), ahead, went.y])
		get_tree().quit()
	selftest += 1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var at := [KEY_1, KEY_2, KEY_3, KEY_4].find(event.physical_keycode)
		if at >= 0:
			set_mode(MODES[at])
		elif event.physical_keycode == KEY_ESCAPE:
			get_tree().quit()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_DPAD_RIGHT:
			set_mode(MODES[(MODES.find(mode) + 1) % MODES.size()])
		elif event.button_index == JOY_BUTTON_DPAD_LEFT:
			set_mode(MODES[(MODES.find(mode) + MODES.size() - 1) % MODES.size()])
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x * 0.004
		pitch = clampf(pitch - event.relative.y * 0.004, -1.5, 1.5)
