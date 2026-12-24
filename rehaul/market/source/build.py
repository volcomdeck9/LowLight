"""Models the Kiln night market slice in Blender and lays it out. Run: python build.py <out folder>
Writes market.glb (material names are looked up by market.gd) and market.json (lights, steam, people, colliders).
Blender axes: x across the lane, y down the lane (Godot -z), z up. UVs are in metres."""
import bpy, bmesh, math, json, sys, random
from mathutils import Vector as V, Matrix as M, Euler, noise
OUT = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
D = {"lights": [], "steam": [], "people": [], "boxes": [], "sounds": []}
def face(dx, dy):   # the facing (degrees) people use, from a direction on the ground
    return round(math.degrees(math.atan2(dx, -dy)) - 180, 1)
MATS = {}
def mat(n):
    if n not in MATS: MATS[n] = bpy.data.materials.new(n)
    return MATS[n]
def gd(p): return [round(p[0], 3), round(p[2], 3), round(-p[1], 3)]
def light(p, c, e, r, kind="omni", shadow=False, to=None, ang=45, size=0.0): D["lights"].append({"p": gd(p), "c": c, "e": e, "r": r, "k": kind, "s": shadow, "to": gd(to) if to else None, "a": ang, "z": size})
WARM = [1.0, .62, .30]; BULB = [1.0, .74, .44]; RED = [1.0, .22, .10]; TEAL = [.35, 1.0, .88]; COLD = [.78, .92, 1.0]

