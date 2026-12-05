extends Control
## The pilot's view. The cockpit itself is 3D (cockpit3d.gd: panel, consoles, canopy frame); this script draws its
## flat parts, smooth and at full resolution, in the computer's fonts:
## - part "hud": the green head-up display on the glass, over the whole view (flight_hud.gd hosts it 4:3 and centred);
## - part "radar", "centre", "status": one screen each, drawn into a SubViewport that cockpit3d.gd puts on the panel.
## Since 3 Dec 2026 (the clean redo) every part is laid out in its own pixels: the glass in units of `u` (one at
## 960 tall), each screen in its viewport's pixels. The glass is conformal: the horizon, pitch ladder, gun cross,
## nav point and targets are world directions put through the cockpit camera (`_project`), so they sit on what they
## mark whatever the seat's tilt or the pilot's look. A screen shows about 0.4 of its pixels on the monitor, so its
## type is big and its shapes simple.
## `nav` (the parcel's drop or the phone's waypoint) and `clearance_now` are set by flight_hud.gd every frame.
const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const Plan := preload("res://scripts/expansion/plan.gd")
# screens: the computer's palette on dark glass
const BG := Color("04080d")
const PANEL := Color("0b1020")
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const FG := Color("d6e5ef")
const MUTE := Color("7f96a8")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const MAGENTA := Color("ff3d9a")
const RED := Color("ef6b5c")
const SKY := Color("1f4a6e")
const EARTH := Color("4a3420")
# the glass
const GREEN := Color(0.42, 1.0, 0.62)
const GREEN_DIM := Color(0.42, 1.0, 0.62, 0.45)
const HOSTILE := Color(1.0, 0.36, 0.26)
const STROKE := 2.0                # glass line width at 960 tall
const HALO := 6.0                  # and its faint halo
# The glass's layout (u from the middle of the view). The glareshield's top sits about 65 u under the middle in
# every aircraft, so everything lives above GLASS_LOW; the heading scale runs along the top under the canopy bow.
const LADDER_X := 300.0            # pitch rungs show within this across...
const LADDER_TOP := -235.0         # ...and between these heights
const GLASS_LOW := 58.0
const TAPE_X := 360.0              # speed (left) and altitude (right) tapes
const TAPE_Y := -40.0
const TAPE_HALF := 96.0
const HDG_Y := -262.0
const RADAR_RANGE := 320.0         # m: the scope in HOVER
const JET_RANGE := 700.0           # ... in JET
const COMBAT_RANGE := 1200.0       # ... while machines are about
const SINK_WARN := 14.0

static var nav := {}               # {"pos": Vector3, "name": String} or empty (flight_hud.gd)
static var clearance_now := 999.0
static var _map := {}              # the radar's map, gathered once per world (`_gather`)
static var _map_world: Object = null

var part := "hud"
var craft = null
var clearance := 999.0
var clock := 0.0
var u := 1.0                       # glass: pixels per unit (1 at 960 tall)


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


func _draw() -> void:
	if craft == null:
		return
	if part != "hud":
		clearance = clearance_now
	match part:
		"hud":
			u = size.y / 960.0
			_glass()
			_combat_glass()
		"radar":
			_radar()
		"status":
			_status_screen()
		"centre":
			_centre_screen()


# --- shared helpers --------------------------------------------------------------------

func _t(font: Font, pos: Vector2, text: String, px: float, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, maxi(8, int(round(px))), c)


func _chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut)])


func _module(r: Rect2, cut: float, fill: Color, border: Color, w := 2.0) -> void:
	var pts := _chamfer(r, cut)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, border, w, true)


## Skewed segment meter (computer.gd's), `value` 0..1.
func _meter(r: Rect2, value: float, colour: Color, segments: int) -> void:
	var step := r.size.x / float(segments)
	var lean := r.size.y * 0.35
	var lit := int(round(clampf(value, 0.0, 1.0) * float(segments)))
	for i in segments:
		var x := r.position.x + step * float(i)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + lean, r.position.y), Vector2(x + step - 3.0 + lean, r.position.y),
			Vector2(x + step - 3.0, r.end.y), Vector2(x, r.end.y)]), colour if i < lit else LINE)


## Degrees from the nose to a point: negative is to the left.
func _bearing_to(p: Vector3) -> float:
	var bearing := rad_to_deg(atan2(p.x - craft.global_position.x, -(p.z - craft.global_position.z)))
	return wrapf(bearing - float(craft.heading()), -180.0, 180.0)


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()


static func _dist(m: float) -> String:
	return "%.1fKM" % (m / 1000.0) if m >= 1000.0 else "%dM" % int(m)


# --- the glass ---------------------------------------------------------------------------

## A glass stroke: a faint wide halo, then the line.
func _hud(a: Vector2, b: Vector2, c: Color, w := STROKE) -> void:
	draw_line(a, b, Color(c, c.a * 0.16), HALO * u, true)
	draw_line(a, b, c, w * u, true)


func _hud_poly(points: Array, c: Color, closed := true) -> void:
	for i in points.size() - (0 if closed else 1):
		_hud(points[i], points[(i + 1) % points.size()], c)


func _gt(pos: Vector2, text: String, px: float, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font: Font = MONO) -> void:
	draw_string(font, pos + Vector2(1, 1) * u, text, align, width * u if width > 0.0 else -1.0, int(round(px * u)), Color(0, 0, 0, 0.35))
	draw_string(font, pos, text, align, width * u if width > 0.0 else -1.0, int(round(px * u)), c)


