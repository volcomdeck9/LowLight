extends Control
## The on-foot combat HUD (1 Dec 2026), drawn over the 3D view under main.gd's text: the reticle while a gun is out
## (four ticks spread by foot.gd `spread_angle`, red over an enemy, amber over a street person; a hit marker X,
## bigger and red on a kill), the ammo panel bottom right (gun, rounds / magazine, reload bar), a red marker over
## each enemy in a fight, the health bar while hurt, and a red wedge on the frame's edge toward whoever just shot
## him (frame edge only: no flash over the picture). main.gd makes it (`foot_hud`) and hides its "+" while a gun is out.

const FONT := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const RED := Color(1.0, 0.25, 0.2)
const AMBER := Color(1.0, 0.75, 0.3)
const WHITE := Color(1, 1, 1, 0.92)

var main           # main.gd


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _to_canvas(p: Vector2) -> Vector2:
	return p * main.view_box.scale + main.view_box.position


func _draw() -> void:
	if main == null or main.title.visible or main.phone.is_open or main.computer.visible:
		return
	var w = main.world
	var player = main.player
	var foot = w.foot
	var en = w.get("enemies")
	var cam: Camera3D = player.cam if player.vehicle == null else get_viewport().get_camera_3d()
	# Enemy markers.
	if en != null and cam != null:
		var view: Camera3D = main.view3d.get_camera_3d()
		for e in en.list:
			if is_instance_valid(e) and e.alive and view != null:
				var top: Vector3 = e.global_position + Vector3(0, 2.15, 0)
				if view.is_position_behind(top) or top.distance_to(view.global_position) > 90.0:
					continue
				var c := _to_canvas(view.unproject_position(top))
				var s := 7.0
				var col := RED if e.since_seen < 3.0 else Color(RED, 0.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.7, 0), c + Vector2(0, s), c + Vector2(-s * 0.7, 0)]), col)
	var mid := size * 0.5
	if foot.drawn and player.vehicle == null:
		# Reticle.
		var fov := deg_to_rad(player.cam.fov)
		var px: float = tan(foot.spread_angle()) / tan(fov * 0.5) * (size.y * 0.5)
		var gap: float = 5.0 + px
		var col := WHITE
		if foot.aim_on == "enemy" or foot.aim_on == "machine":
			col = RED
		elif foot.aim_on == "person":
			col = AMBER
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(mid + d * gap, mid + d * (gap + 9.0), Color(0, 0, 0, 0.6), 4.0)
			draw_line(mid + d * gap, mid + d * (gap + 9.0), col, 2.0)
		draw_circle(mid, 2.2, Color(0, 0, 0, 0.6))
		draw_circle(mid, 1.4, col)
		# Hit marker.
		var kill: float = foot.kill_mark
		var hit: float = foot.hit_mark
		if kill > 0.0 or hit > 0.0:
			var big := 1.5 if kill > 0.0 else 1.0
			var mc := RED if kill > 0.0 else WHITE
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var a: Vector2 = mid + d.normalized() * 8.0 * big
				var b: Vector2 = mid + d.normalized() * 17.0 * big
				draw_line(a, b, Color(0, 0, 0, 0.6), 4.5)
				draw_line(a, b, mc, 2.5)
		# Ammo panel.
		var id: String = foot.held()
		if id != "" and foot.mount != null:
			var g: Dictionary = foot.GUNS[id]
			var mag := int(g["mag"])
			var left := int(foot.mount.ammo[id])
			var box := Rect2(Vector2(size.x - 300, size.y - 150), Vector2(270, 82))
			draw_rect(box, Color(0.02, 0.03, 0.05, 0.55))
			draw_rect(Rect2(box.position, Vector2(4, box.size.y)), AMBER)
			draw_string(FONT, box.position + Vector2(16, 26), str(g["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.85, 0.9))
			var count := "%d" % left
			var low := left <= maxi(1, mag / 4)
			draw_string(FONT, box.position + Vector2(16, 68), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, RED if low else WHITE)
			draw_string(FONT, box.position + Vector2(24 + 26 * count.length(), 68), "/ %d" % mag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.72, 0.78))
			if foot.reloading > 0.0:
				var k: float = 1.0 - foot.reloading / float(g["reload"])
				draw_rect(Rect2(box.position + Vector2(130, 50), Vector2(124, 8)), Color(1, 1, 1, 0.15))
				draw_rect(Rect2(box.position + Vector2(130, 50), Vector2(124 * k, 8)), AMBER)
				draw_string(FONT, box.position + Vector2(130, 42), "RELOADING", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, AMBER)
			elif left == 0:
				draw_string(FONT, box.position + Vector2(130, 42), "RELOAD  " + Game.prompt_key("gun_reload"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, RED)
	# Health while hurt or in a fight.
	var fight: bool = en != null and en.live()
	if Game.health < 99.5 or fight:
		var hb := Rect2(Vector2(28, size.y - 112), Vector2(240, 10))
		draw_rect(hb, Color(0, 0, 0, 0.5))
		var hk := clampf(Game.health / 100.0, 0.0, 1.0)
		draw_rect(Rect2(hb.position, Vector2(hb.size.x * hk, hb.size.y)), RED if hk < 0.35 else Color(0.85, 0.9, 0.95))
		draw_string(FONT, hb.position + Vector2(0, -6), "HEALTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.85, 0.9))
	# Where the last round that hit him came from: a red wedge on the frame's edge.
	if en != null and en.hurt_clock < 0.9 and en.hurt_from != Vector3.INF and cam != null:
		var a := clampf(1.0 - en.hurt_clock / 0.9, 0.0, 1.0)
		var to: Vector3 = en.hurt_from - cam.global_position
		var local: Vector3 = cam.global_transform.basis.inverse() * to
		var ang := atan2(local.x, -local.z)   # 0 ahead, + to the right
		var dir := Vector2(sin(ang), -cos(ang))
		var reach := minf(size.x, size.y) * 0.42
		var tip := mid + dir * reach
		var side := Vector2(-dir.y, dir.x)
		var c := Color(RED, 0.75 * a)
		draw_colored_polygon(PackedVector2Array([tip + dir * 26.0, tip + side * 34.0, tip - side * 34.0]), c)
