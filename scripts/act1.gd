extends Node3D
## Act 1, THE CATCH (GAMEPLAY.md "People and interactions"): the story's first act as a small state machine.
## NEW GAME (Game.reset_game) sets Game.social["story"]["act1"] = "nets"; saves without that key (every save made before
## Act 1, the penthouse start) are never put into it. Steps, in order:
##   nets    help Nell haul the nets on the shore (TALK to Nell: the case comes up)
##   hide    Nell hides you (TALK to Nell: lie low till dark, or go now)
##   tally   Tally offers to broker the case (TALK to Tally at his booth)
##   buyers  Veya (Street), Pike (Law), Ferro for Keel Corp (Spire) each make an offer through TALK; one "Deal." sells
##   car     the money buys the junk car at Miren's garage (story/miren.gd `buy_junk_car` -> `car_bought`)
##   done
## The conversations are talk_lines.gd's "story" nodes; talk.gd asks `node_for(id)` which one TALK opens with and calls
## `act(name)` for a reply's "do". While a step needs someone, cast_sim.gd `pins` keeps them at the right place whatever
## the hour (Tally and Nell would otherwise be asleep). The HUD shows `hud_line()`; each target gets a beacon.
## Flags in Game.social["story"]: act1 (step), catch (veya|pike|keel), heard [ids], junk_car (bool), case_at.
## `world.act1` (node "Act1" under the world). LOWLIGHT_ACT1=<step> forces a step (tests and pictures;
## the session then never writes the save: Game.no_save).

const Cast := preload("res://scripts/cast.gd")
const Car := preload("res://scripts/car.gd")
const Vehicles := preload("res://scripts/vehicles.gd")

const STEPS := ["nets", "hide", "tally", "buyers", "car", "done"]
const TALLY_CUT := 0.10
## The three buyers: who, side, price (before Tally's cut), reputation.
const OFFERS := {
	"veya": {"side": "street", "price": 1100, "rep": 15, "who": "veya"},
	"pike": {"side": "law", "price": 950, "rep": 15, "who": "pike"},
	"keel": {"side": "spire", "price": 1500, "rep": 15, "who": "gus"},
}
const JUNK_NAME := "DREGS"
const BEACON_H := 60.0

var w            # world
var main         # main.gd (player, phone, talk)
var beacons: Array = []
var case_box: Node3D = null
var junk: Node3D = null
var _mat_beam: ShaderMaterial
var _mat_case: ShaderMaterial
var _mat_lamp: ShaderMaterial
var _spin := 0.0


func setup(world, main_node) -> void:
	w = world
	main = main_node
	name = "Act1"
	var forced := OS.get_environment("LOWLIGHT_ACT1")
	if STEPS.has(forced):
		Game.no_save = true   # a forced step is for tests and pictures: never written into the player's save
		story()["act1"] = forced
		if forced == "car" and Game.credits < 860:
			Game.credits = 990
	_mat_beam = w.mat(_flat(Color(1.0, 0.72, 0.28)), Vector2.ONE, Color.WHITE, 1.0)
	_mat_case = w.mat(_flat(Color(0.16, 0.17, 0.18)))
	_mat_lamp = w.mat(_flat(Color(1.0, 0.55, 0.2)), Vector2.ONE, Color.WHITE, 1.0)
	for i in 3:
		var b := Node3D.new()
		add_child(b)
		w.box(Vector3(0, BEACON_H / 2.0 + 2.6, 0), Vector3(0.12, BEACON_H, 0.12), _mat_beam, false, b, 40.0)
		var gem: Node3D = w.box(Vector3(0, 2.35, 0), Vector3(0.28, 0.28, 0.28), _mat_beam, false, b)
		gem.rotation = Vector3(PI / 4.0, 0.0, PI / 4.0)
		gem.name = "Gem"
		b.visible = false
		beacons.append(b)
	if step() == "nets":
		Game.social["people"]["nell"]["met"] = true
	_apply_pins()
	if bool(story().get("junk_car", false)):
		spawn_junk_car.call_deferred()
	_place_case.call_deferred()


