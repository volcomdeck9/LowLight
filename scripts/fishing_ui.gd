extends Control
## Fishing's screens, drawn in the phone and computer's palette and fonts, in window units at 960 high:
## - the mode's gauge, bottom centre: the cast's power meter, the wait line, the strike plate, and in a fight the
##   TENSION arc (slack, weak, the safe band, strain, the snapping zone) over the LINE bar, with the run arrows either
##   side (the lit one is the way the fish runs; lean the other way) and the two controls as glyphs;
## - the catch card, sliding in from the right: the fish turning in a small 3D view of its own (a SubViewport with
##   its own world, drawn only while the card is up), name, stars, a line about it, length, weight, value, NEW and
##   RECORD pills, and where it went (the cooler, or back if that is full);
## - the tackle kiosk's menu (`menu`): RODS, BAIT, SELL. main.gd turns pad buttons into keys (`_pad_key`) and hands
##   them to `menu_input`; the game is paused while it is up.
## It only reads fishing.gd and calls its helpers; every control is named through Game.prompt_key.

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const Data := preload("res://scripts/fish_data.gd")
const FishMesh := preload("res://scripts/fish_mesh.gd")
const Tackle := preload("res://scripts/tackle.gd")

const BG := Color("04050b")
const PANEL := Color("0b1020")
const PANEL2 := Color("111a30")
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const CYAN := Color("4fd6e8")
const CYAN2 := Color("27a3b4")
const CYAN_BG := Color("0e2f38")
const AMBER := Color("f2b441")
const AMBER_BG := Color("2f240c")
const MAGENTA := Color("ff3d9a")
const GREEN := Color("4dffb0")
const INK := Color("04050b")
const RARE_INK := [MUTE, GREEN, CYAN, AMBER, MAGENTA]

const ARC_FROM := PI + 0.42       # tension 0
const ARC_TO := TAU - 0.42        # tension ARC_MAX
const ARC_MAX := 1.15
const ARC_R := 150.0
const CARD := Vector2(430, 560)
const STAGE_AT := Vector3(0.0, 5000.0, 0.0)   # the card's fish stands far above the city, clear of its lights
const TABS := ["RODS", "BAIT", "SELL"]
const SELL_ROWS := 8

var fishing                    # fishing.gd
var menu := false
var tab := 0
var row := 0
var top := 0
var note := ""
var buyer := {}                # a fish buyer's list (noodle counter, Nell's stall): title, rate, own (label), act
var card := {}
var card_t := 0.0              # 0 away .. 1 in
var card_up := false
var stage: SubViewport
var stage_fish: MeshInstance3D
var _spin := 0.0
var _s := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS    # the menu is used while the game is paused
	stage = SubViewport.new()
	stage.size = Vector2i(760, 440)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.8
	cam.near = 0.05
	cam.far = 10.0
	stage.add_child(cam)
	cam.global_position = STAGE_AT + Vector3(0.05, 0.02, 3.0)
	stage_fish = MeshInstance3D.new()
	stage.add_child(stage_fish)
	stage_fish.global_position = STAGE_AT


func _process(delta: float) -> void:
	card_t = move_toward(card_t, 1.0 if card_up else 0.0, delta / 0.28)
	if card_up or card_t > 0.0:
		_spin += delta
		var len := 1.0
		if not card.is_empty() and Data.is_junk(str(card["id"])):
			len = 2.2
		var tilt := 0.0
		if not card.is_empty() and str(Data.by_id(str(card["id"])).get("shape", "")) == "flat":
			tilt = 1.15    # a flat fish is shown from above
		stage_fish.transform = Transform3D(Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, 0.5 * sin(_spin * 0.9)) * Basis(Vector3(0, 0, 1), 0.06 * sin(_spin * 1.7)), STAGE_AT).scaled_local(Vector3.ONE * len)
	var show: bool = menu or card_t > 0.0 or (fishing != null and fishing.active())
	visible = show
	if show:
		queue_redraw()


# --- the card ----------------------------------------------------------------------------------

func show_card(entry: Dictionary) -> void:
	card = entry
	card_up = true
	_spin = 0.0
	var id := str(entry["id"])
	stage_fish.mesh = FishMesh.mesh(id)
	stage_fish.material_override = fishing.fish_material(id)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func hide_card() -> void:
	card_up = false
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED


# --- the kiosk menu ----------------------------------------------------------------------------

## A fish buyer's list: its own thing first (eat here, buy a skewer), then SELL THE FISH and each fish at `rate` of its
## value. Junk is listed but not bought.
func open_buyer(title: String, rate: float, own: String, act: Callable) -> void:
	if menu:
		return
	open_menu()
	buyer = {"title": title, "rate": rate, "own": own, "act": act}
	row = 1
	top = 0


