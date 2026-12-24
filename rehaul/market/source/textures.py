"""Paints the market's materials: tiling colour / normal / ORM (occlusion, roughness, metal) sets, signs and cloths.
Run: python textures.py <out folder>. Everything is generated here; no outside images."""
import sys, os, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
OUT = sys.argv[1]; N = 1024
R = np.random.default_rng(7)

def fbm(beta=2.0, n=N, sx=1.0, sy=1.0, lo=0, seed=None):
    r = np.random.default_rng(seed) if seed is not None else R
    fx = np.fft.fftfreq(n)[None, :] * n; fy = np.fft.fftfreq(n)[:, None] * n   # sx < 1: marks run along x; sy < 1: along y (down)
    f = np.sqrt((fx * sy) ** 2 + (fy * sx) ** 2); f[0, 0] = 1
    a = np.where(f < lo, 0, f ** (-beta / 2 - 0.5)); a[0, 0] = 0
    z = np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * a).real
    z = (z - z.mean()) / z.std()
    return z
def u(z, k=1.0): return 1 / (1 + np.exp(-z * k * 1.7))
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(z, s): return gaussian_filter(z, s, mode="wrap")
def worley(k, n=N, seed=1):
    r = np.random.default_rng(seed); p = r.random((k, 2))
    q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    g = (np.stack(np.meshgrid(np.arange(n), np.arange(n), indexing="ij"), -1) + .5) / n
    d, i = cKDTree(q).query(g.reshape(-1, 2), k=2)
    return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n), (i[:, 0] % k).reshape(n, n)
