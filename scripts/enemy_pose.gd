extends SkeletonModifier3D
## The posed body of a person in a fight (enemy.gd, and enemies.gd's falling bodies): runs after the AnimationPlayer
## each frame (like hero.gd's ArmPose), so nothing it sets leaks into the clips.
## - `crouch` 0..1: the hips drop and the legs fold into a deep crouch (feet stay under him), the chest leans in;
## - `arms`: a Callable(pose) the enemy uses to hang its gun on the line of fire and bring the hands to it (`reach`);
## - `dead` 0..1: the limp pose a body falls into: straight back, arms down by the sides, legs a little apart with one
##   knee bent, head lolled to one side. Directions are in the node's own frame (Y up the body, Z forward), so they
##   tip over with it; enemies.gd rotates the node to the ground while `dead` rises.
## All of it in world space through the skeleton's transform (the model is scaled), shortest-arc turns per bone.

var node: Node3D              # whose frame the pose is in (the enemy or the street person)
var crouch := 0.0
var dead := 0.0
var limp_side := 1.0          # which way the head lolls and which knee bends
var arms: Callable
var arm_drop := 0.0           # after the limp pose: how far the right hand is below the shoulder along the body (tests)

var sk: Skeleton3D
var b := {}                   # short name -> bone index

const NAMES := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "RightArm", "RightForeArm", "RightHand",
	"LeftArm", "LeftForeArm", "LeftHand", "RightUpLeg", "RightLeg", "RightFoot", "LeftUpLeg", "LeftLeg", "LeftFoot",
	"RightShoulder", "LeftShoulder"]


func bind(skeleton: Skeleton3D, owner_node: Node3D) -> void:
	sk = skeleton
	node = owner_node
	for n in NAMES:
		var i := sk.find_bone("mixamorig_" + n)
		if i >= 0:
			b[n] = i
	skeleton.add_child(self)


func _process_modification() -> void:
	if sk == null or node == null or not is_instance_valid(node):
		return
	if dead > 0.0:
		_limp(dead)
		return
	if crouch > 0.01:
		_crouch(crouch)
	if arms.is_valid():
		arms.call(self)


# --- helpers (world space) -------------------------------------------------------------------------

func at(n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b[n]).origin


func has(n: String) -> bool:
	return b.has(n)


## Turns bone `n` so its child `c` lies along `want` (world direction), by `weight` of the shortest arc.
func point(n: String, c: String, want: Vector3, weight := 1.0) -> void:
	if not b.has(n) or not b.has(c):
		return
	var inv := sk.global_transform.affine_inverse()
	var pose := sk.get_bone_global_pose(b[n])
	var now := (sk.get_bone_global_pose(b[c]).origin - pose.origin).normalized()
	var to := (inv.basis * want).normalized()
	if now.is_zero_approx() or to.is_zero_approx() or now.dot(to) < -0.9999:
		return
	var q := Quaternion(now, to)
	if weight < 1.0:
		q = Quaternion.IDENTITY.slerp(q, weight)
	pose.basis = Basis(q) * pose.basis
	sk.set_bone_global_pose(b[n], pose)


## Bends an arm ("Right" / "Left") so its wrist reaches `target` (world), elbow toward `pole` (world direction).
## Returns where the wrist ends up. (hero.gd `reach`, on this skeleton.)
func reach(side: String, target: Vector3, pole: Vector3) -> Vector3:
	var a := side + "Arm"
	var f := side + "ForeArm"
	var h := side + "Hand"
	if not (b.has(a) and b.has(f) and b.has(h)):
		return target
	var inv := sk.global_transform.affine_inverse()
	var from := sk.get_bone_global_pose(b[a]).origin
	var elbow := sk.get_bone_global_pose(b[f]).origin
	var upper := from.distance_to(elbow)
	var fore := elbow.distance_to(sk.get_bone_global_pose(b[h]).origin)
	var to := inv * target - from
	var dist := clampf(to.length(), absf(upper - fore) + 0.01 * upper, (upper + fore) * 0.999)
	var along := to.normalized()
	var out := inv.basis * pole
	out = (out - along * out.dot(along)).normalized()
	var near := clampf((upper * upper + dist * dist - fore * fore) / (2.0 * upper * dist), -1.0, 1.0)
	var bend := from + along * (upper * near) + out * (upper * sqrt(1.0 - near * near))
	var g := sk.global_transform
	point(a, f, g.basis * (bend - from))
	point(f, h, g.basis * (from + along * dist - sk.get_bone_global_pose(b[f]).origin))
	return at(h)


