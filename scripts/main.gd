extends Control
## Entry point. Renders the 3D world inside a SubViewport at the window's own size (at most MAX_VIEW_H
## tall, 4x MSAA; 29 Nov 2026: it was 960x720 scaled up with hard pixels), and draws a sharp HUD on top.

const World := preload("res://scripts/world.gd")
const Player := preload("res://scripts/player.gd")
const Computer := preload("res://scripts/computer.gd")
const Phone := preload("res://scripts/phone.gd")
const FlightHud := preload("res://scripts/flight_hud.gd")
const Homes := preload("res://scripts/housing/homes.gd")
const Music := preload("res://scripts/music.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Feel := preload("res://scripts/feel.gd")
const Storm := preload("res://scripts/storm.gd")
const Tips := preload("res://scripts/tips.gd")
const Title := preload("res://scripts/title.gd")
const FishingUI := preload("res://scripts/fishing_ui.gd")
const PERF_EVERY := 0.25    # s between performance readout updates
const PERF_WINDOW := 5.0     # s of frame times the 1% low is taken over
const BACK_HOLD := 0.6       # s holding a pad's Back that turns the music off or on (a shorter press is the phone)
const POST := preload("res://shaders/post.gdshader")
const SKY := preload("res://shaders/sky.gdshader")
const SKY_STYLE := 2   # sky.gdshader `style`: which sight the night sky shows
const VIEW_SIZE := Vector2i(1280, 960)    # the 3D view: the window's own size since the clean picture (29 Nov; it was 960x720 with hard pixels)
const WINDOW_SIZE := Vector2(1280, 960)   # project.godot's window, which the HUD is laid out in
# The Steam Deck build (export feature "deck", or LOWLIGHT_DECK=1 to try it here): full screen at the Deck's
# 1280x800, no bars. The canvas keeps its 960-unit height and widens to 1536, and the 3D view is 1280x800,
# one view pixel per screen pixel. The rain and dither grid becomes 320x200 (four screen pixels a cell).
const DECK_VIEW := Vector2i(1280, 800)
const DECK_CANVAS := Vector2(1536, 960)


const MAX_VIEW_H := 1440   # the 3D view never renders taller than this (a 4K screen gets a 1440p view, scaled up)


## The 3D view at the window's own pixels and the canvas's shape (called on every resize).
func _fit_view() -> void:
	if view3d == null:
		return
	var canvas := get_viewport_rect().size
	var px := Vector2(get_tree().root.size)
	if px.x < 8.0 or px.y < 8.0:
		return
	var size := Vector2i(px)
	if size.y > MAX_VIEW_H:
		size = Vector2i(roundi(px.x * MAX_VIEW_H / px.y), MAX_VIEW_H)
	if fixed_view != Vector2i.ZERO:
		size = fixed_view
	elif deck():
		size = DECK_VIEW
	view3d.size = size
	view_box.scale = canvas / Vector2(size)


## DISPLAY (settings): full screen or a window. Not for headless runs or pictures; the Deck is always full screen.
func apply_display() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("LOWLIGHT_SHOT") != "" or deck():
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if Game.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


static func deck() -> bool:
	return OS.has_feature("deck") or OS.get_environment("LOWLIGHT_DECK") == "1"
const LOOK_RATE := 900.0     # right stick at full tilt turns like a mouse moving this many pixels a second
const FLICK_ON := 0.7        # a left-stick push past this is one d-pad press in a menu
const FLICK_OFF := 0.4       # and it must fall back below this before it can press again
## Menus read raw keys, so a pad button is translated into the key that does the same there.
const PAD_MENU_KEYS := {
	JOY_BUTTON_DPAD_UP: KEY_W, JOY_BUTTON_DPAD_DOWN: KEY_S, JOY_BUTTON_DPAD_LEFT: KEY_A,
	JOY_BUTTON_DPAD_RIGHT: KEY_D, JOY_BUTTON_B: KEY_ESCAPE,
}
## Only the computer has these: next module, pay the lease, deal and draw. (On the phone,
## Tab would close it.)
const PAD_COMPUTER_KEYS := {
	JOY_BUTTON_LEFT_SHOULDER: KEY_TAB, JOY_BUTTON_RIGHT_SHOULDER: KEY_TAB,
	JOY_BUTTON_X: KEY_L, JOY_BUTTON_START: KEY_SPACE,
	JOY_BUTTON_Y: KEY_I, JOY_BUTTON_BACK: KEY_O,   # STATUS: invert Y, JET assist
}

var world: Node3D
var player: CharacterBody3D
var stats: Label
var prompt: Label
var toast: Label
var toasts: Array = []        # messages on screen, oldest first: {"text", "left" (s)}
const TOAST_TIME := 4.0       # s a message stays
const TOAST_STEP := 0.7       # s more for each one already up when it arrives, so a burst can be read
const TOAST_MAX := 5
var frames := 0
var drift_clock := 0.0
var build_id := "?"
var computer: Control
var phone: Control
var flight_hud: Control
var housing: Node
var tips: Control   # tutorial tip cards (tips.gd), over everything but the computer
var help: Label
var help_top := false    # the help line sits top right (`_place_help`): in an aircraft's seat view
var post_material: ShaderMaterial
var sky_material: ShaderMaterial   # sky.gdshader (storm.gd sets its lightning)
var flicks := {}   # left-stick axis -> direction (-1 or 1) already sent as a press
var cross: Label   # the crosshair (foot_hud.gd draws the gun's reticle instead while one is out)
var foot_hud: Control   # foot_hud.gd
var music: Node    # music.gd: the user's tracks by mood
var sfx: Node      # sfx.gd: sound effects (menus, feet, guns, engines)
var feel: Node     # feel.gd: camera shake and controller rumble
var storm: Node    # storm.gd: when lightning strikes (the sky and post shaders follow it) and how far off
var title: Control  # title.gd: the start screen
var talk: Control   # talk.gd: the talk ring and conversations
var act1: Node3D    # act1.gd: THE CATCH
var fish_ui: Control   # fishing_ui.gd: the fishing gauge, catch card and tackle kiosk menu
var view3d: SubViewport   # the 3D view, for the performance readout's counts
var view_box: SubViewportContainer   # holds view3d, scaled onto the canvas (`_fit_view`)
var fixed_view := Vector2i.ZERO      # LOWLIGHT_RES: a fixed 3D view size for comparison pictures
var street_label: Label  # the street he is on, near the bottom: fades in on a new street, out again (_street_tick)
var street_shown := ""
var street_seen := ""
var street_seen_t := 0.0
var street_t := 99.0
var perf: Label          # the performance readout (CHEATS: PERF READOUT), top right
var perf_clock := 0.0
var perf_times := PackedFloat32Array()   # recent frame times, s (the last PERF_WINDOW seconds)
var back_down := -1.0   # s a pad's Back has been held (-1 up; -2 held and already used)


func _ready() -> void:
	# Physics interpolation (project.godot) is on for what physics moves at 60 ticks a second and is drawn between ticks:
	# the player, vehicles and boats opt in (player.gd, car.gd, boat_drive.gd, boats.gd). Everything else here moves in
	# _process or not at all, so it stays off for the rest of the tree: a node moved every frame outside the ticks
	# would otherwise be drawn up to a tick behind, unevenly.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	# LOWLIGHT_RES="w,h" overrides the 3D view's size, for comparison pictures.
	var view_size := VIEW_SIZE
	var canvas := WINDOW_SIZE
	if deck():
		# The exported build also gets this, its 1280x800 window and full screen from project.godot's ".deck" overrides.
		get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT
		view_size = DECK_VIEW
		canvas = DECK_CANVAS
	var res := OS.get_environment("LOWLIGHT_RES")
	if res != "":
		view_size = Vector2i(int(res.get_slice(",", 0)), int(res.get_slice(",", 1)))
		fixed_view = view_size
	container.stretch = false
	container.scale = canvas / Vector2(view_size)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # clean picture: smooth when a bigger screen stretches it
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	post.shader = POST
	container.material = post
	if deck():
		post.set_shader_parameter("grid", Vector2(320.0, 200.0))
	if OS.get_environment("LOWLIGHT_GRADE") == "off":   # before/after pictures of the colour grade
		post.set_shader_parameter("grade", 0.0)
	post_material = post
	add_child(container)

	var view := SubViewport.new()
	# A viewport starts with physics interpolation ON whatever its parent says (17 Dec 2026: the whole world was being
	# drawn between ticks, and everything moved in _process with it unevenly). Off here; the movers turn it on.
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.size = view_size
	# Smooth edges (the hard pixels went on 29 Nov); 2x on the Steam Deck (4 Dec 2026: its 7" 1280x800 screen hides the difference).
	view.msaa_3d = Viewport.MSAA_2X if deck() else Viewport.MSAA_4X
	container.add_child(view)
	view3d = view
	view_box = container
	# Any screen (30 Nov): the canvas widens or deepens to the window's shape (project.godot stretch aspect "expand",
	# never smaller than 1280x960, so every menu laid out for 1280x960 still fits and centres), and the 3D view renders
	# at the window's own pixels (at most MAX_VIEW_H tall), following every resize.
	get_tree().root.size_changed.connect(_fit_view)
	_fit_view()
	apply_display()

	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY
	sky_material.set_shader_parameter("haze", World.FOG)
	sky_material.set_shader_parameter("style", SKY_STYLE)
	var sky_pick := OS.get_environment("LOWLIGHT_SKY")   # 0 old planet, 1 aurora, 2 nebula, 3 orbital ring (pictures)
	if sky_pick != "":
		sky_material.set_shader_parameter("style", int(sky_pick))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32    # nothing reflects it; keep it cheap
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)

	world = World.new()
	view.add_child(world)
	if world.vfx != null:
		world.vfx.attach_post(post)
	player = Player.new()
	player.position = world.spawn_point
	player.rotation.y = world.spawn_yaw
	if OS.get_environment("LOWLIGHT_START") == "squat":
		Game.base = "squat"
	if not Game.has_penthouse():   # the slum start: wake on the squat's mattress (story/west_shore.gd)
		var bed = world.story.spot("squat_bed") if world.story != null else null
		if bed == null and world.story != null:
			bed = world.story.spot("squat")
		if bed is Vector4:
			player.position = Vector3(bed.x, bed.y + 0.05, bed.z)
			player.rotation.y = bed.w + PI   # a spot's heading is the way faced; the player's body looks down -Z
	view.add_child(player)
	world.player = player
	player.add_body(world)

	build_id = _build_id()
	_build_hud()
	flight_hud = FlightHud.new()
	add_child(flight_hud)
	move_child(flight_hud, 1)   # just above the 3D view, under the HUD text
	foot_hud = load("res://scripts/foot_hud.gd").new()   # on-foot combat: reticle, hit marker, ammo, health, enemy marks
	foot_hud.main = self
	add_child(foot_hud)
	move_child(foot_hud, 2)
	computer = Computer.new()
	add_child(computer)
	world.computer_used.connect(computer.open)
	computer.world = world
	phone = Phone.new()
	add_child(phone)
	phone.world = world
	phone.sky = sky_material
	phone.player = player
	Game.message.connect(_show_toast)
	Game.reprinted.connect(_on_reprinted)
	Game.evicted.connect(_on_evicted)
	Game.slept.connect(_on_slept)   # before housing.setup: homes.gd then finds him out of his vehicle
	# The talk ring (talk.gd) and Act 1, THE CATCH (act1.gd: objective line, beacons, the case, the junk car).
	act1 = load("res://scripts/act1.gd").new()
	world.add_child(act1)
	act1.setup(world, self)
	talk = load("res://scripts/talk.gd").new()
	talk.main = self
	talk.world = world
	talk.act1 = act1
	add_child(talk)
	if world.get("cast") != null:
		world.cast.talk_to = talk.open_for
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Game.has_penthouse():
		_show_toast("Home. The door leads to the street; work is at the amber terminal.")
	else:
		_show_toast("Nell's lean-to on the west shore. Work is on the phone: JOBS.")
	_apply_debug_camera()
	housing = Homes.new()
	housing.name = "Housing"
	world.add_child(housing)
	housing.setup(player, self)
	# The guns on foot poll their controls; this tells them when a screen has the input instead.
	fish_ui = FishingUI.new()
	fish_ui.fishing = world.fishing
	world.fishing.ui = fish_ui
	add_child(fish_ui)
	world.foot.menu_up = func() -> bool: return computer.visible or phone.is_open or housing.blocking() or fish_ui.menu
	music = Music.new()
	music.name = "Music"
	music.main = self
	add_child(music)
	tips = Tips.new()
	tips.main = self
	add_child(tips)
	phone.tips = tips
	title = Title.new()
	title.build_id = build_id
	add_child(title)
	phone.to_title = func() -> void: title.open()
	if Title.wanted():
		title.open()
	sfx = Sfx.new()
	sfx.name = "Sfx"
	sfx.main = self
	add_child(sfx)
	sfx.attach()
	world.fishing.sfx = sfx
	feel = Feel.new()
	feel.name = "Feel"
	feel.main = self
	add_child(feel)
	feel.attach()
	storm = Storm.new()
	storm.name = "Storm"
	storm.main = self
	add_child(storm)
	storm.struck.connect(sfx.thunder)