func open_menu() -> void:
	if menu:
		return
	buyer = {}
	menu = true
	tab = 0 if int(fishing.st().get("rod", 0)) == 0 or (fishing.st()["cooler"] as Array).is_empty() else 2
	row = 0
	top = 0
	note = ""
	Game.paused = true
	fishing._snd("ui_open")


func close_menu() -> void:
	menu = false
	Game.paused = false
	fishing._snd("ui_close")
	var then: Callable = buyer.get("then", Callable())
	buyer = {}
	if then.is_valid():
		then.call()


func _rows() -> int:
	if not buyer.is_empty():
		return 2 + (fishing.st()["cooler"] as Array).size()
	match tab:
		0: return 3
		1: return Data.BAIT_ORDER.size() + 1
	return 1 + (fishing.st()["cooler"] as Array).size()


func menu_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var n := _rows()
	if key == KEY_ESCAPE or key == KEY_TAB:
		close_menu()
		return
	if key == KEY_W or key == KEY_UP:
		row = (row + n - 1) % n
		note = ""
		fishing._snd("ui_move")
	elif key == KEY_S or key == KEY_DOWN:
		row = (row + 1) % n
		note = ""
		fishing._snd("ui_move")
	elif (key == KEY_A or key == KEY_LEFT or key == KEY_D or key == KEY_RIGHT) and buyer.is_empty():
		tab = (tab + (TABS.size() - 1 if key == KEY_A or key == KEY_LEFT else 1)) % TABS.size()
		row = 0
		top = 0
		note = ""
		fishing._snd("ui_switch")
	elif key == KEY_E or key == KEY_ENTER or key == KEY_KP_ENTER:
		_choose()
	if not menu:
		return
	row = clampi(row, 0, _rows() - 1)
	if tab == 2 or not buyer.is_empty():
		top = clampi(top, row - SELL_ROWS + 1, row)
		top = clampi(top, 0, maxi(0, _rows() - SELL_ROWS))
	queue_redraw()


func _choose() -> void:
	var before := Game.credits
	if not buyer.is_empty():
		var rate := float(buyer["rate"])
		if row == 0:
			buyer["then"] = buyer["act"]   # eat (or buy the skewer) once the list is closed and time runs again
			close_menu()
			return
		elif row == 1:
			var got: int = fishing.sell_fish(rate)
			note = "SOLD THE FISH. +%d CR" % got if got > 0 else "NO FISH TO SELL"
		else:
			var f: Dictionary = (fishing.st()["cooler"] as Array)[row - 2]
			if Data.is_junk(str(f["id"])):
				note = "NOT BOUGHT HERE. THE KIOSKS TAKE SCRAP"
			else:
				note = "SOLD. +%d CR" % fishing.sell_at(row - 2, rate)
		fishing._snd("ui_select" if Game.credits != before else "ui_back")
		return
	match tab:
		0:
			note = fishing.buy_rod(row + 1)
		1:
			if row < Data.BAIT_ORDER.size():
				note = fishing.buy_bait(Data.BAIT_ORDER[row])
			else:
				fishing.use_bait("")
				note = "BARE HOOK"
		2:
			if row == 0:
				var got: int = fishing.sell_all()
				note = "SOLD THE LOT. +%d CR" % got if got > 0 else "THE COOLER IS EMPTY"
			else:
				var got: int = fishing.sell_one(row - 1)
				note = "SOLD. +%d CR" % got
	fishing._snd("ui_select" if Game.credits != before or not note.begins_with("NOT") else "ui_back")


# --- drawing helpers -----------------------------------------------------------------------------

func _t(font: Font, pos: Vector2, text: String, font_size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, font_size, colour)


func _chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
	])


func _module(r: Rect2, cut: float, fill: Color, border: Color, width := 1.5) -> void:
	var pts := _chamfer(r, cut)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, border, width)


func _pill(pos: Vector2, text: String, colour: Color, solid := false, font_size := 11) -> float:
	var wd := MONO.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 12.0
	var r := Rect2(pos, Vector2(wd, font_size + 7.0))
	if solid:
		draw_rect(r, colour)
	else:
		draw_rect(r, colour, false, 1.0)
	_t(MONO, pos + Vector2(6, font_size + 1.5), text, font_size, INK if solid else colour)
	return wd


