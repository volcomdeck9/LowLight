extends Control
## The talk ring (GAMEPLAY.md "People and interactions"): the use control on one of the seven (cast_sim.gd's use body)
## opens a ring of actions round them: TALK, JOB, GIVE, ASK, HIRE, DATE, THREATEN, each shown only where it makes sense
## for that person (JOB for job givers, HIRE for people who would sign on, DATE for the two love interests, no THREATEN
## for a cop on shift) and greyed with the reason while bond or trust is too low (ASK needs Friend, DATE Close, HIRE
## trust 50). Pick with the D-pad or a flick of the left stick (keys W A S D), choose with A (E / Enter), leave with B
## (Esc). Time stops while it is up (Game.paused, like the phone).
## A conversation is 1-4 written lines (talk_lines.gd) and 2-3 replies; a reply's effects (bond, trust, a story beat)
## are never shown. The first TALK of a day is +2 bond; a second TALK the same day gets a short line. Story beats come
## from act1.gd (`node_for`, `act`). State: Game.social["people"][id] (bond, trust, met, number, last_talk, lines,
## flags, gifts, favours_used, favour_week).
## Drawn with `_draw` in the phone's palette, in canvas units (the canvas is at least 1280x960).
## Test hooks: LOWLIGHT_TALK=<id>[:talk|:give|:ask|:job|:threaten] stands the player in front of them and opens the ring
## (or that action's conversation); with LOWLIGHT_ACT1=<step> the story's node comes up.

const Cast := preload("res://scripts/cast.gd")
const Lines := preload("res://scripts/talk_lines.gd")

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const PANEL := Color("0b1020")
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const DIM := Color("4a5a6c")
const CYAN := Color("4fd6e8")
const CYAN_BG := Color("0e2f38")
const AMBER := Color("f2b441")

const RING_R := 190.0
const SLOT := Vector2(170, 50)
const BOX_W := 900.0
const FLICK := 0.6
const GIFT_CASH := 20

## Every action the ring can hold, in ring order (clockwise from the top).
const ACTIONS := ["talk", "job", "give", "ask", "hire", "date", "threaten"]
const LABEL := {"talk": "TALK", "job": "JOB", "give": "GIVE", "ask": "ASK", "hire": "HIRE", "date": "DATE",
	"threaten": "THREATEN"}

var main            # main.gd
var world
var act1            # act1.gd (may be null)
var is_open := false
var who := ""
var mode := "ring"   # ring | convo
var slots: Array = []   # [{"id", "ok", "why"}]
var sel := 0
var note := ""
var note_t := 0.0
# conversation
var speaker := ""
var say: Array = []
var replies: Array = []   # [{"t", ...effects}]
var rsel := 0
var _story_key := ""     # the story table the current node came from ("" for daily lines)
var _flick := Vector2.ZERO
var _hook := ""
var _hook_frames := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_hook = OS.get_environment("LOWLIGHT_TALK")


func person(id: String) -> Dictionary:
	return Game.social["people"].get(id, {})


# --- open, close -------------------------------------------------------------------------------------------

func open_for(id: String) -> void:
	if is_open or not Cast.PEOPLE.has(id) or not Game.social["people"].has(id):
		return
	who = id
	is_open = true
	visible = true
	Game.paused = true
	mode = "ring"
	note = ""
	_build_slots()
	sel = 0
	queue_redraw()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	Game.paused = false
	Game.save_game()


func _build_slots() -> void:
	slots = []
	var spec: Dictionary = Cast.PEOPLE[who]
	var st := person(who)
	var lines: Dictionary = Lines.LINES.get(who, {})
	var traits: Dictionary = spec["traits"]
	for a in ACTIONS:
		var ok := true
		var why := ""
		match a:
			"job":
				if not lines.has("job"):
					continue
			"ask":
				if int(st["bond"]) < 40:
					ok = false
					why = "needs FRIEND"
				elif _favours_left() <= 0:
					ok = false
					why = "none left this week"
			"hire":
				if str(traits.get("hire", "never")) == "never":
					continue
				if int(st["trust"]) < 50:
					ok = false
					why = "needs more trust"
			"date":
				if not bool(traits.get("romance", false)):
					continue
				if int(st["bond"]) < 60:
					ok = false
					why = "needs CLOSE"
			"threaten":
				if who == "pike" and _activity("pike") == "patrol":
					continue   # not a cop on shift
		slots.append({"id": a, "ok": ok, "why": why})


