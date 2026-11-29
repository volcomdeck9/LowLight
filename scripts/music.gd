extends RefCounted
## A generative score, original and made from the same synth as everything else: slow pads
## in A minor, a sparse plucked arpeggio, a soft sub bass, now and then a bell; driving adds
## a pulse that follows the speed loosely, flying more arpeggio, combat a tense ostinato and
## drums. Nothing is a fixed tune: chords walk a table of likely next chords (NEXT) and every
## note is a weighted choice from a seeded RNG, so it never repeats a phrase on cue.
##
## States (`_state`): calm, drive, flight, combat, home, menu. Each sets a tempo and a level
## per layer (STATES); levels crossfade over a few seconds and the tempo eases, so a change of
## state is never a cut. To add a state: an entry in STATES and a case in `_state`.
## The notes play on music.gd's own few players, on the `music` bus, counted in the voice cap.

const SEED := 1999
const PLAYERS := 6
const BLEND := 0.3                # 1/s: how fast layer levels follow the state
## Semitones above A for the minor scale, and chords as semitones above A (the voicing
## folds them into a narrow range).
const SCALE := [0, 2, 3, 5, 7, 8, 10]
const CHORDS := [
	[0, 3, 7],        # Am
	[8, 12, 15],      # F
	[3, 7, 10],       # C
	[10, 14, 17],     # G
	[5, 8, 12],       # Dm
	[7, 10, 14],      # Em
	[0, 3, 7, 14],    # Am(add9)
	[8, 12, 15, 19],  # Fmaj7
]
## Chord index -> chords that may follow it (repeats make some likelier).
const NEXT := [[1, 1, 4, 3, 7], [2, 3, 0, 4], [3, 1, 5], [0, 6, 1], [5, 0, 1], [0, 6, 4], [1, 7, 4], [3, 0, 2]]
## state -> tempo (bpm) and level per layer, 0..1.
const STATES := {
	"calm": {"bpm": 70.0, "pad": 1.0, "bell": 0.7, "arp": 0.35, "sub": 0.5, "pulse": 0.0, "drums": 0.0},
	"drive": {"bpm": 92.0, "pad": 0.75, "bell": 0.3, "arp": 0.6, "sub": 0.6, "pulse": 0.8, "drums": 0.35},
	"flight": {"bpm": 84.0, "pad": 0.9, "bell": 0.5, "arp": 0.9, "sub": 0.55, "pulse": 0.4, "drums": 0.2},
	"combat": {"bpm": 112.0, "pad": 0.55, "bell": 0.0, "arp": 0.7, "sub": 0.9, "pulse": 1.0, "drums": 1.0},
	"home": {"bpm": 64.0, "pad": 0.8, "bell": 0.8, "arp": 0.15, "sub": 0.3, "pulse": 0.0, "drums": 0.0},
	"menu": {"bpm": 64.0, "pad": 0.6, "bell": 0.4, "arp": 0.0, "sub": 0.2, "pulse": 0.0, "drums": 0.0},
}
const LAYERS := ["pad", "bell", "arp", "sub", "pulse", "drums"]

var a                             # audio.gd
var rng := RandomNumberGenerator.new()
var state := "calm"
var level := {}                   # layer -> current level
var bpm := 70.0
var drive_share := 0.0            # 0..1 of the player's vehicle's top speed, for the pulse
var _players: Array[AudioStreamPlayer] = []
var _started := PackedFloat32Array()   # clock time each player's note began
var _clock := 0.0                 # s into the current sixteenth
var _look := 0.0                  # s until the state is looked at again
var _step := 0                    # sixteenths since the start
var _chord := 0


func setup(audio) -> void:
	a = audio
	rng.seed = SEED
	for layer in LAYERS:
		level[layer] = 0.0
	for i in PLAYERS:
		var p := AudioStreamPlayer.new()
		p.bus = "music"
		a.add_child(p)
		_players.append(p)
	_started.resize(PLAYERS)


## Notes sounding now (audio.gd counts them in the voice cap).
func playing() -> int:
	var n := 0
	for p in _players:
		if p.playing:
			n += 1
	return n