static func _flat(c: Color) -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


func story() -> Dictionary:
	var s = Game.social.get("story")
	if typeof(s) != TYPE_DICTIONARY:
		Game.social["story"] = {}
	return Game.social["story"]


## The current step, "" when this save is not in Act 1 (old saves, the penthouse start).
func step() -> String:
	return str(story().get("act1", ""))


func active() -> bool:
	return step() != "" and step() != "done"


func _set_step(s: String) -> void:
	story()["act1"] = s
	_apply_pins()
	_place_case()
	Game.save_game()


# --- who TALK opens with --------------------------------------------------------------------------------

## The story node TALK opens with for `id` now ("" for none: their daily line). `seen` is the person's seen list:
## a node with no "do" in its replies is flavour and shows once.
func node_for(id: String, seen: Array) -> String:
	var s := step()
	var key := ""
	match s:
		"nets": key = "nets" if id == "nell" else ""
		"hide": key = "hide" if id == "nell" else ""
		"tally":
			key = {"tally": "tally", "nell": "tally"}.get(id, "")
		"buyers":
			if id in ["veya", "pike", "gus"]:
				key = "buyers"
			elif id in ["tally", "nell"]:
				key = "buyers"
		"car":
			key = {"miren": "car", "nell": "car"}.get(id, "")
		"done":
			var c := str(story().get("catch", ""))
			if id in ["veya", "pike", "gus"]:
				var mine: String = {"veya": "veya", "pike": "pike", "gus": "keel"}[id]
				key = "done_" + mine if c == mine else "done_other"
			elif id in ["tally", "nell", "miren"] and bool(story().get("junk_car", false)):
				key = "done"
	if key == "":
		return ""
	var node: Dictionary = _lines(id).get(key, {})
	if node.is_empty():
		return ""
	if not _has_do(id, key) and seen.has("story:" + key):
		return ""
	return key


func _lines(id: String) -> Dictionary:
	var L = load("res://scripts/talk_lines.gd")
	return (L.LINES.get(id, {}) as Dictionary).get("story", {})


## True if this node, or a node it leads to, has a reply that does something (the beat repeats until done).
func _has_do(id: String, key: String, depth := 0) -> bool:
	var node: Dictionary = _lines(id).get(key, {})
	for r in node.get("replies", []):
		if str(r.get("do", "")) != "" and not str(r.get("do", "")).begins_with("heard_"):
			return true
		if depth < 4 and str(r.get("next", "")) != "" and _has_do(id, str(r["next"]), depth + 1):
			return true
	return false


# --- beats ------------------------------------------------------------------------------------------------

## A reply's "do". Returns true if the conversation should close (the scene moves on).
func act(what: String) -> bool:
	match what:
		"haul":
			_set_step("hide")
			Game.message.emit("The net comes up over the rubble: a sealed case, dripping, a corp seal on the latch.")
			return false
		"lie_low":
			_set_step("tally")
			if Game.minutes < 18.0 * 60.0:
				Game.minutes = 18.0 * 60.0
			var bed = w.story.spot("squat_bed") if w.story != null else null
			if bed is Vector4:
				w.teleport(Vector3(bed.x, bed.y + 0.05, bed.z), bed.w + PI)
			Game.message.emit("You lie low in the squat with the case under the mattress. Dark comes.")
			return true
		"go_now":
			_set_step("tally")
			Game.message.emit("The case goes under your mattress. Tally holds court at the noodle bar's back booth.")
			return false
		"broker":
			_set_step("buyers")
			Game.message.emit("Tally puts the word out. Veya, Pike and Ferro will each want a word.")
			return false
		"sell_veya", "sell_pike", "sell_keel":
			_sell(what.substr(5))
			return false
	if what.begins_with("heard_"):
		var heard: Array = story().get("heard", [])
		var who := what.substr(6)
		if not heard.has(who):
			heard.append(who)
		story()["heard"] = heard
		return false
	push_warning("act1: unknown beat %s" % what)
	return false


