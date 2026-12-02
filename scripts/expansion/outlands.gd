extends Node3D
## The new land beyond the island (the world expansion, 30 Nov 2026). One registry, `world.outlands`, that
## world.gd talks to; each district is its own script listed in `_make()`. A district is a Node3D with:
##   plan(world)       before the island is built (after roads.plan, so routes are known)
##   build()           after the island and the Heights are built, before roads.build()
##   light()           once the road lamps are in the light pool
##   land_at(p) -> float      ground height under p, NAN where the district has no land
##   deck_at(p) -> float      height of its own solid decks nearest p.y (NAN if none here)
##   covers(p) -> bool         p is inside its footprint (for slope / parking checks)
##   safe_at(p) -> bool        a vehicle may be left at p (on its ground or decks, not too steep)
##   map_draw(phone, o)        optional: draws itself on the phone's MAP (see phone.gd)
##   map_marks() -> Array      optional: [{"name", "pos"}] for the MAP's destination list
## Districts own their RNG (never world.rng or the island's) so adding one moves nothing else.

const Saltflats := preload("res://scripts/expansion/saltflats.gd")
const Kiln := preload("res://scripts/expansion/kiln.gd")
const KilnDecks := preload("res://scripts/expansion/kiln_decks.gd")
const Southshore := preload("res://scripts/expansion/southshore.gd")
const Downs := preload("res://scripts/expansion/downs.gd")

var w
var districts: Array = []


func plan(world) -> void:
	w = world
	_make()
	for d in districts:
		d.plan(w)


func _make() -> void:
	for script in [Saltflats, Kiln, KilnDecks, Southshore, Downs]:
		var d: Node3D = script.new()
		add_child(d)
		districts.append(d)


func build() -> void:
	for d in districts:
		d.build()


func light() -> void:
	for d in districts:
		d.light()


func land_at(p: Vector3) -> float:
	for d in districts:
		var h: float = d.land_at(p)
		if not is_nan(h):
			return h
	return NAN


func deck_at(p: Vector3) -> float:
	var best := NAN
	for d in districts:
		var h: float = d.deck_at(p)
		if not is_nan(h) and (is_nan(best) or absf(h - p.y) < absf(best - p.y)):
			best = h
	return best


func covers(p: Vector3) -> bool:
	for d in districts:
		if d.covers(p):
			return true
	return false


func safe_at(p: Vector3) -> bool:
	# Stacked districts (Kiln's ground and its decks) share a footprint: safe if any that covers p says so.
	for d in districts:
		if d.covers(p) and d.safe_at(p):
			return true
	return false
