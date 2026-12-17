extends Node
## Real city views (5 Dec 2026, branch interiors-view; the user's favourite room is the Harbour Tower penthouse because
## its glass looks onto the real city). A home's interior stands far off at homes.gd ORIGIN, so its windows used to show
## a built backdrop (build.gd `_city_view`, still the fallback). Now each home is carried rigidly onto its real place in
## the city (`frame_of`: the main window's wall onto the facade of its street door, raised to its floor, the rest of the
## home inside the building; or a listing's `view_at` / `view_yaw` for the tower penthouses), and one SubViewport that
## shares the world renders a camera standing where the player's camera would stand there (`T * player camera`, same
## fov and aspect). A shell round the home (shaders/city_view.gdshader) draws that picture in screen space, so every
## window and balcony shows the living city with true parallax. The camera's near plane is pushed out to the nearest
## glass on screen, so the building's own inside never shows.
## Cost: off outside homes; inside, the city is drawn a second time at VIEW_SCALE of the 3D view (DECK_SCALE and every
## second frame on the Steam Deck), and only on frames where open glass or a balcony is on screen.
## City systems keyed on the camera (sea grid, crowd, boats, steam, traffic) follow the SceneTree meta "city_eye" when
## it is set: while the player is inside a viewed home it is the view camera, so the city near the view is the near city.
## No random numbers. LOWLIGHT_VIEW_STATS=1 prints each home's frame and the draw counts.

const Build := preload("res://scripts/housing/build.gd")
const SHADER := preload("res://shaders/city_view.gdshader")

const STOREY := 3.2          # metres a listing's `floor` lifts the view
const ROOF_GAP := 3.5        # the view stays this far under the roof behind the facade
const VIEW_SCALE := 0.5      # of the 3D view's pixels (PC)
const DECK_SCALE := 0.4      # Steam Deck, rendered every second frame
const SHELL_PAD := 7.0       # the shell stands this far round the home (the old backdrop starts 9 m out)
const VIEW_FAR := 1500.0     # the view camera's far plane: the smog has swallowed everything by then
const ROOM_FAR := 160.0      # the player's own camera inside a viewed home: nothing past the shell needs drawing

static var active_cam: Camera3D = null

var homes                    # homes.gd
var vp: SubViewport
var cam: Camera3D
var mat: ShaderMaterial
var home := {}               # the home being viewed (empty outside)
var xf := Transform3D()      # interior -> city
var frames := 0
var drawn := 0               # frames the city view was rendered (tests read it)
var _far_was := -1.0         # the player's camera far plane before entering (put back on leaving)
var _far_cam: Camera3D


## The camera city systems should treat as the eye.
static func eye(from: Viewport) -> Camera3D:
	if active_cam != null and is_instance_valid(active_cam) and active_cam.is_inside_tree():
		return active_cam
	return from.get_camera_3d() if from != null else null


func _init() -> void:
	name = "WindowView"
	process_priority = 1000          # after the player has moved its camera this frame


func _exit_tree() -> void:
	leave()


func _ready() -> void:
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # viewports start ON (main.gd)
	vp.name = "CityView"
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.size = Vector2i(64, 48)
	add_child(vp)
	cam = Camera3D.new()
	cam.name = "ViewCam"
	vp.add_child(cam)
	cam.current = true
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("view_tex", vp.get_texture())
	set_process(false)


## The rigid map from a home's interior to its real place, or null (no door: the old backdrop stays).
func frame_of(h: Dictionary) -> Variant:
	if h.has("view_xf"):
		return h["view_xf"]
	var spec: Dictionary = h["spec"]
	var root: Node3D = h["root"]
	var out: Variant = null
	if spec.has("view_at"):
		var b := Basis(Vector3.UP, deg_to_rad(float(spec.get("view_yaw", 0.0))))
		out = Transform3D(b, spec["view_at"]) * Transform3D(Basis.IDENTITY, -root.global_position)
	elif h.has("door_spot"):
		var win := _main_window(spec)
		if not win.is_empty():
			var spot: Dictionary = h["door_spot"]
			var room: Dictionary = spec["rooms"][int(win["room"])]
			var g := Build._geom(room, str(win["side"]))
			var length: float = (g["a"] as Vector2).distance_to(g["b"])
			var p2: Vector2 = Build._at(g, (length * 0.5 + float(win["along"])) / length)
			var o2: Vector2 = -g["in"]
			var wall := root.global_position + Vector3(p2.x + o2.x * Build.THICK * 0.5, 0.0, p2.y + o2.y * Build.THICK * 0.5)
			var n: Vector3 = (spot["n"] as Vector3).rotated(Vector3.UP, deg_to_rad(float(spec.get("view_yaw", 0.0))))
			var tangent := Vector3.UP.cross(n).normalized()
			var foot: Vector3 = spot["foot"]
			var at := foot + tangent * float(spec.get("view_along", 0.0)) + n * float(spec.get("view_out", 0.0))
			at.y = _height(spec, foot, at, n)
			var b := Basis(Vector3.UP, atan2(n.x, n.z) - atan2(o2.x, o2.y))
			out = Transform3D(b, at - b * wall)
	h["view_xf"] = out
	if OS.get_environment("LOWLIGHT_VIEW_STATS") != "" and out != null:
		var t: Transform3D = out
		print("VIEW FRAME %s eye-floor at %s facing %.0f" % [str(h["id"]), str((t * root.global_position).snappedf(0.1)),
			rad_to_deg(t.basis.get_euler().y)])
	return out


