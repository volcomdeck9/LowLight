extends Control
## Flight display, drawn over the game while piloting a hover vehicle.
## Outside view: heading tape, speed and altitude boxes, a status line.
## Cockpit view: the same heading tape plus a head-up display on the glass
## (pitch ladder, speed and altitude tapes, flight-path reticle) and an
## instrument panel across the bottom: speed dial, radar scope with the
## delivery target and home on it, altitude dial with a climb gauge, thrust
## and pod meters, and warning lamps.
## Uses the cyberdeck palette and fonts from computer.gd. Sizes are for a
## 960-pixel-tall window and scale with it.

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const GREEN := Color("4dffb0")
const MAGENTA := Color("ff3d9a")
const BAD := Color("ef6b5c")
const MUTE := Color("8097aa")
const DASH := Color("070a14")
const DASH2 := Color("111a30")
const LINE := Color("2c4268")
const PANEL := Color(0.02, 0.03, 0.06, 0.55)
const TICK := 30.0          # pixels per 10 degrees on the heading tape
const RADAR_RANGE := 320.0  # metres from the centre of the scope to its rim

var craft = null
var clearance := 999.0      # metres of air under the craft (radar altitude)
var k := 1.0                # scale: 1 at 960 pixels tall
var clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_for(aircraft) -> void:
	craft = aircraft
	visible = aircraft != null


func _process(delta: float) -> void:
	if visible:
		clock += delta
		queue_redraw()


func _physics_process(_delta: float) -> void:
	if craft == null or not visible:
		return
	# What is underneath: a ray straight down from the belly.
	var from: Vector3 = craft.global_position + Vector3(0, 0.4, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 400.0, 0))
	query.exclude = [craft.get_rid()]
	var hit: Dictionary = craft.get_world_3d().direct_space_state.intersect_ray(query)
	clearance = 999.0 if hit.is_empty() else maxf(0.0, from.y - 0.4 - hit.position.y)


func _text(font: Font, pos: Vector2, text: String, size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, int(size * k), colour)


func _readout(pos: Vector2, label: String, value: String, unit: String, colour: Color) -> void:
	var r := Rect2(pos, Vector2(150, 64))
	draw_rect(r, PANEL)
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), colour)
	_text(MONO, r.position + Vector2(14, 20), label, 13, Color(colour, 0.7))
	_text(HEAD, r.position + Vector2(14, 52), value, 30, colour)
	_text(MONO, r.position + Vector2(r.size.x - 12, 50), unit, 13, Color(colour, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 0)


func _status() -> Array:
	if craft.can_exit():
		return ["LANDED   [E] GET OUT", GREEN]
	if craft.global_position.y >= craft.CEILING - 1.0:
		return ["CEILING", MAGENTA]
	if craft.is_on_floor():
		return ["WHEELS DOWN   [SPACE] LIFT OFF", CYAN]
	if absf(craft.speed) < 3.0:
		return ["HOVER", AMBER]
	return ["FLIGHT", CYAN]


func _draw() -> void:
	if craft == null:
		return
	k = size.y / 960.0
	var cx := size.x / 2.0
	var cy := size.y / 2.0
	_heading_tape(cx)
	var status := _status()
	if not craft.in_cockpit:
		_readout(Vector2(cx - 400.0, cy - 32.0), "SPD", str(craft.kmh()), "KM/H", CYAN)
		_readout(Vector2(cx + 250.0, cy - 32.0), "ALT", str(craft.altitude()), "M", GREEN)
		if absf(craft.vy) > 0.6:  # climb or sink arrow
			var d := -1.0 if craft.vy > 0.0 else 1.0
			var a := Vector2(cx + 420.0, cy)
			draw_colored_polygon(PackedVector2Array([a + Vector2(-9, -d * 8), a + Vector2(9, -d * 8), a + Vector2(0, d * 10)]), GREEN)
		_text(MONO, Vector2(0.0, size.y - 120.0), status[0], 18, status[1], HORIZONTAL_ALIGNMENT_CENTER, size.x)
		return
	_canopy()
	_glass(cx, cy)
	_panel(status)


# --- shared ------------------------------------------------------------------------

func _heading_tape(cx: float) -> void:
	var tape := Rect2(cx - 210.0 * k, 34.0 * k, 420.0 * k, 40.0 * k)
	draw_rect(tape, PANEL)
	draw_rect(tape, Color(CYAN, 0.5), false, 1.5)
	var hdg: int = craft.heading()
	for step in range(-9, 10):
		var mark := int(round(float(hdg) / 10.0)) * 10 + step * 10
		var x := cx + float(mark - hdg) / 10.0 * TICK * k
		if x < tape.position.x + 8.0 or x > tape.end.x - 8.0:
			continue
		var deg := posmod(mark, 360)
		var major := deg % 30 == 0
		draw_line(Vector2(x, tape.end.y), Vector2(x, tape.end.y - (12.0 if major else 6.0) * k), CYAN, 1.5)
		if major:
			var label := str(deg / 10)
			match deg:
				0: label = "N"
				90: label = "E"
				180: label = "S"
				270: label = "W"
			_text(MONO, Vector2(x - 20.0 * k, tape.position.y + 18.0 * k), label, 14, AMBER if deg % 90 == 0 else CYAN,
				HORIZONTAL_ALIGNMENT_CENTER, 40.0 * k)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 8 * k, tape.end.y + 12 * k), Vector2(cx + 8 * k, tape.end.y + 12 * k), Vector2(cx, tape.end.y + 1)]), AMBER)
	_text(HEAD, Vector2(cx - 40.0 * k, tape.end.y + 36.0 * k), "%03d" % hdg, 20, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 80.0 * k)


