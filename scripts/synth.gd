extends RefCounted
## Procedural sound synthesis. Every sound in the game is made here, in code, once at
## startup: no audio files, nothing sampled. Lo-fi on purpose: 22,050 Hz mono, simple
## oscillators, noise, one-pole and state-variable filters, envelopes and a little
## waveshaping and bit crushing, which is roughly what a 1990s console sound chip could do.
##
## This file holds the building blocks. A recipe is a method named after its sound (audio.gd's
## SOUNDS table) that returns a PackedFloat32Array of samples in -1..1, in synth_machines.gd
## (vehicles, weapons) or synth_world.gd (the city, on foot, interface, music), which extend
## this one in a chain; `make(name, loop)` turns a recipe into an AudioStreamWAV.
## Loops are built periodic where possible (whole numbers of cycles in the loop, filters run
## round the loop twice so their state matches at the seam: `circular`), and `loopify`
## crossfades the rest. Music instruments (music.gd) are recipes too.

const RATE := 22050
const LOOP_FADE := 0.08         # s crossfaded at a loop's seam when it is not built periodic
const AIR := 4800.0             # Hz where every sound's top end starts to roll off

var rng := RandomNumberGenerator.new()


func _init(seed_value := 5150) -> void:
	rng.seed = seed_value


## The recipe `name` as a stream. Loops get loop points over the whole buffer.
func make(name: String, loop: bool) -> AudioStreamWAV:
	var b: PackedFloat32Array = call(name)
	# Every sound shares the same gentle top: a 12 dB/octave roll-off from AIR Hz, so noise
	# and square waves never turn shrill, and a high-pass under 25 Hz against DC drift.
	lp(lp(b, AIR, -1.0, loop), AIR, -1.0, loop)
	hp(b, 25.0, loop)
	if loop:
		_dc(b)
	else:
		fade(b, 0.002, 0.01)
	_normalise(b, 0.89)          # -1 dBFS; levels are set in audio.gd's table, not here
	return to_wav(b, loop)


