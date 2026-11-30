extends Control
## The pilot's view. Since 30 Nov 2026 the cockpit itself is 3D (cockpit3d.gd: panel, consoles, canopy frame) and this
## script draws its flat parts, smooth and at full resolution, in the computer's fonts:
## - part "hud": the green head-up display on the glass, over the whole view (flight_hud.gd hosts it 4:3 and centred);
## - part "radar", "centre", "status": one screen each, drawn into a SubViewport that cockpit3d.gd puts on the panel.
## Layout is in the old 320 x 240 design space (every read-out stays where it was); a screen shows the rectangle
## `VIEWS` gives it, scaled to its viewport. Text is drawn unscaled at its real size so it stays sharp.
const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const W := 320
const H := 240
const HULL := Color(0.06, 0.07, 0.10)
const PANEL := Color(0.13, 0.14, 0.19)
const PANEL_HI := Color(0.26, 0.28, 0.35)
const PANEL_LO := Color(0.03, 0.03, 0.05)
const FACE := Color(0.05, 0.06, 0.08)
const AMBER := Color(0.96, 0.62, 0.12)
const MAGENTA := Color(1.0, 0.24, 0.60)
const CYAN := Color(0.31, 0.84, 0.91)
const RED := Color(0.94, 0.26, 0.20)
const YELLOW := Color(0.95, 0.85, 0.30)
const CRT := Color(0.02, 0.09, 0.06)
const GREEN := Color(0.35, 1.0, 0.58)
const GREEN_DIM := Color(0.12, 0.42, 0.26)
const SKY := Color(0.30, 0.62, 0.92)
const EARTH := Color(0.50, 0.30, 0.12)
const RADAR_RANGE := 320.0
const COMBAT_RANGE := 1200.0       # the scope zooms out while machines are about
const HOSTILE := Color(1.0, 0.3, 0.22)
const LINE := 0.45                 # design units: a HUD stroke (about 1.8 px at 960 tall)
const GLOW := 1.4                  # the soft halo under it

const RADAR := Vector2(62, 200)
const STATUS := Vector2(258, 200)
const BALL := Vector2(160, 199)
const GAUGES := [Vector2(124, 187), Vector2(124, 212), Vector2(196, 187), Vector2(196, 212)]

const VIEWS := {   # what each screen shows of the design space
	"radar": Rect2(23, 180, 78, 41),
	"status": Rect2(219, 180, 78, 41),
	"centre": Rect2(108, 161, 104, 78),
}

var part := "hud"
var craft = null
var clearance := 999.0
var clock := 0.0
var s := Vector2.ONE               # design units to pixels, set in _draw
var origin := Vector2.ZERO         # the design point at this control's top-left
var _boxes := {}                   # StyleBoxFlat per look, made once


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if part == "hud":
		if is_visible_in_tree():
			clock += delta
			queue_redraw()
		return
	# A panel screen: drawn only while the pilot looks from the seat. The centre screen also shows or hides
	# the 3D cockpit, so it never pokes through the body in the chase view.
	var vp := get_parent() as SubViewport
	if craft == null or vp == null:
		return
	var live: bool = craft.in_cockpit and craft.driver != null
	if has_meta("root"):
		var root := get_meta("root") as Node3D
		if root.visible != craft.in_cockpit:
			root.visible = craft.in_cockpit
			for node in craft.shell.get_children():   # the craft's own body: out of the way while in the seat
				if node is MeshInstance3D:
					node.visible = not craft.in_cockpit
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	if live:
		clock += delta
		queue_redraw()


## Back to drawing in design units.
func _units() -> void:
	draw_set_transform(-origin * s, 0.0, s)


# --- drawing helpers (design units) ----------------------------------------------------

func _line(a: Vector2, b: Vector2, c: Color, width := LINE) -> void:
	draw_line(a, b, c, width, true)


## A HUD stroke: a faint wide halo, then the line.
func _hud(a: Vector2, b: Vector2, c: Color) -> void:
	draw_line(a, b, Color(c, 0.18), GLOW, true)
	draw_line(a, b, c, LINE, true)


func _hud_poly(points: Array, c: Color, closed := true) -> void:
	for i in points.size() - (0 if closed else 1):
		_hud(points[i], points[(i + 1) % points.size()], c)


func _px(x: float, y: float, c: Color) -> void:
	draw_circle(Vector2(x, y), 0.55, c)


