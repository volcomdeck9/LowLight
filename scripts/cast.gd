extends RefCounted
## The named people (GAMEPLAY.md "People and interactions"): who they are, where they live, their daily round,
## what they like, how they are linked, and the state the game keeps about each of them.
## Static data only, plus the helpers that build and repair `Game.social` (the saved state). No RNG, no nodes.
## A person's runtime body and movement live in cast_sim.gd (chunk 2).
##
## Add a person: an entry in PEOPLE (and their places in PLACES). Saves made before they existed get them with their
## `start` values on load (`repair`); a save that names someone no longer in PEOPLE drops them.

const VERSION := 1

## Sides a person (or a job) belongs to. Racing is a reputation of its own, not a side anyone belongs to.
const SIDES := ["law", "street", "spire", "none", "all"]
const REPS := ["law", "street", "spire", "racing"]
## Each side's rival: gaining rep with one costs a third as much with its rival (GAMEPLAY.md).
const RIVAL := {"law": "street", "street": "law", "spire": ""}

## Link kinds. `straight` ones pass gossip on as it happened; `rival` passes it on upside down.
const LINKS := ["family", "friend", "ex", "partner", "rival", "boss", "informant", "owes"]

## Relationship states (partners and jealousy).
const STATES := ["none", "flirting", "seeing", "partner", "ex"]

## Bond and trust ranges and the words the player sees (never the numbers).
const BOND_MIN := -100
const BOND_MAX := 100
const TRUST_MIN := 0
const TRUST_MAX := 100
## [lowest bond, word], highest first.
const BOND_WORDS := [[80, "Devoted"], [60, "Close"], [40, "Friend"], [20, "Known"], [0, "Stranger"],
	[-20, "Cold"], [-40, "Hostile"], [-100, "Enemy"]]
const TRUST_WORDS := [[67, "Solid"], [34, "Fair"], [0, "Wary"]]
## [lowest rep, word], highest first.
const REP_WORDS := [[60, "Revered"], [25, "Respected"], [5, "Known"], [-5, "Unknown"], [-25, "Distrusted"],
	[-60, "Hated"], [-100, "Marked"]]

## Places in people's rounds, in Kiln Stack's local frame (plan.gd `kiln_world(u, v)`; y is the floor level:
## 0 the ground and the Sump, 14 the Midline). cast_sim.gd turns each into a standing spot on the built world, so a
## round names a place, never a point. `area` is what the phone says.
const PLACES := {
	"nell_shack": {"area": "WEST SHORE", "what": "Nell's shack on the rubble bank"},
	"squat": {"area": "WEST SHORE", "what": "your squat, next to Nell's"},
	"shore_nets": {"area": "WEST SHORE", "what": "the nets on the shore"},
	"market_stall": {"area": "KILN NIGHT MARKET", "what": "a fish stall in the market lane"},
	"noodle_bar": {"area": "KILN NIGHT MARKET", "what": "the night market's noodle bar"},
	"tally_booth": {"area": "KILN NIGHT MARKET", "what": "the back booth at the noodle bar"},
	"clinker_tenement": {"area": "KILN SUMP", "what": "the Clinker crew's tenement"},
	"clinker_garage": {"area": "KILN OUTER STREETS", "what": "the Clinker crew's garage"},
	"market_lane": {"area": "KILN NIGHT MARKET", "what": "the market lane"},
	"pike_flat": {"area": "KILN MIDLINE", "what": "Pike's flat on the Midline"},
	"sump_beat": {"area": "KILN SUMP", "what": "the Sump streets"},
	"causeway_foot": {"area": "KILN EAST", "what": "the foot of the causeway"},
	"vending_row": {"area": "KILN SUMP", "what": "a vending row"},
	"clinic": {"area": "KILN SUMP", "what": "Ferro's back-room clinic"},
	"miren_garage": {"area": "KILN OUTER STREETS", "what": "the garage Miren works at"},
	"kiln_loop": {"area": "KILN LOOP", "what": "the Kiln Loop"},
	"roan_boat": {"area": "KILN EAST QUAY", "what": "Roan's boat at the quay"},
	"east_quay": {"area": "KILN EAST QUAY", "what": "the east quay"},
}

