extends SceneTree
## Puts a new body on the player: rebuilds models/hero.scn around a rigged model on the
## Mixamo skeleton (bone names "mixamorig_*", as Meshy and Mixamo export them), keeping every
## clip the current hero.scn has.
##
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/swap_hero.gd
##
## What it does:
## - Stands the model on the floor. Meshy puts the origin at the hips; the skinned mesh is
##   measured in its rest pose and the skeleton is raised so the soles sit at y = 0.
## - Moves the mesh into the skeleton's rest space (metres, Y-up) with plain bind poses, so its
##   bounds are real (the FBX stores it in centimetre bind space with a tiny box).
## - Paints it with tools/hero_paint.gd (rules for face, hair, shades and skin; the reference
##   picture only for the folds and piping on the front of the clothes).
## - Retargets every clip: each bone's turn away from its rest pose, in the scene's space, is
##   carried over to the new bone (the two rigs both rest in an A pose); the hips' movement is
##   scaled by the ratio of hip heights, and so are the "speed" and "travel" metas.
## The sources (the FBX and the picture) are kept in the repo: models/hero_src/, tools/ref/.
##
## From the street people's pack (since 30 Nov 2026): HERO_LOOK="body,outfit,head,face" (ids from
## models/people/catalogue.tres, e.g. "m_pants,m_guard,m_head8,m_5") takes the body from
## models/people/bodies/<body>.scn instead, keeps its UVs (no paint), hangs the head mesh on the head bone
## and records the textures as `tex` metas, which hero.gd turns into materials. The pack's rig rests in a
## wider A pose than the clips' rig, so each bone's rest is first turned onto the old rest's direction
## (`_align`) before the clip's turn is applied. To go back: restore models/hero.scn from git (this reads the
## clips from the hero.scn it replaces).

const SRC := "res://models/hero_src/hero.fbx"
const CLIPS := "res://models/hero.scn"   # clips are taken from the current hero
const OUT := "res://models/hero.scn"

const HeroPaint := preload("res://tools/hero_paint.gd")

const PEOPLE := "res://models/people/catalogue.tres"