# --- cockpit: frame and glass ------------------------------------------------------

## The canopy frame: two pillars leaning in from the corners and a brow across the top.
func _canopy() -> void:
	var w := size.x
	var h := size.y
	for s in [0.0, 1.0]:
		var m := -1.0 if s > 0.5 else 1.0     # mirror for the right-hand pillar
		var x0: float = w * s
		var pillar := PackedVector2Array([
			Vector2(x0, 0), Vector2(x0 + m * w * 0.085, 0), Vector2(x0 + m * w * 0.03, h * 0.76), Vector2(x0, h * 0.76)])
		draw_colored_polygon(pillar, DASH)
		draw_line(pillar[1], pillar[2], LINE, 2.0)
		draw_line(pillar[1] + Vector2(m * 6 * k, 0), pillar[2] + Vector2(m * 6 * k, 0), Color(CYAN, 0.25), 1.0)
	# A faint reflection across the glass.
	draw_line(Vector2(w * 0.20, h * 0.02), Vector2(w * 0.10, h * 0.42), Color(1, 1, 1, 0.035), 26.0 * k)
	draw_line(Vector2(w * 0.25, h * 0.02), Vector2(w * 0.17, h * 0.34), Color(1, 1, 1, 0.025), 10.0 * k)


## Head-up display on the glass: pitch ladder, speed and altitude tapes, reticle.
func _glass(cx: float, cy: float) -> void:
	var roll: float = -craft.bank()                    # positive when banking left
	var per_degree := 12.3 * k                         # pixels per degree: matches the cockpit camera's 78 degree view
	var nose: float = rad_to_deg(craft.pitch())        # nose-up positive
	var dir := Vector2(cos(roll), sin(roll))
	var up := Vector2(sin(roll), -cos(roll))
	var horizon := Vector2(cx, cy) - up * (-nose * per_degree)
	# Horizon and ladder rungs every 10 degrees.
	for step in range(-3, 4):
		var mid := horizon + up * (float(step) * 10.0 * per_degree)
		if (mid - Vector2(cx, cy)).length() > 250.0 * k:
			continue
		if step == 0:
			draw_line(mid - dir * 300.0 * k, mid - dir * 70.0 * k, Color(GREEN, 0.8), 2.0)
			draw_line(mid + dir * 70.0 * k, mid + dir * 300.0 * k, Color(GREEN, 0.8), 2.0)
		else:
			var half := 60.0 * k
			var tone := Color(GREEN, 0.55)
			draw_line(mid - dir * half, mid - dir * 22.0 * k, tone, 1.5)
			draw_line(mid + dir * 22.0 * k, mid + dir * half, tone, 1.5)
			var tick := up * (-8.0 if step > 0 else 8.0) * k
			draw_line(mid - dir * half, mid - dir * half + tick, tone, 1.5)
			draw_line(mid + dir * half, mid + dir * half + tick, tone, 1.5)
			_text(MONO, mid + dir * (half + 8.0 * k) + Vector2(0, 5 * k), "%d" % (step * 10), 12, tone)
	# Bank scale: an arc with a pointer.
	var top := Vector2(cx, cy)
	draw_arc(top, 210.0 * k, deg_to_rad(-120.0), deg_to_rad(-60.0), 20, Color(CYAN, 0.45), 1.5)
	for mark in [-30.0, -15.0, 0.0, 15.0, 30.0]:
		var a := deg_to_rad(-90.0 + mark)
		draw_line(top + Vector2(cos(a), sin(a)) * 210.0 * k, top + Vector2(cos(a), sin(a)) * (222.0 if mark == 0.0 else 217.0) * k, Color(CYAN, 0.6), 1.5)
	var pointer := deg_to_rad(-90.0) - roll
	var tip := top + Vector2(cos(pointer), sin(pointer)) * 207.0 * k
	draw_colored_polygon(PackedVector2Array([
		tip, tip - Vector2(cos(pointer - 0.05), sin(pointer - 0.05)) * 14.0 * k, tip - Vector2(cos(pointer + 0.05), sin(pointer + 0.05)) * 14.0 * k]), AMBER)

	# Reticle: the nose.
	draw_arc(Vector2(cx, cy), 10.0 * k, 0.0, TAU, 24, CYAN, 2.0)
	draw_line(Vector2(cx - 44 * k, cy), Vector2(cx - 14 * k, cy), CYAN, 2.0)
	draw_line(Vector2(cx + 14 * k, cy), Vector2(cx + 44 * k, cy), CYAN, 2.0)
	draw_line(Vector2(cx, cy - 14 * k), Vector2(cx, cy - 26 * k), CYAN, 2.0)

	_tape(Vector2(cx - 350.0 * k, cy), float(craft.kmh()), 10.0, "KM/H", CYAN, true)
	_tape(Vector2(cx + 350.0 * k, cy), float(craft.altitude()), 10.0, "M", GREEN, false)

	# Delivery target: a bracket where it is, or an arrow at the edge pointing to it.
	var world = craft.world
	if world != null and world.target_drop != null and Game.has_parcel:
		var rel := _bearing_to(world.target_drop.global_position)
		var dist: float = Vector2(world.target_drop.global_position.x - craft.global_position.x, world.target_drop.global_position.z - craft.global_position.z).length()
		# Where it sits on the glass (the camera sees 47 degrees to each side, 39 up and down).
		var rise: float = rad_to_deg(atan2(world.target_drop.global_position.y - craft.global_position.y - 1.0, maxf(dist, 1.0))) - nose
		var seen: bool = absf(rel) < 44.0
		var at := Vector2(cx + signf(rel) * size.x * 0.44, cy - 150.0 * k)
		if seen:
			at = Vector2(cx + tan(deg_to_rad(rel)) / tan(deg_to_rad(47.2)) * size.x / 2.0,
				clampf(cy - tan(deg_to_rad(clampf(rise, -38.0, 38.0))) / tan(deg_to_rad(39.0)) * size.y / 2.0, 130.0 * k, size.y * 0.66))
		var tone := AMBER
		if seen:
			draw_rect(Rect2(at - Vector2(16, 16) * k, Vector2(32, 32) * k), tone, false, 2.0)
		else:
			var d := signf(rel)
			draw_colored_polygon(PackedVector2Array([at + Vector2(d * 18, 0) * k, at + Vector2(-d * 8, -12) * k, at + Vector2(-d * 8, 12) * k]), tone)
		_text(MONO, at + Vector2(-70, 36) * k, "%s  %dm" % [world.target_drop.name, int(dist)], 13, tone, HORIZONTAL_ALIGNMENT_CENTER, 140.0 * k)


