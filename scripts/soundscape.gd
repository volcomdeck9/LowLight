extends RefCounted
## The city's sound and the player's own: read from the world a few times a second and
## crossfaded (audio.gd eases every loop), never changing anything. audio.gd calls `tick`.
##
## - ambience: rain (soft outdoors, drumming on a vehicle's roof in machines.gd, muffled
##   indoors, gone under the Crown's deck but dripping there), thunder after the sky's
##   lightning, wind that grows with height, the city's drone thickening downtown, the sea at
##   the coast, and positional sources at the nearest of each kind: neon (the ward's sign
##   lights), steam vents, night markets, noodle counters, holograms, the dam. Under the deck
##   there is a ventilation hum. To add a zone: a key in LOOPS, its level in `_zones`.
## - on foot: footsteps on the walk and run clips' heel strikes (wet pavement, floor, metal),
##   jump and landing, the lift and tube (a jump in position), using things.
## - the interface: phone, computer, poker and the housing board, by watching their state;
##   Game.message picks a sound from MESSAGES (a toast blip if none fits).
## - the world filter: muffled indoors, under the deck, in a cockpit, ducked while paused.

const ZONE_EVERY := 0.2           # s between looks at the surroundings
const LIGHTNING_SLOT := 7.0       # sky.gdshader and post.gdshader: a possible strike every 7 s...
const LIGHTNING_ODDS := 0.55      # ...when the slot's hash is over this
const TIME_WRAP := 3600.0         # the shaders' TIME rolls over here (rendering/limits/time)
const DAM := Vector3(-600.0, 30.0, -113.0)
const SEA_RADII := [30.0, 70.0]
const CITY := {"core": 1.0, "ward": 0.8, "mid": 0.7, "dock": 0.5}   # the drone per district
## Heel strikes as a share of each clip (measured from models/hero.scn's foot bones).
const STEPS := {"walk": [0.33, 0.8], "run": [0.37, 0.84]}
## Message text -> sound; the first entry the text contains wins. "" means another part of
## the audio already answers it (sleep, mode switches, crashes).
const MESSAGES := [
	["Rank up", "rank_up"], ["Delivered", "deliver"], ["Parcel for", "pickup"],
	["Fly an aircraft to the marker", "contract"], ["Contract paid", "win"], ["All targets down", "win"],
	["Contract failed", "fail"], ["Express window missed", "fail"], ["Instalment paid", "lease"],
	["Lease bought out", "rank_up"], ["Not enough", "ui_error"], ["An instalment is", "ui_error"],
	["Missiles spent", "ui_error"], ["Climb clear", "ui_error"], ["Land and stop", "ui_error"],
	["You already", "ui_error"], ["Nothing for this", "ui_error"], ["No room", "ui_error"], ["No street", "ui_error"],
	["Arrived:", "waypoint"], ["Hot noodles", "eat"], ["Leftovers", "eat"], ["Rearmed", "repair"],
	["Towed home", "repair"], ["delivered to", "pickup"], ["DRIFT", "splash"],
	["Hull breached", ""], ["Hard impact", ""], ["JET MODE", ""], ["HOVER MODE", ""], ["Day ", ""],
	["You pass out", ""], ["Evicted", "fail"],
]
const MUFFLE_INDOORS := 650.0     # Hz: the city through the penthouse glass
const MUFFLE_DECK := 4500.0       # under the Crown's deck
const MUFFLE_COCKPIT := 7000.0
const MUFFLE_PAUSED := 900.0
const DUCK_PAUSED := -9.0         # dB on the world while a menu is up

var a                             # audio.gd
var w                             # the world
var levels := {}                  # zone loop key -> level, refreshed every ZONE_EVERY
var places := {}                  # positional zone key -> where it sounds from
var neon: Array = []              # where the fixed sources are, gathered once
var markets: Array = []
var counters: Array = []
var holos: Array = []
var vents: Array = []             # the steam vents puffing now (vfx), refreshed with the zones

