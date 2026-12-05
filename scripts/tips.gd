extends Control
## Tutorial tips: a card that slides in from the left the first time the player is in a
## position to use something (standing at a terminal, sitting in a car, airborne in an
## aircraft), says what it is for and shows the controls for the device in use. On a pad a
## small controller map lights the buttons it teaches. A tip is learned when the player uses
## one of its `done` controls while it is up, or has had it on screen for READ_TIME; learned
## tips are saved in `Game.tips` and never pop up again, but the phone's TIPS app lists them
## and can bring any back (`replay`).
##
## Where a tip comes from:
## - an interactable's `tip` meta (beside `prompt` and `action`): the player's focus offers it.
##   Every interactable gets one; `LOWLIGHT_TIPS_TEST=1` lists any that are missing.
## - a situation (on foot, driving, airborne, JET mode, a parcel, hunger, the phone), read in
##   `_wanted` below.
## To add a tip: an entry in TIPS (and, for a situation, a line in `_wanted`). Controls in it are
## named only through `Game.prompt_for`, so the card follows the keyboard or the pad.
##
## Look: the phone and computer's palette and fonts; chamfered card, amber accent while new,
## green once learned, cyan when replayed. Bottom-left on foot (clear of the prompt and the
## phone), bottom-right in a vehicle (clear of the flight HUD; left while the phone is up there). Drawn in window units at 960
## high, scaled like the phone.

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")

const PANEL := Color("0b1020")
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const CYAN := Color("4fd6e8")
const CYAN2 := Color("27a3b4")
const CYAN_BG := Color("0e2f38")
const AMBER := Color("f2b441")
const MAGENTA := Color("ff3d9a")
const GREEN := Color("4dffb0")
const INK := Color("04050b")

const READ_TIME := 9.0      # seconds on screen that count as having read it
const LINGER := 0.6         # a tip stays this long after the player steps away from its thing
const DONE_HOLD := 1.2      # the learned tick shows this long before the card goes
const REPLAY_TIME := 8.0    # a tip brought back from the TIPS app stays up this long
const GAP := 2.5            # quiet seconds between one card going and the next arriving
const IN_TIME := 0.3        # slide in
const OUT_TIME := 0.22      # slide out
const TYPE_RATE := 70.0     # title characters a second as it types on
const CARD_W := 470.0
const MAP_W := 124.0        # the controller map, on a pad
const AT := Vector2(28, 214)   # card's left edge and its bottom's distance above the window's bottom
const AT_VEHICLE := 128.0      # bottom's distance in a vehicle: below the flight HUD's speed and height boxes

