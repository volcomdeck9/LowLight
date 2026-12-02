extends Control
## Listings, the decorate catalogue, and the placement bar. Drawn in the same
## palette as the home computer. homes.gd owns the state; this only paints it.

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
const AMBER := Color("f2b441")
const MAGENTA := Color("ff3d9a")
const GREEN := Color("4dffb0")
const BAD := Color("ef6b5c")
const INK := Color("04050b")

var homes

const CAT_LABEL := {
	"seating": "SEATING", "beds": "BEDS", "tables": "TABLES", "desks": "DESKS",
	"storage": "STORAGE", "kitchen": "KITCHEN", "tech": "TECH", "lights": "LIGHTS",
	"signs": "SIGNS", "plants": "PLANTS", "decor": "DECOR", "small": "SMALL", "bath": "BATH",
}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _draw() -> void:
	if homes == null or homes.ui == "":
		return
	# Laid out for a 1280-wide canvas; a wider one (the Steam Deck) centres it.
	var centre := Vector2(floorf((size.x - 1280.0) / 2.0), 0.0)
	if homes.ui == "place":
		draw_set_transform(centre)
		_place_bar()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	draw_set_transform(centre)
	if homes.ui == "listings":
		_listings()
	elif homes.ui == "shop":
		_shop()
	elif homes.ui == "read":
		_read()
	elif homes.ui == "finish":
		_finish()
	else:
		_catalogue()


func _listings() -> void:
	var list: Array = homes.order
	_panel(Rect2(70, 70, 1140, 820), PANEL, LINE2)
	_text(HEAD, Vector2(100, 118), "H O U S I N G", 28, FG)
	_text(MONO, Vector2(100, 146), "BUY A DOOR  //  %d CR ON HAND" % Game.credits, 14, CYAN)
	var n := 0
	for id in list:
		if homes.owns(id):
			n += 1
	_text(MONO, Vector2(860, 146), "%d OWNED" % n, 14, GREEN)
	var row_h := 46.0
	var top := maxi(0, homes.list_i - 8)
	for i in range(top, mini(list.size(), top + 12)):
		var id: String = list[i]
		var spec: Dictionary = homes.places[id]["spec"]
		var r := Rect2(96, 176 + (i - top) * row_h, 520, 40)
		var on: bool = i == homes.list_i
		draw_rect(r, Color(CYAN, 0.16) if on else Color(1, 1, 1, 0.03))
		if on:
			draw_rect(Rect2(r.position, Vector2(4, r.size.y)), CYAN)
		var mark := ""
		if homes.home_id == id:
			mark = "  HOME"
		elif homes.owns(id):
			mark = "  OWNED"
		_text(HEAD, r.position + Vector2(16, 27), str(spec["name"]) + mark, 18, INK if on else FG)
		_text(MONO, r.position + Vector2(300, 26), "%d" % int(spec["price"]), 16, AMBER if not homes.owns(id) else GREEN)
		_text(MONO, r.position + Vector2(380, 25), str(spec.get("level_label", "")), 12, INK if on else MUTE)
	var id: String = list[homes.list_i]
	var spec: Dictionary = homes.places[id]["spec"]
	var box := Rect2(650, 176, 520, 560)
	_panel(box, PANEL2, LINE)
	_text(MONO, box.position + Vector2(24, 36), "LISTING", 13, CYAN2)
	_text(HEAD, box.position + Vector2(24, 78), str(spec["name"]), 28, FG)
	_text(MONO, box.position + Vector2(24, 112), str(spec["where"]), 15, CYAN)
	_text(MONO, box.position + Vector2(24, 134), "%s  //  %s" % [str(spec.get("district_label", "")), str(spec.get("level_label", ""))], 13, CYAN2)
	_text(HEAD, box.position + Vector2(24, 160), "%d CR EMPTY" % int(spec["price"]), 26, AMBER if not homes.owns(id) else GREEN)
	if not homes.owns(id):
		_text(HEAD, box.position + Vector2(24, 196), "%d CR FURNISHED" % homes.ask_price(id, true), 22, CYAN)
		_text(MONO, box.position + Vector2(24, 224), "SERVICE %d CR A NIGHT" % int(spec.get("service", 0)), 13, MUTE)
	var state := "FOR SALE, DRESSED"
	if homes.home_id == id:
		state = "YOUR HOME"
	elif homes.owns(id):
		state = "OWNED"
	_text(MONO, box.position + Vector2(24, 252), state, 14, GREEN if homes.owns(id) else MUTE)
	_wrap(box.position + Vector2(24, 290), str(spec["blurb"]), 470)
	if homes.note != "":
		_text(MONO, Vector2(96, 760), homes.note, 16, MAGENTA)
	var keys := "[W]/[S] SELECT    [E] EMPTY    [F] FURNISHED    [ENTER] VISIT    [H] HOME    [ESC] CLOSE"
	if Game.using_pad:
		keys = "[D-PAD] SELECT    [A] EMPTY    [LB] FURNISHED    [X] VISIT    [Y] HOME    [B] CLOSE"
	_text(MONO, Vector2(70, 850), keys, 15, CYAN, HORIZONTAL_ALIGNMENT_CENTER, 1140)


