extends RefCounted
## miren.gd's kit: batched geometry in the site's own frame (boxes with world-planar UVs and ~2 m subdivision for
## the vertex lights, chamfered furniture boxes, cylinders, flat panels, two low-poly cars), the site's own small
## textures (one 512 px atlas of posters, photos, boards and the sign pictogram; dirty glass and wire mesh cut-outs)
## and the materials. Nothing here draws from anyone else's RNG: the painters seed their own from fixed numbers.

const ITex := preload("res://scripts/housing/interior_tex.gd")
const Doors := preload("res://scripts/doors.gd")

const FAR := 0      # always drawn (the shell, the signs)
const NEAR := 1     # furnishing and clutter: drawn within NEAR_RANGE
const NEAR_RANGE := 150.0

var w
var batches := {}   # "key#tier" -> SurfaceTool
var defs := {}      # key -> {"tex", "tile", "tint", "emission", "cut", "inside"}
var mats := {}      # key -> ShaderMaterial (made in commit)
var atlas: ImageTexture


func _init(world) -> void:
	w = world


# --- materials -----------------------------------------------------------------------------------

## A material key: texture, metres one tile covers (planar UVs), tint, emission, cut-out threshold, and whether it
## belongs indoors (indoor materials get a darker base light and the lights inside; outdoor ones only the outside).
func def(key: String, tex: Texture2D, tile := 1.0, tint := Color.WHITE, emission := 0.0, cut := 0.0, inside := true) -> void:
	defs[key] = {"tex": tex, "tile": tile, "tint": tint, "emission": emission, "cut": cut, "inside": inside}


func itex(key: String, kind: String, col: Color, tile: float, inside := true, tint := Color.WHITE) -> void:
	def(key, ITex.get_tex("mr_" + key, kind, col), tile, tint, 0.0, 0.0, inside)


func tile(key: String) -> float:
	return float(defs[key]["tile"]) if defs.has(key) else 1.0


func st(key: String, tier := NEAR) -> SurfaceTool:
	var k := "%s#%d" % [key, tier]
	if not batches.has(k):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[k] = s
	return batches[k]


## Takes a batch out (a part that moves: the door leaf, the record's platter) as a mesh; null if empty.
func take(key: String, tier: int) -> ArrayMesh:
	var kk := "%s#%d" % [key, tier]
	if not batches.has(kk):
		return null
	var m: ArrayMesh = (batches[kk] as SurfaceTool).commit()
	batches.erase(kk)
	return m


## Builds one MeshInstance3D per material and tier under `parent`. Returns the materials, by inside / outside.
func commit(parent: Node3D, inside_ambient: Vector3, outside_ambient: Vector3) -> Dictionary:
	var out := {"inside": [], "outside": []}
	for key in defs:
		var dd: Dictionary = defs[key]
		var m: ShaderMaterial = w.mat(dd["tex"], Vector2.ONE, dd["tint"], dd["emission"], dd["cut"])
		m.set_shader_parameter("ambient", inside_ambient if dd["inside"] else outside_ambient)
		mats[key] = m
		out["inside" if dd["inside"] else "outside"].append(m)
	for k: String in batches:
		var key := k.get_slice("#", 0)
		var tier := int(k.get_slice("#", 1))
		var mi := MeshInstance3D.new()
		mi.name = "Mr_" + key + "_" + str(tier)
		mi.mesh = (batches[k] as SurfaceTool).commit()
		mi.material_override = mats[key]
		if tier == NEAR:
			mi.visibility_range_end = NEAR_RANGE
			mi.visibility_range_end_margin = 20.0
		parent.add_child(mi)
	batches.clear()
	return out


# --- geometry ------------------------------------------------------------------------------------

## One triangle, turned so its front faces `facing`; flat normal.
static func tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	if n.dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var tu := ub
		ub = uc
		uc = tu
	var nn := facing.normalized()
	s.set_normal(nn)
	s.set_uv(ua)
	s.add_vertex(a)
	s.set_normal(nn)
	s.set_uv(ub)
	s.add_vertex(b)
	s.set_normal(nn)
	s.set_uv(uc)
	s.add_vertex(c)


static func quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, facing: Vector3) -> void:
	tri(s, a, b, c, ua, ub, uc, facing)
	tri(s, a, c, d, ua, uc, ud, facing)


## Planar UV of point p on a face whose normal is n (metres / tile), texture top up.
static func puv(p: Vector3, n: Vector3, t: float) -> Vector2:
	var an := n.abs()
	if an.y >= an.x and an.y >= an.z:
		return Vector2(p.x, p.z) / t
	if an.x >= an.z:
		return Vector2(p.z * (-signf(n.x)), -p.y) / t
	return Vector2(p.x * signf(n.z), -p.y) / t


