extends RefCounted
## What the market's bodies do on top of their clips, shared by the player (walker.gd) and the crowd (folk.gd):
## `cycle` turns a walk or run into a one-second loop that starts with the left foot furthest ahead, so any two gaits can be
## mixed in step and driven by how far a stride goes; Legs keeps planted feet where they were put, and steps them when the
## body has turned or stopped over them; Torso bends and turns the back and head; Hands puts the hands to work.

const SAMPLES := 40


static func bone(sk: Skeleton3D, suffix: String) -> int:
	for b in sk.get_bone_count():
		if sk.get_bone_name(b).trim_prefix("mixamorig_").trim_prefix("mixamorig:") == suffix:
			return b
	return -1


## A looping copy of `src`, one second long, standing on the floor (its lowest foot at 0) if `level` is given: the shift
## of the hips in the skeleton's own units. `start` is the share of the clip where the loop should begin.
static func cycle(src: Animation, start: float, sk: Skeleton3D, level: Vector3, still := false) -> Animation:
	var out := Animation.new()
	out.length = src.length if still else 1.0
	out.loop_mode = Animation.LOOP_LINEAR
	var count := maxi(SAMPLES, int(src.length * 15.0)) if still else SAMPLES
	for t in src.get_track_count():
		var kind := src.track_get_type(t)
		var path := src.track_get_path(t)
		var b := sk.find_bone(String(path.get_concatenated_subnames()))
		var hips := b >= 0 and sk.get_bone_name(b).ends_with("Hips")
		# Only turns, and where the hips are: a bone's length never changes, and clips that say so disagree by a hair.
		if not (kind == Animation.TYPE_ROTATION_3D or (kind == Animation.TYPE_POSITION_3D and hips)):
			continue
		var n := out.add_track(kind)
		out.track_set_path(n, path)
		for i in count + 1:
			var at := fposmod(start + float(i % count) / count, 1.0) * src.length
			var key := out.length * i / count
			if kind == Animation.TYPE_ROTATION_3D:
				out.rotation_track_insert_key(n, key, src.rotation_track_interpolate(t, at))
			else:
				out.position_track_insert_key(n, key, src.position_track_interpolate(t, at) + level)
	return out


## Where in a clip the left foot is furthest ahead of the right (0 to 1), and the lowest a sole goes in it, both in the
## frame of `body` (which faces +Z). Reads the clip by posing the skeleton; the caller's player writes over it after.
static func read(anim: AnimationPlayer, clip: String, sk: Skeleton3D, body: Node3D) -> Dictionary:
	var l := bone(sk, "LeftFoot")
	var r := bone(sk, "RightFoot")
	var toes := [bone(sk, "LeftToeBase"), bone(sk, "RightToeBase")]
	var into := body.global_transform.affine_inverse() * sk.global_transform
	var best := -INF
	var out := {"start": 0.0, "low": INF}
	anim.play(clip, 0.0)
	var length := anim.current_animation_length
	for i in 32:
		anim.seek(length * i / 32.0, true)
		var ahead := (into * sk.get_bone_global_pose(l).origin).z - (into * sk.get_bone_global_pose(r).origin).z
		if ahead > best:
			best = ahead
			out["start"] = i / 32.0
		for t: int in toes:
			out["low"] = minf(out["low"], (into * sk.get_bone_global_pose(t).origin).y)
	return out


## Turns `b` so that its child points along `want` (skeleton space).
static func point(sk: Skeleton3D, b: int, child: int, want: Vector3) -> void:
	var p := sk.get_bone_global_pose(b)
	var have := sk.get_bone_global_pose(child).origin - p.origin
	if have.length_squared() < 1e-12 or want.length_squared() < 1e-12:
		return
	sk.set_bone_global_pose(b, Transform3D(Basis(Quaternion(have.normalized(), want.normalized())) * p.basis, p.origin))