func _shop() -> void:
	var goods: Array = homes.shop_goods(homes.shop_which)
	var title := "CURIO STALL" if homes.shop_which == "market" else "CROWN CURIOS"
	_panel(Rect2(180, 90, 920, 760), PANEL, LINE2)
	_text(HEAD, Vector2(214, 140), title, 28, FG)
	_text(MONO, Vector2(214, 170), "%d CR    CATALOGUE PRICE" % Game.credits, 14, CYAN)
	if goods.is_empty():
		_text(MONO, Vector2(214, 240), "NOTHING LEFT ON THE TABLE", 16, MUTE)
	var top := maxi(0, homes.shop_i - 8)
	for i in range(top, mini(goods.size(), top + 12)):
		var it: Dictionary = goods[i]
		var r := Rect2(214, 200 + (i - top) * 46, 640, 40)
		var on: bool = i == homes.shop_i
		draw_rect(r, Color(CYAN, 0.16) if on else Color(1, 1, 1, 0.03))
		if on:
			draw_rect(Rect2(r.position, Vector2(4, r.size.y)), MAGENTA if bool(it.get("rare", false)) else CYAN)
		var tag := "  RARE" if bool(it.get("rare", false)) else ""
		_text(HEAD, r.position + Vector2(16, 27), str(it["name"]) + tag, 16, AMBER if bool(it.get("rare", false)) else FG)
		_text(MONO, r.position + Vector2(500, 26), "%d" % int(it["price"]), 15, AMBER)
	_text(MONO, Vector2(180, 800), "[W]/[S] SELECT    [E] BUY    [ESC] CLOSE", 15, CYAN, HORIZONTAL_ALIGNMENT_CENTER, 920)
	if homes.note != "":
		_text(MONO, Vector2(214, 760), homes.note, 16, MAGENTA)


func _read() -> void:
	_panel(Rect2(280, 180, 720, 460), PANEL, LINE2)
	_text(MONO, Vector2(314, 230), "FOUND", 13, CYAN2)
	_text(HEAD, Vector2(314, 280), homes.read_title, 26, AMBER)
	_wrap(Vector2(314, 340), homes.read_body, 640)
	_text(MONO, Vector2(280, 590), "[E] OR [ESC] CLOSE", 15, CYAN, HORIZONTAL_ALIGNMENT_CENTER, 720)