## Where a world point lands on this layer, or null behind the cockpit camera.
func _project(p: Vector3) -> Variant:
	var eye: Camera3D = craft.cockpit_cam
	if eye == null or eye.is_position_behind(p):
		return null
	var view := eye.get_viewport().get_visible_rect().size
	var canvas := get_viewport_rect().size
	var at := eye.unproject_position(p) / view * canvas   # on the canvas
	return at - global_position


## A direction from the eye (world), far out, on the glass; null behind.
func _dir(d: Vector3) -> Variant:
	var eye: Camera3D = craft.cockpit_cam
	return _project(eye.global_position + d.normalized() * 2000.0)


func _glass() -> void:
	var eye: Camera3D = craft.cockpit_cam
	if eye == null:
		return
	var mid := size / 2.0
	_ladder(mid)
	# Boresight: where the nose points, a small W.
	var nose: Vector3 = craft.world.combat.player_nose() if craft.world.combat != null else craft.global_transform.basis.z
	var bore: Variant = _dir(nose)
	if bore != null:
		var b: Vector2 = bore
		_hud_poly([b + Vector2(-26, 0) * u, b + Vector2(-12, 0) * u, b + Vector2(-6, 8) * u, b + Vector2(0, 0), b + Vector2(6, 8) * u,
			b + Vector2(12, 0) * u, b + Vector2(26, 0) * u], GREEN, false)
	_tapes(mid)
	_heading_scale(mid)
	_nav_glass(mid)
	# Mode, under the speed box.
	var jet: bool = craft.jet.mode == "jet"
	var mode := "JET" if jet else ("SYS DOWN" if craft.jet.mode == "down" else "HOVER")
	var o := mid + Vector2(-470, -250) * u
	_gt(o, mode, 22, GREEN if craft.jet.mode != "down" else HOSTILE, HORIZONTAL_ALIGNMENT_LEFT, -1, HEAD)
	if jet:
		var r := Rect2(o + Vector2(96, -12) * u, Vector2(90, 7) * u)
		draw_rect(r, Color(GREEN, 0.12))
		draw_rect(Rect2(r.position, Vector2(r.size.x * craft.jet.fuel, r.size.y)), MAGENTA if craft.jet.boost_lock else GREEN)
		_gt(o + Vector2(194, -2) * u, "BST", 14, GREEN_DIM)
	if craft.is_on_floor():
		_gt(Vector2(0, mid.y + 30 * u), "%s  LIFT OFF" % Game.prompt_key("hover_up").to_upper(), 18, GREEN, HORIZONTAL_ALIGNMENT_CENTER, size.x / u)


## Horizon and pitch rungs every 10 degrees, laid on the real horizon; numbers both ends; below it dashed.
func _ladder(mid: Vector2) -> void:
	var f: Vector3 = craft.global_transform.basis.z
	var fwd := Vector3(f.x, 0.0, f.z).normalized()
	var side := Vector3.UP.cross(fwd).normalized()
	var a: Variant = _dir(fwd)
	var b: Variant = _dir(fwd + side * 0.05)
	if a == null or b == null:
		return
	var along: Vector2 = ((b as Vector2) - (a as Vector2)).normalized()
	if along.x < 0.0:
		along = -along
	var up := Vector2(along.y, -along.x)
	for deg in range(-90, 91, 10):
		var d := fwd * cos(deg_to_rad(float(deg))) + Vector3.UP * sin(deg_to_rad(float(deg)))
		var at: Variant = _dir(d)
		if at == null:
			continue
		var c: Vector2 = at
		if absf(c.x - mid.x) > LADDER_X * u or c.y < mid.y + LADDER_TOP * u or c.y > mid.y + GLASS_LOW * u:
			continue
		var gap := (60.0 if deg == 0 else 44.0) * u
		var reach := (260.0 if deg == 0 else 120.0) * u
		var colour := GREEN if deg >= 0 else Color(GREEN, 0.8)
		if deg >= 0:
			_hud(c - along * reach, c - along * gap, colour)
			_hud(c + along * gap, c + along * reach, colour)
		else:   # dashed under the horizon
			for sgn in [-1.0, 1.0]:
				var x := gap
				while x < reach:
					_hud(c + along * sgn * x, c + along * sgn * minf(x + 12.0 * u, reach), colour)
					x += 20.0 * u
		if deg != 0:
			var tick := up * (-10.0 if deg > 0 else 10.0) * u
			_hud(c - along * reach, c - along * reach + tick, colour)
			_hud(c + along * reach, c + along * reach + tick, colour)
			var label := str(absi(deg))
			_gt(c - along * (reach + 30 * u) + Vector2(-20, 6) * u, label, 15, colour, HORIZONTAL_ALIGNMENT_CENTER, 40)
			_gt(c + along * (reach + 30 * u) + Vector2(-20, 6) * u, label, 15, colour, HORIZONTAL_ALIGNMENT_CENTER, 40)