## Two bones reaching: `a` and `b` turned so `c` gets to `to`, bending towards `pole`. All in skeleton space.
static func reach(sk: Skeleton3D, a: int, b: int, c: int, to: Vector3, pole: Vector3) -> void:
	var pa := sk.get_bone_global_pose(a).origin
	var pb := sk.get_bone_global_pose(b).origin
	var pc := sk.get_bone_global_pose(c).origin
	var l1 := pa.distance_to(pb)
	var l2 := pb.distance_to(pc)
	var way := to - pa
	var d := clampf(way.length(), absf(l1 - l2) * 1.05 + 1e-4, (l1 + l2) * 0.997)
	var dir := way.normalized()
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var cs := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var mid := pa + dir * l1 * cs + bend * l1 * sqrt(maxf(0.0, 1.0 - cs * cs))
	point(sk, a, b, mid - pa)
	point(sk, b, c, pa + dir * d - mid)


## Feet. A clip only knows its own pace on a straight line; a body that speeds up, stops, turns or steps aside drags its
## feet. So while a foot is down, whatever it would have slid is taken off again (`off`, metres on the floor, and `twist`);
## in the air that is let go. Standing still, a foot left too far from where the pose wants it takes a step there, one
## foot at a time.
class Legs extends SkeletonModifier3D:
	var m: Script               # this file: an inner class cannot call its outer functions by name
	const DOWN := 0.035         # m above its lowest: a sole this near the floor is on it
	const FAR := 0.09           # m out of place before a standing foot steps
	const SPUN := 0.42          # rad
	const LIMIT := 0.15         # m: on the move, a foot this far out gives up its place and steps
	const TWIST := 0.65         # rad: the same
	const STEP := 0.30          # s
	const QUICK := 0.17         # s, on the move
	var body: Node3D            # the node that carries the model, facing +Z, at floor height
	var moving := 0.0           # m/s, set by the owner
	var legs: Array = []        # [thigh, shin, foot, toe, off, twist, last toe, last heel, stepping (s left), from off, from twist, step length s]
	var toe_low := 0.03
	var heel_low := 0.10
	var _drop := 0.0
	var _hips := -1
	var _yaw := 0.0
	var _fresh := true
	var _next := 0
	var stepped := Callable()

	func setup(sk: Skeleton3D, carrier: Node3D) -> void:
		body = carrier
		m = load("res://rehaul/market/motion.gd")
		_hips = m.bone(sk, "Hips")
		for side: String in ["Left", "Right"]:
			var ids := []
			for n: String in ["UpLeg", "Leg", "Foot", "ToeBase"]:
				ids.append(m.bone(sk, side + n))
			legs.append(ids + [Vector3.ZERO, 0.0, Vector3.ZERO, Vector3.ZERO, 0.0, Vector3.ZERO, 0.0, STEP])
		var into := body.global_transform.affine_inverse() * sk.global_transform
		toe_low = INF
		heel_low = INF
		for l: Array in legs:
			toe_low = minf(toe_low, (into * sk.get_bone_global_pose(l[3]).origin).y)
			heel_low = minf(heel_low, (into * sk.get_bone_global_pose(l[2]).origin).y)

	func reset() -> void:
		_fresh = true

	func _process_modification() -> void:
		var sk := get_skeleton()
		var out := sk.global_transform
		var into := out.affine_inverse()
		var delta := get_process_delta_time()
		var floor_y := body.global_position.y
		var yaw := body.global_rotation.y
		var spun := wrapf(yaw - _yaw, -PI, PI)
		_yaw = yaw
		var still := moving < 0.12
		var goals := []
		for i in 2:
			var l: Array = legs[i]
			var heel := out * sk.get_bone_global_pose(l[2]).origin
			var toe := out * sk.get_bone_global_pose(l[3]).origin
			if _fresh or toe.distance_to(l[6]) > 0.6:
				l[4] = Vector3.ZERO
				l[5] = 0.0
				l[8] = 0.0
			else:
				var toe_down := toe.y - floor_y < toe_low + DOWN
				var heel_down := heel.y - floor_y < heel_low + DOWN
				if l[8] > 0.0:            # taking a step to where the pose has the foot
					l[8] = maxf(0.0, float(l[8]) - delta)
					var k := smoothstep(0.0, 1.0, 1.0 - float(l[8]) / float(l[11]))
					l[4] = (l[9] as Vector3) * (1.0 - k)
					l[5] = float(l[10]) * (1.0 - k)
					if l[8] == 0.0 and stepped.is_valid():
						stepped.call()
				elif toe_down or heel_down:
					var went: Vector3 = (toe - l[6]) if toe_down else (heel - l[7])
					went.y = 0.0
					l[4] = (l[4] as Vector3) - went
					l[5] = float(l[5]) - spun
				else:
					var ease_out := exp(-13.0 * delta)
					l[4] = (l[4] as Vector3) * ease_out
					l[5] = float(l[5]) * ease_out
				l[5] = clampf(l[5], -1.1, 1.1)
				var far: float = (l[4] as Vector3).length()
				var spin := absf(float(l[5]))
				var other: Array = legs[1 - i]
				if l[8] == 0.0 and (toe_down or heel_down):
					var go := false
					if still:
						# One at a time, the one that is further out first.
						go = (far > FAR or spin > SPUN) and other[8] < STEP * 0.3 and (other[8] > 0.0 \
								or far + spin * 0.2 >= (other[4] as Vector3).length() + absf(float(other[5])) * 0.2)
					else:
						go = (far > LIMIT or spin > TWIST) and other[8] < QUICK * 0.5
					if go:
						l[11] = STEP if still else QUICK
						l[8] = l[11]
						l[9] = l[4]
						l[10] = l[5]
				l[4] = (l[4] as Vector3).limit_length(0.3)
			l[6] = toe
			l[7] = heel
			var up := sin(clampf(float(l[8]) / float(l[11]), 0.0, 1.0) * PI) * (0.045 + 0.12 * (l[9] as Vector3).length()) if l[8] > 0.0 else 0.0
			goals.append(heel + (l[4] as Vector3) + Vector3.UP * up)
		_fresh = false
		# Legs have a length: if a planted foot is out of reach the hips come down to it.
		var need := 0.0
		for i in 2:
			var l: Array = legs[i]
			var hip := out * sk.get_bone_global_pose(l[0]).origin
			var knee := out * sk.get_bone_global_pose(l[1]).origin
			var long := (hip.distance_to(knee) + knee.distance_to(out * sk.get_bone_global_pose(l[2]).origin)) * 0.992
			var g: Vector3 = goals[i]
			var flat := Vector2(g.x - hip.x, g.z - hip.z).length()
			need = maxf(need, hip.y - g.y - sqrt(maxf(0.0, long * long - flat * flat)))
		_drop = lerpf(_drop, clampf(need, 0.0, 0.09), 1.0 - exp(-18.0 * delta))
		if _drop > 0.001:
			var h := sk.get_bone_global_pose(_hips)
			sk.set_bone_global_pose(_hips, Transform3D(h.basis, h.origin + into.basis * Vector3(0.0, -_drop, 0.0)))
		var up_sk := (into.basis * Vector3.UP).normalized()
		var ahead := body.global_basis.z
		for i in 2:
			var l: Array = legs[i]
			if _drop < 0.001 and l[8] == 0.0 and (l[4] as Vector3).length_squared() < 1e-6 and absf(float(l[5])) < 0.01:
				continue
			var foot := sk.get_bone_global_pose(l[2]).basis
			var a := sk.get_bone_global_pose(l[0]).origin
			var c := sk.get_bone_global_pose(l[2]).origin
			var k := sk.get_bone_global_pose(l[1]).origin
			var line := (c - a).normalized()
			var bend := (k - a) - line * (k - a).dot(line)
			# The knee goes the way the clip bends it, and the way the foot points once that is nearly straight.
			var fore := (into.basis * (Basis(Vector3.UP, float(l[5]) * 0.6) * ahead)).normalized()
			var pole := bend.normalized() * clampf(bend.length() / a.distance_to(k) * 6.0, 0.0, 1.0) + fore * 0.6
			_reach(sk, l, into * (goals[i] as Vector3), Basis(up_sk, float(l[5]) * 0.6) * pole)
			var p := sk.get_bone_global_pose(l[2])
			sk.set_bone_global_pose(l[2], Transform3D(Basis(up_sk, float(l[5])) * foot, p.origin))

	func _reach(sk: Skeleton3D, l: Array, to: Vector3, pole: Vector3) -> void:
		m.reach(sk, l[0], l[1], l[2], to, pole)


