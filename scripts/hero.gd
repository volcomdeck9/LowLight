extends Node3D
## The player's stand-in body, seen in the third-person view (idle, walk, run,
## jump). Built from models/hero.scn (tools/swap_hero.gd): a full-detail model with colours baked
## into its vertices, drawn like the street characters: no vertex wobble,
## smooth animation and a strong base light.
##
## While a gun is out (foot.gd) the arms are posed on top of whatever clip is playing: a
## SkeletonModifier3D runs after the animation each frame and calls `poser`, which uses
## `shoulder` and `reach` to put the hands where the gun is. Nothing is posed while `poser`
## is unset, so the clips play untouched with the gun put away.

const MODEL := preload("res://models/hero.scn")
const Tex := preload("res://scripts/textures.gd")
const HEIGHT := 1.8
const SOLE := 0.01

var anim: AnimationPlayer
var skeleton: Skeleton3D
var model: Node3D
var material: ShaderMaterial
var scale_factor := 1.0
var to_model := Transform3D.IDENTITY   # skeleton space -> model space
var ground := {}       # clip -> ground level in model units
var pace := {}         # clip -> natural speed over the ground, metres per second
var clip := ""
var hold := false      # test hook: freeze on a chosen pose (LOWLIGHT_CLIP)
var poser := Callable()   # called with this body after the clip is applied each frame (foot.gd poses the arms)
var arms := {}         # "Right" / "Left" -> [upper arm, forearm, hand] bone numbers
var grounded := false  # set by player.gd each tick: standing on the floor (not seated, lying or in the air)
var floor_gap := INF   # set by player.gd while falling: metres from his feet down to the floor (INF: none near)
var feet: Array[int] = []   # foot and toe bones, for keeping the soles out of the floor
## First person with a gun out (player.gd sets it): the body is drawn so his arms hold the gun in view, with
## the neck and head shrunk to nothing so the camera, at eye height, is not inside them.
var headless := false
var neck := -1
const SHRUNK := 0.001
# Height of the model under the body. Each clip has its own (`ground`); on a clip change it
# eases from the old one to the new over the same time as the pose blend, so the body does not
# pop (since the 29 Nov body swap every clip is stored standing on the floor, so the heights are close). On the floor
# `_plant` also lifts it so no foot goes through the floor, and lets it back down at FEET_SETTLE.
var base_from := 0.0
var base_to := 0.0
var base_left := 0.0
var base_time := 0.0
var lift := 0.0        # how far `_plant` has the model raised above the clip height
var follow_left := 0.0 # seconds left of a clip change, in which the feet decide the height on the floor
const FEET_SETTLE := 0.6   # m/s: how fast a lift eases back down


## Runs after the AnimationPlayer has written the frame's pose, so what it sets is not
## overwritten and does not leak into the clips.
## Runs first after the animation: keeps the feet on the floor (`_plant`), so the arms are
## posed from where the body ends up.
class FeetPlant extends SkeletonModifier3D:
	var body

	func _process_modification() -> void:
		body._plant(get_process_delta_time())

class ArmPose extends SkeletonModifier3D:
	var body

	func _process_modification() -> void:
		if body.headless and body.neck >= 0:
			body._shrink(body.neck)
		if body.poser.is_valid():
			body.poser.call(body)

