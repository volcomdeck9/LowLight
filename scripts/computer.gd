extends Control
## The apartment computer: a cyberdeck console drawn over the game.
## Modules: STATUS (account, vitals, the lease), JOBS (three courier offers, the combat contract and the
## pest-control contract),
## POKER (five-card draw for credits) and HOMES (hands over to the housing board, scripts/housing).
## Game time is paused while it is open. main.gd forwards key presses here.
##
## Look: dark visor glass, cyan readouts, amber for values, magenta accents,
## chamfered panels with corner brackets and segmented meters. Everything is
## drawn in _draw on the 1280x960 canvas.

signal closed

const Poker := preload("res://scripts/poker.gd")
const Foot := preload("res://scripts/foot.gd")
const Contracts := preload("res://scripts/contracts.gd")
const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")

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
const BAD := Color("ef6b5c")
const INK := Color("04050b")

const BAR := Rect2(80, 70, 1120, 76)
const SIDE := Rect2(80, 162, 250, 660)
const MAIN := Rect2(346, 162, 854, 660)
const KEYS := Rect2(80, 838, 1120, 48)
const CARD_SIZE := Vector2(120, 170)
const CARD_GAP := 20.0
const CARD_TOP := 478.0
const BETS := [5, 10, 25, 50]
const MODULES := ["status", "jobs", "poker", "homes"]
const COMBAT_ROW := 3      # the combat contract sits under the three courier offers on JOBS
const PEST_ROW := 4        # ...and the pest-control contract (strays.gd), done on foot, under that
const ROW_PITCH := 95.0    # five rows fill the panel
const ROW_HEIGHT := 87.0
const ROW_TITLE := 34.0    # baselines inside a row: its title...
const ROW_LABEL := 54.0    # ...its field labels...
const ROW_VALUE := 76.0    # ...and their values

var mode := "status"
var world: Node3D          # set by main.gd; the JOBS module reads its contract offers
var poker := Poker.new()
var bet_index := 1
var note := ""
var pick := 0       # highlighted contract on JOBS (shown when a pad is in use)
var cursor := 0     # highlighted card while holding (shown when a pad is in use)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	mode = "status"
	note = ""
	visible = true
	Game.paused = true
	queue_redraw()


func close() -> void:
	visible = false
	Game.paused = false
	closed.emit()


## The key that means "choose" for a pad's A button on the screen showing now.
## Mid-hand the poker screen keeps Enter for drawing, so A toggles the highlighted card with E.
func confirm_key() -> int:
	return KEY_E if mode == "poker" and poker.state == "hold" else KEY_ENTER


func handle_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if key == KEY_TAB:
		if mode == "poker" and poker.state == "hold":
			note = "FINISH THE HAND FIRST"
		else:
			mode = MODULES[(MODULES.find(mode) + 1) % MODULES.size()]
			note = ""
			if mode == "homes":
				var housing := world.get_node_or_null("Housing") if world != null else null
				if housing != null:
					housing.open_board()
					close()
					Game.paused = true
					return
	elif mode == "status":
		if key == KEY_E or key == KEY_ESCAPE:
			close()
			return
		if key == KEY_L:
			Game.pay_lease()
		elif key == KEY_I:
			Game.invert_y = not Game.invert_y
			Game.save_game()
		elif key == KEY_O:
			Game.flight_assist = not Game.flight_assist
			Game.save_game()
	elif mode == "jobs":
		if key == KEY_E or key == KEY_ESCAPE:
			close()
			return
		if key == KEY_W or key == KEY_UP:
			pick = maxi(0, pick - 1)
		elif key == KEY_S or key == KEY_DOWN:
			pick = mini(PEST_ROW, pick + 1)
		var chosen := key - KEY_1 if key >= KEY_1 and key <= KEY_5 else (pick if key == KEY_ENTER or key == KEY_KP_ENTER else -1)
		if chosen == PEST_ROW and world != null:
			if Game.pest >= 0:
				note = "FINISH THE PEST CONTRACT YOU HAVE FIRST"
			elif world.strays.accept_offer():
				close()
				return
		elif chosen == COMBAT_ROW and world != null:
			if Game.sortie >= 0:
				note = "FINISH THE COMBAT CONTRACT YOU HAVE FIRST"
			elif world.accept_sortie():
				close()
				return
		elif chosen >= 0 and world != null:
			if Game.has_parcel:
				note = "DELIVER THE PARCEL YOU HAVE FIRST"
			elif world.accept_offer(chosen):
				close()
				return
	else:
		_poker_key(key)
	queue_redraw()


