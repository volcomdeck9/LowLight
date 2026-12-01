extends RefCounted
## Fishing's tables: the species, the junk, rods, bait and the rules that pick a catch. No state, no nodes; every
## function is static and takes the random generator it should draw from (fishing.gd's own).
##
## A species: id, name, `line` (flavour), `hab` (waters: harbour = the old city's coast, open = far quays, bridges and
## the outer shores, sump = Kiln's shore, the Saltflats' west side and the flood channel's mouth, fresh = the Heights
## reservoir), `time` (any / day / dusk / night), `rar` (0 common .. 4 legend), `cm` [least, most], `heft` (kg of a
## metre-long one), `val` (credits per kg), `beh` (how it fights: steady, darting, diving, thrashing), `str`
## (0.1 small fry .. 1.5 the legends, at full size), `bait` (the bait it likes, "" for none), `rod` (lowest rod tier that can hook it), `far`
## (it bites only this far out, metres), and its looks for fish_mesh.gd: `shape`, `cols` [back, flank, belly,
## accent], `mark` (pattern) and `glow` (self-lit marks).
## To add a fish: an entry here. The journal, the kiosk, the card and the mesh all follow from the table.

const HABITATS := {"harbour": "CITY HARBOUR", "open": "OPEN WATER", "sump": "SUMP OUTFLOWS", "fresh": "THE RESERVOIR",
	"deep": "DEEP WATER"}
const HAB_HINT := {
	"harbour": "The old city's quays and seawall.",
	"open": "Saltflats quays, bridges, the outer shores.",
	"sump": "Kiln's shore, the Saltflats' west side, the flood channel's mouth.",
	"fresh": "Behind the dam, up in the Heights.",
	"deep": "From a boat, stopped well out from any shore.",
}
const TIMES := {"any": "ANY HOUR", "day": "DAYLIGHT HOURS", "dusk": "DUSK", "night": "NIGHT"}
const RARITY := ["COMMON", "UNCOMMON", "RARE", "PRIZED", "LEGEND"]
const RARITY_WEIGHT := [100.0, 38.0, 11.0, 3.6, 0.9]
const STARS := [1, 2, 3, 4, 5]
const COOLER := 10            # fish the cooler holds
const JUNK_CHANCE := 0.11     # share of bites that are junk (doubled with no bait on the hook)

## Rods by tier (1..3; 0 is none): `hook` multiplies the hook window, `power` divides the fish's pull on the line,
## `reel` multiplies line gained, `wait` the time to a bite.
const RODS := [
	{},
	{"id": "salvage", "name": "SALVAGE POLE", "price": 45, "hook": 1.0, "power": 1.0, "reel": 1.0, "wait": 1.0,
		"blurb": "Conduit, tape and a drill motor. It fishes.", "col": Color(0.42, 0.36, 0.3)},
	{"id": "carbon", "name": "CARBON LINE", "price": 520, "hook": 1.25, "power": 1.4, "reel": 1.15, "wait": 0.9,
		"blurb": "A proper blank and a sealed reel. Rare fish notice.", "col": Color(0.16, 0.17, 0.19)},
	{"id": "deepwire", "name": "DEEPWIRE", "price": 2400, "hook": 1.5, "power": 1.9, "reel": 1.3, "wait": 0.8,
		"blurb": "Braided alloy line, powered drag. For the ones with names.", "col": Color(0.3, 0.33, 0.36)},
]
## Bait: `pack` for `price`; `wait` multiplies the time to a bite; `likes` is a rarity bias (added weight share per
## rarity step) on top of each species' own preference.
const BAITS := {
	"crumb": {"name": "DOUGH CRUMB", "pack": 6, "price": 9, "wait": 0.7, "bias": 0.0,
		"blurb": "Noodle-stall dough. Small fry love it."},
	"grub": {"name": "VAT GRUBS", "pack": 5, "price": 32, "wait": 0.8, "bias": 0.35,
		"blurb": "Protein-vat rejects. Hunters come for these."},
	"glow": {"name": "GLOW LURE", "pack": 3, "price": 75, "wait": 0.9, "bias": 0.8,
		"blurb": "A cracked light stick on a hook. Deep things rise at night."},
}
const BAIT_ORDER := ["crumb", "grub", "glow"]

