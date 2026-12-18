extends Node
## CHEATS: RUN BENCHMARK (18 Dec 2026). Stands the player at a few fixed places (and one view from the air), lets each
## settle SETTLE seconds, then times MEASURE seconds of frames with V-Sync off and no frame cap, and reports for each:
## average, 95th and 99th percentile and worst frame (ms), the GPU's and the renderer's CPU time for the 3D view, draw
## calls and triangles. The result shows on screen for SHOW seconds and is appended to user://benchmark.txt with the
## build. Then the player is put back where he was, with V-Sync and the frame cap as they were. It changes nothing in
## the game (no save); the clock runs on. Made by phone.gd's cheat; needs the player on foot.

const SETTLE := 2.5
const MEASURE := 5.0
const SHOW := 45.0
## [name, where he stands (y < -100: the ground there), facing (a point), or a free camera: [name, eye, at, "air"]]
const STOPS := [
	["BOULEVARD", Vector3(60.0, 1.7, -99.0), Vector3(60.0, 1.7, 200.0), ""],
	["CROWN DECK", Vector3(112.0, 12.1, 126.0), Vector3(112.0, 12.1, 400.0), ""],
	["SPIRE STREETS", Vector3(140.0, -999.0, 90.0), Vector3(126.0, 0.0, 126.0), ""],
	["FLATS STRAIGHT", Vector3(725.0, 1.5, -280.0), Vector3(725.0, 1.5, 100.0), ""],
	["OVER THE CITY", Vector3(400.0, 420.0, 900.0), Vector3(126.0, 0.0, 126.0), "air"],
]

var main            # main.gd
var stop := -1
var clock := 0.0
var times: PackedFloat32Array = []
var gpu := 0.0
var rcpu := 0.0
var samples := 0
var draws := 0
var tris := 0
var lines: PackedStringArray = []
var back_pos := Vector3.ZERO
var back_yaw := 0.0
var old_vsync := DisplayServer.VSYNC_ENABLED
var old_fps := 0
var old_tips := true
var free_cam: Camera3D
var label: Label
var show_left := 0.0


func start() -> void:
	var p = main.player
	back_pos = p.global_position
	back_yaw = p.rotation.y
	old_vsync = DisplayServer.window_get_vsync_mode()
	old_fps = Engine.max_fps
	old_tips = Game.tips_on
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Game.tips_on = false
	RenderingServer.viewport_set_measure_render_time(main.view3d.get_viewport_rid(), true)
	var rd := RenderingServer.get_video_adapter_name()
	lines.append("LOWLIGHT BENCHMARK  build %s  %s  %s  lighting %s  view %dx%d" % [main.build_id,
		Time.get_datetime_string_from_system(false, true), rd, "HIGH" if Game.lighting_high else "LOW",
		main.view3d.size.x, main.view3d.size.y])
	label = main._label(16, Color(0.75, 1.0, 0.8))
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	label.offset_left = 24
	label.offset_top = 150
	label.text = "BENCHMARK: STARTING"
	_next()


func _next() -> void:
	stop += 1
	clock = 0.0
	times.clear()
	gpu = 0.0
	rcpu = 0.0
	samples = 0
	if free_cam != null:
		free_cam.queue_free()
		free_cam = null
		main.player.cam.make_current()
	if stop >= STOPS.size():
		_finish()
		return
	var s: Array = STOPS[stop]
	var p = main.player
	if s[3] == "air":
		free_cam = Camera3D.new()
		free_cam.fov = p.cam.fov
		free_cam.far = 7000.0
		p.get_parent().add_child(free_cam)
		free_cam.global_position = s[1]
		free_cam.look_at(s[2], Vector3.UP)
		free_cam.make_current()
	else:
		var at: Vector3 = s[1]
		if at.y < -100.0:
			var g: float = main.world.ground_at(Vector3(at.x, 50.0, at.z))
			at.y = (0.0 if is_nan(g) else g) + 0.05
		_stand(at, s[2])
	label.text = "BENCHMARK %d / %d: %s" % [stop + 1, STOPS.size(), s[0]]


func _stand(at: Vector3, face: Vector3) -> void:
	var p = main.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	var d := face - at
	p.rotation.y = atan2(-d.x, -d.z)
	p.reset_physics_interpolation()


func _process(delta: float) -> void:
	if stop < 0:
		return
	if stop >= STOPS.size():
		show_left -= delta
		if show_left <= 0.0:
			label.queue_free()
			queue_free()
		return
	clock += delta
	if clock < SETTLE:
		return
	times.append(delta)
	var vp: RID = main.view3d.get_viewport_rid()
	gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	samples += 1
	draws = maxi(draws, main.view3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	tris = maxi(tris, main.view3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	if clock >= SETTLE + MEASURE:
		_record()
		draws = 0
		tris = 0
		_next()


func _record() -> void:
	var sorted := times.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for t in sorted:
		total += t
	var pick := func(q: float) -> float: return sorted[clampi(int(n * q), 0, n - 1)] * 1000.0
	lines.append("%-15s avg %5.1f ms (%3d fps)  p95 %5.1f  p99 %5.1f  worst %5.1f  | gpu %5.1f  render cpu %5.1f  | draws %4d  tris %s" % [
		STOPS[stop][0], total / n * 1000.0, roundi(n / total), pick.call(0.95), pick.call(0.99), sorted[n - 1] * 1000.0,
		gpu / maxf(samples, 1), rcpu / maxf(samples, 1), draws, main._thousands(tris)])


func _finish() -> void:
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_fps
	Game.tips_on = old_tips
	RenderingServer.viewport_set_measure_render_time(main.view3d.get_viewport_rid(), false)
	_stand(back_pos, back_pos + Vector3(-sin(back_yaw), 0.0, -cos(back_yaw)))
	var text := "\n".join(lines)
	print(text)
	var f := FileAccess.open("user://benchmark.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://benchmark.txt") else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_string(text + "\n\n")
		f.close()
	label.text = text + "\n\nSAVED TO " + ProjectSettings.globalize_path("user://benchmark.txt")
	show_left = SHOW
