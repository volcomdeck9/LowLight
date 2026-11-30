extends Control
## A cabin screen, drawn smooth in the phone's palette into a SubViewport (cabin.gd puts it on a quad).
## "cluster": the driver's 80s digital cluster: a bar-graph rev counter, big speed digits, the gear,
## drift points. "centre": a heading strip and the time. Redrawn only while the driver looks from the seat.

const BG := Color("04050b")
const LINE := Color("1a2742")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const MAGENTA := Color("ff3d9a")
const GREEN := Color("4dffb0")
const BARS := 22
const GEARS := 5

var car
var mode := "cluster"
var head := preload("res://fonts/ChakraPetch-SemiBold.ttf")
var mono := preload("res://fonts/IBMPlexMono-Medium.ttf")


func _process(_delta: float) -> void:
	var vp := get_parent() as SubViewport
	if car == null or vp == null:
		return
	var live: bool = car.in_cockpit and car.driver != null
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	if live:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if mode == "cluster":
		_cluster()
	else:
		_centre()


func _cluster() -> void:
	var kmh: int = car.kmh() if car != null else 0
	var frac := clampf(float(kmh) / maxf(car.max_speed * 3.6, 1.0) if car != null else 0.0, 0.0, 1.0)
	var g := mini(int(frac * GEARS), GEARS - 1)
	var rpm := 0.18 + 0.82 * clampf(frac * GEARS - float(g), 0.0, 1.0) if kmh > 2 else 0.12
	var reverse: bool = car != null and car.speed < -0.5
	# Rev counter: bars rising left to right, cyan, then amber, the last four magenta.
	var lit := int(round(rpm * BARS))
	for i in BARS:
		var x := 18.0 + i * 13.0
		var h := 22.0 + i * 2.6
		var col := CYAN if i < BARS - 8 else (AMBER if i < BARS - 4 else MAGENTA)
		draw_rect(Rect2(x, 104.0 - h, 9.0, h), col if i < lit else Color(col, 0.12))
	draw_string(mono, Vector2(18, 124), "x1000 RPM", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTE)
	for k in 9:
		draw_string(mono, Vector2(18.0 + k * 35.5, 140), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTE)
	# Speed and gear.
	draw_string(head, Vector2(296, 112), "%d" % kmh, HORIZONTAL_ALIGNMENT_RIGHT, 136, 84, FG)
	draw_string(mono, Vector2(446, 112), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CYAN)
	var gear := "R" if reverse else ("N" if kmh <= 2 else str(g + 1))
	draw_rect(Rect2(446, 40, 50, 42), Color(CYAN, 0.12))
	draw_rect(Rect2(446, 40, 50, 42), CYAN, false, 2.0)
	draw_string(head, Vector2(446, 74), gear, HORIZONTAL_ALIGNMENT_CENTER, 50, 34, CYAN)
	# Bottom line: drift points when sliding, else the clock.
	draw_line(Vector2(14, 154), Vector2(498, 154), LINE, 2.0)
	var drift: float = car.drift_points if car != null else 0.0
	if drift > 0.0:
		draw_string(mono, Vector2(18, 180), "DRIFT %d   %d°" % [int(drift), int(car.slip)], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MAGENTA)
	else:
		draw_string(mono, Vector2(18, 180), "DAY %d   %s" % [Game.day, Game.clock_text()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MUTE)
	draw_string(mono, Vector2(330, 180), str(car.title) if car != null else "", HORIZONTAL_ALIGNMENT_RIGHT, 168, 16, CYAN)


func _centre() -> void:
	var heading := fposmod(rad_to_deg(car.rotation.y if car != null else 0.0), 360.0)
	draw_string(mono, Vector2(16, 30), "NAV", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CYAN)
	draw_string(mono, Vector2(0, 30), Game.clock_text(), HORIZONTAL_ALIGNMENT_RIGHT, 240, 16, FG)
	draw_line(Vector2(12, 42), Vector2(244, 42), LINE, 2.0)
	# Heading tape: a tick every 5 degrees, taller every 15, letters at the cardinals and between them,
	# laid out by each mark's angle off the heading (wrapped), so nothing doubles up or jumps.
	var mid := 128.0
	var px := 2.2                                   # pixels per degree: 100 degrees across the tape
	var tape := Rect2(18, 52, 220, 70)
	draw_rect(tape, Color(LINE, 0.35))
	var first := int(floor((heading - 50.0) / 5.0)) * 5
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for k in range(first, first + 105, 5):
		var off := wrapf(float(k) - heading, -180.0, 180.0)
		var x := mid + off * px
		if x < tape.position.x + 4.0 or x > tape.end.x - 4.0:
			continue
		var deg := posmod(k, 360)
		var fade := clampf(1.0 - absf(off) / 50.0, 0.25, 1.0)
		var tall := deg % 15 == 0
		draw_line(Vector2(x, tape.position.y), Vector2(x, tape.position.y + (14.0 if tall else 7.0)), Color(FG if tall else MUTE, fade), 2.0)
		if names.has(deg):
			var big := deg % 90 == 0
			draw_string(head, Vector2(x - 24, tape.position.y + 44), names[deg], HORIZONTAL_ALIGNMENT_CENTER, 48,
				22 if big else 15, Color(FG if big else MUTE, fade))
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 7, tape.position.y - 6), Vector2(mid + 7, tape.position.y - 6),
		Vector2(mid, tape.position.y + 5)]), MAGENTA)
	draw_line(Vector2(mid, tape.position.y + 5), Vector2(mid, tape.end.y), Color(MAGENTA, 0.5), 1.0)
	draw_string(head, Vector2(0, 156), "%03d°" % (int(round(heading)) % 360), HORIZONTAL_ALIGNMENT_CENTER, 256, 30, CYAN)
	draw_string(mono, Vector2(0, 182), "CR %d" % Game.credits, HORIZONTAL_ALIGNMENT_CENTER, 256, 14, AMBER)