var _zone_clock := 0.0
var _slot := -1
var _last_pos := Vector3.INF
var _was_floor := true
var _fall := 0.0
var _clip := ""
var _phase := 0.0
var _phone_open := false
var _phone_state := Vector4i.ZERO # app, tile, pick, focus as numbers
var _phone_note := ""
var _pc_open := false
var _pc_mode := ""
var _pc_state := Vector4i.ZERO    # pick, bet, poker state, held cards as bits
var _pc_note := ""
var _settings := -1.0
var _board := false
var _credits := 0
var _express := -1
var _f32 := PackedFloat32Array([0.0])


func setup(audio, world) -> void:
	a = audio
	w = world
	neon = w.light_pos.slice(0, w.SIGN_LIGHTS)
	for cell in w.island.stalls.markets:
		markets.append(w.island._centre_of(cell) + Vector3(0.0, 1.5, 0.0))
	for c in w.island.stalls.counters:
		counters.append((c as Node3D).global_position)
	if w.vfx != null:
		for h in w.vfx.holos:
			holos.append((h as Node3D).global_position)
	Game.message.connect(_on_message)
	Game.slept.connect(func(_out: bool) -> void: a.play("sleep"))
	_credits = Game.credits


func tick(delta: float) -> void:
	var p = w.player
	if p == null:
		return
	_zone_clock -= delta
	if _zone_clock <= 0.0:
		_zone_clock = ZONE_EVERY
		_zones(p)
		for k in levels:
			a.set_loop(k, k, levels[k], 1.0, places.get(k))
	_thunder()
	_foot(p, delta)
	_interface()


## True where the Crown's deck roofs the street (the same test as vfx.gd's, which may be off).
func sheltered(at: Vector3) -> bool:
	var upper = w.island.upper
	return at.y < upper.DECK - 0.5 and upper.raised(at)


# --- where the player is ---------------------------------------------------------------------

func _zones(p) -> void:
	var body: Vector3 = p.vehicle.global_position if p.vehicle != null else p.global_position
	var ear: Vector3 = a.ear()
	var inside: bool = w.indoors(body)
	var under := not inside and sheltered(body)
	var below: float = w.ground_at(body)
	if is_nan(below):
		below = w.island.SEA_Y
	var height := maxf(body.y - below, 0.0)
	var driving: bool = p.vehicle != null

	# The world filter and duck: menus, rooms, the deck, a cockpit.
	var muffle: float = a.OPEN
	if inside:
		muffle = MUFFLE_INDOORS
	elif under:
		muffle = MUFFLE_DECK
	elif driving and p.vehicle.in_cockpit:
		muffle = MUFFLE_COCKPIT
	if Game.paused:
		muffle = minf(muffle, MUFFLE_PAUSED)
	a.muffle_world(muffle)
	a.duck_world(DUCK_PAUSED if Game.paused else 0.0)

	levels[&"rain"] = 0.25 if under else (0.5 if inside else (0.55 if driving else 1.0))
	levels[&"drip"] = 1.0 if under else 0.0
	levels[&"vent"] = 1.0 if under else 0.0
	levels[&"wind"] = 0.15 if inside else clampf((height - 10.0) / 100.0, 0.0, 0.7) * (0.0 if driving else 1.0)
	levels[&"city_hum"] = _city(body, height) * (0.6 if inside else 1.0)
	levels[&"sea"] = _sea(body, height) * (0.5 if inside else 1.0)
	vents.clear()
	if w.vfx != null:
		for e in w.vfx.steam.active:
			vents.append(e["pos"])
	_nearest(&"neon", ear, neon, 18.0)
	_nearest(&"steam", ear, vents, 30.0)
	_nearest(&"market", ear, markets, 70.0)
	_nearest(&"sizzle", ear, counters, 22.0)
	_nearest(&"holo", ear, holos, 70.0)
	levels[&"dam"] = 1.0 if DAM.distance_to(ear) < 350.0 else 0.0
	places[&"dam"] = DAM


