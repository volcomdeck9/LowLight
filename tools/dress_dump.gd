extends SceneTree
## Dumps every home (rooms, wall runs, blocked boxes, show records, mesh and triangle counts) and the catalogue as JSON
## for tools/dress_placer.py:  OUT=/tmp/homes.json godot --headless --path . -s tools/dress_dump.gd  (under the lock,
## timeout 300, throwaway XDG_DATA_HOME).
var _t := 0
var _main: Node

func _process(_d: float) -> bool:
	_t += 1
	if _t == 2:
		_main = load("res://scenes/main.tscn").instantiate()
		root.add_child(_main)
	if _t == 40:
		var hs: Node = _main.find_child("Housing", true, false)
		if hs == null:
			print("DUMP: no housing")
			quit(1)
			return true
		var out := {}
		for id in hs.order:
			var h: Dictionary = hs.places[id]
			var walls := []
			for wl in h["walls"]:
				walls.append({"a": [wl["a"].x, wl["a"].y], "b": [wl["b"].x, wl["b"].y], "in": [wl["in"].x, wl["in"].y], "fy": wl["floor_y"], "cy": wl["ceil_y"], "holes": wl["holes"]})
			var blocked := []
			for b in h["blocked"]:
				blocked.append({"x": b.get("x"), "z": b.get("z"), "w": b.get("w"), "d": b.get("d"), "y": b.get("y", 0), "h": b.get("h", 0), "fit": str(b.get("fit", ""))})
			var show := []
			for r in h.get("show", []):
				var it: Dictionary = hs.Catalogue.get_item(str(r["id"]))
				show.append({"id": r["id"], "x": r["x"], "y": r["y"], "z": r["z"], "yaw": r["yaw"], "w": it.get("w", 0), "d": it.get("d", 0), "h": it.get("h", 0), "place": it.get("place", "")})
			var mi := 0
			var tri := 0
			var stack: Array = [h["root"]]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is MeshInstance3D and n.mesh != null:
					mi += 1
					for s in n.mesh.get_surface_count():
						var arr = n.mesh.surface_get_arrays(s)
						var idx = arr[Mesh.ARRAY_INDEX]
						if idx != null and idx.size() > 0:
							tri += idx.size() / 3
						else:
							tri += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				stack.append_array(n.get_children())
			var spec: Dictionary = h["spec"]
			out[id] = {"rooms": spec["rooms"], "windows": spec.get("windows", []), "entry": spec.get("entry", {}),
				"price": spec.get("price", 0), "walls": walls, "blocked": blocked, "show": show,
				"spawn": [h["spawn"].x, h["spawn"].y, h["spawn"].z], "door_block": h.get("door_block", {}),
				"miss": h.get("dress_miss", []), "mesh_instances": mi, "tris": tri, "root": [h["root"].position.x, h["root"].position.z], "wear_tris": h.get("wear_tris", 0)}
		var cat := {}
		for it in hs.Catalogue.all():
			cat[str(it["id"])] = {"w": it["w"], "d": it["d"], "h": it["h"], "place": it["place"], "surface": it.get("surface", 0.0),
				"surfaces": it.get("surfaces", []), "flat": it.get("flat", false), "cat": it.get("cat", ""), "name": it.get("name", "")}
		out["_catalogue"] = cat
		var f := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "", false))
		f.close()
		print("DUMP: OK %d homes" % out.size())
		quit(0)
	return false
