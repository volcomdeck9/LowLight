extends Node3D
## Guns carried on foot: the arsenal (`GUNS`), the gun in the player's hand, drawing and
## holstering, aiming, the trigger and reloading. One node, `world.foot`. The rounds themselves
## are weapons.gd's (a Mount on the player, team 0; ballistics under the same id in its WEAPONS
## table), so they stop with a spark on anything solid and only ever damage what combat.gd lists
## as a target: the street machines of strays.gd and people (enemies.gd: enemies and street people).
##
## Combat handling (1 Dec 2026): `HANDLING` per gun (recoil kicks the view up, bloom widens the spread per shot);
## the spread is the gun's times `mount.spread_mult` (hip fire HIP_SPREAD, moving MOVE_SPREAD, plus bloom), shown by
## foot_hud.gd's reticle (`spread_angle`). On a pad: LT snaps the aim onto the nearest enemy (or machine, or person)
## within SNAP_CONE (`_snap`), and while aiming the view sticks to whatever is under the crosshair (`look_scale`,
## friction) and follows it a little (`_magnet`); the shot bends onto it (`_assist`). `hit_mark` / `kill_mark` feed the
## hit marker. Melee (`melee`, unarmed only): a jab from the right or left hand (`_punch`, posed through hero.poser).
##
## What is owned and which gun is carried are `Game.guns` (saved); buying and choosing happen on
## the phone's ARMS app through `Game.buy_gun` / `Game.hold_gun`. All guns are invented designs
## with invented names.
##
## GUNS: id -> label, maker (invented), price (cr; 0 is free), blurb, mag (rounds), reload (s),
## two_hands, zoom (camera fov while aiming, degrees).
## SHAPES: id -> the gun as it is drawn. Its frame has the right hand's grip at the origin, the
## barrel along -Z and up +Y, in metres: paint (body colour), parts ([material, centre, size]
## boxes; materials are body, trim and glow, the glow in the colour of the gun's rounds),
## muzzle (where rounds leave), fore (where the left hand goes on a two-handed gun) and view
## (where the grip sits in front of the first-person camera; while aiming it is drawn further
## off by as much as the view is magnified, so the gun does not swell to fill a zoomed frame).
## The boxes are the fallback: each gun is drawn from its model in models/weapons/<id>.res (Quaternius'
## Ultimate Gun Pack, CC0, and CINDER from Zsky's Weapons Pack, CC BY 4.0: CREDITS.md; baked into this frame
## by tools/bake_weapons.gd), whose `muzzle` and `fore` metas replace the table's. A row with `like` borrows
## that gun's boxes. `paint`, `parts`, `muzzle` and `fore` here are used only if a model is missing.
##
## Each tick (`_physics_process`): the controls (draw, next gun, reload, aim, trigger), the
## magazine and the shot itself. Each frame: the gun is put in the hand. In third person
## hero.gd calls `_pose` after the frame's animation and the arms are bent to hold it; in first
## person `_process` hangs it in front of the camera. Reserve ammunition is not counted: a
## magazine is weapons.gd's ammo count for the gun on the player's one mount.
##
## Menus: nothing is read while the game is paused or `menu_up` (set by main.gd) says a screen
## has the input, and afterwards not until every gun control has been let go, so the press
## that closes a menu never draws or fires (`swallow` does the same for the click that takes
## the mouse back).

const GUNS := {
	"wren": {"label": "WREN 9", "maker": "OSSEL & DRAY", "price": 0, "blurb": "Courier-issue sidearm. Light, honest, slow.",
		"mag": 12, "reload": 1.1, "two_hands": false, "zoom": 55.0},
	"maul": {"label": "MAUL", "maker": "KILN STREET", "price": 650, "blurb": "Heavy pistol. Fewer rounds, harder ones.",
		"mag": 8, "reload": 1.4, "two_hands": false, "zoom": 52.0},
	"tithe": {"label": "TITHE", "maker": "TALLOW FORGE", "price": 800, "blurb": "Six-shot wheelgun. Slow to load, hits hard.",
		"mag": 6, "reload": 2.0, "two_hands": false, "zoom": 50.0},
	"moth": {"label": "MOTH", "maker": "TALLOW FORGE", "price": 450, "blurb": "Machine pistol. Fast and loose.",
		"mag": 30, "reload": 1.6, "two_hands": false, "zoom": 55.0},
	"cinder": {"label": "CINDER", "maker": "VANTA RAIL", "price": 1100, "blurb": "Compact PDW. Fifty rounds, top-loaded.",
		"mag": 50, "reload": 2.0, "two_hands": true, "zoom": 50.0},
	"brace": {"label": "BRACE", "maker": "KILN STREET", "price": 550, "blurb": "Cut-down double. Two loud answers, then reload.",
		"mag": 2, "reload": 1.8, "two_hands": true, "zoom": 60.0},
	"bellows": {"label": "BELLOWS", "maker": "KILN STREET", "price": 700, "blurb": "Scattergun. Seven pellets, short reach.",
		"mag": 5, "reload": 2.3, "two_hands": true, "zoom": 58.0},
	"lantern": {"label": "LANTERN", "maker": "OSSEL & DRAY", "price": 900, "blurb": "Carbine. Steady out to the next block.",
		"mag": 20, "reload": 1.9, "two_hands": true, "zoom": 45.0},
	"toll": {"label": "TOLL", "maker": "OSSEL & DRAY", "price": 1900, "blurb": "Support gun. Eighty rounds and a long reload.",
		"mag": 80, "reload": 3.2, "two_hands": true, "zoom": 45.0},
	"needle": {"label": "NEEDLE", "maker": "VANTA RAIL", "price": 1600, "blurb": "Rail rifle. One round, one machine.",
		"mag": 4, "reload": 2.6, "two_hands": true, "zoom": 28.0},
}
## Recoil (degrees the view kicks up a shot, about RECOVER of it comes back) and bloom (spread multiplier added a shot).
const HANDLING := {
	"wren": [1.3, 0.3], "maul": [3.2, 0.7], "tithe": [4.2, 0.8], "moth": [0.9, 0.2], "cinder": [0.75, 0.16],
	"brace": [5.5, 0.6], "bellows": [4.8, 0.6], "lantern": [1.1, 0.22], "toll": [0.85, 0.14], "needle": [6.5, 1.0],
}
const ORDER := ["wren", "maul", "tithe", "moth", "cinder", "brace", "bellows", "lantern", "toll", "needle"]   # shop and cycling order

