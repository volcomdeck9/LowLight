extends Node3D
## The story's places (GAMEPLAY.md "People and interactions"): the locations Act 1 happens in, each detailed,
## furnished and interactive, each in a script of its own in this folder. world.gd makes one `Sites` node
## (`world.story`) and calls `plan` / `build` / `light` in the same order as the outlands districts.
##
## A site script (extends Node3D, no class_name) has:
##   const KEEP := [Rect2, ...]   footprints in Kiln's local (u, v) frame (plan.gd `kiln_local`) that Kiln's own
##                                ground buildings must leave empty (kiln_ground.gd `_ok` asks `keep_clear`). Read
##                                before anything is built. Leave it [] if the site builds into open ground or water.
##   func build(world) -> void    builds everything (own RNG or hashes: never the world's, island's or districts' RNG).
##   func light(world) -> void    optional: after the island pool is complete.
##   var spots := {}              place id (cast.gd PLACES) -> Vector4(x, y, z, heading in radians): where that
##                                place's person stands or the player arrives. cast_sim.gd asks `spot(place)`.
##   func map_marks() -> Array    optional: [{"name", "pos": Vector3}] for the phone's MAP list.
## Interiors that are not walked into from the street stand in their own row at INTERIOR_ORIGIN + slot * INTERIOR_STEP
## (past the housing interiors at (3600, 50, 3600)); `interior_origin(slot)`; a site's slot is its SITES index.
## `LOWLIGHT_STORY=off` builds none; `LOWLIGHT_STORY=clinic,pike` builds only those.

const INTERIOR_ORIGIN := Vector3(3600.0, 50.0, 4300.0)
const INTERIOR_STEP := Vector3(120.0, 0.0, 0.0)

## [id, script, places it gives spots for]
const SITES := [
	["west_shore", "res://scripts/story/west_shore.gd", ["nell_shack", "squat", "shore_nets"]],
	["market", "res://scripts/story/market.gd", ["noodle_bar", "tally_booth", "market_stall", "market_lane"]],
	["clinic", "res://scripts/story/clinic.gd", ["clinic"]],
	["clinker", "res://scripts/story/clinker.gd", ["clinker_tenement", "clinker_garage"]],
	["miren", "res://scripts/story/miren.gd", ["miren_garage"]],
	["roan", "res://scripts/story/roan.gd", ["roan_boat", "east_quay"]],
	["pike", "res://scripts/story/pike.gd", ["pike_flat"]],
]

var sites := {}      # id -> site node
var world: Node3D


static func _wanted() -> Array:
	var env := OS.get_environment("LOWLIGHT_STORY")
	var out: Array = []
	for s in SITES:
		if env == "off":
			continue
		if env != "" and not (env.split(",") as Array).has(s[0]):
			continue
		if ResourceLoader.exists(s[1]):
			out.append(s)
	return out


## Every KEEP footprint (Kiln local frame) of the sites that will be built.
static func keepouts() -> Array:
	var out: Array = []
	for s in _wanted():
		var sc: Script = load(s[1])
		var k = sc.get_script_constant_map().get("KEEP", [])
		for r in k:
			out.append(r)
	return out


static var _keep_cache = null


## kiln_ground.gd's `_ok`: false when a footprint touches a story site's KEEP.
static func keep_clear(r: Rect2) -> bool:
	if _keep_cache == null:
		_keep_cache = keepouts()
	for k: Rect2 in _keep_cache:
		if k.intersects(r):
			return false
	return true


static func interior_origin(slot: int) -> Vector3:
	return INTERIOR_ORIGIN + INTERIOR_STEP * float(slot)


func plan(w: Node3D) -> void:
	world = w
	_keep_cache = null
	for s in _wanted():
		var node: Node3D = (load(s[1]) as Script).new()
		node.name = "Story_" + str(s[0])
		add_child(node)
		sites[s[0]] = node


func build() -> void:
	for id in sites:
		var t := Time.get_ticks_msec()
		sites[id].build(world)
		if OS.get_environment("LOWLIGHT_STORY_STATS") != "":
			print("story site %s built in %d ms" % [id, Time.get_ticks_msec() - t])


func light() -> void:
	for id in sites:
		if sites[id].has_method("light"):
			sites[id].light(world)


## Where a place's person stands: Vector4(x, y, z, heading), or null if no built site gives that place.
func spot(place: String):
	for id in sites:
		var sp = sites[id].get("spots")
		if sp is Dictionary and sp.has(place):
			return sp[place]
	return null


## True inside any site's interior (world.gd `indoors`: no rain, the home music, guns stay holstered). A site opts
## in with `covers(p)`.
func covers(p: Vector3) -> bool:
	for id in sites:
		if sites[id].has_method("covers") and sites[id].covers(p):
			return true
	return false


func map_marks() -> Array:
	var out: Array = []
	for id in sites:
		if sites[id].has_method("map_marks"):
			out.append_array(sites[id].map_marks())
	return out