## The cast. `round`: [from hour, to hour, place, activity], hours 0-24 on the clock (the city is always night; the
## clock still runs). A span may wrap midnight (22 -> 4). Hours no entry covers are spent at `home`.
## Activities: sleep, work, sell, eat, hang, patrol, race, run (a night run off the map), mend.
## `traits`: jealousy 0..1 (love interests), nerve 0..1 (how hard THREATEN is), romance, hire ("crew", "retainer",
## "never"), skills (1-5). `links`: their side of each link; `favours`: what ASK gives; `start`: bond, trust.
## `look`: people.gd `person_look` (body, outfit, head and face ids from models/people) and height in metres. Never the
## hero's look (m_guard, m_head8, m_5).
const PEOPLE := {
	"nell": {
		"name": "NELL HARROW", "short": "NELL", "role": "fisher", "side": "none",
		"blurb": "Took you in off the shore. Fishes the rubble bank; sells what she lands in the night market.",
		"home": "nell_shack",
		"round": [[5, 9, "shore_nets", "work"], [9, 12, "market_stall", "sell"], [12, 19, "nell_shack", "mend"],
			[19, 21, "noodle_bar", "eat"], [21, 5, "nell_shack", "sleep"]],
		"likes": ["food", "tea", "tools", "cigs"], "hates": ["booze", "jewellery"],
		"traits": {"jealousy": 0.0, "nerve": 0.9, "romance": false, "hire": "never", "skills": {"sea": 4, "talk": 2}},
		"links": {"miren": "family", "gus": "owes", "tally": "friend"},
		"favours": ["meal", "bed"],
		"start": {"bond": 20, "trust": 30},
		"look": {"sex": "f", "body": "f_pants", "outfit": "f_scrubs2", "head": "f_head3", "face": "f_20", "height": 1.62},
	},
	"tally": {
		"name": "TALLY", "short": "TALLY", "role": "fixer", "side": "all",
		"blurb": "Buys, sells and brokers anything from the back booth of the noodle bar. Hears everything.",
		"home": "tally_booth",
		"round": [[18, 4, "tally_booth", "work"], [4, 18, "tally_booth", "sleep"]],
		"likes": ["booze", "cigs", "tech"], "hates": ["flowers"],
		"traits": {"jealousy": 0.0, "nerve": 0.5, "romance": false, "hire": "never", "skills": {"talk": 5}},
		"links": {"pike": "informant", "veya": "friend", "roan": "boss", "nell": "friend", "miren": "friend"},
		"favours": ["introduction"],
		"start": {"bond": 0, "trust": 10},
		"look": {"sex": "m", "body": "m_pants", "outfit": "m_pants7", "head": "m_head2", "face": "m_13", "height": 1.72},
	},
	"veya": {
		"name": "VEYA RANDT", "short": "VEYA", "role": "Clinker lieutenant", "side": "street",
		"blurb": "Runs the Clinker crew's end of the Sump. Collects from the market stalls. Wants Miren driving for him.",
		"home": "clinker_tenement",
		"round": [[11, 18, "clinker_garage", "work"], [18, 23, "market_lane", "work"], [23, 3, "clinker_tenement", "hang"],
			[3, 11, "clinker_tenement", "sleep"]],
		"likes": ["booze", "car_parts", "jewellery"], "hates": ["tea"],
		"traits": {"jealousy": 0.0, "nerve": 0.8, "romance": false, "hire": "never", "skills": {"fight": 4, "drive": 3}},
		"links": {"miren": "ex", "tally": "friend", "pike": "rival"},
		"favours": ["street_heat", "backup"],
		"start": {"bond": 0, "trust": 0},
		"look": {"sex": "m", "body": "m_pants", "outfit": "m_pants1", "head": "m_head4", "face": "m_18", "height": 1.82},
	},
	"pike": {
		"name": "SGT. IMOGEN PIKE", "short": "PIKE", "role": "beat cop", "side": "law",
		"blurb": "Walks the Sump and the causeway. Straight as a die, by her own account.",
		"home": "pike_flat",
		"round": [[14, 19, "sump_beat", "patrol"], [19, 20, "vending_row", "eat"], [20, 2, "causeway_foot", "patrol"],
			[2, 14, "pike_flat", "sleep"]],
		"likes": ["coffee", "cash", "cigs"], "hates": ["flowers", "booze"],
		"traits": {"jealousy": 0.0, "nerve": 1.0, "romance": false, "hire": "retainer", "skills": {"fight": 3, "talk": 3}},
		"links": {"tally": "informant", "veya": "rival", "roan": "boss"},
		"favours": ["law_heat"],
		"start": {"bond": 0, "trust": 10},
		"look": {"sex": "f", "body": "f_skirt", "outfit": "f_flight", "head": "f_head1", "face": "f_4", "height": 1.70},
		"secret": "bent",   # takes Clinker money and skims Roan's runs (found out in play; GAMEPLAY.md)
	},
	"gus": {
		"name": "DR. GUS FERRO", "short": "FERRO", "role": "clinic doctor", "side": "spire",
		"blurb": "Back-room clinic in the Sump. Patches up anyone who pays. Used to be Keel Corp's.",
		"home": "clinic",
		"round": [[11, 6, "clinic", "work"], [6, 11, "clinic", "sleep"]],
		"likes": ["tea", "tech", "booze"], "hates": ["cigs"],
		"traits": {"jealousy": 0.0, "nerve": 0.3, "romance": false, "hire": "retainer", "skills": {"talk": 3}},
		"links": {"nell": "owes", "veya": "friend"},
		"favours": ["patch_up"],
		"start": {"bond": 0, "trust": 20},
		"look": {"sex": "m", "body": "m_pants", "outfit": "m_scrubs1", "head": "m_head6", "face": "m_14", "height": 1.75},
	},
	"miren": {
		"name": "MIREN", "short": "MIREN", "role": "mechanic, street racer", "side": "street",
		"blurb": "Fixes cars at a garage on Kiln's outer streets and races the Loop when the night is right.",
		"home": "miren_garage",
		"round": [[12, 22, "miren_garage", "work"], [22, 1, "noodle_bar", "eat"], [1, 4, "kiln_loop", "race"],
			[4, 12, "miren_garage", "sleep"]],
		"likes": ["car_parts", "music", "food"], "hates": ["jewellery"],
		"traits": {"jealousy": 0.8, "nerve": 0.7, "romance": true, "hire": "crew", "skills": {"drive": 4, "fight": 2}},
		"links": {"nell": "family", "veya": "ex", "roan": "friend", "tally": "friend"},
		"favours": ["loaner_car"],
		"start": {"bond": 0, "trust": 10},
		"look": {"sex": "f", "body": "f_pants", "outfit": "f_scrubs1", "head": "f_head5", "face": "f_16", "height": 1.66},
	},
	"roan": {
		"name": "ROAN SHALE", "short": "ROAN", "role": "boat runner", "side": "street",
		"blurb": "Runs Tally's cargo by sea under the causeway at night. Lives on his boat off the east quay.",
		"home": "roan_boat",
		"round": [[12, 18, "roan_boat", "mend"], [18, 22, "east_quay", "hang"], [22, 4, "roan_boat", "run"],
			[4, 12, "roan_boat", "sleep"]],
		"likes": ["booze", "music", "tools", "fish"], "hates": ["coffee"],
		"traits": {"jealousy": 0.3, "nerve": 0.6, "romance": true, "hire": "crew", "skills": {"sea": 4, "talk": 2},
			"lies_cost": 2.0},
		"links": {"tally": "boss", "miren": "friend", "pike": "rival"},
		"favours": ["sea_ride"],
		"start": {"bond": 0, "trust": 10},
		"look": {"sex": "m", "body": "m_shorts", "outfit": "m_shorts7", "head": "m_head9", "face": "m_4", "height": 1.80},
	},
}


