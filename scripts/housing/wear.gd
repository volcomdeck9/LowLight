extends RefCounted
## Wear on a home's shell (5 Dec 2026, the user graded interiors "bare boxes"): grime running down from sills and
## ceiling corners, damp patches, scuffs and dirt along the foot of the walls, worn floor at doorways and on the way
## in, patched plaster, the shadow where walls meet floor and ceiling, taped flyers, conduit up to the ceiling from
## the sockets and the switch, a junction box, an extension lead. Tuned by class (`level`): 2 slum (heavy), 1 lived-in,
## 0 elite (nearly spotless: only the contact shadows, plus detail: air slots, a thermostat, access panels, floor
## registers, more sockets).
##
## Built from the room boxes, the solid wall runs build.gd records (`home["walls"]`, window holes cut out) and the
## windows, by fixed rules and the home's own RandomNumberGenerator (seeded from its id). Decals are multiply quads
## (rgb is the colour a surface is darkened toward, alpha how much; one atlas, interior_tex.gd `_wear`), so a
## player's finish and the room's lighting show through. One mesh for all of a home's decals, one for its flyers,
## one per material for the small props (a Shapes builder). Nothing here is solid or usable.

const ITex := preload("res://scripts/housing/interior_tex.gd")
const Shapes := preload("res://scripts/housing/shapes.gd")
const Fitout := preload("res://scripts/housing/fitout.gd")
const SHADER := preload("res://shaders/ps1.gdshader")

const IN := 0.07       # a wall's inner face, in from the room's edge (build.gd THICK / 2)
const OFF := 0.006     # decals stand this far off their surface
const OWN_AO := false  # wall-foot, ceiling-line, corner and floor-edge shadows: off since shade.gd draws them (5 Dec merge)

const LEVEL := {
	"capsule": 2, "unit4c": 2, "squat": 2, "hostel": 2, "sumproom": 2, "den": 2, "vat": 2,
	"studio": 1, "onebed": 1, "family": 1, "loft": 1, "dock": 1, "houseboat": 1, "midflat": 1, "shedloft": 1,
	"workshop": 1,
	"corp": 0, "duplex": 0, "highrise": 0, "skyhold": 0, "villa": 0, "mansion": 0, "skyglass": 0,
}

