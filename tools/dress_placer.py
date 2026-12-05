"""Usage (from the repo root): python3 tools/dress_placer.py <dump.json> <want.json> <out.json>, then
python3 tools/dress_insert.py <out.json> rewrites the "# clutter" block at the end of each home's list in dressing.gd.
want.json: {"<home id>": {"floor": [ids, "@id" = beside the door], "snap": [ids onto show tables]}} (the 5 Dec one is
tools/dress_want.json). The spots it prints are fixed numbers in dressing.gd; nothing is placed at run time.
Measured clutter spots for dressing.gd: reads a dump (dump.gd), places each home's wanted items greedily on
spots along the walls (floor) or on show tables (snap), mimicking homes.gd fits(), keeping the doorway, the
spawn, the gaps between rooms and the way in clear. Prints GDScript entries per home as JSON."""
import json, sys, math
d = json.load(open(sys.argv[1]))
CAT = d.pop("_catalogue")
WANT = json.load(open(sys.argv[2]))
out = {}

def foot(it, x, z, yaw, y=0.0):
    w, dd = it["w"], it["d"]
    if int(round(yaw % 360)) % 180 == 90:
        w, dd = dd, w
    return {"x": x, "z": z, "w": w, "d": dd, "y": y, "h": it["h"]}

def xz_hit(a, b, m=0.03):
    return abs(a["x"] - b["x"]) < (a["w"] + b["w"]) / 2 - m and abs(a["z"] - b["z"]) < (a["d"] + b["d"]) / 2 - m

def rng_hit(a0, a1, b0, b1):
    return a0 < b1 - 0.02 and b0 < a1 - 0.02

def xz_in(r, x, z, m):
    return abs(x - r["x"]) <= r["w"] / 2 - m and abs(z - r["z"]) <= r["d"] / 2 - m

def floor_of(h, x, z):
    ys = [r["y"] for r in h["rooms"] if not r.get("open") and xz_in(r, x, z, 0.02)]
    return min(ys) if ys else None

def in_col(h, x, z, y):
    for r in h["rooms"]:
        if xz_in(r, x, z, 0.08) and y >= r["y"] - 0.25 and y < r["y"] + r["h"] - 0.05:
            return True
    return False

def ceiling(h, x, z, y):
    top = y + 8; found = False
    for r in h["rooms"]:
        if abs(r["y"] - y) <= 0.45 and xz_in(r, x, z, 0):
            top = min(top, r["y"] + r["h"]); found = True
    for r in h["rooms"]:
        if r["y"] > y + 0.2 and xz_in(r, x, z, 0):
            top = min(top, r["y"]); found = True
    return top if found else y + 2.6

def seg_dist(p, a, b):
    ax, az = a; bx, bz = b; px, pz = p
    vx, vz = bx - ax, bz - az
    L2 = vx * vx + vz * vz
    t = 0 if L2 == 0 else max(0, min(1, ((px - ax) * vx + (pz - az) * vz) / L2))
    return math.hypot(px - ax - vx * t, pz - az - vz * t)