func _ring(c: Vector2, r: float, colour: Color, width := LINE) -> void:
	draw_arc(c, r, 0.0, TAU, maxi(24, int(r * 4.0)), colour, width, true)


func _box(name: String, rect: Rect2, bg: Color, radius := 1.5, border := Color(0, 0, 0, 0), bw := 0.0) -> void:
	var key := "%s" % name
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.anti_aliasing = true
		_boxes[key] = sb
	sb.bg_color = bg
	sb.set_corner_radius_all(int(maxf(radius, 0.0) * 8.0))   # radii are set in eighths and scaled below
	sb.border_color = border
	sb.set_border_width_all(int(bw * 8.0))
	# StyleBoxFlat takes whole numbers, so draw it in eighths of a unit.
	draw_set_transform(-origin * s, 0.0, s / 8.0)
	draw_style_box(sb, Rect2(rect.position * 8.0, rect.size * 8.0))
	_units()


## Text at its real size (unscaled, so it stays sharp). `y` is the top of the capitals, as the old pixel font's was.
func _text(x: float, y: float, text: String, c: Color, centred := false, px := 6.5, font: Font = MONO) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var size_px := int(round(px * s.y))
	var base := (Vector2(x, y) - origin) * s + Vector2(0.0, 0.72 * float(size_px))
	if centred:
		draw_string(font, base - Vector2(200.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 400.0, size_px, c)
	else:
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, c)
	_units()


## A filled shape with a colour per point (gradients).
func _shade(points: Array, colours: Array) -> void:
	draw_polygon(PackedVector2Array(points), PackedColorArray(colours))


## Degrees from the nose to a point: negative is to the left.
func _bearing_to(p: Vector3) -> float:
	var bearing := rad_to_deg(atan2(p.x - craft.global_position.x, -(p.z - craft.global_position.z)))
	return wrapf(bearing - float(craft.heading()), -180.0, 180.0)


## Where a world point lands in design units, or null behind the cockpit camera.
func _project(p: Vector3) -> Variant:
	var eye: Camera3D = craft.cockpit_cam
	if eye == null or eye.is_position_behind(p):
		return null
	var view := eye.get_viewport().get_visible_rect().size
	var canvas := get_viewport_rect().size
	var at := eye.unproject_position(p) / view * canvas   # on this control's canvas
	return (at - global_position) / s


func _draw() -> void:
	if craft == null:
		return
	if part == "hud":
		origin = Vector2.ZERO
		s = size / Vector2(W, H)
		_units()
		_glass()
		_combat_glass()
	else:
		var view: Rect2 = VIEWS[part]
		origin = view.position
		s = size / view.size
		_units()
		match part:
			"radar":
				_screen_glass(view)
				_radar()
			"status":
				_screen_glass(view)
				_status_screen()
			"centre":
				_centre_face(view)
				_lamps()
				_ball()
				_gauges()
				_plate()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- screen backgrounds ----------------------------------------------------------------

## A side screen's glass: dark green, lighter at the top, with a faint diagonal reflection.
func _screen_glass(g: Rect2) -> void:
	_shade([g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)],
		[CRT.lightened(0.07), CRT.lightened(0.07), CRT.darkened(0.4), CRT.darkened(0.4)])
	_shade([g.position + Vector2(40, 0), g.position + Vector2(62, 0), g.position + Vector2(30, g.size.y), g.position + Vector2(8, g.size.y)],
		[Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.03)])


