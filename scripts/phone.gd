extends Control
## The player's phone: a slim handset that slides up from the bottom-right corner
## (Tab, on foot or at the controls of a vehicle). A home screen of app tiles (`APPS`): GARAGE
## lists every vehicle and has it brought to the nearest street
## (`world.summon_vehicle`); HOMES opens the housing board; ARMS sells the guns carried on foot
## (foot.gd's `GUNS`), chooses the one in hand and puts out practice drones (strays.gd);
## CHEATS is the test kit; MESSAGES lists texts from the cast (dates); BANK; and MAP, a top-down chart of the island with the expressway
## ramps, from which a waypoint can be set (shown on the HUD, see `waypoint_hint`). Game time is paused while it is up; the mouse stays
## captured. main.gd forwards key presses here.
##
## Look: the same palette and fonts as the home computer (computer.gd). Drawn in
## _draw in handset units (330 x 640), scaled by the window height / 960.

const HEAD := preload("res://fonts/ChakraPetch-SemiBold.ttf")
const MONO := preload("res://fonts/IBMPlexMono-Medium.ttf")
const Foot := preload("res://scripts/foot.gd")
const Settings := preload("res://scripts/settings.gd")
const FishData := preload("res://scripts/fish_data.gd")
const FishMesh := preload("res://scripts/fish_mesh.gd")

const BG := Color("04050b")
const PANEL := Color("0b1020")
const PANEL2 := Color("111a30")
const LINE := Color("1a2742")
const LINE2 := Color("2c4268")
const FG := Color("d6e5ef")
const MUTE := Color("8097aa")
const CYAN := Color("4fd6e8")
const CYAN2 := Color("27a3b4")
const CYAN_BG := Color("0e2f38")
const AMBER := Color("f2b441")
const AMBER_BG := Color("2f240c")
const MAGENTA := Color("ff3d9a")
const GREEN := Color("4dffb0")
const INK := Color("04050b")

const BODY := Vector2(330, 640)             # the handset, in its own units
const SCREEN := Rect2(11, 11, 308, 618)     # the glass, inside a thin bezel
const BODY_R := 46.0                        # corner radius of the frame
const GLASS_R := 36.0                       # ... and of the glass
const METAL := Color("2b303b")              # titanium frame, shadow side
const METAL_HI := Color("6a7384")           # ... where it catches the light
const BEZEL := Color("030408")
const MARGIN := Vector2(40, 64)             # gap to the window's right and bottom edges
const SLIDE_TIME := 0.2
const ROWS := 8                             # garage rows on screen at once
const ROW_H := 48.0
## The map's home window (metres): the island, the expressway ring and the Heights to the north-west. The map
## shows this while the player and the chosen place are both in it; otherwise it widens (smoothly) until both fit,
## so choosing a place on the new land (expansion/outlands.gd districts) zooms out to it.
const MAP_X0 := -705.0
const MAP_Z0 := -530.0
const MAP_SPAN := 1010.0
const MAP_MARGIN := 120.0                   # metres kept round the player and the chosen place when widening
const MAP_H := 288.0                        # height of the map on the glass
const MAP_ROW := 18.0                       # destination list row height
const ARRIVE_FOOT := 15.0                   # m (level): the waypoint clears this close on foot
const ARRIVE_VEHICLE := 20.0                # ... and this close in a vehicle
const ZONE_TINT := {"ward": Color("1d5f6b"), "core": Color("5a2a66"), "mid": Color("26354f"), "dock": Color("5a4a22")}
const COMPASS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
## Home screen tiles: [app, label, live].
const APPS := [["jobs", "JOBS", true], ["garage", "GARAGE", true], ["map", "MAP", true], ["homes", "HOMES", true], ["arms", "ARMS", true], ["fish", "FISH", true],
	["settings", "SETTINGS", true], ["tips", "TIPS", true], ["cheats", "CHEATS", true], ["mail", "MESSAGES", true],
	["bank", "BANK", true]]
## The CHEATS app, for testing: [id, label, kind]. "do" rows act once, "switch" rows flip a
## `Game.cheats` entry of the same id, "targets" steps through TARGETS (combat.gd's `queue`).
const CHEATS := [
	["cr1", "+1,000 CR", "do"], ["cr10", "+10,000 CR", "do"], ["debt", "CLEAR DEBT", "do"],
	["vitals", "FILL FOOD + ENERGY", "do"], ["rank", "+5 DELIVERIES", "do"],
	["jobs", "UNLOCK ALL JOBS", "do"], ["warp", "WARP TO WAYPOINT", "do"], ["guns", "ALL GUNS", "do"], ["cast", "MEET THE CAST", "do"],
	["ammo", "INFINITE AMMO", "switch"], ["boost", "INFINITE BOOST", "switch"],
	["armour", "INVINCIBLE AIRCRAFT", "switch"], ["needs", "NO HUNGER / FATIGUE", "switch"],
	["perf", "PERF READOUT", "switch"], ["bench", "RUN BENCHMARK", "do"], ["body", "UNKILLABLE ON FOOT", "switch"], ["die", "DIE (TEST REPRINT)", "do"], ["enemies", "SPAWN ENEMIES", "do"], ["heat_law", "+1 LAW HEAT", "do"], ["heat_clear", "CLEAR HEAT", "do"], ["targets", "PRACTICE TARGETS", "targets"], ["sky", "NIGHT SKY", "sky"],
	["fishkit", "GIVE ROD + BAIT", "do"], ["bite", "INSTANT BITE", "switch"], ["fishlog", "FILL FISH JOURNAL", "do"],
	["marina", "WARP TO MARINA", "do"], ["marina_flats", "WARP TO FLATS MARINA", "do"], ["hangar", "WARP TO HANGAR", "do"],
	["outfit0", "OUTFIT 1", "outfit"], ["outfit1", "OUTFIT 2", "outfit"], ["outfit2", "OUTFIT 3", "outfit"],
	["outfit3", "OUTFIT 4", "outfit"], ["outfit4", "OUTFIT 5", "outfit"], ["outfit5", "OUTFIT 6", "outfit"],
	["outfit6", "OUTFIT 7", "outfit"], ["outfit7", "OUTFIT 8", "outfit"], ["outfit8", "OUTFIT 9", "outfit"],
	["outfit9", "OUTFIT 10", "outfit"]]
## The BANK app's rows: [id, label]. Amounts are wallet <-> bank, fee on the phone (Game.BANK_FEE).
const BANK_ROWS := [["dep_all", "DEPOSIT ALL"], ["dep100", "DEPOSIT 100"], ["wd100", "WITHDRAW 100"],
	["wd500", "WITHDRAW 500"], ["debt", "PAY DEBT FROM BANK"], ["fines", "PAY LAW FINES"], ["tribute", "PAY STREET TRIBUTE"]]
const BANK_H := 30.0
const Cast := preload("res://scripts/cast.gd")
const Contracts := preload("res://scripts/contracts.gd")
const SKIES := ["OLD PLANET", "AURORA", "NEBULA", "ORBITAL RING"]   # sky.gdshader `style`, in order
const TARGETS := ["", "drones", "interceptors", "gunship"]
const CHEAT_H := 32.0                       # cheat row height
const CHEAT_ROWS := 14                      # CHEATS rows on screen at once (the list scrolls)
const FISH_ROW := 38.0                      # FISH app: a journal or cooler row
const FISH_ROWS := 8                        # ...and how many show at once
const ARM_H := 59.0                         # ARMS: a gun's row height...
const ARM_LAST_H := 44.0                    # ...and the practice row's
const ARM_ROWS := 6                         # gun rows on screen at once (the list scrolls)
const TIP_ROWS := 13                        # TIPS app rows on screen at once
const SET_ROWS := 9                         # SETTINGS rows on screen at once (the list scrolls; ten ran into the footer)

var world: Node3D          # set by main.gd
var player: Node3D         # set by main.gd
var tips: Control          # set by main.gd: the tutorial tips (tips.gd), listed by the TIPS app
var tip_pick := 0          # selected row in the TIPS app (the tips, then SHOW TIPS and RESET)
var tip_top := 0           # first TIPS row shown
var is_open := false
var slide := 0.0           # 0 = away below the screen, 1 = fully up
var app := "home"          # "home", "garage", "map", "arms", "settings", "tips" or "cheats"
var arm := 0               # selected row in ARMS: a gun of Foot.ORDER, then the practice row
var arm_top := 0           # first gun row shown in ARMS
var cheat := 0             # selected row in CHEATS
var bank_row := 0          # selected row in BANK
var mail_pick := 0         # selected text in MESSAGES (newest first)
var job_row := 0           # selected row in JOBS: three courier offers, then the combat and pest contracts
var cheat_top := 0         # first CHEATS row shown
var spawn_turn := 0        # CHEATS SPAWN ENEMIES: Clinkers, then cops, by turns
var fish_tab := 0          # FISH app: 0 the journal, 1 the cooler
var fish_pick := 0         # ...its selected row
var fish_top := 0          # ...and the first row shown
var setting := 0           # selected row in SETTINGS: settings.gd's ROWS, then QUIT TO TITLE
var setting_top := 0       # first SETTINGS row shown
var to_title: Callable     # set by main.gd: opens the title screen
var sky: ShaderMaterial    # set by main.gd: the sky, for the NIGHT SKY cheat (tries the looks; not saved)
var tile := 0              # selected tile on the home screen
var pick := 0              # selected vehicle in the garage
var top := 0               # first garage row shown
var note := ""
var focus := 0             # selected destination on the map
var has_waypoint := false  # set from the map; main.gd shows `waypoint_hint` on the HUD
var waypoint := Vector3.ZERO
var waypoint_name := ""
var _cells: Array = []     # map cache: [Rect2, Color] per land cell, in world metres (x, z)
var _roads: Array = []     # map cache: [PackedVector2Array, closed, Color, width], world metres
var _feet: Array = []      # map cache: [ramp foot, direction], world metres
var _polys: Array = []     # map cache: [PackedVector2Array, Color], world metres (the districts' land)
var _labels: Array = []    # map cache: [Vector2, text, Color], world metres
var _view := Vector3(MAP_X0, MAP_Z0, MAP_SPAN)   # the window shown now: x0, z0, span (metres across)
var _view_set := false
var _map_rect := Rect2()   # the map on the glass while drawing (clipping)
var _hooked := false       # the LOWLIGHT_PHONE=arms hook has had its one go


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(start := "home") -> void:
	if is_open:
		return
	app = start
	if start == "home" and not _hooked and OS.get_environment("LOWLIGHT_PHONE") == "arms":
		app = "arms"     # debug hook for pictures
	_hooked = true
	note = ""
	tile = 0
	focus = 0
	is_open = true
	visible = true
	Game.paused = true
	queue_redraw()


func close() -> void:
	if not is_open:
		return
	is_open = false
	Game.paused = false


func _process(delta: float) -> void:
	_check_arrival()
	if not visible:
		return
	slide = move_toward(slide, 1.0 if is_open else 0.0, delta / SLIDE_TIME)
	if not is_open and slide <= 0.0:
		visible = false
	queue_redraw()   # the clock and the slide both move


