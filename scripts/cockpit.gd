extends Control
## The pilot's view, drawn as chunky pixel art at the game's own 320 x 240:
## an all-glass canopy in a slim geodesic frame, a physical dashboard with two green CRTs (radar on the left,
## craft status on the right), an attitude ball, four round gauges, warning
## lamps, buttons and levers, and a green head-up display on the glass.
## flight_hud.gd hosts this inside a low-resolution viewport so every line and
## needle lands on the same fat pixels as the 3D view.
## The fixed parts are painted once into a texture; everything that moves is
## drawn each frame on top. Text uses the 3 x 5 pixel font below.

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
const PER_DEGREE := 240.0 / 78.0   # pixels per degree in the cockpit camera's view

const RADAR := Vector2i(62, 200)
const STATUS := Vector2i(258, 200)
const BALL := Vector2i(160, 199)
const GAUGES := [Vector2i(124, 187), Vector2i(124, 212), Vector2i(196, 187), Vector2i(196, 212)]

## 3 x 5 font: each glyph is five rows of three bits, top row first.
const FONT := {
	"0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 7, 1, 7], "4": [5, 5, 7, 1, 1],
	"5": [7, 4, 7, 1, 7], "6": [7, 4, 7, 5, 7], "7": [7, 1, 1, 2, 2], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7],
	"A": [7, 5, 7, 5, 5], "B": [6, 5, 6, 5, 6], "C": [7, 4, 4, 4, 7], "D": [6, 5, 5, 5, 6], "E": [7, 4, 6, 4, 7],
	"F": [7, 4, 6, 4, 4], "G": [7, 4, 5, 5, 7], "H": [5, 5, 7, 5, 5], "I": [7, 2, 2, 2, 7], "J": [1, 1, 1, 5, 7],
	"K": [5, 5, 6, 5, 5], "L": [4, 4, 4, 4, 7], "M": [5, 7, 7, 5, 5], "N": [6, 5, 5, 5, 5], "O": [7, 5, 5, 5, 7],
	"P": [7, 5, 7, 4, 4], "Q": [7, 5, 5, 7, 1], "R": [7, 5, 6, 5, 5], "S": [7, 4, 7, 1, 7], "T": [7, 2, 2, 2, 2],
	"U": [5, 5, 5, 5, 7], "V": [5, 5, 5, 5, 2], "W": [5, 5, 7, 7, 5], "X": [5, 5, 2, 5, 5], "Y": [5, 5, 2, 2, 2],
	"Z": [7, 1, 2, 4, 7], ":": [0, 2, 0, 2, 0], "-": [0, 0, 7, 0, 0], "+": [0, 2, 7, 2, 0], ".": [0, 0, 0, 0, 2],
	"/": [1, 1, 2, 4, 4], "%": [5, 1, 2, 4, 5], " ": [0, 0, 0, 0, 0],
}

var craft = null
var clearance := 999.0
var clock := 0.0
var art: ImageTexture


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	art = _paint()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		clock += delta
		queue_redraw()


# --- the fixed artwork -------------------------------------------------------------