## A control's glyph: a round button for a pad's face buttons, else a keycap. Returns its width.
func _glyph(pos: Vector2, name: String, lit := true) -> float:
	var ink := FG if lit else MUTE
	if Game.using_pad and name.length() == 1 and "ABXY".contains(name):
		var hue: Color = {"A": Color("5fbf78"), "B": Color("d0605e"), "X": Color("5d8fd6"), "Y": Color("d6b85a")}[name]
		draw_circle(pos + Vector2(13, 13), 13.0, Color(hue, 0.9 if lit else 0.4))
		_t(HEAD, pos + Vector2(0, 19), name, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 26.0)
		return 26.0
	var wd := maxf(26.0, MONO.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0)
	var r := Rect2(pos, Vector2(wd, 26))
	draw_rect(r, PANEL2)
	draw_rect(r, ink, false, 1.5)
	draw_rect(Rect2(pos + Vector2(2, 22), Vector2(wd - 4, 2)), Color(ink, 0.5))
	_t(MONO, pos + Vector2(0, 18), name, 13, ink, HORIZONTAL_ALIGNMENT_CENTER, wd)
	return wd


## Glyph, then a label; returns the width used.
func _hint(pos: Vector2, action: String, label: String, lit := true) -> float:
	var x := 0.0
	for part in Game.prompt_key(action).split("/"):
		x += _glyph(pos + Vector2(x, 0), part, lit) + 4.0
	_t(MONO, pos + Vector2(x + 4, 18), label, 13, FG if lit else MUTE)
	return x + 12.0 + MONO.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x


func _hint_width(action: String, label: String) -> float:
	var x := 0.0
	for part: String in Game.prompt_key(action).split("/"):
		var pad_face := Game.using_pad and part.length() == 1 and "ABXY".contains(part)
		x += (26.0 if pad_face else maxf(26.0, MONO.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0)) + 4.0
	return x + 12.0 + MONO.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x


## A row of hints centred on x.
func _hints(centre: Vector2, list: Array) -> void:
	var total := 0.0
	for h in list:
		total += _hint_width(h[0], h[1]) + 22.0
	var x := centre.x - (total - 22.0) * 0.5
	for h in list:
		x += _hint(Vector2(x, centre.y), h[0], h[1]) + 22.0


## A fish's side view, `wide` across, centred on `c`.
func _fish(c: Vector2, wide: float, id: String, fill: Color, edge := Color(0, 0, 0, 0)) -> void:
	var pts := FishMesh.outline(id)
	var x0 := INF
	var x1 := -INF
	for p in pts:
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
	var k := wide / maxf(x1 - x0, 0.01)
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + Vector2((p.x - (x0 + x1) * 0.5) * k, p.y * k))
	if Geometry2D.triangulate_polygon(out).size() >= 3:
		draw_colored_polygon(out, fill)
	if edge.a > 0.0:
		out.append(out[0])
		draw_polyline(out, edge, 1.2)


func _wrap(text: String, font: Font, font_size: int, width: float) -> Array:
	var lines := []
	var cur := ""
	for word in text.split(" "):
		var trial := word if cur == "" else cur + " " + word
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	return lines


func _stars(pos: Vector2, n: int, colour: Color) -> void:
	for i in 5:
		var c := pos + Vector2(20.0 * i + 8.0, 0.0)
		var pts := PackedVector2Array()
		for k in 10:
			var a := -PI / 2.0 + TAU * float(k) / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * (8.0 if k % 2 == 0 else 3.4))
		if i < n:
			draw_colored_polygon(pts, colour)
		else:
			pts.append(pts[0])
			draw_polyline(pts, LINE2, 1.0)


# --- drawing ---------------------------------------------------------------------------------------