## The biggest window decides which wall stands on the facade.
func _main_window(spec: Dictionary) -> Dictionary:
	var best := {}
	var area := 0.0
	for win in spec.get("windows", []):
		var a := float(win["w"]) * float(win["h"])
		if a > area:
			area = a
			best = win
	return best


## The home's floor in the city: the door's foot plus `floor` storeys (and `view_up`), kept under the roof behind the
## facade (a 40th floor in a 40 m building looks out from just under its roof).
func _height(spec: Dictionary, foot: Vector3, at: Vector3, n: Vector3) -> float:
	var storeys := int(spec.get("floor", 0))
	var y := foot.y + float(storeys) * STOREY + float(spec.get("view_up", 0.0))
	if storeys <= 0:
		return y
	var space: PhysicsDirectSpaceState3D = homes.w.get_world_3d().direct_space_state
	var roof := -INF
	for back in [2.0, 6.0, 10.0]:
		var p: Vector3 = at - n * back
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 900.0, p.z), Vector3(p.x, foot.y - 1.0, p.z))
		var r: Dictionary = space.intersect_ray(q)
		if not r.is_empty():
			roof = maxf(roof, float(r["position"].y))
	if roof > foot.y + ROOF_GAP + 3.0:
		y = minf(y, roof - ROOF_GAP)
	return maxf(y, foot.y + 3.0)


## Entering a home: build its shell once, hide the old backdrop, start following the player's camera.
func enter(h: Dictionary) -> void:
	leave()
	if OS.get_environment("LOWLIGHT_VIEW_AIM") != "":
		_aim(h)
	if OS.get_environment("LOWLIGHT_CITYVIEW") == "off":
		return                       # before/after pictures: the old built backdrop
	var t: Variant = frame_of(h)
	if t == null or (h["spec"].get("windows", []).is_empty() and not _has_open(h)):
		return
	home = h
	xf = t
	if not h.has("view_shell"):
		h["view_shell"] = _shell(h)
	(h["view_shell"] as Node3D).visible = true
	for win in h.get("windows", []):
		for layer in win["layers"]:
			(layer as Node3D).visible = false
	_far_cam = get_viewport().get_camera_3d()
	if _far_cam != null:
		_far_was = _far_cam.far
		_far_cam.far = ROOM_FAR      # the city stands 3.6 km off: 8000 draws of it hidden behind the shell
	active_cam = cam
	if OS.get_environment("LOWLIGHT_CITYVIEW") != "noeye":
		get_tree().set_meta("city_eye", cam)
	frames = 0
	set_process(true)
	_process(0.0)


## Pictures: LOWLIGHT_VIEW_AIM=1 stands the player back across the room from the biggest window, facing it (=<n>: window
## n); LOWLIGHT_VIEW_STEP=<m> stands him that far to the side (two pictures a metre apart show the parallax).
func _aim(h: Dictionary) -> void:
	var wins: Array = h.get("windows", [])
	if wins.is_empty() or homes.player == null:
		return
	var pick := int(OS.get_environment("LOWLIGHT_VIEW_AIM")) - 1
	var best: Dictionary = wins[clampi(pick, 0, wins.size() - 1)]
	if pick == 0 or pick >= wins.size():
		for win in wins:
			if float(win["ww"]) * float(win["hh"]) > float(best["ww"]) * float(best["hh"]):
				best = win
	var root: Node3D = h["root"]
	var target: Vector3 = root.global_position + best["anchor"]
	var out: Vector3 = best.get("out", Vector3.FORWARD)
	# Stand back from the glass, most of the way across the room it is in (inside the home's rooms).
	var back := 4.5
	var floor_y := 0.0
	for room in h["rooms"]:
		var local: Vector3 = best["anchor"] - out * 0.5
		if absf(local.x - float(room["x"])) <= float(room["w"]) * 0.5 and absf(local.z - float(room["z"])) <= float(room["d"]) * 0.5:
			back = (float(room["d"]) if absf(out.z) > 0.5 else float(room["w"])) * 0.62
			floor_y = float(room["y"])
			break
	var step := float(OS.get_environment("LOWLIGHT_VIEW_STEP"))
	var side := Vector3.UP.cross(out)
	var at := target - out * back - side * step
	at.y = root.global_position.y + floor_y + 0.05
	homes.player.global_position = at
	homes.player.rotation.y = atan2(out.x, out.z) + PI      # the body looks down -Z