func _paint() -> ImageTexture:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 808

	# Canopy: all glass, held in a slim geodesic frame. Two rings of nodes, an
	# outer one mostly at the edge of view and an inner one, joined in triangles.
	var mid := Vector2(159.5, 178.0)
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for i in 6:
		var a := deg_to_rad(36.0 * float(i))
		outer.append(mid + Vector2(cos(a), -sin(a)) * 172.0)
	for i in 5:
		var a := deg_to_rad(18.0 + 36.0 * float(i))
		inner.append(mid + Vector2(cos(a), -sin(a)) * 118.0)
	for i in 5:
		_strut(img, outer[i], outer[i + 1])
		_strut(img, outer[i], inner[i])
		_strut(img, outer[i + 1], inner[i])
		if i < 4:
			_strut(img, inner[i], inner[i + 1])
	# The inner ring's feet come down to the cowl.
	_strut(img, inner[0], Vector2(292, 170))
	_strut(img, inner[4], Vector2(27, 170))
	for node in inner + outer:
		_node(img, int(node.x), int(node.y))
	# A lamp on the top bar.
	_rect(img, 151, 11, 18, 6, PANEL_LO)
	_rect(img, 153, 12, 14, 4, AMBER)
	_rect(img, 153, 12, 14, 1, AMBER.lightened(0.35))

	# Dashboard: a cowl that rises in the middle.
	for x in W:
		var d := absf(float(x) - 159.5)
		var top := 170
		if d < 54.0:
			top = 160
		elif d < 78.0:
			top = 160 + int((d - 54.0) / 24.0 * 10.0)
		for y in range(top, H):
			var c := PANEL
			if y == top:
				c = PANEL_HI
			elif y == top + 1:
				c = PANEL.lightened(0.1)
			elif y == top + 2:
				c = PANEL_LO
			elif rng.randf() < 0.02:
				c = PANEL.darkened(0.25)                       # wear
			img.set_pixel(x, y, c)

	# Warning lamp sockets along the cowl.
	for i in 5:
		_rect(img, 133 + i * 11, 164, 10, 6, PANEL_LO)
	# Screens.
	for cx in [RADAR.x, STATUS.x]:
		_rect(img, cx - 43, 176, 86, 49, PANEL_LO)
		_rect(img, cx - 42, 177, 84, 47, PANEL_HI)
		_rect(img, cx - 40, 179, 80, 43, PANEL_LO)
		_rect(img, cx - 39, 180, 78, 41, CRT)
		for y in range(180, 221, 2):
			_rect(img, cx - 39, y, 78, 1, CRT.darkened(0.35))  # scanlines
		for i in 6:
			_rect(img, cx - 36 + i * 13, 227, 8, 3, PANEL_HI if i % 3 else AMBER)
	# Centre instrument bay.
	_rect(img, 108, 174, 104, 53, PANEL_LO)
	_rect(img, 109, 175, 102, 51, PANEL.darkened(0.3))
	for c in [Vector2i(110, 176), Vector2i(209, 176), Vector2i(110, 224), Vector2i(209, 224)]:
		img.set_pixel(c.x, c.y, PANEL_HI)                      # screws
	_disc(img, BALL.x, BALL.y, 25, PANEL_HI)
	_disc(img, BALL.x, BALL.y, 23, PANEL_LO)
	_rect(img, BALL.x - 2, BALL.y - 27, 5, 3, AMBER)          # top index
	for g in GAUGES:
		_disc(img, g.x, g.y, 11, PANEL_HI)
		_disc(img, g.x, g.y, 9, FACE)
		for t in 9:
			var a := deg_to_rad(135.0 + 270.0 * float(t) / 8.0)
			img.set_pixel(g.x + int(round(cos(a) * 8.0)), g.y + int(round(sin(a) * 8.0)), PANEL_HI)
	var names := ["SPD", "V/S", "ALT", "GND"]
	for i in GAUGES.size():   # each gauge is named in the gap at the bottom of its scale
		_text_img(img, GAUGES[i].x - 5, GAUGES[i].y + 4, names[i], PANEL_HI.darkened(0.25))
	# Button columns either side.
	for x in [5, 307]:
		var tones := [PANEL_HI, AMBER, YELLOW, PANEL_HI]
		for i in 4:
			_rect(img, x - 1, 180 + i * 13, 10, 9, PANEL_LO)
			_rect(img, x, 181 + i * 13, 8, 6, tones[i])
			_rect(img, x, 181 + i * 13, 8, 1, (tones[i] as Color).lightened(0.3))
	# Lower strip: switch blocks, a name plate, levers and a knob.
	_rect(img, 0, 231, W, 9, PANEL.darkened(0.35))
	_rect(img, 0, 230, W, 1, PANEL_LO)
	for i in 7:
		_rect(img, 20 + i * 9, 233, 7, 5, [AMBER, AMBER, PANEL_HI, YELLOW, PANEL_HI, AMBER, PANEL_HI][i])
	_rect(img, 108, 232, 104, 8, PANEL_LO)
	for i in 4:
		_rect(img, 224 + i * 9, 231, 2, 8, PANEL_HI)
		_rect(img, 223 + i * 9, 230 + (i % 2) * 3, 4, 3, PANEL_HI.lightened(0.3))
	_disc(img, 272, 235, 4, AMBER)
	_disc(img, 271, 234, 1, AMBER.lightened(0.5))
	for i in 3:
		_rect(img, 284 + i * 9, 233, 7, 5, [PANEL_HI, AMBER, YELLOW][i])
	# Rivets along the cowl.
	for x in range(8, W, 16):
		if absf(float(x) - 160.0) > 82.0:
			img.set_pixel(x, 173, PANEL_HI)
	return ImageTexture.create_from_image(img)