## Each tip: id, tag (what it is about), title, body (no control names in it), rows of
## [[control specs], label] and `done` (actions that count as having learned it). Optional:
## `after` (a tip that must be learned first) and `delay` (seconds the situation must hold first).
## A control spec is an action name or {"key": action or KEY_*, "pad": action or JOY_BUTTON_*}.
## The order here is the TIPS app's order, and the priority when two could show at once is
## the order `_wanted` lists them in.
const TIPS := [
	{"id": "move", "tag": "ON FOOT", "title": "Getting around",
		"body": "Walk the ward. Things you can use show a prompt under the crosshair.",
		"rows": [[["move_forward", "move_left", "move_back", "move_right"], "move"],
			[["look_left", "look_right", "look_up", "look_down"], "look"]],
		"done": ["move_forward", "move_back", "move_left", "move_right"], "delay": 1.5},
	{"id": "run_jump", "tag": "ON FOOT", "title": "Run, jump, change view",
		"body": "Running costs nothing but time. Switch between over the shoulder and first person.",
		"rows": [[["sprint"], "run"], [["jump"], "jump"], [["camera"], "view"]],
		"done": ["sprint", "jump", "camera"], "after": "move", "delay": 3.0},
	{"id": "free_look", "tag": "ON FOOT", "title": "Free look",
		"body": "Hold to look around without turning. He keeps walking the way he was going.",
		"rows": [[["free_look"], "hold: free look"], [["look_left", "look_right", "look_up", "look_down"], "look"]],
		"done": ["free_look"], "after": "run_jump", "delay": 8.0},
	{"id": "phone", "tag": "PHONE", "title": "Your phone",
		"body": "Summon any vehicle to the nearest street, set a waypoint on the map, browse homes.",
		"rows": [[["phone"], "pull up the phone"]],
		"done": ["phone"], "after": "run_jump", "delay": 20.0},
	{"id": "phone_ride", "tag": "PHONE", "title": "Phone at the wheel",
		"body": "The phone works from the seat. Time stops while it is up, even mid-air. Get out to summon another ride.",
		"rows": [[["phone"], "pull up the phone"]],
		"done": ["phone"], "delay": 30.0},
	{"id": "phone_nav", "tag": "PHONE", "title": "Using the phone",
		"body": "Time stops while it is up. Pick an app, then back out to put it away.",
		"rows": [[[{"key": "move_forward", "pad": JOY_BUTTON_DPAD_UP}, {"key": "move_back", "pad": JOY_BUTTON_DPAD_DOWN}], "select"],
			[[{"key": "interact", "pad": JOY_BUTTON_A}], "open"],
			[[{"key": KEY_ESCAPE, "pad": JOY_BUTTON_B}], "back"]],
		"done": ["interact", "jump"]},
	{"id": "terminal", "tag": "COURIER", "title": "Courier work",
		"body": "Terminals hand out parcels. Carry one to its drop; faster pays more.",
		"rows": [[["interact"], "take a parcel"]], "done": ["interact"]},
	{"id": "parcel", "tag": "COURIER", "title": "On the clock",
		"body": "Follow the beam to the drop. Beat the express clock for half again the fee.",
		"rows": [[["phone"], "map and waypoint"]], "done": []},
	{"id": "drop", "tag": "COURIER", "title": "Drop point",
		"body": "Hand a parcel over here to get paid. Deliveries raise your rank and your fees.",
		"rows": [[["interact"], "deliver"]], "done": ["interact"]},
	{"id": "food", "tag": "NEEDS", "title": "Eating",
		"body": "FOOD runs down through the day. At zero you slow to a crawl. Home food is cheaper.",
		"rows": [[["interact"], "eat"]], "done": ["interact"]},
	{"id": "hungry", "tag": "NEEDS", "title": "Running on empty",
		"body": "FOOD is low. Noodle counters in the markets and your fridge at home both feed you.",
		"rows": [[["phone"], "map to the nearest market"]], "done": []},
	{"id": "bed", "tag": "NEEDS", "title": "Sleep",
		"body": "Sleeping ends the day and charges the night's rent. Past 02:00 you pass out where you stand.",
		"rows": [[["interact"], "sleep"]], "done": ["interact"]},
	{"id": "cigs", "tag": "NEEDS", "title": "Cigarettes",
		"body": "Machines in the ward, the tower lobby and the markets sell packs. Smoke one on foot.",
		"rows": [[["interact"], "buy a pack"], [["smoke"], "light up / put out"]], "done": ["interact", "smoke"]},
	{"id": "gun2", "tag": "ARMS", "title": "Carrying a gun",
		"body": "Guns come from the phone's ARMS app. Draw one outdoors. They hurt people as well as machines.",
		"rows": [[["gun_draw"], "draw / holster"], [["gun_next"], "next gun"]],
		"done": ["gun_draw", "gun_next"], "delay": 2.0},
	{"id": "shoot2", "tag": "ARMS", "title": "Shooting",
		"body": "Aim over the shoulder: tighter spread, and on a pad it locks onto the nearest target. Hip fire sprays.",
		"rows": [[["gun_aim"], "aim / lock on"], [["gun_fire"], "fire"], [["gun_reload"], "reload"]],
		"done": ["gun_fire", "gun_aim", "gun_reload"], "after": "gun2"},
	{"id": "firefight", "tag": "COMBAT", "title": "Under fire",
		"body": "Red marks are armed. Break line of sight to heal; head shots drop them fastest. Killing raises heat.",
		"rows": [[["gun_draw"], "draw a gun"], [["gun_aim"], "aim"], [["gun_fire"], "fire"]],
		"done": ["gun_aim", "gun_fire"], "delay": 0.5},
	{"id": "melee", "tag": "ON FOOT", "title": "Fists",
		"body": "No gun out, you can still throw a punch. Hitting people is a crime: the Law notices.",
		"rows": [[["melee"], "punch"]], "done": ["melee"], "after": "move", "delay": 4.0},
	{"id": "pest", "tag": "JOBS", "title": "Pest control",
		"body": "Feral drones nest at the site on your phone's MAP. Clear them all on foot before the night is out.",
		"rows": [[["phone"], "phone: MAP"], [["gun_draw"], "draw a gun"], [["gun_fire"], "fire"]],
		"done": ["gun_fire"], "delay": 1.0},
	{"id": "computer", "tag": "HOME", "title": "The home deck",
		"body": "Your lease and stats, contracts to choose from, poker for credits, homes for sale.",
		"rows": [[["interact"], "sit down"]], "done": ["interact"]},
	{"id": "transit", "tag": "TRANSIT", "title": "Lifts and tubes",
		"body": "Lifts, tubes and doors carry you between floors and districts in a step.",
		"rows": [[["interact"], "ride"]], "done": ["interact"]},
	{"id": "vehicle", "tag": "VEHICLES", "title": "Free to drive",
		"body": "Every vehicle on the island is yours to take. The phone's garage brings one to you.",
		"rows": [[["interact"], "get in"], [["phone"], "garage"]], "done": ["interact"]},
	{"id": "drive", "tag": "DRIVING", "title": "Behind the wheel",
		"body": "Cars keep their momentum. Hills slow them; open ground slows them more.",
		"rows": [[["move_left", "move_right"], "steer"], [["drive_gas"], "gas"], [["drive_brake"], "brake"],
			[["camera"], "view"], [["interact"], "get out"]],
		"done": ["drive_gas"], "delay": 0.5},
	{"id": "patrol", "tag": "HEAT", "title": "Corp patrol",
		"body": "Driverless units are after you. Lose them and the heat cools. Stop beside one and you're fined.",
		"rows": [[["drive_gas"], "outrun them"], [["jump"], "handbrake turn"]],
		"done": ["jump"], "delay": 1.0},
	{"id": "car_hover", "tag": "DRIVING", "title": "Hover",
		"body": "Every car can fly: the wheels fold flat and it lifts off. Press again to set it down.",
		"rows": [[["fly_mode"], "hover / land"]], "done": ["fly_mode"], "after": "drive", "delay": 4.0},
	{"id": "car_hover_land", "tag": "HOVER", "title": "Setting down",
		"body": "Set it down anywhere flat: the wheels come back and it drives on. Land and stop to get out.",
		"rows": [[["fly_mode"], "land"], [["hover_down"], "down"]], "done": ["fly_mode"], "after": "hover2", "delay": 6.0},
	{"id": "boat_board", "tag": "BOATS", "title": "The marina",
		"body": "Every boat here is yours to take out. Bring it back alongside a pontoon to step off.",
		"rows": [[["interact"], "take the helm"]], "done": ["interact"]},
	{"id": "boat", "tag": "BOATS", "title": "At the helm",
		"body": "Boats carry their way and turn on the throttle. Waves lift and roll the hull.",
		"rows": [[["move_left", "move_right"], "steer"], [["drive_gas"], "throttle"], [["drive_brake"], "reverse"],
			[["interact"], "step off (alongside)"]],
		"done": ["drive_gas"], "delay": 0.5},
	{"id": "boat_view", "tag": "BOATS", "title": "Helm view",
		"body": "Look out from the wheelhouse or cockpit. Press it again for the view behind the boat.",
		"rows": [[["camera"], "helm view"], [["look_left", "look_right", "look_up", "look_down"], "look round"]],
		"done": ["camera"], "after": "boat", "delay": 8.0},
	{"id": "boat_slide", "tag": "BOATS", "title": "Power slide",
		"body": "Hold it into a turn and the stern lets go. Long slides score.",
		"rows": [[["jump"], "power slide"], [["move_left", "move_right"], "hold the line"]],
		"done": ["jump"], "after": "boat"},
	{"id": "drift", "tag": "DRIVING", "title": "Drifting",
		"body": "Throw the car into a bend on the handbrake and hold the slide. Long slides score.",
		"rows": [[["jump"], "handbrake"], [["move_left", "move_right"], "catch the slide"]],
		"done": ["jump"], "after": "drive"},
	{"id": "drive_look", "tag": "DRIVING", "title": "Look round",
		"body": "Swing the view round while you drive or hover. Let go and it springs back behind you.",
		"rows": [[["look_left", "look_right", "look_up", "look_down"], "look round"]],
		"done": ["look_left", "look_right", "look_up", "look_down"], "after": "drive", "delay": 6.0},
	{"id": "aircraft", "tag": "AIRCRAFT", "title": "Aircraft",
		"body": "The flyers lift off anywhere and set down on any roof, pad or the sea.",
		"rows": [[["interact"], "board"]], "done": ["interact"]},
	{"id": "hover2", "tag": "HOVER", "title": "Lifting off",
		"body": "Hover flight: climb, thrust and turn like a car in the air. Land and stop to get out.",
		"rows": [[["hover_up"], "up"], [["hover_down"], "down"], [["drive_gas", "drive_brake"], "thrust"],
			[["move_left", "move_right"], "turn"], [["camera"], "cockpit"]],
		"done": ["hover_up"], "delay": 0.5},
	{"id": "hover_drift3", "tag": "HOVER", "title": "Hover drift",
		"body": "Hold at speed: the nose swings round while the car slides on. Long slides score.",
		"rows": [[["hover_drift"], "hold: drift"], [["move_left", "move_right"], "swing the nose"]],
		"done": ["hover_drift"], "after": "hover2", "delay": 1.0},
	{"id": "airborne", "tag": "HOVER", "title": "Jet mode",
		"body": "In the air, switch to JET for fast flight: bank and pull like a fighter.",
		"rows": [[["fly_mode"], "jet / hover"]], "done": ["fly_mode"], "after": "hover2", "delay": 2.0},
	{"id": "jet3", "tag": "JET", "title": "Flying fast",
		"body": "Speed comes from the throttle; climbs bleed it, dives build it. Too slow and it stalls.",
		"rows": [[["fly_pitch_down", "fly_pitch_up", "fly_roll_left", "fly_roll_right"], "pitch and roll"],
			[["fly_yaw_left", "fly_yaw_right"], "yaw"], [["fly_throttle"], "faster"], [["fly_brake"], "slower"],
			[["fly_boost"], "boost"]],
		"done": ["fly_boost", "fly_throttle"], "delay": 0.8},
	{"id": "deck_grips", "tag": "JET", "title": "Back grips",
		"body": "The grips behind the Deck roll and yaw, so the left stick can stay on pitch.",
		"rows": [[[{"key": "fly_roll_left", "pad": JOY_BUTTON_PADDLE2}, {"key": "fly_roll_right", "pad": JOY_BUTTON_PADDLE1}], "roll"],
			[[{"key": "fly_yaw_left", "pad": JOY_BUTTON_PADDLE4}, {"key": "fly_yaw_right", "pad": JOY_BUTTON_PADDLE3}], "yaw"]],
		"done": ["fly_roll_left", "fly_roll_right", "fly_yaw_left", "fly_yaw_right"], "after": "jet3"},
	{"id": "weapons3", "tag": "COMBAT", "title": "Weapons",
		"body": "Only machines can be hit. Lead the target with the pipper; flares pull missiles off you.",
		"rows": [[["fire_gun"], "gun"], [["fire_missile"], "missile"], [["flares"], "flares"],
			[["next_target"], "next target"]],
		"done": ["fire_gun", "fire_missile"]},
	{"id": "home_door", "tag": "HOMES", "title": "Homes for sale",
		"body": "Look around inside before you buy. A home you own can be where you wake.",
		"rows": [[["interact"], "view or enter"]], "done": ["interact"]},
	{"id": "garage", "tag": "HOMES", "title": "Garages",
		"body": "Each home has its own garage. Drive up in any of your vehicles and the shutter rolls up.",
		"rows": [[["interact"], "walk in / out"], [["drive_gas"], "drive in"]], "done": ["interact"]},
	{"id": "garage_park", "tag": "HOMES", "title": "Parking",
		"body": "Leave a vehicle in a garage you own and it stays there. The phone's GARAGE shows where each one is.",
		"rows": [[["interact"], "get out: parked"], [["phone"], "phone: GARAGE"]], "done": ["interact"]},
	{"id": "decorate", "tag": "HOMES", "title": "Decorating",
		"body": "The plates by the door: furnish and finish the place, or make it where you wake.",
		"rows": [[["interact"], "use the plate"]], "done": ["interact"]},
	{"id": "lights", "tag": "HOMES", "title": "Light moods",
		"body": "The lamp by the door cycles the room through neon, warm, blackout and party.",
		"rows": [[["interact"], "next mood"]], "done": ["interact"]},
	{"id": "blinds", "tag": "HOMES", "title": "Blinds",
		"body": "The sill plate opens and closes the blinds on the window's view of the city.",
		"rows": [[["interact"], "open / close"]], "done": ["interact"]},
	{"id": "props", "tag": "HOMES", "title": "Things to use",
		"body": "Sit on chairs, watch screens, read notes and change the fish. Furniture works.",
		"rows": [[["interact"], "use"]], "done": ["interact"]},
	{"id": "shop", "tag": "HOMES", "title": "Furniture stalls",
		"body": "Catalogue prices, and each purchase pays for one placement in a home you own.",
		"rows": [[["interact"], "browse"]], "done": ["interact"]},
	{"id": "tackle", "tag": "FISHING", "title": "Tackle kiosk",
		"body": "Rods and bait are sold on the quays, and the same kiosks buy whatever you pull up.",
		"rows": [[["interact"], "browse"]], "done": ["interact"]},
	{"id": "fish_cast", "tag": "FISHING", "title": "Casting",
		"body": "Face open water with a rod. Hold to swing the power up and down, let go to cast near or far.",
		"rows": [[["interact"], "take the rod out"], [["fish_reel"], "hold, then let go: cast"],
			[["look_left", "look_right"], "aim"], [["fish_quit"], "pack up"]],
		"done": ["fish_reel", "interact"]},
	{"id": "fish_bite", "tag": "FISHING", "title": "The bite",
		"body": "Small dips are nibbles. When the float goes right under, strike at once.",
		"rows": [[["fish_reel"], "strike"]], "done": []},
	{"id": "fish_fight", "tag": "FISHING", "title": "Playing a fish",
		"body": "Reel to win line. When it runs, ease off or lean the other way, or the line parts.",
		"rows": [[["fish_reel"], "hold: reel"], [["move_left", "move_right"], "lean against the run"]],
		"done": [], "delay": 0.5},
	{"id": "fish_journal", "tag": "FISHING", "title": "The cooler and the journal",
		"body": "The phone's FISH app lists every species and what you carry. Sell at a kiosk, or eat one.",
		"rows": [[["phone"], "phone: FISH"]], "done": ["phone"]},
	{"id": "talk", "tag": "PEOPLE", "title": "People",
		"body": "The people with names remember you. Use them to open the talk ring.",
		"rows": [[["interact"], "talk ring"]], "done": ["interact"]},
	{"id": "talk_ring", "tag": "PEOPLE", "title": "The talk ring",
		"body": "Time stops while it is up. Flick the stick at an action; greyed ones need a closer bond.",
		"rows": [[[{"key": "move_left", "pad": JOY_BUTTON_DPAD_LEFT}, {"key": "move_right", "pad": JOY_BUTTON_DPAD_RIGHT}], "pick"],
			[[{"key": "interact", "pad": JOY_BUTTON_A}], "choose / reply"],
			[[{"key": KEY_ESCAPE, "pad": JOY_BUTTON_B}], "back / leave"]],
		"done": [], "delay": 0.5},
	{"id": "gifts", "tag": "PEOPLE", "title": "Gifts",
		"body": "Buy small things people like. GIVE on the talk ring hands one over; a wrong one costs you.",
		"rows": [[["interact"], "browse"]], "done": ["interact"]},
	{"id": "messages", "tag": "PEOPLE", "title": "A text",
		"body": "People with your number text you: a date's time and place. Be there on time.",
		"rows": [[["phone"], "phone: MESSAGES"]], "done": ["phone"]},
	{"id": "use", "tag": "WORLD", "title": "Something to use",
		"body": "When a prompt shows under the crosshair, the use control does what it says.",
		"rows": [[["interact"], "use"]], "done": ["interact"]},
]

