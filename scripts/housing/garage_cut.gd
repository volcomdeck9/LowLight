extends RefCounted
## Cuts a garage's recess into the building it stands in (detail round 3, 1 Dec 2026: the portal used to be a box
## built 2.6 m out over the pavement). Two jobs, both done once at load, after the garages are placed:
## - `meshes`: every static scenery mesh crossing a recess loses the part inside it (triangles clipped against the
##   recess's six planes; the pieces outside keep their UVs, normals and colours by interpolation). The building's face,
##   the ground floor's piers, infill, sills and steps in front of the door all open up; garages.gd builds the recess's
##   own walls, roof, floor and back in the hole.
## - `solids`: every box collision shape crossing a recess is replaced by the pieces of it outside the recess (box minus
##   box, up to six), so a car can drive in. Shapes that are not boxes, or boxes turned against the wall, are left and
##   reported (push_warning).
## A recess is {"o": wall-face point at floor level, "n": out, "t": across, "half": half width, "y0", "y1": heights
## above o, "d0", "d1": depth range along n (negative is into the building)}. No random numbers.

const EPS := 0.002


static func _planes(r: Dictionary, xf: Transform3D) -> Array:
	# Outward planes of the recess in a mesh's local space (point inside when every distance is <= 0).
	var o: Vector3 = r["o"]
	var n: Vector3 = r["n"]
	var t: Vector3 = r["t"]
	var world: Array = [
		Plane(t, o.dot(t) + float(r["half"])),
		Plane(-t, -o.dot(t) + float(r["half"])),
		Plane(Vector3.UP, o.y + float(r["y1"])),
		Plane(Vector3.DOWN, -(o.y + float(r["y0"]))),
		Plane(n, o.dot(n) + float(r["d1"])),
		Plane(-n, -o.dot(n) - float(r["d0"])),
	]
	var inv := xf.affine_inverse()
	var out: Array = []
	for p: Plane in world:
		out.append(inv * p)
	return out


static func _corners(r: Dictionary) -> AABB:
	var o: Vector3 = r["o"]
	var n: Vector3 = r["n"]
	var t: Vector3 = r["t"]
	var box := AABB(o, Vector3.ZERO)
	for s in [-1.0, 1.0]:
		for d in [r["d0"], r["d1"]]:
			for y in [r["y0"], r["y1"]]:
				box = box.expand(o + t * float(r["half"]) * s + n * float(d) + Vector3(0, float(y), 0))
	return box


## Clips every mesh under `root` that crosses a recess. `skip` is a node whose subtree is left alone (the garages'
## own pieces). Returns the number of meshes changed.
static func meshes(root: Node, recesses: Array, skip: Array) -> int:
	if recesses.is_empty():
		return 0
	var boxes: Array = []
	for r: Dictionary in recesses:
		boxes.append(_corners(r).grow(0.05))
	var found: Array = []
	_collect(root, skip, found)
	var changed := 0
	for mi: MeshInstance3D in found:
		var gb: AABB = mi.global_transform * mi.get_aabb()
		var mine: Array = []
		for i in recesses.size():
			if gb.intersects(boxes[i]):
				mine.append(recesses[i])
		if mine.is_empty():
			continue
		if _cut_mesh(mi, mine):
			changed += 1
	return changed


static func _collect(n: Node, skip: Array, out: Array) -> void:
	if skip.has(n):
		return
	if n is CharacterBody3D or n is RigidBody3D or n is Skeleton3D or n is VehicleBody3D:
		return
	if n is MeshInstance3D and (n.mesh is ArrayMesh or n.mesh is PrimitiveMesh) and n.visible:
		out.append(n)
	for c in n.get_children():
		_collect(c, skip, out)


static func _cut_mesh(mi: MeshInstance3D, recesses: Array) -> bool:
	var src: Mesh = mi.mesh
	if src is PrimitiveMesh:     # world.box's walls (the ward's towers): made into a plain mesh first
		var prim := src as PrimitiveMesh
		var plain := ArrayMesh.new()
		plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prim.get_mesh_arrays())
		plain.surface_set_material(0, prim.material)
		src = plain
	var xf := mi.global_transform
	var sets: Array = []        # per recess: planes, local AABB
	for r: Dictionary in recesses:
		var planes := _planes(r, xf)
		sets.append([planes, (xf.affine_inverse() * _corners(r)).grow(EPS)])
	var out := ArrayMesh.new()
	var any := false
	for s in src.get_surface_count():
		var arrays: Array = src.surface_get_arrays(s)
		if src.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			out.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays)
			out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
			continue
		var cut := _cut_arrays(arrays, sets)
		if cut.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		else:
			any = true
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cut)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	if any:
		out.resource_name = src.resource_name
		mi.mesh = out
	return any


