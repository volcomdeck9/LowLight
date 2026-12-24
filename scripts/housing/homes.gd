extends Node
## Purchasable homes, their street doors, and decorate mode.
## Interiors are built far from the city and entered through a door. Layouts,
## ownership and which door is "home" live in Game.housing and the save file.
##
## Decorate (inside a home you own): catalogue, ghost preview, grid and wall
## snap, rotate, sell back at half. Keyboard and pad both drive it; main.gd
## hands input here while it is open.

const Doors := preload("res://scripts/doors.gd")
const Listings := preload("res://scripts/housing/listings.gd")
const Catalogue := preload("res://scripts/housing/catalogue.gd")
const Build := preload("res://scripts/housing/build.gd")
const Shade := preload("res://scripts/housing/shade.gd")
const Board := preload("res://scripts/housing/board.gd")
const Dressing := preload("res://scripts/housing/dressing.gd")
const Finishes := preload("res://scripts/housing/finishes.gd")
const Trophies := preload("res://scripts/housing/trophies.gd")
const Tex := preload("res://scripts/textures.gd")
const Island := preload("res://scripts/island.gd")
const Garages := preload("res://scripts/housing/garages.gd")
const SignPaint := preload("res://scripts/sign_paint.gd")
const WindowView := preload("res://scripts/housing/window_view.gd")

const CATS := ["seating", "beds", "tables", "desks", "storage", "kitchen", "tech", "lights", "signs", "plants", "decor", "small", "bath"]
const LIGHT_CAP := 12
const MOODS := ["neon", "warm", "blackout", "party"]
const MOOD_FOR := {
	"capsule": "blackout", "unit4c": "warm", "studio": "warm", "onebed": "warm",
	"family": "warm", "loft": "neon", "dock": "neon", "corp": "neon",
	"duplex": "warm", "highrise": "neon", "skyhold": "party", "den": "blackout",
	"vat": "neon", "squat": "blackout", "hostel": "neon", "houseboat": "warm",
	"villa": "warm", "mansion": "neon",
	"sumproom": "warm", "midflat": "neon", "skyglass": "party", "shedloft": "warm", "workshop": "warm",
	"spireapex": "warm", "tidecrown": "neon", "kilncrown": "warm",
}
const TINTS := ["", "pink", "cyan", "amber", "wine", "ink", "sand", "chrome"]
const SHOP_COMMON := {
	"market": ["crate_table", "laundry_basket", "poster_skull", "rug_ink", "synth_keys", "pirate_radio", "noren", "rice_cooker"],
	"crown": ["chaise_gold", "wine_wall", "marble_plinth", "rug_gold_edge", "curtain_heavy", "art_plinth_light", "floor_vase", "poster_dragon"],
}
const ORIGIN := Vector3(3600, 50, 3600)
const NO_GARAGE := ["sumproom", "midflat", "skyglass", "shedloft", "workshop", "spireapex", "tidecrown", "kilncrown"]
const STEP := 0.25

var w
var player
var board: Control
var places := {}
var order: Array[String] = []
var owned: Array[String] = []
var home_id := ""
var layouts := {}
var inside_id := ""

var ui := ""
var list_i := 0
var cat_name := "seating"
var cat_i := 0
var note := ""
var held_id := ""
var held_from := -1
var ghost: Node3D
var ghost_pos := Vector3.ZERO
var ghost_yaw := 0.0
var ghost_ok := false
var wall_y := 1.2
var nudge := Vector2.ZERO
var _flick := {}
var _taken: Array[Vector2] = []
var _anim_t := 0.0
var _win_lit := false   # the window light globals are set (cleared once on leaving)
var _seated := false
var tokens := {}
var stock := {}
var moods := {}
var shops := {}
var shop_which := ""
var shop_i := 0
var read_title := ""
var read_body := ""
var finishes := {}
var held_tint := ""
var garages: Node            # garages.gd: each home's parking place (made once the doors are in)
var finish_kind := "floor"
var finish_i := 0
var finish_room := 0
var finish_side := "n"
var view: Node               # window_view.gd: the real city through the glass of the home you are in


func setup(who, hud: Node) -> void:
	w = get_parent()
	player = who
	_read()
	var specs := Listings.all()
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var home := Build.make_home(w, spec, ORIGIN + Vector3(i * 84, 0, (i % 3) * 6), self)
		places[home["id"]] = home
		order.append(home["id"])
		_furnish(home["id"])
	view = WindowView.new()
	view.homes = self
	add_child(view)
	board = Board.new()
	board.homes = self
	hud.add_child(board)
	if not Game.slept.is_connected(_on_slept):
		Game.slept.connect(_on_slept)
	_finish_setup()


func _finish_setup() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	# The furniture stalls keep the spots they had when the doors stood out on the pavement: those old door spots
	# are held while the stalls are found, then let go, so the stalls do not move. The doors then go into walls.
	for id in order:
		var old := _pavement_spot(places[id]["spec"]["door"])
		if not old.is_empty():
			_taken.append(Vector2(old["door"].x, old["door"].z))
	var stalls := {"market": _shop_spot("market")}
	if not stalls["market"].is_empty():
		_taken.append(Vector2(stalls["market"]["door"].x, stalls["market"]["door"].z))
	stalls["crown"] = _shop_spot("crown")
	var old_crown := _deck_spot()     # where the crown kiosk stood until 2 Dec (in the deck street): still held, so doors
	_taken.clear()                    # and garages are found exactly as before
	for k in stalls:
		if not stalls[k].is_empty():
			_taken.append(Vector2(stalls[k]["door"].x, stalls[k]["door"].z))
	if not old_crown.is_empty():
		_taken.append(Vector2(old_crown["door"].x, old_crown["door"].z))
	for id in order:
		_place_door(places[id])
	_place_shops(stalls)
	garages = Garages.new()
	garages.name = "Garages"
	add_child(garages)
	# garages.gd numbers its rooms in `order` and puts Harbour Tower's street garage after them, so a garage for a
	# home added later would move that room. Until garages.gd numbers rooms stably, the homes added on 2 Dec
	# (NO_GARAGE) are left out of its pass: they have no garage yet.
	var every := order.duplicate()
	order.assign(every.filter(func(id: String) -> bool: return not NO_GARAGE.has(id)))
	garages.setup(self)
	order.assign(every)
	get_tree().create_timer(3.0).timeout.connect(_far_ranges)
	var shot := OS.get_environment("LOWLIGHT_HOME")
	if shot != "" and places.has(shot):
		_debug_enter(shot)
	elif OS.get_environment("LOWLIGHT_BOARD") != "":
		open_board()
	elif OS.get_environment("LOWLIGHT_CAT") != "":
		_debug_enter(order[4])
		if not owns(order[4]):
			Game.credits += 5000
			buy(order[4])
		open_decorate()
	elif OS.get_environment("LOWLIGHT_CAM") == "" and home_id != "" and owns(home_id):
		enter(home_id)
	if OS.get_environment("LOWLIGHT_HOUSING_TEST") != "":
		_self_test()


## Street doors and garage fronts: 10-18 materials each, specks past FAR_PARTS, so they stop drawing there (5 Dec 2026,
## perf). Run once everything is placed.
const FAR_PARTS := 300.0


func _far_ranges() -> void:
	for n in get_parent().get_children():
		var nm := String(n.name)
		if not (nm.begins_with("HomeDoor_") or nm.begins_with("Garage_")):
			continue
		for m in n.find_children("*", "GeometryInstance3D", true, false):
			if (m as GeometryInstance3D).visibility_range_end <= 0.0:
				(m as GeometryInstance3D).visibility_range_end = FAR_PARTS


func blocking() -> bool:
	return ui != ""


func help_line() -> String:
	if ui == "read":
		return "E or Esc close"
	if ui == "shop":
		if Game.using_pad:
			return "D-pad select   A buy   B close"
		return "W/S select   E buy   Esc close"
	if ui == "finish":
		return "W/S finish   A/D kind   Q/R room   Z wall   E apply   Esc back"
	if ui == "listings":
		if Game.using_pad:
			return "D-pad select   A buy empty   LB buy furnished   X visit   Y set as home   B close"
		return "W/S select   E buy empty   F buy furnished   Enter visit   H set as home   Esc close"
	if ui == "catalogue":
		if Game.using_pad:
			return "D-pad item   LB/RB category   A place   B back"
		return "W/S item   A/D category   E place   G surfaces   Esc back"
	if Game.using_pad:
		return "L-stick move   R-stick look   A place   LB/RB turn   X pick up   R-stick click sell   Y list   B back"
	return "WASD move   mouse look   E place   Q/R turn   T tint   X pick up   Z sell   Tab list   Esc back"


## Where `p` is on the street: inside a garage room, its street portal; inside a home, its street door; else `p`.
## The phone's SUMMON and MAP use this, since the rooms stand far off the island.
func street_point(p: Vector3) -> Vector3:
	if garages != null:
		var q: Vector3 = garages.street_point(p)
		if q != p:
			return q
	if inside_id != "" and places.has(inside_id):
		var spot: Dictionary = places[inside_id].get("door_spot", {})
		if spot.has("stand"):
			return spot["stand"]
	return p


func covers(p: Vector3) -> bool:
	if garages != null and garages.covers(p):
		return true
	for id in places:
		var home: Dictionary = places[id]
		var local: Vector3 = p - home["root"].global_position
		for room in home["rooms"]:
			if room.get("open", false):
				continue
			if absf(local.x - float(room["x"])) > float(room["w"]) * 0.5 + 0.35:
				continue
			if absf(local.z - float(room["z"])) > float(room["d"]) * 0.5 + 0.35:
				continue
			if local.y > float(room["y"]) - 0.5 and local.y < float(room["y"]) + float(room["h"]) + 0.45:
				return true
	return false


func owns(id: String) -> bool:
	return owned.has(id)


func items(cat: String) -> Array:
	var out: Array = []
	for it in Catalogue.in_cat(cat):
		if bool(it.get("rare", false)) and int(tokens.get(str(it["id"]), 0)) <= 0:
			continue
		if bool(it.get("trophy", false)) and not Trophies.unlocked(str(it["id"])):
			continue
		out.append(it)
	return out


func held_item() -> Dictionary:
	return Catalogue.get_item(held_id)


# --- doors and travel ---------------------------------------------------------

## Only the home he is in is drawn (5 Dec 2026). The interiors stand in a row at ORIGIN, inside the cameras' 7000 m
## far plane since the mainland went in, so all 26 were drawn from the city: up to 8,000 extra draw calls at Crown
## Avenue, the user's lag on a 3070. Hidden, a home keeps its collision; it shows again the frame he enters.
var _shown_id := "?"


func _show_inside() -> void:
	_shown_id = inside_id
	for id in places:
		(places[id]["root"] as Node3D).visible = id == inside_id


func enter(id: String) -> void:
	if not places.has(id):
		return
	if player.vehicle != null:
		Game.message.emit("Get out of the vehicle first.")
		return
	var home: Dictionary = places[id]
	inside_id = id
	_show_inside()
	player.global_position = home["root"].global_position + home["spawn"]
	player.velocity = Vector3.ZERO
	player.rotation.y = home["spawn_yaw"]
	player.pitch = 0.0
	player.cam.rotation.x = 0.0
	_ambience(id)
	if places.has(id):
		places[id]["greet"] = 3.0
	if view != null:
		view.enter(home)


func leave(id: String) -> void:
	_close_ui()
	var home: Dictionary = places[id]
	inside_id = ""
	_show_inside()
	if view != null:
		view.leave()
	player.global_position = home["exit"]
	player.velocity = Vector3.ZERO
	player.rotation.y = home["exit_yaw"]
	player.pitch = 0.0
	player.cam.rotation.x = 0.0


func bed_prompt(id: String) -> String:
	if not owns(id):
		return "E: Buy the place before sleeping here"
	if Game.owns_home():
		return "E: Sleep"
	return "E: Sleep (rent %d cr)" % Game.RENT


func sleep_here(id: String) -> void:
	if not owns(id):
		Game.message.emit("It isn't yours yet.")
		return
	Game.sleep()


func fridge_prompt(id: String) -> String:
	if not owns(id):
		return "E: The fridge is locked"
	return "E: Eat from the fridge (%d cr)" % Game.HOME_FOOD_COST


func fridge_use(id: String) -> void:
	if owns(id):
		Game.eat_at_home()
	else:
		Game.message.emit("The fridge is locked.")


func panel_prompt(id: String) -> String:
	if owns(id):
		return "E: Decorate"
	return "E: Buy empty (%d cr)" % int(places[id]["spec"]["price"])


func panel_use(id: String) -> void:
	if owns(id):
		open_decorate()
	else:
		buy(id, false)


func home_prompt(id: String) -> String:
	if not owns(id):
		return "E: Buy furnished (%d cr)" % ask_price(id, true)
	if home_id == id:
		return "E: This is home"
	return "E: Set as home"


func home_use(id: String) -> void:
	if owns(id):
		make_home(id)
	else:
		buy(id, true)


func ask_price(id: String, furnished: bool) -> int:
	var base := int(places[id]["spec"]["price"])
	return base + furnish_extra(id) if furnished else base


func furnish_extra(id: String) -> int:
	var sum := 0
	for rec in places[id].get("show", []):
		var it := Catalogue.get_item(str(rec["id"]))
		if not it.is_empty():
			sum += int(it["price"])
	return maxi(30, int(round(float(sum) * 0.4)))


func lodging_due(_passed_out: bool) -> int:
	# Inside a place you bought: that place's service, lease or not.
	if inside_id != "" and owns(inside_id) and places.has(inside_id):
		return int(places[inside_id]["spec"].get("service", 0))
	# A purchased home is where you wake. Street and penthouse nights bill it.
	if home_id != "" and owns(home_id) and places.has(home_id):
		return int(places[home_id]["spec"].get("service", 0))
	if Game.owns_home():
		return 0
	return -1


func prop_prompt(use: String, label: String) -> String:
	if _seated:
		return "E: Stand up"
	match use:
		"sit": return "E: Sit (%s)" % label
		"sleep": return "E: Sleep"
		"meal": return "E: Eat (%d cr)" % Game.HOME_FOOD_COST
		"screen": return "E: Watch (%s)" % label
		"read": return "E: Read"
		"fish": return "E: Change the fish"
		_: return "E: Use"
	return "E: Use"


## Which tutorial tip (tips.gd) a usable piece of furniture offers.
func prop_tip(use: String) -> String:
	match use:
		"sleep": return "bed"
		"meal": return "food"
	return "props"


func prop_use(use: String, node: Node3D) -> void:
	if _seated:
		_stand()
		return
	match use:
		"sit":
			_sit(node)
		"sleep":
			if inside_id == "" or not owns(inside_id):
				Game.message.emit("Not your bed.")
			else:
				sleep_here(inside_id)
		"meal":
			if inside_id == "" or not owns(inside_id):
				Game.message.emit("The machine wants a resident.")
			else:
				Game.eat_at_home()
		"screen":
			Game.energy = minf(100.0, Game.energy + 6.0)
			Game.message.emit("You watch the loop for a while.")
		"read":
			_open_read(node)
		"fish":
			_cycle_fish(node)


func _sit(node: Node3D) -> void:
	var forward: Vector3 = node.global_transform.basis.z
	player.global_position = node.global_position + Vector3(0, 0.15, 0) + forward * 0.12
	player.velocity = Vector3.ZERO
	player.rotation.y = node.rotation.y + PI
	player.pitch = 0.0
	player.cam.rotation.x = 0.0
	player.set_meta("seated", true)
	_seated = true


func _stand() -> void:
	_seated = false
	if player != null:
		player.set_meta("seated", false)
		player.global_position += player.global_transform.basis * Vector3(0, 0, -0.6)


func buy(id: String, furnished := false) -> bool:
	if not places.has(id):
		return false
	if owns(id):
		Game.message.emit("You already own %s." % str(places[id]["spec"]["name"]))
		return false
	var price := ask_price(id, furnished)
	if Game.credits < price:
		Game.message.emit("Not enough credits. %s is %d cr." % [str(places[id]["spec"]["name"]), price])
		note = "NOT ENOUGH CREDITS"
		return false
	Game.credits -= price
	owned.append(id)
	_clear_show(id)
	if furnished:
		layouts[id] = (places[id].get("show", []) as Array).duplicate(true)
		_spawn_layout(id)
		note = "BOUGHT FURNISHED"
		Game.message.emit("Bought %s furnished. -%d cr" % [str(places[id]["spec"]["name"]), price])
	else:
		layouts[id] = []
		note = "BOUGHT EMPTY"
		Game.message.emit("Bought %s empty. -%d cr" % [str(places[id]["spec"]["name"]), price])
	_write()
	return true


func make_home(id: String) -> void:
	if not owns(id):
		return
	home_id = id
	_write()
	note = "HOME SET"
	Game.message.emit("%s is home. You wake here." % str(places[id]["spec"]["name"]))


func _place_door(home: Dictionary) -> void:
	var spec: Dictionary = home["spec"]
	var spot := _wall_door(spec["door"])
	if spot.is_empty():
		push_error("Housing: no wall for the door of %s" % str(spec["id"]))
		home["exit"] = w.spawn_point
		home["exit_yaw"] = 0.0
		home["door_ok"] = false
		return
	home["exit"] = spot["stand"]
	home["exit_yaw"] = spot["yaw"]
	home["door_ok"] = true
	home["door_spot"] = spot
	_build_door(spec, spot)
	_taken.append(Vector2(spot["door"].x, spot["door"].z))
	if spot.has("bay"):
		_used_bays.append(spot["bay"])