## A vertical tape of numbers that slides past a fixed pointer box.
func _tape(mid: Vector2, value: float, step: float, unit: String, colour: Color, left: bool) -> void:
	var half := 130.0 * k
	var per_unit := 2.4 * k
	var edge := mid.x + (28.0 if left else -28.0) * k
	draw_line(Vector2(edge, mid.y - half), Vector2(edge, mid.y + half), Color(colour, 0.5), 1.5)
	var first := int(floor((value - half / per_unit) / step)) * int(step)
	var mark := first
	while float(mark) <= value + half / per_unit:
		var y := mid.y - (float(mark) - value) * per_unit
		if mark >= 0 and absf(y - mid.y) < half:
			var major := mark % int(step * 5.0) == 0
			var length := (12.0 if major else 6.0) * k * (-1.0 if left else 1.0)
			draw_line(Vector2(edge, y), Vector2(edge + length, y), Color(colour, 0.7), 1.5)
			if major and absf(y - mid.y) > 18.0 * k:
				_text(MONO, Vector2(edge + (-58.0 if left else 18.0) * k, y + 5 * k), str(mark), 13, Color(colour, 0.75),
					HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 40.0 * k)
		mark += int(step)
	var box := Rect2(mid + Vector2(-46 if left else -34, -16) * k, Vector2(80, 32) * k)
	draw_rect(box, Color(0.02, 0.03, 0.06, 0.85))
	draw_rect(box, colour, false, 2.0)
	_text(HEAD, box.position + Vector2(0, 24) * k, str(int(value)), 22, colour, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	_text(MONO, Vector2(box.position.x, mid.y + half + 18 * k), unit, 12, Color(colour, 0.7), HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


## Degrees from the nose to a point: negative is to the left.
func _bearing_to(p: Vector3) -> float:
	var bearing := rad_to_deg(atan2(p.x - craft.global_position.x, -(p.z - craft.global_position.z)))
	return wrapf(bearing - float(craft.heading()), -180.0, 180.0)


# --- cockpit: instrument panel -----------------------------------------------------

func _panel(status: Array) -> void:
	var w := size.x
	var h := size.y
	var top := h * 0.725
	# The dashboard: a cowl that rises in the middle, with a lit edge.
	var cowl := PackedVector2Array([
		Vector2(0, h), Vector2(0, top + 62 * k), Vector2(w * 0.10, top + 30 * k), Vector2(w * 0.24, top + 6 * k),
		Vector2(w * 0.40, top - 4 * k), Vector2(w * 0.60, top - 4 * k), Vector2(w * 0.76, top + 6 * k),
		Vector2(w * 0.90, top + 30 * k), Vector2(w, top + 62 * k), Vector2(w, h)])
	draw_colored_polygon(cowl, DASH)
	for i in range(1, cowl.size() - 2):
		draw_line(cowl[i], cowl[i + 1], LINE, 3.0)
		draw_line(cowl[i] + Vector2(0, 5 * k), cowl[i + 1] + Vector2(0, 5 * k), Color(MAGENTA, 0.35), 1.0)

	var row := h * 0.868
	_dial(Vector2(w * 0.245, row), 86.0 * k, float(craft.kmh()), float(int(craft.max_speed * 3.6 / 20.0 + 1.0) * 20), 20.0, "KM/H", "SPEED", CYAN)
	_dial(Vector2(w * 0.755, row), 86.0 * k, float(craft.altitude()), float(int(craft.CEILING / 40.0) * 40), 40.0, "M", "ALTITUDE", GREEN)
	_radar(Vector2(w * 0.5, row + 6 * k), 82.0 * k)

	# Bar meters between the dials.
	var thrust: float = clampf(absf(craft.speed) / craft.max_speed, 0.0, 1.0)
	var pods: float = 1.0 - craft.fold
	_meter(Vector2(w * 0.322, row - 52 * k), "THRUST", thrust, "%d%%" % int(thrust * 100.0), CYAN)
	_meter(Vector2(w * 0.322, row - 4 * k), "PODS", pods, "FLIGHT" if pods > 0.5 else "WHEELS", AMBER)
	_meter(Vector2(w * 0.322, row + 44 * k), "CEILING", clampf(craft.global_position.y / craft.CEILING, 0.0, 1.0), "%d M" % int(craft.CEILING), MAGENTA)
	_climb_gauge(Vector2(w * 0.598, row - 62 * k))

	# Radar altitude: air under the belly.
	var ra := "---" if clearance > 398.0 else "%d" % int(clearance)
	_text(MONO, Vector2(w * 0.632, row + 46 * k), "GROUND", 11, MUTE)
	_text(HEAD, Vector2(w * 0.632, row + 72 * k), ra + " M", 20, BAD if clearance < 8.0 and craft.vy < -1.0 else GREEN)

	# Warning lamps along the cowl.
	var sink: bool = clearance < 14.0 and craft.vy < -3.0 and not craft.is_on_floor()
	var edge := Vector2(craft.global_position.x - craft.world.island.centre.x, craft.global_position.z - craft.world.island.centre.z).length()
	var lamps := [
		["PULL UP", sink, BAD],
		["CEILING", craft.global_position.y >= craft.CEILING - 12.0, MAGENTA],
		["AIRSPACE", edge > craft.world.island.AIRSPACE - 80.0, AMBER],
		["EXPRESS", Game.has_parcel and Game.parcel_clock > 0.0, GREEN],
	]
	var lx := w * 0.5 - 2.0 * 112.0 * k
	for i in lamps.size():
		var r := Rect2(Vector2(lx + i * 112.0 * k, top + 8 * k), Vector2(104, 24) * k)
		var on: bool = lamps[i][1] and (lamps[i][2] == GREEN or fmod(clock, 0.6) < 0.4)
		draw_rect(r, Color(lamps[i][2], 0.9) if on else Color(1, 1, 1, 0.04))
		draw_rect(r, Color(lamps[i][2], 0.5), false, 1.0)
		var label: String = lamps[i][0]
		if label == "EXPRESS" and lamps[i][1]:
			label = "%d:%02d" % [int(Game.parcel_clock) / 60, int(Game.parcel_clock) % 60]
		_text(MONO, r.position + Vector2(0, 17) * k, label, 12, DASH if on else Color(lamps[i][2], 0.55), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

	_text(MONO, Vector2(0.0, top - 16 * k), status[0], 16, status[1], HORIZONTAL_ALIGNMENT_CENTER, w)
	# Name plate and craft type at the corners of the panel.
	_text(HEAD, Vector2(w * 0.045, h - 96 * k), str(craft.title), 20, Color(MAGENTA, 0.9))
	_text(MONO, Vector2(w * 0.045, h - 76 * k), "FLIGHT DECK", 11, MUTE)


## A round gauge: a 270 degree arc with ticks, a needle and the number in the middle.
func _dial(c: Vector2, r: float, value: float, top: float, step: float, unit: String, label: String, colour: Color) -> void:
	var from := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	draw_circle(c, r + 10.0 * k, DASH2)
	draw_arc(c, r + 10.0 * k, 0.0, TAU, 48, LINE, 2.0)
	draw_arc(c, r, from, from + sweep, 48, Color(colour, 0.25), 6.0 * k)
	var share := clampf(value / top, 0.0, 1.0)
	if share > 0.005:
		draw_arc(c, r, from, from + sweep * share, 48, colour, 6.0 * k)
	var mark := 0.0
	while mark <= top + 0.1:
		var a := from + sweep * mark / top
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * (r - 14.0 * k), c + dir * (r - 4.0 * k), Color(colour, 0.8), 2.0)
		if int(mark) % int(step * 2.0) == 0:
			_text(MONO, c + dir * (r - 30.0 * k) + Vector2(-20, 5) * k, str(int(mark)), 11, MUTE, HORIZONTAL_ALIGNMENT_CENTER, 40.0 * k)
		mark += step
	var na := from + sweep * share
	var nd := Vector2(cos(na), sin(na))
	draw_line(c - nd * 10.0 * k, c + nd * (r - 8.0 * k), AMBER, 3.0)
	draw_circle(c, 7.0 * k, AMBER)
	_text(HEAD, c + Vector2(-60, 46) * k, str(int(value)), 28, colour, HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k)
	_text(MONO, c + Vector2(-60, 62) * k, unit, 11, MUTE, HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k)
	_text(MONO, c + Vector2(-60, -r - 16.0 * k), label, 11, Color(colour, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k)


## A segmented bar with a label and a value.
func _meter(pos: Vector2, label: String, value: float, text: String, colour: Color) -> void:
	_text(MONO, pos, label, 11, MUTE)
	_text(MONO, pos + Vector2(0, 0), text, 11, colour, HORIZONTAL_ALIGNMENT_RIGHT, 126.0 * k)
	var lit := int(round(value * 12.0))
	for i in 12:
		draw_rect(Rect2(pos + Vector2(i * 10.6, 7) * k, Vector2(8.6, 12) * k), colour if i < lit else Color(1, 1, 1, 0.07))


## Climb and sink: a centre-zero column.
func _climb_gauge(pos: Vector2) -> void:
	var tall := 108.0 * k
	_text(MONO, pos + Vector2(-8, -8) * k, "CLIMB", 11, MUTE)
	draw_rect(Rect2(pos, Vector2(16 * k, tall)), Color(1, 1, 1, 0.05))
	draw_rect(Rect2(pos, Vector2(16 * k, tall)), LINE, false, 1.0)
	var mid := pos.y + tall / 2.0
	var share := clampf(craft.vy / craft.climb, -1.0, 1.0)
	var bar := share * tall / 2.0
	draw_rect(Rect2(Vector2(pos.x + 2 * k, mid - maxf(bar, 0.0)), Vector2(12 * k, absf(bar))), GREEN if share >= 0.0 else BAD)
	draw_line(Vector2(pos.x - 4 * k, mid), Vector2(pos.x + 20 * k, mid), MUTE, 1.5)
	_text(MONO, Vector2(pos.x - 14 * k, pos.y + tall + 16 * k), "%+d" % int(craft.vy), 12, GREEN if share >= 0.0 else BAD, HORIZONTAL_ALIGNMENT_CENTER, 44.0 * k)


## The scope: the craft at the centre, nose up; rings every 100 m; the delivery
## target, home and the Spire as blips, pinned to the rim when out of range.
func _radar(c: Vector2, r: float) -> void:
	draw_circle(c, r + 8.0 * k, DASH2)
	draw_arc(c, r + 8.0 * k, 0.0, TAU, 48, LINE, 2.0)
	draw_circle(c, r, Color(0.0, 0.10, 0.09))
	for ring in [0.3125, 0.625, 0.9375]:
		draw_arc(c, r * ring, 0.0, TAU, 40, Color(GREEN, 0.22), 1.0)
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(GREEN, 0.15), 1.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(GREEN, 0.15), 1.0)
	# Sweep.
	var sa := clock * 2.2
	for i in 10:
		var a := sa - float(i) * 0.05
		draw_line(c, c + Vector2(cos(a), sin(a)) * r, Color(GREEN, 0.30 - 0.03 * float(i)), 2.0)
	# North marker rides the rim.
	var north := deg_to_rad(-90.0 - float(craft.heading()))
	_text(MONO, c + Vector2(cos(north), sin(north)) * (r - 10.0 * k) + Vector2(-10, 5) * k, "N", 12, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 20.0 * k)
	# Own craft.
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8) * k, c + Vector2(6, 6) * k, c + Vector2(-6, 6) * k]), CYAN)

	var world = craft.world
	var blips: Array = [[world.APT + Vector3(12.5, 0, 0), CYAN, "HOME"], [Vector3(126, 0, 126), MAGENTA, "SPIRE"]]
	if world.target_drop != null and Game.has_parcel:
		blips.append([world.target_drop.global_position, AMBER, "DROP"])
	for b in blips:
		var p: Vector3 = b[0]
		var dist := Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()
		var a := deg_to_rad(_bearing_to(p) - 90.0)
		var at := c + Vector2(cos(a), sin(a)) * minf(dist / RADAR_RANGE, 1.0) * (r - 6.0 * k)
		var tone: Color = b[1]
		if b[2] == "DROP":
			var s := (5.0 + 2.0 * sin(clock * 6.0)) * k
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)]), tone)
		else:
			draw_rect(Rect2(at - Vector2(3, 3) * k, Vector2(6, 6) * k), tone)
		_text(MONO, at + Vector2(7, 4) * k, b[2], 10, Color(tone, 0.85))
	_text(MONO, c + Vector2(r * 0.55, r + 4.0 * k), "%d M" % int(RADAR_RANGE), 10, MUTE)
