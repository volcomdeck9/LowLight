extends Control
## The cabin's decal sheet (sample, 30 Nov 2026): one 1024 x 1024 page drawn once into a SubViewport and shared
## by every cabin. cabin.gd lays thin plates over the cabin's surfaces and maps each to a region here
## (`REGIONS`, in pixels). All marks and names are the game's own inventions.

const BG := Color("04050b")
const CYAN := Color("4fd6e8")
const AMBER := Color("f2b441")
const MAGENTA := Color("ff3d9a")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")

const REGIONS := {
	"carbon": Rect2(0, 0, 512, 128),
	"badge": Rect2(512, 0, 512, 128),
	"switches": Rect2(0, 128, 512, 64),
	"chevron": Rect2(512, 128, 256, 170),
	"warning": Rect2(768, 128, 256, 128),
	"mat": Rect2(0, 320, 344, 512),
	"pedal": Rect2(344, 320, 128, 128),
	"grille": Rect2(480, 320, 256, 256),
	"window": Rect2(736, 320, 256, 96),
	"emblem": Rect2(736, 416, 128, 96),
	"plate": Rect2(480, 600, 512, 96),
}

## Car names on badges: each cabin registers its title (`badge`) before the sheet is drawn; slots of 256 x 64
## from y = 704, four to a row.
static var names: Array = []

var head := preload("res://fonts/ChakraPetch-SemiBold.ttf")
var mono := preload("res://fonts/IBMPlexMono-Medium.ttf")


static func badge(title: String) -> String:
	if not names.has(title):
		names.append(title)
	return "badge:%d" % names.find(title)


static func region(name: String) -> Rect2:
	if name.begins_with("badge:"):
		var i := int(name.substr(6))
		return Rect2(256 * (i % 4), 704 + 64 * (i / 4), 256, 64)
	return REGIONS[name]


static func uv(name: String) -> Rect2:
	var r: Rect2 = region(name)
	return Rect2(r.position / 1024.0, r.size / 1024.0)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1024, 1024), Color(0.08, 0.08, 0.09))
	_carbon(REGIONS["carbon"])
	for i in names.size():
		_badge(region("badge:%d" % i), str(names[i]))
	_switches(REGIONS["switches"])
	_chevron(REGIONS["chevron"])
	_warning(REGIONS["warning"])
	_mat(REGIONS["mat"])
	_pedal(REGIONS["pedal"])
	_grille(REGIONS["grille"])
	_window(REGIONS["window"])
	_emblem(REGIONS["emblem"])
	_plate(REGIONS["plate"])


## Twill weave: 2x2 cells, the light and dark tows offset each row.
func _carbon(r: Rect2) -> void:
	var c := 16.0
	for j in int(r.size.y / c):
		for i in int(r.size.x / c):
			var along := (i + j) % 4 < 2
			var cell := Rect2(r.position + Vector2(i * c, j * c), Vector2(c, c))
			draw_rect(cell, Color(0.11, 0.115, 0.13) if along else Color(0.05, 0.05, 0.06))
			if along:
				draw_rect(Rect2(cell.position + Vector2(0, 5), Vector2(c, 3)), Color(0.2, 0.21, 0.24))
			else:
				draw_rect(Rect2(cell.position + Vector2(5, 0), Vector2(3, c)), Color(0.12, 0.12, 0.14))
	draw_rect(r, Color(0.02, 0.02, 0.03), false, 4.0)


func _brushed(r: Rect2, base: Color) -> void:
	draw_rect(r, base)
	for k in int(r.size.y / 3.0):
		var t := float((k * 37) % 11) / 11.0
		draw_line(r.position + Vector2(0, k * 3 + 1), r.position + Vector2(r.size.x, k * 3 + 1), base.lightened(0.04 + 0.05 * t), 1.0)


