extends SceneTree
## Builds the hero's "sprint" clip from his "run" (a light jog) in models/hero.scn, without new source files.
##   godot --headless --path . -s res://tools/make_sprint.gd          (writes hero.scn)
##   DRY=1 godot --headless --path . -s res://tools/make_sprint.gd    (measures only, saves nothing)
## Re-running replaces "sprint"; "run" is never touched (hero.gd measures the jump's height from it).
##
## What it does to a copy of "run" (1 Dec 2026; the user: the run was "so slow" and "looks derpy"):
## - Stride: each leg bone's rotation is pushed further from its average over the cycle (LEG), so the thighs
##   swing further and the knees fold higher behind; the arms likewise (ARM), a harder pump.
## - Lean: the three spine bones are tipped forward about the body's side axis (LEAN degrees in all), and the
##   neck and head tipped a little further down (HEAD): the jog held its chin up, which read as gawky.
## - Bounce: the hips' up-and-down is scaled by BOB (more time in the air).
## - Pace: the clip's "speed" meta (what hero.move uses so the feet do not slide) is measured from the result:
##   the speed the lower foot moves backward while it is on the ground, in the rig's own units.
## No random numbers; the same numbers give the same clip.

const HERO := "res://models/hero.scn"
const SRC := "run"
const OUT := "sprint"
const LEG := {"UpLeg": 1.55, "Leg": 1.35, "Foot": 1.2, "ToeBase": 1.0}
const ARM := {"Arm": 1.35, "ForeArm": 1.3}
const LEAN := 15.0     # degrees, shared over Spine, Spine1, Spine2
const HEAD := 8.0      # degrees on the neck and head together (positive: chin down; the lean already lowers it)
const BOB := 1.35
const SAMPLES := 120

var hero: Node3D
var ap: AnimationPlayer
var sk: Skeleton3D
var frame := 0


func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		hero = load(HERO).instantiate()
		root.add_child(hero)
		sk = hero.find_children("*", "Skeleton3D", true, false)[0]
		ap = hero.find_children("*", "AnimationPlayer", true, false)[0]
		_build()
	return false


func _build() -> void:
	var lib := ap.get_animation_library("")
	var src: Animation = lib.get_animation(SRC)
	var an: Animation = src.duplicate(true)
	var to_model := hero.global_transform.affine_inverse() * sk.global_transform
	var side_skel: Vector3 = (to_model.basis.inverse() * Vector3.RIGHT).normalized()   # the body's side axis

	for t in an.get_track_count():
		var bone := String(an.track_get_path(t).get_concatenated_subnames())
		var short := bone.substr(bone.find("_") + 1)   # mixamorig_LeftUpLeg -> LeftUpLeg
		var part := short.trim_prefix("Left").trim_prefix("Right")
		if an.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var k := 1.0
			if LEG.has(part) and short != part:
				k = LEG[part]
			elif ARM.has(part) and short != part:
				k = ARM[part]
			if k != 1.0:
				_amplify(an, t, k)
			var tip := 0.0
			if short in ["Spine", "Spine1", "Spine2"]:
				tip = LEAN / 3.0
			elif short in ["Neck", "Head"]:
				tip = HEAD / 2.0
			if tip != 0.0:
				var b := sk.find_bone(bone)
				var parent := sk.get_bone_parent(b)
				var frame_basis := sk.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis()
				var axis := (frame_basis.inverse() * side_skel).normalized()
				var turn := Quaternion(axis, deg_to_rad(tip))
				for i in an.track_get_key_count(t):
					an.track_set_key_value(t, i, (turn * an.track_get_key_value(t, i)).normalized())
		elif an.track_get_type(t) == Animation.TYPE_POSITION_3D and short == "Hips":
			_bob(an, t, to_model)

	if lib.has_animation(OUT):
		lib.remove_animation(OUT)
	lib.add_animation(OUT, an)
	var old_pace := _pace(SRC)
	var new_pace := _pace(OUT)
	# Measured pace in rig units, as the meta is stored (hero.gd multiplies by its scale_factor).
	var stored: float = src.get_meta("speed", 0.0)
	an.set_meta("speed", stored * new_pace / maxf(old_pace, 0.001))
	print("## run measured ", snappedf(old_pace, 0.001), " (meta ", snappedf(stored, 0.001), "), sprint measured ",
		snappedf(new_pace, 0.001), " -> meta ", snappedf(an.get_meta("speed"), 0.001))
	if OS.get_environment("DRY") == "":
		hero.get_parent().remove_child(hero)
		for node in hero.find_children("*", "", true, false):
			node.owner = hero
		var packed := PackedScene.new()
		packed.pack(hero)
		var err := ResourceSaver.save(packed, HERO, ResourceSaver.FLAG_COMPRESS)
		print("## saved ", HERO, " (", error_string(err), ")")
	hero.free()
	quit()