## A thin frame member: two pixels wide, lit along one edge.
func _strut(img: Image, a: Vector2, b: Vector2) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	var steep := absf(b.y - a.y) > absf(b.x - a.x)
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(maxi(n, 1)))
		var x := int(round(p.x))
		var y := int(round(p.y))
		for k in 2:
			var px := x + (k if steep else 0)
			var py := y + (0 if steep else k)
			if px >= 0 and px < W and py >= 0 and py < 172:
				img.set_pixel(px, py, PANEL_HI if k == 0 else PANEL_LO)


## A joint where frame members meet.
func _node(img: Image, x: int, y: int) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if absi(dx) + absi(dy) > 3:
				continue
			var px := x + dx
			var py := y + dy
			if px >= 0 and px < W and py >= 0 and py < 172:
				img.set_pixel(px, py, AMBER if absi(dx) + absi(dy) <= 1 else PANEL)


func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r + r / 2:
				img.set_pixel(cx + x, cy + y, c)


func _text_img(img: Image, x: int, y: int, text: String, c: Color) -> void:
	for i in text.length():
		var rows: Array = FONT.get(text[i], FONT[" "])
		for row in 5:
			for bit in 3:
				if int(rows[row]) & (4 >> bit):
					img.set_pixel(x + i * 4 + bit, y + row, c)


# --- the moving parts --------------------------------------------------------------

func _px(x: float, y: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), 1, 1), c)


func _line(a: Vector2, b: Vector2, c: Color) -> void:
	# Stepped by hand so every line is made of whole pixels.
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(maxi(n, 1)))
		_px(p.x + 0.5, p.y + 0.5, c)


func _text(x: float, y: float, text: String, c: Color, centred := false) -> void:
	var ox := floorf(x - (float(text.length() * 4 - 1) / 2.0 if centred else 0.0))
	for i in text.length():
		var rows: Array = FONT.get(text[i], FONT[" "])
		for row in 5:
			for bit in 3:
				if int(rows[row]) & (4 >> bit):
					draw_rect(Rect2(ox + i * 4 + bit, floorf(y) + row, 1, 1), c)


func _ring(c: Vector2, r: float, colour: Color) -> void:
	var steps := int(r * 7.0)
	for i in steps:
		var a := TAU * float(i) / float(steps)
		_px(c.x + cos(a) * r + 0.5, c.y + sin(a) * r + 0.5, colour)


## Degrees from the nose to a point: negative is to the left.
func _bearing_to(p: Vector3) -> float:
	var bearing := rad_to_deg(atan2(p.x - craft.global_position.x, -(p.z - craft.global_position.z)))
	return wrapf(bearing - float(craft.heading()), -180.0, 180.0)


func _draw() -> void:
	if craft == null:
		return
	# The low-resolution viewport is 320 x 240 at the default window size; scale if it is not.
	draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(W, H))
	_glass()
	_combat_glass()
	draw_texture(art, Vector2.ZERO)
	_lamps()
	_radar()
	_status_screen()
	_ball()
	_gauges()
	_plate()


