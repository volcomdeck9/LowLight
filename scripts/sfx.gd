extends Node
## Sound effects: menus, footsteps, guns, hits, blasts and the engine of whatever the player drives.
##
## Files live in res://audio/sfx/<group>/ (ogg). Each sound in SOUNDS names a few files to pick
## from at random (never the same one twice running), a level in dB and how far the pitch may
## wander, so repeats do not sound stamped. Most of it listens rather than being called: it watches
## the screens (phone, computer, title, housing board, tips), the player's feet and vehicle and
## the guns on foot, and hears weapons.gd's `fired`, `struck` and `exploded` signals. Other scripts
## need not know it exists; anything that wants a one-off can call `play(name)` or `play_at(name, p)`
## on the node main.gd names Sfx.
##
## Also: tyre screech that follows the drift angle of the ground car he drives (`_tyres`), the engines of the
## traffic nearest him (`_traffic`, with their pitch bent as they pass), and thunder after storm.gd's lightning
## (`thunder`), later the further off it struck. Those three files are made by tools/make_sounds.py.
##
## Levels: Game.audio master x sfx on the "SFX" bus (world sounds), master x ui on "UI" (menus) and master x
## ambience on "Ambience" (rain and the city hum, `_ambience`).
## The first set of files is Kenney's CC0 packs (see audio/sfx/SOURCES.md); swapping a sound is
## swapping its file names here.

const ROOT := "res://audio/sfx/"
const POOL_3D := 24          # world sounds at once
const POOL_UI := 6           # menu sounds at once
const BACK_GAP := 0.2        # s: a screen closing this soon after a back press makes no second sound