var main: Control        # set by main.gd: player, phone, computer, housing, world
var current := ""        # tip on screen, "" for none
var state := "idle"      # idle, in (showing), done (learned, tick showing), out (sliding away)
var show_t := 0.0        # 0 hidden .. 1 fully in
var age := 0.0           # seconds since it began to show
var read := 0.0          # seconds it has been fully readable
var away := 0.0          # seconds since its situation last held
var replaying := 0.0     # > 0 while brought back from the TIPS app
var quiet := 0.0         # > 0: too soon after the last card for another
var frozen := false      # LOWLIGHT_TIP: hold the card fully in for a picture
var _held := {}          # id -> seconds its situation has held without a break
var _by_id := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t: Dictionary in TIPS:
		_by_id[t["id"]] = t
	if OS.get_environment("LOWLIGHT_TIPS") == "off":
		visible = false     # pictures without a tip card over them (tools/home_shots.sh)
		set_process(false)


func tip(id: String) -> Dictionary:
	return _by_id.get(id, {})


func learned(id: String) -> bool:
	return Game.tips.has(id)


## Shows a tip again (the TIPS app), whether or not it is learned and wherever the player is.
func replay(id: String) -> void:
	if not _by_id.has(id):
		return
	current = id
	state = "in"
	age = 0.0
	read = 0.0
	replaying = REPLAY_TIME
	show_t = minf(show_t, 0.3)