func handle_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var up := key == KEY_W or key == KEY_UP
	var down := key == KEY_S or key == KEY_DOWN
	var use := key == KEY_E or key == KEY_ENTER or key == KEY_KP_ENTER
	var back := key == KEY_ESCAPE or key == KEY_TAB
	if app == "home":
		if back:
			close()
		elif down:
			tile = tile + 2 if tile + 2 < APPS.size() else tile % 2      # two tiles to a row
			note = ""
		elif up:
			tile -= 2
			while tile < 0:
				tile += 2 * ((APPS.size() + 1) / 2)
			if tile >= APPS.size():     # the last row is one tile short
				tile -= 2
			note = ""
		elif key == KEY_A or key == KEY_LEFT or key == KEY_D or key == KEY_RIGHT:
			var other := tile ^ 1
			if other < APPS.size():
				tile = other
			note = ""
		elif use:
			if str(APPS[tile][0]) == "homes":
				var housing := world.get_node_or_null("Housing") if world != null else null
				if housing != null:
					housing.open_board()
					close()
					Game.paused = true
				return
			if APPS[tile][2]:
				app = str(APPS[tile][0])
				note = ""
			else:
				note = "%s IS OFFLINE" % str(APPS[tile][1])
	elif app == "map":
		var dests := _destinations()
		focus = clampi(focus, 0, dests.size() - 1)
		if back:
			app = "home"
		elif up:
			focus = (focus + dests.size() - 1) % dests.size()
		elif down:
			focus = (focus + 1) % dests.size()
		elif use:
			var d: Dictionary = dests[focus]
			if has_waypoint and waypoint_name == d["name"]:
				has_waypoint = false
			else:
				has_waypoint = true
				waypoint = d["pos"]
				waypoint_name = d["name"]
	elif app == "arms":
		var rows := Foot.ORDER.size() + 1
		if back:
			app = "home"
			note = ""
		elif up:
			arm = (arm + rows - 1) % rows
			note = ""
		elif down:
			arm = (arm + 1) % rows
			note = ""
		elif use:
			_arm_use()
		if arm < Foot.ORDER.size():
			arm_top = clampi(arm_top, arm - ARM_ROWS + 1, arm)
		arm_top = clampi(arm_top, 0, maxi(0, Foot.ORDER.size() - ARM_ROWS))
	elif app == "settings":
		var rows := Settings.ROWS.size() + 1
		var left := key == KEY_A or key == KEY_LEFT
		var right := key == KEY_D or key == KEY_RIGHT
		if back:
			app = "home"
		elif up:
			setting = (setting + rows - 1) % rows
		elif down:
			setting = (setting + 1) % rows
		elif setting == rows - 1:
			if use:
				Game.save_game()
				close()
				if to_title.is_valid():
					to_title.call()
		elif use or left or right:
			var r: Array = Settings.ROWS[setting]
			Settings.change(str(r[0]), str(r[2]), -1 if left else (1 if right else 0))
		setting_top = clampi(setting_top, setting - SET_ROWS + 1, setting)
		setting_top = clampi(setting_top, 0, maxi(0, rows - SET_ROWS))
	elif app == "tips":
		var count: int = (tips.TIPS.size() if tips != null else 0) + 2
		if back:
			app = "home"
			note = ""
		elif up:
			tip_pick = (tip_pick + count - 1) % count
			note = ""
		elif down:
			tip_pick = (tip_pick + 1) % count
			note = ""
		elif use and tips != null:
			_tip_row(tip_pick)
		tip_top = clampi(tip_top, tip_pick - TIP_ROWS + 1, tip_pick)
		tip_top = clampi(tip_top, 0, maxi(0, count - TIP_ROWS))
	elif app == "jobs":
		if back:
			app = "home"
			note = ""
		elif up:
			job_row = (job_row + 4) % 5
			note = ""
		elif down:
			job_row = (job_row + 1) % 5
			note = ""
		elif use:
			_job_use()
	elif app == "mail":
		var count := (Game.social.get("texts", []) as Array).size()
		if back:
			app = "home"
		elif count > 0 and up:
			mail_pick = (mail_pick + count - 1) % count
		elif count > 0 and down:
			mail_pick = (mail_pick + 1) % count
	elif app == "bank":
		if back:
			app = "home"
			note = ""
		elif up:
			bank_row = (bank_row + BANK_ROWS.size() - 1) % BANK_ROWS.size()
			note = ""
		elif down:
			bank_row = (bank_row + 1) % BANK_ROWS.size()
			note = ""
		elif use:
			_bank_use(str(BANK_ROWS[bank_row][0]))
	elif app == "cheats":
		if back:
			app = "home"
			note = ""
		elif up:
			cheat = (cheat + CHEATS.size() - 1) % CHEATS.size()
			note = ""
		elif down:
			cheat = (cheat + 1) % CHEATS.size()
			note = ""
		elif use:
			_cheat(str(CHEATS[cheat][0]), str(CHEATS[cheat][2]))
		cheat_top = clampi(cheat_top, cheat - CHEAT_ROWS + 1, cheat)
		cheat_top = clampi(cheat_top, 0, maxi(0, CHEATS.size() - CHEAT_ROWS))
	elif app == "fish":
		var count := _fish_count()
		if back:
			app = "home"
			note = ""
		elif key == KEY_A or key == KEY_LEFT or key == KEY_D or key == KEY_RIGHT:
			fish_tab = 1 - fish_tab
			fish_pick = 0
			fish_top = 0
			note = ""
		elif count == 0:
			pass
		elif up:
			fish_pick = (fish_pick + count - 1) % count
			note = ""
		elif down:
			fish_pick = (fish_pick + 1) % count
			note = ""
		elif use and fish_tab == 1 and world != null:
			note = world.fishing.eat(fish_pick)
		fish_pick = clampi(fish_pick, 0, maxi(0, _fish_count() - 1))
		fish_top = clampi(fish_top, fish_pick - FISH_ROWS + 1, fish_pick)
		fish_top = clampi(fish_top, 0, maxi(0, _fish_count() - FISH_ROWS))
	else:
		var count: int = world.cars.size() if world != null else 0
		if back:
			app = "home"
			note = ""
		elif count == 0:
			pass
		elif up:
			pick = (pick + count - 1) % count
			note = ""
		elif down:
			pick = (pick + 1) % count
			note = ""
		elif key == KEY_D or key == KEY_RIGHT:
			# PARK HOME: a valet drone takes it to a free bay in your garage (housing/garages.gd `send_home`).
			var housing := world.get_node_or_null("Housing") if world != null else null
			if housing != null and housing.get("garages") != null:
				note = housing.garages.send_home(world.cars[pick])
		elif use:
			if player != null and player.vehicle != null:
				note = "GET OUT FIRST"     # a summoned car would be dropped onto the one he sits in
			elif world.summon_vehicle(world.cars[pick]):
				close()
			else:
				note = "CANNOT DELIVER HERE"
		top = clampi(top, pick - ROWS + 1, pick)
		top = clampi(top, 0, maxi(0, count - ROWS))
	queue_redraw()


# --- jobs -----------------------------------------------------------------------

func _job_use() -> void:
	if world == null:
		return
	if job_row == 3:
		if Game.sortie >= 0:
			note = "FINISH THE COMBAT CONTRACT FIRST"
		elif world.accept_sortie():
			close()
		else:
			note = "NO COMBAT WORK RIGHT NOW"
	elif job_row == 4:
		if Game.pest >= 0:
			note = "FINISH THE PEST CONTRACT FIRST"
		elif world.strays.accept_offer():
			close()
		else:
			note = "NO PEST WORK RIGHT NOW"
	elif Game.has_parcel:
		note = "DELIVER WHAT YOU CARRY FIRST"
	elif player != null and world.phone_offers(player.global_position).size() > job_row and world.accept_local(job_row):
		close()


func _draw_jobs() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	_jobs_glyph(p + Vector2(32, 26), AMBER)
	_t(HEAD, p + Vector2(60, 34), "JOBS", 22, FG)
	_t(MONO, p + Vector2(0, 32), "%s  x%.2f" % [Game.rank_title(), Game.pay_scale()], 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)
	var offers: Array = world.phone_offers(player.global_position) if world != null and player != null else []
	var list := p + Vector2(12, 56)
	var row_h := 92.0
	for i in 5:
		var chosen := i == job_row
		var r := Rect2(list + Vector2(0, row_h * float(i)), Vector2(w - 24.0, row_h - 6.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 8.0)), CYAN)
		else:
			_module(r, 8.0, Color(1, 1, 1, 0.025), LINE, 1.0)
		var title := ""
		var tag := ""
		var tag_col := MUTE
		var line2 := ""
		var pay := ""
		if i < 3:
			if i >= offers.size():
				continue
			var job: Dictionary = offers[i]
			title = str(job["drop"].name)
			var side := str(job.get("side", "none"))
			tag = Contracts.label(str(job.get("flavour", "mail"))) + ("" if side == "none" else " // " + side.to_upper())
			tag_col = {"law": CYAN, "street": MAGENTA, "spire": AMBER}.get(side, MUTE)
			line2 = "%d m   +%d express" % [int(job["dist"]), int(job["bonus"])]
			pay = "%d CR" % int(job["pay"])
		elif i == 3 and world.combat != null:
			var c: Dictionary = world.combat.ENCOUNTERS[Game.sortie] if Game.sortie >= 0 else world.combat.offer
			if c.is_empty():
				continue
			title = str(c["title"])
			tag = "ACCEPTED" if Game.sortie >= 0 else "AIR COMBAT"
			tag_col = MAGENTA
			line2 = str(c["brief"])
			pay = "%d CR" % (Game.sortie_pay if Game.sortie >= 0 else int(c["pay"]))
		elif i == 4 and world.strays != null:
			var o: Dictionary = world.strays.SITES[Game.pest] if Game.pest >= 0 else world.strays.offer
			if o.is_empty():
				continue
			title = str(o["title"])
			tag = "ACCEPTED" if Game.pest >= 0 else "PEST CONTROL"
			tag_col = GREEN
			line2 = str(o["brief"])
			pay = "%d CR" % (Game.pest_pay if Game.pest >= 0 else int(o["pay"]))
		_t(HEAD, r.position + Vector2(13, 22), title, 16, FG if chosen else Color(FG, 0.85))
		_t(MONO, r.position + Vector2(0, 22), pay, 13, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
		_t(MONO, r.position + Vector2(13, 44), tag, 10, tag_col)
		_t(MONO, r.position + Vector2(13, 66), line2.substr(0, 40), 10, MUTE)
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 50.0), note, 10, AMBER, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[D-PAD] SELECT  [A] TAKE  [B] BACK" if Game.using_pad else "[W/S] SELECT  [E] TAKE  [ESC] BACK")


# --- bank -----------------------------------------------------------------------

func _bank_use(id: String) -> void:
	var moved := 0
	match id:
		"dep_all", "dep100":
			moved = Game.deposit(Game.credits if id == "dep_all" else 100)
			note = "BANKED %d CR" % moved if moved > 0 else "NOTHING TO BANK"
		"wd100", "wd500":
			moved = Game.withdraw(100 if id == "wd100" else 500)
			note = "DREW %d CR" % moved if moved > 0 else "BANK IS EMPTY"
		"debt":
			if Game.debt <= 0:
				note = "NO DEBT"
			else:
				var pay := mini(Game.debt, Game.bank)
				Game.bank -= pay
				Game.debt -= pay
				Game.save_game()
				note = "PAID %d CR OF DEBT" % pay if pay > 0 else "BANK IS EMPTY"
		"fines", "tribute":
			var side := "law" if id == "fines" else "street"
			var cost := Game.pay_heat(side)
			if cost == 0:
				note = "NOTHING OWED"
			elif cost < 0:
				note = "NEED %d CR" % (int(ceil(float(Game.heat[side]))) * Game.FINE_PER_LEVEL)
			else:
				note = ("FINES PAID. HEAT CLEARED. -%d" if side == "law" else "TRIBUTE PAID. -%d") % cost


# --- arms -----------------------------------------------------------------------

## Choose on an ARMS row: buy the gun (it goes straight into the hand), take an owned one in
## hand, or, on the last row, put the practice drones out (or clear them).
func _arm_use() -> void:
	if arm >= Foot.ORDER.size():
		var strays = world.strays if world != null else null
		if strays == null:
			return
		match str(strays.practice()):
			"out": close()
			"cleared": note = "PRACTICE DRONES CLEARED"
			"indoors": note = "GO OUTSIDE FIRST"
			_: note = "NO OPEN AIR IN SIGHT HERE"
		return
	var id: String = Foot.ORDER[arm]
	var gun: Dictionary = Foot.GUNS[id]
	if Game.owns_gun(id):
		Game.hold_gun(id)
		note = "%s IN HAND" % str(gun["label"])
	elif Game.buy_gun(id, int(gun["price"])):
		note = "%s IN HAND" % str(gun["label"])
	else:
		note = "NOT ENOUGH CREDITS"


# --- tips ----------------------------------------------------------------------

## The TIPS app's rows: a learned tip comes back on screen beside the phone; the last two rows
## switch new tips on or off and forget every learned one.
func _tip_row(i: int) -> void:
	var n: int = tips.TIPS.size()
	if i < n:
		var id := str(tips.TIPS[i]["id"])
		if tips.learned(id):
			tips.replay(id)
			note = ""
		else:
			note = "NOT FOUND YET"
	elif i == n:
		Game.tips_on = not Game.tips_on
		Game.save_game()
		note = "NEW TIPS " + ("ON" if Game.tips_on else "OFF")
	else:
		tips.reset_all()
		note = "ALL TIPS WILL SHOW AGAIN"


# --- cheats ---------------------------------------------------------------------

