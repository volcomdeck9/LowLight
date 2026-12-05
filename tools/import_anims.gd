extends SceneTree
## Adds Mixamo animations to the player's body (models/hero.scn).
##
## Drop Mixamo FBX files (any character on the standard Mixamo skeleton; "With Skin" or
## "Without Skin", 30 fps) into anim_src/ at the top of the project (git-ignored), then:
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/import_anims.gd
## Each file becomes a clip named after the file ("Sitting Idle.fbx" -> "sitting_idle"),
## playable with hero.play(name, rate). Clips hero.scn already has are left alone unless
## the run is given `-- --replace`; `-- --remove name,name` takes clips out. `-- --force walk,idle` replaces those
## protected clips too (only on the user's word: 4 Dec 2026, the Male Locomotion pack's walk and idle), keeping the
## old ones as "<name>_prev" so they can be put back.
##
## What is done to each clip:
## - Bones are matched by name with the "mixamorig:" / "mixamorig1_" prefix ignored; bones
##   the hero does not have are dropped.
## - Only rotations are taken from the file. Bone lengths stay the hero's own (a position
##   track holding each bone's rest offset is written), except the hips, whose movement is
##   carried over, converted into this rig's space and scaled by the
##   ratio of the two characters' hip heights.
## - A clip whose last pose matches its first is a loop; its travel over the ground is taken
##   out (the hips' sway is kept) and recorded as the "speed" meta, as bake_hero.gd does, so
##   hero.move() can keep the feet from sliding. Other clips play once and keep their travel
##   ("travel" meta, metres in scene space). OPTIONS overrides either choice per clip.

const SRC := "res://anim_src/"
const HERO := "res://models/hero.scn"
const PROTECTED := ["idle", "walk", "run", "jump"]   # hero.gd relies on these; never replaced
const LOOP_GAP := 0.004   # mean per-bone pose difference (1 - |dot|) under which a clip loops
## Per-clip overrides: clip name -> {"loop": bool, "in_place": bool, "no_yaw": bool, "speed": float}
## speed sets the clip's ground speed (model units, like bake_hero.gd's) for walks downloaded already in place.
## no_yaw takes the hips' turn about the vertical out (turn-in-place clips: the game turns the body).
const OPTIONS := {
	"turn_left": {"loop": false, "in_place": true, "no_yaw": true},
	"turn_right": {"loop": false, "in_place": true, "no_yaw": true},
	"hard_landing": {"loop": false},
	"lie_down": {"loop": false},
	"interact": {"loop": false},
	"walk_rain": {"speed": 1.35},   # a little slower than the standard walk (1.70)
	# Weapons (Mixamo, downloaded in place): speeds matched to walk 1.70 / run 2.88.
	"pistol_walk": {"speed": 1.6},
	"pistol_run": {"speed": 2.88},
	"rifle_walk": {"speed": 1.3},
	"rifle_run": {"speed": 2.88},
	"pistol_draw": {"loop": false, "in_place": true},
	"pistol_reload": {"loop": false, "in_place": true},
	"rifle_reload": {"loop": false, "in_place": true},
}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var replace := "--replace" in args
	var force: PackedStringArray = []
	var fi := args.find("--force")
	if fi >= 0 and fi + 1 < args.size():
		force = args[fi + 1].split(",", false)
	var remove: PackedStringArray = []
	var i := args.find("--remove")
	if i >= 0 and i + 1 < args.size():
		remove = args[i + 1].split(",", false)

	var hero: Node3D = load(HERO).instantiate()
	var skeleton: Skeleton3D = hero.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = hero.find_children("*", "AnimationPlayer", true, false)[0]
	var library: AnimationLibrary = player.get_animation_library("")
	var to_scene := _to_root(skeleton, hero)
	var bones := {}   # unprefixed name -> hero bone name
	for b in skeleton.get_bone_count():
		bones[_key(skeleton.get_bone_name(b))] = skeleton.get_bone_name(b)
	var hips := skeleton.find_bone(bones.get("Hips", ""))
	if hips < 0:
		push_error("hero.scn has no Hips bone")
		quit(1)
		return
	var hero_hip_height := (to_scene * skeleton.get_bone_global_rest(hips).origin).y
	var skel_path := String(hero.get_path_to(skeleton))
	var changed := false

	for name in remove:
		if name in PROTECTED:
			print("## keep ", name, " (hero.gd needs it)")
		elif library.has_animation(name):
			library.remove_animation(name)
			changed = true
			print("## removed ", name)

	var dir := DirAccess.open(SRC)
	var files: PackedStringArray = []
	if dir:
		for f in dir.get_files():
			if f.get_extension().to_lower() == "fbx":
				files.append(f)
	files.sort()
	if files.is_empty() and remove.is_empty():
		print("## no FBX files in ", SRC)
	for f in files:
		var name := _clip_name(f)
		var forced := name in force
		if (name in PROTECTED and not forced) or (library.has_animation(name) and not replace and not forced):
			print("## skip ", f, ": hero.scn already has '", name, "'", "" if name in PROTECTED else " (run with -- --replace)")
			continue
		var an := _convert(SRC + f, skeleton, skel_path, to_scene, bones, hero_hip_height)
		if an == null:
			continue
		if library.has_animation(name):
			if forced and not library.has_animation(name + "_prev"):
				library.add_animation(name + "_prev", library.get_animation(name))
			library.remove_animation(name)
		library.add_animation(name, an)
		changed = true
		print("## clip ", name, " from ", f, ": length ", snappedf(an.length, 0.01), " s, ",
			"loop" if an.loop_mode == Animation.LOOP_LINEAR else "once",
			", speed ", snappedf(an.get_meta("speed", 0.0), 0.01), " m/s, travel ", an.get_meta("travel", Vector3.ZERO),
			", bones ", an.get_meta("bones"), " (dropped ", an.get_meta("dropped"), ")")

	if changed:
		for node in hero.find_children("*", "", true, false):
			node.owner = hero
		var packed := PackedScene.new()
		packed.pack(hero)
		var err := ResourceSaver.save(packed, HERO, ResourceSaver.FLAG_COMPRESS)
		print("## saved ", HERO, " (", error_string(err), "), clips: ", ", ".join(library.get_animation_list()))
	hero.free()
	quit()