func _sell(buyer: String) -> void:
	if step() != "buyers" or not OFFERS.has(buyer):
		return
	var o: Dictionary = OFFERS[buyer]
	var cut := int(round(float(o["price"]) * TALLY_CUT))
	var paid := int(o["price"]) - cut
	Game.credits += paid
	story()["catch"] = buyer
	story()["paid"] = paid
	Game.add_rep(str(o["side"]), int(o["rep"]))
	if buyer == "pike":
		Game.heat["law"] = 0.0
	_set_step("car")
	Game.message.emit("Sold. %d cr, less Tally's ten percent: %d cr in your pocket. Enough for a car." % [int(o["price"]), paid])


## story/miren.gd calls this once the junk car is paid for.
func car_bought() -> void:
	story()["junk_car"] = true
	spawn_junk_car()
	if step() == "car":
		_set_step("done")
		Game.message.emit("THE CATCH: done. The car is yours; the GARAGE app can summon it.")
	else:
		Game.save_game()


# --- the case ------------------------------------------------------------------------------------------

## The case sits on the gutting table after the haul, by your mattress while you hold it, gone once sold.
func _place_case() -> void:
	var s := step()
	var at := ""
	if s == "hide":
		at = "gutting_table"
	elif s in ["tally", "buyers"]:
		at = "squat_bed"
	if at == "" or w.story == null:
		if case_box != null:
			case_box.visible = false
		return
	var sp = w.story.spot(at)
	if not (sp is Vector4):
		return
	if case_box == null:
		case_box = Node3D.new()
		case_box.name = "Case"
		add_child(case_box)
		w.box(Vector3(0, 0.11, 0), Vector3(0.62, 0.22, 0.42), _mat_case, false, case_box)
		w.box(Vector3(0, 0.235, 0), Vector3(0.5, 0.03, 0.06), _mat_case, false, case_box)   # handle
		w.box(Vector3(0.24, 0.17, 0.212), Vector3(0.05, 0.03, 0.01), _mat_lamp, false, case_box)   # the seal's lamp
	var head := Vector3(sin(sp.w), 0.0, cos(sp.w))
	var side := head.cross(Vector3.UP)
	var pos := Vector3(sp.x, sp.y, sp.z)
	if at == "gutting_table":
		pos += head * 0.75 + Vector3(0, 0.86, 0)
	else:
		pos += side * -0.6 + head * 0.3
	case_box.global_position = pos
	case_box.rotation.y = sp.w + 0.3
	case_box.visible = true


# --- the junk car --------------------------------------------------------------------------------------

## The hour-1 car: an original junk hatch on the city pod's frame, slow and soft, parked on Miren's forecourt.
## Built on its own RNG (`seed`), appended to world.cars (the GARAGE app lists it; LOWLIGHT_DRIVE indices unchanged).
func spawn_junk_car() -> void:
	if junk != null or w == null:
		return
	var base: Dictionary = {}
	for r in Vehicles.all():
		if r["name"] == "PIP":
			base = r
	if base.is_empty():
		return
	var recipe: Dictionary = base.duplicate(true)
	recipe["name"] = JUNK_NAME
	recipe["kind"] = "junk hatch"
	recipe["seed"] = 5301
	recipe["paint"] = Color(0.24, 0.31, 0.40)
	recipe["lower"] = Color(0.30, 0.22, 0.15)
	recipe["glow"] = Color(0.9, 0.55, 0.25)
	recipe["rim"] = ["dish", Color(0.5, 0.5, 0.52)]
	recipe["max_speed"] = 21.0
	recipe["accel"] = 6.5
	recipe["grip"] = 28.0
	recipe["slide"] = 13.0
	var sp = w.story.spot("forecourt") if w.story != null else null
	var pos := Vector3(0, 0.05, 0)
	var yaw := 0.0
	if sp is Vector4:
		var head := Vector3(sin(sp.w), 0.0, cos(sp.w))
		pos = Vector3(sp.x, sp.y + 0.05, sp.z) - head * 1.5
		yaw = sp.w + PI / 2.0
	var car := Car.new()
	car.position = pos
	car.rotation.y = yaw
	w.add_child(car)
	var first: int = w.materials.size()
	car.build(w, RandomNumberGenerator.new(), recipe)
	car.set_meta("mats", w.materials.slice(first))
	w.cars.append(car)
	junk = car