func _cheat(id: String, kind: String) -> void:
	var combat = world.combat if world != null else null
	note = ""
	if kind == "switch":
		Game.cheats[id] = not Game.cheats[id]
		if Game.cheats[id] and combat != null and (id == "ammo" or id == "armour"):
			combat.service_all()
	elif kind == "outfit":   # hero.gd LOOKS: his outfit, head and face
		Game.hero_look = int(id.trim_prefix("outfit"))
		if player != null and player.get("hero") != null and player.hero.has_method("apply_look"):
			player.hero.apply_look(Game.hero_look)
		Game.save_game()
	elif kind == "sky":
		if sky != null:
			sky.set_shader_parameter("style", (int(sky.get_shader_parameter("style")) + 1) % SKIES.size())
	elif kind == "targets":
		if combat != null:
			combat.queue(TARGETS[(TARGETS.find(combat.queued) + 1) % TARGETS.size()])
			note = "THEY APPEAR ONCE YOU FLY ABOVE %d M" % int(combat.QUEUE_ALT) if combat.queued != "" else "TARGETS CLEARED"
	else:
		match id:
			"cr1": Game.credits += 1000
			"cr10": Game.credits += 10000
			"debt": Game.debt = 0
			"vitals":
				Game.hunger = 100.0
				Game.energy = 100.0
			"rank": Game.deliveries += 5
			"die":
				close()
				Game.reprint("test")
			"heat_law":   # heat.gd: Law 2+ while driving brings the patrol cars (patrol.gd)
				Game.add_heat("law", 1.0)
				note = "LAW HEAT %d" % Game.heat_level("law")
			"heat_clear":
				Game.heat = {"law": 0.0, "street": 0.0}
				note = "HEAT CLEARED"
			"enemies":   # three armed people ahead, Clinkers and cops by turns (enemies.gd)
				if world != null and world.get("enemies") != null and player != null and player.vehicle == null:
					var side := "street" if spawn_turn % 2 == 0 else "law"
					spawn_turn += 1
					var n: int = world.enemies.spawn_squad(side, 3, player.global_position, true)
					note = "%d %s AHEAD" % [n, "CLINKERS" if side == "street" else "COPS"]
				else:
					note = "ON FOOT ONLY"
			"cast":   # every named person met, their number known and at least Friend: they show on the MAP
				for who in Game.social["people"]:
					var st: Dictionary = Game.social["people"][who]
					st["met"] = true
					st["number"] = true
					st["bond"] = maxi(int(st["bond"]), 40)
				Game.save_game()
				note = "THE CAST ARE ON THE MAP"
			"jobs":   # every air-combat tier and every pest-control site
				if combat != null:
					for e in combat.ENCOUNTERS:
						Game.sorties_won = maxi(Game.sorties_won, int(e["unlock"]))
					if Game.sortie < 0:
						combat.make_offer()
				var strays = world.strays if world != null else null
				if strays != null:
					for e in strays.SITES:
						Game.pests_won = maxi(Game.pests_won, int(e["unlock"]))
					if Game.pest < 0:
						strays.make_offer()
			"fishkit":
				if world != null:
					world.fishing.give_kit()
			"fishlog":
				if world != null:
					world.fishing.fill_journal()
			"guns":
				var owned: Array = Game.guns["owned"]
				for gun: String in Foot.ORDER:
					if not owned.has(gun):
						owned.append(gun)
				if Game.guns["held"] == "":
					Game.guns["held"] = Foot.ORDER[0]
			"marina":   # marina.gd: onto the pontoons, or the boat at the helm to open water off them
				if world != null and world.get("marina") != null:
					note = world.marina.warp(player)
					if note == "":
						close()
						return
			"marina_flats":   # the Saltflats marina, the same way
				if world != null and world.get("marina_flats") != null:
					note = world.marina_flats.warp(player)
					if note == "":
						close()
						return
			"hangar":   # flats_hangar.gd: on foot beside the HARROW
				note = _warp_hangar()
				if note == "":
					close()
					return
			"bench":   # bench.gd: times frames at a few fixed places, shows and saves the result
				if player == null or player.vehicle != null or world == null or world.indoors(player.global_position):
					note = "ON FOOT AND OUTDOORS ONLY"
				else:
					var main_node = get_tree().root.get_node_or_null("Main")
					var b = preload("res://scripts/bench.gd").new()
					b.main = main_node
					main_node.add_child(b)
					close()
					b.start.call_deferred()
					return
			"warp":
				if not has_waypoint:
					note = "SET A WAYPOINT IN MAP FIRST"
				else:
					_warp()
					return
		if note == "":
			note = "DONE"
	Game.save_game()


## Stands the player at the waypoint: on its own spot if it has a height (the penthouse, the
## summit pad, a drop on a deck), else on the ground there. Block centres (the Spire, a market)
## are buildings or stalls, so those put him on the street corner beside the block.
func _warp() -> void:
	var at := waypoint
	if waypoint_name == "SPIRE" or waypoint_name == "NEAREST MARKET":
		for corner: Vector3 in [Vector3(14, 0, 14), Vector3(-14, 0, 14), Vector3(14, 0, -14), Vector3(-14, 0, -14)]:
			if not is_nan(world.terrain_at(waypoint + corner)):   # a coastal block has corners in the sea
				at = waypoint + corner
				break
	if at.y < 0.5:
		var ground: float = world.ground_at(at)
		at.y = 0.0 if is_nan(ground) else ground
	var car = player.vehicle
	if car != null and car.get("boat") == true:
		# A boat goes to the open water nearest the waypoint (boat_drive.gd `open_water`), never onto the land.
		var water: Vector3 = car.open_water(Vector3(waypoint.x, 0.0, waypoint.z))
		if water == Vector3.INF:
			Game.message.emit("No open water near the waypoint.")
		else:
			car.place(water)
			player.global_position = car.global_position
			player.velocity = Vector3.ZERO
			has_waypoint = false
			if Vector2(water.x - waypoint.x, water.z - waypoint.z).length() > 12.0:
				Game.message.emit("The %s is on the water nearest the waypoint." % car.title)
		close()
		return
	if car != null:
		# At the controls the vehicle goes too, stopped, keeping its heading (the player rides along in it).
		car.global_position = at + Vector3(0, 0.6 if car.flyer and not car.is_on_floor() else 0.3, 0)
		car.speed = 0.0
		car.vel = Vector3.ZERO
		car.velocity = Vector3.ZERO
		car.vy = 0.0
		car.sliding = false
		car.slip = 0.0
		car.drift_points = 0.0
		car.reset_physics_interpolation()
		player.global_position = car.global_position
	else:
		player.global_position = _clear_spot(at) + Vector3(0, 1.2, 0)
	player.velocity = Vector3.ZERO
	has_waypoint = false
	close()


## A spot to stand at by `at`: `at` itself if his body fits there, else the nearest one round it (rings of
## 1.5 to 4.5 m) with a floor up to a metre below it and room for him, so a warp to a drop does not stand
## him on the drop box. Falls back to `at`.
func _clear_spot(at: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = player.body_shape.shape
	q.exclude = [player.get_rid()]
	for r: float in [0.0, 1.5, 2.5, 3.5, 4.5]:
		for i in (1 if r == 0.0 else 8):
			var p := at + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 8.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p - Vector3(0, 1.5, 0), 1, [player.get_rid()]))
			# A floor up to a metre below the spot (a drop's position is its box's middle) and never on top of
			# something standing there.
			if hit.is_empty() or hit["position"].y > at.y + 0.25 or hit["position"].y < at.y - 1.0:
				continue
			p.y = hit["position"].y
			q.transform = Transform3D(Basis(), p + Vector3(0, 1.25, 0))
			if space.intersect_shape(q, 1).is_empty():
				return p
	return at


# --- drawing helpers -----------------------------------------------------------

func _t(font: Font, pos: Vector2, text: String, font_size: int, colour: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, font_size, colour)


## Rectangle with the top-right and bottom-left corners cut off.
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


## Outlined pill; filled when `solid`.
func _pill(pos: Vector2, text: String, colour: Color, solid := false, font_size := 10) -> float:
	var w := MONO.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 10.0
	var r := Rect2(pos, Vector2(w, font_size + 6.0))
	if solid:
		draw_rect(r, colour)
	else:
		draw_rect(r, colour, false, 1.0)
	_t(MONO, pos + Vector2(5, font_size + 1.0), text, font_size, INK if solid else colour)
	return w


## A little car in side view, `w` wide, standing on `at` (its bottom-left corner).
func _car_glyph(at: Vector2, w: float, colour: Color, hole: Color) -> void:
	var k := w / 40.0
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -5) * k, at + Vector2(1, -11) * k, at + Vector2(9, -13) * k, at + Vector2(15, -20) * k,
		at + Vector2(27, -20) * k, at + Vector2(33, -13) * k, at + Vector2(39, -11) * k, at + Vector2(40, -5) * k]), colour)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(13, -13.5) * k, at + Vector2(16.5, -18) * k, at + Vector2(20, -18) * k, at + Vector2(20, -13.5) * k]), hole)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(22, -13.5) * k, at + Vector2(22, -18) * k, at + Vector2(26, -18) * k, at + Vector2(30, -13.5) * k]), hole)
	for x in [10.0, 30.0]:
		var c: Vector2 = at + Vector2(x, -5.0) * k
		draw_circle(c, 5.2 * k, hole)
		draw_circle(c, 3.6 * k, colour)
		draw_circle(c, 1.3 * k, hole)


func _map_glyph(c: Vector2, colour: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(0, 12), c + Vector2(-9, -3), c + Vector2(-6, -11),
		c + Vector2(0, -14), c + Vector2(6, -11), c + Vector2(9, -3), c + Vector2(0, 12)]), colour, 2.0)
	draw_rect(Rect2(c + Vector2(-3, -8), Vector2(6, 6)), colour, false, 2.0)


func _mail_glyph(c: Vector2, colour: Color) -> void:
	draw_rect(Rect2(c + Vector2(-15, -10), Vector2(30, 20)), colour, false, 2.0)
	draw_polyline(PackedVector2Array([c + Vector2(-15, -10), c + Vector2(0, 2), c + Vector2(15, -10)]), colour, 2.0)


func _home_glyph(c: Vector2, colour: Color) -> void:
	draw_polyline(PackedVector2Array([
		c + Vector2(-14, 2), c + Vector2(0, -12), c + Vector2(14, 2),
	]), colour, 2.0)
	draw_rect(Rect2(c + Vector2(-9, 2), Vector2(18, 14)), colour, false, 2.0)
	draw_rect(Rect2(c + Vector2(-3, 8), Vector2(6, 8)), colour)


func _cheat_glyph(c: Vector2, colour: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(4, -14), c + Vector2(-8, 2), c + Vector2(0, 2),
		c + Vector2(-4, 14), c + Vector2(8, -2), c + Vector2(0, -2), c + Vector2(4, -14)]), colour, 2.0)


## A sidearm in side view: slide, grip and trigger guard.
## Three sliders.
func _settings_glyph(c: Vector2, colour: Color) -> void:
	for i in 3:
		var y := c.y - 9.0 + 9.0 * float(i)
		draw_line(Vector2(c.x - 15, y), Vector2(c.x + 15, y), colour, 2.0)
		var k: float = c.x + [-7.0, 6.0, -1.0][i]
		draw_rect(Rect2(k - 3, y - 4, 6, 8), colour)


func _arms_glyph(c: Vector2, colour: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-15, -10), c + Vector2(15, -10), c + Vector2(15, -3), c + Vector2(-15, -3),
		c + Vector2(-15, -10)]), colour, 2.0)
	draw_polyline(PackedVector2Array([c + Vector2(-13, -3), c + Vector2(-16, 12), c + Vector2(-8, 12), c + Vector2(-5, -3)]), colour, 2.0)
	draw_polyline(PackedVector2Array([c + Vector2(-5, 4), c + Vector2(2, 4), c + Vector2(2, -3)]), colour, 2.0)
	draw_rect(Rect2(c + Vector2(9, -13), Vector2(3, 3)), colour)


func _tips_glyph(c: Vector2, colour: Color) -> void:
	draw_colored_polygon(_chamfer(Rect2(c + Vector2(-15, -11), Vector2(30, 22)), 6.0), Color(colour, 0.12))
	var pts := _chamfer(Rect2(c + Vector2(-15, -11), Vector2(30, 22)), 6.0)
	pts.append(pts[0])
	draw_polyline(pts, colour, 2.0)
	draw_rect(Rect2(c + Vector2(-15, -11), Vector2(3, 16)), AMBER)
	draw_line(c + Vector2(-8, -4), c + Vector2(9, -4), colour, 2.0)
	draw_line(c + Vector2(-8, 3), c + Vector2(4, 3), colour, 2.0)


func _jobs_glyph(c: Vector2, colour: Color) -> void:   # a courier's case
	var box := Rect2(c + Vector2(-15, -7), Vector2(30, 19))
	draw_colored_polygon(_chamfer(box, 3.0), Color(colour, 0.12))
	var pts := _chamfer(box, 3.0)
	pts.append(pts[0])
	draw_polyline(pts, colour, 2.0)
	draw_polyline(PackedVector2Array([c + Vector2(-6, -7), c + Vector2(-6, -12), c + Vector2(6, -12), c + Vector2(6, -7)]), colour, 2.0)
	draw_line(c + Vector2(-15, 1), c + Vector2(15, 1), colour, 1.5)
	draw_rect(Rect2(c + Vector2(-3, -1), Vector2(6, 5)), AMBER)


func _bank_glyph(c: Vector2, colour: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(0, -13), c + Vector2(12, 0), c + Vector2(0, 13), c + Vector2(-12, 0), c + Vector2(0, -13)]), colour, 2.0)
	draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), colour, 2.0)


# --- the handset ---------------------------------------------------------------

func _draw() -> void:
	var s := size.y / 960.0
	var eased := 1.0 - pow(1.0 - slide, 3.0)
	var home := Vector2(size.x - (BODY.x + MARGIN.x) * s, size.y - (BODY.y + MARGIN.y) * s)
	var away := Vector2(home.x, size.y + 12.0 * s)
	draw_set_transform(away.lerp(home, eased).round(), 0.0, Vector2(s, s))

	_draw_shell()
	_draw_status()
	if app == "garage":
		_draw_garage()
	elif app == "map":
		_draw_map()
	elif app == "arms":
		_draw_arms()
	elif app == "settings":
		_draw_settings()
	elif app == "cheats":
		_draw_cheats()
	elif app == "tips":
		_draw_tips()
	elif app == "bank":
		_draw_bank()
	elif app == "mail":
		_draw_mail()
	elif app == "jobs":
		_draw_jobs()
	elif app == "fish":
		_draw_fish()
	else:
		_draw_home()

	_draw_glass_top()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- the handset's body ----------------------------------------------------------

## Points round a rectangle with rounded corners, clockwise from the top-left arc, `steps` + 1 a corner.
func _rounded(r: Rect2, rad: float, steps := 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var centres := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad),
		r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for c in 4:
		var a0 := PI + PI / 2.0 * float(c)
		for i in steps + 1:
			var a := a0 + PI / 2.0 * float(i) / float(steps)
			pts.append(centres[c] + Vector2(cos(a), sin(a)) * rad)
	return pts


