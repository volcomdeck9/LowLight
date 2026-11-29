extends "res://scripts/synth_machines.gd"
## Recipes for the city's ambience, the player on foot, the interface and the music's
## instruments (see synth.gd). The last file in the chain: audio.gd makes this one.


# --- the city ------------------------------------------------------------------------------

## Rain: a soft broadband bed with fine patter in it, no tones.
func rain() -> PackedFloat32Array:
	var b := noise_loop(4.0, 1200.0, 0.7)
	mix(b, noise_loop(4.0, 400.0, 0.0), 0.9)
	_drops(b, 120.0, 1000.0, 3500.0, 0.003, 0.25)
	return b


## Dripping under the deck: scattered drops into puddles.
func drip() -> PackedFloat32Array:
	var b := gain(noise_loop(4.0, 900.0, 0.8), 0.06)
	for k in 14:
		var f := rng.randf_range(700.0, 1600.0)
		var drop := env(osc(0.12, f, f * 1.6), 0.001, 0.025)
		mix(b, drop, rng.randf_range(0.3, 1.0), rng.randf_range(0.0, 3.85))
	return b


## The city's low drone: mains hum, distant traffic and machinery.
func city_hum() -> PackedFloat32Array:
	var b := harmonics(4.0, 50.0, [0.3, 0.2, 0.1, 0.05])
	mix(b, noise_loop(4.0, 180.0, 0.0), 1.6)
	mix(b, times(noise_loop(4.0, 600.0, 1.0), wander(4.0, 0.7, 0.2, 0.6, true)), 0.5)
	return b


## Sea wash: slow swells of noise on the seawall.
func sea() -> PackedFloat32Array:
	var sec := 6.0
	var b := noise_loop(sec, 700.0, 0.0)
	var swell := osc(sec, 1.0 / 3.0)   # two swells across the loop
	var swirl := wander(sec, 1.5, 0.6, 1.0, true)
	for i in b.size():
		b[i] *= (0.35 + 0.65 * (0.5 + 0.5 * swell[i])) * swirl[i]
	mix(b, times(noise_loop(sec, 1800.0, 0.9), osc(sec, 1.0 / 3.0)), 0.2)
	return b


## A neon tube: mains buzz, rich in harmonics but low and quiet, with a flutter.
func neon() -> PackedFloat32Array:
	var b := harmonics(1.0, 120.0, [0.4, 0.25, 0.2, 0.12, 0.1, 0.06, 0.04])
	times(b, wander(1.0, 12.0, 0.75, 1.0, true))
	return lp(b, 1500.0, -1.0, true)


## A steam vent.
func steam() -> PackedFloat32Array:
	var b := noise_loop(2.0, 1700.0, 0.9)
	return times(b, wander(2.0, 4.0, 0.6, 1.0, true))


## A night market: many voices at once, all made from band-passed noise given a syllable
## rhythm. No speech, no words: only the shape of a crowd.
func market() -> PackedFloat32Array:
	var sec := 4.0
	var b := silence(sec)
	for v in 6:
		var voice := noise(sec)
		bp(voice, rng.randf_range(350.0, 900.0), 2.5, -1.0, true)
		var rate := rng.randf_range(3.0, 6.0)
		var syll := wander(sec, rate, 0.0, 1.0, true)
		var phrase := wander(sec, 0.6, -0.5, 1.0, true)
		for i in voice.size():
			voice[i] *= maxf(syll[i] * phrase[i], 0.0)
		mix(b, voice, rng.randf_range(0.5, 1.0))
	mix(b, noise_loop(sec, 500.0, 0.0), 0.6)
	return b


## A noodle counter's griddle: fizz and spits.
func sizzle() -> PackedFloat32Array:
	var b := gain(noise_loop(3.0, 2000.0, 1.0), 0.4)
	_drops(b, 50.0, 1500.0, 3800.0, 0.004)
	return b