const SPECIES := [
	# --- the old city's harbour ---
	{"id": "sprat", "name": "Tallow Sprat", "line": "Shoals under every quay lamp, fat on what the ward pours away.",
		"hab": ["harbour", "open"], "time": "any", "rar": 0, "cm": [9, 19], "heft": 7.0, "val": 55, "beh": "darting", "str": 0.14,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "small", "cols": [Color(0.2, 0.24, 0.26), Color(0.58, 0.6, 0.58), Color(0.78, 0.77, 0.72), Color(0.7, 0.62, 0.35)], "mark": "line", "glow": false},
	{"id": "rustscale", "name": "Rustscale Carp", "line": "Its scales take up iron from the pilings. Old ones clank.",
		"hab": ["harbour"], "time": "any", "rar": 0, "cm": [28, 62], "heft": 15.0, "val": 9, "beh": "steady", "str": 0.34,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "carp", "cols": [Color(0.3, 0.17, 0.1), Color(0.5, 0.29, 0.16), Color(0.62, 0.52, 0.4), Color(0.72, 0.4, 0.18)], "mark": "scales", "glow": false},
	{"id": "goby", "name": "Quay Goby", "line": "Sits on the seawall's foot and stares back.",
		"hab": ["harbour", "sump"], "time": "any", "rar": 0, "cm": [8, 16], "heft": 11.0, "val": 60, "beh": "steady", "str": 0.1,
		"bait": "", "rod": 1, "far": 0.0, "shape": "goby", "cols": [Color(0.24, 0.22, 0.18), Color(0.4, 0.37, 0.3), Color(0.6, 0.57, 0.5), Color(0.2, 0.18, 0.15)], "mark": "blotch", "glow": false},
	{"id": "glasseel", "name": "Glass Eel", "line": "You see the hook through it. You see everything through it.",
		"hab": ["harbour"], "time": "night", "rar": 1, "cm": [40, 95], "heft": 2.4, "val": 70, "beh": "thrashing", "str": 0.4,
		"bait": "grub", "rod": 1, "far": 0.0, "shape": "eel", "cols": [Color(0.5, 0.56, 0.58), Color(0.66, 0.72, 0.72), Color(0.8, 0.84, 0.82), Color(0.85, 0.5, 0.45)], "mark": "spine", "glow": false},
	{"id": "runaway", "name": "Pen-Bred Runaway", "line": "Farm stock with a hole in its fence. The tag still pings somebody.",
		"hab": ["harbour", "open", "deep"], "time": "any", "rar": 1, "cm": [45, 88], "heft": 11.0, "val": 14, "beh": "darting", "str": 0.5,
		"bait": "grub", "rod": 1, "far": 8.0, "shape": "salmon", "cols": [Color(0.22, 0.27, 0.3), Color(0.6, 0.6, 0.6), Color(0.8, 0.78, 0.74), Color(0.9, 0.5, 0.12)], "mark": "tag", "glow": false},
	{"id": "signperch", "name": "Signlight Perch", "line": "Striped like a shutter. Feeds where the signs reflect.",
		"hab": ["harbour"], "time": "dusk", "rar": 1, "cm": [18, 38], "heft": 16.0, "val": 30, "beh": "thrashing", "str": 0.3,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "perch", "cols": [Color(0.2, 0.24, 0.16), Color(0.48, 0.46, 0.26), Color(0.7, 0.66, 0.5), Color(0.75, 0.3, 0.14)], "mark": "bars", "glow": false},
	{"id": "harbourmaster", "name": "The Harbourmaster", "line": "Older than the seawall. The dock crews pour it a drink on launch days.",
		"hab": ["harbour"], "time": "night", "rar": 4, "cm": [150, 210], "heft": 9.5, "val": 34, "beh": "thrashing", "str": 1.5,
		"bait": "grub", "rod": 3, "far": 14.0, "shape": "gar", "cols": [Color(0.14, 0.17, 0.15), Color(0.3, 0.34, 0.27), Color(0.6, 0.58, 0.46), Color(0.7, 0.55, 0.2)], "mark": "plates", "glow": false},
	# --- open water ---
	{"id": "mackerel", "name": "Ringroad Mackerel", "line": "Runs the expressway's shadow in loops, like everything else out here.",
		"hab": ["open", "deep"], "time": "any", "rar": 0, "cm": [22, 44], "heft": 9.0, "val": 24, "beh": "darting", "str": 0.3,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "small", "cols": [Color(0.12, 0.22, 0.26), Color(0.5, 0.58, 0.6), Color(0.8, 0.8, 0.78), Color(0.1, 0.14, 0.16)], "mark": "bars", "glow": false},
	{"id": "slickbream", "name": "Slick Bream", "line": "Wears the harbour's oil like a coat. Rinse twice.",
		"hab": ["open", "harbour"], "time": "any", "rar": 0, "cm": [20, 46], "heft": 19.0, "val": 12, "beh": "steady", "str": 0.3,
		"bait": "", "rod": 1, "far": 0.0, "shape": "bream", "cols": [Color(0.16, 0.16, 0.2), Color(0.42, 0.4, 0.46), Color(0.66, 0.64, 0.62), Color(0.4, 0.5, 0.52)], "mark": "sheen", "glow": false},
	{"id": "hullsucker", "name": "Hullsucker", "line": "Rides freighters in from places with no name on the manifest.",
		"hab": ["open"], "time": "day", "rar": 1, "cm": [30, 70], "heft": 6.5, "val": 26, "beh": "diving", "str": 0.45,
		"bait": "grub", "rod": 1, "far": 6.0, "shape": "goby", "cols": [Color(0.16, 0.15, 0.14), Color(0.3, 0.28, 0.26), Color(0.52, 0.5, 0.46), Color(0.7, 0.7, 0.66)], "mark": "line", "glow": false},
	{"id": "lanternsquid", "name": "Lantern Squid", "line": "Comes up far out, after dark, to see what the city is.",
		"hab": ["open", "deep"], "time": "night", "rar": 3, "cm": [35, 80], "heft": 5.0, "val": 150, "beh": "diving", "str": 0.8,
		"bait": "glow", "rod": 2, "far": 16.0, "shape": "squid", "cols": [Color(0.3, 0.16, 0.2), Color(0.46, 0.26, 0.3), Color(0.6, 0.44, 0.44), Color(0.5, 0.95, 0.9)], "mark": "lights", "glow": true},
	{"id": "girdergar", "name": "Girder Gar", "line": "A steel-grey needle that waits under the bridge piers.",
		"hab": ["open", "deep"], "time": "any", "rar": 2, "cm": [70, 130], "heft": 4.2, "val": 42, "beh": "darting", "str": 0.7,
		"bait": "grub", "rod": 2, "far": 10.0, "shape": "gar", "cols": [Color(0.2, 0.23, 0.26), Color(0.44, 0.48, 0.5), Color(0.7, 0.7, 0.68), Color(0.26, 0.3, 0.34)], "mark": "rivets", "glow": false},
	{"id": "skate", "name": "Saltflats Skate", "line": "Lies on the reclaimed bottom like a dropped tarpaulin.",
		"hab": ["open", "deep"], "time": "any", "rar": 2, "cm": [50, 110], "heft": 13.0, "val": 20, "beh": "diving", "str": 0.75,
		"bait": "", "rod": 2, "far": 12.0, "shape": "flat", "cols": [Color(0.3, 0.27, 0.2), Color(0.42, 0.38, 0.28), Color(0.74, 0.72, 0.66), Color(0.2, 0.18, 0.14)], "mark": "blotch", "glow": false},
	{"id": "ghost", "name": "The Breakwater Ghost", "line": "Pale as a ship's wake and as long as a bus. Crane drivers swear to it.",
		"hab": ["open", "deep"], "time": "night", "rar": 4, "cm": [170, 260], "heft": 6.0, "val": 38, "beh": "diving", "str": 1.5,
		"bait": "glow", "rod": 3, "far": 18.0, "shape": "eel", "cols": [Color(0.62, 0.66, 0.68), Color(0.76, 0.8, 0.8), Color(0.86, 0.88, 0.86), Color(0.7, 0.95, 1.0)], "mark": "lights", "glow": true},
	# --- deep water (from a boat, well offshore) ---
	{"id": "cabletuna", "name": "Cablefin Tuna", "line": "Follows the old undersea trunk lines. Its fins hum when it is landed.",
		"hab": ["deep"], "time": "any", "rar": 1, "cm": [55, 120], "heft": 14.0, "val": 18, "beh": "steady", "str": 0.7,
		"bait": "grub", "rod": 1, "far": 8.0, "shape": "salmon", "cols": [Color(0.12, 0.16, 0.22), Color(0.4, 0.46, 0.52), Color(0.78, 0.78, 0.76), Color(0.85, 0.7, 0.2)], "mark": "line", "glow": false},
	{"id": "wreckgrouper", "name": "Wreck Grouper", "line": "Lives in a sunk container ship and has opinions about visitors.",
		"hab": ["deep"], "time": "any", "rar": 2, "cm": [60, 140], "heft": 18.0, "val": 14, "beh": "diving", "str": 0.85,
		"bait": "", "rod": 2, "far": 10.0, "shape": "carp", "cols": [Color(0.2, 0.16, 0.12), Color(0.4, 0.32, 0.22), Color(0.62, 0.55, 0.44), Color(0.55, 0.35, 0.15)], "mark": "blotch", "glow": false},
	{"id": "staticray", "name": "Static Ray", "line": "Crackles on the deck. Handle with the gloves, then with the other gloves.",
		"hab": ["deep"], "time": "night", "rar": 2, "cm": [60, 130], "heft": 11.0, "val": 30, "beh": "thrashing", "str": 0.8,
		"bait": "glow", "rod": 2, "far": 12.0, "shape": "flat", "cols": [Color(0.12, 0.12, 0.16), Color(0.24, 0.24, 0.3), Color(0.7, 0.7, 0.74), Color(0.55, 0.85, 1.0)], "mark": "lights", "glow": true},
	{"id": "undertow", "name": "The Undertow", "line": "Boats that drift over it come home lower in the water. Nobody can say why.",
		"hab": ["deep"], "time": "night", "rar": 4, "cm": [190, 280], "heft": 10.0, "val": 30, "beh": "diving", "str": 1.5,
		"bait": "glow", "rod": 3, "far": 16.0, "shape": "sturgeon", "cols": [Color(0.08, 0.1, 0.12), Color(0.18, 0.22, 0.26), Color(0.5, 0.54, 0.56), Color(0.4, 0.8, 0.85)], "mark": "plates", "glow": true},
	# --- sump outflows ---
	{"id": "tetra", "name": "Coolant Tetra", "line": "Breeds in datacentre outflow. Warm to the touch for an hour after.",
		"hab": ["sump"], "time": "any", "rar": 0, "cm": [6, 13], "heft": 14.0, "val": 110, "beh": "darting", "str": 0.1,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "perch", "cols": [Color(0.14, 0.24, 0.26), Color(0.3, 0.44, 0.44), Color(0.6, 0.66, 0.62), Color(0.3, 0.95, 0.85)], "mark": "stripe_glow", "glow": true},
	{"id": "scrapjaw", "name": "Scrapjaw Catfish", "line": "Eats cable, cans and bolts. Gut it over a bucket; you may get your bolts back.",
		"hab": ["sump", "harbour"], "time": "any", "rar": 0, "cm": [35, 85], "heft": 12.0, "val": 8, "beh": "steady", "str": 0.5,
		"bait": "", "rod": 1, "far": 0.0, "shape": "cat", "cols": [Color(0.17, 0.16, 0.15), Color(0.33, 0.3, 0.26), Color(0.56, 0.52, 0.44), Color(0.5, 0.28, 0.14)], "mark": "blotch", "glow": false},
	{"id": "loach", "name": "Drain Loach", "line": "Lives in the pipe, not the water the pipe is in.",
		"hab": ["sump"], "time": "any", "rar": 0, "cm": [14, 30], "heft": 5.0, "val": 34, "beh": "thrashing", "str": 0.2,
		"bait": "grub", "rod": 1, "far": 0.0, "shape": "eel", "cols": [Color(0.24, 0.2, 0.14), Color(0.42, 0.35, 0.22), Color(0.62, 0.56, 0.42), Color(0.18, 0.14, 0.1)], "mark": "blotch", "glow": false},
	{"id": "kilnbass", "name": "Kilnmouth Bass", "line": "Hangs in the furnace run-off with its mouth open, cooking slowly.",
		"hab": ["sump"], "time": "dusk", "rar": 1, "cm": [30, 62], "heft": 17.0, "val": 16, "beh": "thrashing", "str": 0.55,
		"bait": "grub", "rod": 1, "far": 0.0, "shape": "perch", "cols": [Color(0.22, 0.15, 0.12), Color(0.46, 0.3, 0.2), Color(0.66, 0.54, 0.42), Color(0.85, 0.4, 0.12)], "mark": "ember", "glow": false},
	{"id": "blindfish", "name": "Culvert Blindfish", "line": "No eyes, no colour, no hurry. It has never needed the sky.",
		"hab": ["sump"], "time": "night", "rar": 3, "cm": [25, 55], "heft": 10.0, "val": 120, "beh": "steady", "str": 0.7,
		"bait": "glow", "rod": 2, "far": 0.0, "shape": "carp", "cols": [Color(0.7, 0.64, 0.62), Color(0.8, 0.74, 0.72), Color(0.86, 0.82, 0.8), Color(0.75, 0.5, 0.5)], "mark": "blind", "glow": false},
	{"id": "sumpking", "name": "The Sump King", "line": "Whiskers like live wire. Kiln kids dare each other to name it out loud.",
		"hab": ["sump"], "time": "any", "rar": 4, "cm": [140, 200], "heft": 13.0, "val": 30, "beh": "steady", "str": 1.5,
		"bait": "glow", "rod": 3, "far": 10.0, "shape": "cat", "cols": [Color(0.1, 0.1, 0.11), Color(0.22, 0.2, 0.2), Color(0.42, 0.38, 0.34), Color(1.0, 0.7, 0.2)], "mark": "wire", "glow": true},
	# --- the reservoir ---
	{"id": "trout", "name": "Spillway Trout", "line": "Clean water, clean fish. The village will not say how many are left.",
		"hab": ["fresh"], "time": "any", "rar": 0, "cm": [22, 52], "heft": 10.5, "val": 30, "beh": "darting", "str": 0.34,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "salmon", "cols": [Color(0.24, 0.28, 0.2), Color(0.52, 0.5, 0.38), Color(0.74, 0.7, 0.6), Color(0.62, 0.3, 0.26)], "mark": "spots", "glow": false},
	{"id": "koi", "name": "Stillwater Koi", "line": "Somebody rich lost a pond in the flood year. These are the grandchildren.",
		"hab": ["fresh"], "time": "day", "rar": 1, "cm": [30, 75], "heft": 15.0, "val": 34, "beh": "steady", "str": 0.42,
		"bait": "crumb", "rod": 1, "far": 0.0, "shape": "carp", "cols": [Color(0.66, 0.36, 0.16), Color(0.74, 0.66, 0.56), Color(0.8, 0.76, 0.7), Color(0.16, 0.14, 0.13)], "mark": "patches", "glow": false},
	{"id": "pike", "name": "Mastshadow Pike", "line": "Holds dead still where the radio mast's shadow falls, then is not there.",
		"hab": ["fresh"], "time": "dusk", "rar": 3, "cm": [60, 120], "heft": 7.5, "val": 60, "beh": "darting", "str": 0.95,
		"bait": "grub", "rod": 2, "far": 8.0, "shape": "gar", "cols": [Color(0.17, 0.24, 0.14), Color(0.36, 0.42, 0.24), Color(0.68, 0.68, 0.52), Color(0.6, 0.56, 0.3)], "mark": "spots", "glow": false},
	{"id": "tenant", "name": "The Deep Tenant", "line": "It was in the valley's river before the dam. It did not agree to the dam.",
		"hab": ["fresh"], "time": "any", "rar": 4, "cm": [160, 240], "heft": 8.5, "val": 32, "beh": "diving", "str": 1.5,
		"bait": "grub", "rod": 3, "far": 14.0, "shape": "sturgeon", "cols": [Color(0.2, 0.2, 0.18), Color(0.36, 0.35, 0.3), Color(0.62, 0.6, 0.52), Color(0.5, 0.46, 0.36)], "mark": "plates", "glow": false},
]