## Fills a shape with brushed metal: a left-to-right sheen peaking at `peak` (0..1 across `r`),
## a little darker toward the bottom.
func _metal(pts: PackedVector2Array, r: Rect2, dark: Color, light: Color, peak := 0.22) -> void:
	var cols := PackedColorArray()
	for v in pts:
		var u := clampf((v.x - r.position.x) / maxf(1.0, r.size.x), 0.0, 1.0)
		var k := 1.0 - clampf(absf(u - peak) / 0.55, 0.0, 1.0)
		var shade := dark.lerp(light, k * k)
		var down := clampf((v.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)
		cols.append(shade.lerp(dark.darkened(0.35), down * 0.4))
	draw_polygon(pts, cols)


func _outline(pts: PackedVector2Array, colour: Color, width := 1.0) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, colour, width, true)


## A side key: a short metal pill standing proud of the frame by `out` (negative: the left side).
func _side_key(y: float, length: float, out: float) -> void:
	var x := BODY.x - 3.0 if out > 0.0 else -absf(out)
	var r := Rect2(Vector2(x, y), Vector2(absf(out) + 3.0, length))
	var pts := _rounded(r, 2.0, 3)
	_metal(pts, Rect2(Vector2(x - 2.0, y), Vector2(8, length)), METAL, METAL_HI, 0.5)
	_outline(pts, Color(0, 0, 0, 0.5))


## Shadow, keys, titanium frame, bezel and the glass with its wallpaper. The apps draw over it.
func _draw_shell() -> void:
	var body := Rect2(Vector2.ZERO, BODY)
	# A soft shadow in three passes, down and to the right.
	for i in 3:
		var grow := 6.0 - 2.0 * float(i)
		var shadow := Rect2(body.position + Vector2(4, 7), body.size).grow(grow)
		draw_colored_polygon(_rounded(shadow, BODY_R + grow, 6), Color(0, 0, 0, 0.13))
	# Keys: an action key and the volume rocker on the left, the power key on the right.
	_side_key(112.0, 26.0, -3.0)
	_side_key(158.0, 48.0, -3.0)
	_side_key(214.0, 48.0, -3.0)
	_side_key(176.0, 78.0, 3.0)
	# The frame: brushed titanium, a bright inner chamfer, neon from the street on its edges.
	var frame := _rounded(body, BODY_R)
	_metal(frame, body, METAL, METAL_HI)
	_outline(_rounded(body.grow(-2.0), BODY_R - 2.0), Color(1, 1, 1, 0.12), 1.0)
	_outline(frame, Color(0, 0, 0, 0.6), 1.5)
	draw_line(Vector2(1.5, 120), Vector2(1.5, 420), Color(CYAN, 0.45), 1.0, true)
	draw_line(Vector2(BODY.x - 1.5, 300), Vector2(BODY.x - 1.5, 560), Color(MAGENTA, 0.4), 1.0, true)
	# Antenna breaks across the frame, as real handsets have.
	for y: float in [74.0, BODY.y - 74.0]:
		draw_rect(Rect2(0, y, 5, 3), Color(0.08, 0.09, 0.11))
		draw_rect(Rect2(BODY.x - 5, y, 5, 3), Color(0.08, 0.09, 0.11))
	# Bezel: a thin black band round the glass.
	draw_colored_polygon(_rounded(body.grow(-5.0), BODY_R - 5.0), BEZEL)
	# The glass and its wallpaper: night blue at the top, a violet glow toward the bottom.
	var glass := _rounded(SCREEN, GLASS_R)
	var cols := PackedColorArray()
	for v in glass:
		var u := clampf((v.y - SCREEN.position.y) / SCREEN.size.y, 0.0, 1.0)
		cols.append(Color("05070f").lerp(Color("0d0a1f"), u).lerp(Color("1d0c26"), u * u))
	draw_polygon(glass, cols)
	# A faint aurora ribbon low on the wallpaper, under the apps.
	var wave := PackedVector2Array()
	var wave_cols := PackedColorArray()
	for i in 13:
		wave.append(Vector2(SCREEN.position.x + SCREEN.size.x * float(i) / 12.0,
			SCREEN.position.y + 400.0 + sin(float(i) * 0.7) * 26.0))
		wave_cols.append(Color(CYAN, 0.05))
	for i in 13:
		wave.append(Vector2(SCREEN.end.x - SCREEN.size.x * float(i) / 12.0,
			SCREEN.position.y + 470.0 + sin(float(12 - i) * 0.7 + 1.3) * 30.0))
		wave_cols.append(Color(MAGENTA, 0.08))
	draw_polygon(wave, wave_cols)


## Over the apps: the glass's rounded corners, the camera, the home bar, light scanlines, glare.
func _draw_glass_top() -> void:
	# Mask anything an app drew into the rounded corners of the glass.
	var glass := _rounded(SCREEN, GLASS_R)
	var corners := [SCREEN.position, Vector2(SCREEN.end.x, SCREEN.position.y), SCREEN.end,
		Vector2(SCREEN.position.x, SCREEN.end.y)]
	for c in 4:
		var arc := PackedVector2Array([corners[c]])
		for i in 11:
			arc.append(glass[c * 11 + i])
		draw_colored_polygon(arc, BEZEL)
	_outline(glass, Color(0, 0, 0, 0.9), 1.5)
	# Camera capsule, with the lens and a glint.
	var cap := Rect2(Vector2(BODY.x / 2.0 - 34.0, SCREEN.position.y + 8.0), Vector2(68, 19))
	draw_colored_polygon(_rounded(cap, 9.5, 6), Color(0, 0, 0))
	var lens := Vector2(cap.end.x - 11.0, cap.position.y + 9.5)
	draw_circle(lens, 5.0, Color("0c1424"))
	draw_circle(lens, 2.6, Color("16243f"))
	draw_circle(lens + Vector2(-1.2, -1.2), 0.9, Color(CYAN, 0.7))
	draw_circle(Vector2(cap.position.x + 12.0, lens.y), 1.4, Color(0.15, 0.17, 0.2))
	# Home bar.
	draw_colored_polygon(_rounded(Rect2(Vector2(BODY.x / 2.0 - 52.0, SCREEN.end.y - 9.0), Vector2(104, 4)), 2.0, 3),
		Color(FG, 0.55))
	# Fine scanlines, lighter than before so the glass reads as glass, then the glare.
	var g := SCREEN.position.y + 2.0
	while g < SCREEN.end.y:
		draw_line(Vector2(SCREEN.position.x + 4, g), Vector2(SCREEN.end.x - 4, g), Color(0, 0, 0, 0.09))
		g += 3.0
	var o := SCREEN.position
	draw_polygon(PackedVector2Array([o + Vector2(40, 2), o + Vector2(SCREEN.size.x - 30, 2),
		o + Vector2(SCREEN.size.x - 2, 34), o + Vector2(SCREEN.size.x - 2, 230)]),
		PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.0)]))
	draw_line(o + Vector2(GLASS_R, 1.5), o + Vector2(SCREEN.size.x - GLASS_R, 1.5), Color(1, 1, 1, 0.14), 1.0, true)


## The strip along the top of the glass: clock, credits, signal and battery.
func _draw_status() -> void:
	var p := SCREEN.position + Vector2(0, 4)
	_t(HEAD, p + Vector2(30, 19), Game.clock_text(), 14, FG)
	_t(MONO, p + Vector2(76, 19), "%d CR" % Game.credits, 11, AMBER)
	# Signal: four bars, three lit.
	var sx := p.x + SCREEN.size.x - 96.0
	for i in 4:
		var h := 4.0 + 3.0 * float(i)
		draw_rect(Rect2(sx + 5.0 * float(i), p.y + 20.0 - h, 3, h), CYAN if i < 3 else LINE2)
	# Battery: a shell, a nub and the charge (it follows the player's energy).
	var b := Rect2(sx + 30.0, p.y + 9.0, 24, 11)
	draw_rect(b, MUTE, false, 1.0)
	draw_rect(Rect2(b.end.x + 1, b.position.y + 3, 2, 5), MUTE)
	var charge := clampf(Game.energy / 100.0, 0.0, 1.0)
	draw_rect(Rect2(b.position + Vector2(2, 2), Vector2(20.0 * charge, 7)), GREEN if charge > 0.25 else MAGENTA)


func _hints(text: String) -> void:
	var y := SCREEN.end.y - 42.0   # above the home bar
	draw_line(Vector2(SCREEN.position.x + 14, y), Vector2(SCREEN.end.x - 1, y), LINE)
	_t(MONO, Vector2(SCREEN.position.x, y + 19), text, 10, CYAN2, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x)


func _draw_home() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	_t(HEAD, p + Vector2(0, 76), Game.clock_text(), 58, FG, HORIZONTAL_ALIGNMENT_CENTER, w)
	_t(MONO, p + Vector2(0, 100), "DAY %d  //  %s" % [Game.day, Game.rank_title()], 12, CYAN, HORIZONTAL_ALIGNMENT_CENTER, w)
	draw_line(p + Vector2(60, 118), p + Vector2(w - 60, 118), LINE2)
	draw_rect(Rect2(p + Vector2(w / 2.0 - 14, 116.5), Vector2(28, 3)), MAGENTA)

	_t(MONO, p + Vector2(18, 152), "A P P S", 10, CYAN2)
	_t(MONO, p + Vector2(0, 152), "S L I V E R", 10, Color(MUTE, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)   # the handset's name
	var rows := (APPS.size() + 1) / 2
	var tile_h := 112.0 if rows <= 2 else (78.0 if rows == 3 else (62.0 if rows == 4 else 50.0))   # five rows still clear the footer
	var row_gap := 12.0 if rows <= 2 else (6.0 if rows <= 4 else 5.0)
	var tw := (w - 36.0 - 12.0) / 2.0
	for i in APPS.size():
		var live: bool = APPS[i][2]
		var chosen := i == tile
		var r := Rect2(p + Vector2(18.0 + (tw + 12.0) * float(i % 2), 164.0 + (tile_h + row_gap) * float(i / 2)), Vector2(tw, tile_h))
		var edge := LINE
		var fill := Color(1, 1, 1, 0.025)
		if chosen:
			edge = CYAN if live else MUTE
			fill = CYAN_BG if live else Color(PANEL2, 0.9)
		_module(r, 12.0, fill, edge, 2.0 if chosen else 1.0)
		var ink := (CYAN if live else LINE2)
		var compact := tile_h < 60.0   # five rows: glyph on the left, name beside it
		var c := r.position + Vector2(r.size.x / 2.0, 42.0 if tile_h > 90.0 else (28.0 if tile_h > 70.0 else 21.0))
		if compact:
			c = r.position + Vector2(26.0, tile_h / 2.0)
		match str(APPS[i][0]):
			"garage":
				if compact:
					_car_glyph(c + Vector2(-17, 9), 34.0, ink, CYAN_BG if chosen else BG)
				else:
					_car_glyph(c + Vector2(-27, 14), 54.0, ink, CYAN_BG if chosen else BG)
			"map": _map_glyph(c, ink)
			"mail": _mail_glyph(c, ink)
			"homes": _home_glyph(c, ink)
			"arms": _arms_glyph(c, ink)
			"cheats": _cheat_glyph(c, ink)
			"tips": _tips_glyph(c, ink)
			"jobs": _jobs_glyph(c, ink)
			"settings": _settings_glyph(c, ink)
			"fish": _fish_glyph(c, 34.0, "rustscale", ink)
			_: _bank_glyph(c, ink)
		var label_y := 86.0 if tile_h > 90.0 else (tile_h - 22.0 if tile_h > 70.0 else tile_h - 8.0)
		if compact:
			_t(HEAD, r.position + Vector2(48, tile_h / 2.0 + 5.0), str(APPS[i][1]), 13, FG if live else MUTE)
		else:
			_t(HEAD, r.position + Vector2(0, label_y), str(APPS[i][1]), 15, FG if live else MUTE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if tile_h > 90.0:
			if live:
				var count: int = world.cars.size() if world != null else 0
				var sub := "%d VEHICLES" % count if str(APPS[i][0]) == "garage" else "OPEN"
				_t(MONO, r.position + Vector2(0, 102), sub, 9, GREEN, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			else:
				_t(MONO, r.position + Vector2(0, 102), "OFFLINE", 9, Color(MUTE, 0.7), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if chosen:
			draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(3, 22)), edge)

	if rows <= 3:
		if note != "":
			_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 86), note, 12, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, w)
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 60), "TOWERNET  //  3 BARS", 10, LINE2, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif note != "":   # four rows of tiles fill the glass: the note goes in the last row's empty half
		_t(MONO, Vector2(SCREEN.position.x + w / 2.0, SCREEN.end.y - 76), note, 10, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, w / 2.0)
	_hints("[D-PAD] SELECT  [A] OPEN  [B] CLOSE" if Game.using_pad else "[WASD] SELECT  [E] OPEN  [TAB] CLOSE")


