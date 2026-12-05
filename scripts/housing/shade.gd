extends RefCounted
## Contact shadows and darkened corners for bought homes (5 Dec 2026; the user: props "look pasted on").
## Everything here is drawn with a multiply blend over what is already on screen, so it darkens whatever lies
## under it (lamp pools included) and never lights anything. No light nodes, no random numbers.
## - `build(home)` (from build.gd `make_home`): one mesh of soft gradient strips where floor meets wall, wall meets
##   ceiling and wall meets wall (cheap AO), and one MultiMesh of rounded-rect shadows for every footprint on a floor:
##   the bed, the fridge, the fit-out's floor pieces (home["blocked"] entries with `fit`).
## - `footprint(item)` (from build.gd `make_prop`): the shadow a catalogue piece casts, kept on the node as meta
##   "shade"; `sync(home)` (homes.gd, every frame inside a home) adds the visible props and show dressing to the
##   MultiMesh, so placed, moved, removed and wandering pieces keep their shadow and decorate mode's ghost has none.

const LIFT := 0.012          # shadows float this far over the floor (no depth fighting; legs below are darkened too)
const WALL_OFF := 0.006      # corner strips stand this far off the wall / ceiling
# Corner strips: [width in metres, darkness at the corner]
const FLOOR_EDGE := [0.5, 0.34]     # on the floor along each wall
const WALL_FOOT := [0.42, 0.3]      # on the wall over the floor
const WALL_HEAD := [0.38, 0.26]     # on the wall under the ceiling
const CEIL_EDGE := [0.45, 0.32]     # on the ceiling along each wall
const CORNER := [0.34, 0.26]        # up a wall where another wall meets it

static var _shadow_shader: Shader
static var _ao_shader: Shader
static var _quad: QuadMesh


static func _shaders() -> void:
	if _shadow_shader != null:
		return
	_shadow_shader = Shader.new()
	# INSTANCE_CUSTOM: total quad size (x, z) in metres, soft edge width, darkness.
	_shadow_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 v_c;
void vertex() {
	v_c = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 size = v_c.xy;
	float soft = max(v_c.z, 0.01);
	vec2 p = (UV - 0.5) * size;
	vec2 half_fp = max(size * 0.5 - soft, vec2(0.01));
	float r = min(min(half_fp.x, half_fp.y), 0.1);
	vec2 q = abs(p) - (half_fp - r);
	float sdf = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	// soft falloff outside the footprint, deepest just inside its edge (where the piece meets the floor)
	float a = 1.0 - smoothstep(-soft * 0.35, soft, sdf);
	a *= a;
	float contact = 1.0 - smoothstep(0.0, soft * 0.45, abs(sdf + soft * 0.08));
	float d = clamp(v_c.w * (0.82 * a + 0.3 * contact * a), 0.0, 0.85);
	ALBEDO = vec3(1.0 - d);
}
"""
	_ao_shader = Shader.new()
	# COLOR.r: darkness at the strip's dark edge; UV.x: 0 at that edge, 1 at the far edge.
	_ao_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
void fragment() {
	float t = clamp(UV.x, 0.0, 1.0);
	float f = 1.0 - t;
	ALBEDO = vec3(1.0 - COLOR.r * f * f * (0.6 + 0.4 * f));
}
"""
	_quad = QuadMesh.new()
	_quad.size = Vector2(1, 1)
	_quad.orientation = PlaneMesh.FACE_Y


## The shadow a catalogue piece casts: [w, d, darkness, soft], or [] for wall pieces and flat things (rugs, posters).
static func footprint(item: Dictionary) -> Array:
	if str(item.get("place", "floor")) == "wall":
		return []
	var h := float(item.get("h", 0.0))
	if bool(item.get("flat", false)) or h < 0.04:
		return []
	var w := float(item.get("w", 0.3))
	var d := float(item.get("d", 0.3))
	var cat := str(item.get("cat", ""))
	if cat == "plants" or cat == "lights":
		w *= 0.7      # leaves and shades spread wider than the pot or foot under them
		d *= 0.7
	var k := clampf(0.45 + h * 0.2, 0.45, 0.75)
	if str(item.get("place", "")) == "surface":
		k *= 0.8
	return [w, d, k, _soft(w, d)]


static func _soft(w: float, d: float) -> float:
	return clampf(0.07 + 0.14 * sqrt(w * d), 0.07, 0.26)


