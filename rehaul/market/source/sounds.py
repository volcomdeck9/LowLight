"""Synthesises the market's sounds. Run: python sounds.py <out folder>. Loops are made seamless by wrapping their tails."""
import sys, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve
OUT = sys.argv[1]; SR = 32000; R = np.random.default_rng(5)
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def noise(n): return R.standard_normal(n)
def t_(n): return np.arange(n) / SR
def wrap(x, n):   # folds what runs past the end back over the start
    y = x[:n].copy(); m = min(len(x) - n, n); f = min(m, SR); k = np.linspace(0, 1, f)
    y[:f] = x[n:n + f] * np.sqrt(1 - k) + y[:f] * np.sqrt(k); return y
def ring(x, n): y = np.zeros(n); [np.add.at(y, np.arange(len(p)) % n, p) for p in [x]]; return y
def put(y, at, s): i = (int(at) + np.arange(len(s))) % len(y); np.add.at(y, i, s)
def room(x, sec=.9, wet=.3, loop=False):
    n = int(sec * SR); ir = lp(noise(n), 3500) * np.exp(-t_(n) * 5.5 / sec); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(x, ir)
    if loop: w = ring(w, len(x))
    else: x = np.pad(x, (0, len(w) - len(x)))
    return x * (1 - wet) + w * wet
def save(name, x, rms=None, peak=.8):
    x = x - x.mean()
    if rms: x = x * rms / np.sqrt((x ** 2).mean())
    m = np.abs(x).max()
    if m > peak: x = np.tanh(x / m * 1.3) / np.tanh(1.3) * peak
    elif not rms: x = x * peak / m
    sf.write(f"{OUT}/{name}.ogg", x.astype(np.float32), SR, format="OGG", subtype="VORBIS"); print(name, round(len(x) / SR, 2), "s rms", round(20 * np.log10(np.sqrt((x ** 2).mean())), 1), "dB")

def sizzle(sec=9):
    n = sec * SR; m = n + SR; e = 1 + .35 * lp(noise(m), 2.5) / .012 * .25; x = wrap(bp(noise(m), 2600, 9500) * np.clip(e, .4, 1.8) * .5 + bp(noise(m), 900, 2400) * .12, n)
    for _ in range(sec * 38): L = int(R.integers(40, 260)); put(x, R.integers(0, n), bp(noise(L + 60), 1800, 11000)[60:] * np.exp(-np.linspace(0, 7, L)) * R.exponential(1.1))
    save("sizzle", x, .09)
def simmer(sec=11):
    n = sec * SR; x = wrap(lp(noise(n + SR), 420) * .5 + bp(noise(n + SR), 1500, 5000) * .05, n) * .4
    for _ in range(sec * 26):
        L = int(R.integers(500, 2200)); f = R.uniform(240, 900); q = t_(L); put(x, R.integers(0, n), np.sin(2 * np.pi * (f * q + f * R.uniform(1.5, 5) * q * q)) * np.sin(np.linspace(0, np.pi, L)) ** 2 * np.exp(-q * 40) * R.exponential(.5))
    save("simmer", x, .08)
def hum(sec=4):
    q = t_(sec * SR); x = sum(np.sin(2 * np.pi * 60 * k * q + k) * a for k, a in ((1, .4), (2, 1.), (3, .18), (4, .5), (6, .28), (8, .18), (12, .10), (20, .05), (32, .03)))
    save("hum", x * (1 + .08 * np.sin(2 * np.pi * 1.0 * q)), .1)
VOW = [(730, 1090, 2440), (530, 1840, 2480), (390, 1990, 2550), (570, 840, 2410), (440, 1020, 2240), (640, 1190, 2390), (300, 870, 2240), (490, 1350, 1690)]
def voice(sec, f0, rate, seed):
    """Speech-like babble: a buzzing source through moving vowel resonances, with breaths, consonants and pauses. No words."""
    r = np.random.default_rng(seed); n = int(sec * SR); out = np.zeros(n + SR); at = r.uniform(0, 1.2)
    while at < sec:
        syl = int(r.integers(3, 12)); base = f0 * r.uniform(.92, 1.1)
        for k in range(syl):
            d = r.uniform(.6, 1.5) / rate; L = int(d * SR); q = t_(L); g = base * (1.12 - .22 * k / syl + r.uniform(-.06, .06)); f = g * (1 + r.uniform(-.09, .09) * np.sin(np.pi * q / d)); ph = np.cumsum(f) / SR
            src = (2 * (ph % 1) - 1); src = lp(src, 2600, 1) + noise(L) * .04; a, b = VOW[r.integers(8)], VOW[r.integers(8)]; mix = np.linspace(0, 1, L); s = 0
            for i, amp in enumerate((1, .55, .22)):
                s = s + (bp(src, a[i] * .88, a[i] * 1.13, 1) * (1 - mix) + bp(src, b[i] * .88, b[i] * 1.13, 1) * mix) * amp
            env = np.minimum(1, np.minimum(q / .03, (d - q) / .05)) * r.uniform(.55, 1.0); s = s * np.clip(env, 0, 1)
            if r.random() < .4: c = int(.045 * SR); s[:c] += bp(noise(c), 2200, 7000) * np.hanning(c) * .10
            i0 = int(at * SR)
            if i0 + L < len(out): out[i0:i0 + L] += s
            at += d * r.uniform(.85, 1.0)
        at += r.uniform(.35, 2.6)
    return out