## Head-up display on the glass, all in one green.
func _glass() -> void:
	var c := Vector2(160, 120)
	var roll: float = -craft.bank()
	var nose: float = rad_to_deg(craft.pitch())
	var dir := Vector2(cos(roll), sin(roll))
	var up := Vector2(sin(roll), -cos(roll))
	var horizon := c + up * (nose * PER_DEGREE)
	# Horizon and two ladder rungs either side of it.
	for step in [-2, -1, 0, 1, 2]:
		var mid: Vector2 = horizon + up * (float(step) * 10.0 * PER_DEGREE)
		if (mid - c).length() > 60.0:
			continue
		var inner := 14.0 if step == 0 else 6.0
		var outer := 44.0 if step == 0 else 16.0
		_line(mid - dir * outer, mid - dir * inner, GREEN)
		_line(mid + dir * inner, mid + dir * outer, GREEN)
		if step != 0:
			var tick := up * (-2.0 if step > 0 else 2.0)
			_line(mid - dir * outer, mid - dir * outer + tick, GREEN)
			_line(mid + dir * outer, mid + dir * outer + tick, GREEN)
	# Reticle: corner brackets and a cross.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_line(c + Vector2(sx * 7, sy * 7), c + Vector2(sx * 7, sy * 4), GREEN)
			_line(c + Vector2(sx * 7, sy * 7), c + Vector2(sx * 4, sy * 7), GREEN)
	_line(c + Vector2(-2, 0), c + Vector2(2, 0), Color.WHITE)
	_line(c + Vector2(0, -2), c + Vector2(0, 2), Color.WHITE)

	# Speed ladder on the left, altitude on the right: ticks slide past a pointer.
	_ladder(104.0, float(craft.kmh()), true)
	_ladder(216.0, float(craft.altitude()), false)

	# Heading scale along the bottom of the glass.
	var hdg: int = craft.heading()
	_line(Vector2(128, 150), Vector2(192, 150), GREEN)
	for step in range(-4, 5):
		var mark := int(round(float(hdg) / 10.0)) * 10 + step * 10
		var x := 160.0 + float(mark - hdg) * 0.8
		if x < 128.0 or x > 192.0:
			continue
		_line(Vector2(x, 150), Vector2(x, 147 if posmod(mark, 30) == 0 else 148), GREEN)
	_text(160, 139, "%03d" % hdg, GREEN, true)
	_line(Vector2(160, 152), Vector2(158, 155), GREEN)
	_line(Vector2(160, 152), Vector2(162, 155), GREEN)
	_line(Vector2(158, 155), Vector2(162, 155), GREEN)

	# Delivery target: a diamond where it is, or an arrow at the edge of the glass.
	var world = craft.world
	if world != null and world.target_drop != null and Game.has_parcel:
		var p: Vector3 = world.target_drop.global_position
		var rel := _bearing_to(p)
		var dist := Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()
		var at := Vector2(160.0 + signf(rel) * 96.0, 96.0)
		if absf(rel) < 40.0:
			var rise: float = rad_to_deg(atan2(p.y - craft.global_position.y - 1.0, maxf(dist, 1.0))) - nose
			at = Vector2(160.0 + tan(deg_to_rad(rel)) / tan(deg_to_rad(47.2)) * 160.0,
				clampf(120.0 - tan(deg_to_rad(clampf(rise, -38.0, 38.0))) / tan(deg_to_rad(39.0)) * 120.0, 34.0, 132.0))
			for k in 4:
				var a := Vector2(0, -5).rotated(TAU * float(k) / 4.0)
				_line(at + a, at + a.rotated(TAU / 4.0), AMBER)
		else:
			var d := signf(rel)
			_line(at + Vector2(d * 5, 0), at + Vector2(-d * 3, -4), AMBER)
			_line(at + Vector2(d * 5, 0), at + Vector2(-d * 3, 4), AMBER)
			_line(at + Vector2(-d * 3, -4), at + Vector2(-d * 3, 4), AMBER)
		_text(at.x, at.y + 8.0, "%dM" % int(dist), AMBER, true)