## The cigarette (smoking, player.gd): a filter, a paper stick and an ember, carried in the
## right hand. It is not parented to the skeleton (that sits under scaled, turned nodes); it is
## moved to the hand bone each frame while shown.
var cig: Node3D
var ember: MeshInstance3D
var hand := -1
var mats: Array = []   # every material on the body, for re-lighting (player.gd "mats" meta)
var _extra_mats: Array = []   # the textured body's own materials (pack body), also re-lit
## The phone's CHEATS OUTFIT 1-10 (4 Dec 2026, the user): looks from the street people's pack for this body (m_pants):
## [outfit, head, face], files in models/people/outfits|heads|faces. Faces match the outfit's skin band (people.gd
## FACE_BAND); 1 is the look tools/swap_hero.gd built. `apply_look`; the choice is Game.hero_look (saved).
const LOOKS := [
	["m_guard", "m_head8", "m_5"], ["m_pants1", "m_head1", "m_1"], ["m_pants2", "m_head2", "m_9"],
	["m_pants3", "m_head3", "m_3"], ["m_pants4", "m_head4", "m_20"], ["m_pants5", "m_head5", "m_2"],
	["m_pants6", "m_head6", "m_3"], ["m_pants7", "m_head7", "m_11"], ["m_pants8", "m_head9", "m_14"],
	["m_scrubs1", "m_head10", "m_25"],
]
const Normals := preload("res://scripts/normals.gd")
const CIG_GRIP := Vector3(0.0, 0.085, 0.025)   # from the hand bone, metres in the bone's frame
## Gait changes (17 Dec 2026): each walking loop's stride point (`stride`, _measure_stride) lines the new loop up with
## the old, so the feet stay in step through the blend.
const STRIDE_SAMPLES := 48
var stride := {}             # clip -> share of its length where the left foot is furthest ahead
var _feet := [-1, -1]


func setup(world) -> void:
	model = MODEL.instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	# The skeleton sits under scaled, turned nodes (Mixamo rigs are in centimetres
	# and Z-up here), so bone positions are brought into the model's space first.
	to_model = model.global_transform.affine_inverse() * skeleton.global_transform
	var low := INF
	var high := -INF
	for b in skeleton.get_bone_count():
		var y := (to_model * skeleton.get_bone_global_rest(b).origin).y
		low = minf(low, y)
		high = maxf(high, y)
	# Bones stop at the toes and the top of the head bone; allow for sole and hair.
	scale_factor = HEIGHT / maxf((high - low) * 1.05, 0.001)
	model.scale = Vector3.ONE * scale_factor

	var rng := RandomNumberGenerator.new()
	material = world.mat(Tex.noise(rng, Color(1, 1, 1), 0.0))
	material.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
	material.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
	material.set_meta("light_cap", world.SIGN_LIGHTS)
	var extra_mats: Array = []
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		mi.lod_bias = 8.0
		if mi.has_meta("tex"):   # a body from the street people's pack (tools/swap_hero.gd HERO_LOOK): textured
			var m: ShaderMaterial = world.mat(load(mi.get_meta("tex")))
			m.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
			m.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
			m.set_meta("light_cap", world.SIGN_LIGHTS)
			mi.material_override = m
			extra_mats.append(m)
		else:
			mi.material_override = material

	_feet = [_bone_ending("LeftFoot"), _bone_ending("RightFoot")]
	for name in anim.get_animation_list():
		ground[name] = _measure_ground(name)
		# How fast each clip's feet cover ground at this body's size.
		pace[name] = float(anim.get_animation(name).get_meta("speed", 0.0)) * scale_factor
		if pace[name] > 0.05 and anim.get_animation(name).loop_mode != Animation.LOOP_NONE:
			stride[name] = _measure_stride(name)
	ground["jump"] = ground["run"]   # feet are off the floor for most of it; stand where the run stands
	_extra_mats = extra_mats
	if Game.hero_look != 0:
		apply_look(Game.hero_look)
	_make_cig(world)
	play("idle", 1.0)
	_find_arms()


## Finds the arm bones by the end of their names (any Mixamo prefix) and adds the modifier.
func _find_arms() -> void:
	for side in ["Right", "Left"]:
		var chain := [-1, -1, -1]
		for b in skeleton.get_bone_count():
			var bone := skeleton.get_bone_name(b)
			if bone.ends_with(side + "Arm"):
				chain[0] = b
			elif bone.ends_with(side + "ForeArm"):
				chain[1] = b
			elif bone.ends_with(side + "Hand"):
				chain[2] = b
		if chain.min() >= 0:
			arms[side] = chain
	for b in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(b)
		if bone.ends_with("Neck"):
			neck = b
		if bone.ends_with("Foot") or bone.ends_with("ToeBase") or bone.ends_with("Toe_End"):
			feet.append(b)
	var plant := FeetPlant.new()
	plant.body = self
	skeleton.add_child(plant)
	var pose := ArmPose.new()
	pose.body = self
	skeleton.add_child(pose)