func _draw_garage() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	var cars: Array = world.cars if world != null else []
	# Header.
	_car_glyph(p + Vector2(16, 36), 34.0, CYAN, BG)
	_t(HEAD, p + Vector2(60, 34), "GARAGE", 22, FG)
	_t(MONO, p + Vector2(0, 32), "%02d / %02d" % [mini(pick + 1, cars.size()), cars.size()], 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)

	# The list. Where each one is: near, kept in a garage of yours (housing/garages.gd), or left in the street.
	var housing := world.get_node_or_null("Housing") if world != null else null
	var garages = housing.get("garages") if housing != null else null
	var list := p + Vector2(12, 58)
	var from: Vector3 = _here()
	for n in ROWS:
		var i := top + n
		if i >= cars.size():
			break
		var car = cars[i]
		var chosen := i == pick
		var r := Rect2(list + Vector2(0, ROW_H * float(n)), Vector2(w - 34.0, ROW_H - 5.0))
		if chosen:
			_module(r, 9.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 9.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.5), Vector2(r.end.x, r.end.y + 2.5), LINE)
		var title: String = car.title
		_t(HEAD, r.position + Vector2(13, 19), title, 17, FG if chosen else Color(FG, 0.8))
		_t(MONO, r.position + Vector2(13, 35), str(car.spec["kind"]).to_upper(), 10, CYAN if chosen else MUTE)
		if car.flyer:
			var tx := r.position.x + 21.0 + HEAD.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			_pill(Vector2(tx, r.position.y + 5.0), "AIR", MAGENTA, chosen, 9)
		var dist: float = car.global_position.distance_to(from)
		_t(MONO, r.position + Vector2(0, 20), "%d m" % int(dist), 14, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
		var kept: String = garages.where_label(car) if garages != null else ""
		var where := kept if kept != "" else ("NEAR" if dist < 15.0 else "STREET")
		_t(MONO, r.position + Vector2(0, 35), where, 9, CYAN if kept != "" else (GREEN if dist < 15.0 else Color(MUTE, 0.7)),
			HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)

	# Scroll track.
	var track := Rect2(p.x + w - 15.0, list.y, 3, ROW_H * ROWS - 5.0)
	draw_rect(track, LINE)
	if cars.size() > ROWS:
		var span := track.size.y * float(ROWS) / float(cars.size())
		var at := (track.size.y - span) * float(top) / float(cars.size() - ROWS)
		draw_rect(Rect2(track.position + Vector2(0, at), Vector2(3, span)), CYAN)

	# The button.
	var btn := Rect2(SCREEN.position.x + 14.0, SCREEN.end.y - 100.0, w - 28.0, 46)
	_module(btn, 12.0, AMBER, AMBER, 1.0)
	_pill(btn.position + Vector2(12, 14), "A" if Game.using_pad else "E", INK, false, 12)
	_t(HEAD, btn.position + Vector2(40, 30), "SUMMON", 20, INK)
	if pick < cars.size():
		var chosen_title: String = cars[pick].title
		_t(MONO, btn.position + Vector2(0, 29), chosen_title, 12, INK, HORIZONTAL_ALIGNMENT_RIGHT, btn.size.x - 16.0)
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, btn.position.y - 8.0), note, 11, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[A] SUMMON  [D-PAD >] PARK HOME  [B] BACK" if Game.using_pad else "[E] SUMMON  [D] PARK HOME  [ESC] BACK")


## ARMS: the guns carried on foot. One row a gun (name, maker, what it is, magazine) with its
## price, OWNED or IN HAND; then the practice drones.
func _draw_arms() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	var owned: Array = Game.guns["owned"]
	_arms_glyph(p + Vector2(33, 27), CYAN)
	_t(HEAD, p + Vector2(60, 34), "ARMS", 22, FG)
	_t(MONO, p + Vector2(0, 32), "%d / %d OWNED" % [owned.size(), Foot.ORDER.size()], 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)

	var list := p + Vector2(12, 56)
	var shown := mini(ARM_ROWS, Foot.ORDER.size())
	for n in shown:
		var i := arm_top + n
		var id: String = Foot.ORDER[i]
		var gun: Dictionary = Foot.GUNS[id]
		var chosen := i == arm
		var r := Rect2(list + Vector2(0, ARM_H * float(n)), Vector2(w - 34.0, ARM_H - 5.0))
		if chosen:
			_module(r, 9.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 9.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.5), Vector2(r.end.x, r.end.y + 2.5), LINE)
		_t(HEAD, r.position + Vector2(13, 19), str(gun["label"]), 17, FG if chosen else Color(FG, 0.8))
		_t(MONO, r.position + Vector2(13, 33), "%s  //  MAG %d" % [str(gun["maker"]), int(gun["mag"])], 9, CYAN if chosen else MUTE)
		_t(MONO, r.position + Vector2(13, 47), str(gun["blurb"]), 9, Color(FG, 0.75) if chosen else Color(MUTE, 0.8))
		var price := int(gun["price"])
		var tag := "FREE" if price == 0 else "%d CR" % price
		var ink := GREEN if price == 0 else (AMBER if Game.credits >= price else MUTE)
		var solid := false
		if Game.guns["held"] == id:
			tag = "IN HAND"
			ink = GREEN
			solid = true
		elif owned.has(id):
			tag = "OWNED"
			ink = CYAN
		var tw := MONO.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
		_pill(Vector2(r.end.x - tw - 12.0, r.position.y + 6.0), tag, ink, solid, 10)

	# Where the shown rows sit in the whole list.
	var track := Rect2(p.x + w - 15.0, list.y, 3, ARM_H * shown - 5.0)
	draw_rect(track, LINE)
	if Foot.ORDER.size() > ARM_ROWS:
		var span := track.size.y * float(ARM_ROWS) / float(Foot.ORDER.size())
		var at := (track.size.y - span) * float(arm_top) / float(Foot.ORDER.size() - ARM_ROWS)
		draw_rect(Rect2(track.position + Vector2(0, at), Vector2(3, span)), CYAN)

	# The practice row.
	var out: int = world.strays.count("practice") if world != null and world.strays != null else 0
	var last := arm >= Foot.ORDER.size()
	var pr := Rect2(list + Vector2(0, ARM_H * float(shown) + 3.0), Vector2(w - 24.0, ARM_LAST_H - 5.0))
	_module(pr, 9.0, CYAN_BG if last else Color(1, 1, 1, 0.025), CYAN if last else LINE2, 1.5 if last else 1.0)
	if last:
		draw_rect(Rect2(pr.position, Vector2(3, pr.size.y - 9.0)), CYAN)
	_t(HEAD, pr.position + Vector2(13, 18), "PRACTICE DRONES", 15, FG if last else Color(FG, 0.8))
	_t(MONO, pr.position + Vector2(13, 32), "Harmless machines to shoot at. No pay.", 9, CYAN if last else MUTE)
	_t(MONO, pr.position + Vector2(0, 19), "%d OUT" % out if out > 0 else "NONE", 11, GREEN if out > 0 else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, pr.size.x - 12.0)

	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, pr.end.y + 22.0), note, 11, MAGENTA if note.begins_with("NO") or note.begins_with("GO") else AMBER,
			HORIZONTAL_ALIGNMENT_CENTER, w)
	# How the gun is used once the phone is away: the game's own controls, named for the device in use.
	_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 40.0), ("ON FOOT:  %s draw   %s aim   %s fire" % [Game.prompt_key("gun_draw"),
		Game.prompt_key("gun_aim"), Game.prompt_key("gun_fire")]).to_upper(), 9, MUTE, HORIZONTAL_ALIGNMENT_CENTER, w)
	var verb := "USE" if last else ("HOLD" if arm < Foot.ORDER.size() and owned.has(Foot.ORDER[arm]) else "BUY")
	_hints("[D-PAD] SELECT  [A] %s  [B] BACK" % verb if Game.using_pad else "[W/S] SELECT  [E] %s  [ESC] BACK" % verb)


func _draw_tips() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	var list_tips: Array = tips.TIPS if tips != null else []
	var known := 0
	for t: Dictionary in list_tips:
		if Game.tips.has(t["id"]):
			known += 1
	_tips_glyph(p + Vector2(32, 26), CYAN)
	_t(HEAD, p + Vector2(60, 34), "TIPS", 22, FG)
	_t(MONO, p + Vector2(0, 32), "%d / %d FOUND" % [known, list_tips.size()], 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)
	var list := p + Vector2(12, 56)
	var count := list_tips.size() + 2
	for n in TIP_ROWS:
		var i := tip_top + n
		if i >= count:
			break
		var chosen := i == tip_pick
		var r := Rect2(list + Vector2(0, CHEAT_H * float(n)), Vector2(w - 34.0, CHEAT_H - 4.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 8.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.0), Vector2(r.end.x, r.end.y + 2.0), LINE)
		if i < list_tips.size():
			var t: Dictionary = list_tips[i]
			var have := Game.tips.has(t["id"])
			_t(MONO, r.position + Vector2(13, 20), "%02d" % (i + 1), 10, CYAN2 if have else LINE2)
			_t(HEAD, r.position + Vector2(38, 21), str(t["title"]).to_upper() if have else "- - -", 14,
				(FG if chosen else Color(FG, 0.8)) if have else MUTE)
			_t(MONO, r.position + Vector2(0, 20), str(t["tag"]) if have else "LOCKED", 9, (GREEN if have else Color(MUTE, 0.6)),
				HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
		elif i == list_tips.size():
			_t(HEAD, r.position + Vector2(13, 21), "SHOW NEW TIPS", 15, FG if chosen else Color(FG, 0.8))
			_pill(r.position + Vector2(r.size.x - 44.0, 8.0), "ON" if Game.tips_on else "OFF", GREEN if Game.tips_on else MUTE, Game.tips_on, 9)
		else:
			_t(HEAD, r.position + Vector2(13, 21), "RESET ALL TIPS", 15, MAGENTA if chosen else Color(MAGENTA, 0.75))
	var track := Rect2(p.x + w - 15.0, list.y, 3, CHEAT_H * TIP_ROWS - 4.0)
	draw_rect(track, LINE)
	if count > TIP_ROWS:
		var span := track.size.y * float(TIP_ROWS) / float(count)
		var at := (track.size.y - span) * float(tip_top) / float(count - TIP_ROWS)
		draw_rect(Rect2(track.position + Vector2(0, at), Vector2(3, span)), CYAN)
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 50), note, 11, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[D-PAD] SELECT  [A] SHOW  [B] BACK" if Game.using_pad else "[W/S] SELECT  [E] SHOW  [ESC] BACK")


func _draw_settings() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	_settings_glyph(p + Vector2(32, 26), CYAN)
	_t(HEAD, p + Vector2(60, 34), "SETTINGS", 22, FG)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), CYAN)
	var list := p + Vector2(12, 60)
	var rows := Settings.ROWS.size() + 1
	for n in mini(SET_ROWS, rows):
		var i := setting_top + n
		var chosen := i == setting
		var r := Rect2(list + Vector2(0, 52.0 * float(n)), Vector2(w - 24.0, 46.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 8.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.0), Vector2(r.end.x, r.end.y + 2.0), LINE)
		if i == rows - 1:
			_t(HEAD, r.position + Vector2(13, 28), "QUIT TO TITLE", 15, MAGENTA if chosen else Color(MAGENTA, 0.75))
			continue
		var id: String = Settings.ROWS[i][0]
		var kind: String = Settings.ROWS[i][2]
		_t(HEAD, r.position + Vector2(13, 20), str(Settings.ROWS[i][1]), 14, FG if chosen else Color(FG, 0.8))
		if kind == "switch":
			var on := Settings.is_on(id)
			_t(MONO, r.position + Vector2(0, 20), "ON" if on else "OFF", 12, GREEN if on else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
		else:
			var bar := Rect2(r.position + Vector2(13, 29), Vector2(r.size.x - 60.0, 7))
			draw_rect(bar, PANEL2)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * Settings.level(id), bar.size.y)), CYAN if chosen else CYAN2)
			_t(MONO, r.position + Vector2(0, 20), Settings.text(id, kind), 12, FG, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
	if rows > SET_ROWS:   # where the shown rows sit in the whole list (as CHEATS)
		var track := Rect2(p.x + w - 9.0, list.y, 3, 52.0 * SET_ROWS - 6.0)
		draw_rect(track, LINE)
		var span := track.size.y * float(SET_ROWS) / float(rows)
		draw_rect(Rect2(track.position + Vector2(0, (track.size.y - span) * float(setting_top) / float(rows - SET_ROWS)), Vector2(3, span)), CYAN)
	_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 52.0), "MUSIC ON/OFF ANYWHERE: %s" % Game.prompt_key("music_toggle").to_upper(), 10, MUTE, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[D-PAD] SELECT  [<>] ADJUST  [B] BACK" if Game.using_pad else "[W/S] SELECT  [A/D] ADJUST  [ESC] BACK")


