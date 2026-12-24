extends Node
## Autoload "Game": player stats, clock, economy and saving.

signal message(text: String)
signal slept(passed_out: bool)
## REPRINT (GAMEPLAY.md): the player died; main.gd moves him to the clinic's printer (story site "reprint_wake").
signal reprinted(cause: String, lost: int)
## Evicted: the save has just been reset to day 1. main.gd saves it and rebuilds the scene, as NEW GAME does.
signal evicted

const SAVE_PATH := "user://save.json"
const Cast := preload("res://scripts/cast.gd")
const Contracts := preload("res://scripts/contracts.gd")
const RENT := 40
const FOOD_COST := 12
const HOME_FOOD_COST := 6      # eating from your own fridge is cheaper than the stall
const CIG_PACK_COST := 14      # a pack from a cigarette machine
const CIG_PACK := 10           # cigarettes in a pack
const LEASE_TOTAL := 4000      # buy the penthouse outright and the nightly rent stops
const LEASE_STEP := 250
## Courier ranks: [deliveries needed, title]. Each rank adds 15% to every fee.
const RANKS := [[0, "RUNNER"], [4, "COURIER"], [10, "PILOT"], [20, "FIXER"], [35, "LEGEND"]]
const EVICT_DEBT := 200
## A whole day lasts about 24 real minutes (GAMEPLAY.md; it was 9.5 for the waking part). There is no hard cutoff any
## more: fatigue sends you to bed. Energy runs out after about 20 waking hours; past that you have EXHAUST_GRACE game
## minutes before you pass out where you stand.
const MINUTES_PER_SECOND := 1.0
const WAKE_MINUTE := 7.0 * 60.0
const ENERGY_DRAIN := 100.0 / (20.0 * 60.0)   # per game minute: a full bar lasts 20 game hours
const HUNGER_DRAIN := 100.0 / (14.0 * 60.0)   # per game minute: a full belly lasts 14 game hours
const EXHAUST_GRACE := 45.0                   # game minutes on an empty energy bar before passing out
## The bank (GAMEPLAY.md: a wallet and bank split). `credits` is the wallet: cash on hand, what every shop takes and
## what a reprint loses. `bank` is safe. Moving money from the phone costs BANK_FEE (at least 1 cr) either way.
const BANK_FEE := 0.02
## Death is REPRINT: your chip is printed into a new body at Ferro's clinic. You lose the wallet and any cargo, the job
## fails, and the body costs REPRINT_FEE (bank first, then debt, never so far that it alone evicts you).
## `health` is the body on foot (0..100): falls hurt it (player.gd), it heals HEAL_RATE a game minute.
const REPRINT_FEE := 150
## Where you live (GAMEPLAY.md: the slum start). New games start at "squat" (Nell's lean-to on Kiln's west shore, story
## site west_shore: no rent); the Harbour Tower penthouse is leased later for LEASE_DEPOSIT at its street doors, which
## makes `base` "penthouse" (its nightly RENT and the lease buy-out as before). Saves from before the slum start load as
## "penthouse".
const LEASE_DEPOSIT := 1200
const HEAL_RATE := 0.4

var credits := 60
var bank := 0
var debt := 0
var base := "penthouse"
## Heat (heat.gd): how hard each side is looking for you, 0..5 (GAMEPLAY.md). Cools HEAT_COOL a game minute unless
## `heat_seen` (a pursuit is on you), HIDE_MULT times faster while `heat_hiding` (indoors). Saved.
const HEAT_COOL := 1.0 / 25.0
const HIDE_MULT := 4.0
const RAID_AT := 3
const FINE_PER_LEVEL := 150
var heat := {"law": 0.0, "street": 0.0}
var heat_seen := false
var heat_hiding := false
var health := 100.0
var reprints := 0
var _exhausted := 0.0   # game minutes spent on an empty energy bar (not saved: sleeping clears it)
var _warned_tired := false
var day := 1
var minutes := WAKE_MINUTE
var hunger := 100.0
var energy := 100.0
var deliveries := 0
var best_drift := 0
var best_hover_drift := 0   # hover-car drifts (car.gd `_hover_score`), kept apart: they score far higher
var poker_wins := 0
var drops := {}
var cigs := 0                  # cigarettes carried; the smoke control lights one (player.gd)
## Gifts carried for the cast (talk.gd GIVE): cast.gd like/hate tag -> count. Bought at the market's odds-and-ends
## stand (story/market.gd -> talk.gd `open_shop`). Saved as "gift_items"; old saves carry none.
var gift_items := {}
## Housing writes these after a night in a furnished home. 1 is ordinary hunger.
var comfort_hunger := 1.0
var comfort_pay := 0.0

var lease_paid := 0
## Bought homes. Owned ids, the one you wake in, and each home's furniture.
## Housing (scripts/housing/) is the only writer.
var housing := {"owned": [], "home": "", "layouts": {}}
## Vehicles parked in a home's garage (housing/garages.gd is the only writer): vehicle name -> {"at": garage id,
## "p": [x, y, z] in the garage's frame, "yaw"}. Old saves have none.
var garages := {}

var has_parcel := false
var parcel_pay := 0
var parcel_bonus := 0     # extra paid if the parcel arrives before the express clock runs out
var parcel_clock := 0.0   # seconds left on the express clock
var parcel_drop := ""          # name of the drop point it is for (world.gd finds the point again after a load)
var parcel_flavour := "mail"   # contracts.gd FLAVOURS id: the fiction, the side and its reputation
var run_style := 0.0           # drift points scored while carrying (car.gd `note_style`): the run score's style
var paused := false