func tick(delta: float) -> void:
	if not a.made or not a.enabled:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		state = _state()
	var want: Dictionary = STATES[state]
	var k := minf(1.0, delta * BLEND)
	for layer in LAYERS:
		var target := float(want[layer])
		if layer == "pulse" and state == "drive":
			target *= 0.4 + 0.6 * drive_share
		level[layer] = lerpf(float(level[layer]), target, k)
	var tempo := float(want["bpm"]) + (14.0 * drive_share if state == "drive" else 0.0)
	bpm = lerpf(bpm, tempo, minf(1.0, delta * 0.5))
	_clock += delta
	var sixteenth := 15.0 / bpm
	while _clock >= sixteenth:
		_clock -= sixteenth
		_play_step(_step)
		_step += 1


func _state() -> String:
	var w = a.w
	var p = w.player
	var car = p.vehicle if p != null else null
	drive_share = 0.0
	if car != null and car.flyer and not car.is_on_floor():
		return "combat" if w.combat != null and w.combat.live else "flight"
	if car != null:
		drive_share = clampf(absf(car.speed) / maxf(car.max_speed, 1.0), 0.0, 1.0)
		return "drive"
	if Game.paused:
		return "menu"
	if p != null and w.indoors(p.global_position):
		return "home"
	return "calm"


## One sixteenth: decides what each layer plays on it.
func _play_step(step: int) -> void:
	var in_bar := step % 16
	var bar := step / 16
	var chord: Array = CHORDS[_chord]
	if in_bar == 0 and bar % 2 == 0:
		var options: Array = NEXT[_chord]
		_chord = options[rng.randi() % options.size()]
		chord = CHORDS[_chord]
		for t in chord:
			_note("mus_pad", _fold(int(t), -5), "pad", -3.0 - 1.5 * float(chord.size() - 3))
	if in_bar % 8 == 0 and rng.randf() < 0.85:
		_note("mus_sub", _fold(int(chord[0]), -5), "sub", 0.0)
	# Arpeggio: chord tones climbing on eighths, gaps left at random so it breathes.
	if in_bar % 2 == 0 and rng.randf() < 0.3 + 0.6 * float(level["arp"]):
		var tone: int = chord[(in_bar / 2) % chord.size()]
		_note("mus_pluck", _fold(tone, 0) + (12 if in_bar >= 8 and rng.randf() < 0.4 else 0), "arp", -2.0)
	if in_bar % 4 == 2 and rng.randf() < 0.12:
		var s: int = SCALE[rng.randi() % SCALE.size()]
		_note("mus_bell", _fold(s, -5), "bell", -3.0)
	# Pulse: the root an octave under the pluck, eighths when driving, sixteenths in a fight.
	var every := 1 if state == "combat" else 2
	if in_bar % every == 0:
		var accent := 0.0 if in_bar % 4 == 0 else -4.0
		_note("mus_pluck", _fold(int(chord[0]), -5) - 12, "pulse", accent)
	# Drums: hats on eighths, kick on the beat (and an off-beat push), snare on two and four.
	if in_bar % 2 == 0:
		_note("mus_hat", 0, "drums", -3.0 if in_bar % 4 == 0 else -6.0)
	if in_bar == 0 or in_bar == 8 or (in_bar == 10 and rng.randf() < 0.5):
		_note("mus_kick", 0, "drums", 0.0)
	if in_bar == 4 or in_bar == 12:
		_note("mus_snare", 0, "drums", -2.0)


## Puts a semitone count in the octave starting `low` semitones from A.
func _fold(semitones: int, low: int) -> int:
	return low + posmod(semitones - low, 12)


func _note(name: String, semitones: int, layer: String, db: float) -> void:
	var g := float(level[layer])
	if g < 0.03 or not a.streams.has(name):
		return
	# A free player, else the one whose note is oldest (pads last longest, so spare them).
	var pick := -1
	var oldest := INF
	for i in PLAYERS:
		if not _players[i].playing:
			pick = i
			break
		var age := _started[i] - (100.0 if _players[i].stream != a.streams.get("mus_pad") else 0.0)
		if age < oldest:
			oldest = age
			pick = i
	var p := _players[pick]
	if not p.playing and a.voices() >= a.VOICES:
		return                       # the world is using every voice: the score gives way
	_started[pick] = a.clock
	p.stream = a.streams[name]
	p.pitch_scale = pow(2.0, float(semitones) / 12.0)
	p.volume_db = float(a.spec[name]["db"]) + db + linear_to_db(g)
	p.play()
