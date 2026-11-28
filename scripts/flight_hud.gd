extends Control
## Flight display, drawn over the game while piloting a hover vehicle: heading
## tape, speed and altitude readouts, and (in the cockpit view) a horizon line
## and reticle. Uses the cyberdeck palette and fonts from computer.gd.

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const GREEN := Color("4dffb0")
const MAGENTA := Color("ff3d9a")
const PANEL := Color(0.02, 0.03, 0.06, 0.55)
const TICK := 30.0  # pixels per 10 degrees on the heading tape

var craft = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_for(aircraft) -> void:
	craft = aircraft
	visible = aircraft != null


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _text(font: Font, pos: Vector2, text: String, size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, size, colour)


func _readout(pos: Vector2, label: String, value: String, unit: String, colour: Color) -> void:
	var r := Rect2(pos, Vector2(150, 64))
	draw_rect(r, PANEL)
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), colour)
	_text(MONO, r.position + Vector2(14, 20), label, 13, Color(colour, 0.7))
	_text(HEAD, r.position + Vector2(14, 52), value, 30, colour)
	_text(MONO, r.position + Vector2(r.size.x - 12, 50), unit, 13, Color(colour, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 0)


func _draw() -> void:
	if craft == null:
		return
	var cx := size.x / 2.0
	var cy := size.y / 2.0

	# Heading tape.
	var tape := Rect2(cx - 210.0, 34.0, 420.0, 40.0)
	draw_rect(tape, PANEL)
	draw_rect(tape, Color(CYAN, 0.5), false, 1.5)
	var hdg: int = craft.heading()
	for step in range(-9, 10):
		var mark := int(round(float(hdg) / 10.0)) * 10 + step * 10
		var x := cx + float(mark - hdg) / 10.0 * TICK
		if x < tape.position.x + 8.0 or x > tape.end.x - 8.0:
			continue
		var deg := posmod(mark, 360)
		var major := deg % 30 == 0
		draw_line(Vector2(x, tape.end.y), Vector2(x, tape.end.y - (12.0 if major else 6.0)), CYAN, 1.5)
		if major:
			var label := str(deg / 10)
			match deg:
				0: label = "N"
				90: label = "E"
				180: label = "S"
				270: label = "W"
			_text(MONO, Vector2(x - 20.0, tape.position.y + 18.0), label, 14, AMBER if deg % 90 == 0 else CYAN,
				HORIZONTAL_ALIGNMENT_CENTER, 40.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 8, tape.end.y + 12), Vector2(cx + 8, tape.end.y + 12), Vector2(cx, tape.end.y + 1)]), AMBER)
	_text(HEAD, Vector2(cx - 40.0, tape.end.y + 36.0), "%03d" % hdg, 20, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 80.0)

	# Speed and altitude.
	_readout(Vector2(cx - 400.0, cy - 32.0), "SPD", str(craft.kmh()), "KM/H", CYAN)
	_readout(Vector2(cx + 250.0, cy - 32.0), "ALT", str(craft.altitude()), "M", GREEN)
	if absf(craft.vy) > 0.6:  # climb or sink arrow
		var up: bool = craft.vy > 0.0
		var a := Vector2(cx + 420.0, cy)
		var d := -1.0 if up else 1.0
		draw_colored_polygon(PackedVector2Array([a + Vector2(-9, -d * 8), a + Vector2(9, -d * 8), a + Vector2(0, d * 10)]), GREEN)

	# Status line.
	var status := "FLIGHT"
	var status_colour := CYAN
	if craft.can_exit():
		status = "LANDED   [E] GET OUT"
		status_colour = GREEN
	elif craft.global_position.y >= craft.CEILING - 1.0:
		status = "CEILING"
		status_colour = MAGENTA
	elif craft.is_on_floor():
		status = "WHEELS DOWN   [SPACE] LIFT OFF"
	elif absf(craft.speed) < 3.0:
		status = "HOVER"
		status_colour = AMBER
	_text(MONO, Vector2(0.0, size.y - 120.0), status, 18, status_colour, HORIZONTAL_ALIGNMENT_CENTER, size.x)

	if not craft.in_cockpit:
		return
	# Cockpit view only: horizon line and reticle.
	var roll: float = -craft.bank()                 # positive when banking left
	var drop: float = -craft.pitch() * 320.0        # nose up pushes the horizon down
	var dir := Vector2(cos(roll), sin(roll))
	var mid := Vector2(cx, cy + drop)
	draw_line(mid - dir * 260.0, mid - dir * 70.0, Color(GREEN, 0.75), 2.0)
	draw_line(mid + dir * 70.0, mid + dir * 260.0, Color(GREEN, 0.75), 2.0)
	draw_arc(Vector2(cx, cy), 10.0, 0.0, TAU, 24, CYAN, 2.0)
	draw_line(Vector2(cx - 44, cy), Vector2(cx - 14, cy), CYAN, 2.0)
	draw_line(Vector2(cx + 14, cy), Vector2(cx + 44, cy), CYAN, 2.0)
	draw_line(Vector2(cx, cy - 14), Vector2(cx, cy - 26), CYAN, 2.0)
