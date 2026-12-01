extends SceneTree
## Bakes the street people (scripts/people.gd) from the Ink Ribbon "PSX Rigged Character Bases" pack
## (bought by the user, 30 Nov 2026; sources in models/people/src/, not imported by Godot: .gdignore).
##   godot --headless --path . -s res://tools/bake_people.gd
## Writes:
##   models/people/bodies/<id>.scn  one per rigged body in BODIES: the skeleton (bone names with ":" made "_",
##                                  so Mixamo bones read "mixamorig_Hips" like models/anims' clips), the body
##                                  mesh (the pack's own bald head mesh is left out) and an empty AnimationPlayer.
##   models/people/heads/<id>.res   every head in src/heads/ as one mesh in a shared frame: metres, Y up, the
##                                  pack's own placement (all heads share it: origin at the base of the neck).
##   models/people/catalogue.tres   what people.gd picks from: bodies (sex, outfits, head bone, where a head sits
##                                  on that bone), heads per sex, faces and outfits with their measured skin tone.
## Bodies: the pack's base meshes rigged in Mixamo by the user, FBX with skin, in src/bodies/. A missing file is
## skipped with a note, so the rest still bakes. LOWLIGHT_PEOPLE_TEST=<file in src/bodies/> bakes that one too as
## "test" (any rig: for checking the head fit only; walk clips need Mixamo bone names).

const SRC := "res://models/people/src/"
const OUT := "res://models/people/"

## id -> [source FBX in src/bodies/, sex, outfits (models/people/outfits/<id>.png)]
const BODIES := {
	"m_pants": ["m_pants.fbx", "m", ["m_pants1", "m_pants2", "m_pants3", "m_pants4", "m_pants5", "m_pants6",
		"m_pants7", "m_pants8", "m_guard", "m_scrubs1", "m_scrubs2", "m_scrubs3"]],
	"m_shorts": ["m_shorts.fbx", "m", ["m_shorts1", "m_shorts2", "m_shorts3", "m_shorts4", "m_shorts5",
		"m_shorts6", "m_shorts7"]],
	"f_pants": ["f_pants.fbx", "f", ["f_scrubs1", "f_scrubs2", "f_scrubs3", "f_scrubs4"]],
	"f_skirt": ["f_skirt.fbx", "f", ["f_skirt1", "f_skirt2", "f_skirt3", "f_skirt4", "f_skirt5", "f_skirt6",
		"f_skirt7", "f_skirt8", "f_skirt9", "f_skirt10", "f_skirt11", "f_flight"]],
}

var _heads := {}   # id -> [mesh, sex, AABB]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "bodies"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "heads"))
	var cat := {"bodies": {}, "heads": {"m": [], "f": []}, "faces": {"m": [], "f": []}, "outfits": {}}
	for f in _files(SRC + "heads", ".fbx"):
		var id := f.get_basename()
		var mesh := _bake_head(SRC + "heads/" + f)
		if mesh == null:
			continue
		var sex := id.substr(0, 1)
		_heads[id] = [mesh, sex, mesh.get_aabb()]
		var path := OUT + "heads/" + id + ".res"
		print("head %s: %d verts, %s, saved %d" % [id, _verts(mesh), mesh.get_aabb().size, ResourceSaver.save(mesh, path)])
		cat["heads"][sex].append(path)
	for f in _files(OUT + "faces", ".png"):
		var sex := f.substr(0, 1)
		cat["faces"][sex].append({"path": OUT + "faces/" + f, "tone": _face_tone(OUT + "faces/" + f)})
	var bodies := BODIES.duplicate()
	var test := OS.get_environment("LOWLIGHT_PEOPLE_TEST")
	if test != "":
		bodies["test"] = [test, "m", BODIES["m_pants"][2]]
	for id in bodies:
		var row: Array = bodies[id]
		var info := _bake_body(id, row[0], row[1])
		if info.is_empty():
			continue
		info["outfits"] = row[2]
		var hands: PackedVector2Array = info["hands"]
		info.erase("hands")
		cat["bodies"][id] = info
		for o in row[2]:
			cat["outfits"][o] = {"path": OUT + "outfits/" + o + ".png", "tone": _outfit_tone(OUT + "outfits/" + o + ".png", hands)}
	var res := Resource.new()
	res.set_meta("people", cat)
	print("catalogue: %d bodies, %d+%d heads, %d+%d faces, %d outfits, saved %d" % [cat["bodies"].size(),
		cat["heads"]["m"].size(), cat["heads"]["f"].size(), cat["faces"]["m"].size(), cat["faces"]["f"].size(),
		cat["outfits"].size(), ResourceSaver.save(res, OUT + "catalogue.tres")])
	quit()