func reset_all() -> void:
	Game.tips = {}
	_held.clear()
	Game.save_game()


# --- which tips the moment calls for -------------------------------------------

## Tip ids the situation calls for, most pressing first.
func _wanted() -> Array:
	var want := []
	if main == null:
		return want
	var player = main.player
	if main.computer.visible or (main.housing != null and main.housing.blocking()):
		return want
	if main.phone.is_open:
		want.append("phone_nav")
		return want
	if main.get("talk") != null and main.talk.is_open:
		want.append("talk_ring")
		return want
	var car = player.vehicle
	var fishing = main.world.get("fishing")
	if fishing != null and (fishing.active() or fishing.menu_open()):
		if fishing.menu_open():
			return want
		match str(fishing.state):
			"fight": want.append("fish_fight")
			"wait", "bite": want.append("fish_bite")
			"card": want.append("fish_journal")
		want.append("fish_cast")
		return want
	if car == null:
		if fishing != null and fishing.can and player.focus == null:
			want.append("fish_cast")
		if player.focus != null:
			want.append(str(player.focus.get_meta("tip", "use")))
		if Game.hunger < 30.0:
			want.append("hungry")
		if (Game.social.get("texts", []) as Array).any(func(t) -> bool: return not bool(t.get("read", false))):
			want.append("messages")
		if Game.has_parcel:
			want.append("parcel")
		var foot = main.world.get("foot")
		if foot != null and not bool(player.get_meta("seated", false)):
			if Game.pest >= 0:
				want.append("pest")
			var en = main.world.get("enemies")
			if en != null and en.live():
				want.append("firefight")
			if foot.drawn:
				want.append("shoot2")
			elif not (Game.guns["owned"] as Array).is_empty() and not main.world.indoors(player.global_position):
				want.append("gun2")
		if not bool(player.get_meta("seated", false)):
			want.append_array(["move", "run_jump", "free_look", "phone"])
			if foot != null and not foot.drawn:
				want.append("melee")
		return want
	var garages = main.housing.get("garages") if main.housing != null else null
	if garages != null and garages.at_own(car):
		want.append("garage_park")
	if car.flyer:
		if car.jet.mode == "hover" and car.kmh() > 35:
			want.append("hover_drift3")
		if car.jet.mode == "hover":
			want.append("drive_look")
		if car.is_on_floor():
			want.append("hover2")
		else:
			if main.world.combat != null and (main.world.combat.live or Game.sortie >= 0):
				want.append("weapons3")
			want.append("jet3" if car.jet.mode == "jet" else "airborne")
			if car.jet.mode == "jet" and Game.deck_grips():
				want.append("deck_grips")
	elif car.get("boat") == true:
		if car.kmh() > 40:
			want.append("boat_slide")
		want.append("boat")
		want.append("boat_view")
		want.append("drive_look")
	elif car.get("hovering") == true:   # a road car in HOVER (car.gd)
		if car.kmh() > 35:
			want.append("hover_drift3")
		want.append("hover2")
		want.append("car_hover_land")
		want.append("drive_look")
	else:
		var heat = main.world.get("heat")
		if heat != null and heat.get("patrol") != null and heat.patrol.chasing() > 0:
			want.append("patrol")
		if car.kmh() > 45:
			want.append("drift")
		want.append("drive")
		want.append("drive_look")
		if car.get("hover_able") == true:
			want.append("car_hover")
	want.append("phone_ride")
	if Game.has_parcel:
		want.append("parcel")
	return want