## A hologram: two close tones beating.
func holo() -> PackedFloat32Array:
	var b := harmonics(2.0, 110.0, [0.5, 0.0, 0.15])
	mix(b, harmonics(2.0, 111.5, [0.0, 0.4]))
	return b


## The dam's spillway and the channel: deep water roar.
func dam() -> PackedFloat32Array:
	var b := noise_loop(3.0, 350.0, 0.0)
	mix(b, noise_loop(3.0, 1200.0, 0.9), 0.35)
	return times(b, wander(3.0, 2.0, 0.8, 1.0, true))


## The covered under-city: ventilation hum and air moving.
func vent() -> PackedFloat32Array:
	var b := harmonics(2.0, 60.0, [0.2, 0.35, 0.1, 0.15])
	mix(b, noise_loop(2.0, 300.0, 0.0), 1.2)
	return b


## Distant thunder: a long low rumble with rolling bursts.
func thunder() -> PackedFloat32Array:
	var sec := 4.5
	var b := lp(lp(noise(sec), 250.0), 180.0)
	var roll := wander(sec, 5.0, 0.2, 1.0)
	times(b, roll)
	return env(b, 0.25, 1.4)


# --- on foot ---------------------------------------------------------------------------------

## Footsteps on wet pavement: a soft heel and a splash.
func step_wet() -> PackedFloat32Array:
	var b := tap(0.15, 500.0, 1.0, 0.02)
	mix(b, tap(0.15, 1600.0, 1.2, 0.03), 0.4, 0.01)
	return b


## On a floor indoors: dull and short.
func step_floor() -> PackedFloat32Array:
	var b := thump(0.1, 160.0, 90.0, 0.02)
	mix(b, tap(0.1, 900.0, 2.0, 0.01), 0.4)
	return b


## On a metal deck or pad: a ringing clank.
func step_metal() -> PackedFloat32Array:
	var b := tap(0.25, 650.0, 8.0, 0.05)
	mix(b, tap(0.25, 1350.0, 10.0, 0.04), 0.5)
	mix(b, tap(0.05, 1600.0, 1.0, 0.006), 0.4)
	return b


func jump() -> PackedFloat32Array:
	return env(bp(noise(0.25), 700.0, 1.0, 1300.0), 0.03, 0.06)


func land_foot() -> PackedFloat32Array:
	var b := thump(0.2, 110.0, 60.0, 0.04)
	mix(b, tap(0.2, 900.0, 1.0, 0.04), 0.6)
	return b


## The tower lift and the tube: a pneumatic whoosh with a chime on arrival.
func lift() -> PackedFloat32Array:
	var b := env(bp(noise(1.4), 400.0, 0.8, 1400.0), 0.25, 0.4)
	mix(b, melody(0.6, [[0.0, 880.0, 0.5, "sine"], [0.12, 660.0, 0.5, "sine"]], 0.2), 0.5, 0.75)
	return b


## Using something: a short soft blip.
func use() -> PackedFloat32Array:
	return blip(0.09, 760.0, 900.0, "tri", 0.03)


## Eating: a fridge thunk or a bowl set down, then a few small taps.
func eat() -> PackedFloat32Array:
	var b := thump(0.8, 150.0, 80.0, 0.04)
	for k in 4:
		mix(b, tap(0.08, rng.randf_range(600.0, 1100.0), 2.0, 0.015), 0.4, 0.2 + float(k) * 0.13)
	return b


## Going to sleep: a slow, soft falling chord.
func sleep() -> PackedFloat32Array:
	var b := silence(2.5)
	for f in [392.0, 311.0, 233.0]:
		mix(b, env(osc(2.5, f, f * 0.98, "tri"), 0.3, 0.8), 0.33)
	return lp(b, 1800.0)


# --- interface ------------------------------------------------------------------------------

func ui_up() -> PackedFloat32Array:
	var b := env(bp(noise(0.25), 600.0, 1.5, 1800.0), 0.05, 0.06)
	mix(b, blip(0.12, 660.0, 880.0, "tri", 0.04), 0.5, 0.08)
	return b