func _poker_key(key: int) -> void:
	var deal_key := key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER
	if key == KEY_ESCAPE:
		poker.state = "bet"  # leaving mid-hand forfeits the bet
		mode = "status"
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
					cursor = 0
					poker.deal()
		"hold":
			if key >= KEY_1 and key <= KEY_5:
				poker.toggle_hold(key - KEY_1)
				note = ""
			elif key == KEY_E:
				poker.toggle_hold(cursor)
			elif key == KEY_A or key == KEY_LEFT:
				cursor = maxi(0, cursor - 1)
			elif key == KEY_D or key == KEY_RIGHT:
				cursor = mini(4, cursor + 1)
			elif deal_key:
				poker.draw()
				var win: int = BETS[bet_index] * poker.multiplier()
				Game.credits += win
				if win > 0:
					Game.note_poker(true)
				note = "%s   +%d CR" % [poker.outcome_name(), win] if win > 0 else "NO WIN"
		"result":
			if deal_key:
				poker.state = "bet"
				note = ""


# --- drawing helpers -----------------------------------------------------------

func _t(font: Font, pos: Vector2, text: String, size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, size, colour)


## Rectangle with the top-right and bottom-left corners cut off.
func _chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
	])


func _module(r: Rect2, cut: float, fill: Color, border: Color, width := 2.0) -> void:
	var pts := _chamfer(r, cut)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, border, width)


func _brackets(r: Rect2, colour: Color) -> void:
	var leg := 18.0
	draw_polyline(PackedVector2Array([r.position + Vector2(0, leg), r.position, r.position + Vector2(leg, 0)]), colour, 3.0)
	draw_polyline(PackedVector2Array([r.end - Vector2(0, leg), r.end, r.end - Vector2(leg, 0)]), colour, 3.0)


## Small filled label with a slanted right edge.
func _tag(pos: Vector2, text: String, fill: Color) -> float:
	var w := MONO.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
	draw_colored_polygon(PackedVector2Array([
		pos, pos + Vector2(w, 0), pos + Vector2(w - 6, 20), pos + Vector2(0, 20)]), fill)
	_t(MONO, pos + Vector2(7, 15), text, 13, INK)
	return w


## Outlined pill; filled when `solid`.
func _pill(pos: Vector2, text: String, colour: Color, solid := false, size := 14) -> float:
	var w := MONO.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 18.0
	var r := Rect2(pos, Vector2(w, size + 10.0))
	if solid:
		draw_rect(r, colour)
	else:
		draw_rect(r, colour, false, 1.5)
	_t(MONO, pos + Vector2(9, size + 3.0), text, size, INK if solid else colour)
	return w


## Row of skewed segments, `value` from 0 to 1.
func _meter(pos: Vector2, value: float, colour: Color, segments := 16) -> void:
	var lit := int(round(clampf(value, 0.0, 1.0) * segments))
	for i in segments:
		var x := pos.x + 12.0 * float(i)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 4, pos.y), Vector2(x + 12, pos.y), Vector2(x + 8, pos.y + 14), Vector2(x, pos.y + 14)]),
			colour if i < lit else LINE)


func _stat(x: float, label: String, value: String, colour: Color) -> void:
	var r := Rect2(x, BAR.position.y + 12.0, 148, 52)
	draw_rect(r, Color(CYAN, 0.05))
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), colour)
	_t(MONO, r.position + Vector2(14, 18), label, 12, MUTE)
	_t(HEAD, r.position + Vector2(14, 44), value, 22, colour)


# --- screens -------------------------------------------------------------------