## Combat on the glass: target box, lock diamond, lead pipper, an edge arrow to an off-screen
## target, the weapons and armour line, warnings and the kill tick. All whole pixels.
func _combat_glass() -> void:
	var fight = craft.world.combat
	if fight == null or craft.is_on_floor():
		return
	var a = fight.airframe(craft)
	var m = a.mount
	var blink := fmod(clock, 0.4) < 0.24
	# Armour and weapons, top left of the glass; mode top right.
	_text(58, 40, "HUL", GREEN_DIM)
	_pip_bar(72, 40, a.hull / a.hull_max, RED if a.hull < a.hull_max * 0.3 else GREEN)
	_text(58, 47, "SHD", GREEN_DIM)
	_pip_bar(72, 47, a.shield / maxf(a.shield_max, 1.0), CYAN)
	_text(58, 54, "GUN", RED if m.jammed else GREEN_DIM)
	_pip_bar(72, 54, m.heat, RED if m.jammed else AMBER)
	_text(58, 61, "BST", GREEN_DIM)
	_pip_bar(72, 61, craft.jet.fuel, MAGENTA if craft.jet.boost_lock else GREEN)
	_text(58, 68, "M%d F%d" % [int(m.ammo.get("missile", 0)), int(m.ammo.get("flare", 0))], AMBER)
	_text(250, 40, "JET" if craft.jet.mode == "jet" else "HVR", GREEN)
	if a.flash > 0.0:
		_text(250, 47, "HIT", RED)
	var warn: Vector2 = fight.warnings()
	if warn.x > 0 and blink:
		_text(160, 76, "MISSILE", RED, true)
	elif warn.x == 0 and warn.y > 0.5:
		_text(160, 76, "LOCKED ON", AMBER, true)
	if fight.splash_clock > 0.0:
		_text(160, 84, fight.splash, GREEN, true)
	var eye: Camera3D = craft.cockpit_cam
	for b in fight.bogeys:
		if b == fight.target or eye.is_position_behind(b.global_position):
			continue
		var q := eye.unproject_position(b.global_position)
		_line(q + Vector2(-2, 2), q + Vector2(0, -2), AMBER)
		_line(q + Vector2(0, -2), q + Vector2(2, 2), AMBER)
		_line(q + Vector2(-2, 2), q + Vector2(2, 2), AMBER)
	var t = fight.target
	if t == null or not is_instance_valid(t):
		return
	var dist: float = t.global_position.distance_to(craft.global_position)
	var on := not eye.is_position_behind(t.global_position)
	var p := eye.unproject_position(t.global_position) if on else Vector2.ZERO
	if not on or not Rect2(30, 30, 260, 128).has_point(p):
		var local: Vector3 = eye.global_transform.basis.inverse() * (t.global_position - eye.global_position)
		var d := Vector2(local.x, -local.y).normalized()
		var tip := Vector2(160, 96) + Vector2(d.x * 96.0, d.y * 52.0)
		var side := Vector2(-d.y, d.x)
		_line(tip + d * 4.0, tip + side * 3.0, MAGENTA)
		_line(tip + d * 4.0, tip - side * 3.0, MAGENTA)
		_line(tip + side * 3.0, tip - side * 3.0, MAGENTA)
		_text(tip.x, tip.y + 6.0, "%d" % int(dist), MAGENTA, true)
		return
	var tone: Color = MAGENTA if fight.locked else AMBER
	var half := clampf(220.0 / maxf(dist, 1.0), 4.0, 14.0)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner: Vector2 = p + Vector2(sx, sy) * half
			_line(corner, corner - Vector2(sx * 2.0, 0), tone)
			_line(corner, corner - Vector2(0, sy * 2.0), tone)
	_text(p.x + half + 2.0, p.y - half, "%d" % int(dist), tone)
	_pip_bar(int(p.x - 6.0), int(p.y + half + 2.0), t.hp / float(t.spec["hp"]), tone, 3)
	if fight.lock > 0.0:
		var share: float = clampf(fight.lock / float(fight.weapons.WEAPONS["missile"]["lock_time"]), 0.0, 1.0)
		var r := roundf(lerpf(half * 2.6, half * 1.4, share))
		for k in 4:
			var v := Vector2(0, -r).rotated(TAU * float(k) / 4.0)
			_line(p + v, p + v.rotated(TAU / 4.0), tone)
		if fight.locked:
			_text(p.x, p.y + r + 2.0, "LOCK", MAGENTA, true)
	var lead: Vector3 = fight.lead_point()
	if lead != Vector3.INF and dist < 900.0 and not eye.is_position_behind(lead):
		var q := eye.unproject_position(lead)
		_ring(q, 3.0, GREEN)
		_px(q.x, q.y, GREEN)


## A bar of four three-pixel pips (or `pips` of them), filled to `value`.
func _pip_bar(x: int, y: int, value: float, c: Color, pips := 4) -> void:
	var lit := int(ceil(clampf(value, 0.0, 1.0) * float(pips) - 0.01))
	for i in pips:
		draw_rect(Rect2(x + i * 4, y + 1, 3, 3), c if i < lit else GREEN_DIM.darkened(0.5))


