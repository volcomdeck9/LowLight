extends RefCounted
## Paints the player's body (models/hero.scn) as vertex colours. Used by tools/paint_hero.gd (repaint the current
## hero.scn in place) and tools/swap_hero.gd (new body).
##
## The model (Meshy, no UVs, one fused shell) differs from its reference picture: it wears wrap-around shades and a
## high collar, the picture does not. So the picture is used only where it lines up, the front of the clothes, and only
## for light and dark and the teal piping; everything else is painted from rules in the hero's own space (standing at
## the origin, facing +Z, metres):
## - Head: skin; hair above a hairline that runs from the forehead down to the nape; the shades (lenses and arms) dark
##   glass with a teal glint along the top; lips a shade darker. Ears stay skin.
## - Neck and hands: skin. Clothes: plain charcoal (jacket), near-black (shirt, trousers, boots) with a slight grain,
##   and on the front the picture's folds and teal piping.
## The measurements below were taken from front and side renders of this model (tools/ref has none of the shades).

const REF := "res://tools/ref/hero2_front.png"

## Joint positions on the reference picture (pixels of tools/ref/hero2_front.png, 522 x 512).
## Image right is the character's left (he faces the viewer).
const JOINTS := {
	"Hips": Vector2(260, 235), "Spine": Vector2(260, 205), "Spine1": Vector2(260, 168),
	"Spine2": Vector2(260, 128), "Neck": Vector2(260, 98), "Head": Vector2(260, 69),
	"HeadTop_End": Vector2(260, 21),
	"LeftShoulder": Vector2(278, 112), "LeftArm": Vector2(325, 122), "LeftForeArm": Vector2(339, 192),
	"LeftHand": Vector2(333, 262), "LeftHandIndex1": Vector2(333, 278), "LeftHandIndex2": Vector2(332, 285),
	"LeftHandIndex3": Vector2(331, 291), "LeftHandIndex4": Vector2(330, 296),
	"RightShoulder": Vector2(242, 112), "RightArm": Vector2(198, 122), "RightForeArm": Vector2(183, 192),
	"RightHand": Vector2(186, 262), "RightHandIndex1": Vector2(187, 278), "RightHandIndex2": Vector2(188, 285),
	"RightHandIndex3": Vector2(188, 291), "RightHandIndex4": Vector2(189, 296),
	"LeftUpLeg": Vector2(284, 258), "LeftLeg": Vector2(300, 365), "LeftFoot": Vector2(313, 457),
	"LeftToeBase": Vector2(320, 485), "LeftToe_End": Vector2(326, 493),
	"RightUpLeg": Vector2(236, 258), "RightLeg": Vector2(222, 365), "RightFoot": Vector2(210, 457),
	"RightToeBase": Vector2(204, 485), "RightToe_End": Vector2(198, 493),
}
## Spots on the picture whose brightness counts as each part's plain colour (the picture's folds are measured
## against these).
const SWATCH := {"jacket": Vector2(300, 175), "shirt": Vector2(258, 170), "trousers": Vector2(240, 330),
	"boots": Vector2(208, 475)}
const WIDTH := 1.15   # sideways stretch of limbs and body on the picture, against the height scale

## Palette (sRGB).
const SKIN := Color(0.74, 0.55, 0.44)
const LIPS := Color(0.60, 0.38, 0.34)
const HAIR := Color(0.075, 0.065, 0.07)
const LENS := Color(0.05, 0.07, 0.09)
const GLINT := Color(0.20, 0.80, 0.85)
const CLOTH := {"jacket": Color(0.23, 0.23, 0.26), "shirt": Color(0.12, 0.12, 0.13),
	"trousers": Color(0.17, 0.17, 0.19), "boots": Color(0.09, 0.09, 0.095)}


