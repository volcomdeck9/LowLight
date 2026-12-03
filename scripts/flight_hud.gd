extends Control
## Flight display, drawn over the game while piloting an aircraft.
## Outside view (3 Dec 2026, the clean redo): drawn at window resolution in the computer's "Exosuit Command Deck"
## style (computer.gd: dark chamfered panels, corner brackets, skewed segment meters, Chakra Petch and IBM Plex Mono).
## Sizes are for a 960-pixel-tall canvas and scale with its height (`k`); the middle pieces hang off the centre and
## the corner panels off the edges, so a wider canvas (16:9, the Steam Deck) only spreads them apart.
##   top:          heading tape with the nav bug (parcel drop or the phone's waypoint), heading box under it
##   middle:       speed block (km/h, mode, thrust or boost) left of centre, altitude block (V/S, ground) right
##   bottom left:  hull, shield, gun heat, boost, missiles and flares
##   bottom centre: what the craft is doing and the control that changes it (Game.prompt_key)
##   in the view:  gun cross, nav marker or edge arrow, target box, lock diamond, lead pipper, other machines
## Cockpit view: hands over to cockpit.gd's glass layer (4:3 and centred).

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const Cockpit := preload("res://scripts/cockpit.gd")
# computer.gd's palette
const PANEL := Color(0.043, 0.063, 0.125, 0.78)
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const MAGENTA := Color("ff3d9a")
const GREEN := Color("4dffb0")
const RED := Color("ef6b5c")
const INK := Color("04050b")
const AIM_AHEAD := 400.0    # m ahead of the nose the gun cross sits
const BLINK := 0.4          # s per warning blink cycle (2.5 a second)
const DEG_PX := 4.4         # tape pixels a degree (at 960 tall)
const SINK_WARN := 14.0     # m of air under a sinking craft that lights the ground warning

var craft = null
var clearance := 999.0      # metres of air under the craft (radar altitude)
var k := 1.0                # scale: 1 at 960 pixels tall
var clock := 0.0
var pit: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# 4:3 and centred over the 3D view (so it keeps its shape on a wider canvas: the Steam Deck), full resolution.
	pit = Cockpit.new()
	pit.anchor_left = 0.5
	pit.anchor_right = 0.5
	pit.anchor_bottom = 1.0
	pit.offset_left = -640.0
	pit.offset_right = 640.0
	pit.visible = false
	add_child(pit)


func show_for(aircraft) -> void:
	craft = aircraft
	visible = aircraft != null
	pit.craft = aircraft
	pit.visible = aircraft != null and aircraft.in_cockpit


func _process(delta: float) -> void:
	if visible:
		clock += delta
		Cockpit.nav = _nav()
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
	Cockpit.clearance_now = clearance


## Where the craft is being sent: the parcel's drop while one is carried, else the phone's map waypoint.
## {"pos": Vector3, "name": String} or empty. Shared with the cockpit (cockpit.gd `nav`).
func _nav() -> Dictionary:
	var world = craft.world
	if world != null and world.target_drop != null and Game.has_parcel:
		return {"pos": world.target_drop.global_position, "name": "DROP"}
	var phone = get_parent().get("phone")
	if phone != null and phone.has_waypoint:
		return {"pos": phone.waypoint, "name": str(phone.waypoint_name)}
	return {}


# --- drawing kit (pixels; sizes given at 960 tall go through k) ------------------------------

func _t(font: Font, pos: Vector2, text: String, size: float, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, maxi(8, int(round(size * k))), colour)


func _tw(font: Font, text: String, size: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(round(size * k)))).x


func _chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut)])


## A dark chamfered panel with a thin border.
func _module(r: Rect2, border := LINE2, fill := PANEL) -> void:
	var pts := _chamfer(r, 10.0 * k)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, border, maxf(1.0, 1.2 * k), true)


## Corner brackets (top left and bottom right), the computer's look.
func _brackets(r: Rect2, colour: Color) -> void:
	var leg := 14.0 * k
	var w := maxf(1.5, 2.2 * k)
	var o := r.grow(4.0 * k)
	draw_polyline(PackedVector2Array([o.position + Vector2(0, leg), o.position, o.position + Vector2(leg, 0)]), colour, w)
	draw_polyline(PackedVector2Array([o.end - Vector2(0, leg), o.end, o.end - Vector2(leg, 0)]), colour, w)