func _draw() -> void:
	_s = size.y / 960.0
	var wide := size.x / _s
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_s, _s))
	if fishing != null and fishing.active() and not menu:
		_draw_mode(wide)
	if card_t > 0.0 and not card.is_empty():
		_draw_card(wide)
	if menu:
		if buyer.is_empty():
			_draw_menu(wide)
		else:
			_draw_buyer(wide)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_mode(wide: float) -> void:
	var cx := wide * 0.5
	var f = fishing
	match f.state:
		"ready", "charge":
			var r := Rect2(cx - 190, 792, 380, 64)
			_module(r, 12.0, Color(PANEL, 0.86), LINE2)
			var bait := str(f.st().get("use_bait", ""))
			var bait_text := "BARE HOOK" if bait == "" or f.bait_count(bait) <= 0 else "%s x%d" % [Data.BAITS[bait]["name"], f.bait_count(bait)]
			_t(MONO, r.position + Vector2(16, 20), "%s  //  %s" % [Data.RODS[maxi(1, f.rod_tier())]["name"], bait_text], 11, CYAN)
			var bar := Rect2(r.position + Vector2(16, 30), Vector2(r.size.x - 32, 14))
			draw_rect(bar, BG)
			draw_rect(bar, LINE2, false, 1.0)
			if f.state == "charge":
				draw_rect(Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * f.power, bar.size.y - 4)), AMBER.lerp(GREEN, f.power))
				_t(MONO, r.position + Vector2(0, 20), "%d M" % int(lerpf(f.CAST_MIN, f.CAST_MAX, f.power)), 12, FG, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 16)
			for i in range(1, 4):
				draw_line(bar.position + Vector2(bar.size.x * i / 4.0, 0), bar.position + Vector2(bar.size.x * i / 4.0, bar.size.y), LINE2)
			_t(MONO, r.position + Vector2(16, 58), "NEAR", 9, MUTE)
			_t(MONO, r.position + Vector2(0, 58), "FAR", 9, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 16)
			if f.state == "ready":
				_hints(Vector2(cx, 754), [["fish_reel", "HOLD: CAST"], ["fish_quit", "PACK UP"]])
			else:
				_hints(Vector2(cx, 754), [["fish_reel", "LET GO: CAST"]])
		"flight":
			pass
		"wait":
			var r := Rect2(cx - 190, 806, 380, 50)
			_module(r, 12.0, Color(PANEL, 0.8), LINE2)
			var dots := ".".repeat(1 + int(f.state_t * 1.5) % 3)
			_t(HEAD, r.position + Vector2(18, 23), "WAITING" + dots, 17, FG)
			var where := "%s  //  %s" % [Data.HABITATS[f.hab], Data.TIMES[Data.time_of(Game.minutes)]]
			_t(MONO, r.position + Vector2(18, 41), where, 10, CYAN2)
			if f.hot:
				_pill(Vector2(r.end.x - 118, r.position.y + 10), "FISH RISING", AMBER, true, 10)
			_hints(Vector2(cx, 768), [["fish_reel", "REEL IN"], ["fish_quit", "PACK UP"]])
		"bite":
			var r := Rect2(cx - 150, 770, 300, 86)
			_module(r, 14.0, AMBER_BG, AMBER, 2.5)
			_t(HEAD, r.position + Vector2(0, 38), "STRIKE!", 34, AMBER, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			_hints(Vector2(cx, r.position.y + 50), [["fish_reel", "NOW"]])
		"fight":
			_draw_gauge(Vector2(cx, 850))


func _arc_at(t: float) -> float:
	return lerpf(ARC_FROM, ARC_TO, clampf(t / ARC_MAX, 0.0, 1.0))


func _draw_gauge(c: Vector2) -> void:
	var f = fishing
	var plate := Rect2(c.x - 250, c.y - 196, 500, 250)
	_module(plate, 18.0, Color(PANEL, 0.82), LINE2)
	# The arc's zones.
	for z in [[0.0, f.SLACK_AT, Color(MAGENTA, 0.75)], [f.SLACK_AT, f.SAFE_LOW, LINE2], [f.SAFE_LOW, 0.85, Color(GREEN, 0.85)],
			[0.85, 1.0, AMBER], [1.0, ARC_MAX, MAGENTA]]:
		draw_arc(c, ARC_R, _arc_at(z[0]) + 0.012, _arc_at(z[1]) - 0.012, 24, z[2], 12.0)
	draw_arc(c, ARC_R - 12.0, ARC_FROM, ARC_TO, 48, LINE, 1.0)
	# Where reeling alone holds it.
	var hold := _arc_at(f.REEL_TENSION)
	draw_line(c + Vector2(cos(hold), sin(hold)) * (ARC_R - 16.0), c + Vector2(cos(hold), sin(hold)) * (ARC_R - 8.0), FG, 2.0)
	# The needle.
	var a := _arc_at(f.tension)
	var tip := c + Vector2(cos(a), sin(a)) * (ARC_R + 9.0)
	var ink := GREEN
	if f.tension > 1.0:
		ink = MAGENTA
	elif f.tension > 0.85:
		ink = AMBER
	elif f.tension < f.SAFE_LOW:
		ink = MUTE
	var nrm := Vector2(-sin(a), cos(a))
	draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a), sin(a)) * (ARC_R - 34.0), tip + nrm * 7.0, tip - nrm * 7.0]), ink)
	draw_circle(tip, 5.0, FG)
	_t(MONO, c + Vector2(-ARC_R - 54, -44), "SLACK", 10, MUTE)
	_t(MONO, c + Vector2(ARC_R + 14, -44), "SNAP", 10, MAGENTA)
	_t(HEAD, c + Vector2(-100, -92), "TENSION", 13, MUTE, HORIZONTAL_ALIGNMENT_CENTER, 200.0)
	# A word when it matters.
	var word := ""
	var word_ink := AMBER
	if f.tension > 0.92:
		word = "EASE OFF"
		word_ink = MAGENTA if f.tension > 1.0 else AMBER
	elif f.tension < 0.2:
		word = "REEL"
		word_ink = CYAN
	elif f.phase == "tell" or f.phase == "surge":
		word = "IT RUNS"
	if word != "":
		_t(HEAD, c + Vector2(-100, -62), word, 22, word_ink, HORIZONTAL_ALIGNMENT_CENTER, 200.0)
	# The run arrows: the lit one is the way it goes.
	for sgn in [-1.0, 1.0]:
		var on: bool = f.dir == sgn and f.phase != "rest"
		var base := c + Vector2(sgn * 208.0, -120.0)
		var col: Color = (AMBER if on else LINE2)
		for k in 2:
			var o := base + Vector2(sgn * 14.0 * k, 0)
			draw_colored_polygon(PackedVector2Array([o + Vector2(sgn * 14.0, 0), o + Vector2(0, -13), o + Vector2(0, 13)]), Color(col, 1.0 if k == 0 or on else 0.5))
	if f.phase != "rest":
		var lean := "move_left" if f.dir > 0.0 else "move_right"
		var at := c + Vector2(-f.dir * 208.0 - 36.0, -168.0)
		_t(MONO, at + Vector2(-12, -4), "LEAN", 10, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 96.0)
		_glyph(at + Vector2(22, 0), Game.prompt_key(lean), true)
	# Line won.
	var bar := Rect2(c + Vector2(-150, -28), Vector2(300, 12))
	draw_rect(bar, BG)
	draw_rect(bar, LINE2, false, 1.0)
	draw_rect(Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * f.progress, bar.size.y - 4)), CYAN)
	_fish(bar.position + Vector2(bar.size.x * (1.0 - f.progress) * 0.0 + (bar.size.x - 4) * f.progress, -10.0), 30.0, "sprat", FG)
	_t(MONO, bar.position + Vector2(0, 26), "LINE", 10, MUTE)
	_t(MONO, bar.position + Vector2(0, 26), "LANDED", 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x)
	_hints(Vector2(c.x, c.y + 12.0), [["fish_reel", "HOLD: REEL"], ["move_left", "LEAN"], ["fish_quit", "CUT LOOSE"]])