func _badge(r: Rect2, title: String) -> void:
	_brushed(r, Color(0.07, 0.075, 0.09))
	var fs := 30 if title.length() <= 10 else 24
	draw_string(head, r.position + Vector2(0, 41), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, CYAN)
	draw_line(r.position + Vector2(60, 50), r.position + Vector2(196, 50), MAGENTA, 2.0)
	draw_rect(r.grow(-2), Color(0.25, 0.27, 0.32), false, 2.0)


func _switches(r: Rect2) -> void:
	draw_rect(r, BG)
	var labels := ["FAN", "DEF", "LMP", "HAZ"]
	for i in 4:
		var c := r.position + Vector2(64 + i * 128, 26)
		var col := FG
		match i:
			0:
				draw_arc(c, 12, 0, TAU, 20, col, 2.0)
				for k in 3:
					var a := TAU * k / 3.0
					draw_line(c, c + Vector2(cos(a), sin(a)) * 11, col, 3.0)
			1:
				for k in 3:
					var y := c.y - 9 + k * 9
					draw_polyline(PackedVector2Array([Vector2(c.x - 14, y), Vector2(c.x - 5, y - 4), Vector2(c.x + 5, y + 4), Vector2(c.x + 14, y)]), col, 2.0)
			2:
				draw_arc(c + Vector2(-4, 0), 10, PI / 2, PI * 1.5, 12, col, 2.5)
				for k in 3:
					draw_line(c + Vector2(4, -7 + k * 7), c + Vector2(16, -7 + k * 7), col, 2.0)
			3:
				col = Color(1.0, 0.3, 0.25)
				draw_polyline(PackedVector2Array([c + Vector2(0, -13), c + Vector2(14, 11), c + Vector2(-14, 11), c + Vector2(0, -13)]), col, 3.0)
		draw_string(mono, Vector2(c.x - 40, r.position.y + 58), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 80, 14, MUTE)


func _chevron(r: Rect2) -> void:
	draw_rect(r, Color(0.14, 0.135, 0.15))
	var c := r.get_center()
	for k in 2:
		var o := float(k) * 18.0
		var pts := PackedVector2Array([c + Vector2(-60, -40 + o), c + Vector2(0, 30 + o), c + Vector2(60, -40 + o)])
		for s in 2:
			var a: Vector2 = pts[s]
			var b: Vector2 = pts[s + 1]
			var n := int(a.distance_to(b) / 9.0)
			for i in n:
				if i % 2 == 0:
					draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), CYAN if k == 0 else MAGENTA, 3.0)