## name -> [group, file stems (a trailing * means _000.._004), dB, pitch wander, bus]
const SOUNDS := {
	# Menus (UI bus).
	"ui_move": ["ui", ["tick_002"], -10.0, 0.04, "UI"],
	"ui_select": ["ui", ["select_002"], -6.0, 0.02, "UI"],
	"ui_back": ["ui", ["back_002"], -6.0, 0.02, "UI"],
	"ui_switch": ["ui", ["switch_003"], -8.0, 0.03, "UI"],
	"ui_open": ["ui", ["maximize_006"], -6.0, 0.0, "UI"],
	"ui_close": ["ui", ["minimize_006"], -7.0, 0.0, "UI"],
	"phone_open": ["ui", ["open_002"], -5.0, 0.0, "UI"],
	"phone_close": ["ui", ["close_002"], -6.0, 0.0, "UI"],
	"tip_in": ["ui", ["glass_002"], -9.0, 0.0, "UI"],
	"tip_done": ["ui", ["confirmation_002"], -10.0, 0.0, "UI"],
	"toast": ["ui", ["pluck_001"], -13.0, 0.03, "UI"],
	# Feet (SFX bus, at the player).
	"step_concrete": ["foot", ["footstep_concrete_*"], -9.0, 0.08, "SFX"],
	"step_wood": ["foot", ["footstep_wood_*"], -10.0, 0.08, "SFX"],
	"step_carpet": ["foot", ["footstep_carpet_*"], -8.0, 0.08, "SFX"],
	"land": ["foot", ["impact_soft_heavy_000", "impact_soft_heavy_001", "impact_soft_heavy_002"], -6.0, 0.06, "SFX"],
	"jump": ["foot", ["impact_soft_medium_000", "impact_soft_medium_001", "impact_soft_medium_002"], -12.0, 0.06, "SFX"],
	# Guns, by weapons.gd name (SFX bus, at the muzzle).
	"wren": ["weapons", ["laser_small_*"], -6.0, 0.05, "SFX"],
	"moth": ["weapons", ["laser_small_*"], -9.0, 0.08, "SFX"],
	"bellows": ["weapons", ["laser_large_*"], -3.0, 0.05, "SFX"],
	"lantern": ["weapons", ["laser_retro_*"], -6.0, 0.04, "SFX"],
	"needle": ["weapons", ["laser_large_*"], -2.0, 0.03, "SFX"],
	"cannon": ["weapons", ["laser_small_*"], -12.0, 0.08, "SFX"],
	"missile": ["weapons", ["thruster_fire_000", "thruster_fire_001", "thruster_fire_002"], -4.0, 0.05, "SFX"],
	"flare": ["weapons", ["force_field_000"], -8.0, 0.05, "SFX"],
	"pulse": ["weapons", ["laser_retro_*"], -10.0, 0.08, "SFX"],
	"repeater": ["weapons", ["laser_retro_*"], -11.0, 0.08, "SFX"],
	"turret": ["weapons", ["laser_large_*"], -8.0, 0.06, "SFX"],
	"seeker": ["weapons", ["thruster_fire_000", "thruster_fire_001"], -6.0, 0.05, "SFX"],
	"hit_machine": ["weapons", ["impact_metal_*"], -6.0, 0.08, "SFX"],
	"hit_body": ["foot", ["impact_soft_medium_000", "impact_soft_medium_001", "impact_soft_medium_002"], -4.0, 0.12, "SFX"],   # a round in flesh (enemies.gd)
	"body_fall": ["foot", ["impact_soft_heavy_000", "impact_soft_heavy_001", "impact_soft_heavy_002"], -3.0, 0.1, "SFX"],
	"punch": ["foot", ["impact_soft_heavy_000", "impact_soft_heavy_001", "impact_soft_heavy_002"], -5.0, 0.15, "SFX"],
	"hit_wall": ["weapons", ["impact_generic_light_*"], -14.0, 0.1, "SFX"],
	"blast": ["weapons", ["explosion_crunch_*"], -2.0, 0.06, "SFX"],
	"blast_big": ["weapons", ["low_frequency_explosion_000", "low_frequency_explosion_001"], 0.0, 0.04, "SFX"],
	"draw": ["weapons", ["impact_metal_light_000", "impact_metal_light_001", "impact_metal_light_002"], -10.0, 0.05, "SFX"],
	"holster": ["weapons", ["impact_plate_light_000", "impact_plate_light_001", "impact_plate_light_002"], -12.0, 0.05, "SFX"],
	"reload_out": ["weapons", ["impact_plate_light_000", "impact_plate_light_001", "impact_plate_light_002"], -9.0, 0.04, "SFX"],
	"reload_in": ["weapons", ["impact_metal_medium_000", "impact_metal_medium_001", "impact_metal_medium_002"], -8.0, 0.04, "SFX"],
	# Fishing (fishing.gd calls these; stand-ins from the packs already here).
	"fish_ready": ["weapons", ["impact_plate_light_000", "impact_plate_light_001"], -14.0, 0.05, "SFX"],
	"fish_cast": ["foot", ["impact_soft_medium_000", "impact_soft_medium_001"], -8.0, 0.1, "SFX"],
	"fish_splash": ["foot", ["impact_soft_heavy_000", "impact_soft_heavy_001", "impact_soft_heavy_002"], -5.0, 0.12, "SFX"],
	"fish_nibble": ["ui", ["tick_002"], -12.0, 0.1, "SFX"],
	"fish_bite": ["ui", ["glass_002"], -2.0, 0.03, "SFX"],
	"fish_hook": ["weapons", ["impact_metal_light_000", "impact_metal_light_001"], -8.0, 0.05, "SFX"],
	"fish_run": ["foot", ["impact_soft_heavy_000", "impact_soft_heavy_002"], -9.0, 0.15, "SFX"],
	"fish_reel": ["ui", ["tick_002"], -11.0, 0.03, "SFX"],
	"fish_snap": ["weapons", ["impact_plate_light_000", "impact_plate_light_002"], -2.0, 0.05, "SFX"],
	"fish_land": ["ui", ["confirmation_002"], -4.0, 0.0, "UI"],
	# Vehicles.
	# The player's vehicle knocking into things and landing (feel.gd plays these with its shake and rumble).
	"car_bump": ["weapons", ["impact_generic_light_*"], -6.0, 0.1, "SFX"],
	"car_crash": ["weapons", ["impact_metal_*"], -3.0, 0.08, "SFX"],
	"car_land": ["foot", ["impact_soft_heavy_000", "impact_soft_heavy_001", "impact_soft_heavy_002"], -4.0, 0.08, "SFX"],
	"door_open": ["vehicles", ["door_open_000"], -10.0, 0.03, "SFX"],
	# Thunder (storm.gd's `struck`; `thunder` plays it on its own player, so a menu sound never cuts it off).
	"thunder_near": ["ambience", ["thunder_near_000", "thunder_near_001"], -1.0, 0.06, "Ambience"],
	"thunder_far": ["ambience", ["thunder_far_000", "thunder_far_001", "thunder_far_002"], -4.0, 0.1, "Ambience"],
	"door_close": ["vehicles", ["door_close_000"], -10.0, 0.03, "SFX"],
}
## Engine loops for the vehicle the player is in: [file, dB at idle, dB at top speed, pitch at idle, at top].
const ENGINES := {
	"ground": ["car_engine_0", -15.0, -6.0, 0.7, 1.9],
	"hover": ["space_engine_low_000", -14.0, -7.0, 0.8, 1.3],
	"jet": ["space_engine_large_000", -12.0, -4.0, 0.75, 1.4],
	"boat": ["car_engine_0", -14.0, -5.0, 0.5, 1.45],   # the car file, low and slow (boat_drive.gd `engine_voice` per hull)
}
## Ground vehicles share one engine file; each kind gets its own voice from it: [pitch x, dB +].
## Small and light runs high and thin, big and heavy low and loud. Kinds not listed use [1, 0].
const ENGINE_VOICE := {
	"motorcycle": [1.45, -1.0], "buggy": [1.25, 0.0], "city pod": [1.35, -4.0], "track special": [1.2, 2.0],
	"supercar": [1.1, 1.5], "saloon": [0.95, -1.5], "muscle coupe": [0.78, 2.5], "off-roader": [0.85, 1.0],
	"pickup": [0.8, 1.0], "courier van": [0.75, 0.0], "shuttle bus": [0.6, 2.0],
}
## Tyre screech for a ground car sliding: [file, dB at full, pitch at the first of a slide, at full].
const SCREECH := ["tyre_screech", -5.0, 0.88, 1.12]
const SCREECH_FROM := 9.0     # degrees of drift angle before the tyres squeal...
const SCREECH_FULL := 35.0    # ...and at full voice
const SCREECH_PACE := Vector2(5.0, 15.0)   # m/s: silent under the first, full voice past the second
const SCREECH_GRIP := 0.6     # share of the voice when sliding without the handbrake (pushing wide, spinning out)
## Traffic engines: the TRAFFIC_VOICES nearest of traffic.gd's vehicles (it gives the ones within 60 m), on the
## car engine file: [dB at a stop, dB at TRAFFIC_TOP, pitch at a stop, at TRAFFIC_TOP]. Heavy ones run lower, louder.
const TRAFFIC := [-19.0, -10.0, 0.62, 1.3]
const TRAFFIC_VOICES := 4
const TRAFFIC_TOP := 30.0     # m/s
const TRAFFIC_FADE := 0.4     # s to fade a voice in or out as cars come and go
const SOUND_SPEED := 343.0    # m/s, for the pitch bend of a car going by
const THUNDER_NEAR := 1500.0  # m: closer than this, a crack before the rumble
const THUNDER_QUIET := 14.0   # dB down at storm.gd FAR
## Ambience loops on the "Ambience" bus, always running, faded to where the player is (`_ambience`):
## [file, dB] at full; each place sets a share of each.
const AMBIENCE := {
	"rain_out": ["rain_out", -8.0],    # rain in the open
	"rain_in": ["rain_in", -6.0],      # rain on the glass, heard indoors
	"city": ["city_hum", 0.0],         # the city's hum (a quiet file, so 0 dB)
	"room": ["room_hum", -16.0],       # a room at night: air, mains hum, a fridge (indoors and in a bought home)
}
const AMB_FADE := 1.2        # s to settle into a new place's mix
const STRIDE_WALK := 0.75    # m between footsteps walking; a little longer running (`_stride`)
const LAND_FALL := 4.0       # m/s of fall at which landing thuds