## Junk: a few credits each, sold at the kiosk as scrap. Not in the journal's species count.
const JUNK := [
	{"id": "j_boot", "name": "Work Boot", "line": "Steel toe, left foot. Somewhere a docker hops.", "kg": 1.1, "value": 3, "str": 0.2},
	{"id": "j_phone", "name": "Dead Handset", "line": "Drowned mid-sentence. The scrap dealer takes the board.", "kg": 0.2, "value": 9, "str": 0.1},
	{"id": "j_rotor", "name": "Drone Rotor Arm", "line": "Courier grade. Its parcel is still out there.", "kg": 0.6, "value": 14, "str": 0.2},
	{"id": "j_can", "name": "Ration Tin", "line": "Sealed. Nobody alive can read the date.", "kg": 0.4, "value": 4, "str": 0.1},
	{"id": "j_cable", "name": "Knot of Cable", "line": "Copper under the weed. Heavy, and worth the carrying.", "kg": 3.2, "value": 18, "str": 0.45},
]

static var _index := {}


static func by_id(id: String) -> Dictionary:
	if _index.is_empty():
		for s: Dictionary in SPECIES:
			_index[s["id"]] = s
		for j: Dictionary in JUNK:
			_index[j["id"]] = j
	return _index.get(id, {})


static func is_junk(id: String) -> bool:
	return id.begins_with("j_")


