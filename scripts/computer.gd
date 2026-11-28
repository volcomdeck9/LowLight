extends Control
## The apartment computer: a keyboard-driven terminal drawn over the game.
## Screens: "home" (account summary) and "poker" (five-card draw for credits).
## Game time is paused while it is open. main.gd forwards key presses here.

signal closed

const Poker := preload("res://scripts/poker.gd")

const PANEL := Rect2(180, 140, 920, 680)
const BACK := Color(0.01, 0.05, 0.04, 0.95)
const GREEN := Color(0.3, 1.0, 0.5)
const DIM := Color(0.18, 0.55, 0.3)
const AMBER := Color(1.0, 0.8, 0.25)
const RED_SUIT := Color(1.0, 0.3, 0.5)
const DARK_SUIT := Color(0.75, 0.95, 1.0)
const CARD_SIZE := Vector2(130, 180)
const CARD_GAP := 24.0
const CARD_TOP := 410.0
const BETS := [5, 10, 25, 50]

var mode := "home"
var poker := Poker.new()
var bet_index := 1
var note := ""
var font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	font = ThemeDB.fallback_font


func open() -> void:
	mode = "home"
	note = ""
	visible = true
	Game.paused = true
	queue_redraw()


func close() -> void:
	visible = false
	Game.paused = false
	closed.emit()


func handle_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if mode == "home":
		if key == KEY_1:
			mode = "poker"
			note = ""
		elif key == KEY_E or key == KEY_ESCAPE:
			close()
			return
	else:
		_poker_key(key)
	queue_redraw()


func _poker_key(key: int) -> void:
	var deal_key := key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER
	if key == KEY_ESCAPE:
		poker.state = "bet"  # leaving mid-hand forfeits the bet
		mode = "home"
		note = ""
		return
	match poker.state:
		"bet":
			if key == KEY_A or key == KEY_LEFT:
				bet_index = maxi(0, bet_index - 1)
			elif key == KEY_D or key == KEY_RIGHT:
				bet_index = mini(BETS.size() - 1, bet_index + 1)
			elif deal_key:
				var bet: int = BETS[bet_index]
				if Game.credits < bet:
					note = "NOT ENOUGH CREDITS FOR THAT BET"
				else:
					Game.credits -= bet
					note = ""
					poker.deal()
		"hold":
			if key >= KEY_1 and key <= KEY_5:
				poker.toggle_hold(key - KEY_1)
			elif deal_key:
				poker.draw()
				var win: int = BETS[bet_index] * poker.multiplier()
				Game.credits += win
				note = "%s   +%d CR" % [poker.outcome_name(), win] if win > 0 else "NO WIN"
		"result":
			if deal_key:
				poker.state = "bet"
				note = ""


# --- drawing -------------------------------------------------------------------

func _text(pos: Vector2, text: String, size: int, colour: Color) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func _centred(y: float, text: String, size: int, colour: Color) -> void:
	draw_string(font, Vector2(PANEL.position.x, y), text, HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x, size, colour)


func _draw() -> void:
	draw_rect(PANEL, BACK)
	draw_rect(PANEL, DIM, false, 3.0)
	if mode == "home":
		_draw_home()
	else:
		_draw_poker()


func _draw_home() -> void:
	var lines := [
		"WARDNET // RESIDENT TERMINAL",
		"Unit 4-C, Tallow Ward",
		"",
		"DAY %d   %s" % [Game.day, Game.clock_text()],
		"",
		"BALANCE ........ %d cr" % Game.credits,
		"DEBT ........... %d cr" % Game.debt,
		"RENT (nightly) . %d cr" % Game.RENT,
		"DELIVERIES ..... %d" % Game.deliveries,
		"",
		"NOTICES",
		"> Courier work: amber terminal, street level.",
		"> Debt over %d cr means eviction." % Game.EVICT_DEBT,
		"",
		"PROGRAMS",
		"[1] Poker (five-card draw)",
		"",
		"[E] or [Esc] log off",
	]
	var y := PANEL.position.y + 56.0
	for line in lines:
		_text(Vector2(PANEL.position.x + 40.0, y), line, 26, GREEN)
		y += 34.0