## An axis-aligned box (turned by `rot` about its centre), each face cut into cells of at most `sub` metres.
## `skip` leaves faces out by name ("top", "bottom", "px", "nx", "pz", "nz").
func box(key: String, c: Vector3, s: Vector3, tier := FAR, rot := 0.0, sub := 2.0, skip := []) -> void:
	var surf := st(key, tier)
	var t := tile(key)
	var h := s / 2.0
	var bas := Basis(Vector3.UP, rot)
	var faces := [
		["px", Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		["nx", Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		["top", Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		["bottom", Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		["pz", Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		["nz", Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		if f[0] in skip:
			continue
		var n: Vector3 = f[1]
		var ax: Vector3 = f[2]
		var ay: Vector3 = f[3]
		var ex := absf((h * ax).dot(Vector3.ONE))
		var ey := absf((h * ay).dot(Vector3.ONE))
		var nx := maxi(1, ceili(ex * 2.0 / sub))
		var ny := maxi(1, ceili(ey * 2.0 / sub))
		var base := n * absf((h * n).dot(Vector3.ONE))
		var wn := bas * n
		for i in nx:
			for j in ny:
				var x0 := -ex + ex * 2.0 * float(i) / nx
				var x1 := -ex + ex * 2.0 * float(i + 1) / nx
				var y0 := -ey + ey * 2.0 * float(j) / ny
				var y1 := -ey + ey * 2.0 * float(j + 1) / ny
				var pts := [base + ax * x0 + ay * y0, base + ax * x1 + ay * y0, base + ax * x1 + ay * y1, base + ax * x0 + ay * y1]
				var wp := []
				var uv := []
				for p: Vector3 in pts:
					var q: Vector3 = c + bas * p
					wp.append(q)
					uv.append(puv(c + p, n, t))
				quad(surf, wp[0], wp[1], wp[2], wp[3], uv[0], uv[1], uv[2], uv[3], wn)


## A box with chamfered edges (furniture: reads as made, not as a block). `ch` the chamfer.
func cbox(key: String, c: Vector3, s: Vector3, ch := 0.03, tier := NEAR, rot := 0.0) -> void:
	var surf := st(key, tier)
	var t := tile(key)
	var h := s / 2.0
	ch = minf(ch, minf(h.x, minf(h.y, h.z)) * 0.9)
	var bas := Basis(Vector3.UP, rot)
	# point on face (axis a, sign sa), at corner (sb, sc) of its other two axes
	var F := func(a: int, sa: float, sb: float, sc: float) -> Vector3:
		var p := Vector3.ZERO
		var b := (a + 1) % 3
		var cc := (a + 2) % 3
		p[a] = sa * h[a]
		p[b] = sb * (h[b] - ch)
		p[cc] = sc * (h[cc] - ch)
		return p
	var emit := func(poly: Array) -> void:
		var cen := Vector3.ZERO
		for p: Vector3 in poly:
			cen += p
		cen /= float(poly.size())
		var n := cen.normalized()
		var wn := bas * n
		var wp := []
		var uv := []
		for p: Vector3 in poly:
			wp.append(c + bas * p)
			uv.append(puv(c + p, n, t))
		if poly.size() == 3:
			tri(surf, wp[0], wp[1], wp[2], uv[0], uv[1], uv[2], wn)
		else:
			quad(surf, wp[0], wp[1], wp[2], wp[3], uv[0], uv[1], uv[2], uv[3], wn)
	for a in 3:
		for sa in [-1.0, 1.0]:
			emit.call([F.call(a, sa, -1.0, -1.0), F.call(a, sa, 1.0, -1.0), F.call(a, sa, 1.0, 1.0), F.call(a, sa, -1.0, 1.0)])
	# edges: between face (a, sa) and face (b, sb), b = a + 1
	for a in 3:
		var b := (a + 1) % 3
		for sa in [-1.0, 1.0]:
			for sb in [-1.0, 1.0]:
				# on face a: its "b" coordinate is the first corner sign; on face b, a is its second other axis
				var p1: Vector3 = F.call(a, sa, sb, -1.0)
				var p2: Vector3 = F.call(a, sa, sb, 1.0)
				var q1: Vector3 = F.call(b, sb, -1.0, sa)
				var q2: Vector3 = F.call(b, sb, 1.0, sa)
				emit.call([p1, p2, q2, q1])
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var px: Vector3 = F.call(0, sx, sy, sz)
				var py: Vector3 = F.call(1, sy, sz, sx)
				var pz: Vector3 = F.call(2, sz, sx, sy)
				emit.call([px, py, pz])


## A cylinder from `c` along `axis` (unit), radius r (top radius r2, negative = r), `sides` sides.
func cyl(key: String, c: Vector3, axis: Vector3, r: float, ln: float, sides := 10, tier := NEAR, caps := true, r2 := -1.0) -> void:
	var surf := st(key, tier)
	var t := tile(key)
	if r2 < 0.0:
		r2 = r
	var a := axis.normalized()
	var p1 := (Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).cross(a).normalized()
	var p2 := a.cross(p1)
	var top := c + a * ln
	var circ := TAU * r
	for i in sides:
		var t0 := TAU * float(i) / sides
		var t1 := TAU * float(i + 1) / sides
		var d0 := p1 * cos(t0) + p2 * sin(t0)
		var d1 := p1 * cos(t1) + p2 * sin(t1)
		var u0 := circ * float(i) / sides / t
		var u1 := circ * float(i + 1) / sides / t
		quad(surf, c + d0 * r, c + d1 * r, top + d1 * r2, top + d0 * r2, Vector2(u0, 0), Vector2(u1, 0),
			Vector2(u1, -ln / t), Vector2(u0, -ln / t), (d0 + d1))
		if caps:
			tri(surf, top, top + d0 * r2, top + d1 * r2, Vector2(0.5, 0.5), Vector2(0.5 + cos(t0) * 0.5, 0.5 + sin(t0) * 0.5),
				Vector2(0.5 + cos(t1) * 0.5, 0.5 + sin(t1) * 0.5), a)
			tri(surf, c, c + d0 * r, c + d1 * r, Vector2(0.5, 0.5), Vector2(0.5 + cos(t0) * 0.5, 0.5 + sin(t0) * 0.5),
				Vector2(0.5 + cos(t1) * 0.5, 0.5 + sin(t1) * 0.5), -a)


## A flat panel facing `n`, `wd` x `ht`, mapped to `uvr` (0..1 of the texture; atlas cells via `cell`).
func panel(key: String, c: Vector3, n: Vector3, wd: float, ht: float, uvr := Rect2(0, 0, 1, 1), tier := NEAR, up := Vector3.UP) -> void:
	var surf := st(key, tier)
	var right := (-n).cross(up).normalized()
	var u := n.cross(right).normalized()
	var a := c - right * wd / 2.0 - u * ht / 2.0
	var b := c + right * wd / 2.0 - u * ht / 2.0
	var cc := c + right * wd / 2.0 + u * ht / 2.0
	var d := c - right * wd / 2.0 + u * ht / 2.0
	quad(surf, a, b, cc, d, Vector2(uvr.position.x, uvr.end.y), Vector2(uvr.end.x, uvr.end.y), Vector2(uvr.end.x, uvr.position.y),
		Vector2(uvr.position.x, uvr.position.y), n)


## An atlas cell's UV rectangle (4 x 4 cells of 128 px), pulled in half a pixel.
static func cell(i: int) -> Rect2:
	var e := 0.5 / 512.0
	return Rect2(float(i % 4) * 0.25 + e, float(i / 4) * 0.25 + e, 0.25 - 2.0 * e, 0.25 - 2.0 * e)


## A straight bar between two points (square section, side `r` * 2), e.g. a rail or a pipe run.
func bar(key: String, a: Vector3, b: Vector3, r: float, tier := NEAR, sides := 4) -> void:
	cyl(key, a, (b - a).normalized(), r, a.distance_to(b), sides, tier, false)


# --- walls with openings ----------------------------------------------------------------------------

## A wall slab between [a0, a1] along its run, [y0, y1] high, [t0, t1] thick across, cut by `holes`
## ([a0, a1, y0, y1] each). `along_x` true when it runs along x (so it faces +-z). The half toward `out_sign`
## (+1 or -1 across) of thickness `skin` gets `ext`, the rest `inn`. Returns the solid pieces (centre, size).
func wall(along_x: bool, a0: float, a1: float, y0: float, y1: float, t0: float, t1: float, holes: Array, ext: String,
		inn: String, out_sign: float, skin := 0.1, tier := FAR) -> Array:
	var cuts := [a0, a1]
	for hh in holes:
		for e in [hh[0], hh[1]]:
			if e > a0 and e < a1 and not e in cuts:
				cuts.append(e)
	cuts.sort()
	var pieces := []
	for k in cuts.size() - 1:
		var xa: float = cuts[k]
		var xb: float = cuts[k + 1]
		var spans := [[y0, y1]]
		for hh in holes:
			if hh[0] <= xa + 0.001 and hh[1] >= xb - 0.001:
				var next := []
				for sp in spans:
					if hh[3] <= sp[0] or hh[2] >= sp[1]:
						next.append(sp)
						continue
					if hh[2] > sp[0]:
						next.append([sp[0], hh[2]])
					if hh[3] < sp[1]:
						next.append([hh[3], sp[1]])
				spans = next
		for sp in spans:
			if sp[1] - sp[0] < 0.005:
				continue
			pieces.append([xa, xb, sp[0], sp[1]])
	var solids := []
	for p in pieces:
		var am: float = (p[0] + p[1]) / 2.0
		var al: float = p[1] - p[0]
		var ym: float = (p[2] + p[3]) / 2.0
		var yl: float = p[3] - p[2]
		var outer_t := [t1 - skin, t1] if out_sign > 0.0 else [t0, t0 + skin]
		var inner_t := [t0, t1 - skin] if out_sign > 0.0 else [t0 + skin, t1]
		for layer in [[ext, outer_t], [inn, inner_t]]:
			var tt: Array = layer[1]
			var tm: float = (tt[0] + tt[1]) / 2.0
			var tl: float = tt[1] - tt[0]
			if along_x:
				box(layer[0], Vector3(am, ym, tm), Vector3(al, yl, tl), tier)
			else:
				box(layer[0], Vector3(tm, ym, am), Vector3(tl, yl, al), tier)
		var tmid := (t0 + t1) / 2.0
		if along_x:
			solids.append([Vector3(am, ym, tmid), Vector3(al, yl, t1 - t0)])
		else:
			solids.append([Vector3(tmid, ym, am), Vector3(t1 - t0, yl, al)])
	return solids


# --- cars ------------------------------------------------------------------------------------------

## A low-poly car in the site frame: `at` is the middle of its footprint on the floor, `rot` turns its nose (+z) about
## y, `lift` raises it (a car on a lift). `spec`: L, hw (half width), wb (wheelbase), r (wheel radius), wd (tyre
## width), stations [[z, half width, bottom y, top y], ...] rear to front, glass [rear z, front z, roof rear z, roof
## front z, belt y, roof y, inset], `paint` Callable(segment, side) -> key (side -1 left, 1 right, 0 top/ends),
## `rim` key, `flare` extra arch width, `glass` key, `tail`/`head` keys. ~500 triangles.
func car(spec: Dictionary, at: Vector3, rot: float, lift := 0.0, tier := NEAR) -> void:
	var bas := Basis(Vector3.UP, rot)
	var o := at + Vector3(0, lift, 0)
	var P := func(x: float, y: float, z: float) -> Vector3: return o + bas * Vector3(x, y, z)
	var stations: Array = spec["stations"]
	var paint: Callable = spec["paint"]
	# body rings: 8 points round, left side first (x < 0), bottom-left to top-left, then top-right down
	var rings := []
	for s in stations:
		var z: float = s[0]
		var hw: float = s[1]
		var yb: float = s[2]
		var yt: float = s[3]
		var mid := lerpf(yb, yt, 0.55)
		rings.append([
			Vector3(-hw + 0.06, yb, z), Vector3(-hw, yb + 0.08, z), Vector3(-hw, mid, z), Vector3(-hw + 0.03, yt - 0.06, z),
			Vector3(-hw + 0.1, yt, z), Vector3(hw - 0.1, yt, z), Vector3(hw - 0.03, yt - 0.06, z), Vector3(hw, mid, z),
			Vector3(hw, yb + 0.08, z), Vector3(hw - 0.06, yb, z)])
	var n: int = rings[0].size()
	for i in rings.size() - 1:
		for j in n:
			var jn := (j + 1) % n
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][jn]
			var c2: Vector3 = rings[i + 1][jn]
			var d: Vector3 = rings[i + 1][j]
			var side := 0
			if j < 4:
				side = -1
			elif j >= 5 and j < 9:
				side = 1
			elif j == 4:
				side = 0
			else:
				side = 2   # underside
			var key: String = "mr_under" if side == 2 else paint.call(i, side)
			var cen := (a + b + c2 + d) / 4.0
			var out := Vector3(cen.x, cen.y - lerpf(float(stations[i][2]), float(stations[i][3]), 0.5), 0.0)
			if side == 0:
				out = Vector3.UP
			var surf := st(key, tier)
			var t := tile(key)
			quad(surf, P.call(a.x, a.y, a.z), P.call(b.x, b.y, b.z), P.call(c2.x, c2.y, c2.z), P.call(d.x, d.y, d.z),
				Vector2(a.z, -a.y) / t, Vector2(b.z, -b.y) / t, Vector2(c2.z, -c2.y) / t, Vector2(d.z, -d.y) / t, bas * out)
	for e in [0, rings.size() - 1]:
		var cap: Array = rings[e]
		var cen := Vector3.ZERO
		for p: Vector3 in cap:
			cen += p
		cen /= float(n)
		var key: String = paint.call(e, 0)
		var surf := st(key, tier)
		var f := Vector3(0, 0, 1.0 if e > 0 else -1.0)
		for j in n:
			var a: Vector3 = cap[j]
			var b: Vector3 = cap[(j + 1) % n]
			tri(surf, P.call(cen.x, cen.y, cen.z), P.call(a.x, a.y, a.z), P.call(b.x, b.y, b.z), Vector2(cen.x, -cen.y),
				Vector2(a.x, -a.y), Vector2(b.x, -b.y), bas * f)
	# greenhouse: a frustum on the deck, glass sides, roof in paint
	var g: Array = spec["greenhouse"]
	var gz0: float = g[0]
	var gz1: float = g[1]
	var rz0: float = g[2]
	var rz1: float = g[3]
	var belt: float = g[4]
	var roof: float = g[5]
	var ins: float = g[6]
	var ghw: float = spec["hw"] - 0.1
	var base := [Vector3(-ghw, belt, gz0), Vector3(ghw, belt, gz0), Vector3(ghw, belt, gz1), Vector3(-ghw, belt, gz1)]
	var top := [Vector3(-ghw + ins, roof, rz0), Vector3(ghw - ins, roof, rz0), Vector3(ghw - ins, roof, rz1), Vector3(-ghw + ins, roof, rz1)]
	var gl := st(spec["glass"], tier)
	for k in 4:
		var a: Vector3 = base[k]
		var b: Vector3 = base[(k + 1) % 4]
		var c2: Vector3 = top[(k + 1) % 4]
		var d: Vector3 = top[k]
		var out := ((a + b) / 2.0) * Vector3(1, 0, 1)
		out += Vector3(0, 0.3, 0)
		quad(gl, P.call(a.x, a.y, a.z), P.call(b.x, b.y, b.z), P.call(c2.x, c2.y, c2.z), P.call(d.x, d.y, d.z),
			Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), bas * out)
	var rk: String = paint.call(1, 0)
	var rs := st(rk, tier)
	quad(rs, P.call(top[0].x, roof + 0.02, top[0].z), P.call(top[1].x, roof + 0.02, top[1].z), P.call(top[2].x, roof + 0.02, top[2].z),
		P.call(top[3].x, roof + 0.02, top[3].z), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), bas * Vector3.UP)
	# pillars: dark strips at the glass corners and a B-pillar each side
	for side in [-1.0, 1.0]:
		var bz := lerpf(gz0, gz1, 0.5)
		var rbz := lerpf(rz0, rz1, 0.5)
		bar("mr_trim", P.call(side * (ghw + 0.005), belt, bz), P.call(side * (ghw - ins + 0.005), roof, rbz), 0.035, tier)
		bar("mr_trim", P.call(side * (ghw + 0.005), belt, gz1), P.call(side * (ghw - ins + 0.005), roof, rz1), 0.03, tier)
		bar("mr_trim", P.call(side * (ghw + 0.005), belt, gz0), P.call(side * (ghw - ins + 0.005), roof, rz0), 0.03, tier)
	# wheels: tyre, rim disc, dark well behind and an arch lip over each
	var hw: float = spec["hw"]
	var r: float = spec["r"]
	var wd: float = spec["wd"]
	var wb: float = spec["wb"]
	var flare: float = spec.get("flare", 0.0)
	for wz in [-wb / 2.0, wb / 2.0]:
		for side in [-1.0, 1.0]:
			var wx: float = side * (hw - wd * 0.5 + 0.06 + flare * 0.6)
			var axis := bas * Vector3(side, 0, 0)
			var wc: Vector3 = P.call(wx - side * wd / 2.0, r, wz)
			cyl("mr_tyre", wc, axis, r, wd, 14, tier, true)
			var rim_key: String = spec["rim"]
			if spec.has("odd_rim") and wz > 0.0 and side > 0.0:
				rim_key = spec["odd_rim"]
			cyl(rim_key, wc + axis * (wd + 0.004), axis, r * 0.64, 0.012, 10, tier, true)
			cyl("mr_trim", wc + axis * (wd + 0.016), axis, r * 0.16, 0.03, 6, tier, true)
			panel("mr_dark", P.call(side * (hw + 0.004), r + 0.02, wz), bas * Vector3(side, 0, 0), r * 2.3, r * 1.6,
				Rect2(0, 0, 1, 1), tier)
			# arch lip: five segments over the wheel
			var lip := r + 0.07
			for k in 5:
				var a0 := PI * float(k) / 5.0
				var a1 := PI * float(k + 1) / 5.0
				var q0 := Vector3(side * (hw + flare), r + sin(a0) * lip, wz + cos(a0) * lip)
				var q1 := Vector3(side * (hw + flare), r + sin(a1) * lip, wz + cos(a1) * lip)
				var key: String = paint.call(1 if wz < 0.0 else stations.size() - 2, int(side))
				var ls := st(key, tier)
				var inn := Vector3(side * (hw - 0.02), 0, 0)
				quad(ls, P.call(q0.x, q0.y, q0.z), P.call(q1.x, q1.y, q1.z), P.call(inn.x, q1.y + 0.06, q1.z), P.call(inn.x, q0.y + 0.06, q0.z),
					Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.1), Vector2(0, 0.1), bas * Vector3(side, 0.6, 0))
				quad(ls, P.call(q0.x, q0.y, q0.z), P.call(q1.x, q1.y, q1.z), P.call(q1.x, q1.y - 0.05, q1.z), P.call(q0.x, q0.y - 0.05, q0.z),
					Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.05), Vector2(0, 0.05), bas * Vector3(side, 0, 0))
	# lamps
	var last: Array = stations[stations.size() - 1]
	var first: Array = stations[0]
	var hy: float = lerpf(float(last[2]), float(last[3]), 0.62)
	var ty: float = lerpf(float(first[2]), float(first[3]), 0.7)
	for side in [-1.0, 1.0]:
		panel(spec["head"], P.call(side * (float(last[1]) - 0.24), hy, float(last[0]) + 0.006), bas * Vector3(0, 0, 1), 0.3, 0.12, Rect2(0, 0, 1, 1), tier)
		panel(spec["tail"], P.call(side * (float(first[1]) - 0.2), ty, float(first[0]) - 0.006), bas * Vector3(0, 0, -1), 0.28, 0.1, Rect2(0, 0, 1, 1), tier)
	# plate and grille
	panel("mr_dark", P.call(0, lerpf(float(last[2]), float(last[3]), 0.35), float(last[0]) + 0.006), bas * Vector3(0, 0, 1), float(last[1]) * 0.9, 0.12, Rect2(0, 0, 1, 1), tier)
	panel("mr_plate", P.call(0, lerpf(float(first[2]), float(first[3]), 0.35), float(first[0]) - 0.008), bas * Vector3(0, 0, -1), 0.42, 0.11, Rect2(0, 0, 1, 1), tier)
	# bumpers: a dark strip front and back
	box("mr_trim", P.call(0, float(last[2]) + 0.1, float(last[0]) - 0.02), Vector3(float(last[1]) * 2.0 - 0.06, 0.14, 0.1), tier, rot)
	box("mr_trim", P.call(0, float(first[2]) + 0.1, float(first[0]) + 0.02), Vector3(float(first[1]) * 2.0 - 0.06, 0.14, 0.1), tier, rot)
	# sills between the wheels
	for side in [-1.0, 1.0]:
		box("mr_trim", P.call(side * (hw - 0.04), r * 0.95, 0.0), Vector3(0.08, 0.14, wb - r * 2.3), tier, rot)


# --- textures --------------------------------------------------------------------------------------

## Dirty glass: mostly cut away (see-through), with streaks and a grimy rim kept (alpha 1).
static func dirty_glass() -> ImageTexture:
	var S := 128
	var r := RandomNumberGenerator.new()
	r.seed = 70411
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.52, 0.5, 0.0))
	for k in 70:
		var x := r.randi_range(0, S - 1)
		var y0 := r.randi_range(0, S - 1)
		var ln := r.randi_range(6, 40)
		var c := Color(0.42, 0.4, 0.36, 1.0).darkened(r.randf() * 0.3)
		for y in ln:
			if r.randf() < 0.85:
				img.set_pixel(x, (y0 + y) % S, c)
	for k in 260:
		img.set_pixel(r.randi_range(0, S - 1), r.randi_range(0, S - 1), Color(0.5, 0.48, 0.44, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Chain-link mesh: wires kept, holes cut away.
static func wire_mesh() -> ImageTexture:
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in S:
		for k in 4:
			var o := k * 16
			for t in 2:
				img.set_pixel((i + o + t) % S, i, Color(0.55, 0.56, 0.55, 1))
				img.set_pixel((o - i + t + S * 4) % S, i, Color(0.45, 0.46, 0.45, 1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A flat colour (32 px), for lamps, screens and small parts.
static func flat(c: Color, lit := false) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(c.r, c.g, c.b, 0.0 if lit else 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# The atlas: 4 x 4 cells of 128 px. Alpha 0 is self-lit (the shader's rule), so only the sign pictogram and the dyno
# screen are drawn with it.
const C_LOOP := 0         # poster: the Kiln Loop's map
const C_RACER := 1        # poster: a racer at speed
const C_PHOTO_NIGHT := 2  # photo: tail lights on the Loop
const C_PHOTO_KID := 3    # photo: a girl in overalls beside an old woman and a car on blocks
const C_PHOTO_CUP := 4    # photo: a cup held up by a car
const C_BOARD := 5        # the race schedule board
const C_RECORD := 6       # a record sleeve
const C_PICTO := 7        # the sign's pictogram (lit)
const C_ROUNDEL := 8      # race number roundel
const C_PRICE := 9        # the junk car's price card
const C_PEGS := 10        # shadow board for tools
const C_DYNO := 11        # dyno screen (lit)
const C_FLAG := 12        # poster: chequered flag and script
const C_CARTON := 13      # printed carton side
const C_CALENDAR := 14    # parts calendar
const C_MAG := 15         # magazine cover


static func paint_atlas() -> ImageTexture:
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.3, 0.3, 1))
	var r := RandomNumberGenerator.new()
	r.seed = 50317
	for i in 16:
		var o := Vector2i((i % 4) * 128, (i / 4) * 128)
		match i:
			C_LOOP: _p_loop(img, o, r)
			C_RACER: _p_racer(img, o, r)
			C_PHOTO_NIGHT: _p_photo_night(img, o, r)
			C_PHOTO_KID: _p_photo_kid(img, o, r)
			C_PHOTO_CUP: _p_photo_cup(img, o, r)
			C_BOARD: _p_board(img, o, r)
			C_RECORD: _p_record(img, o, r)
			C_PICTO: _p_picto(img, o, r)
			C_ROUNDEL: _p_roundel(img, o, r)
			C_PRICE: _p_price(img, o, r)
			C_PEGS: _p_pegs(img, o, r)
			C_DYNO: _p_dyno(img, o, r)
			C_FLAG: _p_flag(img, o, r)
			C_CARTON: _p_carton(img, o, r)
			C_CALENDAR: _p_calendar(img, o, r)
			C_MAG: _p_mag(img, o, r)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _rect(img: Image, o: Vector2i, x: int, y: int, wd: int, ht: int, c: Color) -> void:
	var rr := Rect2i(o.x + x, o.y + y, wd, ht).intersection(Rect2i(o.x, o.y, 128, 128))
	if rr.size.x > 0 and rr.size.y > 0:
		img.fill_rect(rr, c)


static func _line(img: Image, o: Vector2i, a: Vector2, b: Vector2, c: Color, th := 1) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_rect(img, o, int(p.x), int(p.y), th, th, c)


static func _ellipse(img: Image, o: Vector2i, cen: Vector2, rad: Vector2, c: Color, th := 2) -> void:
	for k in 220:
		var t := TAU * float(k) / 220.0
		_rect(img, o, int(cen.x + cos(t) * rad.x), int(cen.y + sin(t) * rad.y), th, th, c)


static func _disc(img: Image, o: Vector2i, cen: Vector2, rad: float, c: Color) -> void:
	for y in range(int(-rad), int(rad) + 1):
		var hw := int(sqrt(maxf(0.0, rad * rad - y * y)))
		_rect(img, o, int(cen.x) - hw, int(cen.y) + y, hw * 2 + 1, 1, c)


## A row of invented glyphs (strokes on a 3 x 4 grid) in a box.
static func _script(img: Image, o: Vector2i, x: int, y: int, wd: int, gh: int, c: Color, r: RandomNumberGenerator, th := 1) -> void:
	var gw := maxi(3, int(gh * 0.7))
	var cx := x
	while cx + gw <= x + wd:
		if r.randf() < 0.12:
			cx += gw / 2 + 1
			continue
		var strokes := r.randi_range(2, 4)
		for s in strokes:
			var a := Vector2(cx + r.randi_range(0, 2) * (gw - 1) / 2.0, y + r.randi_range(0, 3) * (gh - 1) / 3.0)
			var b := Vector2(cx + r.randi_range(0, 2) * (gw - 1) / 2.0, y + r.randi_range(0, 3) * (gh - 1) / 3.0)
			if a.distance_to(b) < 1.5:
				b = a + Vector2(0, gh - 1)
			_line(img, o, a, b, c, th)
		cx += gw + maxi(1, gw / 3)


static func _paper(img: Image, o: Vector2i, base: Color, r: RandomNumberGenerator, wear := 0.08) -> void:
	_rect(img, o, 0, 0, 128, 128, base)
	for k in 900:
		var x := r.randi_range(0, 127)
		var y := r.randi_range(0, 127)
		_rect(img, o, x, y, 1, 1, base.darkened(r.randf() * wear * 2.0) if r.randf() < 0.7 else base.lightened(r.randf() * wear))
	# corner wear and a fold line
	_line(img, o, Vector2(0, 64), Vector2(127, 64), base.darkened(0.12))


static func _p_loop(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.13, 0.13, 0.15), r)
	_rect(img, o, 6, 6, 116, 3, Color(0.7, 0.5, 0.22))
	_script(img, o, 10, 14, 108, 12, Color(0.86, 0.82, 0.72), r, 2)
	_ellipse(img, o, Vector2(64, 66), Vector2(50, 30), Color(0.72, 0.52, 0.24), 3)
	_ellipse(img, o, Vector2(64, 66), Vector2(43, 24), Color(0.3, 0.3, 0.32), 1)
	for k in 6:   # the grid streets inside the loop
		_line(img, o, Vector2(28 + k * 14, 44), Vector2(28 + k * 14, 88), Color(0.26, 0.26, 0.28))
	for i in 4:   # chequered start line
		for j in 2:
			_rect(img, o, 110 + j * 3, 58 + i * 3, 3, 3, Color(0.9, 0.88, 0.82) if (i + j) % 2 == 0 else Color(0.08, 0.08, 0.08))
	_rect(img, o, 0, 104, 128, 10, Color(0.55, 0.16, 0.12))
	_script(img, o, 8, 106, 112, 6, Color(0.9, 0.86, 0.78), r)
	_script(img, o, 8, 117, 70, 6, Color(0.6, 0.58, 0.54), r)


static func _p_racer(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.62, 0.58, 0.5), r)
	for k in 14:   # speed lines
		var y := 30 + k * 5
		_rect(img, o, r.randi_range(0, 30), y, r.randi_range(40, 100), 1, Color(0.42, 0.38, 0.32))
	# wedge silhouette
	for x in range(18, 112):
		var t := float(x - 18) / 94.0
		var top := int(70 - 18 * sin(t * PI) * (1.0 - t * 0.3))
		_rect(img, o, x, top, 1, 84 - top, Color(0.12, 0.13, 0.14))
	_disc(img, o, Vector2(38, 84), 9, Color(0.05, 0.05, 0.05))
	_disc(img, o, Vector2(94, 84), 9, Color(0.05, 0.05, 0.05))
	_disc(img, o, Vector2(38, 84), 4, Color(0.5, 0.5, 0.48))
	_disc(img, o, Vector2(94, 84), 4, Color(0.5, 0.5, 0.48))
	_rect(img, o, 30, 66, 70, 3, Color(0.7, 0.42, 0.2))
	_script(img, o, 8, 8, 112, 16, Color(0.14, 0.14, 0.15), r, 3)
	_script(img, o, 8, 104, 100, 7, Color(0.5, 0.2, 0.14), r)


static func _p_photo_night(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.85, 0.83, 0.78))
	_rect(img, o, 8, 8, 112, 96, Color(0.05, 0.05, 0.07))
	for k in 30:
		_rect(img, o, 8 + r.randi_range(0, 110), 8 + r.randi_range(0, 50), 1, 1, Color(0.6, 0.5, 0.35))
	_rect(img, o, 8, 70, 112, 34, Color(0.1, 0.1, 0.11))
	for k in 5:   # streaked tail lights
		var y := 74 + k * 5
		_rect(img, o, 20 + k * 6, y, 60 - k * 4, 2, Color(0.75, 0.15, 0.1))
	_rect(img, o, 70, 62, 34, 10, Color(0.15, 0.15, 0.16))
	_script(img, o, 12, 110, 80, 8, Color(0.25, 0.22, 0.2), r)


