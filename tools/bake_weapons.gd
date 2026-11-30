extends SceneTree
## Bakes the hand guns' models (foot.gd) from FBX sources in models/weapons/src/ (not imported by Godot:
## .gdignore): Quaternius' Ultimate Gun Pack (CC0) and one gun from Zsky's Low Poly Weapons Pack V.1
## (CC BY 4.0: credit in CREDITS.md). Each FBX is merged into one ArrayMesh, turned so the barrel points
## along -Z with +Y up (`yaw` turns it about Y first), scaled to the gun's length, and moved so the right
## hand's grip is the origin (foot.gd's frame). Where the rounds leave (`muzzle`) and where the left hand
## goes (`fore`) are found from the shape and saved as metas on the mesh.
##
## The packs colour their guns by material, not by texture. Every material colour is repainted
## (`_restyle`: greys become gunmetal with a little blue, wood and olive become dark polymer keeping a
## trace of their hue) and given a 16 px cell of one shared 256 x 256 palette, `colormap.res`; each
## triangle's UVs point at its colour's cell. So all guns still draw with one material.
##
##   godot --headless --path . -s res://tools/bake_weapons.gd
##
## Writes models/weapons/<id>.res and models/weapons/colormap.res. Add a gun: a row in GUNS (and the gun in
## foot.gd and weapons.gd). `grip` and `fore` are shares of the way along the gun from the back to the
## muzzle; `lift` raises the grip point as a share of the gun's height above its lowest point; the left
## hand is level with it.

const SRC := "res://models/weapons/src/"
const OUT := "res://models/weapons/"
const CELL := 16
const GUNS := {
	#  id: [source, yaw deg, length m, grip share, grip lift, fore share]
	"wren": ["Pistol_6.fbx", 90.0, 0.28, 0.17, 0.42, 0.0],
	"maul": ["Pistol_3.fbx", 90.0, 0.28, 0.17, 0.42, 0.0],
	"tithe": ["Revolver_3.fbx", 90.0, 0.32, 0.13, 0.42, 0.0],
	"moth": ["SubmachineGun_4.fbx", 90.0, 0.38, 0.22, 0.44, 0.0],
	"cinder": ["Zsky_SubmachineGun_03.fbx", 0.0, 0.52, 0.58, 0.38, 0.82],
	"brace": ["Shotgun_SawedOff.fbx", 90.0, 0.56, 0.12, 0.46, 0.62],
	"bellows": ["Shotgun_ShortStock.fbx", 90.0, 0.74, 0.10, 0.46, 0.66],
	"lantern": ["Bullpup_2.fbx", 90.0, 0.72, 0.31, 0.52, 0.80],
	"toll": ["Bullpup_1.fbx", 90.0, 0.96, 0.47, 0.50, 0.87],
	"needle": ["SniperRifle_4.fbx", 90.0, 1.12, 0.24, 0.42, 0.55],
}

var _palette: Array[Color] = []   # repainted colours, in cell order


func _init() -> void:
	var baked := {}
	for id in GUNS:
		baked[id] = _bake(id, GUNS[id])
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.1, 0.12))
	for i in _palette.size():
		img.fill_rect(Rect2i((i % CELL) * CELL, (i / CELL) * CELL, CELL, CELL), _palette[i])
	img.generate_mipmaps()
	print("colormap: %d colours -> %d" % [_palette.size(),
		ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "colormap.res")])
	quit()


