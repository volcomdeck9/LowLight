extends Node
## Autoload "Game": player stats, clock, economy and saving.

signal message(text: String)

const SAVE_PATH := "user://save.json"
const RENT := 40
const FOOD_COST := 12
const HOME_FOOD_COST := 6      # eating from your own fridge is cheaper than the stall
const LEASE_TOTAL := 4000      # buy the penthouse outright and the nightly rent stops
const LEASE_STEP := 250
## Courier ranks: [deliveries needed, title]. Each rank adds 15% to every fee.
const RANKS := [[0, "RUNNER"], [4, "COURIER"], [10, "PILOT"], [20, "FIXER"], [35, "LEGEND"]]
const EVICT_DEBT := 200
const MINUTES_PER_SECOND := 2.0  # a 19-hour waking day lasts about 9.5 real minutes
const WAKE_MINUTE := 7.0 * 60.0
const PASS_OUT_MINUTE := 26.0 * 60.0  # 02:00

var credits := 60
var debt := 0
var day := 1
var minutes := WAKE_MINUTE
var hunger := 100.0
var energy := 100.0
var deliveries := 0
var best_drift := 0   # best single drift this session (not saved)

var lease_paid := 0

var has_parcel := false
var parcel_pay := 0
var parcel_bonus := 0     # extra paid if the parcel arrives before the express clock runs out
var parcel_clock := 0.0   # seconds left on the express clock
var paused := false


func _ready() -> void:
	_setup_input()
	load_game()


func _setup_input() -> void:
	var keys := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
		"jump": KEY_SPACE,
		"interact": KEY_E,
		"camera": KEY_C,
		"phone": KEY_TAB,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		InputMap.action_add_event(action, ev)


func _process(delta: float) -> void:
	if paused:
		return
	minutes += delta * MINUTES_PER_SECOND
	hunger = maxf(0.0, hunger - delta * 0.12)
	energy = maxf(0.0, energy - delta * 0.10)
	if has_parcel and parcel_clock > 0.0:
		parcel_clock = maxf(0.0, parcel_clock - delta)
		if parcel_clock == 0.0:
			message.emit("Express window missed. Standard fee only.")
	if minutes >= PASS_OUT_MINUTE:
		message.emit("You pass out in the street.")
		sleep(true)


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
	return 1.0 + 0.15 * rank()


func owns_home() -> bool:
	return lease_paid >= LEASE_TOTAL


## `express` is how many seconds the bonus stays on offer.
func take_parcel(pay: int, bonus := 0, express := 0.0) -> void:
	has_parcel = true
	parcel_pay = pay
	parcel_bonus = bonus
	parcel_clock = express


func deliver_parcel() -> void:
	var before := rank()
	var total := parcel_pay + (parcel_bonus if parcel_clock > 0.0 else 0)
	credits += total
	deliveries += 1
	has_parcel = false
	if parcel_clock > 0.0 and parcel_bonus > 0:
		message.emit("Delivered on the express clock. +%d cr" % total)
	else:
		message.emit("Delivered. +%d cr" % total)
	if rank() > before:
		message.emit("Rank up: %s. Fees +15%%." % rank_title())
	parcel_pay = 0
	parcel_bonus = 0
	parcel_clock = 0.0
	save_game()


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


func sleep(passed_out := false) -> void:
	day += 1
	minutes = WAKE_MINUTE + (180.0 if passed_out else 0.0)
	energy = 60.0 if passed_out else 100.0
	hunger = maxf(0.0, hunger - 20.0)
	has_parcel = false
	parcel_pay = 0

	parcel_bonus = 0
	parcel_clock = 0.0

	var note := ""
	if owns_home():
		note = "No rent due. The place is yours."
	elif credits >= RENT:
		credits -= RENT
		note = "Rent paid. -%d cr" % RENT
	else:
		debt += RENT - credits
		credits = 0
		note = "Rent short. Debt is now %d cr" % debt
	if debt > 0 and credits > 0:
		var pay := mini(credits, debt)
		credits -= pay
		debt -= pay

	if debt >= EVICT_DEBT:
		reset_game()
		message.emit("Evicted. The city spits you back out at day 1.")
	else:
		message.emit("Day %d. %s" % [day, note])
	save_game()


func reset_game() -> void:
	credits = 60
	debt = 0
	day = 1
	minutes = WAKE_MINUTE
	hunger = 100.0
	energy = 100.0
	deliveries = 0
	lease_paid = 0
	has_parcel = false
	parcel_pay = 0
	parcel_bonus = 0
	parcel_clock = 0.0


func save_game() -> void:
	var data := {
		"credits": credits, "debt": debt, "day": day, "minutes": minutes,
		"hunger": hunger, "energy": energy, "deliveries": deliveries, "lease_paid": lease_paid,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	credits = int(data.get("credits", credits))
	debt = int(data.get("debt", debt))
	day = int(data.get("day", day))
	minutes = float(data.get("minutes", minutes))
	hunger = float(data.get("hunger", hunger))
	energy = float(data.get("energy", energy))
	deliveries = int(data.get("deliveries", deliveries))
	lease_paid = int(data.get("lease_paid", lease_paid))