static func _p_photo_kid(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.84, 0.82, 0.76))
	_rect(img, o, 8, 8, 112, 96, Color(0.46, 0.42, 0.36))
	_rect(img, o, 8, 72, 112, 32, Color(0.3, 0.28, 0.25))
	# a car on blocks
	_rect(img, o, 50, 56, 62, 18, Color(0.38, 0.3, 0.26))
	_rect(img, o, 60, 46, 36, 12, Color(0.32, 0.36, 0.38))
	_rect(img, o, 56, 74, 6, 8, Color(0.5, 0.5, 0.48))
	_rect(img, o, 98, 74, 6, 8, Color(0.5, 0.5, 0.48))
	# an old woman (tall) and a girl in overalls (small)
	_rect(img, o, 22, 34, 12, 46, Color(0.24, 0.22, 0.22))
	_disc(img, o, Vector2(28, 28), 6, Color(0.62, 0.5, 0.42))
	_rect(img, o, 23, 20, 10, 5, Color(0.72, 0.72, 0.7))
	_rect(img, o, 38, 56, 9, 26, Color(0.3, 0.36, 0.44))
	_disc(img, o, Vector2(42, 51), 5, Color(0.55, 0.42, 0.34))
	_rect(img, o, 38, 45, 9, 3, Color(0.16, 0.12, 0.1))
	_script(img, o, 12, 110, 60, 8, Color(0.3, 0.26, 0.24), r)


