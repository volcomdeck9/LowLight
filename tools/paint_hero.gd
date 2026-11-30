extends SceneTree
## Repaints the player's body in place: reads models/hero.scn, recolours its vertices with tools/hero_paint.gd and
## saves it back. Skeleton, mesh shape and every clip are left as they are.
##
##   godot --headless --path . -s res://tools/paint_hero.gd
##
## OUT=<res path> writes somewhere else (for before/after pictures).

const HeroPaint := preload("res://tools/hero_paint.gd")
const HERO := "res://models/hero.scn"


func _initialize() -> void:
	var out := OS.get_environment("OUT")
	if out == "":
		out = HERO
	var hero: Node3D = load(HERO).instantiate()
	var sk: Skeleton3D = hero.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = hero.find_children("*", "MeshInstance3D", true, false)[0]
	var old: ArrayMesh = mi.mesh
	var arrays := old.surface_get_arrays(0)
	var t := Time.get_ticks_msec()
	arrays[Mesh.ARRAY_COLOR] = HeroPaint.paint(sk, arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL],
		arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, old.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mi.mesh = mesh
	print("## painted ", arrays[Mesh.ARRAY_VERTEX].size(), " vertices in ", Time.get_ticks_msec() - t, " ms")
	var packed := PackedScene.new()
	packed.pack(hero)
	var err := ResourceSaver.save(packed, out, ResourceSaver.FLAG_COMPRESS)
	print("## saved ", out, " err ", err)
	hero.free()
	quit()
