extends Node3D
## The one audio manager (`world.audio`, made last in world.gd's `_ready`). Every sound is
## synthesised at startup (synth.gd and its recipe files) on a worker thread into
## AudioStreamWAVs and cached here; nothing is loaded from disk. Like vfx.gd it only reads
## the world: soundscape.gd (ambience, on foot, the interface) and machines.gd (vehicles,
## traffic, combat) look at public state each frame and call `play` and `set_loop`;
## music.gd sequences the score.
##
## API:
## - `play(name, at = null, db := 0.0, pitch := 1.0)`: a one-shot from the SOUNDS table, in
##   3D at `at` (a Vector3) if the entry has a `unit` size, else flat. Pooled players.
## - `set_loop(key, name, level, pitch := 1.0, at = null)`: a continuous sound on channel
##   `key`, `level` 0..1 (linear), eased every frame so nothing pops; level 0 stops it. A
##   positional channel asked to jump far fades out, moves and fades back in.
## - `play_later(delay, name, at, db)`: the same, a little later.
## - `muffle_world(hz)`, `duck_world(db)`, `engine_load(hz)`: the world and vehicle filters.
## Buses (made in code): Master <- world <- ambience, sfx <- vehicle; Master <- foley (the
## player's own steps and hands, never muffled), ui, music.
## Master ends in a hard limiter at -1.5 dB so nothing clips.
##
## To add a sound: a recipe method in synth_*.gd named like the sound, and an entry in
## SOUNDS. LOWLIGHT_AUDIO=off (world.gd) makes no audio node at all.

const Recipes := preload("res://scripts/synth_world.gd")
const Scape := preload("res://scripts/soundscape.gd")
const Machines := preload("res://scripts/machines.gd")
const Music := preload("res://scripts/music.gd")

const BUSES := [["world", "Master"], ["ambience", "world"], ["sfx", "world"], ["vehicle", "sfx"],
	["foley", "Master"], ["ui", "Master"], ["music", "Master"]]
const VOICES := 24             # most sounds playing at once: one-shots, loops and music notes
const LOOP_VOICES := 14        # loops sounding at once; one that cannot start waits for room
const POOL_3D := 14            # one-shot players in the world
const POOL_2D := 10            # and flat ones (interface, the player's own vehicle and guns)
const FADE_IN := 1.5           # s the whole mix fades in at the start and back after a pause
const EASE := 10.0             # 1/s: loops follow their level and pitch this fast
const JUMP := 12.0             # m: a positional loop moved further than this fades across
const SEED := 2077
const OPEN := 20000.0          # Hz: a filter left open