const SHAPES := {
	"wren": {"paint": Color(0.46, 0.56, 0.62), "muzzle": Vector3(0, 0.05, -0.19), "fore": Vector3.ZERO, "view": Vector3(0.19, -0.23, -0.5),
		"parts": [
			["body", Vector3(0, 0.05, -0.07), Vector3(0.045, 0.055, 0.23)],       # slide
			["trim", Vector3(0, -0.035, 0.02), Vector3(0.04, 0.12, 0.055)],       # grip
			["trim", Vector3(0, 0.005, -0.1), Vector3(0.04, 0.035, 0.1)],         # guard block
			["glow", Vector3(0, 0.082, 0.02), Vector3(0.016, 0.012, 0.04)],       # rear sight
		]},
	"moth": {"paint": Color(0.68, 0.56, 0.3), "muzzle": Vector3(0, 0.055, -0.27), "fore": Vector3.ZERO, "view": Vector3(0.19, -0.23, -0.5),
		"parts": [
			["body", Vector3(0, 0.055, -0.05), Vector3(0.06, 0.085, 0.3)],        # boxy receiver
			["trim", Vector3(0, -0.04, 0.04), Vector3(0.045, 0.11, 0.055)],       # grip
			["trim", Vector3(0, -0.12, -0.09), Vector3(0.04, 0.27, 0.05)],        # the long magazine
			["trim", Vector3(0, 0.055, -0.235), Vector3(0.03, 0.03, 0.07)],       # barrel stub
			["glow", Vector3(0, 0.103, -0.03), Vector3(0.024, 0.012, 0.1)],       # top strip
		]},
	"bellows": {"paint": Color(0.62, 0.33, 0.26), "muzzle": Vector3(0, 0.05, -0.46), "fore": Vector3(0, -0.03, -0.26), "view": Vector3(0.2, -0.25, -0.5),
		"parts": [
			["body", Vector3(0, 0.05, -0.28), Vector3(0.095, 0.095, 0.34)],       # fat barrel
			["body", Vector3(0, 0.04, -0.02), Vector3(0.065, 0.1, 0.2)],          # receiver
			["trim", Vector3(0, 0.0, 0.17), Vector3(0.05, 0.11, 0.2)],            # stock
			["trim", Vector3(0, -0.03, -0.26), Vector3(0.08, 0.05, 0.17)],        # pump
			["trim", Vector3(0, -0.055, 0.03), Vector3(0.04, 0.09, 0.05)],        # grip
			["glow", Vector3(0, 0.05, -0.42), Vector3(0.105, 0.105, 0.025)],      # band round the muzzle
		]},
	"lantern": {"paint": Color(0.42, 0.56, 0.46), "muzzle": Vector3(0, 0.05, -0.57), "fore": Vector3(0, 0.0, -0.3), "view": Vector3(0.2, -0.25, -0.5),
		"parts": [
			["body", Vector3(0, 0.04, -0.05), Vector3(0.055, 0.085, 0.3)],        # receiver
			["body", Vector3(0, 0.05, -0.32), Vector3(0.045, 0.055, 0.26)],       # shroud
			["trim", Vector3(0, 0.05, -0.51), Vector3(0.025, 0.025, 0.12)],       # barrel
			["trim", Vector3(0, 0.02, 0.17), Vector3(0.045, 0.095, 0.16)],        # stock
			["trim", Vector3(0, -0.055, 0.03), Vector3(0.04, 0.09, 0.05)],        # grip
			["trim", Vector3(0, -0.07, -0.1), Vector3(0.04, 0.14, 0.07)],         # magazine
			["glow", Vector3(0, 0.105, -0.08), Vector3(0.04, 0.045, 0.07)],       # the glowing sight block
		]},
	"needle": {"paint": Color(0.62, 0.6, 0.74), "muzzle": Vector3(0, 0.04, -0.87), "fore": Vector3(0, -0.01, -0.32), "view": Vector3(0.2, -0.24, -0.5),
		"parts": [
			["body", Vector3(0, 0.035, -0.02), Vector3(0.05, 0.075, 0.3)],        # receiver
			["trim", Vector3(0, 0.068, -0.5), Vector3(0.024, 0.02, 0.7)],         # upper rail
			["trim", Vector3(0, 0.012, -0.5), Vector3(0.024, 0.02, 0.7)],         # lower rail
			["glow", Vector3(0, 0.04, -0.46), Vector3(0.01, 0.024, 0.58)],        # strip between the rails
			["body", Vector3(0, 0.04, -0.83), Vector3(0.034, 0.085, 0.04)],       # clamp at the tip
			["trim", Vector3(0, 0.03, 0.2), Vector3(0.035, 0.055, 0.2)],          # stock
			["trim", Vector3(0, -0.055, 0.03), Vector3(0.04, 0.09, 0.05)],        # grip
			["body", Vector3(0, 0.105, -0.05), Vector3(0.034, 0.034, 0.18)],      # sight tube
		]},
	# The newer guns borrow a sibling's boxes for the fallback; only their paint and view differ.
	"maul": {"paint": Color(0.5, 0.5, 0.55), "muzzle": Vector3(0, 0.05, -0.19), "fore": Vector3.ZERO, "view": Vector3(0.19, -0.23, -0.5), "like": "wren"},
	"tithe": {"paint": Color(0.45, 0.42, 0.4), "muzzle": Vector3(0, 0.05, -0.19), "fore": Vector3.ZERO, "view": Vector3(0.19, -0.23, -0.5), "like": "wren"},
	"cinder": {"paint": Color(0.35, 0.36, 0.4), "muzzle": Vector3(0, 0.05, -0.57), "fore": Vector3(0, 0.0, -0.3), "view": Vector3(0.2, -0.25, -0.5), "like": "lantern"},
	"brace": {"paint": Color(0.5, 0.36, 0.3), "muzzle": Vector3(0, 0.05, -0.46), "fore": Vector3(0, -0.03, -0.26), "view": Vector3(0.2, -0.25, -0.5), "like": "bellows"},
	"toll": {"paint": Color(0.36, 0.4, 0.36), "muzzle": Vector3(0, 0.05, -0.57), "fore": Vector3(0, 0.0, -0.3), "view": Vector3(0.2, -0.25, -0.5), "like": "lantern"},
}