## The door itself, built in its own frame (a pivot at the foot of the doorway on the wall, +Z out of the wall) so
## a wall at any angle takes it: a painted steel leaf let into the wall, its frame (doors.gd) standing out as far as
## the ground floor's piers, the lit bar in the home's colour, a canopy over it, and steps up to it where the
## building's floor is above the ground in front.
func _build_door(spec: Dictionary, spot: Dictionary) -> void:
	var trim: Color = spec["look"]["trim"]
	var amb := Vector3(0.5, 0.46, 0.55)
	var mat: ShaderMaterial = w.mat(Doors.leaf("flat", trim), w.face_uv(1, 1))
	mat.set_shader_parameter("ambient", amb)
	var metal: ShaderMaterial = w.mat(Doors.steel(), w.face_uv(1, 2))
	metal.set_shader_parameter("ambient", amb)
	var lamp: ShaderMaterial = w.mat(Doors.white(), w.face_uv(1, 1), trim.lightened(0.2), 1.0)
	var pivot := Node3D.new()
	pivot.name = "HomeDoor_%s" % str(spec["id"])
	w.add_child(pivot)
	pivot.global_transform = Transform3D(Basis(Vector3.UP, float(spot["yaw"])), spot["foot"])
	var body: Node3D = w.box(Vector3(0, 1.05, DOOR_IN), Vector3(1.02, 2.1, 0.14), mat, true, pivot)
	Doors.frame(func(at: Vector3, dims: Vector3, m) -> void: w.box(at, dims, m, false, pivot), metal, lamp,
		Vector3(0, 0, DOOR_IN), false, 1.02, 2.1, FRAME_DEPTH, 0.165, 0.3)
	var canopy: float = spot["canopy"]
	if canopy > 0.0:
		w.box(Vector3(0, canopy, 0.35), Vector3(1.5, 0.08, 0.7), metal, false, pivot)
	var lift: float = spot["lift"]
	if lift > STEP_FROM:
		var count := ceili(lift / 0.3)
		var rise := lift / float(count)
		for i in count:
			var deep := DOOR_IN + FRAME_DEPTH / 2.0 + 0.34 * float(i + 1)
			var top := -rise * float(i)
			var bottom := -lift - 0.3
			w.box(Vector3(0, (top + bottom) / 2.0, deep / 2.0), Vector3(1.4, top - bottom, deep), metal, true, pivot)
	_door_number(spot, pivot)
	var id := str(spec["id"])
	body.set_meta("tip", "home_door")
	body.set_meta("prompt", func() -> String:
		if owns(id):
			return "E: Enter %s" % str(spec["name"])
		return "E: View %s (%d cr)" % [str(spec["name"]), int(spec["price"])]
	)
	body.set_meta("action", func() -> void: enter(id))


## The door's number on the street it fronts (streets.gd), on a small enamel plate on the wall beside the frame.
func _door_number(spot: Dictionary, pivot: Node3D) -> void:
	var st = w.get("streets")
	if st == null:
		return
	var num: int = st.number_at(spot["stand"] + spot["n"] * 1.0)
	if num <= 0:
		return
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.13, 0.16, 0.2, 1.0))
	img.fill_rect(Rect2i(1, 1, 62, 1), Color(0.5, 0.52, 0.5, 1.0))
	img.fill_rect(Rect2i(1, 30, 62, 1), Color(0.5, 0.52, 0.5, 1.0))
	var tw := SignPaint.text_width(str(num), 3)
	SignPaint.text(img, Vector2i((64 - tw) / 2, 5), str(num), 3, Color(0.92, 0.92, 0.88, 0.0))
	img.generate_mipmaps()
	var m: ShaderMaterial = w.mat(ImageTexture.create_from_image(img), w.face_uv(1, 1))
	m.set_shader_parameter("ambient", Vector3(0.5, 0.46, 0.55))
	var plate: Node3D = w.box(Vector3(0.92, 1.95, 0.08), Vector3(0.3, 0.15, 0.03), m, false, pivot)
	plate.name = "DoorNumber"


## Where a listing's door goes: into a wall of a building in its zone and block (the n-th block of the zone, the
## face and the offset along it it names, as near as the walls allow), on the Crown deck, or at the Heights village.
## Found at run time, so changes to the city do not strand a door; no random numbers.
func _wall_door(door: Dictionary) -> Dictionary:
	var kind := str(door.get("kind", "zone"))
	if kind == "deck":
		var deck := _deck_wall()
		return deck if not deck.is_empty() else _bay_door({"zone": "core", "n": 0, "face": "s", "along": 0.0})
	if kind == "heights":
		var hill := _heights_wall(int(door.get("n", 0)))
		return hill if not hill.is_empty() else _bay_door({"zone": "ward", "n": 6, "face": "n", "along": float(door.get("n", 0))})
	if kind == "kiln_sump":
		return _kiln_sump_wall(door.get("at", Vector2.ZERO))
	if kind == "kiln_mid":
		return _kiln_deck_wall(1, door.get("at", Vector2.ZERO))
	if kind == "kiln_sky":
		return _kiln_deck_wall(2, door.get("at", Vector2.ZERO))
	if kind == "flats":
		return _flats_wall(door.get("at", Vector2.ZERO))
	if kind == "tower":
		return _tower_wall(door.get("at", Vector2.ZERO), float(door.get("y", 0.0)), float(door.get("tall", 40.0)))
	return _bay_door(door)


## The door as it was before 30 Nov, free-standing on the pavement: only used to hold the furniture stalls where
## they were (see _finish_setup).
func _pavement_spot(door: Dictionary) -> Dictionary:
	var kind := str(door.get("kind", "zone"))
	if kind == "deck":
		return _deck_spot()
	if kind == "heights":
		return _heights_spot(int(door.get("n", 0)))
	if kind in ["kiln_sump", "kiln_mid", "kiln_sky", "flats"]:
		return {}                     # these never stood on the pavement: they hold nothing for the stalls
	return _zone_spot(door)


## A street door in the zone's n-th block, else the next block of the zone that has a wall to spare.
func _bay_door(door: Dictionary) -> Dictionary:
	var cells := _cells(str(door.get("zone", "ward")))
	if cells.is_empty():
		return {}
	var named: Vector2i = cells[int(door.get("n", 0)) % cells.size()]
	# The named block first, then the zone's others, nearest first.
	var near := cells.duplicate()
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := (a - named).length_squared()
		var db := (b - named).length_squared()
		if da != db:
			return da < db
		return a.x * 40 + a.y < b.x * 40 + b.y)
	for cell: Vector2i in near:
		var spot := _bay_spot(cell, str(door.get("face", "s")), float(door.get("along", 0.0)))
		if spot.is_empty():
			spot = _cell_wall_spot(cell, str(door.get("face", "s")), float(door.get("along", 0.0)))
		if not spot.is_empty():
			return spot
	return {}


const DOOR_IN := 0.04        # the leaf's middle stands this far out of the wall (its back is let into it)
const FRAME_DEPTH := 0.3     # so the frame stands 0.19 out, as far as groundfloor.gd's piers
const STAND_OUT := 1.4       # where the player comes out, in front of the wall
const CLEAR_OUT := 2.8       # nothing solid this far straight out from a door
const STEP_FROM := 0.25      # a doorway higher than this over the ground in front gets solid steps
## Ground-floor bays, best first for a door: those that already have a single door (ours covers it), then a lobby,
## then a shuttered one (blank otherwise: rank 4). A noodle bar's counter would run into the door: never there. An
## awning or canopy over the bay counts against it.
const BAY_RANK := {"stairs": 0, "closed": 1, "shop": 2, "boutique": 2, "clinic": 2, "capsule": 2, "loading": 2,
	"lobby": 3, "shutter": 4, "half": 5, "noodle": -1}
const FACE_N := {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}

var _used_bays: Array = []
var _bay_cells := {}         # Vector2i -> [bay] from groundfloor.gd's record (island and ward)
var _bays_read := false


## groundfloor.gd's bays by the block in front of them.
func _bays_in(cell: Vector2i) -> Array:
	if not _bays_read:
		_bays_read = true
		var all: Array = []
		if w.island != null and w.island.get("gf") != null:
			all.append_array(w.island.gf.bays)
		if w.has_meta("gf_ward_bays"):
			all.append_array(w.get_meta("gf_ward_bays"))
		for rec: Dictionary in all:
			var at: Vector2i = w.cell_at(rec["o"] + rec["n"] * 0.5)
			if not _bay_cells.has(at):
				_bay_cells[at] = []
			_bay_cells[at].append(rec)
	return _bay_cells.get(cell, [])


func _bay_spot(cell: Vector2i, face: String, along: float) -> Dictionary:
	var fn: Vector3 = FACE_N.get(face, FACE_N["s"])
	var tangent := Vector3(1, 0, 0) if face == "n" or face == "s" else Vector3(0, 0, 1)
	var centre := Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))
	var aim: Vector3 = centre + fn * 8.0 + tangent * along
	var ranked: Array = []
	for rec: Dictionary in _bays_in(cell):
		if _used_bays.has(rec):
			continue
		var rank := int(BAY_RANK.get(str(rec["name"]), 4))
		if rank < 0:
			continue
		var cost := float(rank) * 2.0
		if rec["n"].dot(fn) < 0.9:
			cost += 6.0
		cost += {"": 0.0, "pict": 1.0, "awning": 7.0, "canopy": 7.0}[str(rec["over"])]
		var mid: Vector3 = rec["o"] + rec["t"] * ((float(rec["b0"]) + float(rec["b1"])) / 2.0)
		cost += mid.distance_to(aim) * 0.1
		ranked.append([cost, mid.x, mid.z, rec])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return a[2] < b[2])
	for r in ranked:
		var spot := _spot_in_bay(r[3], cell)
		if not spot.is_empty():
			return spot
	return {}


## A door in one ground-floor bay: over the bay's own door if it has a single one, else in its middle.
func _spot_in_bay(rec: Dictionary, cell: Vector2i) -> Dictionary:
	var b0: float = rec["b0"]
	var b1: float = rec["b1"]
	var d0: float = rec["d0"]
	var d1: float = rec["d1"]
	var room: Vector2 = rec["room"]
	if room.x < 0.4 or room.y < 0.65:
		return {}                     # something stands close in front of this bay
	var a := (b0 + b1) / 2.0
	if d1 - d0 > 0.8 and d1 - d0 < 1.3:
		a = (d0 + d1) / 2.0
	if a - 0.68 < b0 + 0.05 or a + 0.68 > b1 - 0.05:
		return {}
	var h: float = rec["h"]
	var top_in := h - 0.55 if h >= 2.55 else h       # under the fascia
	var foot_y := 0.06 + (0.12 if rec["step"] else 0.0)
	if top_in < foot_y + 2.44:
		return {}
	var canopy := minf(foot_y + 2.55, top_in - 0.1) - foot_y
	if canopy < 2.44:
		canopy = 0.0
	var wall: Vector3 = rec["o"] + rec["t"] * a
	var spot := _wall_spot(Vector3(wall.x, foot_y, wall.z), rec["n"], canopy, _kerb_room(wall, rec["n"], cell))
	if not spot.is_empty():
		spot["bay"] = rec
	return spot


## Room for the player between a wall at street level and the kerb (or an avenue's carriageway).
func _kerb_room(wall: Vector3, n: Vector3, cell: Vector2i) -> float:
	var centre := Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))
	var room := 9.7 - (wall - centre).dot(n)
	var av = w.island.get("avenues") if w.island != null else null
	if av != null and av.owns(cell):
		for d in [0.6, 1.0, 1.4]:
			var p: Vector3 = wall + n * d
			if av.road(Vector2(p.x, p.z)) < 0.8:
				room = minf(room, d - 0.4)
				break
	return room


## Fallback where the ground floors left nothing (a market block, LOWLIGHT_GF=off): a wall found by rays from the
## block's edge in, along the named face first.
func _cell_wall_spot(cell: Vector2i, face: String, along: float) -> Dictionary:
	var centre := Vector3(w.block_centre(cell.x), 0.0, w.block_centre(cell.y))
	var faces: Array[String] = [face]
	for f in ["n", "s", "e", "w"]:
		if f != face:
			faces.append(f)
	for f in faces:
		var fn: Vector3 = FACE_N[f]
		var tangent := Vector3(1, 0, 0) if f == "n" or f == "s" else Vector3(0, 0, 1)
		for step in [0.0, 2.4, -2.4, 4.8, -4.8, 7.2, -7.2]:
			var from: Vector3 = centre + fn * 9.6 + tangent * clampf(along + float(step), -8.0, 8.0) + Vector3(0, 1.4, 0)
			var hit := _ray(from, from - fn * 6.0)
			if hit.is_empty() or hit.normal.dot(fn) < 0.98 or _in_container(hit.position):
				continue
			var wall := Vector3(hit.position.x, 0.06, hit.position.z)
			var spot := _wall_spot(wall, fn, 2.55, _kerb_room(wall, fn, cell))
			if not spot.is_empty():
				return spot
	return {}


## A shipping container's side is no wall for a home's door (2 Dec 2026: the dock and houseboat doors stood in
## container stacks once the docks' containers were re-laid).
func _in_container(p: Vector3) -> bool:
	if w.island == null or w.island.get("containers") == null:
		return false
	for box: AABB in w.island.containers:
		if box.grow(0.25).has_point(p):
			return true
	return false


## The Crown deck: a tower wall beside a raised street, the player's spot on the walkway, clear of the carriageway.
func _deck_wall() -> Dictionary:
	var upper = w.island.upper if w.island != null else null
	if upper == null:
		return {}
	var pts: Array[Vector3] = []
	for x in [112.0, 140.0, 168.0]:
		var z := 88.0
		while z < 176.0:
			pts.append(Vector3(x, 13.4, z))
			z += 3.5
	for z in [112.0, 140.0, 168.0]:
		var x := 96.0
		while x < 200.0:
			pts.append(Vector3(x, 13.4, z))
			x += 3.5
	var deck: float = upper.DECK
	for p in pts:
		if not upper.on_deck(Vector3(p.x, deck + 0.15, p.z)):
			continue
		for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var hit := _ray(p, p + dir * 10.0)
			if hit.is_empty() or hit.normal.dot(-dir) < 0.98:
				continue
			var n: Vector3 = -dir
			var wall := Vector3(hit.position.x, deck, hit.position.z)
			var stand: Vector3 = wall + n * STAND_OUT
			if not upper.on_deck(Vector3(stand.x, deck + 0.15, stand.z)) or not _deck_walkway(upper, stand):
				continue
			var spot := _wall_spot(wall, n, 2.55, STAND_OUT)
			if not spot.is_empty():
				return spot
	return {}


## The outlands district whose script file ends with `file` (saltflats.gd, kiln.gd, kiln_decks.gd), or null.
func _district(file: String):
	if w.get("outlands") == null or w.outlands == null:
		return null
	for d in w.outlands.districts:
		if str(d.get_script().resource_path).ends_with("/" + file):
			return d
	return null


## Kiln Sump: a tenement's ground-floor bay from kiln_ground.gd's record (`people["fronts"]`: a point 0.55 m out from
## the face at kerb height, the face's outward direction, the bay's kind, whether it is in the Sump), the dark doorways
## and shutters first, nearest the listing's `at` (Kiln local u, v). Proven by `_wall_spot` like every other door.
func _kiln_sump_wall(at: Vector2) -> Dictionary:
	var kiln = _district("kiln.gd")
	if kiln == null or kiln.ground == null:
		return {}
	var target: Vector3 = kiln.W(at.x, at.y, 0.0)
	var ranked: Array = []
	for f: Array in kiln.ground.people["fronts"]:
		if not bool(f[3]):
			continue
		var rank: float = {"dark": 0.0, "shutter": 8.0, "glow": 20.0, "shop": 30.0}.get(str(f[2]), 30.0)
		var p: Vector3 = f[0]
		ranked.append([Vector2(p.x - target.x, p.z - target.z).length() + float(rank), p.x, p.z, f])
	ranked.sort_custom(_by_cost)
	for r in ranked.slice(0, 60):
		var f: Array = r[3]
		var n: Vector3 = f[1]
		var wall: Vector3 = f[0] - n * 0.55
		var spot := _wall_spot(Vector3(wall.x, kiln.Y_KERB, wall.z), n, 2.55, 1.9)
		if not spot.is_empty() and not kiln.on_road(spot["stand"], 0.2):
			return spot
	return {}