## name -> settings over DEFAULT: bus, db (level), vary (random pitch and level share per
## play), max (instances at once), cool (s between plays), loop, unit (m at which a 3D sound
## is at full level; 0 = flat), far (m beyond which it is silent).
const DEFAULT := {"bus": "sfx", "db": -6.0, "vary": 0.05, "max": 3, "cool": 0.0, "loop": false, "unit": 0.0, "far": 120.0}
const SOUNDS := {
	# vehicles: loops driven by machines.gd
	"eng_whine": {"bus": "vehicle", "db": -10.0, "loop": true},
	"eng_rumble": {"bus": "vehicle", "db": -8.0, "loop": true},
	"eng_four": {"bus": "vehicle", "db": -10.0, "loop": true},
	"eng_diesel": {"bus": "vehicle", "db": -8.0, "loop": true},
	"eng_electric": {"bus": "vehicle", "db": -12.0, "loop": true},
	"eng_buzz": {"bus": "vehicle", "db": -11.0, "loop": true},
	"eng_rasp": {"bus": "vehicle", "db": -11.0, "loop": true},
	"turbine": {"bus": "vehicle", "db": -12.0, "loop": true},
	"jet_roar": {"bus": "vehicle", "db": -12.0, "loop": true},
	"afterburner": {"bus": "vehicle", "db": -9.0, "loop": true},
	"rush": {"bus": "sfx", "db": -16.0, "loop": true},
	"buffet": {"bus": "sfx", "db": -12.0, "loop": true},
	"tyre_roll": {"bus": "sfx", "db": -14.0, "loop": true},
	"tyre_wet": {"bus": "sfx", "db": -20.0, "loop": true},
	"squeal": {"bus": "sfx", "db": -17.0, "loop": true},
	"wind": {"bus": "ambience", "db": -16.0, "loop": true},
	"rain_roof": {"bus": "ambience", "db": -22.0, "loop": true},
	"traffic_pass": {"bus": "sfx", "db": -10.0, "loop": true, "unit": 6.0, "far": 70.0},
	"air_whine": {"bus": "ambience", "db": -14.0, "loop": true, "unit": 25.0, "far": 260.0},
	"bogey_buzz": {"bus": "sfx", "db": -6.0, "loop": true, "unit": 25.0, "far": 600.0},
	"bogey_heavy": {"bus": "sfx", "db": -4.0, "loop": true, "unit": 40.0, "far": 700.0},
	"missile_loop": {"bus": "sfx", "db": -8.0, "loop": true, "unit": 12.0, "far": 400.0},
	"cannon_loop": {"bus": "sfx", "db": -6.0, "loop": true},
	"lock_search": {"bus": "ui", "db": -26.0, "loop": true},
	"lock_tone": {"bus": "ui", "db": -28.0, "loop": true},
	"warn_loop": {"bus": "ui", "db": -20.0, "loop": true},
	"hull_alarm": {"bus": "ui", "db": -22.0, "loop": true},
	# vehicle events
	"land_thud": {"db": -8.0, "vary": 0.08, "cool": 0.3},
	"crash": {"db": -6.0, "vary": 0.08, "cool": 0.4},
	"door_car": {"db": -12.0},
	"canopy": {"db": -14.0},
	"mode_clunk": {"db": -10.0, "cool": 0.3},
	# weapons and combat
	"cannon_tail": {"db": -8.0, "cool": 0.1},
	"gun_pulse": {"db": -6.0, "vary": 0.08, "max": 4, "cool": 0.06, "unit": 50.0, "far": 650.0},
	"gun_repeater": {"db": -6.0, "vary": 0.08, "max": 4, "cool": 0.05, "unit": 50.0, "far": 650.0},
	"gun_turret": {"db": -4.0, "vary": 0.06, "max": 3, "cool": 0.1, "unit": 50.0, "far": 700.0},
	"missile_launch": {"db": -2.0, "max": 2, "cool": 0.1, "unit": 40.0, "far": 600.0},
	"flare": {"db": -8.0, "cool": 0.2},
	"explosion": {"db": 1.0, "vary": 0.1, "max": 3, "cool": 0.05, "unit": 80.0, "far": 900.0},
	"explosion_far": {"db": -2.0, "vary": 0.1, "max": 2, "cool": 0.1},
	"hit_hull": {"db": -4.0, "vary": 0.1, "cool": 0.08},
	"hit_shield": {"db": -8.0, "vary": 0.1, "cool": 0.08},
	"hit_tick": {"bus": "ui", "db": -22.0, "vary": 0.1, "max": 2, "cool": 0.06},
	"splash": {"bus": "ui", "db": -14.0, "cool": 0.3},
	"overheat": {"db": -14.0, "cool": 1.0},
	"disabled": {"db": -8.0, "cool": 2.0},
	"repair": {"bus": "ui", "db": -16.0, "cool": 1.0},
	# the city: ambience loops driven by soundscape.gd
	"rain": {"bus": "ambience", "db": -17.0, "loop": true},
	"drip": {"bus": "ambience", "db": -14.0, "loop": true},
	"city_hum": {"bus": "ambience", "db": -18.0, "loop": true},
	"sea": {"bus": "ambience", "db": -17.0, "loop": true},
	"neon": {"bus": "ambience", "db": -16.0, "loop": true, "unit": 2.0, "far": 18.0},
	"steam": {"bus": "ambience", "db": -14.0, "loop": true, "unit": 3.0, "far": 30.0},
	"market": {"bus": "ambience", "db": -12.0, "loop": true, "unit": 10.0, "far": 70.0},
	"sizzle": {"bus": "ambience", "db": -16.0, "loop": true, "unit": 2.5, "far": 22.0},
	"holo": {"bus": "ambience", "db": -16.0, "loop": true, "unit": 10.0, "far": 70.0},
	"dam": {"bus": "ambience", "db": -6.0, "loop": true, "unit": 40.0, "far": 350.0},
	"vent": {"bus": "ambience", "db": -20.0, "loop": true},
	"thunder": {"bus": "ambience", "db": -10.0, "vary": 0.12, "max": 2},
	# on foot
	"step_wet": {"bus": "foley", "db": -20.0, "vary": 0.12, "max": 2},
	"step_floor": {"bus": "foley", "db": -21.0, "vary": 0.12, "max": 2},
	"step_metal": {"bus": "foley", "db": -22.0, "vary": 0.1, "max": 2},
	"jump": {"bus": "foley", "db": -22.0, "cool": 0.2},
	"land_foot": {"bus": "foley", "db": -18.0, "cool": 0.2},
	"lift": {"bus": "foley", "db": -14.0, "cool": 1.0},
	"use": {"bus": "ui", "db": -22.0, "cool": 0.1},
	"eat": {"bus": "foley", "db": -14.0, "cool": 1.0},
	"sleep": {"bus": "ui", "db": -14.0, "cool": 2.0},
	# interface
	"ui_up": {"bus": "ui", "db": -18.0, "cool": 0.1},
	"ui_down": {"bus": "ui", "db": -18.0, "cool": 0.1},
	"ui_move": {"bus": "ui", "db": -22.0, "vary": 0.02, "max": 2, "cool": 0.03},
	"ui_select": {"bus": "ui", "db": -18.0, "cool": 0.05},
	"ui_back": {"bus": "ui", "db": -18.0, "cool": 0.05},
	"ui_error": {"bus": "ui", "db": -18.0, "cool": 0.2},
	"pc_hum": {"bus": "ui", "db": -32.0, "loop": true},
	"pc_boot": {"bus": "ui", "db": -18.0, "cool": 0.5},
	"pc_module": {"bus": "ui", "db": -18.0, "cool": 0.05},
	"contract": {"bus": "ui", "db": -16.0, "cool": 0.5},
	"lease": {"bus": "ui", "db": -16.0, "cool": 0.5},
	"deal": {"bus": "ui", "db": -18.0, "cool": 0.2},
	"flip": {"bus": "ui", "db": -20.0, "vary": 0.08, "max": 2, "cool": 0.03},
	"win": {"bus": "ui", "db": -16.0, "cool": 0.5},
	"lose": {"bus": "ui", "db": -18.0, "cool": 0.5},
	"pickup": {"bus": "ui", "db": -16.0, "cool": 0.5},
	"deliver": {"bus": "ui", "db": -15.0, "cool": 0.5},
	"tick": {"bus": "ui", "db": -20.0, "cool": 0.5},
	"rank_up": {"bus": "ui", "db": -15.0, "cool": 1.0},
	"fail": {"bus": "ui", "db": -17.0, "cool": 0.5},
	"waypoint": {"bus": "ui", "db": -17.0, "cool": 0.5},
	"toast": {"bus": "ui", "db": -28.0, "cool": 0.6},
	"buy": {"bus": "ui", "db": -16.0, "cool": 0.3},
	# music instruments (music.gd)
	"mus_pad": {"bus": "music", "db": -10.0, "vary": 0.0, "max": 8},
	"mus_bell": {"bus": "music", "db": -16.0, "vary": 0.0, "max": 3},
	"mus_pluck": {"bus": "music", "db": -16.0, "vary": 0.0, "max": 4},
	"mus_sub": {"bus": "music", "db": -8.0, "vary": 0.0, "max": 2},
	"mus_kick": {"bus": "music", "db": -9.0, "vary": 0.0, "max": 2},
	"mus_hat": {"bus": "music", "db": -21.0, "vary": 0.03, "max": 2},
	"mus_snare": {"bus": "music", "db": -15.0, "vary": 0.03, "max": 2},
}