const Bogey := preload("res://scripts/bogey.gd")   # for its mesh helpers
const Tex := preload("res://scripts/textures.gd")
const MODELS := "res://models/weapons/"   # <id>.res and the shared colormap.res (tools/bake_weapons.gd)

const AIM_EASE := 0.15                 # s for the camera to pull in and out
const POSE_EASE := 0.12                # s for the gun to come up from low ready, and back
const RAISED_AFTER_SHOT := 0.6         # s the gun stays up after a shot without aiming
## Body clips under the posed arms (hero.scn, tools/import_anims.gd): one set for one-handed guns ("pistol_"),
## one for two-handed ("rifle_"). Draw and holster play the stretch of a clip where the hand travels, squeezed
## into SHIFT_TIME; the arms are left to the clip then and the gun rides in the hand (see `_pose`).
const SHIFT_TIME := 0.6
const SHIFT_GRAB := 0.35   # share of a draw before the hand has the gun (and of a holster after it lets go)
const SHIFTS := {   # kind -> draw / holster: [clip, from s, to s] (to < from plays it backwards)
	"pistol": {"draw": ["pistol_draw", 1.2, 2.1], "holster": ["pistol_draw", 2.1, 1.2]},
	"rifle": {"draw": ["rifle_draw", 0.3, 1.8], "holster": ["rifle_holster", 0.3, 2.1]},
}
const LOW_READY := deg_to_rad(40.0)    # how far below the line of sight the gun rests
const LOWEST := -1.45                  # rad: the gun never points further down than this
const NEAR_AIM := 1.5                  # m: an aim point nearer the muzzle than this is ignored (fire where the camera looks)
const ASSIST_CONE := 0.05              # rad: pad only, a machine this close to the line of fire pulls the shot
const ASSIST_SHARE := 0.6              # how far the shot bends toward it (1 = dead on)
const FLASH_SIZE := 0.09               # m: the muzzle flash, one small light
const FLASH_TICKS := 2                 # physics ticks it shows
const KICK := deg_to_rad(5.0)          # the gun jumps this far on a shot
const KICK_FADE := 14.0                # and settles at this rate, 1/s
const CHEST := Vector3(0.0, 1.35, 0.0) # in the player's frame: rounds are checked for a wall from here to the muzzle
const VIEW_TURN := deg_to_rad(9.0)   # first person: the gun's barrel turned in toward the crosshair
const HAND := 0.08                     # m from the wrist bone to the middle of the palm
const ACTIONS := ["gun_draw", "gun_next", "gun_fire", "gun_aim", "gun_reload", "melee"]
const HIP_SPREAD := 2.4                # spread multiplier from the hip (1 aimed)
const MOVE_SPREAD := 0.7               # added at full walking speed
const BLOOM_FADE := 3.5                # bloom lost a second
const BLOOM_MAX := 2.5
const RECOVER := 0.65                  # share of the recoil the view settles back by
const RECOVER_RATE := deg_to_rad(18.0) # rad/s it settles
const SNAP_CONE := deg_to_rad(16.0)    # pad: LT pressed, the nearest target this far off the crosshair is snapped to
const SNAP_TIME := 0.12
const STICK_CONE := deg_to_rad(5.0)    # pad, aiming: the view slows and follows a target this near the crosshair
const STICK_SLOW := 0.45               # look speed over a target
const MAGNET := 2.5                    # 1/s the view follows a target under the crosshair
const PUNCH_TIME := 0.38
const PUNCH_HIT := 0.14                # s into the jab when it lands
const PUNCH_REACH := 1.5               # m
const PUNCH_DAMAGE := 14.0

var w                 # the world
var drawn := false    # the carried gun is out
var aiming := false   # the aim control is held
var aim := 0.0        # 0..1, eased: the camera's pull-in (player.gd reads it)
var raise := 0.0      # 0..1, eased: low ready -> on the line of sight
var reloading := 0.0  # s left of a reload, 0 when not reloading
var shift := 0.0      # s left of a draw or holster movement
var shift_kind := ""  # "draw" or "holster"
var mount             # weapons.gd Mount on the player, made on the first draw
var menu_up := Callable()   # main.gd: true while a screen has the input
var hold_aim := false       # test hooks (LOWLIGHT_AIM / LOWLIGHT_FIRE): as if the control were held
var hold_fire := false
var materials: Array = []   # every gun material, for island.gd's re-lighting of the player
var muzzle_local := Vector3(0.2, 1.3, -0.7)   # the muzzle in the player's frame: where rounds leave
var flash_local := Vector3(0.2, 1.3, -0.7)    # the muzzle as drawn (first person draws a zoomed gun further off)
var busy_usec := 0          # script time in the tick, for profiling
var shots_fired := 0        # trigger pulls that fired, for tests
var hit_mark := 0.0         # s left of the hit marker (a round of his struck something)
var kill_mark := 0.0        # s left of the kill marker (enemies.gd sets it)
var aim_on := ""            # what the crosshair is on: "enemy", "person", "machine" or ""
var punches := 0            # jabs thrown, for tests
var punch := 0.0            # s left of the jab under way

