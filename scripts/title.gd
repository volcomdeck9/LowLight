extends Control
## The title screen: shown over the live city at start (and from the phone's SETTINGS app,
## QUIT TO TITLE). CONTINUE, NEW GAME (asks twice, then resets the save and reloads), SETTINGS
## (settings.gd, the same rows as the phone) and QUIT.
## Game time is paused while it is up and music.gd plays the menu track. Keys arrive from
## main.gd, pads already turned into keys (D-pad/stick W A S D, A Enter, B Esc, Start Enter).
## Skipped when a LOWLIGHT_SHOT picture is being taken or the game runs headless (tests);
## LOWLIGHT_TITLE=1 shows it anyway.

const Settings := preload("res://scripts/settings.gd")
const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const CYAN := Color("4fd6e8")
const CYAN2 := Color("27a3b4")
const CYAN_BG := Color("0e2f38")
const MAGENTA := Color("ff3d9a")
const AMBER := Color("f2b441")
const PANEL := Color("0b1020")
const MAIN := [["continue", "CONTINUE"], ["new", "NEW GAME"], ["settings", "SETTINGS"], ["quit", "QUIT"]]
const NEW_ARMED := "START OVER? AGAIN"   # NEW GAME asks once before it wipes the save
const ROW_H := 54.0

static var skip_once := false   # set by NEW GAME so the reloaded game starts straight in
var page := "main"      # "main" or "settings"
var armed := false      # NEW GAME pressed once
var pick := 0
var row := 0            # selected settings row (the last is BACK)
var row_top := 0        # first settings row shown (SET_ROWS at once: the list scrolls above the hint line)
const SET_ROWS := 9
var build_id := ""
var clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


static func wanted() -> bool:
	if skip_once:   # just started over from NEW GAME
		skip_once = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return false
	if OS.get_environment("LOWLIGHT_TITLE") != "":
		return true
	return OS.get_environment("LOWLIGHT_SHOT") == "" and DisplayServer.get_name() != "headless"


## The main page's rows. With no game started yet there is nothing to CONTINUE: it used to be offered anyway and led
## into the old penthouse start, past the squat and the whole of Act 1.
func _rows() -> Array:
	return MAIN if Game.begun else MAIN.slice(1)


func open() -> void:
	page = "main"
	pick = 0
	armed = false
	visible = true
	Game.paused = true
	queue_redraw()


func close() -> void:
	visible = false
	Game.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if visible:
		clock += delta
		queue_redraw()   # the cursor blinks


func handle_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var up := key == KEY_W or key == KEY_UP
	var down := key == KEY_S or key == KEY_DOWN
	var left := key == KEY_A or key == KEY_LEFT
	var right := key == KEY_D or key == KEY_RIGHT
	var use := key == KEY_E or key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE
	var back := key == KEY_ESCAPE or key == KEY_TAB
	if page == "main":
		if up or down:
			armed = false
		if up:
			pick = (pick + _rows().size() - 1) % _rows().size()
		elif down:
			pick = (pick + 1) % _rows().size()
		elif use:
			match str(_rows()[pick][0]):
				"continue": close()
				"new":
					if not armed and Game.begun:   # nothing to lose before the first game
						armed = true
					else:
						# Day 1 again: credits, lease, homes, guns and jobs reset; settings, cheats and learned
						# tips are kept. The scene is rebuilt so the world and the player start fresh.
						Game.reset_game()
						Game.save_game()
						skip_once = true
						Game.paused = false
						get_tree().reload_current_scene()
				"settings":
					page = "settings"
					row = 0
					row_top = 0
				"quit":
					Game.save_game()
					get_tree().quit()
		elif back and Game.begun:
			close()
	else:
		var rows := Settings.ROWS.size() + 1
		if back or (use and row == rows - 1):
			page = "main"
		elif up:
			row = (row + rows - 1) % rows
		elif down:
			row = (row + 1) % rows
		elif row < Settings.ROWS.size() and (use or left or right):
			var r: Array = Settings.ROWS[row]
			Settings.change(str(r[0]), str(r[2]), -1 if left else (1 if right else 0))
		row_top = clampi(row_top, row - SET_ROWS + 1, row)
		row_top = clampi(row_top, 0, maxi(0, rows - SET_ROWS))
	queue_redraw()


func _t(font: Font, pos: Vector2, text: String, font_size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, font_size, colour)


func _chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - cut),
		r.end - Vector2(cut, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut)])


func _module(r: Rect2, cut: float, fill: Color, edge: Color, width := 1.5) -> void:
	var pts := _chamfer(r, cut)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, edge, width)


