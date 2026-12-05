extends RefCounted
## What a home costs: its price and its nightly service fee follow from where it is (district and level: height is
## class, GAMEPLAY.md) and what it is (floor area, a quality grade, how high up it is, whether it has a view).
## listings.gd gives each listing `district`, `grade`, `floor` and `view`; `apply` writes `price`, `service` and the
## board's labels into the spec. Ownership is by id, so changing a number here never refunds or charges anyone.
##
##   price = RATE[district] x floor area x grade x (1 + FLOOR_STEP x floor, at most FLOOR_CAP) x (VIEW if a view)
##   fee   = sqrt(price) x FEE_K[district]   (street homes cheap to run, the top tiers pay for staff)
##
## Floor area: closed rooms count whole, mezzanines PLATFORM_SHARE, balconies and pads OPEN_SHARE.

const FLOOR_STEP := 0.02     # each storey up adds this much (light, air, quiet)
const FLOOR_CAP := 2.0
const VIEW := 1.3            # a window wall onto the water or the skyline
const PLATFORM_SHARE := 0.6
const OPEN_SHARE := 0.35
const MIN_PRICE := 60

## district -> [label, level, credits per square metre, fee factor]. Levels, poorest first: SUMP, STREET, MIDLINE,
## DECK, SKYLINE (the Spire is SKYLINE too; the Heights are their own thing: a shore village and the cliff villas above it).
const DISTRICTS := {
	"kiln_sump": ["KILN SUMP", "SUMP", 12.0, 0.12],
	"flats": ["SALTFLATS", "STREET", 13.0, 0.15],
	"ward": ["TALLOW WARD", "STREET", 20.0, 0.20],
	"dock": ["THE DOCKS", "STREET", 22.0, 0.22],
	"shore": ["HEIGHTS SHORE", "STREET", 28.0, 0.22],
	"mid": ["MID BLOCKS", "STREET", 30.0, 0.22],
	"kiln_mid": ["KILN MIDLINE", "MIDLINE", 36.0, 0.22],
	"core": ["DOWNTOWN", "MIDLINE", 62.0, 0.24],
	"cliff": ["HEIGHTS CLIFFS", "HEIGHTS", 95.0, 0.22],
	"deck": ["THE CROWN DECK", "DECK", 120.0, 0.24],
	"kiln_sky": ["KILN SKYLINE", "SKYLINE", 130.0, 0.26],
	"spire": ["THE SPIRE", "SKYLINE", 170.0, 0.3],   # 5 Dec: Apex 62, the top of the island
}


static func area(spec: Dictionary) -> float:
	var a := 0.0
	for room: Dictionary in spec["rooms"]:
		var k := 1.0
		if bool(room.get("platform", false)):
			k = PLATFORM_SHARE
		elif bool(room.get("open", false)):
			k = OPEN_SHARE
		a += float(room["w"]) * float(room["d"]) * k
	return a


static func price_of(spec: Dictionary) -> int:
	var dist: Array = DISTRICTS.get(str(spec.get("district", "mid")), DISTRICTS["mid"])
	var p := float(dist[2]) * area(spec) * float(spec.get("grade", 1.0))
	p *= minf(FLOOR_CAP, 1.0 + FLOOR_STEP * float(spec.get("floor", 0)))
	if bool(spec.get("view", false)):
		p *= VIEW
	return maxi(MIN_PRICE, int(roundf(p / 10.0)) * 10)


static func fee_of(spec: Dictionary, price: int) -> int:
	var dist: Array = DISTRICTS.get(str(spec.get("district", "mid")), DISTRICTS["mid"])
	return maxi(1, int(roundf(sqrt(float(price)) * float(dist[3]))))


## Writes price, service, district_label and level_label into the spec.
static func apply(spec: Dictionary) -> void:
	var dist: Array = DISTRICTS.get(str(spec.get("district", "mid")), DISTRICTS["mid"])
	var p := price_of(spec)
	spec["price"] = p
	spec["service"] = fee_of(spec, p)
	spec["district_label"] = str(dist[0])
	spec["level_label"] = str(dist[1])