static func _p_photo_cup(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.86, 0.84, 0.8))
	_rect(img, o, 8, 8, 112, 96, Color(0.12, 0.12, 0.14))
	_rect(img, o, 8, 60, 112, 44, Color(0.18, 0.2, 0.21))   # the racer's flank
	_rect(img, o, 8, 76, 112, 3, Color(0.62, 0.56, 0.46))
	_rect(img, o, 52, 30, 18, 46, Color(0.2, 0.18, 0.18))   # figure
	_disc(img, o, Vector2(61, 24), 7, Color(0.55, 0.42, 0.34))
	_rect(img, o, 54, 16, 15, 5, Color(0.12, 0.1, 0.08))
	_rect(img, o, 70, 14, 10, 12, Color(0.78, 0.66, 0.38))  # cup held high
	_rect(img, o, 72, 26, 6, 6, Color(0.62, 0.52, 0.3))
	_rect(img, o, 66, 22, 6, 4, Color(0.55, 0.42, 0.34))
	_script(img, o, 12, 110, 70, 8, Color(0.3, 0.28, 0.26), r)


static func _p_board(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.36, 0.33, 0.3))
	_rect(img, o, 4, 4, 120, 120, Color(0.78, 0.78, 0.74))
	for k in 40:
		_rect(img, o, 4 + r.randi_range(0, 116), 4 + r.randi_range(0, 116), r.randi_range(2, 10), 1, Color(0.66, 0.66, 0.63))
	_script(img, o, 10, 9, 90, 11, Color(0.15, 0.15, 0.18), r, 2)
	for row in 6:
		var y := 28 + row * 15
		_line(img, o, Vector2(8, y + 12), Vector2(120, y + 12), Color(0.55, 0.55, 0.53))
		_script(img, o, 10, y + 2, 26, 7, Color(0.18, 0.2, 0.3), r)
		_script(img, o, 44, y + 2, 50, 7, Color(0.18, 0.18, 0.2), r)
		if r.randf() < 0.5:
			_rect(img, o, 102, y + 2, 14, 7, Color(0.62, 0.2, 0.14))
		else:
			_line(img, o, Vector2(102, y + 4), Vector2(116, y + 9), Color(0.62, 0.2, 0.14), 2)
	_ellipse(img, o, Vector2(112, 14), Vector2(10, 7), Color(0.62, 0.2, 0.14), 1)