## Shrinks a bone (and everything hung on it) to a point at its joint, for this frame only.
func _shrink(bone: int) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = pose.basis * Basis.from_scale(Vector3.ONE * SHRUNK)
	skeleton.set_bone_global_pose(bone, pose)


## Where a shoulder joint is now, in the world. `side` is "Right" or "Left".
func shoulder(side: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(arms[side][0]).origin


## Bends one arm so its wrist reaches `target` (world), the elbow leaning toward `pole` (a
## world direction); an arm too short points straight at it. Returns where the wrist ends up.
## Only for `poser`: outside the modifier the next animation frame would undo it.
func reach(side: String, target: Vector3, pole: Vector3) -> Vector3:
	var chain: Array = arms[side]
	var inv := skeleton.global_transform.affine_inverse()
	var from := skeleton.get_bone_global_pose(chain[0]).origin
	var elbow := skeleton.get_bone_global_pose(chain[1]).origin
	var upper := from.distance_to(elbow)
	var fore := elbow.distance_to(skeleton.get_bone_global_pose(chain[2]).origin)
	var to := inv * target - from
	var dist := clampf(to.length(), absf(upper - fore) + 0.01 * upper, (upper + fore) * 0.999)
	var along := to.normalized()
	var out := inv.basis * pole
	out = (out - along * out.dot(along)).normalized()
	# The elbow sits on the circle both bone lengths allow, on the pole's side.
	var near := clampf((upper * upper + dist * dist - fore * fore) / (2.0 * upper * dist), -1.0, 1.0)
	var bend := from + along * (upper * near) + out * (upper * sqrt(1.0 - near * near))
	_point(chain[0], chain[1], bend - from)
	_point(chain[1], chain[2], from + along * dist - skeleton.get_bone_global_pose(chain[1]).origin)
	return skeleton.global_transform * skeleton.get_bone_global_pose(chain[2]).origin


## Turns `bone` by the shortest arc that lines its child up with `want` (skeleton space).
func _point(bone: int, child: int, want: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var now := (skeleton.get_bone_global_pose(child).origin - pose.origin).normalized()
	want = want.normalized()
	if now.is_zero_approx() or want.is_zero_approx() or now.dot(want) < -0.9999:
		return
	pose.basis = Basis(Quaternion(now, want)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


## True if the body has a clip of that name (clips come from tools/import_anims.gd).
func has(name: String) -> bool:
	return anim.has_animation(name)


func length(name: String) -> float:
	return anim.get_animation(name).length if anim.has_animation(name) else 0.0


func _make_cig(world) -> void:
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).ends_with("RightHand"):
			hand = b
	cig = Node3D.new()
	cig.visible = false
	cig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved to the hand every frame (_process)
	add_child(cig)
	var paper: ShaderMaterial = world.mat(Tex.noise(RandomNumberGenerator.new(), Color(0.92, 0.9, 0.86), 0.02))
	var filter: ShaderMaterial = world.mat(Tex.noise(RandomNumberGenerator.new(), Color(0.78, 0.52, 0.28), 0.05))
	# Oversized on purpose (about twice a real one): at 320 x 240 a true-to-life stick is under a pixel.
	for part in [[paper, 0.07, 0.0], [filter, 0.028, -0.049]]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.018, 0.018, part[1])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = part[0]
		mi.position.z = part[2]
		cig.add_child(mi)
	# The ember: an all-self-lit texel (alpha 0), so it glows in the dark.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.42, 0.12, 0.0))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.02, 0.02, 0.014)
	ember = MeshInstance3D.new()
	ember.mesh = mesh
	ember.material_override = world.mat(ImageTexture.create_from_image(img))
	ember.position.z = 0.041
	cig.add_child(ember)
	for m in [paper, filter]:
		m.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))   # lit like the body, or it is a dark speck
		m.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
		m.set_meta("light_cap", world.SIGN_LIGHTS)
	mats = [material, paper, filter, ember.material_override] + _extra_mats


func show_cig(on: bool) -> void:
	cig.visible = on and hand >= 0


## Where the lit end is, for the smoke (player.gd).
func ember_pos() -> Vector3:
	return ember.global_position