## Speed (km/h) on the left and altitude (m) on the right: a scale sliding past a boxed read-out.
func _tapes(mid: Vector2) -> void:
	_tape(mid + Vector2(-TAPE_X, TAPE_Y) * u, float(craft.kmh()), 20.0, 2.0, true)
	_tape(mid + Vector2(TAPE_X, TAPE_Y) * u, float(craft.altitude()), 10.0, 2.0, false)
	# Vertical speed and the air underneath, under the altitude box.
	var vs: float = craft.vy if craft.jet.mode != "jet" else craft.velocity.y
	var low: bool = clearance < SINK_WARN and vs < -3.0 and not craft.is_on_floor()
	_gt(mid + Vector2(TAPE_X + 84, TAPE_Y - 4) * u, "%+d VS" % int(round(vs)), 15, GREEN)
	if clearance < 200.0:
		var tone := HOSTILE if low else GREEN
		if not low or fmod(clock, 0.4) < 0.25:
			_gt(mid + Vector2(TAPE_X + 84, TAPE_Y + 18) * u, "%d R" % int(clearance), 15, tone)


func _tape(at: Vector2, value: float, step: float, px_per: float, left: bool) -> void:
	var half := TAPE_HALF * u
	var sgn := 1.0 if left else -1.0
	var x0 := at.x + sgn * 30.0 * u          # the scale's spine, toward the middle
	_hud(Vector2(x0, at.y - half), Vector2(x0, at.y + half), GREEN_DIM)
	var mark := int(floor((value - half / (px_per * u)) / step)) * int(step)
	while float(mark) <= value + half / (px_per * u):
		var y := at.y - (float(mark) - value) * px_per * u
		if mark >= 0 and absf(y - at.y) < half and absf(y - at.y) > 24.0 * u:
			var major := mark % int(step * 5.0) == 0
			_hud(Vector2(x0, y), Vector2(x0 - sgn * (14.0 if major else 7.0) * u, y), GREEN if major else GREEN_DIM)
			if major:
				var lx := x0 - 72.0 * u if left else x0 + 20.0 * u
				_gt(Vector2(lx, y + 6.0 * u), str(mark), 14, GREEN_DIM,
					HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 52)
		mark += int(step)
	# The read-out box, its pointer on the spine.
	var w := 84.0 * u
	var box := Rect2(Vector2(at.x - 70.0 * u if left else at.x - 14.0 * u, at.y - 19.0 * u), Vector2(w, 38.0 * u))
	var near_x := box.end.x if left else box.position.x
	var far_x := box.position.x if left else box.end.x
	draw_rect(box, Color(0, 0.05, 0.02, 0.45))
	_hud_poly([Vector2(far_x, box.position.y), Vector2(near_x, box.position.y), Vector2(near_x, at.y - 8 * u), Vector2(x0, at.y),
		Vector2(near_x, at.y + 8 * u), Vector2(near_x, box.end.y), Vector2(far_x, box.end.y)], GREEN)
	_gt(Vector2(box.position.x, at.y + 9.0 * u), "%d" % int(value), 24, GREEN, HORIZONTAL_ALIGNMENT_CENTER, w / u, HEAD)
	_gt(Vector2(box.position.x, at.y - half - 10.0 * u), "KM/H" if left else "ALT M", 13, GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, w / u)


## Heading along the bottom of the glass: ticks every 5 degrees, numbers every 10, the nav bug.
func _heading_scale(mid: Vector2) -> void:
	var y := mid.y + HDG_Y * u
	var half := 200.0 * u
	var per := 4.0 * u
	var hdg := float(craft.heading())
	var mark := int(floor((hdg - 50.0) / 5.0)) * 5
	while mark <= int(hdg + 50.0):
		var x := mid.x + (float(mark) - hdg) * per
		if absf(x - mid.x) <= half:
			var major := posmod(mark, 10) == 0
			_hud(Vector2(x, y), Vector2(x, y - (12.0 if major else 6.0) * u), GREEN if major else GREEN_DIM)
			if major and absf(x - mid.x) > 26.0 * u:
				var deg := posmod(mark, 360)
				var label := "%02d" % (deg / 10)
				match deg:
					0: label = "N"
					90: label = "E"
					180: label = "S"
					270: label = "W"
				_gt(Vector2(x - 20 * u, y - 18 * u), label, 14, GREEN_DIM, HORIZONTAL_ALIGNMENT_CENTER, 40)
		mark += 5
	_hud(Vector2(mid.x - half, y), Vector2(mid.x + half, y), GREEN_DIM)
	var box := Rect2(Vector2(mid.x - 34 * u, y + 8 * u), Vector2(68, 30) * u)
	_hud_poly([box.position, Vector2(mid.x - 6 * u, box.position.y), Vector2(mid.x, y + 1 * u), Vector2(mid.x + 6 * u, box.position.y),
		Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)], GREEN)
	_gt(Vector2(box.position.x, box.end.y - 7 * u), "%03d" % int(hdg), 20, GREEN, HORIZONTAL_ALIGNMENT_CENTER, 68, HEAD)
	if not nav.is_empty():
		var rel := _bearing_to(nav["pos"])
		var bx := mid.x + clampf(rel * per, -half, half)
		var pts := [Vector2(bx, y + 2 * u), Vector2(bx + 7 * u, y + 10 * u), Vector2(bx, y + 18 * u), Vector2(bx - 7 * u, y + 10 * u)]
		draw_colored_polygon(PackedVector2Array(pts), AMBER)


