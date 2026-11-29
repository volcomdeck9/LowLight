extends "res://scripts/synth.gd"
## Recipes for machines: the vehicles' engines and tyres, weapons and combat (see synth.gd).


# --- vehicles ------------------------------------------------------------------------------

## Supercar and track special: a high, even, many-cylinder howl.
func eng_whine() -> PackedFloat32Array:
	var b := engine(1.0, 260.0, [1.0, 0.95, 1.0, 0.97], 1.5, 3.0, 0.15, 2600.0)
	mix(b, harmonics(1.0, 780.0, [0.08]))      # cam and gear whine riding above
	return drive(b, 1.6)


## Muscle coupe, pickup and off-roader: a low V8 burble, uneven firing.
func eng_rumble() -> PackedFloat32Array:
	var b := engine(1.0, 112.0, [1.0, 0.62, 0.9, 0.55, 1.0, 0.7, 0.6, 0.85], 2.2, 4.5, 0.35, 1500.0)
	return drive(b, 2.2)


## The saloon: a smooth four.
func eng_four() -> PackedFloat32Array:
	var b := engine(1.0, 130.0, [1.0, 0.92], 2.0, 4.0, 0.2, 1800.0)
	return drive(b, 1.4)


## Van and bus: a slow diesel knock, sharp pulses and clatter, muffled.
func eng_diesel() -> PackedFloat32Array:
	var b := engine(1.0, 72.0, [1.0, 0.8, 0.95, 0.75, 1.0, 0.85], 3.5, 7.0, 0.7, 1100.0)
	return drive(b, 2.6)


## City pod: an electric motor, two hummed harmonics and a soft inverter whine.
func eng_electric() -> PackedFloat32Array:
	var b := harmonics(1.0, 180.0, [0.5, 0.3, 0.0, 0.12, 0.0, 0.06])
	var whine := harmonics(1.0, 900.0, [0.07])
	mix(b, whine)
	mix(b, lp(noise_loop(1.0, 800.0, 0.0), 400.0, -1.0, true), 0.3)
	return b


## Motorcycle: a buzzy twin, square-edged.
func eng_buzz() -> PackedFloat32Array:
	var b := engine(1.0, 90.0, [1.0, 0.75], 3.0, 2.0, 0.4, 2200.0)
	return crush(drive(b, 3.0), 8, 1)


## Buggy: a two-stroke rasp, saw-like and noisy.
func eng_rasp() -> PackedFloat32Array:
	var b := engine(1.0, 150.0, [1.0, 0.85, 0.95], 1.2, 1.5, 0.9, 2400.0)
	return crush(drive(b, 2.5), 7, 2)


## Hover lift fans: a blade-pass tone with harmonics over a breathy rush.
func turbine() -> PackedFloat32Array:
	var b := harmonics(1.0, 220.0, [0.35, 0.18, 0.12, 0.05])
	var rush := noise_loop(1.0, 900.0, 1.2)
	mix(b, rush, 0.55)
	return lp(b, 2500.0, -1.0, true)


## Jet roar: deep broadband noise, a little of the turbine's tone in it.
func jet_roar() -> PackedFloat32Array:
	var b := noise_loop(2.0, 500.0, 0.0)
	mix(b, noise_loop(2.0, 1400.0, 0.8), 0.25)
	mix(b, harmonics(2.0, 110.0, [0.05, 0.03]))
	return b


## Boost: a ragged, thick afterburner crackle.
func afterburner() -> PackedFloat32Array:
	var b := noise_loop(2.0, 300.0, 0.0)
	var pops := noise(2.0)
	lp(pops, 900.0, -1.0, true)
	var flutter := wander(2.0, 30.0, 0.5, 1.0, true)
	times(b, flutter)
	mix(b, pops, 0.4)
	return drive(b, 2.0)


## Airbrake and wind rush: mid noise, gently moving.
func rush() -> PackedFloat32Array:
	var b := noise_loop(2.0, 1100.0, 0.9)
	return times(b, wander(2.0, 3.0, 0.7, 1.0, true))