func _draw_cheats() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	_cheat_glyph(p + Vector2(32, 26), MAGENTA)
	_t(HEAD, p + Vector2(60, 34), "CHEATS", 22, FG)
	_t(MONO, p + Vector2(0, 32), "TEST KIT", 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)
	var list := p + Vector2(12, 56)
	var queued: String = world.combat.queued if world != null and world.combat != null else ""
	for n in mini(CHEAT_ROWS, CHEATS.size()):
		var i := cheat_top + n
		var chosen := i == cheat
		var r := Rect2(list + Vector2(0, CHEAT_H * float(n)), Vector2(w - 30.0, CHEAT_H - 4.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 8.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.0), Vector2(r.end.x, r.end.y + 2.0), LINE)
		_t(HEAD, r.position + Vector2(13, 20), str(CHEATS[i][1]), 15, FG if chosen else Color(FG, 0.8))
		var state := ""
		var lit := false
		match str(CHEATS[i][2]):
			"switch":
				lit = Game.cheats[CHEATS[i][0]]
				state = "ON" if lit else "OFF"
			"targets":
				lit = queued != ""
				state = queued.to_upper() if lit else "NONE"
			"outfit":
				lit = Game.hero_look == int(str(CHEATS[i][0]).trim_prefix("outfit"))
				state = "WEARING" if lit else ""
			"sky":
				lit = true
				state = SKIES[int(sky.get_shader_parameter("style"))] if sky != null else ""
		if state != "":
			_t(MONO, r.position + Vector2(0, 19), state, 12, GREEN if lit else MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
	if CHEATS.size() > CHEAT_ROWS:   # where the shown rows sit in the whole list
		var track := Rect2(p.x + w - 13.0, list.y, 3, CHEAT_H * CHEAT_ROWS - 4.0)
		draw_rect(track, LINE)
		var span := track.size.y * float(CHEAT_ROWS) / float(CHEATS.size())
		draw_rect(Rect2(track.position + Vector2(0, (track.size.y - span) * float(cheat_top) / float(CHEATS.size() - CHEAT_ROWS)), Vector2(3, span)), CYAN)
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 56.0), note, 10, AMBER, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[D-PAD] SELECT  [A] USE  [B] BACK" if Game.using_pad else "[W/S] SELECT  [E] USE  [ESC] BACK")


