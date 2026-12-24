extends SceneTree
# Act 1 played through conversations for each buyer; saved jobs; names; the title without a save.
var main; var G; var n := 0; var bad := 0
func ck(name: String, good: bool, info := "") -> void:
	if not good: bad += 1
	print(("ok   " if good else "BAD  ") + name + ("   [" + info + "]" if info != "" else ""))
func _process(_d):
	n += 1
	if n == 2:
		G = root.get_node("Game")
		print("begun without a save: ", G.get("begun"))
		G.reset_game()
		main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); current_scene = main
	if n == 120: run()
	return false
func walk(id: String, want: String) -> bool:
	var t = main.talk
	t.open_for(id)
	if not t.is_open: return false
	t.choose("talk")
	for hop in 8:
		if t.mode != "convo": break
		var pick := -1
		for i in t.replies.size():
			if str(t.replies[i].get("do", "")) == want: pick = i
		if pick >= 0:
			t.reply(pick); t.close(); return true
		for i in t.replies.size():
			if str(t.replies[i].get("next", "")) != "" and pick < 0: pick = i
		if pick < 0: break
		t.reply(pick)
	t.close(); return false
func run() -> void:
	var w = main.world; var a = main.act1
	ck("starts in the squat", main.player.global_position.distance_to(Vector3(209, 60, 98)) > 100, str(main.player.global_position))
	var names := {}; var dup := []
	for d in w.drop_points:
		if names.has(str(d.name)): dup.append(str(d.name))
		names[str(d.name)] = true
	ck("drop points: %d, names unique" % w.drop_points.size(), dup.is_empty(), str(dup))
	for buyer in [["veya", "sell_veya"], ["pike", "sell_pike"], ["gus", "sell_keel"]]:
		if a.junk != null: w.cars.erase(a.junk); a.junk.free(); a.junk = null
		G.reset_game(); a._apply_pins()
		ck(buyer[0] + ": haul", walk("nell", "haul") and a.step() == "hide", a.step())
		ck(buyer[0] + ": hide", walk("nell", "go_now") and a.step() == "tally", a.step())
		ck(buyer[0] + ": broker", walk("tally", "broker") and a.step() == "buyers", a.step())
		ck(buyer[0] + ": sell", walk(buyer[0], buyer[1]) and a.step() == "car", a.step() + " cr %d" % G.credits)
		for t in a.targets(): ck("  target %s placed" % t, a._target_pos(t) != null)
		var m = w.find_child("*iren*", true, false)
		var before = G.credits
		var use = null
		for s in w.story.get_children() if w.story is Node else []:
			if s.has_method("buy_junk_car"): use = s
		if use == null: use = find_with(root, "buy_junk_car")
		if use != null: use.buy_junk_car()
		ck(buyer[0] + ": car bought", a.step() == "done" and a.junk != null, a.step() + " cr %d" % G.credits)
	# threaten without end
	G.credits = 0; G.day = 20
	for i in 5: main.talk.open_for("gus"); main.talk.choose("threaten"); main.talk.close()
	ck("threaten: pays once", G.credits == 40, str(G.credits))
	# a saved parcel finds its drop point in a rebuilt world
	w.accept_offer(0); var want = str(w.target_drop.name); G.save_game()
	w.target_drop = null; w.marker.visible = false; G.has_parcel = false; G.load_game()
	var line = w.delivery_hint(main.player)
	ck("saved parcel: marker and HUD line back", w.target_drop != null and str(w.target_drop.name) == want and w.marker.visible, line)
	w._drop_use(w.target_drop); ck("saved parcel: delivered", not G.has_parcel)
	# title
	G.begun = false; main.title.open(); main.title.pick = 0
	ck("title: no CONTINUE before the first game", str(main.title._rows()[0][0]) == "new")
	var e := InputEventKey.new(); e.physical_keycode = KEY_ESCAPE; e.pressed = true; main.title.handle_input(e)
	ck("title: Esc does not skip into play", main.title.visible)
	G.begun = true; ck("title: CONTINUE after", str(main.title._rows()[0][0]) == "continue"); main.title.close()
	print("LOGIC2 DONE bad=", bad); quit()
func find_with(nd, m):
	if nd.has_method(m): return nd
	for c in nd.get_children():
		var r = find_with(c, m)
		if r != null: return r
	return null
