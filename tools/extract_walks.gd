extends SceneTree
## Turns Mixamo walk FBX files into small looping, on-the-spot Animation
## resources in models/anims/, so the 4 MB source files (each carries a full
## copy of the character mesh) do not need to live in the project.
##
## The source FBX files are not in this repo. To rerun: put them in a scratch
## Godot project, copy this script there, set OUT to this project's
## models/anims folder, and run
##   godot --headless --path <scratch> -s res://extract_walks.gd
##
## Each entry: [source file, output name, start, end]. start/end of -1 means
## "use the whole clip"; a range means "find the best walk cycle inside it"
## (for clips such as Catwalk Walk that walk out, turn and come back).

const OUT := "/home/claude/lowlight/models/anims/"
const FPS := 30.0
const BLEND := 0.12  # seconds at the end eased back to the first pose
const CLIPS := [
	["standard_walk.fbx", "walk_standard", -1.0, -1.0],
	["walking.fbx", "walk_brisk", -1.0, -1.0],
	["walking_1.fbx", "walk_relaxed", -1.0, -1.0],
	["catwalk_walk.fbx", "walk_catwalk", 2.0, 5.3],
]


func _pose(an: Animation, t: float) -> Array:
	var out := []
	for i in an.get_track_count():
		if an.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			out.append(an.rotation_track_interpolate(i, t))
	return out


func _pose_gap(a: Array, b: Array) -> float:
	var d := 0.0
	for i in a.size():
		d += 1.0 - absf(a[i].dot(b[i]))
	return d


## Best-matching pair of moments one walk cycle apart inside [from, to].
func _find_cycle(an: Animation, from: float, to: float) -> Vector2:
	var best := Vector2(from, to)
	var best_gap := INF
	var step := 1.0 / FPS
	var t1 := from
	while t1 < from + 1.2:
		var a := _pose(an, t1)
		var t2 := t1 + 0.8
		while t2 <= minf(t1 + 1.8, to):
			var gap := _pose_gap(a, _pose(an, t2))
			if gap < best_gap:
				best_gap = gap
				best = Vector2(t1, t2)
			t2 += step
		t1 += step
	print("##   cycle ", best, " pose gap ", best_gap)
	return best


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for clip in CLIPS:
		var scene: Node = load("res://" + clip[0]).instantiate()
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var src: Animation = player.get_animation(player.get_animation_list()[0])
		var t1 := 0.0
		var t2 := src.length
		print("## ", clip[1])
		if clip[2] >= 0.0:
			var cycle := _find_cycle(src, clip[2], clip[3])
			t1 = cycle.x
			t2 = cycle.y
		var length := t2 - t1
		var frames := int(round(length * FPS))

		var out := Animation.new()
		out.length = length
		out.loop_mode = Animation.LOOP_LINEAR
		var speed := 0.0
		for i in src.get_track_count():
			var type := src.track_get_type(i)
			if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_SCALE_3D:
				continue
			var track := out.add_track(type)
			out.track_set_path(track, src.track_get_path(i))
			var is_hips := str(src.track_get_path(i)).ends_with("Hips")
			var first = null
			var drift := Vector3.ZERO
			if type == Animation.TYPE_POSITION_3D:
				var p0 := src.position_track_interpolate(i, t1)
				var p1 := src.position_track_interpolate(i, t2)
				if is_hips:
					drift = Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
					speed = drift.z / length
			for f in frames + 1:
				var t := length * float(f) / float(frames)
				var w := clampf((t - (length - BLEND)) / BLEND, 0.0, 1.0)
				if type == Animation.TYPE_ROTATION_3D:
					var q := src.rotation_track_interpolate(i, t1 + t)
					if first == null:
						first = q
					out.rotation_track_insert_key(track, t, q.slerp(first, w))
				elif type == Animation.TYPE_POSITION_3D:
					var p := src.position_track_interpolate(i, t1 + t)
					if is_hips:  # walk on the spot: remove the forward travel, keep the bob
						var start := src.position_track_interpolate(i, t1)
						p -= drift * (t / length)
						p.z -= start.z
					if first == null:
						first = p
					out.position_track_insert_key(track, t, p.lerp(first, w))
				else:
					out.scale_track_insert_key(track, t, src.scale_track_interpolate(i, t1 + t))
		out.set_meta("speed", speed)  # model units per second at normal playback
		var err := ResourceSaver.save(out, OUT + clip[1] + ".res", ResourceSaver.FLAG_COMPRESS)
		print("##   length ", length, " speed ", speed, " tracks ", out.get_track_count(), " err ", err)
		scene.free()
	quit()