## MESSAGES: texts from the cast (Game.social["texts"]: {from, day, minute, text, read}), newest first. A date that
## was set (talk.gd DATE) arrives here with its time and place; looking at a text marks it read.
func _draw_mail() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	_mail_glyph(p + Vector2(32, 26), CYAN)
	_t(HEAD, p + Vector2(60, 34), "MESSAGES", 22, FG)
	var texts: Array = (Game.social.get("texts", []) as Array).duplicate()
	texts.reverse()
	_t(MONO, p + Vector2(0, 32), "%d" % texts.size(), 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)
	if texts.is_empty():
		_t(MONO, p + Vector2(0, 110), "NO MESSAGES", 12, MUTE, HORIZONTAL_ALIGNMENT_CENTER, w)
		_t(MONO, p + Vector2(0, 130), "PEOPLE TEXT YOU ONCE THEY HAVE YOUR NUMBER", 9, Color(MUTE, 0.8), HORIZONTAL_ALIGNMENT_CENTER, w)
	mail_pick = clampi(mail_pick, 0, maxi(0, texts.size() - 1))
	var row_h := 74.0
	var rows := int((SCREEN.size.y - 28.0 - 60.0 - 50.0) / row_h)
	var top := clampi(mail_pick - rows + 1, 0, maxi(0, texts.size() - rows))
	for i in range(top, mini(texts.size(), top + rows)):
		var t: Dictionary = texts[i]
		var chosen := i == mail_pick
		var r := Rect2(p + Vector2(12, 58 + row_h * float(i - top)), Vector2(w - 24.0, row_h - 6.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			t["read"] = true
		else:
			_module(r, 8.0, PANEL, LINE2, 1.0)
		var from := str(Cast.PEOPLE.get(str(t.get("from", "")), {}).get("short", str(t.get("from", "?"))))
		_t(HEAD, r.position + Vector2(12, 18), from, 13, AMBER if not bool(t.get("read", false)) else FG)
		var m := int(t.get("minute", 0))
		_t(MONO, r.position + Vector2(0, 18), "DAY %d  %02d:%02d" % [int(t.get("day", 0)), (m / 60) % 24, m % 60], 9, MUTE,
			HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
		var lines := _wrap_text(str(t.get("text", "")), 10, r.size.x - 24.0)
		for j in mini(3, lines.size()):
			_t(MONO, r.position + Vector2(12, 34 + 13 * j), str(lines[j]), 10, FG if chosen else Color(FG, 0.75))
	_hints("[D-PAD] SELECT  [B] BACK" if Game.using_pad else "[W/S] SELECT  [ESC] BACK")


func _wrap_text(text: String, fs: int, width: float) -> Array:
	var out: Array = []
	var cur := ""
	for word in text.split(" "):
		var t := word if cur == "" else cur + " " + word
		if cur != "" and MONO.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
			out.append(cur)
			cur = word
		else:
			cur = t
	out.append(cur)
	return out


func _draw_bank() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	_bank_glyph(p + Vector2(32, 26), CYAN)
	_t(HEAD, p + Vector2(60, 34), "BANK", 22, FG)
	_t(MONO, p + Vector2(0, 32), "DUSK MUTUAL", 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)
	# Balances: the wallet is at risk (a reprint loses it), the bank is not.
	var b := Rect2(p + Vector2(12, 58), Vector2(w - 24.0, 92))
	_module(b, 10.0, PANEL, LINE2, 1.0)
	_t(MONO, b.position + Vector2(14, 22), "WALLET", 10, MUTE)
	_t(HEAD, b.position + Vector2(14, 48), "%d CR" % Game.credits, 22, AMBER)
	_t(MONO, b.position + Vector2(0, 22), "BANK", 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 14.0)
	_t(HEAD, b.position + Vector2(0, 48), "%d CR" % Game.bank, 22, GREEN, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 14.0)
	var sub := "DEBT %d CR" % Game.debt if Game.debt > 0 else "NO DEBT"
	_t(MONO, b.position + Vector2(14, 74), sub, 10, MAGENTA if Game.debt > 0 else MUTE)
	_t(MONO, b.position + Vector2(0, 74), "WALLET IS LOST ON A REPRINT", 9, Color(MUTE, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 14.0)
	# Actions.
	var list := p + Vector2(12, 160)
	for i in BANK_ROWS.size():
		var chosen := i == bank_row
		var r := Rect2(list + Vector2(0, BANK_H * float(i)), Vector2(w - 24.0, BANK_H - 4.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 8.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.0), Vector2(r.end.x, r.end.y + 2.0), LINE)
		_t(HEAD, r.position + Vector2(13, 19), str(BANK_ROWS[i][1]), 14, FG if chosen else Color(FG, 0.8))
		var amt := 0
		match str(BANK_ROWS[i][0]):
			"dep_all": amt = Game.credits
			"dep100": amt = mini(100, Game.credits)
			"wd100": amt = 100
			"wd500": amt = 500
		var hs := "law" if str(BANK_ROWS[i][0]) == "fines" else ("street" if str(BANK_ROWS[i][0]) == "tribute" else "")
		if hs != "" and float(Game.heat[hs]) > 0.0:
			amt = 0
			_t(MONO, r.position + Vector2(0, 19), "%d CR" % (int(ceil(float(Game.heat[hs]))) * Game.FINE_PER_LEVEL), 10, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
		if amt > 0:
			_t(MONO, r.position + Vector2(0, 19), "FEE %d" % Game.bank_fee(amt), 10, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10.0)
	# Standing: reputation per side as words (GAMEPLAY.md: never numbers).
	var y := list.y + BANK_H * float(BANK_ROWS.size()) + 14.0
	_t(MONO, Vector2(p.x + 18, y), "S T A N D I N G", 10, CYAN2)
	var rep: Dictionary = Game.social.get("rep", {})
	var sides := [["law", "LAW"], ["street", "STREET"], ["spire", "SPIRE"], ["racing", "THE RUN"]]
	for i in sides.size():
		var ry := y + 20.0 + 18.0 * float(i)
		_t(HEAD, Vector2(p.x + 18, ry), str(sides[i][1]), 13, FG)
		_t(MONO, Vector2(p.x, ry), Cast.rep_word(int(rep.get(sides[i][0], 0))).to_upper(), 11, AMBER,
			HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 56.0), note, 10, AMBER, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[D-PAD] SELECT  [A] USE  [B] BACK" if Game.using_pad else "[W/S] SELECT  [E] USE  [ESC] BACK")


# --- fish -----------------------------------------------------------------------

func _fish_count() -> int:
	return FishData.SPECIES.size() if fish_tab == 0 else (Game.fishing["cooler"] as Array).size()


## A fish's side view (fish_mesh.gd's outline), `wide` across, centred on `c`.
func _fish_glyph(c: Vector2, wide: float, id: String, colour: Color) -> void:
	var pts := FishMesh.outline(id)
	var x0 := INF
	var x1 := -INF
	for q in pts:
		x0 = minf(x0, q.x)
		x1 = maxf(x1, q.x)
	var k := wide / maxf(x1 - x0, 0.01)
	var out := PackedVector2Array()
	for q in pts:
		out.append(c + Vector2((q.x - (x0 + x1) * 0.5) * k, q.y * k))
	if Geometry2D.triangulate_polygon(out).size() >= 3:
		draw_colored_polygon(out, colour)


## The FISH app: the journal (every species; the ones not caught yet are dark shapes with a hint of where and
## when) and the cooler (what he carries; choose one to eat it). Left / right swaps the two.
func _draw_fish() -> void:
	var p := SCREEN.position + Vector2(0, 28)
	var w := SCREEN.size.x
	var st: Dictionary = Game.fishing
	var journal: Dictionary = st["journal"]
	var cooler: Array = st["cooler"]
	_fish_glyph(p + Vector2(34, 27), 34.0, "rustscale", CYAN)
	_t(HEAD, p + Vector2(60, 34), "FISH", 22, FG)
	_t(MONO, p + Vector2(0, 32), "%d / %d SPECIES" % [journal.size(), FishData.SPECIES.size()], 11, MUTE, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
	draw_line(p + Vector2(1, 48), p + Vector2(w - 1, 48), LINE2)
	draw_rect(Rect2(p + Vector2(16, 46.5), Vector2(34, 3)), MAGENTA)
	var tabs := ["JOURNAL", "COOLER %d/%d" % [cooler.size(), FishData.COOLER]]
	for i in 2:
		var tr := Rect2(p + Vector2(12.0 + 144.0 * i, 56), Vector2(138, 24))
		_module(tr, 7.0, CYAN_BG if i == fish_tab else Color(1, 1, 1, 0.025), CYAN if i == fish_tab else LINE, 1.5 if i == fish_tab else 1.0)
		_t(HEAD, tr.position + Vector2(0, 17), tabs[i], 13, FG if i == fish_tab else MUTE, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	var list := p + Vector2(12, 88)
	var inks := [MUTE, GREEN, CYAN, AMBER, MAGENTA]
	var count := _fish_count()
	for n in mini(FISH_ROWS, count):
		var i := fish_top + n
		var chosen := i == fish_pick
		var r := Rect2(list + Vector2(0, FISH_ROW * float(n)), Vector2(w - 34.0, FISH_ROW - 4.0))
		if chosen:
			_module(r, 8.0, CYAN_BG, CYAN, 1.5)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y - 8.0)), CYAN)
		else:
			draw_line(Vector2(r.position.x + 6, r.end.y + 2.0), Vector2(r.end.x, r.end.y + 2.0), LINE)
		if fish_tab == 0:
			var s: Dictionary = FishData.SPECIES[i]
			var known := journal.has(s["id"])
			_fish_glyph(r.position + Vector2(34, 17), 46.0, str(s["id"]), inks[int(s["rar"])] if known else LINE2)
			if known:
				var row: Dictionary = journal[s["id"]]
				_t(HEAD, r.position + Vector2(66, 15), str(s["name"]), 14, FG if chosen else Color(FG, 0.85))
				_t(MONO, r.position + Vector2(66, 29), "x%d   BEST %.1f CM" % [int(row.get("count", 0)), float(row.get("best_cm", 0.0))], 9, CYAN if chosen else MUTE)
			else:
				_t(HEAD, r.position + Vector2(66, 15), "? ? ?", 14, MUTE)
				_t(MONO, r.position + Vector2(66, 29), "%s  %s" % [FishData.HABITATS[s["hab"][0]], FishData.TIMES[s["time"]]], 9, Color(MUTE, 0.8))
		else:
			var f: Dictionary = cooler[i]
			var s := FishData.by_id(str(f["id"]))
			var junk := FishData.is_junk(str(f["id"]))
			_fish_glyph(r.position + Vector2(34, 17), 46.0, str(f["id"]), MUTE if junk else inks[int(s["rar"])])
			_t(HEAD, r.position + Vector2(66, 15), str(s["name"]), 14, FG if chosen else Color(FG, 0.85))
			_t(MONO, r.position + Vector2(66, 29), "SCRAP" if junk else "%.1f CM  %.2f KG" % [float(f["cm"]), float(f["kg"])], 9, CYAN if chosen else MUTE)
			_t(MONO, r.position + Vector2(0, 21), "%d CR" % int(f["value"]), 11, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8.0)
	var track := Rect2(p.x + w - 15.0, list.y, 3, FISH_ROW * FISH_ROWS - 4.0)
	draw_rect(track, LINE)
	if count > FISH_ROWS:
		var span := track.size.y * float(FISH_ROWS) / float(count)
		draw_rect(Rect2(track.position + Vector2(0, (track.size.y - span) * float(fish_top) / float(count - FISH_ROWS)), Vector2(3, span)), CYAN)
	# What is known of the chosen one.
	var box := Rect2(list + Vector2(0, FISH_ROW * FISH_ROWS + 4.0), Vector2(w - 24.0, 112))
	_module(box, 9.0, Color(1, 1, 1, 0.025), LINE2, 1.0)
	var lines: Array = []
	if fish_tab == 0 and count > 0:
		var s: Dictionary = FishData.SPECIES[clampi(fish_pick, 0, count - 1)]
		if journal.has(s["id"]):
			var row: Dictionary = journal[s["id"]]
			_t(MONO, box.position + Vector2(10, 16), "%s  //  %s" % [FishData.RARITY[int(s["rar"])], FishData.HABITATS[str(row.get("where", s["hab"][0]))]], 9, inks[int(s["rar"])])
			lines = _fish_wrap(str(s["line"]), box.size.x - 20.0)
			_t(MONO, box.position + Vector2(10, 102), "FIRST: DAY %d, %s   BEST %.2f KG" % [int(row.get("first_day", 1)), str(FishData.TIMES[str(row.get("time", "any"))]).to_lower(), float(row.get("best_kg", 0.0))], 9, MUTE)
		else:
			_t(MONO, box.position + Vector2(10, 16), "NOT CAUGHT YET", 9, MUTE)
			var needs := "Needs the %s or better." % str(FishData.RODS[int(s["rod"])]["name"]).to_lower() if int(s["rod"]) > 1 else "Any rod will do."
			lines = _fish_wrap("%s %s %s" % [FishData.HAB_HINT[s["hab"][0]], needs, "Cast far out." if float(s["far"]) >= 12.0 else ""], box.size.x - 20.0)
	elif fish_tab == 1:
		_t(MONO, box.position + Vector2(10, 16), "CARRIED: %d CR AT ANY TACKLE KIOSK" % (world.fishing.cooler_value() if world != null else 0), 9, AMBER)
		var rod := int(st.get("equip", 0))
		var bait := str(st.get("use_bait", ""))
		lines = ["Rod: %s" % (str(FishData.RODS[rod]["name"]) if rod > 0 else "none. Kiosks stand on the quays."),
			"Hook: %s" % ("%s x%d" % [FishData.BAITS[bait]["name"], int((st["bait"] as Dictionary).get(bait, 0))] if bait != "" else "bare"),
			"Landed %d   lost %d   sold for %d cr" % [int(st.get("caught", 0)), int(st.get("lost", 0)), int(st.get("earned", 0))]]
	for i in mini(lines.size(), 5):
		_t(MONO, box.position + Vector2(10, 34.0 + 14.0 * i), lines[i], 10, Color(FG, 0.8))
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 50.0), note, 10, AMBER, HORIZONTAL_ALIGNMENT_CENTER, w)
	if Game.using_pad:
		_hints("[D-PAD] SELECT  [L/R] TAB%s  [B] BACK" % ("  [A] EAT" if fish_tab == 1 else ""))
	else:
		_hints("[W/S] SELECT  [A/D] TAB%s  [ESC] BACK" % ("  [E] EAT" if fish_tab == 1 else ""))


func _fish_wrap(text: String, width: float) -> Array:
	var lines := []
	var cur := ""
	for word in text.split(" ", false):
		var trial := word if cur == "" else cur + " " + word
		if MONO.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > width and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	return lines


# --- the map --------------------------------------------------------------------

## Where a world position falls on the glass, relative to the map's top-left corner.
func _to_map(x: float, z: float) -> Vector2:
	var k := SCREEN.size.x / _view.z
	return Vector2((x - _view.x) * k, (z - _view.y) * k)


## The window the map should show: the home window while the player and the chosen place are in it, otherwise the
## smallest window (keeping the map's shape) that holds it and them.
func _target_view(fp: Vector3) -> Vector3:
	var tall := MAP_SPAN * MAP_H / SCREEN.size.x
	var home := Rect2(MAP_X0, MAP_Z0, MAP_SPAN, tall)
	var want := home
	for p: Vector3 in [_here(), fp]:
		var q := Vector2(p.x, p.z)
		if not home.grow(-40.0).has_point(q):
			want = want.merge(Rect2(q - Vector2(MAP_MARGIN, MAP_MARGIN), Vector2(MAP_MARGIN, MAP_MARGIN) * 2.0))
			if world.outlands != null:   # the whole of the district it is in
				for d in world.outlands.districts:
					if d.has_method("map_bounds") and d.map_bounds().grow(60.0).has_point(q):
						want = want.merge(d.map_bounds().grow(30.0))
	if want == home:
		return Vector3(MAP_X0, MAP_Z0, MAP_SPAN)
	var span := maxf(want.size.x, want.size.y * SCREEN.size.x / MAP_H)
	var c := want.get_center()
	return Vector3(c.x - span / 2.0, c.y - span * MAP_H / SCREEN.size.x / 2.0, span)


func _in_map(p: Vector2, pad := 0.0) -> bool:
	return _map_rect.grow(pad).has_point(p)


## Draws a world polyline on the map, clipped to it.
func _map_line(pts: PackedVector2Array, o: Vector2, colour: Color, width: float) -> void:
	var piece := PackedVector2Array()
	for k in pts.size() - 1:
		var a := _to_map(pts[k].x, pts[k].y) + o
		var b := _to_map(pts[k + 1].x, pts[k + 1].y) + o
		var seg := _clip(a, b)
		if seg.is_empty():
			if piece.size() > 1:
				draw_polyline(piece, colour, width)
			piece = PackedVector2Array()
			continue
		if piece.is_empty() or piece[piece.size() - 1].distance_to(seg[0]) > 0.01:
			if piece.size() > 1:
				draw_polyline(piece, colour, width)
			piece = PackedVector2Array([seg[0]])
		piece.append(seg[1])
	if piece.size() > 1:
		draw_polyline(piece, colour, width)


## A segment cut to the map's rect (Liang-Barsky): [a, b], or [] when it lies outside.
func _clip(a: Vector2, b: Vector2) -> PackedVector2Array:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var lo := _map_rect.position
	var hi := _map_rect.end
	for e in [[-d.x, a.x - lo.x], [d.x, hi.x - a.x], [-d.y, a.y - lo.y], [d.y, hi.y - a.y]]:
		var pp: float = e[0]
		var q: float = e[1]
		if absf(pp) < 1e-9:
			if q < 0.0:
				return PackedVector2Array()
			continue
		var r := q / pp
		if pp < 0.0:
			t0 = maxf(t0, r)
		else:
			t1 = minf(t1, r)
		if t0 > t1:
			return PackedVector2Array()
	return PackedVector2Array([a + d * t0, a + d * t1])


func _markets() -> Array:
	var stalls = world.island.get("stalls") if world != null else null
	var cells = stalls.get("markets") if stalls != null else null
	return cells if cells != null else []


## The places the map can send you: [{"name", "pos"}], rebuilt on demand (a dozen entries).
func _destinations() -> Array:
	var out: Array = []
	if world == null:
		return [{"name": "HOME", "pos": Vector3.ZERO}]
	out.append({"name": "HOME", "pos": world.APT})
	for r in world.roads.routes:
		if r["spec"].get("climb", false):
			var foot: Vector3 = r["pos"][0]
			out.append({"name": str(r["name"]).to_upper(), "pos": Vector3(foot.x, 0.0, foot.z)})
	if Game.has_parcel and world.target_drop != null:
		out.append({"name": "DROP " + str(world.target_drop.name).to_upper(), "pos": world.target_drop.global_position})
	var spire: Vector2i = world.island.SPIRE
	out.append({"name": "SPIRE", "pos": Vector3(world.block_centre(spire.x), 0.0, world.block_centre(spire.y))})
	if world.heights != null:
		out.append({"name": "HEIGHTS SUMMIT", "pos": world.heights.SUMMIT})
	if world.outlands != null:
		for d in world.outlands.districts:
			if d.has_method("map_marks"):
				out.append_array(d.map_marks())
	if world.get("cast") != null:
		out.append_array(world.cast.marks())   # people you know, where they are now
	if world.get("fishing") != null:
		out.append_array(world.fishing.map_marks())   # the nearest tackle kiosk; tonight's hotspots once he has a rod
	if world.get("marina") != null:
		out.append_array(world.marina.map_marks())
	if world.get("marina_flats") != null:
		out.append_array(world.marina_flats.map_marks())
	var from: Vector3 = _here()
	var best := INF
	var market := Vector3.ZERO
	for c: Vector2i in _markets():
		var at := Vector3(world.block_centre(c.x), 0.0, world.block_centre(c.y))
		if at.distance_to(from) < best:
			best = at.distance_to(from)
			market = at
	if best < INF:
		out.append({"name": "NEAREST MARKET", "pos": market})
	return out


## Cells, road lines and the districts' shapes gathered once, in world metres; the island does not change.
func _build_map() -> void:
	var half: float = world.PITCH / 2.0
	for cell: Vector2i in world.island.land:
		var at := Vector2(world.block_centre(cell.x), world.block_centre(cell.y))
		var kind: String = world.island.zone.get(cell, "ward")
		_cells.append([Rect2(at - Vector2(half, half) + Vector2(2.2, 2.2), Vector2(half, half) * 2.0 - Vector2(4.4, 4.4)),
			ZONE_TINT[kind]])
	for r in world.roads.routes:
		var line := PackedVector2Array()
		var pos: PackedVector3Array = r["pos"]
		for k in range(0, pos.size(), 2):
			line.append(Vector2(pos[k].x, pos[k].z))
		var closed: bool = r["closed"]
		if closed:
			line.append(line[0])
		_roads.append([line, closed, CYAN if closed else AMBER, 2.5 if closed else 2.0])
		if r["spec"].get("climb", false):
			var dir := Vector2(pos[3].x - pos[0].x, pos[3].z - pos[0].z).normalized()
			_feet.append([Vector2(pos[0].x, pos[0].z), dir])
	# The boulevard, the roundabout and the crescent (avenues.gd), and the park as a dark green patch.
	var avenues = world.island.avenues
	var park: Vector2 = avenues.PARK["centre"]
	var pr: float = avenues.PARK["radius"]
	_cells.append([Rect2(park - Vector2(pr, pr), Vector2(pr * 2.0, pr)), Color("1d3b2a")])
	for pts: PackedVector2Array in avenues.map_lines():
		_roads.append([pts, false, MAGENTA, 2.0])
	for av in world.island.blvd.downtown.map_lines():       # downtown's avenues (downtown.gd)
		_roads.append([PackedVector2Array(av[1]), false, MAGENTA, 2.5])
	if world.heights != null:
		# The Heights, shaded by height: lighter higher up.
		var step := 12.0
		for c: Vector3 in world.heights.map_samples(step):
			_cells.append([Rect2(Vector2(c.x, c.z) - Vector2(step, step) / 2.0, Vector2(step, step)),
				Color("1f2b33").lerp(Color("6d6a78"), clampf(c.y / 95.0, 0.0, 1.0))])
	if world.outlands != null:
		for d in world.outlands.districts:
			if not d.has_method("map_shapes"):
				continue
			var shapes: Dictionary = d.map_shapes()
			_polys.append_array(shapes.get("polys", []))
			for l in shapes.get("lines", []):
				_roads.append([l[0], false, l[1], l[2]])
			_labels.append_array(shapes.get("labels", []))


## Where the player is for the GARAGE list and the MAP: inside a garage room or a home (both stand far off the
## island), the street outside its door (housing/homes.gd `street_point`).
## CHEATS: WARP TO HANGAR. On foot only: beside the HARROW in the Saltflats hangar. "" when done, else the reason.
func _warp_hangar() -> String:
	if world == null or world.outlands == null:
		return "NO HANGAR"
	if player.vehicle != null:
		return "GET OUT FIRST"
	for d in world.outlands.districts:
		var h = d.get("hangar")
		if typeof(h) == TYPE_DICTIONARY and not h.is_empty():
			player.global_position = h["warp"]
			player.rotation.y = PI / 2.0
			player.velocity = Vector3.ZERO
			return ""
	return "NO HANGAR"


func _here() -> Vector3:
	if player == null:
		return Vector3.ZERO
	var housing = world.get_node_or_null("Housing") if world != null else null
	if housing != null and housing.has_method("street_point"):
		return housing.street_point(player.global_position)
	return player.global_position


## 8-point compass word for the bearing from the player to `to`.
func _bearing(to: Vector3) -> String:
	var from: Vector3 = _here()
	var a := atan2(to.x - from.x, -(to.z - from.z))
	return COMPASS[posmod(roundi(a / (PI / 4.0)), 8)]


func _arrow(to: Vector3) -> String:
	var flat := to - player.global_position
	flat.y = 0.0
	var ang := (-player.global_transform.basis.z).signed_angle_to(flat, Vector3.UP)
	if absf(ang) < PI / 4.0:
		return "^"
	if ang >= PI / 4.0 and ang < PI * 0.75:
		return "<"
	if ang <= -PI / 4.0 and ang > -PI * 0.75:
		return ">"
	return "v"


## Clears the waypoint once the player, or the vehicle they are in, has reached it
## (level distance, so a raised or rooftop target counts from the street under it).
func _check_arrival() -> void:
	if not has_waypoint or player == null or Game.paused:
		return
	var vehicle = player.vehicle
	var at: Vector3 = player.global_position if vehicle == null else vehicle.global_position
	var reach := ARRIVE_FOOT if vehicle == null else ARRIVE_VEHICLE
	if Vector2(waypoint.x - at.x, waypoint.z - at.z).length() <= reach:
		has_waypoint = false
		Game.message.emit("Arrived: %s." % waypoint_name)


## The HUD line for the waypoint set on the map ("" when there is none).
func waypoint_hint(who: Node3D) -> String:
	if not has_waypoint or who == null:
		return ""
	var to := waypoint - who.global_position
	to.y = 0.0
	return "WAYPOINT > %s  %dm  %s" % [waypoint_name, int(to.length()), _arrow(waypoint)]


## Street names along the main streets (streets.gd `map_lines`): on the longest straight stretch of each line that is
## on the map, turned along it and never upside down, only where the name fits and does not crowd another; the
## minor streets (rank 1) only when the map shows them large enough (STREET_ZOOM pixels a metre).
const STREET_ZOOM := 0.55
const STREET_MAX := 12
var _street_lines: Array = []
func _street_names(o: Vector2, k: float) -> void:
	var st = world.get("streets")
	if st == null:
		return
	if _street_lines.is_empty():
		_street_lines = st.map_lines()
		_street_lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a["rank"] != b["rank"]:
				return a["rank"] < b["rank"]
			if a["len"] != b["len"]:
				return a["len"] > b["len"]
			return str(a["key"]) < str(b["key"]))
	var placed: Array = []      # [centre, half length]
	for rec: Dictionary in _street_lines:
		if placed.size() >= STREET_MAX:
			break
		if int(rec["rank"]) > 0 and k < STREET_ZOOM:
			continue
		var text := str(rec["name"])
		var tw := MONO.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		# The longest run of nearly straight segments on the map.
		var best_a := Vector2.ZERO
		var best_b := Vector2.ZERO
		var best := 0.0
		var run_a := Vector2.ZERO
		var run_b := Vector2.ZERO
		var run_dir := Vector2.ZERO
		for sg: Array in rec["segs"]:
			var a: Vector2 = _to_map(sg[0].x, sg[0].y) + o
			var b: Vector2 = _to_map(sg[1].x, sg[1].y) + o
			if not _map_rect.grow(-6.0).has_point(a) or not _map_rect.grow(-6.0).has_point(b) or a.distance_to(b) < 0.5:
				run_dir = Vector2.ZERO
				continue
			var d := (b - a).normalized()
			if run_dir != Vector2.ZERO and run_b.distance_to(a) < 1.5 and d.dot(run_dir) > 0.98:
				run_b = b
			else:
				run_a = a
				run_b = b
				run_dir = d
			if run_a.distance_to(run_b) > best:
				best = run_a.distance_to(run_b)
				best_a = run_a
				best_b = run_b
		if best < tw + 12.0:
			continue
		var mid := (best_a + best_b) / 2.0
		var crowded := false
		for p in placed:
			if mid.distance_to(p[0]) < (tw / 2.0 + float(p[1])) * 0.7 + 10.0:
				crowded = true
				break
		if crowded:
			continue
		placed.append([mid, tw / 2.0])
		var ang := (best_b - best_a).angle()
		if ang > PI / 2.0:
			ang -= PI
		elif ang < -PI / 2.0:
			ang += PI
		draw_set_transform(mid, ang, Vector2.ONE)
		draw_string_outline(MONO, Vector2(-tw / 2.0, 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color(INK, 0.9))
		draw_string(MONO, Vector2(-tw / 2.0, 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(FG, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_map() -> void:
	if world == null or player == null:
		return
	if _cells.is_empty():
		_build_map()
	var o := SCREEN.position + Vector2(0, 34)
	var w := SCREEN.size.x
	var dests := _destinations()
	focus = clampi(focus, 0, dests.size() - 1)
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 180.0)
	var want := _target_view(dests[focus]["pos"])
	_view = want if not _view_set else _view.lerp(want, 0.18)
	_view_set = true
	_map_rect = Rect2(o, Vector2(w, MAP_H))
	var k := w / _view.z

	# Land, then the roads.
	draw_rect(_map_rect, Color("03060e"))
	var clip_poly := PackedVector2Array([_map_rect.position, Vector2(_map_rect.end.x, _map_rect.position.y), _map_rect.end,
		Vector2(_map_rect.position.x, _map_rect.end.y)])
	for pg in _polys:
		var shape := PackedVector2Array()
		for v: Vector2 in pg[0]:
			shape.append(_to_map(v.x, v.y) + o)
		for piece in Geometry2D.intersect_polygons(shape, clip_poly):
			draw_colored_polygon(piece, pg[1])
	for c in _cells:
		var r := Rect2(_to_map((c[0] as Rect2).position.x, (c[0] as Rect2).position.y) + o, (c[0] as Rect2).size * k)
		if r.size.x < 1.0:
			r = r.grow((1.0 - r.size.x) / 2.0)
		if _map_rect.intersects(r):
			draw_rect(_map_rect.intersection(r), c[1])
	for r in _roads:
		_map_line(r[0], o, Color(INK, 0.9), float(r[3]) + 2.5)
	for r in _roads:
		_map_line(r[0], o, r[2], r[3])
	for f in _feet:
		var at: Vector2 = _to_map(f[0].x, f[0].y) + o
		var d: Vector2 = f[1]
		if _in_map(at, -6.0):
			draw_colored_polygon(PackedVector2Array([at + d * 6.0, at - d * 3.0 + d.orthogonal() * 4.5,
				at - d * 3.0 - d.orthogonal() * 4.5]), AMBER)
	for l in _labels:
		var at: Vector2 = _to_map(l[0].x, l[0].y) + o
		if _in_map(at, -20.0):
			_t(MONO, at + Vector2(-40, 3), l[1], 9, l[2], HORIZONTAL_ALIGNMENT_CENTER, 80)
	_street_names(o, k)

	# Landmarks.
	var home := _to_map(world.APT.x, world.APT.z) + o
	if _in_map(home, -4.0):
		draw_rect(Rect2(home - Vector2(3, 3), Vector2(6, 6)), GREEN)
		_t(MONO, home + Vector2(-60, 3), "HOME", 9, GREEN, HORIZONTAL_ALIGNMENT_RIGHT, 52)
	var spire := _to_map(world.block_centre(world.island.SPIRE.x), world.block_centre(world.island.SPIRE.y)) + o
	if _in_map(spire, -4.0):
		draw_circle(spire, 4.0, MAGENTA)
		_t(MONO, spire + Vector2(-60, 14), "SPIRE", 9, MAGENTA, HORIZONTAL_ALIGNMENT_RIGHT, 52)
	var zig := _to_map(world.block_centre(world.island.ZIGGURAT.x), world.block_centre(world.island.ZIGGURAT.y)) + o
	if _in_map(zig, -5.0):
		draw_rect(Rect2(zig - Vector2(4, 4), Vector2(8, 8)), FG, false, 1.5)
		draw_rect(Rect2(zig - Vector2(1.5, 1.5), Vector2(3, 3)), FG)
		_t(MONO, zig + Vector2(-30, 17), "ARCOLOGY", 9, FG, HORIZONTAL_ALIGNMENT_CENTER, 60)
	var ward := _to_map(-42.0 + 28.0 * 1.5, -42.0 - 14.0) + o
	if _in_map(ward, -20.0):
		_t(MONO, ward + Vector2(-30, -2), "TALLOW WARD", 9, CYAN, HORIZONTAL_ALIGNMENT_CENTER, 60)
	if world.heights != null:
		var top := _to_map(world.heights.SUMMIT.x, world.heights.SUMMIT.z) + o
		if _in_map(top, -10.0):
			draw_colored_polygon(PackedVector2Array([top + Vector2(-4, 3), top + Vector2(0, -4), top + Vector2(4, 3)]), FG)
			_t(MONO, top + Vector2(-30, -8), "THE HEIGHTS", 9, FG, HORIZONTAL_ALIGNMENT_CENTER, 60)
	for c: Vector2i in _markets():
		var m := _to_map(world.block_centre(c.x), world.block_centre(c.y)) + o
		if _in_map(m, -5.0):
			draw_colored_polygon(PackedVector2Array([m + Vector2(-4, 3), m + Vector2(0, -4), m + Vector2(4, 3)]), AMBER)
			draw_line(m + Vector2(-4, 3), m + Vector2(4, 3), AMBER, 2.0)

	# Drops, the parcel target, vehicles.
	for d: Node3D in world.drop_points:
		var dm := _to_map(d.global_position.x, d.global_position.z) + o
		if _in_map(dm, -2.0):
			draw_circle(dm, 1.8, MUTE)
	if Game.has_parcel and world.target_drop != null:
		var t := _to_map(world.target_drop.global_position.x, world.target_drop.global_position.z) + o
		var rr := 5.0 + 2.0 * pulse
		if _in_map(t, -rr):
			draw_colored_polygon(PackedVector2Array([t + Vector2(0, -rr), t + Vector2(rr, 0), t + Vector2(0, rr), t + Vector2(-rr, 0)]), AMBER)
	if world.get("cast") != null:   # people you know: an amber dot in a light rim, dark while they sleep
		for m in world.cast.marks():
			var at: Vector3 = m["pos"]
			var pm := _to_map(at.x, at.z) + o
			if _in_map(pm, -4.0):
				draw_circle(pm, 4.6, FG)   # a light rim so they stand out from the amber drop points
				draw_circle(pm, 3.2, BG if m["away"] else AMBER)
	for car in world.cars:
		var v := _to_map(car.global_position.x, car.global_position.z) + o
		if _in_map(v, -2.0):
			draw_rect(Rect2(v - Vector2(1.5, 1.5), Vector2(3, 3)), MAGENTA if car.flyer else FG)

	# Waypoint and focus rings.
	if has_waypoint:
		var wp := _to_map(waypoint.x, waypoint.z) + o
		if _in_map(wp, -11.0):
			draw_arc(wp, 7.0, 0.0, TAU, 20, MAGENTA, 2.0)
			draw_line(wp - Vector2(0, 11), wp + Vector2(0, 11), MAGENTA, 1.0)
	var fd: Dictionary = dests[focus]
	var fp: Vector3 = fd["pos"]
	var fm := _to_map(fp.x, fp.z) + o
	if _in_map(fm, -11.0):
		draw_arc(fm, 9.0 + 2.0 * pulse, 0.0, TAU, 24, CYAN, 2.0)

	# The player, an arrow facing the way he faces.
	var here := _here()
	var pm := _to_map(here.x, here.z) + o
	var fwd := -player.global_transform.basis.z
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	if _in_map(pm, -8.0):
		draw_colored_polygon(PackedVector2Array([pm + f2 * 8.0, pm - f2 * 5.0 + f2.orthogonal() * 5.0, pm - f2 * 2.0,
			pm - f2 * 5.0 - f2.orthogonal() * 5.0]), Color("ffffff"))

	# Frame, compass and scale bar.
	draw_rect(Rect2(o, Vector2(w, MAP_H)), LINE2, false, 1.0)
	var n := o + Vector2(w - 16, 16)
	draw_line(n + Vector2(0, 12), n + Vector2(0, -2), FG, 1.5)
	_t(MONO, n + Vector2(-8, -4), "N", 10, FG, HORIZONTAL_ALIGNMENT_CENTER, 16)
	var metres := 100.0 if 100.0 * k >= 24.0 else 500.0
	var bar := metres * k
	var by := o.y + MAP_H - 10.0
	draw_line(Vector2(o.x + 8, by), Vector2(o.x + 8 + bar, by), FG, 2.0)
	_t(MONO, Vector2(o.x + 14 + bar, by + 3), "%d m" % int(metres), 9, FG)

	# The focused place, then the list.
	var y := o.y + MAP_H + 4.0
	var to := fp - _here()
	to.y = 0.0
	_t(HEAD, Vector2(o.x + 14, y + 17), str(fd["name"]), 15, CYAN)
	_t(MONO, Vector2(o.x, y + 16), "%d m  %s" % [int(to.length()), _bearing(fp)], 12, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, w - 14.0)
	y += 26.0
	# Its address (streets.gd): the waypoint's once it is set on this place.
	var st = world.get("streets")
	var addr: String = st.address_of(fp) if st != null else ""
	if addr != "":
		_t(MONO, Vector2(o.x + 14, y + 6), addr, 10, MAGENTA if has_waypoint and waypoint_name == str(fd["name"]) else MUTE, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0)
		y += 14.0
	# The list scrolls to keep the chosen row in view, above the hint line.
	var fit := maxi(1, int((SCREEN.end.y - 46.0 - y) / MAP_ROW))
	var first := clampi(focus - fit + 2, 0, maxi(0, dests.size() - fit))
	for i in range(first, mini(dests.size(), first + fit)):
		var r := Rect2(o.x + 12, y + MAP_ROW * float(i - first), w - 24.0, MAP_ROW - 2.0)
		var chosen := i == focus
		if chosen:
			draw_rect(r, CYAN_BG)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y)), CYAN)
		var dn: String = dests[i]["name"]
		_t(MONO, r.position + Vector2(10, 12), dn, 10, FG if chosen else MUTE)
		if has_waypoint and waypoint_name == dn:
			_pill(Vector2(r.end.x - 52, r.position.y), "WAYPOINT", MAGENTA, false, 8)
	if note != "":
		_t(MONO, Vector2(SCREEN.position.x, SCREEN.end.y - 56), note, 11, MAGENTA, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hints("[D-PAD] SELECT  [A] WAYPOINT  [B] BACK" if Game.using_pad else "[W/S] SELECT  [E] WAYPOINT  [ESC] BACK")
