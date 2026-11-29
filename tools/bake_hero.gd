extends SceneTree
## Builds models/hero.scn, the player stand-in, from the textured, rigged GLB
## (Mixamo skeleton, five clips). It paints the model by projecting the front
## reference drawing onto it and storing the result as vertex colours, the same
## treatment the street characters got, drops the texture and UVs, and keeps
## three on-the-spot loops: idle, walk and jog.
##
## The source GLB (15 MB) is not in this repo. To rerun: put it in a scratch
## Godot project as textured.glb, copy this script there, let Godot import it
## (godot --headless --path <scratch> --import), then run
##   godot --headless --path <scratch> -s res://bake_hero.gd

const SRC := "res://textured.glb"
const OUT := "/home/claude/lowlight/models/hero.scn"
const REF := "/home/claude/lowlight/tools/ref/hero_front.png"   # the drawing, cut out and cropped to the figure
const FLIP := false   # true if the model faces -Z
const HEAD := 0.13    # share of the height above the chin
const HEM := 0.49     # share of the height above the shirt hem
## Output clip -> [source clip, loops in place]
const CLIPS := {"walk": "StandardWalk", "jog": "Walking", "idle": "StartWalking"}


func _init() -> void:
	var scene: Node3D = load(SRC).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := mi.mesh.surface_get_arrays(0)
	# The GLB's own texture is unusable (the reference drawing wrapped over random
	# UVs), so the colours are projected instead: the front view in tools/ref is
	# laid over the model's front, and the back gets hair and shirt.
	var img := Image.load_from_file(REF)
	img.convert(Image.FORMAT_RGBA8)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var box := mi.mesh.get_aabb()
	var w := img.get_width()
	var h := img.get_height()
	var sample := func(u: float, v: float) -> Color:
		# Average a small patch so single texels do not speckle the mesh.
		var cx := int(clampf(u, 0.0, 1.0) * (w - 1))
		var cy := int(clampf(v, 0.0, 1.0) * (h - 1))
		var sum := Color(0, 0, 0)
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				sum += img.get_pixel(clampi(cx + dx, 0, w - 1), clampi(cy + dy, 0, h - 1))
		return Color(sum.r / 25.0, sum.g / 25.0, sum.b / 25.0)
	var colours := PackedColorArray()
	colours.resize(verts.size())
	for i in verts.size():
		var u := (verts[i].x - box.position.x) / box.size.x
		var v := 1.0 - (verts[i].y - box.position.y) / box.size.y
		if FLIP:
			u = 1.0 - u
		var facing := norms[i].z * (-1.0 if FLIP else 1.0)   # +1 toward the front view
		var c: Color = sample.call(u, v)
		if facing < -0.2:
			var behind := c
			if v < HEAD:
				behind = sample.call(clampf(u, 0.40, 0.60), 0.035)             # hair
			elif v < HEM and u > 0.2 and u < 0.8:
				behind = sample.call(0.24, clampf(v, 0.22, 0.44))              # shirt
			c = c.lerp(behind, clampf((-facing - 0.2) * 4.0, 0.0, 1.0))
		colours[i] = c.srgb_to_linear()   # the shader works in linear colour
	var uvs := verts
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var flags := 0
	if mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var baked := ArrayMesh.new()
	baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	mi.mesh = baked
	print("## vertices ", uvs.size(), " triangles ", (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] != null else uvs.size()) / 3)

	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var to_scene := Transform3D.IDENTITY   # skeleton space -> scene space
	var at: Node = skeleton
	while at != scene:
		to_scene = (at as Node3D).transform * to_scene
		at = at.get_parent()
	var library := AnimationLibrary.new()
	for name in CLIPS:
		var an: Animation = player.get_animation(CLIPS[name]).duplicate(true)
		if name == "idle":
			an = _still(an)
		else:
			_in_place(an, to_scene)
		an.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(name, an)
		print("## clip ", name, " length ", an.length, " speed ", an.get_meta("speed", 0.0))
	for lib in player.get_animation_library_list():
		player.remove_animation_library(lib)
	player.add_animation_library("", library)

	for node in scene.find_children("*", "", true, false):
		node.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	print("## saved ", ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS))
	quit()


## Holds the hips over the origin and records how fast the walk covered ground
## (metres per second at the model's own scale) as the clip's "speed" meta.
## The skeleton is not upright in its own space (this rig is Z-up, in
## centimetres), so "sideways and forward" is worked out in the scene's space;
## the up-and-down bob of the hips is kept.
func _in_place(an: Animation, to_scene: Transform3D) -> void:
	var back := to_scene.affine_inverse()
	for t in an.get_track_count():
		if an.track_get_type(t) != Animation.TYPE_POSITION_3D or not String(an.track_get_path(t)).ends_with("Hips"):
			continue
		var n := an.track_get_key_count(t)
		var first: Vector3 = to_scene * (an.track_get_key_value(t, 0) as Vector3)
		var last: Vector3 = to_scene * (an.track_get_key_value(t, n - 1) as Vector3)
		an.set_meta("speed", Vector2(last.x - first.x, last.z - first.z).length() / an.length)
		for k in n:
			var p: Vector3 = to_scene * (an.track_get_key_value(t, k) as Vector3)
			an.track_set_key_value(t, k, back * Vector3(first.x, p.y, first.z))


## The first pose of a clip, held: used as the standing idle.
func _still(an: Animation) -> Animation:
	var out := Animation.new()
	out.length = 1.0
	for t in an.get_track_count():
		var kind := an.track_get_type(t)
		var i := out.add_track(kind)
		out.track_set_path(i, an.track_get_path(t))
		match kind:
			Animation.TYPE_POSITION_3D: out.position_track_insert_key(i, 0.0, an.position_track_interpolate(t, 0.0))
			Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(i, 0.0, an.rotation_track_interpolate(t, 0.0))
			Animation.TYPE_SCALE_3D: out.scale_track_insert_key(i, 0.0, an.scale_track_interpolate(t, 0.0))
	return out
