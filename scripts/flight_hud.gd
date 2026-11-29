extends Control
## Flight display, drawn over the game while piloting a hover vehicle.
## Outside view: heading tape, speed and altitude boxes, a status line, in the
## cyberdeck palette and fonts from computer.gd (sizes are for a 960-pixel-tall
## window and scale with it).
## Cockpit view: hands over to cockpit.gd, a pixel-art cockpit drawn in its own
## 320 x 240 viewport so it matches the 3D view's fat pixels.

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const Cockpit := preload("res://scripts/cockpit.gd")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const GREEN := Color("4dffb0")
const MAGENTA := Color("ff3d9a")
const PANEL := Color(0.02, 0.03, 0.06, 0.55)
const TICK := 30.0          # pixels per 10 degrees on the heading tape

var craft = null
var clearance := 999.0      # metres of air under the craft (radar altitude)
var k := 1.0                # scale: 1 at 960 pixels tall
var clock := 0.0
var pit_view: SubViewportContainer   # the low-resolution layer the cockpit is drawn in
var pit: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	pit_view = SubViewportContainer.new()
	pit_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pit_view.stretch = true
	pit_view.stretch_shrink = 4
	pit_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pit_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pit_view.visible = false
	add_child(pit_view)
	var view := SubViewport.new()
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	pit_view.add_child(view)
	pit = Cockpit.new()
	view.add_child(pit)


func show_for(aircraft) -> void:
	craft = aircraft
	visible = aircraft != null
	pit.craft = aircraft
	pit_view.visible = aircraft != null and aircraft.in_cockpit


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
	pit.clearance = clearance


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
		return ["LANDED   [%s] GET OUT" % Game.prompt_key("interact").to_upper(), GREEN]
	if craft.global_position.y >= craft.CEILING - 1.0:
		return ["CEILING", MAGENTA]
	if craft.is_on_floor():
		return ["WHEELS DOWN   [%s] LIFT OFF" % Game.prompt_key("jump").to_upper(), CYAN]
	if absf(craft.speed) < 3.0:
		return ["HOVER", AMBER]
	return ["FLIGHT", CYAN]


func _draw() -> void:
	if craft == null:
		return
	k = size.y / 960.0
	var cx := size.x / 2.0
	var cy := size.y / 2.0
	if craft.in_cockpit:
		return   # cockpit.gd draws everything in this view
	_heading_tape(cx)
	var status := _status()
	if true:
		_readout(Vector2(cx - 400.0, cy - 32.0), "SPD", str(craft.kmh()), "KM/H", CYAN)
		_readout(Vector2(cx + 250.0, cy - 32.0), "ALT", str(craft.altitude()), "M", GREEN)
		if absf(craft.vy) > 0.6:  # climb or sink arrow
			var d := -1.0 if craft.vy > 0.0 else 1.0
			var a := Vector2(cx + 420.0, cy)
			draw_colored_polygon(PackedVector2Array([a + Vector2(-9, -d * 8), a + Vector2(9, -d * 8), a + Vector2(0, d * 10)]), GREEN)
		_text(MONO, Vector2(0.0, size.y - 120.0), status[0], 18, status[1], HORIZONTAL_ALIGNMENT_CENTER, size.x)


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