## A sound being made: a pooled one-shot or a loop channel.
class Voice:
	var player: Node              # AudioStreamPlayer or AudioStreamPlayer3D
	var flat: AudioStreamPlayer
	var spatial: AudioStreamPlayer3D
	var name := ""
	var started := 0.0
	var db := 0.0                 # the level it was asked for, before distance
	# loop channels only
	var level := 0.0
	var target := 0.0
	var pitch := 1.0
	var want_pitch := 1.0
	var moving := false           # fading out to jump to `goal`
	var goal := Vector3.ZERO

	func playing() -> bool:
		return player.playing

	func at() -> Vector3:
		return spatial.global_position if spatial != null else Vector3.INF


var w                             # the world
var enabled := true
var made := false                 # streams are synthesised and handed over
var streams := {}                 # name -> AudioStreamWAV
var spec := {}                    # name -> DEFAULT merged with its SOUNDS entry
var synth_usec := 0               # time the worker thread took to synthesise everything
var busy_usec := 0                # script time in _process, for profiling
var clock := 0.0
var rng := RandomNumberGenerator.new()
var scape                         # soundscape.gd
var machines                      # machines.gd
var music                         # music.gd
var ui_host: Node                 # main.gd, whose phone, computer and housing board soundscape.gd watches

var _shots: Array[Voice] = []     # one-shot pools, 3D then flat
var _loops := {}                  # key -> Voice
var _last := {}                   # name -> clock at its last play
var _bus := {}                    # bus name -> index
var _world_lp: AudioEffectLowPassFilter
var _vehicle_lp: AudioEffectLowPassFilter
var _muffle := OPEN               # world filter target and current, Hz
var _muffle_now := OPEN
var _duck := 0.0                  # world bus duck target and current, dB
var _duck_now := 0.0
var _load := OPEN
var _load_now := OPEN
var _fade := 0.0                  # 0..1 startup fade
var _volumes := {}                # bus -> linear level last applied
var _task := -1
var _made := {}                   # the worker's results, handed over once it is done
var _recorder: AudioEffectRecord
var _ear_at := Vector3.ZERO
var _later: Array = []            # [clock time, name, at, db] for play_later, few at a time