## Pushes every key of a rotation track further from the track's mean rotation by k.
func _amplify(an: Animation, t: int, k: float) -> void:
	var n := an.track_get_key_count(t)
	var first: Quaternion = an.track_get_key_value(t, 0)
	var sum := Vector4.ZERO
	for i in n:
		var q: Quaternion = an.track_get_key_value(t, i)
		if q.dot(first) < 0.0:
			q = -q
		sum += Vector4(q.x, q.y, q.z, q.w)
	sum = sum.normalized()
	var mean := Quaternion(sum.x, sum.y, sum.z, sum.w)
	for i in n:
		var q: Quaternion = an.track_get_key_value(t, i)
		var d := mean.inverse() * q
		if d.w < 0.0:
			d = -d
		var ang := d.get_angle()
		if ang < 0.0001:
			continue
		an.track_set_key_value(t, i, (mean * Quaternion(d.get_axis(), ang * k)).normalized())


## Scales the hips' up-and-down about its mean height by BOB (in model space).
func _bob(an: Animation, t: int, to_model: Transform3D) -> void:
	var n := an.track_get_key_count(t)
	var parent := sk.get_bone_parent(sk.find_bone(String(an.track_get_path(t).get_concatenated_subnames())))
	var to_space := to_model * (sk.get_bone_global_rest(parent) if parent >= 0 else Transform3D.IDENTITY)
	var mean := 0.0
	for i in n:
		mean += (to_space * (an.track_get_key_value(t, i) as Vector3)).y
	mean /= n
	for i in n:
		var p: Vector3 = to_space * (an.track_get_key_value(t, i) as Vector3)
		p.y = mean + (p.y - mean) * BOB
		an.track_set_key_value(t, i, to_space.affine_inverse() * p)


## How fast the planted foot moves backward along the body (model units per second): over the cycle,
## while a foot is the lower one and within 3 cm of the lowest point it reaches.
func _pace(clip: String) -> float:
	var to_model := hero.global_transform.affine_inverse() * sk.global_transform
	var feet := [sk.find_bone("mixamorig_LeftFoot"), sk.find_bone("mixamorig_RightFoot")]
	var length := ap.get_animation(clip).length
	ap.play(clip)
	ap.pause()
	var pos := []
	for s in SAMPLES + 1:
		ap.seek(length * s / float(SAMPLES), true)
		var row := []
		for f in feet:
			row.append(to_model * sk.get_bone_global_pose(f).origin)
		pos.append(row)
	var floor_y := INF
	for row in pos:
		for p in row:
			floor_y = minf(floor_y, p.y)
	var total := 0.0
	var count := 0
	var dt := length / SAMPLES
	var near := 0.03 * _unit()
	for s in SAMPLES:
		var lo := 0 if pos[s][0].y < pos[s][1].y else 1
		if pos[s][lo].y - floor_y > near:
			continue
		total += -(pos[s + 1][lo].z - pos[s][lo].z) / dt
		count += 1
	return total / maxf(count, 1)


## One metre in model units at the rig's own size (the clips are stored at the rig's scale).
func _unit() -> float:
	var to_model := hero.global_transform.affine_inverse() * sk.global_transform
	var lo := INF
	var hi := -INF
	for b in sk.get_bone_count():
		var y := (to_model * sk.get_bone_global_rest(b).origin).y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return (hi - lo) * 1.05 / 1.8