func ui_down() -> PackedFloat32Array:
	var b := env(bp(noise(0.25), 1800.0, 1.5, 600.0), 0.05, 0.06)
	mix(b, blip(0.12, 660.0, 440.0, "tri", 0.04), 0.5, 0.06)
	return b


func ui_move() -> PackedFloat32Array:
	return blip(0.04, 1200.0, 1200.0, "tri", 0.01)


func ui_select() -> PackedFloat32Array:
	return melody(0.2, [[0.0, 880.0, 0.06, "tri"], [0.05, 1320.0, 0.12, "tri"]], 0.04)


func ui_back() -> PackedFloat32Array:
	return melody(0.2, [[0.0, 880.0, 0.06, "tri"], [0.05, 587.0, 0.12, "tri"]], 0.04)


func ui_error() -> PackedFloat32Array:
	var b := melody(0.3, [[0.0, 220.0, 0.12, "square"], [0.13, 185.0, 0.15, "square"]], 0.06)
	return crush(b, 6, 1)


## The computer while it is open: a faint fan and CRT whine.
func pc_hum() -> PackedFloat32Array:
	var b := noise_loop(2.0, 300.0, 0.0)
	mix(b, harmonics(2.0, 120.0, [0.3, 0.1]))
	return b


## The computer starting: a rising chirp and a settle.
func pc_boot() -> PackedFloat32Array:
	var b := osc(0.6, 200.0, 1400.0, "square")
	lp(b, 2500.0)
	env(b, 0.05, 0.15)
	mix(b, melody(0.6, [[0.35, 1047.0, 0.2, "tri"]], 0.06), 0.6)
	return crush(b, 7, 2)


func pc_module() -> PackedFloat32Array:
	var b := tap(0.12, 1200.0, 3.0, 0.02)
	mix(b, blip(0.1, 520.0, 780.0, "square", 0.03), 0.4, 0.02)
	return crush(b, 7, 1)


## A contract accepted.
func contract() -> PackedFloat32Array:
	return melody(0.6, [[0.0, 587.0, 0.15, "tri"], [0.1, 740.0, 0.15, "tri"], [0.2, 880.0, 0.35, "tri"]], 0.08)


## Money paid out: a coin-like double chime.
func lease() -> PackedFloat32Array:
	var b := melody(0.7, [[0.0, 1319.0, 0.4, "sine"], [0.08, 1760.0, 0.5, "sine"]], 0.15)
	mix(b, tap(0.1, 3000.0, 4.0, 0.01), 0.3)
	return b


func deal() -> PackedFloat32Array:
	var b := silence(0.5)
	for k in 5:
		mix(b, tap(0.05, 1800.0, 1.0, 0.008), 0.8, float(k) * 0.08)
	return b


func flip() -> PackedFloat32Array:
	return tap(0.06, 1500.0, 1.0, 0.01)


func win() -> PackedFloat32Array:
	return melody(0.8, [[0.0, 523.0, 0.15, "square"], [0.1, 659.0, 0.15, "square"], [0.2, 784.0, 0.15, "square"], [0.3, 1047.0, 0.45, "square"]], 0.1)


func lose() -> PackedFloat32Array:
	return melody(0.6, [[0.0, 330.0, 0.2, "tri"], [0.18, 262.0, 0.4, "tri"]], 0.12)


## Parcel picked up: a quick double blip.
func pickup() -> PackedFloat32Array:
	return melody(0.3, [[0.0, 784.0, 0.08, "square"], [0.08, 1175.0, 0.16, "square"]], 0.04)


## Delivered: a short bright jingle.
func deliver() -> PackedFloat32Array:
	var b := melody(0.9, [[0.0, 784.0, 0.12, "square"], [0.09, 988.0, 0.12, "square"], [0.18, 1175.0, 0.12, "square"], [0.27, 1568.0, 0.5, "tri"]], 0.08)
	mix(b, lease(), 0.4, 0.3)
	return b


