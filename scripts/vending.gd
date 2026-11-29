extends RefCounted
## The vending machines: the user's three models (models/vending/vm<n>.res, baked by tools/bake_vending.gd from
## models/vending/src/) in their repainted skins (vm<n>_<skin>.res). The kit, the deck and the ward call `place`
## or `node` where they used to draw a box; which model and skin stands where comes from a hash of the spot, never
## from a shared RNG, so the city around them does not move.
##   1: drinks, three shelves, 1.09 m wide     2: drinks with a lit top sign, 1.14 m     3: hot food, 0.74 m
## A slot takes any model up to SPILL wider than it.
## Materials: island keys are the skin names ("vm1_red", ...), defined by stalls.gd from `keys()`.

const DIR := "res://models/vending/"
const SKINS := {1: ["red", "blue", "white"], 2: ["orange", "green", "white"], 3: ["grey", "white", "yellow"]}
const SPILL := 0.15

static var _cache := {}        # model -> {"pos", "nrm", "uv", "size", "mesh"}


static func keys() -> Array:
	var out := []
	for n in SKINS:
		for s in SKINS[n]:
			out.append("vm%d_%s" % [n, s])
	return out


static func texture(key: String) -> Texture2D:
	return load(DIR + key + ".res")


static func _model(n: int) -> Dictionary:
	if not _cache.has(n):
		var mesh: ArrayMesh = load(DIR + "vm%d.res" % n)
		var a := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array(range(v.size()))      # baked unindexed
		if a[Mesh.ARRAY_INDEX] != null:
			idx = a[Mesh.ARRAY_INDEX]
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var uv := PackedVector2Array()
		for i in idx:
			pos.append(v[i])
			nrm.append(a[Mesh.ARRAY_NORMAL][i])
			uv.append(a[Mesh.ARRAY_TEX_UV][i])
		_cache[n] = {"pos": pos, "nrm": nrm, "uv": uv, "size": mesh.get_meta("size"), "mesh": mesh}
	return _cache[n]


static func size(n: int) -> Vector3:
	return _model(n)["size"]


## The model and skin key for a machine at `p` in a slot `slot` metres wide.
static func choose(p: Vector3, slot: float) -> Array:
	var h := _hash(p)
	var fits := []
	for n in SKINS:
		if size(n).x <= slot + SPILL:
			fits.append(n)
	if fits.is_empty():
		fits = [3]
	var n: int = fits[h % fits.size()]
	var skins: Array = SKINS[n]
	return [n, "vm%d_%s" % [n, skins[(h / 7) % skins.size()]]]


static func _hash(p: Vector3) -> int:
	var x := roundi(p.x * 4.0)
	var y := roundi(p.y * 4.0)
	var z := roundi(p.z * 4.0)
	var h := (x * 73856093) ^ (y * 19349663) ^ (z * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16)) & 0x7fffffff


## Adds model `n` to a batch: standing at `foot`, its front facing `forward` (level).
static func stamp(st: SurfaceTool, n: int, foot: Vector3, forward: Vector3) -> void:
	var m := _model(n)
	var fwd := Vector3(forward.x, 0.0, forward.z).normalized()
	var b := Basis(-fwd.cross(Vector3.UP), Vector3.UP, fwd)    # model +Z (its front) -> forward
	var pos: PackedVector3Array = m["pos"]
	var nrm: PackedVector3Array = m["nrm"]
	var uv: PackedVector2Array = m["uv"]
	for i in pos.size():
		st.set_normal(b * nrm[i])
		st.set_uv(uv[i])
		st.add_vertex(foot + b * pos[i])


## A machine of its own (the ward): the mesh with a ps1 material from `world.mat`, and a solid box.
static func node(w: Node, parent: Node, foot: Vector3, forward: Vector3, slot: float) -> Node3D:
	var pick := choose(foot, slot)
	var m := _model(pick[0])
	var body := StaticBody3D.new()
	body.position = foot
	body.basis = Basis(-forward.cross(Vector3.UP).normalized(), Vector3.UP, forward.normalized())
	var mi := MeshInstance3D.new()
	mi.mesh = m["mesh"]
	mi.material_override = w.mat(texture(pick[1]))
	body.add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = m["size"]
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, shape.size.y / 2.0, 0)
	body.add_child(cs)
	parent.add_child(body)
	return body
