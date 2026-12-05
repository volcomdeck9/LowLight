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
	# The user's Mixamo packs (4 Dec 2026, tools/extract_people_anims.gd), made on this pack's own body: each carries
	# its source's hip height ("hips"), which `_clips_for` scales from instead of CLIP_HIPS.
	preload("res://models/anims/people/m_walk.res"),    # 4: Male Locomotion Pack
	preload("res://models/anims/people/f_walk.res"),    # 5: Female Locomotion Pack
	preload("res://models/anims/people/aa_walk.res"),   # 6: Action Adventure Pack
]
## Pack clips for people who stay put (models/anims/people/<name>.res), filed in each body's `poses` as "pk_<name>".
const PACK := ["m_idle", "f_idle", "happy_idle", "sad_idle", "g_weight_shift", "g_acknowledging", "g_head_nod_yes",
	"g_lengthy_head_nod", "g_thoughtful_head_shake", "g_happy_hand_gesture", "g_relieved_sigh", "g_look_away_gesture",
	"g_shaking_head_no", "g_annoyed_head_shake", "g_sarcastic_head_nod", "g_hard_head_nod", "g_being_cocky",
	"g_dismissing_gesture"]
## What the crowds' plain standing clips become (`variant`): "idle_look" a standing idle of the person's sex, "idle_chill"
## (pairs talking, people hanging about) that or a talking gesture. Repeats weight a pick. Pack clips first (the user,
## 4 Dec 2026: "prioritize packs"); the hero's own idle_look stays in the mix now and then.
const IDLES := {
	"m": ["pk_m_idle", "pk_m_idle", "pk_m_idle", "pk_g_weight_shift", "pk_happy_idle", "pk_sad_idle", "idle_look"],
	"f": ["pk_f_idle", "pk_f_idle", "pk_f_idle", "pk_g_weight_shift", "pk_happy_idle", "idle_look"],
}
const TALK := ["pk_g_acknowledging", "pk_g_head_nod_yes", "pk_g_lengthy_head_nod", "pk_g_thoughtful_head_shake",
	"pk_g_happy_hand_gesture", "pk_g_relieved_sigh", "pk_g_look_away_gesture", "pk_g_shaking_head_no",
	"pk_g_annoyed_head_shake", "pk_g_sarcastic_head_nod", "pk_g_hard_head_nod", "pk_g_being_cocky",
	"pk_g_dismissing_gesture", "pk_g_weight_shift"]
const STAND := preload("res://models/anims/stand.res")
const CATWALK := 3          # WALKS index only women use
const FACE_CHOICE := 5      # a face is picked from at most this many nearest the outfit's skin tone...
const FACE_SLACK := 0.12    # ...and only from those this close to the nearest (_tone_gap)
## Each face's skin band, sorted by eye from the pack's face textures (0 light, 1 medium, 2 dark; unlisted = 0).
const FACE_BAND := {
	"f_14": 2, "f_15": 2, "f_9": 2, "f_8": 2, "f_20": 2, "m_20": 2, "m_3": 2,
	"f_19": 1, "f_11": 1, "f_12": 1, "f_3": 1, "f_3_2": 1, "f_4": 1, "f_21": 1, "f_18": 1, "f_16": 1, "f_7": 1,
	"m_13": 1, "m_15": 1, "m_4": 1, "m_14": 1, "m_16": 1, "m_6": 1, "m_19": 1, "m_2": 1, "m_17": 1, "m_21": 1,
}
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
# Caches shared by every People instance (seven crowds and the cast each make one; 5 Dec 2026: each scaled
# every clip again for every body, 50-200 ms hitches when a crowd met a body for the first time). Reset when
# the world changes (NEW GAME reloads the scene).
static var _for_world: Object = null
static var _scenes := {}     # path -> PackedScene
static var _textures := {}   # path -> Texture2D
static var _meshes := {}     # path -> Mesh
static var _body_mats := {}  # outfit id -> ShaderMaterial (shared)
static var _clips := {}      # body id -> {walks: [Animation], stand: Animation, scale: float}
static var _primed := {}     # body id -> true once its scene's shared library holds every clip (`_prime`)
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
	if _for_world != w:
		_for_world = w
		_scenes = {}
		_textures = {}
		_meshes = {}
		_body_mats = {}
		_clips = {}
		_primed = {}
		_warm()


## Scales and primes every body's clips once, at load, so no crowd pays for it in play.
func _warm() -> void:
	if not cat.has("bodies"):
		return
	for id: String in cat["bodies"]:
		var model: Node3D = _scene(cat["bodies"][id]["scene"]).instantiate()
		var found := model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			_prime(id, model, _clips_for(id, found[0]))
		model.free()