func _draw() -> void:
	# Visor glass with a faint grid.
	draw_rect(Rect2(Vector2.ZERO, size), Color(BG, 0.94))
	var x := 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(CYAN, 0.04))
		x += 32.0
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(CYAN, 0.04))
		y += 32.0

	# The panels are laid out for a 1280-wide canvas; a wider one (the Steam Deck) centres them.
	draw_set_transform(Vector2(floorf((size.x - 1280.0) / 2.0), 0.0))
	_draw_bar()
	_draw_side()
	_module(MAIN, 18.0, Color(PANEL2, 0.95), LINE2)
	_brackets(MAIN, MAGENTA)
	if mode == "status":
		_draw_status()
	elif mode == "jobs":
		_draw_jobs()
	else:
		_draw_poker()
	_draw_keys()

	draw_set_transform(Vector2.ZERO)
	# Scanlines over everything.
	y = 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0, 0, 0, 0.16))
		y += 4.0


func _draw_bar() -> void:
	_module(BAR, 14.0, PANEL, LINE2)
	var c := BAR.position + Vector2(34, 38)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -17), c + Vector2(17, 0), c + Vector2(0, 17), c + Vector2(-17, 0)]), MAGENTA)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), PANEL)
	_t(HEAD, BAR.position + Vector2(64, 38), "H A R B O U R   D E C K", 24, FG)
	_t(MONO, BAR.position + Vector2(64, 60), "TOWERNET // PENTHOUSE", 12, CYAN)

	var sx := BAR.end.x - 12.0 - 4.0 * 156.0
	_stat(sx, "DAY", "%d  %s" % [Game.day, Game.clock_text()], CYAN)
	_stat(sx + 156.0, "CREDITS", "%d CR" % Game.credits, AMBER)
	_stat(sx + 312.0, "DEBT", "%d CR" % Game.debt, BAD if Game.debt > 0 else MUTE)
	_stat(sx + 468.0, "LINK", "ONLINE", GREEN)


func _draw_side() -> void:
	_module(SIDE, 18.0, Color(PANEL2, 0.95), LINE2)
	_brackets(SIDE, MAGENTA)
	var p := SIDE.position
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(SIDE.size.x - 20, 40)), Color(CYAN, 0.08))
	_tag(p + Vector2(14, 11), "NAV", CYAN)
	_t(HEAD, p + Vector2(66, 28), "MODULES", 16, FG)

	var entries := [["status", "STATUS"], ["jobs", "JOBS"], ["poker", "POKER"], ["homes", "HOMES"]]
	for i in entries.size():
		var r := Rect2(p + Vector2(14, 60 + 52 * i), Vector2(SIDE.size.x - 28, 42))
		var live: bool = entries[i][0] != ""
		var selected: bool = live and entries[i][0] == mode
		_module(r, 8.0, CYAN if selected else Color(1, 1, 1, 0.03), CYAN if selected else LINE, 1.0)
		_t(HEAD, r.position + Vector2(14, 28), entries[i][1], 17, INK if selected else (FG if live else LINE2))
		if not live:
			_t(MONO, r.position + Vector2(r.size.x - 74, 27), "OFFLINE", 11, LINE2)

	var v := p + Vector2(18, 300)
	_t(MONO, v, "V I T A L S", 12, CYAN2)
	draw_line(v + Vector2(0, 10), v + Vector2(SIDE.size.x - 36, 10), LINE)
	var rows := [
		["FOOD", Game.hunger / 100.0, GREEN, "%d%%" % int(Game.hunger)],
		["ENERGY", Game.energy / 100.0, CYAN, "%d%%" % int(Game.energy)],
		["DEBT LOAD", float(Game.debt) / float(Game.EVICT_DEBT), MAGENTA, "%d/%d" % [Game.debt, Game.EVICT_DEBT]],
	]
	for i in rows.size():
		var at := v + Vector2(0, 40 + 64 * i)
		_t(MONO, at, rows[i][0], 12, MUTE)
		_t(MONO, at + Vector2(0, 0), rows[i][3], 12, rows[i][2], HORIZONTAL_ALIGNMENT_RIGHT, SIDE.size.x - 36)
		_meter(at + Vector2(0, 10), rows[i][1], rows[i][2])

	_t(MONO, p + Vector2(18, SIDE.size.y - 46), "DECK OS 2.1", 12, LINE2)
	_t(MONO, p + Vector2(18, SIDE.size.y - 26), "NODE HT-PH1", 12, LINE2)