## Kiln's decks: a bay of a Midline building's deck storey (level 1) or of a Skyline tower's lobby (level 2), worked out
## from kiln_decks.gd's `buildings` record with kiln_deck_build.gd `shopfront`'s bay rule (bays `bay` wide, awning bays
## skipped), nearest the listing's `at` (local u, v); faces that look at another building are left out.
func _kiln_deck_wall(level: int, at: Vector2) -> Dictionary:
	var d = _district("kiln_decks.gd")
	if d == null:
		return {}
	var bay := 3.4 if level == 1 else 4.4
	var base: float = (14.0 if level == 1 else 30.0) + float(d.KERB_Y)
	var feet: Array = []
	for b in d.buildings:
		if int(b["level"]) == level:
			feet.append(b["rect"])
	var ranked: Array = []
	for r: Rect2 in feet:
		var c := r.get_center()
		for f in [[Vector2(0, -1), r.size.x], [Vector2(1, 0), r.size.y], [Vector2(0, 1), r.size.x], [Vector2(-1, 0), r.size.y]]:
			var n: Vector2 = f[0]
			var len: float = f[1]
			var mid: Vector2 = c + n * ((r.size.y if n.y != 0 else r.size.x) / 2.0)
			var facing := false
			for o: Rect2 in feet:
				if o != r and o.grow(0.1).has_point(mid + n * 2.5):
					facing = true
			if facing:
				continue
			var right := Vector2(n.y, -n.x)
			var start := mid - right * len / 2.0
			var nb := maxi(1, roundi(len / bay))
			var bw := len / float(nb)
			if bw < 2.3:
				continue
			for k in nb:
				var h := absi(hash(Vector3i(roundi(start.x * 10.0), roundi(start.y * 10.0), k)))
				if h % 5 == 0:
					continue          # that bay has an awning
				var q: Vector2 = start + right * (bw * (float(k) + 0.5))
				ranked.append([q.distance_to(at), q.x, q.y, q, n])
	ranked.sort_custom(_by_cost)
	for r in ranked.slice(0, 80):
		var q: Vector2 = r[3]
		var n2: Vector2 = r[4]
		var foot: Vector3 = d.wp(Vector3(q.x, base, q.y))
		var n: Vector3 = d.wd(Vector3(n2.x, 0, n2.y)).normalized()
		var spot := _wall_spot(foot, n, 2.55, 2.4)
		if not spot.is_empty():
			return spot
	return {}


## The Saltflats: a shed or workshop wall found by rays near `at` (world x, z), ring by ring outward, facing a road
## (the player's spot within 14 m of a carriageway but not on one). Proven by `_wall_spot`.
func _flats_wall(at: Vector2) -> Dictionary:
	var flats = _district("saltflats.gd")
	if flats == null:
		return {}
	var pts: Array = []
	for dz in range(-60, 61, 4):
		for dx in range(-60, 61, 4):
			pts.append(Vector2(at.x + dx, at.y + dz))
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		var da := a.distance_squared_to(at)
		var db := b.distance_squared_to(at)
		if da != db:
			return da < db
		return a.x < b.x if a.x != b.x else a.y < b.y)
	for p: Vector2 in pts:
		var from := Vector3(p.x, 1.4, p.y)
		if not is_nan(flats.land_at(from)) and flats.on_road(from, 1.0):
			continue
		for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var hit := _ray(from, from + dir * 4.0)
			if hit.is_empty() or hit.normal.dot(-dir) < 0.98:
				continue
			var n: Vector3 = -dir
			var probe: Vector3 = hit.position + n * 0.6
			var down := _ray(probe + Vector3(0, 1.0, 0), probe + Vector3(0, -2.0, 0))
			if down.is_empty():
				continue
			var spot := _wall_spot(Vector3(hit.position.x, down.position.y, hit.position.z), n, 2.55, 3.0)
			if spot.is_empty() or flats.on_road(spot["stand"], 0.5):
				continue
			var near_road := false
			for k in range(2, 15, 2):
				if flats.on_road(spot["stand"] + n * float(k), 0.0):
					near_road = true
					break
			if near_road:
				return spot
	return {}


## A tower's lobby door (5 Dec, the tower penthouses): rays from 40 m out towards the tower's centre `at` (world x, z)
## at the level `y` of the street or deck round it, sixteen headings, nearest the heading's line first; a wall counts
## only if the roof over it is at least `tall` high (it is that tower, not one in front). Proven by `_wall_spot`.
func _tower_wall(at: Vector2, y: float, tall: float) -> Dictionary:
	var c := Vector3(at.x, y + 1.4, at.y)
	var walls: Array = []          # [distance from the centre, heading, offset, hit position, normal]
	for k in 16:
		var dir := Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0))
		var side := Vector3.UP.cross(dir)
		for j in 5:
			var off: float = [0.0, 2.5, -2.5, 5.0, -5.0][j]
			var hit := _ray(c + dir * 40.0 + side * off, c + side * off)
			if hit.is_empty() or absf(hit.normal.y) > 0.1:
				continue
			var n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
			var inside: Vector3 = hit.position - n * 1.0
			var roof := _ray(Vector3(inside.x, 900.0, inside.z), Vector3(inside.x, y, inside.z))
			if roof.is_empty() or roof.position.y < tall:
				continue
			walls.append([Vector2(hit.position.x, hit.position.z).distance_to(at), k, j, hit.position, n])
	walls.sort_custom(_by_cost)    # nearest the centre first: that tower's own wall, not one in front of it
	for wl in walls:
		var p: Vector3 = wl[3]
		var n: Vector3 = wl[4]
		var probe: Vector3 = p + n * 0.6
		var down := _ray(probe + Vector3(0, 0.5, 0), probe + Vector3(0, -3.0, 0))
		if down.is_empty():
			continue
		var spot := _wall_spot(Vector3(p.x, down.position.y, p.z), n, 2.55, 3.0)
		if not spot.is_empty():
			return spot
	return {}


static func _by_cost(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	if a[1] != b[1]:
		return a[1] < b[1]
	return a[2] < b[2]


## Off the deck's carriageways: ROAD either side of a raised street's line (both lines at a crossing).
func _deck_walkway(upper, p: Vector3) -> bool:
	var kind := str(upper.tiles.get(upper.tile_of(p), ""))
	var lx := roundf((p.x + 56.0) / 28.0) * 28.0 - 56.0
	var lz := roundf((p.z + 56.0) / 28.0) * 28.0 - 56.0
	var near_x: bool = absf(p.x - lx) < upper.ROAD + 0.6
	var near_z: bool = absf(p.z - lz) < upper.ROAD + 0.6
	if kind == "crossing":
		return not near_x and not near_z
	if kind == "street":
		var t: Vector2i = upper.tile_of(p)
		return not (near_z if t.x % 2 == 1 else near_x)
	return true


## The Heights: a wall of one of the village's houses on stilts, the nearest to a point that moves with n. Their
## floors stand above the slope, so these doors get steps.
func _heights_wall(n: int) -> Dictionary:
	var heights = w.heights
	if heights == null:
		return {}
	var base := Vector3(-330.0 - float(n) * 22.0, 0, -220.0 - float(n) * 14.0)
	var pts: Array = []
	for dz in range(-60, 61, 2):
		for dx in range(-50, 51, 2):
			pts.append(base + Vector3(dx, 0, dz))
	pts.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		var da := a.distance_squared_to(base)
		var db := b.distance_squared_to(base)
		if da != db:
			return da < db
		return a.x < b.x if a.x != b.x else a.z < b.z)
	for p: Vector3 in pts:
		var gy: float = heights.land_at(p)
		if is_nan(gy) or gy < 1.5:
			continue
		for dir in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)]:
			var from := Vector3(p.x, gy + 2.2, p.z)
			var hit := _ray(from, from + dir * 2.6)
			if hit.is_empty() or absf(hit.normal.y) > 0.1 or hit.normal.dot(-dir) < 0.9:
				continue
			var nrm := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
			# The wall's bottom: the house's floor.
			var foot_y := NAN
			var y := gy - 0.4
			while y < gy + 2.2:
				var q := _ray(Vector3(p.x, y, p.z), Vector3(p.x, y, p.z) + dir * 2.6)
				if not q.is_empty() and q.normal.dot(nrm) > 0.98 and absf((q.position - hit.position).dot(nrm)) < 0.05:
					foot_y = y
					break
				y += 0.05
			if is_nan(foot_y):
				continue
			var wall := Vector3(hit.position.x, foot_y, hit.position.z)
			if _taken.any(func(q: Vector2) -> bool: return q.distance_to(Vector2(wall.x, wall.z)) < 12.0):
				continue                  # one door to a house
			var spot := _wall_spot(wall, nrm, 2.55, 3.0)
			if not spot.is_empty():
				return spot
	return {}


## A door at `wall` (the foot of the doorway, on the wall's face) in a wall facing `n`, if the wall is really there
## (solid, flat and tall round the doorway, nothing hung in front of it), and the player's spot in front is open,
## floored and in reach. `room` caps how far out that spot may go (the kerb). `canopy`: its height over the foot,
## 0 for none. The spot is snapped to the wall's real face.
func _wall_spot(wall: Vector3, n: Vector3, canopy: float, room: float) -> Dictionary:
	n = Vector3(n.x, 0, n.z).normalized()
	var t := Vector3.UP.cross(n)
	var face := NAN
	for h in [0.3, 1.0, 1.9, 2.6]:
		for s in [-0.6, 0.0, 0.6]:
			var from: Vector3 = wall + n * 0.8 + t * s + Vector3(0, h, 0)
			var hit := _ray(from, from - n * 1.5)
			if hit.is_empty() or hit.normal.dot(n) < 0.98:
				return {}
			var d: float = (hit.position - wall).dot(n)
			if is_nan(face):
				face = d
			elif absf(d - face) > 0.06:
				return {}
	if absf(face) > 0.35:
		return {}
	var foot: Vector3 = wall + n * face
	# Something above the doorway, on the wall or under the eaves, would cut the frame or the canopy.
	var above: Vector3 = foot + n * 0.6 + Vector3(0, 2.5, 0)
	if not _ray(above, above + n * 0.8).is_empty() or not _ray(above, above - n * 0.55).is_empty():
		return {}
	# The ground in front, steps if the doorway is above it.
	var probe: Vector3 = foot + n * 1.0
	var down := _ray(probe + Vector3(0, 1.0, 0), probe + Vector3(0, -3.0, 0))
	if down.is_empty() or down.normal.y < 0.8:
		return {}
	var lift: float = foot.y - down.position.y
	if lift < -0.3 or lift > 1.0:
		return {}
	lift = maxf(lift, 0.0)
	var steps := ceili(lift / 0.3) if lift > STEP_FROM else 0
	var out := minf(maxf(STAND_OUT, DOOR_IN + FRAME_DEPTH / 2.0 + 0.34 * float(steps) + 0.55), room)
	if out < 1.0 or out < DOOR_IN + FRAME_DEPTH / 2.0 + 0.34 * float(steps) + 0.4:
		return {}
	var stand: Vector3 = foot + n * out
	var floor_hit := _ray(stand + Vector3(0, 1.2, 0), stand + Vector3(0, -3.0, 0))
	if floor_hit.is_empty() or floor_hit.normal.y < 0.8:
		return {}
	stand.y = floor_hit.position.y + 0.12
	if _crowded(foot) or _crowded(stand):
		return {}
	if w.roads != null and w.roads.blocks_street(stand):
		return {}
	if _solid(stand + Vector3(0, 0.85, 0)) or _solid(stand + Vector3(0, 1.5, 0)):
		return {}
	# Nothing between the player's spot and the door, at the knee and the chest.
	for h in [0.5, 1.2]:
		var to: Vector3 = foot + n * 0.3 + Vector3(0, maxf(h, 0.5 + lift), 0)
		if not _ray(stand + Vector3(0, h, 0), to).is_empty():
			return {}
	# A clear way out: no lamp post or column straight in front of the doorway (posts that are not solid too).
	for side in [-0.55, -0.2, 0.2, 0.55]:
		var from: Vector3 = foot + n * 0.3 + t * side + Vector3(0, 1.2 + lift, 0)
		if not _ray(from, from + n * CLEAR_OUT).is_empty():
			return {}
	for post: Vector3 in _lamp_posts():
		if absf(post.y - foot.y) > 3.0:
			continue
		var rel := Vector3(post.x - foot.x, 0, post.z - foot.z)
		if rel.dot(n) > -0.2 and rel.dot(n) < CLEAR_OUT + 0.3 and absf(rel.dot(t)) < 1.0:
			return {}
	var thin_x := absf(n.x) > absf(n.z)
	return {"door": foot + Vector3(0, 1.25, 0), "foot": foot, "n": n, "stand": stand, "yaw": atan2(n.x, n.z),
		"axis": "x" if thin_x else "z", "canopy": canopy, "lift": lift}


var _posts: Array = []
var _posts_read := false


## Street lamp posts, solid or not: the island's (1.6 m in from their light, as groundfloor.gd finds them) and the
## ward's (groundfloor.gd reads them back from detail.gd).
func _lamp_posts() -> Array:
	if _posts_read:
		return _posts
	_posts_read = true
	if w.has_meta("gf_ward_posts"):
		_posts.append_array(w.get_meta("gf_ward_posts"))
	var isl = w.island
	if isl != null:
		for p: Vector3 in isl.lights_pos:
			if not is_equal_approx(p.y, 4.2):
				continue
			var cell: Vector2i = w.cell_at(p)
			var off := p - Vector3(w.block_centre(cell.x), p.y, w.block_centre(cell.y))
			var out := Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
			var foot := p - out * 1.6
			_posts.append(Vector3(foot.x, 0.0, foot.z))
	return _posts


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	return w.get_world_3d().direct_space_state.intersect_ray(q)


func _zone_spot(door: Dictionary) -> Dictionary:
	var cells := _cells(str(door.get("zone", "ward")))
	if cells.is_empty():
		return {}
	var cell: Vector2i = cells[int(door.get("n", 0)) % cells.size()]
	var first := str(door.get("face", "s"))
	var faces: Array[String] = [first]
	for f in ["n", "s", "e", "w"]:
		if f != first:
			faces.append(f)
	for face in faces:
		var spot := _try_face(cell, face, float(door.get("along", 0.0)), 0.0)
		if not spot.is_empty():
			return spot
	return {}


func _cells(zone: String) -> Array:
	var out: Array = []
	for k in w.island.zone.keys():
		if str(w.island.zone[k]) != zone:
			continue
		if k == Island.HOME or k == Island.SPIRE or k == Island.ZIGGURAT:
			continue
		out.append(k)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * 40 + a.y < b.x * 40 + b.y)
	return out


func _try_face(cell: Vector2i, face: String, along: float, ground_y: float) -> Dictionary:
	var centre := Vector3(w.block_centre(cell.x), ground_y, w.block_centre(cell.y))
	var outward := Vector3.ZERO
	var tangent := Vector3.ZERO
	match face:
		"n":
			outward = Vector3(0, 0, -1)
			tangent = Vector3(1, 0, 0)
		"s":
			outward = Vector3(0, 0, 1)
			tangent = Vector3(1, 0, 0)
		"e":
			outward = Vector3(1, 0, 0)
			tangent = Vector3(0, 0, 1)
		_:
			outward = Vector3(-1, 0, 0)
			tangent = Vector3(0, 0, 1)
	var edge: float = float(w.BLOCK) * 0.5 + 1.05
	for step in [0.0, 2.4, -2.4, 4.8, -4.8, 6.4]:
		var at: Vector3 = centre + outward * edge + tangent * (along + float(step))
		at.y = ground_y + 1.25
		var stand: Vector3 = at + outward * 1.65
		stand.y = ground_y + 0.12
		if not _stand_ok(at, stand):
			continue
		var axis := "z" if face == "n" or face == "s" else "x"
		return {"door": at, "stand": stand, "yaw": atan2(outward.x, outward.z), "axis": axis}
	return {}


func _deck_spot() -> Dictionary:
	var upper = w.island.upper
	var pts: Array[Vector3] = []
	for x in [112.0, 140.0, 168.0]:
		var z := 88.0
		while z < 176.0:
			pts.append(Vector3(x, 12.2, z))
			z += 7.0
	for z in [112.0, 140.0, 168.0]:
		var x := 96.0
		while x < 200.0:
			pts.append(Vector3(x, 12.2, z))
			x += 7.0
	for p in pts:
		if not upper.on_deck(p):
			continue
		for side in [Vector3(2.0, 0, 0), Vector3(-2.0, 0, 0), Vector3(0, 0, 2.0), Vector3(0, 0, -2.0)]:
			var stand: Vector3 = p + side
			stand.y = 12.15
			if not upper.on_deck(stand):
				continue
			var door := Vector3(p.x, 13.25, p.z)
			if not _stand_ok(door, stand):
				continue
			var outward: Vector3 = side.normalized()
			return {"door": door, "stand": stand, "yaw": atan2(outward.x, outward.z), "axis": "z"}
	return _zone_spot({"zone": "core", "n": 0, "face": "s", "along": 0.0})


## A spot for a kiosk on the Crown deck's walkway, beside a raised street (`_deck_spot` gives the street's middle, which
## put the CROWN CURIOS kiosk in the carriageway at the top of the north ramp: the road audit, 2 Dec 2026).
func _deck_walk_spot() -> Dictionary:
	var upper = w.island.upper
	for x in [112.0, 140.0, 168.0]:
		var z := 88.0
		while z < 176.0:
			for sx in [1.0, -1.0]:
				var spot := _deck_walk_try(upper, Vector3(x, 12.2, z), Vector3(sx, 0, 0))
				if not spot.is_empty():
					return spot
			z += 7.0
	return _deck_spot()


func _deck_walk_try(upper, p: Vector3, out: Vector3) -> Dictionary:
	var door: Vector3 = p + out * (upper.ROAD + 1.3)
	var stand: Vector3 = p + out * (upper.ROAD - 0.2)
	door.y = 13.25
	stand.y = 12.15
	if not upper.on_deck(Vector3(door.x, 12.15, door.z)) or not _deck_walkway(upper, door) or not upper.on_deck(stand):
		return {}
	if not _stand_ok(door, stand):
		return {}
	return {"door": door, "stand": stand, "yaw": atan2(-out.x, -out.z), "axis": "x"}