# Air combat (combat.gd). A sortie is an accepted combat contract: the index of its entry in
# combat.gd's ENCOUNTERS, or -1 for none.
var sortie := -1
var sortie_pay := 0
var sorties_won := 0
var kills := 0
# Flight settings (flight.gd), saved with the game.
var invert_y := false        # pushing the stick forward lifts the nose
var flight_assist := true    # JET mode rolls back to wings-level when the stick is let go
var rumble_on := true        # SETTINGS: CONTROLLER RUMBLE (feel.gd: crashes, landings, slides, guns, blasts, hurt)
var shake_on := true         # SETTINGS: CAMERA SHAKE (feel.gd; off for anyone the motion bothers)
# Sound levels per bus, 0..1, saved with the game. "master" and "music" drive music.gd; the
# others wait for sound effects. No screen sets them yet.
const AUDIO_DEFAULTS := {"master": 0.8, "music": 0.5, "sfx": 1.0, "ambience": 1.0, "ui": 1.0}
var audio := AUDIO_DEFAULTS.duplicate()
## LIGHTING HIGH (per-pixel lights, normal maps, detail grain: lighting.gd) or LOW (the per-vertex picture, the
## Steam Deck's fallback). Saved; saves from before the setting load as HIGH.
var lighting_high := true
## DISPLAY: full screen (default) or a window. Saved; main.gd `apply_display` applies it.
var fullscreen := true
var music_on := true   # the music on/off switch (M, holding Back, or SETTINGS); the volume is kept
## Test cheats, switched on the phone's CHEATS app and saved: `ammo` (the player's aircraft
## never run out or jam), `boost` (the JET boost tank stays full), `armour` (the player's
## aircraft take no damage), `needs` (hunger and energy stand still).
## `perf` shows the performance readout (main.gd: frame rate, 1% low, frame time, draw calls, triangles, place).
const CHEAT_DEFAULTS := {"ammo": false, "boost": false, "armour": false, "needs": false, "perf": false, "body": false, "bite": false}
var cheats := CHEAT_DEFAULTS.duplicate()
var hero_look := 0   # CHEATS OUTFIT 1-10: index into hero.gd LOOKS (saved; NEW GAME keeps it)
# Guns carried on foot (foot.gd): the ids owned (keys of foot.gd's GUNS) and the one in hand
# ("" for none). They only ever hit machines (strays.gd), never the city, traffic or people.
var guns := {"owned": [], "held": ""}
# Pest control (strays.gd), the on-foot contract: the index of the accepted entry in
# strays.gd's SITES, or -1 for none.
var pest := -1
var pest_pay := 0
var pests_won := 0
var hulls := {}      # aircraft name -> hull left (combat.gd `_note`); missing means undamaged
var pest_down := 0   # machines of the open pest contract already shot down (a reload does not bring them back)
var strays_down := 0
## Tutorial tips (tips.gd): ids the player has learned (used the control, or read the card long
## enough), and whether new tips pop up at all. Saved; kept through an eviction restart.
var tips := {}
var tips_on := true
## The named people and everything the game remembers about them (GAMEPLAY.md "People and interactions"): bond,
## trust, reputation per side, deeds, texts, meets, story flags. Built and repaired by cast.gd; saved under "social".
var social: Dictionary = Cast.fresh()
## Fishing (fishing.gd is the only writer): `rod` the best tier owned (0 none), `equip` the one in hand, `bait`
## counts by id, `use_bait` the one on the hook, `cooler` the catch carried ({id, cm, kg, value}), `journal` per
## species ({count, best_cm, best_kg, first_day, where, time}) and totals. Saves without it load these defaults.
const FISHING_DEFAULTS := {"rod": 0, "equip": 0, "bait": {}, "use_bait": "", "cooler": [], "journal": {},
	"caught": 0, "sold": 0, "earned": 0, "lost": 0, "junk": 0}
var fishing := FISHING_DEFAULTS.duplicate(true)


func _ready() -> void:
	_setup_input()
	load_game()