## The centre screen's face: lamp row, the instrument bay with the ball and four gauges, the status plate.
func _centre_face(v: Rect2) -> void:
	draw_rect(v, PANEL.darkened(0.35))
	for i in 6:
		_box("sock", Rect2(133 + i * 11, 164, 10, 6), PANEL_LO, 1.4)
	_box("bay", Rect2(109, 174, 102, 53), PANEL_LO, 3.0)
	_box("bay_in", Rect2(110, 175, 100, 51), PANEL.darkened(0.3), 2.6)
	for c in [Vector2(112, 177), Vector2(208, 177), Vector2(112, 224), Vector2(208, 224)]:
		draw_circle(c, 0.8, PANEL_HI)                                   # screws
	draw_circle(BALL, 25.0, PANEL_HI)
	draw_circle(BALL, 23.6, PANEL_LO)
	_box("index", Rect2(BALL.x - 2.5, BALL.y - 27, 5, 2.6), AMBER, 0.8)
	var names := ["SPD", "V/S", "ALT", "GND"]
	for i in GAUGES.size():
		var g: Vector2 = GAUGES[i]
		draw_circle(g, 11.0, PANEL_HI)
		draw_circle(g, 9.6, FACE)
		for t in 9:
			var a := deg_to_rad(135.0 + 270.0 * float(t) / 8.0)
			var dir := Vector2(cos(a), sin(a))
			_line(g + dir * 7.0, g + dir * (8.6 if t % 2 == 0 else 8.0), PANEL_HI.lightened(0.2), 0.4)
		_text(g.x, g.y + 4.2, names[i], PANEL_HI, true, 3.2)          # each gauge named in the gap at the bottom of its scale
	_box("plate", Rect2(110, 230, 100, 8), PANEL_LO, 1.4)
	_text(121, 164.8, str(craft.title), MAGENTA, true, 4.2, HEAD)


# --- the moving parts --------------------------------------------------------------

## Head-up display on the glass, all in one green.
func _glass() -> void:
	var c := Vector2(160, 120)
	var eye: Camera3D = craft.cockpit_cam
	var per_degree := float(H) / (eye.fov if eye != null else 78.0)
	var roll: float = -craft.bank()
	var nose: float = rad_to_deg(craft.pitch())
	var dir := Vector2(cos(roll), sin(roll))
	var up := Vector2(sin(roll), -cos(roll))
	var horizon := c + up * (nose * per_degree)
	# Horizon and two ladder rungs either side of it.
	for step in [-2, -1, 0, 1, 2]:
		var mid: Vector2 = horizon + up * (float(step) * 10.0 * per_degree)
		if (mid - c).length() > 60.0:
			continue
		var inner := 14.0 if step == 0 else 6.0
		var outer := 44.0 if step == 0 else 16.0
		_hud(mid - dir * outer, mid - dir * inner, GREEN)
		_hud(mid + dir * inner, mid + dir * outer, GREEN)
		if step != 0:
			var tick := up * (-2.0 if step > 0 else 2.0)
			_hud(mid - dir * outer, mid - dir * outer + tick, GREEN)
			_hud(mid + dir * outer, mid + dir * outer + tick, GREEN)
	# Reticle: corner brackets and a cross.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_hud(c + Vector2(sx * 7, sy * 7), c + Vector2(sx * 7, sy * 4), GREEN)
			_hud(c + Vector2(sx * 7, sy * 7), c + Vector2(sx * 4, sy * 7), GREEN)
	_line(c + Vector2(-2, 0), c + Vector2(2, 0), Color.WHITE)
	_line(c + Vector2(0, -2), c + Vector2(0, 2), Color.WHITE)

	# Speed ladder on the left, altitude on the right: ticks slide past a pointer.
	_ladder(104.0, float(craft.kmh()), true)
	_ladder(216.0, float(craft.altitude()), false)

	# Heading scale along the bottom of the glass.
	var hdg: int = craft.heading()
	_hud(Vector2(128, 150), Vector2(192, 150), GREEN)
	for step in range(-4, 5):
		var mark := int(round(float(hdg) / 10.0)) * 10 + step * 10
		var x := 160.0 + float(mark - hdg) * 0.8
		if x < 128.0 or x > 192.0:
			continue
		_hud(Vector2(x, 150), Vector2(x, 147 if posmod(mark, 30) == 0 else 148), GREEN)
	_text(160, 140, "%03d" % hdg, GREEN, true, 6.0)
	_hud_poly([Vector2(160, 152), Vector2(158, 155), Vector2(162, 155)], GREEN)

	# Delivery target: a diamond where it is, or an arrow at the edge of the glass.
	var world = craft.world
	if world != null and world.target_drop != null and Game.has_parcel:
		var p: Vector3 = world.target_drop.global_position
		var rel := _bearing_to(p)
		var dist := Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()
		var at := Vector2(160.0 + signf(rel) * 96.0, 96.0)
		var seen: Variant = _project(p + Vector3(0, 1, 0)) if absf(rel) < 40.0 else null
		if seen != null:
			at = Vector2(clampf((seen as Vector2).x, 30.0, 290.0), clampf((seen as Vector2).y, 34.0, 132.0))
			_hud_poly([at + Vector2(0, -5), at + Vector2(5, 0), at + Vector2(0, 5), at + Vector2(-5, 0)], AMBER)
		else:
			var d := signf(rel)
			_hud_poly([at + Vector2(d * 5, 0), at + Vector2(-d * 3, -4), at + Vector2(-d * 3, 4)], AMBER)
		_text(at.x, at.y + 7.0, "%dM" % int(dist), AMBER, true, 5.0)