## "day", "dusk" or "night" from the game clock (minutes since midnight; the day runs 07:00 to 02:00).
static func time_of(minutes: float) -> String:
	var h := fmod(minutes / 60.0, 24.0)
	if h >= 20.0 or h < 5.0:
		return "night"
	if h >= 17.0:
		return "dusk"
	return "day"


static func _time_ok(want: String, now: String) -> bool:
	return want == "any" or want == now or (want == "dusk" and now == "night" and false)


## What takes the hook. `ctx`: hab, time, rod (tier), bait ("" for a bare hook), dist (metres out), hot (on a
## hotspot). Returns {"id", "cm", "kg", "value"} (a fish or a piece of junk).
static func roll(rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var bait := str(ctx.get("bait", ""))
	var junk := JUNK_CHANCE * (2.0 if bait == "" else 1.0) * (0.4 if ctx.get("hot", false) else 1.0)
	if rng.randf() < junk:
		var j: Dictionary = JUNK[rng.randi() % JUNK.size()]
		return {"id": j["id"], "cm": 0.0, "kg": j["kg"], "value": j["value"]}
	var pool := []
	var total := 0.0
	for s: Dictionary in SPECIES:
		var wgt := weight(s, ctx)
		if wgt > 0.0:
			total += wgt
			pool.append([s, wgt])
	if pool.is_empty():   # nothing lives here at this hour for this rod: scrap it is
		var j: Dictionary = JUNK[rng.randi() % JUNK.size()]
		return {"id": j["id"], "cm": 0.0, "kg": j["kg"], "value": j["value"]}
	var at := rng.randf() * total
	var pick: Dictionary = pool[pool.size() - 1][0]
	for row in pool:
		at -= float(row[1])
		if at <= 0.0:
			pick = row[0]
			break
	return sized(rng, pick, 0.12 if ctx.get("hot", false) else 0.0)


## A species' share of the draw in these waters (0 = it does not bite here now).
static func weight(s: Dictionary, ctx: Dictionary) -> float:
	if not (s["hab"] as Array).has(ctx.get("hab", "harbour")):
		return 0.0
	if not _time_ok(str(s["time"]), str(ctx.get("time", "day"))):
		return 0.0
	if int(ctx.get("rod", 1)) < int(s["rod"]) or float(ctx.get("dist", 10.0)) < float(s["far"]):
		return 0.0
	var bait := str(ctx.get("bait", ""))
	var rar := int(s["rar"])
	var wgt: float = RARITY_WEIGHT[rar]
	if bait != "":
		wgt *= 1.0 + float(BAITS[bait]["bias"]) * float(rar)
		if str(s["bait"]) == bait:
			wgt *= 3.0
	elif rar >= 2:
		wgt *= 0.4    # a bare hook seldom tempts the good ones
	if ctx.get("hot", false) and rar >= 1:
		wgt *= 1.0 + 1.2 * float(rar)
	wgt *= 1.0 + 0.25 * float(int(ctx.get("rod", 1)) - 1) * float(rar)
	return wgt


## One fish of a species: most are middling, a few are big (`lift` nudges the size up).
static func sized(rng: RandomNumberGenerator, s: Dictionary, lift := 0.0) -> Dictionary:
	var t := clampf(pow(rng.randf(), 1.7) + lift * rng.randf(), 0.0, 1.0)
	var cm := lerpf(float(s["cm"][0]), float(s["cm"][1]), t)
	return measured(s, cm)


static func measured(s: Dictionary, cm: float) -> Dictionary:
	var kg := float(s["heft"]) * pow(cm / 100.0, 3.0)
	var span := float(s["cm"][1]) - float(s["cm"][0])
	var t := (cm - float(s["cm"][0])) / maxf(span, 1.0)
	var value := maxi(int([2, 12, 45, 140, 600][int(s["rar"])]), roundi(kg * float(s["val"]) * (1.0 + 0.5 * t)))
	return {"id": s["id"], "cm": snappedf(cm, 0.1), "kg": snappedf(kg, 0.01), "value": value}


## How hard this one pulls (0..1.2): the species' strength scaled by where it sits in its size range.
static func strength(entry: Dictionary) -> float:
	var s := by_id(str(entry["id"]))
	if is_junk(str(entry["id"])):
		return float(s["str"])
	var t := (float(entry["cm"]) - float(s["cm"][0])) / maxf(float(s["cm"][1]) - float(s["cm"][0]), 1.0)
	return float(s["str"]) * (0.75 + 0.45 * t)


static func behaviour(entry: Dictionary) -> String:
	return "steady" if is_junk(str(entry["id"])) else str(by_id(str(entry["id"]))["beh"])
