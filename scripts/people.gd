extends RefCounted
## The street people: bodies, heads, faces and outfits from the Ink Ribbon character pack, baked by
## tools/bake_people.gd into models/people/ (catalogue.tres says what there is). `person(rng)` puts one
## together: a rigged body in one of its outfits, one of the heads of that sex on its head bone, a face
## chosen near the outfit's skin tone (and tinted the rest of the way), and walk clips fitted to the body.
## Nothing here draws from the world's RNG: the caller hands in its own.

const CATALOGUE := "res://models/people/catalogue.tres"
const WALKS := [
	preload("res://models/anims/walk_standard.res"),
	preload("res://models/anims/walk_brisk.res"),
	preload("res://models/anims/walk_relaxed.res"),
	preload("res://models/anims/walk_catwalk.res"),
]
const STAND := preload("res://models/anims/stand.res")
const CATWALK := 3          # WALKS index only women use
const FACE_CHOICE := 5      # a face is picked from at most this many nearest the outfit's skin tone...
const FACE_SLACK := 0.12    # ...and only from those this close to the nearest (_tone_gap)
const TINT_RANGE := 0.3     # how far a face may be tinted toward the outfit's skin, per channel
## Hips height (above the lowest bone) of the Mixamo character the walk clips were made on
## (models/character.fbx); clips are scaled by each body's own over this.
const CLIP_HIPS := "res://models/character.fbx"
## Poses for people who stay put (crowd.gd): clips borrowed from the hero (models/hero.scn, a pack body
## with every clip retargeted onto it), scaled to each body by hips height like the walks.
const HERO := "res://models/hero.scn"
const POSES := ["idle_look", "idle_chill", "phone", "smoke", "eat", "rail_lean", "sit_idle"]

var world
var cat := {}
var _scenes := {}     # path -> PackedScene
var _textures := {}   # path -> Texture2D
var _meshes := {}     # path -> Mesh
var _body_mats := {}  # outfit id -> ShaderMaterial (shared)
var _clips := {}      # body id -> {walks: [Animation], stand: Animation, scale: float}
static var _clip_hips := -1.0
static var _hero_poses := {}   # name -> Animation, as on the hero
static var _hero_hips := -1.0


static func available() -> bool:
	if not ResourceLoader.exists(CATALOGUE):
		return false
	var res: Resource = load(CATALOGUE)
	return res.has_meta("people") and not (res.get_meta("people")["bodies"] as Dictionary).is_empty()


func _init(w) -> void:
	world = w
	if ResourceLoader.exists(CATALOGUE):
		cat = (load(CATALOGUE) as Resource).get_meta("people", {})


## One person: {model: Node3D (feet at its origin, unscaled), walks: [Animation], stand: Animation,
## sex, body, outfit, head, face}. `sex` "" picks either.
func person(rng: RandomNumberGenerator, sex := "") -> Dictionary:
	var bodies: Array = []
	for id in cat["bodies"]:
		if sex == "" or cat["bodies"][id]["sex"] == sex:
			bodies.append(id)
	bodies.sort()
	var body_id: String = bodies[rng.randi() % bodies.size()]
	var b: Dictionary = cat["bodies"][body_id]
	var outfits: Array = b["outfits"]
	var outfit: String = outfits[rng.randi() % outfits.size()]
	var heads: Array = cat["heads"][b["sex"]]
	var head_path: String = heads[rng.randi() % heads.size()]
	var tone: Color = cat["outfits"][outfit]["tone"]
	var faces: Array = (cat["faces"][b["sex"]] as Array).duplicate()
	faces.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _tone_gap(x["tone"], tone) < _tone_gap(y["tone"], tone))
	var near := 1   # faces as close as the best (within FACE_SLACK), at most FACE_CHOICE
	while near < mini(FACE_CHOICE, faces.size()) and _tone_gap(faces[near]["tone"], tone) <= _tone_gap(faces[0]["tone"], tone) + FACE_SLACK:
		near += 1
	var face: Dictionary = faces[rng.randi() % near]
	return _assemble(body_id, outfit, head_path, face, false)


## One particular person (the cast, cast.gd `look`): {body, outfit, head (head file id, e.g. "f_head3"), face (face file
## id, e.g. "f_19")}. Their materials are their own (`own`), not shared with the street people wearing the same outfit,
## so cast_sim.gd can light them from wherever they stand. Returns {} if a part is missing from the catalogue.
func person_look(look: Dictionary) -> Dictionary:
	var body_id := str(look.get("body", ""))
	if not cat.has("bodies") or not cat["bodies"].has(body_id):
		return {}
	var b: Dictionary = cat["bodies"][body_id]
	var outfit := str(look.get("outfit", ""))
	if not (b["outfits"] as Array).has(outfit):
		return {}
	var head_path := ""
	for h in cat["heads"][b["sex"]]:
		if str(h).get_file().get_basename() == str(look.get("head", "")):
			head_path = h
	var face := {}
	for f in cat["faces"][b["sex"]]:
		if str(f["path"]).get_file().get_basename() == str(look.get("face", "")):
			face = f
	if head_path == "" or face.is_empty():
		return {}
	return _assemble(body_id, outfit, head_path, face, true)