## The city's drone: thick downtown, thinner in housing and at the docks, faint at sea and on
## the Heights; a little stronger from above, where the whole city is heard at once.
func _city(at: Vector3, height: float) -> float:
	var zone: String = w.island.zone.get(w.cell_at(at), "")
	var level: float = CITY.get(zone, 0.25)
	return clampf(level + height / 300.0, 0.0, 1.0)


## Share of water round the player (sampled on two rings), fading with height.
func _sea(at: Vector3, height: float) -> float:
	var wet := 0
	var all := 0
	for r in SEA_RADII:
		for k in 8:
			var probe := at + Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0)) * float(r)
			all += 1
			if is_nan(float(w.terrain_at(probe))):
				wet += 1
	return float(wet) / float(all) * clampf(1.0 - height / 150.0, 0.0, 1.0)


## Puts the positional zone `key` at the nearest of `points` within `reach`, or silences it.
func _nearest(key: StringName, ear: Vector3, points: Array, reach: float) -> void:
	var best := Vector3.INF
	var best_d := reach
	for q in points:
		var d := (q as Vector3).distance_to(ear)
		if d < best_d:
			best_d = d
			best = q
	levels[key] = 0.0 if best == Vector3.INF else 1.0
	if best != Vector3.INF:
		places[key] = best


# --- thunder ----------------------------------------------------------------------------------

## The sky's lightning (sky.gdshader) strikes at the start of a 7 s slot whose hash is over
## the odds; the thunder follows a slot-dependent 1 to 4 s later. The hash is redone in
## 32-bit floats as the GPU does it, and TIME is taken as the time since the engine started,
## which is what the renderer counts; both are close, not exact, so the thunder is a lag
## behind the flash by design.
func _thunder() -> void:
	var t := fposmod(Time.get_ticks_usec() / 1000000.0, TIME_WRAP)
	var slot := int(floor(t / LIGHTNING_SLOT))
	if slot == _slot:
		return
	_slot = slot
	if _hash(float(slot), 4.0) < LIGHTNING_ODDS:
		return
	var far := _hash(float(slot), 1.0)
	a.play_later(1.0 + 3.0 * far, "thunder", null, -6.0 * far)


func _hash(x: float, y: float) -> float:
	var d := _single(_single(x * 127.1) + _single(y * 311.7))
	var s := _single(_single(sin(d)) * 43758.5453)
	return s - floorf(s)


func _single(x: float) -> float:
	_f32[0] = x
	return _f32[0]


# --- on foot ------------------------------------------------------------------------------------

func _foot(p, delta: float) -> void:
	var here: Vector3 = p.global_position
	if p.vehicle != null or Game.paused:
		_last_pos = here
		_was_floor = true
		return
	# The lift and the tube move the player in one step.
	if _last_pos != Vector3.INF and here.distance_to(_last_pos) > 6.0:
		a.play("lift")
	_last_pos = here
	if Input.is_action_just_pressed("interact") and p.focus != null:
		a.play("use")
	var floor: bool = p.is_on_floor()
	if not floor:
		_fall = minf(_fall, p.velocity.y)
	elif not _was_floor and _fall < -3.0:
		a.play("land_foot", null, clampf(-_fall / 8.0, 0.3, 1.0) * 6.0 - 6.0)
	if floor:
		_fall = 0.0
	_was_floor = floor
	var hero = p.hero
	if hero == null:
		return
	var clip: String = hero.clip
	if clip == "jump" and _clip != "jump":
		a.play("jump")
	if floor and STEPS.has(clip) and hero.anim.current_animation_length > 0.0:
		var phase: float = hero.anim.current_animation_position / hero.anim.current_animation_length
		if clip == _clip:
			for s in STEPS[clip]:
				if _crossed(_phase, phase, float(s)):
					_step(p, clip == "run")
		_phase = phase
	_clip = clip