def murmur(sec=26):
    n = sec * SR; x = np.zeros(n)
    for i in range(22): v = voice(sec, R.choice([105, 118, 132, 178, 198, 215]) * R.uniform(.93, 1.07), R.uniform(4.2, 5.8), 100 + i); d = R.uniform(.25, 1); put(x, R.integers(0, n), lp(v, 900 + 2600 * d, 1) * d)
    save("murmur", hp(room(x, 1.3, .55, True), 110), .07)
def talk(i, f0): save(f"talk_{i}", room(voice(13, f0, 5.0, 300 + i), .7, .22)[:15 * SR], .07)
def radio(sec=24):
    """A small old set playing a slow plucked tune in a five-note scale over two chords."""
    n = sec * SR; x = np.zeros(n); beat = SR * 60 / 80; sc = [0, 3, 5, 7, 10, 12, 15]; r = np.random.default_rng(12); ks = lambda f, d, br: pluck(f, d, br); step = 32; prev = 3
    for b in range(step):
        if r.random() < .72: prev = int(np.clip(prev + r.integers(-2, 3), 0, 6)); put(x, b * beat + (r.random() < .25) * beat / 2, pluck(220 * 2 ** (sc[prev] / 12), 1.4, .5) * .5)
        if b % 4 == 0: [put(x, b * beat + j * 500, pluck(110 * 2 ** (c / 12), 2.6, .3) * .42) for j, c in enumerate([(0, 7, 12, 15), (-4, 3, 8, 12)][(b // 8) % 2])]
        if b % 2: L = 2600; put(x, b * beat, bp(noise(L), 4000, 9000) * np.exp(-t_(L) * 60) * .10)
    x = x[:n]; x = np.tanh(bp(x, 320, 3300) * 2.2) + bp(noise(n), 600, 4000) * .008; save("radio", x, .09)
def pluck(f, d, br):
    n = int(d * SR); p = int(SR / f); b = lp(noise(p + 50), 2000 + 5000 * br)[50:]; y = np.zeros(n); y[:p] = b - b.mean()
    for i in range(p, n, p - 1 if p > 1 else 1):
        seg = y[i - p:i - p + min(p - 1, n - i)]; nxt = y[i - p + 1:i - p + 1 + len(seg)]; y[i:i + len(seg)] += .4985 * (seg + nxt)
    m = np.abs(y).max(); return y / (m + 1e-9) * np.minimum(1, (n - np.arange(n)) / 800)
def ding(name, modes, d, soft=0.0):   # struck china, metal
    n = int(d * SR); q = t_(n); x = sum(np.sin(2 * np.pi * f * q + i) * a * np.exp(-q * k) for i, (f, a, k) in enumerate(modes)); c = 90; x[:c] += noise(c) * .5 * (1 - soft) * np.linspace(1, 0, c); save(name, room(x, .6, .15), None, .6)
def drip(i):
    n = int(.22 * SR); q = t_(n); f = R.uniform(900, 1700); save(f"drip_{i}", room(np.sin(2 * np.pi * (f * q + f * 2.2 * q * q)) * np.exp(-q * 45) * np.minimum(1, q / .002), .9, .35), None, .5)
def splash(i): n = int(.20 * SR); q = t_(n); save(f"step_wet_{i}", bp(noise(n), 1400 + 300 * i, 7500) * np.exp(-q * 34) * np.minimum(1, q / .006) + bp(noise(n), 500, 1400) * np.exp(-q * 55) * .5, None, .5)
def tyres(sec=5): n = sec * SR; save("tyres", wrap(bp(noise(n + SR), 700, 6500, 1) * .7 + lp(noise(n + SR), 160) * 2.2 + .25 * np.sin(2 * np.pi * 62 * t_(n + SR)) * (1 + .3 * np.sin(2 * np.pi * 9 * t_(n + SR))), n), .13)
sizzle(); simmer(); hum(); murmur(); [talk(i, f) for i, f in enumerate((112, 196, 126))]; radio(); tyres()
for i in range(3): b = R.uniform(1900, 2700); ding(f"bowl_{i}", [(b, 1, 16), (b * 1.57, .6, 22), (b * 2.31, .35, 34), (b * .52, .3, 30)], .45)
for i in range(2): b = R.uniform(700, 950); ding(f"ladle_{i}", [(b, 1, 9), (b * 2.76, .7, 14), (b * 5.4, .4, 25), (b * 1.41, .3, 12)], .8, .5)
[drip(i) for i in range(3)]; [splash(i) for i in range(4)]