## Returns the arrays with the recesses cut out, or [] if no triangle meets one.
static func _cut_arrays(arrays: Array, sets: Array) -> Array:
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tri_n := (idx.size() if not idx.is_empty() else verts.size()) / 3
	var hit := PackedInt32Array()
	for k in tri_n:
		var a: Vector3
		var b: Vector3
		var c: Vector3
		if idx.is_empty():
			a = verts[k * 3]
			b = verts[k * 3 + 1]
			c = verts[k * 3 + 2]
		else:
			a = verts[idx[k * 3]]
			b = verts[idx[k * 3 + 1]]
			c = verts[idx[k * 3 + 2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		for st: Array in sets:
			var box: AABB = st[1]
			if hi.x < box.position.x or lo.x > box.end.x or hi.y < box.position.y or lo.y > box.end.y \
					or hi.z < box.position.z or lo.z > box.end.z:
				continue
			hit.append(k)
			break
	if hit.is_empty():
		return []
	# Which attribute arrays are present (interpolated per vertex); everything else is dropped.
	var keys: Array = [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]
	var have: Array = []
	for key: int in keys:
		if arrays[key] != null and (arrays[key] as Variant).size() > 0:
			have.append(key)
	# De-index: the output is plain triangles.
	var cols: Dictionary = {}
	for key: int in have:
		var src = arrays[key]
		if idx.is_empty():
			cols[key] = src
		else:
			var flat = src.duplicate()
			flat.resize(idx.size())
			for i in idx.size():
				flat[i] = src[idx[i]]
			cols[key] = flat
	var res: Dictionary = {}
	for key: int in have:
		res[key] = (cols[key] as Variant).duplicate()
		res[key].resize(0)
	var at := 0
	var changed := false
	for k: int in hit:
		# Copy the untouched run before this triangle.
		if k * 3 > at:
			for key: int in have:
				res[key].append_array(cols[key].slice(at, k * 3))
		at = k * 3 + 3
		var poly: Array = []
		for j in 3:
			var v: Array = []
			for key: int in have:
				v.append(cols[key][k * 3 + j])
			poly.append(v)
		var pieces: Array = [poly]
		for st: Array in sets:
			var next: Array = []
			for p: Array in pieces:
				next.append_array(_subtract(p, st[0]))
			pieces = next
		if pieces.size() != 1 or pieces[0] != poly:
			changed = true
		for p: Array in pieces:
			for i in range(1, p.size() - 1):
				for v: Array in [p[0], p[i], p[i + 1]]:
					for h in have.size():
						res[have[h]].append(v[h])
	if not changed:
		return []
	var total: int = verts.size() if idx.is_empty() else idx.size()
	if at < total:
		for key: int in have:
			res[key].append_array(cols[key].slice(at, total))
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for key: int in have:
		out[key] = res[key]
	return out


## The parts of a convex polygon outside the convex region bounded by `planes` (outward); each a convex polygon.
static func _subtract(poly: Array, planes: Array) -> Array:
	var keep: Array = []
	var rest := poly
	for pl: Plane in planes:
		var dists: Array = []
		var all_in := true
		var all_out := true
		for v: Array in rest:
			var d: float = pl.distance_to(v[0])
			dists.append(d)
			if d > EPS:
				all_in = false
			if d < -EPS:
				all_out = false
		if all_out:
			keep.append(rest)
			return keep
		if all_in:
			continue
		keep.append(_clip(rest, dists, 1.0))
		rest = _clip(rest, dists, -1.0)
		if rest.size() < 3:
			return keep
	return keep          # what is left of `rest` is inside: dropped


## The part of the polygon on one side of a plane (side 1: distance >= 0, side -1: <= 0).
static func _clip(poly: Array, dists: Array, side: float) -> Array:
	var out: Array = []
	var n := poly.size()
	for i in n:
		var a: Array = poly[i]
		var b: Array = poly[(i + 1) % n]
		var da: float = dists[i] * side
		var db: float = dists[(i + 1) % n] * side
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			var f := da / (da - db)
			var v: Array = []
			for h in a.size():
				v.append(_mix(a[h], b[h], f))
			out.append(v)
	return out


static func _mix(a, b, f: float):
	if a is Vector3:
		return (a as Vector3).lerp(b, f)
	if a is Vector2:
		return (a as Vector2).lerp(b, f)
	if a is Color:
		return (a as Color).lerp(b, f)
	return a


## Replaces every box collision shape crossing a recess (between `y0` - 0.06 and `y1`, depth `d0`..`d1`: a box found
## there is cut a little under the floor, so no lip is left for a car to catch on) by its pieces outside it. Returns [shapes replaced, shapes left (not boxes or turned)].
static func solids(space: PhysicsDirectSpaceState3D, recesses: Array) -> Array:
	var replaced := 0
	var left := 0
	for r: Dictionary in recesses:
		var o: Vector3 = r["o"]
		var n: Vector3 = r["n"]
		var t: Vector3 = r["t"]
		var shape := BoxShape3D.new()
		var depth: float = float(r["d1"]) - float(r["d0"])
		var high: float = float(r["y1"]) - float(r["y0"])
		shape.size = Vector3(float(r["half"]) * 2.0 - 0.1, high - 0.3, depth - 0.1)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(t, Vector3.UP, n), o + n * ((float(r["d0"]) + float(r["d1"])) / 2.0)
			+ Vector3(0, (float(r["y0"]) + float(r["y1"])) / 2.0, 0))
		q.collision_mask = 1
		var cut := AABB(Vector3.ZERO, Vector3.ZERO)
		var first := true
		for s in [-1.0, 1.0]:
			for d in [r["d0"], r["d1"]]:
				for y in [float(r["y0"]) - 0.06, r["y1"]]:
					var p: Vector3 = o + t * float(r["half"]) * s + n * float(d) + Vector3(0, float(y), 0)
					if first:
						cut = AABB(p, Vector3.ZERO)
						first = false
					else:
						cut = cut.expand(p)
		var seen := {}
		for hit: Dictionary in space.intersect_shape(q, 32):
			var body = hit["collider"]
			if not (body is StaticBody3D):
				continue
			var owner_id: int = body.shape_find_owner(hit["shape"])
			var cs = body.shape_owner_get_owner(owner_id)
			if not (cs is CollisionShape3D) or seen.has(cs) or (cs as CollisionShape3D).disabled:
				continue
			seen[cs] = true
			if not ((cs as CollisionShape3D).shape is BoxShape3D):
				left += 1
				push_warning("Garage cut: a %s in the recess at %s was left" % [(cs as CollisionShape3D).shape.get_class(), str(o)])
				continue
			var gx: Transform3D = (cs as CollisionShape3D).global_transform
			var b := gx.basis.orthonormalized()
			# The box must be square to the recess (world axes in the city, Kiln's turned grid there): every axis of
			# the box along t, up or n.
			var aligned := true
			for axis in 3:
				var v: Vector3 = b[axis]
				if absf(v.dot(t)) < 0.999 and absf(v.y) < 0.999 and absf(v.dot(n)) < 0.999:
					aligned = false
			if not aligned:
				left += 1
				push_warning("Garage cut: a turned box in the recess at %s was left" % str(o))
				continue
			# Work in the box's own frame: the recess's corners there make an axis-aligned box too.
			var frame := Transform3D(b, gx.origin)
			var inv := frame.affine_inverse()
			var cut_l := AABB(inv * _corner(r, 0.0, 0.0, 0.0), Vector3.ZERO)
			for cx in [0.0, 1.0]:
				for cy in [0.0, 1.0]:
					for cz in [0.0, 1.0]:
						cut_l = cut_l.expand(inv * _corner(r, cx, cy, cz))
			var size: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size * gx.basis.get_scale()
			var whole := AABB(-size / 2.0, size)
			var parts := _minus(whole, cut_l)
			var parent: Node = (cs as CollisionShape3D).get_parent()
			var pinv: Transform3D = (parent as Node3D).global_transform.affine_inverse()
			for part: AABB in parts:
				var piece := CollisionShape3D.new()
				var ps := BoxShape3D.new()
				ps.size = part.size
				piece.shape = ps
				parent.add_child(piece)
				piece.transform = pinv * Transform3D(b, frame * part.get_center())
			(cs as CollisionShape3D).disabled = true
			replaced += 1
	return [replaced, left]


## A corner of the collision cut of recess `r` (each of cx, cy, cz 0 or 1: side, height, depth).
static func _corner(r: Dictionary, cx: float, cy: float, cz: float) -> Vector3:
	var o: Vector3 = r["o"]
	var y: float = lerpf(float(r["y0"]) - 0.06, float(r["y1"]), cy)
	var d: float = lerpf(float(r["d0"]), float(r["d1"]), cz)
	return o + (r["t"] as Vector3) * float(r["half"]) * (cx * 2.0 - 1.0) + (r["n"] as Vector3) * d + Vector3(0, y, 0)


## Box `a` minus box `b` (both axis-aligned, world space): up to six boxes.
static func _minus(a: AABB, b: AABB) -> Array:
	var i := a.intersection(b)
	if i.size.x <= 0.0 or i.size.y <= 0.0 or i.size.z <= 0.0:
		return [a]
	var out: Array = []
	var rest := a
	for axis in 3:
		var lo: float = rest.position[axis]
		var hi: float = rest.end[axis]
		if i.position[axis] - lo > 0.01:
			var p := rest
			p.size[axis] = i.position[axis] - lo
			out.append(p)
		if hi - i.end[axis] > 0.01:
			var p := rest
			p.position[axis] = i.end[axis]
			p.size[axis] = hi - i.end[axis]
			out.append(p)
		rest.position[axis] = i.position[axis]
		rest.size[axis] = i.size[axis]
	return out