var main                     # main.gd: player, world, phone, computer, title, housing, tips
var log_events := false      # LOWLIGHT_SFX_LOG=1: print each sound played (headless tests)
var played := {}             # name -> times played (tests read this)
var _streams := {}           # path -> AudioStream
var _last_file := {}         # name -> path last picked
var _ui: Array[AudioStreamPlayer] = []
var _w: Array[AudioStreamPlayer3D] = []
var _next_ui := 0
var _next_w := 0
var _rng := RandomNumberGenerator.new()
var _menu := {}              # screen -> was it up last frame
var _back_at := -10.0
var _tip_state := "idle"
var _step := 0.0             # m walked since the last footstep
var _was_floor := true
var _was_vy := 0.0
var _car = null              # the vehicle the engine loop belongs to
var _engine: AudioStreamPlayer3D
var _engine_kind := ""
var _drawn := false
var _reloading := false
var _wired := false
var _hit_clock := 0.0        # limits how many hit sounds a burst makes
var _amb := {}               # AMBIENCE name -> AudioStreamPlayer
var amb_mix := {}            # name -> share now (0..1); tests read this
var _screech: AudioStreamPlayer3D
var screech_amount := 0.0    # 0..1, smoothed (tests read this)
var _traffic_v: Array[AudioStreamPlayer3D] = []
var _traffic_car := PackedInt32Array()     # traffic.gd vehicle index per voice, -1 free
var _traffic_level := PackedFloat32Array() # each voice's fade, 0..1
var traffic_heard := 0                     # voices sounding (tests read this)
var _thunder: Array[AudioStreamPlayer] = []
var _next_thunder := 0
var _thunder_due: Array = []               # [seconds left, distance]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # menus are heard while the title pauses the game
	_rng.seed = Time.get_ticks_usec()         # not world generation: it may differ each run
	log_events = OS.get_environment("LOWLIGHT_SFX_LOG") == "1"
	for bus in ["SFX", "UI", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in POOL_UI:
		var p := AudioStreamPlayer.new()
		p.bus = "UI"
		add_child(p)
		_ui.append(p)
	Game.message.connect(func(_t: String) -> void: play("toast"))
	for k in AMBIENCE:
		var s := _stream("%sambience/%s.ogg" % [ROOT, AMBIENCE[k][0]])
		if s == null:
			continue
		s = s.duplicate()
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		_amb[k] = p
		amb_mix[k] = 0.0
	for i in 2:
		var t := AudioStreamPlayer.new()
		t.bus = "Ambience"
		add_child(t)
		_thunder.append(t)


## Called once main.gd has built the world: the 3D players must live in the 3D view to be heard
## from its camera.
func attach() -> void:
	var holder := Node3D.new()
	holder.name = "SfxPool"
	main.world.add_child(holder)
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 6.0
		p.max_distance = 260.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		holder.add_child(p)
		_w.append(p)
	_engine = AudioStreamPlayer3D.new()
	_engine.bus = "SFX"
	_engine.unit_size = 10.0
	holder.add_child(_engine)
	_screech = AudioStreamPlayer3D.new()
	_screech.bus = "SFX"
	_screech.unit_size = 10.0
	_screech.stream = _looped("%svehicles/%s.ogg" % [ROOT, SCREECH[0]])
	holder.add_child(_screech)
	var hum := _looped("%svehicles/%s.ogg" % [ROOT, ENGINES["ground"][0]])
	for i in TRAFFIC_VOICES:
		var v := AudioStreamPlayer3D.new()
		v.bus = "SFX"
		v.unit_size = 7.0
		v.max_distance = 90.0
		v.stream = hum
		holder.add_child(v)
		_traffic_v.append(v)
		_traffic_car.append(-1)
		_traffic_level.append(0.0)
	var combat = main.world.combat
	if combat != null and combat.weapons != null:
		combat.weapons.fired.connect(_on_fired)
		combat.weapons.round_stopped.connect(_on_struck)
		combat.weapons.exploded.connect(_on_exploded)
	_wired = true


## A menu or other flat sound.
func play(name: String) -> void:
	var s := _pick(name)
	if s.is_empty():
		return
	var p := _ui[_next_ui]
	_next_ui = (_next_ui + 1) % _ui.size()
	p.stream = s["stream"]
	p.volume_db = s["db"]
	p.pitch_scale = s["pitch"]
	p.bus = s["bus"]
	p.play()


## A sound out in the world at `at`.
func play_at(name: String, at: Vector3, db_add := 0.0, pitch_mul := 1.0) -> void:
	if _w.is_empty():
		return
	var s := _pick(name)
	if s.is_empty():
		return
	var p := _w[_next_w]
	_next_w = (_next_w + 1) % _w.size()
	p.global_position = at
	p.stream = s["stream"]
	p.volume_db = float(s["db"]) + db_add
	p.pitch_scale = float(s["pitch"]) * pitch_mul
	p.play()


func _pick(name: String) -> Dictionary:
	if not SOUNDS.has(name):
		return {}
	var row: Array = SOUNDS[name]
	var files: Array = []
	for stem in row[1]:
		if String(stem).ends_with("*"):
			for i in 5:
				files.append("%s%03d" % [String(stem).trim_suffix("*"), i])
		else:
			files.append(stem)
	var path := ""
	for tries in 3:
		path = "%s%s/%s.ogg" % [ROOT, row[0], files[_rng.randi() % files.size()]]
		if path != _last_file.get(name, "") or files.size() == 1:
			break
	_last_file[name] = path
	var stream := _stream(path)
	if stream == null:
		return {}
	played[name] = int(played.get(name, 0)) + 1
	if log_events:
		print("SFX ", name, " ", path.get_file())
	var wander: float = row[3]
	return {"stream": stream, "db": float(row[2]), "pitch": 1.0 + _rng.randf_range(-wander, wander), "bus": row[4]}


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _streams[path]


## A looping copy of the file at `path`, or null.
func _looped(path: String) -> AudioStream:
	var s := _stream(path)
	if s == null:
		return null
	s = s.duplicate()
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s


func _process(delta: float) -> void:
	var master := float(Game.audio["master"])
	_level("SFX", master * float(Game.audio["sfx"]))
	_level("UI", master * float(Game.audio["ui"]))
	_level("Ambience", master * float(Game.audio["ambience"]))
	if main == null or not _wired:
		return
	_hit_clock = maxf(0.0, _hit_clock - delta)
	_screens()
	_ambience(delta)
	_thunder_clock(delta)
	if main.title.visible:
		_engine_off()
		_traffic_off()
		return
	_feet(delta)
	_guns()
	_vehicle()
	_tyres(delta)
	_traffic(delta)


func _level(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))


