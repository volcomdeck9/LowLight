extends SceneTree
## Turns a textured, unrigged model into a vertex-coloured mesh in the style of
## the game's characters: the mesh is subdivided (each triangle into 16) so
## there are enough vertices to hold the texture's detail, the texture is
## sampled into vertex colours, and the texture and UVs are dropped.
##
## The source GLB is not in this repo. To rerun: put it in a scratch Godot
## project as guy.glb, copy this script there, import, and run
##   godot --headless --path <scratch> -s res://bake_figure.gd

const SRC := "res://guy.glb"
const OUT := "res://figure.res"   # copy the result into the game's models/ folder
const LEVELS := 2

var img: Image
var st: SurfaceTool


func _init() -> void:
	var scene: Node3D = load(SRC).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := mi.mesh.surface_get_arrays(0)
	var material: BaseMaterial3D = mi.mesh.surface_get_material(0)
	img = material.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, index.size(), 3):
		var a := index[i]
		var b := index[i + 1]
		var c := index[i + 2]
		_split([verts[a], verts[b], verts[c]], [norms[a], norms[b], norms[c]], [uvs[a], uvs[b], uvs[c]], LEVELS)
	st.index()
	var mesh := st.commit()
	print("## triangles ", index.size() / 3, " -> ", mesh.surface_get_array_index_len(0) / 3, " vertices ", mesh.surface_get_array_len(0))
	print("## saved ", ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS))
	quit()


func _split(p: Array, n: Array, uv: Array, level: int) -> void:
	if level == 0:
		for k in 3:
			st.set_normal((n[k] as Vector3).normalized())
			st.set_color(_sample(uv[k]).srgb_to_linear())   # the shader works in linear colour
			st.add_vertex(p[k])
		return
	var mp := [(p[0] + p[1]) / 2.0, (p[1] + p[2]) / 2.0, (p[2] + p[0]) / 2.0]
	var mn := [n[0] + n[1], n[1] + n[2], n[2] + n[0]]
	var mu := [(uv[0] + uv[1]) / 2.0, (uv[1] + uv[2]) / 2.0, (uv[2] + uv[0]) / 2.0]
	_split([p[0], mp[0], mp[2]], [n[0], mn[0], mn[2]], [uv[0], mu[0], mu[2]], level - 1)
	_split([mp[0], p[1], mp[1]], [mn[0], n[1], mn[1]], [mu[0], uv[1], mu[1]], level - 1)
	_split([mp[2], mp[1], p[2]], [mn[2], mn[1], n[2]], [mu[2], mu[1], uv[2]], level - 1)
	_split([mp[0], mp[1], mp[2]], [mn[0], mn[1], mn[2]], [mu[0], mu[1], mu[2]], level - 1)


## Average of a small patch of the texture, so single texels do not speckle the mesh.
func _sample(uv: Vector2) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	var cx := int(fposmod(uv.x, 1.0) * w)
	var cy := int(fposmod(uv.y, 1.0) * h)
	var sum := Color(0, 0, 0)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			sum += img.get_pixel(clampi(cx + dx, 0, w - 1), clampi(cy + dy, 0, h - 1))
	return Color(sum.r / 9.0, sum.g / 9.0, sum.b / 9.0)
