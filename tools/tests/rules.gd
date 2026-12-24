extends SceneTree
# Behaviour checks for the audit. Prints "ok"/"BAD" per check.
var main; var G; var n := 0; var bad := 0; var msgs := []
func ck(name: String, good: bool, info := "") -> void:
	if not good: bad += 1
	print(("ok   " if good else "BAD  ") + name + ("   [" + info + "]" if info != "" else ""))
func _process(_d):
	n += 1
	if n == 2:
		G = root.get_node("Game")
		main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
		current_scene = main
	if n == 90: run()
	return false
func say(): return "convo:" + str(main.talk.say)
func run() -> void:
	G.message.connect(func(t): msgs.append(t))
	var t = main.talk; var w = main.world; var p = main.player
	# 1 gift and favour answers stay on screen
	G.credits = 500; t.open_for("nell"); t.choose("give")
	t.reply(0)
	ck("gift: their answer is shown", t.mode == "convo", t.mode + " " + str(t.say)); t.close()
	G.social["people"]["nell"]["bond"] = 60; G.hunger = 10.0
	t.open_for("nell"); t.choose("ask"); t.reply(0)
	ck("favour: their answer is shown", t.mode == "convo", t.mode + " " + str(t.say)); t.close()
	# 2 toasts: every message of one moment is readable
	G.no_save = false
	G.take_parcel(100, 50, 60.0, "medical"); G.run_style = 2000.0; G.deliveries = 3
	msgs.clear(); G.deliver_parcel()
	var sent := msgs.duplicate()
	var seen := {}
	for i in 60 * 30:
		if main.toast.modulate.a > 0.3: seen[main.toast.text] = true
		await process_frame
	var all := "\n".join(seen.keys())
	var missing := sent.filter(func(m): return not all.contains(m))
	ck("toasts: all %d of a delivery's messages appear" % sent.size(), missing.is_empty(), "lost: " + str(missing))
	# 3 parcel survives save and load
	w.accept_offer(0)
	var drop = str(w.target_drop.name); var pay = G.parcel_pay
	G.save_game(); G.has_parcel = false; G.parcel_pay = 0; G.load_game()
	ck("parcel: job kept across save and load", G.has_parcel and G.parcel_pay == pay, drop)
	G.has_parcel = false
	# 4 a damaged save does not cost the player everything
	G.credits = 4321; G.save_game(); G.save_game()
	var f = FileAccess.open(G.SAVE_PATH, FileAccess.WRITE); f.store_string("{\"credits\": 43"); f.close()
	G.credits = 60; G.load_game()
	ck("save: a cut-off file falls back to the last good one", G.credits == 4321, str(G.credits))
	# 5 a new game starts clean
	G.cigs = 7; G.reset_game()
	ck("new game: cigarettes reset", G.cigs == 0, str(G.cigs))
	ck("new game: style score reset", G.run_style == 0.0)
	# 6 pad help names the right buttons
	G.using_pad = true
	var car = null
	for c in w.cars:
		if c.flyer: car = c; break
	p.enter_vehicle(car); car.in_cockpit = false
	var up = G.prompt_key("hover_up"); var dr = G.prompt_key("hover_drift")
	var ground = main._help_line(true, true); var air = main._air_help(car)
	ck("help: aircraft on the ground", ground.contains(dr + " drift") and ground.contains(up + " up"), ground)
	ck("help: HOVER in the air", air.contains(up + " up") and air.contains(dr + " drift"), air)
	G.using_pad = false
	# 7 passing out at the controls in the air
	car.global_position = Vector3(300, 120, 100); G.base = "penthouse"; G.debt = 0; G.credits = 500
	msgs.clear(); G.sleep(true)
	for i in 5: await process_frame
	ck("passing out mid-flight: not left flying the craft", p.vehicle == null, "still at " + str(p.global_position))
	if p.vehicle != null: p.exit_vehicle()
	# 8 eviction
	G.credits = 0; G.bank = 0; G.debt = 190; G.base = "penthouse"; G.housing = {"owned": [], "home": "", "layouts": {}}
	w.teleport(w.spawn_point, 0.0); var before = main.get_instance_id()
	G.sleep()
	for i in 200: await process_frame
	for i in 60: await process_frame
	var m2 = current_scene
	var same: bool = m2 != null and m2.get_instance_id() == before
	var at: Vector3 = m2.player.global_position if m2 != null and m2.get("player") != null else Vector3(209, 60, 98)
	ck("eviction: out of the penthouse", at.distance_to(Vector3(209, 60, 98)) > 40.0, str(m2.player.global_position if m2 != null and m2.get("player") != null else at) + " base " + G.base + (" same scene" if same else " new scene"))
	print("LOGIC DONE bad=", bad)
	quit()
