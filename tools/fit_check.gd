extends SceneTree
## Vehicle fit check (no window): builds each vehicle and, for every loose box part (extras, trim), prints how
## far its underside stands over the body skin beneath it (+ floats, - sunk) and whether it sticks out past the
## nose or tail.  godot --headless --path . -s tools/fit_check.gd   (CARS="0,6" to pick)
var done := false


class Stand extends Node3D:
	func mat(_t, _uv := Vector2.ONE, _tint := Color.WHITE, _e := 0.0) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		return m
	func face_uv(x: float, y: float) -> Vector2:
		return Vector2(x, y)
	func box(pos: Vector3, size: Vector3, material: ShaderMaterial, _c := false, parent: Node = self, _cell := 2.0) -> Node3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = material
		mi.position = pos
		parent.add_child(mi)
		return mi


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	var Car: GDScript = load("res://scripts/car.gd")
	var all: Array = load("res://scripts/vehicles.gd").all()
	var want := OS.get_environment("CARS")
	var stand := Stand.new()
	root.add_child(stand)
	for i in all.size():
		if want != "" and not (str(i) in want.split(",")):
			continue
		var recipe: Dictionary = all[i]
		var car = Car.new()
		stand.add_child(car)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5150
		car.build(stand, rng, recipe)
		var body: Array = recipe["body"]
		var nose: float = body[0][0]
		var tail: float = body[body.size() - 1][0]
		print("== %d %s" % [i, recipe["name"]])
		for c in car.shell.get_children():
			if not (c is MeshInstance3D and c.mesh is BoxMesh):
				continue
			var sz: Vector3 = (c.mesh as BoxMesh).size
			var p: Vector3 = c.position
			var under: float = car._surface_y(p.x, p.z)
			var gap := (p.y - sz.y / 2.0) - under
			var notes := ""
			if p.z + sz.z / 2.0 > nose + 0.01:
				notes += " PAST-NOSE %.3f" % (p.z + sz.z / 2.0 - nose)
			if p.z - sz.z / 2.0 < tail - 0.01:
				notes += " PAST-TAIL %.3f" % (tail - (p.z - sz.z / 2.0))
			print("  box %s size %s  gap %s%s" % [str(p.snappedf(0.01)), str(sz.snappedf(0.01)), ("%.3f" % gap) if under > -INF else "none", notes])
		car.free()
	return true