func _bake(id: String, row: Array) -> bool:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(SRC + row[0]), state) != OK:
		push_error("cannot read " + row[0])
		return false
	var root := doc.generate_scene(state)
	var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(float(row[1]))), Vector3.ZERO)
	# Every triangle of every mesh, in the gun's frame, with its material's palette cell.
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uvs := PackedVector2Array()
	for mi in _meshes(root, Transform3D.IDENTITY):
		var t: Transform3D = turn * (mi[1] as Transform3D)
		var mesh: Mesh = mi[0]
		var flip := t.basis.determinant() < 0.0
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range(v.size()))
			var uv := _cell(_colour(mesh, mi[2], s))
			for k in range(0, idx.size(), 3):
				var tri := [idx[k], idx[k + 2], idx[k + 1]] if flip else [idx[k], idx[k + 1], idx[k + 2]]
				for i in tri:
					pos.append(t * v[i])
					nrm.append((t.basis * n[i]).normalized() if not n.is_empty() else Vector3.UP)
					uvs.append(uv)
	root.free()
	var box := AABB(pos[0], Vector3.ZERO)
	for p in pos:
		box = box.expand(p)
	var length := box.size.z
	var k: float = float(row[2]) / length
	var back := box.end.z   # +Z is the back
	var along := func(share: float) -> float: return back - length * share
	var grip := Vector3(box.get_center().x, box.position.y + box.size.y * float(row[4]), along.call(float(row[3])))
	# Muzzle: the front face, at the middle height of what is in its last few centimetres.
	var front := box.position.z
	var my := 0.0
	var count := 0
	for p in pos:
		if p.z < front + length * 0.03:
			my += p.y
			count += 1
	var muzzle := Vector3(grip.x, my / maxf(1.0, count), front)
	var fore := Vector3(grip.x, grip.y, along.call(float(row[5])))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pos.size():
		st.set_normal(nrm[i])
		st.set_uv(uvs[i])
		st.add_vertex((pos[i] - grip) * k)
	st.index()
	var out := st.commit()
	out.set_meta("muzzle", (muzzle - grip) * k)
	out.set_meta("fore", (fore - grip) * k if float(row[5]) > 0.0 else Vector3.ZERO)
	var pack := "Zsky Low Poly Weapons Pack V.1 (CC BY 4.0)" if row[0].begins_with("Zsky") else "Quaternius Ultimate Gun Pack (CC0)"
	out.set_meta("source", pack + ": " + row[0])
	var err := ResourceSaver.save(out, OUT + id + ".res")
	print("%s <- %s: %d triangles, %.2f m, muzzle %s, fore %s, saved %d" % [id, row[0],
		pos.size() / 3, float(row[2]), out.get_meta("muzzle"), out.get_meta("fore"), err])
	return err == OK


## A surface's colour: the instance's override if it has one, else the mesh's material.
func _colour(mesh: Mesh, inst: MeshInstance3D, s: int) -> Color:
	var m: Material = inst.get_surface_override_material(s) if s < inst.get_surface_override_material_count() else null
	if m == null:
		m = mesh.surface_get_material(s)
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_color
	return Color(0.3, 0.3, 0.3)


## The UV of a colour's palette cell (the colour is repainted and added the first time it is seen).
func _cell(c: Color) -> Vector2:
	var out := _restyle(c)
	var i := -1
	for j in _palette.size():
		if _palette[j].is_equal_approx(out):
			i = j
			break
	if i < 0:
		i = _palette.size()
		_palette.append(out)
	return Vector2((float(i % CELL) + 0.5) * CELL / 256.0, (float(i / CELL) + 0.5) * CELL / 256.0)


## Greys become gunmetal (a little blue), coloured parts (wood, olive, tan) dark polymer keeping a trace of
## their hue so the guns still tell apart; nothing is pure black, so the shapes read at night.
func _restyle(c: Color) -> Color:
	var lum := clampf(c.get_luminance(), 0.0, 1.0)
	var metal := Color(0.12, 0.13, 0.155).lerp(Color(0.36, 0.38, 0.43), clampf(lum * 1.6, 0.0, 1.0))
	var polymer := Color(0.11, 0.105, 0.105).lerp(Color(0.26, 0.24, 0.22), clampf(lum * 2.0, 0.0, 1.0)).lerp(c, 0.22)
	var out := metal.lerp(polymer, clampf((c.s - 0.12) * 3.0, 0.0, 1.0))
	out.a = 1.0
	return out


func _meshes(node: Node, t: Transform3D) -> Array:
	var found := []
	var here := t
	if node is Node3D:
		here = t * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		found.append([(node as MeshInstance3D).mesh, here, node])
	for c in node.get_children():
		found.append_array(_meshes(c, here))
	return found