static func _p_record(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.06, 0.06, 0.06))
	for k in 18:
		_ellipse(img, o, Vector2(64, 64), Vector2(60 - k * 2.2, 60 - k * 2.2), Color(0.1, 0.1, 0.1) if k % 2 == 0 else Color(0.04, 0.04, 0.04), 1)
	_disc(img, o, Vector2(64, 64), 20, Color(0.62, 0.36, 0.18))
	_script(img, o, 50, 56, 28, 5, Color(0.92, 0.86, 0.7), r)
	_disc(img, o, Vector2(64, 64), 2, Color(0.02, 0.02, 0.02))


static func _p_picto(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.12, 0.11, 0.1, 1))
	var lit := Color(1.0, 0.74, 0.38, 0.0)
	# a wedge car side-on and a spanner across it, in lit amber
	for x in range(16, 112):
		var t := float(x - 16) / 96.0
		var top := int(70 - 16 * sin(t * PI) * (1.0 - t * 0.35))
		_rect(img, o, x, top, 1, 3, lit)
	_rect(img, o, 16, 80, 96, 3, lit)
	_ellipse(img, o, Vector2(38, 84), Vector2(9, 9), lit, 3)
	_ellipse(img, o, Vector2(90, 84), Vector2(9, 9), lit, 3)
	_line(img, o, Vector2(30, 30), Vector2(98, 104), Color(0.95, 0.92, 0.85, 0.0), 4)
	_ellipse(img, o, Vector2(28, 28), Vector2(9, 9), Color(0.95, 0.92, 0.85, 0.0), 3)
	_rect(img, o, 0, 0, 128, 4, Color(0.3, 0.3, 0.3, 1))
	_rect(img, o, 0, 124, 128, 4, Color(0.3, 0.3, 0.3, 1))


