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
## - Paints it: the front reference picture is laid over the model bone by bone. Each joint has
##   a spot on the picture (JOINTS); every vertex is carried to the picture by its own bone
##   weights (2D skinning), so shoulders, hands and boots land on the right part of the
##   drawing even where the model's proportions differ. Faces turned away from the viewer take
##   a plain colour of their part (hair, jacket, trousers, boots, skin) from SWATCH.
## - Retargets every clip: each bone's turn away from its rest pose, in the scene's space, is
##   carried over to the new bone (the two rigs both rest in an A pose); the hips' movement is
##   scaled by the ratio of hip heights, and so are the "speed" and "travel" metas.
## The sources (the FBX and the picture) are kept in the repo: models/hero_src/, tools/ref/.

const SRC := "res://models/hero_src/hero.fbx"
const REF := "res://tools/ref/hero2_front.png"
const CLIPS := "res://models/hero.scn"   # clips are taken from the current hero
const OUT := "res://models/hero.scn"

## Joint positions on the reference picture (pixels of tools/ref/hero2_front.png, 522 x 512).
## Image right is the character's left (he faces the viewer).
const JOINTS := {
	"Hips": Vector2(260, 235), "Spine": Vector2(260, 205), "Spine1": Vector2(260, 168),
	"Spine2": Vector2(260, 128), "Neck": Vector2(260, 98), "Head": Vector2(260, 69),
	"HeadTop_End": Vector2(260, 21),
	"LeftShoulder": Vector2(278, 112), "LeftArm": Vector2(325, 122), "LeftForeArm": Vector2(339, 192),
	"LeftHand": Vector2(333, 262), "LeftHandIndex1": Vector2(333, 278), "LeftHandIndex2": Vector2(332, 285),
	"LeftHandIndex3": Vector2(331, 291), "LeftHandIndex4": Vector2(330, 296),
	"RightShoulder": Vector2(242, 112), "RightArm": Vector2(198, 122), "RightForeArm": Vector2(183, 192),
	"RightHand": Vector2(186, 262), "RightHandIndex1": Vector2(187, 278), "RightHandIndex2": Vector2(188, 285),
	"RightHandIndex3": Vector2(188, 291), "RightHandIndex4": Vector2(189, 296),
	"LeftUpLeg": Vector2(284, 258), "LeftLeg": Vector2(300, 365), "LeftFoot": Vector2(313, 457),
	"LeftToeBase": Vector2(320, 485), "LeftToe_End": Vector2(326, 493),
	"RightUpLeg": Vector2(236, 258), "RightLeg": Vector2(222, 365), "RightFoot": Vector2(210, 457),
	"RightToeBase": Vector2(204, 485), "RightToe_End": Vector2(198, 493),
}
## Plain colours for the faces the picture cannot see, sampled from the picture: part -> spot.
const SWATCH := {"hair": Vector2(262, 24), "skin": Vector2(186, 272), "jacket": Vector2(300, 175),
	"trousers": Vector2(240, 330), "boots": Vector2(208, 475)}
const GAIN := 1.3    # the picture is lit for a dark studio; a touch brighter reads better in the street
const WIDTH := 1.15   # sideways stretch of limbs and body on the picture, against the height scale


