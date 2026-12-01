extends RefCounted
## The contract framework's first layer (GAMEPLAY.md "One verb, many flavours"): the same courier run carries
## different fiction, pays differently and moves a side's reputation. Static data and helpers only; world.gd
## quotes jobs with a flavour (`pick`), Game pays and grants the reputation (`Game.deliver_parcel`).
##
## Pay = the distance quote x flavour `mult` x the side's reputation bonus (`rep_bonus`) x run score (the express
## bonus, plus STYLE: drift points scored while carrying, up to STYLE_CAP of the fee).
## Add a flavour: an entry in FLAVOURS (side is a Cast side or "none"). `weight` is how often it comes up before
## reputation tips it; `min_rep` keeps it off the board until the side knows you.

const Cast := preload("res://scripts/cast.gd")

const STYLE_PER_PERCENT := 40.0   # drift points per 1% of the fee
const STYLE_CAP := 0.25           # style never adds more than a quarter of the fee

const FLAVOURS := {
	"mail": {"label": "PARCEL", "side": "none", "mult": 1.0, "rep": 0, "weight": 4.0, "min_rep": -100,
		"blurb": "Ordinary freight. Nobody asks."},
	"medical": {"label": "MED RUN", "side": "law", "mult": 1.15, "rep": 3, "weight": 2.0, "min_rep": -40,
		"blurb": "Cold-chain meds for a clinic. The precinct likes those who carry them."},
	"evidence": {"label": "EVIDENCE BAG", "side": "law", "mult": 1.3, "rep": 5, "weight": 1.0, "min_rep": 5,
		"blurb": "Sealed evidence to a precinct locker. The Street will hear of it."},
	"corp": {"label": "CORP COURIER", "side": "spire", "mult": 1.4, "rep": 4, "weight": 1.2, "min_rep": -20,
		"blurb": "A sealed case under a corp seal. Do not open it."},
	"street": {"label": "NO QUESTIONS", "side": "street", "mult": 1.6, "rep": 4, "weight": 1.5, "min_rep": -40,
		"blurb": "An unmarked package. The Law would like to know what is in it."},
	"run": {"label": "HOT LOAD", "side": "street", "mult": 2.0, "rep": 6, "weight": 0.7, "min_rep": 5,
		"blurb": "Something that should not be on the street. Big money."},
}


static func side_rep(side: String) -> int:
	if side == "none" or side == "":
		return 0
	return int(Game.social.get("rep", {}).get(side, 0))


## A side that likes you pays more (up to +30% at 60 and over); one that hates you pays less (down to -20%).
static func rep_bonus(side: String) -> float:
	var r := side_rep(side)
	return 1.0 + clampf(float(r) / 200.0, -0.2, 0.3)


## A flavour for a new offer, from `rng`: weights tipped by how each side regards you; flavours whose side does not
## know you well enough are left out.
static func pick(rng: RandomNumberGenerator) -> String:
	var ids: Array = []
	var weights: Array = []
	var total := 0.0
	for id in FLAVOURS:
		var f: Dictionary = FLAVOURS[id]
		var r := side_rep(str(f["side"]))
		if r < int(f["min_rep"]):
			continue
		var w := float(f["weight"]) * (1.0 + clampf(float(r) / 50.0, -0.8, 1.5))
		ids.append(id)
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	for i in ids.size():
		roll -= float(weights[i])
		if roll <= 0.0:
			return ids[i]
	return "mail"


static func label(id: String) -> String:
	return str(FLAVOURS.get(id, FLAVOURS["mail"])["label"])


static func side_of(id: String) -> String:
	return str(FLAVOURS.get(id, FLAVOURS["mail"])["side"])


## The style part of the run score: credits for `points` of drifting on a run paying `pay`.
static func style_pay(points: float, pay: int) -> int:
	return int(float(pay) * minf(points / STYLE_PER_PERCENT / 100.0, STYLE_CAP))