func _heights_spot(n: int) -> Dictionary:
	var heights = w.heights
	if heights == null:
		return _zone_spot({"zone": "ward", "n": 6, "face": "n", "along": 0.0})
	var base := Vector3(-330.0 - float(n) * 22.0, 0, -220.0 - float(n) * 14.0)
	for dz in range(-20, 24, 4):
		for dx in range(-16, 28, 4):
			var p := base + Vector3(dx, 0, dz)
			var hy: float = heights.land_at(p)
			if is_nan(hy) or hy < 2.0 or hy > 14.0:
				continue
			var door := Vector3(p.x, hy + 1.25, p.z)
			var stand := Vector3(p.x + 1.7, hy + 0.12, p.z)
			var stand_y: float = heights.land_at(stand)
			if is_nan(stand_y):
				continue
			stand.y = stand_y + 0.12
			if not _stand_ok(door, stand):
				continue
			return {"door": door, "stand": stand, "yaw": PI / 2.0, "axis": "x"}
	return _zone_spot({"zone": "ward", "n": 6, "face": "n", "along": 1.0})


func _stand_ok(door: Vector3, stand: Vector3) -> bool:
	if _crowded(door) or _crowded(stand):
		return false
	if w.roads != null and w.roads.blocks_street(stand):
		return false
	if _solid(stand + Vector3(0, 0.85, 0)) or _solid(door):
		return false
	return _has_floor(stand)


func _crowded(p: Vector3) -> bool:
	var here := Vector2(p.x, p.z)
	for q in [w.street_door_pos, w.terminal_pos, w.stall_pos]:
		if here.distance_to(Vector2(q.x, q.z)) < 4.2:
			return true
	for q in _taken:
		if here.distance_to(q) < 3.2:
			return true
	return false


func _solid(p: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = 0.32
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), p)
	return not w.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _has_floor(p: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), p + Vector3(0, -2.2, 0))
	var hit: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	return absf(hit.position.y - (p.y - 0.12)) < 0.8


# --- decorate -----------------------------------------------------------------

func open_board(focus := "") -> void:
	ui = "listings"
	note = ""
	if focus != "":
		var at := order.find(focus)
		if at >= 0:
			list_i = at
	_show_board()


func open_decorate() -> void:
	if inside_id == "" or not owns(inside_id):
		Game.message.emit("Decorate is for a home you own.")
		return
	ui = "catalogue"
	note = ""
	cat_i = 0
	_show_board()


func _show_board() -> void:
	Game.paused = true
	board.visible = true
	board.queue_redraw()


func _close_ui() -> void:
	_cancel_hold(false)
	ui = ""
	Game.paused = false
	if board != null:
		board.visible = false


func input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_joy(event.button_index)
		return
	if event is InputEventJoypadMotion:
		_joy_axis(event)
		return
	if event is InputEventMouseMotion and ui == "place" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative)
		_ray_place()
		return
	if event is InputEventMouseButton and event.pressed and ui == "place":
		if event.button_index == MOUSE_BUTTON_LEFT:
			_confirm()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_pickup()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event.physical_keycode)


func _joy(button: int) -> void:
	match button:
		JOY_BUTTON_A:
			_key(KEY_E if ui != "listings" else KEY_E)
		JOY_BUTTON_B:
			_key(KEY_ESCAPE)
		JOY_BUTTON_X:
			_key(KEY_ENTER if ui == "listings" else KEY_X)
		JOY_BUTTON_Y:
			_key(KEY_H if ui == "listings" else KEY_TAB)
		JOY_BUTTON_LEFT_SHOULDER:
			_key(KEY_F if ui == "listings" else (KEY_A if ui == "catalogue" else KEY_Q))
		JOY_BUTTON_RIGHT_SHOULDER:
			_key(KEY_D if ui == "catalogue" else KEY_R)
		JOY_BUTTON_DPAD_UP:
			_key(KEY_W)
		JOY_BUTTON_DPAD_DOWN:
			_key(KEY_S)
		JOY_BUTTON_DPAD_LEFT:
			_key(KEY_A)
		JOY_BUTTON_DPAD_RIGHT:
			_key(KEY_D)
		JOY_BUTTON_RIGHT_STICK:
			_key(KEY_Z)


func _joy_axis(event: InputEventJoypadMotion) -> void:
	if ui != "place" and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		var dir := 1 if event.axis_value > 0.7 else (-1 if event.axis_value < -0.7 else 0)
		var prev := int(_flick.get(event.axis, 0))
		if dir == 0:
			_flick[event.axis] = 0
		elif dir != prev:
			_flick[event.axis] = dir
			if event.axis == JOY_AXIS_LEFT_Y:
				_key(KEY_S if dir > 0 else KEY_W)
			else:
				_key(KEY_D if dir > 0 else KEY_A)
	elif ui == "place" and (event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y):
		pass


func _key(key: int) -> void:
	if ui == "listings":
		_key_list(key)
	elif ui == "catalogue":
		_key_cat(key)
	elif ui == "place":
		_key_place(key)
	elif ui == "read":
		if key == KEY_ESCAPE or key == KEY_E or key == KEY_ENTER:
			_close_ui()
	elif ui == "shop":
		_key_shop(key)
	elif ui == "finish":
		_key_finish(key)
	if board != null:
		board.queue_redraw()


func _key_list(key: int) -> void:
	if key == KEY_ESCAPE:
		_close_ui()
	elif key == KEY_W or key == KEY_UP:
		list_i = (list_i + order.size() - 1) % order.size()
		note = ""
	elif key == KEY_S or key == KEY_DOWN:
		list_i = (list_i + 1) % order.size()
		note = ""
	elif key == KEY_E:
		buy(order[list_i], false)
	elif key == KEY_F:
		buy(order[list_i], true)
	elif key == KEY_ENTER or key == KEY_KP_ENTER:
		var id := order[list_i]
		if player != null and player.vehicle != null:
			note = "PARK FIRST"     # opened from the phone at the wheel: a visit would leave the vehicle behind
			return
		_close_ui()
		enter(id)
	elif key == KEY_H:
		var id := order[list_i]
		if owns(id):
			make_home(id)
		else:
			note = "BUY IT FIRST"


func _key_cat(key: int) -> void:
	var list := items(cat_name)
	if key == KEY_ESCAPE:
		_close_ui()
	elif key == KEY_A or key == KEY_LEFT:
		var i := CATS.find(cat_name)
		cat_name = CATS[(i + CATS.size() - 1) % CATS.size()]
		cat_i = 0
		note = ""
	elif key == KEY_D or key == KEY_RIGHT:
		var i := CATS.find(cat_name)
		cat_name = CATS[(i + 1) % CATS.size()]
		cat_i = 0
		note = ""
	elif key == KEY_W or key == KEY_UP:
		if not list.is_empty():
			cat_i = (cat_i + list.size() - 1) % list.size()
	elif key == KEY_S or key == KEY_DOWN:
		if not list.is_empty():
			cat_i = (cat_i + 1) % list.size()
	elif key == KEY_G:
		_open_finish()
	elif key == KEY_E or key == KEY_ENTER or key == KEY_KP_ENTER:
		if not list.is_empty():
			_begin(str(list[cat_i]["id"]))


func _key_place(key: int) -> void:
	if key == KEY_ESCAPE or key == KEY_TAB:
		_cancel_hold(false)
		if key == KEY_ESCAPE:
			ui = "catalogue"
		else:
			ui = "catalogue"
		note = ""
	elif key == KEY_E or key == KEY_ENTER or key == KEY_KP_ENTER:
		_confirm()
	elif key == KEY_Q:
		_turn(-1)
	elif key == KEY_R:
		_turn(1)
	elif key == KEY_X:
		_pickup()
	elif key == KEY_Z or key == KEY_BACKSPACE or key == KEY_DELETE:
		_sell()
	elif key == KEY_T:
		_cycle_tint()
	elif key == KEY_G:
		_open_finish()


func _begin(id: String) -> void:
	held_id = id
	held_from = -1
	held_tint = ""
	ui = "place"
	wall_y = 1.15
	var home: Dictionary = places[inside_id]
	var forward := Vector3(-sin(home["spawn_yaw"]), 0, -cos(home["spawn_yaw"]))
	ghost_pos = home["spawn"] + forward * 1.4
	ghost_yaw = 0.0
	note = ""
	_show_ghost()


func _confirm() -> void:
	if held_id == "":
		note = "PICK FROM THE LIST"
		return
	var item := Catalogue.get_item(held_id)
	var pos := _resolved()
	if not fits(inside_id, item, pos, ghost_yaw, held_from):
		note = "DOESN'T FIT"
		ghost_ok = false
		return
	if held_from < 0:
		var using_token := int(tokens.get(held_id, 0)) > 0
		if bool(item.get("rare", false)) and not using_token:
			note = "ONLY AT A SHOP"
			return
		var price := 0 if using_token else int(item["price"])
		if Game.credits < price:
			note = "NOT ENOUGH CREDITS"
			return
		Game.credits -= price
		if using_token:
			tokens[held_id] = int(tokens[held_id]) - 1
			if int(tokens[held_id]) <= 0:
				tokens.erase(held_id)
		if not layouts.has(inside_id):
			layouts[inside_id] = []
		layouts[inside_id].append({
			"id": held_id, "x": pos.x, "y": pos.y, "z": pos.z, "yaw": ghost_yaw, "tint": held_tint,
		})
		if not places[inside_id].has("props"):
			places[inside_id]["props"] = []
		places[inside_id]["props"].append(Build.make_prop(places[inside_id], item, pos, ghost_yaw, held_tint))
		note = "PLACED" if price == 0 else "PLACED -%d" % price
		Game.message.emit("%s placed. -%d cr" % [str(item["name"]), price])
	else:
		var rec: Dictionary = layouts[inside_id][held_from]
		rec["x"] = pos.x
		rec["y"] = pos.y
		rec["z"] = pos.z
		rec["yaw"] = ghost_yaw
		rec["tint"] = held_tint
		var node: Node3D = places[inside_id]["props"][held_from]
		if is_instance_valid(node):
			node.queue_free()
		places[inside_id]["props"][held_from] = Build.make_prop(places[inside_id], item, pos, ghost_yaw, held_tint)
		held_from = -1
		held_id = ""
		_free_ghost()
		note = "MOVED"
	_write()


func _pickup() -> void:
	if held_id != "" and held_from < 0:
		held_id = ""
		_free_ghost()
		note = "CANCELLED"
		return
	if held_from >= 0:
		places[inside_id]["props"][held_from].visible = true
		held_from = -1
		held_id = ""
		_free_ghost()
		note = "PUT BACK"
		return
	var idx := _item_near(_cursor())
	if idx < 0:
		note = "NOTHING THERE"
		return
	var rec: Dictionary = layouts[inside_id][idx]
	held_from = idx
	held_id = str(rec["id"])
	ghost_pos = Vector3(rec["x"], rec["y"], rec["z"])
	ghost_yaw = float(rec["yaw"])
	held_tint = str(rec.get("tint", ""))
	wall_y = rec["y"]
	places[inside_id]["props"][idx].visible = false
	_show_ghost()
	note = "MOVING"


func _sell() -> void:
	var idx := held_from if held_from >= 0 else _item_near(_cursor())
	if idx < 0:
		note = "NOTHING TO SELL"
		return
	var rec: Dictionary = layouts[inside_id][idx]
	var item := Catalogue.get_item(str(rec["id"]))
	if item.is_empty():
		return
	var refund := 0 if int(item["price"]) <= 0 else maxi(1, int(item["price"]) / 2)
	Game.credits += refund
	if bool(item.get("rare", false)):
		stock[str(item["id"])] = int(stock.get(str(item["id"]), 0)) + 1
		note = "BACK ON THE STALL"
	var node: Node3D = places[inside_id]["props"][idx]
	if is_instance_valid(node):
		node.queue_free()
	places[inside_id]["props"].remove_at(idx)
	layouts[inside_id].remove_at(idx)
	if held_from == idx:
		held_from = -1
		held_id = ""
		_free_ghost()
	elif held_from > idx:
		held_from -= 1
	note = "SOLD +%d" % refund
	if bool(item.get("rare", false)):
		note = "SOLD +%d, BACK ON THE STALL" % refund
	Game.message.emit("Sold %s. +%d cr" % [str(item["name"]), refund])
	_write()


func _cycle_tint() -> void:
	var i := TINTS.find(held_tint)
	if i < 0:
		i = 0
	held_tint = TINTS[(i + 1) % TINTS.size()]
	note = "TINT %s" % ("NONE" if held_tint == "" else held_tint.to_upper())
	_show_ghost()


func _open_finish() -> void:
	if inside_id == "" or not owns(inside_id):
		return
	ui = "finish"
	finish_i = 0
	note = ""
	_show_board()


func _key_finish(key: int) -> void:
	var kind := finish_kind if finish_side == "" or finish_kind != "wall" else "wall"
	var list := Finishes.of_kind(kind)
	if key == KEY_ESCAPE:
		ui = "catalogue"
		note = ""
	elif key == KEY_A or key == KEY_LEFT or key == KEY_D or key == KEY_RIGHT:
		var kinds := ["floor", "wall", "ceil"]
		var ki := kinds.find(finish_kind)
		var step := -1 if key == KEY_A or key == KEY_LEFT else 1
		finish_kind = kinds[(ki + step + kinds.size()) % kinds.size()]
		finish_i = 0
	elif key == KEY_Q:
		finish_room = maxi(0, finish_room - 1)
	elif key == KEY_R:
		var rooms: Array = places[inside_id]["rooms"]
		finish_room = mini(rooms.size() - 1, finish_room + 1)
	elif key == KEY_Z:
		var sides := ["n", "s", "e", "w"]
		var si := sides.find(finish_side)
		finish_side = sides[(si + 1) % sides.size()]
	elif key == KEY_W or key == KEY_UP:
		if not list.is_empty():
			finish_i = (finish_i + list.size() - 1) % list.size()
	elif key == KEY_S or key == KEY_DOWN:
		if not list.is_empty():
			finish_i = (finish_i + 1) % list.size()
	elif key == KEY_E or key == KEY_ENTER:
		if list.is_empty():
			return
		finish_i = clampi(finish_i, 0, list.size() - 1)
		var slot_kind := finish_side if finish_kind == "wall" else finish_kind
		apply_finish(inside_id, finish_room, slot_kind, str(list[finish_i]["id"]))


func apply_finish(home_id: String, room_i: int, slot_kind: String, finish_id: String) -> bool:
	var fin := Finishes.get_finish(finish_id)
	if fin.is_empty() or not places.has(home_id):
		return false
	var expect := "wall" if slot_kind in ["n", "s", "e", "w"] else slot_kind
	if str(fin["kind"]) != expect:
		note = "WRONG SURFACE"
		return false
	var price := int(fin["price"])
	if Game.credits < price:
		note = "NOT ENOUGH CREDITS"
		return false
	Game.credits -= price
	if not finishes.has(home_id):
		finishes[home_id] = {}
	var slot := "%d:%s" % [room_i, slot_kind]
	finishes[home_id][slot] = finish_id
	_paint_slot(home_id, slot, str(fin["mat"]))
	note = "APPLIED %s -%d" % [str(fin["name"]), price]
	_write()
	return true


func _paint_saved(id: String) -> void:
	var map = finishes.get(id, {})
	if typeof(map) != TYPE_DICTIONARY:
		return
	for slot in map.keys():
		var fin := Finishes.get_finish(str(map[slot]))
		if fin.is_empty():
			continue
		_paint_slot(id, str(slot), str(fin["mat"]))


func _paint_slot(id: String, slot: String, mat_key: String) -> void:
	var home: Dictionary = places[id]
	var skin: Dictionary = home.get("skin", {})
	var nodes: Array = skin.get(slot, [])
	var mat := Build._mat(home, "shell:" + mat_key)     # laid in the world like the rest of the shell
	for node in nodes:
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = mat


func comfort_score(id: String) -> int:
	if not places.has(id):
		return 0
	var score := 0
	var cats := {}
	for rec in layouts.get(id, []):
		var item := Catalogue.get_item(str(rec.get("id", "")))
		if item.is_empty():
			continue
		score += mini(int(item["price"]), 240) / 8
		cats[str(item["cat"])] = true
		if str(item.get("glow", "")) != "":
			score += 4
		if bool(item.get("rare", false)):
			score += 28
		if bool(item.get("trophy", false)):
			score += 10
	score += cats.size() * 6
	var map = finishes.get(id, {})
	if typeof(map) == TYPE_DICTIONARY:
		score += map.size() * 4
	if str(places[id].get("mood", "")) == "blackout":
		score = maxi(0, score - 6)
	return score


func tier_need(id: String) -> int:
	if not places.has(id):
		return 0
	var price := int(places[id]["spec"]["price"])
	if price < 500:
		return 12
	if price < 2000:
		return 32
	if price < 6000:
		return 58
	return 88


func comfort_label(id: String) -> String:
	var gap := comfort_score(id) - tier_need(id)
	if gap >= 12:
		return "AHEAD OF THE LEASE"
	if gap >= 0:
		return "FITTING"
	return "BARE FOR THE RENT"