func to_wav(b: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	return w


# --- building blocks ---------------------------------------------------------------------

func frames(sec: float) -> int:
	return maxi(1, int(sec * RATE))


func silence(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(frames(sec))
	return b


func noise(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(frames(sec))
	for i in b.size():
		b[i] = rng.randf() * 2.0 - 1.0
	return b


## Oscillator gliding exponentially from f0 to f1 Hz. Shapes: sine, tri, saw, square.
func osc(sec: float, f0: float, f1 := -1.0, shape := "sine") -> PackedFloat32Array:
	var b := silence(sec)
	var n := b.size()
	var end := f0 if f1 < 0.0 else f1
	var ratio := pow(end / f0, 1.0 / float(n))
	var f := f0
	var p := 0.0
	var kind := ["sine", "tri", "saw", "square"].find(shape)
	for i in n:
		p += f / RATE
		p -= floorf(p)
		f *= ratio
		match kind:
			0: b[i] = sin(p * TAU)
			1: b[i] = 4.0 * absf(p - 0.5) - 1.0
			2: b[i] = 2.0 * p - 1.0
			_: b[i] = 1.0 if p < 0.5 else -1.0
	return b


## One-pole low-pass, cutoff gliding from `cut` to `cut_end` Hz. `circular` runs the loop
## once to settle the filter so the end joins the start without a step.
func lp(b: PackedFloat32Array, cut: float, cut_end := -1.0, circular := false) -> PackedFloat32Array:
	var n := b.size()
	var end := cut if cut_end < 0.0 else cut_end
	var y := 0.0
	if circular:
		var a0 := 1.0 - exp(-TAU * end / RATE)
		for i in n:
			y += a0 * (b[i] - y)
	var a := 1.0 - exp(-TAU * cut / RATE)
	for i in n:
		if (i & 63) == 0 and end != cut:
			var c := cut * pow(end / cut, float(i) / float(n))
			a = 1.0 - exp(-TAU * c / RATE)
		y += a * (b[i] - y)
		b[i] = y
	return b


## One-pole high-pass (the input less its low-passed self).
func hp(b: PackedFloat32Array, cut: float, circular := false) -> PackedFloat32Array:
	var low := lp(b.duplicate(), cut, -1.0, circular)
	for i in b.size():
		b[i] -= low[i]
	return b


## State-variable band-pass round `centre` Hz (gliding to `centre_end`) with resonance q.
## Kept below about 4 kHz, where this filter stays accurate at 22 kHz.
func bp(b: PackedFloat32Array, centre: float, q: float, centre_end := -1.0, circular := false) -> PackedFloat32Array:
	var n := b.size()
	var end := centre if centre_end < 0.0 else centre_end
	var damp := 1.0 / q
	var low := 0.0
	var band := 0.0
	var f := 2.0 * sin(PI * minf(centre, 4000.0) / RATE)
	var passes := 2 if circular else 1
	for lap in passes:
		for i in n:
			if (i & 63) == 0 and end != centre:
				f = 2.0 * sin(PI * minf(centre * pow(end / centre, float(i) / float(n)), 4000.0) / RATE)
			low += f * band
			var high := b[i] - low - damp * band
			band += f * high
			if lap == passes - 1:
				b[i] = band
	return b


## Linear attack over `attack` s, then exponential decay with time constant `decay` s.
func env(b: PackedFloat32Array, attack: float, decay: float) -> PackedFloat32Array:
	var na := float(frames(attack))
	var k := exp(-1.0 / (decay * RATE))
	var g := 1.0
	for i in b.size():
		if i < na:
			b[i] *= float(i) / na
		else:
			g *= k
			b[i] *= g
	return b


## Raised-cosine ramps at both ends (no clicks at a one-shot's edges).
func fade(b: PackedFloat32Array, fade_in: float, fade_out: float) -> PackedFloat32Array:
	var n := b.size()
	var a := mini(frames(fade_in), n)
	var z := mini(frames(fade_out), n)
	for i in a:
		b[i] *= 0.5 - 0.5 * cos(PI * float(i) / float(a))
	for i in z:
		b[n - 1 - i] *= 0.5 - 0.5 * cos(PI * float(i) / float(z))
	return b


## Adds `src` times `g` into `into`, starting `at` seconds in.
func mix(into: PackedFloat32Array, src: PackedFloat32Array, g := 1.0, at := 0.0) -> PackedFloat32Array:
	var o := int(at * RATE)
	var n := mini(src.size(), into.size() - o)
	for i in n:
		into[o + i] += src[i] * g
	return into


func gain(b: PackedFloat32Array, g: float) -> PackedFloat32Array:
	for i in b.size():
		b[i] *= g
	return b


## Multiplies two buffers sample by sample (ring modulation, or an envelope made as a buffer).
func times(b: PackedFloat32Array, m: PackedFloat32Array) -> PackedFloat32Array:
	for i in mini(b.size(), m.size()):
		b[i] *= m[i]
	return b


## Soft saturation: warmth and grit without hard clipping.
func drive(b: PackedFloat32Array, amount: float) -> PackedFloat32Array:
	var norm := 1.0 / tanh(amount)
	for i in b.size():
		b[i] = tanh(b[i] * amount) * norm
	return b


## Fewer bits and a lower sample rate: the 8-bit grit of an old sound chip.
func crush(b: PackedFloat32Array, bits: int, hold: int) -> PackedFloat32Array:
	var steps := float(1 << (bits - 1))
	var held := 0.0
	for i in b.size():
		if i % hold == 0:
			held = roundf(b[i] * steps) / steps
		b[i] = held
	return b


## A slow random wobble between lo and hi, `rate` changes a second, smoothly joined. With
## `circular` the last segment heads back to the first value, so it loops.
func wander(sec: float, rate: float, lo: float, hi: float, circular := false) -> PackedFloat32Array:
	var b := silence(sec)
	var seg := maxi(1, int(RATE / rate))
	var first := rng.randf_range(lo, hi)
	var a := first
	var z := rng.randf_range(lo, hi)
	for i in b.size():
		var k := i % seg
		if k == 0 and i > 0:
			a = z
			z = first if circular and i + seg >= b.size() else rng.randf_range(lo, hi)
		var t := float(k) / float(seg)
		b[i] = lerpf(a, z, t * t * (3.0 - 2.0 * t))
	return b


## Crossfades the buffer's tail into its head (equal power: the content is uncorrelated
## noise) and drops the tail, so it loops without a click.
func loopify(b: PackedFloat32Array, xfade := LOOP_FADE) -> PackedFloat32Array:
	var x := frames(xfade)
	var n := b.size() - x
	for i in x:
		var t := float(i) / float(x)
		b[i] = b[i] * sin(t * PI * 0.5) + b[n + i] * cos(t * PI * 0.5)
	b.resize(n)
	return b


func _dc(b: PackedFloat32Array) -> void:
	var mean := 0.0
	for v in b:
		mean += v
	mean /= float(maxi(b.size(), 1))
	for i in b.size():
		b[i] -= mean


func _normalise(b: PackedFloat32Array, peak: float) -> void:
	var top := 0.0
	for v in b:
		top = maxf(top, absf(v))
	if top > 0.0:
		gain(b, peak / top)


# --- shared generators -------------------------------------------------------------------

## A piston engine, periodic over `sec` (one second: every frequency here is a whole number
## of hertz so the loop closes). Each firing is a decaying resonant pulse with its own fixed
## strength from `pattern` (an uneven pattern gives the off-beat burble), plus a breath of
## noise; `formant` is the pulse's ring as a multiple of the firing rate.
func engine(sec: float, fire: float, pattern: Array, formant: float, decay: float, grit: float, cut: float) -> PackedFloat32Array:
	var b := silence(sec)
	var hiss := noise(sec)
	var size := pattern.size()
	for i in b.size():
		# Phase from the sample index (not accumulated), so the last firing ends exactly
		# where the first begins and the loop has no seam.
		var cycles := float(i) * fire / RATE
		var k := int(cycles)
		var p := cycles - float(k)
		b[i] = float(pattern[k % size]) * exp(-p * decay) * (sin(TAU * p * formant) + grit * hiss[i])
	lp(lp(b, cut, -1.0, true), cut * 1.5, -1.0, true)
	return hp(b, 30.0, true)


## A tone made of harmonics of f (Hz) with the given amplitudes, `sec` long.
func harmonics(sec: float, f: float, amps: Array) -> PackedFloat32Array:
	var b := silence(sec)
	for h in amps.size():
		var a := float(amps[h])
		var w := TAU * f * float(h + 1) / RATE
		for i in b.size():
			b[i] += a * sin(w * float(i))
	return b


## Noise shaped into a loop: band-passed (or low-passed with q <= 0), filters run round.
func noise_loop(sec: float, centre: float, q: float) -> PackedFloat32Array:
	var b := noise(sec)
	if q > 0.0:
		bp(b, centre, q, -1.0, true)
	else:
		lp(b, centre, -1.0, true)
		lp(b, centre, -1.0, true)
	return b


## A short pitched blip: oscillator with a quick attack and exponential tail.
func blip(sec: float, f0: float, f1: float, shape: String, decay: float) -> PackedFloat32Array:
	var b := osc(sec, f0, f1, shape)
	if shape != "sine":
		lp(b, f0 * 4.0)
	return env(b, 0.003, decay)


## Notes one after another: [[seconds in, Hz, length, shape], ...], softly enveloped.
func melody(sec: float, notes: Array, decay: float) -> PackedFloat32Array:
	var b := silence(sec)
	for nt in notes:
		var tone := blip(float(nt[2]), float(nt[1]), float(nt[1]), str(nt[3]), decay)
		mix(b, tone, 1.0, float(nt[0]))
	return b


## A thump: a sine sweeping down fast, the body of hits, landings and doors.
func thump(sec: float, f0: float, f1: float, decay: float) -> PackedFloat32Array:
	return env(osc(sec, f0, f1), 0.002, decay)


## A burst of filtered noise: clicks, scuffs and taps.
func tap(sec: float, centre: float, q: float, decay: float) -> PackedFloat32Array:
	return env(bp(noise(sec), centre, q), 0.001, decay)


## Fine rain or crackle: `count` short drops a second between f_lo and f_hi Hz.
func _drops(b: PackedFloat32Array, count: float, f_lo: float, f_hi: float, decay: float, level := 0.6) -> void:
	var sec := float(b.size()) / RATE
	for k in int(count * sec):
		var d := tap(decay * 4.0, rng.randf_range(f_lo, f_hi), 3.0, decay)
		var at := rng.randf_range(0.0, sec - decay * 4.0)
		mix(b, d, rng.randf_range(0.2, 1.0) * level, at)