## The nav point: a diamond on it with name and distance, else a chevron on a ring round the middle.
func _nav_glass(mid: Vector2) -> void:
	if nav.is_empty():
		return
	var p: Vector3 = nav["pos"]
	var label := "%s %s" % [nav["name"], _dist(_flat_dist(p))]
	var seen: Variant = _project(p + Vector3(0, 2, 0))
	if seen != null and _on_glass(seen, mid):
		var q: Vector2 = seen
		_hud_poly([q + Vector2(0, -12) * u, q + Vector2(12, 0) * u, q + Vector2(0, 12) * u, q + Vector2(-12, 0) * u], AMBER)
		_gt(q + Vector2(-120, 34) * u, label, 15, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 240)
		return
	var dir := _off_dir(p)
	var tip := _ring_point(mid, dir, Vector2(250, 140))
	var side := Vector2(-dir.y, dir.x)
	_hud_poly([tip + dir * 12 * u, tip + side * 10 * u, tip - dir * 2 * u, tip - side * 10 * u], AMBER)
	_gt(tip - dir * 30 * u + Vector2(-120, 6) * u, label, 15, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 240)


## Inside the glass's working area (above the glareshield, inside the canopy pillars).
func _on_glass(p: Vector2, mid: Vector2) -> bool:
	return absf(p.x - mid.x) < 430.0 * u and p.y > mid.y - 270.0 * u and p.y < mid.y + GLASS_LOW * u


## A point on an ellipse round the glass's middle (lifted clear of the dash) in direction `dir`.
func _ring_point(mid: Vector2, dir: Vector2, radii: Vector2) -> Vector2:
	var c := mid + Vector2(0, -95) * u
	var t := 1.0 / sqrt(pow(dir.x / radii.x, 2.0) + pow(dir.y / radii.y, 2.0))
	return c + dir * t * u


## Screen direction toward a world point, from the cockpit camera's frame.
func _off_dir(p: Vector3) -> Vector2:
	var eye: Camera3D = craft.cockpit_cam
	var local: Vector3 = eye.global_transform.basis.inverse() * (p - eye.global_position)
	var d := Vector2(local.x, -local.y)
	if local.z > 0.0 and d.length() < 0.001:
		d = Vector2(0, 1)
	return d.normalized()


## Combat on the glass: armour and weapons, warnings, the gun cross, target box, lock diamond, lead pipper,
## carets on the other machines and an edge chevron to a target off the glass.
func _combat_glass() -> void:
	var fight = craft.world.combat
	if fight == null or craft.is_on_floor():
		return
	var a = fight.airframe(craft)
	var m = a.mount
	var mid := size / 2.0
	var blink := fmod(clock, 0.4) < 0.24
	# Armour and weapons: a small block over the speed tape.
	var o := mid + Vector2(-470, -222) * u
	var rows := [["HULL", a.hull / a.hull_max, HOSTILE if a.hull < a.hull_max * 0.3 else GREEN],
		["SHLD", a.shield / maxf(a.shield_max, 1.0), GREEN], ["HOT" if m.jammed else "GUN", m.heat, HOSTILE if m.jammed else GREEN]]
	for i in rows.size():
		var y: float = o.y + float(i) * 20.0 * u
		_gt(Vector2(o.x, y + 6 * u), rows[i][0], 14, GREEN_DIM)
		var r := Rect2(Vector2(o.x + 48 * u, y - 4 * u), Vector2(90, 7) * u)
		draw_rect(r, Color(GREEN, 0.12))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(rows[i][1], 0.0, 1.0), r.size.y)), rows[i][2])
	_gt(Vector2(o.x, o.y + 64 * u), "MSL %d   FLR %d" % [int(m.ammo.get("missile", 0)), int(m.ammo.get("flare", 0))], 15, GREEN)
	if a.flash > 0.0:
		_gt(o + Vector2(150, 6) * u, "HIT", 16, HOSTILE, HORIZONTAL_ALIGNMENT_LEFT, -1, HEAD)
	var warn: Vector2 = fight.warnings()
	if warn.x > 0:
		if blink:
			_gt(Vector2(0, mid.y - 190 * u), "MISSILE", 34, HOSTILE, HORIZONTAL_ALIGNMENT_CENTER, size.x / u, HEAD)
		_gt(Vector2(0, mid.y - 164 * u), "%s FLARES" % Game.prompt_key("flares").to_upper(), 15, HOSTILE, HORIZONTAL_ALIGNMENT_CENTER, size.x / u)
	elif warn.y > 0.5:
		_gt(Vector2(0, mid.y - 190 * u), "LOCKED ON", 28, AMBER, HORIZONTAL_ALIGNMENT_CENTER, size.x / u, HEAD)
	if fight.splash_clock > 0.0:
		_gt(Vector2(0, mid.y - 130 * u), fight.splash, 24, GREEN, HORIZONTAL_ALIGNMENT_CENTER, size.x / u, HEAD)
	# The gun cross 400 m out along the nose.
	var cross: Variant = _project(craft.global_position + fight.player_nose() * 400.0)
	if cross != null:
		var c: Vector2 = cross
		draw_arc(c, 14 * u, 0, TAU, 32, Color(GREEN, 0.16), HALO * u, true)
		draw_arc(c, 14 * u, 0, TAU, 32, GREEN, STROKE * u, true)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
			_hud(c + d * 18 * u, c + d * 28 * u, GREEN)
	for b in fight.bogeys:
		if b == fight.target:
			continue
		var at: Variant = _project(b.global_position)
		if at != null:
			var q: Vector2 = at
			_hud_poly([q + Vector2(-8, 7) * u, q + Vector2(0, -8) * u, q + Vector2(8, 7) * u], HOSTILE)
	var t = fight.target
	if t == null or not is_instance_valid(t):
		return
	var dist: float = t.global_position.distance_to(craft.global_position)
	var tone: Color = MAGENTA if fight.locked else HOSTILE
	var seen: Variant = _project(t.global_position)
	if seen == null or not _on_glass(seen, mid):
		var dir := _off_dir(t.global_position)
		var tip := _ring_point(mid, dir, Vector2(290, 150))
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir * 16 * u, tip + side * 12 * u, tip - side * 12 * u]), tone)
		_gt(tip - dir * 30 * u + Vector2(-80, 6) * u, _dist(dist), 15, tone, HORIZONTAL_ALIGNMENT_CENTER, 160)
		return
	var p: Vector2 = seen
	var half := clampf(900.0 / maxf(dist, 1.0), 16.0, 56.0) * u
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner: Vector2 = p + Vector2(sx, sy) * half
			_hud(corner, corner - Vector2(sx * half * 0.45, 0), tone)
			_hud(corner, corner - Vector2(0, sy * half * 0.45), tone)
	_gt(p + Vector2(half + 8 * u, -half + 12 * u), _dist(dist), 15, tone)
	_gt(p + Vector2(half + 8 * u, -half + 30 * u), str(t.spec["label"]), 13, Color(tone, 0.8))
	var hp := Rect2(p + Vector2(-half, half + 7 * u), Vector2(half * 2.0, 4 * u))
	draw_rect(hp, Color(tone, 0.2))
	draw_rect(Rect2(hp.position, Vector2(hp.size.x * clampf(t.hp / float(t.spec["hp"]), 0.0, 1.0), hp.size.y)), tone)
	if fight.lock > 0.0:
		var share: float = clampf(fight.lock / float(fight.weapons.WEAPONS["missile"]["lock_time"]), 0.0, 1.0)
		var r := lerpf(half * 2.6, half * 1.35, share)
		_hud_poly([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)], tone, true)
		if fight.locked:
			_gt(p + Vector2(-40 * u, r + 24 * u), "LOCK", 17, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, 80, HEAD)
	var lead: Vector3 = fight.lead_point()
	if lead != Vector3.INF and dist < 900.0:
		var q2: Variant = _project(lead)
		if q2 != null:
			draw_arc(q2, 8 * u, 0, TAU, 24, GREEN, STROKE * u, true)
			draw_circle(q2, 2.2 * u, GREEN)