func _eligible(id: String) -> bool:
	var t := tip(id)
	if t.is_empty() or learned(id):
		return false
	if t.has("after") and not learned(str(t["after"])):
		return false
	return float(_held.get(id, 0.0)) >= float(t.get("delay", 0.0))


func _process(delta: float) -> void:
	if main != null and main.get("title") != null and main.title.visible:
		visible = false   # nothing is learned or timed behind the title screen
		return
	var want := _wanted()
	var next := {}
	for id in want:
		next[id] = float(_held.get(id, 0.0)) + delta
	_held = next
	_debug_hold()
	if frozen:
		show_t = 1.0
		age = 10.0
		read = READ_TIME * 0.4
		visible = true
		queue_redraw()
		return

	match state:
		"idle":
			quiet = maxf(0.0, quiet - delta)
			if Game.tips_on and quiet <= 0.0:
				for id in want:
					if _eligible(id):
						current = id
						state = "in"
						age = 0.0
						read = 0.0
						away = 0.0
						break
		"in":
			age += delta
			if show_t >= 1.0:
				read += delta
			if replaying > 0.0:
				replaying -= delta
				if replaying <= 0.0:
					state = "out"
			elif learned(current):
				state = "out"   # learned some other way while it was up (the TIPS app, another card)
			else:
				away = 0.0 if want.has(current) else away + delta
				if _used(current) or read >= READ_TIME:
					_learn(current)
				elif away >= LINGER or (main != null and main.computer.visible):
					state = "out"
		"done":
			age += delta
			away += delta
			if away >= DONE_HOLD:
				state = "out"
	var target := 1.0 if state == "in" or state == "done" else 0.0
	show_t = move_toward(show_t, target, delta / (IN_TIME if target > 0.5 else OUT_TIME))
	if state == "out" and show_t <= 0.0:
		state = "idle"
		current = ""
		replaying = 0.0
		quiet = GAP
	visible = current != ""
	if visible:
		queue_redraw()


## Whether a D-pad arm is one of the named controls ("D-pad L/R" lights both side arms).
static func _dpad_lit(arm: Vector2, names) -> bool:   # an Array or a Dictionary of names
	match arm:
		Vector2.UP: return names.has("D-pad up")
		Vector2.DOWN: return names.has("D-pad down")
		Vector2.LEFT: return names.has("D-pad left") or names.has("D-pad L/R")
		_: return names.has("D-pad right") or names.has("D-pad L/R")


func _used(id: String) -> bool:
	if show_t < 0.6:   # a press as it slides in is the one that brought the player here
		return false
	for action: String in tip(id).get("done", []):
		if Input.is_action_just_pressed(action):
			return true
	return false


func _learn(id: String) -> void:
	Game.tips[id] = true
	Game.save_game()
	state = "done"
	away = 0.0


# --- drawing -------------------------------------------------------------------