func _warning(r: Rect2) -> void:
	draw_rect(r, AMBER)
	for k in 6:
		var x := r.position.x + k * 22.0 - 30.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, r.end.y), Vector2(x + 11, r.end.y), Vector2(x + 41, r.position.y),
			Vector2(x + 30, r.position.y)]), Color(0.05, 0.05, 0.05))
	draw_rect(Rect2(r.position.x, r.position.y, 70, r.size.y), Color(0, 0, 0, 0))
	var bolt := r.position + Vector2(108, 64)
	draw_colored_polygon(PackedVector2Array([bolt + Vector2(4, -30), bolt + Vector2(-12, 4), bolt + Vector2(0, 4), bolt + Vector2(-4, 30),
		bolt + Vector2(12, -4), bolt + Vector2(0, -4)]), Color(0.05, 0.05, 0.05))
	draw_string(head, r.position + Vector2(132, 52), "ARC CELL", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.05, 0.05, 0.05))
	draw_string(mono, r.position + Vector2(132, 78), "HIGH VOLTAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.05, 0.05, 0.05))
	draw_string(mono, r.position + Vector2(132, 98), "NO SERVICE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.05, 0.05, 0.05))
	draw_rect(r.grow(-2), Color(0.05, 0.05, 0.05), false, 3.0)


## Ribbed rubber mat with a metal heel pad and a stitched cyan border.
func _mat(r: Rect2) -> void:
	draw_rect(r, Color(0.07, 0.07, 0.08))
	for k in int(r.size.y / 12.0):
		draw_rect(Rect2(r.position + Vector2(20, k * 12 + 4), Vector2(r.size.x - 40, 4)), Color(0.11, 0.11, 0.125))
	var pad := Rect2(r.position + Vector2(60, r.size.y - 170), Vector2(r.size.x - 120, 120))
	_brushed(pad, Color(0.3, 0.32, 0.36))
	for j in 5:
		for i in 9:
			draw_circle(pad.position + Vector2(18 + i * 26, 14 + j * 23), 4.0, Color(0.15, 0.16, 0.18))
	var b := r.grow(-10)
	for side in [[b.position, Vector2(b.end.x, b.position.y)], [Vector2(b.end.x, b.position.y), b.end],
			[b.end, Vector2(b.position.x, b.end.y)], [Vector2(b.position.x, b.end.y), b.position]]:
		var n := int((side[0] as Vector2).distance_to(side[1]) / 10.0)
		for i in range(0, n, 2):
			draw_line((side[0] as Vector2).lerp(side[1], float(i) / n), (side[0] as Vector2).lerp(side[1], float(i + 1) / n), Color(CYAN, 0.7), 2.0)
	var m := r.position + Vector2(r.size.x / 2.0, 44)
	draw_polyline(PackedVector2Array([m + Vector2(-26, -12), m + Vector2(0, 12), m + Vector2(26, -12)]), Color(CYAN, 0.8), 4.0)


func _pedal(r: Rect2) -> void:
	_brushed(r, Color(0.45, 0.47, 0.52))
	for j in 4:
		for i in 4:
			draw_circle(r.position + Vector2(20 + i * 29, 20 + j * 29), 7.0, Color(0.06, 0.06, 0.07))


func _grille(r: Rect2) -> void:
	draw_rect(r, Color(0.06, 0.06, 0.07))
	var c := r.get_center()
	draw_circle(c, 120, Color(0.2, 0.21, 0.24))
	draw_circle(c, 110, Color(0.1, 0.1, 0.12))
	for j in range(-110, 111, 12):
		for i in range(-110, 111, 12):
			var p := Vector2(i + (6 if (j / 12) % 2 else 0), j)
			if p.length() < 104:
				draw_circle(c + p, 3.2, Color(0.02, 0.02, 0.025))
	draw_circle(c, 22, Color(0.18, 0.19, 0.22))


func _window(r: Rect2) -> void:
	_brushed(r, Color(0.05, 0.05, 0.06))
	for k in 2:
		var c := r.position + Vector2(52 + k * 80, 48)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -24), c + Vector2(16, -4), c + Vector2(-16, -4)]), CYAN)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, 24), c + Vector2(16, 4), c + Vector2(-16, 4)]), CYAN)
	var l := r.position + Vector2(212, 48)
	draw_rect(Rect2(l + Vector2(-14, -4), Vector2(28, 22)), AMBER)
	draw_arc(l + Vector2(0, -6), 10, PI, TAU, 10, AMBER, 4.0)


func _emblem(r: Rect2) -> void:
	draw_rect(r, BG)
	var c := r.get_center()
	draw_polyline(PackedVector2Array([c + Vector2(-40, -26), c + Vector2(0, 26), c + Vector2(40, -26)]), AMBER, 7.0)
	draw_polyline(PackedVector2Array([c + Vector2(-22, -26), c + Vector2(0, 4), c + Vector2(22, -26)]), Color(AMBER, 0.6), 4.0)


func _plate(r: Rect2) -> void:
	_brushed(r, Color(0.52, 0.54, 0.6))
	draw_string(mono, r.position + Vector2(0, 58), "VX-12  //  2.8 TWIN-CELL  //  NO. 0417", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(0.12, 0.12, 0.14))
	for x in [14.0, r.size.x - 14.0]:
		draw_circle(r.position + Vector2(x, r.size.y / 2.0), 6.0, Color(0.3, 0.31, 0.35))
