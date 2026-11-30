# Highways (piece 1 of the world expansion): what CLAUDE.md should gain or change

Written by the highways branch (exp-hw) instead of editing CLAUDE.md, so parallel branches do not
conflict. Fold these into CLAUDE.md when merging, then delete this file.

## Layout: replace the `scripts/roads.gd` entry's first sentences with

- `scripts/roads.gd` - raised and sloped roads from a route table (`all()`, then `Highways.routes()`
  appended): the expressway ring offshore at 14 m (since 30 Nov 2026 a 3+3 highway, 25 m: plan.gd
  HW_WIDTH / HW_LANES, `lane_w` 3.5, `median` 1.0; a rounded polygon, `RING_POINTS`, corner radii
  115-260 m, tightest bend about 100 m, bank 7 degrees; the harbour bridge is the straight through its
  two towers), its harbour bridge and the slip roads up from coastal streets. A route is control points
  (Vector3) plus width, lanes, pylon and lamp spacing and options: `climb` spreads the height into one
  eased grade, `merge` runs the end alongside an earlier route and tapers it away, `diverge` is its
  mirror (the start grows out of an earlier route's edge and peels away: how branches leave as exits),
  `taper` (metres alongside, default MERGE_LENGTH 60), `grade` (heights from the control points' y,
  NAN = no say, straight in distance between them and rounded over VCURVE 40 m; alongside a
  merge/diverge run, and while still running within 1 m of that route, it takes that route's height
  exactly), `lane_w` + `median` (lanes laid out from the middle: two solid lines either side of the
  median, dashed between lanes, solid edge lines; a line that no longer fits where the deck narrows
  just ends: lane drops and tapers read right), `flat_ends` ([start, end]: no bank where another route
  carries on end to end), `towers` adds cable-stayed towers. Barriers between decks at the same level
  are left out automatically. A route's own control points next to a merge/diverge run are moved onto
  where the run really starts or ends (`_settle`), so give them roughly, not exactly.
  The old slip roads and the Heights causeway (`legacy`): planned against the old 11 m ring
  (`LEGACY_RING`, never built) exactly as before, then cut where they first come within SPLICE_MARGIN of
  the new ring (less SPLICE_LEAD sections) and given a redrawn tail into a merge beside it (`_splice`;
  a cubic in height from the old height and grade). Every section up to the cut is the old one, so the
  island, its seawall openings and the Heights' graded ground do not move (cuts are all at 10 m or
  higher, over water). Do not edit LEGACY_RING.
  Supports are planned in `plan()` (`_plan_pylons`): one column under a deck up to 14 m wide, two
  (BENT_HALF) under wider ones, with a crosshead; where a lower deck runs under the spot the bent
  straddles it (legs step out along the crosshead to stand STRADDLE_CLEAR beyond that deck's barrier,
  up to STRADDLE_REACH beyond the edge; otherwise the bent is left out). The same goes for a district's
  street (any outlands district with `on_road(p, pad)`; the Saltflats have one): no column within
  STREET_PAD + half a column of a carriageway. Districts plan after the roads, so the supports are planned
  again, once, the first time `pylon_spots()` or `build()` is called (`_settle_pylons`); a roads-only test
  (no world) gets the street-blind plan.
  Queries: `deck_height` (follows the tilt), `on_deck`, `blocks_street` (used by `summon_vehicle`),
  `lane_pose(route, s, across, forward)` (where a vehicle sits), `nearest_section`, `pylon_spots()`
  ([Vector2 xz, radius] for every column and tower leg, ready after plan(); the districts keep clear of
  them), `lane_offsets(spec)` (static: each lane's middle in metres from the centre line, left first).

## Layout: add after `scripts/roads.gd`

- `scripts/expansion/highways.gd` - the new highways, plain roads.gd route entries (`routes()`):
  - "east bridge" (3+3, 25 m): diverges from the ring's east side going north (taper 90 m, z 190 to
    100), an 80 m quarter turn out over the water at 14 m (plan.MIDLINE), lands on the Saltflats near
    x = 420 and climbs (3%) to 18 over the Knot's centre, ends at (620, 18, 79).
  - "arterial south stub" (3+3): carries straight on from the bridge (collinear join), a 75 m sweep to
    the south and down (8.6% at most) to the "flats south" portal (690, 0, 300), facing south.
  - "north spur stub" (22 m, 3+3 at 3.3 m): from the "flats north" portal (600, 0, -300) up (9%) to 27
    by z = 22, south over the centre, narrowing to 12 m by (590, 27, 110).
  - "knot loop" (12 m): carries straight on from the spur: a 270-degree loop (centre (540, 130), radius
    50) down to about 8 under the centre heading east, then down to the "flats knot east" portal
    (720, 0, 90), facing east.
  - "knot flyover" (12 m): diverges from the bridge's north edge at x = 455..500, a 56 m left sweep to
    north, merges into the spur's west side at z = -58..-108. Bridge to spur and back.
  - "flats west ramp" (9 m): diverges from the inside of the bridge's quarter turn on a 60 m circle,
    crosses the Perimeter Loop's west side at 7.4 m (headroom 5.6 m), turns south at 34 m radius beside
    it (the portal is only 9 m east of the Loop's carriageway, so the turn cannot be wider), touches
    the ground at z = 103, north of the street on z = 120, and runs on under the street surface to the
    "flats west" portal (470, 0, 160), facing south (9.6% at most). Between z = 103 and the portal
    street's start (z = 142) cars drive on the district's own ground.
  Over the Knot's centre, about (590, 75), four levels stack: ground 0, the loop's run east at 8-9,
  the bridge/arterial at 18, the spur at 27 (least headroom anywhere 7.8 m). Each ramp's last span runs
  along its portal's heading and its last 22 m (LANDING) are level at -0.08, so it meets the street
  flush. `THROUGH` names the routes the arterial traffic runs along.

## Layout: replace the `scripts/traffic.gd` entry with

- `scripts/traffic.gd` - scenery traffic on raised roads: PER_LANE_KM vehicles per lane-km as MultiMesh
  instances (car and lorry, body plus lamp meshes), lanes from roads.gd `lane_offsets` (3 + 3 on the
  highways), right-hand traffic, speed bands rising from the outer lane in (LANE_SPEED: outer, middle,
  inner; lorries only in the outer lane), queueing behind the vehicle ahead and braking for the
  player's vehicle. Eight invisible StaticBody3D boxes follow the vehicles nearest the player. One held
  up beside the player's car for WEDGE_TIME drives on through it without its box (`_unwedge`).
  `setup(world, "name")` for one route, or `setup(world, [names])` for routes joined end to end; an
  open chain's vehicles run its length and come round out of sight (hidden in the first HIDE_START
  100 m, where the bridge's diverge still tapers, the last HIDE_END and an unseen GAP). world.gd runs
  two: the ring (about 90 vehicles) and `Highways.THROUGH`, the east bridge and arterial (about 48).

## Testing without a screen: add

The highways: ring north side `LOWLIGHT_DRIVE=1 LOWLIGHT_ALT=14.5 LOWLIGHT_CAM="-40,15,-236.5,90"`; east
bridge eastbound `LOWLIGHT_CAM="430,15,8.5,96"` (same DRIVE/ALT); the Knot's centre about (590, 75):
spur deck `LOWLIGHT_CAM="597,27.3,40,180"` on foot, bridge deck under the spur (590, 18.2, 66), the
loop's run under both (590, 8.5, 82). Ramp feet: the four plan.gd PORTALS. Tests outside the repo:
/home/claude/hwtests/check.gd (plans roads.gd alone, headless `-s`: grade, crest launch speed, headroom
between every pair of decks over each other, portal feet, splice points; prints CHECK OK),
drive.gd (headless `--fixed-fps 60 -s`, PATH_TRIP=ring|arterial|knot|loop|west: an autopilot drives car 1
along routes and fails if it drops under a deck or leaves the floor), eye.sh / eye.gd (a picture from
any eye point: EYE="x,y,z" AT="x,y,z"; the top-down overview is EYE="560,420,150" AT="560,0,60"),
map.gd + look.py (top-down PNG of decks over the land, edge-to-land distances).