static func _p_roundel(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.18, 0.2, 0.22))
	_disc(img, o, Vector2(64, 64), 56, Color(0.82, 0.8, 0.74))
	# a bold numeral-like stroke pair
	_rect(img, o, 40, 32, 46, 12, Color(0.1, 0.1, 0.1))
	_line(img, o, Vector2(84, 40), Vector2(52, 98), Color(0.1, 0.1, 0.1), 12)


static func _p_price(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.78, 0.72, 0.46), r, 0.05)
	_script(img, o, 10, 10, 108, 20, Color(0.55, 0.14, 0.1), r, 3)
	_script(img, o, 14, 46, 100, 30, Color(0.55, 0.14, 0.1), r, 4)
	_script(img, o, 10, 92, 108, 8, Color(0.2, 0.18, 0.16), r)
	_script(img, o, 10, 106, 80, 8, Color(0.2, 0.18, 0.16), r)


static func _p_pegs(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.36, 0.3, 0.24))
	for y in range(4, 128, 8):
		for x in range(4, 128, 8):
			_rect(img, o, x, y, 2, 2, Color(0.16, 0.13, 0.1))
	var shadow := Color(0.2, 0.17, 0.14)
	var tools := [[10, 10, 6, 46], [22, 10, 5, 40], [34, 12, 4, 34], [46, 8, 8, 30], [60, 10, 5, 44], [72, 14, 14, 8], [92, 10, 6, 50],
		[104, 12, 14, 14], [12, 70, 30, 8], [12, 84, 40, 6], [60, 70, 6, 40], [74, 72, 20, 20], [100, 74, 8, 40]]
	for t in tools:
		_rect(img, o, t[0], t[1], t[2], t[3], shadow)
		if r.randf() < 0.75:   # the tool is back in its place
			var c := Color(0.5, 0.5, 0.52) if r.randf() < 0.6 else Color(0.45, 0.3, 0.25)
			_rect(img, o, t[0] + 1, t[1] + 1, t[2] - 2, t[3] - 2, c)
			_rect(img, o, t[0] + 1, t[1] + 1, t[2] - 2, 1, c.lightened(0.3))