# --- build ------------------------------------------------------------------------------------

static func build(home: Dictionary) -> void:
	_shaders()
	var root: Node3D = home["root"]
	var ao := _ao_mesh(home)
	if ao != null:
		var mi := MeshInstance3D.new()
		mi.name = "shade_corners"
		mi.mesh = ao
		var m := ShaderMaterial.new()
		m.shader = _ao_shader
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	home["shade_static"] = _static_shadows(home)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "shade_contact"
	mmi.multimesh = mm
	var sm := ShaderMaterial.new()
	sm.shader = _shadow_shader
	mmi.material_override = sm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	home["shade_mm"] = mm
	home["shade_sig"] = -1.0
	sync(home)
	if OS.get_environment("LOWLIGHT_SHADE_STATS") != "":
		var tris := 0 if ao == null else ao.surface_get_array_len(0) / 3
		print("SHADE %s: corners %d triangles, %d static shadows (+2 draw calls, 2 mesh instances)" % [
			str(home["id"]), tris, (home["shade_static"] as Array).size()])


## Floor footprints that never move: the listing's bed and fridge and the fit-out's floor pieces.
## A footprint lying wholly inside another on the same floor is left out (the bar ledge round a counter).
static func _static_shadows(home: Dictionary) -> Array:
	var spec: Dictionary = home["spec"]
	var floors: Array = []
	for room in spec["rooms"]:
		floors.append(float(room["y"]))
	var rects: Array = []   # [x, z, w, d, y, k]
	if spec.has("bed"):
		var b: Dictionary = spec["bed"]
		var at: Vector3 = b["at"]
		var sw := int(round(fposmod(float(b.get("yaw", 0.0)), 360.0))) % 180 == 90
		var bw := float(b["w"])
		var bd := float(b["d"])
		rects.append([at.x, at.z, bd if sw else bw, bw if sw else bd, at.y, 0.7])
	if spec.has("fridge"):
		var f: Dictionary = spec["fridge"]
		var at: Vector3 = f["at"]
		var sw := int(round(fposmod(float(f.get("yaw", 0.0)), 360.0))) % 180 == 90
		rects.append([at.x, at.z, 0.7 if sw else 0.75, 0.75 if sw else 0.7, at.y, 0.72])
	for e in home["blocked"]:
		if not bool(e.get("fit", false)):
			continue
		var w := float(e["w"])
		var d := float(e["d"])
		var y := float(e["y"])
		var h := float(e["h"])
		if h < 0.05 or w * d > 14.0 or w < 0.05 or d < 0.05:
			continue
		var on_floor := false
		for fy in floors:
			if absf(y - float(fy)) < 0.07:
				on_floor = true
				y = float(fy)
				break
		if not on_floor:
			continue
		rects.append([float(e["x"]), float(e["z"]), w, d, y, clampf(0.42 + h * 0.15, 0.42, 0.68)])
	var out: Array = []
	for i in rects.size():
		var a: Array = rects[i]
		var inside := false
		for j in rects.size():
			if i == j:
				continue
			var b: Array = rects[j]
			if absf(float(a[4]) - float(b[4])) > 0.05:
				continue
			if _contains(b, a) and (not _contains(a, b) or j < i):
				inside = true
				break
		if not inside:
			out.append(a)
	return out


static func _contains(outer: Array, inner: Array) -> bool:
	return float(inner[0]) - float(inner[2]) * 0.5 >= float(outer[0]) - float(outer[2]) * 0.5 - 0.01 \
		and float(inner[0]) + float(inner[2]) * 0.5 <= float(outer[0]) + float(outer[2]) * 0.5 + 0.01 \
		and float(inner[1]) - float(inner[3]) * 0.5 >= float(outer[1]) - float(outer[3]) * 0.5 - 0.01 \
		and float(inner[1]) + float(inner[3]) * 0.5 <= float(outer[1]) + float(outer[3]) * 0.5 + 0.01