## The state the game saves about every person, built from `start`.
static func fresh_person(id: String) -> Dictionary:
	var p: Dictionary = PEOPLE[id]
	return {
		"bond": int(p["start"]["bond"]), "trust": int(p["start"]["trust"]),
		"met": false, "number": false, "state": "none", "open": false, "dates": 0,
		"last_talk": -1, "last_contact": -1, "favours_used": 0, "favour_week": 0,
		"gifts": {}, "known_likes": [], "known_links": [], "lines": [], "flags": {},
		"crew": {}, "lives_with_you": false,
	}


## A whole new `Game.social`.
static func fresh() -> Dictionary:
	var people := {}
	for id in PEOPLE:
		people[id] = fresh_person(id)
	var rep := {}
	for r in REPS:
		rep[r] = 0
	return {"v": VERSION, "people": people, "rep": rep, "deeds": [], "texts": [], "meets": [], "story": {}, "next": 1}


## Takes whatever the save held (anything, or nothing) and returns a valid `Game.social`: missing parts filled from
## `fresh`, every value clamped and typed, people no longer in PEOPLE dropped, new ones added. Never fails.
static func repair(saved) -> Dictionary:
	var out := fresh()
	if typeof(saved) != TYPE_DICTIONARY:
		return out
	var raw_people = saved.get("people", {})
	if typeof(raw_people) == TYPE_DICTIONARY:
		for id in raw_people:
			if not PEOPLE.has(str(id)) or typeof(raw_people[id]) != TYPE_DICTIONARY:
				continue
			out["people"][str(id)] = _repair_person(str(id), raw_people[id])
	var raw_rep = saved.get("rep", {})
	if typeof(raw_rep) == TYPE_DICTIONARY:
		for r in REPS:
			out["rep"][r] = clampi(int(raw_rep.get(r, 0)), -100, 100)
	for key in ["deeds", "texts", "meets"]:
		var list = saved.get(key, [])
		if typeof(list) == TYPE_ARRAY:
			out[key] = list.filter(func(e) -> bool: return typeof(e) == TYPE_DICTIONARY)
	var story = saved.get("story", {})
	if typeof(story) == TYPE_DICTIONARY:
		out["story"] = story
	out["next"] = maxi(1, int(saved.get("next", 1)))
	return out