## "Sitting Idle (1).fbx" -> "sitting_idle_1"
func _clip_name(file: String) -> String:
	var s := file.get_basename().to_lower()
	var out := ""
	for c in s:
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.strip_edges().trim_prefix("_").trim_suffix("_")


## Bone name without the Mixamo prefix ("mixamorig:Hips", "mixamorig1_Hips" -> "Hips").
func _key(bone: String) -> String:
	var lower := bone.to_lower()
	if lower.begins_with("mixamorig"):
		var cut := 9
		while cut < bone.length() and bone[cut] in "0123456789":
			cut += 1
		if cut < bone.length() and bone[cut] in ":_":
			cut += 1
		return bone.substr(cut)
	return bone


## Transform from a node's space to an ancestor's space.
func _to_root(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var at := node
	while at != root:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


func _convert(file: String, hero_skel: Skeleton3D, skel_path: String, hero_to_scene: Transform3D,
		bones: Dictionary, hero_hip_height: float) -> Animation:
	var res = load(file)
	if not res is PackedScene:
		push_error("could not load " + file + " (was the project imported? godot --headless --path . --import)")
		return null
	var scene: Node = res.instantiate()
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	var skels := scene.find_children("*", "Skeleton3D", true, false)
	if players.is_empty() or skels.is_empty() or (players[0] as AnimationPlayer).get_animation_list().is_empty():
		push_error(file + " has no skeleton or no animation")
		scene.free()
		return null
	var src_skel: Skeleton3D = skels[0]
	var src_player: AnimationPlayer = players[0]
	var src: Animation = src_player.get_animation(src_player.get_animation_list()[0])
	var src_to_scene := _to_root(src_skel, scene)
	var src_hips := -1
	for b in src_skel.get_bone_count():
		if _key(src_skel.get_bone_name(b)) == "Hips":
			src_hips = b
	if src_hips < 0:
		push_error(file + " has no Hips bone")
		scene.free()
		return null
	var src_hip_height := (src_to_scene * src_skel.get_bone_global_rest(src_hips).origin).y
	var size := hero_hip_height / maxf(src_hip_height, 0.001)   # source scene units -> hero scene units

	# Hips: scene-space pose is copied, so the hero's hips do what the source's did.
	#   position: hero_to_scene * p_h = size * (src_to_scene * p_s)
	#   rotation: R_h * q_h = R_s * q_s
	var hero_back := hero_to_scene.affine_inverse()
	var r_h := hero_to_scene.basis.get_rotation_quaternion()
	var r_s := src_to_scene.basis.get_rotation_quaternion()
	var turn := r_h.inverse() * r_s

	var out := Animation.new()
	out.length = src.length
	var used := {}
	var dropped := {}
	var hip_track := -1
	for t in src.get_track_count():
		var kind := src.track_get_type(t)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var path := String(src.track_get_path(t))
		var key := _key(path.get_slice(":", path.get_slice_count(":") - 1))
		if not bones.has(key):
			dropped[key] = true
			continue
		var is_hips := key == "Hips"
		if kind == Animation.TYPE_POSITION_3D and not is_hips:
			continue   # bone lengths stay the hero's
		used[key] = true
		var i := out.add_track(kind)
		out.track_set_path(i, skel_path + ":" + bones[key])
		for k in src.track_get_key_count(t):
			var at := src.track_get_key_time(t, k)
			var v = src.track_get_key_value(t, k)
			if kind == Animation.TYPE_POSITION_3D:
				var p_src_scene: Vector3 = src_to_scene * src_skel_parent_space(src_skel, src_hips, v)
				out.position_track_insert_key(i, at, hero_back * (p_src_scene * size))
			else:
				out.rotation_track_insert_key(i, at, (turn * v).normalized() if is_hips else v)
		if is_hips and kind == Animation.TYPE_POSITION_3D:
			hip_track = i
	# Rest offsets for the other bones, so a clip never inherits another clip's bone lengths.
	for key in used:
		if key == "Hips":
			continue
		var b := hero_skel.find_bone(bones[key])
		var i := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(i, skel_path + ":" + bones[key])
		out.position_track_insert_key(i, 0.0, hero_skel.get_bone_rest(b).origin)
	# Every hero bone the file does not turn gets a fixed rotation: the file's own rest for a bone it
	# has but leaves still (some exporters write no keys for those), else the hero's rest. Without one,
	# the bone would keep whatever the previous clip left it at.
	var src_rest := {}
	for b in src_skel.get_bone_count():
		src_rest[_key(src_skel.get_bone_name(b))] = src_skel.get_bone_rest(b).basis.get_rotation_quaternion()
	var turned := {}
	for t in out.get_track_count():
		if out.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			turned[String(out.track_get_path(t)).get_slice(":", 1)] = true
	for key in bones:
		var bone: String = bones[key]
		if turned.has(bone) or key == "Hips":
			continue
		var b := hero_skel.find_bone(bone)
		var i := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(i, skel_path + ":" + bone)
		out.rotation_track_insert_key(i, 0.0, src_rest.get(key, hero_skel.get_bone_rest(b).basis.get_rotation_quaternion()))
		if not used.has(key):
			var j := out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(j, skel_path + ":" + bone)
			out.position_track_insert_key(j, 0.0, hero_skel.get_bone_rest(b).origin)
	out.set_meta("bones", used.size())
	out.set_meta("dropped", dropped.size())
	scene.free()

	var name := _clip_name(file.get_file())
	var opts: Dictionary = OPTIONS.get(name, {})
	var loops: bool = opts.get("loop", _pose_gap(out, 0.0, out.length) < LOOP_GAP)
	out.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	if hip_track >= 0:
		_travel(out, hip_track, hero_to_scene, opts.get("in_place", loops))
	if opts.has("speed"):
		out.set_meta("speed", float(opts["speed"]))
	if opts.get("no_yaw", false):
		_no_yaw(out, skel_path + ":" + bones["Hips"], r_h)
	return out


## Holds the hips' heading at its first value: the turn about the vertical (in scene space) is taken
## out of every key, leaving the lean and sway.
func _no_yaw(an: Animation, hips_path: String, r_h: Quaternion) -> void:
	for t in an.get_track_count():
		if an.track_get_type(t) != Animation.TYPE_ROTATION_3D or String(an.track_get_path(t)) != hips_path:
			continue
		var first := _twist(r_h * (an.track_get_key_value(t, 0) as Quaternion))
		for k in an.track_get_key_count(t):
			var q: Quaternion = r_h * (an.track_get_key_value(t, k) as Quaternion)
			q = first * _twist(q).inverse() * q
			an.track_set_key_value(t, k, (r_h.inverse() * q).normalized())


## The part of a rotation that turns about the vertical (swing-twist split).
func _twist(q: Quaternion) -> Quaternion:
	var t := Quaternion(0.0, q.y, 0.0, q.w)
	return t.normalized() if t.length() > 0.0001 else Quaternion.IDENTITY


## Hips are a root bone, so their track is already in skeleton space; kept as a function so
## a rig with a parent above the hips (some exports add one) is the one place to change.
func src_skel_parent_space(skel: Skeleton3D, hips: int, p: Vector3) -> Vector3:
	var parent := skel.get_bone_parent(hips)
	return p if parent < 0 else skel.get_bone_global_rest(parent) * p


## Mean rotation difference between two moments, over the rotation tracks.
func _pose_gap(an: Animation, a: float, b: float) -> float:
	var d := 0.0
	var n := 0
	for t in an.get_track_count():
		if an.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			d += 1.0 - absf(an.rotation_track_interpolate(t, a).dot(an.rotation_track_interpolate(t, b)))
			n += 1
	return d / maxi(n, 1)


## Records how far the hips travel over the ground and, for clips played in place, takes
## that travel out evenly over the clip (the sway either side of it stays).
func _travel(an: Animation, t: int, to_scene: Transform3D, in_place: bool) -> void:
	var back := to_scene.affine_inverse()
	var n := an.track_get_key_count(t)
	var first: Vector3 = to_scene * (an.track_get_key_value(t, 0) as Vector3)
	var last: Vector3 = to_scene * (an.track_get_key_value(t, n - 1) as Vector3)
	var drift := Vector3(last.x - first.x, 0.0, last.z - first.z)
	an.set_meta("travel", drift.snappedf(0.01))
	an.set_meta("speed", drift.length() / maxf(an.length, 0.001) if in_place else 0.0)
	if not in_place:
		return
	for k in n:
		var share := an.track_get_key_time(t, k) / maxf(an.length, 0.001)
		var p: Vector3 = to_scene * (an.track_get_key_value(t, k) as Vector3)
		an.track_set_key_value(t, k, back * (p - drift * share))