# --- the radar screen (left) -------------------------------------------------------------

## The map the scope draws, gathered once per world, in world metres (x, z): land cells, roads, building footprints
## with their tops, the districts' land shapes and streets.
static func _gather(world) -> Dictionary:
	if _map_world == world and not _map.is_empty():
		return _map
	var land: Array = []
	var half: float = world.PITCH / 2.0
	for cell: Vector2i in world.island.land:
		var at := Vector2(world.block_centre(cell.x), world.block_centre(cell.y))
		land.append(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0))
	var roads: Array = []
	for r in world.roads.routes:
		var line := PackedVector2Array()
		var pos: PackedVector3Array = r["pos"]
		for k in range(0, pos.size(), 2):
			line.append(Vector2(pos[k].x, pos[k].z))
		if r["closed"]:
			line.append(line[0])
		if line.size() > 1:
			roads.append(line)
	var streets: Array = []
	for pts: PackedVector2Array in world.island.avenues.map_lines():
		streets.append(pts)
	var polys: Array = []
	if world.outlands != null:
		for d in world.outlands.districts:
			if not d.has_method("map_shapes"):
				continue
			var shapes: Dictionary = d.map_shapes()
			for p in shapes.get("polys", []):
				if (p[0] as PackedVector2Array).size() >= 3:
					polys.append(p[0])
			for l in shapes.get("lines", []):
				streets.append(l[0])
	# Buildings: the island's (groundfloor.gd notes) and Kiln's deck buildings.
	var blds: Array = []   # [PackedVector2Array corners, top]
	for n in world.island.gf.notes:
		var p: Vector3 = n["pos"]
		var s: Vector3 = n["size"]
		var r2 := Rect2(Vector2(p.x - s.x / 2.0, p.z - s.z / 2.0), Vector2(s.x, s.z))
		blds.append([PackedVector2Array([r2.position, Vector2(r2.end.x, r2.position.y), r2.end, Vector2(r2.position.x, r2.end.y)]),
			p.y + s.y / 2.0, Vector2(p.x, p.z)])
	if world.outlands != null:
		for d in world.outlands.districts:
			var list = d.get("buildings")
			if not (list is Array):
				continue
			for b in list:
				if not (b is Dictionary) or not b.has("rect"):
					continue
				var rr: Rect2 = b["rect"]
				var pts := PackedVector2Array()
				for c in [rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)]:
					var w3 := Plan.kiln_world(c.x, c.y)
					pts.append(Vector2(w3.x, w3.z))
				var mid3 := Plan.kiln_world(rr.get_center().x, rr.get_center().y)
				blds.append([pts, float(b.get("top", 30.0)), Vector2(mid3.x, mid3.z)])
	# Land as one mesh (the districts' shapes triangulated once).
	var verts := PackedVector2Array()
	for r: Rect2 in land:
		verts.append_array([r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)])
	for p: PackedVector2Array in polys:
		var idx := Geometry2D.triangulate_polygon(p)
		for i in idx:
			verts.append(p[i])
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(Color("0f2129"))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var ground := ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_map = {"ground": ground, "land": land, "roads": roads, "streets": streets, "polys": polys, "blds": blds}
	_map_world = world
	return _map


func _reach() -> float:
	var fight = craft.world.combat
	if fight != null and not fight.bogeys.is_empty():
		return COMBAT_RANGE
	return JET_RANGE if craft.jet.mode == "jet" else RADAR_RANGE