# --- objective, beacons, pins ------------------------------------------------------------------------------

const OBJECTIVES := {
	"nets": "Help Nell haul the nets on the shore.",
	"hide": "Talk to Nell about the case.",
	"tally": "Take word of the case to Tally: back booth, noodle bar.",
	"buyers": "Hear the buyers and pick one: Veya, Pike or Ferro.",
	"car": "Buy the junk car at Miren's garage (LOOPSIDE AUTO).",
}

## Where each step sends you: cast ids (their bodies) or story spots ("@spot").
func targets() -> Array:
	match step():
		"nets", "hide": return ["nell"]
		"tally": return ["tally"]
		"buyers": return ["veya", "pike", "gus"]
		"car": return ["@junk_car"]
	return []


func _target_pos(t: String):
	if t.begins_with("@"):
		var sp = w.story.spot(t.substr(1)) if w.story != null else null
		return Vector3(sp.x, sp.y, sp.z) if sp is Vector4 else null
	var c = w.get("cast")
	if c == null or not c.on.has(t):
		return null
	return c.on[t]["pos"]


## Pins the people this step needs where it needs them (cast_sim.gd `pins`), whatever the hour.
func _apply_pins() -> void:
	var c = w.get("cast") if w != null else null
	if c == null or c.get("pins") == null:
		return
	var p := {}
	match step():
		"nets", "hide": p = {"nell": ["shore_nets", "work"]}
		"tally": p = {"tally": ["tally_booth", "work"]}
		"buyers": p = {"tally": ["tally_booth", "work"], "veya": ["market_lane", "work"], "pike": ["sump_beat", "patrol"],
			"gus": ["clinic", "work"]}
		"car": p = {"miren": ["miren_garage", "work"]}
	c.pins = p
	c.repin()


## The HUD's objective line ("" outside Act 1): text, distance and an arrow to the nearest target.
func hud_line(who: Node3D) -> String:
	if not active() or who == null:
		return ""
	var best := INF
	var best_p := Vector3.ZERO
	for t in targets():
		var p = _target_pos(t)
		if p == null:
			continue
		var d := Vector2(p.x - who.global_position.x, p.z - who.global_position.z).length()
		if d < best:
			best = d
			best_p = p
	var line := "STORY > " + str(OBJECTIVES.get(step(), ""))
	if best < INF and best > 4.0:
		var arrow := ""
		if main != null and main.phone != null and main.phone.has_method("_arrow"):
			arrow = main.phone._arrow(best_p)
		line += "  %dm %s" % [int(best), arrow]
	return line


func _process(delta: float) -> void:
	if w == null:
		return
	_spin += delta * 2.0
	var ts := targets() if active() else []
	var who: Node3D = main.player if main != null else null
	for i in beacons.size():
		var b: Node3D = beacons[i]
		var p = _target_pos(ts[i]) if i < ts.size() else null
		# a beacon is for finding someone: hide it once you are close
		var near := who != null and p != null and Vector2(p.x - who.global_position.x, p.z - who.global_position.z).length() < 6.0
		b.visible = p != null and not near and not Game.paused
		if b.visible:
			b.global_position = p
			var gem := b.get_node_or_null("Gem")
			if gem != null:
				gem.rotation.y = _spin