const MUL_CODE := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = mix(vec3(1.0), t.rgb * COLOR.rgb, clamp(t.a * COLOR.a, 0.0, 1.0));
}
"""

static var _mul_mat: ShaderMaterial


static func level(home: Dictionary) -> int:
	var id := str(home["id"])
	if LEVEL.has(id):
		return int(LEVEL[id])
	return 0 if str(Fitout.STYLE.get(id, "neo")) == "deco" else 1


static func build(home: Dictionary, mat_for: Callable) -> void:
	var id := str(home["id"])
	var lv := level(home)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(("wear:" + id).hash())
	var c := {
		"home": home, "lv": lv, "rng": rng, "s": Shapes.new(),
		# plain Arrays (shared by reference; a packed array in a Dictionary is copied on every read)
		"v": [], "n": [], "uv": [], "col": [], "pv": [], "pn": [], "puv": [],
		"style": str(Fitout.STYLE.get(id, "neo")),
	}
	_walls(c)
	_floors(c)
	_ceilings(c)
	_services(c)
	_commit(c, mat_for)


# --- walls ---------------------------------------------------------------------------------------

static func _walls(c: Dictionary) -> void:
	var lv := int(c["lv"])
	var rng: RandomNumberGenerator = c["rng"]
	var home: Dictionary = c["home"]
	var flyers := 0
	for wi in home["walls"].size():
		var wl: Dictionary = home["walls"][wi]
		var L := _len(wl)
		if L < 0.25:
			continue
		var H := float(wl["ceil_y"]) - float(wl["floor_y"])
		# contact shadow up from the floor and down from the ceiling (every class: it seats the room)
		var ao: float = [0.32, 0.45, 0.6][lv]
		if OWN_AO:
			_wall_band(c, wl, 0.0, L, 0.0, 0.22, "ao", ao, false)
			_wall_band(c, wl, 0.0, L, H - 0.16, H, "ao", ao * 0.6, true)
		# the shadow in an inside corner: a strip up the wall at each end that meets another wall square on
		for at_end in ([false, true] if OWN_AO else []):
			var p: Vector2 = wl["b"] if at_end else wl["a"]
			if _corner_at(home, wi, p):
				var t0 := L - 0.26 if at_end else 0.0
				_corner_quad(c, wl, t0, t0 + 0.26, 0.0, H, ao * 0.7, at_end)
		if lv >= 1:
			# dirt and kick marks along the foot of the wall, in pieces so the pattern does not repeat
			var t := 0.0
			while t < L - 0.05:
				var piece := minf(rng.randf_range(1.1, 1.9), L - t)
				var top := rng.randf_range(0.45, 0.8) if lv == 2 else rng.randf_range(0.25, 0.42)
				_wall_band(c, wl, t, t + piece, 0.0, top, "scuff", 1.0 if lv == 2 else 0.7, false)
				t += piece
		for hole in wl["holes"]:
			var y0 := float(hole["y0"])
			var y1 := float(hole["y1"])
			if y0 < 0.15:
				continue
			if lv >= 1:
				# runs down from both ends of the sill, and a little from the head
				for e: float in [float(hole["t0"]) + 0.12, float(hole["t1"]) - 0.12]:
					var w := rng.randf_range(0.25, 0.42)
					var drop := minf(y0, rng.randf_range(0.7, 1.5) if lv == 2 else rng.randf_range(0.35, 0.7))
					_wall_quad(c, wl, e - w * 0.5, e + w * 0.5, y0 - drop, y0 - 0.02, "drip" if lv == 2 else "run",
						0.9 if lv == 2 else 0.45, 0.002)
				if lv == 2:
					var mid := (float(hole["t0"]) + float(hole["t1"])) * 0.5
					var span := float(hole["t1"]) - float(hole["t0"])
					_wall_quad(c, wl, mid - span * 0.55, mid + span * 0.55, y1 + 0.01, minf(H, y1 + 0.35), "ao", 0.5, 0.003)
		if lv == 2:
			# grime down from the ceiling at the ends of the run (corners and door heads)
			for end in [0.0, L]:
				var roll := rng.randf()
				if _corner_at(home, wi, wl["b"] if end > 0.0 else wl["a"]) or roll < 0.4:
					var w2 := rng.randf_range(0.3, 0.55)
					var t0 := clampf(end - w2 * 0.5, 0.0, L - w2)
					_wall_quad(c, wl, t0, t0 + w2, H - rng.randf_range(0.8, 1.7), H, "run", 0.85, 0.003)
			# damp patches and patched plaster at spots clear of the window holes
			for k in int(L / 1.6) + 1:
				var spot := _free_spot(c, wl, rng, 0.7, 0.6)
				if spot.x < 0.0:
					continue
				var sz := rng.randf_range(0.5, 1.1)
				var y := rng.randf_range(0.2, H * 0.55) if rng.randf() < 0.6 else H - sz * 0.6
				if rng.randf() < 0.5:
					_wall_quad(c, wl, spot.x - sz * 0.5, spot.x + sz * 0.5, y, minf(H, y + sz * 0.8), "blotch", 0.75, 0.004)
				else:
					var pw := sz * 0.6
					_wall_quad(c, wl, spot.x - pw * 0.5, spot.x + pw * 0.5, spot.y, spot.y + pw * 0.75, "patch", 1.0, 0.004)
			# a flyer or two taped up near the door
			if flyers < 3 and L > 1.0 and rng.randf() < 0.5:
				var fs := _free_spot(c, wl, rng, 0.4, 1.4)
				if fs.x >= 0.0:
					_flyer(c, wl, fs.x, rng.randf_range(1.25, 1.6), rng.randi() % 4, rng.randf_range(-0.12, 0.12))
					flyers += 1
		elif lv == 1:
			# a little grime down from the ceiling in the inside corners
			for end2 in [0.0, L]:
				if _corner_at(home, wi, wl["b"] if end2 > 0.0 else wl["a"]):
					var w3 := rng.randf_range(0.3, 0.45)
					var t3 := clampf(end2 - w3 * 0.5, 0.0, L - w3)
					_wall_quad(c, wl, t3, t3 + w3, H - rng.randf_range(0.5, 1.0), H, "run", 0.4, 0.003)
			if rng.randf() < 0.5:
				var spot2 := _free_spot(c, wl, rng, 0.6, 0.5)
				if spot2.x >= 0.0:
					var sz2 := rng.randf_range(0.4, 0.7)
					_wall_quad(c, wl, spot2.x - sz2 * 0.5, spot2.x + sz2 * 0.5, spot2.y, spot2.y + sz2 * 0.8, "patch", 0.7, 0.004)
			if flyers < 1 and L > 1.2 and rng.randf() < 0.25:
				var fs2 := _free_spot(c, wl, rng, 0.4, 1.4)
				if fs2.x >= 0.0:
					_flyer(c, wl, fs2.x, 1.45, rng.randi() % 4, rng.randf_range(-0.05, 0.05))
					flyers += 1


## Whether another wall run ends at `p` facing square across this one (an inside corner, not a doorway).
static func _corner_at(home: Dictionary, wi: int, p: Vector2) -> bool:
	var me: Dictionary = home["walls"][wi]
	for j in home["walls"].size():
		if j == wi:
			continue
		var o: Dictionary = home["walls"][j]
		if absf((o["in"] as Vector2).dot(me["in"])) > 0.1 or absf(float(o["floor_y"]) - float(me["floor_y"])) > 0.05:
			continue
		if (o["a"] as Vector2).distance_to(p) < 0.2 or (o["b"] as Vector2).distance_to(p) < 0.2:
			return true
	return false


## The ao cell turned on its side on a wall run: dark at t1 (`dark_end`) or at t0.
static func _corner_quad(c: Dictionary, wl: Dictionary, t0: float, t1: float, y0: float, y1: float, k: float, dark_end: bool) -> void:
	var L := _len(wl)
	var a: Vector2 = wl["a"]
	var dir: Vector2 = ((wl["b"] as Vector2) - a) / L
	var inn: Vector2 = wl["in"]
	var fy := float(wl["floor_y"])
	var o := inn * (OFF + 0.001)
	var p0 := a + dir * maxf(t0, 0.0) + o
	var p1 := a + dir * minf(t1, L) + o
	var r: Rect2i = ITex.WEAR_CELLS["ao"]
	var u0 := (float(r.position.x) + 2.0) / 512.0
	var u1 := (float(r.position.x + r.size.x) - 2.0) / 512.0
	var vt := float(r.position.y) / 512.0
	var vb := float(r.position.y + r.size.y) / 512.0
	var va := vb if not dark_end else vt     # v at t0
	var vbb := vt if not dark_end else vb    # v at t1
	_quad(c, [Vector3(p0.x, fy + y0, p0.y), Vector3(p1.x, fy + y0, p1.y), Vector3(p1.x, fy + y1, p1.y), Vector3(p0.x, fy + y1, p0.y)],
		[Vector2(u0, va), Vector2(u0, vbb), Vector2(u1, vbb), Vector2(u1, va)], Vector3(inn.x, 0, inn.y), k)


## A spot along a wall run (x = metres along, y = height) at least `half` from its ends and clear of every hole.
static func _free_spot(c: Dictionary, wl: Dictionary, rng: RandomNumberGenerator, half: float, y: float) -> Vector2:
	var L := _len(wl)
	if L < half * 2.0 + 0.1:
		return Vector2(-1, -1)
	for tries in 4:
		var t := rng.randf_range(half, L - half)
		var clear := true
		for hole in wl["holes"]:
			if t + half > float(hole["t0"]) - 0.05 and t - half < float(hole["t1"]) + 0.05:
				clear = false
		if clear:
			return Vector2(t, y)
	return Vector2(-1, -1)


static func _len(wl: Dictionary) -> float:
	return (wl["a"] as Vector2).distance_to(wl["b"])


## A band along a wall run in pieces between holes (so nothing is laid over a window).
static func _wall_band(c: Dictionary, wl: Dictionary, t0: float, t1: float, y0: float, y1: float, cell: String, k: float, flip: bool) -> void:
	var cuts: Array = [[t0, t1]]
	for hole in wl["holes"]:
		if float(hole["y0"]) >= y1 or float(hole["y1"]) <= y0:
			continue
		var out: Array = []
		for s in cuts:
			var a := float(s[0])
			var b := float(s[1])
			var h0 := float(hole["t0"])
			var h1 := float(hole["t1"])
			if h1 <= a or h0 >= b:
				out.append(s)
				continue
			if h0 > a:
				out.append([a, h0])
			if h1 < b:
				out.append([h1, b])
		cuts = out
	for s in cuts:
		if float(s[1]) - float(s[0]) > 0.05:
			_wall_quad(c, wl, float(s[0]), float(s[1]), y0, y1, cell, k, 0.0, flip, true)


## One decal on a wall run: t0..t1 along it, y0..y1 above its floor. `tile` repeats the cell along (scuff, ao).
static func _wall_quad(c: Dictionary, wl: Dictionary, t0: float, t1: float, y0: float, y1: float, cell: String,
		k: float, lift := 0.0, flip := false, tile := false) -> void:
	var L := _len(wl)
	t0 = maxf(t0, 0.0)
	t1 = minf(t1, L)
	if t1 - t0 < 0.03 or y1 - y0 < 0.03:
		return
	var a: Vector2 = wl["a"]
	var dir: Vector2 = ((wl["b"] as Vector2) - a) / L
	var inn: Vector2 = wl["in"]
	var fy := float(wl["floor_y"])
	var o := inn * (OFF + lift)
	var p0 := a + dir * t0 + o
	var p1 := a + dir * t1 + o
	var n := Vector3(inn.x, 0, inn.y)
	var r: Rect2i = ITex.WEAR_CELLS[cell]
	var u0 := float(r.position.x) / 512.0
	var u1 := float(r.position.x + r.size.x) / 512.0
	var vt := float(r.position.y) / 512.0
	var vb := float(r.position.y + r.size.y) / 512.0
	if tile:
		# a repeating cell: keep one copy per ~1.4 m by splitting long bands
		var piece := 1.4
		var count := maxi(1, int(ceil((t1 - t0) / piece)))
		if count > 1:
			var step := (t1 - t0) / float(count)
			for i in count:
				_wall_quad(c, wl, t0 + step * i, t0 + step * (i + 1), y0, y1, cell, k, lift, flip, false)
			return
	if flip:
		var sw := vt
		vt = vb
		vb = sw
	_quad(c, [Vector3(p0.x, fy + y0, p0.y), Vector3(p1.x, fy + y0, p1.y), Vector3(p1.x, fy + y1, p1.y), Vector3(p0.x, fy + y1, p0.y)],
		[Vector2(u0, vb), Vector2(u1, vb), Vector2(u1, vt), Vector2(u0, vt)], n, k)


static func _quad(c: Dictionary, p: Array, uv: Array, n: Vector3, k: float) -> void:
	var col := Color(1, 1, 1, k)
	for i in [0, 2, 1, 0, 3, 2]:
		(c["v"] as Array).append(p[i])
		(c["n"] as Array).append(n)
		(c["uv"] as Array).append(uv[i])
		(c["col"] as Array).append(col)


## A taped flyer (opaque, lit like the room): `which` of the four in the atlas, tilted a little.
static func _flyer(c: Dictionary, wl: Dictionary, t: float, y: float, which: int, tilt: float) -> void:
	var L := _len(wl)
	var a: Vector2 = wl["a"]
	var dir: Vector2 = ((wl["b"] as Vector2) - a) / L
	var inn: Vector2 = wl["in"]
	var fy := float(wl["floor_y"])
	var base := a + dir * t + inn * (OFF + 0.005)
	var centre := Vector3(base.x, fy + y, base.y)
	var along := Vector3(dir.x, 0, dir.y)
	var hw := 0.15
	var hh := 0.21
	var right := along * cos(tilt) + Vector3.UP * sin(tilt)
	var up := Vector3.UP * cos(tilt) - along * sin(tilt)
	var u0 := float(which % 2) * 0.5
	var v0 := float(which / 2) * 0.5
	var p := [centre - right * hw - up * hh, centre + right * hw - up * hh, centre + right * hw + up * hh, centre - right * hw + up * hh]
	var uv := [Vector2(u0, v0 + 0.5), Vector2(u0 + 0.5, v0 + 0.5), Vector2(u0 + 0.5, v0), Vector2(u0, v0)]
	var n := Vector3(inn.x, 0, inn.y)
	# front faces wind clockwise seen from the room; `along` may point either way, so pick the order by the normal
	var order := [0, 2, 1, 0, 3, 2] if (p[1] - p[0]).cross(p[3] - p[0]).dot(n) < 0.0 else [0, 1, 2, 0, 2, 3]
	for i in order:
		(c["pv"] as Array).append(p[i])
		(c["pn"] as Array).append(n)
		(c["puv"] as Array).append(uv[i])


# --- floors and ceilings -------------------------------------------------------------------------

static func _floor_quad(c: Dictionary, centre: Vector3, ax: Vector3, half_a: float, half_b: float, cell: String, k: float, lift := 0.0) -> void:
	var bx := Vector3.UP.cross(ax).normalized()
	var y := Vector3(0, 0.004 + lift, 0)
	var r: Rect2i = ITex.WEAR_CELLS[cell]
	var u0 := float(r.position.x) / 512.0
	var u1 := float(r.position.x + r.size.x) / 512.0
	var vt := float(r.position.y) / 512.0
	var vb := float(r.position.y + r.size.y) / 512.0
	_quad(c, [centre + y - ax * half_a - bx * half_b, centre + y + ax * half_a - bx * half_b,
		centre + y + ax * half_a + bx * half_b, centre + y - ax * half_a + bx * half_b],
		[Vector2(u0, vb), Vector2(u1, vb), Vector2(u1, vt), Vector2(u0, vt)], Vector3.UP, k)


static func _floors(c: Dictionary) -> void:
	var lv := int(c["lv"])
	var rng: RandomNumberGenerator = c["rng"]
	var home: Dictionary = c["home"]
	var walls: Array = home["walls"]
	for wl in walls:
		var L := _len(wl)
		if L < 0.25:
			continue
		var a: Vector2 = wl["a"]
		var dir: Vector2 = ((wl["b"] as Vector2) - a) / L
		var inn: Vector2 = wl["in"]
		var fy := float(wl["floor_y"])
		# the shadow on the floor along the foot of the wall: a strip whose dark edge is at the wall
		var deep := 0.22
		var count := maxi(1, int(ceil(L / 1.4))) if OWN_AO else 0
		var step := L / float(maxi(count, 1))
		for i in count:
			var m := a + dir * (step * (float(i) + 0.5)) + inn * (deep * 0.5)
			var ao: float = [0.3, 0.42, 0.55][lv]
			# ax runs along the wall; the cell's bottom (dark) edge must face the wall: bx = UP x ax points to the
			# wall when ax = -dir rotated... pick the sign that puts the bottom edge against the wall
			var ax := Vector3(dir.x, 0, dir.y)
			if Vector3.UP.cross(ax).dot(Vector3(inn.x, 0, inn.y)) < 0.0:
				ax = -ax
			_floor_quad(c, Vector3(m.x, fy, m.y), ax, step * 0.5, deep * 0.5, "ao", ao)
		if lv >= 1 and L > 0.6:
			# scuffed floor along the wall: chair legs, boots
			var t := rng.randf_range(0.2, 0.8)
			while t < L - 0.4:
				var m2 := a + dir * t + inn * rng.randf_range(0.25, 0.5)
				var sz := rng.randf_range(0.35, 0.7) if lv == 2 else rng.randf_range(0.3, 0.45)
				_floor_quad(c, Vector3(m2.x, fy, m2.y), Vector3(dir.x, 0, dir.y), sz * 0.8, sz * 0.4, "blotch",
					0.8 if lv == 2 else 0.4, 0.0005)
				t += rng.randf_range(1.2, 2.4) if lv == 2 else rng.randf_range(2.2, 4.0)
	# doorways: two runs on one line with the same facing and a gap of 0.6..1.8 m between them
	var gaps: Array = []
	for i in walls.size():
		for j in walls.size():
			if i == j:
				continue
			var wa: Dictionary = walls[i]
			var wb: Dictionary = walls[j]
			if (wa["in"] as Vector2).dot(wb["in"]) < 0.99 or absf(float(wa["floor_y"]) - float(wb["floor_y"])) > 0.05:
				continue
			var g := (wa["b"] as Vector2).distance_to(wb["a"])
			var line := absf(((wb["a"] as Vector2) - (wa["b"] as Vector2)).dot(wa["in"]))
			if g > 0.6 and g < 1.8 and line < 0.02:
				gaps.append({"mid": ((wa["b"] as Vector2) + (wb["a"] as Vector2)) * 0.5, "in": wa["in"], "fy": wa["floor_y"], "w": g})
	if lv >= 1:
		for gp in gaps:
			var mid: Vector2 = gp["mid"]
			var inn2: Vector2 = gp["in"]
			for side: float in [1.0, -1.0]:
				var at := mid + inn2 * side * 0.45
				_floor_quad(c, Vector3(at.x, float(gp["fy"]), at.y), Vector3(inn2.x, 0, inn2.y), 0.55, float(gp["w"]) * 0.55,
					"blotch", 0.85 if lv == 2 else 0.35, 0.001)
	# the way in: worn from the spawn spot (just inside the door) toward the middle of its room
	if lv >= 1:
		var sp: Vector3 = home["spawn"]
		for room in home["rooms"]:
			if room.get("open", false) or room.get("platform", false):
				continue
			if absf(sp.x - float(room["x"])) > float(room["w"]) * 0.5 or absf(sp.z - float(room["z"])) > float(room["d"]) * 0.5:
				continue
			var ctr := Vector3(float(room["x"]), float(room["y"]), float(room["z"]))
			var to := Vector3(ctr.x - sp.x, 0, ctr.z - sp.z)
			var dist := to.length()
			if dist > 0.6:
				var ax2 := to / dist
				var run := minf(dist + 0.4, 3.2)
				var mid3 := Vector3(sp.x, float(room["y"]), sp.z) + ax2 * (run * 0.5 - 0.3)
				_floor_quad(c, mid3, ax2, run * 0.5, 0.45, "blotch", 0.7 if lv == 2 else 0.28, 0.0015)
			break


static func _ceilings(c: Dictionary) -> void:
	var lv := int(c["lv"])
	if lv < 2:
		return
	var rng: RandomNumberGenerator = c["rng"]
	var home: Dictionary = c["home"]
	for room in home["rooms"]:
		if room.get("open", false) or room.get("platform", false):
			continue
		var top := float(room["y"]) + float(room["h"]) - 0.012
		var w := float(room["w"])
		var d := float(room["d"])
		# water stains on the ceiling: one near a corner, one somewhere over the room
		for k in 2:
			var sz := rng.randf_range(0.7, 1.4)
			var x := float(room["x"]) + rng.randf_range(-0.5, 0.5) * maxf(w - sz, 0.0)
			var z := float(room["z"]) + rng.randf_range(-0.5, 0.5) * maxf(d - sz, 0.0)
			if k == 0:
				x = float(room["x"]) + signf(rng.randf() - 0.5) * maxf(w * 0.5 - sz * 0.45 - IN, 0.0)
				z = float(room["z"]) + signf(rng.randf() - 0.5) * maxf(d * 0.5 - sz * 0.45 - IN, 0.0)
			_floor_quad(c, Vector3(x, top - 0.004, z), Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU), sz * 0.5, sz * 0.4,
				"blotch", 0.8)


# --- services: conduit, cables, boxes, vents ---------------------------------------------------

## A wall's frame as fitout.gd draws it: x along (to the right seen from inside), y up from the floor, z into the room.
static func _frame(room: Dictionary, side: String) -> Dictionary:
	var x0 := float(room["x"]) - float(room["w"]) * 0.5
	var x1 := float(room["x"]) + float(room["w"]) * 0.5
	var z0 := float(room["z"]) - float(room["d"]) * 0.5
	var z1 := float(room["z"]) + float(room["d"]) * 0.5
	var mid: Vector3
	var inward: Vector3
	var ab: Vector3
	var length: float
	match side:
		"n":
			mid = Vector3(float(room["x"]), 0, z0); inward = Vector3(0, 0, 1); ab = Vector3(1, 0, 0); length = x1 - x0
		"s":
			mid = Vector3(float(room["x"]), 0, z1); inward = Vector3(0, 0, -1); ab = Vector3(1, 0, 0); length = x1 - x0
		"e":
			mid = Vector3(x1, 0, float(room["z"])); inward = Vector3(-1, 0, 0); ab = Vector3(0, 0, 1); length = z1 - z0
		_:
			mid = Vector3(x0, 0, float(room["z"])); inward = Vector3(1, 0, 0); ab = Vector3(0, 0, 1); length = z1 - z0
	var xa := Vector3.UP.cross(inward)
	var origin := mid + inward * IN + Vector3(0, float(room["y"]), 0)
	return {"xf": Transform3D(Basis(xa, Vector3.UP, inward), origin), "sign": xa.dot(ab), "len": length - IN * 2.0,
		"h": float(room["h"]), "inward": inward}


## Whether a solid wall run stands at frame point x (metres along) between heights y0..y1 (no doorway, no window).
static func _solid_at(c: Dictionary, fr: Dictionary, x: float, y0: float, y1: float) -> bool:
	var xf: Transform3D = fr["xf"]
	var p := xf * Vector3(x, 0, 0)
	var inward: Vector3 = fr["inward"]
	for wl in (c["home"] as Dictionary)["walls"]:
		var inn: Vector2 = wl["in"]
		if Vector2(inward.x, inward.z).dot(inn) < 0.99:
			continue
		var a: Vector2 = wl["a"]
		var L := _len(wl)
		if L < 0.1:
			continue
		var dir: Vector2 = ((wl["b"] as Vector2) - a) / L
		var q := Vector2(p.x, p.z) - a
		if absf(q.dot(inn)) > 0.03:
			continue
		var t := q.dot(dir)
		if t < 0.1 or t > L - 0.1:
			continue
		var ok := true
		for hole in wl["holes"]:
			if t > float(hole["t0"]) - 0.12 and t < float(hole["t1"]) + 0.12 and y1 > float(hole["y0"]) and y0 < float(hole["y1"]):
				ok = false
		if ok:
			return true
	return false


static func _services(c: Dictionary) -> void:
	var lv := int(c["lv"])
	var s: Shapes = c["s"]
	var home: Dictionary = c["home"]
	var spec: Dictionary = home["spec"]
	var style := str(c["style"])
	var rng: RandomNumberGenerator = c["rng"]
	var pipe := "steel" if lv == 2 else "enamel"
	var rooms: Array = spec["rooms"]
	for ri in rooms.size():
		var room: Dictionary = rooms[ri]
		if room.get("open", false) or room.get("platform", false):
			continue
		var H := float(room["h"])
		# fitout.gd puts a socket on the n and e walls at 0.3 of their length, 0.3 m up
		for side in ["n", "e"]:
			var fr := _frame(room, side)
			var u := float(fr["len"]) * 0.3 - float(fr["len"]) * 0.5
			if not _solid_at(c, fr, u, 0.0, H):
				continue
			s.xf = fr["xf"]
			if lv >= 1 and style != "deco":
				# surface conduit from the socket box up to the ceiling, a junction box under it
				s.cyl(pipe, Vector3(u, 0.36, 0.018), Vector3(u, H - 0.03, 0.018), 0.012, 0.012, 6, 0)
				for k in int((H - 0.4) / 0.7):
					s.cbox(pipe, Vector3(u, 0.6 + float(k) * 0.7, 0.012), Vector3(0.05, 0.018, 0.024), 0.003)
				s.cbox("enamel" if lv == 1 else "plastic", Vector3(u, H - 0.22, 0.03), Vector3(0.12, 0.12, 0.05), 0.006)
				s.cbox("dark", Vector3(u, H - 0.22, 0.056), Vector3(0.05, 0.012, 0.003), 0.0)
			if lv == 2:
				# an extension lead off the socket along the foot of the wall, ending in a power strip
				var dirn := 1.0 if u < 0.0 else -1.0
				var run := minf(rng.randf_range(0.9, 1.7), float(fr["len"]) * 0.5 - 0.2)
				if _solid_at(c, fr, u + dirn * run, 0.0, 0.3):
					s.cyl("rubber", Vector3(u + 0.04 * dirn, 0.3, 0.03), Vector3(u + 0.08 * dirn, 0.015, 0.06), 0.006, 0.006, 5, 0)
					s.cyl("rubber", Vector3(u + 0.08 * dirn, 0.008, 0.06), Vector3(u + dirn * run, 0.008, 0.07), 0.006, 0.006, 5, 0)
					s.cbox("plastic", Vector3(u + dirn * (run + 0.14), 0.02, 0.08), Vector3(0.28, 0.04, 0.06), 0.008)
					for k in 3:
						s.cbox("dark", Vector3(u + dirn * (run + 0.06 + float(k) * 0.07), 0.041, 0.08), Vector3(0.03, 0.003, 0.03), 0.0)
			elif lv == 0:
				# a second double socket and a data port beside it
				var m := "brass" if style == "deco" else "enamel"
				var u2 := u + 0.32
				if _solid_at(c, fr, u2, 0.0, 0.5):
					s.cbox(m, Vector3(u2, 0.3, 0.006), Vector3(0.14, 0.08, 0.012), 0.002)
					for e: float in [-0.03, 0.03]:
						s.cbox("dark", Vector3(u2 + e, 0.3, 0.013), Vector3(0.02, 0.03, 0.003), 0.0)
					s.cbox(m, Vector3(u2 + 0.16, 0.3, 0.006), Vector3(0.08, 0.08, 0.012), 0.002)
					s.cbox("dark", Vector3(u2 + 0.16, 0.3, 0.013), Vector3(0.03, 0.022, 0.003), 0.0)
		# elite: a linear air slot under the ceiling and an access panel on the w and s walls, a floor register
		if lv == 0:
			for side in ["s", "w"]:
				var fr2 := _frame(room, side)
				var L := float(fr2["len"])
				if L < 2.0:
					continue
				var u3 := L * 0.18
				var slot := minf(1.2, L * 0.3)
				if _solid_at(c, fr2, u3 - slot * 0.5, H - 0.4, H) and _solid_at(c, fr2, u3 + slot * 0.5, H - 0.4, H):
					s.xf = fr2["xf"]
					var trim := "brass" if style == "deco" else "steel"
					s.cbox(trim, Vector3(u3, H - 0.32, 0.006), Vector3(slot + 0.04, 0.09, 0.012), 0.002)
					s.cbox("dark", Vector3(u3, H - 0.32, 0.013), Vector3(slot, 0.05, 0.003), 0.0)
					for k in int(slot / 0.06):
						s.cbox(trim, Vector3(u3 - slot * 0.5 + 0.03 + float(k) * 0.06, H - 0.32, 0.015), Vector3(0.008, 0.05, 0.004), 0.0)
				var u4 := -L * 0.3
				if _solid_at(c, fr2, u4, 0.1, 0.8):
					s.xf = fr2["xf"]
					s.frame("steel" if style != "deco" else "bronze", Vector3(u4, 0.45, 0.004), 0.42, 0.42, 0.015, 0.008)
					s.cbox("dark", Vector3(u4 + 0.15, 0.45, 0.009), Vector3(0.012, 0.03, 0.004), 0.0)
			s.xf = Transform3D.IDENTITY
			var fx := float(room["x"]) - float(room["w"]) * 0.5 + 0.55
			var fz := float(room["z"]) + float(room["d"]) * 0.5 - 0.35
			s.frame_flat("steel" if style != "deco" else "brass", Vector3(fx, float(room["y"]) + 0.003, fz), 0.42, 0.18, 0.015, 0.006)
			for k in 8:
				s.cbox("dark", Vector3(fx - 0.17 + float(k) * 0.048, float(room["y"]) + 0.002, fz), Vector3(0.022, 0.003, 0.14), 0.0)
	# the entry: conduit up from the switch (fitout.gd: 0.85 m to the left of the door, 1.15 m up); a thermostat
	# panel in its place over the switch in the elite homes, which have no intercom
	var entry: Dictionary = spec.get("entry", {})
	if not entry.is_empty() and int(entry["room"]) < rooms.size():
		var room2: Dictionary = rooms[int(entry["room"])]
		var fr3 := _frame(room2, str(entry["side"]))
		var sx := float(entry.get("along", 0.0)) * float(fr3["sign"]) - 0.85
		var H2 := float(room2["h"])
		s.xf = fr3["xf"]
		if lv >= 1 and style != "deco" and _solid_at(c, fr3, sx, 1.1, H2):
			s.cyl(pipe, Vector3(sx, 1.53 if style in ["neo", "works"] else 1.22, 0.016), Vector3(sx, H2 - 0.03, 0.016), 0.011, 0.011, 6, 0)
		elif lv == 0 and _solid_at(c, fr3, sx, 1.3, 1.6):
			s.cbox("lacquer" if style == "deco" else "enamel", Vector3(sx, 1.45, 0.008), Vector3(0.09, 0.13, 0.016), 0.003)
			s.cbox("glow_cyan", Vector3(sx, 1.47, 0.017), Vector3(0.05, 0.03, 0.002), 0.0)
	s.xf = Transform3D.IDENTITY


# --- output --------------------------------------------------------------------------------------

static func _commit(c: Dictionary, mat_for: Callable) -> void:
	var home: Dictionary = c["home"]
	var root: Node3D = home["root"]
	var v := PackedVector3Array(c["v"])
	var tris := 0
	if not v.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(c["n"])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array(c["uv"])
		arr[Mesh.ARRAY_COLOR] = PackedColorArray(c["col"])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "wear_decals"
		mi.mesh = m
		mi.material_override = _mul()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		tris += v.size() / 3
	var pv := PackedVector3Array(c["pv"])
	if not pv.is_empty():
		var arr2 := []
		arr2.resize(Mesh.ARRAY_MAX)
		arr2[Mesh.ARRAY_VERTEX] = pv
		arr2[Mesh.ARRAY_NORMAL] = PackedVector3Array(c["pn"])
		arr2[Mesh.ARRAY_TEX_UV] = PackedVector2Array(c["puv"])
		var m2 := ArrayMesh.new()
		m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
		var mi2 := MeshInstance3D.new()
		mi2.name = "wear_flyers"
		mi2.mesh = m2
		mi2.material_override = _paper(home)
		root.add_child(mi2)
		tris += pv.size() / 3
	var s: Shapes = c["s"]
	var made: Array = s.commit(root, mat_for)
	for mi3 in made:
		mi3.name = "wear_" + str(mi3.get_meta("key"))
	home["wear_tris"] = tris + s.tris


static func _mul() -> ShaderMaterial:
	if _mul_mat != null:
		return _mul_mat
	var sh := Shader.new()
	sh.code = MUL_CODE
	_mul_mat = ShaderMaterial.new()
	_mul_mat.shader = sh
	_mul_mat.set_shader_parameter("atlas", ITex.get_tex("wear_atlas", "wear"))
	_mul_mat.render_priority = -1
	return _mul_mat


## The flyers' material: the room's own lights and ambient, like build.gd's poster art.
static func _paper(home: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", ITex.get_tex("wear_flyers", "flyers"))
	m.set_shader_parameter("tint", Color.WHITE)
	m.set_shader_parameter("emission", 0.0)
	m.set_shader_parameter("uv_scale", Vector2(1, 1))
	m.set_shader_parameter("fog_color", home["fog"])
	m.set_shader_parameter("fog_start", 28.0)
	m.set_shader_parameter("fog_length", 90.0)
	var amb: Color = home["spec"]["look"]["ambient"]
	m.set_shader_parameter("ambient", Vector3(amb.r, amb.g, amb.b))
	m.set_shader_parameter("light_pos", home["light_pos"])
	m.set_shader_parameter("light_col", home["light_col"])
	m.set_shader_parameter("light_count", home["light_n"])
	m.set_shader_parameter("light_radius", 16.0)
	return m