func _init() -> void:
	var src: Node3D = load(SRC).instantiate()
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

	# --- Paint from the reference picture.
	var img := Image.load_from_file(ProjectSettings.globalize_path(REF))
	img.convert(Image.FORMAT_RGBA8)
	var sample := func(at: Vector2) -> Color:
		var sum := Color(0, 0, 0)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				sum += img.get_pixel(clampi(int(at.x) + dx, 0, img.get_width() - 1), clampi(int(at.y) + dy, 0, img.get_height() - 1))
		return Color(sum.r / 9.0, sum.g / 9.0, sum.b / 9.0)
	var swatch := {}
	for part in SWATCH:
		swatch[part] = sample.call(SWATCH[part])
	# Height scale: whole figure on the picture against the model's rest height.
	var top := -INF
	for v in verts:
		top = maxf(top, v.y)
	var px_per_m: float = (JOINTS["RightToe_End"].y + 2.0 - JOINTS["HeadTop_End"].y) / (top - low)
	# One 2D transform per bone: its joint to its child's joint on the model (front view, x right,
	# y up) onto the same two spots on the picture; across the bone, a fixed scale.
	var xf: Array[Transform2D] = []
	var part_of: Array[String] = []
	for b in sk.get_bone_count():
		var name := _short(sk.get_bone_name(b))
		var child := _child(sk, b)
		var a := _front(rest_g[b].origin)
		var a_img: Vector2 = JOINTS[name]
		var t := Transform2D.IDENTITY
		if child >= 0 and (_front(rest_g[child].origin) - a).length() > 0.03:
			var d := _front(rest_g[child].origin) - a
			var d_img: Vector2 = JOINTS[_short(sk.get_bone_name(child))] - a_img
			var along := d.normalized()
			var across := Vector2(-along.y, along.x)
			var along_img := d_img.normalized()
			var across_img := Vector2(-along_img.y, along_img.x)
			var s_len := d_img.length() / d.length()
			var s_w := s_len if name.begins_with("Head") else px_per_m * WIDTH   # the face keeps its proportions
			# model point q -> a_img + along_img * (dot(q - a, along) * s_len) + across_img * (dot(q - a, across) * s_w)
			var basis_x := along_img * (along.x * s_len) + across_img * (across.x * s_w)
			var basis_y := along_img * (along.y * s_len) + across_img * (across.y * s_w)
			t = Transform2D(basis_x, basis_y, a_img - basis_x * a.x - basis_y * a.y)
		else:
			# End bones and bones seen end-on (toes): the parent's stretch, pinned at this joint.
			var pt: Transform2D = xf[sk.get_bone_parent(b)] if sk.get_bone_parent(b) >= 0 else Transform2D.IDENTITY
			t = Transform2D(pt.x, pt.y, a_img - pt.x * a.x - pt.y * a.y)
		xf.append(t)
		part_of.append(_part(name))
	var ear_y := rest_g[sk.find_bone("mixamorig_Head")].origin.y + 0.06   # hair above, skin below
	var colours := PackedColorArray()
	colours.resize(verts.size())
	for i in verts.size():
		var q := _front(verts[i])
		var at := Vector2()
		var best := 0.0
		var part := "jacket"
		for k in per:
			var w := weights[i * per + k]
			if w <= 0.0:
				continue
			var b := bones[i * per + k]
			at += (xf[b] * q) * w
			if w > best:
				best = w
				part = part_of[b]
		var c: Color = sample.call(at)
		# Faces turned from the picture's viewer (sides and back) take their part's plain colour.
		var facing := norms[i].z   # +1 toward the viewer of the picture
		var behind: Color = swatch.get(part, swatch["jacket"])
		var edge := 0.35   # below this the picture's colour gives way to the plain one
		if part == "head":
			behind = swatch["hair"] if verts[i].y > ear_y else swatch["skin"]
			edge = 0.65   # the face is drawn flat on: keep its eyes off the sides of the head
		c = c.lerp(behind, clampf((edge - facing) / 0.55, 0.0, 1.0))
		c = Color(minf(c.r * GAIN, 1.0), minf(c.g * GAIN, 1.0), minf(c.b * GAIN, 1.0))
		colours[i] = c.srgb_to_linear()   # the shader works in linear colour
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TANGENT] = null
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
					g_new[b] = (delta * new_rest_q[b]).normalized()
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

	for n in [sk, mi, player]:
		n.owner = hero
	var packed := PackedScene.new()
	packed.pack(hero)
	var err := ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	print("## saved ", OUT, " err ", err)
	quit()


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