func leave() -> void:
	if not home.is_empty():
		if home.has("view_shell") and is_instance_valid(home["view_shell"]):
			(home["view_shell"] as Node3D).visible = false
	home = {}
	active_cam = null
	if _far_cam != null and is_instance_valid(_far_cam) and _far_was > 0.0:
		_far_cam.far = _far_was
	_far_cam = null
	_far_was = -1.0
	if is_inside_tree() and get_tree().has_meta("city_eye"):
		get_tree().remove_meta("city_eye")
	if vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)


func rendering() -> bool:
	return not home.is_empty()


func _has_open(h: Dictionary) -> bool:
	for room in h["rooms"]:
		if room.get("open", false):
			return true
	return false


## An inside-out box round the home that shows the city picture wherever nothing of the home stands in front.
func _shell(h: Dictionary) -> MeshInstance3D:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for room in h["rooms"]:
		var c := Vector3(room["x"], room["y"], room["z"])
		var s := Vector3(float(room["w"]) * 0.5, 0.0, float(room["d"]) * 0.5)
		lo = lo.min(c - s)
		hi = hi.max(c + s + Vector3(0, float(room["h"]), 0))
	lo -= Vector3.ONE * SHELL_PAD
	hi += Vector3.ONE * SHELL_PAD
	var box := BoxMesh.new()
	box.size = hi - lo
	box.flip_faces = true
	var mi := MeshInstance3D.new()
	mi.name = "city_view_shell"
	mi.mesh = box
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = (lo + hi) * 0.5
	(h["root"] as Node3D).add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if home.is_empty() or not is_instance_valid(home["root"]):
		leave()
		return
	var main_vp := get_viewport()
	var pc := main_vp.get_camera_3d()
	if pc == null or pc == cam:
		return
	if pc.global_position.distance_to((home["root"] as Node3D).global_position) > 200.0:
		leave()                      # taken out of the home some other way (no leave() call)
		return
	cam.global_transform = xf * pc.global_transform
	cam.fov = pc.fov
	cam.keep_aspect = pc.keep_aspect
	cam.far = minf(VIEW_FAR, _far_was if _far_was > 0.0 else pc.far)
	frames += 1
	var deck := OS.has_feature("deck") or OS.get_environment("LOWLIGHT_DECK") == "1"   # main.gd deck()
	var scale := DECK_SCALE if deck else VIEW_SCALE
	var want := Vector2i(maxi(32, int(main_vp.size.x * scale)), maxi(24, int(main_vp.size.y * scale)))
	if vp.size != want:
		vp.size = want
	var near := _near(pc)
	if near < 0.0 or (deck and frames % 2 == 0):
		return
	cam.near = near
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	drawn += 1
	if frames == 75 and OS.get_environment("LOWLIGHT_VIEW_STATS") != "":
		_stats(main_vp)


func _stats(main_vp: Viewport) -> void:
	var t := Viewport.RENDER_INFO_TYPE_VISIBLE
	print("VIEW STATS %s view %dx%d near %.2f: view draws %d objects %d prims %d | main draws %d objects %d prims %d" % [
		str(home["id"]), vp.size.x, vp.size.y, cam.near,
		vp.get_render_info(t, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), vp.get_render_info(t, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		vp.get_render_info(t, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		main_vp.get_render_info(t, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), main_vp.get_render_info(t, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		main_vp.get_render_info(t, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])


## The near plane for this frame: just short of the nearest open glass (or balcony) on screen; -1 when none is.
func _near(pc: Camera3D) -> float:
	var planes := pc.get_frustum()
	var inv := pc.global_transform.affine_inverse()
	var root: Node3D = home["root"]
	var best := INF
	var boxes: Array = []
	for win in home.get("windows", []):
		if not bool(win.get("open", true)):
			continue
		var c: Vector3 = root.global_position + win["anchor"]
		var half := Vector3(float(win.get("ww", 1.0)) * 0.5, float(win.get("hh", 1.0)) * 0.5, 0.0) if str(win["axis"]) == "x" \
			else Vector3(0.0, float(win.get("hh", 1.0)) * 0.5, float(win.get("ww", 1.0)) * 0.5)
		boxes.append([c - half, c + half])
	for room in home["rooms"]:
		if room.get("open", false):
			var c := root.global_position + Vector3(room["x"], room["y"], room["z"])
			var s := Vector3(float(room["w"]) * 0.5, 0.0, float(room["d"]) * 0.5)
			boxes.append([c - s, c + s + Vector3(0, maxf(float(room["h"]), 2.5), 0)])
	for bx in boxes:
		var a: Vector3 = bx[0]
		var b: Vector3 = bx[1]
		var corners: Array[Vector3] = []
		for i in 8:
			corners.append(Vector3(b.x if i & 1 else a.x, b.y if i & 2 else a.y, b.z if i & 4 else a.z))
		var seen := true
		for p in planes:
			var outside := true
			for q in corners:
				if not (p as Plane).is_point_over(q):
					outside = false
					break
			if outside:
				seen = false
				break
		if not seen:
			continue
		for q in corners:
			best = minf(best, -(inv * q).z)
	if best == INF:
		return -1.0
	return clampf(best * 0.97, pc.near, 400.0)