## Combat on the glass: target box, lock diamond, lead pipper, an edge arrow to an off-screen
## target, the weapons and armour line, warnings and the kill tick.
func _combat_glass() -> void:
	var fight = craft.world.combat
	if fight == null or craft.is_on_floor():
		return
	var a = fight.airframe(craft)
	var m = a.mount
	var blink := fmod(clock, 0.4) < 0.24
	# Armour and weapons, top left of the glass; mode top right.
	_text(56, 40, "HUL", GREEN_DIM, false, 5.0)
	_pip_bar(72, 40, a.hull / a.hull_max, RED if a.hull < a.hull_max * 0.3 else GREEN)
	_text(56, 47, "SHD", GREEN_DIM, false, 5.0)
	_pip_bar(72, 47, a.shield / maxf(a.shield_max, 1.0), CYAN)
	_text(56, 54, "GUN", RED if m.jammed else GREEN_DIM, false, 5.0)
	_pip_bar(72, 54, m.heat, RED if m.jammed else AMBER)
	_text(56, 61, "BST", GREEN_DIM, false, 5.0)
	_pip_bar(72, 61, craft.jet.fuel, MAGENTA if craft.jet.boost_lock else GREEN)
	_text(56, 68, "M%d  F%d" % [int(m.ammo.get("missile", 0)), int(m.ammo.get("flare", 0))], AMBER, false, 5.0)
	_text(250, 40, "JET" if craft.jet.mode == "jet" else "HVR", GREEN, false, 5.5)
	if a.flash > 0.0:
		_text(250, 47, "HIT", RED, false, 5.5)
	var warn: Vector2 = fight.warnings()
	if warn.x > 0 and blink:
		_text(160, 75, "MISSILE", RED, true, 7.0, HEAD)
	elif warn.x == 0 and warn.y > 0.5:
		_text(160, 75, "LOCKED ON", AMBER, true, 6.5, HEAD)
	if fight.splash_clock > 0.0:
		_text(160, 84, fight.splash, GREEN, true, 6.5, HEAD)
	for b in fight.bogeys:
		if b == fight.target:
			continue
		var at: Variant = _project(b.global_position)
		if at != null:
			var q: Vector2 = at
			_hud_poly([q + Vector2(-2.5, 2), q + Vector2(0, -2.5), q + Vector2(2.5, 2)], AMBER)
	var t = fight.target
	if t == null or not is_instance_valid(t):
		return
	var dist: float = t.global_position.distance_to(craft.global_position)
	var seen: Variant = _project(t.global_position)
	if seen == null or not Rect2(30, 30, 260, 128).has_point(seen):
		var eye: Camera3D = craft.cockpit_cam
		var local: Vector3 = eye.global_transform.basis.inverse() * (t.global_position - eye.global_position)
		var d := Vector2(local.x, -local.y).normalized()
		var tip := Vector2(160, 96) + Vector2(d.x * 96.0, d.y * 52.0)
		var side := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([tip + d * 4.0, tip + side * 3.0, tip - side * 3.0]), MAGENTA)
		_text(tip.x, tip.y + 5.0, "%d" % int(dist), MAGENTA, true, 5.0)
		return
	var p: Vector2 = seen
	var tone: Color = MAGENTA if fight.locked else AMBER
	var half := clampf(220.0 / maxf(dist, 1.0), 4.0, 14.0)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner: Vector2 = p + Vector2(sx, sy) * half
			_hud(corner, corner - Vector2(sx * half * 0.45, 0), tone)
			_hud(corner, corner - Vector2(0, sy * half * 0.45), tone)
	_text(p.x + half + 2.0, p.y - half, "%d" % int(dist), tone, false, 5.0)
	_pip_bar(p.x - 6.0, p.y + half + 2.0, t.hp / float(t.spec["hp"]), tone, 3)
	if fight.lock > 0.0:
		var share: float = clampf(fight.lock / float(fight.weapons.WEAPONS["missile"]["lock_time"]), 0.0, 1.0)
		var r := lerpf(half * 2.6, half * 1.4, share)
		_hud_poly([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)], tone)
		if fight.locked:
			_text(p.x, p.y + r + 2.0, "LOCK", MAGENTA, true, 5.5, HEAD)
	var lead: Vector3 = fight.lead_point()
	if lead != Vector3.INF and dist < 900.0:
		var q: Variant = _project(lead)
		if q != null:
			_ring(q, 3.0, GREEN)
			draw_circle(q, 0.7, GREEN)


