# Kiln Stack, the land and the ground level (piece 2) - paragraph for CLAUDE.md

- `scripts/expansion/kiln.gd` - Kiln Stack's land and ground level (expansion piece 2; the decks over it are
  kiln_decks.gd, met only through plan.gd). Everything is laid out in Kiln's turned frame (local u, v: `Plan.kiln_world`
  / `kiln_local`; helpers `W`, `Wq`, `L`, `dir3`, `yaw` turns a Props box onto the grid). The land is an ellipse of
  half-axes plan.KILN_LAND: a natural shore in the west (`natural(t)`: FastNoiseLite wobble, a rubble bank falling into
  the water, boulders), a concrete quay with bollards in the east, a seawall parapet elsewhere, an invisible 6 m wall
  all round except at the "kiln ground east" portal (`portal_gap`: the quay face is straight at u = `PORTAL_FACE` 282
  round v = 48 and flush there, so the Saltflats causeway, at y -0.08, runs in over it). `edge(q)` is metres outside
  the coast (radial). Roads are local centreline polylines and one smoothed field (`field(q)`, as on the Saltflats,
  per-road `widen`), cut per 4 m cell into carriageway (road, y 0), pavement (paving, 0.12) and lot ground (`kn_dirt`
  in the Sump, `kn_waste` by the natural shore, `kn_yard` elsewhere). The network: the KILN LOOP (ellipse 252 x 170 on
  the centreline, 2+2 lanes of 3.5 m, tightest radius 115 m, 32 m inside the coast at the closest), grid streets
  (2+2 lanes of 3 m, 2 m pavements) on u = k * 48 (|k| <= 3) and v = k * 48 (|k| <= 2), each loop to loop, and v = 48
  ("kiln ground east") on past the loop to the portal. u = +-192 and v = +-144 are left out (their junctions would
  sit 11-14 m from the loop's). The two plan.HELIX_SUMP blocks are paved flush with the carriageway out to the streets
  round them (`helix_lots`, part of `field`: a helix foot can come out anywhere, no kerb). Lamps: 9 m sodium on the
  loop and outer streets, 5.2 m dim warm ones (half as many) in the Sump, 6.5 m under the highway corridors, none
  under a deck lower than 13 m. Batches per material per 120 m square (local) per tier (FAR, MID 700 m, NEAR 340 m)
  per zone (`zone_of`: SUMP under the Midline's footprint, WELL in a light well, OUTER), each zone with its base light
  (`AMBIENTS`: the Sump darker than the Knot Sump). Collision: one body per area, ground boxes on half cells (they end
  within 1.5 m of the coast), the coast wall, lamp posts, solid props. Two drops (KILN SUMP on the v = 48 pavement at
  local (-72, 40.8); KILN EAST QUAY at (268, 35.5)) and KILN TERMINAL (220, -55.2), steam vents handed to
  vfx_steam.gd after the effects are built (`_vents`). Own RNG (SEED 41723; kiln_ground.gd uses SEED + 7).
  Queries: `land_at`, `deck_at` (NAN), `covers` (the land below y = 10: the decks district answers above), `safe_at`,
  `on_road(p, pad)` (roads.gd keeps highway columns off it; helix lots count), `field`, `other`, `edge`, `inside`,
  `under_deck`, `deck_dist`, `zone_of`, `summon_spot`, `map_shapes` / `map_bounds` / `map_marks` (KILN LOOP, KILN
  SUMP, KILN NIGHT MARKET, KILN EAST QUAY). `LOWLIGHT_KILN_STATS=1` prints build time, triangles and counts.
- `scripts/expansion/kiln_ground.gd` - Kiln's ground-level buildings. THE KILN SUMP: every Midline block
  (plan.mid_block) except the helix blocks (empty), the wells and the market: tenements of 2-4 storeys of 2.8 m on
  each face (shopfront bays, fascia signs, blade signs, AC units, pipes, balconies, laundry poles, dripping gutters with
  puddles, rooftop shacks or tanks), corner yards round the deck's columns (a KILN_COL_R + 0.5 circle kept clear;
  braziers, crates, shrines, puddles), a court of stacked shacks and washing lines, one alley in, cables with bulbs or
  washing across the streets at 7-11 m. Everything under the Midline's footprint stays under `SUMP_TOP` (12.3).
  THE NIGHT MARKET (block `MARKET` (-1, 0), under the Skyline too): a lane through the block lined with stall-kit
  rows under lantern strings, a gate at each end, street-facing stalls, bodegas and vending rows, and one usable noodle
  bar on the v = 0 face (it joins stalls.gd `counters`: steam and a cigarette machine come with it). THE WELLS
  (plan.KILN_WELLS): tenements on the two v faces facing in, a courtyard market between them, lanterns zig-zagging
  overhead at 5.6 m (for the view from the deck). The stall kit is lent as on the Saltflats but built in a world-axis
  frame and turned onto the grid (`_kit`: geometry, the collision shapes it put in the island's chunk bodies, its queued
  lights and any usable counter are rotated about the piece's foot); `_row`, `_lanterns`. THE OUTER STREETS: 16 m lots
  on the grid (edges on the block edges), one structure or none each: garages (forecourt, roller shutters, a lit bay,
  car lift, drums), workshops, tenements of 3-5 storeys, towers 18-30 m (only `DECK_GAP` 14 m or more from the deck's
  footprint), fenced yards; between the loop and the shore lower and sparser. Nothing over 7 m in `CORRIDORS` (under the
  north bridge round u = 0 south of v = 140, and the east highway round v = 0 east of u = 188). `_ok` tests every
  footprint: off carriageway and pavement, inside the coast, out of the deck's footprint (outer) or under SUMP_TOP
  (Sump), clear of columns, helix blocks, `roads.pylon_spots()`, lamp feet and decks lower than the structure. Each
  structure's details come from an RNG seeded from its position; the layout's numbers are drawn whether it is built.
  Not done: groundfloor.gd does not dress Kiln (its own bays instead), no canal.

Spots (world): Kiln centre (140, 0, -560); a driver's eye on the loop `EYE="304.6,1.4,-659" AT="372.7,1,-570.6"`;
down a Sump street (v = 48) `EYE="40.5,1.7,-545" AT="144.8,1.6,-510.1"` (EYE/AT: kgtests/eye.sh); the night market's lane
from its west gate `EYE="84.1,1.7,-552.9" AT="127.8,1.8,-538.7"`; an outer street (v = 96, east)
`EYE="306.5,1.7,-409.2" AT="253,2,-422.3"`; a high oblique `EYE="330,110,-360" AT="130,0,-570"`; the portal
(391.46, 0, -427.82). Tests outside the repo: /home/claude/kgtests/land.gd (`--fixed-fps 60 -s`: land grid, deck
columns stood at plan.kiln_columns() and lane rays at 0.6 m along every lane, no vertex over 12.5 m under the
Midline's footprint, seven summons, a 1.4 km lap of the loop), kgtests/eye.sh (pictures), kgtests/where.gd
(UV="u,v,y;..." prints world points).

How to add: a street is a line in `_plan_roads` (kerbs, markings, lamps and junction fillets follow from the field);
a Sump block type is a branch in kiln_ground.gd `build`; an outer use is a kind in `_outer`; a one-off structure gets
its RNG from `_own(position)` and a footprint test with `_ok`.