## The control names a row's specs stand for, for the device in use, with repeats dropped.
## Single keys run together ("WASD"); everything else stays a separate glyph.
func _names(specs: Array) -> Array:
	var out := []
	for spec in specs:
		var name := Game.prompt_for(spec)
		if not Game.using_pad and name.contains("/"):
			for part in name.split("/"):   # "LMB/J": both work
				if not out.has(part):
					out.append(part)
		elif not out.has(name):
			out.append(name)
	if not Game.using_pad and out.size() > 1 and out.all(func(n: String) -> bool: return n.length() == 1):
		return ["".join(out)]
	return out


func _draw() -> void:
	var t := tip(current)
	if t.is_empty():
		return
	var s := size.y / 960.0
	var e := 1.0 - pow(1.0 - show_t, 3.0)
	var pad := Game.using_pad
	var text_w := CARD_W - 32.0 - (MAP_W + 8.0 if pad else 0.0)
	var body_lines := _wrap(str(t["body"]), 13, text_w)
	var rows: Array = t["rows"]
	var cols := 2 if rows.size() > 2 else 1
	var row_lines := int(ceil(float(rows.size()) / float(cols)))
	var body_h := 18.0 * body_lines.size()
	var h := 82.0 + body_h + 12.0 + 30.0 * row_lines + 14.0
	if pad:
		h = maxf(h, 40.0 + 88.0 + 14.0)
	# Left on foot; right in a vehicle, where the flight HUD's panels sit bottom-left.
	var slide_x := 26.0 * s * (1.0 - e)
	var left := AT.x * s - slide_x
	var bottom := AT.y
	if main != null and main.player.vehicle != null:
		bottom = AT_VEHICLE
		if not main.phone.is_open:   # the phone slides up bottom-right, so with it up the card keeps left
			left = size.x - (AT.x + CARD_W) * s + slide_x
	var origin := Vector2(left, size.y - bottom * s - h * s)
	modulate.a = e
	draw_set_transform(origin.round(), 0.0, Vector2(s, s))

	var done := state == "done" or (learned(current) and replaying <= 0.0)
	var accent := GREEN if done else (CYAN if replaying > 0.0 else AMBER)
	var card := Rect2(Vector2.ZERO, Vector2(CARD_W, h))
	draw_colored_polygon(_chamfer(Rect2(Vector2(6, 8), card.size), 16.0), Color(0, 0, 0, 0.4))
	_module(card, 16.0, Color(PANEL, 0.94), LINE2, 1.5)
	# Fine grid on the card, like the phone's glass.
	var g := 16.0
	while g < CARD_W - 16.0:
		draw_line(Vector2(g, 34), Vector2(g, h - 2), Color(CYAN, 0.025))
		g += 16.0
	draw_rect(Rect2(Vector2(0, 0), Vector2(3, h - 16.0)), accent)
	draw_line(Vector2(CARD_W - 16.0, 1.0), Vector2(CARD_W - 1.0, 16.0), Color(accent, 0.8), 1.5)

	# Header strip.
	var head := ""
	if done:
		head = "LOGGED  //  %s" % t["tag"]
	elif replaying > 0.0:
		head = "TIP  //  %s" % t["tag"]
	else:
		head = "NEW  //  %s" % t["tag"]
	if done:
		_tick(Vector2(16, 13), GREEN)
		_t(MONO, Vector2(34, 22), head, 10, GREEN)
	else:
		draw_rect(Rect2(Vector2(16, 13), Vector2(8, 8)), accent if fmod(age, 1.0) < 0.6 else Color(accent, 0.35))
		_t(MONO, Vector2(32, 22), head, 10, accent)
	_t(MONO, Vector2(0, 22), "%02d / %02d" % [TIPS.find(t) + 1, TIPS.size()], 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, CARD_W - 26.0)
	draw_line(Vector2(12, 32), Vector2(CARD_W - 12, 32), LINE)
	draw_rect(Rect2(Vector2(16, 30.5), Vector2(30, 3)), MAGENTA)

	# Title (typed on), body, controls.
	var title := str(t["title"]).to_upper()
	var shown := mini(title.length(), int(age * TYPE_RATE) + 1)
	_t(HEAD, Vector2(16, 62), title.substr(0, shown), 22, FG)
	if shown < title.length():
		var cw := HEAD.get_string_size(title.substr(0, shown), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_rect(Rect2(Vector2(18.0 + cw, 46), Vector2(9, 18)), Color(CYAN, 0.8))
	var y := 84.0
	for line: String in body_lines:
		_t(MONO, Vector2(16, y), line, 13, Color(FG, 0.78))
		y += 18.0
	y += 10.0
	var col_w := text_w / float(cols)
	for i in rows.size():
		var at := Vector2(16.0 + col_w * float(i % cols), y + 30.0 * float(i / cols))
		var x := at.x
		var names := _names(rows[i][0])
		for n in names.size():
			if n > 0:
				_t(MONO, Vector2(x + 1.0, at.y + 16.0), "/", 11, LINE2)
				x += 10.0
			x += _glyph(Vector2(x, at.y), str(names[n]), GREEN if done else CYAN) + 3.0
		_t(MONO, Vector2(x + 6.0, at.y + 15.0), str(rows[i][1]), 12, FG if not done else Color(FG, 0.7))

	if pad:
		_pad_map(Rect2(Vector2(CARD_W - MAP_W - 14.0, 44.0), Vector2(MAP_W, 84.0)), t, done)

	# Read progress along the bottom edge.
	var bar_w := CARD_W - 48.0
	draw_line(Vector2(32, h - 7), Vector2(32 + bar_w, h - 7), LINE, 2.0)
	var fill := 1.0 if done else clampf(read / READ_TIME, 0.0, 1.0)
	if replaying > 0.0:
		fill = clampf(replaying / REPLAY_TIME, 0.0, 1.0)
	draw_line(Vector2(32, h - 7), Vector2(32 + bar_w * fill, h - 7), Color(accent, 0.7), 2.0)

	# One scan sweep as it arrives.
	var sweep := clampf(age / 0.4, 0.0, 1.0)
	if sweep < 1.0:
		var sx := CARD_W * sweep
		draw_rect(Rect2(Vector2(maxf(0.0, sx - 60.0), 2), Vector2(minf(60.0, sx), h - 4)), Color(CYAN, 0.05))
		draw_line(Vector2(sx, 2), Vector2(sx, h - 2), Color(CYAN, 0.55 * (1.0 - sweep)), 2.0)
	# Scanlines over everything.
	var l := 2.0
	while l < h:
		draw_line(Vector2(1, l), Vector2(CARD_W - 1, l), Color(0, 0, 0, 0.16))
		l += 3.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _wrap(text: String, font_size: int, width: float) -> Array:
	var lines := []
	var line := ""
	for word in text.split(" "):
		var trial := word if line == "" else line + " " + word
		if MONO.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and line != "":
			lines.append(line)
			line = word
		else:
			line = trial
	if line != "":
		lines.append(line)
	return lines


func _t(font: Font, pos: Vector2, text: String, font_size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, font_size, colour)


func _chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		r.position, Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
	])