## The back and the head, eased towards what the owner asks for. Angles in radians: bow forward, turn (left +), tip
## (to his left +); `look` and `nod` are the head's own turn and dip beyond the shoulders.
class Torso extends SkeletonModifier3D:
	var m: Script               # this file: an inner class cannot call its outer functions by name
	var body: Node3D
	var bow := 0.0
	var turn := 0.0
	var tip := 0.0
	var look := 0.0
	var nod := 0.0
	var quick := 7.0
	var breath := 0.0           # how deep; adds to what the clip has
	var spine: Array = []
	var head: Array = []
	var now := [0.0, 0.0, 0.0, 0.0, 0.0]
	var _t := 0.0

	func setup(sk: Skeleton3D, carrier: Node3D) -> void:
		body = carrier
		m = load("res://rehaul/market/motion.gd")
		for n: String in ["Spine", "Spine1", "Spine2"]:
			spine.append(m.bone(sk, n))
		for n: String in ["Neck", "Head"]:
			head.append(m.bone(sk, n))
		_t = randf() * 10.0

	func _process_modification() -> void:
		var sk := get_skeleton()
		var delta := get_process_delta_time()
		_t += delta
		var k := 1.0 - exp(-quick * delta)
		var want := [bow, turn, tip, look, nod]
		for i in 5:
			now[i] = lerpf(now[i], want[i], k)
		var into := sk.global_basis.inverse()
		var up := (into * Vector3.UP).normalized()
		var right := (into * -body.global_basis.x).normalized()     # facing +Z, his right is -X
		var fore := (into * body.global_basis.z).normalized()
		var b: float = float(now[0]) + sin(_t * 1.7) * breath
		# A positive turn about his left-hand axis bows him forward.
		if absf(b) + absf(float(now[1])) + absf(float(now[2])) > 0.004:
			var r := Basis(up, float(now[1]) / 3.0) * Basis(right, -b / 3.0) * Basis(fore, -float(now[2]) / 3.0)
			for s: int in spine:
				if s >= 0:
					var p := sk.get_bone_global_pose(s)
					sk.set_bone_global_pose(s, Transform3D(r * p.basis, p.origin))
		if absf(float(now[3])) + absf(float(now[4])) > 0.004:
			for i in 2:
				if head[i] >= 0:
					var share := 0.4 if i == 0 else 0.6
					var p := sk.get_bone_global_pose(head[i])
					sk.set_bone_global_pose(head[i], Transform3D(Basis(up, float(now[3]) * share) * Basis(right, -float(now[4]) * share) * p.basis, p.origin))