func _ladder(x: float, value: float, left: bool) -> void:
	var s := -1.0 if left else 1.0
	_line(Vector2(x, 90), Vector2(x, 150), GREEN)
	var mark := int(floor((value - 30.0) / 10.0)) * 10
	while float(mark) <= value + 30.0:
		var y := 120.0 - (float(mark) - value)
		if mark >= 0 and y >= 90.0 and y <= 150.0:
			_line(Vector2(x, y), Vector2(x + s * (4.0 if mark % 50 == 0 else 2.0), y), GREEN)
		mark += 10
	# Pointer, and the number.
	_line(Vector2(x - s * 2.0, 120), Vector2(x - s * 6.0, 117), GREEN)
	_line(Vector2(x - s * 2.0, 120), Vector2(x - s * 6.0, 123), GREEN)
	_line(Vector2(x - s * 6.0, 117), Vector2(x - s * 6.0, 123), GREEN)
	_text(x + s * 2.0 + (-12.0 if left else 0.0), 153, "%d" % int(value), GREEN)   # under the ladder, clear of the frame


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
	if fight != null and fight.warnings().x > 0 and blink:
		draw_rect(Rect2(5, 181, 8, 6), RED)                          # missile warning, top left button
		draw_rect(Rect2(5, 181, 8, 1), RED.lightened(0.4))
	for i in lamps.size():
		var tone: Color = lamps[i][1]
		draw_rect(Rect2(134 + i * 11, 165, 8, 4), tone if lamps[i][0] else tone.darkened(0.78))
		if lamps[i][0]:
			draw_rect(Rect2(134 + i * 11, 165, 8, 1), tone.lightened(0.4))


## Left screen: the scope. The craft at the centre, nose up; home, the Spire and
## the delivery target as blips, held on the rim when out of range.
func _radar() -> void:
	var c := Vector2(RADAR)
	for r in [6.0, 12.0, 18.0]:
		_ring(c, r, GREEN_DIM)
	_line(c - Vector2(18, 0), c + Vector2(18, 0), GREEN_DIM)
	_line(c - Vector2(0, 18), c + Vector2(0, 18), GREEN_DIM)
	var sweep := clock * 2.4
	_line(c, c + Vector2(cos(sweep), sin(sweep)) * 18.0, GREEN)
	_line(c, c + Vector2(cos(sweep - 0.12), sin(sweep - 0.12)) * 18.0, GREEN_DIM)
	var north := deg_to_rad(-90.0 - float(craft.heading()))
	_text(c.x + cos(north) * 15.0, c.y + sin(north) * 15.0 - 2.0, "N", AMBER, true)
	_line(c + Vector2(0, -2), c + Vector2(-2, 2), Color.WHITE)
	_line(c + Vector2(0, -2), c + Vector2(2, 2), Color.WHITE)

	var world = craft.world
	var fight = world.combat
	var reach := COMBAT_RANGE if fight != null and not fight.bogeys.is_empty() else RADAR_RANGE
	var blips: Array = [[world.APT + Vector3(12.5, 0, 0), CYAN], [Vector3(126, 0, 126), MAGENTA]]
	if world.target_drop != null and Game.has_parcel:
		blips.append([world.target_drop.global_position, AMBER])
	if fight != null:
		for b in fight.bogeys:
			blips.append([b.global_position, Color.WHITE if b == fight.target and fmod(clock, 0.5) < 0.25 else HOSTILE])
	for b in blips:
		var p: Vector3 = b[0]
		var dist := Vector2(p.x - craft.global_position.x, p.z - craft.global_position.z).length()
		var a := deg_to_rad(_bearing_to(p) - 90.0)
		var at := c + Vector2(cos(a), sin(a)) * minf(dist / reach, 1.0) * 17.0
		var tone: Color = b[1]
		if tone == AMBER and fmod(clock, 0.5) < 0.25:
			tone = Color.WHITE
		if tone == HOSTILE or tone == Color.WHITE and b[0] != Vector3(126, 0, 126):
			draw_rect(Rect2(floorf(at.x) - 1, floorf(at.y), 3, 1), tone)     # hostiles: a small cross
			draw_rect(Rect2(floorf(at.x), floorf(at.y) - 1, 1, 3), tone)
		else:
			draw_rect(Rect2(floorf(at.x) - 1, floorf(at.y) - 1, 3, 3), tone)
	# Read-outs down the sides of the screen.
	_text(26, 183, "RNG", GREEN_DIM)
	_text(26, 190, "%d" % int(reach), GREEN)
	_text(84, 183, "HDG", GREEN_DIM)
	_text(84, 190, "%03d" % craft.heading(), GREEN)
	if world.target_drop != null and Game.has_parcel:
		var t: Vector3 = world.target_drop.global_position
		_text(26, 208, "TGT", GREEN_DIM)
		_text(26, 214, "%d" % int(Vector2(t.x - craft.global_position.x, t.z - craft.global_position.z).length()), AMBER)
		_text(84, 208, "XPR", GREEN_DIM)
		_text(84, 214, "%d" % int(Game.parcel_clock), GREEN if Game.parcel_clock > 0.0 else GREEN_DIM)