func _draw_poker() -> void:
	var left := PANEL.position.x + 40.0
	var top := PANEL.position.y
	_text(Vector2(left, top + 50.0), "WARDNET CASINO // FIVE-CARD DRAW", 28, GREEN)
	_text(Vector2(left, top + 96.0), "CREDITS  %d" % Game.credits, 26, AMBER)
	_text(Vector2(left + 320.0, top + 96.0), "BET  %d" % BETS[bet_index], 26, AMBER)

	# Pay table, three columns. The winning line lights up.
	for i in Poker.PAYOUTS.size():
		var entry: Array = Poker.PAYOUTS[i]
		var pos := Vector2(left + 290.0 * float(i % 3), top + 146.0 + 30.0 * float(i / 3))
		var won := poker.state == "result" and poker.outcome == i
		_text(pos, "%s  x%d" % [entry[0], entry[1]], 19, AMBER if won else DIM)

	var total := CARD_SIZE.x * 5.0 + CARD_GAP * 4.0
	var x := PANEL.position.x + (PANEL.size.x - total) / 2.0
	for i in 5:
		var rect := Rect2(Vector2(x + (CARD_SIZE.x + CARD_GAP) * float(i), CARD_TOP), CARD_SIZE)
		if poker.state == "bet":
			_draw_card_back(rect)
		else:
			_draw_card(rect, poker.hand[i], poker.held[i])
			if poker.state == "hold":
				var tag := "[%d] HELD" % (i + 1) if poker.held[i] else "[%d] hold" % (i + 1)
				draw_string(font, Vector2(rect.position.x, rect.end.y + 34.0), tag,
					HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20, AMBER if poker.held[i] else DIM)

	if note != "":
		_centred(top + 560.0, note, 30, AMBER)
	var keys := ""
	match poker.state:
		"bet":
			keys = "[A]/[D] change bet     [Space] deal     [Esc] back"
		"hold":
			keys = "[1]-[5] hold or release     [Space] draw     [Esc] quit hand"
		"result":
			keys = "[Space] next hand     [Esc] back"
	_centred(top + 640.0, keys, 22, GREEN)


func _draw_card_back(rect: Rect2) -> void:
	draw_rect(rect, Color(0.03, 0.12, 0.09))
	draw_rect(rect, DIM, false, 3.0)
	var step := 20.0
	var y := rect.position.y + 12.0
	while y < rect.end.y - 8.0:
		draw_line(Vector2(rect.position.x + 12.0, y), Vector2(rect.end.x - 12.0, y), Color(0.08, 0.3, 0.18), 2.0)
		y += step


func _draw_card(rect: Rect2, card: int, is_held: bool) -> void:
	var suit := card % 4
	var colour := RED_SUIT if suit == Poker.HEARTS or suit == Poker.DIAMONDS else DARK_SUIT
	draw_rect(rect, Color(0.03, 0.09, 0.08))
	draw_rect(rect, AMBER if is_held else GREEN, false, 5.0 if is_held else 3.0)
	_text(rect.position + Vector2(12.0, 46.0), Poker.RANK_NAMES[card / 4], 42, colour)
	_draw_suit(rect.position + Vector2(rect.size.x / 2.0, rect.size.y * 0.62), 34.0, suit, colour)


func _draw_suit(c: Vector2, r: float, suit: int, colour: Color) -> void:
	var stem := PackedVector2Array([c + Vector2(0, 0.25 * r), c + Vector2(0.35 * r, r), c + Vector2(-0.35 * r, r)])
	match suit:
		Poker.DIAMONDS:
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(0.72 * r, 0), c + Vector2(0, r), c + Vector2(-0.72 * r, 0)]), colour)
		Poker.HEARTS:
			draw_circle(c + Vector2(-0.45 * r, -0.35 * r), 0.5 * r, colour)
			draw_circle(c + Vector2(0.45 * r, -0.35 * r), 0.5 * r, colour)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.92 * r, -0.15 * r), c + Vector2(0.92 * r, -0.15 * r), c + Vector2(0, r)]), colour)
		Poker.SPADES:
			draw_circle(c + Vector2(-0.45 * r, 0.2 * r), 0.5 * r, colour)
			draw_circle(c + Vector2(0.45 * r, 0.2 * r), 0.5 * r, colour)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.92 * r, 0.0), c + Vector2(0, -r), c + Vector2(0.92 * r, 0.0)]), colour)
			draw_colored_polygon(stem, colour)
		_:  # clubs
			draw_circle(c + Vector2(0, -0.5 * r), 0.45 * r, colour)
			draw_circle(c + Vector2(-0.5 * r, 0.15 * r), 0.45 * r, colour)
			draw_circle(c + Vector2(0.5 * r, 0.15 * r), 0.45 * r, colour)
			draw_colored_polygon(stem, colour)