## The express clock in its last seconds: a dry tick.
func tick() -> PackedFloat32Array:
	var b := tap(0.05, 2000.0, 4.0, 0.006)
	mix(b, blip(0.05, 1000.0, 1000.0, "tri", 0.01), 0.4)
	return b


## Rank up: a short fanfare.
func rank_up() -> PackedFloat32Array:
	var notes := [[0.0, 523.0, 0.12, "square"], [0.12, 523.0, 0.12, "square"], [0.24, 784.0, 0.6, "square"],
		[0.24, 659.0, 0.6, "tri"], [0.24, 523.0, 0.6, "tri"]]
	return melody(1.0, notes, 0.25)


## Failed: a low falling buzz.
func fail() -> PackedFloat32Array:
	var b := osc(0.6, 220.0, 110.0, "saw")
	lp(b, 900.0)
	return crush(env(b, 0.01, 0.2), 6, 2)


## Arrived at the waypoint: a soft bell.
func waypoint() -> PackedFloat32Array:
	var b := env(osc(1.0, 988.0), 0.003, 0.3)
	mix(b, env(osc(1.0, 1976.0 * 1.003), 0.003, 0.12), 0.25)
	return b


## A message on screen: a very quiet tick-blip.
func toast() -> PackedFloat32Array:
	return blip(0.06, 1400.0, 1500.0, "sine", 0.015)


## Buying something.
func buy() -> PackedFloat32Array:
	return melody(0.5, [[0.0, 988.0, 0.1, "tri"], [0.07, 1319.0, 0.3, "sine"]], 0.08)


# --- music instruments (music.gd plays these at other pitches) -----------------------------

## A pad note at A2 (110 Hz): two detuned saws, softly filtered, slow in and out. Long
## enough to hold a chord for two bars at the slowest tempo, pitched up half an octave.
func mus_pad() -> PackedFloat32Array:
	var sec := 8.0
	var b := silence(sec)
	for d in [0.997, 1.003]:
		mix(b, osc(sec, 110.0 * d, -1.0, "saw"), 0.5)
	lp(b, 900.0, 500.0)
	lp(b, 1200.0)
	var shape := silence(sec)
	for i in shape.size():
		var t := float(i) / RATE
		shape[i] = minf(t / 1.5, 1.0) * clampf((sec - t) / 3.0, 0.0, 1.0)
	return times(b, shape)


## A bell at A4 (440 Hz): two-operator FM, inharmonic shimmer, long tail.
func mus_bell() -> PackedFloat32Array:
	var sec := 3.0
	var b := silence(sec)
	var mod := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var depth := 2.5 * exp(-t * 2.0)
		mod = sin(TAU * 440.0 * 3.5 * t) * depth
		b[i] = sin(TAU * 440.0 * t + mod)
	return env(b, 0.004, 0.8)


## A pluck at A3 (220 Hz) for the arpeggio.
func mus_pluck() -> PackedFloat32Array:
	var b := osc(0.8, 220.0, -1.0, "square")
	lp(b, 2400.0, 400.0)
	return env(b, 0.003, 0.18)


## A sub bass note at A1 (55 Hz).
func mus_sub() -> PackedFloat32Array:
	var b := osc(1.2, 55.0, -1.0, "tri")
	lp(b, 300.0)
	return fade(env(b, 0.015, 0.6), 0.015, 0.2)


func mus_kick() -> PackedFloat32Array:
	return thump(0.4, 140.0, 42.0, 0.09)


func mus_hat() -> PackedFloat32Array:
	return crush(tap(0.08, 3800.0, 1.2, 0.015), 7, 1)


func mus_snare() -> PackedFloat32Array:
	var b := env(bp(noise(0.3), 1600.0, 0.8), 0.002, 0.07)
	mix(b, thump(0.3, 220.0, 160.0, 0.04), 0.6)
	return b