func _main_header(tag: String, title: String, tag_colour: Color) -> void:
	var p := MAIN.position
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(MAIN.size.x - 20, 40)), Color(CYAN, 0.08))
	draw_line(p + Vector2(0, 41), p + Vector2(MAIN.size.x, 41), LINE2)
	var w := _tag(p + Vector2(14, 11), tag, tag_colour)
	_t(HEAD, p + Vector2(24 + w, 28), title, 16, FG)


func _draw_status() -> void:
	_main_header("SYS-01", "RESIDENT STATUS", CYAN)
	var p := MAIN.position + Vector2(30, 90)
	var next := Game.to_next_rank()
	var rows := [
		["RESIDENT", "Penthouse, Harbour Tower", FG],
		["BALANCE", "%d cr" % Game.credits, AMBER],
		["DEBT", "%d cr" % Game.debt, BAD if Game.debt > 0 else FG],
		["RENT", "none, you own it" if Game.owns_home() else "%d cr, charged nightly" % Game.RENT, GREEN if Game.owns_home() else FG],
		["RANK", "%s   fees x%.2f" % [Game.rank_title(), Game.pay_scale()], CYAN],
		["DELIVERIES", "%d completed" % Game.deliveries + ("" if next == 0 else "   %d to next rank" % next), FG],
		["BEST DRIFT", "%d pts   hover %d pts" % [Game.best_drift, Game.best_hover_drift], FG],
		["AIR COMBAT", "%d contracts won   %d machines downed" % [Game.sorties_won, Game.kills], FG],
		["PEST CONTROL", "%d sites cleared   %d strays scrapped" % [Game.pests_won, Game.strays_down], FG],
		["FLIGHT", "[%s] invert Y: %s     [%s] JET assist: %s" % ["Y" if Game.using_pad else "I", "ON" if Game.invert_y else "OFF",
			"BACK" if Game.using_pad else "O", "ON" if Game.flight_assist else "OFF"], CYAN],
	]
	for i in rows.size():
		var at := p + Vector2(0, 29 * i)
		_t(MONO, at, rows[i][0], 15, MUTE)
		_t(MONO, at + Vector2(200, 0), rows[i][1], 20, rows[i][2])
		draw_line(at + Vector2(0, 11), at + Vector2(MAIN.size.x - 60, 11), LINE)

	# The goal: buy the place outright.
	var g := p + Vector2(0, 318)
	_t(MONO, g, "L E A S E   B U Y - O U T", 13, CYAN2)
	_t(MONO, g + Vector2(0, 30), "%d / %d cr" % [Game.lease_paid, Game.LEASE_TOTAL], 20, AMBER)
	_meter(g + Vector2(200, 16), float(Game.lease_paid) / float(Game.LEASE_TOTAL), AMBER, 24)
	_t(MONO, g + Vector2(0, 58), "OWNED. NO RENT." if Game.owns_home() else "[%s] pay an instalment of %d cr. Paid in full, the rent stops." % ["X" if Game.using_pad else "L", Game.LEASE_STEP], 15, GREEN if Game.owns_home() else FG)

	var n := p + Vector2(0, 410)
	_t(MONO, n, "N O T I C E S", 13, CYAN2)
	var notices := [
		["WORK", CYAN, "Contracts on the JOBS module, or any amber terminal."],
		["WARN", AMBER, "Debt over %d cr means eviction." % Game.EVICT_DEBT],
		["INFO", GREEN, "Hover car HALCYON is on your landing pad."],
	]
	for i in notices.size():
		var at := n + Vector2(0, 24 + 40 * i)
		var w := _pill(at, notices[i][0], notices[i][1])
		_t(MONO, at + Vector2(w + 14, 19), notices[i][2], 17, FG)