# --- screens --------------------------------------------------------------------------------

func _screens() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var up := {
		"phone": main.phone.is_open,
		"computer": main.computer.visible,
		"title": main.title.visible,
		"board": main.housing != null and String(main.housing.ui) in ["listings", "catalogue", "shop", "finish", "read"],
	}
	for k in up:
		var was: bool = _menu.get(k, up[k])
		if up[k] and not was:
			play("phone_open" if k == "phone" else "ui_open")
		elif was and not up[k] and now - _back_at > BACK_GAP:
			play("phone_close" if k == "phone" else "ui_close")
	_menu = up
	var t = main.tips
	if t != null:
		if t.state == "in" and _tip_state != "in" and t.replaying <= 0.0:
			play("tip_in")
		elif t.state == "done" and _tip_state == "in" and t.replaying <= 0.0:
			play("tip_done")
		_tip_state = t.state


## Menu keys, heard before main.gd routes them (this node is its child, so it sees them first).
func _input(event: InputEvent) -> void:
	if main == null or not _wired:
		return
	var menu: bool = main.phone.is_open or main.computer.visible or main.title.visible \
		or bool(_menu.get("board", false))
	if not menu or event.is_echo():
		return
	var kind := ""
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_UP, KEY_DOWN, KEY_W, KEY_S: kind = "ui_move"
			KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D: kind = "ui_switch"
			KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE: kind = "ui_select"
			KEY_ESCAPE, KEY_BACKSPACE: kind = "ui_back"
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN: kind = "ui_move"
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER: kind = "ui_switch"
			JOY_BUTTON_A, JOY_BUTTON_START: kind = "ui_select"
			JOY_BUTTON_B: kind = "ui_back"
	if kind == "":
		return
	if kind == "ui_back":
		_back_at = Time.get_ticks_msec() / 1000.0
	play(kind)