## A row of skewed segments, `value` 0..1, `width` pixels across at 960.
func _meter(pos: Vector2, width: float, value: float, colour: Color, segments := 14) -> void:
	var step := width * k / float(segments)
	var h := 9.0 * k
	var lit := int(round(clampf(value, 0.0, 1.0) * float(segments)))
	for i in segments:
		var x := pos.x + step * float(i)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + h * 0.3, pos.y), Vector2(x + step - 1.5 * k + h * 0.3, pos.y),
			Vector2(x + step - 1.5 * k, pos.y + h), Vector2(x, pos.y + h)]),
			colour if i < lit else LINE)


## A filled tag with a slanted right edge; returns its width.
func _tag(pos: Vector2, text: String, fill: Color, size := 13.0) -> float:
	var w := _tw(MONO, text, size) + 16.0 * k
	var h := (size + 8.0) * k
	draw_colored_polygon(PackedVector2Array([pos, pos + Vector2(w, 0), pos + Vector2(w - 6.0 * k, h), pos + Vector2(0, h)]), fill)
	_t(MONO, pos + Vector2(7.0 * k, h - 5.5 * k), text, size, INK)
	return w


func _diamond(p: Vector2, r: float, colour: Color, width := 2.0, filled := false) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if filled:
		draw_colored_polygon(pts, colour)
	pts.append(pts[0])
	draw_polyline(pts, colour, width * k, true)


# --- the display -------------------------------------------------------------------------------

func _status() -> Array:
	if craft.jet.mode == "down":
		return ["SYSTEMS DOWN", "", RED, ""]
	if craft.can_exit():
		return ["LANDED", "GET OUT", GREEN, Game.prompt_key("interact")]
	if craft.global_position.y >= craft.CEILING - 1.0:
		return ["CEILING", "", MAGENTA, ""]
	if craft.is_on_floor():
		return ["WHEELS DOWN", "LIFT OFF", CYAN, Game.prompt_key("hover_up")]
	if craft.jet.mode == "jet":
		return ["JET", "HOVER MODE", GREEN, Game.prompt_key("fly_mode")]
	if absf(craft.speed) < 3.0:
		return ["HOVER", "JET MODE", AMBER, Game.prompt_key("fly_mode")]
	return ["HOVER", "JET MODE", CYAN, Game.prompt_key("fly_mode")]


func _draw() -> void:
	if craft == null:
		return
	k = size.y / 960.0
	if craft.in_cockpit:
		return   # cockpit.gd draws everything in this view
	var cx := size.x / 2.0
	var cy := size.y / 2.0
	_heading_tape(cx)
	var status := _status()
	_speed_block(Vector2(cx - 470.0 * k, cy + 70.0 * k), status)
	_alt_block(Vector2(cx + 300.0 * k, cy + 70.0 * k))
	_status_line(cx, status)
	_nav_marker()
	_combat(cx)


## Left of centre: speed in km/h, the mode tag over it, and under it thrust (HOVER) or the boost tank (JET).
func _speed_block(at: Vector2, status: Array) -> void:
	var r := Rect2(at, Vector2(170, 92) * k)
	_module(r)
	var jet: bool = craft.jet.mode == "jet"
	_tag(r.position + Vector2(0, -26.0 * k), status[0], status[2], 13.0)
	_t(MONO, r.position + Vector2(14, 22) * k, "SPD", 12, MUTE)
	_t(MONO, r.position + Vector2(14 * k, 22 * k), "KM/H", 12, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 28 * k)
	_t(HEAD, r.position + Vector2(14, 60) * k, str(craft.kmh()), 36, FG)
	if jet:
		var tone: Color = MAGENTA if craft.jet.boost_lock else (AMBER if craft.jet.boosting else CYAN)
		_t(MONO, r.position + Vector2(14, 81) * k, "BST", 11, MUTE)
		_meter(r.position + Vector2(48, 73) * k, 108, craft.jet.fuel, tone, 12)
	else:
		_t(MONO, r.position + Vector2(14, 81) * k, "THR", 11, MUTE)
		_meter(r.position + Vector2(48, 73) * k, 108, clampf(absf(craft.speed) / maxf(craft.max_speed, 1.0), 0.0, 1.0), CYAN, 12)