## One person: {model: Node3D (feet at its origin, unscaled), walks: [Animation], stand: Animation,
## sex, body, outfit, head, face}. `sex` "" picks either.
func person(rng: RandomNumberGenerator, sex := "") -> Dictionary:
	# Outfit first, across every body of the sex, weighted (uniforms are rare), so no one body's few outfits
	# crowd the street (1 Dec 2026, the user: "so many ladies in blue jumpsuits").
	var picks: Array = []   # [body id, outfit, weight]
	var total := 0.0
	var ids: Array = cat["bodies"].keys()
	ids.sort()
	for id in ids:
		var bd: Dictionary = cat["bodies"][id]
		if sex != "" and bd["sex"] != sex:
			continue
		for o in bd["outfits"]:
			var wgt := _outfit_weight(str(o))
			picks.append([id, str(o), wgt])
			total += wgt
	var roll := rng.randf() * total
	var pick: Array = picks[picks.size() - 1]
	for c in picks:
		roll -= float(c[2])
		if roll <= 0.0:
			pick = c
			break
	var body_id: String = pick[0]
	var outfit: String = pick[1]
	var b: Dictionary = cat["bodies"][body_id]
	var heads: Array = cat["heads"][b["sex"]]
	var head_path: String = heads[rng.randi() % heads.size()]
	var tone: Color = cat["outfits"][outfit]["tone"]
	# Faces from the same skin band as the body (FACE_BAND, by eye: the measured face tones take in hair and
	# background, so a dark face could land on a pale body). Then tinted the rest of the way as before.
	var band := _skin_band(tone)
	var faces: Array = []
	for f in cat["faces"][b["sex"]]:
		if int(FACE_BAND.get(str(f["path"]).get_file().get_basename(), 0)) == band:
			faces.append(f)
	if faces.is_empty():
		faces = (cat["faces"][b["sex"]] as Array).duplicate()
		faces.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _tone_gap(x["tone"], tone) < _tone_gap(y["tone"], tone))
		faces = faces.slice(0, FACE_CHOICE)
	var face: Dictionary = faces[rng.randi() % faces.size()]
	return _assemble(body_id, outfit, head_path, face, false)


## Uniform outfits (scrubs, the flight suit, the guard) are kept rare on the street.
static func _outfit_weight(outfit: String) -> float:
	if outfit.contains("scrubs") or outfit.contains("flight") or outfit.contains("guard"):
		return 0.2
	return 1.0


## 0 light, 1 medium, 2 dark, from the body's skin colour (catalogue outfit tone; red channel separates them cleanly).
static func _skin_band(tone: Color) -> int:
	if tone.r < 0.35:
		return 2
	if tone.r < 0.63:
		return 1
	return 0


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
	_prime(body_id, model, clips)
	return {"model": model, "walks": clips["walks"], "stand": clips["stand"], "poses": clips["poses"], "sex": b["sex"], "body": body_id,
		"outfit": outfit, "head": head_path.get_file().get_basename(), "face": (face["path"] as String).get_file().get_basename()}


## Every clip a body can play goes into its scene's shared AnimationLibrary the first time that body is assembled,
## under the names npc.gd `_setup` asks for ("walk_<i>", "stand", "pose_<name>"), while no one wearing it plays yet.
## Adding a clip to that library later, while others wearing the body play, crashes Godot 4.5 (signal 11; enemies.gd
## `swap_player` has the same note): the pack idles and gestures (4 Dec 2026, many new names) made it happen as soon
## as a crowd woke a new pose mid-game (the Knot Sump, 5 Dec 2026). npc.gd then finds every clip already there.
func _prime(body_id: String, model: Node3D, clips: Dictionary) -> void:
	if _primed.has(body_id):
		return
	_primed[body_id] = true
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var anim: AnimationPlayer = players[0]
	if not anim.has_animation_library(""):
		anim.add_animation_library("", AnimationLibrary.new())
	var library := anim.get_animation_library("")
	var add := func(n: String, a: Animation) -> void:
		if a != null and not library.has_animation(n):
			library.add_animation(n, a)
	var walks: Array = clips["walks"]
	for i in walks.size():
		add.call("walk_%d" % i, walks[i])
	add.call("stand", clips["stand"])
	var poses: Dictionary = clips["poses"]
	for n: String in poses:
		add.call("pose_" + n, poses[n])


## Which walk clips suit a person (indices into WALKS). The catwalk is no longer given to anyone (4 Dec 2026, the
## user: not appropriate); the clip stays in WALKS so indices hold.
static func walk_choices(sex: String) -> Array:
	# Pack walks first (repeats weight them); one of the old ones now and then for variety.
	return [5, 5, 5, 2] if sex == "f" else [4, 4, 6, 6, 0]


## The clip someone standing about really plays: crowds ask for "idle_look" / "idle_chill" and get a pack idle or
## gesture for the person's sex (IDLES, TALK); every other clip is itself. Picked from a hash of `rng`'s state, so it
## draws nothing (the crowds' own numbers do not move).
static func variant(person: Dictionary, clip: String, rng: RandomNumberGenerator) -> String:
	if clip != "idle_look" and clip != "idle_chill":
		return clip
	var pool: Array = IDLES["f" if person.get("sex", "m") == "f" else "m"]
	if clip == "idle_chill":
		pool = pool + TALK
	var pick: String = pool[absi(hash([rng.state, clip])) % pool.size()]
	return pick if (person.get("poses", {}) as Dictionary).has(pick) else clip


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
		walks.append(_scaled(a, _hips(skel) / float(a.get_meta("hips")) if a.has_meta("hips") else k))
	var poses := {}
	_load_hero_poses()
	var kp := _hips(skel) / _hero_hips
	for n in _hero_poses:
		poses[n] = _scaled(_hero_poses[n], kp)
	for n in PACK:
		var path := "res://models/anims/people/%s.res" % n
		if ResourceLoader.exists(path):
			var a: Animation = load(path)
			poses["pk_" + n] = _scaled(a, _hips(skel) / float(a.get_meta("hips", _hips(skel))))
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