# --- ambience -------------------------------------------------------------------------------

## The rain and the city's hum, mixed for where the player is: out in the open, under the Crown's
## deck (dry, the rain further off), indoors (rain on the glass), in a vehicle, or high in the air.
func _ambience(delta: float) -> void:
	var p = main.player
	var at: Vector3 = p.global_position
	var want := {"rain_out": 1.0, "rain_in": 0.0, "city": 1.0, "room": 0.0}
	var vfx = main.world.vfx
	if main.world.indoors(at):
		want = {"rain_out": 0.0, "rain_in": 1.0, "city": 0.15, "room": 1.0}
	elif vfx != null and vfx.sheltered(at):
		want = {"rain_out": 0.3, "rain_in": 0.0, "city": 1.0, "room": 0.0}
	elif p.vehicle != null:
		var high := clampf((at.y - 40.0) / 160.0, 0.0, 1.0)   # the city falls away as you climb
		want = {"rain_out": 0.55, "rain_in": 0.0, "city": 0.6 * (1.0 - high) + 0.1, "room": 0.0}
	var k := minf(1.0, delta / AMB_FADE)
	for name in _amb:
		var share: float = lerpf(float(amb_mix[name]), float(want[name]), k)
		amb_mix[name] = share
		var pl: AudioStreamPlayer = _amb[name]
		pl.volume_db = float(AMBIENCE[name][1]) + linear_to_db(maxf(share, 0.0001))
		if share > 0.01 and not pl.playing:
			pl.play(_rng.randf() * pl.stream.get_length() * 0.9)   # start part-way in, so loops do not line up
		elif share <= 0.01 and pl.playing:
			pl.stop()