## verts: rest space of the skeleton (sk.position is added for the height above the floor).
static func paint(sk: Skeleton3D, verts: PackedVector3Array, norms: PackedVector3Array, bones: PackedInt32Array,
		weights: PackedFloat32Array) -> PackedColorArray:
	var per := bones.size() / verts.size()
	var lift := sk.position.y
	var img := Image.load_from_file(ProjectSettings.globalize_path(REF))
	img.convert(Image.FORMAT_RGBA8)
	var lum_ref := {}
	for part in SWATCH:
		lum_ref[part] = maxf(_lum(_sample(img, SWATCH[part])), 0.02)

	# Bone -> picture, as in the first paint: one 2D transform per bone, its joint to its child's joint on the model
	# (front view) onto the same two spots on the picture.
	var rest_g: Array[Transform3D] = []
	for b in sk.get_bone_count():
		rest_g.append(sk.get_bone_global_rest(b))
	var low := INF
	var top := -INF
	for v in verts:
		low = minf(low, v.y)
		top = maxf(top, v.y)
	var px_per_m: float = (JOINTS["RightToe_End"].y + 2.0 - JOINTS["HeadTop_End"].y) / (top - low)
	var xf: Array[Transform2D] = []
	var part_of: Array[String] = []
	for b in sk.get_bone_count():
		var name := _short(sk.get_bone_name(b))
		var child := _child(sk, b)
		var a := Vector2(rest_g[b].origin.x, rest_g[b].origin.y)
		var a_img: Vector2 = JOINTS[name]
		var t := Transform2D.IDENTITY
		var c_pos := Vector2(rest_g[child].origin.x, rest_g[child].origin.y) if child >= 0 else a
		if child >= 0 and (c_pos - a).length() > 0.03:
			var d := c_pos - a
			var d_img: Vector2 = JOINTS[_short(sk.get_bone_name(child))] - a_img
			var along := d.normalized()
			var across := Vector2(-along.y, along.x)
			var along_img := d_img.normalized()
			var across_img := Vector2(-along_img.y, along_img.x)
			var s_len := d_img.length() / d.length()
			var s_w := px_per_m * WIDTH
			var bx := along_img * (along.x * s_len) + across_img * (across.x * s_w)
			var by := along_img * (along.y * s_len) + across_img * (across.y * s_w)
			t = Transform2D(bx, by, a_img - bx * a.x - by * a.y)
		else:
			var pt: Transform2D = xf[sk.get_bone_parent(b)] if sk.get_bone_parent(b) >= 0 else Transform2D.IDENTITY
			t = Transform2D(pt.x, pt.y, a_img - pt.x * a.x - pt.y * a.y)
		xf.append(t)
		part_of.append(_part(name))

	var out := PackedColorArray()
	out.resize(verts.size())
	for i in verts.size():
		var v := verts[i]
		var p := Vector3(v.x, v.y + lift, v.z)
		var at := Vector2()
		var best := 0.0
		var part := "jacket"
		for k in per:
			var w := weights[i * per + k]
			if w <= 0.0:
				continue
			var b := bones[i * per + k]
			at += (xf[b] * Vector2(v.x, v.y)) * w
			if w > best:
				best = w
				part = part_of[b]
		var c: Color
		if (part == "head" or part == "neck") and _collar(p):
			part = "jacket"
		if part == "head" or (part == "neck" and p.y > 1.575):
			c = _head(p)
		elif part == "skin":
			c = SKIN * (0.94 + 0.08 * _grain(p, 90.0))
		else:
			if part == "neck":
				part = "jacket"
			if part == "jacket" and _shirt(p):
				part = "shirt"
			c = (CLOTH[part] as Color) * (0.92 + 0.12 * _grain(p, 60.0))
			# Front faces: the picture's folds (its brightness against the part's own) and its teal piping.
			var facing := norms[i].z
			var k_pic := clampf((facing - 0.25) / 0.45, 0.0, 1.0)
			if k_pic > 0.0:
				var s := _sample(img, at)
				var shade := clampf(_lum(s) / float(lum_ref[part]), 0.55, 1.6)
				var teal := clampf(minf(s.g, s.b) - s.r - 0.04, 0.0, 1.0) * 3.0
				var front: Color = CLOTH[part] * shade
				front = front.lerp(GLINT * clampf(_lum(s) * 3.0, 0.4, 1.0), clampf(teal, 0.0, 0.85))
				c = c.lerp(front, k_pic)
		# Baked soft light from above and in front, so folds and the face's shape read under the flat street lights.
		var n := norms[i]
		c = c * (0.78 + 0.12 * clampf(0.5 + 0.5 * n.y, 0.0, 1.0) + 0.10 * clampf(0.5 + 0.5 * n.z, 0.0, 1.0))
		out[i] = Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)).srgb_to_linear()
	return out