func setup(world) -> void:
	w = world
	rng.seed = SEED
	for n in SOUNDS:
		var s: Dictionary = DEFAULT.duplicate()
		s.merge(SOUNDS[n], true)
		spec[n] = s
	_make_buses()
	# The world renders in a SubViewport, which hears no 3D sound unless told to.
	get_viewport().audio_listener_enable_3d = true
	for i in POOL_3D + POOL_2D:
		_shots.append(_voice(i < POOL_3D))
	scape = Scape.new()
	scape.setup(self, w)
	machines = Machines.new()
	machines.setup(self, w)
	music = Music.new()
	music.setup(self)
	_task = WorkerThreadPool.add_task(_synthesise, false, "synthesise sounds")


## Lets the interface be heard: main.gd hands itself over once its screens exist.
func attach_ui(main: Node) -> void:
	ui_host = main


## Off: everything stops and stays silent until switched back on.
func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		for v in _shots:
			v.player.stop()
		for k in _loops:
			var v: Voice = _loops[k]
			v.player.stop()
			v.level = 0.0


# --- synthesis -----------------------------------------------------------------------------

## Runs on a worker thread: makes every stream into its own dictionary, touching nothing else.
func _synthesise() -> void:
	var started := Time.get_ticks_usec()
	var synth = Recipes.new(SEED)
	for n in SOUNDS:
		_made[n] = synth.make(n, bool(spec[n]["loop"]))
	synth_usec = Time.get_ticks_usec() - started