# --- feet -----------------------------------------------------------------------------------

func _feet(delta: float) -> void:
	var p = main.player
	if p.vehicle != null or main.phone.is_open or main.computer.visible:
		_step = 0.0
		_was_floor = true
		return
	var floor: bool = p.is_on_floor()
	var at: Vector3 = p.global_position
	if floor and not _was_floor:
		if -_was_vy >= LAND_FALL:
			play_at("land", at, clampf((-_was_vy - LAND_FALL) * 0.6, 0.0, 6.0))
		else:
			play_at(_surface(at), at, -2.0)
		_step = 0.0
	elif not floor and _was_floor and p.velocity.y > 2.0:
		play_at("jump", at)
	if floor:
		var flat := Vector2(p.velocity.x, p.velocity.z).length()
		if flat > 0.6:
			_step += flat * delta
			if _step >= _stride(flat):
				_step = 0.0
				play_at(_surface(at), at, -3.0 if flat < 2.5 else 0.0)
		else:
			_step = _stride(1.4) * 0.6   # the first step after standing comes quickly
	_was_floor = floor
	_was_vy = p.velocity.y


func _stride(speed: float) -> float:
	return STRIDE_WALK + maxf(0.0, speed - 1.6) * 0.12


## Concrete outdoors, wood in the penthouse, carpet in a bought home.
func _surface(at: Vector3) -> String:
	var h = main.housing
	if h != null and h.covers(at):
		return "step_carpet"
	if main.world.indoors(at):
		return "step_wood"
	return "step_concrete"


# --- guns on foot ---------------------------------------------------------------------------

func _guns() -> void:
	var f = main.world.foot
	if f == null:
		return
	var at: Vector3 = main.player.global_position + Vector3(0.0, 1.2, 0.0)
	if f.drawn != _drawn:
		play_at("draw" if f.drawn else "holster", at)
		_drawn = f.drawn
	var r: bool = f.reloading > 0.0
	if r != _reloading:
		play_at("reload_out" if r else "reload_in", at)
		_reloading = r


func _on_fired(name: String, at: Vector3, team: int) -> void:
	# The enemy's rounds are a touch quieter than the player's, so his own gun leads.
	play_at(name, at, 0.0 if team == 0 else -3.0)


func _on_struck(at: Vector3, machine: bool) -> void:
	if _hit_clock > 0.0:
		return
	_hit_clock = 0.06 if machine else 0.1
	play_at("hit_machine" if machine else "hit_wall", at)


func _on_exploded(at: Vector3, scale: float) -> void:
	play_at("blast_big" if scale >= 4.0 else "blast", at, clampf(scale - 2.0, -6.0, 4.0), clampf(1.3 - scale * 0.08, 0.7, 1.2))


# --- the player's vehicle -------------------------------------------------------------------