func _init() -> void:
	var look := OS.get_environment("HERO_LOOK").split(",", false)
	var people := look.size() == 4
	var cat := {}
	var src: Node3D
	if people:
		cat = (load(PEOPLE) as Resource).get_meta("people")
		src = (load(cat["bodies"][look[0]]["scene"]) as PackedScene).instantiate()
	else:
		src = load(SRC).instantiate()
	root.add_child(src)
	var sk_src: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var mi_src: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]

	# --- The skeleton, copied bone for bone.
	var hero := Node3D.new()
	hero.name = "hero"
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	hero.add_child(sk)
	for b in sk_src.get_bone_count():
		sk.add_bone(sk_src.get_bone_name(b))
	for b in sk_src.get_bone_count():
		sk.set_bone_parent(b, sk_src.get_bone_parent(b))
		sk.set_bone_rest(b, sk_src.get_bone_rest(b))
	sk.reset_bone_poses()
	var rest_g: Array[Transform3D] = []
	for b in sk.get_bone_count():
		rest_g.append(sk_src.get_bone_global_rest(b))

	# --- The mesh, moved out of bind space into rest space.
	var arrays := mi_src.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var skin_src := mi_src.skin
	var bind_bone: Array[int] = []   # bind index -> bone index
	var bind_mat: Array[Transform3D] = []
	for i in skin_src.get_bind_count():
		var bi := skin_src.get_bind_bone(i)
		if bi < 0:
			bi = sk_src.find_bone(skin_src.get_bind_name(i))
		bind_bone.append(bi)
		bind_mat.append(rest_g[bi] * skin_src.get_bind_pose(i))
	var low := INF
	for i in verts.size():
		var p := Vector3()
		var n := Vector3()
		for k in per:
			var w := weights[i * per + k]
			if w <= 0.0:
				continue
			var m: Transform3D = bind_mat[bones[i * per + k]]
			p += (m * verts[i]) * w
			n += (m.basis * norms[i]) * w
		verts[i] = p
		norms[i] = n.normalized()
		for k in per:   # bind index -> bone index, so the new skin binds bone by bone
			bones[i * per + k] = bind_bone[bones[i * per + k]]
		low = minf(low, p.y)
	print("## soles at ", low, " m below the rig's origin; raising the skeleton by that")
	sk.position.y = -low

	# --- Paint (tools/hero_paint.gd).
	var top := -INF
	for v in verts:
		top = maxf(top, v.y)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_TANGENT] = null
	if not people:
		arrays[Mesh.ARRAY_COLOR] = HeroPaint.paint(sk, verts, norms, bones, weights)
		arrays[Mesh.ARRAY_TEX_UV] = null
	var flags := 0
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var skin := Skin.new()
	for b in sk.get_bone_count():
		skin.add_named_bind(sk.get_bone_name(b), rest_g[b].affine_inverse())
	# Bones are written as bone numbers above, so the binds must line up with them.
	var mi := MeshInstance3D.new()
	mi.name = "mesh_node"
	mi.mesh = mesh
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	print("## vertices ", verts.size(), " height ", top - low, " m")
	var extra: Array[Node] = []
	if people:
		var body: Dictionary = cat["bodies"][look[0]]
		mi.set_meta("tex", cat["outfits"][look[1]]["path"])
		var attach := BoneAttachment3D.new()
		attach.name = "head_attach"
		attach.bone_name = body["head_bone"]
		sk.add_child(attach)
		var head := MeshInstance3D.new()
		head.name = "head"
		head.mesh = load("res://models/people/heads/%s.res" % look[2])
		head.transform = body["head"]
		var face := ""
		for f in cat["faces"][look[0].substr(0, 1)]:
			if (f["path"] as String).get_file().get_basename() == look[3]:
				face = f["path"]
		head.set_meta("tex", face)
		attach.add_child(head)
		extra = [attach, head]
		print("## people look ", look)

	# --- Retarget the clips.
	var old: Node3D = load(CLIPS).instantiate()
	root.add_child(old)
	var sk_old: Skeleton3D = old.find_children("*", "Skeleton3D", true, false)[0]
	var ap_old: AnimationPlayer = old.find_children("*", "AnimationPlayer", true, false)[0]
	var a_old := _to_scene(old, sk_old)   # old skeleton -> old scene
	var q_a := a_old.basis.orthonormalized().get_rotation_quaternion()
	var a_new := Transform3D(Basis.IDENTITY, sk.position)
	var map: Array[int] = []   # new bone -> old bone
	for b in sk.get_bone_count():
		map.append(sk_old.find_bone(sk.get_bone_name(b)))
	var hips_new := sk.find_bone("mixamorig_Hips")
	var hips_old := sk_old.find_bone("mixamorig_Hips")
	var k_hip := _hip_height(sk, Transform3D.IDENTITY) / _hip_height(sk_old, a_old)
	print("## hip height ratio new / old ", k_hip)
	var old_rest_q: Array[Quaternion] = []
	for b in sk_old.get_bone_count():
		old_rest_q.append(sk_old.get_bone_global_rest(b).basis.get_rotation_quaternion())
	var new_rest_q: Array[Quaternion] = []
	for b in sk.get_bone_count():
		new_rest_q.append(rest_g[b].basis.get_rotation_quaternion())
	var align: Array[Quaternion] = []   # per new bone: turns its rest onto the old rest's direction
	for b in sk.get_bone_count():
		align.append(_align(sk, sk_old, b, map, rest_g, q_a, align) if people else Quaternion.IDENTITY)
	var toe_rest := INF   # lowest bone above the soles, rest pose
	for b in sk.get_bone_count():
		toe_rest = minf(toe_rest, rest_g[b].origin.y - low)
	var hip_rest_old := a_old * sk_old.get_bone_global_rest(hips_old).origin

	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	hero.add_child(player)
	var lib := AnimationLibrary.new()
	for clip in ap_old.get_animation_list():
		var src_anim := ap_old.get_animation(clip)
		var anim := Animation.new()
		anim.length = src_anim.length
		anim.loop_mode = src_anim.loop_mode
		anim.step = src_anim.step
		for m in src_anim.get_meta_list():
			var val = src_anim.get_meta(m)
			if m == "speed" or m == "travel":
				val = val * k_hip
			anim.set_meta(m, val)
		# Which old bones the clip moves.
		var rot_track := {}
		var pos_track := {}
		for t in src_anim.get_track_count():
			var bone := sk_old.find_bone(String(src_anim.track_get_path(t).get_concatenated_subnames()))
			if bone < 0:
				continue
			if src_anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot_track[bone] = t
			elif src_anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
				pos_track[bone] = t
		var tracks := {}
		for b in sk.get_bone_count():
			if map[b] >= 0 and rot_track.has(map[b]):
				var t := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(t, NodePath("Skeleton3D:" + sk.get_bone_name(b)))
				tracks[b] = t
		var hip_track := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hip_track, NodePath("Skeleton3D:mixamorig_Hips"))
		var frames := int(round(src_anim.length / src_anim.step)) + 1
		var prev := {}
		var lows: Array[float] = []   # lowest bone per frame, scene space
		for f in frames:
			var time := minf(f * src_anim.step, src_anim.length)
			# Old pose, global rotations.
			var g_old: Array[Quaternion] = []
			g_old.resize(sk_old.get_bone_count())
			for b in sk_old.get_bone_count():
				var q: Quaternion = sk_old.get_bone_rest(b).basis.get_rotation_quaternion()
				if rot_track.has(b):
					q = src_anim.rotation_track_interpolate(rot_track[b], time)
				var parent := sk_old.get_bone_parent(b)
				g_old[b] = (g_old[parent] * q if parent >= 0 else q).normalized()
			var g_new: Array[Quaternion] = []
			g_new.resize(sk.get_bone_count())
			for b in sk.get_bone_count():
				var parent := sk.get_bone_parent(b)
				if map[b] >= 0 and rot_track.has(map[b]):
					var delta: Quaternion = q_a * g_old[map[b]] * old_rest_q[map[b]].inverse() * q_a.inverse()
					g_new[b] = (delta * align[b] * new_rest_q[b]).normalized()
				else:
					var lq := sk.get_bone_rest(b).basis.get_rotation_quaternion()
					g_new[b] = (g_new[parent] * lq if parent >= 0 else lq).normalized()
				if tracks.has(b):
					var local: Quaternion = (g_new[parent].inverse() * g_new[b] if parent >= 0 else g_new[b]).normalized()
					if prev.has(b) and (prev[b] as Quaternion).dot(local) < 0.0:
						local = -local   # keep neighbouring keys on the same side, no flips
					prev[b] = local
					anim.rotation_track_insert_key(tracks[b], time, local)
			var hip_old := sk_old.get_bone_rest(hips_old).origin
			if pos_track.has(hips_old):
				hip_old = src_anim.position_track_interpolate(pos_track[hips_old], time)
			var move := (a_old * hip_old - hip_rest_old) * k_hip
			var hip_pos := a_new.affine_inverse() * (a_new * rest_g[hips_new].origin + move)
			anim.position_track_insert_key(hip_track, time, hip_pos)
			# Forward kinematics of the new pose, for the clip's floor height.
			var pos: Array[Vector3] = []
			pos.resize(sk.get_bone_count())
			var lowest := INF
			for b in sk.get_bone_count():
				var parent := sk.get_bone_parent(b)
				pos[b] = hip_pos if parent < 0 else pos[parent] + g_new[parent] * sk.get_bone_rest(b).origin
				lowest = minf(lowest, (a_new * pos[b]).y)
			lows.append(lowest)
		# Stand the clip on the floor the way hero.gd measures it (the lower quarter of its frames'
		# lowest bones): the toes as high above the floor as they are in the rest pose.
		lows.sort()
		var drop: float = lows[lows.size() / 4] - toe_rest
		for k in anim.track_get_key_count(hip_track):
			anim.track_set_key_value(hip_track, k, anim.track_get_key_value(hip_track, k) - Vector3(0, drop, 0))
		if absf(drop) > 0.02:
			print("## ", clip, " lowered by ", snappedf(drop, 0.001), " m to stand on the floor")
		lib.add_animation(clip, anim)
	player.add_animation_library("", lib)
	print("## clips ", lib.get_animation_list().size())

	for n in [sk, mi, player] + extra:
		n.owner = hero
	var packed := PackedScene.new()
	packed.pack(hero)
	var err := ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	print("## saved ", OUT, " err ", err)
	quit()