func _radar() -> void:
	var H := size.y
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var c := Vector2(H * 0.5 + 6.0, H * 0.5)
	var R := H * 0.5 - 14.0
	var world = craft.world
	var me: Vector3 = craft.global_position
	var reach := _reach()
	var k := R / reach                                # pixels a metre
	var h := deg_to_rad(float(craft.heading()))
	var f := Vector2(sin(h), -cos(h))                 # the nose, in (x, z)
	var rt := Vector2(cos(h), sin(h))                 # its right
	# World (x, z) -> scope, heading up.
	var xf := Transform2D(Vector2(rt.x, -f.x) * k, Vector2(rt.y, -f.y) * k, Vector2.ZERO)
	xf.origin = c - xf.basis_xform(Vector2(me.x, me.z))
	var map := _gather(world)
	draw_circle(c, R, Color("06121a"))
	draw_set_transform_matrix(xf)
	draw_mesh(map["ground"], null)
	for l: PackedVector2Array in map["streets"]:
		draw_polyline(l, Color("23404c"), 2.0 / k)
	for l: PackedVector2Array in map["roads"]:
		draw_polyline(l, Color(CYAN, 0.55), 3.0 / k)
	# Buildings: tops over the craft in amber (what it could hit), within 25 m under it bright, the rest dim.
	for b in map["blds"]:
		var at: Vector2 = b[2]
		if absf(at.x - me.x) > reach * 1.1 or absf(at.y - me.z) > reach * 1.1:
			continue
		var top: float = b[1]
		var tone := Color("27505e")
		if top > me.y:
			tone = Color(AMBER, 0.75)
		elif top > me.y - 25.0:
			tone = Color("3f7c8c")
		draw_colored_polygon(b[0], tone)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# Mask outside the scope, then the rings.
	draw_arc(c, R + 200.0, 0.0, TAU, 96, BG, 400.0)
	for i in [1, 2]:
		draw_arc(c, R * float(i) / 3.0, 0.0, TAU, 64, Color(CYAN, 0.18), 2.0, true)
	draw_arc(c, R, 0.0, TAU, 96, LINE2, 3.0, true)
	# The sweep.
	var sweep := fmod(clock * 2.0, TAU)
	for i in 8:
		var a := sweep - float(i) * 0.05
		draw_line(c, c + Vector2(cos(a), sin(a)) * R, Color(CYAN, 0.35 - float(i) * 0.04), 3.0, true)
	# North, on the rim.
	var north := xf.basis_xform(Vector2(0, -1)).normalized()
	_t(HEAD, c + north * (R - 26.0) + Vector2(-20, 11), "N", 30, AMBER, HORIZONTAL_ALIGNMENT_CENTER, 40)
	# Blips: the nav point (held on the rim when out of range) and machines.
	if not nav.is_empty():
		var q := _scope(nav["pos"], xf, c, R - 8.0)
		var on := fmod(clock, 0.6) < 0.4
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -12), q + Vector2(12, 0), q + Vector2(0, 12), q + Vector2(-12, 0)]), AMBER if on else Color(AMBER, 0.5))
	var fight = world.combat
	if fight != null:
		for b in fight.bogeys:
			var q2 := _scope(b.global_position, xf, c, R - 8.0)
			var tone2: Color = FG if b == fight.target and fmod(clock, 0.5) < 0.25 else RED
			draw_colored_polygon(PackedVector2Array([q2 + Vector2(0, -11), q2 + Vector2(10, 8), q2 + Vector2(-10, 8)]), tone2)
	# The craft.
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(11, 12), c + Vector2(0, 6), c + Vector2(-11, 12)]), FG)
	# Read-outs on the right.
	var x := c.x + R + 30.0
	var w := size.x - x - 16.0
	_label_value(Vector2(x, 26), w, "RANGE", _dist(reach), CYAN)
	_label_value(Vector2(x, 118), w, "HDG", "%03d" % craft.heading(), FG)
	if not nav.is_empty():
		_label_value(Vector2(x, 210), w, str(nav["name"]).left(9), _dist(_flat_dist(nav["pos"])), AMBER)
	elif fight != null and not fight.bogeys.is_empty():
		_label_value(Vector2(x, 210), w, "CONTACTS", str(fight.bogeys.size()), RED)
	if Game.has_parcel and Game.parcel_clock > 0.0:
		_t(MONO, Vector2(x, size.y - 14.0), "XPR %d" % int(Game.parcel_clock), 26, AMBER)


func _scope(p: Vector3, xf: Transform2D, c: Vector2, rim: float) -> Vector2:
	var q := xf * Vector2(p.x, p.z)
	var d := q - c
	return c + d.limit_length(rim)


func _label_value(pos: Vector2, w: float, label: String, value: String, tone: Color) -> void:
	_t(MONO, pos + Vector2(0, 22), label, 24, MUTE)
	_t(HEAD, pos + Vector2(0, 72), value, 46, tone)
	draw_line(pos + Vector2(0, 86), pos + Vector2(w, 86), LINE, 2.0)


# --- the status screen (right) -------------------------------------------------------------