## Right of centre: altitude, climb or sink, and the air under the craft (red while sinking close to it).
func _alt_block(at: Vector2) -> void:
	var r := Rect2(at, Vector2(170, 92) * k)
	_module(r)
	_t(MONO, r.position + Vector2(14, 22) * k, "ALT", 12, MUTE)
	_t(MONO, r.position + Vector2(14 * k, 22 * k), "M", 12, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 28 * k)
	_t(HEAD, r.position + Vector2(14, 60) * k, str(craft.altitude()), 36, FG)
	var vs: float = craft.vy if craft.jet.mode != "jet" else craft.velocity.y
	if absf(vs) > 0.6:   # climb or sink arrow
		var d := -1.0 if vs > 0.0 else 1.0
		var a := r.position + Vector2(r.size.x - 22.0 * k, 48.0 * k)
		draw_colored_polygon(PackedVector2Array([a + Vector2(-7, -d * 6) * k, a + Vector2(7, -d * 6) * k, a + Vector2(0, d * 8) * k]), GREEN if vs > 0.0 else AMBER)
	var low: bool = clearance < SINK_WARN and vs < -3.0 and not craft.is_on_floor()
	var gnd := "---" if clearance > 400.0 else str(int(clearance))
	_t(MONO, r.position + Vector2(14, 81) * k, "GND %s" % gnd, 12, RED if low else MUTE)
	_t(MONO, r.position + Vector2(14 * k, 81 * k), "%+d M/S" % int(round(vs)), 12, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 28 * k)
	if low and fmod(clock, BLINK) < BLINK * 0.6:
		_brackets(r, RED)


