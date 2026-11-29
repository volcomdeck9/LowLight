extends SceneTree
## Bakes the hand guns' models (foot.gd) from Kenney's Blaster Kit (CC0, models/weapons/src/, which Godot
## does not import: .gdignore). Each GLB is merged into one ArrayMesh, turned so the barrel points along -Z
## with +Y up (as the kit has them), scaled to the gun's length, and moved so the right hand's grip is the origin (foot.gd's frame).
## Where the rounds leave (`muzzle`) and where the left hand goes (`fore`) are found from the shape and saved
## as metas on the mesh. The shared colour map is cut to 256 x 256 (nearest, with mipmaps) and repainted
## (`_restyle`): the kit's toy pastels become worn gunmetal and dark polymer, so the guns sit in the city.
##
##   godot --headless --path . -s res://tools/bake_weapons.gd
##
## Writes models/weapons/<id>.res and models/weapons/colormap.res. Add a gun: a row in GUNS (and the gun in
## foot.gd). `grip` and `fore` are shares of the way along the gun from the back to the muzzle; `lift` raises
## the grip point as a share of the gun's height above its lowest point; the left hand is level with it.

const SRC := "res://models/weapons/src/"
const OUT := "res://models/weapons/"
const GUNS := {
	#  id: [source, length m, grip share, grip lift, fore share]
	"wren": ["blaster-a.glb", 0.30, 0.30, 0.42, 0.0],
	"moth": ["blaster-j.glb", 0.40, 0.20, 0.42, 0.0],
	"bellows": ["blaster-l.glb", 0.70, 0.18, 0.36, 0.70],
	"lantern": ["blaster-d.glb", 0.84, 0.33, 0.36, 0.78],
	"needle": ["blaster-f.glb", 1.12, 0.24, 0.34, 0.60],
}


func _init() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + "Textures/colormap.png"))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(256, 256, Image.INTERPOLATE_NEAREST)
	_restyle(img)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	print("colormap -> ", ResourceSaver.save(tex, OUT + "colormap.res"))
	for id in GUNS:
		_bake(id, GUNS[id])
	quit()


func _bake(id: String, row: Array) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(SRC + row[0]), state) != OK:
		push_error("cannot read " + row[0])
		return
	var root := doc.generate_scene(state)
	# Every triangle of every mesh, in the scene's frame.
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uvs := PackedVector2Array()
	for mi in _meshes(root, Transform3D.IDENTITY):
		var t: Transform3D = mi[1]
		var mesh: Mesh = mi[0]
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range(v.size()))
			for i in idx:
				pos.append(t * v[i])
				nrm.append((t.basis * n[i]).normalized())
				uvs.append(u[i] if not u.is_empty() else Vector2.ZERO)
	root.free()
	var box := AABB(pos[0], Vector3.ZERO)
	for p in pos:
		box = box.expand(p)
	# The kit's guns already point along -Z with +Y up (checked by eye: tools' side render in the commit).
	var count := 0
	var length := box.size.z
	var k: float = float(row[1]) / length
	var back := box.end.z   # +Z is the back now
	var along := func(share: float) -> float: return back - length * share
	# Grip: a share of the way forward, lifted a share of the height off the bottom.
	var grip := Vector3(0.0, box.position.y + box.size.y * float(row[3]), along.call(float(row[2])))
	# Muzzle: the front face, at the middle height of what is in its last few centimetres.
	var front := box.position.z
	var my := 0.0
	count = 0
	for p in pos:
		if p.z < front + length * 0.04:
			my += p.y
			count += 1
	var muzzle := Vector3(0.0, my / maxf(1.0, count), front)
	# Fore-end: that share of the way along, level with the grip (under the body, as the right hand is).
	var fore := Vector3(0.0, grip.y, along.call(float(row[4])))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pos.size():
		st.set_normal(nrm[i])
		st.set_uv(uvs[i])
		st.add_vertex((pos[i] - grip) * k)
	st.index()
	var out := st.commit()
	out.set_meta("muzzle", (muzzle - grip) * k)
	out.set_meta("fore", (fore - grip) * k if float(row[4]) > 0.0 else Vector3.ZERO)
	out.set_meta("source", "Kenney Blaster Kit 2.1 (CC0): " + row[0])
	var err := ResourceSaver.save(out, OUT + id + ".res")
	print("%s <- %s: %d triangles, %.2f m, muzzle %s, fore %s, saved %d" % [id, row[0],
		pos.size() / 3, float(row[1]), out.get_meta("muzzle"), out.get_meta("fore"), err])


## The kit's bright swatches, repainted: pale greys become gunmetal (a little blue), the bright body
## colours dark polymer keeping a trace of their hue so the guns still tell apart, black stays black.
func _restyle(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var lum := c.get_luminance()
			var sat := c.s
			var metal := Color(0.10, 0.11, 0.13).lerp(Color(0.36, 0.38, 0.42), lum)
			var polymer := Color(0.075, 0.075, 0.08).lerp(Color(0.17, 0.165, 0.16), lum).lerp(c, 0.10)
			var out := metal.lerp(polymer, clampf((sat - 0.15) * 3.0, 0.0, 1.0))
			out.a = 1.0
			img.set_pixel(x, y, out)


func _meshes(node: Node, t: Transform3D) -> Array:
	var found := []
	var here := t
	if node is Node3D:
		here = t * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		found.append([(node as MeshInstance3D).mesh, here])
	for c in node.get_children():
		found.append_array(_meshes(c, here))
	return found
