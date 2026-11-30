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
const RED := Color("ff4b3a")
const PANEL := Color(0.02, 0.03, 0.06, 0.55)
const AIM_AHEAD := 400.0    # m ahead of the nose the gun cross sits
const BLINK := 0.4          # s per warning blink cycle (2.5 a second)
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
	# 4:3 and centred, so the 320x240 cockpit art keeps its shape on a wider canvas (the Steam Deck).
	pit_view.anchor_left = 0.5
	pit_view.anchor_right = 0.5
	pit_view.anchor_bottom = 1.0
	pit_view.offset_left = -640.0
	pit_view.offset_right = 640.0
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
	if craft.jet.mode == "down":
		return ["SYSTEMS DOWN", RED]
	if craft.can_exit():
		return ["LANDED   [%s] GET OUT" % Game.prompt_key("interact").to_upper(), GREEN]
	if craft.global_position.y >= craft.CEILING - 1.0:
		return ["CEILING", MAGENTA]
	if craft.is_on_floor():
		return ["WHEELS DOWN   [%s] LIFT OFF" % Game.prompt_key("hover_up").to_upper(), CYAN]
	if craft.jet.mode == "jet":
		return ["JET   [%s] HOVER" % Game.prompt_key("fly_mode").to_upper(), GREEN]
	if absf(craft.speed) < 3.0:
		return ["HOVER   [%s] JET" % Game.prompt_key("fly_mode").to_upper(), AMBER]
	return ["HOVER FLIGHT   [%s] JET" % Game.prompt_key("fly_mode").to_upper(), CYAN]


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
	_combat(cx)


# --- combat symbology ----------------------------------------------------------------------

## Where a world point lands on this layer, or null behind the camera.
func _screen(p: Vector3) -> Variant:
	var eye: Camera3D = craft.cam
	if eye.is_position_behind(p):
		return null
	var at := eye.unproject_position(p)
	return at * (size / eye.get_viewport().get_visible_rect().size)


func _combat(cx: float) -> void:
	var fight = craft.world.combat
	if fight == null:
		return
	var a = fight.airframe(craft)
	var airborne: bool = not craft.is_on_floor()
	if a.flash > 0.0:   # hit: the frame's edges go red for a moment (edges only, never the whole screen)
		var edge := Color(RED, a.flash / fight.HIT_FLASH * 0.5)
		for r in [Rect2(0, 0, size.x, 10 * k), Rect2(0, size.y - 10 * k, size.x, 10 * k), Rect2(0, 0, 10 * k, size.y), Rect2(size.x - 10 * k, 0, 10 * k, size.y)]:
			draw_rect(r, edge)
	_arms_panel(a)
	if not airborne:
		return
	var nose: Vector3 = fight.player_nose()
	var cross: Variant = _screen(craft.global_position + nose * AIM_AHEAD)
	if cross != null:
		var c: Vector2 = cross
		draw_arc(c, 14 * k, 0, TAU, 20, Color(GREEN, 0.9), 2.0)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(c + d * 18 * k, c + d * 28 * k, Color(GREEN, 0.9), 2.0)
	for b in fight.bogeys:
		if b != fight.target:
			var at: Variant = _screen(b.global_position)
			if at != null:
				var p: Vector2 = at
				draw_polyline(PackedVector2Array([p + Vector2(-7, 6) * k, p + Vector2(0, -7) * k, p + Vector2(7, 6) * k, p + Vector2(-7, 6) * k]), Color(AMBER, 0.8), 2.0)
	_target(fight, cx)
	var warn: Vector2 = fight.warnings()
	var blink := fmod(clock, BLINK) < BLINK * 0.6
	if warn.x > 0 and blink:
		_text(HEAD, Vector2(0.0, 132.0 * k), "MISSILE", 30, RED, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	elif warn.x == 0 and warn.y > 0.5:
		_text(HEAD, Vector2(0.0, 132.0 * k), "LOCKED ON", 24, AMBER, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if fight.splash_clock > 0.0:
		_text(HEAD, Vector2(0.0, 300.0 * k), fight.splash, 30, GREEN, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## The selected target: a box with range, kind and health, the lock diamond, the lead pipper,
## or an arrow at the edge of the screen pointing the way to turn.
func _target(fight, cx: float) -> void:
	var t = fight.target
	if t == null or not is_instance_valid(t):
		return
	var dist: float = t.global_position.distance_to(craft.global_position)
	var at: Variant = _screen(t.global_position)
	var inside := at != null and Rect2(Vector2.ZERO, size).grow(-30 * k).has_point(at)
	if not inside:
		_edge_arrow(t.global_position, cx)
		return
	var p: Vector2 = at
	var half := clampf(900.0 / maxf(dist, 1.0), 14.0, 60.0) * k
	var tone: Color = MAGENTA if fight.locked else AMBER
	var leg := half * 0.5
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := p + Vector2(sx, sy) * half
			draw_line(corner, corner - Vector2(sx * leg, 0), tone, 2.5)
			draw_line(corner, corner - Vector2(0, sy * leg), tone, 2.5)
	_text(MONO, p + Vector2(half + 6 * k, -half + 12 * k), "%dM" % int(dist), 14, tone)
	_text(MONO, p + Vector2(half + 6 * k, -half + 28 * k), str(t.spec["label"]), 12, Color(tone, 0.8))
	var bar := Rect2(p + Vector2(-half, half + 6 * k), Vector2(half * 2.0, 5 * k))
	draw_rect(bar, PANEL)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(t.hp / float(t.spec["hp"]), 0.0, 1.0), bar.size.y)), tone)
	# Lock: a diamond closing in on the box as the lock builds, solid once locked.
	if fight.lock > 0.0:
		var lock_time: float = fight.weapons.WEAPONS["missile"]["lock_time"]
		var share: float = clampf(fight.lock / lock_time, 0.0, 1.0)
		var r := lerpf(half * 2.6, half * 1.25, share)
		var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])
		draw_polyline(pts, tone, 3.0 if fight.locked else 1.5)
		if fight.locked:
			_text(HEAD, p + Vector2(-40 * k, -r - 8 * k), "LOCK", 18, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, 80 * k)
	var lead: Vector3 = fight.lead_point()
	var pip: Variant = _screen(lead) if lead != Vector3.INF and dist < 900.0 else null
	if pip != null:
		var q: Vector2 = pip
		draw_arc(q, 7 * k, 0, TAU, 12, GREEN, 2.0)
		draw_rect(Rect2(q - Vector2(1.5, 1.5) * k, Vector2(3, 3) * k), GREEN)