func _files(dir: String, ext: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(f)
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


func _load(path: String) -> Node:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_DISCARD_TEXTURES   # textures come from models/people/
	if doc.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	return doc.generate_scene(state)


## Transform of `n` relative to `root` (the nodes are not in a tree, so no global_transform).
func _xf(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _verts(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n


## One head mesh with its node's placement folded into the vertices.
func _bake_head(path: String) -> ArrayMesh:
	var root := _load(path)
	if root == null:
		push_error("cannot read " + path)
		return null
	var out: ArrayMesh = null
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		out = _moved((mi as MeshInstance3D).mesh, _xf(mi, root))
		break
	root.free()
	return out


func _moved(mesh: Mesh, t: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] = t * v[i]
		a[Mesh.ARRAY_VERTEX] = v
		if a[Mesh.ARRAY_NORMAL] != null:
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in n.size():
				n[i] = (t.basis * n[i]).normalized()
			a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## Bounds of a mesh's vertices after a transform.
func _box(mesh: Mesh, t: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	for s in mesh.get_surface_count():
		for p in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var q: Vector3 = t * p
			if first:
				box = AABB(q, Vector3.ZERO)
				first = false
			else:
				box = box.expand(q)
	return box


## Bounds of a skinned mesh in its rest pose, in body space: each vertex through its bones' rest and bind poses.
func _rest_box(mi: MeshInstance3D, skel: Skeleton3D, skel_xf: Transform3D) -> AABB:
	var skin := mi.skin
	if skin == null:
		return _box(mi.mesh, _xf(mi, skel.get_parent()))
	var bind := []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skel.find_bone(String(skin.get_bind_name(i)).replace(":", "_"))
		bind.append(skel_xf * skel.get_bone_global_rest(maxi(bone, 0)) * skin.get_bind_pose(i))
	var box := AABB()
	var first := true
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / maxi(v.size(), 1)
		for i in v.size():
			var p := Vector3.ZERO
			var wsum := 0.0
			for j in per:
				var w := weights[i * per + j]
				if w > 0.0:
					p += (bind[bones[i * per + j]] as Transform3D) * v[i] * w
					wsum += w
			p = p / wsum if wsum > 0.0 else skel_xf * v[i]
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box


func _bake_body(id: String, file: String, sex: String) -> Dictionary:
	var path := SRC + "bodies/" + file
	if not FileAccess.file_exists(path):
		print("body %s: no %s yet, skipped" % [id, file])
		return {}
	var src := _load(path)
	if src == null:
		push_error("cannot read " + path)
		return {}
	var skels := src.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		push_error(file + " has no skeleton (rig it in Mixamo first)")
		src.free()
		return {}
	var skel: Skeleton3D = skels[0]
	for b in skel.get_bone_count():
		skel.set_bone_name(b, skel.get_bone_name(b).replace(":", "_"))
	var skel_xf := _xf(skel, src)   # skeleton space -> body space (Y up)
	# The body is the mesh with the most vertices; the pack's own head is the one standing highest of the rest.
	# Bounds are taken from the skinned rest pose (the mesh nodes' own transforms mean nothing under a skin).
	var meshes: Array = []
	for mi in skel.find_children("*", "MeshInstance3D", true, false):
		meshes.append([mi, _rest_box(mi, skel, skel_xf), _verts((mi as MeshInstance3D).mesh)])
	if meshes.size() < 2:
		push_error(file + ": expected a body and a head mesh, found %d" % meshes.size())
		src.free()
		return {}
	meshes.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var keep: MeshInstance3D = meshes[0][0]
	var rest := meshes.slice(1)
	rest.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as AABB).get_center().y > (b[1] as AABB).get_center().y)
	var old_head: AABB = rest[0][1]
	var head_bone := -1
	for name in ["mixamorig_Head", "head", "Head"]:
		head_bone = skel.find_bone(name)
		if head_bone >= 0:
			break
	if head_bone < 0:
		push_error(file + ": no head bone")
		src.free()
		return {}
	# Every head of this sex shares one frame, so one fit serves them all: the head nearest the pack's own
	# in width and depth is centred on it across and front to back, and stood on its bottom.
	var ref := ""
	var best := INF
	for h in _heads:
		if _heads[h][1] != sex:
			continue
		var hb: AABB = _heads[h][2]
		var d := absf(hb.size.x - old_head.size.x) + absf(hb.size.z - old_head.size.z) + absf(hb.size.y - old_head.size.y)
		if d < best:
			best = d
			ref = h
	var rb: AABB = _heads[ref][2]
	var shift := Vector3(old_head.get_center().x - rb.get_center().x, old_head.position.y - rb.position.y,
		old_head.get_center().z - rb.get_center().z)
	var bone_body := skel_xf * skel.get_bone_global_rest(head_bone)
	var head_on_bone := bone_body.affine_inverse() * Transform3D(Basis.IDENTITY, shift)

	# The baked scene: Body -> Skeleton3D (placed in body space) -> body mesh, plus an AnimationPlayer.
	var body := Node3D.new()
	body.name = "Body"
	var hands := _hand_uvs(keep, skel)
	var mesh_xf := skel_xf.affine_inverse() * _xf(keep, src)
	var tris := 0
	for s in keep.mesh.get_surface_count():
		var a := keep.mesh.surface_get_arrays(s)
		tris += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	keep.get_parent().remove_child(keep)
	skel.get_parent().remove_child(skel)
	for c in skel.get_children():
		skel.remove_child(c)
		c.queue_free()
	skel.name = "Skeleton3D"
	skel.transform = skel_xf
	body.add_child(skel)
	keep.name = "body"
	keep.transform = mesh_xf
	keep.skeleton = NodePath("..")
	skel.add_child(keep)
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	anim.add_animation_library("", AnimationLibrary.new())
	body.add_child(anim)
	for n in [skel, keep, anim]:
		n.owner = body
	var scene := PackedScene.new()
	scene.pack(body)
	var out := OUT + "bodies/" + id + ".scn"
	var err := ResourceSaver.save(scene, out)
	var feet := INF
	var top := -INF
	for b in skel.get_bone_count():
		var y := (skel_xf * skel.get_bone_global_rest(b)).origin.y
		feet = minf(feet, y)
		top = maxf(top, y)
	print("  %d hand UVs" % hands.size())
	print("body %s <- %s: %d bones, %d triangles, bones %.2f..%.2f m, head fit from %s %s, saved %d" % [id, file,
		skel.get_bone_count(), tris, feet, top, ref, shift, err])
	var bone_name := skel.get_bone_name(head_bone)
	body.free()
	src.free()
	return {"sex": sex, "scene": out, "head_bone": bone_name, "head": head_on_bone, "hands": hands}


## UVs of the vertices the hands carry (weighted mostly to a hand or finger bone): every outfit paints its
## skin there, so that is where its skin tone is read.
func _hand_uvs(mi: MeshInstance3D, skel: Skeleton3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var skin := mi.skin
	if skin == null:
		return out
	var is_hand := []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		var name := skel.get_bone_name(bone) if bone >= 0 else String(skin.get_bind_name(i)).replace(":", "_")
		is_hand.append(name.contains("Hand"))
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / maxi(uv.size(), 1)
		for i in uv.size():
			var w := 0.0
			for j in per:
				if is_hand[bones[i * per + j]]:
					w += weights[i * per + j]
			if w > 0.6:
				out.append(uv[i])
	return out


## Skin tone of a face texture: the cheeks below the eyes on both sides.
func _face_tone(path: String) -> Color:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.resize(64, 64)
	var px: Array[Color] = []
	for r in [Rect2i(17, 34, 7, 6), Rect2i(40, 34, 7, 6)]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				px.append(img.get_pixel(x, y))
	return _median(px)


## Skin tone of an outfit texture: what it paints on the hands (`hands`: their UVs on this body), the
## middle half by brightness. Without hand UVs, the median of its skin-coloured pixels.
func _outfit_tone(path: String, hands: PackedVector2Array) -> Color:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.resize(128, 128)
	var px: Array[Color] = []
	for uv in hands:
		var c := img.get_pixel(clampi(int(uv.x * 128.0), 0, 127), clampi(int(uv.y * 128.0), 0, 127))
		if c.v > 0.08:
			px.append(c)
	if px.size() >= 8:
		return _median(px)
	for y in 128:
		for x in 128:
			var c := img.get_pixel(x, y)
			if c.v > 0.12 and c.v < 0.97 and c.s > 0.18 and c.s < 0.7 and (c.h < 0.11 or c.h > 0.97):
				px.append(c)
	if px.size() < 20:
		return Color(0.75, 0.55, 0.45)
	return _median(px)


func _median(px: Array[Color]) -> Color:
	px.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var lo := px.size() / 4
	var hi := maxi(lo + 1, px.size() * 3 / 4)
	var sum := Color(0, 0, 0)
	for i in range(lo, hi):
		sum += px[i]
	return Color(sum.r / (hi - lo), sum.g / (hi - lo), sum.b / (hi - lo))
