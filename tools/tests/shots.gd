extends SceneTree
# SHOTS file: name|ex,ey,ez|ax,ay,az|fov per line. One boot, many pictures.
var main; var n := 0; var list := []; var i := 0; var wait := 0; var cam: Camera3D; var t0 := 0
func _process(_d):
	n += 1
	if n == 2:
		t0 = Time.get_ticks_msec()
		for l in FileAccess.get_file_as_string(OS.get_environment("SHOTS")).split("\n", false): list.append(l.split("|"))
		main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
		print("BOOT ms ", Time.get_ticks_msec() - t0)
		root.get_node("Game").no_save = true
		root.get_node("Game").tips_on = false
	if n < 12: return false
	if n == 12:
		main.title.close(); main.build_id = "audit"
		cam = Camera3D.new(); cam.far = 7000.0
		main.player.get_parent().add_child(cam)
	if wait == 0:
		if i >= list.size(): quit(); return true
		var s = list[i]
		cam.fov = float(s[3])
		var e = s[1].split_floats(","); var a = s[2].split_floats(",")
		main.player.global_position = Vector3(e[0], e[1] + 0.2, e[2])
		main.player.visible = false
		main.player.set_physics_process(false)
		cam.global_position = Vector3(e[0], e[1], e[2]); cam.look_at(Vector3(a[0], a[1], a[2])); cam.make_current()
	wait += 1
	if wait >= int(OS.get_environment("HOLD") if OS.get_environment("HOLD") != "" else "14"):
		root.get_texture().get_image().save_png(OS.get_environment("OUT") + "/" + list[i][0] + ".png")
		print("SHOT ", list[i][0], " draws ", main.view3d.get_render_info(0, 1), " tris ", main.view3d.get_render_info(0, 0+2 if false else 1))
		wait = 0; i += 1
	return false
