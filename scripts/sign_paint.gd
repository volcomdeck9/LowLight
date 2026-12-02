extends RefCounted
## Painting for the road signs and street name plates (gantries.gd, plates.gd): a blocky 5 x 7 capital font for the
## few plain-English words allowed on signs (place names the game already uses, the invented street names), digits,
## arrows, and a line of the city's invented script (glyphs built from strokes by a hash: no real letters).
## Everything is drawn with fill_rect from hashes: no random numbers.

const GLYPHS := {
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
	"C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
	"G": ["01111", "10000", "10000", "10011", "10001", "10001", "01111"],
	"H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
	"I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
	"J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
	"K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
	"N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
	"V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
	"W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
	"X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
	"Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
	"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
	"3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
	"9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
	"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
	".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
	"'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
	" ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


## Width in pixels of `text` at `scale` (each glyph 5 wide plus a gap of 1).
static func text_width(text: String, scale: int) -> int:
	return maxi(0, text.length() * 6 * scale - scale)


## Draws `text` (capitals, digits) with its top-left at `at`; unknown characters are spaces.
static func text(img: Image, at: Vector2i, text: String, scale: int, col: Color) -> void:
	var x := at.x
	for ch in text.to_upper():
		var g: Array = GLYPHS.get(ch, GLYPHS[" "])
		for row in 7:
			var bits: String = g[row]
			for c in 5:
				if bits[c] == "1":
					_rect(img, Rect2i(x + c * scale, at.y + row * scale, scale, scale), col)
		x += 6 * scale


## An arrow `size` pixels square: "up", "left", "right", "upleft", "upright".
static func arrow(img: Image, at: Vector2i, size: int, kind: String, col: Color) -> void:
	var t := maxi(2, size / 6)
	var c := at + Vector2i(size / 2, size / 2)
	var dir := Vector2(0, -1)
	match kind:
		"left": dir = Vector2(-1, 0)
		"right": dir = Vector2(1, 0)
		"upleft": dir = Vector2(-1, -1).normalized()
		"upright": dir = Vector2(1, -1).normalized()
	var tip := Vector2(c) + dir * size * 0.45
	var tail := Vector2(c) - dir * size * 0.45
	_line(img, tail, tip - dir * t, t, col)
	var side := Vector2(-dir.y, dir.x)
	for k in range(0, int(size * 0.3)):
		var back := tip - dir * float(k)
		var half := float(k) * 0.9
		_line(img, back - side * half, back + side * half, 1, col)


## A run of the invented script: glyphs of 2-4 strokes (bars, hooks, dots) picked by a hash of `seed_text` and the
## glyph's index, `h` pixels tall, about `width` long.
static func script_line(img: Image, at: Vector2i, width: int, h: int, seed_text: String, col: Color) -> void:
	var x := at.x
	var i := 0
	var t := maxi(1, h / 7)
	while x < at.x + width - h / 2:
		var g := absi(hash("%s:%d" % [seed_text, i]))
		var gw := int(h * (0.5 + float(g % 3) * 0.15))
		if g % 11 == 0:
			x += gw / 2            # a word gap
			i += 1
			continue
		var strokes := 2 + (g >> 3) % 3
		for s in strokes:
			var k := (g >> (5 + s * 4)) & 15
			match k % 5:
				0: _rect(img, Rect2i(x, at.y + (k % 3) * h / 3, gw, t), col)                     # bar across
				1: _rect(img, Rect2i(x + (k % 2) * (gw - t), at.y, t, h), col)                     # stem
				2: _rect(img, Rect2i(x + gw / 2 - t / 2, at.y + h / 4, t, h / 2), col)              # short stem
				3: _line(img, Vector2(x, at.y + h - t), Vector2(x + gw - t, at.y), t, col)          # slant
				_: _rect(img, Rect2i(x + gw / 2 - t, at.y + h - 2 * t, 2 * t, 2 * t), col)          # dot
		x += gw + maxi(2, h / 5)
		i += 1


static func _rect(img: Image, r: Rect2i, col: Color) -> void:
	var c := r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if c.size.x > 0 and c.size.y > 0:
		img.fill_rect(c, col)


static func _line(img: Image, a: Vector2, b: Vector2, t: int, col: Color) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / float(n))
		_rect(img, Rect2i(int(p.x) - t / 2, int(p.y) - t / 2, t, t), col)


## Wear: a few scuffs and grime streaks down from the top, from a hash (darkens the plate, never the legend).
static func wear(img: Image, seed_text: String, amount: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for k in 14:
		var g := absi(hash("%s wear %d" % [seed_text, k]))
		var x := g % w
		var len := int(h * (0.2 + float((g >> 8) % 60) / 100.0))
		var wd := 2 + (g >> 4) % 5
		for y in len:
			for dx in wd:
				var px := x + dx
				if px >= w:
					continue
				var c := img.get_pixel(px, y)
				if c.a < 0.5:
					continue          # legend pixels (self-lit) stay clean
				var f := amount * (1.0 - float(y) / float(len))
				img.set_pixel(px, y, Color(c.r * (1.0 - f), c.g * (1.0 - f), c.b * (1.0 - f * 0.8), c.a))