var _gun: Node3D             # the gun in the hand
var _mesh: MeshInstance3D
var _meshes := {}            # id -> ArrayMesh
var _spots := {}             # id -> {"muzzle", "fore", "view"}: from the model, or SHAPES for the box fallback
var _shown := ""             # the id `_mesh` is showing
var _placed := false         # the gun has been put somewhere since it was drawn
var _gun_local := Transform3D()   # third person: the gun in the player's frame, as last posed in his hand (physics tick)
var _stale := false          # a menu had the input: wait for the gun controls to be let go
var _trigger := false        # the fire control is held (and the game has the input)
var _cool := 0.0             # s until the next round; runs below zero by the part of a tick left over, so the rate is exact
var _since_shot := 99.0
var _flash := 0
var _kick := 0.0
var _bloom := 0.0
var _climb := 0.0            # rad of recoil still to settle back
var _hits_seen := 0          # mount.rounds_hit last tick
var _snap_to: Variant = null # the mark LT snapped to, while the snap eases in
var _snap_left := 0.0
var _was_aiming := false
var _punch_side := "Right"
var _punch_done := false


func setup(world) -> void:
	w = world
	var rng := RandomNumberGenerator.new()   # its own: nothing here touches the world's numbers
	rng.seed = 5150
	var trim: ShaderMaterial = w.mat(Tex.noise(rng, Color(0.27, 0.28, 0.35), 0.04))
	_lift(trim)
	var kit: ShaderMaterial = null
	if ResourceLoader.exists(MODELS + "colormap.res"):
		kit = w.mat(load(MODELS + "colormap.res"))
		_lift(kit)
	for id in ORDER:
		var body: ShaderMaterial = w.mat(Tex.noise(rng, SHAPES[id]["paint"], 0.05))
		var glow: ShaderMaterial = w.mat(Tex.noise(rng, w.combat.weapons.WEAPONS[id]["colour"], 0.0), Vector2.ONE, Color.WHITE, 1.0)
		var path: String = MODELS + id + ".res"
		if kit != null and ResourceLoader.exists(path):
			var model: ArrayMesh = load(path)
			for s in model.get_surface_count():
				model.surface_set_material(s, kit)
			_meshes[id] = model
			# First person: held within reach of his arms (they are drawn holding it); a long stock is let run
			# past the camera's right cheek, low, rather than pushing the gun out of reach.
			var back := maxf(0.0, model.get_aabb().end.z - 0.1)
			var view := Vector3(0.16, -0.21, -0.36)
			if GUNS[id]["two_hands"]:
				view = Vector3(0.23, -0.31, -0.40 - back * 0.3)
			_spots[id] = {"muzzle": model.get_meta("muzzle"), "fore": model.get_meta("fore"), "view": view}
		else:
			_lift(body)
			materials.append(glow)
			_meshes[id] = _make_mesh(SHAPES[SHAPES[id].get("like", id)]["parts"], {"body": body, "trim": trim, "glow": glow})
			_spots[id] = {"muzzle": SHAPES[id]["muzzle"], "fore": SHAPES[id]["fore"], "view": SHAPES[id]["view"]}
	_gun = Node3D.new()
	_gun.visible = false
	add_child(_gun)
	_mesh = MeshInstance3D.new()
	_gun.add_child(_mesh)


## Lifted ambient, as the machines have: a gun must read in the hand at night at 320 x 240.
func _lift(m: ShaderMaterial) -> void:
	m.set_shader_parameter("ambient", Vector3(0.62, 0.59, 0.68))
	materials.append(m)


## One mesh for a gun, a surface per material, from its table of boxes.
func _make_mesh(parts: Array, mats: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in mats:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in parts:
			if part[0] == key:
				Bogey._box(st, part[1], part[2])
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[key])
	return mesh


# --- what the rest of the game asks -----------------------------------------------------------

## The gun in hand ("" for none), if it is one this build knows.
func held() -> String:
	var id := str(Game.guns["held"])
	return id if GUNS.has(id) else ""


## HUD line while a gun is out ("WREN 9  12/12"), else "".
func hint() -> String:
	var id := held()
	if not drawn or id == "" or mount == null:
		return ""
	if reloading > 0.0:
		return "%s  RELOADING" % GUNS[id]["label"]
	return "%s  %d/%d" % [GUNS[id]["label"], int(mount.ammo[id]), int(GUNS[id]["mag"])]


## What the body should play under the arms while a gun is out (player.gd): {"state", "clip", "from",
## "rate", "move"}. "state" changes when the clip must start over; "move" means play it as a walk or run
## (hero.move matches it to the ground speed). An empty "clip" leaves the body to the ordinary clips.
func body(hero, moving: bool, running: bool, input: Vector2) -> Dictionary:
	var id := held()
	if id == "" or hero == null:
		return {"clip": ""}
	var kind := "rifle" if GUNS[id]["two_hands"] else "pistol"
	var b := {"state": "", "clip": "", "from": 0.0, "rate": 1.0, "move": false}
	if shift > 0.0:
		var s: Array = SHIFTS[kind][shift_kind]
		b = {"state": shift_kind, "clip": s[0], "from": s[1], "rate": (float(s[2]) - float(s[1])) / SHIFT_TIME, "move": false}
	elif reloading > 0.0:
		var c := kind + "_reload"
		b = {"state": "reload", "clip": c, "from": 0.0, "rate": hero.length(c) / float(GUNS[id]["reload"]), "move": false}
	elif moving:
		if input.y < -0.5 and absf(input.x) < 0.5:   # forward: the gun walk; sideways and back keep the plain one
			var c := kind + ("_run" if running else "_walk")
			b = {"state": c, "clip": c, "from": 0.0, "rate": 1.0, "move": true}
	else:
		var c := kind + ("_aim" if aiming else "_fire" if _since_shot < 0.4 else "_idle")
		b = {"state": c, "clip": c, "from": 0.0, "rate": 1.0, "move": false}
	if b["clip"] != "" and not hero.has(b["clip"]):
		b["clip"] = ""
	return b