def mix(a, b, t): return a * (1 - t[..., None]) + np.asarray(b) * t[..., None]
def col(c, n=N): return np.ones((n, n, 3)) * np.asarray(c, float)
def save(name, rgb, h, rough, metal=0.0, ao=None, depth=1.0):
    n = h.shape[0]
    if ao is None: ao = np.clip(1 - (blur(h, 9) - h) * 1.6, 0.35, 1)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * depth * 6; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth * 6
    nm = np.stack([-dx, dy, np.ones_like(h)], -1); nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{name}_c.png")
    Image.fromarray(((nm * .5 + .5) * 255).astype(np.uint8)).save(f"{OUT}/{name}_n.png")
    m = np.ones_like(h) * metal
    Image.fromarray((np.clip(np.stack([ao, np.ones_like(h) * rough, m], -1), 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{name}_o.png")
Y, X = np.mgrid[0:N, 0:N] / N

# --- ground ------------------------------------------------------------------------------------
def paving():   # 4 m: 8 rows of 0.5 m, slabs 1 m long, half bond
    row = np.floor(Y * 8); x = (X * 4 + (row % 2) * .5) % 4; ci = np.floor(x); fx = (x - ci); fy = Y * 8 - row
    warp = fbm(2.4) * .008
    ed = np.minimum(np.minimum(fx, 1 - fx) * 2, np.minimum(fy, 1 - fy)) + warp
    joint = 1 - ss(.012, .045, ed)
    idx = (row * 7 + ci * 13).astype(int); rr = np.random.default_rng(3).random(200); tone = rr[idx % 200]; tilt = rr[(idx * 3 + 5) % 200] - .5
    grit = fbm(.6); mid = fbm(1.8); big = fbm(3.2, lo=1)
    _, _, _ = 0, 0, 0
    d1, d2, _ = worley(26, seed=9); crack = (1 - ss(0, .0035, (d2 - d1) + np.abs(fbm(1.6)) * .0025)) * ss(.55, 1.0, fbm(2.6))
    h = .5 + .05 * tilt * 2 * (fx - .5) + .03 * (tone - .5) + mid * .012 + grit * .006 - joint * .16 - crack * .08
    c = mix(col((.20, .19, .18)), (.29, .27, .245), tone * .8 + .1)
    c *= (1 + mid * .07 + grit * .05)[..., None]
    c = mix(c, (.075, .07, .065), np.clip(joint * .9 + crack * .8, 0, 1))
    stain = ss(.5, 1.6, fbm(2.4)); c = mix(c, (.10, .085, .07), stain * .6)
    gum = np.zeros((N, N));
    for px, py in np.random.default_rng(5).random((46, 2)):
        dd = np.hypot((X - px + .5) % 1 - .5, (Y - py + .5) % 1 - .5); gum = np.maximum(gum, 1 - ss(.0025, .0042, dd + mid * .0003))
    c = mix(c, (.12, .115, .11), gum * .6)
    low = big * .8 - (h - blur(h, 30)) * 6 + joint * .5
    wet = ss(-.1, .5, low); pud = ss(.75, 1.05, low)
    c *= (1 - .34 * wet)[..., None]; c = mix(c, (.46, .47, .50), pud * .85)   # a puddle is made part mirror: see metal below
    rough = .78 + grit * .05 - wet * .38; rough = rough * (1 - pud) + .07 * pud
    hh = h * (1 - pud) + (.5 + .0) * pud
    save("paving", c, hh, rough, pud * .62 + wet * .06, depth=2.2, ao=np.clip(1 - joint * .5, .3, 1))
def asphalt():
    d, d2, i = worley(9000, seed=2); st = np.random.default_rng(4).random(9000)[i]
    h = .5 + (.012 - d) * 9 + fbm(2.2) * .02
    big = fbm(3, lo=1); d1, dd2, _ = worley(12, seed=12); crack = (1 - ss(0, .004, dd2 - d1 + np.abs(fbm(1.5)) * .003)) * ss(.2, .8, fbm(2.8))
    c = mix(col((.045, .046, .05)), (.12, .118, .115), st * .55); c = mix(c, (.02, .02, .02), crack); h -= crack * .2
    wet = ss(-.6, .5, big); pud = ss(.55, .95, big)
    c *= (1 - .3 * wet)[..., None]; c = mix(c, (.42, .43, .46), pud * .8); r = .75 - .42 * wet; r = r * (1 - pud) + .03 * pud; h = h * (1 - pud) + .5 * pud
    save("asphalt", c, h, r, pud * .6 + wet * .05, depth=1.3)
def concrete(name="concrete", base=(.30, .29, .27)):   # 4 m, board-marked lifts
    lift = (Y * 3) % 1; seam = 1 - ss(.004, .012, np.minimum(lift, 1 - lift)); sv = (X * 2) % 1; seam = np.maximum(seam, (1 - ss(.003, .008, np.minimum(sv, 1 - sv))) * .8)
    tie = np.zeros((N, N))
    for a in range(4):
        for b in range(6): tie = np.maximum(tie, 1 - ss(.006, .009, np.hypot((X - (a + .5) / 4 + .5) % 1 - .5, (Y - (b + .5) / 6 + .5) % 1 - .5)))
    pores = ss(1.6, 2.4, blur(R.standard_normal((N, N)), 1.3) * 4.6); mid = fbm(2.2); g = fbm(.8)
    h = .5 + mid * .02 + g * .004 - seam * .06 - tie * .16 - pores * .05
    streak = ss(.2, 1.7, fbm(1.7, sy=.09) * .8 + fbm(2.4) * .6); rust = ss(1.1, 2.4, fbm(1.7, sy=.08, seed=77) + tie)
    c = col(base) * (1 + mid * .10 + g * .04)[..., None]; c = mix(c, (.085, .08, .075), streak * .72); c = mix(c, (.20, .10, .045), rust * .55)
    c = mix(c, (.08, .075, .07), np.clip(seam * .5 + tie * .8 + pores * .5, 0, 1))
    save(name, c, h, .84 - streak * .22 + g * .03, depth=1.6)
# --- wood, metal, cloth ----------------------------------------------------------------------------
def planks(name, dark, light, paint=None, n_b=8, wear=.5):   # 2 m, boards along x
    b = np.floor(Y * n_b); f = Y * n_b - b; rr = np.random.default_rng(11).random(64); t = rr[b.astype(int) % 64]
    gap = 1 - ss(.015, .05, np.minimum(f, 1 - f)); X2 = (X + t * .7) % 1; gr = fbm(1.5, sx=.06, sy=1.0); fine = fbm(.7, sx=.03)
    yi = (np.arange(N)[:, None] + (blur(fbm(2.6), 4) * 10)).astype(int) % N; gr = gr[yi, np.arange(N)[None, :]]
    end = 1 - ss(.0015, .004, np.abs(X2 - .5)); nail = np.zeros((N, N))
    for s in (-.016, .016):
        nail = np.maximum(nail, 1 - ss(.0022, .0034, np.hypot(X2 - .5 - s, (f - .5) / n_b)))
    h = .5 + gr * .02 + fine * .012 + (t - .5) * .05 - gap * .3 - end * .2 - nail * .1
    c = mix(col(dark), light, u(gr * .8 + (t - .5) * 2.4)); r = .72 + fine * .04
    if paint is not None:
        chip = ss(wear - .25, wear + .1, u(fbm(1.7) * .9 + gr * .45 + gap * 1.4)); pc = col(paint) * (1 + fbm(2.4) * .10 + (t[..., None][..., 0] - .5) * .2)[..., None]
        c = pc * (1 - chip[..., None]) + c * chip[..., None]; h += (1 - chip) * .03; r = r * chip + .48 * (1 - chip)
    grime = ss(.3, 1.6, fbm(2.3)); c = mix(c, (.035, .03, .025), np.clip(gap + end * .8 + nail + grime * .45, 0, 1))
    save(name, c, h, r, depth=1.5)
def steel(name="steel", base=(.56, .56, .55), brushed=True, rough=.3):   # 1 m
    br = fbm(.4, sx=.02) if brushed else fbm(1.2); sm = fbm(2.4); sc = ss(2.3, 2.9, np.abs(fbm(.9, sx=.05, seed=5)))
    dent = blur(fbm(2.8), 6); c = col(base) * (1 + br * .035 + sm * .05)[..., None]; dirt = ss(.6, 2., fbm(2.1)); c = mix(c, (.16, .13, .10), dirt * .55)
    save(name, c, .5 + br * .004 + dent * .02 + sc * .02, rough + br * .035 + sm * .06 + dirt * .28, .95 - dirt * .5, depth=1., ao=np.ones((N, N)))
def paintmetal():   # 1 m, neutral: tinted per material
    chip = ss(1.25, 1.55, fbm(1.7) + fbm(.9) * .25); rust = blur(chip, 5) * 1.6; g = fbm(1.0); m = fbm(2.4)
    c = col((.82, .82, .82)) * (1 + m * .08 + g * .02)[..., None]; run = ss(1.0, 2.2, fbm(1.6, sy=.07)); c = mix(c, (.30, .19, .12), np.clip(rust * .7 + run * .45, 0, .85)); c = mix(c, (.16, .09, .055), chip)
    save("paintmetal", c, .5 + g * .004 + m * .01 - chip * .05, .42 + m * .07 + chip * .42 + run * .2, chip * .3, depth=1.4, ao=np.ones((N, N)))
def corrugated():   # 2 m, ribs down (along y)
    k = 26; w = np.sin(X * k * 2 * np.pi); m = fbm(2.3); rust = ss(-.1, 1.5, fbm(1.9, sy=.22) + m * .5); sheet = 1 - ss(.002, .006, np.abs((X * 2) % 1 - .5) / 2)
    c = col((.34, .35, .34)) * (1 + m * .1)[..., None]; c = mix(c, (.26, .13, .065), rust * .85); c = mix(c, (.10, .055, .035), ss(1.0, 2.1, fbm(1.6)) * .7); c *= (.8 + .2 * u(w, 1.4))[..., None]; c = mix(c, (.04, .03, .03), sheet * .7)
    save("corrugated", c, .5 + w * .2 + fbm(1.2) * .006 - sheet * .1, .5 + rust * .34, .75 * (1 - rust), depth=1.1, ao=.65 + .35 * u(w, 1.6))
def canvas(name, a, b, k=5):   # 2 m, stripes run down (along y)
    wv = np.sin(X * 330 * 2 * np.pi) * np.sin(Y * 330 * 2 * np.pi); s = ss(.46, .54, np.abs(((X * k) % 1) * 2 - 1)); m = fbm(2.3); fade = u(fbm(3., lo=1))
    c = mix(col(a), b, s); c = c * (1 + m * .08 + wv * .06)[..., None]; g = c.mean(-1, keepdims=True); c = c * .75 + g * .25 + (.05 * fade)[..., None]
    dirt = ss(.3, 1.9, fbm(1.8, sy=.15)); c = mix(c, (.09, .075, .06), dirt * .6)
    save(name, c, .5 + wv * .02 + m * .02, .88 - dirt * .1, depth=1., ao=np.ones((N, N)))
def tile():   # 1 m: 10 cm glazed wall tile
    k = 10; fx = (X * k) % 1; fy = (Y * k) % 1; ed = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)); gr = 1 - ss(.02, .05, ed); i = (np.floor(X * k) * 17 + np.floor(Y * k) * 5).astype(int)
    rr = np.random.default_rng(8).random(300); t = rr[i % 300]; m = fbm(2.2); dirt = ss(.3, 1.7, fbm(1.9, sy=.2)); brk = (t > .965)
    c = mix(col((.60, .62, .56)), (.70, .70, .63), t); c *= (1 + m * .03)[..., None]; c = mix(c, (.20, .16, .10), dirt * .55); c = mix(c, (.13, .11, .09), np.clip(gr + brk * .7, 0, 1))
    save("tile", c, .5 + ss(0, .16, ed) * .10 + (t - .5) * .02 - brk * .1, .12 + dirt * .35 + gr * .6 + brk * .5, depth=1.6)
def plaster():   # 4 m
    m = fbm(2.4); g = fbm(1.1); peel = ss(.9, 1.15, fbm(2.) + g * .15); st = ss(.1, 1.7, fbm(1.7, sy=.1))
    c = col((.36, .34, .29)) * (1 + m * .12 + g * .03)[..., None]; c = mix(c, (.10, .095, .085), st * .7); c = mix(c, (.25, .15, .11), peel * .8)
    save("plaster", c, .5 + m * .02 + g * .012 - peel * .08, .86 - st * .15, depth=1.6)
def misc():
    g = fbm(1.0); m = fbm(2.3)
    c = col((.42, .29, .17)) * (1 + m * .06 + g * .03)[..., None]; fl = np.sin(X * 120 * 2 * np.pi); save("cardboard", c * (1 + fl * .02)[..., None], .5 + fl * .012 + m * .01, .9)
    z = blur(R.standard_normal((N, N)), 2) * 7; d1, d2, i = worley(1500, seed=21); t = np.random.default_rng(1).random(1500)[i]
    save("ice", mix(col((.36, .44, .48)), (.62, .68, .70), t), .5 + (d2 - d1) * 5 + (t - .5) * .25, .10 + .22 * t, depth=1.6)
    k = 9; wx = np.sin(X * 40 * 2 * np.pi); wy = np.sin(Y * 40 * 2 * np.pi); wv = np.where(np.sin(X * 40 * np.pi) * np.sin(Y * 40 * np.pi) > 0, wx, wy)
    save("wicker", mix(col((.20, .12, .055)), (.48, .33, .17), u(wv + m * .4)), .5 + wv * .10, .75, depth=1.4)
    sc = np.zeros((N, N)); yy = Y * 34; xx = X * 34 + (np.floor(yy) % 2) * .5; q = np.hypot((xx % 1) - .5, (yy % 1) - .15); sc = ss(.75, .2, q) if False else 1 - ss(.35, .8, q)
    belly = u(np.cos(Y * 2 * np.pi) * 1.6); c = mix(col((.12, .16, .19)), (.62, .62, .58), belly); c *= (.8 + .35 * sc)[..., None]; save("fish", c, .5 + sc * .06, .16 + .12 * sc, .35, depth=1.2)
    f = fbm(.9); r = u(fbm(2.)); save("skin", col((.92, .92, .92)) * (1 + m * .10 + f * .05)[..., None], .5 + blur(R.standard_normal((N, N)), 3) * .25, .42 + r * .12, depth=1.)
    save("cloth", col((.8, .8, .8)) * (1 + m * .08 + g * .03)[..., None], .5 + np.sin(X * 260 * 2 * np.pi) * np.sin(Y * 260 * 2 * np.pi) * .02 + m * .02, .9)
    coal = ss(-.3, .5, d2 * 60 - d1 * 60 - .3); Image.fromarray((np.clip(mix(col((1., .30, .04)), (.05, .008, .002), coal), 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/coal_e.png"); save("coal", mix(col((.30, .26, .24)), (.05, .045, .04), coal), .5 + (d2 - d1) * 6, .95)

# --- the script, signs, cloths -------------------------------------------------------------------------
def glyph(d, x, y, s, r, fill, w):
    """An invented character: a few strokes on a square. Not a real script."""
    def P(a, b): return (x + a * s, y + b * s)
    def L(*p):
        q = [P(*k) for k in p]; d.line(q, fill=fill, width=w, joint="curve")
        for k in (q[0], q[-1]): d.ellipse([k[0] - w / 2, k[1] - w / 2, k[0] + w / 2, k[1] + w / 2], fill=fill)
    kind = r.integers(0, 6)
    if kind == 0: L((.08, .15), (.92, .15)); L((.5, .15), (.5, .55), (.12, .92)); L((.5, .5), (.9, .9)); L((.2, .42), (.36, .42))
    if kind == 1: L((.12, .1), (.12, .9), (.88, .9)); L((.12, .1), (.7, .1), (.7, .52), (.12, .52)); L((.88, .3), (.88, .7))
    if kind == 2: L((.1, .3), (.9, .3)); L((.3, .08), (.3, .9)); L((.7, .08), (.7, .62), (.92, .9)); L((.3, .62), (.7, .62))
    if kind == 3: L((.5, .06), (.12, .4), (.88, .4)); L((.5, .4), (.5, .94)); L((.16, .68), (.84, .68)); L((.2, .92), (.3, .8))
    if kind == 4: L((.1, .12), (.9, .12), (.9, .88), (.62, .88)); L((.1, .12), (.1, .88)); L((.32, .36), (.68, .36)); L((.32, .6), (.68, .6))
    if kind == 5: L((.1, .22), (.46, .22), (.2, .9)); L((.62, .06), (.62, .7), (.9, .9)); L((.46, .44), (.92, .44)); L((.1, .55), (.34, .55))
    if r.random() < .5: a, b = r.random(2) * .5 + .25; d.ellipse([*P(a - .05, .97 - .05), *P(a + .05, .97 + .05)], fill=fill)
def sign(name, w, h, bg, fg, cells, seed, sub=None, border=None, vertical=False, dirt=.5, glow=True):
    r = np.random.default_rng(seed); S = 2; im = Image.new("RGB", (w * S, h * S), tuple(int(c * 255) for c in bg)); d = ImageDraw.Draw(im); f = tuple(int(c * 255) for c in fg)
    if border: b = int(min(w, h) * S * .05); d.rounded_rectangle([b, b, w * S - b, h * S - b], b * 2, outline=tuple(int(c * 255) for c in border), width=max(3, b // 3))
    pad = .12
    if vertical: s = min(w * S * .66, h * S * (1 - 2 * pad) / cells * .86); pts = [((w * S - s) / 2, h * S * pad + i * (h * S * (1 - 2 * pad)) / cells) for i in range(cells)]
    else:
        hh = h * S * (.58 if sub else .72); s = min(hh, w * S * (1 - 2 * pad) / cells * .86); y0 = h * S * (.11 if sub else .14); step = w * S * (1 - 2 * pad) / cells; pts = [(w * S * pad + i * step + (step - s) / 2, y0) for i in range(cells)]
    for p in pts: glyph(d, *p, s, r, f, max(3, int(s * .115)))
    if sub:
        n = cells * 3; s2 = h * S * .13; x0 = w * S * .5 - n * s2 * .6
        for i in range(n): glyph(d, x0 + i * s2 * 1.2, h * S * .78, s2, r, tuple(int(c * 255) for c in sub), max(2, int(s2 * .13)))
    im = im.resize((w, h), Image.LANCZOS); a = np.asarray(im, float) / 255
    n = max(w, h); nn = 1024; g = fbm(2.2, nn, seed=seed + 50)[:h, :w] if n <= nn else 0; st = ss(.5, 2., fbm(1.7, nn, sy=.1, seed=seed + 9)[:h, :w])
    yy, xx = np.mgrid[0:h, 0:w]; tube = .78 + .22 * np.exp(-(((yy / h * 3) % 1 - .5) ** 2) * 14) if not vertical else .78 + .22 * np.exp(-(((xx / w * 2) % 1 - .5) ** 2) * 14)
    a = a * (1 + g * .05)[..., None] * (1 - st * dirt)[..., None]
    if glow: a = a * tube[..., None]
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{name}.png")
def signs():
    W = (.93, .90, .80)
    sign("sign_0", 1024, 256, (.62, .05, .05), W, 5, 1, sub=(1, .8, .4), border=(1, .8, .5))
    sign("sign_1", 1024, 256, (.90, .82, .62), (.35, .04, .03), 6, 2, sub=(.1, .08, .06))
    sign("sign_2", 1024, 256, (.04, .20, .20), (.65, .98, .92), 5, 3, sub=(.9, .9, .8))
    sign("sign_3", 1024, 256, (.92, .60, .16), (.12, .05, .03), 5, 4, sub=(.5, .05, .03), border=(.3, .08, .03))
    sign("sign_4", 1024, 256, (.88, .90, .88), (.05, .16, .34), 6, 5, sub=(.7, .08, .06))
    sign("blade_0", 256, 1024, (.60, .04, .06), W, 5, 6, border=(1, .7, .5), vertical=True)
    sign("blade_1", 256, 1024, (.03, .16, .17), (.55, 1, .92), 5, 7, border=(.3, .8, .75), vertical=True)
    sign("blade_2", 256, 1024, (.90, .86, .74), (.12, .09, .08), 5, 8, vertical=True)
    sign("blade_3", 256, 1024, (.88, .52, .10), (.15, .05, .02), 4, 9, border=(.2, .05, .02), vertical=True)
    sign("gate", 1024, 256, (.10, .015, .018), (1, .74, .34), 4, 21, sub=(.95, .45, .22), border=(.75, .45, .2), glow=False, dirt=.35)
    for i, (bg, fg) in enumerate([((.10, .13, .24), W), ((.40, .055, .045), W), ((.72, .66, .52), (.12, .1, .1))]):
        sign(f"noren_{i}", 1024, 512, bg, fg, 3, 30 + i, glow=False, dirt=.45)
    for i in range(4):   # menus: rows of small writing with a price tick
        r = np.random.default_rng(60 + i); bg = [(.10, .11, .10), (.80, .76, .62), (.42, .08, .06), (.10, .11, .10)][i]; fg = [(.86, .84, .74), (.15, .1, .08), (.95, .82, .5), (.9, .7, .4)][i]
        im = Image.new("RGB", (512, 768), tuple(int(c * 255) for c in bg)); d = ImageDraw.Draw(im); f = tuple(int(c * 255) for c in fg)
        for k in range(3): glyph(d, 90 + k * 118, 30, 92, r, f, 11)
        for row in range(9):
            y = 170 + row * 62
            for k in range(r.integers(3, 7)): glyph(d, 40 + k * 44, y, 34, r, f, 4)
            for k in range(2): glyph(d, 400 + k * 38, y, 30, r, f, 4)
        a = np.asarray(im, float) / 255; a *= (1 - ss(.4, 2, fbm(1.9, 1024, seed=90 + i)[:768, :512]) * .4)[..., None]; Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/menu_{i}.png")
    for i in range(4):   # posters
        r = np.random.default_rng(120 + i); a = np.ones((768, 512, 3)) * [(.62, .56, .42), (.10, .20, .24), (.46, .10, .08), (.55, .55, .52)][i]; im = Image.fromarray((a * 255).astype(np.uint8)); d = ImageDraw.Draw(im); f = [(120, 20, 16), (230, 190, 90), (240, 225, 190), (24, 30, 44)][i]
        if i == 0: d.ellipse([106, 200, 406, 500], fill=f)
        if i == 1: [d.line([(0, 260 + k * 34), (512, 160 + k * 46)], fill=f, width=9) for k in range(9)]
        if i == 2: d.polygon([(256, 170), (430, 540), (82, 540)], fill=f)
        if i == 3: [d.rectangle([60 + k * 82, 520 - int(r.random() * 320), 122 + k * 82, 540], fill=f) for k in range(5)]
        for k in range(4): glyph(d, 40 + k * 112, 36, 96, r, f, 12)
        for k in range(9): glyph(d, 40 + k * 48, 610, 36, r, f, 4)
        a = np.asarray(im, float) / 255; w = ss(.5, 1.9, fbm(2., 1024, seed=140 + i)[:768, :512]); a = mix(a, (.20, .18, .15), w * .7); Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/poster_{i}.png")
    for i in range(3):   # what the old screens show: a readout, a ball game, a feed
        r = np.random.default_rng(300 + i); im = Image.new("RGB", (256, 192), [(4, 20, 14), (6, 10, 30), (16, 18, 22)][i]); d = ImageDraw.Draw(im); f = [(90, 255, 170), (255, 220, 120), (170, 200, 220)][i]
        if i == 0:
            for y in range(9): [glyph(d, 14 + k * 20, 12 + y * 19, 13, r, f, 2) for k in range(r.integers(3, 11))]
        if i == 1: d.rectangle([20, 20, 236, 172], outline=f, width=3); d.rectangle([40, 70, 46, 120], fill=f); d.rectangle([210, 50, 216, 100], fill=f); d.ellipse([120, 90, 130, 100], fill=f); glyph(d, 100, 28, 24, r, f, 3); glyph(d, 136, 28, 24, r, f, 3)
        if i == 2: d.polygon([(0, 192), (90, 90), (166, 90), (256, 192)], fill=(60, 74, 84)); [d.rectangle([x, 60, x + 34, 118], fill=(34, 44, 54)) for x in (10, 52, 172, 214)]; d.ellipse([112, 84, 128, 100], fill=f); d.rectangle([110, 100, 130, 136], fill=f)
        a = np.asarray(im.filter(ImageFilter.GaussianBlur(.8)), float) / 255; yy, xx = np.mgrid[0:192, 0:256]; a = (a + .035) * (.72 + .28 * np.sin(yy * np.pi * .66))[..., None] * (1 - .5 * (((xx / 128 - 1) ** 2 + (yy / 96 - 1) ** 2) / 2))[..., None]
        Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/crt_{'abc'[i]}.png")
    r = np.random.default_rng(400); a = np.ones((512, 768, 3)) * (.95, .80, .56); yy, xx = np.mgrid[0:512, 0:768]   # a shop seen through its window
    for sh in range(4):
        y0 = 70 + sh * 92; a[y0 + 70:y0 + 78] *= .25; x = 10
        while x < 745: w = int(r.integers(14, 40)); h = int(r.integers(26, 66)); a[y0 + 70 - h:y0 + 70, x:x + w] *= r.random(3) * .75 + .12; x += w + int(r.integers(2, 10))
    a[:58] *= .5; a[455:] *= .2; a[150:470, 560:650] *= .16; a[100:160, 580:628] *= .2; a *= (.65 + .35 * np.exp(-((xx - 380) / 300.) ** 2))[..., None]
    Image.fromarray((np.clip(gaussian_filter(a, (1.6, 1.6, 0)), 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/shopfront.png")
    # paper lantern skins: a mark, lighter at the middle, ribs come from the model
    for i, (bg, fg) in enumerate([((.95, .20, .08), (.12, .02, .01)), ((1., .72, .38), (.30, .06, .03))]):
        r = np.random.default_rng(160 + i); im = Image.new("RGB", (1024, 512), tuple(int(c * 255) for c in bg)); d = ImageDraw.Draw(im)
        for x in (150, 662): glyph(d, x, 140, 220, r, tuple(int(c * 255) for c in fg), 30)
        a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.2)), float) / 255; y = np.linspace(-1, 1, 512)[:, None, None]; a = a * (1.0 - .5 * np.abs(y) ** 2.2) * (1 + fbm(1.2, 1024, seed=170)[:512, :, None] * .04); Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/lantern_{i}.png")
    # lit windows: a curtain, a blind, a room
    for i in range(4):
        r = np.random.default_rng(200 + i); a = np.ones((256, 256, 3)) * [(1, .70, .36), (.75, .86, .80), (1, .56, .26), (.95, .80, .55)][i]; yy, xx = np.mgrid[0:256, 0:256] / 256
        a *= (.45 + .55 * np.exp(-((xx - .5) ** 2 + (yy - .2) ** 2) * 3))[..., None]
        if i in (0, 2): a *= (.72 + .28 * np.sin(xx * 60 + np.sin(yy * 4) * .6))[..., None]
        if i == 1: a *= (.55 + .45 * (np.sin(yy * 150) > -.3))[..., None]
        if i == 3: a[150:, 30:90] *= .15; a[110:150, 40:80] *= .2; a[:, 180:186] *= .3; a[180:, 120:240] *= .25
        Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/window_{i}.png")
os.makedirs(OUT, exist_ok=True)
paving(); asphalt(); concrete()
planks("planks", (.10, .065, .04), (.27, .185, .11)); planks("planks_green", (.10, .065, .04), (.25, .17, .10), (.10, .17, .145)); planks("planks_red", (.10, .065, .04), (.25, .17, .10), (.26, .055, .04)); planks("timber", (.055, .035, .024), (.15, .095, .06), n_b=2)
steel(); paintmetal(); corrugated(); canvas("canvas_red", (.42, .06, .045), (.58, .52, .42)); canvas("canvas_teal", (.05, .19, .18), (.50, .48, .40)); canvas("canvas_tan", (.40, .32, .21), (.34, .26, .17), 2)
tile(); plaster(); misc(); signs()
