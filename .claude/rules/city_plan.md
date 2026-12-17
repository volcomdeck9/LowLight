---
paths:
  - "scripts/island.gd"
  - "scripts/boulevards.gd"
  - "scripts/downtown.gd"
  - "scripts/upper.gd"
  - "scripts/avenues.gd"
---
# The old city's plan: island, boulevards, downtown avenues, the Crown deck, the curves

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

- `scripts/island.gd` - everything outside the ward, on the same 28 m street lattice
  (cells -6..11 on each axis): the land mask and coast, seawall, sea, three district types
  (`core` downtown towers, `mid` housing, `dock` waterfront), the Spire and the ziggurat
  landmarks, Harbour Tower, street lamps, kerb, coast and roof lights, rooftop clutter, dock storage tanks (`_tank`: drums with a coned lid, hoops, a top rail and a ladder; 1 Dec 2026, were boxes with a yellow neon cap), air
  traffic (high lanes and street lanes: dark hover pods with white heads and a red tail bar, `traffic` bodies and
  `traffic_lamps`; until detail round 2 a whole self-lit box, the "beige and red slabs" seen on roofs from above),
  courier drop points and terminals outside the ward,
  the airspace limit. Scenery is merged per material
  per chunk (3 x 3 blocks) with one collision body per chunk. Add districts, landmarks and
  large scenery here.
  Downtown's towers record their parts as they are built (`island.towers`, `_mark`: tiers, slabs, the
  Spire, and fixtures such as fins and screens); upper.gd fits its decks and pads round them. Keep the
  random numbers `_core_tower` draws unchanged, or the whole city reshuffles (`_discard` builds a plaza
  block's tower into scratch and throws it away for that reason).
  City plan (2 Dec 2026, the city-plan audit; the user: "unrealistic city planning"): housing heights are zoned
  (`_mid_cap`: at most PENCIL 8 x the footprint's narrow side as built after the boulevards' squeeze, and MID_CAPS by
  lattice distance from CORE: 74 / 52 / 42 / 34 m), only ever lowered, every number still drawn (a capped building's
  beacon draw is drawn and dropped); an empty corner lot (one in twelve) is a 3-5 storey walk-up (`_infill`, hashes,
  `_parapet`); dock containers are `_container_row` (real size, laid in the lot as built, never squeezed; stacks that
  would leave the lot are not built but drawn). Checks outside the repo: /home/claude/cityplan_tests (audit.gd: overlaps,
  footprints on carriageways, decks through or low over buildings, highway columns, slender and lone towers, floating
  parts, empty lots, deck edges near walls -> JSON; plot.py: top-down PNG; zfight.py: coplanar faces from the
  LOWLIGHT_BOX_NEAR log; dumpdiff.py: layout dump changes per lattice cell; doors.gd: homes' door spots; round 2:
  audit2.gd for Kiln, the Saltflats and the ward from flats_props.gd's part log (`LOWLIGHT_PART_LOG=1`), plot2.py,
  zfight2.py). Findings: /home/claude/out/city/findings.md.

- `scripts/boulevards.gd` - (1 Dec 2026; the user: the old city felt like "a go-kart track") six of the lattice's
  street lines widened into boulevards (`SEGMENTS`): 2+2 lanes of 3.2 m, a parking lane each side (kerb at 8.6 m from
  the centre line), 4 m sidewalks (building line at 12.6 m; an ordinary street is 11 m wall to wall). The lattice does
  not move: while island.gd builds a block beside a boulevard (`blvd.on`), `_box`, `_solid`, `_light`, `gf.note` and
  `gf.avoid` pass through `fit` / `fit_light`, which squeeze everything in the old lot toward the block's far side
  (the far face stays, the near face moves from 5.5 to 12.6 m), cut flat ground back to the new kerb, and drop small
  things on the old pavement or in the street. No random numbers are drawn or skipped; stalls.gd steers its props
  round the street lamps as first placed (`lamps_dropped`, `lamps_moved`) and dresses those blocks into scratch
  (`touches`), so the layout dump changes only in the boulevard blocks. groundfloor.gd dresses squeezed faces that
  front a boulevard (`fronts`). Courier drops/terminals on a taken pavement move onto the new sidewalk (`relocate`).
  `build` (after stalls.dress) draws the kerbs, markings (double centre line, lane dashes, parking bays, zebra crossings
  at every crossing), trees in pits (kiln_sky.gd's lumpy crown), tall sodium lamps over the parking lane, bins, corner
  guard rails (Tokyo style) and bollards, one bus stop per segment, and parked cars (`_parked`: since 5 Dec 2026 a
  fleet_kit.gd PARKED model and paint by hash, recorded in `parked_cars` and drawn by fleet_parked.gd; a solid box the
  model's size; two bays in three taken, by hash; the old pc_* materials are still defined). Add a boulevard: an entry in
  SEGMENTS; `plan` leaves out a segment whose cells are not all plain mid/dock blocks or that a ramp comes down.
  Where two boulevards (or an avenue or frontage) cross, a block's sidewalk dressing and parking bays stop at the crossing
  one's kerb (`_room`; 4 Dec 2026: end bays, trees, rails and bollards stood in its lanes) and the zebras sit 1.7 m short
  of it. `parked` lists every parked car ([foot, forward, width, length]); check: /home/claude/parktests/audit.gd.
  `FRONTAGES` (road audit, 2 Dec): beside the Crown ramps (x = 112, z -84..0; z = 168, x -56..28) the blocks step
  back like a boulevard's (FR_KERB 7.9, FR_FACE 10.4: map entries carry their own face and kerb, `face_of` / `kerb_of`)
  and a frontage lane runs beside the ramp, so the cross streets its foot cuts turn onto it; avenue-owned blocks keep
  their buildings (then that side has no lane there). street_kit.gd keeps poles and mirrors off any such carriageway.
  `waterfront` (road audit round 2): every ordinary block's edge on the sea steps back the same way (WF_KERB 7.9,
  WF_FACE 10.4 from the line, which is the seawall's), so the coastal street is 7.1 m and two lanes from the wall's
  face to the kerb, with a centre line and a lamp per block side (`_waterfront`); island.gd `_coast` builds the wall,
  piers and cranes outside the squeeze (cranes stand back on the new pavement, `on_waterfront`). Coastal blocks are
  never pocket parks or car parks (fixed 17.6 m footprints). Where a slip road's foot crosses the waterfront (four
  places: north ramp x = 56, harbour ramp z = -112, south ramp x ~ 138, west ramp z ~ -55) the junction is at street
  level and runs through both ways (road audit round 3): the ramp's deck is held under the street (roads.gd
  `foot_flat`) until the seawall's line and climbs from there; island.gd `_coast_edges` leaves the seawall out under
  it (`LOW_FOOT`: a deck under 0.6 m over the wall, `_wall_pieces`) and leaves out a dock pier a deck under 1.6 m
  passes over (`_low_deck_over`; its numbers still drawn); the four ramps' barriers start where each edge leaves the
  land (roads.gd `edge_land`). Check: /home/claude/roadtests3/drive3.gd (below). Round 4: over the water the foot's
  collision is never under the street (roads.gd `_street_solid`: a `foot_flat` route's road-surface quads that reach
  over the water are cut at the coast (`w.terrain_at`, bisected along their edges) and their water part kept at y 0 at
  least, also for stretches still drawn under the street; land-only quads are as before), so the 3-7 cm drop at the
  seawall line and the 0.7 m hole an outer lane crossed it by are gone (probe: worst step 0.011 m). Its side faces are
  not solid while the foot is under 0.15 m (`low_edge`). Raising the land side to the street as well made cars hop
  (coplanar with the ground's boxes): do not. The drawn deck is unchanged. A one-tick vertical spike of about 120 m/s2
  driving down off the harbour and north ramps onto the waterfront is the same in the base build (not a lip).
  Round 4 (3 Dec 2026): the other kinds of block on the coast step back too (`wf_kind`: "plain", "core", "avenue",
  "market"; Harbour Tower, the Spire and the ziggurat stay): downtown blocks through `core_lots` (their towers squeezed
  like an avenue's: (7, 8), (8, 7), (9, 7), so Spire Avenue's T has two lanes each arm); avenues.gd's blocks ((7, -2),
  (7, -1), (8, 0), (9, 1): the waterfront past the harbour junction, round the coast to x = 224) through
  `avenues.add_waterfront` (a term in its `open`); the night markets ((7, 9) past the south junction, (3, 9), (9, 4))
  through `clips`: `fit` cuts their flat ground to the kerb and drops anything standing past the building line,
  `fit_light` their lights there, and stalls.gd leaves out whole pieces (`clip_lines`). `_waterfront` dresses every
  kind ("road_stripe1" kerb on core blocks). Layout dump: only those cells' chunks, bodies and plates change.
  Check: /home/claude/roadtests4/wfall.gd (every coastal edge's clear width from the line, by rays).
  tackle.gd keeps a kiosk behind any stepped-back kerb; the docks' kiosks stand on the waterfront pavement (setbacks
  8.4 / 8.0 m), counter to the street where the pavement leaves no room inland.
  `LOWLIGHT_BLVD_STATS=1` prints counts, `LOWLIGHT_BLVD_DEBUG=1` what it drops past the lot. `people` records seats
  (park and bus-stop benches), stands (bus stop, car-park pay machine) and sidewalk trees for city_crowd.gd.
  Since batch 2 (1 Dec) it governs every ordinary block (`_plain`: mid or dock, not avenue, market, landmark, core or
  ward): `lots[cell]` is the lot's new span per axis, stepped back SIDE_GAIN (1.5 m) from each side street (pavements
  1.5 -> 3 m) and to FACE on a boulevard; `fit` maps the old lot onto it linearly per axis. About one block in
  LOT_ONE_IN (by `island._cell_hash`; none beside a boulevard) is an `open_lots` block: island.gd builds its buildings
  into scratch (`_discard`) and `build` draws a Tokyo pocket park (`_park`: low wall, lawns round a paved cross, trees,
  benches, short lamps, hedges and shrubs on the lawns (`_hedges`), and a swing frame, a public toilet or a small shrine) or a coin car park (`_coin_parking`:
  asphalt, bays with lock plates and wheel stops, parked cars, a lit P sign and pay machine, floodlights; docks are
  always car parks).