## Stall buffet: low noise shuddering about eight times a second.
func buffet() -> PackedFloat32Array:
	var b := noise_loop(1.0, 160.0, 0.0)
	var shake := osc(1.0, 8.0)
	for i in b.size():
		b[i] *= 0.6 + 0.4 * shake[i]
	return b


## Tyres rolling on the road: low rumble with a grainy texture.
func tyre_roll() -> PackedFloat32Array:
	var b := noise_loop(1.0, 260.0, 0.0)
	mix(b, noise_loop(1.0, 700.0, 1.5), 0.3)
	return b


## Tyres on wet tarmac: a soft hiss of spray.
func tyre_wet() -> PackedFloat32Array:
	var b := noise_loop(1.5, 1500.0, 1.0)
	return times(b, wander(1.5, 6.0, 0.6, 1.0, true))


## Tyre squeal: a wavering narrow band, rubber chattering on the edge of grip. Kept round
## 1 kHz so it reads as a squeal without being shrill.
func squeal() -> PackedFloat32Array:
	var sec := 1.5
	var b := silence(sec)
	var wob := wander(sec, 9.0, 0.92, 1.08, true)
	var chatter := wander(sec, 25.0, 0.55, 1.0, true)
	var p := 0.0
	for i in b.size():
		p += 980.0 * wob[i] / RATE
		p -= floorf(p)
		b[i] = (sin(TAU * p) + 0.3 * sin(TAU * p * 2.0)) * chatter[i]
	mix(b, noise_loop(sec, 1100.0, 3.0), 0.5)
	return loopify(b)


## Wind: band-passed noise that gusts.
func wind() -> PackedFloat32Array:
	var b := noise_loop(4.0, 420.0, 0.7)
	mix(b, noise_loop(4.0, 1200.0, 1.5), 0.25)
	return times(b, wander(4.0, 0.8, 0.45, 1.0, true))


## Rain drumming on a roof or canopy: dense little ticks over a bed.
func rain_roof() -> PackedFloat32Array:
	var b := gain(noise_loop(2.0, 1800.0, 0.8), 0.4)
	_drops(b, 70.0, 900.0, 2800.0, 0.006)
	return b


## Scenery traffic going by: tyre roar and a muffled engine.
func traffic_pass() -> PackedFloat32Array:
	var b := noise_loop(1.0, 380.0, 0.0)
	mix(b, engine(1.0, 96.0, [1.0, 0.8], 2.0, 4.0, 0.3, 700.0), 0.6)
	return b


## Distant air traffic: a thin, airy whine.
func air_whine() -> PackedFloat32Array:
	var b := harmonics(2.0, 340.0, [0.25, 0.08])
	mix(b, noise_loop(2.0, 700.0, 2.0), 0.6)
	return b


## The hostile machines' engines: a buzzing drone for the small ones...
func bogey_buzz() -> PackedFloat32Array:
	var b := engine(1.0, 120.0, [1.0, 0.9, 0.8], 2.5, 2.5, 0.3, 1800.0)
	return crush(b, 8, 2)


## ...and a heavy, beating rotor thrum for the gunship.
func bogey_heavy() -> PackedFloat32Array:
	var b := engine(1.0, 24.0, [1.0, 0.7, 0.85, 0.6], 3.0, 3.5, 0.8, 600.0)
	mix(b, harmonics(1.0, 62.0, [0.2, 0.1]))
	return b


## A missile in flight: a rocket hiss with a hard edge.
func missile_loop() -> PackedFloat32Array:
	var b := noise_loop(1.0, 1500.0, 0.7)
	mix(b, noise_loop(1.0, 350.0, 0.0), 0.8)
	return drive(b, 1.5)


# --- weapons and combat ----------------------------------------------------------------------