func _label(size: int, colour: Color) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font_size = size
	s.font_color = colour
	s.outline_size = 6
	s.outline_color = Color(0, 0, 0)
	l.label_settings = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _build_hud() -> void:
	stats = _label(24, Color(0.6, 1.0, 0.9))
	stats.position = Vector2(24, 18)

	toast = _label(26, Color(1.0, 0.9, 0.4))
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = 110
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	prompt = _label(26, Color(1, 1, 1))
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -200
	prompt.offset_bottom = -160
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	cross = _label(24, Color(1, 1, 1, 0.7))
	cross.text = "+"
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	perf = _label(16, Color(0.75, 1.0, 0.8))
	perf.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	perf.offset_left = -330
	perf.offset_right = -18
	perf.offset_top = 14
	perf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	perf.visible = false

	street_label = _label(22, Color(0.86, 0.9, 0.86))
	street_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	street_label.offset_top = -128
	street_label.offset_bottom = -98
	street_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	street_label.modulate.a = 0.0

	help = _label(18, Color(0.7, 0.7, 0.8))
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_left = 24
	help.offset_top = -48
	help.offset_bottom = -18


## The performance readout (CHEATS: PERF READOUT): frame rate and its 1% low over the last few seconds, frame time,
## draw calls and triangles in the 3D view, the lighting setting and the place. Updated PERF_EVERY, so it costs
## next to nothing; the frame times are kept only while it is on.
func _perf_tick(delta: float) -> void:
	var on := bool(Game.cheats.get("perf", false)) and not title.visible
	perf.visible = on
	if not on:
		perf_times.clear()
		return
	perf_times.append(delta)
	var keep := int(PERF_WINDOW / maxf(delta, 0.002))
	if perf_times.size() > keep + 60:
		perf_times = perf_times.slice(perf_times.size() - keep)
	perf_clock -= delta
	if perf_clock > 0.0:
		return
	perf_clock = PERF_EVERY
	var sorted := perf_times.duplicate()
	sorted.sort()
	var worst: float = sorted[int(sorted.size() * 0.99)] if sorted.size() > 0 else delta
	var draws := view3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris := view3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	perf.text = "\n".join([
		"%d FPS   1%% LOW %d" % [Engine.get_frames_per_second(), roundi(1.0 / maxf(worst, 0.0001))],
		"FRAME %.1f MS   CPU %.1f MS" % [delta * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0],
		"DRAWS %d   TRIS %s" % [draws, _thousands(tris)],
		"LIGHTING %s   %s" % ["HIGH" if Game.lighting_high else "LOW", _place_name(player.global_position)],
	])