func _apply_comfort(id: String) -> void:
	if id == "" or not owns(id):
		Game.comfort_hunger = 1.0
		Game.comfort_pay = 0.0
		return
	if comfort_score(id) >= tier_need(id):
		Game.comfort_hunger = 0.72
		Game.comfort_pay = 0.05
		Game.message.emit("Well rested. Hunger eases, and tomorrow's fees pay a little more.")
	else:
		Game.comfort_hunger = 1.0
		Game.comfort_pay = 0.0
		Game.message.emit("You slept, but the place still feels bare.")


func _cycle_fish(node: Node3D) -> void:
	var kinds := ["koi", "neon", "ghost", "gold"]
	var i := int(node.get_meta("fish_kind", 0))
	i = (i + 1) % kinds.size()
	node.set_meta("fish_kind", i)
	var col := Color(1, 0.45, 0.55)
	match kinds[i]:
		"neon": col = Color(0.3, 1, 0.85)
		"ghost": col = Color(0.7, 0.7, 1)
		"gold": col = Color(1, 0.8, 0.3)
	for child in node.get_children():
		if not str(child.name).begins_with("fish"):
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).material_override is ShaderMaterial:
			var m: ShaderMaterial = ((child as MeshInstance3D).material_override as ShaderMaterial).duplicate()
			m.set_shader_parameter("tint", col)
			(child as MeshInstance3D).material_override = m
	Game.message.emit("The tank holds %s." % kinds[i])


func _wander_pet(node: Node3D, home: Dictionary, delta: float) -> void:
	var wait := float(node.get_meta("pet_wait", 0.0)) - delta
	var goal: Vector3 = node.get_meta("pet_goal", node.position)
	var greet := float(home.get("greet", 0.0))
	if greet > 0.0:
		home["greet"] = greet - delta
		var local: Vector3 = player.global_position - (home["root"] as Node3D).global_position
		goal = Vector3(local.x, node.position.y, local.z)
		if greet < 2.6 and greet > 2.4 and str(node.name) == "cat_loaf":
			Game.message.emit("The cat notices you.")
		elif greet < 2.6 and greet > 2.4:
			Game.message.emit("The pet rolls over to meet you.")
	elif wait <= 0.0:
		goal = _pet_goal(node, home)
		wait = randf_range(1.4, 3.2)
	node.set_meta("pet_wait", wait)
	node.set_meta("pet_goal", goal)
	var flat := Vector3(goal.x, node.position.y, goal.z)
	var step := flat - node.position
	step.y = 0.0
	if step.length() > 0.08:
		var move := step.normalized() * minf(step.length(), delta * 0.7)
		node.position += move
		node.set_meta("base_yaw", atan2(move.x, move.z))
	var base_y := float(node.get_meta("base_y", node.position.y))
	var base_yaw := float(node.get_meta("base_yaw", node.rotation.y))
	node.position.y = base_y + sin(_anim_t * 2.0) * 0.012
	node.rotation.y = base_yaw


func _pet_goal(node: Node3D, home: Dictionary) -> Vector3:
	var rooms: Array = home["rooms"]
	if rooms.is_empty():
		return node.position
	var room: Dictionary = rooms[randi() % rooms.size()]
	if room.get("open", false) and rooms.size() > 1:
		room = rooms[0]
	var x := float(room["x"]) + randf_range(-float(room["w"]) * 0.3, float(room["w"]) * 0.3)
	var z := float(room["z"]) + randf_range(-float(room["d"]) * 0.3, float(room["d"]) * 0.3)
	for rec in layouts.get(str(home["id"]), []):
		var item := Catalogue.get_item(str(rec.get("id", "")))
		if item.is_empty():
			continue
		if str(item.get("use", "")) == "sit" or str(item.get("use", "")) == "sleep":
			if randf() < 0.45:
				return Vector3(float(rec["x"]), node.position.y, float(rec["z"]))
	return Vector3(x, node.position.y, z)


func _turn(dir: int) -> void:
	var item := Catalogue.get_item(held_id)
	if item.is_empty():
		return
	if str(item["place"]) == "wall":
		wall_y += STEP * dir
	else:
		ghost_yaw = fposmod(ghost_yaw + 90.0 * dir, 360.0)
	_refresh_ghost()


func _cancel_hold(write_back: bool) -> void:
	if held_from >= 0 and inside_id != "" and held_from < places[inside_id]["props"].size():
		var node: Node3D = places[inside_id]["props"][held_from]
		if is_instance_valid(node):
			node.visible = true
	held_from = -1
	held_id = ""
	_free_ghost()
	if write_back:
		pass


func _show_ghost() -> void:
	_free_ghost()
	var item := Catalogue.get_item(held_id)
	if item.is_empty() or inside_id == "":
		return
	var pos := _resolved()
	ghost = Build.make_prop(places[inside_id], item, pos, ghost_yaw, held_tint)
	for child in ghost.get_children():
		if child is StaticBody3D:
			child.queue_free()
	_refresh_ghost()


func _free_ghost() -> void:
	if ghost != null and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null


func _refresh_ghost() -> void:
	if ghost == null or held_id == "":
		ghost_ok = false
		return
	var item := Catalogue.get_item(held_id)
	var pos := _resolved()
	ghost.position = pos
	ghost.rotation.y = deg_to_rad(ghost_yaw)
	ghost_ok = fits(inside_id, item, pos, ghost_yaw, held_from)
	Build.paint_ghost(ghost, ghost_ok)
	if board != null:
		board.queue_redraw()


func _process(delta: float) -> void:
	_anim_t += delta
	if inside_id != _shown_id:
		_show_inside()
	if inside_id != "" and places.has(inside_id):
		_animate(places[inside_id], delta)
		_push_live_lights(places[inside_id])
		_push_window_light(places[inside_id])
		Shade.sync(places[inside_id])   # contact shadows follow placed, moved and wandering pieces
		_windows(places[inside_id])
	elif _win_lit:
		_clear_window_light()
	if ui == "place":
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if look.length() > 0.15:
			player.look(look * look.length() * 900.0 * delta)
		var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if stick.length() > 0.2:
			var dir: Vector3 = player.global_transform.basis * Vector3(stick.x, 0.0, stick.y)
			nudge.x += dir.x * delta * 3.4
			nudge.y += dir.z * delta * 3.4
			var moved := false
			while absf(nudge.x) >= STEP:
				ghost_pos.x += STEP * signf(nudge.x)
				nudge.x -= STEP * signf(nudge.x)
				moved = true
			while absf(nudge.y) >= STEP:
				ghost_pos.z += STEP * signf(nudge.y)
				nudge.y -= STEP * signf(nudge.y)
				moved = true
			if moved:
				_refresh_ghost()
	if inside_id != "" and player != null and player.has_meta("mats"):
		var home: Dictionary = places[inside_id]
		var lp = home.get("live_pos", home["light_pos"])
		var lc = home.get("live_col", home["light_col"])
		var ln: int = int(home.get("live_n", home["light_n"]))
		for m in player.get_meta("mats"):
			m.set_shader_parameter("light_pos", lp)
			m.set_shader_parameter("light_col", lc)
			m.set_shader_parameter("light_count", ln)


func _ray_place() -> void:
	if held_id == "" or player == null:
		return
	var cam: Camera3D = player.cam
	var origin := cam.global_position
	var dir := -cam.global_transform.basis.z
	var home: Dictionary = places[inside_id]
	var best_t := 80.0
	var best: Vector3 = ghost_pos
	var hit := false
	for room in home["rooms"]:
		var plane_y: float = (home["root"] as Node3D).global_position.y + float(room["y"])
		if absf(dir.y) < 0.02:
			continue
		var t := (plane_y - origin.y) / dir.y
		if t < 0.3 or t > best_t:
			continue
		var at := origin + dir * t
		var local: Vector3 = at - (home["root"] as Node3D).global_position
		if _xz_in(room, local.x, local.z, 0.05):
			best_t = t
			best = local
			hit = true
	if hit:
		ghost_pos.x = best.x
		ghost_pos.z = best.z
		_refresh_ghost()


func _cursor() -> Vector3:
	if held_id != "":
		return _resolved()
	return Vector3(snappedf(ghost_pos.x, STEP), ghost_pos.y, snappedf(ghost_pos.z, STEP))


func _resolved() -> Vector3:
	var item := Catalogue.get_item(held_id)
	if item.is_empty():
		return ghost_pos
	if str(item["place"]) == "wall":
		return _snap_wall(item)
	var floor_y := _floor_at(ghost_pos.x, ghost_pos.z, ghost_pos.y)
	var x := snappedf(ghost_pos.x, STEP)
	var z := snappedf(ghost_pos.z, STEP)
	var top := _surface_top(item, x, z, ghost_yaw)
	var y := top if top >= 0.0 else floor_y
	return Vector3(x, y, z)


func _snap_wall(item: Dictionary) -> Vector3:
	var home: Dictionary = places[inside_id]
	var best_d := 2.2
	var found := false
	var point := Vector2.ZERO
	var inward := Vector2.ZERO
	var floor_y := 0.0
	var ceil_y := 2.4
	for wall in home["walls"]:
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var ab := b - a
		var length := ab.length()
		if length < 0.3:
			continue
		var t := clampf((Vector2(ghost_pos.x, ghost_pos.z) - a).dot(ab) / (length * length), 0.0, 1.0)
		var half := float(item["w"]) * 0.5 + 0.04
		t = clampf(t, half / length, 1.0 - half / length)
		var on: Vector2 = a.lerp(b, t)
		var dist := Vector2(ghost_pos.x, ghost_pos.z).distance_to(on)
		if dist < best_d:
			best_d = dist
			point = on
			inward = wall["in"]
			floor_y = float(wall["floor_y"])
			ceil_y = float(wall["ceil_y"])
			found = true
	if not found:
		return Vector3(ghost_pos.x, wall_y, ghost_pos.z)
	var centre := point + inward * (float(item["d"]) * 0.5 + 0.04)
	var bottom := clampf(wall_y, floor_y + 0.04, ceil_y - float(item["h"]) - 0.04)
	ghost_yaw = rad_to_deg(atan2(inward.x, inward.y))
	return Vector3(centre.x, bottom, centre.y)


func _surface_top(item: Dictionary, x: float, z: float, yaw: float, home_id := "") -> float:
	var hid := home_id if home_id != "" else inside_id
	if str(item["place"]) == "wall" or hid == "" or not layouts.has(hid):
		return -1.0
	var fw := float(item["w"])
	var fd := float(item["d"])
	if int(round(fposmod(yaw, 360.0))) % 180 == 90:
		var swap := fw
		fw = fd
		fd = swap
	var best := -1.0
	var list: Array = layouts[hid]
	for i in list.size():
		if hid == inside_id and i == held_from:
			continue
		var rec: Dictionary = list[i]
		var other := Catalogue.get_item(str(rec["id"]))
		if other.is_empty():
			continue
		var tops: Array = other.get("surfaces", [])
		if tops.is_empty() and float(other.get("surface", 0.0)) > 0.0:
			tops = [other["surface"]]
		if tops.is_empty():
			continue
		var of := _footprint(other, Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"])), float(rec["yaw"]))
		if absf(x - of["x"]) + fw * 0.5 > float(of["w"]) * 0.5 - 0.02:
			continue
		if absf(z - of["z"]) + fd * 0.5 > float(of["d"]) * 0.5 - 0.02:
			continue
		for h in tops:
			var top := float(rec["y"]) + float(h)
			if best < 0.0 or top < best:
				best = top
	return best


func fits(home_id: String, item: Dictionary, pos: Vector3, yaw: float, ignore: int) -> bool:
	if item.is_empty() or not places.has(home_id):
		return false
	var home: Dictionary = places[home_id]
	var foot := _footprint(item, pos, yaw)
	if str(item["place"]) == "wall":
		if not _on_wall(home, item, pos, yaw):
			return false
	else:
		if not _corners_inside(home, foot):
			return false
		if pos.y + float(item["h"]) > _ceiling(home, pos.x, pos.z, pos.y) - 0.04:
			return false
	if _hits_blocked(home, foot):
		return false
	return not _hits_layout(home_id, foot, item, ignore)


func _on_wall(home: Dictionary, item: Dictionary, pos: Vector3, yaw: float) -> bool:
	var inward := Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw)))
	var back := Vector2(pos.x, pos.z) - inward * (float(item["d"]) * 0.5)
	for wall in home["walls"]:
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var ab := b - a
		var length := ab.length()
		if length < 0.2:
			continue
		var t := (back - a).dot(ab) / (length * length)
		if t < -0.02 or t > 1.02:
			continue
		var on: Vector2 = a.lerp(b, clampf(t, 0.0, 1.0))
		if back.distance_to(on) > 0.14:
			continue
		if wall["in"].dot(inward) < 0.75:
			continue
		var along := t * length
		var half := float(item["w"]) * 0.5
		if along - half < -0.05 or along + half > length + 0.05:
			continue
		if pos.y < float(wall["floor_y"]) - 0.05 or pos.y + float(item["h"]) > float(wall["ceil_y"]) + 0.05:
			continue
		var blocked := false
		for hole in wall["holes"]:
			if along + half <= float(hole["t0"]) + 0.03 or along - half >= float(hole["t1"]) - 0.03:
				continue
			var y0 := pos.y - float(wall["floor_y"])
			var y1 := y0 + float(item["h"])
			if y1 > float(hole["y0"]) + 0.03 and y0 < float(hole["y1"]) - 0.03:
				blocked = true
		if blocked:
			continue
		return true
	return false


func _corners_inside(home: Dictionary, foot: Dictionary) -> bool:
	var y := float(foot["y"])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = float(foot["x"]) + float(sx) * (float(foot["w"]) * 0.5 - 0.02)
			var z: float = float(foot["z"]) + float(sz) * (float(foot["d"]) * 0.5 - 0.02)
			if not _in_column(home, x, z, y):
				return false
	return _in_column(home, float(foot["x"]), float(foot["z"]), y)


func _in_column(home: Dictionary, x: float, z: float, y: float) -> bool:
	for room in home["rooms"]:
		if not _xz_in(room, x, z, 0.08):
			continue
		var fy := float(room["y"])
		if y >= fy - 0.25 and y < fy + float(room["h"]) - 0.05:
			return true
	return false


func _in_floor(home: Dictionary, x: float, z: float, y: float) -> bool:
	for room in home["rooms"]:
		if absf(y - float(room["y"])) > 0.45:
			continue
		if _xz_in(room, x, z, 0.1):
			return true
	return false


func _xz_in(room: Dictionary, x: float, z: float, margin: float) -> bool:
	return absf(x - float(room["x"])) <= float(room["w"]) * 0.5 - margin \
		and absf(z - float(room["z"])) <= float(room["d"]) * 0.5 - margin


func _floor_at(x: float, z: float, prefer: float) -> float:
	var home: Dictionary = places[inside_id]
	var best := 0.0
	var found := false
	var best_d := 1000.0
	for room in home["rooms"]:
		if not _xz_in(room, x, z, 0.02):
			continue
		var fy := float(room["y"])
		var d := absf(fy - prefer)
		if not found or d < best_d - 0.05 or (absf(d - best_d) < 0.05 and fy > best):
			best = fy
			best_d = d
			found = true
	return best


func _ceiling(home: Dictionary, x: float, z: float, y: float) -> float:
	var top := y + 8.0
	var found := false
	for room in home["rooms"]:
		if absf(float(room["y"]) - y) > 0.45 or not _xz_in(room, x, z, 0.0):
			continue
		top = minf(top, float(room["y"]) + float(room["h"]))
		found = true
	for room in home["rooms"]:
		var fy := float(room["y"])
		if fy > y + 0.2 and _xz_in(room, x, z, 0.0):
			top = minf(top, fy)
			found = true
	return top if found else y + 2.6


func _hits_blocked(home: Dictionary, foot: Dictionary) -> bool:
	for b in home["blocked"]:
		if not _xz_hit(foot, b):
			continue
		if _range_hit(float(foot["y"]), float(foot["y"]) + float(foot["h"]), float(b["y"]), float(b["y"]) + float(b["h"])):
			return true
	return false


