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
	draw_rect(Rect2(446, 30, 50, 44), Color(CYAN, 0.12))
	draw_rect(Rect2(446, 30, 50, 44), CYAN, false, 2.0)
	draw_string(head, Vector2(446, 66), gear, HORIZONTAL_ALIGNMENT_CENTER, 50, 34, CYAN)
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
	draw_string(mono, Vector2(14, 28), "NAV", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CYAN)
	draw_string(mono, Vector2(0, 28), Game.clock_text(), HORIZONTAL_ALIGNMENT_RIGHT, 242, 16, FG)
	draw_line(Vector2(12, 40), Vector2(244, 40), LINE, 2.0)
	# Heading strip: ticks every 15 degrees, letters at the cardinals, the car's heading in the middle.
	var mid := 128.0
	for d in range(-90, 91, 15):
		var deg := fposmod(heading + float(d), 360.0)
		var snapped := int(round(deg / 15.0)) * 15
		var x := mid + (float(snapped) - deg + float(d)) * 1.3
		if x < 10.0 or x > 246.0:
			continue
		var big := snapped % 90 == 0
		draw_line(Vector2(x, 70), Vector2(x, 70.0 + (16.0 if big else 8.0)), FG if big else MUTE, 2.0)
		if big:
			var names := {0: "N", 90: "E", 180: "S", 270: "W"}
			draw_string(head, Vector2(x - 20, 112), names.get(snapped % 360, ""), HORIZONTAL_ALIGNMENT_CENTER, 40, 22, FG)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 8, 56), Vector2(mid + 8, 56), Vector2(mid, 68)]), MAGENTA)
	draw_string(head, Vector2(0, 156), "%03d°" % int(heading), HORIZONTAL_ALIGNMENT_CENTER, 256, 30, CYAN)
	draw_string(mono, Vector2(0, 182), "CR %d" % Game.credits, HORIZONTAL_ALIGNMENT_CENTER, 256, 14, AMBER)