## A bar of four pips (or `pips` of them), filled to `value`.
func _pip_bar(x: float, y: float, value: float, c: Color, pips := 4) -> void:
	var lit := int(ceil(clampf(value, 0.0, 1.0) * float(pips) - 0.01))
	for i in pips:
		_box("pip", Rect2(x + i * 4, y + 1, 3, 3), c if i < lit else GREEN_DIM.darkened(0.5), 0.6)


func _ladder(x: float, value: float, left: bool) -> void:
	var sgn := -1.0 if left else 1.0
	_hud(Vector2(x, 90), Vector2(x, 150), GREEN)
	var mark := int(floor((value - 30.0) / 10.0)) * 10
	while float(mark) <= value + 30.0:
		var y := 120.0 - (float(mark) - value)
		if mark >= 0 and y >= 90.0 and y <= 150.0:
			_hud(Vector2(x, y), Vector2(x + sgn * (4.0 if mark % 50 == 0 else 2.0), y), GREEN)
		mark += 10
	# Pointer, and the number under the ladder, clear of the frame.
	_hud_poly([Vector2(x - sgn * 2.0, 120), Vector2(x - sgn * 6.0, 117), Vector2(x - sgn * 6.0, 123)], GREEN)
	_text(x, 153, "%d" % int(value), GREEN, true, 5.5)


func _lamps() -> void:
	var sink: bool = clearance < 14.0 and craft.vy < -3.0 and not craft.is_on_floor()
	var isle = craft.world.island
	var edge := Vector2(craft.global_position.x - isle.centre.x, craft.global_position.z - isle.centre.z).length()
	var blink := fmod(clock, 0.5) < 0.3
	var lamps := [
		[sink and blink, RED],
		[craft.global_position.y >= craft.CEILING - 12.0 and blink, MAGENTA],
		[edge > isle.AIRSPACE - 80.0 and blink, AMBER],
		[craft.fold < 0.5, CYAN],                                    # pods in flight position
		[Game.has_parcel and Game.parcel_clock > 0.0, GREEN],        # express clock running
	]
	var fight = craft.world.combat
	lamps.append([fight != null and fight.warnings().x > 0 and blink, RED])   # missile warning
	for i in lamps.size():
		var tone: Color = lamps[i][1]
		var r := Rect2(134 + i * 11, 165, 8, 4)
		if lamps[i][0]:
			_box("lamp_glow", r.grow(1.2), Color(tone, 0.25), 2.0)
		_box("lamp_on", r, tone if lamps[i][0] else tone.darkened(0.78), 1.2)