static func _thousands(n: int) -> String:
	return "%.2fM" % (n / 1e6) if n >= 1000000 else "%dK" % (n / 1000) if n >= 1000 else str(n)


## The district the player is in, for the readout.
func _place_name(p: Vector3) -> String:
	if world.indoors(p):
		return "INDOORS"
	if world.outlands != null:
		for d in world.outlands.districts:
			if d.covers(p):
				var file: String = (d.get_script() as Script).resource_path.get_file().get_basename()
				if file == "kiln":
					return "KILN GROUND"
				if file == "kiln_decks":
					return "KILN MIDLINE" if p.y < 29.0 else "KILN SKYLINE"
				return file.replace("_", " ").to_upper()
	if world.heights != null and world.heights.covers(p):
		return "HEIGHTS"
	var cell := Vector2i(floori((p.x + 56.0) / 28.0), floori((p.z + 56.0) / 28.0))
	var zone: String = world.island.zone.get(cell, "")
	var names := {"ward": "TALLOW WARD", "core": "DOWNTOWN", "mid": "MIDTOWN", "dock": "DOCKS"}
	if zone != "":
		return names.get(zone, zone.to_upper()) + (" DECK" if zone == "core" and p.y > 11.0 and p.y < 14.0 else "")
	return "SEA"


## Short git commit id of the copy that is running, so it is easy to tell
## whether the latest pull is the one being played. "?" outside a git clone.
func _build_id() -> String:
	var git := ProjectSettings.globalize_path("res://.git/")
	var head := FileAccess.get_file_as_string(git + "HEAD").strip_edges()
	if head.begins_with("ref: "):
		head = FileAccess.get_file_as_string(git + head.substr(5)).strip_edges()
	if head.length() >= 7:
		return head.substr(0, 7)
	# Exported builds have no .git: the export writes the id into res://BUILD_ID (git-ignored).
	var baked := FileAccess.get_file_as_string("res://BUILD_ID").strip_edges()
	return baked if baked != "" else "?"


## Messages stack, newest last: one action often sends several at once (paid, style, rank up), and each used to
## replace the one before it, so only the last was ever seen. The same text again only renews its time.
func _show_toast(text: String) -> void:
	var up := toasts.filter(func(t: Dictionary) -> bool: return t["text"] != text)
	up.append({"text": text, "left": TOAST_TIME + TOAST_STEP * up.size()})
	toasts = up.slice(maxi(0, up.size() - TOAST_MAX))