func _vehicle() -> void:
	var car = main.player.vehicle
	if car != _car:
		if car != null:
			play_at("door_close", car.global_position)
		elif _car != null and is_instance_valid(_car):
			play_at("door_open", _car.global_position)
		_car = car
		_engine_off()
	if car == null:
		return
	var kind := "ground"
	if car.flyer:
		kind = "jet" if car.jet != null and car.jet.mode == "jet" else "hover"
	elif car.get("boat") == true:
		kind = "boat"
	if kind != _engine_kind:
		var row: Array = ENGINES[kind]
		var s := _stream("%svehicles/%s.ogg" % [ROOT, row[0]])
		if s == null:
			return
		s = s.duplicate()
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_engine.stream = s
		_engine.play()
		_engine_kind = kind
		if log_events:
			print("SFX engine ", kind)
	var row: Array = ENGINES[kind]
	var top: float = maxf(car.max_speed, 1.0)
	if kind != "ground":
		top = maxf(top, 40.0)
	var share := clampf(car.velocity.length() / top, 0.0, 1.0)
	if Game.paused:
		share = 0.0   # a screen is up (the phone at the wheel): time has stopped, so the engine idles
	_engine.global_position = car.global_position
	var voice: Array = ENGINE_VOICE.get(str(car.spec.get("kind", "")), [1.0, 0.0]) if kind == "ground" else [1.0, 0.0]
	if kind == "boat":
		voice = car.engine_voice
	_engine.volume_db = lerpf(row[1], row[2], share) + float(voice[1])
	_engine.pitch_scale = lerpf(row[3], row[4], share) * float(voice[0])


func _engine_off() -> void:
	if _engine != null and _engine.playing:
		_engine.stop()
	_engine_kind = ""
	if _screech != null and _screech.playing:
		_screech.stop()
	screech_amount = 0.0


# --- tyres ----------------------------------------------------------------------------------

## The tyres of the ground car he drives squeal with its drift angle (car.gd `slip`) and speed: fuller with the
## handbrake slide than when it only pushes wide; never on open ground (dirt does not squeal) or in the air.
func _tyres(delta: float) -> void:
	var car = main.player.vehicle
	var want := 0.0
	if car != null and _engine_kind == "ground" and not Game.paused and car.is_on_floor() and not bool(car.get("off_road")):
		var angle := clampf((float(car.slip) - SCREECH_FROM) / (SCREECH_FULL - SCREECH_FROM), 0.0, 1.0)
		var pace := Vector2(car.velocity.x, car.velocity.z).length()
		want = angle * clampf((pace - SCREECH_PACE.x) / (SCREECH_PACE.y - SCREECH_PACE.x), 0.0, 1.0)
		if not bool(car.sliding):
			want *= SCREECH_GRIP
	# Bites in quickly, lets go a little slower.
	screech_amount = move_toward(screech_amount, want, delta * (10.0 if want > screech_amount else 5.0))
	if _screech == null or _screech.stream == null:
		return
	if screech_amount < 0.01 or car == null:
		if _screech.playing:
			_screech.stop()
		return
	_screech.global_position = car.global_position
	_screech.volume_db = float(SCREECH[1]) + linear_to_db(screech_amount)
	_screech.pitch_scale = lerpf(SCREECH[2], SCREECH[3], screech_amount)
	if not _screech.playing:
		_screech.play(_rng.randf() * _screech.stream.get_length())
		played["screech"] = int(played.get("screech", 0)) + 1
		if log_events:
			print("SFX screech")


# --- traffic --------------------------------------------------------------------------------