static func _p_dyno(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_rect(img, o, 0, 0, 128, 128, Color(0.03, 0.05, 0.04, 0.0))
	var grid := Color(0.08, 0.18, 0.12, 0.0)
	for k in 8:
		_rect(img, o, 8 + k * 15, 10, 1, 96, grid)
		_rect(img, o, 8, 10 + k * 13, 112, 1, grid)
	var prev := Vector2(8, 100)
	for k in 56:
		var x := 8 + k * 2
		var t := float(k) / 56.0
		var y := 100 - 80 * sin(t * PI * 0.62) + (4 if k % 7 == 3 else 0)
		_line(img, o, prev, Vector2(x, y), Color(0.55, 0.85, 0.5, 0.0), 2)
		prev = Vector2(x, y)
	prev = Vector2(8, 96)
	for k in 56:
		var x := 8 + k * 2
		var t := float(k) / 56.0
		var y := 96 - 50 * t
		_line(img, o, prev, Vector2(x, y), Color(0.85, 0.62, 0.3, 0.0), 1)
		prev = Vector2(x, y)
	_script(img, o, 8, 112, 90, 7, Color(0.55, 0.85, 0.5, 0.0), r)


static func _p_flag(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.2, 0.2, 0.21), r)
	for i in 8:
		for j in 6:
			var x := 20 + i * 11 + int(sin(j * 0.8) * 3)
			var y := 26 + j * 9 + int(sin(i * 0.7) * 4)
			_rect(img, o, x, y, 11, 9, Color(0.85, 0.83, 0.78) if (i + j) % 2 == 0 else Color(0.06, 0.06, 0.06))
	_rect(img, o, 16, 22, 3, 90, Color(0.5, 0.48, 0.44))
	_script(img, o, 10, 6, 108, 12, Color(0.78, 0.5, 0.24), r, 2)
	_script(img, o, 10, 94, 108, 8, Color(0.82, 0.8, 0.74), r)
	_script(img, o, 10, 108, 90, 8, Color(0.6, 0.58, 0.54), r)