func _status_screen() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var fight = craft.world.combat
	var a = fight.airframe(craft) if fight != null else null
	# The craft from above with its pods: rings while they roll as wheels, filled while they lift.
	var c := Vector2(120, size.y * 0.5 + 6.0)
	var hull := [Vector2(0, -76), Vector2(26, -30), Vector2(30, 40), Vector2(16, 72), Vector2(-16, 72), Vector2(-30, 40), Vector2(-26, -30)]
	var pts := PackedVector2Array()
	for p in hull:
		pts.append(c + p)
	var tone := CYAN
	if a != null and a.hull < a.hull_max * 0.3:
		tone = RED
	draw_colored_polygon(pts, Color(tone, 0.14))
	pts.append(pts[0])
	draw_polyline(pts, tone, 3.0, true)
	draw_line(c + Vector2(-14, -34), c + Vector2(14, -34), Color(tone, 0.5), 2.0)
	var lifting: bool = craft.fold < 0.5
	var marks: Array = []   # the craft's own pods, placed from where they sit (+x is the left wing, +z the nose)
	var k := 150.0 / maxf(float(craft._length), 1.0)
	for pod: Node3D in craft.pods:
		marks.append(Vector2(clampf(-pod.position.x * k, -96.0, 96.0), clampf(-(pod.position.z - (float(craft._nose_z) - float(craft._length) / 2.0)) * k, -70.0, 70.0)))
	if marks.is_empty():
		marks = [Vector2(-54, -40), Vector2(54, -40), Vector2(-58, 46), Vector2(58, 46)]
	for o in marks:
		if lifting:
			draw_circle(c + o, 15.0, Color(CYAN, 0.25))
			draw_circle(c + o, 10.0, CYAN)
		else:
			draw_arc(c + o, 13.0, 0.0, TAU, 32, CYAN, 3.0, true)
	var thrust: float = clampf(absf(craft.speed) / maxf(craft.max_speed, 1.0), 0.0, 1.0)
	if craft.jet.mode == "jet":
		thrust = clampf(craft.jet.speed / float(craft.jet.tune["max"]), 0.0, 1.0)
	if thrust > 0.05:
		var tail := c + Vector2(0, 74)
		draw_polygon(PackedVector2Array([tail + Vector2(-12, 0), tail + Vector2(12, 0), tail + Vector2(0, 10 + thrust * 40)]),
			PackedColorArray([AMBER, AMBER, Color(AMBER, 0.0)]))
	# The numbers that matter, in rows.
	var x := 250.0
	var w := size.x - x - 20.0
	var rows: Array = []
	if a != null:
		rows.append(["HULL", a.hull / a.hull_max, RED if a.hull < a.hull_max * 0.3 else CYAN])
		if a.shield_max > 0.0:
			rows.append(["SHLD", a.shield / a.shield_max, CYAN])
	rows.append(["BOOST", craft.jet.fuel, MAGENTA if craft.jet.boost_lock else AMBER])
	rows.append(["THR", thrust, CYAN])
	var y := 20.0
	for r in rows:
		_t(MONO, Vector2(x, y + 26), r[0], 24, MUTE)
		_t(HEAD, Vector2(x, y + 28), "%d" % int(round(clampf(r[1], 0.0, 1.0) * 100.0)), 30, FG, HORIZONTAL_ALIGNMENT_RIGHT, w)
		_meter(Rect2(Vector2(x, y + 38), Vector2(w, 16)), r[1], r[2], 12)
		y += 66.0
	if a != null:
		var m = a.mount
		_t(MONO, Vector2(x, size.y - 16), "MSL", 24, MUTE)
		_t(HEAD, Vector2(x + 62, size.y - 14), str(int(m.ammo.get("missile", 0))), 36, AMBER)
		_t(MONO, Vector2(x + 140, size.y - 16), "FLR", 24, MUTE)
		_t(HEAD, Vector2(x + 202, size.y - 14), str(int(m.ammo.get("flare", 0))), 36, AMBER)


# --- the centre screen ---------------------------------------------------------------------

