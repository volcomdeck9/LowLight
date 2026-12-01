extends SceneTree
## Run before and after a change to world generation and compare the two files (sorted, so `comm` works):
##   OUT=/tmp/before.txt godot --headless --path . -s tools/layout_dump.gd res://scenes/main.tscn
## Lines only in "before" mean something moved. SKIP_VEHICLES=1 leaves the vehicles' own meshes out. Moving things (a searchlight beam) may differ by 0.01.
# Prints one line per mesh in the world: where it is, how many vertices, and a hash of them.
var frames := 0
func _process(_d: float) -> bool:
	frames += 1
	if frames < 5:
		return false
	var lines: Array[String] = []
	_walk(root, lines)
	lines.sort()
	var f := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	for l in lines:
		f.store_line(l)
	f.close()
	return true
func _walk(n: Node, lines: Array[String]) -> void:
	# SKIP_VEHICLES=1 leaves out everything inside a car.gd vehicle (and says where each one is): a vehicle-only
	# change should then give identical files.
	if OS.get_environment("SKIP_VEHICLES") != "" and n.get_script() != null and str(n.get_script().resource_path).ends_with("scripts/car.gd"):
		lines.append("vehicle %s" % str((n as Node3D).global_position.snappedf(0.01)))
		return
	if n is MeshInstance3D and n.mesh != null and not (n.mesh is PrimitiveMesh):
		for s in n.mesh.get_surface_count():
			var arr: Array = n.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			lines.append("%s %d %d" % [str(n.global_position.snappedf(0.01)), v.size(), hash(v)])
	elif n is MeshInstance3D and n.mesh != null:
		lines.append("prim %s %s" % [str(n.global_position.snappedf(0.01)), str(n.mesh.get_aabb().size.snappedf(0.01))])
	elif n is StaticBody3D or n is Node3D and n.get_child_count() == 0:
		lines.append("node %s %s" % [n.get_class(), str((n as Node3D).global_position.snappedf(0.01))])
	for c in n.get_children():
		_walk(c, lines)