func _take_streams() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	streams = _made
	_made = {}
	made = true


# --- buses ---------------------------------------------------------------------------------

func _make_buses() -> void:
	for b in BUSES:
		var name: String = b[0]
		var index := AudioServer.get_bus_index(name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, name)
		AudioServer.set_bus_send(index, b[1])
		_bus[name] = index
	_world_lp = AudioEffectLowPassFilter.new()
	_world_lp.cutoff_hz = OPEN
	AudioServer.add_bus_effect(_bus["world"], _world_lp)
	_vehicle_lp = AudioEffectLowPassFilter.new()
	_vehicle_lp.cutoff_hz = OPEN
	AudioServer.add_bus_effect(_bus["vehicle"], _vehicle_lp)
	# A ceiling that only extremes reach. (Godot's compressor was tried as glue and pumped
	# low, long sounds such as explosions down by 10 dB and more, so the mix is set by the
	# table's levels instead.)
	var ceiling := AudioEffectHardLimiter.new()
	ceiling.ceiling_db = -1.5
	AudioServer.add_bus_effect(0, ceiling)
	AudioServer.set_bus_volume_db(0, -80.0)


## Closes the world's low-pass toward `hz` (indoors, under the deck, in a cockpit, paused).
func muffle_world(hz: float) -> void:
	_muffle = hz


func duck_world(db: float) -> void:
	_duck = db


## The player's engine and tyres: the filter opens with the throttle.
func engine_load(hz: float) -> void:
	_load = hz


func _apply_buses(delta: float) -> void:
	var k := minf(1.0, delta * 5.0)
	_muffle_now = _toward(_muffle_now, _muffle, k, _world_lp)
	_load_now = _toward(_load_now, _load, minf(1.0, delta * 8.0), _vehicle_lp)
	if absf(_duck_now - _duck) > 0.05:
		# Down quickly when a menu opens; back up over about FADE_IN when play resumes.
		_duck_now = lerpf(_duck_now, _duck, k if _duck < _duck_now else minf(1.0, delta * 3.0 / FADE_IN))
		AudioServer.set_bus_volume_db(_bus["world"], _duck_now)
	var settings: Dictionary = Game.audio
	_volume(0, float(settings["master"]) * _fade)
	for b in ["music", "ambience", "sfx", "ui"]:
		_volume(_bus[b], float(settings[b]))
	_volume(_bus["foley"], float(settings["sfx"]))


## Eases a filter's cutoff toward `goal` on a log scale; touches the effect only when it moves.
func _toward(now: float, goal: float, k: float, filter: AudioEffectLowPassFilter) -> float:
	if absf(now - goal) < now * 0.01:
		return now
	now = exp(lerpf(log(now), log(goal), k))
	filter.cutoff_hz = now
	return now


func _volume(index: int, level: float) -> void:
	if is_equal_approx(float(_volumes.get(index, -1.0)), level):
		return
	_volumes[index] = level
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 0.0001)))


# --- one-shots ---------------------------------------------------------------------------

func _voice(spatial: bool) -> Voice:
	var v := Voice.new()
	if spatial:
		var p := AudioStreamPlayer3D.new()
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8          # mono sources, softly placed: no hard left/right jumps
		v.spatial = p
		v.player = p
	else:
		var p := AudioStreamPlayer.new()
		v.flat = p
		v.player = p
	add_child(v.player)
	return v