## Engines on the traffic nearest him. Each voice keeps its car while that car stays among the nearest, fading in
## and out as cars come and go, and bends its pitch with how fast the car closes on or leaves him (Doppler).
func _traffic(delta: float) -> void:
	var tr = main.world.get_node_or_null("Traffic")
	if tr == null or _traffic_v.is_empty() or _traffic_v[0].stream == null:
		return
	var ear: Vector3 = main.player.global_position
	var ear_vel: Vector3 = main.player.velocity
	if main.player.vehicle != null:
		ear = main.player.vehicle.global_position
		ear_vel = main.player.vehicle.velocity
	var cam = main.view3d.get_camera_3d() if main.view3d != null else null
	if cam != null:
		ear = cam.global_position
	var cars: Array = [] if Game.paused else tr.near_cars()
	cars.sort_custom(func(a, b) -> bool: return ear.distance_squared_to(a[1]) < ear.distance_squared_to(b[1]))
	var want := {}
	for n in mini(TRAFFIC_VOICES, cars.size()):
		want[int(cars[n][0])] = cars[n]
	# Voices whose car is still wanted keep it; the rest fade out and come free.
	for v in TRAFFIC_VOICES:
		var id := _traffic_car[v]
		if id != -1 and want.has(id):
			continue
		_traffic_level[v] = move_toward(_traffic_level[v], 0.0, delta / TRAFFIC_FADE)
		if _traffic_level[v] <= 0.0:
			_traffic_car[v] = -1
			if _traffic_v[v].playing:
				_traffic_v[v].stop()
	# New cars take free voices.
	for id in want:
		if id in _traffic_car:
			continue
		for v in TRAFFIC_VOICES:
			if _traffic_car[v] == -1:
				_traffic_car[v] = id
				_traffic_level[v] = 0.0
				_traffic_v[v].play(_rng.randf() * _traffic_v[v].stream.get_length())
				break
	traffic_heard = 0
	for v in TRAFFIC_VOICES:
		var id := _traffic_car[v]
		if id == -1:
			continue
		var p := _traffic_v[v]
		if want.has(id):
			_traffic_level[v] = move_toward(_traffic_level[v], 1.0, delta / TRAFFIC_FADE)
			var row: Array = want[id]
			var at: Vector3 = row[1]
			var vel: Vector3 = row[2]
			p.global_position = at
			var share := clampf(vel.length() / TRAFFIC_TOP, 0.0, 1.0)
			var heavy: bool = row[3]
			var voice := 0.86 + 0.28 * float((id * 2654435761) % 1000) / 1000.0   # each car its own note
			if heavy:
				voice *= 0.68
			var away := (at - ear).normalized()
			var apart := (vel - ear_vel).dot(away)   # m/s it pulls away (negative: closing)
			var bend := clampf(SOUND_SPEED / (SOUND_SPEED + apart), 0.8, 1.25)
			p.pitch_scale = lerpf(TRAFFIC[2], TRAFFIC[3], share) * voice * bend
			p.volume_db = lerpf(TRAFFIC[0], TRAFFIC[1], share) + (3.0 if heavy else 0.0) \
				+ linear_to_db(maxf(_traffic_level[v], 0.0001))
		else:
			p.volume_db = TRAFFIC[0] + linear_to_db(maxf(_traffic_level[v], 0.0001))
		if p.playing:
			traffic_heard += 1


func _traffic_off() -> void:
	for v in _traffic_v.size():
		if _traffic_v[v].playing:
			_traffic_v[v].stop()
		_traffic_car[v] = -1
		_traffic_level[v] = 0.0
	traffic_heard = 0


# --- thunder --------------------------------------------------------------------------------

## storm.gd's `struck`: lightning `distance` metres off. The thunder comes that many seconds later at the speed of
## sound, and quieter and darker the further off it was.
func thunder(distance: float) -> void:
	_thunder_due.append([distance / SOUND_SPEED, distance])


func _thunder_clock(delta: float) -> void:
	var i := 0
	while i < _thunder_due.size():
		_thunder_due[i][0] -= delta
		if _thunder_due[i][0] > 0.0:
			i += 1
			continue
		var distance: float = _thunder_due[i][1]
		_thunder_due.remove_at(i)
		var s := _pick("thunder_near" if distance < THUNDER_NEAR else "thunder_far")
		if s.is_empty():
			continue
		var far := clampf((distance - 500.0) / 4000.0, 0.0, 1.0)
		# Indoors it comes through the glass; in a car through the roof.
		var muffle := 0.0
		if main != null and main.player != null:
			if main.world.indoors(main.player.global_position):
				muffle = -7.0
			elif main.player.vehicle != null:
				muffle = -4.0
		var p := _thunder[_next_thunder]
		_next_thunder = (_next_thunder + 1) % _thunder.size()
		p.stream = s["stream"]
		p.volume_db = float(s["db"]) - THUNDER_QUIET * far + muffle
		p.pitch_scale = float(s["pitch"]) * lerpf(1.0, 0.85, far)
		p.play()