func _toast_tick(delta: float) -> void:
	var longest := 0.0
	for t in toasts:
		t["left"] = float(t["left"]) - delta
		longest = maxf(longest, float(t["left"]))
	toasts = toasts.filter(func(t: Dictionary) -> bool: return float(t["left"]) > 0.0)
	if not toasts.is_empty():
		toast.text = "\n".join(toasts.map(func(t: Dictionary) -> String: return str(t["text"])))
		# Centred under the top edge, but below the status lines when the text is wide enough to run into them.
		var left := (size.x - toast.get_minimum_size().x) * 0.5
		var clash := left < stats.position.x + stats.get_minimum_size().x + 16.0
		toast.offset_top = maxf(110.0, stats.position.y + stats.get_minimum_size().y + 10.0) if clash else 110.0
	toast.modulate.a = clampf(longest, 0.0, 1.0)


## The key a pad event stands for in a menu, as an event; null if it stands for none.
func _pad_key(event: InputEvent) -> InputEventKey:
	var key := 0
	if event is InputEventJoypadButton and event.pressed:
		key = PAD_MENU_KEYS.get(event.button_index, 0)
		if key == 0 and event.button_index == JOY_BUTTON_A:
			key = computer.confirm_key() if computer.visible else KEY_ENTER
		if key == 0 and computer.visible:
			key = PAD_COMPUTER_KEYS.get(event.button_index, 0)
	elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		var tilt: float = event.axis_value
		if absf(tilt) < FLICK_OFF:
			flicks[event.axis] = 0
		elif absf(tilt) >= FLICK_ON and flicks.get(event.axis, 0) != signf(tilt):
			flicks[event.axis] = int(signf(tilt))
			var pair := [KEY_A, KEY_D] if event.axis == JOY_AXIS_LEFT_X else [KEY_W, KEY_S]
			key = pair[1 if tilt > 0.0 else 0]
	if key == 0:
		return null
	var out := InputEventKey.new()
	out.physical_keycode = key
	out.pressed = true
	return out