## The turn that lays new bone b's rest direction (towards its child) onto the mapped old bone's, in the
## scene's space. Bones without a mapped child take their parent's turn.
func _align(sk: Skeleton3D, sk_old: Skeleton3D, b: int, map: Array[int], rest_g: Array[Transform3D], q_a: Quaternion, done: Array[Quaternion]) -> Quaternion:
	var parent := sk.get_bone_parent(b)
	var inherit: Quaternion = done[parent] if parent >= 0 else Quaternion.IDENTITY
	var c := _child(sk, b)
	if c < 0 or map[b] < 0 or map[c] < 0:
		return inherit
	var d_new := rest_g[c].origin - rest_g[b].origin
	var d_old := q_a * (sk_old.get_bone_global_rest(map[c]).origin - sk_old.get_bone_global_rest(map[b]).origin)
	if d_new.length() < 1e-5 or d_old.length() < 1e-5:
		return inherit
	var short := _short(sk.get_bone_name(b))
	if not (short.contains("Arm") or short.contains("Shoulder") or short.contains("Hand") or short.contains("Leg") or short.contains("Foot")):
		return inherit   # spine and head: the rigs agree; turning them only adds lean
	return Quaternion(d_new.normalized(), d_old.normalized())


## A node's transform in its scene's space (works before the tree runs).
func _to_scene(scene: Node, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != scene and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _short(bone: String) -> String:
	var i := bone.find("_")
	return bone.substr(i + 1) if bone.begins_with("mixamorig") else bone


func _front(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y)


func _child(sk: Skeleton3D, b: int) -> int:
	var kids := sk.get_bone_children(b)
	if kids.is_empty():
		return -1
	if _short(sk.get_bone_name(b)) == "Hips":
		return sk.find_bone("mixamorig_Spine")
	if _short(sk.get_bone_name(b)) == "Spine2":
		return sk.find_bone("mixamorig_Neck")
	return kids[0]


func _part(name: String) -> String:
	if name.begins_with("Head"):
		return "head"
	if "Hand" in name:
		return "skin"
	if "Foot" in name or "Toe" in name:
		return "boots"
	if "Leg" in name:
		return "trousers"
	return "jacket"


## Hips above the lowest toe, in scene units, rest pose.
func _hip_height(sk: Skeleton3D, to_scene: Transform3D) -> float:
	var lowest := INF
	for b in sk.get_bone_count():
		lowest = minf(lowest, (to_scene * sk.get_bone_global_rest(b).origin).y)
	return (to_scene * sk.get_bone_global_rest(sk.find_bone("mixamorig_Hips")).origin).y - lowest
