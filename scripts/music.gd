extends Node
## Music: the user's own tracks, picked by where the player is and what they are doing.
##
## Tracks live in res://audio/music/<mood>/ (mp3 or ogg). Drop a file into a mood's folder and
## it joins that mood; nothing else needs changing. A mood with several files is a station: it
## shuffles through them, never the same one twice in a row. A mood with one file loops it.
##
## Moods, most important first (`mood_for`):
##   menu    the title screen (above everything else)
##   combat  an opt-in fight is on (combat.gd's or strays.gd's machines are out)
##   home    indoors: the penthouse or a bought home
##   drive   in a vehicle (aircraft too, until a `flight` folder exists; see FALLBACK)
##   menu    the phone, computer or housing board is up out on the street
##   street  on foot outdoors; silent until a `street` folder exists
## Changes of mood wait SETTLE seconds (combat starts at once) and crossfade over FADE.
## A mood left and re-entered within RESUME seconds carries on where its track was.
## Volume: Game.audio master x music, on its own "Music" bus. Game.music_on off fades it out at once.

const ROOT := "res://audio/music"
const FALLBACK := {"flight": "drive"}
const FADE := 2.5          # s crossfade between moods
const FADE_FAST := 0.8     # s into combat
const SETTLE := 1.5        # s a new mood must hold before the music follows it
const RESUME := 90.0       # s a left mood remembers its place
const GAP := 0.6           # s between one track ending and the next starting
const BUS := "Music"

var main                   # main.gd, for the player, world and screens
var tracks := {}           # mood -> Array of paths
var mood := ""             # what is playing ("" silent)
var want := ""             # what the game asks for
var want_for := 0.0        # s `want` has held
var _a: AudioStreamPlayer  # the player fading in / playing
var _b: AudioStreamPlayer  # the one fading out
var _fade := FADE
var _last := {}            # mood -> {path, at, left}: where each mood was
var _gap := 0.0
var _off := false          # the switch was off: switching it on starts the music without the settle wait
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = Time.get_ticks_usec()   # the music order is not world generation; it may differ each run
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_a = _player()
	_b = _player()
	scan()


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	p.volume_db = -80.0
	p.finished.connect(_finished.bind(p))
	add_child(p)
	return p


## Finds the tracks in each mood folder. In an exported build the folder lists the
## .import / .remap stubs rather than the files, so those names are mapped back.
func scan() -> void:
	tracks.clear()
	var root := DirAccess.open(ROOT)
	if root == null:
		return
	for folder in root.get_directories():
		var dir := DirAccess.open(ROOT + "/" + folder)
		var found: Array = []
		for f in dir.get_files():
			var name := f.trim_suffix(".import").trim_suffix(".remap")
			if (name.ends_with(".mp3") or name.ends_with(".ogg")) and not found.has(name):
				found.append(name)
		found.sort()
		if not found.is_empty():
			tracks[folder] = found.map(func(n): return ROOT + "/" + folder + "/" + n)


## The mood the game is in right now, before falling back to folders that exist.
func mood_for() -> String:
	if main == null or main.world == null or main.player == null:
		return ""
	if main.title != null and main.title.visible:
		return "menu"
	var w = main.world
	if (w.combat != null and w.combat.live) or (w.strays != null and w.strays.live):
		return "combat"
	var p: Vector3 = main.player.global_position
	if w.indoors(p):
		return "home"
	var car = main.player.vehicle
	if car != null:
		return "flight" if car.flyer else "drive"
	var screens: bool = main.computer.visible or main.phone.is_open or (main.housing != null and main.housing.blocking())
	if screens:
		return "menu"
	return "street"


func _resolve(m: String) -> String:
	if tracks.has(m):
		return m
	var other: String = FALLBACK.get(m, "")
	return other if tracks.has(other) else ""


func _process(delta: float) -> void:
	var level: float = Game.audio.get("master", 0.8) * Game.audio.get("music", 0.5)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), linear_to_db(maxf(level, 0.0001)))
	var m := _resolve(mood_for()) if Game.music_on else ""
	if m != want:
		want = m
		want_for = 0.0
	want_for += delta
	if want != mood and (want_for >= SETTLE or want == "combat" or not Game.music_on or _off):
		_switch(want)
	_off = not Game.music_on
	# Crossfade: the new player rises, the old one falls, both in dB-linear amplitude.
	var step := delta / _fade
	if _a.playing:
		_a.volume_db = linear_to_db(clampf(db_to_linear(_a.volume_db) + step, 0.0001, 1.0))
	_b.volume_db = linear_to_db(clampf(db_to_linear(_b.volume_db) - step, 0.0001, 1.0))
	if _b.playing and _b.volume_db <= -79.0:
		_b.stop()
	if _gap > 0.0:
		_gap -= delta
		if _gap <= 0.0 and mood != "" and not _a.playing:
			_play(_next(mood), 0.0)


func _switch(m: String) -> void:
	if mood != "" and _a.playing:
		_last[mood] = {"path": _a.stream.resource_path, "at": _a.get_playback_position(), "left": Time.get_ticks_msec()}
	_fade = FADE_FAST if m == "combat" else FADE
	var old := _a
	_a = _b
	_b = old
	mood = m
	_gap = 0.0
	if m == "":
		_a.stop()
		_a.volume_db = -80.0
		return
	var back: Dictionary = _last.get(m, {})
	if not back.is_empty() and Time.get_ticks_msec() - int(back.left) < RESUME * 1000.0 and tracks[m].has(back.path):
		_play(back.path, float(back.at))
	else:
		_play(_next(m), 0.0)


func _play(path: String, at: float) -> void:
	var stream = load(path)
	if stream == null:
		return
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.loop = false   # the end of a track is handled here (next track or a replay)
	if not _a.playing:
		_a.volume_db = -80.0   # fade in from silence (a player still fading out carries on from where it is)
	_a.stream = stream
	_a.play(at)


## The next track for a mood: any but the one just heard, when there is a choice.
func _next(m: String) -> String:
	var list: Array = tracks[m]
	if list.size() == 1:
		return list[0]
	var now: String = _a.stream.resource_path if _a.stream != null else ""
	var pick: String = now
	while pick == now:
		pick = list[_rng.randi_range(0, list.size() - 1)]
	return pick


func _finished(p: AudioStreamPlayer) -> void:
	if p == _a and mood != "":
		_gap = GAP


## What is playing, for the HUD's test line and scripted tests.
func now_playing() -> String:
	if mood == "" or _a.stream == null:
		return ""
	return mood + ": " + _a.stream.resource_path.get_file().get_basename()