## The camera's field of view while aiming the gun in hand.
func zoom() -> float:
	var id := held()
	return float(GUNS[id]["zoom"]) if id != "" else 70.0


## True while he must not run: aiming, the trigger held, or a round just fired.
func steady() -> bool:
	return drawn and (aiming or _trigger or _since_shot < 0.3)


## Forgets the gun controls until they are let go (main.gd: the click that takes the mouse back).
func swallow() -> void:
	_stale = true


func holster() -> void:
	shift = 0.0
	shift_kind = ""
	drawn = false
	aiming = false
	_trigger = false
	reloading = 0.0
	_gun.visible = false
	if w.player != null and w.player.hero != null:
		w.player.hero.poser = Callable()


## Takes the gun out. False (with a word on the HUD) where that is not allowed.
func draw() -> bool:
	var p = w.player
	if p == null or p.vehicle != null or bool(p.get_meta("seated", false)):
		return false
	var owned: Array = Game.guns["owned"]
	if held() == "":
		for id in ORDER:
			if owned.has(id):
				Game.hold_gun(id)
				break
	if held() == "":
		Game.message.emit("No gun. Get one on the phone: ARMS.")
		return false
	if w.indoors(p.global_position):
		Game.message.emit("Not in here.")
		return false
	if mount == null:
		var loadout := {}
		for id in GUNS:
			loadout[id] = int(GUNS[id]["mag"])   # every gun keeps its own magazine
		mount = w.combat.weapons.make_mount(p, muzzle_local, loadout, 0)
		mount.street = true   # an air-combat machine flying low over the street is not his to shoot
	drawn = true
	raise = 0.0
	_placed = false
	_since_shot = 99.0
	shift = SHIFT_TIME
	shift_kind = "draw"
	if p.hero != null:
		p.hero.poser = _pose
	return true


## The next gun owned, in shop order. A reload under way is abandoned.
func next_gun() -> void:
	var owned: Array = Game.guns["owned"]
	var at := ORDER.find(held())
	for step in range(1, ORDER.size()):
		var id: String = ORDER[(at + step) % ORDER.size()]
		if owned.has(id):
			Game.hold_gun(id)
			reloading = 0.0
			_cool = minf(_cool, 0.3)
			raise = 0.0
			return


func reload() -> void:
	var id := held()
	if reloading > 0.0 or id == "" or int(mount.ammo[id]) >= int(GUNS[id]["mag"]):
		return
	reloading = float(GUNS[id]["reload"])


# --- every tick -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	_tick(delta)
	busy_usec += Time.get_ticks_usec() - started


func _tick(delta: float) -> void:
	var p = w.player
	if p == null:
		return
	if Game.paused or (menu_up.is_valid() and menu_up.call()):
		_stale = true
		return
	var live := true   # the gun controls are the game's to read
	if _stale:
		live = false
		_stale = ACTIONS.any(func(a: String) -> bool: return Input.is_action_pressed(a))
	if drawn and (p.vehicle != null or bool(p.get_meta("seated", false)) or held() == "" or w.indoors(p.global_position)):
		holster()   # in a vehicle, sitting down, indoors
	if live and Input.is_action_just_pressed("gun_draw"):
		if drawn and shift_kind != "holster":
			shift = SHIFT_TIME   # put away: the hand takes it down first
			shift_kind = "holster"
		elif not drawn:
			draw()
	if shift > 0.0:
		shift -= delta
		if shift <= 0.0:
			shift = 0.0
			if shift_kind == "holster":
				holster()
				return
			shift_kind = ""
	aiming = drawn and shift <= 0.0 and ((live and Input.is_action_pressed("gun_aim")) or hold_aim)
	aim = move_toward(aim, 1.0 if aiming else 0.0, delta / AIM_EASE)
	_since_shot += delta
	_kick = maxf(0.0, _kick - _kick * KICK_FADE * delta - 0.2 * delta)
	_cool -= delta
	hit_mark = maxf(0.0, hit_mark - delta)
	kill_mark = maxf(0.0, kill_mark - delta)
	_bloom = maxf(0.0, _bloom - BLOOM_FADE * delta)
	_melee(delta, live)
	if not drawn:
		_trigger = false
		_cool = maxf(_cool, 0.0)
		aim_on = ""
		return
	if int(mount.rounds_hit) > _hits_seen:
		hit_mark = 0.18
	_hits_seen = int(mount.rounds_hit)
	_aim_help(delta)
	var moving: float = clampf(Vector2(p.velocity.x, p.velocity.z).length() / 2.2, 0.0, 1.0)
	mount.spread_mult = lerpf(HIP_SPREAD, 1.0, aim) + MOVE_SPREAD * moving + _bloom
	if live and Input.is_action_just_pressed("gun_next"):
		next_gun()
	if live and Input.is_action_just_pressed("gun_reload"):
		reload()
	_trigger = ((live and Input.is_action_pressed("gun_fire")) or hold_fire) and shift <= 0.0
	if not _trigger:
		_cool = maxf(_cool, 0.0)
	var id := held()
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.00001:
			reloading = 0.0
			mount.ammo[id] = int(GUNS[id]["mag"])
	if _trigger and reloading <= 0.0:
		if int(mount.ammo[id]) == 0:
			reload()   # an empty magazine reloads on the next pull
		elif _cool <= 0.00001:
			_shoot(id, delta)
	var up := aiming or _since_shot < RAISED_AFTER_SHOT
	raise = move_toward(raise, 1.0 if up else 0.0, delta / POSE_EASE)
	if _flash > 0:
		_flash -= 1
		var c: Color = w.combat.weapons.WEAPONS[id]["colour"]
		w.combat.weapons.glow_now(p.global_transform * flash_local, FLASH_SIZE, Color(c.r, c.g, c.b, 1.2))