## Hands to a place: elbow down and a little out, the hand pointed at what it is doing, fingers closed round a tool.
class Hands extends SkeletonModifier3D:
	var m: Script               # this file: an inner class cannot call its outer functions by name
	var body: Node3D
	var arms := {}                                               # side -> [upper arm, forearm, hand, first finger joint]
	var fingers := {}                                            # side -> the index finger's joints, then the thumb's first
	var at := {"Right": Vector3.ZERO, "Left": Vector3.ZERO}      # where the wrist goes, world
	var aim := {"Right": Vector3.ZERO, "Left": Vector3.ZERO}     # what the hand points at, world
	var weight := {"Right": 0.0, "Left": 0.0}
	var grip := {"Right": 0.0, "Left": 0.0}                      # 0 open to 1 closed
	var tool: Node3D                                             # held in the right hand, its -Z towards `tool_aim`
	var tool_aim := Vector3.ZERO
	var other: Node3D                                            # something in the left hand, upright
	var head := -1
	var head_at := Vector3.ZERO                                  # where the head is once the back has bent, world

	func setup(sk: Skeleton3D, carrier: Node3D) -> void:
		body = carrier
		m = load("res://rehaul/market/motion.gd")
		head = m.bone(sk, "Head")
		head_at = sk.global_transform * sk.get_bone_global_pose(head).origin
		for side: String in ["Right", "Left"]:
			arms[side] = [m.bone(sk, side + "Arm"), m.bone(sk, side + "ForeArm"), m.bone(sk, side + "Hand"), m.bone(sk, side + "HandIndex1")]
			fingers[side] = [m.bone(sk, side + "HandIndex1"), m.bone(sk, side + "HandIndex2"), m.bone(sk, side + "HandIndex3"), m.bone(sk, side + "HandThumb1")]

	func _process_modification() -> void:
		var sk := get_skeleton()
		var into := sk.global_transform.affine_inverse()
		head_at = sk.global_transform * sk.get_bone_global_pose(head).origin
		for side: String in arms:
			var w: float = weight[side]
			if w < 0.01:
				continue
			w = smoothstep(0.0, 1.0, w)
			var a: Array = arms[side]
			var hand := sk.get_bone_global_pose(a[2])
			var out := body.global_basis.x * (-1.0 if side == "Right" else 1.0)
			var pole := (into.basis * (Vector3.DOWN + out * 0.38 - body.global_basis.z * 0.25)).normalized()
			m.reach(sk, a[0], a[1], a[2], hand.origin.lerp(into * (at[side] as Vector3), w), pole)
			var from := sk.get_bone_global_pose(a[2])
			if a[3] >= 0:
				var is_now := (sk.get_bone_global_pose(a[3]).origin - from.origin).normalized()
				var fore := (from.origin - sk.get_bone_global_pose(a[1]).origin).normalized()
				var to := ((into * (aim[side] as Vector3)) - from.origin).normalized()
				# A wrist bends about 60 degrees and no further.
				var bent := fore.angle_to(to)
				if bent > 1.05:
					to = fore.slerp(to, 1.05 / bent)
				m.point(sk, a[2], a[3], is_now.slerp(to, w))
			var g: float = float(grip[side]) * w
			if g > 0.02 and fingers[side][0] >= 0 and fingers[side][3] >= 0:
				var h := sk.get_bone_global_pose(a[2]).origin
				var along := (sk.get_bone_global_pose(fingers[side][0]).origin - h).normalized()
				var thumb := (sk.get_bone_global_pose(fingers[side][3]).origin - h).normalized()
				var across := (thumb - along * thumb.dot(along)).normalized()      # to the thumb's side
				var turn := -1.0 if side == "Right" else 1.0
				for j in 3:
					var f: int = fingers[side][j]
					if f >= 0:
						var p := sk.get_bone_global_pose(f)
						sk.set_bone_global_pose(f, Transform3D(Basis(across, turn * g * [0.9, 1.1, 0.7][j]) * p.basis, p.origin))
		var show := sk.global_transform
		if tool != null:
			var a: Array = arms["Right"]
			var h := show * sk.get_bone_global_pose(a[2]).origin
			if a[3] >= 0:
				h = h.lerp(show * sk.get_bone_global_pose(a[3]).origin, 0.85)
			tool.global_position = h
			if h.distance_to(tool_aim) > 0.02:
				tool.look_at(tool_aim, Vector3.UP if absf((tool_aim - h).normalized().y) < 0.97 else body.global_basis.z)
		if other != null:
			var a: Array = arms["Left"]
			var h := show * sk.get_bone_global_pose(a[2]).origin
			if a[3] >= 0:
				h = h.lerp(show * sk.get_bone_global_pose(a[3]).origin, 0.9)
			other.global_position = h
			other.global_rotation.y = body.global_rotation.y
