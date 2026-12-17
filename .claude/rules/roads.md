---
paths:
  - "scripts/roads.gd"
  - "scripts/expansion/highways.gd"
  - "scripts/terrain.gd"
  - "scripts/heights.gd"
---
# Roads, highways, terrain and the Heights

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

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
  `all()` appends `Highways.routes()`, then `Highways.kiln_routes()` (piece 2), then `KilnRoutes.routes()`.
  No column stands inside Kiln Stack's Midline footprint (any cell `plan.mid_block` says is decked: the decks' own
  columns carry them) or within KILN_COL_R + 0.5 + half a pier + 0.5 of a `plan.kiln_columns()` spot (`_kept` =
  `_street` or `_kiln`). Applies in roads-only tests too.
  Queries: `deck_height` (follows the tilt), `on_deck`, `blocks_street` (used by `summon_vehicle`),
  `lane_pose(route, s, across, forward)` (where a vehicle sits), `nearest_section`, `pylon_spots()`
  ([Vector2 xz, radius] for every column and tower leg, ready after plan(); the districts keep clear of
  them), `lane_offsets(spec)` (static: each lane's middle in metres from the centre line, left first).
  Road audit (2 Dec 2026): `pylon_phase` shifts a route's support spacing (the Crown ramps: every 28 m, mid-block, never
  in a crossing under them); where a deck on land rises past SKIRT, `_deck` closes the opening under it with an
  abutment wall (a car on the street under a ramp used to drive in and jam where the headroom ran out). Banks ease in
  and out more slowly (BANK_SMOOTH 6, BANK_EASE 55 m) and two flat stretches nearer than BANK_GAP are joined, so no lane
  rises and falls fast enough to launch a car under 55 m/s (it was 44-46 on the ring). A `grade` route's free ends keep
  their own heights (the rounding used to sink a sloped end: the knot loop sat 0.35 m under the spur it carries on).
  Graded runs stamp the terrain `firm` (terrain.gd): their flat middle is never averaged with another stamp's shoulder.
  Road audit round 2 (2 Dec 2026): a spliced slip-road tail sheds its climb's grade as a parabola that holds a car at
  SPLICE_CREST (62 m/s): the cut moves back down the climb and the merge run starts up to SPLICE_SHIFT sections further
  along the ring (they launched cars at 41-49 m/s). `round_runs` (grade routes): the profile's corners are complete
  before a merge/diverge run (the run used to cut the rounding in half: a grade kink); with a run at both ends
  (`_bridge_runs`, the knot flyover) the profile between them is laid out as sag, straight and crest (RUN_CREST 58).
  `lead_in`: a route that carries straight on from another stays level for its first rounding's reach (`vcurves`
  [first, last] rounding lengths). `_join_ends`: routes joined end to end share the heading at the join (no crack, no
  barrier ends in the lane). `sample`: a route's section spacing (the Kiln helices 1.5 m: coarse sections twisted their
  sloping deck quads into creases the car felt as one-tick bumps). Check: /home/claude/roadtests/crest.gd (roads only,
  every lane's crest launch speed, lane grade, grade kinks; CREST OK below 55 m/s fails).
  Road audit round 3 (3 Dec 2026): `foot_flat` (metres; a `climb` option): the whole climb starts that much later, the
  deck held at the foot's height (-0.08, under the street, so not drawn) until then: the four legacy slip roads, set so
  no deck point on land is above 0.01 (heights only: their line, the seawall gaps and `blocks_street` do not move; the
  splice then lengthens the tail, so the merge runs start further along the ring). `eases` [foot, top] (a `climb`
  option, `_ease2`): rounding lengths of their own; the Crown ramps [14, 34] (top crest 44.5 -> 59.8 m/s, 9.4%).
  `vsmooth` {len, from, to}: heights between two control points become their running mean over `len` m (`_vsmooth`,
  the window shrinking toward both ends): the Heights road's switchback (heights.gd SMOOTH 34; 41.5 -> 81.6 m/s).
  The junctions (4 Dec 2026): `one_way` (all lanes run along s; with `lane_w` they sit side by side about `lane_shift`,
  dashed between, solid edges: `_laid_markings`) and `join_half` {route, at "end" | "start", side}: the route's last or
  first control point goes on the middle of one half of another (earlier) route's first cross-section, with a point
  JOIN_LEAD m back along its heading (`_join_half`), so a one-way ramp half the width meets one side of a two-way
  highway's start edge to edge.
- `scripts/expansion/highways.gd` - the new highways, plain roads.gd route entries (`routes()`):
  - THE JUNCTIONS (4 Dec 2026; the user: cars vanished and the joins made no sense for how they moved). The east
    bridge, north bridge, kiln link and south spur used to grow out of their parent's edge as two-way roads: one
    direction ran head on into the parent's near carriageway and the other had to cross it. Now each starts at a
    junction point (EAST_J; NB_J, the old sweep's end; LINK_J, LINK_J_AT points along its bend; south_routes.gd SPUR_J)
    where two one-way 3-lane ramps (12.5 m, lane_shift -0.5 so their lanes line up with the highway's) meet its two halves
    by `join_half`: "<name> off" `diverge`s from the parent's carriageway that runs the right way and turns right onto
    the highway's outbound half; "<name> on" leaves the inbound half, turns right and `merge`s into that same carriageway
    further on (east bridge, north bridge, south spur: all at 14 m, no flyover). The kiln link lies west of the spur:
    its ON merges into the spur's western (southbound) edge where the link used to leave it, and its OFF leaves the
    spur's eastern (northbound) edge, holds about 11 m while the spur falls toward its portal, crosses over it with
    6.6 m between decks (z ~ -230..-270) and meets the link's eastern half. `east_ramps()` (in `routes()` right after
    the bridge: the flats west ramp now diverges from "east bridge off") and `kiln_ramps()` (roads.gd `all()` after
    `kiln_routes()`). gantries.gd PLACES signs the ramps off. Checks: /home/claude/jtests (dump.gd + plot.py top-down
    maps; check.py grade, crest launch per edge lane, least gap between decks; probe.gd boots the world and walks every
    lane in 1 m steps for floor steps and solids: PROBE OK on every new route, the ring, the spur and the loop).
  - "east bridge" (3+3, 25 m): from EAST_J (402, 0) east at 14 m (plan.MIDLINE), lands on the Saltflats near
    x = 420 and climbs (3%) to 18 over the Knot's centre, ends at (620, 18, 79). (Until 4 Dec it diverged from the
    ring's east side going north, z 190 to 100, and made an 80 m quarter turn: "east bridge off" does that now.)
  - "arterial south stub" (3+3): carries straight on from the bridge (collinear join), a 75 m sweep to
    the south and down (8.6% at most) to the "flats south" portal (690, 0, 300), facing south.
  - "north spur stub" (22 m, 3+3 at 3.3 m): from the "flats north" portal (600, 0, -300) up (9%) to 27
    by z = 22, south over the centre, narrowing to 12 m by (590, 27, 110).
  - "knot loop" (12 m): carries straight on from the spur: a 270-degree loop (centre (540, 130), radius
    50) down to about 8 under the centre heading east, then down to the "flats knot east" portal
    (720, 0, 90), facing east.
  - "knot flyover" (12 m): diverges from the bridge's north edge at x = 455..500, a 56 m left sweep to
    north, merges into the spur's west side at z = -58..-108. Bridge to spur and back.
  - "flats west ramp" (9 m): diverges from "east bridge off" (since 4 Dec; it was the inside of the bridge's old
    quarter turn) on a 60 m circle,
    crosses the Perimeter Loop's west side at 7.4 m (headroom 5.6 m), turns south at 34 m radius beside
    it (the portal is only 9 m east of the Loop's carriageway, so the turn cannot be wider), touches
    the ground at z = 103, north of the street on z = 120, and runs on under the street surface to the
    "flats west" portal (470, 0, 160), facing south (9.6% at most). Between z = 103 and the portal
    street's start (z = 142) cars drive on the district's own ground.
  Over the Knot's centre, about (590, 75), four levels stack: ground 0, the loop's run east at 8-9,
  the bridge/arterial at 18, the spur at 27 (least headroom anywhere 7.8 m). Each ramp's last span runs
  along its portal's heading and its last 22 m (LANDING) are level at -0.08, so it meets the street
  flush. `THROUGH` named the routes the arterial traffic ran along; since the 4 Dec traffic rewrite nothing reads it
  (traffic.gd runs one network over `TRAFFIC`, traffic.md).
  Piece 2 (Kiln):
  - Kiln's portals (plan.KILN_PORTALS) give the heading a street LEAVES the district along (the opposite of
    plan.PORTALS' convention, where the heading is the way you drive off the ramp). Piece 2's routes arrive the
    other way: their last spans lie on the portal street's line and end at the portal (`_into`).
  - "north bridge" (3+3, 25 m; as first built: since 4 Dec it starts at NB_J, below): diverged from the ring's north side (outer edge) going east, run 60 m over
    x -96..-33 (z about -250..-265, on the end of the ring's NW corner); a 147 m left sweep (centre (-63.3, -408.4))
    round to heading 18, a 55 m straight on the line of Kiln's deck street u = 0, narrowing to 16 m
    (KILN_STREET: the third lanes end) over its last 45 m; level at 14 throughout; ends at "kiln mid south"
    (93.03, 14, -415.44). 273 m.
  - "kiln link" (3+3, 25 m; as first built: since 4 Dec it starts at LINK_J, below): diverged from the north spur stub's west side going north (run z -112..-157, just past
    where the knot flyover merges in), leaves it at about 11 m, 156 m straight NNW over the Saltflats' north-west
    corner and the seawall, a 240 m left bend (centre (303.7, -254.7)) over the water and over the causeway
    (headroom about 10 m), 50 m straight on Kiln's deck street v = 0, narrowing to 16 m; climbs gently (under 1%)
    back to 14; ends at "kiln mid east" (330.21, 14, -498.2). 499 m. Its last ~90 m are over Kiln's land (u 200..290)
    above the ground street v = 0: its bents there straddle that street once kiln.gd answers `on_road`.
  - "kiln causeway" (2+2, 14 m, lane_w 3.4, median 0.4: a double centre line like the Saltflats' streets): starts
    under the Saltflats' x = 600 street at z = -318, runs out through the seawall (z -338) level, a left bend of 80 m
    (centre (520, -345.15), 0 to -114 degrees) and a right bend of 80 m (centre (454.92, -491.31), 66 to 108) back onto
    the line of Kiln's ground street v = 48, then down; deck 2.0 m over the water (the sea is at -0.45), no pylons
    (the sides run down to the sea: an embankment), warm lamps, bank 4; 10 m level at -0.08 before
    "kiln ground east" (391.46, 0, -427.82). 286 m. (A single bend would be about 40 m radius: the portal street's
    line passes only 22 m north of the bridgehead.)
  - `KILN_THROUGH`: [["north bridge"], ["kiln link"]] (no longer used by traffic: `TRAFFIC` lists every network route).
    Since 4 Dec the north bridge starts at NB_J (the end of its old sweep, 55 m from the portal) and the kiln link at
    LINK_J (its bend's third point, 11.3 m); their old starts are the ramps' (see THE JUNCTIONS).

- `scripts/terrain.gd` - a reusable heightfield landform: `setup(origin, size, cell, height_fn)`
  bakes the natural ground once; `stamp(line, half, profile, shoulder, hide, graded)` grades a
  corridor or pad into it (stamps are collected and blended in `finish()`: a stamp's flat middle
  beats another's shoulder); `build(world, looks, choose)` makes 40 m mesh chunks (material per
  triangle from `choose(face normal, mean height, graded)`; steep faces map their texture from the
  side) and one HeightMapShape3D, split on the same diagonal so `height_at` (and the collision)
  match the drawn ground exactly; `light(island)` once the light pool is complete. Queries:
  `height_at`, `natural_at` (before grading), `normal_at`, `slope_at`, `covers`. To add another
  landform: a new script like heights.gd with its own height function, created in world.gd's
  `_ready` in the same order: routes planned -> `plan()` (setup, `roads.grade`, own stamps,
  `finish`) -> island built -> `build()` -> `roads.build()` -> `light()`.
- `scripts/heights.gd` - the Heights, the hilly island north-west of the city: its height function
  (ridge, second peak, plateau, valley carved along the channel, reservoir bowl, coast that is a
  cliff west and north and a beach east and south, FastNoiseLite roughness, rock stacks), its three
  routes for roads.gd (`road()`: the switchback and causeway, one route from the summit to a merge
  into the ring; `channel()`; `dam_road()`), graded pads and tracks, the summit lookout, dam,
  reservoir, village, radio mast, channel markers, two drop points and a terminal. Own RNG and
  noise seed; structures are merged per material per 48 m square. `land_at(p)` (NAN over water),
  `summon_spot`, `map_samples` (the phone's map).