## True if going from phase `from` to `to` (wrapping at 1) passed `mark`.
func _crossed(from: float, to: float, mark: float) -> bool:
	if to >= from:
		return from < mark and mark <= to
	return mark > from or mark <= to


func _step(p, running: bool) -> void:
	var at: Vector3 = p.global_position
	var kind := "step_wet"
	if w.indoors(at):
		kind = "step_floor"
	elif sheltered(at):
		kind = "step_floor"
	elif w.island.upper.on_deck(at) or at.y > 20.0:
		kind = "step_metal"       # the Crown's deck, tower pads, the penthouse balcony
	a.play(kind, null, 2.0 if running else 0.0)


# --- the interface --------------------------------------------------------------------------------

func _interface() -> void:
	var main = a.ui_host
	if main == null:
		return
	_phone(main.phone)
	_computer(main.computer)
	_housing(main.housing)
	_courier()


func _phone(phone) -> void:
	if phone.is_open != _phone_open:
		_phone_open = phone.is_open
		a.play("ui_up" if _phone_open else "ui_down")
	if not _phone_open:
		return
	var state := Vector4i(0 if phone.app == "home" else 1, phone.tile, phone.pick, phone.focus)
	if state != _phone_state:
		if state.x != _phone_state.x:
			a.play("ui_select" if state.x == 1 else "ui_back")
		else:
			a.play("ui_move")
		_phone_state = state
	if phone.note != _phone_note:
		_phone_note = phone.note
		if _phone_note != "":
			a.play("ui_error")


func _computer(pc) -> void:
	if pc.visible != _pc_open:
		_pc_open = pc.visible
		a.play("pc_boot" if _pc_open else "ui_down")
		_pc_mode = pc.mode
	a.set_loop(&"pc_hum", "pc_hum", 1.0 if _pc_open else 0.0)
	if not _pc_open:
		return
	if pc.mode != _pc_mode:
		_pc_mode = pc.mode
		a.play("pc_module")
	var poker = pc.poker
	var held := 0
	for i in poker.held.size():
		if poker.held[i]:
			held |= 1 << i
	var stage: int = ["bet", "hold", "result"].find(poker.state)
	var state := Vector4i(pc.pick, pc.bet_index, stage, held)
	if state != _pc_state:
		if state.z != _pc_state.z:
			if state.z == 1:
				a.play("deal")
			elif state.z == 2:
				a.play("flip")
				a.play_later(0.25, "win" if poker.outcome >= 0 else "lose")
		elif state.w != _pc_state.w:
			a.play("flip")
		else:
			a.play("ui_move")
		_pc_state = state
	if pc.note != _pc_note:
		_pc_note = pc.note
		if _pc_note != "":
			a.play("ui_error")
	var settings := float(int(Game.invert_y) + 2 * int(Game.flight_assist))
	for k in Game.audio:
		settings = settings * 7.0 + float(Game.audio[k])
	if settings != _settings:
		if _settings >= 0.0:
			a.play("ui_select")
		_settings = settings


func _housing(housing) -> void:
	var open: bool = housing != null and housing.blocking()
	if open != _board:
		_board = open
		a.play("ui_up" if open else "ui_down")
	if open and Game.credits < _credits:
		a.play("buy")
	_credits = Game.credits


## The express clock's last ten seconds tick.
func _courier() -> void:
	var left := int(ceil(Game.parcel_clock)) if Game.has_parcel and Game.parcel_clock > 0.0 else -1
	if left != _express and left > 0 and left <= 10:
		a.play("tick", null, 0.0, 1.0 if left > 3 else 1.25)
	_express = left


func _on_message(text: String) -> void:
	for m in MESSAGES:
		if text.contains(m[0]):
			if m[1] != "":
				a.play(m[1])
			return
	a.play("toast")