func _catalogue() -> void:
	_panel(Rect2(70, 70, 1140, 820), PANEL, LINE2)
	_text(HEAD, Vector2(100, 118), "D E C O R A T E", 28, FG)
	var cat_count := 0
	for c in homes.CATS:
		cat_count += homes.items(c).size()
	_text(MONO, Vector2(100, 146), "%d PIECES    %d CR" % [cat_count, Game.credits], 14, CYAN)
	if homes.inside_id != "":
		var hid: String = homes.inside_id
		_text(MONO, Vector2(520, 146), "COMFORT %d / %d  %s" % [homes.comfort_score(hid), homes.tier_need(hid), homes.comfort_label(hid)], 14, AMBER)
	for i in homes.CATS.size():
		var c: String = homes.CATS[i]
		var on: bool = c == homes.cat_name
		var r := Rect2(96, 176 + i * 48, 230, 42)
		draw_rect(r, Color(CYAN, 0.18) if on else Color(1, 1, 1, 0.03))
		_text(HEAD, r.position + Vector2(14, 28), CAT_LABEL[c], 16, INK if on else FG)
		_text(MONO, r.position + Vector2(150, 27), str(homes.items(c).size()), 14, CYAN2)
	var items: Array = homes.items(homes.cat_name)
	var top := maxi(0, homes.cat_i - 8)
	for i in range(top, mini(items.size(), top + 12)):
		var it: Dictionary = items[i]
		var r := Rect2(350, 176 + (i - top) * 48, 470, 42)
		var on: bool = i == homes.cat_i
		draw_rect(r, Color(CYAN, 0.16) if on else Color(1, 1, 1, 0.03))
		if on:
			draw_rect(Rect2(r.position, Vector2(4, r.size.y)), MAGENTA)
		_text(HEAD, r.position + Vector2(16, 28), str(it["name"]), 16, FG)
		_text(MONO, r.position + Vector2(360, 27), "%d" % int(it["price"]), 15, AMBER)
	if not items.is_empty():
		var it: Dictionary = items[homes.cat_i]
		var box := Rect2(850, 176, 320, 420)
		_panel(box, PANEL2, LINE)
		_text(MONO, box.position + Vector2(18, 32), str(CAT_LABEL[homes.cat_name]), 13, CYAN2)
		_text(HEAD, box.position + Vector2(18, 78), str(it["name"]), 22, FG)
		_text(HEAD, box.position + Vector2(18, 130), "%d CR" % int(it["price"]), 28, AMBER)
		_text(MONO, box.position + Vector2(18, 180), "SELLS FOR %d" % maxi(1, int(it["price"]) / 2), 13, MUTE)
		_text(MONO, box.position + Vector2(18, 220), "%.2f x %.2f M" % [float(it["w"]), float(it["d"])], 15, FG)
		var how := "FLOOR"
		if str(it["place"]) == "wall":
			how = "WALL"
		elif float(it.get("surface", 0.0)) > 0.0:
			how = "SURFACE"
		elif str(it["place"]) == "surface":
			how = "SMALL / SURFACE"
		_text(MONO, box.position + Vector2(18, 252), how, 15, CYAN)
		_text(MONO, box.position + Vector2(18, 300), "HEIGHT %.2f M" % float(it["h"]), 14, MUTE)
	if homes.note != "":
		_text(MONO, Vector2(96, 760), homes.note, 16, MAGENTA)
	var keys := "[A]/[D] CATEGORY    [W]/[S] ITEM    [E] PLACE    [G] SURFACES    [ESC] BACK"
	if Game.using_pad:
		keys = "[LB]/[RB] CATEGORY    [D-PAD] ITEM    [A] PLACE    [B] BACK"
	_text(MONO, Vector2(70, 850), keys, 15, CYAN, HORIZONTAL_ALIGNMENT_CENTER, 1140)