## One pull of the trigger: from the muzzle toward what the crosshair is on.
func _shoot(id: String, delta: float) -> void:
	var p = w.player
	var weapons = w.combat.weapons
	var spec: Dictionary = weapons.WEAPONS[id]
	if not p.third:
		muzzle_local = p.global_transform.affine_inverse() * (_view_transform(id, false) * (_spots[id]["muzzle"] as Vector3))
	var space := get_world_3d().direct_space_state
	var cam: Camera3D = p.cam
	var look := -cam.global_transform.basis.z
	var muzzle: Vector3 = p.global_transform * muzzle_local
	# A gun poked into a wall fires from this side of it, never from inside or beyond.
	var chest: Vector3 = p.global_transform * CHEST
	var query := PhysicsRayQueryParameters3D.create(chest, muzzle)
	query.exclude = [p.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		muzzle = (hit.position as Vector3).move_toward(chest, 0.06)
	# What the crosshair is on: a ray through the middle of the screen, starting level with
	# the muzzle so nothing between the camera and the player counts.
	var from := cam.global_position + look * maxf(0.0, (muzzle - cam.global_position).dot(look))
	var point: Vector3 = from + look * float(spec["range"])
	query = PhysicsRayQueryParameters3D.create(from, point)
	query.exclude = [p.get_rid()]
	hit = space.intersect_ray(query)
	if not hit.is_empty():
		point = hit.position
	# Machines and people are hit by their radius, not a body, so the crosshair finds them the same way.
	for m in _marks():
		var c: Vector3 = m["at"]
		var r: float = m["radius"]
		var along := (c - from).dot(look)
		var wide: float = (from + look * along).distance_to(c)
		if along > 0.0 and wide < r and along < (point - from).dot(look):
			point = from + look * maxf(0.0, along - sqrt(r * r - wide * wide))
	var dir := look
	if (point - muzzle).dot(look) > NEAR_AIM:
		dir = (point - muzzle).normalized()
	if Game.using_pad:
		dir = _assist(muzzle, dir, spec, space)
	mount.muzzle = p.global_transform.affine_inverse() * muzzle
	mount.wait[id] = 0.0   # the rate is kept here (`_cool`), to the fraction of a tick
	if not weapons.fire(mount, id, dir):
		return
	_cool = maxf(_cool, -delta) + 1.0 / float(spec["rate"])
	_since_shot = 0.0
	_flash = FLASH_TICKS
	_kick = 1.0
	shots_fired += 1
	var h: Array = HANDLING.get(id, [1.0, 0.3])
	var kick := deg_to_rad(float(h[0])) * (0.6 if aiming else 1.0)
	p.pitch = clampf(p.pitch + kick, -1.4, 1.4)
	p.rotate_y(randf_range(-0.35, 0.35) * kick)
	p.look(Vector2.ZERO)
	_climb += kick * RECOVER
	_bloom = minf(BLOOM_MAX, _bloom + float(h[1]))


## Pad aim assist: a live machine within ASSIST_CONE of the line of fire, in range and in plain
## sight, pulls the shot ASSIST_SHARE of the way onto it (led by its speed).
func _assist(muzzle: Vector3, dir: Vector3, spec: Dictionary, space: PhysicsDirectSpaceState3D) -> Vector3:
	var best := dir
	var least := ASSIST_CONE
	for m in _marks():
		var to: Vector3 = (m["at"] as Vector3) - muzzle
		var dist := to.length()
		if dist > float(spec["range"]) or dist < NEAR_AIM:
			continue
		to += (m["vel"] as Vector3) * (dist / float(spec["speed"]))
		var off := dir.angle_to(to)
		if off >= least:
			continue
		var query := PhysicsRayQueryParameters3D.create(muzzle, muzzle + to.normalized() * maxf(0.0, dist - float(m["radius"])))
		query.exclude = [w.player.get_rid()]
		if not space.intersect_ray(query).is_empty():
			continue   # something solid is in the way
		least = off
		best = dir.slerp(to.normalized(), ASSIST_SHARE)
	return best


## Everything the aim helpers know of: live street machines, then enemies.gd's marks (enemies, street people).
## {"node", "at", "radius", "vel", "kind"}.
func _marks() -> Array:
	var out: Array = []
	if w.strays != null:
		for s in w.strays.list:
			if is_instance_valid(s) and s.alive:
				out.append({"node": s, "at": s.global_position, "radius": float(s.radius), "vel": s.velocity, "kind": "machine"})
	if w.get("enemies") != null:
		out.append_array(w.enemies.marks())
	return out


## The spread of the next round (rad, half-angle), for the reticle.
func spread_angle() -> float:
	var id := held()
	if id == "" or mount == null:
		return 0.0
	return float(w.combat.weapons.WEAPONS[id]["spread"]) * float(mount.spread_mult)


## Look speed (player.gd `look`): slower while a pad aims over a target, so it is easy to stay on.
func look_scale() -> float:
	if drawn and aiming and Game.using_pad and aim_on in ["enemy", "machine"]:
		return STICK_SLOW
	return 1.0


## The mark nearest the crosshair within `cone`, in range and in plain sight (enemies first, people last), or null.
func _nearest_mark(cone: float, people_too: bool) -> Variant:
	var p = w.player
	var cam: Camera3D = p.cam
	var look := -cam.global_transform.basis.z
	var from := cam.global_position
	var id := held()
	var reach: float = float(w.combat.weapons.WEAPONS[id]["range"]) if id != "" else 60.0
	var best: Variant = null
	var least := cone
	var space := get_world_3d().direct_space_state
	for m in _marks():
		if m["kind"] == "person" and not people_too:
			continue
		var to: Vector3 = (m["at"] as Vector3) - from
		if to.length() > reach or to.dot(look) <= 0.0:
			continue
		var off := look.angle_to(to) * (1.6 if m["kind"] == "person" else 1.0)
		if off >= least:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, (m["at"] as Vector3) - to.normalized() * float(m["radius"]))
		q.exclude = [p.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		least = off
		best = m
	return best


## Aim helpers each tick with a gun out: what the crosshair is on, the recoil settling, and on a pad the LT snap and
## the pull toward a target under the crosshair.
func _aim_help(delta: float) -> void:
	var p = w.player
	var on: Variant = _nearest_mark(deg_to_rad(2.5), true)
	aim_on = str(on["kind"]) if on != null else ""
	if _climb > 0.0 and _since_shot > 0.08:
		var back := minf(_climb, RECOVER_RATE * delta)
		_climb -= back
		p.pitch = clampf(p.pitch - back, -1.4, 1.4)
		p.look(Vector2.ZERO)
	if not Game.using_pad:
		_was_aiming = aiming
		return
	if aiming and not _was_aiming:
		_snap_to = _nearest_mark(SNAP_CONE, false)
		if _snap_to == null:
			_snap_to = _nearest_mark(SNAP_CONE * 0.5, true)
		_snap_left = SNAP_TIME
	_was_aiming = aiming
	if not aiming:
		_snap_to = null
		return
	if _snap_to != null and _snap_left > 0.0 and is_instance_valid(_snap_to["node"]):
		_snap_left -= delta
		_turn_toward(_snap_target(_snap_to), 1.0 - exp(-delta / (SNAP_TIME * 0.35)))
		return
	var near: Variant = _nearest_mark(STICK_CONE, false)
	if near != null:
		_turn_toward(_snap_target(near), 1.0 - exp(-MAGNET * delta))


func _snap_target(m: Dictionary) -> Vector3:
	var n = m["node"]
	if m["kind"] == "machine":
		return n.global_position
	return (n as Node3D).global_position + Vector3(0, 1.3, 0)


## Turns him and the view a share `k` of the way to look at `at`.
func _turn_toward(at: Vector3, k: float) -> void:
	var p = w.player
	var d: Vector3 = at - p.cam.global_position
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = lerp_angle(p.rotation.y, yaw, k)
	p.pitch = lerpf(p.pitch, pitch, k)
	p.look(Vector2.ZERO)


# --- melee -------------------------------------------------------------------------------------

## The melee control, unarmed: a jab, alternate hands; lands PUNCH_HIT in on the nearest person or enemy in front.
func _melee(delta: float, live: bool) -> void:
	var p = w.player
	if punch > 0.0:
		punch -= delta
		if not _punch_done and punch <= PUNCH_TIME - PUNCH_HIT:
			_punch_done = true
			_land_punch()
		if punch <= 0.0:
			punch = 0.0
			if p.hero != null and not drawn:
				p.hero.poser = Callable()
		return
	if not live or drawn or not Input.is_action_just_pressed("melee"):
		return
	if p.vehicle != null or bool(p.get_meta("seated", false)) or p.fishing or p.act != "":
		return
	punch = PUNCH_TIME
	punches += 1
	_punch_done = false
	_punch_side = "Left" if _punch_side == "Right" else "Right"
	if p.hero != null:
		p.hero.poser = _punch_pose
		p.hero.rotation.y = PI   # the body squares up to where the camera looks


func _punch_pose(hero) -> void:
	if not hero.arms.has(_punch_side):
		return
	var p = w.player
	var t := 1.0 - punch / PUNCH_TIME
	var out := sin(clampf(t / 0.55, 0.0, 1.0) * PI * 0.5) if t < 0.55 else 1.0 - (t - 0.55) / 0.45
	var frame: Basis = p.global_transform.basis
	var sh: Vector3 = hero.shoulder(_punch_side)
	var side := 1.0 if _punch_side == "Right" else -1.0
	var rest := sh - frame.z * 0.25 - frame.y * 0.25 + frame.x * side * 0.05
	var hit := sh - frame.z * 0.62 + frame.x * -side * 0.08 + frame.y * 0.02
	hero.reach(_punch_side, rest.lerp(hit, clampf(out, 0.0, 1.0)), -frame.y * 0.8 + frame.x * side * 0.6)


func _land_punch() -> void:
	var p = w.player
	var me: Vector3 = p.global_position
	var fwd: Vector3 = -p.global_transform.basis.z
	var best: Variant = null
	var least := PUNCH_REACH
	if w.get("enemies") == null:
		return
	for m in w.enemies.marks():
		var n: Node3D = m["node"]
		var to := n.global_position - me
		to.y = 0.0
		var d := to.length()
		if d < least and (d < 0.4 or to.normalized().dot(fwd) > 0.45):
			least = d
			best = m
	if best == null:
		return
	var n = best["node"]
	var at: Vector3 = (n as Node3D).global_position + Vector3(0, 1.45, 0)
	if best["kind"] == "enemy":
		n.hurt(PUNCH_DAMAGE, at, fwd, true)
	else:
		w.enemies.hurt_person(n, PUNCH_DAMAGE, at, fwd, true, me)
	hit_mark = 0.18
	w.enemies._sound("punch", at)


# --- the gun in the hand ----------------------------------------------------------------------

## How far the gun is pitched: on the line of sight when raised, LOW_READY below it at rest.
func _gun_pitch() -> float:
	var sight: float = w.player.pitch
	return lerpf(maxf(sight - LOW_READY, LOWEST), sight, raise) + _kick * KICK


## Third person. hero.gd calls this each frame after the clip is applied: the right hand goes
## where the grip is, the gun is hung on it along the line of fire, and the left hand goes to
## the fore-end of a two-handed gun. One-handed guns leave the left arm to the clip.
func _pose(hero) -> void:
	var p = w.player
	var id := held()
	if not drawn or id == "" or not hero.arms.has("Right"):
		return
	if not p.third:
		_pose_first(hero, id)
		return
	if shift > 0.0:
		# The arms are the clip's. The gun rides in the right hand once it has reached the holster (drawing)
		# and until it is back there (putting away), barrel along the forearm.
		var t := 1.0 - shift / SHIFT_TIME
		if (t < SHIFT_GRAB) if shift_kind == "draw" else (t > 1.0 - SHIFT_GRAB):
			_gun.visible = false
			_placed = false
			return
		var sk: Skeleton3D = hero.skeleton
		var chain: Array = hero.arms["Right"]
		var elbow: Vector3 = sk.global_transform * sk.get_bone_global_pose(chain[1]).origin
		var hand: Vector3 = sk.global_transform * sk.get_bone_global_pose(chain[2]).origin
		var fore := (hand - elbow).normalized()
		var up: Vector3 = p.global_transform.basis.z if absf(fore.y) > 0.95 else Vector3.UP
		_show(id, Transform3D(Basis.looking_at(fore, up), hand + fore * HAND))
		return
	var frame: Basis = p.global_transform.basis   # he faces where the camera looks
	var aimed := frame * Basis(Vector3.RIGHT, _gun_pitch())
	var along := -aimed.z
	var from: Vector3 = hero.shoulder("Right")
	var grip: Vector3
	var two: bool = GUNS[id]["two_hands"]
	if two:
		# Stock at the shoulder: the grip a little ahead of it and in toward the chest, elbow down.
		# At rest it is carried lower and out to the side, where the camera behind him can see it.
		grip = from + along * 0.22 + aimed.y * 0.03 + frame.x * (0.14 * (1.0 - raise) - 0.03) - frame.y * 0.1 * (1.0 - raise)
	else:
		# One hand, the arm nearly straight along the line of fire.
		grip = from + along * 0.41 + aimed.y * 0.03 + frame.x * (0.06 + 0.08 * (1.0 - raise))
	var wrist: Vector3 = hero.reach("Right", grip - along * HAND, -frame.y * 0.8 + frame.x * 0.6)
	_show(id, Transform3D(aimed, wrist + along * HAND))
	if two and hero.arms.has("Left") and reloading <= 0.0:   # reloading, the left hand is the clip's
		var fore: Vector3 = _gun.global_transform * (_spots[id]["fore"] as Vector3)
		hero.reach("Left", fore, -frame.y * 0.8 - frame.x * 0.6)


## First person (hero.gd `headless`: the body is drawn without its head): the gun stays where
## `_view_transform` hangs it in front of the camera, and his hands are brought to it, the right to the grip
## and the left to the fore-end of a two-handed gun (a pistol's left hand steadies the right one). An arm
## too short to get there points at it.
func _pose_first(hero, id: String) -> void:
	var at := _view_transform(id)
	_show(id, at)
	var frame: Basis = w.player.global_transform.basis
	var along := -at.basis.z
	hero.reach("Right", at.origin - along * HAND, -frame.y * 0.8 + frame.x * 0.6)
	if reloading > 0.0 or not hero.arms.has("Left"):
		return   # reloading, the left hand is the clip's
	var fore: Vector3 = at * (_spots[id]["fore"] as Vector3)
	if not GUNS[id]["two_hands"]:
		fore = at * Vector3(-0.045, -0.03, 0.02)   # cupping the right hand from the left
	hero.reach("Left", fore - along * HAND * 0.5, -frame.y * 0.8 - frame.x * 0.6)


## First person: where the gun hangs in front of the camera, lower right, coming up and in as it is raised.
## `as_drawn` false gives it without the push away for zoom: that is where its rounds leave.
func _view_transform(id: String, as_drawn := true) -> Transform3D:
	var at: Vector3 = _spots[id]["view"]
	if as_drawn:
		at.z *= lerpf(1.0, tan(deg_to_rad(35.0)) / tan(deg_to_rad(zoom() * 0.5)), aim)
	var tilt := (raise - 1.0) * LOW_READY * 0.6 + _kick * KICK
	# Turned a little in toward the middle of the view (less as it comes up to aim), so its right side shows.
	var turn := VIEW_TURN * (1.0 - 0.6 * aim)
	return w.player.cam.global_transform * Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt),
		at + Vector3(0, 0, _kick * 0.02))


func _show(id: String, at: Transform3D) -> void:
	if _shown != id:
		_shown = id
		_mesh.mesh = _meshes[id]
	_gun.global_transform = at
	_gun.visible = true
	_placed = true
	_gun_local = w.player.global_transform.affine_inverse() * at
	flash_local = w.player.global_transform.affine_inverse() * (at * (_spots[id]["muzzle"] as Vector3))
	if w.player.third:
		muzzle_local = flash_local


func _process(_delta: float) -> void:
	var p = w.player
	var id := held()
	if p == null or not drawn or id == "" or p.vehicle != null:
		_gun.visible = false
		return
	if not p.third:
		_show(id, _view_transform(id))
	elif not _placed:
		_gun.visible = false   # until the body has been posed once
	else:
		# Posed in his hand at the tick; drawn where his body is drawn this frame (between ticks), so it stays in the hand.
		_gun.global_transform = p.get_global_transform_interpolated() * _gun_local