static func _p_carton(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.5, 0.4, 0.28), r, 0.1)
	_rect(img, o, 10, 12, 50, 26, Color(0.25, 0.22, 0.2))
	_script(img, o, 14, 16, 44, 9, Color(0.56, 0.46, 0.32), r, 2)
	_script(img, o, 10, 50, 100, 8, Color(0.22, 0.18, 0.14), r)
	_script(img, o, 10, 64, 80, 8, Color(0.22, 0.18, 0.14), r)
	_rect(img, o, 10, 90, 40, 24, Color(0.22, 0.18, 0.14))
	for k in 12:
		_rect(img, o, 12 + k * 3, 92, 1, 20, Color(0.5, 0.4, 0.28))


static func _p_calendar(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.8, 0.78, 0.72), r, 0.05)
	_rect(img, o, 8, 6, 112, 56, Color(0.3, 0.32, 0.33))
	# an engine drawn as blocks
	_rect(img, o, 30, 20, 60, 30, Color(0.5, 0.5, 0.5))
	for k in 4:
		_rect(img, o, 34 + k * 14, 14, 10, 8, Color(0.45, 0.42, 0.4))
	_rect(img, o, 90, 28, 16, 12, Color(0.42, 0.32, 0.26))
	for row in 5:
		for col in 7:
			_rect(img, o, 10 + col * 16, 68 + row * 11, 13, 9, Color(0.72, 0.7, 0.65))
			_rect(img, o, 11 + col * 16, 69 + row * 11, 3, 3, Color(0.3, 0.3, 0.3))
	_line(img, o, Vector2(42, 90), Vector2(54, 98), Color(0.6, 0.18, 0.12), 2)


static func _p_mag(img: Image, o: Vector2i, r: RandomNumberGenerator) -> void:
	_paper(img, o, Color(0.66, 0.64, 0.6), r, 0.05)
	_rect(img, o, 0, 30, 128, 70, Color(0.16, 0.17, 0.19))
	for x in range(10, 118):
		var t := float(x - 10) / 108.0
		var top := int(76 - 14 * sin(t * PI))
		_rect(img, o, x, top, 1, 88 - top, Color(0.42, 0.34, 0.26))
	_script(img, o, 6, 6, 116, 18, Color(0.55, 0.16, 0.12), r, 3)
	_script(img, o, 8, 104, 100, 8, Color(0.16, 0.16, 0.18), r)
	_script(img, o, 8, 116, 70, 6, Color(0.3, 0.3, 0.3), r)