func _hits_layout(home_id: String, foot: Dictionary, item: Dictionary, ignore: int) -> bool:
	if not layouts.has(home_id):
		return false
	var list: Array = layouts[home_id]
	for i in list.size():
		if i == ignore:
			continue
		var rec: Dictionary = list[i]
		var other := Catalogue.get_item(str(rec["id"]))
		if other.is_empty():
			continue
		var of := _footprint(other, Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"])), float(rec["yaw"]))
		if not _xz_hit(foot, of):
			continue
		var flat_a: bool = item.get("flat", false)
		var flat_b: bool = other.get("flat", false)
		if flat_a != flat_b:
			continue
		if _resting_on(float(foot["y"]), other, rec):
			continue
		if _range_hit(float(foot["y"]), float(foot["y"]) + float(foot["h"]), float(of["y"]), float(of["y"]) + float(of["h"])):
			return true
	return false


func _resting_on(y: float, other: Dictionary, rec: Dictionary) -> bool:
	var tops: Array = other.get("surfaces", [])
	if tops.is_empty() and float(other.get("surface", 0.0)) > 0.0:
		tops = [other["surface"]]
	for h in tops:
		if absf(y - (float(rec["y"]) + float(h))) < 0.06:
			return true
	return false


func _footprint(item: Dictionary, pos: Vector3, yaw: float) -> Dictionary:
	var fw := float(item["w"])
	var fd := float(item["d"])
	if int(round(fposmod(yaw, 360.0))) % 180 == 90:
		var swap := fw
		fw = fd
		fd = swap
	return {"x": pos.x, "z": pos.z, "w": fw, "d": fd, "y": pos.y, "h": float(item["h"])}


func _xz_hit(a: Dictionary, b: Dictionary) -> bool:
	return absf(float(a["x"]) - float(b["x"])) < (float(a["w"]) + float(b["w"])) * 0.5 - 0.03 \
		and absf(float(a["z"]) - float(b["z"])) < (float(a["d"]) + float(b["d"])) * 0.5 - 0.03


func _range_hit(a0: float, a1: float, b0: float, b1: float) -> bool:
	return a0 < b1 - 0.02 and b0 < a1 - 0.02


func _item_near(pos: Vector3) -> int:
	if not layouts.has(inside_id):
		return -1
	var best := -1
	var best_d := 0.7
	var list: Array = layouts[inside_id]
	for i in list.size():
		if i == held_from:
			continue
		var rec: Dictionary = list[i]
		var item := Catalogue.get_item(str(rec["id"]))
		if item.is_empty():
			continue
		var foot := _footprint(item, Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"])), float(rec["yaw"]))
		var dx := maxf(absf(pos.x - float(foot["x"])) - float(foot["w"]) * 0.5, 0.0)
		var dz := maxf(absf(pos.z - float(foot["z"])) - float(foot["d"]) * 0.5, 0.0)
		var d := Vector2(dx, dz).length()
		if d < best_d:
			best_d = d
			best = i
	return best


func find_spot(home_id: String, item_id: String) -> Dictionary:
	var item := Catalogue.get_item(item_id)
	var home: Dictionary = places[home_id]
	if item.is_empty():
		return {}
	if str(item["place"]) == "wall":
		for wall in home["walls"]:
			var a: Vector2 = wall["a"]
			var b: Vector2 = wall["b"]
			var length := a.distance_to(b)
			var n := int(length / 0.35)
			for s in maxi(n, 1):
				var t := (float(s) + 0.5) / float(maxi(n, 1))
				var on: Vector2 = a.lerp(b, t)
				var centre: Vector2 = on + wall["in"] * (float(item["d"]) * 0.5 + 0.04)
				var bottom: float = float(wall["floor_y"]) + 1.15
				var pos := Vector3(centre.x, bottom, centre.y)
				var yaw := rad_to_deg(atan2(wall["in"].x, wall["in"].y))
				if fits(home_id, item, pos, yaw, -1):
					return {"pos": pos, "yaw": yaw}
		return {}
	for room in home["rooms"]:
		if room.get("open", false):
			continue
		var x := float(room["x"]) - float(room["w"]) * 0.5 + 0.45
		while x < float(room["x"]) + float(room["w"]) * 0.5 - 0.3:
			var z := float(room["z"]) - float(room["d"]) * 0.5 + 0.45
			while z < float(room["z"]) + float(room["d"]) * 0.5 - 0.3:
				for yaw in [0.0, 90.0]:
					var pos := Vector3(snappedf(x, STEP), float(room["y"]), snappedf(z, STEP))
					if fits(home_id, item, pos, yaw, -1):
						return {"pos": pos, "yaw": yaw}
				z += 0.5
			x += 0.5
	return {}


# --- save ---------------------------------------------------------------------

func _read() -> void:
	var h = Game.housing if Game.get("housing") != null else {}
	if typeof(h) != TYPE_DICTIONARY:
		h = {}
	owned = []
	for id in h.get("owned", []):
		owned.append(str(id))
	home_id = str(h.get("home", ""))
	layouts = {}
	var raw = h.get("layouts", {})
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw.keys():
			var rows: Array = []
			for rec in raw[k]:
				if typeof(rec) != TYPE_DICTIONARY:
					continue
				rows.append({
					"id": str(rec.get("id", "")),
					"x": float(rec.get("x", 0.0)),
					"y": float(rec.get("y", 0.0)),
					"z": float(rec.get("z", 0.0)),
					"yaw": float(rec.get("yaw", 0.0)),
					"title": str(rec.get("title", "")),
					"body": str(rec.get("body", "")),
					"tint": str(rec.get("tint", "")),
				})
			layouts[str(k)] = rows
	tokens = {}
	var raw_tokens = h.get("tokens", {})
	if typeof(raw_tokens) == TYPE_DICTIONARY:
		for k in raw_tokens.keys():
			tokens[str(k)] = int(raw_tokens[k])
	stock = {}
	var raw_stock = h.get("stock", {})
	if typeof(raw_stock) == TYPE_DICTIONARY:
		for k in raw_stock.keys():
			stock[str(k)] = int(raw_stock[k])
	moods = {}
	var raw_moods = h.get("moods", {})
	if typeof(raw_moods) == TYPE_DICTIONARY:
		for k in raw_moods.keys():
			moods[str(k)] = str(raw_moods[k])
	finishes = {}
	var raw_fin = h.get("finishes", {})
	if typeof(raw_fin) == TYPE_DICTIONARY:
		for k in raw_fin.keys():
			if typeof(raw_fin[k]) == TYPE_DICTIONARY:
				finishes[str(k)] = (raw_fin[k] as Dictionary).duplicate()
	Game.comfort_hunger = float(h.get("comfort_hunger", 1.0))
	Game.comfort_pay = float(h.get("comfort_pay", 0.0))
	_ensure_stock()


func _write() -> void:
	for id in places.keys():
		moods[str(id)] = str(places[id].get("mood", moods.get(id, "neon")))
	Game.housing = {
		"owned": owned.duplicate(),
		"home": home_id,
		"layouts": layouts.duplicate(true),
		"tokens": tokens.duplicate(),
		"stock": stock.duplicate(),
		"moods": moods.duplicate(),
		"finishes": finishes.duplicate(true),
		"comfort_hunger": Game.comfort_hunger,
		"comfort_pay": Game.comfort_pay,
	}
	Game.save_game()


func _ensure_stock() -> void:
	for it in Catalogue.all():
		if not bool(it.get("rare", false)):
			continue
		var iid := str(it["id"])
		if not stock.has(iid):
			stock[iid] = 1


func _furnish(id: String) -> void:
	var home: Dictionary = places[id]
	var saved: Array = (layouts.get(id, []) as Array).duplicate(true)
	layouts[id] = []
	var show: Array = []
	var misses: Array[String] = []
	for want in Dressing.wants(id):
		var iid := str(want.get("id", ""))
		var item := Catalogue.get_item(iid)
		if item.is_empty():
			misses.append(iid + ":missing")
			continue
		var yaw := float(want.get("yaw", 0.0))
		var spot: Dictionary = {}
		var why := ""
		if bool(want.get("wall", false)):
			spot = _hang(id, item, float(want.get("x", 0.0)), float(want.get("z", 0.0)))
			why = str(spot.get("why", "wall"))
		else:
			var y := _floor_of(id, float(want.get("x", 0.0)), float(want.get("z", 0.0)))
			if y < -100.0:
				misses.append(iid + ":outside")
				continue
			if bool(want.get("snap", false)):
				var top := _surface_top(item, float(want["x"]), float(want["z"]), yaw, id)
				if top < 0.0:
					misses.append(iid + ":nosnap")
					continue
				y = top
			var pos := Vector3(float(want["x"]), y, float(want["z"]))
			if fits(id, item, pos, yaw, -1):
				spot = {"pos": pos, "yaw": yaw}
			else:
				why = _why_unfit(id, item, pos, yaw)
		if not spot.has("pos"):
			misses.append("%s:%s" % [iid, why])
			continue
		var rec := {
			"id": iid, "x": spot["pos"].x, "y": spot["pos"].y, "z": spot["pos"].z, "yaw": spot["yaw"],
			"title": str(want.get("title", "")), "body": str(want.get("body", "")),
		}
		show.append(rec)
		layouts[id].append(rec)
	home["show"] = show
	home["dress_miss"] = misses
	if not home.has("props"):
		home["props"] = []
	var mood := str(moods.get(id, ""))
	home["mood"] = mood if mood != "" else str(MOOD_FOR.get(id, "neon"))
	if OS.get_environment("LOWLIGHT_MOOD") in MOODS:
		home["mood"] = OS.get_environment("LOWLIGHT_MOOD")   # test hook: every home in that mood (pictures)
	_apply_mood(home)
	_paint_saved(id)
	if owns(id):
		layouts[id] = saved
		_spawn_layout(id)
	else:
		layouts[id] = []
		_spawn_show(id)


func _hang(home_id: String, item: Dictionary, x: float, z: float) -> Dictionary:
	var home: Dictionary = places[home_id]
	var cands: Array = []
	for wall in home["walls"]:
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var ab := b - a
		var length := ab.length()
		if length < 0.3:
			continue
		var t := clampf((Vector2(x, z) - a).dot(ab) / (length * length), 0.0, 1.0)
		var half := float(item["w"]) * 0.5 + 0.04
		if length <= half * 2.0:
			continue
		t = clampf(t, half / length, 1.0 - half / length)
		var on: Vector2 = a.lerp(b, t)
		var dist := Vector2(x, z).distance_to(on)
		if dist > 1.35:
			continue
		cands.append({
			"d": dist, "on": on, "in": wall["in"],
			"floor_y": float(wall["floor_y"]), "ceil_y": float(wall["ceil_y"]),
		})
	if cands.is_empty():
		return {"why": "far"}
	cands.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["d"]) < float(q["d"]))
	var last := "offwall"
	for cand in cands:
		var inward: Vector2 = cand["in"]
		var centre: Vector2 = cand["on"] + inward * (float(item["d"]) * 0.5 + 0.04)
		var yaw := rad_to_deg(atan2(inward.x, inward.y))
		var floor_y := float(cand["floor_y"])
		var ceil_y := float(cand["ceil_y"])
		for lift in [0.22, 0.7, 1.15]:
			var bottom: float = floor_y + float(lift)
			if bottom + float(item["h"]) > ceil_y - 0.04:
				bottom = ceil_y - float(item["h"]) - 0.04
			if bottom < floor_y + 0.02:
				continue
			var pos := Vector3(centre.x, bottom, centre.y)
			if fits(home_id, item, pos, yaw, -1):
				return {"pos": pos, "yaw": yaw}
			last = _why_unfit(home_id, item, pos, yaw)
	return {"why": last}


func _why_unfit(home_id: String, item: Dictionary, pos: Vector3, yaw: float) -> String:
	var home: Dictionary = places[home_id]
	var foot := _footprint(item, pos, yaw)
	if str(item["place"]) == "wall":
		if not _on_wall(home, item, pos, yaw):
			return "offwall"
	else:
		if not _corners_inside(home, foot):
			return "outside"
		if pos.y + float(item["h"]) > _ceiling(home, pos.x, pos.z, pos.y) - 0.04:
			return "ceil"
	if _hits_blocked(home, foot):
		return "blocked"
	if _hits_layout(home_id, foot, item, -1):
		return "overlap"
	return "unfit"


func _floor_of(home_id: String, x: float, z: float) -> float:
	var home: Dictionary = places[home_id]
	var best := 0.0
	var found := false
	for room in home["rooms"]:
		if room.get("open", false):
			continue
		if not _xz_in(room, x, z, 0.02):
			continue
		var fy := float(room["y"])
		if not found or fy < best:
			best = fy
			found = true
	return best if found else -999.0


func _spawn_show(id: String) -> void:
	var home: Dictionary = places[id]
	home["show_nodes"] = []
	for rec in home.get("show", []):
		var item := Catalogue.get_item(str(rec["id"]))
		if item.is_empty():
			continue
		var pos := Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"]))
		var node := Build.make_prop(home, item, pos, float(rec["yaw"]), str(rec.get("tint", "")))
		node.set_meta("show", true)
		_tag_read(node, rec)
		home["show_nodes"].append(node)


func _clear_show(id: String) -> void:
	var home: Dictionary = places[id]
	for n in home.get("show_nodes", []):
		if is_instance_valid(n):
			n.queue_free()
	home["show_nodes"] = []


func _animate(home: Dictionary, delta: float) -> void:
	var nodes: Array = []
	nodes.append_array(home.get("props", []))
	nodes.append_array(home.get("show_nodes", []))
	for node in nodes:
		if not is_instance_valid(node) or str(node.name) == "ghost":
			continue
		var kind := str(node.get_meta("anim", ""))
		if kind == "spin":
			var rotor: Node = node.get_node_or_null("rotor")
			if rotor != null:
				rotor.rotate_y(delta * 5.0)
		elif kind == "fish":
			for child in node.get_children():
				if not str(child.name).begins_with("fish"):
					continue
				var ph := float(child.get_meta("ph", 0.0))
				child.position.x = sin(_anim_t * 1.4 + ph) * 0.22
				child.position.z = cos(_anim_t * 1.1 + ph) * 0.1
		elif kind == "lava":
			for child in node.get_children():
				if not str(child.name).begins_with("blob"):
					continue
				var ph := float(child.get_meta("ph", 0.0))
				child.position.y = 0.16 + fposmod(_anim_t * 0.15 + ph, 1.0) * 0.22
		elif kind == "steam":
			for child in node.get_children():
				if not str(child.name).begins_with("puff"):
					continue
				var ph := float(child.get_meta("ph", 0.0))
				var u := fposmod(_anim_t * 0.35 + ph, 1.0)
				child.position = Vector3(sin(u * TAU) * 0.02, float(node.get_meta("glow_h", 0.2)) + u * 0.35, 0)
		elif kind == "pet" or str(node.name) in ["robot_pet", "cat_loaf", "cat_sit"]:
			_wander_pet(node, home, delta)
		elif kind == "screen":
			pass


## The room's live lights (5 Dec 2026, lighting pass): the listing's lamps first, coloured by the mood (main lamps
## near-white so floors keep their colour, accents carry the mood), then a cool glow just inside every open window
## (the city's light), then glowing pieces, LIGHT_CAP in all.
func _push_live_lights(home: Dictionary) -> void:
	var lp := PackedVector3Array()
	var lc := PackedVector3Array()
	lp.resize(96)
	lc.resize(96)
	var n := 0
	var mood := str(home.get("mood", "neon"))
	var keys: Array = home.get("light_key", [])
	if mood != "blackout":
		var built := mini(int(home["light_n"]), 4)
		var acc := 0
		for i in built:
			var col: Vector3 = home["light_col"][i]
			var lum := col.dot(Vector3(0.3, 0.5, 0.2))
			var key: bool = keys[i] if i < keys.size() else i == 0
			if key:
				match mood:
					"warm":
						col = Vector3(1.0, 0.72, 0.46) * lum * 2.7
					"party":
						col = Vector3(0.9, 0.9, 1.0) * lum * 0.55
					_:
						col = col.lerp(Vector3(0.95, 0.97, 1.0) * lum, 0.62) * 2.6
			else:
				match mood:
					"warm":
						col = Vector3(1.0, 0.55, 0.25) * lum * 1.6
					"party":
						var t := 0.5 + 0.5 * sin(_anim_t * 0.9 + float(acc) * PI)
						col = Vector3(1.0, 0.22, 0.62).lerp(Vector3(0.2, 0.8, 1.0), t) * 1.15
					_:
						col *= 1.4
				acc += 1
			lp[n] = home["light_pos"][i]
			lc[n] = col
			n += 1
		if mood == "party" and acc == 0 and n < LIGHT_CAP:
			# a home with no accent lamp still gets the party's colour: one swinging light at the main lamp
			var t := 0.5 + 0.5 * sin(_anim_t * 0.9)
			lp[n] = home["light_pos"][0] + Vector3(0, -0.3, 0)
			lc[n] = Vector3(1.0, 0.22, 0.62).lerp(Vector3(0.2, 0.8, 1.0), t) * 0.9
			n += 1
	var win_s: float = {"neon": 0.3, "warm": 0.2, "blackout": 0.42, "party": 0.24}.get(mood, 0.3)
	var city: Color = home["spec"]["look"]["city"]
	var cool := Vector3(city.r, city.g, city.b).lerp(Vector3(0.55, 0.72, 1.0), 0.6)
	cool = cool / maxf(cool.dot(Vector3(0.3, 0.5, 0.2)), 0.05) * 0.8
	for win in home.get("windows", []):
		if n >= LIGHT_CAP or n >= 7:
			break
		if not bool(win.get("open", true)):
			continue
		lp[n] = _window_glow(home, win)
		lc[n] = cool * win_s
		n += 1
	var nodes: Array = []
	nodes.append_array(home.get("props", []))
	nodes.append_array(home.get("show_nodes", []))
	for node in nodes:
		if n >= LIGHT_CAP or not is_instance_valid(node):
			break
		var glow := str(node.get_meta("glow", ""))
		if glow == "":
			continue
		var col := _glow_color(glow)
		var strength := 0.55
		if mood == "party":
			strength = 0.75
		elif mood == "blackout":
			strength = 0.45
		if str(node.get_meta("anim", "")) == "flicker":
			strength *= 0.55 + 0.45 * absf(sin(_anim_t * 8.0 + node.position.x * 3.0))
		lp[n] = node.global_position + Vector3(0, float(node.get_meta("glow_h", 0.4)), 0)
		lc[n] = Vector3(col.r, col.g, col.b) * strength
		n += 1
	for key in home["mats"]:
		var m: ShaderMaterial = home["mats"][key]
		m.set_shader_parameter("light_pos", lp)
		m.set_shader_parameter("light_col", lc)
		m.set_shader_parameter("light_count", n)
	home["live_pos"] = lp
	home["live_col"] = lc
	home["live_n"] = n