func _process(_delta: float) -> void:
	if cig == null or not cig.visible:
		return
	var bone := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
	var basis := bone.basis.orthonormalized()
	# Held between the fingers, pointing out across the palm.
	cig.global_transform = Transform3D(basis * Basis(Vector3.RIGHT, PI / 2.0), bone.origin + basis * CIG_GRIP)


## Where in a walking loop (0 to 1 of its length) the left foot is furthest ahead of the right: the same moment of the
## stride in every gait, so a change of gait carries on from it instead of starting the new clip from its top (which
## restarted the stride: a skipped or doubled step at every walk-to-run). The model faces +Z.
func _measure_stride(name: String) -> float:
	if _feet[0] < 0 or _feet[1] < 0:
		return 0.0
	anim.play(name)
	var length := anim.current_animation_length
	var best := -INF
	var at := 0.0
	for i in STRIDE_SAMPLES:
		anim.seek(length * float(i) / STRIDE_SAMPLES, true)
		var ahead := (to_model * skeleton.get_bone_global_pose(_feet[0]).origin).z \
			- (to_model * skeleton.get_bone_global_pose(_feet[1]).origin).z
		if ahead > best:
			best = ahead
			at = float(i) / STRIDE_SAMPLES
	return at


func _bone_ending(suffix: String) -> int:
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).ends_with(suffix):
			return b
	return -1


## Lowest point the feet reach in a clip, so the soles sit on the ground.
func _measure_ground(name: String) -> float:
	anim.play(name)
	var lowest: Array[float] = []
	var length := anim.current_animation_length
	for i in 24:
		anim.seek(length * float(i) / 24.0, true)
		var low := INF
		for b in skeleton.get_bone_count():
			low = minf(low, (to_model * skeleton.get_bone_global_pose(b).origin).y)
		lowest.append(low)
	lowest.sort()
	return lowest[lowest.size() / 4] - SOLE


func play(name: String, rate: float) -> void:
	if hold:
		return
	anim.speed_scale = rate
	if name == clip:
		return
	# From one gait to another (walk, sprint, the gun walks and runs): start the new loop at the same moment of the
	# stride, so the feet carry on through the blend.
	var step := NAN
	if stride.has(name) and stride.has(clip) and anim.current_animation == clip and anim.current_animation_length > 0.0:
		step = fposmod(anim.current_animation_position / anim.current_animation_length - float(stride[clip]), 1.0)
	clip = name
	anim.play(name, 0.18)
	if not is_nan(step):
		anim.seek(fposmod(step + float(stride[name]), 1.0) * anim.current_animation_length)
	_ease_base(name, 0.18)


## Test hook: show one moment of a clip and stay there.
func pose(name: String, at: float) -> void:
	hold = true
	clip = name
	anim.play(name)
	anim.seek(at, true)
	anim.pause()
	_ease_base(name, 0.0)


## Plays a moving clip at the rate that matches a speed over the ground, so the
## feet do not slide (within limits: a walk can only be hurried so far).
func move(name: String, speed: float) -> void:
	var natural: float = pace.get(name, 0.0)
	play(name, clampf(speed / natural, 0.6, 1.8) if natural > 0.05 else 1.0)


## Plays a clip from its first frame, even if it is already playing (gestures, player.gd).
func once(name: String, from := 0.0, rate := 1.0) -> void:
	if hold or not has(name):
		return
	clip = name
	anim.speed_scale = rate   # below 0 plays it backwards from `from`
	anim.play(name, 0.15)
	anim.seek(from)
	_ease_base(name, 0.15)


## Starts the jump clip from its first frame. It does not loop; the player
## script goes back to idle, walk or run once he lands.
func jump() -> void:
	if hold:
		return
	clip = "jump"
	anim.speed_scale = 1.0
	anim.play("jump", 0.08)
	anim.seek(0.0)
	_ease_base("jump", 0.08)


## True while a one-shot clip (the jump, a gesture) still has frames to play.
func playing(name: String) -> bool:
	return clip == name and anim.current_animation == name and anim.is_playing() \
		and anim.current_animation_position < anim.current_animation_length - 0.02