func _centre_screen() -> void:
	var W := size.x
	var H := size.y
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	# Top band: the craft's name and its mode.
	draw_rect(Rect2(0, 0, W, 62), PANEL)
	draw_line(Vector2(0, 62), Vector2(W, 62), LINE2, 2.0)
	_t(HEAD, Vector2(22, 46), str(craft.title), 36, MAGENTA)
	var mode := "JET" if craft.jet.mode == "jet" else "HOVER"
	var tone := CYAN
	if craft.jet.mode == "down":
		mode = "DOWN"
		tone = RED
	var tw := MONO.get_string_size(mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 30.0
	draw_colored_polygon(PackedVector2Array([Vector2(W - 20 - tw, 12), Vector2(W - 20, 12), Vector2(W - 28, 50), Vector2(W - 20 - tw, 50)]), tone)
	_t(MONO, Vector2(W - 20 - tw + 13, 42), mode, 30, BG)
	# Attitude in the middle, speed on the left, height on the right.
	_attitude(Vector2(W / 2.0, 222), 128.0)
	var vs: float = craft.vy if craft.jet.mode != "jet" else craft.velocity.y
	_side_value(Vector2(18, 96), "KM/H", str(craft.kmh()), FG)
	_side_value(Vector2(18, 226), "V/S", "%+d" % int(round(vs)), GREEN if vs >= 0.0 else AMBER)
	_side_value(Vector2(W - 158, 96), "ALT", str(craft.altitude()), FG)
	var low: bool = clearance < SINK_WARN and vs < -3.0 and not craft.is_on_floor()
	_side_value(Vector2(W - 158, 226), "GND", "---" if clearance > 400.0 else str(int(clearance)), RED if low else FG)
	# Annunciators: labelled lamps.
	var isle = craft.world.island
	var edge := Vector2(craft.global_position.x - isle.centre.x, craft.global_position.z - isle.centre.z).length()
	var blink := fmod(clock, 0.5) < 0.3
	var fight = craft.world.combat
	var lamps := [
		["SINK", low, RED],
		["CEIL", craft.global_position.y >= craft.CEILING - 12.0, MAGENTA],
		["EDGE", edge > isle.AIRSPACE - 80.0, AMBER],
		["LIFT", craft.fold < 0.5, CYAN],
		["XPR", Game.has_parcel and Game.parcel_clock > 0.0, GREEN],
		["MSL", fight != null and fight.warnings().x > 0, RED],
	]
	var lw := (W - 40.0 - 5.0 * 8.0) / 6.0
	for i in lamps.size():
		var r := Rect2(Vector2(20.0 + float(i) * (lw + 8.0), 362), Vector2(lw, 44))
		var on: bool = lamps[i][1]
		var flashing: bool = on and i in [0, 1, 2, 5]
		var lit: bool = on and (blink or not flashing)
		var c: Color = lamps[i][2]
		draw_rect(r, Color(c, 0.85) if lit else Color(c, 0.08))
		draw_rect(r, Color(c, 0.6 if on else 0.25), false, 2.0)
		_t(MONO, Vector2(r.position.x, r.end.y - 12), lamps[i][0], 24, BG if lit else Color(c, 0.55), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# Status plate.
	var status := _status()
	draw_rect(Rect2(0, H - 58, W, 58), PANEL)
	draw_line(Vector2(0, H - 58), Vector2(W, H - 58), LINE2, 2.0)
	_t(MONO, Vector2(0, H - 18), status[0], 28, status[1], HORIZONTAL_ALIGNMENT_CENTER, W)


func _side_value(pos: Vector2, label: String, value: String, tone: Color) -> void:
	_t(MONO, pos + Vector2(0, 26), label, 24, MUTE)
	_t(HEAD, pos + Vector2(0, 80), value, 50, tone)


func _status() -> Array:
	if craft.jet.mode == "down":
		return ["SYSTEMS DOWN", RED]
	if craft.can_exit():
		return ["LANDED  %s OUT" % Game.prompt_key("interact").to_upper(), GREEN]
	if craft.global_position.y >= craft.CEILING - 1.0:
		return ["CEILING", MAGENTA]
	if craft.is_on_floor():
		return ["%s LIFT OFF" % Game.prompt_key("hover_up").to_upper(), CYAN]
	if craft.jet.mode == "jet":
		return ["%s HOVER" % Game.prompt_key("fly_mode").to_upper(), GREEN]
	return ["%s JET" % Game.prompt_key("fly_mode").to_upper(), CYAN]


## The attitude ball: sky over ground, turning with bank and sliding with pitch; a bank scale over it.
func _attitude(c: Vector2, r: float) -> void:
	var roll: float = -craft.bank()
	var shift: float = rad_to_deg(craft.pitch()) * r / 45.0    # 45 degrees of pitch to the rim
	var n := Vector2(sin(roll), -cos(roll))                    # toward the sky side
	var d := Vector2(cos(roll), sin(roll))
	var disc := PackedVector2Array()
	for i in 72:
		var a := TAU * float(i) / 72.0
		disc.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(disc, SKY)
	var o := c + n * shift
	var ground := PackedVector2Array([o + d * 400.0, o - d * 400.0, o - d * 400.0 - n * 400.0, o + d * 400.0 - n * 400.0])
	for piece in Geometry2D.intersect_polygons(disc, ground):
		draw_colored_polygon(piece, EARTH)
	for step in [-2, -1, 1, 2]:
		var q := o + n * float(step) * r * 10.0 / 45.0
		var reach := 26.0 if absi(step) == 1 else 40.0
		if (q - c).length() < r - 12.0:
			draw_line(q - d * reach, q + d * reach, Color(1, 1, 1, 0.55), 2.0, true)
	if absf(shift) < r:
		var half := sqrt(r * r - shift * shift)
		draw_line(o - d * half, o + d * half, Color.WHITE, 3.0, true)
	draw_arc(c, r, 0.0, TAU, 96, LINE2, 4.0, true)
	# Bank scale: ticks at 0, 10, 20, 30, 45, 60 each side over the top; the pointer turns with the roll.
	for deg in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]:
		var a2 := deg_to_rad(float(deg) - 90.0)
		var long: bool = deg % 30 == 0
		draw_line(c + Vector2(cos(a2), sin(a2)) * (r + 4.0), c + Vector2(cos(a2), sin(a2)) * (r + (18.0 if long else 11.0)), FG, 2.0, true)
	var pa := roll - PI / 2.0
	var tip := c + Vector2(cos(pa), sin(pa)) * (r - 2.0)
	var side := Vector2(-sin(pa), cos(pa))
	var back := tip - Vector2(cos(pa), sin(pa)) * 16.0
	draw_colored_polygon(PackedVector2Array([tip, back + side * 9.0, back - side * 9.0]), AMBER)
	# The fixed wings mark.
	draw_line(c + Vector2(-58, 0), c + Vector2(-20, 0), AMBER, 5.0)
	draw_line(c + Vector2(-20, 0), c + Vector2(-20, 10), AMBER, 5.0)
	draw_line(c + Vector2(20, 0), c + Vector2(58, 0), AMBER, 5.0)
	draw_line(c + Vector2(20, 0), c + Vector2(20, 10), AMBER, 5.0)
	draw_circle(c, 5.0, AMBER)