class Kit:
    """Collects primitives into one mesh with several materials."""
    def __init__(s): s.bm = bmesh.new(); s.uv = s.bm.loops.layers.uv.new("UVMap"); s.names = []; s.x = [M()]
    def mi(s, n):
        if n not in s.names: s.names.append(n)
        return s.names.index(n)
    def push(s, loc=(0, 0, 0), rot=(0, 0, 0), sc=1.0): s.x.append(s.x[-1] @ M.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ M.Scale(sc, 4)); return s
    def pop(s): s.x.pop()
    def done(s, bm, m, uv="box", smooth=True, off=None):
        """Moves a finished piece in: box UVs in metres before the transform, so the grain follows the piece."""
        o = off if off is not None else (random.random() * 3, random.random() * 3); i = s.mi(m); mp = {}; X = s.x[-1]
        ul = bm.loops.layers.uv.get("UVMap")
        for v in bm.verts: mp[v] = s.bm.verts.new(X @ v.co)
        bm.normal_update()
        for f in bm.faces:
            try: g = s.bm.faces.new([mp[v] for v in f.verts])
            except ValueError: continue
            g.material_index = i; g.smooth = smooth; n = f.normal; a = max(range(3), key=lambda k: abs(n[k]))
            for l, h in zip(f.loops, g.loops):
                c = l.vert.co
                if uv == "own" and ul: h[s.uv].uv = l[ul].uv
                elif a == 0: h[s.uv].uv = (c.y + o[0], c.z + o[1])
                elif a == 1: h[s.uv].uv = (c.x + o[0], c.z + o[1])
                else: h[s.uv].uv = (c.x + o[0], c.y + o[1])
        bm.free()
    def box(s, p, d, m, b=.008, rot=(0, 0, 0), seg=2, grain=None, off=None):
        """p centre, d size. grain 'z'/'y': the texture's x runs along that axis (boards)."""
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); 
        for v in bm.verts: v.co = V((v.co.x * d[0], v.co.y * d[1], v.co.z * d[2]))
        b = min(b, min(d) * .45); thin = min(d)
        if thin < .018: b = 0
        elif thin < .06: seg = 1
        if b > 0: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=seg, affect="EDGES", profile=.5)
        uv = "box"
        if grain:
            uv = "own"; ul = bm.loops.layers.uv.new("UVMap"); bm.normal_update(); o = (random.random() * 3, random.random() * 3); g = "xyz".index(grain)
            for f in bm.faces:
                a = max(range(3), key=lambda k: abs(f.normal[k])); ax = [k for k in range(3) if k != a]; U = g if g in ax else ax[0]; W = [k for k in ax if k != U][0]
                for l in f.loops: l[ul].uv = (l.vert.co[U] + o[0], l.vert.co[W] + o[1])
        s.push(p, rot); s.done(bm, m, uv, off=off); s.pop()
    def lathe(s, p, prof, m, n=24, rot=(0, 0, 0), sc=1.0, wob=0.0, uvm=False, caps=False):
        """Turns a profile [(radius, z)] round z. uvm: u 0..1 round, v 0..1 along the profile (lantern skins)."""
        bm = bmesh.new(); ul = bm.loops.layers.uv.new("UVMap"); L = [0]
        for a, b in zip(prof, prof[1:]): L.append(L[-1] + math.dist(a, b))
        rings = [[bm.verts.new((r * math.cos(k / n * math.tau) * (1 + wob * math.sin(k * 2.7)), r * math.sin(k / n * math.tau), z)) for k in range(n)] if r > 1e-5 else [bm.verts.new((0, 0, z))] for r, z in prof]
        R = max(r for r, _ in prof)
        for j in range(len(prof) - 1):
            A, B = rings[j], rings[j + 1]
            for k in range(n):
                q = (k + 1) % n
                vs = [A[k % len(A)], A[q % len(A)], B[q % len(B)], B[k % len(B)]]; us = [(k, j), (k + 1, j), (k + 1, j + 1), (k, j + 1)]
                kk = []; uu = []
                for v, w in zip(vs, us):
                    if v not in kk: kk.append(v); uu.append(w)
                if len(kk) < 3: continue
                f = bm.faces.new(kk)
                for l, w in zip(f.loops, uu): l[ul].uv = (w[0] / n, 1 - L[w[1]] / L[-1]) if uvm else (w[0] / n * math.tau * R, L[w[1]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces) if not uvm else None
        s.push(p, rot, sc); s.done(bm, m, "own"); s.pop()
    def cyl(s, p, r, h, m, n=16, rot=(0, 0, 0), b=.004, r2=None):
        r2 = r if r2 is None else r2; b = min(b, r * .4, h * .3); s.lathe(p, [(0, 0), (r - b, 0), (r, b), (r2, h - b), (r2 - b, h), (0, h)], m, n, rot)
    def tube(s, pts, r, m, n=8):
        """A round bar or cable through points."""
        pts = [V(p) for p in pts]; bm = bmesh.new(); ul = bm.loops.layers.uv.new("UVMap"); rings = []; ln = 0; up = V((0, 0, 1)); ls = []
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); a = t.cross(up if abs(t.dot(up)) < .95 else V((1, 0, 0))).normalized(); c = a.cross(t)
            rings.append([bm.verts.new(p + (a * math.cos(k / n * math.tau) + c * math.sin(k / n * math.tau)) * r) for k in range(n)]); ln += (p - pts[i - 1]).length if i else 0; ls.append(ln)
        for i in range(len(pts) - 1):
            for k in range(n):
                q = (k + 1) % n; f = bm.faces.new([rings[i][k], rings[i][q], rings[i + 1][q], rings[i + 1][k]])
                for l, w in zip(f.loops, [(k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1)]): l[ul].uv = (w[0] / n * r * 6.28, ls[w[1]])
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); s.done(bm, m, "own")
    def sheet(s, f, nu, nv, m, uvs=(1, 1), thick=.006, uvo=(0, 0)):
        """A surface from f(u, v) -> point, given a little thickness (cloth, signs)."""
        bm = bmesh.new(); ul = bm.loops.layers.uv.new("UVMap"); g = [[bm.verts.new(f(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
        for i in range(nu):
            for j in range(nv):
                F = bm.faces.new([g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]])
                for l, w in zip(F.loops, [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]): l[ul].uv = (w[0] / nu * uvs[0] + uvo[0], w[1] / nv * uvs[1] + uvo[1])
        if thick: bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
        s.done(bm, m, "own")
    def quad(s, p, w, h, m, rot=(0, 0, 0)):
        """A picture facing -y, upright, u 0..1 v 0..1."""
        s.push(p, rot); s.sheet(lambda u, v: V(((u - .5) * w, 0, (v - .5) * h)), 1, 1, m, thick=0); s.pop()
    def ball(s, p, r, m, sc=(1, 1, 1), sub=3, bump=0.0, fr=3.0, rot=(0, 0, 0)):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); o = V((random.random() * 50,) * 3)
        for v in bm.verts:
            k = 1 + bump * noise.noise(v.co * fr + o); v.co = V((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) * r * k
        s.push(p, rot); s.done(bm, m); s.pop()
    def obj(s, name, loc=(0, 0, 0), rot=0, coll=True):
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        for n in s.names: me.materials.append(mat(n))
        me.set_sharp_from_angle(angle=math.radians(38)); ob = bpy.data.objects.new(name, me); ob.location = loc; ob.rotation_euler.z = rot; bpy.context.collection.objects.link(ob); return ob
def inst(ob, loc, rot=(0, 0, 0), sc=1.0):
    o = bpy.data.objects.new(ob.name + "_i", ob.data); o.location = loc; o.rotation_euler = rot; o.scale = (sc,) * 3; bpy.context.collection.objects.link(o); return o
R = random.Random(11); random.seed(5)
def rr(a, b): return R.uniform(a, b)

# --- small things ---------------------------------------------------------------------------------
def bowl(k, p, m="ceramic", r=.085, food=None):
    k.lathe(p, [(0, .004), (r * .45, .004), (r * .47, 0), (r * .52, 0), (r * .52, .012), (r * .8, .03), (r, .072), (r * .985, .075), (r * .94, .072), (r * .74, .036), (0, .02)], m, 22)
    if food: k.lathe((p[0], p[1], p[2] + .052), [(0, .006), (r * .5, .004), (r * .86, 0)], food, 18)
def pot(k, p, r=.2, h=.3, lid=False, m="steel"):
    k.lathe(p, [(0, 0), (r - .02, 0), (r, .02), (r, h - .008), (r + .012, h), (r + .012, h + .006), (r - .006, h + .006), (r - .008, h - .06), (0, h - .062)] if not lid else [(0, 0), (r - .02, 0), (r, .02), (r, h), (r + .014, h + .004), (r + .014, h + .014), (r * .6, h + .05), (.03, h + .06), (.018, h + .075), (.03, h + .10), (0, h + .105)], m, 28)
    if not lid: k.lathe((p[0], p[1], p[2] + h - .05), [(0, .0), (r - .012, 0)], "broth", 24)
    for s in (-1, 1): k.tube([(p[0] + s * (r - .004), p[1] - .05, p[2] + h * .74), (p[0] + s * (r + .045), p[1] - .04, p[2] + h * .76), (p[0] + s * (r + .045), p[1] + .04, p[2] + h * .76), (p[0] + s * (r - .004), p[1] + .05, p[2] + h * .74)], .008, m)
def bottle(k, p, m, h=.26, r=.034):
    k.lathe(p, [(0, 0), (r, 0), (r, h * .58), (r * .8, h * .68), (r * .36, h * .8), (r * .36, h * .96), (r * .46, h * .96), (r * .46, h), (0, h)], m, 14); k.lathe((p[0], p[1], p[2] + h * .18), [(r + .0008, 0), (r + .0008, h * .28)], R.choice(["label_a", "label_b", "label_c"]), 14)
def jar(k, p, r=.08, h=.2, fill="tea_a"):
    k.lathe(p, [(0, .006), (r - .008, .006), (r - .008, h * .7), (0, h * .74)], fill, 16); k.lathe(p, [(0, 0), (r, 0), (r, h * .84), (r * .8, h * .92), (r * .8, h)], "glass", 18); k.lathe((p[0], p[1], p[2] + h * .96), [(0, .03), (r * .84, .028), (r * .86, 0)], "lid", 18)
def crate(k, p, d=(.5, .36, .26), m="planks", rz=0):
    k.push(p, (0, 0, rz)); w, l, h = d
    for sx in (-1, 1):
        for sy in (-1, 1): k.box((sx * (w / 2 - .02), sy * (l / 2 - .02), h / 2), (.035, .035, h), m, .003, grain="z")
    for z in (.05, h * .5, h - .045):
        for s in (-1, 1): k.box((0, s * l / 2, z), (w, .014, h * .25), m, .003, grain="x"); k.box((s * w / 2, 0, z), (.014, l - .02, h * .25), m, .003, grain="y")
    for i in range(5): k.box((0, -l / 2 + (i + .5) * l / 5, .012), (w - .03, l / 5 - .012, .014), m, .002, grain="x")
    k.pop()
def bin_(k, p, d=(.44, .32, .24), m="plastic_blue", rz=0):
    """A moulded plastic crate: ribs, a lip, hand holes."""
    k.push(p, (0, 0, rz)); w, l, h = d; k.box((0, 0, .012), (w - .02, l - .02, .02), m, .004)
    for s in (-1, 1):
        k.box((0, s * (l / 2 - .008), h * .30), (w - .01, .012, h * .56), m, .003); k.box((s * (w / 2 - .008), 0, h * .30), (.012, l - .01, h * .56), m, .003); k.box((0, s * (l / 2 - .004), h - .02), (w + .012, .028, .034), m, .006); k.box((s * (w / 2 - .004), 0, h - .02), (.028, l + .012, .034), m, .006)
        for i in range(7): k.box((-w / 2 + (i + .5) * w / 7, s * (l / 2 - .004), h * .5), (.016, .020, h * .96), m, .003)
        for i in range(5): k.box((s * (w / 2 - .004), -l / 2 + (i + .5) * l / 5, h * .5), (.020, .016, h * .96), m, .003)
    k.pop()
def heap(k, p, w, l, m, r, n, sc=(1, 1, 1), bump=.05, h=2, sub=2, fr=2.):
    """Fruit or veg piled in a tray."""
    i = 0
    for lay in range(h):
        s = r * 1.86; nx = max(1, int((w - lay * s) / s)); ny = max(1, int((l - lay * s) / s))
        for a in range(nx):
            for b in range(ny):
                i += 1
                if i > n: return
                k.ball((p[0] + (a - (nx - 1) / 2) * s + rr(-1, 1) * r * .13, p[1] + (b - (ny - 1) / 2) * s + rr(-1, 1) * r * .13, p[2] + r * .9 + lay * r * 1.45), r * rr(.9, 1.06), m if isinstance(m, str) else R.choice(m), sc, sub, bump, fr, (rr(0, 6), rr(0, 6), rr(0, 6)))
def fish(k, p, L=.36, rz=0, m="fish", fat=1.0):
    n = 14; bm = bmesh.new(); ul = bm.loops.layers.uv.new("UVMap"); rings = []
    for i in range(n + 1):
        t = i / n; w = (math.sin(min(t * 1.25, 1) ** .62 * math.pi) * .5 + .055 * t) if t < .8 else .055 * (1 - (t - .8) * 1.0); w = max(w, .018 if i else .008); rings.append([bm.verts.new((L * (t - .5), math.cos(a / 12 * math.tau) * L * .135 * w * 2 * fat, math.sin(a / 12 * math.tau) * L * .055 * w * 2)) for a in range(12)])
    for i in range(n):
        for a in range(12):
            q = (a + 1) % 12; f = bm.faces.new([rings[i][a], rings[i + 1][a], rings[i + 1][q], rings[i][q]])
            for l_, (x, y) in zip(f.loops, [(i, a), (i + 1, a), (i + 1, a + 1), (i, a + 1)]): l_[ul].uv = (x / n * .5, y / 12)
    bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1])
    def fin(pts):
        v = [bm.verts.new((x * L, y * L, .002)) for x, y in pts]; f = bm.faces.new(v)
        for l_, (x, y) in zip(f.loops, pts): l_[ul].uv = (x, .27)
        g = bm.faces.new(v[::-1]) if False else None
    k.push((p[0], p[1], p[2] + L * .05), (rr(-.12, .12), 0, rz)); k.done(bm, m, "own")
    k.box((.5 * L, .045 * L, 0), (.13 * L, .012, .004), "fin", .001, (0, 0, .55)); k.box((.5 * L, -.045 * L, 0), (.13 * L, .012, .004), "fin", .001, (0, 0, -.55)); k.box((.48 * L, 0, 0), (.09 * L, .06 * L, .004), "fin", .001); k.box((-.05 * L, .15 * L * fat, 0), (.22 * L, .05 * L, .004), "fin", .001, (0, 0, -.12)); k.ball((-.42 * L, .02 * L, .026 * L), .013 * L, "eye", (1, 1, .6), 2); k.pop()
def lamp(k, p, e=2.0, r=5.5, shadow=False, m="shade", wire=.5):
    """An enamel pendant with a bare bulb: p is the bulb."""
    k.tube([(p[0], p[1], p[2] + .1), (p[0], p[1], p[2] + .1 + wire)], .005, "rubber", 6); k.lathe((p[0], p[1], p[2] - .03), [(.165, 0), (.172, .004), (.14, .05), (.05, .11), (.032, .125), (.03, .19), (0, .2)], m, 26); k.lathe((p[0], p[1], p[2] - .03), [(.162, .002), (.134, .05), (.045, .106), (0, .108)], "shade_in", 26); k.ball((p[0], p[1], p[2] - .005), .034, "bulb", (1, 1, 1.25), 2)
    return p
def stool(k, p, h=.62, m="paint_red"):
    k.lathe((p[0], p[1], p[2] + h - .05), [(0, 0), (.15, 0), (.165, .012), (.168, .035), (.15, .05), (.0, .054)], "vinyl_red" if m == "paint_red" else "vinyl_teal", 24); k.lathe((p[0], p[1], p[2] + h - .062), [(.13, 0), (.158, 0), (.158, .016), (.13, .016)], "steel", 24)
    for i in range(4):
        a = i / 4 * math.tau + .78; c, s = math.cos(a), math.sin(a); k.tube([(p[0] + c * .10, p[1] + s * .10, p[2] + h - .055), (p[0] + c * .19, p[1] + s * .19, p[2])], .012, "steel_dark", 8)
    k.tube([(p[0] + math.cos(i / 20 * math.tau) * .165, p[1] + math.sin(i / 20 * math.tau) * .165, p[2] + .2) for i in range(21)], .008, "steel_dark", 6)
def lantern_mesh(name, skin, r=.2, h=.44, ribs=11):
    k = Kit(); pr = []
    q4 = 4 if r > .3 else 2
    for i in range(ribs * q4 + 1):
        t = i / (ribs * q4); y = t * 2 - 1; prof = (1 - abs(y) ** 3.2 * .48); pr.append((r * prof * (1 - .028 * abs(math.sin(t * ribs * math.pi)) ** 1.0 + .014), h * (.5 - t)))
    k.lathe((0, 0, 0), pr[::-1], skin, 32 if r > .3 else 22, uvm=True)
    for i in range(ribs + 1 if r > .3 else 0): t = i / ribs; y = t * 2 - 1; q = r * (1 - abs(y) ** 3.2 * .48) * 1.016; k.tube([(math.cos(a / 24 * math.tau) * q, math.sin(a / 24 * math.tau) * q, h * (.5 - t)) for a in range(25)], .0022, "rubber", 4)
    for s in (1, -1): k.lathe((0, 0, s * h * .5 - (.0 if s > 0 else .035)), [(0, 0), (r * .52, 0), (r * .54, .006), (r * .54, .03), (r * .5, .036), (0, .036)], "lacquer", 24)
    k.tube([(0, 0, h * .5 + .03), (0, 0, h * .5 + .14)], .004, "rubber", 6); k.tube([(0, 0, -h * .5 - .03), (0, 0, -h * .5 - .10)], .003, "tassel", 6); k.lathe((0, 0, -h * .5 - .28), [(.004, 0), (.022, .0), (.018, .1), (.012, .16), (.016, .175), (.006, .19)], "tassel", 10); return k
def sag(a, b, d, n=14): a, b = V(a), V(b); return [a.lerp(b, i / n) - V((0, 0, d * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]

# --- stalls: local frame, the front faces -y at y = 0, x along the lane, depth into +y ------------------
def frame(k, W, dp, cloth, H=2.55, wood=True, drop=.32, back="corrugated", sides=True):
    pm = "timber" if wood else "paint_dark"; q = .085 if wood else .05
    for sx in (-1, 1):
        for y, h in ((.06, H - drop + .02), (dp - .06, H)): k.box((sx * (W / 2 - .05), y, h / 2), (q, q, h), pm, .01, grain="z"); k.box((sx * (W / 2 - .05), y, .03), (q + .05, q + .05, .06), "concrete", .01)
        k.box((sx * (W / 2 - .05), dp / 2, H - drop / 2 - .08), (q * .8, dp + .5, q * .8), pm, .008, (-math.atan2(-drop, dp - .12), 0, 0), grain="y")
        k.tube([(sx * (W / 2 - .05), .10, H - drop - .55), (sx * (W / 2 - .05), -.55, H - drop - .20)], .016, "steel_dark")
    for y, h in ((.06, H - drop - .05), (dp - .06, H - .05)): k.box((0, y, h), (W, q * .9, q), pm, .008, grain="x")
    k.box((0, .02, H - drop - .32), (W - .1, .05, .06), pm, .006, grain="x")
    z0 = H - drop + .02; slope = drop / (dp - .1); ov = .78; bays = 4; sd = rr(0, 9)
    def top(u, v):
        x = (u - .5) * (W + .16); y = -ov + v * (dp + ov + .1); b = abs(math.sin(u * bays * math.pi)); return V((x, y, z0 + (y - .06) * slope + .05 - .055 * b * (.35 + .65 * math.sin(v * math.pi)) + .012 * noise.noise(V((x * 3, y * 3, sd)))))
    k.sheet(top, 40, 22, cloth, (W / 2, (dp + ov) / 2), .006)
    e = top; sc = round(W / .26)
    def val(u, v):
        a = e(u, 0); s = .20 + .055 * abs(math.sin(u * sc * math.pi)); return V((a.x, a.y - .012 * v - .02 * v * math.sin(u * 23 + sd), a.z - v * s))
    k.sheet(val, sc * 6, 5, cloth, (W / 2, .12), .005)
    k.tube([(-W / 2 - .06, -ov + .01, top(.0, 0).z - .012), (W / 2 + .06, -ov + .01, top(1, 0).z - .012)], .014, "steel_dark")
    if back: k.box((0, dp + .0, H * .46), (W - .04, .03, H * .92), back, .002, off=(rr(0, 2), rr(0, 2)))
    if sides:
        for sx in (-1, 1): k.box((sx * (W / 2 - .03), dp * .62, .95), (.028, dp * .7, 1.9), R.choice(["planks", "planks_green"]), .003, grain="z")
    return H - drop - .3
def counter(k, W, d=.62, h=.92, front="planks", top="steel", y=0.0, foot=True):
    n = int(W / .165); 
    for i in range(n): k.box((-W / 2 + .06 + (i + .5) * (W - .12) / n, y + .03, h / 2 + .03), ((W - .12) / n - .004, .026, h - .12), front, .004, grain="z", rot=(rr(-.006, .006), 0, rr(-.004, .004)))
    k.box((0, y + d / 2, h - .02), (W, d + .06, .05), top, .012, grain="x"); k.box((0, y + .02, .09), (W - .06, .05, .12), "timber", .006, grain="x"); k.box((0, y + d / 2, h * .5), (W - .1, d - .1, h - .12), "dark", .002)
    if foot: k.tube([(-W / 2 + .1, y - .16, .2), (W / 2 - .1, y - .16, .2)], .018, "steel_dark"); [k.tube([(x, y - .16, .2), (x, y + .03, .2)], .012, "steel_dark") for x in (-W / 2 + .2, 0, W / 2 - .2)]
def signboard(k, W, z, m, y=-.80, h=.5, lit=True):
    [k.box((sx * W * .36, y + .22, z - h / 2 - .16), (.035, .035, .55), "steel_dark", .004, (.5, 0, 0)) for sx in (-1, 1)]; k.box((0, y + .05, z), (W, .11, h), "paint_dark", .012); k.quad((0, y - .008, z), W - .05, h - .05, m)
def noren(k, W, z, m, y=.0, h=.46, n=4):
    k.tube([(-W / 2, y, z + .02), (W / 2, y, z + .02)], .013, "timber")
    for i in range(n):
        sd = rr(0, 20); a = i / n
        def f(u, v, i=i, sd=sd): x = -W / 2 + (i + .02 + u * .96) * W / n; q = 1 - v; return V((x, y + .03 * q * math.sin(u * 7 + sd) + .02 * q * noise.noise(V((u * 2, v * 2, sd))), z - q * h))
        k.sheet(f, 14, 8, m, (1 / n, 1), .003, (a, 0))
def shelf(k, W, y, z, d=.26, m="planks"):
    k.box((0, y, z), (W, d, .028), m, .004, grain="x"); [k.tube([(x, y + d / 2, z - .16), (x, y - d / 2 + .03, z - .014)], .008, "steel_dark", 6) for x in (-W / 2 + .15, W / 2 - .15)]
GL = ["glass_green", "glass_brown", "glass_amber"]

def st_noodle(W, dp):
    k = Kit(); L = []; z = frame(k, W, dp, "canvas_red", back="tile"); counter(k, W - .2, .46, 1.02, "planks_red", "planks"); noren(k, W - .5, z + .26, "noren_1", -.10)
    k.box((0, dp - .42, .43), (W - .5, .62, .86), "steel", .01)
    for i, x in enumerate((-W * .3, -W * .06, W * .2)):
        k.lathe((x, dp - .42, .86), [(.10, 0), (.13, .02), (.13, .05), (.10, .05)], "iron", 18); pot(k, (x, dp - .42, .91), .19 if i != 1 else .23, .30 if i != 1 else .36, lid=(i == 2)); L.append(("steam", (x, dp - .42, 1.3), .8 if i < 2 else .3))
    for x in (-W * .32, -W * .12, W * .13, W * .3):
        bowl(k, (x, .20, 1.045), R.choice(["ceramic", "ceramic_blue"]), .092, "noodles"); k.box((x + .02, .19, 1.128), (.24, .006, .006), "chop", .001, (0, 0, .4)); k.box((x + .035, .205, 1.128), (.24, .006, .006), "chop", .001, (0, 0, .47))
    for x in (-W * .02, W * .4): k.lathe((x, .33, 1.045), [(0, 0), (.036, 0), (.04, .10), (.034, .10), (.03, .02)], "lacquer", 16); [k.box((x + rr(-.015, .015), .33 + rr(-.015, .015), 1.14), (.006, .006, .2), "chop", .001, (rr(-.1, .1), rr(-.1, .1), 0)) for _ in range(9)]
    for x in (-W * .22, W * .06, W * .22): bottle(k, (x, .36, 1.045), "glass_brown", .17, .026)
    shelf(k, W - .5, dp - .16, 1.72); [([bowl(k, (-W * .36 + i * .24, dp - .16, 1.735 + j * .026), "ceramic" if i % 2 else "ceramic_blue") for j in range(R.randint(3, 7))]) for i in range(5)]; [bottle(k, (W * .14 + i * .085, dp - .16, 1.735), R.choice(GL), rr(.24, .32)) for i in range(10)]
    for i in range(4): k.quad((-W * .34 + i * .36, dp - .03, 1.42), .26, .38, f"menu_{i}")
    k.tube([(-W * .4, dp - .34, 1.62), (W * .4, dp - .34, 1.62)], .008, "steel"); [(k.tube([(x, dp - .34, 1.62), (x, dp - .34, 1.36)], .006, "steel"), k.ball((x, dp - .34, 1.33), .05, "steel", (1, 1, .6), 2)) for x in (-W * .16, -W * .10, W * .3, W * .36)]
    for j, x in enumerate((-W * .3, -W * .1, W * .1, W * .3)):
        q = (x + rr(-.05, .05), -.36 + rr(-.05, .03)); stool(k, (*q, 0)); L.append(("seat", (*q, .62), (x if j in (0, 3) else x * 1.2, .20, 1.12)))
    L += [("lamp", lamp(k, (-W * .26, .62, z + .0), wire=.45), 2.6, 5., True), ("lamp", lamp(k, (W * .22, .62, z + .02), wire=.45), 2.6, 5., False), ("cook", (0, dp - .5, 1.2))]
    signboard(k, W * .72, 2.86, "sign_0", -.62); L.append(("sign", (0, -.95, 2.8), RED)); L.append(("vend", (-W * .06, .98), [((-W * .06, 1.62, 1.36), .10, .08, .02, .55, 1), ((-W * .02, .36, 1.07), .20, .07, .0, .5, -1)])); return k, L
def st_fish(W, dp):
    k = Kit(); L = []; z = frame(k, W, dp, "canvas_teal", back="tile"); 
    k.box((0, .55, .30), (W - .3, .9, .60), "tile", .01)
    def bed(u, v): x = (u - .5) * (W - .34); y = .08 + v * .96; return V((x, y, .66 + v * .26 + .022 * noise.noise(V((x * 14, y * 14, 1))) + .02 * noise.noise(V((x * 31, y * 31, 4)))))
    k.sheet(bed, 90, 30, "ice", (W, 1), 0)
    for s in (-1, 1): k.box((s * (W / 2 - .15), .56, .74), (.03, 1.02, .30), "steel", .006, (.0, 0, 0))
    k.box((0, .06, .66), (W - .28, .03, .13), "steel", .006); y0 = .2
    for r_ in range(3):
        n = [7, 6, 8][r_]
        for i in range(n):
            x = -W * .42 + (i + .5) * W * .84 / n; y = .24 + r_ * .29; L_ = [.36, .42, .30][r_] * rr(.92, 1.08); fish(k, (x, y, bed(x / (W - .34) + .5, (y - .08) / .96).z + .016), L_, rr(-.14, .14) + [.75, .12, -.7][r_], ["fish", "fish_red", "fish"][r_], 1.1)
    for i in range(5): x = -W * .4 + i * W * .2; k.quad((x, .045, .83), .13, .10, "tag", (-.2, 0, 0))
    k.box((W * .30, dp - .5, .45), (.7, .5, .9), "steel", .01); k.box((W * .30, dp - .52, .925), (.5, .34, .04), "planks", .01); k.box((W * .36, dp - .55, .95), (.28, .05, .003), "steel", .001, (0, 0, .5)); fish(k, (W * .26, dp - .5, .945), .4, .3)
    k.tube([(-W * .22, .5, z + .1), (-W * .22, .5, z - .16)], .006, "steel"); k.cyl((-W * .22, .45, z - .28), .12, .09, "paint_dark", 28, (math.pi / 2, 0, 0)); k.lathe((-W * .22, .355, z - .28), [(0, 0), (.105, 0)], "dial", 28, (math.pi / 2, 0, 0)); [k.tube([(-W * .22, .42, z - .4), (-W * .22 + .15 * math.cos(a), .42 + .15 * math.sin(a), z - .66)], .003, "steel", 5) for a in (0, 2.1, 4.2)]; k.lathe((-W * .22, .42, z - .68), [(0, 0), (.13, .008), (.17, .03), (.165, .034), (.12, .014), (0, .008)], "steel", 26)
    for i, (x, y) in enumerate(((-W * .36, dp - .35), (-W * .36, dp - .35), (-W * .2, dp - .32))): bin_(k, (x, y, .25 * (i % 2)), m=["plastic_blue", "plastic_white", "plastic_blue"][i], rz=rr(-.08, .08))
    for x in (-W * .34, W * .38): bin_(k, (x, -.22, 0), (.40, .32, .24), "plastic_white", rr(-.1, .1)); k.ball((x, -.22, .20), .17, "ice", (1, .8, .3), 3, .15, 5)
    L += [("lamp", lamp(k, (-W * .05, .45, z), wire=.42, m="shade_green"), 3.0, 5., True), ("lamp", lamp(k, (W * .33, .5, z + .02), wire=.42, m="shade_green"), 2.6, 4.5, False)]
    signboard(k, W * .66, 2.86, "sign_4", -.62); L.append(("sign", (0, -.95, 2.8), COLD)); L.append(("vend", (-W * .02, 1.30), [((-W * .02, .86, .99), .28, .06, .05, .22, -1)])); return k, L
def st_fruit(W, dp):
    k = Kit(); L = []; z = frame(k, W, dp, "canvas_tan", back="planks_green")
    kinds = [("f_orange", .043, (1, 1, .93), .03), ("f_red", .040, (1, 1, .95), .05), ("f_green", .052, (1, 1, .9), .06), ("f_melon", .10, (1, 1, .95), .02), ("f_purple", .034, (1, 1, 2.6), .06), ("f_yellow", .045, (1, 1, 1.25), .06), ("f_leaf", .085, (1, 1, .85), .30), ("f_pink", .055, (1, 1, 1.3), .25)]
    c = 0
    for row, (y, zz) in enumerate(((.18, .52), (.62, .78), (1.04, 1.04))):
        k.box((0, y, zz - .16 - .0), (W - .2, .44, .03), "planks", .004, (.22, 0, 0), grain="x")
        for x in (-W / 2 + .14, 0, W / 2 - .14): k.box((x, y + .02, (zz - .16) / 2), (.05, .05, zz - .16), "timber", .004, grain="z")
        n = 5
        for i in range(n):
            x = -W / 2 + .12 + (i + .5) * (W - .24) / n; m, r, sc, b = kinds[c % 8]; c += 1 if i % 5 else 3; w = (W - .24) / n - .03
            k.push((x, y, zz - .13), (.22, 0, 0)); crate(k, (0, 0, 0), (w, .40, .13), "planks"); heap(k, (0, 0, .03), w - .06, .34, m, r, 60, sc, b, 2 if r < .07 else 1, 2, 5. if m == "f_leaf" else 2.); k.quad((0, -.215, .10), .15, .10, "tag"); k.pop()
    for x in (-W * .3, W * .32): crate(k, (x, -.30, 0), (.46, .34, .26), "planks", rr(-.15, .15)); heap(k, (x, -.30, .14), .38, .26, R.choice(["f_leaf", "f_melon"]), .085, 12, bump=.2, h=1, fr=5)
    for i in range(3): crate(k, (W * .3, dp - .3, i * .28), (.52, .36, .26), "planks", rr(-.1, .1))
    for i in range(7): x = -W * .36 + i * W * .12; k.tube([(x, .25, z + .02), (x, .25, z - .12)], .003, "rubber", 5); [k.ball((x + rr(-.03, .03), .25 + rr(-.03, .03), z - .16 - j * .035), .024, ["f_white", "f_red"][i % 2], (1, 1, 1), 2) for j in range(8)]
    L += [("lamp", lamp(k, (-W * .24, .30, z - .08), wire=.5), 2.4, 4.5, True), ("lamp", lamp(k, (W * .24, .30, z - .05), wire=.5), 2.4, 4.5, False)]
    signboard(k, W * .6, 2.84, "sign_3", -.62, .44); L.append(("sign", (0, -.95, 2.8), WARM)); L.append(("vend", (W * .5 + .16, .10), [])); return k, L
def st_grill(W, dp):
    k = Kit(); L = []; z = frame(k, W, dp, "canvas_red", back="corrugated", wood=False); counter(k, W - .2, .5, .94, "planks", "steel", foot=False)
    k.box((-W * .08, .26, 1.02), (W * .62, .26, .13), "iron", .008); k.box((-W * .08, .26, 1.075), (W * .59, .19, .03), "coal", .002)
    for s in (-1, 1): k.box((-W * .08, .26 + s * .12, 1.10), (W * .62, .018, .02), "iron", .003)
    n = int(W * .58 / .062)
    for i in range(n):
        x = -W * .08 - W * .29 + i * .062 + rr(-.006, .006); k.tube([(x, .06, 1.125), (x + rr(-.01, .01), .40, 1.12)], .0022, "chop", 5); [k.ball((x, .19 + j * .044, 1.128), .023, R.choice(["meat_a", "meat_b", "meat_a", "f_green"]), (1, 1, .8), 2, .3, 3, (rr(0, 6), rr(0, 6), 0)) for j in range(4)]
    L.append(("steam", (-W * .2, .26, 1.16), .7)); L.append(("steam", (W * .06, .26, 1.16), .7)); L.append(("coal", (-W * .08, .20, 1.32)))
    k.box((W * .36, .26, .985), (.4, .34, .02), "steel", .006); [k.ball((W * .36 + rr(-.13, .13), .26 + rr(-.1, .1), 1.01), .026, R.choice(["meat_a", "meat_b"]), (1, 1, .8), 2, .3) for _ in range(14)]
    k.sheet(lambda u, v: V(((u - .5) * W * (.74 - .3 * v) - W * .08, .02 + v * .3 + .0, 1.95 + v * .3)), 8, 4, "steel", (2, .6), .01); k.cyl((-W * .08, .5, 2.2), .11, 1.6, "steel", 18)
    k.box((0, dp - .4, .42), (W - .4, .5, .84), "steel", .01); [bin_(k, (x, dp - .4, .86), (.36, .28, .18), m) for x, m in ((-W * .3, "plastic_white"), (-W * .1, "plastic_red"), (W * .12, "plastic_white"))]
    for i in range(6): bottle(k, (W * .28 + (i % 3) * .08, dp - .46 + (i // 3) * .09, .85), R.choice(GL))
    k.lathe((-W * .44, -.05, 0), [(0, 0), (.13, 0), (.14, .02), (.14, .42), (.11, .50), (.05, .53), (.05, .6), (0, .6)], "paint_teal", 22); k.tube(sag((-W * .44, -.05, .58), (-W * .3, .2, .9), .12), .008, "rubber")
    noren(k, W * .4, z + .27, "noren_2", -.10, .3, 3)
    L += [("lamp", lamp(k, (W * .30, .40, z - .02), wire=.45), 2.4, 4.6, True)]; signboard(k, W * .62, 2.86, "sign_1", -.62); L.append(("sign", (0, -.95, 2.8), BULB)); L.append(("vend", (-W * .10, .86), [((-W * .10, .36, 1.18), .34, .04, .04, .28, -1)])); return k, L
def st_parts(W, dp):
    k = Kit(); L = []; z = frame(k, W, dp, "canvas_teal", back="planks", wood=False); counter(k, W - .2, .7, .86, "planks_green", "planks", foot=False)
    def crt(p, s=.34, rz=0, scr="crt_a"):
        k.push(p, (0, 0, rz)); k.box((0, .10, s * .42), (s, s * .55, s * .84), R.choice(["plastic_grey", "plastic_dark"]), .022, seg=3); k.box((0, .10 + s * .38, s * .42), (s * .66, s * .4, s * .6), "plastic_dark", .03, seg=3); k.sheet(lambda u, v: V(((u - .5) * s * .72, .10 - s * .278 - .014 * (1 - (2 * u - 1) ** 2) * (1 - (2 * v - 1) ** 2), s * .46 + (v - .5) * s * .54)), 8, 8, scr, thick=0); [k.cyl((s * (.28 + .1 * i), .10 - s * .27, s * .09), .012, .014, "steel", 12, (math.pi / 2, 0, 0)) for i in range(2)]; k.pop()
    for p, s, rz, m in (((-W * .34, .44, .885), .36, .25, "crt_a"), ((-W * .13, .48, .885), .28, -.2, "crt_b"), ((-W * .34, .46, 1.19), .26, -.1, "crt_c"), ((W * .36, .46, .885), .32, -.3, "crt_b")): crt(p, s, rz, m)
    for i in range(5): crt((-W * .40 + i * .30, dp - .34, 1.965 - .62), .26, rr(-.15, .15), ["crt_b", "crt_c", "crt_a", "crt_c", "crt_b"][i]) if i in (3, 4) else k.box((-W * .40 + i * .32, dp - .30, 1.38), (.28, .3, .18 + .05 * i), ["plastic_grey", "plastic_dark", "steel"][i], .012)
    shelf(k, W - .4, dp - .28, 1.27, .4)
    for i in range(7): x = W * rr(-.42, .42); k.box((x, .09 + rr(0, .05), .90), (rr(.08, .16), rr(.06, .10), rr(.03, .06)), R.choice(["plastic_grey", "plastic_dark", "steel", "plastic_red"]), .006, (0, 0, rr(0, 3)))
    k.tube([(W * .16, .62, .885), (W * .16, .62, 1.12), (W * .13, .44, 1.32), (W * .10, .30, 1.27)], .010, "paint_teal"); k.lathe((W * .10, .29, 1.20), [(.075, 0), (.06, .05), (.02, .08), (0, .08)], "paint_teal", 20); k.ball((W * .10, .29, 1.225), .022, "bulb", (1, 1, 1), 2)
    for i in range(16): x, y = W * rr(-.05, .28), rr(.08, .56); k.box((x, y, .895), (rr(.05, .14), rr(.04, .1), .008), "pcb", .001, (0, 0, rr(0, 3))); [k.box((x + rr(-.04, .04), y + rr(-.03, .03), .905), (rr(.008, .03), rr(.008, .03), rr(.006, .02)), R.choice(["plastic_dark", "steel", "steel"]), .001) for _ in range(5)]
    for i in range(6): r = rr(.07, .11); p = (-W * .4 + i * W * .155, dp - .06, rr(1.35, 1.8)); [k.tube([(p[0] + math.cos(a / 18 * math.tau) * (r + j * .006), p[1] - .02 - j * .012, p[2] + math.sin(a / 18 * math.tau) * (r + j * .006)) for a in range(19)], .006, ["cable_red", "rubber", "cable_yel"][i % 3], 5) for j in range(4)]
    shelf(k, W - .4, dp - .17, 1.95); [k.box((-W * .4 + i * W * .115 + rr(-.02, .02), dp - .18, 1.965 + .06 + .03 * (i % 2)), (W * .09, .2, .12 + .06 * (i % 2)), R.choice(["cardboard", "plastic_grey", "plastic_red", "cardboard"]), .006, (0, 0, rr(-.1, .1))) for i in range(8)]
    for i in range(5): x = -W * .3 + i * W * .15; k.tube([(x, .1, z + .05), (x, .1, z - .06)], .002, "rubber", 4); k.box((x, .1, z - .15), (.07, .014, .16), "blister_" + "ab"[i % 2], .004, (0, 0, rr(-.4, .4)))
    k.lathe((W * .06, dp - .1, 1.25), [(.17, 0), (.18, .01), (.18, .05), (.17, .06)], "steel_dark", 28, (math.pi / 2, 0, 0)); [k.box((W * .06 + math.cos(a) * .08, dp - .13, 1.25 + math.sin(a) * .08), (.15, .006, .06), "plastic_dark", .004, (.4, -a, 0)) for a in (0, 2.09, 4.18)]
    for i, x in enumerate((-W * .36, W * .3)): bin_(k, (x, -.24, 0), (.46, .34, .24), ["plastic_red", "plastic_blue"][i], rr(-.1, .1)); [k.box((x + rr(-.15, .15), -.24 + rr(-.1, .1), .2 + rr(0, .05)), (rr(.05, .16), rr(.04, .12), rr(.03, .07)), R.choice(["plastic_dark", "plastic_grey", "steel", "pcb"]), .005, (rr(-.5, .5), rr(-.5, .5), rr(0, 3))) for _ in range(12)]
    k.tube([(-W * .42, .16, z - .16), (W * .42, .16, z - .16)], .014, "tube_cold", 10); L += [("lamp", (0, .1, z - .24), 1.9, 4.6, True, COLD), ("tube", (0, .55, z - .5)), ("crt", (-W * .28, .1, 1.1))]
    signboard(k, W * .62, 2.84, "sign_2", -.62, .46); L.append(("sign", (0, -.95, 2.78), TEAL)); L.append(("vend", (W * .10, 1.12), [((W * .10, .42, .95), .05, .05, .02, .9, -1)])); return k, L
def st_tea(W, dp):
    k = Kit(); L = []; z = frame(k, W, dp, "canvas_tan", back="planks_red"); counter(k, W - .2, .56, .96, "planks_green", "planks", foot=False)
    F = ["tea_a", "tea_b", "tea_c", "tea_d", "f_orange", "tea_e"]
    for lv, zz in enumerate((1.22, 1.55, 1.88)): shelf(k, W - .3, dp - .17, zz); [jar(k, (-W * .42 + i * .215, dp - .17, zz + .014), .075 + .012 * ((i + lv) % 2), .2 + .04 * ((i * 3 + lv) % 2), F[(i * 5 + lv * 2) % 6]) for i in range(int((W - .4) / .215))]
    for i in range(4): x = -W * .36 + i * .30; k.lathe((x, .22, .985), [(0, .01), (.10, .01), (.125, .07), (.13, .07), (.105, 0), (0, 0)], "wicker", 22); k.lathe((x, .22, .985), [(0, .115), (.05, .095), (.11, .055)], F[i], 18, wob=.03)
    k.box((W * .22, .28, .995), (.46, .32, .02), "lacquer", .008); k.lathe((W * .20, .28, 1.005), [(0, 0), (.05, 0), (.075, .03), (.078, .06), (.05, .095), (.03, .1), (.03, .106), (.012, .112), (.014, .126), (0, .13)], "iron", 24); k.tube([(W * .20 + .07, .28, 1.05), (W * .20 + .11, .28, 1.075), (W * .20 + .125, .28, 1.10)], .010, "iron"); k.tube([(W * .20 - .05, .28, 1.09), (W * .20 - .03, .28, 1.17), (W * .20 + .03, .28, 1.17), (W * .20 + .05, .28, 1.09)], .006, "iron"); [k.lathe((W * .22 + .13 + (i % 2) * .07, .20 + (i // 2) * .10, 1.005), [(0, 0), (.018, 0), (.03, .04), (.027, .04), (.016, .006), (0, .006)], "ceramic", 16) for i in range(4)]; L.append(("steam", (W * .20 + .12, .28, 1.12), .25))
    k.lathe((W * .40, .30, .985), [(0, 0), (.09, 0), (.09, .02), (.02, .03), (.015, .2), (0, .2)], "brass", 20); k.box((W * .40, .30, 1.19), (.34, .012, .012), "brass", .002); [k.lathe((W * .40 + s * .16, .30, 1.05), [(0, 0), (.06, .012), (.058, .014), (0, .004)], "brass", 18) for s in (-1, 1)]; [k.tube([(W * .40 + s * .16, .30, 1.19), (W * .40 + s * .16 + q, .30, 1.06)], .0015, "brass", 4) for s in (-1, 1) for q in (-.05, .05)]
    for i, x in enumerate((-W * .34, -W * .12, W * .30)):   # sacks, rolled at the neck
        k.lathe((x, -.28, 0), [(0, 0), (.15, 0), (.20, .06), (.21, .2), (.19, .34), (.205, .37), (.215, .345), (.205, .325)], "sack", 24, wob=.02); k.lathe((x, -.28, .34), [(0, .07), (.09, .045), (.19, 0)], F[(i * 2 + 1) % 6], 20, wob=.02)
    for i in range(6): x = -W * .38 + i * W * .15; k.tube([(x, .2, z + .03), (x, .2, z - .05)], .003, "rubber", 4); k.ball((x, .2, z - .16), .05, ["herb_a", "herb_b"][i % 2], (.8, .8, 2.0), 3, .5, 4)
    L += [("lamp", lamp(k, (-W * .2, .45, z - .02), wire=.45), 2.6, 4.8, True), ("lamp", lamp(k, (W * .28, .45, z), wire=.45), 2.2, 4.5, False)]
    signboard(k, W * .64, 2.86, "sign_3", -.62, .46); L.append(("sign", (0, -.95, 2.8), BULB)); L.append(("vend", (-W * .05, .95), [((-W * .08, .30, 1.10), .12, .06, .05, .4, -1), ((W * .02, 1.70, 1.35), .16, .03, .06, .25, 1)])); return k, L

# --- the lane -----------------------------------------------------------------------------------------
R2 = random.Random(3); HW = 2.75; LEN = 39.0; SW = 3.5; DP = 2.05
left = [st_noodle, st_fish, st_parts, st_fruit, st_grill, st_tea, st_noodle, st_parts, st_fish]; right = [st_fruit, st_grill, st_tea, st_noodle, st_parts, st_fish, st_fruit, st_tea, st_grill]
for side, row in ((-1, left), (1, right)):
    for i, fn in enumerate(row):
        W = SW + rr(-.12, .12); y = 2.6 + i * 4.02 + rr(-.08, .08); k, L = fn(W, DP); rz = math.pi / 2 if side < 0 else -math.pi / 2; x = side * (HW + rr(-.05, .08)); k.obj(f"stall_{'LR'[side > 0]}{i}", (x, y, 0), rz)
        T = M.Translation((x, y, 0)) @ M.Rotation(rz, 4, "Z"); near = i < 6
        for e in L:
            if e[0] in ("vend", "seat"): continue
            p = T @ V(e[1])
            if e[0] == "steam": D["steam"].append({"p": gd(p), "s": e[2]})
            elif e[0] == "lamp": light(p - V((0, 0, .04)), e[5] if len(e) > 5 else BULB, e[2] * 1.5, e[3], "spot", shadow=near, to=p - V((0, 0, 2)), ang=74, size=.05); light(p - V((0, 0, .25)), e[5] if len(e) > 5 else BULB, .8, 3.0, "leak")
            elif e[0] == "sign" and near: light(p, e[2], .8, 3.4)
            elif e[0] == "tube": light(p, COLD, .7, 3.2, "leak")
            elif e[0] == "coal": light(p, [1, .32, .08], 1.0, 2.2)
            elif e[0] == "cook": light(p, [1, .5, .2], .5, 2.0)
            elif e[0] == "crt" and near: light(p, [.45, .8, 1], .45, 2.2)
        ax, dpv = T.to_3x3() @ V((1, 0, 0)), T.to_3x3() @ V((0, 1, 0)); nm = fn.__name__[3:]
        for e in L:
            if e[0] == "vend" and i < 7:
                q = T @ V((*e[1], 0)); D["people"].append({"p": gd(q), "f": face(-dpv.x, -dpv.y), "a": "vend", "kind": nm, "tasks": [{"c": gd(T @ V(c)), "u": gd(ax * ru), "v": gd(dpv * rv), "l": l, "w": w, "f": face(dpv.x * to, dpv.y * to)} for c, ru, rv, l, w, to in e[2]]})
            if e[0] == "seat" and i < 7 and R2.random() < .6: q = T @ V(e[1]); D["people"].append({"p": gd((q.x, q.y, 0)), "f": face(dpv.x, dpv.y), "a": "sit", "seat": q.z, "bowl": gd(T @ V(e[2]))})
        c = gd(T @ V((0, .4, 1.2)))
        if nm == "grill": D["sounds"].append({"p": c, "n": "sizzle", "db": -7, "r": 11})
        if nm == "noodle": D["sounds"].append({"p": gd(T @ V((0, 1.5, 1.2))), "n": "simmer", "db": -8, "r": 8})
        if nm == "parts": D["sounds"] += [{"p": c, "n": "hum", "db": -20, "r": 5}] + ([{"p": c, "n": "radio", "db": -15, "r": 9}] if i == 2 else [])
        D["boxes"].append({"p": gd((x + side * (DP / 2 - .05), y, 1.2)), "d": [DP + .1, 2.4, W]})
# ground
def flat(x0, x1, y0, y1, z, m, step=2.0, name="ground"):
    k = Kit(); nx = max(1, round((x1 - x0) / step)); ny = max(1, round((y1 - y0) / step)); k.sheet(lambda u, v: V((x0 + u * (x1 - x0), y0 + v * (y1 - y0), z)), nx, ny, m, (x1 - x0, y1 - y0), 0, (x0, y0)); return k.obj(name)
flat(-14, 14, -1.6, 46, 0, "paving"); flat(-34, 34, -14, -1.9, -.14, "asphalt", name="street"); flat(-34, -14, -1.6, 46, 0, "concrete", name="lot_l"); flat(14, 34, -1.6, 46, 0, "concrete", name="lot_r")
k = Kit(); [k.box((-33 + i * 1.5, -1.74, -.06), (1.485, .30, .20), "concrete", .02) for i in range(45)]; k.obj("kerb")
k = Kit()   # two slot drains down the lane, with grates
for s in (-1, 1):
    k.box((s * 1.98, 20, -.02), (.24, 39, .05), "dark", 0)
    for i in range(39):
        y = .8 + i; [k.box((s * 1.98 + q * .118, y, .003), (.02, .985, .02), "iron", .003) for q in (-1, 1)]
        for j in range(20): k.box((s * 1.98, y - .47 + j * .049, .003), (.22, .016, .016), "iron", .002, seg=1)
k.obj("drains")
k = Kit(); 
for x0, l in ((-20, 11), (-6, 5), (7, 13)): k.box((x0 + l / 2, -5.4, -.137), (l, .13, .004), "roadpaint", 0)
for i in range(16): k.box((-32 + i * 4.2, -9.6, -.137), (2.2, .13, .004), "roadpaint", 0)
k.obj("marks")
# the gate
k = Kit(); gx = 2.95; gy = .4
for s in (-1, 1):
    k.lathe((s * gx, gy, 0), [(0, 0), (.33, 0), (.35, .03), (.35, .26), (.29, .34), (0, .34)], "concrete", 8); k.lathe((s * gx, gy, .3), [(.19, 0), (.185, 2.), (.17, 4.5), (0, 4.5)], "lacquer_red", 26); [k.lathe((s * gx, gy, z), [(.196, 0), (.204, .01), (.204, .07), (.196, .08)], "iron", 26) for z in (.42, 1.05, 3.6)]
    k.box((s * gx, gy + .55, 1.1), (.13, .13, 2.2), "lacquer_red", .012, grain="z"); k.box((s * gx, gy + .28, 1.9), (.1, .7, .12), "lacquer_red", .01)
for z, w, t, m in ((3.72, 7.0, .24, "lacquer_red"), (4.72, 7.5, .27, "lacquer_red")): k.box((0, gy, z), (w, .20, t), m, .014, grain="x")
for lay, (dz, th, dy, m) in enumerate(((4.95, .16, .42, "lacquer_red"), (5.11, .09, .62, "lacquer"))):
    ww = 8.2 + lay * .3; Z = lambda q: dz + .32 * abs(2 * q / ww) ** 2.6; ns = 21
    for i in range(ns): a = (i / ns - .5) * ww; b = ((i + 1) / ns - .5) * ww; k.box(((a + b) / 2, gy, (Z(a) + Z(b)) / 2), (math.hypot(b - a, Z(b) - Z(a)) + .012, dy, th), m, .004, (0, -math.atan2(Z(b) - Z(a), b - a), 0), seg=1, grain="x")
k.box((0, gy, 4.22), (2.9, .16, .78), "lacquer", .02); k.quad((0, gy - .083, 4.22), 2.76, .68, "gate"); k.box((0, gy - .06, 4.63), (2.96, .1, .045), "brass", .008); k.box((0, gy - .06, 3.81), (2.96, .1, .045), "brass", .008)
for s in (-1, 1): k.box((s * 1.9, gy, 4.22), (.16, .16, .78), "lacquer_red", .01)
for x in (-1.0, 0, 1.0): k.tube([(x, gy - .12, 4.62), (x, gy - .42, 4.80), (x, gy - .46, 4.72)], .012, "iron"); k.lathe((x, gy - .46, 4.62), [(.075, 0), (.05, .07), (.015, .1), (0, .1)], "iron", 16); light((x, gy - .44, 4.58), BULB, .8, 2.2, "spot", to=(x, gy - .10, 4.0), ang=50)
k.obj("gate"); D["boxes"] += [{"p": gd((s * gx, gy, 2)), "d": [.5, 4, .5]} for s in (-1, 1)]
big = lantern_mesh("lan_big", "lantern_0", .36, .82, 15).obj("lantern_big", (-2.1, gy, 3.05)); inst(big, (2.1, gy, 3.05)); [light((x, gy - .1, 2.9), [1, .30, .15], 1.5, 5.0, "lane", shadow=(x < 0), size=.2) for x in (-2.1, 2.1)]
# lantern strings and cables
la = lantern_mesh("la", "lantern_0").obj("lantern_a", (0, -40, 0)); lb = lantern_mesh("lb", "lantern_1", .18, .36, 9).obj("lantern_b", (0, -40, 1)); wires = Kit(); hooks = []
for j in range(13):
    y = 2.4 + j * 2.95; n = 5; h = 4.15 + .22 * math.sin(j * 1.7); a, b = (-3.9, y + rr(-.3, .3), h + .35), (3.9, y + rr(-.3, .3), h + .3); P = sag(a, b, .42, 24); wires.tube(P, .009, "rubber", 6)
    for i in range(n):
        q = P[3 + int(i * 18 / (n - 1))]; o = la if (i + j) % 3 else lb; inst(o, (q[0], q[1], q[2] - .36), (rr(-.05, .05), rr(-.06, .06), rr(0, 6)), rr(.92, 1.1))
    if j < 11: light((0, y, h - .75), [1, .56, .31], 1.7, 6.2, "lane", shadow=j in (1, 3), size=.35)
for j in range(9): y = 3.5 + j * 4.2; [wires.tube(sag((s * 4.9, y, rr(4.5, 6.5)), (s * rr(-6.9, -5), y + rr(-3, 3), rr(5.4, 8)), rr(.4, 1.1), 16), rr(.008, .016), "rubber", 6) for s in (-1, 1)]
for s in (-1, 1): wires.tube([p for j in range(9) for p in sag((s * 4.85, 1 + j * 4.2, 3.35 + .1 * (j % 2)), (s * 4.85, 5.2 + j * 4.2, 3.35 + .1 * ((j + 1) % 2)), .22, 8)[:-1]], .014, "rubber", 6)
wires.obj("wires")
# concrete deck overhead, columns
def column(x, y):
    k = Kit(); w = .85; k.lathe((0, 0, 0), [(w * 1.12, 0), (w * 1.12, .35), (w, .45), (w, 9.0), (w * 1.9, 10.6), (w * 1.9, 11.4)], "concrete", 8, (0, 0, math.pi / 8))
    for i in range(5): a = i / 8 * math.tau; 
    k.box((0, -w * .935, 1.95), (.72, .02, .06), "steel", .003); k.quad((-.17, -w * .94, 1.55), .42, .62, f"poster_{int(x + y) % 4}", (0, .03, 0)); k.quad((.27, -w * .942, 1.7), .30, .44, f"poster_{int(x + y + 1) % 4}", (0, -.05, 0)); k.tube([(w * .8, -w * .6, 0), (w * .8, -w * .6, 9)], .05, "paint_dark", 10); [k.box((w * .8, -w * .6, z), (.14, .14, .04), "steel_dark", .004) for z in (.8, 3, 5.2, 7.4)]
    k.box((w * .8, -w * .72, 1.5), (.3, .16, .42), "paint_grey", .012); k.obj("column", (x, y, 0)); D["boxes"].append({"p": gd((x, y, 2)), "d": [1.8, 4, 1.8]})
for yy in (6, 20, 34): [light((x, yy, 8.8), [.42, .52, .85], 2.2, 10.0, "fill") for x in (-3, 3)]
for x in (-7.4, 7.4):
    for y in (-.2, 13.6, 27.4, 41): column(x, y)
k = Kit(); k.box((0, 20, 12.1), (68, 54, .4), "concrete", 0); k.box((0, -7.1, 11.7), (68, .5, 1.5), "concrete", .05)
for y in (-.2, 13.6, 27.4, 41): k.box((0, y, 11.35), (60, 1.5, 1.1), "concrete", .04)
for i in range(13): k.box((-25 + i * 4.2, 20, 11.6), (.5, 53, .7), "concrete", .03)
for x, r in ((-3.3, .22), (-2.7, .12), (3.6, .28), (4.4, .1)): k.tube([(x, -6.8, 10.6), (x, 45, 10.6)], r, "paint_grey" if r > .15 else "steel_dark", 14); [k.box((x, -6 + j * 4.2, 10.6 + r), (r * 2.4, .06, .5), "steel_dark", .004) for j in range(13)]
k.box((0, 19.5, 10.5), (.7, 52, .07), "steel_dark", .005); k.obj("deck")
# tenements behind the stalls
def tenement(side, y0, L_, st, m, at=None):
    k = Kit(); x = 0; H = st * 2.9 + .5; k.box((1.5, L_ / 2, H / 2), (3, L_, H), m, .02); n = max(1, int(L_ / 2.3)); lit = []
    for f in range(st):
        z = f * 2.9 + .45; k.box((-.05, L_ / 2, z + 2.55), (.16, L_ + .04, .14), "concrete", .012)
        for i in range(n):
            y = (i + .5) * L_ / n; r = R.random()
            if f == 0 and i % 2 == 0: k.box((-.02, y, 1.15), (.08, 1.1, 2.3), "paint_teal" if i % 4 else "paint_red", .01); k.box((-.05, y, 2.36), (.14, 1.3, .1), "concrete", .01); k.ball((-.09, y + .4, 1.1), .03, "brass", (1, 1, 1), 2); continue
            w, h = 1.25, 1.35; zc = z + 1.35
            for s in (-1, 1): k.box((-.05, y + s * (w / 2 + .03), zc), (.14, .07, h + .14), "paint_dark", .006); k.box((-.05, y, zc + s * (h / 2 + .03)), (.14, w, .07), "paint_dark", .006)
            k.box((-.06, y, zc), (.05, .045, h), "paint_dark", .004); k.box((-.13, y, zc - h / 2 - .1), (.3, w + .3, .06), "concrete", .01); on = r < .55; k.quad((-.012, y, zc), w, h, f"window_{R.randint(0, 3)}" if on else "window_off", (0, 0, -math.pi / 2))
            q = R.random()
            if q < .34: k.box((-.36, y + .1, zc - h / 2 - .42), (.42, .82, .56), "paint_white", .02); k.lathe((-.572, y + .22, zc - h / 2 - .42), [(.21, 0), (.215, .012), (.2, .016), (0, .01)], "plastic_dark", 24, (0, -math.pi / 2, 0)); [k.box((-.585, y + .22, zc - h / 2 - .42 + (j - 3) * .055), (.006, .4, .008), "steel_dark", 0) for j in range(7)]; k.tube([(-.3, y - .3, zc - h / 2 - .5), (-.12, y - .4, zc - h / 2 - .9), (-.08, y - .4, z - 1.2)], .02, "rubber")
            elif q < .6:   # a cage balcony with washing
                [k.box((-.42, y + (j - 6) * .125, zc - .32), (.014, .014, .8), "steel_dark", 0) for j in range(13)]; [k.box((-.42, y, zc - .72 + j * .8), (.025, 1.6, .025), "steel_dark", .004) for j in range(2)]; k.box((-.22, y, zc - .74), (.44, 1.6, .04), "concrete", .008); [k.box((-.22, y + s * .78, zc + .08), (.42, .02, .02), "steel_dark", 0) for s in (-1, 1)]; k.tube([(-.5, y - .8, zc + .75), (-.5, y + .8, zc + .75)], .006, "steel")
                for j in range(4):
                    c = R.choice(["wash_a", "wash_b", "wash_c", "wash_d"]); hh = rr(.4, .75); sd = rr(0, 9); k.sheet(lambda u, v, j=j, hh=hh, sd=sd: V((-.5 + .03 * math.sin(u * 6 + sd) * (1 - v), y - .7 + j * .37 + u * .32, zc + .76 - (1 - v) * hh)), 8, 5, c, (.3, hh), .004)
    [k.tube([(-.1, yy, 0), (-.1, yy, H - .2)], .055, "paint_grey", 12) for yy in (.18, L_ - .3)]; k.box((-.1, L_ / 2, H + .02), (.5, L_ + .1, .12), "concrete", .015)
    if at: k.obj("tenement_far", at[:3], at[3]); return
    if side > 0: ob = k.obj("tenement", (7.6 * 1.0 + .0, y0, 0), 0)
    else: ob = k.obj("tenement", (-7.6, y0 + L_, 0), math.pi)
    D["boxes"].append({"p": gd((side * 9.1, y0 + L_ / 2, 3)), "d": [3, 6, L_]})
for s in (-1, 1):
    y = 1.2
    for L_, st, m in (((11.2, 3, "plaster"), (12.6, 3, "tile_dark"), (12.2, 3, "plaster")) if s < 0 else ((11.2, 3, "tile_dark"), (12.6, 3, "plaster"), (12.2, 3, "concrete"))): tenement(s, y + .3, L_, st, m); y += L_ + 1.3
q = math.pi / 2
for x0, L_, st, m in ((-34, 15.5, 5, "plaster"), (-18.2, 13.4, 4, "tile_dark"), (-4.5, 16.2, 5, "concrete"), (12, 22, 4, "plaster")): tenement(1, 0, L_, st, m, (x0, -14.6, -.14, -q))   # across the street
for x0, m in ((31, "tile_dark"), (-11.4, "plaster")): tenement(1, 0, 19.4, 3, m, (x0, 1.7, 0, q))                     # either side of the market, on the street
tenement(1, 0, 17, 4, "concrete", (33.5, -15, -.14, 0)); tenement(1, 0, 17, 4, "plaster", (-33.5, 2, -.14, math.pi))
k = Kit(); k.box((0, -13.6, -.07), (68, 2.0, .16), "concrete", .02)
for i, (x, w, m) in enumerate(((-9.5, 3.6, "sign_1"), (-1.5, 4.2, "sign_0"), (6.5, 3.8, "sign_4"), (15, 4.0, "sign_3"), (-19, 3.6, "sign_2"))):   # shops: a lit front under a sign, or a shutter
    k.box((x, -14.35, 2.75), (w, .35, .72), "paint_dark", .02); k.quad((x, -14.165, 2.75), w - .1, .62, m, (0, 0, math.pi))
    if i % 2 == 0:
        k.quad((x, -14.50, 1.25), w - .3, 2.2, "shopfront", (0, 0, math.pi)); [k.box((x + (j - 1.5) * (w - .3) / 3, -14.46, 1.25), (.06, .1, 2.2), "steel_dark", .006) for j in range(4)]; k.box((x, -14.46, .16), (w - .2, .14, .32), "tile", .01)
    else: k.box((x, -14.48, 1.25), (w - .2, .06, 2.3), "corrugated", .004)
    light((x, -13.6, 2.4), [[1, .8, .55], [1, .35, .2], [.8, .9, 1], [1, .7, .4], [.4, 1, .9]][i], 2.2 if i % 2 == 0 else 1.2, 6.0, "fill")
k.obj("shops"); [light((x, -9.0, 7.0), c, 3.2, 14.0, "fill") for x, c in ((-20, [.5, .62, .95]), (-7, [1, .68, .42]), (7, [.5, .62, .95]), (20, [1, .68, .42]))]
k = Kit(); k.box((0, 45, 4.4), (22, 3, 9.4), "plaster", .02)   # the lane's end
for f in range(3):
    for i in range(7): x = -8.4 + i * 2.8; zc = 1.8 + f * 2.9; k.quad((x, 43.46, zc), 1.3, 1.35, f"window_{R.randint(0, 3)}" if R.random() < .6 else "window_off"); [k.box((x + s * .7, 43.44, zc), (.08, .14, 1.5), "paint_dark", .006) for s in (-1, 1)]; [k.box((x, 43.44, zc + s * .72), (1.48, .14, .08), "paint_dark", .006) for s in (-1, 1)]
k.box((0, 43.2, 3.35), (6.2, .3, 1.35), "paint_dark", .02); k.quad((0, 43.03, 3.35), 6.0, 1.2, "sign_2"); k.obj("end"); light((0, 42.2, 3.2), TEAL, 2.2, 8.0); D["boxes"].append({"p": gd((0, 45, 3)), "d": [22, 6, 3]})
# blade signs over the backs of the stalls
for i, (s, y, z, m, c) in enumerate(((-1, 4.7, 4.6, "blade_1", TEAL), (1, 6.6, 4.7, "blade_0", RED), (-1, 12.6, 4.8, "blade_3", WARM), (1, 15.2, 4.5, "blade_2", BULB), (-1, 21, 4.6, "blade_0", RED), (1, 24.4, 4.8, "blade_1", TEAL), (1, 33, 4.6, "blade_3", WARM), (-1, 30.4, 4.7, "blade_2", BULB))):
    k = Kit(); k.box((0, 0, 0), (.62, .2, 2.2), "paint_dark", .02); k.quad((0, -.103, 0), .56, 2.12, m); k.quad((0, .103, 0), .56, 2.12, m, (0, 0, math.pi)); [k.box((s * .75, 0, zz), (1.0, .04, .04), "steel_dark", .004) for zz in (-.8, .8)]; [k.tube([(s * 1.25, 0, zz - .0), (s * 2.5, 0, zz)], .02, "steel_dark") for zz in (-.8, .8)]; k.obj("blade", (s * 4.7, y, z)); light((s * 4.45, y - .5, z), c, 1.5, 4.2)
# loose things: tables, bags, cartons, a hand cart, bins
def table(x, y, rz=0):
    k = Kit(); k.lathe((0, 0, .68), [(0, 0), (.34, 0), (.36, .012), (.36, .03), (.34, .036), (0, .036)], "steel", 30); k.cyl((0, 0, .02), .03, .67, "steel_dark"); k.lathe((0, 0, 0), [(0, 0), (.22, 0), (.23, .02), (.05, .05), (0, .05)], "iron", 22); [bowl(k, (math.cos(a) * .17, math.sin(a) * .17, .716), R.choice(["ceramic", "ceramic_blue"]), .085, "noodles") for a in (.4, 3.4)]; bottle(k, (.02, .02, .716), "glass_green", .25); [stool(k, (math.cos(a) * .62, math.sin(a) * .62, 0), .46, "teal") for a in (.4, 2.6, 4.4)]; k.obj("table", (x, y, 0), rz); D["boxes"].append({"p": gd((x, y, .4)), "d": [.8, .8, .8]})
    for a in (.4, 2.6, 4.4)[:2 if y < 30 else 1]:
        c, s_ = math.cos(a + rz), math.sin(a + rz); D["people"].append({"p": gd((x + c * .62, y + s_ * .62, 0)), "f": face(-c, -s_), "a": "sit", "seat": .46, "bowl": gd((x + c * .19, y + s_ * .19, .80))})
for x, y in ((-1.35, 17.2), (1.35, 25.0), (-1.3, 31.3)): table(x, y, rr(0, 6))
k = Kit()
for x, y, n in ((-3.75, -.55, 4), (4.75, .15, 2)):
    for i in range(n): k.ball((x + rr(-.35, .35), y + rr(-.2, .25), .2), rr(.2, .28), "bag", (1, 1, .85), 4, .28, 3.2)
for x, y, z, d, r_ in ((-4.7, -.75, 0, (.6, .45, .42), .2), (-4.68, -.74, .42, (.46, .4, .34), -.3), (7.7, -1.35, 0, (.55, .5, .5), .1), (7.65, -1.34, .5, (.5, .38, .3), .5)): k.box((x, y, z + d[2] / 2), d, "cardboard", .006, (0, 0, r_)); k.box((x, y, z + d[2] / 2), (.055, d[1] + .003, d[2] + .003), "tape", 0, (0, 0, r_))
for i in range(3): crate(k, (-7.0 + rr(-.03, .03), -1.35, i * .29), (.56, .4, .27), "planks", rr(-.1, .1))
for i in range(4): bin_(k, (6.95 + rr(-.03, .03), -1.35, i * .245), (.46, .34, .24), ["plastic_red", "plastic_blue", "plastic_white", "plastic_red"][i], rr(-.08, .08))
for s, a, b in ((-1, 1, 2), (1, 0, 3)):
    k.quad((s * 3.55, .735, 1.40), .46, .68, f"poster_{a}", (0, .04, 0)); k.quad((s * 4.1, .737, 1.35), .46, .68, f"poster_{b}", (0, -.03, 0)); k.quad((s * 3.6, .74, .72), .40, .6, f"menu_{a}", (0, -.02, 0))
k.obj("loose")
k = Kit()   # hand cart
k.box((0, 0, .52), (.78, 1.35, .045), "planks", .006, grain="y"); [k.box((s * .37, 0, .57), (.05, 1.5, .06), "timber", .006, grain="y") for s in (-1, 1)]; [k.tube([(s * .37, -.7, .57), (s * .33, -1.35, .74)], .02, "timber") for s in (-1, 1)]; k.tube([(-.33, -1.35, .74), (.33, -1.35, .74)], .02, "timber")
for s in (-1, 1): k.lathe((s * .47, .15, .33), [(.33, -.02), (.33, .02), (.28, .025), (.28, -.025), (.33, -.02)], "rubber", 32, (0, math.pi / 2, 0)); [k.tube([(s * .47, .15, .33), (s * .47, .15 + math.cos(a) * .29, .33 + math.sin(a) * .29)], .008, "steel_dark", 5) for a in [q / 10 * math.tau for q in range(10)]]; k.cyl((s * .47 - .04, .15, .33), .04, .08, "iron", 14, (0, math.pi / 2, 0))
k.tube([(-.47, .15, .33), (.47, .15, .33)], .016, "iron"); k.box((-.2, .5, .26), (.04, .04, .52), "timber", .004); [crate(k, (x, y, .545 + z), (.36, .5, .24), "planks", rr(-.05, .05)) for x, y, z in ((-.18, .32, 0), (.2, .3, 0), (0, .3, .25), (0, -.3, 0))]; heap(k, (0, -.3, .60), .3, .42, "f_orange", .043, 40); k.obj("cart", (1.35, 11.4, 0), .35); D["boxes"].append({"p": gd((1.35, 11.4, .6)), "d": [1, 1.2, 1.6]})
# street edge and back alleys: lamps
for s in (-1, 1): [light((s * 6.0, yy, 5.2), c, 1.8, 8.0, "fill") for yy, c in ((4, [.5, .72, 1]), (13, [.45, .9, .85]), (23, [.55, .7, 1]), (33, [1, .7, .5]))]
k = Kit(); 
for x in (-13, 13): k.cyl((x, -2.4, 0), .075, 6.2, "paint_dark", 14, r2=.05); k.tube([(x, -2.4, 6.1), (x, -2.9, 6.45), (x, -4.0, 6.5)], .04, "paint_dark"); k.box((x, -4.3, 6.48), (.26, .7, .1), "paint_dark", .02); k.box((x, -4.3, 6.425), (.2, .6, .02), "lamp_sodium", .002); light((x, -4.3, 6.35), [1, .58, .24], 9, 15, "spot", shadow=True, to=(x * .55, -.6, .6), ang=56)
k.obj("streetlamps"); [light((x, -5.5, 6.5), [.55, .68, 1.0], 2.2, 13.0, "fill") for x in (-6, 6)]; light((0, -4.0, 3.4), [1, .55, .34], .9, 7.0, "fill")
def vending(x, y, body):
    k = Kit(); k.box((0, 0, .95), (1.0, .72, 1.86), body, .03, seg=3); k.box((-.10, -.365, 1.18), (.70, .03, 1.16), "vend_glow", .004)
    for r_ in range(3):
        k.box((-.10, -.375, .66 + r_ * .36), (.70, .05, .02), "steel", .003)
        for i in range(6): bottle(k, (-.38 + i * .112, -.40, .67 + r_ * .36), R2.choice(GL + ["f_red", "plastic_blue", "f_orange"]), .24, .032)
    k.box((-.10, -.42, 1.18), (.74, .012, 1.2), "glass", .003); k.box((.36, -.365, 1.25), (.16, .03, .5), "plastic_dark", .006); [k.box((.36, -.385, 1.42 - i * .07), (.09, .012, .035), "bulb_red", .002) for i in range(3)]
    k.box((0, -.365, .32), (.62, .03, .24), "plastic_dark", .01); k.box((0, -.37, 1.83), (.96, .02, .16), "vend_glow", .003); [k.box((s * .42, -.2, .02), (.08, .3, .05), "rubber", .004) for s in (-1, 1)]
    k.obj("vending", (x, y, 0)); light((x, y - .75, 1.25), [.80, .93, 1.0], 1.5, 4.2); D["boxes"].append({"p": gd((x, y, 1)), "d": [1.0, 2, .75]}); D["sounds"].append({"p": gd((x, y - .2, .8)), "n": "hum", "db": -17, "r": 5})
vending(-5.75, .62, "paint_red"); vending(5.75, .62, "paint_teal")
k = Kit()
for s in (-1, 1): p = lamp(k, (s * 3.95, .52, 2.18), wire=.02); k.tube([(s * 3.95, .52, 2.36), (s * 3.95, .74, 2.40)], .012, "steel_dark"); light(V(p) - V((0, 0, .04)), BULB, 3.4, 4.2, "spot", shadow=s < 0, to=(s * 3.95, .45, 0), ang=66, size=.05); light(V(p) - V((0, 0, .3)), BULB, .7, 2.4, "leak")
k.obj("gate_lamps")
def wheel(k, p, r, w, spokes=0):
    pr = [(r - .5 * w + math.cos(a) * w * .5, math.sin(a) * w * .5) for a in [q / 10 * math.tau for q in range(11)]]; k.lathe(p, pr, "rubber", 30, (0, math.pi / 2, 0)); k.lathe(p, [(0, -w * .36), (r * .62, -w * .36), (r * .74, -w * .2), (r * .74, w * .2), (r * .62, w * .36), (0, w * .36)], "steel_dark", 22, (0, math.pi / 2, 0)); k.cyl((p[0] - w * .6, p[1], p[2]), r * .22, w * 1.2, "steel", 14, (0, math.pi / 2, 0))
def scooter(x, y, rz, paint):   # along y, front at -y
    k = Kit(); wheel(k, (0, -.62, .23), .23, .10); wheel(k, (0, .55, .23), .23, .11)
    k.ball((0, -.62, .40), .17, paint, (.52, 1.25, .62), 3); k.tube([(0, -.62, .24), (0, -.50, .62), (0, -.42, 1.0)], .026, "steel_dark", 10); k.ball((0, -.47, .70), .25, paint, (.92, .34, 1.35), 3); k.ball((0, -.545, .88), .085, "steel", (1, .7, 1), 3); k.ball((0, -.575, .88), .072, "bulb", (1, .6, 1), 2)
    k.box((0, -.10, .30), (.30, .60, .08), "plastic_dark", .02, seg=3); k.ball((0, .38, .50), .34, paint, (.56, 1.15, .70), 3); k.box((0, .32, .76), (.27, .66, .10), "bag", .045, (-.05, 0, 0), seg=4); k.box((0, .76, .46), (.18, .05, .10), "lamp_tail", .01); k.box((0, .80, .30), (.2, .02, .12), "plastic_white", .003)
    k.tube([(-.33, -.36, 1.02), (-.16, -.42, 1.0), (.16, -.42, 1.0), (.33, -.36, 1.02)], .013, "steel_dark", 8); [k.tube([(s * .24, -.385, 1.01), (s * .35, -.352, 1.02)], .020, "rubber", 10) for s in (-1, 1)]; [k.tube([(s * .2, -.41, 1.0), (s * .27, -.46, 1.2)], .006, "steel_dark", 6) for s in (-1, 1)]; [k.ball((s * .28, -.465, 1.24), .062, "plastic_dark", (1, .28, .8), 2) for s in (-1, 1)]
    k.box((0, .74, .86), (.32, .30, .03), "steel_dark", .006); k.box((0, .74, 1.08), (.42, .42, .40), "plastic_red", .03, seg=3); k.box((0, .74, 1.29), (.44, .44, .04), "plastic_dark", .012); k.quad((0, .528, 1.09), .3, .22, "menu_1"); k.tube([(.10, .3, .24), (.13, .62, .28), (.13, .82, .30)], .035, "steel", 10); k.tube([(-.06, .1, .28), (-.16, .16, .02)], .012, "steel_dark"); k.obj("scooter", (x, y, 0), rz, ); D["boxes"].append({"p": gd((x, y, .5)), "d": [.7, 1, 1.4] if abs(math.sin(rz)) < .7 else [1.4, 1, .7]})
scooter(-8.9, -.95, 1.25, "paint_teal"); scooter(8.6, -.85, 1.75, "paint_white"); scooter(9.6, -.8, 1.62, "paint_red")
def van(name, paint):   # a boxy delivery van, front at +x, its origin on the road
    k = Kit(); pr = [(-2.0, .34), (-2.02, 1.0), (-1.96, 1.86), (-1.80, 1.98), (.95, 2.0), (1.22, 1.88), (1.66, 1.12), (1.98, 1.02), (2.05, .80), (2.03, .34)]   # side outline
    n = len(pr); bm = bmesh.new(); W2 = .82; rows = []
    for y, sh in ((-W2, 0), (-W2 + .06, 1), (W2 - .06, 1), (W2, 0)):
        rows.append([bm.verts.new((x * (1 if sh else .985), y * (1 - .06 * max(0, (z - 1.0))), .34 + (z - .34) * (1 if sh else .975))) for x, z in pr])
    for a, b in zip(rows, rows[1:]): [bm.faces.new([a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]]) for i in range(n)]
    bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); k.done(bm, paint)
    k.box((1.465, 0, 1.50), (.03, 1.36, .72), "window_off", .004, (0, -.525, 0)); [k.box((.92, s * .80, 1.46), (.74, .03, .50), "window_off", .02, (s * .045, 0, 0)) for s in (-1, 1)]; k.box((-2.02, 0, 1.45), (.03, 1.2, .55), "window_off", .02)
    [k.box((x, s * .826, 1.1), (.012, .01, 1.35), "dark", 0) for x in (.48, -.75) for s in (-1, 1)]; [k.box((.62, s * .84, 1.05), (.13, .03, .03), "steel_dark", .004) for s in (-1, 1)]
    for s in (-1, 1): k.box((2.03, s * .58, .84), (.05, .28, .15), "lamp_head", .02); k.box((-2.03, s * .68, 1.0), (.04, .12, .30), "lamp_tail", .01); k.box((1.28, s * .98, 1.28), (.07, .16, .22), "plastic_dark", .02); k.box((0, s * .82, .40), (4.0, .05, .14), "plastic_dark", .015)
    k.box((2.06, 0, .46), (.10, 1.6, .22), "plastic_dark", .03, seg=3); k.box((-2.05, 0, .46), (.10, 1.6, .22), "plastic_dark", .03, seg=3); k.box((2.055, 0, .72), (.02, .7, .10), "steel_dark", .004)
    for x in (-1.25, 1.25):
        for s in (-1, 1): k.push((x, s * .74, .31), (0, 0, q)); wheel(k, (0, 0, 0), .31, .19); k.pop(); k.box((x, s * .815, .46), (.80, .03, .36), "dark", .02)
    k.box((-.4, 0, 2.10), (1.1, .5, .2), "paint_dark", .02); k.quad((-.4, -.255, 2.10), 1.0, .18, "sign_0"); k.quad((-.4, .255, 2.10), 1.0, .18, "sign_0", (0, 0, math.pi)); k.obj(name, (0, -60, 0))
van("van_a", "paint_white"); van("van_b", "paint_teal")
# people: place, facing (degrees, 0 looks up the lane away from the gate), what they do
D["people"] += [{"p": gd(p), "f": f, "a": a} for p, f, a in (((-1.95, 14.0, 0), 90, "stand"), ((-.7, 6.9, 0), 0, "walk"), ((.75, 9.0, 0), 180, "walk"), ((1.95, 6.5, 0), -90, "stand"), ((-1.95, 6.4, 0), 90, "stand"), ((-.3, 15.4, 0), 180, "walk"), ((1.9, 14.3, 0), -90, "stand"), ((.4, 20.5, 0), 0, "walk"), ((-1.9, 22.6, 0), 90, "stand"), ((-.6, 28, 0), 180, "walk"), ((.9, 33, 0), 180, "walk"), ((-2.0, 9.6, 0), -30, "talk"), ((-1.55, 10.3, 0), 150, "talk"), ((4.0, -.55, 0), 60, "talk"), ((3.3, -.25, 0), -120, "talk"))]
json.dump(D, open(OUT + "/market.json", "w"), indent=0)
bpy.ops.export_scene.gltf(filepath=OUT + "/market.glb", export_format="GLB", export_apply=False, export_materials="EXPORT", export_image_format="NONE", export_tangents=False, export_yup=True)
print("objects", len(bpy.data.objects), "meshes", len(bpy.data.meshes), "tris", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects), "lights", len(D["lights"]), "materials", len(MATS)); print(sorted(MATS))