func _draw() -> void:
	var s := size.y / 960.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	var w := size.x / s
	# The city stays visible behind a dark wash that deepens to the left, where the text sits.
	for i in 16:
		var x0 := w * float(i) / 16.0
		draw_rect(Rect2(x0, 0, w / 16.0 + 1.0, 960), Color(0.01, 0.015, 0.035, lerpf(0.9, 0.45, float(i) / 15.0)))
	var g := 3.0
	while g < 960.0:
		draw_line(Vector2(0, g), Vector2(w, g), Color(0, 0, 0, 0.18))
		g += 3.0

	# Wordmark.
	var x := 96.0
	draw_rect(Rect2(x, 196, 6, 128), MAGENTA)
	_t(HEAD, Vector2(x + 28, 290), "LOWLIGHT", 112, FG)
	_t(HEAD, Vector2(x + 31, 292), "LOWLIGHT", 112, Color(CYAN, 0.18))   # a faint offset ghost
	draw_line(Vector2(x + 30, 316), Vector2(x + 560, 316), LINE2, 2.0)
	draw_rect(Rect2(x + 30, 314, 120, 4), CYAN)
	_t(MONO, Vector2(x + 30, 346), "THE CITY DOESN'T SLEEP. NEITHER DO THE BILLS.", 15, CYAN2)

	if page == "main":
		_draw_main(Vector2(x + 30, 430))
	else:
		_draw_settings(Vector2(x + 30, 410))

	var hint := "[D-PAD] SELECT   [A] CHOOSE   [B] BACK" if Game.using_pad else "[W/S] SELECT   [ENTER] CHOOSE   [ESC] BACK"
	if page == "settings":
		hint = "[D-PAD] SELECT   [LEFT/RIGHT] ADJUST   [B] BACK" if Game.using_pad else "[W/S] SELECT   [A/D] ADJUST   [ESC] BACK"
	_t(MONO, Vector2(x + 30, 900), hint, 13, MUTE)
	_t(MONO, Vector2(x + 30, 922), "In play: %s turns music off or on. Settings are also on the phone." % Game.prompt_key("music_toggle"), 12, MUTE)
	_t(MONO, Vector2(0, 922), "build " + build_id, 12, LINE2, HORIZONTAL_ALIGNMENT_RIGHT, w - 40.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_main(at: Vector2) -> void:
	var rows := _rows()
	for i in rows.size():
		var chosen := i == pick
		var r := Rect2(at + Vector2(0, ROW_H * float(i)), Vector2(340, ROW_H - 10.0))
		if chosen:
			_module(r, 10.0, CYAN_BG, CYAN, 2.0)
			draw_rect(Rect2(r.position, Vector2(4, r.size.y - 10.0)), CYAN)
			if fmod(clock, 1.0) < 0.6:
				draw_rect(Rect2(r.end.x - 26, r.position.y + 16, 10, 12), CYAN)
		else:
			draw_line(Vector2(r.position.x + 8, r.end.y + 4), Vector2(r.end.x - 60, r.end.y + 4), LINE)
		var label: String = NEW_ARMED if armed and str(rows[i][0]) == "new" else rows[i][1]
		_t(HEAD, r.position + Vector2(20, 31), label, 24, FG if chosen else Color(FG, 0.7))
		_t(MONO, r.position + Vector2(-22, 29), "%02d" % (i + 1), 11, MAGENTA if chosen else LINE2)


func _draw_settings(at: Vector2) -> void:
	_t(HEAD, at + Vector2(0, 0), "SETTINGS", 22, AMBER)
	var list := at + Vector2(0, 20)
	var count := Settings.ROWS.size() + 1
	for n in mini(SET_ROWS, count):
		var i := row_top + n
		var chosen := i == row
		var r := Rect2(list + Vector2(0, 50.0 * float(n)), Vector2(520, 42))
		if chosen:
			_module(r, 9.0, CYAN_BG, CYAN, 2.0)
			draw_rect(Rect2(r.position, Vector2(4, r.size.y - 9.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 8, r.end.y + 4), Vector2(r.end.x, r.end.y + 4), LINE)
		if i == count - 1:
			_t(HEAD, r.position + Vector2(20, 28), "BACK", 19, FG if chosen else Color(FG, 0.7))
			continue
		var id: String = Settings.ROWS[i][0]
		var kind: String = Settings.ROWS[i][2]
		_t(HEAD, r.position + Vector2(20, 28), str(Settings.ROWS[i][1]), 19, FG if chosen else Color(FG, 0.75))
		if kind == "switch":
			var on := Settings.is_on(id)
			_t(MONO, r.position + Vector2(0, 27), "ON" if on else "OFF", 15, Color("4dffb0") if on else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18.0)
		else:
			var v := Settings.level(id)
			var bar := Rect2(r.position + Vector2(260, 16), Vector2(190, 10))
			draw_rect(bar, PANEL)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * v, bar.size.y)), CYAN if chosen else CYAN2)
			draw_rect(bar, LINE2, false, 1.0)
			_t(MONO, r.position + Vector2(0, 27), Settings.text(id, kind), 15, FG, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18.0)