## Bottom centre: the hint for the control that matters now.
func _status_line(cx: float, status: Array) -> void:
	if status[1] == "":
		if status[0] in ["SYSTEMS DOWN", "CEILING"]:
			var w := _tw(HEAD, status[0], 22) + 40.0 * k
			var r := Rect2(cx - w / 2.0, size.y - 150.0 * k, w, 40.0 * k)
			_module(r, status[2])
			_t(HEAD, Vector2(r.position.x, r.end.y - 12.0 * k), status[0], 22, status[2], HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	# A keycap with the control, then what it does.
	var key: String = str(status[3]).to_upper()
	var kw := _tw(MONO, key, 15) + 16.0 * k
	var w2 := kw + _tw(MONO, status[1], 15) + 40.0 * k
	var r2 := Rect2(cx - w2 / 2.0, size.y - 142.0 * k, w2, 32.0 * k)
	_module(r2, LINE2)
	var cap := Rect2(r2.position + Vector2(10, 6) * k, Vector2(kw, 20.0 * k))
	draw_rect(cap, CYAN)
	_t(MONO, Vector2(cap.position.x, cap.end.y - 5.0 * k), key, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x)
	_t(MONO, Vector2(cap.end.x + 10.0 * k, r2.end.y - 10.0 * k), status[1], 15, FG)


## Top: the heading tape. Ticks every 5 degrees, labels every 30, the nav bug in amber (held at the end when off it).
func _heading_tape(cx: float) -> void:
	var tape := Rect2(cx - 260.0 * k, 22.0 * k, 520.0 * k, 40.0 * k)
	_module(tape)
	var hdg: int = craft.heading()
	var px := DEG_PX * k
	var reach := int(tape.size.x / 2.0 / px)
	var first := int(floor(float(hdg - reach) / 5.0)) * 5
	var mark := first
	while mark <= hdg + reach:
		var x := cx + float(mark - hdg) * px
		if x > tape.position.x + 12.0 * k and x < tape.end.x - 12.0 * k:
			var deg := posmod(mark, 360)
			var major := deg % 30 == 0
			draw_line(Vector2(x, tape.end.y - 2.0 * k), Vector2(x, tape.end.y - (12.0 if major else 6.0) * k),
				Color(CYAN, 0.9 if major else 0.6), maxf(1.0, 1.5 * k))
			if major:
				var label := "%02d" % (deg / 10)
				match deg:
					0: label = "N"
					90: label = "E"
					180: label = "S"
					270: label = "W"
				_t(MONO, Vector2(x - 20.0 * k, tape.position.y + 19.0 * k), label, 13,
					AMBER if deg % 90 == 0 else FG, HORIZONTAL_ALIGNMENT_CENTER, 40.0 * k)
		mark += 5
	var nav: Dictionary = Cockpit.nav
	if not nav.is_empty():
		var rel := _bearing_to(nav["pos"])
		var x := clampf(cx + rel * px, tape.position.x + 10.0 * k, tape.end.x - 10.0 * k)
		_diamond(Vector2(x, tape.end.y - 2.0 * k), 6.0 * k, AMBER, 1.5, absf(rel * px) < tape.size.x / 2.0)
	# Heading box under the middle.
	var box := Rect2(cx - 34.0 * k, tape.end.y + 6.0 * k, 68.0 * k, 28.0 * k)
	draw_colored_polygon(PackedVector2Array([Vector2(cx, tape.end.y - 1.0 * k), Vector2(cx + 7 * k, box.position.y), Vector2(cx - 7 * k, box.position.y)]), AMBER)
	_module(box, AMBER)
	_t(HEAD, Vector2(box.position.x, box.end.y - 7.0 * k), "%03d" % hdg, 18, AMBER, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


## Degrees from the nose to a point: negative is to the left.
func _bearing_to(p: Vector3) -> float:
	var bearing := rad_to_deg(atan2(p.x - craft.global_position.x, -(p.z - craft.global_position.z)))
	return wrapf(bearing - float(craft.heading()), -180.0, 180.0)


## Where a world point lands on this layer, or null behind the camera.
func _screen(p: Vector3) -> Variant:
	var eye: Camera3D = craft.cam
	if eye.is_position_behind(p):
		return null
	var at := eye.unproject_position(p)
	return at * (size / eye.get_viewport().get_visible_rect().size)


## The nav point in the view: a diamond with its name and distance, or an arrow on the edge pointing the way to turn.
func _nav_marker() -> void:
	var nav: Dictionary = Cockpit.nav
	if nav.is_empty():
		return
	var p: Vector3 = nav["pos"]
	var flat := Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()
	var label := "%s  %s" % [nav["name"], _dist(flat)]
	var at: Variant = _screen(p + Vector3(0, 2, 0))
	if at != null and Rect2(Vector2.ZERO, size).grow(-80.0 * k).has_point(at):
		var q: Vector2 = at
		_diamond(q, 10.0 * k, AMBER, 2.0)
		_diamond(q, 3.0 * k, AMBER, 1.0, true)
		_t(MONO, q + Vector2(-120, 30) * k, label, 13, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 240.0 * k)
		return
	_edge_arrow(p, AMBER, label)


func _dist(m: float) -> String:
	return "%.1fKM" % (m / 1000.0) if m >= 1000.0 else "%dM" % int(m)


# --- combat symbology ----------------------------------------------------------------------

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
	if cross != null:   # gun cross: a ring with four ticks
		var c: Vector2 = cross
		var w := maxf(1.5, 2.0 * k)
		draw_arc(c, 13 * k, 0, TAU, 32, Color(GREEN, 0.9), w, true)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
			draw_line(c + d * 17 * k, c + d * 27 * k, Color(GREEN, 0.9), w, true)
		draw_circle(c, 1.8 * k, GREEN)
	for b in fight.bogeys:
		if b != fight.target:
			var at: Variant = _screen(b.global_position)
			if at != null:
				var p: Vector2 = at
				draw_polyline(PackedVector2Array([p + Vector2(-8, 7) * k, p + Vector2(0, -8) * k, p + Vector2(8, 7) * k, p + Vector2(-8, 7) * k]), Color(RED, 0.85), maxf(1.5, 2.0 * k), true)
	_target(fight)
	var warn: Vector2 = fight.warnings()
	var blink := fmod(clock, BLINK) < BLINK * 0.6
	var y := 112.0 * k
	if warn.x > 0:
		var r := Rect2(cx - 110.0 * k, y, 220.0 * k, 40.0 * k)
		_module(r, RED, Color(0.25, 0.03, 0.04, 0.8) if blink else PANEL)
		_t(HEAD, Vector2(r.position.x, r.end.y - 11.0 * k), "MISSILE", 24, RED if blink else Color(RED, 0.6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_t(MONO, Vector2(r.position.x, r.end.y + 18.0 * k), "%s  FLARES" % Game.prompt_key("flares").to_upper(), 12, FG, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	elif warn.y > 0.5:
		var r2 := Rect2(cx - 90.0 * k, y, 180.0 * k, 34.0 * k)
		_module(r2, AMBER)
		_t(HEAD, Vector2(r2.position.x, r2.end.y - 10.0 * k), "LOCKED ON", 18, AMBER, HORIZONTAL_ALIGNMENT_CENTER, r2.size.x)
	if fight.splash_clock > 0.0:
		_t(HEAD, Vector2(0.0, 300.0 * k), fight.splash, 26, GREEN, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## The selected target: corner brackets with range, kind and health, the lock diamond, the lead pipper,
## or an arrow at the edge of the screen pointing the way to turn.
func _target(fight) -> void:
	var t = fight.target
	if t == null or not is_instance_valid(t):
		return
	var dist: float = t.global_position.distance_to(craft.global_position)
	var at: Variant = _screen(t.global_position)
	var inside := at != null and Rect2(Vector2.ZERO, size).grow(-40 * k).has_point(at)
	var tone: Color = MAGENTA if fight.locked else RED
	if not inside:
		_edge_arrow(t.global_position, tone, "%s  %s" % [str(t.spec["label"]), _dist(dist)])
		return
	var p: Vector2 = at
	var half := clampf(900.0 / maxf(dist, 1.0), 16.0, 60.0) * k
	var leg := half * 0.5
	var w := maxf(1.5, 2.4 * k)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := p + Vector2(sx, sy) * half
			draw_polyline(PackedVector2Array([corner - Vector2(sx * leg, 0), corner, corner - Vector2(0, sy * leg)]), tone, w, true)
	_t(MONO, p + Vector2(half + 8 * k, -half + 12 * k), _dist(dist), 14, tone)
	_t(MONO, p + Vector2(half + 8 * k, -half + 28 * k), str(t.spec["label"]), 12, Color(FG, 0.85))
	var bar := Rect2(p + Vector2(-half, half + 7 * k), Vector2(half * 2.0, 4 * k))
	draw_rect(bar, Color(LINE, 0.9))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(t.hp / float(t.spec["hp"]), 0.0, 1.0), bar.size.y)), tone)
	# Lock: a diamond closing in on the box as the lock builds, solid once locked.
	if fight.lock > 0.0:
		var lock_time: float = fight.weapons.WEAPONS["missile"]["lock_time"]
		var share: float = clampf(fight.lock / lock_time, 0.0, 1.0)
		var r := lerpf(half * 2.6, half * 1.3, share)
		_diamond(p, r, tone, 3.0 if fight.locked else 1.5)
		if fight.locked:
			_tag(p + Vector2(-24 * k, -r - 30 * k), "LOCK", MAGENTA, 13.0)
	var lead: Vector3 = fight.lead_point()
	var pip: Variant = _screen(lead) if lead != Vector3.INF and dist < 900.0 else null
	if pip != null:
		var q: Vector2 = pip
		draw_arc(q, 8 * k, 0, TAU, 24, GREEN, maxf(1.5, 2.0 * k), true)
		draw_circle(q, 2.0 * k, GREEN)


## An arrow just inside the screen's edge pointing at a world point behind or beside the view, with a label.
func _edge_arrow(p: Vector3, tone: Color, label: String) -> void:
	var eye: Camera3D = craft.cam
	var local: Vector3 = eye.global_transform.basis.inverse() * (p - eye.global_position)
	var dir := Vector2(local.x, -local.y)
	if dir.length() < 0.001:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var centre := size / 2.0
	var reach := Vector2(minf(size.x / 2.0 - 90.0 * k, 520.0 * k), size.y / 2.0 - 200.0 * k)   # clear of the panels below
	var t := minf(reach.x / maxf(absf(dir.x), 0.001), reach.y / maxf(absf(dir.y), 0.001))
	var tip := centre + dir * t
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip + dir * 16 * k, tip - dir * 4 * k + side * 12 * k, tip - dir * 4 * k - side * 12 * k]), tone)
	_t(MONO, tip - dir * 30 * k + Vector2(-110, 5) * k, label, 13, tone, HORIZONTAL_ALIGNMENT_CENTER, 220 * k)