## The cannon held down: eight rounds at exactly 14 a second (1575 samples apart), each a
## short punchy thud with a little crack, slightly different, so the loop is the burst.
func cannon_loop() -> PackedFloat32Array:
	var b := silence(8.0 / 14.0)
	for k in 8:
		mix(b, _shot(), rng.randf_range(0.85, 1.0), float(k) * 1575.0 / RATE)
	return b


## The last round's tail when the trigger is let go.
func cannon_tail() -> PackedFloat32Array:
	var b := _shot()
	mix(b, lp(env(noise(0.4), 0.002, 0.12), 700.0), 0.25)
	return b


func _shot() -> PackedFloat32Array:
	var b := thump(0.07, 190.0, 70.0, 0.025)
	mix(b, tap(0.05, 1700.0, 1.2, 0.008), 0.5)
	return drive(b, 1.8)


## Enemy guns: a pinkish "pulse" zap, a repeater pop and a heavy turret thump.
func gun_pulse() -> PackedFloat32Array:
	var b := blip(0.16, 900.0, 260.0, "tri", 0.04)
	return crush(b, 7, 2)


func gun_repeater() -> PackedFloat32Array:
	var b := thump(0.08, 260.0, 110.0, 0.02)
	mix(b, tap(0.05, 2200.0, 1.5, 0.006), 0.5)
	return b


func gun_turret() -> PackedFloat32Array:
	var b := thump(0.3, 120.0, 45.0, 0.08)
	mix(b, tap(0.2, 800.0, 0.8, 0.03), 0.6)
	return drive(b, 2.0)


## Missile launch: a thump and a tearing whoosh that fades as it leaves.
func missile_launch() -> PackedFloat32Array:
	var b := thump(0.9, 110.0, 50.0, 0.1)
	var whoosh := env(bp(noise(0.9), 600.0, 0.8, 2400.0), 0.02, 0.3)
	mix(b, whoosh, 0.9)
	return b


## Flares: a soft pop and fizz.
func flare() -> PackedFloat32Array:
	var b := thump(0.3, 400.0, 150.0, 0.03)
	mix(b, env(bp(noise(0.3), 1700.0, 1.0), 0.005, 0.1), 0.5)
	return b


## An explosion near by: a deep body, a broadband blast decaying low, and a crackle tail.
func explosion() -> PackedFloat32Array:
	var sec := 2.2
	var b := thump(sec, 80.0, 30.0, 0.35)
	var blast := lp(env(noise(sec), 0.004, 0.25), 3500.0, 250.0)
	mix(b, blast, 1.2)
	var crackle := silence(sec)
	_drops(crackle, 40.0, 1200.0, 3000.0, 0.004)
	env(crackle, 0.05, 0.5)
	mix(b, crackle, 0.4)
	return drive(b, 1.5)


## Far away: the low end only, softer and longer.
func explosion_far() -> PackedFloat32Array:
	var sec := 2.5
	var b := thump(sec, 60.0, 28.0, 0.5)
	mix(b, lp(lp(env(noise(sec), 0.03, 0.5), 400.0), 300.0), 1.2)
	return b


## Hit on the player's hull: a metal thud...
func hit_hull() -> PackedFloat32Array:
	var b := thump(0.35, 150.0, 60.0, 0.07)
	mix(b, env(bp(noise(0.35), 700.0, 4.0), 0.001, 0.08), 0.6)
	return drive(b, 2.0)


## ...or on the shield: an electric fizz.
func hit_shield() -> PackedFloat32Array:
	var b := blip(0.25, 520.0, 300.0, "saw", 0.06)
	mix(b, env(bp(noise(0.25), 1800.0, 1.0), 0.002, 0.05), 0.5)
	return crush(b, 7, 2)


## The cannon hitting a machine: a short bright tick.
func hit_tick() -> PackedFloat32Array:
	var b := blip(0.05, 1500.0, 1200.0, "tri", 0.012)
	mix(b, tap(0.05, 2400.0, 2.0, 0.006), 0.5)
	return b