## Plays one sound. `at` places it in the world (if the entry has a `unit`); `db` and
## `pitch` adjust this play. Quietly does nothing for an unknown or not yet made sound.
func play(name: String, at: Variant = null, db := 0.0, pitch := 1.0) -> void:
	if not enabled or not made or not streams.has(name):
		return
	var s: Dictionary = spec[name]
	if clock - float(_last.get(name, -99.0)) < float(s["cool"]):
		return
	var spatial := float(s["unit"]) > 0.0 and at is Vector3
	if spatial and (at as Vector3).distance_to(ear()) > float(s["far"]):
		return
	_last[name] = clock
	var v := _free_voice(name, spatial, int(s["max"]))
	if v == null:
		return
	var vary: float = s["vary"]
	v.name = name
	v.started = clock
	v.db = float(s["db"]) + db + rng.randf_range(-6.0, 6.0) * vary
	v.player.stream = streams[name]
	v.player.bus = s["bus"]
	v.player.pitch_scale = maxf(0.05, pitch * (1.0 + rng.randf_range(-vary, vary)))
	if spatial:
		v.spatial.unit_size = s["unit"]
		v.spatial.max_distance = s["far"]
		v.spatial.volume_db = v.db
		v.spatial.global_position = at
	else:
		v.flat.volume_db = v.db
	v.player.play()


## Plays a sound `delay` seconds from now (far explosions and thunder arrive late).
func play_later(delay: float, name: String, at: Variant = null, db := 0.0) -> void:
	if _later.size() < 8:
		_later.append([clock + delay, name, at, db])


func _due() -> void:
	var i := _later.size() - 1
	while i >= 0:
		var e: Array = _later[i]
		if clock >= float(e[0]):
			play(e[1], e[2], e[3])
			_later.remove_at(i)
		i -= 1


## A player for a new one-shot: past `most` instances of this sound the oldest gives way; at
## the voice cap the quietest one-shot does; then a free player of the right kind, or the
## quietest of that kind.
func _free_voice(name: String, spatial: bool, most: int) -> Voice:
	var same := 0
	var oldest: Voice = null
	for v in _shots:
		if v.playing() and v.name == name:
			same += 1
			if oldest == null or v.started < oldest.started:
				oldest = v
	if same >= most:
		oldest.player.stop()
	if not _room():
		return null
	for v in _shots:
		if not v.playing() and (v.spatial != null) == spatial:
			return v
	var quiet := _quietest(spatial)
	if quiet != null:
		quiet.player.stop()
	return quiet


## The one-shot of this kind that is softest where the listener is (level less distance).
func _quietest(spatial: bool) -> Voice:
	var best: Voice = null
	var best_db := INF
	var ear := ear()
	for v in _shots:
		if not v.playing() or (v.spatial != null) != spatial:
			continue
		var heard := v.db
		if v.spatial != null:
			heard -= 20.0 * log(maxf(v.at().distance_to(ear) / v.spatial.unit_size, 1.0)) / log(10.0)
		if heard < best_db:
			best_db = heard
			best = v
	return best


# --- loops -----------------------------------------------------------------------------------

## Keeps the loop `name` going on channel `key` at `level` (0..1) and `pitch`, placed at
## `at` if given. Call it every frame (or every few) while the sound should run; a level of
## 0 lets it fade out and stop. Channels are made once per key and reused.
func set_loop(key: StringName, name: StringName, level: float, pitch := 1.0, at: Variant = null) -> void:
	var v: Voice = _loops.get(key)
	if v == null:
		if level <= 0.0:
			return
		v = _voice(at is Vector3)
		_loops[key] = v
	if v.name != name and level > 0.0:
		v.player.stop()          # a different sound on this channel: start it afresh
		v.level = 0.0
		v.name = name
	v.target = clampf(level, 0.0, 1.0) if enabled else 0.0
	v.want_pitch = maxf(pitch, 0.05)
	if v.spatial != null and at is Vector3:
		var p: Vector3 = at
		if v.playing() and v.level > 0.02 and v.spatial.global_position.distance_to(p) > JUMP:
			v.moving = true
			v.goal = p
		elif not v.moving:
			v.spatial.global_position = p