## Bottom left: hull and shield, gun heat, missiles and flares.
func _arms_panel(a) -> void:
	var r := Rect2(Vector2(24 * k, size.y - 262 * k), Vector2(250 * k, 128 * k))
	_module(r)
	var m = a.mount
	var x := r.position.x + 14 * k
	var y := r.position.y + 14 * k
	_row(Vector2(x, y), "HULL", a.hull / a.hull_max, RED if a.hull < a.hull_max * 0.3 else GREEN)
	_row(Vector2(x, y + 22 * k), "SHLD", a.shield / maxf(a.shield_max, 1.0), CYAN)
	_row(Vector2(x, y + 44 * k), "HOT" if m.jammed else "GUN", m.heat, RED if m.jammed else AMBER)
	var missiles := int(m.ammo.get("missile", 0))
	var flares := int(m.ammo.get("flare", 0))
	_t(MONO, Vector2(x, y + 86 * k), "MSL", 12, MUTE)
	_t(HEAD, Vector2(x + 40 * k, y + 88 * k), str(missiles), 20, AMBER if missiles > 0 else RED)
	_t(MONO, Vector2(x + 110 * k, y + 86 * k), "FLR", 12, MUTE)
	_t(HEAD, Vector2(x + 150 * k, y + 88 * k), str(flares), 20, AMBER if flares > 0 else RED)
	if a.flash > 0.0:
		_brackets(r, RED)


func _row(pos: Vector2, label: String, value: float, colour: Color) -> void:
	_t(MONO, pos + Vector2(0, 10 * k), label, 12, MUTE)
	_meter(pos + Vector2(48 * k, 1 * k), 170, value, colour, 14)
