extends SceneTree
## Triangle and mesh-instance counts per home (housing interiors), for before/after cost reports.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/furn_count.gd res://scenes/main.tscn
## IDS="unit4c,studio" limits the homes (default: all). Prints one "COUNT <home> ..." line per home:
## total triangles, mesh instances, then the split: fit (fitout.gd), props (catalogue pieces, show dressing),
## other (shell, bed, fridge, door consoles, window views). PIECES=1 also prints "PIECE <id> <tris>" for every
## catalogue piece (shapes.gd item_meshes, no scene needed for those numbers). Quits by itself.
var frames := 0


func _process(_d: float) -> bool:
	frames += 1
	if frames < 8:
		return false
	var housing: Node = root.find_child("Housing", true, false)
	if housing == null:
		print("COUNT no Housing node")
		quit()
		return true
	var want := OS.get_environment("IDS")
	for id in housing.places:
		if want != "" and not (want.split(",") as Array).has(id):
			continue
		var home: Dictionary = housing.places[id]
		var props := {}
		for p in home.get("props", []):
			if p != null and is_instance_valid(p):
				props[p] = true
		var r := {"fit": 0, "props": 0, "other": 0, "mi": 0}
		_walk(home["root"], "other", props, r)
		print("COUNT %s tris=%d mi=%d fit=%d props=%d other=%d" % [id, r["fit"] + r["props"] + r["other"], r["mi"], r["fit"], r["props"], r["other"]])
	if OS.get_environment("PIECES") != "":
		var Cat = load("res://scripts/housing/catalogue.gd")
		var Sh = load("res://scripts/housing/shapes.gd")
		for it in Cat.all():
			var n := 0
			var ms: Dictionary = Sh.item_meshes(it)
			for k in ms:
				n += (ms[k] as ArrayMesh).surface_get_array_len(0) / 3
			print("PIECE %s %d %d" % [it["id"], n, ms.size()])
	quit()
	return true


func _walk(n: Node, cat: String, props: Dictionary, r: Dictionary) -> void:
	var c := cat
	if props.has(n):
		c = "props"
	elif str(n.name).begins_with("fit_"):
		c = "fit"
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		var m: Mesh = (n as MeshInstance3D).mesh
		var t := 0
		for s in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx != null and (idx as PackedInt32Array).size() > 0:
				t += (idx as PackedInt32Array).size() / 3
			else:
				t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		r[c] += t
		r["mi"] += 1
	for ch in n.get_children():
		_walk(ch, c, props, r)