func _edge_arrow(p: Vector3, cx: float) -> void:
	var eye: Camera3D = craft.cam
	var local: Vector3 = eye.global_transform.basis.inverse() * (p - eye.global_position)
	var dir := Vector2(local.x, -local.y)
	if dir.length() < 0.001:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var centre := Vector2(cx, size.y / 2.0)
	var tip := centre + Vector2(dir.x * (size.x / 2.0 - 60 * k), dir.y * (size.y / 2.0 - 60 * k))
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip + dir * 18 * k, tip + side * 12 * k, tip - side * 12 * k]), AMBER)
	var dist: float = p.distance_to(craft.global_position)
	_text(MONO, tip - dir * 28 * k + Vector2(-40, 5) * k, "%dM" % int(dist), 14, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 80 * k)


## Bottom-left: hull and shield, gun heat, missiles, flares, boost.
func _arms_panel(a) -> void:
	var r := Rect2(Vector2(24 * k, size.y - 250 * k), Vector2(230 * k, 120 * k))
	draw_rect(r, PANEL)
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), CYAN)
	var x := r.position.x + 14 * k
	var y := r.position.y + 22 * k
	var m = a.mount
	_meter(Vector2(x, y), "HULL", a.hull / a.hull_max, RED if a.hull < a.hull_max * 0.3 else GREEN)
	_meter(Vector2(x, y + 20 * k), "SHLD", a.shield / maxf(a.shield_max, 1.0), CYAN)
	_meter(Vector2(x, y + 40 * k), "HOT" if m.jammed else "GUN", m.heat, RED if m.jammed else AMBER)
	_meter(Vector2(x, y + 60 * k), "BST", craft.jet.fuel, MAGENTA if craft.jet.boost_lock else CYAN)
	_text(MONO, Vector2(x, y + 86 * k), "MSL %d   FLR %d" % [int(m.ammo.get("missile", 0)), int(m.ammo.get("flare", 0))], 15, AMBER)


func _meter(pos: Vector2, label: String, value: float, colour: Color) -> void:
	_text(MONO, pos + Vector2(0, 4 * k), label, 12, Color(colour, 0.8))
	var bar := Rect2(pos + Vector2(48 * k, -6 * k), Vector2(150 * k, 9 * k))
	draw_rect(bar, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(value, 0.0, 1.0), bar.size.y)), colour)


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