func _activity(id: String) -> String:
	var c = world.get("cast") if world != null else null
	if c == null or not c.on.has(id):
		return ""
	return str(c.on[id]["act"])


func _favours_left() -> int:
	var st := person(who)
	var week := Game.day / 7
	if int(st.get("favour_week", 0)) != week:
		st["favour_week"] = week
		st["favours_used"] = 0
	var have := 1 + maxi(0, int(st["bond"]) - 40) / 20
	return have - int(st.get("favours_used", 0))


# --- input -----------------------------------------------------------------------------------------------

## Every event while the ring is up comes here (main.gd), pads raw.
func handle_input(event: InputEvent) -> void:
	var dir := Vector2.ZERO
	var use := false
	var back := false
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k == KEY_W or k == KEY_UP: dir = Vector2.UP
		elif k == KEY_S or k == KEY_DOWN: dir = Vector2.DOWN
		elif k == KEY_A or k == KEY_LEFT: dir = Vector2.LEFT
		elif k == KEY_D or k == KEY_RIGHT: dir = Vector2.RIGHT
		elif k == KEY_E or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE: use = true
		elif k == KEY_ESCAPE or k == KEY_TAB or k == KEY_BACKSPACE: back = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: dir = Vector2.UP
			JOY_BUTTON_DPAD_DOWN: dir = Vector2.DOWN
			JOY_BUTTON_DPAD_LEFT: dir = Vector2.LEFT
			JOY_BUTTON_DPAD_RIGHT: dir = Vector2.RIGHT
			JOY_BUTTON_A: use = true
			JOY_BUTTON_B: back = true
	elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		var v := Vector2(Input.get_joy_axis(event.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(event.device, JOY_AXIS_LEFT_Y))
		if mode == "ring":
			if v.length() > FLICK:
				_pick_angle(v.angle())
			return
		# conversation: a flick up or down moves one reply
		if v.length() < 0.35:
			_flick = Vector2.ZERO
		elif absf(v.y) > FLICK and _flick == Vector2.ZERO:
			_flick = Vector2(0, signf(v.y))
			dir = _flick
	if mode == "ring":
		if back:
			close()
		elif use:
			choose(str(slots[sel]["id"]))
		elif dir == Vector2.LEFT:
			sel = (sel - 1 + slots.size()) % slots.size()
		elif dir == Vector2.RIGHT:
			sel = (sel + 1) % slots.size()
		elif dir != Vector2.ZERO:
			_pick_angle(dir.angle())
	else:
		if back:
			_end_convo()
		elif use:
			reply(rsel)
		elif dir == Vector2.UP and not replies.is_empty():
			rsel = (rsel - 1 + replies.size()) % replies.size()
		elif dir == Vector2.DOWN and not replies.is_empty():
			rsel = (rsel + 1) % replies.size()
	queue_redraw()


func _slot_angle(i: int) -> float:
	return -PI / 2.0 + TAU * float(i) / float(maxi(1, slots.size()))


func _pick_angle(a: float) -> void:
	var best := 0
	var best_d := INF
	for i in slots.size():
		var d := absf(angle_difference(a, _slot_angle(i)))
		if d < best_d:
			best_d = d
			best = i
	sel = best


# --- actions -----------------------------------------------------------------------------------------------

## Does a ring action (tests call it directly).
func choose(action: String) -> void:
	var slot: Dictionary = {}
	for s in slots:
		if s["id"] == action:
			slot = s
	if slot.is_empty():
		return
	if not bool(slot["ok"]):
		_flash("Not yet: " + str(slot["why"]))
		return
	var lines: Dictionary = Lines.LINES.get(who, {})
	var st := person(who)
	match action:
		"talk": _talk()
		"job": _node(lines.get("job", {"say": ["Nothing for you today."]}), "")
		"give": _give_menu()
		"ask": _ask_menu()
		"hire":
			_say([str(lines.get("hire", "Ask me again when you've got a crew worth joining."))])
		"date":
			st["flags"]["date_asked"] = Game.day
			_say([str(lines.get("date", "Maybe. Ask me another night."))])
		"threaten": _threaten()


func _talk() -> void:
	var st := person(who)
	var lines: Dictionary = Lines.LINES.get(who, {})
	var first_today := int(st["last_talk"]) != Game.day
	if first_today:
		st["last_talk"] = Game.day
		_bond(2)
	st["last_contact"] = Game.day
	st["met"] = true
	st["number"] = true
	var key: String = act1.node_for(who, st["lines"]) if act1 != null else ""
	if key != "":
		_story_key = "story"
		_open_story(key)
		return
	if first_today:
		var daily: Array = lines.get("daily", [])
		if not daily.is_empty():
			var n := int(st["flags"].get("daily_n", 0))
			st["flags"]["daily_n"] = n + 1
			_node(daily[n % daily.size()], "")
			return
	var again: Array = lines.get("again", ["..."])
	_say([str(again[(Game.day + int(Game.minutes)) % again.size()])])


func _open_story(key: String) -> void:
	var st := person(who)
	var node: Dictionary = (Lines.LINES[who]["story"] as Dictionary).get(key, {})
	if not (st["lines"] as Array).has("story:" + key):
		(st["lines"] as Array).append("story:" + key)
	_node(node, "story")


func _node(node: Dictionary, table: String) -> void:
	_story_key = table
	speaker = str(Cast.PEOPLE[who]["short"])
	say = node.get("say", ["..."])
	replies = (node.get("replies", []) as Array).duplicate()
	if replies.is_empty():
		replies = [{"t": "..."}]
	rsel = 0
	mode = "convo"
	queue_redraw()


func _say(text: Array) -> void:
	_node({"say": text, "replies": []}, "")


## Picks reply `i` of the conversation (tests call it directly).
func reply(i: int) -> void:
	if mode != "convo" or replies.is_empty():
		return
	var r: Dictionary = replies[clampi(i, 0, replies.size() - 1)]
	if r.has("bond"):
		_bond(int(r["bond"]))
	if r.has("trust"):
		var st := person(who)
		st["trust"] = clampi(int(st["trust"]) + int(r["trust"]), Cast.TRUST_MIN, Cast.TRUST_MAX)
	var ends := false
	var what := str(r.get("do", ""))
	if what != "":
		if what.begins_with("gift_") or what.begins_with("ask_"):
			ends = _local(what)
		elif act1 != null:
			ends = act1.act(what)
	if ends:
		close()
		return
	var nxt := str(r.get("next", ""))
	if nxt != "" and _story_key == "story":
		_open_story(nxt)
		return
	_end_convo()


func _end_convo() -> void:
	mode = "ring"
	_build_slots()
	sel = clampi(sel, 0, slots.size() - 1)
	queue_redraw()


func _bond(d: int) -> void:
	var st := person(who)
	st["bond"] = clampi(int(st["bond"]) + d, Cast.BOND_MIN, Cast.BOND_MAX)


# GIVE: cash, or a cigarette from the pack (the gift list sold at stalls is not built yet).
func _give_menu() -> void:
	var r: Array = []
	if Game.credits >= GIFT_CASH:
		r.append({"t": "Give %d cr." % GIFT_CASH, "do": "gift_cash"})
	if Game.cigs > 0:
		r.append({"t": "Give a cigarette.", "do": "gift_cigs"})
	r.append({"t": "Never mind."})
	speaker = "YOU"
	_story_key = ""
	say = ["What do you give %s?" % str(Cast.PEOPLE[who]["short"])]
	replies = r
	rsel = 0
	mode = "convo"


func _ask_menu() -> void:
	var r: Array = []
	for f in Cast.PEOPLE[who]["favours"]:
		r.append({"t": _favour_label(str(f)), "do": "ask_" + str(f)})
	r.append({"t": "Never mind."})
	speaker = "YOU"
	_story_key = ""
	say = ["Ask %s for a favour." % str(Cast.PEOPLE[who]["short"])]
	replies = r
	rsel = 0
	mode = "convo"


static func _favour_label(f: String) -> String:
	return {"meal": "A meal.", "bed": "A bed for the night.", "patch_up": "Patch me up.", "law_heat": "Make my name go away.",
		"street_heat": "Call the street off me.", "backup": "Send some backup.", "introduction": "An introduction.",
		"loaner_car": "Lend me a car.", "sea_ride": "A ride by sea."}.get(f, f.capitalize() + ".")


## Gifts and favours. Returns true if the ring should close.
func _local(what: String) -> bool:
	var st := person(who)
	var spec: Dictionary = Cast.PEOPLE[who]
	var lines: Dictionary = Lines.LINES.get(who, {})
	if what.begins_with("gift_"):
		var tag := what.substr(5)
		if tag == "cash":
			if Game.credits < GIFT_CASH:
				return false
			Game.credits -= GIFT_CASH
		elif tag == "cigs":
			if not Game.take_cig():
				return false
		var answer := str(lines.get("meh", "Thanks."))
		if tag == "cash":
			answer = str(lines.get("cash", answer))
			# cash to Pike or Veya is a bribe: it cools that side's heat a level
			if who == "pike" and float(Game.heat["law"]) > 0.0:
				Game.heat["law"] = maxf(0.0, float(Game.heat["law"]) - 1.0)
			elif who == "veya" and float(Game.heat["street"]) > 0.0:
				Game.heat["street"] = maxf(0.0, float(Game.heat["street"]) - 1.0)
		var gifts: Dictionary = st["gifts"]
		var recent := gifts.has(tag) and Game.day - int(gifts[tag]) < 7
		if (spec["likes"] as Array).has(tag):
			_bond(3 if recent else 6)
			if tag != "cash":
				answer = str(lines.get("like", answer))
			if not (st["known_likes"] as Array).has(tag):
				(st["known_likes"] as Array).append(tag)
		elif (spec["hates"] as Array).has(tag):
			_bond(-5)
			answer = str(lines.get("hate", answer))
		else:
			_bond(1)
		gifts[tag] = Game.day
		_say([answer])
		return false
	# ask_<favour>
	var f := what.substr(4)
	st["favours_used"] = int(st.get("favours_used", 0)) + 1
	match f:
		"meal": Game.hunger = 100.0
		"patch_up": Game.health = 100.0
		"law_heat": Game.heat["law"] = 0.0
		"street_heat": Game.heat["street"] = 0.0
		"bed", "backup", "introduction", "loaner_car", "sea_ride":
			st["favours_used"] = int(st["favours_used"]) - 1   # not built yet: does not spend the favour
	_say([str((lines.get("ask", {}) as Dictionary).get(f, "Not now."))])
	return false


## THREATEN: the weak-willed (nerve under 0.5) give something up; everyone thinks less of you (-20 bond).
func _threaten() -> void:
	var lines: Dictionary = Lines.LINES.get(who, {})
	var nerve := float(Cast.PEOPLE[who]["traits"].get("nerve", 0.5))
	_bond(-20)
	var st := person(who)
	st["flags"]["threatened"] = Game.day
	if nerve < 0.5 and str(lines.get("cave", "")) != "":
		if who == "gus":
			Game.credits += 40
		_say([str(lines["cave"])])
	elif nerve <= 0.5 and str(lines.get("cave", "")) != "":
		_say([str(lines["cave"])])
	else:
		var stand := str(lines.get("stand", ""))
		_say([stand if stand != "" else "You want to try that again? Think hard first."])


func _flash(text: String) -> void:
	note = text
	note_t = 2.0
	queue_redraw()


# --- frame ---------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if note_t > 0.0:
		note_t -= delta
		if note_t <= 0.0:
			note = ""
			queue_redraw()
	if _hook != "":
		_run_hook()
	if is_open:
		queue_redraw()


## LOWLIGHT_TALK=<id>[:action]: once the cast has stood up, stands the player in front of them and opens the ring.
func _run_hook() -> void:
	_hook_frames += 1
	if _hook_frames < 8 or world == null or world.get("cast") == null:
		return
	var parts := _hook.split(":")
	var id := parts[0]
	var c = world.cast
	if not c.on.has(id):
		if _hook_frames > 600:
			_hook = ""
		return
	_hook = ""
	var npc: Node3D = c.on[id]["npc"]
	var face := Vector3(sin(npc.rotation.y), 0.0, cos(npc.rotation.y))
	var side := face.cross(Vector3.UP).normalized()
	var at: Vector3 = (c.on[id]["pos"] as Vector3) + face * 1.9 + side * 0.8   # off to one side: the camera sees past him
	var d := -face   # facing the way they face back: they stand beside him in the frame, not behind him
	world.teleport(at + Vector3(0, 0.05, 0), atan2(d.x, d.z) + PI)
	if main != null and main.player != null:
		main.player.velocity = Vector3.ZERO
	open_for(id)
	if parts.size() > 1:
		choose(parts[1])


func _draw() -> void:
	if not is_open:
		return
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.32))
	var spec: Dictionary = Cast.PEOPLE[who]
	var st := person(who)
	if mode == "ring":
		var c := Vector2(sz.x * 0.66, sz.y * 0.42)   # right of centre, so the person stays in view
		# the centre plate: name, role, how they see you
		_plate(Rect2(c - Vector2(150, 54), Vector2(300, 108)), CYAN_BG.darkened(0.3), LINE2)
		_text(HEAD, c + Vector2(-140, -16), str(spec["name"]) if bool(st["met"]) else "?", 24, FG, 280)
		_text(MONO, c + Vector2(-140, 10), str(spec["role"]).to_upper(), 13, MUTE, 280)
		var words := "%s  //  %s" % [Cast.bond_word(int(st["bond"])).to_upper(), Cast.trust_word(int(st["trust"])).to_upper()]
		_text(MONO, c + Vector2(-140, 34), words if bool(st["met"]) else "STRANGER", 13, AMBER, 280)
		var story: bool = act1 != null and act1.node_for(who, st["lines"]) != ""
		for i in slots.size():
			var a := _slot_angle(i)
			var p := c + Vector2(cos(a), sin(a)) * Vector2(RING_R * 1.25, RING_R)
			var r := Rect2(p - SLOT / 2.0, SLOT)
			var on := i == sel
			var ok := bool(slots[i]["ok"])
			_plate(r, CYAN_BG if on else PANEL, AMBER if on else LINE2)
			var col := (AMBER if on else FG) if ok else DIM
			var label: String = LABEL[slots[i]["id"]]
			_text(HEAD, Vector2(r.position.x, p.y + (2 if ok else -4)), label, 20, col, SLOT.x, HORIZONTAL_ALIGNMENT_CENTER)
			if not ok:
				_text(MONO, Vector2(r.position.x, p.y + 16), str(slots[i]["why"]).to_upper(), 10, DIM, SLOT.x, HORIZONTAL_ALIGNMENT_CENTER)
			if slots[i]["id"] == "talk" and story:
				draw_circle(r.position + Vector2(SLOT.x - 12, 12), 5.0, AMBER)
		if note != "":
			_text(MONO, Vector2(0, c.y + RING_R + 50), note.to_upper(), 15, AMBER, sz.x, HORIZONTAL_ALIGNMENT_CENTER)
		var pick := "L-stick / D-pad" if Game.using_pad else "W A S D"
		_hint("%s pick     %s choose     %s leave" % [pick, Game.prompt_for({"key": KEY_E, "pad": JOY_BUTTON_A}),
			Game.prompt_for({"key": KEY_ESCAPE, "pad": JOY_BUTTON_B})])
	else:
		var h := 120.0 + 24.0 * say.size() + 34.0 * replies.size()
		var r := Rect2(Vector2((sz.x - BOX_W) / 2.0, sz.y - h - 110.0), Vector2(BOX_W, h))
		_plate(r, PANEL, LINE2)
		_text(HEAD, r.position + Vector2(26, 38), speaker, 22, AMBER, 600)
		var y := r.position.y + 74.0
		for line in say:
			_text(MONO, Vector2(r.position.x + 26, y), str(line), 17, FG, BOX_W - 52)
			y += 24.0
		y += 14.0
		draw_line(Vector2(r.position.x + 20, y - 14), Vector2(r.end.x - 20, y - 14), LINE)
		for i in replies.size():
			var on := i == rsel
			if on:
				draw_rect(Rect2(r.position.x + 16, y - 6, BOX_W - 32, 30), CYAN_BG)
				draw_rect(Rect2(r.position.x + 16, y - 6, 4, 30), AMBER)
			_text(HEAD, Vector2(r.position.x + 32, y + 15), str(replies[i]["t"]), 18, AMBER if on else MUTE, BOX_W - 64)
			y += 34.0
		var pick := "D-pad" if Game.using_pad else "W/S"
		_hint("%s pick     %s say it     %s back" % [pick, Game.prompt_for({"key": KEY_E, "pad": JOY_BUTTON_A}),
			Game.prompt_for({"key": KEY_ESCAPE, "pad": JOY_BUTTON_B})])


func _hint(text: String) -> void:
	_text(MONO, Vector2(0, size.y - 60.0), text, 15, MUTE, size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _plate(r: Rect2, fill: Color, edge: Color) -> void:
	var k := 10.0
	var pts := PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - k),
		r.end - Vector2(k, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(0, k)])
	draw_colored_polygon(pts, Color(fill, 0.94))
	pts.append(pts[0])
	draw_polyline(pts, edge, 1.5)


func _text(font: Font, at: Vector2, text: String, fs: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, at, text, align, width, fs, col)