func _module(r: Rect2, cut: float, fill: Color, border: Color, width := 1.5) -> void:
	var pts := _chamfer(r, cut)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, border, width)


func _tick(at: Vector2, colour: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(0, 4), at + Vector2(4, 8), at + Vector2(11, 0)]), colour, 2.0)


# --- control glyphs ------------------------------------------------------------

## Draws one control as a glyph with its top-left at `at` (rows are 24 high); returns its width.
func _glyph(at: Vector2, name: String, colour: Color) -> float:
	var mid := at.y + 11.0
	match name:
		"A", "B", "X", "Y":
			if Game.using_pad:
				var c := Vector2(at.x + 11.0, mid)
				draw_circle(c, 11.0, CYAN_BG)
				draw_arc(c, 11.0, 0.0, TAU, 24, colour, 1.5)
				_t(HEAD, Vector2(at.x, mid + 5.0), name, 14, colour, HORIZONTAL_ALIGNMENT_CENTER, 22.0)
				return 22.0
		"LB", "RB", "LT", "RT":
			var r := Rect2(Vector2(at.x, mid - 9.0), Vector2(30, 18))
			var pts := PackedVector2Array([r.position + Vector2(4, 0), Vector2(r.end.x - 4, r.position.y),
				r.end, Vector2(r.position.x, r.end.y)]) if name.ends_with("B") else PackedVector2Array([
				r.position + Vector2(6, 0), Vector2(r.end.x - 6, r.position.y), Vector2(r.end.x, r.end.y - 4),
				Vector2(r.end.x - 3, r.end.y), Vector2(r.position.x + 3, r.end.y), Vector2(r.position.x, r.end.y - 4)])
			draw_colored_polygon(pts, CYAN_BG)
			pts.append(pts[0])
			draw_polyline(pts, colour, 1.5)
			_t(MONO, Vector2(r.position.x, mid + 4.5), name, 11, colour, HORIZONTAL_ALIGNMENT_CENTER, 30.0)
			return 30.0
		"L-stick", "R-stick", "L-stick click", "R-stick click":
			var c := Vector2(at.x + 11.0, mid)
			draw_circle(c, 11.0, CYAN_BG)
			draw_arc(c, 11.0, 0.0, TAU, 24, colour, 1.5)
			draw_arc(c, 6.5, 0.0, TAU, 18, Color(colour, 0.5), 1.0)
			var label := name.substr(0, 1) + ("3" if name.ends_with("click") else "")
			_t(MONO, Vector2(at.x, mid + 4.0), label, 10, colour, HORIZONTAL_ALIGNMENT_CENTER, 22.0)
			return 22.0
		"D-pad up", "D-pad down", "D-pad L/R", "D-pad left", "D-pad right":
			var c := Vector2(at.x + 11.0, mid)
			for arm: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var lit := _dpad_lit(arm, [name])
				var box := Rect2(c + arm * 7.0 - Vector2(3.5, 3.5), Vector2(7, 7))
				draw_rect(box, colour if lit else CYAN_BG)
				draw_rect(box, colour, false, 1.0)
			draw_rect(Rect2(c - Vector2(3.5, 3.5), Vector2(7, 7)), CYAN_BG)
			return 22.0
		"LMB", "RMB":
			var r := Rect2(Vector2(at.x + 2.0, mid - 11.0), Vector2(16, 22))
			draw_rect(r, CYAN_BG)
			var half := Rect2(r.position, Vector2(8, 9)) if name == "LMB" else Rect2(r.position + Vector2(8, 0), Vector2(8, 9))
			draw_rect(half, colour)
			draw_rect(r, colour, false, 1.5)
			draw_line(Vector2(r.position.x, r.position.y + 9), Vector2(r.end.x, r.position.y + 9), colour, 1.0)
			draw_line(Vector2(r.position.x + 8, r.position.y), Vector2(r.position.x + 8, r.position.y + 9), colour, 1.0)
			return 20.0
		"Mouse":
			var r := Rect2(Vector2(at.x + 2.0, mid - 11.0), Vector2(16, 22))
			draw_rect(r, CYAN_BG)
			draw_rect(r, colour, false, 1.5)
			draw_line(Vector2(r.position.x + 8, r.position.y + 2), Vector2(r.position.x + 8, r.position.y + 8), colour, 1.5)
			return 20.0
	# A keycap (or a pad button with a long name, as a pill).
	var label := name.to_upper()
	var tw := MONO.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var w := maxf(22.0, tw + 12.0)
	var cap := Rect2(Vector2(at.x, mid - 11.0), Vector2(w, 22))
	draw_rect(cap, CYAN_BG)
	draw_rect(cap, colour, false, 1.5)
	draw_line(Vector2(cap.position.x + 2, cap.end.y + 1.5), Vector2(cap.end.x - 2, cap.end.y + 1.5), Color(colour, 0.5), 1.5)
	_t(MONO, Vector2(cap.position.x, mid + 4.0), label, 11, colour, HORIZONTAL_ALIGNMENT_CENTER, w)
	return w