## Right screen: the craft from above with its pods, and the numbers that matter.
func _status_screen() -> void:
	var c := Vector2(STATUS) + Vector2(-8, 1)
	# Hull outline: a dart.
	var hull := [Vector2(0, -15), Vector2(5, -6), Vector2(6, 8), Vector2(3, 14), Vector2(-3, 14), Vector2(-6, 8), Vector2(-5, -6)]
	for i in hull.size():
		_line(c + hull[i], c + hull[(i + 1) % hull.size()], GREEN)
	_line(c + Vector2(-2, -7), c + Vector2(2, -7), GREEN_DIM)
	_line(c + Vector2(-3, 0), c + Vector2(3, 0), GREEN_DIM)
	# Four pods: hollow when rolling as wheels, solid when lifting.
	var lifting: bool = craft.fold < 0.5
	for s in [Vector2(-10, -8), Vector2(10, -8), Vector2(-11, 9), Vector2(11, 9)]:
		var p: Vector2 = c + s
		if lifting:
			draw_rect(Rect2(p.x - 2, p.y - 2, 5, 5), GREEN if fmod(clock, 0.3) < 0.2 else GREEN_DIM)
		else:
			_ring(p, 2.0, GREEN)
	# Engine glow behind when under thrust.
	var thrust: float = clampf(absf(craft.speed) / craft.max_speed, 0.0, 1.0)
	for i in int(thrust * 5.0):
		draw_rect(Rect2(c.x - 2, c.y + 16 + i, 5, 1), AMBER if i % 2 == 0 else YELLOW)

	_text(222, 183, "ALT", GREEN_DIM)
	_text(222, 190, "%d" % craft.altitude(), GREEN)
	_text(222, 208, "SPD", GREEN_DIM)
	_text(222, 214, "%d" % craft.kmh(), GREEN)
	# Two bars on the right: thrust and height against the ceiling.
	_bar(278, thrust, "T")
	_bar(288, clampf(craft.global_position.y / craft.CEILING, 0.0, 1.0), "C")


func _bar(x: int, value: float, label: String) -> void:
	var lit := int(round(value * 12.0))
	for i in 12:
		draw_rect(Rect2(x, 216 - i * 3, 6, 2), GREEN if i < lit else GREEN_DIM.darkened(0.5))
	_text(x + 2, 182, label, GREEN_DIM)


## Attitude ball: sky over ground, turning with bank and sliding with pitch.
func _ball() -> void:
	var r := 21
	var roll: float = -craft.bank()
	var shift: float = rad_to_deg(craft.pitch()) * 0.9           # pixels the horizon moves
	var n := Vector2(sin(roll), -cos(roll))                        # points to the sky side
	for y in range(-r, r + 1):
		var half := int(sqrt(float(r * r - y * y)))
		for x in range(-half, half + 1):
			var side := Vector2(x, y).dot(n) - shift
			var tone := SKY if side > 0.0 else EARTH
			if absf(side) < 0.7:
				tone = Color.WHITE
			elif (x + y) % 2 == 0:
				tone = tone.darkened(0.12)                             # dither
			draw_rect(Rect2(BALL.x + x, BALL.y + y, 1, 1), tone)
	# Fixed wings mark.
	draw_rect(Rect2(BALL.x - 10, BALL.y, 7, 1), AMBER)
	draw_rect(Rect2(BALL.x + 4, BALL.y, 7, 1), AMBER)
	draw_rect(Rect2(BALL.x - 1, BALL.y - 1, 3, 3), AMBER)


func _gauges() -> void:
	var values := [
		clampf(float(craft.kmh()) / (craft.max_speed * 3.6), 0.0, 1.0),
		clampf(0.5 + craft.vy / craft.climb * 0.5, 0.0, 1.0),
		clampf(craft.global_position.y / craft.CEILING, 0.0, 1.0),
		clampf(clearance / 100.0, 0.0, 1.0),
	]
	for i in GAUGES.size():
		var c := Vector2(GAUGES[i])
		var a := deg_to_rad(135.0 + 270.0 * float(values[i]))
		_line(c, c + Vector2(cos(a), sin(a)) * 7.0, AMBER if i != 3 or clearance > 14.0 else RED)
		_px(c.x, c.y, Color.WHITE)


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
	_text(160, 234, status, tone, true)
	_text(66, 172, str(craft.title), MAGENTA, true)
