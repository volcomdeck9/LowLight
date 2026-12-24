extends SceneTree
# The rehaul market, headless: the player walks, hurries, stops, bumps the stalls and swaps view; the crowd runs for 90 s.
var n := 0; var s; var steps := 0; var bad := 0; var seen := {}
func ck(name: String, good: bool, info = "") -> void:
	if not good: bad += 1
	print("ok   " if good else "BAD  ", name, "  [", info, "]")
func _process(_d):
	n += 1
	if n == 2:
		var t := Time.get_ticks_msec()
		s = load("res://rehaul/market/market.tscn").instantiate(); root.add_child(s); s.player.stepped.connect(func(_h): steps += 1)
		print("load ms ", Time.get_ticks_msec() - t)
	if n < 10: return false
	var p = s.player
	match n:
		10: Input.action_press("walk_forward")
		310:
			ck("walks", absf(p.velocity.length() - 1.75) < 0.05 and p.hero.clip == "walk", p.velocity.length()); ck("footsteps", steps >= 7 and steps <= 16, steps); Input.action_press("sprint")
		400: ck("hurries", p.velocity.length() > 3.5 and p.hero.clip == "run", p.velocity.length()); Input.action_release("sprint"); Input.action_release("walk_forward")
		440: ck("stops", p.velocity.length() < 0.05 and p.hero.clip == "idle", p.hero.clip); Input.action_press("move_right")
		620: ck("stall holds him", p.position.x < 2.75, p.position.x); ck("camera keeps its room there", p._arm > 0.9, p._arm); Input.action_release("move_right"); p.first = true
		640: ck("first person", not p.body.visible); p.first = false; s.quality(false); p.place(Vector3(0, 0, -8), 0.0); Input.action_press("walk_forward")
		1300: ck("kerb holds him", p.position.z < 1.75, p.position.z); Input.action_release("walk_forward"); s.quality(true)
	for q in s.folk.all:
		if q["a"] == "walk":
			seen[q["state"]] = true
			if absf(q["holder"].position.x) > 2.2 or q["holder"].position.z > 1.5 or q["holder"].position.z < -39.0: ck("walker in the lane", false, q["holder"].position); quit(); return true
	if n == 5400:
		ck("walkers stop and look", seen.has("look") and seen.has("back"), seen.keys()); print("MARKET OK" if bad == 0 else "MARKET BAD"); quit()
	return false