## The city's light thrown through the windows (18 Dec 2026, interiors pass): each open pane casts a shaped patch
## into the room, slanting down and a little across, with the frame, the mullions and the rain on the glass in it;
## closed blinds cut it into bands (Blade Runner's flat). Drawn per pixel on LIGHTING HIGH only
## (ps1_body.gdshaderinc `window_pass`); LOW keeps the point glow from `_push_live_lights`.
func _push_window_light(home: Dictionary) -> void:
	var mood := str(home.get("mood", "neon"))
	var strength: float = {"neon": 1.45, "warm": 0.9, "blackout": 1.9, "party": 1.1}.get(mood, 1.45)
	var city: Color = home["spec"]["look"]["city"]
	var cool := Vector3(city.r, city.g, city.b).lerp(Vector3(0.6, 0.75, 1.0), 0.55)
	cool = cool / maxf(cool.dot(Vector3(0.3, 0.5, 0.2)), 0.05)
	cool = cool.lerp(Vector3.ONE, 0.35)   # mostly white: the colour is the room's, the light the city's
	var root: Node3D = home["root"]
	var wins: Array = home.get("windows", [])
	# The biggest panes first: four is all the shader takes.
	var order: Array = range(wins.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return float(wins[a]["ww"]) * float(wins[a]["hh"]) > float(wins[b]["ww"]) * float(wins[b]["hh"]))
	for slot in 4:
		if slot >= order.size():
			RenderingServer.global_shader_parameter_set("gr_wc%d" % slot, Vector4.ZERO)
			continue
		var win: Dictionary = wins[order[slot]]
		var ww := float(win["ww"])
		var hh := float(win["hh"])
		var along := Vector3(1, 0, 0) if str(win["axis"]) == "x" else Vector3(0, 0, 1)
		var into: Vector3 = -(win["out"] as Vector3)
		# Each window slants its own way across the room (fixed per window, from its place).
		var anchor: Vector3 = win["anchor"]
		var skew := (fposmod(anchor.x * 3.7 + anchor.z * 5.3, 1.0) - 0.5) * 0.7
		var dir := (into + Vector3(0, -0.8, 0) + along * skew).normalized()
		var centre := root.global_transform * anchor
		var panes := clampf(roundf(ww / 1.1), 1.0, 5.0)
		var blinds := 0.0 if bool(win.get("open", true)) else 1.0
		var col := cool * strength
		RenderingServer.global_shader_parameter_set("gr_wc%d" % slot, Vector4(centre.x, centre.y, centre.z, strength))
		RenderingServer.global_shader_parameter_set("gr_wu%d" % slot, Vector4(along.x * ww * 0.5, 0.0, along.z * ww * 0.5, hh * 0.5))
		RenderingServer.global_shader_parameter_set("gr_wd%d" % slot, Vector4(dir.x, dir.y, dir.z, blinds))
		RenderingServer.global_shader_parameter_set("gr_wk%d" % slot, Vector4(col.x, col.y, col.z, panes))
	_win_lit = true


func _clear_window_light() -> void:
	for slot in 4:
		RenderingServer.global_shader_parameter_set("gr_wc%d" % slot, Vector4.ZERO)
	_win_lit = false


## Where a window's city glow stands: 0.7 m inside the glass, a little under its middle (world position, cached).
func _window_glow(home: Dictionary, win: Dictionary) -> Vector3:
	if not win.has("glow_at"):
		var at: Vector3 = win["anchor"]
		var inward := Vector3.ZERO
		for room in home["spec"]["rooms"]:
			var hw := float(room["w"]) * 0.5 + 0.35
			var hd := float(room["d"]) * 0.5 + 0.35
			if absf(at.x - float(room["x"])) <= hw and absf(at.z - float(room["z"])) <= hd:
				if str(win["axis"]) == "x":
					inward = Vector3(0, 0, signf(float(room["z"]) - at.z))
				else:
					inward = Vector3(signf(float(room["x"]) - at.x), 0, 0)
				break
		win["glow_at"] = at + inward * 0.7 - Vector3(0, 0.15, 0)
	return (home["root"] as Node3D).global_position + (win["glow_at"] as Vector3)


func _glow_color(name: String) -> Color:
	match name:
		"pink": return Color(1.0, 0.3, 0.65)
		"cyan": return Color(0.3, 0.9, 1.0)
		"amber": return Color(1.0, 0.7, 0.25)
		"green": return Color(0.35, 1.0, 0.5)
		"violet": return Color(0.65, 0.4, 1.0)
		"warm": return Color(1.0, 0.82, 0.55)
		"wine": return Color(0.75, 0.2, 0.32)
		_: return Color(1, 1, 1)


func _spawn_layout(id: String) -> void:
	var home: Dictionary = places[id]
	if not home.has("props"):
		home["props"] = []
	for rec in layouts.get(id, []):
		var item := Catalogue.get_item(str(rec["id"]))
		if item.is_empty():
			continue
		var pos := Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"]))
		var node := Build.make_prop(home, item, pos, float(rec["yaw"]), str(rec.get("tint", "")))
		_tag_read(node, rec)
		home["props"].append(node)


func _clear_props(id: String) -> void:
	var home: Dictionary = places[id]
	for n in home.get("props", []):
		if is_instance_valid(n):
			n.queue_free()
	home["props"] = []


func _on_slept(passed_out: bool) -> void:
	_read()
	for id in order:
		_clear_props(id)
		_spawn_layout(id)
	if passed_out and home_id != "" and owns(home_id):
		enter(home_id)
	var woke := home_id if owns(home_id) else inside_id
	_apply_comfort(woke)


func _tag_read(node: Node3D, rec: Dictionary) -> void:
	node.set_meta("read_title", str(rec.get("title", "")))
	node.set_meta("read_body", str(rec.get("body", "")))


func _open_read(node: Node3D) -> void:
	var title := str(node.get_meta("read_title", ""))
	var body := str(node.get_meta("read_body", ""))
	if title == "":
		var it := Catalogue.get_item(str(node.name))
		title = str(it.get("name", "NOTE"))
		body = str(it.get("read_body", "Nothing else written on it."))
	read_title = title
	read_body = body
	ui = "read"
	note = ""
	_show_board()


func blind_prompt(id: String, slot: int) -> String:
	var wins: Array = places[id].get("windows", [])
	if slot < 0 or slot >= wins.size():
		return "E: Blinds"
	return "E: Close the blinds" if bool(wins[slot].get("open", true)) else "E: Open the blinds"


func toggle_blinds(id: String, slot: int) -> void:
	var wins: Array = places[id].get("windows", [])
	if slot < 0 or slot >= wins.size():
		return
	var win: Dictionary = wins[slot]
	win["open"] = not bool(win.get("open", true))
	var show_city: bool = win["open"]
	var blinds: Node3D = win["blinds"]
	var rain: Node3D = win["rain"]
	if blinds != null:
		blinds.visible = not show_city
	if rain != null:
		rain.visible = show_city
	var real: bool = view != null and view.rendering()   # the real city view needs no backdrop
	for layer in win["layers"]:
		if layer is Node3D:
			(layer as Node3D).visible = show_city and not real


func mood_prompt(id: String) -> String:
	return "E: Lights (%s)" % str(places[id].get("mood", "neon")).to_upper()


func cycle_mood(id: String) -> void:
	if not places.has(id):
		return
	var cur := str(places[id].get("mood", "neon"))
	var i := MOODS.find(cur)
	if i < 0:
		i = 0
	places[id]["mood"] = MOODS[(i + 1) % MOODS.size()]
	_apply_mood(places[id])
	_ambience(id)
	note = str(places[id]["mood"]).to_upper()
	Game.message.emit("Lights: %s." % note)
	_write()


## A mood (5 Dec 2026, lighting pass): a dark, near-neutral base light on floors and furniture so the lamps make
## pools (build.gd `ambient_for`), the mood's colour on the bare walls and ceiling and in the lit trim; the lamps'
## colours are set every frame in `_push_live_lights`.
func _apply_mood(home: Dictionary) -> void:
	var look: Dictionary = home["spec"]["look"]
	var neutral: Color = Build.neutral_ambient(look["ambient"])
	var trim: Color = look["trim"]
	# A bright listing's base light is pulled down (18 Dec 2026, interiors pass) so its lamps and the light through
	# its windows shape the room, as in Shenmue's and Cyberpunk 2077's flats; dark ones (den, squat) keep theirs.
	var room := neutral * (0.6 * lerpf(1.0, 0.72, smoothstep(0.18, 0.4, neutral.r)))
	var wash := trim
	var k := 0.07
	var trim_tint := trim
	var cycle := 0.0
	match str(home.get("mood", "neon")):
		"warm":
			var lum := neutral.r
			room = Color(1.0, 0.8, 0.58) * lum * 0.68   # tungsten: warm, but no stronger a colour than lamplight
			wash = Color(1.0, 0.6, 0.28)
			k = 0.1
			trim_tint = trim.lerp(Color(1.0, 0.62, 0.28), 0.7)
		"blackout":
			room = neutral * 0.2 + Color(0.015, 0.02, 0.035)
			wash = look["city"]
			k = 0.03
			trim_tint = trim * 0.35
		"party":
			room = neutral * 0.45
			wash = Color(1.0, 0.25, 0.75)
			k = 0.12
			trim_tint = Color(1.0, 0.3, 0.75)
			cycle = 1.1
	var wall := room * 0.8 + wash * k
	room.a = 1.0
	wall.a = 1.0
	home["amb"] = {"room": room, "wall": wall}
	for key in home["mats"]:
		var m: ShaderMaterial = home["mats"][key]
		m.set_shader_parameter("ambient", Build.ambient_for(home, str(key)))
	if home["mats"].has("trim"):
		var tm: ShaderMaterial = home["mats"]["trim"]
		tm.set_shader_parameter("tint", trim_tint)
		tm.set_shader_parameter("cycle", cycle)
		tm.set_shader_parameter("cycle_tint", Vector3(0.25, 0.85, 1.0))


func _ambience(id: String) -> void:
	if w == null or not places.has(id):
		return
	var amb: Node = w.get_node_or_null("Ambience")
	if amb != null and amb.has_method("room"):
		amb.room(id, str(places[id].get("mood", "neon")), int(places[id]["spec"].get("service", 0)))


func _windows(home: Dictionary) -> void:
	if player == null:
		return
	var root: Node3D = home["root"]
	var cam: Vector3 = player.cam.global_position - root.global_position
	for win in home.get("windows", []):
		var open: bool = bool(win.get("open", true))
		var anchor: Vector3 = win["anchor"]
		var along := cam.x - anchor.x if str(win["axis"]) == "x" else cam.z - anchor.z
		along = clampf(-along * 0.15, -0.25, 0.25)
		var i := 0
		for layer in win["layers"]:
			if not (layer is Node3D):
				i += 1
				continue
			var node := layer as Node3D
			var base: Vector3 = node.get_meta("base", node.position)
			var kick := along * (0.35 + float(i) * 0.45)
			if open:
				if str(win["axis"]) == "x":
					node.position = base + Vector3(kick, 0, 0)
				else:
					node.position = base + Vector3(0, 0, kick)
			i += 1
		var rain: Node3D = win.get("rain")
		if rain == null or not open:
			continue
		for child in rain.get_children():
			var ph := float(child.get_meta("ph", 0.0))
			var u := fposmod(_anim_t * 0.9 + ph, 1.0)
			child.position.y = (1.0 - u) * 0.7 - 0.35


func _place_shops(spots := {}) -> void:
	_ensure_stock()
	var market: Dictionary = spots["market"] if spots.has("market") else _shop_spot("market")
	if not market.is_empty():
		_make_kiosk("market", "CURIO STALL", market)
	else:
		push_error("Housing: no spot for the market shop")
	var crown: Dictionary = spots["crown"] if spots.has("crown") else _shop_spot("crown")
	if not crown.is_empty():
		_make_kiosk("crown", "CROWN CURIOS", crown)
	else:
		push_error("Housing: no spot for the crown shop")


func _shop_spot(which: String) -> Dictionary:
	if which == "crown":
		var deck := _deck_walk_spot()
		if not deck.is_empty():
			return deck
		return _zone_spot({"zone": "core", "n": 2, "face": "e", "along": 3.0})
	var cells: Array = []
	var stalls = w.island.get("stalls") if w.island != null else null
	if stalls != null and stalls.get("markets") != null:
		cells = stalls.markets
	if cells.is_empty():
		cells = _cells("ward")
	var faces: Array[String] = ["s", "n", "e", "w"]
	for cell in cells:
		for face in faces:
			for along in [3.2, -3.2, 5.0, 0.0]:
				var spot := _try_face(cell, face, along, 0.0)
				if not spot.is_empty():
					return spot
	return {}


