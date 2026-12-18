---
paths:
  - "scripts/expansion/kiln*.gd"
  - "scripts/kiln_crowd.gd"
---
# Kiln Stack

Moved from CLAUDE.md on 16 Dec 2026 (word for word, then corrected that day where it contradicted the code).
Claude Code loads this file when Claude reads or edits a file under `paths` above; the index in CLAUDE.md says
what is where.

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
  `garages` records every garage built ([face centre, front], local; no RNG): the cast's workplaces.
  Not done: groundfloor.gd does not dress Kiln (its own bays instead), no canal. `people` records the Sump's bay
  fronts and the braziers for kiln_crowd.gd (records only).
- `scripts/expansion/kiln_decks.gd` - Kiln Stack's decks (piece 2), over the Kiln Sump (kiln.gd, the ground): the MIDLINE
  at plan.MIDLINE (14, middle income) and the SKYLINE at plan.SKYLINE (30, rich), on columns at exactly
  plan.kiln_columns() (radius KILN_COL_R, ground to the Midline's underside, on to the Skyline's where it is over the
  spot; a column in a light well has a strut to the deck's corner). Everything is on the Kiln grid (plan.gd local (u, v))
  cut into TILES: an even index on an axis is a street line (16 m: u = 24 t +- 8), an odd one a block (32 m). A decked
  block decks its own 3 x 3 tiles, so `mid` / `sky` are the decked tiles of each level (wells' block tiles taken out,
  Sump helix blocks never in); every edge between a decked and an open tile gets a railing, except at a `mouth` (a helix
  end or a portal highway: `_plan_mouths`; the portals "kiln mid south" and "kiln mid east" are open 16 m wide, flush at
  14). Midline: deck streets on every street tile (2+2 lanes of 3 m, `CW` 6; pavements drawn KERB_Y 0.12 up, the
  collision is the deck top), plazas on the blocks, lamps, and under it beams, pipes, stains and caged lamps (nothing
  under 12.5 m). Collision: the decks' top faces as one trimesh per area and level (a box's side catches a car coming
  off a helix flush with the deck), plus solid railings (1.6 m), lamps, columns, buildings. Batches per material per
  AREA (128 m) square per level (0 under the Midline, 1 the Midline and the Skyline's underside, 2 the Skyline) per
  visibility tier (FAR always, MIDT 650 m, NEAR 320 m), each with its level's `AMBIENT`, lit by the island's pool but
  with the nearest lights in 3D (`_light_mats`, height counted double) so a level is lit by its own lamps. Lifts
  (`LIFTS`, tip "transit"): two Sump <-> Midline (a Sump helix block's corner to the deck crossing diagonal from it), two
  Midline <-> Skyline (u = +-7, v = +-54.9). Drops KILN MIDLINE and KILN SKYLINE, terminal KILN TERMINAL. Queries:
  `land_at` NAN, `deck_at`, `covers`, `safe_at` (on a deck, off the building footprints), `sheltered` (vfx.gd's
  `sheltered` asks every district that has it: rain, wet sheen and the ambience mix), `summon_spot`, `map_shapes`,
  `map_marks`, `stats()`. Own RNG (SEED 40414) for materials only; each structure's RNG comes from its position (`own`).
  `LOWLIGHT_KILN_DECKS=off` builds nothing (the helices stay: they are roads.gd's); `LOWLIGHT_KILN_STATS=1` prints
  build time, triangles per tier, meshes, bodies.
  - `kiln_deck_build.gd` - the Midline's buildings: under the Skyline a podium up to its underside (carrying the deck's
    columns inside), elsewhere one slab, a pair, or a tower on a podium, 6-20 storeys, mid facades; `shopfront` lays
    bays of groundfloor.gd's fronts atlas ("gf_fronts") with piers, fascia, sign strips and awnings (also used for the
    Skyline towers' lobbies); rooftop plant, tanks, masts, signs; neon blade signs. Roof plant units sit on a plinth
    under a lid, and a unit, tank or mast that would come within 0.6 m of one already on the roof is left out (its
    numbers still drawn).
  - `kiln_sky.gd` - the Skyline: the boulevard loop on the perimeter lines (u = +-96, v = +-48: 2+2 lanes of 3 m either
    side of a 2 m planted median with small trees and double-armed lamps), the spine v = 0 and cross street u = 0
    (2+2 of 3.5 m), garden walks on u = +-48 (no cars: trees, benches, bollards, a small fountain), glass towers 60-160 m
    (curtain wall, braced glass, fins; up to three tiers with lit bands; the two tallest carry a landing pad, the rest a
    mast), two gardens (`GARDENS`: lawns, trees, fountain), downlights and beams under it over the Midline's streets.
    Art deco (1 Dec 2026): bronze pilasters up the top tier's corners on every tower, and on the towers without a pad a
    stepped crown (`_crown`: bronze cornice, three stone setbacks with ribs and warm slots, a stepped needle and beacon in
    the old mast's place, from the same `tall` draw); materials `ks_*` on their own RNG (`_deco_materials`).
  - `kiln_deck_helix.gd` - the helices' structure: a core wall inside each one's inner barrier (cylinder collision),
    corner posts with a bracket under each passing turn (left out where the entry or exit straight runs), lights on the
    core under the turn above; and the Midline surface of a Skyline helix's block, cut away under the helix's foot.
- `scripts/expansion/kiln_routes.gd` - Kiln's four helix ramps as roads.gd routes (roads.gd `all()` appends them):
  "kiln helix west" (block (-4, 0)) and "kiln helix north" ((0, -3)) from the Sump street at the block's edge to a Midline
  deck street; "kiln sky helix east" ((2, 0)) and "kiln sky helix west" ((-3, -1)) from a Midline street to the
  Skyline's edge street. Two-way, 2 lanes, 9 m, a rounded square (centreline HELIX_A 10.5 from the block's centre,
  corners HELIX_RC 8: 71 m a turn) laid in the block's frame and turned onto the grid by `HELICES`' `ax`/`bx`; 1.75
  (Sump, 14 m) or 2 (Skyline, 16 m) turns at 9.9% at most, `vcurve` 6, flat F0 at the foot and F1 at the top, and each
  deck end runs EXT (2 m) on over the street's pavement level, so it meets the deck at exactly its height (the decks
  leave their pavement out there); a Skyline helix's foot starts 2 cm under the Midline (the deck carries a car onto
  it). No pylons and no roads.gd lamps (they would stand on or poke into the turns); barrier gaps where a deck end
  meets a street (and along the first 8 m of a Skyline helix's foot, which lies on the Midline). Least gap between
  turns 6.45 m (headroom 5.65 with roads.gd's 0.8 m slab).
  Sections every 1.5 m (`sample`; since round 2 of the road audit), so the deck's quads on the 8 m corners are not
  twisted into creases; the inner lane on a corner climbs about 15% (the corner's own geometry, unchanged).
- Far copies (18 Dec 2026): the MID / MIDT tiers are also drawn as merged far meshes per 2 x 2 areas, swapped in at 320 m
  through visibility parents (performance.md, "Kiln far copies"). A new batch tier or zone keeps working; a new
  per-area material parameter must be set on the far copy's material too (kiln.gd / kiln_decks.gd `_commit`).