## Bring the MultiMesh up to date with the props and show dressing (cheap when nothing moved).
static func sync(home: Dictionary) -> void:
	var mm: MultiMesh = home.get("shade_mm")
	if mm == null:
		return
	var root: Node3D = home["root"]
	var nodes: Array = []
	nodes.append_array(home.get("props", []))
	nodes.append_array(home.get("show_nodes", []))
	var live: Array = []
	var sig := 0.0
	for n in nodes:
		if not is_instance_valid(n) or not (n as Node3D).visible or not n.is_inside_tree():
			continue
		var fp = n.get_meta("shade", [])
		if typeof(fp) != TYPE_ARRAY or (fp as Array).is_empty():
			continue
		live.append(n)
		var p: Vector3 = (n as Node3D).position
		sig += p.x * 1.31 + p.y * 7.7 + p.z * 0.73 + (n as Node3D).rotation.y * 3.1 + float(live.size()) * 0.001
	var stat: Array = home.get("shade_static", [])
	sig += float(live.size()) * 101.0
	if mm.instance_count == stat.size() + live.size() and is_equal_approx(sig, float(home.get("shade_sig", -1.0))):
		return
	home["shade_sig"] = sig
	mm.instance_count = stat.size() + live.size()
	var i := 0
	for r in stat:
		var soft := _soft(float(r[2]), float(r[3]))
		_put(mm, i, Vector3(float(r[0]), float(r[4]) + LIFT, float(r[1])), 0.0, float(r[2]), float(r[3]), soft, float(r[5]))
		i += 1
	for n in live:
		var fp: Array = n.get_meta("shade")
		var node := n as Node3D
		var p := node.position
		if node.get_parent() != root:
			p = root.to_local(node.global_position)
		_put(mm, i, Vector3(p.x, p.y + LIFT, p.z), node.rotation.y, float(fp[0]), float(fp[1]), float(fp[3]), float(fp[2]))
		i += 1


static func _put(mm: MultiMesh, i: int, at: Vector3, yaw: float, w: float, d: float, soft: float, k: float) -> void:
	var sx := w + soft * 2.0
	var sz := d + soft * 2.0
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, 1.0, sz))
	mm.set_instance_transform(i, Transform3D(basis, at))
	mm.set_instance_custom_data(i, Color(sx, sz, soft, k))


# --- corners ----------------------------------------------------------------------------------

## One mesh of gradient strips round every solid wall run (home["walls"] from build.gd `_wall_run`): on the floor
## and the wall where they meet, on the wall and the ceiling under it, and up the wall where another wall meets it.
## Window openings are left clear. Overlaps multiply, so corners come out darkest.
static func _ao_mesh(home: Dictionary) -> ArrayMesh:
	var walls: Array = home["walls"]
	if walls.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for wall in walls:
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var inn: Vector2 = wall["in"]
		var length := a.distance_to(b)
		if length < 0.1:
			continue
		var fy := float(wall["floor_y"])
		var cy := float(wall["ceil_y"])
		var hgt := cy - fy
		var dir := (b - a) / length
		var a3 := Vector3(a.x, 0, a.y)
		var dir3 := Vector3(dir.x, 0, dir.y)
		var in3 := Vector3(inn.x, 0, inn.y)
		var holes: Array = wall.get("holes", [])
		# floor along the wall (the wall is the dark edge)
		var fw := minf(float(FLOOR_EDGE[0]), hgt * 0.3)
		_flat(st, a3 + Vector3(0, fy + LIFT * 0.5, 0), dir3, in3, length, fw, float(FLOOR_EDGE[1]))
		count += 1
		# ceiling along the wall
		_flat(st, a3 + Vector3(0, cy - WALL_OFF, 0), dir3, in3, length, float(CEIL_EDGE[0]), float(CEIL_EDGE[1]))
		count += 1
		var face := a3 + in3 * WALL_OFF
		# wall foot (dark at the floor) and head (dark at the ceiling)
		count += _wall_band(st, face, dir3, fy, length, holes, 0.0, length, 0.0, float(WALL_FOOT[0]), "up", float(WALL_FOOT[1]))
		count += _wall_band(st, face, dir3, fy, length, holes, 0.0, length, hgt - float(WALL_HEAD[0]), hgt, "down", float(WALL_HEAD[1]))
		# up the wall at each end that meets another wall
		for end in [0, 1]:
			var p: Vector2 = a if end == 0 else b
			if not _meets_wall(walls, wall, p):
				continue
			var cw := minf(float(CORNER[0]), length * 0.4)
			if end == 0:
				count += _wall_band(st, face, dir3, fy, length, holes, 0.0, cw, 0.0, hgt, "right", float(CORNER[1]))
			else:
				count += _wall_band(st, face, dir3, fy, length, holes, length - cw, length, 0.0, hgt, "left", float(CORNER[1]))
	if count == 0:
		return null
	return st.commit()