## Every action with its keyboard key and its pad inputs. A pad input is a JOY_BUTTON_*
## number, or [JOY_AXIS_*, direction] for a stick or trigger. The first pad input names the
## action in prompts. Actions without a "key" are pad-only (the right stick looks around).
const BINDINGS := {
	"move_forward": {"key": KEY_W, "pad": [[JOY_AXIS_LEFT_Y, -1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"move_back": {"key": KEY_S, "pad": [[JOY_AXIS_LEFT_Y, 1.0]]},   # stick only: LT does not walk backwards (the user's call, 30 Nov)
	"move_left": {"key": KEY_A, "pad": [[JOY_AXIS_LEFT_X, -1.0]]},
	# Ground vehicles and HOVER: gas and brake/reverse on the triggers only, so the left stick
	# just steers (the user's call, 30 Nov). Walking keeps move_forward / move_back.
	"drive_gas": {"key": KEY_W, "pad": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"drive_brake": {"key": KEY_S, "pad": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"move_right": {"key": KEY_D, "pad": [[JOY_AXIS_LEFT_X, 1.0]]},
	"look_up": {"pad": [[JOY_AXIS_RIGHT_Y, -1.0]]},
	"look_down": {"pad": [[JOY_AXIS_RIGHT_Y, 1.0]]},
	"look_left": {"pad": [[JOY_AXIS_RIGHT_X, -1.0]]},
	"look_right": {"pad": [[JOY_AXIS_RIGHT_X, 1.0]]},
	"sprint": {"key": KEY_SHIFT, "pad": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK]},
	"jump": {"key": KEY_SPACE, "pad": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER]},
	"interact": {"key": KEY_E, "pad": [JOY_BUTTON_X]},
	# On foot only; in the air D-pad down is flares (main.gd decides which).
	"smoke": {"key": KEY_G, "pad": [JOY_BUTTON_DPAD_DOWN]},
	"camera": {"key": KEY_C, "pad": [JOY_BUTTON_Y]},
	"free_look": {"key": KEY_ALT, "pad": [JOY_BUTTON_RIGHT_STICK]},   # held, on foot: the camera moves, he does not
	"phone": {"key": KEY_TAB, "pad": [JOY_BUTTON_DPAD_UP, JOY_BUTTON_BACK]},
	"ui_cancel": {"key": KEY_ESCAPE, "pad": [JOY_BUTTON_START]},
	# Anywhere in play. On a pad it is a held Back (main.gd times it; a short press is still the phone).
	"music_toggle": {"key": KEY_M, "pad": [], "pad_name": "Hold Back"},
	# Aircraft only. JET mode flies on these (flight.gd); HOVER keeps the driving actions above.
	"hover_down": {"key": KEY_SHIFT, "pad": [JOY_BUTTON_LEFT_SHOULDER]},   # HOVER mode
	# HOVER mode: lift off and climb. RB, paired with LB down, so the right thumb stays free for the gun (B),
	# missile (X) and look (user, 30 Nov 2026 evening: the unified vehicle layout; it was A).
	"hover_up": {"key": KEY_SPACE, "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	# HOVER mode, on the ground or in the air: A, the same button as a road car's handbrake (unified layout,
	# 30 Nov evening; it was RB). L3 kept for those who learned it.
	"hover_drift": {"key": KEY_CTRL, "location": KEY_LOCATION_LEFT, "pad": [JOY_BUTTON_A, JOY_BUTTON_LEFT_STICK]},   # Left Ctrl only
	# JET: the layout from before the twin-stick trial (the user asked for it back, 30 Nov): left stick pitch and
	# roll, RT faster, LT slower and airbrake, LB/RB yaw, right stick looks round. Weapons on B / X as in HOVER.
	"fly_pitch_down": {"key": KEY_W, "pad": [[JOY_AXIS_LEFT_Y, -1.0]]},
	"fly_pitch_up": {"key": KEY_S, "pad": [[JOY_AXIS_LEFT_Y, 1.0]]},
	# The paddles are the Steam Deck's back grips (SDL order: R4, L4, R5, L5), seen only with Steam Input off.
	"fly_roll_left": {"key": KEY_A, "pad": [[JOY_AXIS_LEFT_X, -1.0], JOY_BUTTON_PADDLE2]},
	"fly_roll_right": {"key": KEY_D, "pad": [[JOY_AXIS_LEFT_X, 1.0], JOY_BUTTON_PADDLE1]},
	"fly_yaw_left": {"key": KEY_Q, "pad": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_PADDLE4]},
	"fly_yaw_right": {"key": KEY_E, "pad": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_PADDLE3]},
	"fly_throttle": {"key": KEY_SHIFT, "pad": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"fly_brake": {"key": KEY_CTRL, "pad": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"fly_boost": {"key": KEY_SPACE, "pad": [JOY_BUTTON_A, JOY_BUTTON_LEFT_STICK]},
	"fly_mode": {"key": KEY_F, "pad": [JOY_BUTTON_RIGHT_STICK]},
	# Weapons (combat.gd), in either mode while airborne. "mouse" adds a mouse button.
	"fire_gun": {"key": KEY_J, "mouse": MOUSE_BUTTON_LEFT, "pad": [JOY_BUTTON_B]},
	"fire_missile": {"key": KEY_K, "mouse": MOUSE_BUTTON_RIGHT, "pad": [JOY_BUTTON_X]},
	"flares": {"key": KEY_X, "pad": [JOY_BUTTON_DPAD_DOWN]},
	"next_target": {"key": KEY_R, "pad": [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT], "pad_name": "D-pad L/R"},
	# Guns on foot (foot.gd). While a gun is out the triggers shoot and aim, so walking reads
	# the stick-only "walk_" actions instead of move_forward / move_back.
	"gun_draw": {"key": KEY_Q, "pad": [JOY_BUTTON_DPAD_LEFT]},   # D-pad down is the cigarette
	"gun_next": {"key": KEY_F, "pad": [JOY_BUTTON_DPAD_RIGHT], "pad_name": "D-pad right"},
	"gun_fire": {"key": KEY_J, "mouse": MOUSE_BUTTON_LEFT, "pad": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"gun_aim": {"key": KEY_K, "mouse": MOUSE_BUTTON_RIGHT, "pad": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"gun_reload": {"key": KEY_R, "pad": [JOY_BUTTON_B]},
	# On foot with no gun out (foot.gd `_melee`): a jab. B reloads while a gun is out, so the two never meet.
	"melee": {"key": KEY_V, "pad": [JOY_BUTTON_B]},
	"walk_forward": {"key": KEY_W, "pad": [[JOY_AXIS_LEFT_Y, -1.0]]},
	"walk_back": {"key": KEY_S, "pad": [[JOY_AXIS_LEFT_Y, 1.0]]},
	# Fishing (fishing.gd), only while the rod is out: one control casts (hold and let go), strikes and reels;
	# the use control does the same, and the left stick (move_left / move_right) leans against a run.
	"fish_reel": {"key": KEY_SPACE, "mouse": MOUSE_BUTTON_LEFT, "pad": [[JOY_AXIS_TRIGGER_RIGHT, 1.0], JOY_BUTTON_A]},
	"fish_quit": {"key": KEY_ESCAPE, "pad": [JOY_BUTTON_B]},
}
const STICK_DEADZONE := 0.25
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L-stick click",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
	JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_RIGHT: "D-pad right", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_RIGHT_STICK: "R-stick click",
	JOY_BUTTON_PADDLE1: "R4", JOY_BUTTON_PADDLE2: "L4", JOY_BUTTON_PADDLE3: "R5", JOY_BUTTON_PADDLE4: "L5",
}
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB"}
const AXIS_NAMES := {
	JOY_AXIS_LEFT_X: "L-stick", JOY_AXIS_LEFT_Y: "L-stick", JOY_AXIS_RIGHT_X: "R-stick", JOY_AXIS_RIGHT_Y: "R-stick",
	JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT",
}

## True when a Steam Deck's own controls are connected with Steam Input off (its back grips are then usable).
func deck_grips() -> bool:
	for id in Input.get_connected_joypads():
		if Input.get_joy_name(id).to_lower().contains("steam deck"):
			return true
	return false


## True while the last input came from a pad; prompts and help lines then name pad buttons.
var using_pad := false


func _setup_input() -> void:
	for action in BINDINGS:
		var binding: Dictionary = BINDINGS[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		elif action == "ui_cancel":
			InputMap.action_erase_events(action)   # the built-in pad B would free the mouse
		if binding.has("key"):
			var ev := InputEventKey.new()
			ev.physical_keycode = binding["key"]
			ev.location = binding.get("location", KEY_LOCATION_UNSPECIFIED)
			InputMap.action_add_event(action, ev)
		if binding.has("mouse"):
			var click := InputEventMouseButton.new()
			click.button_index = binding["mouse"]
			InputMap.action_add_event(action, click)
		for input in binding["pad"]:
			if input is Array:
				var motion := InputEventJoypadMotion.new()
				motion.axis = input[0]
				motion.axis_value = input[1]
				InputMap.action_add_event(action, motion)
				InputMap.action_set_deadzone(action, STICK_DEADZONE)
			else:
				var button := InputEventJoypadButton.new()
				button.button_index = input
				InputMap.action_add_event(action, button)


## What to call this action's control right now: "E" or "Space" at the keyboard, "X" or "A" on a pad.
func prompt_key(action: String) -> String:
	var binding: Dictionary = BINDINGS[action]
	if not using_pad:
		if not binding.has("key"):
			return "Mouse"   # the pad-only look actions: the mouse does that at the keyboard
		if binding.has("mouse"):
			return "%s/%s" % [MOUSE_NAMES[binding["mouse"]], OS.get_keycode_string(binding["key"])]
		return OS.get_keycode_string(binding["key"])
	if binding.has("pad_name"):
		return binding["pad_name"]
	var input = binding["pad"][0]
	return AXIS_NAMES[input[0]] if input is Array else BUTTON_NAMES[input]


## Names a control for the device in use, like `prompt_key`, from either an action name or a
## Dictionary {"key": action or KEY_*, "pad": action or JOY_BUTTON_*}, for menus whose keys are
## not actions (the phone chooses with E at the keyboard but A on a pad).
func prompt_for(spec) -> String:
	if spec is String:
		return prompt_key(spec)
	var side = spec["pad"] if using_pad else spec["key"]
	if side is String:
		return prompt_key(side)
	if using_pad:
		return BUTTON_NAMES.get(side, "?")
	return OS.get_keycode_string(side)


func _process(delta: float) -> void:
	if paused:
		return
	var mins := delta * MINUTES_PER_SECOND
	minutes += mins
	if not cheats["needs"]:
		hunger = maxf(0.0, hunger - mins * HUNGER_DRAIN * comfort_hunger)
		energy = maxf(0.0, energy - mins * ENERGY_DRAIN)
	if has_parcel and parcel_clock > 0.0:
		parcel_clock = maxf(0.0, parcel_clock - delta)
		if parcel_clock == 0.0:
			message.emit("Express window missed. Standard fee only.")
	if health < 100.0:
		health = minf(100.0, health + mins * HEAL_RATE)
	if not heat_seen:
		for side in heat:
			if float(heat[side]) > 0.0:
				heat[side] = maxf(0.0, float(heat[side]) - mins * HEAT_COOL * (HIDE_MULT if heat_hiding else 1.0))
	if energy <= 15.0 and not _warned_tired:
		_warned_tired = true
		message.emit("You're fading. Find a bed.")
	if energy <= 0.0:
		_exhausted += mins
		if _exhausted >= EXHAUST_GRACE:
			message.emit("You pass out where you stand.")
			sleep(true)
	else:
		_exhausted = 0.0


func clock_text() -> String:
	var m := int(minutes)
	return "%02d:%02d" % [(m / 60) % 24, m % 60]


func speed_factor() -> float:
	return 0.6 if hunger <= 0.0 or energy <= 0.0 else 1.0


func rank() -> int:
	var r := 0
	for i in RANKS.size():
		if deliveries >= int(RANKS[i][0]):
			r = i
	return r


func rank_title() -> String:
	return RANKS[rank()][1]


## Deliveries still needed for the next rank, or 0 at the top.
func to_next_rank() -> int:
	var r := rank()
	return 0 if r >= RANKS.size() - 1 else int(RANKS[r + 1][0]) - deliveries


func pay_scale() -> float:
	return 1.0 + 0.15 * rank() + comfort_pay


func note_poker(won: bool) -> void:
	if won:
		poker_wins += 1


func note_drop(drop_name: String) -> void:
	drops[drop_name] = int(drops.get(drop_name, 0)) + 1


func owns_home() -> bool:
	return lease_paid >= LEASE_TOTAL


## `express` is how many seconds the bonus stays on offer.
func take_parcel(pay: int, bonus := 0, express := 0.0, flavour := "mail", drop := "") -> void:
	has_parcel = true
	parcel_drop = drop
	parcel_flavour = flavour
	run_style = 0.0
	parcel_pay = pay
	parcel_bonus = bonus
	parcel_clock = express
	save_game()


func deliver_parcel() -> void:
	var before := rank()
	var style := Contracts.style_pay(run_style, parcel_pay)
	var total := parcel_pay + (parcel_bonus if parcel_clock > 0.0 else 0) + style
	credits += total
	deliveries += 1
	has_parcel = false
	if parcel_clock > 0.0 and parcel_bonus > 0:
		message.emit("Delivered on the express clock. +%d cr" % total)
	else:
		message.emit("Delivered. +%d cr" % total)
	if style > 0:
		message.emit("Style on the run. +%d cr" % style)
	var f: Dictionary = Contracts.FLAVOURS.get(parcel_flavour, Contracts.FLAVOURS["mail"])
	if int(f["rep"]) != 0:
		add_rep(str(f["side"]), int(f["rep"]))
	if parcel_flavour == "evidence":
		add_heat("street", 1.0)   # the Street notices who carries evidence for the Law
	if rank() > before:
		message.emit("Rank up: %s. Fees +15%%." % rank_title())
	parcel_pay = 0
	parcel_bonus = 0
	parcel_clock = 0.0
	parcel_flavour = "mail"
	run_style = 0.0
	save_game()


## Drift points scored by the player's vehicle; they count toward the run score while a parcel is carried.
func note_style(points: float) -> void:
	if has_parcel:
		run_style += points


## Reputation with a side (Cast.REPS), -100..100. Gaining with one side costs its rival a third as much
## (Cast.RIVAL). The BANK app's STANDING shows it in words.
func add_rep(side: String, amount: int) -> void:
	var rep: Dictionary = social.get("rep", {})
	if not rep.has(side):
		return
	var before := Cast.rep_word(int(rep[side]))
	rep[side] = clampi(int(rep[side]) + amount, -100, 100)
	var rival: String = Cast.RIVAL.get(side, "")
	if rival != "" and amount > 0:
		rep[rival] = clampi(int(rep[rival]) - maxi(1, amount / 3), -100, 100)
	var after := Cast.rep_word(int(rep[side]))
	if after != before:
		message.emit("%s now see you as %s." % [{"law": "The Law", "street": "The Street", "spire": "The Spire", "racing": "The run"}.get(side, side), after.to_upper()])


func eat_at_home() -> void:
	if credits < HOME_FOOD_COST:
		message.emit("Not enough credits.")
		return
	credits -= HOME_FOOD_COST
	hunger = minf(100.0, hunger + 35.0)
	message.emit("Leftovers from the fridge. -%d cr" % HOME_FOOD_COST)


## Pays one instalment toward owning the penthouse.
func pay_lease() -> void:
	if owns_home():
		message.emit("The penthouse is already yours.")
		return
	var step := mini(LEASE_STEP, LEASE_TOTAL - lease_paid)
	if credits < step:
		message.emit("An instalment is %d cr." % step)
		return
	credits -= step
	lease_paid += step
	if owns_home():
		message.emit("Lease bought out. The penthouse is yours. No more rent.")
	else:
		message.emit("Instalment paid. %d of %d cr." % [lease_paid, LEASE_TOTAL])
	save_game()


func buy_food() -> void:
	if credits < FOOD_COST:
		message.emit("Not enough credits.")
		return
	credits -= FOOD_COST
	hunger = minf(100.0, hunger + 45.0)
	message.emit("Hot noodles. -%d cr" % FOOD_COST)


func buy_cigs() -> void:
	if credits < CIG_PACK_COST:
		message.emit("Not enough credits.")
		return
	credits -= CIG_PACK_COST
	cigs += CIG_PACK
	message.emit("A pack of %d. -%d cr" % [CIG_PACK, CIG_PACK_COST])
	save_game()


## Takes one cigarette from the pack; false (and a message) when there are none.
func take_cig() -> bool:
	if cigs <= 0:
		message.emit("No cigarettes. Machines stand by the noodle counters.")
		return false
	cigs -= 1
	return true


func sleep(passed_out := false) -> void:
	day += 1
	minutes = WAKE_MINUTE + (180.0 if passed_out else 0.0)
	energy = 60.0 if passed_out else 100.0
	_exhausted = 0.0
	_warned_tired = false
	hunger = maxf(0.0, hunger - 20.0)
	has_parcel = false
	parcel_pay = 0

	parcel_bonus = 0
	parcel_clock = 0.0
	sortie = -1
	sortie_pay = 0
	pest = -1
	pest_pay = 0
	pest_down = 0

	if heat_level("law") >= RAID_AT or heat_level("street") >= RAID_AT:
		var who := "The Law" if heat_level("law") >= heat_level("street") else "A Street crew"
		var taken := int(float(credits) * 0.5)
		credits -= taken
		message.emit("%s kicked the door in overnight. They took %d cr." % [who, taken])
	for side in heat:
		heat[side] = float(heat[side]) * 0.5
	var due := -1
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var housing := tree.root.find_child("Housing", true, false)
		if housing != null and housing.has_method("lodging_due"):
			due = int(housing.lodging_due(passed_out))
	var service := due >= 0
	if due < 0:
		due = 0 if owns_home() or base == "squat" else RENT
	var note := ""
	if due <= 0:
		if base == "squat" and not service:
			note = "Nell's lean-to. No rent."
		else:
			note = "No rent due. The place is yours." if owns_home() and not service else "No charge for the night."
	elif credits + bank >= due:
		pay_bill(due)
		note = ("Service charge. -%d cr" if service else "Rent paid. -%d cr") % due
	else:
		debt += pay_bill(due)
		note = "Short for the night. Debt is now %d cr" % debt
	if debt > 0 and credits + bank > 0:
		debt = pay_bill(debt)

	if debt >= EVICT_DEBT:
		reset_game()
		save_game()
		message.emit("Evicted. The city spits you back out at day 1.")
		evicted.emit()
		return
	message.emit("Day %d. %s" % [day, note])
	slept.emit(passed_out)
	save_game()


func reset_game() -> void:
	begun = true
	credits = 60
	cigs = 0
	bank = 0
	base = "squat"
	heat = {"law": 0.0, "street": 0.0}
	health = 100.0
	reprints = 0
	debt = 0
	day = 1
	minutes = WAKE_MINUTE
	hunger = 100.0
	energy = 100.0
	deliveries = 0
	best_drift = 0
	best_hover_drift = 0
	poker_wins = 0
	drops = {}
	comfort_hunger = 1.0
	comfort_pay = 0.0
	lease_paid = 0
	has_parcel = false
	parcel_pay = 0
	parcel_bonus = 0
	parcel_clock = 0.0
	parcel_drop = ""
	parcel_flavour = "mail"
	run_style = 0.0
	sortie = -1
	sortie_pay = 0
	sorties_won = 0
	kills = 0
	guns = {"owned": [], "held": ""}
	pest = -1
	pest_pay = 0
	pest_down = 0
	pests_won = 0
	strays_down = 0
	housing = {"owned": [], "home": "", "layouts": {}}
	garages = {}
	hulls = {}
	social = Cast.fresh()
	social["story"]["act1"] = "nets"   # NEW GAME starts Act 1, THE CATCH (act1.gd); old saves never get this key
	fishing = FISHING_DEFAULTS.duplicate(true)
	gift_items = {}


# --- air combat -----------------------------------------------------------------------

func take_sortie(index: int, pay: int) -> void:
	sortie = index
	sortie_pay = pay
	save_game()


func win_sortie() -> void:
	credits += sortie_pay
	sorties_won += 1
	message.emit("All targets down. Contract paid. +%d cr" % sortie_pay)
	sortie = -1
	sortie_pay = 0
	save_game()


func fail_sortie(reason: String) -> void:
	sortie = -1
	sortie_pay = 0
	message.emit("Contract failed: %s" % reason)
	save_game()


# --- guns on foot and pest control ------------------------------------------------------

func owns_gun(id: String) -> bool:
	return (guns["owned"] as Array).has(id)


## Buys a gun (or takes a free one) and puts it in hand. False if it is owned or too dear.
func buy_gun(id: String, price: int) -> bool:
	if owns_gun(id) or credits < price:
		return false
	credits -= price
	(guns["owned"] as Array).append(id)
	guns["held"] = id
	save_game()
	return true


## Chooses the gun to carry ("" for none). False if it is not owned.
func hold_gun(id: String) -> bool:
	if id != "" and not owns_gun(id):
		return false
	guns["held"] = id
	save_game()
	return true


func take_pest(index: int, pay: int) -> void:
	pest = index
	pest_pay = pay
	pest_down = 0
	save_game()


func win_pest() -> void:
	credits += pest_pay
	pests_won += 1
	message.emit("Site clear. Contract paid. +%d cr" % pest_pay)
	pest = -1
	pest_pay = 0
	pest_down = 0
	save_game()


## Takes a fee from the credits; what they cannot cover goes on the debt, but never so far
## that a repair bill alone gets the player evicted.
func charge(fee: int) -> void:
	var paid := mini(fee, credits)
	credits -= paid
	debt = maxi(debt, mini(debt + fee - paid, EVICT_DEBT - 1))


# --- the body and the reprint ---------------------------------------------------------------

## Damage to the body on foot. At 0: reprint.
func hurt(amount: float, cause: String) -> void:
	if amount <= 0.0 or cheats.get("body", false):
		return
	health -= amount
	if health <= 0.0:
		reprint(cause)


func reprint(cause: String) -> void:
	var lost := credits
	credits = 0
	if has_parcel:
		has_parcel = false
		parcel_pay = 0
		parcel_bonus = 0
		parcel_clock = 0.0
	if sortie >= 0:
		sortie = -1
		sortie_pay = 0
	if pest >= 0:
		pest = -1
		pest_pay = 0
		pest_down = 0
	var short := pay_bill(REPRINT_FEE)
	debt = maxi(debt, mini(debt + short, EVICT_DEBT - 1))
	health = 100.0
	energy = maxf(energy, 40.0)
	reprints += 1
	minutes += 120.0   # printing a body takes a couple of hours
	reprinted.emit(cause, lost)
	var why: String = {"fall": "The fall killed you.", "drown": "You drowned."}.get(cause, "You died.")
	message.emit("%s Reprinted at Ferro's clinic. Lost %d cr on you. New body -%d cr" % [why, lost, REPRINT_FEE])
	save_game()


# --- heat -----------------------------------------------------------------------------------

func heat_level(side: String) -> int:
	return int(floor(float(heat.get(side, 0.0))))


func add_heat(side: String, amount: float) -> void:
	if not heat.has(side):
		return
	var before := heat_level(side)
	heat[side] = clampf(float(heat[side]) + amount, 0.0, 5.0)
	var after := heat_level(side)
	if after > before:
		message.emit("%s heat %d." % ["Law" if side == "law" else "Street", after])


## The phone's BANK: pays off a side's heat (Law: fines; Street: tribute). Returns the cost, or -1 if it could not.
func pay_heat(side: String) -> int:
	var lvl := int(ceil(float(heat.get(side, 0.0))))
	if lvl <= 0:
		return 0
	var cost := lvl * FINE_PER_LEVEL
	if credits + bank < cost:
		return -1
	pay_bill(cost)
	heat[side] = 0.0
	save_game()
	return cost


# --- where you live ----------------------------------------------------------------------------

func has_penthouse() -> bool:
	return base != "squat"


## Signs the Harbour Tower lease (deposit from wallet then bank). True if it is now yours to live in.
func sign_lease() -> bool:
	if has_penthouse():
		return true
	if credits + bank < LEASE_DEPOSIT:
		message.emit("The lease needs a %d cr deposit. You have %d." % [LEASE_DEPOSIT, credits + bank])
		return false
	pay_bill(LEASE_DEPOSIT)
	base = "penthouse"
	message.emit("Lease signed. Harbour Tower penthouse. Rent %d cr a night. -%d cr" % [RENT, LEASE_DEPOSIT])
	save_game()
	return true


# --- the bank -----------------------------------------------------------------------------

## The phone's fee for moving `amount` between wallet and bank.
func bank_fee(amount: int) -> int:
	return 0 if amount <= 0 else maxi(1, int(round(float(amount) * BANK_FEE)))


## Puts up to `amount` of the wallet in the bank (the fee comes off what arrives). Returns what was banked.
func deposit(amount: int) -> int:
	amount = mini(amount, credits)
	if amount <= 1:
		return 0
	var fee := bank_fee(amount)
	credits -= amount
	bank += amount - fee
	save_game()
	return amount - fee


## Takes up to `amount` out of the bank into the wallet, fee on top (it comes out of the bank). Returns what was drawn.
func withdraw(amount: int) -> int:
	var fee := bank_fee(amount)
	if amount + fee > bank:
		amount = int(floor(float(bank) / (1.0 + BANK_FEE)))
		fee = bank_fee(amount)
		while amount > 0 and amount + fee > bank:
			amount -= 1
			fee = bank_fee(amount)
	if amount <= 0:
		return 0
	bank -= amount + fee
	credits += amount
	save_game()
	return amount


## Pays a bill from the wallet first, then the bank. Returns what could not be covered.
func pay_bill(due: int) -> int:
	var from_wallet := mini(due, credits)
	credits -= from_wallet
	due -= from_wallet
	var from_bank := mini(due, bank)
	bank -= from_bank
	return due - from_bank


## The music on/off switch, from the key, the held pad button or a settings screen.
func toggle_music() -> void:
	music_on = not music_on
	message.emit("Music on." if music_on else "Music off.")
	save_game()


## Test hooks that force state (LOWLIGHT_ACT1) set this: the session plays from memory and never writes the save.
var no_save := false
## False until a game has been started (NEW GAME): the title screen then has nothing to CONTINUE. Settings changed
## there write a save too, so the file existing is not enough. Saves from before this key count as started.
var begun := false
const SAVE_TMP := SAVE_PATH + ".tmp"   # written in full first, then renamed over the save
const SAVE_BAK := SAVE_PATH + ".bak"   # the save before this one: read if the save itself is damaged


func save_game() -> void:
	if no_save:
		return
	var data := {
		"begun": begun,
		"parcel": {"pay": parcel_pay, "bonus": parcel_bonus, "clock": parcel_clock, "flavour": parcel_flavour,
			"style": run_style, "drop": parcel_drop} if has_parcel else {},
		"credits": credits, "bank": bank, "base": base, "heat": heat, "health": health, "reprints": reprints, "debt": debt, "day": day, "minutes": minutes,
		"hunger": hunger, "energy": energy, "deliveries": deliveries, "lease_paid": lease_paid,
		"sortie": sortie, "sortie_pay": sortie_pay, "sorties_won": sorties_won, "kills": kills,
		"invert_y": invert_y, "flight_assist": flight_assist, "rumble_on": rumble_on, "shake_on": shake_on,
		"best_drift": best_drift, "best_hover_drift": best_hover_drift, "poker_wins": poker_wins, "drops": drops,
		"housing": housing, "audio": audio, "music_on": music_on, "lighting_high": lighting_high, "fullscreen": fullscreen, "cheats": cheats, "hero_look": hero_look, "cigs": cigs,
		"guns": guns, "pest": pest, "pest_pay": pest_pay, "pest_down": pest_down, "hulls": hulls, "pests_won": pests_won, "strays_down": strays_down,
		"tips": tips, "tips_on": tips_on, "social": social, "fishing": fishing, "garages": garages, "gift_items": gift_items,
	}
	# Never write over the only copy: a crash or a full disk half way would lose the game. The new save is written
	# beside the old one, the old one is kept as SAVE_BAK, and only then does the new one take its place.
	var f := FileAccess.open(SAVE_TMP, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	var written := f.get_error() == OK
	f.close()
	if not written:
		return
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_BAK)
	DirAccess.rename_absolute(SAVE_TMP, SAVE_PATH)


## A save file's contents, or {} if it is missing or damaged.
func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


func load_game() -> void:
	var data := _read_save(SAVE_PATH)
	if data.is_empty():
		if FileAccess.file_exists(SAVE_PATH):   # damaged: set it aside (never copied over the good one) and go back one
			DirAccess.rename_absolute(SAVE_PATH, SAVE_PATH + ".bad")
			data = _read_save(SAVE_BAK)
		else:   # none, unless the game died between the last two steps of a save
			data = _read_save(SAVE_TMP)
	if data.is_empty():
		return
	begun = bool(data.get("begun", true))
	var job = data.get("parcel", {})
	has_parcel = typeof(job) == TYPE_DICTIONARY and str(job.get("drop", "")) != ""
	if has_parcel:
		parcel_pay = int(job.get("pay", 0))
		parcel_bonus = int(job.get("bonus", 0))
		parcel_clock = maxf(0.0, float(job.get("clock", 0.0)))
		parcel_flavour = str(job.get("flavour", "mail"))
		run_style = maxf(0.0, float(job.get("style", 0.0)))
		parcel_drop = str(job["drop"])
	credits = int(data.get("credits", credits))
	bank = maxi(0, int(data.get("bank", 0)))
	health = clampf(float(data.get("health", 100.0)), 1.0, 100.0)
	base = str(data.get("base", "penthouse"))
	var hs = data.get("heat", {})
	if typeof(hs) == TYPE_DICTIONARY:
		for side in heat:
			heat[side] = clampf(float(hs.get(side, 0.0)), 0.0, 5.0)
	reprints = int(data.get("reprints", 0))   # saves from before the bank have none
	debt = int(data.get("debt", debt))
	day = int(data.get("day", day))
	minutes = float(data.get("minutes", minutes))
	hunger = float(data.get("hunger", hunger))
	energy = float(data.get("energy", energy))
	deliveries = int(data.get("deliveries", deliveries))
	lease_paid = int(data.get("lease_paid", lease_paid))
	sortie = int(data.get("sortie", sortie))
	sortie_pay = int(data.get("sortie_pay", sortie_pay))
	sorties_won = int(data.get("sorties_won", sorties_won))
	kills = int(data.get("kills", kills))
	invert_y = bool(data.get("invert_y", invert_y))
	flight_assist = bool(data.get("flight_assist", flight_assist))
	rumble_on = bool(data.get("rumble_on", rumble_on))
	shake_on = bool(data.get("shake_on", shake_on))
	best_drift = int(data.get("best_drift", best_drift))
	best_hover_drift = int(data.get("best_hover_drift", best_hover_drift))
	poker_wins = int(data.get("poker_wins", poker_wins))
	cigs = maxi(0, int(data.get("cigs", cigs)))
	gift_items = {}
	var raw_gifts = data.get("gift_items", {})
	if typeof(raw_gifts) == TYPE_DICTIONARY:
		for g in raw_gifts:
			if int(raw_gifts[g]) > 0:
				gift_items[str(g)] = int(raw_gifts[g])
	var raw_drops = data.get("drops", {})
	drops = raw_drops if typeof(raw_drops) == TYPE_DICTIONARY else {}
	var levels = data.get("audio", {})
	if typeof(levels) == TYPE_DICTIONARY:
		for k in AUDIO_DEFAULTS:
			audio[k] = clampf(float(levels.get(k, AUDIO_DEFAULTS[k])), 0.0, 1.0)
	music_on = bool(data.get("music_on", true))
	lighting_high = bool(data.get("lighting_high", true))
	fullscreen = bool(data.get("fullscreen", true))
	hero_look = clampi(int(data.get("hero_look", 0)), 0, 9)
	var switches = data.get("cheats", {})
	if typeof(switches) == TYPE_DICTIONARY:
		for k in CHEAT_DEFAULTS:
			cheats[k] = bool(switches.get(k, false))
	var arms = data.get("guns", {})
	if typeof(arms) == TYPE_DICTIONARY:
		var owned: Array = []
		var had = arms.get("owned", [])
		if typeof(had) == TYPE_ARRAY:
			for id in had:
				owned.append(str(id))
		var held := str(arms.get("held", ""))
		guns = {"owned": owned, "held": held if owned.has(held) else ""}
	pest = int(data.get("pest", pest))
	pest_pay = int(data.get("pest_pay", pest_pay))
	pest_down = int(data.get("pest_down", 0))
	hulls = data.get("hulls", {}) if data.get("hulls", {}) is Dictionary else {}
	pests_won = int(data.get("pests_won", pests_won))
	strays_down = int(data.get("strays_down", strays_down))
	var learned = data.get("tips", {})
	tips = learned if typeof(learned) == TYPE_DICTIONARY else {}
	tips_on = bool(data.get("tips_on", true))
	social = Cast.repair(data.get("social"))   # a save from before the cast gets a fresh one
	var fish = data.get("fishing", {})
	fishing = FISHING_DEFAULTS.duplicate(true)
	if typeof(fish) == TYPE_DICTIONARY:
		for k in FISHING_DEFAULTS:
			if not fish.has(k):
				continue
			if FISHING_DEFAULTS[k] is int:
				fishing[k] = int(fish[k])
			elif typeof(fish[k]) == typeof(FISHING_DEFAULTS[k]):
				fishing[k] = fish[k]
	var parked = data.get("garages", {})
	garages = parked if typeof(parked) == TYPE_DICTIONARY else {}
	var saved = data.get("housing", {})
	if typeof(saved) == TYPE_DICTIONARY:
		housing = saved