- `scripts/downtown.gd` - (3 Dec 2026, expansion piece 4; the user: driving and drifting through the city is the point)
  downtown's avenues, `blvd.downtown`: three lattice lines widened the boulevards' way (`AVENUES`, SEGMENTS' format):
  CROWN AVENUE z = 84, x 28..196 (the Crown's north edge; the z = 84 boulevard carries on west of x = 0), MERIDIAN AVENUE
  x = 84, z 28..224 (the Crown's west side, under the deck's x = 84 loop and the Crown west ramp, to the south
  waterfront; the x = 84 boulevard runs north of z = 0), SPIRE AVENUE x = 168, z 56..168 (from the roundabout's cells
  south past the deck's east loop to a T at z = 168, where the seawall cuts the crossing's south-east quarter). The 28 m
  stretches between the avenues and those boulevards pass the night markets at (2, 5) and (4, 2), which cannot be
  squeezed (stalls.gd draws into raw batches): one lane each way there. Section: a raised granite median (MEDIAN 1.2 m
  each side of the line; solid since round 2, below), two lanes of LANE 3.6 each way, kerb at blvd KERB 8.6, 4 m
  sidewalks to FACE 12.6. Map entries carry a sixth field "avenue" (`blvd.is_avenue`); downtown (zone "core") blocks
  beside an avenue get a lot in `blvd.core_lots` (`blvd.lot_of(cell)` reads either; `lots` stays the ordinary blocks',
  which the kits and crowds read), and `fit` squeezes them like any boulevard block. island.gd `_mark` fits too (so
  upper.gd decks up to the walls as built), and `_core_cap` holds a squeezed tower to CORE_PENCIL (10) x its narrow
  side, never under CORE_FLOOR 40 (only lowered; every number drawn). Blocks an avenue touches are never pocket parks
  ((3, 5) was one: now built). Dressing (`build`, called at the end of blvd.build; hashes only, own RNG SEED 30122026
  for materials): per block side a road_stripe1 kerb stripe and a granite kerb edge, trees in bronze-edged grated pits
  (boulevards.gd's tree), an art-deco lamp standard (granite plinth, fluted bronze shaft stepping in at a collar, stepped
  crown, frosted lantern on an arm; LAMP_GLOW warm white), bronze bollards at the corners, a stone bench and a bronze bin,
  one bus stop per avenue (blvd._bus_stop); per block the median (granite kerb with stepped noses, a planted bed of
  clipped hedges, a double lamp in the middle; under the Crown's deck a stone cap and hazard noses instead, the deck's
  columns standing in it), lane paint (solid lines by the median and kerb, dashes, a stop line on each approach) and
  zebras across the whole avenue in every cross street's mouth. `TAPERS`: where an outer lane ends before the 28 m one-lane stretches by the
  markets (Crown westbound before x = 28, Meridian northbound before z = 28, and the z = 84 / x = 84 boulevards before x = 0 /
  z = 0) a painted taper closes it (diagonal edge line, gore hatching, a merge arrow). Two drop points (CROWN AVENUE, MERIDIAN AVENUE; listed
  two frames late so older drops keep their index). Queries: `avenue_at(p, pad)`, `column_spot(p, along_x)` (upper.gd
  `_columns`: a column under a deck street along an avenue goes into its median, one of a crossing street steps out to
  the sidewalk), `lane_offset(mid)` (world.gd `summon_vehicle`: the inner lane on an avenue), `map_lines()` (the phone's
  MAP draws them in magenta; streets.gd `_downtown` names them, appended last, and `_city` cuts their spans out of the
  lattice lines, so no older name moves). upper.gd's third lift moved to block (5, 6)'s north side (its west side's
  pavement is Meridian Avenue's carriageway). boulevards.gd `_waterfront` stops a block's kerb stripe and lamp at an
  avenue's kerb. `LOWLIGHT_DOWNTOWN=off` builds no avenues (pictures), `LOWLIGHT_DOWNTOWN_STATS=1` prints counts.
  Tests outside the repo: /home/claude/exp4tests (drive.gd: roadtests' autopilot plus TRIPS crownave, crownwest, meridian,
  meridiannorth, spireave, spirenorth, circuit (five right-angle junction turns), merwest; ldump.gd: roadtests' layout
  dump plus the island, stalls, upper, avenues, boulevards and world RNG states and each island batch's material key (island.gd
  `_commit` tags every batch MeshInstance3D with meta "key"); celldiff.py before after: changed dump lines by lattice cell
  and chunk, outside the avenue cells; plandump.gd: the lattice map with
  zones, owners and decks over candidate lines; shots.sh OUTDIR "name|eye|at|fov;..."). Pictures: /home/claude/out/exp4.
  Pictures: down Crown Avenue `EYE="40,1.6,80.5" AT="190,2,84"`; under the deck on Meridian Avenue `EYE="81,1.6,100"
  AT="84,4,160"`; the Crown x Meridian junction `EYE="110,30,110" AT="84,0,84"`.
  Avenues round 2 (3 Dec 2026, branch avenues-2): the median is solid (`_median`, `_solid`: one box BARRIER_H 0.45 over
  the kerb's length and one over each nose's first step, drawn that tall in granite; the low tip step stays open; under
  the Crown's deck a stone barrier on the kerb with the columns through it). It stops STOP_BACK + 0.4 short of every cross
  street's kerb, so each crossing is a full opening for left turns and U-turns (a block's median is 9-14 m: no mid-block
  gaps). Spire Avenue's south end (`_spire_end`): turn arrows in the southbound lanes (`_arrow`: outer right, inner
  straight and left), a solid line along the seawall's face across the east half (the T's far kerb), a chevron board
  (downs_props.gd `chevron_tex`, "dt_chevron") on posts at the wall facing up the avenue, chevrons out both ways, and an
  avenue lamp standard on the wall's corner; the two lanes along the wall (block (8, 7)'s and (7, 8)'s sea edges) were
  3.2 m from the wall to the kerb until round 4 of the road audit; now those blocks step back like any waterfront block
  (boulevards.gd `wf_kind` "core": kerb 7.9 m from the line), so the stop lines and arrows sit further back. Bronze:
  "dt_bronze" is textures_hd.gd `bronze` (512: dark cast metal, rubbed gold edges and a hand-height band, muted
  verdigris blotches and runs, graded to saturation 0.34) and shines more (lighting.gd `GLOSS`: island keys -> gloss).
  island.gd `_core_cap`: the pencil ratio (on the narrow side) falls from CORE_PENCIL 10 where the footprint's wide side
  is SLIM_WIDE 14 m or more to SLIM_PENCIL 6 where it is SLIM_NARROW 10 m or less: only towers small both ways (the
  corners of two avenues, or an avenue and a boulevard) are held harder (~10 m square: 99 m before, about 60 now). `facades()` (island.gd calls it after facade_kit.gd):
  on downtown towers' faces that front an avenue, a stone string course with a bronze drip at 3.55, a mid course, a
  sill course at FIN_TOP 10 and stone mullion fins with bronze caps on the 2.5 m bay grid between, 0.35 m off the
  corners; pieces that meet gf.avoids or a tower fixture (screens, corner fins) are left out; `LOWLIGHT_FACADE=off` skips
  it too. No random numbers. Tests and pictures: /home/claude/av2tests (drive.gd adds TRIPS medianside (at the median
  at a slant: must not cross) and mediannose (head on: stopped, never airborne); shots.sh, shotlist.txt), pictures
  /home/claude/out/avenues2 (before/, after/). Spire's T: `EYE="165,1.6,118" AT="168,1,176"`.