## A kill: two rising chirps.
func splash() -> PackedFloat32Array:
	return melody(0.4, [[0.0, 660.0, 0.12, "square"], [0.09, 990.0, 0.25, "square"]], 0.07)


## Hull low: a slow two-note pulse (1.5 a second), soft-edged.
func hull_alarm() -> PackedFloat32Array:
	var b := silence(4.0 / 3.0)
	mix(b, blip(0.3, 440.0, 440.0, "tri", 0.12), 1.0, 0.0)
	mix(b, blip(0.3, 370.0, 370.0, "tri", 0.12), 1.0, 2.0 / 3.0)
	return b


## Missile lock searching: a quiet beep four times a second.
func lock_search() -> PackedFloat32Array:
	var b := silence(1.0)
	for k in 4:
		mix(b, blip(0.06, 1000.0, 1000.0, "tri", 0.02), 1.0, float(k) * 0.25)
	return b


## Locked: a steady tone with a fast tremolo so it never sits still as a pure tone.
func lock_tone() -> PackedFloat32Array:
	var b := harmonics(1.0, 1000.0, [0.8, 0.0, 0.1])
	var trem := osc(1.0, 12.0)
	for i in b.size():
		b[i] *= 0.7 + 0.3 * trem[i]
	return b


## Missile incoming: a two-tone warble pulsing 2.5 times a second.
func warn_loop() -> PackedFloat32Array:
	var b := silence(2.0)
	for k in 5:
		var at := float(k) * 0.4
		mix(b, fade(osc(0.16, 780.0, 780.0, "square"), 0.01, 0.03), 0.5, at)
		mix(b, fade(osc(0.16, 620.0, 620.0, "square"), 0.01, 0.03), 0.5, at + 0.18)
	return lp(b, 2500.0, -1.0, true)


## Gun overheated: a hiss of venting coolant.
func overheat() -> PackedFloat32Array:
	return env(bp(noise(1.2), 1500.0, 0.9, 900.0), 0.05, 0.4)


## Systems down: a falling power-down sweep.
func disabled() -> PackedFloat32Array:
	var b := osc(1.6, 600.0, 60.0, "saw")
	lp(b, 1500.0, 200.0)
	return env(b, 0.01, 0.6)


## Rearmed on a pad: a rising two-tone chime.
func repair() -> PackedFloat32Array:
	return melody(0.9, [[0.0, 523.0, 0.5, "sine"], [0.14, 784.0, 0.7, "sine"]], 0.25)


## JET / HOVER mode switch: a mechanical clunk and a short servo.
func mode_clunk() -> PackedFloat32Array:
	var b := thump(0.25, 140.0, 70.0, 0.04)
	mix(b, env(osc(0.25, 300.0, 520.0, "saw"), 0.02, 0.08), 0.15, 0.04)
	return lp(b, 2500.0)


# --- vehicle events ------------------------------------------------------------------------

## A car landing after a jump: suspension thud.
func land_thud() -> PackedFloat32Array:
	var b := thump(0.4, 90.0, 40.0, 0.09)
	mix(b, tap(0.2, 500.0, 1.0, 0.04), 0.5)
	return b


## A collision: crunch and thump.
func crash() -> PackedFloat32Array:
	var b := thump(0.6, 110.0, 40.0, 0.1)
	var crunch := silence(0.6)
	_drops(crunch, 60.0, 600.0, 2200.0, 0.01)
	env(crunch, 0.002, 0.15)
	mix(b, crunch, 0.8)
	return drive(b, 2.0)


func door_car() -> PackedFloat32Array:
	var b := thump(0.3, 120.0, 60.0, 0.05)
	mix(b, tap(0.08, 1500.0, 2.0, 0.01), 0.4)
	return b


## A canopy sliding: a pneumatic hiss and a soft latch.
func canopy() -> PackedFloat32Array:
	var b := env(bp(noise(0.7), 1800.0, 1.0, 900.0), 0.08, 0.2)
	mix(b, thump(0.2, 160.0, 80.0, 0.03), 0.6, 0.45)
	return b