func _assemble(body_id: String, outfit: String, head_path: String, face: Dictionary, own: bool) -> Dictionary:
	var b: Dictionary = cat["bodies"][body_id]
	var tone: Color = cat["outfits"][outfit]["tone"]
	var model: Node3D = _scene(b["scene"]).instantiate()
	var skel: Skeleton3D = model.get_node("Skeleton3D")
	var mi: MeshInstance3D = skel.get_node("body")
	mi.material_override = _character(world.mat(_tex(cat["outfits"][outfit]["path"]))) if own else _body_mat(outfit)
	var attach := BoneAttachment3D.new()
	attach.bone_name = b["head_bone"]
	skel.add_child(attach)
	var head := MeshInstance3D.new()
	head.mesh = _mesh(head_path)
	head.transform = b["head"]
	head.material_override = _face_mat(face, tone)
	attach.add_child(head)
	var clips := _clips_for(body_id, skel)
	return {"model": model, "walks": clips["walks"], "stand": clips["stand"], "poses": clips["poses"], "sex": b["sex"], "body": body_id,
		"outfit": outfit, "head": head_path.get_file().get_basename(), "face": (face["path"] as String).get_file().get_basename()}


## Which walk clips suit a person (indices into WALKS).
static func walk_choices(sex: String) -> Array:
	return [0, 1, 2, CATWALK] if sex == "f" else [0, 1, 2]


func _tone_gap(a: Color, b: Color) -> float:
	return absf(a.get_luminance() - b.get_luminance()) * 2.0 + Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


func _tex(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


func _mesh(path: String) -> Mesh:
	if not _meshes.has(path):
		_meshes[path] = load(path)
	return _meshes[path]


## Characters skip the vertex wobble and get a strong base light (as world._npc_look).
func _character(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("ambient", Vector3(0.95, 0.92, 1.0))
	m.set_shader_parameter("snap_res", Vector2(4000.0, 3000.0))
	m.set_meta("light_cap", world.SIGN_LIGHTS)
	return m


func _body_mat(outfit: String) -> ShaderMaterial:
	if not _body_mats.has(outfit):
		_body_mats[outfit] = _character(world.mat(_tex(cat["outfits"][outfit]["path"])))
	return _body_mats[outfit]


func _face_mat(face: Dictionary, tone: Color) -> ShaderMaterial:
	var m: ShaderMaterial = _character(world.mat(_tex(face["path"])))
	var f: Color = face["tone"]
	var t := Color(
		clampf(tone.r / maxf(f.r, 0.01), 1.0 - TINT_RANGE, 1.0 + TINT_RANGE),
		clampf(tone.g / maxf(f.g, 0.01), 1.0 - TINT_RANGE, 1.0 + TINT_RANGE),
		clampf(tone.b / maxf(f.b, 0.01), 1.0 - TINT_RANGE, 1.0 + TINT_RANGE))
	m.set_shader_parameter("tint", t)
	return m


## The walk and stand clips with the hips' travel scaled to this body (they were made on another
## Mixamo character), and their `speed` meta with it. Made once per body.
func _clips_for(body_id: String, skel: Skeleton3D) -> Dictionary:
	if _clips.has(body_id):
		return _clips[body_id]
	var k := _hips(skel) / _old_hips()
	var walks: Array = []
	for a in WALKS:
		walks.append(_scaled(a, k))
	var poses := {}
	_load_hero_poses()
	var kp := _hips(skel) / _hero_hips
	for n in _hero_poses:
		poses[n] = _scaled(_hero_poses[n], kp)
	var out := {"walks": walks, "stand": _scaled(STAND, k), "poses": poses, "scale": k}
	_clips[body_id] = out
	return out


func _scaled(a: Animation, k: float) -> Animation:
	var c: Animation = a.duplicate(true)
	for t in c.get_track_count():
		if c.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		for i in c.track_get_key_count(t):
			c.track_set_key_value(t, i, (c.track_get_key_value(t, i) as Vector3) * k)
	if a.has_meta("speed"):
		c.set_meta("speed", float(a.get_meta("speed")) * k)
	return c


## Height of the hips over the lowest bone, at rest, in skeleton space.
static func _hips(skel: Skeleton3D) -> float:
	var hips := skel.find_bone("mixamorig_Hips")
	var low := INF
	for b in skel.get_bone_count():
		low = minf(low, skel.get_bone_global_rest(b).origin.y)
	return skel.get_bone_global_rest(maxi(hips, 0)).origin.y - low


static func _old_hips() -> float:
	if _clip_hips < 0.0:
		var m: Node = (load(CLIP_HIPS) as PackedScene).instantiate()
		var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		_clip_hips = _hips(sk)
		m.free()
	return _clip_hips


static func _load_hero_poses() -> void:
	if _hero_hips > 0.0:
		return
	var h: Node = (load(HERO) as PackedScene).instantiate()
	var sk: Skeleton3D = h.find_children("*", "Skeleton3D", true, false)[0]
	_hero_hips = _hips(sk)
	var ap: AnimationPlayer = h.find_children("*", "AnimationPlayer", true, false)[0]
	for n in POSES:
		if ap.has_animation(n):
			var a: Animation = ap.get_animation(n).duplicate(true)
			a.loop_mode = Animation.LOOP_LINEAR
			_hero_poses[n] = a
	h.free()
