extends Node
## What the market sounds like. The loops and knocks are synthesised (source/sounds.py); footsteps, rain and the city's
## hum are the game's own files. Everything goes through a "Market" bus with a little of the deck's echo on it.

const DIR := "res://rehaul/market/sounds/"
const GAME := "res://audio/sfx/"

var player: Node3D
var _murmur: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _knocks: Array = []     # [streams, places, seconds until the next, gap from, gap to, volume]
var _steps: Array = []
var _wet: Array = []
var _rng := RandomNumberGenerator.new()


static func bus() -> void:
	if AudioServer.get_bus_index("Market") >= 0:
		return
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, "Market")
	AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, linear_to_db(clampf(float(Game.audio.get("master", 0.8)), 0.0001, 1.0)))
	var r := AudioEffectReverb.new()
	r.room_size = 0.55
	r.damping = 0.65
	r.wet = 0.13
	r.dry = 0.92
	r.hipass = 0.2
	AudioServer.add_bus_effect(i, r)


static func loop(path: String) -> AudioStream:
	var s: AudioStreamOggVorbis = (load(path) as AudioStreamOggVorbis).duplicate()
	s.loop = true
	return s


func setup(plan: Dictionary) -> void:
	_rng.randomize()
	var noodle: Array = []
	var grill: Array = []
	for d: Dictionary in plan["sounds"]:
		var at := Vector3(d["p"][0], d["p"][1], d["p"][2])
		_at(loop(DIR + d["n"] + ".ogg"), at, float(d["db"]), float(d["r"]))
		if d["n"] == "simmer":
			noodle.append(at)
		elif d["n"] == "sizzle":
			grill.append(at)
	var pairs := 0
	for d: Dictionary in plan["people"]:   # one voice loop to a talking pair, a third among the diners
		if d["a"] == "talk":
			if pairs % 2 == 0:
				_at(loop(DIR + "talk_%d.ogg" % (pairs / 2 % 3)), Vector3(d["p"][0], 1.5, d["p"][2]), -11.0, 7.0)
			pairs += 1
	if not noodle.is_empty():
		_at(loop(DIR + "talk_2.ogg"), noodle[0] + Vector3(1.6, 0.0, 0.0), -15.0, 6.0)
	_murmur = _flat(loop(DIR + "murmur.ogg"))
	_rain = _flat(loop(GAME + "ambience/rain_out.ogg"))
	_flat(loop(GAME + "ambience/city_hum.ogg")).volume_db = -26.0
	_knocks = [[_files("bowl_", 3), noodle, 2.0, 1.5, 6.0, -13.0], [_files("ladle_", 2), noodle + grill, 4.0, 4.0, 11.0, -17.0],
		[_files("drip_", 3), [Vector3(-1.4, 0, -4), Vector3(1.0, 0, -13), Vector3(-0.8, 0, -20), Vector3(1.3, 0, 0.6)], 1.0, 0.8, 3.5, -16.0]]
	for i in 5:
		_steps.append(load(GAME + "foot/footstep_concrete_%03d.ogg" % i))
	_wet = _files("step_wet_", 4)


func _files(stem: String, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(load(DIR + stem + "%d.ogg" % i))
	return out


func _flat(s: AudioStream) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.stream = s
	a.bus = "Market"
	a.volume_db = -60.0
	add_child(a)
	a.play(_rng.randf() * s.get_length())
	return a


func _at(s: AudioStream, at: Vector3, db: float, far: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = s
	a.bus = "Market"
	a.volume_db = db + 6.0
	a.unit_size = 1.6
	a.max_distance = far * 1.6
	a.attenuation_filter_cutoff_hz = 9000.0
	add_child(a)
	a.position = at
	a.play(_rng.randf() * s.get_length())


func _once(s: AudioStream, at: Vector3, db: float, pitch := 1.0) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = s
	a.bus = "Market"
	a.volume_db = db + 6.0
	a.unit_size = 1.8
	a.max_distance = 18.0
	a.pitch_scale = pitch * _rng.randf_range(0.94, 1.06)
	add_child(a)
	a.position = at
	a.finished.connect(a.queue_free)
	a.play()


func step(hard: bool) -> void:
	var at := player.global_position
	_once(_steps[_rng.randi() % _steps.size()], at, -13.0 if hard else -18.0, 0.95)
	_once(_wet[_rng.randi() % _wet.size()], at, -19.0 if hard else -25.0)


func _process(delta: float) -> void:
	if player == null:
		return
	# The crowd swells as he goes in; the rain is all there is at the kerb.
	var z := player.global_position.z
	_murmur.volume_db = lerpf(-27.0, -13.0, smoothstep(4.0, -10.0, z))
	_rain.volume_db = lerpf(-14.0, -34.0, smoothstep(1.0, -26.0, z))
	for k: Array in _knocks:
		k[2] -= delta
		if k[2] < 0.0 and not (k[1] as Array).is_empty():
			k[2] = _rng.randf_range(k[3], k[4])
			var places: Array = k[1]
			_once(k[0][_rng.randi() % k[0].size()], places[_rng.randi() % places.size()], k[5])