func _finish() -> void:
	var kind: String = homes.finish_kind
	var list: Array = preload("res://scripts/housing/finishes.gd").of_kind(kind)
	_panel(Rect2(160, 120, 960, 700), PANEL, LINE2)
	_text(HEAD, Vector2(190, 170), "S U R F A C E S", 28, FG)
	var side: String = homes.finish_side if kind == "wall" else kind
	_text(MONO, Vector2(190, 204), "ROOM %d    %s    %d CR" % [homes.finish_room, side.to_upper(), Game.credits], 14, CYAN)
	var top := maxi(0, homes.finish_i - 8)
	for i in range(top, mini(list.size(), top + 10)):
		var it: Dictionary = list[i]
		var r := Rect2(190, 230 + (i - top) * 46, 700, 40)
		var on: bool = i == homes.finish_i
		draw_rect(r, Color(CYAN, 0.16) if on else Color(1, 1, 1, 0.03))
		_text(HEAD, r.position + Vector2(16, 27), str(it["name"]), 16, FG)
		_text(MONO, r.position + Vector2(560, 26), "%d" % int(it["price"]), 15, AMBER)
	_text(MONO, Vector2(160, 770), "[A]/[D] KIND    [Q]/[R] ROOM    [Z] WALL    [E] APPLY    [ESC] BACK", 15, CYAN, HORIZONTAL_ALIGNMENT_CENTER, 960)
	if homes.note != "":
		_text(MONO, Vector2(190, 730), homes.note, 16, MAGENTA)


func _place_bar() -> void:
	var bar := Rect2(80, 860, 1120, 72)
	_panel(bar, Color(PANEL, 0.92), CYAN)
	var item: Dictionary = homes.held_item()
	var name := "POINT AT SOMETHING" if item.is_empty() else str(item["name"])
	_text(HEAD, bar.position + Vector2(24, 30), name, 20, FG)
	var fit := "FITS" if homes.ghost_ok else "BLOCKED"
	if item.is_empty():
		fit = ""
	_text(MONO, bar.position + Vector2(24, 56), fit, 14, GREEN if homes.ghost_ok else BAD)
	if not item.is_empty() and homes.held_from < 0:
		var listed := int(item["price"])
		var paid := int(homes.tokens.get(str(item["id"]), 0)) > 0
		var price_line := "LIST %d" % listed if paid else "%d CR" % listed
		_text(MONO, bar.position + Vector2(220, 56), price_line, 14, AMBER)
	if homes.held_tint != "":
		_text(MONO, bar.position + Vector2(360, 56), homes.held_tint.to_upper(), 14, MAGENTA)
	_text(MONO, bar.position + Vector2(420, 44), "HAND %d CR" % Game.credits, 16, AMBER)
	if homes.note != "":
		_text(MONO, bar.position + Vector2(680, 44), homes.note, 16, MAGENTA)
	var keys := "E PLACE   Q/R TURN   X PICK UP   Z SELL   TAB LIST   ESC BACK"
	if not item.is_empty() and str(item["place"]) == "wall":
		keys = "E PLACE   Q/R HEIGHT   X CANCEL   Z SELL   TAB LIST   ESC BACK"
	if Game.using_pad:
		keys = "A PLACE   LB/RB TURN   X PICK UP   R-STICK SELL   Y LIST   B BACK"
	_text(MONO, Vector2(80, 848), keys, 13, CYAN)


func _panel(r: Rect2, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array([
		r.position, Vector2(r.end.x - 16, r.position.y), Vector2(r.end.x, r.position.y + 16),
		r.end, Vector2(r.position.x + 16, r.end.y), Vector2(r.position.x, r.end.y - 16),
	])
	draw_colored_polygon(pts, fill)
	draw_polyline(pts + PackedVector2Array([r.position]), edge, 2.0)


func _text(font: Font, pos: Vector2, text: String, font_size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, font_size, colour)


func _wrap(pos: Vector2, text: String, width: float) -> void:
	var words := text.split(" ")
	var line := ""
	var y := pos.y
	for w in words:
		var trial := w if line == "" else line + " " + w
		if MONO.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > width and line != "":
			_text(MONO, Vector2(pos.x, y), line, 16, FG)
			y += 26
			line = w
		else:
			line = trial
	if line != "":
		_text(MONO, Vector2(pos.x, y), line, 16, FG)