- `scripts/upper.gd` - the Crown's upper level: a second street level at y = 12 (`DECK`) between the
  downtown towers, the covered under-city beneath it, and landing pads on the towers. The plane is cut
  into 14 m tiles (crossings, streets, blocks; `tile_of`); the network is the raised tiles, from the
  `STREETS` table (`[axis, line, from, to]`: raise another street segment by adding or lengthening an
  entry; its crossings come with it) and `PLAZAS` (blocks turned into a deck-level plaza on a podium).
  Each raised tile is decked up to the tower walls (from `island.towers`), its open edges get railings,
  edges at a ramp mouth (`RAMPS`, the last cross-section of a roads.gd route) are left open. Lifts
  between the street and the deck are in `LIFTS`; pads are picked automatically from the tower tiers
  near the heights in `PAD_HEIGHTS` (add a height to add a pad; the first two get a lift to the deck,
  `PAD_DROPS` of the rest are drop points). It draws through `island._box` and the stall kit into
  light patches of its own (`island.sink`, `_patch_batch`), because downtown chunks hold more lights
  than a chunk's materials can take. Queries: `raised`, `on_deck`, `deck_lane`.
  `LOOPS` (2 Dec, road audit; same format as STREETS) closes the two spurs that ended at a railing into loops round
  blocks (5, 6) and (8, 6); its tiles are added last (`extra`), their signs and walkway dressing use `_own` RNGs and
  they never count for a pad's lift, so nothing else on the deck moves. streets.gd names them with the rest.
  Roads on terrain: `ground` grades a route into a terrain.gd heightfield (`grade(terrain)`, between
  `plan()` and the terrain's `finish()`): where the road is on land and at most `fill` above it, the
  ground is cut or filled to it (`graded` per section) and carries the cars (the surface is drawn but
  not solid; the sides run into the ground; no pylons); elsewhere it stays a raised deck, and the
  ground rises flush to the deck where they meet so there is no lip. More options: `widths` (per
  point), `barriers` ("both", "left", "right", "none"), `barrier_h`, `gaps` (no barriers round
  points), `surface` (material key), `banks` (a trapezoid channel: floor, solid banks, `rim` coping,
  `bank` material), `shoulder`. A route can also come from a function (see the Heights' entries).

- `scripts/avenues.gd` - curves cut across the flat city at street level: the boulevard (`BOULEVARD`, centreline
  control points smoothed and sampled every 2 m), the roundabout (`ROUNDABOUT`, round block (8, 2)), the crescent
  and its park (`CRESCENT`, `PARK`), the plaza (`PLAZA`), each a small table at the top. One signed-distance test,
  `open(p)` (negative on a carriageway, the roundabout's island, the park or the plaza; terms in `road`, `park`,
  `plaza`), drives everything: `plan()` marks the cells it touches as owned (`owns`), and island.gd hands each owned
  cell to `build_cell`, which draws the island's road surface (`island._street_surface`), fills the pavement where
  `open` > 0 (`_fill` clips 2 m tiles along the curve), and keeps the block's own buildings unless something open
  comes within `PAVE` of the lot; then it builds stepped buildings (strips `STEP` wide, pairs share a height and
  facade). The block's original buildings and street dressing are still run through `island._discard`, and the
  stalls' pavement props through it too (stalls.gd), so no other block reshuffles; it has its own RNG and borrows
  the island's helpers (`_pick`, `_roof`, `_sign`) by lending them that RNG (`_with_own_rng`). The carriageways are
  the island's own road (no second surface, no collision of their own); markings, kerbs, the raised median (no
  collision; lamp posts and the island kerb are solid) are drawn in `finish()`, which also places the plaza's
  stall-kit pieces (`_kit`), the drop points (listed in `world.drop_points` deferred, after every other) and
  registers `roads.keep_clear` so vehicles are never summoned onto the island or into the park. To add another
  place: a table, its term in `road`/`open`, its markings in `finish`; `owns` picks up its cells. Stay out of the
  ward, the core, markets and ramp streets (`plan` reports a clash). The phone MAP draws `map_lines()`.
  Waterfront (road audit round 4): boulevards.gd hands an owned block's sea edges to `add_waterfront` (`wf`); in those
  cells `open` counts the band from the line to the kerb (7.9 m) as open (`_wf`), so pavement, kerbs, lamps and the
  stepped buildings keep clear of it. Such a block is built in `_waterfront_block`: its old buildings (island's or
  stepped) into scratch with the term off (`wf_on`), then stepped from an RNG seeded by the cell. (7, -1) is left with
  no buildings (the boulevard and the waterfront leave no room deeper than PAVE): paving only.