## Head and the bare neck: skin, hair, shades, lips (heights above the floor).
static func _head(p: Vector3) -> Color:
	var ax := absf(p.x)
	# Shades: lenses in front of the eyes, arms back along the temples.
	var bottom := 1.733 if ax < 0.013 else 1.722 + 0.4 * maxf(0.0, ax - 0.055)
	var lens := ax < 0.076 and p.z > 0.055 and p.y > bottom and p.y < 1.763
	var arm := ax > 0.055 and p.z > -0.01 and p.z < 0.095 and p.y > 1.754 and p.y < 1.768
	if lens or arm:
		var g := 0.45 * smoothstep(1.753, 1.762, p.y) if lens else 0.2   # a teal glint along the top rim
		return LENS.lerp(GLINT, g)
	# Hair: forehead hairline arching down to the temples, dropping to the nape at the back. Ears stay skin.
	var front_h := 1.806 - 4.5 * p.x * p.x
	var t := clampf((0.07 - p.z) / 0.13, 0.0, 1.0)
	var hair_h := lerpf(front_h, 1.695, t) + 0.006 * (_grain(p, 140.0) - 0.5)
	var ear := ax > 0.079 and p.y < 1.775 and p.z > -0.045 and p.z < 0.03
	if p.y > hair_h and not ear:
		return HAIR * (0.85 + 0.35 * _grain(p, 220.0))
	var c := SKIN
	if ax < 0.022 and p.z > 0.075 and p.y > 1.676 and p.y < 1.692:
		c = c.lerp(LIPS, 0.45 * smoothstep(0.022, 0.010, ax))
	# A little colour under the hairline and on the jaw so the face is not one flat tone.
	c = c * (0.93 + 0.07 * smoothstep(1.62, 1.70, p.y))
	return c * (0.97 + 0.05 * _grain(p, 120.0))


## The jacket's high collar, which the model weights to the neck and head: behind the neck and out at its sides.
static func _collar(p: Vector3) -> bool:
	return (p.z < -0.085 and p.y < 1.70) or (absf(p.x) > 0.08 and p.y < 1.665)


## The shirt seen in the open front of the jacket.
static func _shirt(p: Vector3) -> bool:
	return p.z > 0.015 and absf(p.x) < 0.065 - 0.04 * clampf((1.50 - p.y) / 0.25, 0.0, 1.0) and p.y > 1.27 and p.y < 1.62


static func _grain(p: Vector3, f: float) -> float:
	var q := Vector3i(int(floor(p.x * f)), int(floor(p.y * f)), int(floor(p.z * f)))
	var h := (q.x * 73856093) ^ (q.y * 19349663) ^ (q.z * 83492791)
	return float(absi(h) % 1000) / 1000.0


static func _sample(img: Image, at: Vector2) -> Color:
	var sum := Color(0, 0, 0)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			sum += img.get_pixel(clampi(int(at.x) + dx, 0, img.get_width() - 1), clampi(int(at.y) + dy, 0, img.get_height() - 1))
	return Color(sum.r / 9.0, sum.g / 9.0, sum.b / 9.0)


static func _lum(c: Color) -> float:
	return 0.3 * c.r + 0.59 * c.g + 0.11 * c.b


static func _short(bone: String) -> String:
	var i := bone.find("_")
	return bone.substr(i + 1) if bone.begins_with("mixamorig") else bone


static func _child(sk: Skeleton3D, b: int) -> int:
	var kids := sk.get_bone_children(b)
	if kids.is_empty():
		return -1
	if _short(sk.get_bone_name(b)) == "Hips":
		return sk.find_bone("mixamorig_Spine")
	if _short(sk.get_bone_name(b)) == "Spine2":
		return sk.find_bone("mixamorig_Neck")
	return kids[0]


static func _part(name: String) -> String:
	if name.begins_with("Head"):
		return "head"
	if name == "Neck":
		return "neck"
	if "Hand" in name:
		return "skin"
	if "Foot" in name or "Toe" in name:
		return "boots"
	if "Leg" in name:
		return "trousers"
	return "jacket"