func _make_kiosk(which: String, label: String, spot: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = which.hash()
	var mat: ShaderMaterial = w.mat(Tex.panel(rng, Color(0.12, 0.1, 0.16), Color(1.0, 0.45, 0.7)), w.face_uv(1, 1), Color.WHITE, 1.0)
	mat.set_shader_parameter("ambient", Vector3(0.5, 0.46, 0.55))
	var thin_x: bool = str(spot["axis"]) == "x"
	var size := Vector3(0.7, 1.15, 1.6) if thin_x else Vector3(1.6, 1.15, 0.7)
	var at: Vector3 = spot["door"]
	at.y = spot["stand"].y + 0.55
	var body: Node3D = w.box(at, size, mat, true)
	body.set_meta("tip", "shop")
	body.set_meta("prompt", func() -> String: return "E: %s" % label)
	body.set_meta("action", func() -> void: open_shop(which))
	var lip: Vector3 = at + Vector3(0, 0.7, 0)
	var awning := Vector3(0.9, 0.08, 1.8) if thin_x else Vector3(1.8, 0.08, 0.9)
	var trim: ShaderMaterial = w.mat(Tex.fabric(rng, Color(1.0, 0.35, 0.65)), w.face_uv(1, 1), Color.WHITE, 1.0)
	w.box(lip, awning, trim, false)
	_taken.append(Vector2(at.x, at.z))
	shops[which] = {"name": label, "at": at}


func open_shop(which: String) -> void:
	if not shops.has(which):
		return
	shop_which = which
	shop_i = 0
	ui = "shop"
	note = ""
	_show_board()


func shop_goods(which: String) -> Array:
	var out: Array = []
	for id in SHOP_COMMON.get(which, []):
		var it := Catalogue.get_item(str(id))
		if not it.is_empty():
			out.append(it)
	for it in Catalogue.all():
		if not bool(it.get("rare", false)):
			continue
		if str(it.get("shop", "")) != which:
			continue
		if int(stock.get(str(it["id"]), 0)) <= 0:
			continue
		out.append(it)
	return out


func buy_listed(which: String, id: String) -> bool:
	var it := Catalogue.get_item(id)
	if it.is_empty():
		return false
	var rare := bool(it.get("rare", false))
	if rare and int(stock.get(id, 0)) <= 0:
		note = "SOLD OUT"
		return false
	var price := int(it["price"])
	if Game.credits < price:
		note = "NOT ENOUGH CREDITS"
		return false
	Game.credits -= price
	tokens[id] = int(tokens.get(id, 0)) + 1
	if rare:
		stock[id] = int(stock.get(id, 0)) - 1
	note = "BOUGHT %s" % str(it["name"])
	Game.message.emit("%s. -%d cr. Place it from the catalogue." % [str(it["name"]), price])
	_write()
	return true


func _key_shop(key: int) -> void:
	var goods := shop_goods(shop_which)
	if key == KEY_ESCAPE:
		_close_ui()
	elif key == KEY_W or key == KEY_UP:
		if not goods.is_empty():
			shop_i = (shop_i + goods.size() - 1) % goods.size()
	elif key == KEY_S or key == KEY_DOWN:
		if not goods.is_empty():
			shop_i = (shop_i + 1) % goods.size()
	elif key == KEY_E or key == KEY_ENTER:
		if goods.is_empty():
			return
		shop_i = clampi(shop_i, 0, goods.size() - 1)
		buy_listed(shop_which, str(goods[shop_i]["id"]))


func path_clear(id: String) -> bool:
	var home: Dictionary = places[id]
	var spawn: Vector3 = home["spawn"]
	var occ := {}
	for rec in home.get("show", []):
		var item := Catalogue.get_item(str(rec["id"]))
		if item.is_empty() or bool(item.get("flat", false)) or str(item.get("place", "")) == "wall":
			continue
		if float(rec["y"]) > 0.4:
			continue
		var foot := _footprint(item, Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"])), float(rec["yaw"]))
		_mark_occ(occ, foot)
	var sx := _cell(spawn.x)
	var sz := _cell(spawn.z)
	if occ.has("%d,%d" % [sx, sz]):
		return false
	var seen := {"%d,%d" % [sx, sz]: true}
	var q: Array[Vector2i] = [Vector2i(sx, sz)]
	var far := false
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		var px := float(c.x) * 0.4
		var pz := float(c.y) * 0.4
		if Vector2(px, pz).distance_to(Vector2(spawn.x, spawn.z)) >= 1.5 and _inside_closed(home, px, pz):
			far = true
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + (step as Vector2i)
			var key := "%d,%d" % [n.x, n.y]
			if seen.has(key) or occ.has(key):
				continue
			var nx := float(n.x) * 0.4
			var nz := float(n.y) * 0.4
			if not _inside_closed(home, nx, nz):
				continue
			seen[key] = true
			q.append(n)
	return far


func door_blocked(id: String) -> bool:
	var home: Dictionary = places[id]
	var door: Dictionary = home.get("door_block", {})
	if door.is_empty():
		return true
	for rec in home.get("show", []):
		var item := Catalogue.get_item(str(rec["id"]))
		if item.is_empty() or bool(item.get("flat", false)) or str(item.get("place", "")) == "wall":
			continue
		if float(rec["y"]) > 0.4:
			continue
		var foot := _footprint(item, Vector3(float(rec["x"]), float(rec["y"]), float(rec["z"])), float(rec["yaw"]))
		if _xz_hit(foot, door):
			return true
	return false


func _mark_occ(occ: Dictionary, foot: Dictionary) -> void:
	var x0 := int(floor((float(foot["x"]) - float(foot["w"]) * 0.5) / 0.4))
	var x1 := int(floor((float(foot["x"]) + float(foot["w"]) * 0.5) / 0.4))
	var z0 := int(floor((float(foot["z"]) - float(foot["d"]) * 0.5) / 0.4))
	var z1 := int(floor((float(foot["z"]) + float(foot["d"]) * 0.5) / 0.4))
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			occ["%d,%d" % [x, z]] = true


func _cell(v: float) -> int:
	return int(floor(v / 0.4))


func _inside_closed(home: Dictionary, x: float, z: float) -> bool:
	for room in home["rooms"]:
		if room.get("open", false):
			continue
		if _xz_in(room, x, z, 0.15):
			return true
	return false


func _debug_enter(id: String) -> void:
	if OS.get_environment("LOWLIGHT_DECOR") != "":
		if not owns(id):
			Game.credits += int(places[id]["spec"]["price"]) + 2000
			buy(id)
		enter(id)
		for piece in ["sofa_deep", "arcade", "fern_pot", "rug_rect", "poster_sky"]:
			var spot := find_spot(id, piece)
			if spot.is_empty():
				continue
			var item := Catalogue.get_item(piece)
			layouts[id] = layouts.get(id, [])
			layouts[id].append({
				"id": piece, "x": spot["pos"].x, "y": spot["pos"].y, "z": spot["pos"].z, "yaw": spot["yaw"],
			})
			places[id]["props"].append(Build.make_prop(places[id], item, spot["pos"], spot["yaw"]))
		_begin("neon_bar")
		var neon := find_spot(id, "neon_bar")
		if not neon.is_empty():
			ghost_pos = neon["pos"]
			wall_y = neon["pos"].y
			ghost_yaw = neon["yaw"]
			_refresh_ghost()
		return
	enter(id)


func _self_test() -> void:
	var counts := Catalogue.counts()
	var total := 0
	var seen := {}
	for it in Catalogue.all():
		total += 1
		if seen.has(it["id"]):
			push_error("duplicate catalogue id " + str(it["id"]))
			get_tree().quit(1)
			return
		seen[it["id"]] = true
	if total < 100:
		push_error("catalogue too small: %d" % total)
		get_tree().quit(1)
		return
	if order.size() < 10:
		push_error("not enough interiors")
		get_tree().quit(1)
		return
	var missing := 0
	for id in order:
		if not places[id].get("door_ok", false):
			missing += 1
			push_error("door missing " + id)
	if missing > 0:
		_wipe_save()
		get_tree().quit(1)
		return
	Game.credits = 80000
	Game.debt = 0
	var id := "highrise"
	if not buy(id):
		push_error("buy failed")
		_wipe_save()
		get_tree().quit(1)
		return
	enter(id)
	var placed := 0
	for piece in ["sofa_deep", "platform_bed", "crt_stack", "bonsai", "neon_bar", "toilet", "rug_rect", "hydro_rack"]:
		var spot := find_spot(id, piece)
		if spot.is_empty():
			push_error("no spot for " + piece)
			continue
		var item := Catalogue.get_item(piece)
		var before := Game.credits
		held_id = piece
		held_from = -1
		ghost_pos = spot["pos"]
		ghost_yaw = spot["yaw"]
		wall_y = spot["pos"].y
		inside_id = id
		_confirm()
		if Game.credits == before:
			push_error("place did not charge " + piece)
		else:
			placed += 1
	if placed < 6:
		push_error("placed %d" % placed)
		_wipe_save()
		get_tree().quit(1)
		return
	# Move the first piece a little and put it back if the nudge doesn't fit; then sell the last.
	var rec: Dictionary = layouts[id][0]
	var item0 := Catalogue.get_item(str(rec["id"]))
	var nudged := Vector3(float(rec["x"]) + 0.5, float(rec["y"]), float(rec["z"]))
	if fits(id, item0, nudged, float(rec["yaw"]), 0):
		rec["x"] = nudged.x
		places[id]["props"][0].position = nudged
	var sold_name := str(layouts[id][-1]["id"])
	held_from = -1
	held_id = ""
	var refund_before := Game.credits
	inside_id = id
	ghost_pos = Vector3(layouts[id][-1]["x"], layouts[id][-1]["y"], layouts[id][-1]["z"])
	_sell()
	if Game.credits <= refund_before:
		push_error("sell failed")
		_wipe_save()
		get_tree().quit(1)
		return
	make_home(id)
	var before: Dictionary = Game.housing.duplicate(true)
	Game.housing = {"owned": [], "home": "", "layouts": {}}
	Game.load_game()
	if not _same_save(before, Game.housing):
		push_error("save roundtrip mismatch")
		print(JSON.stringify(before))
		print(JSON.stringify(Game.housing))
		_wipe_save()
		get_tree().quit(1)
		return
	_read()
	for hid in order:
		_clear_props(hid)
		_spawn_layout(hid)
	var props: Array = places[id]["props"]
	if props.size() != layouts[id].size() or props.size() < 5:
		push_error("reload layout size %d" % props.size())
		_wipe_save()
		get_tree().quit(1)
		return
	var small := Catalogue.in_cat("small").size()
	if small < 80:
		push_error("small props %d" % small)
		_wipe_save()
		get_tree().quit(1)
		return
	var dressed := 0
	var thin: Array[String] = []
	for hid in order:
		var nshow: int = places[hid].get("show", []).size()
		var miss: Array = places[hid].get("dress_miss", [])
		if nshow < 8 or not miss.is_empty():
			var bits := PackedStringArray()
			for m in miss:
				bits.append(str(m))
			thin.append("%s show=%d miss=%s" % [hid, nshow, ",".join(bits)])
		else:
			dressed += 1
	if not thin.is_empty():
		for line in thin:
			push_error("dress " + line)
		_wipe_save()
		get_tree().quit(1)
		return
	var fee := lodging_due(false)
	if fee < 0 or fee >= Game.RENT:
		push_error("lodging fee %d" % fee)
		_wipe_save()
		get_tree().quit(1)
		return
	var before_f := Game.credits
	var furn := ask_price("capsule", true)
	if furn <= int(places["capsule"]["spec"]["price"]):
		push_error("furnished premium missing")
		_wipe_save()
		get_tree().quit(1)
		return
	if not buy("capsule", true):
		push_error("buy furnished failed")
		_wipe_save()
		get_tree().quit(1)
		return
	if Game.credits != before_f - furn or layouts["capsule"].size() < 8:
		push_error("furnished layout %d credits %d" % [layouts["capsule"].size(), Game.credits])
		_wipe_save()
		get_tree().quit(1)
		return
	var mug := Catalogue.get_item("mug_chipped")
	var table := Catalogue.get_item("coffee_slab")
	if mug.is_empty() or str(mug.get("place", "")) != "surface":
		push_error("mug is not a surface prop")
		_wipe_save()
		get_tree().quit(1)
		return
	if table.is_empty() or float(table.get("surface", 0.0)) <= 0.0:
		push_error("table has no top")
		_wipe_save()
		get_tree().quit(1)
		return
	var added := 0
	for it in Catalogue.all():
		if it.has("rare"):
			added += 1
	if added < 60:
		push_error("round-3 catalogue %d" % added)
		_wipe_save()
		get_tree().quit(1)
		return
	var problems: Array[String] = []
	for hid in order:
		var missed: Array = places[hid].get("dress_miss", [])
		if not missed.is_empty():
			var bits2 := PackedStringArray()
			for m in missed:
				bits2.append(str(m))
			problems.append("miss %s %s" % [hid, ",".join(bits2)])
		var reads := 0
		for story in places[hid].get("show", []):
			if str(story.get("title", "")) != "":
				reads += 1
		if reads < 3:
			problems.append("story %s %d" % [hid, reads])
		if not path_clear(hid):
			problems.append("path %s" % hid)
		if door_blocked(hid):
			problems.append("door %s" % hid)
	if not problems.is_empty():
		for line in problems:
			push_error(line)
		_wipe_save()
		get_tree().quit(1)
		return
	var was_inside := inside_id
	inside_id = ""
	var street_fee := lodging_due(true)
	if street_fee != fee:
		push_error("street fee %d" % street_fee)
		_wipe_save()
		get_tree().quit(1)
		return
	var saved_home := home_id
	home_id = ""
	if lodging_due(false) != -1:
		push_error("penthouse rent should apply with no home set")
		_wipe_save()
		get_tree().quit(1)
		return
	Game.lease_paid = Game.LEASE_TOTAL
	if lodging_due(false) != 0:
		push_error("paid lease still bills")
		_wipe_save()
		get_tree().quit(1)
		return
	Game.lease_paid = 0
	home_id = saved_home
	inside_id = was_inside
	if shops.size() < 2:
		push_error("shops %d" % shops.size())
		_wipe_save()
		get_tree().quit(1)
		return
	if not items("tech").is_empty():
		for it in items("tech"):
			if str(it["id"]) == "antique_radio":
				push_error("rare listed before purchase")
				_wipe_save()
				get_tree().quit(1)
				return
	var before_shop := Game.credits
	if not buy_listed("market", "antique_radio"):
		push_error("shop buy failed")
		_wipe_save()
		get_tree().quit(1)
		return
	if int(tokens.get("antique_radio", 0)) != 1 or int(stock.get("antique_radio", 0)) != 0:
		push_error("token/stock")
		_wipe_save()
		get_tree().quit(1)
		return
	if Game.credits != before_shop - 480 or buy_listed("market", "antique_radio"):
		push_error("rare not limited")
		_wipe_save()
		get_tree().quit(1)
		return
	var radio_spot := find_spot(id, "antique_radio")
	if radio_spot.is_empty():
		push_error("no spot for radio")
		_wipe_save()
		get_tree().quit(1)
		return
	var before_place := Game.credits
	held_id = "antique_radio"
	held_from = -1
	ghost_pos = radio_spot["pos"]
	ghost_yaw = radio_spot["yaw"]
	wall_y = radio_spot["pos"].y
	_confirm()
	if Game.credits != before_place or int(tokens.get("antique_radio", 0)) != 0:
		push_error("token place charged or kept")
		_wipe_save()
		get_tree().quit(1)
		return
	var finish_n := Finishes.all().size()
	if finish_n < 16:
		push_error("finishes %d" % finish_n)
		_wipe_save()
		get_tree().quit(1)
		return
	var extras := 0
	var trophies := 0
	for it in Catalogue.all():
		if bool(it.get("extra", false)):
			extras += 1
		if bool(it.get("trophy", false)):
			trophies += 1
	if extras < 40 or trophies < 20:
		push_error("extras %d trophies %d" % [extras, trophies])
		_wipe_save()
		get_tree().quit(1)
		return
	var before_fin := Game.credits
	if not apply_finish(id, 0, "floor", "floor_marble"):
		push_error("finish failed")
		_wipe_save()
		get_tree().quit(1)
		return
	if Game.credits >= before_fin or str(finishes[id].get("0:floor", "")) != "floor_marble":
		push_error("finish not saved")
		_wipe_save()
		get_tree().quit(1)
		return
	if comfort_score(id) <= 0 or tier_need("mansion") <= tier_need("squat"):
		push_error("comfort")
		_wipe_save()
		get_tree().quit(1)
		return
	Game.deliveries = 1
	if not Trophies.unlocked("receipt_frame"):
		push_error("trophy locked")
		_wipe_save()
		get_tree().quit(1)
		return
	var saw_receipt := false
	for it in items("decor"):
		if str(it["id"]) == "receipt_frame":
			saw_receipt = true
	if not saw_receipt:
		push_error("trophy hidden")
		_wipe_save()
		get_tree().quit(1)
		return
	Game.deliveries = 0
	var radio_i := -1
	for i in layouts[id].size():
		if str(layouts[id][i]["id"]) == "antique_radio":
			radio_i = i
	if radio_i < 0:
		push_error("radio missing")
		_wipe_save()
		get_tree().quit(1)
		return
	held_from = radio_i
	var before_sell := Game.credits
	_sell()
	if int(stock.get("antique_radio", 0)) != 1 or Game.credits <= before_sell:
		push_error("rare did not return")
		_wipe_save()
		get_tree().quit(1)
		return
	if Build.vista_of(places["squat"]["spec"]) == Build.vista_of(places["mansion"]["spec"]):
		push_error("vistas match")
		_wipe_save()
		get_tree().quit(1)
		return
	for hid in ["capsule", "squat", "den"]:
		var lit := false
		for glow_rec in places[hid].get("show", []):
			var piece := Catalogue.get_item(str(glow_rec["id"]))
			if not piece.is_empty() and str(piece.get("glow", "")) != "":
				lit = true
		if not lit:
			push_error("blackout dark " + hid)
			_wipe_save()
			get_tree().quit(1)
			return
	var stall_price := int(Catalogue.get_item("crate_table")["price"])
	if stall_price <= 0:
		push_error("stall price")
		_wipe_save()
		get_tree().quit(1)
		return
	# Lighting pass (5 Dec 2026): in every mood the floor's base light stays near grey (marble stays marble), lights
	# stay under the cap, and every home has its corner strips and contact shadows.
	var mh: Dictionary = places["mansion"]
	var was_mood := str(mh.get("mood", "neon"))
	for md in MOODS:
		mh["mood"] = md
		_apply_mood(mh)
		_push_live_lights(mh)
		var fa: Vector3 = Build.ambient_for(mh, "floor")
		var spread := maxf(fa.x, maxf(fa.y, fa.z)) - minf(fa.x, minf(fa.y, fa.z))
		if spread > (0.1 if md == "warm" else 0.05) or int(mh["live_n"]) > LIGHT_CAP:
			push_error("mood %s floor %s lights %d" % [md, str(fa), int(mh["live_n"])])
			_wipe_save()
			get_tree().quit(1)
			return
	mh["mood"] = was_mood
	_apply_mood(mh)
	var shaded := 0
	for hid in order:
		var ph: Dictionary = places[hid]
		Shade.sync(ph)
		if ph.get("shade_mm") != null and (ph["shade_mm"] as MultiMesh).instance_count > 0 and ph["root"].get_node_or_null("shade_corners") != null:
			shaded += 1
	if shaded != order.size():
		push_error("shade %d of %d" % [shaded, order.size()])
		_wipe_save()
		get_tree().quit(1)
		return
	var t0 := Time.get_ticks_usec()
	for n in 40:
		_push_live_lights(places["mansion"])
		_animate(places["mansion"], 0.016)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	if ms > 250.0:
		push_error("home frame %s ms" % str(ms))
		_wipe_save()
		get_tree().quit(1)
		return
	print("HOUSING_OK catalogue=%d interiors=%d doors_missing=%d placed=%d sold=%s home=%s small=%d dressed=%d fee=%d added=%d shops=%d finishes=%d extras=%d trophies=%d comfort=%d frame_ms=%.1f shaded=%d" % [
		total, order.size(), missing, placed, sold_name, home_id, small, dressed, fee, added, shops.size(), finish_n, extras, trophies, comfort_score(id), ms, shaded])
	print("COUNTS ", counts)
	_wipe_save()
	get_tree().quit(0)


func _same_save(a: Dictionary, b: Dictionary) -> bool:
	if str(a.get("home", "")) != str(b.get("home", "")):
		return false
	var ao: Array = a.get("owned", [])
	var bo: Array = b.get("owned", [])
	if ao.size() != bo.size():
		return false
	for i in ao.size():
		if str(ao[i]) != str(bo[i]):
			return false
	var al: Dictionary = a.get("layouts", {})
	var bl: Dictionary = b.get("layouts", {})
	if al.size() != bl.size():
		return false
	for k in al.keys():
		if not bl.has(k) or al[k].size() != bl[k].size():
			return false
		for i in al[k].size():
			for field in ["id", "x", "y", "z", "yaw"]:
				var av = al[k][i].get(field, 0)
				var bv = bl[k][i].get(field, 0)
				if field == "id":
					if str(av) != str(bv):
						return false
				elif absf(float(av) - float(bv)) > 0.001:
					return false
	return true


func _wipe_save() -> void:
	for path in [Game.SAVE_PATH, Game.SAVE_TMP, Game.SAVE_BAK]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
