extends SceneTree
## Turns the user's Mixamo pack downloads (Male / Female Locomotion, Action Adventure, Gestures Basic, loose idles;
## downloaded on the street people's own pack body, male_shorts_base, so no retargeting) into small looping clips in
## models/anims/people/, for people.gd. The FBX sources are not committed: put them in anim_src/people/ (git-ignored)
## under the names in CLIPS (from D:\Lowlight\Animations Lowlught on the user's PC), then
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/extract_people_anims.gd
##
## Each entry: [source file stem, output name, kind]. "walk": one cycle walked on the spot, forward travel taken out
## and kept as the "speed" meta (model units a second). "loop": the hips' drift over the clip taken out and the end
## eased back to the first pose, so it repeats. Every clip carries "hips": the source body's hip height, so people.gd
## can scale the hips' movement to each body.
## Left out on purpose (4 Dec 2026): the Action Adventure pack's five idles (combat-ready, crouched and sneaking
## stances) and the angry gesture (reads wrong on a loop).

const SRC := "res://anim_src/people/"
const OUT := "res://models/anims/people/"
const FPS := 30.0
const BLEND := 0.25  # seconds at the end eased back to the first pose
const CLIPS := [
	["m_walk", "m_walk", "walk"],
	["f_walk", "f_walk", "walk"],
	["aa_walk", "aa_walk", "walk"],
	["m_idle", "m_idle", "loop"],
	["f_idle", "f_idle", "loop"],
	["happy_idle", "happy_idle", "loop"],
	["sad_idle", "sad_idle", "loop"],
	["g_weight_shift", "g_weight_shift", "loop"],
	["g_acknowledging", "g_acknowledging", "loop"],
	["g_head_nod_yes", "g_head_nod_yes", "loop"],
	["g_lengthy_head_nod", "g_lengthy_head_nod", "loop"],
	["g_thoughtful_head_shake", "g_thoughtful_head_shake", "loop"],
	["g_happy_hand_gesture", "g_happy_hand_gesture", "loop"],
	["g_relieved_sigh", "g_relieved_sigh", "loop"],
	["g_look_away_gesture", "g_look_away_gesture", "loop"],
	["g_shaking_head_no", "g_shaking_head_no", "loop"],
	["g_annoyed_head_shake", "g_annoyed_head_shake", "loop"],
	["g_sarcastic_head_nod", "g_sarcastic_head_nod", "loop"],
	["g_hard_head_nod", "g_hard_head_nod", "loop"],
	["g_being_cocky", "g_being_cocky", "loop"],
	["g_dismissing_gesture", "g_dismissing_gesture", "loop"],
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := OS.get_environment("ONLY")
	for clip in CLIPS:
		if only != "" and not (clip[1] in only.split(",")):
			continue
		var path: String = SRC + clip[0] + ".fbx"
		if not ResourceLoader.exists(path):
			print("## missing ", path)
			continue
		var scene: Node = load(path).instantiate()
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var src: Animation = player.get_animation(player.get_animation_list()[0])
		var out := _extract(src, clip[2] == "walk")
		out.set_meta("hips", _hips(sk))
		var err := ResourceSaver.save(out, OUT + clip[1] + ".res", ResourceSaver.FLAG_COMPRESS)
		print("## %s length %.2f speed %.3f hips %.3f err %d" % [clip[1], out.length, float(out.get_meta("speed", 0.0)), float(out.get_meta("hips")), err])
		scene.free()
	quit()


## Height of the hips over the lowest bone at rest (as people.gd `_hips`).
static func _hips(skel: Skeleton3D) -> float:
	var hips := skel.find_bone("mixamorig_Hips")
	var low := INF
	for b in skel.get_bone_count():
		low = minf(low, skel.get_bone_global_rest(b).origin.y)
	return skel.get_bone_global_rest(maxi(hips, 0)).origin.y - low


func _extract(src: Animation, walk: bool) -> Animation:
	var length := src.length
	var frames := maxi(1, int(round(length * FPS)))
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
		var start := Vector3.ZERO
		if type == Animation.TYPE_POSITION_3D and is_hips:
			start = src.position_track_interpolate(i, 0.0)
			var end := src.position_track_interpolate(i, length)
			drift = Vector3(end.x - start.x, 0.0, end.z - start.z)
			if walk:
				speed = drift.length() / length
		for f in frames + 1:
			var t := length * float(f) / float(frames)
			var w := clampf((t - (length - BLEND)) / BLEND, 0.0, 1.0)
			if type == Animation.TYPE_ROTATION_3D:
				var q := src.rotation_track_interpolate(i, t)
				if first == null:
					first = q
				out.rotation_track_insert_key(track, t, q.slerp(first, w))
			elif type == Animation.TYPE_POSITION_3D:
				var p := src.position_track_interpolate(i, t)
				if is_hips:
					# On the spot: the drift over the clip comes out linearly and the start sits over the origin.
					p -= drift * (t / length)
					p.x -= start.x
					p.z -= start.z
				if first == null:
					first = p
				out.position_track_insert_key(track, t, p.lerp(first, w))
			else:
				out.scale_track_insert_key(track, t, src.scale_track_interpolate(i, t))
	if walk:
		out.set_meta("speed", speed)
	return out