func _draw_card(wide: float) -> void:
	var eased := 1.0 - pow(1.0 - card_t, 3.0)
	var home := Vector2(wide - CARD.x - 70.0, 150.0)
	var p := Vector2(lerpf(wide + 20.0, home.x, eased), home.y)
	var r := Rect2(p, CARD)
	var id := str(card["id"])
	var s := Data.by_id(id)
	var junk := Data.is_junk(id)
	var rar := 0 if junk else int(s["rar"])
	var ink: Color = MUTE if junk else RARE_INK[rar]
	draw_rect(Rect2(p + Vector2(8, 10), CARD), Color(0, 0, 0, 0.45))
	_module(r, 22.0, Color(PANEL, 0.96), ink, 2.0)
	draw_rect(Rect2(p, Vector2(4, 60)), ink)
	_t(MONO, p + Vector2(22, 30), "S A L V A G E" if junk else "C A T C H", 11, CYAN2)
	var x := CARD.x - 22.0
	if card.get("record", false):
		x -= MONO.get_string_size("RECORD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
		_pill(p + Vector2(x, 16), "RECORD", AMBER, true)
		x -= 8.0
	if card.get("new", false):
		x -= MONO.get_string_size("NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
		_pill(p + Vector2(x, 16), "NEW", GREEN, true)
	# The fish.
	var view := Rect2(p + Vector2(22, 48), Vector2(CARD.x - 44, (CARD.x - 44) * 440.0 / 760.0))
	draw_rect(view, BG)
	for i in 6:
		draw_line(view.position + Vector2(0, view.size.y * i / 6.0), view.position + Vector2(view.size.x, view.size.y * i / 6.0), Color(LINE, 0.6))
	draw_texture_rect(stage.get_texture(), view, false)
	draw_rect(view, LINE2, false, 1.0)
	var y := view.end.y - p.y + 40.0    # from here down, y is measured from the card's top
	_t(HEAD, p + Vector2(22, y), str(s["name"]), 30, FG)
	y += 22.0
	if not junk:
		_stars(p + Vector2(22, y), Data.STARS[rar], ink)
		_t(MONO, p + Vector2(132, y + 5), str(Data.RARITY[rar]), 11, ink)
	else:
		_t(MONO, p + Vector2(22, y + 5), "NOT A FISH", 11, MUTE)
	y += 30.0
	for ln in _wrap(str(s["line"]), MONO, 12, CARD.x - 48.0):
		_t(MONO, p + Vector2(22, y), ln, 12, Color(FG, 0.8))
		y += 17.0
	y += 14.0
	draw_line(p + Vector2(22, y - 12), p + Vector2(CARD.x - 22, y - 12), LINE2)
	var cols := [["LENGTH", "%.1f CM" % float(card["cm"]) if not junk else "-"], ["WEIGHT", "%.2f KG" % float(card["kg"])], ["WORTH", "%d CR" % int(card["value"])]]
	for i in cols.size():
		var cx := p.x + 22.0 + (CARD.x - 44.0) * i / 3.0
		_t(MONO, Vector2(cx, p.y + y + 4), cols[i][0], 10, MUTE)
		_t(HEAD, Vector2(cx, p.y + y + 28), cols[i][1], 20, AMBER if i == 2 else FG)
	y += 52.0
	var n := (fishing.st()["cooler"] as Array).size()
	if card.get("kept", true):
		_t(MONO, p + Vector2(22, y), "INTO THE COOLER  %d / %d" % [n, Data.COOLER], 11, GREEN)
	else:
		_t(MONO, p + Vector2(22, y), "COOLER FULL: LET GO", 11, MAGENTA)
	_hints(Vector2(p.x + CARD.x * 0.5, r.end.y - 40.0), [["fish_reel", "CARRY ON"]])


func _draw_menu(wide: float) -> void:
	var f = fishing
	draw_rect(Rect2(0, 0, wide, 960), Color(BG, 0.55))
	var r := Rect2(wide * 0.5 - 390, 170, 780, 610)
	draw_rect(Rect2(r.position + Vector2(10, 12), r.size), Color(0, 0, 0, 0.5))
	_module(r, 26.0, Color(PANEL, 0.97), LINE2, 2.0)
	var p := r.position
	_fish(p + Vector2(54, 44), 54.0, "rustscale", CYAN)
	_t(HEAD, p + Vector2(92, 54), Tackle.SHOP, 30, FG)
	_t(MONO, p + Vector2(94, 74), "RODS  //  BAIT  //  WE BUY WHAT YOU PULL UP", 10, CYAN2)
	_t(HEAD, p + Vector2(0, 52), "%d CR" % Game.credits, 24, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 30)
	draw_line(p + Vector2(2, 92), p + Vector2(r.size.x - 2, 92), LINE2)
	# Tabs.
	var tx := p.x + 30.0
	for i in TABS.size():
		var label: String = TABS[i]
		if i == 2:
			label += " (%d)" % (f.st()["cooler"] as Array).size()
		var tw := HEAD.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 34.0
		var tr := Rect2(tx, p.y + 104, tw, 34)
		_module(tr, 9.0, CYAN_BG if i == tab else Color(1, 1, 1, 0.02), CYAN if i == tab else LINE, 1.5)
		_t(HEAD, tr.position + Vector2(0, 24), label, 17, FG if i == tab else MUTE, HORIZONTAL_ALIGNMENT_CENTER, tw)
		tx += tw + 10.0
	var list := p + Vector2(30, 156)
	var lw := r.size.x - 60.0
	match tab:
		0:
			for i in 3:
				var rod: Dictionary = Data.RODS[i + 1]
				var rr := Rect2(list + Vector2(0, 112.0 * i), Vector2(lw, 102))
				var chosen := i == row
				_module(rr, 12.0, CYAN_BG if chosen else Color(1, 1, 1, 0.025), CYAN if chosen else LINE, 2.0 if chosen else 1.0)
				# A little rod: longer with the tier.
				var a := rr.position + Vector2(26, 78)
				var b := a + Vector2(60.0 + 16.0 * i, -56.0)
				draw_line(a, b, Color(rod["col"]).lightened(0.35), 3.0)
				draw_line(b, b + Vector2(8, 30), Color(MUTE, 0.7), 1.0)
				draw_circle(a + Vector2(9, -8), 5.0, MUTE)
				_t(HEAD, rr.position + Vector2(126, 34), str(rod["name"]), 22, FG if chosen else Color(FG, 0.8))
				_t(MONO, rr.position + Vector2(126, 54), str(rod["blurb"]), 11, Color(FG, 0.75))
				_t(MONO, rr.position + Vector2(126, 78), "STRIKE x%.2f   LINE STRENGTH x%.1f   REEL x%.2f" % [rod["hook"], rod["power"], rod["reel"]], 10, CYAN if chosen else MUTE)
				var tag := "%d CR" % int(rod["price"])
				var tink := AMBER if Game.credits >= int(rod["price"]) else MUTE
				var solid := false
				if f.rod_tier() == i + 1:
					tag = "IN HAND"
					tink = GREEN
					solid = true
				elif int(f.st().get("rod", 0)) >= i + 1:
					tag = "OWNED"
					tink = CYAN
				var tw := MONO.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
				_pill(Vector2(rr.end.x - tw - 18, rr.position.y + 14), tag, tink, solid, 12)
		1:
			var use := str(f.st().get("use_bait", ""))
			for i in Data.BAIT_ORDER.size() + 1:
				var rr := Rect2(list + Vector2(0, 86.0 * i), Vector2(lw, 76))
				var chosen := i == row
				_module(rr, 12.0, CYAN_BG if chosen else Color(1, 1, 1, 0.025), CYAN if chosen else LINE, 2.0 if chosen else 1.0)
				if i == Data.BAIT_ORDER.size():
					_t(HEAD, rr.position + Vector2(24, 34), "BARE HOOK", 20, FG if chosen else Color(FG, 0.8))
					_t(MONO, rr.position + Vector2(24, 56), "Fish with nothing on it. Slow, and you pull up more scrap.", 11, Color(FG, 0.75))
					if use == "":
						_pill(Vector2(rr.end.x - 96, rr.position.y + 14), "ON THE HOOK", GREEN, true, 10)
					continue
				var id: String = Data.BAIT_ORDER[i]
				var b: Dictionary = Data.BAITS[id]
				_t(HEAD, rr.position + Vector2(24, 34), str(b["name"]), 20, FG if chosen else Color(FG, 0.8))
				_t(MONO, rr.position + Vector2(24, 56), str(b["blurb"]), 11, Color(FG, 0.75))
				_t(MONO, rr.position + Vector2(0, 58), "HAVE %d" % f.bait_count(id), 11, CYAN if f.bait_count(id) > 0 else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, lw - 20)
				var tag := "%d FOR %d CR" % [int(b["pack"]), int(b["price"])]
				var tw := MONO.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
				_pill(Vector2(rr.end.x - tw - 18, rr.position.y + 14), tag, AMBER if Game.credits >= int(b["price"]) else MUTE, false, 12)
				if use == id and f.bait_count(id) > 0:
					_pill(Vector2(rr.end.x - tw - 124, rr.position.y + 14), "ON THE HOOK", GREEN, true, 10)
		2:
			var cooler: Array = f.st()["cooler"]
			var n := 1 + cooler.size()
			for k in mini(SELL_ROWS, n):
				var i := top + k
				var rr := Rect2(list + Vector2(0, 48.0 * k), Vector2(lw, 42))
				var chosen := i == row
				_module(rr, 9.0, CYAN_BG if chosen else Color(1, 1, 1, 0.025), CYAN if chosen else LINE, 2.0 if chosen else 1.0)
				if i == 0:
					_t(HEAD, rr.position + Vector2(22, 28), "SELL THE LOT", 19, FG if chosen else Color(FG, 0.8))
					_t(HEAD, rr.position + Vector2(0, 28), "+%d CR" % f.cooler_value(), 19, AMBER if not cooler.is_empty() else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, lw - 20)
					continue
				var fish: Dictionary = cooler[i - 1]
				var id := str(fish["id"])
				var s := Data.by_id(id)
				var junk := Data.is_junk(id)
				_fish(rr.position + Vector2(44, 21), 48.0, id, MUTE if junk else RARE_INK[int(s["rar"])])
				_t(HEAD, rr.position + Vector2(84, 27), str(s["name"]), 17, FG if chosen else Color(FG, 0.8))
				_t(MONO, rr.position + Vector2(360, 26), "SCRAP" if junk else "%.1f CM   %.2f KG" % [float(fish["cm"]), float(fish["kg"])], 11, MUTE)
				_t(HEAD, rr.position + Vector2(0, 27), "+%d CR" % int(fish["value"]), 17, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, lw - 20)
			if cooler.is_empty():
				_t(MONO, list + Vector2(0, 90), "Nothing in the cooler. Find water, cast, come back.", 12, MUTE, HORIZONTAL_ALIGNMENT_CENTER, lw)
			elif n > SELL_ROWS:
				_t(MONO, list + Vector2(0, 48.0 * SELL_ROWS + 14), "%d - %d OF %d" % [top + 1, mini(top + SELL_ROWS, n), n], 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, lw)
	if note != "":
		_t(MONO, Vector2(p.x, r.end.y - 62), note, 13, MAGENTA if note.begins_with("NOT") else AMBER, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	draw_line(Vector2(p.x + 20, r.end.y - 50), Vector2(r.end.x - 2, r.end.y - 50), LINE)
	var verb := "SELL" if tab == 2 else ("BUY / USE" if tab == 0 else "BUY")
	if Game.using_pad:
		_t(MONO, Vector2(p.x, r.end.y - 24), "[D-PAD] SELECT   [LEFT / RIGHT] TAB   [A] %s   [B] LEAVE" % verb, 11, CYAN2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		_t(MONO, Vector2(p.x, r.end.y - 24), "[W/S] SELECT   [A/D] TAB   [E] %s   [ESC] LEAVE" % verb, 11, CYAN2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_buyer(wide: float) -> void:
	var f = fishing
	var rate := float(buyer["rate"])
	draw_rect(Rect2(0, 0, wide, 960), Color(BG, 0.55))
	var r := Rect2(wide * 0.5 - 390, 190, 780, 570)
	draw_rect(Rect2(r.position + Vector2(10, 12), r.size), Color(0, 0, 0, 0.5))
	_module(r, 26.0, Color(PANEL, 0.97), LINE2, 2.0)
	var p := r.position
	_fish(p + Vector2(54, 44), 54.0, "sprat", AMBER)
	_t(HEAD, p + Vector2(92, 54), str(buyer["title"]), 30, FG)
	_t(MONO, p + Vector2(94, 74), "BUYS FISH AT %d%% OF VALUE  //  NO SCRAP" % roundi(rate * 100.0), 10, CYAN2)
	_t(HEAD, p + Vector2(0, 52), "%d CR" % Game.credits, 24, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 30)
	draw_line(p + Vector2(2, 92), p + Vector2(r.size.x - 2, 92), LINE2)
	var cooler: Array = f.st()["cooler"]
	var list := p + Vector2(30, 112)
	var lw := r.size.x - 60.0
	var n := 2 + cooler.size()
	var lot := 0
	for fish: Dictionary in cooler:
		lot += f.price_at(fish, rate)
	for k in mini(SELL_ROWS, n):
		var i := top + k
		var rr := Rect2(list + Vector2(0, 48.0 * k), Vector2(lw, 42))
		var chosen := i == row
		_module(rr, 9.0, CYAN_BG if chosen else Color(1, 1, 1, 0.025), CYAN if chosen else LINE, 2.0 if chosen else 1.0)
		if i == 0:
			_t(HEAD, rr.position + Vector2(22, 28), str(buyer["own"]), 19, FG if chosen else Color(FG, 0.8))
			continue
		if i == 1:
			_t(HEAD, rr.position + Vector2(22, 28), "SELL THE FISH", 19, FG if chosen else Color(FG, 0.8))
			_t(HEAD, rr.position + Vector2(0, 28), "+%d CR" % lot, 19, AMBER if lot > 0 else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, lw - 20)
			continue
		var fish: Dictionary = cooler[i - 2]
		var id := str(fish["id"])
		var s := Data.by_id(id)
		var junk := Data.is_junk(id)
		_fish(rr.position + Vector2(44, 21), 48.0, id, MUTE if junk else RARE_INK[int(s["rar"])])
		_t(HEAD, rr.position + Vector2(84, 27), str(s["name"]), 17, FG if chosen else Color(FG, 0.8))
		_t(MONO, rr.position + Vector2(360, 26), "SCRAP" if junk else "%.1f CM   %.2f KG" % [float(fish["cm"]), float(fish["kg"])], 11, MUTE)
		_t(HEAD, rr.position + Vector2(0, 27), "--" if junk else "+%d CR" % f.price_at(fish, rate), 17, MUTE if junk else AMBER, HORIZONTAL_ALIGNMENT_RIGHT, lw - 20)
	if n > SELL_ROWS:
		_t(MONO, list + Vector2(0, 48.0 * SELL_ROWS + 14), "%d - %d OF %d" % [top + 1, mini(top + SELL_ROWS, n), n], 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, lw)
	if note != "":
		_t(MONO, Vector2(p.x, r.end.y - 62), note, 13, MAGENTA if note.begins_with("NO") else AMBER, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	draw_line(Vector2(p.x + 20, r.end.y - 50), Vector2(r.end.x - 2, r.end.y - 50), LINE)
	if Game.using_pad:
		_t(MONO, Vector2(p.x, r.end.y - 24), "[D-PAD] SELECT   [A] CHOOSE   [B] LEAVE", 11, CYAN2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		_t(MONO, Vector2(p.x, r.end.y - 24), "[W/S] SELECT   [E] CHOOSE   [ESC] LEAVE", 11, CYAN2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