func _ease_loops(delta: float) -> void:
	var k := minf(1.0, delta * EASE)
	for key in _loops:
		var v: Voice = _loops[key]
		if v.target <= 0.0 and v.level <= 0.0 and not v.moving:
			continue                  # silent and staying so
		var aim := 0.0 if v.moving else v.target
		v.level = move_toward(v.level, aim, k) if aim < v.level else lerpf(v.level, aim, k)
		v.pitch = lerpf(v.pitch, v.want_pitch, k)
		if v.moving and v.level < 0.01:
			v.moving = false
			v.spatial.global_position = v.goal
		if v.level < 0.002 and v.target <= 0.0 and not v.moving:
			if v.playing():
				v.player.stop()
			v.level = 0.0
			continue
		if not made or not streams.has(v.name):
			continue
		var s: Dictionary = spec[v.name]
		if not v.playing():
			if _loops_playing() >= LOOP_VOICES or not _room():
				continue
			v.player.stream = streams[v.name]
			v.player.bus = s["bus"]
			if v.spatial != null:
				v.spatial.unit_size = s["unit"]
				v.spatial.max_distance = s["far"]
			v.player.play(rng.randf() * (streams[v.name] as AudioStreamWAV).get_length())
			v.db = INF                   # set its level below, whatever it was last time
		var db := float(s["db"]) + linear_to_db(maxf(v.level, 0.0001))
		if absf(db - v.db) > 0.05:
			v.db = db
			if v.spatial != null:
				v.spatial.volume_db = db
			else:
				v.flat.volume_db = db
		if absf(v.player.pitch_scale - v.pitch) > 0.0005:
			v.player.pitch_scale = v.pitch


## True if one more voice fits under the cap, making room by stopping the quietest one-shot.
func _room() -> bool:
	if voices() < VOICES:
		return true
	var quiet := _quietest(true)
	var flat := _quietest(false)
	if quiet == null or (flat != null and flat.db < quiet.db):
		quiet = flat
	if quiet == null:
		return false
	quiet.player.stop()
	return true


func _loops_playing() -> int:
	var n := 0
	for key in _loops:
		if (_loops[key] as Voice).playing():
			n += 1
	return n


## Voices sounding now (for tests): one-shots, loops and music notes.
func voices() -> int:
	var n: int = _loops_playing() + music.playing()
	for v in _shots:
		if v.playing():
			n += 1
	return n


## Players made so far (for tests: this must stop growing).
func players() -> int:
	return _shots.size() + _loops.size() + music.PLAYERS


# --- every frame -------------------------------------------------------------------------------

## Where the listener is: the current camera, looked up once a frame.
func ear() -> Vector3:
	return _ear_at


func _find_ear() -> void:
	var cam := get_viewport().get_camera_3d()
	_ear_at = cam.global_position if cam != null else Vector3.ZERO


func _process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	clock += delta
	if not made and _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_take_streams()
	if made:
		_fade = minf(1.0, _fade + delta / FADE_IN)
	_due()
	scape.tick(delta)
	machines.tick(delta)
	music.tick(delta)
	_ease_loops(delta)
	_apply_buses(delta)
	busy_usec += Time.get_ticks_usec() - started


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# --- test hook: capture the mix ----------------------------------------------------------------

## Starts recording the master output (the real mixer, whatever drives it).
func start_recording() -> void:
	if _recorder == null:
		_recorder = AudioEffectRecord.new()
		_recorder.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(0, _recorder)
	_recorder.set_recording_active(true)


## Stops recording and writes what was captured to `path` (a .wav).
func save_recording(path: String) -> void:
	if _recorder == null:
		return
	_recorder.set_recording_active(false)
	var got := _recorder.get_recording()
	if got != null:
		got.save_to_wav(path)