## Left screen: the scope. The craft at the centre, nose up; home, the Spire and
## the delivery target as blips, held on the rim when out of range.
func _radar() -> void:
	var c := RADAR
	for r in [6.0, 12.0, 18.0]:
		_ring(c, r, GREEN_DIM, 0.35)
	_line(c - Vector2(18, 0), c + Vector2(18, 0), GREEN_DIM, 0.3)
	_line(c - Vector2(0, 18), c + Vector2(0, 18), GREEN_DIM, 0.3)
	var sweep := clock * 2.4
	for k in 6:   # the sweep and its fading trail
		var a := sweep - float(k) * 0.07
		_line(c, c + Vector2(cos(a), sin(a)) * 18.0, Color(GREEN, 0.9 - float(k) * 0.15), 0.5)
	var north := deg_to_rad(-90.0 - float(craft.heading()))
	_text(c.x + cos(north) * 15.0, c.y + sin(north) * 15.0 - 2.2, "N", AMBER, true, 4.5)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2.2), c + Vector2(1.8, 2), c + Vector2(-1.8, 2)]), Color.WHITE)

	var world = craft.world
	var fight = world.combat
	var reach := COMBAT_RANGE if fight != null and not fight.bogeys.is_empty() else RADAR_RANGE
	var blips: Array = [[world.APT + Vector3(12.5, 0, 0), CYAN, "home"], [Vector3(126, 0, 126), MAGENTA, "spire"]]
	if world.target_drop != null and Game.has_parcel:
		blips.append([world.target_drop.global_position, AMBER, "drop"])
	if fight != null:
		for b in fight.bogeys:
			blips.append([b.global_position, Color.WHITE if b == fight.target and fmod(clock, 0.5) < 0.25 else HOSTILE, "hostile"])
	for b in blips:
		var p: Vector3 = b[0]
		var dist := Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()
		var a := deg_to_rad(_bearing_to(p) - 90.0)
		var at := c + Vector2(cos(a), sin(a)) * minf(dist / reach, 1.0) * 17.0
		var tone: Color = b[1]
		if b[2] == "drop" and fmod(clock, 0.5) < 0.25:
			tone = Color.WHITE
		if b[2] == "hostile":
			_line(at - Vector2(1.4, 0), at + Vector2(1.4, 0), tone, 0.5)
			_line(at - Vector2(0, 1.4), at + Vector2(0, 1.4), tone, 0.5)
		else:
			draw_circle(at, 1.6, Color(tone, 0.3))
			draw_circle(at, 1.0, tone)
	# Read-outs down the sides of the screen.
	_text(26, 183, "RNG", GREEN_DIM, false, 4.5)
	_text(26, 190, "%d" % int(reach), GREEN, false, 5.0)
	_text(84, 183, "HDG", GREEN_DIM, false, 4.5)
	_text(84, 190, "%03d" % craft.heading(), GREEN, false, 5.0)
	if world.target_drop != null and Game.has_parcel:
		var t: Vector3 = world.target_drop.global_position
		_text(26, 208, "TGT", GREEN_DIM, false, 4.5)
		_text(26, 214, "%d" % int(Vector2(t.x - craft.global_position.x, t.z - craft.global_position.z).length()), AMBER, false, 5.0)
		_text(84, 208, "XPR", GREEN_DIM, false, 4.5)
		_text(84, 214, "%d" % int(Game.parcel_clock), GREEN if Game.parcel_clock > 0.0 else GREEN_DIM, false, 5.0)


## Right screen: the craft from above with its pods, and the numbers that matter.
func _status_screen() -> void:
	var c := STATUS + Vector2(-8, 1)
	# Hull outline: a dart.
	var hull := [Vector2(0, -15), Vector2(5, -6), Vector2(6, 8), Vector2(3, 14), Vector2(-3, 14), Vector2(-6, 8), Vector2(-5, -6)]
	var pts: Array = []
	for h in hull:
		pts.append(c + h)
	draw_colored_polygon(PackedVector2Array(pts), Color(GREEN, 0.08))
	_hud_poly(pts, GREEN)
	_line(c + Vector2(-2, -7), c + Vector2(2, -7), GREEN_DIM, 0.35)
	_line(c + Vector2(-3, 0), c + Vector2(3, 0), GREEN_DIM, 0.35)
	# Four pods: hollow when rolling as wheels, solid when lifting.
	var lifting: bool = craft.fold < 0.5
	for o in [Vector2(-10, -8), Vector2(10, -8), Vector2(-11, 9), Vector2(11, 9)]:
		var p: Vector2 = c + o
		if lifting:
			draw_circle(p, 2.4, GREEN if fmod(clock, 0.3) < 0.2 else GREEN_DIM)
		else:
			_ring(p, 2.2, GREEN)
	# Engine glow behind when under thrust.
	var thrust: float = clampf(absf(craft.speed) / craft.max_speed, 0.0, 1.0)
	if thrust > 0.05:
		var tail := c + Vector2(0, 15)
		_shade([tail + Vector2(-2.5, 0), tail + Vector2(2.5, 0), tail + Vector2(0, 2.0 + thrust * 6.0)],
			[Color(YELLOW, 0.9), Color(YELLOW, 0.9), Color(AMBER, 0.0)])

	_text(222, 183, "ALT", GREEN_DIM, false, 4.5)
	_text(222, 190, "%d" % craft.altitude(), GREEN, false, 5.0)
	_text(222, 208, "SPD", GREEN_DIM, false, 4.5)
	_text(222, 214, "%d" % craft.kmh(), GREEN, false, 5.0)
	# Two bars on the right: thrust and height against the ceiling.
	_bar(278, thrust, "T")
	_bar(288, clampf(craft.global_position.y / craft.CEILING, 0.0, 1.0), "C")