## Does another wall run end (or pass) near p, at right angles to this one?
static func _meets_wall(walls: Array, wall: Dictionary, p: Vector2) -> bool:
	var inn: Vector2 = wall["in"]
	for other in walls:
		if other == wall:
			continue
		var oin: Vector2 = other["in"]
		if absf(oin.dot(inn)) > 0.2:
			continue
		if absf(float(other["floor_y"]) - float(wall["floor_y"])) > 0.1:
			continue
		var oa: Vector2 = other["a"]
		var ob: Vector2 = other["b"]
		var seg := ob - oa
		var t := clampf((p - oa).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
		if (oa + seg * t).distance_to(p) < 0.25:
			return true
	return false


## A horizontal strip from `start` along `dir3` (length) and into the room along `in3` (width): dark at `start`'s edge.
static func _flat(st: SurfaceTool, start: Vector3, dir3: Vector3, in3: Vector3, length: float, width: float, dark: float) -> void:
	var p0 := start
	var p1 := start + dir3 * length
	var p2 := p1 + in3 * width
	var p3 := p0 + in3 * width
	_quad_v(st, [p0, p1, p2, p3], [0.0, 0.0, 1.0, 1.0], dark)


## A strip on a wall face, in the wall's (t, y) frame: t along the wall from its start, y up from its floor.
## `dark_edge` names which edge of the rectangle is darkest. Window holes are cut out of it.
static func _wall_band(st: SurfaceTool, face: Vector3, dir3: Vector3, fy: float, _length: float, holes: Array,
		t0: float, t1: float, y0: float, y1: float, dark_edge: String, dark: float) -> int:
	if t1 - t0 < 0.02 or y1 - y0 < 0.02:
		return 0
	var marks: Array = [t0, t1]
	for h in holes:
		for k in ["t0", "t1"]:
			var v := float(h[k])
			if v > t0 and v < t1:
				marks.append(v)
	marks.sort()
	var n := 0
	for i in range(marks.size() - 1):
		var s0 := float(marks[i])
		var s1 := float(marks[i + 1])
		if s1 - s0 < 0.01:
			continue
		var mid := (s0 + s1) * 0.5
		var spans := [[y0, y1]]
		for h in holes:
			if float(h["t0"]) < mid and float(h["t1"]) > mid:
				spans = _cut(spans, float(h["y0"]), float(h["y1"]))
		for sp in spans:
			var ya := float(sp[0])
			var yb := float(sp[1])
			if yb - ya < 0.01:
				continue
			var pts := [
				face + dir3 * s0 + Vector3(0, fy + ya, 0),
				face + dir3 * s1 + Vector3(0, fy + ya, 0),
				face + dir3 * s1 + Vector3(0, fy + yb, 0),
				face + dir3 * s0 + Vector3(0, fy + yb, 0),
			]
			var u: Array
			match dark_edge:
				"up":      # dark at y0
					u = [_f(ya, y0, y1), _f(ya, y0, y1), _f(yb, y0, y1), _f(yb, y0, y1)]
				"down":    # dark at y1
					u = [_f(ya, y1, y0), _f(ya, y1, y0), _f(yb, y1, y0), _f(yb, y1, y0)]
				"right":   # dark at t0
					u = [_f(s0, t0, t1), _f(s1, t0, t1), _f(s1, t0, t1), _f(s0, t0, t1)]
				_:         # dark at t1
					u = [_f(s0, t1, t0), _f(s1, t1, t0), _f(s1, t1, t0), _f(s0, t1, t0)]
			_quad_v(st, pts, u, dark)
			n += 1
	return n


## 0 at `from`, 1 at `to`.
static func _f(v: float, from: float, to: float) -> float:
	return clampf((v - from) / (to - from), 0.0, 1.0)


static func _cut(spans: Array, c0: float, c1: float) -> Array:
	var out: Array = []
	for s in spans:
		var a := float(s[0])
		var b := float(s[1])
		if c1 <= a or c0 >= b:
			out.append([a, b])
			continue
		if c0 > a:
			out.append([a, c0])
		if c1 < b:
			out.append([c1, b])
	return out


static func _quad_v(st: SurfaceTool, p: Array, u: Array, dark: float) -> void:
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(dark, 0, 0, 1))
		st.set_uv(Vector2(float(u[idx]), 0.0))
		st.add_vertex(p[idx])