# --- poses -----------------------------------------------------------------------------------------

## Deep crouch: thighs forward and down, shins back and down, hips dropped by what the folded legs lose.
func _crouch(k: float) -> void:
	if not (b.has("Hips") and b.has("RightUpLeg") and b.has("LeftUpLeg")):
		return
	var f := node.global_transform.basis
	var up := f.y.normalized()
	var fwd := f.z.normalized()
	var l1 := at("RightUpLeg").distance_to(at("RightLeg"))
	var l2 := at("RightLeg").distance_to(at("RightFoot"))
	var a := deg_to_rad(72.0)
	var c := deg_to_rad(38.0)
	var drop := (l1 + l2) - (l1 * cos(a) + l2 * cos(c))
	var inv := sk.global_transform.affine_inverse()
	var hips := sk.get_bone_global_pose(b["Hips"])
	hips.origin -= (inv.basis * up).normalized() * (drop * k * inv.basis.get_scale().x)
	sk.set_bone_global_pose(b["Hips"], hips)
	for s in ["Right", "Left"]:
		var spread := (f.x.normalized() * (0.12 if s == "Left" else -0.12))
		point(s + "UpLeg", s + "Leg", (-up * cos(a) + fwd * sin(a) + spread).normalized(), k)
		point(s + "Leg", s + "Foot", (-up * cos(c) - fwd * sin(c)).normalized(), k)
	point("Spine", "Spine1", (up + fwd * 0.35).normalized(), k * 0.6)


## The limp pose, `k` of the way from the clip's last frame.
func _limp(k: float) -> void:
	var f := node.global_transform.basis.orthonormalized()
	var up := f.y
	var fwd := f.z
	var right := -f.x          # the body's own right (it faces +Z)
	var s := limp_side
	point("Spine", "Spine1", (up - fwd * 0.05).normalized(), k)
	point("Spine1", "Spine2", up, k)
	point("Spine2", "Neck", (up + right * 0.05 * s).normalized(), k)
	point("Neck", "Head", (up + right * 0.55 * s - fwd * 0.15).normalized(), k)
	# Arms down by the sides, a little out, elbows soft.
	for side in ["Right", "Left"]:
		var out := right if side == "Right" else -right
		point(side + "Shoulder", side + "Arm", (out * 0.9 + up * 0.15).normalized(), k)
		point(side + "Arm", side + "ForeArm", (-up + out * 0.28 + fwd * 0.08).normalized(), k)
		point(side + "ForeArm", side + "Hand", (-up + out * 0.12 + fwd * 0.22).normalized(), k)
	# Legs a little apart; one knee bent and fallen out.
	for side in ["Right", "Left"]:
		var out := right if side == "Right" else -right
		var bent: bool = (side == "Right") == (s > 0.0)
		if bent:
			point(side + "UpLeg", side + "Leg", (-up + fwd * 0.45 + out * 0.35).normalized(), k)
			point(side + "Leg", side + "Foot", (-up - fwd * 0.25 + out * 0.1).normalized(), k)
		else:
			point(side + "UpLeg", side + "Leg", (-up + out * 0.14).normalized(), k)
			point(side + "Leg", side + "Foot", (-up + out * 0.05).normalized(), k)
	if b.has("RightArm") and b.has("RightHand"):
		arm_drop = (at("RightArm") - at("RightHand")).dot(up)
