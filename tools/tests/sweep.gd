extends SceneTree
# Opens every phone app and page, sits in every vehicle, enters every home, visits every delivery point.
var main; var G; var n := 0
func _process(_d):
	n += 1
	if n == 2:
		G = root.get_node("Game"); G.no_save = true
		main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); current_scene = main
	if n == 120: run()
	return false
func w8(k): for i in k: await process_frame
func key(k):
	var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true; main._input(e)
func run() -> void:
	var w = main.world; var p = main.player
	for a in main.phone.APPS:
		main.phone.open(str(a[0])); await w8(6)
		for k in [KEY_S, KEY_S, KEY_D, KEY_A, KEY_W]: key(k); await w8(1)
		if main.phone.is_open: main.phone.close()
		await w8(4)
	print("apps ", main.phone.APPS.size())
	for car in w.cars:
		w.teleport(car.global_position + Vector3(0, 1, 0), 0.0); await w8(2)
		p.enter_vehicle(car); await w8(4)
		Input.action_press("drive_gas"); await w8(40); Input.action_release("drive_gas")
		car.toggle_camera(); await w8(4); car.toggle_camera(); await w8(2)
		p.exit_vehicle(); await w8(3)
	print("vehicles ", w.cars.size())
	for id in main.housing.order: main.housing.enter(id); await w8(8); main.housing.leave(id); await w8(3)
	print("homes ", main.housing.order.size())
	for d in w.drop_points: w.teleport(d.global_position + Vector3(0, 1, 0), 0.0); await w8(20)
	print("drops ", w.drop_points.size())
	for id in ["nell", "tally", "veya", "pike", "gus", "miren", "roan"]:
		G.social["people"][id]["bond"] = 80; G.social["people"][id]["trust"] = 60; G.credits = 500
		for a in ["talk", "job", "give", "ask", "hire", "date"]:
			main.talk.open_for(id); main.talk.choose(a); await w8(2); main.talk.reply(0); await w8(1); main.talk.close()
	print("talk ok")
	w.teleport(Vector3(60, 0.3, -99), 0.0)
	G.heat["law"] = 4.0; G.heat["street"] = 3.0; await w8(1500)
	print("heat: enemies ", w.enemies.list.size(), " health ", G.health, " reprints ", G.reprints)
	G.hurt(500.0, "shot"); await w8(120)
	print("reprint at ", p.global_position)
	print("SOAK DONE"); quit()