for hid, h in d.items():
    want = WANT.get(hid)
    if not want:
        continue
    walls = h["walls"]
    sp = (h["spawn"][0], h["spawn"][2])
    gaps = []
    for i, wa in enumerate(walls):
        for j, wb in enumerate(walls):
            if i == j: continue
            if wa["in"][0] * wb["in"][0] + wa["in"][1] * wb["in"][1] < 0.99: continue
            g = math.dist(wa["b"], wb["a"])
            line = abs((wb["a"][0] - wa["b"][0]) * wa["in"][0] + (wb["a"][1] - wa["b"][1]) * wa["in"][1])
            if 0.5 < g < 2.6 and line < 0.02:
                gaps.append(((wa["b"][0] + wb["a"][0]) / 2, (wa["b"][1] + wb["a"][1]) / 2, g, wa["in"]))
    # room-to-room openings: shared edges (rooms touching) - mark the midpoint of each shared span
    rooms = h["rooms"]
    for i, r in enumerate(rooms):
        for j, q in enumerate(rooms):
            if j <= i: continue
            for ax in ("x", "z"):
                o = "z" if ax == "x" else "x"
                ext = "w" if ax == "x" else "d"; oext = "d" if ax == "x" else "w"
                if abs(abs(r[ax] - q[ax]) - (r[ext] + q[ext]) / 2) < 0.02:
                    lo = max(r[o] - r[oext] / 2, q[o] - q[oext] / 2); hi = min(r[o] + r[oext] / 2, q[o] + q[oext] / 2)
                    if hi - lo > 0.5:
                        edge = (r[ax] + q[ax]) / 2 + 0  # not exact for unequal sizes
                        edge = r[ax] + (r[ext] / 2 if q[ax] > r[ax] else -r[ext] / 2)
                        mid = (lo + hi) / 2
                        p = (edge, mid) if ax == "x" else (mid, edge)
                        gaps.append((p[0], p[1], min(hi - lo, 2.6), (1, 0) if ax == "x" else (0, 1)))
    db = h["door_block"]
    placed = []   # footprints of show + new
    for s in h["show"]:
        it = CAT[s["id"]]
        placed.append((foot(it, s["x"], s["z"], s["yaw"], s["y"]), it, s))
    def clear_zone(f, rel=1.0, door=False):
        cx, cz = f["x"], f["z"]
        hw, hd = f["w"] / 2, f["d"] / 2
        if door:
            # beside the door, against its wall: off the door's own box, within reach of it
            if not db: return False
            if abs(cx - db["x"]) < hw + db["w"] / 2 + 0.05 and abs(cz - db["z"]) < hd + db["d"] / 2 + 0.05: return False
            return math.hypot(max(abs(cx - db["x"]) - hw - db["w"] / 2, 0), max(abs(cz - db["z"]) - hd - db["d"] / 2, 0)) < 0.6
        # spawn
        if math.hypot(max(abs(cx - sp[0]) - hw, 0), max(abs(cz - sp[1]) - hd, 0)) < 1.0 * rel: return False
        if db:
            if abs(cx - db["x"]) < hw + db["w"] / 2 + 0.3 and abs(cz - db["z"]) < hd + db["d"] / 2 + 0.3: return False
        for gx, gz, g, inn in gaps:
            along = (abs(inn[1]), abs(inn[0]))
            ha = g / 2 + 0.3; hi = 1.0
            ex = ha * along[0] + hi * abs(inn[0]); ez = ha * along[1] + hi * abs(inn[1])
            if abs(cx - gx) < hw + ex and abs(cz - gz) < hd + ez: return False
            # corridor from spawn to the gap
            if seg_dist((cx, cz), sp, (gx, gz)) < 0.45 + min(hw, hd): return False
        # corridor into the spawn room's middle
        for r in rooms:
            if r.get("open") or r.get("platform"): continue
            if xz_in(r, sp[0], sp[1], 0):
                if seg_dist((cx, cz), sp, (r["x"], r["z"])) < 0.5 + min(hw, hd): return False
        return True
    def fits(it, f):
        y = f["y"]
        for sx in (-1, 1):
            for sz in (-1, 1):
                if not in_col(h, f["x"] + sx * (f["w"] / 2 - 0.02), f["z"] + sz * (f["d"] / 2 - 0.02), y): return False
        if y + it["h"] > ceiling(h, f["x"], f["z"], y) - 0.04: return False
        for b in h["blocked"]:
            if b["w"] is None: continue
            bb = {"x": b["x"], "z": b["z"], "w": b["w"] + 0.08, "d": b["d"] + 0.08}
            if xz_hit(f, bb) and rng_hit(y, y + it["h"], b["y"], b["y"] + b["h"]): return False
        for of, oit, rec in placed:
            big = {"x": of["x"], "z": of["z"], "w": of["w"] + 0.1, "d": of["d"] + 0.1}
            if xz_hit(f, big) and rng_hit(y, y + it["h"], of["y"], of["y"] + of["h"]): return False
        return True
    lines = []
    # floor spots along the walls
    for entry in want.get("floor", []):
        iid = entry if isinstance(entry, str) else entry[0]
        door = iid.startswith("@")
        iid = iid.lstrip("@")
        it = CAT.get(iid)
        if not it or it["place"] == "wall":
            lines.append("# missing/wall " + iid); continue
        best = None
        for wl in walls:
            if wl["fy"] > 0.3 and floor_of(h, *wl["a"]) is not None and floor_of(h, *wl["a"]) < wl["fy"] - 0.3:
                continue
            ax_, az_ = wl["a"]; bx_, bz_ = wl["b"]
            L = math.dist(wl["a"], wl["b"])
            dx, dz = (bx_ - ax_) / L, (bz_ - az_) / L
            inn = wl["in"]
            yaw = 0.0 if abs(inn[1]) > 0.5 else 90.0
            w = it["w"] if yaw == 0 else it["w"]
            fdepth = it["d"]
            t = w / 2 + 0.12
            while t <= L - w / 2 - 0.12:
                off = fdepth / 2 + 0.12
                x = ax_ + dx * t + inn[0] * off; z = az_ + dz * t + inn[1] * off
                y = floor_of(h, x, z)
                if y is not None and abs(y - wl["fy"]) < 0.05:
                    f = foot(it, x, z, yaw, y)
                    if clear_zone(f, 1.0, door) and fits(it, f):
                        corner = min(t, L - t)
                        # prefer next to other things (reads as kept) and corners
                        near = min([math.hypot(x - of["x"], z - of["z"]) for of, _, _ in placed] + [9])
                        score = corner * 0.5 + abs(near - 0.8) * 0.7
                        if best is None or score < best[0]:
                            best = (score, x, z, yaw, y, f)
                t += 0.05
        if best is None:
            lines.append("# nospot " + iid); continue
        _, x, z, yaw, y, f = best
        placed.append((f, it, {"id": iid}))
        lines.append('F(%.2f, %.2f, "%s", %d),' % (x, z, iid, yaw))
    # small things on show tables
    tables = [(of, oit, rec) for of, oit, rec in placed if (oit.get("surface", 0) or 0) > 0 or oit.get("surfaces")]
    for iid in want.get("snap", []):
        it = CAT.get(iid)
        if not it:
            lines.append("# missing " + iid); continue
        done = False
        for of, oit, rec in tables:
            tops = oit.get("surfaces") or [oit["surface"]]
            top = of["y"] + min(tops)
            gx = of["w"] / 2 - it["w"] / 2 - 0.05; gz = of["d"] / 2 - it["d"] / 2 - 0.05
            if gx < 0 or gz < 0: continue
            cands = []
            n = 5
            for a in range(n):
                for b in range(n):
                    cands.append((of["x"] - gx + 2 * gx * a / (n - 1), of["z"] - gz + 2 * gz * b / (n - 1)))
            for x, z in cands:
                f = foot(it, x, z, 0, top)
                ok = True
                for pf, pit, prec in placed:
                    if pit["place"] == "wall" or pf is of: continue
                    big = {"x": pf["x"], "z": pf["z"], "w": pf["w"] + 0.04, "d": pf["d"] + 0.04}
                    if xz_hit(f, big) and pf["y"] > of["y"] + 0.05: ok = False; break
                if ok and top + it["h"] < ceiling(h, x, z, of["y"]) - 0.05:
                    placed.append((f, it, {"id": iid}))
                    lines.append('S(%.2f, %.2f, "%s"),' % (x, z, iid))
                    done = True; break
            if done: break
        if not done:
            lines.append("# nosnap " + iid)
    out[hid] = lines
json.dump(out, open(sys.argv[3], "w"), indent=1)
for k, v in out.items():
    print(k, sum(1 for l in v if not l.startswith("#")), [l for l in v if l.startswith("#")])