func _draw_jobs() -> void:
	_main_header("NET-02", "CONTRACTS", AMBER)
	var p := MAIN.position + Vector2(30, 84)
	_t(MONO, p, "%s   FEES x%.2f   %d DELIVERED" % [Game.rank_title(), Game.pay_scale(), Game.deliveries], 15, CYAN)
	if Game.has_parcel:
		_t(MONO, p + Vector2(0, 30), "IN TRANSIT. Deliver the parcel you carry to unlock the board.", 15, AMBER)
	else:
		_t(MONO, p + Vector2(0, 30), "Pick one. The parcel is at your door; the express clock starts at once.", 15, MUTE)
	var offers: Array = world.offers if world != null else []
	for i in offers.size():
		var job: Dictionary = offers[i]
		var r := Rect2(p + Vector2(0, 60 + ROW_PITCH * i), Vector2(MAIN.size.x - 60, ROW_HEIGHT))
		_module(r, 12.0, Color(1, 1, 1, 0.03), LINE2 if Game.has_parcel else AMBER, 1.0)
		if Game.using_pad and i == pick:
			_module(r, 12.0, Color(AMBER, 0.12), MAGENTA, 3.0)
		var w := _pill(r.position + Vector2(18, 10), "%d" % (i + 1), AMBER, true, 18)
		_t(HEAD, r.position + Vector2(34 + w, ROW_TITLE), str(job["drop"].name), 26, FG)
		var high: bool = job["drop"].position.y > 20.0
		_pill(r.position + Vector2(r.size.x - 150, 11), "AIR ONLY" if high else "STREET", MAGENTA if high else CYAN)
		var flav := str(job.get("flavour", "mail"))
		var side := str(job.get("side", "none"))
		var side_col: Color = {"law": CYAN, "street": BAD, "spire": AMBER}.get(side, MUTE)
		var tw := HEAD.get_string_size(str(job["drop"].name), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		_pill(r.position + Vector2(34 + w + tw + 18, 11), Contracts.label(flav) + ("" if side == "none" else " // " + side.to_upper()), side_col)
		_t(MONO, r.position + Vector2(18, ROW_LABEL), "DISTANCE", 12, MUTE)
		_t(MONO, r.position + Vector2(18, ROW_VALUE), "%d m" % int(job["dist"]), 20, FG)
		_t(MONO, r.position + Vector2(200, ROW_LABEL), "FEE", 12, MUTE)
		_t(MONO, r.position + Vector2(200, ROW_VALUE), "%d cr" % job["pay"], 20, AMBER)
		_t(MONO, r.position + Vector2(380, ROW_LABEL), "EXPRESS BONUS", 12, MUTE)
		_t(MONO, r.position + Vector2(380, ROW_VALUE), "+%d cr inside %d s" % [job["bonus"], int(job["time"])], 20, GREEN)
	_draw_combat_row(p + Vector2(0, 60 + ROW_PITCH * COMBAT_ROW))
	_draw_pest_row(p + Vector2(0, 60 + ROW_PITCH * PEST_ROW))
	if note != "":
		_t(MONO, p + Vector2(0, 556), note, 16, BAD)


## The combat contract: a fight with unmanned machines somewhere off the coast, flown in an aircraft.
func _draw_combat_row(at: Vector2) -> void:
	if world == null or world.combat == null:
		return
	var fight = world.combat
	var r := Rect2(at, Vector2(MAIN.size.x - 60, ROW_HEIGHT))
	var taken := Game.sortie >= 0
	_module(r, 12.0, Color(MAGENTA, 0.05), LINE2 if taken else MAGENTA, 1.0)
	if Game.using_pad and pick == COMBAT_ROW:
		_module(r, 12.0, Color(MAGENTA, 0.12), MAGENTA, 3.0)
	var w := _pill(r.position + Vector2(18, 10), "%d" % (COMBAT_ROW + 1), MAGENTA, true, 18)
	var shown: Dictionary = fight.ENCOUNTERS[Game.sortie] if taken else fight.offer
	_t(HEAD, r.position + Vector2(34 + w, ROW_TITLE), str(shown["title"]), 26, FG)
	_pill(r.position + Vector2(r.size.x - 150, 11), "ACCEPTED" if taken else "AIR COMBAT", AMBER if taken else MAGENTA)
	_t(MONO, r.position + Vector2(18, ROW_LABEL), "TARGETS", 12, MUTE)
	_t(MONO, r.position + Vector2(18, ROW_VALUE), str(shown["brief"]), 17, FG)
	_t(MONO, r.position + Vector2(560, ROW_LABEL), "BOUNTY", 12, MUTE)
	_t(MONO, r.position + Vector2(560, ROW_VALUE), "%d cr" % (Game.sortie_pay if taken else int(shown["pay"])), 20, AMBER)
	_t(MONO, r.position + Vector2(680, ROW_LABEL), "RISK", 12, MUTE)
	_t(MONO, r.position + Vector2(680, ROW_VALUE), "repairs", 17, BAD)


## The pest-control contract: feral street machines to clear at a site, on foot, with a gun
## from the phone's ARMS app (strays.gd keeps the offer and runs the job).
func _draw_pest_row(at: Vector2) -> void:
	if world == null or world.strays == null:
		return
	var pests = world.strays
	var r := Rect2(at, Vector2(MAIN.size.x - 60, ROW_HEIGHT))
	var taken: bool = Game.pest >= 0 and Game.pest < pests.SITES.size()
	_module(r, 12.0, Color(GREEN, 0.04), LINE2 if taken else GREEN, 1.0)
	if Game.using_pad and pick == PEST_ROW:
		_module(r, 12.0, Color(GREEN, 0.1), MAGENTA, 3.0)
	var w := _pill(r.position + Vector2(18, 10), "%d" % (PEST_ROW + 1), GREEN, true, 18)
	var shown: Dictionary = pests.SITES[Game.pest] if taken else pests.offer
	_t(HEAD, r.position + Vector2(34 + w, ROW_TITLE), str(shown["title"]), 26, FG)
	var tag := "ACCEPTED" if taken else "PEST CONTROL"
	var tag_w := MONO.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18.0
	_pill(r.position + Vector2(r.size.x - 18.0 - tag_w, 11), tag, AMBER if taken else GREEN)
	_t(MONO, r.position + Vector2(18, ROW_LABEL), "SITE", 12, MUTE)
	_t(MONO, r.position + Vector2(18, ROW_VALUE), str(shown["brief"]), 17, FG)
	_t(MONO, r.position + Vector2(560, ROW_LABEL), "BOUNTY", 12, MUTE)
	_t(MONO, r.position + Vector2(560, ROW_VALUE), "%d cr" % (Game.pest_pay if taken else int(shown["pay"])), 20, AMBER)
	var held: String = Game.guns["held"]
	_t(MONO, r.position + Vector2(680, ROW_LABEL), "ON FOOT", 12, MUTE)
	_t(MONO, r.position + Vector2(680, ROW_VALUE), str(Foot.GUNS[held]["label"]) if Foot.GUNS.has(held) else "no gun", 17, GREEN if Foot.GUNS.has(held) else BAD)


func _draw_poker() -> void:
	_main_header("CAS-02", "FIVE-CARD DRAW  //  JACKS OR BETTER", MAGENTA)
	var p := MAIN.position + Vector2(30, 76)

	_t(MONO, p + Vector2(0, 16), "BET", 13, MUTE)
	var bx := p.x + 52.0
	for i in BETS.size():
		var chosen := i == bet_index
		var r := Rect2(bx, p.y - 2.0, 62, 28)
		_module(r, 7.0, CYAN_BG if chosen else Color(0, 0, 0, 0), CYAN if chosen else LINE2, 1.5)
		_t(MONO, r.position + Vector2(0, 20), str(BETS[i]), 16, CYAN if chosen else MUTE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		bx += 72.0
	_t(MONO, p + Vector2(380, 16), "CREDITS", 13, MUTE)
	_t(HEAD, p + Vector2(462, 20), "%d" % Game.credits, 26, AMBER)

	# Pay table, three columns. The winning entry fills in.
	for i in Poker.PAYOUTS.size():
		var entry: Array = Poker.PAYOUTS[i]
		var won := poker.state == "result" and poker.outcome == i
		var at := p + Vector2(265.0 * float(i % 3), 56.0 + 34.0 * float(i / 3))
		_pill(at, "%s x%d" % [entry[0], entry[1]], AMBER if won else LINE2, won, 13)
		if not won:
			_t(MONO, at + Vector2(9, 16), "%s x%d" % [entry[0], entry[1]], 13, MUTE)

	var total := CARD_SIZE.x * 5.0 + CARD_GAP * 4.0
	var x := MAIN.position.x + (MAIN.size.x - total) / 2.0
	for i in 5:
		var rect := Rect2(Vector2(x + (CARD_SIZE.x + CARD_GAP) * float(i), CARD_TOP), CARD_SIZE)
		if poker.state == "bet":
			_draw_card_back(rect)
		else:
			_draw_card(rect, poker.hand[i], poker.held[i])
			if poker.state == "hold":
				if Game.using_pad and i == cursor:
					draw_polyline(_chamfer(rect.grow(7.0), 12.0) + PackedVector2Array([rect.grow(7.0).position]), MAGENTA, 3.0)
				var label := "HELD" if poker.held[i] else "HOLD"
				if not Game.using_pad:
					label = "[%d] %s" % [i + 1, label]
				var w := MONO.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
				_pill(Vector2(rect.position.x + (rect.size.x - w) / 2.0, rect.end.y + 12.0), label,
					AMBER if poker.held[i] else LINE2, poker.held[i], 13)
				if not poker.held[i]:
					_t(MONO, Vector2(rect.position.x + (rect.size.x - w) / 2.0 + 9.0, rect.end.y + 28.0), label, 13, MUTE)

	if note != "":
		var good := poker.state == "result" and poker.outcome >= 0
		_t(HEAD, Vector2(MAIN.position.x, MAIN.end.y - 60.0), note, 28, AMBER if good else MUTE,
			HORIZONTAL_ALIGNMENT_CENTER, MAIN.size.x)


func _draw_card_back(rect: Rect2) -> void:
	_module(rect, 12.0, PANEL, LINE2)
	var c := rect.get_center()
	for k in 3:
		var s := 46.0 - 14.0 * float(k)
		draw_polyline(PackedVector2Array([
			c + Vector2(0, -s), c + Vector2(s * 0.7, 0), c + Vector2(0, s), c + Vector2(-s * 0.7, 0), c + Vector2(0, -s)]),
			Color(CYAN2, 0.7 - 0.2 * float(k)), 2.0)


func _draw_card(rect: Rect2, card: int, is_held: bool) -> void:
	var suit := card % 4
	var colour := MAGENTA if suit == Poker.HEARTS or suit == Poker.DIAMONDS else FG
	_module(rect, 12.0, AMBER_BG if is_held else PANEL, AMBER if is_held else CYAN, 3.0 if is_held else 2.0)
	_t(HEAD, rect.position + Vector2(12, 44), Poker.RANK_NAMES[card / 4], 40, colour)
	_draw_suit(rect.position + Vector2(rect.size.x / 2.0, rect.size.y * 0.64), 32.0, suit, colour)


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


func _draw_keys() -> void:
	_module(KEYS, 10.0, PANEL, LINE2)
	var keys := "[TAB] NEXT MODULE     [E] / [ESC] LOG OFF"
	if mode == "status":
		keys = "[L] PAY LEASE INSTALMENT     [TAB] NEXT MODULE     [E] / [ESC] LOG OFF"
	elif mode == "jobs":
		keys = "[1]-[5] ACCEPT CONTRACT     [TAB] NEXT MODULE     [E] / [ESC] LOG OFF"
	if mode == "poker":
		match poker.state:
			"bet":
				keys = "[A] [D] BET     [SPACE] DEAL     [TAB] NEXT MODULE     [ESC] BACK"
			"hold":
				keys = "[1]-[5] HOLD / RELEASE     [SPACE] DRAW     [ESC] QUIT HAND"
			"result":
				keys = "[SPACE] NEXT HAND     [TAB] NEXT MODULE     [ESC] BACK"
	if Game.using_pad:
		keys = "[LB] / [RB] NEXT MODULE     [B] LOG OFF"
		if mode == "status":
			keys = "[X] PAY LEASE INSTALMENT     " + keys
		elif mode == "jobs":
			keys = "[D-PAD] SELECT     [A] ACCEPT CONTRACT     " + keys
		elif mode == "poker":
			match poker.state:
				"bet":
					keys = "[D-PAD] BET     [A] / [START] DEAL     [LB] / [RB] NEXT MODULE     [B] BACK"
				"hold":
					keys = "[D-PAD] MOVE     [A] HOLD / RELEASE     [START] DRAW     [B] QUIT HAND"
				"result":
					keys = "[A] / [START] NEXT HAND     [LB] / [RB] NEXT MODULE     [B] BACK"
	_t(MONO, KEYS.position + Vector2(0, 31), keys, 16, CYAN, HORIZONTAL_ALIGNMENT_CENTER, KEYS.size.x)