## A small outline of a pad with the buttons this tip teaches lit.
func _pad_map(r: Rect2, t: Dictionary, done: bool) -> void:
	var lit := {}
	for row: Array in t["rows"]:
		for name in _names(row[0]):
			lit[name] = true
	var ink := GREEN if done else CYAN
	var dim := LINE2
	var o := r.position + Vector2((r.size.x - 120.0) / 2.0, 6.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y)
	# Triggers and bumpers above the body.
	for side in [["LT", 22.0, 0.0, 18.0, 6.0], ["RT", 80.0, 0.0, 18.0, 6.0], ["LB", 16.0, 8.0, 28.0, 5.0], ["RB", 76.0, 8.0, 28.0, 5.0]]:
		var box := Rect2(p.call(side[1], side[2]), Vector2(side[3], side[4]))
		if lit.has(side[0]):
			draw_rect(box, ink)
		else:
			draw_rect(box, dim, false, 1.0)
	var shell := PackedVector2Array([p.call(22, 16), p.call(98, 16), p.call(108, 20), p.call(116, 42), p.call(118, 64),
		p.call(112, 76), p.call(100, 78), p.call(88, 64), p.call(32, 64), p.call(20, 78), p.call(8, 76), p.call(2, 64),
		p.call(4, 42), p.call(12, 20)])
	draw_colored_polygon(shell, Color(CYAN_BG, 0.55))
	shell.append(shell[0])
	draw_polyline(shell, dim, 1.5)
	var stick := func(c: Vector2, names: Array) -> void:
		var on := names.any(func(n: String) -> bool: return lit.has(n))
		draw_arc(c, 8.0, 0.0, TAU, 20, ink if on else dim, 1.5)
		if on:
			draw_circle(c, 4.5, ink)
	stick.call(p.call(30, 34), ["L-stick", "L-stick click"])
	stick.call(p.call(76, 52), ["R-stick", "R-stick click"])
	var dc: Vector2 = p.call(44, 52)
	for arm: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var on := _dpad_lit(arm, lit)
		var box := Rect2(dc + arm * 5.0 - Vector2(2.5, 2.5), Vector2(5, 5))
		if on:
			draw_rect(box, ink)
		else:
			draw_rect(box, dim, false, 1.0)
	for b in [["Y", 92.0, 25.0], ["X", 84.0, 33.0], ["B", 100.0, 33.0], ["A", 92.0, 41.0]]:
		var c: Vector2 = p.call(b[1], b[2])
		if lit.has(b[0]):
			draw_circle(c, 4.5, ink)
		else:
			draw_arc(c, 4.5, 0.0, TAU, 14, dim, 1.0)
	for b in [["Back", 52.0], ["Start", 68.0]]:
		var box := Rect2(p.call(b[1] - 3.0, 32.0), Vector2(6, 4))
		if lit.has(b[0]):
			draw_rect(box, ink)
		else:
			draw_rect(box, dim, false, 1.0)


# --- test hooks ----------------------------------------------------------------

## LOWLIGHT_TIP=<id> holds that tip on screen (for a picture); LOWLIGHT_TIP_DONE=1 shows it learned.
func _debug_hold() -> void:
	var id := OS.get_environment("LOWLIGHT_TIP")
	if id == "" or frozen or not _by_id.has(id):
		return
	frozen = true
	current = id
	state = "in"
	if OS.get_environment("LOWLIGHT_TIP_DONE") != "":
		Game.tips[id] = true
		state = "done"


## LOWLIGHT_TIPS_TEST=1: lists interactables without a `tip` meta or with an unknown one, and
## any tip whose controls do not resolve on either device. Prints a report and quits.
func audit() -> void:
	var problems := []
	var seen := {}
	var stack: Array = [get_tree().root]
	var count := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not n.has_meta("action"):
			continue
		count += 1
		if not n.has_meta("tip"):
			var p: String = n.get_meta("prompt").call() if n.has_meta("prompt") else "?"
			problems.append("no tip: %s  (%s)" % [p, n.get_path()])
		elif not _by_id.has(str(n.get_meta("tip"))):
			problems.append("unknown tip '%s' at %s" % [n.get_meta("tip"), n.get_path()])
		else:
			seen[str(n.get_meta("tip"))] = int(seen.get(str(n.get_meta("tip")), 0)) + 1
	var ids := {}
	for t: Dictionary in TIPS:
		if ids.has(t["id"]):
			problems.append("tip '%s' is listed twice" % t["id"])
		ids[t["id"]] = true
	var was := Game.using_pad
	for pad in [false, true]:
		Game.using_pad = pad
		for t: Dictionary in TIPS:
			for row: Array in t["rows"]:
				for name in _names(row[0]):
					if str(name) == "" or str(name) == "?":
						problems.append("%s: a control has no name (%s)" % [t["id"], "pad" if pad else "keys"])
			for action: String in t.get("done", []):
				if not InputMap.has_action(action):
					problems.append("%s: done action '%s' does not exist" % [t["id"], action])
			if t.has("after") and not _by_id.has(str(t["after"])):
				problems.append("%s: after '%s' does not exist" % [t["id"], t["after"]])
	Game.using_pad = was
	print("TIPS AUDIT: %d interactables, %d tips; by tip: %s" % [count, TIPS.size(), seen])
	for line in problems:
		print("TIPS AUDIT: " + line)
	print("TIPS AUDIT: %s" % ("OK" if problems.is_empty() else "%d problems" % problems.size()))
