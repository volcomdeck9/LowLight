extends SceneTree
## Bakes vertex colours onto models/character.fbx by projecting two reference
## views onto the rest pose, and saves models/character_painted.res.
##   front.png colours everything facing forward or sideways, and the back of
##             the body (clothes and legs look the same from behind)
##   side.png  supplies the hair on backward-facing surfaces
## Both images are the figure cropped to its outline (tools/ref/).
##
## Run:  godot --headless --path . -s res://tools/paint_character.gd

const SRC := "res://models/character.fbx"
const OUT := "res://models/character_painted.res"


func _sample(img: Image, u: float, v: float) -> Color:
	var x := clampi(int(u * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int(v * img.get_height()), 0, img.get_height() - 1)
	return img.get_pixel(x, y)


func _init() -> void:
	var front := Image.load_from_file(ProjectSettings.globalize_path("res://tools/ref/front.png"))
	var side := Image.load_from_file(ProjectSettings.globalize_path("res://tools/ref/side.png"))

	var scene: Node = load(SRC).instantiate()
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var skin: Skin = mi.skin
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := verts.size()
	var per := bones.size() / count

	# Rest-pose position and normal of every vertex, in model space.
	var bind: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(skin.get_bind_name(i))
		bind.append(sk.get_bone_global_rest(b) * skin.get_bind_pose(i))
	var rest := PackedVector3Array()
	var rest_n := PackedVector3Array()
	rest.resize(count)
	rest_n.resize(count)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for v in count:
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for j in per:
			var w := weights[v * per + j]
			if w > 0.0:
				var m := bind[bones[v * per + j]]
				p += w * (m * verts[v])
				n += w * (m.basis * norms[v])
		rest[v] = p
		rest_n[v] = n.normalized()
		lo = lo.min(p)
		hi = hi.max(p)
	var size := hi - lo
	print("## vertices ", count, " weights/vertex ", per, " rest bbox ", lo, " .. ", hi)
	print("## mesh aspect x/y ", size.x / size.y, " z/y ", size.z / size.y)

	var colours := PackedColorArray()
	colours.resize(count)
	# UV2 carries two masks so the shader can recolour each character:
	# x = outfit (the pink clothes), y = hair. Everything else is skin.
	var masks := PackedVector2Array()
	masks.resize(count)
	for v in count:
		var p := rest[v]
		var up := (hi.y - p.y) / size.y
		var from_front := _sample(front, (p.x - lo.x) / size.x, up)
		var from_side := _sample(side, (p.z - lo.z) / size.z, up)
		# Facing backward: the side view is only trusted where it shows hair (dark).
		# Elsewhere the back reuses the front view, so the top, skirt and legs wrap round.
		var back := from_front
		if maxf(from_side.r, maxf(from_side.g, from_side.b)) < 0.42:
			back = from_side
		var t := smoothstep(-0.45, -0.05, rest_n[v].z)
		var c := back.lerp(from_front, t)
		c.a = 1.0
		var brightest := maxf(c.r, maxf(c.g, c.b))
		var is_outfit := c.r > 0.45 and c.g < 0.5 * c.r and c.b > c.g
		var is_hair := not is_outfit and brightest < 0.36 and up < 0.45
		masks[v] = Vector2(1.0 if is_outfit else 0.0, 1.0 if is_hair else 0.0)
		colours[v] = c.srgb_to_linear()  # the shader works in linear colour
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV2] = masks

	var flags := 0
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "body", flags)
	im.generate_lods(60.0, 25.0, [])
	print("## lods ", im.get_surface_lod_count(0))
	for l in im.get_surface_lod_count(0):
		print("##   lod ", l, " triangles ", im.get_surface_lod_indices(0, l).size() / 3)
	var err := ResourceSaver.save(im.get_mesh(), OUT, ResourceSaver.FLAG_COMPRESS)
	print("## saved ", OUT, " err ", err)
	quit()