## Starts the model's height easing to the new clip's over `blend` seconds (the pose blend's time).
func _ease_base(name: String, blend: float) -> void:
	base_from = _base()
	base_to = -float(ground[name]) * scale_factor
	base_time = blend / maxf(absf(anim.speed_scale), 0.05)   # the blend runs at the clip's rate
	base_left = base_time
	# The pose does not blend evenly (it holds near the old clip, then drops), so for a while
	# longer than the blend the feet set the height while he stands on the floor.
	# Only where the two clips stand at different heights (the imported clips against idle, walk,
	# run and jump); between those four the eased height is right and a run keeps its stride.
	follow_left = base_time * 2.0 + 0.05 if absf(base_to - base_from) > 0.05 else 0.0
	if blend <= 0.0:
		base_from = base_to
		lift = 0.0
		model.position.y = base_to


## The clip height now, part way through its ease.
func _base() -> float:
	if base_left <= 0.0 or base_time <= 0.0:
		return base_to
	var t := 1.0 - base_left / base_time
	return lerpf(base_from, base_to, t)


## Each frame after the animation: the model's height is the eased clip height, raised where a
## foot would go through the floor (the jump's legs reaching down to land, a pose that snaps in
## lower than its clip height). Coming down near the floor the feet meet the floor before the body
## does, so the landing is taken in the legs instead of a pop. A raise is at once; it settles back
## to the clip height at FEET_SETTLE, never below it. During a change between clips that stand at
## different heights (`follow_left`) the feet alone set the height while he is on the floor.
func _plant(delta: float) -> void:
	if hold:
		return
	base_left = maxf(0.0, base_left - delta)
	follow_left = maxf(0.0, follow_left - delta)
	var base := _base()
	var need := -INF
	var gap := 0.0 if grounded else floor_gap
	if gap < 1.0 and not feet.is_empty():
		var low := INF
		for b in feet:
			low = minf(low, (to_model * skeleton.get_bone_global_pose(b).origin).y)
		# A sole on the floor: model height + low * scale = SOLE * scale - gap.
		need = (SOLE - low) * scale_factor - gap
	if grounded and follow_left > 0.0 and need > -INF:
		model.position.y = need   # mid clip change on the floor: soles on the floor, up or down
		lift = maxf(0.0, need - base)
		return
	lift = maxf(maxf(0.0, need - base), lift - FEET_SETTLE * delta)
	model.position.y = base + lift


## Puts on look `i` of LOOKS: the body's outfit texture, the head mesh and the face texture (tinted toward the outfit's
## skin, as people.gd does; look 0 keeps its own untinted face). Materials are kept, only their textures change.
func apply_look(i: int) -> void:
	if model == null:
		return
	var look: Array = LOOKS[clampi(i, 0, LOOKS.size() - 1)]
	var cat: Dictionary = {}
	if ResourceLoader.exists("res://models/people/catalogue.tres"):
		cat = (load("res://models/people/catalogue.tres") as Resource).get_meta("people", {})
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		var m := mi.material_override as ShaderMaterial
		if m == null or not mi.has_meta("tex"):
			continue
		var tex: Texture2D
		if mi.get_parent() is BoneAttachment3D:   # the head
			mi.mesh = load("res://models/people/heads/%s.res" % look[1])
			tex = load("res://models/people/faces/%s.png" % look[2])
			var tint := Color.WHITE
			if i != 0 and cat.has("outfits") and cat["outfits"].has(look[0]):
				var tone: Color = cat["outfits"][look[0]]["tone"]
				for f in cat["faces"]["m"]:
					if str(f["path"]).get_file().get_basename() == look[2]:
						var ft: Color = f["tone"]
						tint = Color(clampf(tone.r / maxf(ft.r, 0.01), 0.7, 1.3), clampf(tone.g / maxf(ft.g, 0.01), 0.7, 1.3),
							clampf(tone.b / maxf(ft.b, 0.01), 0.7, 1.3))
			m.set_shader_parameter("tint", tint)
		else:
			tex = load("res://models/people/outfits/%s.png" % look[0])
		m.set_shader_parameter("albedo_tex", tex)
		if m.get_shader_parameter("normal_tex") != null:
			var nmap := Normals.for_texture(tex)
			if nmap != null:
				m.set_shader_parameter("normal_tex", nmap)