## Remembers whether the player last used a pad or the keyboard and mouse.
func _note_device(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		Game.using_pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > Game.STICK_DEADZONE:
		Game.using_pad = true
	elif (event is InputEventKey and event.pressed) or event is InputEventMouseButton or event is InputEventMouseMotion:
		Game.using_pad = false


func _input(event: InputEvent) -> void:
	_note_device(event)
	if housing != null and housing.blocking():
		housing.input(event)
		return
	if title.visible:
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
				var go := InputEventKey.new()
				go.physical_keycode = KEY_ENTER
				go.pressed = true
				event = go
			else:
				event = _pad_key(event)
			if event == null:
				return
		title.handle_input(event)
		return
	if fish_ui.menu:   # the tackle kiosk's menu: pads as keys, like the phone
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			event = _pad_key(event)
		if event != null:
			fish_ui.menu_input(event)
		return
	if talk.is_open:   # the talk ring reads pads raw (stick flicks pick a slot)
		talk.handle_input(event)
		return
	if (computer.visible or phone.is_open) and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		event = _pad_key(event)
		if event == null:
			return
	if computer.visible:
		computer.handle_input(event)
		return
	if phone.is_open:
		phone.handle_input(event)   # the phone takes the keys; no walking or looking while it is up
		return
	# A pad's Back: a short press is the phone, a hold (BACK_HOLD, timed in _process) the music switch.
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK:
		if event.pressed:
			back_down = 0.0
		else:
			if back_down >= 0.0:
				_phone_pressed()
			back_down = -1.0
		return
	if event.is_action_pressed("music_toggle"):
		Game.toggle_music()
		return
	if event.is_action_pressed("phone"):
		_phone_pressed()
		return
	if world.fishing.handle_input(event):   # the rod is out, or this press takes it out
		return
	if event is InputEventJoypadButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and not event.is_action("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # a pad press resumes play, as a click does
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and player.vehicle == null:
			player.look(event.relative)
	elif event is InputEventMouseButton:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			world.foot.swallow()   # this click only takes the mouse back; it does not fire or aim
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("jump"):
		player.jump_pressed = true   # only a press the menus did not take
	elif event.is_action_pressed("interact") and not _weapon_hands(event):
		player.interact()
	elif event.is_action_pressed("smoke") and player.vehicle == null and not world.foot.drawn:
		player.smoke()   # on foot only: in the air the same pad button drops flares
	elif event.is_action_pressed("camera"):
		if player.vehicle != null:
			player.vehicle.toggle_camera()
		else:
			player.toggle_view()


func _phone_pressed() -> void:
	phone.open()   # on foot or at the controls: time stops while it is up, so a moving vehicle waits


## True when the interact control is doing a flight job instead: in the air, a pad's X fires
## a missile and in JET mode the E key yaws, so neither asks to get out.
func _weapon_hands(event: InputEvent) -> bool:
	var car = player.vehicle
	if car == null or not car.flyer or car.is_on_floor():
		return false
	return event is InputEventJoypadButton or car.jet.mode == "jet"


func _process(delta: float) -> void:
	# The title screen hides the HUD under it.
	for label in [stats, prompt, toast, help, cross]:   # (perf follows its own switch in _perf_tick)
		label.visible = not title.visible
	if back_down >= 0.0:
		back_down += delta
		if back_down >= BACK_HOLD:
			back_down = -2.0
			Game.toggle_music()
	if player.vehicle == null:
		player.hold_pose("phone" if phone.is_open else "typing" if computer.visible else "")
	_perf_tick(delta)
	# It rains everywhere outdoors; the penthouse room and the street under the Crown's deck are dry.
	var p := player.global_position
	var dry: bool = world.indoors(p) or (world.vfx != null and world.vfx.sheltered(p))
	var seat = player.vehicle
	if seat != null and seat.in_cockpit and (seat.spec.has("cabin") or seat.cockpit3d != null or seat.get("roofed") == true):
		dry = true   # under a road car's roof (cabin.gd) or a canopy (cockpit3d.gd): no rain drawn over the view
	post_material.set_shader_parameter("rain", 0.0 if dry else 1.0)
	var lines := [
		"DAY %d   %s" % [Game.day, Game.clock_text()],
		"CR %d" % Game.credits + ("   BANK %d" % Game.bank if Game.bank > 0 else "") + ("   DEBT %d" % Game.debt if Game.debt > 0 else ""),
		"FOOD %d   ENERGY %d" % [int(Game.hunger), int(Game.energy)] + ("   HEALTH %d" % int(Game.health) if Game.health < 99.5 else ""),
	]
	for side in ["law", "street"]:
		var hv := float(Game.heat[side])
		if hv > 0.05:
			var lit := int(ceil(hv))
			lines.append("%s HEAT  %s%s" % ["LAW" if side == "law" else "STREET", "#".repeat(lit), "-".repeat(5 - lit)])
	var hint: String = world.delivery_hint(player)
	if hint != "":
		lines.append(hint)
	var sortie: String = world.combat.hint(player)
	if sortie != "":
		lines.append(sortie)
	var pest: String = world.strays.hint(player)
	if pest != "":
		lines.append(pest)
	var gun: String = world.foot.hint()
	if gun != "":
		lines.append(gun)
	# The crosshair takes the colour of the gun's rounds while it is out.
	cross.label_settings.font_color = Color(1.0, 0.85, 0.45, 0.95) if world.foot.drawn else Color(1, 1, 1, 0.7)
	if world.fishing.active() or (world.foot.drawn and player.vehicle == null):
		cross.visible = false
	var way: String = phone.waypoint_hint(player)
	if way != "":
		lines.append(way)
	var story_line: String = act1.hud_line(player)
	if story_line != "":
		lines.append(story_line)
	var driving: bool = player.vehicle != null
	var flying: bool = driving and player.vehicle.flyer
	if driving and not flying:
		lines.append("%d KM/H" % player.vehicle.kmh())
		if player.vehicle.get("hovering") == true:   # a road car in HOVER (car.gd `_toggle_hover`)
			lines.append("HOVER  %d M" % player.vehicle.altitude())
		if player.vehicle.drift_points > 0.0:
			lines.append("DRIFT %d   %d°" % [int(player.vehicle.drift_points), int(player.vehicle.slip)])
	elif flying and player.vehicle.drift_points > 0.0:   # the hover car's drift
		lines.append("DRIFT %d   %d°" % [int(player.vehicle.drift_points), int(player.vehicle.slip)])
	flight_hud.show_for(player.vehicle if flying else null)
	stats.text = "\n".join(lines)
	var asked: String = player.prompt()
	if asked == "":
		asked = world.fishing.prompt()
	if asked.begins_with("E:"):   # prompts are written for the keyboard; name the pad button instead
		asked = Game.prompt_key("interact") + asked.substr(1)
	prompt.text = "" if talk.is_open else asked
	if not Game.paused and not driving:
		var turn := Input.get_vector("look_left", "look_right", "look_up", "look_down")   # right stick
		player.look(turn * turn.length() * LOOK_RATE * delta)
	if talk.is_open:
		cross.visible = false
	help.text = ("" if talk.is_open else _help_line(driving, flying) + "      ") + "build " + build_id   # the ring shows its own controls
	_place_help(flying and player.vehicle.in_cockpit)

	_street_tick(delta)
	_toast_tick(delta)

	_debug_screenshot()
	if OS.get_environment("LOWLIGHT_TIPS_TEST") != "":
		frames += 1
		if frames == 30:
			tips.audit()
			get_tree().quit()


## The help line runs along the bottom, except in an aircraft's seat view: there the 3D panel's three screens fill the
## bottom of the view (the centre screen's status plate names the control that matters), so it moves to the top
## right corner, under the perf readout when that is on, and says only how to get the outside view.
func _place_help(top: bool) -> void:
	if top != help_top:
		help_top = top
		if top:
			help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			help.offset_left = 24
			help.offset_right = -24
			help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else:
			help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			help.offset_left = 24
			help.offset_right = 0
			help.offset_top = -48
			help.offset_bottom = -18
			help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if top:
		help.offset_top = 14.0 + (perf.size.y + 8.0 if perf.visible else 0.0)
		help.offset_bottom = help.offset_top + 30.0


## The street name near the bottom (streets.gd): on foot or driving at street level, a highway's name on a highway,
## nothing in the air or indoors. A new name must hold STREET_SETTLE s (no flicker at crossings), then fades in, stays
## STREET_HOLD s and fades out.
const STREET_SETTLE := 0.6
const STREET_HOLD := 4.0
func _street_tick(delta: float) -> void:
	var nm := ""
	var st = world.get("streets")
	var car = player.vehicle
	var airborne: bool = car != null and car.flyer and not car.is_on_floor()
	if st != null and not title.visible and not airborne and not world.indoors(player.global_position):
		var at: Vector3 = car.global_position if car != null else player.global_position
		nm = st.street_at(at)
	if nm != street_seen:
		street_seen = nm
		street_seen_t = 0.0
	street_seen_t += delta
	if street_seen != "" and street_seen != street_shown and street_seen_t >= STREET_SETTLE:
		street_shown = street_seen
		street_label.text = street_shown
		street_t = 0.0
	street_t += delta
	if OS.get_environment("LOWLIGHT_STREET_HOLD") != "" and street_shown != "":
		street_t = 1.0                   # pictures: hold the name on screen
	var a := clampf(street_t / 0.5, 0.0, 1.0) * clampf((STREET_HOLD + 1.0 - street_t) / 1.0, 0.0, 1.0)
	if street_seen == "" and street_t < STREET_HOLD:
		street_t = STREET_HOLD           # left the street (or took off): fade out now
	if street_seen == "" and street_seen_t > 3.0:
		street_shown = ""                # off the streets a while: the same street shows again on the way back
	street_label.modulate.a = a if not (phone.is_open or talk.is_open or title.visible) else 0.0


func _help_line(driving: bool, flying: bool) -> String:
	if housing != null and housing.blocking():
		return housing.help_line()
	if world.fishing.active() and not phone.is_open:
		return world.fishing.help_line()
	var k := Game.prompt_key
	if flying and player.vehicle.in_cockpit and not phone.is_open:
		return "%s outside view" % k.call("camera")   # the seat view: the panel's centre screen names the rest
	if driving and not flying and player.vehicle.get("hovering") == true and not phone.is_open:
		return _car_hover_help()
	if Game.using_pad:
		if phone.is_open:
			return "D-pad select   A choose   B back"
		if flying and not player.vehicle.is_on_floor():
			return _air_help(player.vehicle)
		if flying:
			return "L-stick steer   R-stick look   RT/LT thrust   %s up   %s down   %s drift   %s view   %s phone   %s get out (stopped on the ground)" % [
				k.call("hover_up"), k.call("hover_down"), k.call("hover_drift"), k.call("camera"), k.call("phone"), k.call("interact")]
		if driving and player.vehicle.get("boat") == true:
			return "L-stick steer   R-stick look   RT throttle   LT reverse   %s power slide   %s view   %s phone   %s step off (alongside)" % [
				k.call("jump"), k.call("camera"), k.call("phone"), k.call("interact")]
		if driving:
			return "L-stick steer   R-stick look   RT gas   LT brake   %s handbrake (drift)   %s hover   %s view   %s phone   %s get out" % [
				k.call("jump"), k.call("fly_mode"), k.call("camera"), k.call("phone"), k.call("interact")]
		if world.foot.drawn:
			return "L-stick move  R-stick look  %s  %s run  %s jump  %s use" % [
				_gun_help(), k.call("sprint"), k.call("jump"), k.call("interact")]
		if not Game.guns["owned"].is_empty():
			return "L-stick move  R-stick look  %s run  %s jump  %s use  %s view  %s phone  %s gun%s  %s free mouse" % [
				k.call("sprint"), k.call("jump"), k.call("interact"), k.call("camera"), k.call("phone"),
				k.call("gun_draw"), _smoke_help(), k.call("ui_cancel")]
		return "L-stick move   R-stick look   %s run   %s jump   %s use   %s view   %s phone%s   Start free mouse" % [
			k.call("sprint"), k.call("jump"), k.call("interact"), k.call("camera"), k.call("phone"), _smoke_help()]
	if phone.is_open:
		return "W/S select   E choose   Esc back   Tab put the phone away"
	if flying and not player.vehicle.is_on_floor():
		return _air_help(player.vehicle)
	if flying:
		return "W/S thrust   A/D turn   Space up   Shift down   Ctrl drift   C view   Tab phone   E get out (stopped on the ground)"
	if driving and player.vehicle.get("boat") == true:
		return "%s/%s steer   %s throttle   %s reverse   %s power slide   %s view   %s phone   %s step off (alongside)" % [
			k.call("move_left"), k.call("move_right"), k.call("drive_gas"), k.call("drive_brake"), k.call("jump"),
			k.call("camera"), k.call("phone"), k.call("interact")]
	if driving:
		return "WASD drive   S brake   %s handbrake (drift)   %s hover   %s view   %s phone   %s get out" % [
			k.call("jump"), k.call("fly_mode"), k.call("camera"), k.call("phone"), k.call("interact")]
	if world.foot.drawn:
		return "WASD move  %s  %s run  %s jump  %s use" % [_gun_help(), k.call("sprint"), k.call("jump"), k.call("interact")]
	if not Game.guns["owned"].is_empty():
		return "WASD move   Shift run   Space jump   E use   C view   Tab phone   %s gun%s   Esc free mouse" % [k.call("gun_draw"), _smoke_help()]
	return "WASD move   Shift run   Space jump   E use   C view   Tab phone%s   Esc free mouse" % _smoke_help()


## "   G smoke (7)" while there are cigarettes in the pack or one in hand, else nothing.
func _smoke_help() -> String:
	if player.smoking > 0.0:
		return "   %s put it out" % Game.prompt_key("smoke")
	if Game.cigs > 0:
		return "   %s smoke (%d)" % [Game.prompt_key("smoke"), Game.cigs]
	return ""


## The gun controls for the help line while a gun is out, named for the device in use.
func _gun_help() -> String:
	var k := Game.prompt_key
	return "%s fire  %s aim  %s reload  %s next gun  %s holster" % [k.call("gun_fire"), k.call("gun_aim"),
		k.call("gun_reload"), k.call("gun_next"), k.call("gun_draw")]


## A road car in HOVER (no weapons, no JET): the hover cars' layout plus the control that sets it down.
func _car_hover_help() -> String:
	var k := Game.prompt_key
	var car = player.vehicle
	var out := "%s land" % k.call("fly_mode") if not car.landing else "landing"
	if Game.using_pad:
		return "L-stick steer   R-stick look   RT/LT thrust   %s up   %s down   %s drift   %s   %s view   %s get out (stopped on the ground)" % [
			k.call("hover_up"), k.call("hover_down"), k.call("hover_drift"), out, k.call("camera"), k.call("interact")]
	return "%s/%s thrust   %s/%s turn   %s up   %s down   %s drift   %s   %s view   %s get out (stopped on the ground)" % [
		k.call("drive_gas"), k.call("drive_brake"), k.call("move_left"), k.call("move_right"), k.call("hover_up"),
		k.call("hover_down"), k.call("hover_drift"), out, k.call("camera"), k.call("interact")]


## The controls in the air, for HOVER or JET mode and the device in use.
func _air_help(car) -> String:
	var k := Game.prompt_key
	var arms := "%s gun  %s missile  %s flares  %s target  %s view" % [k.call("fire_gun"), k.call("fire_missile"),
		k.call("flares"), k.call("next_target"), k.call("camera")]
	if Game.using_pad:
		arms = "B gun  X missile  D-pad down flares, L/R target  Y view"   # the pad names, kept short
	if car.jet.mode == "jet":
		if Game.using_pad:
			return "L-stick pitch/roll  RT/LT speed  LB/RB yaw  A boost  %s  R-stick look, click hover  D-pad up phone" % arms
		return "W/S pitch   A/D roll   Q/E yaw   Shift/Ctrl speed   %s boost   %s   %s hover   %s phone" % [k.call("fly_boost"), arms, k.call("fly_mode"), k.call("phone")]
	if Game.using_pad:
		return "L-stick steer  R-stick look  RT/LT thrust  %s up  %s down  %s drift  %s  R-stick click jet  D-pad up phone" % [
			k.call("hover_up"), k.call("hover_down"), k.call("hover_drift"), arms]
	return "W/S thrust   A/D turn   Space up   Shift down   Ctrl drift   %s   %s jet   %s phone" % [arms, k.call("fly_mode"), k.call("phone")]


# --- development aids -----------------------------------------------------
# LOWLIGHT_CAM="x,y,z,yaw_degrees" places the player.
# LOWLIGHT_SHOT="/path/out.png" saves a frame after 60 frames (LOWLIGHT_FRAMES=n to change that), then quits.
# LOWLIGHT_RES="w,h" sets the 3D view's size (default 960,720); LOWLIGHT_TEX=64 uses the old 64x64 textures.
# LOWLIGHT_DRIFT=1 (with LOWLIGHT_DRIVE) performs a handbrake turn first and saves after about two seconds.
# LOWLIGHT_LOOK="x,z" faces the player toward a point; LOWLIGHT_VIEW=first uses first person on foot.
# LOWLIGHT_CLIP="walk,0.3" freezes the player's body at that moment of a clip.
# LOWLIGHT_TURN=degrees turns the player's body (0 faces the third-person camera).
# LOWLIGHT_SMOKE=1 starts with a lit cigarette in hand (and a pack).
# LOWLIGHT_PAD=1 starts with pad prompts and help line showing, as if a pad had just been used.
# LOWLIGHT_TIP=<id> holds that tutorial tip on screen (LOWLIGHT_TIP_DONE=1 shows it learned);
# LOWLIGHT_TIPS_TEST=1 lists interactables without a tip and quits (tips.gd `audit`).
# LOWLIGHT_JOB=1 starts with the first contract on the board accepted.
# LOWLIGHT_PC=1 opens the computer screen at start; LOWLIGHT_PC=poker opens a dealt hand.
# LOWLIGHT_PHONE=1 pulls the phone up on its home screen at start; LOWLIGHT_PHONE=garage / map / tips / settings open that app.
# LOWLIGHT_TITLE=1 shows the title screen even in a picture or headless run (it is skipped there otherwise).
# LOWLIGHT_FIGHT=drones|interceptors|gunship|n starts in the air in JET mode (HALCYON over the sea east of
# the city unless LOWLIGHT_DRIVE picks the aircraft) with that encounter, or a mixed swarm of n, ahead.
# LOWLIGHT_GUN=<id> (any of foot.gd ORDER: wren, maul, tithe, moth, cinder, brace, bellows, lantern, toll, needle) gives that gun for this run only (in memory, nothing
# is saved by the hook) and starts with it drawn. LOWLIGHT_AIM=1 holds the aim control and LOWLIGHT_FIRE=1 the
# trigger, for pictures. LOWLIGHT_SIDE=degrees swings the third-person camera round the player (90 = from his
# right, 180 = from the front) to check the pose.
# LOWLIGHT_DRIVE=n starts in vehicle n (1 = first in vehicles.gd); with it,
# LOWLIGHT_ALT=metres starts an aircraft in the air and LOWLIGHT_VIEW=chase
# starts it in the chase view.

func _apply_debug_camera() -> void:
	Game.using_pad = OS.get_environment("LOWLIGHT_PAD") != ""
	var pc := OS.get_environment("LOWLIGHT_PC")
	if pc != "":
		computer.open.call_deferred()
		if pc == "jobs":
			(func() -> void:
				computer.mode = "jobs"
				computer.queue_redraw()).call_deferred()
		if pc == "poker":
			(func() -> void:
				computer.mode = "poker"
				computer.poker.deal()
				computer.poker.toggle_hold(0)
				computer.poker.toggle_hold(3)
				computer.queue_redraw()).call_deferred()
	var ph := OS.get_environment("LOWLIGHT_PHONE")
	if ph != "":
		(func() -> void:
			phone.open(ph if ph in ["garage", "map", "cheats", "arms", "tips", "settings", "bank", "jobs", "fish"] else "home")
			phone.slide = 1.0).call_deferred()   # already up, for a picture
	if OS.get_environment("LOWLIGHT_JOB") != "":   # start with a contract accepted
		world.accept_offer.call_deferred(0)
	var drive := OS.get_environment("LOWLIGHT_DRIVE")
	var fight := OS.get_environment("LOWLIGHT_FIGHT")
	if fight != "" and drive == "":
		var craft: Node3D = world.cars[10]
		player.enter_vehicle.call_deferred(craft)
		craft.global_position = Vector3(300.0, 90.0, 100.0)
		craft.rotation.y = PI / 2.0
		if OS.get_environment("LOWLIGHT_VIEW") == "chase":
			craft.toggle_camera.call_deferred()
	if fight != "":
		(func() -> void: world.combat.instant(fight)).call_deferred()
	if drive != "":
		var car: Node3D = world.cars[clampi(int(drive) - 1, 0, world.cars.size() - 1)]
		player.enter_vehicle.call_deferred(car)
		var place := OS.get_environment("LOWLIGHT_CAM")
		var at := place.split_floats(",") if place != "" else PackedFloat64Array()
		if at.size() >= 4:  # with LOWLIGHT_DRIVE, LOWLIGHT_CAM places the vehicle instead
			car.global_position = Vector3(at[0], car.global_position.y, at[2])
			car.rotation.y = deg_to_rad(at[3])
		var alt := OS.get_environment("LOWLIGHT_ALT")
		if alt != "":
			car.global_position.y = float(alt)
		if OS.get_environment("LOWLIGHT_VIEW") == "chase":
			car.toggle_camera.call_deferred()
		# LOWLIGHT_JET=1 starts an aircraft (with LOWLIGHT_ALT) in JET mode; =boost also holds the boost
		# (pictures of the exhaust).
		var jet_mode := OS.get_environment("LOWLIGHT_JET")
		if jet_mode != "" and car.jet != null:
			(func() -> void:
				car.jet.to_jet()
				if jet_mode == "boost":
					Input.action_press("fly_boost")).call_deferred()
	var gun := OS.get_environment("LOWLIGHT_GUN")
	if world.foot.GUNS.has(gun):
		if not Game.guns["owned"].has(gun):
			Game.guns["owned"].append(gun)
		Game.guns["held"] = gun
		world.foot.draw.call_deferred()
	world.foot.hold_aim = OS.get_environment("LOWLIGHT_AIM") != ""
	world.foot.hold_fire = OS.get_environment("LOWLIGHT_FIRE") != ""
	var spec := OS.get_environment("LOWLIGHT_CAM")
	if spec == "":
		return
	var p := spec.split_floats(",")
	if p.size() >= 3:
		player.position = Vector3(p[0], p[1], p[2])
	if p.size() >= 4:
		player.rotation.y = deg_to_rad(p[3])



func _debug_screenshot() -> void:
	if OS.get_environment("LOWLIGHT_VIEW") == "first":
		player.third = false
	var look := OS.get_environment("LOWLIGHT_LOOK")   # "x,z": face the player toward this point
	if look != "":
		var target := look.split_floats(",")
		player.look_at(Vector3(target[0], player.global_position.y, target[1]), Vector3.UP)
	var clip := OS.get_environment("LOWLIGHT_CLIP")   # "name,seconds": freeze the body on one moment of a clip
	if clip != "" and player.hero != null and not player.hero.hold:
		player.hero.pose(clip.get_slice(",", 0), float(clip.get_slice(",", 1)))
	if OS.get_environment("LOWLIGHT_SMOKE") != "" and player.smoking <= 0.0:
		Game.cigs = maxi(Game.cigs, 1)
		player.smoke()
	var turn := OS.get_environment("LOWLIGHT_TURN")   # degrees: turns the player's body in third person
	if turn != "" and player.hero != null:
		player.hero.rotation.y = deg_to_rad(float(turn))
	var free := OS.get_environment("LOWLIGHT_FREE")   # degrees: holds free look turned that far (pictures)
	if free != "" and player.vehicle == null:
		Input.action_press("free_look")
		player.free_yaw = deg_to_rad(float(free))
		player.look(Vector2.ZERO)
	var eye := OS.get_environment("LOWLIGHT_EYE")   # "x,y,z": a free camera for pictures; LOWLIGHT_AT="x,y,z" aims it
	if eye != "" and frames == 0:
		Game.tips_on = false
		var e := eye.split_floats(",")
		var free_cam := Camera3D.new()
		free_cam.fov = float(OS.get_environment("LOWLIGHT_FOV")) if OS.get_environment("LOWLIGHT_FOV") != "" else 70.0
		free_cam.far = 7000.0
		player.get_parent().add_child(free_cam)
		free_cam.global_position = Vector3(e[0], e[1], e[2])
		var at := OS.get_environment("LOWLIGHT_AT").split_floats(",")
		if at.size() >= 3:
			free_cam.look_at(Vector3(at[0], at[1], at[2]), Vector3.UP)
		free_cam.make_current()
	var tilt := OS.get_environment("LOWLIGHT_PITCH")   # degrees: tilts the view up (pictures of the sky)
	if tilt != "" and player.vehicle == null:
		player.pitch = deg_to_rad(float(tilt))
		player.look(Vector2.ZERO)
	var side := OS.get_environment("LOWLIGHT_SIDE")   # degrees: looks at the player from another side (pictures of the pose)
	if side != "" and player.third and player.vehicle == null:
		var round_him := Basis(Vector3.UP, deg_to_rad(float(side)))
		player.cam_pos = Vector3(0.0, 1.25, 0.0) + round_him * Vector3(0.0, 0.1, 2.4)
		player.cam_rot = Vector3(0.0, deg_to_rad(float(side)), 0.0)
		player._frame_camera(true)
	var path := OS.get_environment("LOWLIGHT_SHOT")
	if path == "":
		return
	frames += 1
	var want := OS.get_environment("LOWLIGHT_FRAMES")   # frames to wait before the picture (default 60)
	var done := frames == (int(want) if want != "" else 60)
	if OS.get_environment("LOWLIGHT_DRIFT") != "":
		# Scripted handbrake turn for a picture: accelerate, flick, power out.
		# Timed in game seconds, because a software renderer draws few frames.
		drift_clock += get_process_delta_time()
		Input.action_press("drive_gas")
		if drift_clock > 1.5:
			Input.action_press("move_left")
		var brake := "hover_drift" if player.vehicle != null and player.vehicle.flyer else "jump"
		if drift_clock > 1.5 and (drift_clock < 1.75 or brake == "hover_drift"):
			Input.action_press(brake)
		else:
			Input.action_release(brake)
		done = drift_clock > (float(OS.get_environment("LOWLIGHT_DRIFT")) if OS.get_environment("LOWLIGHT_DRIFT").is_valid_float() and float(OS.get_environment("LOWLIGHT_DRIFT")) > 1.5 else 2.1)
	if done:
		get_viewport().get_texture().get_image().save_png(path)
		get_tree().quit()


## Quitting by closing the window saves, as QUIT on the title screen does.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.save_game()


## Evicted (Game.sleep): the save is already back at day 1. The world is rebuilt from it, as NEW GAME does: the old
## scene still holds the penthouse, the homes and the vehicles he has just lost.
func _on_evicted() -> void:
	Game.paused = true
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var words := _label(30, Color(1.0, 0.9, 0.4))
	words.text = "EVICTED\n\nThe city spits you back out at day 1."
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	await get_tree().create_timer(2.5).timeout
	Title.skip_once = true
	Game.paused = false
	get_tree().reload_current_scene()


## Passing out at the controls: he is found and brought home (his own home if he has set one: homes.gd moves him on
## there), and the vehicle is set down on a street nearby instead of flying on with him asleep in it.
func _on_slept(passed_out: bool) -> void:
	var car = player.vehicle
	if not passed_out or car == null:
		return
	player.exit_vehicle()
	var bed = null
	if not Game.has_penthouse() and world.story != null:
		bed = world.story.spot("squat_bed")
	if bed is Vector4:
		world.teleport(Vector3(bed.x, bed.y + 0.05, bed.z), bed.w + PI)
	else:
		world.teleport(world.spawn_point, world.spawn_yaw)
	player.reset_physics_interpolation()
	if car.get("boat") != true:
		world.summon_vehicle.call_deferred(car)


## Death: the player wakes at the clinic's printer (story/clinic.gd's "reprint_wake"; the penthouse if that site is not
## built), out of any vehicle, after a fade from black.
func _on_reprinted(_cause: String, _lost: int) -> void:
	if player.vehicle != null:
		player.exit_vehicle()
	var at = world.story.spot("reprint_wake") if world.story != null else null
	if at is Vector4:
		player.global_position = Vector3(at.x, at.y + 0.05, at.z)
		player.rotation.y = at.w
	else:
		player.global_position = world.spawn_point
		player.rotation.y = world.spawn_yaw
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(black, "color:a", 0.0, 2.2)
	tw.tween_callback(black.queue_free)