func _bar(x: float, value: float, label: String) -> void:
	var lit := int(round(value * 12.0))
	for i in 12:
		_box("seg", Rect2(x, 216 - i * 3, 6, 2), GREEN if i < lit else GREEN_DIM.darkened(0.5), 0.5)
	_text(x + 3, 182, label, GREEN_DIM, true, 4.5)


## Attitude ball: sky over ground, turning with bank and sliding with pitch.
func _ball() -> void:
	var r := 21.5
	var roll: float = -craft.bank()
	var shift: float = rad_to_deg(craft.pitch()) * 0.9           # units the horizon moves
	var n := Vector2(sin(roll), -cos(roll))                        # points to the sky side
	var d := Vector2(cos(roll), sin(roll))
	var disc := PackedVector2Array()
	for i in 64:
		var a := TAU * float(i) / 64.0
		disc.append(BALL + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(disc, SKY)
	var o := BALL + n * shift
	var ground := PackedVector2Array([o + d * 80.0, o - d * 80.0, o - d * 80.0 - n * 80.0, o + d * 80.0 - n * 80.0])
	for piece in Geometry2D.intersect_polygons(disc, ground):
		draw_colored_polygon(piece, EARTH)
	# Pitch lines and the horizon.
	for k in [-2, -1, 1, 2]:
		var q := o + n * float(k) * 9.0
		var reach := 4.0 if absi(k) == 1 else 6.0
		if (q - BALL).length() < r - 2.0:
			_line(q - d * reach, q + d * reach, Color(1, 1, 1, 0.6), 0.3)
	if absf(shift) < r:
		var half := sqrt(r * r - shift * shift)
		_line(o - d * half, o + d * half, Color.WHITE, 0.5)
	# A gloss over the glass, and the fixed wings mark.
	draw_circle(BALL + Vector2(-6, -8), 9.0, Color(1, 1, 1, 0.05))
	_line(BALL + Vector2(-11, 0), BALL + Vector2(-4, 0), AMBER, 0.9)
	_line(BALL + Vector2(4, 0), BALL + Vector2(11, 0), AMBER, 0.9)
	draw_circle(BALL, 1.3, AMBER)


func _gauges() -> void:
	var values := [
		clampf(float(craft.kmh()) / (craft.max_speed * 3.6), 0.0, 1.0),
		clampf(0.5 + craft.vy / craft.climb * 0.5, 0.0, 1.0),
		clampf(craft.global_position.y / craft.CEILING, 0.0, 1.0),
		clampf(clearance / 100.0, 0.0, 1.0),
	]
	for i in GAUGES.size():
		var c: Vector2 = GAUGES[i]
		var a := deg_to_rad(135.0 + 270.0 * float(values[i]))
		var tone := AMBER if i != 3 or clearance > 14.0 else RED
		_line(c - Vector2(cos(a), sin(a)) * 1.5, c + Vector2(cos(a), sin(a)) * 7.2, tone, 0.6)
		draw_circle(c, 1.1, PANEL_HI)
		draw_circle(c, 0.5, Color.WHITE)


## The plate along the bottom: the craft's name and what it is doing.
func _plate() -> void:
	var status := "JET" if craft.jet.mode == "jet" else "FLIGHT"
	var tone := GREEN if craft.jet.mode == "jet" else CYAN
	if craft.jet.mode == "down":
		status = "SYSTEMS DOWN"
		tone = RED
	elif craft.can_exit():
		status = "LANDED - %s OUT" % Game.prompt_key("interact").to_upper()
		tone = GREEN
	elif craft.global_position.y >= craft.CEILING - 1.0:
		status = "CEILING"
		tone = MAGENTA
	elif craft.is_on_floor():
		status = "%s - LIFT OFF" % Game.prompt_key("hover_up").to_upper()
	elif absf(craft.speed) < 3.0 and craft.jet.mode == "hover":
		status = "HOVER"
		tone = AMBER
	_text(160, 231.6, status, tone, true, 5.0)