static func _repair_person(id: String, raw: Dictionary) -> Dictionary:
	var p := fresh_person(id)
	p["bond"] = clampi(int(raw.get("bond", p["bond"])), BOND_MIN, BOND_MAX)
	p["trust"] = clampi(int(raw.get("trust", p["trust"])), TRUST_MIN, TRUST_MAX)
	for k in ["met", "number", "open", "lives_with_you"]:
		p[k] = bool(raw.get(k, p[k]))
	for k in ["dates", "last_talk", "last_contact", "favours_used", "favour_week"]:
		p[k] = int(raw.get(k, p[k]))
	var state := str(raw.get("state", "none"))
	p["state"] = state if STATES.has(state) else "none"
	for k in ["gifts", "flags", "crew"]:
		if typeof(raw.get(k)) == TYPE_DICTIONARY:
			p[k] = raw[k]
	for k in ["known_likes", "known_links", "lines"]:
		if typeof(raw.get(k)) == TYPE_ARRAY:
			p[k] = (raw[k] as Array).map(func(x) -> String: return str(x))
	return p


## Where someone's round puts them at `hour` (0-24, fractional): [place, activity]. Uncovered hours: home, "hang".
static func where_at(id: String, hour: float) -> Array:
	var h := fposmod(hour, 24.0)
	for span in PEOPLE[id]["round"]:
		var a := float(span[0])
		var b := float(span[1])
		var inside := (h >= a and h < b) if a < b else (h >= a or h < b)
		if inside:
			return [span[2], span[3]]
	return [PEOPLE[id]["home"], "hang"]


static func bond_word(bond: int) -> String:
	for w in BOND_WORDS:
		if bond >= int(w[0]):
			return w[1]
	return "Enemy"


static func trust_word(trust: int) -> String:
	for w in TRUST_WORDS:
		if trust >= int(w[0]):
			return w[1]
	return "Wary"


static func rep_word(rep: int) -> String:
	for w in REP_WORDS:
		if rep >= int(w[0]):
			return w[1]
	return "Marked"


## A list of problems with the static data (empty when sound). The test prints it; nothing in play calls it.
static func audit() -> Array:
	var bad: Array = []
	for id in PEOPLE:
		var p: Dictionary = PEOPLE[id]
		for k in ["name", "short", "role", "side", "home", "round", "likes", "hates", "traits", "links", "favours", "start", "look"]:
			if not p.has(k):
				bad.append("%s: no %s" % [id, k])
		if not SIDES.has(p.get("side", "")):
			bad.append("%s: side %s" % [id, p.get("side")])
		if not PLACES.has(p.get("home", "")):
			bad.append("%s: home %s is not a place" % [id, p.get("home")])
		for span in p.get("round", []):
			if not PLACES.has(span[2]):
				bad.append("%s: round place %s" % [id, span[2]])
		for other in p.get("links", {}):
			if not PEOPLE.has(other):
				bad.append("%s: link to unknown %s" % [id, other])
			elif not LINKS.has(p["links"][other]):
				bad.append("%s: link kind %s" % [id, p["links"][other]])
	return bad
